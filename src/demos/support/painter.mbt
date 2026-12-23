// Upstream-compatible `Painter`: builds the same `BKCanvasItem` display list
// that upstream `blenderui::Painter` builds, and renders it through a real kit
// `canvas` node + `Context` into an offscreen premultiplied raster that is
// composited into the `@ui` page (`kit_canvas`). This keeps kit text anchors,
// oval fill+stroke, arcs, images, GPU effects + software fallbacks and render
// target passes 1:1 with C kit behaviour.

///|
/// A rectangle in logical pixels (`origin` + `size` of upstream `Bounds<f32>`).
#derive(Eq)
pub(all) struct RectF {
  /// Left x coordinate in logical pixels.
  x : Double
  /// Top y coordinate in logical pixels.
  y : Double
  /// Width in logical pixels.
  w : Double
  /// Height in logical pixels.
  h : Double
}

///|
/// Creates a rectangle with origin `(x, y)` and size `(w, h)` in logical pixels.
pub fn RectF::new(x : Double, y : Double, w : Double, h : Double) -> RectF {
  { x, y, w, h }
}

///|
/// Whether `(px, py)` is inside this rectangle (inclusive left/top, exclusive right/bottom).
pub fn RectF::contains(self : RectF, px : Double, py : Double) -> Bool {
  px >= self.x && py >= self.y && px < self.x + self.w && py < self.y + self.h
}

///|
/// Returns the centre `(cx, cy)` of this rectangle.
pub fn RectF::center(self : RectF) -> (Double, Double) {
  (self.x + self.w / 2.0, self.y + self.h / 2.0)
}


fn d_max(a : Double, b : Double) -> Double {
  if a > b { a } else { b }
}

fn d_min(a : Double, b : Double) -> Double {
  if a < b { a } else { b }
}

fn i_max(a : Int, b : Int) -> Int {
  if a > b { a } else { b }
}

///|
fn intersect_rect(a : @kit.Rect, b : @kit.Rect) -> @kit.Rect? {
  let x0 = d_max(a.x.to_double(), b.x.to_double()).to_int()
  let y0 = d_max(a.y.to_double(), b.y.to_double()).to_int()
  let x1 = d_min((a.x + a.w).to_double(), (b.x + b.w).to_double()).to_int()
  let y1 = d_min((a.y + a.h).to_double(), (b.y + b.h).to_double()).to_int()
  if x1 <= x0 || y1 <= y0 {
    None
  } else {
    Some(@kit.Rect::new(x0, y0, x1 - x0, y1 - y0))
  }
}

///|
/// Display-list painter. Coordinates passed to its methods are in the same
/// space as the `RectF` box given to the `kit_canvas` callback (just like
/// upstream `canvas(move |b, p| ...)`); the painter offsets them by that box's
/// origin so they land in local canvas space.
///
/// ```mbt nocheck
/// let p = Painter::new()
/// p.fill(RectF::new(0.0, 0.0, 120.0, 32.0), rgb(0x2b5cd7))
/// p.text(10.0, 8.0, "Ready", 14.0, rgb(0xffffff))
/// let recorded = p.count()
/// ```
pub struct Painter {
  priv items : Array[@kit.CanvasItem]
  priv ox : Double
  priv oy : Double
  priv mut opacity : Double
  priv mut clip : @kit.Rect?
  priv mut seq : Int
}

///|
/// Creates an empty display-list painter; `ox` and `oy` (default `0.0`) are subtracted from input coordinates to map box space into canvas-local space.
pub fn Painter::new(ox? : Double, oy? : Double) -> Painter {
  {
    items: [],
    ox: ox.unwrap_or(0.0),
    oy: oy.unwrap_or(0.0),
    opacity: 1.0,
    clip: None,
    seq: 0,
  }
}

///|
/// Multiplies the alpha of subsequently pushed items by `op` (0..1).
pub fn Painter::set_opacity(self : Painter, op : Double) -> Unit {
  self.opacity = op
}

///|
/// Returns the number of `@kit.CanvasItem` items currently recorded.
pub fn Painter::count(self : Painter) -> Int {
  self.items.length()
}

///|
/// Drops all recorded items and resets the item id sequence.
pub fn Painter::clear(self : Painter) -> Unit {
  self.items.clear()
  self.seq = 0
}

///|
fn Painter::paint_c(self : Painter, c : @kit.Rgba) -> @kit.Rgba {
  fade(c, self.opacity)
}

///|
fn Painter::push(self : Painter, it : @kit.CanvasItem) -> Unit {
  self.seq = self.seq + 1
  it.id = self.seq
  it.no_hit = true
  match self.clip {
    Some(c) => it.clip = Some(c)
    None => ()
  }
  self.items.push(it)
}

///|
/// Filled rectangle (upstream `p.fill(bounds, color)`).
pub fn Painter::fill(self : Painter, r : RectF, c : @kit.Rgba) -> Unit {
  let cc = self.paint_c(c)
  if cc.a <= 0.0 || r.w <= 0.0 || r.h <= 0.0 {
    return
  }
  self.push(
    @kit.CanvasItem::rect(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      fill=cc,
    ),
  )
}

///|
/// Rounded rectangle with optional border (`quad` in upstream `Painter`).
pub fn Painter::quad(
  self : Painter,
  r : RectF,
  radius : Double,
  fill : @kit.Rgba,
  outline : @kit.Rgba,
  width : Double
) -> Unit {
  let f = self.paint_c(fill)
  let w_eff = if width > 0.0 { width.max(1.0) } else { 0.0 }
  let o = if w_eff > 0.0 {
    self.paint_c(outline)
  } else {
    transparent()
  }
  if f.a <= 0.0 && (o.a <= 0.0 || w_eff <= 0.0) {
    return
  }
  if r.w <= 0.0 || r.h <= 0.0 {
    return
  }
  let max_r = d_max(d_min(r.w, r.h) / 2.0, 0.0)
  let rad = radius.clamp(min=0.0, max=max_r)
  let lx = r.x - self.ox
  let ly = r.y - self.oy
  if rad > 0.0 {
    self.push(
      @kit.CanvasItem::round_rect(
        0,
        lx,
        ly,
        r.w,
        r.h,
        rad,
        fill=f,
        outline=o,
        width=w_eff,
      ),
    )
  } else {
    self.push(
      @kit.CanvasItem::rect(
        0,
        lx,
        ly,
        r.w,
        r.h,
        fill=f,
        outline=o,
        width=w_eff,
      ),
    )
  }
}

///|
/// Ellipse inscribed in `r` (upstream `p.oval(bounds, fill, outline, width)`).
pub fn Painter::oval(
  self : Painter,
  r : RectF,
  fill : @kit.Rgba,
  outline : @kit.Rgba,
  width : Double
) -> Unit {
  let f = self.paint_c(fill)
  let w_eff = if width > 0.0 { width.max(1.0) } else { 0.0 }
  let o = if w_eff > 0.0 {
    self.paint_c(outline)
  } else {
    transparent()
  }
  self.push(
    @kit.CanvasItem::oval(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      fill=f,
      outline=o,
      width=w_eff,
    ),
  )
}

///|
/// Polyline through `pts` (window/box coordinates, as upstream `p.line`).
pub fn Painter::line(
  self : Painter,
  pts : Array[(Double, Double)],
  color : @kit.Rgba,
  width : Double
) -> Unit {
  if pts.length() < 2 || color.a <= 0.0 {
    return
  }
  let local_pts : Array[(Double, Double)] = []
  for i = 0; i < pts.length(); i = i + 1 {
    local_pts.push((pts[i].0 - self.ox, pts[i].1 - self.oy))
  }
  self.push(
    @kit.CanvasItem::line(
      0,
      local_pts,
      color=self.paint_c(color),
      width=d_max(width, 1.0),
    ),
  )
}

///|
/// Filled polygon (upstream `p.polygon`).
pub fn Painter::polygon(
  self : Painter,
  pts : Array[(Double, Double)],
  color : @kit.Rgba
) -> Unit {
  if pts.length() < 3 || color.a <= 0.0 {
    return
  }
  let local_pts : Array[(Double, Double)] = []
  for i = 0; i < pts.length(); i = i + 1 {
    local_pts.push((pts[i].0 - self.ox, pts[i].1 - self.oy))
  }
  self.push(
    @kit.CanvasItem::polygon(0, local_pts, fill=self.paint_c(color)),
  )
}

///|
/// Pie slice: degrees counter-clockwise from 3 o'clock (`p.arc`).
pub fn Painter::arc(
  self : Painter,
  r : RectF,
  start : Double,
  extent : Double,
  color : @kit.Rgba
) -> Unit {
  self.push(
    @kit.CanvasItem::arc(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      start,
      extent,
      fill=self.paint_c(color),
    ),
  )
}

///|
/// Text with its top-left at `(x, y)` (upstream `p.text`, anchor N|W).
pub fn Painter::text(
  self : Painter,
  x : Double,
  y : Double,
  s : String,
  size : Double,
  color : @kit.Rgba
) -> Unit {
  self.text_full(x, y, s, size, color)
}

///|
/// Text with font flags / family / anchor (`BK_ANCHOR_*` bits).
pub fn Painter::text_full(
  self : Painter,
  x : Double,
  y : Double,
  s : String,
  size : Double,
  color : @kit.Rgba,
  flags? : Int,
  family? : String,
  anchor? : Int
) -> Unit {
  if s.trim().length() == 0 || color.a <= 0.0 {
    return
  }
  let it = @kit.CanvasItem::text(
    0,
    s,
    x - self.ox,
    y - self.oy,
    color=self.paint_c(color),
    anchor=anchor.unwrap_or(@kit.ANCHOR_N | @kit.ANCHOR_W),
    size=size,
    flags=flags.unwrap_or(0),
  )
  match family {
    Some(f) => it.family = Some(f)
    None => ()
  }
  self.push(it)
}

///|
/// Draws an `ImBuf` scaled to `r` (upstream `p.image(bounds, image)`).
pub fn Painter::image(
  self : Painter,
  r : RectF,
  image : @kit.ImBuf,
  alpha? : Double
) -> Unit {
  let a = alpha.unwrap_or(1.0) * self.opacity
  self.push(
    @kit.CanvasItem::image(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      @kit.ImageSource::ImBuf(image),
      fit=@kit.Fit::Fill,
      fade=1.0 - a,
    ),
  )
}

///|
/// Draws straight RGBA bytes fitted into `r`.
pub fn Painter::image_rgba(
  self : Painter,
  r : RectF,
  px : Bytes,
  iw : Int,
  ih : Int,
  alpha? : Double
) -> Unit {
  let a = alpha.unwrap_or(1.0) * self.opacity
  self.push(
    @kit.CanvasItem::image(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      @kit.ImageSource::Pixels(px, iw, ih),
      fit=@kit.Fit::Fill,
      fade=1.0 - a,
    ),
  )
}

///|
/// Draws an image file decoded by kit's image cache (upstream `image_file`).
pub fn Painter::image_file(self : Painter, r : RectF, src : String) -> Unit {
  self.image_file_fit(r, src, @kit.Fit::Fill, None)
}

///|
/// `object-fit: cover` variant (upstream `image_file_cover`).
pub fn Painter::image_file_cover(self : Painter, r : RectF, src : String) -> Unit {
  self.image_file_fit(r, src, @kit.Fit::Cover, None)
}

///|
/// Image file held at animation frame `frame` (`None` = auto-play, 0-based
/// frame index; upstream `image_file_frame`).
pub fn Painter::image_file_frame(
  self : Painter,
  r : RectF,
  src : String,
  frame : Int?
) -> Unit {
  self.image_file_fit(r, src, @kit.Fit::Fill, frame)
}

///|
fn Painter::image_file_fit(
  self : Painter,
  r : RectF,
  src : String,
  fit : @kit.Fit,
  frame : Int?
) -> Unit {
  if src == "" {
    return
  }
  let fnum = match frame {
    Some(n) => (n + 1).clamp(min=1, max=2147483647)
    None => 0
  }
  self.push(
    @kit.CanvasItem::image(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      @kit.ImageSource::Source(src, fit),
      fit=fit,
      frame=fnum,
    ),
  )
}

///|
/// GPU shader over `r` with software fallback image (upstream `p.effect`).
/// `effect_id` comes from `Fx::id()` / `ShaderEffect::id()`; `inputs` are
/// texture/target ids and `floats` the `U[..]` uniforms.
pub fn Painter::effect(
  self : Painter,
  r : RectF,
  effect_id : Int,
  inputs : Array[Int],
  floats : Array[Double],
  fallback? : @kit.ImageSource
) -> Unit {
  self.push(
    @kit.CanvasItem::effect(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      effect_id,
      inputs=inputs,
      floats=floats,
      fallback?=fallback,
    ),
  )
}

///|
/// Records a GPU pass into render target `target` (upstream `p.effect_to`).
pub fn Painter::effect_to(
  self : Painter,
  r : RectF,
  target : Int,
  effect_id : Int,
  inputs : Array[Int],
  floats : Array[Double]
) -> Unit {
  self.push(
    @kit.CanvasItem::pass(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      target,
      effect=effect_id,
      inputs=inputs,
      floats=floats,
    ),
  )
}

///|
/// Fills all of render target `target` with `color` (upstream `clear_target`).
pub fn Painter::clear_target(
  self : Painter,
  r : RectF,
  target : Int,
  color : @kit.Rgba
) -> Unit {
  self.push(
    @kit.CanvasItem::pass(
      0,
      r.x - self.ox,
      r.y - self.oy,
      r.w,
      r.h,
      target,
      effect=0,
      floats=[color.r, color.g, color.b, color.a],
    ),
  )
}

///|
/// Restricts drawing inside `body` to `r` (intersected with current clip).
pub fn Painter::with_clip(self : Painter, r : RectF, body : (Painter) -> Unit) -> Unit {
  let saved = self.clip
  let cand : @kit.Rect = {
    let lx = @math.floor(r.x - self.ox).to_int()
    let ly = @math.floor(r.y - self.oy).to_int()
    let rx = @math.ceil(r.x - self.ox + r.w).to_int()
    let ry = @math.ceil(r.y - self.oy + r.h).to_int()
    @kit.Rect::new(lx, ly, rx - lx, ry - ly)
  }
  self.clip = match saved {
    Some(c) => Some(intersect_rect(c, cand).unwrap_or(@kit.Rect::new(0, 0, 0, 0)))
    None => Some(cand)
  }
  body(self)
  self.clip = saved
}

// ---- kit canvas surface host -----------------------------------------------

///|
priv struct KitSurface {
  root : @kit.Node
  node : @kit.Node
  ctx : @kit.Context
  mut raster : @kit.Raster
  mut w : Int
  mut h : Int
}

///|
let g_kit_surfaces : Map[String, KitSurface] = Map([])

///|
fn KitSurface::new(w : Int, h : Int) -> KitSurface {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let _ = root.set_num("opaque", 0.0)
  let node = @kit.Node::new(@kit.NodeKind::Canvas).unwrap()
  node.geom_set_manager(@kit.GeomManager::Place)
  node.geom_set("x", 0.0)
  node.geom_set("y", 0.0)
  node.geom_set("width", w.to_double())
  node.geom_set("height", h.to_double())
  let _ = root.add(node)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(w, h).unwrap()
  raster.set_alpha(true)
  { root, node, ctx, raster, w, h }
}

///|
fn KitSurface::resize(self : KitSurface, w : Int, h : Int) -> Unit {
  if self.w == w && self.h == h {
    return
  }
  let nr = @kit.Raster::new(w, h).unwrap()
  nr.set_alpha(true)
  let old = self.raster
  self.raster = nr
  self.w = w
  self.h = h
  node_place(self.node, w, h)
  let _ = self.ctx.configure(w, h)
  let _ = old.free()
}

///|
fn node_place(node : @kit.Node, w : Int, h : Int) -> Unit {
  node.geom_set_manager(@kit.GeomManager::Place)
  node.geom_set("x", 0.0)
  node.geom_set("y", 0.0)
  node.geom_set("width", w.to_double())
  node.geom_set("height", h.to_double())
}

///|
fn KitSurface::draw(
  self : KitSurface,
  dst : @kit.Raster,
  items : Array[@kit.CanvasItem],
  x : Double,
  y : Double,
  w : Double,
  h : Double
) -> Unit {
  let cw = i_max(@math.ceil(w).to_int(), 1)
  let ch = i_max(@math.ceil(h).to_int(), 1)
  self.resize(cw, ch)
  let n = items.length()
  for i = 0; i < n; i = i + 1 {
    @kit.canvas_put_item(self.node, i, items[i])
  }
  @kit.canvas_truncate(self.node, n)
  self.raster.clear(0, 0, cw, ch)
  let _ = self.ctx.render(self.raster, cw, ch, full=true)
  match self.raster.pixels() {
    Some(px) => dst.image(x, y, w, h, px, cw, ch)
    None => ()
  }
}

///|
/// A `<canvas>` element backed by a kit `canvas` display list (`Painter`).
/// `paint(box, p)` receives the element's box in raster coordinates (same as
/// upstream `canvas(move |b, p| ...)`). Shares one offscreen kit surface per
/// canvas `id`; draws with native `BKCanvasItem` rendering (effects render on
/// GPU or draw their fallback image on the software raster).
pub fn kit_canvas(
  id : String,
  paint : (RectF, Painter) -> Unit,
  style? : @style.Style,
  class? : String,
  title? : String,
  attrs? : @html.Attrs
) -> @html.Html {
  @ui.canvas(
    id,
    fn(raster, x, y, w, h) {
      let surf = match g_kit_surfaces.get(id) {
        Some(s) => s
        None => {
          let s = KitSurface::new(
            i_max(@math.ceil(w).to_int(), 1),
            i_max(@math.ceil(h).to_int(), 1),
          )
          g_kit_surfaces[id] = s
          s
        }
      }
      let p = Painter::new(ox=x, oy=y)
      paint({ x, y, w, h }, p)
      surf.draw(raster, p.items, x, y, w, h)
    },
    style?=style,
    class?=class,
    title?=title,
    attrs?=attrs,
  )
}

///|
/// `Fx` helper: a `kit_canvas` running shader `fx` (`Fx::canvas` upstream).
/// `floats` is evaluated per frame with the element box; `fallback` uses the
/// `Fx`'s own flat fallback colour.
pub fn Fx::canvas(
  self : Fx,
  id : String,
  floats : (RectF) -> Array[Double],
  style? : @style.Style,
  attrs? : @html.Attrs
) -> @html.Html {
  kit_canvas(
    id,
    fn(b, p) {
      let fb = fx_fallback_bytes(self.fallback())
      p.effect(
        b,
        self.fx.id(),
        [],
        floats(b),
        fallback=@kit.ImageSource::Pixels(fb, 16, 16),
      )
    },
    style?=style,
    attrs?=attrs,
  )
}

///|
fn fx_fallback_bytes(c : @style.Color) -> Bytes {
  let r = c.r.to_byte()
  let g = c.g.to_byte()
  let b = c.b.to_byte()
  Bytes::makei(16 * 16 * 4, fn(i) {
    match i % 4 {
      0 => r
      1 => g
      2 => b
      _ => b'\xff'
    }
  })
}

///|
/// Software fallback helper for direct `Fx::draw` users: fills `b` with the
/// fallback colour when the shader cannot run on this raster.
pub fn draw_fx_or_fallback(
  fx : Fx,
  raster : @kit.Raster,
  b : RectF,
  floats : Array[Double]
) -> Unit {
  if !fx.draw(raster, b.x, b.y, b.w, b.h, floats) {
    let c = fx.fallback()
    raster.fill_rect(
      b.x,
      b.y,
      b.w,
      b.h,
      {
        r: c.r.to_double() / 255.0,
        g: c.g.to_double() / 255.0,
        b: c.b.to_double() / 255.0,
        a: c.a,
      },
    )
  }
}
