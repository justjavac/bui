// TEA Model, Msg, pure state transitions (update_pure) and subscriptions.

#derive(Eq)
priv enum SortKey {
  SortName
  SortSize
  SortKind
  SortModified
}

#derive(Eq)
priv enum ViewMode {
  ViewList
  ViewGrid
}

#derive(Eq)
priv enum FieldKind {
  FieldNone
  FieldPath
  FieldRename(String)
}

#derive(Eq)
priv struct LogLine {
  text : String
  bad : Bool
  at : Double
}

#derive(Eq)
priv struct BandState {
  area : Int
  from_x : Double
  from_y : Double
  to_x : Double
  to_y : Double
  add : Bool
}

#derive(Eq)
priv struct DragState {
  paths : Array[String]
  from_x : Double
  from_y : Double
  at_x : Double
  at_y : Double
  live : Bool
}

#derive(Eq)
priv struct CopyJob {
  label : String
  items : Array[CopyItem]
  made : Array[String]
  total : Int
  done : Int
  start_s : Double
  duration : Double
}

#derive(Eq)
priv struct Model {
  vfs : Array[VEntry]
  dir : String
  back : Array[String]
  fwd : Array[String]
  sel : Array[String]
  cursor : String?
  anchor : String?
  view : ViewMode
  views : Int
  sort : SortKey
  desc : Bool
  hidden : Bool
  thumb : Double
  thumb_dial : @demos.Dial
  filter : String
  field : FieldKind
  draft : String
  bookmarks : Array[String]
  open_tree : Array[String]
  clip : (Array[String], Bool)?
  steps : Array[Step]
  job : CopyJob?
  trash_seq : Int
  log : Array[LogLine]
  typed : String
  typed_at : Double
  band : BandState?
  drag : DragState?
  drop : String?
  hover_folder : String?
  press_item : Bool
  shift_down : Bool
  ctrl_down : Bool
  filter_focused : Bool
  hover_w : String
  sec_preview : Bool
  sec_props : Bool
  sort_menu_for : String?
  area_menu_for : Int?
  picker_open : Bool
  accent : String
  now_s : Double
  win_w : Double
  win_h : Double
  split_tree : SplitNode
  areas : Array[AreaState]
  active_area : Int
  next_area_id : Int
  next_split_id : Int
  maximized : Int?
  drag_split : Int?
}

priv enum Msg {
  Frame
  KeyPress(@common.Keyboard)
  KeyRelease(@common.Keyboard)
  PointerMove(Double, Double)
  PointerUp
  ViewportResize(Double, Double)
  ItemDown(Int, String, Double, Double)
  BlankDown(Int, Double, Double)
  HeaderDown(Int)
  OpenPath(String)
  GoDir(String)
  GoHistory(Bool)
  GoUp
  SortHeader(SortKey)
  SetSortOption(SortKey)
  ToggleSortMenu(String)
  ToggleAreaMenu(Int)
  SwitchEditor(Int, String)
  SplitAreaMsg(Int, String)
  JoinAreaMsg(Int)
  ToggleMaximizeMsg(Int)
  SetView(ViewMode)
  ToggleDesc
  ToggleHidden
  FilterChanged(String)
  FilterFocus(Bool)
  ThumbDial(@demos.Dial)
  NewFolderMsg
  BrowseMsg
  PickerJump(String)
  PickerGo
  PickerClose
  BeginPathEdit
  ToggleTree(String)
  UndoAction(Bool)
  FolderEnter(String)
  FolderLeave(String)
  SplitDragStart(Int)
  SplitDragMove(Double, Double)
  HoverW(String)
  TogglePreviewSec
  TogglePropsSec
}

fn init_model() -> Model {
  {
    vfs: init_vfs(),
    dir: SANDBOX,
    back: [],
    fwd: [],
    sel: [],
    cursor: None,
    anchor: None,
    view: ViewList,
    views: 0,
    sort: SortName,
    desc: false,
    hidden: false,
    thumb: 96.0,
    thumb_dial: @demos.Dial::new((96.0 - 48.0) / 144.0),
    filter: "",
    field: FieldNone,
    draft: "",
    bookmarks: [vfs_join(SANDBOX, "Textures")],
    open_tree: [SANDBOX],
    clip: None,
    steps: [],
    job: None,
    trash_seq: 1,
    log: [],
    typed: "",
    typed_at: -10.0,
    band: None,
    drag: None,
    drop: None,
    hover_folder: None,
    press_item: false,
    shift_down: false,
    ctrl_down: false,
    filter_focused: false,
    hover_w: "",
    sec_preview: true,
    sec_props: true,
    sort_menu_for: None,
    area_menu_for: None,
    picker_open: false,
    accent: "#4772b3",
    now_s: 0.0,
    win_w: 1360.0,
    win_h: 820.0,
    split_tree: init_split_tree(),
    areas: init_areas(),
    active_area: 2,
    next_area_id: 4,
    next_split_id: 3,
    maximized: None,
    drag_split: None,
  }
}

// ---- selectors ---------------------------------------------------------------

fn effective_vfs(m : Model) -> Array[VEntry] {
  match m.job {
    None => m.vfs
    Some(j) => {
      let out = m.vfs.copy()
      let mut cum = 0
      for ci in j.items {
        let partial = (j.done - cum).clamp(min=0, max=ci.size)
        out.push(copy_item_entry(ci, partial))
        cum += ci.size
      }
      out
    }
  }
}

fn cmp_name_str(a : String, b : String) -> Int {
  let la = lower_ascii(a)
  let lb = lower_ascii(b)
  let c = @demos.str_cmp(la, lb)
  if c != 0 {
    c
  } else {
    @demos.str_cmp(a, b)
  }
}

fn cmp_entries(a : VEntry, b : VEntry, sort : SortKey, desc : Bool) -> Int {
  if a.dir != b.dir {
    return if a.dir { -1 } else { 1 }
  }
  let mut o = match sort {
    SortName => cmp_name_str(a.name, b.name)
    SortSize => if a.size < b.size { -1 } else if a.size > b.size { 1 } else { 0 }
    SortKind => {
      let c1 = @demos.str_cmp(ventry_kind(a), ventry_kind(b))
      if c1 != 0 {
        c1
      } else {
        @demos.str_cmp(ventry_ext(a), ventry_ext(b))
      }
    }
    SortModified => if a.modified < b.modified { -1 } else if a.modified > b.modified { 1 } else { 0 }
  }
  if desc {
    o = -o
  }
  if o != 0 {
    o
  } else {
    cmp_name_str(a.name, b.name)
  }
}

fn visible_items_of(vfs : Array[VEntry], m : Model) -> Array[VEntry] {
  let kids = vfs_children(vfs, m.dir)
  let f = lower_ascii(m.filter)
  let out : Array[VEntry] = []
  for e in kids {
    if (m.hidden || !ventry_hidden(e)) &&
      (f.is_empty() || lower_ascii(e.name).contains(f)) {
      out.push(e)
    }
  }
  out.sort_by(fn(a, b) { cmp_entries(a, b, m.sort, m.desc) })
  out
}

fn visible_items(m : Model) -> Array[VEntry] {
  visible_items_of(effective_vfs(m), m)
}

fn tree_rows(m : Model) -> Array[(String, Int, Bool, Bool)] {
  let out : Array[(String, Int, Bool, Bool)] = []
  let stack : Array[(String, Int)] = [(SANDBOX, 0)]
  while stack.length() > 0 {
    let (p, depth) = stack.pop().unwrap()
    let kids = vfs_tree_children(m.vfs, p, m.hidden)
    let open = str_arr_has(m.open_tree, p)
    out.push((p, depth, open, kids.length() > 0))
    if open && out.length() < 400 {
      for i = kids.length() - 1; i >= 0; i = i - 1 {
        stack.push((kids[i].path, depth + 1))
      }
    }
  }
  out
}

fn model_screen_layout(m : Model) -> ScreenLayout {
  screen_layout_max(m.split_tree, m.win_w, m.win_h, m.maximized)
}

fn area_rect_of_model(m : Model, aid : Int) -> Rect? {
  for pair in model_screen_layout(m).leaves {
    if pair.0 == aid {
      return Some(pair.1)
    }
  }
  None
}

fn active_files_area(m : Model) -> AreaState? {
  match find_area(m.areas, m.active_area) {
    Some(a) => if a.editor == "Files" { Some(a) } else { first_files_area(m) }
    None => first_files_area(m)
  }
}

fn first_files_area(m : Model) -> AreaState? {
  for id in tree_leaves(m.split_tree) {
    match find_area(m.areas, id) {
      Some(a) => if a.editor == "Files" { return Some(a) }
      None => ()
    }
  }
  None
}

fn grid_cols_of(m : Model) -> Int {
  match active_files_area(m) {
    Some(a) =>
      match area_rect_of_model(m, a.id) {
        Some(r) => grid_cols_for_width(area_window_main_rect(r, true, a.sidebar).w, m.thumb)
        None => 1
      }
    None => 1
  }
}

fn sort_label(s : SortKey) -> String {
  match s {
    SortName => "Name"
    SortSize => "Size"
    SortKind => "Type"
    SortModified => "Modified"
  }
}

fn items_phrase(n : Int) -> String {
  n.to_string() + " item" + (if n == 1 { "" } else { "s" })
}

fn cursor_entry(m : Model, items : Array[VEntry]) -> VEntry? {
  match m.cursor {
    Some(c) =>
      for e in items {
        if e.path == c {
          return Some(e)
        }
      }
    None => ()
  }
  None
}

// ---- logging & sandbox guard -------------------------------------------------

fn say_log(m : Model, text : String, bad : Bool) -> Model {
  let log = m.log.copy()
  log.push({ text, bad, at: m.now_s })
  if log.length() > 60 {
    let _ = log.remove(0)
  }
  { ..m, log }
}

fn refuse_model(m : Model) -> Model {
  say_log(m, "Read-only here: changes are made only in the Sandbox.", true)
}

fn targets_or_refuse(m : Model) -> (Model, Array[String]?) {
  if m.sel.is_empty() {
    return (say_log(m, "Nothing selected", true), None)
  }
  for p in m.sel {
    if !vfs_writable(p) {
      return (refuse_model(m), None)
    }
  }
  (m, Some(m.sel))
}

fn after_vfs_change(m : Model) -> Model {
  let sel2 : Array[String] = []
  for p in m.sel {
    if vfs_exists(m.vfs, p) {
      sel2.push(p)
    }
  }
  let field2 = match m.field {
    FieldRename(p) => if vfs_exists(m.vfs, p) { m.field } else { FieldNone }
    f => f
  }
  { ..m, sel: sel2, field: field2 }
}

// ---- navigation ----------------------------------------------------------------

fn arrive_at(m : Model, new_dir : String) -> Model {
  let mut open_tree = str_arr_add_sorted(m.open_tree, SANDBOX)
  let mut cur_p = new_dir
  open_tree = str_arr_add_sorted(open_tree, cur_p)
  while true {
    match vfs_parent(cur_p) {
      Some(par) => {
        open_tree = str_arr_add_sorted(open_tree, par)
        if par == "C:" || par == "D:" || par == "/" || par == cur_p {
          break
        }
        cur_p = par
      }
      None => break
    }
  }
  {
    ..m,
    dir: new_dir,
    sel: [],
    cursor: None,
    anchor: None,
    filter: "",
    typed: "",
    field: FieldNone,
    band: None,
    drop: None,
    open_tree,
  }
}

fn go_dir(m : Model, path0 : String) -> Model {
  let dir = vfs_normalize(path0)
  let m0 = {
    ..m,
    field: FieldNone,
    picker_open: false,
    area_menu_for: None,
    sort_menu_for: None,
  }
  if !vfs_is_dir(m.vfs, dir) {
    return say_log(m0, "Not a folder: " + dir, true)
  }
  if dir == m0.dir {
    return m0
  }
  let back = m0.back.copy()
  back.push(m0.dir)
  arrive_at({ ..m0, back, fwd: [] }, dir)
}

fn history_go(m : Model, forward : Bool) -> Model {
  let src = if forward { m.fwd } else { m.back }
  if src.is_empty() {
    return m
  }
  let arr = src.copy()
  let d = arr.pop().unwrap()
  let mut back = m.back.copy()
  let mut fwd = m.fwd.copy()
  if forward {
    fwd = arr
    back.push(m.dir)
  } else {
    back = arr
    fwd.push(m.dir)
  }
  let m2 = arrive_at({ ..m, back, fwd, field: FieldNone, area_menu_for: None, sort_menu_for: None }, d)
  { ..m2, back, fwd }
}

fn up_dir(m : Model) -> Model {
  match vfs_parent(m.dir) {
    Some(p) =>
      if vfs_is_dir(m.vfs, p) {
        let here = m.dir
        let m1 = go_dir(m, p)
        { ..m1, sel: [here], cursor: Some(here) }
      } else {
        m
      }
    None => m
  }
}

fn open_path(m : Model, path : String) -> Model {
  match vfs_find(m.vfs, path) {
    Some(e) =>
      if e.dir {
        go_dir(m, e.path)
      } else {
        say_log(m, vfs_name(path) + ": shown in the preview (opening files is up to you)", false)
      }
    None => m
  }
}

// ---- changes & undo ------------------------------------------------------------

fn change_model(m : Model, what : String, ops : Array[Op]) -> Model {
  let mut cur = m
  let done : Array[Op] = []
  for op in ops {
    let (nv, err) = vfs_apply_op(cur.vfs, op)
    if err.is_empty() {
      cur = { ..cur, vfs: nv }
      done.push(op)
    } else {
      cur = say_log(cur, what + ": " + err, true)
      break
    }
  }
  if !done.is_empty() {
    cur = say_log(cur, what + " (" + items_phrase(done.length()) + ")", false)
    let kept : Array[Step] = []
    for st in cur.steps {
      if !st.undone {
        kept.push(st)
      }
    }
    kept.push({ what, ops: done, undone: false })
    cur = { ..cur, steps: kept }
  }
  after_vfs_change(cur)
}

fn trash_model(m : Model) -> Model {
  let (m1, paths_opt) = targets_or_refuse(m)
  match paths_opt {
    None => m1
    Some(paths) => {
      let mut cur = m1
      let ops : Array[Op] = []
      for p in paths {
        let (slot, next_seq) = make_trash_slot(cur.vfs, cur.trash_seq, p)
        cur = { ..cur, trash_seq: next_seq }
        ops.push(Op::OpTrash(p, slot))
      }
      change_model(cur, "Delete", ops)
    }
  }
}

fn begin_rename_model(m : Model, p0 : String) -> Model {
  let p = vfs_normalize(p0)
  if !vfs_writable(p) {
    return refuse_model(m)
  }
  {
    ..m,
    draft: vfs_name(p),
    field: FieldKind::FieldRename(p),
    area_menu_for: None,
    sort_menu_for: None,
  }
}

fn new_folder_model(m : Model) -> Model {
  if !vfs_here_writable(m.dir) {
    return refuse_model(m)
  }
  let mut k = 1
  let mut p = vfs_join(m.dir, "New Folder")
  while vfs_exists(m.vfs, p) {
    k += 1
    p = vfs_join(m.dir, "New Folder " + k.to_string())
  }
  let m1 = change_model(m, "New Folder", [Op::OpMkdir(p)])
  if vfs_exists(m1.vfs, p) {
    begin_rename_model({ ..m1, sel: [p], cursor: Some(p) }, p)
  } else {
    m1
  }
}

fn finish_rename_model(m : Model, p0 : String) -> Model {
  let p = vfs_normalize(p0)
  let name = m.draft.trim().to_owned()
  if name.is_empty() || name.contains("/") || name.contains("\\") || name == vfs_name(p) {
    return m
  }
  let to = match vfs_parent(p) {
    Some(pd) => vfs_join(pd, name)
    None => vfs_join(m.dir, name)
  }
  let m1 = change_model(m, "Rename", [Op::OpRename(p, to)])
  if vfs_exists(m1.vfs, to) {
    { ..m1, sel: [to], cursor: Some(to) }
  } else {
    m1
  }
}

fn move_into_model(m : Model, paths : Array[String], dir0 : String) -> Model {
  let dir = vfs_normalize(dir0)
  if !(vfs_writable(dir) || vfs_is_root(dir)) {
    return refuse_model(m)
  }
  let ops : Array[Op] = []
  for p0 in paths {
    let p = vfs_normalize(p0)
    if vfs_parent(p) != Some(dir) && !vfs_inside_or_self(dir, p) {
      ops.push(Op::OpMove(p, vfs_join(dir, vfs_name(p))))
    }
  }
  if ops.is_empty() {
    return m
  }
  for p in paths {
    if !vfs_writable(p) {
      return refuse_model(m)
    }
  }
  change_model(m, "Move to " + vfs_name(dir), ops)
}

fn append_copied_files(vfs : Array[VEntry], items : Array[CopyItem]) -> Array[VEntry] {
  let out = vfs.copy()
  for ci in items {
    if !vfs_exists(out, ci.dst) {
      out.push(copy_item_entry(ci, ci.size))
    }
  }
  out
}

fn push_made_step(m : Model, label : String, made : Array[String]) -> Array[Step] {
  let kept : Array[Step] = []
  for st in m.steps {
    if !st.undone {
      kept.push(st)
    }
  }
  let ops : Array[Op] = []
  for p in made {
    ops.push(Op::OpMade(p))
  }
  kept.push({ what: label, ops, undone: false })
  kept
}

fn copy_into_model(m : Model, paths : Array[String], dir0 : String, label : String) -> Model {
  let dir = vfs_normalize(dir0)
  if !(vfs_writable(dir) || vfs_is_root(dir)) {
    return refuse_model(m)
  }
  let mut plan = empty_copy_plan()
  for p0 in paths {
    let p = vfs_normalize(p0)
    if !vfs_exists(m.vfs, p) {
      continue
    }
    let mut to = vfs_join(dir, vfs_name(p))
    let mut k = 1
    while vfs_exists(m.vfs, to) || str_arr_has(plan.made, to) {
      k += 1
      let (stem, ext) = vfs_split_stem_ext(vfs_name(p))
      to = vfs_join(dir, stem + " " + k.to_string() + ext)
    }
    plan = collect_copy(m.vfs, p, to, plan)
  }
  let mut vfs_cur = m.vfs
  for pair in plan.dirs {
    let (nv, _err) = vfs_apply_op(vfs_cur, Op::OpMkdir(pair.0))
    vfs_cur = nv
  }
  let total = {
    let mut s = 0
    for ci in plan.files {
      s += ci.size
    }
    s
  }
  if plan.made.is_empty() {
    return { ..m, vfs: vfs_cur }
  }
  if total < 262144 {
    let vfs2 = append_copied_files(vfs_cur, plan.files)
    let steps2 = push_made_step(m, label, plan.made)
    let m1 = {
      ..m,
      vfs: vfs2,
      steps: steps2,
      job: None,
    }
    after_vfs_change(say_log(m1, label + " (" + items_phrase(plan.made.length()) + ", " + size_text(total) + ")", false))
  } else {
    let duration = (total.to_double() / (10.0 * 1024.0 * 1024.0)).clamp(min=0.5, max=3.0)
    let job = {
      label,
      items: plan.files,
      made: plan.made,
      total,
      done: 0,
      start_s: @demos.now(),
      duration,
    }
    { ..m, vfs: vfs_cur, job: Some(job) }
  }
}

fn advance_job(m : Model) -> Model {
  match m.job {
    None => m
    Some(j) => {
      let now = @demos.now()
      let elapsed = now - j.start_s
      if elapsed >= j.duration {
        let vfs2 = append_copied_files(m.vfs, j.items)
        let steps2 = push_made_step(m, j.label, j.made)
        let m1 = {
          ..m,
          vfs: vfs2,
          steps: steps2,
          job: None,
          now_s: now,
        }
        after_vfs_change(
          say_log(
            m1,
            j.label + " (" + items_phrase(j.made.length()) + ", " + size_text(j.total) + ")",
            false,
          ),
        )
      } else {
        let frac = (elapsed / j.duration).clamp(min=0.0, max=1.0)
        let done = (j.total.to_double() * frac).to_int()
        { ..m, now_s: now, job: Some({ ..j, done }) }
      }
    }
  }
}

fn paste_model(m : Model) -> Model {
  match m.clip {
    None => say_log(m, "The clipboard is empty", true)
    Some((paths, cut)) =>
      if cut {
        let m1 = move_into_model(m, paths, m.dir)
        { ..m1, clip: None }
      } else {
        copy_into_model(m, paths, m.dir, "Paste")
      }
  }
}

fn duplicate_model(m : Model) -> Model {
  let (m1, paths_opt) = targets_or_refuse(m)
  match paths_opt {
    Some(paths) => copy_into_model(m1, paths, m1.dir, "Duplicate")
    None => m1
  }
}

fn undo_model(m : Model, redo : Bool) -> Model {
  let mut k = -1
  if redo {
    for i = 0; i < m.steps.length(); i = i + 1 {
      if m.steps[i].undone {
        k = i
        break
      }
    }
  } else {
    for i = m.steps.length() - 1; i >= 0; i = i - 1 {
      if !m.steps[i].undone {
        k = i
        break
      }
    }
  }
  if k < 0 {
    return say_log(m, if redo { "Nothing to redo" } else { "Nothing to undo" }, true)
  }
  let step = m.steps[k]
  let mut cur = m
  let ops : Array[Op] = []
  if redo {
    for op in step.ops {
      ops.push(op)
    }
  } else {
    for i = step.ops.length() - 1; i >= 0; i = i - 1 {
      let (inv, next_seq) = inverse_op(cur.vfs, cur.trash_seq, step.ops[i])
      cur = { ..cur, trash_seq: next_seq }
      ops.push(inv)
    }
  }
  let mut vfs_cur = cur.vfs
  let mut ok = true
  for op in ops {
    let (nv, err) = vfs_apply_op(vfs_cur, op)
    if err.is_empty() {
      vfs_cur = nv
    } else {
      cur = say_log(cur, step.what + ": " + err, true)
      ok = false
      break
    }
  }
  cur = { ..cur, vfs: vfs_cur }
  if ok {
    let steps = cur.steps.copy()
    let new_ops : Array[Op] = []
    if redo {
      for op in step.ops {
        new_ops.push(op)
      }
    } else {
      let n = step.ops.length()
      for i = 0; i < n; i = i + 1 {
        let o = step.ops[i]
        let inv = ops[n - 1 - i]
        let fixed = match (o, inv) {
          (OpMkdir(_), OpTrash(f2, t2)) | (OpMade(_), OpTrash(f2, t2)) => Op::OpTrash(t2, f2)
          _ => o
        }
        new_ops.push(fixed)
      }
    }
    steps[k] = { what: step.what, ops: new_ops, undone: !redo }
    cur = { ..cur, steps }
    cur = say_log(cur, (if redo { "Redo " } else { "Undo " }) + step.what, false)
  }
  after_vfs_change(cur)
}

// ---- selection & pointer --------------------------------------------------------

fn click_select(m : Model, path : String, ctrl : Bool, shift : Bool) -> Model {
  let vis : Array[String] = []
  for e in visible_items(m) {
    vis.push(e.path)
  }
  let mut sel = m.sel
  let mut anchor = m.anchor
  if shift && m.anchor is Some(_) {
    let a = m.anchor.unwrap_or("")
    let mut i = -1
    let mut j = -1
    for k = 0; k < vis.length(); k = k + 1 {
      if vis[k] == a {
        i = k
      }
      if vis[k] == path {
        j = k
      }
    }
    if i >= 0 && j >= 0 {
      sel = if ctrl { m.sel } else { [] }
      let lo = i.min(j)
      let hi = i.max(j)
      for k = lo; k <= hi; k = k + 1 {
        sel = str_arr_add_sorted(sel, vis[k])
      }
    }
  } else if ctrl {
    sel = if str_arr_has(m.sel, path) {
      str_arr_remove(m.sel, path)
    } else {
      str_arr_add_sorted(m.sel, path)
    }
    anchor = Some(path)
  } else {
    sel = [path]
    anchor = Some(path)
  }
  { ..m, sel, anchor, cursor: Some(path), field: FieldNone }
}

fn step_cursor(m : Model, by : Int, extend_sel : Bool) -> Model {
  let vis = visible_items(m)
  if vis.is_empty() {
    return m
  }
  let mut at = -1
  match m.cursor {
    Some(c) =>
      for k = 0; k < vis.length(); k = k + 1 {
        if vis[k].path == c {
          at = k
          break
        }
      }
    None => ()
  }
  let last = vis.length() - 1
  let idx = if at < 0 { 0 } else { (at + by).clamp(min=0, max=last) }
  let p = vis[idx].path
  if extend_sel {
    click_select(m, p, false, true)
  } else {
    click_select(m, p, false, false)
  }
}

fn type_ahead(m : Model, ch : String) -> Model {
  let now = @demos.now()
  let tbuf = if now - m.typed_at > 1.0 { "" } else { m.typed }
  let nt = tbuf + lower_ascii(ch)
  let m0 = { ..m, typed: nt, typed_at: now, now_s: now }
  for e in visible_items(m0) {
    if lower_ascii(e.name).has_prefix(nt) {
      return click_select(m0, e.path, false, false)
    }
  }
  m0
}

fn compute_drop(m : Model, drag_paths : Array[String], live : Bool) -> String? {
  if !live {
    return None
  }
  match m.hover_folder {
    Some(h) =>
      if !str_arr_has(drag_paths, h) {
        Some(h)
      } else {
        None
      }
    None => None
  }
}

fn band_apply(m : Model, b : BandState) -> Model {
  match area_rect_of_model(m, b.area) {
    None => m
    Some(ar) =>
      match find_area(m.areas, b.area) {
        None => m
        Some(ast) => {
          let items = visible_items(m)
          let rects = item_window_rects(ar, ast, m.view == ViewGrid, items.length(), m.thumb)
          let x0 = if b.from_x < b.to_x { b.from_x } else { b.to_x }
          let x1 = if b.from_x > b.to_x { b.from_x } else { b.to_x }
          let y0 = if b.from_y < b.to_y { b.from_y } else { b.to_y }
          let y1 = if b.from_y > b.to_y { b.from_y } else { b.to_y }
          let br = rect_of(x0, y0, x1 - x0, y1 - y0)
          let mut sel = if b.add { m.sel } else { [] }
          let n = items.length().min(rects.length())
          for k = 0; k < n; k = k + 1 {
            if rect_intersects(rects[k], br) {
              sel = str_arr_add_sorted(sel, items[k].path)
            }
          }
          { ..m, sel, band: Some(b) }
        }
      }
  }
}

fn toggle_bookmark(m : Model) -> Model {
  if str_arr_has(m.bookmarks, m.dir) {
    { ..m, bookmarks: str_arr_remove(m.bookmarks, m.dir) }
  } else {
    let out = m.bookmarks.copy()
    out.push(m.dir)
    { ..m, bookmarks: out }
  }
}

fn set_view_model(m : Model, v : ViewMode) -> Model {
  if m.view == v {
    m
  } else {
    { ..m, view: v, views: m.views + 1 }
  }
}

fn toggle_sidebar_active(m : Model) -> Model {
  match active_files_area(m) {
    Some(a) => { ..m, areas: set_area_sidebar_pure(m.areas, a.id, !a.sidebar) }
    None => m
  }
}

fn bookmark_paths_of_sel(m : Model, cut : Bool) -> Model {
  if cut {
    let (m1, opt) = targets_or_refuse(m)
    match opt {
      Some(ps) => { ..m1, clip: Some((ps, true)) }
      None => m1
    }
  } else {
    let ps = m.sel.copy()
    { ..m, clip: if ps.is_empty() { None } else { Some((ps, false)) } }
  }
}

fn handle_key_model(m0 : Model, k : @common.Keyboard) -> Model {
  let m = m0
  let key = k.key()
  if key == "Shift" {
    return { ..m, shift_down: true }
  }
  if key == "Control" || key == "Ctrl" {
    return { ..m, ctrl_down: true }
  }
  if m.filter_focused {
    if key == "Escape" {
      return { ..m, filter: "" }
    }
    return m
  }
  match m.field {
    FieldNone => ()
    _ => {
      let (nd, ed) = @demos.edit_text(m.draft, k, 260)
      match ed {
        @demos.Edit::Typed => {
          if nd == m.draft {
            return m
          }
          return { ..m, draft: nd }
        }
        @demos.Edit::Submit =>
          match m.field {
            FieldPath => {
              let target = nd.trim().to_owned()
              return go_dir({ ..m, draft: nd, field: FieldNone, picker_open: false }, target)
            }
            FieldRename(p) => {
              return finish_rename_model({ ..m, draft: nd, field: FieldNone }, p)
            }
            FieldNone => return m
          }
        @demos.Edit::Leave => {
          return { ..m, field: FieldNone, picker_open: false }
        }
        @demos.Edit::Ignored => return m
      }
    }
  }
  let ctrl = k.ctrl_key()
  let shift = k.shift_key()
  let alt = k.alt_key()
  let grid = if m.view == ViewGrid { grid_cols_of(m).max(1) } else { 1 }
  match (key, ctrl, shift, alt) {
    ("Left", _, _, true) => history_go(m, false)
    ("Right", _, _, true) => history_go(m, true)
    ("Up", false, s, _) => step_cursor(m, -grid, s)
    ("Down", false, s, _) => step_cursor(m, grid, s)
    ("Left", false, s, _) if m.view == ViewGrid => step_cursor(m, -1, s)
    ("Right", false, s, _) if m.view == ViewGrid => step_cursor(m, 1, s)
    ("Return" | "KP_Enter", _, _, _) => {
      match m.cursor {
        Some(c) => open_path(m, c)
        None => m
      }
    }
    ("BackSpace", false, _, _) => up_dir(m)
    ("F2", _, _, _) => {
      match m.cursor {
        Some(c) => begin_rename_model(m, c)
        None => m
      }
    }
    ("Delete", _, _, _) => trash_model(m)
    ("Escape", _, _, _) =>
      if m.area_menu_for is Some(_) || m.sort_menu_for is Some(_) || m.picker_open {
        { ..m, area_menu_for: None, sort_menu_for: None, picker_open: false }
      } else {
        { ..m, sel: [], clip: None }
      }
    ("a" | "A", true, _, _) => {
      let sel : Array[String] = []
      for e in visible_items(m) {
        sel.push(e.path)
      }
      { ..m, sel: str_arr_sorted_unique(sel) }
    }
    ("c" | "C", true, _, _) => bookmark_paths_of_sel(m, false)
    ("x" | "X", true, _, _) => bookmark_paths_of_sel(m, true)
    ("v" | "V", true, _, _) => paste_model(m)
    ("d" | "D", true, _, _) => duplicate_model(m)
    ("n" | "N", true, true, _) => new_folder_model(m)
    ("z" | "Z", true, s, _) => undo_model(m, s)
    ("y" | "Y", true, _, _) => undo_model(m, true)
    ("l" | "L", true, _, _) => {
      { ..m, draft: m.dir, field: FieldKind::FieldPath, area_menu_for: None, sort_menu_for: None }
    }
    ("b" | "B", true, _, _) => toggle_bookmark(m)
    ("h" | "H", true, _, _) => { ..m, hidden: !m.hidden }
    ("1", true, _, _) => set_view_model(m, ViewList)
    ("2", true, _, _) => set_view_model(m, ViewGrid)
    ("n" | "N", false, _, false) => toggle_sidebar_active(m)
    (_, true, _, _) if key == " " || key == "space" => toggle_maximize_area(m, m.active_area)
    _ => {
      let cs = key.to_array()
      if !ctrl && !alt && cs.length() == 1 {
        let c = cs[0]
        let ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '_'
        if ok {
          return type_ahead(m, c.to_string())
        }
      }
      m
    }
  }
}

fn toggle_maximize_area(m : Model, aid : Int) -> Model {
  match m.maximized {
    Some(cur) =>
      if cur == aid {
        { ..m, maximized: None }
      } else {
        { ..m, maximized: Some(aid), active_area: aid }
      }
    None =>
      if find_area(m.areas, aid) is Some(_) {
        { ..m, maximized: Some(aid), active_area: aid, area_menu_for: None }
      } else {
        m
      }
  }
}

fn update_pure(m0 : Model, msg : Msg) -> Model {
  let now = @demos.now()
  let m = if m0.now_s == now { m0 } else { { ..m0, now_s: now } }
  match msg {
    Frame => advance_job(m)
    KeyPress(k) => handle_key_model(m, k)
    KeyRelease(k) => {
      let key = k.key()
      if key == "Shift" {
        { ..m, shift_down: false }
      } else if key == "Control" || key == "Ctrl" {
        { ..m, ctrl_down: false }
      } else {
        m
      }
    }
    ViewportResize(w, h) =>
      if w <= 0.0 || h <= 0.0 {
        m
      } else {
        { ..m, win_w: w, win_h: h }
      }
    ItemDown(aid, path, x, y) => {
      let m1 = if !str_arr_has(m.sel, path) || m.ctrl_down || m.shift_down {
        click_select(m, path, m.ctrl_down, m.shift_down)
      } else {
        { ..m, cursor: Some(path), field: FieldNone }
      }
      let m2 = {
        ..m1,
        active_area: aid,
        area_menu_for: None,
        sort_menu_for: None,
        press_item: true,
        drag: Some({
          paths: m1.sel.copy(),
          from_x: x,
          from_y: y,
          at_x: x,
          at_y: y,
          live: false,
        }),
      }
      m2
    }
    BlankDown(aid, x, y) => {
      if m.press_item {
        return { ..m, press_item: false }
      }
      let add = m.ctrl_down || m.shift_down
      let sel = if add { m.sel } else { [] }
      {
        ..m,
        band: Some({ area: aid, from_x: x, from_y: y, to_x: x, to_y: y, add }),
        sel,
        field: FieldNone,
        active_area: aid,
        area_menu_for: None,
        sort_menu_for: None,
        drop: None,
      }
    }
    HeaderDown(aid) => { ..m, press_item: true, active_area: aid }
    PointerMove(x, y) => {
      match m.band {
        Some(b) => {
          let b2 = { ..b, to_x: x, to_y: y }
          return band_apply(m, b2)
        }
        None => ()
      }
      match m.drag {
        Some(d) => {
          let manhattan = (x - d.from_x).abs() + (y - d.from_y).abs()
          let live = d.live || manhattan > 6.0
          let d2 = { ..d, at_x: x, at_y: y, live }
          let drop = compute_drop(m, d.paths, live)
          if d2 == d && m.drop == drop {
            return m
          }
          { ..m, drag: Some(d2), drop }
        }
        None => m
      }
    }
    PointerUp => {
      if m.band is None && m.drag is None && m.drag_split is None && !m.press_item {
        return m
      }
      let mut cur = { ..m, band: None, drag: None, drop: None, drag_split: None, press_item: false }
      match m.drag {
        Some(d) =>
          if d.live {
            match m.drop {
              Some(t) => cur = move_into_model(cur, d.paths, t)
              None => ()
            }
          }
        None => ()
      }
      cur
    }
    OpenPath(p) => open_path(m, p)
    GoDir(p) => go_dir(m, p)
    GoHistory(fwd) => history_go(m, fwd)
    GoUp => up_dir(m)
    SortHeader(k) => {
      if m.sort == k {
        { ..m, desc: !m.desc, area_menu_for: None }
      } else {
        { ..m, sort: k, desc: false, area_menu_for: None }
      }
    }
    SetSortOption(k) => { ..m, sort: k, sort_menu_for: None }
    ToggleSortMenu(pfx) => {
      let next = match m.sort_menu_for {
        Some(cur) => if cur == pfx { None } else { Some(pfx) }
        None => Some(pfx)
      }
      { ..m, sort_menu_for: next, area_menu_for: None }
    }
    ToggleAreaMenu(aid) => {
      let next = match m.area_menu_for {
        Some(cur) => if cur == aid { None } else { Some(aid) }
        None => Some(aid)
      }
      { ..m, area_menu_for: next, sort_menu_for: None, active_area: aid }
    }
    SwitchEditor(aid, ed) => {
      let areas = set_area_editor_pure(m.areas, aid, ed)
      { ..m, areas, area_menu_for: None, active_area: aid }
    }
    SplitAreaMsg(aid, axis) => {
      let (tree, areas) = split_area_pure(
        m.split_tree,
        m.areas,
        aid,
        axis,
        m.next_area_id,
        m.next_split_id,
      )
      {
        ..m,
        split_tree: tree,
        areas,
        next_area_id: m.next_area_id + 1,
        next_split_id: m.next_split_id + 1,
        area_menu_for: None,
      }
    }
    JoinAreaMsg(aid) => {
      let (tree, areas, ok) = join_area_pure(m.split_tree, m.areas, aid)
      if !ok {
        { ..m, area_menu_for: None }
      } else {
        let active = if m.active_area == aid {
          tree_leaves(tree).get(0).unwrap_or(aid)
        } else {
          m.active_area
        }
        let max_id = match m.maximized {
          Some(mx) => if mx == aid { None } else { Some(mx) }
          None => None
        }
        { ..m, split_tree: tree, areas, active_area: active, maximized: max_id, area_menu_for: None }
      }
    }
    ToggleMaximizeMsg(aid) => toggle_maximize_area({ ..m, area_menu_for: None }, aid)
    SetView(v) => set_view_model(m, v)
    ToggleDesc => { ..m, desc: !m.desc }
    ToggleHidden => { ..m, hidden: !m.hidden }
    FilterChanged(s) => { ..m, filter: s }
    FilterFocus(on) => {
      if on {
        { ..m, filter_focused: true, field: FieldNone }
      } else {
        { ..m, filter_focused: false }
      }
    }
    ThumbDial(nd) => {
      let raw = 48.0 + nd.value * 144.0
      let tv = (@math.floor(raw / 8.0 + 0.5) * 8.0).clamp(min=48.0, max=192.0)
      { ..m, thumb_dial: nd, thumb: tv }
    }
    NewFolderMsg => new_folder_model(m)
    BrowseMsg => {
      { ..m, picker_open: true, field: FieldKind::FieldPath, draft: m.dir, area_menu_for: None, sort_menu_for: None }
    }
    PickerJump(p) => go_dir({ ..m, picker_open: false, field: FieldNone }, p)
    PickerGo => {
      let target = m.draft.trim().to_owned()
      go_dir({ ..m, picker_open: false, field: FieldNone }, target)
    }
    PickerClose => { ..m, picker_open: false, field: FieldNone }
    BeginPathEdit => {
      { ..m, draft: m.dir, field: FieldKind::FieldPath, area_menu_for: None, sort_menu_for: None }
    }
    ToggleTree(p) => {
      let open_tree = if str_arr_has(m.open_tree, p) {
        str_arr_remove(m.open_tree, p)
      } else {
        str_arr_add_sorted(m.open_tree, p)
      }
      { ..m, open_tree }
    }
    UndoAction(redo) => undo_model(m, redo)
    FolderEnter(p) => {
      if m.hover_folder == Some(p) {
        return m
      }
      let m1 = { ..m, hover_folder: Some(p) }
      match m1.drag {
        Some(d) => { ..m1, drop: compute_drop(m1, d.paths, d.live) }
        None => m1
      }
    }
    FolderLeave(p) => {
      if m.hover_folder != Some(p) {
        return m
      }
      let m1 = { ..m, hover_folder: None }
      { ..m1, drop: if m1.drop == Some(p) { None } else { m1.drop } }
    }
    SplitDragStart(sid) => { ..m, drag_split: Some(sid), active_area: m.active_area }
    SplitDragMove(x, y) => {
      match m.drag_split {
        None => m
        Some(sid) =>
          match find_branch_rect(m.split_tree, sid, screen_rect_of(m.win_w, m.win_h)) {
            None => m
            Some(br) => {
              let frac = if is_vertical_branch(m.split_tree, sid) {
                if br.w > 0.0 { (x - br.x) / br.w } else { 0.5 }
              } else {
                if br.h > 0.0 { (y - br.y) / br.h } else { 0.5 }
              }
              { ..m, split_tree: map_branch_factor(m.split_tree, sid, frac) }
            }
          }
      }
    }
    HoverW(id) => if m.hover_w == id { m } else { { ..m, hover_w: id } }
    TogglePreviewSec => { ..m, sec_preview: !m.sec_preview }
    TogglePropsSec => { ..m, sec_props: !m.sec_props }
  }
}

fn is_vertical_branch(tree : SplitNode, sid : Int) -> Bool {
  match tree {
    SplitNode::Leaf(_) => false
    SplitNode::Branch(axis, _, a, b, id) =>
      if id == sid {
        axis == "v"
      } else if has_branch(a, sid) {
        is_vertical_branch(a, sid)
      } else {
        is_vertical_branch(b, sid)
      }
  }
}

fn has_branch(tree : SplitNode, sid : Int) -> Bool {
  match tree {
    SplitNode::Leaf(_) => false
    SplitNode::Branch(_, _, a, b, id) => id == sid || has_branch(a, sid) || has_branch(b, sid)
  }
}

fn update(m : Model, msg : Msg, _emit : @cmd.Emit[Msg]) -> (Model, @cmd.Cmd) {
  (update_pure(m, msg), @cmd.none)
}

fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  let subs : Array[@sub.Sub] = [
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(KeyPress(k)) })),
    @sub.on_key_up(@cmd.Emit(fn(k : @common.Keyboard) { emit(KeyRelease(k)) })),
    @sub.on_mouse_move(@cmd.Emit(fn(ev : @common.Mouse) {
      let p = ev.client_pos()
      emit(PointerMove(p.x, p.y))
    })),
    @sub.on_resize(@cmd.Emit(fn(vp : @common.Viewport) { emit(ViewportResize(vp.width, vp.height)) })),
  ]
  if m.job is Some(_) {
    subs.push(@sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })))
  }
  @sub.batch(subs)
}
