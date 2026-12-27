// CSS `transform` and `filter` values: transform function lists, 2D affine
// matrices, 3D projective homographies and filter function descriptors. Pure
// MoonBit; pixel work lives in the `@ui` painting layer.

///|
/// One CSS transform function descriptor (pure data; no pixel or matrix math
/// runs until `Transform::to_matrix`, `Transform::to_homography`,
/// `Transform::to_homography_origin` or `interpolate_computed`).
///
/// Units:
/// - Angles (`Rotate`, `RotateX`, `RotateY`, `Skew`) are in degrees, never
///   radians. `Rotate` is clockwise in the y-down screen plane (`+x` right,
///   `+y` down), so `Rotate(90.0)` maps local `+x` to `+y`.
/// - `Translate`/`TranslateX`/`TranslateY` take `Dim`: `Px(v)` pixels or
///   `Percent(v)` in `0..100` units (`Percent(50.0)` = 50% of the element's own
///   `width` for X or own `height` for Y); `Auto` resolves to `0.0` px offset.
/// - `Translate3d`, `TranslateZ` and `Perspective` take `Double` lengths in
///   pixels (no percentage form).
/// - `Scale`/`ScaleX`/`ScaleY`/`Scale3d` take unitless multipliers (`1.0` = 100%
///   = identity, `2.0` = 200%, `0.5` = 50%; negative values mirror the axis).
///
/// In the projective 4x4 path (`to_homography` / `to_homography_origin`, also
/// used by the `@ui` window renderer) all 3D variants participate fully. In 2D
/// `Transform::to_matrix`, 3D variants fold to approximations: `Translate3d`
/// drops `z`, `TranslateZ` and `Perspective` become identity, `RotateX` and
/// `RotateY` become `cos(deg)` axis scales, and `Scale3d` drops `sz`.
#derive(Eq)
pub(all) enum TransformFunc {
  /// `Translate(x, y)` offsets by `Dim` `x` and `y` in pixels: `Px(v)` is `v`
  /// logical pixels, `Percent(v)` is `v / 100 * width` for `x` and `v / 100 *
  /// height` for `y` (`v` in `0..100`), `Auto` is `0.0` px. Positive `x` moves
  /// right, positive `y` moves down. Identity is `Translate(Px(0.0), Px(0.0))`.
  Translate(Dim, Dim)
  /// `TranslateX(x)` horizontal offset by `Dim` `x`: `Px(v)` pixels or
  /// `Percent(v)` in `0..100` of the element's own `width` (`Percent(50.0)` =
  /// half its width); `Auto` is `0.0` px.
  TranslateX(Dim)
  /// `TranslateY(y)` vertical offset by `Dim` `y`: `Px(v)` pixels or
  /// `Percent(v)` in `0..100` of the element's own `height` (`Percent(50.0)` =
  /// half its height); `Auto` is `0.0` px. Positive moves down.
  TranslateY(Dim)
  /// `Translate3d(x, y, z)` 3D translation with `x`, `y`, `z` all in pixels
  /// (`Double`). `z` affects depth in the 4x4 projective homography (including
  /// perspective divide when combined with `Perspective`); `to_matrix` omits
  /// `z` and translates by `(x, y)` px only.
  Translate3d(Double, Double, Double)
  /// `TranslateZ(z)` pixel translation along the Z axis (`z` in pixels).
  /// Identity in 2D `to_matrix`; shifts depth in `to_homography*` (produces
  /// scale change under perspective only when combined with `Perspective`).
  TranslateZ(Double)
  /// `Rotate(deg)` 2D rotation in degrees clockwise on screen in the y-down
  /// plane around the pivot (`transform-origin`, or box center in `to_matrix`).
  /// `0.0` is identity; `90.0` maps a local rightward offset to downward.
  Rotate(Double)
  /// `RotateX(deg)` 3D rotation of `deg` degrees around the X axis: in the 4x4
  /// path a local `(x, y)` point gets `y' = cos*y`, `z' = sin*y` before pivot
  /// translation. In 2D `to_matrix` it approximates the effect by vertical
  /// scale `cos(deg)` (`d = cos(deg)`), with no perspective divide.
  RotateX(Double)
  /// `RotateY(deg)` 3D rotation of `deg` degrees around the Y axis: in the 4x4
  /// path a local `(x, y)` point gets `x' = cos*x`, `z' = -sin*x` before pivot
  /// translation (e.g. `deg = 60` sends local `x = 100` to `x = 50, z = -86.6`).
  /// In 2D `to_matrix` it approximates this by horizontal scale `cos(deg)`.
  RotateY(Double)
  /// `Scale(sx, sy)` non-uniform 2D scale factors (unitless): horizontal `sx`,
  /// vertical `sy`, around the pivot. `1.0` = 100% identity, `0.0` collapses an
  /// axis (singular matrix), negative values mirror across the pivot.
  Scale(Double, Double)
  /// `ScaleX(sx)` horizontal scale factor (`sx` unitless, `1.0` = identity)
  /// around the pivot's X coordinate.
  ScaleX(Double)
  /// `ScaleY(sy)` vertical scale factor (`sy` unitless, `1.0` = identity)
  /// around the pivot's Y coordinate.
  ScaleY(Double)
  /// `Scale3d(sx, sy, sz)` 3D scale factors (unitless, `1.0` = identity).
  /// `sz` scales Z depth in the 4x4 path only; `to_matrix` uses `Scale(sx, sy)`
  /// and ignores `sz`.
  Scale3d(Double, Double, Double)
  /// `Skew(ax, ay)` shear angles in degrees: `ax` shears along X (`x'` gets
  /// `+ tan(ax) * y`) and `ay` shears along Y (`y'` gets `+ tan(ay) * x`). The
  /// linear matrix is `a = 1, b = tan(ay), c = tan(ax), d = 1` in `Matrix2D`
  /// coefficients. `(0.0, 0.0)` is identity; angles near `+-90` degrees have
  /// very large `tan` and should be avoided.
  Skew(Double, Double)
  /// `Perspective(d)` perspective distance `d` in pixels (`d > 0` gives 4x4
  /// projective denominator factor `1 - z/d` so nearer points magnify; `d <= 0.0`
  /// is identity). Identity in 2D `to_matrix`. On a flat element-local plane
  /// (`z = 0` input) it yields perspective scaling only when combined with 3D
  /// functions that produce nonzero `z`; place `Perspective(d)` before them
  /// (e.g. `[Perspective(d), RotateY(60.0)]`, like CSS `perspective(...) rotateY(...)`),
  /// or set `Style::perspective` on the parent (which the runtime prepends).
  Perspective(Double)
  /// `Matrix(a, b, c, d, e, f)` raw CSS 2D `matrix()` in CSS parameter order
  /// (all `Double`): `(a, b)` is the first column, `(c, d)` the second column,
  /// and `(e, f)` is translation in pixels. Maps `(x, y)` to `(a*x + c*y + e,
  /// b*x + d*y + f)`. Identity is `Matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0)`. Like
  /// other functions in the list it is applied inside the pivot offset.
  Matrix(Double, Double, Double, Double, Double, Double)
}

///|
/// An ordered CSS `transform` list (`transform: f0 f1 ... fn`), equivalent to
/// an ordered list of `TransformFunc` functions. Pure value descriptor: it does
/// not affect layout and applies visually to the element and its descendants
/// when set via `Style::transform`.
///
/// Composition order and pivot (for box size `width` x `height` and pivot `o`):
/// `to_matrix` and `to_homography_origin` build the product
/// `M = T(ox, oy) * M(f0) * M(f1) * ... * M(fn) * T(-ox, -oy)`, multiplying in
/// list order (`m = m.mul(f)` for each function from left to right). Because
/// column-vector points are multiplied on the right (`M * p`), for a point in
/// local element coordinates the LAST function maps `p` first and the FIRST
/// function maps `p` last: `Transform::translate(10.0, 0.0).then(Transform::rotate(90.0))`
/// (CSS `transform: translate(10px, 0) rotate(90deg)`) rotates local point
/// coordinates by 90 degrees first, then translates them by `(10, 0)` px.
/// Equivalently, reading left to right, each function acts in the local
/// coordinate frame established by the preceding functions (CSS transform-list
/// order). `Transform::then(other)` appends `other` after `self`, giving matrix
/// `M(self) * M(other)` for the same pivot and box.
///
/// Pivots by entry point:
/// - `to_matrix(w, h)` and `to_homography(w, h)` always pivot around the box
///   center `(w/2, h/2)` (`transform-origin: 50% 50%`), ignoring any
///   `Style::transform_origin` value.
/// - `to_homography_origin(w, h, origin)` uses the given `Origin` (with full 3D
///   and perspective math).
/// - In the `@ui` runtime, nodes render via `to_homography_origin` with the
///   resolved `transform_origin` (default `Origin::center()`) and with a parent
///   `Style::perspective(d > 0)` prepended as a leading `Perspective(d)` function.
///
/// Note on `Style` shorthands: `Style::translate`, `Style::rotate`,
/// `Style::scale` and friends REPLACE `transform` on `Style` (they do not append
/// to it). To combine translate + rotate + scale on an element, compose one
/// `Transform` with `then` or `from_funcs` and pass it to `Style::transform`.
///
/// Example:
/// ```mbt nocheck
/// let t1 = Transform::from_funcs([
///   Translate(Px(20.0), Percent(10.0)),
///   Rotate(45.0),
///   Scale(1.5, 1.5),
/// ])
/// let t2 = Transform::translate(20.0, 0.0).then(Transform::rotate(45.0))
/// let m = t1.to_matrix(200.0, 100.0)
/// let h = t2.to_homography(200.0, 100.0)
/// let _ = (t1.funcs.length(), t2.is_empty(), m.a, h.i)
/// ```
#derive(Eq)
pub(all) struct Transform {
  /// Ordered transform functions in CSS list order; combined as
  /// `f0 * f1 * ... * fn` (so `fn` maps local point coordinates first and `f0`
  /// last). Empty array `[]` is the identity transform (`transform: none`).
  /// Public (`pub(all)`), or build via `Transform::new` / `Transform::from_funcs`.
  funcs : Array[TransformFunc]
}

///|
/// Creates the identity transform (`Transform { funcs: [] }`, equivalent to
/// CSS `transform: none`). `is_empty` is `true`, `to_matrix` returns
/// `Matrix2D::identity()`, and `to_homography`/`to_homography_origin` return
/// `Homography::identity()`. Useful as a base for `then` chaining or as the
/// start value for a `transform` transition (empty transforms interpolate
/// against non-empty ones via per-function identity shapes).
pub fn Transform::new() -> Transform {
  { funcs: [] }
}

///|
/// Creates a `Transform` holding a fresh array containing copies of `funcs`
/// in the given order (`funcs` itself is not mutated or aliased, so pushing to
/// the original `Array` afterwards does not change the returned `Transform`).
/// Functions keep the exact CSS list order of `funcs` (left to right in the
/// matrix product `f0 * f1 * ... * fn`; see `Transform` type docs for point
/// mapping order). Prefer `Transform::from_funcs` when you already have a
/// `TransformFunc` array (including `Percent` `Dim` variants, which the `Double`
/// builder methods do not construct).
pub fn Transform::from_funcs(funcs : Array[TransformFunc]) -> Transform {
  let out : Array[TransformFunc] = []
  for i = 0; i < funcs.length(); i = i + 1 {
    out.push(funcs[i])
  }
  { funcs: out }
}

///|
/// Returns `true` iff `self.funcs` is empty (`funcs.length() == 0`, i.e. CSS
/// `transform: none` or `Transform::new()`). Note this tests list emptiness,
/// not mathematical identity: `Transform::rotate(0.0)` or `Transform::scale(1.0)`
/// renders as identity but returns `false` because `funcs` has one entry.
pub fn Transform::is_empty(self : Transform) -> Bool {
  self.funcs.length() == 0
}

///|
/// Returns a new `Transform` concatenating `other.funcs` after `self.funcs`
/// (`self` then `other` in list order); neither `self` nor `other` is mutated
/// and no `self` array is shared. For a fixed pivot, the combined matrix is
/// `M(self) * M(other)` (`self_matrix.mul(other_matrix)`), so mapping a local
/// point applies `other`'s functions to point coordinates first and `self`'s
/// last (CSS `transform: <self> <other>` order). Chain multiple `.then(...)`
/// calls or use `Transform::from_funcs` to build multi-function transforms
/// before passing to `Style::transform`.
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
/// Creates a single-function transform `Translate(Px(x), Px(y))` translating
/// by `(x, y)` pixels (`Double` logical pixels; positive `x` right, positive
/// `y` down). Pure translation is unaffected by pivot choice. Combine with
/// `then` (or use `Transform::from_funcs` for `Percent` offsets) to compose
/// with other transforms on one `Style::transform` call.
pub fn Transform::translate(x : Double, y : Double) -> Transform {
  { funcs: [Translate(Px(x), Px(y))] }
}

///|
/// Creates a single-function transform `TranslateX(Px(x))` translating
/// horizontally by `x` pixels (`Double` logical pixels; positive moves right,
/// negative moves left, `0.0` is identity).
pub fn Transform::translate_x(x : Double) -> Transform {
  { funcs: [TranslateX(Px(x))] }
}

///|
/// Creates a single-function transform `TranslateY(Px(y))` translating
/// vertically by `y` pixels (`Double` logical pixels; positive moves down,
/// negative moves up, `0.0` is identity).
pub fn Transform::translate_y(y : Double) -> Transform {
  { funcs: [TranslateY(Px(y))] }
}

///|
/// Creates a single-function transform `TranslateZ(z)` translating along the
/// Z axis by `z` pixels (`Double` pixels, `z > 0` moves toward the viewer in
/// 3D math before perspective projection). Has no effect in 2D `to_matrix`;
/// in `to_homography*` it changes depth and produces foreshortening when
/// combined with a `Perspective(d)` (either via `.then` or parent
/// `Style::perspective`).
pub fn Transform::translate_z(z : Double) -> Transform {
  { funcs: [TranslateZ(z)] }
}

///|
/// Creates a single-function transform `Translate3d(x, y, z)` translating by
/// `(x, y, z)` all in pixels (`Double`). In 2D `to_matrix` only `(x, y)` apply
/// (`z` dropped); in `to_homography*` all three axes apply. For percentage X/Y
/// offsets build `Translate` with `Percent` via `Transform::from_funcs`.
pub fn Transform::translate_3d(x : Double, y : Double, z : Double) -> Transform {
  { funcs: [Translate3d(x, y, z)] }
}

///|
/// Creates a single-function 2D rotation `Rotate(deg)` by `deg` degrees
/// (`Double` degrees, NOT radians) clockwise on screen around the pivot
/// (`transform-origin` in the runtime, or box center in `to_matrix` and
/// `to_homography`). `0.0` and multiples of `360.0` are identity; `90.0` is a
/// clockwise quarter turn. To convert radians, compute `rad * 180.0 / @math.PI`.
pub fn Transform::rotate(deg : Double) -> Transform {
  { funcs: [Rotate(deg)] }
}

///|
/// Creates a single-function 3D rotation `RotateX(deg)` of `deg` degrees
/// (`Double` degrees, not radians) around the X axis. Full 3D perspective
/// effect appears in `to_homography*` (especially with `Perspective`); in 2D
/// `to_matrix` it only scales Y by `cos(deg)`.
pub fn Transform::rotate_x(deg : Double) -> Transform {
  { funcs: [RotateX(deg)] }
}

///|
/// Creates a single-function 3D rotation `RotateY(deg)` of `deg` degrees
/// (`Double` degrees, not radians) around the Y axis. Full 3D perspective
/// effect appears in `to_homography*` (especially with `Perspective`); in 2D
/// `to_matrix` it only scales X by `cos(deg)`.
pub fn Transform::rotate_y(deg : Double) -> Transform {
  { funcs: [RotateY(deg)] }
}

///|
/// Creates a uniform 2D scale `Scale(s, s)` by unitless factor `s` (`Double`)
/// around the pivot. `s = 1.0` is identity (`100%`), `0.5` shrinks to half
/// size, `2.0` doubles size, `0.0` collapses the box to the pivot point
/// (singular `Matrix2D`), negative `s` mirrors both axes. Does not change
/// layout bounds, only painted/hit geometry.
pub fn Transform::scale(s : Double) -> Transform {
  { funcs: [Scale(s, s)] }
}

///|
/// Creates a non-uniform 2D scale `Scale(x, y)` with unitless horizontal
/// factor `x` and vertical factor `y` (`Double`, `1.0` = 100% identity each)
/// around the pivot. Use `(1.0, 1.0)` for identity, `(-1.0, 1.0)` to mirror
/// horizontally.
pub fn Transform::scale_xy(x : Double, y : Double) -> Transform {
  { funcs: [Scale(x, y)] }
}

///|
/// Creates a 3D scale `Scale3d(x, y, z)` with unitless factors `x`, `y`, `z`
/// (`Double`, `1.0` = identity each) along X, Y and Z. `x` and `y` apply in
/// both `to_matrix` and `to_homography*`; `z` scales Z depth in the 4x4
/// projective path only.
pub fn Transform::scale_3d(x : Double, y : Double, z : Double) -> Transform {
  { funcs: [Scale3d(x, y, z)] }
}

///|
/// Creates a 2D skew `Skew(x, y)` with horizontal angle `x` and vertical angle
/// `y` (`Double` degrees, not radians; `(0.0, 0.0)` is identity). Uses `tan` of
/// each angle: a local point offset `(dx, dy)` relative to the pivot maps to
/// `(dx + tan(x)*dy, tan(y)*dx + dy)` relative to the pivot.
pub fn Transform::skew(x : Double, y : Double) -> Transform {
  { funcs: [Skew(x, y)] }
}

///|
/// Creates a single-function perspective projection `Perspective(d)` of
/// depth `d` pixels (`Double`). For `d > 0` the 4x4 path multiplies homogeneous
/// `w` by `1 - z/d` (smaller `d` = stronger perspective); for `d <= 0.0` it is
/// identity. Identity in 2D `to_matrix`. Chain `Perspective(d)` BEFORE the 3D
/// functions it should project (e.g. `Transform::perspective(300.0).then(Transform::rotate_y(60.0))`)
/// so the list matches CSS `perspective(300px) rotateY(60deg)`. For projecting
/// child elements, prefer `Style::perspective` on the parent instead (runtime
/// prepends it automatically to each child's transform list).
pub fn Transform::perspective(d : Double) -> Transform {
  { funcs: [Perspective(d)] }
}

///|
/// Creates a single-function raw CSS `matrix(a, b, c, d, e, f)` 2D affine
/// transform (all parameters `Double`, unitless except `e` and `f` which are
/// pixel translations). Parameter order matches CSS `matrix()` column-major
/// order: `(a, b)` first column, `(c, d)` second column, `(e, f)` translation.
/// Maps `(x, y)` to `(a*x + c*y + e, b*x + d*y + f)` (inside the list's pivot
/// conjugation like other entries). Identity is `Transform::matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0)`
/// (or `Transform::new()` with no functions).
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
/// A 2D affine transformation matrix using CSS `matrix(a, b, c, d, e, f)`
/// coefficient naming: rows `[[a, c, e], [b, d, f], [0, 0, 1]]` acting on
/// column vector `(x, y, 1)`. Maps `(x, y)` to `(a*x + c*y + e, b*x + d*y + f)`
/// (`x`, `y` in pixels). Pure value type (`#derive(Eq)`); never fails on
/// construction.
///
/// Naming caution: `Homography` uses row-major names (`a, b, c` on the first
/// row for `x'`), whereas `Matrix2D` uses CSS names (`b` multiplies `x` in `y'`,
/// `c` multiplies `y` in `x'`). Convert between them with
/// `Homography::from_affine` rather than copying fields positionally. The
/// parameter order of `Transform::matrix(a, b, c, d, e, f)` and
/// `TransformFunc::Matrix` matches `Matrix2D` field names and order.
#derive(Eq)
pub(all) struct Matrix2D {
  /// Linear coefficient of input `x` in output `x'` (`x' = a*x + c*y + e`):
  /// `Double`, unitless (`1.0` for identity, `cos(deg)` for rotation).
  a : Double
  /// Linear coefficient of input `x` in output `y'` (`y' = b*x + d*y + f`):
  /// `Double`, unitless (`0.0` for identity, `sin(deg)` for clockwise rotation
  /// in the y-down screen plane).
  b : Double
  /// Linear coefficient of input `y` in output `x'` (`x' = a*x + c*y + e`):
  /// `Double`, unitless (`0.0` for identity, `-sin(deg)` for clockwise rotation).
  c : Double
  /// Linear coefficient of input `y` in output `y'` (`y' = b*x + d*y + f`):
  /// `Double`, unitless (`1.0` for identity).
  d : Double
  /// Constant translation term added to output `x'` in pixels (`Double`,
  /// `0.0` for identity). `Matrix2D::translate(tx, ty)` sets `e = tx`.
  e : Double
  /// Constant translation term added to output `y'` in pixels (`Double`,
  /// `0.0` for identity). `Matrix2D::translate(tx, ty)` sets `f = ty`.
  f : Double
}

///|
/// Returns the identity 2D affine matrix (`a = 1.0`, `d = 1.0`, `b = c = e = f = 0.0`).
/// Maps every point `(x, y)` to itself (`m.apply(x, y) == (x, y)`), and is the
/// identity element for `Matrix2D::mul` (`identity().mul(m) == m` and
/// `m.mul(identity()) == m`).
pub fn Matrix2D::identity() -> Matrix2D {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, e: 0.0, f: 0.0 }
}

///|
/// Returns a pure translation `Matrix2D` by `(tx, ty)` pixels (`tx`, `ty` are
/// `Double` pixel offsets): `a = d = 1.0`, `b = c = 0.0`, `e = tx`, `f = ty`.
/// Unlike `Transform::translate` there is no pivot conjugation here -- this is
/// the raw affine matrix (`tx` and `ty` are not rotated by this matrix alone).
pub fn Matrix2D::translate(tx : Double, ty : Double) -> Matrix2D {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, e: tx, f: ty }
}

///|
/// Returns the 2D affine matrix product `self * other` (`Matrix2D`).
/// Matrix multiplication is associative and non-commutative: for column
/// vectors, `(self * other) * p = self * (other * p)`, so applying the result
/// to a point applies `other` first, then `self`. `self` is on the left (outer
/// transform in the local coordinate chain).
///
/// Example:
/// ```mbt nocheck
/// let t = Matrix2D::translate(30.0, 40.0)
/// let s = Transform::scale(2.0).to_matrix(100.0, 100.0)
/// let combined = t.mul(s)
/// let p = combined.apply(10.0, 20.0)
/// let round_trip = combined.invert().unwrap().apply(p.0, p.1)
/// let _ = (p, round_trip)
/// ```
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
/// Maps point `(x, y)` (`Double` coordinates in input space, typically pixels)
/// through `self`, returning the `(x', y')` pair `(a*x + c*y + e, b*x + d*y + f)`
/// as `(Double, Double)`. Always succeeds for finite inputs (affine maps have
/// no vanishing line; contrast `Homography::apply` which returns an `Option`).
pub fn Matrix2D::apply(self : Matrix2D, x : Double, y : Double) -> (Double, Double) {
  (self.a * x + self.c * y + self.e, self.b * x + self.d * y + self.f)
}

///|
/// Returns the inverse matrix `M^-1` (`Matrix2D?`) such that `M^-1` undoes
/// `self` (`invert().apply(self.apply(x, y))` recovers `(x, y)` up to floating
/// point rounding). Returns `None` when `self` is singular or near-singular:
/// specifically when `det = a*d - b*c` satisfies `det.abs() < 0.000000000001`
/// (`1e-12`). For example `Transform::scale(0.0).to_matrix(w, h).invert()` is
/// `None`. Callers must handle `None` (e.g. `.unwrap()` only when invertibility
/// is guaranteed).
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
/// A 2D projective transformation (homography, row-major 3x3 math layout):
/// maps pixel point `(x, y)` to
/// `((a*x + b*y + c) / w, (d*x + e*y + f) / w)` where `w = g*x + h*y + i`.
/// Rows are `[a, b, c]`, `[d, e, f]`, `[g, h, i]` over homogeneous column
/// `(x, y, 1)`.
///
/// 2D affine transforms are the special case `g = h = 0, i = 1`; perspective
/// transforms (`RotateX`, `RotateY`, `TranslateZ` under `Perspective`) produce
/// nonzero `g` and/or `h` and/or non-unit `i`. Entries are homogeneous up to a
/// common nonzero scale factor (multiplying all 9 fields by `k != 0` leaves
/// `apply` results unchanged); methods do not force `i = 1`. Pure value type
/// (`#derive(Eq)`).
///
/// Naming caution vs `Matrix2D`: `Homography` uses row-major names so `b`
/// multiplies `y` in the `x'` numerator and `d` multiplies `x` in the `y'`
/// numerator, whereas `Matrix2D` uses CSS names (`c` multiplies `y`, `b`
/// multiplies `x`). Use `Homography::from_affine` to convert safely.
#derive(Eq)
pub(all) struct Homography {
  /// Numerator coefficient of `x` for output `x'` in `(a*x + b*y + c) / w`
  /// (`Double`, unitless ratio; `1.0` for identity).
  a : Double
  /// Numerator coefficient of `y` for output `x'` in `(a*x + b*y + c) / w`
  /// (`Double`, unitless ratio; `0.0` for identity). Corresponds to `Matrix2D.c`
  /// in affine form.
  b : Double
  /// Constant numerator term for output `x'` (`Double`, in pixels when `w = 1`;
  /// `0.0` for identity). Corresponds to `Matrix2D.e` in affine form.
  c : Double
  /// Numerator coefficient of `x` for output `y'` in `(d*x + e*y + f) / w`
  /// (`Double`, unitless ratio; `0.0` for identity). Corresponds to `Matrix2D.b`
  /// in affine form.
  d : Double
  /// Numerator coefficient of `y` for output `y'` in `(d*x + e*y + f) / w`
  /// (`Double`, unitless ratio; `1.0` for identity).
  e : Double
  /// Constant numerator term for output `y'` (`Double`, in pixels when `w = 1`;
  /// `0.0` for identity). Corresponds to `Matrix2D.f` in affine form.
  f : Double
  /// Denominator `w = g*x + h*y + i` coefficient of `x` (`Double`, perspective
  /// term with units `1 / px` so `g*x` is dimensionless; `0.0` for identity).
  g : Double
  /// Denominator `w = g*x + h*y + i` coefficient of `y` (`Double`, perspective
  /// term with units `1 / px`; `0.0` for identity).
  h : Double
  /// Constant term of denominator `w = g*x + h*y + i` (`Double`, dimensionless;
  /// `1.0` for identity and affine transforms; may differ from `1.0` after 3D
  /// perspective composition).
  i : Double
}

///|
/// Returns the identity projective homography (`a = e = i = 1.0`, all other
/// fields `0.0`). Maps every point `(x, y)` to `Some((x, y))` and is the
/// identity element for `Homography::mul`.
pub fn Homography::identity() -> Homography {
  { a: 1.0, b: 0.0, c: 0.0, d: 0.0, e: 1.0, f: 0.0, g: 0.0, h: 0.0, i: 1.0 }
}

///|
/// Returns a projective homography translating pixel points by `(tx, ty)`
/// pixels (`tx`, `ty` are `Double` pixel offsets): `c = tx`, `f = ty`, `a = e =
/// i = 1.0`, all other fields `0.0` (`w = 1` everywhere). Pure translation is
/// unaffected by pivot choice, so inside a `Transform` list it behaves like
/// `Transform::translate(tx, ty)`.
pub fn Homography::translate(tx : Double, ty : Double) -> Homography {
  { a: 1.0, b: 0.0, c: tx, d: 0.0, e: 1.0, f: ty, g: 0.0, h: 0.0, i: 1.0 }
}

///|
/// Converts a CSS-named 2D affine `Matrix2D` (`m : Matrix2D`) to row-major
/// `Homography` form with `g = 0.0, h = 0.0, i = 1.0` and field mapping
/// `a = m.a, b = m.c, c = m.e, d = m.b, e = m.d, f = m.f` (swapping the `b`/`c`
/// and `d`/`e` roles to account for CSS vs row-major naming). Preserves point
/// mapping exactly: `h.apply(x, y)` returns `Some(m.apply(x, y))` for all `(x, y)`.
pub fn Homography::from_affine(m : Matrix2D) -> Homography {
  { a: m.a, b: m.c, c: m.e, d: m.b, e: m.d, f: m.f, g: 0.0, h: 0.0, i: 1.0 }
}

///|
/// Returns the 3x3 matrix product `self * other` (`Homography`) in homogeneous
/// coordinates. Applies `other` to points first, then `self` (outer transform
/// on the left); does not normalize `i` (entries stay homogeneous up to common
/// scale). Raw matrix product with no pivot translation of its own -- to chain
/// transforms around an element origin use `Transform::then` before
/// `to_homography`/`to_homography_origin` instead of multiplying pre-pivoted
/// matrices manually.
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
/// Maps element-local point `(x, y)` (`Double` coordinates, pixels) through
/// the projective homography, returning `(Double, Double)?`:
/// - Computes `w = g*x + h*y + i`; if `w.abs() < 0.000000000001` (`1e-12`, point
///   on or too close to the vanishing line at infinity) returns `None`.
/// - Otherwise returns `Some(((a*x + b*y + c)/w, (d*x + e*y + f)/w))` in pixels.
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
/// Returns the inverse 3x3 homography (`Homography?`) via adjugate matrix and
/// determinant `det`. Returns `None` when singular or near-singular
/// (`det.abs() < 0.000000000001`, i.e. `1e-12`, e.g. a transform collapsing an
/// axis with `Scale(0.0, ...)`). Applying `inv` after `self` recovers points up
/// to floating point rounding for points not on the vanishing line.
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
/// Resolves the transform list to a 2D affine `Matrix2D` in element-local
/// coordinates (top-left of the box at `(0, 0)`, pixels) for a box of size
/// `width` x `height` (`width`, `height` `Double` in pixels).
///
/// - Pivot is ALWAYS the box center `(width/2.0, height/2.0)`:
///   `M = T(cx, cy) * M(f0) * M(f1) * ... * M(fn) * T(-cx, -cy)`. This method
///   does not take an `Origin` and ignores `Style::transform_origin`; use
///   `to_homography_origin` when a custom origin is required. Pure translations
///   are unaffected by the pivot.
/// - `Dim` translations resolve against the box: `Percent(v)` on X multiplies
///   `width` by `v / 100` (`Percent(50.0)` on a `40` px wide box = `20` px),
///   `Percent(v)` on Y uses `height`; `Px(v)` uses `v` px; `Auto` gives `0.0` px.
/// - 3D functions fold to 2D approximations: `Translate3d(x, y, z)` drops `z`;
///   `TranslateZ` and `Perspective` return identity; `RotateX(deg)` and
///   `RotateY(deg)` become `ScaleY(cos)` and `ScaleX(cos)`; `Scale3d` drops `sz`.
///   Use `to_homography` or `to_homography_origin` for real 3D/perspective
///   mapping (and note the `@ui` window runtime renders with the homography path).
/// - Angles convert from degrees to radians internally (`deg * PI / 180`). Empty
///   `funcs` (`Transform::new()`) returns `Matrix2D::identity()`.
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
/// Resolves the transform list to a full 3D/perspective projective
/// `Homography` for an element box of `width` x `height` pixels (`Double`),
/// pivoting around explicit `origin : Origin`.
///
/// - Coordinates are element-local pixels with the untransformed box's top-left
///   at `(0, 0)` and bottom-right at `(width, height)`: pass a local point to
///   `Homography::apply` (which returns `(Double, Double)?`) to get its
///   transformed position in the same local coordinate frame.
/// - `origin` resolves against `width`/`height` from `(0, 0)`: `Px(v)` is `v`
///   pixels from left (`origin.x`) or top (`origin.y`), `Percent(v)` is
///   `base * v / 100.0` (`0..100` units, `Origin::center()` is `Percent(50.0)`),
///   and `Auto` resolves to `base / 2.0` (50%). Typical values:
///   `Origin::center()`, `Origin::top_left()`, `Origin::px(x, y)`.
/// - Matrix order matches `to_matrix`: 4x4 matrices multiply left to right in
///   list order (`m = m4_mul(m, m4_func(f))`), building
///   `M = T(ox, oy, 0) * F(f0) * ... * F(fn) * T(-ox, -oy, 0)` (so for mapping
///   local points the last function in the list acts on point coordinates
///   first). Unlike `to_matrix`, 3D functions (`RotateX`, `RotateY`,
///   `TranslateZ`, `Translate3d` Z, `Scale3d` Z, `Perspective`) use real 4x4
///   transforms before projecting onto the `z = 0` input plane into a 3x3
///   `Homography`.
/// - `Percent` `Dim` translations in `Translate`/`TranslateX`/`TranslateY`
///   resolve against `width`/`height` (`Percent(50.0)` = half the box's width
///   or height).
/// - A pure 2D function list produces the same point mapping as `to_matrix`
///   when `origin` is center (`Origin::center()`), expressed as a `Homography`
///   with `g = h = 0`. A lone `Perspective(d)` (without functions giving points
///   nonzero `z`, such as `RotateX`/`RotateY`/`TranslateZ`) has `w = 1` at
///   `z = 0` input and therefore maps points identically -- place `Perspective`
///   before `RotateY`/`RotateX` (or use parent `Style::perspective`) for visible
///   perspective.
///
/// Example:
/// ```mbt nocheck
/// let flip = Transform::perspective(300.0).then(Transform::rotate_y(60.0))
/// let h = flip.to_homography_origin(120.0, 80.0, Origin::center())
/// let p_left = h.apply(0.0, 40.0)
/// let p_right = h.apply(120.0, 40.0)
/// let _ = (p_left, p_right)
/// ```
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
/// Resolves the transform list to a projective `Homography` around the default
/// center origin (`Origin::center()`, i.e. `transform-origin: 50% 50%`):
/// shorthand for `self.to_homography_origin(width, height, Origin::center())`.
/// `width` and `height` are the element box dimensions in pixels (`Double`).
/// Same coordinate frames, 3D behavior and `Perspective` caveat as
/// `to_homography_origin`; to respect a custom `Style::transform_origin`, pass
/// the resolved `Origin` to `to_homography_origin` (as the `@ui` window
/// renderer does, while also prepending a positive parent `perspective`).
pub fn Transform::to_homography(self : Transform, width : Double, height : Double) -> Homography {
  self.to_homography_origin(width, height, Origin::center())
}

///|
/// One CSS `filter` or `backdrop-filter` function descriptor. Pure data
/// (`#derive(Eq)`): constructing a `Filter` never clamps arguments or touches
/// pixels -- clamping and pixel math run later in the `@ui` paint layer on a
/// premultiplied RGBA buffer.
///
/// How to use and order:
/// - `Style::filter(f)` appends one `Filter` to the element's `filter` list;
///   `Style::filters(fs)` replaces the whole `filter` array. `Style` also has
///   one-variant shorthands that append: `blur`, `brightness`, `contrast`,
///   `grayscale`, `sepia`, `invert`, `saturate`, `hue_rotate`, `drop_shadow`
///   (`Filter::Opacity` has no `Style` shorthand -- pass `.filter(Opacity(v))`
///   explicitly; `Style::opacity` is element opacity, not a filter entry).
/// - `Style::backdrop_filter(f)` / `Style::backdrop_filters(fs)` and shorthands
///   `backdrop_blur` / `backdrop_saturate` do the same for `backdrop-filter`,
///   which filters the backdrop pixels behind the element rather than the
///   element's own layer.
/// - `filter` paints the element and its descendants into an offscreen layer
///   and runs filters sequentially in array order (index `0` first). Lists
///   produce a layer (`transform`-like compositing group) and do not change
///   layout.
///
/// Interpolation (`interpolate_computed`, e.g. via `Transition` on `"filter"`
/// or `"backdrop-filter"`): matching `Filter` variants interpolate their
/// numeric parameters (`DropShadow` interpolates `x`/`y`/`blur`/`spread` and
/// `color`, with `inset` switching at `t >= 0.5`); an empty filter list is
/// treated as identity functions matching the other list's variants
/// (`Blur(0)`, `Brightness(1)`, `Opacity(1)`, etc.); mismatched variants or
/// unequal list lengths switch the whole list discretely at `t >= 0.5`.
///
/// Example:
/// ```mbt nocheck
/// let shadow = Shadow::new(x=0.0, y=4.0, blur=8.0, color=Color::rgba(0, 0, 0, 0.3))
/// let card = Style::new()
///   .filter(DropShadow(shadow))
///   .filter(Opacity(0.9))
///   .brightness(1.05)
/// let frosted = Style::new().backdrop_blur(6.0).backdrop_saturate(1.4)
/// let _ = (card, frosted)
/// ```
#derive(Eq)
pub(all) enum Filter {
  /// `Blur(sigma)` Gaussian blur with standard deviation `sigma` in pixels
  /// (`Double`). Approximated by three box-blur passes on premultiplied pixels.
  /// `sigma <= 0.0` is a no-op identity (`0.0` is the default/identity value).
  Blur(Double)
  /// `Brightness(factor)` multiplies unpremultiplied RGB channels by `factor`
  /// (`Double`, unitless; `factor` itself is NOT pre-clamped, output RGB is
  /// clamped to `[0, 1]` after multiplying). `1.0` = identity, `0.0` = black,
  /// `factor > 1.0` brightens. Alpha channel is unchanged.
  Brightness(Double)
  /// `Contrast(factor)` scales unpremultiplied RGB channels around midpoint
  /// `0.5` via `(c - 0.5) * factor + 0.5` (`Double`, unitless `factor` not
  /// pre-clamped; output RGB clamped to `[0, 1]`). `1.0` = identity, `0.0` =
  /// uniform `0.5` grey, `0.0 < factor < 1.0` reduces contrast, `factor > 1.0`
  /// increases contrast. Alpha channel is unchanged.
  Contrast(Double)
  /// `Grayscale(amount)` blends unpremultiplied RGB toward luminance
  /// `0.2126*R + 0.7152*G + 0.0722*B` with `amount` clamped to `0..1` in the
  /// paint kernel (`Double` payload; `0.0` = identity, `1.0` = full greyscale).
  Grayscale(Double)
  /// `Sepia(amount)` blends unpremultiplied RGB toward the CSS sepia tone
  /// matrix with `amount` clamped to `0..1` in the paint kernel (`Double`
  /// payload; `0.0` = identity, `1.0` = full sepia).
  Sepia(Double)
  /// `Invert(amount)` blends unpremultiplied RGB channels toward `1 - c` with
  /// `amount` clamped to `0..1` in the paint kernel (`Double` payload; `0.0` =
  /// identity, `1.0` = fully inverted colors). Alpha is unchanged.
  Invert(Double)
  /// `Saturate(factor)` applies the CSS saturation color matrix with unitless
  /// `factor` (`Double`; `factor` is NOT pre-clamped so values above `1.0`
  /// oversaturate; output RGB clamped to `[0, 1]`). `1.0` = identity, `0.0` =
  /// luminance greyscale. Alpha is unchanged.
  Saturate(Double)
  /// `HueRotate(deg)` rotates hue by `deg` degrees (`Double` DEGREES, not
  /// radians -- converted internally via `deg * PI / 180` into the CSS hue-rotate
  /// 3x3 color matrix). `0.0` = identity, `360.0` = full turn (identity up to
  /// float rounding). Alpha is unchanged.
  HueRotate(Double)
  /// `Opacity(amount)` multiplies layer alpha by `amount` clamped to `0..1` in
  /// the paint kernel (`Double` payload; `1.0` = identity, `0.0` = fully
  /// transparent). Distinct from `Style::opacity` because it participates in
  /// filter-list order alongside the other `Filter` functions.
  Opacity(Double)
  /// `DropShadow(shadow)` casts a drop shadow from the layer's alpha shape:
  /// shifts the alpha mask by `(shadow.x, shadow.y)` pixels (rounded to nearest
  /// integer pixel in the kernel), tints it with `shadow.color` (color alpha
  /// clamped to `0..1`), Gaussian-blurs it by `shadow.blur` pixels when
  /// `shadow.blur > 0` (sharp when `blur <= 0`), and source-over composites the
  /// original layer on top. Build `shadow` with `Shadow::new` or literals.
  /// Note: `shadow.inset` is ignored by the drop-shadow filter kernel and
  /// `shadow.spread` only enlarges the offscreen layer's margin padding (it
  /// does not dilate the shadow shape itself).
  DropShadow(Shadow)
}
