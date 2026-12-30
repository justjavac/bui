// `Pen` (scaled design-unit painter) and dial arc helpers, mirroring
// upstream `bui_demos::pen` and the arc half of `bui_demos::control`.

///|
/// Returns points on a circle about `(cx, cy)` from `from_deg` to `to_deg`,
/// clockwise from 12 o'clock (dial convention), spaced by at most 3 degrees.
///
/// Angle convention: angles are in degrees, `0` is straight up at 12 o'clock
/// `(cx, cy - r)`, positive angles run clockwise (`90` is 3 o'clock `(cx + r, cy)`,
/// `180` is 6 o'clock `(cx, cy + r)`, `270` is 9 o'clock `(cx - r, cy)`). Each point
/// is `(cx + r * sin(rad), cy - r * cos(rad))` with `rad = deg * PI / 180`.
/// `cx`, `cy` and `r` are in caller-chosen linear units (pixels when passed to a
/// `Painter`); returned `(x, y)` points are in that same space.
///
/// Sampling and direction: `span = |to_deg - from_deg|`, segment count
/// `n = max(ceil(span / 3.0), 1)` (at least `1` segment), and the returned array
/// has `n + 1` points (`i` from `0` to `n` inclusive), starting at `from_deg` and
/// ending at `to_deg` (both endpoints included). Consecutive angles differ by
/// `(to_deg - from_deg) / n`, whose magnitude is `span / n <= 3` degrees. When
/// `to_deg > from_deg` angles increase (clockwise sweep); when `to_deg < from_deg`
/// angles decrease (counter-clockwise sweep), with segment count still computed
/// from the absolute span. When `from_deg == to_deg`, returns `2` identical
/// points. A full 360-degree sweep includes both endpoints, so its first and last
/// points coincide.
///
/// Example: `arc_points(0.0, 0.0, 10.0, 0.0, 90.0)` has `31` points (`30` segments),
/// starting at `(0.0, -10.0)` (12 o'clock) and ending approximately at
/// `(10.0, 0.0)` (3 o'clock, up to `Double` trig rounding).
pub fn arc_points(
  cx : Double,
  cy : Double,
  r : Double,
  from_deg : Double,
  to_deg : Double
) -> Array[(Double, Double)] {
  let span = (to_deg - from_deg).abs()
  let n0 = @math.ceil(span / 3.0).to_int()
  let n = if n0 < 1 { 1 } else { n0 }
  let out : Array[(Double, Double)] = []
  for i = 0; i <= n; i = i + 1 {
    let deg = from_deg + (to_deg - from_deg) * i.to_double() / n.to_double()
    let rad = deg * @math.PI / 180.0
    out.push((cx + r * @math.sin(rad), cy - r * @math.cos(rad)))
  }
  out
}

///|
/// Strokes an arc polyline on `Painter` `p` with `glow` soft wider under-strokes
/// beneath it (upstream `glow_arc`).
///
/// `cx`, `cy`, `r` and `width` are in `p`'s input coordinate space (the box
/// coordinates passed to `Painter` methods, which `p` offsets by its own origin);
/// angles follow the dial convention of `arc_points` (degrees clockwise from 12
/// o'clock). This top-level function does not apply `Pen` design scaling — use
/// `Pen::glow_arc` when working in design units.
///
/// Behavior:
///
/// - Early exit: draws nothing when `|to_deg - from_deg| < 0.5` (strictly below
///   half a degree, including `0.0`).
/// - Glow under-strokes: for `g` counting down from `glow` to `1` (none when
///   `glow <= 0`), records `p.line(pts, with_alpha(color, color.a * 0.12 / g), width + g * 4.0)`.
///   Each under-stroke replaces alpha with `color.a * 0.12 / g` (so intensity
///   scales with `color.a`) and widens stroke width by `g * 4.0` coordinate units
///   — widest and faintest first (`width + 4 * glow`, alpha `0.12 * color.a / glow`),
///   narrowest glow pass last (`width + 4`, alpha `0.12 * color.a`).
/// - Core stroke: finally records `p.line(pts, color, width)` with the original
///   `color` (unmodified alpha before painter opacity) and base `width`.
///
/// Every polyline goes through `Painter::line`, which drops strokes whose alpha
/// is `<= 0.0` and clamps drawn pixel stroke widths to at least `1.0`. For a span
/// of at least `0.5` degrees, positive-alpha `color` and default painter opacity
/// `1.0`, this records `max(glow, 0) + 1` polyline display items on `p`.
/// `glow_arc` returns `Unit`.
pub fn glow_arc(
  p : Painter,
  cx : Double,
  cy : Double,
  r : Double,
  from_deg : Double,
  to_deg : Double,
  color : @kit.Rgba,
  width : Double,
  glow : Int
) -> Unit {
  if (to_deg - from_deg).abs() < 0.5 {
    return
  }
  let pts = arc_points(cx, cy, r, from_deg, to_deg)
  for g = glow; g >= 1; g = g - 1 {
    let k = g.to_double()
    p.line(pts, with_alpha(color, color.a * 0.12 / k), width + k * 4.0)
  }
  p.line(pts, color, width)
}

///|
/// A `Painter` drawing helper scaled from a `units`-wide design box onto a target
/// rectangle (`b`), mirroring upstream `bui_demos::pen::Pen`.
///
/// Design coordinates `(x, y)` map to `(ox + x * k, oy + y * k)` in `p`'s input
/// coordinate space, where `ox = b.x`, `oy = b.y` (design origin lands at the
/// target box's top-left corner) and `k` is the uniform scale `b.w / units` (with
/// `units == 0.0` special-cased by `Pen::new`). Scale `k` is computed from box
/// width only (`b.h` does not affect `k`), so the same factor applies horizontally
/// and vertically and design squares stay square.
///
/// All linear method arguments (positions, radii, rectangle sizes, corner radii
/// and stroke widths) are in design units and scaled by `k`; angles (`deg`,
/// `from_deg`, `to_deg`) stay in degrees clockwise from 12 o'clock. Colours are
/// straight-alpha `@kit.Rgba` values recorded as display-list items on `self.p`
/// (consumed later by a kit `canvas` / `kit_canvas` surface, not painted to screen
/// immediately). `Pen` itself is an immutable value struct (`pub(all)`); drawing
/// methods append items to the shared `Painter` `self.p` without modifying `self`.
pub(all) struct Pen {
  /// Target display-list `Painter` that receives the scaled drawing commands (input coordinates in the box space of `b`).
  p : Painter
  /// X origin offset in painter input coordinates (the box's `x`); design `x = 0` maps here.
  ox : Double
  /// Y origin offset in painter input coordinates (the box's `y`); design `y = 0` maps here.
  oy : Double
  /// Uniform scale factor `b.w / units` applied to design points, sizes and stroke widths (`b.w` when `units == 0.0`).
  k : Double
}

///|
/// Creates a `Pen` drawing on `p` scaled from a `units`-wide design space onto
/// box `b`.
///
/// Sets `ox = b.x`, `oy = b.y` and scale `k = b.w / u`, where `u` is `units` or
/// `1.0` when `units == 0.0` — so `units == 0.0` gives `k = b.w` (avoids division
/// by zero), not `k = 1.0`. Box height `b.h` is ignored when computing `k`. Only
/// exact `0.0` is replaced; negative `units` or negative `b.w` produce a negative
/// `k` (mirroring/flipping mapped coordinates, with no guard). Typically called
/// inside `kit_canvas` as `Pen::new(b, p, 100.0)` using the callback's `b` and `p`.
///
/// Example (all `Pen` commands on one design canvas):
/// ```mbt nocheck
/// let p = Painter::new()
/// let b = RectF::new(10.0, 20.0, 200.0, 100.0)
/// let pen = Pen::new(b, p, 100.0)
/// let mapped = pen.pt(10.0, 5.0)
/// pen.quad(0.0, 0.0, 100.0, 50.0, 6.0, rgb(0x202838))
/// pen.disc(50.0, 25.0, 12.0, rgb(0x336699), rgb(0xffffff), 2.0)
/// pen.ray(50.0, 25.0, 90.0, 0.0, 40.0, rgb(0xffffff), 1.5)
/// pen.line([(0.0, 0.0), (50.0, 25.0), (100.0, 0.0)], rgb(0xffffff), 1.0)
/// pen.arc(50.0, 25.0, 40.0, -90.0, 90.0, rgb(0xffcc00), 2.0)
/// pen.glow_arc(50.0, 25.0, 30.0, 0.0, 180.0, rgb(0x66ccff), 2.0, 2)
/// // Scale k = 200.0 / 100.0 = 2.0, so mapped == (10.0 + 20.0, 20.0 + 10.0) = (30.0, 30.0).
/// // Items recorded on p: quad (1) + disc (1) + ray (1) + line (1) + arc (1)
/// // + glow_arc with glow=2 (2 under-strokes + 1 core = 3) -> p.count() == 8.
/// ignore(mapped)
/// ignore(p.count())
/// ```
pub fn Pen::new(b : RectF, p : Painter, units : Double) -> Pen {
  let u = if units == 0.0 { 1.0 } else { units }
  { p, ox: b.x, oy: b.y, k: b.w / u }
}

///|
/// Maps design point `(x, y)` to painter input coordinates (pixels in box space).
///
/// Pure transform returning `(self.ox + x * self.k, self.oy + y * self.k)`. Does
/// not record anything on `self.p` and has no side effects. Useful for computing
/// custom positions in the same scaled frame that `Pen` drawing methods use.
pub fn Pen::pt(self : Pen, x : Double, y : Double) -> (Double, Double) {
  (self.ox + x * self.k, self.oy + y * self.k)
}

///|
/// Draws an open polyline through design points `pts`.
///
/// Every point in `pts` is mapped through `self.pt` (scaled by `k` and offset by
/// `ox`, `oy`) into a new array and passed to `self.p.line(out, c, w * self.k)`.
/// `c` is the stroke colour (`@kit.Rgba` straight alpha) and `w` is stroke width
/// in design units (scaled to `w * k` pixels).
///
/// The polyline is open — points are connected in array order only and are not
/// closed back to `pts[0]` (append the first point yourself to close a loop).
/// `Painter::line` drops the stroke when fewer than `2` points are given or
/// `c.a <= 0.0`, clamps drawn pixel stroke width to at least `1.0`
/// (`max(w * k, 1.0)`), and applies `Painter`'s current opacity multiplier to
/// alpha. Returns `Unit` and does not modify `self`.
pub fn Pen::line(
  self : Pen,
  pts : Array[(Double, Double)],
  c : @kit.Rgba,
  w : Double
) -> Unit {
  let out : Array[(Double, Double)] = []
  for i = 0; i < pts.length(); i = i + 1 {
    out.push(self.pt(pts[i].0, pts[i].1))
  }
  self.p.line(out, c, w * self.k)
}

///|
/// Draws a line segment along angle `deg` from radius `r0` to radius `r1` around
/// design center `(cx, cy)` (useful for dial ticks and gauge needles).
///
/// `deg` is in degrees clockwise from 12 o'clock (`0` up, `90` right, `180` down,
/// `270` left): design endpoints are `(cx + sin(deg) * r, cy - cos(deg) * r)` at
/// `r = r0` and `r = r1`. Delegates to `self.line` with colour `c` and design
/// stroke width `w`, so endpoints and width are scaled by `self.k` (segment pixel
/// length is `|r1 - r0| * k` for positive `k`).
///
/// `r0 = 0.0` draws from the center out to `r1`; `r0 > r1` simply swaps the two
/// endpoints of the segment (same geometry); negative radii reach past the center
/// to the opposite side. Always passes 2 points to `Painter::line`, so it is
/// skipped only when `c.a <= 0.0` (or a resulting alpha of `<= 0.0`); drawn pixel
/// width is at least `1.0`.
pub fn Pen::ray(
  self : Pen,
  cx : Double,
  cy : Double,
  deg : Double,
  r0 : Double,
  r1 : Double,
  c : @kit.Rgba,
  w : Double
) -> Unit {
  let rad = deg * @math.PI / 180.0
  let s = @math.sin(rad)
  let co = @math.cos(rad)
  self.line(
    [(cx + s * r0, cy - co * r0), (cx + s * r1, cy - co * r1)],
    c,
    w,
  )
}

///|
/// Draws a disc (circle) of design radius `r` at design `(cx, cy)` with `fill`
/// colour and an optional `ring` outline of design width `w`.
///
/// Computes the square bounding box with top-left `self.pt(cx - r, cy - r)` and
/// side `2.0 * r * self.k` in painter coordinates, then calls
/// `self.p.oval(rect, fill, ring, w * self.k)`. So center, radius and ring width
/// all scale with `self.k`.
///
/// Ring behavior comes from `Painter::oval`: when scaled ring width `w * self.k`
/// is `> 0.0`, the ring is stroked in `ring` with effective pixel width
/// `max(w * self.k, 1.0)` (at least 1 pixel); when `w * self.k <= 0.0`, the ring
/// outline is disabled and `ring` is ignored. `fill` fills the interior (`fill.a`
/// controls opacity, multiplied by `Painter` opacity). `Painter::oval` always
/// records an oval display item (no zero-size early return). Returns `Unit`.
pub fn Pen::disc(
  self : Pen,
  cx : Double,
  cy : Double,
  r : Double,
  fill : @kit.Rgba,
  ring : @kit.Rgba,
  w : Double
) -> Unit {
  let (px, py) = self.pt(cx - r, cy - r)
  let d = 2.0 * r * self.k
  self.p.oval(RectF::new(px, py, d, d), fill, ring, w * self.k)
}

///|
/// Draws a filled rounded rectangle at design top-left `(x, y)` of design size
/// `(w, h)` and corner radius `radius`, with no outline.
///
/// Maps `(x, y)` with `self.pt` and scales size and radius by `self.k`, calling
/// `self.p.quad(rect, radius * self.k, fill, transparent(), 0.0)` — outline colour
/// is `transparent()` and outline width `0.0`, so only the fill is drawn.
///
/// `Painter::quad` behavior that applies here: scaled width `w * self.k` and
/// scaled height `h * self.k` must both be `> 0.0` and `fill` alpha (after
/// `Painter` opacity) must be `> 0.0`, otherwise nothing is drawn; corner radius
/// is clamped into `0..min(pixel_w, pixel_h) / 2` (non-positive `radius` draws a
/// sharp rectangle, oversized `radius` is capped at half the smaller pixel side).
/// Returns `Unit`.
pub fn Pen::quad(
  self : Pen,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  fill : @kit.Rgba
) -> Unit {
  let (px, py) = self.pt(x, y)
  self.p.quad(
    RectF::new(px, py, w * self.k, h * self.k),
    radius * self.k,
    fill,
    transparent(),
    0.0,
  )
}

///|
/// Strokes an open arc around design center `(cx, cy)` from `from_deg` to
/// `to_deg` with colour `c` and design width `w`.
///
/// Maps center `(cx, cy)` through `self.pt` to painter coordinates `(px, py)`,
/// builds points with `arc_points(px, py, r * self.k, from_deg, to_deg)` (radius
/// scaled by `k`, angles unchanged in degrees clockwise from 12 o'clock) and calls
/// `self.p.line(pts, c, w * self.k)` directly.
///
/// This is a stroked polyline arc, not a filled pie sector (unlike `Painter::arc`,
/// which fills a pie slice counter-clockwise from 3 o'clock). Sweep direction and
/// point counts follow `arc_points` (at least 2 points, so `from_deg == to_deg`
/// still passes a 2-point polyline to `Painter`). Draws nothing when `c.a <= 0.0`;
/// drawn pixel stroke width is `max(w * self.k, 1.0)` and respects `Painter`
/// opacity. Returns `Unit`.
pub fn Pen::arc(
  self : Pen,
  cx : Double,
  cy : Double,
  r : Double,
  from_deg : Double,
  to_deg : Double,
  c : @kit.Rgba,
  w : Double
) -> Unit {
  let (px, py) = self.pt(cx, cy)
  let pts = arc_points(px, py, r * self.k, from_deg, to_deg)
  self.p.line(pts, c, w * self.k)
}

///|
/// [`Pen::arc`] with a soft glow under it (design-unit wrapper of top-level `glow_arc`).
///
/// Maps design center `(cx, cy)` through `self.pt` to painter coordinates and
/// delegates to top-level `glow_arc(self.p, px, py, r * self.k, from_deg, to_deg, c, w * self.k, glow)`.
/// Center, radius `r` and base stroke width `w` are therefore scaled by `self.k`
/// before drawing in `p`'s coordinate space, while the per-glow width increments
/// inside top-level `glow_arc` (`g * 4.0` coordinate units) are added afterwards in
/// that pixel space (not multiplied by `self.k`).
///
/// Like top-level `glow_arc`, draws nothing when `|to_deg - from_deg| < 0.5`,
/// draws `glow` (clamped below at `0` by the loop) fading/widening under-strokes
/// with alpha `c.a * 0.12 / g`, then strokes the core arc with `c` at `w * self.k`,
/// all subject to `Painter::line` alpha and minimum 1-pixel width rules. Returns
/// `Unit`.
pub fn Pen::glow_arc(
  self : Pen,
  cx : Double,
  cy : Double,
  r : Double,
  from_deg : Double,
  to_deg : Double,
  c : @kit.Rgba,
  w : Double,
  glow : Int
) -> Unit {
  let (px, py) = self.pt(cx, cy)
  glow_arc(self.p, px, py, r * self.k, from_deg, to_deg, c, w * self.k, glow)
}
