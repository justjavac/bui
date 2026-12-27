// Events delivered through the host (C: BK_EV_*, BKHost.emit).

///|
/// The kind of a kit event (`BK_EV_*` C enum codes `1..26`). Delivered in
/// `Event.kind`; decode with `EventKind::from_int(code)` and convert back with
/// `kind.to_int()`.
///
/// The meaning of `Event.ref`, `Event.a` and `Event.b` depends on this kind
/// (documented per variant below). Codes outside `1..26` become
/// `Unknown(code)`. This enum does not derive `Eq`; compare with pattern
/// matching (`match ev.kind { ... }`) or compare `ev.kind.to_int()` integers.
pub(all) enum EventKind {
  /// Value, selection or state changed (`BK_EV_CHANGE`, `1`), from user
  /// interaction, `set_value`, or `"set_value"` property writes (not from
  /// silent `set_num("value", v)`). Usually `a` = numeric `n->value` and `b` =
  /// `0`, but `a`/`b` are class-specific (e.g. textarea reports caret offset in
  /// `a`, tree row selection puts row in `a` and item ref in `ref`); read
  /// current value with `ev.node.get_num`/`get_str`/`get_color` when in doubt.
  Change
  /// Button activated (`BK_EV_CLICK`, `2`). Plain buttons emit `a = 0`, `b = 0`
  /// with `ref` `RefNone`; list/table header or row clicks report column `a` on
  /// view clicks. `ev.node` is the button/view node (borrowed).
  Click
  /// Menu item, hotkey, `Context::bind` shortcut or tray item invoked
  /// (`BK_EV_CALL`, `3`). `ref` is always `EventRef::Token` and `ev.token()`
  /// gives its `Int` (bound shortcut token, or item ref; `0` if C `ref` was
  /// NULL). For `Context::bind` shortcuts `a = 0`, `b = 0` and C passes a NULL
  /// node so `ev.node.kind()` is `""` (do not treat `ev.node` as a widget).
  Call
  /// List/tree rename finished (`BK_EV_RENAME`, `4`); `a` = row/item index
  /// (`b` = `0`, `ref` `RefNone`), new text via `ev.node.get_str("edit")`.
  Rename
  /// Grid-view tile activated by double-click or Return (`BK_EV_ACTIVATE`, `5`);
  /// `a` = activated item index, `b` = `0`, `ref` `RefNone`.
  Activate
  /// Toggle changed (`BK_EV_TOGGLE`, `6`). On a tree toggle column `a` = column
  /// index and `b` = new value (`0`/`1`); `a == -1` is used for tree row
  /// expand/collapse (`b` = expanded `0`/`1`) and panel pin toggles (`b` =
  /// pinned `0`/`1`). C `ref` is an opaque item ref (`MbRefRec*`/pointer token,
  /// not a C string) decoded as `EventRef::Raw` (or `RefNone`) — never pass it
  /// to string readers.
  Toggle
  /// Path field browse button (`BK_EV_BROWSE`, `7`). Reserved event kind in the
  /// `BK_EV_*` enum; current kit C classes do not emit it.
  Browse
  /// Raw pointer press on a node with `"events"` enabled (`BK_EV_PRESS`, `8`;
  /// enable with `node.set_num("events", 1.0)`). `a`/`b` = position relative to
  /// node top-left in pixels. C `ref` holds a `"mods button"` string, which
  /// `Event::decode` copies into `EventRef::RefText` (so `ev.text()` is
  /// `Some("mods button")` and `ev.token()` is `None`); `RefNone` if C `ref`
  /// was NULL.
  Press
  /// Raw pointer release on an `"events"` node (`BK_EV_RELEASE`, `9`); `a`/`b` =
  /// node-relative position in pixels; `ref` is `RefText("mods button")` like
  /// `Press`. A press ended via `Context::cancel` emits no `Release`.
  Release
  /// Raw double click on an `"events"` node (`BK_EV_DOUBLE`, `10`); `a`/`b` =
  /// node-relative position in pixels; `ref` is `RefText("mods button")` like
  /// `Press`.
  Double
  /// Raw pointer motion over an `"events"` node (`BK_EV_MOTION`, `11`); `a`/`b` =
  /// node-relative position in pixels; `ref` is `RefText("mods button")` like
  /// `Press`.
  Motion
  /// Pointer entered an `"events"` node (`BK_EV_ENTER`, `12`). Emitted when
  /// hover changes (including via `Context::motion`); `a = 0`, `b = 0` (no
  /// position in `a`/`b` — C passes NULL event details for enter/leave). C
  /// `ref` is `"0 1"` (`mods = 0`, `button = 1`), decoded as `RefText` so
  /// `ev.text()` is `Some("0 1")` and `ev.token()` is `None`.
  Enter
  /// Pointer left an `"events"` node (`BK_EV_LEAVE`, `13`). Emitted when hover
  /// moves away (or hover is cleared); `a = 0`, `b = 0`, and `ref` is
  /// `RefText("0 1")` (`ev.text()` `Some("0 1")`, `ev.token()` `None`).
  Leave
  /// Raw key press binding on an `"events"` node (`BK_EV_KEY`, `14`); `ev.key()`
  /// gives `KeyInfo` (`text` typed UTF-8, `keysym` X11 keysym from C `ref`
  /// `"text\tkeysym"`), `a` = modifier bits (use `ev.a.to_int()`), `b` = `0`.
  /// Runs before widgets and `bind` shortcuts; call `ctx.key_taken()` inside
  /// the handler to consume it there.
  Key
  /// Raw mouse wheel on an `"events"` node (`BK_EV_WHEEL`, `15`); `a` = wheel
  /// notch delta (`e->delta`), `b` = exact vertical pixel delta for
  /// `Context::scroll_px` (else `0.0`). C `ref` string `"mods button phase lx
  /// ly"` (`"%d %d %d %d %d"`) is copied into `EventRef::RefText` by
  /// `Event::decode` (`ev.text()` `Some(...)`, `ev.token()` `None`).
  Wheel
  /// Text field confirmed with Return (`BK_EV_SUBMIT`, `16`). Text inputs emit
  /// it when `"events"` is enabled (`kit_widgets.c` checks `NF_EVENTS`); `a = 0`,
  /// `b = 0` on text fields (read text with `ev.node.get_str("value")`). File
  /// browser uses `Submit` with `a` = action state.
  Submit
  /// Scrolled view's visible fractions changed on a node with `"viewevents"`
  /// enabled via `set_num("viewevents", 1.0)` (`BK_EV_VIEW`, `17`, Tk's
  /// scrollcommand analogue). `a = 0`, `b = 0`, `ref` `RefNone`; read fractions
  /// (`0.0..1.0`) with `ev.node.get_num("xfirst")`, `"xlast"`, `"yfirst"`,
  /// `"ylast"`. Contrast `Scroll`, which is a scrollbar's request to scroll.
  View
  /// Scrollbar action request (`BK_EV_SCROLL`, `18`), emitted by scrollbar
  /// widgets for a host to apply to a target view. `ev.scroll()` returns
  /// `Some(ScrollInfo)` decoding `a` into `ScrollKind` (`MoveTo`/`Units`/
  /// `Pages`) and `b` into `value` (fraction for `MoveTo`, delta count for
  /// `Units`/`Pages`). Contrast `View` (notification after view changed).
  Scroll
  /// Node geometry changed on an `"events"` node (`BK_EV_CONFIGURE`, `19`, Tk's
  /// `<Configure>`); `a` = new width in pixels, `b` = new height in pixels
  /// (`ev.node.rect()` also has x/y). Emitted from layout/input checks, not
  /// directly by `Context::configure` on nodes without `"events"`.
  Configure
  /// Raw key release on an `"events"` node (`BK_EV_KEYRELEASE`, `20`); `ev.key()`
  /// gives `text = ""` and `keysym` set (C `ref` is `"\tkeysym"`), `a` = modifier
  /// bits (`ev.a.to_int()`), `b` = `0`.
  KeyRelease
  /// Screen area event (`BK_EV_AREA`, `21`); `a` = area's child index in its
  /// screen, `b` = `BK_AREA_*` code (`AreaEvent::from_int(ev.b.to_int())` gives
  /// `AreaEvent::New`/`Close`/`Window`). `ev.node` is the screen node for `New`
  /// and the area node for close/window cases; `ref` `RefNone`.
  Area
  /// Panel dragged to a new position (`BK_EV_MOVE`, `22`); `a` = old index,
  /// `b` = new index (both whole numbers in `Double`), `ref` `RefNone`.
  Move
  /// Area region resized, hidden or shown (`BK_EV_RESIZE`, `23`); `a` = size,
  /// `b` = hidden flag (`0` or `1`), reported on the region node with
  /// `ref` `RefNone`.
  Resize
  /// A screen reader started reading this window (`BK_EV_A11Y_TREE`, `24`),
  /// emitted on the context root with `a = 0`, `b = 0`, `ref` `RefNone`. Attach
  /// your host accessibility subtrees with `a11y_set_subtree` (and keep them
  /// updated while `a11y_wanted(node)` is true).
  A11yTree
  /// Screen reader action request on a host accessibility subtree node
  /// (`BK_EV_A11Y_ACTION`, `25`). `ev.a11y()` returns `Some(A11yRequest)` with
  /// `id` = the host's subtree key, `action` = `BK_A11Y_*` action (`@bui`),
  /// `num`/`text` parameters; `ev.a` is also the action code and `ev.b = 0`.
  /// The kit sends subtree requests to the host to perform on its own content
  /// (requests on kit's own nodes are handled inside the kit).
  A11yAction
  /// Pinch or rotate on an `"events"` node (`BK_EV_GESTURE`, `26`). `ev.gesture()`
  /// returns `Some(GestureInfo)` (`mods`, `kind` `1` magnify / `2` rotate,
  /// node-relative center `x`/`y` in pixels). The amount is in `ev.a` (scale
  /// change for magnify where `0.1` = 10% larger; degrees counter-clockwise for
  /// rotate), `ev.b = 0`. `ev.from_touch()` detects touch-generated gestures.
  Gesture
  /// Event kind code outside `1..26`, carrying the original integer `v`
  /// (`to_int()` returns `v` unchanged). Payload fields follow `Event::decode`
  /// generic rules.
  Unknown(Int)
}

///|
/// Maps a C `BK_EV_*` integer code to `EventKind`: `1` (`BK_EV_CHANGE`) through
/// `26` (`BK_EV_GESTURE`) map to their named variants; any other integer (`0`,
/// negative numbers, values `> 26`) becomes `EventKind::Unknown(v)` preserving
/// `v`. Never returns an `Option` and never calls C. Exact inverse of
/// `EventKind::to_int` for all integers.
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
/// Returns the C `BK_EV_*` integer code (`1..26`) of this kind; `Unknown(v)`
/// returns `v` verbatim. Pure function (no C call); satisfies
/// `EventKind::from_int(kind.to_int()).to_int() == kind.to_int()`. Useful when
/// calling `@bui` functions or comparing with `@bui.BK_EV_*` constants.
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
/// A key event's typed text and X11-style keysym, returned by `Event::key()`
/// for `Key` and `KeyRelease` events (and produced from any `EventRef::RefText`
/// payload). Pure value struct with copied `String` fields, safe to keep after
/// the host callback returns. Modifier state is **not** part of `KeyInfo` —
/// read it from `Event.a.to_int()` on the `Event`.
pub(all) struct KeyInfo {
  /// Typed UTF-8 text (`""` on key release or keys that type no text such as
  /// arrows, Return, Escape or Ctrl-letter chords). May contain tab characters
  /// (split at last tab preserves them).
  text : String
  /// X11-style keysym name such as `"Return"`, `"a"`, `"Tab"` or `"F1"`. On a
  /// `KeyRelease` this is the released keysym; `""` if a manually decoded
  /// `RefText` payload contained no tab separator at all.
  keysym : String
}

///|
/// Returns `true` iff `self.keysym` is exactly `"Return"` or `"KP_Enter"`
/// (case-sensitive string comparison, so `"Enter"` does **not** match). Checks
/// only `keysym`, ignoring `text` and modifier bits: Shift+Return also returns
/// `true` — check `Event.a` modifier bits separately if you need plain Return.
pub fn KeyInfo::is_enter(self : KeyInfo) -> Bool {
  self.keysym == "Return" || self.keysym == "KP_Enter"
}

///|
/// Returns `true` iff `self.keysym` is `"Escape"` or `"Esc"` (case-sensitive).
/// Pure predicate on `keysym`; does not check Ctrl/Alt/Shift modifiers.
pub fn KeyInfo::is_escape(self : KeyInfo) -> Bool {
  self.keysym == "Escape" || self.keysym == "Esc"
}

///|
/// Returns `true` iff `self.keysym` is exactly `"Tab"` (case-sensitive).
/// Does not distinguish Shift+Tab from Tab — check `MOD_SHIFT` in `Event.a`
/// for backwards traversal.
pub fn KeyInfo::is_tab(self : KeyInfo) -> Bool {
  self.keysym == "Tab"
}

///|
/// Returns `true` iff `self.keysym` is `"BackSpace"` or `"Backspace"` (two
/// spellings accepted, other casing not matched). Checks only `keysym`.
pub fn KeyInfo::is_backspace(self : KeyInfo) -> Bool {
  self.keysym == "BackSpace" || self.keysym == "Backspace"
}

///|
/// Returns `true` iff `self.keysym` is `"space"` or `" "`, or typed `text` is
/// exactly `" "` (case-sensitive). Because `text == " "` is accepted,
/// Shift+space (which types `" "` with keysym `"space"` or `" "`) also matches;
/// inspect `Event.a` modifiers separately to exclude modifiers.
pub fn KeyInfo::is_space(self : KeyInfo) -> Bool {
  self.keysym == "space" || self.keysym == " " || self.text == " "
}

///|
/// Returns `Some(lowercase_char)` when `self.keysym` is a single ASCII letter
/// (`"a"`..`"z"` or `"A"`..`"Z"`), and `None` for empty `keysym`, multi-character
/// keysyms (`"Return"`, `"F1"`, `"Left"`), or non-ASCII characters (`"é"`, CJK).
///
/// Comparison maps `A`..`Z` to `a`..`z`, so matching is independent of Shift
/// or CapsLock (`"N"` and `"n"` both give `Some('n')`). Only `keysym` is
/// inspected, not `text` and not `Event.a` modifier bits: Ctrl+N still returns
/// `Some('n')`, so check `MOD_CTRL`/`MOD_ALT`/`MOD_SHIFT` separately when
/// writing letter shortcuts (for example `info.letter() == Some('n')` inside
/// a branch where `mods & MOD_CTRL != 0` — compare `Char` values with `==`).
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
/// Decoded centre/metadata of a pinch or rotation gesture (`EventKind::Gesture`,
/// `BK_EV_GESTURE`), returned by `Event::gesture()`.
///
/// Contains modifier bits, gesture kind and node-relative centre — but **not**
/// the scale/rotation amount: the amount is always on `Event.a` (`ev.a` is the
/// scale change for magnify where `0.1` = 10% larger, or degrees
/// counter-clockwise for rotate; `ev.b` is `0`). Pure value struct safe to
/// copy or store after the callback returns.
pub(all) struct GestureInfo {
  /// Modifier bits (`MOD_*` bit mask: `MOD_SHIFT`/`MOD_CTRL`/`MOD_ALT`; from
  /// `Context::magnify`/`rotate` button bits are masked off by C). Includes
  /// `MOD_FROM_TOUCH` (`64`, C `BK_FROM_TOUCH`) when synthesized from touch
  /// contacts (checked by `Event::from_touch()`).
  mods : Int
  /// Gesture kind code: `1` (`@bui.BK_GESTURE_MAGNIFY`, pinch) or `2`
  /// (`@bui.BK_GESTURE_ROTATE`, rotate); other values only if manually decoded
  /// or from future kit versions.
  kind : Int
  /// Gesture centre x relative to the node's top-left corner, in pixels
  /// (parsed from C `"mods kind x y"` field 3; whole pixels from C kit).
  x : Double
  /// Gesture centre y relative to the node's top-left corner, in pixels
  /// (parsed from C `"mods kind x y"` field 4; whole pixels from C kit).
  y : Double
}

///|
/// Kind of scrollbar action requested in a `Scroll` event (`BK_EV_SCROLL`),
/// decoded from `Event.a` (as integer `ev.a.to_int()`). Pair with
/// `ScrollInfo.value` (`Event.b`) via `Event::scroll()` or match manually.
pub(all) enum ScrollKind {
  /// Absolute position (`0`): `ScrollInfo.value` (`b`) is a target fraction
  /// in `0.0..1.0` (start of thumb / visible range).
  MoveTo
  /// Relative scroll by unit count (`1`): `value` is signed unit-count delta
  /// (for example scrollbar mouse wheel sends `a = 1`, `b = -delta`).
  Units
  /// Relative scroll by page count (`2`): `value` is signed page-count delta
  /// (`1` = one page down/forward, `-1` = one page up/back per host convention).
  Pages
  /// Unrecognized scrollbar action integer `v` from `Event.a` (preserved
  /// verbatim; `to_int()` gives `v` back).
  Unknown(Int)
}

///|
/// Decodes a scrollbar action integer `v` (normally `ev.a.to_int()` on a
/// `Scroll` event): `0` -> `MoveTo`, `1` -> `Units`, `2` -> `Pages`, and any
/// other integer (negative or `> 2`) -> `Unknown(v)` preserving `v`. Pure
/// function; inverse of `ScrollKind::to_int` for all integers. Prefer
/// `Event::scroll()` when you already have an `Event` (it also gives `value`).
pub fn ScrollKind::from_int(v : Int) -> ScrollKind {
  match v {
    0 => MoveTo
    1 => Units
    2 => Pages
    other => Unknown(other)
  }
}

///|
/// Returns the C scrollbar action integer for field `a`: `0` for `MoveTo`,
/// `1` for `Units`, `2` for `Pages`, and `v` for `Unknown(v)`. Pure function,
/// round-trips with `ScrollKind::from_int`. Does not carry `value` (which is
/// `ScrollInfo.value` / `Event.b`).
pub fn ScrollKind::to_int(self : ScrollKind) -> Int {
  match self {
    MoveTo => 0
    Units => 1
    Pages => 2
    Unknown(v) => v
  }
}

///|
/// A decoded scrollbar request from a `Scroll` event (`EventKind::Scroll`),
/// returned by `Event::scroll()`. Pure data value with `kind` from `Event.a`
/// and `value` from `Event.b`.
///
/// Interpret `value` according to `kind`: for `MoveTo` a fraction (`0.0..1.0`,
/// typically clamped by kit to the scrollable range), for `Units` or `Pages`
/// a signed relative delta count. The event's `node` is the scrollbar node
/// that emitted the request; apply it to whatever view that scrollbar drives.
pub(all) struct ScrollInfo {
  /// Which scrollbar action was requested (decoded from `Event.a` via
  /// `ScrollKind::from_int(a.to_int())`).
  kind : ScrollKind
  /// Requested absolute fraction (`MoveTo`) or signed delta count in units /
  /// pages (`Units`/`Pages`), taken from `Event.b`.
  value : Double
}

///|
/// The decoded `ref` field of an `Event` (`Event.ref`), produced from the raw
/// C `BKHost.emit` `void * ref` pointer in `Event::decode`.
///
/// `Event::decode` chooses the variant by `EventKind` and `r` (`UInt64` raw
/// pointer value, `0` = NULL):
/// - `Key`, `KeyRelease`, `Gesture`, and the raw pointer kinds `Press`,
///   `Release`, `Double`, `Motion`, `Enter`, `Leave`, `Wheel`: `RefNone` when
///   `r == 0`, else `RefText` with a copied UTF-8 C string (`"text\tkeysym"`,
///   `"\tkeysym"`, `"mods kind x y"`, `"mods button"`, or wheel `"mods button
///   phase lx ly"`). Note `Gesture` becomes `RefText` (not `RefGesture`) from
///   `decode`, and `ev.gesture()` parses that string.
/// - `Call`: always `Token(r.to_int())` (even `Token(0)` when `r == 0`).
/// - `A11yAction`: `RefA11y` when `r != 0` points to a valid `BKA11yRequest`,
///   else `RefNone`.
/// - Every other kind (including `Toggle` and manual raw `Click` refs):
///   `RefNone` when `r == 0`, else `Raw(r)` with raw pointer bits — `Toggle`
///   item refs are opaque `MbRefRec*` pointers and are NEVER passed to string
///   readers, so they always land in `Raw(r)` (or `RefNone`).
///
/// Do not compare `EventRef` with `==` (no `Eq` derive); use `match` or the
/// `Event` accessor helpers (`text`, `token`, `key`, `gesture`, `a11y`).
pub(all) enum EventRef {
  /// No reference value (`r == 0` or NULL accessibility ref). `ev.text()`,
  /// `ev.key()`, `ev.token()`, `ev.gesture()` and `ev.a11y()` all return
  /// `None` for `RefNone` (`from_touch()` returns `false`).
  RefNone
  /// Copied UTF-8 string payload produced by `Event::decode` for `Key`
  /// (`"text\tkeysym"`), `KeyRelease` (`"\tkeysym"`), `Gesture` (`"mods kind
  /// x y"`) and raw pointer kinds `Press`/`Release`/`Double`/`Motion`/
  /// `Enter`/`Leave` (`"mods button"`) and `Wheel` (`"mods button phase lx
  /// ly"`) when C `ref` is non-NULL (or when constructed manually in tests).
  /// Strings are deep-copied during synchronous `emit` so they are safe to
  /// keep in an `Event` after the callback returns. Use `ev.key()` /
  /// `ev.gesture()` for structured key/gesture parsing; `ev.text()` returns
  /// `Some(s)` and `ev.token()` returns `None` for `RefText`.
  RefText(String)
  /// Integer `ref` token produced for `Call` events (`Event::decode` wraps
  /// every `Call` in `Token(r.to_int())`). Holds the `token` given to
  /// `Context::bind`, menu item ref or tray item token; `ev.token()` returns
  /// `Some(t)`.
  Token(Int)
  /// Pre-decoded gesture struct variant accepted by `ev.gesture()` and
  /// `ev.from_touch()`. `Event::decode` never constructs this variant itself
  /// (it produces `RefText` for `Gesture` and `ev.gesture()` parses on demand);
  /// useful when building `Event` literals by hand in tests.
  RefGesture(GestureInfo)
  /// Copied screen-reader request struct produced by `Event::decode` for
  /// `A11yAction` when C `ref` is non-NULL and non-null `BKA11yRequest*`.
  /// `ev.a11y()` returns `Some(req)` (all fields copied, safe to keep).
  RefA11y(A11yRequest)
  /// Raw non-NULL `ref` pointer/integer bits (`r` as `UInt64`) for kinds not
  /// handled by the string/token/a11y branches: e.g. `Toggle` tree item
  /// refs (`MbRefRec*` opaque pointers, not C strings), manual `Click` raw
  /// refs, or other opaque non-call refs. `ev.token()` converts `Raw(r)` to
  /// `Some(r.to_int())` (low bits of the value/pointer) and `ev.text()`
  /// returns `None`. Only interpret `r` as a pointer when you know what C
  /// put in `ref` for that specific event kind; do not dereference arbitrary
  /// addresses. Raw pointer events from `decode` do NOT use `Raw` — they
  /// use `RefText`.
  Raw(UInt64)
}

///|
/// One kit event delivered to `Host.emit` (or decoded with `Event::decode` /
/// constructed directly in tests): the source `node` (borrowed handle), its
/// `kind`, decoded `ref`, and two numeric `Double` payload fields `a` and `b`.
///
/// Payload meaning of `ref`, `a` and `b` is determined by `kind` — see the
/// per-variant documentation on `EventKind` and typed helpers `ev.key()`,
/// `ev.gesture()`, `ev.text()`, `ev.token()`, `ev.a11y()`, `ev.scroll()` and
/// `ev.from_touch()`. Common numeric shortcuts: `ev.a.to_int()` extracts an
/// `Int` when `a` holds bitmask/flag/index codes (such as `Key` modifier bits
/// or `Scroll` action).
///
/// Lifetime and copying: `Event::decode` copies string payloads into `String`
/// (including `Key`/`KeyRelease`/`Gesture` and raw pointer `Press`/`Release`/
/// `Double`/`Motion`/`Enter`/`Leave`/`Wheel` C strings, synchronously during
/// `emit`) and `A11yRequest` fields into a MoonBit struct before returning, so
/// an `Event` can safely be pushed into an `Array[Event]` and read later for
/// its `kind`, `a`, `b` and `ref` strings/structs — with two caveats:
/// 1. `node` is always a **borrowed** handle (`owned = false`): never free it
///    via `node.free()` (it returns `false`), and do not call methods on it
///    once the underlying C node has been freed. For shortcut `Call` events
///    from `Context::bind` (and some menu/tray `Call`s) C passes a NULL node,
///    which produces a borrowed `node` handle wrapping NULL (`node.kind()`
///    returns `""`); rely on `token()` instead of `node` there.
/// 2. `EventRef::Raw(r)` stores only raw integer pointer bits (`r`), not a
///    copy of whatever C memory `r` pointed to — `decode` now produces `Raw`
///    only for non-string refs such as `Toggle` item refs and manual `Click`
///    raw refs (not for raw pointer `Press`/`Motion`/etc., which are `RefText`).
///
/// `pub(all)` fields also allow building `Event` literals directly in tests
/// (pass any valid `Node` for `node`); helpers read `ref` and `kind` as
/// documented per method.
pub(all) struct Event {
  /// The node the event is about (borrowed handle, `owned = false`; `.free()`
  /// returns `false`). Use only while that C node is alive. For `Context::bind`
  /// shortcut `Call` events C passes NULL and `node.kind()` returns `""`.
  node : Node
  /// The event kind (`EventKind`), determining how to interpret `ref`, `a`
  /// and `b`. Compare via `match` patterns or `kind.to_int()`.
  kind : EventKind
  /// The decoded `ref` field as an `EventRef` (strings and `A11yRequest`
  /// structs copied during `Event::decode`; non-string refs like `Toggle`
  /// item pointers kept as `Raw` bits).
  ref : EventRef
  /// First numeric `Double` payload (`BKHost.emit` `a`). Examples: `Change`
  /// numeric value / class code, `Key`/`KeyRelease` modifier bits (use
  /// `a.to_int()`), `Press`/`Motion` node-local x, `Gesture` amount, `Configure`
  /// width, `Scroll` action code (`0`/`1`/`2`), `Area` area child index,
  /// `Move` old index. Depends on `kind`.
  a : Double
  /// Second numeric `Double` payload (`BKHost.emit` `b`). Examples:
  /// `Configure` height, `Press`/`Motion` node-local y, `Scroll` value
  /// (fraction or unit/page count), `Wheel` exact pixel delta (`0` for plain
  /// wheel notches), `Toggle`/`Area`/`Move` secondary value. Often `0.0`;
  /// meaning depends on `kind` (see `EventKind`).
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
/// Decodes a raw `BKHost.emit` callback payload into an `Event`. Mostly used
/// internally by `Host` (installed via `Context::set_host`) to turn C callback
/// arguments into typed `@kit` values, and directly in tests or custom bridges.
/// Normal application code receives an already-built `Event` in `Host.emit`
/// and does not call `decode` itself.
///
/// Parameters:
/// - `node`: an `@bui.Node` handle (`@kit.Node` -> `.raw()` gives one). Wrapped
///   with `owned = false` in `Event.node` — the returned `Event.node` is always
///   **borrowed** even if `node` was owned, so `ev.node.free()` returns `false`.
/// - `kind_int`: C `BK_EV_*` kind integer (`1..26` map to named `EventKind`
///   variants via `EventKind::from_int`; anything else -> `Unknown(kind_int)`).
/// - `r`: raw C `void* ref` pointer value as `UInt64` (`0UL` = NULL). How it
///   is interpreted depends on `kind`:
///   - `Key`, `KeyRelease`, `Gesture`, and raw pointer kinds `Press`, `Release`,
///     `Double`, `Motion`, `Enter`, `Leave`, `Wheel`: `0UL` -> `RefNone`;
///     non-zero `r` is treated as a NUL-terminated UTF-8 C string pointer and
///     read/copied via `@bui.cstr_from_raw` into `RefText` (so `r` **must** be
///     a valid readable C string address or `0UL` for these kinds — never pass
///     arbitrary integers to them). C `raw_event` formats `"mods button"` for
///     `Press`/`Release`/`Double`/`Motion`/`Enter`/`Leave` (`"0 1"` with
///     `a = 0, b = 0` for `Enter`/`Leave` which pass NULL event details and
///     `mods = 0, button = 1`) and `"mods button phase lx ly"` (`"%d %d %d %d
///     %d"`) for `Wheel`.
///   - `Call`: `r` is treated as an opaque token value (not dereferenced) and
///     becomes `Token(r.to_int())` (including `Token(0)` for `r = 0UL`).
///   - `A11yAction`: `0UL` -> `RefNone`; non-zero `r` is read as a C
///     `BKA11yRequest*` pointer (`@bui.a11y_request_from_raw`) and its fields
///     copied into `RefA11y` (or `RefNone` if invalid/null); `r` must be a
///     valid `BKA11yRequest*` during the call or `0UL`.
///   - all other kinds (including `Toggle` and `Click`): `0UL` -> `RefNone`;
///     non-zero `r` -> `Raw(r)` storing only the integer bits (C memory is
///     **not** read or copied, so opaque `Toggle` `MbRefRec*` item pointers
///     are never mistaken for C strings).
/// - `a`, `b`: `Double` numeric payload fields forwarded verbatim.
///
/// Lifetime: string and `A11yRequest` payloads are deep-copied before return,
/// so they remain valid after C's callback buffer/string goes away. Pure
/// decoding — no C event is emitted and no state on `node` is modified.
///
/// Example:
/// ```mbt nocheck
/// let node = Node::new(NodeKind::Text).unwrap()
/// let raw_ref = @bui.cstr_alloc("s\tReturn")
/// let ev = Event::decode(node.raw(), @bui.BK_EV_KEY, raw_ref, MOD_SHIFT.to_double(), 0.0)
/// @bui.cstr_free(raw_ref)
/// match ev.key() {
///   Some(info) => {
///     let typed = info.text
///     let is_return = info.is_enter()
///     let _ = (typed, is_return)
///   }
///   None => ()
/// }
/// let call_ev = Event::decode(node.raw(), @bui.BK_EV_CALL, 42UL, 0.0, 0.0)
/// let call_token = call_ev.token()
/// let _ = call_token
/// let _ = ev.node.free()
/// let _ = node.free()
/// ```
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
    EventKind::Key
    | EventKind::KeyRelease
    | EventKind::Gesture
    | EventKind::Press
    | EventKind::Release
    | EventKind::Double
    | EventKind::Motion
    | EventKind::Enter
    | EventKind::Leave
    | EventKind::Wheel =>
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
/// Extracts a `KeyInfo` (`text` and `keysym`) from a `Key` / `KeyRelease` event
/// whose `ref` is `EventRef::RefText` (for example `Event::decode` output on
/// `EventKind::Key` or `EventKind::KeyRelease`).
///
/// Parsing rule: C packs `Key` `ref` as `"text\tkeysym"` and `KeyRelease` as
/// `"\tkeysym"`. This method splits `s` at the **last** tab character (`'\t'`)
/// so tab characters typed into `text` are preserved (`text` = characters
/// before last tab, `keysym` = characters after last tab). If `s` contains
/// **no** tab character it returns `Some({ text: s, keysym: "" })` (it does
/// not return `None` or treat the whole string as keysym).
///
/// Returns `None` only when `self.ref` is not `RefText` (for instance `RefNone`
/// when C `ref` was NULL on a `Key` event, or `Token`/`Raw`/`RefGesture`).
/// Note this method matches on `self.ref` and does not check `self.kind`:
/// calling it on a `Gesture` event (whose `ref` is also `RefText`) would return
/// `Some({ text: "<mods kind x y string>", keysym: "" })` — so call it on
/// `Key`/`KeyRelease` and use `ev.gesture()` for `Gesture`. Returned
/// `text`/`keysym` strings are freshly built/copied MoonBit strings.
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
/// Decodes `GestureInfo` (`mods`, `kind`, node-relative `x`/`y` centre in
/// pixels) for a `Gesture` event. Remember the scale/rotation amount is **not**
/// in `GestureInfo` — read `ev.a` on the `Event`.
///
/// Handles two `EventRef` cases (matching `self.ref`, without checking
/// `self.kind`):
/// - `EventRef::RefGesture(g)`: returns `Some(g)` directly (manual literal case).
/// - `EventRef::RefText(s)` (the variant `Event::decode` produces for `Gesture`):
///   parses C format `"mods kind x y"` by splitting `s` on single space `" "`,
///   requiring at least 4 fields, parsing `parts[0]` as `mods : Int` and
///   `parts[1]` as `kind : Int`, and `parts[2]`/`parts[3]` as `x`/`y` `Double`.
///   Extra fields beyond the 4th are ignored; fewer than 4 fields, repeated
///   spaces producing empty fields, or non-numeric fields return `None`.
///
/// Returns `None` for `RefNone`, `Token`, `Raw` or `RefA11y` refs and for
/// malformed strings. Returned `GestureInfo` is a plain value struct.
pub fn Event::gesture(self : Event) -> GestureInfo? {
  match self.ref {
    EventRef::RefGesture(g) => Some(g)
    EventRef::RefText(s) => parse_gesture_ref(s)
    _ => None
  }
}

///|
/// Returns the raw un-split string payload when `self.ref` is
/// `EventRef::RefText(s)` (`Some(s)`), and `None` for every other `EventRef`
/// variant (`RefNone`, `Token`, `RefGesture`, `RefA11y`, `Raw`).
///
/// On events produced by `Event::decode` that means `Some` on `Key` (raw
/// `"text\tkeysym"` including the tab — prefer `ev.key()` to split it into
/// `text`/`keysym`), `KeyRelease` (`"\tkeysym"`), `Gesture` (`"mods kind x
/// y"`, prefer `ev.gesture()`), and raw pointer events `Press`/`Release`/
/// `Double`/`Motion`/`Enter`/`Leave` (`"mods button"`, or `"0 1"` on
/// `Enter`/`Leave`) and `Wheel` (`"mods button phase lx ly"`). Returns `None`
/// on `Toggle` item refs and manual `Click` raw refs (which stay `Raw`) and
/// when C `ref` was NULL (`RefNone`). The strings were deep-copied during
/// `Event::decode` so they are safe to read at any later time. Checks `ref`
/// field without checking `kind`. Pure O(1) accessor.
pub fn Event::text(self : Event) -> String? {
  match self.ref {
    EventRef::RefText(s) => Some(s)
    _ => None
  }
}

///|
/// Returns an integer `ref` payload as `Int?` — intended for `Call` events
/// (menu items, `Context::bind` shortcut tokens, tray items), with an important
/// extra branch on `EventRef::Raw`:
///
/// - `EventRef::Token(t)` -> `Some(t)`: all `Call` events decoded by
///   `Event::decode` use `Token` (shortcut `bind` token, menu item ref token,
///   or `0` if C `ref` was NULL). `t` is `r.to_int()` of the `UInt64` token so
///   signed `Int` tokens round-trip. For `Context::bind` shortcut tokens this
///   is the exact integer passed to `ctx.bind(combo, token)`.
/// - `EventRef::Raw(r)` -> `Some(r.to_int())` too: on `Raw` refs this returns
///   the low `Int` bits of a raw pointer/value (`r` truncated via `to_int()`).
///   For `Toggle` item `ref` (opaque `MbRefRec*` pointer) or manual raw `Click`
///   refs that is **not** a meaningful application token — just pointer bits.
///   Raw pointer events (`Press`/`Motion`/etc.) decoded by `Event::decode` now
///   produce `RefText` rather than `Raw`, so `token()` returns `None` for them.
/// - All other `EventRef` variants (`RefNone`, `RefText`, `RefGesture`,
///   `RefA11y`) -> `None`.
///
/// Because `Raw` also returns `Some`, `ev.token() is Some(_)` is **not** proof
/// that an event is a shortcut/menu `Call`. Check `ev.kind` with pattern match
/// (`match ev.kind { EventKind::Call => ... }`) before dispatching tokens.
pub fn Event::token(self : Event) -> Int? {
  match self.ref {
    EventRef::Token(t) => Some(t)
    EventRef::Raw(r) => Some(r.to_int())
    _ => None
  }
}

///|
/// Returns the decoded screen-reader request for an `A11yAction` event as
/// `Some(A11yRequest)`, or `None` when `self.ref` is not `EventRef::RefA11y`
/// (including non-`A11yAction` events, or an `A11yAction` event whose C `ref`
/// pointer was NULL so `decode` produced `RefNone`).
///
/// On `Event::decode`-produced events this corresponds to `EventKind::A11yAction`
/// with non-null `BKA11yRequest*`. The returned `A11yRequest` (`id`, `action`,
/// `num`, `text`) is a copied MoonBit struct (`text` is `None` when C `text`
/// was NULL, `Some(s)` when non-NULL) and is safe to read and keep after the
/// callback returns. For host subtrees (`EventKind::A11yAction` doc), apply
/// the requested action to your own content using `req.action` (`@bui.BK_A11Y_*`
/// code), `req.id` (your subtree key), and `req.num`/`req.text` (where `None`
/// `text` on `SET_VALUE` selects numeric `num` on your own content as you see
/// fit), and keep `a11y_set_subtree` updated. Pure accessor (checks `ref`,
/// not `kind`).
pub fn Event::a11y(self : Event) -> A11yRequest? {
  match self.ref {
    EventRef::RefA11y(req) => Some(req)
    _ => None
  }
}

///|
/// Returns `true` when the kit generated this event from a touch screen
/// contact (carrying `MOD_FROM_TOUCH` = `64`, C `BK_FROM_TOUCH`), and `false`
/// otherwise. Hosts never pass `MOD_FROM_TOUCH` in input `mods` themselves —
/// the kit adds it to events it synthesizes from `Context::touch` contacts.
///
/// Exactly which fields are inspected per `self.kind` (the kind check **is**
/// applied here):
/// - `EventKind::Key` or `EventKind::KeyRelease`: `(self.a.to_int() &
///   MOD_FROM_TOUCH) != 0` (checks bit 64 in numeric `a` modifier field).
/// - `EventKind::Gesture`: checks `mods` inside the gesture payload — for
///   `RefGesture(g)` uses `g.mods`, for `RefText(s)` parses `s` with
///   `parse_gesture_ref` and checks its `mods` (`false` if parse fails), and
///   `false` for other `ref` variants.
/// - All other `EventKind`s (including raw pointer `Press`/`Motion` and
///   `Change` from touch): returns `false` — even though kit also sets
///   `BK_FROM_TOUCH` in pointer mods in C, raw pointer mods are inside the C
///   `ref` string (now copied into `RefText` by `decode`, as leading `mods`
///   text which this helper does not parse for pointer kinds) and `a` is
///   local x, so this helper still does not report touch for those kinds.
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
/// Decodes a scrollbar request for `EventKind::Scroll` events, returning
/// `Some(ScrollInfo { kind, value })` or `None` on any other event kind.
///
/// Unlike `key()`/`gesture()`/`text()`/`token()`/`a11y()` (which look at `ref`),
/// `scroll()` **does check `self.kind`**: it first pattern-matches `self.kind`
/// against `EventKind::Scroll`, and only then builds:
/// - `kind`: `ScrollKind` from `self.a.to_int()` — `0` -> `ScrollKind::MoveTo`,
///   `1` -> `ScrollKind::Units`, `2` -> `ScrollKind::Pages`, any other integer
///   -> `ScrollKind::Unknown(code)`.
/// - `value`: `self.b` (`Double`) — target fraction (`0.0..1.0`) when `kind` is
///   `MoveTo`, or signed delta count in units/pages when `kind` is `Units` or
///   `Pages`.
///
/// Returns `None` for `EventKind::View` (use `ev.node.get_num("xfirst")` etc.
/// for view fraction notifications) and all other non-`Scroll` kinds. Pure
/// read, allocates only the `ScrollInfo` value. Use `scroll()` when handling
/// `Scrollbar` node events to avoid manual `a`/`b` reinterpretation.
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
