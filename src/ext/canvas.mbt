// `@ext` Canvas and Painter: retained display-list canvas nodes and immediate
// raster drawing helpers for custom-painted / native-island surfaces.

///|
/// A kit `"canvas"` node with a typed display-list builder (wraps
/// `@kit.canvas_*` and the `CanvasItem` constructors).
pub struct Canvas {
  priv node : @kit.Node
}

///|
/// Creates a canvas node; optional `width`/`height` set the geometry requested
/// size (`reqwidth`/`reqheight`), which overrides the kit canvas default natural
/// size (`10u` x `5u`) when laid out without a stretch geometry.
pub fn Canvas::new(width? : Double, height? : Double) -> Canvas {
  let node = @kit.Node::new(@kit.NodeKind::Canvas).unwrap()
  match width {
    Some(w) => {
      let _ = node.geom_set("reqwidth", w)
    }
    None => ()
  }
  match height {
    Some(h) => {
      let _ = node.geom_set("reqheight", h)
    }
    None => ()
  }
  { node: node }
}

///|
/// The underlying kit node (add it to a frame / layout tree).
pub fn Canvas::node(self : Canvas) -> @kit.Node {
  self.node
}

///|
/// Frees the canvas node (and its display list).
pub fn Canvas::free(self : Canvas) -> Bool {
  self.node.free()
}

///|
/// Number of items in the display list.
pub fn Canvas::count(self : Canvas) -> Int {
  @kit.canvas_count(self.node)
}

///|
/// Replaces the item with the same id (or appends a new one).
pub fn Canvas::set_item(self : Canvas, item : @kit.CanvasItem) -> Unit {
  @kit.canvas_set_item(self.node, item)
}

///|
/// Appends an item without checking ids.
pub fn Canvas::add_item(self : Canvas, item : @kit.CanvasItem) -> Unit {
  @kit.canvas_add_item(self.node, item)
}

///|
/// Overwrites the item at `index` (`index == count` appends).
pub fn Canvas::put_item(self : Canvas, index : Int, item : @kit.CanvasItem) -> Unit {
  @kit.canvas_put_item(self.node, index, item)
}

///|
/// Drops items past `count`.
pub fn Canvas::truncate(self : Canvas, count : Int) -> Unit {
  @kit.canvas_truncate(self.node, count)
}

///|
/// Deletes the item with `id`; `id < 0` clears the whole canvas.
pub fn Canvas::delete(self : Canvas, id : Int) -> Unit {
  @kit.canvas_delete(self.node, id)
}

///|
/// Moves item `id` to the top (`true`) or bottom (`false`) of the list.
pub fn Canvas::raise_item(self : Canvas, id : Int, to_top : Bool) -> Unit {
  @kit.canvas_raise(self.node, id, to_top)
}

///|
/// Adds a filled/outlined rectangle item.
pub fn Canvas::rect(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double,
  radius? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::rect(
      id,
      x,
      y,
      w,
      h,
      fill?=fill,
      outline?=outline,
      width?=width,
      radius?=radius,
    ),
  )
}

///|
/// Adds a rounded rectangle item.
pub fn Canvas::round_rect(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::round_rect(
      id,
      x,
      y,
      w,
      h,
      radius,
      fill?=fill,
      outline?=outline,
      width?=width,
    ),
  )
}

///|
/// Adds an oval / ellipse item.
pub fn Canvas::oval(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::oval(
      id,
      x,
      y,
      w,
      h,
      fill?=fill,
      outline?=outline,
      width?=width,
    ),
  )
}

///|
/// Adds a polyline item.
pub fn Canvas::line(
  self : Canvas,
  id : Int,
  pts : Array[(Double, Double)],
  color? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(@kit.CanvasItem::line(id, pts, color?=color, width?=width))
}

///|
/// Adds a filled polygon item.
pub fn Canvas::polygon(
  self : Canvas,
  id : Int,
  pts : Array[(Double, Double)],
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::polygon(id, pts, fill?=fill, outline?=outline, width?=width),
  )
}

///|
/// Adds an arc item.
pub fn Canvas::arc(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  start : Double,
  extent : Double,
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::arc(
      id,
      x,
      y,
      w,
      h,
      start,
      extent,
      fill?=fill,
      outline?=outline,
      width?=width,
    ),
  )
}

///|
/// Adds a text item.
pub fn Canvas::text(
  self : Canvas,
  id : Int,
  text : String,
  x : Double,
  y : Double,
  color? : @kit.Rgba,
  anchor? : Int,
  size? : Double,
  flags? : Int,
  family? : String
) -> Unit {
  self.set_item(
    @kit.CanvasItem::text(
      id,
      text,
      x,
      y,
      color?=color,
      anchor?=anchor,
      size?=size,
      flags?=flags,
      family?=family,
    ),
  )
}

///|
/// Adds an image item from straight-alpha RGBA8 pixels (`R, G, B, A` in memory;
/// `px` must hold at least `iw * ih * 4` bytes — shorter buffers are ignored
/// by the C shim rather than read out of bounds).
pub fn Canvas::image_pixels(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  px : Bytes,
  iw : Int,
  ih : Int,
  fit? : @kit.Fit,
  frame? : Int,
  fade? : Double,
  no_hit? : Bool
) -> Unit {
  self.set_item(
    @kit.CanvasItem::image(
      id,
      x,
      y,
      w,
      h,
      @kit.ImageSource::Pixels(px, iw, ih),
      fit?=fit,
      frame?=frame,
      fade?=fade,
      no_hit?=no_hit,
    ),
  )
}

///|
/// Adds an image item from a decoded buffer (kept alive by the canvas).
pub fn Canvas::image_buf(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  buf : @kit.ImBuf,
  fit? : @kit.Fit,
  frame? : Int,
  fade? : Double,
  no_hit? : Bool
) -> Unit {
  self.set_item(
    @kit.CanvasItem::image(
      id,
      x,
      y,
      w,
      h,
      @kit.ImageSource::ImBuf(buf),
      fit?=fit,
      frame?=frame,
      fade?=fade,
      no_hit?=no_hit,
    ),
  )
}

///|
/// Adds an image item from a file/URL source fitted into the box.
pub fn Canvas::image_source(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  src : String,
  fit? : @kit.Fit,
  frame? : Int,
  fade? : Double,
  no_hit? : Bool
) -> Unit {
  self.set_item(
    @kit.CanvasItem::image(
      id,
      x,
      y,
      w,
      h,
      @kit.ImageSource::Source(src, fit.unwrap_or(@kit.Fill)),
      fit?=fit,
      frame?=frame,
      fade?=fade,
      no_hit?=no_hit,
    ),
  )
}

///|
/// Adds a GPU effect item (with an optional fallback image source for the
/// software rasterizer).
pub fn Canvas::effect(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  effect : Int,
  inputs? : Array[Int],
  floats? : Array[Double],
  fallback? : Bytes,
  fallback_w? : Int,
  fallback_h? : Int,
  fade? : Double,
  no_hit? : Bool
) -> Unit {
  let fb : @kit.ImageSource? = match fallback {
    Some(px) =>
      Some(
        @kit.ImageSource::Pixels(
          px,
          fallback_w.unwrap_or(0),
          fallback_h.unwrap_or(0),
        ),
      )
    None => None
  }
  self.set_item(
    @kit.CanvasItem::effect(
      id,
      x,
      y,
      w,
      h,
      effect,
      inputs?=inputs,
      floats?=floats,
      fallback?=fb,
      fade?=fade,
      no_hit?=no_hit,
    ),
  )
}

///|
/// Adds a render-target pass item.
pub fn Canvas::pass(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  target : Int,
  effect? : Int,
  inputs? : Array[Int],
  floats? : Array[Double],
  fill? : @kit.Rgba
) -> Unit {
  self.set_item(
    @kit.CanvasItem::pass(
      id,
      x,
      y,
      w,
      h,
      target,
      effect?=effect,
      inputs?=inputs,
      floats?=floats,
      fill?=fill,
    ),
  )
}

///|
/// Adds a CSS outer box-shadow item.
pub fn Canvas::shadow(
  self : Canvas,
  id : Int,
  shadow : @kit.Rect,
  box : @kit.Rect,
  radius : Double,
  box_radius : Double,
  blur : Double,
  color : @kit.Rgba
) -> Unit {
  self.set_item(
    @kit.CanvasItem::shadow(id, shadow, box, radius, box_radius, blur, color),
  )
}

// ---- Painter ---------------------------------------------------------------

///|
/// Immediate drawing helper over a `@kit.Raster` (used by custom draw
/// callbacks and native-island backgrounds).
pub struct Painter {
  priv raster : @kit.Raster
}

///|
/// Wraps `raster` in an immediate-mode drawing helper; the caller retains ownership of `raster`.
pub fn Painter::new(raster : @kit.Raster) -> Painter {
  { raster: raster }
}

///|
/// Returns the underlying `@kit.Raster` being drawn on.
pub fn Painter::raster(self : Painter) -> @kit.Raster {
  self.raster
}

///|
/// Fills the axis-aligned rectangle `(x, y, w, h)` with `color`, within the current clip.
pub fn Painter::fill_rect(
  self : Painter,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  color : @kit.Rgba
) -> Unit {
  self.raster.fill_rect(x, y, w, h, color)
}

///|
/// Fills a rounded rectangle with corner radius `radius` and colour `color`.
pub fn Painter::round_rect(
  self : Painter,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  color : @kit.Rgba
) -> Unit {
  self.raster.round_rect(x, y, w, h, radius, color)
}

///|
/// Strokes a rectangle outline of stroke thickness `width` in `color`.
pub fn Painter::frame_rect(
  self : Painter,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  width : Double,
  color : @kit.Rgba
) -> Unit {
  self.raster.frame_rect(x, y, w, h, width, color)
}

///|
/// Draws a disc of radius `radius` centred at `(cx, cy)` in `color` (`line_width > 0` draws a ring of that stroke width instead).
pub fn Painter::circle(
  self : Painter,
  cx : Double,
  cy : Double,
  radius : Double,
  color : @kit.Rgba,
  line_width? : Double
) -> Unit {
  self.raster.circle(cx, cy, radius, line_width.unwrap_or(0.0), color)
}

///|
/// Draws a line from `(x1, y1)` to `(x2, y2)` in `color` with thickness `width` (default `1.0`).
pub fn Painter::line(
  self : Painter,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  color : @kit.Rgba,
  width? : Double
) -> Unit {
  self.raster.line(x1, y1, x2, y2, width.unwrap_or(1.0), color)
}

///|
/// Draws a filled (even-odd), anti-aliased polygon through `pts` in `color`.
pub fn Painter::polygon(
  self : Painter,
  pts : Array[(Double, Double)],
  color : @kit.Rgba
) -> Unit {
  self.raster.polygon(pts, color)
}

///|
/// Fills `(x, y, w, h)` with a bilinear gradient of the four corner colours `tl`, `tr`, `br`, `bl` (top-left, top-right, bottom-right, bottom-left).
pub fn Painter::gradient(
  self : Painter,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  tl : @kit.Rgba,
  tr : @kit.Rgba,
  br : @kit.Rgba,
  bl : @kit.Rgba
) -> Unit {
  self.raster.gradient(x, y, w, h, tl, tr, br, bl)
}

///|
/// Draws `text` with its baseline at `y` and pen start at `x` at em size `size` in `color`, returning the drawn width in pixels.
/// When `family` is given, `flags` selects font style bits; otherwise the raster's current font is used.
pub fn Painter::text(
  self : Painter,
  text : String,
  x : Double,
  y : Double,
  size : Double,
  color : @kit.Rgba,
  family? : String,
  flags? : Int
) -> Int {
  self.raster.text(text, x, y, size, color, flags?=flags, family?=family)
}

///|
/// Blends premultiplied `0xAARRGGBB` image pixels `px` (`iw` x `ih`) into `(x, y, w, h)`.
/// `src` crops a sub-rectangle in source pixels; `alpha` scales opacity and `nearest` selects nearest-neighbour sampling.
pub fn Painter::image(
  self : Painter,
  px : Bytes,
  iw : Int,
  ih : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  src? : @kit.Rect,
  alpha? : Double,
  nearest? : Bool
) -> Unit {
  self.raster.image(
    x,
    y,
    w,
    h,
    px,
    iw,
    ih,
    src?=src,
    alpha?=alpha,
    nearest?=nearest,
  )
}

///|
/// Clips subsequent drawing to the integer rectangle `(x, y, w, h)` (`w <= 0` or `h <= 0` removes the clip).
pub fn Painter::clip(self : Painter, x : Int, y : Int, w : Int, h : Int) -> Unit {
  self.raster.set_clip(x, y, w, h)
}

///|
/// Removes the current clip rectangle.
pub fn Painter::clip_none(self : Painter) -> Unit {
  self.raster.set_clip_none()
}

///|
/// Sets pixels in `(x, y, w, h)` to transparent (`0`), within the current clip.
pub fn Painter::clear(self : Painter, x : Int, y : Int, w : Int, h : Int) -> Unit {
  self.raster.clear(x, y, w, h)
}
