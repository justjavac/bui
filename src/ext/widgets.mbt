// Native control widgets (the kit's real widget nodes) for control islands:
// typed constructors and property helpers over `@kit.Node`.

///|
/// The kinds of native kit widget exposed as a control island.
pub(all) enum ControlKind {
  Text
  Search
  Number
  Textarea
  Slider
  Checkbox
  Radio
  Toggle
  Dropdown
  Button
}

///|
/// A native kit widget node with typed accessors. `place` positions it at an
/// absolute rectangle via the `Place` geometry manager.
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
/// Creates a control of the given kind.
pub fn NativeControl::new(kind : ControlKind) -> NativeControl {
  let node = @kit.Node::new(control_node_kind(kind)).unwrap()
  { node, kind }
}

///|
/// A single-line text input (`value` string).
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
/// A search input.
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
/// A number input (`min?` / `max?` optionally constrain the value).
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
/// A multi-line text area with full caret/selection/clipboard/undo support.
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
/// A slider (`min`/`max` default 0..1).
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
/// A checkbox with a label.
pub fn NativeControl::checkbox(text? : String) -> NativeControl {
  let c = NativeControl::new(Checkbox)
  match text {
    Some(s) => {
      let _ = c.node.set_str("text", s)
    }
    None => ()
  }
  c
}

///|
/// A radio button with a label (check with `checked` / `set_checked`).
pub fn NativeControl::radio(text? : String) -> NativeControl {
  let c = NativeControl::new(Radio)
  match text {
    Some(s) => {
      let _ = c.node.set_str("text", s)
    }
    None => ()
  }
  c
}

///|
/// A toggle switch with a label.
pub fn NativeControl::toggle(text? : String) -> NativeControl {
  let c = NativeControl::new(Toggle)
  match text {
    Some(s) => {
      let _ = c.node.set_str("text", s)
    }
    None => ()
  }
  c
}

///|
/// A dropdown with `items`; `selected` picks the initial index.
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
/// A push button with `text`.
pub fn NativeControl::button(text : String) -> NativeControl {
  let c = NativeControl::new(Button)
  let _ = c.node.set_str("text", text)
  c
}

///|
/// The underlying kit node (owned wrapper; the host tree owns the actual
/// node once added).
pub fn NativeControl::node(self : NativeControl) -> @kit.Node {
  self.node
}

///|
/// Returns the `ControlKind` of this control.
pub fn NativeControl::kind(self : NativeControl) -> ControlKind {
  self.kind
}

///|
/// Frees the control node (no-op once the host tree owns it and is freed).
pub fn NativeControl::free(self : NativeControl) -> Bool {
  self.node.free()
}

///|
fn NativeControl::text_key(self : NativeControl) -> String {
  match self.kind {
    Button | Checkbox | Toggle => "text"
    _ => "value"
  }
}

///|
/// Sets the control's text (`value` for text-like inputs, `text` for button /
/// checkbox / toggle labels).
pub fn NativeControl::set_text(self : NativeControl, text : String) -> Bool {
  self.node.set_str(self.text_key(), text)
}

///|
/// Reads the control's text (empty string when unset).
pub fn NativeControl::text(self : NativeControl) -> String {
  match self.node.get_str(self.text_key()) {
    Some(s) => s
    None => ""
  }
}

///|
/// Sets the control's numeric value (`value`, notifying change handlers).
pub fn NativeControl::set_value(self : NativeControl, value : Double) -> Bool {
  self.node.set_value(value)
}

///|
/// Reads the control's numeric value.
pub fn NativeControl::value(self : NativeControl) -> Double {
  self.node.get_num("value")
}

///|
/// Sets one numeric property (`min`, `max`, `step`, `rows`, `precision`, ...).
pub fn NativeControl::set_num(self : NativeControl, key : String, value : Double) -> Bool {
  self.node.set_num(key, value)
}

///|
/// Reads one numeric property.
pub fn NativeControl::get_num(self : NativeControl, key : String) -> Double {
  self.node.get_num(key)
}

///|
/// Sets the placeholder text of a text-like input.
pub fn NativeControl::set_placeholder(self : NativeControl, text : String) -> Bool {
  self.node.set_str("placeholder", text)
}

///|
/// Sets a checkbox/toggle checked state.
pub fn NativeControl::set_checked(self : NativeControl, on : Bool) -> Bool {
  self.set_value(if on {
    1.0
  } else {
    0.0
  })
}

///|
/// Whether a checkbox/toggle is checked.
pub fn NativeControl::checked(self : NativeControl) -> Bool {
  self.value() > 0.5
}

///|
/// Replaces dropdown items.
pub fn NativeControl::set_items(self : NativeControl, items : Array[String]) -> Bool {
  self.node.set_strs("items", items)
}

///|
/// Reads dropdown items.
pub fn NativeControl::items(self : NativeControl) -> Array[String] {
  self.node.strs("items")
}

///|
/// Selects a dropdown index.
pub fn NativeControl::set_selected(self : NativeControl, index : Int) -> Bool {
  self.node.set_value(index.to_double())
}

///|
/// The selected dropdown index.
pub fn NativeControl::selected(self : NativeControl) -> Int {
  self.value().to_int()
}

///|
/// Positions the control at `(x, y, w, h)` in the host frame via `Place`.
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
/// Makes the control visible/invisible (`visible` property).
pub fn NativeControl::set_visible(self : NativeControl, visible : Bool) -> Bool {
  self.node.set_num("visible", if visible {
    1.0
  } else {
    0.0
  })
}

///|
/// Makes the control enabled/disabled (`enabled` property).
pub fn NativeControl::set_enabled(self : NativeControl, enabled : Bool) -> Bool {
  self.node.set_num("enabled", if enabled {
    1.0
  } else {
    0.0
  })
}

// ---- textarea editing helpers ----------------------------------------------

///|
/// Inserts `text` into a text area's `"value"` at byte offset `offset`.
pub fn NativeControl::insert_text(
  self : NativeControl,
  offset : Int,
  text : String
) -> Unit {
  @kit.textarea_insert(self.node, offset, text)
}

///|
/// Deletes the byte range `[start, end)` from a text area's `"value"`.
pub fn NativeControl::delete_text(
  self : NativeControl,
  start : Int,
  end : Int
) -> Unit {
  @kit.textarea_delete(self.node, start, end)
}

///|
/// Returns the text area's caret position as a byte offset.
pub fn NativeControl::caret(self : NativeControl) -> Int {
  @kit.textarea_caret(self.node)
}

///|
/// Moves the text area's caret to byte offset `offset`.
pub fn NativeControl::set_caret(self : NativeControl, offset : Int) -> Unit {
  @kit.textarea_set_caret(self.node, offset)
}

///|
/// Returns the text area's selected byte range `(start, end)`, or `None` when nothing is selected.
pub fn NativeControl::selection(self : NativeControl) -> (Int, Int)? {
  @kit.textarea_selection(self.node)
}

///|
/// Selects the byte range `[start, end)` in the text area.
pub fn NativeControl::set_selection(
  self : NativeControl,
  start : Int,
  end : Int
) -> Unit {
  @kit.textarea_set_selection(self.node, start, end)
}

///|
/// Replaces the text area's styled ranges with `spans` (copied by the kit).
pub fn NativeControl::set_spans(
  self : NativeControl,
  spans : Array[@kit.TextSpan]
) -> Unit {
  @kit.textarea_set_spans(self.node, spans)
}

///|
/// Scrolls the text area so the line at byte offset `offset` is visible.
pub fn NativeControl::see(self : NativeControl, offset : Int) -> Unit {
  @kit.textarea_see(self.node, offset)
}
