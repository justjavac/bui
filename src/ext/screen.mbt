// `@ext` screens and areas: re-exports the kit screen/area types and adds a
// small `Screen` wrapper around a `"screen"` node.

/// Re-exports the `@kit` screen and docking types used by the `@ext` screen APIs (`@kit` types unchanged).
///
/// - `ScreenAxis` (`BKScreenAxis`): direction of the **new divider edge** in `area_split`/`Screen::split`.
///   - `ScreenAxis::Horizontal` (`'h'`, code `104`): horizontal divider edge separating bottom and top sub-areas; `factor` is measured up from the bottom.
///   - `ScreenAxis::Vertical` (`'v'`, code `118`): vertical divider edge separating left and right sub-areas; `factor` is measured rightward from the left.
///
///   Note: this matches the C implementation (`BUI_kit.h` "the new edge's direction" and `screen_geometry.c`).
///   The older doc comments on `@kit.ScreenAxis` itself describe `Horizontal`/`Vertical` swapped -- trust the behavior above.
/// - `Dock` (`BKDock`): where `area_dock` places `area` relative to `target` -- `Left` (`0`), `Right` (`1`), `Top` (`2`), `Bottom` (`3`)
///   dock beside `target` taking `factor` of its extent on that side; `Center` (`4`) docks into `target`'s place (replacing `target`).
/// - `AreaEvent` (`BK_AREA_*`): what an `EventKind::Area` event reports (`ev.b`) -- `New` (`1`, a new area was made by a split or layout restore; fill it for its `"editor"`),
///   `Close` (`2`, the area is leaving/closed -- detach or free its content), `Window` (`3`, user dragged the area out of the window -- open/move its content into a window),
///   `Other(Int)` (any other raw `b` value). Convert with `AreaEvent::to_int` / `AreaEvent::from_int`.
/// - `AreaInfo`: decoded `Area` event payload with fields `index : Int` (the area's child index in the screen reported by `ev.a`) and `event : AreaEvent` (`ev.b`).
pub using @kit {type ScreenAxis, type Dock, type AreaEvent, type AreaInfo}

///|
/// Splits `area` into two areas along a new divider edge (`axis`) at `factor` and returns the new area node.
///
/// Forwards to `@kit.area_split` (`BK_area_split`). `factor` (default `0.5`) is a fraction of `area`'s size and
/// must satisfy `0.0 < factor < 1.0` (otherwise returns `None`):
/// - `ScreenAxis::Horizontal` (`'h'`): creates a horizontal divider at `factor` of the height up from the bottom,
///   producing bottom and top sub-areas. Returns the top new area when `factor > 0.5`, otherwise the bottom new area
///   (`area` keeps the complementary side).
/// - `ScreenAxis::Vertical` (`'v'`): creates a vertical divider at `factor` of the width from the left, producing
///   left and right sub-areas. Returns the right new area when `factor > 0.5`, otherwise the left new area.
///
/// Requirements and return value:
/// - `area` must be an `"area"` node that already belongs to a `"screen"` tree (and normally laid out by a render
///   first so the screen has non-zero geometry).
/// - Returns `None` when `factor` is outside `(0, 1)`, `area` is not on a screen, the area is too small for kit's
///   minimum area width/header height on both sides, or a `BK_AREA_NEW` (`EventKind::Area`) handler closed the new area immediately.
/// - Ownership: the returned node is **borrowed** (owned by the screen -- never call `.free()` on it directly). Close it via
///   `area_close`/`area_join` or free the owning `Screen`/`root`.
/// - Events: emits an `Area` event with `AreaEvent::New` (`ev.a` = new child's index) plus a layout `Change` notification once the edit completes.
pub fn area_split(
  area : @kit.Node,
  axis : @kit.ScreenAxis,
  factor? : Double
) -> @kit.Node? {
  @kit.area_split(area, axis, factor?=factor)
}

///|
/// Joins neighbor `gone` into `keep` on the same screen, merging their rectangles.
///
/// Forwards to `@kit.area_join` (`BK_area_join`). Both nodes must be distinct `"area"` nodes on the same live `"screen"`
/// and adjacent along a shared edge (`keep != gone`). `gone` is removed and closed (its C area node is freed unless held by
/// the host, and `AreaEvent::Close` is reported), then `keep` takes over the combined space and a layout `Change` notifier fires.
///
/// Returns `true` when joined, or `false` when they are not neighbors on the same screen, are the same node, or either handle is invalid.
/// Do not use `gone` (or call `gone.free()` expecting work -- it safely returns `false`) after a successful join.
pub fn area_join(keep : @kit.Node, gone : @kit.Node) -> Bool {
  @kit.area_join(keep, gone)
}

///|
/// Moves `area` to dock beside `target` (or into its place for `Dock::Center`) on the same screen.
///
/// Forwards to `@kit.area_dock` (`BK_area_dock`). Both `area` and `target` must belong to the same `"screen"` and be distinct
/// (`area != target`), and `factor` (default `0.5`) must be strictly inside `(0, 1)` -- C validates `factor` even for `Dock::Center`.
/// - `Dock::Left` / `Right` / `Top` / `Bottom`: splits `target` so the docked area occupies `factor` of `target` on that side (`0.5` = half).
/// - `Dock::Center`: moves `area` into `target`'s place, replacing/closing `target` (`factor` is validated but does not size it).
///
/// Returns `true` on success, `false` if `area` or `target` is not on the same screen, `area == target`, `factor` is outside `(0, 1)`,
/// or the target is too small to split. Fires area `New`/`Close` events and a `Change` layout notifier as areas are rearranged.
/// Removed area nodes become dead handles (safe no-ops on later calls); surviving area nodes remain owned by the screen.
pub fn area_dock(
  area : @kit.Node,
  target : @kit.Node,
  at : @kit.Dock,
  factor? : Double
) -> Bool {
  @kit.area_dock(area, target, at, factor?=factor)
}

///|
/// Swaps the positions (rectangles) of two distinct areas `a` and `b` on the same screen.
///
/// Forwards to `@kit.area_swap` (`BK_area_swap`). The two `@kit.Node` area nodes stay alive and keep their identity -- only their
/// screen geometry (`v1..v4` corners) is exchanged -- and a `Change` layout notifier fires so callers can save `screen_layout`.
///
/// Returns `false` when `a == b`, either is not an area on a screen, they belong to different screens, or either handle is invalid.
pub fn area_swap(a : @kit.Node, b : @kit.Node) -> Bool {
  @kit.area_swap(a, b)
}

///|
/// Closes an area on a screen so a neighboring area takes over its space.
///
/// Forwards to `@kit.area_close` (`BK_area_close`). Picks the neighbor sharing the largest edge ratio with `area` and joins
/// `area` into it. Returns `true` on success (`area` is closed and removed from the screen; do not reuse its handle), or `false`
/// when `area` is not on a live screen, has no adjacent neighbor to take its place (such as the only remaining area on a screen),
/// or the handle is already dead. A layout `Change` notifier fires on success.
pub fn area_close(area : @kit.Node) -> Bool {
  @kit.area_close(area)
}

///|
/// Creates a standalone kit `"area"` node whose `"editor"` property is `editor`.
///
/// `editor` identifies what the host should display inside the area (for example an editor kind such as `"3dview"` or an app/`@ui`
/// component id; `""` means none). It is stored as the node's `"editor"` string property (mirrored in `n->text`), readable via
/// `area.get_str("editor")` and preserved in saved `screen_layout` JSON.
///
/// Returns `Some(node)` on success or `None` only if the underlying `"area"` node could not be allocated. The returned handle is
/// **owned** by the caller until attached to a `"screen"` node with `screen_node.add(area)`; after that the tree/parent owns the C node
/// and freeing the screen or calling `area.free()` releases it (`Node::free` is safe and returns `false` once already freed).
/// New areas produced by `area_split` or layout restore copy/produce their own `"editor"` values and do not call this helper for you.
pub fn new_area_node(editor : String) -> @kit.Node? {
  @kit.new_area_node(editor)
}

///|
/// Decodes the area payload of a kit `Area` event into `AreaInfo`.
///
/// Returns `Some(info)` only when `ev.kind == @kit.EventKind::Area`, with `info.index = ev.a.to_int()` (the area's child index in the
/// screen reported by the event) and `info.event = AreaEvent::from_int(ev.b.to_int())` (`New` for `1`, `Close` for `2`, `Window` for `3`,
/// `Other(v)` for other codes). Returns `None` for every other `EventKind`.
///
/// Typical flow: listen to `Area` and `Change` events via a `@kit.Host` `emit` callback (or `set_screen_layout`/screen host setup) --
/// on `AreaEvent::New` populate the area (for instance by child index via `screen.child(area_info(ev).index)` or from `ev.node` when the
/// event is delivered on the area itself), on `Close` drop your content reference, and on `Change` persist `screen_layout(screen)`.
/// Pure value conversion: borrows `ev` and frees nothing.
pub fn area_info(ev : @kit.Event) -> @kit.AreaInfo? {
  ev.area_info()
}

///|
/// Reads the `"layout"` property of a kit `"screen"` node as a JSON string for saving.
///
/// On a live `"screen"` node returns `Some(json)` -- an opaque layout snapshot such as
/// `{"bui_screen": 1, "size": [w, h], "verts": [[x, y], ...], "areas": [{"v": [...], "id": ..., "editor": "...", "full": ..., "regions": [...]}, ...]}`
/// (vertices are screen pixels with y up at the saved size). Pass the string back unchanged to `set_screen_layout` rather than editing it by hand.
/// Returns `Some("")` when called on a live non-`"screen"` node (kit's generic `get_str` fallback) and `None` only when `screen` is a dead/freed handle.
pub fn screen_layout(screen : @kit.Node) -> String? {
  @kit.screen_layout(screen)
}

///|
/// Applies a saved layout string `layout` to a kit `"screen"` node (`screen.set_str("layout", layout)`).
///
/// Validates that `layout` parses as JSON with `"bui_screen": 1` and valid `"verts"`/`"areas"` arrays. Returns `false` -- leaving the screen
/// untouched -- on a non-`"screen"` node, invalid or malformed JSON, or a dead/freed node. Returns `true` once restored.
///
/// Restoration reconciles the screen's child area nodes against the saved area count (`screen_layout.c`): existing child area nodes in
/// child order up to that count are **reused** (their `"editor"` string is overwritten from the saved `"editor"`), extra existing children
/// are closed/freed, and any additional needed areas are created as screen-owned `"area"` nodes (`AreaEvent::New` is emitted so the host
/// fills them). Region records and maximized/fullscreen states are restored, and vertices scale from the saved `"size"` to the current
/// screen size at the next layout/render pass. A `Change` notifier fires so hosts save the settled layout again after handling `New`.
pub fn set_screen_layout(screen : @kit.Node, layout : String) -> Bool {
  @kit.set_screen_layout(screen, layout)
}

///|
/// Thin wrapper owning a kit `"screen"` node -- a docking tree of resizable, splittable `"area"` areas.
///
/// `Screen` is a desktop docking workspace container (not a monitor or a `Window`). Typical setup: create with `Screen::new`, place
/// `node()` into a layout tree (for example with `Pack` geometry and `fill`/`expand`), add an initial area from `new_area_node` with
/// `screen_node.add(area)`, and render with a `@kit.Context` (or window context) so the screen gets geometry before `split`.
/// Create and use on the main/UI thread of the kit context; `free()` releases the node and all its areas.
///
/// Example:
/// ```mbt nocheck
/// let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
/// let s = Screen::new()
/// let sn = s.node()
/// sn.geom_set_manager(@kit.GeomManager::Pack)
/// sn.geom_set("fill", 1.0)
/// sn.geom_set("expand", 1.0)
/// let _ = root.add(sn)
/// let first = new_area_node("main").unwrap()
/// first.geom_set_manager(@kit.GeomManager::Pack)
/// first.geom_set("fill", 1.0)
/// first.geom_set("expand", 1.0)
/// let _ = sn.add(first)
/// let ctx = @kit.Context::new(root)
/// let raster = @kit.Raster::new(400, 300).unwrap()
/// let _ = ctx.render(raster, 400, 300, full=true)
/// match s.split(first, @kit.ScreenAxis::Vertical, factor=0.6) {
///   Some(second) => {
///     let _ = area_dock(second, first, @kit.Dock::Bottom, factor=0.3)
///     let _ = area_swap(first, second)
///     ()
///   }
///   None => ()
/// }
/// match s.layout() {
///   Some(layout) => {
///     let _ = s.set_layout(layout)
///     ()
///   }
///   None => ()
/// }
/// let _ = ctx.render(raster, 400, 300)
/// let _ = ctx.free()
/// let _ = s.free()
/// let _ = root.free()
/// let _ = raster.free()
/// ()
/// ```
pub struct Screen {
  priv node : @kit.Node
}

///|
/// Creates a new owned kit `"screen"` node wrapper with zero areas initially.
///
/// Call `new_area_node` and add at least one area to `node()` (via `node().add(area)`) before splitting or docking. The caller
/// owns the returned `Screen`; release it with `free()` (or free an owning parent node in its tree after detaching/freeing context).
pub fn Screen::new() -> Screen {
  { node: @kit.Node::new(@kit.NodeKind::Screen).unwrap() }
}

///|
/// Returns the underlying kit `"screen"` node handle (for attaching to a parent tree or passing to `area_*` functions).
///
/// Borrows the node reference for inspection/tree-building -- do not call `.free()` on the returned `@kit.Node` separately from this
/// `Screen`; use `Screen::free()` to dispose the wrapper and node together. Adding it with `parent.add(node())` links it under `parent`
/// without transferring `Screen` wrapper ownership away.
pub fn Screen::node(self : Screen) -> @kit.Node {
  self.node
}

///|
/// Returns this screen's saved layout JSON string (equivalent to `screen_layout(self.node)`).
///
/// `Some(json)` on a live screen (ready to persist and pass back to `set_layout`), `Some("")` only if the underlying node were not a
/// screen, and `None` after the screen node has been freed. Does not mutate or render anything.
pub fn Screen::layout(self : Screen) -> String? {
  @kit.screen_layout(self.node)
}

///|
/// Restores a layout JSON string `layout` on this screen (equivalent to `set_screen_layout(self.node, layout)`).
///
/// Returns `true` when `layout` is valid screen JSON and was applied; `false` on malformed/foreign layout strings or a freed screen.
/// See `set_screen_layout` for how child area nodes are reused, closed or newly created (emitting `AreaEvent::New` and `Change` events).
pub fn Screen::set_layout(self : Screen, layout : String) -> Bool {
  @kit.set_screen_layout(self.node, layout)
}

///|
/// Splits `area` at `factor` along `axis` and returns the new area node (still owned by the screen).
///
/// Equivalent to `area_split(area, axis, factor?)`. `area` should be a child `"area"` of this screen; note the method simply forwards
/// `area` to `@kit.area_split`, which resolves `area`'s own enclosing screen rather than checking `self.node()` explicitly.
/// Returns `None` on invalid `factor` (must be `0.0 < factor < 1.0`), unsplitable/too-small area, or immediate close by a `New` handler.
/// The returned handle is borrowed from the screen -- never call `.free()` on it; use `area_close`/`area_join` to remove it.
pub fn Screen::split(
  self : Screen,
  area : @kit.Node,
  axis : @kit.ScreenAxis,
  factor? : Double
) -> @kit.Node? {
  @kit.area_split(area, axis, factor?=factor)
}

///|
/// Frees the underlying `"screen"` node and its whole subtree of areas.
///
/// Returns `true` when this call actually freed an owned live node, or `false` when it was already freed (by an earlier `free()` call
/// or by freeing an ancestor node in its layout tree). Safe to call more than once -- later calls are no-ops returning `false`.
/// Contexts rendering this screen should be freed first (`Context::free`), or rendered no longer referencing this screen.
pub fn Screen::free(self : Screen) -> Bool {
  self.node.free()
}
