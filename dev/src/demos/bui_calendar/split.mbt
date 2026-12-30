// Pure Blender screen/AreaSplit model (port of AreaSplit::v / Region semantics,
// screen.rs KINDS order and area.c region placement). All positions are pure.

#derive(Eq)
priv enum Axis {
  V
  H
}

#derive(Eq)
priv enum Split {
  Leaf(Int)
  Branch(Axis, Double, Int, Split, Split)
}

#derive(Eq)
priv struct AreaState {
  id : Int
  editor : String
  side_open : Bool
}

priv struct DividerBox {
  sid : Int
  axis : Axis
  rect : (Double, Double, Double, Double)
  parent : (Double, Double, Double, Double)
}

priv struct AreaRegions {
  header : (Double, Double, Double, Double)?
  footer : (Double, Double, Double, Double)?
  toolbar : (Double, Double, Double, Double)?
  sidebar : (Double, Double, Double, Double)?
  main : (Double, Double, Double, Double)
}

type Rect4 = (Double, Double, Double, Double)

fn collect_leaves(s : Split, out : Array[Int]) -> Unit {
  match s {
    Leaf(id) => out.push(id)
    Branch(_, _, _, a, b) => {
      collect_leaves(a, out)
      collect_leaves(b, out)
    }
  }
}

fn leaf_ids(s : Split) -> Array[Int] {
  let out : Array[Int] = []
  collect_leaves(s, out)
  out
}

fn max_leaf_id(s : Split) -> Int {
  let ids = leaf_ids(s)
  let mut mx = 0
  for id in ids {
    if id > mx {
      mx = id
    }
  }
  mx
}

fn max_sid(s : Split) -> Int {
  match s {
    Leaf(_) => 0
    Branch(_, _, sid, a, b) => {
      let ma = max_sid(a)
      let mb = max_sid(b)
      sid.max(ma).max(mb)
    }
  }
}

fn branch_rects(
  axis : Axis,
  f : Double,
  r : Rect4,
) -> (Rect4, Rect4) {
  let (x, y, w, h) = r
  match axis {
    V => {
      let w1 = @math.floor(w * f)
      ((x, y, w1, h), (x + w1 + SPLIT_GAP, y, w - w1 - SPLIT_GAP, h))
    }
    H => {
      let h1 = @math.floor(h * f)
      ((x, y, w, h1), (x, y + h1 + SPLIT_GAP, w, h - h1 - SPLIT_GAP))
    }
  }
}

fn collect_area_rects(s : Split, r : Rect4, out : Array[(Int, Rect4)]) -> Unit {
  match s {
    Leaf(id) => out.push((id, r))
    Branch(axis, f, _, a, b) => {
      let (ra, rb) = branch_rects(axis, f, r)
      collect_area_rects(a, ra, out)
      collect_area_rects(b, rb, out)
    }
  }
}

fn area_rect_of(s : Split, target : Int, r : Rect4) -> Rect4? {
  match s {
    Leaf(id) => if id == target { Some(r) } else { None }
    Branch(axis, f, _, a, b) => {
      let (ra, rb) = branch_rects(axis, f, r)
      match area_rect_of(a, target, ra) {
        Some(x) => Some(x)
        None => area_rect_of(b, target, rb)
      }
    }
  }
}

/// Visible leaf rectangles (or only the maximized leaf filling the screen).
fn visible_area_rects(
  s : Split,
  win_w : Double,
  win_h : Double,
  maximized : Int?,
) -> Array[(Int, Rect4)] {
  let out : Array[(Int, Rect4)] = []
  let full : Rect4 = (0.0, 0.0, win_w, win_h)
  match maximized {
    Some(aid) => {
      let found = area_rect_of(s, aid, full) is Some(_)
      if found {
        out.push((aid, full))
      } else {
        collect_area_rects(s, full, out)
      }
    }
    None => collect_area_rects(s, full, out)
  }
  out
}

fn collect_dividers(s : Split, r : Rect4, out : Array[DividerBox]) -> Unit {
  match s {
    Leaf(_) => ()
    Branch(axis, f, sid, a, b) => {
      let (ra, rb) = branch_rects(axis, f, r)
      let hr : Rect4 = match axis {
        V => {
          let (x, y, w, h) = r
          (x + @math.floor(w * f) - 2.0, y, 6.0, h)
        }
        H => {
          let (x, y, w, h) = r
          (x, y + @math.floor(h * f) - 2.0, w, 6.0)
        }
      }
      out.push({ sid, axis, rect: hr, parent: r })
      collect_dividers(a, ra, out)
      collect_dividers(b, rb, out)
    }
  }
}

fn dividers_of(s : Split, win_w : Double, win_h : Double, maximized : Int?) -> Array[DividerBox] {
  let out : Array[DividerBox] = []
  if maximized is None {
    collect_dividers(s, (0.0, 0.0, win_w, win_h), out)
  }
  out
}

fn set_split_factor(s : Split, sid : Int, f : Double) -> Split {
  match s {
    Leaf(_) => s
    Branch(axis, f0, sid0, a, b) => {
      let nf = if sid0 == sid { f.clamp(min=0.15, max=0.85) } else { f0 }
      Branch(axis, nf, sid0, set_split_factor(a, sid, f), set_split_factor(b, sid, f))
    }
  }
}

fn split_leaf_at(s : Split, target : Int, axis : Axis, new_id : Int, new_sid : Int) -> Split {
  match s {
    Leaf(id) =>
      if id == target {
        Branch(axis, 0.5, new_sid, Leaf(id), Leaf(new_id))
      } else {
        s
      }
    Branch(ax, f, sid, a, b) =>
      Branch(ax, f, sid, split_leaf_at(a, target, axis, new_id, new_sid), split_leaf_at(b, target, axis, new_id, new_sid))
  }
}

fn is_leaf_id(s : Split, id : Int) -> Bool {
  match s {
    Leaf(i) => i == id
    Branch(_, _, _, _, _) => false
  }
}

/// Join sibling leaf into `target` (target survives and fills the parent split).
fn join_sibling(s : Split, target : Int) -> (Split, Bool) {
  match s {
    Leaf(_) => (s, false)
    Branch(ax, f, sid, a, b) =>
      if is_leaf_id(a, target) {
        match b {
          Leaf(other) => if other != target { (Leaf(target), true) } else { (s, false) }
          _ => (s, false)
        }
      } else if is_leaf_id(b, target) {
        match a {
          Leaf(other) => if other != target { (Leaf(target), true) } else { (s, false) }
          _ => (s, false)
        }
      } else {
        let (na, ja) = join_sibling(a, target)
        if ja {
          (Branch(ax, f, sid, na, b), true)
        } else {
          let (nb, jb) = join_sibling(b, target)
          (Branch(ax, f, sid, na, nb), jb)
        }
      }
  }
}

fn swap_two_leaves(s : Split, id1 : Int, id2 : Int) -> Split {
  match s {
    Leaf(id) =>
      if id == id1 {
        Leaf(id2)
      } else if id == id2 {
        Leaf(id1)
      } else {
        s
      }
    Branch(ax, f, sid, a, b) =>
      Branch(ax, f, sid, swap_two_leaves(a, id1, id2), swap_two_leaves(b, id1, id2))
  }
}

fn sibling_leaf_id(s : Split, target : Int) -> Int? {
  match s {
    Leaf(_) => None
    Branch(_, _, _, a, b) =>
      if is_leaf_id(a, target) {
        match b {
          Leaf(other) => Some(other)
          _ => first_leaf_of(b)
        }
      } else if is_leaf_id(b, target) {
        match a {
          Leaf(other) => Some(other)
          _ => first_leaf_of(a)
        }
      } else {
        match sibling_leaf_id(a, target) {
          Some(x) => Some(x)
          None => sibling_leaf_id(b, target)
        }
      }
  }
}

fn first_leaf_of(s : Split) -> Int? {
  match s {
    Leaf(id) => Some(id)
    Branch(_, _, _, a, _) => first_leaf_of(a)
  }
}

fn swap_area_split(s : Split, target : Int) -> Split {
  match sibling_leaf_id(s, target) {
    Some(other) => if other != target { swap_two_leaves(s, target, other) } else { s }
    None => s
  }
}

// ---- Region layout (KINDS order, non-overlap cuts from `rem`, overlap from `ov_rem`) ----

fn cut_region(
  rem : Rect4,
  side : String,
  size : Double,
) -> (Rect4, Rect4) {
  let (x, y, w, h) = rem
  match side {
    "top" => ((x, y, w, size), (x, y + size, w, h - size))
    "bottom" => ((x, y + h - size, w, size), (x, y, w, h - size))
    "left" => ((x, y, size, h), (x + size, y, w - size, h))
    _ => ((x + w - size, y, size, h), (x, y, w - size, h))
  }
}

fn area_regions(editor : String, side_open : Bool, w : Double, h : Double) -> AreaRegions {
  let mut rem : Rect4 = (0.0, 0.0, w, h)
  let mut ov_rem : Rect4 = rem
  let mut header : Rect4? = None
  let mut footer : Rect4? = None
  let mut toolbar : Rect4? = None
  let mut sidebar : Rect4? = None

  // KINDS = ["header", "tool_header", "footer", "asset_shelf", "channels",
  // "nav_bar", "toolbar", "sidebar", "execute", "hud"] — calendar uses 4 of them.
  let kinds = ["header", "footer", "toolbar", "sidebar"]
  for k in kinds {
    let present = match k {
      "header" => editor == "Calendar" || editor == "Day"
      "footer" => editor == "Calendar"
      "toolbar" => editor == "Calendar"
      "sidebar" => editor == "Calendar" && side_open
      _ => false
    }
    if present {
      let (size, side, overlap) = match k {
        "header" => (HEADER_H, "top", false)
        "footer" => (FOOTER_H, "bottom", false)
        "toolbar" => (TOOLBAR_W, "left", false)
        _ => (SIDEBAR_W, "right", false)
      }
      if overlap {
        let (r, nov) = cut_region(ov_rem, side, size)
        ov_rem = nov
        match k {
          "header" => header = Some(r)
          "footer" => footer = Some(r)
          "toolbar" => toolbar = Some(r)
          _ => sidebar = Some(r)
        }
      } else {
        let (r, nrem) = cut_region(rem, side, size)
        rem = nrem
        ov_rem = rem
        match k {
          "header" => header = Some(r)
          "footer" => footer = Some(r)
          "toolbar" => toolbar = Some(r)
          _ => sidebar = Some(r)
        }
      }
    }
  }
  { header, footer, toolbar, sidebar, main: rem }
}

fn find_area_state(areas : Array[AreaState], id : Int) -> AreaState {
  for a in areas {
    if a.id == id {
      return a
    }
  }
  { id, editor: "Calendar", side_open: true }
}

fn first_area_with_editor(areas : Array[AreaState], ed : String) -> Int {
  for a in areas {
    if a.editor == ed {
      return a.id
    }
  }
  if areas.length() > 0 {
    areas[0].id
  } else {
    1
  }
}

// ---- Layout text (AreaSplit::to_text format: v0.74("Calendar","Day")) ----

fn split_to_text_with(s : Split, areas : Array[AreaState]) -> String {
  match s {
    Leaf(id) => {
      let ed = find_area_state(areas, id).editor
      "\"" + ed + "\""
    }
    Branch(axis, f, _, a, b) => {
      let ax = match axis {
        V => "v"
        H => "h"
      }
      ax + @demos.fmt_trim(f, 4) + "(" + split_to_text_with(a, areas) + "," + split_to_text_with(b, areas) + ")"
    }
  }
}

priv struct SplitParser {
  chars : Array[Char]
  mut pos : Int
  mut next_id : Int
  mut next_sid : Int
  pairs : Array[(Int, String)]
}

fn sp_ws(p : SplitParser) -> Unit {
  while p.pos < p.chars.length() && p.chars[p.pos].is_whitespace() {
    p.pos = p.pos + 1
  }
}

fn sp_quoted(p : SplitParser) -> String? {
  sp_ws(p)
  if p.pos >= p.chars.length() || p.chars[p.pos] != '"' {
    return None
  }
  p.pos = p.pos + 1
  let sb = StringBuilder()
  while p.pos < p.chars.length() {
    let c = p.chars[p.pos]
    p.pos = p.pos + 1
    if c == '"' {
      return Some(sb.to_string())
    }
    if c == '\\' {
      if p.pos >= p.chars.length() {
        return None
      }
      sb.write_char(p.chars[p.pos])
      p.pos = p.pos + 1
    } else {
      sb.write_char(c)
    }
  }
  None
}

fn sp_split(p : SplitParser) -> Split? {
  sp_ws(p)
  if p.pos < p.chars.length() && p.chars[p.pos] == '"' {
    match sp_quoted(p) {
      Some(name) => {
        let id = p.next_id
        p.next_id = p.next_id + 1
        p.pairs.push((id, name))
        return Some(Leaf(id))
      }
      None => return None
    }
  }
  if p.pos + 1 >= p.chars.length() {
    return None
  }
  let ax = match p.chars[p.pos] {
    'v' => V
    'h' => H
    _ => return None
  }
  p.pos = p.pos + 1
  let fstart = p.pos
  while p.pos < p.chars.length() {
    let c = p.chars[p.pos]
    if (is_digit_char(c)) || c == '.' || c == '-' {
      p.pos = p.pos + 1
    } else {
      break
    }
  }
  if p.pos == fstart || p.pos >= p.chars.length() || p.chars[p.pos] != '(' {
    return None
  }
  let sb = StringBuilder()
  for i = fstart; i < p.pos; i = i + 1 {
    sb.write_char(p.chars[i])
  }
  let f = match @demos.parse_double(sb.to_string()) {
    Some(v) => if v > 0.0 && v < 1.0 { v } else { return None }
    None => return None
  }
  p.pos = p.pos + 1
  let first = match sp_split(p) {
    Some(s) => s
    None => return None
  }
  sp_ws(p)
  if p.pos >= p.chars.length() || p.chars[p.pos] != ',' {
    return None
  }
  p.pos = p.pos + 1
  let second = match sp_split(p) {
    Some(s) => s
    None => return None
  }
  sp_ws(p)
  if p.pos >= p.chars.length() || p.chars[p.pos] != ')' {
    return None
  }
  p.pos = p.pos + 1
  let sid = p.next_sid
  p.next_sid = p.next_sid + 1
  Some(Branch(ax, f, sid, first, second))
}

fn parse_split_text(text : String, base_id : Int) -> (Split, Array[(Int, String)])? {
  let p : SplitParser = {
    chars: text.to_array(),
    pos: 0,
    next_id: base_id,
    next_sid: base_id * 100 + 1,
    pairs: [],
  }
  match sp_split(p) {
    Some(s) => {
      sp_ws(p)
      if p.pos == p.chars.length() {
        Some((s, p.pairs))
      } else {
        None
      }
    }
    None => None
  }
}
