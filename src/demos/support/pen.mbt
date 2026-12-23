// `Pen` (scaled design-unit painter) and dial arc helpers, mirroring
// upstream `bui_demos::pen` and the arc half of `bui_demos::control`.

///|
/// Points on a circle about `(cx, cy)` from `from_deg` to `to_deg`, clockwise
/// from 12 o'clock (dial convention), about one point per 3 degrees.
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
/// Stroked arc with `glow` soft wider under-strokes (upstream `glow_arc`).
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
/// A `Painter` scaled from a `units`-wide design box onto canvas bounds.
pub(all) struct Pen {
  /// Target display-list `Painter` that receives the scaled drawing commands.
  p : Painter
  /// X origin offset in painter coordinates (the box's `x`).
  ox : Double
  /// Y origin offset in painter coordinates (the box's `y`).
  oy : Double
  /// Scale factor `box width / units` applied to design points and stroke widths.
  k : Double
}

///|
/// Creates a pen drawing on `p` scaled from a `units`-wide design space onto box `b` (`units == 0.0` uses `1.0`).
pub fn Pen::new(b : RectF, p : Painter, units : Double) -> Pen {
  let u = if units == 0.0 { 1.0 } else { units }
  { p, ox: b.x, oy: b.y, k: b.w / u }
}

///|
/// A design point in window pixels.
pub fn Pen::pt(self : Pen, x : Double, y : Double) -> (Double, Double) {
  (self.ox + x * self.k, self.oy + y * self.k)
}

///|
/// Polyline through design points.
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
/// Line from `(cx, cy)` towards `deg` (clockwise from 12 o'clock), radii `r0`..`r1`.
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
/// Disc of radius `r` at `(cx, cy)` with optional ring `w` wide.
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
/// Rounded rectangle at design `(x, y)` of size `(w, h)`.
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
/// Stroked arc round `(cx, cy)` from `from_deg` to `to_deg`.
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
/// [`Pen::arc`] with a soft glow under it.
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
