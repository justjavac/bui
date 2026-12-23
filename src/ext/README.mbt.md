# The `@ext` package

`justjavac/bui/ext` (imported as `@ext`) adds native widget islands, retained display-list drawing (`Canvas`) and immediate raster painting (`Painter`), shader effects and render targets, docking screens and desktop shell integration over `@kit`. It re-exports common `@kit` types (`Rgba`, `Rect`, `Node`, `Context`, `Raster`, ...) and the kit screen/shell types.

## Native widget islands: `IslandHost` and `NativeControl`

- `NativeControl` wraps a kit widget node (`ControlKind`) with constructors `input`, `search`, `number`, `textarea`, `slider`, `checkbox`, `radio`, `toggle`, `dropdown` and `button`. It offers `text`/`set_text`, `value`/`set_value`, `checked`/`set_checked`, dropdown `items`/`set_items`/`selected`/`set_selected`, `place`, `set_visible`, `set_enabled` and byte-offset textarea editing (`insert_text`, `delete_text`, `caret`/`set_caret`, `selection`/`set_selection`, `set_spans`, `see`).
- `IslandHost` owns a kit `Frame`, a custom-painted background (drawn via `@ext.Painter` in the `draw` callback) and controls keyed by string id: `add_control`, `remove_control`, `place`, `has_control`, `control_count`, `text`/`set_text`, `value`/`set_value`, `focus`/`focused`. It forwards input (`press`, `release`, `motion`, `key`, `key_release`, `wheel`, `undo`/`redo`), exposes `has_popup`/`popup_rects`/`hit_kind` and clipboard, renders offscreen (`render`, `render_transparent`, `pixels`) or to a caller raster (`render_to`), and is released with `free()`.

## Drawing: `Canvas` and `Painter`

- `Canvas` wraps a kit `"canvas"` node (`node()` to attach to a tree). Shape and media helpers (`rect`, `round_rect`, `oval`, `line`, `polygon`, `arc`, `text`, `image_pixels`/`image_buf`/`image_source`, `effect`, `pass`, `shadow`) upsert `@kit.CanvasItem`s by id; `set_item`, `add_item`, `put_item`, `truncate`, `delete`, `raise_item` and `count` manage the list.
- `@ext.Painter` draws immediately on a `@kit.Raster` (custom draw callbacks and island backgrounds): `fill_rect`, `round_rect`, `frame_rect`, `circle`, `line`, `polygon`, `gradient`, `text`, `image`, `clip`/`clip_none` and `clear`.

## Shaders, render targets, docking and shell

- `ShaderEffect` wraps a `vec4 effect(vec2 p)` shader (`inputs` textures, `floats` `U` uniforms; `id`, `error`, `draw`, `draw_to`, `free`). `Fx` builds sources (`solid_source`, `gradient_source`) and draws with software fallback (`compile`, `draw_with_fallback`, `render`). `RenderTarget` and `GpuTarget` manage offscreen GPU textures (`new`, `id`, `as_texture`, `clear`, `free`) for multi-pass effects.
- `Screen` wraps a `"screen"` node (`new`, `node`, `layout`, `set_layout`, `split`, `free`); `area_split`, `area_join`, `area_dock`, `area_swap`, `area_close`, `new_area_node`, `area_info`, `screen_layout` and `set_screen_layout` operate on docked areas (`ScreenAxis`, `Dock`, `AreaEvent`, `AreaInfo`).
- `Shell` and package functions cover `features`/`set_callbacks`, notifications (`Shell::notify`), app id (`Shell::set_app_id`), recent files (`Shell::add_recent`) and recent searches, taskbar progress (`Shell::set_progress`), tray icons (`Shell::tray`), clipboard (`clipboard_get`/`clipboard_set`) and blocking native dialogs (`open_file`, `save_file`, `choose_directory`, `file_dialog`).

```mbt nocheck
let c = Canvas::new(width=200.0, height=80.0)
let bg = Rgba::rgb(0.12, 0.14, 0.2)
c.rect(1, 0.0, 0.0, 200.0, 80.0, fill=bg)
c.text(2, "Hello kit", 12.0, 44.0, size=16.0, color=Rgba::rgb(1.0, 1.0, 1.0))

let raster = @kit.Raster::new(200, 80).unwrap()
let _ = Fx::render(
  raster, "sky", Fx::gradient_source(0.3, 0.5, 1.0, 0.1, 0.15, 0.3),
  0.0, 0.0, 200.0, 80.0, fallback=bg,
)
```
