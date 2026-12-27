// Screens and areas (C: BK_area_split/join/dock/swap/close, BKScreenAxis,
// BKDock, BK_AREA_NEW/CLOSE/WINDOW, BK_EV_AREA, "screen"/"area" properties).

///|
/// Axis of the new split edge in `area_split` (`BKScreenAxis`).
///
/// The name describes the orientation of the **new edge**, matching C's "new
/// edge's direction" comment: `Horizontal` creates a horizontal edge so the two
/// areas stack vertically (top and bottom), while `Vertical` creates a vertical
/// edge so the two areas sit side by side (left and right).
pub(all) enum ScreenAxis {
  /// Horizontal new edge (`BK_AXIS_H`, `'h'` = `104`): splits at a fraction of
  /// the height measured up from the bottom, leaving bottom/top areas.
  Horizontal
  /// Vertical new edge (`BK_AXIS_V`, `'v'` = `118`): splits at a fraction of the
  /// width measured from the left, leaving left/right areas.
  Vertical
}

///|
/// Returns the C `BKScreenAxis` character code: `104` (`'h'`) for `Horizontal`,
/// `118` (`'v'`) for `Vertical`.
pub fn ScreenAxis::to_int(self : ScreenAxis) -> Int {
  match self {
    Horizontal => 104
    Vertical => 118
  }
}

///|
/// Decodes a C `BKScreenAxis` code: `118` (`'v'`) returns `Vertical`; any other
/// value (including `104` `'h'`) returns `Horizontal`.
pub fn ScreenAxis::from_int(v : Int) -> ScreenAxis {
  match v {
    118 => Vertical
    _ => Horizontal
  }
}

///|
/// Placement of a docked area relative to a target area in `area_dock`
/// (`BKDock`, codes `0..4`).
pub(all) enum Dock {
  /// Dock in a slot of size `factor` on the left side of `target` (`0`).
  Left
  /// Dock in a slot of size `factor` on the right side of `target` (`1`).
  Right
  /// Dock in a slot of size `factor` on the top side of `target` (`2`).
  Top
  /// Dock in a slot of size `factor` on the bottom side of `target` (`3`).
  Bottom
  /// Dock into `target`'s slot, replacing `target` (`4`); `factor` is still
  /// required to lie strictly between `0` and `1` by the C API check.
  Center
}

///|
/// Returns the `BKDock` integer code: `0` `Left`, `1` `Right`, `2` `Top`,
/// `3` `Bottom`, `4` `Center`.
pub fn Dock::to_int(self : Dock) -> Int {
  match self {
    Left => 0
    Right => 1
    Top => 2
    Bottom => 3
    Center => 4
  }
}

///|
/// Decodes a `BKDock` integer code: `1` `Right`, `2` `Top`, `3` `Bottom`, `4`
/// `Center`; every other value (`0` or out-of-range codes) returns `Left`.
pub fn Dock::from_int(v : Int) -> Dock {
  match v {
    1 => Right
    2 => Top
    3 => Bottom
    4 => Center
    _ => Left
  }
}

///|
/// What happened in an `EventKind::Area` (`BK_EV_AREA`) event, decoded from the
/// event's `b` field (`BK_AREA_*`, codes `1..3`).
///
/// Event routing (delivered through the context host's `emit`, see `Event`):
/// - `New` (`1`, `BK_AREA_NEW`) is sent **on the screen node** once a completed
///   edit creates area(s); `ev.a` is the new area's current child index in the
///   screen. Fill its content for its `"editor"` string here. An area created
///   and closed within the same edit is never announced with `New`.
/// - `Close` (`2`, `BK_AREA_CLOSE`) is sent **on the area node itself** just
///   before it leaves the screen (closed, joined, or docked away); `ev.a` is its
///   child index in the screen at that moment.
/// - `Window` (`3`, `BK_AREA_WINDOW`) is sent **on the area node itself** when
///   the user drags the area out of the window to a new window; `ev.a` is its
///   child index. The host opens a window for it.
///
/// Layout geometry edits finish with a separate `EventKind::Change` (`BK_EV_CHANGE`)
/// event on the screen node, where saving `screen_layout` is appropriate.
pub(all) enum AreaEvent {
  /// New area created by a split or layout restore (`BK_AREA_NEW`, `1`).
  New
  /// Area is about to leave the screen (`BK_AREA_CLOSE`, `2`).
  Close
  /// User dragged area out of the window (`BK_AREA_WINDOW`, `3`).
  Window
  /// Any other `b` value on an `EventKind::Area` event; preserves the code.
  Other(Int)
}

///|
/// Decodes the `b` field of an area event: `1` -> `New`, `2` -> `Close`,
/// `3` -> `Window`, any other integer `v` -> `Other(v)`.
pub fn AreaEvent::from_int(v : Int) -> AreaEvent {
  match v {
    1 => New
    2 => Close
    3 => Window
    other => Other(other)
  }
}

///|
/// Returns the `BK_AREA_*` integer code: `1` for `New`, `2` for `Close`, `3` for
/// `Window`, or the wrapped integer `v` for `Other(v)`.
pub fn AreaEvent::to_int(self : AreaEvent) -> Int {
  match self {
    New => 1
    Close => 2
    Window => 3
    Other(v) => v
  }
}

///|
/// Decoded payload of an `EventKind::Area` (`BK_EV_AREA`) event, produced by
/// `area_info(ev)` or `ev.area_info()` from the event's numeric `a` and `b`
/// fields. Both fields are converted with `.to_int()`.
pub(all) struct AreaInfo {
  /// The area's child index in its `"screen"` node (`ev.a.to_int()`). For `New`
  /// this indexes the new area among `screen`'s children; for `Close` and
  /// `Window` it is the index reported when the event was emitted (indices of
  /// other areas can shift afterwards).
  index : Int
  /// What happened to the area, decoded from `ev.b.to_int()` (`AreaEvent`).
  event : AreaEvent
}

///|
/// Splits `area` in its parent `"screen"` into two areas and returns a
/// **borrowed** handle to the newly created area node (`Node?`).
///
/// Geometry and `factor` (verified in `screen_edit.c` / `screen_geometry.c`):
/// - `factor` defaults to `0.5` and **must satisfy `0.0 < factor < 1.0`**
///   strictly. Values `<= 0.0`, `>= 1.0` or `NaN` return `None` (they are not
///   clamped at the API boundary). C also clamps the internal split position
///   away from the edges to respect minimum area sizes.
/// - `ScreenAxis::Horizontal` (`BK_AXIS_H`, `'h'`) creates a horizontal edge at
///   `factor` of the height measured **up from the bottom**: areas stack top and
///   bottom. The returned new area is the **top** part when `factor > 0.5` and
///   the **bottom** part when `factor <= 0.5`; `area` is resized to the other
///   part (so the returned area is the smaller side except at ties).
/// - `ScreenAxis::Vertical` (`BK_AXIS_V`, `'v'`) creates a vertical edge at
///   `factor` of the width measured **from the left**: areas sit left and right.
///   The returned new area is the **right** part when `factor > 0.5` and the
///   **left** part when `factor <= 0.5`; `area` keeps the other part.
///
/// Return value and lifetime:
/// - The returned `Node` wraps a borrowed C pointer (`owned = false`, underlying
///   box borrowed): `free()` on it returns `false` and does nothing. Do not use
///   the handle after the area is closed, joined, docked away or its screen is
///   freed; `screen.child(i)` re-fetches current children by index.
/// - Returns `None` when `area` is not a placed area inside a `"screen"` node
///   (standalone unplaced `"area"` nodes cannot be split by `area_split`), when
///   `factor` is outside `(0, 1)`, when the area is too small in the split
///   direction (`width` for `Vertical`, `height` for `Horizontal`), or when a
///   `BK_AREA_NEW` handler closed the new area during creation.
/// - The new area copies `area`'s `"editor"` string (`BK_AREA_NEW` notifies the
///   host to fill its content). Before the edit finishes, C sends `EventKind::Area`
///   with `AreaEvent::New` on the screen (unless closed in the same edit), then
///   `EventKind::Change` on the screen.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let screen = Node::new(NodeKind::Screen).unwrap()
/// screen.geom_set_manager(GeomManager::Pack)
/// screen.geom_set("fill", 1.0)
/// screen.geom_set("expand", 1.0)
/// let _ = root.add(screen)
/// match new_area_node("3dview") {
///   Some(area) => {
///     if screen.add(area) {
///       let ctx = Context::new(root)
///       match area_split(area, ScreenAxis::Vertical, factor=0.5) {
///         Some(other) => {
///           let _ = area_swap(area, other)
///           ignore(screen.child_count())
///         }
///         None => ()
///       }
///       let _ = ctx.free()
///     }
///   }
///   None => ()
/// }
/// let _ = root.free()
/// ()
/// ```
///
/// C: `BKNode * BK_area_split(BKNode * area, BKScreenAxis axis, float factor)`
pub fn area_split(area : Node, axis : ScreenAxis, factor? : Double) -> Node? {
  let f = factor.unwrap_or(0.5)
  match @bui.area_split(area.inner, axis.to_int(), Float::from_double(f)) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// Joins neighboring areas `gone` into `keep` along their shared edge, closing
/// `gone` and expanding `keep` (trimming overhanging edges where needed).
/// Returns `true` on success (`1` from C) or `false` (`0`) when:
/// - `keep` or `gone` is not a placed area in the same `"screen"` node;
/// - `keep == gone` or they do not share an edge within the kit's join
///   tolerance (`area_getorientation` returns `SCREEN_DIR_NONE`).
///
/// On success `gone` is removed from the screen: `screen_area_free` sends
/// `AreaEvent::Close` on `gone` before detaching it and frees its C node
/// (`BK_node_free`, which also invalidates owned MoonBit node boxes through
/// `bref` because kit area nodes have no C-level `ref` owner). Treat `gone` and
/// any borrowed handle to it as **invalid after `area_join` returns `true`**;
/// only `keep` survives. Temporary trim areas that survive the join are
/// reported with `AreaEvent::New` before the closing `EventKind::Change`; areas
/// made and closed within the same edit are never announced as `New`.
///
/// C: `int BK_area_join(BKNode * keep, BKNode * gone)`
pub fn area_join(keep : Node, gone : Node) -> Bool {
  @bui.area_join(keep.inner, gone.inner) != 0
}

///|
/// Moves source area `area` to a dock position relative to `target` in the same
/// `"screen"` (`area_docking_apply` in `screen_edit.c`).
///
/// - `at` of `Dock::Left`, `Right`, `Top` or `Bottom` splits `target` to make a
///   slot of fraction `factor` on that side and moves `area` into that slot
///   (joining an adjacent slot into `area`, or swapping `area` into the slot
///   and closing the displaced slot node). `Dock::Center` does not split
///   `target`: it replaces/merges `target`'s slot with `area` (via join for
///   aligned neighbors, or position swap plus close otherwise) and closes
///   `target`'s old node.
/// - `factor` defaults to `0.5` and **must be strictly between `0.0` and `1.0`**
///   (even for `Dock::Center`, where C still checks `0 < factor < 1`). Invalid
///   factors or a failed target split return `false`.
/// - Returns `false` without moving when `area` or `target` is not placed in a
///   screen, when they belong to different screens, or when `area == target`.
/// - Lifetime: the source `area` handle always remains the live area after a
///   successful dock. The `target` node (or the absorbed half from splitting
///   `target`) **is closed and may be freed during the merge**, depending on
///   `factor` and edge alignment, so do not reuse `target` afterwards;
///   re-fetch areas with `screen.child(i)` / `screen.child_count()`.
/// - Previously announced closed area nodes emit `AreaEvent::Close` on
///   themselves; nodes created and closed within this single edit emit
///   neither `New` nor `Close`. Any newly created areas that survive emit
///   `AreaEvent::New`, followed by `EventKind::Change` on the screen.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let screen = Node::new(NodeKind::Screen).unwrap()
/// screen.geom_set_manager(GeomManager::Pack)
/// screen.geom_set("fill", 1.0)
/// screen.geom_set("expand", 1.0)
/// let _ = root.add(screen)
/// match new_area_node("editor") {
///   Some(area) => {
///     let _ = screen.add(area)
///     match area_split(area, ScreenAxis::Horizontal, factor=0.5) {
///       Some(other) => {
///         let ok = area_dock(other, area, Dock::Right, factor=0.4)
///         ignore(ok)
///         ignore(screen.child_count())
///       }
///       None => ()
///     }
///   }
///   None => ()
/// }
/// let _ = root.free()
/// ()
/// ```
///
/// C: `int BK_area_dock(BKNode * area, BKNode * target, BKDock where, float factor)`
pub fn area_dock(
  area : Node,
  target : Node,
  at : Dock,
  factor? : Double
) -> Bool {
  let f = factor.unwrap_or(0.5)
  @bui.area_dock(area.inner, target.inner, at.to_int(), Float::from_double(f)) != 0
}

///|
/// Swaps the screen positions (rectangles and vertices) of two placed areas `a`
/// and `b` in the same `"screen"` node. Each area node keeps its own identity,
/// `"editor"` property and child content — the nodes move to each other's
/// rectangles (`area_swapspace` swaps their vertices and rectangles).
///
/// Neither area is closed and both handles stay valid afterwards. `a` and `b`
/// do **not** have to be adjacent. Returns `false` (`0` in C) without changing
/// anything when either is not a placed area on a screen, when they are on
/// different screens, or when `a == b`; otherwise returns `true` and triggers
/// relayout plus an `EventKind::Change` on the screen (and `AreaEvent::New` for
/// any still-unannounced new areas on the screen).
///
/// C: `int BK_area_swap(BKNode * a, BKNode * b)`
pub fn area_swap(a : Node, b : Node) -> Bool {
  @bui.area_swap(a.inner, b.inner) != 0
}

///|
/// Closes `area` on its `"screen"` by joining its best-aligned edge-sharing
/// neighbor into its place (`screen_area_close`). Returns `true` (`1` in C) on
/// success, or `false` (`0`) when `area` is not a placed area on a screen (or is
/// already closing), or when **no edge-sharing neighbor exists to absorb it**
/// (for example closing the last remaining area on a screen returns `false`).
///
/// On success:
/// - `EventKind::Area` with `AreaEvent::Close` is emitted **on `area` itself**
///   synchronously before unlinking (`ev.a` = its current child index in the
///   screen), unless the area was created and closed within one edit before
///   hosts were told of it (`new_pending`).
/// - `area` is detached and its C `BKNode` is freed by `screen_area_free`
///   (`BK_node_free`), which also invalidates an owned `Node` box's C pointer
///   via `bref`. Do not use `area` (or any borrowed handle to it) afterwards;
///   calling `area.free()` afterwards is safe and returns `false`.
/// - The screen relayouts and emits `EventKind::Change` on the screen node (or
///   is handled by the enclosing close if called from inside a close handler).
///
/// C: `int BK_area_close(BKNode * area)`
pub fn area_close(area : Node) -> Bool {
  @bui.area_close(area.inner) != 0
}

///|
/// Decodes an `Event` into `Some(AreaInfo)` when `ev.kind` is `EventKind::Area`
/// (`BK_EV_AREA`), or returns `None` for every other event kind.
///
/// `index` is `ev.a.to_int()` (area child index in the screen at emission time)
/// and `event` is `AreaEvent::from_int(ev.b.to_int())` (`New`, `Close`,
/// `Window`, or `Other(v)`). Pure decoder: it reads only the `Event` value and
/// does not touch the C tree, so it is also valid during the `AreaEvent::Close`
/// callback while `ev.node` is still alive. Remember `New` events are emitted
/// on the screen node while `Close` and `Window` are emitted on the area node
/// itself (`ev.node` differs accordingly).
pub fn area_info(ev : Event) -> AreaInfo? {
  match ev.kind {
    EventKind::Area =>
      Some({ index: ev.a.to_int(), event: AreaEvent::from_int(ev.b.to_int()) })
    _ => None
  }
}

///|
/// Method form of `area_info(self)`: returns `Some(AreaInfo)` for an
/// `EventKind::Area` event and `None` for other event kinds. Identical result
/// to the free function `area_info(ev)` on the same `Event`.
pub fn Event::area_info(self : Event) -> AreaInfo? {
  area_info(self)
}

///|
/// Creates an **owned** standalone `"area"` node (`NodeKind::Area`, so
/// `area.free()` frees it unless ownership already ended via tree teardown)
/// and sets its `"editor"` string property to `editor`. Returns `None` only
/// when `Node::new(NodeKind::Area)` fails to allocate the node.
///
/// What `"editor"` and `"area"` mean here (`BUI_kit.h` and `screen_node.c`):
/// - `editor` is an arbitrary host tag string (e.g. `"3dview"`, `"console"`,
///   `""` for none) identifying which editor this area should show. The kit
///   stores it as the area's `"editor"` text property and copies it into areas
///   created by `area_split`; the host reads it in `AreaEvent::New` handlers to
///   build editor content/regions — C does not instantiate editor contents
///   from this name by itself.
/// - `"area"` children hold regions (`"areaheader"`, `"sidebar"`, or nodes with
///   `"region"` property) plus at most one main view child (`area_accept`);
///   an area also works standalone outside a `"screen"`, though `"full"`
///   maximize/focus state and `area_split`/`area_*` C APIs require placement on
///   a `"screen"`.
///
/// **Screen child acceptance rule** (`screen_accept`): `screen.add(area)`
/// accepts only `"area"` nodes, and accepts a fresh unplaced `new_area_node`
/// (`v1 == NULL`) **only when the screen has zero children**. Once a first area
/// exists, `screen_accept` accepts only areas the screen already placed
/// (`AREA(child)->v1 != NULL`), so `screen.add(new_area_node(...))` as a second
/// area returns `false` — additional areas must come from `area_split`,
/// `area_dock` or `set_screen_layout` (handled via `AreaEvent::New`). Also,
/// `screen.remove(area)` detaches and clears an area's vertices (its slot is
/// given to a neighbor), after which `screen.add` rejects it past the first.
pub fn new_area_node(editor : String) -> Node? {
  match Node::new(NodeKind::Area) {
    Some(area) => {
      let _ = area.set_str("editor", editor)
      Some(area)
    }
    None => None
  }
}

///|
/// Returns `Some(json)` with the screen's saved `"layout"` property string, or
/// `None` if `screen` is not a `"screen"` node (or `get_str` returns NULL).
///
/// The string is a self-contained JSON document produced by `screen_layout_get`
/// (`screen_layout.c`): `{"bui_screen": 1, "size": [w, h], "verts": [...],
/// "areas": [...]}`, containing screen vertex coordinates at the current
/// screen pixel size (y-up screen space, scaled to the screen's then-current
/// size when restored), each area's vertex indices `v`, serial `id`, `editor`
/// string and region records (`region`, `side`, `size`, `hidden`). Area `id` is
/// informational on restore — restored areas keep their own node/serial
/// identity and match by child order. Call `screen_layout` after layout/edits
/// settle (e.g. from an `EventKind::Change` handler on the screen) to persist a
/// user's layout and restore it later with `set_screen_layout`.
pub fn screen_layout(screen : Node) -> String? {
  screen.get_str("layout")
}

///|
/// Restores a JSON `"layout"` string on a `"screen"` node via
/// `screen.set_str("layout", layout)`. Returns `true` when the layout was
/// accepted and applied, or `false` when `screen` is not a `"screen"` node
/// (property setter rejects key), `layout` is invalid JSON, `"bui_screen"` is
/// not `1`, `layout_valid` rejects the vertex/area table, or the vertex
/// pointer array allocation fails (checked **before** mutating the screen).
///
/// How restore maps onto existing areas (`screen_layout.c` lines 385–453):
/// - Exits maximized/focus area state first so hidden areas/regions return.
/// - Existing child areas **in child order** take the saved area slots
///   (`i < nareas`): extra existing areas beyond the saved count are closed
///   (`screen_area_free` — emits `AreaEvent::Close` and frees their C nodes, so
///   old `Node` handles to closed extra areas become invalid), and missing
///   areas are created as new `"area"` nodes (`new_pending = true`).
/// - Each reused/new area gets its saved vertex corners, `"editor"` text (when
///   present as a JSON string in the entry) and saved region records. Saved
///   vertex coordinates are scaled from the saved screen size to the current
///   screen size at layout (`screen_geom_vertices_scale`).
/// - Finishes with `screen_changed`: relayout + invalidate, `AreaEvent::New`
///   (`AreaEvent::New` via `area_info`) for each newly created area (so the host
///   fills their content for `editor`), then `EventKind::Change`.
/// - Returns `Bool` (`true` iff `screen.set_str` returned `true`). Best called
///   after the screen is attached to its context (or after initial areas exist)
///   and on the UI thread.
pub fn set_screen_layout(screen : Node, layout : String) -> Bool {
  screen.set_str("layout", layout)
}
