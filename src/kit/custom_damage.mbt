// Partial damage and draw-clip helpers for custom-node canvases.

///|
/// Queues a rectangular damage region `rect` (in kit raster coordinates, in
/// pixels) for this custom node. On the next rendered frame kit clips the
/// custom draw callback to the merged dirty regions instead of painting the
/// whole node. Returns `true` when queued, `false` for an empty rectangle or a
/// node without a kit context.
///
/// Call this outside the draw callback (from an event, timer, or `frame`
/// handler); never call it while painting. If kit has already queued full-node
/// damage for the current event, call `reset_damage` first and then queue the
/// tighter rectangles. See `Raster::draw_clip` for reading the active clip
/// while painting.
///
/// ```mbt nocheck
/// fn repaint_row(node : @kit.Node, y : Int) -> Unit {
///   let _ = node.reset_damage()
///   let _ = node.invalidate_rect(@kit.Rect::new(0, y, 640, 32))
/// }
/// ```
pub fn Node::invalidate_rect(self : Node, rect : Rect) -> Bool {
  if rect.w <= 0 || rect.h <= 0 {
    false
  } else {
    @bui.custom_dirty_rect(self.raw(), rect.x, rect.y, rect.w, rect.h)
  }
}

///|
/// Drops pending damage rectangles that cover this custom node completely
/// (kit's automatic full-node invalidation from pointer/focus bookkeeping or
/// `Node::invalidate`) and returns how many were removed. Unrelated damage
/// rectangles, such as native inputs layered above the custom node, are kept.
/// Damage merged into a dropped rectangle is re-queued for overlays drawn after
/// the node (popups, including just-closed ones whose old bounds must be
/// erased, tooltips, a header and visible sibling widgets), so open menus are
/// not lost when custom partial damage resets. Returns `0` when nothing matched
/// or the context already requires a full frame (`full_dirty`).
///
/// Use it from a custom node's `frame` callback before queueing replacement
/// sub-rectangle damage with `Node::invalidate_rect`; elsewhere keep using
/// `Node::invalidate` for full-node repaints. Must be called outside the draw
/// callback.
pub fn Node::reset_damage(self : Node) -> Int {
  @bui.custom_damage_reset(self.raw())
}

///|
/// Returns the active draw clip as a `Rect` in raster pixels, or `None` when
/// the clip is empty. Inside a custom node's draw callback, `r` is kit's active
/// draw raster and the returned rectangle is the current damage region
/// intersected with the node bounds and raster bounds, so painters can skip
/// widgets or rows that lie completely outside it without touching pixels.
/// For a raster outside kit's active draw pass (such as an offscreen target),
/// returns the full raster bounds.
pub fn Raster::draw_clip(self : Raster) -> Rect? {
  match @bui.raster_draw_clip(self.raw()) {
    Some((x, y, w, h)) if w > 0 && h > 0 => Some(Rect::new(x, y, w, h))
    _ => None
  }
}
