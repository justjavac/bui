// Application state, Blender Screen split tree geometry and pure state transitions.

#derive(Eq)
priv enum EdKind {
  EdSpreadsheet
  EdChart
  EdFunctions
}

fn ed_kind_label(ed : EdKind) -> String {
  match ed {
    EdSpreadsheet => "Spreadsheet"
    EdChart => "Chart"
    EdFunctions => "Functions"
  }
}

#derive(Eq)
priv enum Split {
  LeafSplit(Int, EdKind)
  BranchSplit(Int, Bool, Double, Split, Split)
}

priv struct AreaBox {
  id : Int
  ed : EdKind
  x : Double
  y : Double
  w : Double
  h : Double
}

priv struct DividerGeom {
  sid : Int
  axis_v : Bool
  x : Double
  y : Double
  w : Double
  h : Double
  px : Double
  py : Double
  pw : Double
  ph : Double
}

priv struct RegionLayout {
  header : (Double, Double, Double, Double)?
  tool_header : (Double, Double, Double, Double)?
  footer : (Double, Double, Double, Double)?
  sidebar : (Double, Double, Double, Double)?
  main : (Double, Double, Double, Double)
}

type Rect4 = (Double, Double, Double, Double)

fn cut_top(r : Rect4, h : Double) -> (Rect4, Rect4) {
  ((r.0, r.1, r.2, h), (r.0, r.1 + h, r.2, (r.3 - h).max(0.0)))
}

fn cut_bottom(r : Rect4, h : Double) -> (Rect4, Rect4) {
  ((r.0, r.1 + (r.3 - h).max(0.0), r.2, h), (r.0, r.1, r.2, (r.3 - h).max(0.0)))
}

fn cut_right(r : Rect4, w : Double) -> (Rect4, Rect4) {
  ((r.0 + (r.2 - w).max(0.0), r.1, w, r.3), (r.0, r.1, (r.2 - w).max(0.0), r.3))
}

fn editor_regions(ed : EdKind, b : AreaBox, sidebar_on : Bool) -> RegionLayout {
  let mut rem : Rect4 = (b.x, b.y, b.w, b.h)
  match ed {
    EdSpreadsheet => {
      let (rh, r1) = cut_top(rem, 26.0)
      rem = r1
      let (rth, r2) = cut_top(rem, 30.0)
      rem = r2
      let (rf, r3) = cut_bottom(rem, 28.0)
      rem = r3
      let mut rs : Rect4? = None
      if sidebar_on {
        let (s, r4) = cut_right(rem, 250.0)
        rs = Some(s)
        rem = r4
      }
      { header: Some(rh), tool_header: Some(rth), footer: Some(rf), sidebar: rs, main: rem }
    }
    EdChart => {
      let (rh, r1) = cut_top(rem, 26.0)
      { header: Some(rh), tool_header: None, footer: None, sidebar: None, main: r1 }
    }
    EdFunctions =>
      { header: None, tool_header: None, footer: None, sidebar: None, main: rem }
  }
}

fn collect_layout(
  sp : Split,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  areas : Array[AreaBox],
  divs : Array[DividerGeom]
) -> Unit {
  match sp {
    LeafSplit(id, ed) => areas.push({ id, ed, x, y, w, h })
    BranchSplit(sid, axis_v, factor, first, second) => {
      let f = factor.clamp(min=0.05, max=0.95)
      if axis_v {
        let w1 = @math.floor(w * f).clamp(min=0.0, max=(w - 2.0).max(0.0))
        let w2 = (w - w1 - 2.0).max(0.0)
        divs.push({
          sid, axis_v: true, x: x + w1 - 3.0, y, w: 8.0, h,
          px: x, py: y, pw: w, ph: h,
        })
        collect_layout(first, x, y, w1, h, areas, divs)
        collect_layout(second, x + w1 + 2.0, y, w2, h, areas, divs)
      } else {
        let h1 = @math.floor(h * f).clamp(min=0.0, max=(h - 2.0).max(0.0))
        let h2 = (h - h1 - 2.0).max(0.0)
        divs.push({
          sid, axis_v: false, x, y: y + h1 - 3.0, w, h: 8.0,
          px: x, py: y, pw: w, ph: h,
        })
        collect_layout(first, x, y, w, h1, areas, divs)
        collect_layout(second, x, y + h1 + 2.0, w, h2, areas, divs)
      }
    }
  }
}

fn find_leaf_ed(sp : Split, area_id : Int) -> EdKind? {
  match sp {
    LeafSplit(id, ed) => if id == area_id { Some(ed) } else { None }
    BranchSplit(_, _, _, first, second) =>
      match find_leaf_ed(first, area_id) {
        Some(e) => Some(e)
        None => find_leaf_ed(second, area_id)
      }
  }
}

fn layout_geom(m : Model) -> (Array[AreaBox], Array[DividerGeom]) {
  let areas : Array[AreaBox] = []
  let divs : Array[DividerGeom] = []
  if m.maximized != 0 {
    match find_leaf_ed(m.layout, m.maximized) {
      Some(ed) => {
        areas.push({ id: m.maximized, ed, x: 0.0, y: 0.0, w: m.win_w, h: m.win_h })
        return (areas, divs)
      }
      None => ()
    }
  }
  collect_layout(m.layout, 0.0, 0.0, m.win_w, m.win_h, areas, divs)
  (areas, divs)
}

fn primary_sheet_wrap(m : Model) -> Rect4 {
  let (areas, _) = layout_geom(m)
  for a in areas {
    if a.ed == EdSpreadsheet {
      let rl = editor_regions(a.ed, a, m.ui.sidebar)
      return rl.main
    }
  }
  (0.0, 56.0, VIEW_GUESS_W, VIEW_GUESS_H)
}

#derive(Eq)
priv struct SplitGrab {
  sid : Int
  axis_v : Bool
  px : Double
  py : Double
  pw : Double
  ph : Double
}

#derive(Eq)
priv enum Drag {
  DragSelect
  DragFill((Int, Int))
  DragResize(Int, Double, Double)
  DragCWidth(Double, Double)
  DragSplit(SplitGrab)
  DragCorner(Int, Double, Double, Double, Double)
  DragNumScrub(String, Double, Double, Bool)
}

#derive(Eq)
priv struct Chart {
  sheet : Int
  a : (Int, Int)
  b : (Int, Int)
  kind : Int
  width : Double
  colors : Array[Int]
}

#derive(Eq)
priv struct Ui {
  sheet : Int
  anchor : (Int, Int)
  cur : (Int, Int)
  top : Int
  left : Int
  draft : String?
  drag : Drag?
  chart : Chart
  sidebar : Bool
  try_src : String
  status : String
  flash : Int
  flash_rect : ((Int, Int), (Int, Int))?
}

#derive(Eq)
priv struct Clip {
  from : (Int, Int)
  h : Int
  w : Int
  cells : Array[Cell]
}

#derive(Eq)
priv struct Model {
  book : Book
  computed : Array[Val]
  ui : Ui
  undo : Array[Book]
  redo : Array[Book]
  clip : Clip?
  layout : Split
  next_sid : Int
  next_area : Int
  maximized : Int
  active_area : Int
  hover_area : Int
  win_w : Double
  win_h : Double
  hover_w : String
  hover_grip : Int
  open_menu : String
  menu_x : Double
  menu_y : Double
  down_x : Double
  down_y : Double
  swatch_target : String
  ed_menu_area : Int
  input_focus : String
  name_text : String
  fx_text : String
  slot_gen : Int
  shift_down : Bool
  side_open : Array[Bool]
  help_open : Array[Bool]
  help_sel : Int
  try_res : String
  num_edit : String
  num_draft : String
  text_edit : String
  text_draft : String
  text_orig : String
}

fn try_res_for(book : Book, sheet : Int, src : String) -> String {
  let probe = (ROWS - 1, COLS - 1)
  let cb = book_with_raw(book, sheet, probe.0, probe.1, src)
  let vals = compute_book(cb)
  let v = computed_at(vals, sheet, probe.0, probe.1)
  let f : Fmt = { ..default_fmt(), num: NumNumber }
  "= " + show_val(v, f)
}

fn cur_sheet(m : Model) -> Sheet {
  let idx = m.ui.sheet.clamp(min=0, max=(m.book.sheets.length() - 1).max(0))
  m.book.sheets[idx]
}

fn sel_of(ui : Ui) -> ((Int, Int), (Int, Int)) {
  let (a, b) = (ui.anchor, ui.cur)
  ((a.0.min(b.0), a.1.min(b.1)), (a.0.max(b.0), a.1.max(b.1)))
}

fn init_model(w : Double, h : Double) -> Model {
  let book = seed_book()
  let computed = compute_book(book)
  let chart : Chart = {
    sheet: 0, a: (1, 0), b: (6, 6), kind: 0, width: 0.72,
    colors: [0x4772b3, 0xe0913a, 0x5aa85a],
  }
  let ui : Ui = {
    sheet: 0,
    anchor: (2, 1),
    cur: (2, 1),
    top: 0,
    left: 0,
    draft: None,
    drag: None,
    chart,
    sidebar: true,
    try_src: "=SUM(Budget!H3:H8)/6",
    status: "Ready",
    flash: 0,
    flash_rect: None,
  }
  let side_open = [true, true, true, true]
  let help_open : Array[Bool] = []
  for i = 0; i < 9; i = i + 1 {
    help_open.push(false)
  }
  let try_res = try_res_for(book, 0, "=SUM(Budget!H3:H8)/6")
  {
    book,
    computed,
    ui,
    undo: [],
    redo: [],
    clip: None,
    layout: BranchSplit(1, true, 0.68, LeafSplit(1, EdSpreadsheet), BranchSplit(2, false, 0.52, LeafSplit(2, EdChart), LeafSplit(3, EdFunctions))),
    next_sid: 3,
    next_area: 4,
    maximized: 0,
    active_area: 1,
    hover_area: 1,
    win_w: w,
    win_h: h,
    hover_w: "",
    hover_grip: -1,
    open_menu: "",
    menu_x: 0.0,
    menu_y: 0.0,
    down_x: 0.0,
    down_y: 0.0,
    swatch_target: "",
    ed_menu_area: 0,
    input_focus: "",
    name_text: "",
    fx_text: "",
    slot_gen: 0,
    shift_down: false,
    side_open,
    help_open,
    help_sel: -1,
    try_res,
    num_edit: "",
    num_draft: "",
    text_edit: "",
    text_draft: "",
    text_orig: "",
  }
}

fn rows_shown(m : Model) -> Int {
  let (_, _, _, vh) = primary_sheet_wrap(m)
  (((vh - ROW_H) / ROW_H).floor().to_int()).max(1).min(VIEW_ROWS)
}

fn apply_change(m : Model, f : (Book, Int) -> Book) -> Model {
  let s = m.ui.sheet
  let undo = m.undo.copy()
  undo.push(m.book)
  if undo.length() > UNDO {
    let _ = undo.remove(0)
  }
  let book = f(m.book, s)
  let computed = compute_book(book)
  let try_res = try_res_for(book, m.ui.sheet, m.ui.try_src)
  { ..m, book, computed, undo, redo: [], try_res }
}

fn after_history(m : Model, what : String) -> Model {
  let ns = (m.book.sheets.length() - 1).max(0)
  let s = m.ui.sheet.min(ns).max(0)
  let computed = compute_book(m.book)
  let try_res = try_res_for(m.book, s, m.ui.try_src)
  let ui : Ui = { ..m.ui, sheet: s, draft: None, status: what }
  { ..m, ui, computed, try_res }
}

fn undo_model(m : Model) -> Model {
  if m.undo.length() == 0 {
    return m
  }
  let undo = m.undo.copy()
  let prev = match undo.pop() {
    Some(b) => b
    None => m.book
  }
  let redo = m.redo.copy()
  redo.push(m.book)
  after_history({ ..m, book: prev, undo, redo }, "Undo")
}

fn redo_model(m : Model) -> Model {
  if m.redo.length() == 0 {
    return m
  }
  let redo = m.redo.copy()
  let next = match redo.pop() {
    Some(b) => b
    None => m.book
  }
  let undo = m.undo.copy()
  undo.push(m.book)
  after_history({ ..m, book: next, undo, redo }, "Redo")
}

fn reveal_ui(m : Model, ui : Ui) -> Ui {
  let (r, c) = ui.cur
  let rows = rows_shown(m)
  let mut top = ui.top
  if r < top {
    top = r
  } else if r >= top + rows {
    top = (r + 1 - rows).max(0)
  }
  let wrap_w = primary_sheet_wrap(m).2
  let keep_w = (wrap_w - HEAD_W).max(COL_W)
  let sh = cur_sheet(m)
  let w = sh.widths
  let mut left = ui.left
  if c < left {
    left = c
  } else {
    while left < c {
      let mut sum = 0.0
      for k = left; k <= c; k = k + 1 {
        if k >= 0 && k < w.length() {
          sum = sum + w[k]
        }
      }
      if sum > keep_w {
        left = left + 1
      } else {
        break
      }
    }
  }
  { ..ui, top, left }
}

fn commit_draft(m : Model) -> Model {
  match m.ui.draft {
    None => m
    Some(d) => {
      let at = m.ui.cur
      let mut m1 : Model = { ..m, ui: { ..m.ui, draft: None } }
      if sheet_raw(cur_sheet(m1), at.0, at.1) != d {
        m1 = apply_change(m1, fn(b, s) { book_with_raw(b, s, at.0, at.1, d) })
        m1 = { ..m1, ui: { ..m1.ui, status: addr(at) + " set" } }
      }
      m1
    }
  }
}

fn select_cell(m : Model, at : (Int, Int), ext_sel : Bool) -> Model {
  let m1 = commit_draft(m)
  let cur = (at.0.clamp(min=0, max=ROWS - 1), at.1.clamp(min=0, max=COLS - 1))
  let anchor = if ext_sel { m1.ui.anchor } else { cur }
  let ui : Ui = { ..m1.ui, cur, anchor }
  { ..m1, ui: reveal_ui(m1, ui) }
}

fn step_cell(m : Model, dr : Int, dc : Int, ext_sel : Bool) -> Model {
  let (r, c) = m.ui.cur
  let nr = (r + dr).clamp(min=0, max=ROWS - 1)
  let nc = (c + dc).clamp(min=0, max=COLS - 1)
  select_cell(m, (nr, nc), ext_sel)
}

fn set_cell_raw_cur(m : Model, raw : String) -> Model {
  let at = m.ui.cur
  if sheet_raw(cur_sheet(m), at.0, at.1) != raw {
    apply_change(m, fn(b, s) { book_with_raw(b, s, at.0, at.1, raw) })
  } else {
    m
  }
}

fn format_sel(m : Model, what : String, f : (Fmt) -> Fmt) -> Model {
  let (a, b) = sel_of(m.ui)
  let m1 = apply_change(m, fn(book, s) {
    let mut sh = book.sheets[s]
    for r = a.0; r <= b.0; r = r + 1 {
      for c = a.1; c <= b.1; c = c + 1 {
        sh = sheet_with_fmt_fn(sh, r, c, f)
      }
    }
    book_with_sheet(book, s, sh)
  })
  { ..m1, ui: { ..m1.ui, status: what } }
}

fn clear_sel(m : Model) -> Model {
  let (a, b) = sel_of(m.ui)
  let m1 = apply_change(m, fn(book, s) {
    let mut sh = book.sheets[s]
    for r = a.0; r <= b.0; r = r + 1 {
      for c = a.1; c <= b.1; c = c + 1 {
        sh = sheet_with_raw(sh, r, c, "")
      }
    }
    book_with_sheet(book, s, sh)
  })
  { ..m1, ui: { ..m1.ui, status: "Cleared" } }
}

fn copy_sel(m : Model, cut : Bool) -> Model {
  let (a, b) = sel_of(m.ui)
  let sh = cur_sheet(m)
  let cells : Array[Cell] = []
  for r = a.0; r <= b.0; r = r + 1 {
    for c = a.1; c <= b.1; c = c + 1 {
      cells.push(sheet_cell(sh, r, c))
    }
  }
  let clip : Clip = { from: a, h: b.0 - a.0 + 1, w: b.1 - a.1 + 1, cells }
  let n = clip.h * clip.w
  let mut m1 = { ..m, clip: Some(clip) }
  if cut {
    m1 = clear_sel(m1)
  }
  let label = if cut { "Cut " } else { "Copied " }
  { ..m1, ui: { ..m1.ui, status: label + n.to_string() + " cells" } }
}

fn flash_sel(m : Model, rect : ((Int, Int), (Int, Int)), what : String) -> Model {
  { ..m, ui: { ..m.ui, flash: m.ui.flash + 1, flash_rect: Some(rect), status: what } }
}

fn paste_clip(m : Model) -> Model {
  let clip = match m.clip {
    Some(c) => c
    None => return m
  }
  let to = m.ui.cur
  let dr = to.0 - clip.from.0
  let dc = to.1 - clip.from.1
  let put : Array[((Int, Int), Cell)] = []
  for i = 0; i < clip.h; i = i + 1 {
    for j = 0; j < clip.w; j = j + 1 {
      let at = (to.0 + i, to.1 + j)
      if at.0 < ROWS && at.1 < COLS {
        let cell = clip.cells[i * clip.w + j]
        put.push((at, { raw: shift_formula_refs(cell.raw, dr, dc), fmt: cell.fmt }))
      }
    }
  }
  let end = if put.length() > 0 { put[put.length() - 1].0 } else { to }
  let m1 = apply_change(m, fn(b, s) {
    let mut out = b
    for pair in put {
      let at = pair.0
      out = book_with_cell(out, s, at.0, at.1, pair.1)
    }
    out
  })
  let m2 : Model = { ..m1, ui: { ..m1.ui, anchor: to, cur: end } }
  flash_sel(m2, (to, end), "Pasted")
}

fn fill_sel(m : Model, to : (Int, Int)) -> Model {
  let (a, b) = sel_of(m.ui)
  let down = to.0 > b.0 && (to.0 - b.0) >= (to.1 - b.1).max(0)
  let right = !down && to.1 > b.1
  if !down && !right {
    return m
  }
  let sh = cur_sheet(m)
  let put : Array[((Int, Int), Cell)] = []
  let lines : Array[Int] = []
  if down {
    for c = a.1; c <= b.1; c = c + 1 {
      lines.push(c)
    }
  } else {
    for r = a.0; r <= b.0; r = r + 1 {
      lines.push(r)
    }
  }
  for line in lines {
    let src : Array[(Int, Int)] = []
    if down {
      for r = a.0; r <= b.0; r = r + 1 {
        src.push((r, line))
      }
    } else {
      for c = a.1; c <= b.1; c = c + 1 {
        src.push((line, c))
      }
    }
    if src.length() == 0 {
      continue
    }
    let nums : Array[Double] = []
    for at in src {
      let raw = sheet_raw(sh, at.0, at.1)
      if !raw.has_prefix("=") {
        if literal_num(raw) is Some(n) {
          nums.push(n)
        }
      }
    }
    let series = nums.length() == src.length() && nums.length() >= 2
    let stepv = if series { nums[nums.length() - 1] - nums[nums.length() - 2] } else { 0.0 }
    let span_start = if down { b.0 + 1 } else { b.1 + 1 }
    let span_end = if down { to.0 } else { to.1 }
    for pos = span_start; pos <= span_end; pos = pos + 1 {
      let k = pos - span_start
      let at = if down { (pos, line) } else { (line, pos) }
      let from = src[k % src.length()]
      let fmt = sheet_fmt(sh, from.0, from.1)
      let raw = if series {
        general(nums[nums.length() - 1] + stepv * (k.to_double() + 1.0))
      } else {
        let dr = at.0 - from.0
        let dc = at.1 - from.1
        shift_formula_refs(sheet_raw(sh, from.0, from.1), dr, dc)
      }
      put.push((at, { raw, fmt }))
    }
  }
  let m1 = apply_change(m, fn(b, s) {
    let mut out = b
    for pair in put {
      let at = pair.0
      out = book_with_cell(out, s, at.0, at.1, pair.1)
    }
    out
  })
  let end = if down { (to.0, b.1) } else { (b.0, to.1) }
  let m2 : Model = { ..m1, ui: { ..m1.ui, anchor: a, cur: end } }
  flash_sel(m2, (a, end), "Filled")
}

fn row_cmp_vals(x : Val, y : Val) -> Int {
  match (x, y) {
    (ValNum(p), ValNum(q)) => if p < q { -1 } else if p > q { 1 } else { 0 }
    (ValNum(_), _) => -1
    (_, ValNum(_)) => 1
    _ => @demos.str_cmp(val_text(x).to_lower(), val_text(y).to_lower())
  }
}

fn sort_sel(m : Model, desc : Bool) -> Model {
  let (a, b) = sel_of(m.ui)
  if a.0 == b.0 {
    return { ..m, ui: { ..m.ui, status: "Select rows to sort" } }
  }
  let key_col = m.ui.cur.1
  let sh = cur_sheet(m)
  let rows : Array[(Val, Array[Cell])] = []
  for r = a.0; r <= b.0; r = r + 1 {
    let row_cells : Array[Cell] = []
    for c = a.1; c <= b.1; c = c + 1 {
      row_cells.push(sheet_cell(sh, r, c))
    }
    rows.push((computed_at(m.computed, m.ui.sheet, r, key_col), row_cells))
  }
  // stable insertion sort
  for i = 1; i < rows.length(); i = i + 1 {
    let cur = rows[i]
    let mut j = i
    while j > 0 {
      let prev_key = rows[j - 1].0
      let mut c = row_cmp_vals(cur.0, prev_key)
      if desc {
        c = 0 - c
      }
      if c < 0 {
        rows[j] = rows[j - 1]
        j = j - 1
      } else {
        break
      }
    }
    rows[j] = cur
  }
  let m1 = apply_change(m, fn(book, s) {
    let mut out = book
    for i = 0; i < rows.length(); i = i + 1 {
      let cells = rows[i].1
      for j = 0; j < cells.length(); j = j + 1 {
        out = book_with_cell(out, s, a.0 + i, a.1 + j, cells[j])
      }
    }
    out
  })
  flash_sel(m1, (a, b), if desc { "Sorted Z to A" } else { "Sorted A to Z" })
}

fn add_sheet_model(m : Model) -> Model {
  let n = m.book.sheets.length() + 1
  let m1 = apply_change(m, fn(b, _s) {
    let sheets = b.sheets.copy()
    sheets.push(sheet_new("Sheet" + n.to_string()))
    { sheets, }
  })
  go_sheet_model(m1, m1.book.sheets.length() - 1)
}

fn go_sheet_model(m : Model, i : Int) -> Model {
  let m1 = commit_draft(m)
  let ns = (m1.book.sheets.length() - 1).max(0)
  let s = i.min(ns).max(0)
  let name = m1.book.sheets[s].name
  { ..m1, ui: { ..m1.ui, sheet: s, anchor: (0, 0), cur: (0, 0), top: 0, left: 0, status: "Sheet " + name } }
}

fn sel_stats(m : Model) -> (Double, Int, Double?) {
  let (a, b) = sel_of(m.ui)
  let mut sum = 0.0
  let mut n = 0
  for r = a.0; r <= b.0; r = r + 1 {
    for c = a.1; c <= b.1; c = c + 1 {
      if in_grid(r, c) {
        if computed_at(m.computed, m.ui.sheet, r, c) is ValNum(x) {
          sum = sum + x
          n = n + 1
        }
      }
    }
  }
  let avg = if n > 0 { Some(sum / n.to_double()) } else { None }
  (sum, n, avg)
}

fn sel_min_max(m : Model) -> (Double, Double)? {
  let (a, b) = sel_of(m.ui)
  let mut lo = pos_inf()
  let mut hi = 0.0 - pos_inf()
  let mut any = false
  for r = a.0; r <= b.0; r = r + 1 {
    for c = a.1; c <= b.1; c = c + 1 {
      if in_grid(r, c) {
        if computed_at(m.computed, m.ui.sheet, r, c) is ValNum(x) {
          any = true
          if x < lo {
            lo = x
          }
          if x > hi {
            hi = x
          }
        }
      }
    }
  }
  if any { Some((lo, hi)) } else { None }
}

fn grid_col_x(sh : Sheet, left_col : Int, c : Int) -> Double {
  let w = sh.widths
  if c >= left_col {
    let mut sum = HEAD_W
    for k = left_col; k < c; k = k + 1 {
      if k >= 0 && k < w.length() {
        sum = sum + w[k]
      }
    }
    sum
  } else {
    let mut sum = HEAD_W
    for k = c; k < left_col; k = k + 1 {
      if k >= 0 && k < w.length() {
        sum = sum - w[k]
      }
    }
    sum
  }
}

fn grid_row_y(top_row : Int, r : Int) -> Double {
  ROW_H + (r - top_row).to_double() * ROW_H
}

fn grid_rect_of(sh : Sheet, top_row : Int, left_col : Int, a : (Int, Int), b : (Int, Int)) -> Rect4 {
  let x0 = grid_col_x(sh, left_col, a.1)
  let x1 = grid_col_x(sh, left_col, b.1) + sh.widths[b.1]
  let y0 = grid_row_y(top_row, a.0)
  let y1 = grid_row_y(top_row, b.0) + ROW_H
  (x0, y0, x1 - x0, y1 - y0)
}

fn cell_at_window(m : Model, wrap : Rect4, mx : Double, my : Double) -> (Int, Int)? {
  let lx = mx - wrap.0
  let ly = my - wrap.1
  if lx < HEAD_W || ly < ROW_H || lx >= wrap.2 || ly >= wrap.3 {
    return None
  }
  let r = (m.ui.top + ((ly - ROW_H) / ROW_H).floor().to_int()).clamp(min=0, max=ROWS - 1)
  let sh = cur_sheet(m)
  let mut c = m.ui.left.clamp(min=0, max=COLS - 1)
  while c + 1 < COLS && lx >= grid_col_x(sh, m.ui.left, c + 1) {
    c = c + 1
  }
  Some((r, c))
}

fn press_cell(m : Model, at : (Int, Int), shift : Bool) -> Model {
  let m1 = commit_draft(m)
  let cur = (at.0.clamp(min=0, max=ROWS - 1), at.1.clamp(min=0, max=COLS - 1))
  let anchor = if shift { m1.ui.anchor } else { cur }
  { ..m1, ui: { ..m1.ui, cur, anchor, drag: Some(DragSelect) } }
}

fn release_drag(m : Model) -> Model {
  match m.ui.drag {
    None => m
    Some(d) => {
      let m1 = match d {
        DragFill(to) => fill_sel(m, to)
        _ => m
      }
      match d {
        DragResize(col, _, w0) => {
          let s = m1.ui.sheet
          let sh = m1.book.sheets[s]
          let nw = sh.widths[col]
          let restored = book_with_width(m1.book, s, col, w0)
          let m_base : Model = { ..m1, book: restored }
          let m2 = apply_change(m_base, fn(b, s2) { book_with_width(b, s2, col, nw) })
          let status = "Column " + col_name(col) + " is " + fixed_str(nw, 0) + " px"
          { ..m2, ui: { ..m2.ui, drag: None, status } }
        }
        _ => { ..m1, ui: { ..m1.ui, drag: None } }
      }
    }
  }
}

/// Handles a key when the grid owns the keyboard (no native input focused).
/// Returns `(next_model, handled)`.
fn key_grid(m : Model, k : @common.Keyboard) -> (Model, Bool) {
  let ctrl = k.ctrl_key()
  let shift = k.shift_key()
  match m.ui.draft {
    Some(draft) =>
      match k.key() {
        "Tab" => {
          let m1 = commit_draft(m)
          (step_cell(m1, 0, if shift { -1 } else { 1 }, false), true)
        }
        "Up" | "Down" => {
          let m1 = commit_draft(m)
          (step_cell(m1, if k.key() == "Up" { -1 } else { 1 }, 0, false), true)
        }
        _ => {
          let (nd, e) = @demos.edit_text(draft, k, 400)
          match e {
            @demos.Edit::Submit => {
              let m1 = { ..m, ui: { ..m.ui, draft: Some(nd) } }
              let m2 = commit_draft(m1)
              (step_cell(m2, if shift { -1 } else { 1 }, 0, false), true)
            }
            @demos.Edit::Leave =>
              ({ ..m, ui: { ..m.ui, draft: None, status: "Edit cancelled" } }, true)
            @demos.Edit::Typed => ({ ..m, ui: { ..m.ui, draft: Some(nd) } }, true)
            @demos.Edit::Ignored => (m, false)
          }
        }
      }
    None => {
      let page = rows_shown(m).max(2) - 1
      let key = k.key()
      match (key, ctrl) {
        ("z", true) | ("Z", true) => (undo_model(m), true)
        ("y", true) | ("Y", true) => (redo_model(m), true)
        ("c", true) | ("C", true) => (copy_sel(m, false), true)
        ("x", true) | ("X", true) => (copy_sel(m, true), true)
        ("v", true) | ("V", true) => (paste_clip(m), true)
        ("b", true) | ("B", true) => {
          let bold = !sheet_fmt(cur_sheet(m), m.ui.cur.0, m.ui.cur.1).bold
          (format_sel(m, if bold { "Bold" } else { "Not bold" }, fn(f) { { ..f, bold } }), true)
        }
        ("a", true) | ("A", true) =>
          ({ ..m, ui: { ..m.ui, anchor: (0, 0), cur: (ROWS - 1, COLS - 1) } }, true)
        ("Home", true) => (select_cell(m, (0, 0), shift), true)
        ("Up", _) => (step_cell(m, -1, 0, shift), true)
        ("Down", _) => (step_cell(m, 1, 0, shift), true)
        ("Left", _) => (step_cell(m, 0, -1, shift), true)
        ("Right", _) => (step_cell(m, 0, 1, shift), true)
        ("Page_Up", _) | ("Prior", _) | ("PageUp", _) => (step_cell(m, 0 - page, 0, shift), true)
        ("Page_Down", _) | ("Next", _) | ("PageDown", _) => (step_cell(m, page, 0, shift), true)
        ("Home", _) => (select_cell(m, (m.ui.cur.0, 0), shift), true)
        ("Return", _) | ("KP_Enter", _) =>
          (step_cell(m, if shift { -1 } else { 1 }, 0, false), true)
        ("Tab", _) => (step_cell(m, 0, if shift { -1 } else { 1 }, false), true)
        ("F2", _) =>
          ({ ..m, ui: { ..m.ui, draft: Some(sheet_raw(cur_sheet(m), m.ui.cur.0, m.ui.cur.1)) } }, true)
        ("Delete", _) | ("BackSpace", _) => (clear_sel(m), true)
        (" ", true) | ("space", true) => {
          let target = if m.hover_area != 0 { m.hover_area } else { m.active_area }
          let maxed = if m.maximized == target { 0 } else { target }
          ({ ..m, maximized: maxed }, true)
        }
        _ => {
          let cs = key.to_array()
          if !ctrl && !k.meta_key() && cs.length() == 1 &&
            cs[0].to_int() >= 32 && cs[0].to_int() != 127 {
            ({ ..m, ui: { ..m.ui, anchor: m.ui.cur, draft: Some(key) } }, true)
          } else {
            (m, false)
          }
        }
      }
    }
  }
}

fn spill_count(m : Model, at : (Int, Int), cols : Array[Int], start_idx : Int, a : (Int, Int), b : (Int, Int)) -> Int {
  let sh = cur_sheet(m)
  let f = sheet_fmt(sh, at.0, at.1)
  let t = match computed_at(m.computed, m.ui.sheet, at.0, at.1) {
    ValText(t) => t
    _ => return 0
  }
  if !(f.align == AlAuto || f.align == AlLeft) ||
    (m.ui.draft is Some(_) && at == m.ui.cur) {
    return 0
  }
  let need = t.to_array().length().to_double() * (if f.bold { 7.4 } else { 6.9 }) + 12.0
  let mut have = sh.widths[at.1]
  let mut n = 0
  for j = start_idx; j < cols.length(); j = j + 1 {
    if have >= need {
      break
    }
    let c = cols[j]
    let in_sel = at.0 >= a.0 && at.0 <= b.0 && c >= a.1 && c <= b.1
    let free = sheet_raw(sh, at.0, c) == "" && sheet_fmt(sh, at.0, c).fill is None &&
      !in_sel && !(at.0 == m.ui.cur.0 && c == m.ui.cur.1)
    if !free {
      break
    }
    have = have + sh.widths[c]
    n = n + 1
  }
  n
}

/// Splits an area leaf into two halves (used by corner drag).
fn split_area_leaf(sp : Split, area_id : Int, new_sid : Int, new_area_id : Int, axis_v : Bool) -> (Split, Int, Int) {
  match sp {
    LeafSplit(id, ed) =>
      if id == area_id {
        (BranchSplit(new_sid, axis_v, 0.5, LeafSplit(id, ed), LeafSplit(new_area_id, ed)), new_sid + 1, new_area_id + 1)
      } else {
        (sp, new_sid, new_area_id)
      }
    BranchSplit(sid, av, factor, first, second) => {
      let (f1, sid1, area1) = split_area_leaf(first, area_id, new_sid, new_area_id, axis_v)
      if sid1 != new_sid || area1 != new_area_id {
        (BranchSplit(sid, av, factor, f1, second), sid1, area1)
      } else {
        let (s2, sid2, area2) = split_area_leaf(second, area_id, new_sid, new_area_id, axis_v)
        (BranchSplit(sid, av, factor, first, s2), sid2, area2)
      }
    }
  }
}

fn set_split_factor(sp : Split, target_sid : Int, factor : Double) -> Split {
  match sp {
    LeafSplit(_, _) => sp
    BranchSplit(sid, av, f, first, second) =>
      if sid == target_sid {
        BranchSplit(sid, av, factor.clamp(min=0.15, max=0.85), first, second)
      } else {
        BranchSplit(sid, av, f, set_split_factor(first, target_sid, factor), set_split_factor(second, target_sid, factor))
      }
  }
}

fn set_area_editor(sp : Split, area_id : Int, ed : EdKind) -> Split {
  match sp {
    LeafSplit(id, cur_ed) => if id == area_id { LeafSplit(id, ed) } else { LeafSplit(id, cur_ed) }
    BranchSplit(sid, av, f, first, second) =>
      BranchSplit(sid, av, f, set_area_editor(first, area_id, ed), set_area_editor(second, area_id, ed))
  }
}
