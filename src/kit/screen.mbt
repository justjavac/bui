// Screens and areas (C: BK_area_split/join/dock/swap/close, BKScreenAxis,
// BKDock, BK_AREA_NEW/CLOSE/WINDOW, BK_EV_AREA, "screen"/"area" properties).

///|
/// The direction of the new edge in `area_split` (C: `BKScreenAxis`).
pub(all) enum ScreenAxis {
  /// A vertical edge: the areas sit left and right (`BK_AXIS_H`, 'h').
  Horizontal
  /// A horizontal edge: the areas sit bottom and top (`BK_AXIS_V`, 'v').
  Vertical
}

///|
/// C axis code (`104` = `"h"` horizontal split, `118` = `"v"` vertical split).
pub fn ScreenAxis::to_int(self : ScreenAxis) -> Int {
  match self {
    Horizontal => 104
    Vertical => 118
  }
}

///|
/// Decodes a `BKScreenAxis` code (`118` Vertical, else Horizontal).
pub fn ScreenAxis::from_int(v : Int) -> ScreenAxis {
  match v {
    118 => Vertical
    _ => Horizontal
  }
}

///|
/// Where `area_dock` puts an area relative to its target (C: `BKDock`).
pub(all) enum Dock {
  /// Dock on the left side of the target area (`0`).
  Left
  /// Dock on the right side of the target area (`1`).
  Right
  /// Dock on the top side of the target area (`2`).
  Top
  /// Dock on the bottom side of the target area (`3`).
  Bottom
  /// Dock into the target area, replacing its center (`4`).
  Center
}

///|
/// Returns the C `BKDock` integer (`0` left, `1` right, `2` top, `3` bottom, `4` center).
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
/// Decodes a `BKDock` integer (`1..4` map to Right/Top/Bottom/Center; else `Left`).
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
/// What an `EventKind::Area` event reports (`b` of the event; C: `BK_AREA_*`).
pub(all) enum AreaEvent {
  /// A new area was made by a split: fill it for its `"editor"` (`BK_AREA_NEW`).
  New
  /// The area is about to leave the screen (`BK_AREA_CLOSE`).
  Close
  /// The user dragged the area out of the window (`BK_AREA_WINDOW`).
  Window
  /// Other `b` value reported on an `EventKind::Area` event.
  Other(Int)
}

///|
/// Decodes event field `b` (`1` New, `2` Close, `3` Window; other values `Other(v)`).
pub fn AreaEvent::from_int(v : Int) -> AreaEvent {
  match v {
    1 => New
    2 => Close
    3 => Window
    other => Other(other)
  }
}

///|
/// Returns the `BK_AREA_*` integer (`1..3`, or `v` for `Other(v)`).
pub fn AreaEvent::to_int(self : AreaEvent) -> Int {
  match self {
    New => 1
    Close => 2
    Window => 3
    Other(v) => v
  }
}

///|
/// Decoded payload of an `EventKind::Area` event: the area's child index in
/// the screen and what happened (`a` and `b` of the event).
pub(all) struct AreaInfo {
  /// The area's child index in the screen.
  index : Int
  /// What happened to it.
  event : AreaEvent
}

///|
/// C: `BKNode * BK_area_split(BKNode * area, BKScreenAxis axis, float factor)`
///
/// Splits `area` at `factor` (0..1, from the left or bottom): the new area
/// (the side past 0.5, borrowed from the screen) or `None` when the area is
/// too small or a `BK_AREA_NEW` handler closed it right away.
pub fn area_split(area : Node, axis : ScreenAxis, factor? : Double) -> Node? {
  let f = factor.unwrap_or(0.5)
  match @bui.area_split(area.inner, axis.to_int(), Float::from_double(f)) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// C: `int BK_area_join(BKNode * keep, BKNode * gone)`
///
/// Joins `gone` into `keep` (neighbors along an edge); `false` when they are
/// not neighbors.
pub fn area_join(keep : Node, gone : Node) -> Bool {
  @bui.area_join(keep.inner, gone.inner) != 0
}

///|
/// C: `int BK_area_dock(BKNode * area, BKNode * target, BKDock where, float factor)`
///
/// Moves `area` beside `target` (taking `factor` of it) or into its place
/// (`Dock::Center`).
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
/// C: `int BK_area_swap(BKNode * a, BKNode * b)`
pub fn area_swap(a : Node, b : Node) -> Bool {
  @bui.area_swap(a.inner, b.inner) != 0
}

///|
/// C: `int BK_area_close(BKNode * area)`
///
/// Closes `area`; `false` when it has no neighbor to take its place.
pub fn area_close(area : Node) -> Bool {
  @bui.area_close(area.inner) != 0
}

///|
/// The decoded area payload of an event (only for `EventKind::Area`).
pub fn area_info(ev : Event) -> AreaInfo? {
  match ev.kind {
    EventKind::Area =>
      Some({ index: ev.a.to_int(), event: AreaEvent::from_int(ev.b.to_int()) })
    _ => None
  }
}

///|
/// The decoded area payload (`EventKind::Area` events).
pub fn Event::area_info(self : Event) -> AreaInfo? {
  area_info(self)
}

///|
/// Creates an `"area"` node for a screen, showing `editor` (`""` for none:
/// new areas copy their editor to the host's `BK_AREA_NEW` handler).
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
/// The screen's `"layout"` string (the arrangement of its areas, to save).
pub fn screen_layout(screen : Node) -> String? {
  screen.get_str("layout")
}

///|
/// Restores a saved `"layout"` on a screen (set it after the areas exist: it
/// applies to them in child order).
pub fn set_screen_layout(screen : Node, layout : String) -> Bool {
  screen.set_str("layout", layout)
}
