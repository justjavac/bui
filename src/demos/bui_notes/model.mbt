// TEA Model, Msg, update, subscriptions and app assembly for Tessera.

#derive(Eq)
enum At {
  AtTitle
  AtBlock(Int)
}

#derive(Eq)
struct Sel {
  slot : Int
  at : At
}

#derive(Eq)
enum Drag {
  DragPage(Int, Double, Bool, Drop?)
  DragBlock(Int, Int, Int)
  DragCard(Int, Int, Double, Bool, Status?)
}

#derive(Eq)
struct Model {
  space : Space
  undo : Array[Space]
  redo : Array[Space]
  typing : Bool
  open : Array[Int]
  sel : Sel?
  menu : Int
  query : String
  props : Bool
  field : (Int, Int)? // (slot, block index) open in a Blender text field
  collapsed : Array[Int]
  drag : Drag?
  status : String
  focus_input : String?
  ctrl_down : Bool
  hover_w : String
  hover_block : Int?
  hover_blk_slot : Int
  hover_row : Int?
  skip_press : Bool
  keep_pop : Bool
  open_dd : String?
  swatch_pop : String?
  split : Split
  maximized : Int?
  active_leaf : Int
  drag_split : Int?
  est_scrub : (Int, Int, Double, Double)?
  next_uid : Int
  next_bid : Int
  vp_w : Double
  vp_h : Double
}

fn sel_block(m : Model) -> Int? {
  match m.sel {
    Some(s) =>
      match s.at {
        AtBlock(i) => Some(i)
        AtTitle => None
      }
    None => None
  }
}

priv enum Msg {
  MKeyDown(@common.Keyboard)
  MKeyUp(@common.Keyboard)
  MResize(Double, Double)
  MFocusInput(String)
  MBlurInput(String)
  MSearchInput(String)
  MSearchCommit(String)
  MHoverW(String)
  MBlockHover(Int, Int)
  MRowHover(Int)
  MLeafActive(Int)
  MStarDown(Int)
  MArrowDown(Int)
  MFavRowClick(Int)
  MResultClick(Int, Int)
  MTreeRowDown(Int, Double)
  MPageDragOver(Drop, Double)
  MMenuPick(Int)
  MCrumbOpen(Int, Int)
  MFavToggleSlot(Int)
  MSetFavSlot(Int, Bool)
  MSwapOpen
  MSubpageNew(Int)
  MNewPageRoot
  MUndoStep(Bool)
  MPropsToggle
  MBlockPress(Int, Int)
  MBlockDblClick(Int, Int)
  MTodoDown(Int, Int)
  MToggleFoldDown(Int, Int)
  MGripDown(Int, Int, Double)
  MBlockDragOver(Int, Int, Bool)
  MTailDragOver(Int)
  MTailDown(Int)
  MTitleDown(Int)
  MFieldInput(Int, Int, String)
  MFieldCommit
  MDbViewSet(Int, DbView)
  MDbFilterSet(Int, Status?)
  MDbSortClick(Int, DbSort)
  MDbNewTask(Int)
  MDbNameInput(Int, Int, String)
  MDbNameCommit
  MDdToggle(String)
  MDbStatusSet(Int, Int, Int)
  MDbTagSet(Int, Int, Int)
  MIconSet(Int, Int)
  MSwatchToggle(String)
  MCoverSet(Int, Int)
  MTagColorSet(Int, Int, Int)
  MEstimateSet(Int, Int, Double)
  MEstimateScrubDown(Int, Int, Double)
  MCardDown(Int, Int, Double)
  MCardDragOver(Int, Int, Double)
  MRootDown
  MRootMove(Double, Double)
  MRootUp
  MSplitDown(Int)
  MSplitMove(Int, Double)
}

fn init_model() -> Model {
  {
    space: sample_space(),
    undo: [],
    redo: [],
    typing: false,
    open: [0, 5],
    sel: None,
    menu: 0,
    query: "",
    props: true,
    field: None,
    collapsed: [],
    drag: None,
    status: "",
    focus_input: None,
    ctrl_down: false,
    hover_w: "",
    hover_block: None,
    hover_blk_slot: 0,
    hover_row: None,
    skip_press: false,
    keep_pop: false,
    open_dd: None,
    swatch_pop: None,
    split: initial_split(),
    maximized: None,
    active_leaf: 11,
    drag_split: None,
    est_scrub: None,
    next_uid: 20,
    next_bid: 10,
    vp_w: 1440.0,
    vp_h: 900.0,
  }
}

fn update_pure(m : Model, msg : Msg) -> Model {
  match msg {
    MKeyDown(k) => key_down_routed(m, k)
    MKeyUp(k) => {
      if k.key() == "Control" || k.code() == "Control" {
        { ..m, ctrl_down: false }
      } else {
        m
      }
    }
    MResize(w, h) => { ..m, vp_w: w, vp_h: h }
    MFocusInput(id) => { ..m, focus_input: Some(id) }
    MBlurInput(id) =>
      if m.focus_input == Some(id) {
        { ..m, focus_input: None }
      } else {
        m
      }
    MSearchInput(s) => { ..m, query: s }
    MSearchCommit(s) => { ..m, query: s }
    MHoverW(id) => { ..m, hover_w: id }
    MBlockHover(slot, i) =>
      if i < 0 {
        { ..m, hover_block: None }
      } else {
        { ..m, hover_block: Some(i), hover_blk_slot: slot }
      }
    MRowHover(p) => { ..m, hover_row: if p < 0 { None } else { Some(p) } }
    MLeafActive(uid) => { ..m, active_leaf: uid }
    MStarDown(p) => {
      let sp = m.space
      if p < 0 || p >= sp.pages.length() {
        return m
      }
      let fav = !sp.pages[p].fav
      let m1 = edit_space(m, false, fn(s) {
        sp_map_page(s, p, fn(pg) { { ..pg, fav: fav } })
      })
      { ..m1, skip_press: true }
    }
    MArrowDown(p) => {
      let c = m.collapsed.copy()
      let mut at = -1
      for i = 0; i < c.length(); i = i + 1 {
        if c[i] == p {
          at = i
          break
        }
      }
      if at >= 0 {
        let _ = c.remove(at)
      } else {
        c.push(p)
      }
      { ..m, collapsed: c, skip_press: true }
    }
    MFavRowClick(p) => {
      let slot = if m.ctrl_down { 1 } else { 0 }
      open_slot_page(m, slot, p)
    }
    MResultClick(p, i) => {
      let m1 = open_slot_page(m, 0, p)
      let m2 = if i >= 0 { select_at(m1, 0, AtBlock(i)) } else { m1 }
      { ..m2, focus_input: None }
    }
    MTreeRowDown(p, y) => {
      if m.skip_press {
        { ..m, skip_press: false }
      } else {
        { ..m, drag: Some(DragPage(p, y, false, None)) }
      }
    }
    MPageDragOver(drop, y) =>
      match m.drag {
        Some(DragPage(q, y0, live, _)) => {
          let nl = live || (y - y0).abs() > 4.0
          {
            ..m,
            drag: Some(DragPage(q, y0, nl, if nl { Some(drop) } else { None })),
          }
        }
        _ => m
      }
    MMenuPick(k) => {
      let specs = kind_specs()
      if k >= 0 && k < specs.length() {
        turn_into(m, specs[k].0)
      } else {
        m
      }
    }
    MCrumbOpen(slot, page) => open_slot_page(m, slot, page)
    MFavToggleSlot(slot) => {
      if slot < 0 || slot >= 2 {
        return m
      }
      let p = m.open[slot]
      if p < 0 || p >= m.space.pages.length() {
        return m
      }
      let fav = !m.space.pages[p].fav
      edit_space(m, false, fn(sp) {
        sp_map_page(sp, p, fn(pg) { { ..pg, fav: fav } })
      })
    }
    MSetFavSlot(slot, fav) => {
      if slot < 0 || slot >= 2 {
        return m
      }
      let p = m.open[slot]
      edit_space(m, false, fn(sp) {
        sp_map_page(sp, p, fn(pg) { { ..pg, fav: fav } })
      })
    }
    MSwapOpen => {
      let o = m.open.copy()
      if o.length() >= 2 {
        let t = o[0]
        o[0] = o[1]
        o[1] = t
      }
      { ..m, open: o }
    }
    MSubpageNew(slot) =>
      if slot >= 0 && slot < 2 {
        new_page(m, Some(m.open[slot]))
      } else {
        m
      }
    MNewPageRoot => new_page(m, None)
    MUndoStep(back) => undo_step(m, back)
    MPropsToggle => { ..m, props: !m.props }
    MBlockPress(slot, i) => {
      if m.skip_press {
        { ..m, skip_press: false }
      } else if m.field == Some((slot, i)) {
        m
      } else {
        let m1 = select_at(m, slot, AtBlock(i))
        { ..m1, field: None }
      }
    }
    MBlockDblClick(slot, i) => {
      if m.field == Some((slot, i)) {
        return m
      }
      let p = m.open[slot]
      let bs = sp_blocks(m.space, p)
      if i < 0 || i >= bs.length() {
        return m
      }
      let b = bs[i]
      let m1 = select_at(m, slot, AtBlock(i))
      if kind_texty(b.kind) {
        {
          ..m1,
          field: Some((slot, i)),
          status: "Click the field to edit the text anywhere; Enter keeps it",
        }
      } else {
        { ..m1, field: None }
      }
    }
    MTodoDown(slot, i) => {
      let p = m.open[slot]
      let m1 = edit_space(m, false, fn(sp) {
        sp_edit_blocks(sp, p, fn(bs) {
          if i >= 0 && i < bs.length() {
            match bs[i].kind {
              Todo(d) => bs[i] = { ..bs[i], kind: Todo(!d) }
              _ => ()
            }
          }
        })
      })
      { ..m1, skip_press: true }
    }
    MToggleFoldDown(slot, i) => {
      let p = m.open[slot]
      let m1 = edit_space(m, false, fn(sp) {
        sp_edit_blocks(sp, p, fn(bs) {
          if i >= 0 && i < bs.length() {
            match bs[i].kind {
              Toggle(o) => bs[i] = { ..bs[i], kind: Toggle(!o) }
              _ => ()
            }
          }
        })
      })
      { ..m1, skip_press: true }
    }
    MGripDown(slot, i, _y) => {
      let m1 = select_at(m, slot, AtBlock(i))
      { ..m1, drag: Some(DragBlock(slot, i, i)), skip_press: true, field: None }
    }
    MBlockDragOver(slot, i, above) =>
      match m.drag {
        Some(DragBlock(s, from, _)) if s == slot => {
          let to = if above { i } else { i + 1 }
          { ..m, drag: Some(DragBlock(s, from, to)) }
        }
        _ => m
      }
    MTailDragOver(slot) =>
      match m.drag {
        Some(DragBlock(s, from, _)) if s == slot => {
          let n = sp_blocks(m.space, m.open[slot]).length()
          { ..m, drag: Some(DragBlock(s, from, n)) }
        }
        _ => m
      }
    MTailDown(slot) => {
      if slot < 0 || slot >= 2 {
        return m
      }
      let p = m.open[slot]
      let bs = sp_blocks(m.space, p)
      let n = bs.length()
      let m1 = if n > 0 && bs[n - 1].text.is_empty() && bs[n - 1].kind == Text {
        select_at(m, slot, AtBlock(n - 1))
      } else {
        insert_block(m, slot, n, blk(Text, ""))
      }
      { ..m1, field: None }
    }
    MTitleDown(slot) => {
      let m1 = select_at(m, slot, AtTitle)
      { ..m1, field: None }
    }
    MFieldInput(slot, i, s) => {
      let p = m.open[slot]
      edit_space(m, true, fn(sp) {
        sp_edit_blocks(sp, p, fn(bs) {
          if i >= 0 && i < bs.length() {
            bs[i] = { ..bs[i], text: s }
          }
        })
      })
    }
    MFieldCommit => { ..m, typing: false }
    MDbViewSet(slot, v) => with_db(m, slot, fn(d) { { ..d, view: v } })
    MDbFilterSet(slot, f) => with_db(m, slot, fn(d) { { ..d, filter: f } })
    MDbSortClick(slot, s) =>
      with_db(m, slot, fn(d) {
        { ..d, sort: if d.sort == s { SManual } else { s } }
      })
    MDbNewTask(slot) => {
      let m1 = with_db(m, slot, fn(d) {
        let st = d.filter.unwrap_or(StTodo)
        let tasks = d.tasks.copy()
        tasks.push({ name: "New task", status: st, estimate: 1.0, tag: 0 })
        { ..d, tasks: tasks }
      })
      { ..m1, status: "Added a task" }
    }
    MDbNameInput(slot, k, name) => {
      if slot < 0 || slot >= 2 {
        return m
      }
      let p = m.open[slot]
      edit_space(m, true, fn(sp) {
        sp_update_db(sp, p, fn(d) {
          if k >= 0 && k < d.tasks.length() {
            let tasks = d.tasks.copy()
            tasks[k] = { ..tasks[k], name: name }
            { ..d, tasks: tasks }
          } else {
            d
          }
        })
      })
    }
    MDbNameCommit => { ..m, typing: false }
    MDdToggle(key) => {
      let nd : String? = if m.open_dd == Some(key) { None } else { Some(key) }
      { ..m, open_dd: nd, swatch_pop: None, keep_pop: true }
    }
    MDbStatusSet(slot, task_idx, st_idx) => {
      let st = status_from_index(st_idx)
      let m1 = with_db(m, slot, fn(d) {
        let tasks = d.tasks.copy()
        if task_idx >= 0 && task_idx < tasks.length() {
          tasks[task_idx] = { ..tasks[task_idx], status: st }
        }
        { ..d, tasks: tasks }
      })
      { ..m1, open_dd: None, keep_pop: true }
    }
    MDbTagSet(slot, task_idx, tag_idx) => {
      let m1 = with_db(m, slot, fn(d) {
        let tasks = d.tasks.copy()
        if task_idx >= 0 && task_idx < tasks.length() {
          let t = tag_idx.clamp(min=0, max=d.tags.length() - 1)
          tasks[task_idx] = { ..tasks[task_idx], tag: t }
        }
        { ..d, tasks: tasks }
      })
      { ..m1, open_dd: None, keep_pop: true }
    }
    MIconSet(slot, icon_idx) => {
      if slot < 0 || slot >= 2 {
        return m
      }
      let p = m.open[slot]
      let ic = icon_idx.clamp(min=0, max=icon_specs().length() - 1)
      let m1 = edit_space(m, false, fn(sp) {
        sp_map_page(sp, p, fn(pg) { { ..pg, icon: ic } })
      })
      { ..m1, open_dd: None, keep_pop: true }
    }
    MSwatchToggle(key) => {
      let ns : String? = if m.swatch_pop == Some(key) {
        None
      } else {
        Some(key)
      }
      { ..m, swatch_pop: ns, open_dd: None, keep_pop: true }
    }
    MCoverSet(slot, col_hex) => {
      if slot < 0 || slot >= 2 {
        return m
      }
      let p = m.open[slot]
      let m1 = edit_space(m, false, fn(sp) {
        sp_map_page(sp, p, fn(pg) { { ..pg, cover: col_hex } })
      })
      { ..m1, swatch_pop: None, keep_pop: true }
    }
    MTagColorSet(slot, tag_idx, col_hex) => {
      let m1 = with_db(m, slot, fn(d) {
        let tags = d.tags.copy()
        if tag_idx >= 0 && tag_idx < tags.length() {
          tags[tag_idx] = { ..tags[tag_idx], color: col_hex }
        }
        { ..d, tags: tags }
      })
      { ..m1, swatch_pop: None, keep_pop: true }
    }
    MEstimateSet(slot, task_idx, val) =>
      with_db(m, slot, fn(d) {
        let tasks = d.tasks.copy()
        if task_idx >= 0 && task_idx < tasks.length() {
          let v = (@math.floor(val * 2.0 + 0.5) / 2.0).clamp(min=0.0, max=99.0)
          tasks[task_idx] = { ..tasks[task_idx], estimate: v }
        }
        { ..d, tasks: tasks }
      })
    MEstimateScrubDown(slot, task_idx, x) => {
      if slot < 0 || slot >= 2 {
        return m
      }
      match sp_db(m.space, m.open[slot]) {
        Some(db) =>
          if task_idx >= 0 && task_idx < db.tasks.length() {
            {
              ..m,
              est_scrub: Some((slot, task_idx, x, db.tasks[task_idx].estimate)),
            }
          } else {
            m
          }
        None => m
      }
    }
    MCardDown(slot, task, x) =>
      { ..m, drag: Some(DragCard(slot, task, x, false, None)) }
    MCardDragOver(slot, col_k, x) =>
      match m.drag {
        Some(DragCard(s, task, x0, live, _)) if s == slot => {
          let nl = live || (x - x0).abs() > 4.0
          let st = status_from_index(col_k)
          {
            ..m,
            drag: Some(
              DragCard(s, task, x0, nl, if nl { Some(st) } else { None }),
            ),
          }
        }
        _ => m
      }
    MRootDown => {
      if m.keep_pop {
        { ..m, keep_pop: false, skip_press: false }
      } else {
        { ..m, open_dd: None, swatch_pop: None, skip_press: false }
      }
    }
    MRootMove(x, y) =>
      match m.drag {
        Some(DragPage(p, y0, live, over)) => {
          let nl = live || (y - y0).abs() > 4.0
          { ..m, drag: Some(DragPage(p, y0, nl, if nl { over } else { None })) }
        }
        Some(DragCard(s, task, x0, live, over)) => {
          let nl = live || (x - x0).abs() > 4.0
          let m1 = { ..m, drag: Some(DragCard(s, task, x0, nl, if nl { over } else { None })) }
          match m.est_scrub {
            Some((sl, k, sx, v0)) => scrub_estimate(m1, sl, k, sx, v0, x)
            None => m1
          }
        }
        _ =>
          match m.est_scrub {
            Some((sl, k, sx, v0)) => scrub_estimate(m, sl, k, sx, v0, x)
            None => m
          }
      }
    MRootUp => {
      let m1 = if m.drag is Some(_) { drop_action(m, m.ctrl_down) } else { m }
      { ..m1, drag: None, drag_split: None, est_scrub: None, typing: false }
    }
    MSplitDown(bid) => { ..m, drag_split: Some(bid) }
    MSplitMove(bid, factor) =>
      if m.drag_split == Some(bid) {
        { ..m, split: set_branch_factor(m.split, bid, factor) }
      } else {
        m
      }
  }
}

fn key_down_routed(m : Model, k : @common.Keyboard) -> Model {
  let key = k.key()
  if key == "Control" || k.code() == "Control" {
    return { ..m, ctrl_down: true }
  }
  match m.focus_input {
    Some(fid) => {
      if m.field is Some((slot, i)) &&
        fid == "fe" + slot.to_string() + "_" + i.to_string() &&
        (key == "Return" || key == "KP_Enter" || key == "Escape") {
        return {
          ..m,
          field: None,
          focus_input: None,
          typing: false,
          status: "Text updated",
        }
      }
      if key == "Return" || key == "KP_Enter" {
        return { ..m, typing: false }
      }
      return m
    }
    None => ()
  }
  if k.ctrl_key() && k.alt_key() {
    if key == "v" || key == "V" || key == "h" || key == "H" {
      let vertical = key == "v" || key == "V"
      let (nt, ok) = split_leaf_in(
        m.split,
        m.active_leaf,
        vertical,
        m.next_uid,
        m.next_bid,
      )
      if ok {
        return {
          ..m,
          split: nt,
          next_uid: m.next_uid + 1,
          next_bid: m.next_bid + 1,
        }
      }
      return m
    }
    if key == "j" || key == "J" {
      let nt = join_leaf_in(m.split, m.active_leaf)
      if nt != m.split {
        let (leaves, _) = layout_split(nt, 0.0, 0.0, m.vp_w, m.vp_h)
        let na = if leaves.length() > 0 { leaves[0].info.uid } else { 11 }
        return { ..m, split: nt, active_leaf: na, maximized: None }
      }
      return m
    }
  }
  if k.ctrl_key() &&
    (key == " " || key == "space" || key == "Space") {
    let target = match find_leaf(m.split, m.active_leaf) {
      Some(l) => l.uid
      None => 11
    }
    let nm : Int? = if m.maximized is Some(_) {
      None
    } else {
      Some(target)
    }
    return { ..m, maximized: nm }
  }
  if key == "Escape" {
    if m.open_dd is Some(_) || m.swatch_pop is Some(_) {
      return { ..m, open_dd: None, swatch_pop: None }
    }
    if m.sel is None && m.maximized is Some(_) {
      return { ..m, maximized: None }
    }
  }
  let (m1, handled) = key_action(m, k)
  if handled {
    return m1
  }
  if !k.ctrl_key() && !k.alt_key() && (key == "n" || key == "N") {
    return { ..m1, props: !m1.props }
  }
  m1
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  (update_pure(m, msg), @cmd.none)
}

fn subscriptions(
  _m : Model,
  emit : @cmd.Emit[Msg],
) -> @sub.Sub {
  @sub.batch([
    @sub.on_key_down(
      @cmd.Emit(fn(k : @common.Keyboard) { emit(MKeyDown(k)) }),
    ),
    @sub.on_key_up(
      @cmd.Emit(fn(k : @common.Keyboard) { emit(MKeyUp(k)) }),
    ),
    @sub.on_resize(
      @cmd.Emit(fn(v : @common.Viewport) { emit(MResize(v.width, v.height)) }),
    ),
  ])
}

fn demo_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: sc(0x161616), fg: sc(0xe2e2e2), font_size: 12.0 }
}

fn bui_notes_app() -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}
