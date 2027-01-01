---
name: bui-kit-ffi
description: >-
  Use bui at the shallow @kit layer or the raw 1:1 @bui C binding layer instead of (or inside) TEA. Use when building retained node trees with Node/Context/Host directly, opening native windows with @kit.Window and run_event_loop, building custom-drawn @kit apps with a single Custom canvas, handling HiDPI logical/physical coordinates, gating redraws and using partial damage with reset_damage/invalidate_rect/draw_clip, registering an external core/async event loop with wake primitives, tearing down and rebuilding a window for tray background mode, painting immediate-mode Raster pixels, handling kit Event values and geometry managers (Pack/Grid/Place), managing C handle ownership and free order (owned vs borrowed, is_owned, .free(), .raw()), registering or releasing C callbacks safely, or calling a specific BUI C function directly through @bui.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.1.0"
---

# Working with `@kit` (shallow layer) and `@bui` (1:1 C layer)

- **`@kit` (`justjavac/bui/kit`)** wraps kit C objects in ergonomic structs (`Node`, `Context`, `Window`, `Raster`, `Canvas`, `CustomClass`, `Effect`, `Motion`, …) with methods (`set_str`, `geom_set_manager`, `.free()`) and decoded `Event` values. `@kit` has no C stubs of its own — it calls `@bui`.
- **`@bui` (`justjavac/bui`)** binds all public BUI C functions (`BUI_kit.h`, `BUI_anim.h`, `GPU_raster.h`, `bui_c_api.h`, `GPU_backend_sink.h`): `BK_node_new` → `@bui.node_new`, `BUI_raster_create` → `@bui.raster_create`. Handle boxes carry an `owned` flag (`is_owned()`).

Prefer `@kit` methods over raw C calls whenever they exist, and use `.raw()` on `@kit` wrappers to reach `@bui` for one unwrapped call. Never declare new `extern "c"` stubs inside `src/kit` (that violates the repository's `@kit` thin-wrapper rule — see `bui-framework`).

- **Pure custom-UI helpers in `@kit` (no node tree needed)**: `HitStack[T]` (immediate-mode hit regions tested in reverse insertion/paint order — push a modal scrim after background rows and before modal buttons to block click-through), `ScrollMetrics` (scroll offset, thumb rect and pointer-to-offset mapping for custom scrollbars), and `ShortcutMap` / `shortcut_normalize` (in-place replaceable shortcut table and combo normalizer, avoiding `ctx.bind`'s append-only and widget-focus limits for app hotkeys). Signatures in `src/kit/pkg.generated.mbti`.
- **Custom render-backend sinks from pure MoonBit (in `@bui`)**: build `@bui.GpuSinkOps::new(...)` (7 optional callbacks; omitted ones become C `NULL` pointers), create an **owned** `GpuSink` with `@bui.gpu_sink_new(ops)`, install/detach via `@bui.gpu_backend_sink_set(Some(sink))` / `@bui.gpu_backend_sink_set(None)` and query via `@bui.gpu_backend_sink_get()`. Never free the custom C struct manually: it and its callback closures stay alive while installed globally or while the owned handle is reachable, and are reclaimed on a later sweep once neither holds (`@bui.gpu_sink_collect()` runs deferred cleanup). See `src/README.mbt.md` and `src/pkg.generated.mbti`.

Required `moon.pkg` imports: `"justjavac/bui/kit" @kit` and `"justjavac/bui" @bui` when dropping down. Executable and test `moon.pkg` also need the `cc-link-flags` block (`bui-app` §2, `python <BUI>/scripts/gen_link_config.py --print-flags`).

Per-item parameters, units, return codes, ownership (`owned` vs `borrowed` vs `None` on NULL) and examples are in the `///` doc comments — query them with `moon ide doc` (e.g. `moon ide doc "Node::geom_set"`, `moon ide doc "node_new"`, `moon ide doc "BK_SHIFT"`) before guessing C signatures.

## 1. Retained node tree + headless render (verified doctest)

This exact snippet runs as a `mbt check` test in `src/kit/README.mbt.md`:

```mbt
fn render_nodes_once() -> Int {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  slider.geom_set_manager(@kit.GeomManager::Pack)
  slider.geom_set("fill", 1.0)
  slider.geom_set("expand", 1.0)
  let button = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let _ = button.set_str("text", "Apply")
  button.geom_set_manager(@kit.GeomManager::Pack)
  let _ = root.add(slider)
  let _ = root.add(button)
  let ctx = @kit.Context::new(root)
  let events : Array[@kit.Event] = []
  ctx.set_host(Some(@kit.Host::new(emit=fn(ev) { events.push(ev) })))
  let raster = @kit.Raster::new(320, 120).unwrap()
  let regions = ctx.render(raster, 320, 120, full=true)
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
  regions
}
```

Workflow for retained trees:

1. Create nodes with `Node::new(NodeKind::...)` (`Frame`, `Button`, `Label`, `Slider`, `Toggle`, `Checkbox`, `Radio`, `Number`, `Text`, `Search`, `Dropdown`, `List`, `Tree`, `Textarea`, `Image`, `Progress`, `Canvas`, `Custom`, or `NodeKind::Raw(name)`). `Node::new` returns `Node?` — handle `None` with `.unwrap()` or `match`.
2. Attach with `parent.add(child)` (returns `Bool` — use `let _ = parent.add(child)`) or `parent.insert(child, index)`.
3. Assign layout managers with `geom_set_manager` and options with `geom_set(key, value)`:
   - `Pack`: `"side"`, `"fill"`, `"expand"`, `"anchor"` and pad keys.
   - `Grid`: `"row"`, `"column"`, `"rowspan"`, `"columnspan"`, `"sticky"`; column/row stretch weights and pixel minimum floors via `frame_grid_weight(frame, column_axis, index, weight, minsize_px)` (`column_axis`: non-zero column / `0` row; `minsize_px` is `Int` pixels, `0` for no floor).
   - `Place`: `"x"`, `"y"`, `"relx"`, `"rely"`, `"width"`, `"height"`.
4. Set properties with `set_str` / `set_num` / `set_color` / `set_strs` and read with `get_str` / `get_num`.
   - Silent programmatic value update: `set_num("value", v)` — whereas `node.set_value(v)` emits `EventKind::Change`. Use `set_num` when syncing model state back into native widgets so you do not create event echo loops.
5. Wrap in `Context::new(root)` and attach `ctx.set_host(Some(@kit.Host::new(emit=..., request=..., schedule=...)))`. Verified `Host::new` signature (`src/kit/pkg.generated.mbti`):
   `Host::new(request? : () -> Unit, set_cursor? : (Cursor) -> Unit, warp? : (Int32, Int32) -> Unit, clipboard_get? : () -> String?, clipboard_set? : (String) -> Unit, schedule? : (Int32, Int32) -> Unit, emit? : (Event) -> Unit) -> Host`.
6. Render with `ctx.render(raster, w, h, full=...)` → returns redrawn region count (`0` means nothing changed; use `full=true` for first frame or explicit full repaint).

## 2. Native window and event loop (`@kit`)

`Window` owns a raster and drives a `Context` with real OS mouse/keyboard events while keeping an already-set `Host` `emit` callback:

```mbt
fn run_kit_window() -> Unit {
  if !@kit.window_supported() {
    return
  }
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let btn = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let _ = btn.set_str("text", "Click me")
  btn.geom_set_manager(@kit.GeomManager::Pack)
  let _ = root.add(btn)
  let ctx = @kit.Context::new(root)
  ctx.set_host(Some(@kit.Host::new(emit=fn(ev) { let _ = ev.kind.to_int() })))
  match @kit.Window::new(ctx, "My @kit window", 640, 480) {
    Some(win) => {
      win.set_callbacks(Some(@kit.WindowCallbacks::new(
        on_close=fn(_w) { true },
        on_frame=fn(_w) { () },
      )))
      win.show()
      @kit.run_event_loop()
      let _ = win.free()
    }
    None => ()
  }
  let _ = ctx.free()
  let _ = root.free()
  @kit.text_sync()
}
```

Verified `Window` and `WindowCallbacks` APIs (`src/kit/window.mbt`):

- `Window::new(ctx, title, w, h) -> Window?`; `win.raster() -> Raster?` is **borrowed** (never call `.free()` expecting it to destroy the window raster).
- Lifecycle: `win.show()`, `win.close()`, `win.is_open()`, `win.free() -> Bool`; `win.set_title`, `win.set_size`, `win.get_size() -> Size`.
- Loops: `@kit.run_event_loop()` (blocks until loop exits) or manual pumping with `@kit.pump() -> Int` and `@kit.quit()`.
- Timers / repaint: `win.timer(ms) -> Int` (timer id for `win.cancel_timer(id)`), `win.request_frame(vsync)`, `win.render_now()`, `win.frames()`.
- `win.set_callbacks(cbs : WindowCallbacks?)` takes an **optional** value — wrap in `Some(...)` when setting callbacks and pass `None` to clear them.
- `WindowCallbacks::new(on_timer? : (Window, Int) -> Unit, on_close? : (Window) -> Bool, on_frame? : (Window) -> Unit, on_focus? : (Window, Bool) -> Unit, hit_test? : (Window, Int, Int) -> WindowArea)`:
  `on_close` returns **`true` to allow closing and `false` to keep the window open** (opposite of a `cancel` boolean).
- Free order: `win.free()` **before** `ctx.free()`, then `root.free()`, and call `@kit.text_sync()` before a short-lived process exits.
- **Never free a window/context/root from inside `on_close`.** A close-to-tray or asynchronous teardown must hide the window, set a pending-detach flag, and let an owner/supervisor loop perform `win.free()` → `ctx.free()` → `root.free()` after the native callback returns. Keep teardown idempotent across normal close, tray exit and smoke-window exit, and rebuild the surface/inputs/theme on restore.
- **Custom external event loops**: call `@kit.external_loop_wake_init()` once before installing the loop, use a stable non-capturing wake callback (`() => @kit.external_loop_wake_signal()`), and register via `@async.set_external_event_loop` synchronously before any `async` suspension. `set_external_event_loop` is a process-wide singleton — never install it in tests or after an unrelated loop is already active. Wait with `@kit.external_loop_wait(ms)` between pumps; on POSIX it only wakes from the explicit signal, so use bounded slices (for example 16 ms) rather than an unbounded wait.
- **Window placement and DPI**: keep app geometry/hit tests in logical pixels, convert pointer/window coordinates once, and fit initial window rectangles inside the monitor work area (not full screen) using physical pixels and the current DPI. `@kit.open_menu` anchors are physical pixels; multiply logical anchors by the UI scale.

## 3. Immediate `Raster` vs retained `Context` rendering

Two distinct rendering paths in BUI:

| Path | API | When to use |
|---|---|---|
| Retained node tree | `Node` tree → `Context` → `ctx.render(raster, ...)` or `Window` | Standard widgets, geometry managers, retained state, hit testing and kit events. |
| Immediate raster painting | `@kit.Raster` methods (`fill_rect`, `round_rect`, `circle`, `line`, `text`, `image`, `draw_widget`) and `@ext.Painter` | Custom drawing inside `CustomClass` draw callbacks or canvas painters, overlays, custom widgets, image composition. |

Verified `Raster` drawing signatures (`src/kit/pkg.generated.mbti` — `@kit.Rgba` channels are **`Double` `0..1`**, unlike `@style.Color` which uses `0..255` integers):

- `r.fill_rect(x, y, w, h, color)` — `fill_rect(Double, Double, Double, Double, Rgba)`
- `r.round_rect(x, y, w, h, radius, color)` — `round_rect(Double, Double, Double, Double, Double, Rgba)` (5 `Double` args then color)
- `r.circle(cx, cy, radius, line_width, color)` — `circle(Double, Double, Double, Double, Rgba)` (`line_width = 0.0` draws a filled circle, matching `@ext.Painter::circle`)
- `r.line(x0, y0, x1, y1, width, color)` — `line(Double, Double, Double, Double, Double, Rgba)` (width then color)
- `r.text(s, x, y, size, color, flags?=0, family?=...)` (`family?` named optional, `size : Double`)

Pixel layout of `raster.pixels()` (`width * height * 4` bytes): BUI raster words are `0x00RRGGBB` by default, or **premultiplied `0xAARRGGBB` after `raster.set_alpha(true)`** (`src/kit/README.mbt.md`). On little-endian x86/x64 that means byte order `B, G, R, 0` (or `B, G, R, A`). Convert explicitly to RGB when encoding PPM/PNG — write a one-pixel red test once if integrating a custom encoder.

## 4. Custom widgets, canvases and `CustomClass`

- `NodeKind::Canvas` node: manipulate the retained display list with `canvas_set_item`, `canvas_put_item`, `canvas_truncate`, `canvas_delete`; construct `CanvasItem` shapes via `CanvasItem::rect`, `round_rect`, `oval`, `line`, `polygon`, `arc`, `text`, `image`, `effect`, `pass`, `shadow`. `@ext.Canvas` wraps this item list (`bui-ext-canvas-shell`).
- `NodeKind::Custom` node: attach `CustomClass::new(event=..., frame=..., draw=..., natural=...).attach(node)` for host-drawn widgets (natural size callback, draw callback receiving a raster surface, event callback). Read `src/kit/custom.mbt` for the exact callback parameter types before constructing a `CustomClass`; keep draw callbacks free of heavy allocations where possible.
- **`CustomClass.draw` must be pure paint**: it is clipped to the damaged region and can run multiple times per render (once per damaged rect, including sibling damage). Never mutate model state or advance animations inside it. For partial redraw, call `node.reset_damage()` in `frame`, then `node.invalidate_rect(rect)` for each changed logical rect (fall back to full-node `invalidate()` for structural/modal/theme/DPI changes), and cull with `raster.draw_clip()` in `draw`. Include antialias/shadow bleed in rectangles — a 1-pixel missing column is a real bug.
- **No-op invalidation**: never call `node.invalidate()` or `custom_request_frame(node, ms)` unconditionally on a keepalive tick. Gate on an explicit dirty flag plus every value `draw` reads (including hover coordinates unless motion is gated to visible sub-zones). Kit damage flags are monotonic until render consumption, so skipping unchanged invalidations does not clear native-input damage.
- **Native text controls inside custom layouts**: `NodeKind::Text` fields are floating native children; hide a field (`set_num("visible", 0.0)`) when it scrolls outside its viewport/modal and re-enable it when visible, otherwise hidden controls can draw over content or steal Tab focus.
- **Keyed offscreen images/caches**: bound every cache and call `@kit.image_forget(key)` on eviction/teardown; clear cache and damage snapshots when DPI scale/theme/font/language changes or when the window is detached for tray mode. Keep one draw path (cached or direct) for both partial and full frames so pixels stay identical.

## 5. Ownership, `.raw()` and C callbacks

- **Owned vs borrowed**:
  - Constructors produce owned handles; `.free()` on `@kit` structs releases the underlying C resource (returns `Bool`), and `@bui` `*_free(h)` releases handles where `h.is_owned()` is true. `@bui` boxes also carry GC finalizers for owned handles as a backstop, but always prefer deterministic explicit `.free()` in teardown order.
  - Handles from `child()`, `parent()`, `win.raster()`, and callback arguments are **borrowed** — `.free()` on them is a safe no-op returning `false`.
  - **Freeing a parent `Node` frees its whole subtree** and invalidates descendant boxes: never use a child handle after freeing its ancestor, and never call `.free()` on borrowed child handles.
- **`.raw()` escape hatch**: `@kit` wrappers expose `.raw()` returning the underlying `@bui` handle (e.g. `node.raw()`, `ctx.raw()`, `win.raw()`). Use it to pass a handle to an `@bui` function not wrapped on `@kit`, then return to `@kit` APIs.
- **Callbacks into MoonBit (`manual_*.mbt` / `@bui`)**: callback registries keep MoonBit closures alive in global tables keyed by tokens. When registering through manual wrappers:
  - Unhook/remove the callback (pass `None` or use the matching `*_forget_*` helper documented in `src/manual_*.mbt`) **before** freeing the C target object.
  - Do not let C invoke a callback after its context/node/window has been freed — cancel timers and unhook hosts during teardown.

Read [references/ownership-and-events.md](references/ownership-and-events.md) for the ownership matrix, teardown sequence, `Event` decoding fields and `@bui` FFI conventions.
Read [references/custom-drawn-apps.md](references/custom-drawn-apps.md) for the full custom-drawn `@kit` app playbook: invalidation stamps, partial damage, bounded caches, external event-loop wake rules, tray background teardown and profiling.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| Use-after-free / crash after removing a child node | Ancestor free removed the subtree. Drop child handles when removing/freeing a parent; never free borrowed children. |
| `.free()` returns `false` and handle stays alive | Handle is **borrowed** (`child()`, `win.raster()`, callback param). Free its owner instead. |
| Slider/checkbox `Change` fires on programmatic updates | Used `node.set_value(v)` (emits `Change`) instead of silent `node.set_num("value", v)`. |
| Close button logic inverted | `on_close` returns `Bool` where `true` = allow close, `false` = keep open. |
| Crash at exit of a headless CLI/script | Background font-index thread still running at exit, or callback outlived its context. Unhook callbacks first and call `@kit.text_sync()` before returning. |
| Wrong colors when filling `Raster` with floats > 1 | `@kit.Rgba` uses `0..1` floats (`0.95`), while `@style.Color` uses `0..255` ints (`242`). Passing `242.0` to `Rgba::rgb` over-saturates to white. |
| `ctx.render` returns 0 and buffer unchanged | `0` means zero damaged regions redrawn — pass `full=true` on first render or explicit refresh, and check that child geometry manager/options were applied. |
| UI appears stale after adding redraw gating | The dirty snapshot omitted a value `draw` reads (commonly hover coordinates, theme, scale or scroll state). Include every paint input; use `ctx.render(..., full=false)` sequences compared byte-for-byte against a `full=true` reference. |
| Partial damage leaves thin missing lines at control/shadow edges | Rectangles excluded antialias/shadow/scrollbar bleed. Inflate/cover render bleed and verify with `BUI_CHECK_DAMAGE=1` plus incremental-vs-full pixel equivalence at 1x and HiDPI. |
| External event loop misses wakes or hangs | Wake callback captured mutable state, `external_loop_wake_init()` was skipped, or POSIX `external_loop_wait` was called without a bounded timeout. Use a non-capturing `() => @kit.external_loop_wake_signal()`, initialize before installing, and bound waits. |
| Crash or corrupted UI when closing to tray | Window/context/root were freed inside the `on_close` callback or caches still held keyed `@kit.image_forget` images. Hide + defer teardown to the supervisor loop, clear caches, and make cleanup idempotent. |
| Window starts off-screen / under the taskbar or menu appears offset at 125% DPI | Initial rect used full screen instead of monitor work area, or `@kit.open_menu` received logical coordinates. Fit in physical work-area pixels with current DPI and scale menu anchors to physical pixels. |
