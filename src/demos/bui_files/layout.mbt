// Blender screen split tree, pure layout rectangles and region placement
// (AreaSplit::v = left/right, AreaSplit::h = top/bottom; screen.rs region rules).

const TOP_H : Double = 30.0
const STATUS_H : Double = 22.0
const HDR_H : Double = 26.0
const FOOTER_H : Double = 26.0
const SIDEBAR_W : Double = 260.0
const TH_H : Double = 26.0
const ROW_H : Double = 24.0

fn files_hdr_widths() -> Array[Double] {
  [26.0, 26.0, 26.0, 36.0, 7.0, -1.0, 54.0, 52.0, 54.0, 7.0, 88.0, 68.0, 80.0, 7.0, 130.0]
}

const HDR_FLEX_IDX : Int = 5
const HDR_SORT_IDX : Int = 10
const HDR_AMENU_IDX : Int = 0

/// Outer start x (relative to the header's left edge) of each item in a
/// `.flex_row` header with `padding: 0 6`, `gap: 4` and one growing child.
fn files_hdr_layout(hdr_w : Double) -> (Array[Double], Array[Double]) {
  let ws = files_hdr_widths()
  let fw0 = flex_width_of(hdr_w, ws, HDR_FLEX_IDX)
  let where_w = if fw0 > 8.0 { fw0 - 8.0 } else { 0.0 }
  let eff : Array[Double] = []
  for i = 0; i < ws.length(); i = i + 1 {
    eff.push(if i == HDR_FLEX_IDX { where_w } else { ws[i] })
  }
  let starts : Array[Double] = []
  let mut x = 6.0
  for i = 0; i < eff.length(); i = i + 1 {
    starts.push(x)
    x = x + eff[i] + 4.0
  }
  (starts, eff)
}

fn flex_width_of(hdr_w : Double, widths : Array[Double], flex_idx : Int) -> Double {
  let mut fixed_sum = 0.0
  for i = 0; i < widths.length(); i = i + 1 {
    if i != flex_idx {
      fixed_sum += widths[i]
    }
  }
  let gaps = (widths.length() - 1).to_double() * 4.0
  let fw0 = hdr_w - 12.0 - gaps - fixed_sum
  if fw0 > 0.0 { fw0 } else { 0.0 }
}

priv struct Rect {
  x : Double
  y : Double
  w : Double
  h : Double
}

fn rect_of(x : Double, y : Double, w : Double, h : Double) -> Rect {
  { x, y, w, h }
}

fn rect_intersects(a : Rect, b : Rect) -> Bool {
  a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y
}

#derive(Eq)
priv enum SplitNode {
  Leaf(Int)
  Branch(String, Double, SplitNode, SplitNode, Int)
}

#derive(Eq)
priv struct AreaState {
  id : Int
  editor : String
  sidebar : Bool
}

fn init_areas() -> Array[AreaState] {
  [
    { id: 1, editor: "Places", sidebar: true },
    { id: 2, editor: "Files", sidebar: true },
    { id: 3, editor: "Operations", sidebar: true },
  ]
}

fn init_split_tree() -> SplitNode {
  SplitNode::Branch(
    "v",
    0.2,
    SplitNode::Leaf(1),
    SplitNode::Branch("h", 0.74, SplitNode::Leaf(2), SplitNode::Leaf(3), 2),
    1,
  )
}

fn screen_rect_of(win_w : Double, win_h : Double) -> Rect {
  rect_of(0.0, TOP_H, win_w, win_h - TOP_H - STATUS_H)
}

priv struct ScreenLayout {
  leaves : Array[(Int, Rect)]
  dividers : Array[(Int, String, Rect, Rect)]
}

fn screen_layout_of(tree : SplitNode, win_w : Double, win_h : Double) -> ScreenLayout {
  let leaves : Array[(Int, Rect)] = []
  let dividers : Array[(Int, String, Rect, Rect)] = []
  collect_split(tree, screen_rect_of(win_w, win_h), leaves, dividers)
  { leaves, dividers }
}

fn collect_split(
  node : SplitNode,
  r : Rect,
  leaves : Array[(Int, Rect)],
  dividers : Array[(Int, String, Rect, Rect)],
) -> Unit {
  match node {
    SplitNode::Leaf(aid) => leaves.push((aid, r))
    SplitNode::Branch(axis, factor, a, b, sid) => {
      let f = factor.clamp(min=0.05, max=0.95)
      if axis == "v" {
        let w1 = @math.floor(r.w * f)
        collect_split(a, rect_of(r.x, r.y, w1, r.h), leaves, dividers)
        collect_split(b, rect_of(r.x + w1 + 2.0, r.y, r.w - w1 - 2.0, r.h), leaves, dividers)
        dividers.push((sid, axis, rect_of(r.x + w1 - 2.0, r.y, 6.0, r.h), rect_of(r.x + w1, r.y, 2.0, r.h)))
      } else {
        let h1 = @math.floor(r.h * f)
        collect_split(a, rect_of(r.x, r.y, r.w, h1), leaves, dividers)
        collect_split(b, rect_of(r.x, r.y + h1 + 2.0, r.w, r.h - h1 - 2.0), leaves, dividers)
        dividers.push((sid, axis, rect_of(r.x, r.y + h1 - 2.0, r.w, 6.0), rect_of(r.x, r.y + h1, r.w, 2.0)))
      }
    }
  }
}

fn find_branch_rect(node : SplitNode, sid : Int, r : Rect) -> Rect? {
  match node {
    SplitNode::Leaf(_) => None
    SplitNode::Branch(axis, factor, a, b, id) => {
      if id == sid {
        return Some(r)
      }
      let f = factor.clamp(min=0.05, max=0.95)
      if axis == "v" {
        let w1 = @math.floor(r.w * f)
        match find_branch_rect(a, sid, rect_of(r.x, r.y, w1, r.h)) {
          Some(found) => Some(found)
          None => find_branch_rect(b, sid, rect_of(r.x + w1 + 2.0, r.y, r.w - w1 - 2.0, r.h))
        }
      } else {
        let h1 = @math.floor(r.h * f)
        match find_branch_rect(a, sid, rect_of(r.x, r.y, r.w, h1)) {
          Some(found) => Some(found)
          None => find_branch_rect(b, sid, rect_of(r.x, r.y + h1 + 2.0, r.w, r.h - h1 - 2.0))
        }
      }
    }
  }
}

fn map_branch_factor(node : SplitNode, sid : Int, f : Double) -> SplitNode {
  match node {
    SplitNode::Leaf(_) => node
    SplitNode::Branch(axis, old_f, a, b, id) => {
      let nf = if id == sid { f.clamp(min=0.15, max=0.85) } else { old_f }
      SplitNode::Branch(axis, nf, map_branch_factor(a, sid, f), map_branch_factor(b, sid, f), id)
    }
  }
}

fn tree_leaves(node : SplitNode) -> Array[Int] {
  let out : Array[Int] = []
  match node {
    SplitNode::Leaf(aid) => out.push(aid)
    SplitNode::Branch(_, _, a, b, _) => {
      for x in tree_leaves(a) {
        out.push(x)
      }
      for x in tree_leaves(b) {
        out.push(x)
      }
    }
  }
  out
}

fn find_area(areas : Array[AreaState], id : Int) -> AreaState? {
  for a in areas {
    if a.id == id {
      return Some(a)
    }
  }
  None
}

fn split_area_pure(
  tree : SplitNode,
  areas : Array[AreaState],
  aid : Int,
  axis : String,
  new_id : Int,
  new_sid : Int,
) -> (SplitNode, Array[AreaState]) {
  let src = find_area(areas, aid)
  let new_tree = split_in_tree(tree, aid, axis, new_id, new_sid)
  let out_areas = areas.copy()
  let ed = match src {
    Some(a) => a.editor
    None => "Files"
  }
  let sb = match src {
    Some(a) => a.sidebar
    None => true
  }
  out_areas.push({ id: new_id, editor: ed, sidebar: sb })
  (new_tree, out_areas)
}

fn split_in_tree(tree : SplitNode, aid : Int, axis : String, new_id : Int, new_sid : Int) -> SplitNode {
  match tree {
    SplitNode::Leaf(x) =>
      if x == aid {
        SplitNode::Branch(axis, 0.5, SplitNode::Leaf(aid), SplitNode::Leaf(new_id), new_sid)
      } else {
        tree
      }
    SplitNode::Branch(ax, f, a, b, sid) =>
      SplitNode::Branch(ax, f, split_in_tree(a, aid, axis, new_id, new_sid), split_in_tree(b, aid, axis, new_id, new_sid), sid)
  }
}

/// Joins `aid` with a leaf sibling when possible; returns `(tree, areas, ok)`.
fn join_area_pure(tree : SplitNode, areas : Array[AreaState], aid : Int) -> (SplitNode, Array[AreaState], Bool) {
  if tree_leaves(tree).length() <= 1 {
    return (tree, areas, false)
  }
  let (new_tree, ok) = join_in_tree(tree, aid)
  if !ok {
    return (tree, areas, false)
  }
  let out_areas : Array[AreaState] = []
  for a in areas {
    if a.id != aid {
      out_areas.push(a)
    }
  }
  (new_tree, out_areas, true)
}

fn join_in_tree(tree : SplitNode, aid : Int) -> (SplitNode, Bool) {
  match tree {
    SplitNode::Leaf(_) => (tree, false)
    SplitNode::Branch(ax, f, a, b, sid) => {
      match (a, b) {
        (SplitNode::Leaf(x), SplitNode::Leaf(y)) => {
          if x == aid {
            return (b, true)
          }
          if y == aid {
            return (a, true)
          }
        }
        _ => ()
      }
      let (na, oka) = join_in_tree(a, aid)
      if oka {
        return (SplitNode::Branch(ax, f, na, b, sid), true)
      }
      let (nb, okb) = join_in_tree(b, aid)
      if okb {
        return (SplitNode::Branch(ax, f, a, nb, sid), true)
      }
      (tree, false)
    }
  }
}

fn set_area_editor_pure(areas : Array[AreaState], aid : Int, ed : String) -> Array[AreaState] {
  let out : Array[AreaState] = []
  for a in areas {
    if a.id == aid {
      out.push({ ..a, editor: ed })
    } else {
      out.push(a)
    }
  }
  out
}

fn set_area_sidebar_pure(areas : Array[AreaState], aid : Int, open : Bool) -> Array[AreaState] {
  let out : Array[AreaState] = []
  for a in areas {
    if a.id == aid {
      out.push({ ..a, sidebar: open })
    } else {
      out.push(a)
    }
  }
  out
}

priv struct RegionLayout {
  header : Rect?
  footer : Rect?
  sidebar : Rect?
  main : Rect
}

/// Local region rectangles inside an area of size `w` x `h`, following
/// `KINDS` order and non-overlap cuts from `screen.rs`.
fn region_layout_of(
  w : Double,
  h : Double,
  has_header : Bool,
  has_footer : Bool,
  has_sidebar : Bool,
) -> RegionLayout {
  let mut rem = rect_of(0.0, 0.0, w, h)
  let mut hdr : Rect? = None
  let mut ftr : Rect? = None
  let mut side : Rect? = None
  // header (non-overlap, top)
  if has_header {
    let hh = if HDR_H < rem.h { HDR_H } else { rem.h }
    let r = rect_of(rem.x, rem.y, rem.w, if hh > 0.0 { hh } else { 0.0 })
    hdr = Some(r)
    rem = rect_of(rem.x, rem.y + r.h, rem.w, rem.h - r.h)
  }
  // footer (non-overlap, bottom)
  if has_footer {
    let fh = if FOOTER_H < rem.h { FOOTER_H } else { rem.h }
    let fh2 = if fh > 0.0 { fh } else { 0.0 }
    let r = rect_of(rem.x, rem.y + rem.h - fh2, rem.w, fh2)
    ftr = Some(r)
    rem = rect_of(rem.x, rem.y, rem.w, rem.h - fh2)
  }
  // sidebar (non-overlap, right, width 260)
  if has_sidebar {
    let sw0 = if SIDEBAR_W < rem.w { SIDEBAR_W } else { rem.w }
    let sw = if sw0 > 0.0 { sw0 } else { 0.0 }
    let r = rect_of(rem.x + rem.w - sw, rem.y, sw, rem.h)
    side = Some(r)
    rem = rect_of(rem.x, rem.y, rem.w - sw, rem.h)
  }
  { header: hdr, footer: ftr, sidebar: side, main: rem }
}

fn area_window_main_rect(r : Rect, has_footer : Bool, has_sidebar : Bool) -> Rect {
  let loc = region_layout_of(r.w, r.h, true, has_footer, has_sidebar).main
  rect_of(r.x + loc.x, r.y + loc.y, loc.w, loc.h)
}

fn screen_layout_max(
  tree : SplitNode,
  win_w : Double,
  win_h : Double,
  max_id : Int?,
) -> ScreenLayout {
  match max_id {
    Some(aid) => ({ leaves: [(aid, screen_rect_of(win_w, win_h))], dividers: [] })
    None => screen_layout_of(tree, win_w, win_h)
  }
}

fn grid_cols_for_width(list_w : Double, thumb : Double) -> Int {
  let c = @math.floor((list_w - 10.0) / (thumb + 22.0))
  c.to_int().max(1)
}

fn grid_cell_height(thumb : Double) -> Double {
  thumb * 0.75 + 32.0
}

/// Window-coordinate rectangles of the visible items of a Files area's list
/// (`{p}-it{k}`), matching the DOM styles in `view_files.mbt` exactly.
fn item_window_rects(
  r : Rect,
  area_state : AreaState,
  view_is_grid : Bool,
  items_len : Int,
  thumb : Double,
) -> Array[Rect] {
  let out : Array[Rect] = []
  if items_len <= 0 || area_state.editor != "Files" {
    return out
  }
  let ml = area_window_main_rect(r, true, area_state.sidebar)
  if !view_is_grid {
    for k = 0; k < items_len; k = k + 1 {
      out.push(rect_of(ml.x, ml.y + TH_H + k.to_double() * ROW_H, ml.w, ROW_H))
    }
  } else {
    let wc = thumb + 16.0
    let hc = grid_cell_height(thumb)
    let cols = grid_cols_for_width(ml.w, thumb)
    for k = 0; k < items_len; k = k + 1 {
      let row = k / cols
      let col = k % cols
      out.push(
        rect_of(
          ml.x + 8.0 + col.to_double() * (wc + 6.0),
          ml.y + 8.0 + row.to_double() * (hc + 6.0),
          wc,
          hc,
        ),
      )
    }
  }
  out
}
