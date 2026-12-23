// Tessera: block notes wiki and task database (port of upstream bui_notes.rs).

fn main {
  @demos.run_app(
    bui_notes_app(),
    title="Tessera",
    width=1440,
    height=900,
    theme=demo_theme(),
    story=story,
  )
}
