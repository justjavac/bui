// Events delivered through the host (C: BK_EV_*, BKHost.emit).

///|
/// The kind of a kit event (`BK_EV_*`).
pub(all) enum EventKind {
  /// Node value changed (`BK_EV_CHANGE`).
  Change
  /// Button pressed (`BK_EV_CLICK`).
  Click
  /// Menu item / hotkey invoked (`BK_EV_CALL`); `token()` returns the item token.
  Call
  /// List/tree rename (`BK_EV_RENAME`); `a` = row/item index, text via `get_str("edit")`.
  Rename
  /// Grid-view double-click / Return (`BK_EV_ACTIVATE`); `a` = index.
  Activate
  /// Tree toggle column (`BK_EV_TOGGLE`); `a` = column, `b` = new value.
  Toggle
  /// Path field browse button (`BK_EV_BROWSE`).
  Browse
  /// Raw pointer press on an `"events"` node (`BK_EV_PRESS`); `a`/`b` = node-relative position.
  Press
  /// Raw pointer release (`BK_EV_RELEASE`); `a`/`b` = position relative to node.
  Release
  /// Raw double click (`BK_EV_DOUBLE`); `a`/`b` = position relative to node.
  Double
  /// Raw pointer motion (`BK_EV_MOTION`); `a`/`b` = position relative to node.
  Motion
  /// Pointer entered an `"events"` node (`BK_EV_ENTER`).
  Enter
  /// Pointer left an `"events"` node (`BK_EV_LEAVE`).
  Leave
  /// Key press (`BK_EV_KEY`); `ev.key()` gives text/keysym, `a` is modifier bits.
  Key
  /// Mouse wheel (`BK_EV_WHEEL`); `a` is the wheel delta.
  Wheel
  /// Text field confirmed with Return (`BK_EV_SUBMIT`).
  Submit
  /// Scrolled view changed (`BK_EV_VIEW`, nodes with `"viewevents"`).
  View
  /// Scrollbar request (`BK_EV_SCROLL`); `ev.scroll()` decodes action `a` and value `b`.
  Scroll
  /// Geometry changed (`BK_EV_CONFIGURE`, `"events"` nodes); `a` = width, `b` = height.
  Configure
  /// Key release (`BK_EV_KEYRELEASE`); `keysym` set (text `""`), `a` = mods.
  KeyRelease
  /// Screen area event (`BK_EV_AREA`); `a` = area child index, `b` = `AreaEvent` code.
  Area
  /// Panel dragged to a new place (`BK_EV_MOVE`); `a` = old index, `b` = new index.
  Move
  /// Area resized, hidden or shown (`BK_EV_RESIZE`); `a` = size, `b` = hidden.
  Resize
  /// A screen reader started reading this window (`BK_EV_A11Y_TREE`); set subtrees on root.
  A11yTree
  /// Screen reader action request (`BK_EV_A11Y_ACTION`); `ev.a11y()` returns the request.
  A11yAction
  /// Pinch or rotate on an `"events"` node (`BK_EV_GESTURE`); see `ev.gesture()` and `a`.
  Gesture
  /// Event kind code outside `1..26`.
  Unknown(Int)
}

///|
/// Maps a C `BK_EV_*` integer (`1..26`) to `EventKind`; other values become `Unknown(v)`.
pub fn EventKind::from_int(v : Int) -> EventKind {
  match v {
    1 => EventKind::Change
    2 => EventKind::Click
    3 => EventKind::Call
    4 => EventKind::Rename
    5 => EventKind::Activate
    6 => EventKind::Toggle
    7 => EventKind::Browse
    8 => EventKind::Press
    9 => EventKind::Release
    10 => EventKind::Double
    11 => EventKind::Motion
    12 => EventKind::Enter
    13 => EventKind::Leave
    14 => EventKind::Key
    15 => EventKind::Wheel
    16 => EventKind::Submit
    17 => EventKind::View
    18 => EventKind::Scroll
    19 => EventKind::Configure
    20 => EventKind::KeyRelease
    21 => EventKind::Area
    22 => EventKind::Move
    23 => EventKind::Resize
    24 => EventKind::A11yTree
    25 => EventKind::A11yAction
    26 => EventKind::Gesture
    other => EventKind::Unknown(other)
  }
}

///|
/// Returns the C `BK_EV_*` integer (`1..26`) for this kind (`Unknown(v)` gives `v`).
pub fn EventKind::to_int(self : EventKind) -> Int {
  match self {
    EventKind::Change => 1
    EventKind::Click => 2
    EventKind::Call => 3
    EventKind::Rename => 4
    EventKind::Activate => 5
    EventKind::Toggle => 6
    EventKind::Browse => 7
    EventKind::Press => 8
    EventKind::Release => 9
    EventKind::Double => 10
    EventKind::Motion => 11
    EventKind::Enter => 12
    EventKind::Leave => 13
    EventKind::Key => 14
    EventKind::Wheel => 15
    EventKind::Submit => 16
    EventKind::View => 17
    EventKind::Scroll => 18
    EventKind::Configure => 19
    EventKind::KeyRelease => 20
    EventKind::Area => 21
    EventKind::Move => 22
    EventKind::Resize => 23
    EventKind::A11yTree => 24
    EventKind::A11yAction => 25
    EventKind::Gesture => 26
    EventKind::Unknown(v) => v
  }
}

///|
/// A key event's text and X11-style keysym (`Key` / `KeyRelease` events).
pub(all) struct KeyInfo {
  /// Typed UTF-8 text (`""` on key release or keys that type no text).
  text : String
  /// X11-style keysym name such as `"Return"`, `"a"` or `"F1"`.
  keysym : String
}

///|
/// `true` for Return or numpad Enter keysyms (`"Return"`, `"KP_Enter"`).
pub fn KeyInfo::is_enter(self : KeyInfo) -> Bool {
  self.keysym == "Return" || self.keysym == "KP_Enter"
}

///|
/// `true` for Escape keysyms (`"Escape"` or `"Esc"`).
pub fn KeyInfo::is_escape(self : KeyInfo) -> Bool {
  self.keysym == "Escape" || self.keysym == "Esc"
}

///|
/// `true` for Tab key (`"Tab"` keysym).
pub fn KeyInfo::is_tab(self : KeyInfo) -> Bool {
  self.keysym == "Tab"
}

///|
/// `true` for Backspace keysyms (`"BackSpace"` or `"Backspace"`).
pub fn KeyInfo::is_backspace(self : KeyInfo) -> Bool {
  self.keysym == "BackSpace" || self.keysym == "Backspace"
}

///|
/// `true` for Space keysym (`"space"` or `" "`) or typed space text (`" "`).
pub fn KeyInfo::is_space(self : KeyInfo) -> Bool {
  self.keysym == "space" || self.keysym == " " || self.text == " "
}

///|
/// Lowercase ASCII letter when `keysym` is a single ASCII letter (`"a"`..`"z"`
/// or `"A"`..`"Z"`), otherwise `None`. Case-insensitive matching unaffected
/// by Shift or CapsLock (`"N"` and `"n"` both give `Some('n')`).
pub fn KeyInfo::letter(self : KeyInfo) -> Char? {
  let cs = self.keysym.to_array()
  if cs.length() != 1 {
    return None
  }
  let code = cs[0].to_int()
  let lows = "abcdefghijklmnopqrstuvwxyz".to_array()
  if code >= 65 && code <= 90 {
    return Some(lows[code - 65])
  }
  if code >= 97 && code <= 122 {
    return Some(cs[0])
  }
  None
}

///|
/// A pinch / rotate gesture (`Gesture` event): `mods` (with `BK_FROM_TOUCH`
/// when it came from touch), `kind` (`BK_GESTURE_MAGNIFY` 1 /
/// `BK_GESTURE_ROTATE` 2) and the centre relative to the node.
pub(all) struct GestureInfo {
  /// Modifier bits (`MOD_*`, including `MOD_FROM_TOUCH` for touch gestures).
  mods : Int
  /// Gesture kind: `1` (`BK_GESTURE_MAGNIFY`, pinch) or `2` (`BK_GESTURE_ROTATE`).
  kind : Int
  /// Gesture centre x relative to node top-left, in pixels.
  x : Double
  /// Gesture centre y relative to node top-left, in pixels.
  y : Double
}

///|
/// Which part of a scrollbar moved (`Scroll` event, field `a`).
pub(all) enum ScrollKind {
  /// Absolute position (`0`): `value` is a fraction in `0..1`.
  MoveTo
  /// Relative scroll by unit count (`1`): `value` is the unit count.
  Units
  /// Relative scroll by page count (`2`): `value` is the page count.
  Pages
  /// Unrecognized scrollbar action code from `a`.
  Unknown(Int)
}

///|
/// Decodes the scrollbar action in field `a` (`0` move-to, `1` units, `2` pages; else `Unknown`).
pub fn ScrollKind::from_int(v : Int) -> ScrollKind {
  match v {
    0 => MoveTo
    1 => Units
    2 => Pages
    other => Unknown(other)
  }
}

///|
/// Returns the integer scrollbar action code for field `a` (`0`, `1`, `2`).
pub fn ScrollKind::to_int(self : ScrollKind) -> Int {
  match self {
    MoveTo => 0
    Units => 1
    Pages => 2
    Unknown(v) => v
  }
}

///|
/// A scrollbar request (`Scroll` event): `kind` from `a`, `value` from `b`
/// (a fraction for `MoveTo`, a count for `Units` / `Pages`).
pub(all) struct ScrollInfo {
  /// Which scrollbar action was requested (from event field `a`).
  kind : ScrollKind
  /// Requested fraction (`MoveTo`) or delta count (`Units`/`Pages`), from field `b`.
  value : Double
}

///|
/// The decoded `ref` field of an event.
pub(all) enum EventRef {
  /// No reference value.
  RefNone
  /// A C string payload (`Key`, `KeyRelease`, `Gesture`, raw pointer events
  /// carry `"mods button"` here).
  RefText(String)
  /// A `void* ref` token (`Call`: menu item id, `bind` ref, tray item).
  Token(Int)
  /// A decoded gesture (`Gesture`).
  RefGesture(GestureInfo)
  /// A screen reader request (`A11yAction`).
  RefA11y(A11yRequest)
  /// A raw pointer value that has no higher-level meaning in `@kit`.
  Raw(UInt64)
}

///|
/// One kit event: the node it happened on (borrowed handle), its kind, the
/// decoded `ref`, and the two numeric payload fields `a` and `b` (their
/// meaning depends on the kind, see the kit header).
pub(all) struct Event {
  /// The node the event is about (borrowed).
  node : Node
  /// The event kind.
  kind : EventKind
  /// The decoded `ref` field.
  ref : EventRef
  /// First numeric payload (`BKHost.emit` `a`).
  a : Double
  /// Second numeric payload (`BKHost.emit` `b`).
  b : Double
}

///|
fn parse_int_opt(s : String) -> Int? {
  try {
    Some(@string.parse_int(s))
  } catch {
    _ => None
  }
}

///|
fn parse_double_opt(s : String) -> Double? {
  try {
    Some(@string.parse_double(s))
  } catch {
    _ => None
  }
}

///|
fn split_fields(s : String) -> Array[String] {
  s.split(" ").map(fn(v) { v.to_owned() }).to_array()
}

///|
fn parse_gesture_ref(s : String) -> GestureInfo? {
  let parts = split_fields(s)
  if parts.length() < 4 {
    return None
  }
  match (parse_int_opt(parts[0]), parse_int_opt(parts[1])) {
    (Some(mods), Some(kind)) =>
      match (parse_double_opt(parts[2]), parse_double_opt(parts[3])) {
        (Some(x), Some(y)) => Some({ mods, kind, x, y })
        _ => None
      }
    _ => None
  }
}

///|
/// Decodes a raw `BKHost.emit` payload into an `Event`. The `ref` pointer is
/// only valid during the callback, so string and struct payloads are copied.
pub fn Event::decode(
  node : @bui.Node,
  kind_int : Int,
  r : UInt64,
  a : Double,
  b : Double
) -> Event {
  let kind = EventKind::from_int(kind_int)
  let node = node_wrap(node, false)
  let ref = match kind {
    EventKind::Key | EventKind::KeyRelease | EventKind::Gesture =>
      if r == 0UL {
        EventRef::RefNone
      } else {
        EventRef::RefText(@bui.cstr_from_raw(r))
      }
    EventKind::Call => EventRef::Token(r.to_int())
    EventKind::A11yAction =>
      match @bui.a11y_request_from_raw(r) {
        Some(req) => EventRef::RefA11y(a11y_request_of_bui(req))
        None => EventRef::RefNone
      }
    _ => if r == 0UL { EventRef::RefNone } else { EventRef::Raw(r) }
  }
  { node, kind, ref, a, b }
}

///|
/// For `Key` / `KeyRelease`: the key's text and keysym (the `ref` payload is
/// `"text\tkeysym"`, with an empty text for releases; split at the LAST tab so
/// tab characters typed into `text` are preserved).
pub fn Event::key(self : Event) -> KeyInfo? {
  match self.ref {
    EventRef::RefText(s) => {
      let chars : Array[Char] = []
      for c in s {
        chars.push(c)
      }
      let mut sep = -1
      for i = 0; i < chars.length(); i = i + 1 {
        if chars[i] == '\t' {
          sep = i
        }
      }
      if sep < 0 {
        return Some({ text: s, keysym: "" })
      }
      let tb = StringBuilder()
      for i = 0; i < sep; i = i + 1 {
        tb.write_char(chars[i])
      }
      let kb = StringBuilder()
      for i = sep + 1; i < chars.length(); i = i + 1 {
        kb.write_char(chars[i])
      }
      Some({ text: tb.to_string(), keysym: kb.to_string() })
    }
    _ => None
  }
}

///|
/// For `Gesture`: the decoded gesture info.
pub fn Event::gesture(self : Event) -> GestureInfo? {
  match self.ref {
    EventRef::RefGesture(g) => Some(g)
    EventRef::RefText(s) => parse_gesture_ref(s)
    _ => None
  }
}

///|
/// The raw string payload (`Key`, `KeyRelease`, raw pointer events), if any.
pub fn Event::text(self : Event) -> String? {
  match self.ref {
    EventRef::RefText(s) => Some(s)
    _ => None
  }
}

///|
/// The token payload (`Call` events: menu item / shortcut `ref`), if any.
pub fn Event::token(self : Event) -> Int? {
  match self.ref {
    EventRef::Token(t) => Some(t)
    EventRef::Raw(r) => Some(r.to_int())
    _ => None
  }
}

///|
/// The screen-reader request (`A11yAction` events), if any.
pub fn Event::a11y(self : Event) -> A11yRequest? {
  match self.ref {
    EventRef::RefA11y(req) => Some(req)
    _ => None
  }
}

///|
/// `true` when the kit made this event from a touch screen contact
/// (`BK_FROM_TOUCH`): set on `Key`/`KeyRelease` in `a` (mods) and on
/// `Gesture` in the gesture's mods.
pub fn Event::from_touch(self : Event) -> Bool {
  match self.kind {
    EventKind::Key | EventKind::KeyRelease => (self.a.to_int() & MOD_FROM_TOUCH) != 0
    EventKind::Gesture =>
      match self.ref {
        EventRef::RefGesture(g) => (g.mods & MOD_FROM_TOUCH) != 0
        EventRef::RefText(s) =>
          match parse_gesture_ref(s) {
            Some(g) => (g.mods & MOD_FROM_TOUCH) != 0
            None => false
          }
        _ => false
      }
    _ => false
  }
}

///|
/// For `Scroll`: which scrollbar action is requested and its value.
pub fn Event::scroll(self : Event) -> ScrollInfo? {
  match self.kind {
    EventKind::Scroll => {
      let kind = match self.a.to_int() {
        0 => ScrollKind::MoveTo
        1 => ScrollKind::Units
        2 => ScrollKind::Pages
        other => ScrollKind::Unknown(other)
      }
      Some({ kind, value: self.b })
    }
    _ => None
  }
}
