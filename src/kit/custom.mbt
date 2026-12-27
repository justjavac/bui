// Custom nodes: host-drawn nodes with their own input handling
// (C: BK_custom_set / BK_custom_data / BK_custom_request_frame /
//  BK_custom_set_cursor / BK_custom_set_touch / BK_custom_has_focus,
//  BKCustomClass, BKCustomEvent, BK_TOUCH_MODE_*).

///|
/// Kind of event delivered to a `CustomClass.event` handler (`BK_CUSTOM_*`
/// codes `1..12`, plus `Unknown` for unrecognized codes). Inspect with
/// `match` (or `to_int()`/`from_int()`); the enum does not derive `Eq`, so
/// prefer `match ev.kind` over `==`. Which other `CustomEvent` fields carry
/// data for each kind is documented on each variant and on `CustomEvent`.
pub(all) enum CustomEventKind {
  /// Pointer button press (`BK_CUSTOM_PRESS`, code `1`): `button` is `1` left,
  /// `2` middle or `3` right; `clicks` is `1` (or `2` on a double click);
  /// `x`/`y` are node-local pointer coordinates and `mods` holds modifiers and
  /// held-button bits. Clicking a custom node takes keyboard focus first (a
  /// `Focus` event arrives before `Press` if focus changed) and grabs the
  /// pointer until the last button release. Kit consumes presses regardless of
  /// the `event` return value.
  Press
  /// Pointer button release (`BK_CUSTOM_RELEASE`, code `2`): `button` is
  /// `1`/`2`/`3`, `clicks` is `0`, `x`/`y` node-local pointer position (may lie
  /// outside the node while grabbed). Kit consumes releases regardless of the
  /// `event` return value.
  Release
  /// Pointer movement (`BK_CUSTOM_MOTION`, code `3`): `x`/`y` node-local pointer
  /// position, `mods` modifier and held-button bits (`button` is `0` — test
  /// `MOD_BUTTON1`/`2`/`3` in `mods` to see which buttons are held). Delivered
  /// while hovering and continuously while grabbed (including outside the node,
  /// with no drag threshold). `event`'s return value is ignored by kit's motion
  /// handling.
  Motion
  /// Pointer left the node (`BK_CUSTOM_LEAVE`, code `4`): sent when hover leaves
  /// the node while it is NOT pointer-grabbed (never sent during a grab).
  /// `x` and `y` are set to the sentinel `-100000.0` by C kit — do not use them
  /// as a last pointer position on `Leave`. `event`'s return value is ignored.
  Leave
  /// Precise wheel scroll (`BK_CUSTOM_WHEEL`, code `5`): `wheel_x` and `wheel_y`
  /// in notches (`wheel_y > 0` means wheel turned away / scroll up; `wheel_x > 0`
  /// means scroll right), falling back to the integer wheel step in `wheel_y`
  /// when precise deltas are zero; `x`/`y` node-local pointer position, `mods`.
  /// Kit ALWAYS consumes wheel over a custom node (never scrolls an outer
  /// scroll container underneath), regardless of the `event` return value.
  Wheel
  /// Key press (`BK_CUSTOM_KEY`, code `6`): `text` holds typed UTF-8 text (`""`
  /// for non-typing keys), `keysym` the X11 keysym name (`"Return"`, `"a"`,
  /// `"F1"`; `""` if none), `mods` modifiers; `x`/`y` hold the current pointer
  /// position relative to the node. Delivered to the focused custom node, or
  /// (when nothing has keyboard focus) from the hovered node up its ancestors.
  /// Return `true` from `event` to mark handled and stop bubbling/fallback;
  /// `false` lets unfocused bubbling continue to `ctx.bind` shortcuts (when
  /// unfocused), while a focused node returning `false` falls through to kit's
  /// `undo_key` fallback rather than `ctx.bind` shortcuts. Keys swallowed by an
  /// active IME composition are not delivered here.
  Key
  /// Key release (`BK_CUSTOM_KEYUP`, code `7`): `keysym` identifies the released
  /// key, `text` is `""`, `mods` holds modifiers; `x`/`y` are the current
  /// pointer position relative to the node. Arrives when the host forwards key
  /// releases via `Context::key_release` (`BK_key_release`) to a focused (or
  /// hovered when unfocused) enabled custom node; `event`'s `Bool` return value
  /// is used as the `key_release` result.
  KeyUp
  /// Custom node gained keyboard focus (`BK_CUSTOM_FOCUS`, code `8`): emitted
  /// when a press (or first raw touch contact down) focuses the node. `x` and
  /// `y` are `0.0` and other payload fields are zero/empty.
  Focus
  /// Custom node lost keyboard focus / edit finished (`BK_CUSTOM_BLUR`, code `9`):
  /// emitted when focus moves elsewhere (or editing is ended by kit). `x` and
  /// `y` are `0.0` and other payload fields are zero/empty.
  Blur
  /// Raw touch contact (`BK_CUSTOM_TOUCH`, code `10`): only delivered under
  /// `TouchMode::Raw` (which requires an `event` callback). `touch_id` is the
  /// host contact id (unique while that contact is down), `touch_phase` is
  /// `@bui.BK_TOUCH_DOWN` (`0`), `BK_TOUCH_MOVE` (`1`), `BK_TOUCH_UP` (`2`) or
  /// `BK_TOUCH_CANCEL` (`3`), and `x`/`y` are node-local contact coordinates.
  /// The first contact down also takes keyboard focus. `event`'s `Bool` return
  /// value is passed back to the kit touch dispatcher.
  Touch
  /// Pinch / zoom gesture (`BK_CUSTOM_MAGNIFY`, code `11`): `magnify` is the
  /// fractional scale change since the previous event (`0.1` = 10% larger;
  /// multiply your zoom factor by `1.0 + ev.magnify`), `x`/`y` is the gesture
  /// center relative to the node top-left (the point to zoom about), `mods`
  /// holds modifiers. Kit consumes gestures over custom nodes regardless of
  /// the `event` return value.
  Magnify
  /// Rotation gesture (`BK_CUSTOM_ROTATE`, code `12`): `rotate` is the angle
  /// change since the last event in degrees (`> 0` counter-clockwise), `x`/`y`
  /// is the gesture center relative to the node top-left, `mods` holds
  /// modifiers. Kit consumes gestures regardless of the `event` return value.
  Rotate
  /// Unrecognized C `BK_CUSTOM_*` integer code passed through unchanged (`to_int`
  /// returns the wrapped `Int`). Current kit only emits codes `1..12`; this
  /// variant keeps forward compatibility with newer C builds.
  Unknown(Int)
}

///|
/// Returns the C `BK_CUSTOM_*` integer code for this kind (`1` press, `2`
/// release, `3` motion, `4` leave, `5` wheel, `6` key, `7` keyup, `8` focus,
/// `9` blur, `10` touch, `11` magnify, `12` rotate). `Unknown(v)` returns `v`
/// unchanged. Inverse of `CustomEventKind::from_int` for all `v` in `1..12` and
/// all `Unknown(v)` where `v` is outside `1..12`.
pub fn CustomEventKind::to_int(self : CustomEventKind) -> Int {
  match self {
    Press => 1
    Release => 2
    Motion => 3
    Leave => 4
    Wheel => 5
    Key => 6
    KeyUp => 7
    Focus => 8
    Blur => 9
    Touch => 10
    Magnify => 11
    Rotate => 12
    Unknown(v) => v
  }
}

///|
/// Decodes a C `BK_CUSTOM_*` integer code (`1..12`) into its `CustomEventKind`
/// variant; any value outside `1..12` (including `0`, negatives and codes from
/// newer C versions) becomes `Unknown(v)`. For every `Int` `v`,
/// `CustomEventKind::from_int(v).to_int() == v`.
pub fn CustomEventKind::from_int(v : Int) -> CustomEventKind {
  match v {
    1 => Press
    2 => Release
    3 => Motion
    4 => Leave
    5 => Wheel
    6 => Key
    7 => KeyUp
    8 => Focus
    9 => Blur
    10 => Touch
    11 => Magnify
    12 => Rotate
    _ => Unknown(v)
  }
}

///|
/// Selects what a touch screen finger landing on a `"custom"` node does
/// (`BK_TOUCH_MODE_*` values `0..2`, set via `custom_set_touch`). Controls only
/// touch-contact interpretation — mouse/trackpad pointer input is unaffected.
pub(all) enum TouchMode {
  /// Phone-style touch (`BK_TOUCH_MODE_SCROLL`, value `0` — the default when
  /// `custom_set_touch` was never called): a tap becomes click/pointer events,
  /// a one-finger drag scrolls by sending `Wheel` events to the node (a drag
  /// starting in the right-edge scrollbar strip of one widget unit, `unit()`
  /// pixels wide, drives the node's scrollbar directly instead), and two
  /// fingers pan, pinch (`Magnify`) and rotate (`Rotate`).
  Scroll
  /// Finger acts as pointer (`BK_TOUCH_MODE_POINTER`, value `1`): a contact
  /// going down is a `Press` immediately, dragging delivers motion to the node
  /// and lifting delivers `Release`, with `MOD_FROM_TOUCH` set in pointer
  /// `mods` (ideal for custom sliders, scrubbers and window drags like ImGui).
  /// Two-finger gestures still pan/pinch (`Magnify`) and rotate (`Rotate`).
  Pointer
  /// Raw contacts (`BK_TOUCH_MODE_RAW`, value `2`): every contact that begins
  /// over the node is delivered directly as `Touch` events (`touch_id`,
  /// `touch_phase`, node-local `x`/`y`), any number of fingers at once, and the
  /// node implements its own gesture recognition. Important fallback: kit's
  /// `bk_custom_touch_mode` only honors `Raw` when the node has an `event`
  /// callback attached (`CustomClass` with `event=...`); otherwise it behaves
  /// as `TouchMode::Scroll` so raw contacts are never dropped on the floor.
  Raw
}

///|
/// Returns the C `BK_TOUCH_MODE_*` integer of this mode: `TouchMode::Scroll`
/// = `0` (`BK_TOUCH_MODE_SCROLL`), `Pointer` = `1` (`BK_TOUCH_MODE_POINTER`),
/// `Raw` = `2` (`BK_TOUCH_MODE_RAW`). `custom_set_touch(node, mode)` calls this
/// automatically; call `.to_int()` directly only when dropping down to `@bui`.
pub fn TouchMode::to_int(self : TouchMode) -> Int {
  match self {
    Scroll => 0
    Pointer => 1
    Raw => 2
  }
}

///|
/// One input/focus/gesture event delivered to a `CustomClass.event` callback
/// (a MoonBit value snapshot of C `BKCustomEvent`). `kind` tells which fields
/// are meaningful; fields unused by that kind are `0`, `0.0` or `""` (C struct
/// is zero-initialized before each event type fills its fields).
///
/// Value semantics and coordinates:
/// - `CustomEvent` is an owned value struct with copied MoonBit `text` and
///   `keysym` strings — it is safe to store `CustomEvent` values in an array
///   and inspect them after the `event` callback returns (no borrowed C
///   pointers inside). Float fields from C (`x`, `y`, `wheel_x`, `wheel_y`,
///   `magnify`, `rotate`) originate as C `float`s converted to `Double`.
/// - Coordinate convention (verified in C `bk_custom_event`): `x` and `y` are
///   NODE-LOCAL raster/window-scale pixels relative to the node's top-left
///   corner (`wx - n->x`, `wy - n->y`), where `(0, 0)` is the node's top-left
///   pixel and positive `x` goes right, positive `y` goes down. This contrasts
///   with `CustomClass.draw`'s `rect` parameter, whose `x`/`y` are in window/
///   raster coordinates. While a pointer button grab is active, `x`/`y` keep
///   arriving even outside the node bounds, so they may be negative or exceed
///   `node.rect().w`/`h`. To convert `(x, y)` to window/raster coordinates add
///   the node's window origin: `node.local_to_window(ev.x, ev.y)` (or
///   `r.x.to_double() + ev.x` where `r = node.rect()`).
/// - This is a `pub(all)` struct (all fields public and struct literals
///   allowed, which makes synthetic test events easy), though real instances
///   are produced by kit inside `CustomClass.event`. Note `CustomEvent` does
///   not derive `Eq`; match on `kind` and inspect fields/methods instead.
///
/// Example:
/// ```mbt nocheck
/// let ev : CustomEvent = {
///   kind: CustomEventKind::Press,
///   x: 12.0,
///   y: 8.0,
///   button: 1,
///   mods: MOD_CTRL | MOD_BUTTON1,
///   clicks: 2,
///   wheel_x: 0.0,
///   wheel_y: 0.0,
///   text: "",
///   keysym: "",
///   touch_id: 0,
///   touch_phase: 0,
///   magnify: 0.0,
///   rotate: 0.0,
/// }
/// let (px, py) = ev.pos()
/// let double = ev.is_double_click()
/// let ctrl_held = ev.ctrl()
/// let combo = ev.has_mod(MOD_CTRL | MOD_BUTTON1)
/// let _ = (px, py, double, ctrl_held, combo)
/// ```
pub(all) struct CustomEvent {
  /// Event kind discriminant (`CustomEventKind`, C `type` field mapped via
  /// `CustomEventKind::from_int`). Match on this first to know which payload
  /// fields are populated (e.g. `Press` uses `button`/`clicks`, `Wheel` uses
  /// `wheel_x`/`wheel_y`, `Key` uses `text`/`keysym`).
  kind : CustomEventKind
  /// Node-local x coordinate in raster/window-scale pixels relative to the
  /// node's top-left corner (`0` at left edge, increasing right). Meaningful
  /// on `Press`, `Release`, `Motion`, `Wheel`, `Key`, `KeyUp`, `Touch` and
  /// (as gesture center) `Magnify`/`Rotate`; `0.0` on `Focus`/`Blur` and
  /// sentinel `-100000.0` on `Leave`. During pointer grabs may be negative or
  /// larger than node width. Add the node's window x origin to get window/
  /// raster x (or use `node.local_to_window`).
  x : Double
  /// Node-local y coordinate in raster/window-scale pixels relative to the
  /// node's top-left corner (`0` at top edge, increasing down). Same validity
  /// per `kind` as `x` (`0.0` on `Focus`/`Blur`, `-100000.0` sentinel on
  /// `Leave`, gesture-center y on `Magnify`/`Rotate`).
  y : Double
  /// Mouse button number for `Press`/`Release`: `1` left, `2` middle, `3` right.
  /// Also the button value for pointer events; `0` on `Motion` (use `mods`
  /// with `MOD_BUTTON*` bits there to know held buttons), `Key`, `Wheel`,
  /// `Touch` and non-pointer kinds.
  button : Int
  /// Modifier/button state bitmask (`MOD_*` constants, C `BK_*` bits):
  /// `MOD_SHIFT` (`1`), `MOD_CTRL` (`2`), `MOD_ALT` (`4`), plus `MOD_BUTTON1`/`2`/`3`
  /// (`8`/`16`/`32`) for currently held buttons on pointer events, and possibly
  /// `MOD_FROM_TOUCH` (`64`) when kit synthesized pointer/key events from touch
  /// contacts. Test with `has_mod`, `ctrl()`, `shift()`, `alt()` or bit tests
  /// `(mods & mask) != 0`. Populated on `Press`, `Release`, `Motion`, `Wheel`,
  /// `Key`, `KeyUp`, `Touch`, `Magnify`, `Rotate` (`0` on `Leave`/`Focus`/`Blur`).
  mods : Int
  /// Click count on `Press`: `1` for a normal press, `2` for a double click
  /// (sent as a distinct `Press` with `clicks = 2` by kit's double-click
  /// handling — use `is_double_click()` to test). `0` on `Release` and on all
  /// non-`Press` kinds.
  clicks : Int
  /// Horizontal wheel delta in notches on `Wheel` (`> 0` = wheel tilted right /
  /// scroll right, `< 0` = left), from precise `BK_scroll` deltas; `0.0` on
  /// non-wheel events and for plain vertical-only wheel steps. Multiply by
  /// your per-notch scroll step (`unit()` or item height) yourself.
  wheel_x : Double
  /// Vertical wheel delta in notches on `Wheel` (`> 0` = wheel turned away /
  /// scroll UP, `< 0` = scroll down — note this sign convention matches the
  /// C header: positive means scroll up, so content offset typically
  /// decreases or `scroll_by(-ev.wheel_y * step)` depending on your sign
  /// convention). If C precise `wheel_x` and `wheel_y` are both zero, kit
  /// fills `wheel_y` with the integer wheel step (`delta`).
  wheel_y : Double
  /// Typed UTF-8 text produced by the key on `Key` (`""` when the key types no
  /// text, such as modifiers/arrows/function keys, and on all non-`Key` kinds).
  /// Ready for text-insertion handling (still filter out control characters
  /// as appropriate, and note IME composition keys are swallowed by kit
  /// before reaching custom `Key` events).
  text : String
  /// X11-style keysym name string on `Key` and `KeyUp` (`"Return"`, `"a"`,
  /// `"Escape"`, `"F1"`, `"KP_Enter"`, etc.; `""` when none, and `""` on
  /// non-key kinds). Case varies with key (`"a"` vs `"A"` depending on Shift
  /// in kit input) — use `ShortcutMap::match_key(ev.keysym, ev.mods)` or
  /// lowercase comparisons for hotkey matching rather than raw `==` on `"A"`.
  keysym : String
  /// Touch contact identifier on `Touch` (`TouchMode::Raw`): host-assigned
  /// contact id unique among currently-down contacts (stable across the
  /// contact's `DOWN` -> `MOVE`... -> `UP`/`CANCEL` phases). `0` default on
  /// non-touch kinds — do not interpret `touch_id` outside `Touch` events.
  touch_id : Int
  /// Touch phase on `Touch`: `@bui.BK_TOUCH_DOWN` (`0`), `@bui.BK_TOUCH_MOVE`
  /// (`1`), `@bui.BK_TOUCH_UP` (`2`) or `@bui.BK_TOUCH_CANCEL` (`3`). Use these
  /// numeric constants rather than a custom enum. `0` (`BK_TOUCH_DOWN` value)
  /// appears in the field on non-touch kinds too, so only read it when
  /// `kind` is `Touch`.
  touch_phase : Int
  /// Pinch scale delta on `Magnify`: fractional scale change since the previous
  /// magnify event (`dist / last_dist - 1.0` for touch pinches), so `0.1` means
  /// 10% larger (`new_scale = scale * (1.0 + ev.magnify)`) and `-0.1` means
  /// ~10% smaller. `0.0` on non-`Magnify` kinds. Pinch center is `(x, y)`.
  magnify : Double
  /// Rotation delta on `Rotate` in degrees since the previous rotate event:
  /// `> 0.0` means counter-clockwise turn, `< 0.0` clockwise. `0.0` on
  /// non-`Rotate` kinds. Rotation center is `(x, y)`.
  rotate : Double
}

///|
/// Returns the node-local pointer/contact position `(x, y)` in pixels relative
/// to the custom node's top-left corner — simply `(self.x, self.y)` as a tuple
/// for convenient destructuring `let (px, py) = ev.pos()`. For window/raster
/// coordinates convert via the node's `local_to_window(px, py)` (or add
/// `node.rect().x`/`y`). Note on `Leave` both components are `-100000.0`.
pub fn CustomEvent::pos(self : CustomEvent) -> (Double, Double) {
  (self.x, self.y)
}

///|
/// Tests whether a modifier/button bitmask `mask` is fully held in `self.mods`:
/// returns `true` iff `mask != 0` and `(self.mods & mask) == mask`. A non-zero
/// multi-bit mask (e.g. `MOD_CTRL | MOD_SHIFT`) requires ALL its bits to be
/// present, unlike a single `(mods & mask) != 0` any-bit test. Passing
/// `mask = 0` returns `false` (never trivially true), and `mask` is `Int32`
/// (`MOD_*` constants have type `Int`, which is `Int32` on native).
pub fn CustomEvent::has_mod(self : CustomEvent, mask : Int32) -> Bool {
  mask != 0 && (self.mods & mask) == mask
}

///|
/// Shorthand for `has_mod(MOD_CTRL)` (`(self.mods & MOD_CTRL) != 0`): returns
/// `true` when the Control key modifier bit is set on this event. Ignores
/// other held modifiers (Ctrl+Shift also returns `true`; use
/// `has_mod(MOD_CTRL | MOD_SHIFT)` to require Shift too, or check
/// `ShortcutMap::match_key` when exact chord matching is wanted).
pub fn CustomEvent::ctrl(self : CustomEvent) -> Bool {
  self.has_mod(MOD_CTRL)
}

///|
/// Shorthand for `has_mod(MOD_SHIFT)` (`(self.mods & MOD_SHIFT) != 0`):
/// returns `true` when the Shift key modifier bit is set in `self.mods`
/// (other modifier bits may also be set).
pub fn CustomEvent::shift(self : CustomEvent) -> Bool {
  self.has_mod(MOD_SHIFT)
}

///|
/// Shorthand for `has_mod(MOD_ALT)` (`(self.mods & MOD_ALT) != 0`): returns
/// `true` when the Alt (Option) key modifier bit is set in `self.mods`
/// (other modifier bits may also be set).
pub fn CustomEvent::alt(self : CustomEvent) -> Bool {
  self.has_mod(MOD_ALT)
}

///|
/// Returns `true` iff `self.kind` is `CustomEventKind::Press` AND `self.clicks >= 2`
/// (a double-click press; triple-clicks with `clicks >= 2` also pass). Returns
/// `false` for `Release` events even if `clicks` were non-zero, and `false` for
/// all other kinds — so handlers that open/select on double-press fire once
/// per double-click gesture rather than again on button release. Kit reports
/// double clicks as a second `Press` with `clicks = 2` (after the first `Press`
/// with `clicks = 1`), so decide whether single-click side effects in your
/// `clicks == 1` branch need to tolerate preceding a double click.
pub fn CustomEvent::is_double_click(self : CustomEvent) -> Bool {
  match self.kind {
    Press => self.clicks >= 2
    _ => false
  }
}

///|
fn custom_event_from_bui(e : @bui.CustomEvent) -> CustomEvent {
  {
    kind: CustomEventKind::from_int(e.get_type()),
    x: e.get_x().to_double(),
    y: e.get_y().to_double(),
    button: e.get_button(),
    mods: e.get_mods(),
    clicks: e.get_clicks(),
    wheel_x: e.get_wheel_x().to_double(),
    wheel_y: e.get_wheel_y().to_double(),
    text: @bui.custom_event_text(e),
    keysym: @bui.custom_event_keysym(e),
    touch_id: e.get_touch_id(),
    touch_phase: e.get_touch_phase(),
    magnify: e.get_magnify().to_double(),
    rotate: e.get_rotate().to_double(),
  }
}

///|
/// Drawing, frame-tick and input callbacks plus natural size of a `"custom"`
/// node (mirrors C `BKCustomClass`, wrapping `BKCustomClassOps`).
///
/// `CustomClass` is a plain `pub struct` with `priv` fields (not `pub(all)`):
/// you cannot build it with a struct literal outside `@kit` — construct one
/// with `CustomClass::new(...)` (all parameters optional) and attach it to a
/// `Node` created with `NodeKind::Custom` via `attach(node)`. The value itself
/// is just a bundle of closures and a `Size`; it holds no `Node` reference and
/// does not attach itself. Once attached, closures are retained in a module
/// registry (keyed by C `BKNode*` address) independently of this `CustomClass`
/// value, so you do NOT need to keep `self` alive for callbacks to fire.
///
/// Coordinate-space summary (important):
/// - `draw` `rect` and `draw` `Raster` are in window/raster pixel coordinates
///   (`rect.x`/`rect.y` = node position in raster, `rect.w`/`rect.h` = size);
///   `rect.to_local()` gives a local `(0, 0, w, h)` box for local math.
/// - `CustomEvent.x` and `CustomEvent.y` are NODE-LOCAL pixels relative to the
///   node's top-left corner (`0,0` at node origin) — convert with
///   `node.local_to_window(ev.x, ev.y)` to compare against window/raster
///   positions or `draw` `rect` coordinates.
///
/// Damage and redraw model:
/// - Calling `node.invalidate()` (`BK_node_invalidate`) marks the node's whole
///   rectangle (grown by its margin/overhang) damaged for the next `Context::render`.
///   `CustomClass` has no partial-subrect invalidation parameter — tight
///   partial redraw happens on the C side via the damage clip already set on
///   `raster` (and kit merges/clusters context dirty rects). Kit also damages
///   custom nodes itself on hover enter/leave and state changes.
/// - Because `draw` can be called several times per render (once per damaged
///   region, each with its own raster clip) and for damage caused by other
///   overlapping widgets, `draw` must be a PURE paint of current state and
///   must never mutate application state, advance timers/clocks, pump jobs or
///   call `node.invalidate()` (mutating inside `draw` causes mismatched
///   per-region paints and stale pixels). Advance state in `frame` (and
///   invalidate from `frame`) or event handlers instead.
///
/// Example:
/// ```mbt nocheck
/// let node = Node::new(NodeKind::Custom).unwrap()
/// let fill = Rgba::rgb(0.2, 0.45, 0.8)
/// let cls = CustomClass::new(
///   natural=Size::new(160, 80),
///   draw=fn(raster : Raster, rect : Rect) -> Unit {
///     let local = rect.to_local()
///     raster.fill_rect(
///       rect.x.to_double() + 2.0,
///       rect.y.to_double() + 2.0,
///       local.w.to_double() - 4.0,
///       local.h.to_double() - 4.0,
///       fill,
///     )
///   },
///   frame=fn() -> Unit { node.invalidate() },
///   event=fn(ev : CustomEvent) -> Bool {
///     match ev.kind {
///       CustomEventKind::Key => ev.ctrl()
///       _ => false
///     }
///   },
/// )
/// let attached = cls.attach(node)
/// custom_set_cursor(node, Cursor::Hand)
/// custom_set_touch(node, TouchMode::Pointer)
/// custom_request_frame(node, 0)
/// let _ = (attached, custom_has_focus(node), custom_data(node))
/// let _ = node.free()
/// ```
pub struct CustomClass {
  priv event : ((CustomEvent) -> Bool)?
  priv frame : (() -> Unit)?
  priv draw : ((Raster, Rect) -> Unit)?
  priv free : (() -> Unit)?
  priv natural : Size
}

///|
/// Builds a `CustomClass` (all five labelled arguments are optional; defaults
/// are `None` for the four callbacks and `Size{ w: 0, h: 0 }` for `natural`).
/// Attach it to a `"custom"` node with `attach` (`attach` returns `false` on
/// non-custom nodes, leaving them unchanged). All four callbacks receive NO
/// `Node` parameter in `@kit` — capture `node` from an enclosing scope if a
/// callback needs to call `node.invalidate()`, `node.rect()` or `custom_*`
/// functions on its own node (be aware capturing an owned `Node` in a closure
/// also keeps that MoonBit handle wrapper alive until the registry drops the
/// closure on node free/detach).
///
/// Handlers and `natural`:
/// - `event` (`(CustomEvent) -> Bool`): receives input/focus/gesture events on
///   the node (see `CustomEventKind` for which fields apply). Return-value
///   semantics differ by kind in C kit (verified in `kit_custom.c`):
///   - Honored: `Key` (when focused: `true` stops key handling; `false` falls
///     through to kit's `undo_key` fallback — NOT `ctx.bind` shortcuts while
///     focused. When nothing has keyboard focus, `Key` bubbles from hovered
///     custom node up ancestors: `true` stops bubbling and can prevent
///     `ctx.bind` shortcuts from seeing it, `false` lets it bubble and reach
///     `ctx.bind` shortcuts. An `NF_EVENTS` ancestor with `ctx.key_taken()`
///     also consumes before custom `Key`), `KeyUp` (return value becomes
///     `Context::key_release` result), and raw `Touch` (return value returned
///     to touch dispatcher).
///   - Ignored by kit's dispatcher: `Press`, `Release` and multi-button extra
///     presses/releases are ALWAYS consumed by kit (`return 1` in C);
///     `Motion` and `Leave` return `0` from C class hooks regardless (motion
///     continues without custom drag threshold; `Leave` not sent while
///     grabbed); `Wheel`, `Magnify` and `Rotate` are ALWAYS consumed by kit
///     (`return 1`, so wheel over a custom node never scrolls an outer region
///     and gestures never zoom an underlying node editor, even if `event`
///     returns `false` or `event` is `None`).
///   `None` for `event` installs no input callback (kit treats `Key` as
///   unhandled and `TouchMode::Raw` falls back to `TouchMode::Scroll`).
/// - `frame` (`() -> Unit`): immediate-mode pre-render tick called at the start
///   of `Context::render` for live (visible, non-zero size, in that context)
///   nodes when `custom_request_frame` asked for a frame, when node size
///   changed since the previous frame, or before its first frame. `want_frame`
///   is cleared BEFORE invoking `frame`, so calling `custom_request_frame(node, 0)`
///   INSIDE `frame` requests continuous animation on subsequent frames (and
///   keeps `BK_animating` true for display-paced window hosts). When `frame` IS
///   provided, kit does NOT auto-invalidate the node after `frame` — call
///   `node.invalidate()` yourself inside `frame` after updating state to have
///   `draw` repaint in that render. When `frame` is `None`, kit calls
///   `bk_invalidate(node)` automatically on requested/resized/first frames
///   (so static custom drawings still repaint without a `frame` closure).
/// - `draw` (`(Raster, Rect) -> Unit`): pure paint callback. `rect` is the
///   node's `{ x: n->x, y: n->y, w: n->w, h: n->h }` in window/raster pixels
///   (NOT `(0, 0)` node-local — call `rect.to_local()` when you want local
///   `(0, 0, w, h)` boxes, e.g. for `HitStack`, then translate back by
///   `rect.x`/`rect.y` before drawing on `raster`). `raster` is the borrowed
///   window raster (`is_owned()` is `false`, `free()` is a no-op — never free
///   it or retain the wrapper past the callback). The raster's clip is already
///   set by C to the node bounds intersected with the current damage clip, and
///   `draw` is skipped entirely if that intersection is empty. Pass window/
///   raster coordinates (`rect.x + local_x`, `rect.y + local_y`) to `raster`
///   methods such as `fill_rect`/`round_rect`/`text` — drawing at `(0, 0)` draws
///   at window `(0, 0)` (clipped away unless the node itself sits there), NOT
///   at the node's local top-left! Note also the contrast: `CustomEvent.x`/`y`
///   in `event` ARE node-local, whereas `draw` `rect` is not.
/// - `free` (`() -> Unit`): called by kit during node destruction (`BK_node_free`
///   / `node.free()`) while this class is still attached, BEFORE C frees the
///   custom node extension (`node` is already being torn down — do not call
///   `node.free()` or `ctx.render` on it inside `free`). Its module registry
///   entry is removed before `free` runs and closures are dropped after `free`
///   returns. NOT called by `custom_detach(node)` and NOT called when a second
///   `attach` overwrites a previously attached class on the same node. `ctx.free()`
///   alone does not free nodes or run this callback (freeing the node does).
/// - `natural` (`Size`): natural content size in pixels used by kit's layout
///   measurement (pack/grid/place natural sizing). Each axis is handled
///   independently: `natural.w > 0` gives natural width in pixels, otherwise
///   width falls back to `8 * unit()` (`8` widget units); `natural.h > 0` gives
///   natural height in pixels, otherwise `8 * unit()`. So default `Size{0, 0}`
///   means `8 x 8` widget units (`160 x 160` pixels at default `unit() == 20`),
///   NOT `8 x 8` pixels and NOT `0 x 0` pixels.
pub fn CustomClass::new(
  event? : (CustomEvent) -> Bool,
  frame? : () -> Unit,
  draw? : (Raster, Rect) -> Unit,
  free? : () -> Unit,
  natural? : Size
) -> CustomClass {
  { event, frame, draw, free, natural: natural.unwrap_or({ w: 0, h: 0 }) }
}

///|
/// Attaches this `CustomClass` to `node`, which must be a `"custom"` node
/// (created with `Node::new(NodeKind::Custom)` or `NodeKind::Raw("custom")`).
/// Returns `true` on success, or `false` when `node` is not a custom node or is
/// a null handle (nothing is attached on failure).
///
/// What `attach` does (via `@bui.custom_set` -> C `BK_custom_set`):
/// - Copies `natural` (`natural_w`, `natural_h`) and callback trampolines into
///   C `BKCustomClass`, and stores the wrapped MoonBit closures (capturing
///   `self`'s callbacks) in the module-global `custom_registry` keyed by C
///   `BKNode*` address (`node_addr(node)`), NOT by MoonBit wrapper identity —
///   so two different `Node` wrappers around the same C node share one
///   callback entry.
/// - Sets C `data` token to that `node_addr(node)` (`custom_data(node)` returns
///   it), resets `framed = 0` so `frame` runs on the next render, and calls
///   `bk_relayout(node)` to recompute layout with the natural size.
/// - REPLACES any class previously attached to that node: the old closures
///   are overwritten/dropped from the registry WITHOUT calling the old `free`
///   handler (in C `BK_custom_set` also overwrites `cls` and `data` without
///   invoking the old `free`).
///
/// Callback lifetime / retention:
/// - `self` does NOT need to be kept in a variable after `attach` returns: the
///   registry holds the closures (and anything they capture) alive until one
///   of: (a) `node` is freed while still attached — registry entry removed,
///   `free` handler run, closures released; (b) `custom_detach(node)` called —
///   closures released without running `free`; (c) another `attach` replaces
///   them on the same node; or (d) C `BK_custom_set` called outside `@kit`.
/// - Attaching callbacks to an OWNED `node` does not transfer node ownership:
///   you still own the node (`is_owned()` true if `Node::new` made it) and are
///   responsible for `node.free()` / freeing an owning ancestor root when done
///   (freeing an ancestor root frees its whole subtree including custom nodes
///   and runs their `free` callbacks once). `node` handles borrowed from kit
///   stay borrowed.
///
/// C: `int BK_custom_set(BKNode * node, const BKCustomClass * cls, void * data)`
pub fn CustomClass::attach(self : CustomClass, node : Node) -> Bool {
  let ops : @bui.CustomClassOps = {
    event: match self.event {
      Some(f) => Some(fn(_n : @bui.Node, e : @bui.CustomEvent) -> Bool { f(custom_event_from_bui(e)) })
      None => None
    },
    frame: match self.frame {
      Some(f) => Some(fn(_n : @bui.Node) { f() })
      None => None
    },
    draw: match self.draw {
      Some(f) =>
        Some(fn(_n : @bui.Node, r : @bui.Raster, x : Int, y : Int, w : Int, h : Int) {
          let raster : Raster = { inner: r, owned: false }
          f(raster, { x, y, w, h })
        })
      None => None
    },
    free: match self.free {
      Some(f) => Some(fn(_n : @bui.Node) { f() })
      None => None
    },
    natural_w: self.natural.w,
    natural_h: self.natural.h,
  }
  @bui.custom_set(node.inner, ops) != 0
}

///|
/// Asks kit to run this custom node's `frame` callback before an upcoming
/// render (or invalidates the node automatically if no `frame` callback is
/// attached — see `CustomClass::new` `frame`). No-op on non-custom or null
/// `node`.
///
/// - `ms <= 0`: immediate frame request — sets the node's `want_frame` flag so
///   `frame` runs at the start of the next `Context::render` (along with the
///   automatic frames for size changes/first draw). When called outside an
///   active custom frame pass, kit also calls `bk_ctx_request` right away so a
///   window host's `request` callback schedules a render; when called from
///   INSIDE a `frame` callback (`in_custom_frame > 0`), it does not re-request
///   the current render recursively — instead `want_frame` stays set, making
///   `BK_animating` true so display-paced window hosts render the next frame
///   (headless callers simply call `ctx.render` again to pump frames).
/// - `ms > 0`: delayed frame request in about `ms` milliseconds — records a
///   target timestamp `now + ms / 1000.0` (`wake_at`), keeping the EARLIEST
///   pending deadline if one is already scheduled (`min` semantics: calling
///   with a later `ms` never pushes back an earlier pending wake), and arms
///   the context's custom timer via `BKHost.schedule` when a host scheduler
///   exists. When the timer fires (or, in headless loops without a scheduler,
///   on the first `Context::render` at/after the deadline — C compares with a
///   2 ms tolerance `bk_time() + 0.002`), `want_frame` is set and kit requests
///   a render. Requests made while a previous timed wake is pending coalesce
///   onto the earliest wake time.
///
/// Difference from `node.invalidate()`: `node.invalidate()` marks node pixels
/// dirty so `draw` repaints on the next render WITHOUT calling `frame`.
/// `custom_request_frame` schedules a `frame` state-update tick (which itself
/// only repaints via `frame`'s `node.invalidate()` when a `frame` callback is
/// present, or via kit's auto-invalidate when `frame` is `None`). Animation
/// loops typically call `custom_request_frame(node, 0)` and call
/// `node.invalidate()` inside `frame`.
///
/// C: `void BK_custom_request_frame(BKNode * node, int ms)`
pub fn custom_request_frame(node : Node, ms : Int) -> Unit {
  @bui.custom_request_frame(node.inner, ms)
}

///|
/// Sets the pointer cursor shape (`Cursor` -> C `BK_CURSOR_*` code) shown while
/// the pointer hovers `node` or has pointer grab on `node` (`BK_custom_set_cursor`,
/// stored as C `cursor_override = cursor + 1`). Applied immediately via
/// `bk_update_cursor` when `node` is already hovered or grabbed; when the
/// pointer moves off `node` (and it is not grabbed) kit's normal cursor
/// selection takes over, and the override applies again on next hover until
/// changed. Pass `Cursor::Arrow` for a plain arrow cursor (note that even
/// `Cursor::Arrow` sets an explicit override to `0` rather than clearing
/// `cursor_override` to `0`). No-op on non-custom or null nodes. Returns `Unit`.
///
/// C: `void BK_custom_set_cursor(BKNode * node, int cursor)`
pub fn custom_set_cursor(node : Node, cursor : Cursor) -> Unit {
  @bui.custom_set_cursor(node.inner, cursor.to_int())
}

///|
/// Selects how touch screen fingers landing on `node` are interpreted
/// (`BK_custom_set_touch`, taking `mode.to_int()` in `0..2` from `TouchMode`).
/// Modes: `TouchMode::Scroll` (`0`, phone-style tap/drag-scroll/pinch default
/// when never set), `TouchMode::Pointer` (`1`, finger acts directly as mouse
/// pointer with `MOD_FROM_TOUCH` in `mods`), and `TouchMode::Raw` (`2`, raw
/// `Touch` events with `touch_id`/`touch_phase`). Important: `TouchMode::Raw`
/// is only used by kit if `node` currently has an `event` callback attached
/// (`c->cls.event` non-NULL in C); otherwise `bk_custom_touch_mode` silently
/// falls back to `TouchMode::Scroll`. Only valid `TouchMode` variants are
/// constructible in `@kit` so `mode` is always in `0..2` (C rejects out-of-range
/// modes). No-op on non-custom nodes. Changing `TouchMode` does not touch mouse
/// input. Returns `Unit`.
///
/// C: `void BK_custom_set_touch(BKNode * node, int mode)`
pub fn custom_set_touch(node : Node, mode : TouchMode) -> Unit {
  @bui.custom_set_touch(node.inner, mode.to_int())
}

///|
/// Returns `true` iff `node` is a `"custom"` node that currently holds keyboard
/// focus in its context (`ctx != NULL && BK_IS_CUSTOM(node) && ctx->focus ==
/// node`), `false` otherwise (non-custom node, detached node with no context,
/// or another node holds focus). A custom node gains keyboard focus when
/// clicked/pressed (`Press` and `TouchMode::Raw` initial contact down call
/// `take_focus`) and loses it when another widget takes focus (emitting
/// `CustomEventKind::Focus` / `CustomEventKind::Blur` events to `event`).
/// Equivalent to `ctx.focus()` pointing at this node (for a custom node in
/// `ctx`), without allocating a `Node` wrapper.
///
/// C: `int BK_custom_has_focus(BKNode * node)`
pub fn custom_has_focus(node : Node) -> Bool {
  @bui.custom_has_focus(node.inner) != 0
}

///|
/// Returns the C `BKCustom` `data` token pointer registered for `node` via
/// `BK_custom_set`, reinterpreted as `UInt64` (`0UL` when `data` is NULL or
/// `node` is not a custom/custom-data node).
///
/// Under `@kit`/`@bui` this is an IMPLEMENTATION IDENTITY VALUE, not a user
/// storage slot: both `CustomClass::attach` and `@bui.custom_set` set `data` to
/// `node_addr(node)` — the numeric memory address of the C `BKNode` struct —
/// which the MoonBit trampolines use to look up closures in `custom_registry`.
/// Therefore:
/// - When custom callbacks are attached to `node` through `@kit`/`@bui`,
///   `custom_data(node)` equals `@bui.node_addr(node)` (nonzero `UInt64`) — as
///   tested by `custom_test.mbt` (`custom_data(cust) != 0UL`). It is NOT a user
///   pointer you chose, and there is no `@kit` API to store arbitrary user
///   pointers in `data` (capture state in the `CustomClass` closures instead!).
/// - Returns `0UL` on a custom node with no callbacks/data attached (before
///   `attach`, or after `custom_detach(node)` which passes `0UL` data) and on
///   non-custom/null nodes.
///
/// C: `void * BK_custom_data(BKNode * node)`
pub fn custom_data(node : Node) -> UInt64 {
  @bui.custom_data(node.inner)
}

///|
/// Detaches custom callbacks and `data` from `node` and drops its MoonBit
/// closure registry entry WITHOUT running its `free` handler. Wraps
/// `@bui.custom_forget(node.inner)`:
/// 1. Removes `node`'s C-address key from the MoonBit `custom_registry` map,
///    releasing references to the `event`/`frame`/`draw`/`free` closures (and
///    values they captured) so they can be garbage-collected once `node`
///    itself no longer references them elsewhere.
/// 2. Calls C `BK_custom_set(node, zeroed_class, NULL_data)` — zeroing C's
///    `BKCustomClass` function pointers and natural sizes, setting `c->data`
///    to `NULL` (so `custom_data(node)` becomes `0UL`), and restoring the
///    default natural size (`8 * unit()` per axis) and relayout via C
///    `BK_custom_set`. Because `free` in C is only invoked from node
///    destruction (`custom_free`), not from `BK_custom_set` replacement, the
///    user's `free` handler does NOT run on detach.
///
/// Safe to call even if `attach` previously failed, when nothing is attached,
/// or repeatedly on the same node. Note `BK_custom_set` only works on
/// `"custom"` nodes in C (returns 0 for non-custom nodes), while the MoonBit
/// registry entry (if any existed for that C address) is removed regardless.
/// After `custom_detach`, `node` remains a `"custom"` node in the tree (its
/// touch mode field is untouched) but has no host callbacks and no host
/// natural size until `attach` is called again.
pub fn custom_detach(node : Node) -> Unit {
  @bui.custom_forget(node.inner)
}
