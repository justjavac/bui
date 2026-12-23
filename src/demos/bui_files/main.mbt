// BUI Files: Blender-style file browser (port of upstream `bui_files.rs`) as a
// high-level Rabbita TEA app (`Model`/`Msg`/`update`/`view`/`subscriptions`) over
// a deterministic in-memory virtual file system.

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: rgb8(0x303030),
    fg: rgb8(0xe6e6e6),
    font_size: 13.0,
  }
}

fn files_app() -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg, _emit) },
    subscriptions=subscriptions,
  )
}

fn main {
  @demos.run_app(
    files_app(),
    title="BUI Files",
    width=1360,
    height=820,
    theme=demo_theme(),
    story=story,
  )
}
