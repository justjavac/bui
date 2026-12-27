// Nodes, properties, geometry managers, tree operations
// (C: BK_node_*, BK_set_*, BK_get_*, BK_strs_*, BK_geom_*, BK_frame_grid_weight,
//  BK_link_fields, BK_node_clear_marks).

///|
/// A kit node type (`BK_node_new` type name). The 47 public types of the kit
/// are variants; `Raw(name)` passes any other type name through (the kit
/// registers more internal classes, see `docs/kit-coverage.md`).
pub(all) enum NodeKind {
  /// Container for pack/grid/place children (`"frame"` node type).
  Frame
  /// Vertical stack of children (`"column"` node type).
  Column
  /// Horizontal row of children (`"row"` node type).
  Row
  /// Grid layout container (`"grid"` node type).
  Grid
  /// Box grouping related widgets (`"box"` node type).
  Box
  /// Collapsible panel with a header (`"panel"` node type).
  Panel
  /// Tabbed container (`"tabs"` node type).
  Tabs
  /// Side-oriented tabs (`"sidetabs"` node type).
  Sidetabs
  /// Scrollable viewport container (`"scroll"` node type).
  Scroll
  /// Scrollbar widget (`"scrollbar"` node type).
  Scrollbar
  /// Static text label (`"label"` node type).
  Label
  /// Separator line (`"separator"` node type).
  Separator
  /// Progress bar (`"progress"` node type).
  Progress
  /// Push button (emits `Click`) (`"button"` node type).
  Button
  /// Toggle button with boolean value (`"toggle"` node type).
  Toggle
  /// Checkbox control (`"checkbox"` node type).
  Checkbox
  /// Radio button (`"radio"` node type).
  Radio
  /// Property decorator dot / keyframe diamond (`"decorator"` node type).
  Decorator
  /// Single-line text input field (`"text"` node type).
  Text
  /// Search text input field (`"search"` node type).
  Search
  /// Keyboard shortcut capture field (`"hotkey"` node type).
  Hotkey
  /// Numeric input field with step arrows (`"number"` node type).
  Number
  /// Numeric slider (`"slider"` node type).
  Slider
  /// Dropdown combo-box selector (`"dropdown"` node type).
  Dropdown
  /// Enum choice selector (radio-group options) (`"enum"` node type).
  Enum
  /// Colour swatch opening a colour picker (`"swatch"` node type).
  Swatch
  /// Popover popup trigger node (`"popover"` node type).
  Popover
  /// Button opening a `MenuItem` menu (`"menubutton"` node type).
  Menubutton
  /// Menu bar container (`"menubar"` node type).
  Menubar
  /// List box (`"list"` node type).
  List
  /// Hierarchical tree view (`"tree"` node type).
  Tree
  /// Grid view of items/tiles (`"gridview"` node type).
  Gridview
  /// Canvas display-list node (see `canvas_set_item`) (`"canvas"` node type).
  Canvas
  /// Multi-line text area (`"value"` string property) (`"textarea"` node type).
  Textarea
  /// Image node fitted to its box (`"image"` node type).
  Image
  /// Colour ramp editor (`ramp_set` / `ramp_get`) (`"ramp"` node type).
  Ramp
  /// Curve mapping widget (`curve_set` / `curve_get`) (`"curve"` node type).
  Curve
  /// Normal-vector sphere widget (`"normal"` node type).
  Normal
  /// Histogram display (`histogram_set`) (`"histogram"` node type).
  Histogram
  /// Host-drawn custom node (`CustomClass::attach`) (`"custom"` node type).
  Custom
  /// Blender-style screen of docked areas (`"screen"` node type).
  Screen
  /// Area node inside a `Screen` (`"area"` node type).
  Area
  /// Sidebar tab strip (`"sidebar"` node type).
  Sidebar
  /// Embedded file browser (`"filebrowser"` node type).
  Filebrowser
  /// Horizontal split layout container (`"split"` node type).
  Split
  /// Popup menu node (`"menu"` node type).
  Menu
  /// Pie menu node (`"pie"` node type).
  Pie
  /// Any other C node type name passed verbatim to `BK_node_new`.
  Raw(String)
}

///|
/// The C type name of this kind.
pub fn NodeKind::to_name(self : NodeKind) -> String {
  match self {
    Frame => "frame"
    Column => "column"
    Row => "row"
    Grid => "grid"
    Box => "box"
    Panel => "panel"
    Tabs => "tabs"
    Sidetabs => "sidetabs"
    Scroll => "scroll"
    Scrollbar => "scrollbar"
    Label => "label"
    Separator => "separator"
    Progress => "progress"
    Button => "button"
    Toggle => "toggle"
    Checkbox => "checkbox"
    Radio => "radio"
    Decorator => "decorator"
    Text => "text"
    Search => "search"
    Hotkey => "hotkey"
    Number => "number"
    Slider => "slider"
    Dropdown => "dropdown"
    Enum => "enum"
    Swatch => "swatch"
    Popover => "popover"
    Menubutton => "menubutton"
    Menubar => "menubar"
    List => "list"
    Tree => "tree"
    Gridview => "gridview"
    Canvas => "canvas"
    Textarea => "textarea"
    Image => "image"
    Ramp => "ramp"
    Curve => "curve"
    Normal => "normal"
    Histogram => "histogram"
    Custom => "custom"
    Screen => "screen"
    Area => "area"
    Sidebar => "sidebar"
    Filebrowser => "filebrowser"
    Split => "split"
    Menu => "menu"
    Pie => "pie"
    Raw(name) => name
  }
}

///|
/// The geometry manager of a node's children (`BK_geom_set_manager`).
/// `Pack` places children along the node's axis, `Grid` in a grid (Blender's
/// layout panels), `Place` at explicit coordinates.
pub(all) enum GeomManager {
  /// No geometry manager (`BK_GEOM_NONE`, `0`).
  None
  /// Tk pack manager (`1`): `"side"`, `"fill"`, `"expand"`, padding and anchor.
  Pack
  /// Tk grid manager (`2`): `"row"`, `"column"`, spans, `"sticky"`.
  Grid
  /// Tk place manager (`3`): explicit `"x"`/`"y"` or relative `"relx"`/`"rely"`.
  Place
}

///|
/// Decodes a `BK_GEOM_*` integer (`0` None, `1` Pack, `2` Grid, `3` Place; else `None`).
pub fn GeomManager::from_int(v : Int) -> GeomManager {
  match v {
    1 => GeomManager::Pack
    2 => GeomManager::Grid
    3 => GeomManager::Place
    _ => GeomManager::None
  }
}

///|
/// Returns the `BK_GEOM_*` integer of this manager (`0..3`).
pub fn GeomManager::to_int(self : GeomManager) -> Int {
  match self {
    GeomManager::None => 0
    GeomManager::Pack => 1
    GeomManager::Grid => 2
    GeomManager::Place => 3
  }
}

///|
/// An anchor bit mask for `geom_set` / grid cells (`BK_ANCHOR_*`).
pub const ANCHOR_N : Int = 1

///|
/// Bottom (south) anchor bit (`BK_ANCHOR_S`, value `2`).
pub const ANCHOR_S : Int = 2

///|
/// Left (west) anchor bit (`BK_ANCHOR_W`, value `4`).
pub const ANCHOR_W : Int = 4

///|
/// Right (east) anchor bit (`BK_ANCHOR_E`, value `8`).
pub const ANCHOR_E : Int = 8

///|
/// A handle to a kit node. `owned` nodes (from `Node::new`) are freed by
/// `free()` (or when the wrapper is collected); borrowed nodes (from
/// `child()`, `parent()`, `context()`, `hit_at()`, ...) never free the C
/// node — `free()` on them is a no-op returning `false`.
///
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let button = Node::new(NodeKind::Button).unwrap()
/// let _ = button.set_str("text", "OK")
/// let _ = root.add(button)
/// let _ = root.free()
/// ```
pub struct Node {
  priv inner : @bui.Node
  priv owned : Bool
}

///|
fn node_wrap(inner : @bui.Node, owned : Bool) -> Node {
  { inner, owned }
}

///|
/// The underlying `@bui` handle (escape hatch, not needed for normal use).
pub fn Node::raw(self : Node) -> @bui.Node {
  self.inner
}

///|
/// C: `BK_node_new(const char * type)`
///
/// Creates a node of the given kind, or `None` for an unknown type name.
pub fn Node::new(kind : NodeKind) -> Node? {
  match @bui.node_new(kind.to_name()) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// C: `BK_node_new(const char * type)`
///
/// Creates a node from a raw kit type name (`"frame"`, `"button"`, ...).
pub fn Node::new_raw(kind : String) -> Node? {
  match @bui.node_new(kind) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// C: `BK_node_free(BKNode * node)`
///
/// Frees an owned node and its whole subtree. A borrowed handle is left
/// untouched and `false` is returned; freeing an already freed node returns
/// `false`.
pub fn Node::free(self : Node) -> Bool {
  if self.owned && self.inner.is_owned() {
    drop_node_media_keep(@bui.node_addr(self.inner))
    @bui.node_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// C: `const char * BK_node_type(const BKNode * node)`
///
/// The kit type name of the node.
pub fn Node::kind(self : Node) -> String {
  @bui.node_type(self.inner).unwrap_or("")
}

///|
/// C: `int BK_node_add(BKNode * parent, BKNode * child, int index)`
///
/// Appends `child` to `self` (like `insert(child, -1)`). Returns `false` for
/// a cycle or an invalid child.
pub fn Node::add(self : Node, child : Node) -> Bool {
  @bui.node_add(self.inner, child.inner, -1) != 0
}

///|
/// C: `int BK_node_add(BKNode * parent, BKNode * child, int index)`
///
/// Inserts `child` at `index` (`-1` appends). Returns `false` on failure.
pub fn Node::insert(self : Node, child : Node, index : Int) -> Bool {
  @bui.node_add(self.inner, child.inner, index) != 0
}

///|
/// C: `void BK_node_remove(BKNode * parent, BKNode * child)`
///
/// Detaches `child` from `self` without freeing it.
pub fn Node::remove(self : Node, child : Node) -> Unit {
  @bui.node_remove(self.inner, child.inner)
}

///|
/// C: `int BK_node_move(BKNode * parent, BKNode * child, int index)`
///
/// Moves an existing child to `index` (keeps focus and state).
pub fn Node::move(self : Node, child : Node, index : Int) -> Bool {
  @bui.node_move(self.inner, child.inner, index) != 0
}

///|
/// C: `int BK_node_child_count(const BKNode * node)`
pub fn Node::child_count(self : Node) -> Int {
  @bui.node_child_count(self.inner)
}

///|
/// C: `BKNode * BK_node_child(const BKNode * node, int i)`
///
/// Borrowed handle to child `i`, or `None` when out of range.
pub fn Node::child(self : Node, index : Int) -> Node? {
  match @bui.node_child(self.inner, index) {
    Some(inner) => Some({ inner, owned: false })
    None => None
  }
}

///|
/// C: `BKNode * BK_node_parent(const BKNode * node)`
///
/// Borrowed handle to the parent node, or `None` for a root.
pub fn Node::parent(self : Node) -> Node? {
  match @bui.node_parent(self.inner) {
    Some(inner) => Some({ inner, owned: false })
    None => None
  }
}

///|
/// C: `void BK_node_rect(const BKNode * node, int * r_rect)`
///
/// The node's rectangle after layout in **window/raster coordinates**
/// (`x`, `y` include the node position and root scroll offset; zero before
/// the first layout). Matches the `rect` passed to `CustomClass.draw`;
/// `CustomEvent.x`/`y` are relative to this rectangle's top-left.
pub fn Node::rect(self : Node) -> Rect {
  let r : FixedArray[Int] = [0, 0, 0, 0]
  @bui.node_rect(self.inner, r)
  { x: r[0], y: r[1], w: r[2], h: r[3] }
}

///|
/// Converts a node-local point (e.g. `CustomEvent.x`, `CustomEvent.y`) into
/// window/raster pixel coordinates using this node's laid-out `rect()`.
///
/// ```mbt nocheck
/// let (wx, wy) = canvas.local_to_window(ev.x, ev.y)
/// ```
pub fn Node::local_to_window(self : Node, x : Double, y : Double) -> (Double, Double) {
  let r = self.rect()
  (r.x.to_double() + x, r.y.to_double() + y)
}

///|
/// Inverse of `Node::local_to_window`: converts a window/raster point into
/// coordinates local to this node's top-left corner.
pub fn Node::window_to_local(self : Node, x : Double, y : Double) -> (Double, Double) {
  let r = self.rect()
  (x - r.x.to_double(), y - r.y.to_double())
}


///|
/// C: `void BK_node_natural(BKNode * node, int * r_size)`
///
/// The node's natural (content) size.
pub fn Node::natural(self : Node) -> Size {
  let r : FixedArray[Int] = [0, 0]
  @bui.node_natural(self.inner, r)
  { w: r[0], h: r[1] }
}

///|
/// C: `void BK_node_invalidate(BKNode * node)`
pub fn Node::invalidate(self : Node) -> Unit {
  @bui.node_invalidate(self.inner)
}

///|
/// C: `void BK_node_relayout(BKNode * node)`
pub fn Node::relayout(self : Node) -> Unit {
  @bui.node_relayout(self.inner)
}

///|
/// C: `BKContext * BK_node_context(const BKNode * node)`
///
/// The context the node is shown in, or `None` while detached. Borrowed.
pub fn Node::context(self : Node) -> Context? {
  match @bui.node_context(self.inner) {
    Some(inner) => Some({ inner, owned: false })
    None => None
  }
}

///|
/// C: `void BK_node_clear_marks(BKNode * node)`
///
/// Clears host-drawn tree marks of the node and its descendants without
/// calling them (call before freeing a subtree whose marks hold callbacks).
pub fn Node::clear_marks(self : Node) -> Unit {
  @bui.node_clear_marks(self.inner)
}

// ---- properties ------------------------------------------------------------

///|
/// C: `int BK_set_num(BKNode * node, const char * key, double value)`
///
/// Sets a numeric (or boolean, 0/1) property. Returns `true` when the key is
/// known for this node type.
pub fn Node::set_num(self : Node, key : String, value : Double) -> Bool {
  @bui.set_num(self.inner, key, value) != 0
}

///|
/// C: `int BK_set_str(BKNode * node, const char * key, const char * value)`
///
/// Sets a string property (`"text"`, `"value"`, `"edit"`, ...).
pub fn Node::set_str(self : Node, key : String, value : String) -> Bool {
  @bui.set_str(self.inner, key, value) != 0
}

///|
/// C: `int BK_set_color(BKNode * node, const char * key, const float * rgba)`
///
/// Sets a colour property (`"bg"`, `"color"`, ...).
pub fn Node::set_color(self : Node, key : String, color : Rgba) -> Bool {
  @bui.set_color(self.inner, key, color.to_floats()) != 0
}

///|
/// C: `int BK_set_strs(BKNode * node, const char * key, const char *const * values, int n)`
///
/// Sets a string-list property (dropdown items, tab labels, ...).
pub fn Node::set_strs(self : Node, key : String, values : Array[String]) -> Bool {
  let arr = FixedArray::from_array(values[:])
  @bui.set_strs(self.inner, key, arr, values.length()) != 0
}

///|
/// C: `double BK_get_num(BKNode * node, const char * key)`
pub fn Node::get_num(self : Node, key : String) -> Double {
  @bui.get_num(self.inner, key)
}

///|
/// C: `const char * BK_get_str(BKNode * node, const char * key)`
///
/// A string property, or `None` when unset.
pub fn Node::get_str(self : Node, key : String) -> String? {
  @bui.get_str(self.inner, key)
}

///|
/// C: `int BK_get_color(BKNode * node, const char * key, float * r_rgba)`
///
/// A colour property, or `None` when unset.
pub fn Node::get_color(self : Node, key : String) -> Rgba? {
  let a : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  if @bui.get_color(self.inner, key, a) != 0 {
    Some(rgba_from_floats(a))
  } else {
    None
  }
}

///|
/// C: `int BK_strs_count(BKNode * node, const char * key)`
///
/// Number of entries of a string-list property.
pub fn Node::strs_count(self : Node, key : String) -> Int {
  @bui.strs_count(self.inner, key)
}

///|
/// C: `const char * BK_strs_get(BKNode * node, const char * key, int i)`
pub fn Node::strs_get(self : Node, key : String, index : Int) -> String? {
  @bui.strs_get(self.inner, key, index)
}

///|
/// C: `int BK_strs_count` + `const char * BK_strs_get`
///
/// Every entry of a string-list property.
pub fn Node::strs(self : Node, key : String) -> Array[String] {
  let out : Array[String] = []
  let n = self.strs_count(key)
  for i = 0; i < n; i = i + 1 {
    match self.strs_get(key, i) {
      Some(s) => out.push(s)
      None => ()
    }
  }
  out
}

///|
/// Sets the node's value and notifies (`BK_set_num` with `"set_value"`):
/// triggers `BK_EV_CHANGE`. The canonical write for sliders, numbers, toggles.
pub fn Node::set_value(self : Node, value : Double) -> Bool {
  self.set_num("set_value", value)
}

// ---- geometry managers -----------------------------------------------------

///|
/// C: `void BK_geom_set_manager(BKNode * child, int manager)`
pub fn Node::geom_set_manager(self : Node, manager : GeomManager) -> Unit {
  @bui.geom_set_manager(self.inner, manager.to_int())
}

///|
/// C: `int BK_geom_manager(const BKNode * child)`
pub fn Node::geom_manager(self : Node) -> GeomManager {
  GeomManager::from_int(@bui.geom_manager(self.inner))
}

///|
/// C: `void BK_geom_set(BKNode * child, const char * key, double value)`
///
/// Sets a geometry-manager option (`"fill"`, `"expand"`, `"pady0"`, `"span"`,
/// `"col"`, `"row"`, ... — see the kit header and README key table).
pub fn Node::geom_set(self : Node, key : String, value : Double) -> Unit {
  @bui.geom_set(self.inner, key, value)
}

///|
/// C: `double BK_geom_get(const BKNode * child, const char * key)`
pub fn Node::geom_get(self : Node, key : String) -> Double {
  @bui.geom_get(self.inner, key)
}

///|
/// C: `void BK_frame_grid_weight(BKNode * frame, int column_axis, int index, double weight, int minsize)`
pub fn frame_grid_weight(
  frame : Node,
  column_axis : Int,
  index : Int,
  weight : Double,
  minsize : Bool
) -> Unit {
  @bui.frame_grid_weight(
    frame.inner,
    column_axis,
    index,
    weight,
    if minsize {
      1
    } else {
      0
    },
  )
}

///|
/// C: `void BK_link_fields(BKNode *const * fields, int n)`
///
/// Links sibling widgets as one navigation group (Tab / arrow keys).
pub fn link_fields(fields : Array[Node]) -> Unit {
  let arr : Array[@bui.Node] = []
  for i = 0; i < fields.length(); i = i + 1 {
    arr.push(fields[i].inner)
  }
  @bui.link_fields(FixedArray::from_array(arr[:]))
}
