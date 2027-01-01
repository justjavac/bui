---
name: bui-ext-canvas-shell
description: >-
  Use bui's @ext native extension package for native widget islands outside TEA, retained display-list Canvas drawing and immediate Painter drawing, shader effects (Fx / ShaderEffect) with deterministic software fallback, offscreen render targets, docking Screen layouts, desktop Shell integration (system tray, notifications, taskbar progress, recent files), minimize-to-tray window background lifecycle, clipboard and native file dialogs. Use when an app needs tray icons, closing to tray while destroying the window, left-click tray restore, native open/save/choose-directory dialogs, custom vector drawing lists, GPU/pixel shaders, multi-pane docking, or a self-drawn surface with real native text inputs.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.1.0"
---

# `@ext` native extensions: widgets, canvas, shaders, docking and shell

`@ext` (`justjavac/bui/ext`, import in `moon.pkg` as `"justjavac/bui/ext" @ext`) sits alongside `@kit` and is re-exported by `@ui` where needed. Full API summary: `docs/ext-reference.md` and `src/ext/README.mbt.md`.

**Decide first whether you actually need `@ext` islands:**

- **Inside an `@ui` TEA app**, just use `@html.input`, `@html.textarea`, `@html.select` and `@html.button` — `@ui` already hosts real kit controls in `@ext.IslandHost` for you, compositing their native pixels inside the element's transform, filter, clip-path, rounded corners and `opacity` (see `docs/ext-reference.md` final note and `rabbita/src/input_island.mbt`). Do **not** try to mount your own `IslandHost` on top of a `@ui` tree to get text boxes.
- Use `@ext.IslandHost` directly for **`@kit`/self-drawn pages outside TEA**, or custom offscreen surfaces where you paint the background yourself and position real native widgets on top.
- Use `@ext` for `Canvas`/`Painter` drawing, `Fx`/`ShaderEffect` shaders, render targets, `Screen` docking, and `Shell` OS integrations from either `@kit` or `@ui` apps.

All `@ext.Rgba` values are **`Double` `0..1` channels** (`Rgba::rgb(r, g, b)` takes floats — `Rgba` is re-exported from `@kit`). Set up native linking via `cc-link-flags` (`bui-app` §2) and call `.free()` on owned `@ext` objects before process exit (plus `@kit.text_sync()`).

## 1. Native widget islands (`NativeControl` + `IslandHost`)

Constructors and signatures verified in `src/ext/widgets.mbt` and `docs/ext-reference.md`:

- `NativeControl` constructors: `input(placeholder?=...)`, `search(placeholder?=...)`, `number(min?=..., max?=...)`, `textarea(placeholder?=...)`, `slider(...)`, `checkbox(text?=...)`, `radio(text?=...)`, `toggle(text?=...)`, `dropdown(items : Array[String], selected? : Int)`, `button(text)`. Also `NativeControl::new(ControlKind)` with `ControlKind::{Text, Search, Number, Textarea, Slider, Checkbox, Radio, Toggle, Dropdown, Button}`.
- Properties/methods: `text()`/`set_text(s)`, `value()`/`set_value(d)`, `set_num(key, v)`/`get_num(key)`, `set_placeholder(s)`, `checked()`/`set_checked(b)`, `items()`/`set_items(xs)`, `selected()`/`set_selected(i)`, `place(x, y, w, h)`, `set_visible(b)`, `set_enabled(b)`, `node()`, `kind()`, `free()`. Textarea editing uses **byte offsets** for `insert_text`/`delete_text` and `caret`/`set_caret`/`selection`/`set_selection` (UTF-8 byte offsets, not character indices).
- `text()`/`set_text(s)` string keys: `"label"` (visible caption) for `Checkbox`/`Radio`/`Toggle` — the same key written by `checkbox(text=...)`/`radio(text=...)`/`toggle(text=...)`; `"text"` for `Button`; `"value"` for `Text`/`Search`/`Textarea` (text content) and `Number`/`Slider`/`Dropdown` (auxiliary `n->text` string buffer). All `set_text` writes are silent `set_str` (no `Change` event, no undo record; `true` on live node, `false` after `free()`). For `Number`/`Slider` values use `value()`/`set_value(d)` (notifying) or `set_num("value", v)` (silent) and `node().get_str("display")` for formatted numeric text (`set_text("99")` does not change `value()`); for `Dropdown` use `items()`/`set_items(xs)` and `selected()`/`set_selected(i)`.
- `IslandHost::new(width?=..., height?=..., draw?=...)` owns a kit `Frame`, a background drawn with `@ext.Painter`, and string-id-keyed controls. `draw` receives a `Painter` for the background.

Verified example (matches `docs/ext-reference.md`):

```mbt
fn render_island_offscreen() -> Bytes? {
  let host = @ext.IslandHost::new(width=200, height=120, draw=fn(p) {
    p.fill_rect(0.0, 0.0, 200.0, 120.0, @ext.Rgba::rgb(0.1, 0.1, 0.15))
  })
  let input = @ext.NativeControl::input()
  let _ = input.set_text("Ada")
  let _ = host.add_control("name", input, 20.0, 40.0, 120.0, 24.0)
  host.set_event_callback(fn(ev) {
    // @kit.Event from native controls; read ev.kind / ev.node / ev.text()
    ignore(ev)
  })
  let px = host.render()
  host.free()
  @kit.text_sync()
  px
}
```

`IslandHost` methods to know (`src/ext/island.mbt`): `add_control(id, ctrl, x, y, w, h)`, `remove_control(id)`, `place(id, x, y, w, h)`, `has_control(id)`, `control_count()`, `text(id) -> String?` / `set_text(id, s) -> Bool`, `value(id) -> Double?` / `set_value(id, d)`, `focus(Some(id)|None)`, `focused()`, `has_popup()`, `popup_rects()`, `hit_kind(x, y)`. Input forwarding for custom hosts: `press`, `release`, `motion`, `key`, `key_release`, `wheel`, `undo()`, `redo()`, `clipboard_get()`/`clipboard_set(text)`. Rendering: `render()` (returns pixel bytes), `render_transparent()`, `pixels()`, `render_to(raster)`. Note `IslandHost` `text(id)` / `value(id)` return `String?`/`Double?` on the host while `NativeControl::text()`/`value()` return non-optional `String`/`Double` (verified in `src/ext/pkg.generated.mbti` and `widgets.mbt`). `IslandHost::text(id)`/`set_text(id, s)` forward to the hosted control's `text`/`set_text`, so hosted checkbox/radio/toggle captions are read/written via their `"label"` key.

Note `host.free()` releases the host's own frame/context; `NativeControl` nodes live inside that host — do not double-manage freed child nodes.

## 2. Display-list `Canvas` vs immediate `Painter`

### `Canvas` — retained display list (`@ext.Canvas`)

Wraps a kit `"canvas"` node. Shape/media calls **upsert by numeric item id** — reusing an id on the next frame updates that item in place instead of stacking duplicates:

`@ext.Canvas` wraps an owned `"canvas"` node (`c.node()`). Once attached to a parent `Node`, freeing the ancestor `root` also frees the canvas node (so call `c.free()` yourself only if it is not attached to a tree you free):

```mbt
fn render_canvas_once() -> Int {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let c = @ext.Canvas::new(width=200.0, height=80.0)
  let bg = @ext.Rgba::rgb(0.12, 0.14, 0.2)
  let fg = @ext.Rgba::rgb(1.0, 1.0, 1.0)
  c.rect(1, 0.0, 0.0, 200.0, 80.0, fill=bg)
  c.text(2, "Hello kit", 12.0, 44.0, size=16.0, color=fg)
  let canvas_node = c.node()
  canvas_node.geom_set_manager(@kit.GeomManager::Pack)
  let _ = root.add(canvas_node)
  let ctx = @kit.Context::new(root)
  let r = @kit.Raster::new(200, 80).unwrap()
  let regions = ctx.render(r, 200, 80, full=true)
  let _ = ctx.free()
  let _ = root.free() // also frees the attached canvas node subtree
  @kit.text_sync()
  regions
}
```

Shape helpers: `rect(id, x, y, w, h, fill?=..., outline?=..., width?=..., radius?=...)`, `text(id, text, x, y, color?=..., size?=...)` (`color` and `size` are named optional — pass them by name), `round_rect`, `oval`, `line`, `polygon`, `arc`, `image_pixels`/`image_buf`/`image_source`, `effect`, `pass`, `shadow` (see `src/ext/canvas.mbt`). List management: `set_item`, `add_item`, `put_item`, `truncate`, `delete`, `raise_item`, `count`. Standalone cleanup (when not freeing via a parent): `let _ = c.free()`.

### `Painter` — immediate-mode drawing on a `@kit.Raster`

Use `Painter` inside `IslandHost` `draw` callbacks, `CustomClass` draw callbacks or any `@kit.Raster` you are painting directly:

- `Painter::new(raster)` wraps a raster (`p.raster()` returns it back).
Verified `Painter` signatures (`src/ext/pkg.generated.mbti`):

- `p.fill_rect(x, y, w, h, color)` and `p.round_rect(x, y, w, h, radius, color)` (`Double` args, `color : @kit.Rgba` last).
- `p.circle(cx, cy, radius, color, line_width?=0.0)` (`line_width` default `0.0` = filled circle — note `color` comes before optional `line_width` on `Painter::circle`).
- `p.line(x0, y0, x1, y1, color, width?=...)` — on **`Painter::line` color comes before `width?`**, the reverse of `@kit.Raster::line(x0, y0, x1, y1, width, color)`.
- `p.polygon(points : Array[(Double, Double)], color)`, `p.gradient(x, y, w, h, c0, c1, c2, c3)` (4 corner colors).
- `p.text(text, x, y, size, color, family?=..., flags?=...) -> Int` — `text` first, then `x, y, size, color`.
- Clipping: `p.clip(x : Int, y : Int, w : Int, h : Int)` and `p.clip_none()` — **always call `clip_none()` after a clipped region** so subsequent drawing is not clipped; `p.clear(x, y, w, h)`.

## 3. Shaders (`Fx` / `ShaderEffect`) and render targets

Shader language is a GLSL-like fragment function `vec4 effect(vec2 p)`. The GPU prelude **already** declares the uniform array `U` (`uniform float U[N];` in GLSL, `float U[N]` inside `cbuffer BuiFx` in HLSL, sized to `max(declared floats, 1)`), `bui_box`, and `#define box_size (bui_box.zw)` — **do not** redeclare `uniform` `U`, `bui_box`, or `box_size` in your shader source (redeclaring `U` collides with the prelude declaration); use them directly (`U[0]`, `box_size.x`, `box_size.y`). Optional input textures are sampled with `input_color(i, texel)` / `input_raw(i, texel)` / `input_load(i, texel)` at **texel** coordinates (up to `inputs` count).

Key APIs (`src/ext/fx.mbt`):

- `ShaderEffect::new(name, source, inputs?=..., floats?=...) -> Result[ShaderEffect, String]` — returns `Err(message)` immediately for invalid arguments (empty source, source over 64 KiB, or `inputs`/`floats` outside `0..8` / `0..256`); GPU GLSL/HLSL compilation is deferred until the first GPU draw, so check `eff.error()` after drawing for compile/link logs. Declared `inputs`/`floats` counts fix the `U` array size and sampler count; draw-time `floats` values fill `U` starting at `U[0]` up to `min(passed_len, n_floats)` entries, and remaining `U` slots up to `n_floats` are zero-filled.
- `effect.draw(raster, x, y, w, h, inputs?=..., floats?=...) -> Bool`: **`true` when drawn on a GPU, `false` on the software raster** (and on failure). Shader output must be premultiplied RGBA (blended source-over with `ONE`/`INV_SRC_ALPHA`); `effect.draw_to(raster, target, ...)` writes shader RGBA verbatim into `target` without blending.
- `Fx::draw_with_fallback(raster, effect, x, y, w, h, fallback?=..., inputs?=..., floats?=...) -> Bool` — calls `effect.draw` (forwarding `inputs`/`floats`) and when it returns `false` paints `fallback` color so you get a deterministic frame everywhere.
- `Fx::render(raster, name, source, x, y, w, h, fallback?=..., inputs?=..., floats?=...) -> Bool` — compiles, draws with fallback and frees the temporary effect in one step. It infers interface counts from the arrays passed to it (`src/ext/fx.mbt`): `n_in = min(inputs.length(), 8)` and `n_fl = min(floats.length(), 256)` (omitted arrays default to `[]`), calls `ShaderEffect::new(name, source, inputs=n_in, floats=n_fl)`, draws via `Fx::draw_with_fallback` with `inputs`/`floats` forwarded, and calls `eff.free()` before returning. Pass `inputs`/`floats` directly to `Fx::render` and keep every `U[i]` / input index `i` inside those arrays (`i < floats.length()` and `i < inputs.length()`); use `ShaderEffect::new` + `Fx::draw_with_fallback` + `eff.free()` for reusable effects drawn repeatedly.
- Source helpers: `Fx::solid_source(r, g, b, a)` and `Fx::gradient_source(r1, g1, b1, r2, g2, b2)` (`Double` `0..1` color floats). `solid_source` returns premultiplied RGBA `vec4(r*a, g*a, b*a, a)` (matching `BUI_raster_effect`'s `ONE`/`INV_SRC_ALPHA` blend; for `a = 1.0` RGB is unchanged — use custom raw-channel shader source for unpremultiplied data textures in `draw_to`). `gradient_source` returns a vertical gradient from color1 at the top (`t` near `0`) to color2 at the bottom (`t` near `1`) normalized by prelude `box_size.y` (`clamp(p.y / box_size.y, 0.0, 1.0)`), with opaque alpha `1.0` and no `U` uniforms or texture inputs required (works with `Fx::render` default `floats` and `Fx::compile` defaults).

Always provide a `fallback` for headless screenshots and tests: CI and software-raster runs do not execute GPU shaders, so an app that relies on shader output alone produces a blank area in screenshots unless a fallback (or CPU preview, like `dev/src/demos/hud/fx_minimap.mbt`) is painted.

`RenderTarget` / `GpuTarget` (`RenderTarget::new(w, h, format?=...)`, `id()`, `as_texture()`, `clear(raster, color)`, `free()`) manage offscreen GPU textures for multi-pass effects (`@kit.Texture` passed via `inputs=`).

## 4. Docking screens (`@ext.Screen`)

`Screen` wraps a kit `"screen"` node for IDE-style docking areas (`Screen::new`, `node()`, `layout()`, `set_layout(...)`, `split(...)`, `free()`). Free functions operate on docked areas by id: `area_split`, `area_join`, `area_dock`, `area_swap`, `area_close`, `new_area_node`, `area_info`, `screen_layout`, `set_screen_layout` (enums `ScreenAxis`, `Dock`, `AreaEvent`, `AreaInfo` re-exported from `@kit`). See `dev/src/examples/kit_screen` and `src/kit/screen.mbt` for layout string formats and area events before writing custom layout strings.

## 5. Desktop `Shell`, clipboard and dialogs

Check feature support **before** calling OS shell features, and offer graceful fallbacks on headless/Linux/software setups:

```mbt
fn notify_safely(title : String, body : String) -> Unit {
  let f = @ext.Shell::features()
  if f.notify() {
    let _ = @ext.Shell::notify(title, body)
  }
}

fn set_taskbar_progress(win : @kit.Window, fraction : Double) -> Unit {
  if @ext.Shell::features().progress() {
    let _ = @ext.Shell::set_progress(win, @kit.ProgressState::Normal, fraction)
  }
}
```

Verified `Shell` APIs (`src/ext/shell.mbt`):

- `Shell::features()` → `ShellFeatures` with methods `tray()`, `notify()`, `progress()`, `recent()` (`Bool`).
- `Shell::notify(title, body, icon?=...) -> Int` (requires `features().notify()` and a display/shell environment).
- `Shell::tray(icon?=..., tooltip?=...) -> @kit.Tray?` — returns an owned tray handle when supported; call `let _ = t.free()` when removing it, and consider `Shell::set_app_id(id)` on Windows so taskbar/tray grouping and notifications show your app identity.
- **Tray menus are native**: set them with `Tray::set_menu(...)` (and handle `ShellEvent`s through `shell_set_callbacks(Some(@kit.ShellCallbacks::new(...)))`). Keep the tray handle alive for the process lifetime; its right-click menu keeps working while the main window is hidden or destroyed. Do not draw a custom popup from a destroyed window canvas.
- **Close-to-tray = defer window destruction**: in `WindowCallbacks.on_close`, never call `win.free()`/`ctx.free()`/`root.free()`. Hide the window, record a pending-detach flag and return the keep-open result; an owner/supervisor loop stops UI timers/rendering, clears text/glyph/icon/shadow caches and `@kit.image_forget`s keyed images, then frees `win` → `ctx` → `root` in order. Keep background tasks (downloads) alive, leave `force_quit` able to override minimize-to-tray, preserve window size, and rebuild surface/host/inputs/theme/window on tray restore. See `bui-kit-ffi/references/custom-drawn-apps.md`.
- `@kit.open_menu(..., at_x?, at_y?)` takes **physical window pixels**. If the app lays out in logical 1x coordinates, multiply the logical anchor by the current UI scale before opening; otherwise menus drift at 125%/150% DPI.
- `Shell::set_progress(win : @kit.Window, state : @kit.ProgressState, fraction : Double) -> Bool` — takes a **non-optional `Window`** and `fraction` `0.0..1.0` (`ProgressState::Normal` etc. from `@kit`). Also available directly as `win.set_progress(state, fraction)` on `@kit.Window` (`win.set_progress` exists in `src/kit/window.mbt`).
- Recent files: `Shell::add_recent(path) -> Bool`; recent searches: `Shell::recent_searches_enable(enabled)`, `recent_searches_clear()`, `recent_searches_load(path)`, `recent_searches_save(path)`.
- Clipboard: `@ext.clipboard_get(ctx : @kit.Context) -> String?` and `@ext.clipboard_set(ctx, text)` — both take a `@kit.Context`. In a `@ui` app you can reach clipboard through kit context or input-island focus; direct `clipboard_*` functions need a live `@kit.Context`.
- **Blocking native dialogs** (require a display environment — never call in headless tests/CI):
  - `@ext.open_file(title?=..., dir?=..., filters?=..., multiple?=...) -> Array[String]` (returns empty array on cancel; `filters` are filter strings such as `"Text (*.txt)|*.txt|All (*)|*"` — check platform filter format in `src/kit` file browser/dialog docs).
  - `@ext.save_file(title?=..., dir?=..., file?=..., filters?=...) -> String?` (`None` on cancel).
  - `@ext.choose_directory(title?=..., dir?=...) -> String?` (`None` on cancel).
  - `@ext.file_dialog(title, mode, dir?=..., file?=..., filters?=..., multiple?=...) -> Array[String]` with `@kit.FileDialogMode::{Open, Save, ...}`.
  - Run these on user action from `update` via a command/handler (not inside pure `view`), and keep paths as `String`s.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| Double native inputs overlapping TEA view | Manually mounted an `IslandHost` for fields that `@ui` already turns into islands via `@html.input`/`textarea`/`select`. Use `@html` form tags in TEA; reserve manual `IslandHost` for non-TEA custom hosts. |
| Shader draws nothing in CI screenshots / software raster | GPU `effect.draw` returns `false` on software raster. Use `Fx::draw_with_fallback` / `Fx::render` with a deterministic `fallback` color (or a CPU preview). |
| Shader with `inputs`/`floats` compiles but ignores uniforms/textures | Uniform/texture values were not passed to `draw`/`draw_with_fallback`/`Fx::render`, or `U[i]` / `input_color(i, ...)` indices exceed the declared counts (`Fx::render` infers `min(floats.length(), 256)` / `min(inputs.length(), 8)` from the arrays you pass to it). Pass `inputs=`/`floats=` arrays covering every index used, or set matching `inputs`/`floats` counts on `ShaderEffect::new`. |
| Shader fails to compile or `U` uniform is all zeros | Source redeclared `uniform float U[N];` or `box_size` (collides with the prelude — remove those declarations and use `U[i]` / `box_size` directly), or `floats=` was omitted at draw time (`Fx::render` with empty `floats` sets `n_fl = 0`, and draw-time `floats` shorter than `n_floats` zero-fills the remaining `U` slots). Pass `floats` elements for every `U[i]` you read. |
| Textarea `set_caret` lands mid-character | Caret/selection positions are **UTF-8 byte offsets**, not MoonBit character indices. |
| `Painter` draws outside intended box on following items | Called `p.clip(...)` and forgot `p.clip_none()` afterwards. |
| Canvas drawing stacks duplicates every frame | `Canvas` items upsert by id — reusing distinct ids or `add_item` accumulates items. Reuse stable ids per logical shape or `truncate`/`delete` stale ids. |
| Crash calling `Shell::notify` / dialogs in headless CI | No desktop shell/display present. Gate with `Shell::features()` for tray/notify/progress and never call blocking dialogs in headless tests. |
| Tray right-click menu blank after minimizing to tray | Tried to show a custom window-canvas menu while the window was hidden/freed. Configure the native menu on `@kit.Tray::set_menu` and keep the tray handle alive. |
| Crash or corrupted state on close-to-tray / tray restore | Freed window/context/root inside `on_close` or left stale keyed images/caches alive. Hide + defer teardown to a supervisor, clear caches with `image_forget`, then rebuild window/inputs/theme on restore. |
| Context menu opens offset at 125%/150% DPI | `@kit.open_menu` coordinates are physical pixels but logical layout coordinates were passed. Multiply logical x/y by UI scale. |
| Hidden native text field draws over next modal or captures Tab | Native `NodeKind::Text` controls are floating child widgets. Hide fields scrolled outside their viewport (`set_num("visible", 0.0)`) and re-enable when visible; cover with Tab-order tests. |
| Colors look wrong (too bright/washed out) | Passed `0..255` values to `Rgba::rgb` (`Double` `0..1`) — divide by `255.0` (or write `0.5` instead of `128.0`). |
