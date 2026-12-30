// Folio TEA state, editing state machine, Split tree and pure update helpers.

#derive(Eq)
priv enum Tab {
  Home
  Insert
  Layout
  Review
}

#derive(Eq)
priv enum Side {
  Closed
  Find
  Comments
}

#derive(Eq)
priv enum Mark {
  LeftMargin
  RightMargin
  First
  Indent
}

#derive(Eq)
priv enum Split {
  Leaf(Int)
  V(Double, Split, Split)
  H(Double, Split, Split)
}

#derive(Eq)
priv struct AreaConf {
  id : Int
  editor : String
}

#derive(Eq)
priv struct Snap {
  doc : Doc
  caret : Pos
  anchor : Pos
}

#derive(Eq)
priv struct Model {
  doc : Doc
  caret : Pos
  anchor : Pos
  pending : Fmt?
  tab : Tab
  side : Side
  zoom : Double
  query : String
  with_text : String
  case_sensitive : Bool
  current : Int
  spelling : Bool
  ruler : Bool
  draft : String
  rows : Int
  cols : Int
  status : String
  undo : Array[Snap]
  redo : Array[Snap]
  typing : Bool
  dragging : Bool
  ruler_drag : Mark?
  follow : Bool
  clipboard : String
  last_export : String
  export_count : Int
  focus_field : String
  hover_w : String
  swatch_open : String
  shift_held : Bool
  last_click_ms : Int
  last_mx : Double
  last_my : Double
  click_streak : Int
  tree : Split
  areas : Array[AreaConf]
  active_area : Int
  maximized : Int?
  win_w : Double
  win_h : Double
  scroll_y : Double
  drag_split_idx : Int
  num_drag_id : String
  num_drag_x : Double
  num_drag_val : Double
}

priv enum Msg {
  KeyDown(@common.Keyboard)
  KeyUp(@common.Keyboard)
  Resize(Double, Double)
  SetTab(Tab)
  SetSide(Side)
  ToggleSpell
  ToggleRuler
  ToggleBold
  ToggleItalic
  ToggleUnder
  ToggleStrike
  ClearColors
  SetAlign(Align)
  ToggleList(PList)
  Outdent
  Indent
  InsertTableMsg
  InsertBreakMsg
  InsertDateMsg
  InsertRuleMsg
  SetRows(Double)
  SetCols(Double)
  SetSizePt(Double)
  StyleSelect(String)
  FontSelect(String)
  MarginsSelect(String)
  OrientSelect(String)
  SpacingSlide(Double)
  ZoomSlide(Double)
  SwatchToggle(String)
  SwatchPickFor(String, Int)
  FixAll
  OpenFindMsg
  FindInput(String)
  WithInput(String)
  CaseToggle(Bool)
  FindPrevMsg
  FindNextMsg
  ReplaceOneMsg
  ReplaceAllMsg
  DraftInput(String)
  PostCommentMsg
  ResolveComment(Int)
  NoteJump(Int)
  CellInput(Int, Int, String)
  AddRowMsg(Int)
  NavJump(Int)
  ExportMsg
  UndoMsg
  RedoMsg
  HoverW(String)
  FocusField(String)
  BlurField(String)
  PageDown(Int, Double, Double)
  PageMove(Double, Double)
  PageUp
  WheelPages(Double)
  RulerDown(Int, Double, Double)
  RulerMove(Double)
  RulerUp
  SplitDragDown(Int)
  SplitDragMove(Double, Double)
  SplitDragUp
  SplitAreaMsg(Int, Bool)
  JoinAreaMsg(Int)
  MaxAreaMsg(Int)
  CycleEditorMsg(Int)
  SetActiveArea(Int)
  AnyMouseUp
  NumScrubDown(String, Double)
  NumScrubMove(Double)
  NumScrubUp
  NumStep(String, Int)
}

const EXPORT_PATH : String = "/tmp/folio-export.md"

fn init_model() -> Model {
  {
    doc: sample(),
    caret: { b: 2, o: 0 },
    anchor: { b: 2, o: 0 },
    pending: None,
    tab: Tab::Home,
    side: Side::Closed,
    zoom: 1.0,
    query: "",
    with_text: "",
    case_sensitive: false,
    current: 0,
    spelling: false,
    ruler: true,
    draft: "",
    rows: 3,
    cols: 3,
    status: "Ready",
    undo: [],
    redo: [],
    typing: false,
    dragging: false,
    ruler_drag: None,
    follow: false,
    clipboard: "",
    last_export: "",
    export_count: 0,
    focus_field: "",
    hover_w: "",
    swatch_open: "",
    shift_held: false,
    last_click_ms: -10000,
    last_mx: 0.0,
    last_my: 0.0,
    click_streak: 0,
    tree: Split::V(0.17, Split::Leaf(0), Split::Leaf(1)),
    areas: [{ id: 0, editor: "Navigator" }, { id: 1, editor: "Document" }],
    active_area: 1,
    maximized: None,
    win_w: 1440.0,
    win_h: 900.0,
    scroll_y: 0.0,
    drag_split_idx: -1,
    num_drag_id: "",
    num_drag_x: 0.0,
    num_drag_val: 0.0,
  }
}

fn sel_range(m : Model) -> (Pos, Pos) {
  if pos_cmp(m.caret, m.anchor) <= 0 {
    (m.caret, m.anchor)
  } else {
    (m.anchor, m.caret)
  }
}

fn snap_of(m : Model) -> Snap {
  { doc: m.doc, caret: m.caret, anchor: m.anchor }
}

fn push_undo(m : Model) -> Model {
  let u : Array[Snap] = []
  let start = if m.undo.length() >= 200 { m.undo.length() - 199 } else { 0 }
  for i = start; i < m.undo.length(); i = i + 1 {
    u.push(m.undo[i])
  }
  u.push(snap_of(m))
  { ..m, undo: u, redo: [] }
}

fn edit_m(m : Model) -> Model {
  let m1 = push_undo(m)
  { ..m1, typing: false }
}

fn pop_snap(arr : Array[Snap]) -> (Array[Snap], Snap?) {
  if arr.length() == 0 {
    return (arr, None)
  }
  let out : Array[Snap] = []
  for i = 0; i < arr.length() - 1; i = i + 1 {
    out.push(arr[i])
  }
  (out, Some(arr[arr.length() - 1]))
}

fn do_undo(m : Model, back : Bool) -> Model {
  let (from, item) = if back { pop_snap(m.undo) } else { pop_snap(m.redo) }
  match item {
    None => { ..m, typing: false }
    Some(s) => {
      let cur = snap_of(m)
      let to_arr : Array[Snap] = []
      if back {
        for x in m.redo { to_arr.push(x) }
      } else {
        for x in m.undo { to_arr.push(x) }
      }
      to_arr.push(cur)
      {
        ..m,
        doc: s.doc,
        caret: s.caret,
        anchor: s.anchor,
        undo: if back { from } else { to_arr },
        redo: if back { to_arr } else { from },
        status: if back { "Undone" } else { "Redone" },
        typing: false,
        follow: true,
      }
    }
  }
}

fn place_caret(m : Model, p : Pos, ext : Bool) -> Model {
  {
    ..m,
    caret: p,
    anchor: if ext { m.anchor } else { p },
    pending: None,
    typing: false,
  }
}

fn moved_pos(d : Doc, p : Pos, forward : Bool, word : Bool) -> Pos {
  let len = doc_len_of(d, p.b)
  if forward && p.o >= len {
    return match doc_step(d, p.b, true) {
      Some(nb) => { b: nb, o: 0 }
      None => p
    }
  }
  if !forward && p.o == 0 {
    return match doc_step(d, p.b, false) {
      Some(nb) => ({ b: nb, o: doc_len_of(d, nb) })
      None => p
    }
  }
  if !word {
    return { b: p.b, o: if forward { p.o + 1 } else { p.o - 1 } }
  }
  let cs = match doc_para(d, p.b) {
    Some(para) => para_text(para).to_array()
    None => []
  }
  let mut o = p.o
  if forward {
    while o < cs.length() && !is_alnum_char(cs[o]) {
      o = o + 1
    }
    while o < cs.length() && is_alnum_char(cs[o]) {
      o = o + 1
    }
  } else {
    while o > 0 && !is_alnum_char(cs[o - 1]) {
      o = o - 1
    }
    while o > 0 && is_alnum_char(cs[o - 1]) {
      o = o - 1
    }
  }
  { b: p.b, o }
}

fn press_pos(m : Model, p : Pos, clicks : Int, shift : Bool) -> Model {
  match clicks {
    2 => {
      let cs = match doc_para(m.doc, p.b) {
        Some(para) => para_text(para).to_array()
        None => []
      }
      let po = p.o.clamp(min=0, max=cs.length())
      let mut a = po
      while a > 0 && is_word_char(cs[a - 1]) {
        a = a - 1
      }
      let mut z = po
      while z < cs.length() && is_word_char(cs[z]) {
        z = z + 1
      }
      let m1 = place_caret(m, { b: p.b, o: a }, false)
      { ..m1, caret: { b: p.b, o: z } }
    }
    3 => {
      let m1 = place_caret(m, { b: p.b, o: 0 }, false)
      { ..m1, caret: { b: p.b, o: doc_len_of(m.doc, p.b) } }
    }
    _ => {
      let m1 = place_caret(m, p, shift)
      { ..m1, dragging: true }
    }
  }
}

fn cut_selection_m(m : Model, doc_changed : Bool) -> (Model, Pos) {
  let (a, z) = sel_range(m)
  if pos_cmp(a, z) == 0 {
    return (m, a)
  }
  let m1 = if doc_changed { m } else { push_undo(m) }
  let (d2, p) = doc_delete(m1.doc, a, z)
  let m2 = place_caret({ ..m1, doc: d2 }, p, false)
  (m2, p)
}

fn type_text_m(m : Model, s : String) -> Model {
  let (a, z) = sel_range(m)
  let m1 = if m.typing && pos_cmp(a, z) == 0 { m } else { push_undo(m) }
  let (m2, p) = cut_selection_m(m1, true)
  let fmt = match m2.pending {
    Some(f) => f
    None =>
      match doc_para(m2.doc, p.b) {
        Some(para) => para_fmt_at(para, p.o)
        None => fmt_default()
      }
  }
  let (d2, end) = doc_insert_text(m2.doc, p, s, fmt)
  let pend = m2.pending
  let m3 = place_caret({ ..m2, doc: d2 }, end, false)
  { ..m3, pending: pend, typing: s != " ", follow: true }
}

fn backspace_m(m : Model, forward : Bool, word : Bool) -> Model {
  let (a, z) = sel_range(m)
  if pos_cmp(a, z) != 0 {
    let (m2, _) = cut_selection_m(m, false)
    return { ..m2, follow: true }
  }
  let other = moved_pos(m.doc, a, forward, word)
  if pos_cmp(other, a) == 0 {
    return m
  }
  let from = pos_min(a, other)
  let to = pos_max(a, other)
  let m1 = edit_m(m)
  let (d2, p) = doc_delete(m1.doc, from, to)
  let m2 = place_caret({ ..m1, doc: d2 }, p, false)
  { ..m2, follow: true }
}

fn enter_m(m : Model, page_break : Bool) -> Model {
  let m1 = edit_m(m)
  let mut doc = m1.doc
  let mut at = m1.caret
  let (a, z) = sel_range(m1)
  if pos_cmp(a, z) != 0 {
    let (d1, p) = doc_delete(doc, a, z)
    doc = d1
    at = p
  }
  let (d2, p2) = doc_split(doc, at)
  doc = d2
  if page_break {
    match doc_para(doc, p2.b) {
      Some(np) =>
        doc = { ..doc, blocks: set_block_at(doc.blocks, p2.b, BPara({ ..np, page_break: true })) }
      None => ()
    }
  }
  let m2 = place_caret({ ..m1, doc }, p2, false)
  {
    ..m2,
    follow: true,
    status: if page_break { "Page break" } else { m.status },
  }
}

fn paras_m(m : Model, f : (Para) -> Para) -> Model {
  let (a, z) = sel_range(m)
  let m1 = edit_m(m)
  let mut doc = m1.doc
  for b = a.b; b <= z.b; b = b + 1 {
    match doc_para(doc, b) {
      Some(p) => doc = { ..doc, blocks: set_block_at(doc.blocks, b, BPara(f(p))) }
      None => ()
    }
  }
  { ..m1, doc }
}

fn format_m(m : Model, f : (Fmt) -> Fmt) -> Model {
  format_m_snap(m, f, true)
}

fn format_m_snap(m : Model, f : (Fmt) -> Fmt, snap : Bool) -> Model {
  let (a, z) = sel_range(m)
  if pos_cmp(a, z) == 0 {
    let cur = match m.pending {
      Some(pf) => pf
      None =>
        match doc_para(m.doc, a.b) {
          Some(p) => para_fmt_at(p, a.o)
          None => fmt_default()
        }
    }
    return { ..m, pending: Some(f(cur)) }
  }
  let m1 = if snap { edit_m(m) } else { { ..m, typing: false } }
  let mut doc = m1.doc
  for b = a.b; b <= z.b; b = b + 1 {
    match doc_para(doc, b) {
      Some(p) => {
        let s = if b == a.b { a.o } else { 0 }
        let e = if b == z.b { z.o } else { para_len(p) }
        doc = { ..doc, blocks: set_block_at(doc.blocks, b, BPara(para_format(p, s, e, f))) }
      }
      None => ()
    }
  }
  { ..m1, doc }
}

fn current_fmt_para(m : Model) -> (Fmt, Para?) {
  let (a, _) = sel_range(m)
  let para = doc_para(m.doc, a.b)
  let fmt = match m.pending {
    Some(pf) => pf
    None =>
      match para {
        Some(p) =>
          para_fmt_at(p, if pos_cmp(m.caret, m.anchor) == 0 { a.o } else { a.o + 1 })
        None => fmt_default()
      }
  }
  (fmt, para)
}

fn toggle_fmt_m(m : Model, pick : (Fmt) -> Bool, make : (Fmt, Bool) -> Fmt) -> Model {
  let cur = current_fmt_para(m).0
  let on = !pick(cur)
  format_m(m, fn(f) { make(f, on) })
}

fn insert_table_m(m : Model) -> Model {
  let rows = m.rows.max(1)
  let cols = m.cols.max(1)
  let at = m.caret.b + 1
  let m1 = edit_m(m)
  let d1 = doc_insert_table_at(m1.doc, at, rows, cols)
  let m2 = place_caret({ ..m1, doc: d1 }, { b: at + 1, o: 0 }, false)
  { ..m2, status: "Inserted a " + rows.to_string() + " x " + cols.to_string() + " table" }
}

fn find_step_m(m : Model, by : Int) -> Model {
  let hits = doc_find(m.doc, m.query, m.case_sensitive)
  if hits.is_empty() {
    return { ..m, status: "No match for \u{201c}" + m.query + "\u{201d}" }
  }
  let n = hits.length()
  let raw = (m.current + by) % n
  let cur = if raw < 0 { raw + n } else { raw }
  let (b, s, e) = hits[cur]
  let m1 = place_caret(m, { b, o: s }, false)
  {
    ..m1,
    caret: { b, o: e },
    current: cur,
    follow: true,
    status: "Match " + (cur + 1).to_string() + " of " + n.to_string(),
  }
}

fn replace_m(m : Model, all : Bool) -> Model {
  let hits = doc_find(m.doc, m.query, m.case_sensitive)
  if hits.is_empty() {
    return m
  }
  let mp = edit_m(m)
  let (d2, count) = replace_doc_matches(mp.doc, m.query, m.case_sensitive, m.with_text, all, m.current)
  let m3 = place_caret({ ..mp, doc: d2 }, pos_min(m.caret, doc_last_pos(d2)), false)
  { ..m3, status: "Replaced " + count.to_string() }
}

fn fix_spelling_m(m : Model) -> Model {
  let (d2, fixed) = fix_doc_spelling(m.doc)
  let mp = push_undo({ ..m, typing: false })
  let m2 = place_caret({ ..mp, doc: d2 }, pos_min(m.caret, doc_last_pos(d2)), false)
  { ..m2, status: "Fixed " + fixed.to_string() + " spellings" }
}

fn export_m(m : Model) -> Model {
  let md = doc_markdown(m.doc)
  { ..m, last_export: md, export_count: m.export_count + 1, status: "Exported to " + EXPORT_PATH }
}

fn jump_caret_m(m : Model, b : Int) -> Model {
  let m1 = place_caret(m, { b, o: 0 }, false)
  { ..m1, follow: true }
}

fn copy_sel_m(m : Model) -> Model {
  let (a, z) = sel_range(m)
  if pos_cmp(a, z) == 0 {
    m
  } else {
    { ..m, clipboard: doc_text_between(m.doc, a, z) }
  }
}

fn round_quarter(v : Double) -> Double {
  @math.floor(v * 4.0 + 0.5) / 4.0
}

fn ruler_to_doc(d : Doc, mark : Mark, x_in_ruler : Double, ruler_x : Double, zoom : Double, caret_b : Int) -> Doc {
  let cm_px = CM * zoom
  let width = if d.landscape { 29.7 } else { 21.0 }
  let cm = ((x_in_ruler - ruler_x) / cm_px).clamp(min=0.0, max=width)
  let ml = d.margin_l
  let mr = d.margin_r
  match mark {
    Mark::LeftMargin => {
      let v = round_quarter(cm).clamp(min=0.5, max=width - mr - 3.0)
      { ..d, margin_l: v }
    }
    Mark::RightMargin => {
      let v = round_quarter(width - cm).clamp(min=0.5, max=width - ml - 3.0)
      { ..d, margin_r: v }
    }
    Mark::Indent | Mark::First => {
      match doc_para(d, caret_b) {
        Some(p) => {
          let v = round_quarter(cm - ml).clamp(min=-ml, max=width - ml - mr - 2.0)
          let np = if mark == Mark::Indent {
            { ..p, first: p.first + p.indent - v, indent: v.max(0.0) }
          } else {
            { ..p, first: v - p.indent }
          }
          { ..d, blocks: set_block_at(d.blocks, caret_b, BPara(np)) }
        }
        None => d
      }
    }
  }
}

// ---- Split tree and Blender region geometry --------------------------------

#derive(Eq)
priv struct Rect4 {
  x : Double
  y : Double
  w : Double
  h : Double
}

#derive(Eq)
priv struct DocRegions {
  header : Rect4
  ruler : Rect4
  footer : Rect4
  sidebar : Rect4
  main : Rect4
}

#derive(Eq)
priv struct SplitDiv {
  idx : Int
  vertical : Bool
  x : Double
  y : Double
  w : Double
  h : Double
  parent_x : Double
  parent_y : Double
  parent_w : Double
  parent_h : Double
}

fn area_editor_in(areas : Array[AreaConf], id : Int) -> String {
  for a in areas {
    if a.id == id {
      return a.editor
    }
  }
  "Document"
}

fn area_ids_in_tree(tree : Split) -> Array[Int] {
  match tree {
    Split::Leaf(id) => [id]
    Split::V(_, a, b) | Split::H(_, a, b) =>
      cat_arr(area_ids_in_tree(a), area_ids_in_tree(b))
  }
}

fn primary_doc_area(m : Model) -> Int {
  let ids = area_ids_in_tree(m.tree)
  let mut best = -1
  for id in ids {
    if area_editor_in(m.areas, id) == "Document" {
      if best < 0 || id < best {
        best = id
      }
    }
  }
  if best >= 0 {
    best
  } else if ids.length() > 0 {
    ids[0]
  } else {
    0
  }
}

#derive(Eq)
priv struct AreaRect {
  id : Int
  x : Double
  y : Double
  w : Double
  h : Double
}

fn collect_area_rects(tree : Split, x : Double, y : Double, w : Double, h : Double, out : Array[AreaRect]) -> Unit {
  match tree {
    Split::Leaf(id) => out.push({ id, x, y, w, h })
    Split::V(f0, a, b) => {
      let f = f0.clamp(min=0.15, max=0.85)
      let w1 = ((w - 2.0) * f).max(20.0)
      let w2 = (w - 2.0 - w1).max(20.0)
      collect_area_rects(a, x, y, w1, h, out)
      collect_area_rects(b, x + w1 + 2.0, y, w2, h, out)
    }
    Split::H(f0, a, b) => {
      let f = f0.clamp(min=0.15, max=0.85)
      let h1 = ((h - 2.0) * f).max(20.0)
      let h2 = (h - 2.0 - h1).max(20.0)
      collect_area_rects(a, x, y, w, h1, out)
      collect_area_rects(b, x, y + h1 + 2.0, w, h2, out)
    }
  }
}

fn area_rects(m : Model) -> Array[AreaRect] {
  match m.maximized {
    Some(mid) => {
      let ids = area_ids_in_tree(m.tree)
      if ids.contains(mid) {
        return [{ id: mid, x: 0.0, y: 0.0, w: m.win_w, h: m.win_h }]
      }
    }
    None => ()
  }
  let out : Array[AreaRect] = []
  collect_area_rects(m.tree, 0.0, 0.0, m.win_w, m.win_h, out)
  out
}

fn find_area_rect(m : Model, id : Int) -> AreaRect {
  for r in area_rects(m) {
    if r.id == id {
      return r
    }
  }
  let all = area_rects(m)
  if all.length() > 0 { all[0] } else { { id, x: 0.0, y: 0.0, w: m.win_w, h: m.win_h } }
}

fn collect_divs(
  tree : Split,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  idx : Int,
  out : Array[SplitDiv],
) -> Int {
  match tree {
    Split::Leaf(_) => idx
    Split::V(f0, a, b) => {
      let f = f0.clamp(min=0.15, max=0.85)
      let w1 = ((w - 2.0) * f).max(20.0)
      let w2 = (w - 2.0 - w1).max(20.0)
      out.push({
        idx,
        vertical: true,
        x: x + w1 - 2.0,
        y,
        w: 6.0,
        h,
        parent_x: x,
        parent_y: y,
        parent_w: w,
        parent_h: h,
      })
      let n1 = collect_divs(a, x, y, w1, h, idx + 1, out)
      collect_divs(b, x + w1 + 2.0, y, w2, h, n1, out)
    }
    Split::H(f0, a, b) => {
      let f = f0.clamp(min=0.15, max=0.85)
      let h1 = ((h - 2.0) * f).max(20.0)
      let h2 = (h - 2.0 - h1).max(20.0)
      out.push({
        idx,
        vertical: false,
        x,
        y: y + h1 - 2.0,
        w,
        h: 6.0,
        parent_x: x,
        parent_y: y,
        parent_w: w,
        parent_h: h,
      })
      let n1 = collect_divs(a, x, y, w, h1, idx + 1, out)
      collect_divs(b, x, y + h1 + 2.0, w, h2, n1, out)
    }
  }
}

fn split_divs(m : Model) -> Array[SplitDiv] {
  if m.maximized is Some(_) {
    return []
  }
  let out : Array[SplitDiv] = []
  let _ = collect_divs(m.tree, 0.0, 0.0, m.win_w, m.win_h, 0, out)
  out
}

fn set_factor_at(tree : Split, target : Int, idx : Int, f : Double) -> (Split, Int) {
  match tree {
    Split::Leaf(_) => (tree, idx)
    Split::V(f0, a, b) => {
      let cur = if idx == target { f } else { f0 }
      let (a2, n1) = set_factor_at(a, target, idx + 1, f)
      let (b2, n2) = set_factor_at(b, target, n1, f)
      (Split::V(cur, a2, b2), n2)
    }
    Split::H(f0, a, b) => {
      let cur = if idx == target { f } else { f0 }
      let (a2, n1) = set_factor_at(a, target, idx + 1, f)
      let (b2, n2) = set_factor_at(b, target, n1, f)
      (Split::H(cur, a2, b2), n2)
    }
  }
}

fn split_area_in_tree(tree : Split, area_id : Int, new_id : Int, is_v : Bool) -> Split {
  match tree {
    Split::Leaf(id) =>
      if id == area_id {
        if is_v {
          Split::V(0.5, Split::Leaf(area_id), Split::Leaf(new_id))
        } else {
          Split::H(0.5, Split::Leaf(area_id), Split::Leaf(new_id))
        }
      } else {
        tree
      }
    Split::V(f, a, b) =>
      Split::V(f, split_area_in_tree(a, area_id, new_id, is_v), split_area_in_tree(b, area_id, new_id, is_v))
    Split::H(f, a, b) =>
      Split::H(f, split_area_in_tree(a, area_id, new_id, is_v), split_area_in_tree(b, area_id, new_id, is_v))
  }
}

fn join_area_in_tree(tree : Split, area_id : Int) -> (Split, Int?) {
  match tree {
    Split::Leaf(_) => (tree, None)
    Split::V(f, a, b) => {
      match (a, b) {
        (Split::Leaf(aid), Split::Leaf(bid)) => {
          if aid == area_id && aid != bid {
            return (Split::Leaf(aid), Some(bid))
          }
          if bid == area_id && aid != bid {
            return (Split::Leaf(bid), Some(aid))
          }
        }
        _ => ()
      }
      let (a2, ra) = join_area_in_tree(a, area_id)
      if ra is Some(_) {
        return (Split::V(f, a2, b), ra)
      }
      let (b2, rb) = join_area_in_tree(b, area_id)
      if rb is Some(_) {
        return (Split::V(f, a, b2), rb)
      }
      (tree, None)
    }
    Split::H(f, a, b) => {
      match (a, b) {
        (Split::Leaf(aid), Split::Leaf(bid)) => {
          if aid == area_id && aid != bid {
            return (Split::Leaf(aid), Some(bid))
          }
          if bid == area_id && aid != bid {
            return (Split::Leaf(bid), Some(aid))
          }
        }
        _ => ()
      }
      let (a2, ra) = join_area_in_tree(a, area_id)
      if ra is Some(_) {
        return (Split::H(f, a2, b), ra)
      }
      let (b2, rb) = join_area_in_tree(b, area_id)
      if rb is Some(_) {
        return (Split::H(f, a, b2), rb)
      }
      (tree, None)
    }
  }
}

fn next_area_id(m : Model) -> Int {
  let mut mx = 0
  for a in m.areas {
    if a.id >= mx {
      mx = a.id + 1
    }
  }
  let ids = area_ids_in_tree(m.tree)
  for id in ids {
    if id >= mx {
      mx = id + 1
    }
  }
  mx
}

/// Exact Blender `area.c` non-overlap carving in KINDS order:
/// header (top) -> tool_header ruler (top) -> footer (bottom) -> sidebar (right) -> main rem.
fn doc_regions(m : Model, area : AreaRect) -> DocRegions {
  let mut rem : Rect4 = { x: area.x, y: area.y, w: area.w, h: area.h }
  let header : Rect4 = { x: rem.x, y: rem.y, w: rem.w, h: 60.0 }
  rem = { x: rem.x, y: rem.y + 60.0, w: rem.w, h: (rem.h - 60.0).max(0.0) }
  let ruler : Rect4 = if m.ruler {
    { x: rem.x, y: rem.y, w: rem.w, h: 22.0 }
  } else {
    { x: 0.0, y: 0.0, w: 0.0, h: 0.0 }
  }
  if m.ruler {
    rem = { x: rem.x, y: rem.y + 22.0, w: rem.w, h: (rem.h - 22.0).max(0.0) }
  }
  let footer : Rect4 = { x: rem.x, y: rem.y + rem.h - 26.0, w: rem.w, h: 26.0 }
  rem = { x: rem.x, y: rem.y, w: rem.w, h: (rem.h - 26.0).max(0.0) }
  let sidebar : Rect4 = if m.side != Side::Closed {
    { x: rem.x + rem.w - 270.0, y: rem.y, w: 270.0, h: rem.h }
  } else {
    { x: 0.0, y: 0.0, w: 0.0, h: 0.0 }
  }
  if m.side != Side::Closed {
    rem = { x: rem.x, y: rem.y, w: (rem.w - 270.0).max(0.0), h: rem.h }
  }
  { header, ruler, footer, sidebar, main: rem }
}

fn page_w_of(m : Model) -> Double {
  (if m.doc.landscape { 29.7 } else { 21.0 }) * CM * m.zoom
}

fn main_rect_for_area_id(m : Model, area_id : Int) -> Rect4 {
  for r in area_rects(m) {
    if r.id == area_id {
      if area_editor_in(m.areas, r.id) == "Document" {
        return doc_regions(m, r).main
      }
    }
  }
  let pr = find_area_rect(m, primary_doc_area(m))
  doc_regions(m, pr).main
}

fn ruler_rect_x_for(m : Model, area_id : Int) -> (Rect4, Double) {
  let ar = find_area_rect(m, area_id)
  let dr = doc_regions(m, ar)
  let page_left_win = dr.main.x + (dr.main.w - page_w_of(m)) / 2.0
  (dr.ruler, page_left_win - dr.ruler.x)
}

fn hit_at_window(m : Model, main_rect : Rect4, wx : Double, wy : Double) -> Pos {
  let layout = layout_doc(m.doc, m.zoom)
  let content_y = (wy - main_rect.y) + m.scroll_y
  let mut pi = 0
  let mut best_d = 1.0e30
  for k = 0; k < layout.pages.length(); k = k + 1 {
    let p = layout.pages[k]
    let d = if content_y < p.top_in_pages {
      p.top_in_pages - content_y
    } else if content_y > p.top_in_pages + p.h {
      content_y - (p.top_in_pages + p.h)
    } else {
      0.0
    }
    if d < best_d {
      best_d = d
      pi = k
    }
  }
  let page_left_x = main_rect.x + (main_rect.w - layout.page_w) / 2.0
  let lx = wx - page_left_x
  let ly = content_y - layout.pages[pi].top_in_pages
  hit_pos_in_page(layout, m.doc, pi, lx, ly)
}

fn follow_scroll_y(m : Model, main_rect : Rect4, scroll_in : Double) -> Double {
  let layout = layout_doc(m.doc, m.zoom)
  if layout.pages.is_empty() {
    return 0.0
  }
  let (cpage0, _cx, cy, ch) = caret_geom(layout, m.caret.b, m.caret.o)
  let cpage = cpage0.clamp(min=0, max=layout.pages.length() - 1)
  let cy_content = layout.pages[cpage].top_in_pages + cy + ch / 2.0
  let margin = 40.0
  let ns = if cy_content < scroll_in + margin {
    (cy_content - 0.35 * main_rect.h).max(0.0)
  } else if cy_content > scroll_in + main_rect.h - margin {
    (cy_content - 0.65 * main_rect.h).max(0.0)
  } else {
    scroll_in
  }
  let max_s = (layout.total_h - main_rect.h).max(0.0)
  ns.clamp(min=0.0, max=max_s)
}

fn finalize_follow(m : Model) -> Model {
  if m.follow {
    let mr = main_rect_for_area_id(m, primary_doc_area(m))
    let sy = follow_scroll_y(m, mr, m.scroll_y)
    { ..m, scroll_y: sy, follow: false }
  } else {
    m
  }
}

fn ruler_hit_mark(m : Model, local_x : Double, local_y : Double, ruler_x : Double) -> Mark? {
  let cm = CM * m.zoom
  let ml = m.doc.margin_l
  let mr = m.doc.margin_r
  let width = if m.doc.landscape { 29.7 } else { 21.0 }
  let (ind, first) = match doc_para(m.doc, m.caret.b) {
    Some(p) => (p.indent, p.first)
    None => (0.0, 0.0)
  }
  let x_ml = ruler_x + ml * cm
  let x_mr = ruler_x + (width - mr) * cm
  if local_x >= ruler_x - 24.0 && local_x < x_ml - 2.0 {
    return Some(Mark::LeftMargin)
  }
  if local_x > x_mr + 2.0 && local_x <= ruler_x + width * cm + 24.0 {
    return Some(Mark::RightMargin)
  }
  let top = local_y < 11.0
  let marks = [
    (Mark::First, ml + ind + first, top),
    (Mark::Indent, ml + ind, !top),
    (Mark::RightMargin, width - mr, !top),
    (Mark::LeftMargin, ml, true),
  ]
  let mut best : Mark? = None
  let mut best_d = 1.0e30
  for item in marks {
    if item.2 {
      let d = (ruler_x + item.1 * cm - local_x).abs()
      if d < 9.0 && d < best_d {
        best_d = d
        best = Some(item.0)
      }
    }
  }
  best
}

// ---- Keyboard handling (upstream Writer::key) -------------------------------

fn letter_is(key : String, c : String) -> Bool {
  lower_ascii(key) == c
}

fn handle_key_model(m : Model, k : @common.Keyboard) -> (Model, Bool) {
  let ctrl = k.ctrl_key()
  let shift = k.shift_key()
  let key = k.key()
  if ctrl && (key == "space" || key == " " || k.code() == "space") {
    let cur = m.maximized
    return ({ ..m, maximized: if cur is Some(_) { None } else { Some(m.active_area) } }, true)
  }
  match key {
    "Left" | "Right" => {
      let (a, z) = sel_range(m)
      let p = if pos_cmp(a, z) != 0 && !shift {
        if key == "Left" { a } else { z }
      } else {
        moved_pos(m.doc, m.caret, key == "Right", ctrl)
      }
      return (place_caret(m, p, shift), true)
    }
    "Up" | "Down" => {
      let p = m.caret
      let to = match doc_step(m.doc, p.b, key == "Down") {
        Some(nb) => { b: nb, o: p.o.min(doc_len_of(m.doc, nb)) }
        None => p
      }
      return (place_caret(m, to, shift), true)
    }
    "Home" | "End" => {
      let p = if ctrl && key == "Home" {
        { b: doc_step(m.doc, -1, true).unwrap_or(0), o: 0 }
      } else if ctrl && key == "End" {
        doc_last_pos(m.doc)
      } else if key == "Home" {
        { b: m.caret.b, o: 0 }
      } else {
        { b: m.caret.b, o: doc_len_of(m.doc, m.caret.b) }
      }
      return (place_caret(m, p, shift), true)
    }
    "BackSpace" => return (backspace_m(m, false, ctrl), true)
    "Delete" => return (backspace_m(m, true, ctrl), true)
    "Return" | "KP_Enter" => return (enter_m(m, ctrl), true)
    "Tab" => {
      let m2 = paras_m(m, fn(p) {
        if p.list == PList::NoList {
          let d = if shift { -1.25 } else { 1.25 }
          { ..p, indent: (p.indent + d).max(0.0) }
        } else {
          let d = if shift { -1 } else { 1 }
          { ..p, level: (p.level + d).clamp(min=0, max=4) }
        }
      })
      return (m2, true)
    }
    "Escape" => {
      if m.swatch_open != "" {
        return ({ ..m, swatch_open: "" }, false)
      }
      if m.side != Side::Closed {
        return ({ ..m, side: Side::Closed }, false)
      }
      return (place_caret(m, m.caret, false), false)
    }
    "F3" =>
      if m.query.length() > 0 {
        return (find_step_m(m, if shift { -1 } else { 1 }), true)
      }
    "space" =>
      if !ctrl {
        return (type_text_m(m, " "), true)
      }
    _ => ()
  }
  if ctrl && letter_is(key, "a") {
    let m1 = place_caret(m, { b: 0, o: 0 }, false)
    return ({ ..m1, caret: doc_last_pos(m.doc) }, true)
  }
  if ctrl && letter_is(key, "z") {
    return (do_undo(m, !shift), true)
  }
  if ctrl && letter_is(key, "y") {
    return (do_undo(m, false), true)
  }
  if ctrl && letter_is(key, "b") {
    return (toggle_fmt_m(m, fn(f) { f.bold }, fn(f, on) { { ..f, bold: on } }), true)
  }
  if ctrl && letter_is(key, "i") {
    return (toggle_fmt_m(m, fn(f) { f.italic }, fn(f, on) { { ..f, italic: on } }), true)
  }
  if ctrl && letter_is(key, "u") {
    return (toggle_fmt_m(m, fn(f) { f.under }, fn(f, on) { { ..f, under: on } }), true)
  }
  if ctrl && letter_is(key, "c") {
    return (copy_sel_m(m), false)
  }
  if ctrl && letter_is(key, "x") {
    let c = copy_sel_m(m)
    let (m2, _) = cut_selection_m(c, false)
    return (m2, true)
  }
  if ctrl && letter_is(key, "v") {
    let txt = replace_sub(m.clipboard, "\r\n", "\n")
    let m2 = type_text_m({ ..m, typing: false }, txt)
    return ({ ..m2, typing: false }, true)
  }
  if ctrl && letter_is(key, "e") {
    return (paras_m(m, fn(p) { { ..p, align: Align::Center } }), true)
  }
  if ctrl && letter_is(key, "l") {
    return (paras_m(m, fn(p) { { ..p, align: Align::Left } }), true)
  }
  if ctrl && letter_is(key, "r") {
    return (paras_m(m, fn(p) { { ..p, align: Align::Right } }), true)
  }
  if ctrl && letter_is(key, "j") {
    return (paras_m(m, fn(p) { { ..p, align: Align::Justify } }), true)
  }
  if ctrl && letter_is(key, "f") {
    return ({ ..m, side: Side::Find }, true)
  }
  if ctrl && letter_is(key, "s") {
    return (export_m(m), true)
  }
  if ctrl && key == "1" {
    return (paras_m(m, fn(p) { { ..p, style: PStyle::H1 } }), true)
  }
  if ctrl && key == "2" {
    return (paras_m(m, fn(p) { { ..p, style: PStyle::H2 } }), true)
  }
  if ctrl && key == "0" {
    return (paras_m(m, fn(p) { { ..p, style: PStyle::Normal } }), true)
  }
  if !ctrl && !k.alt_key() && !k.meta_key() {
    let cs = key.to_array()
    if cs.length() == 1 {
      let code = cs[0].to_int()
      if code >= 32 && code != 127 {
        return (type_text_m(m, key), true)
      }
    }
  }
  (m, false)
}

// ---- update and subscriptions -----------------------------------------------

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let m2 = update_pure(m, msg)
  (finalize_follow(m2), @cmd.none)
}

fn update_pure(m : Model, msg : Msg) -> Model {
  match msg {
    KeyDown(k) => {
      let m1 = if k.key() == "Shift" || k.code() == "Shift" { { ..m, shift_held: true } } else { m }
      if m1.focus_field != "" {
        if k.key() == "Escape" {
          return { ..m1, side: Side::Closed, swatch_open: "", focus_field: "" }
        }
        return m1
      }
      let (m3, handled) = handle_key_model(m1, k)
      if handled { { ..m3, follow: true } } else { m3 }
    }
    KeyUp(k) =>
      if k.key() == "Shift" || k.code() == "Shift" {
        { ..m, shift_held: false }
      } else {
        m
      }
    Resize(w, h) => { ..m, win_w: w, win_h: h }
    SetTab(t) => { ..m, tab: t, swatch_open: "" }
    SetSide(s) => { ..m, side: s }
    ToggleSpell => { ..m, spelling: !m.spelling }
    ToggleRuler => { ..m, ruler: !m.ruler }
    ToggleBold => toggle_fmt_m(m, fn(f) { f.bold }, fn(f, on) { { ..f, bold: on } })
    ToggleItalic => toggle_fmt_m(m, fn(f) { f.italic }, fn(f, on) { { ..f, italic: on } })
    ToggleUnder => toggle_fmt_m(m, fn(f) { f.under }, fn(f, on) { { ..f, under: on } })
    ToggleStrike => toggle_fmt_m(m, fn(f) { f.strike }, fn(f, on) { { ..f, strike: on } })
    ClearColors => format_m(m, fn(f) { { ..f, mark: None, color: None } })
    SetAlign(a) => paras_m(m, fn(p) { { ..p, align: a } })
    ToggleList(l) =>
      paras_m(m, fn(p) {
        { ..p, list: if p.list == l { PList::NoList } else { l } }
      })
    Outdent =>
      paras_m(m, fn(p) {
        if p.list == PList::NoList {
          { ..p, indent: (p.indent - 1.25).max(0.0) }
        } else {
          { ..p, level: (p.level - 1).max(0) }
        }
      })
    Indent =>
      paras_m(m, fn(p) {
        if p.list == PList::NoList {
          { ..p, indent: p.indent + 1.25 }
        } else {
          { ..p, level: (p.level + 1).min(4) }
        }
      })
    InsertTableMsg => insert_table_m(m)
    InsertBreakMsg => enter_m(m, true)
    InsertDateMsg => type_text_m(m, "26 November 2026")
    InsertRuleMsg => type_text_m(m, "\n\u{2014} \u{2014} \u{2014}\n")
    SetRows(v) => {
      let n = @math.floor(v + 0.5).to_int().clamp(min=1, max=30)
      if m.rows == n { m } else { { ..m, rows: n } }
    }
    SetCols(v) => {
      let n = @math.floor(v + 0.5).to_int().clamp(min=1, max=8)
      if m.cols == n { m } else { { ..m, cols: n } }
    }
    SetSizePt(v) => {
      let pt = @math.floor(v + 0.5).to_int().clamp(min=6, max=96)
      let (cf, cp) = current_fmt_para(m)
      let now_pt = if cf.size > 0 { cf.size } else { cp.map_or(11.0, fn(p : Para) { pstyle_pt(p.style) }).to_int() }
      if now_pt == pt { m } else { format_m(m, fn(f) { { ..f, size: pt } }) }
    }
    StyleSelect(s) => {
      let idx = match @demos.parse_double(s) {
        Some(v) => v.to_int().clamp(min=0, max=5)
        None => {
          let styles = pstyle_list()
          let mut found = -1
          for i = 0; i < styles.length(); i = i + 1 {
            if styles[i].1 == s {
              found = i
            }
          }
          found.max(0)
        }
      }
      let target = pstyle_list()[idx].0
      paras_m(m, fn(p) { { ..p, style: target } })
    }
    FontSelect(s) => {
      let idx = @demos.parse_double(s).map_or(0, fn(v : Double) { v.to_int() }).clamp(min=0, max=3)
      let (cf, _) = current_fmt_para(m)
      if cf.font == idx && m.pending is None { m } else { format_m(m, fn(f) { { ..f, font: idx } }) }
    }
    MarginsSelect(s) => {
      let v = match s {
        "narrow" | "Narrow" | "0" => 1.27
        "wide" | "Wide" | "2" => 5.08
        _ => 2.54
      }
      let m1 = edit_m(m)
      { ..m1, doc: { ..m1.doc, margin_l: v, margin_r: v }, follow: true }
    }
    OrientSelect(s) => {
      let land = s == "landscape" || s == "Landscape" || s == "1"
      if land == m.doc.landscape {
        m
      } else {
        let m1 = edit_m(m)
        { ..m1, doc: { ..m1.doc, landscape: land }, follow: true }
      }
    }
    SpacingSlide(v) => {
      if (v - m.doc.spacing).abs() < 0.001 {
        m
      } else {
        let m1 = edit_m(m)
        { ..m1, doc: { ..m1.doc, spacing: v.clamp(min=1.0, max=2.5) } }
      }
    }
    ZoomSlide(v) => {
      let z = (v / 100.0).clamp(min=0.5, max=2.0)
      if (z - m.zoom).abs() < 0.0001 { m } else { { ..m, zoom: z } }
    }
    SwatchToggle(which) =>
      { ..m, swatch_open: if m.swatch_open == which { "" } else { which } }
    SwatchPickFor(target, hex_c) => {
      if target == "paper" {
        let m1 = edit_m(m)
        { ..m1, doc: { ..m1.doc, tint: hex_c }, swatch_open: "" }
      } else if target == "marker" {
        { ..format_m(m, fn(f) { { ..f, mark: Some(hex_c) } }), swatch_open: "" }
      } else {
        { ..format_m(m, fn(f) { { ..f, color: Some(hex_c) } }), swatch_open: "" }
      }
    }
    FixAll => fix_spelling_m(m)
    OpenFindMsg => { ..m, side: Side::Find }
    FindInput(s) => {
      let m1 = { ..m, query: s, current: 0 }
      find_step_m(m1, 0)
    }
    WithInput(s) => { ..m, with_text: s }
    CaseToggle(b) => { ..m, case_sensitive: b }
    FindPrevMsg => find_step_m(m, -1)
    FindNextMsg => find_step_m(m, 1)
    ReplaceOneMsg => replace_m(m, false)
    ReplaceAllMsg => replace_m(m, true)
    DraftInput(s) => { ..m, draft: s }
    PostCommentMsg => {
      let text = m.draft
      if text.trim().to_owned().length() > 0 {
        let m1 = edit_m({ ..m, draft: "" })
        let nc : Comment = { block: m.caret.b, author: "You", text }
        { ..m1, doc: { ..m1.doc, comments: cat_arr(m1.doc.comments, [nc]) }, status: "Comment posted" }
      } else {
        { ..m, draft: "" }
      }
    }
    ResolveComment(k) => {
      if k < 0 || k >= m.doc.comments.length() {
        m
      } else {
        let m1 = edit_m(m)
        let cs : Array[Comment] = []
        for i = 0; i < m1.doc.comments.length(); i = i + 1 {
          if i != k {
            cs.push(m1.doc.comments[i])
          }
        }
        { ..m1, doc: { ..m1.doc, comments: cs }, status: "Comment resolved" }
      }
    }
    NoteJump(b) => jump_caret_m(m, b)
    CellInput(b, k, s) => {
      let same = match doc_block_table(m.doc, b) {
        Some(t) => k >= 0 && k < t.cells.length() && t.cells[k] == s
        None => true
      }
      if same {
        m
      } else {
        let m1 = edit_m(m)
        { ..m1, doc: doc_set_cell(m1.doc, b, k, s), status: "Cell edited" }
      }
    }
    AddRowMsg(b) => {
      let m1 = edit_m(m)
      { ..m1, doc: doc_add_row(m1.doc, b) }
    }
    NavJump(b) => jump_caret_m(m, b)
    ExportMsg => export_m(m)
    UndoMsg => do_undo(m, true)
    RedoMsg => do_undo(m, false)
    HoverW(id) => if m.hover_w == id { m } else { { ..m, hover_w: id } }
    FocusField(id) => { ..m, focus_field: id }
    BlurField(id) => if m.focus_field == id { { ..m, focus_field: "" } } else { m }
    PageDown(area_id, wx, wy) => {
      let mr = main_rect_for_area_id(m, area_id)
      let p = hit_at_window(m, mr, wx, wy)
      let now = @ui.now_ms().to_int()
      let near = (wx - m.last_mx).abs() < 8.0 &&
        (wy - m.last_my).abs() < 8.0 &&
        now - m.last_click_ms >= 0 &&
        now - m.last_click_ms <= 500
      let streak = if near { m.click_streak + 1 } else { 1 }
      let m1 = {
        ..m,
        active_area: area_id,
        last_click_ms: now,
        last_mx: wx,
        last_my: wy,
        click_streak: streak,
        swatch_open: "",
        focus_field: "",
      }
      press_pos(m1, p, streak, m1.shift_held)
    }
    PageMove(wx, wy) => {
      if m.dragging {
        let mr = main_rect_for_area_id(m, m.active_area)
        let p = hit_at_window(m, mr, wx, wy)
        { ..m, caret: p }
      } else {
        m
      }
    }
    PageUp => { ..m, dragging: false }
    WheelPages(dy) => {
      let mr = main_rect_for_area_id(m, primary_doc_area(m))
      let layout = layout_doc(m.doc, m.zoom)
      let max_s = (layout.total_h - mr.h).max(0.0)
      { ..m, scroll_y: (m.scroll_y + dy).clamp(min=0.0, max=max_s) }
    }
    RulerDown(area_id, wx, wy) => {
      let (rr, rx) = ruler_rect_x_for(m, area_id)
      let lx = wx - rr.x
      let ly = wy - rr.y
      match ruler_hit_mark(m, lx, ly, rx) {
        Some(mark) => {
          let m1 = push_undo(m)
          { ..m1, typing: false, ruler_drag: Some(mark), active_area: area_id }
        }
        None => m
      }
    }
    RulerMove(wx) => {
      match m.ruler_drag {
        Some(mark) => {
          let (rr, rx) = ruler_rect_x_for(m, m.active_area)
          let doc2 = ruler_to_doc(m.doc, mark, wx - rr.x, rx, m.zoom, m.caret.b)
          { ..m, doc: doc2 }
        }
        None => m
      }
    }
    RulerUp => { ..m, ruler_drag: None }
    SplitDragDown(idx) => { ..m, drag_split_idx: idx }
    SplitDragMove(x, y) => {
      if m.drag_split_idx >= 0 {
        for d in split_divs(m) {
          if d.idx == m.drag_split_idx {
            let f = if d.vertical {
              (x - d.parent_x - 1.0) / (d.parent_w - 2.0)
            } else {
              (y - d.parent_y - 1.0) / (d.parent_h - 2.0)
            }
            let (t2, _) = set_factor_at(m.tree, m.drag_split_idx, 0, f.clamp(min=0.15, max=0.85))
            return { ..m, tree: t2 }
          }
        }
      }
      m
    }
    SplitDragUp => { ..m, drag_split_idx: -1 }
    SplitAreaMsg(id, is_v) => {
      let nid = next_area_id(m)
      let t2 = split_area_in_tree(m.tree, id, nid, is_v)
      if t2 == m.tree {
        m
      } else {
        let ed = area_editor_in(m.areas, id)
        {
          ..m,
          tree: t2,
          areas: cat_arr(m.areas, [{ id: nid, editor: ed }]),
          active_area: id,
          maximized: None,
        }
      }
    }
    JoinAreaMsg(id) => {
      let (t2, rem_id) = join_area_in_tree(m.tree, id)
      match rem_id {
        None => m
        Some(rid) => {
          let areas : Array[AreaConf] = []
          for a in m.areas {
            if a.id != rid {
              areas.push(a)
            }
          }
          {
            ..m,
            tree: t2,
            areas,
            active_area: id,
            maximized: if m.maximized == Some(rid) { None } else { m.maximized },
          }
        }
      }
    }
    MaxAreaMsg(id) =>
      {
        ..m,
        active_area: id,
        maximized: if m.maximized == Some(id) { None } else { Some(id) },
      }
    CycleEditorMsg(id) => {
      let areas = m.areas.map(fn(a : AreaConf) {
        if a.id == id {
          { ..a, editor: if a.editor == "Document" { "Navigator" } else { "Document" } }
        } else {
          a
        }
      })
      { ..m, areas }
    }
    SetActiveArea(id) => if m.active_area == id { m } else { { ..m, active_area: id } }
    AnyMouseUp => {
      if m.dragging || m.ruler_drag is Some(_) || m.drag_split_idx >= 0 || m.num_drag_id != "" {
        { ..m, dragging: false, ruler_drag: None, drag_split_idx: -1, num_drag_id: "" }
      } else {
        m
      }
    }
    NumScrubDown(which, mx) => {
      let m1 = if which == "size" { edit_m(m) } else { { ..m, typing: false } }
      let cur_v = match which {
        "size" => {
          let (cf, cp) = current_fmt_para(m1)
          if cf.size > 0 { cf.size.to_double() } else { cp.map_or(11.0, fn(p : Para) { pstyle_pt(p.style) }) }
        }
        "rows" => m1.rows.to_double()
        _ => m1.cols.to_double()
      }
      { ..m1, num_drag_id: which, num_drag_x: mx, num_drag_val: cur_v }
    }
    NumScrubMove(mx) => {
      if m.num_drag_id != "" {
        let v = m.num_drag_val + (mx - m.num_drag_x) / 3.0
        apply_num_val(m, m.num_drag_id, v, false)
      } else {
        m
      }
    }
    NumScrubUp => { ..m, num_drag_id: "" }
    NumStep(which, dir) => {
      let cur_v = match which {
        "size" => {
          let (cf, cp) = current_fmt_para(m)
          if cf.size > 0 { cf.size.to_double() } else { cp.map_or(11.0, fn(p : Para) { pstyle_pt(p.style) }) }
        }
        "rows" => m.rows.to_double()
        _ => m.cols.to_double()
      }
      apply_num_val(m, which, cur_v + dir.to_double(), true)
    }
  }
}

fn apply_num_val(m : Model, which : String, v : Double, snap : Bool) -> Model {
  if which == "size" {
    let pt = @math.floor(v + 0.5).to_int().clamp(min=6, max=96)
    let (cf, cp) = current_fmt_para(m)
    let now_pt = if cf.size > 0 {
      cf.size
    } else {
      cp.map_or(11.0, fn(p : Para) { pstyle_pt(p.style) }).to_int()
    }
    if now_pt == pt {
      m
    } else {
      format_m_snap(m, fn(f) { { ..f, size: pt } }, snap)
    }
  } else if which == "rows" {
    let n = @math.floor(v + 0.5).to_int().clamp(min=1, max=30)
    if m.rows == n { m } else { { ..m, rows: n } }
  } else {
    let n = @math.floor(v + 0.5).to_int().clamp(min=1, max=8)
    if m.cols == n { m } else { { ..m, cols: n } }
  }
}

fn doc_block_table(d : Doc, b : Int) -> Table? {
  if b < 0 || b >= d.blocks.length() {
    None
  } else {
    match d.blocks[b] {
      BTable(t) => Some(t)
      BPara(_) => None
    }
  }
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(KeyDown(k)) })),
    @sub.on_key_up(@cmd.Emit(fn(k : @common.Keyboard) { emit(KeyUp(k)) })),
    @sub.on_resize(@cmd.Emit(fn(v : @common.Viewport) { emit(Resize(v.width, v.height)) })),
  ])
}
