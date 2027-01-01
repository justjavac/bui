# Custom-drawn `@kit` app patterns

Practical lessons from building a dense, non-TEA desktop app (single `Custom` canvas, native text inputs, tray background mode) on `@kit`. Use these patterns when the built-in widgets are not enough but the app should stay entirely on the native `@kit`/`@bui` layers.

## 1. Architecture

- Keep **one custom-painted canvas** for the main scene unless profiling proves a real win from splitting it. `CustomClass.draw` receives a raster clipped to the damaged region and may be called **multiple times per render** (once per damaged rectangle), including for regions damaged by overlapping siblings. The draw callback must be a pure function of current state plus the supplied rectangle and clip; never mutate model state, advance animations, or allocate persistent resources inside paint.
- Keep layout/hit-test coordinates in **logical (1x) pixels** and wrap every draw in a scale-aware helper that multiplies geometry and font sizes by the current DPI scale. Convert physical pointer/window positions to logical coordinates once at the input boundary. Native menu anchors (`@kit.open_menu` `at_x`/`at_y`) are **physical** pixels — multiply logical coordinates by the UI scale before opening a menu.
- Native text inputs (`NodeKind::Text`) are real child controls floating above the canvas. When a field scrolls outside its viewport/modal clip, hide its node (`node.set_num("visible", 0.0)`) and re-enable it (`1.0`) when visible again; otherwise hidden fields can overlay other UI or steal Tab focus. Update Tab-order tests when adding fields.
- Fit initial window rectangles against the **monitor work area** (excluding taskbar), not the full screen, using the current DPI and physical pixels. On multi-monitor or small screens a title bar can otherwise land off-screen.

## 2. Invalidation and partial damage

Start with node-level invalidation, then move to rectangles only after profiling and correctness tests are in place.

### Gate no-op invalidations

- A periodic keepalive timer (`custom_request_frame(node, ms)`) must not call `node.invalidate()`, and must not request another frame, unless visible state actually changed. A paused modal or unchanged clock tick should settle to **zero renders**.
- Track an explicit `dirty` flag for user actions plus a snapshot of every value the draw function reads: visible rows/progress/speed/status, selection, hover coordinates or hover hit/sub-zone, scroll offset, modal, filter/search, theme, language, active flags, size and DPI scale.
- Do not omit a field just because its name looks cosmetic: if `draw` reads raw `hover_x`/`hover_y`, skipping invalidation when only those changed leaves stale hover paint. Either include them in the snapshot or gate pointer motion by hit target/sub-zone and only mark dirty when the visible target changes; verify both cases with pixel-equivalence tests.
- Kit damage flags are monotonic (accumulated until the next render consumes them), so skipping an unnecessary invalidation does not erase damage from native widgets or input. Confirm this with the incremental-vs-full pixel test below.
- Keep data rebuild separate from clock ticks: a relative-time refresh should not refilter, resort or reallocate the whole list just to bump a timestamp, and should emit zero damage when nothing visible changed.

### Tight rectangles on a `Custom` node

- In the node's `frame` callback, clear the automatic full-node damage with `node.reset_damage()`, then queue only changed logical rectangles with `node.invalidate_rect(rect)`. On structural changes (row insert/remove, modal open/close, theme/language/DPI/size change, filter/search change, or any unhandled stamp difference) fall back to a full-node invalidation.
- Opening or closing a `@kit.open_menu` popup invalidates both the popup and its owner node, which kit merges into one full-node dirty rectangle. `reset_damage` drops that rectangle but re-queues open and just-closed popup/tooltip/sibling-overlay bounds; include an open-menu step in the incremental-vs-full pixel test (and a close step to verify old menu pixels are erased), because losing the merged popup damage leaves the panel underneath visible in place of the menu.
- Persist a snapshot of the last planned view; if the stamp is unchanged, do not re-run `reset_damage()` and erase rectangles already queued for the current frame. Empty rectangle lists must mean "no pixel damage", not "fall back to full repaint" unless a non-visual stamp field genuinely changed.
- `draw` can cull work outside the active clip with `raster.draw_clip()`. Account for **antialiasing, shadow and scrollbar bleed** outside the obvious row box: a first draft that damaged only the list area missed a 1-pixel scrollbar antialias column. Prefer slightly generous edges or explicit bleed extents over exact glyph bounds.
- Never call internal/unexported C symbols for rectangle invalidation; use the public `@kit` methods only.

### Prove incremental rendering is exact

1. Capture a reference frame from state S with `ctx.render(raster, w, h, full=true)`.
2. On a fresh raster, replay the same state transitions through `ctx.render(..., full=false)`.
3. Compare pixel bytes: they must be **byte-identical** at 1x and at a HiDPI scale (for example 1.25x). Any mismatch is a stale/missing-damage bug; do not widen tolerance.
4. Assert that an unchanged keepalive tick produces **0 damaged regions** from `ctx.render(..., full=false)`.
5. Stress the real window with `BUI_CHECK_DAMAGE=1`: hover, scroll, open/close modals, resize, click through controls. A clean run prints zero `bui: damage missed` lines and exits cleanly so stats flush.

## 3. Bounded caches for custom paint

Cache only after the draw path is correct, and make caching deterministic between partial and full frames:

- Cache rasterized text/icons/shadows into transparent offscreen `@kit.Raster`s only when they are drawn through the same cache on **both** partial and full frames; mixing direct and cached draws can make frames differ by antialias rounding.
- Key by every paint input that changes pixels: string, physical font size (including fractional precision), weight/bold, color/alpha, theme, DPI scale, subpixel phase and size. Round/quantize deliberately and test at 1x and fractional HiDPI scales.
- Bound every cache by entry count and pixel bytes; use least-recently-used eviction and call `@kit.image_forget(key)` for retired keyed images. Use monotonic keys so a retired key is never reused for different pixels. Fall back to the direct draw path on allocation/blit failure.
- Transient text that changes every tick (speeds, ETAs, progress) should not allocate a one-use full-string raster every frame. Either draw directly or use a small bounded **glyph-run** cache keyed by glyph/font/color; accept and measure the documented antialias phase difference, and keep layout bounds stable.
- Clear text/glyph/icon/shadow caches and reset damage snapshots when DPI scale, theme, font or language changes, and when the window/UI is torn down for tray background mode. On GPU rasters, keep the native shadow shader path instead of substituting a software bitmap cache (`raster.is_gpu()`).

## 4. External event loop and tray background lifecycle

### Event loop setup

- Register the external event loop **synchronously after pure argument parsing and before any `async` suspension**; pure headless/CLI branches return without installing it. `set_external_event_loop` is a process-wide singleton — never call it in tests or twice.
- Call `@kit.external_loop_wake_init()` once before installing the loop, and pass a **non-capturing/stable** wake callback (`() => @kit.external_loop_wake_signal()`). Do not build a custom OS event for the foreign wake path; the kit event survives message pumping and coalesces duplicate wakes.
- Wait with `@kit.external_loop_wait(timeout_ms)` between pumps. On Windows it also wakes on window/message input; on POSIX it is a self-pipe that only the explicit wake signal ends, so bound each wait (for example 16 ms slices) to keep input and animations responsive. A zero timeout must never block.
- Keep background work (downloads, timers) on the main coroutine/event loop; lower polling cadences when the UI is detached and no work is active, but do not stop user-visible background tasks such as downloads.

### Destroying and rebuilding the window (minimize to tray)

- **Never free the window, context or root inside the `on_close` callback.** Set a pending-detach flag and hide/return `false` (or the appropriate keep-open result); let an owner/supervisor coroutine perform teardown after the native callback returns.
- Teardown order: stop the UI watch/update loop, clear UI caches and call `@kit.image_forget` for keyed GPU images, then `win.free()` → `ctx.free()` → `root.free()`, and drop transient hover/drag/focus/damage state. Make cleanup idempotent across normal close, tray exit and smoke-window exit.
- Keep the tray object alive for the process lifetime; its native popup menu is owned by `@kit.Tray` and still works while the window is hidden. Do not try to draw a custom menu from a destroyed window canvas.
- While detached, background callbacks must not touch freed UI nodes: `request_redraw` only records a pending flag, toasts/notifications use native shell APIs, and business state stays intact. Preserve window size.
- On tray activation, rebuild the surface/host/custom class/native inputs, reapply theme/font/DPI, recreate the window with the saved logical client size, and restart the UI loop. Verify that force-quit still overrides minimize-to-tray and that a normal close with tray disabled exits the process.

## 5. Profiling a custom-drawn app

`BUI_PROFILE=1` gives kit-level `kit ms: raster/present` and `kit stats` lines, but `raster` includes per-render window-loop work (IME/accessibility sync) in addition to your draw callback. Add a tiny env-gated app stage profiler around update and draw callbacks to see whether the bottleneck is app logic or kit overhead before optimizing paint code.

Measure these states separately: empty idle (expect zero steady renders), active/live work (expected periodic renders), hover/scroll interaction, modal open/close, resize, and cold startup. Do not run an external pixel sampler during primary timing runs: screen capture through `BitBlt`/window DC contends with presentation and can more than double measured `present` time. Use non-sampler runs for timings and pair interleaved old/new binaries in the same session; host load and first-frame glyph/GPU warm-up make single absolute samples unreliable.
