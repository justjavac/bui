// Native `<canvas>` elements painted by callbacks registered from the view.

///|
let g_canvas_painters : Map[
  String,
  (@kit.Raster, Double, Double, Double, Double) -> Unit,
] = Map([])

/// Monotonic registration generation per canvas `id`, bumped whenever `canvas()`
/// registers a painter during view evaluation. Window damage compares this
/// against the last painted generation so pure CSS hover/animation frames that
/// do not re-evaluate the view do not mark every canvas dirty every frame.
let g_canvas_rev : Map[String, Int] = Map([])

let g_next_canvas_rev : Ref[Int] = Ref(1)

/// Monotonic epoch bumped whenever any canvas's `g_canvas_rev` value changes
/// (or is pruned/reset), used by O(1) window-damage clean checks.
let g_canvas_epoch : Ref[Int] = Ref(1)

///|
/// Live `<canvas>` ids per mounted `Session` (`Session::canvas_sid`), used to
/// release painter closures once no session mounts that canvas id anymore.
let g_session_canvas_ids : Map[Int, Map[String, Bool]] = Map([])

///|
let g_next_canvas_sid : Ref[Int] = Ref(1)

///|
fn alloc_canvas_session_sid() -> Int {
  let id = g_next_canvas_sid.val
  g_next_canvas_sid.val = id + 1
  id
}

///|
fn canvas_painter_get(
  id : String,
) -> ((@kit.Raster, Double, Double, Double, Double) -> Unit)? {
  g_canvas_painters.get(id)
}

///|
/// Drops painter closures not referenced by any session's current canvas ids.
fn prune_unused_canvas_painters() -> Unit {
  let keep : Map[String, Bool] = Map([])
  g_session_canvas_ids.each(fn(_sid, ids) {
    ids.each(fn(id, _v) { keep[id] = true })
  })
  let stale : Array[String] = []
  g_canvas_painters.each(fn(id, _f) {
    if !keep.contains(id) {
      stale.push(id)
    }
  })
  if stale.length() > 0 {
    g_canvas_epoch.val = g_canvas_epoch.val + 1
  }
  for id in stale {
    let _ = g_canvas_painters.remove(id)
    let _ = g_canvas_rev.remove(id)
  }
}

///|
/// Records this session's mounted `<canvas>` ids after layout and prunes
/// painter closures from canvases that are no longer mounted anywhere.
fn session_canvas_sync(sid : Int, nodes : Array[RNode]) -> Unit {
  let prev_ids = match g_session_canvas_ids.get(sid) {
    Some(m) => m
    None => Map([])
  }
  let mut n_canvas = 0
  let mut all_present = true
  for n in nodes {
    if n.tag == "canvas" {
      n_canvas = n_canvas + 1
      if !prev_ids.contains(n.id) {
        all_present = false
      }
    }
  }
  if all_present && n_canvas == prev_ids.length() {
    return
  }
  let ids : Map[String, Bool] = Map([])
  for m in nodes {
    if m.tag == "canvas" {
      ids[m.id] = true
    }
  }
  g_session_canvas_ids[sid] = ids
  prune_unused_canvas_painters()
}

///|
/// Removes a freed session's canvas registrations and prunes orphaned painters.
fn session_canvas_release(sid : Int) -> Unit {
  let _ = g_session_canvas_ids.remove(sid)
  prune_unused_canvas_painters()
}

///|
fn reset_canvas_painters() -> Unit {
  g_canvas_painters.clear()
  g_session_canvas_ids.clear()
  g_canvas_rev.clear()
  g_canvas_epoch.val = g_canvas_epoch.val + 1
}

///|
/// A native `<canvas>` element whose content is painted by `paint` each
/// frame. The callback receives the target raster and the element rectangle
/// `(x, y, w, h)` in that raster's pixel coordinates; the runtime composites
/// the result clipped to the element's rounded box and multiplied by its
/// `opacity`, inside transforms/filters/layers like any other element.
///
/// `id` is required and keys the painter; registering the same id again in a
/// later frame replaces the previous callback. Once a canvas id is unmounted in
/// every session, its painter closure is released on the next flush or free.
///
/// Optional `rev` is a caller-supplied content revision: window partial damage
/// marks the canvas dirty only when `rev` changed since the last window paint
/// (or its geometry/style changed). Pass an integer computed from the values
/// captured by `paint` (such as icon color/size or image path/zoom) so unrelated
/// model updates do not dirty every canvas. When omitted, the revision advances
/// on every view evaluation (conservative behavior). The painter closure is
/// retained in the registry until unmounted (borrowed registration).
pub fn canvas(
  id : String,
  paint : (@kit.Raster, Double, Double, Double, Double) -> Unit,
  style? : @style.Style,
  class? : String,
  title? : String,
  attrs? : @html.Attrs,
  rev? : Int,
) -> Html {
  g_canvas_painters[id] = paint
  match rev {
    Some(rv) => {
      let prev = g_canvas_rev.get(id)
      g_canvas_rev[id] = rv
      if prev != Some(rv) {
        g_canvas_epoch.val = g_canvas_epoch.val + 1
      }
    }
    None => {
      g_canvas_rev[id] = g_next_canvas_rev.val
      g_next_canvas_rev.val = g_next_canvas_rev.val + 1
      g_canvas_epoch.val = g_canvas_epoch.val + 1
    }
  }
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
  let off = match lease_off_raster(lw, lh) {
    Some(r) => r
    None => return
  }
  paint(off, nx - lx.to_double(), ny - ly.to_double(), n.w, n.h)
  let p = FixedArray::make(16, 0.0)
  p[0] = lx.to_double()
  p[1] = ly.to_double()
  p[2] = lw.to_double()
  p[3] = lh.to_double()
  p[4] = 1.0
  p[5] = nx - lx.to_double()
  p[6] = ny - ly.to_double()
  p[7] = n.w
  p[8] = n.h
  p[9] = corners.top_left
  p[10] = corners.top_right
  p[11] = corners.bottom_right
  p[12] = corners.bottom_left
  p[13] = op
  p[14] = if op < 1.0 { 1.0 } else { 0.0 }
  p[15] = if any_corner { 1.0 } else { 0.0 }
  if ui_layer_comp_c_ffi(off.raw(), raster.raw(), p, g_empty_fspec) != 0 {
    return_off_raster(lw, lh, off)
    return
  }
  let off_px = match off.pixels() {
    Some(px) => px
    None => {
      return_off_raster(lw, lh, off)
      return
    }
  }
  let buf = off_px.to_fixedarray()
  return_off_raster(lw, lh, off)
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
