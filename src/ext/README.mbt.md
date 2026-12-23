# `@ext` — native extensions (`justjavac/bui/ext`)

`@ext` adds native widget islands, display-list canvases, immediate painting, shaders, docking screens and desktop shell features over `@kit`. Common `@kit` types (`Rgba`, `Node`, `Context`, `Raster`) are re-exported; `Rgba` channels are `Double` `0..1`.

Import `justjavac/bui/ext` (`@ext`) and `justjavac/bui/kit` (`@kit`) in `moon.pkg`.

## Groups

- **Native widget islands**: `NativeControl` wraps a kit widget (`input`, `textarea`, `slider`, `checkbox`, `dropdown`, `button`, …); `IslandHost` hosts controls by string id over a custom-painted background and handles input, focus and offscreen rendering. In `@ui` apps prefer `@html.input`/`textarea`/`select`, which already mount native islands automatically. Textarea caret/selection positions are UTF-8 byte offsets.
- **Drawing**: `Canvas` manages a retained display list on a kit `"canvas"` node (shape helpers `rect`, `text`, `oval`, … upsert by numeric item id; attach `c.node()` to a tree). `Painter` draws immediately onto a `@kit.Raster` (pair `p.clip(...)` with `p.clip_none()`).
- **Shaders and targets**: `ShaderEffect` compiles a `vec4 effect(vec2 p)` shader; `Fx` provides source helpers and draws with software fallback (`Fx::render(..., fallback=bg)` paints `fallback` on software raster so screenshots stay deterministic). `RenderTarget` / `GpuTarget` manage offscreen GPU textures — call `.free()` when done.
- **Docking**: `Screen` wraps a docking `"screen"` node with `area_split`, `area_dock`, `area_close` and related helpers.
- **Shell, clipboard, dialogs**: `Shell` covers `features()`, `notify`, `tray` and `set_progress` — check `Shell::features()` first. `clipboard_get`/`clipboard_set` take a `@kit.Context`. `open_file`, `save_file`, `choose_directory` are blocking native dialogs and need a display environment.

## Canvas and shader example

```mbt nocheck
fn draw_canvas_once() -> Int {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let c = @ext.Canvas::new(width=200.0, height=80.0)
  let bg = @ext.Rgba::rgb(0.12, 0.14, 0.2)
  c.rect(1, 0.0, 0.0, 200.0, 80.0, fill=bg)
  c.text(2, "Hello kit", 12.0, 44.0, size=16.0, color=@ext.Rgba::rgb(1.0, 1.0, 1.0))
  let _ = root.add(c.node())
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(200, 80).unwrap()
  let _ = @ext.Fx::render(
    raster, "sky", @ext.Fx::gradient_source(0.3, 0.5, 1.0, 0.1, 0.15, 0.3),
    0.0, 0.0, 200.0, 80.0, fallback=bg,
  )
  let regions = ctx.render(raster, 200, 80, full=true)
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
  regions
}
```

Full API notes: [docs/ext-reference.md](../../docs/ext-reference.md).
