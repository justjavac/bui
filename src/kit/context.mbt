// Context: input injection, rendering, focus, undo, clipboard
// (C: BK_context_*, BK_render, BK_configure, BK_needs_render, BK_animating,
//  BK_press/release/motion/cancel/wheel/scroll/scroll_px/scroll_phase,
//  BK_key/key_release/key_taken/button/touch/magnify/rotate/context_menu,
//  BK_focus/focus_node/hover/hit_at/cursor, BK_bind, BK_undo/redo/undo_depth,
//  BK_clipboard_get/set, BK_close_popups, BK_set_pointer, BK_timer,
//  BK_ime_state/ime_composing, BK_popup/popup_count/popup_owner).

///|
/// A kit context: owns the input state, layout, focus, popups, undo stack and
/// damage tracking of one root node tree (`BKContext`). Create a standalone
/// context with `Context::new(root)`; the root node stays owned by the caller
/// and is never freed by `ctx.free()`.
///
/// Ownership: contexts from `Context::new` are owned and released by
/// `ctx.free()` (or their `@bui` box's GC finalizer); borrowed `Context`
/// wrappers (such as `Node::context()`) have `free()` return `false`. Free in
/// reverse dependency order: window (if any), then `ctx`, then owned rasters,
/// then `root`.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let button = Node::new(NodeKind::Button).unwrap()
/// let _ = button.set_str("text", "Run")
/// button.geom_set_manager(GeomManager::Pack)
/// let _ = root.add(button)
/// let ctx = Context::new(root)
/// let raster = Raster::new(320, 120).unwrap()
/// let first = ctx.render(raster, 320, 120, full=true)
/// let clean = ctx.render(raster, 320, 120)
/// let _ = (first, clean)
/// let _ = ctx.free()
/// let _ = raster.free()
/// let _ = root.free()
/// ```
pub struct Context {
  priv inner : @bui.Context
  priv owned : Bool
}



///|
/// Returns the underlying `@bui.Context` handle (escape hatch for `@bui`
/// functions when `@kit` has no method for an operation).
///
/// Ownership is shared, not transferred: `.raw()` returns the same underlying
/// `@bui` box that backs this `Context` wrapper. Freeing or mutating it through
/// `@bui` affects this wrapper too (after freeing via `@bui`, this wrapper's
/// `free()` returns `false` and C calls through it are no-ops).
pub fn Context::raw(self : Context) -> @bui.Context {
  self.inner
}

///|
/// Creates an **owned** kit context for `root` (`owned = true`). The context
/// borrows `root`: it sets `root`'s context back-pointer and renders `root`'s
/// tree, but never frees `root`. Always call `ctx.free()` before `root.free()`
/// (and free any `Window` before `ctx`). `root.context()` on the root itself
/// returns this context as a borrowed handle while attached.
///
/// `Context::new` is non-optional and calls `abort` only if `BK_context_new`
/// returns NULL (allocation failure). A fresh context has `layout_dirty` and
/// `full_dirty` set but has not laid out yet: call `ctx.configure(width,
/// height)` or `ctx.render(...)` before relying on `rect()`, `hit_at()` or
/// pointer hit-testing.
///
/// C: `BKContext * BK_context_new(BKNode * root)`
pub fn Context::new(root : Node) -> Context {
  match @bui.context_new(root.inner) {
    Some(inner) => { inner, owned: true }
    None => abort("Context::new: BK_context_new returned NULL")
  }
}

///|
/// Frees an **owned** context and returns `true` when this call freed it.
/// Returns `false` (and does nothing) for borrowed contexts (for example from
/// `Node::context()`) and when the context was already freed.
///
/// Before freeing C memory this method drops the context's registered
/// `Host` closures (`context_forget_host`), so you do not need to call
/// `set_host(None)` first when discarding the context. `BK_context_free`
/// closes and frees open popups, releases undo history, clears `root`'s
/// context back-pointer and clears `header`'s context back-pointer, but does
/// **not** free `root`, `set_header` nodes, or any `Raster` last rendered
/// into. Free `root` and rasters yourself afterwards (in that order).
///
/// C: `void BK_context_free(BKContext * ctx)`
pub fn Context::free(self : Context) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.context_forget_host(self.inner)
    @bui.context_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// Returns a borrowed `Node` handle to the context's root node (the node
/// passed to `Context::new`), or `None` if `ctx->root` is NULL (for example
/// after `root` was freed directly). The returned node is borrowed:
/// `node.free()` returns `false` and does not detach or free it. Free the
/// context first and then the original owned `root` handle.
///
/// C: `BKNode * BK_context_root(BKContext * ctx)`
pub fn Context::root(self : Context) -> Node? {
  match @bui.context_root(self.inner) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// Installs `Some(host)` as the context's host callbacks, or detaches all host
/// callbacks with `None` (leaving a plain host-less context that still renders
/// via `ctx.render`). Replaces any previously installed host on this context.
///
/// Closure lifetime: the `@bui` bridge stores the converted handlers in a
/// registry keyed by this context's handle token and puts that token in C
/// `BKHost.data`. Calling `set_host` again (with `Some` or `None`) replaces or
/// removes that registry entry, releasing the old closures; `Context::free()`
/// also removes it. Calling `set_host(Some(new_host))` therefore does not leak
/// previous handlers. After `set_host(None)` C `BKHost.data` is NULL and
/// `host_data()` returns `0UL`.
///
/// Native `Window` interaction: call `set_host` **before** `Window::new(ctx,
/// ...)` if you want an `emit` handler on a window's context. The C window
/// saves the previous C `BKHost`, installs window callbacks (forwarding `emit`
/// to the saved host on Win32), and restores the saved `BKHost` when the window
/// is freed. Calling `set_host` on a context while a `Window` is attached
/// overwrites the window's live C host bridge.
///
/// C: `void BK_context_set_host(BKContext * ctx, const BKHost * host)`
pub fn Context::set_host(self : Context, host : Host?) -> Unit {
  match host {
    Some(h) => @bui.context_set_host(self.inner, Some(h.to_bui()))
    None => @bui.context_set_host(self.inner, None)
  }
}

// ---- user data -------------------------------------------------------------

///|
/// Stores an application integer token in C `BKContext.user` as a pointer-sized
/// slot (`token.to_uint64()`). The kit never reads, writes or frees this value
/// (it is purely the binding's own slot).
///
/// Use `set_user`/`user` to associate your own state with a context, especially
/// with native windows which replace `BKHost.data` (`host_data()`) with their
/// own window pointer. Set `0` to clear the slot; the kit does not need `0`
/// before `Context::free()` since the slot is freed with the context. Pass only
/// integer tokens here, not borrowed C pointers you expect the kit to manage.
///
/// C: `void BK_context_set_user(BKContext * ctx, void * user)`
pub fn Context::set_user(self : Context, token : Int) -> Unit {
  @bui.context_set_user(self.inner, token.to_uint64())
}

///|
/// Reads back the integer token stored with `set_user` (`BK_context_user`
/// pointer bits converted `.to_int()`, so signed `Int` values round-trip).
/// Returns `0` by default before any `set_user` call. Independent of
/// `set_host` and `host_data()`.
///
/// C: `void * BK_context_user(BKContext * ctx)`
pub fn Context::user(self : Context) -> Int {
  @bui.context_user(self.inner).to_int()
}

// ---- rendering -------------------------------------------------------------

///|
/// Lays out the tree (if dirty) and renders it into `raster` covering window
/// size `width` x `height` pixels (window coordinates, origin at top-left).
///
/// Damage-driven behavior: redraws only damaged regions unless `full` is
/// `Some(true)`. The optional `full` defaults to `false` when omitted. A full
/// redraw is also forced internally if `raster`'s pixel dimensions differ from
/// `width` x `height`. Advances kit-clocked animations/motions, panel open/close
/// steps and touch fling steps before drawing. Calling `configure` beforehand
/// is optional (`BK_render` runs `BK_configure` internally).
///
/// Returns the number of redrawn regions (`Int`): `0` means no region was
/// redrawn (nothing changed when `full` is `false`), not a success/failure
/// flag and not a pixel count.
///
/// Lifetime: the context stores `raster`'s C pointer as its last frame (used
/// by eyedropper color picking) until the next `render` or `Context::free`.
/// Keep that `Raster` unfreed (and reachable) until one of those happens; call
/// `ctx.free()` before `raster.free()`.
///
/// C: `int BK_render(BKContext * ctx, BuiRaster * r, int w, int h, int full)`
pub fn Context::render(
  self : Context,
  raster : Raster,
  width : Int,
  height : Int,
  full? : Bool
) -> Int {
  let full_int = match full {
    Some(true) => 1
    _ => 0
  }
  @bui.render(self.inner, raster.inner, width, height, full_int)
}

///|
/// Tells the context its window size is now `width` x `height` pixels and, when
/// that size differs from the context's current size, lays out the tree and
/// reports geometry changes (`EventKind::Configure` on `"events"` nodes whose
/// rect changed, `View` events for watched views) without drawing into a raster.
///
/// Returns `true` iff `width` or `height` differed from the size last seen by
/// `configure`/`render`. Returns `false` when the size is unchanged — in that
/// case `BK_configure` does no layout work and emits nothing (so `false` here
/// does not mean layout failed or no redraw is pending). Useful before the
/// first draw so handlers rebuilding the tree on `Configure` run before pixels
/// are produced, and for headless hit-testing without a raster. `ctx.render`
/// calls `configure` itself, so calling it separately is optional.
///
/// C: `int BK_configure(BKContext * ctx, int w, int h)`
pub fn Context::configure(self : Context, width : Int, height : Int) -> Bool {
  @bui.configure(self.inner, width, height) != 0
}

///|
/// Returns `true` when the context has pending draw/layout work that a non-full
/// `ctx.render` would process: `layout_dirty` or `full_dirty` set, or one or
/// more dirty rectangles queued (`ctx->layout_dirty || ctx->full_dirty ||
/// ctx->ndirty > 0` in C). Returns `false` when all damage has been rendered.
///
/// Does not include running animations by itself: in a host loop check
/// `ctx.needs_render() || ctx.animating()` so animations keep presenting frames
/// even between individual dirty-rect marks. Does not draw anything itself.
///
/// C: `int BK_needs_render(BKContext * ctx)`
pub fn Context::needs_render(self : Context) -> Bool {
  @bui.needs_render(self.inner) != 0
}

///|
/// Returns `true` while kit-managed animation work still needs frames to be
/// rendered: panel open/close animations (`ctx->nanim > 0`), custom-node frame
/// requests or animated images (`bk_custom_animating`), touch fling deceleration
/// (`bk_touch_animating`), or active global motions when the kit runs their
/// clock (`!BK_anim_host_clock() && BK_anim_active()`).
///
/// While `true`, the host should keep calling `ctx.render(raster, w, h)`
/// paced to its display: `render` is where kit steps panel animation progress,
/// custom `frame` callbacks (due frames), motions and touch flings. Returns
/// `false` when animation work has settled. Does not draw by itself.
///
/// C: `int BK_animating(BKContext * ctx)`
pub fn Context::animating(self : Context) -> Bool {
  @bui.animating(self.inner) != 0
}

// ---- pointer input ---------------------------------------------------------
//
// Coordinates are window pixels. `mods` is a bit mask of `MOD_SHIFT`,
// `MOD_CTRL`, `MOD_ALT` and held-button state bits `MOD_BUTTON1/2/3`; button
// choice for `press`/`release` uses context `next_button` (default left).

///|
/// Injects a primary (left-button, button 1) pointer press at window pixel
/// coordinates `(x, y)` (`BK_press`). `x` and `y` are `Int` pixels from the
/// context window's top-left corner. `mods` is a bitmask of modifier and held
/// button state bits: `MOD_SHIFT` (`1`), `MOD_CTRL` (`2`), `MOD_ALT` (`4`),
/// `MOD_BUTTON1` (`8`), `MOD_BUTTON2` (`16`), `MOD_BUTTON3` (`32`); native kit
/// hosts pass `MOD_BUTTON1` for a left-button press (combine with `|`).
///
/// Button selection note: `BK_press` itself uses `ctx->next_button` (default
/// `1`, left button), NOT `mods & MOD_BUTTON*` — passing `MOD_BUTTON3` in
/// `mods` only sets a modifier bit, it does not turn `press` into a right
/// click. For right-button context menu behavior call `context_menu`, and for
/// raw middle/right button events or extra custom-node buttons use `button`.
///
/// Return value and effects: returns `Bool` (`BK_press != 0`). In current kit
/// C, `in_BK_press` returns `1` on normal paths even over empty or disabled
/// space (because pointer/grab state is updated), so `true` does **not** prove
/// a widget was clicked. It updates hover/pointer position, closes popups on
/// outside click, ends previous text edit, delivers `Press` raw events (to
/// `"events"` nodes) or `Double` on double-click, and routes widget press.
/// Observe `Click`/`Change` through `Host.emit`, and call `release` afterwards
/// to complete a click. Ensure layout has run (`render` or `configure`) first.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let button = Node::new(NodeKind::Button).unwrap()
/// let _ = button.set_str("text", "Click me")
/// button.geom_set_manager(GeomManager::Pack)
/// button.geom_set("fill", 3.0)
/// button.geom_set("expand", 1.0)
/// let _ = root.add(button)
/// let ctx = Context::new(root)
/// let clicks : Array[String] = []
/// ctx.set_host(Some(Host::new(emit=fn(ev : Event) -> Unit {
///   match ev.kind {
///     EventKind::Click => clicks.push(ev.node.kind())
///     _ => ()
///   }
/// })))
/// let raster = Raster::new(160, 60).unwrap()
/// let _ = ctx.render(raster, 160, 60, full=true)
/// let r = button.rect()
/// let cx = r.x + r.w / 2
/// let cy = r.y + r.h / 2
/// let _ = ctx.motion(cx, cy, 0)
/// let _ = ctx.press(cx, cy, MOD_BUTTON1)
/// let _ = ctx.release(cx, cy, MOD_BUTTON1)
/// let _ = ctx.key("", "Tab", 0)
/// let click_count = clicks.length()
/// let _ = click_count
/// let _ = ctx.free()
/// let _ = raster.free()
/// let _ = root.free()
/// ```
///
/// C: `int BK_press(BKContext * ctx, int x, int y, int mods)`
pub fn Context::press(self : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.press(self.inner, x, y, mods) != 0
}

///|
/// Injects a pointer release at window pixel `(x, y)` ending the current press,
/// drag or modal interaction (`BK_release`). `mods` carries current modifier
/// and held-button state bits (`MOD_SHIFT`, `MOD_CTRL`, `MOD_ALT`, and button
/// state bits such as `MOD_BUTTON1` still held); the button number itself
/// comes from the active press (`ctx->press_button` / `next_button`), not from
/// decoding `mods`. Normally pair with `press` passing matching state bits.
///
/// Calls the grabbed widget's `release` handler, emits raw `Release` events
/// to `"events"` nodes on non-cancelled presses (`EventKind::Release`), picks
/// menu items on press-drag-release onto menus, clears `grab` and `dragging`,
/// and returns the OS pointer to press start on continuous drags (via `Host.warp`).
///
/// Returns `true` (`BK_release != 0`; `in_BK_release` returns `1` on normal
/// paths even when no press was active). So `true` is not a reliable indicator
/// that a click was produced — check `EventKind::Click` in `Host.emit` instead.
///
/// C: `int BK_release(BKContext * ctx, int x, int y, int mods)`
pub fn Context::release(self : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.release(self.inner, x, y, mods) != 0
}

///|
/// Injects pointer movement to window pixel `(x, y)` with modifier and held
/// button state in `mods` (`MOD_SHIFT`/`MOD_CTRL`/`MOD_ALT`, plus `MOD_BUTTON1`
/// etc. for buttons currently held while dragging).
///
/// Updates internal `pointer_x`/`pointer_y`, updates `hover()` (emitting
/// `Enter`/`Leave` on `"events"` nodes and invalidating hover changes),
/// drives active drags and modal tools, hides/starts tooltip timers, and
/// updates the desired cursor (invoking `Host.set_cursor` and updating
/// `cursor()` when it changes). Runs inside kit's input scope so value edits
/// are grouped for undo and followed by `View` checks.
///
/// Returns `true` iff something reported changed (`changed != 0` — tooltip
/// hidden, scrollbar alpha/visibility change, hover/widget move/drag handling);
/// moving inside a static widget without hover or drag change can return
/// `false` even though pointer coordinates were updated.
///
/// C: `int BK_motion(BKContext * ctx, int x, int y, int mods)`
pub fn Context::motion(self : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.motion(self.inner, x, y, mods) != 0
}

///|
/// Cancels an in-progress pointer interaction because the host lost the
/// pointer capture, window focus, or gained a system dialog (`BK_cancel`,
/// Blender's `EVT_BUT_CANCEL`). `mods` carries current modifier bits at the
/// time of cancellation (pass `0` if none).
///
/// Effects (`bk_cancel_press` plus touch cancellation): cancels active drag
/// (restoring pre-drag values via widget `cancel` hook), ends modal tools,
/// ends the press at its last pointer position with **no** click and **no**
/// `EventKind::Release` emitted (and even cancels a press that has not moved
/// yet, unlike Escape on some widgets), and cancels every active touch contact
/// (`BK_TOUCH_CANCEL`, dropping their state).
///
/// Returns `true` iff there was an active modal/grab press or an active touch
/// contact to cancel (`pressed || touched`); `false` when idle. Does not emit
/// `Host` events for the cancelled release itself (except effects of widget
/// value restore), and redraw is requested through normal invalidation.
///
/// C: `int BK_cancel(BKContext * ctx, int mods)`
pub fn Context::cancel(self : Context, mods : Int) -> Bool {
  @bui.cancel(self.inner, mods) != 0
}

///|
/// Injects a discrete mouse wheel notch event at window pixel `(x, y)`
/// (`BK_wheel`). `delta` is an `Int` number of wheel notches: positive scrolls
/// up (`1` = one notch up, typical for one physical notch), negative scrolls
/// down (`-1`), `0` has no scroll step. `mods` carries `MOD_SHIFT`/`MOD_CTRL`/
/// `MOD_ALT` modifier bits (plus held button bits if any); Shift+wheel is used
/// for horizontal scrolling in kit.
///
/// Returns `true` (`Bool`) iff the wheel was handled / scrolled something
/// (`BK_wheel != 0`), `false` when nothing took it or nothing could scroll.
/// On `"events"` nodes also emits `EventKind::Wheel` raw events with `a` = notch
/// delta and `b = 0` (pixel `b` comes from `scroll_px`). For fractional
/// trackpad notches use `scroll`; for touch drags/flings use `scroll_px`.
///
/// C: `int BK_wheel(BKContext * ctx, int x, int y, int delta, int mods)`
pub fn Context::wheel(self : Context, x : Int, y : Int, delta : Int, mods : Int) -> Bool {
  @bui.wheel(self.inner, x, y, delta, mods) != 0
}

///|
/// Injects precise (trackpad / tilt-wheel) scrolling in **wheel notches** at
/// window pixel `(x, y)` (`BK_scroll`). `dx` and `dy` are `Double` notch
/// distances converted to C `float` by the wrapper: `dx > 0` means scroll
/// right and `dy > 0` means scroll up (same vertical sign convention as
/// `wheel`'s `delta`). `mods` carries `MOD_SHIFT`/`MOD_CTRL`/`MOD_ALT` bits.
///
/// Routing (`BK_scroll`): on an enabled `Custom` node target (grabbed custom
/// node or node under pointer) non-zero deltas go directly to the custom
/// node's wheel callback with exact fractional `wheel_x`/`wheel_y` (returns
/// `true` when non-zero delta delivered; returns `false` immediately when both
/// `dx` and `dy` are `0` on custom target). On other widgets it is converted to
/// ordinary `wheel` steps: vertical `dy != 0` sends a `±1` notch step (`dy` sign
/// gives direction, magnitude is not multiplied into steps), and horizontal
/// `dx != 0` sends Shift+wheel (`dx > 0` maps to `-1` with `MOD_SHIFT`).
///
/// Returns `true` if any non-zero axis was handled/scrolled (`r != 0`), `false`
/// if both deltas are `0` (non-custom target) or nothing scrolled. Use
/// `scroll_px` when you want exact pixel distances rather than notch steps.
///
/// C: `int BK_scroll(BKContext * ctx, int x, int y, float dx, float dy, int mods)`
pub fn Context::scroll(
  self : Context,
  x : Int,
  y : Int,
  dx : Double,
  dy : Double,
  mods : Int
) -> Bool {
  @bui.scroll(self.inner, x, y, Float::from_double(dx), Float::from_double(dy), mods) != 0
}

///|
/// Injects scrolling by exact pixel displacement at window pixel `(x, y)`
/// (`BK_scroll_px`), intended for touch drags and inertial flings. `dx` and
/// `dy` are `Double` pixel distances **the content moves** (converted to C
/// `float`), so positive `dy` pushes content down (towards smaller scroll
/// offset, finger dragging down) — note this is content displacement rather
/// than `wheel`/`scroll`'s wheel-up positive `dy` convention. `mods` carries
/// `MOD_SHIFT`/`MOD_CTRL`/`MOD_ALT` bits.
///
/// Behavior (`BK_scroll_px`): for scroll containers fractional pixel amounts
/// accumulate to whole pixels so slow drags never lose sub-pixel motion, and
/// scroll position follows exactly. Enabled `Custom` node targets receive the
/// deltas converted to notches (`dx`/`dy` divided by `2 * unit` through
/// `BK_scroll`). Raw `EventKind::Wheel` events carry exact vertical pixel
/// distance in `b` (`ev.b`). Call `scroll_phase` beforehand to tell views
/// whether this is a finger drag (`BK_SCROLL_DRAG` `2`) or fling (`3`).
///
/// Special end signal: when `dx == 0.0` and `dy == 0.0` and `scroll_phase` is
/// `BK_SCROLL_END` (`4`, set via `scroll_phase`), sends one final zero-delta
/// wheel event to the node under `(x, y)` (meaning finger lifted, nothing to
/// scroll) and returns `true` if such a target node exists (`false` otherwise).
/// Otherwise returns `true` iff at least one axis was handled/scrolled.
///
/// C: `int BK_scroll_px(BKContext * ctx, int x, int y, float dx, float dy, int mods)`
pub fn Context::scroll_px(
  self : Context,
  x : Int,
  y : Int,
  dx : Double,
  dy : Double,
  mods : Int
) -> Bool {
  @bui.scroll_px(self.inner, x, y, Float::from_double(dx), Float::from_double(dy), mods) != 0
}

///|
/// Sets the scroll phase stored on the context for subsequent scroll events
/// (`BK_scroll_phase`): tells views how the scrolls that follow originate so
/// they can react (for example stretching a list past its end during a finger
/// drag and settling on lift).
///
/// `phase` values are the C `BK_SCROLL_*` constants (available in `@bui`):
/// - `1` (`@bui.BK_SCROLL_WHEEL`): wheel notch or trackpad (normal scrolling).
/// - `2` (`@bui.BK_SCROLL_DRAG`): a finger is down and moving the content.
/// - `3` (`@bui.BK_SCROLL_FLING`): content coasting after the finger lifted.
/// - `4` (`@bui.BK_SCROLL_END`): finger lifted. Combined with `scroll_px(x, y,
///   0.0, 0.0, mods)` sends one final zero-delta wheel event to the target.
///
/// Any `Int` is stored verbatim (`ctx->scroll_phase = phase`); `Unit` return,
/// emits no event by itself. Phase persists until the next `scroll_phase` call
/// and is included in the C raw wheel `ref` string (3rd field).
///
/// C: `void BK_scroll_phase(BKContext * ctx, int phase)`
pub fn Context::scroll_phase(self : Context, phase : Int) -> Unit {
  @bui.scroll_phase(self.inner, phase)
}

///|
/// Forwards a raw-only mouse button event (`BK_button`), meant for host
/// bindings (like Tk `<Button-2>`/`<ButtonRelease-3>`) and custom-node extra
/// buttons, not standard left-click widget behavior.
///
/// Parameters: `x`, `y` window pixel coordinates (`Int`); `button` is `1` left,
/// `2` middle or `3` right; `release` is `true` for release (`1` passed to C)
/// and `false` for press (`0`); `mods` is modifier/button-state bitmask
/// (`MOD_SHIFT`/`MOD_CTRL`/`MOD_ALT`, button state bits optional — C `BK_button`
/// adds `MOD_BUTTON2`/`MOD_BUTTON3` itself for buttons `2`/`3` on its internal
/// editor paths).
///
/// C behavior: extra buttons during an active custom-node grab go to that
/// custom node (`true`); middle-button press/release on editor button targets
/// (`CLS_BUTTONS`) can drive `in_BK_press`/`in_BK_release` (`true`); otherwise
/// forwards raw `Press`/`Release` to a node under `(x, y)` with `"events"`
/// enabled and returns `true`. Returns `false` only when the fallback finds no
/// `"events"` node under `(x, y)`. Use `press`/`release` for ordinary left
/// button widget clicks.
///
/// C: `int BK_button(BKContext * ctx, int x, int y, int button, int release, int mods)`
pub fn Context::button(
  self : Context,
  x : Int,
  y : Int,
  button : Int,
  release : Bool,
  mods : Int
) -> Bool {
  @bui.button(self.inner, x, y, button, if release { 1 } else { 0 }, mods) != 0
}

///|
/// Forwards one touch-screen contact event (`BK_touch`, Android-style gesture
/// model mapped onto kit widgets). Every finger's sequence uses the same `id`.
///
/// - `id`: `Int` platform contact identifier, unique while that finger is
///   down (reused for matching `move`/`up`/`cancel` events).
/// - `phase`: `Int` touch phase — `0` down (`@bui.BK_TOUCH_DOWN`), `1` move
///   (`@bui.BK_TOUCH_MOVE`), `2` up (`@bui.BK_TOUCH_UP`), `3` cancel
///   (`@bui.BK_TOUCH_CANCEL`). Any other `phase` returns `false` immediately.
/// - `x`, `y`: `Double` window pixel coordinates (converted to C `float`).
///   Ignored for `phase == 3` (cancel has no position of its own — the contact's
///   last position is kept).
/// - `time_ms`: `Double` event timestamp in milliseconds on any monotonic
///   clock (only differences between events matter, used for fling velocity);
///   `time_ms <= 0.0` uses the kit's current clock time (`bk_time() * 1000`).
/// - `mods`: `Int` modifier bits; C masks it with `MOD_SHIFT | MOD_CTRL |
///   MOD_ALT` (button bits and `MOD_FROM_TOUCH` are cleared — the kit adds
///   `MOD_FROM_TOUCH` itself to events it synthesizes from touch).
///
/// Model summary: finger landing on a widget with its own drag (slider, number
/// or text field, scrollbar) acts as pointer immediately (`press`/drag/`release`
/// with `MOD_FROM_TOUCH`); elsewhere lifting in place is a tap (two taps =
/// double click), holding still ~0.5s opens context menu, dragging past slop
/// pixel-scrolls (`scroll_px` with `BK_SCROLL_DRAG`) and flings on lift
/// (`BK_SCROLL_FLING` then `BK_SCROLL_END`, with `animating()` true during
/// fling); second finger cancels the first's drag and enables two-finger
/// pan/pinch/rotate; hover is cleared when fingers lift.
///
/// Returns `true` iff kit reported something changed (`BK_touch != 0`).
/// Returns `false` for out-of-range `phase` or `move`/`up`/`cancel` for an
/// `id` that is not currently tracked (already lifted/cancelled or never
/// tracked). Duplicate `DOWN` on an active `id` cancels the old contact first.
///
/// C: `int BK_touch(BKContext * ctx, int id, int phase, float x, float y, double time_ms, int mods)`
pub fn Context::touch(
  self : Context,
  id : Int,
  phase : Int,
  x : Double,
  y : Double,
  time_ms : Double,
  mods : Int
) -> Bool {
  @bui.touch(
    self.inner,
    id,
    phase,
    Float::from_double(x),
    Float::from_double(y),
    time_ms,
    mods,
  ) != 0
}

///|
/// Injects a trackpad pinch (`BK_magnify`, Blender's `MOUSEZOOM`) about window
/// pixel point `(x, y)` (`Int` window coordinates). `delta` is the scale change
/// since the previous pinch event (`Double` converted to C `float`): `0.1` =
/// `10%` larger, `-0.1` = `10%` smaller. `mods` modifier bitmask — C masks it
/// with `MOD_SHIFT | MOD_CTRL | MOD_ALT`, stripping button bits.
///
/// Delivery (`in_gesture`): ignored (returns `false`) while a modal tool is
/// active or `delta == 0.0`. Otherwise walks from gesture target (grabbed
/// custom node, node under `(x, y)`, or wheel target fallback) and its
/// ancestors: target `"events"` nodes receive `EventKind::Gesture` (`ev.a` =
/// `delta`, `ev.gesture()` gives `kind = 1` (`@bui.BK_GESTURE_MAGNIFY`) and
/// node-relative center), and enabled classes with a `gesture` handler (such
/// as node editor zoom) can consume it and stop propagation. Custom nodes
/// receive magnify callbacks.
///
/// Returns `true` iff delivered to an `"events"` target or consumed by a class
/// gesture handler; `false` for zero `delta`, active modal or unhandled.
///
/// C: `int BK_magnify(BKContext * ctx, int x, int y, float delta, int mods)`
pub fn Context::magnify(self : Context, x : Int, y : Int, delta : Double, mods : Int) -> Bool {
  @bui.magnify(self.inner, x, y, Float::from_double(delta), mods) != 0
}

///|
/// Injects a trackpad rotation gesture (`BK_rotate`, `MOUSEROTATE`) about window
/// pixel point `(x, y)` (`Int` window coordinates). `degrees` is rotation angle
/// delta since the previous rotation event in **degrees** (`Double` -> C
/// `float`), `> 0` counter-clockwise (like `NSEvent.rotation`), `< 0` clockwise.
/// `mods` modifier bits — C masks it with `MOD_SHIFT | MOD_CTRL | MOD_ALT`.
///
/// Same target/routing rules as `magnify`: emits `EventKind::Gesture` on an
/// `"events"` target with `ev.a` = `degrees` and `ev.gesture()` giving
/// `kind = 2` (`@bui.BK_GESTURE_ROTATE`), and offers the gesture to class
/// `gesture` handlers up the ancestor chain until handled. Ignored when
/// `degrees == 0.0` or a modal tool is active.
///
/// Returns `true` iff delivered to an `"events"` target or handled by a
/// widget/class gesture handler, `false` otherwise.
///
/// C: `int BK_rotate(BKContext * ctx, int x, int y, float degrees, int mods)`
pub fn Context::rotate(self : Context, x : Int, y : Int, degrees : Double, mods : Int) -> Bool {
  @bui.rotate(self.inner, x, y, Float::from_double(degrees), mods) != 0
}

///|
/// Requests context-menu behavior at window pixel `(x, y)` (`BK_context_menu`,
/// typically bound to right mouse press). `mods` carries `MOD_SHIFT`/`MOD_CTRL`/
/// `MOD_ALT` (and button state bits if any).
///
/// C sequence (`in_BK_context_menu`): extra button on grabbed custom node first;
/// cancels an active cancellable drag instead of opening a menu; gives editor
/// button targets (`CLS_BUTTONS`) right-button press; otherwise ends active
/// modal tool or active text edit, emits raw `Press` (`Button-3` bindings) on
/// an `"events"` node under the pointer first, closes popups if click is outside
/// them, then searches target and enabled non-popup ancestors for a class
/// `context_items` menu or standard value context menu (copy/paste/reset for
/// value widgets) and opens it with `BK_open_menu` at `(x, y)`. Check
/// `ctx.popup_count()` afterwards to see whether a menu popup is now open.
///
/// Returns `Bool` (`BK_context_menu != 0`), but note C `in_BK_context_menu`
/// returns `1` on virtually all normal paths (including the final "no menu
/// found" return at the end), so `true` is not proof a menu opened — use
/// `popup_count()` or observe `Call` events from menu items.
///
/// C: `int BK_context_menu(BKContext * ctx, int x, int y, int mods)`
pub fn Context::context_menu(self : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.context_menu(self.inner, x, y, mods) != 0
}

// ---- keyboard --------------------------------------------------------------

///|
/// Injects a key press into the kit (`BK_key`). `text` is the typed UTF-8 text
/// to insert (for example `"a"` or `"é"`; pass `""` for non-text keys such as
/// arrows, Return, Escape or function keys). `keysym` is the X11-style keysym
/// name string (`"a"`, `"Return"`, `"Escape"`, `"Tab"`, `"Left"`, `"F1"`, ...;
/// kit's keysym comparisons are ASCII case-insensitive). `mods` is the modifier
/// bitmask (`MOD_SHIFT`, `MOD_CTRL`, `MOD_ALT`, plus button bits which shortcut
/// matching masks off).
///
/// Dispatch order in `in_BK_key` (all synchronous inside this call):
/// 1. Active IME composition can swallow composing keys/Escape (`true`).
/// 2. Raw `Key` event (`EventKind::Key`) emitted to the first focused (or
///    hovered/start) ancestor with `"events"` enabled. If its `Host.emit`
///    handler calls `ctx.key_taken()`, key handling stops here and returns `true`.
/// 3. Active modal tool: consumes key (Escape ends the modal), returns `true`.
/// 4. Escape cancels an active value drag (restoring value), returns `true`.
/// 5. Focused widget (`focus() is Some(_)`): its `key` handler runs, else
///    `undo_key` (Ctrl+Z undo / Ctrl+Shift+Z or Ctrl+Y redo). Bound `Context::bind`
///    shortcuts are **not** checked in this branch (they also lose to popups).
/// 6. Open popups: top popup `key` handler, else Escape closes top popup;
///    other unhandled keys return `false` without checking `bind` shortcuts.
/// 7. Bubbling node `key` handlers from hovered/start node up enabled ancestors.
/// 8. `Context::bind` shortcut table (exact `MOD_SHIFT|MOD_CTRL|MOD_ALT` match,
///    case-insensitive keysym) -> emits `EventKind::Call` with bound token.
/// 9. `undo_key` fallback (Ctrl+Z / Ctrl+Shift+Z / Ctrl+Y).
///
/// Returns `true` iff the kit consumed/handled the key (not merely "key arrived"
/// or "text inserted"); a host can act on keys returning `false` (for example
/// Android Back). Routing depends on `focus()` and `hover()` — call `motion`,
/// click via `press`/`release`, or `focus_node` first to aim keys at a widget.
///
/// C: `int BK_key(BKContext * ctx, const char * text, const char * keysym, int mods)`
pub fn Context::key(self : Context, text : String, keysym : String, mods : Int) -> Bool {
  @bui.key(self.inner, text, keysym, mods) != 0
}

///|
/// Injects a raw-only key release (`BK_key_release`), for host bindings (like
/// Tk `<KeyRelease>`) and custom-node key-up callbacks. Does not insert text,
/// trigger `Context::bind` shortcuts, or run ordinary widget `key` handlers.
///
/// `keysym` is the X11 keysym name string (`"a"`, `"Shift_L"`, `"Control_L"`,
/// ...); `mods` is the modifier bitmask at release time (`Int`). C clears
/// internal `key_held` tracking when `keysym` matches the held key (used by kit
/// repeat logic). Delivery: top popup's `key_up` hook if it handles it; then
/// from `focus()` (or `hover()` when unfocused) up parent chain, a `Custom`
/// node receives custom key-up and its result is returned, else a node with
/// `"events"` emits `EventKind::KeyRelease` (`ev.key()` has `text = ""`,
/// `keysym` set; `ev.a` = `mods`) and returns `true`.
///
/// Returns `true` iff a popup, custom node or `"events"` node took it; `false`
/// when nobody handled the release.
///
/// C: `int BK_key_release(BKContext * ctx, const char * keysym, int mods)`
pub fn Context::key_release(self : Context, keysym : String, mods : Int) -> Bool {
  @bui.key_release(self.inner, keysym, mods) != 0
}

///|
/// Marks the current raw `Key` event as consumed by the host (`BK_key_taken`).
///
/// Call synchronously from inside `Host.emit` while handling `EventKind::Key`
/// (which `Context::key` emits to `"events"` nodes before widgets and
/// `bind` shortcuts). Sets `ctx->key_taken = 1`; `Context::key` then clears
/// the flag, skips modal handling, Escape drag cancel, widget `key` handlers,
/// popup keys, bubbling node keys, `Context::bind` shortcuts and `undo_key`,
/// and returns `true` to its caller.
///
/// Also use inside custom `EventKind::Key` host handlers when implementing
/// app-wide hotkeys with `ShortcutMap` (`match_key` -> handle -> `key_taken()`),
/// which works even while a text input has focus (unlike `Context::bind`).
/// Calling outside a `Key` emission has no lasting effect on future keys
/// because `in_BK_key` resets `key_taken` to `0` at the start of every press.
///
/// C: `void BK_key_taken(BKContext * ctx)`
pub fn Context::key_taken(self : Context) -> Unit {
  @bui.key_taken(self.inner)
}

// ---- focus, hover, introspection -------------------------------------------

///|
/// Returns a **borrowed** handle to the node currently under the pointer as
/// last tracked by hover (`ctx->hover`, `BK_hover`), or `None` when nothing is
/// hovered (e.g. pointer outside all widgets, popup transition, or after touch
/// contacts all lifted).
///
/// Updated by `motion`, `press`/`release` hover updates and touch logic; never
/// changed by `hit_at` (which is a pure positional query) or `set_pointer`
/// (which only updates pointer coordinates). The returned handle is borrowed
/// (`free()` returns `false`) and valid only while that C node is alive.
///
/// C: `BKNode * BK_hover(BKContext * ctx)`
pub fn Context::hover(self : Context) -> Node? {
  match @bui.hover(self.inner) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// Returns a **borrowed** handle to the widget that currently has keyboard
/// focus / active text editing (`ctx->focus`, `BK_focus`), or `None` when no
/// widget has keyboard focus.
///
/// Focus is set by clicking a focusable widget or by `focus_node`, and ended
/// by Escape, Return confirmation (`TE_CONFIRM`), clicking another target,
/// or `focus_node(None)`. This matters for keyboard routing in `key`:
/// when `focus()` is `Some`, `key` routes to that widget's key handler (or
/// undo) and skips `Context::bind` shortcuts and popups. The returned handle
/// is borrowed (`free()` returns `false`); use `focus_node` to change focus.
///
/// C: `BKNode * BK_focus(BKContext * ctx)`
pub fn Context::focus(self : Context) -> Node? {
  match @bui.focus(self.inner) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// Gives a text-editing node keyboard focus as if clicked (`Some(node)`), or
/// ends the current text edit (`None`) via `BK_focus_node`.
///
/// Exact C behavior (`BK_focus_node`):
/// - `None`: if `ctx->focus` is non-NULL, calls `bk_end_edit(ctx, true)` —
///   commits/applies the current edit (not Escape-style cancel) and clears
///   focus. When nothing is focused it does nothing.
/// - `Some(n)`: ignored when `n` is already `ctx->focus` or `n` is disabled
///   (`NODE_ENABLED` false). Starts editing on `"text"`, `"search"` and
///   `"number"` nodes via the class `activate` hook, and focuses `"textarea"`
///   nodes directly (ending any previous edit first). **Other node classes
///   are ignored** (passing a button or slider here does nothing).
///
/// Pass a node belonging to this context (and keep it alive); `node` is not
/// borrowed or retained by this wrapper call itself beyond kit's normal focus
/// handling. Returns `Unit` — inspect `focus()` afterwards to see the result.
///
/// C: `void BK_focus_node(BKContext * ctx, BKNode * n)`
pub fn Context::focus_node(self : Context, node : Node?) -> Unit {
  match node {
    Some(n) => @bui.focus_node(self.inner, Some(n.inner))
    None => @bui.focus_node(self.inner, None)
  }
}

///|
/// Returns a **borrowed** handle to the interactive node under window pixel
/// coordinates `(x, y)` (`BK_hit_at`: checks top popup first, then the header
/// bar, then the root tree, using kit's mouse-over widget hit test), or `None`
/// when `(x, y)` is over nothing hit-testable or outside the tree.
///
/// Pure introspection: does **not** move the OS pointer, update `hover()` or
/// `pointer_x/y`, change `focus()` or emit input events (use `motion`/`press`
/// to inject real input). Hit tests use current laid-out rectangles, so call
/// `ctx.configure(width, height)` or `ctx.render(...)` after creating or
/// changing geometry before expecting up-to-date hits. The returned `Node`
/// is borrowed (`free()` returns `false`) and only valid while that C node lives.
///
/// C: `BKNode * BK_hit_at(BKContext * ctx, int x, int y)`
pub fn Context::hit_at(self : Context, x : Int, y : Int) -> Node? {
  match @bui.hit_at(self.inner, x, y) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// Returns the `Cursor` shape the kit wants at the current pointer state
/// (`BK_cursor` converted with `Cursor::from_int`): `Arrow` (`0`), `HResize`
/// (`1`), `VResize` (`2`), `IBeam` (`3`), `Crosshair` (`4`), `Hand` (`5`),
/// `Move` (`6`), `Hidden` (`7`), `ResizeNESW` (`8`), `ResizeNWSE` (`9`),
/// `NotAllowed` (`10`), `Wait` (`11`) or `Progress` (`12`); unrecognized raw
/// codes map to `Arrow`.
///
/// Reflects the context's stored `ctx->cursor`, recomputed from modal tool,
/// active drag grab, or hovered widget (`cursor` property override and class
/// cursor) on pointer/modal updates. When the shape changes during those
/// updates, kit also calls `Host.set_cursor`; applying an OS cursor is always
/// the host's job (this method only reads state and never calls OS APIs).
///
/// C: `int BK_cursor(BKContext * ctx)`
pub fn Context::cursor(self : Context) -> Cursor {
  Cursor::from_int(@bui.cursor(self.inner))
}

///|
/// Returns `true` iff a modal tool/operator is currently active on this
/// context (`ctx->modal != NULL`, `BK_modal_active`), e.g. an eyedropper or
/// modal interactive tool started by kit widgets or `bk_begin_modal`.
///
/// Modal tools are separate from menu/dropdown popups (`popup_count()` /
/// `close_popups()`): while a modal is active, `motion` routes to the modal
/// node, `key` routes keys to the modal (Escape ends it) and `magnify`/`rotate`
/// are ignored. `Context::cancel` also ends an active modal. Pure read.
///
/// C: `int BK_modal_active(BKContext * ctx)`
pub fn Context::modal_active(self : Context) -> Bool {
  @bui.modal_active(self.inner) != 0
}

///|
/// Returns `true` iff a tooltip is currently shown on this context
/// (`ctx->tip_shown != 0`, `BK_tooltip_visible`).
///
/// Tooltip lifecycle in C: hovering an enabled widget with tooltip text arms
/// a timer via `Host.schedule` (`ctx->tip_serial`); when the host calls
/// `ctx.timer(timer)` after the delay and the pointer is still over the same
/// node without an active grab, the kit shows the tooltip (`tip_shown = 1`)
/// and marks its rect dirty. Motion, press, wheel or opening popups hide it.
/// Pure read-only query (useful for headless tests and custom host overlays);
/// tooltip drawing itself happens in `ctx.render`.
///
/// C: `int BK_tooltip_visible(BKContext * ctx)`
pub fn Context::tooltip_visible(self : Context) -> Bool {
  @bui.tooltip_visible(self.inner) != 0
}

// ---- shortcuts, undo, clipboard, misc --------------------------------------

///|
/// Binds a keyboard shortcut `combo` to an integer `token` on this context
/// (`BK_bind`). When the shortcut triggers, kit synchronously emits a
/// `EventKind::Call` event during `ctx.key(...)` carrying
/// `EventRef::Token(token)` (`ev.token()` returns `Some(token)`, including
/// negative `Int` tokens), `a = 0.0`, `b = 0.0`. Because C passes a NULL `node`
/// for shortcut calls, `ev.node` wraps no C node (`ev.node.kind()` is `""`,
/// `ev.node.free()` is `false`) — handle by `token`, not by `ev.node`.
///
/// Combo strings are normalized with `shortcut_normalize` before reaching C
/// (case-insensitive modifier names such as `"Ctrl+S"`, trimmed spaces, fixed
/// modifier order `ctrl+shift+alt`, key aliases like `"enter"` -> `"Return"` or
/// `"ctrl+enter"` -> `"ctrl+Return"`); invalid or unsupported combos (for
/// example `"meta+s"`, which kit's C modifier mask cannot match, bare `"ctrl"`
/// or `""`) are silently ignored (`None` from `shortcut_normalize`) rather
/// than binding a bare letter key. Canonical combos such as `"ctrl+n"` or
/// `"Escape"` pass through unchanged. Matching in C requires exact modifier
/// equality on `MOD_SHIFT | MOD_CTRL | MOD_ALT` (`"ctrl+s"` does not fire when
/// Shift is also held) and ASCII case-insensitive keysym equality.
///
/// Important kit C dispatch rules (`kit_core.c` `in_BK_key`):
/// - Bound shortcuts are checked **after** raw `"events"` `Key` handlers, IME,
///   modals, focused widget key handling, open popups and bubbling node key
///   handlers. When a widget has keyboard focus (`ctx.focus() is Some(_)`) or
///   popups are open (`popup_count() > 0`), kit returns from those branches
///   **without checking bound shortcuts at all** (focus branch only tries
///   widget `key` then Ctrl+Z/Ctrl+Y undo/redo).
/// - For app-wide shortcuts that must also fire while typing in text inputs,
///   handle `EventKind::Key` from a raw `"events"` node host callback (runs
///   before the focus branch) or a custom node's key handler, match with
///   `ShortcutMap::match_key`, and call `ctx.key_taken()` when consumed.
/// - The C table is append-only (max `BK_MAX_KEYS` = 64 entries; extra calls
///   beyond 64 are silently dropped) and first match in registration order
///   wins — re-binding the same normalized combo on the same context appends
///   an unreachable entry and keeps the old token effective; there is no
///   unbind. For runtime-remappable user hotkeys use `ShortcutMap` (`bind`
///   replaces in place, `unbind`, `match_key`, no fixed 64-entry cap).
///
/// Returns `Unit`: there is no success flag from C `BK_bind` — check
/// `shortcut_normalize(combo) is Some(_)` first if you need to validate user
/// input before binding.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let ctx = Context::new(root)
/// let tokens : Array[Int] = []
/// ctx.set_host(Some(Host::new(emit=fn(ev : Event) -> Unit {
///   match ev.kind {
///     EventKind::Call => {
///       match ev.token() {
///         Some(t) => tokens.push(t)
///         None => ()
///       }
///     }
///     _ => ()
///   }
/// })))
/// ctx.bind("Ctrl+S", 100)
/// ctx.bind("ctrl+s", 200)
/// let _ = ctx.key("", "s", MOD_CTRL)
/// let first_token = if tokens.length() > 0 { tokens[0] } else { -1 }
/// let _ = first_token
/// ctx.set_host(None)
/// let _ = ctx.free()
/// let _ = root.free()
/// ```
///
/// C: `void BK_bind(BKContext * ctx, const char * combo, void * ref)`
pub fn Context::bind(self : Context, combo : String, token : Int) -> Unit {
  match shortcut_normalize(combo) {
    Some(c) => @bui.bind(self.inner, c, token.to_uint64())
    None => ()
  }
}

///|
/// Undoes the most recent UI edit interaction group (`BK_undo`, Blender-style
/// Ctrl+Z over kit widget value/text edits). All consecutive undo records
/// sharing the top record's `interaction` group id are restored together and
/// applied back to their nodes, returning `true` (`1`); returns `false` (`0`)
/// without side effects when the undo stack is empty (`undo_pos == 0`).
///
/// What gets recorded: `bk_undo_record` only records edits made **inside kit
/// input handling** (`ctx->in_input > 0`, i.e. during `press`, `motion`,
/// `release`, `key`, `button`, `wheel`/`scroll` — these entry points run inside
/// C `INPUT_ENTRY`), and skips records made while already in undo or inside
/// popup internals. Programmatic `set_value` or `set_num` called outside an
/// input event is therefore **not** pushed onto the undo stack. Typing bursts
/// on one node coalesce into one interaction group. `Context::key` also invokes
/// `undo` automatically for Ctrl+Z.
///
/// C: `int BK_undo(BKContext * ctx)`
pub fn Context::undo(self : Context) -> Bool {
  @bui.undo(self.inner) != 0
}

///|
/// Redoes the next previously undone UI edit interaction group (`BK_redo`):
/// applies all redo entries sharing that entry's `interaction` group id and
/// advances the undo cursor. Returns `true` (`1`) iff there was at least one
/// redo record (`undo_pos < nundo`), or `false` (`0`) when there is nothing
/// to redo (no stack change then).
///
/// `Context::key` invokes `redo` automatically for Ctrl+Shift+Z (and Ctrl+Y).
/// Uses the same input-recorded stack as `undo`; making a fresh edit records
/// new undo entries and discards unreachable redo tail on next record.
///
/// C: `int BK_redo(BKContext * ctx)`
pub fn Context::redo(self : Context) -> Bool {
  @bui.redo(self.inner) != 0
}

///|
/// Returns `(undo_depth, redo_depth)` (`(Int, Int)`), reading C `BK_undo_depth`:
/// first element is `ctx->undo_pos` (number of stored undo records at or before
/// the current cursor) and second is `ctx->nundo - ctx->undo_pos` (number of
/// stored redo records above the cursor). Both are `>= 0`; fresh contexts
/// start at `(0, 0)`.
///
/// Counts are individual stored records, not necessarily calls to `undo()`:
/// one `undo()`/`redo()` applies every consecutive record belonging to the
/// same `interaction` group (so `undo_depth().0` can drop by more than 1 in a
/// single `undo()`). O(1) read-only query; does not modify the stack.
///
/// C: `int BK_undo_depth(BKContext * ctx, int * r_redo)`
pub fn Context::undo_depth(self : Context) -> (Int, Int) {
  let redo : FixedArray[Int] = [0]
  let undo = @bui.undo_depth(self.inner, redo)
  (undo, redo[0])
}

///|
/// Reads clipboard UTF-8 text for pasting (`BK_clipboard_get`), returning
/// `Some(text)` on success or `None` if C returned NULL / context handle is
/// invalid or freed.
///
/// Source order in C (`bk_clipboard_get`): if `Host.clipboard_get` is installed
/// and returns non-NULL (`Some` from the host callback), that text is used;
/// otherwise kit falls back to its internal process-wide clipboard buffer
/// (`g_clipboard`, initialized to `""` when never written). So for a live
/// context `clipboard_get()` normally returns `Some(...)` even when nothing
/// was ever copied (`Some("")`), and a host callback returning `None` does
/// **not** make this return `None` — it triggers the internal fallback.
/// C's temporary `malloc`'d string is freed by the wrapper after copying to
/// a MoonBit `String`, so the result is independent of C memory.
///
/// C: `char * BK_clipboard_get(BKContext * ctx)`
pub fn Context::clipboard_get(self : Context) -> String? {
  @bui.clipboard_get(self.inner)
}

///|
/// Copies UTF-8 `text` to the clipboard (`BK_clipboard_set`): updates the kit's
/// internal process-wide fallback clipboard buffer and, if `Host.clipboard_set`
/// is installed, calls that handler with `text` so the host can write the OS
/// clipboard. Called internally by kit copy/cut and value context-menu copy.
///
/// `text` is passed through as UTF-8 C string during the call and copied by
/// kit for its internal buffer (caller retains no C allocation). Emits no
/// `Event` and returns `Unit`.
///
/// C: `void BK_clipboard_set(BKContext * ctx, const char * text)`
pub fn Context::clipboard_set(self : Context, text : String) -> Unit {
  @bui.clipboard_set(self.inner, text)
}

///|
/// Closes **all** open popups in this context's popup stack (menus, dropdown
/// lists, popovers, color pickers — `BK_close_popups` -> `bk_close_popups_after`
/// with NULL, closing every level down to none).
///
/// Per popup closed (topmost first): removes it from `ctx->popups` (`npopups`
/// reaches `0`), invalidates its rect and its owner's rect, forgets context
/// references into the popup subtree (hover/focus/grab, animations, undo
/// records) and releases the popup via `free_popup`. Exception: a popover
/// panel's body belongs to its owner and is re-attached back to the owner
/// rather than freed. Requests a host redraw through `Host.request`, and does
/// not set `layout_dirty` (C explicitly leaves layout flag unchanged).
///
/// Does **not** close modal tools (`ctx->modal` — use `cancel()` or Escape via
/// `key`) and emits no `Close` event of its own. Any borrowed handles from
/// `popup()`/`popup_owner()` obtained before closing must not be used after
/// their popup was freed.
///
/// C: `void BK_close_popups(BKContext * ctx)`
pub fn Context::close_popups(self : Context) -> Unit {
  @bui.close_popups(self.inner)
}

///|
/// Stores `(x, y)` (window pixels, `Int`) into the context's cached pointer
/// coordinates `ctx->pointer_x`/`ctx->pointer_y` **without** dispatching a
/// pointer event (`BK_set_pointer` is just those two integer assignments).
///
/// Does not hit-test, change `hover()`, start drags, hide/show tooltips,
/// update cursor shape, emit events or move the OS cursor. Useful after an
/// external/programmatic OS pointer warp when you want subsequent `key` or
/// tooltip position queries to see the new pointer position without running
/// hover/drag motion logic; use `motion` instead when you want normal hover
/// and widget move processing. `Unit` return.
///
/// C: `void BK_set_pointer(BKContext * ctx, int x, int y)`
pub fn Context::set_pointer(self : Context, x : Int, y : Int) -> Unit {
  @bui.set_pointer(self.inner, x, y)
}

///|
/// Delivers a timer notification to the kit (`BK_timer`). Pass the exact
/// `timer` integer id that kit gave you in `Host.schedule(ms, timer)` (and call
/// on the context's thread once that delay has elapsed).
///
/// Two timer uses in C `BK_timer`:
/// - `timer == -1` (`BK_TIMER_CUSTOM`): runs `bk_custom_timer(ctx)` to wake
///   due custom-node frame timers / image frames (arranged by kit's custom
///   timer arming during render/wake).
/// - Any other `timer`: treated as a tooltip serial. Shows the pending tooltip
///   only if `timer == ctx->tip_serial` and `tip_node` is non-NULL and still
///   `hover()`ed with no grab active and tooltip not already shown — otherwise
///   does nothing (stale timers after pointer moved are safe no-ops).
///
/// Does not re-arm itself: if kit still needs future timeouts it requests new
/// `schedule` calls via its normal arming paths during `render`/wake. `Unit`.
///
/// C: `void BK_timer(BKContext * ctx, int timer)`
pub fn Context::timer(self : Context, timer : Int) -> Unit {
  @bui.timer(self.inner, timer)
}

///|
/// Returns the number of currently open popup layers on this context
/// (`ctx->npopups`, `Int >= 0`): `0` when no menu, dropdown popup, popover or
/// color picker popup is open.
///
/// Popups are stacked bottom-to-top in open order: valid indices for `popup`
/// and `popup_owner` are `0 ..< popup_count()` with `0` the outermost/first
/// opened popup and `popup_count() - 1` the topmost active popup. Pure O(1)
/// read; pair with `close_popups()` (closes all) or `modal_active()` (different
/// mechanism, not counted in `popup_count()`).
///
/// C: `int BK_popup_count(BKContext * ctx)`
pub fn Context::popup_count(self : Context) -> Int {
  @bui.popup_count(self.inner)
}

///|
/// Returns a **borrowed** handle to the open popup node at stack position
/// `index` (`BK_popup`, `0` = bottom/first opened, `popup_count() - 1` =
/// topmost), or `None` when `index < 0` or `index >= popup_count()`.
///
/// The returned `Node` is borrowed (`free()` returns `false`) and owned/managed
/// by the kit: popups are freed when closed (`close_popups`, opening another
/// menu chain, outside press, Escape, `ctx.free()`). Never use a previously
/// obtained popup handle after an input event or close call that might have
/// closed and freed that popup.
///
/// C: `BKNode * BK_popup(BKContext * ctx, int i)`
pub fn Context::popup(self : Context, index : Int) -> Node? {
  match @bui.popup(self.inner, index) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// Returns a **borrowed** handle to the owner node of open popup `index`
/// (`BK_popup_owner` returns `ctx->popups[i]->parent`, which kit sets when
/// opening a popup to the explicit owner if non-NULL, else the context root,
/// or for nested popups an enclosing parent popup), or `None` when `index` is
/// out of range (`< 0` or `>= popup_count()`) or the popup has no parent.
///
/// Useful to find which widget a dropdown/menu/picker popup belongs to (e.g.
/// to update the widget or dismiss its popup). Same borrowed lifetime rules
/// as `popup()`: `.free()` returns `false` and the handle becomes dangling as
/// soon as the underlying node is freed/closed.
///
/// C: `BKNode * BK_popup_owner(BKContext * ctx, int i)`
pub fn Context::popup_owner(self : Context, index : Int) -> Node? {
  match @bui.popup_owner(self.inner, index) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

// ---- input methods ---------------------------------------------------------

///|
/// Returns the raw C `BKHost.data` pointer value as a `UInt64`
/// (`BK_context_host_data`, cast from pointer to integer; `0UL` for NULL).
///
/// Depends on which host is installed on the context:
/// - After `ctx.set_host(Some(h))` through `@kit`, the `@bui` bridge installs
///   its C trampolines with `BKHost.data` set to a non-zero context handle-id
///   token (used internally to find closures in the MoonBit `host_registry`).
///   Do not treat that token as a MoonBit object pointer or dereference it.
/// - After `ctx.set_host(None)`, C `BKHost` is zeroed so `host_data()` returns
///   `0UL`.
/// - On a context owned/attached to a native `Window`, the native C window
///   installs its own `BKHost` and replaces `data` with its window pointer
///   (a C `BKWindow*`), so `host_data()` is that raw pointer integer while
///   attached and restored to the previous host's `data` on window free.
///
/// Kit-level user code normally does not need this: prefer capturing your own
/// state in `Host` closures or `set_user`/`user` for an integer tag. Pure read.
///
/// C: `void * BK_context_host_data(BKContext * ctx)`
pub fn Context::host_data(self : Context) -> UInt64 {
  @bui.context_host_data(self.inner)
}

///|
/// Sets a fixed top bar node drawn above the root content (`Some(header)`) or
/// removes the current top bar (`None`) via `BK_context_set_header`.
///
/// C stores `ctx->header = header` and sets `header->ctx_root = ctx` (so
/// `header.context()` finds this context even though `header` is **not** added
/// to `root`'s children and `header.parent()` is unchanged — normally `None`).
/// Any previously set header gets its `ctx_root` cleared to NULL and is left
/// unfreed. Marks `ctx->layout_dirty = true` so the next `render` or
/// size-changing `configure` reserves `header`'s natural height above root and
/// lays out root below it (root's origin moves down by header height). Header
/// pixels and input are handled inside context layout/draw/input (header hit
/// tested after popups in `hit_at`).
///
/// Ownership and teardown: the context only borrows `header`; `ctx.free()`
/// clears `header->ctx_root` without freeing `header`, and removing with
/// `None` also does not free it — caller still owns and frees `header` itself.
/// You may detach explicitly with `ctx.set_header(None)` (or `ctx.free()`)
/// before `header.free()`, or simply call `header.free()` (or `@kit`
/// `Node::free`) while it is still attached: `@kit` `Node::free` calls
/// `@bui.node_free`, which safely detaches an attached header first (clears
/// `ctx->header` and `header->ctx_root` without clobbering `ctx->root`) before
/// freeing it. Keep `header` alive while installed. `Unit` return.
///
/// C: `void BK_context_set_header(BKContext * ctx, BKNode * header)`
pub fn Context::set_header(self : Context, header : Node?) -> Unit {
  match header {
    Some(h) => @bui.context_set_header(self.inner, Some(h.inner))
    None => @bui.context_set_header(self.inner, None)
  }
}

///|
/// Returns `true` while an IME composition is currently in progress on the
/// focused editing node (`BK_ime_composing`), `false` otherwise.
///
/// True after `ime_event` with `@bui.BK_IME_COMPOSITION_START` (or composing
/// state set) until a composition end clears it. While true, kit itself routes
/// composing keys and Escape to the IME composition rather than normal widget
/// shortcuts (`bk_ime_swallow_key` inside `Context::key`), and hosts should
/// avoid treating key events as global shortcuts or triggering app hotkeys
/// from them. Pure read-only state query.
///
/// C: `int BK_ime_composing(BKContext * ctx)`
pub fn Context::ime_composing(self : Context) -> Bool {
  @bui.ime_composing(self.inner) != 0
}

///|
/// Snapshot of the input method state the host should apply to its platform
/// IME (C `BKImeState`), returned as the first element of `Context::ime_state()`.
///
/// Intended host loop (per `BUI_kit.h` IME section): forward platform
/// composition events with `ctx.ime_event`, render (`ctx.render`), then read
/// `let (st, changed) = ctx.ime_state()` and — when `changed` is `true` — apply
/// `st.enabled` (turn IME on/off), `st.restart` (end composition then start a
/// fresh composition on the platform) and candidate position `st.x`/`st.y`.
/// The IME is only enabled while a text field or textarea is being edited, so
/// CJK input sources leave letter shortcuts working in non-text UI.
pub(all) struct ImeState {
  /// A field takes text: the IME should be on (`true`), or turned off (`false`)
  /// so plain letter keys act as shortcuts instead of going to IME. Derived in
  /// C from whether focused node has IME composition state.
  enabled : Bool
  /// Another field began being edited (`f != ctx->ime.node` at `ime_state`
  /// time): end any in-progress composition on the platform IME, then begin a
  /// new one. Computed fresh per `ime_state` call, so it is `true` once on
  /// focus change and `false` on a subsequent `ime_state` call with focus
  /// unchanged.
  restart : Bool
  /// Composition/candidate window top-left x in **window pixels** (`Int`).
  /// From rendered candidate caret position once computed, else field's `x`
  /// before first draw. Convert to screen coordinates for OS candidate APIs
  /// that expect screen space.
  x : Int
  /// Composition/candidate window top-left y in **window pixels** (`Int`).
  /// From candidate caret rect once computed, else `field.y + field.h + 1`
  /// (just below the field) before first draw.
  y : Int
}

///|
/// One platform IME composition event forwarded to `Context::ime_event`
/// (C `BKImeEvent`), or built with `ImeEvent::new`. Carries both possible
/// payload strings (`result` and `composite`) plus caret/clause byte offsets
/// into UTF-8 `composite` (`-1` means none).
///
/// Offsets are **UTF-8 byte offsets**, not MoonBit character indices: for
/// ASCII text they match character indices, for multi-byte characters count
/// bytes. The kit copies strings during `ime_event`, so `ImeEvent` values are
/// plain value structs safe to create and reuse freely.
pub(all) struct ImeEvent {
  /// Text the IME committed in this event (`""` = none). UTF-8 text inserted
  /// as typed input on `BK_IME_COMPOSITION` when non-empty; ignored on START
  /// and END events in C (send commits on `BK_IME_COMPOSITION`).
  result : String
  /// Text still being composed / preedit string (`""` = none or empty preedit).
  /// Drawn underlined at the caret by the kit while composition is active.
  composite : String
  /// The IME's caret position as a byte offset within `composite` (`-1` = none
  /// or no caret offset supplied). `Int` value in bytes.
  cursor_pos : Int
  /// Start byte offset in `composite` of the clause being converted
  /// (`-1` = none/no clause selection).
  sel_start : Int
  /// End byte offset in `composite` of the clause being converted
  /// (`-1` = none/no clause selection).
  sel_end : Int
}

///|
/// Builds an `ImeEvent` value for `Context::ime_event` from optional named
/// arguments. Defaults: `result` = `""`, `composite` = `""`, and byte offsets
/// `cursor_pos`, `sel_start`, `sel_end` = `-1` (none).
///
/// Pure struct builder (`unwrap_or` on each optional field) — performs no FFI,
/// touches no `Context` and imposes no runtime range checks on offsets. Pass
/// offsets as UTF-8 byte offsets into `composite` (or leave `-1` when absent).
/// Typical commit-only call: `ImeEvent::new(result="hello")` with `composite`
/// left `""`; preedit-only update: `ImeEvent::new(composite="draft")`.
pub fn ImeEvent::new(
  result? : String,
  composite? : String,
  cursor_pos? : Int,
  sel_start? : Int,
  sel_end? : Int
) -> ImeEvent {
  {
    result: result.unwrap_or(""),
    composite: composite.unwrap_or(""),
    cursor_pos: cursor_pos.unwrap_or(-1),
    sel_start: sel_start.unwrap_or(-1),
    sel_end: sel_end.unwrap_or(-1),
  }
}

///|
/// Forwards one platform IME composition event to the kit (`BK_ime_event`).
/// `type_` (`Int`, C parameter `type`) must be one of:
/// - `@bui.BK_IME_COMPOSITION_START` (`0`): begins composition; C sets
///   composing flag, clears preedit fields (ignores `ev` payload) and deletes
///   the current selection in the focused edit field or textarea.
/// - `@bui.BK_IME_COMPOSITION` (`1`): updates composition/preedit fields from
///   `ev` (`composite`, `cursor_pos`, `sel_start`, `sel_end`). Additionally,
///   if `ev.result` is non-empty it inserts `result` as typed text via
///   `BK_key(ctx, result, "", 0)` (so undo and `Change` notifications happen
///   like typed characters) and then restores previous composing flag.
/// - `@bui.BK_IME_COMPOSITION_END` (`2`): ends composition and resets preedit
///   fields to empty. **C ignores `ev.result` on END** — to commit text, send
///   `result` in a `@bui.BK_IME_COMPOSITION` event before `END` (or use `key`
///   for plain committed input), not only in `COMPOSITION_END`.
///
/// All three valid cases mark the focused node dirty (`bk_invalidate`) so the
/// next `render` draws underlined preedit / committed text. Returns `true`
/// (`1`) only when `type_` is one of `0`, `1`, `2` **and** `ctx->focus` is an
/// IME-capable editing node (`bk_ime_comp` non-NULL). Returns `false` (`0`)
/// immediately without side effects if no editable text node is focused or
/// for any other `type_` integer.
///
/// Wrapper mechanics: copies the three integer offsets into a temporary
/// `@bui.ImeEvent` and passes `ev.result`/`ev.composite` UTF-8 strings via
/// `@bui.ime_event_strings`, which keeps C string pointers valid for the
/// duration of the C call (C copies what it keeps). After calling, check
/// `ctx.ime_state()` after render to update OS IME state/position.
///
/// C: `int BK_ime_event(BKContext * ctx, int type, const BKImeEvent * e)`
pub fn Context::ime_event(self : Context, type_ : Int, ev : ImeEvent) -> Bool {
  let e = @bui.ImeEvent::new()
  e.set_cursor_pos(ev.cursor_pos)
  e.set_sel_start(ev.sel_start)
  e.set_sel_end(ev.sel_end)
  @bui.ime_event_strings(self.inner, type_, e, ev.result, ev.composite) != 0
}

///|
/// Reads the `ImeState` the host should currently apply to its platform IME
/// and whether the host needs to update anything (`BK_ime_state`).
///
/// Returns `(state, changed)`:
/// - `state` is an `ImeState` filled with current `enabled`, `restart`,
///   `x` and `y` (window pixels; see field docs for exact sources/fallbacks).
/// - `changed` is `true` iff `state.enabled` differs from the previous call's
///   `enabled`, OR `state.restart` is `true` (focused IME node changed since
///   last call), OR `state.x` or `state.y` differs from the previous call's
///   position. In C: `s.enabled != ctx->ime.enabled || s.restart || s.x !=
///   ctx->ime.x || s.y != ctx->ime.y`.
///
/// This method **mutates the context's remembered last-reported IME snapshot**
/// (`ctx->ime.enabled`, `ctx->ime.node`, `ctx->ime.x`, `ctx->ime.y` are updated
/// to `state`) even though its signature has no `mut` on `Context`: therefore
/// calling `ime_state()` a second time without intervening focus/render/caret
/// changes returns `(state, false)` and with `restart == false` on that second
/// call. Call after `ctx.render` and apply `state` to platform IME only when
/// `changed` is `true`.
///
/// C: `int BK_ime_state(BKContext * ctx, BKImeState * state)`
pub fn Context::ime_state(self : Context) -> (ImeState, Bool) {
  let st = @bui.ImeState::new()
  let changed = @bui.ime_state(self.inner, st) != 0
  (
    {
      enabled: st.get_enabled() != 0,
      restart: st.get_restart() != 0,
      x: st.get_x(),
      y: st.get_y(),
    },
    changed,
  )
}
