// Velvet Menu: Persona-style main menu over a GPU water shader. Tilted heavy
// italic items, selection snaps forward with red slash + pink sliver, Enter /
// click / Confirm slides in the sub-menu (following the arrows), C / Escape /
// Close puts it away. Port of upstream demos/src/bin/velvet.rs to typed `Style`.

using @ui {type Html}
using @style {type Style, type Color, type Edge, type Dim, type Transform}

///|
const DESIGN_W : Double = 1280.0
const DESIGN_H : Double = 720.0
const REQUESTS : Double = 73797.0

///|
fn at_table() -> Array[(Double, Double, Double)] {
  [
    (500.0, 168.0, 62.0), (585.0, 232.0, 48.0), (562.0, 270.0, 56.0),
    (510.0, 318.0, 62.0), (590.0, 374.0, 50.0), (548.0, 418.0, 54.0),
    (540.0, 470.0, 50.0), (520.0, 522.0, 56.0), (556.0, 574.0, 50.0),
  ]
}

///|
#derive(Eq)
priv struct Model {
  menu : @demos.MenuState
  started : Double
  now_s : Double
}

///|
priv enum Msg {
  Frame
  Select(Int)
  Confirm
  Close
  Key(String)
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => ({ ..m, now_s: @demos.now() }, @cmd.none)
    Select(i) => {
      let (menu, _) = m.menu.select(i)
      ({ ..m, menu }, @cmd.none)
    }
    Confirm => ({ ..m, menu: m.menu.confirm_at(@demos.now()) }, @cmd.none)
    Close => {
      let (menu, _) = m.menu.close_menu()
      ({ ..m, menu }, @cmd.none)
    }
    Key(k) => {
      let (menu, _) = m.menu.key_at(k, @demos.now())
      ({ ..m, menu }, @cmd.none)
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

// ---- keyframes & transform helpers -----------------------------------------

///|
fn tx_list(x : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateX(Dim::px(x)),
  ])
}

///|
fn item_xf(scale : Double, dx : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Rotate(-14.0),
    @style.TransformFunc::Skew(-12.0, 0.0),
    @style.TransformFunc::Scale(scale, scale),
    @style.TransformFunc::TranslateX(Dim::px(dx)),
  ])
}

///|
fn kf_inkin(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(-60.0))]))),
    (1.0, Style::new().opacity(1.0).transform(tx_list(0.0))),
  ])
}

///|
fn kf_wordin(name : String) -> @style.Keyframes {
  let base = fn(x : Double) -> Transform {
    Transform::from_funcs([
      @style.TransformFunc::Rotate(90.0),
      @style.TransformFunc::TranslateX(Dim::px(x)),
    ])
  }
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(base(80.0))),
    (1.0, Style::new().opacity(1.0).transform(base(0.0))),
  ])
}

///|
fn kf_drop(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(-16.0))]))),
    (1.0, Style::new().opacity(1.0).transform(Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(0.0))]))),
  ])
}

///|
fn kf_drift(name : String) -> @style.Keyframes {
  let f = fn(x : Double, y : Double, deg : Double) -> Style {
    Style::new().transform(
      Transform::from_funcs([
        @style.TransformFunc::Translate(Dim::px(x), Dim::px(y)),
        @style.TransformFunc::Rotate(deg),
      ]),
    )
  }
  @style.Keyframes::new(name, [(0.0, f(0.0, 0.0, 0.0)), (1.0, f(14.0, -22.0, 24.0))])
}

///|
fn kf_flyin(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(item_xf(1.0, 140.0))),
    (1.0, Style::new().opacity(1.0).transform(item_xf(1.0, 0.0))),
  ])
}

///|
fn kf_slash(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().transform(Transform::from_funcs([@style.TransformFunc::ScaleX(0.0)]))),
    (0.7, Style::new().transform(Transform::from_funcs([@style.TransformFunc::ScaleX(1.08)]))),
    (1.0, Style::new().transform(Transform::from_funcs([@style.TransformFunc::ScaleX(1.0)]))),
  ])
}

///|
fn kf_stamp(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().transform(Transform::scale(1.0))),
    (0.4, Style::new().transform(Transform::scale(1.18))),
    (1.0, Style::new().transform(Transform::scale(1.0))),
  ])
}

///|
fn panel_xf(dx : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Skew(-8.0, 0.0),
    @style.TransformFunc::TranslateX(Dim::px(dx)),
  ])
}

///|
fn kf_panelin(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(panel_xf(120.0))),
    (1.0, Style::new().opacity(1.0).transform(panel_xf(0.0))),
  ])
}

///|
fn kf_rowin(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(tx_list(40.0))),
    (1.0, Style::new().opacity(1.0).transform(tx_list(0.0))),
  ])
}

///|
fn kf_panelout(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(1.0).transform(panel_xf(0.0))),
    (1.0, Style::new().opacity(0.0).transform(panel_xf(60.0))),
  ])
}

///|
fn anim(kf : @style.Keyframes, ms : Int, delay? : Int, fill? : @style.FillMode, ease? : @style.Easing, iters? : Double, dir? : @style.AnimDirection) -> @style.Animation {
  @style.Animation::new(
    kf,
    ms,
    easing=ease.unwrap_or(@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)),
    delay_ms=delay.unwrap_or(0),
    iterations=iters.unwrap_or(1.0),
    direction=dir.unwrap_or(@style.AnimDirection::Normal),
    fill_mode=fill.unwrap_or(@style.FillMode::Backwards),
  )
}

// ---- styles -----------------------------------------------------------------

///|
fn body_style() -> Style {
  Style::new()
    .width(DESIGN_W)
    .height(DESIGN_H)
    .relative()
    .overflow(@style.Overflow::Hidden)
    .margin(Edge::all(0.0))
    .bg(Color::rgb(7, 48, 200))
    .font_size(14.0)
}

///|
fn abs_at(x : Double, y : Double, w : Double, h : Double) -> Style {
  Style::new().absolute().left(x).top(y).width(w).height(h)
}

///|
fn ink_style() -> Style {
  abs_at(0.0, 0.0, 520.0, DESIGN_H)
    .bg(Color::rgb(244, 251, 255))
    .clip_path(@style.ClipPath::polygon([(0.0, 0.0), (62.0, 0.0), (38.0, 46.0), (52.0, 100.0), (0.0, 100.0)]))
    .animation(anim(kf_inkin("inkin"), 420))
}

///|
fn ink2_style() -> Style {
  abs_at(0.0, 0.0, 520.0, DESIGN_H)
    .bg(Color::rgb(63, 216, 255))
    .opacity(0.75)
    .clip_path(@style.ClipPath::polygon([(30.0, 52.0), (44.0, 50.0), (56.0, 100.0), (40.0, 100.0)]))
    .animation(anim(kf_inkin("inkin2"), 420, delay=80))
}

///|
fn bar_style() -> Style {
  abs_at(0.0, 0.0, 38.0, 280.0).bg(Color::rgb(122, 122, 122))
}

///|
fn shard_style(i : Int, x : Double, y : Double, hex : Int, delay : Int) -> Style {
  abs_at(x, y, 34.0, 46.0)
    .bg(@demos.style_rgb(hex))
    .clip_path(@style.ClipPath::polygon([(50.0, 0.0), (100.0, 60.0), (30.0, 100.0)]))
    .rotate((i * 40).to_double())
    .animation(
      anim(
        kf_drift("drift"),
        6000,
        delay=-delay,
        iters=-1.0,
        dir=@style.AnimDirection::Alternate,
        ease=@style.Easing::EaseInOut,
      ),
    )
}

///|
fn menuword_style() -> Style {
  Style::new()
    .absolute()
    .left(-150.0)
    .top(250.0)
    .font_size(230.0)
    .font_weight(900.0)
    .letter_spacing(-14.0)
    .color(Color::rgb(5, 5, 5))
    .white_space(@style.WhiteSpace::NoWrap)
    .transform(
      Transform::from_funcs([
        @style.TransformFunc::Rotate(90.0),
        @style.TransformFunc::TranslateX(Dim::px(0.0)),
      ]),
    )
    .animation(anim(kf_wordin("wordin"), 520))
}

///|
fn wallet_style() -> Style {
  abs_at(112.0, 38.0, 178.0, 64.0)
    .border(@style.Border::new(2.0, Color::rgb(0, 0, 0)).radius(0.0))
    .bg(Color::rgba(255, 255, 255, 0.92))
    .padding(Edge::trbl(6.0, 12.0, 6.0, 12.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .animation(anim(kf_drop("drop"), 360, delay=120))
}

///|
fn yen_style() -> Style {
  Style::new().font_size(28.0).font_weight(300.0).color(Color::black()).letter_spacing(-1.0).line_height(1.1)
}

///|
fn wallet_small_style() -> Style {
  Style::new().block().font_size(10.0).font_weight(700.0).italic().color(Color::black())
}

///|
fn item_style(i : Int, x : Double, y : Double, on : Bool, dim : Bool) -> Style {
  let (_, _, fs) = at_table()[i]
  let (sc, dx, col) = if dim {
    if on {
      (1.2, -38.0, Color::rgb(5, 5, 5))
    } else {
      (1.0, -30.0, Color::rgb(138, 244, 255))
    }
  } else if on {
    (1.2, -8.0, Color::rgb(5, 5, 5))
  } else {
    (1.0, 0.0, Color::rgb(138, 244, 255))
  }
  let base = Style::new()
    .absolute()
    .left(x)
    .top(y)
    .z_index(if on { 20 } else { 10 })
    .padding(Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .font_size(fs)
    .font_weight(900.0)
    .color(col)
    .letter_spacing(-3.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .line_height(1.0)
    .transform_origin(@style.Origin::new(Dim::px(0.0), Dim::pct(50.0)))
    .transform(item_xf(sc, dx))
    .transition([@style.Transition::new("all", 180, easing=@style.Easing::CubicBezier(0.34, 1.56, 0.64, 1.0))])
    .animation(anim(kf_flyin("flyin"), 340, delay=200 + i * 35))
  let with_op = if dim && !on { base.opacity(0.4) } else { base.opacity(1.0) }
  with_op
}

///|
fn slash_style(item_w : Double, picks : Int) -> Style {
  let mut st = Style::new()
    .absolute()
    .left(-26.0)
    .width(item_w + 50.0)
    .bg(Color::rgb(255, 21, 48))
    .clip_path(@style.ClipPath::polygon([(0.0, 62.0), (100.0, 0.0), (93.0, 100.0), (2.0, 100.0)]))
    .transform_origin(@style.Origin::new(Dim::px(0.0), Dim::pct(50.0)))
    .animation(anim(kf_slash("slash-" + picks.to_string()), 160))
  st = { ..st, top: Some(Dim::pct(18.0)), height: Some(Dim::pct(70.0)) }
  st
}

///|
fn sliver_style(item_w : Double, picks : Int) -> Style {
  let mut st = Style::new()
    .absolute()
    .left(-12.0)
    .width(item_w + 72.0)
    .bg(Color::rgb(255, 143, 208))
    .clip_path(@style.ClipPath::polygon([(93.0, 12.0), (100.0, 4.0), (97.0, 96.0), (94.5, 96.0)]))
    .transform_origin(@style.Origin::new(Dim::px(0.0), Dim::pct(50.0)))
    .animation(anim(kf_slash("slash-sliver-" + picks.to_string()), 160, delay=40))
  st = { ..st, top: Some(Dim::pct(6.0)), height: Some(Dim::pct(80.0)) }
  st
}

///|
fn panel_style(leaving : Bool, confirms : Int) -> Style {
  let base = Style::new()
    .absolute()
    .right(70.0)
    .top(120.0)
    .width(400.0)
    .padding(Edge::trbl(18.0, 26.0, 22.0, 26.0))
    .bg(Color::rgb(244, 251, 255))
    .shadow(@style.Shadow::new(x=10.0, y=10.0, blur=0.0, color=Color::rgb(5, 5, 5)))
    .z_index(30)
    .transform(panel_xf(0.0))
  if leaving {
    base.animation(anim(kf_panelout("panelout"), 150, fill=@style.FillMode::Forwards, ease=@style.Easing::CubicBezier(0.3, 0.0, 1.0, 1.0))).pointer_events(false)
  } else {
    base.animation(anim(kf_panelin("panelin-" + confirms.to_string()), 300))
  }
}

///|
fn panel_h2_style() -> Style {
  Style::new()
    .margin(Edge::trbl(0.0, 0.0, 10.0, 0.0))
    .font_size(34.0)
    .font_weight(900.0)
    .italic()
    .color(Color::rgb(5, 5, 5))
    .letter_spacing(-2.0)
    .border({ width: Edge::trbl(0.0, 0.0, 5.0, 0.0), color: Color::rgb(255, 21, 48), radius: 0.0 })
    .padding(Edge::trbl(0.0, 0.0, 4.0, 0.0))
}

///|
fn row_style(k : Int) -> Style {
  Style::new()
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .padding(Edge::all(8.0))
    .font_size(16.0)
    .font_weight(700.0)
    .color(Color::rgb(8, 42, 110))
    .transition([@style.Transition::new("all", 80)])
    .hover(Style::new().bg(Color::rgb(5, 5, 5)).color(Color::rgb(138, 244, 255)))
    .animation(anim(kf_rowin("rowin"), 220, delay=120 + k * 40))
}

///|
fn hint_style() -> Style {
  let mut st = Style::new()
    .absolute()
    .right(0.0)
    .width(330.0)
    .color(Color::white())
    .z_index(30)
  st = { ..st, bottom: Some(Dim::px(74.0)) }
  st
}

///|
fn hint_what_style() -> Style {
  Style::new().font_size(30.0).font_weight(700.0).italic().letter_spacing(-1.0).padding(Edge::trbl(0.0, 0.0, 0.0, 14.0))
}

///|
fn hint_kind_style() -> Style {
  Style::new().font_size(12.0).font_weight(700.0).padding(Edge::trbl(0.0, 0.0, 0.0, 14.0)).border({ width: Edge::trbl(0.0, 0.0, 2.0, 0.0), color: Color::white(), radius: 0.0 })
}

///|
fn keys_style() -> Style {
  let mut st = Style::new()
    .absolute()
    .right(30.0)
    .flex_row()
    .gap(10.0)
    .color(Color::white())
    .font_size(24.0)
    .font_weight(700.0)
    .italic()
    .z_index(30)
  st = { ..st, bottom: Some(Dim::px(22.0)) }
  st
}

///|
fn key_box_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .padding(Edge::xy(4.0, 6.0))
    .transition([@style.Transition::new("transform", 120)])
    .active(Style::new().transform(Transform::scale(0.96)))
}

///|
fn cap_style() -> Style {
  let b = Style::new()
    .width(22.0)
    .height(22.0)
    .border(@style.Border::new(2.0, Color::white()).radius(3.0))
    .font_size(12.0)
    
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
  { ..b, italic: Some(false) }
}

///|
fn demo_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: Color::rgb(7, 48, 200) }
}

// ---- view -------------------------------------------------------------------

///|
fn panel_view(i : Int, leaving : Bool, confirms : Int) -> Html {
  let entry = @demos.menu_entries()[i]
  let kids : Array[Html] = [@html.h2(style=panel_h2_style(), entry.name)]
  for k = 0; k < entry.rows.length(); k = k + 1 {
    let (name, value) = entry.rows[k]
    kids.push(
      @html.div(style=row_style(k), [
        @html.span(name),
        @html.b(style=Style::new().font_weight(400.0).color(Color::rgb(85, 118, 176)), value),
      ]),
    )
  }
  @html.div(
    id="panel" + i.to_string() + "-" + confirms.to_string(),
    style=panel_style(leaving, confirms),
    kids,
  )
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg], water : @demos.Fx) -> Html {
  let now = @demos.now()
  let confirmed = m.menu.confirmed
  let water_cv = water.canvas(
    "velvet-water",
    fn(_b) { [now, confirmed.map_or(-1.0, fn(c) { now - c })] },
    style=Style::new().absolute().left(0.0).top(0.0).width(1280.0).height(720.0),
  )
  // counter count-up on first light (ease-out cubic after 0.3s over 0.9s)
  let k = ((now - m.started - 0.3) / 0.9).clamp(min=0.0, max=1.0)
  let n = @demos.round_int(REQUESTS * @demos.ease_out(k))

  let left_kids : Array[Html] = [
    @html.div(id="bar", style=bar_style(), ""),
    @html.div(id="ink", style=ink_style(), ""),
    @html.div(id="ink2", style=ink2_style(), ""),
  ]
  let shard_data = [
    (250.0, 120.0, 0xff6fd8, 0),
    (330.0, 300.0, 0x3fd8ff, 1500),
    (180.0, 470.0, 0x9b6bff, 800),
    (420.0, 560.0, 0xff6fd8, 2300),
    (90.0, 610.0, 0x3fd8ff, 400),
  ]
  for i = 0; i < shard_data.length(); i = i + 1 {
    let (x, y, col, delay) = shard_data[i]
    left_kids.push(@html.div(style=shard_style(i, x, y, col, delay), ""))
  }
  left_kids.push(@html.div(id="menuword", style=menuword_style(), "MENU"))

  let menu_kids : Array[Html] = []
  let entries = @demos.menu_entries()
  for i = 0; i < entries.length(); i = i + 1 {
    let (x, y, fs) = at_table()[i]
    let on = i == m.menu.sel
    let dim = m.menu.open is Some(_)
    let tw = @kit.text_measure(entries[i].name, size=fs, flags=@kit.FONT_BOLD)
    let item_w = tw + 20.0
    let kids : Array[Html] = []
    if on {
      kids.push(@html.div(style=slash_style(item_w, m.menu.picks), ""))
      kids.push(@html.div(style=sliver_style(item_w, m.menu.picks), ""))
    }
    let label_style = if on && m.menu.open == Some(i) {
      Style::new()
        .relative()
        .z_index(2)
        .inline_block()
        .animation(anim(kf_stamp("stamp-" + m.menu.confirms.to_string()), 260, fill=@style.FillMode::None))
    } else {
      Style::new().relative().z_index(2).inline_block()
    }
    kids.push(@html.span(style=label_style, entries[i].name))
    let st = item_style(i, x, y, on, dim)
    menu_kids.push(
      @html.div(
        id="m" + i.to_string(),
        style=st,
        attrs=@html.Attrs::build()
          .on_mouseenter(fn(_d) { emit(Select(i)) })
          .on_click(fn(_d) { @cmd.batch([emit(Select(i)), emit(Confirm)]) }),
        kids,
      ),
    )
  }

  let ui_kids : Array[Html] = [
    @html.div(style=Style::new().absolute().left(0.0).top(0.0), left_kids),
    @html.div(style=wallet_style(), [
      @html.div(style=yen_style(), @demos.commas(n)),
      @html.small(style=wallet_small_style(), "requests today"),
    ]),
    @html.div(style=Style::new().absolute().left(0.0).top(0.0).width(1280.0).height(720.0), menu_kids),
  ]
  match m.menu.closing {
    Some(ci) => ui_kids.push(panel_view(ci, true, m.menu.confirms))
    None => ()
  }
  match m.menu.open {
    Some(oi) => ui_kids.push(panel_view(oi, false, m.menu.confirms))
    None => ()
  }
  ui_kids.push(
    @html.div(style=hint_style(), [
      @html.div(style=hint_what_style(), m.menu.hint()),
      @html.div(style=hint_kind_style(), "Command"),
    ]),
  )
  ui_kids.push(
    @html.div(style=keys_style(), [
      @html.div(
        id="confirm",
        style=key_box_style(),
        on_click=emit(Confirm),
        [@html.div(style=cap_style(), "⏎"), @html.span("Confirm")],
      ),
      @html.div(
        id="close",
        style=key_box_style(),
        on_click=emit(Close),
        [@html.div(style=cap_style(), "C"), @html.span("Close")],
      ),
    ]),
  )

  @html.body(style=body_style(), [
    water_cv,
    @html.div(style=Style::new().absolute().left(0.0).top(0.0).width(1280.0).height(720.0), ui_kids),
  ])
}

///|
fn velvet_app() -> @ui.App {
  let water = @demos.Fx::new("water", WATER, 2, (14, 110, 230))
  let t0 = @demos.now()
  @ui.elmish(
    model={ menu: @demos.MenuState::new(), started: t0, now_s: t0 },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit, water) },
  )
}

///|
fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 150, 300, 450, 700, 1200])
  let _ = s.hover_at(5.0, 5.0)
  let _ = s.key("Down")
  s.play("01-down", [0, 60, 120, 200, 400])
  let _ = s.key("Return")
  s.play("02-return", [0, 80, 300, 600])
  let _ = s.key("Down")
  s.play("03-down-while-open", [0, 300])
  let _ = s.click("m6")
  s.play("04-click", [0, 80, 600])
  let _ = s.click("close")
  s.play("05-close", [0, 80, 300])
}

///|
fn main {
  let water = @demos.Fx::new("water", WATER, 2, (14, 110, 230))
  @demos.run_app(
    velvet_app(),
    title="BUI · Velvet Menu",
    width=1280,
    height=720,
    theme=demo_theme(),
    story=story,
    frames=fn(dir) {
      @demos.fx_stills(
        dir,
        1280,
        720,
        [("water", [4.0, -1.0]), ("water-confirm", [4.1, 0.05])],
        water,
      )
    },
  )
}
