// Animation engine (C: BUI_anim.h — ease_* 6, spring_* 5, inertia_default,
// anim_prop/prop_name/parse_value, tween, timeline_* 5, stagger,
// motion_* 27, anim_* 17). Time is in seconds unless a name says otherwise.

// ---- easing ----------------------------------------------------------------

///|
/// A GSAP/Motion easing curve value (mirrors C `BKEase`), evaluated by `Ease::eval`
/// and stored in `MotionVars.ease` or `Track.eases`. This is a plain MoonBit value
/// struct: copying it copies the fields and there is no handle to free. `table`
/// values that reference the global ease pool borrow pool entries owned by C, so
/// pooled curves (`BK_EASE_TABLE`, `BK_EASE_EXPO_SCALE`) revert to linear after
/// `anim_exit()` invalidates the pool.
///
/// Units: `kind`, `mode`, `table` are integer ids/counts; `p0..p3` are dimensionless
/// curve parameters (bezier coordinates, exponents, period in normalized units).
pub(all) struct Ease {
  /// Base curve id (`@bui.BK_EASE_*`: `BK_EASE_LINEAR` = 0 through
  /// `BK_EASE_ANTICIPATE` = 13). Selects the formula evaluated by `Ease::eval`.
  kind : Int
  /// Direction mode (`@bui.BK_EASE_*`): `BK_EASE_IN` (0), `BK_EASE_OUT` (1),
  /// `BK_EASE_IN_OUT` (2) or `BK_EASE_AS_IS` (3). Applied only to the base "in"
  /// families (`POWER`, `SINE`, `EXPO`, `CIRC`, `BACK`, `ELASTIC`, `BOUNCE`);
  /// `LINEAR`, `BEZIER`, `STEPS`, `TABLE`, `SLOW`, `EXPO_SCALE` and `ANTICIPATE`
  /// are used as given and ignore `mode`.
  mode : Int
  /// Ease-pool table index (`1..65535`) for `BK_EASE_TABLE` (curves from
  /// `Ease::points`, `Ease::path`, CSS `linear()`, `wiggle`, `rough`,
  /// `customBounce`) and `BK_EASE_EXPO_SCALE` (stores the inner ease there).
  /// `0` means none. For `BK_EASE_BEZIER` this optionally caches a lookup-table
  /// index (`0` = solve directly). Do not invent pool indices by hand.
  table : Int
  /// Curve parameter 0, meaning set by `kind`: `POWER` exponent (`2` quad ..
  /// `5` quint), `BACK` overshoot (`1.70158` default), `ELASTIC` amplitude
  /// (default `1.0`), `BEZIER` `x1`, `STEPS` step count, `SLOW` linear ratio
  /// (`0.7` default), `EXPO_SCALE` start scale `a` (`> 0`). `0.0` for others.
  p0 : Double
  /// Curve parameter 1: `ELASTIC` period (`0.3` default, `0.45` for `.inOut`
  /// parsed names), `BEZIER` `y1`, `STEPS` jump mode (`@bui.BK_STEPS_END` = 0,
  /// `BK_STEPS_START` = 1, `BK_STEPS_NONE` = 2, `BK_STEPS_BOTH` = 3), `SLOW`
  /// power (`0.7` default), `EXPO_SCALE` end scale `b` (`> 0`, distinct from `a`).
  p1 : Double
  /// Curve parameter 2: `BEZIER` `x2` or `SLOW` yoyo flag (`0.0` off, non-zero
  /// on; `0.0` default). Unused by other kinds.
  p2 : Double
  /// Curve parameter 3: `BEZIER` `y2`. For `BK_EASE_TABLE` and
  /// `BK_EASE_EXPO_SCALE` the engine stores its internal pool generation tag in
  /// `p3` (written by `Ease::points`/`path`/`parse`); preserve it so the pooled
  /// table is recognized.
  p3 : Double
}

///|
/// Returns the identity easing curve (`kind = @bui.BK_EASE_LINEAR`, `mode = 0`,
/// `table = 0`, `p0..p3 = 0`): `eval(t)` is `t` for every `t` (including values
/// outside `0..1`). Pure MoonBit value, also returned by `Ease::new()` with no
/// arguments and used as `Ease::parse`'s fallback by callers that unwrap `None`.
pub fn Ease::linear() -> Ease {
  { kind: @bui.BK_EASE_LINEAR, mode: 0, table: 0, p0: 0.0, p1: 0.0, p2: 0.0, p3: 0.0 }
}

///|
/// Builds an `Ease` value directly from its fields without calling C or
/// validating/registering pool tables. `kind` defaults to
/// `@bui.BK_EASE_LINEAR`, `mode` to `0` (`@bui.BK_EASE_IN` — note named curves
/// from `Ease::parse` default to `.out` instead), `table` to `0` and
/// `p0..p3` to `0.0`. Use `Ease::parse`, `Ease::bezier`, `Ease::points` or
/// `Ease::path` to obtain valid pooled table indices and parameters.
pub fn Ease::new(
  kind? : Int,
  mode? : Int,
  table? : Int,
  p0? : Double,
  p1? : Double,
  p2? : Double,
  p3? : Double
) -> Ease {
  {
    kind: kind.unwrap_or(@bui.BK_EASE_LINEAR),
    mode: mode.unwrap_or(0),
    table: table.unwrap_or(0),
    p0: p0.unwrap_or(0.0),
    p1: p1.unwrap_or(0.0),
    p2: p2.unwrap_or(0.0),
    p3: p3.unwrap_or(0.0),
  }
}

///|
fn ease_to_bui(e : Ease) -> @bui.Ease {
  let b = @bui.Ease::new()
  b.set_kind(e.kind)
  b.set_mode(e.mode)
  b.set_table(e.table)
  b.set_p(0, Float::from_double(e.p0))
  b.set_p(1, Float::from_double(e.p1))
  b.set_p(2, Float::from_double(e.p2))
  b.set_p(3, Float::from_double(e.p3))
  b
}

///|
fn ease_of_bui(b : @bui.Ease) -> Ease {
  {
    kind: b.get_kind(),
    mode: b.get_mode(),
    table: b.get_table(),
    p0: b.get_p(0).to_double(),
    p1: b.get_p(1).to_double(),
    p2: b.get_p(2).to_double(),
    p3: b.get_p(3).to_double(),
  }
}

///|
/// Parses an easing name into an `Ease` (`Some`), or returns `None` when the
/// engine does not recognize it. Matching is case-insensitive (names registered
/// with `Ease::register` are checked first by exact case-insensitive string
/// match, then built-ins with spaces stripped; leading spaces skipped). Bare
/// Penner family names without a suffix default to `.out` (e.g. `"power2"` is
/// `power2.out`); use `.in` / `.out` / `.inOut` (or `.easeIn` etc.) for others.
///
/// Supported families and spellings:
/// - GSAP: `"none"`, `"linear"` (plain, no args), `"power0"`..`"power4"`,
///   `"quad"`, `"cubic"`, `"quart"`, `"quint"`, `"strong"`, `"sine"`, `"expo"`,
///   `"circ"`, `"back(overshoot)"` (default overshoot `1.70158`), `"bounce"`,
///   `"elastic(amplitude, period)"` (defaults `1` and `0.3`, or `0.45` for
///   `.inOut`), with `.in`/`.out`/`.inOut`, old `.easeOut`/`.config(...)` forms
///   and run-together names (`"quadin"`, `"sineinout"`); EasePack `"steps(n)"`,
///   `"slow(ratio, power, yoyo)"` (defaults `0.7, 0.7, 0`), `"expoScale(start,
///   end, innerEaseName)"` (defaults `1, 2, linear`), `"wiggle(n, type)"` (type
///   `"easeInOut"`, `"anticipate"`, `"uniform"`, `"random"` or default),
///   `"rough({...})"`, `"customBounce(strength)"`.
/// - Motion: `"linear"`, `"easeIn"`, `"easeOut"`, `"easeInOut"`,
///   `"circIn"`/`"circOut"`/`"circInOut"`, `"backIn"`/`"backOut"`/`"backInOut"`,
///   `"anticipate"`.
/// - CSS: `"ease"`, `"ease-in"`, `"ease-out"`, `"ease-in-out"`, `"step-start"`,
///   `"step-end"`, `"steps(n, jump-start|jump-end|jump-none|jump-both|start|end)"`
///   (default jump-end), `"cubic-bezier(x1, y1, x2, y2)"` (exactly 4 args),
///   `"linear(0, 0.25 75%, 1)"` (2..64 stops, optional `%` input positions).
/// - Blender: `"constant"`, `"bezier"`, plus the family names above with
///   `.in`/`.out`/`.inOut`.
/// - Names previously registered with `Ease::register` (shadow built-ins).
///
/// Returns `None` for an unknown or malformed name, `"cubic-bezier"` with
/// other than 4 arguments, `"linear()"` with fewer than 2 stops, a pooled
/// table curve when the ease pool is full (`65535` tables), or when built
/// without the `anim` feature (`anim_available()` is `false`). In C a failed
/// parse writes a linear ease into `r_ease` and returns `0`; this MoonBit
/// wrapper maps that `0` to `None` (use `.unwrap_or(Ease::linear())` if you
/// want an explicit linear fallback). Same parsed curve spellings reuse pool
/// table entries by content.
///
/// Example:
/// ```mbt nocheck
/// let ease = Ease::parse("power2.inOut").unwrap_or(Ease::linear())
/// let kind = ease.kind
/// let mode = ease.mode
/// let half = ease.eval(0.5)
/// let custom = Ease::bezier(0.25, 0.1, 0.25, 1.0)
/// let registered = Ease::register("doc-app-smooth", custom)
/// let found = Ease::parse("doc-app-smooth")
/// ignore((kind, mode, half, registered, found))
/// ```
///
/// C: `int BK_ease_parse(const char * name, BKEase * r_ease)`
pub fn Ease::parse(name : String) -> Ease? {
  let b = @bui.Ease::new()
  if @bui.ease_parse(name, b) != 0 {
    Some(ease_of_bui(b))
  } else {
    None
  }
}

///|
/// Evaluates the easing curve at normalized progress `t` (dimensionless
/// `Double`, normally `0.0..1.0`) and returns the eased progress value. Pure,
/// allocation-free C call (values computed in C `float` and widened to
/// `Double`; bezier uses a cached 256-step lookup table when `table` matches,
/// with error around `1e-5`). No motion, node or window required.
///
/// Behavior outside `0..1` depends on `kind`: `POWER`, `SINE`, `EXPO`, `CIRC`,
/// `BACK`, `ELASTIC`, `BOUNCE` clamp `t <= 0` to `0.0` and `t >= 1` to `1.0`;
/// `LINEAR` and `BEZIER` return `t` itself outside `(0, 1)`; `TABLE` clamps
/// input to the first/last point's `x` and returns those points' `y`; `STEPS`
/// returns `0.0` for `t <= 0` (and NaN) and `1.0` for `t >= 1`; `SLOW` clamps
/// `t` to `0..1`. Overshooting curves (`BACK`, `ELASTIC`, `BEZIER` with `y`
/// outside `0..1`, custom points) can return values below `0` or above `1`
/// inside the interval. When `anim_available()` is `false`, C returns `t`
/// unchanged for every curve.
///
/// C: `float BK_ease_eval(const BKEase * e, float t)`
pub fn Ease::eval(self : Ease, t : Double) -> Double {
  @bui.ease_eval(ease_to_bui(self), Float::from_double(t)).to_double()
}

///|
/// Builds a CSS `cubic-bezier(x1, y1, x2, y2)` easing (`kind = BK_EASE_BEZIER`,
/// `mode = BK_EASE_AS_IS`), equivalent to `Ease::parse("cubic-bezier(...)")`.
///
/// Parameters are dimensionless coordinates of the two control points between
/// `(0, 0)` and `(1, 1)`: `x1` and `x2` are clamped to `0.0..1.0` (non-finite
/// becomes `0.0`) so `x` stays monotonic; `y1` and `y2` are unclamped (allowing
/// overshoot) with non-finite becoming `0.0`. Never returns `None` (works even
/// without the `anim` feature, returning a linear `BKEase` in `anim_off` builds
/// — check `anim_available()` if cross-build consistency matters). `table`
/// caches a shared lookup-table index for the curve; `eval` verifies `p0..p3`
/// against the cache and solves directly if `anim_exit()` cleared the cache.
///
/// C: `BKEase BK_ease_bezier(float x1, float y1, float x2, float y2)`
pub fn Ease::bezier(x1 : Double, y1 : Double, x2 : Double, y2 : Double) -> Ease {
  ease_of_bui(
    @bui.ease_bezier(
      Float::from_double(x1),
      Float::from_double(y1),
      Float::from_double(x2),
      Float::from_double(y2),
    ),
  )
}

///|
/// Builds a piecewise-linear easing curve through `(x, y)` points (a sampled
/// table curve, `kind = BK_EASE_TABLE`, `mode = BK_EASE_AS_IS`), returning
/// `Some(ease)` or `None` on failure.
///
/// `points` are dimensionless `(x, y)` pairs: at least 2 points required. `x`
/// values are made non-decreasing by C (any `x[i]` below `x[i-1]` is raised to
/// `x[i-1]` rather than rejected) and are not forced to span `0..1`; at eval
/// time input `t` is clamped to `[first_x, last_x]` and interpolated linearly
/// between adjacent points, so pass `(0.0, 0.0)` .. `(1.0, 1.0)` endpoints for
/// a standard `0..1` progress curve. `y` values are not clamped (overshoot
/// allowed). All coordinates must be finite. Points are stored in the global
/// ease pool (`BK_EASE_POOL_MAX` = `65535` tables max); identical point sets
/// share one pool table (`table` field is non-zero and `p3` holds the pool
/// generation). After `anim_exit()` the pool entry is gone and `eval` falls
/// back to returning `t`.
///
/// Returns `None` for fewer than 2 points, any NaN or infinite coordinate, a
/// full ease pool, or a build without the `anim` feature.
///
/// C: `int BK_ease_points(const float (*xy)[2], int n, BKEase * r_ease)`
pub fn Ease::points(points : Array[(Double, Double)]) -> Ease? {
  let n = points.length()
  if n < 2 {
    return None
  }
  let xy : FixedArray[Float] = FixedArray::make(n * 2, 0.0)
  for i = 0; i < n; i = i + 1 {
    let (x, y) = points[i]
    xy[i * 2] = Float::from_double(x)
    xy[i * 2 + 1] = Float::from_double(y)
  }
  let b = @bui.Ease::new()
  if @bui.ease_points(xy, n, b) != 0 {
    Some(ease_of_bui(b))
  } else {
    None
  }
}

///|
/// Builds a GSAP CustomEase-style curve from an SVG path string (`Some`), or
/// `None` when the path yields fewer than 2 points, its table cannot be pooled
/// (pool full at `65535`), or the `anim` feature is disabled.
///
/// `svg_path` supports `M`/`m` (move), `L`/`l` (line) and `C`/`c` (cubic bezier)
/// commands, absolute or relative, with numbers separated by spaces, commas,
/// newlines or tabs (other command letters are not cubic/line commands in the
/// C parser — stick to `M`/`L`/`C`). Each cubic segment is sampled at 32 steps
/// (stored in a fixed buffer capped at `4096` points in C). Both axes are then
/// linearly normalized from the first point to the last point into `0..1`
/// (`x0 -> 0, x_last -> 1` and `y0 -> 0, y_last -> 1` independently; degenerate
/// spans keep scale `1`). The result is a `BK_EASE_TABLE` ease in the shared
/// pool (`mode = BK_EASE_AS_IS`, `table != 0`), valid until `anim_exit()` clears
/// the pool. Example path: `"M0,0 C0.2,0.8 0.4,1 1,1"` (use
/// `.unwrap_or(Ease::linear())` if handling `None` fallback is fine).
///
/// C: `int BK_ease_path(const char * svg_path, BKEase * r_ease)`
pub fn Ease::path(svg_path : String) -> Ease? {
  let b = @bui.Ease::new()
  if @bui.ease_path(svg_path, b) != 0 {
    Some(ease_of_bui(b))
  } else {
    None
  }
}

///|
/// Registers `ease` under `name` in the process-global ease registry so
/// `Ease::parse(name)` returns it later (`gsap.registerEase` /
/// `CustomEase.create` equivalent). Returns `true` on success (`1` from C),
/// or `false` when built without the `anim` feature (`anim_off` stub returns
/// `0`); safe MoonBit `name` and `ease` values always pass C's non-NULL check.
///
/// Names match case-insensitively and exact full-string (checked by
/// `Ease::parse` before built-in parsing, so a registered name can shadow a
/// built-in name such as `"bounce"`). Registering an already-registered name
/// (case-insensitively equal) overwrites its curve in place and returns
/// `true`. Registration stores a copy of the `Ease` fields; `Ease` itself is
/// still a value with nothing to free. Registrations are freed and forgotten
/// by `anim_exit()` and otherwise live until process exit. If `ease` is a
/// pooled `BK_EASE_TABLE` curve, `anim_exit()` also invalidates that pool
/// table so the registered copy evaluates as linear afterwards.
///
/// C: `int BK_ease_register(const char * name, const BKEase * e)`
pub fn Ease::register(name : String, ease : Ease) -> Bool {
  @bui.ease_register(name, ease_to_bui(ease)) != 0
}

// ---- springs and inertia ---------------------------------------------------

///|
/// Parameters of a physical damped harmonic spring (mirrors C `BKSpring`,
/// Motion's spring model) solved in closed form: position and velocity at any
/// time are analytic formulas (under-, critically or over-damped), so seeking
/// to any time is exact and needs no frame stepping. Plain MoonBit value
/// struct: copy freely, nothing to free. Use with `Spring::eval`,
/// `spring_settle` or `MotionVars` with `kind = MotionKind::Spring`.
///
/// Damping ratio is `damping / (2 * sqrt(stiffness * mass))`: `< 1` oscillates
/// (underdamped), `= 1` critically damped, `> 1` overdamped. At evaluation,
/// non-positive `mass` falls back to `1.0`, `stiffness` has a floor of `1e-6`,
/// and `damping` has a floor of `0.0`. When a spring drives a color track
/// (`n != 1`) inside a tween, the engine runs the spring on `0..1` progress
/// and interpolates RGBA with it (initial velocity forced to `0` for colors).
pub(all) struct Spring {
  /// Spring stiffness `k` (force per unit displacement; default `100.0`).
  /// Higher is snappier/faster. Values `<= 0` use the tiny floor `1e-6` in
  /// `eval`/`spring_settle`.
  stiffness : Double
  /// Damping coefficient `c` (default `10.0`). Lower values bounce more,
  /// higher values resist motion; values `< 0` are treated as `0.0` (no
  /// damping) by the solver.
  damping : Double
  /// Mass `m` of the moving body (default `1.0`). Must be `> 0` for the
  /// physical formula; `mass <= 0` is replaced by `1.0` in `eval` and
  /// `spring_settle` (and `spring_duration` also maps `<= 0` to `1.0`).
  mass : Double
  /// Initial velocity at `t = 0` in value-units per second (default `0.0`,
  /// signed along the value axis). When a spring tween takes over another
  /// motion with `overwrite != BK_OVERWRITE_NONE` and this is `0.0`, C hands
  /// off the previous motion's velocity automatically.
  velocity : Double
  /// Position rest threshold in value units: settled when displacement from
  /// `to` stays within this. `<= 0` (default `0.0`) selects Motion's
  /// distance-based default: `0.005` when `|to - from| < 5`, else `0.5`.
  rest_delta : Double
  /// Velocity rest threshold in units per second: settled when speed stays
  /// within this. `<= 0` (default `0.0`) selects Motion's distance-based
  /// default: `0.01` when `|to - from| < 5`, else `2.0`.
  rest_speed : Double
}

///|
/// Builds a `Spring` with Motion's defaults (`stiffness = 100.0`,
/// `damping = 10.0`, `mass = 1.0`, `velocity = 0.0`, `rest_delta = 0.0`,
/// `rest_speed = 0.0` — the zero rest thresholds mean auto thresholds based on
/// travel distance), overriding any supplied fields.
///
/// Pure MoonBit struct construction: does not call C and works identically
/// with or without the `anim` feature (`spring_default()` instead reads C's
/// `BK_spring_default`). All time units elsewhere in spring APIs are seconds;
/// `velocity` is units per second. Value struct, no handle to release.
pub fn Spring::new(
  stiffness? : Double,
  damping? : Double,
  mass? : Double,
  velocity? : Double,
  rest_delta? : Double,
  rest_speed? : Double
) -> Spring {
  {
    stiffness: stiffness.unwrap_or(100.0),
    damping: damping.unwrap_or(10.0),
    mass: mass.unwrap_or(1.0),
    velocity: velocity.unwrap_or(0.0),
    rest_delta: rest_delta.unwrap_or(0.0),
    rest_speed: rest_speed.unwrap_or(0.0),
  }
}

///|
fn spring_to_bui(s : Spring) -> @bui.Spring {
  let b = @bui.Spring::new()
  b.set_stiffness(Float::from_double(s.stiffness))
  b.set_damping(Float::from_double(s.damping))
  b.set_mass(Float::from_double(s.mass))
  b.set_velocity(Float::from_double(s.velocity))
  b.set_rest_delta(Float::from_double(s.rest_delta))
  b.set_rest_speed(Float::from_double(s.rest_speed))
  b
}

///|
fn spring_of_bui(b : @bui.Spring) -> Spring {
  {
    stiffness: b.get_stiffness().to_double(),
    damping: b.get_damping().to_double(),
    mass: b.get_mass().to_double(),
    velocity: b.get_velocity().to_double(),
    rest_delta: b.get_rest_delta().to_double(),
    rest_speed: b.get_rest_speed().to_double(),
  }
}

///|
/// Returns Motion's default spring from C (`BK_spring_default`): `stiffness =
/// 100.0`, `damping = 10.0`, `mass = 1.0`, `velocity = 0.0` (units per second),
/// `rest_delta = 0.0` and `rest_speed = 0.0` (auto rest thresholds).
///
/// In a build without the `anim` feature (`anim_available()` false), C's stub
/// returns an all-zero `BKSpring` instead; use `Spring::new()` for defaults
/// that do not depend on the feature. Pure value struct, no cleanup needed.
///
/// C: `BKSpring BK_spring_default(void)`
pub fn spring_default() -> Spring {
  spring_of_bui(@bui.spring_default())
}

///|
/// Builds a `Spring` from Motion's newer `(bounce, visualDuration)` form
/// (`BK_spring_bounce`): how bouncy it is and its approximate visual duration.
///
/// Units and clamping: `bounce` is dimensionless (`0.0` = no bounce,
/// critically damped; `1.0` = maximum bounciness) and `visual_duration` is in
/// seconds (`>= 0.01` after clamping; values `< 0.01` are treated as `0.01` s).
/// Formula: angular root `r = 2 * pi / (max(0.01, visual_duration) * 1.2)`;
/// `stiffness = r * r`; `damping = 2 * clamp(1 - bounce, 0.05, 1.0) *
/// sqrt(stiffness)`. Thus `bounce <= 0` gives damping ratio `1.0` (no
/// overshoot) and `bounce >= 0.95` gives the minimum ratio `0.05`. Returned
/// `mass` is `1.0`, `velocity` is `0.0` (units/s), and rest thresholds are `0.0`
/// (auto). Pass to `MotionVars::new(kind=MotionKind::Spring, spring=...)` to
/// drive a tween; a `visual_duration` is not a fixed `MotionVars.duration`
/// (spring motion length comes from `spring_settle`). In `anim_off` builds
/// returns an all-zero `BKSpring`.
///
/// C: `BKSpring BK_spring_bounce(float bounce, float visual_duration)`
pub fn spring_bounce(bounce : Double, visual_duration : Double) -> Spring {
  spring_of_bui(
    @bui.spring_bounce(Float::from_double(bounce), Float::from_double(visual_duration)),
  )
}

///|
/// Builds a `Spring` from Motion's older `(duration, bounce)` form
/// (`BK_spring_duration`): finds the stiffness and damping whose envelope
/// decays to `0.001` at `duration` seconds with the given bounce.
///
/// Units and defaults: `duration` is in seconds and clamped to `0.01..10.0`;
/// `bounce` is dimensionless (`0` none .. `1` max, damping ratio
/// `clamp(1 - bounce, 0.05, 1.0)`); optional `velocity` is initial velocity in
/// units per second (default `0.0`); optional `mass` defaults to `1.0` (values
/// `<= 0` replaced by `1.0`). Uses 12 Newton iterations from frequency
/// `5 / duration` to solve the damped envelope decay; if it fails to converge
/// to a finite positive frequency, keeps default `stiffness = 100`,
/// `damping = 10`. Returns `rest_delta = 0`, `rest_speed = 0` (auto) and
/// `mass`/`velocity` as given. In `anim_off` builds returns an all-zero spring.
///
/// C: `BKSpring BK_spring_duration(float duration, float bounce, float velocity, float mass)`
pub fn spring_duration(
  duration : Double,
  bounce : Double,
  velocity? : Double,
  mass? : Double
) -> Spring {
  spring_of_bui(
    @bui.spring_duration(
      Float::from_double(duration),
      Float::from_double(bounce),
      Float::from_double(velocity.unwrap_or(0.0)),
      Float::from_double(mass.unwrap_or(1.0)),
    ),
  )
}

///|
/// Evaluates this spring in closed form `t` seconds after starting at `from`
/// and moving toward `to`, returning `(position, velocity)` as a
/// `(Double, Double)` pair.
///
/// Units: `from` and `to` are animated values in target units (e.g. pixels or
/// scalar `0..1`), `t` is elapsed time in seconds (normally `>= 0.0`; the
/// formula evaluates `t < 0` by backwards extrapolation without clamping),
/// returned position is in target units and velocity in value-units per
/// second (signed along the value axis, starting at `self.velocity` at
/// `t = 0`). At `t = 0` position is `from` (subject to `Float` precision).
/// Degenerate parameters are guarded (`mass <= 0` -> `1.0`, `stiffness` floor
/// `1e-6`, `damping` floor `0.0`). In builds without `anim`, C's stub returns
/// `(to, 0.0)`. Pure function: no side effects and no clock dependency.
///
/// Example:
/// ```mbt nocheck
/// let s = Spring::new(stiffness=170.0, damping=20.0, mass=1.0)
/// let settle_s = spring_settle(s, 0.0, 100.0)
/// let (pos_mid, vel_mid) = s.eval(0.0, 100.0, settle_s * 0.5)
/// let bouncy = spring_bounce(0.4, 0.6)
/// let tuned = spring_duration(0.5, 0.2)
/// let svars = MotionVars::new(kind=MotionKind::Spring, spring=s)
/// ignore((pos_mid, vel_mid, bouncy.stiffness, tuned.damping, svars.kind))
/// ```
///
/// C: `void BK_spring_eval(const BKSpring * s, float from, float to, double t, float * r_pos, float * r_vel)`
pub fn Spring::eval(
  self : Spring,
  from : Double,
  to : Double,
  t : Double
) -> (Double, Double) {
  let pos : FixedArray[Float] = [0.0]
  let vel : FixedArray[Float] = [0.0]
  @bui.spring_eval(
    spring_to_bui(self),
    Float::from_double(from),
    Float::from_double(to),
    t,
    pos,
    vel,
  )
  (pos[0].to_double(), vel[0].to_double())
}

///|
/// Computes how long this spring takes to settle from `from` to `to`, in
/// seconds (`Double` in `0.0..20.0`). Free function (`spring_settle(s, ...)`),
/// not a method on `Spring`.
///
/// Settlement means position displacement and velocity stay inside the
/// spring's rest thresholds (`rest_delta` and `rest_speed`, or Motion's
/// distance-based defaults when those fields are `<= 0`). Computed in closed
/// form from the last extremum/threshold crossing (equivalent to Motion's
/// 120 Hz stepping within one step), capped at `20.0` seconds so an
/// undamped/never-decaying spring returns `20.0` rather than infinity.
/// Returns `0.0` when the motion starts and stays within the rest thresholds
/// (including `from == to` with zero velocity), or when any of `s.stiffness`,
/// `s.damping`, `s.mass`, `s.velocity`, `from`, `to` is NaN or infinite (or
/// when `anim` is disabled). Used internally as one iteration's duration for
/// `MotionKind::Spring` tracks in `tween`.
///
/// C: `double BK_spring_settle(const BKSpring * s, float from, float to)`
pub fn spring_settle(s : Spring, from : Double, to : Double) -> Double {
  @bui.spring_settle(spring_to_bui(s), Float::from_double(from), Float::from_double(to))
}

///|
/// Parameters for inertial (fling/deceleration) motion with optional bounds
/// and spring bounce at a bound (mirrors C `BKInertia`, Motion's `inertia`).
/// Plain MoonBit value struct, copied by value, nothing to free.
///
/// Driven by `tween` via `MotionVars` with `kind = MotionKind::Inertia` and
/// `inertia` set to this value (`@kit` has no standalone `Inertia::eval`
/// method). Starting at the track's resolved start value, free decay moves
/// exponentially toward `start + power * velocity` with time constant
/// `time_constant` seconds:
/// `pos(t) = target - amplitude * exp(-t / time_constant)` where
/// `amplitude = power * velocity` and `target = start + amplitude`, with
/// velocity `(amplitude / time_constant) * exp(-t / time_constant)`. If
/// bounds are active (`min <= max`) and `target` lies outside `[min, max]`,
/// decay switches at the crossing time to a spring toward the crossed bound
/// (`bounce_stiffness`, `bounce_damping`, `mass = 1`, `rest_delta`). The
/// motion's duration is computed from decay/bounce settling (ignoring
/// `MotionVars.duration`).
pub(all) struct Inertia {
  /// Initial velocity in units per second (signed along the value axis;
  /// passed to `inertia_default` / default `0.0` in `Inertia::new`). In an
  /// inertia tween, `0.0` lets an overwritten motion's velocity take over.
  velocity : Double
  /// Decay amplitude multiplier (default `0.8`): free-decay amplitude is
  /// `power * velocity` (in value units) and unbounded target is
  /// `start + power * velocity`. Negative `power` flips the decay direction
  /// relative to `velocity`.
  power : Double
  /// Exponential decay time constant in seconds (default `0.325` s). Larger
  /// values glide longer; C clamps it to at least `0.001` seconds in both
  /// settling and position formulas.
  time_constant : Double
  /// Lower bound in value units; bounds are enabled iff `min <= max`. Default
  /// from `inertia_default` is `1.0` (with `max = -1.0`, so `min > max` and
  /// bounds are OFF by default — set both `min` and `max` to enable them).
  min : Double
  /// Upper bound in value units; bounds are enabled iff `min <= max` (default
  /// `-1.0`, paired with `min = 1.0` so default bounds are disabled). Motion
  /// bounces via a spring when hitting a bound rather than clamping hard.
  max : Double
  /// Spring stiffness used for the bounce spring once a bound is crossed
  /// (default `500.0`; same stiffness units as `Spring::stiffness`, with
  /// `mass = 1.0`).
  bounce_stiffness : Double
  /// Spring damping coefficient used for the bounce spring at a bound
  /// (default `10.0`; same damping units as `Spring::damping`).
  bounce_damping : Double
  /// Distance-to-target rest threshold in value units (default `0.5`):
  /// free decay settles once `|amplitude| * exp(-t / time_constant)` is within
  /// `max(1e-4, rest_delta)`, and the bounce spring uses `rest_delta` as its
  /// position rest threshold (with auto speed threshold).
  rest_delta : Double
}

///|
/// Returns Motion's default `Inertia` parameters from C
/// (`BK_inertia_default(velocity)`) with initial `velocity` in units per
/// second: `power = 0.8`, `time_constant = 0.325` s, `min = 1.0` and `max =
/// -1.0` (bounds disabled because `min > max`), `bounce_stiffness = 500.0`,
/// `bounce_damping = 10.0`, `rest_delta = 0.5` (value units).
///
/// Set `min`/`max` via record update or `Inertia::new` to enable bounds. In a
/// build without `anim` (`anim_available()` false) C's stub zeroes every field
/// except `velocity` (`power = 0`, `time_constant = 0`, etc.).
///
/// C: `BKInertia BK_inertia_default(float velocity)`
pub fn inertia_default(velocity : Double) -> Inertia {
  let b = @bui.inertia_default(Float::from_double(velocity))
  {
    velocity: b.get_velocity().to_double(),
    power: b.get_power().to_double(),
    time_constant: b.get_time_constant().to_double(),
    min: b.get_min().to_double(),
    max: b.get_max().to_double(),
    bounce_stiffness: b.get_bounce_stiffness().to_double(),
    bounce_damping: b.get_bounce_damping().to_double(),
    rest_delta: b.get_rest_delta().to_double(),
  }
}

///|
/// Builds an `Inertia` starting from `inertia_default(velocity.unwrap_or(0.0))`
/// (Motion defaults: `power = 0.8`, `time_constant = 0.325` s, bounds disabled,
/// `bounce_stiffness = 500.0`, `bounce_damping = 10.0`, `rest_delta = 0.5`) and
/// overriding each supplied optional field.
///
/// Units: `velocity` in value-units per second, `time_constant` in seconds,
/// `min`/`max`/`rest_delta` in value units; `power` and bounce coefficients are
/// dimensionless/physics coefficients. Bounds stay off unless you pass a pair
/// with `min <= max`. Pass the result to `MotionVars::new(kind =
/// MotionKind::Inertia, inertia=...)` for `tween`.
///
/// Example:
/// ```mbt nocheck
/// let decay = Inertia::new(
///   velocity=1200.0,
///   power=0.8,
///   time_constant=0.325,
///   min=0.0,
///   max=100.0,
/// )
/// let vars = MotionVars::new(kind=MotionKind::Inertia, inertia=decay)
/// let checked = vars.check()
/// ignore(checked)
/// ```
pub fn Inertia::new(
  velocity? : Double,
  power? : Double,
  time_constant? : Double,
  min? : Double,
  max? : Double,
  bounce_stiffness? : Double,
  bounce_damping? : Double,
  rest_delta? : Double
) -> Inertia {
  let d = inertia_default(velocity.unwrap_or(0.0))
  {
    velocity: d.velocity,
    power: power.unwrap_or(d.power),
    time_constant: time_constant.unwrap_or(d.time_constant),
    min: min.unwrap_or(d.min),
    max: max.unwrap_or(d.max),
    bounce_stiffness: bounce_stiffness.unwrap_or(d.bounce_stiffness),
    bounce_damping: bounce_damping.unwrap_or(d.bounce_damping),
    rest_delta: rest_delta.unwrap_or(d.rest_delta),
  }
}

///|
fn inertia_to_bui(i : Inertia) -> @bui.Inertia {
  let b = @bui.Inertia::new()
  b.set_velocity(Float::from_double(i.velocity))
  b.set_power(Float::from_double(i.power))
  b.set_time_constant(Float::from_double(i.time_constant))
  b.set_min(Float::from_double(i.min))
  b.set_max(Float::from_double(i.max))
  b.set_bounce_stiffness(Float::from_double(i.bounce_stiffness))
  b.set_bounce_damping(Float::from_double(i.bounce_damping))
  b.set_rest_delta(Float::from_double(i.rest_delta))
  b
}

// ---- properties and values -------------------------------------------------

///|
/// Returns the interned integer id for a property name (`"value"`, `"color"`,
/// `"scaleX"`, ...), interning new names in the process-global property table.
/// Property ids are plain `Int`s compared by integer equality on every frame.
///
/// Matching and aliases: names are matched case-insensitively with `'-'` and
/// `'_'` removed (first 63 characters), so `"scaleX"`, `"scale-x"`, `"scale_x"`
/// and `"SCALEX"` share one id. Common names have fixed ids (`@bui.BK_PROP_*`,
/// `1..17`: `BK_PROP_X` = 1 ... `BK_PROP_VALUE` = 17, with
/// `@bui.BK_PROP__FIXED` = 18 the first interned custom id). GSAP/Motion
/// aliases map to their canonical property: `"rotation"` -> `rotate`,
/// `"rotationX"` -> `rotateX`, `"rotateZ"`/`"rotationZ"` -> `rotate`,
/// `"translateX"`/`"translateY"`/`"translateZ"` -> `x`/`y`/`z`,
/// `"autoAlpha"`/`"alpha"` -> `opacity`, `"bg"`/`"background"` ->
/// `backgroundColor`, `"textColor"` -> `color`.
///
/// Return value and lifetime: returns a positive id (`>= 1`) for any non-empty
/// string (new custom names are interned with camelCase canonical names and
/// ids `>= 18`) and returns `0` for the empty string `""`. Fixed ids `1..17`
/// are permanent constants; custom interned ids (`>= 18`) and name mappings
/// are process-global and are cleared by `anim_exit()` (so do not persist or
/// reuse custom ids across `anim_exit()`). In `anim_off` builds returns `0`
/// for every name. UI-thread API.
///
/// C: `int BK_anim_prop(const char * name)`
pub fn anim_prop(name : String) -> Int {
  @bui.anim_prop(name)
}

///|
/// Returns the canonical name of an interned property id (`Some(name)`), or
/// `None` when the id has no name (`prop <= 0`, an unassigned custom id
/// `>= @bui.BK_PROP__FIXED`, or when built without `anim` so C returns NULL;
/// empty C strings are also mapped to `None` by this wrapper).
///
/// For fixed ids `1..17` returns the fixed camelCase spelling (`"x"`,
/// `"scaleX"`, `"backgroundColor"`, `"value"`, ...); for custom ids returns
/// the camelCase name interned by `anim_prop` (hyphens/underscores turned into
/// capitalization of the following letter). Pure query of the intern table,
/// no allocation owned by caller.
///
/// C: `const char * BK_anim_prop_name(int prop)`
pub fn anim_prop_name(prop : Int) -> String? {
  match @bui.anim_prop_name(prop) {
    Some(n) => if n == "" { None } else { Some(n) }
    None => None
  }
}

///|
/// Structured result of parsing an animated value from text with
/// `anim_parse_value` (returned inside `ParsedValue?`). Plain MoonBit value
/// struct, copied by value, nothing to free.
///
/// A scalar value has `count = 1` (`v0` holds the number, `v1..v3` are `0.0`,
/// `unit` is a `BK_UNIT_*` id) and `rel` is `-1`, `0` or `+1`. A colour value
/// has `count = 4`, `unit = @bui.BK_UNIT_COLOR` (`10`), straight RGBA channels
/// in `0.0..1.0` across `v0..v3` (`v0` red, `v1` green, `v2` blue, `v3` alpha)
/// and `rel = 0` (relative prefixes are not parsed for colours).
pub(all) struct ParsedValue {
  /// Number of parsed numbers stored in `v0..`: `1` for a scalar length/value
  /// or `4` for an RGBA colour. Always `1` or `4` from `anim_parse_value`.
  count : Int
  /// First number: the scalar value for `count == 1` (magnitude without the
  /// `+=` / `-=` sign, e.g. `50.0` for `"-=50"`), or red channel `0.0..1.0`
  /// for a colour.
  v0 : Double
  /// Second number: `0.0` when `count == 1`, or green channel `0.0..1.0` when
  /// `count == 4`.
  v1 : Double
  /// Third number: `0.0` when `count == 1`, or blue channel `0.0..1.0` when
  /// `count == 4`.
  v2 : Double
  /// Fourth number: `0.0` when `count == 1`, or alpha channel `0.0..1.0` when
  /// `count == 4` (`1.0` default when colour syntax omits alpha).
  v3 : Double
  /// Unit id (`@bui.BK_UNIT_*`): `BK_UNIT_NONE` (`0`) for unitless numbers,
  /// `BK_UNIT_PX` (`1`), `BK_UNIT_PERCENT` (`2`), `BK_UNIT_EM` (`3`),
  /// `BK_UNIT_REM` (`4`), `BK_UNIT_VW` (`5`), `BK_UNIT_VH` (`6`),
  /// `BK_UNIT_DEG` (`7`), `BK_UNIT_RAD` (`8`), `BK_UNIT_TURN` (`9`), or
  /// `BK_UNIT_COLOR` (`10`) for colours.
  unit : Int
  /// Relative-mode flag from an optional `"+="` (`+1`) or `"-="` (`-1`)
  /// prefix, or `0` for absolute values and colours. `v0` holds the unsigned
  /// number text after the prefix (`"-=50"` -> `v0 = 50.0, rel = -1`).
  rel : Int
}

///|
/// Parses a scalar length/number or CSS colour from text into `Some(ParsedValue)`,
/// or returns `None` when `text` is not a valid supported value (or `anim` is
/// disabled). Pure parse, no node, motion or window needed.
///
/// Scalar grammar: optional leading spaces, optional `"+="` (`rel = 1`) or
/// `"-="` (`rel = -1`) prefix (`v0` is the parsed magnitude, e.g. `"-=50"` gives
/// `v0 = 50.0, rel = -1`, not `-50`), a finite floating-point number (`strtof`
/// syntax; `"nan"`, `"inf"` and overflow `"1e999"` are rejected -> `None`), then
/// optional spaces and a case-insensitive unit suffix from `px` (`BK_UNIT_PX`),
/// `%` (`BK_UNIT_PERCENT`), `em` (`BK_UNIT_EM`), `rem` (`BK_UNIT_REM`), `vw`
/// (`BK_UNIT_VW`), `vh` (`BK_UNIT_VH`), `deg` (`BK_UNIT_DEG`), `rad` (`BK_UNIT_RAD`),
/// `turn` (`BK_UNIT_TURN`), or no suffix (`BK_UNIT_NONE`). Unrecognized or
/// trailing characters (such as `"12abc"` or `"100px "`) return `None`.
/// Returns `count = 1`, `v1 = v2 = v3 = 0.0`.
///
/// Colour grammar (only when there is no `+=`/`-=` prefix; relative colours
/// return `None`): hex `"#rgb"`, `"#rgba"`, `"#rrggbb"`, `"#rrggbbaa"` (alpha is
/// LAST byte, not first), `"rgb(...)"`/`"rgba(...)"` (0..255 or `%` channels,
/// alpha `0..1` or `%`), `"hsl(...)"`/`"hsla()"` (hue degrees, saturation/lightness
/// `%`), comma- or space-separated with optional `"/ alpha"`, `"transparent"`,
/// or a CSS named colour (case-insensitive). Channels are clamped to
/// `0.0..1.0` into `v0..v3` with `count = 4` and `unit = BK_UNIT_COLOR`.
///
/// Example:
/// ```mbt nocheck
/// match anim_parse_value("+=25%") {
///   Some(v) => {
///     let scalar_ok = v.count == 1 && v.v0 == 25.0 && v.rel == 1
///     let unit_ok = v.unit == @bui.BK_UNIT_PERCENT
///     ignore((scalar_ok, unit_ok))
///   }
///   None => ()
/// }
/// match anim_parse_value("#ff8800cc") {
///   Some(c) => {
///     let color_ok = c.count == 4 && c.unit == @bui.BK_UNIT_COLOR
///     ignore((color_ok, c.v0, c.v3))
///   }
///   None => ()
/// }
/// let slider = Node::new(NodeKind::Slider).unwrap()
/// let value_prop = anim_prop("value")
/// let _ = slider.set_num("value", 10.0)
/// let has_value = anim_node_has(slider, value_prop, n=1)
/// let prop_name = anim_prop_name(value_prop)
/// ignore((has_value, prop_name))
/// let _ = slider.free()
/// ```
///
/// C: `int BK_anim_parse_value(const char * text, float r_value[4], int * r_unit, int * r_rel)`
pub fn anim_parse_value(text : String) -> ParsedValue? {
  let value : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  let unit : FixedArray[Int] = [0]
  let rel : FixedArray[Int] = [0]
  let n = @bui.anim_parse_value(text, value, unit, rel)
  if n <= 0 {
    None
  } else {
    Some({
      count: n,
      v0: value[0].to_double(),
      v1: value[1].to_double(),
      v2: value[2].to_double(),
      v3: value[3].to_double(),
      unit: unit[0],
      rel: rel[0],
    })
  }
}

///|
/// Tests whether a kit `Node` supports property `prop` (an id from `anim_prop`)
/// in the shape given by `n`, returning `Bool`. Use before building a
/// `Track`/`tween` to avoid naming a property the widget does not have.
///
/// How `n` is interpreted: `n == 4` probes a colour property with
/// `BK_get_color` on the mapped key (`"bg"` for `BK_PROP_BACKGROUND_COLOR`,
/// else `anim_prop_name(prop)`), returning `true` for keys `"color"`, `"value"`
/// or `"bg"` (`BK_get_color` returns true for those three on kit nodes). Any
/// other `n` (including default `n = 1`, or `n = 2`/`3`) probes a NUMERIC
/// property by writing back `BK_set_num(node, key, BK_get_num(node, key))` and
/// returns `true` iff `BK_set_num` accepts that key on this node class —
/// numeric widget keys such as `"value"`, `"min"`, `"max"`, `"step"`,
/// `"factor"` (widget-dependent), `true`/`false` flags and region/view keys.
///
/// Returns `false` for `prop <= 0` / unmapped names (`key == NULL`), for
/// unsupported keys on this node (`"opacity"`, `"scaleX"` are not kit node
/// properties), for a `node` with a null underlying handle, or when `anim` is
/// disabled. Note the numeric probe calls `BK_set_num` as a write-back test
/// (value unchanged, but C's setter may mark the node stale for layout);
/// colour probes are read-only. `node` is borrowed (never retained or freed).
///
/// C: `int BK_anim_node_has(BKNode * node, int prop, int n)`
pub fn anim_node_has(node : Node, prop : Int, n? : Int) -> Bool {
  @bui.anim_node_has(node.inner, prop, n.unwrap_or(1)) != 0
}

// ---- motion variables, tracks and stagger ----------------------------------

///|
/// What physics/curve model drives a tween's tracks (`BK_MOTION_*_KIND` in C,
/// integer `0..2` matching `@bui.BK_MOTION_TWEEN_KIND`, `BK_MOTION_SPRING_KIND`,
/// `BK_MOTION_INERTIA_KIND`). Set `MotionVars.kind` to select it; simple value
/// enum.
pub(all) enum MotionKind {
  /// Duration/easing keyframe tween (`0`, `BK_MOTION_TWEEN_KIND`, the default):
  /// interpolates track keyframes over `MotionVars.duration` seconds shaped by
  /// `MotionVars.ease` and per-track `eases`.
  Tween
  /// Closed-form physical spring (`1`, `BK_MOTION_SPRING_KIND`): uses
  /// `MotionVars.spring` from each scalar track's start to end value and
  /// computes iteration duration from `spring_settle` (`duration` option
  /// ignored). Color tracks run the spring on `0..1` and interpolate RGBA.
  Spring
  /// Inertial decay with optional bounds and bounce (`2`,
  /// `BK_MOTION_INERTIA_KIND`): uses `MotionVars.inertia` starting at the
  /// track's start value, decaying with `velocity`/`power`/`time_constant`
  /// (not to the track's last value); computes duration from decay/bounce
  /// settling.
  Inertia
}

///|
/// Converts this `MotionKind` to its C integer `BK_MOTION_*_KIND`: `Tween` ->
/// `0`, `Spring` -> `1`, `Inertia` -> `2` (matches
/// `@bui.BK_MOTION_TWEEN_KIND`/`SPRING_KIND`/`INERTIA_KIND`). Used when passing
/// `MotionVars` to C.
pub fn MotionKind::to_int(self : MotionKind) -> Int {
  match self {
    Tween => 0
    Spring => 1
    Inertia => 2
  }
}

///|
/// Decodes a C `BK_MOTION_*_KIND` integer into `MotionKind`: `1` -> `Spring`,
/// `2` -> `Inertia`, and `0` or any other integer (including negatives) ->
/// `Tween` (safe default fallback). Inverse of `MotionKind::to_int` for the
/// three variants.
pub fn MotionKind::from_int(v : Int) -> MotionKind {
  match v {
    1 => Spring
    2 => Inertia
    _ => Tween
  }
}

///|
/// Configuration options for `tween` or `timeline` (mirrors C `BKMotionVars`
/// minus the C callback pointers, which are passed as `on` to `tween` /
/// `timeline`). Plain MoonBit value struct: build with `MotionVars::new(...)`
/// or `{ ..motion_vars_default(), duration: 1.0 }`, validate/normalize a copy
/// with `MotionVars::check()`, and copy freely (nothing to free).
///
/// All time fields (`duration`, `delay`, `repeat_delay`) are in SECONDS (not
/// milliseconds); `time_scale` is a dimensionless speed multiplier; `kind`
/// selects whether tracks use `Tween` curves, `spring` physics or `inertia`
/// physics. C's `BK_tween`/`BK_timeline` sanitize values on creation
/// (`duration`/`repeat_delay` clamped to `0..1e9`, `delay` to `-1e9..1e9`,
/// `repeat` via `motion_clamp_repeat`, non-finite spring/inertia fields to
/// defaults, `time_scale` `<= 0` or `>= 1e300` or NaN to `1.0`); call `.check()`
/// beforehand when you want `None` on non-finite times instead of clamping.
pub(all) struct MotionVars {
  /// Iteration duration in seconds (default `0.5`), clamped to `0..1e9` s at
  /// creation. Used for `MotionKind::Tween` (and timeline field is ignored
  /// after creation since timelines measure duration from children); ignored
  /// for `Spring`/`Inertia` tracks, which compute duration from physics settle
  /// time. A `0` duration with `delay <= 0` renders its end value immediately
  /// at creation.
  duration : Double
  /// Start delay in seconds relative to the global clock time when the motion
  /// is placed (default `0.0`, clamped to `-1e9..1e9` s). Positive `delay`
  /// delays start until `delay` seconds of global time pass (motion is placed
  /// but `is_active()` is `false` during the wait); negative `delay` starts
  /// playback already partway through the motion (`|delay|` seconds in).
  delay : Double
  /// Extra repeat count AFTER the first play (`0` = play once, default `0`;
  /// `-1` = repeat forever). Total iterations = `repeat + 1` for finite
  /// values. Clamped to `[-1, 1000000]` (`BK_MOTION_MAX_REPEAT`) at creation;
  /// negative integers other than `-1` also become `-1` (forever).
  repeat : Int
  /// Pause in seconds between iterations (default `0.0`, clamped to
  /// `0..1e9` s). During each `repeat_delay` gap the motion holds the previous
  /// iteration's end value (or start value at the end of an odd yoyo cycle)
  /// and does not advance into the next iteration until the gap elapses.
  repeat_delay : Double
  /// When `true` (default `false`), alternates direction on each repeat: odd
  /// iterations (`1`, `3`, ... zero-based repeat index) run backward from
  /// `duration` to `0` so motion ping-pongs. When `false`, each repeat starts
  /// again from the iteration start.
  yoyo : Bool
  /// Per-motion playback speed multiplier (default `1.0`, dimensionless):
  /// local time advances by `delta * time_scale` per parent-time second.
  /// Creation keeps values only in `(0, 1e300)` and replaces `0`, negative,
  /// NaN or `>= 1e300` with `1.0`. Separate from global `anim_set_time_scale`
  /// (effective speed vs wall clock is the product of both).
  time_scale : Double
  /// When `true` (default `false`), the motion is created with its paused flag
  /// set (it is still placed in the global timeline, so `play()`/`resume()`
  /// starts it without re-adding). Paused motions do not make
  /// `anim_active()` true and are not auto-detached on completion.
  paused : Bool
  /// When `true` (default `false`), starts playing in reverse from the end:
  /// placement sets initial local total time to `total_duration()` and
  /// direction flag to reversed (`reversed()` is `true`). `play()` and
  /// `restart()` clear this flag; `resume()` preserves it.
  reversed : Bool
  /// Easing curve applied to `MotionKind::Tween` progress (default
  /// `power1.out` = `BK_EASE_POWER` with `p0 = 2.0`, `mode = BK_EASE_OUT`).
  /// Ignored for `Spring`/`Inertia` tracks and ignored as a timeline ease on
  /// child timelines (timelines render children at their own times).
  ease : Ease
  /// Track evaluation model: `MotionKind::Tween` (default), `Spring` (uses
  /// `spring` field) or `Inertia` (uses `inertia` field).
  kind : MotionKind
  /// Spring physics parameters used when `kind` is `MotionKind::Spring`
  /// (default `spring_default()` values `100/10/1`). Non-finite fields are
  /// replaced with `spring_default()` values (velocity NaN -> `0`) when a
  /// tween is created.
  spring : Spring
  /// Inertia decay/bounds parameters used when `kind` is
  /// `MotionKind::Inertia` (default `inertia_default(0.0)`, whose `min > max`
  /// disables bounds). Non-finite fields are replaced with default inertia
  /// values when a tween is created.
  inertia : Inertia
  /// Overlap/takeover policy on shared target properties
  /// (`@bui.BK_OVERWRITE_*`): `BK_OVERWRITE_NONE` (`0`) never interrupts other
  /// motions; `BK_OVERWRITE_AUTO` (`1`, default) and `BK_OVERWRITE_ALL` (`2`)
  /// are equivalent in current C (`overwrite != NONE`): when this tween's
  /// tracks resolve (at creation for physics/`immediate`, otherwise on first
  /// render with time > 0), matching tracks of other motions on the same
  /// target+property are killed, their `BK_EV_MOTION_INTERRUPT` event fires
  /// if subscribed, and their velocity is handed to a zero-velocity
  /// spring/inertia track.
  overwrite : Int
  /// When `true` (default `false`), renders at once upon creation (before the
  /// next clock tick), resolving keyframe `current`/`rel` values immediately
  /// like GSAP `immediateRender` / `from` / `set`. Also triggered implicitly
  /// when `duration == 0` and `delay <= 0`.
  immediate : Bool
  /// Bitmask of motion events delivered to `on` (`@bui.BK_EV_MOTION_*`):
  /// `START` (`1`), `UPDATE` (`2`), `COMPLETE` (`4`), `REPEAT` (`8`),
  /// `REVERSE_COMPLETE` (`16`), `INTERRUPT` (`32`); combine with bitwise
  /// `|`. Default field value `0`: `tween` and `timeline` treat `events == 0`
  /// together with a non-`None` `on` as `63` (all six events); with `on` as
  /// `None` the mask is unused. `on` receives one event constant at a time.
  events : Int
}

///|
fn vars_of_bui(v : @bui.MotionVars) -> MotionVars {
  {
    duration: v.get_duration(),
    delay: v.get_delay(),
    repeat: v.get_repeat(),
    repeat_delay: v.get_repeat_delay(),
    yoyo: v.get_yoyo() != 0,
    time_scale: v.get_time_scale(),
    paused: v.get_paused() != 0,
    reversed: v.get_reversed() != 0,
    ease: ease_of_bui(v.get_ease()),
    kind: MotionKind::from_int(v.get_kind()),
    spring: spring_of_bui(v.get_spring()),
    inertia: {
      let b = v.get_inertia()
      {
        velocity: b.get_velocity().to_double(),
        power: b.get_power().to_double(),
        time_constant: b.get_time_constant().to_double(),
        min: b.get_min().to_double(),
        max: b.get_max().to_double(),
        bounce_stiffness: b.get_bounce_stiffness().to_double(),
        bounce_damping: b.get_bounce_damping().to_double(),
        rest_delta: b.get_rest_delta().to_double(),
      }
    },
    overwrite: v.get_overwrite(),
    immediate: v.get_immediate() != 0,
    events: v.get_events(),
  }
}

///|
fn vars_to_bui(self : MotionVars) -> @bui.MotionVars {
  let b = @bui.MotionVars::new()
  b.set_duration(self.duration)
  b.set_delay(self.delay)
  b.set_repeat(self.repeat)
  b.set_repeat_delay(self.repeat_delay)
  b.set_yoyo(if self.yoyo { 1 } else { 0 })
  b.set_time_scale(self.time_scale)
  b.set_paused(if self.paused { 1 } else { 0 })
  b.set_reversed(if self.reversed { 1 } else { 0 })
  b.set_ease(ease_to_bui(self.ease))
  b.set_kind(self.kind.to_int())
  b.set_spring(spring_to_bui(self.spring))
  b.set_inertia(inertia_to_bui(self.inertia))
  b.set_overwrite(self.overwrite)
  b.set_immediate(if self.immediate { 1 } else { 0 })
  b.set_events(self.events)
  b
}

///|
/// Returns the engine's default `MotionVars` from C (`BK_motion_vars_default`):
/// `duration = 0.5` s, `delay = 0.0`, `repeat = 0`, `repeat_delay = 0.0` s,
/// `yoyo = false`, `time_scale = 1.0`, `paused = false`, `reversed = false`,
/// `ease = power1.out` (`BK_EASE_POWER` exponent `2.0`, `mode = BK_EASE_OUT`),
/// `kind = MotionKind::Tween`, `spring = spring_default()`, `inertia =
/// inertia_default(0.0)` (bounds off), `overwrite = BK_OVERWRITE_AUTO` (`1`),
/// `immediate = false`, `events = 0`.
///
/// Pure value struct, no handles owned. In a build without `anim` C's stub
/// returns a zero-initialized struct (`duration = 0.0`, linear ease, zeroed
/// spring/inertia fields, `overwrite = 0`). Values are unvalidated until used
/// by `tween`/`timeline` or passed through `MotionVars::check()`.
///
/// C: `BKMotionVars BK_motion_vars_default(void)`
pub fn motion_vars_default() -> MotionVars {
  vars_of_bui(@bui.motion_vars_default())
}

///|
/// Builds a `MotionVars` value starting from `motion_vars_default()` and
/// overriding each supplied optional argument (`duration`, `delay`,
/// `repeat_delay` in seconds; `velocity` inside `spring`/`inertia` in units per
/// second; `time_scale` dimensionless).
///
/// Pure MoonBit record construction on top of one `motion_vars_default()` call:
/// arguments are NOT range-clamped or checked for NaN here — `tween`/`timeline`
/// sanitize them at creation, and `MotionVars::check()` returns a normalized
/// copy or `None` for non-finite times. Copy or modify fields freely with
/// `{ ..vars, duration: 1.0 }` since `MotionVars` is a value struct with no
/// C ownership.
pub fn MotionVars::new(
  duration? : Double,
  delay? : Double,
  repeat? : Int,
  repeat_delay? : Double,
  yoyo? : Bool,
  time_scale? : Double,
  paused? : Bool,
  reversed? : Bool,
  ease? : Ease,
  kind? : MotionKind,
  spring? : Spring,
  inertia? : Inertia,
  overwrite? : Int,
  immediate? : Bool,
  events? : Int
) -> MotionVars {
  let d = motion_vars_default()
  {
    duration: duration.unwrap_or(d.duration),
    delay: delay.unwrap_or(d.delay),
    repeat: repeat.unwrap_or(d.repeat),
    repeat_delay: repeat_delay.unwrap_or(d.repeat_delay),
    yoyo: yoyo.unwrap_or(d.yoyo),
    time_scale: time_scale.unwrap_or(d.time_scale),
    paused: paused.unwrap_or(d.paused),
    reversed: reversed.unwrap_or(d.reversed),
    ease: ease.unwrap_or(d.ease),
    kind: kind.unwrap_or(d.kind),
    spring: spring.unwrap_or(d.spring),
    inertia: inertia.unwrap_or(d.inertia),
    overwrite: overwrite.unwrap_or(d.overwrite),
    immediate: immediate.unwrap_or(d.immediate),
    events: events.unwrap_or(d.events),
  }
}

///|
/// Validates and normalizes this `MotionVars` copy by the engine's binding
/// contract (`BK_motion_vars_check`), returning `Some(normalized)` when all
/// times and `time_scale` are finite, or `None` when ANY of `duration`,
/// `delay`, `repeat_delay` or `time_scale` is NaN or positive/negative infinity.
///
/// Normalization applied on `Some`: `duration` and `repeat_delay` clamped to
/// `0.0..1e9` seconds (`BK_MOTION_MAX_TIME` = `1000000000`), negative values
/// becoming `0.0`; `delay` clamped to `-1e9..1e9` seconds (negative delays
/// preserved within that range); `repeat` clamped by `motion_clamp_repeat`
/// rules for an integer (`repeat < 0` -> `-1`, `repeat > 1000000` -> `1000000`);
/// `time_scale` replaced by `1.0` when `<= 0.0` or `>= 1e300` (finite small or
/// negative scale is clamped to `1.0`, not an error). Does NOT check or modify
/// `ease`, `spring`, `inertia`, `overwrite` or `events` (non-finite spring and
/// inertia fields are sanitized separately by `tween` creation). `self` is
/// not mutated: C normalizes a temporary `@bui.MotionVars` copy which is
/// discarded on `None`. `tween`/`timeline` apply C-side sanitization even
/// without calling `check()`.
///
/// C: `int BK_motion_vars_check(BKMotionVars * v)`
pub fn MotionVars::check(self : MotionVars) -> MotionVars? {
  let b = vars_to_bui(self)
  if @bui.motion_vars_check(b) != 0 {
    Some(vars_of_bui(b))
  } else {
    None
  }
}

///|
/// Clamps/coerces a floating-point repeat count to the engine's integer repeat
/// convention (`Int`):
/// - NaN -> `0` (no repeats).
/// - Any negative number (`< 0.0`, including `-0.5` and `-inf`) or positive
///   infinity `+inf` -> `-1` (repeat forever).
/// - `0.0 .. 1000000` -> truncated toward zero to `Int` (`2.7` -> `2`).
/// - Above `1000000` -> `1000000` (`BK_MOTION_MAX_REPEAT`).
///
/// `MotionVars.repeat` is already an `Int`, and motion creation calls this on
/// it, so `< 0` integer fields become `-1` and values over `1000000` cap at
/// `1000000`. Pure function; in `anim_off` builds C's stub returns `0` for all
/// inputs.
///
/// C: `int BK_motion_clamp_repeat(double repeat)`
pub fn motion_clamp_repeat(repeat : Double) -> Int {
  @bui.motion_clamp_repeat(repeat)
}

///|
/// Returns Motion's default transition `(duration_seconds, ease)` for a
/// motion with `nkeys` keyframes, matching `getDefaultTransition` /
/// keyframe defaults (`BK_motion_vars_motion_defaults`).
///
/// Units and rules: `nkeys` is a keyframe count (`Int`; `nkeys > 1` means a
/// multi-keyframe transition and yields duration `0.8` seconds, otherwise
/// `nkeys <= 1` yields `0.3` seconds). `custom` (`Bool`, default false if you
/// pass `false`) indicates the caller already specified a type or duration:
/// when `custom` is `false` and `nkeys <= 1`, the ease is Motion's default
/// cubic bezier `cubic-bezier(0.25, 0.1, 0.35, 1)`; in every other case
/// (`custom == true` or `nkeys > 1`) the ease is `"easeInOut"` parsed by C
/// (`cubic-bezier(0.42, 0.0, 0.58, 1)`). Returns `(0.0, linear)` when built
/// without `anim`. Returned duration is in seconds for `MotionVars.duration`.
///
/// C: `void BK_motion_vars_motion_defaults(int nkeys, int custom, double * r_duration, BKEase * r_ease)`
pub fn motion_vars_motion_defaults(nkeys : Int, custom : Bool) -> (Double, Ease) {
  let dur : FixedArray[Double] = [0.0]
  let e = @bui.Ease::new()
  @bui.motion_vars_motion_defaults(nkeys, if custom { 1 } else { 0 }, dur, e)
  (dur[0], ease_of_bui(e))
}

///|
/// Keyframes for ONE target property in a `tween` (mirrors C `BKTrack` after
/// wrapper marshalling). Plain MoonBit data struct (fields include MoonBit
/// `Array`s; there is no C allocation owned by `Track` itself, nothing to
/// release). Build with `Track::new(name, values, ...)` or
/// `Track::with_prop_id(id, values, ...)` and pass an `Array[Track]` to `tween`.
///
/// How `values` keys are interpreted (`n` numbers per key, `key_count =
/// values.length() / n`), from C `BK_tween`:
/// - `from = false` and `key_count == 1` (a `.to` tween): C expands to two keys
///   `[target's current value at tween start, values[0..n]]` — animates from
///   where the property is now to `values`.
/// - `from = false` and `key_count >= 2` (explicit keyframes): keys are exactly
///   `values[0..n]`, `values[n..2*n]`, ... — key 0 is `values[0..n]` (not the
///   node's current value) unless `current` or `rel` overrides it.
/// - `from = true`: C places `values` keys at indices `0 .. key_count-1` and
///   appends one final key marked `current = true` (target's current value when
///   tween starts). With 1 key (`key_count = 1`) this is GSAP `.from()` (from
///   `values` to current value); with multiple keys it passes through all
///   `values` and then to the current value.
///
/// For kit `Node` targets (`node.c`), `n = 1` drives a numeric `BK_set_num` key
/// and `n = 4` drives a colour key via `BK_set_color` (`values` in `0..1` RGBA);
/// C accepts `n` in `1..4` but kit nodes write only `value[0]` for any `n != 4`.
pub(all) struct Track {
  /// Interned property id (`anim_prop(name)` result, or a fixed
  /// `@bui.BK_PROP_*` id `1..17`). `Track::new` fills this via `anim_prop`.
  prop : Int
  /// Numbers per key value (`1` for scalars, `4` for RGBA colours). `tween`
  /// accepts `1..4`; kit nodes treat `4` as colour and everything else as
  /// scalar `value[0]`. `key_count` is `0` when `n <= 0`.
  n : Int
  /// Flat keyframe numbers, length `key_count * n` (must be non-empty and a
  /// multiple of `n` for `tween` to accept the track, with all values finite
  /// and `key_count <= 65536`). Interpretation depends on `from` and
  /// `key_count` as described on `Track`.
  values : Array[Double]
  /// When `true`, `values` are the starting key(s) and an extra final key
  /// reads the target's current value (GSAP `from`). When `false` (default),
  /// a single value is a `.to` target and 2+ values are explicit keyframes.
  from : Bool
  /// Unit tag of the key values (`@bui.BK_UNIT_*` id, default `0` =
  /// `BK_UNIT_NONE`). Kit node `set` ignores `unit` (values written as plain
  /// numbers or RGBA floats); when `unit == 0` and `current` keys need a
  /// target read, C adopts the unit reported by the target's getter.
  unit : Int
  /// Optional key positions as fractions of iteration progress in `0.0..1.0`
  /// (dimensionless — NOT seconds). Used by C only when `from == false`,
  /// `key_count >= 2` and `times.length() == key_count`; otherwise keys are
  /// spaced evenly (`k / (key_count - 1)`). Supply ascending values in
  /// `0.0..1.0` (C assumes ascending times and the wrapper neither sorts nor
  /// clamps them). With `eases = None`, C applies the motion's `ease` to
  /// overall progress `p` to get `x = ease(p)` and locates segments by
  /// comparing `x` against `times`; with per-segment `eases` present, segments
  /// are located by linear `p` and `eases` shapes local `u`.
  times : Array[Double]?
  /// Optional easing curve per segment (`key_count - 1` entries). Applied
  /// only when `from == false`, `key_count > 1` and `eases.length() ==
  /// key_count - 1` (mismatched lengths are silently treated as `None`, not
  /// an error). When present, motion-level `MotionVars.ease` is bypassed for
  /// this track and each segment's local fraction `u` (clamped to `0..1`) is
  /// evaluated with `eases[segment]`.
  eases : Array[Ease]?
  /// Optional per-key flags of length `key_count` (used only when length
  /// matches `key_count`; mismatched length ignored): `true` replaces that
  /// key's numbers with the target's property value read ONCE when the
  /// tween's keyframes resolve at start. With `from = true` C also forces the
  /// appended final key's `current` flag to `true`.
  current : Array[Bool]?
  /// Optional per-key relative flags of length `key_count` (used only when
  /// length matches; mismatched length ignored). `0` = absolute key value;
  /// non-zero `r` (use `+1` for `+=` or `-1` for `-=`) makes C compute
  /// `base + r * value` where `base` is the target's current value read at
  /// tween start for key `0`, and the resolved first key value for keys `> 0`
  /// (`r` multiplies the key number, so pass `1` or `-1`, not e.g. `50`).
  rel : Array[Int]?
}

///|
/// Builds a `Track` for named property `prop`, interning it with
/// `anim_prop(prop)`. `values` holds flat key numbers (`key_count * n` entries
/// of `Double`). Defaults: `n = 1`, `from = false`, `unit = 0`
/// (`BK_UNIT_NONE`), optional `times`, `eases`, `current`, `rel` all `None`.
///
/// This constructor performs NO validation of lengths, finiteness or property
/// support: validation happens in `tween` (which returns `None` for bad
/// `n`/`values` shapes or non-finite numbers, while silently ignoring
/// mismatched optional `times`/`eases`/`current`/`rel` arrays). Passing
/// `prop = ""` stores `prop = 0` (not a real property; kit node writes with
/// `key == NULL` are ignored). Use `anim_node_has` to check support. Pure
/// struct build, no C object allocated.
pub fn Track::new(
  prop : String,
  values : Array[Double],
  n? : Int,
  from? : Bool,
  unit? : Int,
  times? : Array[Double],
  eases? : Array[Ease],
  current? : Array[Bool],
  rel? : Array[Int]
) -> Track {
  {
    prop: anim_prop(prop),
    n: n.unwrap_or(1),
    values,
    from: from.unwrap_or(false),
    unit: unit.unwrap_or(0),
    times,
    eases,
    current,
    rel,
  }
}

///|
/// Builds a `Track` from a pre-interned integer property id `prop` (an id from
/// `anim_prop`, or a fixed `@bui.BK_PROP_*` constant `1..17`) without calling
/// `anim_prop` again — convenient when reusing the same `prop` id across many
/// tracks/targets or matching an `Int` property id from elsewhere.
///
/// `values` and optional arguments have identical meaning and defaults to
/// `Track::new` (`n = 1`, `from = false`, `unit = 0`, optional arrays `None`).
/// Pure struct build; validation of `n`, `values` and property support happens
/// in `tween` / `anim_node_has`.
pub fn Track::with_prop_id(
  prop : Int,
  values : Array[Double],
  n? : Int,
  from? : Bool,
  unit? : Int,
  times? : Array[Double],
  eases? : Array[Ease],
  current? : Array[Bool],
  rel? : Array[Int]
) -> Track {
  {
    prop,
    n: n.unwrap_or(1),
    values,
    from: from.unwrap_or(false),
    unit: unit.unwrap_or(0),
    times,
    eases,
    current,
    rel,
  }
}

///|
/// Returns the number of keys encoded in `values`: integer division
/// `values.length() / n` when `n > 0`, or `0` when `n <= 0`. O(1) and pure.
///
/// Note this is floor division and does not check divisibility: `values` with
/// length not divisible by `n` (or empty `values`, or `n <= 0`) is rejected by
/// `tween` returning `None` even when `key_count()` looks plausible.
pub fn Track::key_count(self : Track) -> Int {
  if self.n <= 0 {
    0
  } else {
    self.values.length() / self.n
  }
}

///|
/// GSAP-style stagger distribution settings (`BKStagger` in C): describes how
/// start offsets (in seconds) are spread across `count` targets by `stagger`,
/// e.g. to offset per-item `MotionVars.delay` values or timeline positions.
/// Plain MoonBit value struct, copied by value, nothing to free.
///
/// Offsets are computed from each target's distance `d` to the chosen origin
/// (over a line of `count` items, or a `grid_rows` x `grid_cols` grid when both
/// are `> 0`), normalized by the maximum distance `dmax` (`f = d / dmax` when
/// `dmax > 0`, else `0`), optionally shaped by `ease` when `ease.kind !=
/// BK_EASE_LINEAR`, then scaled by `amount` (if `amount > 0`) or `dmax * each`,
/// and clamped to `0..1e9` seconds. Offsets are ordered by target index
/// `0 .. count-1`.
pub(all) struct Stagger {
  /// Per-unit spacing in seconds between distances from origin, used when
  /// `amount <= 0` (default `0.0`). With linear `ease` the offset for target
  /// `i` is `distance(i) * each` (so `"start"` on a line gives `0, each,
  /// 2*each, ...`; `"center"` gives `0` at the center target and growing
  /// non-negative offsets outward). Must be `>= 0` for non-negative offsets.
  each : Double
  /// Total spread span in seconds (`Double`): when `amount > 0.0` it wins over
  /// `each` and maps normalized position `f` to `f * amount` (offsets range
  /// from `0.0` at the origin to `amount` at the farthest target(s)). `<= 0.0`
  /// (default `0.0`) falls back to `each` (C checks `amount > 0.0`, not `!= 0`).
  amount : Double
  /// Origin keyword (exact lowercase match in C): `"start"` (`""` or any
  /// unrecognized string also means start), `"center"`, `"end"`, `"edges"`
  /// (distance to nearest line/grid edge), `"random"` (deterministic integer
  /// hash of each index — reproducible pseudo-random spread, not OS random),
  /// or `"index"` (uses `from_index` as origin). Numeric strings like `"2"`
  /// are NOT parsed as indices by C; set `from_index` for an index origin.
  from : String
  /// 0-based origin index (`Int`, default `-1`): used as target index for a
  /// line or flattened `row * grid_cols + col` cell index for a grid when
  /// `from == "index"` OR `from_index > 0` (C's condition). When not used,
  /// origin coordinates default to `(0, 0)` except for `"center"`/`"end"`.
  from_index : Int
  /// Grid row count (default `0`). A grid is used ONLY when both
  /// `grid_rows > 0` and `grid_cols > 0` (C checks `> 0`; both `0` and `-1`
  /// fall back to a single line of `count` items).
  grid_rows : Int
  /// Grid column count (default `0`). Active only together with
  /// `grid_rows > 0`; targets are indexed row-major (`x = i % cols`, `y = i /
  /// cols`). Otherwise a single line (`cols = count`, `rows = 1`).
  grid_cols : Int
  /// Axis along which distance from origin is measured: `"x"` (`x` distances
  /// `|dx|` / edge distances), `"y"` (`|dy|` / `ey`), or `""` / any other value
  /// for Euclidean distance (`sqrt(dx*dx + dy*dy)`; for `"edges"` with no
  /// axis, minimum of `ex` and `ey` on a grid or `ex` on a line). Default `""`.
  axis : String
  /// Easing curve applied to normalized distance fraction `d / dmax` to shape
  /// the spread between origin and far edge (default `Ease::linear()`).
  /// Skipped entirely when `ease.kind == BK_EASE_LINEAR` (`0`); otherwise
  /// evaluated with `Ease::eval`.
  ease : Ease
}

///|
/// Builds a `Stagger` value from optional fields. Defaults: `each = 0.0` s,
/// `amount = 0.0` s, `from = ""` (start), `from_index = -1`, `grid_rows = 0`,
/// `grid_cols = 0` (single line), `axis = ""` (Euclidean distance), `ease =
/// Ease::linear()`.
///
/// Pure struct builder (does not call C; defaults work even without `anim`).
/// Note the all-default config has `each = 0` and `amount = 0`, which produces
/// all-zero offsets — pass `each` or `amount` for a non-zero stagger. Use
/// `stagger(config, count)` to compute the offset array in seconds.
pub fn Stagger::new(
  each? : Double,
  amount? : Double,
  from? : String,
  from_index? : Int,
  grid_rows? : Int,
  grid_cols? : Int,
  axis? : String,
  ease? : Ease
) -> Stagger {
  {
    each: each.unwrap_or(0.0),
    amount: amount.unwrap_or(0.0),
    from: from.unwrap_or(""),
    from_index: from_index.unwrap_or(-1),
    grid_rows: grid_rows.unwrap_or(0),
    grid_cols: grid_cols.unwrap_or(0),
    axis: axis.unwrap_or(""),
    ease: ease.unwrap_or(Ease::linear()),
  }
}

///|
/// Computes GSAP stagger start offsets (in seconds) for `count` targets from
/// config `s`, returning a new `Array[Double]` of length `max(0, count)`
/// ordered by target index `0 .. count-1` (`count <= 0` returns `[]`).
///
/// Units: every returned offset is a non-negative finite time in SECONDS
/// (clamped by C `sane_time` to `0.0..1e9` s; minimum offset at the origin is
/// `0.0`). Offsets are pure numbers: this function creates NO motions, touches
/// NO nodes and never fails. Typical use: pass `offsets[i]` as a per-item
/// `MotionVars.delay` or add to a base position when scheduling `tween`s or
/// `timeline_add` positions. Uses `s.from` and `s.axis` strings passed safely
/// as temporary UTF-8 copies to C; `s` itself is read-only and not modified.
///
/// Example:
/// ```mbt nocheck
/// let stagger_cfg = Stagger::new(each=0.05, from="center", ease=Ease::linear())
/// let offsets = stagger(stagger_cfg, 5)
/// let grid_cfg = Stagger::new(amount=0.4, grid_rows=2, grid_cols=3, from="edges")
/// let grid_offsets = stagger(grid_cfg, 6)
/// ignore((offsets.length(), grid_offsets.length(), offsets[0], grid_offsets[0]))
/// ```
///
/// C: `void BK_stagger(const BKStagger * s, int count, double * r_offsets)`
pub fn stagger(s : Stagger, count : Int) -> Array[Double] {
  let b = @bui.Stagger::new()
  b.set_each(s.each)
  b.set_amount(s.amount)
  b.set_from_index(s.from_index)
  b.set_grid_rows(s.grid_rows)
  b.set_grid_cols(s.grid_cols)
  b.set_ease(ease_to_bui(s.ease))
  let n = if count < 0 { 0 } else { count }
  let out : FixedArray[Double] = FixedArray::make(if n == 0 { 1 } else { n }, 0.0)
  @bui.stagger_strings(b, s.from, s.axis, n, out)
  let result : Array[Double] = []
  for i = 0; i < n; i = i + 1 {
    result.push(out[i])
  }
  result
}

// ---- motions ---------------------------------------------------------------

///|
/// A GSAP-style tween, timeline or timeline callback handle wrapping a C
/// `BKMotion*` (via `@bui.Motion`). Created with `tween` or `timeline`
/// (returned as `Motion?` owned handles), placed in timelines with
/// `timeline_add`, controlled with `play`/`pause`/`seek`/`kill` etc., and
/// released with `Motion::release()` (there is no `Motion::free()` method;
/// `release()` is the release operation for this type).
///
/// Reference-counted ownership model (C `refs` in `BKMotion`):
/// - An owned wrapper (`tween`/`timeline` result, `is_owned()` true) holds ONE
///   reference. GC also releases owned `@bui.Motion` boxes (base box and
///   `retain()` extra boxes) via finalizers if `release()` is never called, but
///   explicit `release()` gives deterministic cleanup. `release()` drops ONE
///   reference and returns `Bool` (`true` iff it dropped one); when the last
///   reference is gone C frees the `BKMotion` (and runs `free_data`, removing
///   its event closure from the registry).
/// - Timelines keep their own reference to motions placed in them
///   (`timeline_add` retains and reparents) and the global timeline holds a
///   reference to placed motions while they run. Consequently dropping or
///   `release()`ing your handle does NOT stop playback: the engine keeps the
///   motion alive and running until it finishes (global timeline detaches
///   finished unpaused motions on tick), `kill()`s it, `anim_kill_target` stops
///   it, or `anim_exit()` runs. Call `kill()` before `release()` to stop and
///   forget a motion deterministically.
/// - Callbacks (`on` in `tween`/`timeline`, `timeline_call`) receive BORROWED
///   temporary `Motion` wrappers (`is_owned()` is `false`; `release()` on one
///   returns `false` unless `retain()` was called on that exact wrapper value
///   first). Do not release borrowed callback handles to drop engine refs.
///
/// Target and thread rules: kit-node tweens do NOT retain the target `Node`
/// (`BK_anim_node` has no retain/release hooks); keep the `Node` alive and
/// unfreed while its motions run — `Node::free()` (`BK_node_free`) automatically
/// kills all motions on that node. The animation engine is a UI-thread API:
/// create, drive, and release motions on the UI/main thread.
///
/// Example:
/// ```mbt nocheck
/// let was_host_clock = anim_host_clock()
/// anim_set_host_clock(true)
/// let node = Node::new(NodeKind::Slider).unwrap()
/// let _ = node.set_num("value", 0.0)
/// let vars = MotionVars::new(duration=1.0, ease=Ease::linear(), paused=true)
/// let m = tween(node, [Track::new("value", [100.0])], vars=vars).unwrap()
/// m.play()
/// m.pause()
/// let _ = m.seek(0.5)
/// let _ = m.set_progress(0.25)
/// m.resume()
/// m.reverse()
/// let _ = m.set_time_scale(2.0)
/// m.restart()
/// m.complete()
/// m.kill()
/// ignore(m.is_active())
/// let _ = m.release()
/// let _ = node.free()
/// anim_set_host_clock(was_host_clock)
/// ```
pub struct Motion {
  priv inner : @bui.Motion
  priv owned : Bool
  priv extra : Array[@bui.Motion]
}

///|
fn motion_wrap(inner : @bui.Motion, owned : Bool) -> Motion {
  { inner, owned, extra: [] }
}

///|
/// Returns the underlying `@bui.Motion` handle (`self.inner`, the exact box
/// stored inside this wrapper) for escape-hatch calls to low-level `@bui`
/// functions taking a `Motion` (such as `@bui.motion_play` or
/// `@bui.timeline_add`).
///
/// Ownership is shared with this wrapper: `@bui.motion_release(raw)` releases
/// the same base C reference and clears the same box (`is_owned()` on `self`
/// will then report `false`, and a later `self.release()` safely returns
/// `false`). Prefer the `@kit.Motion` methods unless you specifically need a
/// low-level `@bui` entry point, and never release a borrowed handle obtained
/// from a callback. Does not retain a new C reference by itself.
pub fn Motion::raw(self : Motion) -> @bui.Motion {
  self.inner
}

///|
/// Returns `true` iff this wrapper still holds its base OWNED reference to the
/// C motion (`self.owned && self.inner.is_owned()`), i.e. it was created as an
/// owned handle by `tween`/`timeline` and its base reference has not been
/// released via `Motion::release` or `@bui.motion_release`.
///
/// Returns `false` for borrowed callback handles even after calling
/// `retain()` on them (because `retain()` stores extra references in the side
/// array `extra`, not in the base box), and becomes `false` after a successful
/// base `release()` (which nulls and clears the base box). `anim_exit()` does
/// not clear the ownership flags of still-held boxes, so this can still report
/// `true` until `release()` runs. Treat `is_owned()` as "this wrapper's base
/// box still owns a reference"; use `is_active()` for playback activity.
pub fn Motion::is_owned(self : Motion) -> Bool {
  self.owned && self.inner.is_owned()
}

///|
/// Retains ONE extra C reference on this motion (`BK_motion_retain`) by
/// wrapping it in a NEW owned `@bui.Motion` box appended to this wrapper's
/// `extra` array (`Unit` return; `retain` never fails visibly). The extra box's
/// GC finalizer releases that C reference if `release()` is never called, and
/// each `release()` on THIS wrapper pops and releases one `extra` reference
/// (most recent first) before touching its base reference.
///
/// Works on both owned and borrowed wrappers while `self.inner` still points
/// at a valid C motion (`mbx_motion_retain_new_box` returns `None` and this is
/// a no-op when `self.inner` pointer was already cleared by a base release).
/// Important wrapper-instance rule: extra refs live in `self.extra` of THIS
/// `Motion` struct value. Inside an event callback, `m` is a fresh temporary
/// borrowed wrapper per event, so calling `m.retain()` there stores the extra
/// box only on that temporary wrapper (kept until GC collects it) — to hold a
/// reference deterministically from inside a callback, call `retain()` on an
/// outer owned `Motion` variable you capture and keep alive. Refcounting does
/// not unpause, play or revive a killed motion.
///
/// C: `void BK_motion_retain(BKMotion * m)`
pub fn Motion::retain(self : Motion) -> Unit {
  match @bui.motion_retain_new_box(self.inner) {
    Some(b) => self.extra.push(b)
    None => ()
  }
}

///|
/// Drops ONE reference held by this wrapper and returns `true` iff a reference
/// was released, otherwise `false` when no reference of this wrapper remains.
///
/// Order of release: first pops one retained extra box from `self.extra` (if
/// non-empty) and releases it via `@bui.motion_release` (which calls
/// `BK_motion_release` once and marks that box non-owned so GC will not release
/// it twice); otherwise, if this wrapper owns its base reference
/// (`is_owned()`), calls `@bui.motion_release(self.inner)` to drop the base
/// reference and clear the box (so `is_owned()` becomes `false`). On a
/// borrowed wrapper with no `extra` entries (e.g. an event callback's `m`)
/// returns `false` and touches nothing — never releases engine/timeline refs.
///
/// Safe to call repeatedly: once all references held by this wrapper are gone,
/// further calls return `false`. Dropping the last reference frees C memory
/// (detaching driver entries, releasing child refs and freeing callback
/// data), but dropping YOUR last handle reference alone does NOT stop a motion
/// still held by a timeline — call `kill()` first to stop playback, then
/// `release()` to drop your reference. Also safe to call on still-held handles
/// after `anim_exit()` to clean up their C allocations. `Unit` control methods
/// on a fully-released wrapper pass a NULL C pointer to C and are no-ops (avoid
/// using the wrapper after `release()`). Do not confuse `release()` (refcount
/// drop) with `kill()` (stop playback).
///
/// C: `void BK_motion_release(BKMotion * m)`
pub fn Motion::release(self : Motion) -> Bool {
  match self.extra.pop() {
    Some(b) => {
      @bui.motion_release(b)
      true
    }
    None =>
      if self.owned && self.inner.is_owned() {
        @bui.motion_release(self.inner)
        true
      } else {
        false
      }
  }
}

///|
/// Builds the flat `BKTrack`/values/times/ease arrays for `tween_node`.
fn build_tracks(
  tracks : Array[Track]
) -> (FixedArray[@bui.Track], FixedArray[Float], FixedArray[Float], FixedArray[@bui.Ease], FixedArray[Int], FixedArray[Int], Int, Int, Int, FixedArray[Int]) {
  let n_tracks = tracks.length()
  let mut vcount = 0
  let mut tcount = 0
  for i = 0; i < n_tracks; i = i + 1 {
    vcount = vcount + tracks[i].values.length()
    tcount = tcount + tracks[i].key_count()
  }
  // Per-track presence bits (1=eases, 2=current, 4=rel) mirror mbx_tween_node_ex:
  // compact buffers contain ONLY tracks with the bit set, and cursors advance
  // by the same lengths the C loop advances for tracks carrying each bit.
  let tflags : FixedArray[Int] = FixedArray::make(if n_tracks == 0 { 1 } else { n_tracks }, 0)
  let mut ecount = 0
  let mut ccount = 0
  let mut rcount = 0
  let mut has_eases = 0
  let mut has_current = 0
  let mut has_rel = 0
  for i = 0; i < n_tracks; i = i + 1 {
    let t = tracks[i]
    let keys = t.key_count()
    let mut bits = 0
    match t.eases {
      Some(es) =>
        if keys > 1 && es.length() == keys - 1 {
          bits = bits | 1
          ecount = ecount + (keys - 1)
          has_eases = 1
        }
      None => ()
    }
    match t.current {
      Some(cs) =>
        if keys >= 1 && cs.length() == keys {
          bits = bits | 2
          ccount = ccount + keys
          has_current = 1
        }
      None => ()
    }
    match t.rel {
      Some(rs) =>
        if keys >= 1 && rs.length() == keys {
          bits = bits | 4
          rcount = rcount + keys
          has_rel = 1
        }
      None => ()
    }
    tflags[i] = bits
  }
  let boxes : Array[@bui.Track] = []
  let values : FixedArray[Float] = FixedArray::make(if vcount == 0 { 1 } else { vcount }, 0.0)
  let times : FixedArray[Float] = FixedArray::make(if tcount == 0 { 1 } else { tcount }, 0.0)
  let eases : FixedArray[@bui.Ease] = FixedArray::make(if ecount == 0 { 1 } else { ecount }, @bui.Ease::new())
  let current : FixedArray[Int] = FixedArray::make(if ccount == 0 { 1 } else { ccount }, 0)
  let rel : FixedArray[Int] = FixedArray::make(if rcount == 0 { 1 } else { rcount }, 0)
  let mut vp = 0
  let mut tp = 0
  let mut ep = 0
  let mut cp = 0
  let mut rp = 0
  for i = 0; i < n_tracks; i = i + 1 {
    let t = tracks[i]
    let keys = t.key_count()
    let b = @bui.Track::new()
    b.set_prop(t.prop)
    b.set_n(t.n)
    b.set_nkeys(keys)
    b.set_from(if t.from { 1 } else { 0 })
    b.set_unit(t.unit)
    boxes.push(b)
    for k = 0; k < t.values.length(); k = k + 1 {
      values[vp + k] = Float::from_double(t.values[k])
    }
    vp = vp + t.values.length()
    // key times: explicit ones when given, evenly spaced otherwise
    let has_valid_times = match t.times {
      Some(ts) => ts.length() == keys
      None => false
    }
    if has_valid_times {
      let ts = t.times.unwrap()
      for k = 0; k < keys; k = k + 1 {
        times[tp + k] = Float::from_double(ts[k])
      }
    } else if keys <= 1 {
      times[tp] = 0.0
    } else {
      for k = 0; k < keys; k = k + 1 {
        times[tp + k] = Float::from_double(k.to_double() / (keys - 1).to_double())
      }
    }
    tp = tp + keys
    let bits = tflags[i]
    if (bits & 1) != 0 {
      match t.eases {
        Some(es) => {
          for k = 0; k < keys - 1; k = k + 1 {
            eases[ep + k] = ease_to_bui(es[k])
          }
          ep = ep + (keys - 1)
        }
        None => ()
      }
    }
    if (bits & 2) != 0 {
      match t.current {
        Some(cs) => {
          for k = 0; k < keys; k = k + 1 {
            current[cp + k] = if cs[k] { 1 } else { 0 }
          }
          cp = cp + keys
        }
        None => ()
      }
    }
    if (bits & 4) != 0 {
      match t.rel {
        Some(rs) => {
          for k = 0; k < keys; k = k + 1 {
            rel[rp + k] = rs[k]
          }
          rp = rp + keys
        }
        None => ()
      }
    }
  }
  let track_arr : FixedArray[@bui.Track] = FixedArray::make(
    if n_tracks == 0 { 1 } else { n_tracks },
    @bui.Track::new(),
  )
  for i = 0; i < n_tracks; i = i + 1 {
    track_arr[i] = boxes[i]
  }
  (track_arr, values, times, eases, current, rel, has_eases, has_current, has_rel, tflags)
}

///|
/// Creates a GSAP/Motion tween driving one or more properties of a kit `Node`
/// and returns an owned `Motion?` handle (`Some(m)` with `m.is_owned() ==
/// true`, or `None` on invalid tracks/allocation failure/missing feature).
///
/// Target properties (C `BK_anim_node`): numeric `BK_set_num` properties of
/// the widget (`"value"`, `"factor"`, `"min"`, `"max"`, `"step"`, etc., with
/// `n = 1`), and colour keys (`"color"`, `"backgroundColor"` / `"bg"`, or
/// `"value"` on colour widgets) with `n = 4` written via `BK_set_color`.
/// Kit widgets do not expose CSS transforms or `opacity` as animatable
/// properties (use `anim_node_has(node, prop, n=...)` to check a property id
/// on a specific node). Tweening does not retain `node`: keep the `Node`
/// alive and unfreed while its motions run (`node.free()` stops them
/// automatically).
///
/// Tracks and keyframes: `tracks` must have `1..256` entries and every track
/// must have `1 <= n <= 4`, non-empty `values` with `values.length() %
/// n == 0` (and `key_count <= 65536`, all values finite per C). Use `n = 1` or
/// `n = 4` for kit nodes. Returns `None` when `tracks` is `[]`, has more than
/// 256 tracks, any track fails shape/finiteness checks, `node` handle is
/// null/released, or C rejects creation. Mismatched-length optional `times` /
/// `eases` / `current` / `rel` arrays are ignored (defaulted) rather than
/// causing `None`. Keyframe/`current`/`rel` values resolve once at tween
/// start; physics (`kind` `Spring`/`Inertia`) resolves at creation.
///
/// Start, timing and overwrite: `vars` defaults to `MotionVars::new()`. The
/// tween is placed into the global timeline immediately on creation and
/// starts playing on ticks unless `vars.paused` (placed paused). `vars.delay`
/// (seconds) delays start (negative starts partway in); `kind` (`Tween` by
/// default, `Spring` or `Inertia`) selects keyframe easing over
/// `vars.duration` seconds or physics driven by `vars.spring` / `vars.inertia`
/// (`vars.duration` ignored for physics). `overwrite` (`BK_OVERWRITE_AUTO`
/// by default) takes over matching properties from other tweens on the same
/// node when tracks resolve (interrupt event sent to the loser). Non-finite
/// `vars` times are sanitized by C (`sane_time`/`sane_delay` etc.) rather than
/// rejected; run `vars.check()` first if you want `None` for non-finite
/// options. Reparent into a timeline with `timeline_add(tl, m, position)` to
/// drive it from `tl` instead of the global timeline. To advance manually in
/// headless code set `anim_set_host_clock(true)` and call `anim_tick(seconds)`.
///
/// Events (`on`): optional `(Motion, Int) -> Unit`. When `on` is `Some` and
/// `vars.events == 0`, wrapper sets `events = 63` (all six `BK_EV_MOTION_*`
/// events); pass an explicit mask (e.g. `@bui.BK_EV_MOTION_COMPLETE |
/// @bui.BK_EV_MOTION_START`) to filter. `ev` is ONE event constant per call
/// (`@bui.BK_EV_MOTION_START` = 1, `UPDATE` = 2, `COMPLETE` = 4, `REPEAT` = 8,
/// `REVERSE_COMPLETE` = 16, `INTERRUPT` = 32), and the callback's `Motion`
/// argument is a temporary BORROWED wrapper (`is_owned()` false — do not
/// `release()` it). The closure is held in the module registry until the
/// underlying C motion is freed (even if playback finishes or is killed while
/// references remain, token cleanup runs on `motion_free`). UI-thread call.
///
/// Example:
/// ```mbt nocheck
/// let prev_clock = anim_host_clock()
/// anim_set_host_clock(true)
/// let _ = anim_tick(0.0)
/// let slider = Node::new(NodeKind::Slider).unwrap()
/// let _ = slider.set_num("value", 0.0)
/// let tracks = [
///   Track::new(
///     "value",
///     [0.0, 50.0, 100.0],
///     times=[0.0, 0.4, 1.0],
///     eases=[Ease::linear(), Ease::parse("power2.out").unwrap_or(Ease::linear())],
///   ),
/// ]
/// let vars = MotionVars::new(duration=1.0, overwrite=@bui.BK_OVERWRITE_NONE)
/// let events : Array[Int] = []
/// let m_opt = tween(slider, tracks, vars=vars, on=fn(_m : Motion, ev : Int) -> Unit {
///   events.push(ev)
/// })
/// match m_opt {
///   Some(m) => {
///     let _ = anim_tick(0.25)
///     let _ = anim_tick(0.5)
///     let mid_value = slider.get_num("value")
///     ignore(mid_value)
///     m.kill()
///     let _ = m.release()
///   }
///   None => ()
/// }
/// ignore((events.length(), @bui.BK_EV_MOTION_UPDATE))
/// let _ = slider.free()
/// anim_set_host_clock(prev_clock)
/// ```
///
/// C: `BKMotion * BK_tween(const BKAnimClass * cls, void * obj, const BKTrack * tracks, int ntracks, const BKMotionVars * vars)`
pub fn tween(
  node : Node,
  tracks : Array[Track],
  vars? : MotionVars,
  on? : (Motion, Int) -> Unit
) -> Motion? {
  let n = tracks.length()
  if n == 0 {
    return None
  }
  // validate every track before handing flat arrays to the engine
  for i = 0; i < n; i = i + 1 {
    let t = tracks[i]
    if t.n < 1 || t.n > 4 || t.values.length() == 0 || t.values.length() % t.n != 0 {
      return None
    }
  }
  let (tb, values, times, eases, current, rel, he, hc, hr, tf) = build_tracks(tracks)
  let mv = vars.unwrap_or(MotionVars::new())
  let mv2 = if on is Some(_) && mv.events == 0 {
    { ..mv, events: 63 }
  } else {
    mv
  }
  let v = vars_to_bui(mv2)
  let cb = match on {
    Some(f) => Some(fn(m : @bui.Motion, ev : Int) { f(motion_wrap(m, false), ev) })
    None => None
  }
  match @bui.tween_node_ex(node.inner, tb, values, times, eases, current, rel, he, hc, hr, v, cb, tf) {
    Some(inner) => Some(motion_wrap(inner, true))
    None => None
  }
}

///|
/// Creates an empty GSAP-style timeline (`BK_timeline`): a container motion
/// whose duration is measured from its children and which renders its child
/// motions, labels and callbacks at timeline times. Returns an owned
/// `Motion?` (`Some(tl)` with `tl.is_owned()` true, `None` on allocation
/// failure or when `anim` is disabled).
///
/// Populate with `timeline_add(tl, child, position)` (places child tweens or
/// nested timelines), `timeline_label(tl, name, position)` and
/// `timeline_call(tl, cb, position)`. `timeline` itself is placed in the
/// global timeline immediately and starts playing (unless `vars.paused`) with
/// `vars.delay` seconds of delay.
///
/// `MotionVars` fields on a timeline: `duration` is ignored (C resets timeline
/// duration to `0` at creation and `timeline_measure` recomputes it from
/// children as the max of each child's start time plus its total duration
/// divided by the child's `time_scale` — i.e. children scale timeline span
/// by their own `time_scale` and include their own repeats). Timeline's
/// `ease` is not applied to children (each child interpolates with its own
/// ease). `repeat`, `repeat_delay`, `yoyo`, `time_scale`, `paused`, `reversed`,
/// and `events` / `on` apply to the timeline motion as a whole (`overwrite`
/// only applies to tracks, which a timeline itself has none of — each child's
/// own `overwrite` applies on its tracks). A timeline with a child
/// that repeats forever (`repeat = -1` or an open child timeline) is an "open"
/// timeline that plays until killed and reports `total_duration() == 1e300`
/// and `duration()` equal to one pass over children (its measured `dur`).
///
/// `on` follows the same rules as `tween` (`events == 0` promoted to `63`,
/// `Motion` argument borrowed with `is_owned() == false`). Pause with
/// `tl.pause()` to freeze the whole child subtree; do not pass `paused = true`
/// to child tweens expecting the parent timeline to drive them (a paused
/// child's local time stays pinned — see `timeline_add`).
///
/// Example:
/// ```mbt nocheck
/// let prev_clock = anim_host_clock()
/// anim_set_host_clock(true)
/// let node = Node::new(NodeKind::Slider).unwrap()
/// let _ = node.set_num("value", 0.0)
/// let tl = timeline(vars=MotionVars::new(paused=true)).unwrap()
/// let a = tween(
///   node,
///   [Track::new("value", [0.0, 50.0])],
///   vars=MotionVars::new(duration=1.0, ease=Ease::linear(), overwrite=@bui.BK_OVERWRITE_NONE),
/// ).unwrap()
/// let b = tween(
///   node,
///   [Track::new("value", [50.0, 100.0])],
///   vars=MotionVars::new(duration=1.0, ease=Ease::linear(), overwrite=@bui.BK_OVERWRITE_NONE),
/// ).unwrap()
/// let t0 = timeline_add(tl, a, position="0")
/// let label_at = timeline_label(tl, "second", position="1")
/// let t1 = timeline_add(tl, b, position="second")
/// let label_time = timeline_label_time(tl, "second")
/// ignore((t0, label_at, t1, label_time))
/// let _ = timeline_call(tl, fn(_m : Motion, _ev : Int) -> Unit {
///   let _ = node.set_num("factor", 1.0)
/// }, "second")
/// let _ = tl.seek(1.5)
/// tl.kill()
/// let _ = tl.release()
/// let _ = a.release()
/// let _ = b.release()
/// let _ = node.free()
/// anim_set_host_clock(prev_clock)
/// ```
///
/// C: `BKMotion * BK_timeline(const BKMotionVars * vars)`
pub fn timeline(
  vars? : MotionVars,
  on? : (Motion, Int) -> Unit
) -> Motion? {
  let mv = vars.unwrap_or(MotionVars::new())
  let mv2 = if on is Some(_) && mv.events == 0 {
    { ..mv, events: 63 }
  } else {
    mv
  }
  let v = vars_to_bui(mv2)
  let cb = match on {
    Some(f) => Some(fn(m : @bui.Motion, ev : Int) { f(motion_wrap(m, false), ev) })
    None => None
  }
  match @bui.timeline_with_events(v, cb) {
    Some(inner) => Some(motion_wrap(inner, true))
    None => None
  }
}

///|
/// Places `child` into timeline `tl` at GSAP's `position` parameter (default
/// `""` = current end of `tl`), returning the start time in seconds of `tl`'s
/// parent-time coordinates, or `-1.0` for an invalid position string.
///
/// Ownership and placement: `child` is detached from wherever it currently
/// is (global timeline or another timeline — `tween` places tweens in the
/// global timeline at creation, so calling `timeline_add` immediately moves
/// them here) and linked into `tl` with `tl` retaining a reference to `child`.
/// Your own `child` handle reference is unchanged (`child` stays valid and
/// owned by you until `child.release()`). `tl` re-measures its `duration()`
/// after placement; if `tl` had finished and left the global timeline
/// (`parent == NULL`), was not paused and not killed, adding a child places
/// `tl` back into the global timeline so it plays on. Child local time `0`
/// (or `child.total_duration()` when `child.reversed()` is true) is anchored
/// at the resolved start position; `child`'s own `time_scale` scales how its
/// duration maps into `tl`.
///
/// Note on `paused`: `place` preserves the child's `paused` flag and a paused
/// child renders at its fixed `anchor_local` regardless of parent time — so a
/// tween created with `MotionVars::new(paused=true)` placed into `tl` will NOT
/// advance as `tl` plays (call `child.play()`/`resume()`, or create children
/// unpaused and pause `tl` instead). Returns `0.0` WITHOUT placing anything
/// when `tl` is not a timeline, `tl` or `child` was killed (`kill()`), or
/// adding `child` to `tl` would create a cycle (`child` is `tl` or one of
/// `tl`'s ancestors) — note `0.0` is therefore ambiguous with a legitimate
/// start time of `0.0`, whereas `-1.0` always means position parse failed.
///
/// `position` grammar (all numeric offsets/times in SECONDS of timeline
/// parent time, clamped to `0..1e9` s; `%` amounts are dimensionless shares):
/// - `""`: current end of `tl` (`tl.duration()`).
/// - `"1.5"`: absolute time `1.5` seconds in `tl` (negative numbers clamp
///   to `0.0`).
/// - `"50%"`: `50%` of `tl`'s current duration (`0.5 * tl.duration()`).
/// - `"+=0.5"` / `"-=0.5"`: `0.5` seconds after / before current end of `tl`
///   (`base` is timeline end).
/// - `"<"` / `">"`: start (`<`) / end (`>`) of the most recently added child
///   (falls back to timeline end if none yet), with optional offset such as
///   `"<0.2"`, `">-0.1"` (seconds) or `"<25%"` (percent of the last added
///   child's `time_scale`-adjusted duration, using one iteration's `duration`
///   if that child repeats forever).
/// - `"label"`, `"label+=1"`, `"label-=0.5"`, `"label+=10%"`: at label's time
///   (plus offset). Referencing a label that does not exist yet creates that
///   label at `tl`'s current end IF the name is valid (starts with ASCII
///   letter or `_`, followed by ASCII letters, digits, `_`, `.`, `-`, total
///   byte length `< 64`); the new label's own time is the timeline end while
///   child is placed at `end + offset`. Bad label characters or malformed
///   offsets (`"nan"`, `"inf"`, hex strings also rejected) return `-1.0` and
///   create neither label nor placement.
///
/// C: `double BK_timeline_add(BKMotion * tl, BKMotion * child, const char * position)`
pub fn timeline_add(tl : Motion, child : Motion, position? : String) -> Double {
  @bui.timeline_add(tl.inner, child.inner, position.unwrap_or(""))
}

///|
/// Adds or moves a named label in timeline `tl` at `position` (default `""` =
/// current end of timeline), returning the label's time in seconds of
/// timeline time, or `-1.0` when `position` is invalid (in which case no label
/// is added or changed).
///
/// Labels are timeline-time bookmarks used in `position` strings (such as
/// `"label"`, `"label+=1"` and seek targets computed via `timeline_label_time`)
/// — they do not affect `duration()` or render anything themselves. If a
/// label with the exact string `name` (case-sensitive `strcmp`) already exists
/// in `tl`, `label_add` updates its time in place (moves the label) and
/// returns the new time. `position` uses the full `timeline_add` position
/// grammar (`"1.5"`, `"+=0.5"`, `"<"`, `"label2"`, `"50%"`, `""`, etc.); note
/// that a `position` referencing another not-yet-existing label creates that
/// referenced label at the current end first.
///
/// Returns `0.0` WITHOUT adding a label when `tl` is not a timeline (e.g. a
/// tween `Motion`). Unlike `timeline_add`, C does not check `tl->killed` here
/// (labeling a killed timeline still stores the label, though a killed
/// timeline never plays). All times are seconds (`Double`), clamped to
/// `0.0..1e9` by `position`.
///
/// C: `double BK_timeline_label(BKMotion * tl, const char * name, const char * position)`
pub fn timeline_label(tl : Motion, name : String, position? : String) -> Double {
  @bui.timeline_label(tl.inner, name, position.unwrap_or(""))
}

///|
/// Places a callback child in timeline `tl` at `position` (GSAP's `.call()`)
/// and returns the time at which it is scheduled in seconds of `tl` time,
/// `-1.0` for an invalid `position` string, or `0.0` without a live placement
/// when `tl` is not a timeline (or `tl` handle null).
///
/// Parameters: `position` is a required `String` argument (pass `""` for end
/// of timeline, or `"1.5"`, `"<"`, `"label+=0.5"`, etc. — same position
/// grammar as `timeline_add`). `cb` has type `(Motion, Int) -> Unit` and is
/// stored in the module callback registry under a token owned by the
/// internal call child until that child is freed (so `cb` stays alive across
/// frames; token removed on placement failure or child `motion_free`).
///
/// Firing and callback arguments: C invokes `cb` when the timeline's rendered
/// iteration time `it` crosses the callback's start `at` in EITHER direction
/// (forward `prev_it < at && it >= at`, backward `prev_it > at && it <= at`),
/// including large jumps / seeks that pass over `at` (each crossed call child
/// fires once per crossing during `render_timeline` child order), plus a
/// special first-render case `!tl.rendered && it >= 0 && at == 0` for callbacks
/// at time 0. `cb` receives a borrowed handle to the internal call child
/// (`is_owned()` is `false` — do not `release()` it) and `event` equal to
/// `@bui.BK_EV_MOTION_COMPLETE` (`4`). The callback fires on timeline render
/// (during `anim_tick` or `seek`), never merely from `timeline_call` itself.
///
/// Inside `cb` you may kill, add or move timeline children safely (C tracks
/// `edits` and restarts walk at the next unrendered child), but re-rendering
/// the SAME timeline from its own callback is guarded against (`tl->rendering`
/// makes a nested `render_timeline` walk return early, so a `seek` on that
/// timeline inside its callback updates its target time anchors without
/// re-entering child rendering until a subsequent render pass). Returns `0.0`
/// (callback never placed) if `tl` handle is null,
/// not a timeline or `tl` was killed (`timeline_add` refuses killed `tl`).
///
/// C: `double BK_timeline_call(BKMotion * tl, BKMotionFn fn, void * data, void (*free_data)(void *), const char * position)`
pub fn timeline_call(
  tl : Motion,
  cb : (Motion, Int) -> Unit,
  position : String
) -> Double {
  @bui.timeline_call(
    tl.inner,
    Some(fn(m : @bui.Motion, ev : Int) { cb(motion_wrap(m, false), ev) }),
    position,
  )
}

///|
/// Looks up label `name` in timeline `tl` and returns its time in SECONDS
/// (`Double`, in `0.0..1e9` for labels placed via `position`), or a negative
/// number (`-1.0`) when `tl` has no label with that exact case-sensitive name
/// (`strcmp`) or when `tl`'s underlying C motion pointer is null (e.g. after
/// `release()`). Check `< 0.0` to test absence (a label at time `0.0` returns
/// `0.0`).
///
/// Pure read-only lookup (`O(nlabels)` linear scan): does NOT create missing
/// labels (unlike referencing them in a `position` string), does not seek the
/// timeline and returns a time only (does not return a `Bool` or `Double?`).
///
/// C: `double BK_timeline_label_time(const BKMotion * tl, const char * name)`
pub fn timeline_label_time(tl : Motion, name : String) -> Double {
  @bui.timeline_label_time(tl.inner, name)
}

///|
/// Plays this motion forward from its current position (GSAP `play()`):
/// re-attaches it to the global timeline if it is currently detached (e.g.
/// after finishing and auto-removal) and not killed, keeps local time
/// continuous via re-anchoring, sets `paused = false` AND `reversed = false`,
/// and invokes the global wake callback so the host schedules frames again.
///
/// Does NOT reset to time 0 — use `restart()` to play from the beginning.
/// Returns `Unit` and does nothing on a killed motion (killed stays killed) or
/// a released/null handle. Call on the UI thread.
///
/// C: `void BK_motion_play(BKMotion * m)`
pub fn Motion::play(self : Motion) -> Unit {
  @bui.motion_play(self.inner)
}

///|
/// Pauses this motion in place (`BK_motion_pause`): re-anchors so its local
/// time stops advancing and sets `paused = true` (if it was not already
/// paused). The motion stays in its parent timeline or the global timeline
/// with its current local time and all references preserved — it is not
/// detached and not killed.
///
/// After `pause()`, `paused()` is `true` and `is_active()` is `false`.
/// Continue later with `resume()` (keeps current direction) or `play()`
/// (forces forward direction), or jump while paused with `seek()` (stays
/// paused). Returns `Unit`; no-op if already paused or null handle. Call on
/// the UI thread.
///
/// C: `void BK_motion_pause(BKMotion * m)`
pub fn Motion::pause(self : Motion) -> Unit {
  @bui.motion_pause(self.inner)
}

///|
/// Resumes a paused motion from where it left off (`BK_motion_resume`):
/// ONLY acts when `m->paused` is true and the motion is not killed — clears
/// `paused`, keeps the existing `reversed` direction (unlike `play()` which
/// forces forward), re-anchors `anchor_parent` to the current parent time,
/// ensures placement in the global timeline if detached, and fires the wake
/// callback.
///
/// No-op (`Unit`) if the motion is NOT currently paused or was killed. For a
/// finished motion that detached and was not paused, use `play()` or
/// `restart()` instead (`resume()` would do nothing). Continues at the
/// motion's per-motion `time_scale` on subsequent ticks.
///
/// C: `void BK_motion_resume(BKMotion * m)`
pub fn Motion::resume(self : Motion) -> Unit {
  @bui.motion_resume(self.inner)
}

///|
/// Toggles playback direction and plays (`BK_motion_reverse`): C flips
/// `m->reversed = !m->reversed` (it does NOT merely set `reversed = true`),
/// unpauses (`paused = false`), re-anchors at the current local time so the
/// playhead position is continuous, ensures placement in the global
/// timeline if detached, and calls the wake callback.
///
/// Calling `reverse()` twice in a row returns to forward playback (as
/// verified by kit tests). To guarantee playing in reverse regardless of
/// current direction, use `if not m.reversed() { m.reverse() }`. `reverse()`
/// reverses from the CURRENT local time (re-anchored first), so calling it at
/// local time `0.0` drives local time below `0` on the next tick (clamped to
/// `0.0` when rendering and treated by global tick as a reversed motion at or
/// past its end, which detaches it). For playing from the end backward from
/// creation, use `MotionVars::new(reversed=true)` instead (placement anchors
/// reversed motions at `total_duration()`). No-op on killed motions. Returns
/// `Unit`.
///
/// C: `void BK_motion_reverse(BKMotion * m)`
pub fn Motion::reverse(self : Motion) -> Unit {
  @bui.motion_reverse(self.inner)
}

///|
/// Restarts playback from the very beginning (`BK_motion_restart`): sets
/// `started = false` (so `BK_EV_MOTION_START` is emitted again on next start),
/// clears `reversed` and `paused` (forward, playing), seeks to total local
/// time `0.0` seconds (rendering start values immediately via `seek`), and
/// invokes the wake callback.
///
/// Reuses keyframes already resolved for this motion (`resolve` runs only
/// once, so `.to` start values captured earlier are not re-read from the
/// node). Returns `Unit` and is a no-op on a killed motion. Does not reset
/// iteration counters until `render` recomputes iteration at time 0
/// (`iteration_time` of `T = 0` gives iteration `0`).
///
/// C: `void BK_motion_restart(BKMotion * m)`
pub fn Motion::restart(self : Motion) -> Unit {
  @bui.motion_restart(self.inner)
}

///|
/// Seeks to total local time `time` in SECONDS (`BK_motion_seek`), renders
/// the motion immediately at that position, and re-anchors playback to
/// continue from there at the current parent time.
///
/// Units and clamping: `time` is in seconds of TOTAL local time (across
/// repeats and `repeat_delay` pauses, like `total_time()` — not the
/// within-iteration `time()`). It is clamped to `0.0 .. total_duration()`
/// (`total_duration` is `1e300` for forever-repeating motions, so effectively
/// unbounded for finite seeks there). Seeking renders immediately (`force =
/// true`) so node properties and events (`UPDATE`, plus `START`, `REPEAT`,
/// `COMPLETE` or `REVERSE_COMPLETE` as state transitions warrant) fire during
/// the call, not only on next tick.
///
/// Pause and placement behavior: does NOT change `paused` (seeking a paused
/// motion updates values and stays paused; seeking a playing motion keeps it
/// playing from the new time). Re-attaches a detached non-killed motion to
/// the global timeline (`ensure_placed`); for a child already inside a
/// timeline, `anchor_parent` becomes the parent's current iteration time.
///
/// Return value (`Bool`): `false` ONLY when `time` is NaN or positive/
/// negative infinity (nothing changed). Returns `true` for every finite
/// `time` — including on a KILLED motion where C returns `1` early without
/// moving time or values (`if (m->killed) return 1`). That `true` on killed
/// motions is C's exact contract, so check liveness separately if needed.
///
/// C: `int BK_motion_seek(BKMotion * m, double time)`
pub fn Motion::seek(self : Motion, time : Double) -> Bool {
  @bui.motion_seek(self.inner, time) != 0
}

///|
/// Sets normalized progress within the CURRENT iteration (`BK_motion_set_progress`)
/// and renders immediately, returning `Bool` success.
///
/// `progress` is a dimensionless fraction (normally `0.0..1.0`, clamped to
/// `0..1`), NOT seconds. C computes iteration-local time `it =
/// clamp(progress, 0, 1) * duration()`, flips it to `duration() - it` on odd
/// iterations when `yoyo` is set, and seeks to total local time
/// `iteration * (duration() + repeat_delay) + it` — i.e. keeps the current
/// iteration index (`m->iteration`) and moves only within that iteration's
/// cycle position. Does not unpause (`paused` preserved). Returns `false`
/// iff `progress` is NaN or infinite (nothing changed); returns `true`
/// otherwise (including killed motions where the underlying `seek` leaves
/// values unchanged).
///
/// C: `int BK_motion_set_progress(BKMotion * m, double progress)`
pub fn Motion::set_progress(self : Motion, progress : Double) -> Bool {
  @bui.motion_set_progress(self.inner, progress) != 0
}

///|
/// Sets overall progress across the whole motion including repeats and
/// repeat delays (`BK_motion_set_total_progress`) and renders immediately,
/// returning `Bool`.
///
/// `progress` is a dimensionless fraction clamped to `0.0..1.0` (not
/// seconds). C seeks to `clamp(progress, 0, 1) * total_duration()` — except
/// for motions whose total duration is the infinite sentinel `1e300` (open
/// timelines or `repeat = -1` with positive cycle), where C maps `0..1`
/// onto ONE iteration duration (`m->dur`) instead of `1e300`. Preserves
/// `paused` state and uses `seek` (so renders immediately and re-anchors
/// playback). Returns `false` iff `progress` is NaN or infinite (changes
/// nothing); returns `true` otherwise (killed motion unchanged). For reading
/// progress there is `progress()` (one iteration) and `total_time()` /
/// `total_duration()`; `@kit` has no `total_progress()` getter method.
///
/// C: `int BK_motion_set_total_progress(BKMotion * m, double progress)`
pub fn Motion::set_total_progress(self : Motion, progress : Double) -> Bool {
  @bui.motion_set_total_progress(self.inner, progress) != 0
}

///|
/// Sets this motion's playback speed multiplier (`BK_motion_set_time_scale`)
/// and returns `Bool` acceptance.
///
/// `scale` is dimensionless (`1.0` = normal speed, `0.5` = half speed, `2.0` =
/// double speed). Returns `false` and changes nothing ONLY when `scale` is
/// NaN or positive/negative infinity. For finite `scale` returns `true` —
/// including `scale <= 0.0`, which C IGNORES (`if (m && scale > 0.0)` guard:
/// non-positive scale leaves current `time_scale()` unchanged while still
/// returning `1`). Use `pause()` to stop playback, not `scale = 0`. Positive
/// `scale` is capped at `1e300`, re-anchors local time so current position
/// does not jump, and re-measures parent timeline duration if inside a
/// timeline (a child's span on its parent timeline is scaled by `1/ts`).
/// Independent of global `anim_set_time_scale` (both multiply). This method
/// does not check `killed` (setting `ts` on a killed motion still leaves it
/// stopped).
///
/// C: `int BK_motion_set_time_scale(BKMotion * m, double scale)`
pub fn Motion::set_time_scale(self : Motion, scale : Double) -> Bool {
  @bui.motion_set_time_scale(self.inner, scale) != 0
}

///|
/// Jumps the motion to its end now and pauses it (Motion's `complete()` in C):
/// seeks to `total_duration()` seconds — or to ONE iteration duration
/// `duration()` when `total_duration()` is the infinite/open sentinel
/// `1e300` — via `BK_motion_seek` (so end values render immediately and
/// events for finite completion fire during the call), then sets
/// `paused = true`.
///
/// Returns `Unit`, no-op on a killed motion. Unlike `kill()`, the motion is
/// NOT killed and can be sought or played again. Lifecycle caveat: because
/// it is left paused, the global timeline's auto-detach check (`!c->paused &&
/// over`) will NOT detach it on later ticks — an un-killed `complete()`d
/// motion placed in the global root stays referenced there (holding its C
/// reference and keeping the root alive while not counting as
/// `anim_active()`) until revived, killed or `anim_exit()`. Call `kill()`
/// (and `release()` your handle) when you are done with a completed motion
/// so it is detached and freed promptly.
///
/// C: `void BK_motion_complete(BKMotion * m)`
pub fn Motion::complete(self : Motion) -> Unit {
  @bui.motion_complete(self.inner)
}

///|
/// Permanently stops and detaches this motion from its parent timeline (or
/// the global timeline) (`BK_motion_kill`), returning `Unit`.
///
/// Effects: sets the permanent `killed` flag; marks all of its remaining
/// tracks killed and removes their property drivers from the engine's
/// `(target, prop)` driver table so nothing else is blocked; recursively
/// kills every child of a timeline; detaches from its parent (releasing the
/// timeline's reference and re-measuring a parent timeline's duration).
/// Leaves target property values where they currently are — it does NOT
/// reset to start values (there is no `revert` method in `@kit`). Idempotent
/// (second `kill()` is a no-op) and sets `is_active()` to `false` immediately.
///
/// Killed-stays-killed contract: afterwards `play()`, `resume()`, `reverse()`
/// and `restart()` do nothing; `seek()`, `set_progress()` and
/// `set_total_progress()` return `true` without moving time or values;
/// `timeline_add` refuses it (`0.0`). `kill()` does NOT free memory if other
/// references exist (your `Motion` handle is one): pair with `release()` to
/// drop your handle's reference so the C `BKMotion` is freed deterministically
/// once timeline refs are gone.
///
/// C: `void BK_motion_kill(BKMotion * m)`
pub fn Motion::kill(self : Motion) -> Unit {
  @bui.motion_kill(self.inner)
}

///|
/// Returns `true` iff this motion is actively running right now
/// (`BK_motion_is_active`): placed inside a parent timeline (or the global
/// root timeline, so `parent != NULL`), NOT paused, NOT killed, and current
/// local total time `t` satisfies `0.0 <= t < total_duration()`.
///
/// Consequences for edge cases: `false` while waiting in a positive initial
/// `delay` (local time `t < 0` before start, even though placed and not
/// paused), `true` once started (including during `repeat_delay` pauses
/// between iterations because total local time is still `< total_duration()`),
/// `false` once total duration is reached (and `false` after global-timeline
/// auto-detach or `kill()` or `pause()`). Pure query evaluated against current
/// parent clock time (does not itself tick or render). `Bool` result.
///
/// C: `int BK_motion_is_active(const BKMotion * m)`
pub fn Motion::is_active(self : Motion) -> Bool {
  @bui.motion_is_active(self.inner) != 0
}

///|
/// Returns `true` iff the motion's paused flag is set (`BK_motion_paused`,
/// i.e. `m->paused`). `Bool` pure query.
///
/// True after creation with `MotionVars.paused = true`, after `pause()`, and
/// after `complete()` (which pauses at end); cleared by `play()`, `resume()`,
/// `restart()` and `reverse()`. Independent of placement and direction: a
/// motion can be `paused()` and `reversed()` at once, and a motion that
/// finished and auto-detached from the global timeline reports `paused() ==
/// false` while `is_active() == false` (finishing does not set the paused
/// flag). Does not change state or tick time.
///
/// C: `int BK_motion_paused(const BKMotion * m)`
pub fn Motion::paused(self : Motion) -> Bool {
  @bui.motion_paused(self.inner) != 0
}

///|
/// Returns `true` iff the motion's direction flag is currently reverse
/// (`BK_motion_reversed`, i.e. `m->reversed`). `Bool` pure query, `false` for
/// null handle.
///
/// Set to `true` initially by `MotionVars.reversed = true`, toggled by
/// `reverse()` (`reverse()` flips it each call), cleared to `false` by
/// `play()` and `restart()`. Can be `true` while `paused()` is also `true`
/// (paused mid-reverse). This flag is the direction applied in `local_at`
/// (`reversed ? -1 : 1`); playback activity itself should be checked with
/// `is_active()`.
///
/// C: `int BK_motion_reversed(const BKMotion * m)`
pub fn Motion::reversed(self : Motion) -> Bool {
  @bui.motion_reversed(self.inner) != 0
}

///|
/// Returns the current time WITHIN the current iteration in SECONDS
/// (`BK_motion_time`): maps the last rendered total local time `m->t` via
/// `iteration_time` into `0.0 .. duration()` (clamped to `duration()` during
/// `repeat_delay` pauses and flipped to `duration() - t` on odd `yoyo`
/// iterations so `time()` counts backward during yoyo repeats).
///
/// Units are seconds of iteration time, dimensionless position within one
/// cycle. Reflects `m->t` from the last tick (`anim_tick`) or immediate render
/// (`seek`/`set_progress`/`complete`/`restart`) rather than continuously
/// extrapolating between ticks. Contrast `total_time()` which includes all
/// repeats and repeat delays, and `progress()` which is the `0..1` fraction.
/// Returns `0.0` for a null handle.
///
/// C: `double BK_motion_time(const BKMotion * m)`
pub fn Motion::time(self : Motion) -> Double {
  @bui.motion_time(self.inner)
}

///|
/// Returns total local time `m->t` in SECONDS including elapsed repeats and
/// `repeat_delay` gaps (`BK_motion_total_time`, range `0.0 ..
/// total_duration()`). `Double` pure getter.
///
/// This is the time coordinate advanced on ticks and set by `seek(time)` /
/// `set_total_progress` (in total local seconds). During a `repeat_delay`
/// pause `total_time()` advances through the gap while `time()` stays pinned
/// at the iteration boundary. Updated on tick or forced render (not
/// extrapolated between renders). Returns `0.0` when handle is null.
///
/// C: `double BK_motion_total_time(const BKMotion * m)`
pub fn Motion::total_time(self : Motion) -> Double {
  @bui.motion_total_time(self.inner)
}

///|
/// Returns the duration of ONE iteration in SECONDS (`BK_motion_duration`,
/// `m->dur`, excluding repeats and `repeat_delay` pauses).
///
/// By motion kind: `MotionKind::Tween` -> sanitized `MotionVars.duration`
/// (`0..1e9` s, default `0.5` s); `MotionKind::Spring` or `Inertia` -> physics
/// duration computed from track settling (for `tween` computed at creation
/// during `resolve`, so available immediately after `tween()` returns);
/// timeline -> measured end of its children (`timeline_measure` max of child
/// start time plus child total duration divided by child's `time_scale`,
/// counting forever-repeating children as one iteration), starting at `0.0`
/// when empty and recomputed when children are added/removed/detached (such as
/// on `kill()`/`timeline_add`) or a child changes `time_scale`.
///
/// Use `total_duration()` for duration including repeats and `repeat_delay`.
/// Returns `0.0` for null handle. Pure query, units seconds.
///
/// C: `double BK_motion_duration(const BKMotion * m)`
pub fn Motion::duration(self : Motion) -> Double {
  @bui.motion_duration(self.inner)
}

///|
/// Returns total duration across all iterations and `repeat_delay` pauses in
/// SECONDS (`BK_motion_total_duration`).
///
/// Formula and infinite sentinel:
/// - `repeat >= 0` (closed motion): `duration * (repeat + 1) + repeat_delay *
///   repeat` (`repeat` is extra repeats, so there are `repeat + 1` plays and
///   `repeat` inter-repeat gaps).
/// - `repeat < 0` (forever) or an "open" timeline (`m->open`, containing a
///   forever-repeating child): returns `1e300` (`NEVER` constant in C), a
///   large FINITE `Double` sentinel — NOT IEEE infinity (`isfinite` returns
///   `true`). Exception: a forever `repeat = -1` motion whose cycle
///   `duration + repeat_delay` is `<= 0` returns `0.0` (single evaluation).
/// - Null handle: returns `0.0`.
///
/// Test for infinite duration with `< 1e300` (or `>= 1e300`), not `== inf`.
/// Units seconds. Pure getter, no allocation.
///
/// C: `double BK_motion_total_duration(const BKMotion * m)`
pub fn Motion::total_duration(self : Motion) -> Double {
  @bui.motion_total_duration(self.inner)
}

///|
/// Returns normalized progress of the current iteration (`BK_motion_progress`):
/// `time() / duration()` when `duration() > 0`, else `1.0` (also `1.0` for a
/// null handle). `Double`, dimensionless.
///
/// In `0.0..1.0` for normal timelines/motions: runs `0 -> 1` each ordinary
/// iteration, and `1 -> 0` on odd yoyo iterations because `time()` flips on
/// odd iterations. Returns `1.0` for zero-duration motions (`duration() ==
/// 0`). This is iteration progress (includes yoyo), whereas overall progress
/// across repeats is `total_time() / total_duration()` (for finite total).
/// Pure getter, does not render.
///
/// C: `double BK_motion_progress(const BKMotion * m)`
pub fn Motion::progress(self : Motion) -> Double {
  @bui.motion_progress(self.inner)
}

///|
/// Returns this motion's own playback speed multiplier `m->ts` (`Double`,
/// dimensionless, default `1.0`; `BK_motion_time_scale`).
///
/// This is ONLY the per-motion factor (changed via `MotionVars.time_scale` or
/// `Motion::set_time_scale`), NOT including the global clock multiplier set by
/// `anim_set_time_scale` nor a parent timeline's `time_scale` — a child's
/// local time advances by `parent_delta * m->ts` and `parent` itself advances
/// with its own `ts` and the global scale. Always positive (`> 0`) for created
/// motions (`MotionVars` and `set_time_scale` guard non-positive scales to
/// `1.0` / unchanged). Returns `1.0` for null handle or in `anim_off` stub.
/// Pure getter.
///
/// C: `double BK_motion_time_scale(const BKMotion * m)`
pub fn Motion::time_scale(self : Motion) -> Double {
  @bui.motion_time_scale(self.inner)
}

///|
/// Returns the current velocity of the track animating property `prop` in
/// value-units per second (`BK_motion_velocity`, `Double` widened from C
/// `float`, signed along the property value axis). `prop` is an interned
/// property id from `anim_prop` or a fixed `@bui.BK_PROP_*` id (NOT a string).
///
/// Returns `0.0` when: `self` is a timeline, no non-killed track in `self` has
/// matching `t->prop == prop`, the motion's tracks have not resolved yet
/// (`!m->resolved` — for keyframe tweens before first resolve on render/seek
/// or immediate creation), `duration <= 0` or finite-difference window is
/// empty, or `anim` is disabled.
///
/// Computation for a matching track at current iteration time `it`:
/// - Scalar (`n == 1`) spring/inertia physics track: analytic derivative from
///   `bk_physics_eval` (units per iteration-time second; C returns `vel`
///   directly without multiplying by `ts` here).
/// - Keyframed tween track (or non-scalar track): central-difference slope of
///   component `0` (`value[0]`) over `[max(0, it - 1/240), min(dur, it + 1/240)]`
///   seconds of iteration time multiplied by `m->ts` (`* time_scale()`). For
///   colour tracks (`n = 4`) only channel `0` is differenced.
///
/// The engine itself calls this on an overwritten motion during `resolve` to
/// hand off velocity into a new spring/inertia motion whose configured
/// `velocity` is `0.0`. Pure query (except reads physics state), no side
/// effects.
///
/// C: `float BK_motion_velocity(const BKMotion * m, int prop)`
pub fn Motion::velocity(self : Motion, prop : Int) -> Double {
  @bui.motion_velocity(self.inner, prop).to_double()
}

// ---- clock and engine state ------------------------------------------------

///|
/// Returns `true` iff this build includes the animation engine (C feature
/// `anim` / `BUI_ANIM`, where `BK_anim_available` returns `1`), and `false`
/// when built without it (`anim_off.c` stub returns `0`). Pure build-feature
/// query: independent of windows, GPU, nodes or whether any motion is
/// currently running (for "is something animating now" use `anim_active()`).
///
/// When `anim_available()` is `false` every symbol still exists and links, but
/// nothing animates and final values are NOT written by C's stubs:
/// `tween`/`timeline` return `None`, `anim_tick`/`anim_active` return `false`,
/// `Ease::parse`/`points`/`path` return `None`, `Ease::eval` returns `t`
/// unchanged for every curve, `Ease::register` returns `false`, `Spring`
/// constructors from C (`spring_default`, `spring_bounce`, `spring_duration`)
/// return all-zero fields (`Spring::new` still builds MoonBit defaults),
/// `Spring::eval` returns `(to, 0.0)`, `spring_settle` returns `0.0`,
/// `anim_prop` returns `0`, `anim_prop_name` and `anim_parse_value` return
/// `None`, `anim_node_has` returns `false`, `stagger` returns zeros, `motion_clamp_repeat`
/// returns `0`, and motion setters are no-ops. Apps that require end-state
/// values without the feature must apply them directly or branch on this flag.
///
/// C: `int BK_anim_available(void)`
pub fn anim_available() -> Bool {
  @bui.anim_available() != 0
}

///|
/// Advances the global animation clock to absolute time `now` in SECONDS and
/// renders all running global motions once, returning `true` while anything
/// is still animating (`anim_active()`), `false` when none remain (or engine
/// idle/disabled). UI-thread API, called once per frame before drawing.
///
/// `now` is an ABSOLUTE clock timestamp in seconds on one consistent origin
/// (any origin allowed, monotonically increasing across calls) — NOT a frame
/// delta in seconds or milliseconds. Frame delta is computed internally as
/// `now - last_now` (clamped `>= 0` via `BK_MAX(0.0, dt)` when added to global
/// `root_time`, after lag smoothing, multiplied by global `anim_set_time_scale`
/// speed). The very first tick after startup or `anim_exit()` has `dt = 0.0`
/// (only anchors `last_now = now`).
///
/// Ignored calls (return current `anim_active()` without advancing time or
/// rendering): non-finite `now` (NaN or +/-infinity), a repeated `now` equal
/// to the previous tick's `now`, or re-entrant calls from inside a motion
/// callback during an active tick (`G.in_tick`). Lag smoothing: raw `dt`
/// greater than `lag_threshold` (default `0.5` s) is replaced by
/// `lag_adjusted` (default `0.033` s) — so for deterministic headless/virtual
/// clock jumps larger than `threshold` (e.g. `anim_tick` jumping 1 s ahead)
/// first call `anim_set_lag_smoothing(0.0, 0.0)` to disable smoothing (or step
/// in smaller increments).
///
/// Side effects: renders tween values into target nodes (nodes damage
/// themselves on change), fires motion callbacks/events and timeline child
/// callbacks, and detaches finished unpaused motions from the global root
/// (releasing the global timeline's hold on them). By default kit frames call
/// this automatically with kit's clock during render (`BK_render`) while
/// `anim_host_clock()` is `false`; hosts with virtual clocks or custom loops
/// call `anim_set_host_clock(true)` once and drive `anim_tick(seconds)`
/// themselves. Allocation-free per frame in C.
///
/// C: `int BK_anim_tick(double now)`
pub fn anim_tick(now : Double) -> Bool {
  @bui.anim_tick(now) != 0
}

///|
/// Returns `true` iff the global root timeline exists and at least one motion
/// directly in the global run list is not paused (`!G.run[i]->paused`); `false`
/// otherwise (nothing placed, all global motions paused, root released after
/// finishing, or `anim` disabled). `Bool` flag, NOT an integer count (C's
/// `int` is 0/1 boolean; `@kit` has no active-motion count function).
///
/// This is the engine's coarse "should the host keep drawing frames?"
/// activity flag (`anim_tick` also returns it, and `start_now` uses `!active`
/// to detect idle clock catch-up). Paused motions sitting in the global list
/// do not make it `true` (so a paused-only engine lets frames stop), and
/// non-paused entries keep it `true` until tick detaches them on completion.
/// Pure O(number of global run entries) scan, does not tick or mutate state.
///
/// C: `int BK_anim_active(void)`
pub fn anim_active() -> Bool {
  @bui.anim_active() != 0
}

///|
/// Tears down and resets the animation engine's global state and pools for
/// tests or process exit (`BK_anim_exit` -> motion, ease and value-table
/// cleanup), returning `Unit`.
///
/// What it frees/resets: kills and detaches every motion in the global root
/// run list, releases the global root timeline reference, frees global run
/// array, property driver hash and target object lists (clearing stale list
/// links on motions still referenced by handles so later `release()` is
/// memory-safe), resets global `root_time`/`last_now` to `0.0` and clock
/// `ticked`/`in_tick` flags to `false`, frees ALL ease pool tables and bumps
/// pool generation, frees all `Ease::register` names and bezier lookup tables,
/// and clears all custom interned property names (`anim_prop` ids `>= 18`
/// reset; fixed `@bui.BK_PROP_*` `1..17` unchanged). Motions destroyed to zero
/// references run C `free_data`, releasing their `on` closure tokens from the
/// MoonBit registry.
///
/// What survives or is NOT reset: caller-held `Motion` handles still hold C
/// references so their structs are freed only when you `release()` them (or GC
/// collects their boxes) — safe to `release()` afterwards, but they are killed,
/// detached and must not be reused as running motions. Ease values holding
/// pooled `BK_EASE_TABLE` / `BK_EASE_EXPO_SCALE` tables silently fall back to
/// linear `eval` (`pool_get` generation check fails -> `t`), and registered
/// custom ease names must be registered again. Global settings NOT reset by
/// `anim_exit`: `time_scale` (global), `lag_threshold`/`lag_adjusted`,
/// `reduced_motion` flag, `host_clock` flag, and `clock`/`wake` callbacks (C's
/// `bk_motion_exit` leaves those globals untouched — restore them explicitly
/// in test cleanup). The engine can start fresh immediately afterwards
/// (`tween` works again after `anim_exit()`, as kit tests verify). Call on UI
/// thread outside a running tick/callback.
///
/// C: `void BK_anim_exit(void)`
pub fn anim_exit() -> Unit {
  @bui.anim_exit()
}

///|
/// Selects who drives the animation clock (`BK_anim_set_host_clock`):
/// `on = false` (default) means kit's frames tick the engine automatically —
/// during kit render (`BK_render` / frame draw) C calls `BK_anim_tick(bk_time())`
/// when `!BK_anim_host_clock()`. `on = true` means the HOST owns the clock and
/// kit frames do NOT call `anim_tick`; you must call `anim_tick(now_seconds)`
/// yourself once per frame before drawing.
///
/// Also affects idle start catch-up: `start_now` only calls the `anim_set_clock`
/// callback to catch `root_time` up when `!host_clock` (host-clock mode assumes
/// you tick explicitly). Two clocks must not drive simultaneously ("two clocks
/// would fight" per `BUI_anim.h`). `anim_set_host_clock` only sets the flag: it
/// does NOT tick or reset `last_now` immediately. After switching from kit clock
/// to a host clock with a different epoch, the first `anim_tick(now)` computes
/// `dt = now - last_now` (negative deltas clamp to 0 so global `root_time`
/// never runs backward) and anchors `last_now` to your `now`. Pass `Bool` (`on`),
/// returns `Unit`, process-global UI-thread setting. Use `anim_host_clock()` to
/// read back.
///
/// C: `void BK_anim_set_host_clock(int on)`
pub fn anim_set_host_clock(on : Bool) -> Unit {
  @bui.anim_set_host_clock(if on { 1 } else { 0 })
}

///|
/// Returns the current clock-ownership flag (`BK_anim_host_clock`): `true`
/// when host clock mode is set (`anim_set_host_clock(true)` — host calls
/// `anim_tick` itself and kit frames skip auto-ticking), `false` by default
/// (kit frames tick with kit clock and kit clock callback is used on idle
/// starts). Pure `Bool` getter of global C flag, no side effects. In `anim_off`
/// stub always returns `false` (and setter is a no-op).
///
/// C: `int BK_anim_host_clock(void)`
pub fn anim_host_clock() -> Bool {
  @bui.anim_host_clock() != 0
}

///|
/// Installs a process-global clock callback returning time in SECONDS
/// (`Double`, same clock epoch/origin you pass to `anim_tick`) used for idle
/// catch-up when a new motion or timeline starts (`BK_anim_set_clock`).
///
/// Exact C behavior: C's `start_now` (called by `tween` and `timeline`
/// creation) checks `if (G.clock && !G.host_clock && !G.in_tick &&
/// !BK_anim_active()) BK_anim_tick(G.clock());` — i.e. ONLY when starting a
/// new motion while engine is idle (no unpaused global motions), kit owns the
/// clock, and not inside a tick, C calls `now()` and ticks global clock to
/// that timestamp first so `root_time` catches up to "now" and the new motion
/// does not start at a stale time from the last drawn frame. C's `anim_tick`
/// itself does NOT call `G.clock` automatically (`anim_tick(now)` always uses
/// its explicit `now` argument; kit frames feed kit's `bk_time()`). Kit context
/// creation installs kit's `bk_time` into this C slot by default.
///
/// `now = None` passes C `NULL` (`mbx_anim_set_clock(0)` -> `BK_anim_set_clock(NULL)`),
/// clearing the callback entirely (kit re-installs `bk_time` only when another
/// `BKContext` is created — `None` does not by itself restore `bk_time` in an
/// already-created context). `Some(f)` stores `f` in a single module-global
/// `Ref` (replacing and dropping reference to any previous closure) and points
/// C at the shared trampoline. Returns `Unit`; UI-thread setting. Pass explicit
/// return type on any inline function you pass, e.g. `Some(fn() -> Double { 1.0 })`.
///
/// C: `void BK_anim_set_clock(double (*now)(void))`
pub fn anim_set_clock(now : (() -> Double)?) -> Unit {
  @bui.anim_set_clock(now)
}

///|
/// Installs a process-global wake callback called when an unpaused motion
/// needs frames drawn (`BK_anim_set_wake`) so an idle host loop can schedule
/// rendering again. Returns `Unit`, UI-thread setting.
///
/// When C calls it: C's internal `wake(m)` helper checks `if (G.wake &&
/// !m->paused) G.wake(...)` — invoked when an unpaused motion is placed into
/// the global root timeline (`place` into root, `start_now` on `tween`/
/// `timeline`, `ensure_placed` on controls/`seek` re-attaching a detached
/// motion) and in `play()`, `resume()`, `reverse()`, `restart()` (which also
/// clear `paused` first). Creating a motion with `MotionVars.paused = true`
/// does NOT call `wake` (`!m->paused` guard fails). `wake` takes no arguments
/// here (wrapper ignores C `void *data`).
///
/// Lifetime and kit interplay: stores `wake` closure in one module-global
/// `Ref` (replaces previous closure; closure never leaked per registration)
/// and points C at the shared trampoline (passing NULL data). `None` clears
/// `anim_wake_cb` and passes C `NULL` function pointer so `G.wake = NULL`.
/// Caveat for kit apps: `BKContext` creation calls `BK_anim_set_wake(anim_wake,
/// NULL)` (kit's own per-context redraw hook) — a context created AFTER your
/// `anim_set_wake` overwrites your hook with kit's, and setting your own hook
/// replaces kit's hook (so your callback should trigger redraws/frames on
/// your host windows/contexts). Invoked synchronously on the UI thread during
/// motion start/control calls: keep it fast (schedule/wake the loop, do not
/// recursively pump `anim_tick` inside it).
///
/// C: `void BK_anim_set_wake(void (*wake)(void *data), void *data)`
pub fn anim_set_wake(wake : (() -> Unit)?) -> Unit {
  @bui.anim_set_wake(wake)
}

///|
/// Sets the process-global reduced-motion flag (`BK_anim_set_reduced_motion`,
/// Motion's `reducedMotion: "always"` / OS reduced-motion accessibility
/// setting). `true` enables reduced motion, `false` (default) disables it.
///
/// Exact per-track effect: the flag is sampled when a tween is CREATED in
/// `BK_tween` (`t->instant = G.reduced && is_layout_prop(t->prop)`), NOT
/// continuously. Tracks on transform/layout properties — every property
/// EXCEPT `opacity`, `color`, `backgroundColor` and `value` (`is_layout_prop`
/// in `motion.c` — e.g. `x`, `y`, `scaleX`, `rotate`, `width`, `height` for
/// targets that have them) — are marked `instant` and jump straight to their
/// end value on render (`track_eval` forces `p = 1.0, it = m->dur`), including
/// spring/inertia tracks on those props. Opacity and colour tracks (and
/// `"value"`) still animate normally over their duration/easing/physics.
/// Tween durations, timeline placement, repeats and events still run
/// normally, so callbacks (`COMPLETE` etc.) and motion lifetime behave as
/// usual. Changing this flag afterwards does NOT retroactively change tracks
/// of tweens already created. The engine does not read the OS setting itself;
/// apps map OS preference to this setter. Returns `Unit`; in `anim_off` builds
/// setter is a no-op.
///
/// C: `void BK_anim_set_reduced_motion(int on)`
pub fn anim_set_reduced_motion(on : Bool) -> Unit {
  @bui.anim_set_reduced_motion(if on { 1 } else { 0 })
}

///|
/// Returns the current process-global reduced-motion flag (`BK_anim_reduced_motion`),
/// `true` after `anim_set_reduced_motion(true)` (default `false`). Pure `Bool`
/// getter; reports the flag value read by `tween` at track creation time (not a
/// per-existing-motion state — already-created tracks keep the `instant`
/// setting they were made with). In `anim_off` builds always `false`.
///
/// C: `int BK_anim_reduced_motion(void)`
pub fn anim_reduced_motion() -> Bool {
  @bui.anim_reduced_motion() != 0
}

///|
/// Sets the global animation clock speed multiplier (GSAP's
/// `globalTimeline.timeScale(scale)` in C `BK_anim_set_time_scale`), scaling
/// how fast global animation time advances per second of `anim_tick` clock
/// time for ALL motions (`G.root_time += max(0, dt) * G.time_scale`). Dimensionless
/// `scale` (default `1.0` at startup; `2.0` doubles global animation speed,
/// `0.5` halves it).
///
/// C guard: assigns `G.time_scale = scale` only `if (scale > 0.0)`. Thus `0.0`,
/// negative numbers and NaN are ignored (no change) — you cannot freeze the
/// global clock with `anim_set_time_scale(0.0)` (pause individual motions with
/// `Motion::pause()` instead). C does not apply an upper cap or finiteness
/// check beyond `scale > 0.0`, so pass a finite positive `Double` (passing
/// `+infinity` would store infinity). Multiplies independently with each
/// motion's own `Motion::set_time_scale` (effective rate is the product);
/// `Motion::time_scale()` reports only the per-motion factor and `@kit` has
/// no getter for this global multiplier. Returns `Unit`, process-global
/// UI-thread setting.
///
/// C: `void BK_anim_set_time_scale(double scale)`
pub fn anim_set_time_scale(scale : Double) -> Unit {
  @bui.anim_set_time_scale(scale)
}

///|
/// Configures GSAP's lag smoothing (`BK_anim_set_lag_smoothing`) on the global
/// clock: both `threshold` and `adjusted` are in SECONDS (not milliseconds).
/// Default at engine startup is `threshold = 0.5` s and `adjusted = 0.033` s
/// (`G` initializer: `0.5` and `0.033` — matching GSAP's `0.5` s / `33` ms
/// defaults).
///
/// How `anim_tick` uses it: computes raw frame delta `dt = now - last_now`
/// (0 on first tick); if `dt > lag_threshold` (an unusually long stall frame),
/// substitutes `dt = lag_adjusted` so a pause/GC/OS stall does not jump
/// animations straight to their end (`G.root_time` then advances by
/// `max(0, dt) * global_time_scale`). C setters: `lag_threshold = threshold >
/// 0.0 ? threshold : 1e30` — any `threshold <= 0.0` (and NaN, since `>` is
/// false) effectively turns lag smoothing OFF (`1e30` s internal threshold);
/// `lag_adjusted = max(0.0, adjusted)` (negative `adjusted` becomes `0.0` s).
/// Affects only `anim_tick` delta progression, never `seek()` or
/// `set_progress()` which jump directly to explicit times. Returns `Unit`,
/// global UI-thread setting.
///
/// Headless/testing tip: disable with `anim_set_lag_smoothing(0.0, 0.0)` (and
/// restore `anim_set_lag_smoothing(0.5, 0.033)` afterwards) before ticking a
/// virtual clock forward in jumps larger than `0.5` s — otherwise a jump to
/// `t + 2.0` seconds advances animations by only `0.033` seconds.
///
/// C: `void BK_anim_set_lag_smoothing(double threshold, double adjusted)`
pub fn anim_set_lag_smoothing(threshold : Double, adjusted : Double) -> Unit {
  @bui.anim_set_lag_smoothing(threshold, adjusted)
}

///|
/// Stops and forgets tween tracks targeting `node` (`BK_anim_kill_target` via
/// the node's raw `BKNode*` address), returning `Unit`. Leaves target property
/// values where they currently are (does not reset them).
///
/// `prop` semantics (optional `Int`, default `-1`):
/// - `prop < 0` (omitted, default `-1`, or any negative integer): kills ALL
///   tracks of every tween targeting `node` (`prop < 0` test in C).
/// - `prop >= 0` (a property id from `anim_prop` or fixed `@bui.BK_PROP_*`):
///   kills only tracks whose `t->prop == prop` on `node`'s tweens, leaving
///   other property tracks in the same tween running.
///
/// For each tween on `node` affected, matching tracks are marked `killed` and
/// removed from the global property-driver table; a tween is killed entirely
/// (and detached from its timeline, re-measuring that timeline's duration)
/// ONLY when it has no remaining un-killed tracks (`kill_tween`'s `any` check)
/// — otherwise the tween survives and continues its other properties. Timelines
/// and callbacks themselves have no tracks on `node`, so `tl` container
/// motions are not directly killed by this call (though killing their child
/// tweens detaches those children and changes `tl`'s duration). Safe no-op
/// when `node` has no matching tweens or handle is null/released (NULL C
/// pointer -> C returns without action). `node` is borrowed (never freed or
/// retained by this call). C also calls this automatically with `prop = -1`
/// from `BK_node_free` (`node.free()`) so a freed node never keeps animating;
/// call `anim_kill_target` explicitly to stop tweens while keeping `node`
/// alive. `BK_motion_kill` permanence applies to tweens killed here (they stay
/// killed; surviving sibling tweens on other tracks are unaffected). UI thread.
///
/// C: `void BK_anim_kill_target(void * obj, int prop)`
pub fn anim_kill_target(node : Node, prop? : Int) -> Unit {
  @bui.anim_kill_target(@bui.node_addr(node.inner), prop.unwrap_or(-1))
}
