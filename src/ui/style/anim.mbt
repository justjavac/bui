// Animations for `@style`: easing curves, cubic-bezier solving, transitions,
// keyframes and computed-style interpolation. Pure MoonBit, driven by the
// virtual clock in the runtime (deterministic tests).

///|
/// CSS timing function (easing curve) mapping normalized time to eased
/// progress. `sample` clamps its input `t` to `[0, 1]` before evaluating; the
/// standard curves return values in `[0, 1]`, while `CubicBezier` with `y1`/`y2`
/// outside `[0, 1]` can overshoot outside `[0, 1]`. Sampled per transition by
/// the transition runtime and per iteration by `Animation` (both driven by
/// the virtual clock, not wall time). Pure MoonBit and deterministic.
///
/// Example:
/// ```mbt nocheck
/// let linear = Easing::Linear
/// let overshoot = Easing::CubicBezier(0.34, 1.56, 0.64, 1.0)
/// let blink = Easing::Steps(2)
/// let p0 = linear.sample(0.25)
/// let p1 = overshoot.sample(0.5)
/// let p2 = blink.sample(0.4)
/// let _ = (p0, p1, p2)
/// ```
#derive(Eq)
pub(all) enum Easing {
  /// Constant linear rate (`y = x`, CSS `linear`): `sample(t)` returns `t`
  /// clamped to `[0, 1]` with no acceleration or deceleration.
  Linear
  /// CSS default `ease` (`cubic-bezier(0.25, 0.1, 0.25, 1.0)`): gentle start
  /// followed by a long smooth deceleration. Default `easing` of
  /// `Transition::new` and `Animation::new`.
  Ease
  /// CSS `ease-in` (`cubic-bezier(0.42, 0.0, 1.0, 1.0)`): starts slow and
  /// accelerates toward the end (suited to elements leaving view).
  EaseIn
  /// CSS `ease-out` (`cubic-bezier(0.0, 0.0, 0.58, 1.0)`): starts fast and
  /// decelerates to rest (suited to elements entering view).
  EaseOut
  /// CSS `ease-in-out` (`cubic-bezier(0.42, 0.0, 0.58, 1.0)`): slow at both
  /// ends and faster in the middle (suited to back-and-forth motion).
  EaseInOut
  /// `CubicBezier(x1, y1, x2, y2)` custom CSS `cubic-bezier()` curve with fixed
  /// endpoints `(0, 0)` and `(1, 1)` and control points `(x1, y1)`, `(x2, y2)`.
  /// Payload order is `x1, y1, x2, y2` (all `Double`): the first `Double` pair
  /// is the first control point and the second pair is the second control
  /// point. `x1` and `x2` should lie in `0..1` for monotonic time progress
  /// (not enforced; solved by 24 bisection steps on `x(s) = t`). `y1` and `y2`
  /// may lie outside `0..1` for anticipation or overshoot (e.g.
  /// `CubicBezier(0.34, 1.56, 0.64, 1.0)` back-out); `sample` then returns
  /// values `< 0.0` or `> 1.0` even though its input `t` is clamped to `[0, 1]`.
  CubicBezier(Double, Double, Double, Double)
  /// `Steps(n)` discrete jumps in `n` equal steps (equivalent to CSS
  /// `steps(n, end)`): for `n > 0` returns `floor(x * n) / n` for clamped
  /// `x < 1.0` and `1.0` for `x >= 1.0`, so value `k / n` is held on
  /// `[k/n, (k+1)/n)` and the final jump to `1.0` happens at `t = 1.0`. For
  /// `n <= 0` returns `0.0` for `t < 1.0` and `1.0` for `t >= 1.0` (a single
  /// jump at the end, like CSS `step-end`; never divides by zero). Start-aligned
  /// jumps (`steps(n, start)`) are not a separate variant in this API.
  Steps(Int)
}

///|
fn clamp01(t : Double) -> Double {
  if t < 0.0 {
    0.0
  } else if t > 1.0 {
    1.0
  } else {
    t
  }
}

///|
/// Cubic Bezier coordinate with endpoints 0 and 1 and control values p1/p2.
fn bezier_coord(p1 : Double, p2 : Double, s : Double) -> Double {
  let u = 1.0 - s
  3.0 * u * u * s * p1 + 3.0 * u * s * s * p2 + s * s * s
}

///|
/// Solves `bezier_x(s) = x` by bisection (24 iterations) and returns `bezier_y(s)`.
fn cubic_bezier(
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  x : Double
) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if x >= 1.0 {
    return 1.0
  }
  let mut lo = 0.0
  let mut hi = 1.0
  let mut s = x
  for _i = 0; _i < 24; _i = _i + 1 {
    let xs = bezier_coord(x1, x2, s)
    if xs < x {
      lo = s
    } else {
      hi = s
    }
    s = (lo + hi) / 2.0
  }
  bezier_coord(y1, y2, s)
}

///|
/// Evaluates the easing curve at normalized time `t` (`Double`, dimensionless
/// fraction of duration where `0.0` = start and `1.0` = end, not milliseconds).
/// Input `t` is clamped to `[0, 1]` first (`t <= 0.0` -> `0.0` input, `t >= 1.0`
/// -> `1.0` input). The return value is eased progress: in `[0, 1]` for all
/// built-in curves (`Linear`, `Ease`, `EaseIn`, `EaseOut`, `EaseInOut`,
/// `Steps`), but possibly `< 0.0` or `> 1.0` for an overshooting `CubicBezier`
/// whose `y1`/`y2` lie outside `0..1`. Callers using overshoot with
/// `interpolate_computed` get linear extrapolation on `Double` fields.
pub fn Easing::sample(self : Easing, t : Double) -> Double {
  let x = clamp01(t)
  match self {
    Linear => x
    Ease => cubic_bezier(0.25, 0.1, 0.25, 1.0, x)
    EaseIn => cubic_bezier(0.42, 0.0, 1.0, 1.0, x)
    EaseOut => cubic_bezier(0.0, 0.0, 0.58, 1.0, x)
    EaseInOut => cubic_bezier(0.42, 0.0, 0.58, 1.0, x)
    CubicBezier(a, b, c, d) => cubic_bezier(a, b, c, d, x)
    Steps(n) =>
      if n <= 0 {
        if x >= 1.0 {
          1.0
        } else {
          0.0
        }
      } else if x >= 1.0 {
        1.0
      } else {
        (x * n.to_double()).to_int().to_double() / n.to_double()
      }
  }
}

///|
/// Keyframe animation playback direction (`Animation.direction`). Only
/// applies to `Animation`, not `Transition`.
///
/// On iteration `iter_index` (0-based: `0` for the first cycle, `1` for the
/// second, ...) with linear iteration fraction `frac` in `[0, 1)`, the keyframe
/// progress input to easing is `dir_frac = frac` or `1.0 - frac` per variant;
/// `Animation::progress_at` then evaluates `easing.sample(dir_frac)`. Because
/// `direction` is applied BEFORE `easing` (rather than `1 - easing(frac)`),
/// `Reverse` with `EaseIn` decelerates at the start and moves quickly at the
/// end (the mirror of forward `EaseIn` sampling).
#derive(Eq)
pub(all) enum AnimDirection {
  /// Forward on every iteration: `dir_frac = frac` (plays keyframe offsets
  /// from `0.0` toward `1.0` each cycle). Default in `Animation::new`.
  Normal
  /// Backward on every iteration: `dir_frac = 1.0 - frac` (plays from keyframe
  /// offset `1.0` back toward `0.0` each cycle).
  Reverse
  /// Alternates starting forward: forward (`frac`) on even `iter_index`
  /// (`0, 2, ...`), backward (`1.0 - frac`) on odd `iter_index` (`1, 3, ...`).
  Alternate
  /// Alternates starting backward: backward (`1.0 - frac`) on even
  /// `iter_index` (`0, 2, ...`), forward (`frac`) on odd `iter_index`
  /// (`1, 3, ...`).
  AlternateReverse
}

///|
/// What style value a keyframe `Animation` holds outside its active iteration
/// interval (`FillMode` on `Animation.fill_mode`; transitions do not use
/// `FillMode`).
///
/// Let `local_ms = elapsed_ms - delay_ms`. Active playback covers
/// `local_ms >= 0` while `local_ms / duration_ms < iterations` (for
/// `iterations >= 0.0` and `duration_ms > 0`); before that is the pre-start
/// delay region (`local_ms < 0`) and after that is the post-end region.
/// Outside active playback, modes that produce no fill make `progress_at` and
/// `sample_style` return `None` so the element falls back to its base
/// `ComputedStyle`. Use `FillMode::None` to write the `FillMode` variant
/// explicitly where `Option`'s `None` could also be inferred.
#derive(Eq)
pub(all) enum FillMode {
  /// No fill (`FillMode::None`): `progress_at` returns `None` during positive
  /// `delay_ms` (`local_ms < 0`) and after all iterations finish, so the base
  /// style applies outside active playback. Default in `Animation::new`.
  None
  /// Forward fill: after all iterations complete (or when `duration_ms <= 0`
  /// once `local_ms >= 0`), `progress_at` returns `Some(end_progress)` where
  /// `end_progress` is the eased progress of the final iteration endpoint
  /// (accounting for `direction` and iteration count parity: e.g. `Normal` with
  /// `1.0` iteration ends at eased `1.0`, `Reverse` with `1.0` iteration ends
  /// at eased `0.0`, fractional `iterations` ends at its fractional remainder).
  /// No fill during positive `delay_ms`.
  Forwards
  /// Backward fill: during positive `delay_ms` (`local_ms < 0`) applies the
  /// eased, direction-adjusted start-of-iteration-0 progress (`easing.sample`
  /// evaluated at `0.0` for `Normal` and `Alternate`, or at `1.0` for `Reverse`
  /// and `AlternateReverse`). No fill after completion.
  Backwards
  /// Both fills: `Backwards` during positive `delay_ms` before start and
  /// `Forwards` after all iterations complete.
  Both
}

///|
/// Interpolates a numeric property from `a` to `b` at `t`.
fn lerp_d(a : Double, b : Double, t : Double) -> Double {
  a + (b - a) * t
}

///|
fn lerp_i(a : Int, b : Int, t : Double) -> Int {
  if t <= 0.0 {
    return a
  }
  if t >= 1.0 {
    return b
  }
  let v = a.to_double() + (b.to_double() - a.to_double()) * t
  if v >= 0.0 {
    (v + 0.5).to_int()
  } else {
    (v - 0.5).to_int()
  }
}

///|
fn lerp_color(a : Color, b : Color, t : Double) -> Color {
  {
    r: lerp_i(a.r, b.r, t),
    g: lerp_i(a.g, b.g, t),
    b: lerp_i(a.b, b.b, t),
    a: lerp_d(a.a, b.a, t),
  }
}

///|
fn lerp_dim(a : Dim, b : Dim, t : Double) -> Dim {
  match (a, b) {
    (Px(x), Px(y)) => Px(lerp_d(x, y, t))
    (Percent(x), Percent(y)) => Percent(lerp_d(x, y, t))
    (Auto, Auto) => Auto
    _ =>
      if t >= 0.5 {
        b
      } else {
        a
      }
  }
}

///|
fn lerp_edge(a : Edge, b : Edge, t : Double) -> Edge {
  {
    top: lerp_dim(a.top, b.top, t),
    right: lerp_dim(a.right, b.right, t),
    bottom: lerp_dim(a.bottom, b.bottom, t),
    left: lerp_dim(a.left, b.left, t),
  }
}

///|
fn lerp_border(a : Border, b : Border, t : Double) -> Border {
  {
    width: lerp_edge(a.width, b.width, t),
    color: lerp_color(a.color, b.color, t),
    radius: lerp_d(a.radius, b.radius, t),
  }
}

///|
fn lerp_paint(a : Paint, b : Paint, t : Double) -> Paint {
  match (a, b) {
    (Solid(c1), Solid(c2)) => Solid(lerp_color(c1, c2, t))
    (LinearGradient(an1, s1), LinearGradient(an2, s2)) =>
      if s1.length() == s2.length() {
        let stops : Array[GradientStop] = []
        for i = 0; i < s1.length(); i = i + 1 {
          stops.push({
            offset: lerp_d(s1[i].offset, s2[i].offset, t),
            color: lerp_color(s1[i].color, s2[i].color, t),
          })
        }
        LinearGradient(lerp_d(an1, an2, t), stops)
      } else if t >= 0.5 {
        b
      } else {
        a
      }
    (RadialGradient(cx1, cy1, r1, s1), RadialGradient(cx2, cy2, r2, s2)) =>
      if s1.length() == s2.length() {
        let stops : Array[GradientStop] = []
        for i = 0; i < s1.length(); i = i + 1 {
          stops.push({
            offset: lerp_d(s1[i].offset, s2[i].offset, t),
            color: lerp_color(s1[i].color, s2[i].color, t),
          })
        }
        RadialGradient(
          lerp_d(cx1, cx2, t),
          lerp_d(cy1, cy2, t),
          lerp_d(r1, r2, t),
          stops,
        )
      } else if t >= 0.5 {
        b
      } else {
        a
      }
    _ =>
      if t >= 0.5 {
        b
      } else {
        a
      }
  }
}

///|
/// Samples the color of a `Paint` at gradient position `t` (`Double`, fraction
/// in `0..1` matching `GradientStop.offset` units -- not degrees or pixels).
/// Returns a `Color` (RGB channels rounded to `Int` via linear interpolation,
/// alpha interpolated linearly):
/// - `Solid(c)` returns `c` unchanged for any `t` (ignores `t`).
/// - `LinearGradient(_, stops)` and `RadialGradient(_, _, _, stops)` ignore
///   gradient geometry (angle, center, radius) and only walk `stops`:
///   - Empty `stops` returns `Color::transparent()`.
///   - Otherwise `t` is clamped to `[0, 1]` into `x`; returns the first stop's
///     color when `x <= stops[0].offset` and the last stop's color when `x`
///     exceeds all offsets.
///   - Between consecutive stops `stops[i - 1]` and `stops[i]` (in array order)
///     with `x <= stops[i].offset`, interpolates color at local fraction
///     `(x - a.offset) / (b.offset - a.offset)` clamped to `[0, 1]` (or `1.0`
///     when `b.offset - a.offset <= 0.0`). Supply `stops` sorted by ascending
///     `offset` for meaningful piecewise-linear results.
/// Does not apply any `Easing` curve itself; pass eased `t` if easing is wanted.
pub fn Paint::sample(self : Paint, t : Double) -> Color {
  let stops = match self {
    Solid(c) => return c
    LinearGradient(_, st) => st
    RadialGradient(_, _, _, st) => st
  }
  if stops.length() == 0 {
    return Color::transparent()
  }
  let x = clamp01(t)
  if x <= stops[0].offset {
    return stops[0].color
  }
  for i = 1; i < stops.length(); i = i + 1 {
    if x <= stops[i].offset {
      let a = stops[i - 1]
      let b = stops[i]
      let span = b.offset - a.offset
      let lt = if span <= 0.0 {
        1.0
      } else {
        (x - a.offset) / span
      }
      return lerp_color(a.color, b.color, clamp01(lt))
    }
  }
  stops[stops.length() - 1].color
}

///|
fn lerp_shadow(a : Array[Shadow], b : Array[Shadow], t : Double) -> Array[Shadow] {
  if a.length() != b.length() {
    return if t >= 0.5 {
      b
    } else {
      a
    }
  }
  let out : Array[Shadow] = []
  for i = 0; i < a.length(); i = i + 1 {
    let x = a[i]
    let y = b[i]
    out.push({
      x: lerp_d(x.x, y.x, t),
      y: lerp_d(x.y, y.y, t),
      blur: lerp_d(x.blur, y.blur, t),
      spread: lerp_d(x.spread, y.spread, t),
      color: lerp_color(x.color, y.color, t),
      inset: if t >= 0.5 {
        y.inset
      } else {
        x.inset
      },
    })
  }
  out
}

///|
fn lerp_opt_d(a : Double?, b : Double?, t : Double) -> Double? {
  match (a, b) {
    (Some(x), Some(y)) => Some(lerp_d(x, y, t))
    (Some(x), None) => Some(x)
    (None, Some(y)) => Some(y)
    (None, None) => None
  }
}

///|
fn lerp_transform_func(
  a : TransformFunc,
  b : TransformFunc,
  t : Double
) -> TransformFunc? {
  match (a, b) {
    (Translate(x1, y1), Translate(x2, y2)) =>
      Some(Translate(lerp_dim(x1, x2, t), lerp_dim(y1, y2, t)))
    (TranslateX(x1), TranslateX(x2)) => Some(TranslateX(lerp_dim(x1, x2, t)))
    (TranslateY(y1), TranslateY(y2)) => Some(TranslateY(lerp_dim(y1, y2, t)))
    (Translate3d(x1, y1, z1), Translate3d(x2, y2, z2)) =>
      Some(Translate3d(lerp_d(x1, x2, t), lerp_d(y1, y2, t), lerp_d(z1, z2, t)))
    (TranslateZ(x), TranslateZ(y)) => Some(TranslateZ(lerp_d(x, y, t)))
    (Rotate(x), Rotate(y)) => Some(Rotate(lerp_d(x, y, t)))
    (RotateX(x), RotateX(y)) => Some(RotateX(lerp_d(x, y, t)))
    (RotateY(x), RotateY(y)) => Some(RotateY(lerp_d(x, y, t)))
    (Scale(x1, y1), Scale(x2, y2)) =>
      Some(Scale(lerp_d(x1, x2, t), lerp_d(y1, y2, t)))
    (ScaleX(x), ScaleX(y)) => Some(ScaleX(lerp_d(x, y, t)))
    (ScaleY(x), ScaleY(y)) => Some(ScaleY(lerp_d(x, y, t)))
    (Scale3d(x1, y1, z1), Scale3d(x2, y2, z2)) =>
      Some(Scale3d(lerp_d(x1, x2, t), lerp_d(y1, y2, t), lerp_d(z1, z2, t)))
    (Perspective(x), Perspective(y)) => Some(Perspective(lerp_d(x, y, t)))
    (Skew(x1, y1), Skew(x2, y2)) =>
      Some(Skew(lerp_d(x1, x2, t), lerp_d(y1, y2, t)))
    (Matrix(a1, b1, c1, d1, e1, f1), Matrix(a2, b2, c2, d2, e2, f2)) =>
      Some(Matrix(
        lerp_d(a1, a2, t),
        lerp_d(b1, b2, t),
        lerp_d(c1, c2, t),
        lerp_d(d1, d2, t),
        lerp_d(e1, e2, t),
        lerp_d(f1, f2, t),
      ))
    _ => None
  }
}

///|
/// The identity value of the same transform function shape, used when
/// interpolating `transform: none` against a function list.
fn identity_transform_func(f : TransformFunc) -> TransformFunc {
  match f {
    Translate(_, _) => Translate(Px(0.0), Px(0.0))
    TranslateX(_) => TranslateX(Px(0.0))
    TranslateY(_) => TranslateY(Px(0.0))
    Translate3d(_, _, _) => Translate3d(0.0, 0.0, 0.0)
    TranslateZ(_) => TranslateZ(0.0)
    Rotate(_) => Rotate(0.0)
    RotateX(_) => RotateX(0.0)
    RotateY(_) => RotateY(0.0)
    Scale(_, _) => Scale(1.0, 1.0)
    ScaleX(_) => ScaleX(1.0)
    ScaleY(_) => ScaleY(1.0)
    Scale3d(_, _, _) => Scale3d(1.0, 1.0, 1.0)
    Skew(_, _) => Skew(0.0, 0.0)
    Perspective(_) => Perspective(0.0)
    Matrix(_, _, _, _, _, _) => Matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
  }
}

///|
/// Interpolates two transform lists function-by-function; an empty list is
/// treated as the identity of the other list's shape. Mismatched shapes
/// switch discretely at `t >= 0.5`.
fn lerp_transform(a : Transform, b : Transform, t : Double) -> Transform {
  if a == b {
    return a
  }
  let na = a.funcs.length()
  let nb = b.funcs.length()
  if na == 0 && nb > 0 {
    let out : Array[TransformFunc] = []
    for i = 0; i < nb; i = i + 1 {
      let bf = b.funcs[i]
      match lerp_transform_func(identity_transform_func(bf), bf, t) {
        Some(f) => out.push(f)
        None =>
          return if t >= 0.5 {
            b
          } else {
            a
          }
      }
    }
    return { funcs: out }
  }
  if nb == 0 && na > 0 {
    let out : Array[TransformFunc] = []
    for i = 0; i < na; i = i + 1 {
      let af = a.funcs[i]
      match lerp_transform_func(af, identity_transform_func(af), t) {
        Some(f) => out.push(f)
        None =>
          return if t >= 0.5 {
            b
          } else {
            a
          }
      }
    }
    return { funcs: out }
  }
  if na != nb {
    return if t >= 0.5 {
      b
    } else {
      a
    }
  }
  let out : Array[TransformFunc] = []
  for i = 0; i < na; i = i + 1 {
    match lerp_transform_func(a.funcs[i], b.funcs[i], t) {
      Some(f) => out.push(f)
      None =>
        return if t >= 0.5 {
          b
        } else {
          a
        }
    }
  }
  { funcs: out }
}

///|
fn lerp_filter_one(a : Filter, b : Filter, t : Double) -> Filter? {
  match (a, b) {
    (Blur(x), Blur(y)) => Some(Blur(lerp_d(x, y, t)))
    (Brightness(x), Brightness(y)) => Some(Brightness(lerp_d(x, y, t)))
    (Contrast(x), Contrast(y)) => Some(Contrast(lerp_d(x, y, t)))
    (Grayscale(x), Grayscale(y)) => Some(Grayscale(lerp_d(x, y, t)))
    (Sepia(x), Sepia(y)) => Some(Sepia(lerp_d(x, y, t)))
    (Invert(x), Invert(y)) => Some(Invert(lerp_d(x, y, t)))
    (Saturate(x), Saturate(y)) => Some(Saturate(lerp_d(x, y, t)))
    (HueRotate(x), HueRotate(y)) => Some(HueRotate(lerp_d(x, y, t)))
    (Opacity(x), Opacity(y)) => Some(Opacity(lerp_d(x, y, t)))
    (DropShadow(x), DropShadow(y)) => {
      let s = lerp_shadow([x], [y], t)
      Some(DropShadow(s[0]))
    }
    _ => None
  }
}

///|
/// The identity value of the same filter function shape, used when
/// interpolating `filter: none` against a filter list.
fn identity_filter_like(f : Filter) -> Filter {
  match f {
    Blur(_) => Blur(0.0)
    Brightness(_) => Brightness(1.0)
    Contrast(_) => Contrast(1.0)
    Grayscale(_) => Grayscale(0.0)
    Sepia(_) => Sepia(0.0)
    Invert(_) => Invert(0.0)
    Saturate(_) => Saturate(1.0)
    HueRotate(_) => HueRotate(0.0)
    Opacity(_) => Opacity(1.0)
    DropShadow(_) =>
      DropShadow({
        x: 0.0,
        y: 0.0,
        blur: 0.0,
        spread: 0.0,
        color: Color::transparent(),
        inset: false,
      })
  }
}

///|
/// Interpolates two filter lists function-by-function; an empty list is
/// treated as the identity of the other list's shape. Mismatched shapes
/// switch discretely at `t >= 0.5`.
fn lerp_filters(a : Array[Filter], b : Array[Filter], t : Double) -> Array[Filter] {
  if a == b {
    return a
  }
  if a.length() == 0 && b.length() > 0 {
    let out : Array[Filter] = []
    for i = 0; i < b.length(); i = i + 1 {
      let bf = b[i]
      match lerp_filter_one(identity_filter_like(bf), bf, t) {
        Some(f) => out.push(f)
        None =>
          return if t >= 0.5 {
            b
          } else {
            a
          }
      }
    }
    return out
  }
  if b.length() == 0 && a.length() > 0 {
    let out : Array[Filter] = []
    for i = 0; i < a.length(); i = i + 1 {
      let af = a[i]
      match lerp_filter_one(af, identity_filter_like(af), t) {
        Some(f) => out.push(f)
        None =>
          return if t >= 0.5 {
            b
          } else {
            a
          }
      }
    }
    return out
  }
  if a.length() != b.length() {
    return if t >= 0.5 {
      b
    } else {
      a
    }
  }
  let out : Array[Filter] = []
  for i = 0; i < a.length(); i = i + 1 {
    match lerp_filter_one(a[i], b[i], t) {
      Some(f) => out.push(f)
      None =>
        return if t >= 0.5 {
          b
        } else {
          a
        }
    }
  }
  out
}

///|
fn lerp_corners_opt(a : Corners?, b : Corners?, t : Double) -> Corners? {
  match (a, b) {
    (Some(x), Some(y)) =>
      Some({
        top_left: lerp_d(x.top_left, y.top_left, t),
        top_right: lerp_d(x.top_right, y.top_right, t),
        bottom_right: lerp_d(x.bottom_right, y.bottom_right, t),
        bottom_left: lerp_d(x.bottom_left, y.bottom_left, t),
      })
    _ => if t >= 0.5 {
      b
    } else {
      a
    }
  }
}

///|
fn lerp_origin(a : Origin, b : Origin, t : Double) -> Origin {
  { x: lerp_dim(a.x, b.x, t), y: lerp_dim(a.y, b.y, t) }
}

///|
fn lerp_clip_path(a : ClipPath?, b : ClipPath?, t : Double) -> ClipPath? {
  match (a, b) {
    (None, None) => None
    (Some(x), Some(y)) =>
      match (x, y) {
        (Inset(a1, a2, a3, a4, a5), Inset(b1, b2, b3, b4, b5)) =>
          Some(
            Inset(
              lerp_d(a1, b1, t),
              lerp_d(a2, b2, t),
              lerp_d(a3, b3, t),
              lerp_d(a4, b4, t),
              lerp_d(a5, b5, t),
            ),
          )
        (Circle(a1, a2, a3), Circle(b1, b2, b3)) =>
          Some(Circle(lerp_d(a1, b1, t), lerp_d(a2, b2, t), lerp_d(a3, b3, t)))
        (Ellipse(a1, a2, a3, a4), Ellipse(b1, b2, b3, b4)) =>
          Some(
            Ellipse(
              lerp_d(a1, b1, t),
              lerp_d(a2, b2, t),
              lerp_d(a3, b3, t),
              lerp_d(a4, b4, t),
            ),
          )
        (Polygon(pa), Polygon(pb)) =>
          if pa.length() == pb.length() {
            let out : Array[(Double, Double)] = []
            for i = 0; i < pa.length(); i = i + 1 {
              out.push((lerp_d(pa[i].0, pb[i].0, t), lerp_d(pa[i].1, pb[i].1, t)))
            }
            Some(Polygon(out))
          } else if t >= 0.5 {
            Some(y)
          } else {
            Some(x)
          }
        _ => if t >= 0.5 {
          Some(y)
        } else {
          Some(x)
        }
      }
    (Some(_), None) => if t >= 0.5 {
      None
    } else {
      a
    }
    (None, Some(_)) => if t >= 0.5 {
      b
    } else {
      None
    }
  }
}

///|
fn lerp_perspective(a : Double?, b : Double?, t : Double) -> Double? {
  match (a, b) {
    (Some(x), Some(y)) => Some(lerp_d(x, y, t))
    _ => if t >= 0.5 {
      b
    } else {
      a
    }
  }
}

///|
/// Interpolates all fields of two resolved `ComputedStyle`s (`a` at `t = 0`,
/// `b` at `t = 1`) at progress `t` (`Double`, dimensionless -- NOT milliseconds).
/// Returns a new `ComputedStyle`; neither input is modified.
///
/// `t` is normally eased progress from `Easing::sample` (transitions pass
/// `easing.sample` output directly here, so overshooting `CubicBezier` curves
/// pass `t < 0` or `t > 1`). Interpolation rules by field kind:
/// - Continuous `Double` fields use linear `a + (b - a) * t` WITHOUT clamping
///   `t` (`opacity`, `font_size`, `font_weight`, `row_gap`, `column_gap`,
///   `grow`, `shrink`, `line_height`, `letter_spacing`, border radius, filter
///   numeric parameters, numeric transform parameters, etc.), so overshoot
///   extrapolates past the endpoints.
/// - `Int` fields (`z_index`, `order`) and color `r`/`g`/`b` channels clamp `t`
///   to `[0, 1]` and round to the nearest `Int`; color alpha `Color.a` is a
///   `Double` and uses unclamped linear interpolation (alpha can overshoot
///   outside `[0, 1]` for `t` outside `[0, 1]`).
/// - `Dim` fields (`width`, `height`, `min_*`/`max_*` sizes, `basis`, `top`,
///   `right`, `bottom`, `left`, and `padding`/`margin` sides): `Px` with `Px`
///   and `Percent` with `Percent` interpolate linearly (no unit conversion
///   between `Px` and `Percent`); `Auto` with `Auto` stays `Auto`; mixed `Dim`
///   kinds switch discretely at `t >= 0.5`.
/// - `bg_paint`: `Solid` with `Solid` lerps colors; two `LinearGradient`s (or
///   two `RadialGradient`s) with equal stop counts lerp geometry and per-stop
///   offsets/colors; all other pairs switch at `t >= 0.5`. `shadow` lists lerp
///   per-shadow numeric fields when lengths match (`inset` switches at `0.5`)
///   and switch at `t >= 0.5` when lengths differ.
/// - `transform`: interpolates function-by-function when `funcs` lengths
///   match and corresponding `TransformFunc` variants match. An empty `funcs`
///   list (`transform: none`) is expanded to the identity value of the other
///   list's shape. Mismatched lengths or function kinds switch the whole
///   `Transform` at `t >= 0.5`.
/// - `filter` and `backdrop`: analogous function-by-function interpolation
///   for matching `Filter` variants (including `DropShadow`); an empty list is
///   treated as identity filter values matching the other list's variants.
///   Mismatched lengths or variants switch the whole list at `t >= 0.5`.
/// - `transform_origin` lerps `x` and `y`; `corners` and `perspective` lerp
///   when both sides are `Some` and otherwise switch at `t >= 0.5`;
///   `aspect_ratio` lerps when both `Some` and otherwise keeps whichever side
///   is `Some` (`None` only when both are `None`). `clip_path` lerps matching
///   `Inset`/`Circle`/`Ellipse` shapes or `Polygon`s with equal vertex counts,
///   and otherwise switches at `t >= 0.5` (including `None` vs `Some`).
/// - Discrete fields (layout/display enums, alignment, grid placement, font
///   family/style flags, text flags, `mix_blend_mode`, and the `transition` and
///   `animation` declaration lists themselves) switch from `a` to `b` at
///   `t >= 0.5`.
///
/// This function interpolates every `ComputedStyle` field; restricting output
/// to `Transition.property` is done by the transition runtime afterwards. For
/// keyframe `Style` patches resolved over a base style see `apply_patch` and
/// `Keyframes::sample`; to evaluate an `Animation` directly see
/// `Animation::sample_style`.
///
/// Example:
/// ```mbt nocheck
/// let a = resolve(Style::new().opacity(0.0).translate(0.0, 0.0))
/// let b = resolve(Style::new().opacity(1.0).translate(100.0, 0.0))
/// let mid = interpolate_computed(a, b, 0.5)
/// let over_t = interpolate_computed(a, b, 1.2)
/// let _ = (mid.opacity, over_t.opacity)
/// ```
pub fn interpolate_computed(
  a : ComputedStyle,
  b : ComputedStyle,
  t : Double
) -> ComputedStyle {
  let k = t
  let disc = k >= 0.5
  {
    display: if disc {
      b.display
    } else {
      a.display
    },
    position: if disc {
      b.position
    } else {
      a.position
    },
    z_index: lerp_i(a.z_index, b.z_index, k),
    overflow_x: if disc {
      b.overflow_x
    } else {
      a.overflow_x
    },
    overflow_y: if disc {
      b.overflow_y
    } else {
      a.overflow_y
    },
    visible: if disc {
      b.visible
    } else {
      a.visible
    },
    pointer_events: if disc {
      b.pointer_events
    } else {
      a.pointer_events
    },
    width: lerp_dim(a.width, b.width, k),
    height: lerp_dim(a.height, b.height, k),
    min_width: lerp_dim(a.min_width, b.min_width, k),
    min_height: lerp_dim(a.min_height, b.min_height, k),
    max_width: lerp_dim(a.max_width, b.max_width, k),
    max_height: lerp_dim(a.max_height, b.max_height, k),
    padding: lerp_edge(a.padding, b.padding, k),
    margin: lerp_edge(a.margin, b.margin, k),
    box_sizing: if disc {
      b.box_sizing
    } else {
      a.box_sizing
    },
    aspect_ratio: lerp_opt_d(a.aspect_ratio, b.aspect_ratio, k),
    direction: if disc {
      b.direction
    } else {
      a.direction
    },
    wrap: if disc {
      b.wrap
    } else {
      a.wrap
    },
    justify: if disc {
      b.justify
    } else {
      a.justify
    },
    align: if disc {
      b.align
    } else {
      a.align
    },
    align_content: if disc {
      b.align_content
    } else {
      a.align_content
    },
    align_self: if disc {
      b.align_self
    } else {
      a.align_self
    },
    row_gap: lerp_d(a.row_gap, b.row_gap, k),
    column_gap: lerp_d(a.column_gap, b.column_gap, k),
    grow: lerp_d(a.grow, b.grow, k),
    shrink: lerp_d(a.shrink, b.shrink, k),
    basis: lerp_dim(a.basis, b.basis, k),
    order: lerp_i(a.order, b.order, k),
    grid_template_columns: if disc {
      b.grid_template_columns
    } else {
      a.grid_template_columns
    },
    grid_template_rows: if disc {
      b.grid_template_rows
    } else {
      a.grid_template_rows
    },
    grid_auto_rows: if disc {
      b.grid_auto_rows
    } else {
      a.grid_auto_rows
    },
    grid_auto_columns: if disc {
      b.grid_auto_columns
    } else {
      a.grid_auto_columns
    },
    grid_column: if disc {
      b.grid_column
    } else {
      a.grid_column
    },
    grid_row: if disc {
      b.grid_row
    } else {
      a.grid_row
    },
    top: lerp_dim(a.top, b.top, k),
    right: lerp_dim(a.right, b.right, k),
    bottom: lerp_dim(a.bottom, b.bottom, k),
    left: lerp_dim(a.left, b.left, k),
    bg_paint: lerp_paint(a.bg_paint, b.bg_paint, k),
    opacity: lerp_d(a.opacity, b.opacity, k),
    border: lerp_border(a.border, b.border, k),
    shadow: lerp_shadow(a.shadow, b.shadow, k),
    color: lerp_color(a.color, b.color, k),
    font_size: lerp_d(a.font_size, b.font_size, k),
    font_weight: lerp_d(a.font_weight, b.font_weight, k),
    font_family: if disc {
      b.font_family
    } else {
      a.font_family
    },
    italic: if disc {
      b.italic
    } else {
      a.italic
    },
    underline: if disc {
      b.underline
    } else {
      a.underline
    },
    line_height: lerp_d(a.line_height, b.line_height, k),
    letter_spacing: lerp_d(a.letter_spacing, b.letter_spacing, k),
    text_align: if disc {
      b.text_align
    } else {
      a.text_align
    },
    white_space: if disc {
      b.white_space
    } else {
      a.white_space
    },
    text_overflow: if disc {
      b.text_overflow
    } else {
      a.text_overflow
    },
    text_transform: if disc {
      b.text_transform
    } else {
      a.text_transform
    },
    transition: if disc {
      b.transition
    } else {
      a.transition
    },
    animation: if disc {
      b.animation
    } else {
      a.animation
    },
    transform: lerp_transform(a.transform, b.transform, k),
    filter: lerp_filters(a.filter, b.filter, k),
    corners: lerp_corners_opt(a.corners, b.corners, k),
    transform_origin: lerp_origin(a.transform_origin, b.transform_origin, k),
    perspective: lerp_perspective(a.perspective, b.perspective, k),
    clip_path: lerp_clip_path(a.clip_path, b.clip_path, k),
    mix_blend_mode: if disc {
      b.mix_blend_mode
    } else {
      a.mix_blend_mode
    },
    backdrop: lerp_filters(a.backdrop, b.backdrop, k),
  }
}

// ---- Transitions ------------------------------------------------------------

///|
/// One CSS-style transition declaration (`property`, `duration_ms` in ms,
/// `easing`, `delay_ms` in ms). Transitions interpolate between computed
/// styles over time; attach an `Array[Transition]` to a `Style` with
/// `Style::transition` (replaces the `transition` array on that `Style`;
/// `Style::merge` also replaces `transition` right-biased with `other`'s list).
///
/// Runtime behavior (driven by the virtual clock, not wall time):
/// - A transition starts for an element only when its resolved base
///   `ComputedStyle` changes and a `Transition` entry matches a changed field
///   with `duration_ms > 0` (`duration_ms <= 0` disables transitions for that
///   entry -- values jump straight to target). `hover`/`active` overlay patches
///   (`Style::hover`, `Style::active`) or model updates trigger this naturally.
/// - Each active transition calls `interpolate_computed` at eased progress
///   `t = easing.sample(r)` (`r` = `elapsed_ms / duration_ms` clamped to
///   `[0, 1]`) and overlays only the field(s) named by `property` onto the
///   target style; non-transitioned fields take their new target values
///   immediately (even during `delay_ms`).
/// - Positive `delay_ms` holds the start (`from`) value on transitioned fields
///   during the delay. Negative `delay_ms` shifts the start backwards in time
///   (`elapsed = (now - start_ms) - delay_ms` > `now - start_ms`), so playback
///   begins partway through the duration (or completes immediately if
///   `delay_ms <= -duration_ms`).
/// - Multiple entries animate independently and compose in declaration order
///   onto shared fields. New changes supersede running transitions whose
///   property families overlap (continuing from the current interpolated
///   value); unrelated running transitions continue unaffected.
///
/// Example:
/// ```mbt nocheck
/// let fade = Transition::new("opacity", 200, easing=Easing::EaseOut)
/// let slide = Transition::new("transform", 250, delay_ms=30)
/// let card = Style::new()
///   .opacity(0.8)
///   .transition([fade, slide])
///   .hover(Style::new().opacity(1.0).translate(0.0, -4.0))
/// let _ = card
/// ```
#derive(Eq)
pub(all) struct Transition {
  /// Target property selector (`String`): `"all"` (or `"*"` or
  /// `transition_all`) matches all interpolatable fields; a single CSS-style
  /// name or comma-separated list (`"opacity, transform"`, whitespace around
  /// commas trimmed) selects specific fields. Recognized names: `"opacity"`,
  /// `"color"`, `"background"`/`"background-color"`/`"bg"`, `"border-color"`,
  /// `"border-radius"`/`"radius"`, `"width"`, `"height"`, `"min-width"`,
  /// `"min-height"`, `"max-width"`, `"max-height"`, `"left"`, `"right"`, `"top"`,
  /// `"bottom"`, `"padding"`, `"margin"`, `"font-size"`, `"line-height"`,
  /// `"letter-spacing"`, `"box-shadow"`/`"shadow"`, `"transform"`,
  /// `"transform-origin"`/`"origin"`, `"filter"`, `"backdrop-filter"`/`"backdrop"`,
  /// `"clip-path"`, `"mix-blend-mode"`, `"perspective"`,
  /// `"border-corner-radius"`/`"corners"`. Unrecognized names never match a
  /// change and therefore never trigger a transition.
  property : String
  /// Duration of one transition run from old value to target value in
  /// milliseconds (`Int`, not per-loop -- transitions run once per change).
  /// Must be `> 0` to trigger (`duration_ms <= 0` disables this transition and
  /// applies target values immediately).
  duration_ms : Int
  /// Timing curve (`Easing`) applied to normalized transition time
  /// `elapsed_ms / duration_ms` (input clamped to `[0, 1]`). Defaults to
  /// `Easing::Ease` in `Transition::new`. Overshooting `CubicBezier` output is
  /// passed to `interpolate_computed`, extrapolating `Double` fields.
  easing : Easing
  /// Start delay in milliseconds (`Int`, default `0` in `Transition::new`).
  /// Positive values hold start values on transitioned properties while
  /// delaying their interpolation; negative values start partway into the
  /// duration (and shorten the remaining wall/clock time until completion).
  delay_ms : Int
}

///|
/// Wildcard transition property constant (`pub let transition_all : String = "all"`).
/// Equals `"all"`, matching every supported field change in `interpolate_computed`
/// (discrete fields still switch at `t >= 0.5`). Pass as `property` to
/// `Transition::new` (or use the shorthand `Transition::every`). The runtime
/// also accepts `"*"` as an equivalent wildcard string.
pub let transition_all : String = "all"

///|
/// Creates a `Transition` for CSS property `property` over `duration_ms`
/// milliseconds.
///
/// Parameters:
/// - `property : String` -- property name, comma-separated names, or `"all"` /
///   `transition_all` (see `Transition.property` for recognized names).
/// - `duration_ms : Int` -- duration in milliseconds; `> 0` required for the
///   runtime to start a transition (`0` or negative disables it).
/// - `easing? : Easing` -- optional labeled `easing=...` timing curve, defaults
///   to `Easing::Ease` when omitted.
/// - `delay_ms? : Int` -- optional labeled `delay_ms=...` start delay in
///   milliseconds, defaults to `0`. Negative values start partway in.
///
/// Build immutable variations with `Transition::with_easing` and
/// `Transition::with_delay`, and apply to elements via `Style::transition`.
pub fn Transition::new(
  property : String,
  duration_ms : Int,
  easing? : Easing,
  delay_ms? : Int
) -> Transition {
  {
    property,
    duration_ms,
    easing: easing.unwrap_or(Ease),
    delay_ms: delay_ms.unwrap_or(0),
  }
}

///|
/// Creates a `Transition` for every animatable property: equivalent to
/// `Transition::new(transition_all, duration_ms, easing?=easing, delay_ms?=delay_ms)`
/// (`property = "all"`).
///
/// Parameters and defaults:
/// - `duration_ms : Int` -- duration in milliseconds; must be `> 0` to trigger
///   (`duration_ms == 0` or negative disables the transition).
/// - `easing? : Easing` -- optional `easing=...`, defaults to `Easing::Ease`.
/// - `delay_ms? : Int` -- optional `delay_ms=...` in milliseconds, defaults to
///   `0` (negative allowed: starts partway in).
///
/// With `"all"`, every interpolatable field that changed animates with this
/// curve/duration and discrete fields switch at halfway (`t >= 0.5`).
///
/// Example:
/// ```mbt nocheck
/// let t_all = Transition::every(200, easing=Easing::CubicBezier(0.2, 0.0, 0.0, 1.0))
/// let t_later = t_all.with_delay(50).with_easing(Easing::Linear)
/// let disabled = Transition::new(transition_all, 0)
/// let s = Style::new().transition([t_later, disabled])
/// let _ = (s, t_all.property == t_later.property)
/// ```
pub fn Transition::every(duration_ms : Int, easing? : Easing, delay_ms? : Int) -> Transition {
  Transition::new("all", duration_ms, easing?=easing, delay_ms?=delay_ms)
}

///|
/// Returns a new `Transition` copy with `easing` set to `e` (`Easing`) and all
/// other fields (`property`, `duration_ms`, `delay_ms`) unchanged; `self` is
/// not mutated. Useful for deriving hover/press variants of a base timing.
pub fn Transition::with_easing(self : Transition, e : Easing) -> Transition {
  { ..self, easing: e }
}

///|
/// Returns a new `Transition` copy with `delay_ms` set to `ms` milliseconds
/// (`Int`) and all other fields (`property`, `duration_ms`, `easing`)
/// unchanged; `self` is not mutated. `ms = 0` clears the delay; negative `ms`
/// starts the transition partway through its duration.
pub fn Transition::with_delay(self : Transition, ms : Int) -> Transition {
  { ..self, delay_ms: ms }
}

// ---- Keyframes --------------------------------------------------------------

///|
/// A named keyframe track: an array of `(offset, Style patch)` pairs with
/// `offset` in `[0, 1]` (fraction of keyframe progress: `0.0` = 0%, `1.0` =
/// 100%, dimensionless -- not milliseconds and not `0..100` percentages).
/// Each frame's `Style` is a sparse patch applied independently over the
/// animation's `base` `ComputedStyle` (via `apply_patch`), not chained on top
/// of the previous frame; properties omitted from a frame therefore take
/// their `base` values when that frame is interpolated. Construct with
/// `Keyframes::new` to clamp and sort offsets, then play with `Animation::new`
/// (and `Style::animation` or `Style::keyframes`).
#derive(Eq)
pub(all) struct Keyframes {
  /// Name identifying this keyframe definition (`String`, e.g. `"fade"`).
  /// Informational label included in structural `Eq` of `Keyframes` and
  /// `Animation`: because the runtime restarts an element's animation clock
  /// whenever its resolved `Array[Animation]` value changes, renaming `name`
  /// also restarts playback.
  name : String
  /// `(offset, Style)` keyframe pairs (`offset` `Double` in `[0, 1]`, `Style`
  /// patch applied over `base`). Sorted by ascending `offset` and clamped to
  /// `[0, 1]` when built with `Keyframes::new` (direct struct literals bypass
  /// that normalization, though `Keyframes::sample` still selects brackets by
  /// comparing offsets).
  frames : Array[(Double, Style)]
}

///|
/// Creates a named `Keyframes` list from `(offset, patch)` pairs (`name :
/// String`, `frames : Array[(Double, Style)]`), clamping each `offset` to
/// `[0, 1]` (`off < 0.0` -> `0.0`, `off > 1.0` -> `1.0`) and sorting frames by
/// ascending `offset`. Offsets are fractions of eased animation progress
/// (`0.0` = 0%, `0.5` = 50%, `1.0` = 100%), NOT milliseconds or `0..100`
/// percentages. `frames` is copied (not mutated); an empty `frames` array is
/// allowed and samples to `base`. Explicit frames at `0.0` and `1.0` are
/// recommended when `FillMode` should hold exact start/end states.
///
/// Example:
/// ```mbt nocheck
/// let fade = Keyframes::new("fade", [
///   (0.0, Style::new().opacity(0.0)),
///   (1.0, Style::new().opacity(1.0)),
/// ])
/// ignore(fade)
/// ```
pub fn Keyframes::new(name : String, frames : Array[(Double, Style)]) -> Keyframes {
  let out : Array[(Double, Style)] = []
  for i = 0; i < frames.length(); i = i + 1 {
    let (off, st) = frames[i]
    let clamped = if off < 0.0 {
      0.0
    } else if off > 1.0 {
      1.0
    } else {
      off
    }
    out.push((clamped, st))
  }
  out.sort_by(fn(x : (Double, Style), y : (Double, Style)) -> Int32 {
    if x.0 < y.0 {
      -1
    } else if x.0 > y.0 {
      1
    } else {
      0
    }
  })
  { name, frames: out }
}

///|
/// Samples the keyframe track at progress `t` (`Double`, dimensionless
/// keyframe progress, NOT milliseconds) relative to underlying base style
/// `base` (`ComputedStyle`), returning a `ComputedStyle`.
///
/// - Input `t` is clamped to `[0, 1]` first (so any overshoot in an `Animation`
///   easing curve is clamped at this boundary, unlike transitions which pass
///   unclamped overshoot to `interpolate_computed`).
/// - Each candidate frame style is `apply_patch(base, patch)` (frame `Style`
///   patches apply independently over `base`, so missing properties use `base`
///   values at every keyframe).
/// - Finds the closest frame at or before `t` and the closest frame at or
///   after `t` (ties in offset resolve to the later entry in `frames`). At an
///   exact frame offset (both brackets equal) returns that frame's patched
///   `ComputedStyle`; between two distinct offsets `a_off < b_off` interpolates
///   linearly with local fraction `(t - a_off) / (b_off - a_off)` through
///   `interpolate_computed` (`Animation`'s `easing` was already applied to `t`,
///   so interpolation between keyframes is linear in eased progress).
/// - Missing `0%` (`0.0`) and/or `100%` (`1.0`) frames fall back to `base` as
///   implicit endpoint frames at offsets `0.0` and `1.0`: before the first
///   explicit frame (when its offset `> 0`) it interpolates from `base`, and
///   after the last explicit frame (when its offset `< 1`) it interpolates
///   back toward `base` rather than holding the last frame. An explicit frame
///   at `0.0` or `1.0` overrides the implicit endpoint at that offset. An
///   empty `frames` list returns `base`.
pub fn Keyframes::sample(
  self : Keyframes,
  t : Double,
  base : ComputedStyle
) -> ComputedStyle {
  let p = clamp01(t)
  let mut a_off = 0.0
  let mut a_cs = base
  let mut b_off = 1.0
  let mut b_cs = base
  let mut has_a = false
  let mut has_b = false
  for i = 0; i < self.frames.length(); i = i + 1 {
    let (off, st) = self.frames[i]
    if off <= p && (!has_a || off >= a_off) {
      a_off = off
      a_cs = apply_patch(base, st)
      has_a = true
    }
    if off >= p && (!has_b || off <= b_off) {
      b_off = off
      b_cs = apply_patch(base, st)
      has_b = true
    }
  }
  if a_off >= b_off {
    a_cs
  } else {
    let local_t = (p - a_off) / (b_off - a_off)
    interpolate_computed(a_cs, b_cs, local_t)
  }
}

// ---- Animation --------------------------------------------------------------

///|
/// A keyframe animation declaration combining a `Keyframes` track with timing,
/// iteration, direction and fill settings. Driven by the runtime's virtual
/// clock (deterministic under `Session::tick`), never by wall time directly.
///
/// Attach to elements with `Style::animation(anim)` (appends to the `Style`'s
/// `animation` array; `Style::keyframes(kf, duration_ms)` appends
/// `Animation::new(kf, duration_ms)`), or set the whole array via `Style` merge
/// (`Style::merge` replaces `animation` right-biased with `other`'s array).
///
/// Runtime lifecycle and composition:
/// - All `Animation` entries present on an element's resolved
///   `ComputedStyle.animation` share one start timestamp (`start_ms`); elapsed
///   time passed to `is_active`/`progress_at`/`sample_style` is
///   `now_ms - start_ms` (milliseconds since the group started, before
///   subtracting per-animation `delay_ms`).
/// - The clock restarts from `0` whenever the resolved `Array[Animation]`
///   value changes structurally (`==` inequality on any field, including
///   `name`, `iterations`, `fill_mode`); it does not restart on ordinary
///   unrelated re-renders, and finished animations remain tracked so `Forwards`
///   fill holds without restarting.
/// - When multiple animations are listed on one element, the FIRST animation
///   in declaration order whose `sample_style` returns `Some` at `elapsed_ms`
///   supplies the entire `ComputedStyle` for that frame (later animations do
///   not blend per property; they are skipped once an earlier one yields `Some`,
///   though they still contribute to whether any animation is active). When
///   an animation yields `Some(cs)`, `cs` becomes the node's override computed
///   style for that frame (overriding transition overrides on that node);
///   when all yield `None`, the normal base/transition style applies.
#derive(Eq)
pub(all) struct Animation {
  /// Keyframe track (`Keyframes`) sampled at eased progress via
  /// `Keyframes::sample` (which clamps progress `t` to `[0, 1]`).
  keyframes : Keyframes
  /// Duration of ONE iteration in milliseconds (`Int`, not total across all
  /// iterations; total finite active time is `duration_ms * iterations`).
  /// When `duration_ms <= 0` no active interval exists: once past any delay,
  /// `progress_at` returns only `fill_end` (`Forwards`/`Both`) or `None`.
  duration_ms : Int
  /// Timing curve (`Easing`, default `Easing::Ease` in `Animation::new`)
  /// sampled ONCE PER ITERATION at direction-adjusted iteration fraction
  /// (`easing.sample(dir_frac)`), not across the whole multi-cycle timeline.
  /// Note `Keyframes::sample` clamps eased progress to `[0, 1]`.
  easing : Easing
  /// Start delay in milliseconds (`Int`, default `0`) before iteration 0
  /// begins. Positive values postpone iteration 0 (`local_ms = elapsed_ms -
  /// delay_ms < 0` during the delay, when `Backwards`/`Both` fill applies).
  /// Negative values advance playback as if it started `-delay_ms` ms earlier
  /// (`local_ms` starts positive) and also shorten `is_active` total window.
  delay_ms : Int
  /// Number of iterations (`Double`, default `1.0`):
  /// - `n < 0.0` (e.g. `-1.0`) means infinite looping (`is_active` always `true`).
  /// - `n == 1.0` plays once; `n == 0.0` produces no active playback
  ///   (`progress_at` returns `None` once `local_ms >= 0`).
  /// - Fractional values such as `2.5` play 2 full cycles plus half of a 3rd
  ///   (`frac = 0.5` of iteration index 2); values in `0..1` play one partial
  ///   cycle.
  iterations : Double
  /// Per-iteration playback direction (`AnimDirection`, default
  /// `AnimDirection::Normal`); applied to each iteration's linear fraction
  /// before sampling `easing`. See `AnimDirection` for alternation parity.
  direction : AnimDirection
  /// Values produced outside active playback (`FillMode`, default
  /// `FillMode::None` -- write `FillMode::None` explicitly to distinguish from
  /// `Option`'s `None`). Controls `Backwards`/`Both` pre-delay start state and
  /// `Forwards`/`Both` post-end final state. See `FillMode`.
  fill_mode : FillMode
}

///|
/// Creates an `Animation` of `keyframes` lasting `duration_ms` milliseconds
/// per iteration.
///
/// Parameters (only `keyframes` and `duration_ms` are positional; pass optional
/// arguments by label as `label=value`):
/// - `keyframes : Keyframes` -- keyframe track to sample.
/// - `duration_ms : Int` -- duration of one iteration in milliseconds.
/// - `easing? : Easing` -- per-iteration easing curve, defaults to `Easing::Ease`.
/// - `delay_ms? : Int` -- start delay in milliseconds, defaults to `0` (negative
///   starts partway in).
/// - `iterations? : Double` -- iteration count, defaults to `1.0`; any value
///   `< 0.0` (such as `-1.0`) means infinite looping; fractional values play a
///   partial last cycle; `0.0` plays no active interval.
/// - `direction? : AnimDirection` -- playback direction, defaults to
///   `AnimDirection::Normal`.
/// - `fill_mode? : FillMode` -- outside-interval fill behavior, defaults to
///   `FillMode::None`.
///
/// Example:
/// ```mbt nocheck
/// let pulse = Keyframes::new("pulse", [
///   (0.0, Style::new().opacity(1.0)),
///   (0.5, Style::new().opacity(0.3)),
///   (1.0, Style::new().opacity(1.0)),
/// ])
/// let anim = Animation::new(
///   pulse,
///   600,
///   easing=Easing::EaseInOut,
///   delay_ms=50,
///   iterations=-1.0,
///   direction=AnimDirection::Alternate,
///   fill_mode=FillMode::Both,
/// )
/// let s = Style::new().animation(anim)
/// let _ = s
/// ```
pub fn Animation::new(
  keyframes : Keyframes,
  duration_ms : Int,
  easing? : Easing,
  delay_ms? : Int,
  iterations? : Double,
  direction? : AnimDirection,
  fill_mode? : FillMode
) -> Animation {
  {
    keyframes,
    duration_ms,
    easing: easing.unwrap_or(Ease),
    delay_ms: delay_ms.unwrap_or(0),
    iterations: iterations.unwrap_or(1.0),
    direction: direction.unwrap_or(Normal),
    fill_mode: fill_mode.unwrap_or(None),
  }
}

///|
/// Returns a new `Animation` copy with `easing` set to `e` (`Easing`, the
/// per-iteration timing curve) and all other fields unchanged; `self` is not
/// modified. On a mounted element, changing an attached animation's fields
/// changes the `ComputedStyle.animation` value and restarts playback.
pub fn Animation::with_easing(self : Animation, e : Easing) -> Animation {
  { ..self, easing: e }
}

///|
/// Returns a new `Animation` copy with start delay `delay_ms` set to `ms`
/// milliseconds (`Int`) and all other fields unchanged; `self` is not
/// modified. `ms = 0` removes the delay; negative `ms` shifts playback forward
/// in time (`local_ms = elapsed_ms - ms` increases by `-ms`).
pub fn Animation::with_delay(self : Animation, ms : Int) -> Animation {
  { ..self, delay_ms: ms }
}

///|
/// Returns a new `Animation` copy with `iterations` set to `n` (`Double`) and
/// all other fields unchanged; `self` is not modified. Negative `n` (e.g.
/// `-1.0`) means infinite looping; `n < 1.0` but `> 0.0` plays a partial first
/// cycle; fractional `n` plays a partial final cycle; `n = 0.0` plays no active
/// interval.
pub fn Animation::with_iterations(self : Animation, n : Double) -> Animation {
  { ..self, iterations: n }
}

///|
/// Returns a new `Animation` copy with playback `direction` set to `d`
/// (`AnimDirection`: `Normal`, `Reverse`, `Alternate` or `AlternateReverse`)
/// and all other fields unchanged; `self` is not modified. Direction is
/// applied per iteration before `easing` sampling.
pub fn Animation::with_direction(self : Animation, d : AnimDirection) -> Animation {
  { ..self, direction: d }
}

///|
/// Returns a new `Animation` copy with `fill_mode` set to `m` (`FillMode`:
/// `None`, `Forwards`, `Backwards` or `Both`; use `FillMode::Forwards` etc. to
/// qualify) and all other fields unchanged; `self` is not modified. Controls
/// what `progress_at`/`sample_style` return during positive `delay_ms` and
/// after all iterations finish.
pub fn Animation::with_fill(self : Animation, m : FillMode) -> Animation {
  { ..self, fill_mode: m }
}

///|
fn anim_iter_progress(
  direction : AnimDirection,
  iter_index : Int,
  frac : Double
) -> Double {
  match direction {
    Normal => frac
    Reverse => 1.0 - frac
    Alternate =>
      if iter_index % 2 == 0 {
        frac
      } else {
        1.0 - frac
      }
    AlternateReverse =>
      if iter_index % 2 == 0 {
        1.0 - frac
      } else {
        frac
      }
  }
}

///|
/// Whether the animation has not yet finished at `elapsed_ms` (`Double` --
/// milliseconds since animation start on the shared animation clock, BEFORE
/// subtracting `delay_ms`).
///
/// - Returns `true` unconditionally when `iterations < 0.0` (negative iteration
///   count = infinite loop, never finishes).
/// - Otherwise returns `elapsed_ms < delay_ms + duration_ms * iterations`
///   (`Double` arithmetic).
///
/// Note this measures "still inside the scheduled delay-plus-playback window",
/// not "currently producing active keyframe progress": it returns `true`
/// during a positive `delay_ms` wait (and for negative `elapsed_ms` while
/// `elapsed_ms < total`), even when `progress_at` returns `None` under
/// `FillMode::None`. Also with `iterations == 0.0` and positive `delay_ms` it
/// returns `true` while `elapsed_ms < delay_ms` even though `progress_at`
/// returns `None`. Prefer `progress_at`/`sample_style` to know whether a style
/// value is produced at a given time.
pub fn Animation::is_active(self : Animation, elapsed_ms : Double) -> Bool {
  if self.iterations < 0.0 {
    return true
  }
  let total = self.delay_ms.to_double() +
    self.duration_ms.to_double() * self.iterations
  elapsed_ms < total
}

///|
/// Eased keyframe progress at `elapsed_ms` (`Double` -- milliseconds since
/// animation start, BEFORE subtracting `delay_ms`), or `None` when the
/// animation produces no override value at that time.
///
/// Let `local_ms = elapsed_ms - delay_ms`. Return value is `Some(p)` where
/// `p` is eased progress along the keyframe track (pass to `Keyframes::sample`
/// to get a `ComputedStyle`):
/// - Pre-delay (`local_ms < 0.0`): `FillMode::Backwards` and `FillMode::Both`
///   return `Some(easing.sample(start_p))` where `start_p` is `0.0` for
///   `Normal`/`Alternate` and `1.0` for `Reverse`/`AlternateReverse`;
///   `FillMode::None` and `FillMode::Forwards` return `None`.
/// - `iterations == 0.0` (once `local_ms >= 0`): returns `None`.
/// - Active interval (`duration_ms > 0` and `local_ms / duration_ms <
///   iterations` for finite `iterations`): returns `Some(easing.sample(dir_frac))`
///   for current 0-based iteration index `idx` and linear fraction `frac` in
///   `[0, 1)` mapped by `direction` (`dir_frac = frac` or `1.0 - frac`).
/// - Past end (`iterations >= 0` and `local_ms / duration_ms >= iterations`)
///   or degenerate `duration_ms <= 0`: returns the end fill -- `Some(end_p)` for
///   `Forwards`/`Both` (`end_p` is `easing.sample` of the final iteration's
///   direction-adjusted end fraction, computed from the integer part of
///   `iterations` (`last_idx = iterations.to_int() - 1` for exact integers,
///   else `iterations.to_int()`) and its final fraction `frac` (`1.0` for exact
///   integers, else the fractional remainder); for negative infinite
///   `iterations` with `duration_ms <= 0`, `end_p` is `1.0`), and `None` for
///   `FillMode::None`/`Backwards`.
///
/// Range of `p`: usually in `[0, 1]` (since `Easing::sample` clamps its input),
/// but an overshooting `CubicBezier` (`y1`/`y2` outside `0..1`) can make `p`
/// `< 0.0` or `> 1.0`. `Keyframes::sample` subsequently clamps `p` back into
/// `[0, 1]`. Prefer `sample_style` unless you need raw progress.
pub fn Animation::progress_at(self : Animation, elapsed_ms : Double) -> Double? {
  let local_ms = elapsed_ms - self.delay_ms.to_double()
  let start_p = anim_iter_progress(self.direction, 0, 0.0)
  if local_ms < 0.0 {
    return match self.fill_mode {
      Backwards | Both => Some(self.easing.sample(start_p))
      _ => None
    }
  }
  if self.iterations == 0.0 {
    return None
  }
  let dur = self.duration_ms.to_double()
  let end_progress = fn() -> Double {
    if self.iterations < 0.0 {
      return 1.0
    }
    let fl = self.iterations.to_int().to_double()
    let exact = fl == self.iterations
    let last_idx = if exact {
      self.iterations.to_int() - 1
    } else {
      self.iterations.to_int()
    }
    let frac = if exact {
      1.0
    } else {
      self.iterations - self.iterations.to_int().to_double()
    }
    self.easing.sample(anim_iter_progress(self.direction, last_idx, frac))
  }
  let fill_end = match self.fill_mode {
    Forwards | Both => Some(end_progress())
    _ => None
  }
  if dur <= 0.0 {
    return fill_end
  }
  let it_d = local_ms / dur
  if self.iterations >= 0.0 && it_d >= self.iterations {
    return fill_end
  }
  let idx = it_d.to_int()
  let frac = it_d - idx.to_double()
  let p = anim_iter_progress(self.direction, idx, frac)
  Some(self.easing.sample(p))
}

///|
/// Samples the animation's `ComputedStyle` at `elapsed_ms` (`Double` --
/// milliseconds since animation start on the shared animation clock, before
/// subtracting `delay_ms`) against underlying base style `base`
/// (`ComputedStyle`, e.g. obtained from `resolve(style)`).
///
/// Equivalent to:
/// - `progress_at(elapsed_ms)` -> `Some(t)`: returns `Some(self.keyframes.sample(t, base))`,
///   sampling keyframe `Style` patches applied over `base` at keyframe
///   progress `t` (clamped to `[0, 1]` by `Keyframes::sample`).
/// - `progress_at(elapsed_ms)` -> `None`: returns `None` (caller should apply
///   its normal `base` computed style -- e.g. when `fill_mode` is `FillMode::None`
///   during positive `delay_ms` or after completion, or `iterations == 0.0`).
///
/// Pure function of `(self, elapsed_ms, base)`; does not read clocks or mutate
/// state, so tests can call it directly with synthetic `elapsed_ms` values.
///
/// Example:
/// ```mbt nocheck
/// let kf = Keyframes::new("rise", [
///   (0.0, Style::new().opacity(0.0)),
///   (1.0, Style::new().opacity(1.0)),
/// ])
/// let a = Animation::new(kf, 200, easing=Easing::Linear, fill_mode=FillMode::Forwards)
/// let base = resolve(Style::new().opacity(0.5))
/// let before = a.sample_style(-10.0, base)
/// let mid = a.sample_style(100.0, base)
/// let after = a.sample_style(500.0, base)
/// let _ = (before, mid, after)
/// ```
pub fn Animation::sample_style(
  self : Animation,
  elapsed_ms : Double,
  base : ComputedStyle
) -> ComputedStyle? {
  match self.progress_at(elapsed_ms) {
    Some(t) => Some(self.keyframes.sample(t, base))
    None => None
  }
}
