// Trees (C: BK_tree_* 21, BKTreeItem, BKRowIcon, BK_row_icon_*, BK_EV_TOGGLE).

///|
/// One item of a `NodeKind::Tree` widget (C: `BKTreeItem`).
///
/// A newly created item is owned by its handle. Adding it to a parent (or
/// making it a root of a tree) hands the kit another hold: the item stays
/// alive while a parent or tree keeps it, and `free()` drops this handle's
/// hold (the item is freed once no hold remains).
pub struct TreeItem {
  priv inner : @bui.TreeItem
  priv owned : Bool
}

///|
fn treeitem_wrap(inner : @bui.TreeItem, owned : Bool) -> TreeItem {
  { inner, owned }
}

///|
/// The underlying `@bui.TreeItem` (escape hatch).
pub fn TreeItem::raw(self : TreeItem) -> @bui.TreeItem {
  self.inner
}

///|
/// C: `BKTreeItem * BK_tree_item_new(const char * label, int icon)`
///
/// Creates a tree item with a label and an icon id (`0` for none; the kit
/// icon vocabulary is available through `icon_id`).
pub fn TreeItem::new(label : String, icon? : Int) -> TreeItem? {
  match @bui.tree_item_new(label, icon.unwrap_or(0)) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// `true` while this handle still holds its item.
pub fn TreeItem::is_owned(self : TreeItem) -> Bool {
  self.owned && self.inner.is_owned()
}

///|
/// C: `void BK_tree_item_free(BKTreeItem * item)`
///
/// Drops this handle's hold on the item. The C item is freed when no parent
/// or tree keeps it any more; the handle is dead afterwards (`false` when it
/// was already dead).
pub fn TreeItem::free(self : TreeItem) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.tree_item_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// C: `void BK_tree_item_set_label(BKTreeItem * item, const char * label)`
pub fn TreeItem::set_label(self : TreeItem, label : String) -> Unit {
  @bui.tree_item_set_label(self.inner, label)
}

///|
/// C: `const char * BK_tree_item_label(const BKTreeItem * item)`
pub fn TreeItem::label(self : TreeItem) -> String? {
  @bui.tree_item_label(self.inner)
}

///|
/// C: `void BK_tree_item_add(BKTreeItem * parent, BKTreeItem * child)`
///
/// Appends `child` as the last child of `parent` (the parent keeps a hold).
pub fn TreeItem::add(self : TreeItem, child : TreeItem) -> Unit {
  @bui.tree_item_add(self.inner, child.inner)
}

///|
/// C: `void BK_tree_item_clear(BKTreeItem * parent)`
///
/// Detaches and releases every child of this item.
pub fn TreeItem::clear(self : TreeItem) -> Unit {
  @bui.tree_item_clear(self.inner)
}

///|
/// C: `BKTreeItem * BK_tree_item_parent(const BKTreeItem * item)`
///
/// The parent item (borrowed), or `None` for a root.
pub fn TreeItem::parent(self : TreeItem) -> TreeItem? {
  match @bui.tree_item_parent(self.inner) {
    Some(inner) => Some(treeitem_wrap(inner, false))
    None => None
  }
}

///|
/// C: `int BK_tree_item_child_count(const BKTreeItem * item)`
pub fn TreeItem::child_count(self : TreeItem) -> Int {
  @bui.tree_item_child_count(self.inner)
}

///|
/// C: `BKTreeItem * BK_tree_item_child(const BKTreeItem * item, int i)`
///
/// Child `i` (borrowed), or `None` past the end.
pub fn TreeItem::child(self : TreeItem, i : Int) -> TreeItem? {
  if i < 0 || i >= self.child_count() {
    return None
  }
  match @bui.tree_item_child(self.inner, i) {
    Some(inner) => Some(treeitem_wrap(inner, false))
    None => None
  }
}

///|
/// C: `void BK_tree_item_set(BKTreeItem * item, const char * key, double value)`
///
/// Numeric/flag keys: `"expanded"`, `"marked"`, `"icon"`, `"toggle<bit>"`.
pub fn TreeItem::set(self : TreeItem, key : String, value : Double) -> Unit {
  @bui.tree_item_set(self.inner, key, value)
}

///|
/// C: `double BK_tree_item_get(const BKTreeItem * item, const char * key)`
pub fn TreeItem::get(self : TreeItem, key : String) -> Double {
  @bui.tree_item_get(self.inner, key)
}

///|
/// C: `void BK_tree_item_set_values(BKTreeItem * item, const char *const * values, int n)`
///
/// Sets the tree's column texts for this row (when the tree declares
/// `"headers"`).
pub fn TreeItem::set_values(self : TreeItem, values : Array[String]) -> Unit {
  let n = values.length()
  let arr : FixedArray[String] = FixedArray::make(n, "")
  for i = 0; i < n; i = i + 1 {
    arr[i] = values[i]
  }
  @bui.tree_item_set_values(self.inner, arr, n)
}

///|
/// The item's icon id (`"icon"` key).
pub fn TreeItem::icon(self : TreeItem) -> Int {
  self.get("icon").to_int()
}

///|
/// Sets the item's icon id (`"icon"` key).
pub fn TreeItem::set_icon(self : TreeItem, icon : Int) -> Unit {
  self.set("icon", icon.to_double())
}

///|
/// Whether the row is expanded (`"expanded"` key; default `true`).
pub fn TreeItem::expanded(self : TreeItem) -> Bool {
  self.get("expanded") != 0.0
}

///|
/// Expands or collapses the row (`"expanded"` key).
pub fn TreeItem::set_expanded(self : TreeItem, expanded : Bool) -> Unit {
  self.set("expanded", if expanded { 1.0 } else { 0.0 })
}

///|
/// Whether the row carries a mark (`"marked"` key).
pub fn TreeItem::marked(self : TreeItem) -> Bool {
  self.get("marked") != 0.0
}

///|
/// Sets the row's mark (`"marked"` key).
pub fn TreeItem::set_marked(self : TreeItem, marked : Bool) -> Unit {
  self.set("marked", if marked { 1.0 } else { 0.0 })
}

///|
/// C: `void BK_tree_set_roots(BKNode * tree, BKTreeItem *const * roots, int n)`
///
/// Sets the root items of a `"tree"` node (the tree keeps a hold on each).
pub fn tree_set_roots(tree : Node, roots : Array[TreeItem]) -> Unit {
  if tree.kind() != "tree" {
    return
  }
  let n = roots.length()
  if n == 0 {
    let empty : FixedArray[@bui.TreeItem] = []
    @bui.tree_set_roots(tree.inner, empty)
    return
  }
  let arr : FixedArray[@bui.TreeItem] = FixedArray::make(n, roots[0].inner)
  for i = 0; i < n; i = i + 1 {
    arr[i] = roots[i].inner
  }
  @bui.tree_set_roots(tree.inner, arr)
}

///|
/// C: `BKTreeItem * BK_tree_selected(BKNode * tree)`
///
/// The selected item (borrowed), or `None`.
pub fn tree_selected(tree : Node) -> TreeItem? {
  if tree.kind() != "tree" {
    return None
  }
  match @bui.tree_selected(tree.inner) {
    Some(inner) => Some(treeitem_wrap(inner, false))
    None => None
  }
}

///|
/// C: `void BK_tree_select(BKNode * tree, BKTreeItem * item)`
///
/// Selects `item` (or clears the selection with `None`).
pub fn tree_select(tree : Node, item : TreeItem?) -> Unit {
  if tree.kind() != "tree" {
    return
  }
  match item {
    Some(it) => @bui.tree_select(tree.inner, Some(it.inner))
    None => @bui.tree_select(tree.inner, None)
  }
}

///|
/// C: `int BK_tree_row_count(BKNode * tree)`
pub fn tree_row_count(tree : Node) -> Int {
  if tree.kind() != "tree" {
    return 0
  }
  @bui.tree_row_count(tree.inner)
}

///|
/// C: `BKTreeItem * BK_tree_row(BKNode * tree, int row)`
///
/// The item shown in visible row `row` (borrowed), or `None` out of range.
pub fn tree_row(tree : Node, row : Int) -> TreeItem? {
  if row < 0 || row >= tree_row_count(tree) {
    return None
  }
  match @bui.tree_row(tree.inner, row) {
    Some(inner) => Some(treeitem_wrap(inner, false))
    None => None
  }
}

///|
/// C: `void BK_tree_row_rect(BKNode * tree, int row, int r_rect[4])`
///
/// The rectangle of visible row `row`, or `None` out of range.
pub fn tree_row_rect(tree : Node, row : Int) -> Rect? {
  if row < 0 || row >= tree_row_count(tree) {
    return None
  }
  let r : FixedArray[Int] = [0, 0, 0, 0]
  @bui.tree_row_rect(tree.inner, row, r)
  Some({ x: r[0], y: r[1], w: r[2], h: r[3] })
}

///|
/// Which mark of a tree row is being drawn (`BK_ROW_ICON_*`).
pub(all) enum RowIconPart {
  /// Row expand/collapse arrow (`0`; called only on rows with children).
  Disclosure
  /// Item's own icon (`1`; called only on items that have an icon).
  Item
  /// Unrecognized `BK_ROW_ICON_*` value.
  Unknown(Int)
}

///|
/// Decodes a `BK_ROW_ICON_*` value.
pub fn RowIconPart::from_int(v : Int) -> RowIconPart {
  match v {
    0 => Disclosure
    1 => Item
    other => Unknown(other)
  }
}

///|
/// Encodes this mark part as a `BK_ROW_ICON_*` integer.
pub fn RowIconPart::to_int(self : RowIconPart) -> Int {
  match self {
    Disclosure => 0
    Item => 1
    Unknown(v) => v
  }
}

///|
/// A row mark handed to a `tree_set_row_icon` painter (C: `BKRowIcon`).
/// `cx`/`cy` are the mark's centre and `size` the square it fits in, both in
/// the tree's pixels; `color` is the row's ink (straight alpha).
pub(all) struct RowIcon {
  /// Which mark is being drawn (`Disclosure` arrow or `Item` icon).
  part : RowIconPart
  /// Icon id the kit would have drawn (see `icon_id`).
  icon : Int
  /// Mark centre x in the tree's pixels.
  cx : Double
  /// Mark centre y in the tree's pixels.
  cy : Double
  /// Side length in pixels of the square the mark fits in.
  size : Double
  /// Row label ink colour (straight alpha).
  color : Rgba
  /// `true` when the row is currently selected.
  selected : Bool
  /// Tree item the mark belongs to (borrowed handle, or `None`).
  item : TreeItem?
}

///|
fn row_icon_of(icon : @bui.RowIcon) -> RowIcon {
  let item = match @bui.row_icon_item(icon) {
    Some(inner) => Some(treeitem_wrap(inner, false))
    None => None
  }
  {
    part: RowIconPart::from_int(icon.get_part()),
    icon: icon.get_icon(),
    cx: icon.get_cx().to_double(),
    cy: icon.get_cy().to_double(),
    size: icon.get_size().to_double(),
    color: rgba_from_floats(icon.color()),
    selected: icon.get_selected() != 0,
    item,
  }
}

///|
/// C: `void BK_tree_set_row_icon(BKNode * tree, BKRowIconFn draw, void * user)`
///
/// Lets the host paint the rows' disclosure arrows and icons instead of the
/// kit's own icon set. The callback runs during drawing: draw into the
/// raster passed to the paint callback, and do not free the tree.
pub fn tree_set_row_icon(tree : Node, draw : ((RowIcon) -> Unit)?) -> Unit {
  match draw {
    Some(cb) =>
      @bui.tree_set_row_icon(
        tree.inner,
        Some(fn(icon : @bui.RowIcon) { cb(row_icon_of(icon)) }),
      )
    None => @bui.tree_set_row_icon(tree.inner, None)
  }
}
