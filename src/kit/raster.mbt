// Offscreen raster target (C: BUI_raster_create / BUI_raster_free /
// BUI_raster_width / BUI_raster_height / BUI_raster_pixels / ...).
//
// The immediate drawing methods (fill_rect, text, image, ...) are added in
// milestone M3; lifecycle and pixels live here from M1 on.

///|
/// An offscreen frame buffer the kit renders into (`BuiRaster`). `owned`
/// rasters come from `Raster::new`; `Window::raster()` is borrowed.
///
/// ```mbt nocheck
/// let raster = Raster::new(64, 64).unwrap()
/// raster.fill_rect(0.0, 0.0, 64.0, 64.0, Rgba::rgb(0.2, 0.4, 0.8))
/// ```
pub struct Raster {
  priv mut inner : @bui.Raster
  priv mut owned : Bool
}

///|
/// The underlying `@bui` handle (escape hatch).
pub fn Raster::raw(self : Raster) -> @bui.Raster {
  self.inner
}

///|
/// C: `BuiRaster * BUI_raster_create(int width, int height)`
///
/// Creates an offscreen frame buffer of `width` x `height` pixels, or `None`
/// for a non-positive size / allocation failure.
pub fn Raster::new(width : Int, height : Int) -> Raster? {
  if width <= 0 || height <= 0 {
    return None
  }
  match @bui.raster_create(width, height) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// C: `void BUI_raster_free(BuiRaster * r)`
///
/// Frees an owned raster. A borrowed handle is a no-op returning `false`.
pub fn Raster::free(self : Raster) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.raster_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// C: `int BUI_raster_width(const BuiRaster * r)`
pub fn Raster::width(self : Raster) -> Int {
  @bui.raster_width(self.inner)
}

///|
/// C: `int BUI_raster_height(const BuiRaster * r)`
pub fn Raster::height(self : Raster) -> Int {
  @bui.raster_height(self.inner)
}

///|
/// C: `const uint32_t * BUI_raster_pixels(const BuiRaster * r)`
///
/// A copy of the frame pixels: row-major, `width * height * 4` bytes, each
/// pixel `0x00RRGGBB` (or premultiplied `0xAARRGGBB` when alpha is kept).
pub fn Raster::pixels(self : Raster) -> Bytes? {
  @bui.raster_pixels(self.inner)
}

///|
/// C: `void BUI_raster_set_alpha(BuiRaster * r, int on)`
///
/// Keeps alpha for transparent windows (premultiplied `0xAARRGGBB`).
pub fn Raster::set_alpha(self : Raster, on : Bool) -> Unit {
  @bui.raster_set_alpha(self.inner, if on { 1 } else { 0 })
}

///|
/// C: `int BUI_raster_alpha(const BuiRaster * r)`
pub fn Raster::alpha(self : Raster) -> Bool {
  @bui.raster_alpha(self.inner) != 0
}

///|
/// C: `void BUI_raster_clear(BuiRaster * r, int x, int y, int w, int h)`
///
/// Sets a rectangle of pixels to transparent (0), within the clip.
pub fn Raster::clear(self : Raster, x : Int, y : Int, w : Int, h : Int) -> Unit {
  @bui.raster_clear(self.inner, x, y, w, h)
}

///|
/// C: `void BUI_raster_invalidate(BuiRaster * r)`
///
/// Forces the next `end_frame` to report the whole frame as damaged.
pub fn Raster::invalidate(self : Raster) -> Unit {
  @bui.raster_invalidate(self.inner)
}

///|
/// C: `int BUI_raster_damage(const BuiRaster * r, const int (**r_rects)[4])`
///
/// Damaged rectangles from the last frame.
pub fn Raster::damage(self : Raster) -> Array[Rect] {
  let raw = @bui.raster_damage(self.inner)
  let out : Array[Rect] = []
  for i = 0; i < raw.length(); i = i + 1 {
    let (x, y, w, h) = raw[i]
    out.push({ x, y, w, h })
  }
  out
}

// ---- frames and clipping ---------------------------------------------------

///|
/// C: `void BUI_raster_begin_frame(BuiRaster * r, int width, int height)`
///
/// Starts a frame; resizes (and fully damages) when the size changes.
pub fn Raster::begin_frame(self : Raster, width : Int, height : Int) -> Unit {
  @bui.raster_begin_frame(self.inner, width, height)
}

///|
/// C: `void BUI_raster_end_frame(BuiRaster * r)`
///
/// Ends a frame and computes the damage list against the previous frame.
pub fn Raster::end_frame(self : Raster) -> Unit {
  @bui.raster_end_frame(self.inner)
}

///|
/// C: `void BUI_raster_end_frame_region(BuiRaster * r, int x, int y, int w, int h)`
///
/// Ends a frame that only changed the given region.
pub fn Raster::end_frame_region(self : Raster, x : Int, y : Int, w : Int, h : Int) -> Unit {
  @bui.raster_end_frame_region(self.inner, x, y, w, h)
}

///|
/// C: `void BUI_raster_set_clip(BuiRaster * r, int x, int y, int w, int h)`
///
/// Clips subsequent drawing (`w <= 0 || h <= 0` removes the clip).
pub fn Raster::set_clip(self : Raster, x : Int, y : Int, w : Int, h : Int) -> Unit {
  @bui.raster_set_clip(self.inner, x, y, w, h)
}

///|
/// C: `void BUI_raster_set_clip(BuiRaster * r, int x, int y, int w, int h)`
///
/// Removes the clip rectangle.
pub fn Raster::set_clip_none(self : Raster) -> Unit {
  @bui.raster_set_clip(self.inner, 0, 0, 0, 0)
}

// ---- immediate drawing -----------------------------------------------------

///|
/// C: `void BUI_raster_fill_rect(BuiRaster * r, float x, float y, float w, float h, const float rgba[4])`
pub fn Raster::fill_rect(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  color : Rgba
) -> Unit {
  @bui.raster_fill_rect(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    color.to_floats(),
  )
}

///|
/// C: `void BUI_raster_frame_rect(BuiRaster * r, float x, float y, float w, float h, float thickness, const float rgba[4])`
pub fn Raster::frame_rect(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  thickness : Double,
  color : Rgba
) -> Unit {
  @bui.raster_frame_rect(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    Float::from_double(thickness),
    color.to_floats(),
  )
}

///|
/// C: `void BUI_raster_round_rect(BuiRaster * r, float x, float y, float w, float h, float radius, const float rgba[4])`
pub fn Raster::round_rect(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  color : Rgba
) -> Unit {
  @bui.raster_round_rect(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    Float::from_double(radius),
    color.to_floats(),
  )
}

///|
/// C: `void BUI_raster_circle(BuiRaster * r, float cx, float cy, float radius, float line_width, const float rgba[4])`
///
/// Draws a disc (`line_width <= 0`) or a ring.
pub fn Raster::circle(
  self : Raster,
  cx : Double,
  cy : Double,
  radius : Double,
  line_width : Double,
  color : Rgba
) -> Unit {
  @bui.raster_circle(
    self.inner,
    Float::from_double(cx),
    Float::from_double(cy),
    Float::from_double(radius),
    Float::from_double(line_width),
    color.to_floats(),
  )
}

///|
/// C: `void BUI_raster_line(BuiRaster * r, float x1, float y1, float x2, float y2, float width, const float rgba[4])`
pub fn Raster::line(
  self : Raster,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  width : Double,
  color : Rgba
) -> Unit {
  @bui.raster_line(
    self.inner,
    Float::from_double(x1),
    Float::from_double(y1),
    Float::from_double(x2),
    Float::from_double(y2),
    Float::from_double(width),
    color.to_floats(),
  )
}

///|
/// C: `void BUI_raster_ellipse(BuiRaster * r, float cx, float cy, float rx, float ry, float line_width, const float rgba[4])`
///
/// Axis-aligned ellipse (`line_width <= 0` fills).
pub fn Raster::ellipse(
  self : Raster,
  cx : Double,
  cy : Double,
  rx : Double,
  ry : Double,
  line_width : Double,
  color : Rgba
) -> Unit {
  @bui.raster_ellipse(
    self.inner,
    Float::from_double(cx),
    Float::from_double(cy),
    Float::from_double(rx),
    Float::from_double(ry),
    Float::from_double(line_width),
    color.to_floats(),
  )
}

///|
fn points_flat(pts : Array[(Double, Double)]) -> FixedArray[Float] {
  let out : FixedArray[Float] = FixedArray::make(pts.length() * 2, 0.0)
  for i = 0; i < pts.length(); i = i + 1 {
    let (x, y) = pts[i]
    out[i * 2] = Float::from_double(x)
    out[i * 2 + 1] = Float::from_double(y)
  }
  out
}

///|
fn colors_flat(colors : Array[Rgba]) -> FixedArray[Float] {
  let out : FixedArray[Float] = FixedArray::make(colors.length() * 4, 0.0)
  for i = 0; i < colors.length(); i = i + 1 {
    let c = colors[i].to_floats()
    out[i * 4] = c[0]
    out[i * 4 + 1] = c[1]
    out[i * 4 + 2] = c[2]
    out[i * 4 + 3] = c[3]
  }
  out
}

///|
/// C: `void BUI_raster_polygon(BuiRaster * r, const float (*points)[2], int n, const float rgba[4])`
///
/// Filled (even-odd), anti-aliased polygon through `pts`.
pub fn Raster::polygon(self : Raster, pts : Array[(Double, Double)], color : Rgba) -> Unit {
  let flat = points_flat(pts)
  @bui.raster_polygon(self.inner, flat, pts.length(), color.to_floats())
}

///|
/// C: `void BUI_raster_points(BuiRaster * r, const float (*coords)[2], const float (*colors)[4], int count, float size)`
///
/// Draws one square of `size` pixels per point, each with its own colour.
/// `colors` must have one entry per point.
pub fn Raster::points(
  self : Raster,
  pts : Array[(Double, Double)],
  colors : Array[Rgba],
  size : Double
) -> Unit {
  if pts.length() == 0 || colors.length() != pts.length() {
    return
  }
  @bui.raster_points(
    self.inner,
    points_flat(pts),
    colors_flat(colors),
    pts.length(),
    Float::from_double(size),
  )
}

///|
/// C: `void BUI_raster_triangles(BuiRaster * r, const float (*coords)[2], const float (*colors)[4], int count)`
///
/// A list of triangles: three points and three colours each.
pub fn Raster::triangles(
  self : Raster,
  pts : Array[(Double, Double)],
  colors : Array[Rgba]
) -> Unit {
  if pts.length() == 0 || colors.length() != pts.length() {
    return
  }
  @bui.raster_triangles(self.inner, points_flat(pts), colors_flat(colors), pts.length())
}

///|
/// C: `void BUI_raster_gradient(BuiRaster * r, float x, float y, float w, float h, const float tl[4], const float tr[4], const float br[4], const float bl[4])`
///
/// Rectangle with bilinear corner colours (top-left, top-right, bottom-right,
/// bottom-left).
pub fn Raster::gradient(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  tl : Rgba,
  tr : Rgba,
  br : Rgba,
  bl : Rgba
) -> Unit {
  @bui.raster_gradient(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    tl.to_floats(),
    tr.to_floats(),
    br.to_floats(),
    bl.to_floats(),
  )
}

///|
/// Draws a horizontal two-colour gradient capsule (pill) at `(x, y, w, h)`
/// from `c0` on the left to `c1` on the right.
///
/// Built from the two end discs and a middle bilinear gradient so there are
/// no seams between cap and body. When `w <= h` (too narrow for two caps)
/// draws a solid rounded pill in the midpoint colour `c0.mix(c1, 0.5)`.
/// Non-positive `w` or `h` draws nothing.
///
/// ```mbt nocheck
/// raster.gradient_pill(10.0, 10.0, 120.0, 6.0, c_start, c_end)
/// ```
pub fn Raster::gradient_pill(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  c0 : Rgba,
  c1 : Rgba
) -> Unit {
  if w <= 0.0 || h <= 0.0 {
    return
  }
  if w <= h {
    self.round_rect(x, y, w, h, h * 0.5, c0.mix(c1, 0.5))
    return
  }
  let rad = h * 0.5
  let cy = y + rad
  self.circle(x + rad, cy, rad, 0.0, c0)
  self.circle(x + w - rad, cy, rad, 0.0, c1)
  self.gradient(x + rad, y, w - h, h, c0, c1, c1, c0)
}

///|
/// C: `void BUI_raster_shadow(BuiRaster * r, float x, float y, float w, float h, float radius, float size, float alpha)`
///
/// Soft drop shadow around a rounded box, fading out over `size` pixels.
pub fn Raster::shadow(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  size : Double,
  alpha : Double
) -> Unit {
  @bui.raster_shadow(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    Float::from_double(radius),
    Float::from_double(size),
    Float::from_double(alpha),
  )
}

///|
/// C: `void BUI_raster_box_shadow(BuiRaster * r, const float shape[4], float radius, float sigma, const float rgba[4], const float box[4], float box_radius)`
///
/// CSS outer `box-shadow`: the rounded `shape` blurred by `sigma`, drawn
/// only outside the rounded `box` that covers it.
pub fn Raster::box_shadow(
  self : Raster,
  shape : Rect,
  radius : Double,
  sigma : Double,
  color : Rgba,
  box : Rect,
  box_radius : Double
) -> Unit {
  let sh : FixedArray[Float] = [
    Float::from_double(shape.x.to_double()),
    Float::from_double(shape.y.to_double()),
    Float::from_double(shape.w.to_double()),
    Float::from_double(shape.h.to_double()),
  ]
  let bx : FixedArray[Float] = [
    Float::from_double(box.x.to_double()),
    Float::from_double(box.y.to_double()),
    Float::from_double(box.w.to_double()),
    Float::from_double(box.h.to_double()),
  ]
  @bui.raster_box_shadow(
    self.inner,
    sh,
    Float::from_double(radius),
    Float::from_double(sigma),
    color.to_floats(),
    bx,
    Float::from_double(box_radius),
  )
}

///|
/// C: `void BUI_raster_hsv_circle(BuiRaster * r, float cx, float cy, float radius, float value)`
///
/// HSV colour wheel (red at the bottom) at brightness `value`.
pub fn Raster::hsv_circle(self : Raster, cx : Double, cy : Double, radius : Double, value : Double) -> Unit {
  @bui.raster_hsv_circle(
    self.inner,
    Float::from_double(cx),
    Float::from_double(cy),
    Float::from_double(radius),
    Float::from_double(value),
  )
}

///|
/// C: `void BUI_raster_sphere(BuiRaster * r, float cx, float cy, float radius, const float light[3], const float rgba[4])`
///
/// Lit sphere (normal ball): `light` is the direction (x right, y up, z out).
pub fn Raster::sphere(
  self : Raster,
  cx : Double,
  cy : Double,
  radius : Double,
  light : (Double, Double, Double),
  color : Rgba
) -> Unit {
  let (lx, ly, lz) = light
  let l : FixedArray[Float] = [
    Float::from_double(lx),
    Float::from_double(ly),
    Float::from_double(lz),
  ]
  @bui.raster_sphere(
    self.inner,
    Float::from_double(cx),
    Float::from_double(cy),
    Float::from_double(radius),
    l,
    color.to_floats(),
  )
}

///|
/// Corner bit: top-left rounded corner for `Raster::widget` (`BUI_CORNER_TOP_LEFT`).
pub const CORNER_TOP_LEFT : Int32 = @bui.BUI_CORNER_TOP_LEFT

///|
/// Corner bit: top-right rounded corner (`BUI_CORNER_TOP_RIGHT`, value `2`).
pub const CORNER_TOP_RIGHT : Int32 = @bui.BUI_CORNER_TOP_RIGHT

///|
/// Corner bit: bottom-right rounded corner (`BUI_CORNER_BOTTOM_RIGHT`, value `4`).
pub const CORNER_BOTTOM_RIGHT : Int32 = @bui.BUI_CORNER_BOTTOM_RIGHT

///|
/// Corner bit: bottom-left rounded corner (`BUI_CORNER_BOTTOM_LEFT`, value `8`).
pub const CORNER_BOTTOM_LEFT : Int32 = @bui.BUI_CORNER_BOTTOM_LEFT

///|
/// All four corners rounded (`CORNER_TOP_LEFT | CORNER_TOP_RIGHT | CORNER_BOTTOM_RIGHT | CORNER_BOTTOM_LEFT`, value `15`).
pub const CORNER_ALL : Int32 = @bui.BUI_CORNER_ALL

///|
/// C: `void BUI_raster_widget(BuiRaster * r, float x, float y, float w, float h, float radius, int corners, const float inner_top[4], const float inner_bottom[4], const float outline[4], float outline_width, const float emboss[4])`
///
/// One Blender widget base in a single pass: gradient fill from `inner_top`
/// to `inner_bottom`, an inside `outline` of `outline_width`, an `emboss`
/// line below the box. Any colour may be `None`; corners not in `corners`
/// (`CORNER_*` constants in `@kit`, or `BUI_CORNER_*` bits, e.g. `CORNER_ALL`
/// for `15`) are square. `outline_width` defaults to `0.0` (an omitted
/// `outline_width` draws no visible outline even when `outline` is given);
/// omitting both `inner_top` and `inner_bottom` draws an outline-only shape.
/// For convenience wrappers with a visible default border width see
/// `Raster::round_box` and `Raster::round_outline`.
pub fn Raster::widget(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  corners : Int,
  inner_top? : Rgba,
  inner_bottom? : Rgba,
  outline? : Rgba,
  outline_width? : Double,
  emboss? : Rgba
) -> Unit {
  let z : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  let mut have = 0
  let it = match inner_top {
    Some(c) => {
      have = have | 1
      c.to_floats()
    }
    None => z
  }
  let ib = match inner_bottom {
    Some(c) => {
      have = have | 2
      c.to_floats()
    }
    None => z
  }
  let ol = match outline {
    Some(c) => {
      have = have | 4
      c.to_floats()
    }
    None => z
  }
  let em = match emboss {
    Some(c) => {
      have = have | 8
      c.to_floats()
    }
    None => z
  }
  @bui.raster_widget_opts(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    Float::from_double(radius),
    corners,
    have,
    it,
    ib,
    ol,
    Float::from_double(outline_width.unwrap_or(0.0)),
    em,
  )
}

///|
/// Draws a rounded box on `rect` with solid fill (`fill`, or vertical gradient
/// from `fill` to `fill_bottom` when both given), optional inside border
/// (`outline`) and corner selection (`corners`, default `CORNER_ALL`).
///
/// Unlike `Raster::widget`, `outline_width` defaults to `1.0` so passing
/// `outline` alone draws a visible 1 px border (C clamps radius to half size).
///
/// ```mbt nocheck
/// raster.round_box(@kit.Rect::new(8, 8, 120, 32), 6.0, fill=bg, outline=border)
/// ```
pub fn Raster::round_box(
  self : Raster,
  rect : Rect,
  radius : Double,
  fill? : Rgba,
  fill_bottom? : Rgba,
  outline? : Rgba,
  outline_width? : Double,
  corners? : Int
) -> Unit {
  let ib = match fill_bottom {
    Some(b) => Some(b)
    None => fill
  }
  let cs = corners.unwrap_or(CORNER_ALL)
  self.widget(
    rect.x.to_double(),
    rect.y.to_double(),
    rect.w.to_double(),
    rect.h.to_double(),
    radius,
    cs,
    inner_top?=fill,
    inner_bottom?=ib,
    outline?=outline,
    outline_width=outline_width.unwrap_or(1.0),
  )
}

///|
/// Draws a rounded-rectangle outline on `rect` with no interior fill
/// (`width` pixels wide, default `1.0`; `corners` default `CORNER_ALL`).
pub fn Raster::round_outline(
  self : Raster,
  rect : Rect,
  radius : Double,
  color : Rgba,
  width? : Double,
  corners? : Int
) -> Unit {
  self.round_box(
    rect,
    radius,
    outline=color,
    outline_width=width.unwrap_or(1.0),
    corners=corners.unwrap_or(CORNER_ALL),
  )
}

// ---- text ------------------------------------------------------------------

///|
/// C: `void BUI_raster_set_font(BuiRaster * r, const char * family, int flags)`
///
/// Selects the face used by `Raster::text` (`""` = the UI font).
pub fn Raster::set_font(self : Raster, family : String, flags : Int) -> Unit {
  @bui.raster_set_font(self.inner, family, flags)
}

///|
/// C: `int BUI_raster_text(BuiRaster * r, float x, float y, const char * utf8, int len, float size, const float rgba[4])`
///
/// Draws `text` with its baseline at `y` (the pen starts at `x`) at em size
/// `size` in pixels; returns the drawn width.
///
/// Font state note: the raster keeps its current `(family, flags)` font face.
/// `flags` is only applied by this method together with `family`; when
/// `family` is omitted the previously selected font on the raster is used
/// (and is left unchanged). Use `Raster::text_fit` to set both family and
/// flags explicitly on every call and ellipsize to a width budget.
pub fn Raster::text(
  self : Raster,
  text : String,
  x : Double,
  y : Double,
  size : Double,
  color : Rgba,
  flags? : Int,
  family? : String
) -> Int {
  let fl = flags.unwrap_or(0)
  match family {
    Some(f) => self.set_font(f, fl)
    None => ()
  }
  @bui.raster_text(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    text,
    utf8_byte_len(text),
    Float::from_double(size),
    color.to_floats(),
  )
}

///|
/// Draws `text` ellipsized to fit `max_width` pixels and returns the drawn
/// pixel width (baseline at `y`, pen starts at `x`).
///
/// Unlike `Raster::text`, this always sets the raster font to
/// `(family.unwrap_or(""), flags.unwrap_or(0))` before measuring and drawing,
/// so `flags` (such as `FONT_BOLD`) always take effect and bold/font choices
/// never leak in from earlier unrelated draws. Measurement and drawing use
/// the exact same `(family, flags, size)` parameters. Ellipsizing uses
/// `text_ellipsize` (see there for truncation rules).
pub fn Raster::text_fit(
  self : Raster,
  text : String,
  x : Double,
  y : Double,
  max_width : Double,
  size : Double,
  color : Rgba,
  flags? : Int32,
  family? : String,
) -> Int32 {
  let fam = family.unwrap_or("")
  let fl = flags.unwrap_or(0)
  self.set_font(fam, fl)
  let fitted = text_ellipsize(text, max_width, family=fam, size~, flags=fl)
  @bui.raster_text(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    fitted,
    utf8_byte_len(fitted),
    Float::from_double(size),
    color.to_floats(),
  )
}

///|
/// C: `void BUI_raster_text_run(BuiRaster * r, float x, float y, const BuiTextRun * run, const float rgba[4])`
///
/// Draws a prepared run with its baseline at `y`.
pub fn Raster::text_run(self : Raster, x : Double, y : Double, run : TextRun, color : Rgba) -> Unit {
  @bui.raster_text_run(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    run.inner,
    color.to_floats(),
  )
}

// ---- images, meshes, views ------------------------------------------------

///|
/// C: `void BUI_raster_image(BuiRaster * r, float x, float y, float w, float h, const BuiPixmap * img, const float src[4], float alpha, int flags)`
///
/// Draws premultiplied `0xAARRGGBB` pixels `px` (`iw` x `ih`) into
/// `(x, y, w, h)` times `alpha`. `src` selects a source rectangle in image
/// pixels (`None` = the whole image); `nearest` uses nearest-texel sampling.
pub fn Raster::image(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  px : Bytes,
  iw : Int,
  ih : Int,
  src? : Rect,
  alpha? : Double,
  nearest? : Bool,
  key? : UInt64
) -> Unit {
  let srcf : FixedArray[Float]? = match src {
    Some(r) =>
      Some([
        Float::from_double(r.x.to_double()),
        Float::from_double(r.y.to_double()),
        Float::from_double(r.w.to_double()),
        Float::from_double(r.h.to_double()),
      ])
    None => None
  }
  @bui.raster_image_pixels(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    px,
    iw,
    ih,
    srcf,
    key.unwrap_or(0UL),
    @bui.BUI_PIXMAP_ARGB,
    0UL,
    Float::from_double(alpha.unwrap_or(1.0)),
    if nearest.unwrap_or(false) {
      @bui.BUI_IMAGE_NEAREST
    } else {
      0
    },
  )
}

///|
/// C: `void BUI_raster_mesh(BuiRaster * r, const BuiMeshVertex * vtx, int n_vtx, const void * idx, int n_idx, int flags, int tex, const float clip[4], float ox, float oy)`
///
/// Draws indexed triangles. `xyuv` holds `(x, y, u, v)` per vertex, `cols`
/// one `0xAABBGGRR` colour per vertex, `idx` triangle indices, `texture` a
/// `Texture` id (`0` = white).
pub fn Raster::mesh(
  self : Raster,
  xyuv : FixedArray[Float],
  cols : FixedArray[Int],
  idx : FixedArray[Int],
  n_vertices : Int,
  nearest? : Bool,
  texture? : Int,
  clip? : FixedArray[Float],
  ox? : Float,
  oy? : Float
) -> Unit {
  let flags = if nearest.unwrap_or(false) {
    @bui.BUI_MESH_NEAREST
  } else {
    0
  }
  @bui.raster_mesh_arrays(
    self.inner,
    xyuv,
    n_vertices,
    cols,
    idx,
    idx.length(),
    flags,
    texture.unwrap_or(0),
    clip,
    ox.unwrap_or(0.0),
    oy.unwrap_or(0.0),
  )
}

///|
/// C: `void BUI_raster_view(const BuiRaster * src, BuiRaster * dst, int x0, int y0, int x1, int y1)`
///
/// Rebinds `self` to a non-owning view drawing into the `[x0, x1) x [y0, y1)`
/// clip region of `src`'s pixels. `self`'s previous owned raster (if any) is
/// freed only after the new view storage is allocated; the view shares `src`'s
/// pixels and its own storage is freed safely on GC without calling
/// `BUI_raster_free` on shared buffers. Keep `src` alive while drawing through
/// the view.
pub fn Raster::view(self : Raster, src : Raster, x0 : Int, y0 : Int, x1 : Int, y1 : Int) -> Unit {
  match @bui.raster_view_create(src.inner, x0, y0, x1, y1) {
    Some(v) => {
      if self.owned && self.inner.is_owned() {
        @bui.raster_free(self.inner)
      }
      self.inner = v
      self.owned = false
    }
    None => ()
  }
}

///|
/// C: `size_t BUI_raster_view_size(void)`
///
/// Bytes a view buffer needs.
pub fn raster_view_size() -> Int {
  @bui.raster_view_size().to_int()
}

///|
/// C: `void BUI_raster_widget_base(BuiRaster * r, const BuiWidgetBase * params)`
///
/// One Blender widget base described by a `@bui.WidgetBase` value.
pub fn Raster::widget_base(self : Raster, params : @bui.WidgetBase) -> Unit {
  @bui.raster_widget_base(self.inner, params)
}

///|
/// C: `void BK_draw_widget(BuiRaster * r, const BKWidgetDraw * w)`
///
/// Draws one kit widget described by a raw `@bui.WidgetDraw` box; see
/// `Raster::draw_widget` for the typed `@kit.WidgetDraw` entry.
pub fn Raster::draw_widget_raw(self : Raster, w : @bui.WidgetDraw) -> Unit {
  @bui.draw_widget(self.inner, w)
}

///|
/// C: `void BUI_raster_gpu_*` / `BUI_pixmap_read` helpers that belong to
/// raster use: read rows of a pixmap as premultiplied `0xAARRGGBB`.
pub fn pixmap_read(
  px : Bytes,
  iw : Int,
  ih : Int,
  format : Int,
  y0 : Int,
  rows : Int
) -> Bytes? {
  @bui.pixmap_read_rgba(px, iw, ih, format, y0, rows)
}
