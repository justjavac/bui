// Phantom: Persona 5-style main menu with a GPU scene shader, ransom-note type,
// popping selected letters, pointer shard, slamming labels/cards and sub-menu
// panels. Port of upstream demos/src/bin/phantom.rs to typed `Style`.

using @style {type Style, type Color, type Edge, type Dim, type Transform}

///|
const DESIGN_W : Double = 1280.0
const DESIGN_H : Double = 720.0

///|
fn at_table() -> Array[(Double, Double, Double)] {
  [
    (720.0, 128.0, 40.0), (735.0, 176.0, 36.0), (712.0, 218.0, 38.0),
    (690.0, 260.0, 40.0), (668.0, 304.0, 36.0), (650.0, 344.0, 38.0),
    (700.0, 386.0, 36.0), (680.0, 430.0, 38.0), (650.0, 474.0, 36.0),
  ]
}

///|
fn font_families() -> Array[String] {
  [
    "Inter", "Georgia", "Impact", "Consolas", "Times New Roman", "Arial Black",
    "Courier New",
  ]
}

///|
fn ransom_hash(a : UInt, b : UInt) -> UInt {
  let mut h = (a * 0x9E3779B9U) ^ (b * 0x85EBCA6BU)
  h = h ^ (h >> 15)
  h = h * 0x2C1B3C6DU
  h ^ (h >> 12)
}

///|
priv enum Voice {
  Plain
  Loud(UInt)
}

///|
priv struct LetterSpec {
  font : String
  font_size : Double
  tilt : Double
  shown : String
  cls : String
  weight : Double
}

///|
fn letter_spec(ch : Char, k : Int, seed : UInt, size : Double, loud : Bool) -> LetterSpec {
  let h = ransom_hash(seed, k.reinterpret_as_uint() + 1U)
  let fonts = font_families()
  let font = fonts[(h % 7U).reinterpret_as_int()]
  let scale = 0.82 + (((h >> 3) & 0xFFU) % 41U).to_double() / 100.0
  let tilt = (((h >> 11) & 0xFFU) % 19U).to_double() - 9.0
  let lower = (h >> 17) % 3U == 0U
  let shown = if lower {
    ch.to_ascii_lowercase().to_string()
  } else {
    ch.to_ascii_uppercase().to_string()
  }
  let cls = if loud {
    match ((h >> 20) % 5U).reinterpret_as_int() {
      0 => "blood"
      1 => "paper"
      2 => "sky"
      3 => "ink"
      _ => "paper"
    }
  } else {
    match ((h >> 20) % 7U).reinterpret_as_int() {
      0 => "ink"
      1 => "paper"
      _ => "g"
    }
  }
  let weight = if (h >> 24) % 2U == 0U { 900.0 } else { 700.0 }
  { font, font_size: size * scale, tilt, shown, cls, weight }
}

///|
fn scene_fx() -> @demos.Fx {
  @demos.Fx::new("phantom", SCENE, 2, (140, 0, 16))
}

// ---- model & messages -------------------------------------------------------

///|
#derive(Eq)
priv struct Model {
  menu : @demos.MenuState
  now_s : Double
  exit_seq : Int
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
fn with_menu(m : Model, menu : @demos.MenuState) -> Model {
  let switched_open = match (m.menu.open, menu.open) {
    (Some(a), Some(b)) => a != b
    _ => false
  }
  let bump = (m.menu.open is Some(_) && menu.open is None) || switched_open
  { ..m, menu, exit_seq: if bump { m.exit_seq + 1 } else { m.exit_seq } }
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => ({ ..m, now_s: @demos.now() }, @cmd.none)
    Select(i) => {
      let (menu, _) = m.menu.select(i)
      (with_menu(m, menu), @cmd.none)
    }
    Confirm => (with_menu(m, m.menu.confirm_at(@demos.now())), @cmd.none)
    Close => {
      let (menu, _) = m.menu.close_menu()
      (with_menu(m, menu), @cmd.none)
    }
    Key(k) => {
      let (menu, _) = m.menu.key_at(k, @demos.now())
      (with_menu(m, menu), @cmd.none)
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
fn pop_xf(s : Double, deg : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Scale(s, s),
    @style.TransformFunc::Rotate(deg),
  ])
}

///|
fn drop_xf(dy : Double, on : Bool) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Rotate(if on { -6.0 } else { -3.0 }),
    @style.TransformFunc::Scale(
      if on { 1.22 } else { 1.0 },
      if on { 1.22 } else { 1.0 },
    ),
    @style.TransformFunc::TranslateY(Dim::px(dy)),
  ])
}

///|
fn shard_xf(dx : Double, s : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateX(Dim::px(dx)),
    @style.TransformFunc::Scale(s, s),
  ])
}

///|
fn slam_xf(s : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::Scale(s, s)])
}

///|
fn panel_xf(dx : Double, s : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Rotate(-4.0),
    @style.TransformFunc::TranslateX(Dim::px(dx)),
    @style.TransformFunc::Scale(s, s),
  ])
}

///|
fn tx_x(x : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(x))])
}

///|
fn key_xf(s : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Rotate(-3.0),
    @style.TransformFunc::Scale(s, s),
  ])
}

///|
fn anim(
  kf : @style.Keyframes,
  ms : Int,
  delay? : Int,
  fill? : @style.FillMode,
  ease? : @style.Easing,
) -> @style.Animation {
  @style.Animation::new(
    kf,
    ms,
    easing=ease.unwrap_or(@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)),
    delay_ms=delay.unwrap_or(0),
    iterations=1.0,
    direction=@style.AnimDirection::Normal,
    fill_mode=fill.unwrap_or(@style.FillMode::Backwards),
  )
}

///|
fn kf_pop(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(pop_xf(0.4, -20.0))),
    (0.6, Style::new().opacity(1.0).transform(pop_xf(1.25, 4.0))),
    (1.0, Style::new().opacity(1.0).transform(pop_xf(1.0, 0.0))),
  ])
}

///|
fn kf_drop() -> @style.Keyframes {
  @style.Keyframes::new("drop", [
    (0.0, Style::new().opacity(0.0).transform(drop_xf(-24.0, false))),
    (1.0, Style::new().opacity(1.0).transform(drop_xf(0.0, false))),
  ])
}

///|
fn kf_shard(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(shard_xf(-30.0, 0.3))),
    (1.0, Style::new().opacity(1.0).transform(shard_xf(0.0, 1.0))),
  ])
}

///|
fn kf_slam(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(slam_xf(1.6))),
    (1.0, Style::new().opacity(1.0).transform(slam_xf(1.0))),
  ])
}

///|
fn kf_panelin(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(panel_xf(140.0, 1.1))),
    (0.7, Style::new().opacity(1.0).transform(panel_xf(-8.0, 0.98))),
    (1.0, Style::new().opacity(1.0).transform(panel_xf(0.0, 1.0))),
  ])
}

///|
fn kf_rowin(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(tx_x(36.0))),
    (1.0, Style::new().opacity(1.0).transform(tx_x(0.0))),
  ])
}

///|
fn kf_panelout(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(1.0).transform(panel_xf(0.0, 1.0))),
    (1.0, Style::new().opacity(0.0).transform(panel_xf(60.0, 1.0))),
  ])
}

// ---- palette & styles -------------------------------------------------------

///|
fn c_ink() -> Color {
  Color::rgb(5, 5, 5)
}

///|
fn c_paper() -> Color {
  Color::rgb(242, 242, 242)
}

///|
fn c_blood() -> Color {
  Color::rgb(224, 0, 27)
}

///|
fn c_sky() -> Color {
  Color::rgb(63, 232, 255)
}

///|
fn body_style() -> Style {
  Style::new()
    .width(DESIGN_W)
    .height(DESIGN_H)
    .relative()
    .overflow(@style.Overflow::Hidden)
    .margin(Edge::all(0.0))
    .bg(Color::rgb(138, 0, 16))
    .color(Color::white())
    .font_family("Inter")
    .font_size(16.0)
    .line_height(1.35)
}

///|
fn scene_style() -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(DESIGN_W).height(DESIGN_H)
}

///|
fn g_text_outline_filters() -> Array[@style.Filter] {
  let black = Color::rgb(0, 0, 0)
  [
    @style.Filter::DropShadow(@style.Shadow::new(x=2.0, y=2.0, blur=0.0, spread=0.0, color=black)),
    @style.Filter::DropShadow(@style.Shadow::new(x=-1.0, y=-1.0, blur=0.0, spread=0.0, color=black)),
    @style.Filter::DropShadow(@style.Shadow::new(x=1.0, y=-1.0, blur=0.0, spread=0.0, color=black)),
    @style.Filter::DropShadow(@style.Shadow::new(x=-1.0, y=1.0, blur=0.0, spread=0.0, color=black)),
  ]
}

///|
fn g_letter_style(spec : LetterSpec, margin_x : Double) -> Style {
  let base = Style::new()
    .inline_block()
    .line_height(1.0)
    .padding(Edge::trbl(1.0, 3.0, 1.0, 3.0))
    .margin(Edge::trbl(0.0, margin_x, 0.0, margin_x))
    .shrink(0.0)
    .font_family(spec.font)
    .font_size(spec.font_size)
    .font_weight(spec.weight)
    .white_space(@style.WhiteSpace::NoWrap)
    .transform(Transform::from_funcs([@style.TransformFunc::Rotate(spec.tilt)]))
  match spec.cls {
    "ink" => base.bg(c_ink()).color(Color::white())
    "paper" => base.bg(c_paper()).color(c_ink())
    "blood" => base.bg(c_blood()).color(Color::white())
    "sky" => base.bg(c_sky()).color(c_ink())
    _ => base.color(Color::white()).filters(g_text_outline_filters())
  }
}

///|
fn ransom(text : String, seed : UInt, size : Double, voice : Voice) -> @ui.Html {
  let loud = match voice {
    Voice::Loud(_) => true
    Voice::Plain => false
  }
  let chars = text.to_array()
  let kids : Array[@ui.Html] = []
  for k = 0; k < chars.length(); k = k + 1 {
    let ch = chars[k]
    if ch == ' ' {
      kids.push(
        @html.div(
          style=Style::new().width(size * 0.3).height(size).shrink(0.0).margin(Edge::all(0.0)),
          "",
        ),
      )
    } else {
      let spec = letter_spec(ch, k, seed, size, loud)
      match voice {
        Voice::Loud(pick) => {
          let outer = Style::new()
            .inline_flex()
            .justify(@style.Justify::Center)
            .align(@style.Align::Center)
            .shrink(0.0)
            .margin(Edge::trbl(0.0, -1.0, 0.0, -1.0))
            .opacity(1.0)
            .transform(pop_xf(1.0, 0.0))
            .animation(
              anim(kf_pop("pop-" + pick.to_string()), 200, delay=k * 18, fill=@style.FillMode::Backwards),
            )
          kids.push(
            @html.div(
              id="g" + seed.to_string() + "-" + pick.to_string() + "-" + k.to_string(),
              style=outer,
              [@html.span(style=g_letter_style(spec, 0.0), spec.shown)],
            ),
          )
        }
        Voice::Plain =>
          kids.push(@html.span(style=g_letter_style(spec, -1.0), spec.shown))
      }
    }
  }
  @html.div(
    style=Style::new().inline_flex().direction(@style.Direction::Row).align(@style.Align::Center).gap(0.0),
    kids,
  )
}

///|
fn item_outer_style(right_x : Double, y : Double, on : Bool) -> Style {
  Style::new()
    .absolute()
    .right(DESIGN_W - right_x)
    .top(y)
    .z_index(if on { 20 } else { 10 })
    .white_space(@style.WhiteSpace::NoWrap)
}

///|
fn item_anim_style(i : Int, on : Bool) -> Style {
  let base = Style::new()
    .block()
    .transform_origin(@style.Origin::percent(100.0, 50.0))
    .transform(drop_xf(0.0, on))
    .animation(anim(kf_drop(), 320, delay=150 + i * 30, fill=@style.FillMode::Backwards))
  if on {
    base.transition([
      @style.Transition::new("transform", 180, easing=@style.Easing::CubicBezier(0.34, 1.56, 0.64, 1.0)),
    ])
  } else {
    base
  }
}

///|
fn strip_style(on : Bool) -> Style {
  let base = Style::new()
    .inline_flex()
    .direction(@style.Direction::Row)
    .align(@style.Align::Center)
    .padding(Edge::trbl(2.0, 8.0, 4.0, 8.0))
  if on {
    base.bg(Color::transparent())
  } else {
    base
      .bg(c_ink())
      .clip_path(
        @style.ClipPath::polygon([(2.0, 8.0), (100.0, 0.0), (97.0, 100.0), (0.0, 92.0)]),
      )
  }
}

///|
fn shard_style(picks : Int) -> Style {
  Style::new()
    .absolute()
    .right(-46.0)
    .top(-6.0)
    .width(52.0)
    .height(46.0)
    .bg(c_sky())
    .clip_path(@style.ClipPath::polygon([(0.0, 40.0), (100.0, 0.0), (30.0, 100.0)]))
    .transform(shard_xf(0.0, 1.0))
    .animation(
      anim(
        kf_shard("shard-" + picks.to_string()),
        180,
        delay=60,
        fill=@style.FillMode::Backwards,
      ),
    )
}

///|
fn label_pos_style(x : Double, y : Double) -> Style {
  Style::new().absolute().left(x).top(y).white_space(@style.WhiteSpace::NoWrap)
}

///|
fn label_anim_style(tilt : Double, delay : Int, shadow_pad : Double) -> Style {
  Style::new()
    .flex_col()
    .align(@style.Align::Start)
    .padding(Edge::trbl(0.0, shadow_pad, shadow_pad, 0.0))
    .transform_origin(@style.Origin::percent(0.0, 50.0))
    .transform(Transform::from_funcs([@style.TransformFunc::Rotate(tilt)]))
    .animation(anim(kf_slam("slam"), 260, delay=delay, fill=@style.FillMode::Backwards))
}

///|
fn card_style(font_size? : Double = 16.0) -> Style {
  Style::new()
    .flex_col()
    .bg(c_paper())
    .color(c_ink())
    .padding(Edge::trbl(6.0, 16.0, 6.0, 16.0))
    .shadow(@style.Shadow::new(x=6.0, y=6.0, blur=0.0, spread=0.0, color=c_ink()))
    .font_weight(800.0)
    .font_size(font_size)
    .line_height(1.2)
}

///|
fn card_black_style() -> Style {
  Style::new()
    .flex_col()
    .bg(c_ink())
    .color(Color::white())
    .padding(Edge::trbl(6.0, 16.0, 6.0, 16.0))
    .shadow(@style.Shadow::new(x=6.0, y=6.0, blur=0.0, spread=0.0, color=c_paper()))
    .font_weight(800.0)
    .font_size(16.0)
    .line_height(1.2)
    .text_align(@style.TextAlign::Center)
}

///|
fn card_small_style() -> Style {
  Style::new()
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(13.0)
    .letter_spacing(1.0)
    .font_weight(700.0)
    .line_height(1.2)
}

///|
fn hint_style(sel : Int) -> Style {
  Style::new()
    .absolute()
    .left(560.0)
    .top(622.0)
    .bg(c_ink())
    .color(Color::white())
    .padding(Edge::trbl(2.0, 10.0, 2.0, 10.0))
    .font_size(22.0)
    .italic()
    .font_weight(700.0)
    .line_height(1.2)
    .border(@style.Border::new(2.0, Color::white()).radius(0.0))
    .transform(Transform::from_funcs([@style.TransformFunc::Rotate(-4.0)]))
    .animation(
      anim(kf_slam("slam-hint-" + sel.to_string()), 200, fill=@style.FillMode::Backwards),
    )
}

///|
fn keys_style() -> Style {
  Style::new()
    .absolute()
    .right(26.0)
    .bottom(18.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0)
}

///|
fn key_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .padding(Edge::trbl(4.0, 10.0, 4.0, 10.0))
    .bg(c_paper())
    .color(c_ink())
    .border(@style.Border::new(3.0, c_ink()).radius(0.0))
    .font_size(20.0)
    .font_weight(800.0)
    .italic()
    .line_height(1.2)
    .transform(key_xf(1.0))
    .transition([@style.Transition::new("transform", 120)])
    .active(Style::new().transform(key_xf(0.96)))
}

///|
fn cap_style() -> Style {
  let st = Style::new()
    .width(22.0)
    .height(22.0)
    .border(@style.Border::new(2.0, c_ink()).radius(0.0))
    .font_size(12.0)
    .font_weight(800.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .line_height(1.0)
  { ..st, italic: Some(false) }
}

///|
fn panel_outer_style(leaving : Bool) -> Style {
  let base = Style::new()
    .absolute()
    .right(30.0)
    .top(330.0)
    .z_index(30)
    .flex_col()
    .align(@style.Align::Start)
  if leaving {
    base.pointer_events(false)
  } else {
    base
  }
}

///|
fn panel_anim_style(leaving : Bool, confirms : Int, exit_seq : Int) -> Style {
  let base = Style::new()
    .flex_col()
    .align(@style.Align::Start)
    .padding(Edge::trbl(0.0, 10.0, 10.0, 0.0))
    .transform(panel_xf(0.0, 1.0))
  if leaving {
    base
      .animation(
        anim(
          kf_panelout("panelout-" + exit_seq.to_string()),
          140,
          fill=@style.FillMode::Forwards,
          ease=@style.Easing::CubicBezier(0.3, 0.0, 1.0, 1.0),
        ),
      )
      .pointer_events(false)
  } else {
    base.animation(
      anim(kf_panelin("panelin-" + confirms.to_string()), 260, fill=@style.FillMode::Backwards),
    )
  }
}

///|
fn panel_box_style(leaving : Bool) -> Style {
  let base = Style::new()
    .width(360.0)
    .padding(Edge::trbl(16.0, 22.0, 20.0, 22.0))
    .bg(c_ink())
    .border(@style.Border::new(4.0, c_paper()).radius(0.0))
    .shadow(@style.Shadow::new(x=10.0, y=10.0, blur=0.0, spread=0.0, color=c_blood()))
    .flex_col()
  if leaving {
    base.pointer_events(false)
  } else {
    base
  }
}

///|
fn row_style(k : Int, confirms : Int) -> Style {
  Style::new()
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .align(@style.Align::Center)
    .gap(16.0)
    .padding(Edge::trbl(6.0, 10.0, 6.0, 10.0))
    .font_size(16.0)
    .font_weight(800.0)
    .color(Color::white())
    .line_height(1.2)
    .transform(tx_x(0.0))
    .transition([@style.Transition::new("background-color", 80)])
    .hover(Style::new().bg(c_blood()))
    .animation(
      anim(kf_rowin("rowin-" + confirms.to_string()), 200, delay=110 + k * 40, fill=@style.FillMode::Backwards),
    )
}

///|
fn row_b_style() -> Style {
  Style::new()
    .font_weight(600.0)
    .color(Color::rgb(189, 189, 189))
    .italic()
}

///|
fn panel_head_style() -> Style {
  Style::new().margin(Edge::trbl(0.0, 0.0, 10.0, 0.0))
}

///|
fn ui_style() -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(DESIGN_W).height(DESIGN_H)
}

///|
fn menu_box_style() -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(DESIGN_W).height(DESIGN_H)
}

///|
fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: Color::rgb(138, 0, 16),
    font_family: "Inter",
    font_size: 16.0,
  }
}

// ---- view -------------------------------------------------------------------

///|
fn panel_view(i : Int, leaving : Bool, confirms : Int, exit_seq : Int) -> @ui.Html {
  let entry = @demos.menu_entries()[i]
  let kids : Array[@ui.Html] = [
    @html.div(
      style=panel_head_style(),
      [ransom(entry.name, (900 + i).reinterpret_as_uint(), 30.0, Voice::Loud(confirms.reinterpret_as_uint()))],
    ),
  ]
  for k = 0; k < entry.rows.length(); k = k + 1 {
    let (name, value) = entry.rows[k]
    kids.push(
      @html.div(style=row_style(k, confirms), [
        @html.span(name),
        @html.b(style=row_b_style(), value),
      ]),
    )
  }
  let anim_id = if leaving {
    "panel-out-" + i.to_string() + "-" + exit_seq.to_string()
  } else {
    "panel-anim-" + i.to_string() + "-" + confirms.to_string()
  }
  @html.div(
    id="panel" + i.to_string() + "-" + confirms.to_string(),
    style=panel_outer_style(leaving),
    [
      @html.div(
        id=anim_id,
        style=panel_anim_style(leaving, confirms, exit_seq),
        [@html.div(style=panel_box_style(leaving), kids)],
      ),
    ],
  )
}

///|
fn label_box(
  x : Double,
  y : Double,
  tilt : Double,
  delay : Int,
  shadow_pad : Double,
  kid : @ui.Html,
) -> @ui.Html {
  @html.div(style=label_pos_style(x, y), [
    @html.div(style=label_anim_style(tilt, delay, shadow_pad), [kid]),
  ])
}

///|
fn scene_floats(t : Double, confirmed : Double?) -> Array[Double] {
  [t, confirmed.map_or(-1.0, fn(c) { t - c })]
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg], fx : @demos.Fx) -> @ui.Html {
  let confirmed = m.menu.confirmed
  let scene_cv = fx.canvas(
    "phantom-scene",
    fn(_b) { scene_floats(m.now_s, confirmed) },
    style=scene_style(),
  )

  let entries = @demos.menu_entries()
  let menu_kids : Array[@ui.Html] = []
  for i = 0; i < entries.length(); i = i + 1 {
    let (right_x, y, size) = at_table()[i]
    let on = i == m.menu.sel
    let voice = if on {
      Voice::Loud(m.menu.picks.reinterpret_as_uint())
    } else {
      Voice::Plain
    }
    let strip_kids = [
      @html.div(style=strip_style(on), [
        ransom(entries[i].name, (100 + i).reinterpret_as_uint(), size, voice),
      ]),
    ]
    let item_kids : Array[@ui.Html] = [
      @html.div(style=item_anim_style(i, on), strip_kids),
    ]
    if on {
      item_kids.push(
        @html.div(id="shard" + m.menu.picks.to_string(), style=shard_style(m.menu.picks), ""),
      )
    }
    menu_kids.push(
      @html.div(
        id="m" + i.to_string(),
        style=item_outer_style(right_x, y, on),
        attrs=@html.Attrs::build()
          .on_mouseenter(fn(_d) { emit(Select(i)) })
          .on_mouseup(fn(_d) { @cmd.batch([emit(Select(i)), emit(Confirm)]) }),
        item_kids,
      ),
    )
  }

  let top_kids : Array[@ui.Html] = [
    label_box(790.0, 22.0, -10.0, 300, 0.0, ransom("Don't break", 7U, 30.0, Voice::Plain)),
    label_box(
      1000.0,
      46.0,
      -4.0,
      360,
      6.0,
      @html.div(style=card_style(), [ransom("PROD", 8U, 44.0, Voice::Plain)]),
    ),
  ]
  let cards_kids : Array[@ui.Html] = [
    label_box(950.0, 186.0, -3.0, 420, 6.0, @html.div(style=card_style(font_size=20.0), "Acme Cloud")),
    label_box(
      936.0,
      232.0,
      -5.0,
      470,
      6.0,
      @html.div(style=card_black_style(), [
        ransom("MENU: MAIN", 9U, 36.0, Voice::Plain),
        @html.small(style=card_small_style(), "select a command"),
      ]),
    ),
  ]
  let command_kids : Array[@ui.Html] = [
    label_box(400.0, 520.0, -4.0, 480, 0.0, ransom("COMMAND", 11U, 76.0, Voice::Plain)),
    @html.div(id="hint" + m.menu.sel.to_string(), style=hint_style(m.menu.sel), m.menu.hint()),
    label_box(250.0, 500.0, -6.0, 520, 0.0, ransom("152 builds", 12U, 26.0, Voice::Plain)),
    label_box(150.0, 622.0, -6.0, 560, 0.0, ransom("$86,683 MRR", 13U, 42.0, Voice::Plain)),
  ]

  let closing_html = match m.menu.closing {
    Some(ci) => panel_view(ci, true, m.menu.confirms, m.exit_seq)
    None => @html.nothing
  }
  let open_html = match m.menu.open {
    Some(oi) => panel_view(oi, false, m.menu.confirms, m.exit_seq)
    None => @html.nothing
  }
  let keys_html = @html.div(style=keys_style(), [
    @html.div(
      id="close",
      style=key_style(),
      on_click=emit(Close),
      [@html.div(style=cap_style(), "C"), @html.span("Close")],
    ),
    @html.div(
      id="confirm",
      style=key_style(),
      on_click=emit(Confirm),
      [@html.div(style=cap_style(), "⏎"), @html.span("Confirm")],
    ),
  ])
  let ui_kids : Array[@ui.Html] = [
    @html.div(style=Style::new(), top_kids),
    @html.div(style=Style::new(), cards_kids),
    @html.div(style=menu_box_style(), menu_kids),
    @html.div(style=Style::new(), command_kids),
    closing_html,
    open_html,
    keys_html,
  ]

  @html.body(
    id="root",
    style=body_style(),
    attrs=@html.Attrs::build().tabindex(0),
    [scene_cv, @html.div(style=ui_style(), ui_kids)],
  )
}

///|
fn phantom_app_with(fx : @demos.Fx) -> @ui.App {
  let t0 = @demos.now()
  @ui.elmish(
    model={ menu: @demos.MenuState::new(), now_s: t0, exit_seq: 0 },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit, fx) },
  )
}

///|
fn phantom_app() -> @ui.App {
  phantom_app_with(scene_fx())
}

///|
fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 150, 300, 500, 900])
  let _ = s.hover_at(5.0, 5.0)
  let _ = s.key("Down")
  s.play("01-down", [0, 40, 90, 160, 400])
  let _ = s.key("Return")
  s.play("02-return", [0, 80, 160, 500])
  let _ = s.key("Down")
  s.play("03-down-while-open", [0, 400])
  let _ = s.click("m5")
  s.play("04-click", [0, 500])
  let _ = s.click("close")
  s.play("05-close", [0, 300])
}

///|
fn main {
  @demos.run_app(
    phantom_app(),
    title="BUI · Phantom",
    width=1280,
    height=720,
    theme=demo_theme(),
    story=story,
    frames=fn(dir) {
      let fx = scene_fx()
      @demos.fx_stills(
        dir,
        1280,
        720,
        [("phantom", [4.0, -1.0]), ("phantom-confirm", [4.05, 0.05])],
        fx,
      )
    },
  )
}
