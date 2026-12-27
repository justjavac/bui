// Shared interpolation curves (mirrors upstream `bui_demos::ease`).

///|
/// Linear interpolation (and extrapolation) between `a` and `b` by factor `t`.
///
/// Computes `a + (b - a) * t`. `t` is not clamped to `0..1`: `t = 0.0` gives `a`,
/// `t = 1.0` gives `a + (b - a)` (equal to `b` for ordinary magnitudes), `t` in
/// `0.0..1.0` interpolates between `a` and `b`, and `t` outside `0..1` extrapolates
/// beyond the endpoints (`lerp(0.0, 10.0, 1.5) == 15.0`,
/// `lerp(10.0, 0.0, -0.5) == 15.0`). The output range is therefore guaranteed to
/// lie between `a` and `b` only when `0.0 <= t <= 1.0` and `a`, `b` are finite.
/// Use `progress` or `clamp01` on the factor first if clamping is desired.
///
/// Example:
/// ```mbt nocheck
/// let mid = lerp(10.0, 20.0, 0.5)
/// let extra = lerp(10.0, 20.0, 2.0)
/// let p = progress(5.0, 0.0, 10.0)
/// let outside = progress(25.0, 0.0, 10.0)
/// let c = clamp01(-0.25)
/// let f = fract(-1.25)
/// // mid = 15.0, extra = 30.0 (extrapolated), p = 0.5, outside = 1.0
/// // c = 0.0, f = 0.75
/// ignore((mid, extra))
/// ignore((p, outside))
/// ignore((c, f))
/// ```
pub fn lerp(a : Double, b : Double, t : Double) -> Double {
  a + (b - a) * t
}

///|
/// Clamped `0.0..1.0` progress of `u` through the window from `a` to `b`.
///
/// When `b != a`, computes `((u - a) / (b - a)).clamp(min=0.0, max=1.0)`: `u = a`
/// maps to `0.0`, `u = b` maps to `1.0`, and values outside the window clamp to
/// `0.0` or `1.0`. Reversed windows (`b < a`) also work: `progress(5.0, 10.0, 0.0)`
/// is `0.5`, `u >= a` maps to `0.0` and `u <= b` maps to `1.0`.
///
/// When `b == a` (zero-width window), avoids division by zero and acts as a step
/// at `b`: returns `1.0` if `u >= b` and `0.0` if `u < b`. (`NaN` input `u` with
/// `b != a` passes through `clamp` comparisons and returns `NaN`.)
pub fn progress(u : Double, a : Double, b : Double) -> Double {
  if b == a {
    if u >= b {
      1.0
    } else {
      0.0
    }
  } else {
    ((u - a) / (b - a)).clamp(min=0.0, max=1.0)
  }
}

///|
/// Clamps `v` to the range `0.0..1.0`.
///
/// Returns `0.0` for `v < 0.0`, `1.0` for `v > 1.0` and `v` unchanged for
/// `0.0 <= v <= 1.0` (so `clamp01(0.0) == 0.0` and `clamp01(1.0) == 1.0`). Built on
/// `Double::clamp` comparisons, so `NaN` is returned unchanged as `NaN`.
pub fn clamp01(v : Double) -> Double {
  v.clamp(min=0.0, max=1.0)
}

///|
/// Returns the fractional part `x - floor(x)`.
///
/// For finite `x` the result is always in `0.0 <= result < 1.0` and is never
/// negative, even for negative `x` (unlike C `fmod`): `fract(2.75) == 0.75`,
/// `fract(-1.25) == 0.75` and `fract(-2.0) == 0.0`. Commonly used with irrational
/// strides for deterministic pseudo-random phases (for example
/// `fract(k * 0.618034 + phase)`).
pub fn fract(x : Double) -> Double {
  x - @math.floor(x)
}

///|
/// Cubic ease-in curve `t * t * t` (labelled `power2.in` in upstream demo comments).
///
/// Slow start with zero slope at `t = 0.0`, accelerating towards `t = 1.0`.
/// `t` is not clamped: for `t` in `0.0..1.0` the output stays in `0.0..1.0` with
/// `ease_in(0.0) == 0.0`, `ease_in(0.5) == 0.125` and `ease_in(1.0) == 1.0`.
/// Outside `0..1` it extrapolates cubically (`ease_in(2.0) == 8.0`,
/// `ease_in(-1.0) == -1.0`).
pub fn ease_in(t : Double) -> Double {
  t * t * t
}

///|
/// Cubic ease-out curve `1.0 - (1.0 - t)^3` (labelled `power2.out` in upstream
/// demo comments).
///
/// Fast start with slope `3.0` at `t = 0.0`, decelerating to zero slope at
/// `t = 1.0`. `t` is not clamped: for `t` in `0.0..1.0` the output stays in
/// `0.0..1.0` with `ease_out(0.0) == 0.0`, `ease_out(0.5) == 0.875` and
/// `ease_out(1.0) == 1.0`. Outside `0..1` it extrapolates along the cubic
/// (`ease_out(2.0) == 2.0`, `ease_out(-1.0) == -7.0`).
pub fn ease_out(t : Double) -> Double {
  let u = 1.0 - t
  1.0 - u * u * u
}

///|
/// Cubic ease-in-out S-curve: `4.0 * t^3` for `t < 0.5`, and
/// `1.0 - (2.0 - 2.0 * t)^3 / 2.0` for `t >= 0.5`.
///
/// `t` is not clamped. For `t` in `0.0..1.0` the output stays in `0.0..1.0`, is
/// symmetric around the midpoint and satisfies `ease_in_out(0.0) == 0.0`,
/// `ease_in_out(0.25) == 0.0625`, `ease_in_out(0.5) == 0.5` and
/// `ease_in_out(1.0) == 1.0`. Both branches meet continuously at `t = 0.5` with
/// slope `3.0` and zero slope at `t = 0.0` and `t = 1.0`. Outside `0..1` each
/// branch extrapolates (`ease_in_out(-1.0) == -4.0`, `ease_in_out(2.0) == 5.0`).
///
/// Example:
/// ```mbt nocheck
/// let t0 = ease_in_out(0.0)
/// let tmid = ease_in_out(0.5)
/// let t1 = ease_in_out(1.0)
/// let ei = ease_in(0.5)
/// let eo = ease_out(0.5)
/// let ex = expo_out(0.5)
/// let ss = smoothstep(0.0, 10.0, 2.5)
/// let fol = approach(0.0, 10.0, 1.0, 0.5)
/// // t0 = 0.0, tmid = 0.5, t1 = 1.0
/// // ei = 0.125, eo = 0.875, ex = 0.96875, ss = 0.15625
/// // fol = 10.0 - 10.0 * exp(-0.5), approximately 3.9346934
/// ignore((t0, tmid, t1))
/// ignore((ei, eo, ex))
/// ignore((ss, fol))
/// ```
pub fn ease_in_out(t : Double) -> Double {
  if t < 0.5 {
    4.0 * t * t * t
  } else {
    let u = -2.0 * t + 2.0
    1.0 - u * u * u / 2.0
  }
}

///|
/// Exponential ease-out `1.0 - 2.0^(-10.0 * t)` (GSAP `expo.out` shape).
///
/// Top-saturated, bottom-unclamped: for `t >= 1.0` it returns exactly `1.0`
/// (so `expo_out(1.0) == 1.0` and `expo_out(5.0) == 1.0`), while for `t < 1.0` it
/// returns `1.0 - pow(2.0, -10.0 * t)`. Consequently `expo_out(0.0) == 0.0` and
/// `expo_out(0.1) == 0.5`, but negative `t` is not clamped to `0.0` and returns
/// negative values (`expo_out(-0.5) == -31.0`). Because the branch snaps to `1.0`
/// at `t = 1.0` while the formula approaches `1.0 - 2^-10 = 0.9990234375` just
/// below `1.0`, there is a small intentional jump of `1/1024` (`0.0009765625`)
/// at `t = 1.0`. For `t` in `0.0..1.0` the output lies in `0.0..1.0`.
pub fn expo_out(t : Double) -> Double {
  if t >= 1.0 {
    1.0
  } else {
    1.0 - @math.pow(2.0, -10.0 * t)
  }
}

///|
/// Frame-rate independent exponential follow from `from` towards `to` at rate `k`
/// (inverse seconds, `1/s`) over elapsed time `dt` (seconds, `s`).
///
/// Computes `to + (from - to) * exp(-k * dt)`, which is equivalent to linear
/// interpolation by the factor `1.0 - exp(-k * dt)` (not `k * dt`). For `k >= 0.0`
/// and `dt >= 0.0` it moves monotonically towards `to` without overshooting and
/// never leaves the interval between `from` and `to`: `dt = 0.0` or `k = 0.0`
/// returns `from` (for ordinary magnitudes), and larger `dt` approaches `to`
/// asymptotically, retaining a fraction `exp(-k * dt)` of the remaining distance
/// (so after `dt = ln(2) / k` half the distance remains). Splitting `dt` into
/// substeps composes to the same result as one step of the total `dt` (up to
/// floating-point rounding), which is why per-frame `dt` changes do not alter the
/// trajectory. Inputs are not clamped: negative `k` or `dt` moves away from `to`.
pub fn approach(from : Double, to : Double, k : Double, dt : Double) -> Double {
  to + (from - to) * @math.exp(-k * dt)
}

///|
/// Hermite smoothstep S-curve between edges `e0` and `e1` at input `x`.
///
/// Note the parameter order: lower/upper edges `e0`, `e1` first and the input
/// `x` last. Computes `t = progress(x, e0, e1)` (clamped to `0.0..1.0`) and
/// returns `t * t * (3.0 - 2.0 * t)`. The result is always in `0.0..1.0` even
/// for out-of-range `x`, with zero slope at both ends and slope `1.5` at the
/// midpoint. For `e0 < e1`, `x <= e0` returns `0.0` and `x >= e1` returns `1.0`;
/// for reversed edges `e1 < e0`, `x >= e0` returns `0.0` and `x <= e1` returns
/// `1.0`; for `e0 == e1`, `x < e0` returns `0.0` and `x >= e0` returns `1.0`.
/// Examples: `smoothstep(0.0, 10.0, 2.5) == 0.15625` and
/// `smoothstep(0.0, 1.0, 0.5) == 0.5`.
pub fn smoothstep(e0 : Double, e1 : Double, x : Double) -> Double {
  let t = progress(x, e0, e1)
  t * t * (3.0 - 2.0 * t)
}
