// Lagoon: an early-2000s skinned desktop MP3 player with three docked windows
// (player, equalizer, playlist), a Painter spectrum/oscilloscope analyzer and a
// Catmull-Rom EQ curve. Port of upstream demos/src/bin/amp.rs to typed Style,
// kit_canvas/Painter and @demos.Dial.

using @ui {type Html}
using @style {type Style, type Color, type Edge, type Dim}

///|
const DESIGN_W : Double = 560.0
const DESIGN_H : Double = 700.0
const MAIN_TOP : Double = 16.0
const MAIN_H : Double = 204.0
const EQW_TOP : Double = 226.0
const EQW_H : Double = 210.0
const PLW_TOP : Double = 442.0
const PLW_H : Double = 236.0
const EQ_FOLD : Double = 216.0
const EQ_PRE_X : Double = 22.0
const EQ_BAND_X : Double = 100.0
const EQ_STEP : Double = 41.0
const EQ_SLIDER_Y : Double = 84.0
const EQ_TRAVEL : Double = 96.0
const PRESET_SLIDE : Double = 0.42
const BARS : Int = 24

const SEEK_X : Double = 24.0
const SEEK_Y : Double = 130.0
const SEEK_W : Double = 472.0
const VOL_X : Double = 232.0
const VOL_Y : Double = 92.0
const VOL_W : Double = 150.0
const BAL_X : Double = 392.0
const BAL_Y : Double = 92.0
const BAL_W : Double = 70.0

///|
priv struct Track {
  artist : String
  title : String
  secs : Int
}

///|
fn library() -> Array[Track] {
  [
    { artist: "Dune Static", title: "Low Tide Signal", secs: 240 },
    { artist: "Velvet Ohm", title: "Glass Arcade", secs: 211 },
    { artist: "Kiln & Koi", title: "Paper Lanterns (Short One)", secs: 240 },
    { artist: "Northbound Tram", title: "Bad Signal", secs: 225 },
    { artist: "Mono Lisa", title: "Pastel Riot", secs: 198 },
    { artist: "Halcyon Drive", title: "CRT Sunset", secs: 252 },
    { artist: "Saltwater Choir", title: "Dial-Up Hymn", secs: 233 },
    { artist: "Neon Orchard", title: "Floppy Heart", secs: 187 },
    { artist: "Quiet Arcade", title: "Insert Coin", secs: 205 },
  ]
}

///|
fn start_list() -> Array[Int] {
  [0, 1, 2, 3, 4, 5]
}

///|
priv struct Preset {
  name : String
  vals : Array[Double]
}

///|
fn presets() -> Array[Preset] {
  [
    { name: "FLAT", vals: [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5] },
    { name: "ROCK", vals: [0.55, 0.72, 0.64, 0.54, 0.42, 0.4, 0.5, 0.62, 0.7, 0.72, 0.72] },
    { name: "POP", vals: [0.52, 0.42, 0.55, 0.66, 0.7, 0.66, 0.52, 0.44, 0.42, 0.42, 0.44] },
    { name: "BASS", vals: [0.5, 0.86, 0.8, 0.7, 0.56, 0.46, 0.42, 0.4, 0.4, 0.4, 0.4] },
    { name: "VOCAL", vals: [0.5, 0.36, 0.42, 0.56, 0.7, 0.74, 0.68, 0.54, 0.46, 0.42, 0.4] },
    { name: "DANCE", vals: [0.56, 0.8, 0.7, 0.5, 0.44, 0.48, 0.6, 0.7, 0.66, 0.6, 0.58] },
  ]
}

///|
fn band_names() -> Array[String] {
  ["60", "170", "310", "600", "1K", "3K", "6K", "12K", "14K", "16K"]
}

///|
#derive(Eq)
priv enum Play {
  Stopped
  Playing
  Paused
}

///|
priv struct Fit {
  scale : Double
  ox : Double
  oy : Double
}

///|
fn fit_of(vp_w : Double, vp_h : Double) -> Fit {
  let raw = (vp_w / DESIGN_W).min(vp_h / DESIGN_H)
  let scale = if raw < 0.1 { 0.1 } else { raw }
  let w = vp_w / scale
  let h = vp_h / scale
  { scale, ox: (w - DESIGN_W) / 2.0, oy: (h - DESIGN_H) / 2.0 }
}

///|
#derive(Eq)
priv struct Model {
  play : Play
  cur : Int
  pos : Double
  last : Double
  list : Array[Int]
  sel : Int
  added : Int?
  added_at : Double
  seek : @demos.Dial
  volume : @demos.Dial
  balance : @demos.Dial
  eq : Array[@demos.Dial]
  eq_on : Bool
  auto : Bool
  preset : Int
  slide : (Double, Array[Double])?
  show_eq : Bool
  show_pl : Bool
  remaining : Bool
  scope : Bool
  shuffle : Bool
  repeat : Bool
  bars : Array[Double]
  peaks : Array[Double]
  hold : Array[Double]
  now_s : Double
  frames : Int
  vp_w : Double
  vp_h : Double
  hover_slider : String?
}

///|
priv enum Msg {
  Frame
  Key(String)
  Resize(Double, Double)
  PlayBtn
  PauseBtn
  StopBtn
  PrevBtn
  NextBtn
  ToggleEqWindow
  TogglePlWindow
  ToggleShuffle
  ToggleRepeat
  ToggleScope
  ToggleRemaining
  ToggleEqOn
  ToggleAuto
  NextPreset
  Eject
  SeekPress(Double, Double, Double)
  SliderDial(String, @demos.Dial)
  BandDial(Int, @demos.Dial)
  SliderEnter(String)
  SliderLeave(String)
  SelectRow(Int)
  DblRow(Int, Int)
  PlEdit(String)
}

// ---- pure model helpers ------------------------------------------------------

///|
fn zeros() -> Array[Double] {
  let out : Array[Double] = []
  for _i = 0; _i < BARS; _i = _i + 1 {
    out.push(0.0)
  }
  out
}

///|
fn mmss(secs : Int) -> String {
  @demos.fmt_int_pad(secs / 60, 2) + ":" + @demos.fmt_int_pad(secs % 60, 2)
}

///|
fn track_len(m : Model) -> Double {
  library()[m.cur].secs.to_double()
}

///|
fn dial_vals(ds : Array[@demos.Dial]) -> Array[Double] {
  let out : Array[Double] = []
  for d in ds {
    out.push(d.value)
  }
  out
}

///|
fn rust_fract(x : Double) -> Double {
  if x >= 0.0 {
    x - @math.floor(x)
  } else {
    x - @math.ceil(x)
  }
}

///|
fn hash1(a : Double, b : Double) -> Double {
  let x = @math.sin(a * 127.1 + b * 311.7) * 43758.547
  rust_fract(x).abs()
}

///|
fn mod_pos(x : Double, m : Double) -> Double {
  x - @math.floor(x / m) * m
}

///|
fn fmt_signed_db(v : Double) -> String {
  (if v < 0.0 { "-" } else { "+" }) + @demos.fmt_fixed(v.abs(), 1)
}

///|
fn cur_row(m : Model) -> Int {
  for i = 0; i < m.list.length(); i = i + 1 {
    if m.list[i] == m.cur {
      return i
    }
  }
  -1
}

///|
fn apply_preset_at(m : Model, p : Int, t : Double) -> Model {
  { ..m, preset: p, slide: Some((t, dial_vals(m.eq))) }
}

///|
fn start_track(m : Model, lib : Int, t : Double) -> Model {
  let m1 = { ..m, cur: lib, pos: 0.0, play: Play::Playing }
  if m1.auto {
    apply_preset_at(m1, 1 + lib % (presets().length() - 1), t)
  } else {
    m1
  }
}

///|
fn skip_track(m : Model, forward : Bool, t : Double) -> Model {
  let n = m.list.length()
  if n == 0 {
    return m
  }
  let at0 = cur_row(m)
  let at = if at0 >= 0 { at0 } else { 0 }
  let denom = if n >= 2 { n - 1 } else { 1 }
  let step = if m.shuffle { 1 + m.pos.to_int() % denom } else { 1 }
  let row = if forward {
    (at + step) % n
  } else {
    (at + n - step % n) % n
  }
  let keep = m.play
  let started = start_track(m, m.list[row], t)
  if keep != Play::Playing {
    { ..started, play: keep }
  } else {
    started
  }
}

///|
fn press_play(m : Model, t : Double) -> Model {
  match m.play {
    Play::Paused => { ..m, play: Play::Playing }
    Play::Playing => { ..m, pos: 0.0 }
    Play::Stopped => {
      let lib = if m.sel >= 0 && m.sel < m.list.length() {
        m.list[m.sel]
      } else {
        m.cur
      }
      start_track(m, lib, t)
    }
  }
}

///|
fn pause_play(m : Model) -> Model {
  let p = match m.play {
    Play::Playing => Play::Paused
    Play::Paused => Play::Playing
    Play::Stopped => Play::Stopped
  }
  { ..m, play: p }
}

///|
fn stop_play(m : Model) -> Model {
  { ..m, play: Play::Stopped, pos: 0.0 }
}

///|
fn eq_gain_of(vals : Array[Double], on : Bool, f : Double) -> Double {
  if !on {
    return 1.0
  }
  let x = f * 9.0
  let i0 = @math.floor(x).to_int()
  let i = if i0 < 0 { 0 } else { i0 }
  let k = x - @math.floor(x)
  let i1 = if i > 9 { 9 } else { i }
  let i2 = if i + 1 > 9 { 9 } else { i + 1 }
  let v = @demos.lerp(vals[1 + i1], vals[1 + i2], k)
  (1.0 + (v - 0.5) * 1.6) * (1.0 + (vals[0] - 0.5) * 0.8)
}

///|
fn curve_band(vals : Array[Double], i : Int) -> Double {
  let c = if i < 0 { 0 } else if i > 9 { 9 } else { i }
  vals[1 + c]
}

///|
/// Raw (unclamped) Catmull-Rom value of the ten bands at band position `u` (0..9).
fn curve_value_at(u : Double, vals : Array[Double]) -> Double {
  let i = @math.floor(u).to_int()
  let f = u - i.to_double()
  let a = curve_band(vals, i - 1)
  let b = curve_band(vals, i)
  let c = curve_band(vals, i + 1)
  let d = curve_band(vals, i + 2)
  0.5 * (
    2.0 * b +
    (-a + c) * f +
    (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f +
    (-a + 3.0 * b - 3.0 * c + d) * f * f * f
  )
}

///|
fn curve_points(
  vals : Array[Double],
  x0 : Double,
  y0 : Double,
  w : Double,
  h : Double
) -> Array[(Double, Double, Double)] {
  let pad = 6.0
  let out : Array[(Double, Double, Double)] = []
  for k = 0; k <= 45; k = k + 1 {
    let u = k.to_double() / 45.0 * 9.0
    let v = curve_value_at(u, vals)
    let vc = v.clamp(min=0.0, max=1.0)
    let px = x0 + pad + u / 9.0 * (w - 2.0 * pad)
    let py = y0 + pad + (1.0 - vc) * (h - 2.0 * pad)
    out.push((px, py, v))
  }
  out
}

///|
fn tick_model(m : Model, t : Double) -> Model {
  let dt = (t - m.last).clamp(min=0.0, max=0.25)
  let mut m1 = { ..m, last: t }
  if m1.play == Play::Playing && !m1.seek.dragging() {
    m1 = { ..m1, pos: m1.pos + dt }
    if m1.pos >= track_len(m1) {
      if m1.repeat {
        m1 = { ..m1, pos: 0.0 }
      } else {
        m1 = skip_track(m1, true, t)
      }
    }
  }
  if !m1.seek.dragging() {
    m1 = { ..m1, seek: m1.seek.with_value(m1.pos / track_len(m1)) }
  }
  match m1.slide {
    Some((at, from)) => {
      let k = @demos.ease_out(@demos.progress(t, at, at + PRESET_SLIDE))
      let to = presets()[m1.preset].vals
      let eq = m1.eq.copy()
      for i = 0; i < eq.length(); i = i + 1 {
        eq[i] = eq[i].with_value(@demos.lerp(from[i], to[i], k))
      }
      m1 = { ..m1, eq, slide: if k >= 1.0 { None } else { m1.slide } }
    }
    None => ()
  }
  let on = m1.play == Play::Playing
  let kick = @math.exp(0.0 - mod_pos(t, 0.5) / 0.11)
  let snare = @math.exp(0.0 - mod_pos(t + 0.25, 1.0) / 0.09)
  let vals = dial_vals(m1.eq)
  let bars = m1.bars.copy()
  let peaks = m1.peaks.copy()
  let hold = m1.hold.copy()
  for i = 0; i < BARS; i = i + 1 {
    let fi = i.to_double()
    let f = fi / (BARS - 1).to_double()
    let jitter = hash1(@math.floor(t * 18.0), fi)
    let tone = 0.5 * (1.0 - 0.55 * f) * (
      0.55 + 0.45 * (@math.sin(t * (2.0 + fi * 0.37)) * @math.cos(t * 1.1 + fi)).abs()
    )
    let omf = 1.0 - f
    let sn_raw = 1.0 - (f - 0.45).abs() * 2.0
    let sn_amp = if sn_raw > 0.0 { sn_raw } else { 0.0 }
    let level = tone + kick * 0.55 * omf * omf + snare * 0.25 * sn_amp + jitter * 0.18 * f
    let target = if on {
      (level * eq_gain_of(vals, m1.eq_on, f) * (0.35 + 0.8 * m1.volume.value)).clamp(min=0.0, max=1.0)
    } else {
      0.0
    }
    let fallen = bars[i] - dt * 2.4
    bars[i] = if target > fallen { target } else { fallen }
    if bars[i] >= peaks[i] {
      peaks[i] = bars[i]
      hold[i] = 0.35
    } else if hold[i] > 0.0 {
      hold[i] = hold[i] - dt
    } else {
      let p = peaks[i] - dt * 0.7
      peaks[i] = if p > 0.0 { p } else { 0.0 }
    }
  }
  { ..m1, bars, peaks, hold }
}

///|
fn bump(m : Model, t : Double) -> Model {
  let r = tick_model(m, t)
  { ..r, now_s: t, frames: r.frames + 1 }
}

///|
fn initial_model(vp_w : Double, vp_h : Double) -> Model {
  let t = @demos.now()
  let base : Model = {
    play: Play::Stopped,
    cur: 2,
    pos: 3.0,
    last: t,
    list: start_list(),
    sel: 2,
    added: None,
    added_at: 0.0,
    seek: @demos.Dial::new(0.0),
    volume: @demos.Dial::new(0.75),
    balance: @demos.Dial::new(0.5),
    eq: presets()[3].vals.map(fn(v) { @demos.Dial::new(v) }),
    eq_on: true,
    auto: false,
    preset: 3,
    slide: None,
    show_eq: true,
    show_pl: true,
    remaining: false,
    scope: false,
    shuffle: false,
    repeat: false,
    bars: zeros(),
    peaks: zeros(),
    hold: zeros(),
    now_s: t,
    frames: 0,
    vp_w,
    vp_h,
    hover_slider: None,
  }
  bump(base, t)
}

///|
///|
/// Lexicographic code-unit order (Rust `str` order), unlike core `String`
/// `Compare` which is shortlex (length first).
fn str_lex_less(a : String, b : String) -> Bool {
  let ca = a.to_array()
  let cb = b.to_array()
  let n = if ca.length() < cb.length() { ca.length() } else { cb.length() }
  for i = 0; i < n; i = i + 1 {
    let x = ca[i].to_int()
    let y = cb[i].to_int()
    if x != y {
      return x < y
    }
  }
  ca.length() < cb.length()
}

///|
fn edit_at(m : Model, what : String, t : Double) -> Model {
  let lib = library()
  let selected : Int? = if m.sel >= 0 && m.sel < m.list.length() {
    Some(m.list[m.sel])
  } else {
    None
  }
  let list = m.list.copy()
  let mut added = m.added
  let mut added_at = m.added_at
  let mut sel = m.sel
  match what {
    "add" => {
      let mut found = -1
      for i = 0; i < lib.length(); i = i + 1 {
        let mut has = false
        for j = 0; j < list.length(); j = j + 1 {
          if list[j] == i {
            has = true
          }
        }
        if !has && found < 0 {
          found = i
        }
      }
      if found >= 0 {
        list.push(found)
        added = Some(found)
        added_at = t
        sel = list.length() - 1
      }
    }
    "rem" => {
      if m.sel >= 0 && m.sel < list.length() && list[m.sel] != m.cur {
        let nl : Array[Int] = []
        for i = 0; i < list.length(); i = i + 1 {
          if i != m.sel {
            nl.push(list[i])
          }
        }
        list.clear()
        for v in nl {
          list.push(v)
        }
        let max_sel = if list.length() > 0 { list.length() - 1 } else { 0 }
        sel = if sel < max_sel { sel } else { max_sel }
      }
    }
    "shuf" => {
      let mut i = list.length() - 1
      while i >= 1 {
        let j = (hash1(t, i.to_double()) * (i + 1).to_double()).to_int() % (i + 1)
        let tmp = list[i]
        list[i] = list[j]
        list[j] = tmp
        i = i - 1
      }
    }
    "sort" => {
      for i = 1; i < list.length(); i = i + 1 {
        let mut j = i
        while j > 0 && str_lex_less(lib[list[j]].title, lib[list[j - 1]].title) {
          let tmp = list[j - 1]
          list[j - 1] = list[j]
          list[j] = tmp
          j = j - 1
        }
      }
    }
    _ => {
      list.clear()
      for v in start_list() {
        list.push(v)
      }
      added = None
    }
  }
  if what != "add" && what != "rem" {
    sel = 0
    match selected {
      Some(slib) =>
        for i = 0; i < list.length(); i = i + 1 {
          if list[i] == slib {
            sel = i
            break
          }
        }
      None => ()
    }
  }
  { ..m, list, sel, added, added_at }
}

///|
fn apply_key(m : Model, key : String, now : Double) -> (Model, Bool) {
  match key {
    "z" | "Z" => (skip_track(m, false, now), true)
    "x" | "X" => (press_play(m, now), true)
    "c" | "C" => (pause_play(m), true)
    "v" | "V" => (stop_play(m), true)
    "b" | "B" => (skip_track(m, true, now), true)
    "space" | " " =>
      if m.play == Play::Playing {
        (pause_play(m), true)
      } else {
        (press_play(m, now), true)
      }
    "Up" => {
      let s = if m.sel > 0 { m.sel - 1 } else { 0 }
      ({ ..m, sel: s }, true)
    }
    "Down" => {
      let max_sel = if m.list.length() > 0 { m.list.length() - 1 } else { 0 }
      let cand = m.sel + 1
      ({ ..m, sel: if cand < max_sel { cand } else { max_sel } }, true)
    }
    "Return" | "KP_Enter" =>
      if m.sel >= 0 && m.sel < m.list.length() {
        (start_track(m, m.list[m.sel], now), true)
      } else {
        (m, true)
      }
    _ => (m, false)
  }
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let now = @demos.now()
  let (next, fire) : (Model, Bool) = match msg {
    Frame => (m, true)
    Key(k) => apply_key(m, k, now)
    Resize(w, h) =>
      if m.vp_w == w && m.vp_h == h {
        (m, false)
      } else {
        ({ ..m, vp_w: w, vp_h: h }, true)
      }
    PlayBtn => (press_play(m, now), true)
    PauseBtn => (pause_play(m), true)
    StopBtn => (stop_play(m), true)
    PrevBtn => (skip_track(m, false, now), true)
    NextBtn => (skip_track(m, true, now), true)
    ToggleEqWindow => ({ ..m, show_eq: !m.show_eq }, true)
    TogglePlWindow => ({ ..m, show_pl: !m.show_pl }, true)
    ToggleShuffle => ({ ..m, shuffle: !m.shuffle }, true)
    ToggleRepeat => ({ ..m, repeat: !m.repeat }, true)
    ToggleScope => ({ ..m, scope: !m.scope }, true)
    ToggleRemaining => ({ ..m, remaining: !m.remaining }, true)
    ToggleEqOn => ({ ..m, eq_on: !m.eq_on }, true)
    ToggleAuto => ({ ..m, auto: !m.auto }, true)
    NextPreset => (apply_preset_at(m, (m.preset + 1) % presets().length(), now), true)
    Eject => ({ ..m, show_pl: true, added: None, list: start_list() }, true)
    SeekPress(frac, mx, my) => {
      let v = frac.clamp(min=0.0, max=1.0)
      let sk = m.seek.with_value(v).press_at(mx, my, @demos.DialAxis::Right)
      ({ ..m, seek: sk, pos: v * track_len(m) }, true)
    }
    SliderDial(which, nd) => {
      if which == "seek" {
        let val_changed = (nd.value - m.seek.value).abs() > 0.0000001
        let pos = if val_changed { nd.value * track_len(m) } else { m.pos }
        ({ ..m, seek: nd, pos }, nd != m.seek)
      } else if which == "balance" {
        let val_changed = (nd.value - m.balance.value).abs() > 0.0000001
        let b = if val_changed && (nd.value - 0.5).abs() < 0.05 {
          nd.with_value(0.5)
        } else {
          nd
        }
        ({ ..m, balance: b }, b != m.balance)
      } else {
        ({ ..m, volume: nd }, nd != m.volume)
      }
    }
    BandDial(i, nd) => {
      let old = m.eq[i]
      let eq = m.eq.copy()
      eq[i] = nd
      let slide = if (nd.value - old.value).abs() > 0.0000001 {
        None
      } else {
        m.slide
      }
      ({ ..m, eq, slide }, nd != old)
    }
    SliderEnter(id) => ({ ..m, hover_slider: Some(id) }, m.hover_slider != Some(id))
    SliderLeave(id) =>
      if m.hover_slider == Some(id) {
        ({ ..m, hover_slider: None }, true)
      } else {
        (m, false)
      }
    SelectRow(row) => ({ ..m, sel: row }, true)
    DblRow(lib, row) => ({ ..start_track({ ..m, sel: row }, lib, now), sel: row }, true)
    PlEdit(what) => (edit_at(m, what, now), true)
  }
  if fire {
    (bump(next, now), @cmd.none)
  } else {
    (m, @cmd.none)
  }
}

///|
fn needs_anim(m : Model) -> Bool {
  if m.play != Play::Stopped || m.slide is Some(_) || m.frames < 90 {
    return true
  }
  for p in m.peaks {
    if p > 0.0 {
      return true
    }
  }
  false
}

///|
fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  let frame_sub = if needs_anim(m) {
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) }))
  } else {
    @sub.none
  }
  @sub.batch([
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })),
    @sub.on_resize(@cmd.Emit(fn(vp : @common.Viewport) { emit(Resize(vp.width, vp.height)) })),
    frame_sub,
  ])
}

// ---- view text helpers -------------------------------------------------------

///|
fn clock_text(m : Model) -> String {
  if m.remaining {
    let rem = track_len(m) - m.pos
    "-" + mmss((if rem < 0.0 { 0.0 } else { rem }).to_int())
  } else {
    mmss(m.pos.to_int())
  }
}

///|
fn marquee_text(m : Model) -> String {
  let tr = library()[m.cur]
  let cr = cur_row(m)
  let row = if cr >= 0 { cr + 1 } else { 0 }
  let text = row.to_string() + ". " + tr.artist + " - " + tr.title + " (" + mmss(tr.secs) + ") *** "
  let chars = text.to_array()
  let n = chars.length()
  let k = (m.now_s / 0.2).to_int() % n
  let mut out = ""
  for j = 0; j < 36; j = j + 1 {
    out = out + chars[(k + j) % n].to_string()
  }
  out
}

// ---- Painter canvases --------------------------------------------------------

///|
fn seg_color(i : Int) -> Int {
  match i {
    0 => 0x18a0aa
    1 => 0x55cf7a
    2 => 0xe8d84a
    _ => 0xf08a2a
  }
}

///|
fn paint_analyzer(
  b : @demos.RectF,
  p : @demos.Painter,
  bars : Array[Double],
  peaks : Array[Double],
  scope : Bool,
  level : Double,
  t : Double
) -> Unit {
  let (x0, y0, w, h) = (b.x, b.y, b.w, b.h)
  let mut gy = y0 + 3.0
  while gy < y0 + h {
    let mut gx = x0
    while gx < x0 + w {
      p.fill(@demos.RectF::new(gx, gy, 1.0, 1.0), @demos.rgba(0x0f5a6330U))
      gx += 4.0
    }
    gy += 4.0
  }
  if scope {
    let pts : Array[(Double, Double)] = []
    for i = 0; i < 72; i = i + 1 {
      let u = i.to_double() / 71.0
      let v = @math.sin(u * 19.0 + t * 9.0) * 0.6 +
        @math.sin(u * 47.0 - t * 13.0) * 0.3 +
        @math.sin(u * 7.0 + t * 3.0) * 0.3
      pts.push((x0 + u * w, y0 + h * 0.5 - v * level * h * 0.9))
    }
    p.line(pts, @demos.rgb(0x13a5b0), 1.6)
    return
  }
  let bw = w / BARS.to_double()
  let seg = 3.0
  let rows = (h / seg).to_int()
  let rden = if rows > 0 { rows } else { 1 }
  for i = 0; i < BARS; i = i + 1 {
    let x = x0 + i.to_double() * bw
    let lit = @demos.round_int(bars[i] * rows.to_double())
    for r = 0; r < lit; r = r + 1 {
      let raw_ci = r * 4 / rden
      let ci = if raw_ci > 3 { 3 } else { raw_ci }
      p.fill(
        @demos.RectF::new(x + 0.5, y0 + h - (r + 1).to_double() * seg + 1.0, bw - 1.5, seg - 1.0),
        @demos.rgb(seg_color(ci)),
      )
    }
    if peaks[i] > 0.02 {
      p.fill(
        @demos.RectF::new(x + 0.5, y0 + h - peaks[i] * h - 1.0, bw - 1.5, 1.4),
        @demos.rgb(0x0d4f58),
      )
    }
  }
}

///|
fn curve_color(v : Double, on : Bool) -> Int {
  if !on {
    0x8cc3c8
  } else if v > 0.62 {
    0xf08a2a
  } else if v > 0.5 {
    0xd8c83a
  } else if v > 0.4 {
    0x3cbf6a
  } else {
    0x18a0aa
  }
}

///|
fn paint_curve(b : @demos.RectF, p : @demos.Painter, vals : Array[Double], on : Bool) -> Unit {
  let (x0, y0, w, h) = (b.x, b.y, b.w, b.h)
  let pad = 6.0
  let y_of = fn(v : Double) -> Double { y0 + pad + (1.0 - v) * (h - 2.0 * pad) }
  p.line([(x0 + pad, y_of(0.5)), (x0 + w - pad, y_of(0.5))], @demos.rgba(0x0f5a6340U), 1.0)
  p.line([(x0 + pad, y_of(vals[0])), (x0 + w - pad, y_of(vals[0]))], @demos.rgba(0x2fb6c470U), 1.0)
  let pts = curve_points(vals, x0, y0, w, h)
  for s = 0; s < pts.length() - 1; s = s + 1 {
    let v = (pts[s].2 + pts[s + 1].2) / 2.0
    p.line([(pts[s].0, pts[s].1), (pts[s + 1].0, pts[s + 1].1)], @demos.rgb(curve_color(v, on)), 2.0)
  }
}

// ---- styles (CSS -> typed Style) ---------------------------------------------

///|
fn sc(hex : Int) -> Color {
  @demos.style_rgb(hex)
}

///|
fn gs(offset : Double, hex : Int) -> @style.GradientStop {
  { offset, color: sc(hex) }
}

///|
fn vgrad(stops : Array[@style.GradientStop]) -> @style.Paint {
  @style.Paint::LinearGradient(180.0, stops)
}

///|
fn cb_skin() -> @style.Easing {
  @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
}

///|
fn ring_shadow(spread : Double, hex : Int) -> @style.Shadow {
  @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=spread, color=sc(hex), inset=false)
}

///|
fn drop_shadow(y : Double, blur : Double, c : Color) -> @style.Shadow {
  @style.Shadow::new(x=0.0, y=y, blur=blur, spread=0.0, color=c, inset=false)
}

///|
fn ty_xf(dy : Double) -> @style.Transform {
  @style.Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(dy))])
}

///|
fn drop_anim(s : Double, delay_ms : Int) -> @style.Animation {
  let kf = @style.Keyframes::new("amp-drop", [
    (0.0, Style::new().opacity(0.0).transform(ty_xf(-18.0 * s))),
    (1.0, Style::new().opacity(1.0).transform(ty_xf(0.0))),
  ])
  @style.Animation::new(
    kf,
    520,
    easing=cb_skin(),
    delay_ms=delay_ms,
    iterations=1.0,
    direction=@style.AnimDirection::Normal,
    fill_mode=@style.FillMode::Backwards,
  )
}

///|
fn rowin_anim(s : Double) -> @style.Animation {
  let kf = @style.Keyframes::new("amp-rowin", [
    (
      0.0,
      Style::new().opacity(0.0).transform(
        @style.Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(-12.0 * s))]),
      ),
    ),
    (
      1.0,
      Style::new().opacity(1.0).transform(
        @style.Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(0.0))]),
      ),
    ),
  ])
  @style.Animation::new(
    kf,
    300,
    easing=cb_skin(),
    iterations=1.0,
    direction=@style.AnimDirection::Normal,
    fill_mode=@style.FillMode::None,
  )
}

///|
fn body_style() -> Style {
  Style::new()
    .relative()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .margin(Edge::all(0.0))
    .overflow(@style.Overflow::Hidden)
    .bg_paint(
      @style.Paint::LinearGradient(160.0, [
        gs(0.0, 0x134b5f),
        gs(0.55, 0x0b2a3a),
        gs(1.0, 0x071822),
      ]),
    )
    .color(sc(0x0f5a63))
    .font_size(11.0)
    .line_height(1.35)
    .font_family("Tahoma")
}

///|
fn win_style(s : Double, h : Double, delay_ms : Int) -> Style {
  Style::new()
    .relative()
    .width(520.0 * s)
    .height(h * s)
    .radius(10.0 * s)
    .bg_paint(vgrad([gs(0.0, 0xf0fdfd), gs(0.4, 0xc4ecef), gs(1.0, 0x98d8de)]))
    .shadows([
      drop_shadow(18.0 * s, 44.0 * s, Color::rgba(0, 0, 0, 0.5)),
      ring_shadow(1.0 * s, 0x3d939b),
    ])
    .animation(drop_anim(s, delay_ms))
}

///|
fn tbar_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(4.0 * s)
    .top(4.0 * s)
    .width(512.0 * s)
    .height(20.0 * s)
    .radius(6.0 * s)
    .bg_paint(
      vgrad([
        gs(0.0, 0x8fe0e6),
        gs(0.5, 0x43b4be),
        gs(0.52, 0x2b9aa5),
        gs(1.0, 0x5cc6cf),
      ]),
    )
    .shadow(ring_shadow(1.0 * s, 0x2f8a93))
    .color(Color::white())
    .bold()
    .font_size(10.0 * s)
    .letter_spacing(4.0 * s)
    .line_height(1.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
}

///|
fn lcd_style(s : Double, x : Double, y : Double, w : Double, h : Double) -> Style {
  Style::new()
    .absolute()
    .left(x * s)
    .top(y * s)
    .width(w * s)
    .height(h * s)
    .overflow(@style.Overflow::Hidden)
    .radius(6.0 * s)
    .bg_paint(vgrad([gs(0.0, 0xf2feff), gs(1.0, 0xc7f0f4)]))
    .shadow(ring_shadow(1.0 * s, 0x6cb9c0))
}

///|
fn tag_lcd_style(s : Double, x : Double, y : Double, w : Double, h : Double) -> Style {
  lcd_style(s, x, y, w, h)
    .font_size(13.0 * s)
    .bold()
    .color(sc(0x0d4f58))
    .line_height(1.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
}

///|
fn lbl_style(s : Double, x : Double, y : Double) -> Style {
  Style::new()
    .absolute()
    .left(x * s)
    .top(y * s)
    .font_size(9.0 * s)
    .bold()
    .color(sc(0x2a7d86))
    .letter_spacing(0.5 * s)
    .line_height(1.0)
    .pointer_events(false)
}

///|
fn led_style(s : Double, lit : Bool, x : Double, y : Double) -> Style {
  Style::new()
    .absolute()
    .left(x * s)
    .top(y * s)
    .font_size(9.0 * s)
    .bold()
    .color(if lit { sc(0x0a7f8b) } else { sc(0x8cc3c8) })
    .letter_spacing(0.5 * s)
    .line_height(1.0)
    .transition([@style.Transition::new("color", 160)])
    .pointer_events(false)
}

///|
fn orb_grad() -> @style.Paint {
  vgrad([gs(0.0, 0xe6fbff), gs(0.45, 0x6fd0f0), gs(0.55, 0x1f93c9), gs(1.0, 0x6fd6f2)])
}

///|
fn orb_shadows(s : Double) -> Array[@style.Shadow] {
  [
    drop_shadow(2.0 * s, 4.0 * s, Color::rgba(0, 40, 70, 0.5)),
    ring_shadow(1.0 * s, 0x1d7ea8),
  ]
}

///|
fn key_style(
  s : Double,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  lit : Bool,
  enabled : Bool
) -> Style {
  let ring_hex = if lit { 0x2b9aa5 } else { 0x5aaab2 }
  Style::new()
    .absolute()
    .left(x * s)
    .top(y * s)
    .width(w * s)
    .height(h * s)
    .pointer_events(enabled)
    .flex_col()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .radius(6.0 * s)
    .bg_paint(
      vgrad([
        gs(0.0, 0xffffff),
        gs(0.48, 0xd4f3f5),
        gs(0.52, 0xa9e1e6),
        gs(1.0, 0xcdf0f2),
      ]),
    )
    .shadows([
      drop_shadow(1.0 * s, 2.0 * s, Color::rgba(0, 50, 60, 0.35)),
      ring_shadow(1.0 * s, ring_hex),
    ])
    .font_size(9.0 * s)
    .bold()
    .color(sc(0x11606a))
    .letter_spacing(0.5 * s)
    .line_height(1.15)
    .active(Style::new().scale(0.96))
    .transition([
      @style.Transition::new("transform", 120, easing=cb_skin()),
      @style.Transition::new("background-color", 120, easing=cb_skin()),
      @style.Transition::new("box-shadow", 120, easing=cb_skin()),
    ])
}

///|
fn dot_style(s : Double, lit : Bool) -> Style {
  let base = Style::new()
    .width(6.0 * s)
    .height(6.0 * s)
    .shrink(0.0)
    .radius(3.0 * s)
    .margin(Edge::trbl(0.0, 0.0, 2.0 * s, 0.0))
    .pointer_events(false)
    .transition([
      @style.Transition::new("background-color", 160),
      @style.Transition::new("box-shadow", 160),
    ])
  if lit {
    base
      .bg(sc(0x31e05a))
      .shadow(
        @style.Shadow::new(x=0.0, y=0.0, blur=5.0 * s, spread=0.0, color=sc(0x31e05a), inset=false),
      )
  } else {
    base.bg(sc(0x9cc9cd))
  }
}

///|
fn glyph_style() -> Style {
  Style::new().bg(sc(0x11606a)).pointer_events(false).shrink(0.0)
}

///|
fn tri_poly() -> @style.ClipPath {
  @style.ClipPath::polygon([(12.0, 0.0), (100.0, 50.0), (12.0, 100.0)])
}

///|
fn bars2_poly() -> @style.ClipPath {
  @style.ClipPath::polygon([
    (0.0, 0.0), (36.0, 0.0), (36.0, 100.0), (0.0, 100.0), (0.0, 0.0),
    (64.0, 0.0), (100.0, 0.0), (100.0, 100.0), (64.0, 100.0), (64.0, 0.0),
  ])
}

///|
fn thumb_scale(dragging : Bool, hovered : Bool) -> Double {
  if dragging {
    1.15
  } else if hovered {
    1.08
  } else {
    1.0
  }
}

// ---- view components ---------------------------------------------------------

///|
fn titlebar(s : Double, title : String) -> Html {
  let grip_stripes = [
    @html.div(style=Style::new().absolute().left(0.0).top(0.0).width(60.0 * s).height(1.0 * s).bg(Color::rgba(255, 255, 255, 0.6)), @html.nothing),
    @html.div(style=Style::new().absolute().left(0.0).top(3.0 * s).width(60.0 * s).height(1.0 * s).bg(Color::rgba(255, 255, 255, 0.6)), @html.nothing),
    @html.div(style=Style::new().absolute().left(0.0).top(6.0 * s).width(60.0 * s).height(1.0 * s).bg(Color::rgba(255, 255, 255, 0.6)), @html.nothing),
  ]
  let grip = @html.div(
    style=Style::new().absolute().left(8.0 * s).top(6.0 * s).width(60.0 * s).height(8.0 * s).pointer_events(false),
    grip_stripes,
  )
  let dot_st = fn() -> Style {
    Style::new()
      .width(12.0 * s)
      .height(12.0 * s)
      .shrink(0.0)
      .radius(6.0 * s)
      .bg_paint(vgrad([gs(0.0, 0xe8fbfc), gs(1.0, 0x7ccdd4)]))
      .shadow(ring_shadow(1.0 * s, 0x2f8a93))
  }
  let dots = @html.div(
    style=Style::new().absolute().right(6.0 * s).top(4.0 * s).width(44.0 * s).height(12.0 * s).flex_row().gap(4.0 * s).pointer_events(false),
    [
      @html.div(style=dot_st(), @html.nothing),
      @html.div(style=dot_st(), @html.nothing),
      @html.div(style=dot_st(), @html.nothing),
    ],
  )
  @html.div(style=tbar_style(s), [
    grip,
    @html.span(style=Style::new().pointer_events(false), title),
    dots,
  ])
}

///|
fn key_label(txt : String) -> Html {
  @html.div(style=Style::new().pointer_events(false), txt)
}

///|
fn key_btn(
  id : String,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  lit : Bool,
  s : Double,
  on_click : @cmd.Cmd,
  kids : Array[Html],
  enabled? : Bool
) -> Html {
  @html.div(
    id=id,
    style=key_style(s, x, y, w, h, lit, enabled.unwrap_or(true)),
    on_click=on_click,
    kids,
  )
}

///|
fn dot_key(
  id : String,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  lit : Bool,
  s : Double,
  label : String,
  msg : Msg,
  emit : @cmd.Emit[Msg],
  enabled? : Bool
) -> Html {
  key_btn(id, x, y, w, h, lit, s, emit(msg), [
    @html.div(style=dot_style(s, lit), @html.nothing),
    key_label(label),
  ], enabled?=enabled)
}

///|
fn transport_glyph(id : String, s : Double) -> Html {
  if id == "prev" || id == "next" {
    let tri = glyph_style()
      .width(9.0 * s)
      .height(11.0 * s)
      .clip_path(tri_poly())
    let tri_el = if id == "prev" {
      @html.div(
        style=tri.transform(@style.Transform::from_funcs([@style.TransformFunc::ScaleX(-1.0)])),
        "",
      )
    } else {
      @html.div(style=tri, @html.nothing)
    }
    let bar = @html.div(style=glyph_style().width(3.0 * s).height(11.0 * s), @html.nothing)
    let kids = if id == "prev" { [bar, tri_el] } else { [tri_el, bar] }
    @html.div(
      style=Style::new().width(12.0 * s).height(11.0 * s).flex_row().align(@style.Align::Center).pointer_events(false),
      kids,
    )
  } else {
    match id {
      "play" =>
        @html.div(
          style=glyph_style().width(12.0 * s).height(12.0 * s).clip_path(tri_poly()),
          "",
        )
      "pause" =>
        @html.div(
          style=glyph_style().width(11.0 * s).height(12.0 * s).clip_path(bars2_poly()),
          "",
        )
      _ =>
        @html.div(style=glyph_style().width(11.0 * s).height(11.0 * s).radius(1.0 * s), @html.nothing)
    }
  }
}

///|
fn hslider_view(
  id : String,
  fx : Double,
  fy : Double,
  fw : Double,
  fill : Bool,
  d : @demos.Dial,
  hovered : Bool,
  s : Double,
  seek_screen_left : Double,
  emit : @cmd.Emit[Msg]
) -> Html {
  let base_attrs = if id == "seek" {
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(m : @common.Mouse) {
        let pos = m.client_pos()
        let frac = ((pos.x - seek_screen_left) / (fw * s)).clamp(min=0.0, max=1.0)
        emit(SeekPress(frac, pos.x, pos.y))
      }))
      .on_mouse("mousemove", @cmd.Emit(fn(m : @common.Mouse) {
        if d.dragging() {
          let pos = m.client_pos()
          emit(SliderDial("seek", d.drag_to(pos.x, pos.y, @demos.DialAxis::Right, fw * s)))
        } else {
          @cmd.none
        }
      }))
      .on_mouse("mouseup", @cmd.Emit(fn(_m : @common.Mouse) {
        if d.dragging() {
          emit(SliderDial("seek", d.release_drag()))
        } else {
          @cmd.none
        }
      }))
      .set_bool("pointer_capture", true)
      .on_wheel(fn(ev) {
        match ev {
          @html.ScrollData(scr) => emit(SliderDial("seek", d.wheel_step(scr.offset_pos().y)))
          _ => @cmd.none
        }
      })
  } else {
    @demos.dial_attrs(d, @demos.DialAxis::Right, fw * s, fn(nd : @demos.Dial) {
      emit(SliderDial(id, nd))
    })
  }
  let attrs = base_attrs
    .on_mouseenter(fn(_ev) { emit(SliderEnter(id)) })
    .on_mouseleave(fn(_ev) { emit(SliderLeave(id)) })
  let groove = @html.div(
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(7.0 * s)
      .width(fw * s)
      .height(6.0 * s)
      .radius(3.0 * s)
      .bg(sc(0x7fbfc5))
      .pointer_events(false),
    "",
  )
  let fill_el = if fill {
    @html.div(
      style=Style::new()
        .absolute()
        .left(0.0)
        .top(7.0 * s)
        .width_dim(Dim::pct(d.value * 100.0))
        .height(6.0 * s)
        .radius(3.0 * s)
        .bg_paint(vgrad([gs(0.0, 0x9ff0a8), gs(1.0, 0x2fb64d)]))
        .pointer_events(false),
      "",
    )
  } else {
    @html.nothing
  }
  let tsc = thumb_scale(d.dragging(), hovered)
  let mut thumb_st = Style::new()
    .absolute()
    .top(3.0 * s)
    .left(d.value * fw * s - 13.0 * s)
    .width(26.0 * s)
    .height(14.0 * s)
    .radius(7.0 * s)
    .bg_paint(
      vgrad([
        gs(0.0, 0xffffff),
        gs(0.5, 0xc9eef1),
        gs(0.52, 0x8fd3d9),
        gs(1.0, 0xd7f4f6),
      ]),
    )
    .shadows([
      drop_shadow(1.0 * s, 3.0 * s, Color::rgba(0, 50, 60, 0.5)),
      ring_shadow(1.0 * s, 0x4a9ea6),
    ])
    .transition([@style.Transition::new("transform", 120)])
    .pointer_events(false)
  if tsc != 1.0 {
    thumb_st = thumb_st.scale(tsc)
  }
  @html.div(
    id=id,
    style=Style::new().absolute().left(fx * s).top(fy * s).width(fw * s).height(20.0 * s),
    attrs=attrs,
    [groove, fill_el, @html.div(style=thumb_st, @html.nothing)],
  )
}

///|
fn band_slider(
  i : Int,
  d : @demos.Dial,
  hovered : Bool,
  s : Double,
  enabled : Bool,
  emit : @cmd.Emit[Msg]
) -> Array[Html] {
  let id = "band" + i.to_string()
  let x = if i == 0 {
    EQ_PRE_X
  } else {
    EQ_BAND_X + (i - 1).to_double() * EQ_STEP
  }
  let y = 4.0 + (1.0 - d.value) * EQ_TRAVEL
  let (top, h_raw) = if d.value >= 0.5 {
    (y, 52.0 - y)
  } else {
    (52.0, y - 52.0)
  }
  let h = if h_raw > 0.0 { h_raw } else { 0.0 }
  let lvl_grad = if d.value >= 0.5 {
    vgrad([gs(0.0, 0xffb347), gs(1.0, 0x9ff0a8)])
  } else {
    vgrad([gs(0.0, 0x9ff0a8), gs(1.0, 0x2fb6c4)])
  }
  let attrs = @demos.dial_attrs(d, @demos.DialAxis::Up, EQ_TRAVEL * s, fn(nd : @demos.Dial) {
    emit(BandDial(i, nd))
  })
    .on_mouseenter(fn(_ev) { emit(SliderEnter(id)) })
    .on_mouseleave(fn(_ev) { emit(SliderLeave(id)) })
  let osc = thumb_scale(d.dragging(), hovered)
  let mut orb_st = Style::new()
    .absolute()
    .left(3.0 * s)
    .top((y - 11.0) * s)
    .width(22.0 * s)
    .height(22.0 * s)
    .radius(11.0 * s)
    .bg_paint(orb_grad())
    .shadows(orb_shadows(s))
    .transition([@style.Transition::new("transform", 120)])
    .pointer_events(false)
  if osc != 1.0 {
    orb_st = orb_st.scale(osc)
  }
  let db = (d.value - 0.5) * 24.0
  let vs = @html.div(
    id=id,
    style=Style::new().absolute().left(x * s).top(EQ_SLIDER_Y * s).width(28.0 * s).height(104.0 * s).pointer_events(enabled),
    attrs=attrs,
    [
      @html.div(
        style=Style::new()
          .absolute()
          .left(11.0 * s)
          .top(4.0 * s)
          .width(6.0 * s)
          .height(96.0 * s)
          .radius(3.0 * s)
          .bg(sc(0x7fbfc5))
          .pointer_events(false),
        "",
      ),
      @html.div(
        style=Style::new()
          .absolute()
          .left(6.0 * s)
          .top(51.0 * s)
          .width(16.0 * s)
          .height(2.0 * s)
          .bg(Color::rgba(15, 90, 99, 0.35))
          .pointer_events(false),
        "",
      ),
      @html.div(
        style=Style::new()
          .absolute()
          .left(11.0 * s)
          .top(top * s)
          .width(6.0 * s)
          .height(h * s)
          .radius(3.0 * s)
          .bg_paint(lvl_grad)
          .pointer_events(false),
        "",
      ),
      @html.div(style=orb_st, @html.nothing),
      @html.div(
        id="db" + i.to_string(),
        style=Style::new()
          .absolute()
          .left(-10.0 * s)
          .top((y - 26.0) * s)
          .width(48.0 * s)
          .height(12.0 * s)
          .font_size(9.0 * s)
          .bold()
          .color(sc(0x0d4f58))
          .line_height(1.0)
          .opacity(if d.dragging() { 1.0 } else { 0.0 })
          .transition([@style.Transition::new("opacity", 120)])
          .flex_row()
          .justify(@style.Justify::Center)
          .align(@style.Align::Center)
          .pointer_events(false),
        fmt_signed_db(db),
      ),
    ],
  )
  let band_lbl = @html.div(
    style=lbl_style(s, x - 6.0, 192.0)
      .width(40.0 * s)
      .flex_row()
      .justify(@style.Justify::Center),
    if i == 0 { "PRE" } else { band_names()[i - 1] },
  )
  [vs, band_lbl]
}

///|
fn state_style(s : Double, play : Play) -> Style {
  let base = Style::new()
    .absolute()
    .left(10.0 * s)
    .top(14.0 * s)
    .width(14.0 * s)
    .height(14.0 * s)
    .pointer_events(false)
  match play {
    Play::Playing =>
      base
        .bg(sc(0x1c9b3a))
        .clip_path(@style.ClipPath::polygon([(10.0, 0.0), (100.0, 50.0), (10.0, 100.0)]))
    Play::Paused =>
      base
        .bg(sc(0x0d4f58))
        .clip_path(bars2_poly())
    Play::Stopped => base.bg(sc(0x0d4f58)).scale(0.8)
  }
}

///|
fn main_win(m : Model, s : Double, fit : Fit, emit : @cmd.Emit[Msg]) -> Html {
  let t = m.now_s
  let blink = m.play == Play::Paused && @demos.fract(t * 2.0) > 0.5
  let mut sum = 0.0
  for v in m.bars {
    sum = sum + v
  }
  let level = sum / BARS.to_double()
  let bars = m.bars
  let peaks = m.peaks
  let scope = m.scope
  let analyzer = @demos.kit_canvas(
    "viz",
    fn(b, p) { paint_analyzer(b, p, bars, peaks, scope, level, t) },
    style=Style::new().absolute().left(8.0 * s).top(50.0 * s).width(180.0 * s).height(36.0 * s),
    attrs=@html.Attrs::build().on_click(fn(_ev) { emit(ToggleScope) }),
  )
  let lcd = @html.div(style=lcd_style(s, 28.0, 30.0, 196.0, 92.0), [
    @html.div(id="state-icon", style=state_style(s, m.play), @html.nothing),
    @html.div(
      id="time",
      style=Style::new()
        .absolute()
        .left(34.0 * s)
        .top(0.0)
        .font_size(40.0 * s)
        .bold()
        .color(sc(0x0d4f58))
        .letter_spacing(1.0 * s)
        .font_family("monospace")
        .opacity(if blink { 0.15 } else { 1.0 }),
      on_click=emit(ToggleRemaining),
      clock_text(m),
    ),
    analyzer,
  ])
  let marq_lcd = @html.div(style=lcd_style(s, 232.0, 30.0, 278.0, 24.0), [
    @html.div(
      style=Style::new()
        .width(278.0 * s)
        .height(24.0 * s)
        .padding(Edge::trbl(0.0, 0.0, 0.0, 8.0 * s))
        .font_size(13.0 * s)
        .color(sc(0x0d4f58))
        .font_family("monospace")
        .line_height(1.0)
        .white_space(@style.WhiteSpace::Pre)
        .flex_row()
        .align(@style.Align::Center)
        .pointer_events(false),
      marquee_text(m),
    ),
  ])
  let clutter_kids : Array[Html] = []
  for c in ["O", "A", "I", "D", "V"] {
    clutter_kids.push(@html.div(style=Style::new().line_height(1.0), c))
  }
  let clutter = @html.div(
    style=Style::new()
      .absolute()
      .left(10.0 * s)
      .top(32.0 * s)
      .width(14.0 * s)
      .flex_col()
      .align(@style.Align::Center)
      .gap(3.0 * s)
      .font_size(9.0 * s)
      .bold()
      .color(sc(0x2a8c95))
      .pointer_events(false),
    clutter_kids,
  )
  let hovered = m.hover_slider
  let seek_screen_left = (fit.ox + 20.0 + SEEK_X) * s
  let transport_ids = ["prev", "play", "pause", "stop", "next"]
  let transport_msgs = [Msg::PrevBtn, Msg::PlayBtn, Msg::PauseBtn, Msg::StopBtn, Msg::NextBtn]
  let kids : Array[Html] = [
    titlebar(s, "L A G O O N"),
    clutter,
    lcd,
    marq_lcd,
    @html.div(style=tag_lcd_style(s, 232.0, 62.0, 36.0, 20.0), "128"),
    @html.div(style=lbl_style(s, 272.0, 67.0), "kbps"),
    @html.div(style=tag_lcd_style(s, 300.0, 62.0, 26.0, 20.0), "44"),
    @html.div(style=lbl_style(s, 330.0, 67.0), "kHz"),
    @html.div(style=led_style(s, false, 366.0, 67.0), "mono"),
    @html.div(
      style=led_style(s, m.play != Play::Stopped, 398.0, 67.0),
      "stereo",
    ),
    hslider_view("volume", VOL_X, VOL_Y, VOL_W, true, m.volume, hovered == Some("volume"), s, seek_screen_left, emit),
    hslider_view("balance", BAL_X, BAL_Y, BAL_W, false, m.balance, hovered == Some("balance"), s, seek_screen_left, emit),
    dot_key("eqb", 470.0, 60.0, 40.0, 24.0, m.show_eq, s, "EQ", ToggleEqWindow, emit),
    dot_key("plb", 470.0, 88.0, 40.0, 24.0, m.show_pl, s, "PL", TogglePlWindow, emit),
    hslider_view("seek", SEEK_X, SEEK_Y, SEEK_W, true, m.seek, hovered == Some("seek"), s, seek_screen_left, emit),
  ]
  for i = 0; i < 5; i = i + 1 {
    let id = transport_ids[i]
    let lit = match id {
      "play" => m.play == Play::Playing
      "pause" => m.play == Play::Paused
      "stop" => m.play == Play::Stopped
      _ => false
    }
    kids.push(
      key_btn(id, 10.0 + i.to_double() * 46.0, 158.0, 44.0, 36.0, lit, s, emit(transport_msgs[i]), [
        transport_glyph(id, s),
      ]),
    )
  }
  kids.push(
    key_btn("eject", 246.0, 158.0, 40.0, 36.0, false, s, emit(Eject), [
      @html.div(
        style=glyph_style()
          .width(12.0 * s)
          .height(8.0 * s)
          .clip_path(@style.ClipPath::polygon([(50.0, 0.0), (100.0, 100.0), (0.0, 100.0)])),
        "",
      ),
      @html.div(style=glyph_style().width(12.0 * s).height(2.0 * s).margin(Edge::trbl(2.0 * s, 0.0, 0.0, 0.0)), @html.nothing),
    ]),
  )
  kids.push(dot_key("shuffle", 330.0, 160.0, 72.0, 32.0, m.shuffle, s, "SHUFFLE", ToggleShuffle, emit))
  kids.push(dot_key("repeat", 408.0, 160.0, 56.0, 32.0, m.repeat, s, "REPEAT", ToggleRepeat, emit))
  kids.push(
    @html.div(
      style=Style::new()
        .absolute()
        .left(472.0 * s)
        .top(158.0 * s)
        .width(36.0 * s)
        .height(36.0 * s)
        .radius(18.0 * s)
        .bg_paint(orb_grad())
        .shadows(orb_shadows(s))
        .pointer_events(false),
      "",
    ),
  )
  @html.div(style=win_style(s, MAIN_H, 0), kids)
}

///|
fn eq_win(m : Model, s : Double, emit : @cmd.Emit[Msg]) -> Html {
  let vals = dial_vals(m.eq)
  let on = m.eq_on
  let curve = @demos.kit_canvas(
    "curve",
    fn(b, p) { paint_curve(b, p, vals, on) },
    style=Style::new().absolute().left(0.0).top(0.0).width(220.0 * s).height(44.0 * s),
  )
  let fade = match m.slide {
    Some((at, _)) => 1.0 - @demos.progress(m.now_s, at + PRESET_SLIDE + 0.6, at + PRESET_SLIDE + 1.0)
    None => 0.0
  }
  let preset_name = presets()[m.preset].name
  let kids : Array[Html] = [
    titlebar(s, "E Q U A L I Z E R"),
    dot_key("on", 10.0, 32.0, 56.0, 24.0, m.eq_on, s, "ON", ToggleEqOn, emit, enabled=m.show_eq),
    dot_key("auto", 72.0, 32.0, 62.0, 24.0, m.auto, s, "AUTO", ToggleAuto, emit, enabled=m.show_eq),
    @html.div(style=lcd_style(s, 150.0, 28.0, 220.0, 44.0), [
      curve,
      @html.div(
        style=Style::new()
          .absolute()
          .right(8.0 * s)
          .top(4.0 * s)
          .font_size(10.0 * s)
          .bold()
          .color(sc(0x0d4f58))
          .letter_spacing(1.0 * s)
          .line_height(1.0)
          .opacity(fade)
          .pointer_events(false),
        preset_name,
      ),
    ]),
    key_btn("presets", 400.0, 32.0, 110.0, 24.0, false, s, emit(NextPreset), [
      key_label("PRESETS"),
    ], enabled=m.show_eq),
    @html.div(style=lbl_style(s, 52.0, EQ_SLIDER_Y), "+12 db"),
    @html.div(style=lbl_style(s, 58.0, EQ_SLIDER_Y + 46.0), "0 db"),
    @html.div(style=lbl_style(s, 54.0, EQ_SLIDER_Y + 92.0), "-12 db"),
  ]
  for i = 0; i < 11; i = i + 1 {
    let parts = band_slider(i, m.eq[i], m.hover_slider == Some("band" + i.to_string()), s, m.show_eq, emit)
    kids.push(parts[0])
    kids.push(parts[1])
  }
  @html.div(style=win_style(s, EQW_H, 80), kids)
}

///|
fn row_item(
  row : Int,
  lib_idx : Int,
  m : Model,
  s : Double,
  enabled : Bool,
  emit : @cmd.Emit[Msg]
) -> Html {
  let tr = library()[lib_idx]
  let is_sel = row == m.sel
  let is_cur = lib_idx == m.cur
  let col = if is_cur {
    sc(0x0f4fb8)
  } else if is_sel {
    sc(0x0b4a52)
  } else {
    sc(0x1d6e78)
  }
  let mut st = Style::new()
    .width(500.0 * s)
    .height(21.0 * s)
    .shrink(0.0)
    .border_box()
    .flex_row()
    .align(@style.Align::Center)
    .padding(Edge::trbl(0.0, 8.0 * s, 0.0, 8.0 * s))
    .font_size(12.0 * s)
    .font_family("monospace")
    .line_height(1.0)
    .color(col)
    .pointer_events(enabled)
    .when(is_cur, Style::new().bold())
    .transition([
      @style.Transition::new("background-color", 100),
      @style.Transition::new("color", 100),
    ])
  if is_sel {
    st = st.bg_paint(vgrad([gs(0.0, 0xbdeef2), gs(1.0, 0x8fd8de)]))
  } else {
    st = st.hover(Style::new().bg(Color::rgba(120, 210, 218, 0.22)))
  }
  if m.added == Some(lib_idx) && m.now_s - m.added_at < 0.3 {
    st = st.animation(rowin_anim(s))
  }
  @html.div(
    id="r" + lib_idx.to_string(),
    style=st,
    on_click=emit(SelectRow(row)),
    attrs=@html.Attrs::build().on_dblclick(fn(_ev) { emit(DblRow(lib_idx, row)) }),
    [
      @html.div(
        style=Style::new()
          .grow(1.0)
          .shrink(1.0)
          .basis(Dim::px(0.0))
          .white_space(@style.WhiteSpace::NoWrap)
          .overflow(@style.Overflow::Hidden)
          .pointer_events(false),
        (row + 1).to_string() + ". " + tr.artist + " - " + tr.title,
      ),
      @html.div(
        style=Style::new()
          .width(44.0 * s)
          .shrink(0.0)
          .flex_row()
          .justify(@style.Justify::End)
          .align(@style.Align::Center)
          .pointer_events(false),
        mmss(tr.secs),
      ),
    ],
  )
}

///|
fn pl_win(m : Model, s : Double, emit : @cmd.Emit[Msg]) -> Html {
  let row_slots : Array[Html] = []
  for _i = 0; _i < library().length(); _i = _i + 1 {
    row_slots.push(@html.nothing)
  }
  for row = 0; row < m.list.length() && row < row_slots.length(); row = row + 1 {
    row_slots[row] = row_item(row, m.list[row], m, s, m.show_pl, emit)
  }
  let list = @html.div(
    id="playlist-list",
    style=Style::new()
      .absolute()
      .left(10.0 * s)
      .top(30.0 * s)
      .width(500.0 * s)
      .height(150.0 * s)
      .flex_col()
      .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
      .radius(6.0 * s)
      .bg_paint(vgrad([gs(0.0, 0xffffff), gs(1.0, 0xeffcfd)]))
      .shadow(ring_shadow(1.0 * s, 0x6cb9c0)),
    row_slots,
  )
  let lib = library()
  let mut total = 0
  for i in m.list {
    total = total + lib[i].secs
  }
  let btn_defs = [
    ("add", "+", "FILE", Msg::PlEdit("add")),
    ("rem", "-", "FILE", Msg::PlEdit("rem")),
    ("shuf", "SHUF", "LIST", Msg::PlEdit("shuf")),
    ("sort", "SORT", "A-Z", Msg::PlEdit("sort")),
  ]
  let kids : Array[Html] = [titlebar(s, "P L A Y L I S T"), list]
  for i = 0; i < 4; i = i + 1 {
    let (id, a, b, msg) = btn_defs[i]
    kids.push(
      key_btn(id, 10.0 + i.to_double() * 50.0, 188.0, 46.0, 40.0, false, s, emit(msg), [
        key_label(a),
        key_label(b),
      ], enabled=m.show_pl),
    )
  }
  kids.push(
    @html.div(
      style=tag_lcd_style(s, 232.0, 194.0, 150.0, 28.0).font_family("monospace"),
      mmss(m.pos.to_int()) + "/" + mmss(total),
    ),
  )
  kids.push(
    key_btn("load", 430.0, 188.0, 80.0, 40.0, false, s, emit(PlEdit("load")), [
      key_label("LOAD"),
      key_label("LIST"),
    ], enabled=m.show_pl),
  )
  @html.div(style=win_style(s, PLW_H, 160), kids)
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let fit = fit_of(m.vp_w, m.vp_h)
  let s = fit.scale
  let fold = if m.show_eq { 0.0 } else { EQ_FOLD }
  let slot_trans = [
    @style.Transition::new("transform", 260, easing=cb_skin()),
    @style.Transition::new("opacity", 260, easing=cb_skin()),
  ]
  let main_slot = @html.div(
    id="slot-main",
    style=Style::new().absolute().left(20.0 * s).top(MAIN_TOP * s).width(520.0 * s).transition(slot_trans),
    [main_win(m, s, fit, emit)],
  )
  let mut eq_slot_st = Style::new()
    .absolute()
    .left(20.0 * s)
    .top(EQW_TOP * s)
    .width(520.0 * s)
    .transition(slot_trans)
  if !m.show_eq {
    eq_slot_st = eq_slot_st
      .opacity(0.0)
      .pointer_events(false)
      .transform(
        @style.Transform::from_funcs([
          @style.TransformFunc::TranslateY(Dim::px(-10.0 * s)),
          @style.TransformFunc::Scale(0.97, 0.97),
        ]),
      )
  }
  let eq_slot = @html.div(id="slot-eq", style=eq_slot_st, [eq_win(m, s, emit)])
  let pl_slot_st = Style::new()
    .absolute()
    .left(20.0 * s)
    .top(PLW_TOP * s)
    .width(520.0 * s)
    .transform(ty_xf((0.0 - fold) * s))
    .opacity(if m.show_pl { 1.0 } else { 0.0 })
    .pointer_events(m.show_pl)
    .transition(slot_trans)
  let pl_slot = @html.div(id="slot-pl", style=pl_slot_st, [pl_win(m, s, emit)])
  @html.body(id="root", style=body_style(), [
    @html.div(
      style=Style::new()
        .absolute()
        .left(fit.ox * s)
        .top(fit.oy * s)
        .width(DESIGN_W * s)
        .height(DESIGN_H * s),
      [main_slot, eq_slot, pl_slot],
    ),
  ])
}

///|
fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: sc(0x0b2a3a),
    font_size: 11.0,
    font_family: "Tahoma",
    line_height: 1.35,
  }
}

///|
fn amp_app(width? : Int, height? : Int) -> @ui.App {
  let sz = @demos.size_arg(560, 700)
  let w = width.unwrap_or(sz.0)
  let h = height.unwrap_or(sz.1)
  @ui.elmish(
    model=initial_model(w.to_double(), h.to_double()),
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit) },
  )
}

///|
/// Upstream storyboard, sampled from 36 to 35 frames (one mid-slide frame of
/// `02-preset` omitted) with identical stage prefixes and naming style.
fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 150, 300, 700])
  let _ = s.click("play")
  s.play("01-play", [0, 500, 1500])

  let _ = s.click("presets")
  s.play("02-preset", [0, 120, 500, 1600])

  let (bx, by, bw, _) = s.bounds("band3")
  let band_x = bx + bw / 2.0
  s.drag(band_x, by + 50.0, band_x, by + 10.0)
  s.play("03-band-drag", [0, 400])

  let _ = s.click("viz")
  s.play("04-scope", [0, 300])

  let _ = s.click("viz")
  let _ = s.click("time")
  let (sx, sy, sw, sh) = s.bounds("seek")
  let _ = s.click_at(sx + sw * 0.6, sy + sh / 2.0)
  s.play("05-seek-remaining", [0, 300])

  let (vx, vy, vw, vh) = s.bounds("volume")
  let vol_y = vy + vh / 2.0
  s.drag(vx + vw * 0.7, vol_y, vx + vw * 0.3, vol_y)
  let _ = s.wheel(vx + vw / 2.0, vol_y, 0.0, 4.0)
  s.play("06-volume", [0])

  let _ = s.click("r3")
  // Upstream storyboard clicks `(band3 centre x, volume centre y)` here (the
  // second coordinate was read after `b` was rebound to the volume fader).
  let _ = s.click_at(band_x, vol_y)
  s.play("07-dblclick-row", [0, 400])

  let _ = s.key("Down")
  let _ = s.key("Up")
  let _ = s.click("add")
  s.play("08-add", [0, 100, 400])

  let _ = s.click("sort")
  s.play("09-sort", [0])

  let _ = s.click("eqb")
  s.play("10-fold-eq", [0, 100, 300])

  let _ = s.click("eqb")
  s.play("11-unfold-eq", [0, 300])

  let _ = s.click("pause")
  s.play("12-pause", [0, 300, 800])

  let _ = s.key("v")
  s.play("13-stop", [0, 600, 1500])
}

///|
fn main {
  @demos.run_app(
    amp_app(),
    title="Lagoon",
    width=560,
    height=700,
    theme=demo_theme(),
    story=story,
  )
}
