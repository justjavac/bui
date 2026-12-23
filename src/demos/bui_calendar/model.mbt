// Calendar data, state machine and TEA update/subscriptions (port of
// upstream bui_calendar.rs CalApp / Ui / Data). Time base fixed to WALL_MIN.

#derive(Eq)
priv struct Event {
  id : Int
  cal : Int
  title : String
  notes : String
  start : Int // minutes since epoch, UTC
  dur : Int
  all_day : Bool
  repeat : Int // weekly occurrences in all (1: once)
}

#derive(Eq)
priv struct Cal {
  name : String
  color : Int // 0xRRGGBB
  shown : Bool
}

#derive(Eq)
priv struct Data {
  events : Array[Event]
  cals : Array[Cal]
  next_id : Int
}

priv struct Occ {
  idx : Int
  start : Int // local start in view time zone
  dur : Int
  k : Int // which weekly repeat
}

#derive(Eq)
priv enum View {
  Day
  Week
  Month
  Agenda
}

#derive(Eq)
priv enum Drag {
  Create(String, Int, Int, Int) // tag, day, from, to (local min)
  Move(String, Int, Int, Int, Bool) // tag, id, grab, at (local min), moved
  Resize(String, Int, Int, Int, Int, Int) // tag, id, day, occ_start, occ_dur, end
  Chip(Int, Int) // id, target local day
}

#derive(Eq)
priv struct Ui {
  view : View
  day : Int
  today : Int
  sel : Int?
  drag : Drag?
  search : String
  tz : Int
  status : String
  born : Int
}

#derive(Eq)
priv struct SplitDrag {
  sid : Int
  axis : Axis
  parent : Rect4
}

#derive(Eq)
priv struct Model {
  data : Data
  ui : Ui
  undo : Array[Data]
  redo : Array[Data]
  now_min : Int
  win_w : Double
  win_h : Double
  split : Split
  areas : Array[AreaState]
  active_area : Int
  maximized : Int?
  w_scroll : Double
  d_scroll : Double
  title_draft : String
  title_dirty : Bool
  notes_draft : String
  notes_dirty : Bool
  focus_field : String
  num_scrub : NumScrub?
  num_text : NumText?
  hover_w : String
  color_pick_cal : Int?
  dd_open : String
  area_menu : Int?
  split_drag : SplitDrag?
  next_area_id : Int
  workspaces : Array[String]
  ws_index : Int
  cal_panel_open : Bool
  ev_panel_open : Bool
  notes_panel_open : Bool
  down_handled : Bool
}

priv enum Msg {
  Frame
  KeyDown(@common.Keyboard)
  PointerMove(Double, Double)
  PointerUp(Double, Double)
  WinResize(Double, Double)
  TodayClick
  StepClick(Int)
  ViewSelect(View)
  DayHeadClick(String, Int)
  DayHeadDbl(String, Int)
  DayPrev
  DayNext
  MiniPrev
  MiniNext
  MiniPick(Int)
  MdEnter(Int)
  MdClick(Int)
  MdDblClick(Int)
  AgPick(Int, Int)
  ColDown(String, Int, Double)
  BlockDown(String, Int, Int, Int, Double, Double)
  GripDown(String, Int, Int, Int, Int)
  ChipDown(Int, Int)
  TimeWheel(String, Double)
  CalToggle(Int, Bool)
  SwatchToggle(Int)
  CalColorPick(Int, Int)
  TzSelect(String)
  DdToggle(String)
  SearchInput(String)
  SearchCommit(String)
  FieldFocus(String)
  TitleInput(String)
  TitleCommit(String)
  EcChange(String)
  EalldayClick
  ErepeatClick
  NotesInput(String)
  NotesCommit(String)
  DupClick
  DelClick
  NumDown(String, Double)
  AreaMenuToggle(Int)
  AreaMenuAct(String, Int)
  AreaEditorPick(Int, String)
  SplitDividerDown(Int)
  RootMouseDown(Double, Double)
  PanelToggle(String)
  WHover(String)
}

fn find_event(d : Data, id : Int) -> Int {
  for i = 0; i < d.events.length(); i = i + 1 {
    if d.events[i].id == id {
      return i
    }
  }
  -1
}

fn seed_event(id : Int, cal : Int, title : String, day : Int, h : Double, dur : Int, rep : Int, notes : String) -> Event {
  { id, cal, title, notes, start: day * DAY_MIN + (h * 60.0).to_int(), dur, all_day: false, repeat: rep }
}

fn all_day_event(id : Int, cal : Int, title : String, day : Int) -> Event {
  { id, cal, title, notes: "", start: day * DAY_MIN, dur: DAY_MIN, all_day: true, repeat: 1 }
}

fn seed(today : Int) -> Data {
  let cals : Array[Cal] = [
    { name: "Work", color: 0x4772b3, shown: true },
    { name: "Personal", color: 0x5aa85a, shown: true },
    { name: "Renders", color: 0xe0913a, shown: true },
    { name: "Holidays", color: 0x9b6bd1, shown: true },
  ]
  let monday = today - weekday(today)
  let events : Array[Event] = []
  let mut id = 1
  for d = 0; d < 5; d = d + 1 {
    let notes = if d == 0 { "Yesterday, today, blockers." } else { "" }
    events.push(seed_event(id, 0, "Stand-up", monday + d, 9.5, 15, 3, notes))
    id = id + 1
  }
  events.push(seed_event(id, 0, "Layout review: shot 12", monday + 1, 11.0, 60, 1, "Bring the animatic."))
  id = id + 1
  events.push(seed_event(id, 0, "Lighting pass", monday + 1, 11.5, 90, 1, "Overlaps the review: shows side by side."))
  id = id + 1
  events.push(seed_event(id, 1, "Lunch with Ada", monday + 2, 12.5, 60, 1, "The ramen place."))
  id = id + 1
  events.push(seed_event(id, 2, "Farm: final frames", monday + 2, 14.0, 240, 1, "Shots 10 to 14, 4K, 240 frames each."))
  id = id + 1
  events.push(seed_event(id, 0, "Client call", monday + 3, 16.0, 45, 1, "Little Moth Studio, the teaser."))
  id = id + 1
  events.push(seed_event(id, 1, "Climbing", monday + 1, 18.5, 90, 4, "Bring chalk."))
  id = id + 1
  events.push(seed_event(id, 1, "Climbing", monday + 3, 18.5, 90, 4, ""))
  id = id + 1
  events.push(seed_event(id, 0, "Sprint planning", monday + 4, 10.0, 120, 1, ""))
  id = id + 1
  events.push(seed_event(id, 2, "Farm: lookdev batch", monday + 4, 13.0, 60, 1, ""))
  id = id + 1
  events.push(seed_event(id, 1, "Market", monday + 5, 10.0, 90, 1, ""))
  id = id + 1
  events.push(seed_event(id, 0, "Retro", monday + 11, 15.0, 60, 1, ""))
  id = id + 1
  events.push(seed_event(id, 2, "Farm: trailer", monday + 9, 9.0, 300, 1, ""))
  id = id + 1
  events.push(all_day_event(id, 3, "Studio offsite", monday + 4))
  id = id + 1
  events.push(all_day_event(id, 3, "Long weekend", monday + 12))
  id = id + 1
  { events, cals, next_id: id }
}

/// Occurrences shown between local days `from` and `to` (exclusive) in zone `tz`.
fn occurrences(data : Data, from : Int, to : Int, tz : Int, filter : String) -> Array[Occ] {
  let lo = from * DAY_MIN
  let hi = to * DAY_MIN
  let q = lower_ascii(filter.trim().to_owned())
  let out : Array[Occ] = []
  for idx = 0; idx < data.events.length(); idx = idx + 1 {
    let e = data.events[idx]
    if e.cal < 0 || e.cal >= data.cals.length() || !data.cals[e.cal].shown {
      continue
    }
    if q.length() > 0 &&
      !lower_ascii(e.title).contains(q) &&
      !lower_ascii(e.notes).contains(q) {
      continue
    }
    let reps = e.repeat.max(1)
    for k = 0; k < reps; k = k + 1 {
      let start = e.start + tz + k * 7 * DAY_MIN
      if start < hi && start + e.dur.max(1) > lo {
        out.push({ idx, start, dur: e.dur, k })
      }
    }
  }
  out.sort_by(fn(a : Occ, b : Occ) -> Int {
    if a.start != b.start {
      if a.start < b.start { -1 } else { 1 }
    } else if a.dur != b.dur {
      if a.dur > b.dur { -1 } else { 1 }
    } else {
      0
    }
  })
  out
}

/// Side-by-side columns for overlapping events: `(column, cluster columns)`.
fn columns(occ : Array[Occ]) -> Array[(Int, Int)] {
  let out = Array::make(occ.length(), (0, 1))
  let cluster : Array[Int] = []
  let ends : Array[Int] = []
  let mut cluster_end = -2000000000
  let close = fn() {
    let n = ends.length().max(1)
    for i in cluster {
      let (c, _) = out[i]
      out[i] = (c, n)
    }
    cluster.clear()
    ends.clear()
  }
  for i = 0; i < occ.length(); i = i + 1 {
    let o = occ[i]
    if o.start >= cluster_end && cluster.length() > 0 {
      close()
    }
    let end = o.start + o.dur.max(SNAP)
    let mut col = -1
    for j = 0; j < ends.length(); j = j + 1 {
      if ends[j] <= o.start && col < 0 {
        col = j
      }
    }
    if col < 0 {
      col = ends.length()
      ends.push(end)
    } else {
      ends[col] = end
    }
    out[i] = (col, 1)
    cluster.push(i)
    if end > cluster_end {
      cluster_end = end
    }
  }
  close()
  out
}

fn minute_at_local(day : Int, top : Double, y : Double) -> Int {
  let m = ((y - top) / HOUR_H * 60.0).to_int()
  day * DAY_MIN + (div_euclid(m, SNAP) * SNAP).clamp(min=0, max=DAY_MIN - SNAP)
}

fn parse_int_str(s : String) -> Int? {
  let t = s.trim().to_owned()
  if t.is_empty() {
    return None
  }
  let mut v = 0
  for c in t {
    if c >= '0' && c <= '9' {
      v = v * 10 + (c.to_int() - 48)
    } else {
      return None
    }
  }
  Some(v)
}

fn week_days_of(m : Model) -> Array[Int] {
  if m.ui.view == Day {
    [m.ui.day]
  } else {
    let mon = m.ui.day - weekday(m.ui.day)
    [mon, mon + 1, mon + 2, mon + 3, mon + 4, mon + 5, mon + 6]
  }
}

fn title_of(m : Model) -> String {
  let (y, mo, d) = civil(m.ui.day)
  match m.ui.view {
    Day => day_name(weekday(m.ui.day)) + " " + d.to_string() + " " + month_name(mo) + " " + y.to_string()
    Month => month_name(mo) + " " + y.to_string()
    Week | Agenda => {
      let mon = m.ui.day - weekday(m.ui.day)
      let (_, m1, d1) = civil(mon)
      let (y2, m2, d2) = civil(mon + 6)
      if m1 == m2 {
        month_short(m1) + " " + d1.to_string() + "–" + d2.to_string() + ", " + y2.to_string()
      } else {
        month_short(m1) + " " + d1.to_string() + " – " + month_short(m2) + " " + d2.to_string() + ", " + y2.to_string()
      }
    }
  }
}

fn color_of(data : Data, e : Event) -> Int {
  if e.cal >= 0 && e.cal < data.cals.length() {
    data.cals[e.cal].color
  } else {
    0x666666
  }
}

fn init_model() -> Model {
  let today = WALL_MIN / DAY_MIN
  let areas : Array[AreaState] = [
    { id: 1, editor: "Calendar", side_open: true },
    { id: 2, editor: "Day", side_open: true },
  ]
  let sp : Split = Branch(V, 0.74, 1, Leaf(1), Leaf(2))
  {
    data: seed(today),
    ui: {
      view: Week,
      day: today,
      today,
      sel: None,
      drag: None,
      search: "",
      tz: 0,
      status: "Drag on empty time to add an event",
      born: 0,
    },
    undo: [],
    redo: [],
    now_min: WALL_MIN,
    win_w: 1500.0,
    win_h: 920.0,
    split: sp,
    areas,
    active_area: 1,
    maximized: None,
    w_scroll: 0.0,
    d_scroll: 0.0,
    title_draft: "",
    title_dirty: false,
    notes_draft: "",
    notes_dirty: false,
    focus_field: "",
    num_scrub: None,
    num_text: None,
    hover_w: "",
    color_pick_cal: None,
    dd_open: "",
    area_menu: None,
    split_drag: None,
    next_area_id: 3,
    workspaces: [
      split_to_text_with(sp, areas),
      "h0.62(\"Calendar\",\"Agenda\")",
    ],
    ws_index: 0,
    cal_panel_open: true,
    ev_panel_open: true,
    notes_panel_open: true,
    down_handled: false,
  }
}

// ---- State operations (pure, immutable copies) ----

fn commit_data(m : Model, nd : Data, status : String) -> Model {
  let u = m.undo.copy()
  u.push(data_copy(m.data))
  while u.length() > UNDO_LIMIT {
    let _ = u.remove(0)
  }
  { ..m, data: nd, undo: u, redo: [], ui: { ..m.ui, status } }
}

fn fix_sel_in(d : Data, sel : Int?) -> Int? {
  match sel {
    Some(id) => if find_event(d, id) >= 0 { Some(id) } else { None }
    None => None
  }
}

fn undo_op(m : Model) -> Model {
  if m.undo.length() == 0 {
    return m
  }
  let u = m.undo.copy()
  let prev = u[u.length() - 1]
  let _ = u.remove(u.length() - 1)
  let r = m.redo.copy()
  r.push(data_copy(m.data))
  let pd = data_copy(prev)
  let sel = fix_sel_in(pd, m.ui.sel)
  {
    ..m,
    data: pd,
    undo: u,
    redo: r,
    num_text: None,
    title_dirty: false,
    notes_dirty: false,
    ui: { ..m.ui, sel, status: "Undo" },
  }
}

fn redo_op(m : Model) -> Model {
  if m.redo.length() == 0 {
    return m
  }
  let r = m.redo.copy()
  let nxt = r[r.length() - 1]
  let _ = r.remove(r.length() - 1)
  let u = m.undo.copy()
  u.push(data_copy(m.data))
  let nd = data_copy(nxt)
  let sel = fix_sel_in(nd, m.ui.sel)
  {
    ..m,
    data: nd,
    undo: u,
    redo: r,
    num_text: None,
    title_dirty: false,
    notes_dirty: false,
    ui: { ..m.ui, sel, status: "Redo" },
  }
}

fn edit_selected(m : Model, what : String, f : (Event) -> Event) -> Model {
  match m.ui.sel {
    None => m
    Some(id) => {
      let i = find_event(m.data, id)
      if i < 0 {
        m
      } else {
        let evs = m.data.events.copy()
        evs[i] = f(m.data.events[i])
        commit_data(m, { ..m.data, events: evs }, what)
      }
    }
  }
}

fn create_event(m : Model, start : Int, dur : Int, all_day : Bool) -> Model {
  let id = m.data.next_id
  let tz = zone_off(m.ui.tz)
  let cal = match m.ui.sel {
    Some(sid) => {
      let i = find_event(m.data, sid)
      if i >= 0 { m.data.events[i].cal } else { 0 }
    }
    None => 0
  }
  let evs = m.data.events.copy()
  evs.push({
    id,
    cal,
    title: "New event",
    notes: "",
    start: start - tz,
    dur: dur.max(SNAP),
    all_day,
    repeat: 1,
  })
  let nd = { ..m.data, events: evs, next_id: m.data.next_id + 1 }
  let m1 = commit_data(m, nd, "Event added")
  { ..m1, ui: { ..m1.ui, sel: Some(id), born: id, day: div_euclid(start, DAY_MIN) } }
}

fn delete_sel(m : Model) -> Model {
  match m.ui.sel {
    None => m
    Some(id) => {
      let i = find_event(m.data, id)
      if i < 0 {
        m
      } else {
        let title = m.data.events[i].title
        let evs = m.data.events.copy()
        let _ = evs.remove(i)
        let m1 = commit_data(m, { ..m.data, events: evs }, "Deleted “" + title + "”")
        { ..m1, ui: { ..m1.ui, sel: None } }
      }
    }
  }
}

fn duplicate_sel(m : Model) -> Model {
  match m.ui.sel {
    None => m
    Some(sid) => {
      let i = find_event(m.data, sid)
      if i < 0 {
        m
      } else {
        let id = m.data.next_id
        let src = m.data.events[i]
        let evs = m.data.events.copy()
        evs.push({ ..src, id, start: src.start + 60 })
        let nd = { ..m.data, events: evs, next_id: m.data.next_id + 1 }
        let m1 = commit_data(m, nd, "Duplicated")
        { ..m1, ui: { ..m1.ui, sel: Some(id), born: id } }
      }
    }
  }
}

fn period_of(v : View) -> Int {
  match v {
    Day => 1
    Week | Agenda => 7
    Month => 0
  }
}

fn step_day(m : Model, dir : Int) -> Model {
  let day = if m.ui.view == Month {
    add_months(m.ui.day, dir)
  } else {
    m.ui.day + dir * period_of(m.ui.view)
  }
  { ..m, ui: { ..m.ui, day } }
}

fn toggle_cal(m : Model, i : Int, on : Bool) -> Model {
  if i < 0 || i >= m.data.cals.length() {
    return m
  }
  let cals = m.data.cals.copy()
  cals[i] = { ..cals[i], shown: on }
  let name = m.data.cals[i].name
  let m1 = commit_data(m, { ..m.data, cals }, if on { "Shown" } else { "Hidden" })
  { ..m1, ui: { ..m1.ui, status: name + " " + (if on { "shown" } else { "hidden" }) } }
}

fn release_drag(m : Model, rx : Double, ry : Double) -> Model {
  let d = match m.ui.drag {
    Some(d) => d
    None => return m
  }
  let m0 = { ..m, ui: { ..m.ui, drag: None } }
  let tz = zone_off(m0.ui.tz)
  match d {
    Create(_, _, from, to) => {
      let a = from.min(to)
      let b = from.max(to)
      create_event(m0, a, (b - a).max(30), false)
    }
    Move(_, id, _, at, moved) => {
      if !moved {
        m0
      } else {
        let i = find_event(m0.data, id)
        if i < 0 {
          m0
        } else {
          let start = at - tz
          if m0.data.events[i].start == start {
            m0
          } else {
            let evs = m0.data.events.copy()
            evs[i] = { ..evs[i], start }
            commit_data(m0, { ..m0.data, events: evs }, "Moved to " + date_label(div_euclid(at, DAY_MIN)) + " " + clock(at))
          }
        }
      }
    }
    Resize(_, id, _, _, _, end) => {
      let i = find_event(m0.data, id)
      if i < 0 {
        m0
      } else {
        let e = m0.data.events[i]
        let local_start = e.start + tz
        let dur = (end - local_start).max(SNAP)
        if dur == e.dur {
          m0
        } else {
          let evs = m0.data.events.copy()
          evs[i] = { ..e, dur }
          commit_data(m0, { ..m0.data, events: evs }, "Now " + dur.to_string() + " min")
        }
      }
    }
    Chip(id, day0) => {
      let i = find_event(m0.data, id)
      if i < 0 {
        m0
      } else {
        let e = m0.data.events[i]
        let day = month_target_day_at(m0, rx, ry, day0)
        let loc = e.start + tz
        let start = day * DAY_MIN + rem_euclid(loc, DAY_MIN) - tz
        if start == e.start {
          m0
        } else {
          let evs = m0.data.events.copy()
          evs[i] = { ..e, start: start }
          commit_data(m0, { ..m0.data, events: evs }, "Moved to " + date_label(day))
        }
      }
    }
  }
}

// ---- Pure layout helpers shared by update and view ----

fn current_area_rect(m : Model, area_id : Int) -> Rect4? {
  match m.maximized {
    Some(mid) => {
      if mid == area_id {
        if area_rect_of(m.split, area_id, (0.0, 0.0, m.win_w, m.win_h)) is Some(_) {
          Some((0.0, 0.0, m.win_w, m.win_h))
        } else {
          None
        }
      } else {
        None
      }
    }
    None => area_rect_of(m.split, area_id, (0.0, 0.0, m.win_w, m.win_h))
  }
}

fn tag_for_area(m : Model, area_id : Int, ed : String) -> String {
  if ed == "Calendar" && first_area_with_editor(m.areas, "Calendar") == area_id {
    "w"
  } else if ed == "Day" && first_area_with_editor(m.areas, "Day") == area_id {
    "d"
  } else {
    "x" + area_id.to_string()
  }
}

fn grid_area_id(m : Model, tag : String) -> Int {
  if tag == "w" {
    first_area_with_editor(m.areas, "Calendar")
  } else if tag == "d" {
    first_area_with_editor(m.areas, "Day")
  } else if tag.has_prefix("x") {
    let suf = tag[1:].to_owned()
    match parse_int_str(suf) {
      Some(id) => id
      None => m.active_area
    }
  } else {
    m.active_area
  }
}

fn grid_days_for(m : Model, area_id : Int) -> Array[Int] {
  let ed = find_area_state(m.areas, area_id).editor
  if ed == "Day" {
    [m.ui.day]
  } else {
    week_days_of(m)
  }
}

priv struct GridMetrics {
  area_id : Int
  main_x : Double
  main_w : Double
  main_h : Double
  body_y : Double
  body_h : Double
  col_w : Double
  grid_top : Double
}

fn scroll_of_tag(m : Model, tag : String) -> Double {
  if tag == "d" {
    m.d_scroll
  } else {
    m.w_scroll
  }
}

fn grid_metrics(m : Model, tag : String) -> GridMetrics {
  let area_id = grid_area_id(m, tag)
  let ar = current_area_rect(m, area_id).unwrap_or((0.0, 0.0, 400.0, 600.0))
  let st = find_area_state(m.areas, area_id)
  let regs = area_regions(st.editor, st.side_open, ar.2, ar.3)
  let ml = regs.main
  let main_x = ar.0 + ml.0
  let main_y = ar.1 + ml.1
  let main_w = ml.2
  let main_h = ml.3
  let body_y = main_y + DAYHEAD_H + ALDAY_H
  let body_h = (main_h - DAYHEAD_H - ALDAY_H).max(0.0)
  let nd = grid_days_for(m, area_id).length().max(1)
  let col_w = (main_w - GUTTER) / nd.to_double()
  let grid_top = body_y - scroll_of_tag(m, tag)
  { area_id, main_x, main_w, main_h, body_y, body_h, col_w, grid_top }
}

fn month_main_rect(m : Model, area_id : Int) -> Rect4 {
  match current_area_rect(m, area_id) {
    Some(ar) => {
      let st = find_area_state(m.areas, area_id)
      let regs = area_regions(st.editor, st.side_open, ar.2, ar.3)
      (ar.0 + regs.main.0, ar.1 + regs.main.1, regs.main.2, regs.main.3)
    }
    None => (0.0, 0.0, 400.0, 600.0)
  }
}

fn month_cell_at_in(m : Model, area_id : Int, x : Double, y : Double) -> Int? {
  let (mx, my, mw, mh) = month_main_rect(m, area_id)
  let cw = mw / 7.0
  let ch = (mh - 28.0) / 6.0
  if cw <= 0.0 || ch <= 0.0 || x < mx || x >= mx + mw || y < my + 28.0 || y >= my + mh {
    return None
  }
  let c = ((x - mx) / cw).to_int().clamp(min=0, max=6)
  let r = ((y - my - 28.0) / ch).to_int().clamp(min=0, max=5)
  let first = month_start(m.ui.day)
  let grid0 = first - weekday(first)
  Some(grid0 + r * 7 + c)
}

fn month_target_day_at(m : Model, x : Double, y : Double, fallback : Int) -> Int {
  let aid = first_area_with_editor(m.areas, "Calendar")
  match month_cell_at_in(m, aid, x, y) {
    Some(z) => z
    None => fallback
  }
}

fn area_at_point(m : Model, x : Double, y : Double) -> Int {
  let rects = visible_area_rects(m.split, m.win_w, m.win_h, m.maximized)
  for (aid, r) in rects {
    if x >= r.0 && x < r.0 + r.2 && y >= r.1 && y < r.1 + r.3 {
      return aid
    }
  }
  m.active_area
}

// ---- Number editing transitions ----

fn finish_num_text_commit(m : Model, nt : NumText) -> Model {
  match eval_expr(nt.draft) {
    Some(v) => {
      let tz = zone_off(m.ui.tz)
      let (nd, st) = apply_num_to_data(m.data, m.ui.sel, nt.key, v, tz)
      if nd == m.data {
        { ..m, num_text: None, ui: { ..m.ui, status: st } }
      } else {
        let m1 = commit_snapshot({ ..m, data: nd }, nt.before, st)
        { ..m1, num_text: None }
      }
    }
    None => {
      ..m,
      num_text: None,
      ui: { ..m.ui, status: "Invalid number: " + nt.draft },
    }
  }
}

fn flush_open_num_text(m : Model) -> Model {
  match m.num_text {
    Some(nt) => finish_num_text_commit(m, nt)
    None => m
  }
}

// ---- Split tree / area actions ----

fn do_area_action(m : Model, action : String, area_id : Int) -> Model {
  match action {
    "split-v" | "split-h" => {
      let ax = if action == "split-v" { V } else { H }
      let new_id = m.next_area_id
      let new_sid = max_sid(m.split) + 1
      let ns = split_leaf_at(m.split, area_id, ax, new_id, new_sid)
      let src = find_area_state(m.areas, area_id)
      let areas = m.areas.copy()
      areas.push({ id: new_id, editor: src.editor, side_open: true })
      {
        ..m,
        split: ns,
        areas,
        next_area_id: new_id + 1,
        area_menu: None,
        color_pick_cal: None,
        dd_open: "",
      }
    }
    "join" => {
      let (ns, ok) = join_sibling(m.split, area_id)
      if !ok {
        { ..m, area_menu: None }
      } else {
        let live = leaf_ids(ns)
        let areas : Array[AreaState] = []
        for a in m.areas {
          let mut keep = false
          for id in live {
            if a.id == id {
              keep = true
            }
          }
          if keep {
            areas.push(a)
          }
        }
        let mx = match m.maximized {
          Some(mid) => {
            let mut okm = false
            for id in live {
              if id == mid { okm = true }
            }
            if okm { Some(mid) } else { None }
          }
          None => None
        }
        {
          ..m,
          split: ns,
          areas,
          maximized: mx,
          active_area: area_id,
          area_menu: None,
        }
      }
    }
    "swap" => {
      { ..m, split: swap_area_split(m.split, area_id), area_menu: None }
    }
    "max" => {
      let mx = match m.maximized {
        Some(cur) => if cur == area_id { None } else { Some(area_id) }
        None => Some(area_id)
      }
      { ..m, maximized: mx, area_menu: None }
    }
    "side" => {
      let areas = m.areas.copy()
      for i = 0; i < areas.length(); i = i + 1 {
        if areas[i].id == area_id {
          areas[i] = { ..areas[i], side_open: !areas[i].side_open }
        }
      }
      { ..m, areas, area_menu: None }
    }
    "undo" => {
      let r = undo_op(m)
      { ..r, area_menu: None }
    }
    "redo" => {
      let r = redo_op(m)
      { ..r, area_menu: None }
    }
    _ => m
  }
}

fn set_area_editor(m : Model, area_id : Int, ed : String) -> Model {
  let areas = m.areas.copy()
  for i = 0; i < areas.length(); i = i + 1 {
    if areas[i].id == area_id {
      areas[i] = { ..areas[i], editor: ed }
    }
  }
  { ..m, areas, area_menu: None }
}

fn workspace_step(m : Model, dir : Int) -> Model {
  if m.workspaces.length() == 0 {
    return m
  }
  let ws = m.workspaces.copy()
  ws[m.ws_index] = split_to_text_with(m.split, m.areas)
  let ni = rem_euclid(m.ws_index + dir, ws.length())
  match parse_split_text(ws[ni], m.next_area_id) {
    Some((s, pairs)) => {
      let areas : Array[AreaState] = []
      for (id, ed) in pairs {
        areas.push({ id, editor: ed, side_open: true })
      }
      let ids = leaf_ids(s)
      let active = if ids.length() > 0 { ids[0] } else { m.active_area }
      {
        ..m,
        split: s,
        areas,
        next_area_id: m.next_area_id.max(max_leaf_id(s) + 1),
        active_area: active,
        maximized: None,
        workspaces: ws,
        ws_index: ni,
        area_menu: None,
        ui: { ..m.ui, status: "Workspace " + (ni + 1).to_string() },
      }
    }
    None => ({ ..m, workspaces: ws })
  }
}

// ---- Keyboard handling ----

fn handle_calendar_key(m : Model, k : @common.Keyboard) -> Model {
  let key = k.key()
  let ctrl = k.ctrl_key()
  match (key, ctrl) {
    ("z" | "Z", true) => undo_op(m)
    ("y" | "Y", true) => redo_op(m)
    ("d" | "D", true) => duplicate_sel(m)
    ("t" | "T", false) => { ..m, ui: { ..m.ui, day: m.ui.today, status: "Today" } }
    ("Left", _) => step_day(m, -1)
    ("Right", _) => step_day(m, 1)
    ("Delete" | "BackSpace", _) => delete_sel(m)
    ("Escape", _) => {
      ..m,
      ui: { ..m.ui, sel: None, drag: None },
      num_text: None,
      color_pick_cal: None,
      dd_open: "",
      area_menu: None,
    }
    (k2, false) => {
      let low = lower_ascii(k2)
      if low == "d" {
        { ..m, ui: { ..m.ui, view: Day } }
      } else if low == "w" {
        { ..m, ui: { ..m.ui, view: Week } }
      } else if low == "m" {
        { ..m, ui: { ..m.ui, view: Month } }
      } else if low == "a" {
        { ..m, ui: { ..m.ui, view: Agenda } }
      } else if low == "n" {
        do_area_action(m, "side", m.active_area)
      } else {
        m
      }
    }
    _ => m
  }
}

fn global_key(m : Model, k : @common.Keyboard) -> Model {
  match m.num_text {
    Some(nt) => {
      let key_name = k.key()
      let in_draft = if nt.fresh {
        match key_name {
          "Return" | "KP_Enter" | "Escape" => nt.draft
          _ => ""
        }
      } else {
        nt.draft
      }
      let (nd, ed) = @demos.edit_text(in_draft, k, 40)
      match ed {
        @demos.Edit::Submit => finish_num_text_commit(m, { ..nt, draft: nd, fresh: false })
        @demos.Edit::Leave => { ..m, num_text: None }
        @demos.Edit::Typed => { ..m, num_text: Some({ ..nt, draft: nd, fresh: false }) }
        @demos.Edit::Ignored => m
      }
    }
    None => {
      if m.focus_field.length() > 0 {
        return m
      }
      let ctrl = k.ctrl_key()
      let alt = k.alt_key()
      let shift = k.shift_key()
      let key = k.key()
      if ctrl && !alt && (key == "space" || key == " ") {
        return do_area_action(m, "max", m.active_area)
      }
      if ctrl && !alt && shift && (key == "v" || key == "V") {
        return do_area_action(m, "split-v", m.active_area)
      }
      if ctrl && !alt && shift && (key == "h" || key == "H") {
        return do_area_action(m, "split-h", m.active_area)
      }
      if ctrl && !alt && shift && (key == "s" || key == "S") {
        return do_area_action(m, "swap", m.active_area)
      }
      if ctrl && !alt && (key == "j" || key == "J") {
        return do_area_action(m, "join", m.active_area)
      }
      if ctrl && !alt && key == "PageUp" {
        return workspace_step(m, -1)
      }
      if ctrl && !alt && key == "PageDown" {
        return workspace_step(m, 1)
      }
      handle_calendar_key(m, k)
    }
  }
}

// ---- Pointer drag update ----

fn pointer_move_update(m : Model, x : Double, y : Double) -> Model {
  if m.split_drag is Some(sd) {
    let f = match sd.axis {
      V => (x - sd.parent.0) / sd.parent.2
      H => (y - sd.parent.1) / sd.parent.3
    }
    return { ..m, split: set_split_factor(m.split, sd.sid, f.clamp(min=0.15, max=0.85)) }
  }
  match m.num_scrub {
    Some(ns) => {
      let moved = ns.moved || (x - ns.start_x).abs() > 2.0
      if !moved {
        return m
      }
      let v = num_scrub_val(ns.key, ns.orig, x - ns.start_x)
      let (nd, st) = apply_num_to_data(m.data, m.ui.sel, ns.key, v, zone_off(m.ui.tz))
      return { ..m, data: nd, num_scrub: Some({ ..ns, moved: true }), ui: { ..m.ui, status: st } }
    }
    None => ()
  }
  match m.ui.drag {
    None => m
    Some(d) =>
      match d {
        Create(tag, day, from, _) => {
          let gm = grid_metrics(m, tag)
          let mm = minute_at_local(day, gm.grid_top, y) + SNAP
          let to = mm.max(from + SNAP)
          { ..m, ui: { ..m.ui, drag: Some(Create(tag, day, from, to)) } }
        }
        Move(tag, id, grab, at, _moved) => {
          let gm = grid_metrics(m, tag)
          let days = grid_days_for(m, gm.area_id)
          let n = days.length().max(1)
          let col_w = (gm.main_w - GUTTER) / n.to_double()
          let ci = ((x - gm.main_x - GUTTER) / col_w).to_int().clamp(min=0, max=n - 1)
          let day = days[ci]
          let raw = minute_at_local(day, gm.grid_top, y) - grab
          let t = day * DAY_MIN + (raw - day * DAY_MIN).clamp(min=0, max=DAY_MIN - SNAP)
          if t != at {
            { ..m, ui: { ..m.ui, drag: Some(Move(tag, id, grab, t, true)) } }
          } else {
            m
          }
        }
        Resize(tag, id, day, occ_start, dur, _) => {
          let gm = grid_metrics(m, tag)
          let mm = minute_at_local(day, gm.grid_top, y) + SNAP
          let end = mm.max(occ_start + SNAP)
          { ..m, ui: { ..m.ui, drag: Some(Resize(tag, id, day, occ_start, dur, end)) } }
        }
        Chip(id, _) => {
          if m.ui.view == Month {
            let aid = first_area_with_editor(m.areas, "Calendar")
            match month_cell_at_in(m, aid, x, y) {
              Some(z) => { ..m, ui: { ..m.ui, drag: Some(Chip(id, z)) } }
              None => m
            }
          } else {
            m
          }
        }
      }
  }
}

fn pointer_up_update(m : Model, x : Double, y : Double) -> Model {
  let mut m1 = m
  match m.num_scrub {
    Some(ns) => {
      if ns.moved {
        if m.data != ns.before {
          m1 = commit_snapshot(m1, ns.before, m1.ui.status)
        }
        m1 = { ..m1, num_scrub: None }
      } else {
        m1 = {
          ..m1,
          num_scrub: None,
          num_text: Some({ key: ns.key, draft: num_str(m1, ns.key), before: ns.before, fresh: true }),
        }
      }
    }
    None => ()
  }
  m1 = release_drag(m1, x, y)
  { ..m1, split_drag: None }
}

// ---- TEA update and subscriptions ----

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let next = match msg {
    Frame => {
      let nm = WALL_MIN + (@demos.now() / 60.0).to_int()
      if nm == m.now_min { m } else { { ..m, now_min: nm } }
    }
    KeyDown(k) => global_key(m, k)
    PointerMove(x, y) => pointer_move_update(m, x, y)
    PointerUp(x, y) => pointer_up_update(m, x, y)
    WinResize(w, h) => { ..m, win_w: w, win_h: h }
    TodayClick => { ..m, ui: { ..m.ui, day: m.ui.today } }
    StepClick(dir) => step_day(m, dir)
    ViewSelect(v) => { ..m, ui: { ..m.ui, view: v } }
    DayHeadClick(_tag, d) => { ..m, ui: { ..m.ui, day: d } }
    DayHeadDbl(tag, d) =>
      if tag == "w" {
        { ..m, ui: { ..m.ui, day: d, view: Day } }
      } else {
        { ..m, ui: { ..m.ui, day: d } }
      }
    DayPrev => { ..m, ui: { ..m.ui, day: m.ui.day - 1 } }
    DayNext => { ..m, ui: { ..m.ui, day: m.ui.day + 1 } }
    MiniPrev => { ..m, ui: { ..m.ui, day: add_months(m.ui.day, -1) } }
    MiniNext => { ..m, ui: { ..m.ui, day: add_months(m.ui.day, 1) } }
    MiniPick(z) => { ..m, ui: { ..m.ui, day: z } }
    MdEnter(z) => {
      match m.ui.drag {
        Some(Chip(id, _)) => { ..m, ui: { ..m.ui, drag: Some(Chip(id, z)) } }
        _ => m
      }
    }
    MdClick(z) => { ..m, ui: { ..m.ui, day: z } }
    MdDblClick(z) => {
      let base = { ..m, ui: { ..m.ui, day: z } }
      create_event(base, z * DAY_MIN + 9 * 60, 60, false)
    }
    AgPick(id, day) => { ..m, ui: { ..m.ui, sel: Some(id), day } }
    ColDown(tag, d, y) => {
      if m.down_handled {
        return (m, @cmd.none)
      }
      let m0 = flush_open_num_text(m)
      let gm = grid_metrics(m0, tag)
      let min0 = minute_at_local(d, gm.grid_top, y)
      {
        ..m0,
        active_area: gm.area_id,
        down_handled: true,
        focus_field: "",
        ui: {
          ..m0.ui,
          day: d,
          sel: None,
          drag: Some(Create(tag, d, min0, min0 + 60)),
        },
      }
    }
    _ => update_rest(m, msg)
  }
  (next, @cmd.none)
}

fn update_rest(m : Model, msg : Msg) -> Model {
  match msg {
    BlockDown(tag, day, id, occ_start, _x, y) => {
      if m.down_handled {
        return m
      }
      let m0 = flush_open_num_text(m)
      let gm = grid_metrics(m0, tag)
      let at = minute_at_local(day, gm.grid_top, y)
      let grab = at - occ_start
      {
        ..m0,
        active_area: gm.area_id,
        down_handled: true,
        focus_field: "",
        ui: {
          ..m0.ui,
          sel: Some(id),
          day: day,
          drag: Some(Move(tag, id, grab, occ_start, false)),
        },
      }
    }
    GripDown(tag, id, day, occ_start, occ_dur) => {
      if m.down_handled {
        return m
      }
      let m0 = flush_open_num_text(m)
      {
        ..m0,
        active_area: grid_area_id(m0, tag),
        down_handled: true,
        focus_field: "",
        ui: {
          ..m0.ui,
          sel: Some(id),
          day: day,
          drag: Some(Resize(tag, id, day, occ_start, occ_dur, occ_start + occ_dur)),
        },
      }
    }
    ChipDown(id, day) => {
      if m.down_handled {
        return m
      }
      let m0 = flush_open_num_text(m)
      { ..m0, down_handled: true, focus_field: "", ui: { ..m0.ui, sel: Some(id), day, drag: Some(Chip(id, day)) } }
    }
    TimeWheel(tag, dy) => {
      let gm = grid_metrics(m, tag)
      let max_s = (TGRID_H - gm.body_h).max(0.0)
      let cur = scroll_of_tag(m, tag)
      let ns = (cur + dy).clamp(min=0.0, max=max_s)
      if tag == "d" {
        { ..m, d_scroll: ns }
      } else {
        { ..m, w_scroll: ns }
      }
    }
    CalToggle(i, on) => toggle_cal(m, i, on)
    SwatchToggle(i) => {
      let cur = m.color_pick_cal
      {
        ..m,
        color_pick_cal: if cur == Some(i) { None } else { Some(i) },
        area_menu: None,
      }
    }
    CalColorPick(i, col) => {
      if i < 0 || i >= m.data.cals.length() {
        return { ..m, color_pick_cal: None }
      }
      let cals = m.data.cals.copy()
      cals[i] = { ..cals[i], color: col }
      {
        ..commit_data(m, { ..m.data, cals }, "Recolored"),
        color_pick_cal: None,
      }
    }
    TzSelect(s) => {
      let idx = parse_int_str(s).unwrap_or(0).clamp(min=0, max=ZONE_COUNT - 1)
      { ..m, ui: { ..m.ui, tz: idx, status: "Times in " + zone_name(idx) }, focus_field: "", dd_open: "" }
    }
    SearchInput(s) => {
      let st = if s.is_empty() { "Showing everything" } else { "Search: " + s }
      { ..m, ui: { ..m.ui, search: s, status: st } }
    }
    SearchCommit(s) => {
      let st = if s.is_empty() { "Showing everything" } else { "Search: " + s }
      { ..m, ui: { ..m.ui, search: s, status: st }, focus_field: "" }
    }
    FieldFocus(f) => { ..m, focus_field: f }
    TitleInput(s) => { ..m, title_draft: s, title_dirty: true }
    TitleCommit(s) => {
      let t = s.trim().to_owned()
      let m1 = { ..m, title_draft: s, title_dirty: false, focus_field: "" }
      if t.is_empty() {
        m1
      } else {
        match selected_event(m1) {
          Some(e) =>
            if e.title == t {
              m1
            } else {
              edit_selected(m1, "Renamed", fn(ev) { { ..ev, title: t } })
            }
          None => m1
        }
      }
    }
    EcChange(s) => {
      let maxc = (m.data.cals.length() - 1).max(0)
      let c = parse_int_str(s).unwrap_or(0).clamp(min=0, max=maxc)
      let r = edit_selected(m, "Calendar changed", fn(e) { { ..e, cal: c } })
      { ..r, dd_open: "" }
    }
    DdToggle(key) => {
      ..m,
      dd_open: if m.dd_open == key { "" } else { key },
      area_menu: None,
      color_pick_cal: None,
    }
    EalldayClick => {
      match selected_event(m) {
        Some(e) => {
          let on = !e.all_day
          let tz = zone_off(m.ui.tz)
          edit_selected(m, if on { "All day" } else { "Timed" }, fn(ev) {
            if on {
              { ..ev, all_day: true, start: div_euclid(ev.start + tz, DAY_MIN) * DAY_MIN - tz, dur: DAY_MIN }
            } else {
              { ..ev, all_day: false, start: ev.start + 9 * 60, dur: 60 }
            }
          })
        }
        None => m
      }
    }
    ErepeatClick => {
      match selected_event(m) {
        Some(e) => {
          let on = e.repeat <= 1
          let n = if on { 6 } else { 1 }
          edit_selected(m, if on { "Repeats weekly" } else { "Once" }, fn(ev) { { ..ev, repeat: n } })
        }
        None => m
      }
    }
    NotesInput(s) => { ..m, notes_draft: s, notes_dirty: true }
    NotesCommit(s) => {
      let m1 = { ..m, notes_draft: s, notes_dirty: false, focus_field: "" }
      match selected_event(m1) {
        Some(e) =>
          if e.notes == s {
            m1
          } else {
            edit_selected(m1, "Notes saved", fn(ev) { { ..ev, notes: s } })
          }
        None => m1
      }
    }
    DupClick => duplicate_sel(m)
    DelClick => delete_sel(m)
    NumDown(key, x) => {
      if m.down_handled {
        return m
      }
      let m0 = flush_open_num_text(m)
      if num_disabled(m0, key) || m0.ui.sel is None {
        return { ..m0, down_handled: true }
      }
      let ns : NumScrub = {
        key,
        start_x: x,
        orig: num_val(m0, key),
        moved: false,
        before: data_copy(m0.data),
      }
      { ..m0, num_scrub: Some(ns), down_handled: true, focus_field: "", area_menu: None, color_pick_cal: None }
    }
    AreaMenuToggle(area_id) => {
      let open = if m.area_menu == Some(area_id) { None } else { Some(area_id) }
      { ..m, area_menu: open, color_pick_cal: None, active_area: area_id }
    }
    AreaMenuAct(action, area_id) => do_area_action(m, action, area_id)
    AreaEditorPick(area_id, ed) => set_area_editor(m, area_id, ed)
    SplitDividerDown(sid) => {
      let dvs = dividers_of(m.split, m.win_w, m.win_h, m.maximized)
      for d in dvs {
        if d.sid == sid {
          return { ..m, split_drag: Some({ sid, axis: d.axis, parent: d.parent }) }
        }
      }
      m
    }
    RootMouseDown(x, y) => {
      let aid = area_at_point(m, x, y)
      { ..m, area_menu: None, color_pick_cal: None, dd_open: "", active_area: aid, down_handled: false }
    }
    PanelToggle(which) =>
      match which {
        "calendars" => { ..m, cal_panel_open: !m.cal_panel_open }
        "event" => { ..m, ev_panel_open: !m.ev_panel_open }
        "notes" => { ..m, notes_panel_open: !m.notes_panel_open }
        _ => m
      }
    WHover(id) => if m.hover_w == id { m } else { { ..m, hover_w: id } }
    _ => m
  }
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(KeyDown(k)) })),
    @sub.on_mouse_move(
      @cmd.Emit(fn(mo : @common.Mouse) {
        let p = mo.client_pos()
        emit(PointerMove(p.x, p.y))
      }),
    ),
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_resize(
      @cmd.Emit(fn(v : @common.Viewport) { emit(WinResize(v.width, v.height)) }),
    ),
  ])
}
