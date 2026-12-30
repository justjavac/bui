// Intro: a designer's portfolio opening as a terminal inside liquid metal, then
// scrolling into a spring-driven glass product carousel. Port of upstream
// `demos/src/bin/intro.rs` to typed `@style.Style` + `@ui` + `@demos` (no CSS strings).

using @style {type Style}
using @ui {type Html}

const DESIGN_W : Double = 1280.0
const DESIGN_H : Double = 800.0
const PAGE_H : Double = 1660.0
const FRAME_X : Double = 80.0
const FRAME_Y : Double = 110.0
const FRAME_W : Double = 600.0
const FRAME_H : Double = 560.0
const FRAME_R : Double = 28.0
const PANEL : Double = 300.0
const STEP : Double = 300.0
const GAP : Double = 30.0
const ROW_Y : Double = 1060.0
const ADVANCE : Double = 3.5
const SWIPE : Double = 40.0
const DRAG_THRESHOLD : Double = 3.0
const RUN : Double = 0.6 + 4.0 * 0.22 + 0.6
const LEAVE : Double = 1.1
const SPRING_K : Double = 210.0
const SPRING_C : Double = 26.0
const SPRING_M : Double = 1.0

fn mono_family() -> String {
  "JetBrains Mono, Consolas, monospace"
}

fn sans_family() -> String {
  "Inter, Segoe UI, system-ui, sans-serif"
}

fn lines() -> Array[(String, String, String)] {
  [
    ("", "", "Need to install the following packages:"),
    ("", "", "  @maraoki/start@2026.11.26"),
    ("", "", "Ok to proceed? (y) y"),
    ("", "", " "),
    ("✔", "designer", "Northwind · Kestrel Labs · Halcyon"),
    ("✔", "shipped", "Murmur · Tidepool · Lumen · Glyphfall"),
    ("✔", "skills", "motion-kit · shader-lab · type-tools +4"),
    ("✔", "status", "open for app builds & consulting"),
    ("➜", "ready", "maraoki.design"),
  ]
}

priv struct Project {
  name : String
  launched : Bool
  platforms : String
  summary : String
  c1 : @style.Color
  c2 : @style.Color
  mark : String
}

fn hex_c(s : String) -> @style.Color {
  @style.Color::hex(s).unwrap()
}

fn projects() -> Array[Project] {
  [
    {
      name: "Murmur",
      launched: true,
      platforms: "Mac, Windows, iPhone",
      summary: "Talk, and clean text lands in whatever app you're in.",
      c1: hex_c("#ff7a59"),
      c2: hex_c("#ff2d6f"),
      mark: "M",
    },
    {
      name: "Tidepool",
      launched: true,
      platforms: "iPhone, Apple Watch",
      summary: "A calm sleep and feeding log for new parents.",
      c1: hex_c("#5ee0d0"),
      c2: hex_c("#2f7cf6"),
      mark: "T",
    },
    {
      name: "Lumen",
      launched: true,
      platforms: "Web, iPhone",
      summary: "A portfolio network for people who make things with AI.",
      c1: hex_c("#ffd84d"),
      c2: hex_c("#ff8a00"),
      mark: "L",
    },
    {
      name: "Ledgerly",
      launched: false,
      platforms: "Web, self-hosted",
      summary: "Open-source invoicing that matches the paid tools line for line.",
      c1: hex_c("#9be15d"),
      c2: hex_c("#00b386"),
      mark: "£",
    },
    {
      name: "Orbit",
      launched: false,
      platforms: "Mac",
      summary: "A launcher that remembers what you were doing an hour ago.",
      c1: hex_c("#a18cff"),
      c2: hex_c("#5b3df5"),
      mark: "O",
    },
    {
      name: "Reel",
      launched: false,
      platforms: "Mac (Apple Silicon)",
      summary: "A screen recorder that makes product demos look edited.",
      c1: hex_c("#ff6b6b"),
      c2: hex_c("#7a1fa2"),
      mark: "R",
    },
    {
      name: "Remote",
      launched: false,
      platforms: "iPhone, Mac",
      summary: "Your phone as a trackpad, keyboard and presenter clicker.",
      c1: hex_c("#3a3d46"),
      c2: hex_c("#0d0f14"),
      mark: "◐",
    },
    {
      name: "Glyphfall",
      launched: true,
      platforms: "Browser game",
      summary: "A falling-letters word game you can finish on a coffee break.",
      c1: hex_c("#00d2ff"),
      c2: hex_c("#3a47d5"),
      mark: "G",
    },
    {
      name: "Folio",
      launched: false,
      platforms: "Web, CLI",
      summary: "Turn a folder of notes into a printed zine.",
      c1: hex_c("#f7f2e8"),
      c2: hex_c("#d9cbb0"),
      mark: "F",
    },
    {
      name: "Common Ground",
      launched: true,
      platforms: "White paper",
      summary: "An open protocol for sharing design tokens between tools.",
      c1: hex_c("#43e97b"),
      c2: hex_c("#38a1f7"),
      mark: "C",
    },
  ]
}

fn stats() -> Array[(String, Int, String, String, Bool)] {
  [
    ("Years designing products", 12, "", "+", false),
    ("Live projects", 5, "", "", true),
    ("Talks given", 14, "", "", true),
    ("Murmur on launch day", 3, "#", "", false),
  ]
}

// ---- pure motion / schedule helpers -----------------------------------------

/// Rust `f32::round` (half away from zero).
fn round_d(v : Double) -> Double {
  if v >= 0.0 {
    @math.floor(v + 0.5)
  } else {
    @math.ceil(v - 0.5)
  }
}

fn sign_d(v : Double) -> Double {
  if v > 0.0 {
    1.0
  } else if v < 0.0 {
    -1.0
  } else {
    0.0
  }
}

/// Euclidean remainder `x mod m` for `m > 0` (`0 <= result < m`).
fn rem_euclid(x : Double, m : Double) -> Double {
  x - @math.floor(x / m) * m
}

fn line_at(n : Int) -> Double {
  if n < 4 {
    n.to_double() * 0.12
  } else {
    0.6 + (n - 4).to_double() * 0.22
  }
}

/// Seconds after start at which the command has `k` characters typed.
fn typed_at(k : Int) -> Double {
  let mut s = 1.0
  for i = 0; i < k; i = i + 1 {
    let v = @math.sin(i.to_double() * 12.9898) * 43758.547
    let fr = if v >= 0.0 { v - @math.floor(v) } else { v - @math.ceil(v) }
    s = s + (0.045 + 0.07 * fr.abs())
  }
  s
}

#derive(Eq)
priv enum Intro {
  Typing
  Ready(Double)
  Running(Double)
  Leaving(Double)
  Done(Double)
}

fn intro_is_done(i : Intro) -> Bool {
  match i {
    Done(_) => true
    _ => false
  }
}

fn intro_phase_name(i : Intro) -> String {
  match i {
    Typing => "typing"
    Ready(_) => "ready"
    Running(_) => "running"
    Leaving(_) => "leaving"
    Done(_) => "done"
  }
}

fn typed_count(i : Intro, started : Double, t : Double) -> Int {
  match i {
    Typing => {
      let max_k = CMD.length()
      let mut n = 0
      for k = 0; k <= max_k; k = k + 1 {
        if typed_at(k) <= t - started {
          n = k
        } else {
          break
        }
      }
      n
    }
    _ => CMD.length()
  }
}

#derive(Eq)
priv struct Grab {
  from : Double
  start : Double
  held : Bool
}

/// Pointer moved to `at` (window px): `(updated grab, design-px delta or None)`.
fn grab_moved(g : Grab, at : Double, scale : Double) -> (Grab, Double?) {
  let d = (at - g.from) / scale
  let held = g.held || (d.abs() * scale > DRAG_THRESHOLD)
  ( { from: g.from, start: g.start, held }, if held { Some(d) } else { None } )
}

/// Active carousel panel index `0..10` from spring position.
fn active_index(pos : Double) -> Int {
  let r = round_d(pos).to_int()
  let n = projects().length()
  let m = r % n
  if m < 0 {
    m + n
  } else {
    m
  }
}

// ---- closed-form spring (matches kit `BK_spring_eval` / `BK_spring_settle`) ---

/// `(position, velocity)` of spring `(SPRING_K, SPRING_C, SPRING_M)` from `from`
/// to `to` with initial velocity `v0` at `t` seconds (`t >= 0`).
fn spring_eval(
  from : Double,
  to : Double,
  v0 : Double,
  t : Double
) -> (Double, Double) {
  let m = if SPRING_M > 0.0 { SPRING_M } else { 1.0 }
  let k = if SPRING_K > 0.000001 { SPRING_K } else { 0.000001 }
  let w0 = (k / m).sqrt()
  let zeta = SPRING_C / (2.0 * (k * m).sqrt())
  let d0 = from - to
  if zeta < 1.0 {
    let wd = w0 * (1.0 - zeta * zeta).sqrt()
    let e = @math.exp(-zeta * w0 * t)
    let b = (v0 + zeta * w0 * d0) / wd
    let cs = @math.cos(wd * t)
    let sn = @math.sin(wd * t)
    let d = e * (d0 * cs + b * sn)
    let v = e * ((b * wd - zeta * w0 * d0) * cs - (d0 * wd + zeta * w0 * b) * sn)
    (to + d, v)
  } else if zeta == 1.0 {
    let e = @math.exp(-w0 * t)
    let b = v0 + w0 * d0
    (to + e * (d0 + b * t), e * (b - w0 * (d0 + b * t)))
  } else {
    let r = w0 * (zeta * zeta - 1.0).sqrt()
    let r1 = -zeta * w0 + r
    let r2 = -zeta * w0 - r
    let c1 = (v0 - r2 * d0) / (r1 - r2)
    let c2 = d0 - c1
    let e1 = @math.exp(r1 * t)
    let e2 = @math.exp(r2 * t)
    (to + c1 * e1 + c2 * e2, c1 * r1 * e1 + c2 * r2 * e2)
  }
}

priv struct Response {
  kind : Int // 0 under, 1 critical, 2 over
  a : Double
  w : Double
  p : Double
  q : Double
}

fn response_at(r : Response, t : Double) -> Double {
  if r.kind == 0 {
    @math.exp(-r.a * t) * (r.p * @math.cos(r.w * t) + r.q * @math.sin(r.w * t))
  } else if r.kind == 2 {
    0.5 * (r.p + r.q) * @math.exp((r.w - r.a) * t) +
      0.5 * (r.p - r.q) * @math.exp(-(r.a + r.w) * t)
  } else {
    @math.exp(-r.a * t) * (r.p + r.q * t)
  }
}

fn response_derivative(r : Response) -> Response {
  if r.kind == 0 {
    { ..r, p: -r.a * r.p + r.q * r.w, q: -r.a * r.q - r.p * r.w }
  } else if r.kind == 2 {
    { ..r, p: -r.a * r.p + r.q * r.w, q: -r.a * r.q + r.p * r.w }
  } else {
    { ..r, p: -r.a * r.p + r.q, q: -r.a * r.q }
  }
}

fn response_fall(r : Response, th : Double, lo : Double, hi : Double) -> Double {
  let mut a = lo
  let mut b = hi
  for i = 0; i < 40; i = i + 1 {
    let mid = 0.5 * (a + b)
    if response_at(r, mid).abs() > th {
      a = mid
    } else {
      b = mid
    }
  }
  b
}

fn exit_wave(r : Response, th : Double) -> Double {
  let amp = (r.p * r.p + r.q * r.q).sqrt()
  if amp <= th {
    return 0.0
  }
  if r.a < 0.000000001 {
    return 20.0
  }
  let phi = @math.atan2(r.q, r.p)
  let delta = @math.atan2(r.a, r.w)
  let t_lim = @math.ln(amp * @math.cos(delta) / th) / r.a
  let k0 = @math.floor((delta - phi) / @math.PI) + 1.0
  let k1 = if t_lim > 0.0 {
    @math.ceil((r.w * t_lim - phi + delta) / @math.PI) - 1.0
  } else {
    k0 - 1.0
  }
  let mut lo = 0.0
  let mut hi = 0.0
  if k1 >= k0 {
    lo = (phi - delta + k1 * @math.PI) / r.w
    hi = lo + @math.PI / r.w
  } else if r.p.abs() <= th {
    return 0.0
  } else {
    lo = 0.0
    hi = (phi - delta + k0 * @math.PI) / r.w
  }
  if lo >= 20.0 {
    20.0
  } else {
    let h = if hi < 20.0 { hi } else { 20.0 }
    response_fall(r, th, lo, h)
  }
}

fn response_zero(r : Response) -> Double {
  if r.q == 0.0 {
    return -1.0
  }
  if r.kind == 1 {
    return -r.p / r.q
  }
  let rr = -r.p / r.q
  if rr.abs() < 1.0 {
    @math.atanh(rr) / r.w
  } else {
    -1.0
  }
}

fn exit_decay(r : Response, th : Double) -> Double {
  let crit = r.kind == 1
  let k = if crit {
    r.p.abs() + 2.0 * r.q.abs() / (2.718281828459045 * r.a)
  } else {
    r.p.abs() + r.q.abs()
  }
  let rate = if crit { 0.5 * r.a } else { r.a - r.w }
  if k <= th {
    return 0.0
  }
  if rate < 0.000000001 {
    return 20.0
  }
  let up_raw = @math.ln(k / th) / rate
  let up = if up_raw < 20.0 { up_raw } else { 20.0 }
  let d = response_derivative(r)
  let bp1 = response_zero(r)
  let bp2 = response_zero(d)
  let arr : Array[Double] = [0.0]
  if bp1 > 0.0 && bp1 < up {
    arr.push(bp1)
  }
  if bp2 > 0.0 && bp2 < up {
    arr.push(bp2)
  }
  arr.push(up)
  arr.sort_by(fn(a : Double, b : Double) {
    if a < b {
      -1
    } else if a > b {
      1
    } else {
      0
    }
  })
  let mut i = arr.length() - 1
  while i > 0 {
    if response_at(r, arr[i - 1]).abs() > th {
      return response_fall(r, th, arr[i - 1], arr[i])
    }
    i = i - 1
  }
  0.0
}

fn spring_settle(from : Double, to : Double, v0 : Double) -> Double {
  let m = if SPRING_M > 0.0 { SPRING_M } else { 1.0 }
  let w0 = (SPRING_K / m).sqrt()
  let zeta = SPRING_C / (2.0 * (SPRING_K * m).sqrt())
  let d0 = from - to
  let a = zeta * w0
  let w = w0 * (1.0 - zeta * zeta).abs().sqrt()
  let r : Response = if w > 0.000000001 * w0 {
    let kind = if zeta < 1.0 { 0 } else { 2 }
    { kind, a, w, p: d0, q: (v0 + a * d0) / w }
  } else {
    { kind: 1, a, w, p: d0, q: v0 + a * d0 }
  }
  let v = response_derivative(r)
  let granular = (to - from).abs() < 5.0
  let rd = if granular { 0.005 } else { 0.5 }
  let rs = if granular { 0.01 } else { 2.0 }
  let e1 = if r.kind == 0 { exit_wave(r, rd) } else { exit_decay(r, rd) }
  let e2 = if v.kind == 0 { exit_wave(v, rs) } else { exit_decay(v, rs) }
  if e1 > e2 {
    e1
  } else {
    e2
  }
}

/// Carousel spring target after release of a drag with design-px delta `dx`.
fn swipe_release_target(start : Double, dx : Double) -> Double {
  let p0 = round_d(start)
  if dx.abs() > SWIPE {
    let n_raw = @math.ceil(dx.abs() / STEP)
    let n = if n_raw < 3.0 { n_raw } else { 3.0 }
    p0 - sign_d(dx) * n
  } else {
    p0
  }
}

priv struct Fit {
  scale : Double
  w : Double
  h : Double
  ox : Double
}

fn fit_of(win_w : Double, win_h : Double) -> Fit {
  let scale = (win_w / DESIGN_W).min(win_h / DESIGN_H).max(0.1)
  let w = win_w / scale
  let h = win_h / scale
  { scale, w, h, ox: (w - DESIGN_W) / 2.0 }
}

fn max_scroll_for(fit_h : Double) -> Double {
  let m = PAGE_H - fit_h
  if m > 0.0 {
    m
  } else {
    0.0
  }
}

// ---- Model & update ----------------------------------------------------------

#derive(Eq)
priv struct Model {
  started : Double
  intro : Intro
  now_s : Double
  scroll : Double
  shown : Double
  last : Double
  page_grab : Grab?
  page_ly : Double
  page_lt : Double
  page_vel : Double
  pos : Double
  pos_from : Double
  pos_to : Double
  pos_v0 : Double
  pos_vel : Double
  pos_t0 : Double
  pos_dur : Double
  pos_animating : Bool
  grab : Grab?
  hover : Bool
  stepped : Double
  steps : Int
  caption_idx : Int
  caption_t : Double
  wheeled : Double
  just_dragged : Bool
  shift_down : Bool
  win_w : Double
  win_h : Double
}

priv enum Msg {
  Frame
  RunIntro
  SkipIntro
  KeyPressed(String, Bool)
  KeyReleased(String, Bool)
  Resized(Double, Double)
  Wheel(Double)
  ShiftWheel(Double)
  RowDown(Double)
  PageDown(Double)
  MouseMoved(Double, Double)
  PointerUp(Double)
  HoverRow(Bool)
  StepButton(Double)
  PanelClicked(Double)
}

fn init_model() -> Model {
  let t = @demos.now()
  let (w, h) = @demos.size_arg(1280, 800)
  {
    started: t,
    intro: Typing,
    now_s: t,
    scroll: 0.0,
    shown: 0.0,
    last: t,
    page_grab: None,
    page_ly: 0.0,
    page_lt: t,
    page_vel: 0.0,
    pos: 0.0,
    pos_from: 0.0,
    pos_to: 0.0,
    pos_v0: 0.0,
    pos_vel: 0.0,
    pos_t0: t,
    pos_dur: 0.0,
    pos_animating: false,
    grab: None,
    hover: false,
    stepped: t,
    steps: 0,
    caption_idx: 0,
    caption_t: -1.0,
    wheeled: 0.0,
    just_dragged: false,
    shift_down: false,
    win_w: w.to_double(),
    win_h: h.to_double(),
  }
}

/// `(pos, velocity, still_animating)` of the carousel spring at `t`.
fn pos_eval_at(m : Model, t : Double) -> (Double, Double, Bool) {
  if m.pos_animating {
    let el = t - m.pos_t0
    if el >= m.pos_dur {
      let (p, _) = spring_eval(m.pos_from, m.pos_to, m.pos_v0, m.pos_dur)
      (p, 0.0, false)
    } else {
      let (p, v) = spring_eval(m.pos_from, m.pos_to, m.pos_v0, el.max(0.0))
      (p, v, true)
    }
  } else {
    (m.pos, m.pos_vel, false)
  }
}

/// `MotionValue.animate(to, spring)` starting at `t` with velocity handoff.
fn start_spring(m : Model, to : Double, t : Double) -> Model {
  let (p, v, _) = pos_eval_at(m, t)
  let dur = spring_settle(p, to, v)
  {
    ..m,
    pos: p,
    pos_vel: v,
    pos_from: p,
    pos_to: to,
    pos_v0: v,
    pos_t0: t,
    pos_dur: dur,
    pos_animating: dur > 0.0,
    stepped: t,
    steps: m.steps + 1,
  }
}

fn step_by(m : Model, by : Double, t : Double) -> Model {
  let (p, _, _) = pos_eval_at(m, t)
  start_spring(m, round_d(p) + by, t)
}

fn run_intro(m : Model, t : Double) -> Model {
  match m.intro {
    Typing | Ready(_) => { ..m, intro: Running(t) }
    _ => m
  }
}

fn skip_intro(m : Model, t : Double) -> Model {
  match m.intro {
    Leaving(_) | Done(_) => m
    _ => { ..m, intro: Leaving(t) }
  }
}

fn scroll_by(m : Model, dy : Double) -> Model {
  if intro_is_done(m.intro) {
    { ..m, scroll: m.scroll + dy }
  } else {
    m
  }
}

fn spring_pos_at_time(m : Model, s : Double) -> Double {
  if m.pos_animating {
    let el = (s - m.pos_t0).clamp(min=0.0, max=m.pos_dur)
    let (p, _) = spring_eval(m.pos_from, m.pos_to, m.pos_v0, el)
    p
  } else {
    m.pos
  }
}

/// Mirrors the preamble of upstream `render` after any model event or frame.
fn sync_state(m : Model, t : Double) -> Model {
  let (pos, pos_vel, pos_anim) = pos_eval_at(m, t)
  let m1 = { ..m, pos, pos_vel, pos_animating: pos_anim, now_s: t }
  let intro = match m1.intro {
    Typing if typed_at(CMD.length()) <= t - m1.started => Ready(t)
    Running(r) if t - r > RUN => Leaving(t)
    Leaving(l) if t - l > LEAVE => Done(t)
    i => i
  }
  let m2 = { ..m1, intro }
  let active = active_index(m2.pos)
  let (caption_idx, caption_t) = if active != m2.caption_idx {
    let mut cap_t = t
    if t > m2.last {
      let mut lo = m2.last
      let mut hi = t
      for i = 0; i < 24; i = i + 1 {
        ignore(i)
        let mid = 0.5 * (lo + hi)
        if active_index(spring_pos_at_time(m2, mid)) == active {
          hi = mid
        } else {
          lo = mid
        }
      }
      cap_t = hi
    }
    (active, cap_t)
  } else {
    (m2.caption_idx, m2.caption_t)
  }
  let dt_raw = t - m2.last
  let dt = dt_raw.clamp(min=0.0, max=0.1)
  let fit_h = fit_of(m2.win_w, m2.win_h).h
  let max_s = max_scroll_for(fit_h)
  let scroll = m2.scroll.clamp(min=0.0, max=max_s)
  let shown = @demos.approach(m2.shown, scroll, 9.0, dt)
  let m3 = {
    ..m2,
    caption_idx,
    caption_t,
    last: t,
    scroll,
    shown,
  }
  if intro_is_done(m3.intro) && !m3.hover && m3.grab is None &&
    t - m3.stepped > ADVANCE && m3.shown + fit_h > ROW_Y {
    step_by(m3, 1.0, t)
  } else {
    m3
  }
}

fn update_at(m : Model, msg : Msg, t : Double) -> Model {
  let fit = fit_of(m.win_w, m.win_h)
  let m1 = match msg {
    Frame => m
    RunIntro => run_intro(m, t)
    SkipIntro => skip_intro(m, t)
    KeyPressed(key, shift) => {
      let mx = { ..m, shift_down: m.shift_down || shift || key == "Shift" }
      match key {
        "Return" | "KP_Enter" => run_intro(mx, t)
        "Escape" => skip_intro(mx, t)
        "Right" => if intro_is_done(mx.intro) { step_by(mx, 1.0, t) } else { mx }
        "Left" => if intro_is_done(mx.intro) { step_by(mx, -1.0, t) } else { mx }
        "Down" | "Next" | "space" | " " =>
          scroll_by(mx, if key == "Down" { 120.0 } else { 520.0 })
        "Up" | "Prior" =>
          scroll_by(mx, if key == "Up" { -120.0 } else { -520.0 })
        _ => mx
      }
    }
    KeyReleased(key, shift) =>
      { ..m, shift_down: if key == "Shift" { false } else { shift } }
    Resized(w, h) => { ..m, win_w: w, win_h: h }
    Wheel(dy) => scroll_by(m, dy)
    ShiftWheel(dy) =>
      if intro_is_done(m.intro) && t - m.wheeled > 0.22 {
        step_by({ ..m, wheeled: t }, sign_d(dy), t)
      } else {
        m
      }
    RowDown(x) =>
      if intro_is_done(m.intro) {
        let (p, _, _) = pos_eval_at(m, t)
        {
          ..m,
          grab: Some({ from: x, start: p, held: false }),
          page_grab: None,
          just_dragged: false,
        }
      } else {
        m
      }
    PageDown(y) =>
      if intro_is_done(m.intro) {
        {
          ..m,
          page_grab: Some({ from: y, start: m.scroll, held: false }),
          page_ly: y,
          page_lt: t,
          page_vel: 0.0,
          grab: None,
          just_dragged: false,
        }
      } else {
        { ..m, just_dragged: false }
      }
    MouseMoved(x, y) => {
      let mut mm = m
      match m.grab {
        Some(g) => {
          let (g2, dx_opt) = grab_moved(g, x, fit.scale)
          match dx_opt {
            Some(dx) => {
              let np = g2.start - dx / STEP
              mm = {
                ..mm,
                grab: Some(g2),
                pos: np,
                pos_from: np,
                pos_to: np,
                pos_v0: 0.0,
                pos_vel: 0.0,
                pos_animating: false,
                just_dragged: true,
              }
            }
            None => mm = { ..mm, grab: Some(g2) }
          }
        }
        None => ()
      }
      match mm.page_grab {
        Some(pg) => {
          let (pg2, dy_opt) = grab_moved(pg, y, fit.scale)
          match dy_opt {
            Some(dy) => {
              let s0 = pg2.start
              let dtl = t - mm.page_lt
              let denom = if dtl > 0.001 { dtl } else { 0.001 }
              let vel = (mm.page_ly - y) / fit.scale / denom
              mm = {
                ..mm,
                page_grab: Some(pg2),
                page_ly: y,
                page_lt: t,
                page_vel: vel,
                scroll: s0 - dy,
                shown: s0 - dy,
                just_dragged: true,
              }
            }
            None => mm = { ..mm, page_grab: Some(pg2) }
          }
        }
        None => ()
      }
      mm
    }
    PointerUp(x) => {
      let mut mm = m
      match m.grab {
        Some(g) =>
          if g.held {
            let dx = (x - g.from) / fit.scale
            mm = start_spring(mm, swipe_release_target(g.start, dx), t)
          }
        None => ()
      }
      match m.page_grab {
        Some(pg) =>
          if pg.held {
            mm = { ..mm, scroll: mm.scroll + mm.page_vel * 0.3 }
          }
        None => ()
      }
      { ..mm, grab: None, page_grab: None }
    }
    HoverRow(over) => { ..m, hover: over }
    StepButton(by) => step_by(m, by, t)
    PanelClicked(by) =>
      if by != 0.0 && !m.just_dragged {
        step_by(m, by, t)
      } else {
        m
      }
  }
  sync_state(m1, t)
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  (update_at(m, msg, @demos.now()), @cmd.none)
}

fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  let subs : Array[@sub.Sub] = [
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_key_down(
      @cmd.Emit(fn(k : @common.Keyboard) { emit(KeyPressed(k.key(), k.shift_key())) }),
    ),
    @sub.on_key_up(
      @cmd.Emit(fn(k : @common.Keyboard) { emit(KeyReleased(k.key(), k.shift_key())) }),
    ),
    @sub.on_resize(
      @cmd.Emit(fn(v : @common.Viewport) { emit(Resized(v.width, v.height)) }),
    ),
  ]
  if m.grab is Some(_) || m.page_grab is Some(_) {
    subs.push(
      @sub.on_mouse_move(
        @cmd.Emit(fn(mo : @common.Mouse) {
          emit(MouseMoved(mo.client_pos().x, mo.client_pos().y))
        }),
      ),
    )
  }
  @sub.batch(subs)
}

// ---- typed styles (translated from const CSS; lengths scaled by `s` = fit.scale) ----

fn c_page() -> @style.Color {
  @style.Color::rgb(243, 243, 241)
}

fn c_ink() -> @style.Color {
  @style.Color::rgb(17, 18, 20)
}

fn c_muted() -> @style.Color {
  @style.Color::rgb(107, 109, 115)
}

fn c_cover() -> @style.Color {
  @style.Color::rgb(11, 11, 12)
}

fn tr_150() -> Array[@style.Transition] {
  [@style.Transition::new("all", 150, easing=@style.Easing::Ease)]
}

fn rise_kf(s : Double) -> @style.Keyframes {
  @style.Keyframes::new("rise", [
    (0.0, Style::new().opacity(0.0).translate(0.0, 14.0 * s)),
    (1.0, Style::new().opacity(1.0).translate(0.0, 0.0)),
  ])
}

fn rise_anim(s : Double, delay_ms : Int) -> @style.Animation {
  @style.Animation::new(
    rise_kf(s),
    900,
    easing=@style.Easing::CubicBezier(0.25, 1.0, 0.5, 1.0),
    delay_ms=delay_ms,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn item_motion(done : Bool, delay_ms : Int, s : Double) -> Style {
  if done {
    Style::new().animation(rise_anim(s, delay_ms))
  } else {
    Style::new().visible(false)
  }
}

fn blurout_anim(s : Double, duration_ms : Int, delay_ms : Int) -> @style.Animation {
  let kf = @style.Keyframes::new("blurout", [
    (
      0.0,
      Style::new()
        .opacity(1.0)
        .translate(0.0, 0.0)
        .filters([@style.Filter::Blur(0.0)]),
    ),
    (
      1.0,
      Style::new()
        .opacity(0.0)
        .translate(0.0, -6.0 * s)
        .filters([@style.Filter::Blur(6.0 * s)]),
    ),
  ])
  @style.Animation::new(
    kf,
    duration_ms,
    easing=@style.Easing::CubicBezier(0.5, 0.0, 0.75, 0.0),
    delay_ms=delay_ms,
    fill_mode=@style.FillMode::Forwards,
  )
}

fn termin_anim(s : Double) -> @style.Animation {
  let kf = @style.Keyframes::new("termin", [
    (0.0, Style::new().opacity(0.0).translate(0.0, 8.0 * s)),
    (1.0, Style::new().opacity(1.0).translate(0.0, 0.0)),
  ])
  @style.Animation::new(
    kf,
    900,
    easing=@style.Easing::CubicBezier(0.16, 1.0, 0.3, 1.0),
    delay_ms=500,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn hintin_anim(s : Double) -> @style.Animation {
  let kf = @style.Keyframes::new("hintin", [
    (
      0.0,
      Style::new()
        .opacity(0.0)
        .translate(0.0, 12.0 * s)
        .filters([@style.Filter::Blur(6.0 * s)]),
    ),
    (
      1.0,
      Style::new()
        .opacity(1.0)
        .translate(0.0, 0.0)
        .filters([@style.Filter::Blur(0.0)]),
    ),
  ])
  @style.Animation::new(
    kf,
    1100,
    easing=@style.Easing::CubicBezier(0.16, 1.0, 0.3, 1.0),
    delay_ms=150,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn fade_anim() -> @style.Animation {
  let kf = @style.Keyframes::new("fade", [
    (0.0, Style::new().opacity(1.0)),
    (1.0, Style::new().opacity(0.0)),
  ])
  @style.Animation::new(
    kf,
    900,
    easing=@style.Easing::CubicBezier(0.5, 0.0, 0.75, 0.0),
    delay_ms=200,
    fill_mode=@style.FillMode::Forwards,
  )
}

fn breathe_anim() -> @style.Animation {
  let kf = @style.Keyframes::new("breathe", [
    (0.0, Style::new().scale(1.0)),
    (1.0, Style::new().scale(1.04)),
  ])
  @style.Animation::new(
    kf,
    1300,
    easing=@style.Easing::EaseInOut,
    delay_ms=1350,
    iterations=-1.0,
    direction=@style.AnimDirection::Alternate,
  )
}

fn body_style(m : Model) -> Style {
  Style::new()
    .relative()
    .width(m.win_w)
    .height(m.win_h)
    .margin(@style.Edge::all(0.0))
    .overflow(@style.Overflow::Hidden)
    .bg(c_page())
    .color(c_ink())
    .font_family(sans_family())
}

fn ui_style(fit : Fit, s : Double) -> Style {
  Style::new()
    .absolute()
    .left(fit.ox * s)
    .top(0.0)
    .width(DESIGN_W * s)
    .height(fit.h * s)
}

fn headbar_style(shown : Double, s : Double, fit : Fit) -> Style {
  let base = Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(fit.w * s)
    .height(88.0 * s)
    .bg(@style.Color::rgba(243, 243, 241, 0.82))
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=1.0 * s,
        blur=0.0,
        color=@style.Color::rgba(0, 0, 0, 0.06),
      ),
    )
    .opacity(@demos.progress(shown, 0.0, 60.0))
  if shown > 0.0 {
    base.backdrop_filters([@style.Filter::Blur(14.0 * s)])
  } else {
    base
  }
}

fn head_style(fit : Fit, s : Double) -> Style {
  Style::new()
    .absolute()
    .left((80.0 + fit.ox) * s)
    .top(28.0 * s)
    .width(1120.0 * s)
    .height(44.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
}

fn brand_style(done : Bool, s : Double) -> Style {
  Style::new()
    .font_size(15.0 * s)
    .bold()
    .letter_spacing(-0.2 * s)
    .merge(item_motion(done, 0, s))
}

fn nav_style(done : Bool, s : Double) -> Style {
  Style::new()
    .flex_row()
    .gap(4.0 * s)
    .merge(item_motion(done, 100, s))
}

fn nav_item_style(s : Double) -> Style {
  Style::new()
    .height(40.0 * s)
    .padding(@style.Edge::trbl(0.0, 14.0 * s, 0.0, 14.0 * s))
    .flex_row()
    .align(@style.Align::Center)
    .font_size(14.0 * s)
    .color(c_muted())
    .radius(10.0 * s)
    .transition(tr_150())
    .hover(Style::new().color(c_ink()).bg(@style.Color::rgba(0, 0, 0, 0.05)))
}

fn metal_frame_style(left : Double, s : Double) -> Style {
  Style::new()
    .absolute()
    .left(left * s)
    .top(FRAME_Y * s)
    .width(FRAME_W * s)
    .height(FRAME_H * s)
    .radius(FRAME_R * s)
}

fn copy_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(740.0 * s)
    .top(132.0 * s)
    .width(460.0 * s)
}

fn face_style(done : Bool, s : Double) -> Style {
  Style::new()
    .width(64.0 * s)
    .height(64.0 * s)
    .radius(32.0 * s)
    .bg_paint(
      @style.Paint::LinearGradient(140.0, [
        { offset: 0.0, color: hex_c("#ffb48a") },
        { offset: 0.55, color: hex_c("#ff5f7a") },
        { offset: 1.0, color: hex_c("#6f4cff") },
      ]),
    )
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .color(@style.Color::white())
    .bold()
    .font_size(20.0 * s)
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=@style.Color::rgba(0, 0, 0, 0.1),
      ),
      @style.Shadow::new(
        x=0.0,
        y=10.0 * s,
        blur=24.0 * s,
        color=@style.Color::rgba(255, 95, 122, 0.35),
      ),
    ])
    .merge(item_motion(done, 0, s))
}

fn hero_h1_style(done : Bool, s : Double) -> Style {
  Style::new()
    .margin(@style.Edge::trbl(22.0 * s, 0.0, 0.0, 0.0))
    .font_size(46.0 * s)
    .line_height(1.04)
    .bold()
    .letter_spacing(-1.6 * s)
    .color(c_ink())
    .width(460.0 * s)
    .merge(item_motion(done, 50, s))
}

fn hero_p_style(done : Bool, s : Double) -> Style {
  Style::new()
    .margin(@style.Edge::trbl(16.0 * s, 0.0, 0.0, 0.0))
    .font_size(16.0 * s)
    .line_height(1.55)
    .color(c_muted())
    .width(460.0 * s)
    .merge(item_motion(done, 100, s))
}

fn ctas_style(done : Bool, s : Double) -> Style {
  Style::new()
    .margin(@style.Edge::trbl(26.0 * s, 0.0, 0.0, 0.0))
    .flex_row()
    .align(@style.Align::Center)
    .gap(22.0 * s)
    .merge(item_motion(done, 150, s))
}

fn btn_style(s : Double) -> Style {
  Style::new()
    .height(44.0 * s)
    .padding(@style.Edge::trbl(0.0, 20.0 * s, 0.0, 20.0 * s))
    .radius(12.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .font_size(14.0 * s)
    .font_weight(600.0)
    .bg_paint(
      @style.Paint::LinearGradient(155.0, [
        { offset: 0.0, color: hex_c("#fbfbfc") },
        { offset: 0.18, color: hex_c("#b9bcc4") },
        { offset: 0.34, color: hex_c("#f4f5f7") },
        { offset: 0.52, color: hex_c("#858892") },
        { offset: 0.68, color: hex_c("#e6e7eb") },
        { offset: 0.84, color: hex_c("#a3a6ae") },
        { offset: 1.0, color: hex_c("#f7f7f9") },
      ]),
    )
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=@style.Color::rgba(0, 0, 0, 0.12),
      ),
      @style.Shadow::new(
        x=0.0,
        y=6.0 * s,
        blur=18.0 * s,
        color=@style.Color::rgba(0, 0, 0, 0.12),
      ),
      @style.Shadow::new(
        x=0.0,
        y=1.0 * s,
        blur=0.0,
        color=@style.Color::rgba(255, 255, 255, 0.8),
        inset=true,
      ),
    ])
    .transition(tr_150())
    .hover(
      Style::new().shadows([
        @style.Shadow::new(
          x=0.0,
          y=0.0,
          blur=0.0,
          spread=1.0 * s,
          color=@style.Color::rgba(0, 0, 0, 0.16),
        ),
        @style.Shadow::new(
          x=0.0,
          y=10.0 * s,
          blur=26.0 * s,
          color=@style.Color::rgba(0, 0, 0, 0.18),
        ),
        @style.Shadow::new(
          x=0.0,
          y=1.0 * s,
          blur=0.0,
          color=@style.Color::rgba(255, 255, 255, 0.8),
          inset=true,
        ),
      ]),
    )
    .active(Style::new().scale(0.96))
}

fn more_style(s : Double) -> Style {
  Style::new()
    .height(44.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .font_size(14.0 * s)
    .color(c_muted())
    .transition(tr_150())
    .hover(Style::new().color(c_ink()))
}

fn stats_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(740.0 * s)
    .top(520.0 * s)
    .width(460.0 * s)
}

fn stat_style(done : Bool, k : Int, s : Double) -> Style {
  let b = @style.Border::new(0.0, @style.Color::rgba(0, 0, 0, 0.07))
  Style::new()
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .align(@style.Align::Center)
    .padding(@style.Edge::trbl(7.0 * s, 0.0, 7.0 * s, 0.0))
    .font_size(14.0 * s)
    .border({ ..b, width: @style.Edge::trbl(0.0, 0.0, 1.0 * s, 0.0) })
    .merge(item_motion(done, (4 + k) * 50, s))
}

fn cover_style(leaving : Bool, fit : Fit, s : Double) -> Style {
  let base = Style::new()
    .absolute()
    .left(-fit.ox * s)
    .top(0.0)
    .width(fit.w * s)
    .height(fit.h * s)
    .bg(c_cover())
  if leaving {
    base.animation(fade_anim())
  } else {
    base
  }
}

fn term_box_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left((FRAME_X + 56.0) * s)
    .top((FRAME_Y + 56.0) * s)
    .width((FRAME_W - 112.0) * s)
    .height((FRAME_H - 112.0) * s)
}

fn term_text_style(leaving : Bool, s : Double) -> Style {
  let base = Style::new()
    .color(@style.Color::white())
    .mix_blend_mode(@style.MixBlendMode::Difference)
    .font_size(14.0 * s)
    .line_height(1.7)
    .white_space(@style.WhiteSpace::PreWrap)
    .font_family(mono_family())
    .width((FRAME_W - 112.0) * s)
  if leaving {
    base.animation(blurout_anim(s, 280, 0))
  } else {
    base.animation(termin_anim(s))
  }
}

fn dot_style(s : Double) -> Style {
  Style::new()
    .block()
    .width(8.0 * s)
    .height(8.0 * s)
    .radius(4.0 * s)
    .bg(@style.Color::rgba(255, 255, 255, 0.4))
    .shrink(0.0)
}

fn caret_style(on : Bool, s : Double) -> Style {
  Style::new()
    .block()
    .width(8.0 * s)
    .height(16.0 * s)
    .margin(@style.Edge::trbl(3.0 * s, 0.0, 0.0, 1.0 * s))
    .bg(@style.Color::white())
    .opacity(if on { 1.0 } else { 0.0 })
    .shrink(0.0)
}

fn line_box_style(s : Double) -> Style {
  Style::new()
    .height(23.8 * s)
    .min_height(23.8 * s)
    .white_space(@style.WhiteSpace::PreWrap)
}

fn lab_style(s : Double) -> Style {
  Style::new()
    .width(84.0 * s)
    .opacity(0.6)
    .shrink(0.0)
}

fn hint_style(leaving : Bool, s : Double) -> Style {
  let base = Style::new()
    .absolute()
    .left(0.0)
    .bottom(0.0)
    .width_dim(@style.Dim::pct(100.0))
    .height(48.0 * s)
    .radius(13.0 * s)
    .padding(@style.Edge::trbl(0.0, 8.0 * s, 0.0, 16.0 * s))
    .border_box()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
    .bg(@style.Color::rgba(255, 255, 255, 0.82))
    .backdrop_filters([@style.Filter::Blur(12.0 * s)])
    .font_size(13.0 * s)
    .color(c_muted())
  if leaving {
    base.animation(blurout_anim(s, 250, 40))
  } else {
    base.animation(hintin_anim(s))
  }
}

fn kbd_style(s : Double) -> Style {
  Style::new()
    .margin(@style.Edge::trbl(0.0, 6.0 * s, 0.0, 6.0 * s))
    .padding(@style.Edge::trbl(3.0 * s, 8.0 * s, 3.0 * s, 8.0 * s))
    .radius(6.0 * s)
    .bg(@style.Color::rgb(232, 232, 230))
    .color(c_ink())
    .font_family(mono_family())
    .font_size(12.0 * s)
}

fn run_style(s : Double) -> Style {
  Style::new()
    .height(34.0 * s)
    .padding(@style.Edge::trbl(0.0, 14.0 * s, 0.0, 14.0 * s))
    .radius(8.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .gap(8.0 * s)
    .bg(c_ink())
    .color(@style.Color::white())
    .font_size(13.0 * s)
    .font_weight(600.0)
    .animation(breathe_anim())
    .active(Style::new().scale(0.96))
}

fn skip_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .right(24.0 * s)
    .bottom(20.0 * s)
    .height(40.0 * s)
    .padding(@style.Edge::trbl(0.0, 14.0 * s, 0.0, 14.0 * s))
    .flex_row()
    .align(@style.Align::Center)
    .font_size(12.0 * s)
    .color(@style.Color::rgba(255, 255, 255, 0.45))
    .transition(tr_150())
    .hover(Style::new().color(@style.Color::rgba(255, 255, 255, 0.85)))
}

fn panel_style(x : Double, sc : Double, op : Double, s : Double) -> Style {
  let box = 300.0 * sc * s
  Style::new()
    .absolute()
    .left((x + 150.0 * (1.0 - sc)) * s)
    .top((40.0 + 150.0 * (1.0 - sc)) * s)
    .width(box)
    .height(box)
    .radius(68.0 * sc * s)
    .opacity(op)
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=30.0 * sc * s,
        blur=60.0 * sc * s,
        color=@style.Color::rgba(20, 20, 30, 0.16),
      ),
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * sc * s,
        color=@style.Color::rgba(0, 0, 0, 0.06),
      ),
    ])
}

fn panel_art_style(c1 : @style.Color, c2 : @style.Color, sc : Double, op : Double, s : Double) -> Style {
  let box = 300.0 * sc * s
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(box)
    .height(box)
    .radius(68.0 * sc * s)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .bg_paint(
      @style.Paint::LinearGradient(145.0, [
        { offset: 0.0, color: c1 },
        { offset: 1.0, color: c2 },
      ]),
    )
    .opacity(op)
    .pointer_events(false)
}

fn panel_mark_style(sc : Double, op : Double, s : Double) -> Style {
  Style::new()
    .width(150.0 * sc * s)
    .height(150.0 * sc * s)
    .radius(44.0 * sc * s)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_size(84.0 * sc * s)
    .font_weight(800.0)
    .color(@style.Color::white())
    .letter_spacing(-3.0 * sc * s)
    .bg(@style.Color::rgba(255, 255, 255, 0.16))
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=1.0 * sc * s,
        blur=0.0,
        color=@style.Color::rgba(255, 255, 255, 0.55),
        inset=true,
      ),
      @style.Shadow::new(
        x=0.0,
        y=12.0 * sc * s,
        blur=30.0 * sc * s,
        color=@style.Color::rgba(0, 0, 0, 0.18),
      ),
    ])
    .opacity(op)
    .pointer_events(false)
}

fn panel_sheen_style(sc : Double, op : Double, s : Double) -> Style {
  let box = 300.0 * sc * s
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(box)
    .height(box)
    .radius(68.0 * sc * s)
    .bg_paint(
      @style.Paint::LinearGradient(170.0, [
        { offset: 0.0, color: @style.Color::rgba(255, 255, 255, 0.5) },
        { offset: 0.55, color: @style.Color::rgba(255, 255, 255, 0.0) },
      ]),
    )
    .opacity(op)
    .pointer_events(false)
}

fn panel_rim_style(sc : Double, op : Double, s : Double) -> Style {
  let box = 300.0 * sc * s
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(box)
    .height(box)
    .radius(68.0 * sc * s)
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=1.0 * sc * s,
        blur=1.0 * sc * s,
        color=@style.Color::rgba(255, 255, 255, 0.7),
        inset=true,
      ),
      @style.Shadow::new(
        x=0.0,
        y=-10.0 * sc * s,
        blur=30.0 * sc * s,
        color=@style.Color::rgba(0, 0, 0, 0.18),
        inset=true,
      ),
    ])
    .opacity(op)
    .pointer_events(false)
}

fn panel_veil_style(veil_op : Double, op : Double, sc : Double, s : Double) -> Style {
  let box = 300.0 * sc * s
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(box)
    .height(box)
    .radius(68.0 * sc * s)
    .bg(c_page())
    .opacity(veil_op * op)
    .pointer_events(false)
}

// ---- view -------------------------------------------------------------------

fn metal_floats(started : Double, r : Double) -> (@demos.RectF) -> Array[Double] {
  fn(b) {
    let t = @demos.now()
    let ap = @demos.expo_out(@demos.progress(t - started, 0.0, 1.4))
    [t, ap, r, b.w]
  }
}

fn hero_view(m : Model, s : Double, fx : @demos.Fx) -> Html {
  let done = intro_is_done(m.intro)
  let d_done = match m.intro {
    Done(d) => d
    _ => 0.0
  }
  let t = m.now_s
  let started = m.started
  let frame = fx.canvas(
    "metal-hero",
    metal_floats(started, FRAME_R),
    style=metal_frame_style(FRAME_X, s),
  )
  let copy = @html.div(style=copy_style(s), [
    @html.div(style=face_style(done, s), "MO"),
    @html.h1(style=hero_h1_style(done, s), "Hello, I'm Mara. I design and build apps."),
    @html.p(
      style=hero_p_style(done, s),
      "Fourteen years leading product design for studios and startups. Founder of Murmur and Tidepool; speaker at a few conferences you've probably skipped.",
    ),
    @html.div(style=ctas_style(done, s), [
      @html.div(id="contact", style=btn_style(s), "Contact"),
      @html.div(style=more_style(s), "See the work →"),
    ]),
  ])
  let stat_rows : Array[Html] = []
  let st = stats()
  for k = 0; k < st.length(); k = k + 1 {
    let (label, n, prefix, suffix, pad) = st[k]
    let u = @demos.progress(t - d_done - 0.2 - k.to_double() * 0.05, 0.0, 1.4)
    let cnt = if done {
      round_d(n.to_double() * @demos.ease_out(u)).to_int()
    } else {
      0
    }
    let v = if pad {
      prefix + @demos.fmt_int_pad(cnt, 2) + suffix
    } else {
      prefix + cnt.to_string() + suffix
    }
    stat_rows.push(
      @html.div(style=stat_style(done, k, s), [
        @html.span(style=Style::new().color(c_muted()), label),
        @html.b(style=Style::new().font_weight(600.0), v),
      ]),
    )
  }
  let stats_box = @html.div(style=stats_style(s), stat_rows)
  let drift = m.shown * 0.25
  @html.div(
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(drift * s)
      .width(DESIGN_W * s)
      .height(780.0 * s),
    [frame, copy, stats_box],
  )
}

fn apply_swap(
  st : Style,
  t : Double,
  cap_t : Double,
  delay : Double,
  s : Double
) -> Style {
  let k = @demos.expo_out(@demos.progress(t - cap_t - delay, 0.0, 0.3))
  if k >= 1.0 {
    st
  } else {
    st.opacity(k).translate(0.0, 5.0 * (1.0 - k) * s)
  }
}

fn projects_view(m : Model, fit : Fit, s : Double, emit : @cmd.Emit[Msg], fx : @demos.Fx) -> Html {
  let reveal = fn(d : Html, y : Double) -> Html {
    let k = @demos.ease_out(@demos.progress(m.shown + fit.h - y, 0.0, 220.0))
    let st = Style::new()
      .absolute()
      .left(0.0)
      .top(y * s)
      .width(DESIGN_W * s)
      .flex_row()
      .justify(@style.Justify::Center)
      .align(@style.Align::Start)
    let st2 = if k < 1.0 {
      st.opacity(k).translate(0.0, 30.0 * (1.0 - k) * s)
    } else {
      st
    }
    @html.div(style=st2, [d])
  }
  let icon = fx.canvas(
    "metal-icon",
    fn(b) { [@demos.now(), 1.0, 24.0, b.w] },
    style=Style::new().width(96.0 * s).height(96.0 * s).radius(24.0 * s).shrink(0.0),
  )
  let pill = @html.div(
    style=Style::new()
      .flex_row()
      .align(@style.Align::Center)
      .gap(8.0 * s)
      .font_size(14.0 * s)
      .color(@style.Color::rgb(59, 61, 66)),
    [
      @html.b(
        style=Style::new()
          .padding(@style.Edge::trbl(3.0 * s, 8.0 * s, 3.0 * s, 8.0 * s))
          .radius(12.0 * s)
          .bg(@style.Color::rgb(228, 228, 225))
          .font_weight(500.0),
        "01",
      ),
      @html.span("Launched & building"),
    ],
  )
  let lead = @html.div(
    style=Style::new()
      .font_size(34.0 * s)
      .bold()
      .letter_spacing(-1.0 * s)
      .text_align(@style.TextAlign::Center),
    "I build my own products, end to end.",
  )
  let sub = @html.div(
    style=Style::new()
      .font_size(15.0 * s)
      .color(c_muted())
      .text_align(@style.TextAlign::Center),
    "5 are live on the App Store and the web, 5 more are in the works.",
  )

  let pos = m.pos
  let n = 10.0
  let near : Array[(Double, Int)] = []
  for i = 0; i < 10; i = i + 1 {
    let d = rem_euclid(i.to_double() - pos + n * 0.5, n) - n * 0.5
    near.push((d, i))
  }
  for a = 0; a < near.length(); a = a + 1 {
    for b = a + 1; b < near.length(); b = b + 1 {
      if near[b].0.abs() > near[a].0.abs() {
        let tmp = near[a]
        near[a] = near[b]
        near[b] = tmp
      }
    }
  }
  let proj = projects()
  let panels : Array[Html] = []
  for idx = 0; idx < near.length(); idx = idx + 1 {
    let (d, i) = near[idx]
    let a = d.abs()
    if a <= 3.5 {
      let pr = proj[i]
      let a_clamp = if a < 3.0 { a } else { 3.0 }
      let sc = 1.0 - a_clamp * 0.17
      let x = 640.0 + sign_d(d) * (PANEL * (a - 0.085 * a * a) + GAP * a) - PANEL / 2.0
      let op = (1.0 - a * 0.26).max(0.0)
      let by = round_d(d)
      let veil_op = if a > 0.05 { a_clamp * 0.2 } else { 0.0 }
      let p_attrs = @html.Attrs::build()
        .set_bool("pointer_capture", true)
        .on_click(fn(_ev) { emit(PanelClicked(by)) })
      panels.push(
        @html.div(
          id="p-" + pr.name,
          style=panel_style(x, sc, op, s),
          attrs=p_attrs,
          [
            @html.div(
              style=panel_art_style(pr.c1, pr.c2, sc, op, s),
              [@html.div(style=panel_mark_style(sc, op, s), pr.mark)],
            ),
            @html.div(style=panel_sheen_style(sc, op, s), ""),
            @html.div(style=panel_rim_style(sc, op, s), ""),
            @html.div(style=panel_veil_style(veil_op, op, sc, s), ""),
          ],
        ),
      )
    }
  }
  let row_attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(mo : @common.Mouse) { emit(RowDown(mo.client_pos().x)) }))
    .on_mouse("mouseup", @cmd.Emit(fn(mo : @common.Mouse) { emit(PointerUp(mo.client_pos().x)) }))
    .on_wheel(fn(ev) {
      match ev {
        @html.ScrollData(sc) =>
          if m.shift_down {
            emit(ShiftWheel(sc.offset_pos().y))
          } else {
            emit(Wheel(sc.offset_pos().y))
          }
        _ => @cmd.none
      }
    })
    .on_mouseenter(fn(_ev) { emit(HoverRow(true)) })
    .on_mouseleave(fn(_ev) { emit(HoverRow(false)) })
    .stop_propagation()
  let row = @html.div(
    id="row",
    style=Style::new().relative().width(1280.0 * s).height(380.0 * s),
    attrs=row_attrs,
    panels,
  )

  let active = m.caption_idx
  let cur = proj[active]
  let h3_base = Style::new()
    .margin(@style.Edge::all(0.0))
    .font_size(26.0 * s)
    .bold()
    .letter_spacing(-0.6 * s)
    .color(c_ink())
    .width(800.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .text_align(@style.TextAlign::Center)
  let title = apply_swap(h3_base, m.now_s, m.caption_t, 0.0, s)
  let badge_slot = if !cur.launched {
    @html.span(
      style=Style::new()
        .margin(@style.Edge::trbl(0.0, 0.0, 4.0 * s, 10.0 * s))
        .padding(@style.Edge::trbl(3.0 * s, 9.0 * s, 3.0 * s, 9.0 * s))
        .radius(10.0 * s)
        .bg(@style.Color::rgb(255, 241, 199))
        .color(@style.Color::rgb(138, 90, 0))
        .font_size(12.0 * s)
        .font_weight(600.0)
        .letter_spacing(0.0),
      "building",
    )
  } else {
    @html.nothing
  }
  let title_box = @html.h3(style=title, [
    @html.span(cur.name),
    badge_slot,
  ])
  let p_base = Style::new()
    .margin(@style.Edge::trbl(8.0 * s, 0.0, 0.0, 0.0))
    .width(720.0 * s)
    .font_size(15.0 * s)
    .line_height(1.5)
    .color(c_muted())
    .flex_row()
    .justify(@style.Justify::Center)
  let p_swap = apply_swap(p_base, m.now_s, m.caption_t, 0.04, s)
  let p_box = @html.p(style=p_swap, cur.summary + " · " + cur.platforms)
  let caption = @html.div(
    style=Style::new().width(800.0 * s).flex_col().align(@style.Align::Center),
    [title_box, p_box],
  )

  let arrow_style = Style::new()
    .width(44.0 * s)
    .height(44.0 * s)
    .radius(22.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .bg(@style.Color::white())
    .font_size(18.0 * s)
    .color(c_ink())
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=@style.Color::rgba(0, 0, 0, 0.08),
      ),
      @style.Shadow::new(
        x=0.0,
        y=4.0 * s,
        blur=12.0 * s,
        color=@style.Color::rgba(0, 0, 0, 0.06),
      ),
    ])
    .transition(tr_150())
    .hover(
      Style::new().shadows([
        @style.Shadow::new(
          x=0.0,
          y=0.0,
          blur=0.0,
          spread=1.0 * s,
          color=@style.Color::rgba(0, 0, 0, 0.14),
        ),
        @style.Shadow::new(
          x=0.0,
          y=8.0 * s,
          blur=20.0 * s,
          color=@style.Color::rgba(0, 0, 0, 0.1),
        ),
      ]),
    )
    .active(Style::new().scale(0.96))
  let ctl = @html.div(
    style=Style::new()
      .width(400.0 * s)
      .flex_row()
      .align(@style.Align::Center)
      .justify(@style.Justify::Center)
      .gap(18.0 * s),
    [
      @html.div(
        id="prev",
        style=arrow_style,
        on_click=emit(StepButton(-1.0)),
        "←",
      ),
      @html.div(
        style=Style::new()
          .width(70.0 * s)
          .flex_row()
          .justify(@style.Justify::Center)
          .font_size(14.0 * s)
          .color(c_muted()),
        (active + 1).to_string() + " / " + proj.length().to_string(),
      ),
      @html.div(
        id="next",
        style=arrow_style,
        on_click=emit(StepButton(1.0)),
        "→",
      ),
    ],
  )

  @html.div(
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(DESIGN_W * s)
      .height(PAGE_H * s),
    [
      reveal(@html.div([icon]), 770.0),
      reveal(pill, 890.0),
      reveal(lead, 936.0),
      reveal(sub, 986.0),
      reveal(row, ROW_Y - 40.0),
      reveal(caption, ROW_Y + 380.0),
      reveal(ctl, ROW_Y + 486.0),
    ],
  )
}

fn strip_leading_spaces(s : String) -> (Int, String) {
  let chars = s.to_array()
  let mut n = 0
  while n < chars.length() && chars[n] == ' ' {
    n = n + 1
  }
  let sb = StringBuilder()
  for i = n; i < chars.length(); i = i + 1 {
    sb.write_char(chars[i])
  }
  (n, sb.to_string())
}

fn terminal_view(m : Model, s : Double, emit : @cmd.Emit[Msg]) -> Html {
  let t = m.now_s
  let leaving = match m.intro {
    Leaving(_) => true
    _ => false
  }
  let space_w = @kit.text_measure(" ", family=mono_family(), size=14.0 * s)
  let typed = typed_count(m.intro, m.started, t)
  let out_lines : Array[Html] = []
  match m.intro {
    Running(r) | Leaving(r) => {
      let since = if leaving { 1000000.0 } else { t - r }
      let all = lines()
      for n = 0; n < all.length(); n = n + 1 {
        let (mark, lab, text) = all[n]
        if line_at(n) <= since {
          if mark == "" {
            let (lead_n, body) = strip_leading_spaces(text)
            out_lines.push(
              @html.div(
                style=line_box_style(s).opacity(0.6).flex_row(),
                [
                  @html.span(
                    style=Style::new().margin(
                      @style.Edge::trbl(0.0, 0.0, 0.0, lead_n.to_double() * space_w),
                    ),
                    body,
                  ),
                ],
              ),
            )
          } else {
            out_lines.push(
              @html.div(
                style=line_box_style(s).flex_row().align(@style.Align::Center),
                [
                  @html.span(
                    style=Style::new()
                      .shrink(0.0)
                      .margin(@style.Edge::trbl(0.0, space_w, 0.0, 0.0)),
                    mark,
                  ),
                  @html.span(style=lab_style(s), lab),
                  @html.span(text),
                ],
              ),
            )
          }
        }
      }
    }
    _ => ()
  }
  let running_now = match m.intro {
    Running(_) => true
    _ => false
  }
  let caret_on = (t - @math.floor(t)) < 0.5
  let caret_slot = if leaving || running_now {
    @html.nothing
  } else {
    @html.span(style=caret_style(caret_on, s), "")
  }
  let text = @html.div(id="term", style=term_text_style(leaving, s), [
    @html.div(
      style=Style::new()
        .flex_row()
        .gap(8.0 * s)
        .margin(@style.Edge::trbl(0.0, 0.0, 16.0 * s, 0.0)),
      [
        @html.i(style=dot_style(s), ""),
        @html.i(style=dot_style(s), ""),
        @html.i(style=dot_style(s), ""),
      ],
    ),
    @html.div(style=Style::new().opacity(0.6), "mara@oki ~ zsh"),
    @html.div(
      style=Style::new()
        .margin(@style.Edge::trbl(8.0 * s, 0.0, 0.0, 0.0))
        .flex_row()
        .align(@style.Align::Center),
      [
        @html.span(style=Style::new().opacity(0.5), "~ $"),
        @html.span(
          style=Style::new().margin(@style.Edge::trbl(0.0, 0.0, 0.0, space_w)),
          CMD[:typed].to_owned(),
        ),
        caret_slot,
      ],
    ),
    @html.div(out_lines),
  ])
  let show_hint = match m.intro {
    Ready(_) | Leaving(_) => true
    _ => false
  }
  let hint_slot = if show_hint {
    @html.div(id="hint", style=hint_style(leaving, s), [
      @html.span(
        style=Style::new().flex_row().align(@style.Align::Center),
        [
          @html.span("Press"),
          @html.kbd(style=kbd_style(s), "return"),
          @html.span("to run"),
        ],
      ),
      @html.div(
        id="run",
        style=run_style(s),
        on_click=emit(RunIntro),
        [@html.span("Run"), @html.span("⏎")],
      ),
    ])
  } else {
    @html.nothing
  }
  @html.div(
    id="term-wrap",
    style=term_box_style(s),
    on_click=emit(RunIntro),
    [text, hint_slot],
  )
}

fn view(m : Model, emit : @cmd.Emit[Msg], fx : @demos.Fx) -> Html {
  let fit = fit_of(m.win_w, m.win_h)
  let s = fit.scale
  let done = intro_is_done(m.intro)
  let leaving = match m.intro {
    Leaving(_) => true
    _ => false
  }
  let started = m.started
  let page = @html.div(
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(-m.shown * s)
      .width(DESIGN_W * s)
      .height(PAGE_H * s),
    [hero_view(m, s, fx), projects_view(m, fit, s, emit, fx)],
  )
  let page_slot = if !done && !leaving { @html.nothing } else { page }
  let cover_slot = if !done {
    @html.div(style=cover_style(leaving, fit, s), "")
  } else {
    @html.nothing
  }
  let cover_metal_slot = if !done {
    fx.canvas(
      "metal-cover",
      metal_floats(started, FRAME_R),
      style=metal_frame_style(FRAME_X, s),
    )
  } else {
    @html.nothing
  }
  let term_slot = if !done {
    terminal_view(m, s, emit)
  } else {
    @html.nothing
  }
  let skip_slot = if !done && !leaving {
    @html.div(
      id="skip",
      style=skip_style(s),
      on_click=emit(SkipIntro),
      "Skip intro · esc",
    )
  } else {
    @html.nothing
  }
  let ui = @html.div(style=ui_style(fit, s), [
    page_slot,
    cover_slot,
    cover_metal_slot,
    term_slot,
    skip_slot,
  ])
  let headbar = @html.div(style=headbar_style(m.shown, s, fit), "")
  let header = @html.div(style=head_style(fit, s), [
    @html.div(style=brand_style(done, s), "mara oki"),
    @html.div(style=nav_style(done, s), [
      @html.div(style=nav_item_style(s), "Work"),
      @html.div(style=nav_item_style(s), "About"),
      @html.div(style=nav_item_style(s), "Contact"),
    ]),
  ])
  let root_attrs = @html.Attrs::build()
    .tabindex(0)
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(mo : @common.Mouse) { emit(PageDown(mo.client_pos().y)) }))
    .on_mouse("mouseup", @cmd.Emit(fn(mo : @common.Mouse) { emit(PointerUp(mo.client_pos().x)) }))
    .on_wheel(fn(ev) {
      match ev {
        @html.ScrollData(sc) => emit(Wheel(sc.offset_pos().y))
        _ => @cmd.none
      }
    })
    .data_set("intro", intro_phase_name(m.intro))
    .data_set("shown-px", @demos.fmt_fixed(m.shown * s, 4))
    .data_set("pos", @demos.fmt_fixed(m.pos, 5))
    .data_set("scroll", @demos.fmt_fixed(m.scroll, 3))
    .data_set("active", m.caption_idx.to_string())
    .data_set("steps", m.steps.to_string())
    .data_set("hover", if m.hover { "1" } else { "0" })
    .data_set("grab", if m.grab is Some(_) { "1" } else { "0" })
    .data_set("page-grab", if m.page_grab is Some(_) { "1" } else { "0" })
  @html.body(style=body_style(m), id="root", attrs=root_attrs, [
    ui,
    headbar,
    header,
  ])
}

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::light(),
    bg: c_page(),
    fg: c_ink(),
    surface: @style.Color::white(),
    font_size: 14.0,
    font_family: sans_family(),
  }
}

fn intro_app_with(fx : @demos.Fx) -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit, fx) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

fn intro_app() -> @ui.App {
  intro_app_with(metal_fx())
}

fn metal_fx() -> @demos.Fx {
  @demos.Fx::new("liquid-metal", METAL, 4, (196, 199, 206))
}

// ---- storyboard, --frames, CLI ------------------------------------------------

/// Value of a `data-<key>` attribute in markup, or 0 when absent (tests/story).
fn markup_num(markup : String, key : String) -> Double {
  let chars = markup.to_array()
  let pat = ("data-" + key + "=\"").to_array()
  let mut i = 0
  while i + pat.length() <= chars.length() {
    let mut ok = true
    for j = 0; j < pat.length(); j = j + 1 {
      if chars[i + j] != pat[j] {
        ok = false
        break
      }
    }
    if ok {
      let sb = StringBuilder()
      let mut k = i + pat.length()
      while k < chars.length() && chars[k] != '"' {
        sb.write_char(chars[k])
        k = k + 1
      }
      return @demos.parse_double(sb.to_string()).unwrap_or(0.0)
    }
    i = i + 1
  }
  0.0
}

/// On-screen centre of `id` (`.page` scrolls via layout `top`, so `bounds`
/// already includes the scroll offset).
fn screen_centre(s : @demos.Story, id : String) -> (Double, Double) {
  let (bx, by, bw, bh) = s.bounds(id)
  (bx + bw / 2.0, by + bh / 2.0)
}

fn story(s : @demos.Story) -> Unit {
  s.play("00-intro", [0, 300, 700, 1300, 1800, 2600, 3400])
  let _ = s.hover_at(5.0, 5.0)
  let _ = s.key("Return")
  s.play("01-run", [0, 300, 800, 1500, 2200, 2400, 2700, 3300, 3800, 4600])
  for i = 0; i < 8; i = i + 1 {
    let _ = s.wheel(640.0, 400.0, 0.0, 180.0)
    s.tick(60)
  }
  s.play("02-scroll", [0, 400, 1200])
  let _ = s.key("Right")
  s.play("03-right", [0, 120, 600])
  let (nx, ny) = screen_centre(s, "next")
  let _ = s.click_at(nx, ny)
  s.play("04-next", [0, 600])
  let (x, y) = screen_centre(s, "row")
  let sf = fit_of(s.width().to_double(), s.height().to_double()).scale
  s.drag(x + 150.0 * sf, y, x - 200.0 * sf, y)
  s.play("05-drag", [0, 150, 700])
  let _ = s.hover_at(5.0, 5.0)
  s.play("06-auto", [0, 3700, 4200])
}

fn metal_stills(dir : String) -> Unit {
  let fx = metal_fx()
  let stills : Array[(String, Array[Double])] = [
    ("metal-appear", [0.0, 0.3, 28.0, 600.0]),
    ("metal", [3.0, 1.0, 28.0, 600.0]),
    ("metal-later", [9.0, 1.0, 28.0, 600.0]),
  ]
  let _ = @demos.mkdir_all(dir)
  match @kit.Raster::new(600, 560) {
    Some(r) => {
      r.set_alpha(true)
      let fb : @kit.Rgba = { r: 196.0 / 255.0, g: 199.0 / 255.0, b: 206.0 / 255.0, a: 1.0 }
      for i = 0; i < stills.length(); i = i + 1 {
        let (name, floats) = stills[i]
        r.clear(0, 0, 600, 560)
        if !fx.draw(r, 0.0, 0.0, 600.0, 560.0, floats) {
          r.round_rect(0.0, 0.0, 600.0, 560.0, 28.0, fb)
        }
        match r.pixels() {
          Some(px) => {
            let _ = @demos.save_png(dir + "/" + name + ".png", 600, 560, px)
          }
          None => ()
        }
      }
      let _ = r.free()
    }
    None => ()
  }
}

fn main {
  @demos.run_app(
    intro_app(),
    title="BUI · Intro",
    width=1280,
    height=800,
    theme=demo_theme(),
    story=story,
    frames=fn(dir) { metal_stills(dir) },
  )
}
