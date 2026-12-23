// Folio word processor — Rabbita BUI (TEA) port of upstream bui_writer.rs.

fn writer_app() -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

fn main {
  @demos.run_app(
    writer_app(),
    title="Folio",
    width=1440,
    height=900,
    theme=demo_theme(),
    story=story,
  )
}
