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
/// Creates a `<canvas>` element whose pixels are painted by the `paint` callback.
///
/// `paint` coordinate space and calling context:
/// - Called synchronously on the UI/main thread during the element's paint pass
///   (after its background and inset shadows, before its border). Receives
///   `(raster, x, y, w, h)` where `raster` is an `@kit.Raster` and `(x, y, w, h)`
///   is the element rectangle in THAT raster's pixel coordinates (`Double`).
/// - Always draw relative to `(x, y, w, h)` on the passed `raster`, never assume
///   `(0, 0)` or page coordinates: inside transforms, filters, rounded clips or
///   effect layers, `raster` can be an offscreen layer raster with its own
///   origin and bounds.
/// - Direct fast path (no rounded corners and `opacity >= 1`): `paint` draws
///   straight onto the target `raster` after the element background. The
///   runtime's C raster clip (partial-damage clip and ancestor overflow clips)
///   constrains main-raster writes, but keep your drawing inside `(x, y, w, h)`.
/// - Layer path (any non-zero corner radius or `opacity < 1`): `paint` draws
///   into a cleared transparent pooled offscreen raster sized to the element's
///   bounding box (with `x`/`y` shifted relative to that offscreen origin), and
///   the runtime then composites it masked by the element's rounded corners and
///   multiplied by its `opacity`.
/// - `paint` is a paint callback and can run more than once for a single model
///   state (partial damage or layered passes). Keep it pure with respect to
///   model state: draw only from captured values and `(x, y, w, h)`, and do not
///   call `tick`, `drain`, model mutators or `session.flush()` on the session
///   being painted from inside `paint`. Avoid element `radius`/`opacity` when
///   you want the direct on-raster path.
///
/// `id` and painter registration lifetime:
/// - `id` keys a process-global painter map (`g_canvas_painters`) and is also
///   passed to `@html.canvas(id~, ...)` as the element `id`. Every call to
///   `canvas(...)` during view evaluation replaces `g_canvas_painters[id]`
///   immediately with the new closure. Use distinct `id`s across simultaneously
///   mounted sessions: the painter map is global by `id` string, so two sessions
///   using the same canvas `id` share/overwrite each other's painter.
/// - Once a canvas `id` is no longer mounted in any session, its closure is
///   pruned after the next canvas sync or session release (`free`). Global
///   painter state is also cleared by `reset_runtime()`.
///
/// `rev` content revision and window partial damage:
/// - Window partial damage snapshots `g_canvas_rev[id]` after window paint and
///   later compares the current `g_canvas_rev[id]` against that snapshot; a
///   canvas box is queued into damage only when its revision differs from the
///   last window paint (or when its node box/style changed, it is newly
///   mounted, another dirty box overlaps it, full invalidation triggered, etc.).
///   Passing a stable `rev` derived from `paint`'s inputs (icon color/size,
///   image path/zoom, content version) prevents unrelated model updates from
///   dirtying icon/cover canvases on every view rebuild.
/// - Omitting `rev` (`None`) assigns a fresh global counter on every `canvas()`
///   call (`g_next_canvas_rev` increments and `g_canvas_epoch` bumps), so the
///   canvas is conservatively marked dirty whenever the view re-evaluates
///   (legacy auto-increment behavior). With `Some(rv)`, the stored revision
///   becomes `rv` and `g_canvas_epoch` bumps only when `prev != Some(rv)`.
/// - Important contract: `paint` is replaced immediately on registration, but
///   unchanged `rev` suppresses canvas-only damage — so `rev` MUST change
///   whenever `paint`'s visual output would change. Otherwise an old painted
///   image can persist until another unrelated dirty rect happens to cover the
///   canvas. Even a stable `rev` canvas is still repainted whenever it lies
///   inside another damaged region, so `paint` must always draw complete output
///   for its current captured inputs rather than doing incremental deltas.
///
/// `style`, `class`, `title`, `attrs` are forwarded to `@html.canvas` with no
/// child nodes. Canvas painters run on the main/UI thread only.
///
/// Example:
/// ```mbt nocheck
/// let palette = Ref(0)
/// let make_icon = fn(p : Int) -> Html {
///   canvas(
///     "toolbar-status-icon",
///     fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) -> Unit {
///       let shade : Double = if p == 0 { 0.2 } else { 0.9 }
///       r.fill_rect(x, y, w, h, @kit.Rgba::rgb(shade, 0.4, 0.6))
///     },
///     style=@style.Style::new().width(24.0).height(24.0),
///     rev=p, // change `rev` when palette (and thus paint output) changes
///   )
/// }
/// let node = make_icon(palette.val)
/// ignore(node)
/// ```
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
