// Shared interpolation curves (mirrors upstream `bui_demos::ease`).

///|
/// Linear interpolation from `a` to `b` by `t`.
pub fn lerp(a : Double, b : Double, t : Double) -> Double {
  a + (b - a) * t
}

///|
/// Clamped `0..1` progress of `u` through the window `a..b`.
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
/// Clamps to `0..1`.
pub fn clamp01(v : Double) -> Double {
  v.clamp(min=0.0, max=1.0)
}

///|
/// Fractional part (`x - floor(x)`).
pub fn fract(x : Double) -> Double {
  x - @math.floor(x)
}

///|
/// Cubic ease-in (GSAP `power2.in`).
pub fn ease_in(t : Double) -> Double {
  t * t * t
}

///|
/// Cubic ease-out (GSAP `power2.out`).
pub fn ease_out(t : Double) -> Double {
  let u = 1.0 - t
  1.0 - u * u * u
}

///|
/// Cubic ease-in-out.
pub fn ease_in_out(t : Double) -> Double {
  if t < 0.5 {
    4.0 * t * t * t
  } else {
    let u = -2.0 * t + 2.0
    1.0 - u * u * u / 2.0
  }
}

///|
/// Exponential ease-out (GSAP `expo.out`).
pub fn expo_out(t : Double) -> Double {
  if t >= 1.0 {
    1.0
  } else {
    1.0 - @math.pow(2.0, -10.0 * t)
  }
}

///|
/// Frame-rate independent exponential follow of rate `k` (1/s) over `dt` s.
pub fn approach(from : Double, to : Double, k : Double, dt : Double) -> Double {
  to + (from - to) * @math.exp(-k * dt)
}

///|
/// Smoothstep (`0..1` S-curve between `e0` and `e1`).
pub fn smoothstep(e0 : Double, e1 : Double, x : Double) -> Double {
  let t = progress(x, e0, e1)
  t * t * (3.0 - 2.0 * t)
}
