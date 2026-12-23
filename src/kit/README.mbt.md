# `@kit` Usage

`@kit` (`justjavac/bui/kit`) is the shallow, ready-to-use MoonBit wrapper over the BUI C kit (`BUI_kit.h`, `BUI_anim.h`, `GPU_raster.h`). Layering: `@bui` is the 1:1 raw C binding layer, `@kit` is the ready-to-use wrapper layer, and `@ui` (`justjavac/bui/ui`) is the high-level Rabbita-style TEA framework.
`@kit` itself has no `native-stub` and no direct `extern "c"`: it is thin wrappers over `@bui`. When you need C-level access, call `.raw()` on a wrapper handle (`Node`, `Context`, `Window`, `Raster`, `ImBuf`, ...) to get its `@bui` handle, or use `@bui` directly.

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

- **`Node` and geometry**: create nodes with `Node::new(NodeKind::Button)` (any `NodeKind` variant, or `NodeKind::Raw(name)`) and attach with `parent.add(child)` or `parent.insert(child, index)`. Each child picks a manager with `child.geom_set_manager(GeomManager::Pack)` (`Grid`, `Place`, or `None`) and sets options with `child.geom_set(key, value)`: pack `"side"`, `"fill"`, `"expand"`, `"anchor"`, pads; grid `"row"`, `"column"`, `"rowspan"`, `"columnspan"`, `"sticky"`; place `"x"`, `"y"`, `"relx"`, `"rely"`, `"width"`, `"height"`. Frame grid weights use `frame_grid_weight`.
- **Common widgets and properties**: `Button`, `Toggle`, `Checkbox`, `Radio`, `Slider`, `Number`, `Text`, `Search`, `Dropdown`, `List`, `Tree`, `Textarea`, `Image`, `Progress` and other `NodeKind` variants are configured with `set_str`, `set_num`, `set_color`, `set_strs` and read with `get_str`/`get_num`. `node.set_value(v)` sets a control value and emits `EventKind::Change`. Menus use `MenuItem::new` with `open_menu`, `open_pie` or `menubutton_set_items`.
- **`Context` and `Host` events**: `ctx.set_host(Some(Host::new(...)))` connects a tree to its host. `emit` delivers decoded `Event` values (`ev.kind`, `ev.node`, `ev.a`/`ev.b`, plus `ev.key()`, `ev.token()`, `ev.scroll()`, `ev.gesture()`); `request` schedules a redraw; `schedule(ms, timer)` calls `ctx.timer(timer)` after `ms` milliseconds. A custom host forwards input via `ctx.press`, `ctx.release`, `ctx.motion`, `ctx.wheel`, `ctx.key`, `ctx.key_release` and `ctx.touch`.
- **Rendering into `Raster`**: `ctx.render(raster, w, h, full=false)` renders damaged regions into `raster` and returns the redrawn region count (`0` means nothing changed). `raster.pixels()` returns `width * height * 4` bytes (`0x00RRGGBB`, or premultiplied `0xAARRGGBB` after `raster.set_alpha(true)`). `Raster` also supports immediate drawing (`fill_rect`, `round_rect`, `circle`, `line`, `text`, `image`, and `draw_widget` with `WidgetDraw`).
- **Windows and message loop**: when `window_supported()` is `true`, `Window::new(ctx, title, w, h)` opens a native window that owns a raster (`win.raster()` is borrowed), drives `ctx` input and rendering, and keeps an already-set `Host` `emit` callback. Use `win.set_callbacks(WindowCallbacks::new(...))` for timers, close, frame and focus hooks; call `win.show()` then `run_event_loop()` (or pump manually with `pump()` and stop with `quit()`). Free `win` before `ctx`.
- **Canvas and custom nodes**: on a `NodeKind::Canvas` node, use `canvas_set_item(canvas, item)` with `CanvasItem::rect`, `round_rect`, `oval`, `line`, `polygon`, `arc`, `text`, `image`, `effect`, `pass` or `shadow` (rebuild in place with `canvas_put_item` + `canvas_truncate`; remove with `canvas_delete`). For a host-drawn widget use `NodeKind::Custom` and `CustomClass::new(event=..., frame=..., draw=..., natural=...).attach(node)`.
- **Ownership and lifecycle**: handles from `child()`, `parent()`, `Window::raster()` and callback arguments are borrowed, so `free()` on them is a no-op returning `false`. Owned handles release their C resource (`Node::free` frees the subtree); free in reverse order (`ctx.free()` before `root.free()`, and `raster.free()` for owned rasters). Call `text_sync()` before a short-lived headless process exits.
