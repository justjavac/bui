// BUI Timer: Blender's clock suite as a high-level Rabbita TEA application.
// Port of upstream_bui/demos/src/bin/bui_timer.rs.

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: @style.Color::rgb(0x23, 0x23, 0x23),
    surface: @style.Color::rgb(0x30, 0x30, 0x30),
    fg: @style.Color::rgb(0xe6, 0xe6, 0xe6),
    muted: @style.Color::rgb(0x9a, 0x9a, 0x9a),
    border: @style.Color::rgb(0x16, 0x16, 0x16),
    accent: @style.Color::rgb(0x47, 0x72, 0xb3),
    font_size: 13.0,
  }
}

fn bui_timer_app() -> @ui.App {
  apply_theme_accent(DEFAULT_ACCENT)
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

fn main {
  @demos.run_app(
    bui_timer_app(),
    title="BUI Timer",
    width=1280,
    height=800,
    theme=demo_theme(),
    story=story,
  )
}
