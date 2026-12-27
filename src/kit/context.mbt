// Context: input injection, rendering, focus, undo, clipboard
// (C: BK_context_*, BK_render, BK_configure, BK_needs_render, BK_animating,
//  BK_press/release/motion/cancel/wheel/scroll/scroll_px/scroll_phase,
//  BK_key/key_release/key_taken/button/touch/magnify/rotate/context_menu,
//  BK_focus/focus_node/hover/hit_at/cursor, BK_bind, BK_undo/redo/undo_depth,
//  BK_clipboard_get/set, BK_close_popups, BK_set_pointer, BK_timer,
//  BK_ime_state/ime_composing, BK_popup/popup_count/popup_owner).

///|
/// A kit context: owns the input state, layout, focus and damage tracking of
/// one node tree. Create it with `Context::new(root)`; the root node stays
/// owned by the caller (`ctx.free()` then `root.free()`).
///
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let ctx = Context::new(root)
/// let raster = Raster::new(320, 120).unwrap()
/// let _ = ctx.render(raster, 320, 120, full=true)
/// ```
pub struct Context {
  priv inner : @bui.Context
  priv owned : Bool
}



///|
/// The underlying `@bui` handle (escape hatch).
pub fn Context::raw(self : Context) -> @bui.Context {
  self.inner
}

///|
/// C: `BKContext * BK_context_new(BKNode * root)`
///
/// Creates a context for `root`. The context borrows `root`: free the
/// context first, then the node.
pub fn Context::new(root : Node) -> Context {
  match @bui.context_new(root.inner) {
    Some(inner) => { inner, owned: true }
    None => abort("Context::new: BK_context_new returned NULL")
  }
}

///|
/// C: `void BK_context_free(BKContext * ctx)`
///
/// Frees an owned context (forget the host callbacks first). A borrowed
/// handle is a no-op returning `false`.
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
/// C: `BKNode * BK_context_root(BKContext * ctx)`
///
/// The context's root node (borrowed).
pub fn Context::root(self : Context) -> Node? {
  match @bui.context_root(self.inner) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// C: `void BK_context_set_host(BKContext * ctx, const BKHost * host)`
///
/// Installs (or removes with `None`) the host callbacks. The closures stay
/// alive until the next `set_host` or `Context::free`.
pub fn Context::set_host(self : Context, host : Host?) -> Unit {
  match host {
    Some(h) => @bui.context_set_host(self.inner, Some(h.to_bui()))
    None => @bui.context_set_host(self.inner, None)
  }
}

// ---- user data -------------------------------------------------------------

///|
/// C: `void BK_context_set_user(BKContext * ctx, void * user)`
///
/// Stores the binding's own integer token in the context (never touched by
/// the kit).
pub fn Context::set_user(self : Context, token : Int) -> Unit {
  @bui.context_set_user(self.inner, token.to_uint64())
}

///|
/// C: `void * BK_context_user(BKContext * ctx)`
///
/// Reads back the integer token set with `set_user`.
pub fn Context::user(self : Context) -> Int {
  @bui.context_user(self.inner).to_int()
}

// ---- rendering -------------------------------------------------------------

///|
/// C: `int BK_render(BKContext * ctx, BuiRaster * r, int w, int h, int full)`
///
/// Renders the tree into `raster` (of size `width` x `height`). Redraws only
/// damaged regions unless `full` is `true`. Returns the number of redrawn
/// regions: `0` means nothing changed. The context keeps the raster as its
/// last frame (eyedropper): keep it alive until the next render or
/// `Context::free`.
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
/// C: `int BK_configure(BKContext * ctx, int w, int h)`
///
/// Tells the context the window is now `width` x `height`: lays out and
/// reports the geometry (`Configure` event) without drawing.
pub fn Context::configure(self : Context, width : Int, height : Int) -> Bool {
  @bui.configure(self.inner, width, height) != 0
}

///|
/// C: `int BK_needs_render(BKContext * ctx)`
pub fn Context::needs_render(self : Context) -> Bool {
  @bui.needs_render(self.inner) != 0
}

///|
/// C: `int BK_animating(BKContext * ctx)`
pub fn Context::animating(self : Context) -> Bool {
  @bui.animating(self.inner) != 0
}

// ---- pointer input ---------------------------------------------------------
//
// Coordinates are window pixels. `mods` is a bit mask of `MOD_SHIFT`,
// `MOD_CTRL`, `MOD_ALT` and the button state bits `MOD_BUTTON1/2/3`. `press`
// and `release` take the button in `mods` (`MOD_BUTTON1` for the left button).

///|
/// C: `int BK_press(BKContext * ctx, int x, int y, int mods)`
///
/// Pointer press at (x, y); `mods` carries the button (`MOD_BUTTON1/2/3`).
/// Returns `true` when something changed.
pub fn Context::press(self : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.press(self.inner, x, y, mods) != 0
}

///|
/// C: `int BK_release(BKContext * ctx, int x, int y, int mods)`
pub fn Context::release(self : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.release(self.inner, x, y, mods) != 0
}

///|
/// C: `int BK_motion(BKContext * ctx, int x, int y, int mods)`
pub fn Context::motion(self : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.motion(self.inner, x, y, mods) != 0
}

///|
/// C: `int BK_cancel(BKContext * ctx, int mods)`
///
/// The host lost the pointer mid-press: cancels the pressed widget's
/// interaction (a dragged value goes back; no click).
pub fn Context::cancel(self : Context, mods : Int) -> Bool {
  @bui.cancel(self.inner, mods) != 0
}

///|
/// C: `int BK_wheel(BKContext * ctx, int x, int y, int delta, int mods)`
///
/// Wheel notch scrolling (`delta` in notches, positive = up).
pub fn Context::wheel(self : Context, x : Int, y : Int, delta : Int, mods : Int) -> Bool {
  @bui.wheel(self.inner, x, y, delta, mods) != 0
}

///|
/// C: `int BK_scroll(BKContext * ctx, int x, int y, float dx, float dy, int mods)`
///
/// Precise scrolling in notches (dx > 0 right, dy > 0 up).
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
/// C: `int BK_scroll_px(BKContext * ctx, int x, int y, float dx, float dy, int mods)`
///
/// Scrolling in pixels: the distance the content moves.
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
/// C: `void BK_scroll_phase(BKContext * ctx, int phase)`
///
/// How the following scrolls come: `BK_SCROLL_WHEEL` 1, `BK_SCROLL_DRAG` 2,
/// `BK_SCROLL_FLING` 3, `BK_SCROLL_END` 4.
pub fn Context::scroll_phase(self : Context, phase : Int) -> Unit {
  @bui.scroll_phase(self.inner, phase)
}

///|
/// C: `int BK_button(BKContext * ctx, int x, int y, int button, int release, int mods)`
///
/// Raw-only button event for `"events"` nodes (`release` = 1 for a release).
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
/// C: `int BK_touch(BKContext * ctx, int id, int phase, float x, float y, double time_ms, int mods)`
///
/// One touch-screen contact (`phase`: 0 down, 1 move, 2 up, 3 cancel).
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
/// C: `int BK_magnify(BKContext * ctx, int x, int y, float delta, int mods)`
///
/// Trackpad pinch about (x, y): `delta` is the scale change (0.1 = 10% larger).
pub fn Context::magnify(self : Context, x : Int, y : Int, delta : Double, mods : Int) -> Bool {
  @bui.magnify(self.inner, x, y, Float::from_double(delta), mods) != 0
}

///|
/// C: `int BK_rotate(BKContext * ctx, int x, int y, float degrees, int mods)`
///
/// Trackpad turn about (x, y): degrees since the last one, > 0 counter-clockwise.
pub fn Context::rotate(self : Context, x : Int, y : Int, degrees : Double, mods : Int) -> Bool {
  @bui.rotate(self.inner, x, y, Float::from_double(degrees), mods) != 0
}

///|
/// C: `int BK_context_menu(BKContext * ctx, int x, int y, int mods)`
pub fn Context::context_menu(self : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.context_menu(self.inner, x, y, mods) != 0
}

// ---- keyboard --------------------------------------------------------------

///|
/// C: `int BK_key(BKContext * ctx, const char * text, const char * keysym, int mods)`
///
/// A key press: `text` is the typed UTF-8 text (`""` for non-text keys),
/// `keysym` the X11-style keysym name (`"Return"`, `"Escape"`, `"a"`, ...).
pub fn Context::key(self : Context, text : String, keysym : String, mods : Int) -> Bool {
  @bui.key(self.inner, text, keysym, mods) != 0
}

///|
/// C: `int BK_key_release(BKContext * ctx, const char * keysym, int mods)`
pub fn Context::key_release(self : Context, keysym : String, mods : Int) -> Bool {
  @bui.key_release(self.inner, keysym, mods) != 0
}

///|
/// C: `void BK_key_taken(BKContext * ctx)`
///
/// Call while handling a raw `Key` event when the key was acted on: `key`
/// then returns `true` and no widget or shortcut sees the key.
pub fn Context::key_taken(self : Context) -> Unit {
  @bui.key_taken(self.inner)
}

// ---- focus, hover, introspection -------------------------------------------

///|
/// C: `BKNode * BK_hover(BKContext * ctx)`
pub fn Context::hover(self : Context) -> Node? {
  match @bui.hover(self.inner) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// C: `BKNode * BK_focus(BKContext * ctx)`
pub fn Context::focus(self : Context) -> Node? {
  match @bui.focus(self.inner) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// C: `void BK_focus_node(BKContext * ctx, BKNode * n)`
///
/// Gives a text-editing node keyboard focus (`None` ends the current edit).
pub fn Context::focus_node(self : Context, node : Node?) -> Unit {
  match node {
    Some(n) => @bui.focus_node(self.inner, Some(n.inner))
    None => @bui.focus_node(self.inner, None)
  }
}

///|
/// C: `BKNode * BK_hit_at(BKContext * ctx, int x, int y)`
///
/// The node under (x, y) (borrowed), or `None`.
pub fn Context::hit_at(self : Context, x : Int, y : Int) -> Node? {
  match @bui.hit_at(self.inner, x, y) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// C: `int BK_cursor(BKContext * ctx)`
///
/// The pointer shape the kit wants at the last pointer position.
pub fn Context::cursor(self : Context) -> Cursor {
  Cursor::from_int(@bui.cursor(self.inner))
}

///|
/// C: `int BK_modal_active(BKContext * ctx)`
pub fn Context::modal_active(self : Context) -> Bool {
  @bui.modal_active(self.inner) != 0
}

///|
/// C: `int BK_tooltip_visible(BKContext * ctx)`
pub fn Context::tooltip_visible(self : Context) -> Bool {
  @bui.tooltip_visible(self.inner) != 0
}

// ---- shortcuts, undo, clipboard, misc --------------------------------------

///|
/// C: `void BK_bind(BKContext * ctx, const char * combo, void * ref)`
///
/// Binds a shortcut to an integer token; when the shortcut triggers kit emits
/// a `Call` event carrying `EventRef::Token(token)` (`ev.token()` returns it).
///
/// Combo strings are normalized with `shortcut_normalize` before reaching C
/// (case-insensitive modifier names such as `"Ctrl+S"`, trimmed spaces, key
/// aliases like `"enter"` -> `"Return"`); invalid or unsupported combos (for
/// example `"meta+s"`, which kit's C modifier mask cannot match) are ignored
/// rather than silently binding a bare letter key. Canonical lowercase combos
/// such as `"ctrl+n"` or `"Escape"` pass through unchanged.
///
/// Important kit C dispatch rules (`kit_core.c`):
/// - Bound shortcuts are checked **after** focused widget key handling, open
///   popups and bubbling node key handlers, and when a widget has keyboard
///   focus (`ctx.focus() is Some(_)`) kit returns after the focus branch
///   (`undo_key`) **without checking bound shortcuts at all**. For app-wide
///   shortcuts that must also fire while typing in text inputs, handle
///   `EventKind::Key` from host callbacks and call `ctx.key_taken()`.
/// - The C table is append-only (max `BK_MAX_KEYS` = 64 entries; extra calls
///   beyond that are silently dropped) and first match in registration order
///   wins — re-binding the same combo on the same context keeps the old token
///   and there is no unbind. For runtime-remappable user hotkeys use
///   `ShortcutMap` (replace in place, `unbind`, no fixed 64-entry cap).
pub fn Context::bind(self : Context, combo : String, token : Int) -> Unit {
  match shortcut_normalize(combo) {
    Some(c) => @bui.bind(self.inner, c, token.to_uint64())
    None => ()
  }
}

///|
/// C: `int BK_undo(BKContext * ctx)`
pub fn Context::undo(self : Context) -> Bool {
  @bui.undo(self.inner) != 0
}

///|
/// C: `int BK_redo(BKContext * ctx)`
pub fn Context::redo(self : Context) -> Bool {
  @bui.redo(self.inner) != 0
}

///|
/// C: `int BK_undo_depth(BKContext * ctx, int * r_redo)`
///
/// Returns `(undo_depth, redo_depth)`.
pub fn Context::undo_depth(self : Context) -> (Int, Int) {
  let redo : FixedArray[Int] = [0]
  let undo = @bui.undo_depth(self.inner, redo)
  (undo, redo[0])
}

///|
/// C: `char * BK_clipboard_get(BKContext * ctx)`
pub fn Context::clipboard_get(self : Context) -> String? {
  @bui.clipboard_get(self.inner)
}

///|
/// C: `void BK_clipboard_set(BKContext * ctx, const char * text)`
pub fn Context::clipboard_set(self : Context, text : String) -> Unit {
  @bui.clipboard_set(self.inner, text)
}

///|
/// C: `void BK_close_popups(BKContext * ctx)`
pub fn Context::close_popups(self : Context) -> Unit {
  @bui.close_popups(self.inner)
}

///|
/// C: `void BK_set_pointer(BKContext * ctx, int x, int y)`
///
/// Tells the context where the pointer is without an event (after a warp).
pub fn Context::set_pointer(self : Context, x : Int, y : Int) -> Unit {
  @bui.set_pointer(self.inner, x, y)
}

///|
/// C: `void BK_timer(BKContext * ctx, int timer)`
///
/// Fires the timer scheduled through `Host.schedule(ms, timer)`.
pub fn Context::timer(self : Context, timer : Int) -> Unit {
  @bui.timer(self.inner, timer)
}

///|
/// C: `int BK_popup_count(BKContext * ctx)`
pub fn Context::popup_count(self : Context) -> Int {
  @bui.popup_count(self.inner)
}

///|
/// C: `BKNode * BK_popup(BKContext * ctx, int i)`
///
/// Popup `i` (borrowed), or `None`.
pub fn Context::popup(self : Context, index : Int) -> Node? {
  match @bui.popup(self.inner, index) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// C: `BKNode * BK_popup_owner(BKContext * ctx, int i)`
pub fn Context::popup_owner(self : Context, index : Int) -> Node? {
  match @bui.popup_owner(self.inner, index) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

// ---- input methods ---------------------------------------------------------

///|
/// C: `void * BK_context_host_data(BKContext * ctx)`
///
/// The host object the context was given (`BKHost.data`, the token the
/// `@bui` host bridge stores), or 0 when no host is attached. Kit-level code
/// normally gets its own state back through `Host` callbacks.
pub fn Context::host_data(self : Context) -> UInt64 {
  @bui.context_host_data(self.inner)
}

///|
/// C: `void BK_context_set_header(BKContext * ctx, BKNode * header)`
///
/// Sets a fixed top bar drawn above the root (or removes it with `None`).
pub fn Context::set_header(self : Context, header : Node?) -> Unit {
  match header {
    Some(h) => @bui.context_set_header(self.inner, Some(h.inner))
    None => @bui.context_set_header(self.inner, None)
  }
}

///|
/// C: `int BK_ime_composing(BKContext * ctx)`
///
/// `true` while an IME composition is in progress.
pub fn Context::ime_composing(self : Context) -> Bool {
  @bui.ime_composing(self.inner) != 0
}

///|
/// The input method state the host should apply (C: `BKImeState`): `enabled`
/// means a field takes text (the IME should be on), `restart` that another
/// field began being edited (end any composition, then begin), and `x`/`y`
/// the composition window position in window pixels.
pub(all) struct ImeState {
  /// A field takes text: the IME should be on.
  enabled : Bool
  /// Another field began being edited: end any composition, then begin.
  restart : Bool
  /// Composition window x in window pixels.
  x : Int
  /// Composition window y in window pixels.
  y : Int
}

///|
/// One platform IME event forwarded to `Context::ime_event` (C:
/// `BKImeEvent`). `cursor_pos`, `sel_start` and `sel_end` are byte offsets in
/// `composite` (`-1` = none).
pub(all) struct ImeEvent {
  /// Text the IME committed (`""` = none).
  result : String
  /// Text still being composed (`""` = none).
  composite : String
  /// The IME's caret as a byte offset in `composite` (`-1` = none).
  cursor_pos : Int
  /// Start of the clause being converted, in bytes (`-1` = none).
  sel_start : Int
  /// End of the clause being converted, in bytes (`-1` = none).
  sel_end : Int
}

///|
/// Builds an `ImeEvent` for `Context::ime_event`: `result` and `composite` default to `""`,
/// and the byte offsets `cursor_pos`, `sel_start`, `sel_end` in `composite` default to `-1` (none).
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
/// C: `int BK_ime_event(BKContext * ctx, int type, const BKImeEvent * e)`
///
/// Forwards a platform composition event: `type` is one of
/// `@bui.BK_IME_COMPOSITION_START`, `@bui.BK_IME_COMPOSITION` or
/// `@bui.BK_IME_COMPOSITION_END`. Returns whether the kit took it.
pub fn Context::ime_event(self : Context, type_ : Int, ev : ImeEvent) -> Bool {
  let e = @bui.ImeEvent::new()
  e.set_cursor_pos(ev.cursor_pos)
  e.set_sel_start(ev.sel_start)
  e.set_sel_end(ev.sel_end)
  @bui.ime_event_strings(self.inner, type_, e, ev.result, ev.composite) != 0
}

///|
/// C: `int BK_ime_state(BKContext * ctx, BKImeState * state)`
///
/// Reads the IME state the host should apply next: the `ImeState` and
/// whether enabled / restart / position changed since the last call.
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
