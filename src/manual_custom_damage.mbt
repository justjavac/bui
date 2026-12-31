// Hand-written bindings for custom-node partial damage and draw-clip queries.

///|
#borrow(node)
extern "c" fn custom_dirty_rect_ffi(
  node : Node,
  x : Int,
  y : Int,
  w : Int,
  h : Int,
) -> Int = "mb_ui_custom_dirty_rect_c"

///|
#borrow(node)
extern "c" fn custom_damage_reset_ffi(node : Node) -> Int = "mb_ui_custom_damage_reset_c"

///|
#borrow(r, out)
extern "c" fn raster_draw_clip_ffi(r : Raster, out : FixedArray[Int]) -> Int = "mb_ui_kit_draw_clip_c"

///|
/// Queues rectangular damage `(x, y, w, h)` (in kit raster coordinates, in
/// pixels) for the custom node `node`. Only the rectangle is redrawn on the
/// next frame (`BK_render` clips the custom draw callback to it), so a custom
/// canvas can repaint just the part that changed instead of invalidating the
/// whole node. Returns `true` when queued (clamped and merged with existing
/// damage by kit), `false` for an empty rectangle or a node without a context.
///
/// Call this outside kit's draw pass (from an event, timer, or `frame`
/// callback), never from `CustomClassOps.draw`. When kit has already queued a
/// full-node rectangle for the same event (hover, grab, focus bookkeeping),
/// call `custom_damage_reset` first to discard it before queueing sub-rects.
///
/// C: `int32_t mb_ui_custom_dirty_rect_c(void *node_h, int32_t x, int32_t y, int32_t w, int32_t h)`
pub fn custom_dirty_rect(node : Node, x : Int, y : Int, w : Int, h : Int) -> Bool {
  custom_dirty_rect_ffi(node, x, y, w, h) != 0
}

///|
/// Removes pending damage rectangles on `node`'s context that fully contain the
/// custom node's bounds and returns how many were removed. Kit queues such a
/// full-node rectangle before dispatching pointer events and on
/// `node_invalidate`; a custom canvas that computes tighter sub-rectangle
/// damage in its `frame` callback calls this before queueing those rectangles,
/// otherwise kit's full-node rectangle absorbs them and the entire node is
/// repainted. Unrelated damage rectangles (for example native input widgets
/// layered above the custom node) are preserved.
///
/// Returns `0` when nothing matched or the context already has `full_dirty`
/// set (for example on the first frame, resize, or an explicit full
/// invalidation). Call this outside kit's draw pass, before queueing replacement
/// damage.
///
/// C: `int32_t mb_ui_custom_damage_reset_c(void *node_h)`
pub fn custom_damage_reset(node : Node) -> Int {
  custom_damage_reset_ffi(node)
}

///|
/// Returns the active kit draw clip for `r` as `(x, y, w, h)` in raster
/// pixels, or `None` when the clip is empty. While `r` is the raster passed to
/// a custom node's draw callback during a damaged-region render, this is the
/// damage rectangle intersected with the node bounds and raster bounds, so a
/// painter can cull widgets or rows that fall completely outside it. For a
/// raster that is not kit's active draw raster (for example an offscreen
/// render target) it returns the full raster bounds.
///
/// C: `int32_t mb_ui_kit_draw_clip_c(void *h, int32_t *out)`
pub fn raster_draw_clip(r : Raster) -> (Int, Int, Int, Int)? {
  let out : FixedArray[Int] = [0, 0, 0, 0]
  if raster_draw_clip_ffi(r, out) == 0 {
    None
  } else {
    Some((out[0], out[1], out[2], out[3]))
  }
}
