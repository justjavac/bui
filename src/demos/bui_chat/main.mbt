// BUI Chat: Blender UI community chat ported to Rabbita BUI TEA.

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: sc(0x303030),
    fg: sc(0xdcddde),
    font_size: 14.0,
  }
}

fn chat_app() -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=update_tea,
    subscriptions=subscriptions,
  )
}

fn main {
  @demos.run_app(
    chat_app(),
    title="BUI Chat",
    width=1440,
    height=860,
    theme=demo_theme(),
    story=story,
  )
}
