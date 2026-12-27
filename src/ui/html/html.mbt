// `@html`: virtual element tree, attributes/event handlers and the public
// element constructors (the 117 constructors live in `elements_gen.mbt`).

///|
/// Payload delivered to an event handler. The runtime converts kit events to
/// these values; element constructors wrap typed `Emit[T]` emitters around it.
pub(all) enum EventData {
  /// Event carries no payload (e.g. `focus`, `blur`); `click` and pointer events carry `MouseData`.
  NoData
  /// Pointer/mouse position payload.
  MouseData(@common.Mouse)
  /// Keyboard event payload.
  KeyData(@common.Keyboard)
  /// Scroll/wheel payload (offset and scroll extents).
  ScrollData(@common.Scroll)
  /// Text input payload.
  TextData(String)
  /// Boolean payload (e.g. checkbox state).
  BoolData(Bool)
  /// Numeric payload (e.g. magnify amount).
  DoubleData(Double)
  /// Viewport size payload.
  ViewportData(@common.Viewport)
}

///|
/// Attributes of an element: a typed style, identifier/class/debug attrs,
/// arbitrary key/value attributes and event handlers.
pub(all) struct Attrs {
  /// Optional typed style interpreted by the layout and paint runtime.
  style : @style.Style?
  /// Optional element `id` attribute.
  id : String?
  /// Optional space-separated CSS class list.
  class_name : String?
  /// Optional `title` attribute.
  title : String?
  /// Whether the element is hidden.
  hidden : Bool
  /// Optional raw inner HTML (bypasses escaping when set).
  inner_html : String?
  /// Extra key/value attributes in insertion order.
  values : Array[(String, String)]
  /// Event handlers as `(event_name, handler)` pairs in registration order.
  handlers : Array[(String, (EventData) -> @cmd.Cmd)]
}

///|
/// Creates an empty `Attrs` with no style, id, class, title, extra attributes
/// or handlers and `hidden=false`.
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
/// Returns an empty attribute set; equivalent to `Attrs::build()`.
pub fn Attrs::empty() -> Attrs {
  Attrs::build()
}

///|
/// Returns a copy with `s` merged into the existing typed style (if any).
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
/// Returns a copy with element `id` set to `v`.
pub fn Attrs::with_id(self : Attrs, v : String) -> Attrs {
  { ..self, id: Some(v) }
}

///|
/// Returns a copy with `v` appended to `class_name`, separated by a space.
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
/// Returns a copy with `title` set to `v`.
pub fn Attrs::with_title(self : Attrs, v : String) -> Attrs {
  { ..self, title: Some(v) }
}

///|
/// Returns a copy with `hidden` OR-ed with `v` (never clears `hidden`).
pub fn Attrs::with_hidden(self : Attrs, v : Bool) -> Attrs {
  { ..self, hidden: self.hidden || v }
}

///|
///|
/// Sets an attribute. An existing attribute with the same key is replaced.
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
/// Sets string attribute `key` to `"true"` or `"false"`.
pub fn Attrs::set_bool(self : Attrs, key : String, value : Bool) -> Attrs {
  self.set_str(key, if value {
    "true"
  } else {
    "false"
  })
}

///|
/// Stops events from bubbling past this element after its own handlers run
/// (native equivalent of DOM `event.stopPropagation()`).
pub fn Attrs::stop_propagation(self : Attrs, stop? : Bool) -> Attrs {
  self.set_bool("stop_propagation", stop.unwrap_or(true))
}

///|
/// Stops plain single-character `keydown` events (letters, digits, space and
/// punctuation without `Ctrl`/`Alt`/`Meta`) from bubbling past this element to
/// ancestor handlers, after this element's own `keydown` handlers run.
///
/// Put this on `<input>` / `<textarea>` elements so typing does not trigger
/// single-letter global shortcuts on a root container, without maintaining
/// `focused_input` state or `on_focus`/`on_blur` mirrors. `Enter`, `Escape`,
/// `Tab`, arrow keys, modified chords and non-keydown events (such as native
/// `input`/`change` or clicks) still bubble normally.
///
/// ```mbt nocheck
/// @html.input(
///   id="url",
///   attrs=@html.Attrs::build().stop_plain_keydown(),
/// )
/// ```
pub fn Attrs::stop_plain_keydown(self : Attrs, stop? : Bool) -> Attrs {
  self.set_bool("stop_plain_keydown", stop.unwrap_or(true))
}

///|
/// Prevents the native default key action (text insertion, Escape edit-cancel
/// and blur, arrow caret movement, etc.) for the listed key names when
/// `Session::key` targets this element or a descendant and `keydown` reaches
/// this node during bubbling, while still running `keydown` handlers and
/// `@sub.on_key_down` subscriptions. This is the native equivalent of calling
/// `event.preventDefault()` for specific keys in a DOM `keydown` listener.
///
/// Key names match either `Keyboard::key()` or the keysym (`Keyboard::code()`),
/// such as `"Escape"`, `"ArrowUp"`, `"ArrowDown"`, `"/"`, `"Tab"` (`"Enter"` and
/// `"Return"` are interchangeable). Passing `[]` clears the list. The returned
/// `Attrs` is a new value; the receiver is not mutated.
///
/// Put this on a search `<input>` when the application implements layered
/// `Escape` (clear text first, then blur) or Spotlight-style arrow selection so
/// the native text widget does not consume those keys first.
///
/// ```mbt nocheck
/// @html.input(
///   id="q",
///   value=m.query,
///   on_input=emit_query,
///   attrs=@html.Attrs::build().prevent_key_default(["Escape", "ArrowUp", "ArrowDown"]),
/// )
/// ```
pub fn Attrs::prevent_key_default(self : Attrs, keys : Array[String]) -> Attrs {
  self.set_str("prevent_key_default", "\n" + keys.join("\n") + "\n")
}

///|
/// Sets string attribute `key` to the decimal string of `value`.
pub fn Attrs::set_int(self : Attrs, key : String, value : Int) -> Attrs {
  self.set_str(key, value.to_string())
}

///|
/// Returns the value of the last `values` entry with key `key`, or `None`.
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
/// Whether `key` is present in `values`.
pub fn Attrs::has(self : Attrs, key : String) -> Bool {
  self.get(key) is Some(_)
}

///|
/// Combines `self` and `other`: typed styles merge, `other`'s `id`, `title` and
/// `inner_html` win when set, class names concatenate with a space, `hidden`
/// ORs together, and `values`/`handlers` concatenate (`self` before `other`).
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
fn Attrs::add_handler(
  self : Attrs,
  name : String,
  handler : (EventData) -> @cmd.Cmd
) -> Attrs {
  { ..self, handlers: self.handlers + [(name, handler)] }
}

///|
/// Registers `cmd` to run whenever event `name` is dispatched, ignoring the
/// event payload.
pub fn Attrs::on_cmd(self : Attrs, name : String, cmd : @cmd.Cmd) -> Attrs {
  self.add_handler(name, fn(_data) { cmd })
}

///|
/// Registers an `Emit[Mouse]` handler for event `name`; dispatches `emit.run`
/// with the `Mouse` payload, or returns `@cmd.none` for other payload kinds.
pub fn Attrs::on_mouse(self : Attrs, name : String, emit : @cmd.Emit[@common.Mouse]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      MouseData(m) => emit.run(m)
      _ => @cmd.none
    }
  })
}

///|
/// Registers an `Emit[Keyboard]` handler for event `name`; dispatches
/// `emit.run` with the `Keyboard` payload, or `@cmd.none` for other payloads.
pub fn Attrs::on_key(self : Attrs, name : String, emit : @cmd.Emit[@common.Keyboard]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      KeyData(k) => emit.run(k)
      _ => @cmd.none
    }
  })
}

///|
/// Registers an `Emit[Scroll]` handler for event `name`; dispatches
/// `emit.run` with the `Scroll` payload, or `@cmd.none` for other payloads.
pub fn Attrs::on_scroll_emit(self : Attrs, name : String, emit : @cmd.Emit[@common.Scroll]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      ScrollData(s) => emit.run(s)
      _ => @cmd.none
    }
  })
}

///|
/// Registers an `Emit[String]` handler for event `name`; dispatches `emit.run`
/// with the `TextData` string payload, or `@cmd.none` for other payloads.
pub fn Attrs::on_text(self : Attrs, name : String, emit : @cmd.Emit[String]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      TextData(t) => emit.run(t)
      _ => @cmd.none
    }
  })
}

///|
/// Registers an `Emit[Bool]` handler for event `name`; dispatches `emit.run`
/// with the `BoolData` payload, or `@cmd.none` for other payloads.
pub fn Attrs::on_bool(self : Attrs, name : String, emit : @cmd.Emit[Bool]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      BoolData(b) => emit.run(b)
      _ => @cmd.none
    }
  })
}

///|
/// Registers an `Emit[Double]` handler for event `name`; dispatches `emit.run`
/// with the `DoubleData` payload, or `@cmd.none` for other payloads.
pub fn Attrs::on_double(self : Attrs, name : String, emit : @cmd.Emit[Double]) -> Attrs {
  self.add_handler(name, fn(data) {
    match data {
      DoubleData(d) => emit.run(d)
      _ => @cmd.none
    }
  })
}

///|
/// Sets element `id` to `value`, replacing any previous `id`.
pub fn Attrs::id(self : Attrs, value : String) -> Attrs {
  { ..self, id: Some(value) }
}

///|
/// Sets `class_name` to `value`, replacing (not appending to) previous classes.
pub fn Attrs::class(self : Attrs, value : String) -> Attrs {
  { ..self, class_name: Some(value) }
}

///|
/// Sets `title` to `value`, replacing any previous `title`.
pub fn Attrs::title(self : Attrs, value : String) -> Attrs {
  { ..self, title: Some(value) }
}

///|
/// Sets `hidden` to `value` (unlike `with_hidden`, can also clear `hidden`).
pub fn Attrs::hidden(self : Attrs, value : Bool) -> Attrs {
  { ..self, hidden: value }
}

///|
/// Sets raw inner HTML for `render_to_string` (bypasses escaping; only for
/// trusted input). Serialization-only: the layout/paint/hit-test runtime does
/// not parse HTML strings into nodes; use element constructors for UI.
pub fn Attrs::inner_html(self : Attrs, html : String) -> Attrs {
  { ..self, inner_html: Some(html) }
}

///|
/// Escape hatch for setting an arbitrary attribute.
pub fn Attrs::attribute(self : Attrs, key : String, value : String) -> Attrs {
  self.set_str(key, value)
}

///|
/// Sets a `data-<name>` attribute.
pub fn Attrs::data_set(self : Attrs, name : String, value : String) -> Attrs {
  self.set_str("data-" + name, value)
}

///|
/// Appends a raw CSS declaration (`key: value;`) to the `style` attribute.
/// Raw CSS text is not interpreted by the typed-style runtime; prefer
/// `style? : @style.Style`.
pub fn Attrs::style(self : Attrs, key : String, value : String) -> Attrs {
  let old = match self.get("style") {
    Some(s) => s
    None => ""
  }
  self.set_str("style", old + key + ":" + value + ";")
}

///|
/// Sets the raw `style` attribute (CSS text; not interpreted by the runtime).
pub fn Attrs::style_attr(self : Attrs, value : String) -> Attrs {
  self.set_str("style", value)
}

///|
/// Sets the `"value"` attribute from an `Int32` (via `set_int`).
pub fn Attrs::value_int(self : Attrs, value : Int32) -> Attrs {
  self.set_int("value", value)
}

///|
/// Sets the `"value"` attribute to a string.
pub fn Attrs::value_prop(self : Attrs, value : String) -> Attrs {
  self.set_str("value", value)
}

///|
/// Sets the `"scope"` attribute to `value.to_attr()` (`row`, `col`, etc.).
pub fn Attrs::scope(self : Attrs, value : Scope) -> Attrs {
  self.set_str("scope", value.to_attr())
}

///|
/// Sets the `"target"` attribute to `value.to_attr()` (`_self` or `_blank`).
pub fn Attrs::target(self : Attrs, value : Target) -> Attrs {
  self.set_str("target", value.to_attr())
}

///|
/// Invokes every handler registered for `name` (in registration order).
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
/// Whether at least one handler is registered for event `name`.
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
/// A virtual element node.
///
/// Build trees with `text`, `node`, `fragment`, `element`, or the typed element
/// constructors in `elements_gen.mbt` (`div`, `button`, `input`, ...).
///
/// ```mbt nocheck
/// let view = @html.div(id="app", [
///   @html.h1("Hello"),
///   @html.button(on_click=@cmd.none, "OK"),
/// ])
/// ```
pub(all) enum Html {
  /// Text node containing a string (escaped when rendered to markup).
  HText(String)
  /// Element node with tag name, attributes and child nodes.
  HElement(String, Attrs, Array[Html])
  /// Group of sibling nodes without a wrapper element.
  HFragment(Array[Html])
  /// Empty node that renders nothing.
  HNothing
}

///|
/// Returns the empty HTML node (`HNothing`).
pub fn Html::nothing() -> Html {
  HNothing
}

///|
/// The empty HTML node (`HNothing`); renders to an empty string.
pub let nothing : Html = HNothing

///|
/// Creates a text node `HText(str)`.
pub fn text(str : String) -> Html {
  HText(str)
}

///|
/// Groups `children` into a `HFragment` without a wrapper element.
pub fn fragment(children : Array[Html]) -> Html {
  HFragment(children)
}

///|
/// Creates an `HElement` with tag `tag`, attributes `attrs` and children from
/// `child.to_children()` (`Html`, `String`, `Array[Html]` or `Unit`).
pub fn[C : IsChildren] node(tag : String, attrs : Attrs, child : C) -> Html {
  HElement(tag, attrs, child.to_children())
}

///|
/// Builds `f(value)` (Rabbita API-parity helper; evaluation is eager here and
/// incremental caching is handled by the `Val` graph).
pub fn[T : Hash] memo(value : T, f : (T) -> Html) -> Html {
  f(value)
}

///|
/// Builds `f(value)` ignoring `by` (Rabbita API-parity helper; evaluation is
/// eager here).
pub fn[T] memo_by(value : T, f : (T) -> Html, by~ : (T) -> Int) -> Html {
  let _ = by
  f(value)
}

///|
/// Builds an element node (used by the generated constructors).
pub fn element(tag : String, attrs : Attrs, children : Array[Html]) -> Html {
  HElement(tag, attrs, children)
}

///|
/// Children accepted by an element constructor.
pub trait IsChildren {
  /// Converts `Self` into an array of child `Html` nodes.
  to_children(Self) -> Array[Html]
}

///|
/// Converts this `Html` node into a single-element child array `[self]`.
pub fn Html::to_children(self : Html) -> Array[Html] {
  [self]
}

///|
/// `IsChildren` for `Html`: a single node becomes `[self]`.
pub impl IsChildren for Html with fn to_children(self) {
  [self]
}

///|
/// `IsChildren` for `String`: a string becomes a single `HText` node.
pub impl IsChildren for String with fn to_children(self) {
  [HText(self)]
}

///|
/// `IsChildren` for `Array[Html]`: the array is used directly.
pub impl IsChildren for Array[Html] with fn to_children(self) {
  self
}

///|
/// `IsChildren` for `Unit`: `()` becomes an empty child list (no children).
pub impl IsChildren for Unit with fn to_children(_self) {
  []
}

///|
/// Renders the tree to an HTML string (debugging / snapshot tests).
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
      for i = 0; i < attrs.values.length(); i = i + 1 {
        let (k, v) = attrs.values[i]
        if !emitted.contains(k) {
          emitted[k] = true
          s += " " + k + "=\"" + escape_attr(v) + "\""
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
/// Flattens nested fragments into a list of concrete nodes.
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

/// HTML `<input>` `type` attribute values.
#derive(Eq)
pub(all) enum InputType {
  /// Push button (`"button"`).
  Button
  /// Checkbox (`"checkbox"`).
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
  /// Hidden field (`"hidden"`).
  Hidden
  /// Image submit button (`"image"`).
  Image
  /// Month picker (`"month"`).
  Month
  /// Numeric field (`"number"`).
  Number
  /// Password field (`"password"`).
  Password
  /// Radio button (`"radio"`).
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
  /// Single-line text field (`"text"`).
  Text
  /// Time picker (`"time"`).
  Time
  /// URL field (`"url"`).
  Url
  /// Week picker (`"week"`).
  Week
}

///|
/// Returns the HTML `type` attribute string (e.g. `"datetime-local"` for
/// `DateTimeLocal`).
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

/// HTML `target` browsing-context attribute values for links, forms, etc.
#derive(Eq)
pub(all) enum Target {
  /// Open in the current browsing context (`_self`).
  Self
  /// Open in a new browsing context such as a tab (`_blank`).
  Blank
}

///|
/// Returns `"_self"` or `"_blank"`.
pub fn Target::to_attr(self : Target) -> String {
  match self {
    Self => "_self"
    Blank => "_blank"
  }
}

/// HTML `scope` attribute values for table header cells (`<th>`).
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
/// Returns `"row"`, `"col"`, `"rowgroup"` or `"colgroup"`.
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
/// Structural equality of two virtual trees: text, tags, attributes (typed
/// style, fields and raw values; handlers by event name) and children.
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
/// Negation of `Html::equal` (structural inequality of two virtual trees).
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
