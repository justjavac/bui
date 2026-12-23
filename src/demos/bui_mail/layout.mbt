priv struct Rect {
  x : Double
  y : Double
  w : Double
  h : Double
}

fn rect_right(r : Rect) -> Double {
  r.x + r.w
}

fn rect_bottom(r : Rect) -> Double {
  r.y + r.h
}

fn point_in_rect(px : Double, py : Double, r : Rect) -> Bool {
  px >= r.x && px <= rect_right(r) && py >= r.y && py <= rect_bottom(r)
}

#derive(Eq)
priv enum Split {
  Leaf(Int, EditorKind)
  Branch(Int, Axis, Double, Split, Split)
}

priv struct AreaRect {
  uid : Int
  editor : EditorKind
  rect : Rect
}

priv struct DividerGeom {
  node_id : Int
  axis : Axis
  bar : Rect
  parent : Rect
  factor : Double
}

priv struct AreaRegions {
  header : Rect
  toolbar : Rect?
  sidebar : Rect?
  main : Rect
}

const SPLIT_BORDER : Double = 2.0
const HEADER_H : Double = 26.0
const TOOLBAR_W : Double = 76.0

fn init_split() -> Split {
  Branch(1, AxV, 0.2, Leaf(1, EdFolders), Branch(2, AxV, 0.44, Leaf(2, EdMessages), Leaf(3, EdReader)))
}

fn walk_split(s : Split, r : Rect, areas : Array[AreaRect], divs : Array[DividerGeom]) -> Unit {
  match s {
    Leaf(uid, ed) => {
      if r.w > 0.0 && r.h > 0.0 {
        areas.push({ uid, editor: ed, rect: r })
      }
    }
    Branch(nid, axis, factor, first, second) => {
      let f = factor.clamp(min=0.15, max=0.85)
      if axis == AxV {
        let usable = (r.w - SPLIT_BORDER).max(1.0)
        let w1 = (usable * f).floor()
        let w2 = (r.w - w1 - SPLIT_BORDER).max(0.0)
        let bar : Rect = { x: r.x + w1, y: r.y, w: SPLIT_BORDER, h: r.h }
        divs.push({ node_id: nid, axis, bar, parent: r, factor: f })
        walk_split(first, { x: r.x, y: r.y, w: w1, h: r.h }, areas, divs)
        walk_split(second, { x: r.x + w1 + SPLIT_BORDER, y: r.y, w: w2, h: r.h }, areas, divs)
      } else {
        let usable = (r.h - SPLIT_BORDER).max(1.0)
        let h1 = (usable * f).floor()
        let h2 = (r.h - h1 - SPLIT_BORDER).max(0.0)
        let bar : Rect = { x: r.x, y: r.y + h1, w: r.w, h: SPLIT_BORDER }
        divs.push({ node_id: nid, axis, bar, parent: r, factor: f })
        walk_split(first, { x: r.x, y: r.y, w: r.w, h: h1 }, areas, divs)
        walk_split(second, { x: r.x, y: r.y + h1 + SPLIT_BORDER, w: r.w, h: h2 }, areas, divs)
      }
    }
  }
}

fn compute_screen_layout(tree : Split, screen : Rect) -> (Array[AreaRect], Array[DividerGeom]) {
  let areas : Array[AreaRect] = []
  let divs : Array[DividerGeom] = []
  walk_split(tree, screen, areas, divs)
  (areas, divs)
}

fn sidebar_size(ed : EditorKind) -> Double {
  match ed {
    EdFolders => 230.0
    EdReader => 210.0
    EdMessages => 0.0
  }
}

fn area_regions(ed : EditorKind, r : Rect, side_on : Bool) -> AreaRegions {
  let mut rem = r
  let header : Rect = { x: rem.x, y: rem.y, w: rem.w, h: HEADER_H.min(rem.h.max(0.0)) }
  rem = { x: rem.x, y: rem.y + HEADER_H, w: rem.w, h: (rem.h - HEADER_H).max(0.0) }
  let mut toolbar : Rect? = None
  if ed == EdMessages {
    let tw = TOOLBAR_W.min(rem.w.max(0.0))
    toolbar = Some({ x: rem.x, y: rem.y, w: tw, h: rem.h })
    rem = { x: rem.x + tw, y: rem.y, w: (rem.w - tw).max(0.0), h: rem.h }
  }
  let mut sidebar : Rect? = None
  if side_on && ed != EdMessages {
    let sw = sidebar_size(ed).min(rem.w.max(0.0))
    sidebar = Some({ x: rem.x + rem.w - sw, y: rem.y, w: sw, h: rem.h })
    rem = { x: rem.x, y: rem.y, w: (rem.w - sw).max(0.0), h: rem.h }
  }
  { header, toolbar, sidebar, main: rem }
}

fn side_on_for(ed : EditorKind, sides : (Bool, Bool)) -> Bool {
  match ed {
    EdFolders => sides.0
    EdReader => sides.1
    EdMessages => false
  }
}

fn leaf_order(tree : Split) -> Array[(Int, EditorKind)] {
  let out : Array[(Int, EditorKind)] = []
  fn go(s : Split) {
    match s {
      Leaf(uid, ed) => out.push((uid, ed))
      Branch(_, _, _, a, b) => {
        go(a)
        go(b)
      }
    }
  }
  go(tree)
  out
}

fn editor_k_for(tree : Split, uid : Int) -> Int {
  let order = leaf_order(tree)
  let mut target_ed = EdFolders
  for pair in order {
    if pair.0 == uid { target_ed = pair.1 }
  }
  let mut k = 0
  for pair in order {
    if pair.0 == uid { return k }
    if pair.1 == target_ed { k = k + 1 }
  }
  k
}

fn aid(k : Int, base : String) -> String {
  if k == 0 { base } else { base + "-" + k.to_string() }
}

fn area_rect_by_uid(tree : Split, uid : Int, screen : Rect) -> Rect? {
  let (areas, _) = compute_screen_layout(tree, screen)
  for a in areas {
    if a.uid == uid { return Some(a.rect) }
  }
  None
}

fn split_tree(tree : Split, target_uid : Int, axis : Axis, factor : Double, new_uid : Int, new_node_id : Int) -> Split {
  match tree {
    Leaf(uid, ed) =>
      if uid == target_uid {
        Branch(new_node_id, axis, factor, Leaf(uid, ed), Leaf(new_uid, ed))
      } else {
        tree
      }
    Branch(nid, ax, f, a, b) =>
      Branch(nid, ax, f, split_tree(a, target_uid, axis, factor, new_uid, new_node_id), split_tree(b, target_uid, axis, factor, new_uid, new_node_id))
  }
}

fn join_tree_inner(tree : Split, target_uid : Int) -> (Split, Bool) {
  match tree {
    Leaf(_, _) => (tree, false)
    Branch(nid, ax, f, a, b) => {
      match a {
        Leaf(uid, _) if uid == target_uid => return (b, true)
        _ => ()
      }
      match b {
        Leaf(uid, _) if uid == target_uid => return (a, true)
        _ => ()
      }
      let (a2, done_a) = join_tree_inner(a, target_uid)
      if done_a {
        return (Branch(nid, ax, f, a2, b), true)
      }
      let (b2, done_b) = join_tree_inner(b, target_uid)
      if done_b {
        return (Branch(nid, ax, f, a, b2), true)
      }
      (tree, false)
    }
  }
}

fn join_tree(tree : Split, target_uid : Int) -> Split {
  join_tree_inner(tree, target_uid).0
}

fn set_tree_factor(tree : Split, node_id : Int, factor : Double) -> Split {
  let f = factor.clamp(min=0.15, max=0.85)
  match tree {
    Leaf(_, _) => tree
    Branch(nid, ax, old_f, a, b) =>
      if nid == node_id {
        Branch(nid, ax, f, a, b)
      } else {
        Branch(nid, ax, old_f, set_tree_factor(a, node_id, f), set_tree_factor(b, node_id, f))
      }
  }
}

fn set_tree_editor(tree : Split, target_uid : Int, ed : EditorKind) -> Split {
  match tree {
    Leaf(uid, old_ed) => if uid == target_uid { Leaf(uid, ed) } else { Leaf(uid, old_ed) }
    Branch(nid, ax, f, a, b) => Branch(nid, ax, f, set_tree_editor(a, target_uid, ed), set_tree_editor(b, target_uid, ed))
  }
}

fn serialize_split(t : Split) -> String {
  match t {
    Leaf(_, ed) => editor_name(ed)
    Branch(_, axis, factor, a, b) => {
      let tag = if axis == AxV { "v(" } else { "h(" }
      tag + @demos.fmt_fixed(factor, 6) + "," + serialize_split(a) + "," + serialize_split(b) + ")"
    }
  }
}

fn p_skip_ws(chars : Array[Char], pos : Ref[Int]) -> Unit {
  while pos.val < chars.length() {
    let c = chars[pos.val]
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      pos.val = pos.val + 1
    } else {
      break
    }
  }
}

fn p_expect(chars : Array[Char], pos : Ref[Int], want : Char) -> Bool {
  p_skip_ws(chars, pos)
  if pos.val < chars.length() && chars[pos.val] == want {
    pos.val = pos.val + 1
    true
  } else {
    false
  }
}

fn p_item(
  chars : Array[Char],
  pos : Ref[Int],
  uid_c : Ref[Int],
  nid_c : Ref[Int],
  ok : Ref[Bool]
) -> Split {
  p_skip_ws(chars, pos)
  if pos.val >= chars.length() {
    ok.val = false
    return Leaf(0, EdFolders)
  }
  let first = chars[pos.val]
  if first == 'v' || first == 'h' {
    let save = pos.val
    pos.val = pos.val + 1
    if p_expect(chars, pos, '(') {
      let nid = nid_c.val
      nid_c.val = nid_c.val + 1
      let sb = StringBuilder()
      while pos.val < chars.length() && chars[pos.val] != ',' {
        sb.write_char(chars[pos.val])
        pos.val = pos.val + 1
      }
      let factor = match @demos.parse_double(sb.to_string().trim().to_owned()) {
        Some(v) => v
        None => {
          ok.val = false
          0.5
        }
      }
      if !p_expect(chars, pos, ',') { ok.val = false }
      let a = p_item(chars, pos, uid_c, nid_c, ok)
      if !p_expect(chars, pos, ',') { ok.val = false }
      let b = p_item(chars, pos, uid_c, nid_c, ok)
      if !p_expect(chars, pos, ')') { ok.val = false }
      let axis = if first == 'v' { AxV } else { AxH }
      return Branch(nid, axis, factor, a, b)
    } else {
      pos.val = save
    }
  }
  let sb = StringBuilder()
  while pos.val < chars.length() && chars[pos.val] != ',' && chars[pos.val] != ')' {
    sb.write_char(chars[pos.val])
    pos.val = pos.val + 1
  }
  let name = sb.to_string().trim().to_owned()
  match editor_from_name(name) {
    Some(ed) => {
      let uid = uid_c.val
      uid_c.val = uid_c.val + 1
      Leaf(uid, ed)
    }
    None => {
      ok.val = false
      Leaf(0, EdFolders)
    }
  }
}

fn parse_split(text : String) -> Split? {
  let chars = text.to_array()
  let pos = Ref(0)
  let uid_c = Ref(1)
  let nid_c = Ref(1)
  let ok = Ref(true)
  let t = p_item(chars, pos, uid_c, nid_c, ok)
  p_skip_ws(chars, pos)
  if pos.val != chars.length() { ok.val = false }
  if ok.val { Some(t) } else { None }
}
