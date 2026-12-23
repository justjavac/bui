// Animations for `@style`: easing curves, cubic-bezier solving, transitions,
// keyframes and computed-style interpolation. Pure MoonBit, driven by the
// virtual clock in the runtime (deterministic tests).

///|
/// Easing curve (CSS timing function).
#derive(Eq)
pub(all) enum Easing {
  /// Constant linear rate (`y = x`).
  Linear
  /// CSS default ease `cubic-bezier(0.25, 0.1, 0.25, 1.0)` .
  Ease
  /// CSS ease-in `cubic-bezier(0.42, 0.0, 1.0, 1.0)` (starts slow, accelerates).
  EaseIn
  /// CSS ease-out `cubic-bezier(0.0, 0.0, 0.58, 1.0)` (starts fast, decelerates).
  EaseOut
  /// CSS ease-in-out `cubic-bezier(0.42, 0.0, 0.58, 1.0)` (slow at both ends).
  EaseInOut
  /// `CubicBezier(x1, y1, x2, y2)` custom timing curve with control points
  /// `(x1, y1)` , `(x2, y2)` .
  CubicBezier(Double, Double, Double, Double)
  /// `Steps(n)` jumps in `n` discrete steps: `floor(t * n) / n` for `t < 1` ,
  /// `1.0` at `t >= 1` (`n <= 0` jumps at `t = 1` ).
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
/// Evaluates the easing curve at normalized time `t` (clamped to `[0, 1]`).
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
/// Animation playback direction.
#derive(Eq)
pub(all) enum AnimDirection {
  /// Each iteration plays forward from progress `0` to `1` .
  Normal
  /// Each iteration plays backward from progress `1` to `0` .
  Reverse
  /// Alternates direction: forward on even iterations (0, 2, ...), backward on
  /// odd ones.
  Alternate
  /// Alternates direction starting backward on iteration 0 (backward on even,
  /// forward on odd).
  AlternateReverse
}

///|
/// What value an animation holds outside its active interval.
#derive(Eq)
pub(all) enum FillMode {
  /// No effect before `delay_ms` elapses or after all iterations complete.
  None
  /// Retains the final eased end progress after all iterations complete.
  Forwards
  /// Applies the start keyframe progress (eased) during the `delay_ms` period
  /// before start.
  Backwards
  /// Applies `Backwards` fill during the delay and `Forwards` fill after
  /// completion.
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
/// Samples a paint at normalized position `t` (for gradients: piecewise linear
/// interpolation between sorted stops; solid paints return their colour).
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
/// Interpolates two resolved computed styles at `t` (normally in `[0, 1]`, but
/// easing curves with overshoot may pass values outside `[0, 1]`). Numeric and
/// transform fields extrapolate linearly for CSS overshoot; colours stay within
/// channel bounds; discrete fields switch at `t >= 0.5` (CSS discrete animation).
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
/// One CSS transition declaration: `property` (`"all"` or a known property
/// name such as `"opacity"`/`"color"`/`"background-color"`/`"width"`),
/// `duration_ms`, `easing` and `delay_ms`.
#derive(Eq)
pub(all) struct Transition {
  /// CSS property name to animate (e.g. `"opacity"` , `"width"` , `"transform"`
  /// ), `"all"` / `transition_all` for all animatable properties; comma-separated
  /// lists are supported by the runtime.
  property : String
  /// Transition duration in milliseconds (must be `> 0` to trigger a transition).
  duration_ms : Int
  /// Easing curve applied to transition progress (`Ease` default in
  /// `Transition::new` ).
  easing : Easing
  /// Delay in milliseconds before the transition starts (default `0` ).
  delay_ms : Int
}

///|
/// The wildcard transition property (matches every animatable field).
pub let transition_all : String = "all"

///|
/// Creates a `Transition` for CSS property `property` over `duration_ms`
/// milliseconds. Optional `easing` defaults to `Easing::Ease` and `delay_ms`
/// defaults to `0` ms.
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
/// Transition for every animatable property.
pub fn Transition::every(duration_ms : Int, easing? : Easing, delay_ms? : Int) -> Transition {
  Transition::new("all", duration_ms, easing?=easing, delay_ms?=delay_ms)
}

///|
/// Returns a copy with timing curve `easing` set to `e` .
pub fn Transition::with_easing(self : Transition, e : Easing) -> Transition {
  { ..self, easing: e }
}

///|
/// Returns a copy with start delay `delay_ms` set to `ms` milliseconds.
pub fn Transition::with_delay(self : Transition, ms : Int) -> Transition {
  { ..self, delay_ms: ms }
}

// ---- Keyframes --------------------------------------------------------------

///|
/// A named keyframe list: `(offset, style patch)` pairs with offsets in
/// `[0, 1]` (sorted on construction).
#derive(Eq)
pub(all) struct Keyframes {
  /// Name identifying this keyframe definition.
  name : String
  /// Sorted `(offset, Style)` keyframe pairs with `offset` clamped to `[0, 1]`
  /// (patches apply over `base` ).
  frames : Array[(Double, Style)]
}

///|
/// Creates a named `Keyframes` list from `(offset, patch)` pairs, clamping each
/// `offset` to `[0, 1]` and sorting frames by ascending offset. Offsets are
/// fractions of progress (`0.0` = 0%, `1.0` = 100%).
///
/// ```mbt nocheck
/// let fade = Keyframes::new("fade", [
///   (0.0, Style::new().opacity(0.0)),
///   (1.0, Style::new().opacity(1.0)),
/// ])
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
/// Samples the keyframes at progress `t` relative to `base` (used for
/// properties missing from individual frames). Missing 0% / 100% frames fall
/// back to `base`.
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
/// A keyframe animation declaration.
#derive(Eq)
pub(all) struct Animation {
  /// Keyframe track sampled at eased progress.
  keyframes : Keyframes
  /// Duration of one iteration in milliseconds.
  duration_ms : Int
  /// Easing curve sampled per iteration progress (default `Ease` ).
  easing : Easing
  /// Start delay in milliseconds before iteration 0 begins (default `0` ).
  delay_ms : Int
  /// Number of iterations (`1.0` default; `< 0.0` means infinite; fractional
  /// plays partial last cycle).
  iterations : Double
  /// Playback direction per iteration (`Normal` default).
  direction : AnimDirection
  /// Values held before start / after end (`None` default).
  fill_mode : FillMode
}

///|
/// Creates an animation of `keyframes` lasting `duration_ms`. `iterations`
/// below zero means infinite.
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
/// Returns a copy with per-iteration `easing` curve set to `e` .
pub fn Animation::with_easing(self : Animation, e : Easing) -> Animation {
  { ..self, easing: e }
}

///|
/// Returns a copy with start delay `delay_ms` set to `ms` milliseconds.
pub fn Animation::with_delay(self : Animation, ms : Int) -> Animation {
  { ..self, delay_ms: ms }
}

///|
/// Returns a copy with `iterations` set to `n` (negative `n` , e.g. `-1.0` ,
/// means infinite looping).
pub fn Animation::with_iterations(self : Animation, n : Double) -> Animation {
  { ..self, iterations: n }
}

///|
/// Returns a copy with playback `direction` set to `d` .
pub fn Animation::with_direction(self : Animation, d : AnimDirection) -> Animation {
  { ..self, direction: d }
}

///|
/// Returns a copy with `fill_mode` set to `m` (controls values outside active
/// playback).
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
/// Whether the animation is still running (before its end including delay and
/// all iterations); infinite iterations (`iterations < 0`) never finish.
pub fn Animation::is_active(self : Animation, elapsed_ms : Double) -> Bool {
  if self.iterations < 0.0 {
    return true
  }
  let total = self.delay_ms.to_double() +
    self.duration_ms.to_double() * self.iterations
  elapsed_ms < total
}

///|
/// Eased progress in `[0, 1]` at `elapsed_ms`, or `None` when the animation has
/// no effect at that time (fill mode `None` outside its active interval, or
/// zero iterations).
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
/// Samples the animation at `elapsed_ms` against `base`.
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
