#derive(Eq)
priv struct UploadFile {
  name : String
  kb : Int
  started_s : Double
}

#derive(Eq)
priv struct Draft {
  kind : String
  to : String
  cc : String
  subject : String
  body : String
  signature : Int
  files : Array[UploadFile]
  rev : Int
}

#derive(Eq)
priv struct UndoItem {
  what : String
  before : Array[MailItem]
}

#derive(Eq)
priv struct Outgoing {
  msg : MailItem
  send_at_s : Double
}

#derive(Eq)
priv struct Toast {
  text : String
  at_s : Double
  can_undo : Bool
}

#derive(Eq)
priv struct Rules {
  archive_days : Double
  auto_archive : Bool
  read_on_open : Bool
  snippets : Bool
  threads : Bool
  density : Double
}

#derive(Eq)
priv struct MailDrag {
  id : Int
  x0 : Double
  y0 : Double
  x : Double
  y : Double
  moved : Bool
}

#derive(Eq)
priv struct ScrubState {
  target : Int
  start_x : Double
  start_val : Double
  moved : Bool
}

#derive(Eq)
priv struct SplitDrag {
  node_id : Int
  axis : Axis
  start_pos : Double
  start_factor : Double
  extent : Double
}

#derive(Eq)
priv struct Model {
  msgs : Array[MailItem]
  next_id : Int
  labels : Array[Label]
  account : Int
  view : View
  query : String
  sort : Int
  sel : Array[Int]
  cursor : Int?
  anchor : Int?
  draft : Draft?
  undo : Array[UndoItem]
  redo : Array[UndoItem]
  toast : Toast?
  toast_seq : Int
  toast_anim : Bool
  outgoing : Outgoing?
  undo_draft : Draft?
  rules : Rules
  drag : MailDrag?
  suppress_click : Bool
  hover_drop : View?
  sides : (Bool, Bool)
  arrived : Int
  next_arrival : Double
  now_s : Double
  shift_down : Bool
  ctrl_down : Bool
  focus_field : String
  blur_gen : Int
  search_capture : Bool
  hover_w : String
  open_menu : String
  color_picker : Int?
  editor_menu_uid : Int?
  tree : Split
  layout_text : String
  layout_init : String
  maximized_uid : Int?
  active_area : Int
  split_drag : SplitDrag?
  scrub : ScrubState?
  days_edit : String?
  panel_overrides : Array[(Int, Bool)]
  rules_open : Bool
  display_open : Bool
  vp_w : Double
  vp_h : Double
  area_seq : Int
  node_seq : Int
}

priv enum Msg {
  Frame(Double)
  KeyDown(@common.Keyboard)
  KeyUp(@common.Keyboard)
  GlobalMouseMove(Double, Double)
  GlobalMouseUp(Double, Double)
  ViewportResize(Double, Double)
  HoverWidget(String)
  SetActiveArea(Int)
  ClosePopups
  ToggleMenu(String)
  ToggleEditorMenu(Int)
  SetAreaEditor(Int, EditorKind)
  SelectAccount(Int)
  SelectSort(Int)
  SelectSignature(Int)
  ToggleFoldersSide
  ToggleReaderSide
  ToggleMaximize(Int)
  SplitArea(Int, Axis)
  JoinArea(Int)
  ResetLayout
  SplitDragStart(Int, Axis, Double, Double, Double, Double, Double)
  FolderClicked(View)
  FolderHover(View, Bool)
  RowMouseDown(Int, Double, Double)
  RowClicked(Int)
  RowCheck(Int, Bool)
  ToggleOneStar(Int)
  ToggleLabelOnMsg(Int, Int, Bool)
  SetImportance(Int, Int)
  MoveFolderTo(Int, Folder)
  ToolAction(String)
  TogglePanel(Int, Bool)
  OpenCompose(String)
  AttachFile
  DiscardDraft
  SendDraft
  UndoOrUnsend
  UndoOnly
  ScrubStart(Int, Double)
  ToggleRulesPanel
  ToggleDisplayPanel
  SetAutoArchive(Bool)
  SetReadOpen(Bool)
  SetSnippets(Bool)
  SetThreads(Bool)
  ApplyRulesNow
  ToggleSwatch(Int)
  PickLabelColor(Int, String)
  SearchInput(String)
  SearchFocus
  SearchBlur
  ComposeFieldInput(String, String)
  ComposeFieldFocus(String)
  ComposeFieldBlur(String)
}

const WIN_W : Double = 1440.0
const WIN_H : Double = 860.0
const TOPBAR_H : Double = 34.0
const STATUS_H : Double = 26.0

fn screen_box(m : Model) -> Rect {
  { x: 0.0, y: 0.0, w: m.vp_w, h: (m.vp_h - TOPBAR_H - STATUS_H).max(1.0) }
}

fn init_model() -> Model {
  let tree = init_split()
  let layout_text = serialize_split(tree)
  {
    msgs: seed_items(),
    next_id: raw_seeds().length() + 1,
    labels: initial_labels(),
    account: 0,
    view: VwFolder(FldInbox),
    query: "",
    sort: 0,
    sel: [1],
    cursor: Some(1),
    anchor: Some(1),
    draft: None,
    undo: [],
    redo: [],
    toast: None,
    toast_seq: 0,
    toast_anim: true,
    outgoing: None,
    undo_draft: None,
    rules: {
      archive_days: 30.0,
      auto_archive: false,
      read_on_open: true,
      snippets: true,
      threads: true,
      density: 1.0,
    },
    drag: None,
    suppress_click: false,
    hover_drop: None,
    sides: (false, true),
    arrived: 0,
    next_arrival: 30.0,
    now_s: 0.0,
    shift_down: false,
    ctrl_down: false,
    focus_field: "",
    blur_gen: 0,
    search_capture: false,
    hover_w: "",
    open_menu: "",
    color_picker: None,
    editor_menu_uid: None,
    tree,
    layout_text,
    layout_init: layout_text,
    maximized_uid: None,
    active_area: 3,
    split_drag: None,
    scrub: None,
    days_edit: None,
    panel_overrides: [],
    rules_open: true,
    display_open: true,
    vp_w: WIN_W,
    vp_h: WIN_H,
    area_seq: 4,
    node_seq: 3,
  }
}

fn with_synced_layout(m : Model, tree : Split) -> Model {
  { ..m, tree, layout_text: serialize_split(tree) }
}

fn pointer_pos(m : @common.Mouse) -> (Double, Double) {
  (m.client_pos().x, m.client_pos().y)
}

fn handle_key_up(m : Model, k : @common.Keyboard) -> Model {
  let key = k.key()
  if key == "Shift" {
    { ..m, shift_down: false }
  } else if key == "Control" || key == "Ctrl" {
    { ..m, ctrl_down: false }
  } else {
    m
  }
}

fn handle_key(m : Model, k : @common.Keyboard, now_s : Double) -> Model {
  let key = k.key()
  match m.days_edit {
    Some(draft) => {
      let (next, ed) = @demos.edit_text(draft, k, 32)
      return match ed {
        @demos.Edit::Typed => { ..m, days_edit: Some(next) }
        @demos.Edit::Submit => commit_days_edit(m, now_s)
        @demos.Edit::Leave => { ..m, days_edit: None, focus_field: "" }
        @demos.Edit::Ignored => m
      }
    }
    None => ()
  }
  let mut cur = m
  if key == "Shift" {
    cur = { ..cur, shift_down: true }
  } else if key == "Control" || key == "Ctrl" {
    cur = { ..cur, ctrl_down: true }
  }
  if cur.focus_field != "" {
    if key == "Escape" || key == "Return" || key == "KP_Enter" {
      if key == "Escape" && cur.focus_field == "search" {
        cur = apply_query(cur, "")
      }
      return {
        ..cur,
        focus_field: "",
        search_capture: false,
        blur_gen: cur.blur_gen + 1,
      }
    }
    return cur
  }
  if cur.search_capture && !k.ctrl_key() {
    let (next_q, ed) = @demos.edit_text(cur.query, k, 200)
    match ed {
      @demos.Edit::Typed => return apply_query(cur, next_q)
      @demos.Edit::Submit => return { ..cur, search_capture: false }
      @demos.Edit::Leave => return { ..{ ..cur, search_capture: false }, query: "" }
      @demos.Edit::Ignored => return cur
    }
  }
  let ctrl = k.ctrl_key()
  if !ctrl && (key == "j" || key == "J" || key == "Down") {
    step_sel(cur, true)
  } else if !ctrl && (key == "k" || key == "K" || key == "Up") {
    step_sel(cur, false)
  } else if !ctrl && (key == "Return" || key == "o" || key == "O") {
    match cur.cursor {
      Some(c) => open_msg(cur, c)
      None => cur
    }
  } else if !ctrl && (key == "e" || key == "E") {
    move_to(cur, targets(cur), FldArchive, now_s)
  } else if !ctrl && (key == "Delete" || key == "Del" || key == "#" || key == "numbersign") {
    move_to(cur, targets(cur), FldTrash, now_s)
  } else if !ctrl && (key == "s" || key == "S") {
    star_action(cur, now_s)
  } else if !ctrl && (key == "u" || key == "U") {
    toggle_read_action(cur, now_s)
  } else if !ctrl && (key == "r" || key == "R") {
    compose(cur, "Reply", now_s)
  } else if !ctrl && (key == "a" || key == "A") {
    compose(cur, "Reply all", now_s)
  } else if !ctrl && (key == "f" || key == "F") {
    compose(cur, "Forward", now_s)
  } else if !ctrl && (key == "c" || key == "C") {
    compose(cur, "New message", now_s)
  } else if ctrl && (key == "a" || key == "A") {
    let rs = rows(cur)
    let ids : Array[Int] = []
    for r in rs { ids.push(r.id) }
    { ..cur, sel: ids }
  } else if ctrl && (key == "z" || key == "Z") {
    if k.shift_key() { redo_action(cur, now_s) } else { undo_or_unsend(cur, now_s) }
  } else if ctrl && (key == "y" || key == "Y") {
    redo_action(cur, now_s)
  } else if !ctrl && (key == "n" || key == "N") {
    toggle_sidebar_for_area(cur, cur.active_area)
  } else if ctrl && (key == "space" || key == " ") {
    toggle_maximize_uid(cur, cur.active_area)
  } else if !ctrl && key == "/" {
    { ..cur, search_capture: true, open_menu: "", color_picker: None }
  } else if key == "Escape" {
    if cur.color_picker is Some(_) {
      { ..cur, color_picker: None }
    } else if cur.open_menu != "" || cur.editor_menu_uid is Some(_) {
      { ..cur, open_menu: "", editor_menu_uid: None }
    } else if cur.draft is Some(_) {
      { ..cur, draft: None }
    } else if !cur.sel.is_empty() || cur.query != "" {
      { ..cur, sel: [], query: "" }
    } else if cur.maximized_uid is Some(_) {
      { ..cur, maximized_uid: None }
    } else {
      cur
    }
  } else {
    cur
  }
}

fn tool_action(m : Model, kind : String, now_s : Double) -> Model {
  let ids = targets(m)
  match kind {
    "archive" => move_to(m, ids, FldArchive, now_s)
    "delete" => move_to(m, ids, FldTrash, now_s)
    "spam" => move_to(m, ids, FldSpam, now_s)
    "star" => star_action(m, now_s)
    "read" => toggle_read_action(m, now_s)
    "flag" => flag_action(m, now_s)
    _ => m
  }
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let now = @demos.now()
  let next : Model = match msg {
    Frame(ts_s) => settle_time(m, ts_s)
    KeyDown(k) => settle_time(handle_key(m, k, now), now)
    KeyUp(k) => handle_key_up(m, k)
    GlobalMouseMove(x, y) => on_pointer_move(m, x, y)
    GlobalMouseUp(x, y) => on_pointer_up(m, x, y, now)
    ViewportResize(w, h) => {
      if w <= 0.0 || h <= 0.0 { m } else { { ..m, vp_w: w, vp_h: h } }
    }
    HoverWidget(id) => if m.hover_w == id { m } else { { ..m, hover_w: id } }
    SetActiveArea(uid) => if m.active_area == uid { m } else { { ..m, active_area: uid } }
    ClosePopups => {
      let base = if m.days_edit is Some(_) { commit_days_edit(m, now) } else { m }
      if base.open_menu == "" && base.editor_menu_uid is None && base.color_picker is None {
        base
      } else {
        { ..base, open_menu: "", editor_menu_uid: None, color_picker: None }
      }
    }
    ToggleMenu(name) => {
      let next_open = if m.open_menu == name { "" } else { name }
      { ..m, open_menu: next_open, editor_menu_uid: None, color_picker: None }
    }
    ToggleEditorMenu(uid) => {
      let next_uid : Int? = if m.editor_menu_uid == Some(uid) { None } else { Some(uid) }
      { ..m, editor_menu_uid: next_uid, open_menu: "" }
    }
    SetAreaEditor(uid, ed) => {
      let t = set_tree_editor(m.tree, uid, ed)
      { ..with_synced_layout(m, t), editor_menu_uid: None, active_area: uid }
    }
    SelectAccount(i) => {
      let acct = i.clamp(min=0, max=accounts().length() - 1)
      let m1 = { ..m, account: acct, view: VwFolder(FldInbox), draft: None, open_menu: "", color_picker: None }
      select_view(m1, VwFolder(FldInbox))
    }
    SelectSort(i) => { ..m, sort: i.clamp(min=0, max=sort_names().length() - 1), open_menu: "" }
    SelectSignature(i) => {
      match m.draft {
        None => m
        Some(d) => {
          let sigs = signatures()
          if i < 0 || i >= sigs.length() {
            m
          } else {
            let old = sigs[d.signature].1
            let news = sigs[i].1
            let body = if old.is_empty() { news + d.body } else { replace_first_str(d.body, old, news) }
            let d2 = { ..d, body, signature: i, rev: d.rev + 1 }
            { ..m, draft: Some(d2), open_menu: "" }
          }
        }
      }
    }
    ToggleFoldersSide => { ..m, sides: (!m.sides.0, m.sides.1) }
    ToggleReaderSide => { ..m, sides: (m.sides.0, !m.sides.1) }
    ToggleMaximize(uid) => toggle_maximize_uid(m, uid)
    SplitArea(uid, axis) => {
      let t = split_tree(m.tree, uid, axis, 0.5, m.area_seq, m.node_seq)
      { ..with_synced_layout(m, t), area_seq: m.area_seq + 1, node_seq: m.node_seq + 1, maximized_uid: None }
    }
    JoinArea(uid) => {
      let t = join_tree(m.tree, uid)
      let max_uid = match m.maximized_uid {
        Some(mu) if area_rect_by_uid(t, mu, screen_box(m)) is None => None
        other => other
      }
      { ..with_synced_layout(m, t), maximized_uid: max_uid }
    }
    ResetLayout => {
      match parse_split(m.layout_init) {
        Some(t) => {
          let order = leaf_order(t)
          let first_uid = if order.is_empty() { 1 } else { order[0].0 }
          { ..with_synced_layout(m, t), maximized_uid: None, active_area: first_uid, editor_menu_uid: None }
        }
        None => m
      }
    }
    SplitDragStart(nid, axis, px, py, factor, parent_w, parent_h) => {
      let start_pos = if axis == AxV { px } else { py }
      let extent = (if axis == AxV { parent_w } else { parent_h }) - SPLIT_BORDER
      { ..m, split_drag: Some({ node_id: nid, axis, start_pos, start_factor: factor, extent: extent.max(1.0) }) }
    }
    FolderClicked(v) => {
      match m.drag {
        Some(d) if d.moved => drop_on({ ..m, drag: None, hover_drop: None }, d.id, Some(v), now)
        _ => select_view({ ..m, drag: None, hover_drop: None, suppress_click: false }, v)
      }
    }
    FolderHover(v, over) => {
      if m.drag is Some(_) {
        if over {
          { ..m, hover_drop: Some(v) }
        } else if m.hover_drop == Some(v) {
          { ..m, hover_drop: None }
        } else {
          m
        }
      } else {
        m
      }
    }
    RowMouseDown(id, x, y) => {
      { ..m, drag: Some({ id, x0: x, y0: y, x, y, moved: false }), suppress_click: false }
    }
    RowClicked(id) => {
      if m.suppress_click {
        { ..m, suppress_click: false, drag: None }
      } else {
        { ..click_row(m, id, m.shift_down, m.ctrl_down), drag: None, hover_drop: None }
      }
    }
    RowCheck(id, checked) => {
      let sel = if checked {
        if int_in_array(m.sel, id) { m.sel } else {
          let arr = m.sel.copy()
          arr.push(id)
          arr
        }
      } else {
        array_without(m.sel, id)
      }
      { ..m, sel, drag: None, hover_drop: None, suppress_click: false }
    }
    ToggleOneStar(id) => {
      let on = match find_msg(m, id) {
        Some(item) => !item.starred
        None => true
      }
      act(m, if on { "Starred" } else { "Unstarred" }, [id], fn(it) { { ..it, starred: on } }, now)
    }
    ToggleLabelOnMsg(id, idx, checked) => {
      if idx < 0 || idx >= m.labels.length() {
        m
      } else {
        let bit0 = 1 << idx
        let cur_bit = match find_msg(m, id) {
          Some(item) => (item.labels & bit0) != 0
          None => !checked
        }
        if cur_bit == checked {
          m
        } else {
        let lname = m.labels[idx].name
        let bit = 1 << idx
        act(m, (if checked { "Labelled " } else { "Unlabelled " }) + lname, [id], fn(it) {
          let labels = if checked {
            it.labels | bit
          } else if (it.labels & bit) != 0 {
            it.labels - bit
          } else {
            it.labels
          }
          { ..it, labels }
        }, now)
        }
      }
    }
    SetImportance(id, v) => {
      let msgs = set_msg_in(m.msgs, id, fn(it) { { ..it, importance: v } })
      { ..m, msgs }
    }
    MoveFolderTo(id, f) => {
      let m1 = { ..m, open_menu: "" }
      match find_msg(m1, id) {
        Some(item) if item.folder == f => m1
        _ => move_to(m1, [id], f, now)
      }
    }
    ToolAction(kind) => tool_action(m, kind, now)
    TogglePanel(id, cur_open) => {
      let arr : Array[(Int, Bool)] = []
      let mut found = false
      for pair in m.panel_overrides {
        if pair.0 == id {
          arr.push((id, !cur_open))
          found = true
        } else {
          arr.push(pair)
        }
      }
      if !found { arr.push((id, !cur_open)) }
      { ..m, panel_overrides: arr }
    }
    OpenCompose(kind) => compose({ ..m, open_menu: "", color_picker: None, editor_menu_uid: None }, kind, now)
    AttachFile => {
      match m.draft {
        None => m
        Some(d) => {
          let files = [("frame_0420.exr", 9400), ("notes.txt", 6), ("lookdev.blend", 21000), ("ref_board.jpg", 2300)]
          let pick = files[d.files.length() % files.length()]
          let arr = d.files.copy()
          arr.push({ name: pick.0, kb: pick.1, started_s: now })
          { ..m, draft: Some({ ..d, files: arr }) }
        }
      }
    }
    DiscardDraft => {
      if m.draft is None { m } else {
        with_toast({ ..m, draft: None }, "Draft discarded", now, false)
      }
    }
    SendDraft => send_draft(m, now)
    UndoOrUnsend => undo_or_unsend(m, now)
    UndoOnly => undo_action(m, now)
    ScrubStart(target, px) => {
      if target == 0 && m.days_edit is Some(_) {
        m
      } else {
        let val = if target == 0 { m.rules.archive_days } else { m.rules.density }
        { ..m, scrub: Some({ target, start_x: px, start_val: val, moved: false }), focus_field: "", search_capture: false }
      }
    }
    ToggleRulesPanel => { ..m, rules_open: !m.rules_open }
    ToggleDisplayPanel => { ..m, display_open: !m.display_open }
    SetAutoArchive(on) => {
      let m1 = { ..m, rules: { ..m.rules, auto_archive: on } }
      if on { apply_rules(m1, now) } else { m1 }
    }
    SetReadOpen(on) => { ..m, rules: { ..m.rules, read_on_open: on } }
    SetSnippets(on) => { ..m, rules: { ..m.rules, snippets: on } }
    SetThreads(on) => { ..m, rules: { ..m.rules, threads: on } }
    ApplyRulesNow => apply_rules(m, now)
    ToggleSwatch(i) => {
      if i < 0 || i >= m.labels.length() { m } else {
        { ..m, color_picker: if m.color_picker == Some(i) { None } else { Some(i) } }
      }
    }
    PickLabelColor(i, hex) => {
      if i < 0 || i >= m.labels.length() {
        m
      } else {
        let arr = m.labels.copy()
        arr[i] = { ..arr[i], color: hex }
        { ..m, labels: arr, color_picker: None }
      }
    }
    SearchInput(s) => apply_query(m, s)
    SearchFocus => { ..m, focus_field: "search", search_capture: false }
    SearchBlur => if m.focus_field == "search" { { ..m, focus_field: "" } } else { m }
    ComposeFieldInput(field, s) => {
      match m.draft {
        None => m
        Some(d) => {
          let d2 = match field {
            "to" => { ..d, to: s }
            "cc" => { ..d, cc: s }
            "subject" => { ..d, subject: s }
            _ => { ..d, body: s }
          }
          { ..m, draft: Some(d2) }
        }
      }
    }
    ComposeFieldFocus(field) => { ..m, focus_field: field, search_capture: false }
    ComposeFieldBlur(field) => if m.focus_field == field { { ..m, focus_field: "" } } else { m }
  }
  (next, @cmd.none)
}

fn on_pointer_move(m : Model, x : Double, y : Double) -> Model {
  let mut cur = m
  match m.split_drag {
    Some(sd) => {
      let pos = if sd.axis == AxV { x } else { y }
      let f = sd.start_factor + (pos - sd.start_pos) / sd.extent
      cur = with_synced_layout(cur, set_tree_factor(cur.tree, sd.node_id, f))
    }
    None => ()
  }
  match cur.scrub {
    Some(sc) => {
      let dx = x - sc.start_x
      let far = sc.moved || dx.abs() > 3.0
      if far {
        if sc.target == 0 {
          let days = (sc.start_val + dx / 16.0).round().clamp(min=1.0, max=365.0)
          cur = { ..cur, rules: { ..cur.rules, archive_days: days } }
        } else {
          let d = (sc.start_val + dx / 40.0).round().clamp(min=0.0, max=2.0)
          cur = { ..cur, rules: { ..cur.rules, density: d } }
        }
      }
      cur = { ..cur, scrub: Some({ ..sc, moved: far }) }
    }
    None => ()
  }
  match cur.drag {
    Some(d) => {
      let far = d.moved || (x - d.x0).abs() + (y - d.y0).abs() > 6.0
      let nx = if far { x } else { d.x0 }
      let ny = if far { y } else { d.y0 }
      let drop_v = if far { drop_target_at(cur, x, y) } else { None }
      cur = { ..cur, drag: Some({ ..d, x: nx, y: ny, moved: far }), hover_drop: drop_v }
    }
    None => ()
  }
  cur
}

fn on_pointer_up(m : Model, x : Double, y : Double, now_s : Double) -> Model {
  let mut cur = m
  if cur.split_drag is Some(_) {
    cur = { ..cur, split_drag: None }
  }
  match cur.scrub {
    Some(sc) => {
      cur = { ..cur, scrub: None }
      if !sc.moved {
        if sc.target == 0 {
          cur = { ..cur, days_edit: Some(fmt_clean(cur.rules.archive_days, 2)), focus_field: "days-edit", blur_gen: cur.blur_gen + 1 }
        } else {
          let next_d = ((cur.rules.density.to_int() + 1) % 3).to_double()
          cur = { ..cur, rules: { ..cur.rules, density: next_d } }
        }
      }
    }
    None => ()
  }
  match cur.drag {
    Some(d) => {
      if d.moved {
        let target = match drop_target_at(cur, x, y) {
          Some(v) => Some(v)
          None => cur.hover_drop
        }
        let cleared = { ..cur, drag: None, hover_drop: None, suppress_click: true }
        drop_on(cleared, d.id, target, now_s)
      } else {
        { ..cur, drag: None, hover_drop: None }
      }
    }
    None => cur
  }
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(ts : Double) { emit(Msg::Frame(ts / 1000.0)) })),
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Msg::KeyDown(k)) })),
    @sub.on_key_up(@cmd.Emit(fn(k : @common.Keyboard) { emit(Msg::KeyUp(k)) })),
    @sub.on_mouse_move(@cmd.Emit(fn(m : @common.Mouse) {
      let p = pointer_pos(m)
      emit(Msg::GlobalMouseMove(p.0, p.1))
    })),
    @sub.on_resize(@cmd.Emit(fn(vp : @common.Viewport) { emit(Msg::ViewportResize(vp.width, vp.height)) })),
  ])
}
