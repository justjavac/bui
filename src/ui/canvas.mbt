// Native `<canvas>` elements painted by callbacks registered from the view.

///|
let g_canvas_painters : Map[
  String,
  (@kit.Raster, Double, Double, Double, Double) -> Unit,
] = Map([])

///|
fn canvas_painter_get(
  id : String,
) -> ((@kit.Raster, Double, Double, Double, Double) -> Unit)? {
  g_canvas_painters.get(id)
}

///|
fn reset_canvas_painters() -> Unit {
  g_canvas_painters.clear()
}

///|
/// A native `<canvas>` element whose content is painted by `paint` each
/// frame. The callback receives the target raster and the element rectangle
/// `(x, y, w, h)` in that raster's pixel coordinates; the runtime composites
/// the result clipped to the element's rounded box and multiplied by its
/// `opacity`, inside transforms/filters/layers like any other element.
///
/// `id` is required and keys the painter; registering the same id again in a
/// later frame replaces the previous callback.
pub fn canvas(
  id : String,
  paint : (@kit.Raster, Double, Double, Double, Double) -> Unit,
  style? : @style.Style,
  class? : String,
  title? : String,
  attrs? : @html.Attrs,
) -> Html {
  g_canvas_painters[id] = paint
  let empty : Array[@html.Html] = []
  @html.canvas(id~, style?, class?, title?, attrs?, empty)
}

///|
/// Paints the registered canvas painter of `n` (between background and
/// border). Rounded corners and layer opacity go through an offscreen
/// premultiplied layer so the result is anti-aliased and masked like other
/// element content.
fn paint_canvas(
  raster : @kit.Raster,
  n : RNode,
  nx : Double,
  ny : Double,
) -> Unit {
  let paint = match canvas_painter_get(n.id) {
    Some(f) => f
    None => return
  }
  let op = n.style.opacity
  let corners = n.style.corners4()
  let any_corner = corners.any()
  if !any_corner && op >= 1.0 {
    paint(raster, nx, ny, n.w, n.h)
    return
  }
  let lx = fx_floor_int(nx)
  let ly = fx_floor_int(ny)
  let lw = fx_ceil_int(nx + n.w) - lx
  let lh = fx_ceil_int(ny + n.h) - ly
  if lw <= 0 || lh <= 0 {
    return
  }
  let off = match @kit.Raster::new(lw, lh) {
    Some(r) => r
    None => return
  }
  off.set_alpha(true)
  paint(off, nx - lx.to_double(), ny - ly.to_double(), n.w, n.h)
  let off_px = match off.pixels() {
    Some(p) => p
    None => {
      let _ = off.free()
      return
    }
  }
  let buf = off_px.to_fixedarray()
  let _ = off.free()
  if any_corner {
    fx_mask_rounded_layer(
      buf,
      lw,
      lh,
      nx - lx.to_double(),
      ny - ly.to_double(),
      n.w,
      n.h,
      corners,
    )
  }
  if op < 1.0 {
    for i = 0; i < lw * lh; i = i + 1 {
      fx_scale_px(buf, i * 4, op)
    }
  }
  let bytes = fx_bytes(buf)
  raster.image(
    lx.to_double(),
    ly.to_double(),
    lw.to_double(),
    lh.to_double(),
    bytes,
    lw,
    lh,
  )
}
