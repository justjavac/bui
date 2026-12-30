// Clock: a Soft UI dual-phone clock / alarms / stopwatch / timer app with two
// looks (Soft Light and Night Knob) cross-fading into each other. Port of
// upstream demos/src/bin/clock.rs to typed Style + @ui + kit_canvas.

using @ui {type Html}
using @style {type Style, type Color, type Dim, type Edge, type Transform}

///|
const DESIGN_W : Double = 1240.0

///|
const DESIGN_H : Double = 860.0

///|
const ARC_FROM : Double = -135.0

///|
const ARC_SWEEP : Double = 270.0

///|
const KNOB_TRAVEL : Double = 300.0

/// Wall-clock start is pinned to 10:10:10 so headless baselines are deterministic.
const START_DAY_SECONDS : Double = 36610.0

///|
#derive(Eq)
priv enum Tab {
  TabClock
  TabAlarms
  TabWatch
  TabTimer
}

///|
fn tabs_all() -> Array[Tab] {
  [TabClock, TabAlarms, TabWatch, TabTimer]
}

///|
fn tab_index(t : Tab) -> Int {
  match t {
    TabClock => 0
    TabAlarms => 1
    TabWatch => 2
    TabTimer => 3
  }
}

///|
priv enum Icon {
  ITab(Tab)
  IGear
  IPower
  IMinus
  IPlus
}

///|
#derive(Eq)
priv struct Alarm {
  mins : Int
  label : String
  on : Bool
}

///|
#derive(Eq)
priv struct Watch {
  since : Double?
  banked : Double
  laps : Array[Double]
}

///|
#derive(Eq)
priv struct Model {
  dark : Bool
  theme_mix : Double
  tabs : Array[Tab]
  alarms : Array[Alarm]
  watch : Watch
  timer : @demos.Dial
  ends : Double?
  rang : Int
  now_s : Double
  last_now_s : Double
}

///|
priv enum Msg {
  Frame
  ToggleTheme(Bool)
  ToggleTab(Int, Tab)
  ToggleAlarm(Int)
  ToggleWatch
  LapOrReset
  RunTimer
  StepTimer(Double)
  TimerChanged(@demos.Dial)
  KeyPressed(String)
}

// ---- pure state & formatting ------------------------------------------------

///|
fn initial_model() -> Model {
  {
    dark: false,
    theme_mix: 0.0,
    tabs: [TabClock, TabWatch],
    alarms: [
      { mins: 5 * 60, label: "Run club", on: true },
      { mins: 6 * 60, label: "Wake up", on: false },
      { mins: 7 * 60 + 30, label: "Stand-up", on: true },
      { mins: 22 * 60 + 45, label: "Wind down", on: false },
    ],
    watch: { since: None, banked: 0.0, laps: [] },
    timer: @demos.Dial::new(25.0 / 60.0),
    ends: None,
    rang: 0,
    now_s: 0.0,
    last_now_s: 0.0,
  }
}

///|
fn pad2(n : Int) -> String {
  if n < 10 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
fn rem_d(x : Double, m : Double) -> Double {
  x - @math.floor(x / m) * m
}

///|
fn day_seconds(m : Model) -> Double {
  rem_d(START_DAY_SECONDS + m.now_s, 86400.0)
}

///|
fn watch_elapsed(w : Watch, now : Double) -> Double {
  let extra = match w.since {
    Some(s) => now - s
    None => 0.0
  }
  w.banked + extra
}

/// `mm:ss.cs`, or `h:mm:ss` past an hour.
fn stopwatch(secs : Double) -> String {
  if secs <= 0.0 {
    return "00:00.00"
  }
  let cs = (secs * 100.0).to_int()
  let m = cs / 6000
  let s = cs / 100 % 60
  let c = cs % 100
  if m >= 60 {
    (m / 60).to_string() + ":" + pad2(m % 60) + ":" + pad2(s)
  } else {
    pad2(m) + ":" + pad2(s) + "." + pad2(c)
  }
}

///|
fn next_alarm(alarms : Array[Alarm], day : Double) -> Int? {
  let now_min = (day / 60.0).to_int() % 1440
  let mut best : Int? = None
  for a in alarms {
    if a.on {
      let d = (a.mins + 1440 - now_min) % 1440
      match best {
        Some(b) => if d < b { best = Some(d) }
        None => best = Some(d)
      }
    }
  }
  best
}

///|
fn next_alarm_text(alarms : Array[Alarm], day : Double) -> String {
  match next_alarm(alarms, day) {
    Some(mins) => "Next alarm in " + (mins / 60).to_string() + "h " + pad2(mins % 60) + "m"
    None => "No alarms set"
  }
}

///|
fn step_timer_value(v : Double, minutes : Double) -> Double {
  ((@demos.round_int(v * 60.0).to_double() + minutes) / 60.0).clamp(min=0.0, max=1.0)
}

///|
fn timer_turned_value(v : Double) -> Double {
  (@demos.round_int(v * 60.0).to_double() / 60.0).clamp(min=0.0, max=1.0)
}

///|
fn toggle_watch_model(m : Model) -> (Model, @cmd.Cmd) {
  let now = @demos.now()
  match m.watch.since {
    Some(s) =>
      (
        {
          ..m,
          watch: { ..m.watch, since: None, banked: m.watch.banked + (now - s) },
          now_s: now,
        },
        @cmd.none,
      )
    None =>
      ({ ..m, watch: { ..m.watch, since: Some(now) }, now_s: now }, @cmd.none)
  }
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => {
      let now = @demos.now()
      let dt = (now - m.last_now_s).clamp(min=0.0, max=0.1)
      let target = if m.dark { 1.0 } else { 0.0 }
      let mut mix = @demos.approach(m.theme_mix, target, 9.0, dt)
      if (mix - target).abs() < 0.001 {
        mix = target
      }
      let mut ends = m.ends
      let mut timer = m.timer
      let mut rang = m.rang
      match m.ends {
        Some(end) =>
          if now >= end {
            ends = None
            timer = m.timer.with_value(0.0)
            rang = m.rang + 1
          } else {
            timer = m.timer.with_value((end - now) / 3600.0)
          }
        None => ()
      }
      (
        {
          ..m,
          theme_mix: mix,
          ends,
          timer,
          rang,
          now_s: now,
          last_now_s: now,
        },
        @cmd.none,
      )
    }
    ToggleTheme(dark) => ({ ..m, dark }, @cmd.none)
    ToggleTab(card, tab) => {
      if m.tabs[card] == tab {
        (m, @cmd.none)
      } else {
        let tabs = m.tabs.copy()
        tabs[card] = tab
        ({ ..m, tabs }, @cmd.none)
      }
    }
    ToggleAlarm(k) => {
      let alarms = m.alarms.copy()
      let a = alarms[k]
      alarms[k] = { ..a, on: !a.on }
      ({ ..m, alarms }, @cmd.none)
    }
    ToggleWatch => toggle_watch_model(m)
    LapOrReset => {
      let now = @demos.now()
      match m.watch.since {
        Some(_) => {
          let laps = m.watch.laps.copy()
          laps.push(watch_elapsed(m.watch, now))
          ({ ..m, watch: { ..m.watch, laps }, now_s: now }, @cmd.none)
        }
        None =>
          (
            { ..m, watch: { since: None, banked: 0.0, laps: [] }, now_s: now },
            @cmd.none,
          )
      }
    }
    RunTimer => {
      let now = @demos.now()
      match m.ends {
        Some(_) => ({ ..m, ends: None, now_s: now }, @cmd.none)
        None =>
          if m.timer.value > 0.0 {
            ({ ..m, ends: Some(now + m.timer.value * 3600.0), now_s: now }, @cmd.none)
          } else {
            ({ ..m, now_s: now }, @cmd.none)
          }
      }
    }
    StepTimer(minutes) => {
      let v = step_timer_value(m.timer.value, minutes)
      ({ ..m, ends: None, timer: m.timer.with_value(v) }, @cmd.none)
    }
    TimerChanged(nd) =>
      ({ ..m, ends: None, timer: nd.with_value(timer_turned_value(nd.value)) }, @cmd.none)
    KeyPressed(key) =>
      if key == "t" || key == "T" {
        ({ ..m, dark: !m.dark }, @cmd.none)
      } else if key == "space" || key == " " {
        toggle_watch_model(m)
      } else {
        (m, @cmd.none)
      }
  }
}

///|
fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(KeyPressed(k.key())) })),
  ])
}

// ---- palettes ----------------------------------------------------------------

priv struct Pal {
  ink : @kit.Rgba
  mute : @kit.Rgba
  accent : @kit.Rgba
  hand : @kit.Rgba
  minute : @kit.Rgba
  card : @kit.Rgba
  track : @kit.Rgba
}

///|
fn pal_at(k : Double) -> Pal {
  {
    ink: @demos.mix_rgba(@demos.rgb(0x2a3a58), @demos.rgb(0xeef2f7), k),
    mute: @demos.mix_rgba(@demos.rgb(0xa3b0c2), @demos.rgb(0x56616e), k),
    accent: @demos.mix_rgba(@demos.rgb(0x3e63f2), @demos.rgb(0xff7a1a), k),
    hand: @demos.mix_rgba(@demos.rgb(0xec4d5c), @demos.rgb(0xff7a1a), k),
    minute: @demos.mix_rgba(@demos.rgb(0x6b7a92), @demos.rgb(0xaab4c2), k),
    card: @demos.mix_rgba(@demos.rgb(0xe6edf6), @demos.rgb(0x2b3440), k),
    track: @demos.mix_rgba(@demos.rgb(0xd2dbe7), @demos.rgb(0x1f262f), k),
  }
}

priv struct Skin {
  card : Color
  hi : Color
  lo : Color
  ink : Color
  mute : Color
  accent : Color
  deep : Color
  nub : Color
  red : Color
  k1 : Color
  k2 : Color
  gloss : Color
  bg0 : Color
  bg1 : Color
  bg2 : Color
}

///|
fn mix_color(a : Color, b : Color, k : Double) -> Color {
  let u = k.clamp(min=0.0, max=1.0)
  let ch = fn(x : Int, y : Int) -> Int {
    (x.to_double() + (y.to_double() - x.to_double()) * u + 0.5).to_int()
  }
  Color::rgba(ch(a.r, b.r), ch(a.g, b.g), ch(a.b, b.b), a.a + (b.a - a.a) * u)
}

///|
fn skin_at(k : Double) -> Skin {
  let m = fn(a : Color, b : Color) -> Color { mix_color(a, b, k) }
  {
    card: m(Color::rgb(0xe6, 0xed, 0xf6), Color::rgb(0x2b, 0x34, 0x40)),
    hi: m(Color::rgba(255, 255, 255, 0.95), Color::rgba(255, 255, 255, 0.06)),
    lo: m(Color::rgba(150, 166, 190, 0.55), Color::rgba(0, 0, 0, 0.5)),
    ink: m(Color::rgb(0x2a, 0x3a, 0x58), Color::rgb(0xee, 0xf2, 0xf7)),
    mute: m(Color::rgb(0x8b, 0x9a, 0xb0), Color::rgb(0x7f, 0x8b, 0x99)),
    accent: m(Color::rgb(0x3e, 0x63, 0xf2), Color::rgb(0xff, 0x7a, 0x1a)),
    deep: m(Color::rgb(0x2c, 0x3d, 0x60), Color::rgb(0xff, 0x7a, 0x1a)),
    nub: m(Color::rgb(0xf4, 0xf7, 0xfb), Color::rgb(0x47, 0x52, 0x5f)),
    red: m(Color::rgb(0xec, 0x4d, 0x5c), Color::rgb(0xff, 0x7a, 0x1a)),
    k1: m(Color::rgb(0xf3, 0xf6, 0xfb), Color::rgb(0x5b, 0x68, 0x78)),
    k2: m(Color::rgb(0xd3, 0xdc, 0xe9), Color::rgb(0x1f, 0x26, 0x2f)),
    gloss: m(Color::rgba(255, 255, 255, 0.9), Color::rgba(200, 220, 255, 0.32)),
    bg0: m(Color::rgb(0xe9, 0xef, 0xf7), Color::rgb(0x27, 0x30, 0x3b)),
    bg1: m(Color::rgb(0xd5, 0xdf, 0xec), Color::rgb(0x1d, 0x24, 0x2d)),
    bg2: m(Color::rgb(0xc4, 0xd1, 0xe2), Color::rgb(0x16, 0x1b, 0x22)),
  }
}

// ---- styles ------------------------------------------------------------------

///|
fn abs_at(x : Double, y : Double, w : Double, h : Double) -> Style {
  Style::new().absolute().left(x).top(y).width(w).height(h)
}

///|
fn sh(x : Double, y : Double, blur : Double, c : Color, inset? : Bool) -> @style.Shadow {
  @style.Shadow::new(x=x, y=y, blur=blur, color=c, inset=inset.unwrap_or(false))
}

///|
fn neu_shadows(skin : Skin) -> Array[@style.Shadow] {
  [sh(-6.0, -6.0, 14.0, skin.hi), sh(8.0, 8.0, 18.0, skin.lo)]
}

///|
fn big_neu_shadows(skin : Skin) -> Array[@style.Shadow] {
  [sh(-14.0, -14.0, 34.0, skin.hi), sh(18.0, 18.0, 40.0, skin.lo)]
}

///|
fn inner_disc_shadows(skin : Skin) -> Array[@style.Shadow] {
  [sh(-6.0, -6.0, 14.0, skin.hi), sh(10.0, 10.0, 22.0, skin.lo)]
}

///|
fn pit_shadows(skin : Skin, offset : Double, blur : Double) -> Array[@style.Shadow] {
  [
    sh(offset, offset, blur, skin.lo, inset=true),
    sh(-offset, -offset, blur, skin.hi, inset=true),
  ]
}

///|
fn press_shadows(skin : Skin) -> Array[@style.Shadow] {
  [
    sh(4.0, 4.0, 10.0, skin.lo, inset=true),
    sh(-4.0, -4.0, 10.0, skin.hi, inset=true),
  ]
}

///|
fn ty(y : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(y))])
}

///|
fn tx(x : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(x))])
}

///|
fn kf_slide(name : String, from_y : Double) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(ty(from_y))),
    (1.0, Style::new().opacity(1.0).transform(ty(0.0))),
  ])
}

///|
fn anim_ms(
  kf : @style.Keyframes,
  ms : Int,
  delay? : Int,
  iters? : Double,
  fill? : @style.FillMode,
) -> @style.Animation {
  @style.Animation::new(
    kf,
    ms,
    easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
    delay_ms=delay.unwrap_or(0),
    iterations=iters.unwrap_or(1.0),
    direction=@style.AnimDirection::Normal,
    fill_mode=fill.unwrap_or(@style.FillMode::Backwards),
  )
}

///|
fn press_style(skin : Skin) -> Style {
  Style::new().scale(0.96).shadows(press_shadows(skin))
}

///|
/// Upstream `.neu` CSS transition: `background-color, box-shadow` 500ms and
/// `transform` 160ms, all `cubic-bezier(0.2, 0, 0, 1)`.
fn neu_transitions() -> Array[@style.Transition] {
  let e = @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
  [
    @style.Transition::new("background-color", 500, easing=e),
    @style.Transition::new("box-shadow", 500, easing=e),
    @style.Transition::new("transform", 160, easing=e),
  ]
}

///|
/// Upstream `.pit` CSS transition: `background-color, box-shadow` 500ms ease.
fn pit_transitions() -> Array[@style.Transition] {
  [
    @style.Transition::new("background-color", 500),
    @style.Transition::new("box-shadow", 500),
  ]
}

///|
fn round_style(skin : Skin, x : Double, y : Double, d : Double) -> Style {
  abs_at(x, y, d, d)
    .bg(skin.card)
    .radius(d / 2.0)
    .shadows(neu_shadows(skin))
    .transition(neu_transitions())
    .active(press_style(skin))
}

///|
fn btn_style(skin : Skin, x : Double, warn : Bool) -> Style {
  abs_at(x, 462.0, 148.0, 58.0)
    .bg(skin.card)
    .radius(20.0)
    .shadows(neu_shadows(skin))
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .font_size(18.0)
    .font_weight(600.0)
    .color(if warn { skin.red } else { skin.ink })
    .transition(neu_transitions())
    .active(press_style(skin))
}

///|
fn centered_text(w : Double, text : String, st : Style) -> Html {
  @html.div(
    style=st.width(w).flex_row().justify(@style.Justify::Center).align(@style.Align::Center),
    text,
  )
}

///|
fn icon_style(x : Double, y : Double) -> Style {
  abs_at(x, y, 24.0, 24.0).pointer_events(false)
}

// ---- painted parts (Pen / kit_canvas) ----------------------------------------

///|
fn paint_icon(
  b : @demos.RectF,
  p : @demos.Painter,
  kind : Icon,
  color : @kit.Rgba,
  solid : @kit.Rgba?,
) -> Unit {
  let pen = @demos.Pen::new(b, p, 24.0)
  let w = 1.8
  let clear = @demos.transparent()
  let body = fn(cx : Double, cy : Double, r : Double) {
    match solid {
      Some(_) => pen.disc(cx, cy, r, color, clear, 0.0)
      None => pen.disc(cx, cy, r, clear, color, w)
    }
  }
  let hands = match solid {
    Some(sc) => sc
    None => color
  }
  match kind {
    ITab(TabClock) => {
      body(12.0, 12.0, 9.5)
      pen.line([(12.0, 6.5), (12.0, 12.0), (16.0, 12.0)], hands, w)
    }
    ITab(TabAlarms) => {
      body(12.0, 13.0, 8.5)
      pen.line([(12.0, 9.0), (12.0, 13.0), (15.0, 15.0)], hands, w)
      pen.line([(3.5, 6.5), (7.0, 3.5)], color, w)
      pen.line([(20.5, 6.5), (17.0, 3.5)], color, w)
    }
    ITab(TabWatch) => {
      body(12.0, 13.5, 8.5)
      pen.line([(12.0, 5.0), (12.0, 2.5)], color, w)
      pen.line([(9.5, 2.0), (14.5, 2.0)], color, w)
      pen.line([(12.0, 13.5), (15.0, 10.5)], hands, w)
    }
    ITab(TabTimer) => {
      if solid is Some(_) {
        pen.disc(12.0, 12.0, 9.5, color, clear, 0.0)
      } else {
        pen.arc(12.0, 12.0, 9.5, 30.0, 360.0, color, w)
      }
      pen.line([(12.0, 12.0), (16.5, 7.5)], hands, w)
    }
    IGear => {
      pen.disc(12.0, 12.0, 3.2, clear, color, w)
      pen.disc(12.0, 12.0, 7.0, clear, color, w)
      for i = 0; i < 8; i = i + 1 {
        pen.ray(12.0, 12.0, i.to_double() * 45.0, 7.0, 10.0, color, 2.6)
      }
    }
    IPower => {
      pen.arc(12.0, 13.0, 8.0, 35.0, 325.0, color, w)
      pen.line([(12.0, 3.0), (12.0, 11.0)], color, w)
    }
    IMinus => pen.line([(6.0, 12.0), (18.0, 12.0)], color, w)
    IPlus => {
      pen.line([(6.0, 12.0), (18.0, 12.0)], color, w)
      pen.line([(12.0, 6.0), (12.0, 18.0)], color, w)
    }
  }
}

///|
fn icon_view(
  cid : String,
  kind : Icon,
  color : @kit.Rgba,
  solid : @kit.Rgba?,
  x : Double,
  y : Double,
) -> Html {
  @demos.kit_canvas(
    cid,
    fn(b, p) { paint_icon(b, p, kind, color, solid) },
    style=icon_style(x, y),
  )
}

///|
fn paint_clock_face(
  b : @demos.RectF,
  p : @demos.Painter,
  pal : Pal,
  day : Double,
) -> Unit {
  let pen = @demos.Pen::new(b, p, 300.0)
  for q = 0; q < 4; q = q + 1 {
    pen.ray(150.0, 150.0, q.to_double() * 90.0, 124.0, 140.0, pal.mute, 2.4)
  }
  let h = rem_d(day / 3600.0, 12.0)
  let m = rem_d(day / 60.0, 60.0)
  let s = rem_d(day, 60.0)
  pen.ray(150.0, 150.0, h * 30.0, -6.0, 52.0, pal.ink, 4.0)
  pen.ray(150.0, 150.0, m * 6.0, -8.0, 84.0, pal.minute, 3.0)
  pen.ray(150.0, 150.0, s * 6.0, -18.0, 118.0, pal.hand, 2.2)
  pen.disc(150.0, 150.0, 4.5, pal.hand, @demos.transparent(), 0.0)
}

///|
fn paint_watch_ring(
  b : @demos.RectF,
  p : @demos.Painter,
  pal : Pal,
  e : Double,
) -> Unit {
  let pen = @demos.Pen::new(b, p, 300.0)
  let lit = rem_d(e, 60.0)
  for i = 0; i < 60; i = i + 1 {
    let on = i.to_double() < lit
    let long = i % 5 == 0
    pen.ray(
      150.0,
      150.0,
      i.to_double() * 6.0,
      if long { 116.0 } else { 121.0 },
      134.0,
      if on { pal.accent } else { pal.mute },
      if long { 2.4 } else { 1.6 },
    )
  }
  pen.ray(150.0, 150.0, lit * 6.0, 140.0, 141.0, pal.accent, 6.0)
}

///|
fn paint_timer_arc(
  b : @demos.RectF,
  p : @demos.Painter,
  pal : Pal,
  v : Double,
) -> Unit {
  let pen = @demos.Pen::new(b, p, 320.0)
  pen.arc(160.0, 160.0, 136.0, ARC_FROM, ARC_FROM + ARC_SWEEP, pal.track, 5.0)
  for i = 0; i <= 12; i = i + 1 {
    pen.ray(
      160.0,
      160.0,
      ARC_FROM + i.to_double() * ARC_SWEEP / 12.0,
      150.0,
      if i % 3 == 0 { 158.0 } else { 154.0 },
      pal.mute,
      1.6,
    )
  }
  pen.glow_arc(
    160.0,
    160.0,
    136.0,
    ARC_FROM,
    ARC_FROM + ARC_SWEEP * v,
    pal.accent,
    4.0,
    3,
  )
}

// ---- views -------------------------------------------------------------------

///|
fn view_shell(card : Int, tab : Tab, kids : Array[Html]) -> Html {
  @html.div(
    id="view" + card.to_string() + "-" + tab_index(tab).to_string(),
    style=abs_at(0.0, 0.0, 380.0, 680.0)
      .animation(
        anim_ms(
          kf_slide("swap-" + card.to_string() + "-" + tab_index(tab).to_string(), 8.0),
          320,
        ),
      ),
    kids,
  )
}

///|
fn alarm_row(
  m : Model,
  card : Int,
  k : Int,
  top : Double,
  delay_idx : Int,
  skin : Skin,
  emit : @cmd.Emit[Msg],
) -> Html {
  let a = m.alarms[k]
  let h = a.mins / 60
  let mm = a.mins % 60
  let h12 = if h % 12 == 0 { 12 } else { h % 12 }
  let ampm = if h < 12 { "am" } else { "pm" }
  let rim_outer = @html.div(
    style=abs_at(1.0, 1.0, 94.0, 44.0)
      .radius(22.0)
      .border(
        @style.Border::new(1.5, mix_color(skin.card, skin.lo, 0.55)).radius(22.0),
      )
      .pointer_events(false),
    "",
  )
  let rim_inner = @html.div(
    style=abs_at(3.0, 3.0, 90.0, 40.0)
      .radius(20.0)
      .border(@style.Border::new(1.0, skin.hi).radius(20.0))
      .pointer_events(false),
    "",
  )
  let nub_dx = if a.on { 50.0 } else { 0.0 }
  let nub_style = abs_at(4.0, 4.0, 38.0, 38.0)
    .bg(if a.on { skin.deep } else { skin.nub })
    .radius(19.0)
    .shadows([sh(3.0, 3.0, 8.0, skin.lo), sh(-2.0, -2.0, 6.0, skin.hi)])
    .transform(tx(nub_dx))
    .transition([
      @style.Transition::new(
        "transform",
        420,
        easing=@style.Easing::CubicBezier(0.34, 1.56, 0.64, 1.0),
      ),
      @style.Transition::new(
        "background-color",
        300,
        easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
      ),
    ])
  @html.div(
    style=abs_at(34.0, top, 312.0, 76.0)
      .bg(skin.card)
      .radius(24.0)
      .shadows(neu_shadows(skin))
      .transition(neu_transitions())
      .animation(anim_ms(kf_slide("rise", 24.0), 500, delay=120 + delay_idx * 70)),
    [
      @html.div(
        style=abs_at(24.0, 10.0, 180.0, 38.0)
          .flex_row()
          .align(@style.Align::Baseline)
          .opacity(if a.on { 1.0 } else { 0.45 })
          .transition([@style.Transition::new("opacity", 300)]),
        [
          @html.span(
            style=Style::new()
              .font_size(28.0)
              .font_weight(600.0)
              .color(skin.ink),
            h12.to_string() + ":" + pad2(mm),
          ),
          @html.span(
            style=Style::new()
              .font_size(15.0)
              .font_weight(400.0)
              .color(skin.mute)
              .margin(Edge::trbl(0.0, 0.0, 0.0, 6.0)),
            ampm,
          ),
        ],
      ),
      @html.div(
        style=abs_at(25.0, 50.0, 170.0, 20.0)
          .font_size(11.0)
          .color(skin.mute)
          .letter_spacing(0.4)
          .white_space(@style.WhiteSpace::NoWrap),
        a.label,
      ),
      @html.div(
        id="tog" + card.to_string() + "-" + k.to_string(),
        style=abs_at(198.0, 15.0, 96.0, 46.0)
          .bg(skin.card)
          .radius(23.0)
          .shadows(pit_shadows(skin, 3.0, 8.0))
          .transition([
            @style.Transition::new("background-color", 300),
            @style.Transition::new("box-shadow", 300),
          ]),
        on_click=emit(ToggleAlarm(k)),
        [rim_outer, rim_inner, @html.div(style=nub_style, "")],
      ),
    ],
  )
}

///|
fn clock_view(
  m : Model,
  card : Int,
  skin : Skin,
  pal : Pal,
  day : Double,
  emit : @cmd.Emit[Msg],
) -> Html {
  let face = @html.div(
    style=abs_at(40.0, 130.0, 300.0, 300.0)
      .bg(skin.card)
      .radius(150.0)
      .shadows(big_neu_shadows(skin))
      .transition(neu_transitions()),
    [
      @html.div(
        style=abs_at(75.0, 75.0, 150.0, 150.0)
          .bg(skin.card)
          .radius(75.0)
          .shadows(inner_disc_shadows(skin))
          .transition(pit_transitions()),
        "",
      ),
      @demos.kit_canvas(
        "clock-face-" + card.to_string(),
        fn(b, p) { paint_clock_face(b, p, pal, day) },
        style=abs_at(0.0, 0.0, 300.0, 300.0).pointer_events(false),
      ),
    ],
  )
  view_shell(card, TabClock, [
    face,
    alarm_row(m, card, 0, 470.0, 0, skin, emit),
    alarm_row(m, card, 1, 562.0, 1, skin, emit),
  ])
}

///|
fn alarms_view(
  m : Model,
  card : Int,
  skin : Skin,
  emit : @cmd.Emit[Msg],
) -> Html {
  let kids : Array[Html] = []
  for k = 0; k < m.alarms.length(); k = k + 1 {
    kids.push(alarm_row(m, card, k, 140.0 + k.to_double() * 92.0, k, skin, emit))
  }
  view_shell(card, TabAlarms, kids)
}

///|
fn watch_view(
  m : Model,
  card : Int,
  skin : Skin,
  pal : Pal,
  emit : @cmd.Emit[Msg],
) -> Html {
  let e = watch_elapsed(m.watch, m.now_s)
  let running = m.watch.since is Some(_)
  let status = if running { "running" } else if e > 0.0 { "paused" } else { "ready" }
  let face = @html.div(
    style=abs_at(40.0, 130.0, 300.0, 300.0)
      .bg(skin.card)
      .radius(150.0)
      .shadows(big_neu_shadows(skin))
      .transition(neu_transitions()),
    [
      @demos.kit_canvas(
        "watch-ring-" + card.to_string(),
        fn(b, p) { paint_watch_ring(b, p, pal, e) },
        style=abs_at(0.0, 0.0, 300.0, 300.0).pointer_events(false),
      ),
      @html.div(style=abs_at(0.0, 120.0, 300.0, 90.0).flex_col(), [
        centered_text(
          300.0,
          stopwatch(e),
          Style::new()
            .font_size(40.0)
            .font_weight(700.0)
            .letter_spacing(-0.5)
            .color(skin.ink)
            .line_height(1.15),
        ),
        centered_text(
          300.0,
          status,
          Style::new()
            .font_size(13.0)
            .font_weight(400.0)
            .letter_spacing(0.5)
            .color(skin.mute)
            .margin(Edge::trbl(4.0, 0.0, 0.0, 0.0)),
        ),
      ]),
    ],
  )
  let kids : Array[Html] = [
    face,
    @html.div(
      id="start" + card.to_string(),
      style=btn_style(skin, 34.0, false),
      on_click=emit(ToggleWatch),
      if running { "Stop" } else { "Start" },
    ),
    @html.div(
      id="lap" + card.to_string(),
      style=btn_style(skin, 198.0, !running),
      on_click=emit(LapOrReset),
      if running { "Lap" } else { "Reset" },
    ),
  ]
  let laps = m.watch.laps
  for row = 0; row < 2; row = row + 1 {
    let i = laps.length() - 1 - row
    if i >= 0 {
      let split = laps[i] - (if i > 0 { laps[i - 1] } else { 0.0 })
      kids.push(
        @html.div(
          id="lap" + card.to_string() + "-" + i.to_string(),
          style=abs_at(34.0, 540.0 + row.to_double() * 68.0, 312.0, 56.0)
            .bg(skin.card)
            .radius(20.0)
            .shadows(neu_shadows(skin))
            .transition(neu_transitions())
            .animation(
              anim_ms(
                kf_slide(
                  "lapin-" + i.to_string() + "-" + row.to_string(),
                  -14.0,
                ),
                380,
              ),
            ),
          [
            @html.b(
              style=abs_at(22.0, 13.0, 26.0, 30.0)
                .font_size(22.0)
                .font_weight(700.0)
                .color(skin.ink),
              (i + 1).to_string(),
            ),
            @html.span(
              style=abs_at(50.0, 20.0, 60.0, 24.0)
                .font_size(14.0)
                .color(skin.mute),
              "Lap",
            ),
            @html.div(
              style=abs_at(90.0, 16.0, 200.0, 28.0)
                .flex_row()
                .justify(@style.Justify::End)
                .font_size(18.0)
                .font_weight(600.0)
                .color(skin.ink),
              stopwatch(split),
            ),
          ],
        ),
      )
    }
  }
  view_shell(card, TabWatch, kids)
}

///|
fn timer_view(
  m : Model,
  card : Int,
  skin : Skin,
  pal : Pal,
  emit : @cmd.Emit[Msg],
) -> Html {
  let v = m.timer.value
  let secs = @demos.round_int(v * 3600.0)
  let big_text = pad2(secs / 60) + ":" + pad2(secs % 60)
  let running = m.ends is Some(_)
  let hint = if running {
    "counting down · drag to pause"
  } else {
    "drag the knob · scroll to fine-tune"
  }
  let dial_kids : Array[Html] = [
    @demos.kit_canvas(
      "timer-arc-" + card.to_string(),
      fn(b, p) { paint_timer_arc(b, p, pal, v) },
      style=abs_at(0.0, 0.0, 320.0, 320.0).pointer_events(false),
    ),
    @html.div(
      id="knob" + card.to_string(),
      style=abs_at(80.0, 80.0, 160.0, 160.0)
        .radius(80.0)
        .bg_paint(
          @style.Paint::LinearGradient(150.0, [
            { offset: 0.0, color: skin.k1 },
            { offset: 1.0, color: skin.k2 },
          ]),
        )
        .shadows([
          sh(0.0, 26.0, 40.0, skin.lo),
          sh(-8.0, -8.0, 20.0, skin.hi),
          sh(0.0, 2.0, 2.0, Color::rgba(255, 255, 255, 0.18), inset=true),
        ])
        .transition([
          @style.Transition::new("box-shadow", 200),
          @style.Transition::new("transform", 200),
        ])
        .when(m.timer.dragging(), Style::new().transform(Transform::scale(0.98))),
      attrs=@demos.dial_attrs(
        m.timer,
        @demos.DialAxis::Up,
        KNOB_TRAVEL,
        fn(nd : @demos.Dial) { emit(TimerChanged(nd)) },
      ),
      [
        @html.div(
          style=abs_at(24.0, 6.0, 112.0, 66.0)
            .bg_paint(
              @style.Paint::RadialGradient(50.0, 50.0, 100.0, [
                { offset: 0.0, color: skin.gloss },
                { offset: 0.7, color: skin.gloss.with_alpha(0.0) },
                { offset: 1.0, color: skin.gloss.with_alpha(0.0) },
              ]),
            )
            .pointer_events(false),
          "",
        ),
        @html.div(
          style=abs_at(0.0, 0.0, 160.0, 160.0)
            .rotate(ARC_FROM + ARC_SWEEP * v)
            .transform_origin(@style.Origin::center())
            .pointer_events(false),
          [
            @html.div(
              style=abs_at(74.0, 14.0, 12.0, 12.0)
                .radius(6.0)
                .bg(skin.accent)
                .shadow(@style.Shadow::new(x=0.0, y=0.0, blur=10.0, color=skin.accent)),
              "",
            ),
          ],
        ),
      ],
    ),
  ]
  if m.rang > 0 {
    dial_kids.push(
      @html.div(
        id="ring" + m.rang.to_string(),
        style=abs_at(20.0, 20.0, 280.0, 280.0)
          .radius(140.0)
          .border(@style.Border::new(3.0, skin.accent).radius(140.0))
          .border_box()
          .opacity(0.0)
          .scale(1.0)
          .pointer_events(false)
          .animation(
            @style.Animation::new(
              @style.Keyframes::new("ping-" + m.rang.to_string(), [
                (0.0, Style::new().opacity(0.9).scale(1.0)),
                (1.0, Style::new().opacity(0.0).scale(1.3)),
              ]),
              900,
              easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
              iterations=3.0,
              fill_mode=@style.FillMode::None,
            ),
          ),
        "",
      ),
    )
  }
  let small_btn = fn(
    id_prefix : String,
    kind : Icon,
    cid : String,
    x : Double,
    y : Double,
    msg : Msg,
  ) -> Html {
    @html.div(
      id=id_prefix + card.to_string(),
      style=round_style(skin, x, y, 48.0),
      on_click=emit(msg),
      [icon_view(cid, kind, pal.ink, None, 12.0, 12.0)],
    )
  }
  view_shell(card, TabTimer, [
    centered_text(
      380.0,
      big_text,
      abs_at(0.0, 115.0, 380.0, 86.0)
        .font_size(68.0)
        .font_weight(700.0)
        .letter_spacing(-2.0)
        .color(skin.accent)
        .transition([@style.Transition::new("color", 500)]),
    ),
    centered_text(
      380.0,
      hint,
      abs_at(0.0, 204.0, 380.0, 22.0)
        .font_size(13.0)
        .color(skin.mute),
    ),
    @html.div(style=abs_at(30.0, 236.0, 320.0, 320.0), dial_kids),
    small_btn(
      "minus",
      IMinus,
      "icon-minus-" + card.to_string(),
      34.0,
      250.0,
      StepTimer(-1.0),
    ),
    small_btn(
      "plus",
      IPlus,
      "icon-plus-" + card.to_string(),
      298.0,
      250.0,
      StepTimer(1.0),
    ),
    @html.div(
      id="power" + card.to_string(),
      style=round_style(skin, 162.0, 586.0, 56.0),
      on_click=emit(RunTimer),
      [
        icon_view(
          "icon-power-" + card.to_string(),
          IPower,
          if running { pal.accent } else { pal.ink },
          None,
          16.0,
          16.0,
        ),
      ],
    ),
  ])
}

///|
fn phone_view(
  m : Model,
  card : Int,
  x : Double,
  y : Double,
  skin : Skin,
  pal : Pal,
  day : Double,
  emit : @cmd.Emit[Msg],
) -> Html {
  let tab = m.tabs[card]
  let (title, sub) = match tab {
    TabClock => ("Clock", next_alarm_text(m.alarms, day))
    TabAlarms => {
      let mut on_count = 0
      for a in m.alarms {
        if a.on {
          on_count += 1
        }
      }
      ("Alarms", on_count.to_string() + " of " + m.alarms.length().to_string() + " on")
    }
    TabWatch => ("Stopwatch", m.watch.laps.length().to_string() + " laps")
    TabTimer => ("Timer", "Night knob · one hour dial")
  }
  let view = match tab {
    TabClock => clock_view(m, card, skin, pal, day, emit)
    TabAlarms => alarms_view(m, card, skin, emit)
    TabWatch => watch_view(m, card, skin, pal, emit)
    TabTimer => timer_view(m, card, skin, pal, emit)
  }
  let tab_kids : Array[Html] = []
  let all = tabs_all()
  for i = 0; i < all.length(); i = i + 1 {
    let t = all[i]
    let on = t == tab
    let icon_color = if on { pal.accent } else { pal.mute }
    let solid : @kit.Rgba? = if on { Some(pal.card) } else { None }
    let tstyle = Style::new()
      .relative()
      .width(64.0)
      .height(64.0)
      .bg(skin.card)
      .radius(22.0)
      .shrink(0.0)
      .shadows(if on { pit_shadows(skin, 5.0, 12.0) } else { neu_shadows(skin) })
      .transition(neu_transitions())
      .active(press_style(skin))
    let kids : Array[Html] = []
    if on {
      kids.push(
        @html.div(
          style=abs_at(2.0, 2.0, 60.0, 60.0)
            .radius(20.0)
            .border(
              @style.Border::new(1.5, mix_color(skin.card, skin.lo, 0.5)).radius(20.0),
            )
            .pointer_events(false),
          "",
        ),
      )
    }
    kids.push(
      icon_view(
        "icon-tab-" + card.to_string() + "-" + i.to_string(),
        ITab(t),
        icon_color,
        solid,
        20.0,
        20.0,
      ),
    )
    tab_kids.push(
      @html.div(
        id="tab" + card.to_string() + "-" + i.to_string(),
        style=tstyle,
        on_click=emit(ToggleTab(card, t)),
        kids,
      ),
    )
  }
  @html.div(
    style=abs_at(x, y, 380.0, 770.0)
      .bg(skin.card)
      .radius(52.0)
      .shadows(big_neu_shadows(skin))
      .transition(neu_transitions())
      .animation(anim_ms(kf_slide("rise", 24.0), 700, delay=card * 100)),
    [
      @html.div(
        style=abs_at(36.0, 40.0, 300.0, 46.0)
          .font_size(36.0)
          .font_weight(700.0)
          .letter_spacing(-0.5)
          .color(skin.ink),
        title,
      ),
      @html.div(
        style=abs_at(38.0, 88.0, 250.0, 22.0)
          .font_size(14.0)
          .color(skin.mute)
          .white_space(@style.WhiteSpace::NoWrap),
        sub,
      ),
      view,
      @html.div(
        id="gear" + card.to_string(),
        style=round_style(skin, 296.0, 32.0, 56.0),
        on_click=emit(ToggleTheme(!m.dark)),
        [
          icon_view(
            "icon-gear-" + card.to_string(),
            IGear,
            pal.mute,
            None,
            16.0,
            16.0,
          ),
        ],
      ),
      @html.div(
        style=abs_at(30.0, 680.0, 320.0, 64.0)
          .flex_row()
          .justify(@style.Justify::SpaceBetween)
          .align(@style.Align::Center),
        tab_kids,
      ),
    ],
  )
}

///|
fn side_view(
  id : String,
  text : String,
  x : Double,
  on : Bool,
  dark_target : Bool,
  skin : Skin,
  emit : @cmd.Emit[Msg],
) -> Html {
  @html.div(
    id=id,
    style=Style::new()
      .absolute()
      .left(x)
      .top(0.0)
      .width(60.0)
      .height(860.0)
      .flex_row()
      .justify(@style.Justify::Center)
      .align(@style.Align::Center),
    on_click=emit(ToggleTheme(dark_target)),
    [
      @html.span(
        style=Style::new()
          .white_space(@style.WhiteSpace::NoWrap)
          .font_size(15.0)
          .letter_spacing(1.0)
          .color(if on { skin.accent } else { skin.mute })
          .opacity(if on { 1.0 } else { 0.55 })
          .transform_origin(@style.Origin::center())
          .transform(Transform::rotate(-90.0))
          .transition([
            @style.Transition::new("opacity", 200),
            @style.Transition::new("color", 200),
          ])
          .hover(Style::new().opacity(1.0)),
        text,
      ),
    ],
  )
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let skin = skin_at(if m.dark { 1.0 } else { 0.0 })
  let pal = pal_at(m.theme_mix)
  let day = day_seconds(m)
  let body_attrs = @html.Attrs::build().on_mouse(
    "mouseup",
    @cmd.Emit(fn(_m : @common.Mouse) {
      if m.timer.dragging() {
        emit(TimerChanged(m.timer.release_drag()))
      } else {
        @cmd.none
      }
    }),
  )
  @html.body(
    style=Style::new()
      .width_dim(Dim::pct(100.0))
      .height_dim(Dim::pct(100.0))
      .overflow(@style.Overflow::Hidden)
      .margin(Edge::all(0.0))
      .bg(skin.bg0)
      .color(skin.ink)
      .font_size(14.0),
    attrs=body_attrs,
    [
      @html.div(
        style=Style::new()
          .absolute()
          .left(0.0)
          .top(0.0)
          .width_dim(Dim::pct(100.0))
          .height_dim(Dim::pct(100.0))
          .overflow(@style.Overflow::Hidden)
          .bg_paint(
            @style.Paint::LinearGradient(160.0, [
              { offset: 0.0, color: skin.bg0 },
              { offset: if m.dark { 0.55 } else { 0.6 }, color: skin.bg1 },
              { offset: 1.0, color: skin.bg2 },
            ]),
          )
          .color(skin.ink)
          .transition([@style.Transition::new("color", 500)]),
        [
          @html.div(
            style=abs_at(0.0, 0.0, DESIGN_W, DESIGN_H),
            [
              side_view("light", "Soft Light Style", 70.0, !m.dark, false, skin, emit),
              side_view("dark", "Night Knob Style", 1110.0, m.dark, true, skin, emit),
              phone_view(m, 0, 190.0, 40.0, skin, pal, day, emit),
              phone_view(m, 1, 670.0, 70.0, skin, pal, day, emit),
            ],
          ),
        ],
      ),
    ],
  )
}

///|
fn demo_theme() -> @style.Theme {
  { ..@style.Theme::light(), bg: Color::rgb(0xe9, 0xef, 0xf7), font_size: 14.0 }
}

///|
fn clock_app() -> @ui.App {
  @ui.elmish(
    model=initial_model(),
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit) },
  )
}

///|
fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 200, 400, 900])
  let _ = s.click("tog0-1")
  s.play("01-toggle", [0, 120, 240, 500])
  let _ = s.click("start1")
  s.play("02-stopwatch", [0, 1500, 3200])
  let _ = s.click("lap1")
  s.play("03-lap", [0, 120, 400, 2000])
  let _ = s.click("lap1")
  s.play("04-lap2", [0, 400])
  let _ = s.click("tab0-3")
  s.play("05-timer-tab", [0, 150, 400])
  s.drag_id("knob0", 0.0, -120.0, steps=4)
  s.play("06-knob-drag", [0, 300])
  let (kx, ky) = s.centre("knob0")
  let _ = s.wheel(kx, ky, 0.0, -3.0)
  s.play("07-knob-wheel", [0])
  let _ = s.click("gear0")
  s.play("08-dark", [0, 150, 300, 600])
  let _ = s.click("power0")
  s.play("09-run", [0, 2000])
  for _i = 0; _i < 60; _i = _i + 1 {
    let _ = s.click("minus0")
  }
  let _ = s.click("plus0")
  let _ = s.click("power0")
  s.play("10-ring", [0, 30000, 60200, 60600, 61400])
  let _ = s.click("tab1-1")
  s.play("11-alarms", [0, 400])
  let _ = s.click("tog1-2")
  s.play("12-toggle-dark", [0, 500])
  let _ = s.click("tab1-0")
  let _ = s.click("light")
  s.play("13-light", [0, 250, 700])
}

///|
fn main {
  @demos.run_app(
    clock_app(),
    title="BUI · Clock",
    width=1240,
    height=860,
    theme=demo_theme(),
    story=story,
  )
}
