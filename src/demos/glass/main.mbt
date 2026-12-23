// Glass UI: a GPU shader paints moving light orbs, and panels over it use
// backdrop-filter blur+saturate glass. Port of upstream demos/src/bin/glass.rs
// to typed `Style` (no CSS strings) + `@ui` + `@demos.Fx`.

using @ui {type Html}
using @style {type Style, type Color, type Edge, type Dim}

///|
#derive(Eq)
priv struct Model {
  brightness : Double
  wifi : Bool
  playing : Bool
}

///|
priv enum Msg {
  Frame
  Brightness(Double)
  Wifi(Bool)
  TogglePlay
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => (m, @cmd.none)
    Brightness(v) =>
      ({ ..m, brightness: v.clamp(min=0.0, max=100.0) }, @cmd.none)
    Wifi(on) => ({ ..m, wifi: on }, @cmd.none)
    TogglePlay => ({ ..m, playing: !m.playing }, @cmd.none)
  }
}

///|
fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) }))
}

// ---- styles (translated from const CSS, 19 rules) --------------------------

///|
fn body_style() -> Style {
  Style::new()
    .width(900.0)
    .height(560.0)
    .relative()
    .margin(Edge::all(0.0))
    .font_size(13.0)
    .color(Color::rgb(255, 255, 255))
}

///|
fn bg_style() -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(900.0).height(560.0)
}

///|
fn glass_style() -> Style {
  Style::new()
    .absolute()
    .radius(22.0)
    .padding(Edge::trbl(18.0, 22.0, 18.0, 22.0))
    .bg(Color::rgba(255, 255, 255, 0.12))
    .border(
      @style.Border::new(1.0, Color::rgba(255, 255, 255, 0.35)).radius(22.0),
    )
    .backdrop_filters([
      @style.Filter::Blur(22.0),
      @style.Filter::Saturate(1.6),
    ])
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=12.0,
        blur=40.0,
        color=Color::rgba(0, 0, 0, 0.35),
      ),
      @style.Shadow::new(
        x=0.0,
        y=1.0,
        blur=0.0,
        color=Color::rgba(255, 255, 255, 0.4),
        inset=true,
      ),
    ])
}

///|
fn h3_style() -> Style {
  Style::new().margin(Edge::trbl(0.0, 0.0, 10.0, 0.0)).font_size(15.0).bold()
}

///|
fn row_style() -> Style {
  Style::new()
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .align(@style.Align::Center)
    .margin(Edge::trbl(6.0, 0.0, 6.0, 0.0))
    .opacity(0.9)
}

///|
fn display_style() -> Style {
  glass_style().left(50.0).top(50.0).width(300.0)
}

///|
fn clock_style() -> Style {
  glass_style()
    .left(560.0)
    .top(70.0)
    .width(270.0)
    .height(190.0)
    .text_align(@style.TextAlign::Center)
}

///|
fn big_style() -> Style {
  Style::new()
    .font_size(56.0)
    .font_weight(300.0)
    .margin(Edge::trbl(16.0, 0.0, 0.0, 0.0))
}

///|
fn music_style() -> Style {
  glass_style().left(140.0).top(300.0).width(360.0)
}

///|
fn dock_style() -> Style {
  glass_style()
    .left(560.0)
    .top(330.0)
    .width(270.0)
    .height(56.0)
    .flex_row()
    .gap(18.0)
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .radius(28.0)
}

///|
fn ico_style() -> Style {
  Style::new()
    .width(34.0)
    .height(34.0)
    .radius(17.0)
    .bg(Color::rgba(255, 255, 255, 0.18))
    .text_align(@style.TextAlign::Center)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .hover(Style::new().bg(Color::rgba(255, 255, 255, 0.38)))
}

///|
fn bar_style() -> Style {
  Style::new()
    .height(6.0)
    .radius(3.0)
    .bg(Color::rgba(255, 255, 255, 0.25))
    .margin(Edge::trbl(10.0, 0.0, 0.0, 0.0))
}

///|
fn bar_fill_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(40.0))
    .height(6.0)
    .radius(3.0)
    .bg(Color::white())
}

///|
fn range_style() -> Style {
  Style::new().width_dim(Dim::pct(100.0)).margin(Edge::all(0.0))
}

///|
fn label_row_style() -> Style {
  Style::new().flex_row().align(@style.Align::Center).gap(6.0).margin(Edge::trbl(6.0, 0.0, 6.0, 0.0)).opacity(0.9)
}

///|
fn small_button_style() -> Style {
  Style::new()
    .margin(Edge::all(0.0))
    .padding(Edge::xy(10.0, 2.0))
    .radius(6.0)
    .bg(Color::rgba(255, 255, 255, 0.2))
    .color(Color::white())
}

///|
fn demo_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: @style.Color::rgb(20, 30, 70), font_size: 13.0 }
}

// ---- view -------------------------------------------------------------------

///|
fn dock_icons() -> Array[Html] {
  let labels = ["Sun", "♫", "✉", "⚙"]
  let out : Array[Html] = []
  for i = 0; i < labels.length(); i = i + 1 {
    out.push(
      @html.div(
        id="ico-" + i.to_string(),
        style=ico_style(),
        labels[i],
      ),
    )
  }
  out
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg], orbs : @demos.Fx) -> Html {
  let bg = orbs.canvas("glass-orbs", fn(_b) { [@demos.now()] }, style=bg_style())
  let play_label = if m.playing {
    "Pause"
  } else {
    "Play"
  }
  @html.body(style=body_style(), [
    bg,
    @html.div(id="display", style=display_style(), [
      @html.h3(style=h3_style(), "Display"),
      @html.div(style=row_style(), [
        @html.span("Brightness"),
        @html.span(@demos.fmt_fixed(m.brightness, 0) + "%"),
      ]),
      @demos.range_input(
        m.brightness,
        0.0,
        100.0,
        1.0,
        fn(v) { emit(Brightness(v)) },
        id="brightness",
        style=range_style(),
      ),
      @html.div(style=label_row_style(), [
        @demos.checkbox_input(
          m.wifi,
          fn(on) { emit(Wifi(on)) },
          id="wifi",
        ),
        @html.span("Wi-Fi"),
      ]),
    ]),
    @html.div(id="clock", style=clock_style(), [
      @html.div(style=big_style(), "12:00"),
      @html.p("backdrop-filter on a live GPU shader"),
    ]),
    @html.div(id="music", style=music_style(), [
      @html.h3(style=h3_style(), "Now playing"),
      @html.div(style=row_style(), [
        @html.span("Orbital Drift"),
        @html.span("2:41 / 4:10"),
      ]),
      @html.div(style=bar_style(), [@html.div(style=bar_fill_style(), [@html.nothing])]),
      @html.div(style=row_style(), [
        @html.button(
          id="play",
          style=small_button_style(),
          on_click=emit(TogglePlay),
          play_label,
        ),
        @html.span("◀◀  ▶▶"),
      ]),
    ]),
    @html.div(id="dock", style=dock_style(), dock_icons()),

  ])
}

///|
fn glass_app() -> @ui.App {
  let orbs = @demos.Fx::new("orbs", ORBS, 1, (20, 30, 70))
  @ui.elmish(
    model={ brightness: 70.0, wifi: true, playing: true },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit, orbs) },
  )
}

///|
fn story(s : @demos.Story) -> Unit {
  let _ = s.shot("00-idle")
  let _ = s.click("play")
  let _ = s.shot("01-paused")
  let (bx, by, bw, _bh) = s.bounds("brightness")
  let _ = s.click_at(bx + bw * 0.2, by + 6.0)
  let _ = s.shot("02-brightness-20")
  let _ = s.click("wifi")
  let _ = s.shot("03-wifi-off")
  let _ = s.hover("ico-1")
  let _ = s.shot("04-dock-hover")
}

///|
fn main {
  @demos.run_app(
    glass_app(),
    title="BUI · glass UI",
    width=900,
    height=560,
    theme=demo_theme(),
    story=story,
  )
}
