// Upstream-compatible `Painter`: builds the same `BKCanvasItem` display list
// that upstream `blenderui::Painter` builds, and renders it through a real kit
// `canvas` node + `Context` into an offscreen premultiplied raster that is
// composited into the `@ui` page (`kit_canvas`). This keeps kit text anchors,
// oval fill+stroke, arcs, images, GPU effects + software fallbacks and render
// target passes 1:1 with C kit behaviour.

///|
/// Axis-aligned rectangle in logical pixels (`origin` + `size` of upstream
/// `Bounds<f32>`).
///
/// Pure geometry value (`Eq`, fields `x`, `y`, `w`, `h` public) with no transform
/// attached. When passed to `Painter` drawing methods, `x` and `y` are
/// interpreted in the same box/window space as `Painter`'s input coordinates
/// (`Painter` subtracts its `ox`/`oy` offsets to get canvas-local pixels). Also
/// describes the element box (`b`) passed to `kit_canvas`'s `paint(b, p)`
/// callback, where `b.x`/`b.y` are in page raster pixels.
#derive(Eq)
pub(all) struct RectF {
  /// Left x coordinate in logical pixels (origin of the rectangle; may be negative).
  x : Double
  /// Top y coordinate in logical pixels (`y` increases downward; may be negative).
  y : Double
  /// Width in logical pixels (drawing methods such as `fill` and `quad` skip `w <= 0.0`).
  w : Double
  /// Height in logical pixels (drawing methods such as `fill` and `quad` skip `h <= 0.0`).
  h : Double
}

///|
/// Creates a rectangle `{ x, y, w, h }` with origin `(x, y)` and size `(w, h)`
/// in logical pixels (values are stored as given, without clamping `w` or `h`).
///
/// `x`, `y`, `w` and `h` are all `Double` values in pixels. Prefer positive
/// `w` and `h` for drawing (`Painter::fill` and `Painter::quad` skip rectangles
/// whose width or height is `<= 0.0`); negative origin coordinates such as
/// negative `x` or `y` are allowed (useful for offscreen starts or relative
/// offsets, e.g. `RectF::new(b.x - 4.0, b.y - 2.0, b.w + 8.0, b.h + 4.0)`).
pub fn RectF::new(x : Double, y : Double, w : Double, h : Double) -> RectF {
  { x, y, w, h }
}

///|
/// Whether point `(px, py)` (in the same pixel space as `self`) lies inside this
/// rectangle: inclusive on left (`px >= x`) and top (`py >= y`), exclusive on
/// right (`px < x + w`) and bottom (`py < y + h`). Returns `false` everywhere
/// when `w <= 0.0` or `h <= 0.0`.
pub fn RectF::contains(self : RectF, px : Double, py : Double) -> Bool {
  px >= self.x && py >= self.y && px < self.x + self.w && py < self.y + self.h
}

///|
/// Returns the arithmetic centre `(x + w / 2.0, y + h / 2.0)` of this rectangle
/// as a `(Double, Double)` pair in the same pixel coordinate space as `self`.
///
/// Pure calculation over `self` fields — does not account for painter `ox`/`oy`
/// offsets (compute centre from the rectangle before passing coordinates to a
/// `Painter`, since `Painter` applies `ox`/`oy` itself). For a square or box in
/// canvas-local space `(0, 0, w, h)` this returns `(w / 2, h / 2)`.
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
/// Display-list painter: records `@kit.CanvasItem` display-list items (the
/// `BKCanvasItem` equivalents of upstream `blenderui::Painter`) rendered by
/// `kit_canvas` through a kit `canvas` node + `@kit.Context` into an offscreen
/// premultiplied raster composited into the `@ui` page.
///
/// Coordinate space: arguments to drawing methods are in box/window pixel
/// coordinates — the same space as the `RectF` box passed to `kit_canvas`'s
/// `paint(b, p)` callback (just like upstream `canvas(move |b, p| ...)`). The
/// painter subtracts its fixed origin offsets `ox`/`oy` from `x`, `y`, rect
/// origins, polyline points and clip rects so items land in canvas-local space.
/// `kit_canvas` creates its `Painter` with `Painter::new(ox=b.x, oy=b.y)`, so
/// inside a `kit_canvas` callback draw using box-relative positions such as
/// `b.x + 10.0`, `b.y + 8.0` (which map to canvas-local `(10, 8)`). With a
/// standalone `Painter::new()` (`ox = oy = 0.0`), input coordinates are already
/// canvas-local pixels.
///
/// State, alpha and item metadata:
/// - Colors are `@kit.Rgba` (`r`, `g`, `b`, `a` straight alpha channels in `0..1`;
///   helpers `rgb`, `rgba`, `with_alpha`, `fade`, `transparent` build them).
/// - `set_opacity(op)` sets the painter opacity factor (default `1.0`) whose
///   alpha is multiplied into subsequently pushed fill/stroke/text colors and
///   `image`/`image_rgba` alpha. It does not apply to `image_file*`, `effect`,
///   `effect_to` or `clear_target`, and `clear()` does not reset it.
/// - Every recorded item gets a 1-based sequential `id` (`1, 2, ...`, reset by
///   `clear()`) and `no_hit = true`: items never hit-test individually on the
///   kit canvas node — pointer events belong to the `<canvas>` DOM element.
/// - Each item pushed inside `with_clip` gets the current clip rectangle
///   stamped onto it at push time. There is no transform matrix or general
///   push/pop state stack on `Painter` (only `opacity` and `clip` state; use
///   `Pen` in `pen.mbt` for scaled design-unit coordinates).
///
/// Example:
/// ```mbt nocheck
/// let p = Painter::new()
/// p.fill(RectF::new(0.0, 0.0, 120.0, 32.0), rgb(0x2b5cd7))
/// p.quad(RectF::new(0.0, 40.0, 120.0, 32.0), 6.0, rgb(0x1e2430), rgb(0x4a90e2), 1.5)
/// p.text(10.0, 8.0, "Ready", 14.0, rgb(0xffffff))
/// let recorded = p.count()
/// ignore(recorded)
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
/// Creates an empty display-list painter with opacity `1.0`, no clip and item
/// count `0`. `ox` and `oy` (both default `0.0`, in pixels) are subtracted from
/// all input coordinates to map box/window space into canvas-local space
/// (`kit_canvas` passes the element box's `x` and `y`).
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
/// Sets (replaces, rather than multiplies onto) the painter's current opacity
/// factor to `op` (intended range `0.0..1.0`; stored as given, not clamped).
///
/// Applies only to items recorded after the call: shape and text colors
/// (`fill`, `quad`, `oval`, `line`, `polygon`, `arc`, `text`, `text_full`) get
/// their alpha channel multiplied by `op` (RGB channels are unchanged,
/// straight-alpha style; an input color with `a = 0` stays fully transparent),
/// and `image` / `image_rgba` multiply their `alpha` parameter by `op` into
/// kit's `fade = 1.0 - alpha * op`. Does not affect `image_file*`,
/// `effect`/`effect_to`/`clear_target`, or items already in the list. Note
/// `line`/`polygon`/`text_full` test `color.a <= 0.0` before applying `op`, so
/// `op = 0.0` with an opaque `color` can still push a zero-alpha (invisible)
/// item. Reset with `set_opacity(1.0)`; `clear()` does not reset it.
pub fn Painter::set_opacity(self : Painter, op : Double) -> Unit {
  self.opacity = op
}

///|
/// Returns the number of `@kit.CanvasItem` items currently recorded in this
/// painter's display list. Items skipped by guards (e.g. `fill` with
/// `w <= 0.0` or effective alpha `<= 0.0`, `line` with fewer than 2 points or
/// `color.a <= 0.0`) are not counted; items inside a `with_clip` still count
/// (their clip is applied when kit renders them).
pub fn Painter::count(self : Painter) -> Int {
  self.items.length()
}

///|
/// Drops all recorded items (`items.clear()`) and resets the item `id` sequence
/// to `0` (the next pushed item gets `id = 1`). Leaves the painter's `opacity`
/// (`set_opacity`) and `ox`/`oy` unchanged, and does not clear the target canvas
/// until the next draw renders this painter's items.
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
/// Records a filled axis-aligned rectangle `r` in color `c` (upstream
/// `p.fill(bounds, color)`).
///
/// `r` is in box/window pixels (`r.x - ox`, `r.y - oy` in canvas-local space);
/// `c` is `@kit.Rgba` with straight alpha (`0..1`), whose alpha is multiplied by
/// the painter's current opacity (`set_opacity`). Records nothing and returns
/// early when the effective fill alpha is `<= 0.0` or `r.w <= 0.0` or
/// `r.h <= 0.0`. Respects the active `with_clip` rectangle.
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
/// Records a rounded rectangle over `r` with corner `radius` and optional
/// border (`quad` in upstream `Painter`): `round_rect` item when the clamped
/// radius is positive, plain `rect` item when it is `0`.
///
/// Units are pixels: `r` in box/window space, `radius` (corner radius) clamped
/// to `0.0 .. min(r.w, r.h) / 2.0`, and stroke `width`. A `width <= 0.0`
/// disables the outline entirely (outline color replaced with `transparent()`);
/// `0.0 < width < 1.0` is raised to `1.0` px. `fill` and `outline` are `@kit.Rgba`
/// (straight alpha) with their alpha multiplied by painter opacity (`set_opacity`).
/// Records nothing when `r.w <= 0.0` or `r.h <= 0.0`, or when neither fill
/// (effective alpha `> 0.0`) nor outline (enabled and effective alpha `> 0.0`)
/// would be drawn.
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
/// Records an ellipse inscribed in bounding box `r` (upstream `p.oval(bounds,
/// fill, outline, width)`). Use a square `r` (`w == h`) for a circle.
///
/// `r` is in box/window pixels; `fill` and `outline` are `@kit.Rgba` (straight
/// alpha, multiplied by painter opacity). `width` (outline width in pixels)
/// follows `quad`'s rule: `width <= 0.0` disables the outline and
/// `0.0 < width < 1.0` becomes `1.0` px. Pass `transparent()` as `fill` or
/// `outline` for stroke-only or fill-only ellipses. Unlike `fill`/`quad`, this
/// method always pushes an item (kit ignores transparent paints / empty
/// geometry at render time).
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
/// Records an open polyline (`@kit.CanvasItem::line`) through `pts` (window/box
/// pixel coordinates, shifted by `-ox, -oy` into canvas space, as upstream `p.line`).
///
/// Requires at least 2 points and `color.a > 0.0` (input alpha checked before
/// multiplying by painter opacity); otherwise records nothing. `color` is
/// `@kit.Rgba` whose alpha is multiplied by painter opacity for the stroke.
/// `width` is stroke width in pixels clamped to a minimum of `1.0` px
/// (`max(width, 1.0)`). The polyline is not closed automatically — repeat the
/// first point at the end for a closed stroke, or use `polygon` for a filled
/// closed shape.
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
/// Records a filled closed polygon (`@kit.CanvasItem::polygon`) through `pts`
/// (box/window pixel coordinates shifted by `-ox, -oy`, as upstream `p.polygon`).
///
/// Requires at least 3 points and `color.a > 0.0` (checked on input `color.a`
/// before multiplying by painter opacity); otherwise records nothing. `color`
/// is `@kit.Rgba` fill paint with alpha multiplied by painter opacity. Fill
/// only — no stroke outline is added (use `line` for an outline).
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
/// Records a filled pie slice (`@kit.CanvasItem::arc`, Tk pieslice: wedge from
/// the ellipse centre along the arc and back to the centre, `p.arc` upstream).
///
/// The ellipse is bounded by `r` (use a square `r` for a circular sector).
/// Angles `start` and `extent` are in degrees **counter-clockwise from 3 o'clock**
/// on screen: `0` = 3 o'clock (east), `90` = 12 o'clock (north), `180` = 9 o'clock
/// (west), `270` = 6 o'clock (south); positive `extent` sweeps counter-clockwise
/// and negative `extent` sweeps clockwise. This differs from the dial helpers
/// `arc_points` / `Pen::arc` / `Pen::ray` (`pen.mbt`), which measure clockwise
/// from 12 o'clock. `color` is `@kit.Rgba` fill paint with alpha multiplied by
/// painter opacity (`set_opacity`). Always pushes an item (no pre-filter on
/// alpha/size).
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
/// Records text `s` with its anchor at `(x, y)` in box/window pixels (shifted by
/// `-ox, -oy`), font size `size` in pixels and `@kit.Rgba` color `color` (upstream
/// `p.text`, anchor `N|W` = top-left).
///
/// Delegates to `text_full` with default `flags = 0`, kit default UI font family
/// and `anchor = @kit.ANCHOR_N | @kit.ANCHOR_W` (top-left at `(x, y)`).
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
/// Records text `s` with font style `flags`, font family `family` and alignment
/// `anchor` (`BK_ANCHOR_*` bits, exposed as `@kit.ANCHOR_*` constants).
///
/// - `(x, y)` is the anchor point in box/window pixels (shifted by `-ox, -oy`).
/// - `size` is font size in pixels (kit treats `size = 0` as UI font size).
/// - `color` is `@kit.Rgba` (straight alpha), alpha multiplied by painter opacity.
/// - `flags` (default `0`) combines glyph style bits with `|`: `@kit.FONT_BOLD`
///   (`1`), `@kit.FONT_ITALIC` (`2`), `@kit.FONT_UNDERLINE` (`4`).
/// - `family` (default `None`) overrides the font family; `None` uses kit's UI font.
/// - `anchor` (default `@kit.ANCHOR_N | @kit.ANCHOR_W`, value `5`) combines
///   `@kit.ANCHOR_N` (`1`), `@kit.ANCHOR_S` (`2`), `@kit.ANCHOR_W` (`4`),
///   `@kit.ANCHOR_E` (`8`) and specifies which point of the text box sits at
///   `(x, y)` (for example `@kit.ANCHOR_S | @kit.ANCHOR_E` = bottom-right);
///   passing `anchor=0` centres the text at `(x, y)`.
///
/// Skips and records nothing when `s` is empty or whitespace-only
/// (`s.trim().length() == 0`) or `color.a <= 0.0` (checked on input alpha before
/// multiplying by painter opacity). `family` is stored on the item as
/// `it.family = Some(f)` when given.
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
/// Records drawing decoded kit image `image : @kit.ImBuf` stretched into `r`
/// (`@kit.Fit::Fill`, ignoring aspect ratio; upstream `p.image(bounds, image)`).
///
/// `r` is in box/window pixels (shifted by `-ox, -oy`). Source is passed as
/// `@kit.ImageSource::ImBuf(image)` (borrowed buffer handle kept alive by kit
/// while the item references it). Effective alpha is
/// `alpha.unwrap_or(1.0) * self.opacity`, mapped to kit's fade-out factor
/// `fade = 1.0 - a` (`0.0` = opaque, `1.0` = not drawn), so both `alpha` and
/// `set_opacity` affect this item. Always pushes an item.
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
/// Records drawing raw straight (unpremultiplied) RGBA pixel bytes `px` into
/// rectangle `r` stretched with `@kit.Fit::Fill`.
///
/// `px` must contain `iw * ih * 4` bytes in row-major `R, G, B, A` byte order
/// (`@kit.ImageSource::Pixels(px, iw, ih)` — copied by the kit item, so `px` need
/// not outlive the painter afterwards). `r` is in box/window pixels (shifted by
/// `-ox, -oy`). Effective alpha is `alpha.unwrap_or(1.0) * self.opacity`,
/// recorded as `fade = 1.0 - a` (`0.0` opaque, `1.0` not drawn). Always pushes
/// an item.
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
/// Records an image file at path `src` decoded through kit's image cache
/// (`@kit.ImageSource::Source(src, Fit::Fill)`), stretched to fill `r`
/// (`@kit.Fit::Fill`, like CSS `object-fit: fill`; upstream `image_file`).
///
/// Animation frames auto-play by default (kit `frame = 0`: loops per the file's
/// rules, paused while off screen). Records nothing when `src == ""`. Painter
/// `opacity` (`set_opacity`) is not applied to `image_file*` items (`fade` stays
/// `0.0`); use `with_clip` to clip or `image`/`image_rgba` when opacity control
/// is needed. For aspect-preserving fill see `image_file_cover`, and for
/// holding one animation frame see `image_file_frame`.
pub fn Painter::image_file(self : Painter, r : RectF, src : String) -> Unit {
  self.image_file_fit(r, src, @kit.Fit::Fill, None)
}

///|
/// `object-fit: cover` variant of `image_file` (upstream `image_file_cover`):
/// scales the decoded image `src` with `@kit.Fit::Cover` to fill `r` preserving
/// aspect ratio, cropping overflow outside `r`.
///
/// Auto-plays animation frames (`frame = 0`). Records nothing when `src == ""`.
/// Painter `opacity` (`set_opacity`) is not applied.
pub fn Painter::image_file_cover(self : Painter, r : RectF, src : String) -> Unit {
  self.image_file_fit(r, src, @kit.Fit::Cover, None)
}

///|
/// Image file held at an animation frame (`image_file` upstream `image_file_frame`,
/// with `fit = @kit.Fit::Fill`).
///
/// `frame` is a required positional `Int?` argument (pass `None` or `Some(n)`
/// explicitly):
/// - `None`: auto-plays the animation (kit `frame = 0`, each frame for its delay,
///   looping as the file says).
/// - `Some(n)`: holds 0-based frame `n` — converts to kit `frame = (n + 1)` clamped
///   to `1..2147483647` because kit `frame = k > 0` displays 0-based frame `k - 1`.
///   Negative `n` clamps to kit frame `1` (frame 0).
///
/// Records nothing when `src == ""`. Painter `opacity` is not applied.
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
/// Records a GPU shader effect item (`@kit.CanvasItem::effect`) over box `r`
/// with optional software fallback image (upstream `p.effect`).
///
/// `effect_id` is a registered shader id (`> 0`, from `Fx::id()` or
/// `@ext.ShaderEffect::id()` / `Fx::effect().id()`). The shader runs its
/// `vec4 effect(vec2 p)` with `p` in pixels inside the box (`box_size` available)
/// and reads float uniforms `U[0..]` from `floats` (`Double` values passed to
/// GPU floats; kit reads the shader's declared `n_floats` count and missing
/// entries default to `0`). `inputs` lists BUI texture/render-target ids sampled
/// as input textures (`input_color`/`input_size`/`input_raw`, unused slots `0`).
///
/// `fallback` (optional `@kit.ImageSource`, e.g. `Pixels(...)` or an image file
/// source) is drawn into `r` wherever the GPU cannot run the shader (software
/// raster, no shader compiler, compile error); when omitted and the GPU cannot
/// run the shader, nothing is drawn for the item. Items render in display-list
/// order with painter `clip` applied (`with_clip`), but painter `set_opacity` is
/// not applied (`fade` stays `0.0`). Always pushes an item.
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
/// Records a GPU render-target pass (`@kit.CanvasItem::pass`) running shader
/// `effect_id` into render target texture `target` (upstream `p.effect_to`).
///
/// `target` is a kit render-target texture id (e.g. from `@kit.Target` / a
/// render target's raw target id). The shader samples BUI texture/target ids in
/// `inputs` and reads `U[0..]` from `floats` (same convention as `effect`).
/// Pass semantics (`BK_ITEM_PASS`):
/// - Draws nothing into the canvas itself — its output goes into `target` over
///   the whole target (not clipped to `r`); nothing is blended and float
///   targets are not clamped (`p` is pixel position in the target with `row 0`
///   first, `box_size` is the target's size).
/// - `r` (converted to canvas-local pixels by subtracting `ox`/`oy`) is the owning canvas item's box: passes are
///   recorded in display-list order with other canvas items and run once per
///   full canvas redraw, before items that sample what they drew. Painter
///   `set_opacity` is not applied.
/// - Runs only where the GPU can execute effects — there is no CPU fallback
///   for passes (`effect_to` and `clear_target` do nothing on a software-only
///   raster). A pass must not sample the same target it writes into; ping-pong
///   between two targets for feedback simulations. Follow with `Painter::effect`
///   (or another pass sampling `target`) referencing `target` to use the result.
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
///
/// Records a `BK_ITEM_PASS` item with `effect = 0` and `floats =
/// [color.r, color.g, color.b, color.a]`: kit's pass rule for `effect = 0` fills
/// the target with those 4 floats instead of running a shader. The whole target
/// `target` is filled (not `r` — `r` is only the canvas box ordering this pass in
/// the canvas display list). `color` channels are passed as given without
/// applying painter `set_opacity` or `ox`/`oy` offsets to `color`. Shares
/// `effect_to`'s pass scheduling and GPU-only execution rules (no CPU fallback).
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
/// Runs `body(self)` with subsequent drawing clipped to rectangle `r`
/// (intersected with the current clip), then restores the previous clip.
///
/// `r` is given in box/window pixels and converted to an integer canvas-local
/// pixel `@kit.Rect` via outward rounding (`floor` of `x - ox` / `y - oy`, `ceil`
/// of `x + w - ox` / `y + h - oy`). When an outer clip is already active, the
/// new clip is the intersection of outer and inner; disjoint nested clips
/// collapse to an empty `0x0` rectangle at `(0, 0)`. Clip is enforced when kit
/// renders each item (via `it.clip` stamped on every item pushed inside `body`),
/// so `p.count()` still includes items drawn inside a clip — even inside an
/// empty intersection.
///
/// Scoped via callback rather than manual push/pop calls: the previous clip
/// (including `None`) is restored after `body` returns normally, while items
/// already recorded keep their stamped `clip` permanently. `with_clip` does
/// not save or restore `opacity` (`set_opacity` inside `body` persists after
/// `with_clip` returns).
///
/// Example:
/// ```mbt nocheck
/// let p = Painter::new()
/// p.with_clip(RectF::new(0.0, 0.0, 50.0, 50.0), fn(inner : Painter) -> Unit {
///   inner.fill(RectF::new(0.0, 0.0, 100.0, 100.0), rgb(0x22aa55))
///   inner.with_clip(RectF::new(60.0, 0.0, 20.0, 20.0), fn(deep : Painter) -> Unit {
///     deep.fill(RectF::new(60.0, 0.0, 10.0, 10.0), rgb(0xff0000))
///   })
/// })
/// ignore(p.count())
/// ```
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
/// Builds an `<canvas>` `@html.Html` view backed by a native kit `canvas`
/// display list rendered by a `Painter` (upstream `canvas(move |b, p| ...)`).
///
/// Wraps `@ui.canvas`: each time the element paints at page raster rectangle
/// `(x, y, w, h)`:
/// 1. Gets (or lazily creates) a process-global offscreen kit surface cached by
///    `id` (`KitSurface`: non-opaque root `Frame` + kit `Canvas` `Node` +
///    `@kit.Context` + premultiplied-alpha `@kit.Raster`, resized to
///    `max(ceil(w), 1) x max(ceil(h), 1)` pixels when dimensions change).
/// 2. Creates a fresh `Painter::new(ox=x, oy=y)` and calls `paint(box, p)` with
///    `box = RectF::new(x, y, w, h)` in page raster pixels. Because `p` subtracts
///    `b.x`/`b.y` (`ox`/`oy`), pass coordinates relative to the element box such
///    as `RectF::new(b.x + dx, b.y + dy, w, h)` (not bare `(0, 0, ...)` unless
///    `b.x == 0.0`) so shapes land at local offset `(dx, dy)`. Each draw gets a
///    fresh `Painter`, so `opacity` and `clip` start at defaults every frame.
/// 3. Uploads `p`'s `@kit.CanvasItem` list to the kit `canvas` node
///    (`canvas_put_item` + `canvas_truncate`, so unchanged display-list items are
///    retained), renders through kit's real `Context` into the cleared
///    transparent offscreen raster (`full=true`), and blits the resulting pixels
///    onto the page raster at `(x, y, w, h)`. Native kit rendering keeps text
///    anchors/font flags, oval fill+stroke, arcs, cached image files and effects
///    1:1 with C kit (effects run on GPU or draw their fallback image on the
///    software raster; `BK_ITEM_PASS` passes only run on GPU paths).
///
/// Parameters: `id` keys both `@ui.canvas`'s painter registry and the offscreen
/// surface cache — use a unique `id` per mounted canvas element (sharing an `id`
/// makes later `view` evaluations replace the earlier registered callback).
/// Offscreen surfaces stay cached in the module-global map (no unmount eviction
/// hook). `style`, `class`, `title` and `attrs` are forwarded to `@ui.canvas`
/// (size the element with typed `style`, and wire pointer handlers through
/// `attrs` since `Painter` items set `no_hit = true`). `kit_canvas` does not pass
/// a `rev` to `@ui.canvas`, so canvas revision advances on every view
/// evaluation (see `@ui.canvas`).
///
/// Example:
/// ```mbt nocheck
/// let view = kit_canvas(
///   "meter-canvas",
///   fn(b : RectF, p : Painter) -> Unit {
///     p.fill(RectF::new(b.x, b.y, b.w, b.h), rgb(0x1e2430))
///     p.text(b.x + 10.0, b.y + 8.0, "Meter", 14.0, rgb(0xffffff))
///   },
///   style=@style.Style::new().width(200.0).height(80.0),
/// )
/// ignore(view)
/// ```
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
/// `Fx` view helper (`Fx::canvas` upstream): returns a `kit_canvas` element of
/// id `id` that draws shader `self` over its full element box `b` via
/// `Painter::effect`.
///
/// On each draw, `floats(b)` (`(RectF) -> Array[Double]`) is evaluated with the
/// element's current box `b` and passed as the shader's `U[...]` uniforms (box
/// dimensions like `b.w`/`b.h` can feed animated or resolution-dependent
/// uniforms). No input textures are bound (`inputs = []`): for texture-sampling
/// `Fx` shaders, use `kit_canvas` directly and pass texture ids to `p.effect`.
///
/// Where the GPU cannot run the shader (software raster, compile error, no GPU),
/// kit draws the `fallback` image attached to the `effect` item: here a 16x16
/// opaque solid-color straight-RGBA bitmap built from `self.fallback()` (the
/// `fallback_rgb` passed to `Fx::new`/`Fx::sampling`), stretched across `b`.
/// `style` and `@html.Attrs` `attrs` are forwarded to `kit_canvas` (this helper
/// takes no `class`/`title` parameters — pass them via `kit_canvas` directly if
/// needed). Ownership of `self` is unchanged; call `self.free()` when done.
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
/// Software fallback helper for direct `Fx::draw` users: tries drawing `fx` on
/// `raster` and fills `b` with `fx.fallback()` colour where the shader cannot run.
///
/// Calls `fx.draw(raster, b.x, b.y, b.w, b.h, floats)`. When that returns `true`
/// (GPU executed the shader), nothing more is done. When it returns `false`
/// (software raster, missing shader compiler or GPU compile failure — `fx.draw`
/// draws nothing in that case), fills rectangle `b` (`b.x, b.y, b.w, b.h` in
/// raster pixels) via `raster.fill_rect` with an `@kit.Rgba` built from
/// `fx.fallback()` (`r/255.0, g/255.0, b/255.0`, `a = c.a` which is `1.0` for
/// `Fx::new`/`Fx::sampling` fallbacks). Used by `fx_stills` to produce
/// deterministic stills on CPU rasters without a GPU.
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
