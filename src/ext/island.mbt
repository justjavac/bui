// Native control islands: a custom-painted background node with real kit
// widget nodes placed at absolute layout rectangles on top of it, in one kit
// `Context` (headless raster or a window's context).

///|
/// A host that owns a kit `Frame` root, a full-size custom-painted background node, and a set of `NativeControl` widgets placed at absolute rectangles, all sharing one kit `Context`.
///
/// `IslandHost` is a **native widget island**: real kit controls (text inputs, buttons, sliders, dropdowns, textareas, ...) overlaid on a self-painted
/// background, with kit handling layout (`Place` geometry), painting, hit-testing, focus, keyboard/wheel input, text editing, selection, IME, undo/redo
/// and clipboard inside one shared `@kit.Context`. Use it directly for custom native-control surfaces or headless control rendering; inside `@ui` apps,
/// HTML form elements (`<input>`, `<textarea>`, `<select>`) already mount and composite an `IslandHost` automatically for you.
///
/// Lifecycle and ownership:
/// - `new(width?, height?, draw?)` creates and owns the `root` `Frame` node, its background `"custom"` child, the `Context`, and a `width` x `height` offscreen
///   `Raster` with alpha enabled (premultiplied `0xAARRGGBB`). `width` defaults to `320`, `height` to `200` (values `< 1` clamped to `1`), fixed for host lifetime.
/// - Without `draw`, the background fills the whole host rectangle with opaque dark colour `(0.12, 0.12, 0.18, 1.0)`. Pass `draw` to paint custom chrome --
///   or pass a no-op `draw` (`fn(_p : Painter) -> Unit { () }`) if you want only the native controls with transparent gaps for compositing (`render_transparent`).
/// - Controls added with `add_control(id, ctrl, ...)` are placed at `(x, y, w, h)` in host pixel coordinates on top of the background and kept strongly
///   referenced in the host's `controls` map. While attached to `root`, their C nodes belong to the host tree: `host.free()` frees them along with the host.
/// - `remove_control(id)` detaches a control **without freeing its node** so its `NativeControl` wrapper remains valid (re-add it later, or call `ctrl.free()` yourself).
/// - `free()` is idempotent and releases the context (and its callbacks), internal raster and root subtree. Create, pump input, render and free on the main/UI thread only.
///
/// Example:
/// ```mbt nocheck
/// let bg = fn(p : Painter) -> Unit {
///   p.fill_rect(0.0, 0.0, 200.0, 80.0, @kit.Rgba::rgb(0.12, 0.13, 0.16))
/// }
/// let host = IslandHost::new(width=200, height=80, draw=bg)
/// let input = NativeControl::input(placeholder="Name")
/// let ok = host.add_control("name", input, 10.0, 10.0, 180.0, 26.0)
/// let _ = host.set_text("name", "Ada")
/// let _ = host.focus(Some("name"))
/// let _ = host.key("!", "!", mods=0)
/// let text_now = host.text("name")
/// ignore(text_now)
/// let pixels = host.render()
/// ignore(pixels)
/// host.free()
/// ignore(ok)
/// ignore(input.text())
/// ()
/// ```
pub struct IslandHost {
  priv root : @kit.Node
  priv custom : @kit.Node
  priv ctx : @kit.Context
  priv raster : @kit.Raster
  priv width : Int
  priv height : Int
  priv controls : Map[String, NativeControl]
}

///|
/// Creates an island host of `width` x `height` pixels with a custom-painted background (`@kit.Context` + `Frame` + `Custom` node + transparent `Raster`).
///
/// `width` (default `320`) and `height` (default `200`) are integer pixel dimensions; values `< 1` are clamped to `1`. They become the fixed internal raster
/// size returned by `width()`/`height()` and used by `render`/`render_transparent` (they do not resize `render_to` targets).
///
/// `draw` (optional `(Painter) -> Unit`): paints the full-size background `"custom"` node on every frame render, receiving a `Painter` wrapping the target
/// raster (`draw` is called via `CustomClass` `draw` with kit's raster clip already set to the background bounds). Background origin is host `(0, 0)`, so
/// `0.0..width` and `0.0..height` address host pixels. Omitting `draw` paints a solid dark fill `(0.12, 0.12, 0.18, 1.0)` over the full host size.
/// - `draw` is a **pure paint callback**: draw with the supplied `Painter` only. Do not call `host.render*` recursively inside it, pump input/timers, or add/free controls during painting.
/// - The internal raster has `set_alpha(true)` (premultiplied `0xAARRGGBB` pixels) and root `opaque` is set so kit does not clear the target with theme background.
///
/// Owns all created handles (`root`, `custom`, `ctx`, `raster`). Call `free()` when finished; all methods must run on the main/UI thread.
pub fn IslandHost::new(
  width? : Int,
  height? : Int,
  draw? : (Painter) -> Unit
) -> IslandHost {
  let wr = width.unwrap_or(320)
  let hr = height.unwrap_or(200)
  let w = if wr < 1 { 1 } else { wr }
  let h = if hr < 1 { 1 } else { hr }
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  // An opaque root stops kit from clearing the target raster with the theme
  // region background, so the island composites over what is already there.
  let _ = root.set_num("opaque", 1.0)
  let custom = @kit.Node::new(@kit.NodeKind::Custom).unwrap()
  custom.geom_set_manager(@kit.GeomManager::Pack)
  custom.geom_set("fill", 1.0)
  custom.geom_set("expand", 1.0)
  let bg_fn : (Painter) -> Unit = match draw {
    Some(f) => f
    None => fn(p : Painter) {
      p.fill_rect(
        0.0,
        0.0,
        w.to_double(),
        h.to_double(),
        { r: 0.12, g: 0.12, b: 0.18, a: 1.0 },
      )
    }
  }
  let cls = @kit.CustomClass::new(
    draw=fn(raster : @kit.Raster, _rect : @kit.Rect) -> Unit {
      let p = Painter::new(raster)
      bg_fn(p)
    },
  )
  let _ = cls.attach(custom)
  let _ = root.add(custom)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(w, h).unwrap()
  // Transparent target: premultiplied 0xAARRGGBB so the rendered island can be
  // composited over a previously painted page.
  raster.set_alpha(true)
  {
    root,
    custom,
    ctx,
    raster,
    width: w,
    height: h,
    controls: Map([]),
  }
}

///|
/// Returns the root `"frame"` `@kit.Node` handle owned by this host.
///
/// Useful for inspecting the node subtree, attaching to an outer kit tree, or kit-level property queries. The root already owns the host's `Context`
/// (`Context::new(root)`) and background child -- keep node-tree changes minimal. Do not call `.free()` on the returned node directly: `root` is owned by
/// `IslandHost`, and `host.free()` frees it (if you free `root` early, host rendering becomes a no-op). Main thread only.
pub fn IslandHost::root(self : IslandHost) -> @kit.Node {
  self.root
}

///|
/// Returns the full-size `"custom"` background `@kit.Node` inside the host frame (the node whose `draw` runs your `new(draw=...)` callback).
///
/// Sits at child index `0` of `root()` below all controls added via `add_control` (which are appended after it and paint above it). Use for inspection
/// or custom node flags; do not call `.free()` on this borrowed reference while the host is alive (`host.free()` releases it with the root subtree).
pub fn IslandHost::background_node(self : IslandHost) -> @kit.Node {
  self.custom
}

///|
/// Adds `ctrl` to the host under string identifier `id` at rectangle `(x, y, w, h)` and returns `true` on success.
///
/// Coordinates `x`, `y`, `w`, `h` (`Double`) are in **host pixel space** relative to host top-left `(0, 0)`, using `Place` geometry manager via `ctrl.place`
/// (absolute position and size in kit pixels -- the same space used by pointer `press(x, y)`/`hit_kind(x, y)` and `render` output pixels at scale `1`).
///
/// Behavior and ownership after `add_control`:
/// 1. If `id` is already present in `controls` map (`self.controls.contains(id)`), returns `false` immediately -- does **not** replace the existing control or move `ctrl`.
/// 2. Calls `ctrl.place(x, y, w, h)` then `self.root.add(ctrl.node)`. If `root.add` fails (returns `false`, e.g. `ctrl` node was already freed or host `root` is dead),
///    returns `false` without adding to `controls` (note `ctrl` placement fields were already set). If `ctrl` was previously a child of another parent node,
///    kit's `BK_node_add` detaches it from that parent and reparents it here.
/// 3. On success (`true`), stores `ctrl` in `self.controls` (host retains a strong reference to the wrapper) and `root` holds the C child link.
/// - While attached, **the host tree owns the C node lifetime** for rendering/freeing: `host.free()` frees it, after which `ctrl.free()` is a safe no-op returning `false`.
/// - Do not call `ctrl.free()` directly while `id` is still hosted -- that frees the C node behind `controls`'s back (subsequent host calls on `id` find the map entry
///   but its node is dead: `set_*` return `false`, `text()` `""`). Use `remove_control(id)` first to take the control back safely, then `ctrl.free()` if you want to dispose it.
pub fn IslandHost::add_control(
  self : IslandHost,
  id : String,
  ctrl : NativeControl,
  x : Double,
  y : Double,
  w : Double,
  h : Double
) -> Bool {
  if self.controls.contains(id) {
    return false
  }
  ctrl.place(x, y, w, h)
  if !self.root.add(ctrl.node) {
    return false
  }
  self.controls[id] = ctrl
  true
}

///|
/// Removes control `id` from the host's map and detaches its node from `root`, without freeing the control node.
///
/// Returns `true` when `id` was hosted (removes it from `self.controls` and calls `self.root.remove(c.node)`), or `false` when `id` is not currently hosted
/// (leaves everything unchanged). The removed control is no longer painted or hit-tested in subsequent renders of this host.
///
/// Lifetime after removal: `ctrl` wrapper and its underlying C node remain **valid and unfreed** (if `c.node` was alive) -- the caller now owns disposal again:
/// you can re-add it to the same or another `IslandHost` via `add_control`, reposition with `ctrl.place` (for standalone trees), or call `ctrl.free()` to release it.
/// Note `IslandHost::free()` only frees nodes still attached to `root` -- it cannot free controls you previously removed (call `ctrl.free()` on those yourself).
pub fn IslandHost::remove_control(self : IslandHost, id : String) -> Bool {
  match self.controls.get(id) {
    Some(c) => {
      self.root.remove(c.node)
      let _ = self.controls.remove(id)
      true
    }
    None => false
  }
}

///|
/// Moves and resizes a currently hosted control `id` to `(x, y, w, h)` in host pixel coordinates (`Place` manager).
///
/// Looks up `id` in `self.controls`: when found, calls `c.place(x, y, w, h)` (sets geometry manager to `Place` and geometry keys `x`, `y`, `width`, `height`
/// in pixels relative to host top-left) and returns `true`. Returns `false` when `id` is not currently hosted (does nothing to any detached control you hold).
/// Layout and repainting apply on the next render pass (`render`/`render_transparent`/`render_to`); check `needs_render()` or render directly after moving.
pub fn IslandHost::place(
  self : IslandHost,
  id : String,
  x : Double,
  y : Double,
  w : Double,
  h : Double
) -> Bool {
  match self.controls.get(id) {
    Some(c) => {
      c.place(x, y, w, h)
      true
    }
    None => false
  }
}

///|
/// Returns `true` when `id` is currently present in this host's `controls` map (`self.controls.contains(id)`), `false` otherwise.
///
/// Checks hosting membership in the map (an `O(1)` hash lookup), not C node liveness. Note `IslandHost::free()` does not clear the `controls` map itself,
/// so right after `free()` this can still return `true` for old ids even though host nodes are freed -- do not use as a liveness check after disposal.
pub fn IslandHost::has_control(self : IslandHost, id : String) -> Bool {
  self.controls.contains(id)
}

///|
/// Returns the number of controls currently registered in this host's `controls` map (`self.controls.length()`).
///
/// Equals how many distinct `id` strings were successfully passed to `add_control` minus `remove_control` calls. `O(1)` read. Like `has_control`,
/// reflects map size and is not cleared by `IslandHost::free()`.
pub fn IslandHost::control_count(self : IslandHost) -> Int {
  self.controls.length()
}

///|
/// Sets the text of hosted control `id` to `text`, forwarding to `NativeControl::set_text` on that control.
///
/// Returns `true` when `id` is hosted and the underlying string property write succeeded, or `false` when `id` is not in `controls` or the control's node is dead.
/// Underlying key (see `NativeControl::set_text`): writes `"label"` for `Checkbox`/`Radio`/`Toggle` (their visible caption, also set by `checkbox`/`radio`/`toggle`
/// `text=` arguments), `"text"` for `Button`, and `"value"` string for the other kinds (`Text`/`Search`/`Textarea` content, or the auxiliary `n->text` string buffer on
/// `Number`/`Slider`/`Dropdown`). All writes use **silent** `set_str`, so they update string storage without emitting a `Change` event or pushing an undo record.
/// Not intended for numeric values on `Number`/`Slider` (use `set_value(id, v)` or silent `ctrl.set_num("value", v)`) or `Dropdown` selection (`set_selected` on the control).
pub fn IslandHost::set_text(self : IslandHost, id : String, text : String) -> Bool {
  match self.controls.get(id) {
    Some(c) => c.set_text(text)
    None => false
  }
}

///|
/// Reads the text of hosted control `id` as `Some(text)`, or `None` when `id` is not hosted.
///
/// Returns `None` **only** when `id` is absent from `self.controls` map; for a hosted control returns `Some(c.text())` (`""` empty string when its text property is
/// empty or its node has been freed). Calls `NativeControl::text`: reads `"label"` (visible caption) for `Checkbox`/`Radio`/`Toggle` (so hosted checkbox/radio/toggle
/// labels can be read and set here), `"text"` for `Button`, and the `"value"` string for others (`Text`/`Search`/`Textarea` content; auxiliary string buffer for
/// `Number`/`Slider`/`Dropdown`). For numeric `value` of sliders/numbers/checkboxes use `value(id)` instead.
pub fn IslandHost::text(self : IslandHost, id : String) -> String? {
  match self.controls.get(id) {
    Some(c) => Some(c.text())
    None => None
  }
}

///|
/// Sets the numeric value of hosted control `id` to `value` via the **notifying** setter (`c.set_value(value)`).
///
/// Uses `NativeControl::set_value` -> `node.set_value` -> kit `"set_value"` property: clamps `value` to configured `min`/`max` (and integer rounding when `integer` flag
/// is set), records an undo entry when changed, and **emits a `Change` kit event** through the host callback if the numeric value actually changes (handlers run synchronously).
/// For silent programmatic synchronization that must not emit `Change` (e.g. syncing model state from an `on_change` callback without echo loops), use
/// `ctrl.node().set_num("value", value)` on a held `NativeControl` handle instead.
/// Returns `true` on accepted set (or hosted control setter success), `false` when `id` is not hosted or the underlying setter returned `false` (freed node).
pub fn IslandHost::set_value(self : IslandHost, id : String, value : Double) -> Bool {
  match self.controls.get(id) {
    Some(c) => c.set_value(value)
    None => false
  }
}

///|
/// Reads the numeric `value` of hosted control `id` (`Double?`): `Some(number)` when `id` is hosted, `None` when `id` is not in `controls` map.
///
/// Wraps `NativeControl::value()` (`get_num("value")`): slider/number value, checkbox/toggle/radio `0.0` or `1.0` state, or selected dropdown index as a `Double`.
/// For a hosted control whose node was freed, `get_num` returns `0.0` so this returns `Some(0.0)` rather than `None`.
pub fn IslandHost::value(self : IslandHost, id : String) -> Double? {
  match self.controls.get(id) {
    Some(c) => Some(c.value())
    None => None
  }
}

///|
/// Gives keyboard focus to hosted control `id` (`Some(id)`) or clears focus in this host's context (`None`).
///
/// - `Some(key)`: if `key` is in `controls`, calls `self.ctx.focus_node(Some(c.node))` and returns `true`; if `key` is not hosted, returns `false` and leaves focus unchanged.
/// - `None`: calls `self.ctx.focus_node(None)` (ends current edit/drops kit focus) and always returns `true`.
///
/// The `Bool` reports that the id lookup (or explicit clear) ran, **not** verified focus acquisition -- kit decides whether the target node accepts focus, and
/// focus can sit on an inner edit node. Verify actual focus with `focused()` (returns hosted control id) or `focus_token()` (nonzero node token). Main thread only.
pub fn IslandHost::focus(self : IslandHost, id : String?) -> Bool {
  match id {
    Some(key) =>
      match self.controls.get(key) {
        Some(c) => {
          self.ctx.focus_node(Some(c.node))
          true
        }
        None => false
      }
    None => {
      self.ctx.focus_node(None)
      true
    }
  }
}

///|
/// Returns the hosted control id that currently holds kit focus (`Some(id)`), or `None` when focus is elsewhere.
///
/// Reads `self.ctx.focus()` (`Context::focus`); when `Some(f)` compares the focused node's address (`@bui.node_addr`) against every hosted control's
/// root `node` address. Returns `Some(id)` **only** when kit focus sits directly on that control's own node -- returns `None` both when no node has focus
/// and when focus sits on an **inner child node** rather than a registered control's root node. For an O(1) check that also detects focus on inner child nodes
/// (and works well for caret-blink/focus-change caching), use `focus_token()`. Pure read-only query; iterates `controls` map without modifying anything.
pub fn IslandHost::focused(self : IslandHost) -> String? {
  match self.ctx.focus() {
    Some(f) => {
      let addr = @bui.node_addr(f.raw())
      for id, c in self.controls {
        if @bui.node_addr(c.node.raw()) == addr {
          return Some(id)
        }
      }
      None
    }
    None => None
  }
}

///|
/// Renders the whole island tree into the internal offscreen raster (`full = true` full redraw) and returns a copy of its pixels (`Bytes?`).
///
/// Calls `self.ctx.render(self.raster, self.width, self.height, full=true)` and then `self.raster.pixels()`. Renders background `draw` plus all visible hosted controls.
/// - **Does not clear the raster before rendering**: because `full=true` redraws all nodes, an opaque background `draw` (including the default dark fill) covers every
///   pixel; but if your custom `draw` paints translucent colours without an opaque base, un-painted/alpha pixels can accumulate over previous frames. Use
///   `render_transparent()` for a clean transparent pre-clear before compositing.
/// - Returns `Some(bytes)` with `width() * height() * 4` bytes, row-major top-down: each pixel is a premultiplied `0xAARRGGBB` native `uint32` (`[B, G, R, A]`
///   byte indices on little-endian x86/x64; alpha premultiplied because internal raster has `set_alpha(true)`). `0x00RRGGBB` wording in older docs applies only
///   to non-alpha rasters -- this host's internal raster always keeps alpha.
/// - Returns `None` only if the internal raster cannot provide pixels (e.g. after `host.free()`).
///
/// Each call allocates and copies a fresh `Bytes` buffer (safe to keep across frames; costs a full-frame copy). Prefer `render_transparent_raster()` for per-frame overlay cropping without that copy. Main/UI thread only.
pub fn IslandHost::render(self : IslandHost) -> Bytes? {
  let _ = self.ctx.render(self.raster, self.width, self.height, full=true)
  self.raster.pixels()
}

///|
/// Renders the whole island tree into a caller-provided `raster` (for example a window's raster) at `width` x `height` and returns kit's redraw-region count.
///
/// Calls `self.ctx.render(raster, width, height, full=true)`. `raster` is **borrowed** -- the host never frees or retains ownership of it (the context keeps it as its last rendered frame reference until next render or `ctx.free()`, so keep `raster` alive while used with this context).
/// Pass `width`/`height` matching `raster.width()`/`raster.height()` in target pixels -- these parameters size the render target for this pass only; they do **not**
/// change the host's `width()`, `height()` or internal `raster`, which remain untouched by this call.
///
/// Returns `Int` from `Context::render` (`BK_render`): the number of redrawn regions (`full=true` forces a full redraw of the tree). Does not return pixels
/// (read them from `raster.pixels()` yourself). Premultiplied alpha output depends on `raster`'s own `set_alpha` setting. Main/UI thread only.
pub fn IslandHost::render_to(
  self : IslandHost,
  raster : @kit.Raster,
  width : Int,
  height : Int
) -> Int {
  self.ctx.render(raster, width, height, full=true)
}

///|
/// Returns a copy of the internal raster's **current** pixels **without running any render or paint pass** (`self.raster.pixels()`).
///
/// Pure readback of whatever is already in the internal raster buffer (typically the last frame produced by `render()` or `render_transparent()` -- note
/// `render_to()` draws into a *separate* raster and does not update these pixels). Useful in tests/diagnostics to inspect the last rendered frame without re-rendering.
/// Format is the internal raster's premultiplied `0xAARRGGBB` layout (`width * height * 4` bytes). Returns `None` only when the internal raster is invalid/already freed.
pub fn IslandHost::pixels(self : IslandHost) -> Bytes? {
  self.raster.pixels()
}

///|
/// Clears the internal raster to transparent (`0x00000000`), renders the full island tree into it, and returns a fresh `Bytes` copy of premultiplied `0xAARRGGBB` pixels.
///
/// Steps: `self.raster.clear(0, 0, self.width, self.height)` -> `self.ctx.render(self.raster, self.width, self.height, full=true)` -> `self.raster.pixels()`.
/// Designed for compositing native controls over an already painted page (premultiplied alpha lets you blend source-over directly).
/// - **Includes background `draw`**: this renders the whole tree, including the background `"custom"` node. The default `IslandHost::new()` background paints an opaque
///   dark fill, which would make the result fully opaque everywhere; to composite *only* native controls over transparent gaps, construct with a no-op
///   `draw=fn(_p : Painter) -> Unit { () }` (or paint only the underlay you want included).
/// - Returns `Some(bytes)` of `width * height * 4` bytes (`4` bytes/pixel premultiplied `0xAARRGGBB`, native endian `[B, G, R, A]` on little-endian) or `None` on dead raster.
///
/// Allocates/copies a full-frame `Bytes` every call; for repeated per-frame overlay compositing prefer `render_transparent_raster()`. Main/UI thread only.
pub fn IslandHost::render_transparent(self : IslandHost) -> Bytes? {
  self.raster.clear(0, 0, self.width, self.height)
  let _ = self.ctx.render(self.raster, self.width, self.height, full=true)
  self.raster.pixels()
}

///|
/// Clears the internal raster to transparent, renders the full island tree into it (same clear + render as `render_transparent`), and returns the **borrowed internal `@kit.Raster`** itself.
///
/// Avoids allocating and copying a full-frame `Bytes` on every frame so callers can crop individual control rectangles directly (row `memcpy` crops or views on this raster)
/// when compositing native overlays onto a page. As with `render_transparent`, the background `draw` is part of the tree -- pass a no-op `draw` to `new` when you want only controls on transparent pixels.
///
/// Lifetime rules (strict):
/// - The returned handle is **borrowed** and owned by this `IslandHost` -- **never call `free()` on it**.
/// - Its pixels are cleared and overwritten on the next render on this host (or modified by background/custom painting into it), so copy/crop out what you need before the next render.
/// - Its lifetime ends immediately at `IslandHost::free()` -- never use it after that. Main/UI thread only.
pub fn IslandHost::render_transparent_raster(self : IslandHost) -> @kit.Raster {
  self.raster.clear(0, 0, self.width, self.height)
  let _ = self.ctx.render(self.raster, self.width, self.height, full=true)
  self.raster
}

///|
/// Returns an opaque O(1) `UInt64` token for the node currently holding kit focus in this island's context (`0UL` when no node has focus).
///
/// Unlike `focused()` -- which maps focus back to a registered control id and can return `None` when kit focus sits on an inner child node -- this reads
/// `Context::focus` directly and returns `@bui.node_addr` of that focused node (`0UL` only when `ctx.focus()` is `None`).
/// Treat the value purely as an opaque identity token for equality/change comparisons (if `token1 == token2` and nonzero, same node has focus); do not cast it
/// back to a pointer or free anything with it. Borrowed read-only query in `O(1)`: transfers no ownership.
pub fn IslandHost::focus_token(self : IslandHost) -> UInt64 {
  match self.ctx.focus() {
    Some(f) => @bui.node_addr(f.raw())
    None => 0UL
  }
}

///|
/// Reports whether the island's kit context needs a fresh render pass (`self.ctx.needs_render() || self.ctx.animating()`).
///
/// `true` when either kit tracks dirty layout/repaint regions (`Context::needs_render()`) or kit widget/scroll/custom animations are still running (`Context::animating()`).
/// Do not reuse previously rendered/captured overlay bitmaps while this returns `true`: kit's `render` advances widget animations (e.g. hover fades, ripple/scroll motion)
/// and repaints dirty regions, so skipping render would freeze animations or leave stale pixels. A `false` value suggests a settled frame (always render at least once initially
/// and after changing content where kit already marks itself dirty -- property/geometry setters call `bk_invalidate`/`bk_relayout`). Borrowed read-only query; main thread.
pub fn IslandHost::needs_render(self : IslandHost) -> Bool {
  self.ctx.needs_render() || self.ctx.animating()
}

///|
/// Returns `true` when one or more popups are currently open in this host's kit context (`@kit.popup_count(self.ctx) > 0`).
///
/// Popups in kit include open dropdown/select option lists and menus, and tooltips (`@kit.popup_count` counts all context popups). Useful to decide whether to render
/// popup overlays on top of a host page or route outside clicks to dismiss popups. Pure borrowed query; main/UI thread only.
pub fn IslandHost::has_popup(self : IslandHost) -> Bool {
  @kit.popup_count(self.ctx) > 0
}

///|
/// Returns the rectangles of all currently open popups (`Array[@kit.Rect]`) in host/raster pixel coordinates.
///
/// Queries `@kit.popup_count(self.ctx)` and collects `@kit.popup(self.ctx, i).rect()` for indices `0..n` (skipping any slot that returns `None`), returning a
/// newly allocated `Array[@kit.Rect]`. Each `Rect` has integer fields `x`, `y`, `w`, `h` in pixels (context window coordinates, which match host pixel coordinates
/// when the island renders at `(0, 0)` of its `width` x `height` frame). Returns `[]` when no popups are open.
///
/// Use case: when compositing native overlays yourself (like `@ui` does for `<select>` popups), draw popup layers at these rectangles in screen/top-level space or map
/// them to your target window offset. Does not free or modify popup nodes (borrowed `popup` handles). Allocate-on-read: safe to retain the returned array of value `Rect`s.
pub fn IslandHost::popup_rects(self : IslandHost) -> Array[@kit.Rect] {
  let out : Array[@kit.Rect] = []
  let n = @kit.popup_count(self.ctx)
  for i = 0; i < n; i = i + 1 {
    match @kit.popup(self.ctx, i) {
      Some(p) => out.push(p.rect())
      None => ()
    }
  }
  out
}

///|
/// Returns the internal offscreen raster width in pixels (`Int`, fixed at `new` time).
///
/// Same width passed to `new(width=...)` (default `320`, minimum `1`), used by `render`/`render_transparent`/`render_transparent_raster` and matching `self.raster.width()`.
/// Unaffected by `render_to` (which takes its own target width). Still readable after `free()` as the stored integer field.
pub fn IslandHost::width(self : IslandHost) -> Int {
  self.width
}

///|
/// Returns the internal offscreen raster height in pixels (`Int`, fixed at `new` time).
///
/// Same height passed to `new(height=...)` (default `200`, minimum `1`), used by `render`/`render_transparent`/`render_transparent_raster` and matching `self.raster.height()`.
/// Unaffected by `render_to`. Still readable after `free()` as the stored integer field.
pub fn IslandHost::height(self : IslandHost) -> Int {
  self.height
}

///|
/// Forwards a pointer button press at `(x, y)` to the host's kit context (`self.ctx.press` / `BK_press`).
///
/// `(x, y)` are **integer pixel coordinates in host space** (`x` from left, `y` from top -- the same coordinates used by `add_control`/`place`, `popup_rects` and rendered pixels at default kit scale `1.0`).
/// `mods` is a bitmask of modifier/button state constants from `@kit`: `@kit.MOD_SHIFT` (`1`), `@kit.MOD_CTRL` (`2`), `@kit.MOD_ALT` (`4`), `@kit.MOD_BUTTON1` (`8`, left button),
/// `@kit.MOD_BUTTON2` (`16`, middle), `@kit.MOD_BUTTON3` (`32`, right), `@kit.MOD_FROM_TOUCH` (`64`). `mods` defaults to `@kit.MOD_BUTTON1` (left button press).
/// When passing `mods` explicitly it **replaces** the default, so for a right-button press pass `mods=@kit.MOD_BUTTON3` (or combine button and modifier bits with `|`).
///
/// Returns `Bool`: `true` when kit's press handling reported an effect/state change (widget press/focus/drag started, or event consumed), `false` when not handled/no change
/// (and `false` safely if the context was freed). Events from controls (e.g. subsequent `Click` on release) go to `set_event_callback`. Follow with render when `needs_render()` is true. Main thread only.
pub fn IslandHost::press(self : IslandHost, x : Int, y : Int, mods? : Int) -> Bool {
  self.ctx.press(x, y, mods.unwrap_or(@kit.MOD_BUTTON1))
}

///|
/// Forwards a pointer button release at `(x, y)` to the host's kit context (`self.ctx.release` / `BK_release`).
///
/// `(x, y)` are integer pixel coordinates in host space. `mods` is the modifier/button bitmask (default `@kit.MOD_BUTTON1`, matching a left-button press/release pair;
/// pass `mods=@kit.MOD_BUTTON3` etc. to match non-left releases). Pair with an earlier `press(x, y)` to produce clicks/button activations (which emit `Click` events to `set_event_callback`).
/// Returns `true` when kit reported release handling/state change, `false` otherwise (or after context free). Main thread only.
pub fn IslandHost::release(self : IslandHost, x : Int, y : Int, mods? : Int) -> Bool {
  self.ctx.release(x, y, mods.unwrap_or(@kit.MOD_BUTTON1))
}

///|
/// Forwards pointer motion to host pixel position `(x, y)` with modifier bitmask `mods` (`self.ctx.motion` / `BK_motion`).
///
/// `(x, y)` are integer host pixel coordinates (hover, drag-move of sliders, text selection dragging and cursor hover state update from this). `mods` defaults to `0` (no buttons/modifiers held).
/// Returns `true` when motion handling reported a change (hover/drag/value change), `false` otherwise or on a freed context. Call `render`/`render_transparent*` when `needs_render()` afterwards. Main thread only.
pub fn IslandHost::motion(self : IslandHost, x : Int, y : Int, mods? : Int) -> Bool {
  self.ctx.motion(x, y, mods.unwrap_or(0))
}

///|
/// Forwards a key press to the host's kit context (`self.ctx.key` / `BK_key`) for the focused node and shortcuts.
///
/// - `text`: typed UTF-8 text to insert for text-producing keys (e.g. `"a"`, `" "` for space); pass `""` for non-text keys such as arrows, `Tab`, `Escape` (or `"\n"` as appropriate for Return text conventions).
/// - `keysym`: X11-style keysym name string (`"a"`, `"Return"`, `"Escape"`, `"Tab"`, `"BackSpace"`, `"space"`, `"Left"`/`"Right"`/`"Up"`/`"Down"`, etc.).
/// - `mods`: modifier bitmask (`@kit.MOD_SHIFT` | `MOD_CTRL` | `MOD_ALT`), default `0` -- set `@kit.MOD_CTRL` for shortcuts like Ctrl+C / Ctrl+V / Ctrl+Z handled by kit.
///
/// Delivery order inside kit context: focused widget text editing / key handler first, then open popups, then kit shortcuts and node key handlers. Emits `Key`/`Change`/`Submit` events
/// through `set_event_callback` (for example Return in a text input emits `Submit` via `EventKind::Submit`). Returns `true` when handled by kit, `false` if unhandled or context freed. Main thread only.
pub fn IslandHost::key(self : IslandHost, text : String, keysym : String, mods? : Int) -> Bool {
  self.ctx.key(text, keysym, mods.unwrap_or(0))
}

///|
/// Forwards a key release for `keysym` to the host's kit context (`self.ctx.key_release` / `BK_key_release`).
///
/// `keysym` is the X11-style keysym name matching an earlier `key` press (e.g. `"a"`, `"Return"`, `"Shift_L"`); `mods` is modifier bitmask (default `0`).
/// Kit emits `KeyRelease` (`EventKind::KeyRelease`) where applicable. Returns `true` when handled/reported by kit, `false` otherwise or on a freed context. Main thread only.
pub fn IslandHost::key_release(self : IslandHost, keysym : String, mods? : Int) -> Bool {
  self.ctx.key_release(keysym, mods.unwrap_or(0))
}

///|
/// Forwards a mouse-wheel notch event at `(x, y)` with `delta` and `mods` to the host's kit context (`self.ctx.wheel` / `BK_wheel`).
///
/// `(x, y)` are integer host pixel coordinates over the target scrollable control/area. `delta` is in **wheel notches** (not pixels): positive `delta` = wheel up,
/// negative = wheel down (`Context::wheel` doc: "Wheel notch scrolling (`delta` in notches, positive = up)"). `mods` is modifier bitmask (default `0`, e.g. `@kit.MOD_CTRL` for Ctrl+Wheel value zoom on some widgets).
/// Returns `true` when a widget/scroll view consumed or changed from the wheel event, `false` when not handled or on freed context. Re-render when `needs_render()` afterwards. Main thread only.
pub fn IslandHost::wheel(self : IslandHost, x : Int, y : Int, delta : Int, mods? : Int) -> Bool {
  self.ctx.wheel(x, y, delta, mods.unwrap_or(0))
}

///|
/// Forwards an undo command to the host's kit context (`self.ctx.undo` / `BK_undo`).
///
/// Applies the most recent interaction group on kit's per-context undo stack (kit groups related text edits/drag changes recorded via `bk_undo_record` into one undo step).
/// Returns `true` when an undo step was applied (undo position moved back), or `false` when undo stack is empty / nothing left to undo (and `false` on freed context).
/// Note: silent setters (`set_num("value", v)` and `set_text`'s silent `set_str`) do not push undo records, whereas user edits and notifying `set_value` do. Does not free anything. Main thread only.
pub fn IslandHost::undo(self : IslandHost) -> Bool {
  self.ctx.undo()
}

///|
/// Forwards a redo command to the host's kit context (`self.ctx.redo` / `BK_redo`).
///
/// Re-applies the next interaction group on the undo stack (opposite of `undo`). Returns `true` when a redo step was applied, `false` when nothing is available to redo
/// (`undo_pos >= nundo`) or context is freed. Main thread only; does not transfer ownership.
pub fn IslandHost::redo(self : IslandHost) -> Bool {
  self.ctx.redo()
}

///|
/// Reads clipboard text through this host's kit context (`self.ctx.clipboard_get()`).
///
/// Uses the context host `clipboard_get` callback if one is installed and returns text; otherwise returns kit's process-global clipboard string (`g_clipboard`).
/// Note `set_event_callback` installs a `Host` with only `emit` set, so clipboard access under `set_event_callback` uses that kit fallback unless you manage a `Context` host yourself.
/// Returns `Some(text)` (possibly `""` for empty clipboard) or `None` when the context handle is dead/freed. Borrows context only; main thread.
pub fn IslandHost::clipboard_get(self : IslandHost) -> String? {
  self.ctx.clipboard_get()
}

///|
/// Writes `text` to the clipboard through this host's kit context (`self.ctx.clipboard_set(text)`).
///
/// Stores `text` into kit's process-global clipboard string and invokes host `clipboard_set` callback if one is installed on the context. Used by native text selection copy/cut
/// in kit too. Returns `Unit`; no ownership transfers. Calling after `host.free()` is a safe no-op in C wrappers. Main thread only.
pub fn IslandHost::clipboard_set(self : IslandHost, text : String) -> Unit {
  self.ctx.clipboard_set(text)
}

///|
/// Returns the kit type name of the node hit at host pixel coordinates `(x, y)` (`Some(kind)`), or `None` if nothing is hit (`self.ctx.hit_at`).
///
/// Calls `self.ctx.hit_at(x, y)` (kit hit testing over laid-out node geometry -- render/layout once after moving controls so rectangles are up to date) and maps a hit node
/// to `n.kind()` (`Node::kind()` type name string such as `"button"`, `"text"`, `"textarea"`, `"number"`, `"slider"`, `"checkbox"`, `"dropdown"`, `"custom"` or `"frame"`).
/// Useful for diagnostics/tests verifying where controls landed; for programmatic input prefer `press`/`release` or direct `NativeControl` methods. The hit node handle is borrowed and never freed here. Main thread only.
pub fn IslandHost::hit_kind(self : IslandHost, x : Int, y : Int) -> String? {
  match self.ctx.hit_at(x, y) {
    Some(n) => Some(n.kind())
    None => None
  }
}

///|
/// Installs an event listener `emit` on this host's kit context, receiving decoded `@kit.Event` values.
///
/// Equivalent to `self.ctx.set_host(Some(@kit.Host::new(emit=emit)))`.
///
/// **Callback argument**: `emit` receives a `@kit.Event` struct (decoded from `BKHost.emit` -- `kind` is the **typed enum** `@kit.EventKind`, not a raw `Int`), with:
/// - `ev.kind : @kit.EventKind` -- e.g. `Change` (`BK_EV_CHANGE`, value/text edited), `Click` (`BK_EV_CLICK`, button clicked), `Submit` (`BK_EV_SUBMIT`, text field confirmed with Return), `Key`/`KeyRelease`, `Area`, etc.
/// - `ev.node : @kit.Node` -- the node the event is about (**borrowed**: never call `.free()` on it; valid during callback -- read properties or compare `@bui.node_addr(ev.node.raw())` to map back to your controls).
/// - `ev.ref : @kit.EventRef`, `ev.a : Double`, `ev.b : Double` -- raw numeric payload (`a`/`b`) and decoded reference; helpers `ev.text()`, `ev.key()`, `ev.token()` extract structured payloads where relevant.
///
/// Lifetime and host-callback side effects:
/// - `emit` closure is retained by the runtime's host registry (`@bui` `host_registry` via `Context::set_host`) until replaced by a later `set_event_callback` or released by `host.free()`
///   (`Context::free` calls `context_forget_host` and drops the registry entry). There is no `Option` parameter on this wrapper -- pass a no-op `fn(_ev : @kit.Event) -> Unit { () }` to silence events.
/// - This installs a `BKHost` with **only `emit` populated**: `request` (redraw requests), `schedule` (kit timer callbacks), `set_cursor`, `warp` and `clipboard_*` host callbacks are all left unset.
///   Drive rendering/timers yourself in your loop (render when `needs_render()` or after input; `render` advances kit animations).
/// - `emit` runs **synchronously** on the thread calling `press`/`release`/`key`/`set_value`/etc. Keep it fast; main thread only.
///
/// Example:
/// ```mbt nocheck
/// let host = IslandHost::new(width=160, height=60)
/// let clicks : Array[Int] = []
/// host.set_event_callback(fn(ev : @kit.Event) -> Unit {
///   match ev.kind {
///     @kit.EventKind::Click => clicks.push(1)
///     _ => ()
///   }
/// })
/// let btn = NativeControl::button("Go")
/// let _ = host.add_control("go", btn, 10.0, 12.0, 80.0, 26.0)
/// let _ = host.render()
/// let _ = host.press(40, 25, mods=@kit.MOD_BUTTON1)
/// let _ = host.release(40, 25, mods=@kit.MOD_BUTTON1)
/// let n_clicks = clicks.length()
/// ignore(n_clicks)
/// let _ = host.focus(Some("go"))
/// let _ = host.key("\n", "Return", mods=0)
/// let _ = host.render_transparent()
/// host.free()
/// ()
/// ```
pub fn IslandHost::set_event_callback(
  self : IslandHost,
  emit : (@kit.Event) -> Unit
) -> Unit {
  self.ctx.set_host(Some(@kit.Host::new(emit=emit)))
}

///|
/// Frees the host's kit context (and its event callback), internal raster and root node tree -- including all control nodes still attached under `root`. **Idempotent.**
///
/// Calls `self.ctx.free()`, `self.raster.free()` and `self.root.free()` in that order:
/// 1. `ctx.free()` releases the C `BKContext`, clears host callbacks and removes the context's entry from `@bui`'s callback registry (so `emit` closures installed via `set_event_callback` are released).
/// 2. `raster.free()` releases the internal `width` x `height` pixel buffer -- any `Raster` returned by `render_transparent_raster()` is now **dead** (never use or free it).
/// 3. `root.free()` frees the `Frame`, its background `"custom"` node, and every `NativeControl` node still attached to it. C `bref` release hooks clear `ptr`/`owned` on all descendant node boxes, so
///    later `ctrl.free()` calls on hosted controls are safe no-ops returning `false`, and GC finalizers will not double-free.
///
/// Idempotence and post-free behavior:
/// - Calling `host.free()` a second time is completely safe: `ctx`, `raster` and `root` each guard `owned && is_owned()` so their `.free()` methods return `false` and do nothing.
/// - `self.controls` map itself is not cleared in `free()`: `control_count()`/`has_control(id)` can still report old ids, and further method calls on this host act on dead handles
///   (mostly safe no-ops returning `false`/`0`/`""` -- but treat the host as disposed and do not call methods after `free()`).
/// - Controls previously detached via `remove_control(id)` are **not** children of `root` anymore, so `host.free()` does not free them: call `ctrl.free()` on those handles yourself.
///
/// Run on the main/UI thread that owned this context; never free from a worker thread. Returns `Unit`.
pub fn IslandHost::free(self : IslandHost) -> Unit {
  let _ = self.ctx.free()
  let _ = self.raster.free()
  let _ = self.root.free()
}
