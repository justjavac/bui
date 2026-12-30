// Windows Failed: a Y2K blue collage on BUI. A shader paints the poster wall;
// the first click pops a cascade of five "Windows Failed" dialogs with a screen
// shake and shader glitch, later clicks add one more, ✕ and OK close a warning
// and spawn another, and kernel panics pop up every few seconds. Port of
// upstream demos/src/bin/failed.rs to typed `Style`.

///|
using @ui {type Html}

///|
using @style {type Style, type Color, type Edge, type Dim, type Transform}

///|
const WIN_W : Double = 1100.0

///|
const WIN_H : Double = 800.0

///|
const WINDOWS : Int32 = 5

///|
fn messages() -> Array[String] {
  [
    "Wake. Up. You.", "Still loading you.", "Fatal: too much.", "Retry? Never.",
    "Not responding.",
  ]
}

///|
fn stickers() -> Array[String] {
  [
    "wake up.", "ctrl+z yea", "re==L00d", "// ignore", "overheat.", "한숨 (ah!)",
    "404 feelings", "sudo stay", "brb rebooting", "not responding",
  ]
}

///|
fn tilts() -> Array[Double] {
  [-6.0, 4.0, -3.0, 7.0, -8.0, 5.0]
}

///|
fn kernel_lines() -> Array[String] {
  [
    "BUG: unable to handle kernel paging request at ffff88014b4a0000", "IP: __memmove+0x24/0x1a0",
    "PGD 21f4067 P4D 21f4067 PUD 21f7067", "PMD 10059b063 PTE 800000014b4a0161",
    "Oops: 0003 [#1] SMP", "Modules linked in: coretemp kvm_intel kvm irqbypass snd_hda_intel",
    "  crct10dif_pclmul crc32_pclmul ghash_clmulni_intel iTCO_wdt", "CPU: 2 PID: 494 Comm: loadkeys Not tainted 4.11.8-1-ARCH",
    "task: ffff880151149600 task.stack: ffffc90000c3c000", "RIP: 0010:__memmove+0x24/0x1a0",
    "RSP: 0018:ffffc90000c3fe18 EFLAGS: 00010282", "Kernel panic - not syncing: Fatal exception",
  ]
}

///|
fn scatter(k : Int32, phase : Double) -> Double {
  @demos.fract(k.to_double() * 0.618034 + phase)
}

///|
#derive(Eq)
priv struct Warning {
  id : Int32
  x : Double
  y : Double
  delay : Int32
  message : Bool
  closing : Bool
}

///|
#derive(Eq)
priv struct PanicInfo {
  n : Int32
  x : Double
  y : Double
  tilt : Double
}

///|
fn panic_new(n : Int32) -> PanicInfo {
  {
    n,
    x: 20.0 + scatter(n, 0.2) * 560.0,
    y: 40.0 + scatter(n * 7, 0.65) * 470.0,
    tilt: -8.0 + scatter(n * 3, 0.4) * 13.0,
  }
}

///|
#derive(Eq)
priv struct Model {
  warnings : Array[Warning]
  panic_cur : PanicInfo?
  leaving : PanicInfo?
  next_panic : Double?
  cascades : Int32
  opened : Int32
  clicked : Double?
  now_s : Double
}

///|
priv enum Msg {
  Frame
  WallClick
  CloseWin(Int32)
}

///|
fn init_model() -> Model {
  {
    warnings: [],
    panic_cur: None,
    leaving: None,
    next_panic: None,
    cascades: 0,
    opened: 0,
    clicked: None,
    now_s: @demos.now(),
  }
}

// ---- pure state transitions ------------------------------------------------

///|
fn with_act(m : Model, now : Double) -> Model {
  let kept : Array[Warning] = []
  for w in m.warnings {
    if !w.closing {
      kept.push(w)
    }
  }
  { ..m, warnings: kept, clicked: Some(now), }
}

///|
fn with_open(
  m : Model,
  x : Double,
  y : Double,
  delay : Int32,
  message : Bool,
) -> Model {
  let arr = m.warnings.copy()
  arr.push({ id: m.opened, x, y, delay, message, closing: false, })
  { ..m, warnings: arr, opened: m.opened + 1, }
}

///|
fn with_spawn(m : Model) -> Model {
  let k = m.opened
  with_open(
    m,
    60.0 + scatter(k, 0.11) * 560.0,
    40.0 + scatter(k * 3, 0.47) * 420.0,
    0,
    true,
  )
}

///|
fn with_panic(m : Model, now : Double) -> Model {
  let n = match m.panic_cur {
    Some(p) => p.n + 1
    None => 1
  }
  let next = now + 2.5 + 3.5 * scatter(n, 0.9)
  {
    ..m,
    panic_cur: Some(panic_new(n)),
    leaving: m.panic_cur,
    next_panic: Some(next),
  }
}

///|
fn with_wall_click(m : Model, now : Double) -> Model {
  if m.cascades > 0 {
    with_spawn(with_act(m, now))
  } else {
    let m1 = { ..with_act(m, now), cascades: m.cascades + 1, }
    let k = m1.cascades
    let x = 150.0 + scatter(k, 0.0) * 300.0
    let y = 80.0 + scatter(k, 0.3) * 170.0
    let mut cur = m1
    for i = 0; i < WINDOWS; i = i + 1 {
      cur = with_open(
        cur,
        x + i.to_double() * 24.0,
        y + i.to_double() * 30.0,
        i * 60,
        i + 1 == WINDOWS,
      )
    }
    if cur.next_panic is None {
      with_panic(cur, now)
    } else {
      cur
    }
  }
}

///|
fn with_close(m : Model, id : Int32, now : Double) -> Model {
  let m1 = with_act(m, now)
  let arr = m1.warnings.copy()
  for i = 0; i < arr.length(); i = i + 1 {
    if arr[i].id == id {
      arr[i] = { ..arr[i], closing: true, }
      break
    }
  }
  with_spawn({ ..m1, warnings: arr, })
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => {
      let now = @demos.now()
      let m1 = { ..m, now_s: now, }
      match m1.next_panic {
        Some(t) =>
          if now >= t {
            (with_panic(m1, now), @cmd.none)
          } else {
            (m1, @cmd.none)
          }
        None => (m1, @cmd.none)
      }
    }
    WallClick => (with_wall_click(m, @demos.now()), @cmd.none)
    CloseWin(id) => (with_close(m, id, @demos.now()), @cmd.none)
  }
}

///|
fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) }))
}

// ---- keyframes & animations ------------------------------------------------

///|
fn anim(
  kf : @style.Keyframes,
  ms : Int32,
  delay? : Int32,
  fill? : @style.FillMode,
  ease? : @style.Easing,
  iters? : Double,
) -> @style.Animation {
  @style.Animation::new(
    kf,
    ms,
    easing=ease.unwrap_or(@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)),
    delay_ms=delay.unwrap_or(0),
    iterations=iters.unwrap_or(1.0),
    direction=@style.AnimDirection::Normal,
    fill_mode=fill.unwrap_or(@style.FillMode::Backwards),
  )
}

///|
fn xf2(x : Double, y : Double, sx : Double, sy : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Translate(Dim::px(x), Dim::px(y)),
    @style.TransformFunc::Scale(sx, sy),
  ])
}

///|
fn xf_scale_rot(s : Double, deg : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Scale(s, s),
    @style.TransformFunc::Rotate(deg),
  ])
}

///|
fn xf_tx(x : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(x))])
}

///|
fn xf_ty_s(y : Double, s : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateY(Dim::px(y)),
    @style.TransformFunc::Scale(s, s),
  ])
}

///|
fn xf_rotate(deg : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::Rotate(deg)])
}

///|
fn kf_pop(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(xf2(-16.0, 22.0, 0.5, 0.5))),
    (0.55, Style::new().opacity(1.0).transform(xf2(2.0, -3.0, 1.07, 1.07))),
    (0.78, Style::new().opacity(1.0).transform(xf2(0.0, 0.0, 0.98, 0.98))),
    (1.0, Style::new().opacity(1.0).transform(xf2(0.0, 0.0, 1.0, 1.0))),
  ])
}

///|
fn kf_shade(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(xf2(-7.0, -7.0, 1.0, 1.0))),
    (1.0, Style::new().opacity(1.0).transform(xf2(0.0, 0.0, 1.0, 1.0))),
  ])
}

///|
fn kf_flicker(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0)),
    (0.5, Style::new().opacity(1.0)),
    (0.75, Style::new().opacity(0.35)),
    (1.0, Style::new().opacity(1.0)),
  ])
}

///|
fn kf_close(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (
      0.0,
      Style::new()
      .opacity(1.0)
      .transform(Transform::from_funcs([@style.TransformFunc::Scale(1.0, 1.0)])),
    ),
    (
      1.0,
      Style::new()
      .opacity(0.0)
      .transform(
        Transform::from_funcs([@style.TransformFunc::Scale(0.92, 0.92)]),
      ),
    ),
  ])
}

///|
fn kf_snap(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(xf_scale_rot(0.3, -14.0))),
    (0.6, Style::new().opacity(1.0).transform(xf_scale_rot(1.12, 3.0))),
    (1.0, Style::new().opacity(1.0).transform(xf_scale_rot(1.0, 0.0))),
  ])
}

///|
fn kf_star(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(xf_scale_rot(0.0, -120.0))),
    (0.65, Style::new().opacity(1.0).transform(xf_scale_rot(1.2, 10.0))),
    (1.0, Style::new().opacity(1.0).transform(xf_scale_rot(1.0, 0.0))),
  ])
}

///|
fn kf_spin(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().transform(xf_rotate(0.0))),
    (1.0, Style::new().transform(xf_rotate(360.0))),
  ])
}

///|
fn kf_crt(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (
      0.0,
      Style::new()
      .opacity(0.0)
      .transform(
        Transform::from_funcs([@style.TransformFunc::Scale(1.15, 0.02)]),
      ),
    ),
    (
      0.45,
      Style::new()
      .opacity(1.0)
      .transform(
        Transform::from_funcs([@style.TransformFunc::Scale(1.02, 0.06)]),
      ),
    ),
    (
      1.0,
      Style::new()
      .opacity(1.0)
      .transform(Transform::from_funcs([@style.TransformFunc::Scale(1.0, 1.0)])),
    ),
  ])
}

///|
fn kf_line(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(xf_tx(-6.0))),
    (1.0, Style::new().opacity(1.0).transform(xf_tx(0.0))),
  ])
}

///|
fn kf_blink(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(1.0)),
    (1.0, Style::new().opacity(0.0)),
  ])
}

///|
fn kf_shake(name : String) -> @style.Keyframes {
  let f = fn(x : Double, y : Double) -> Style {
    Style::new().transform(
      Transform::from_funcs([
        @style.TransformFunc::Translate(Dim::px(x), Dim::px(y)),
      ]),
    )
  }
  @style.Keyframes::new(name, [
    (0.0, f(0.0, 0.0)),
    (0.2, f(-7.0, 3.0)),
    (0.45, f(6.0, -2.0)),
    (0.7, f(-3.0, 1.0)),
    (1.0, f(0.0, 0.0)),
  ])
}

///|
fn kf_out(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(1.0).transform(xf_ty_s(0.0, 1.0))),
    (1.0, Style::new().opacity(0.0).transform(xf_ty_s(12.0, 0.97))),
  ])
}

// ---- styles ----------------------------------------------------------------

///|
fn mono_family() -> String {
  "Consolas, monospace"
}

///|
fn body_style() -> Style {
  Style::new()
  .relative()
  .width_dim(Dim::pct(100.0))
  .height_dim(Dim::pct(100.0))
  .overflow(@style.Overflow::Hidden)
  .margin(Edge::all(0.0))
  .bg(Color::rgb(16, 16, 240))
  .font_family("Inter, system-ui, sans-serif")
}

///|
fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: Color::rgb(16, 16, 240),
    font_family: "Inter, system-ui, sans-serif",
  }
}

///|
fn wall_style() -> Style {
  Style::new()
  .absolute()
  .left(0.0)
  .top(0.0)
  .width_dim(Dim::pct(100.0))
  .height_dim(Dim::pct(100.0))
}

///|
fn stage_style(opened : Int32) -> Style {
  let base = Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
  if opened == 0 {
    base
  } else {
    let name = if opened % 2 == 0 { "shakeA" } else { "shakeB" }
    base.animation(
      anim(
        kf_shake(name),
        320,
        ease=@style.Easing::EaseInOut,
        fill=@style.FillMode::None,
      ),
    )
  }
}

///|
fn type_style(x : Double, y : Double, size : Double, tilt : Double) -> Style {
  Style::new()
  .absolute()
  .left(x)
  .top(y)
  .color(Color::black())
  .font_weight(900.0)
  .letter_spacing(-4.0)
  .line_height(0.9)
  .white_space(@style.WhiteSpace::NoWrap)
  .font_size(size)
  .rotate(tilt)
}

///|
fn place_style(x : Double, y : Double) -> Style {
  Style::new().absolute().left(x).top(y)
}

///|
fn win_style(w : Warning) -> Style {
  let base = Style::new()
    .absolute()
    .left(w.x)
    .top(w.y)
    .width(380.0)
    .z_index(w.id + 1)
  if w.closing {
    base
    .animation(
      anim(
        kf_close("close-" + w.id.to_string()),
        140,
        ease=@style.Easing::CubicBezier(0.3, 0.0, 1.0, 1.0),
        fill=@style.FillMode::Forwards,
      ),
    )
    .pointer_events(false)
  } else {
    base
  }
}

///|
fn shade_style(id : Int32, delay : Int32) -> Style {
  Style::new()
  .absolute()
  .left(7.0)
  .top(7.0)
  .width(380.0)
  .height(152.0)
  .bg(Color::black())
  .animation(anim(kf_shade("shade-" + id.to_string()), 200, delay=delay + 40))
}

///|
fn box_style(id : Int32, delay : Int32) -> Style {
  Style::new()
  .relative()
  .height(148.0)
  .border(@style.Border::new(2.0, Color::black()))
  .bg(Color::rgb(205, 205, 205))
  .shadows([
    @style.Shadow::new(
      x=2.0,
      y=2.0,
      blur=0.0,
      spread=0.0,
      color=Color::white(),
      inset=true,
    ),
    @style.Shadow::new(
      x=-2.0,
      y=-2.0,
      blur=0.0,
      spread=0.0,
      color=Color::rgb(123, 123, 123),
      inset=true,
    ),
  ])
  .animation(anim(kf_pop("pop-" + id.to_string()), 260, delay~))
}

///|
fn title_style(id : Int32, delay : Int32) -> Style {
  Style::new()
  .flex_row()
  .align(@style.Align::Center)
  .height(34.0)
  .margin(Edge::trbl(3.0, 3.0, 3.0, 3.0))
  .padding(Edge::trbl(0.0, 6.0, 0.0, 12.0))
  .bg(Color::rgb(20, 20, 255))
  .color(Color::white())
  .font_family(mono_family())
  .font_weight(700.0)
  .font_size(21.0)
  .letter_spacing(0.5)
  .animation(
    anim(
      kf_flicker("flicker-" + id.to_string()),
      180,
      delay~,
      ease=@style.Easing::Steps(3),
    ),
  )
}

///|
fn x_style() -> Style {
  Style::new()
  .relative()
  .flex_row()
  .align(@style.Align::Center)
  .justify(@style.Justify::Center)
  .width(22.0)
  .height(22.0)
  .bg(Color::white())
  .border(@style.Border::new(2.0, Color::black()))
  .color(Color::black())
  .font_size(15.0)
  .line_height(20.0 / 15.0)
  .text_align(@style.TextAlign::Center)
  .font_family(mono_family())
  .font_weight(700.0)
  .shrink(0.0)
  .transition([@style.Transition::new("all", 80, easing=@style.Easing::EaseOut)])
  .hover(Style::new().bg(Color::black()).color(Color::white()))
  .active(Style::new().scale(0.96))
}

///|
fn msg_style() -> Style {
  Style::new()
  .padding(Edge::trbl(18.0, 18.0, 0.0, 22.0))
  .font_size(22.0)
  .color(Color::rgb(17, 17, 17))
  .letter_spacing(-0.3)
}

///|
fn ok_style() -> Style {
  Style::new()
  .flex_row()
  .align(@style.Align::Center)
  .justify(@style.Justify::Center)
  .margin({
    ..Edge::zero(),
    top: Dim::px(14.0),
    right: Dim::px(18.0),
    left: Dim::auto_(),
  })
  .width(92.0)
  .height(26.0)
  .bg(Color::rgb(205, 205, 205))
  .color(Color::rgb(17, 17, 17))
  .font_size(14.0)
  .shadows([
    @style.Shadow::new(
      x=2.0,
      y=2.0,
      blur=0.0,
      spread=0.0,
      color=Color::white(),
      inset=true,
    ),
    @style.Shadow::new(
      x=-2.0,
      y=-2.0,
      blur=0.0,
      spread=0.0,
      color=Color::rgb(123, 123, 123),
      inset=true,
    ),
    @style.Shadow::new(
      x=0.0,
      y=0.0,
      blur=0.0,
      spread=1.0,
      color=Color::black(),
      inset=false,
    ),
  ])
  .active(
    Style::new()
    .shadows([
      @style.Shadow::new(
        x=-2.0,
        y=-2.0,
        blur=0.0,
        spread=0.0,
        color=Color::white(),
        inset=true,
      ),
      @style.Shadow::new(
        x=2.0,
        y=2.0,
        blur=0.0,
        spread=0.0,
        color=Color::rgb(123, 123, 123),
        inset=true,
      ),
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0,
        color=Color::black(),
        inset=false,
      ),
    ])
    .padding(Edge::trbl(2.0, 0.0, 0.0, 0.0)),
  )
}

///|
fn sticker_style(n : Int32, k : Int32, delay : Int32) -> Style {
  Style::new()
  .padding(Edge::trbl(7.0, 16.0, 9.0, 16.0))
  .bg(Color::rgb(20, 20, 255))
  .color(Color::white())
  .font_size(21.0)
  .letter_spacing(0.2)
  .border(@style.Border::new(2.0, Color::white()))
  .shadows([
    @style.Shadow::new(
      x=0.0,
      y=0.0,
      blur=0.0,
      spread=2.0,
      color=Color::black(),
      inset=false,
    ),
    @style.Shadow::new(
      x=4.0,
      y=4.0,
      blur=0.0,
      spread=2.0,
      color=Color::black(),
      inset=false,
    ),
  ])
  .white_space(@style.WhiteSpace::NoWrap)
  .animation(
    anim(kf_snap("snap-" + n.to_string() + "-" + k.to_string()), 200, delay~),
  )
}

///|
fn term_style(n : Int32) -> Style {
  Style::new()
  .width(440.0)
  .padding(Edge::trbl(16.0, 18.0, 16.0, 18.0))
  .bg(Color::rgb(5, 5, 5))
  .border(@style.Border::new(6.0, Color::rgb(242, 242, 242)))
  .shadows([
    @style.Shadow::new(
      x=0.0,
      y=0.0,
      blur=0.0,
      spread=2.0,
      color=Color::black(),
      inset=false,
    ),
    @style.Shadow::new(
      x=8.0,
      y=8.0,
      blur=0.0,
      spread=2.0,
      color=Color::black(),
      inset=false,
    ),
  ])
  .color(Color::rgb(234, 234, 234))
  .font_family(mono_family())
  .font_size(10.5)
  .line_height(1.45)
  .animation(anim(kf_crt("crt-" + n.to_string()), 320))
}

///|
fn term_line_style(n : Int32, i : Int32, delay : Int32) -> Style {
  Style::new()
  .animation(
    anim(
      kf_line("line-" + n.to_string() + "-" + i.to_string()),
      90,
      delay~,
      ease=@style.Easing::EaseOut,
    ),
  )
  .white_space(@style.WhiteSpace::NoWrap)
  .overflow(@style.Overflow::Hidden)
}

///|
fn cursor_style() -> Style {
  Style::new()
  .inline_block()
  .width(7.0)
  .height(12.0)
  .bg(Color::rgb(234, 234, 234))
  .animation(
    anim(
      kf_blink("blink"),
      1000,
      ease=@style.Easing::Steps(2),
      fill=@style.FillMode::None,
      iters=-1.0,
    ),
  )
}

///|
fn spin_style(n : Int32) -> Style {
  Style::new()
  .width(70.0)
  .height(70.0)
  .animation(
    anim(
      kf_spin("spin-" + n.to_string()),
      14000,
      ease=@style.Easing::Linear,
      fill=@style.FillMode::None,
      iters=-1.0,
    ),
  )
}

///|
fn star_style(n : Int32) -> Style {
  Style::new()
  .width(70.0)
  .height(70.0)
  .bg(Color::rgb(20, 20, 255))
  .clip_path(
    @style.ClipPath::polygon([
      (50.0, 0.0),
      (61.0, 35.0),
      (98.0, 35.0),
      (68.0, 57.0),
      (79.0, 91.0),
      (50.0, 70.0),
      (21.0, 91.0),
      (32.0, 57.0),
      (2.0, 35.0),
      (39.0, 35.0),
    ]),
  )
  .animation(anim(kf_star("star-" + n.to_string()), 280, delay=560))
}

// ---- views -----------------------------------------------------------------

///|
fn dismiss_attrs(id : Int32, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build()
  .role("button")
  .on_click(fn(_d) { emit(CloseWin(id)) })
  .stop_propagation()
}

///|
fn warning_view(w : Warning, emit : @cmd.Emit[Msg]) -> Html {
  let id = w.id
  let x_attrs = dismiss_attrs(id, emit).set_str("aria-label", "Close")
  let box_kids : Array[Html] = [
    @html.div(style=title_style(id, w.delay), [
      @html.div(style=Style::new().grow(1.0), "Windows Failed"),
      @html.div(id="x" + id.to_string(), style=x_style(), attrs=x_attrs, "✕"),
    ]),
  ]
  if w.message {
    let msgs = messages()
    box_kids.push(@html.div(style=msg_style(), msgs[id % msgs.length()]))
    box_kids.push(
      @html.div(
        id="ok" + id.to_string(),
        style=ok_style(),
        attrs=dismiss_attrs(id, emit),
        "OK",
      ),
    )
  }
  @html.div(id="w" + id.to_string(), style=win_style(w), [
    @html.div(style=shade_style(id, w.delay), ""),
    @html.div(style=box_style(id, w.delay), box_kids),
  ])
}

///|
fn panic_view(p : PanicInfo, leaving : Bool) -> Html {
  let n = p.n
  let term_kids : Array[Html] = []
  let lines = kernel_lines()
  for i = 0; i < lines.length(); i = i + 1 {
    term_kids.push(
      @html.div(style=term_line_style(n, i, 200 + i * 22), lines[i]),
    )
  }
  term_kids.push(
    @html.div(
      style=term_line_style(n, lines.length(), 200 + lines.length() * 22),
      [@html.span(style=cursor_style(), "")],
    ),
  )
  let term_place = place_style(p.x, p.y).rotate(p.tilt)
  let root_style = if leaving {
    stage_style(0).animation(
      anim(
        kf_out("out-" + n.to_string()),
        160,
        ease=@style.Easing::CubicBezier(0.3, 0.0, 1.0, 1.0),
        fill=@style.FillMode::Forwards,
      ),
    )
  } else {
    stage_style(0)
  }
  let kids : Array[Html] = [
    @html.div(id="p" + n.to_string() + "t", style=term_place, [
      @html.div(style=term_style(n), term_kids),
    ]),
  ]
  let spots : Array[(Double, Double)] = [
    (250.0, 150.0),
    (420.0, 160.0),
    (300.0, 222.0),
  ]
  let stks = stickers()
  let tlts = tilts()
  for k = 0; k < spots.length(); k = k + 1 {
    let (dx, dy) = spots[k]
    let s = n * 3 + k
    let tilt = tlts[s % tlts.length()]
    kids.push(
      @html.div(
        id="p" + n.to_string() + "s" + k.to_string(),
        style=place_style(p.x + dx, p.y + dy).rotate(tilt),
        [
          @html.div(
            style=sticker_style(n, k, 420 + k * 35),
            stks[s % stks.length()],
          ),
        ],
      ),
    )
  }
  kids.push(
    @html.div(
      id="p" + n.to_string() + "star",
      style=place_style(p.x + 230.0, p.y - 30.0),
      [@html.div(style=spin_style(n), [@html.div(style=star_style(n), "")])],
    ),
  )
  @html.div(id="p" + n.to_string(), style=root_style, kids)
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg], wall_fx : @demos.Fx) -> Html {
  let clicked = m.clicked
  let wall_cv = wall_fx.canvas(
    "failed-wall",
    fn(_b) {
      let t = @demos.now()
      let age = match clicked {
        Some(c) => t - c
        None => -1.0
      }
      [t, age]
    },
    style=wall_style(),
  )
  let words : Array[(String, Double, Double, Double, Double)] = [
    ("IOI", 860.0, 30.0, 150.0, 0.0),
    ("DaLE", 880.0, 236.0, 92.0, 4.0),
    ("NEVATI", 690.0, 410.0, 118.0, -3.0),
    ("UPLINK", 705.0, 535.0, 96.0, 2.0),
    ("ERRO", 760.0, 650.0, 130.0, -1.0),
  ]
  let stage_kids : Array[Html] = []
  for item in words {
    let (word, x, y, size, tilt) = item
    stage_kids.push(@html.div(style=type_style(x, y, size, tilt), word))
  }
  match m.leaving {
    Some(p) => stage_kids.push(panic_view(p, true))
    None => ()
  }
  match m.panic_cur {
    Some(p) => stage_kids.push(panic_view(p, false))
    None => ()
  }
  for w in m.warnings {
    stage_kids.push(warning_view(w, emit))
  }
  @html.body(
    id="wall",
    style=body_style(),
    attrs=@html.Attrs::build().on_click(fn(_d) { emit(WallClick) }),
    [wall_cv, @html.div(style=stage_style(m.opened), stage_kids)],
  )
}

///|
fn failed_app(wall_fx : @demos.Fx) -> @ui.App {
  @ui.elmish(
    model=init_model(),
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions~,
    view=fn(m, emit) { view(m, emit, wall_fx) },
  )
}

///|
fn safe_click(s : @demos.Story, id : String) -> Bool {
  match s.session().bounds(id) {
    Some(_) => s.click(id)
    None => false
  }
}

///|
fn story(s : @demos.Story) -> Unit {
  let wall = fn(st : @demos.Story) { ignore(st.click_at(1060.0, 790.0)) }
  let _ = s.shot("00-idle")
  wall(s)
  s.play("01-cascade", [0, 40, 90, 150, 220, 300, 380, 460, 600, 1000])
  ignore(s.click("x4"))
  s.play("02-close", [0, 60, 120, 200, 400])
  for id = 5; id <= 8; id = id + 1 {
    let bid = (if id % 2 == 1 { "ok" } else { "x" }) + id.to_string()
    ignore(safe_click(s, bid))
    s.tick(500)
  }
  let _ = s.shot("03-after-closing-5")
  wall(s)
  s.play("04-wall-again", [0, 80, 400])
  wall(s)
  wall(s)
  s.tick(500)
  let _ = s.shot("05-wall-three-times")
}

///|
fn make_wall_fx() -> @demos.Fx {
  @demos.Fx::new("wall", WALL, 2, (16, 16, 240))
}

///|
fn main {
  let wall_fx = make_wall_fx()
  @demos.run_app(
    failed_app(wall_fx),
    title="BUI · Windows Failed",
    width=WIN_W.to_int(),
    height=WIN_H.to_int(),
    theme=demo_theme(),
    story~,
    frames=fn(dir) {
      @demos.fx_stills(
        dir,
        WIN_W.to_int(),
        WIN_H.to_int(),
        [("wall", [3.0, -1.0]), ("wall-glitch", [3.1, 0.12])],
        wall_fx,
      )
    },
  )
}
