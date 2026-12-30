// Headphones: a split light / dark controller for a pair of Bluetooth headphones.
// Port of upstream demos/src/bin/headphones.rs to typed `Style` + `@ui` + kit canvas.

///|
using @ui {type Html}

///|
using @style {type Style, type Color, type Edge, type Dim, type Transform}

///|
const DESIGN_W : Double = 1600.0

///|
const DESIGN_H : Double = 900.0

///|
const W : Double = 1484.0

///|
const INNER_H : Double = 764.0

///|
const FROM : Double = -135.0

///|
const SWEEP : Double = 270.0

///|
const ARC_R : Double = 186.0

///|
const DOT_R : Double = 152.0

///|
const TRACK_0 : Double = 612.0

///|
const TRACK_1 : Double = 872.0

///|
const GAIN_Y : Double = 372.0

///|
const MIX_Y : Double = 476.0

///|
const PASS_Y : Double = 738.0

///|
const KNOB_TRAVEL : Double = 320.0

///|
const GLIDE : Double = 0.7

///|
const LEFT : Int32 = 0

///|
const RIGHT : Int32 = 1

///|
const GAIN : Int32 = 2

///|
const MIX : Int32 = 3

///|
const LPASS : Int32 = 4

///|
const HPASS : Int32 = 5

///|
const SEAM : Int32 = 6

///|
const DIALS : Int32 = 7

///|
fn knobs() -> Array[(Double, Double)] {
  [(340.0, 400.0), (1144.0, 400.0)]
}

///|
priv struct Preset {
  name : String
  v : Array[Double]
}

///|
fn presets() -> Array[Preset] {
  [
    { name: "STUDIO", v: [0.62, 0.62, 0.5, 0.42, 0.08, 0.92], },
    { name: "BASS BOOST", v: [0.78, 0.74, 0.72, 0.66, 0.02, 0.58], },
    { name: "PODCAST", v: [0.48, 0.52, 0.4, 0.22, 0.28, 0.8], },
    { name: "NIGHT", v: [0.3, 0.3, 0.32, 0.5, 0.12, 0.66], },
  ]
}

///|
#derive(Eq)
priv struct Glide {
  from_v : Array[Double]
  to_v : Array[Double]
  at : Double
  secs : Double
}

///|
#derive(Eq)
priv enum Listen {
  Anc
  Ambient
}

///|
#derive(Eq)
priv enum Side {
  SLeft
  SRight
}

///|
#derive(Eq)
priv struct Model {
  d : Array[@demos.Dial]
  glide : Glide?
  preset : Int32
  picks : Int32
  from_side : Side
  link : Bool
  offset : Double
  listen : Listen
  spatial : Bool
  power : Bool
  now_s : Double
  hover_id : String
  press_id : String
}

///|
priv enum Msg {
  Frame
  DialChanged(Int32, @demos.Dial, Bool)
  ToggleLink
  ToggleSpatial
  TogglePower
  SetListen(Listen)
  Sync(Int32)
  StepPreset(Side)
  Key(String)
  Hover(String)
  Leave(String)
  Press(String)
  ReleasePress
}

// ---- pure state transitions (Phones methods) ---------------------------------

///|
fn model_values(m : Model) -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < DIALS; i = i + 1 {
    out.push(m.d[i].value)
  }
  out
}

///|
fn make_glide(
  m : Model,
  v6 : Array[Double],
  secs : Double,
  now : Double,
) -> Model {
  let from_v = model_values(m)
  let to_v = from_v.copy()
  for i = 0; i < 6; i = i + 1 {
    to_v[i] = v6[i]
  }
  { ..m, glide: Some({ from_v, to_v, at: now, secs, }), }
}

///|
fn glide_to(m : Model, v6 : Array[Double], secs : Double) -> Model {
  make_glide(m, v6, secs, @demos.now())
}

///|
fn init_model(now : Double) -> Model {
  let d : Array[@demos.Dial] = []
  for i = 0; i < DIALS; i = i + 1 {
    d.push(@demos.Dial::new(0.0))
  }
  d[LPASS] = d[LPASS].with_value(presets()[0].v[LPASS])
  d[HPASS] = d[HPASS].with_value(presets()[0].v[HPASS])
  let base : Model = {
    d,
    glide: None,
    preset: 0,
    picks: 0,
    from_side: SRight,
    link: false,
    offset: 0.0,
    listen: Anc,
    spatial: true,
    power: true,
    now_s: now,
    hover_id: "",
    press_id: "",
  }
  let m1 = make_glide(base, presets()[0].v, 1.4, now)
  match m1.glide {
    Some(g) => {
      let to_v = g.to_v.copy()
      to_v[SEAM] = 0.5
      { ..m1, glide: Some({ ..g, to_v, }), }
    }
    None => m1
  }
}

///|
fn step_preset(m : Model, to_side : Side) -> Model {
  let ps = presets()
  let n = ps.length()
  let next = (m.preset + (if to_side == SLeft { n - 1 } else { 1 })) % n
  let m1 = { ..m, preset: next, picks: m.picks + 1, from_side: to_side, }
  glide_to(m1, ps[next].v, GLIDE)
}

///|
fn follow(m : Model, i : Int32) -> Model {
  if m.link {
    let v = m.d[i].value
    let arr = m.d.copy()
    if i == LEFT {
      arr[RIGHT] = arr[RIGHT].with_value(v + m.offset)
    } else {
      arr[LEFT] = arr[LEFT].with_value(v - m.offset)
    }
    { ..m, d: arr, glide: None, }
  } else {
    { ..m, glide: None, }
  }
}

///|
fn toggle_link(m : Model) -> Model {
  { ..m, link: !m.link, offset: m.d[RIGHT].value - m.d[LEFT].value, }
}

///|
fn sync(m : Model, i : Int32) -> Model {
  let vals = model_values(m)
  let v : Array[Double] = []
  for k = 0; k < 6; k = k + 1 {
    v.push(vals[k])
  }
  v[1 - i] = v[i]
  glide_to({ ..m, offset: 0.0, }, v, GLIDE)
}

///|
fn toggle_power(m : Model) -> Model {
  let pw = !m.power
  let m1 = { ..m, power: pw, }
  if pw {
    let vals = model_values(m)
    let v : Array[Double] = []
    for k = 0; k < 6; k = k + 1 {
      v.push(vals[k])
    }
    let arr = m1.d.copy()
    arr[LEFT] = arr[LEFT].with_value(0.0)
    arr[RIGHT] = arr[RIGHT].with_value(0.0)
    glide_to({ ..m1, d: arr, }, v, 1.0)
  } else {
    m1
  }
}

///|
fn nudge(m : Model, by : Double) -> Model {
  let arr = m.d.copy()
  arr[LEFT] = arr[LEFT].with_value(arr[LEFT].value + by)
  arr[RIGHT] = arr[RIGHT].with_value(arr[RIGHT].value + by)
  { ..m, d: arr, glide: None, }
}

///|
fn key_model(m : Model, key : String) -> Model {
  match key {
    "Left" => step_preset(m, SLeft)
    "Right" => step_preset(m, SRight)
    "Up" => nudge(m, 0.04)
    "Down" => nudge(m, -0.04)
    "l" | "L" => toggle_link(m)
    "a" | "A" => { ..m, listen: if m.listen == Anc { Ambient } else { Anc }, }
    "s" | "S" => { ..m, spatial: !m.spatial, }
    "p" | "P" => toggle_power(m)
    _ => m
  }
}

///|
fn tick_model(m : Model, t : Double) -> Model {
  match m.glide {
    None => { ..m, now_s: t, }
    Some(g) => {
      let p = @demos.progress(t, g.at, g.at + g.secs)
      let k = if g.secs > 1.0 { @demos.expo_out(p) } else { @demos.ease_out(p) }
      let d = m.d.copy()
      for i = 0; i < DIALS; i = i + 1 {
        if !d[i].dragging() {
          d[i] = { ..d[i], value: @demos.lerp(g.from_v[i], g.to_v[i], k), }
        }
      }
      let ng = if t >= g.at + g.secs { None } else { Some(g) }
      { ..m, d, glide: ng, now_s: t, }
    }
  }
}

///|
fn level(m : Model, t : Double) -> (Double, Double) {
  if !m.power {
    return (0.0, 0.0)
  }
  let b = 1.0 - @demos.fract(t * 2.1)
  let beat = b * b * b
  let body = 0.45 + 0.25 * @math.sin(t * 7.3) * @math.cos(t * 1.7) + 0.3 * beat
  let gain = 0.6 + 0.8 * m.d[GAIN].value
  (
    (body * gain * m.d[LEFT].value * (0.92 + 0.08 * @math.sin(t * 13.0))).clamp(
      min=0.0,
      max=1.0,
    ),
    (body * gain * m.d[RIGHT].value * (0.92 + 0.08 * @math.cos(t * 11.0))).clamp(
      min=0.0,
      max=1.0,
    ),
  )
}

// ---- formatting & units ------------------------------------------------------

///|
fn hz(v : Double) -> String {
  let f = 20.0 * @math.pow(1000.0, v)
  if f >= 1000.0 {
    @demos.fmt_fixed(f / 1000.0, 1) + " kHz"
  } else {
    @demos.fmt_fixed(f, 0) + " Hz"
  }
}

///|
fn db(v : Double) -> String {
  if v <= 0.001 {
    "−∞ dB"
  } else {
    @demos.fmt_fixed(-48.0 * (1.0 - v), 1) + " dB"
  }
}

///|
fn kval_text(v : Double) -> String {
  @demos.fmt_fixed(v * 100.0, 0) + "%  ·  " + db(v)
}

///|
fn gain_read(v : Double) -> String {
  let g = -12.0 + 24.0 * v
  let s = if g >= 0.0 {
    "+" + @demos.fmt_fixed(g, 1)
  } else {
    @demos.fmt_fixed(g, 1)
  }
  s + " dB"
}

///|
fn fx(u : Double) -> Double {
  TRACK_0 + (TRACK_1 - TRACK_0) * u
}

///|
fn dmin(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn dmax(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

// ---- app plumbing ------------------------------------------------------------

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => (tick_model(m, @demos.now()), @cmd.none)
    DialChanged(i, nd, changed) => {
      let arr = m.d.copy()
      arr[i] = nd
      let m1 = { ..m, d: arr, }
      if changed {
        let m2 = if i == LEFT || i == RIGHT {
          follow(m1, i)
        } else {
          { ..m1, glide: None, }
        }
        (m2, @cmd.none)
      } else {
        (m1, @cmd.none)
      }
    }
    ToggleLink => (toggle_link(m), @cmd.none)
    ToggleSpatial => ({ ..m, spatial: !m.spatial, }, @cmd.none)
    TogglePower => (toggle_power(m), @cmd.none)
    SetListen(mode) => ({ ..m, listen: mode, }, @cmd.none)
    Sync(i) => (sync(m, i), @cmd.none)
    StepPreset(side) => (step_preset(m, side), @cmd.none)
    Key(k) => (key_model(m, k), @cmd.none)
    Hover(k) => ({ ..m, hover_id: k, }, @cmd.none)
    Leave(k) =>
      if m.hover_id == k || m.press_id == k {
        let h = if m.hover_id == k { "" } else { m.hover_id }
        let p = if m.press_id == k { "" } else { m.press_id }
        ({ ..m, hover_id: h, press_id: p, }, @cmd.none)
      } else {
        (m, @cmd.none)
      }
    Press(k) => ({ ..m, press_id: k, }, @cmd.none)
    ReleasePress =>
      if m.press_id != "" {
        ({ ..m, press_id: "", }, @cmd.none)
      } else {
        (m, @cmd.none)
      }
  }
}

///|
fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })),
  ])
}

///|
fn hp_dial_attrs(
  emit : @cmd.Emit[Msg],
  i : Int,
  d : @demos.Dial,
  axis : @demos.DialAxis,
  travel : Double
) -> @html.Attrs {
  let a = @html.Attrs::build()
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(m) {
        let pos = m.client_pos()
        emit(DialChanged(i, d.press_at(pos.x, pos.y, axis), false))
      }),
    )
    .on_mouse(
      "mousemove",
      @cmd.Emit(fn(m) {
        if d.dragging() {
          let pos = m.client_pos()
          let nd = d.drag_to(pos.x, pos.y, axis, travel)
          let changed = (nd.value - d.value).abs() > 0.0000001
          emit(DialChanged(i, nd, changed))
        } else {
          @cmd.none
        }
      }),
    )
    .on_mouse(
      "mouseup",
      @cmd.Emit(fn(_m) {
        if d.dragging() {
          emit(DialChanged(i, d.release_drag(), false))
        } else {
          @cmd.none
        }
      }),
    )
  a.set_bool("pointer_capture", true).on_wheel(fn(ev) {
    match ev {
      @html.ScrollData(s) => {
        let nd = d.wheel_step(s.offset_pos().y)
        let changed = (nd.value - d.value).abs() > 0.0000001
        if changed {
          emit(DialChanged(i, nd, true))
        } else {
          @cmd.none
        }
      }
      _ => @cmd.none
    }
  })
}

// ---- palette -----------------------------------------------------------------

///|
priv struct Pal {
  ink : Color
  mute : Color
  b1 : Color
  b2 : Color
  bink : Color
  pip : Color
  edge : Color
  led : Color
}

///|
fn palette(dark : Bool) -> Pal {
  if dark {
    {
      ink: Color::rgb(0xf4, 0xf4, 0xf4),
      mute: Color::rgb(0xb8, 0xb8, 0xb8),
      b1: Color::rgb(0x5c, 0x5c, 0x5c),
      b2: Color::rgb(0x2f, 0x2f, 0x2f),
      bink: Color::rgb(0xf0, 0xf0, 0xf0),
      pip: Color::rgb(0xff, 0xff, 0xff),
      edge: Color::rgb(0x11, 0x11, 0x11),
      led: Color::rgb(0xff, 0xff, 0xff),
    }
  } else {
    {
      ink: Color::rgb(0x1c, 0x1c, 0x1c),
      mute: Color::rgb(0x9c, 0x9c, 0x9c),
      b1: Color::rgb(0xff, 0xff, 0xff),
      b2: Color::rgb(0xe6, 0xe6, 0xe6),
      bink: Color::rgb(0x22, 0x22, 0x22),
      pip: Color::transparent(),
      edge: Color::rgb(0x2a, 0x2a, 0x2a),
      led: Color::rgb(0x1c, 0x1c, 0x1c),
    }
  }
}

// ---- canvas painting ---------------------------------------------------------

///|
priv enum GlyphKind {
  GPower
  GPrev
  GNext
  GGrip
}

///|
fn paint_hp(
  b : @demos.RectF,
  p : @demos.Painter,
  dark : Bool,
  v : Array[Double],
  dim : Double,
  lv : (Double, Double),
) -> Unit {
  let pen = @demos.Pen::new(b, p, W)
  let none = @demos.transparent()
  let ground = if dark { @demos.rgb(0x464646) } else { @demos.rgb(0xf6f6f6) }
  let a = fn(c : @kit.Rgba, k : Double) -> @kit.Rgba {
    @demos.mix_rgba(ground, c, k)
  }
  let (ink0, faint, dot) = if dark {
    (@demos.rgb(0xffffff), @demos.rgb(0x141414), @demos.rgb(0xe6e6e6))
  } else {
    (@demos.rgb(0x141414), @demos.rgb(0xcfcfcf), @demos.rgb(0x1c1c1c))
  }
  let ink = a(ink0, dim)
  let ks = knobs()
  for i = 0; i < ks.length(); i = i + 1 {
    let c = ks[i]
    let to = FROM + SWEEP * v[i]
    for d = 0; d <= 30; d = d + 1 {
      let ang = (FROM + d.to_double() * 9.0) * @math.PI / 180.0
      let s = @math.sin(ang)
      let co = @math.cos(ang)
      let lit = d.to_double() / 30.0 <= v[i]
      let r = if d % 5 == 0 { 2.4 } else { 1.7 }
      pen.disc(
        c.0 + DOT_R * s,
        c.1 - DOT_R * co,
        r,
        a(dot, if lit { dim } else { 0.35 * dim }),
        none,
        0.0,
      )
    }
    if dark {
      pen.arc(c.0, c.1, ARC_R, to, FROM + SWEEP, faint, 5.0)
      pen.glow_arc(c.0, c.1, ARC_R, FROM, to, ink, 3.5, 4)
    } else {
      pen.arc(c.0, c.1, ARC_R, to, FROM + SWEEP, faint, 2.0)
      pen.arc(c.0, c.1, ARC_R, FROM, to, ink, 3.5)
      let rad = to * @math.PI / 180.0
      let s = @math.sin(rad)
      let co = @math.cos(rad)
      let hx = c.0 + ARC_R * s
      let hy = c.1 - ARC_R * co
      let sh : @kit.Rgba = { r: 0.0, g: 0.0, b: 0.0, a: 0.18, }
      let hl : @kit.Rgba = { r: 1.0, g: 1.0, b: 1.0, a: 0.12, }
      pen.disc(hx, hy + 3.0, 19.0, sh, none, 0.0)
      pen.disc(hx, hy, 18.0, @demos.rgb(0x111111), none, 0.0)
      pen.disc(hx, hy, 14.0, @demos.rgb(0x4a4a4a), none, 0.0)
      pen.disc(hx - 2.0, hy - 3.0, 6.0, hl, none, 0.0)
    }
  }
  let rows = [
    (GAIN_Y, 0.0, v[GAIN]),
    (MIX_Y, 0.0, v[MIX]),
    (PASS_Y, dmin(v[LPASS], v[HPASS]), dmax(v[LPASS], v[HPASS])),
  ]
  for r = 0; r < rows.length(); r = r + 1 {
    let (y, lo, hi) = rows[r]
    for i = 0; i <= 13; i = i + 1 {
      let rad = if i % 13 == 0 || i == 6 { 2.2 } else { 1.6 }
      pen.disc(
        fx(i.to_double() / 13.0),
        y - 24.0,
        rad,
        a(dot, 0.8 * dim),
        none,
        0.0,
      )
    }
    pen.line([(TRACK_0, y), (TRACK_1, y)], faint, if dark { 4.0 } else { 2.0 })
    let seg : Array[(Double, Double)] = [(fx(lo), y), (fx(hi), y)]
    if dark {
      for g = 3; g >= 1; g = g - 1 {
        pen.line(seg, a(ink, 0.1 / g.to_double()), 3.0 + g.to_double() * 4.0)
      }
    }
    pen.line(seg, ink, 3.5)
  }
  let levels = [lv.0, lv.1]
  for e = 0; e < 2; e = e + 1 {
    let l = levels[e]
    let y = 40.0 + e.to_double() * 12.0
    for c = 0; c < 30; c = c + 1 {
      let lit = (c.to_double() + 0.5) / 30.0 < l
      let col = if lit {
        if c >= 26 {
          a(@demos.rgb(0xff5a36), dmax(dim, 0.6))
        } else {
          ink
        }
      } else {
        a(dot, 0.18)
      }
      pen.quad(562.0 + c.to_double() * 12.0, y, 9.0, 6.0, 1.5, col)
    }
  }
}

///|
fn glyph(
  id : String,
  g : GlyphKind,
  color : @kit.Rgba,
  x : Double,
  y : Double,
) -> Html {
  @demos.kit_canvas(
    id,
    fn(b, p) {
      let pen = @demos.Pen::new(b, p, 24.0)
      let w = 1.8
      match g {
        GPower => {
          pen.arc(12.0, 13.0, 8.0, 35.0, 325.0, color, w)
          pen.line([(12.0, 3.0), (12.0, 11.0)], color, w)
        }
        GPrev => pen.line([(14.5, 6.0), (8.5, 12.0), (14.5, 18.0)], color, w)
        GNext => pen.line([(9.5, 6.0), (15.5, 12.0), (9.5, 18.0)], color, w)
        GGrip => {
          pen.line([(8.0, 7.0), (3.0, 12.0), (8.0, 17.0)], color, w)
          pen.line([(16.0, 7.0), (21.0, 12.0), (16.0, 17.0)], color, w)
        }
      }
    },
    style=Style::new()
      .absolute()
      .left(x)
      .top(y)
      .width(24.0)
      .height(24.0)
      .pointer_events(false),
  )
}

// ---- styles ------------------------------------------------------------------

///|
fn abs_at(x : Double, y : Double, w : Double, h : Double) -> Style {
  Style::new().absolute().left(x).top(y).width(w).height(h)
}

///|
fn tx_x(x : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(x))])
}

///|
fn ty_y(y : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(y))])
}

///|
fn ease_std() -> @style.Easing {
  @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
}

///|
fn ctl_op(m : Model) -> Double {
  if m.power {
    1.0
  } else {
    0.35
  }
}

///|
fn ctl_transition() -> @style.Transition {
  @style.Transition::new("opacity", 400, easing=ease_std())
}

///|
fn grad(angle : Double, c1 : Color, c2 : Color, c3? : Color) -> @style.Paint {
  match c3 {
    Some(c) =>
      @style.Paint::LinearGradient(angle, [
        { offset: 0.0, color: c1, },
        { offset: 0.55, color: c2, },
        { offset: 1.0, color: c, },
      ])
    None =>
      @style.Paint::LinearGradient(angle, [
        { offset: 0.0, color: c1, },
        { offset: 1.0, color: c2, },
      ])
  }
}

///|
fn body_style() -> Style {
  Style::new()
  .width(DESIGN_W)
  .height(DESIGN_H)
  .relative()
  .overflow(@style.Overflow::Hidden)
  .margin(Edge::all(0.0))
  .bg(Color::rgb(255, 255, 255))
  .color(Color::rgb(0x1c, 0x1c, 0x1c))
  .font_size(14.0)
  .font_family("Segoe UI")
}

///|
fn device_style() -> Style {
  Style::new()
  .absolute()
  .left(50.0)
  .top(52.0)
  .width(1500.0)
  .height(780.0)
  .box_sizing(@style.BoxSizing::BorderBox)
  .border({
    width: Edge::all(8.0),
    color: Color::rgb(0x0d, 0x0d, 0x0d),
    radius: 0.0,
  })
  .radius(90.0)
  .overflow(@style.Overflow::Hidden)
  .shadows([
    @style.Shadow::new(
      x=0.0,
      y=40.0,
      blur=70.0,
      color=Color::rgba(0, 0, 0, 0.18),
    ),
    @style.Shadow::new(
      x=0.0,
      y=8.0,
      blur=18.0,
      color=Color::rgba(0, 0, 0, 0.12),
    ),
  ])
  .opacity(1.0)
  .animation(
    @style.Animation::new(
      @style.Keyframes::new("rise", [
        (0.0, Style::new().opacity(0.0).transform(ty_y(20.0))),
        (1.0, Style::new().opacity(1.0).transform(ty_y(0.0))),
      ]),
      700,
      easing=ease_std(),
      fill_mode=@style.FillMode::Backwards,
    ),
  )
}

///|
fn tab_style(pal : Pal, m : Model) -> Style {
  abs_at(542.0, -8.0, 400.0, 78.0)
  .border({
    width: Edge::trbl(0.0, 3.0, 3.0, 3.0),
    color: Color::rgb(0x0d, 0x0d, 0x0d),
    radius: 0.0,
  })
  .corner_radius(0.0, 0.0, 26.0, 26.0)
  .box_sizing(@style.BoxSizing::BorderBox)
  .color(pal.ink)
  .opacity(ctl_op(m))
  .transition([ctl_transition()])
}

///|
fn box_style(m : Model) -> Style {
  abs_at(542.0, 652.0, 400.0, 124.0)
  .border({
    width: Edge::trbl(3.0, 3.0, 0.0, 3.0),
    color: Color::rgb(0x0d, 0x0d, 0x0d),
    radius: 0.0,
  })
  .corner_radius(26.0, 26.0, 0.0, 0.0)
  .box_sizing(@style.BoxSizing::BorderBox)
  .opacity(ctl_op(m))
  .transition([ctl_transition()])
}

///|
fn btn_style(pal : Pal, on : Bool, m : Model, pressed : Bool) -> Style {
  let s = if pressed { 0.96 } else { 1.0 }
  let shs = if on {
    [
      @style.Shadow::new(
        x=0.0,
        y=3.0,
        blur=8.0,
        color=Color::rgba(0, 0, 0, 0.35),
        inset=true,
      ),
      @style.Shadow::new(
        x=0.0,
        y=1.0,
        blur=0.0,
        color=Color::rgba(255, 255, 255, 0.2),
      ),
    ]
  } else {
    [
      @style.Shadow::new(
        x=0.0,
        y=6.0,
        blur=12.0,
        color=Color::rgba(0, 0, 0, 0.16),
      ),
      @style.Shadow::new(
        x=0.0,
        y=1.0,
        blur=0.0,
        color=Color::rgba(255, 255, 255, 0.35),
        inset=true,
      ),
    ]
  }
  let base = Style::new()
    .height(46.0)
    .border(@style.Border::new(2.0, pal.edge).radius(14.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .bg_paint(grad(180.0, pal.b1, pal.b2))
    .color(pal.bink)
    .font_size(14.0)
    .letter_spacing(1.5)
    .font_weight(500.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .gap(8.0)
    .shadows(shs)
    .opacity(ctl_op(m))
    .transition([
      @style.Transition::new("transform", 160, easing=ease_std()),
      @style.Transition::new("box-shadow", 160, easing=ease_std()),
      ctl_transition(),
    ])
  if pressed {
    base.transform(Transform::scale(s))
  } else {
    base
  }
}

///|
fn led_style(pal : Pal, on : Bool, dim : Double) -> Style {
  let base = Style::new()
    .width(7.0)
    .height(7.0)
    .radius(4.0)
    .opacity(dim)
    .pointer_events(false)
    .transition([
      @style.Transition::new("background-color", 200),
      ctl_transition(),
    ])
  if on {
    base
    .bg(pal.led)
    .shadow(@style.Shadow::new(x=0.0, y=0.0, blur=8.0, color=pal.led))
  } else {
    base.bg(Color::rgba(128, 128, 128, 0.35))
  }
}

///|
fn seg_style(pal : Pal, on : Bool, dim : Double) -> Style {
  Style::new()
  .width(154.0)
  .height(34.0)
  .radius(17.0)
  .font_size(14.0)
  .letter_spacing(1.5)
  .color(if on { pal.bink } else { pal.mute })
  .opacity(dim)
  .flex_row()
  .align(@style.Align::Center)
  .justify(@style.Justify::Center)
  .white_space(@style.WhiteSpace::NoWrap)
  .transition([@style.Transition::new("color", 200), ctl_transition()])
}

///|
fn thumb_style(dx : Double, dim : Double) -> Style {
  Style::new()
  .absolute()
  .left(586.0)
  .top(102.0)
  .width(154.0)
  .height(34.0)
  .radius(17.0)
  .bg(Color::rgba(128, 128, 128, 0.22))
  .shadow(
    @style.Shadow::new(
      x=0.0,
      y=2.0,
      blur=6.0,
      color=Color::rgba(0, 0, 0, 0.25),
      inset=true,
    ),
  )
  .opacity(dim)
  .transform(tx_x(dx))
  .transition([
    @style.Transition::new(
      "transform",
      320,
      easing=@style.Easing::CubicBezier(0.34, 1.4, 0.64, 1.0),
    ),
    ctl_transition(),
  ])
  .pointer_events(false)
}

///|
fn kb_style(grab : Bool) -> Style {
  let base = Style::new()
    .absolute()
    .left(105.0)
    .top(105.0)
    .width(190.0)
    .height(190.0)
    .radius(95.0)
    .bg_paint(
      grad(160.0, Color::rgb(0x3c, 0x3c, 0x3c), Color::rgb(0x12, 0x12, 0x12)),
    )
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=22.0,
        blur=36.0,
        color=Color::rgba(0, 0, 0, 0.38),
      ),
      @style.Shadow::new(
        x=0.0,
        y=4.0,
        blur=8.0,
        color=Color::rgba(0, 0, 0, 0.3),
      ),
      @style.Shadow::new(
        x=0.0,
        y=1.0,
        blur=1.0,
        color=Color::rgba(255, 255, 255, 0.18),
        inset=true,
      ),
    ])
    .transition([@style.Transition::new("transform", 160)])
  if grab {
    base.transform(Transform::scale(0.98))
  } else {
    base
  }
}

///|
fn kf_style() -> Style {
  Style::new()
  .absolute()
  .left(20.0)
  .top(20.0)
  .width(150.0)
  .height(150.0)
  .radius(75.0)
  .bg_paint(
    grad(
      165.0,
      Color::rgb(0x6e, 0x6e, 0x6e),
      Color::rgb(0x3a, 0x3a, 0x3a),
      c3=Color::rgb(0x2a, 0x2a, 0x2a),
    ),
  )
  .shadows([
    @style.Shadow::new(
      x=0.0,
      y=2.0,
      blur=2.0,
      color=Color::rgba(255, 255, 255, 0.28),
      inset=true,
    ),
    @style.Shadow::new(
      x=0.0,
      y=6.0,
      blur=12.0,
      color=Color::rgba(0, 0, 0, 0.35),
      inset=true,
    ),
    @style.Shadow::new(x=0.0, y=3.0, blur=8.0, color=Color::rgba(0, 0, 0, 0.5)),
  ])
}

///|
fn handle_style(left_x : Double, dim : Double) -> Style {
  abs_at(left_x, 9.0, 34.0, 26.0)
  .radius(8.0)
  .bg_paint(
    grad(180.0, Color::rgb(0x6a, 0x6a, 0x6a), Color::rgb(0x2c, 0x2c, 0x2c)),
  )
  .border(@style.Border::new(1.0, Color::rgb(0x0d, 0x0d, 0x0d)).radius(8.0))
  .box_sizing(@style.BoxSizing::BorderBox)
  .opacity(dim)
  .shadows([
    @style.Shadow::new(x=0.0, y=4.0, blur=8.0, color=Color::rgba(0, 0, 0, 0.35)),
    @style.Shadow::new(
      x=0.0,
      y=1.0,
      blur=0.0,
      color=Color::rgba(255, 255, 255, 0.25),
      inset=true,
    ),
  ])
  .transition([ctl_transition()])
}

///|
fn handle_view(left_x : Double, dim : Double) -> Html {
  @html.div(style=handle_style(left_x, dim), [
    @html.div(
      style=Style::new()
        .absolute()
        .left(10.0)
        .top(11.0)
        .width(12.0)
        .height(2.0)
        .radius(1.0)
        .bg(Color::rgba(255, 255, 255, 0.7))
        .opacity(dim)
        .transition([ctl_transition()]),
      "",
    ),
  ])
}

///|
fn preset_style(m : Model, pal : Pal) -> Style {
  let base = abs_at(1060.0, 34.0, 264.0, 60.0)
    .flex_col()
    .align(@style.Align::End)
    .color(pal.ink)
    .opacity(ctl_op(m))
    .transform(tx_x(0.0))
    .transition([ctl_transition()])
  if m.picks == 0 {
    base
  } else {
    let dx = if m.from_side == SLeft { -18.0 } else { 18.0 }
    let name = (if m.from_side == SLeft { "froml-" } else { "fromr-" }) +
      m.picks.to_string()
    let kf = @style.Keyframes::new(name, [
      (0.0, Style::new().opacity(0.0).transform(tx_x(dx))),
      (1.0, Style::new().opacity(1.0).transform(tx_x(0.0))),
    ])
    base.animation(
      @style.Animation::new(
        kf,
        380,
        easing=ease_std(),
        fill_mode=@style.FillMode::Backwards,
      ),
    )
  }
}

// ---- slice-clipped interactive wrappers --------------------------------------

///|
/// Places an interactive control inside `layer` such that its layout box covers
/// only the part visible in this half (`[0, seam]` for light, `[seam, W]` for
/// dark), with the full-size inner visual shifted so it lines up with the layer
/// design coordinates. Runtime `hit_test` therefore hits only the visible half.
fn slice_box(
  dark : Bool,
  ex : Double,
  ey : Double,
  ew : Double,
  eh : Double,
  seam : Double,
  id : String,
  attrs : @html.Attrs,
  inner_style : Style,
  kids : Array[Html],
) -> Html {
  let x0_l = if dark { (seam - ex).clamp(min=0.0, max=ew) } else { 0.0 }
  let w_vis = if dark {
    (ew - x0_l).clamp(min=0.0, max=ew)
  } else {
    (seam - ex).clamp(min=0.0, max=ew)
  }
  let outer = Style::new()
    .absolute()
    .left(ex + x0_l)
    .top(ey)
    .width(w_vis)
    .height(eh)
    .overflow(@style.Overflow::Hidden)
    .pointer_events(true)
    .visible(w_vis > 0.0)
  let inner = inner_style
    .absolute()
    .left(0.0 - x0_l)
    .top(0.0)
    .width(ew)
    .height(eh)
    .pointer_events(false)
  @html.div(id~, style=outer, attrs~, [@html.div(style=inner, kids)])
}

///|
fn press_btn_attrs(
  emit : @cmd.Emit[Msg],
  key : String,
  msg : Msg,
  hover? : Bool,
) -> @html.Attrs {
  let base = @html.Attrs::build()
    .on_click(fn(_d) { emit(msg) })
    .on_mouse("mousedown", @cmd.Emit(fn(_m) { emit(Press(key)) }))
    .on_mouse("mouseup", @cmd.Emit(fn(_m) { emit(ReleasePress) }))
    .on_mouseleave(fn(_d) { emit(Leave(key)) })
  if hover.unwrap_or(false) {
    base.on_mouseenter(fn(_d) { emit(Hover(key)) })
  } else {
    base
  }
}

// ---- layer view --------------------------------------------------------------

///|
fn layer_view(
  m : Model,
  dark : Bool,
  seam : Double,
  emit : @cmd.Emit[Msg],
) -> Html {
  let side = if dark { "r" } else { "l" }
  let v = model_values(m)
  let dim = ctl_op(m)
  let lv = level(m, m.now_s)
  let pal = palette(dark)
  let glyph_col = @demos.rgb(if dark { 0xf4f4f4 } else { 0x1c1c1c })
  let kids : Array[Html] = []

  kids.push(
    @demos.kit_canvas(
      "hp-paint-" + side,
      fn(b, p) { paint_hp(b, p, dark, v, dim, lv) },
      style=abs_at(0.0, 0.0, W, INNER_H).pointer_events(false),
    ),
  )

  // header tab
  kids.push(
    @html.div(style=tab_style(pal, m), [
      @html.div(
        style=Style::new()
          .absolute()
          .left(20.0)
          .top(14.0)
          .font_size(12.0)
          .letter_spacing(2.0)
          .font_weight(600.0)
          .white_space(@style.WhiteSpace::NoWrap)
          .opacity(dim)
          .transition([ctl_transition()]),
        if m.listen == Ambient {
          "HALO ONE · AMBIENT"
        } else {
          "HALO ONE · ANC"
        },
      ),
      @html.div(
        style=Style::new()
          .absolute()
          .right(20.0)
          .top(14.0)
          .font_size(12.0)
          .color(pal.mute)
          .white_space(@style.WhiteSpace::NoWrap)
          .opacity(dim)
          .transition([ctl_transition()]),
        if m.power {
          "L 82%  R 79%"
        } else {
          "standby"
        },
      ),
    ]),
  )

  // power circle
  let pk = "power"
  let p_st = Style::new()
    .width(48.0)
    .height(48.0)
    .border(@style.Border::new(2.0, pal.edge).radius(24.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .bg(
      if m.hover_id == pk {
        Color::rgba(128, 128, 128, 0.12)
      } else {
        Color::transparent()
      },
    )
    .transform(Transform::scale(if m.press_id == pk { 0.96 } else { 1.0 }))
    .transition([
      @style.Transition::new("transform", 160),
      @style.Transition::new("background-color", 160),
    ])
  kids.push(
    slice_box(
      dark,
      40.0,
      40.0,
      48.0,
      48.0,
      seam,
      "power-" + side,
      press_btn_attrs(emit, pk, TogglePower, hover=true),
      p_st,
      [glyph("glyph-power-" + side, GPower, glyph_col, 10.0, 10.0)],
    ),
  )

  // preset label block
  kids.push(
    @html.div(
      id="preset" + m.picks.to_string() + "-" + side,
      style=preset_style(m, pal),
      [
        @html.small(
          style=Style::new()
            .font_size(11.0)
            .letter_spacing(2.0)
            .color(pal.mute)
            .white_space(@style.WhiteSpace::NoWrap),
          "PRESET " + (m.preset + 1).to_string() + " / 4",
        ),
        @html.b(
          style=Style::new()
            .font_size(19.0)
            .font_weight(600.0)
            .letter_spacing(2.0)
            .color(pal.ink)
            .white_space(@style.WhiteSpace::NoWrap),
          presets()[m.preset].name,
        ),
      ],
    ),
  )

  // prev / next circles
  let circs = [
    ("prev", 1340.0, GPrev, Msg::StepPreset(SLeft)),
    ("next", 1404.0, GNext, Msg::StepPreset(SRight)),
  ]
  for c = 0; c < circs.length(); c = c + 1 {
    let (key, x, gk, msg) = circs[c]
    let st = Style::new()
      .width(48.0)
      .height(48.0)
      .border(@style.Border::new(2.0, pal.edge).radius(24.0))
      .box_sizing(@style.BoxSizing::BorderBox)
      .bg(
        if m.hover_id == key {
          Color::rgba(128, 128, 128, 0.12)
        } else {
          Color::transparent()
        },
      )
      .transform(Transform::scale(if m.press_id == key { 0.96 } else { 1.0 }))
      .transition([
        @style.Transition::new("transform", 160),
        @style.Transition::new("background-color", 160),
      ])
    kids.push(
      slice_box(
        dark,
        x,
        40.0,
        48.0,
        48.0,
        seam,
        key + "-" + side,
        press_btn_attrs(emit, key, msg),
        st,
        [glyph("glyph-" + key + "-" + side, gk, glyph_col, 10.0, 10.0)],
      ),
    )
  }

  // LINK and SPATIAL buttons
  let top_btns = [
    ("link", m.link, "LINK", 452.0, 108.0, Msg::ToggleLink),
    ("spatial", m.spatial, "SPATIAL", 924.0, 128.0, Msg::ToggleSpatial),
  ]
  for b = 0; b < top_btns.length(); b = b + 1 {
    let (key, on, label, x, w, msg) = top_btns[b]
    kids.push(
      slice_box(
        dark,
        x,
        96.0,
        w,
        46.0,
        seam,
        key + "-" + side,
        press_btn_attrs(emit, key, msg),
        btn_style(pal, on, m, m.press_id == key),
        [
          @html.div(style=led_style(pal, on, dim), ""),
          @html.span(
            style=Style::new()
              .opacity(dim)
              .pointer_events(false)
              .transition([ctl_transition()]),
            label,
          ),
        ],
      ),
    )
  }

  // mode pill: box, thumb, then segments
  kids.push(
    @html.div(
      style=abs_at(580.0, 96.0, 324.0, 46.0)
        .border(@style.Border::new(2.0, pal.edge).radius(23.0))
        .box_sizing(@style.BoxSizing::BorderBox)
        .bg_paint(grad(180.0, pal.b1, pal.b2))
        .shadow(
          @style.Shadow::new(
            x=0.0,
            y=6.0,
            blur=12.0,
            color=Color::rgba(0, 0, 0, 0.16),
          ),
        )
        .opacity(dim)
        .transition([ctl_transition()]),
      "",
    ),
  )
  kids.push(
    @html.div(
      style=thumb_style(if m.listen == Ambient { 162.0 } else { 0.0 }, dim),
      "",
    ),
  )
  let modes = [("ANC", Listen::Anc), ("AMBIENT", Listen::Ambient)]
  for k = 0; k < modes.length(); k = k + 1 {
    let (label, mode) = modes[k]
    let on = m.listen == mode
    kids.push(
      slice_box(
        dark,
        586.0 + k.to_double() * 162.0,
        102.0,
        154.0,
        34.0,
        seam,
        "mode" + k.to_string() + "-" + side,
        @html.Attrs::build().on_click(fn(_d) { emit(SetListen(mode)) }),
        seg_style(pal, on, dim),
        [
          @html.span(
            label,
            style=Style::new().opacity(dim).transition([ctl_transition()]),
          ),
        ],
      ),
    )
  }

  // knobs
  let ks = knobs()
  for i = 0; i < ks.length(); i = i + 1 {
    let (kx, ky) = ks[i]
    let grab = m.d[i].dragging()
    let rot = Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(150.0)
      .height(150.0)
      .transform(Transform::rotate(FROM + SWEEP * v[i]))
    let pip_st = Style::new()
      .absolute()
      .left(69.0)
      .top(14.0)
      .width(12.0)
      .height(12.0)
      .radius(6.0)
      .bg(pal.pip)
      .shadow(@style.Shadow::new(x=0.0, y=0.0, blur=10.0, color=pal.pip))
    let kh_inner = Style::new()
      .opacity(dim)
      .transform(Transform::scale(1.0))
      .transition([ctl_transition()])
    kids.push(
      slice_box(
        dark,
        kx - 200.0,
        ky - 200.0,
        400.0,
        400.0,
        seam,
        "knob" + i.to_string() + "-" + side,
        hp_dial_attrs(emit, i, m.d[i], @demos.DialAxis::Up, KNOB_TRAVEL),
        kh_inner,
        [
          @html.div(style=kb_style(grab), [
            @html.div(style=kf_style(), [
              @html.div(style=rot, [@html.div(style=pip_st, "")]),
            ]),
          ]),
        ],
      ),
    )
    kids.push(
      @html.div(
        style=abs_at(kx - 150.0, 590.0, 300.0, 34.0)
          .flex_row()
          .justify(@style.Justify::Center)
          .font_size(26.0)
          .letter_spacing(2.0)
          .font_weight(400.0)
          .color(pal.ink)
          .white_space(@style.WhiteSpace::NoWrap)
          .opacity(dim)
          .transition([ctl_transition()]),
        if i == LEFT {
          "LEFT"
        } else {
          "RIGHT"
        },
      ),
    )
    kids.push(
      @html.div(
        style=abs_at(kx - 150.0, 628.0, 300.0, 24.0)
          .flex_row()
          .justify(@style.Justify::Center)
          .font_size(15.0)
          .color(pal.mute)
          .white_space(@style.WhiteSpace::NoWrap)
          .opacity(dim)
          .transition([ctl_transition()]),
        kval_text(v[i]),
      ),
    )
    let skey = if i == LEFT { "sync0" } else { "sync1" }
    kids.push(
      slice_box(
        dark,
        kx - 55.0,
        682.0,
        110.0,
        46.0,
        seam,
        skey + "-" + side,
        press_btn_attrs(emit, skey, Sync(i)),
        btn_style(pal, false, m, m.press_id == skey),
        [
          @html.div(style=led_style(pal, false, dim), ""),
          @html.span(
            style=Style::new()
              .opacity(dim)
              .pointer_events(false)
              .transition([ctl_transition()]),
            "SYNC",
          ),
        ],
      ),
    )
  }

  // GAIN and MIX faders
  let faders = [
    (GAIN, GAIN_Y, "GAIN", gain_read(v[GAIN])),
    (MIX, MIX_Y, "MIX", @demos.fmt_fixed(v[MIX] * 100.0, 0) + "%"),
  ]
  for f = 0; f < faders.length(); f = f + 1 {
    let (i, y, label, read) = faders[f]
    kids.push(
      @html.div(
        style=abs_at(TRACK_0, y - 62.0, 260.0, 22.0)
          .flex_row()
          .justify(@style.Justify::Center)
          .align(@style.Align::Center)
          .font_size(13.0)
          .letter_spacing(3.0)
          .color(pal.ink)
          .white_space(@style.WhiteSpace::NoWrap)
          .opacity(dim)
          .transition([ctl_transition()]),
        [
          @html.span(
            style=Style::new().opacity(dim).transition([ctl_transition()]),
            label,
          ),
          @html.span(
            style=Style::new()
              .color(pal.mute)
              .letter_spacing(0.5)
              .opacity(dim)
              .transition([ctl_transition()])
              .margin({ ..Edge::zero(), left: Dim::px(8.0), }),
            read,
          ),
        ],
      ),
    )
    kids.push(
      slice_box(
        dark,
        596.0,
        y - 22.0,
        292.0,
        44.0,
        seam,
        "fader" + i.to_string() + "-" + side,
        hp_dial_attrs(
          emit,
          i,
          m.d[i],
          @demos.DialAxis::Right,
          TRACK_1 - TRACK_0,
        ),
        Style::new(),
        [handle_view(fx(v[i]) - 596.0 - 17.0, dim)],
      ),
    )
  }

  // filter box: LPASS and HPASS
  kids.push(@html.div(style=box_style(m), ""))
  let plabels = [(572.0, "LPASS", v[LPASS]), (772.0, "HPASS", v[HPASS])]
  for p = 0; p < plabels.length(); p = p + 1 {
    let (x, label, val) = plabels[p]
    kids.push(
      @html.div(
        style=abs_at(x, 668.0, 140.0, 40.0)
          .flex_col()
          .align(@style.Align::Center)
          .font_size(13.0)
          .letter_spacing(2.0)
          .color(pal.ink)
          .white_space(@style.WhiteSpace::NoWrap)
          .opacity(dim)
          .transition([ctl_transition()]),
        [
          @html.span(
            style=Style::new().opacity(dim).transition([ctl_transition()]),
            label,
          ),
          @html.span(
            style=Style::new()
              .font_size(12.0)
              .letter_spacing(0.5)
              .color(pal.mute)
              .opacity(dim)
              .transition([ctl_transition()])
              .margin({ ..Edge::zero(), top: Dim::px(2.0), }),
            hz(val),
          ),
        ],
      ),
    )
  }
  kids.push(
    @html.div(
      style=abs_at(556.0, 728.0, 50.0, 20.0)
        .font_size(12.0)
        .color(pal.mute)
        .white_space(@style.WhiteSpace::NoWrap)
        .opacity(dim)
        .transition([ctl_transition()]),
      "0 Hz",
    ),
  )
  kids.push(
    @html.div(
      style=abs_at(882.0, 728.0, 60.0, 20.0)
        .font_size(12.0)
        .color(pal.mute)
        .white_space(@style.WhiteSpace::NoWrap)
        .opacity(dim)
        .transition([ctl_transition()]),
      "20 kHz",
    ),
  )
  let passes = [LPASS, HPASS]
  for p = 0; p < passes.length(); p = p + 1 {
    let i = passes[p]
    kids.push(
      slice_box(
        dark,
        fx(v[i]) - 24.0,
        716.0,
        48.0,
        44.0,
        seam,
        "pass" + i.to_string() + "-" + side,
        hp_dial_attrs(
          emit,
          i,
          m.d[i],
          @demos.DialAxis::Right,
          TRACK_1 - TRACK_0,
        ),
        Style::new(),
        [handle_view(7.0, dim)],
      ),
    )
  }

  let base = Style::new()
    .absolute()
    .top(0.0)
    .width(W)
    .height(INNER_H)
    .pointer_events(false)
    .color(pal.ink)
  let st = if dark { base.left(0.0 - seam) } else { base.left(0.0) }
  @html.div(style=st, kids)
}

// ---- root view ---------------------------------------------------------------

///|
fn view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let seam = W * m.d[SEAM].value
  let half_l = @html.div(
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(seam)
      .height(INNER_H)
      .overflow(@style.Overflow::Hidden)
      .bg(Color::rgb(0xf6, 0xf6, 0xf6)),
    [layer_view(m, false, seam, emit)],
  )
  let half_r = @html.div(
    style=Style::new()
      .absolute()
      .left(seam)
      .top(0.0)
      .width(W - seam)
      .height(INNER_H)
      .overflow(@style.Overflow::Hidden)
      .bg(Color::rgb(0x46, 0x46, 0x46)),
    [layer_view(m, true, seam, emit)],
  )
  let device = @html.div(style=device_style(), [half_l, half_r])
  let grip_st = Style::new()
    .absolute()
    .left(58.0 + seam - 20.0)
    .top(804.0)
    .width(40.0)
    .height(40.0)
    .radius(20.0)
    .bg(Color::rgb(0x0d, 0x0d, 0x0d))
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=6.0,
        blur=14.0,
        color=Color::rgba(0, 0, 0, 0.3),
      ),
    )
  let grip = @html.div(
    id="grip",
    style=grip_st,
    attrs=hp_dial_attrs(emit, SEAM, m.d[SEAM], @demos.DialAxis::Right, W),
    [glyph("glyph-grip", GGrip, @demos.rgb(0xffffff), 8.0, 8.0)],
  )
  let cap = @html.div(
    style=Style::new()
      .absolute()
      .left(58.0 + seam - 160.0)
      .top(846.0)
      .width(320.0)
      .flex_row()
      .justify(@style.Justify::Center)
      .font_size(12.0)
      .letter_spacing(1.0)
      .color(Color::rgb(0x9a, 0x9a, 0x9a))
      .white_space(@style.WhiteSpace::NoWrap),
    "drag the seam · ← → presets · L link",
  )
  @html.body(style=body_style(), [
    @html.div(
      style=Style::new()
        .absolute()
        .left(0.0)
        .top(0.0)
        .width(DESIGN_W)
        .height(DESIGN_H),
      [device, grip, cap],
    ),
  ])
}

///|
fn demo_theme() -> @style.Theme {
  { ..@style.Theme::light(), bg: Color::rgb(255, 255, 255), }
}

///|
fn headphones_app() -> @ui.App {
  let t0 = @demos.now()
  @ui.elmish(
    model=init_model(t0),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions~,
  )
}

///|
fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 300, 700, 1600])
  let (x, y) = s.centre("knob0-l")
  s.drag(x, y, x, y - 90.0)
  s.play("01-left-up", [0])
  let _ = s.click("link-l")
  let (x1, y1) = s.centre("knob1-r")
  s.drag(x1, y1, x1, y1 + 120.0)
  s.play("02-linked-down", [0])
  let _ = s.wheel(x1, y1, 0.0, 4.0)
  s.play("03-wheel", [0])
  let (xf, yf) = s.centre("fader2-l")
  s.drag(xf, yf, xf + 70.0, yf)
  s.play("04-gain", [0])
  let _ = s.click("mode1-r")
  s.play("05-ambient", [0, 120, 400])
  let _ = s.click("next-r")
  s.play("06-preset", [0, 150, 350, 800])
  let _ = s.click("sync1-r")
  s.play("07-sync", [0, 800])
  let (xg, yg) = s.centre("grip")
  s.drag(xg, yg, xg - 300.0, yg)
  s.play("08-seam", [0])
  let (xp, yp) = s.centre("pass5-r")
  s.drag(xp, yp, xp - 80.0, yp)
  s.play("09-hpass", [0])
  let _ = s.click("power-l")
  s.play("10-off", [0, 450])
  let _ = s.click("power-l")
  s.play("11-on", [0, 300, 1100])
  let _ = s.key("Left")
  s.play("12-prev", [0, 200, 800])
}

///|
fn main {
  @demos.run_app(
    headphones_app(),
    title="BUI · Headphones",
    width=1600,
    height=900,
    theme=demo_theme(),
    story~,
  )
}
