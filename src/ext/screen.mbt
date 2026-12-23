// `@ext` screens and areas: re-exports the kit screen/area types and adds a
// small `Screen` wrapper around a `"screen"` node.

/// Re-exports the kit screen and docking area types used by the `@ext` screen APIs.
pub using @kit {type ScreenAxis, type Dock, type AreaEvent, type AreaInfo}

///|
/// Splits `area` at `factor` (0..1); returns the new area or `None`.
pub fn area_split(
  area : @kit.Node,
  axis : @kit.ScreenAxis,
  factor? : Double
) -> @kit.Node? {
  @kit.area_split(area, axis, factor?=factor)
}

///|
/// Joins `gone` into its neighbour `keep`.
pub fn area_join(keep : @kit.Node, gone : @kit.Node) -> Bool {
  @kit.area_join(keep, gone)
}

///|
/// Moves `area` beside `target` (`Dock::Center` moves it into the place).
pub fn area_dock(
  area : @kit.Node,
  target : @kit.Node,
  at : @kit.Dock,
  factor? : Double
) -> Bool {
  @kit.area_dock(area, target, at, factor?=factor)
}

///|
/// Swaps two areas.
pub fn area_swap(a : @kit.Node, b : @kit.Node) -> Bool {
  @kit.area_swap(a, b)
}

///|
/// Closes a split area.
pub fn area_close(area : @kit.Node) -> Bool {
  @kit.area_close(area)
}

///|
/// Adds an editor area node (`editor` is the `@ui` component id) and returns
/// the new area.
pub fn new_area_node(editor : String) -> @kit.Node? {
  @kit.new_area_node(editor)
}

///|
/// Decodes the area payload of an event.
pub fn area_info(ev : @kit.Event) -> @kit.AreaInfo? {
  ev.area_info()
}

///|
/// The screen's layout string.
pub fn screen_layout(screen : @kit.Node) -> String? {
  @kit.screen_layout(screen)
}

///|
/// Applies a layout string to a screen.
pub fn set_screen_layout(screen : @kit.Node, layout : String) -> Bool {
  @kit.set_screen_layout(screen, layout)
}

///|
/// A wrapper around a kit `"screen"` node (a tree of resizable areas).
pub struct Screen {
  priv node : @kit.Node
}

///|
/// Creates a new kit `"screen"` node wrapper (an initially empty tree of resizable areas).
pub fn Screen::new() -> Screen {
  { node: @kit.Node::new(@kit.NodeKind::Screen).unwrap() }
}

///|
/// Returns the underlying kit `"screen"` node to attach to a layout tree.
pub fn Screen::node(self : Screen) -> @kit.Node {
  self.node
}

///|
/// Returns the screen's current layout string.
pub fn Screen::layout(self : Screen) -> String? {
  @kit.screen_layout(self.node)
}

///|
/// Applies the layout string `layout` to this screen.
pub fn Screen::set_layout(self : Screen, layout : String) -> Bool {
  @kit.set_screen_layout(self.node, layout)
}

///|
/// Splits an area of this screen, returning the new area node (still owned
/// by the screen).
pub fn Screen::split(
  self : Screen,
  area : @kit.Node,
  axis : @kit.ScreenAxis,
  factor? : Double
) -> @kit.Node? {
  @kit.area_split(area, axis, factor?=factor)
}

///|
/// Frees the underlying screen node.
pub fn Screen::free(self : Screen) -> Bool {
  self.node.free()
}
