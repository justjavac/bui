/// Dayline model, pure state transitions and key routing (port of tasks.rs).

const DESIGN_W : Double = 1120.0
const DESIGN_H : Double = 680.0
const LEAVE : Double = 1.0
const TOAST : Double = 4.0
const SIDEBAR : Double = 212.0
const PANE : Double = 340.0
const GAP : Double = 12.0
const RING_DUR : Double = 0.7
const MAX_DRAFT : Int = 200

#derive(Eq)
priv enum Tag {
  Health
  Work
  Ideas
  Home
}

#derive(Eq)
priv enum Ring {
  RingPlain
  RingOrange
  RingRed
}

#derive(Eq)
priv enum Field {
  FieldNone
  FieldSearch
  FieldNote
}

#derive(Eq)
priv struct Task {
  id : Int
  title : String
  group : Int
  when : (String, String)?
  tag : Tag?
  link : String?
  ring : Ring
  daily : Bool
  done : Double?
  gone : Bool
  born : Int
  subs : Array[(String, Bool)]
}

#derive(Eq)
priv struct Model {
  tasks : Array[Task]
  next_id : Int
  nav : Int
  navs : Int
  shut : Array[Bool]
  board : Bool
  sidebar : Bool
  sel : Int?
  open : Bool
  field : Field
  query : String
  note : String
  streak : Int
  reps : Int
  ring_from : Double
  ring_to : Double
  ring_start : Double
  toast : (Int, Double)?
  toasts : Int
  frames : Int
  now_s : Double
  hover : String
  vp_w : Double
  vp_h : Double
}

priv enum Msg {
  Frame
  KeyPress(@common.Keyboard)
  ViewportResize(Double, Double)
  HoverSet(String)
  HoverClear(String)
  ToggleSidebar
  ComposeTask
  SelectNav(Int)
  FocusSearch
  FocusNote
  ToggleGroup(Int)
  SetBoard(Bool)
  ToggleCheck(Int, Bool)
  SelectRow(Int)
  ToggleSubtask(Int, Int)
  ClosePane
  UndoToast
  RootClick
}

fn make_task(
  id : Int,
  title : String,
  group : Int,
  when : (String, String)?,
  tag : Tag?,
  ring : Ring
) -> Task {
  {
    id,
    title,
    group,
    when,
    tag,
    link: None,
    ring,
    daily: false,
    done: None,
    gone: false,
    born: 0,
    subs: [],
  }
}

fn initial_tasks() -> Array[Task] {
  let mut daily = make_task(
    3,
    "Pushups ×100",
    1,
    Some(("Thu, Oct 29", "7:30")),
    Some(Tag::Health),
    Ring::RingPlain,
  )
  daily = { ..daily, daily: true }
  let mut welcome = make_task(
    2,
    "Check this off to see it complete",
    0,
    None,
    Some(Tag::Ideas),
    Ring::RingPlain,
  )
  welcome = { ..welcome, link: Some("Welcome to Dayline") }
  let mut anna = make_task(
    4,
    "Reply to Anna about the kickoff",
    1,
    Some(("Thu, Oct 29", "16:00")),
    Some(Tag::Work),
    Ring::RingOrange,
  )
  anna = { ..anna, subs: [("Confirm the room", true), ("Share the agenda", false)] }
  [
    make_task(1, "Read last year's brief", 0, None, None, Ring::RingPlain),
    welcome,
    daily,
    anna,
    make_task(
      5,
      "Review Mark's pull request",
      1,
      Some(("Thu, Oct 29", "17:00")),
      Some(Tag::Work),
      Ring::RingRed,
    ),
    make_task(
      6,
      "Book flights to Lisbon",
      2,
      Some(("Fri, Oct 30", "9:00")),
      Some(Tag::Home),
      Ring::RingPlain,
    ),
    make_task(
      7,
      "Draft the launch announcement",
      2,
      Some(("Fri, Oct 30", "")),
      Some(Tag::Ideas),
      Ring::RingPlain,
    ),
    make_task(8, "Water the plants", 2, None, None, Ring::RingPlain),
  ]
}

fn init_model() -> Model {
  {
    tasks: initial_tasks(),
    next_id: 9,
    nav: 4,
    navs: 0,
    shut: [false, false, false],
    board: false,
    sidebar: true,
    sel: Some(3),
    open: true,
    field: Field::FieldNone,
    query: "",
    note: "",
    streak: 5,
    reps: 12,
    ring_from: 0.12,
    ring_to: 0.12,
    ring_start: -10.0,
    toast: None,
    toasts: 0,
    frames: 0,
    now_s: 0.0,
    hover: "",
    vp_w: DESIGN_W,
    vp_h: DESIGN_H,
  }
}

fn nav_name(nav : Int) -> String {
  match nav {
    0 => "Today"
    1 => "Upcoming"
    2 => "Calendar"
    3 => "Notes"
    4 => "Tasks"
    _ => "Events"
  }
}

fn nav_groups(nav : Int) -> Array[Int] {
  match nav {
    0 => [0, 1]
    1 => [2]
    4 => [0, 1, 2]
    _ => []
  }
}

fn group_name(g : Int) -> String {
  match g {
    0 => "Inbox"
    1 => "Overdue"
    _ => "Tomorrow"
  }
}

fn tag_name(tag : Tag) -> String {
  match tag {
    Tag::Health => "Health"
    Tag::Work => "Work"
    Tag::Ideas => "Ideas"
    Tag::Home => "Home"
  }
}

fn favorites() -> Array[(String, String)] {
  [("Welcome to Dayline", "#f5b200")]
}

fn recent_items() -> Array[(String, String)] {
  [
    ("Everything Dayline can do", "#e5484d"),
    ("Weekend in Lisbon", "#3e9bff"),
    ("Product launch plan", "#30a46c"),
    ("App ideas", "#f5a524"),
  ]
}

fn week_names() -> Array[String] {
  ["M", "T", "W", "T", "F", "S", "S"]
}

fn find_task(tasks : Array[Task], id : Int) -> Task? {
  for t in tasks {
    if t.id == id {
      return Some(t)
    }
  }
  None
}

fn map_task(tasks : Array[Task], id : Int, f : (Task) -> Task) -> Array[Task] {
  let out = tasks.copy()
  for i = 0; i < out.length(); i = i + 1 {
    if out[i].id == id {
      out[i] = f(out[i])
      break
    }
  }
  out
}

fn lower_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

fn matches_query(m : Model, t : Task) -> Bool {
  if m.query.is_empty() {
    true
  } else {
    lower_ascii(t.title).contains(lower_ascii(m.query))
  }
}

fn group_rows(m : Model, g : Int) -> Array[Task] {
  let out : Array[Task] = []
  for t in m.tasks {
    if t.group == g && !t.gone && matches_query(m, t) {
      out.push(t)
    }
  }
  out
}

fn visible_ids(m : Model) -> Array[Int] {
  let out : Array[Int] = []
  for g in nav_groups(m.nav) {
    if !m.shut[g] {
      for t in m.tasks {
        if t.group == g && !t.gone && matches_query(m, t) {
          out.push(t.id)
        }
      }
    }
  }
  out
}

fn row_k_base(m : Model, g : Int) -> Int {
  let mut k = 0
  for og in nav_groups(m.nav) {
    if og == g {
      break
    }
    for t in m.tasks {
      if t.group == og && !t.gone && matches_query(m, t) {
        k = k + 1
      }
    }
  }
  k
}

fn group_count(m : Model, g : Int) -> Int {
  let mut n = 0
  for t in m.tasks {
    if t.group == g && t.done is None && matches_query(m, t) {
      n = n + 1
    }
  }
  n
}

fn power3_out(t : Double) -> Double {
  let u = t.clamp(min=0.0, max=1.0)
  let inv = 1.0 - u
  1.0 - inv * inv * inv * inv
}

fn ring_value_at(m : Model, now_s : Double) -> Double {
  let elapsed = now_s - m.ring_start
  if elapsed <= 0.0 {
    m.ring_from
  } else if elapsed >= RING_DUR {
    m.ring_to
  } else {
    let u = power3_out(elapsed / RING_DUR)
    m.ring_from + (m.ring_to - m.ring_from) * u
  }
}

fn ring_animating(m : Model, now_s : Double) -> Bool {
  now_s >= m.ring_start && now_s - m.ring_start < RING_DUR
}

fn settle_model(m : Model, now_s : Double) -> Model {
  let mut need_tasks = false
  for t in m.tasks {
    if !t.gone {
      match t.done {
        Some(d) =>
          if now_s - d > LEAVE {
            need_tasks = true
          }
        None => ()
      }
    }
  }
  let tasks = if need_tasks {
    let arr = m.tasks.copy()
    for i = 0; i < arr.length(); i = i + 1 {
      match arr[i].done {
        Some(d) =>
          if !arr[i].gone && now_s - d > LEAVE {
            arr[i] = { ..arr[i], gone: true }
          }
        None => ()
      }
    }
    arr
  } else {
    m.tasks
  }
  let toast = match m.toast {
    Some((_, at)) => if now_s - at > TOAST { None } else { m.toast }
    None => None
  }
  { ..m, tasks, toast, now_s }
}

fn needs_frame(m : Model, now_s : Double) -> Bool {
  if m.frames < 3 {
    return true
  }
  if ring_animating(m, now_s) {
    return true
  }
  for t in m.tasks {
    if t.done is Some(_) && !t.gone {
      return true
    }
  }
  m.toast is Some(_)
}

fn toggle_task(m : Model, id : Int, now_s : Double) -> Model {
  match find_task(m.tasks, id) {
    None => m
    Some(t) => {
      let checking = t.done is None
      let nd : Double? = if checking { Some(now_s) } else { None }
      let toast : (Int, Double)? = if checking { Some((id, now_s)) } else { None }
      let toasts = if checking { m.toasts + 1 } else { m.toasts }
      let tasks = map_task(m.tasks, id, fn(tk) { { ..tk, done: nd } })
      if t.daily {
        let streak = if checking { m.streak + 1 } else { m.streak - 1 }
        let reps = if checking { m.reps + 1 } else { m.reps - 1 }
        let rf = ring_value_at(m, now_s)
        {
          ..m,
          tasks,
          toast,
          toasts,
          streak,
          reps,
          ring_from: rf,
          ring_to: reps.to_double() / 100.0,
          ring_start: now_s,
        }
      } else {
        { ..m, tasks, toast, toasts }
      }
    }
  }
}

fn undo_task(m : Model, now_s : Double) -> Model {
  match m.toast {
    None => m
    Some((id, _)) =>
      match find_task(m.tasks, id) {
        None => { ..m, toast: None }
        Some(t) => {
          let tasks = map_task(m.tasks, id, fn(tk) {
            { ..tk, done: None, gone: false, born: tk.born + 1 }
          })
          if t.daily {
            let reps = m.reps - 1
            let rf = ring_value_at(m, now_s)
            {
              ..m,
              tasks,
              toast: None,
              streak: m.streak - 1,
              reps,
              ring_from: rf,
              ring_to: reps.to_double() / 100.0,
              ring_start: now_s,
            }
          } else {
            { ..m, tasks, toast: None }
          }
        }
      }
  }
}

fn compose_task(m : Model) -> Model {
  let id = m.next_id
  let tasks = m.tasks.copy()
  tasks.insert(0, make_task(id, "New task", 0, None, None, Ring::RingPlain))
  let shut = m.shut.copy()
  shut[0] = false
  let mut nav = m.nav
  let mut navs = m.navs
  if !nav_groups(m.nav).contains(0) {
    nav = 4
    navs = m.navs + 1
  }
  { ..m, tasks, next_id: id + 1, nav, navs, shut, sel: Some(id), open: true }
}

fn step_selection(m : Model, down : Bool) -> Model {
  let ids = visible_ids(m)
  let n = ids.length()
  if n == 0 {
    return m
  }
  let mut at : Int? = None
  match m.sel {
    Some(s) =>
      for i = 0; i < n; i = i + 1 {
        if ids[i] == s {
          at = Some(i)
          break
        }
      }
    None => ()
  }
  let next = match (at, down) {
    (None, true) => 0
    (None, false) => n - 1
    (Some(a), true) => (a + 1) % n
    (Some(a), false) => (a + n - 1) % n
  }
  { ..m, sel: Some(ids[next]) }
}

fn select_nav(m : Model, k : Int) -> Model {
  if k < 0 || k >= 6 {
    m
  } else if m.nav == k {
    m
  } else {
    { ..m, nav: k, navs: m.navs + 1 }
  }
}

fn toggle_group(m : Model, g : Int) -> Model {
  if g < 0 || g >= 3 {
    return m
  }
  let shut = m.shut.copy()
  shut[g] = !shut[g]
  { ..m, shut }
}

fn toggle_subtask(m : Model, task_id : Int, n : Int) -> Model {
  match find_task(m.tasks, task_id) {
    None => m
    Some(t) =>
      if n < 0 || n >= t.subs.length() {
        m
      } else {
        let subs = t.subs.copy()
        subs[n] = (subs[n].0, !subs[n].1)
        let tasks = map_task(m.tasks, task_id, fn(tk) { { ..tk, subs } })
        { ..m, tasks }
      }
  }
}

fn handle_key(m : Model, k : @common.Keyboard, now_s : Double) -> Model {
  if m.field != Field::FieldNone {
    let draft = if m.field == Field::FieldSearch { m.query } else { m.note }
    let (next, e) = @demos.edit_text(draft, k, MAX_DRAFT)
    match e {
      @demos.Edit::Leave => { ..m, field: Field::FieldNone }
      @demos.Edit::Submit =>
        if m.field == Field::FieldNote && !next.trim().to_owned().is_empty() {
          let s = next
          let tasks = match m.sel {
            Some(id) =>
              map_task(m.tasks, id, fn(t) {
                let subs = t.subs.copy()
                subs.push((s, false))
                { ..t, subs }
              })
            None => m.tasks
          }
          { ..m, tasks, note: "", field: Field::FieldNote }
        } else if m.field == Field::FieldSearch {
          { ..m, query: next, field: Field::FieldNone }
        } else {
          { ..m, note: next }
        }
      @demos.Edit::Typed =>
        if m.field == Field::FieldSearch {
          { ..m, query: next }
        } else {
          { ..m, note: next }
        }
      @demos.Edit::Ignored => m
    }
  } else {
    match k.key() {
      "Up" => step_selection(m, false)
      "Down" => step_selection(m, true)
      "space" | " " =>
        match m.sel {
          Some(id) => toggle_task(m, id, now_s)
          None => m
        }
      "Return" | "KP_Enter" => { ..m, open: m.sel is Some(_) }
      "Escape" => { ..m, open: false }
      "k" | "K" => if k.ctrl_key() { { ..m, field: Field::FieldSearch } } else { m }
      _ => m
    }
  }
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let now = @demos.now()
  match msg {
    Msg::Frame => {
      let m1 = { ..m, frames: m.frames + 1 }
      (settle_model(m1, now), @cmd.none)
    }
    Msg::KeyPress(k) => (settle_model(handle_key(m, k, now), now), @cmd.none)
    Msg::ViewportResize(w, h) => {
      if w <= 0.0 || h <= 0.0 {
        (m, @cmd.none)
      } else {
        (settle_model({ ..m, vp_w: w, vp_h: h }, now), @cmd.none)
      }
    }
    Msg::HoverSet(key) =>
      if m.hover == key { (m, @cmd.none) } else { ({ ..m, hover: key }, @cmd.none) }
    Msg::HoverClear(key) =>
      if m.hover == key { ({ ..m, hover: "" }, @cmd.none) } else { (m, @cmd.none) }
    Msg::ToggleSidebar =>
      (settle_model({ ..m, sidebar: !m.sidebar }, now), @cmd.none)
    Msg::ComposeTask => (settle_model(compose_task(m), now), @cmd.none)
    Msg::SelectNav(k) => (settle_model(select_nav(m, k), now), @cmd.none)
    Msg::FocusSearch => (settle_model({ ..m, field: Field::FieldSearch }, now), @cmd.none)
    Msg::FocusNote => (settle_model({ ..m, field: Field::FieldNote }, now), @cmd.none)
    Msg::ToggleGroup(g) => (settle_model(toggle_group(m, g), now), @cmd.none)
    Msg::SetBoard(b) => (settle_model({ ..m, board: b }, now), @cmd.none)
    Msg::ToggleCheck(id, from_row) => {
      let m1 = toggle_task(m, id, now)
      let m2 = if from_row { { ..m1, sel: Some(id) } } else { m1 }
      (settle_model(m2, now), @cmd.none)
    }
    Msg::SelectRow(id) =>
      (settle_model({ ..m, sel: Some(id), open: true, field: Field::FieldNone }, now), @cmd.none)
    Msg::ToggleSubtask(id, n) => (settle_model(toggle_subtask(m, id, n), now), @cmd.none)
    Msg::ClosePane => (settle_model({ ..m, open: false, field: Field::FieldNone }, now), @cmd.none)
    Msg::UndoToast => (settle_model(undo_task(m, now), now), @cmd.none)
    Msg::RootClick =>
      if m.field == Field::FieldNone {
        (m, @cmd.none)
      } else {
        (settle_model({ ..m, field: Field::FieldNone }, now), @cmd.none)
      }
  }
}

fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  let now = @demos.now()
  let subs : Array[@sub.Sub] = [
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Msg::KeyPress(k)) })),
    @sub.on_resize(
      @cmd.Emit(fn(vp : @common.Viewport) { emit(Msg::ViewportResize(vp.width, vp.height)) }),
    ),
  ]
  if needs_frame(m, now) {
    subs.push(@sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Msg::Frame) })))
  }
  @sub.batch(subs)
}

fn fit_scale(m : Model) -> Double {
  (m.vp_w / DESIGN_W).min(m.vp_h / DESIGN_H).max(0.1)
}

fn Model::u(self : Model, v : Double) -> Double {
  v * fit_scale(self)
}

fn fit_w(m : Model) -> Double {
  m.vp_w / fit_scale(m)
}

fn fit_h(m : Model) -> Double {
  m.vp_h / fit_scale(m)
}
