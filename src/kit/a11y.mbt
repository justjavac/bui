// Accessibility (C: BK_a11y_supported/wanted/set_subtree/tree/action,
// BKA11yNode, BKA11yRequest, BK_ROLE_*, BK_A11Y_* flags and actions).

///|
/// C: `int BK_a11y_supported(void)`
///
/// `true` when the kit was built with the `a11y` feature; otherwise
/// `a11y_wanted` is `false`, `a11y_set_subtree` / `a11y_action` return
/// `false` and `a11y_tree` reports an empty tree.
pub fn a11y_supported() -> Bool {
  @bui.a11y_supported() != 0
}

///|
/// C: `int BK_a11y_wanted(const BKNode * node)`
///
/// `true` while a screen reader reads the context `node` is in: only then
/// does a host need to keep its subtrees (the root gets `EventKind::A11yTree`).
pub fn a11y_wanted(node : Node) -> Bool {
  @bui.a11y_wanted(node.inner) != 0
}

///|
/// One entry of a host accessibility subtree (C: `BKA11yNode`).
/// `role` and `flags` take the `@bui.BK_ROLE_*` / `@bui.BK_A11Y_*` constants;
/// `parent` is the index of the parent entry in the same flat array (-1 for
/// the first); `widget` ties the entry to a kit node.
pub(all) struct A11yNode {
  /// Unique nonzero id of the entry (requests name it back).
  id : UInt64
  /// Index of the parent entry in the array (-1 for the root entry).
  parent : Int
  /// `BK_ROLE_*` role.
  role : Int
  /// Heading/list nesting level.
  level : Int
  /// `BK_A11Y_*` state bits.
  flags : Int
  /// Accessible name.
  name : String
  /// Accessible description.
  description : String
  /// Current value text.
  value : String
  /// Bounds in window pixels.
  x : Double
  /// Bounds in window pixels.
  y : Double
  /// Bounds in window pixels.
  w : Double
  /// Bounds in window pixels.
  h : Double
  /// Numeric value (sliders, spin buttons, meters).
  num : Double
  /// Numeric minimum.
  min : Double
  /// Numeric maximum.
  max : Double
  /// Numeric step.
  step : Double
  /// The kit node the entry stands for (optional).
  widget : Node?
}

///|
/// Creates an `A11yNode` entry. Defaults: `id = 0` (pass a unique nonzero id to
/// `a11y_set_subtree`), `parent = -1`, `role` = `@bui.BK_ROLE_GENERIC`, `name = ""`, and zero/empty
/// values with `widget = None` for all other fields.
pub fn A11yNode::new(
  id? : UInt64,
  parent? : Int,
  role? : Int,
  name? : String
) -> A11yNode {
  {
    id: id.unwrap_or(0UL),
    parent: parent.unwrap_or(-1),
    role: role.unwrap_or(@bui.BK_ROLE_GENERIC),
    level: 0,
    flags: 0,
    name: name.unwrap_or(""),
    description: "",
    value: "",
    x: 0.0,
    y: 0.0,
    w: 0.0,
    h: 0.0,
    num: 0.0,
    min: 0.0,
    max: 0.0,
    step: 0.0,
    widget: None,
  }
}

///|
/// Returns a copy of this entry with heading/list nesting `level` set.
pub fn A11yNode::with_level(self : A11yNode, level : Int) -> A11yNode {
  { ..self, level }
}

///|
/// Returns a copy of this entry with `BK_A11Y_*` state `flags` set.
pub fn A11yNode::with_flags(self : A11yNode, flags : Int) -> A11yNode {
  { ..self, flags }
}

///|
/// Returns a copy of this entry with accessible `description` set.
pub fn A11yNode::with_description(self : A11yNode, description : String) -> A11yNode {
  { ..self, description }
}

///|
/// Returns a copy of this entry with current `value` text set.
pub fn A11yNode::with_value(self : A11yNode, value : String) -> A11yNode {
  { ..self, value }
}

///|
/// Returns a copy of this entry with bounds `(x, y, w, h)` in window pixels.
pub fn A11yNode::with_rect(
  self : A11yNode,
  x : Double,
  y : Double,
  w : Double,
  h : Double
) -> A11yNode {
  { ..self, x, y, w, h }
}

///|
/// Returns a copy of this entry with numeric value `num` and range/step `(min, max, step)`.
pub fn A11yNode::with_numeric(
  self : A11yNode,
  num : Double,
  min : Double,
  max : Double,
  step : Double
) -> A11yNode {
  { ..self, num, min, max, step }
}

///|
/// Returns a copy of this entry tied to kit `widget` (`widget` set to `Some(widget)`).
pub fn A11yNode::with_widget(self : A11yNode, widget : Node) -> A11yNode {
  { ..self, widget: Some(widget) }
}

///|
/// A screen reader request (C: `BKA11yRequest`) — the payload of an
/// `EventKind::A11yAction` event or of `a11y_action`. `action` is one of
/// `@bui.BK_A11Y_CLICK` ... `@bui.BK_A11Y_SCROLL_INTO_VIEW`; `text` carries
/// `BK_A11Y_SET_VALUE`'s text (empty: `num` is used).
pub(all) struct A11yRequest {
  /// The tree entry's `id` (`BK_a11y_action`), or the host's key on events.
  id : UInt64
  /// `BK_A11Y_*` action.
  action : Int
  /// Numeric value for `BK_A11Y_SET_VALUE`.
  num : Double
  /// Text value for `BK_A11Y_SET_VALUE` (`""` when none).
  text : String
}

///|
/// Creates an `A11yRequest` for entry `id` and `BK_A11Y_*` `action` (`num` defaults to `0.0`, `text` to `""`).
pub fn A11yRequest::new(
  id : UInt64,
  action : Int,
  num? : Double,
  text? : String
) -> A11yRequest {
  { id, action, num: num.unwrap_or(0.0), text: text.unwrap_or("") }
}

///|
fn a11y_request_of_bui(req : @bui.A11yRequest) -> A11yRequest {
  {
    id: req.get_id(),
    action: req.get_action(),
    num: req.get_num(),
    text: req.get_text(),
  }
}

///|
fn a11y_request_to_bui(req : A11yRequest) -> @bui.A11yRequest {
  let b = @bui.a11y_request_new_strings()
  b.set_id(req.id)
  b.set_action(req.action)
  b.set_num(req.num)
  b.set_text(req.text)
  b
}

///|
fn a11y_node_to_bui(n : A11yNode) -> @bui.A11yNode {
  let b = @bui.a11y_node_new_strings()
  b.set_id(n.id)
  b.set_parent(n.parent)
  b.set_role(n.role)
  b.set_level(n.level)
  b.set_flags(n.flags)
  b.set_x(Float::from_double(n.x))
  b.set_y(Float::from_double(n.y))
  b.set_w(Float::from_double(n.w))
  b.set_h(Float::from_double(n.h))
  b.set_num(n.num)
  b.set_min(n.min)
  b.set_max(n.max)
  b.set_step(n.step)
  b.set_name(n.name)
  b.set_description(n.description)
  b.set_value(n.value)
  match n.widget {
    Some(w) => b.set_widget(w.inner)
    None => ()
  }
  b
}

///|
fn a11y_node_of_bui(b : @bui.A11yNode) -> A11yNode {
  let widget = match b.get_widget() {
    Some(w) => Some(node_wrap(w, false))
    None => None
  }
  {
    id: b.get_id(),
    parent: b.get_parent(),
    role: b.get_role(),
    level: b.get_level(),
    flags: b.get_flags(),
    name: b.get_name(),
    description: b.get_description(),
    value: b.get_value(),
    x: b.get_x().to_double(),
    y: b.get_y().to_double(),
    w: b.get_w().to_double(),
    h: b.get_h().to_double(),
    num: b.get_num(),
    min: b.get_min(),
    max: b.get_max(),
    step: b.get_step(),
    widget,
  }
}

///|
/// C: `int BK_a11y_set_subtree(BKNode * node, const BKA11yNode * nodes, int n)`
///
/// Attaches a flat accessibility subtree to `node` (replacing the node's own
/// children; an empty array removes it). The kit copies and validates the
/// nodes: ids nonzero and unique, parents earlier, roles/flags/strings valid.
/// Returns `false` for bad input (the previous subtree stays).
pub fn a11y_set_subtree(node : Node, nodes : Array[A11yNode]) -> Bool {
  let n = nodes.length()
  if n == 0 {
    let empty : FixedArray[@bui.A11yNode] = []
    return @bui.a11y_set_subtree(node.inner, empty) != 0
  }
  let boxes : Array[@bui.A11yNode] = []
  for i = 0; i < n; i = i + 1 {
    boxes.push(a11y_node_to_bui(nodes[i]))
  }
  let arr : FixedArray[@bui.A11yNode] = FixedArray::make(n, boxes[0])
  for i = 0; i < n; i = i + 1 {
    arr[i] = boxes[i]
  }
  @bui.a11y_set_subtree(node.inner, arr) != 0
}

///|
/// C: `int BK_a11y_tree(BKContext * ctx, const char * title, const BKA11yNode ** r_nodes, uint64_t * r_focus)`
///
/// Reads the accessibility tree the kit currently describes (root first, a
/// `BK_ROLE_WINDOW` named `title`) and the id of the focused node, or `None`
/// when there is no context. Without the `a11y` build feature the tree is
/// empty. The strings are copied out of the C tree immediately.
pub fn a11y_tree(ctx : Context, title : String) -> (Array[A11yNode], UInt64)? {
  match @bui.a11y_tree(ctx.inner, title) {
    Some((nodes, focus)) => {
      let out : Array[A11yNode] = []
      for i = 0; i < nodes.length(); i = i + 1 {
        out.push(a11y_node_of_bui(nodes[i]))
      }
      Some((out, focus))
    }
    None => None
  }
}

///|
/// C: `int BK_a11y_action(BKContext * ctx, const BKA11yRequest * req)`
///
/// Performs a screen reader's request on a node of the last `a11y_tree`.
/// Returns whether it was done (`false` without the `a11y` feature).
pub fn a11y_action(ctx : Context, req : A11yRequest) -> Bool {
  @bui.a11y_action(ctx.inner, a11y_request_to_bui(req)) != 0
}
