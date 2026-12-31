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

- **Nodes, geometry and properties**: `Node::new(NodeKind::Button)` (or `NodeKind::Raw(name)`), attach via `parent.add(child)`. Set layout with `geom_set_manager` (`Pack`/`Grid`/`Place`/`None`) and `geom_set`, values via `set_str`/`set_num`/`set_color` (`set_num("value", v)` is silent; `set_value(v)` emits Change).
- **Events and shortcuts**: `ctx.set_host(Some(Host::new(emit=..., request=..., schedule=...)))` delivers `Event` (`ev.kind`, `ev.key()`, `ev.text()`); forward input with `ctx.press`/`motion`/`key`/`wheel` and convert coordinates with `Node::local_to_window`. For app hotkeys prefer `ShortcutMap` + `shortcut_normalize` over `ctx.bind` (`ctx.bind` is append-only, 64 max, and skips widget-focused keys).
- **Geometry helpers**: `Rect`/`RectF` are half-open (`contains`, `intersect`, `union`, `inset`, `center`); `Rgba` has `with_alpha`, `opacity`, `mix` and `to_hex`. Full method signatures live in `pkg.generated.mbti`.
- **Pure custom-UI helpers**: `ScrollMetrics` maps scroll offset ↔ scrollbar thumb geometry without TEA; `HitStack[T]` tests immediate-mode hit regions topmost-last-added first (push a modal scrim after background rows and before modal buttons to block click-through).
- **Rendering**: `ctx.render(raster, w, h, full=...)` returns redrawn region count; `raster.pixels()` is premultiplied `0xAARRGGBB` after `set_alpha(true)`. `Raster` also draws directly; prefer `text_ellipsize`/`text_fit` (which set family+flags so bold applies cleanly) over bare `text` with `flags`. On the GPU, `Raster::polygon` builds a software-antialiased coverage mask for every call; use `Raster::triangle_fan` (batched `BUI_raster_triangles`, no edge AA) for fan-ordered fills such as area charts, and stroke the curve edge with `line` when anti-aliasing is needed.
- **Windows, canvas and custom draw**: `Window::new` (when `window_supported()`) uses `WindowCallbacks` (`on_close` returns `true` to allow close) and `run_event_loop` (or `pump`). Use `NodeKind::Canvas` with `CanvasItem` or attach `CustomClass` to a `Custom` node: `draw` rect and raster are window-space (use `rect.to_local()`), while `CustomEvent.x`/`y` are node-local. Custom canvases can repaint only dirty sub-rectangles: in `frame`, call `node.reset_damage()` to drop kit's automatic full-node damage, then `node.invalidate_rect(rect)` for each changed area; during `draw`, `raster.draw_clip()` returns the active damage clip so widgets/rows outside it can be culled.
- **External `core/async` loop wake/wait (no TEA needed)**: custom `ExternalEventLoop` adapters on `@kit` can use `external_loop_wake_init()` (once before `@async.set_external_event_loop`), `() => external_loop_wake_signal()` as `get_wakeup_callback_for_foreign_thread`, and `external_loop_wait(timeout_ms)` inside `poll` between `@kit.pump()` calls. Returns `0` (wake consumed), `1` (Windows message-queue input), `258` (timeout) or `-1` (wait failure). On Windows the process-wide auto-reset event also wakes on window/message input; on POSIX (macOS/Linux) the wake object is a non-blocking self-pipe that only `external_loop_wake_signal()` ends early, so bound each wait yourself (for example 16 ms slices) to keep input and animations responsive. The wake survives message pumping, avoiding lost-wakeup stalls.

## Ownership

Owned handles are released with `.free()`; handles from `child()`, `parent()`, `win.raster()` and callbacks are borrowed (`free()` is a no-op returning `false`). Freeing `root` frees its whole subtree — free in reverse order (`win`, then `ctx`, then owned rasters, then `root`) and call `text_sync()` before a short-lived headless process exits. Method signatures are listed in `pkg.generated.mbti`.
