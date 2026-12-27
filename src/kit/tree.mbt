// Trees (C: BK_tree_* 21, BKTreeItem, BKRowIcon, BK_row_icon_*, BK_EV_TOGGLE).

///|
/// One item of a `NodeKind::Tree` widget (C: `BKTreeItem`).
///
/// Tree items are reference-counted through the kit's `ref` hooks by the
/// `@bui` bindings (C `BKTreeItem` itself has no C reference count). A new
/// item from `TreeItem::new` starts with one hold owned by this wrapper's
/// handle. Each of these also holds a reference while attached:
/// - a parent item via `add` (one hold per `add` call),
/// - a `"tree"` node's root list via `tree_set_roots`,
/// - the tree's current selection (`tree_select` or a user selection).
///
/// The C item and its label/values/children array are freed only when its
/// last hold is released. Two wrapper kinds exist:
/// - Owned (`TreeItem::new`): `is_owned()` is `true` until `free()`. `free()`
///   drops only this handle's hold (it does NOT detach the item from a parent
///   or tree by itself) and returns `true` once, then `false`. The box's C
///   finalizer releases the same hold if the wrapper is garbage-collected.
/// - Borrowed (`parent`, `child`, `tree_row`, `tree_selected`, `RowIcon.item`):
///   `is_owned()` is `false` and `free()` returns `false` without touching C.
///   Borrowed handles can read and mutate the item while it is alive, but do
///   not keep it alive. Borrowed `@bui` `TreeItem` boxes are now automatically
///   invalidated (`b->ptr` set to NULL by refcount hooks) when the underlying
///   C `BKTreeItem` is actually freed: afterwards getters return `None`/`0`,
///   mutators are safe no-ops, `is_owned()` is `false` and `free()` returns
///   `false` (never a use-after-free). Re-query `child()`/`tree_row()` etc. to
///   obtain handles to items that are still alive.
///
/// Programmatic item setters (`set_label`, `set`, `set_values`, `add`,
/// `clear`, `set_expanded`, `set_marked`, `set_icon`) emit no events and do
/// not invalidate the tree node; call `tree.invalidate()` to repaint a tree
/// already on screen after changing its items directly.
///
/// Example:
/// ```mbt nocheck
/// let root = TreeItem::new("Root", icon=icon_id("FILE_FOLDER")).unwrap()
/// let child = TreeItem::new("Child").unwrap()
/// root.add(child)
/// let borrowed_child = root.child(0).unwrap()
/// ignore(!borrowed_child.is_owned() && borrowed_child.free() == false)
/// child.set_label("Renamed")
/// ignore(child.label() == Some("Renamed"))
/// ignore(child.parent().unwrap().label() == root.label())
/// // Dropping root's handle releases root's hold; `child` still has its own
/// // handle's hold, so it survives detached with `parent() == None`.
/// let _ = root.free()
/// ignore(child.parent() is None && child.label() == Some("Renamed"))
/// let _ = child.free()
/// ```
pub struct TreeItem {
  priv inner : @bui.TreeItem
  priv owned : Bool
}

///|
fn treeitem_wrap(inner : @bui.TreeItem, owned : Bool) -> TreeItem {
  { inner, owned }
}

///|
/// Returns the underlying `@bui.TreeItem` handle (escape hatch).
///
/// This is the same external box that backs this wrapper, not a fresh copy.
/// For an owned wrapper `raw().is_owned()` matches `self.is_owned()`; for a
/// borrowed wrapper it is `false`. Passing an owned wrapper's `raw()` to
/// `@bui.tree_item_free` drops this handle's hold just like `self.free()`
/// (leaving `self.is_owned()` `false`). Prefer the `@kit` methods above.
pub fn TreeItem::raw(self : TreeItem) -> @bui.TreeItem {
  self.inner
}

///|
/// Creates a tree item with UTF-8 `label` and icon id `icon` (optional,
/// default `0` = no icon).
///
/// Look up icon ids by name with `icon_id` (for example `icon_id("FILE_FOLDER")`);
/// `icon_id` also returns `0` for unknown names, which means no item icon.
/// A fresh item has `expanded() == true`, `marked() == false`, all toggle
/// bits clear, `child_count() == 0` and `parent() == None`.
///
/// Returns `Some` owned handle holding one reference (`is_owned() == true`),
/// or `None` only if C memory allocation fails. Adding it to a parent or
/// setting it as a root adds further holds, so it stays alive after `free()`
/// on this handle until all holds are gone.
///
/// Example:
/// ```mbt nocheck
/// let folder = TreeItem::new("Assets", icon=icon_id("FILE_FOLDER")).unwrap()
/// match TreeItem::new("readme.txt") {
///   Some(leaf) => {
///     folder.add(leaf)
///     ignore(leaf.icon() == 0 && leaf.expanded())
///     let _ = leaf.free() // `folder` still holds a reference
///     ignore(folder.child_count() == 1)
///   }
///   None => ignore(false)
/// }
/// let _ = folder.free()
/// ```
///
/// C: `BKTreeItem * BK_tree_item_new(const char * label, int icon)`
pub fn TreeItem::new(label : String, icon? : Int) -> TreeItem? {
  match @bui.tree_item_new(label, icon.unwrap_or(0)) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Returns `true` only while this wrapper holds an owned, not-yet-released
/// item handle (`TreeItem::new` and before `free()`).
///
/// Returns `false` for every borrowed handle (`parent`, `child`,
/// `tree_selected`, `tree_row`, `RowIcon.item`) even while its item is alive,
/// and returns `false` on an owned handle after `free()` succeeds. So `false`
/// never proves the C item is dead — on a borrowed handle it only means this
/// wrapper does not own a hold. After an owned handle's `free()`, this handle
/// is also safe to pass to other `TreeItem` methods (box pointer is NULL).
pub fn TreeItem::is_owned(self : TreeItem) -> Bool {
  self.owned && self.inner.is_owned()
}

///|
/// Releases this handle's own hold on the item.
///
/// Returns `true` the first time it drops an owned, live handle's hold, and
/// `false` without side effects on a borrowed handle or a handle already
/// released by an earlier `free()`.
///
/// After a `true` return, this wrapper's inner box pointer is set to NULL:
/// subsequent calls on THIS handle are safe no-ops (`label()` is `None`,
/// `child_count()` and `icon()` are `0`, mutators return immediately).
///
/// `free()` does NOT detach the item from its parent or tree. If a parent
/// item, tree root list or current selection still holds a reference, the C
/// item is NOT freed and stays in place — that is why `a.free()` right after
/// `tree_set_roots(tree, [a])` leaves row 0 in the tree. The C item is freed
/// only when the last hold is dropped (and it recursively detaches children,
/// dropping its hold on each of them). Contrast `clear()`, which detaches
/// and releases all children of an item without freeing `self`.
///
/// C: `void BK_tree_item_free(BKTreeItem * item)`
pub fn TreeItem::free(self : TreeItem) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.tree_item_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// Replaces the item's UTF-8 label string with a C copy of `label`.
///
/// Works on borrowed handles as well as owned ones while the item is alive;
/// silently does nothing on a handle whose box pointer is already NULL
/// (`free()`d owned handle or auto-invalidated borrowed handle). Column 0 of
/// a tree row always displays this
/// label (see `set_values` for extra column texts).
///
/// Emits no `BK_EV_*` event and does not invalidate the tree — call
/// `tree.invalidate()` after changing labels of visible items. This differs
/// from interactive rename (F2, context-menu Rename, or tree double-click
/// rename flow), which updates the item's label on confirm and emits
/// `EventKind::Rename` (`@bui.BK_EV_RENAME` = `4`) to the context's `Host`
/// with `ev.a` = the item's current visible row index, `ev.b` = `0` and
/// `ev.ref` = `EventRef::RefNone`; read the new text inside that callback
/// with `tree.get_str("edit")` (`ev.text()` returns `None` for `Rename`).
///
/// C: `void BK_tree_item_set_label(BKTreeItem * item, const char * label)`
pub fn TreeItem::set_label(self : TreeItem, label : String) -> Unit {
  @bui.tree_item_set_label(self.inner, label)
}

///|
/// Returns the item's label as a MoonBit `String` copy.
///
/// For any live item this is always `Some` (`Some("")` when the label is
/// empty — the C label pointer is never NULL on a live `BKTreeItem`).
/// Returns `None` when the handle's box pointer is NULL, such as an owned
/// handle after `free()` or a borrowed handle whose C item has been freed
/// (borrowed boxes now have `b->ptr` cleared automatically by refcount hooks
/// when the underlying C item is freed).
///
/// C: `const char * BK_tree_item_label(const BKTreeItem * item)`
pub fn TreeItem::label(self : TreeItem) -> String? {
  @bui.tree_item_label(self.inner)
}

///|
/// Appends `child` as the last direct child of `self`.
///
/// Retains one new reference hold on `child` for `self`, sets
/// `child.parent` to `self`, and returns `Unit` (C returns `void`, so there
/// is no status code). `self` and `child` may be borrowed or owned wrappers,
/// but both underlying items must be alive; if either handle's box pointer
/// is NULL (`free()`d owned handle) the call is a safe no-op. You can build
/// hierarchies offline before attaching them with `tree_set_roots`.
///
/// C `BK_tree_item_add` performs NO detach from a previous parent and NO
/// cycle or duplicate checks: adding an item that already has a parent links
/// it under both parents and overwrites `child->parent`, and adding an item
/// under itself or one of its descendants creates a cycle that crashes row
/// flattening. Only `add` detached/new items, and never re-add the same child
/// twice. (`tree_set_roots` DOES safely promote an item out of its old parent
/// item when making it a root.) Also, `add` emits no event and does not
/// invalidate the tree; call `tree.invalidate()` to repaint a live tree, and
/// note `child` only appears in `tree_row`/`tree_row_count` while `self` and
/// its ancestors are expanded.
///
/// C: `void BK_tree_item_add(BKTreeItem * parent, BKTreeItem * child)`
pub fn TreeItem::add(self : TreeItem, child : TreeItem) -> Unit {
  @bui.tree_item_add(self.inner, child.inner)
}

///|
/// Detaches every direct child from `self` and drops `self`'s hold on each.
///
/// Afterwards `self.child_count()` is `0`; `self`'s own parent/tree/root
/// membership is unchanged (to remove `self` from a parent, call `clear()`
/// on `self.parent()` — C has no single-child detach API — or rebuild the
/// child list by calling `clear()` and re-`add`ing the children you kept).
///
/// Each detached child whose only remaining hold was this parent's is freed
/// immediately (its C descendants without surviving holds are freed too).
/// Children still held by their own `TreeItem::new` handle, a tree root list,
/// or a tree selection stay alive with `parent() == None` and cleared tree
/// back-pointers. Borrowed handles to children that get freed are
/// automatically invalidated (`b->ptr` NULL): getters return `None`/`0` and
/// mutators no-op on them.
///
/// `clear()` does NOT clear a tree's `selected` pointer: if the selected item
/// was inside the cleared subtree, selection still holds a reference and
/// `tree_selected` can return an item that no longer belongs to any tree row
/// (no row is highlighted). Call `tree_select(tree, None)` to drop that
/// selection. Safe no-op on a NULL/dead handle; emits no event and does not
/// invalidate the tree (`tree.invalidate()` to repaint).
///
/// C: `void BK_tree_item_clear(BKTreeItem * parent)`
pub fn TreeItem::clear(self : TreeItem) -> Unit {
  @bui.tree_item_clear(self.inner)
}

///|
/// Returns the item's parent item as a borrowed handle, or `None` for a root
/// or unparented item.
///
/// Also returns `None` when `self` is an already-freed owned handle or an
/// invalidated borrowed handle (inner box pointer is NULL). The returned
/// handle has `is_owned() == false` and its `free()` returns `false` without
/// affecting the parent item. It points to the C parent that existed at call
/// time: re-query `parent()` after reparenting or promotion; if the parent C
/// item is later freed, this borrowed handle is auto-invalidated (`b->ptr`
/// NULL) so its getters return `None`/`0` safely.
///
/// C: `BKTreeItem * BK_tree_item_parent(const BKTreeItem * item)`
pub fn TreeItem::parent(self : TreeItem) -> TreeItem? {
  match @bui.tree_item_parent(self.inner) {
    Some(inner) => Some(treeitem_wrap(inner, false))
    None => None
  }
}

///|
/// Returns the number of direct children of this item (`>= 0`).
///
/// Counts ALL direct children regardless of `expanded()` and regardless of
/// whether the item belongs to a tree (unlike `tree_row_count`, which counts
/// flattened, non-collapsed rows across all roots of a `"tree"` node).
/// Returns `0` for a childless item and for a dead/NULL handle (whose inner
/// box pointer is NULL).
///
/// C: `int BK_tree_item_child_count(const BKTreeItem * item)`
pub fn TreeItem::child_count(self : TreeItem) -> Int {
  @bui.tree_item_child_count(self.inner)
}

///|
/// Returns direct child `i` (zero-based insertion order) as a borrowed
/// handle, or `None` when `i` is out of range.
///
/// Returns `None` when `i < 0`, `i >= child_count()` (bounds-checked in
/// MoonBit before calling C), or C returns NULL (e.g. a NULL/dead handle).
/// The result has `is_owned() == false` and `free()` returns `false`; it
/// borrows the child pointer and keeps no reference hold. Child indices
/// shift when siblings are added, cleared, promoted to roots, or detached,
/// so do not cache indices across hierarchy mutations. If that child is
/// later freed, this borrowed handle is auto-invalidated (`b->ptr` NULL)
/// rather than becoming a dangling pointer.
///
/// C: `BKTreeItem * BK_tree_item_child(const BKTreeItem * item, int i)`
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
/// Sets a numeric/flag property on the item by key.
///
/// Recognized keys (case-sensitive, C `BK_tree_item_set`):
/// - `"expanded"`: `value != 0.0` expands, `0.0` collapses this node (default
///   `true` on new items). Controls only whether direct children are shown.
/// - `"marked"`: `value != 0.0` marks, `0.0` unmarks (default `false`). When
///   the tree's `"selmode"` property is non-zero, marks are the multi-select
///   highlight state (`marked()`); in `selmode == 0` marks are stored but do
///   not drive row highlight or `tree_selected`.
/// - `"icon"`: icon id cast to C `int` (`value` truncated toward zero);
///   `0` = no item icon. Look up ids with `icon_id`.
/// - Keys beginning with `"toggle"` (`"toggle<N>"`, e.g. `"toggle0"`):
///   sets bit `N` (`value != 0.0`) or clears it (`value == 0.0`) in the
///   item's 32-bit toggle mask. Use non-negative integer bits `0..31` (shift
///   by `< 0` or `>= 32` is undefined behaviour in C). The kit paints and
///   hit-tests up to 4 right-aligned toggle columns for bits `0..3` when you
///   set icon-name pairs on the tree node via
///   `tree.set_strs("icons", ["HIDE_OFF", "HIDE_ON", ...])` (pairs `off, on`).
///   Clicking or dragging a toggle column in C flips bit `col` and emits
///   `EventKind::Toggle` (`@bui.BK_EV_TOGGLE` = `6`) with `ev.a` = column index
///   `col`, `ev.b` = new value (`1.0`/`0.0`).
///
/// Unrecognized keys are silently ignored. Returns `Unit` (C returns `void`,
/// no error code) and is a no-op on a NULL/dead handle. Emits no event and
/// does NOT invalidate the tree — call `tree.invalidate()` to repaint a live
/// tree after programmatic changes. User toggle-column changes do emit
/// `EventKind::Toggle` with `ev.a = col`, `ev.b = 0.0/1.0`, and user
/// expand/collapse emits `EventKind::Toggle` with `ev.a = -1.0` and
/// `ev.b` = `1.0` (expanded) or `0.0` (collapsed). For those events `ev.ref`
/// is `EventRef::Raw` wrapping the item's internal ref-hook record address
/// (not a `BKTreeItem*` pointer — never reinterpret it as a `TreeItem`).
///
/// C: `void BK_tree_item_set(BKTreeItem * item, const char * key, double value)`
pub fn TreeItem::set(self : TreeItem, key : String, value : Double) -> Unit {
  @bui.tree_item_set(self.inner, key, value)
}

///|
/// Reads a numeric/flag property of the item by key (same keys as `set`).
///
/// Returns `1.0` or `0.0` for `"expanded"` and `"marked"`, the icon id as a
/// `Double` for `"icon"`, and `1.0` or `0.0` for `"toggle<N>"` bits. Returns
/// `0.0` both for unrecognized keys and for a NULL/dead handle (C returns
/// `0`), so `0.0` alone never distinguishes "off/unset" from "unknown key".
/// Prefer `icon()`, `expanded()` and `marked()` for typed reads. Borrowed
/// handles read live item state and must only be used while the item is
/// alive.
///
/// C: `double BK_tree_item_get(const BKTreeItem * item, const char * key)`
pub fn TreeItem::get(self : TreeItem, key : String) -> Double {
  @bui.tree_item_get(self.inner, key)
}

///|
/// Sets the extra column texts for this row, copying `values` into C memory.
///
/// Column mapping (verified in C `tree_draw_row`): text column `0` is the
/// label/tree column and always draws `label()` (plus disclosure/item icon);
/// `values[0]` is drawn in text column `1`, `values[j]` in text column
/// `j + 1`. Declare matching header titles on the tree node itself with
/// `tree.set_strs("headers", headers)` (`headers[0]` over the label column,
/// `headers[1]` over `values[0]`, ...). Setting non-empty `"headers"` also
/// adds a header strip one widget unit tall above the rows (affecting
/// `tree_row_rect` y positions).
///
/// Painting limits and widths:
/// - A row paints `ncols = min(16, max(headers_count, values.length() + 1))`
///   text columns, so at most 15 `values` entries (indices `0..14`) are
///   painted. Extra strings are stored on the item in C but not drawn.
/// - Column `0` gets half the text width when `ncols == 2` or 40% when
///   `ncols > 2`; the other columns share the remainder evenly. Right-side
///   toggle icon columns (`"icons"` property) take space outside this text
///   width. When no root item has children the tree is flat/table-like and
///   column `0` labels start at the row's left edge rather than an indented
///   position.
/// - Keep `headers.length() == values.length() + 1` (at most 16 headers):
///   header positions are divided using `headers.length()` while row text
///   columns use `ncols` above, so mismatched counts misalign headers from
///   row columns.
///
/// Replacing the values replaces the whole C string array; passing `[]`
/// clears all extra column strings. Works on borrowed handles while the item
/// is alive; no-op on a NULL/dead handle. Returns `Unit` (`void` in C), emits
/// no event and does not invalidate the tree — call `tree.invalidate()` after
/// changing values of a visible tree. There is no `get_values` counterpart;
/// keep your source-of-truth strings in your model.
///
/// Example:
/// ```mbt nocheck
/// let tree = Node::new(NodeKind::Tree).unwrap()
/// let _ = tree.set_strs("headers", ["Name", "Type"])
/// let _ = tree.set_strs("icons", ["HIDE_OFF", "HIDE_ON"])
/// let row = TreeItem::new("scene.png").unwrap()
/// row.set_values(["Image"]) // drawn in column 1, under header "Type"
/// row.set("toggle0", 1.0) // toggle column 0 (`HIDE_OFF`/`HIDE_ON` pair)
/// tree_set_roots(tree, [row])
/// ignore(tree_row_count(tree) == 1)
/// match tree_row(tree, 0) {
///   Some(r) => ignore(r.label() == Some("scene.png"))
///   None => ignore(false)
/// }
/// let _ = row.free()
/// let _ = tree.free()
/// ```
///
/// C: `void BK_tree_item_set_values(BKTreeItem * item, const char *const * values, int n)`
pub fn TreeItem::set_values(self : TreeItem, values : Array[String]) -> Unit {
  let n = values.length()
  let arr : FixedArray[String] = FixedArray::make(n, "")
  for i = 0; i < n; i = i + 1 {
    arr[i] = values[i]
  }
  @bui.tree_item_set_values(self.inner, arr, n)
}

///|
/// Returns the item's icon id (`"icon"` key as `Int`).
///
/// `0` means no item icon (only the disclosure arrow is drawn on rows with
/// children). Defaults to the `icon` argument of `TreeItem::new` (`0` if
/// omitted) and returns `0` on a NULL/dead handle. Convert names with
/// `icon_id(name)` (returns `0` for unknown names) or ids back to names with
/// `icon_name(id)`.
pub fn TreeItem::icon(self : TreeItem) -> Int {
  self.get("icon").to_int()
}

///|
/// Sets the item's icon id (`"icon"` key); pass `0` to remove the item icon.
///
/// Only non-zero icon ids draw an item icon and reserve icon space before the
/// label. With a custom `tree_set_row_icon` painter installed, changing the
/// icon id to non-zero / `0` also controls whether an `Item` mark callback
/// fires and whether the label is shifted right for an icon. Does not emit
/// events or invalidate the tree — call `tree.invalidate()` to repaint.
pub fn TreeItem::set_icon(self : TreeItem, icon : Int) -> Unit {
  self.set("icon", icon.to_double())
}

///|
/// Returns whether this item's children are expanded (`"expanded"` key).
///
/// Defaults to `true` on newly created items and returns `false` on a
/// NULL/dead handle. Expansion only governs whether descendants are included
/// in the tree's flattened visible rows (`tree_row_count`, `tree_row`) when
/// this item is attached under expanded ancestors; an item with no children
/// draws no disclosure triangle regardless of this flag.
pub fn TreeItem::expanded(self : TreeItem) -> Bool {
  self.get("expanded") != 0.0
}

///|
/// Expands (`true`) or collapses (`false`) this item (`"expanded"` key).
///
/// Non-recursive: only this item's flag changes, never its descendants'.
/// `tree_row_count` / `tree_row` reflect the new flattening on their next
/// call (rows are flattened on demand). Does NOT emit `EventKind::Toggle`,
/// does NOT change selection, and does NOT invalidate the tree — call
/// `tree.invalidate()` to repaint.
///
/// Contrast interactive expansion (clicking the disclosure arrow, or
/// pressing Right/Left on the selected row, with Shift for recursive toggle):
/// C handles those and emits `EventKind::Toggle` (`@bui.BK_EV_TOGGLE` = `6`)
/// with `ev.a = -1.0`, `ev.b` = `1.0` or `0.0`. Pressing Left on an already
/// collapsed row selects its parent instead.
pub fn TreeItem::set_expanded(self : TreeItem, expanded : Bool) -> Unit {
  self.set("expanded", if expanded { 1.0 } else { 0.0 })
}

///|
/// Returns whether this item carries a mark (`"marked"` key; default `false`).
///
/// Marks drive multi-selection highlight when the tree's numeric `"selmode"`
/// property is non-zero (`tree.set_num("selmode", m)`):
/// - `selmode == 0` (default): marks do not affect row highlight; rows highlight
///   by `tree_selected(tree)`.
/// - `selmode == 1` (multiple): clicking a row toggles its mark; active item
///   still moves unless Shift.
/// - `selmode == 2` (extended): plain click clears marks and marks the row,
///   Ctrl toggles the row's mark, Shift marks the range from the active row.
/// - `selmode == 3`: single selection displayed via marks (clicking clears
///   other marks and marks the row).
///
/// Returns `false` on a NULL/dead handle. See also `tree_selected`, which is
/// the separate active/selected item pointer (`t->selected`).
pub fn TreeItem::marked(self : TreeItem) -> Bool {
  self.get("marked") != 0.0
}

///|
/// Sets or clears this item's mark (`"marked"` key -> `1.0` or `0.0`).
///
/// Only writes `it->marked`: it does NOT change `tree_selected(tree)` (the
/// active/selected item), does NOT clear other items' marks, does NOT emit
/// `EventKind::Change`, and does NOT invalidate the tree. For multi-select
/// (`"selmode"` != 0) the new mark highlight appears once you call
/// `tree.invalidate()`. Works on borrowed handles while the item is alive;
/// safe no-op on a NULL/dead handle.
pub fn TreeItem::set_marked(self : TreeItem, marked : Bool) -> Unit {
  self.set("marked", if marked { 1.0 } else { 0.0 })
}

///|
/// Replaces the root items of a `"tree"` node with `roots` (in display order).
///
/// Does nothing and returns `Unit` (C returns `void`, no status code) when
/// `tree.kind() != "tree"` (including non-tree kinds such as `NodeKind::List`,
/// or a dead node). Pass `roots = []` to clear all roots of the tree.
///
/// Ownership and hierarchy effects (C `BK_tree_set_roots`):
/// - The tree retains its own reference hold on every root in `roots`, so the
///   items stay alive in the tree even after you call `free()` on your
///   `TreeItem::new` handles. `TreeItem` wrappers passed in are NOT invalidated
///   by `tree_set_roots` — `free()` on your wrapper later drops only your
///   handle's hold, not the tree's. Both owned and borrowed wrappers can be
///   passed (their inner C pointers are what gets used).
/// - Any root that is currently a child of a parent item is promoted: after
///   retaining the new hold, it is detached from its old parent's child array
///   (releasing the old parent's hold, shrinking `old_parent.child_count()`,
///   setting `parent()` to `None`).
/// - Previous roots not in the new `roots` are detached from this tree
///   (`it->tree` back-pointer cleared through their subtrees) and the tree's
///   hold on each is released; they survive only if another hold keeps them.
/// - The tree's selection is ALWAYS cleared (`tree_selected(tree)` becomes
///   `None` and selection's reference hold is released), even if the selected
///   item remains one of the new roots.
/// - Rebuilds the flattened row list immediately (`tree_row_count` is updated
///   on the spot) and invalidates the tree node (`bk_invalidate`), but emits
///   no `BK_EV_CHANGE` event. Open rename edits on removed roots are not
///   cancelled by `BK_tree_set_roots` itself.
///
/// Do not pass duplicates of the same item, and do not make one item a root
/// of two different trees at once: promotion detaches from an item *parent*,
/// not from another tree's root array (a root has `parent() == None`). To move
/// a root from `tree_a` to `tree_b`, first remove it from `tree_a` via
/// `tree_set_roots(tree_a, ...)` (which also clears `tree_a`'s selection).
///
/// Useful `"tree"` node properties via `Node::set_num`/`set_strs` (all
/// verified in C): `"row_h"` (`px` row height; `<= 0` resets to widget unit,
/// positive values clamped to `1..65536`), `"indent"` (`px` per-depth indent;
/// `<= 0` resets to Blender's `0.7` units, max `65536`), `"guides"` (`0`/`1`
/// hierarchy lines, default on), `"headers"` (column header strings via
/// `set_strs`), `"icons"` (`(off, on)` icon-name pairs for up to 4 toggle
/// columns via `set_strs`), `"selmode"` (`0` single default, `1` multiple,
/// `2` extended, `3` single-with-marks), `"rows"` (natural row count for
/// measure, default `8`). `set_num` returns `Bool` (`true` for recognized
/// numeric keys, `false` for unknown ones).
///
/// Example:
/// ```mbt nocheck
/// let tree = Node::new(NodeKind::Tree).unwrap()
/// let a = TreeItem::new("Alpha").unwrap()
/// let b = TreeItem::new("Beta").unwrap()
/// let b1 = TreeItem::new("Beta 1").unwrap()
/// b.add(b1)
/// tree_set_roots(tree, [a, b])
/// ignore(tree_row_count(tree) == 3)
/// b.set_expanded(false)
/// ignore(tree_row_count(tree) == 2)
/// // Dropping our root handles leaves the tree's holds in place.
/// let _ = a.free()
/// let _ = b.free()
/// ignore(tree_row(tree, 0).unwrap().label() == Some("Alpha"))
/// // Clearing roots releases the tree's holds on `a` and `b`; `b1` survives
/// // detached because `b1` still has its own handle's hold.
/// tree_set_roots(tree, [])
/// ignore(tree_row_count(tree) == 0)
/// ignore(b1.parent() is None)
/// let _ = b1.free()
/// let _ = tree.free()
/// ```
///
/// C: `void BK_tree_set_roots(BKNode * tree, BKTreeItem *const * roots, int n)`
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
/// Returns the tree's selected (active) item as a borrowed handle, or `None`.
///
/// Returns `None` when `tree.kind() != "tree"` (or node is dead/NULL) and
/// when no item is selected (`t->selected == NULL`, the initial state).
/// The returned handle has `is_owned() == false` and `free()` returns `false`.
///
/// Lifetime: while an item is selected, the tree's selection holds one
/// reference on it, so it survives `free()` on other handles until selection
/// moves (`tree_select(tree, ...)` or user click/keyboard), is cleared
/// (`tree_select(tree, None)` or `tree_set_roots`), or the tree is freed.
/// Still, the borrowed wrapper itself holds no reference — once any of those
/// happen (or once `TreeItem::clear()` detaches a subtree, which does NOT
/// clear `t->selected`), do not keep using an old borrowed handle. Note that
/// when selection points at an item detached from the tree, `tree_selected`
/// still returns `Some(item)` even though no visible row is highlighted.
///
/// C: `BKTreeItem * BK_tree_selected(BKNode * tree)`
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
/// Programmatically selects `item` in `tree`, or clears selection on `None`.
///
/// Only acts on a node with `tree.kind() == "tree"`; returns `Unit` (no status
/// code) and does nothing on other node kinds or NULL/dead handles. Passing
/// `Some(it)` sets C `t->selected` to `it`'s C item (retaining one reference
/// hold on it and releasing the previous selected item's hold — skipped if it
/// is already the selected item), then invalidates the tree for redraw.
/// Passing `None` releases the previous selected item's hold and sets
/// `t->selected` to NULL. `item` may be owned or borrowed.
///
/// Important semantics and pitfalls:
/// - Does NOT verify that `item` belongs to `tree`. Selecting an item that is
///   not in `tree`'s rows stores it in `t->selected` (and keeps it alive via
///   the selection hold) and `tree_selected` returns it, but no row is drawn
///   highlighted. Select items from `tree_set_roots` hierarchies or `tree_row`.
/// - Emits NO `EventKind::Change` and does not scroll the item into view.
///   User row clicks/keys go through different C paths that DO emit events:
///   in `selmode == 0` a row click emits `EventKind::Change` with `ev.a` =
///   visible row index (`Double`), `ev.b` = `0.0` (`ev.ref` is `EventRef::Raw`
///   of the item's internal ref-hook token, not a `TreeItem` pointer). In
///   `selmode != 0` user clicks update `marked` marks and emit `Change` with
///   `ev.a` = clicked visible row and `ev.ref` = `EventRef::RefNone`. Events
///   are delivered via `ctx.set_host(Some(Host::new(emit=...)))` (`ev.node` is
///   the tree node).
/// - Tree selection is NOT the generic node `"value"` numeric property:
///   `tree.set_num("value", row)` only sets `n->value` and never changes
///   `tree_selected(tree)` — always use `tree_select` to select by item.
///
/// Selection vs marks vs toggles: `tree_select`/`tree_selected` control the
/// single active/selected item; `set_marked`/`marked` control per-item marks
/// (multi-select highlight when `"selmode" != 0`); toggle columns (`set` with
/// `"toggleN"`) are independent per-column checkbox-like bits that emit
/// `EventKind::Toggle` (`ev.a` = column, `ev.b` = new value) on user clicks.
///
/// Example:
/// ```mbt nocheck
/// let tree = Node::new(NodeKind::Tree).unwrap()
/// let a = TreeItem::new("First").unwrap()
/// let b = TreeItem::new("Second").unwrap()
/// tree_set_roots(tree, [a, b])
/// tree_select(tree, Some(b))
/// ignore(tree_selected(tree).unwrap().label() == Some("Second"))
/// ignore(tree_selected(tree).unwrap().is_owned() == false)
/// b.set_marked(true) // does not move the selected/active item
/// ignore(tree_selected(tree).unwrap().label() == Some("Second"))
/// tree_select(tree, None)
/// ignore(tree_selected(tree) is None)
/// let _ = a.free()
/// let _ = b.free()
/// let _ = tree.free()
/// ```
///
/// C: `void BK_tree_select(BKNode * tree, BKTreeItem * item)`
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
/// Returns the number of flattened, non-collapsed rows of `tree` (`>= 0`).
///
/// Flattens the root list in depth-first pre-order (roots in order, then each
/// expanded item's children before the next sibling), skipping descendants
/// of collapsed items. "Visible" here means not hidden under a collapsed
/// ancestor — it includes rows scrolled outside the widget's viewport and
/// does NOT depend on widget height or scroll offset. Returns `0` when
/// `tree.kind() != "tree"` (checked in `@kit` and C), on a NULL/dead node, or
/// when the tree has no roots. Computed fresh on demand (C calls
/// `tree_flatten`), so it reflects `set_expanded` changes immediately without
/// rendering. Use as the upper bound (`row < tree_row_count(tree)`) for
/// `tree_row` and `tree_row_rect`, whose `row` arguments are `Int` indices
/// into this flattened list.
///
/// C: `int BK_tree_row_count(BKNode * tree)`
pub fn tree_row_count(tree : Node) -> Int {
  if tree.kind() != "tree" {
    return 0
  }
  @bui.tree_row_count(tree.inner)
}

///|
/// Returns the item at flattened row `row` as a borrowed handle, or `None`.
///
/// `row` is a zero-based `Int` index into the pre-order flattened row list
/// (`0 .. tree_row_count(tree) - 1`), not a direct `child` index and not an
/// index relative to the scrolled viewport (row `0` is always the first
/// root, even when scrolled down). Returns `None` when `row < 0` or
/// `row >= tree_row_count(tree)` (bounds-checked in `@kit`, which also covers
/// non-`"tree"` nodes because their row count is `0`), or when C returns NULL.
///
/// The returned handle has `is_owned() == false` and `free()` returns `false`.
/// It borrows the item pointer with no extra hold: row indices shift whenever
/// any row above expands/collapses or roots/children change, and the item can
/// be freed once its last hold is dropped. Re-fetch by row when needed or keep
/// an owning `TreeItem` handle for items you hold onto long-term.
///
/// C: `BKTreeItem * BK_tree_row(BKNode * tree, int row)`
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
/// Returns the pixel rectangle of flattened row `row` as an integer `Rect`,
/// or `None` when `row` is out of range (or `tree` is not a `"tree"`).
///
/// Coordinates `(x, y)` are in the same context/window pixel space as
/// `tree.rect()` (`Node::rect`), NOT `(0, 0)`-local to the tree. C computes:
/// - `x = n->x + pad` (`pad = round(0.15 * unit())`),
/// - `y = n->y + top + (row - scroll) * row_h` (`top` = `pad` plus one widget
///   unit of header height when `"headers"` is non-empty; `scroll` = current
///   vertical row scroll offset),
/// - `w = n->w - 2 * pad - scrollbar_w` (scrollbar width is subtracted only
///   when vertical scrolling is needed and the scrollbar is enabled),
/// - `h = row_h` (the tree's `"row_h"` numeric property when `> 0`, otherwise
///   the widget unit `unit()`, 20 px at `scale() == 1.0` by default).
///
/// Because `@kit` bounds-checks against all flattened rows
/// (`0 <= row < tree_row_count(tree)`), rows currently scrolled outside the
/// viewport still return `Some` with a `y` outside `tree.rect()` — intersect
/// with `tree.rect()` before treating the rect as on-screen. Returns `Some`
/// with `w`/`h` that may be `<= 0` if the node has not been laid out yet
/// (layout/render a context first for real geometry). Returned `Rect` is a
/// value copy with `x`, `y`, `w`, `h` in `Int` pixels; owns no C memory.
///
/// C: `void BK_tree_row_rect(BKNode * tree, int row, int r_rect[4])`
pub fn tree_row_rect(tree : Node, row : Int) -> Rect? {
  if row < 0 || row >= tree_row_count(tree) {
    return None
  }
  let r : FixedArray[Int] = [0, 0, 0, 0]
  @bui.tree_row_rect(tree.inner, row, r)
  Some({ x: r[0], y: r[1], w: r[2], h: r[3] })
}

///|
/// Identifies which row mark is being drawn (`BK_ROW_ICON_*`, integer `0` or
/// `1`; matches `@bui.BK_ROW_ICON_DISCLOSURE` and `@bui.BK_ROW_ICON_ITEM`).
///
/// The kit's tree painting only ever produces `Disclosure` or `Item`;
/// `Unknown(v)` exists so `from_int` round-trips arbitrary integers safely.
pub(all) enum RowIconPart {
  /// Disclosure arrow mark (`BK_ROW_ICON_DISCLOSURE` = `0`), drawn only for
  /// rows that have children (`child_count() > 0`).
  Disclosure
  /// Item icon mark (`BK_ROW_ICON_ITEM` = `1`), drawn only for items whose
  /// `icon()` is non-zero.
  Item
  /// Unrecognized `BK_ROW_ICON_*` integer code (preserves `v` in `to_int()`).
  Unknown(Int)
}

///|
/// Decodes a `BK_ROW_ICON_*` integer (`0` -> `Disclosure`, `1` -> `Item`,
/// any other integer `v` -> `Unknown(v)`). Inverse of `RowIconPart::to_int`.
pub fn RowIconPart::from_int(v : Int) -> RowIconPart {
  match v {
    0 => Disclosure
    1 => Item
    other => Unknown(other)
  }
}

///|
/// Encodes this mark part as its `BK_ROW_ICON_*` `Int` code (`Disclosure` -> `0`,
/// `Item` -> `1`, `Unknown(v)` -> `v`). Matches `@bui.BK_ROW_ICON_*` constants.
pub fn RowIconPart::to_int(self : RowIconPart) -> Int {
  match self {
    Disclosure => 0
    Item => 1
    Unknown(v) => v
  }
}

///|
/// One row mark passed by value to a `tree_set_row_icon` painter (C: `BKRowIcon`).
///
/// Built fresh for each mark during painting from C's `BKRowIcon` plus
/// `row_icon_item`: all numeric/colour/bool fields are copied `Double`/`Int`/
/// `Bool`/`Rgba` values (floats converted from C `Float` or `0..255` colour
/// bytes), while `item` is a borrowed `TreeItem?` wrapper. Only `part` is a
/// `RowIconPart` value (`Disclosure` or `Item` in kit painting).
///
/// Note: C's `BKRowIcon` also has a `BuiRaster *raster` field (the frame's
/// current draw target raster), which is NOT exposed on this `@kit` struct
/// (nor by `@bui` `RowIcon` accessors). The kit still draws the row label text
/// itself using its normal metrics; your painter only handles the marks.
pub(all) struct RowIcon {
  /// Which mark is being drawn: `RowIconPart::Disclosure` or `RowIconPart::Item`
  /// (never `Unknown` when produced by kit tree painting).
  part : RowIconPart
  /// Icon id the kit would have drawn (non-zero — kit skips the callback for
  /// zero icon ids). For `Disclosure` it is the down/right disclosure triangle
  /// icon; for `Item` it is the item's `icon()`. See `icon_name`.
  icon : Int
  /// Mark centre x in context pixel coordinates (same coordinate space as
  /// `tree_row_rect` and `Node::rect`, including the tree node's x offset —
  /// not `(0, 0)`-relative to the tree node).
  cx : Double
  /// Mark centre y in context pixel coordinates (row vertical centre, already
  /// accounting for header height and vertical scroll).
  cy : Double
  /// Side length in pixels of the square the mark fits in (C `bk_icon_size()`,
  /// scaled by the kit's resolution scale `scale()`).
  size : Double
  /// Row ink colour as straight-alpha `Rgba` (`0..1`, converted from C
  /// `0..255` bytes so values are multiples of `1/255`). Alpha already
  /// includes the mark's opacity factor (`0.8` for disclosure, `1.0` for
  /// item icon, times row ink alpha).
  color : Rgba
  /// Row selection-highlight state matching C's row painter: `tree_selected`
  /// identity when `"selmode" == 0`, or `item.marked()` when `"selmode" != 0`.
  selected : Bool
  /// Tree item the mark belongs to: borrowed handle (`is_owned() == false`,
  /// `free()` returns `false`), `Some` on kit rows. Keep no reference — use
  /// it during the paint callback; afterwards borrowed-box auto-invalidation
  /// keeps later reads safe (`None`/`0` getters once the C item was freed).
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
/// Installs `draw` to paint a `"tree"` node's disclosure and item icon marks
/// instead of the kit's icon set, or restores kit icons with `None`.
///
/// Node kind and return value: only `"tree"` nodes are accepted — the
/// underlying `@bui.tree_set_row_icon` checks `tree`'s type is `"tree"` and
/// its node pointer is non-NULL, returning immediately without registering
/// anything otherwise. Returns `Unit` (`void` in C, no status code).
///
/// When and what `draw` is called with (C `tree_row_mark` / `tree_draw_row`):
/// - Runs synchronously during painting (for example inside `Context::render`
///   or a window draw), once per mark the kit would draw on rows visited in
///   that paint pass (from the current scroll row down to the tree's bottom
///   edge).
/// - `RowIconPart::Disclosure` is offered only on rows with children and
///   carries the expanded/collapsed triangle icon id (`icon` field); never
///   called on leaf rows.
/// - `RowIconPart::Item` is offered only when `item.icon() != 0` and carries
///   that icon id.
/// - The kit still places and draws `label()` itself with unchanged metrics:
///   label position reserves space for the icon when `item.icon() != 0`.
/// - The `RowIcon` handed to `draw` is a fresh value each call. Scalar fields
///   are copies, but `mark.item` is borrowed and only safe to use while that
///   item is alive (use it inside the callback, do not stash handles blindly).
///   `RowIcon` does NOT carry C's `BKRowIcon.raster` frame target pointer.
///
/// Lifetime, replacement and cleanup:
/// - `tree_set_row_icon(tree, Some(cb))` on a tree that already has a callback
///   replaces the previous callback (one active painter per tree).
/// - `@bui` retains the MoonBit closure in a module-global map keyed by the C
///   `BKNode*` address. Passing `None` removes that map entry and resets C to
///   NULL. In addition, `@bui.node_free` now runs pre-free registry cleanup
///   for row-icon painters on every node it frees, so `@kit` `Node::free`
///   (directly on `tree` or on an ancestor) also removes the `@bui` registry
///   entry and releases the closure — explicit `tree_set_row_icon(tree, None)`
///   before free is optional and idempotent, and calling it after `tree.free()`
///   is a harmless no-op (C pointer is gone and `@bui` entry was already
///   cleaned up).
/// - `Node::clear_marks()` also detaches C row-icon painter pointers on a
///   subtree without freeing nodes when you want to keep the tree alive and
///   restore built-in icons.
/// - Inside `draw` only inspect `mark` or draw/record values: never free the
///   tree, free items, or mutate/clear roots or children. C continues reading
///   `it` (`it->label`, `it->values`, `it->icon`) and the tree right after `draw`
///   returns, so mutating them mid-draw causes use-after-free.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let tree = Node::new(NodeKind::Tree).unwrap()
/// let _ = root.add(tree)
/// let folder = TreeItem::new("Folder", icon=icon_id("FILE_FOLDER")).unwrap()
/// let file = TreeItem::new("File", icon=icon_id("FILE_BLANK")).unwrap()
/// folder.add(file)
/// tree_set_roots(tree, [folder])
/// let parts : Array[Int] = []
/// tree_set_row_icon(tree, Some(fn(mark : RowIcon) -> Unit {
///   parts.push(mark.part.to_int())
///   ignore(mark.size > 0.0 && mark.color.a >= 0.0)
/// }))
/// let ctx = Context::new(root)
/// let raster = Raster::new(240, 120).unwrap()
/// let _ = ctx.render(raster, 240, 120, full=true)
/// // Optional explicit unregister while live (freeing tree/ancestor also cleans up).
/// tree_set_row_icon(tree, None)
/// let _ = ctx.free()
/// let _ = root.free()
/// let _ = raster.free()
/// let _ = folder.free()
/// let _ = file.free()
/// ```
///
/// C: `void BK_tree_set_row_icon(BKNode * tree, BKRowIconFn draw, void * user)`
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
