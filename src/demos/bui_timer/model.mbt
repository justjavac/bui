// Pure state and state transitions for BUI Timer (port of upstream bui_timer.rs).

const BASE_TIME : Double = 1795683520.0
const WIN_W : Double = 1280.0
const WIN_H : Double = 800.0
const TOP_H : Double = 30.0
const STATUS_H : Double = 22.0
const SCREEN_W : Double = 1280.0
const SCREEN_H : Double = 748.0
const HDR_H : Double = 26.0
const SPLIT_GAP : Double = 2.0
const DEFAULT_ACCENT : String = "#4772b3"

fn places() -> Array[(String, Double)] {
  [
    ("Honolulu", -10.0), ("Anchorage", -9.0), ("Vancouver", -8.0), ("Denver", -7.0),
    ("Chicago", -6.0), ("New York", -5.0), ("Halifax", -4.0), ("São Paulo", -3.0),
    ("Reykjavík", 0.0), ("Lisbon", 0.0), ("Berlin", 1.0), ("Cairo", 2.0),
    ("Nairobi", 3.0), ("Dubai", 4.0), ("Mumbai", 5.5), ("Kathmandu", 5.75),
    ("Dhaka", 6.0), ("Bangkok", 7.0), ("Singapore", 8.0), ("Tokyo", 9.0),
    ("Sydney", 10.0), ("Auckland", 12.0),
  ]
}

fn days() -> Array[String] {
  ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
}

fn sounds() -> Array[String] {
  ["Chime", "Bell", "Digital", "Silent"]
}

fn presets() -> Array[(String, Double)] {
  [
    ("1 min", 60.0), ("3 min", 180.0), ("5 min", 300.0),
    ("10 min", 600.0), ("25 min", 1500.0), ("1 h", 3600.0),
  ]
}

fn workspace_names() -> Array[String] {
  ["Timers", "Clocks", "Focus", "Settings"]
}

fn editor_names() -> Array[String] {
  ["Timers", "Stopwatch", "Pomodoro", "World Clock", "Alarms", "Settings"]
}

#derive(Eq)
priv struct City {
  id : Int
  name : String
  offset : Double
}

#derive(Eq)
priv struct Alarm {
  id : Int
  label : String
  hour : Int
  minute : Int
  days : Array[Bool]
  on : Bool
  rang : Int
  snooze_until : Double?
}

#derive(Eq)
priv struct Timer {
  id : Int
  label : String
  total : Double
  before : Double
  since : Double?
  done : Bool
}

#derive(Eq)
priv enum Phase {
  Work
  Short
  Long
}

#derive(Eq)
priv struct Pomodoro {
  work : Double
  short : Double
  long : Double
  cycles : Int
  auto : Bool
  phase : Phase
  done_cycles : Int
  before : Double
  since : Double?
  focused : Double
  goal : Double
}

#derive(Eq)
priv struct Stopwatch {
  before : Double
  since : Option[Double]
  laps : Array[Double]
}

#derive(Eq)
priv struct Settings {
  sound : Int
  volume : Double
  h24 : Bool
  seconds : Bool
  accent : String
  home : Double
}

#derive(Eq)
priv struct Ringing {
  id : Int
  since : Double
}

#derive(Eq)
priv enum Split {
  Leaf(Int)
  Branch(Bool, Double, Split, Split)
}

#derive(Eq)
priv struct AreaInfo {
  id : Int
  editor : String
  sidebar_hidden : Bool
}

#derive(Eq)
priv struct SavedWs {
  ws : Int
  layout : String
  areas : Array[AreaInfo]
}

#derive(Eq)
priv struct Rect {
  x : Double
  y : Double
  w : Double
  h : Double
}

#derive(Eq)
priv struct DivDrag {
  path : String
  vertical : Bool
  rect : Rect
  line_pos : Double
}

#derive(Eq)
priv enum NumKey {
  NFormSecs
  NCityOffset(Int)
  NAlarmHour(Int)
  NAlarmMinute(Int)
  NPomoWork
  NPomoShort
  NPomoLong
  NPomoCycles
  NPomoGoalMin
  NVolume
  NSetHome
}

priv struct NumSpec {
  min_v : Double
  max_v : Double
  step : Double
  integer : Bool
  slider : Bool
  w_px : Double
}

#derive(Eq)
priv struct Scrub {
  key : NumKey
  dom_id : String
  start_x : Double
  start_val : Double
  w_px : Double
  moved : Bool
}

#derive(Eq)
priv struct Model {
  now_s : Double
  cities : Array[City]
  city_sel : Int
  alarms : Array[Alarm]
  alarm_sel : Int
  timers : Array[Timer]
  timer_sel : Int
  form_secs : Double
  form_label : String
  sw : Stopwatch
  pomo : Pomodoro
  set : Settings
  next_id : Int
  base : Double
  ringing : Ringing?
  last_done : String
  chime_count : Int
  ws : Int
  tree : Split
  areas : Array[AreaInfo]
  saved : Array[SavedWs]
  focus_area : Int
  max_area : Int
  active_area : Int
  hover_area : Int
  focus_input : String
  num_edit : String
  num_draft : String
  editing_key : NumKey?
  scrub : Scrub?
  drag_div : DivDrag?
  hover_w : String
  open_popup : String
  last_notice : String
  closed_panels : Array[String]
}

// ---------------------------------------------------------------------------
// Numeric & time formatting helpers (matching upstream)

fn two(v : Int) -> String {
  @demos.fmt_int_pad(v, 2)
}

fn weekday(day : Int) -> Int {
  let d = (day + 3) % 7
  if d < 0 { d + 7 } else { d }
}

fn local_time(base : Double, t : Double, offset : Double) -> (Double, Int) {
  let s = base + t + offset * 3600.0
  let day = @math.floor(s / 86400.0).to_int()
  let mut sec = s - day.to_double() * 86400.0
  if sec < 0.0 {
    sec = sec + 86400.0
  }
  if sec >= 86400.0 {
    sec = 0.0
  }
  (sec, day)
}

fn clock_left(s : Double) -> String {
  let n = @math.ceil(if s > 0.0 { s } else { 0.0 }).to_int()
  if n >= 3600 {
    (n / 3600).to_string() + ":" + two(n / 60 % 60) + ":" + two(n % 60)
  } else {
    (n / 60).to_string() + ":" + two(n % 60)
  }
}

fn clock_up(s : Double) -> String {
  let cs = ((if s > 0.0 { s } else { 0.0 }) * 100.0).to_int()
  let h = cs / 360000
  let m = cs / 6000 % 60
  let sec = cs / 100 % 60
  let c = cs % 100
  if h > 0 {
    h.to_string() + ":" + two(m) + ":" + two(sec) + "." + two(c)
  } else {
    two(m) + ":" + two(sec) + "." + two(c)
  }
}

fn time_of_day(sec : Double, h24 : Bool, seconds : Bool) -> (String, String) {
  let s = sec.to_int()
  let h = s / 3600
  let m = s / 60 % 60
  let ss = s % 60
  let tail = if seconds { ":" + two(ss) } else { "" }
  if h24 {
    (two(h) + ":" + two(m) + tail, "")
  } else {
    let h12 = if h % 12 == 0 { 12 } else { h % 12 }
    (h12.to_string() + ":" + two(m) + tail, if h < 12 { "AM" } else { "PM" })
  }
}

fn time_sp(sec : Double, h24 : Bool, seconds : Bool) -> String {
  let (t, ap) = time_of_day(sec, h24, seconds)
  if ap.length() == 0 { t } else { t + " " + ap }
}

fn offset_text(o : Double) -> String {
  let raw = @demos.round_int(o * 60.0)
  let sign = if raw < 0 { "−" } else { "+" }
  let m = if raw < 0 { 0 - raw } else { raw }
  if m % 60 == 0 {
    "UTC" + sign + (m / 60).to_string()
  } else {
    "UTC" + sign + (m / 60).to_string() + ":" + two(m % 60)
  }
}

fn fmt_hours(h : Double) -> String {
  if (h - @math.floor(h)).abs() < 0.001 {
    @demos.fmt_fixed(h, 0)
  } else {
    @demos.fmt_trim(h, 3)
  }
}

fn fmt_plain(v : Double) -> String {
  let r = @math.floor(v + 0.5)
  if (v - r).abs() < 0.0000001 {
    r.to_int().to_string()
  } else {
    @demos.fmt_trim(v, 4)
  }
}

fn accent_style(m : Model) -> @style.Color {
  match @demos.parse_hex(m.set.accent) {
    Some(u) => @style.Color::rgb(
      ((u >> 16) & 0xffU).reinterpret_as_int(),
      ((u >> 8) & 0xffU).reinterpret_as_int(),
      (u & 0xffU).reinterpret_as_int(),
    )
    None => @style.Color::rgb(0x47, 0x72, 0xb3)
  }
}

fn accent_rgba(m : Model) -> @kit.Rgba {
  match @demos.parse_hex(m.set.accent) {
    Some(u) => @demos.rgb(u.reinterpret_as_int())
    None => @demos.rgb(0x4772b3)
  }
}

fn apply_theme_accent(hex : String) -> Unit {
  let u = match @demos.parse_hex(hex) {
    Some(v) => v.reinterpret_as_int()
    None => 0x4772b3
  }
  let c = @demos.rgb(u)
  let keys = [
    "slider.fill",
    "progress_bar.fill",
    "checkbox.background.selected",
    "toggle_button.background.selected",
    "menu.background.selected",
  ]
  for k in keys {
    ignore(@kit.theme_set_color(k, c))
  }
  ignore(@kit.theme_set_color("checkbox.fill", @kit.Rgba::new(1.0, 1.0, 1.0, 1.0)))
}

// ---------------------------------------------------------------------------
// Recursive-descent math expression evaluator (`2*60+30`, `25*60`, `2^8`, `pi`)

fn pow10_int(n : Int) -> Double {
  let mut r = 1.0
  let count = n.clamp(min=0, max=30)
  for i = 0; i < count; i = i + 1 {
    ignore(i)
    r = r * 10.0
  }
  r
}

priv struct ExprParser {
  chars : Array[Char]
  mut pos : Int
}

fn ExprParser::skip_ws(p : ExprParser) -> Unit {
  while p.pos < p.chars.length() {
    let c = p.chars[p.pos].to_int()
    if c == 32 || c == 9 || c == 10 || c == 13 {
      p.pos = p.pos + 1
    } else {
      break
    }
  }
}

fn ExprParser::peek(p : ExprParser) -> Char? {
  p.skip_ws()
  if p.pos < p.chars.length() { Some(p.chars[p.pos]) } else { None }
}

fn ExprParser::eat(p : ExprParser, ch : Char) -> Bool {
  match p.peek() {
    Some(c) if c == ch => {
      p.pos = p.pos + 1
      true
    }
    _ => false
  }
}

fn ExprParser::number(p : ExprParser) -> Double? {
  p.skip_ws()
  let start = p.pos
  let mut mant = 0.0
  let mut any = false
  while p.pos < p.chars.length() {
    let code = p.chars[p.pos].to_int()
    if code >= 48 && code <= 57 {
      mant = mant * 10.0 + (code - 48).to_double()
      any = true
      p.pos = p.pos + 1
    } else {
      break
    }
  }
  let mut frac_n = 0
  if p.pos < p.chars.length() && p.chars[p.pos] == '.' {
    p.pos = p.pos + 1
    while p.pos < p.chars.length() {
      let code = p.chars[p.pos].to_int()
      if code >= 48 && code <= 57 {
        if frac_n < 22 {
          mant = mant * 10.0 + (code - 48).to_double()
          frac_n = frac_n + 1
        }
        any = true
        p.pos = p.pos + 1
      } else {
        break
      }
    }
  }
  if !any {
    p.pos = start
    return None
  }
  let mut v = mant / pow10_int(frac_n)
  if p.pos < p.chars.length() && (p.chars[p.pos] == 'e' || p.chars[p.pos] == 'E') {
    let save = p.pos
    p.pos = p.pos + 1
    let mut eneg = false
    if p.pos < p.chars.length() && (p.chars[p.pos] == '+' || p.chars[p.pos] == '-') {
      eneg = p.chars[p.pos] == '-'
      p.pos = p.pos + 1
    }
    let mut e = 0
    let mut edig = false
    while p.pos < p.chars.length() {
      let code = p.chars[p.pos].to_int()
      if code >= 48 && code <= 57 {
        e = e * 10 + (code - 48)
        if e > 60 { e = 60 }
        edig = true
        p.pos = p.pos + 1
      } else {
        break
      }
    }
    if !edig {
      p.pos = save
    } else {
      let f = pow10_int(e)
      v = if eneg { v / f } else { v * f }
    }
  }
  Some(v)
}

fn ExprParser::primary(p : ExprParser) -> Double? {
  match p.peek() {
    Some('(') => {
      p.pos = p.pos + 1
      let v = p.expr()
      if v is None || !p.eat(')') {
        return None
      }
      v
    }
    Some(c) => {
      if c == 'p' {
        let s = p.pos
        p.pos = p.pos + 1
        if p.pos < p.chars.length() && p.chars[p.pos] == 'i' {
          p.pos = p.pos + 1
          return Some(@math.PI)
        }
        p.pos = s
        return None
      }
      p.number()
    }
    None => None
  }
}

fn ExprParser::power(p : ExprParser) -> Double? {
  let base = match p.primary() {
    Some(v) => v
    None => return None
  }
  if p.eat('^') {
    match p.unary() {
      Some(ex) => Some(@math.pow(base, ex))
      None => None
    }
  } else {
    Some(base)
  }
}

fn ExprParser::unary(p : ExprParser) -> Double? {
  if p.eat('-') {
    match p.unary() {
      Some(v) => Some(0.0 - v)
      None => None
    }
  } else if p.eat('+') {
    p.unary()
  } else {
    p.power()
  }
}

fn ExprParser::term(p : ExprParser) -> Double? {
  let mut acc = match p.unary() {
    Some(v) => v
    None => return None
  }
  while true {
    if p.eat('*') {
      let r = match p.unary() {
        Some(v) => v
        None => return None
      }
      acc = acc * r
    } else if p.eat('/') {
      let r = match p.unary() {
        Some(v) => v
        None => return None
      }
      if r.abs() < 0.000000000001 {
        return None
      }
      acc = acc / r
    } else {
      break
    }
  }
  Some(acc)
}

fn ExprParser::expr(p : ExprParser) -> Double? {
  let mut acc = match p.term() {
    Some(v) => v
    None => return None
  }
  while true {
    if p.eat('+') {
      let r = match p.term() {
        Some(v) => v
        None => return None
      }
      acc = acc + r
    } else if p.eat('-') {
      let r = match p.term() {
        Some(v) => v
        None => return None
      }
      acc = acc - r
    } else {
      break
    }
  }
  Some(acc)
}

fn eval_expr(s : String) -> Double? {
  if s.trim().to_owned().length() == 0 {
    return None
  }
  let p : ExprParser = { chars: s.to_array(), pos: 0 }
  let v = match p.expr() {
    Some(x) => x
    None => return None
  }
  p.skip_ws()
  if p.pos != p.chars.length() {
    return None
  }
  if v != v || v.abs() >= 1000000000000000.0 {
    return None
  }
  Some(v)
}

// ---------------------------------------------------------------------------
// Timer / stopwatch / pomodoro / alarm pure logic

fn timer_run(x : Timer, t : Double) -> Double {
  match x.since {
    Some(s) => x.before + (t - s)
    None => x.before
  }
}

fn timer_left(x : Timer, t : Double) -> Double {
  let l = x.total - timer_run(x, t)
  if l > 0.0 { l } else { 0.0 }
}

fn sw_run(sw : Stopwatch, t : Double) -> Double {
  match sw.since {
    Some(s) => sw.before + (t - s)
    None => sw.before
  }
}

fn pomo_length(p : Pomodoro) -> Double {
  let mins = match p.phase {
    Work => p.work
    Short => p.short
    Long => p.long
  }
  60.0 * mins
}

fn pomo_run(p : Pomodoro, t : Double) -> Double {
  match p.since {
    Some(s) => p.before + (t - s)
    None => p.before
  }
}

fn phase_name(ph : Phase) -> String {
  match ph {
    Work => "Focus"
    Short => "Short break"
    Long => "Long break"
  }
}

fn chime_trigger(m : Model) -> Model {
  let snd = m.set.sound
  if snd >= 3 {
    m
  } else {
    { ..m, chime_count: m.chime_count + 1 }
  }
}

fn pomo_next(m : Model, finished : Bool) -> Model {
  let t = m.now_s
  let p = m.pomo
  let cyc = if p.cycles >= 1 { p.cycles } else { 1 }
  let ph2 = if p.phase == Work {
    let dc = p.done_cycles + 1
    if dc % cyc == 0 { Long } else { Short }
  } else {
    Work
  }
  let p2 = {
    ..p,
    phase: ph2,
    done_cycles: if p.phase == Work { p.done_cycles + 1 } else { p.done_cycles },
    focused: if p.phase == Work && finished { p.focused + pomo_length(p) } else { p.focused },
    before: 0.0,
    since: if p.auto && finished { Some(t) } else { None },
  }
  { ..m, pomo: p2 }
}

fn alarm_day_on(a : Alarm, wd : Int) -> Bool {
  wd >= 0 && wd < a.days.length() && a.days[wd]
}

fn alarm_has_day(a : Alarm) -> Bool {
  let mut any = false
  for d in a.days {
    if d {
      any = true
    }
  }
  any
}

fn next_alarm(m : Model, t : Double) -> (Double, Alarm)? {
  let (sec, day) = local_time(m.base, t, m.set.home)
  let mut best : (Double, Alarm)? = None
  for a in m.alarms {
    if !a.on || !alarm_has_day(a) {
      continue
    }
    let at = (a.hour * 3600 + a.minute * 60).to_double()
    for k = 0; k < 8; k = k + 1 {
      let wd = weekday(day + k)
      let delta = at - sec + 86400.0 * k.to_double()
      if alarm_day_on(a, wd) && delta > 0.0 && !(k == 0 && a.rang == day) {
        let better = match best {
          Some((bd, _)) => delta < bd
          None => true
        }
        if better {
          best = Some((delta, a))
        }
        break
      }
    }
  }
  best
}

fn alarm_days_text(a : Alarm) -> String {
  let mut all = true
  for d in a.days {
    if !d {
      all = false
    }
  }
  if all {
    return "Every day"
  }
  let mut weekdays_all = true
  for i = 0; i < 5; i = i + 1 {
    if !(i < a.days.length() && a.days[i]) {
      weekdays_all = false
    }
  }
  let sat = a.days.length() > 5 && a.days[5]
  let sun = a.days.length() > 6 && a.days[6]
  if weekdays_all && !sat && !sun {
    return "Weekdays"
  }
  if !alarm_has_day(a) {
    return "Never"
  }
  let names = days()
  let mut out = ""
  for i = 0; i < names.length() && i < a.days.length(); i = i + 1 {
    if a.days[i] {
      if out.length() > 0 {
        out = out + " "
      }
      out = out + names[i]
    }
  }
  out
}

fn advance_time(m : Model, t : Double) -> Model {
  let timers = m.timers.copy()
  let mut ended = 0
  let mut last_done = m.last_done
  for i = 0; i < timers.length(); i = i + 1 {
    let x = timers[i]
    if x.since is Some(_) && timer_left(x, t) <= 0.0 {
      timers[i] = { ..x, before: x.total, since: None, done: true }
      ended = ended + 1
      last_done = x.label + " done"
    }
  }
  let mut m2 = { ..m, now_s: t, timers, last_done }
  for i = 0; i < ended; i = i + 1 {
    m2 = chime_trigger(m2)
  }
  if m2.pomo.since is Some(_) && pomo_run(m2.pomo, t) >= pomo_length(m2.pomo) {
    let was = m2.pomo.phase
    m2 = chime_trigger(pomo_next(m2, true))
    m2 = {
      ..m2,
      last_notice: phase_name(was) + " over · next: " + phase_name(m2.pomo.phase),
    }
  }
  let (sec, day) = local_time(m2.base, t, m2.set.home)
  let wall = m2.base + t
  let wd = weekday(day)
  let alarms = m2.alarms.copy()
  let mut ring_id = 0
  let mut rang_any = false
  for i = 0; i < alarms.length(); i = i + 1 {
    let a = alarms[i]
    let due = (a.hour * 3600 + a.minute * 60).to_double()
    let snoozed = match a.snooze_until {
      Some(s) => wall >= s
      None => false
    }
    if (a.on && alarm_day_on(a, wd) && a.rang != day && sec >= due && sec < due + 60.0) || snoozed {
      alarms[i] = { ..a, rang: day, snooze_until: None }
      ring_id = a.id
      rang_any = true
    }
  }
  if rang_any {
    m2 = chime_trigger({ ..m2, alarms, ringing: Some({ id: ring_id, since: t }) })
  } else {
    m2 = { ..m2, alarms }
  }
  m2
}

fn lap_durations(laps : Array[Double]) -> Array[Double] {
  let out : Array[Double] = []
  let mut prev = 0.0
  for end in laps {
    out.push(end - prev)
    prev = end
  }
  out
}

fn lap_best_worst(laps : Array[Double]) -> (Int, Int) {
  let ds = lap_durations(laps)
  if ds.length() < 2 {
    return (-1, -1)
  }
  let mut b = 0
  let mut w = 0
  for i = 1; i < ds.length(); i = i + 1 {
    if ds[i] < ds[b] {
      b = i
    }
    if ds[i] > ds[w] {
      w = i
    }
  }
  (b, w)
}

fn csv_text(sw : Stopwatch) -> String {
  let ds = lap_durations(sw.laps)
  let rows : Array[String] = ["lap,time,total"]
  for i = 0; i < ds.length(); i = i + 1 {
    rows.push((i + 1).to_string() + "," + @demos.fmt_fixed(ds[i], 2) + "," + @demos.fmt_fixed(sw.laps[i], 2))
  }
  let mut out = ""
  for i = 0; i < rows.length(); i = i + 1 {
    if i > 0 {
      out = out + "\n"
    }
    out = out + rows[i]
  }
  out
}

fn snooze_alarm(m : Model, aid : Int) -> Model {
  let wall = m.base + m.now_s
  let alarms = m.alarms.map(fn(a) {
    if a.id == aid { { ..a, snooze_until: Some(wall + 540.0) } } else { a }
  })
  { ..m, alarms, ringing: None }
}

// ---------------------------------------------------------------------------
// Split tree (pure) and serialization

fn split_v(f : Double, a : Split, b : Split) -> Split {
  Branch(true, f, a, b)
}

fn split_h(f : Double, a : Split, b : Split) -> Split {
  Branch(false, f, a, b)
}

fn workspace_tree(ws : Int) -> Split {
  match ws {
    0 => split_v(0.6, Leaf(1), split_h(0.52, Leaf(2), Leaf(3)))
    1 => split_v(0.58, Leaf(1), Leaf(2))
    2 => split_v(0.62, Leaf(1), Leaf(2))
    _ => split_v(0.5, Leaf(1), Leaf(2))
  }
}

fn mk_area(id : Int, ed : String) -> AreaInfo {
  { id, editor: ed, sidebar_hidden: sidebar_hidden_default(ed) }
}

fn workspace_areas(ws : Int) -> Array[AreaInfo] {
  match ws {
    0 => [mk_area(1, "Timers"), mk_area(2, "Stopwatch"), mk_area(3, "Pomodoro")]
    1 => [mk_area(1, "World Clock"), mk_area(2, "Alarms")]
    2 => [mk_area(1, "Pomodoro"), mk_area(2, "Timers")]
    _ => [mk_area(1, "Settings"), mk_area(2, "Alarms")]
  }
}

fn sidebar_hidden_default(ed : String) -> Bool {
  ed == "Stopwatch"
}

fn sidebar_width_for(ed : String) -> Double {
  match ed {
    "World Clock" => 250.0
    "Alarms" => 250.0
    "Stopwatch" => 220.0
    "Pomodoro" => 236.0
    _ => 0.0
  }
}

fn split_to_text(s : Split) -> String {
  match s {
    Leaf(id) => id.to_string()
    Branch(v, f, a, b) => {
      let ax = if v { "v" } else { "h" }
      ax + f.to_string() + "(" + split_to_text(a) + "," + split_to_text(b) + ")"
    }
  }
}

priv struct SplitParser {
  chars : Array[Char]
  mut pos : Int
}

fn SplitParser::skip_ws(p : SplitParser) -> Unit {
  while p.pos < p.chars.length() {
    let c = p.chars[p.pos].to_int()
    if c == 32 || c == 9 || c == 10 || c == 13 {
      p.pos = p.pos + 1
    } else {
      break
    }
  }
}

fn SplitParser::expect(p : SplitParser, ch : Char) -> Bool {
  p.skip_ws()
  if p.pos < p.chars.length() && p.chars[p.pos] == ch {
    p.pos = p.pos + 1
    true
  } else {
    false
  }
}

fn SplitParser::node(p : SplitParser, depth : Int) -> Split? {
  if depth > 64 {
    return None
  }
  p.skip_ws()
  if p.pos >= p.chars.length() {
    return None
  }
  let c = p.chars[p.pos]
  if c == 'v' || c == 'h' {
    p.pos = p.pos + 1
    let start = p.pos
    while p.pos < p.chars.length() {
      let cc = p.chars[p.pos]
      if cc == '(' {
        break
      }
      if !(cc == '.' || cc == '-' || (cc.to_int() >= 48 && cc.to_int() <= 57)) {
        return None
      }
      p.pos = p.pos + 1
    }
    if p.pos >= p.chars.length() || p.chars[p.pos] != '(' || p.pos == start {
      return None
    }
    let sb = StringBuilder()
    for i = start; i < p.pos; i = i + 1 {
      sb.write_char(p.chars[i])
    }
    let f = match eval_expr(sb.to_string()) {
      Some(v) => v
      None => return None
    }
    if !(f > 0.0 && f < 1.0) {
      return None
    }
    if !p.expect('(') {
      return None
    }
    let a = match p.node(depth + 1) {
      Some(x) => x
      None => return None
    }
    if !p.expect(',') {
      return None
    }
    let b = match p.node(depth + 1) {
      Some(x) => x
      None => return None
    }
    if !p.expect(')') {
      return None
    }
    Some(Branch(c == 'v', f, a, b))
  } else {
    let mut id = 0
    let mut any = false
    while p.pos < p.chars.length() {
      let code = p.chars[p.pos].to_int()
      if code >= 48 && code <= 57 {
        id = id * 10 + (code - 48)
        any = true
        p.pos = p.pos + 1
      } else {
        break
      }
    }
    if !any || id <= 0 {
      None
    } else {
      Some(Leaf(id))
    }
  }
}

fn split_from_text(text : String) -> Split? {
  let p : SplitParser = { chars: text.to_array(), pos: 0 }
  let t = match p.node(0) {
    Some(x) => x
    None => return None
  }
  p.skip_ws()
  if p.pos != p.chars.length() {
    return None
  }
  Some(t)
}

fn leaf_ids(s : Split) -> Array[Int] {
  match s {
    Leaf(id) => [id]
    Branch(_, _, a, b) => leaf_ids(a) + leaf_ids(b)
  }
}

fn has_leaf(s : Split, id : Int) -> Bool {
  match s {
    Leaf(x) => x == id
    Branch(_, _, a, b) => has_leaf(a, id) || has_leaf(b, id)
  }
}

fn area_rects_of(s : Split, r : Rect) -> Array[(Int, Rect)] {
  match s {
    Leaf(id) => [(id, r)]
    Branch(v, f, a, b) => {
      if v {
        let w1 = @math.floor(r.w * f)
        let r1 : Rect = { x: r.x, y: r.y, w: w1, h: r.h }
        let r2 : Rect = {
          x: r.x + w1 + SPLIT_GAP,
          y: r.y,
          w: (r.w - w1 - SPLIT_GAP).max(0.0),
          h: r.h,
        }
        area_rects_of(a, r1) + area_rects_of(b, r2)
      } else {
        let h1 = @math.floor(r.h * f)
        let r1 : Rect = { x: r.x, y: r.y, w: r.w, h: h1 }
        let r2 : Rect = {
          x: r.x,
          y: r.y + h1 + SPLIT_GAP,
          w: r.w,
          h: (r.h - h1 - SPLIT_GAP).max(0.0),
        }
        area_rects_of(a, r1) + area_rects_of(b, r2)
      }
    }
  }
}

fn dividers_of(s : Split, r : Rect, path : String) -> Array[DivDrag] {
  match s {
    Leaf(_) => []
    Branch(v, f, a, b) => {
      let line_pos = if v { r.x + @math.floor(r.w * f) } else { r.y + @math.floor(r.h * f) }
      let mut out : Array[DivDrag] = [{ path, vertical: v, rect: r, line_pos }]
      let (r1, r2) = if v {
        let w1 = @math.floor(r.w * f)
        let a1 : Rect = { x: r.x, y: r.y, w: w1, h: r.h }
        let a2 : Rect = { x: r.x + w1 + SPLIT_GAP, y: r.y, w: (r.w - w1 - SPLIT_GAP).max(0.0), h: r.h }
        (a1, a2)
      } else {
        let h1 = @math.floor(r.h * f)
        let a1 : Rect = { x: r.x, y: r.y, w: r.w, h: h1 }
        let a2 : Rect = { x: r.x, y: r.y + h1 + SPLIT_GAP, w: r.w, h: (r.h - h1 - SPLIT_GAP).max(0.0) }
        (a1, a2)
      }
      out = out + dividers_of(a, r1, path + "0") + dividers_of(b, r2, path + "1")
      out
    }
  }
}

fn find_divider(s : Split, r : Rect, target : String) -> DivDrag? {
  for d in dividers_of(s, r, "") {
    if d.path == target {
      return Some(d)
    }
  }
  None
}

fn set_factor_at(s : Split, path : Array[Char], idx : Int, nf : Double) -> Split {
  match s {
    Leaf(id) => Leaf(id)
    Branch(v, f, a, b) => {
      if idx >= path.length() {
        Branch(v, nf.clamp(min=0.15, max=0.85), a, b)
      } else if path[idx] == '0' {
        Branch(v, f, set_factor_at(a, path, idx + 1, nf), b)
      } else {
        Branch(v, f, a, set_factor_at(b, path, idx + 1, nf))
      }
    }
  }
}

fn split_set_factor(s : Split, path : String, nf : Double) -> Split {
  set_factor_at(s, path.to_array(), 0, nf)
}

fn split_leaf_at(s : Split, target : Int, axis_v : Bool, new_id : Int, factor : Double) -> Split {
  match s {
    Leaf(id) =>
      if id == target {
        Branch(axis_v, factor, Leaf(id), Leaf(new_id))
      } else {
        s
      }
    Branch(v, f, a, b) =>
      Branch(v, f, split_leaf_at(a, target, axis_v, new_id, factor), split_leaf_at(b, target, axis_v, new_id, factor))
  }
}

fn remove_leaf_at(s : Split, target : Int) -> (Split, Bool) {
  match s {
    Leaf(id) => if id == target { (Leaf(id), false) } else { (s, false) }
    Branch(v, f, a, b) => {
      match a {
        Leaf(aid) if aid == target => return (b, true)
        _ => ()
      }
      match b {
        Leaf(bid) if bid == target => return (a, true)
        _ => ()
      }
      let (a2, done_a) = remove_leaf_at(a, target)
      if done_a {
        return (Branch(v, f, a2, b), true)
      }
      let (b2, done_b) = remove_leaf_at(b, target)
      if done_b {
        (Branch(v, f, a, b2), true)
      } else {
        (s, false)
      }
    }
  }
}

fn area_info_of(areas : Array[AreaInfo], id : Int) -> AreaInfo? {
  for a in areas {
    if a.id == id {
      return Some(a)
    }
  }
  None
}

fn area_editor(areas : Array[AreaInfo], id : Int) -> String {
  match area_info_of(areas, id) {
    Some(a) => a.editor
    None => "Timers"
  }
}

fn area_sidebar_hidden(areas : Array[AreaInfo], id : Int) -> Bool {
  match area_info_of(areas, id) {
    Some(a) => a.sidebar_hidden
    None => false
  }
}

fn fresh_area_id(areas : Array[AreaInfo]) -> Int {
  let mut mx = 0
  for a in areas {
    if a.id > mx {
      mx = a.id
    }
  }
  mx + 1
}

fn screen_rect() -> Rect {
  { x: 0.0, y: 0.0, w: SCREEN_W, h: SCREEN_H }
}

fn visible_area_rects(m : Model) -> Array[(Int, Rect)] {
  let all = area_rects_of(m.tree, screen_rect())
  if m.focus_area != 0 && has_leaf(m.tree, m.focus_area) {
    match find_rect_of(all, m.focus_area) {
      Some(_) => [(m.focus_area, screen_rect())]
      None => all
    }
  } else if m.max_area != 0 && has_leaf(m.tree, m.max_area) {
    [(m.max_area, screen_rect())]
  } else {
    all
  }
}

fn find_rect_of(pairs : Array[(Int, Rect)], id : Int) -> Rect? {
  for p in pairs {
    if p.0 == id {
      return Some(p.1)
    }
  }
  None
}

priv struct RegionRects {
  header : Rect
  sidebar : Rect
  main : Rect
  show_header : Bool
  show_sidebar : Bool
}

fn region_rects(ar : Rect, ed : String, sidebar_hidden : Bool, in_focus : Bool) -> RegionRects {
  let zero : Rect = { x: ar.x, y: ar.y, w: 0.0, h: 0.0 }
  if in_focus {
    return { header: zero, sidebar: zero, main: ar, show_header: false, show_sidebar: false }
  }
  let hh = HDR_H.min(ar.h).max(0.0)
  let show_header = hh >= HDR_H - 0.5
  let target_sw = sidebar_width_for(ed)
  let sw = target_sw.min(ar.w * 0.5)
  let show_sidebar = target_sw > 0.0 && !sidebar_hidden && ar.w > target_sw + 100.0 && ar.h > HDR_H + 40.0
  let rem_y = ar.y + hh
  let rem_h = (ar.h - hh).max(0.0)
  let side_w = if show_sidebar { sw } else { 0.0 }
  let main : Rect = { x: ar.x, y: rem_y, w: (ar.w - side_w).max(0.0), h: rem_h }
  let header : Rect = if show_header { { x: ar.x, y: ar.y, w: ar.w, h: hh } } else { zero }
  let sidebar : Rect = if show_sidebar {
    { x: ar.x + ar.w - sw, y: rem_y, w: sw, h: rem_h }
  } else {
    zero
  }
  { header, sidebar, main, show_header, show_sidebar }
}

fn save_current_ws(m : Model) -> Model {
  let entry : SavedWs = { ws: m.ws, layout: split_to_text(m.tree), areas: m.areas.copy() }
  let out : Array[SavedWs] = []
  let mut replaced = false
  for e in m.saved {
    if e.ws == m.ws {
      out.push(entry)
      replaced = true
    } else {
      out.push(e)
    }
  }
  if !replaced {
    out.push(entry)
  }
  { ..m, saved: out }
}

fn switch_workspace(m : Model, target_ws : Int) -> Model {
  let n = workspace_names().length()
  let w = ((target_ws % n) + n) % n
  let m1 = save_current_ws({ ..m, focus_area: 0, max_area: 0, open_popup: "", num_edit: "", num_draft: "" })
  let mut layout_str = split_to_text(workspace_tree(w))
  let mut areas = workspace_areas(w)
  for e in m1.saved {
    if e.ws == w {
      layout_str = e.layout
      areas = e.areas.copy()
    }
  }
  let tree = match split_from_text(layout_str) {
    Some(t) => t
    None => workspace_tree(w)
  }
  let ids = leaf_ids(tree)
  let clean_areas : Array[AreaInfo] = []
  for a in areas {
    if has_leaf(tree, a.id) {
      clean_areas.push(a)
    }
  }
  for id in ids {
    if area_info_of(clean_areas, id) is None {
      clean_areas.push(mk_area_keep(id, area_editor(areas, id), area_sidebar_hidden(areas, id)))
    }
  }
  let active = if ids.length() > 0 { ids[0] } else { 1 }
  { ..m1, ws: w, tree, areas: clean_areas, active_area: active, hover_area: 0, focus_input: "" }
}

fn mk_area_keep(id : Int, ed : String, hidden : Bool) -> AreaInfo {
  { id, editor: ed, sidebar_hidden: hidden }
}

// ---------------------------------------------------------------------------
// Numeric field specs and model value application

fn num_spec(key : NumKey) -> NumSpec {
  match key {
    NFormSecs => { min_v: 1.0, max_v: 86400.0, step: 1.0, integer: false, slider: false, w_px: 110.0 }
    NCityOffset(_) => { min_v: -12.0, max_v: 14.0, step: 0.25, integer: false, slider: false, w_px: 90.0 }
    NAlarmHour(_) => { min_v: 0.0, max_v: 23.0, step: 1.0, integer: true, slider: false, w_px: 90.0 }
    NAlarmMinute(_) => { min_v: 0.0, max_v: 59.0, step: 1.0, integer: true, slider: false, w_px: 90.0 }
    NPomoWork => { min_v: 5.0, max_v: 90.0, step: 1.0, integer: true, slider: true, w_px: 140.0 }
    NPomoShort => { min_v: 1.0, max_v: 30.0, step: 1.0, integer: true, slider: true, w_px: 140.0 }
    NPomoLong => { min_v: 5.0, max_v: 60.0, step: 1.0, integer: true, slider: true, w_px: 140.0 }
    NPomoCycles => { min_v: 2.0, max_v: 8.0, step: 1.0, integer: true, slider: true, w_px: 140.0 }
    NPomoGoalMin => { min_v: 10.0, max_v: 600.0, step: 5.0, integer: true, slider: false, w_px: 100.0 }
    NVolume => { min_v: 0.0, max_v: 100.0, step: 1.0, integer: true, slider: true, w_px: 220.0 }
    NSetHome => { min_v: -12.0, max_v: 14.0, step: 0.25, integer: false, slider: false, w_px: 90.0 }
  }
}

fn num_value(m : Model, key : NumKey) -> Double {
  match key {
    NFormSecs => m.form_secs
    NSetHome => m.set.home
    NVolume => m.set.volume
    NCityOffset(cid) => {
      for c in m.cities {
        if c.id == cid {
          return c.offset
        }
      }
      0.0
    }
    NAlarmHour(aid) => {
      for a in m.alarms {
        if a.id == aid {
          return a.hour.to_double()
        }
      }
      0.0
    }
    NAlarmMinute(aid) => {
      for a in m.alarms {
        if a.id == aid {
          return a.minute.to_double()
        }
      }
      0.0
    }
    NPomoWork => m.pomo.work
    NPomoShort => m.pomo.short
    NPomoLong => m.pomo.long
    NPomoCycles => m.pomo.cycles.to_double()
    NPomoGoalMin => m.pomo.goal
  }
}

fn num_text(m : Model, key : NumKey) -> String {
  fmt_plain(num_value(m, key))
}

fn apply_num(m : Model, key : NumKey, raw : Double) -> Model {
  let spec = num_spec(key)
  let mut v = raw.clamp(min=spec.min_v, max=spec.max_v)
  if spec.integer {
    v = @demos.round_int(v).to_double()
  }
  match key {
    NFormSecs => { ..m, form_secs: v }
    NSetHome => { ..m, set: { ..m.set, home: v } }
    NVolume => { ..m, set: { ..m.set, volume: v } }
    NCityOffset(cid) => {
      let cities = m.cities.map(fn(c) { if c.id == cid { { ..c, offset: v } } else { c } })
      { ..m, cities }
    }
    NAlarmHour(aid) => {
      let alarms = m.alarms.map(fn(a) {
        if a.id == aid { { ..a, hour: v.to_int(), rang: -1 } } else { a }
      })
      { ..m, alarms }
    }
    NAlarmMinute(aid) => {
      let alarms = m.alarms.map(fn(a) {
        if a.id == aid { { ..a, minute: v.to_int(), rang: -1 } } else { a }
      })
      { ..m, alarms }
    }
    NPomoWork => { ..m, pomo: { ..m.pomo, work: v } }
    NPomoShort => { ..m, pomo: { ..m.pomo, short: v } }
    NPomoLong => { ..m, pomo: { ..m.pomo, long: v } }
    NPomoCycles => { ..m, pomo: { ..m.pomo, cycles: v.to_int().clamp(min=1, max=64) } }
    NPomoGoalMin => { ..m, pomo: { ..m.pomo, goal: v.max(1.0) } }
  }
}

fn commit_num_draft(m : Model) -> Model {
  if m.num_edit.length() == 0 {
    return m
  }
  match m.editing_key {
    Some(key) => {
      match eval_expr(m.num_draft) {
        Some(v) => {
          let m2 = apply_num(m, key, v)
          { ..m2, num_edit: "", num_draft: "", editing_key: None }
        }
        None => { ..m, num_edit: "", num_draft: "", editing_key: None, last_notice: "Invalid number: " + m.num_draft }
      }
    }
    None => { ..m, num_edit: "", num_draft: "", editing_key: None }
  }
}

// ---------------------------------------------------------------------------
// App initialization and pure state machine

fn init_model() -> Model {
  let cities : Array[City] = [
    { id: 1, name: "Home", offset: 1.0 },
    { id: 2, name: "New York", offset: -5.0 },
    { id: 3, name: "Mumbai", offset: 5.5 },
    { id: 4, name: "Tokyo", offset: 9.0 },
  ]
  let alarms : Array[Alarm] = [
    { id: 5, label: "Wake up", hour: 7, minute: 0, days: [true, true, true, true, true, false, false], on: true, rang: -1, snooze_until: None },
    { id: 6, label: "Stand-up", hour: 9, minute: 30, days: [true, true, true, true, true, false, false], on: true, rang: -1, snooze_until: None },
    { id: 7, label: "Long run", hour: 8, minute: 0, days: [false, false, false, false, false, true, false], on: false, rang: -1, snooze_until: None },
  ]
  let m0 : Model = {
    now_s: @demos.now(),
    cities,
    city_sel: 1,
    alarms,
    alarm_sel: 5,
    timers: [],
    timer_sel: -1,
    form_secs: 300.0,
    form_label: "Tea",
    sw: { before: 0.0, since: None, laps: [] },
    pomo: {
      work: 25.0, short: 5.0, long: 15.0, cycles: 4, auto: true, phase: Work,
      done_cycles: 0, before: 0.0, since: None, focused: 0.0, goal: 120.0,
    },
    set: { sound: 0, volume: 70.0, h24: true, seconds: true, accent: DEFAULT_ACCENT, home: 1.0 },
    next_id: 7,
    base: BASE_TIME,
    ringing: None,
    last_done: "",
    chime_count: 0,
    ws: 0,
    tree: workspace_tree(0),
    areas: workspace_areas(0),
    saved: [],
    focus_area: 0,
    max_area: 0,
    active_area: 1,
    hover_area: 0,
    focus_input: "",
    num_edit: "",
    num_draft: "",
    editing_key: None,
    scrub: None,
    drag_div: None,
    hover_w: "",
    open_popup: "",
    last_notice: "",
    closed_panels: [],
  }
  save_current_ws(m0)
}

fn lower_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

fn target_area_id(m : Model) -> Int {
  if m.hover_area > 0 && has_leaf(m.tree, m.hover_area) {
    m.hover_area
  } else if has_leaf(m.tree, m.active_area) {
    m.active_area
  } else {
    let ids = leaf_ids(m.tree)
    if ids.length() > 0 { ids[0] } else { 1 }
  }
}

fn leave_focus_model(m : Model) -> Model {
  { ..m, focus_area: 0, max_area: 0 }
}

fn add_timer(m : Model) -> Model {
  let id = m.next_id + 1
  let lbl = if m.form_label.trim().to_owned().length() == 0 {
    "Timer " + (m.timers.length() + 1).to_string()
  } else {
    m.form_label
  }
  let t : Timer = { id, label: lbl, total: m.form_secs.max(1.0), before: 0.0, since: Some(m.now_s), done: false }
  { ..m, timers: m.timers + [t], next_id: id, timer_sel: id }
}

fn toggle_timer(m : Model, tid : Int) -> Model {
  let t = m.now_s
  let timers = m.timers.map(fn(x) {
    if x.id != tid {
      x
    } else {
      match x.since {
        Some(s) => { ..x, before: x.before + (t - s), since: None }
        None if x.done => { ..x, before: 0.0, since: Some(t), done: false }
        None => { ..x, since: Some(t) }
      }
    }
  })
  { ..m, timers }
}

fn reset_timer(m : Model, tid : Int) -> Model {
  let timers = m.timers.map(fn(x) {
    if x.id == tid { { ..x, before: 0.0, since: None, done: false } } else { x }
  })
  { ..m, timers }
}

fn sw_toggle(m : Model) -> Model {
  let t = m.now_s
  let sw = match m.sw.since {
    Some(s) => { before: m.sw.before + (t - s), since: None, laps: m.sw.laps }
    None => { ..m.sw, since: Some(t) }
  }
  { ..m, sw }
}

fn sw_lap(m : Model) -> Model {
  match m.sw.since {
    Some(_) => {
      let total = sw_run(m.sw, m.now_s)
      let laps = m.sw.laps + [total]
      { ..m, sw: { ..m.sw, laps } }
    }
    None => m
  }
}

fn sw_reset(m : Model) -> Model {
  { ..m, sw: { before: 0.0, since: None, laps: [] } }
}

fn pomo_toggle(m : Model) -> Model {
  let t = m.now_s
  let p = match m.pomo.since {
    Some(s) => { ..m.pomo, before: m.pomo.before + (t - s), since: None }
    None => { ..m.pomo, since: Some(t) }
  }
  { ..m, pomo: p }
}

fn add_alarm(m : Model) -> Model {
  let (sec, _) = local_time(m.base, m.now_s, m.set.home)
  let mm = ((sec / 60.0).to_int() + 1) % 1440
  let id = m.next_id + 1
  let a : Alarm = {
    id,
    label: "Alarm " + (m.alarms.length() + 1).to_string(),
    hour: mm / 60,
    minute: mm % 60,
    days: [true, true, true, true, true, true, true],
    on: true,
    rang: -1,
    snooze_until: None,
  }
  { ..m, alarms: m.alarms + [a], next_id: id, alarm_sel: id }
}

fn set_sidebar_for(areas : Array[AreaInfo], target : Int, f : (AreaInfo) -> AreaInfo) -> Array[AreaInfo] {
  areas.map(fn(a) { if a.id == target { f(a) } else { a } })
}

fn do_split_area(m : Model, target : Int, vertical : Bool) -> Model {
  if !has_leaf(m.tree, target) {
    return m
  }
  let all = area_rects_of(m.tree, screen_rect())
  let ar = match find_rect_of(all, target) {
    Some(r) => r
    None => return m
  }
  if (vertical && ar.w < 220.0) || (!vertical && ar.h < 170.0) {
    return m
  }
  let new_id = fresh_area_id(m.areas)
  let ed = area_editor(m.areas, target)
  let hid = area_sidebar_hidden(m.areas, target)
  let tree = split_leaf_at(m.tree, target, vertical, new_id, 0.5)
  let areas = m.areas + [mk_area_keep(new_id, ed, hid)]
  save_current_ws({ ..m, tree, areas, active_area: new_id, open_popup: "", focus_input: "" })
}

fn do_join_area(m : Model, target : Int) -> Model {
  let (tree2, ok) = remove_leaf_at(m.tree, target)
  if !ok {
    return m
  }
  let areas = m.areas.filter(fn(a) { a.id != target })
  let ids = leaf_ids(tree2)
  let active = if ids.length() > 0 { ids[0] } else { 1 }
  let fa = if m.focus_area == target { 0 } else { m.focus_area }
  let ma = if m.max_area == target { 0 } else { m.max_area }
  save_current_ws({ ..m, tree: tree2, areas, active_area: active, focus_area: fa, max_area: ma, open_popup: "", focus_input: "" })
}

fn do_set_editor(m : Model, target : Int, ed : String) -> Model {
  if area_info_of(m.areas, target) is None {
    return m
  }
  let areas = set_sidebar_for(m.areas, target, fn(a) { { ..a, editor: ed, sidebar_hidden: sidebar_hidden_default(ed) } })
  let fa = if m.focus_area == target { 0 } else { m.focus_area }
  save_current_ws({ ..m, areas, focus_area: fa, open_popup: "" })
}

fn do_toggle_sidebar(m : Model, target : Int) -> Model {
  if area_info_of(m.areas, target) is None {
    return m
  }
  let ed = area_editor(m.areas, target)
  if sidebar_width_for(ed) <= 0.0 {
    return m
  }
  let areas = set_sidebar_for(m.areas, target, fn(a) { { ..a, sidebar_hidden: !a.sidebar_hidden } })
  save_current_ws({ ..m, areas })
}

fn swap_leaves(s : Split, a : Int, b : Int) -> Split {
  match s {
    Leaf(id) =>
      if id == a {
        Leaf(b)
      } else if id == b {
        Leaf(a)
      } else {
        s
      }
    Branch(v, f, x, y) => Branch(v, f, swap_leaves(x, a, b), swap_leaves(y, a, b))
  }
}

fn do_swap_area(m : Model, target : Int) -> Model {
  let ids = leaf_ids(m.tree)
  if ids.length() < 2 {
    return m
  }
  let mut idx = -1
  for i = 0; i < ids.length(); i = i + 1 {
    if ids[i] == target {
      idx = i
    }
  }
  if idx < 0 {
    return m
  }
  let other = ids[(idx + 1) % ids.length()]
  let tree = swap_leaves(m.tree, target, other)
  save_current_ws({ ..m, tree, open_popup: "" })
}

fn do_toggle_max(m : Model, aid : Int) -> Model {
  if !has_leaf(m.tree, aid) {
    return m
  }
  if m.max_area == aid {
    { ..m, max_area: 0, open_popup: "" }
  } else {
    { ..m, max_area: aid, focus_area: 0, open_popup: "" }
  }
}

fn do_toggle_focus(m : Model, aid : Int) -> Model {
  if !has_leaf(m.tree, aid) {
    return m
  }
  if m.focus_area == aid {
    { ..m, focus_area: 0, open_popup: "" }
  } else {
    { ..m, focus_area: aid, max_area: 0, open_popup: "" }
  }
}

fn end_num_edit_keep(m : Model) -> Model {
  if m.num_edit.length() > 0 {
    commit_num_draft(m)
  } else {
    m
  }
}

priv enum Msg {
  Frame(Double)
  KeyEvent(@common.Keyboard)
  SwitchWs(Int)
  SelectArea(Int)
  HoverArea(Int)
  LeaveArea(Int)
  ToggleSidebar(Int)
  ToggleMax(Int)
  ToggleFocus(Int)
  SplitArea(Int, Bool)
  JoinArea(Int)
  SwapArea(Int)
  SetAreaEditor(Int, String)
  TogglePopup(String)
  ClosePopups
  HoverW(String)
  LeaveW(String)
  FocusInput(String)
  BlurInput(String)
  SelectCity(Int)
  AddCityIdx(Int)
  RemoveCity(Int)
  CityNameEdit(Int, String)
  ToggleH24
  ToggleSeconds
  ToggleAlarmOn(Int)
  ToggleAlarmDay(Int, Int)
  AlarmWeekdays(Int)
  AlarmEveryday(Int)
  SelectAlarm(Int)
  AddAlarm
  DeleteAlarm(Int)
  AlarmLabelEdit(Int, String)
  TimerPreset(Double)
  TimerAdd
  TimerToggle(Int)
  TimerReset(Int)
  TimerRemove(Int)
  TimerSelect(Int)
  PauseAllTimers
  ClearDoneTimers
  FormLabelEdit(String)
  SwToggle
  SwLap
  SwReset
  PomoToggle
  PomoSkip
  PomoReset
  PomoAutoToggle
  SoundSelect(Int)
  TestSound
  SetAccent(String)
  NumDown(NumKey, String, Double, Double)
  NumMove(Double)
  NumUp
  NumWheel(NumKey, Double)
  DividerDown(String)
  DividerMove(Double, Double)
  DividerUp
  MouseReleased
  TogglePanel(String)
  SnoozeAlarm(Int)
  DismissRinging
}

fn handle_key(m : Model, k : @common.Keyboard) -> Model {
  if m.num_edit.length() > 0 {
    let (draft, ed) = @demos.edit_text(m.num_draft, k, 64)
    return match ed {
      @demos.Edit::Typed => { ..m, num_draft: draft }
      @demos.Edit::Submit => commit_num_draft({ ..m, num_draft: draft })
      @demos.Edit::Leave => { ..m, num_edit: "", num_draft: "", editing_key: None }
      @demos.Edit::Ignored => m
    }
  }
  if m.focus_input.length() > 0 {
    return m
  }
  let key = k.key()
  let lk = lower_ascii(key)
  let lc = lower_ascii(k.code())
  let ctrl = k.ctrl_key()
  let alt = k.alt_key()
  let shift = k.shift_key()
  let is_space = lk == "space" || key == " " || lc == "space"
  if ctrl && !shift && is_space {
    let aid = target_area_id(m)
    if m.focus_area == aid || m.max_area == aid {
      return { ..m, focus_area: 0, max_area: 0, open_popup: "" }
    } else if alt {
      return { ..m, focus_area: aid, max_area: 0, open_popup: "" }
    } else {
      return { ..m, max_area: aid, focus_area: 0, open_popup: "" }
    }
  }
  if ctrl && !alt && (lk == "prior" || lk == "pageup" || lc == "prior" || lc == "pageup") {
    return { ..switch_workspace(m, m.ws + workspace_names().length() - 1), open_popup: "" }
  }
  if ctrl && !alt && (lk == "next" || lk == "pagedown" || lc == "next" || lc == "pagedown") {
    return { ..switch_workspace(m, m.ws + 1), open_popup: "" }
  }
  if lk == "escape" || lc == "escape" {
    if m.open_popup.length() > 0 {
      return { ..m, open_popup: "" }
    }
    if m.ringing is Some(_) {
      return { ..m, ringing: None }
    }
    return leave_focus_model(m)
  }
  if !ctrl && !alt && !k.meta_key() {
    if lk == "l" || lc == "l" {
      return sw_lap({ ..m, open_popup: "" })
    }
    if lk == "r" || lc == "r" {
      return sw_reset({ ..m, open_popup: "" })
    }
    if lk == "p" || lc == "p" {
      return pomo_toggle({ ..m, open_popup: "" })
    }
    if lk == "t" || lc == "t" {
      return add_timer({ ..m, open_popup: "", num_edit: "", editing_key: None })
    }
    if is_space {
      return sw_toggle({ ..m, open_popup: "" })
    }
    if lk == "n" || lc == "n" {
      return do_toggle_sidebar(m, target_area_id(m))
    }
  }
  m
}

fn step_model(m : Model, msg : Msg) -> Model {
  let t = match msg {
    Frame(ts) => ts
    _ => @demos.now()
  }
  let m0 = advance_time({ ..m, now_s: t }, t)
  match msg {
    Frame(_) => m0
    KeyEvent(k) => handle_key(m0, k)
    SwitchWs(w) => switch_workspace(m0, w)
    SelectArea(aid) => { ..m0, active_area: aid }
    HoverArea(aid) => { ..m0, hover_area: aid }
    LeaveArea(aid) => if m0.hover_area == aid { { ..m0, hover_area: 0 } } else { m0 }
    ToggleSidebar(aid) => do_toggle_sidebar(end_num_edit_keep(m0), aid)
    ToggleMax(aid) => do_toggle_max(m0, aid)
    ToggleFocus(aid) => do_toggle_focus(m0, aid)
    SplitArea(aid, v) => do_split_area(end_num_edit_keep(m0), aid, v)
    JoinArea(aid) => do_join_area(end_num_edit_keep(m0), aid)
    SwapArea(aid) => do_swap_area(end_num_edit_keep(m0), aid)
    SetAreaEditor(aid, ed) => do_set_editor(m0, aid, ed)
    TogglePopup(key) =>
      if m0.open_popup == key { { ..m0, open_popup: "" } } else { { ..end_num_edit_keep(m0), open_popup: key, focus_input: "" } }
    ClosePopups => { ..end_num_edit_keep(m0), open_popup: "" }
    HoverW(id) => if m0.hover_w != id { { ..m0, hover_w: id } } else { m0 }
    LeaveW(id) => if m0.hover_w == id { { ..m0, hover_w: "" } } else { m0 }
    FocusInput(id) => { ..m0, focus_input: id, open_popup: "" }
    BlurInput(id) => if m0.focus_input == id { { ..m0, focus_input: "" } } else { m0 }
    SelectCity(cid) => { ..m0, city_sel: cid }
    AddCityIdx(k) => {
      let ps = places()
      if k < 0 || k >= ps.length() {
        m0
      } else {
        let id = m0.next_id + 1
        let (name, off) = ps[k]
        { ..m0, cities: m0.cities + [{ id, name, offset: off }], next_id: id, city_sel: id, open_popup: "" }
      }
    }
    RemoveCity(cid) => {
      let cities = m0.cities.filter(fn(c) { c.id != cid })
      let sel = if cities.length() > 0 { cities[0].id } else { -1 }
      { ..m0, cities, city_sel: sel }
    }
    CityNameEdit(cid, s) => {
      let mut found = false
      for c in m0.cities {
        if c.id == cid && c.name != s {
          found = true
        }
      }
      if !found {
        m0
      } else {
        let cities = m0.cities.map(fn(c) { if c.id == cid { { ..c, name: s } } else { c } })
        { ..m0, cities }
      }
    }
    ToggleH24 => { ..m0, set: { ..m0.set, h24: !m0.set.h24 } }
    ToggleSeconds => { ..m0, set: { ..m0.set, seconds: !m0.set.seconds } }
    ToggleAlarmOn(aid) => {
      let alarms = m0.alarms.map(fn(a) { if a.id == aid { { ..a, on: !a.on } } else { a } })
      { ..m0, alarms }
    }
    ToggleAlarmDay(aid, d) => {
      let alarms = m0.alarms.map(fn(a) {
        if a.id == aid && d >= 0 && d < a.days.length() {
          let nd = a.days.copy()
          nd[d] = !nd[d]
          { ..a, days: nd, rang: -1 }
        } else {
          a
        }
      })
      { ..m0, alarms }
    }
    AlarmWeekdays(aid) => {
      let alarms = m0.alarms.map(fn(a) {
        if a.id == aid { { ..a, days: [true, true, true, true, true, false, false] } } else { a }
      })
      { ..m0, alarms }
    }
    AlarmEveryday(aid) => {
      let alarms = m0.alarms.map(fn(a) {
        if a.id == aid { { ..a, days: [true, true, true, true, true, true, true] } } else { a }
      })
      { ..m0, alarms }
    }
    SelectAlarm(aid) => { ..m0, alarm_sel: aid }
    AddAlarm => add_alarm(end_num_edit_keep(m0))
    DeleteAlarm(aid) => {
      let alarms = m0.alarms.filter(fn(a) { a.id != aid })
      let sel = if alarms.length() > 0 { alarms[0].id } else { -1 }
      let ring = match m0.ringing {
        Some(r) if r.id == aid => None
        _ => m0.ringing
      }
      { ..m0, alarms, alarm_sel: sel, ringing: ring }
    }
    AlarmLabelEdit(aid, s) => {
      let mut found = false
      for a in m0.alarms {
        if a.id == aid && a.label != s {
          found = true
        }
      }
      if !found {
        m0
      } else {
        let alarms = m0.alarms.map(fn(a) { if a.id == aid { { ..a, label: s, rang: -1 } } else { a } })
        { ..m0, alarms }
      }
    }
    TimerPreset(secs) => { ..m0, form_secs: secs }
    TimerAdd => add_timer(end_num_edit_keep(m0))
    TimerToggle(tid) => toggle_timer(end_num_edit_keep(m0), tid)
    TimerReset(tid) => reset_timer(end_num_edit_keep(m0), tid)
    TimerRemove(tid) => {
      let timers = m0.timers.filter(fn(x) { x.id != tid })
      { ..m0, timers }
    }
    TimerSelect(tid) => { ..m0, timer_sel: tid }
    PauseAllTimers => {
      let tnow = m0.now_s
      let timers = m0.timers.map(fn(x) {
        match x.since {
          Some(s) => { ..x, before: x.before + (tnow - s), since: None }
          None => x
        }
      })
      { ..m0, timers }
    }
    ClearDoneTimers => {
      let timers = m0.timers.filter(fn(x) { !x.done })
      { ..m0, timers }
    }
    FormLabelEdit(s) => if m0.form_label != s { { ..m0, form_label: s } } else { m0 }
    SwToggle => sw_toggle(m0)
    SwLap => sw_lap(m0)
    SwReset => sw_reset(m0)
    PomoToggle => pomo_toggle(m0)
    PomoSkip => { ..pomo_next(m0, false), open_popup: "" }
    PomoReset => {
      let p = { ..m0.pomo, phase: Work, before: 0.0, since: None, done_cycles: 0 }
      { ..m0, pomo: p }
    }
    PomoAutoToggle => { ..m0, pomo: { ..m0.pomo, auto: !m0.pomo.auto } }
    SoundSelect(k) =>
      if k >= 0 && k < sounds().length() {
        { ..m0, set: { ..m0.set, sound: k }, open_popup: "" }
      } else {
        m0
      }
    TestSound => {
      let m1 = chime_trigger(m0)
      let name = sounds()[m1.set.sound.clamp(min=0, max=3)]
      let notice = if m1.set.sound >= 3 {
        "Chime: Silent"
      } else {
        "Test: " + name + " at " + @demos.fmt_fixed(m1.set.volume, 0) + "%"
      }
      { ..m1, last_notice: notice }
    }
    SetAccent(hex) => { ..m0, set: { ..m0.set, accent: hex }, open_popup: "" }
    NumDown(key, dom_id, x, _w) => {
      let m1 = end_num_edit_keep(m0)
      let cur = num_value(m1, key)
      let spec = num_spec(key)
      {
        ..m1,
        scrub: Some({ key, dom_id, start_x: x, start_val: cur, w_px: spec.w_px, moved: false }),
        open_popup: "",
      }
    }
    NumMove(x) => {
      match m0.scrub {
        Some(s) => {
          let spec = num_spec(s.key)
          let dx = x - s.start_x
          let moved = s.moved || dx.abs() >= 3.0
          if !moved {
            { ..m0, scrub: Some({ ..s, moved }) }
          } else {
            let delta = if spec.slider {
              if s.w_px > 1.0 { dx / s.w_px * (spec.max_v - spec.min_v) } else { 0.0 }
            } else {
              dx / 6.0 * spec.step
            }
            let raw = s.start_val + delta
            let snapped = @math.floor(raw / spec.step + 0.5) * spec.step
            let m2 = apply_num(m0, s.key, snapped)
            { ..m2, scrub: Some({ ..s, moved: true }) }
          }
        }
        None => m0
      }
    }
    NumUp => {
      match m0.scrub {
        Some(s) => {
          let spec = num_spec(s.key)
          let m1 = { ..m0, scrub: None }
          if !s.moved && !spec.slider {
            let txt = num_text(m1, s.key)
            { ..m1, num_edit: s.dom_id, num_draft: txt, editing_key: Some(s.key), focus_input: "" }
          } else {
            m1
          }
        }
        None => m0
      }
    }
    NumWheel(key, dy) => {
      let m1 = end_num_edit_keep(m0)
      let spec = num_spec(key)
      let delta = if dy < 0.0 { spec.step } else if dy > 0.0 { 0.0 - spec.step } else { 0.0 }
      apply_num(m1, key, num_value(m1, key) + delta)
    }
    DividerDown(path) => {
      match find_divider(m0.tree, screen_rect(), path) {
        Some(d) => { ..m0, drag_div: Some(d), open_popup: "" }
        None => m0
      }
    }
    DividerMove(cx, cy) => {
      match m0.drag_div {
        Some(d) => {
          let lx = cx
          let ly = cy - TOP_H
          let f = if d.vertical {
            if d.rect.w > 1.0 { (lx - d.rect.x) / d.rect.w } else { 0.5 }
          } else if d.rect.h > 1.0 {
            (ly - d.rect.y) / d.rect.h
          } else {
            0.5
          }
          let fc = f.clamp(min=0.15, max=0.85)
          { ..m0, tree: split_set_factor(m0.tree, d.path, fc) }
        }
        None => m0
      }
    }
    DividerUp => {
      match m0.drag_div {
        Some(_) => save_current_ws({ ..m0, drag_div: None })
        None => m0
      }
    }
    MouseReleased => {
      if m0.scrub is Some(_) || m0.drag_div is Some(_) {
        let m1 = match m0.scrub {
          Some(_) => end_scrub_only(m0)
          None => m0
        }
        { ..m1, drag_div: None }
      } else {
        m0
      }
    }
    TogglePanel(key) => {
      let has = m0.closed_panels.contains(key)
      let list = if has {
        m0.closed_panels.filter(fn(k) { k != key })
      } else {
        m0.closed_panels + [key]
      }
      { ..m0, closed_panels: list }
    }
    SnoozeAlarm(aid) => snooze_alarm(m0, aid)
    DismissRinging => { ..m0, ringing: None }
  }
}

fn end_scrub_only(m : Model) -> Model {
  { ..m, scrub: None }
}

fn panel_is_open(m : Model, key : String, default_open : Bool) -> Bool {
  let toggled = m.closed_panels.contains(key)
  if default_open { !toggled } else { toggled }
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let m2 = step_model(m, msg)
  if m2.set.accent != m.set.accent {
    let hex = m2.set.accent
    let cmd = @cmd.custom_cmd(fn(_sched) { apply_theme_accent(hex) })
    (m2, cmd)
  } else {
    (m2, @cmd.none)
  }
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(ts : Double) { emit(Frame(ts / 1000.0)) })),
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(KeyEvent(k)) })),
  ])
}
