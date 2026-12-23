fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: hex_color("#303030"),
    fg: hex_color("#dcdcdc"),
    font_size: 13.0,
  }
}

fn mail_app() -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

fn main {
  @demos.run_app(
    mail_app(),
    title="BUI Mail",
    width=1440,
    height=860,
    theme=demo_theme(),
    story=story,
  )
}
