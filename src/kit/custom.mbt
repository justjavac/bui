// Custom nodes: host-drawn nodes with their own input handling
// (C: BK_custom_set / BK_custom_data / BK_custom_request_frame /
//  BK_custom_set_cursor / BK_custom_set_touch / BK_custom_has_focus,
//  BKCustomClass, BKCustomEvent, BK_TOUCH_MODE_*).

///|
/// What a `"custom"` node receives (`BK_CUSTOM_*`).
pub(all) enum CustomEventKind {
  /// Pointer button press (`BK_CUSTOM_PRESS`); `button` is `1` left, `2` middle, `3` right.
  Press
  /// Pointer button release (`BK_CUSTOM_RELEASE`).
  Release
  /// Pointer movement over the node (`BK_CUSTOM_MOTION`).
  Motion
  /// Pointer left the node (`BK_CUSTOM_LEAVE`; not sent while grabbed).
  Leave
  /// Precise wheel scroll (`BK_CUSTOM_WHEEL`); see `wheel_x` and `wheel_y`.
  Wheel
  /// Key press with `text` and/or `keysym` (`BK_CUSTOM_KEY`).
  Key
  /// Key release (`BK_CUSTOM_KEYUP`); `keysym` identifies the key.
  KeyUp
  /// Custom node gained keyboard focus (`BK_CUSTOM_FOCUS`).
  Focus
  /// Custom node lost keyboard focus (`BK_CUSTOM_BLUR`).
  Blur
  /// Raw touch contact (`BK_CUSTOM_TOUCH`); `touch_id` and `touch_phase` are set.
  Touch
  /// Pinch gesture (`BK_CUSTOM_MAGNIFY`); `magnify` is the scale delta.
  Magnify
  /// Rotation gesture (`BK_CUSTOM_ROTATE`); `rotate` is in degrees.
  Rotate
  /// Unrecognized C event code passed through unchanged.
  Unknown(Int)
}

///|
/// Returns the C `BK_CUSTOM_*` integer (`1` press .. `12` rotate; `Unknown(v)` gives `v`).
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
/// Decodes a `BK_CUSTOM_*` integer (`1..12`); other values become `Unknown(v)`.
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
/// What a touch screen finger landing on a custom node does (`BK_TOUCH_MODE_*`).
pub(all) enum TouchMode {
  /// Phone-style touch (`0`): tap clicks, drag scrolls via wheel, two fingers pan/pinch/rotate.
  Scroll
  /// Finger acts as pointer (`1`): press at once, drag is node's; two fingers still gesture.
  Pointer
  /// Raw contacts (`2`): every contact starting over the node arrives as `Touch`.
  Raw
}

///|
/// Returns the C `BK_TOUCH_MODE_*` integer (`0` scroll, `1` pointer, `2` raw).
pub fn TouchMode::to_int(self : TouchMode) -> Int {
  match self {
    Scroll => 0
    Pointer => 1
    Raw => 2
  }
}

///|
/// One event delivered to a `CustomClass.event` handler (`BKCustomEvent`).
/// Which fields are meaningful depends on `kind`; the others are zero.
pub(all) struct CustomEvent {
  /// Event kind (`BK_CUSTOM_*`).
  kind : CustomEventKind
  /// Pointer x relative to the node's top-left corner (node-local raster pixels;
  /// add the node's origin to convert to `draw` `rect` raster coordinates).
  x : Double
  /// Pointer y relative to the node's top-left corner (raster pixels).
  y : Double
  /// Press / Release: 1 left, 2 middle, 3 right.
  button : Int
  /// `MOD_SHIFT | MOD_CTRL | MOD_ALT` (and `MOD_BUTTON*` on pointer events).
  mods : Int
  /// Press: 2 for a double click.
  clicks : Int
  /// `Wheel`: horizontal wheel delta in notches (`> 0` scrolls right).
  wheel_x : Double
  /// `Wheel`: vertical wheel delta in notches (`> 0` scrolls up).
  wheel_y : Double
  /// Key: the UTF-8 text the key typed (`""` when none).
  text : String
  /// Key / KeyUp: X11 keysym name (`"Return"`, `"a"`, `"F1"`).
  keysym : String
  /// `Touch`: host contact id, unique while that contact is down.
  touch_id : Int
  /// Touch phase (`BK_TOUCH_DOWN/MOVE/UP/CANCEL` numbers from the host).
  touch_phase : Int
  /// Magnify: scale change since the last event (0.1 = 10% larger).
  magnify : Double
  /// Rotate: degrees since the last event (> 0 counter-clockwise).
  rotate : Double
}

///|
/// Node-local pointer position `(x, y)` (pixels relative to the custom
/// node's top-left corner).
pub fn CustomEvent::pos(self : CustomEvent) -> (Double, Double) {
  (self.x, self.y)
}

///|
/// `true` when `mask` is non-zero and all bits in `mask` are set in `mods`
/// (`mask != 0 && (mods & mask) == mask`). Single-bit masks (`MOD_CTRL`, ...)
/// behave like the usual bit test; multi-bit masks require all bits held.
pub fn CustomEvent::has_mod(self : CustomEvent, mask : Int32) -> Bool {
  mask != 0 && (self.mods & mask) == mask
}

///|
/// `true` when `MOD_CTRL` is set on this event.
pub fn CustomEvent::ctrl(self : CustomEvent) -> Bool {
  self.has_mod(MOD_CTRL)
}

///|
/// `true` when `MOD_SHIFT` is set on this event.
pub fn CustomEvent::shift(self : CustomEvent) -> Bool {
  self.has_mod(MOD_SHIFT)
}

///|
/// `true` when `MOD_ALT` is set on this event.
pub fn CustomEvent::alt(self : CustomEvent) -> Bool {
  self.has_mod(MOD_ALT)
}

///|
/// `true` for a `Press` event reporting `clicks >= 2` (double click).
/// Releases with `clicks >= 2` return `false` so handlers that open a view
/// on double-press do not fire twice per click gesture.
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
/// The drawing and input callbacks of a `"custom"` node (`BKCustomClass`).
/// Build one with `CustomClass::new` and attach it with `attach`.
pub struct CustomClass {
  priv event : ((CustomEvent) -> Bool)?
  priv frame : (() -> Unit)?
  priv draw : ((Raster, Rect) -> Unit)?
  priv free : (() -> Unit)?
  priv natural : Size
}

///|
/// Builds a custom class. All handlers are optional:
///
/// - `event`: pointer/key/touch/gesture events on the node; return `true`
///   when handled (unhandled keys still reach kit shortcuts)
/// - `frame`: called before a render when the node asked for one
///   (`custom_request_frame`), changed size or was never drawn
/// - `draw`: draw the node with the raster; `rect` is the node's rectangle
///   **in raster/window pixel coordinates** (`n->x, n->y, n->w, n->h` — not
///   node-local `(0, 0)`; call `rect.to_local()` for a local box). The raster's
///   clip is already set to the node bounds intersected with the current
///   damage clip. Note `CustomEvent.x`/`y` are node-local by contrast
/// - `free`: the node is being freed
/// - `natural`: natural size in pixels (`Size{0, 0}` = 8 x 8 widget units)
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
/// C: `int BK_custom_set(BKNode * node, const BKCustomClass * cls, void * data)`
///
/// Attaches this class to a `"custom"` node. Returns `false` when `node` is
/// not a custom node. The callbacks stay alive until the node is freed (its
/// `free` handler runs, then they are dropped).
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
/// C: `void BK_custom_request_frame(BKNode * node, int ms)`
///
/// Asks for a `frame` call: `ms <= 0` at the next render, otherwise in about
/// `ms` milliseconds.
pub fn custom_request_frame(node : Node, ms : Int) -> Unit {
  @bui.custom_request_frame(node.inner, ms)
}

///|
/// C: `void BK_custom_set_cursor(BKNode * node, int cursor)`
///
/// Sets the cursor shape shown while the pointer hovers `node`.
pub fn custom_set_cursor(node : Node, cursor : Cursor) -> Unit {
  @bui.custom_set_cursor(node.inner, cursor.to_int())
}

///|
/// C: `void BK_custom_set_touch(BKNode * node, int mode)`
///
/// Selects how touch screen fingers on `node` are handled (`TouchMode`).
pub fn custom_set_touch(node : Node, mode : TouchMode) -> Unit {
  @bui.custom_set_touch(node.inner, mode.to_int())
}

///|
/// C: `int BK_custom_has_focus(BKNode * node)`
///
/// `true` while `node` currently holds keyboard focus.
pub fn custom_has_focus(node : Node) -> Bool {
  @bui.custom_has_focus(node.inner) != 0
}

///|
/// C: `void * BK_custom_data(BKNode * node)`
///
/// The token `BK_custom_set` registered for `node` (its handle id under
/// `@bui`), or `0`.
pub fn custom_data(node : Node) -> UInt64 {
  @bui.custom_data(node.inner)
}

///|
/// Drops the callbacks of `node` without running its `free` handler.
pub fn custom_detach(node : Node) -> Unit {
  @bui.custom_forget(node.inner)
}
