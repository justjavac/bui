// BUI Sheet: Blender-style spreadsheet, chart editor and function manual in Rabbita TEA.

fn main {
  @demos.run_app(
    bui_sheet_app(1440.0, 900.0),
    title="BUI Sheet",
    width=1440,
    height=900,
    theme=demo_theme(),
    story=story,
  )
}
