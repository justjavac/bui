# `@kit` Usage

`@kit` (`justjavac/bui/kit`) is the shallow wrapper over the BUI C kit (`Node`, `Context`, `Window`, `Raster`, `Canvas`, `CustomClass`, `Effect`, `Motion`) for apps that want node trees and windows without TEA. It has no C stubs of its own; call `.raw()` on a wrapper to drop down to its `@bui` handle.

## Headless rendering (`Node`, `Context`, `Raster`)

```mbt check
///|
test "readme hello" {
  let root = Node::new(NodeKind::Frame).unwrap()
  let slider = Node::new(NodeKind::Slider).unwrap()
  slider.geom_set_manager(GeomManager::Pack)
  slider.geom_set("fill", 1.0)
  slider.geom_set("expand", 1.0)
  let button = Node::new(NodeKind::Button).unwrap()
  let _ = button.set_str("text", "Apply")
  button.geom_set_manager(GeomManager::Pack)
  let _ = root.add(slider)
  let _ = root.add(button)
  let ctx = Context::new(root)
  let events : Array[Event] = []
  ctx.set_host(Some(Host::new(emit=fn(ev) { events.push(ev) })))
  let raster = Raster::new(320, 120).unwrap()
  let regions = ctx.render(raster, 320, 120, full=true)
  assert_true(regions > 0)
  assert_true(raster.pixels().unwrap().length() == 320 * 120 * 4)
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  text_sync()
}
```

## Core concepts

- **Nodes and geometry**: `Node::new(NodeKind::Button)` (or `NodeKind::Raw(name)`), attach with `parent.add(child)`. Choose layout with `geom_set_manager` (`Pack`, `Grid`, `Place`, `None`) and set options with `geom_set(key, value)` (e.g. `"fill"`, `"row"`, `"x"`).
- **Widget properties**: `set_str` / `set_num` / `set_color` / `set_strs` and `get_str` / `get_num`. `set_num("value", v)` is silent; `set_value(v)` emits `EventKind::Change`.
- **Events and timers**: `ctx.set_host(Some(Host::new(emit=..., request=..., schedule=...)))`. `emit` gets `Event` (`ev.kind`, `ev.a`/`ev.b`, `ev.key()`, `ev.text()`). Forward custom input with `ctx.press`, `ctx.motion`, `ctx.key`, `ctx.wheel`.
- **Rendering**: `ctx.render(raster, w, h, full=...)` returns redrawn region count (`0` = unchanged). `raster.pixels()` has `w * h * 4` bytes (`0x00RRGGBB`, premultiplied `0xAARRGGBB` after `set_alpha(true)`). `Raster` also draws immediately (`fill_rect`, `circle`, `line`, `text`).
- **Windows**: when `window_supported()` is `true`, `Window::new(ctx, title, w, h)` creates a window (`win.raster()` is borrowed). Set hooks via `win.set_callbacks(Some(WindowCallbacks::new(...)))` (`on_close` returns `true` to allow close). Call `win.show()` then `run_event_loop()` (or `pump()` / `quit()`).
- **Canvas and custom draw**: on `NodeKind::Canvas` nodes use `canvas_set_item` / `canvas_delete` with `CanvasItem` shapes; for host-drawn widgets attach `CustomClass::new(...)` to a `NodeKind::Custom` node.

## Ownership

Owned handles are released with `.free()`; handles from `child()`, `parent()`, `win.raster()` and callbacks are borrowed (`free()` is a no-op returning `false`). Freeing `root` frees its whole subtree — free in reverse order (`win`, then `ctx`, then owned rasters, then `root`) and call `text_sync()` before a short-lived headless process exits. Method signatures are listed in `pkg.generated.mbti`.
