// Dayline task planner (port of upstream_bui/demos/src/bin/tasks.rs).

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: @style.Color::rgb(12, 12, 13),
    fg: @style.Color::rgb(233, 233, 235),
    font_size: 14.0,
  }
}

fn tasks_app() -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

fn main {
  @demos.run_app(
    tasks_app(),
    title="BUI · Dayline",
    width=1120,
    height=680,
    theme=demo_theme(),
    story=story,
  )
}
