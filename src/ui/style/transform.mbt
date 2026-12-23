// CSS `transform` and `filter` values: transform function lists, 2D affine
// matrices, 3D projective homographies and filter function descriptors. Pure
// MoonBit; pixel work lives in the `@ui` painting layer.

///|
/// One CSS transform function. Angles are in degrees (clockwise in the y-down
/// screen coordinate system), lengths are `Dim` (pixels or a percentage of the
/// element's own box). The `3D` functions (`RotationX/Y`, `Perspective`,
/// `TranslateZ`, `Translate3d`, `Scale3d`) participate in the projective
/// homography used by the software compositor.
#derive(Eq)
pub(all) enum TransformFunc {
  /// `Translate(x, y)` offsets by `Dim` `x` and `y` (`Px` pixels or `Percent`
  /// `0..100` of own width/height).
  Translate(Dim, Dim)
  /// `TranslateX(x)` horizontal offset by `Dim` `x` (pixels or % of own width).
  TranslateX(Dim)
  /// `TranslateY(y)` vertical offset by `Dim` `y` (pixels or % of own height).
  TranslateY(Dim)
  /// `Translate3d(x, y, z)` pixel translation in 3D (`z` omitted from 2D
  /// `to_matrix` ).
  Translate3d(Double, Double, Double)
  /// `TranslateZ(z)` pixel translation along Z (`z` pixels; identity in 2D
  /// `to_matrix` ).
  TranslateZ(Double)
  /// `Rotate(deg)` 2D clockwise rotation in degrees in the y-down screen plane.
  Rotate(Double)
  /// `RotateX(deg)` 3D rotation in degrees around the X axis (2D `to_matrix`
  /// approximates vertical squash).
  RotateX(Double)
  /// `RotateY(deg)` 3D rotation in degrees around the Y axis (2D `to_matrix`
  /// approximates horizontal squash).
  RotateY(Double)
  /// `Scale(sx, sy)` horizontal and vertical scale factors (`1.0` = identity).
  Scale(Double, Double)
  /// `ScaleX(sx)` horizontal scale factor (`1.0` = identity).
  ScaleX(Double)
  /// `ScaleY(sy)` vertical scale factor (`1.0` = identity).
  ScaleY(Double)
  /// `Scale3d(sx, sy, sz)` 3D scale factors (`sz` only affects 3D depth in full
  /// 4x4 path).
  Scale3d(Double, Double, Double)
  /// `Skew(ax, ay)` skew in degrees along X and Y axes (matrix uses `tan` of each
  /// angle).
  Skew(Double, Double)
  /// `Perspective(d)` perspective distance in pixels (`d > 0` gives `w = 1 - z/d`
  /// ; identity in 2D `to_matrix` ).
  Perspective(Double)
  /// `Matrix(a, b, c, d, e, f)` CSS 2D affine matrix mapping `(x, y)` to
  /// `(a*x + c*y + e, b*x + d*y + f)` .
  Matrix(Double, Double, Double, Double, Double, Double)
}

///|
/// An ordered list of transform functions; applies left to right
/// (`translate(...) rotate(...)` rotates first, then translates).
#derive(Eq)
pub(all) struct Transform {
  /// Ordered list of transform functions; combined left to right (empty =
  /// identity).
  funcs : Array[TransformFunc]
}

///|
/// Identity transform (no functions).
pub fn Transform::new() -> Transform {
  { funcs: [] }
}

///|
/// Creates a `Transform` holding a fresh copy of `funcs` , applied left to
/// right.
pub fn Transform::from_funcs(funcs : Array[TransformFunc]) -> Transform {
  let out : Array[TransformFunc] = []
  for i = 0; i < funcs.length(); i = i + 1 {
    out.push(funcs[i])
  }
  { funcs: out }
}

///|
/// Whether the transform has no functions (renders as identity, no layer).
pub fn Transform::is_empty(self : Transform) -> Bool {
  self.funcs.length() == 0
}

///|
/// Chains `other` after `self` (appends its functions).
pub fn Transform::then(self : Transform, other : Transform) -> Transform {
  let out : Array[TransformFunc] = []
  for i = 0; i < self.funcs.length(); i = i + 1 {
    out.push(self.funcs[i])
  }
  for i = 0; i < other.funcs.length(); i = i + 1 {
    out.push(other.funcs[i])
  }
  { funcs: out }
}

///|
/// Creates a transform translating by `(x, y)` pixels (`Translate(Px(x),
/// Px(y))`).
pub fn Transform::translate(x : Double, y : Double) -> Transform {
  { funcs: [Translate(Px(x), Px(y))] }
}

///|
/// Creates a transform translating horizontally by `x` pixels
/// (`TranslateX(Px(x))`).
pub fn Transform::translate_x(x : Double) -> Transform {
  { funcs: [TranslateX(Px(x))] }
}

///|
/// Creates a transform translating vertically by `y` pixels
/// (`TranslateY(Px(y))`).
pub fn Transform::translate_y(y : Double) -> Transform {
  { funcs: [TranslateY(Px(y))] }
}

///|
/// Creates a 3D transform translating along the Z axis by `z` pixels
/// (`TranslateZ(z)`).
pub fn Transform::translate_z(z : Double) -> Transform {
  { funcs: [TranslateZ(z)] }
}

///|
/// Creates a 3D transform translating by `(x, y, z)` pixels (`Translate3d(x, y,
/// z)`).
pub fn Transform::translate_3d(x : Double, y : Double, z : Double) -> Transform {
  { funcs: [Translate3d(x, y, z)] }
}

///|
/// Creates a 2D rotation by `deg` degrees clockwise on screen (around
/// `transform-origin` ).
pub fn Transform::rotate(deg : Double) -> Transform {
  { funcs: [Rotate(deg)] }
}

///|
/// Creates a 3D rotation of `deg` degrees around the X axis.
pub fn Transform::rotate_x(deg : Double) -> Transform {
  { funcs: [RotateX(deg)] }
}

///|
/// Creates a 3D rotation of `deg` degrees around the Y axis.
pub fn Transform::rotate_y(deg : Double) -> Transform {
  { funcs: [RotateY(deg)] }
}

///|
/// Creates a uniform 2D scale by factor `s` (`Scale(s, s)`, `1.0` = identity).
pub fn Transform::scale(s : Double) -> Transform {
  { funcs: [Scale(s, s)] }
}

///|
/// Creates a non-uniform 2D scale with horizontal factor `x` and vertical
/// factor `y` .
pub fn Transform::scale_xy(x : Double, y : Double) -> Transform {
  { funcs: [Scale(x, y)] }
}

///|
/// Creates a 3D scale with factors `(x, y, z)` along X, Y and Z.
pub fn Transform::scale_3d(x : Double, y : Double, z : Double) -> Transform {
  { funcs: [Scale3d(x, y, z)] }
}

///|
/// Creates a 2D skew by `x` degrees horizontally and `y` degrees vertically.
pub fn Transform::skew(x : Double, y : Double) -> Transform {
  { funcs: [Skew(x, y)] }
}

///|
/// Creates a perspective projection of depth `d` pixels (`d > 0` gives
/// homography denominator `w = 1 - z / d` ; non-positive `d` is identity).
pub fn Transform::perspective(d : Double) -> Transform {
  { funcs: [Perspective(d)] }
}

///|
/// Creates a raw CSS `matrix(a, b, c, d, e, f)` 2D affine transform mapping
/// `(x, y)` to `(a*x + c*y + e, b*x + d*y + f)` .
pub fn Transform::matrix(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
  f : Double
) -> Transform {
  { funcs: [Matrix(a, b, c, d, e, f)] }
}

///|
fn transform_dim(d : Dim, base : Double) -> Double {
  match d {
    Px(v) => v
    Percent(v) => base * v / 100.0
    Auto => 0.0
  }
}

///|
/// A 2D affine matrix `[[a, c, e], [b, d, f], [0, 0, 1]]`: maps
/// `(x, y)` to `(a*x + c*y + e, b*x + d*y + f)`.
#derive(Eq)
pub(all) struct Matrix2D {
  /// Coefficient of input `x` in output `x'` (`a*x + c*y + e`); `1.0` for
  /// identity.
  a : Double
  /// Coefficient of input `x` in output `y'` (`b*x + d*y + f`); `0.0` for
  /// identity.
  b : Double
  /// Coefficient of input `y` in output `x'` (`a*x + c*y + e`); `0.0` for
  /// identity.
  c : Double
  /// Coefficient of input `y` in output `y'` (`b*x + d*y + f`); `1.0` for
  /// identity.
  d : Double
  /// Constant translation added to output `x'` in pixels; `0.0` for identity.
  e : Double
  /// Constant translation added to output `y'` in pixels; `0.0` for identity.
  f : Double
}

///|
/// Returns the identity 2D affine matrix (`a = d = 1`, all others `0` ).
pub fn Matrix2D::identity() -> Matrix2D {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, e: 0.0, f: 0.0 }
}

///|
/// Returns a 2D affine matrix translating points by `(tx, ty)` pixels.
pub fn Matrix2D::translate(tx : Double, ty : Double) -> Matrix2D {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, e: tx, f: ty }
}

///|
/// Matrix product `self * other` (applies `other` first, then `self`).
pub fn Matrix2D::mul(self : Matrix2D, other : Matrix2D) -> Matrix2D {
  {
    a: self.a * other.a + self.c * other.b,
    b: self.b * other.a + self.d * other.b,
    c: self.a * other.c + self.c * other.d,
    d: self.b * other.c + self.d * other.d,
    e: self.a * other.e + self.c * other.f + self.e,
    f: self.b * other.e + self.d * other.f + self.f,
  }
}

///|
/// Maps point `(x, y)` through `self` , returning
/// `(a*x + c*y + e, b*x + d*y + f)` .
pub fn Matrix2D::apply(self : Matrix2D, x : Double, y : Double) -> (Double, Double) {
  (self.a * x + self.c * y + self.e, self.b * x + self.d * y + self.f)
}

///|
/// The inverse matrix, or `None` when `self` is singular (zero scale).
pub fn Matrix2D::invert(self : Matrix2D) -> Matrix2D? {
  let det = self.a * self.d - self.b * self.c
  if det.abs() < 0.000000000001 {
    return None
  }
  let ia = self.d / det
  let ib = 0.0 - self.b / det
  let ic = 0.0 - self.c / det
  let id = self.a / det
  let ie = (self.c * self.f - self.d * self.e) / det
  let if_ = (self.b * self.e - self.a * self.f) / det
  Some({ a: ia, b: ib, c: ic, d: id, e: ie, f: if_ })
}

///|
/// A 2D projective transformation (homography): maps `(x, y)` to
/// `((a*x + b*y + c) / (g*x + h*y + i), (d*x + e*y + f) / (g*x + h*y + i))`.
/// 2D affine transforms are the special case `g = h = 0, i = 1`; perspective
/// transforms (`rotateX/Y`, `translateZ`, `perspective`) use the full form.
#derive(Eq)
pub(all) struct Homography {
  /// Numerator coefficient of `x` for output `x'` (`(a*x + b*y + c) / w`); `1.0`
  /// for identity.
  a : Double
  /// Numerator coefficient of `y` for output `x'` ; `0.0` for identity.
  b : Double
  /// Constant numerator term (pixel translation) for output `x'` ; `0.0` for
  /// identity.
  c : Double
  /// Numerator coefficient of `x` for output `y'` (`(d*x + e*y + f) / w`); `0.0`
  /// for identity.
  d : Double
  /// Numerator coefficient of `y` for output `y'` ; `1.0` for identity.
  e : Double
  /// Constant numerator term (pixel translation) for output `y'` ; `0.0` for
  /// identity.
  f : Double
  /// Denominator coefficient of `x` in `w = g*x + h*y + i` (perspective); `0.0`
  /// for identity.
  g : Double
  /// Denominator coefficient of `y` in `w = g*x + h*y + i` (perspective); `0.0`
  /// for identity.
  h : Double
  /// Constant term of denominator `w = g*x + h*y + i` ; `1.0` for identity.
  i : Double
}

///|
/// Returns the identity projective homography (`a = e = i = 1`, all others `0`
/// ).
pub fn Homography::identity() -> Homography {
  { a: 1.0, b: 0.0, c: 0.0, d: 0.0, e: 1.0, f: 0.0, g: 0.0, h: 0.0, i: 1.0 }
}

///|
/// Returns a projective homography translating by `(tx, ty)` pixels.
pub fn Homography::translate(tx : Double, ty : Double) -> Homography {
  { a: 1.0, b: 0.0, c: tx, d: 0.0, e: 1.0, f: ty, g: 0.0, h: 0.0, i: 1.0 }
}

///|
/// Converts 2D affine matrix `m` to homography form with `g = h = 0, i = 1` (`a
/// = m.a, b = m.c, c = m.e, d = m.b, e = m.d, f = m.f`), preserving point
/// mapping.
pub fn Homography::from_affine(m : Matrix2D) -> Homography {
  { a: m.a, b: m.c, c: m.e, d: m.b, e: m.d, f: m.f, g: 0.0, h: 0.0, i: 1.0 }
}

///|
/// Matrix product `self * other` in homogeneous coordinates (applies `other`
/// first, then `self`).
pub fn Homography::mul(self : Homography, other : Homography) -> Homography {
  {
    a: self.a * other.a + self.b * other.d + self.c * other.g,
    b: self.a * other.b + self.b * other.e + self.c * other.h,
    c: self.a * other.c + self.b * other.f + self.c * other.i,
    d: self.d * other.a + self.e * other.d + self.f * other.g,
    e: self.d * other.b + self.e * other.e + self.f * other.h,
    f: self.d * other.c + self.e * other.f + self.f * other.i,
    g: self.g * other.a + self.h * other.d + self.i * other.g,
    h: self.g * other.b + self.h * other.e + self.i * other.h,
    i: self.g * other.c + self.h * other.f + self.i * other.i,
  }
}

///|
/// Maps `(x, y)` through the homography; returns `None` when the point falls
/// on the line at infinity (`w == 0`).
pub fn Homography::apply(self : Homography, x : Double, y : Double) -> (Double, Double)? {
  let w = self.g * x + self.h * y + self.i
  if w.abs() < 0.000000000001 {
    return None
  }
  Some(
    (
      (self.a * x + self.b * y + self.c) / w,
      (self.d * x + self.e * y + self.f) / w,
    ),
  )
}

///|
/// The inverse homography, or `None` when singular.
pub fn Homography::invert(self : Homography) -> Homography? {
  let a = self.a
  let b = self.b
  let c = self.c
  let d = self.d
  let e = self.e
  let f = self.f
  let g = self.g
  let h = self.h
  let i = self.i
  let det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
  if det.abs() < 0.000000000001 {
    return None
  }
  Some({
    a: (e * i - f * h) / det,
    b: (c * h - b * i) / det,
    c: (b * f - c * e) / det,
    d: (f * g - d * i) / det,
    e: (a * i - c * g) / det,
    f: (c * d - a * f) / det,
    g: (d * h - e * g) / det,
    h: (b * g - a * h) / det,
    i: (a * e - b * d) / det,
  })
}

///|
fn deg_rad(deg : Double) -> Double {
  deg * @math.PI / 180.0
}

///|
/// Resolves the transform list to a 2D affine matrix around the element's
/// center for an element of size `width` x `height`. 3D functions are folded
/// to their approximate 2D effect; use `to_homography` for perspective.
pub fn Transform::to_matrix(self : Transform, width : Double, height : Double) -> Matrix2D {
  let cx = width / 2.0
  let cy = height / 2.0
  let mut m = Matrix2D::translate(cx, cy)
  for i = 0; i < self.funcs.length(); i = i + 1 {
    let f = match self.funcs[i] {
      Translate(x, y) =>
        Matrix2D::translate(transform_dim(x, width), transform_dim(y, height))
      TranslateX(x) => Matrix2D::translate(transform_dim(x, width), 0.0)
      TranslateY(y) => Matrix2D::translate(0.0, transform_dim(y, height))
      Translate3d(x, y, _) => Matrix2D::translate(x, y)
      TranslateZ(_) => Matrix2D::identity()
      Rotate(deg) => {
        let r = deg_rad(deg)
        let c = @math.cos(r)
        let s = @math.sin(r)
        { a: c, b: s, c: 0.0 - s, d: c, e: 0.0, f: 0.0 }
      }
      RotateX(deg) => {
        let c = @math.cos(deg_rad(deg))
        { a: 1.0, b: 0.0, c: 0.0, d: c, e: 0.0, f: 0.0 }
      }
      RotateY(deg) => {
        let c = @math.cos(deg_rad(deg))
        { a: c, b: 0.0, c: 0.0, d: 1.0, e: 0.0, f: 0.0 }
      }
      Scale(sx, sy) => { a: sx, b: 0.0, c: 0.0, d: sy, e: 0.0, f: 0.0 }
      ScaleX(sx) => { a: sx, b: 0.0, c: 0.0, d: 1.0, e: 0.0, f: 0.0 }
      ScaleY(sy) => { a: 1.0, b: 0.0, c: 0.0, d: sy, e: 0.0, f: 0.0 }
      Scale3d(sx, sy, _) => { a: sx, b: 0.0, c: 0.0, d: sy, e: 0.0, f: 0.0 }
      Skew(ax, ay) => {
        let tx = @math.tan(deg_rad(ax))
        let ty = @math.tan(deg_rad(ay))
        { a: 1.0, b: ty, c: tx, d: 1.0, e: 0.0, f: 0.0 }
      }
      Perspective(_) => Matrix2D::identity()
      Matrix(a, b, c, d, e, f) => { a, b, c, d, e, f }
    }
    m = m.mul(f)
  }
  m.mul(Matrix2D::translate(0.0 - cx, 0.0 - cy))
}

// ---- 4 x 4 helpers for the projective path ---------------------------------

///|
fn m4_identity() -> FixedArray[Double] {
  let m : FixedArray[Double] = FixedArray::make(16, 0.0)
  m[0] = 1.0
  m[5] = 1.0
  m[10] = 1.0
  m[15] = 1.0
  m
}

///|
fn m4_mul(a : FixedArray[Double], b : FixedArray[Double]) -> FixedArray[Double] {
  let out : FixedArray[Double] = FixedArray::make(16, 0.0)
  for r = 0; r < 4; r = r + 1 {
    for c = 0; c < 4; c = c + 1 {
      let mut v = 0.0
      for k = 0; k < 4; k = k + 1 {
        v += a[r * 4 + k] * b[k * 4 + c]
      }
      out[r * 4 + c] = v
    }
  }
  out
}

///|
fn m4_translate(tx : Double, ty : Double, tz : Double) -> FixedArray[Double] {
  let m = m4_identity()
  m[3] = tx
  m[7] = ty
  m[11] = tz
  m
}

///|
fn m4_scale(sx : Double, sy : Double, sz : Double) -> FixedArray[Double] {
  let m = m4_identity()
  m[0] = sx
  m[5] = sy
  m[10] = sz
  m
}

///|
fn m4_rotate_z(deg : Double) -> FixedArray[Double] {
  let r = deg_rad(deg)
  let c = @math.cos(r)
  let s = @math.sin(r)
  let m = m4_identity()
  m[0] = c
  m[1] = 0.0 - s
  m[4] = s
  m[5] = c
  m
}

///|
fn m4_rotate_x(deg : Double) -> FixedArray[Double] {
  let r = deg_rad(deg)
  let c = @math.cos(r)
  let s = @math.sin(r)
  let m = m4_identity()
  m[5] = c
  m[6] = 0.0 - s
  m[9] = s
  m[10] = c
  m
}

///|
fn m4_rotate_y(deg : Double) -> FixedArray[Double] {
  let r = deg_rad(deg)
  let c = @math.cos(r)
  let s = @math.sin(r)
  let m = m4_identity()
  m[0] = c
  m[2] = s
  m[8] = 0.0 - s
  m[10] = c
  m
}

///|
fn m4_skew(tx : Double, ty : Double) -> FixedArray[Double] {
  let m = m4_identity()
  m[1] = tx
  m[4] = ty
  m
}

///|
fn m4_func(f : TransformFunc, width : Double, height : Double) -> FixedArray[Double] {
  match f {
    Translate(x, y) =>
      m4_translate(transform_dim(x, width), transform_dim(y, height), 0.0)
    TranslateX(x) => m4_translate(transform_dim(x, width), 0.0, 0.0)
    TranslateY(y) => m4_translate(0.0, transform_dim(y, height), 0.0)
    Translate3d(x, y, z) => m4_translate(x, y, z)
    TranslateZ(z) => m4_translate(0.0, 0.0, z)
    Rotate(deg) => m4_rotate_z(deg)
    RotateX(deg) => m4_rotate_x(deg)
    RotateY(deg) => m4_rotate_y(deg)
    Scale(sx, sy) => m4_scale(sx, sy, 1.0)
    ScaleX(sx) => m4_scale(sx, 1.0, 1.0)
    ScaleY(sy) => m4_scale(1.0, sy, 1.0)
    Scale3d(sx, sy, sz) => m4_scale(sx, sy, sz)
    Skew(ax, ay) => m4_skew(@math.tan(deg_rad(ax)), @math.tan(deg_rad(ay)))
    Perspective(d) => {
      let m = m4_identity()
      if d > 0.0 {
        m[14] = 0.0 - 1.0 / d
      }
      m
    }
    Matrix(a, b, c, d, e, f) => {
      let m = m4_identity()
      m[0] = a
      m[1] = c
      m[3] = e
      m[4] = b
      m[5] = d
      m[7] = f
      m
    }
  }
}

///|
fn origin_dim(d : Dim, base : Double) -> Double {
  match d {
    Px(v) => v
    Percent(v) => base * v / 100.0
    Auto => base / 2.0
  }
}

///|
/// Resolves the transform list to a projective homography in element-local
/// coordinates, rotating/scaling around `origin` (defaults to center).
pub fn Transform::to_homography_origin(
  self : Transform,
  width : Double,
  height : Double,
  origin : Origin
) -> Homography {
  let ox = origin_dim(origin.x, width)
  let oy = origin_dim(origin.y, height)
  let mut m = m4_translate(ox, oy, 0.0)
  for i = 0; i < self.funcs.length(); i = i + 1 {
    m = m4_mul(m, m4_func(self.funcs[i], width, height))
  }
  m = m4_mul(m, m4_translate(0.0 - ox, 0.0 - oy, 0.0))
  {
    a: m[0],
    b: m[1],
    c: m[3],
    d: m[4],
    e: m[5],
    f: m[7],
    g: m[12],
    h: m[13],
    i: m[15],
  }
}

///|
/// Resolves the transform list to a projective homography around the default
/// center origin (`transform-origin: 50% 50%`).
pub fn Transform::to_homography(self : Transform, width : Double, height : Double) -> Homography {
  self.to_homography_origin(width, height, Origin::center())
}

///|
/// A CSS `filter` function applied to the element and its descendants.
/// `Blur(radius)` is a Gaussian blur whose standard deviation is `radius`
/// pixels; factors default to their identity (`brightness(1)`, `grayscale(0)`,
/// etc.); `HueRotate` is in degrees; `DropShadow` shifts by `x`/`y` and blurs
/// by `blur`.
#derive(Eq)
pub(all) enum Filter {
  /// `Blur(sigma)` Gaussian blur with standard deviation `sigma` in pixels (`0.0`
  /// = identity).
  Blur(Double)
  /// `Brightness(factor)` multiplies RGB channels by `factor` (`1.0` = identity,
  /// `0.0` = black).
  Brightness(Double)
  /// `Contrast(factor)` scales channels around midpoint `0.5` by `factor` (`1.0`
  /// = identity).
  Contrast(Double)
  /// `Grayscale(amount)` blends toward luminance grey by `amount` clamped to
  /// `0..1` (`0.0` = identity).
  Grayscale(Double)
  /// `Sepia(amount)` blends toward sepia by `amount` clamped to `0..1` (`0.0` =
  /// identity).
  Sepia(Double)
  /// `Invert(amount)` blends channels toward `1 - c` by `amount` clamped to
  /// `0..1` (`0.0` = identity).
  Invert(Double)
  /// `Saturate(factor)` scales saturation around luminance (`1.0` = identity,
  /// `0.0` = greyscale).
  Saturate(Double)
  /// `HueRotate(deg)` rotates hue by `deg` degrees via a colour matrix (`0.0` =
  /// identity).
  HueRotate(Double)
  /// `Opacity(amount)` multiplies alpha by `amount` clamped to `0..1` (`1.0` =
  /// identity).
  Opacity(Double)
  /// `DropShadow(shadow)` casts a shadow from the layer's alpha shape using
  /// `shadow` 's offsets, blur and colour.
  DropShadow(Shadow)
}
