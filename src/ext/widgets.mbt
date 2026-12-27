// Native control widgets (the kit's real widget nodes) for control islands:
// typed constructors and property helpers over `@kit.Node`.

///|
/// The kinds of native kit widget exposed as a control island (`@ext` enum selecting which kit widget node `NativeControl` creates).
///
/// Maps 1:1 in `control_node_kind` to a `@kit.NodeKind` / kit C node type name, readable back via `NativeControl::kind()`. Does not derive `Eq` -- match variants with `match`.
pub(all) enum ControlKind {
  /// Single-line text input (`@kit.NodeKind::Text`, kit type `"text"`). Text content lives in string `"value"`, placeholder in `"placeholder"`; use `text()`/`set_text()`.
  Text
  /// Search text field (`@kit.NodeKind::Search`, kit type `"search"`). Text content lives in `"value"`, placeholder in `"placeholder"`; user edits emit `Change` and Return emits `Submit`.
  Search
  /// Numeric spin/step input (`@kit.NodeKind::Number`, kit type `"number"`). Value is numeric `value()`/`set_value()` (`"value"` double key), not the `"value"` string read by `text()`.
  Number
  /// Multi-line text area (`@kit.NodeKind::Textarea`, kit type `"textarea"`). Full caret/selection/clipboard/undo support via `insert_text`, `set_selection`, `set_spans`, `see` (UTF-8 byte offsets).
  Textarea
  /// Numeric slider (`@kit.NodeKind::Slider`, kit type `"slider"`). Value in `value()`/`set_value()` clamped to `"min"`/`"max"` (`0.0..1.0` default range); silent write via `set_num("value", v)`.
  Slider
  /// Checkbox (`@kit.NodeKind::Checkbox`, kit type `"checkbox"`). Checked state is numeric `value` (`checked()`/`set_checked`). Visible side caption is C `"label"` (`text()`/`set_text()`/`checkbox(text=...)`).
  Checkbox
  /// Radio option button (`@kit.NodeKind::Radio`, kit type `"radio"`). Selected dot from `value` (`1.0` on click -- radio only turns itself on; app unchecks group peers). Caption drawn from C `"label"` (`text()`/`set_text()`).
  Radio
  /// Toggle button/switch (`@kit.NodeKind::Toggle`, kit type `"toggle"`). On/off state in numeric `value` (`checked()`/`set_checked`). Visible caption is C `"label"` (`text()`/`set_text()`/`toggle(text=...)`).
  Toggle
  /// Dropdown / combo-box selector (`@kit.NodeKind::Dropdown`, kit type `"dropdown"`). Options in string list `"items"` (`items()`/`set_items()`), selected index in `value` (`selected()`/`set_selected()`).
  Dropdown
  /// Push button (`@kit.NodeKind::Button`, kit type `"button"`). Visible label in `"text"` (matches `button(text)`, `text()` and `set_text()`); emits `Click` (`@kit.EventKind::Click`) on activation.
  Button
}

///|
/// A typed wrapper around one real kit widget `@kit.Node` of a fixed `ControlKind`.
///
/// `NativeControl` creates and wraps a kit widget node (for example `"text"`, `"slider"`, `"button"`) with typed property helpers on top of `node.get_str`/`set_str`/`get_num`/`set_num`/`set_value`.
/// Use it standalone (to configure and edit a widget node, then `free()` it) or place it into an `IslandHost` via `host.add_control(id, ctrl, x, y, w, h)` so an `IslandHost`'s shared
/// `Context` handles rendering, hit-testing, focus, keyboard/mouse events, IME, undo/redo and clipboard.
///
/// Lifecycle and ownership:
/// - A new `NativeControl` owns an owned `@kit.Node` (`Node::new`). Call `free()` when done: `free()` returns `true` once (the call that frees the C node) and `false` on later calls.
/// - Once added to an `IslandHost` (or any `@kit.Node` parent), the C node lives in that tree: freeing the host/root frees the C node (clearing the shared node box so later `ctrl.free()` is a safe no-op returning `false`).
///   Use `host.remove_control(id)` to detach a control without freeing it; do not call `ctrl.free()` while it is still registered in a host.
/// - Property setter `Bool`s report whether the kit property setter accepted the key on a live node (`true`), not whether a value changed or an event fired -- see each method's notes on notifying vs silent writes.
/// - Create, mutate, render and free on the main/UI thread of the widget's kit context.
///
/// Example:
/// ```mbt nocheck
/// let name = NativeControl::input(placeholder="Your name")
/// let _ = name.set_text("Ada")
/// let qty = NativeControl::number(min=0.0, max=99.0)
/// let _ = qty.set_value(3.0)
/// let volume = NativeControl::slider(min=0.0, max=100.0, value=25.0)
/// let dd = NativeControl::dropdown(["Small", "Medium", "Large"], selected=1)
/// let _ = dd.set_selected(2)
/// let cb = NativeControl::checkbox(text="Subscribe")
/// let _ = cb.set_checked(true)
/// let _ = name.set_placeholder("Full name")
/// let _ = qty.set_num("step", 1.0)
/// let _ = dd.set_enabled(true)
/// let _ = name.set_visible(true)
/// let v_now = volume.value()
/// let sel = dd.selected()
/// ignore((v_now, sel, cb.checked()))
/// let _ = name.free()
/// let _ = qty.free()
/// let _ = volume.free()
/// let _ = dd.free()
/// let _ = cb.free()
/// ()
/// ```
pub struct NativeControl {
  priv node : @kit.Node
  priv kind : ControlKind
}

///|
fn control_node_kind(kind : ControlKind) -> @kit.NodeKind {
  match kind {
    Text => @kit.NodeKind::Text
    Search => @kit.NodeKind::Search
    Number => @kit.NodeKind::Number
    Textarea => @kit.NodeKind::Textarea
    Slider => @kit.NodeKind::Slider
    Checkbox => @kit.NodeKind::Checkbox
    Radio => @kit.NodeKind::Radio
    Toggle => @kit.NodeKind::Toggle
    Dropdown => @kit.NodeKind::Dropdown
    Button => @kit.NodeKind::Button
  }
}

///|
/// Creates a control of the given `ControlKind` with kit's default property values for that widget type.
///
/// Maps `kind` to the corresponding `@kit.NodeKind` (`Text` -> `NodeKind::Text`, ..., `Button` -> `NodeKind::Button`) and calls `Node::new(...).unwrap()`.
/// Applies no `@ext`-specific defaults beyond kit's own: for example `Slider` kit defaults `min = 0.0`, `max = 1.0`, `value = 0.0`; `Dropdown` starts with empty `items`
/// and `value = 0`; `Number` starts with `value = 0` (bounds `+/-1e30` without clamp flags until `min`/`max` set). Prefer the typed convenience constructors (`input`, `slider`,
/// `number`, `dropdown`, `checkbox`, etc.) when they set the range/items/placeholder you want in one call.
///
/// Returns an owned `NativeControl` (`kind()` returns the `kind` passed here). Caller is responsible for `free()` unless ownership of disposal is taken via a parent tree.
pub fn NativeControl::new(kind : ControlKind) -> NativeControl {
  let node = @kit.Node::new(control_node_kind(kind)).unwrap()
  { node, kind }
}

///|
/// Creates a single-line text input (`ControlKind::Text`, kit `"text"` node) with optional `placeholder` text.
///
/// When `placeholder` is `Some(s)`, sets the `"placeholder"` string property via `set_str` (hint shown when the input is empty; `None` leaves placeholder empty).
/// Initial text content is `""` (kit's default empty `"value"` string); read/edit content with `text()`/`set_text()` (or `host.text`/`host.set_text` once hosted).
/// Returns an owned `NativeControl` of kind `ControlKind::Text` -- call `free()` when done, or pass ownership of tree lifetime to `IslandHost::add_control`. Main thread only.
pub fn NativeControl::input(placeholder? : String) -> NativeControl {
  let c = NativeControl::new(Text)
  match placeholder {
    Some(s) => {
      let _ = c.node.set_str("placeholder", s)
    }
    None => ()
  }
  c
}

///|
/// Creates a search input field (`ControlKind::Search`, kit `"search"` node) with optional `placeholder` text.
///
/// Sets `"placeholder"` via `set_str` when `Some` (search hint text shown when empty). Search fields behave like single-line text fields with search styling/clear affordance:
/// string value in `"value"` read/written with `text()`/`set_text()`; interactive edits emit `Change` and Return emits `Submit` through the host `Context`'s event callback.
/// Returns an owned `NativeControl` (`kind()` is `ControlKind::Search`); release with `free()` or host it via `IslandHost::add_control`.
pub fn NativeControl::search(placeholder? : String) -> NativeControl {
  let c = NativeControl::new(Search)
  match placeholder {
    Some(s) => {
      let _ = c.node.set_str("placeholder", s)
    }
    None => ()
  }
  c
}

///|
/// Creates a numeric input field with step arrows (`ControlKind::Number`, kit `"number"` node) and optional `min`/`max` bounds.
///
/// When `min` (`min?`) is `Some(v)` sets numeric property `"min"` via `set_num`, and when `max` (`max?`) is `Some(v)` sets `"max"` via `set_num` -- both `set_num` writes also
/// set kit's `NF_HAS_MIN`/`NF_HAS_MAX` flags so `set_value` and user edits clamp into `[min, max]`. When omitted, C `number_init` leaves `min = -1e30`, `max = 1e30` with no clamp
/// flags set (effectively unbounded for `set_value`, though `get_num("min")` reads `-1e30` and `get_num("max")` `1e30`).
/// Initial numeric value is `0.0` (clamped later by `set_value` -- note constructor does not call `set_value`). Use `value()`/`set_value()` (or silent `set_num("value", v)`) for values;
/// `text()`/`set_text()` access the `"value"` **string** property, not the numeric value (formatted display text on a kit number node is `"display"` via `node().get_str("display")`).
/// Optional extra numeric properties via `set_num`: `"step"`, `"precision"` (decimals), `"integer"` (`1`/`0`). Returns an owned control (`kind()` = `ControlKind::Number`); call `free()` when done.
pub fn NativeControl::number(min? : Double, max? : Double) -> NativeControl {
  let c = NativeControl::new(Number)
  match min {
    Some(v) => {
      let _ = c.node.set_num("min", v)
    }
    None => ()
  }
  match max {
    Some(v) => {
      let _ = c.node.set_num("max", v)
    }
    None => ()
  }
  c
}

///|
/// Creates a multi-line text area (`ControlKind::Textarea`, kit `"textarea"` node) with optional `placeholder` text and full editing support.
///
/// Sets `"placeholder"` via `set_str` when `Some`. Text content lives in the `"value"` string property (`text()`/`set_text()` or `node().get_str("value")`) and supports
/// interactive caret movement, selection, clipboard cut/copy/paste and undo/redo (`host.undo()`/`host.redo()`).
/// Programmatic editing helpers on `NativeControl` (`insert_text`, `delete_text`, `caret`/`set_caret`, `selection`/`set_selection`, `set_spans`, `see`) work on this kind
/// (and are safe no-ops on other kinds), using **UTF-8 byte offsets** -- keep offsets on character boundaries for multi-byte UTF-8 text. Returns owned control; free with `free()`.
pub fn NativeControl::textarea(placeholder? : String) -> NativeControl {
  let c = NativeControl::new(Textarea)
  match placeholder {
    Some(s) => {
      let _ = c.node.set_str("placeholder", s)
    }
    None => ()
  }
  c
}

///|
/// Creates a numeric slider (`ControlKind::Slider`, kit `"slider"` node) with range `min`..`max` and optional initial `value`.
///
/// `min` defaults to `0.0` and `max` to `1.0` (`min.unwrap_or(0.0)`, `max.unwrap_or(1.0)`), both written via `set_num` (so clamp flags `NF_HAS_MIN`/`NF_HAS_MAX` are set).
/// If `value` is `Some(v)`, calls `c.node.set_value(v)` (the notifying `set_value` path, which clamps `v` into `min..max`; no host callback exists during construction so this
/// cannot notify external listeners yet). If `value` is omitted, initial numeric value is kit's `0.0` (not clamped up to `min` unless you call `set_value` -- pass `value=` explicitly when `min > 0`).
/// Read with `value()`, change notifying via `set_value(v)`, or write silently without `Change` events via `set_num("value", v)`. Returns owned control; `free()` when done.
pub fn NativeControl::slider(
  min? : Double,
  max? : Double,
  value? : Double
) -> NativeControl {
  let c = NativeControl::new(Slider)
  let _ = c.node.set_num("min", min.unwrap_or(0.0))
  let _ = c.node.set_num("max", max.unwrap_or(1.0))
  match value {
    Some(v) => {
      let _ = c.node.set_value(v)
    }
    None => ()
  }
  c
}

///|
/// Creates a checkbox (`ControlKind::Checkbox`, kit `"checkbox"` node) with initial checked state `false` (`value = 0`) and optional caption `text`.
///
/// When `text` is `Some(s)`, calls `c.set_text(s)`, which writes `"label"` via silent `set_str` (no `Change` event and no undo record). Both classic and `html=1` C
/// `checkbox_draw` and `checkbox_measure` draw and measure the side caption from `"label"` (`n->label`), so `text` here, `text()` and `set_text(...)` all read/write
/// the **visible** checkbox caption. Omitting `text` leaves `"label"` empty (`""`) and does not touch the separate `"text"` buffer.
///
/// Checked state is numeric `value` (`0.0`/`1.0`): use `checked()`/`set_checked(on)` (notifying, emits `Change` on toggle) or silent `set_num("value", ...)`. Returns owned control; `free()` when done.
pub fn NativeControl::checkbox(text? : String) -> NativeControl {
  let c = NativeControl::new(Checkbox)
  match text {
    Some(s) => {
      let _ = c.set_text(s)
    }
    None => ()
  }
  c
}

///|
/// Creates a radio button (`ControlKind::Radio`, kit `"radio"` node) with optional visible caption `text`.
///
/// When `text` is `Some(s)`, calls `c.set_text(s)`, which writes `"label"` via silent `set_str` (no `Change` event and no undo record). Both classic and `html=1` C
/// `radio_draw`/`radio_measure` draw and measure the visible caption from `"label"` (`n->label`), so `text`, `text()` and `set_text(...)` all read/write the visible radio caption.
///
/// Selected state: radio's selected dot is drawn when numeric `value != 0`; user click calls `bk_set_value(n, 1)` (radio only ever turns itself **on** on click, never off).
/// `set_checked(true)`/`checked()` set/read `value` (`1.0`/`0.0`) accordingly. **Group exclusivity is not built into a single radio node**: when one radio in a group turns on, your app or event
/// handler must turn sibling radios off (e.g. via silent `sibling.set_num("value", 0.0)` or `set_checked(false)`). Returns owned control; `free()` when done.
pub fn NativeControl::radio(text? : String) -> NativeControl {
  let c = NativeControl::new(Radio)
  match text {
    Some(s) => {
      let _ = c.set_text(s)
    }
    None => ()
  }
  c
}

///|
/// Creates a toggle button / switch (`ControlKind::Toggle`, kit `"toggle"` node) with initial value `0.0` (off) and optional caption `text`.
///
/// When `text` is `Some(s)`, calls `c.set_text(s)`, which writes `"label"` via silent `set_str` (no `Change` event and no undo record). Both classic and `html=1` C
/// `toggle_draw` and `button_measure` draw and measure the caption from `"label"` (`n->label`), so `text`, `text()` and `set_text(...)` all read/write the visible toggle caption.
///
/// On/off state is numeric `value` (`0.0` off, `1.0` on): `checked()`/`set_checked(on)` read/write it (`set_checked` is notifying and emits `Change` on change). Interactive press toggles `value` via kit's boolean handler. Returns owned control; `free()` when done.
pub fn NativeControl::toggle(text? : String) -> NativeControl {
  let c = NativeControl::new(Toggle)
  match text {
    Some(s) => {
      let _ = c.set_text(s)
    }
    None => ()
  }
  c
}

///|
/// Creates a dropdown selector (`ControlKind::Dropdown`, kit `"dropdown"` node) with `items` and initial `selected` index.
///
/// Writes `"items"` string list via `set_strs("items", items)` (kit copies the option strings; item display labels come from this list, not `"label"`/`"text"` of the node), then calls
/// `set_value(selected.unwrap_or(0).to_double())` with `selected` defaulting to `0` (`set_value` path -> `value` numeric property). `Dropdown` kit init sets `vmin = 0` and integer mode
/// (`NF_INTEGER` + `NF_HAS_MIN`), so selection index is clamped to `>= 0` and rounded to an integer -- but **not** clamped above to `items.length() - 1` (pass a valid index `0 <= selected < items.length()`).
/// `items` may be empty (dropdown opens with no options).
///
/// Read options with `items()`/`set_items()`, read/write selection with `selected()`/`set_selected()` (notifying) or silent `set_num("value", idx.to_double())`. When hosted in an
/// `IslandHost`, clicking opens a kit popup counted by `host.has_popup()` and positioned by `host.popup_rects()`. Returns owned control; `free()` when done.
pub fn NativeControl::dropdown(
  items : Array[String],
  selected? : Int
) -> NativeControl {
  let c = NativeControl::new(Dropdown)
  let _ = c.node.set_strs("items", items)
  let _ = c.node.set_value(selected.unwrap_or(0).to_double())
  c
}

///|
/// Creates a push button (`ControlKind::Button`, kit `"button"` node) with label `text` (required positional argument).
///
/// Sets `"text"` string property via `set_str("text", text)`. Unlike checkboxes/radios/toggles, kit's `button_draw` and `button_measure` use `n->text` directly, so `text` here,
/// `text()` and `set_text(...)` all read/write the button's **actual visible label**.
///
/// Activating the button (user click via `press`/`release` or keyboard when focused) emits `Click` (`@kit.EventKind::Click`) to the `Context`'s host `emit` callback -- buttons do not hold
/// numeric `value` state (`value()` is `0.0`). Returns an owned `NativeControl` of kind `ControlKind::Button`; call `free()` when done or host it in an `IslandHost`. Main thread only.
pub fn NativeControl::button(text : String) -> NativeControl {
  let c = NativeControl::new(Button)
  let _ = c.node.set_str("text", text)
  c
}

///|
/// Returns the underlying `@kit.Node` handle wrapped by this control.
///
/// Returns `self.node` -- a `@kit.Node` value sharing the **same** C `BKNode` and underlying `@bui.Node` ownership box as `self.node` (`inner` box is shared by reference, not cloned).
/// Escape hatch for full `@kit.Node` APIs: set silent values (`node.set_num("value", v)`), access raw string keys directly (`node.get_str("label")` / `node.get_str("text")`, which
/// `text()`/`set_text()` also reach via `text_key()`), read formatted number/slider display text (`node.get_str("display")`), query laid-out rectangle (`node.rect()` in window/raster
/// pixels after render), set colors (`node.set_color(...)`) or geometry keys.
///
/// Ownership warning: calling `.free()` on the returned `@kit.Node` is equivalent to `self.free()` -- it frees the C node and marks the shared box unowned, so subsequent `self.free()` returns `false`.
/// Prefer `self.free()` and use `node()` for non-destructive kit operations.
pub fn NativeControl::node(self : NativeControl) -> @kit.Node {
  self.node
}

///|
/// Returns the `ControlKind` stored for this control when it was constructed (`self.kind`).
///
/// Pure read of the stored tag (`O(1)`, no C call) -- always equals the kind passed to `NativeControl::new` or chosen by the typed constructor (`input` -> `ControlKind::Text`, `slider` -> `ControlKind::Slider`, etc.).
/// `ControlKind` is a plain enum without `Eq` derived -- compare with `match ctrl.kind() { ControlKind::Slider => ...; _ => ... }` rather than `==`. Valid to call even after `free()`.
pub fn NativeControl::kind(self : NativeControl) -> ControlKind {
  self.kind
}

///|
/// Frees the control's underlying kit node (`self.node.free()` -> `BK_node_free`), returning whether this call actually freed it.
///
/// - Returns `true` the first time when this wrapper still owns a live node: `Node::free` drops canvas/media keep-alives for the node, marks the C box `ptr = NULL, owned = 0`, and calls `BK_node_free`
///   (which detaches the node from its parent, stops its animations, and frees the node and its C-owned descendants, clearing descendant boxes too).
/// - Returns `false` on every later call, or when the node was already freed by an owning parent/`IslandHost::free()` (whose `BK_node_free` releases `bref` records and sets boxes to `owned = 0, ptr = NULL`).
///
/// Disposal notes:
/// - Safe and idempotent to call more than once (second call does nothing in C and returns `false`).
/// - If this control is still hosted in an `IslandHost`, call `host.remove_control(id)` **before** `ctrl.free()`: `ctrl.free()` detaches/frees the C node, but `host`'s `controls` map keeps the entry until
///   `remove_control(id)` (subsequent `host` calls on that id act on a dead node).
/// - After `free()`, all property getters/setters are safe no-ops in C wrappers (`value()` `0.0`, `text()` `""`, `set_*` `false`, `items()` `[]`, `caret()` `0`, `selection()` `None`). Main thread only.
pub fn NativeControl::free(self : NativeControl) -> Bool {
  self.node.free()
}

///|
fn NativeControl::text_key(self : NativeControl) -> String {
  match self.kind {
    Checkbox | Radio | Toggle => "label"
    Button => "text"
    Text | Search | Textarea | Number | Slider | Dropdown => "value"
  }
}

///|
/// Sets the control's text string via `set_str(self.text_key(), text)` (silent string setter -- no `Change` event and no undo record).
///
/// `text_key()` selects the underlying kit property key from `self.kind` (exact mapping):
/// - `"label"` for `ControlKind::Checkbox`, `ControlKind::Radio` and `ControlKind::Toggle`: the **visible caption** `n->label` drawn and measured by C `checkbox`/`radio`/`toggle`
///   in both classic and `html=1` looks. The `text=` arguments of `checkbox`/`radio`/`toggle` also call `set_text`, so constructor and method always share `"label"`.
/// - `"text"` for `ControlKind::Button`: `n->text`, the visible button caption drawn and measured by `button_draw`/`button_measure`.
/// - `"value"` for `ControlKind::Text`, `ControlKind::Search`, `ControlKind::Textarea`, `ControlKind::Number`, `ControlKind::Slider` and `ControlKind::Dropdown`:
///   the string `"value"` key -- textarea text buffer (`bk_textarea_set_text`) for `Textarea`, and the `n->text` string field for the other five kinds.
///
/// Return value and silent semantics: returns `true` on a live node (`BK_set_str` returns `1` on all three branches) and `false` when the node handle is dead/already freed.
/// Writes never call `bk_changed` and never push undo entries (`BK_set_str` only marks layout stale for non-notifying keys, relayouts where applicable and invalidates paint).
/// On non-`Textarea` `"value"` writes, C also runs `edit_follow_text`: if the node has an active inline text edit session (`n->edit`), that edit buffer is replaced with the new string
/// (caret clamped to length, selection cleared); when not editing (`n->edit == NULL`), only `n->text` changes.
///
/// Where this is the right setter vs compatibility only:
/// - Right for `Checkbox`/`Radio`/`Toggle` captions (`"label"`), `Button` caption (`"text"`), and `input`/`search`/`textarea` content (`"value"`).
/// - For `Number`/`Slider` numeric values, `set_text` writes the auxiliary `"value"` **string** buffer `n->text`, not numeric `value` -- `number.set_text("99")` does **not** change
///   `number.value()` (apart from refreshing an open inline edit session via `edit_follow_text` above). It is kept mainly for compatibility / string round-trip: use
///   `value()`/`set_value(v)` (notifying) or `self.set_num("value", v)` / `node().set_num("value", v)` (silent) for numeric values, and `node().get_str("display")` for formatted numeric text.
/// - For `Dropdown` options and selection use `items()`/`set_items()` and `selected()`/`set_selected()` (the closed control draws `items[value]`, not `n->text`).
pub fn NativeControl::set_text(self : NativeControl, text : String) -> Bool {
  self.node.set_str(self.text_key(), text)
}

///|
/// Reads the control's string property `self.text_key()` as a `String` (`""` when empty/unset or after `free()`).
///
/// Calls `self.node.get_str(self.text_key())` and returns `Some(s) => s`, `None => ""`. On a live kit node `BK_get_str` returns a non-null C string (`""` default), so `get_str` is `Some`
/// and this returns that string; `None` from `get_str` happens on a dead/freed node handle, which maps to `""`.
///
/// Key mapping (`text_key`, identical to `set_text`): reads `"label"` (the visible caption `n->label`) for `Checkbox`/`Radio`/`Toggle`, `"text"` (`n->text`, the visible label) for
/// `Button`, and `"value"` (string field) for `Text`, `Search`, `Textarea`, `Number`, `Slider`, `Dropdown`. For `Text`/`Search`/`Textarea` this is the text content (the textarea text
/// buffer for `Textarea`); for `Number`/`Slider`/`Dropdown` it is the auxiliary `n->text` string buffer rather than painted text -- use `node().get_str("display")` for formatted
/// `Number`/`Slider` numeric text and `items()`/`selected()` (`items()[selected()]`, C `items[value]`) for the selected `Dropdown` option text.
pub fn NativeControl::text(self : NativeControl) -> String {
  match self.node.get_str(self.text_key()) {
    Some(s) => s
    None => ""
  }
}

///|
/// Sets the control's numeric value via the **notifying** setter `self.node.set_value(value)` (`set_num("set_value", value)`).
///
/// Uses kit's `bk_set_value` (`kit_core.c`):
/// 1. Clamps `value` into `"min"`/`"max"` when `NF_HAS_MIN`/`NF_HAS_MAX` flags are set (e.g. `slider` always sets them, `number` sets them when `min`/`max` were passed, `dropdown` has `min = 0` flag), and rounds with `floor(v + 0.5)` when `integer` flag is set (`dropdown` has integer flag).
/// 2. If the clamped value differs from current `value`, records an **undo** entry (`bk_undo_record`), stores the new `value`, relayouts and emits a **`Change` event** (`bk_changed` -> `BK_EV_CHANGE` -> `@kit.EventKind::Change` to host callback) **synchronously** inside this call.
/// 3. If value did not change, no event is emitted and no undo entry is recorded.
///
/// Returns `Bool` from `node.set_value` (`set_num("set_value", ...)`): C returns `1` whenever the `"set_value"` branch runs on a live node (even if value was unchanged), so `true` means setter accepted on a live node, `false` means node is dead/freed. `set_value` is generic `"set_value"` on `set_num` for numeric `value` -- most useful on `Slider`, `Number`, `Checkbox`/`Toggle` (via `set_checked`), and `Dropdown` (via `set_selected`).
/// To set value **silently** without `Change` events or undo records (for programmatic model->view sync), use `set_num("value", value)`. Does not free anything; main thread only.
pub fn NativeControl::set_value(self : NativeControl, value : Double) -> Bool {
  self.node.set_value(value)
}

///|
/// Reads the control's numeric `"value"` property as a `Double` (`self.node.get_num("value")`).
///
/// For numeric controls returns the current numeric value: `Slider`/`Number` value, `Checkbox`/`Toggle`/`Radio` state (`0.0` off, `1.0` on), `Dropdown` selected index (as `Double`).
/// Returns `0.0` for a freed node handle or controls without numeric `value`. Counterpart to `set_value` (notifying) / `set_num("value", ...)` (silent). Pure read; main thread.
pub fn NativeControl::value(self : NativeControl) -> Double {
  self.node.get_num("value")
}

///|
/// Sets one numeric property `key` to `value` via `self.node.set_num(key, value)` (`BK_set_num`) -- **silent except for key `"set_value"`**.
///
/// Examples of keys: `"value"` (numeric value/selection/checked state), `"min"`, `"max"`, `"step"`, `"precision"` (decimal digits on number widgets), `"integer"` (`1`/`0`), `"rows"`, `"columns"`,
/// `"visible"` (`1`/`0`), `"enabled"` (`1`/`0`), `"opaque"` etc. Returns `true` when kit accepted the key for this node, `false` when `key` is unknown/not handled for this node type (`BUI_kit.h`: returns `0` when key unknown) or node handle is dead.
///
/// **Silent vs notifying**: `set_num("value", v)` is **silent** -- it calls `bk_set_value_silent` (clamps to min/max, rounds in integer mode, updates `value` and invalidates/relayouts without `bk_changed` `Change` events and without pushing an undo record; also records `v` as the default `"default"` value on its first `"value"` write per `kit_core.c:1171`). By contrast `set_num("set_value", v)` invokes the notifying path (`bk_set_value` with undo + `Change` event) -- equivalent to `set_value(v)`. This makes `set_num("value", ...)` the right tool for programmatic model->view synchronization without change echoes (as `@ui`'s `input_island.mbt` does).
///
/// Example:
/// ```mbt nocheck
/// let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
/// let sl = NativeControl::slider(min=0.0, max=10.0, value=1.0)
/// sl.place(0.0, 0.0, 100.0, 20.0)
/// let _ = root.add(sl.node())
/// let ctx = @kit.Context::new(root)
/// let changes : Array[Int] = []
/// let on_event = fn(ev : @kit.Event) -> Unit {
///   match ev.kind {
///     @kit.EventKind::Change => changes.push(1)
///     _ => ()
///   }
/// }
/// ctx.set_host(Some(@kit.Host::new(emit=on_event)))
/// let _ = sl.set_num("value", 4.0)
/// let after_silent = changes.length()
/// let _ = sl.set_value(7.0)
/// let after_notify = changes.length()
/// ignore((after_silent, after_notify))
/// let _ = ctx.free()
/// let _ = sl.free()
/// let _ = root.free()
/// ()
/// ```
pub fn NativeControl::set_num(self : NativeControl, key : String, value : Double) -> Bool {
  self.node.set_num(key, value)
}

///|
/// Reads one numeric property `key` as a `Double` via `self.node.get_num(key)` (`BK_get_num`).
///
/// Reads class-specific numeric getters, region properties, flag-backed numeric keys (`"visible"`, `"enabled"`, `"integer"` -> `1.0`/`0.0`), or generic node numeric fields
/// (`"value"`, `"min"`, `"max"`, `"step"`, `"precision"`, `"rows"`, ...). Returns kit's `0.0` default for unknown keys on this node or `0.0` when the node handle is dead/freed.
/// Note omitted `number` bounds read `-1e30`/`1e30` (see `NativeControl::number`). Pure borrowed read; does not free or mutate anything.
pub fn NativeControl::get_num(self : NativeControl, key : String) -> Double {
  self.node.get_num(key)
}

///|
/// Sets the `"placeholder"` string property of this control (`self.node.set_str("placeholder", text)`) -- hint text shown for empty text-like inputs.
///
/// Uses `BK_set_str("placeholder", ...)` which stores the string and invalidates paint (silent -- no `Change` event, no undo record). Meaningful on `input`, `search` and `textarea`
/// (drawn when the field's value is empty); returns `true` on any live node (`BK_set_str` returns `1` for `"placeholder"`), `false` only if the node handle is already dead/freed.
/// Pass `""` to clear an existing placeholder. Does not alter the control's current `text` value.
pub fn NativeControl::set_placeholder(self : NativeControl, text : String) -> Bool {
  self.node.set_str("placeholder", text)
}

///|
/// Sets a checkbox/toggle (or radio value) checked state via `self.set_value(1.0 or 0.0)` -- **notifying** (`Change` event on state change).
///
/// Maps `on = true` to numeric `value = 1.0` and `on = false` to `0.0` and calls `self.set_value(...)` (kit's notifying `set_value`, so it clamps, records an undo entry and emits `Change` when value changes -- see `set_value`). Returns `set_value`'s `Bool` (`true` on live node, `false` on freed node).
///
/// For `Checkbox` and `Toggle` the drawn check/selected visual follows `n->value` (`checkbox_draw` sets `ST_SELECT` when `n->value != 0`). For `Radio` this also sets numeric `value` (the dot), but group exclusivity still has to be managed by you. For silent programmatic updates (avoiding `Change` echo in change handlers), use `let _ = ctrl.set_num("value", if on { 1.0 } else { 0.0 })` -- or `ctrl.set_num` directly. Main thread only.
pub fn NativeControl::set_checked(self : NativeControl, on : Bool) -> Bool {
  self.set_value(if on {
    1.0
  } else {
    0.0
  })
}

///|
/// Returns whether the control is checked (`self.value() > 0.5`) -- i.e. numeric `value` is greater than `0.5` (`true` for `value = 1.0`).
///
/// Pure read combining `value()` and `> 0.5` comparison. Intended for `Checkbox`/`Toggle` (`value` `1.0` checked, `0.0` unchecked) and also reflects `Radio` selected dot (`value != 0`).
/// Returns `false` on a freed node (since `value()` returns `0.0`). Does not mutate or emit events.
pub fn NativeControl::checked(self : NativeControl) -> Bool {
  self.value() > 0.5
}

///|
/// Replaces the dropdown's option list `"items"` with `items` (`self.node.set_strs("items", items)`).
///
/// Copies the array of strings into kit's `"items"` string-list property (`BK_set_strs`). Intended for `Dropdown` controls (options shown in dropdown button and open popup list).
/// Returns `Bool`: `true` when `set_strs` succeeded on a live node, `false` on failure or dead/freed node handle. String contents are copied by kit so `items` array and its strings need not be retained by caller afterwards.
/// Silent property update (no `Change` event). Does **not** automatically clamp existing `selected()` index when the new list is shorter -- check `selected()` and call `set_selected` (or silent `set_num("value", ...)`) to keep index `< items.length()` if needed.
pub fn NativeControl::set_items(self : NativeControl, items : Array[String]) -> Bool {
  self.node.set_strs("items", items)
}

///|
/// Reads the dropdown's option list `"items"` as a newly allocated `Array[String]` (`self.node.strs("items")`).
///
/// Built by reading `strs_count("items")` and `strs_get("items", i)` for each entry (`@kit.Node::strs`), so it returns a fresh `Array` you can read or modify without changing the control until passed back to `set_items`.
/// Returns `[]` (empty array) when list is empty, `"items"` unset, or the node has been freed. `O(n)` allocation/copy per call -- cache if you only need to compare. Meant for `Dropdown` (other widgets return `[]`).
pub fn NativeControl::items(self : NativeControl) -> Array[String] {
  self.node.strs("items")
}

///|
/// Selects dropdown item `index` by index via `self.node.set_value(index.to_double())` (**notifying** -- emits `Change` if selection changes).
///
/// Converts `index` (`Int`) to `Double` and runs the `set_value` path: for `Dropdown`, `bk_clamp_value` clamps `index` to **`>= 0`** (`vmin = 0`, `NF_HAS_MIN`) and rounds to integer (`NF_INTEGER`), but does **not** clamp to `items.length() - 1` (no `NF_HAS_MAX` unless you set `"max"`), so pass `0 <= index < items().length()` yourself.
/// When value changes, records undo and emits `Change` synchronously to the context host callback (user pick from popup also emits `Change`). Returns `true` on live node, `false` if node freed. For silent selection sync use `let _ = ctrl.set_num("value", index.to_double())`. Main thread only.
pub fn NativeControl::set_selected(self : NativeControl, index : Int) -> Bool {
  self.node.set_value(index.to_double())
}

///|
/// Returns the selected dropdown index (`self.value().to_int()`) as an `Int`.
///
/// Reads numeric `value()` and converts with `Double::to_int()`. For a `Dropdown` whose value was set via `set_value`/`set_selected` or user interaction, `value` is already an integer
/// (`NF_INTEGER`), giving the selected 0-based index into `items()`. May be out of range if `items` shrank without updating selection (`set_items` does not clamp index). Returns `0` on a freed node. Pure read.
pub fn NativeControl::selected(self : NativeControl) -> Int {
  self.value().to_int()
}

///|
/// Positions and sizes the control at `(x, y, w, h)` via kit's `Place` geometry manager (absolute placement relative to parent frame top-left).
///
/// Performs five `Unit` calls on `self.node`:
/// 1. `geom_set_manager(@kit.GeomManager::Place)` -- switches geometry manager from default/Pack to `Place` (`BK_GEOM_PLACE`).
/// 2. `geom_set("x", x)`, `geom_set("y", y)` -- top-left position in pixels relative to parent top-left (host pixels when parent is `IslandHost` root).
/// 3. `geom_set("width", w)`, `geom_set("height", h)` -- requested placed width and height in pixels (`Double`).
///
/// Returns `Unit` (does not report `Bool` status -- `geom_set` returns `Unit`; on a freed node these are safe C no-ops). Layout/render of the host or parent context reflects new geometry on next `render` pass.
/// `IslandHost::add_control(id, ctrl, x, y, w, h)` already calls `ctrl.place(x, y, w, h)` for you, so when hosting you normally don't need to call `place` separately before `add_control` (and can move hosted controls via `host.place(id, ...)`).
pub fn NativeControl::place(
  self : NativeControl,
  x : Double,
  y : Double,
  w : Double,
  h : Double
) -> Unit {
  self.node.geom_set_manager(@kit.GeomManager::Place)
  self.node.geom_set("x", x)
  self.node.geom_set("y", y)
  self.node.geom_set("width", w)
  self.node.geom_set("height", h)
}

///|
/// Makes the control visible (`visible = true`, writes `1.0`) or invisible (`false`, writes `0.0`) via `self.node.set_num("visible", ...)`.
///
/// Sets the kit `NF_VISIBLE` flag property `"visible"` (`0.0` or `1.0` numeric). Invisible nodes are skipped by painting and hit-testing in kit, so hidden controls cannot be clicked
/// or focused by pointer in a render, and their area becomes available to layout where applicable. Returns `true` when `set_num` accepted `"visible"` on a live node, `false` on dead/freed node.
/// Silent property change (no `Change` event); next `render` reflects the change.
pub fn NativeControl::set_visible(self : NativeControl, visible : Bool) -> Bool {
  self.node.set_num("visible", if visible {
    1.0
  } else {
    0.0
  })
}

///|
/// Enables (`enabled = true`, writes `1.0`) or disables (`false`, writes `0.0`) interaction on the control via `self.node.set_num("enabled", ...)`.
///
/// Sets the kit `NF_ENABLED` flag property `"enabled"`. Disabled controls draw with dimmed/disabled styling (`NODE_ENABLED(n)` checks in widget drawing) and ignore user pointer/keyboard
/// activation; programmatic property methods (`set_text`, `set_num`, `set_value`, etc.) still work on disabled controls. Returns `true` when `set_num` accepted the write on a live node, `false` on freed node.
/// Silent (no `Change` event); visible state updates on next `render`.
pub fn NativeControl::set_enabled(self : NativeControl, enabled : Bool) -> Bool {
  self.node.set_num("enabled", if enabled {
    1.0
  } else {
    0.0
  })
}

// ---- textarea editing helpers ----------------------------------------------

///|
/// Inserts `text` into a `Textarea` control's `"value"` at UTF-8 byte offset `offset` (`@kit.textarea_insert` -> `BK_textarea_insert`).
///
/// **Units**: `offset` is a **0-based UTF-8 byte offset** into the text area's text (not a character index or UTF-16 code-unit index -- for multi-byte characters like CJK or emoji, use offsets on UTF-8 character boundaries).
/// Behavior in C (`kit_textarea.c:290`): inserts bytes into text storage, advances the caret by `strlen(text)` bytes when caret was at or after `offset` (`if (t->caret >= off) t->caret += strlen(text)`),
/// clears any selection anchor (`anchor = -1`), reindexes lines and invalidates paint. This is a programmatic edit helper that does not emit `Change` via `bk_changed` or push a separate undo record by itself.
/// Returns `Unit` (no `Bool` status). **No-op on non-`Textarea` controls**: `@kit.textarea_insert` checks `node.kind() != "textarea"` and returns without touching the node, and is safe on dead nodes too.
///
/// Example:
/// ```mbt nocheck
/// let ta = NativeControl::textarea(placeholder="Notes")
/// let _ = ta.set_text("hello world")
/// ta.insert_text(0, ">> ")
/// ta.delete_text(0, 3)
/// ta.set_caret(5)
/// ta.set_selection(0, 5)
/// match ta.selection() {
///   Some((s, e)) => ignore((s, e))
///   None => ()
/// }
/// let spans = [
///   @kit.TextSpan::new(0, 5, fg=@kit.Rgba::rgb(1.0, 0.8, 0.2)),
///   @kit.TextSpan::new(6, 11, bg=@kit.Rgba::rgb(0.2, 0.3, 0.5)),
/// ]
/// ta.set_spans(spans)
/// ta.see(11)
/// let c_pos = ta.caret()
/// ignore(c_pos)
/// let _ = ta.free()
/// ()
/// ```
pub fn NativeControl::insert_text(
  self : NativeControl,
  offset : Int,
  text : String
) -> Unit {
  @kit.textarea_insert(self.node, offset, text)
}

///|
/// Deletes the UTF-8 byte range `[start, end)` from a `Textarea` control's `"value"` (`@kit.textarea_delete` -> `BK_textarea_delete`).
///
/// `start` (inclusive) and `end` (exclusive) are 0-based **UTF-8 byte offsets** into the text (`[start, end)` half-open range). In C (`kit_textarea.c:302`):
/// deletes raw bytes, adjusts caret if after `start` (`t->caret = max(start, caret - (end - start))` when `caret > start`), clears selection anchor, reindexes lines and invalidates.
/// Returns `Unit` (no success flag). Safe **no-op on non-`Textarea` controls** (guarded by `@kit.textarea_delete`'s `kind() != "textarea"` check) and dead nodes. Keep byte offsets aligned to UTF-8 character boundaries.
pub fn NativeControl::delete_text(
  self : NativeControl,
  start : Int,
  end : Int
) -> Unit {
  @kit.textarea_delete(self.node, start, end)
}

///|
/// Returns the text area's caret position as a **UTF-8 byte offset** `Int` (`@kit.textarea_caret` -> `BK_textarea_caret`).
///
/// Reads `TA(n)->caret` directly (byte offset into text, `0` at very beginning of text). Returns `0` when called on a non-`Textarea` control (`@kit.textarea_caret` checks `kind() != "textarea"`) or on a dead/freed node handle. Pure O(1) read; does not move caret or select anything.
pub fn NativeControl::caret(self : NativeControl) -> Int {
  @kit.textarea_caret(self.node)
}

///|
/// Moves the text area's caret to UTF-8 byte offset `offset` and clears any selection (`@kit.textarea_set_caret` -> `BK_textarea_set_caret`).
///
/// In C sets `t->caret = clamp(offset, 0, t->len)` (clamped into `0..text_byte_length` by C) and `t->anchor = -1` (clears selection, so `selection()` afterwards returns `None`), then invalidates paint.
/// `offset` is a 0-based **UTF-8 byte offset**. Returns `Unit`. Safe **no-op on non-`Textarea` controls** (`@kit` `kind()` guard) and freed nodes. For keeping/selecting a range instead, use `set_selection(start, end)`.
pub fn NativeControl::set_caret(self : NativeControl, offset : Int) -> Unit {
  @kit.textarea_set_caret(self.node, offset)
}

///|
/// Returns the text area's selected UTF-8 byte range `(start, end)` as `Some((start, end))`, or `None` when nothing is selected.
///
/// Wraps `@kit.textarea_selection` (`BK_textarea_selection`): in C returns non-zero only when `t->anchor >= 0 && t->anchor != t->caret`, writing the **ordered** pair
/// `(min(anchor, caret), max(anchor, caret))` (start <= end, half-open byte range `[start, end)`). Returns `None` when:
/// - selection is collapsed (`anchor == caret`) or no selection exists (`anchor < 0`), **or**
/// - called on a non-`Textarea` control (`@kit` guard returns `None` for `node.kind() != "textarea"`), or on a dead/freed node handle.
///
/// Offsets are 0-based **UTF-8 byte offsets** (slice text bytes accordingly, not character indices). Pure read; returns a fresh tuple `Option` value. Main thread only.
pub fn NativeControl::selection(self : NativeControl) -> (Int, Int)? {
  @kit.textarea_selection(self.node)
}

///|
/// Selects the byte range from `start` to `end` in a `Textarea` control (`@kit.textarea_set_selection` -> `BK_textarea_set_selection`).
///
/// In C sets `t->anchor = clamp(start, 0, t->len)` and `t->caret = clamp(end, 0, t->len)` (clamped to `0..text_byte_length`) and invalidates paint. Both arguments are **UTF-8 byte offsets**.
/// Direction and readback notes: `anchor` stores `start` and `caret` stores `end` (`selection()` later reports the sorted pair `(min, max)` and returns `None` when `start == end` because a collapsed
/// selection has `anchor == caret`). For interactive copy/cut in the host context to include selection, kit's selection state is what `selection()` reflects. Returns `Unit`; safe no-op on non-`Textarea` controls and dead nodes.
pub fn NativeControl::set_selection(
  self : NativeControl,
  start : Int,
  end : Int
) -> Unit {
  @kit.textarea_set_selection(self.node, start, end)
}

///|
/// Replaces all styled text spans of a `Textarea` control with `spans` (`Array[@kit.TextSpan]`), copied by kit.
///
/// `spans` elements are `@kit.TextSpan` records (`start : Int`, `end : Int` UTF-8 byte offsets, optional `fg : @kit.Rgba?` foreground colour and `bg : @kit.Rgba?` background highlight colour --
/// construct with `@kit.TextSpan::new(start, end, fg?=..., bg?=...)`). `fg`/`bg` colours are straight-alpha `0.0..1.0` floats (`Rgba`), `None` keeps default text colour / no highlight.
/// C `BK_textarea_set_spans` frees previous spans and `memcpy`-copies the new array into C heap storage (`calloc(count)`), so `spans` array and `TextSpan` values need not be retained afterwards.
/// Pass an empty array `[]` to clear all styling spans (`@kit` passes count `0` with a dummy span safely). Purely visual styling -- does not change `"value"` text, caret or selection.
/// Returns `Unit`; safe no-op on non-`Textarea` controls (`@kit` `kind()` guard) and freed nodes. Invalidates paint for next render. Main thread only.
pub fn NativeControl::set_spans(
  self : NativeControl,
  spans : Array[@kit.TextSpan]
) -> Unit {
  @kit.textarea_set_spans(self.node, spans)
}

///|
/// Scrolls a `Textarea` control so that the line containing UTF-8 byte offset `offset` is visible (`@kit.textarea_see` -> `BK_textarea_see`).
///
/// `offset` is a 0-based **UTF-8 byte offset** into the text (identifies which line to scroll into view -- typical use: pass `caret()` after programmatic insertion to keep caret's line visible).
/// Adjusts the text area's vertical scroll offset in kit pixels as needed (does nothing if already visible) and invalidates. Returns `Unit` -- no scroll offset or status returned. Safe **no-op on non-`Textarea` controls** and freed nodes. Re-render afterwards to see updated pixels.
pub fn NativeControl::see(self : NativeControl, offset : Int) -> Unit {
  @kit.textarea_see(self.node, offset)
}
