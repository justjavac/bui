// BUI Calendar: Blender UI scheduling app ported to high-level Rabbita BUI
// (@ui.elmish + typed Style + native input islands + kit WidgetDraw).

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: sc(0x161616),
    fg: sc(0xececec),
    font_size: 12.0,
  }
}

fn calendar_app() -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

fn main {
  @demos.run_app(
    calendar_app(),
    title="BUI Calendar",
    width=1500,
    height=920,
    theme=demo_theme(),
    story=story,
  )
}
