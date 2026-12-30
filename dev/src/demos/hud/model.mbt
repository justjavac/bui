// Pure state machine, data tables, deterministic clock/formatting and shader
// uniform formulas for the HUD Shell port of upstream demos/src/bin/hud.rs.
// No real wall clock and no OS side effects live in this file.

const DESIGN_W : Double = 1600.0
const DESIGN_H : Double = 900.0
const N_PROGRAMS : Int = 7
const CHOICES : Int = 4
const TOAST_LIFE : Double = 5.0

/// Fixed UTC base epoch (2024-01-01 10:24:00 UTC) replacing SystemTime/UNIX_EPOCH.
/// Wall time is always `CLOCK_BASE_EPOCH_S + floor(virtual_now_s)`.
const CLOCK_BASE_EPOCH_S : Int = 1704067200 + 10 * 3600 + 24 * 60

priv struct Program {
  name : String
  glyph : String
  rows : Array[(String, String)]
  says : String
}

fn programs() -> Array[Program] {
  [
    {
      name: "TERMINAL",
      glyph: "▶",
      says: "Shell is up. Root's yours.",
      rows: [
        ("SESSION", "tty/04"),
        ("UPTIME", "41D 06H"),
        ("LOAD", "0.42 0.37 0.30"),
        ("LAST LOGIN", "09:58 UTC"),
      ],
    },
    {
      name: "NETLINK",
      glyph: "◎",
      says: "Link holds. Nobody's listening.",
      rows: [
        ("NODE", "551.98.20"),
        ("LATENCY", "12 MS"),
        ("UPLINK", "940 MB/S"),
        ("PEERS", "28 TRUSTED"),
      ],
    },
    {
      name: "MAIL",
      glyph: "✉",
      says: "Three new. One of them matters.",
      rows: [
        ("INBOX", "3 UNREAD"),
        ("FLAGGED", "1"),
        ("DRAFTS", "2"),
        ("SYNC", "2 MIN AGO"),
      ],
    },
    {
      name: "FILES",
      glyph: "▤",
      says: "Archive's mounted. Read only.",
      rows: [
        ("VOLUME", "SHARD-07"),
        ("USED", "612 / 1024 GB"),
        ("ENCRYPTION", "AES-256"),
        ("SNAPSHOT", "TODAY 04:00"),
      ],
    },
    {
      name: "AUDIO",
      // U+25C9 instead of U+266B (musical notes): U+266B is also present in
      // Arial/Arial Narrow/Inter, so font-list fallback resolves it to different
      // outlines on Windows Server vs desktop Windows, while U+25C9 falls through
      // to Segoe UI Symbol identically on both.
      glyph: "◉",
      says: "Playing. Keep it low.",
      rows: [
        ("TRACK", "SIGNAL DECAY"),
        ("ARTIST", "VOID CHOIR"),
        ("POSITION", "02:41 / 04:10"),
        ("OUTPUT", "IMPLANT L+R"),
      ],
    },
    {
      name: "MAPS",
      glyph: "⌖",
      says: "Route plotted. Avoid the north side.",
      rows: [
        ("DISTRICT", "NORTH HARBOR"),
        ("DESTINATION", "PIER 9"),
        ("ETA", "06 MIN"),
        ("THREAT", "LOW"),
      ],
    },
    {
      name: "OPTICS",
      // U+25C6 is likewise absent from the font-list faces and comes from
      // Segoe UI Symbol on every Windows machine.
      glyph: "◆",
      says: "Optics online. I see what you see.",
      rows: [
        ("ZOOM", "4.0X"),
        ("MODE", "THERMAL"),
        ("RECORDING", "OFF"),
        ("FIRMWARE", "V3.18"),
      ],
    },
  ]
}

fn goals_data() -> Array[(String, String)] {
  [
    ("SHIP THE 2.14 BUILD", "Run the release pipeline"),
    ("CLEAR THE INBOX", "Answer the one that matters"),
    ("BACK UP SHARD-07", "Snapshot before midnight"),
  ]
}

#derive(Eq)
priv enum Choice {
  Open
  NewWindow
  Restart
  Quit
}

fn choice_order() -> Array[Choice] {
  [Choice::Open, Choice::NewWindow, Choice::Restart, Choice::Quit]
}

fn choice_label(c : Choice, running : Bool) -> String {
  match (c, running) {
    (Choice::Open, false) => "Launch"
    (Choice::Open, true) => "Bring to front"
    (Choice::NewWindow, _) => "New window"
    (Choice::Restart, _) => "Restart with a clean cache"
    (Choice::Quit, _) => "Force quit"
  }
}

#derive(Eq)
priv struct Toast {
  id : Int
  head : String
  title : String
  sub : String
  born : Double
}

/// Mirrors upstream `Panel<T>`: `open`, `closing` (playing exit), and bump `n` on open.
/// `launcher` stores `0` as its unit payload when open.
#derive(Eq)
priv struct PanelI {
  open : Int?
  closing : Int?
  n : Int
}

#derive(Eq)
priv struct Model {
  windows : Array[Int]
  win : PanelI
  launcher : PanelI
  launch_sel : Int
  ask : PanelI
  ask_sel : Int
  toasts : Array[Toast]
  toast_n : Int
  goals : Array[Bool]
  say_who : String
  say_what : String
  say_n : Int
  secure : Bool
  torn : Double
  now_s : Double
  t0_s : Double
  hover_id : String
}

priv enum Msg {
  Frame
  Hover(String, Bool)
  Key(String)
  GoalToggle(Int)
  WinClose
  ToggleLauncher
  SlotClick(Int)
  OpenAsk(Int)
  OptHover(Int)
  OptChoose(Int)
  ProgHover(Int)
  ProgClick(Int)
}

fn empty_panel() -> PanelI {
  { open: None, closing: None, n: 0 }
}

fn initial_model() -> Model {
  let t0 = @demos.now()
  {
    windows: [0, 0, 0, 0, 0, 0, 0],
    win: empty_panel(),
    launcher: empty_panel(),
    launch_sel: 0,
    ask: empty_panel(),
    ask_sel: 0,
    toasts: [],
    toast_n: 0,
    goals: [false, false, false],
    say_who: "ECHO",
    say_what: "I see what you see. No chatter.",
    say_n: 0,
    secure: false,
    torn: 0.0,
    now_s: t0,
    t0_s: t0,
    hover_id: "",
  }
}

/// Exact `slotin` keyframe sample (`opacity` and `translateY` px) matching the
/// engine's `Animation` timing (`delay = 300 + k*40`, 320ms, `CubicBezier(0.2,0,0,1)`,
/// `Backwards` -> base after end). Used for dock adornments placed outside the
/// slot's transform layer so they never get clipped by the layer box.
fn slot_entrance(now_s : Double, t0_s : Double, k : Int) -> (Double, Double) {
  let elapsed_ms = (now_s - t0_s) * 1000.0
  let local_ms = elapsed_ms - (300 + k * 40).to_double()
  if local_ms <= 0.0 {
    (0.0, 18.0)
  } else if local_ms >= 320.0 {
    (1.0, 0.0)
  } else {
    let p = @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0).sample(local_ms / 320.0)
    (p, 18.0 * (1.0 - p))
  }
}

fn panel_show(p : PanelI, v : Int) -> PanelI {
  match p.open {
    Some(cur) if cur == v => p
    _ => ({ open: Some(v), closing: p.open, n: p.n + 1 } : PanelI)
  }
}

fn panel_hide(p : PanelI) -> (PanelI, Bool) {
  match p.open {
    Some(v) => (({ ..p, open: None, closing: Some(v) } : PanelI), true)
    None => (p, false)
  }
}

fn clamp_d(v : Double, lo : Double, hi : Double) -> Double {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

fn dmax(a : Double, b : Double) -> Double {
  if a > b { a } else { b }
}

fn ascii_lower(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

fn is_running(m : Model, i : Int) -> Bool {
  m.windows[i] > 0
}

fn prune_toasts(toasts : Array[Toast], now : Double) -> Array[Toast] {
  toasts.filter(fn(t) { now - t.born < TOAST_LIFE })
}

fn speak(m : Model, who : String, what : String) -> Model {
  { ..m, say_who: who, say_what: what, say_n: m.say_n + 1 }
}

fn notify_toast(
  m : Model,
  head : String,
  title : String,
  sub : String,
  now : Double,
) -> Model {
  let tn = m.toast_n + 1
  let ts = m.toasts.copy()
  ts.push({ id: tn, head, title, sub, born: now })
  if ts.length() > 2 {
    let _ = ts.remove(0)
  }
  { ..m, toasts: ts, toast_n: tn }
}

fn launch_state(m : Model, i : Int, now : Double) -> Model {
  let mut out = m
  if !is_running(m, i) {
    let ws = m.windows.copy()
    ws[i] = 1
    let p = programs()[i]
    out = { ..m, windows: ws, torn: now }
    out = notify_toast(out, "PROGRAM LOADED", p.name, launch_sub_text(i), now)
    out = speak(out, "ECHO", p.says)
  }
  { ..out, win: panel_show(out.win, i) }
}

fn launch_sub_text(i : Int) -> String {
  "NODE 551.98.20 · SLOT " + @demos.fmt_int_pad(i + 1, 2)
}

fn press_slot_state(m : Model, i : Int, now : Double) -> Model {
  match m.win.open {
    Some(w) if w == i => {
      let (w2, _) = panel_hide(m.win)
      { ..m, win: w2 }
    }
    _ => launch_state(m, i, now)
  }
}

fn quit_state(m : Model, i : Int) -> Model {
  if !is_running(m, i) {
    return m
  }
  let ws = m.windows.copy()
  ws[i] = 0
  let mut out = { ..m, windows: ws }
  match out.win.open {
    Some(w) if w == i => {
      let (w2, _) = panel_hide(out.win)
      out = { ..out, win: w2 }
    }
    _ => ()
  }
  speak(out, "ECHO", "Gone. Like it never ran.")
}

fn cycle_state(m : Model) -> (Model, Bool) {
  let n = N_PROGRAMS
  let from = match m.win.open {
    Some(i) => i
    None => n - 1
  }
  let mut found : Int? = None
  for k = 1; k <= n; k = k + 1 {
    let i = (from + k) % n
    if found is None && is_running(m, i) {
      found = Some(i)
    }
  }
  match found {
    Some(i) => ({ ..m, win: panel_show(m.win, i) }, true)
    None => (m, false)
  }
}

fn choose_state(m : Model, now : Double) -> Model {
  let i = match m.ask.open {
    Some(v) => v
    None => return m
  }
  let order = choice_order()
  let sel = m.ask_sel
  let c = order[sel.clamp(min=0, max=CHOICES - 1)]
  let mut out = m
  match c {
    Choice::Open => out = launch_state(out, i, now)
    Choice::NewWindow => {
      out = launch_state(out, i, now)
      let ws = out.windows.copy()
      let next_n = if ws[i] < 255 { ws[i] + 1 } else { 255 }
      ws[i] = next_n
      out = { ..out, windows: ws }
      let sub = next_n.to_string() + " WINDOWS RUNNING"
      out = notify_toast(out, "WINDOW OPENED", programs()[i].name, sub, now)
    }
    Choice::Restart => {
      let ws = out.windows.copy()
      ws[i] = 0
      out = { ..out, windows: ws }
      out = launch_state(out, i, now)
      out = speak(out, "ECHO", "Cache flushed. Fresh as the first boot.")
    }
    Choice::Quit => out = quit_state(out, i)
  }
  let (a2, _) = panel_hide(out.ask)
  { ..out, ask: a2 }
}

fn open_ask_state(m : Model, i : Int) -> Model {
  let (l2, _) = panel_hide(m.launcher)
  { ..m, ask_sel: 0, ask: panel_show(m.ask, i), launcher: l2 }
}

fn toggle_launcher_state(m : Model) -> Model {
  if m.launcher.open is Some(_) {
    let (l2, _) = panel_hide(m.launcher)
    { ..m, launcher: l2 }
  } else {
    let sel = match m.win.open {
      Some(w) => w
      None => 0
    }
    let (a2, _) = panel_hide(m.ask)
    { ..m, launch_sel: sel, launcher: panel_show(m.launcher, 0), ask: a2 }
  }
}

fn next_goal_index(goals : Array[Bool]) -> Int? {
  let mut found : Int? = None
  for k = 0; k < goals.length(); k = k + 1 {
    if found is None && !goals[k] {
      found = Some(k)
    }
  }
  found
}

fn finish_goal_state(m : Model, k : Int, now : Double) -> Model {
  let gs = m.goals.copy()
  gs[k] = !gs[k]
  let mut out = { ..m, goals: gs }
  if gs[k] {
    let mut left = 0
    for g in gs {
      if !g {
        left = left + 1
      }
    }
    out = { ..out, torn: now }
    let sub = left.to_string() + " OBJECTIVES LEFT · NORTH HARBOR"
    out = notify_toast(out, "TASK COMPLETED", goals_data()[k].0, sub, now)
    let say = if left == 0 {
      "That's all of them. Go home."
    } else {
      "Done. Next one's on the right."
    }
    out = speak(out, "ECHO", say)
  }
  out
}

fn toggle_signal_state(m : Model) -> Model {
  let sec = !m.secure
  let what = if sec {
    "Tunnel up. You're dark now."
  } else {
    "Tunnel down. They can see you."
  }
  speak({ ..m, secure: sec }, "NETLINK", what)
}

fn choose_option_state(m : Model, k : Int, now : Double) -> Model {
  choose_state({ ..m, ask_sel: k }, now)
}

fn hud_key(m : Model, key : String, now : Double) -> (Model, Bool) {
  if m.ask.open is Some(_) {
    let mut out = m
    let handled = match key {
      "Up" => {
        out = { ..m, ask_sel: (m.ask_sel + CHOICES - 1) % CHOICES }
        true
      }
      "Down" => {
        out = { ..m, ask_sel: (m.ask_sel + 1) % CHOICES }
        true
      }
      "Return" | "KP_Enter" | "space" | " " => {
        out = choose_state(m, now)
        true
      }
      "Escape" | "x" | "X" => {
        let (a2, _) = panel_hide(m.ask)
        out = { ..m, ask: a2 }
        true
      }
      _ => false
    }
    return (out, handled)
  }
  if m.launcher.open is Some(_) {
    let n = N_PROGRAMS
    let mut out = m
    let handled = match key {
      "Up" => {
        out = { ..m, launch_sel: (m.launch_sel + n - 1) % n }
        true
      }
      "Down" => {
        out = { ..m, launch_sel: (m.launch_sel + 1) % n }
        true
      }
      "Return" | "KP_Enter" | "space" | " " => {
        let (l2, _) = panel_hide(m.launcher)
        out = { ..m, launcher: l2 }
        out = launch_state(out, m.launch_sel, now)
        true
      }
      "Escape" | "s" | "S" => {
        let (l2, _) = panel_hide(m.launcher)
        out = { ..m, launcher: l2 }
        true
      }
      _ => false
    }
    return (out, handled)
  }
  match key {
    "s" | "S" => (toggle_launcher_state(m), true)
    "Tab" => cycle_state(m)
    "x" | "X" =>
      match m.win.open {
        Some(i) => (open_ask_state(m, i), true)
        None => (m, false)
      }
    "w" | "W" => (toggle_signal_state(m), true)
    "n" | "N" => {
      let k = match next_goal_index(m.goals) {
        Some(i) => i
        None => 0
      }
      (finish_goal_state(m, k, now), true)
    }
    "Escape" => {
      let (w2, hid) = panel_hide(m.win)
      ({ ..m, win: w2 }, hid)
    }
    _ => {
      let cs = key.to_array()
      if cs.length() == 1 {
        let code = cs[0].to_int()
        if code >= 49 && code <= 55 {
          return (launch_state(m, code - 49, now), true)
        }
      }
      (m, false)
    }
  }
}

/// Pure state transition (excluding wall/virtual clock snapshot bookkeeping).
fn reduce(m : Model, msg : Msg, now : Double) -> Model {
  match msg {
    Frame => m
    Hover(id, over) =>
      if over {
        { ..m, hover_id: id }
      } else if m.hover_id == id {
        { ..m, hover_id: "" }
      } else {
        m
      }
    Key(k) => {
      let (out, _) = hud_key(m, k, now)
      out
    }
    GoalToggle(k) => finish_goal_state(m, k, now)
    WinClose => {
      let (w2, _) = panel_hide(m.win)
      { ..m, win: w2 }
    }
    ToggleLauncher => toggle_launcher_state(m)
    SlotClick(i) => press_slot_state(m, i, now)
    OpenAsk(i) => open_ask_state(m, i)
    OptHover(k) =>
      if m.ask.open is Some(_) && m.ask_sel != k {
        { ..m, ask_sel: k }
      } else {
        m
      }
    OptChoose(k) =>
      if m.ask.open is Some(_) {
        choose_option_state(m, k, now)
      } else {
        m
      }
    ProgHover(k) =>
      if m.launcher.open is Some(_) && m.launch_sel != k {
        { ..m, launch_sel: k }
      } else {
        m
      }
    ProgClick(k) =>
      if m.launcher.open is Some(_) {
        let (l2, _) = panel_hide(m.launcher)
        launch_state({ ..m, launcher: l2 }, k, now)
      } else {
        m
      }
  }
}

// ---- deterministic clock, bio formulas and uniform vectors ------------------

fn clock_hm(t : Double, base? : Int) -> (Int, Int) {
  let b = base.unwrap_or(CLOCK_BASE_EPOCH_S)
  let s = b + @math.floor(t).to_int()
  ((s / 3600) % 24, (s / 60) % 60)
}

fn clock_colon(t : Double) -> String {
  if t < 0.0 {
    ":"
  } else if (t * 2.0).to_int() % 2 == 0 {
    ":"
  } else {
    " "
  }
}

fn clock_text(t : Double) -> String {
  let (h, m) = clock_hm(t)
  @demos.fmt_int_pad(h, 2) + clock_colon(t) + @demos.fmt_int_pad(m, 2)
}

fn battery_pct(t : Double) -> Double {
  dmax(61.0 - t / 60.0, 5.0)
}

fn battery_text(t : Double) -> String {
  @demos.round_int(battery_pct(t)).to_string()
}

fn cpu_load(t : Double) -> Double {
  let raw = 0.34 + 0.18 * @math.sin(t * 0.9) + 0.1 * @math.sin(t * 2.3) + 0.06 *
    @math.sin(t * 5.1)
  clamp_d(raw, 0.05, 0.98)
}

fn cpu_lit_bars(t : Double) -> Int {
  @demos.round_int(cpu_load(t) * 24.0)
}

fn cpu_label(t : Double) -> String {
  let pct = @demos.round_int(cpu_load(t) * 100.0)
  "CPU " + @demos.pad_left(pct.to_string(), 3, ch=' ') + "%"
}

fn screen_uniforms(t : Double, torn : Double) -> Array[Double] {
  [t, if torn > 0.0 { t - torn } else { -1.0 }]
}

fn minimap_uniforms(t : Double, secure : Bool) -> Array[Double] {
  [t, if secure { 1.0 } else { 0.0 }]
}

fn window_title_text(m : Model, k : Int) -> String {
  let p = programs()[k]
  let count = if m.windows[k] > 1 { m.windows[k] } else { 1 }
  let plural = if m.windows[k] > 1 { "S" } else { "" }
  p.name + "  ·  " + count.to_string() + " WINDOW" + plural
}

fn ask_opt_note(m : Model, opt_k : Int, prog_i : Int) -> String {
  if opt_k == 0 && is_running(m, prog_i) {
    m.windows[prog_i].to_string() + " OPEN"
  } else {
    ""
  }
}

fn goal_hint_text(m : Model) -> String {
  match next_goal_index(m.goals) {
    Some(k) => goals_data()[k].1
    None => "All clear. Nothing left tonight."
  }
}

fn banner_text(m : Model) -> String {
  match m.win.open {
    Some(i) => programs()[i].name + " // FOCUSED"
    None => "DESKTOP // NO WINDOW FOCUSED"
  }
}

fn running_apps_count(m : Model) -> Int {
  let mut c = 0
  for w in m.windows {
    if w > 0 {
      c = c + 1
    }
  }
  c
}
