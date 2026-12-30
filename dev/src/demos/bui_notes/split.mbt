// Pure Blender screen split tree (`AreaSplit`) and region geometry.

#derive(Eq)
enum AreaEd {
  EdPages
  EdPage(Int)
}

#derive(Eq)
struct LeafInfo {
  uid : Int
  ed : AreaEd
  ns : String
}

#derive(Eq)
enum Split {
  SLeaf(LeafInfo)
  SBranch(Bool, Double, Int, Split, Split)
}

#derive(Eq)
struct LeafRect {
  info : LeafInfo
  x : Double
  y : Double
  w : Double
  h : Double
}

#derive(Eq)
struct DivRect {
  bid : Int
  vertical : Bool
  x : Double
  y : Double
  w : Double
  h : Double
  px : Double
  py : Double
  pw : Double
  ph : Double
}

#derive(Eq)
struct AreaRects {
  header : (Double, Double, Double, Double)
  footer : (Double, Double, Double, Double)?
  sidebar : (Double, Double, Double, Double)?
  main : (Double, Double, Double, Double)
}

fn initial_split() -> Split {
  SBranch(
    true,
    0.17,
    1,
    SLeaf({ uid: 10, ed: EdPages, ns: "" }),
    SBranch(
      true,
      0.6,
      2,
      SLeaf({ uid: 11, ed: EdPage(0), ns: "" }),
      SLeaf({ uid: 12, ed: EdPage(1), ns: "" }),
    ),
  )
}

fn layout_split_into(
  s : Split,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  leaves : Array[LeafRect],
  divs : Array[DivRect],
) -> Unit {
  match s {
    SLeaf(info) => leaves.push({ info, x, y, w, h })
    SBranch(vertical, factor, bid, first, second) => {
      let f = factor.clamp(min=0.05, max=0.95)
      let bdr = 2.0
      if vertical {
        let w1 = (w * f).floor().max(1.0)
        let w2 = (w - w1 - bdr).max(1.0)
        layout_split_into(first, x, y, w1, h, leaves, divs)
        layout_split_into(second, x + w1 + bdr, y, w2, h, leaves, divs)
        divs.push({
          bid,
          vertical: true,
          x: x + w1,
          y,
          w: bdr,
          h,
          px: x,
          py: y,
          pw: w,
          ph: h,
        })
      } else {
        let h1 = (h * f).floor().max(1.0)
        let h2 = (h - h1 - bdr).max(1.0)
        layout_split_into(first, x, y, w, h1, leaves, divs)
        layout_split_into(second, x, y + h1 + bdr, w, h2, leaves, divs)
        divs.push({
          bid,
          vertical: false,
          x,
          y: y + h1,
          w,
          h: bdr,
          px: x,
          py: y,
          pw: w,
          ph: h,
        })
      }
    }
  }
}

fn layout_split(
  s : Split,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> (Array[LeafRect], Array[DivRect]) {
  let leaves : Array[LeafRect] = []
  let divs : Array[DivRect] = []
  layout_split_into(s, x, y, w, h, leaves, divs)
  (leaves, divs)
}

fn find_leaf(s : Split, uid : Int) -> LeafInfo? {
  match s {
    SLeaf(info) => if info.uid == uid { Some(info) } else { None }
    SBranch(_, _, _, a, b) => {
      let fa = find_leaf(a, uid)
      match fa {
        Some(_) => fa
        None => find_leaf(b, uid)
      }
    }
  }
}

/// Non-overlapping region rectangles matching `area.c` KINDS slicing order
/// (header top h=26, footer bottom h=26, sidebar right w=250 overlap=false).
fn area_region_rects(
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  ed : AreaEd,
  props : Bool,
) -> AreaRects {
  let header : (Double, Double, Double, Double) = (x, y, w, 26.0)
  match ed {
    EdPages => {
      footer: None,
      sidebar: None,
      main: (x, y + 26.0, w, h - 26.0),
      header,
    }
    EdPage(slot) => {
      let foot_h = 26.0
      let footer = (x, y + h - foot_h, w, foot_h)
      let rem_y = y + 26.0
      let rem_h = h - 26.0 - foot_h
      if props && slot == 0 {
        {
          sidebar: Some((x + w - 250.0, rem_y, 250.0, rem_h)),
          main: (x, rem_y, w - 250.0, rem_h),
          footer: Some(footer),
          header: header,
        }
      } else {
        { footer: Some(footer), sidebar: None, main: (x, rem_y, w, rem_h), header }
      }
    }
  }
}

fn split_leaf_in(
  s : Split,
  target_uid : Int,
  vertical : Bool,
  child_uid : Int,
  bid : Int,
) -> (Split, Bool) {
  match s {
    SLeaf(info) =>
      if info.uid == target_uid {
        let extra_ns = info.ns + "u" + child_uid.to_string() + "_"
        (
          SBranch(
            vertical,
            0.5,
            bid,
            SLeaf(info),
            SLeaf({ uid: child_uid, ed: info.ed, ns: extra_ns }),
          ),
          true,
        )
      } else {
        (s, false)
      }
    SBranch(v, f, b, a, c) => {
      let (na, fa) = split_leaf_in(a, target_uid, vertical, child_uid, bid)
      if fa {
        (SBranch(v, f, b, na, c), true)
      } else {
        let (nc, fc) = split_leaf_in(c, target_uid, vertical, child_uid, bid)
        (SBranch(v, f, b, a, nc), fc)
      }
    }
  }
}

fn join_leaf_in(s : Split, target_uid : Int) -> Split {
  match s {
    SLeaf(_) => s
    SBranch(v, f, b, a, c) => {
      let am = match a {
        SLeaf(info) => info.uid == target_uid
        SBranch(_, _, _, _, _) => false
      }
      let cm = match c {
        SLeaf(info) => info.uid == target_uid
        SBranch(_, _, _, _, _) => false
      }
      if am {
        c
      } else if cm {
        a
      } else {
        SBranch(v, f, b, join_leaf_in(a, target_uid), join_leaf_in(c, target_uid))
      }
    }
  }
}

fn set_branch_factor(s : Split, bid : Int, factor : Double) -> Split {
  match s {
    SLeaf(_) => s
    SBranch(v, f, b, a, c) =>
      if b == bid {
        SBranch(v, factor.clamp(min=0.15, max=0.85), b, a, c)
      } else {
        SBranch(
          v,
          f,
          b,
          set_branch_factor(a, bid, factor),
          set_branch_factor(c, bid, factor),
        )
      }
  }
}
