// Nodes, properties, geometry managers, tree operations
// (C: BK_node_*, BK_set_*, BK_get_*, BK_strs_*, BK_geom_*, BK_frame_grid_weight,
//  BK_link_fields, BK_node_clear_marks).

///|
/// A kit node type (`BK_node_new` class name). The 47 named variants cover
/// the kit's built-in public type names; `Raw(name)` passes any other class
/// name verbatim (types without a named variant such as `"meter"`, or
/// internal classes registered by the kit; see `docs/kit-coverage.md`).
///
/// Pass to `Node::new(kind)` to create an owned node. `Node::new` returns
/// `None` if the class name is not registered in the linked kit build (C
/// class lookup is case-sensitive and some classes depend on build features).
pub(all) enum NodeKind {
  /// Container using Tk geometry managers (`Pack`/`Grid`/`Place`) for its
  /// children (`"frame"` node type). Children left at `GeomManager::None` are
  /// unmanaged and get a zero rectangle (not shown).
  Frame
  /// Vertical stack of visible children (`"column"` node type). Stacks
  /// children directly (ignores child `GeomManager`); children with
  /// `set_num("fill", 1.0)` share spare height.
  Column
  /// Horizontal row of visible children (`"row"` node type). Positions
  /// children horizontally with their own row layout (ignores child
  /// `GeomManager`).
  Row
  /// Fixed-column-count grid of children (`"grid"` node type), with column
  /// count set by `set_num("columns", n)`. This is Blender's widget grid, not
  /// Tk `GeomManager::Grid` (which belongs to a `Frame` parent's children).
  Grid
  /// Padded box grouping related widgets (`"box"` node type); stacks children
  /// like `Column` with default padding and draws a box background/outline.
  Box
  /// Collapsible panel with a header (`"panel"` node type). Open state is
  /// numeric `"value"` (`1` initially; toggling emits `EventKind::Change`
  /// with `a` = new open `0`/`1`). Creates an internal body child at index `0`.
  Panel
  /// Tabbed container (`"tabs"` node type). The active tab index is numeric
  /// `"value"` (or `"current"`); `set_num("value", i)` switches tab silently.
  Tabs
  /// Side-oriented tab strip (`"sidetabs"` node type). Active tab index via
  /// numeric `"value"`/`"current"`; string list `"groups"` marks group starts.
  Sidetabs
  /// Scrollable viewport container (`"scroll"` node type). Scroll offsets via
  /// numeric `"scroll"`/`"scroll_x"`; view fractions via `"xfirst"`, `"xlast"`,
  /// `"yfirst"`, `"ylast"` (`get_num`/`set_num` view keys).
  Scroll
  /// Scrollbar widget (`"scrollbar"` node type). User scrollbar interaction
  /// emits `EventKind::Scroll` requests (`ev.scroll()` decodes action/value).
  Scrollbar
  /// Static text label (`"label"` node type); caption via `set_str("text", s)`
  /// (stored in the node's text field, read back with `get_str("text")`).
  Label
  /// Separator line between groups of widgets (`"separator"` node type).
  Separator
  /// Progress bar (`"progress"` node type); progress via `set_num("value", v)`
  /// (in the html look `"factor" < 0` is indeterminate).
  Progress
  /// Push button (`"button"` node type); caption via `set_str("text", s)`,
  /// emits `EventKind::Click` when activated (`a = 0`, `b = 0` on plain buttons).
  Button
  /// Toggle button (`"toggle"` node type); boolean state in numeric `"value"`
  /// (`1.0` = on, `0.0` = off). `set_value` notifies `Change`; `"value"` is silent.
  Toggle
  /// Checkbox control (`"checkbox"` node type); boolean checked state in
  /// numeric `"value"` (`1.0`/`0.0`).
  Checkbox
  /// Radio button (`"radio"` node type); clicking sets `"value"` to `1`
  /// (a radio only turns itself on; value changes emit `Change`).
  Radio
  /// Property decorator dot / keyframe diamond (`"decorator"` node type),
  /// used beside properties that support keyframe marking.
  Decorator
  /// Single-line text input field (`"text"` node type). String `"value"` (or
  /// `"text"`) holds text; `"edit"` holds the live edit buffer. Set with
  /// `set_str("value", s)` silently or `set_str("set_value", s)` to emit `Change`.
  Text
  /// Search text input field (`"search"` node type); query text in string
  /// `"value"` (same string property conventions as `Text`).
  Search
  /// Keyboard shortcut capture field (`"hotkey"` node type) for recording or
  /// displaying a hotkey binding in UI. Use `Context::bind` or `ShortcutMap`
  /// to actually trigger actions from key events on a context.
  Hotkey
  /// Numeric input field with step arrows (`"number"` node type); `"value"`
  /// clamped to `"min"`/`"max"`, plus `"step"` and `"precision"`. Use `set_value`
  /// to notify, `set_num("value", v)` for silent model-to-view sync.
  Number
  /// Numeric slider (`"slider"` node type); `"value"` clamped to `"min"`/`"max"`.
  /// `set_value(v)` emits `EventKind::Change` on change; `set_num("value", v)` is silent.
  Slider
  /// Dropdown combo-box selector (`"dropdown"` node type); option labels via
  /// `set_strs("items", labels)` and selected index via numeric `"value"`.
  /// In the html look an item starting with `"\u0001"` is an unselectable optgroup label.
  Dropdown
  /// Enum choice selector (`"enum"` node type, radio-group options); selected
  /// option via numeric `"value"`.
  Enum
  /// Colour swatch opening a colour picker (`"swatch"` node type); colour in
  /// `"color"`/`"value"` via `set_color`/`get_color` (`"set_value"` notifies `Change`).
  Swatch
  /// Popover popup trigger node (`"popover"` node type); open popups are listed
  /// by `Context::popup_count`/`popup` and closed with `Context::close_popups`.
  Popover
  /// Button opening a `MenuItem` menu (`"menubutton"` node type); supply items
  /// with `menubutton_set_items(node, items)`. Picked items with a non-zero
  /// `MenuItem.token` emit `EventKind::Call` (`ev.token()` = token); `token == 0`
  /// maps to NULL `ref` and suppresses `Call` on kit menus.
  Menubutton
  /// Menu bar container (`"menubar"` node type) holding menu buttons/menus.
  Menubar
  /// List box (`"list"` node type); rows via `set_strs("items", ...)` and
  /// selection index via `"value"`; selection emits `EventKind::Change`
  /// (`a` = selected row on list/tree row views).
  List
  /// Hierarchical tree view (`"tree"` node type); items are `TreeItem` values
  /// (`@kit` tree helpers). Emits `Change` on selection, `Toggle` on toggle
  /// columns (`a == -1` for disclosure) and `Rename` on rename.
  Tree
  /// Grid view of items/tiles (`"gridview"` node type); double-click or Return
  /// on a tile emits `EventKind::Activate` (`a` = activated index).
  Gridview
  /// Canvas display-list node (`"canvas"` node type); draw list items with
  /// `canvas_set_item` / `canvas_add_item` (`@kit` canvas functions).
  Canvas
  /// Multi-line text area (`"textarea"` node type); UTF-8 text in `"value"`
  /// (`set_str`/`get_str`), byte-offset edit APIs in `@kit` textarea helpers.
  /// Edit `Change` events report caret offset in `a` rather than numeric value.
  Textarea
  /// Image node fitted to its box (`"image"` node type); see `@kit` image
  /// helpers for source image and `Fit` mode.
  Image
  /// Colour ramp editor (`"ramp"` node type); stops via `ramp_set`/`ramp_get`.
  Ramp
  /// Curve mapping widget (`"curve"` node type); points via `curve_set`/`curve_get`.
  Curve
  /// Normal-vector sphere widget (`"normal"` node type); vector stored in its
  /// `color` channels (signed components are preserved for this class).
  Normal
  /// Histogram display (`"histogram"` node type); bins via `histogram_set`.
  Histogram
  /// Host-drawn custom node (`"custom"` node type); attach `CustomClass` with
  /// `CustomClass::attach` to supply drawing, input and frame callbacks.
  Custom
  /// Blender-style screen of docked areas (`"screen"` node type); children are
  /// `Area` nodes (use `@kit` screen layout/split helpers to arrange areas).
  Screen
  /// Area node inside a `Screen` (`"area"` node type), managed by screen layout
  /// and area operations.
  Area
  /// Sidebar tab strip (`"sidebar"` node type); active tab via `"value"`/`"current"`.
  Sidebar
  /// Embedded file browser (`"filebrowser"` node type). Only registered when
  /// the kit was built with the filebrowser feature; `Node::new` returns `None`
  /// when that feature is disabled in the linked kit build.
  Filebrowser
  /// Horizontal split container (`"split"` node type); property split row whose
  /// columns are spaced by layout properties.
  Split
  /// Popup menu node (`"menu"` node type), normally opened via menu functions
  /// and listed in `Context::popup` while open.
  Menu
  /// Pie menu node (`"pie"` node type); radial menu opened via pie menu helpers.
  Pie
  /// Any other C class name passed verbatim to `BK_node_new` (`"meter"`,
  /// internal class names, ...). Lookup is case-sensitive; `Node::new` gives
  /// `None` when no class with that exact name is registered.
  Raw(String)
}

///|
/// Returns the C class type name string of this node kind (`Frame` -> `"frame"`,
/// `Button` -> `"button"`, ...; for `Raw(name)` returns `name` verbatim).
///
/// Pure match conversion (no C call, allocates/returns a MoonBit `String`) and
/// does not check whether the kit registers that class name in the current
/// build — pass result to `Node::new` (which handles unknown names via `None`)
/// or compare with `node.kind()` to inspect an existing node's class name.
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
/// Geometry manager assigned to a **child** node (`BK_geom_set_manager`) to
/// tell a parent container how to lay out this child. A `Frame` parent
/// (`"frame"`) interprets `Pack`, `Grid` and `Place`; a `Canvas` parent
/// interprets only `Place`. `Column`, `Row`, `Box` and `Grid` (`"grid"`) use
/// their own stacking/grid layout and ignore child `GeomManager` settings.
///
/// Default before `geom_set_manager` is called is `GeomManager::None`. In a
/// `Frame` (or `Canvas`) parent, `None` children are unmanaged: layout gives
/// them a `0` x `0` rectangle and they are skipped when drawing/hit-testing.
/// Set per-child options with `geom_set` (called on the child too).
pub(all) enum GeomManager {
  /// No geometry manager (`BK_GEOM_NONE`, `0`): child is unmanaged by Tk
  /// managers (in a `Frame` or `Canvas` parent it gets a `0` x `0` rect).
  None
  /// Tk pack manager (`BK_GEOM_PACK`, `1`): `"side"`, `"fill"`, `"expand"`,
  /// `"anchor"`, outer/inner pads and `"reqwidth"`/`"reqheight"` via `geom_set`.
  Pack
  /// Tk grid manager (`BK_GEOM_GRID`, `2`): `"row"`/`"column"` cells, spans,
  /// `"sticky"`, pads, and row/column stretch via `frame_grid_weight` on `Frame`.
  Grid
  /// Tk place manager (`BK_GEOM_PLACE`, `3`): explicit `"x"`/`"y"` pixels plus
  /// relative `"relx"`/`"rely"` fractions and size options via `geom_set`.
  Place
}

///|
/// Decodes a `BK_GEOM_*` integer code: `0` -> `GeomManager::None`, `1` ->
/// `GeomManager::Pack`, `2` -> `GeomManager::Grid`, `3` -> `GeomManager::Place`.
/// Any other integer (negative or greater than `3`) also maps to
/// `GeomManager::None` (the manager variant, not an `Option`). Pure function,
/// exact inverse of `GeomManager::to_int` on `0..3`.
pub fn GeomManager::from_int(v : Int) -> GeomManager {
  match v {
    1 => GeomManager::Pack
    2 => GeomManager::Grid
    3 => GeomManager::Place
    _ => GeomManager::None
  }
}

///|
/// Returns the C `BK_GEOM_*` integer of this manager (`0` None, `1` Pack,
/// `2` Grid, `3` Place). Used by `geom_set_manager` when calling `@bui` and
/// useful with raw `@bui.geom_set_manager`. Pure function.
pub fn GeomManager::to_int(self : GeomManager) -> Int {
  match self {
    GeomManager::None => 0
    GeomManager::Pack => 1
    GeomManager::Grid => 2
    GeomManager::Place => 3
  }
}

///|
/// North (top) anchor bit (`BK_ANCHOR_N`, value `1`), for `"anchor"` and
/// `"sticky"` `geom_set` options. Combine bits with `|` to form corners (for
/// example `ANCHOR_N | ANCHOR_W` is top-left, value `5`). In Pack/Grid an anchor
/// of `0` centers on both axes; in Place an anchor of `0` defaults to NW
/// (top-left). On one axis setting neither or both of N/S (or W/E) centers.
pub const ANCHOR_N : Int = 1

///|
/// South (bottom) anchor bit (`BK_ANCHOR_S`, value `2`), for `"anchor"` and
/// `"sticky"` `geom_set` bit masks. Combine with `|` (see `ANCHOR_N`).
pub const ANCHOR_S : Int = 2

///|
/// West (left) anchor bit (`BK_ANCHOR_W`, value `4`), for `"anchor"` and
/// `"sticky"` `geom_set` bit masks. Combine with `|` (see `ANCHOR_N`).
pub const ANCHOR_W : Int = 4

///|
/// East (right) anchor bit (`BK_ANCHOR_E`, value `8`), for `"anchor"` and
/// `"sticky"` `geom_set` bit masks. Combine with `|` (see `ANCHOR_N`).
pub const ANCHOR_E : Int = 8

///|
/// Shallow wrapper handle to a kit C `BKNode`.
///
/// Ownership is tracked on the wrapper (`owned` flag plus `@bui` box):
/// - **Owned** handles come from `Node::new` / `Node::new_raw` (`owned = true`,
///   `inner.is_owned()` true). `free()` destroys the C node and returns `true`;
///   an owned box that is still unfreed is also released by GC finalization.
/// - **Borrowed** handles come from `child()`, `parent()`, `Context::root()`,
///   `Context::hit_at()`, `Context::focus()`, `Context::hover()`, `Context::popup()`,
///   and `Event.node` (`owned = false`). `free()` on them is a no-op returning
///   `false` and never detaches or frees the C node.
///
/// Freeing an owned node frees its attached C subtree and invalidates the
/// `@bui` boxes of owned descendants (so later `.free()` on an owned child
/// handle after `root.free()` returns `false`, never double-freeing). Borrowed
/// wrappers are non-owning views: do **not** call methods on a borrowed `Node`
/// after the underlying C node has been removed and freed or its owner subtree
/// freed. Also free `Context`/`Window` objects showing a root before freeing
/// the root node. Use `.raw()` to drop to `@bui` handles.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let button = Node::new(NodeKind::Button).unwrap()
/// let _ = button.set_str("text", "OK")
/// button.geom_set_manager(GeomManager::Pack)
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
/// Returns the underlying `@bui.Node` handle (escape hatch for calling `@bui`
/// functions directly when `@kit` does not wrap them).
///
/// The returned handle shares the exact same underlying C box as `self` (same
/// C pointer, same `is_owned()` state): ownership is neither copied nor
/// transferred. Freeing via `@bui.node_free(node.raw())` also invalidates
/// `self`, so a subsequent `self.free()` returns `false` and vice versa.
///
/// Example:
/// ```mbt nocheck
/// let label = Node::new(NodeKind::Label).unwrap()
/// let _ = label.set_str("text", "Raw")
/// let raw_label : @bui.Node = label.raw()
/// let owned_in_bui = raw_label.is_owned()
/// let raw_type = @bui.node_type(raw_label)
/// let _ = (owned_in_bui, raw_type)
/// let _ = label.free()
/// ```
pub fn Node::raw(self : Node) -> @bui.Node {
  self.inner
}

///|
/// Creates a new detached node of `kind` and returns an **owned** handle
/// (`free()` releases it, or GC finalization eventually does). `kind` is
/// converted to its C class name via `NodeKind::to_name()`; use `Raw(name)`
/// for unlisted class names.
///
/// Returns `None` when `kind.to_name()` is not a registered class name in the
/// linked kit build (C lookup compares names case-sensitively and skips classes
/// compiled out by feature flags) or C node allocation fails. The node starts
/// with no parent (`parent()` is `None`), no `Context` (`context()` is `None`)
/// and geometry manager `GeomManager::None` — set a manager (for `Frame`
/// parents) and `add` it to a parent tree before rendering.
///
/// C: `BK_node_new(const char * type)`
pub fn Node::new(kind : NodeKind) -> Node? {
  match @bui.node_new(kind.to_name()) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Creates a new detached node from a raw C class name string such as
/// `"frame"`, `"button"` or `"meter"`, returning an **owned** handle or `None`
/// for an unknown/uncompiled name (or allocation failure).
///
/// Equivalent to `Node::new(NodeKind::Raw(kind))`. Class lookup is exact and
/// case-sensitive (`"Button"` does not match `"button"`). Same ownership,
/// tree attachment and `free()` rules as `Node::new`.
///
/// C: `BK_node_new(const char * type)`
pub fn Node::new_raw(kind : String) -> Node? {
  match @bui.node_new(kind) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Destroys an **owned** node and returns `true` on success. Returns `false`
/// (and does nothing) when called on a **borrowed** handle (`owned == false`,
/// such as from `child()`, `parent()` or `hit_at()`), on an already-freed
/// handle, or on an owned handle whose C node was already freed through an
/// ancestor's `free()`.
///
/// Freeing detaches the node from its parent (so parent's child count shrinks),
/// kills animations targeting it, and frees the attached C subtree; `@bui`
/// reference hooks also clear the owned state of descendant boxes so their
/// `free()` calls return `false` safely. `@kit` also drops its per-node media
/// and canvas keep-alive entries (`borrowed_images`, `borrowed_videos`,
/// `canvas_keep_alive`) for the entire C-freed subtree (root included),
/// collected by C node address before the C free. Direct children with a
/// non-zero host `ref` (`BK_node_ref`) are only detached by C `BK_node_free`
/// and survive with their own subtrees, so their keep-alive entries are kept.
/// `@bui.node_free` also detaches an attached context header safely first (so
/// freeing a node installed with `Context::set_header` does not clobber
/// `ctx->root` or leave a dangling `ctx->header`), and runs `@bui`'s pre-free
/// callback-registry cleanup (such as `tree_set_row_icon` painter closures).
///
/// If the node was a context root, the C context's root pointer is cleared
/// too — free `Context` and `Window` handles before `root` (`ctx.free()` then
/// `root.free()`) as the standard teardown order. The escape hatch
/// `@bui.node_free(node.raw())` runs the same `@bui` C and registry cleanup
/// and invalidates `self` (so a later `self.free()` returns `false`), but
/// skips `@kit`'s `drop_node_media_keep` subtree walk, so prefer `Node::free()`
/// when borrowed images/videos or canvas item sources are attached. `@kit`'s
/// `Node` wrapper itself has no separate GC finalizer; ownership lives in the
/// underlying `@bui` node box, whose finalizer releases an unreleased owned
/// C node.
///
/// C: `BK_node_free(BKNode * node)`
pub fn Node::free(self : Node) -> Bool {
  if self.owned && self.inner.is_owned() {
    let keys : Array[UInt64] = []
    collect_freed_subtree_addrs(self, keys)
    @bui.node_free(self.inner)
    for i = 0; i < keys.length(); i = i + 1 {
      drop_node_media_keep(keys[i])
    }
    true
  } else {
    false
  }
}

///|
/// Collects C `BKNode*` addresses (`@bui.node_addr`) of `node` and every
/// descendant C will free (stopping at children with non-zero host `ref`,
/// which C only detaches). Runs strictly before `@bui.node_free`; callers
/// must never touch the walked `Node` handles after the C free and only use
/// the saved `out` address keys afterwards.
fn collect_freed_subtree_addrs(node : Node, out : Array[UInt64]) -> Unit {
  let stack : Array[Node] = [node]
  while stack.length() > 0 {
    let n = stack.pop().unwrap()
    out.push(@bui.node_addr(n.inner))
    let count = n.child_count()
    for i = 0; i < count; i = i + 1 {
      match n.child(i) {
        Some(c) =>
          if @bui.node_ref(c.inner) == 0UL {
            stack.push(c)
          }
        None => ()
      }
    }
  }
}

///|
/// Returns the node's kit class name string (for example `"frame"`,
/// `"button"`, `"column"` — `BK_node_type`). For nodes created from
/// `NodeKind`, this equals `kind.to_name()` (and `Raw(name)` gives `name`);
/// also readable via `get_str("type")`. Returns `""` when the handle has no
/// live C node (freed handle or a NULL-node `Event.node` on shortcut `Call`).
///
/// C: `const char * BK_node_type(const BKNode * node)`
pub fn Node::kind(self : Node) -> String {
  @bui.node_type(self.inner).unwrap_or("")
}

///|
/// Appends `child` to the end of `self`'s direct children (equivalent to
/// `insert(child, -1)`). Returns `true` when `child` was added/moved under
/// `self`, `false` on failure.
///
/// Tree rules (`BK_node_add`): returns `false` without side effects if `child`
/// is `self` itself or an ancestor of `self` (would create a cycle), or if
/// `self`'s class `accept` hook rejects `child`. If `child` already has a
/// different parent it is detached from that parent first (its host `ref` is
/// kept alive across the move); if it is already a child of `self` it is
/// reordered to the end without detaching.
///
/// Ownership and layout: `child` remains an owned `Node` handle if it was
/// created with `Node::new` (the handle's `owned` flag is not changed), and
/// freeing an ancestor later frees attached C nodes. Children of a `Frame`
/// need `child.geom_set_manager(...)` or they stay `GeomManager::None`
/// (unmanaged, `0` x `0` rect).
///
/// Example:
/// ```mbt nocheck
/// let row = Node::new(NodeKind::Row).unwrap()
/// let left = Node::new(NodeKind::Button).unwrap()
/// let right = Node::new(NodeKind::Label).unwrap()
/// let _ = left.set_str("text", "Left")
/// let _ = right.set_str("text", "Right")
/// let _ = row.add(right)
/// let _ = row.insert(left, 0)
/// let first = row.child(0).unwrap()
/// let count = row.child_count()
/// let parent_name = first.parent().unwrap().kind()
/// let _ = (count, parent_name)
/// let _ = first.free()
/// let _ = row.free()
/// ```
///
/// C: `int BK_node_add(BKNode * parent, BKNode * child, int index)`
pub fn Node::add(self : Node, child : Node) -> Bool {
  @bui.node_add(self.inner, child.inner, -1) != 0
}

///|
/// Inserts `child` into `self`'s direct children at position `index` and
/// returns `true` on success, `false` on failure.
///
/// `index` is `0`-based. Per C `BK_node_add`, `index < 0` (including `-1`) or
/// `index > child_count()` appends at the end; `index == child_count()` also
/// appends. If `child` already belongs to another parent it is detached from
/// that parent first (keeping host `ref` alive across the move); if it is
/// already a direct child of `self`, `BK_node_move` reorders it in place
/// (where `-1` moves to last). Returns `false` for `child == self`, `child`
/// being an ancestor of `self`, or `self`'s class `accept` rejecting `child`.
/// Same ownership and `Frame` `geom_set_manager` notes as `Node::add`.
///
/// C: `int BK_node_add(BKNode * parent, BKNode * child, int index)`
pub fn Node::insert(self : Node, child : Node, index : Int) -> Bool {
  @bui.node_add(self.inner, child.inner, index) != 0
}

///|
/// Detaches `child` from `self` **without freeing it** (`BK_node_remove`).
/// No-op if `child` has no live C node or `child` is not currently a direct
/// child of `self` (`child->parent != self`). Always returns `Unit` (no status).
///
/// `child` stays allocated: an owned `Node` handle still owns it (`free()` on
/// that owned handle later still frees it), and it can be re-inserted into
/// `self` or another parent. Detaching runs parent `detach` hooks, forgets
/// context state referencing the subtree (hover/focus/grab, animations, undo
/// entries via `bk_forget`), damages the old area and relayouts the parent.
/// After removal, `child.context()` is `None` until attached to another
/// context tree. Contrast `move` (reorders without detaching, keeping focus
/// and text edit) and `free` (destroys the C node).
///
/// C: `void BK_node_remove(BKNode * parent, BKNode * child)`
pub fn Node::remove(self : Node, child : Node) -> Unit {
  @bui.node_remove(self.inner, child.inner)
}

///|
/// Reorders an existing direct child `child` to position `index` among
/// `self`'s children (`BK_node_move`). Returns `true` on success (including
/// when `child` is already at that position), `false` if `child` is not a
/// direct child of `self` (nothing changed then).
///
/// `index` is `0`-based; `index < 0` (e.g. `-1`) or `index >= child_count()`
/// moves `child` to the last position (`child_count() - 1`). Unlike
/// `remove` + `add` or `insert` of a detached node, the child never leaves its
/// parent, so it keeps keyboard focus, an active text edit and its context.
/// Relayouts `self` and damages overlap regions because child stacking order
/// is paint order.
///
/// C: `int BK_node_move(BKNode * parent, BKNode * child, int index)`
pub fn Node::move(self : Node, child : Node, index : Int) -> Bool {
  @bui.node_move(self.inner, child.inner, index) != 0
}

///|
/// Returns the number of direct children of `self` (`Int >= 0`). Valid child
/// indices for `child(i)` are `0 ..< child_count()`.
///
/// The count includes internal children created by composite widget classes:
/// for example a `Panel` creates an internal body `Column` child at index `0`
/// in its constructor. Leaf widgets typically report `0`. Does not recurse
/// into grandchildren.
///
/// C: `int BK_node_child_count(const BKNode * node)`
pub fn Node::child_count(self : Node) -> Int {
  @bui.node_child_count(self.inner)
}

///|
/// Returns a **borrowed** handle to the direct child at `index` (`0`-based),
/// or `None` when `index < 0` or `index >= child_count()`.
///
/// The returned `Node` is borrowed: calling `.free()` on it is a no-op
/// returning `false` and never removes or frees the child. It wraps the C
/// child pointer and is not invalidated automatically when C frees that node
/// — do not use it after the child (or an ancestor) has been freed or after
/// `remove`. Keep the original `Node` handle from `Node::new` when you need
/// an owned handle to that child.
///
/// C: `BKNode * BK_node_child(const BKNode * node, int i)`
pub fn Node::child(self : Node, index : Int) -> Node? {
  match @bui.node_child(self.inner, index) {
    Some(inner) => Some({ inner, owned: false })
    None => None
  }
}

///|
/// Returns a **borrowed** handle to `self`'s parent node, or `None` when `self`
/// has no parent (`BK_node_parent` NULL: root of a context, or a detached node
/// after `Node::new`, `Node::remove`, or removal of its former parent).
///
/// The returned handle is borrowed (`free()` returns `false`, never detaches
/// or frees the parent) and must only be used while the parent C node is still
/// alive. Call `remove` on the parent handle if you want to detach `self`
/// without destroying it.
///
/// C: `BKNode * BK_node_parent(const BKNode * node)`
pub fn Node::parent(self : Node) -> Node? {
  match @bui.node_parent(self.inner) {
    Some(inner) => Some({ inner, owned: false })
    None => None
  }
}

///|
/// Returns the node's laid-out rectangle `Rect { x, y, w, h }` in integer
/// pixels in **window/raster coordinates** (`BK_node_rect`: `x`, `y` top-left
/// position including root scroll offset, `w`, `h` size).
///
/// Before the first layout pass (no `ctx.render` and no size-changing
/// `ctx.configure` since creation/relayout), all four fields are `0`. A child
/// left `GeomManager::None` inside a `Frame` also gets a zero rectangle. Run
/// `ctx.configure(w, h)` or `ctx.render(raster, w, h)` to update positions
/// after changing structure or geometry options.
///
/// Matches the `rect` passed to `CustomClass.draw` (window/raster space);
/// `CustomEvent.x`/`y` and raw pointer `Event.a`/`b` positions are relative
/// to this rectangle's top-left corner (convert with `local_to_window` and
/// `window_to_local`). Contrast `natural()`, which is preferred content size
/// independent of allocated layout box.
///
/// C: `void BK_node_rect(const BKNode * node, int * r_rect)`
pub fn Node::rect(self : Node) -> Rect {
  let r : FixedArray[Int] = [0, 0, 0, 0]
  @bui.node_rect(self.inner, r)
  { x: r[0], y: r[1], w: r[2], h: r[3] }
}

///|
/// Converts a node-local pixel point `(x, y)` (for example `CustomEvent.x` and
/// `CustomEvent.y`, or raw pointer `Event.a`/`Event.b` on `Press`/`Motion`/
/// `Release`/`Double`) into window/raster pixel coordinates by adding this
/// node's laid-out `rect().x` and `rect().y`.
///
/// Parameters `x` and `y` are `Double` pixel offsets from the node's top-left
/// corner; returns `(window_x, window_y)` as `(Double, Double)`. Pure offset
/// arithmetic on the last laid-out `rect()` — ensure layout has run (`render`
/// or `configure`) for meaningful coordinates. Inverse of `window_to_local`.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let canvas = Node::new(NodeKind::Canvas).unwrap()
/// canvas.geom_set_manager(GeomManager::Place)
/// canvas.geom_set("x", 40.0)
/// canvas.geom_set("y", 20.0)
/// let _ = root.add(canvas)
/// let ctx = Context::new(root)
/// ignore(ctx.configure(320, 200))
/// let local_x = 12.5
/// let local_y = 8.0
/// let (wx, wy) = canvas.local_to_window(local_x, local_y)
/// let (lx, ly) = canvas.window_to_local(wx, wy)
/// let _ = (lx, ly, wx, wy)
/// let _ = ctx.free()
/// let _ = root.free()
/// ```
pub fn Node::local_to_window(self : Node, x : Double, y : Double) -> (Double, Double) {
  let r = self.rect()
  (r.x.to_double() + x, r.y.to_double() + y)
}

///|
/// Inverse of `Node::local_to_window`: converts a window/raster pixel point
/// `(x, y)` into coordinates local to this node's top-left corner by
/// subtracting `rect().x` and `rect().y`.
///
/// Arguments are `Double` window pixels; returns `(local_x, local_y)` in
/// `Double` node-local pixels (can be negative for points outside the node's
/// box). Pure arithmetic on last laid-out `rect()`, no C call. Use to turn
/// window coordinates (such as `Context` input positions) into node-local.
pub fn Node::window_to_local(self : Node, x : Double, y : Double) -> (Double, Double) {
  let r = self.rect()
  (x - r.x.to_double(), y - r.y.to_double())
}


///|
/// Computes the node's natural (preferred content) size `Size { w, h }` in
/// pixels (`BK_node_natural` -> `bk_natural`), independent of how much space a
/// parent actually allocated to it (`rect().w`/`rect().h`).
///
/// Uses the class's measure hook at the current global kit scale (`BK_scale`),
/// honoring the node's `font_scale` and positive `"reqwidth"`/`"reqheight"`
/// overrides set via `geom_set` (`reqw > 0` / `reqh > 0`). Cached per global
/// measure epoch and recomputed on demand, so it works on detached nodes
/// before any `Context` exists. Used by geometry managers (Pack/Grid natural
/// requests, `Column`/`Row` stacking) and does not change node position.
///
/// C: `void BK_node_natural(BKNode * node, int * r_size)`
pub fn Node::natural(self : Node) -> Size {
  let r : FixedArray[Int] = [0, 0]
  @bui.node_natural(self.inner, r)
  { w: r[0], h: r[1] }
}

///|
/// Marks the node dirty for **redrawing** (`BK_node_invalidate` -> `bk_invalidate`),
/// without relayout. On a context-attached node with a non-degenerate rectangle
/// (`w > 0` and `h > 0`), queues a dirty rectangle covering the node's rect
/// grown by its class overhang (or popup) margin, merging with overlapping
/// dirty rects on the context.
///
/// Queuing a dirty rect calls `bk_ctx_request`, which invokes `Host.request`
/// to ask the host to schedule a `render` (skipped only while inside a custom
/// node's `frame` callback, where the running `render` paints the damage right
/// after). No-op for damage when `self` is not attached to a `Context` or its
/// laid-out rect has zero width or height. Next `ctx.render(raster, w, h)`
/// (with `full` omitted/`false`) repaints damaged regions. Use `relayout()`
/// instead when measurements, sizes or structure changed.
///
/// C: `void BK_node_invalidate(BKNode * node)`
pub fn Node::invalidate(self : Node) -> Unit {
  @bui.node_invalidate(self.inner)
}

///|
/// Marks the node and its ancestors for **layout / re-measure** (`BK_node_relayout`
/// -> `bk_relayout`: resets their `nat_gen` natural-size cache generation and
/// sets `NF_ARRANGE` so measurements and positions are recomputed from the
/// parent chain up).
///
/// When attached to a `Context`, sets `ctx->layout_dirty = true` (so
/// `needs_render()` returns `true`) and calls `Host.request` to schedule a
/// redraw (again skipped during custom `frame` callbacks). The new layout is
/// applied on the next `ctx.render` (or size-changing `ctx.configure`), which
/// also damages nodes whose positions/sizes moved and emits `Configure`/`View`
/// notifications. Does not draw immediately itself. Built-in setters like
/// `set_str`/`set_num`/`set_strs`/`geom_set` already trigger stale or relayout
/// marks; call this directly after custom mutations that affect geometry.
///
/// C: `void BK_node_relayout(BKNode * node)`
pub fn Node::relayout(self : Node) -> Unit {
  @bui.node_relayout(self.inner)
}

///|
/// Returns a **borrowed** `Context` handle for the `Context` currently showing
/// `self` (`BK_node_context` walks `self` and its `parent` chain to find
/// `ctx_root`, so root and `set_header` nodes match too), or `None` while
/// `self` is detached from any live context.
///
/// `None` is returned after `Node::new` before attachment to a context tree,
/// after `remove` detaches it from that tree, or after the owning `ctx.free()`.
/// The returned context is borrowed (`owned = false`): `ctx.free()` on it
/// returns `false`. Only call methods on it while the owning C context and
/// this C node are still alive; use the original `Context` handle from
/// `Context::new` when you want to free the context.
///
/// C: `BKContext * BK_node_context(const BKNode * node)`
pub fn Node::context(self : Node) -> Context? {
  match @bui.node_context(self.inner) {
    Some(inner) => Some({ inner, owned: false })
    None => None
  }
}

///|
/// Detaches custom row-icon draw callbacks installed with `tree_set_row_icon`
/// from `self` (when `self` is a `"tree"` node) and from every `Tree` descendant
/// in its subtree (`BK_node_clear_marks` in `kit_views.c`).
///
/// For each tree it clears both C painter fields (`row_icon` and
/// `row_icon_user`) back to NULL, so rows revert to drawing the kit's built-in
/// disclosure and item icons. Despite the historical name, it does **not**
/// clear `TreeItem` `"marked"` flags or list multi-selection row marks, does
/// **not** invoke any callback, does **not** touch layout and does **not**
/// free nodes.
///
/// Use to restore built-in icons on a live subtree without freeing nodes. To
/// disable the painter on one known tree only, `tree_set_row_icon(tree, None)`
/// also works and drops its `@bui` registry entry. For destruction, `@kit`
/// `Node::free` / `@bui.node_free` now also runs pre-free registry cleanup that
/// removes row-icon painter registry entries for every freed node, so calling
/// `clear_marks()` before free is no longer required to prevent registry
/// leaks (and does not by itself clear the `@bui` closure map on detached
/// surviving nodes).
///
/// C: `void BK_node_clear_marks(BKNode * node)`
pub fn Node::clear_marks(self : Node) -> Unit {
  @bui.node_clear_marks(self.inner)
}

// ---- properties ------------------------------------------------------------

///|
/// Sets a numeric (or boolean `1.0`/`0.0`) property `key` on `self` to `value`
/// (`Double`, `BK_set_num`). Returns `true` when `key` is recognized for this
/// node class (or generic property table) and `false` when `key` is unknown —
/// on `false` no property value is changed (C still marks the node stale).
/// `true` means the key was accepted, not that the value differed.
///
/// Notification and clamping rules:
/// - `set_num("value", v)` (or numeric `"current"` on tabs) is **silent**: it
///   does not emit `EventKind::Change`. Value is clamped to `"min"`/`"max"`
///   (`bk_set_value_silent`), relayouts/invalidates on change, and on the
///   first `"value"` write also records the widget's initial `"default"`
///   (used by reset-to-default) unless `"default"` was set first. For tabs,
///   sidetabs and sidebar `"value"` sets current tab index (`n->current`)
///   with relayout instead. Prefer silent `"value"` when syncing from a model
///   to the view to avoid feedback loops.
/// - `set_num("set_value", v)` is the **notifying** write: same clamping, and
///   emits `EventKind::Change` (plus undo recording inside input scope) only
///   when the value changes. Use `set_value(v)` shorthand for this.
///
/// Common keys: `"value"`, `"set_value"`, `"min"`, `"max"`, `"step"`,
/// `"precision"`, `"default"`, `"current"`, `"factor"`, `"weight"`, `"fill"`
/// (node layout fill `0`/`1` shared by `Column` spare-space distribution — not
/// the same as Pack `geom_set("fill", ...)`), `"spacing"`, `"padding"`,
/// `"columns"`, `"rows"`, `"height"`, `"scroll"`, `"scroll_x"`, `"radius"`
/// (HTML look CSS px, negative restores default), `"cursor"` (BK cursor code,
/// `< 0` clears override), `"font_scale"`, and boolean flag keys (`0.0`/`1.0`)
/// such as `"enabled"`, `"visible"`, `"html"`, `"events"`, `"viewevents"`,
/// `"bold"`, `"align"`, `"integer"`, `"collapsed"`. Exact availability varies
/// by widget class (unknown keys return `false`).
///
/// Example:
/// ```mbt nocheck
/// let slider = Node::new(NodeKind::Slider).unwrap()
/// let _ = slider.set_num("min", 0.0)
/// let _ = slider.set_num("max", 10.0)
/// let _ = slider.set_num("value", 2.0)
/// let silent_value = slider.get_num("value")
/// let _ = slider.set_color("color", Rgba::rgb(0.2, 0.4, 0.8))
/// let c = slider.get_color("color")
/// let label = Node::new(NodeKind::Label).unwrap()
/// let _ = label.set_str("text", "Volume")
/// let text = label.get_str("text")
/// let _ = (silent_value, c, text)
/// let _ = label.free()
/// let _ = slider.free()
/// ```
///
/// C: `int BK_set_num(BKNode * node, const char * key, double value)`
pub fn Node::set_num(self : Node, key : String, value : Double) -> Bool {
  @bui.set_num(self.inner, key, value) != 0
}

///|
/// Sets a UTF-8 string property `key` on `self` to `value` (`BK_set_str`).
/// Returns `true` when `key` is handled by the node's class/region or generic
/// string table, `false` when `key` is unknown (no value change then). `true`
/// means the key was accepted, not necessarily that text changed.
///
/// Silent by default (`"text"`, `"value"`, etc. do not emit `EventKind::Change`).
/// Exception is the notifying key `"set_value"`: when new text differs from
/// current `n->text` it records undo (inside input scope), updates text and
/// edit buffer, marks stale and emits `EventKind::Change` (still returns `true`
/// when text was identical and no event was emitted). If a text field is
/// actively being edited (`n->edit` non-NULL), setting `"text"`/`"value"` also
/// updates its edit buffer to follow the new text while preserving caret
/// clamped to the new length (`edit_follow_text`).
///
/// Generic keys (availability per class): `"text"` and `"title"` (set node
/// text + relayout), `"value"` (string value for text/search/textarea/etc. —
/// for textarea delegates to textarea text setter), `"set_value"` (notifying
/// text setter), `"label"` (secondary label), `"description"` (tooltip /
/// description string), `"placeholder"`, `"mask"` (password mask char; `""`
/// for plain), `"suffix"`, `"category"`, `"icon"` and `"icon_on"` (icon **name**
/// looked up in kit icon registry via `set_str`, not integer id — use
/// `set_num("icon", id)` for numeric id), and `"text_align"` (`"left"`,
/// `"center"` or `"right"`). Use `set_strs` for string lists.
///
/// C: `int BK_set_str(BKNode * node, const char * key, const char * value)`
pub fn Node::set_str(self : Node, key : String, value : String) -> Bool {
  @bui.set_str(self.inner, key, value) != 0
}

///|
/// Sets a colour property `key` on `self` to `color` (`Rgba` with straight
/// alpha; wrapper converts each `Double` channel to C `float` via
/// `color.to_floats()` — no clamping in MoonBit, clamping depends on C `key`).
/// Returns `true` when `key` is one of the handled colour keys below, `false`
/// otherwise (unknown keys do not change color and return `false`).
///
/// Handled keys in `BK_set_color`:
/// - `"color"` or `"value"` (both write the same `n->color` storage): silent
///   (no `Change` event), invalidates node. Channels clamped to `0.0..1.0`
///   except on `"normal"` nodes which keep signed vector components.
/// - `"bg"`: background colour for frames/canvases (or other nodes reading
///   `n->color`); stores 4 channels as given and sets `NF_HAS_BG` when
///   `color.a > 0` or clears it when alpha `<= 0` (alpha `0` disables custom
///   background fill). Silent (invalidates, no `Change`).
/// - `"set_value"`: notifying colour setter — clamps channels to `0.0..1.0`,
///   and only when colour differs records undo (in input scope), stores new
///   colour and emits `EventKind::Change`. Still returns `true` when unchanged.
/// - `"text_color"`: text colour override — clamps to `0.0..1.0` and converts
///   to 8-bit bytes (`has_color_text` flag set); silent. Not readable via
///   `get_color` (C `BK_get_color` does not include `"text_color"`).
///
/// C: `int BK_set_color(BKNode * node, const char * key, const float * rgba)`
pub fn Node::set_color(self : Node, key : String, color : Rgba) -> Bool {
  @bui.set_color(self.inner, key, color.to_floats()) != 0
}

///|
/// Replaces a string-list property `key` on `self` with `values` (an
/// `Array[String]` of UTF-8 strings, copied into C storage during the call;
/// wrapper passes element count `values.length()`). Pass `[]` to set an empty
/// list. Returns `true` when `key` was accepted, `false` for unknown keys
/// (unknown keys leave previous list values unchanged, though C still marks
/// the node stale for measure/layout before the setter runs).
///
/// Generic keys (`set_strs` in `kit_core.c`):
/// - `"items"`: item labels (dropdown, list, tabs, etc. — also class `set_strs`
///   hooks may handle `"items"` or their own keys first). Clamps numeric
///   selection `value` down to `count - 1` (or `0` when `count == 0`) if
///   current `value >= count`; relayouts and invalidates. Silent: emits no
///   `Change` event.
/// - `"headers"`: column header strings (tree/table headers).
/// - `"groups"`: sidetabs group-start marker strings.
/// - `"icons"`: item icon names (looked up to icon ids; also configures tree
///   toggle-column icon pairs from `(off, on)` icon name pairs).
/// Widget classes can define additional keys through their `set_strs` hook
/// (returning `true` when handled). Pair with `strs(key)` / `strs_count` /
/// `strs_get` to read back lists exposed by the class's `get_strs`.
///
/// C: `int BK_set_strs(BKNode * node, const char * key, const char *const * values, int n)`
pub fn Node::set_strs(self : Node, key : String, values : Array[String]) -> Bool {
  let arr = FixedArray::from_array(values[:])
  @bui.set_strs(self.inner, key, arr, values.length()) != 0
}

///|
/// Reads a numeric property `key` as `Double` (`BK_get_num`): boolean/flag
/// properties return `1.0` or `0.0`; `"value"` returns `n->value` (or current
/// tab index for tabs/sidetabs/sidebar). Pure read, does not lay out or change
/// state (other than reading current field values).
///
/// Important sentinel caveat: C `BK_get_num` returns `0.0` for unknown or
/// unhandled keys (its final fallback is `return 0.0`), so `0.0` is **not**
/// distinguishable from a real value of zero — never use `get_num(key) == 0.0`
/// to test whether a key exists (test key support via `set_num`'s `Bool` on a
/// scratch write or known class documentation). Known generic keys include
/// `"value"`, `"default"`, `"min"`, `"max"`, `"step"`, `"factor"`, `"weight"`,
/// `"fill"`, `"scroll"`, `"scroll_x"`, `"current"`, `"tile"`, `"height"`,
/// `"hot"`, `"editing"`, `"corners"`, `"rename_row"`, `"radius"` (`-1.0` when
/// default radius is unset), flag keys (`"enabled"`, `"visible"`, ...), plus
/// view scroll getters `"xfirst"`/`"xlast"` (fractions `0..1`), `"xtotal"`,
/// `"xvisible"` and the `"y..."` equivalents.
///
/// C: `double BK_get_num(BKNode * node, const char * key)`
pub fn Node::get_num(self : Node, key : String) -> Double {
  @bui.get_num(self.inner, key)
}

///|
/// Reads a string property `key` (`BK_get_str`), wrapped as `String?` from the
/// C string pointer. Known string values are returned as `Some(s)`; unset
/// strings read as `Some("")` for generic fields.
///
/// Important sentinel caveat: in C `BK_get_str` the generic fallback at the
/// end is `return ""` (non-NULL, never NULL on a live node), so unknown keys
/// also return `Some("")` and `None` is effectively unreachable on a valid
/// node (`None` only if the C pointer is NULL, which does not happen on live
/// nodes). Therefore `Some("")` can mean an empty property **or** an unknown
/// key — do not use `get_str` to test whether a key exists (use `set_str`'s
/// `Bool` or class documentation).
///
/// Common keys: class-specific `get_str` hooks first, then region strings,
/// `"value"` (textarea text or string `n->text`), `"text"`, `"title"`,
/// `"label"`, `"description"`, `"edit"` (active edit buffer text or `""` when
/// not editing), `"display"` (number field formatted display text), `"type"`
/// (node class name string). All returned `String`s are copies in MoonBit
/// memory and remain valid after C changes the property.
///
/// C: `const char * BK_get_str(BKNode * node, const char * key)`
pub fn Node::get_str(self : Node, key : String) -> String? {
  @bui.get_str(self.inner, key)
}

///|
/// Reads a colour property as `Rgba` (`BK_get_color` + `rgba_from_floats`).
/// Returns `Some(color)` only when `key` is one of `"color"`, `"value"` or
/// `"bg"` — C returns `1` for those three keys and copies the node's stored
/// `n->color` channels (so all three keys read the same underlying color
/// storage). Returns `None` for **every other key**, including `"text_color"`
/// (which `set_color` accepts for writing but `BK_get_color` does not read)
/// and arbitrary unknown keys.
///
/// Also note `Some` is returned for `"color"`/`"value"`/`"bg"` even before you
/// ever set a color on the node: C does not track "unset color" here, it always
/// returns the current stored 4 floats (initialized to defaults by node init).
/// Returned `Rgba` channels are `Double` values converted from C `float`s.
///
/// C: `int BK_get_color(BKNode * node, const char * key, float * r_rgba)`
pub fn Node::get_color(self : Node, key : String) -> Rgba? {
  let a : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  if @bui.get_color(self.inner, key, a) != 0 {
    Some(rgba_from_floats(a))
  } else {
    None
  }
}

///|
/// Returns the number of entries in string-list property `key` (`Int >= 0`,
/// `BK_strs_count`).
///
/// C lookup order: the node class's `get_strs` hook if it returns a list for
/// `key`, else the generic `"items"` list when `key == "items"`, else count
/// `0`. So unknown keys — and some write-only list keys on classes without a
/// `get_strs` hook — return `0`, which is indistinguishable from a genuinely
/// empty list. Iterate valid indices with `0 ..< strs_count(key)` via
/// `strs_get(key, i)` or call `strs(key)` for a fresh `Array[String]`.
///
/// C: `int BK_strs_count(BKNode * node, const char * key)`
pub fn Node::strs_count(self : Node, key : String) -> Int {
  @bui.strs_count(self.inner, key)
}

///|
/// Reads entry `index` (`0`-based) of string-list property `key`
/// (`BK_strs_get`), wrapped as `String?` from a C string pointer.
///
/// Important sentinel caveat: C `BK_strs_get` returns `""` (a non-NULL C
/// string, never NULL on a live node) when `index < 0`, when
/// `index >= strs_count(key)`, or when `key` is not a readable string list on
/// this node. The wrapper's `@bui.strs_get` therefore produces `Some("")` in
/// those cases and `None` is practically unreachable. Always bounds-check
/// `index` against `strs_count(key)` first if an empty string is ambiguous
/// with out-of-range, or use `strs(key)` to read all entries in one `Array`.
///
/// C: `const char * BK_strs_get(BKNode * node, const char * key, int i)`
pub fn Node::strs_get(self : Node, key : String, index : Int) -> String? {
  @bui.strs_get(self.inner, key, index)
}

///|
/// Returns every readable entry of string-list property `key` as a new
/// `Array[String]` (`[]` for an empty list or a key with `strs_count == 0`).
///
/// Implemented in `@kit` as a convenience loop calling `strs_count(key)` once
/// then `strs_get(key, i)` for `i` in `0 ..< count`, pushing `Some` strings
/// into a fresh array (any `None` entries would be skipped, though C returns
/// `""` rather than NULL out-of-range). The returned `Array[String]` is owned
/// by the caller, independent of later list changes on the node, and safe to
/// mutate or keep. Pure read: emits no events and changes no node state.
///
/// C: `int BK_strs_count` + `const char * BK_strs_get`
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
/// Notifying numeric value setter: sets `self`'s value to `value` (clamped to
/// the node's `"min"`/`"max"` range) and notifies listeners on change via
/// `set_num("set_value", value)`. Canonical programmatic setter for sliders,
/// numbers, toggles and other numeric widgets when you **want** a change
/// notification, whereas `set_num("value", v)` writes silently without `Change`.
///
/// Underlying C `bk_set_value` updates the value only if clamped `value` differs
/// from current `n->value`: on change it records an undo step (only during kit
/// input scope), updates `n->value`, relayouts and invalidates, and emits
/// `EventKind::Change` to `Host.emit` (`bk_changed`, typically `ev.a` = new
/// numeric `value` and `ev.b` = `0`, `ref` NULL). If unchanged after clamping,
/// no `Change` event is emitted and nothing is invalidated.
///
/// Return `Bool` is `BK_set_num` key status: `true` means the `"set_value"`
/// key was handled (C returns `1` unconditionally for `"set_value"`), **not**
/// that value changed or an event fired. Related notifying setters for other
/// property types: `set_str("set_value", s)` for strings and
/// `set_color("set_value", c)` for colors.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Column).unwrap()
/// let slider = Node::new(NodeKind::Slider).unwrap()
/// let _ = slider.set_num("min", 0.0)
/// let _ = slider.set_num("max", 1.0)
/// let _ = root.add(slider)
/// let ctx = Context::new(root)
/// let changes : Array[Double] = []
/// ctx.set_host(Some(Host::new(emit=fn(ev : Event) -> Unit {
///   match ev.kind {
///     EventKind::Change => changes.push(ev.a)
///     _ => ()
///   }
/// })))
/// let _ = slider.set_num("value", 0.25)
/// let silent_count = changes.length()
/// let _ = slider.set_value(0.75)
/// let notifying_count = changes.length()
/// let _ = (silent_count, notifying_count)
/// ctx.set_host(None)
/// let _ = ctx.free()
/// let _ = root.free()
/// ```
///
/// C: `int BK_set_num(BKNode * node, const char * key, double value)`
pub fn Node::set_value(self : Node, value : Double) -> Bool {
  self.set_num("set_value", value)
}

// ---- geometry managers -----------------------------------------------------

///|
/// Sets the Tk geometry manager for **this node as a child** (`BK_geom_set_manager`
/// — parameter `self` corresponds to C's `child` parameter, not a container's
/// children array). `manager.to_int()` (`0..3`) is stored on `self`'s `geom`
/// info and `bk_relayout(self)` runs unconditionally (marks `self` and
/// ancestors stale and requests context relayout + host redraw).
///
/// Which parent uses this setting: a `Frame` (`NodeKind::Frame`, `"frame"`)
/// parent positions children according to `Pack`, `Grid` or `Place`; a
/// `Canvas` parent only arranges `Place` children (and zeroes non-`Place`
/// children). `Column`, `Row`, `Box` and `Grid` (`NodeKind::Grid`, `"grid"`)
/// ignore child `geom` managers and arrange their own children directly.
/// Conversely, inside a `Frame` or `Canvas`, setting `GeomManager::None`
/// (or never calling `geom_set_manager`) leaves the child unmanaged: layout
/// assigns it a `0` x `0` rectangle and it is not shown.
///
/// Use `geom_manager()` to read it back and `geom_set` on the same child to
/// configure options for that manager. `Unit` return.
///
/// C: `void BK_geom_set_manager(BKNode * child, int manager)`
pub fn Node::geom_set_manager(self : Node, manager : GeomManager) -> Unit {
  @bui.geom_set_manager(self.inner, manager.to_int())
}

///|
/// Returns the geometry manager assigned to **this node as a child**
/// (`BK_geom_manager`, decoded via `GeomManager::from_int`), or
/// `GeomManager::None` if `geom_set_manager` has never been called on `self`
/// (C returns `BK_GEOM_NONE` `0` when `n->geom` is NULL).
///
/// Describes how `self` wants its parent to lay it out — not what layout
/// `self` uses for its own children (to know `self`'s own class use `kind()`).
/// Pure read returning a `GeomManager` value (never `Option` `None`:
/// `GeomManager::None` is the no-manager enum variant, not `Option` `None`).
///
/// C: `int BK_geom_manager(const BKNode * child)`
pub fn Node::geom_manager(self : Node) -> GeomManager {
  GeomManager::from_int(@bui.geom_manager(self.inner))
}

///|
/// Sets one geometry-manager option `key` to `value` on **this child node**
/// (`BK_geom_set` — call on the child, not on the parent container; C stores
/// fields in the child's `BKGeom` struct and relayouts only when the stored
/// geometry struct actually changed, or when created fresh). Returns `Unit`
/// (no success flag): unrecognized `key`s are ignored and store nothing.
///
/// Supported keys and units (integer-rounded keys round `v` with
/// `floor(v + 0.5)`; float keys keep exact float precision):
/// - Pack (`GeomManager::Pack` in a `Frame`): `"side"` (`0` top, `1` bottom,
///   `2` left, `3` right; default `0` top), `"fill"` (`1` x, `2` y, `3` both;
///   integer `BKGeom.fill`, distinct from node property `set_num("fill", ...)`),
///   `"expand"` (`0`/`1` share leftover space), `"anchor"` (`ANCHOR_*` bit mask:
///   `N=1, S=2, W=4, E=8`; `0` centers in spare space).
/// - Grid (`GeomManager::Grid` in a `Frame`): `"row"` and `"column"` (`0`-based
///   cell indices, clamped `0..63` at layout), `"rowspan"` and `"columnspan"`
///   (clamped to at least `1`; default `1`), `"sticky"` (`ANCHOR_*` bit mask
///   for cell alignment), and row/column stretch weights via
///   `frame_grid_weight` on the parent `Frame`.
/// - Place (`GeomManager::Place` in `Frame` or `Canvas`): `"x"` and `"y"`
///   (`Double` offsets in pixels, **added** to relative position), `"relx"`
///   and `"rely"` (`Double` fractions of parent inner width/height, e.g.
///   `0.25` = 25%, added to `x`/`y`: position is `relx * pw + x`), `"width"`
///   and `"height"` (size in pixels; setting `"width"` marks width as given
///   even if `0.0`), `"relwidth"` and `"relheight"` (size as fraction of
///   parent inner size, added to `width`/`height`: size is `relwidth * pw +
///   width`). When neither `"width"` nor `"relwidth"` has been set, Place
///   uses natural width (same for height). Place `"anchor"` `0` defaults to
///   NW (`ANCHOR_N | ANCHOR_W`), and anchor selects which point of the child
///   sits at `(x, y)`. `"reset_place"` (any `value`) zeroes `x`/`y`/`relx`/
///   `rely` and clears explicit size flags.
/// - Any manager: `"padx0"`, `"padx1"` (outer x padding before/after in
///   pixels), `"pady0"`, `"pady1"` (outer y padding before/after in pixels),
///   `"ipadx"`, `"ipady"` (extra inner width/height in pixels added to
///   natural request), `"reqwidth"`, `"reqheight"` (requested natural size
///   override in pixels, applied when `> 0`), and manual clip keys
///   `"clipx"`, `"clipy"`, `"clipw"`, `"cliph"` (integer pixels; `"noclip"`
///   disables manual clip).
///
/// Note `geom_get` reads back **only a subset** of these keys — see its docs
/// before using `geom_get` to inspect position/padding values you set here.
///
/// Example:
/// ```mbt nocheck
/// let frame = Node::new(NodeKind::Frame).unwrap()
/// let a = Node::new(NodeKind::Button).unwrap()
/// let b = Node::new(NodeKind::Label).unwrap()
/// for child in [a, b] {
///   child.geom_set_manager(GeomManager::Pack)
///   child.geom_set("fill", 1.0)
///   let _ = frame.add(child)
/// }
/// a.geom_set("side", 0.0)
/// a.geom_set("pady0", 4.0)
/// let _ = a.set_str("text", "Top")
/// let _ = b.set_str("text", "Row")
/// let ctx = Context::new(frame)
/// ignore(ctx.configure(240, 160))
/// let fill = a.geom_get("fill")
/// let a_rect = a.rect()
/// let b_rect = b.rect()
/// let _ = (fill, a_rect, b_rect)
/// let _ = ctx.free()
/// let _ = frame.free()
/// ```
///
/// C: `void BK_geom_set(BKNode * child, const char * key, double value)`
pub fn Node::geom_set(self : Node, key : String, value : Double) -> Unit {
  @bui.geom_set(self.inner, key, value)
}

///|
/// Reads a geometry option of this child node as `Double` (`BK_geom_get`).
///
/// Major limitation in C `BK_geom_get`: only these keys are read back —
/// `"manager"`, `"side"`, `"fill"`, `"expand"`, `"anchor"`, `"row"`,
/// `"column"`, `"rowspan"`, `"columnspan"`, `"sticky"`, `"reqwidth"`,
/// `"reqheight"`. For **every other key** — including `"x"`, `"y"`,
/// `"relx"`, `"rely"`, `"width"`, `"height"`, `"padx0"`, `"pady0"`,
/// `"ipadx"`, etc. — C returns `0.0` **even if you just set a non-zero value**
/// with `geom_set` (for example `geom_set("x", 40.0)` then `geom_get("x")`
/// still returns `0.0`). Also returns `0.0` when no geometry struct has been
/// allocated yet (`geom_set`/`geom_set_manager` not yet called) and for
/// unknown keys.
///
/// For actual laid-out position and size prefer `rect()` (after `configure` or
/// `render`) rather than trying to read Place `"x"`/`"y"` back through
/// `geom_get`. Pure read, no side effects.
///
/// C: `double BK_geom_get(const BKNode * child, const char * key)`
pub fn Node::geom_get(self : Node, key : String) -> Double {
  @bui.geom_get(self.inner, key)
}

///|
/// Configures Tk grid row/column stretch weight and minimum-size floor for a
/// `Frame` container (`BK_frame_grid_weight`, Tk `columnconfigure` /
/// `rowconfigure` stretch equivalent, Qt column stretch analogue).
///
/// Parameters and exact C behavior:
/// - `frame`: must be a `"frame"` node (`NodeKind::Frame`). C checks
///   `n->cls != &bk_cls_frame` and returns immediately without doing anything
///   for **any other node class** — in particular passing a `"grid"`
///   (`NodeKind::Grid`) widget is a silent no-op because this belongs to Tk
///   `GeomManager::Grid` children inside a `Frame`.
/// - `column_axis : Int` (`Int`, not `Bool`): `0` selects the **row** axis
///   (`rowweight`/`rowmin`); any non-zero value (pass `1`) selects the
///   **column** axis (`colweight`/`colmin`).
/// - `index : Int`: row or column index; valid range `0..63` (`GRID_MAX` is
///   64). `index < 0` or `index >= 64` is ignored (returns without relayout).
/// - `weight : Double`: stretch weight sharing extra space beyond minimum
///   sizes in that row/column (default `0` — with all weights `0` extra space
///   is not distributed by weight). Higher weights receive proportionally
///   more spare space during layout.
/// - `minsize : Int`: integer **minimum row/column pixel floor** passed
///   straight to C's `int minsize` parameter and stored into `colmin[index]`
///   (when `column_axis != 0`) or `rowmin[index]` (when `column_axis == 0`).
///   Applied during layout as `BK_MAX(content_size, minsize)` in pixels
///   (`0` = no extra floor beyond content minimum size; negative values also
///   impose no positive floor since content minimum sizes are `>= 0`).
///
/// Valid calls mark `frame` for relayout (`bk_relayout`). Non-`Frame` nodes or
/// out-of-range `index` values (`< 0` or `>= 64`) are ignored by C. Returns
/// `Unit`.
///
/// C: `void BK_frame_grid_weight(BKNode * frame, int column_axis, int index, double weight, int minsize)`
pub fn frame_grid_weight(
  frame : Node,
  column_axis : Int,
  index : Int,
  weight : Double,
  minsize : Int
) -> Unit {
  @bui.frame_grid_weight(frame.inner, column_axis, index, weight, minsize)
}

///|
/// Links numeric fields together for **Alt-drag multi-value editing**
/// (`BK_link_fields`, Blender's linked vector number fields), not keyboard
/// focus navigation (it has no effect on Tab or arrow traversal).
///
/// C behavior (`BK_link_fields` in `kit_core.c`):
/// - For every field `f` in `fields`, replaces `f`'s previous linked list with
///   all the **other** nodes in `fields` (`f->linked` points to the other
///   elements; calling repeatedly replaces links rather than appending them).
/// - During a number-field scrub/drag, if Alt (`MOD_ALT`) is held, kit applies
///   the same value delta (`value - drag_start`) to every linked field
///   relative to its own value at drag start (`linked_start + delta`, via
///   `bk_set_value`, so min/max clamping and `Change` notifications apply);
///   cancelling the drag restores all linked fields' start values.
/// - Also sets the `NF_VECTOR` flag on `fields[0]`'s parent (when
///   `fields[0]` currently has a parent).
///
/// Lifetime and clearing rules: C stores raw `BKNode*` pointers to the other
/// nodes without retaining them — every linked node must stay alive while
/// linked (re-link before freeing individual fields). Passing `[]` runs zero
/// loop iterations and **does not clear** previously installed links on
/// earlier nodes; to clear links on one field, pass a single-element array
/// such as `link_fields([field])` (gives it zero linked peers). `Unit` return;
/// links apply to whichever node instances you pass, not by type/class.
///
/// C: `void BK_link_fields(BKNode *const * fields, int n)`
pub fn link_fields(fields : Array[Node]) -> Unit {
  let arr : Array[@bui.Node] = []
  for i = 0; i < fields.length(); i = i + 1 {
    arr.push(fields[i].inner)
  }
  @bui.link_fields(FixedArray::from_array(arr[:]))
}
