// `@html`: virtual element tree, attributes/event handlers and the public
// element constructors (the 117 constructors live in `elements_gen.mbt`).

///|
/// Payload delivered to an `(EventData) -> @cmd.Cmd` event handler.
///
/// The runtime converts native kit/widget events into these values before
/// invoking `Attrs` handlers. Typed `Emit[T]` helpers (`Attrs::on_mouse`,
/// `Attrs::on_text`, etc.) and typed element parameters such as `input(on_input=...)`
/// pattern-match the variant they expect and return `@cmd.none` for any other
/// variant, so matching the right payload shape matters:
///
/// - `focus`, `blur`, `mouseenter` and `mouseleave` deliver `NoData`.
/// - `click`, `dblclick`, `mousedown`, `mouseup`, `mousemove`, `contextmenu` and
///   `pointerdown`/`pointermove`/`pointerup` deliver `MouseData`.
/// - `keydown` and `keyup` deliver `KeyData`.
/// - `scroll` and `wheel` deliver `ScrollData`.
/// - Native `input` and `change` events deliver `TextData`: text controls pass
///   their text, range/number/select controls pass their string value, and
///   checkbox/radio controls pass `"true"` or `"false"` (not `BoolData`).
/// - `magnify` gestures deliver `DoubleData`.
///
/// There are no built-in extractor methods on `EventData`; pattern-match with
/// `match` (or use the typed `Attrs::on_*` helpers) to read a payload.
///
/// Example:
/// ```mbt nocheck
/// let handle : (EventData) -> @cmd.Cmd = fn(data : EventData) -> @cmd.Cmd {
///   match data {
///     MouseData(m) => {
///       ignore(m.offset_pos().x)
///       @cmd.none
///     }
///     KeyData(k) => {
///       ignore(k.key())
///       @cmd.none
///     }
///     TextData(text) => {
///       ignore(text.length())
///       @cmd.none
///     }
///     _ => @cmd.none
///   }
/// }
/// let attrs = Attrs::build().on_click(handle).on_input(handle)
/// ignore(attrs.dispatch("input", TextData("abc")).length() == 1)
/// ignore(attrs.has_handler("click"))
/// ```
pub(all) enum EventData {
  /// Event carries no payload (`focus`, `blur`, `mouseenter`, `mouseleave`).
  NoData
  /// Pointer/mouse position payload (`click`, `mousedown`, `mousemove`, etc.).
  /// Read coordinates with `Mouse::offset_pos()`, `Mouse::client_pos()` and
  /// `Mouse::screen_pos()` (fields are not directly public).
  MouseData(@common.Mouse)
  /// Keyboard payload for `keydown`/`keyup`. Read `key()` (logical key such as
  /// `"Enter"` or `"a"`) and `code()` (keysym), plus modifier getters such as
  /// `ctrl_key()`, `shift_key()`, `alt_key()` and `meta_key()`.
  KeyData(@common.Keyboard)
  /// Scroll/wheel payload for `scroll` and `wheel`; read scroll position via
  /// `Scroll::offset_pos()` and extents via `Scroll::width()`/`Scroll::height()`.
  ScrollData(@common.Scroll)
  /// String payload from `input`/`change` events: text content for text inputs,
  /// `"true"`/`"false"` for checkbox/radio, and the formatted value for
  /// range/number/select controls. Handled by `Attrs::on_text`.
  TextData(String)
  /// Boolean payload handled by `Attrs::on_bool`. Built-in native dispatch does
  /// not currently emit `BoolData` (checkbox/radio state arrives as
  /// `TextData("true")`/`TextData("false")`); use it when passing boolean
  /// payloads explicitly via `Attrs::dispatch`.
  BoolData(Bool)
  /// Numeric payload emitted by `magnify` gesture events; handled by
  /// `Attrs::on_double`.
  DoubleData(Double)
  /// Viewport size payload (`width` and `height` in pixels, in `Double`). Built-in
  /// `Session` dispatch does not currently emit `ViewportData`; handle it in a
  /// custom `EventData` match when dispatched explicitly.
  ViewportData(@common.Viewport)
}

///|
/// Attributes of an element: a typed style, identifier/class/title fields,
/// visibility flag, arbitrary key/value attributes and event handlers.
///
/// All builder and event-registration methods on `Attrs` are copy-on-write: they
/// return a new `Attrs` value and leave the receiver's fields and arrays
/// untouched (they never call in-place array mutation). `values` and `handlers`
/// are public `Array` references shared by struct-copy updates such as
/// `{ ..self, ... }`, so mutating those arrays directly is visible to other
/// copies; prefer the builder methods (or `copy()` to duplicate the arrays).
///
/// Use `@style.Style` via `style` / `Attrs::with_style` (or element `style?`
/// parameters) for live styling. String entries in `values` (including a raw
/// `"style"` string set through `Attrs::style` or `Attrs::style_attr`) are read by
/// specific runtime attribute lookups and serialized by `Html::render_to_string`,
/// but raw CSS strings are not parsed by the typed style engine.
///
/// Most element constructors accept `attrs? : Attrs` and combine it with their
/// named parameters via `base_attrs.merge(attrs)` — so `attrs` is `other` in
/// `merge` and overrides `id`/`title`/`inner_html`/`style` while keeping both
/// sets of event handlers and appending `other`'s `values` after `self`'s.
pub(all) struct Attrs {
  /// Optional typed `@style.Style` patch interpreted by layout and paint.
  /// `Attrs::with_style` merges into this field; `Html::render_to_string` does
  /// not serialize it as a CSS string.
  style : @style.Style?
  /// Optional element `id` attribute; rendered as `id="..."` when `Some`.
  id : String?
  /// Optional space-separated CSS class list; rendered as `class="..."` when `Some`.
  class_name : String?
  /// Optional `title` attribute; rendered as `title="..."` when `Some`.
  title : String?
  /// Whether the element has the `hidden` flag. Applies UA `display: none` and
  /// `visibility: hidden` defaults (an explicit `display` in `style` can override
  /// `display: none`) and emits bare ` hidden` in `render_to_string`. A string
  /// `"hidden"` entry in `values` does not set this flag.
  hidden : Bool
  /// Optional raw inner HTML. Only used by `Html::render_to_string`, where
  /// non-`None` replaces serialized child nodes without escaping. Never parsed
  /// into layout/paint nodes and never trusted for untrusted user input.
  inner_html : String?
  /// Extra `(key, value)` attributes. `set_str` sets the value at every existing
  /// matching key position (appending new keys at the end); `merge` concatenates
  /// `values` arrays so duplicate keys can exist. `get` returns the last match
  /// and `render_to_string` emits each key once at its first position with that
  /// last value.
  values : Array[(String, String)]
  /// Event handlers as `(event_name, handler)` pairs in registration order.
  /// Multiple handlers may share a `name`; `dispatch` runs all of them.
  handlers : Array[(String, (EventData) -> @cmd.Cmd)]
}

///|
/// Creates an empty `Attrs` value: `style`/`id`/`class_name`/`title`/`inner_html`
/// are `None`, `hidden` is `false`, and `values` and `handlers` are empty arrays.
/// This is the starting point for building attributes to pass via an element
/// constructor's `attrs?` parameter or `element`/`node`.
///
/// Example:
/// ```mbt nocheck
/// let card = Attrs::build()
///   .with_id("card-1")
///   .with_class("card")
///   .with_class("elevated")
///   .with_title("Details")
///   .with_style(@style.Style::new().flex_col().gap(8.0))
/// let view = div(attrs=card, "Body")
/// ignore(view.render_to_string())
/// ```
pub fn Attrs::build() -> Attrs {
  {
    style: None,
    id: None,
    class_name: None,
    title: None,
    hidden: false,
    inner_html: None,
    values: [],
    handlers: [],
  }
}

///|
/// Returns an empty `Attrs` value; equivalent to `Attrs::build()`. Prefer
/// `Attrs::empty()` or `Attrs::build()` depending on readability at call sites.
pub fn Attrs::empty() -> Attrs {
  Attrs::build()
}

///|
/// Returns a copy with typed style `s` merged into `self.style`: when a style
/// is already present, combines them with `old.merge(s)` (`s` wins on
/// conflicting properties while non-conflicting properties from `old` are
/// kept); otherwise sets `style` to `Some(s)`.
///
/// Unlike `Attrs::style` / `Attrs::style_attr` (which write raw CSS strings into
/// `values` for `render_to_string`), `with_style` affects layout and paint.
pub fn Attrs::with_style(self : Attrs, s : @style.Style) -> Attrs {
  { ..self, style: Some(self.style_merged(s)) }
}

///|
fn Attrs::style_merged(self : Attrs, s : @style.Style) -> @style.Style {
  match self.style {
    Some(old) => old.merge(s)
    None => s
  }
}

///|
/// Returns a copy with element `id` set to `Some(v)`, replacing any previous
/// `id`. Identical to `Attrs::id`.
pub fn Attrs::with_id(self : Attrs, v : String) -> Attrs {
  { ..self, id: Some(v) }
}

///|
/// Returns a copy with `v` appended to `class_name` separated by a space
/// (or set to `v` when `class_name` is `None` or empty). Never replaces existing
/// classes. Use `Attrs::class` to replace the whole class list instead.
///
/// Example:
/// ```mbt nocheck
/// let a = Attrs::build().with_class("btn").with_class("primary")
/// let replaced = a.class("plain")
/// ignore(a.class_name.unwrap() == "btn primary")
/// ignore(replaced.class_name.unwrap() == "plain")
/// ```
pub fn Attrs::with_class(self : Attrs, v : String) -> Attrs {
  let merged = match self.class_name {
    Some(old) => if old.length() > 0 {
      old + " " + v
    } else {
      v
    }
    None => v
  }
  { ..self, class_name: Some(merged) }
}

///|
/// Returns a copy with `title` set to `Some(v)`, replacing any previous `title`.
/// Identical to `Attrs::title`.
pub fn Attrs::with_title(self : Attrs, v : String) -> Attrs {
  { ..self, title: Some(v) }
}

///|
/// Returns a copy with `hidden` set to `self.hidden || v`: passing `true` sets
/// it, passing `false` leaves it unchanged (sticky-OR semantics). Use
/// `Attrs::hidden` to assign `hidden` directly and clear it with `false`.
pub fn Attrs::with_hidden(self : Attrs, v : Bool) -> Attrs {
  { ..self, hidden: self.hidden || v }
}

///|
/// Returns a copy with string attribute `key` set to `value` in `values`.
/// If `values` already has duplicate entries for `key` (e.g. after `merge`),
/// sets every matching entry to `value` in place (length and positions
/// unchanged, so duplicates remain in `values` while `render_to_string`
/// serializes `key` once); appends `(key, value)` at the end if `key` is absent.
/// The `self.values` array is not mutated.
///
/// This writes to `values`, not to the typed fields: `set_str("id", v)` leaves
/// `attrs.id` as `None` (use `with_id` or `id` for the `id` field). Keys are
/// matched case-sensitively by exact string equality.
///
/// Example:
/// ```mbt nocheck
/// let a = Attrs::build()
///   .attribute("role", "button")
///   .data_set("row", "3")
///   .value_prop("start")
/// let b = a.set_str("role", "menuitem").set_str("aria-label", "Item")
/// ignore(a.get("role") == Some("button"))
/// ignore(b.get("role") == Some("menuitem"))
/// ignore(b.has("data-row"))
/// ignore(b.get("value") == Some("start"))
/// ```
pub fn Attrs::set_str(self : Attrs, key : String, value : String) -> Attrs {
  let out : Array[(String, String)] = []
  let mut replaced = false
  for i = 0; i < self.values.length(); i = i + 1 {
    let (k, v) = self.values[i]
    if k == key {
      out.push((key, value))
      replaced = true
    } else {
      out.push((k, v))
    }
  }
  if !replaced {
    out.push((key, value))
  }
  { ..self, values: out }
}

///|
/// Sets string attribute `key` to the literal string `"true"` or `"false"` via
/// `set_str` — it does not use HTML presence-only attribute semantics. Setting
/// `false` keeps the key in `values` (`has(key)` stays `true` and
/// `render_to_string` writes `key="false"`).
///
/// How a boolean flag is read depends on the runtime consumer of that key:
/// - `disabled` is treated as disabled when its value is `"true"` or `"disabled"`
///   (`aria-disabled` is true only when `"true"`).
/// - `stop_propagation` and `stop_plain_keydown` are active when their value is
///   `"true"` (which `set_bool(key, true)` writes).
/// - Native control flags read via `attr_bool_true`/`attr_bool_opt` (such as
///   `checked`, `read_only`/`readonly` and `selected`) treat any present value
///   other than `"false"`, `"0"` or `"off"` as true. `set_bool(key, false)`
///   writes `"false"`, so it works correctly with those consumers.
///
/// Example:
/// ```mbt nocheck
/// let t = Attrs::build().set_bool("disabled", true)
/// let f = t.set_bool("disabled", false)
/// ignore(t.get("disabled") == Some("true"))
/// ignore(f.get("disabled") == Some("false"))
/// ignore(f.has("disabled"))
/// ```
pub fn Attrs::set_bool(self : Attrs, key : String, value : Bool) -> Attrs {
  self.set_str(key, if value {
    "true"
  } else {
    "false"
  })
}

///|
/// Stops events of this name from bubbling past this element after all of this
/// element's own handlers for the event have run (native equivalent of DOM
/// `event.stopPropagation()`). Pass `stop=false` to store `"false"` and disable it.
///
/// Implemented as `set_bool("stop_propagation", stop.unwrap_or(true))`. The
/// runtime bubbles from the target through parent nodes and breaks before
/// visiting the parent of any node with `stop_propagation == "true"`; the same
/// boundary also stops the upward `prevent_key_default` lookup walk.
pub fn Attrs::stop_propagation(self : Attrs, stop? : Bool) -> Attrs {
  self.set_bool("stop_propagation", stop.unwrap_or(true))
}

///|
/// Stops plain single-character `keydown` events (letters, digits, space and
/// punctuation whose logical `key()` has length 1, without `Ctrl`/`Alt`/`Meta`;
/// `Shift` is allowed, so uppercase letters also count) from bubbling past this
/// element to ancestor `keydown` handlers, after this element's own `keydown`
/// handlers run. Events delivered with a non-`KeyData` payload are unaffected.
///
/// Put this on `<input>` / `<textarea>` elements so typing does not trigger
/// single-letter global shortcuts on a root container, without maintaining
/// `focused_input` state or `on_focus`/`on_blur` mirrors. `Enter`, `Escape`,
/// `Tab`, arrow keys, modified chords (`Ctrl`/`Alt`/`Meta` held) and non-keydown
/// events (such as native `input`/`change` or clicks) still bubble normally.
/// Pass `stop=false` to store `"false"` and disable it.
///
/// Example:
/// ```mbt nocheck
/// let attrs = Attrs::build().stop_plain_keydown()
/// let field = input(id="url", attrs=attrs)
/// ignore(field.render_to_string())
/// ```
pub fn Attrs::stop_plain_keydown(self : Attrs, stop? : Bool) -> Attrs {
  self.set_bool("stop_plain_keydown", stop.unwrap_or(true))
}

///|
/// Prevents the native default key action (text insertion, native Escape
/// edit-cancel/blur, arrow caret movement, native Return confirm/blur behavior,
/// etc.) for the listed key names when `Session::key` dispatches a key for this
/// element (or a focused descendant), while still running DOM `keydown`
/// handlers and `@sub.on_key_down` subscriptions. This is the native equivalent
/// of calling `event.preventDefault()` for specific keys in a DOM `keydown`
/// listener.
///
/// Key names match either `Keyboard::key()` or the keysym (`Keyboard::code()`)
/// by exact string equality, such as `"Escape"`, `"ArrowUp"`, `"ArrowDown"`,
/// `"/"`, `"Tab"` (`"Enter"` and `"Return"` are interchangeable). Matching walks
/// from the target node up its ancestors and stops at a node whose
/// `stop_propagation` value is `"true"`. Passing `[]` stores an empty key list so
/// no key names match. The returned `Attrs` is a new value; the receiver is not
/// mutated. (Internally stored newline-delimited in `values["prevent_key_default"]`.)
///
/// Put this on a search `<input>` when the application implements layered
/// `Escape` (clear text first, then blur) or Spotlight-style arrow selection so
/// the native text widget does not consume those keys first.
///
/// Example:
/// ```mbt nocheck
/// let emit_query : @cmd.Emit[String] = @cmd.Emit(fn(text : String) -> @cmd.Cmd {
///   ignore(text)
///   @cmd.none
/// })
/// let attrs = Attrs::build().prevent_key_default(["Escape", "ArrowUp", "ArrowDown"])
/// let field = input(input_type=InputType::Search, value="initial", on_input=emit_query, attrs=attrs)
/// ignore(field.render_to_string())
/// ```
pub fn Attrs::prevent_key_default(self : Attrs, keys : Array[String]) -> Attrs {
  self.set_str("prevent_key_default", "\n" + keys.join("\n") + "\n")
}

///|
/// Returns a copy with string attribute `key` set to `value.to_string()` via
/// `set_str` (base-10 integer text, e.g. `"3"`, `"-1"`). Used by generated
/// integer attribute setters and `value_int`.
pub fn Attrs::set_int(self : Attrs, key : String, value : Int) -> Attrs {
  self.set_str(key, value.to_string())
}

///|
/// Returns the value of the last entry in `values` whose key equals `key`
/// (scanning from index 0 to the end, overwriting on each match), or `None`
/// when `key` is absent. Because `merge` concatenates `values` arrays, `get`
/// normally observes `other`'s value after `base.merge(other)`. Keys are
/// case-sensitive and values are returned verbatim (including `"false"`).
pub fn Attrs::get(self : Attrs, key : String) -> String? {
  let mut out : String? = None
  for i = 0; i < self.values.length(); i = i + 1 {
    let (k, v) = self.values[i]
    if k == key {
      out = Some(v)
    }
  }
  out
}

///|
/// Whether at least one entry with key `key` exists in `values`. Equivalent to
/// `self.get(key) is Some(_)`, so `has("disabled")` is `true` even when the
/// stored value is `"false"`.
pub fn Attrs::has(self : Attrs, key : String) -> Bool {
  self.get(key) is Some(_)
}

///|
/// Combines `self` and `other` into a new `Attrs` (neither receiver is mutated):
///
/// - `style`: if both are `Some`, merges with `a.merge(b)` (`other`'s conflicting
///   properties win); if only one is `Some`, uses it; if both `None`, `None`.
/// - `id`, `title`, `inner_html`: `other`'s value when `Some`, else `self`'s.
/// - `class_name`: when both are `Some(a)` and `Some(b)`, joins them as
///   `a + " " + b`; if only one is `Some`, uses it; if both `None`, `None`.
/// - `hidden`: `self.hidden || other.hidden` (merging never clears `hidden`).
/// - `values`: array concatenation `self.values + other.values` — entries are
///   not deduplicated. When both contain the same key, both `get` and
///   `render_to_string` observe `other`'s (last) value (`render_to_string` emits
///   the key once at its first position). Follow with `set_str(key, v)` to set
///   all duplicates to `v` in place (array length unchanged).
/// - `handlers`: array concatenation `self.handlers + other.handlers`, so
///   handlers for the same event from both sides are all kept and run in
///   `self`-then-`other` order on `dispatch`.
///
/// Element constructors call `element_attrs.merge(user_attrs)`, passing their
/// named-parameter attributes as `self` and the `attrs?` argument as `other`.
///
/// Example:
/// ```mbt nocheck
/// let base = Attrs::build()
///   .with_id("base-id")
///   .with_class("card")
///   .set_str("data-k", "a")
///   .on_cmd("click", @cmd.none)
/// let extra = Attrs::build()
///   .with_id("extra-id")
///   .with_class("wide")
///   .set_str("data-k", "b")
///   .on_cmd("click", @cmd.none)
/// let merged = base.merge(extra)
/// ignore(merged.id == Some("extra-id"))
/// ignore(merged.class_name == Some("card wide"))
/// ignore(merged.get("data-k") == Some("b"))
/// ignore(merged.dispatch("click", NoData).length() == 2)
/// ```
pub fn Attrs::merge(self : Attrs, other : Attrs) -> Attrs {
  {
    style: match (self.style, other.style) {
      (Some(a), Some(b)) => Some(a.merge(b))
      (Some(a), None) => Some(a)
      (None, Some(b)) => Some(b)
      (None, None) => None
    },
    id: match other.id {
      Some(_) => other.id
      None => self.id
    },
    class_name: match (self.class_name, other.class_name) {
      (Some(a), Some(b)) => Some(a + " " + b)
      (None, Some(b)) => Some(b)
      _ => self.class_name
    },
    title: match other.title {
      Some(_) => other.title
      None => self.title
    },
    hidden: self.hidden || other.hidden,
    inner_html: match other.inner_html {
      Some(h) => Some(h)
      None =>
        match self.inner_html {
          Some(h) => Some(h)
          None => None
        }
    },
    values: self.values + other.values,
    handlers: self.handlers + other.handlers,
  }
}

///|
/// Appends `(name, handler)` to a new `handlers` array and returns a struct
/// copy (`{ ..self, handlers: self.handlers + [(name, handler)] }`), leaving
/// `self.handlers` untouched. Backs all `on_*` handler registration methods
/// and the generated `Attrs::on_<event>(handler)` methods in `attrs_gen.mbt`.
fn Attrs::add_handler(
  self : Attrs,
  name : String,
  handler : (EventData) -> @cmd.Cmd
) -> Attrs {
  { ..self, handlers: self.handlers + [(name, handler)] }
}

///|
/// Registers `cmd` to run whenever event `name` is dispatched on this `Attrs`,
/// ignoring the `EventData` payload entirely. Appends to `handlers` via
/// `add_handler` (copy-on-write) and returns the new `Attrs`; existing handlers
/// for the same event are kept and also run.
///
/// Contrast the ways to attach an event handler:
/// - Element named parameters of type `@cmd.Cmd` — `on_click` on `button`/`div`/
///   `li`/`ul`, `on_submit` on `form`, `on_cancel` on `dialog` — call `on_cmd`
///   and produce the same `Cmd` on every event.
/// - Generated method `attrs.on_click(handler)` (and the other `on_<event>`
///   methods in `attrs_gen.mbt`) takes `(EventData) -> @cmd.Cmd` and receives
///   the full `EventData` payload (for runtime `click`, `MouseData(m)`).
/// - Typed helpers like `on_mouse`/`on_key`/`on_text` take an `Emit[T]` and feed
///   it the matching payload variant, or return `@cmd.none` on mismatch.
///
/// Example:
/// ```mbt nocheck
/// let save = @cmd.batch([@cmd.none])
/// let a = Attrs::build().on_cmd("click", save).on_cmd("keydown", save)
/// ignore(a.dispatch("click", NoData).length() == 1)
/// ignore(a.dispatch("click", TextData("payload ignored")).length() == 1)
/// ignore(a.dispatch("change", NoData).length() == 0)
/// ```
pub fn Attrs::on_cmd(self : Attrs, name : String, cmd : @cmd.Cmd) -> Attrs {
  self.add_handler(name, fn(_data) { cmd })
}

///|
/// Registers a handler for event `name` that calls `emit.run(m)` when dispatched
/// with `MouseData(m)` and returns `@cmd.none` for every other `EventData`
/// variant. Appends to `handlers` without removing existing handlers (an
/// `@cmd.none` mismatch still produces one `Cmd` entry in `dispatch`'s result
/// array and `has_handler(name)` stays `true`).
///
/// Construct an `@cmd.Emit[@common.Mouse]` value with
/// `@cmd.Emit(fn(m : @common.Mouse) -> @cmd.Cmd { ... })` or use
/// `some_emit.map(...)` to adapt an existing emitter's message type.
/// Generated named parameters `on_mousedown` and `on_mouseup` on `div` and
/// `canvas` call this method (unlike the generated `Attrs::on_mousedown(handler)`
/// method in `attrs_gen.mbt`, which takes `(EventData) -> @cmd.Cmd`).
///
/// Example:
/// ```mbt nocheck
/// let last_x : Ref[Double] = Ref(0.0)
/// let emit_move : @cmd.Emit[@common.Mouse] = @cmd.Emit(fn(m : @common.Mouse) -> @cmd.Cmd {
///   last_x.val = m.offset_pos().x
///   @cmd.none
/// })
/// let pos : @common.Pos = { x: 12.5, y: 4.0 }
/// let m = @common.Mouse::new(screen=pos, offset=pos, client=pos)
/// let attrs = Attrs::build().on_mouse("mousedown", emit_move)
/// ignore(attrs.dispatch("mousedown", MouseData(m)).length() == 1)
/// ignore(last_x.val == 12.5)
/// ignore(attrs.dispatch("mousedown", NoData).length() == 1)
/// ignore(last_x.val == 12.5)
/// ```
pub fn Attrs::on_mouse(self : Attrs, name : String, emit : @cmd.Emit[@common.Mouse]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      MouseData(m) => emit.run(m)
      _ => @cmd.none
    }
  })
}

///|
/// Registers a handler for event `name` that calls `emit.run(k)` when dispatched
/// with `KeyData(k)` and returns `@cmd.none` for other payload variants. Backs
/// typed element `on_keydown`/`on_keyup` named parameters such as
/// `div(on_keydown=emit)`. To register `(EventData) -> @cmd.Cmd` instead, use
/// the generated `Attrs::on_keydown(handler)` method.
pub fn Attrs::on_key(self : Attrs, name : String, emit : @cmd.Emit[@common.Keyboard]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      KeyData(k) => emit.run(k)
      _ => @cmd.none
    }
  })
}

///|
/// Registers a handler for event `name` that calls `emit.run(s)` when dispatched
/// with `ScrollData(s)` and returns `@cmd.none` for other payload variants.
/// Backs typed element `on_scroll` named parameters such as `div(on_scroll=emit)`
/// (and also matches `"wheel"` if given `name="wheel"`, which delivers
/// `ScrollData`).
///
/// Named `on_scroll_emit` on `Attrs` to avoid colliding with the generated
/// `Attrs::on_scroll(handler : (EventData) -> @cmd.Cmd)` method in `attrs_gen.mbt`.
pub fn Attrs::on_scroll_emit(self : Attrs, name : String, emit : @cmd.Emit[@common.Scroll]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      ScrollData(s) => emit.run(s)
      _ => @cmd.none
    }
  })
}

///|
/// Registers a handler for event `name` that calls `emit.run(t)` when dispatched
/// with `TextData(t)` and returns `@cmd.none` for other payload variants. Backs
/// `on_input`/`on_change` (`@cmd.Emit[String]`) named parameters on `input` and
/// `textarea`, `on_change` on `select`, and `on_close` on `dialog`.
///
/// Also works for native checkbox/radio `input` and `change` events, which
/// deliver `TextData("true")` or `TextData("false")` strings — match `"true"`
/// or compare against `"true"` in your `Emit[String]` callback rather than
/// expecting `BoolData` from those events.
pub fn Attrs::on_text(self : Attrs, name : String, emit : @cmd.Emit[String]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      TextData(t) => emit.run(t)
      _ => @cmd.none
    }
  })
}

///|
/// Registers a handler for event `name` that calls `emit.run(b)` when dispatched
/// with `BoolData(b)` and returns `@cmd.none` for other payload variants
/// (including `TextData("true")`/`TextData("false")` from native checkbox/radio
/// controls — use `on_text` for those). Registered via `Attrs::on_bool(...)`
/// on `attrs` since generated elements do not expose a `Bool` emitter parameter.
pub fn Attrs::on_bool(self : Attrs, name : String, emit : @cmd.Emit[Bool]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      BoolData(b) => emit.run(b)
      _ => @cmd.none
    }
  })
}

///|
/// Registers a handler for event `name` that calls `emit.run(d)` when dispatched
/// with `DoubleData(d)` and returns `@cmd.none` for other payload variants.
/// Suitable for `"magnify"` gesture events (which carry `DoubleData(amount)`)
/// or explicit `Attrs::dispatch` calls.
pub fn Attrs::on_double(self : Attrs, name : String, emit : @cmd.Emit[Double]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      DoubleData(d) => emit.run(d)
      _ => @cmd.none
    }
  })
}

///|
/// Returns a copy with the `id` field set to `Some(value)`, replacing any
/// previous `id` (unlike `set_str("id", ...)`, which only touches `values`).
/// When `id` is `Some`, `render_to_string` writes `id="..."` and skips any
/// `"id"` entry in `values`.
pub fn Attrs::id(self : Attrs, value : String) -> Attrs {
  { ..self, id: Some(value) }
}

///|
/// Sets `class_name` field to `Some(value)`, replacing (not appending to)
/// previous classes. Use `with_class` to append a class name, and element
/// named parameter `class? : String` for a one-off class on constructors.
/// When `class_name` is `Some`, `render_to_string` writes `class="..."` and
/// skips any `"class"` entry in `values`.
pub fn Attrs::class(self : Attrs, value : String) -> Attrs {
  { ..self, class_name: Some(value) }
}

///|
/// Returns a copy with the `title` field set to `Some(value)`, replacing any
/// previous `title`. Rendered by `render_to_string` as escaped `title="..."`,
/// and suppresses any `"title"` entry in `values`. Identical to `with_title`.
pub fn Attrs::title(self : Attrs, value : String) -> Attrs {
  { ..self, title: Some(value) }
}

///|
/// Returns a copy with `hidden` set to `value`. Unlike `with_hidden` (which
/// ORs and can only turn `hidden` on), this assigns directly so
/// `hidden(false)` clears a previously set `hidden = true`. Setting `true`
/// applies `display: none`/`visibility: hidden` defaults in layout (subject
/// to author `style` `display` override) and emits bare ` hidden` in markup.
pub fn Attrs::hidden(self : Attrs, value : Bool) -> Attrs {
  { ..self, hidden: value }
}

///|
/// Sets raw inner HTML on the `inner_html` field for `Html::render_to_string`
/// (bypasses escaping; only for trusted, developer-controlled markup — never
/// pass unsanitized user input). Serialization-only: for non-void elements,
/// `render_to_string` emits this raw string instead of the child nodes, and
/// ignores it on void elements. The layout, paint and hit-test runtime never
/// parses HTML strings into nodes — use `element`/`node`/element constructors
/// and `text` (which escapes text) for live UI.
pub fn Attrs::inner_html(self : Attrs, html : String) -> Attrs {
  { ..self, inner_html: Some(html) }
}

///|
/// Escape hatch for setting an arbitrary string attribute; equivalent to
/// `set_str(key, value)` (replaces existing `values` entries with `key` in
/// place or appends `(key, value)` if new). Generated `Attrs::<attr>` methods
/// in `attrs_gen.mbt` are typed conveniences over `set_str`/`set_bool`/`set_int`.
pub fn Attrs::attribute(self : Attrs, key : String, value : String) -> Attrs {
  self.set_str(key, value)
}

///|
/// Sets the `"data-" + name` attribute via `set_str` (e.g. `name="row"` sets
/// `data-row`). `name` is concatenated verbatim — no case conversion or name
/// validation is performed. Read back with `get("data-" + name)` or `has`.
pub fn Attrs::data_set(self : Attrs, name : String, value : String) -> Attrs {
  self.set_str("data-" + name, value)
}

///|
/// Appends a raw CSS declaration `key:value;` to the string `"style"` entry in
/// `values` (reading the current string via `get("style")`, or starting from
/// `""` when absent, and writing through `set_str`). Property names and values
/// are concatenated without validation, spacing or deduplication.
///
/// Serialization-only: this string entry is emitted by `Html::render_to_string`
/// as `style="..."`, but the layout/paint style engine only reads the typed
/// `style : @style.Style?` field. To style live UI, use `with_style` or an
/// element constructor's `style? : @style.Style` parameter instead. (Note this
/// method's name `style` is separate from `with_style`.)
pub fn Attrs::style(self : Attrs, key : String, value : String) -> Attrs {
  let old = match self.get("style") {
    Some(s) => s
    None => ""
  }
  self.set_str("style", old + key + ":" + value + ";")
}

///|
/// Replaces the raw string `"style"` entry in `values` with `value` (via
/// `set_str`). Like `Attrs::style(key, value)`, this is only serialized by
/// `Html::render_to_string` and is not parsed by the typed layout/paint style
/// engine — prefer `with_style` for live UI styling.
pub fn Attrs::style_attr(self : Attrs, value : String) -> Attrs {
  self.set_str("style", value)
}

///|
/// Sets the `"value"` string attribute in `values` from an `Int32` (via
/// `set_int("value", value)`, storing decimal digits). Useful for numeric
/// inputs or serialized form values. For live native control state, see
/// `value?` on `input` or runtime value handling.
pub fn Attrs::value_int(self : Attrs, value : Int32) -> Attrs {
  self.set_int("value", value)
}

///|
/// Sets the `"value"` string attribute in `values` to `value` via `set_str`.
/// Equivalent to the generated `Attrs::value(value)` method and used for
/// string form values on `input`/`textarea`/`select` elements (the `input`
/// constructor also offers `value? : String` directly).
pub fn Attrs::value_prop(self : Attrs, value : String) -> Attrs {
  self.set_str("value", value)
}

///|
/// Sets the `"scope"` string attribute in `values` to `value.to_attr()` via
/// `set_str` (`"row"`, `"col"`, `"rowgroup"` or `"colgroup"`). Use on `<th>`
/// cells (`Attrs::scope` or the `th(scope=...)` constructor parameter).
pub fn Attrs::scope(self : Attrs, value : Scope) -> Attrs {
  self.set_str("scope", value.to_attr())
}

///|
/// Sets the `"target"` string attribute in `values` to `value.to_attr()` via
/// `set_str` (`"_self"` for `Target::Self` or `"_blank"` for `Target::Blank`).
/// Also available directly as `target? : Target` on the `a` constructor.
pub fn Attrs::target(self : Attrs, value : Target) -> Attrs {
  self.set_str("target", value.to_attr())
}

///|
/// Invokes every handler registered under `name` in `handlers` registration
/// order, passing `data` verbatim to each, and returns a new array collecting
/// their returned `Cmd` values (in the same order). Returns `[]` when no
/// handler matches `name`.
///
/// `dispatch` does not filter by `EventData` variant — typed wrappers such as
/// `on_mouse` do their own matching and return `@cmd.none` on mismatch. Calling
/// the closures runs any immediate side effects inside them right away, but
/// `dispatch` itself only collects the returned `Cmd` values without executing
/// or draining them; `Session` is responsible for running and draining them
/// during normal event bubbling (and treats any node with `has_handler(name)`
/// as having handled the event).
///
/// Example:
/// ```mbt nocheck
/// let calls : Array[String] = []
/// let a = Attrs::build()
///   .on_click(fn(_d : EventData) -> @cmd.Cmd {
///     calls.push("first")
///     @cmd.none
///   })
///   .on_click(fn(d : EventData) -> @cmd.Cmd {
///     match d {
///       TextData(s) => calls.push("second:" + s)
///       _ => calls.push("second:other")
///     }
///     @cmd.none
///   })
/// let cmds = a.dispatch("click", TextData("hi"))
/// ignore(cmds.length() == 2)
/// ignore(calls.length() == 2)
/// ignore(a.has_handler("click"))
/// ignore(!a.has_handler("submit"))
/// ```
pub fn Attrs::dispatch(self : Attrs, name : String, data : EventData) -> Array[@cmd.Cmd] {
  let out : Array[@cmd.Cmd] = []
  for i = 0; i < self.handlers.length(); i = i + 1 {
    let (n, f) = self.handlers[i]
    if n == name {
      out.push(f(data))
    }
  }
  out
}

///|
/// Whether at least one handler is registered under event name `name` in
/// `handlers`. Does not invoke any handler; used by `Session` bubbling to skip
/// nodes with no listener for the current event name.
pub fn Attrs::has_handler(self : Attrs, name : String) -> Bool {
  for i = 0; i < self.handlers.length(); i = i + 1 {
    let (n, _) = self.handlers[i]
    if n == name {
      return true
    }
  }
  false
}

///|
/// A virtual HTML tree node consumed by the `@ui` layout/paint/input runtime
/// and by `Html::render_to_string` (debugging and snapshots).
///
/// Build trees with `text`, `node`, `fragment`, `element`, `nothing`, or the
/// typed element constructors in `elements_gen.mbt` (`div`, `button`, `input`,
/// etc.). `Html` does not derive `Eq` or `Show`; use `Html::equal` /
/// `Html::not_equal` for structural comparison and `render_to_string` to inspect.
///
/// Example:
/// ```mbt nocheck
/// let view = div(id="app", [
///   h1("Hello"),
///   button(on_click=@cmd.none, "OK"),
/// ])
/// ignore(view.render_to_string())
/// ```
pub(all) enum Html {
  /// Text node containing a string. Escaped (`&`, `<`, `>`) when serialized and
  /// never parsed as markup — safe for arbitrary user-provided strings.
  HText(String)
  /// Element node `(tag_name, attrs, children)`. Use lowercase tag names such as
  /// `"div"` for standard HTML elements. Pattern-match as `HElement(tag, a, kids)`
  /// to read the fields back.
  HElement(String, Attrs, Array[Html])
  /// Group of sibling nodes without a wrapper tag; serialized as the
  /// concatenation of its children and spliced by `Html::children_of`.
  HFragment(Array[Html])
  /// Empty node that serializes to `""` and is omitted by `Html::children_of`.
  /// Convenient in `if cond { node } else { nothing }` expressions.
  HNothing
}

///|
/// Returns the empty HTML node `HNothing` (`nothing` method). Equivalent to the
/// top-level constant `nothing`; both render to `""`.
pub fn Html::nothing() -> Html {
  HNothing
}

///|
/// Top-level constant for the empty HTML node (`HNothing`). Renders to an empty
/// string and lets conditional branches keep type `Html`:
/// `let child : Html = if show { text("on") } else { nothing }`. Note that
/// passing a bare `HNothing` as a single `Html` child still wraps it in `[self]`
/// for `IsChildren`, whereas `Html::children_of` drops it.
pub let nothing : Html = HNothing

///|
/// Creates a text node `HText(str)`. Use this (or a `String` child passed to
/// `node`/element constructors, which converts via `IsChildren` to `HText`) for
/// all dynamic strings so special characters like `<` and `&` stay literal text
/// instead of being interpreted as markup.
pub fn text(str : String) -> Html {
  HText(str)
}

///|
/// Groups `children` into `HFragment(children)` — a list of siblings rendered
/// without any surrounding tag. Nested fragments can be flattened with
/// `Html::children_of` or are concatenated directly by `Html::render_to_string`.
pub fn fragment(children : Array[Html]) -> Html {
  HFragment(children)
}

///|
/// Creates `HElement(tag, attrs, child.to_children())`: an element with tag name
/// `tag`, `attrs` used directly as-is (no implicit merging), and children
/// converted through `IsChildren`. `child` may be a `String` (becomes one
/// `HText`), a single `Html` (becomes `[child]`), an `Array[Html]` (used as the
/// child list), or `()` (becomes `[]`).
///
/// Example:
/// ```mbt nocheck
/// let from_str = node("p", Attrs::build(), "hello & bye")
/// let from_unit = node("div", Attrs::build(), ())
/// let from_html = node("section", Attrs::build(), text("child"))
/// let from_array = node("ul", Attrs::build(), [span("a"), span("b")])
/// ignore(from_str.render_to_string() == "<p>hello &amp; bye</p>")
/// ignore(from_unit.render_to_string() == "<div></div>")
/// ignore(from_html.render_to_string() == "<section>child</section>")
/// ignore(from_array.render_to_string() == "<ul><span>a</span><span>b</span></ul>")
/// ```
pub fn[C : IsChildren] node(tag : String, attrs : Attrs, child : C) -> Html {
  HElement(tag, attrs, child.to_children())
}

///|
/// Builds `f(value)` and returns it immediately — an eager Rabbita API-parity
/// helper, not a memoization cache: `memo` itself never calls `Hash` or caches
/// results across calls (`T : Hash` is retained in the signature for Rabbita
/// compatibility). Use the reactive `Val` graph for incremental view caching.
pub fn[T : Hash] memo(value : T, f : (T) -> Html) -> Html {
  f(value)
}

///|
/// Builds and returns `f(value)` eagerly, ignoring the required labeled argument
/// `by~` (`by=` of type `(T) -> Int`). Kept for Rabbita API signature parity;
/// unlike Rabbita's keyed incremental memo, `memo_by` does not cache by `by`.
pub fn[T] memo_by(value : T, f : (T) -> Html, by~ : (T) -> Int) -> Html {
  let _ = by
  f(value)
}

///|
/// Directly constructs `HElement(tag, attrs, children)` from an explicit
/// `Array[Html]` child array without converting children or merging `attrs`.
/// Used internally by all generated element constructors in `elements_gen.mbt`;
/// application code usually prefers `node` or the named constructors.
pub fn element(tag : String, attrs : Attrs, children : Array[Html]) -> Html {
  HElement(tag, attrs, children)
}

///|
/// Trait for values accepted as the child argument of `node` and of element
/// constructors' positional `child` parameter (and for `IsChildren` bounds).
///
/// Implemented in this file for exactly four types:
/// - `Html` → `[self]` (even `HNothing` becomes `[HNothing]`)
/// - `String` → `[HText(self)]`
/// - `Array[Html]` → `self`
/// - `Unit` → `[]`
///
/// `Array[String]` does not implement `IsChildren`: map strings through `text`
/// first (e.g. `items.map(text)`) when building lists of string labels.
pub trait IsChildren {
  /// Converts `Self` into an array of child `Html` nodes.
  to_children(Self) -> Array[Html]
}

///|
/// Inherent method returning `[self]` (identical to `IsChildren::to_children`
/// for `Html`). Returns a one-element array even when `self` is `HNothing`;
/// use `Html::children_of` to flatten fragments and drop `HNothing` instead.
pub fn Html::to_children(self : Html) -> Array[Html] {
  [self]
}

///|
/// `IsChildren` implementation for `Html`: a single node becomes `[self]`
/// (including `HFragment`, which stays one fragment node rather than spliced).
pub impl IsChildren for Html with fn to_children(self) {
  [self]
}

///|
/// `IsChildren` implementation for `String`: becomes a single escaped text
/// node `[HText(self)]`.
pub impl IsChildren for String with fn to_children(self) {
  [HText(self)]
}

///|
/// `IsChildren` implementation for `Array[Html]`: the array itself is used
/// directly as the element's child list.
pub impl IsChildren for Array[Html] with fn to_children(self) {
  self
}

///|
/// `IsChildren` implementation for `Unit`: `()` becomes `[]` (no children).
/// Non-void constructors still require a `child` argument, so pass `()` (or
/// use `node(tag, attrs, ())`) for a non-void element with no children; void
/// constructors such as `br()` and `hr()` have no `child` parameter at all.
pub impl IsChildren for Unit with fn to_children(_self) {
  []
}

///|
/// Serializes this virtual tree to an HTML string for debugging and snapshot
/// assertions. Live UI is rendered from nodes by the layout/paint runtime,
/// which ignores some serialization-only fields described below.
///
/// Serialization rules (all deterministic, depth-first, in child order):
/// - `HText` escapes `&` → `&amp;`, `<` → `&lt;` and `>` → `&gt;` (not quotes).
/// - `HNothing` returns `""`; `HFragment` concatenates its children's output
///   with no wrapper tag.
/// - `HElement` starts with `<tag`, then in fixed order: `id="..."` (when `id`
///   is `Some`), `class="..."` (when `class_name` is `Some`), `title="..."`
///   (when `title` is `Some`) and bare ` hidden` (when `hidden` is `true`), then
///   remaining `values` keys in first-occurrence order.
/// - Attribute values are escaped for `&`, `<`, `>` and `"`. Attribute keys from
///   `values` are written verbatim. Typed `id` (`Some`), `class` (`class_name`
///   `Some`), `title` (`Some`) and `hidden` (`true`) take precedence: they emit
///   first and matching `id`/`class`/`title`/`hidden` entries in `values` are
///   skipped (`hidden` in `values` is skipped only when typed `hidden` is
///   `true`). Duplicate keys within `values` are emitted once at their first
///   occurrence's position using the last matching value (`get(key)`'s value).
///   Values set via `set_bool` appear as `key="true"`/`key="false"`.
/// - Typed `attrs.style` (`@style.Style`) and `attrs.handlers` are NOT serialized
///   into markup. Only a `"style"` string in `values` (via `Attrs::style` or
///   `style_attr`) produces a `style="..."` attribute.
/// - Void tags (`area`, `base`, `br`, `col`, `embed`, `hr`, `img`, `input`,
///   `link`, `meta`, `source`, `track`, `wbr`) emit `<tag ...>` with no closing
///   tag, children or `inner_html`. Other tags emit `inner_html` verbatim when
///   `Some` (replacing children and bypassing escaping), else the children,
///   followed by `</tag>`.
///
/// Example:
/// ```mbt nocheck
/// let tree = fragment([
///   text("1 < 2 & 3"),
///   fragment([nothing, span(class="tag", "ok")]),
///   element("br", Attrs::build(), []),
/// ])
/// ignore(tree.render_to_string() == "1 &lt; 2 &amp; 3<span class=\"tag\">ok</span><br>")
/// ignore(tree.children_of().length() == 3)
/// ```
pub fn Html::render_to_string(self : Html) -> String {
  match self {
    HText(t) => escape_text(t)
    HNothing => ""
    HFragment(kids) => {
      let mut s = ""
      for i = 0; i < kids.length(); i = i + 1 {
        s += kids[i].render_to_string()
      }
      s
    }
    HElement(tag, attrs, kids) => {
      let mut s = "<" + tag
      match attrs.id {
        Some(v) => s += " id=\"" + escape_attr(v) + "\""
        None => ()
      }
      match attrs.class_name {
        Some(v) => s += " class=\"" + escape_attr(v) + "\""
        None => ()
      }
      match attrs.title {
        Some(v) => s += " title=\"" + escape_attr(v) + "\""
        None => ()
      }
      if attrs.hidden {
        s += " hidden"
      }
      let emitted : Map[String, Bool] = Map([])
      if attrs.id is Some(_) {
        emitted["id"] = true
      }
      if attrs.class_name is Some(_) {
        emitted["class"] = true
      }
      if attrs.title is Some(_) {
        emitted["title"] = true
      }
      if attrs.hidden {
        emitted["hidden"] = true
      }
      let last_vals : Map[String, String] = Map([])
      for i = 0; i < attrs.values.length(); i = i + 1 {
        let (k, v) = attrs.values[i]
        last_vals[k] = v
      }
      for i = 0; i < attrs.values.length(); i = i + 1 {
        let (k, _) = attrs.values[i]
        if !emitted.contains(k) {
          emitted[k] = true
          match last_vals.get(k) {
            Some(v) => s += " " + k + "=\"" + escape_attr(v) + "\""
            None => ()
          }
        }
      }
      s += ">"
      if is_void_tag(tag) {
        s
      } else {
        match attrs.inner_html {
          Some(raw) => s += raw
          None =>
            for i = 0; i < kids.length(); i = i + 1 {
              s += kids[i].render_to_string()
            }
        }
        s += "</" + tag + ">"
        s
      }
    }
  }
}

///|
fn is_void_tag(tag : String) -> Bool {
  match tag {
    "area" | "base" | "br" | "col" | "embed" | "hr" | "img" | "input" | "link" | "meta" | "source" | "track" | "wbr" =>
      true
    _ => false
  }
}

///|
fn escape_text(s : String) -> String {
  s.replace_all(old="&", new="&amp;").replace_all(old="<", new="&lt;").replace_all(old=">", new="&gt;")
}

///|
fn escape_attr(s : String) -> String {
  escape_text(s).replace_all(old="\"", new="&quot;")
}

///|
/// Expands `self` itself into a flat array of concrete (non-fragment,
/// non-empty) nodes:
/// - `HFragment(kids)` recursively concatenates `children_of` of each item.
/// - `HNothing` becomes `[]`.
/// - Any other node (`HText` or `HElement`) becomes `[self]`.
///
/// Note this operates on `self`, not on an element's child list: calling
/// `children_of` on an `HElement` returns `[self]`, not its children. To read
/// an element's direct child array, pattern-match `HElement(_, _, kids)`.
pub fn Html::children_of(self : Html) -> Array[Html] {
  match self {
    HFragment(kids) => {
      let out : Array[Html] = []
      for i = 0; i < kids.length(); i = i + 1 {
        let sub = kids[i].children_of()
        for j = 0; j < sub.length(); j = j + 1 {
          out.push(sub[j])
        }
      }
      out
    }
    HNothing => []
    _ => [self]
  }
}

// ---- Enumerations used by element signatures --------------------------------

/// Typed HTML `<input>` `type` attribute values (22 variants, deriving `Eq`).
///
/// Convert to the HTML attribute string with `InputType::to_attr()` (or pass
/// directly via `input(input_type=...)` which sets `values["type"]` from
/// `to_attr()`). To set `type` on an arbitrary `Attrs` value, use
/// `attrs.set_str("type", t.to_attr())` or the generated `attrs.type_(...)`.
/// `input(input_type=InputType::Hidden)` also triggers non-overridable
/// `display: none` in layout (`input[type=hidden]` rule), not just `hidden` styling.
///
/// Example:
/// ```mbt nocheck
/// let field = input(input_type=InputType::DateTimeLocal, name="when")
/// ignore(InputType::DateTimeLocal.to_attr() == "datetime-local")
/// ignore(InputType::Hidden.to_attr() == "hidden")
/// ignore(field.render_to_string())
/// ```
#derive(Eq)
pub(all) enum InputType {
  /// Push button (`"button"`).
  Button
  /// Checkbox (`"checkbox"`). Native `input`/`change` events deliver
  /// `TextData("true")` or `TextData("false")` (see `EventData`/`on_text`).
  Checkbox
  /// Color picker (`"color"`).
  Color
  /// Date picker (`"date"`).
  Date
  /// Local date and time picker (`"datetime-local"`).
  DateTimeLocal
  /// Email address field (`"email"`).
  Email
  /// File upload field (`"file"`).
  File
  /// Hidden field (`"hidden"`). Receives non-overridable `display: none` and
  /// `visibility: hidden` in layout regardless of typed `style`.
  Hidden
  /// Image submit button (`"image"`).
  Image
  /// Month picker (`"month"`).
  Month
  /// Numeric field (`"number"`).
  Number
  /// Password field (`"password"`).
  Password
  /// Radio button (`"radio"`). Controls with the same `name` form a radio group
  /// (checking one unchecks peers); `input`/`change` deliver `TextData` booleans.
  Radio
  /// Range slider (`"range"`).
  Range
  /// Reset button (`"reset"`).
  Reset
  /// Search field (`"search"`).
  Search
  /// Submit button (`"submit"`).
  Submit
  /// Telephone field (`"tel"`).
  Tel
  /// Single-line text field (`"text"`). Default input kind when `input_type` is
  /// omitted or unrecognized by native control mapping.
  Text
  /// Time picker (`"time"`).
  Time
  /// URL field (`"url"`).
  Url
  /// Week picker (`"week"`).
  Week
}

///|
/// Returns the lowercase HTML `type` attribute string for this variant, exactly
/// matching the string shown in each variant's doc comment (for example
/// `"button"`, `"checkbox"`, `"datetime-local"`, `"number"`, `"text"`). Pure
/// string conversion; does not modify any `Attrs`.
pub fn InputType::to_attr(self : InputType) -> String {
  match self {
    Button => "button"
    Checkbox => "checkbox"
    Color => "color"
    Date => "date"
    DateTimeLocal => "datetime-local"
    Email => "email"
    File => "file"
    Hidden => "hidden"
    Image => "image"
    Month => "month"
    Number => "number"
    Password => "password"
    Radio => "radio"
    Range => "range"
    Reset => "reset"
    Search => "search"
    Submit => "submit"
    Tel => "tel"
    Text => "text"
    Time => "time"
    Url => "url"
    Week => "week"
  }
}

/// HTML `target` browsing-context attribute values (`_self` / `_blank`).
///
/// Pass `Target` to `a(target=...)` (whose `target?` parameter has type
/// `Target`) or use `Attrs::target(value)` on any `Attrs` (e.g. links/forms
/// built with `element`/`node`). Other elements with `target?` parameters
/// (`area`, `base`) accept a `String` rather than `Target`.
#derive(Eq)
pub(all) enum Target {
  /// Open in the current browsing context (`"_self"`).
  Self
  /// Open in a new browsing context such as a new tab or window (`"_blank"`).
  Blank
}

///|
/// Returns `"_self"` for `Target::Self` and `"_blank"` for `Target::Blank`.
/// Called by `Attrs::target` and the `a` constructor's `target?` parameter.
pub fn Target::to_attr(self : Target) -> String {
  match self {
    Self => "_self"
    Blank => "_blank"
  }
}

/// HTML `scope` attribute values for table header cells (`<th>`).
///
/// Pass `Scope` to `th(scope=Scope::Col, ...)` or `Attrs::scope(value)` when
/// building table headers manually. Pure presentation/semantics hint: layout
/// and paint do not compute table header scope from this attribute.
#derive(Eq)
pub(all) enum Scope {
  /// Header applies to a row (`"row"`).
  Row
  /// Header applies to a column (`"col"`).
  Col
  /// Header applies to a row group (`"rowgroup"`).
  RowGroup
  /// Header applies to a column group (`"colgroup"`).
  ColGroup
}

///|
/// Returns the HTML `scope` attribute string: `"row"` (`Scope::Row`), `"col"`
/// (`Scope::Col`), `"rowgroup"` (`Scope::RowGroup`) or `"colgroup"`
/// (`Scope::ColGroup`). Called by `Attrs::scope` and `th(scope=...)`.
pub fn Scope::to_attr(self : Scope) -> String {
  match self {
    Row => "row"
    Col => "col"
    RowGroup => "rowgroup"
    ColGroup => "colgroup"
  }
}


///|
fn attrs_equal(a : Attrs, b : Attrs) -> Bool {
  if a.style != b.style || a.id != b.id || a.class_name != b.class_name {
    return false
  }
  if a.title != b.title || a.hidden != b.hidden || a.inner_html != b.inner_html {
    return false
  }
  if a.values.length() != b.values.length() {
    return false
  }
  for i = 0; i < a.values.length(); i = i + 1 {
    if a.values[i] != b.values[i] {
      return false
    }
  }
  // Handlers are closures; compare them by the registered event names.
  if a.handlers.length() != b.handlers.length() {
    return false
  }
  for i = 0; i < a.handlers.length(); i = i + 1 {
    if a.handlers[i].0 != b.handlers[i].0 {
      return false
    }
  }
  true
}

///|
/// Structural equality of two virtual trees. `Html` does not derive `Eq`, so
/// `==` is not defined on `Html` — use `equal` (and `not_equal`) instead.
///
/// Comparison rules:
/// - Same variant tag required (`HNothing` vs `HNothing`, `HText` by string
///   equality, `HElement` by tag name + `Attrs` + recursive child list, and
///   `HFragment` by recursive child list). Different variants are unequal even
///   if they serialize identically (e.g. `fragment([])` != `nothing`).
/// - `Attrs` fields compared include typed `style` (`@style.Style?` equality),
///   `id`, `class_name`, `title`, `hidden` and `inner_html` — this is full
///   equality, not the layout-shape-only comparison used internally for diffing.
/// - `values` are compared as ordered arrays (same length, same `(key, value)`
///   pairs in the same positions). Two `Attrs` that differ only in key order or
///   duplicate entries are unequal here.
/// - `handlers` are compared by count and the ordered sequence of event name
///   strings ONLY — handler closures are never invoked or compared, so two
///   different closures registered for `"click"` compare equal.
pub fn Html::equal(self : Html, other : Html) -> Bool {
  match (self, other) {
    (HNothing, HNothing) => true
    (HText(a), HText(b)) => a == b
    (HElement(t1, a1, k1), HElement(t2, a2, k2)) =>
      t1 == t2 && attrs_equal(a1, a2) && html_array_equal(k1, k2)
    (HFragment(k1), HFragment(k2)) => html_array_equal(k1, k2)
    _ => false
  }
}

///|
/// Negation of `Html::equal` (`!self.equal(other)`): structural inequality of
/// two virtual trees, with the same rules (including comparing handler event
/// names only, never closure identities).
pub fn Html::not_equal(self : Html, other : Html) -> Bool {
  !self.equal(other)
}

///|
fn html_array_equal(a : Array[Html], b : Array[Html]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    if !a[i].equal(b[i]) {
      return false
    }
  }
  true
}
