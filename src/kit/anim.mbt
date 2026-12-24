// Animation engine (C: BUI_anim.h — ease_* 6, spring_* 5, inertia_default,
// anim_prop/prop_name/parse_value, tween, timeline_* 5, stagger,
// motion_* 27, anim_* 17). Time is in seconds unless a name says otherwise.

// ---- easing ----------------------------------------------------------------

///|
/// An easing curve (C: `BKEase`): `kind` is `@bui.BK_EASE_*`, `mode` is
/// `@bui.BK_EASE_IN`..`@bui.BK_EASE_AS_IS`, `table` indexes the ease pool
/// (steps/table/curves), and `p0..p3` are the kind's parameters.
pub(all) struct Ease {
  /// Base curve id (`@bui.BK_EASE_*` constant).
  kind : Int
  /// Direction mode (`@bui.BK_EASE_IN` = 0 .. `@bui.BK_EASE_AS_IS` = 3).
  mode : Int
  /// Ease-pool table index for sampled curves/points (`0` = none).
  table : Int
  /// Curve parameter 0 (meaning depends on `kind`, e.g. bezier `x1`).
  p0 : Double
  /// Curve parameter 1 (e.g. bezier `y1` or elastic period).
  p1 : Double
  /// Curve parameter 2 (e.g. bezier `x2` or SlowMo yoyo).
  p2 : Double
  /// Curve parameter 3 (e.g. bezier `y2`).
  p3 : Double
}

///|
/// A linear ease (also what a failed `Ease::parse` falls back to in C).
pub fn Ease::linear() -> Ease {
  { kind: @bui.BK_EASE_LINEAR, mode: 0, table: 0, p0: 0.0, p1: 0.0, p2: 0.0, p3: 0.0 }
}

///|
/// Builds an `Ease` from fields: `kind` defaults to `@bui.BK_EASE_LINEAR`, `mode` to `0`
/// (`BK_EASE_IN`), `table` and `p0..p3` to `0`. Use `Ease::parse` for named curves.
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
/// C: `int BK_ease_parse(const char * name, BKEase * r_ease)`
///
/// Parses every GSAP, Motion, CSS and Blender ease spelling (case
/// insensitive); `None` for a name the engine does not know.
pub fn Ease::parse(name : String) -> Ease? {
  let b = @bui.Ease::new()
  if @bui.ease_parse(name, b) != 0 {
    Some(ease_of_bui(b))
  } else {
    None
  }
}

///|
/// C: `float BK_ease_eval(const BKEase * e, float t)`
///
/// The eased value at `t` (0..1; outside it the curve goes on).
pub fn Ease::eval(self : Ease, t : Double) -> Double {
  @bui.ease_eval(ease_to_bui(self), Float::from_double(t)).to_double()
}

///|
/// C: `BKEase BK_ease_bezier(float x1, float y1, float x2, float y2)`
///
/// CSS `cubic-bezier(x1, y1, x2, y2)`.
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
/// C: `int BK_ease_points(const float (*xy)[2], int n, BKEase * r_ease)`
///
/// A curve through `(x, y)` points (`x` ascending from 0 to 1), `None` for
/// fewer than 2 points or a full ease pool.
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
/// C: `int BK_ease_path(const char * svg_path, BKEase * r_ease)`
///
/// GSAP's CustomEase: an SVG path (`"M0,0 C0.2,0.8 0.4,1 1,1"`), normalized
/// to 0..1; `None` for a path it cannot parse.
pub fn Ease::path(svg_path : String) -> Ease? {
  let b = @bui.Ease::new()
  if @bui.ease_path(svg_path, b) != 0 {
    Some(ease_of_bui(b))
  } else {
    None
  }
}

///|
/// C: `int BK_ease_register(const char * name, const BKEase * e)`
///
/// Registers `ease` under `name` so `Ease::parse` finds it later.
pub fn Ease::register(name : String, ease : Ease) -> Bool {
  @bui.ease_register(name, ease_to_bui(ease)) != 0
}

// ---- springs and inertia ---------------------------------------------------

///|
/// A physical spring (C: `BKSpring`).
pub(all) struct Spring {
  /// Spring stiffness coefficient (default `100.0`).
  stiffness : Double
  /// Damping coefficient (default `10.0`).
  damping : Double
  /// Mass of the moving body (default `1.0`).
  mass : Double
  /// Initial velocity in units per second (default `0.0`).
  velocity : Double
  /// Position rest threshold; `0.0` uses Motion's distance-based default.
  rest_delta : Double
  /// Velocity rest threshold; `0.0` uses Motion's default.
  rest_speed : Double
}

///|
/// Builds a `Spring` with Motion defaults (`stiffness = 100`, `damping = 10`, `mass = 1`,
/// `velocity = 0`); `rest_delta`/`rest_speed` of `0` use auto rest thresholds.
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
/// C: `BKSpring BK_spring_default(void)`
///
/// Motion's default spring (`stiffness` 100, `damping` 10, `mass` 1).
pub fn spring_default() -> Spring {
  spring_of_bui(@bui.spring_default())
}

///|
/// C: `BKSpring BK_spring_bounce(float bounce, float visual_duration)`
///
/// Motion's newer form: `bounce` 0 (none) .. 1 and the visual duration.
pub fn spring_bounce(bounce : Double, visual_duration : Double) -> Spring {
  spring_of_bui(
    @bui.spring_bounce(Float::from_double(bounce), Float::from_double(visual_duration)),
  )
}

///|
/// C: `BKSpring BK_spring_duration(float duration, float bounce, float velocity, float mass)`
///
/// Motion's older form: the stiffness and damping that settle in `duration`
/// with `bounce`.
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
/// C: `void BK_spring_eval(const BKSpring * s, float from, float to, double t, float * r_pos, float * r_vel)`
///
/// Position and velocity `t` seconds into the spring from `from` to `to`.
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
/// C: `double BK_spring_settle(const BKSpring * s, float from, float to)`
///
/// When the spring settles (seconds, at most 20).
pub fn spring_settle(s : Spring, from : Double, to : Double) -> Double {
  @bui.spring_settle(spring_to_bui(s), Float::from_double(from), Float::from_double(to))
}

///|
/// Inertial decay with bounds (C: `BKInertia`).
pub(all) struct Inertia {
  /// Initial velocity in units per second (default `0.0`).
  velocity : Double
  /// Decay power factor (`0.8` in `inertia_default`).
  power : Double
  /// Decay time constant in seconds (`0.325` in `inertia_default`).
  time_constant : Double
  /// Lower bound of the animated value (`min > max` disables bounds).
  min : Double
  /// Upper bound of the animated value (bounds off when `min > max`).
  max : Double
  /// Spring stiffness used when bouncing at a bound (`500.0` default).
  bounce_stiffness : Double
  /// Spring damping used when bouncing at a bound (`10.0` default).
  bounce_damping : Double
  /// Distance from target within which motion settles (`0.5` default).
  rest_delta : Double
}

///|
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
/// Builds an `Inertia` starting from `inertia_default(velocity)` (default velocity 0) and overriding supplied fields.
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
/// C: `int BK_anim_prop(const char * name)`
///
/// A property's id by name (`"x"`, `"opacity"`, `"scaleX"`, ...).
pub fn anim_prop(name : String) -> Int {
  @bui.anim_prop(name)
}

///|
/// C: `const char * BK_anim_prop_name(int prop)`
///
/// Property name for an interned id from `anim_prop`, or `None` if unknown.
pub fn anim_prop_name(prop : Int) -> String? {
  match @bui.anim_prop_name(prop) {
    Some(n) => if n == "" { None } else { Some(n) }
    None => None
  }
}

///|
/// A value parsed from text (C: `BK_anim_parse_value`): `count` numbers (1,
/// or 4 for a colour), a `BK_UNIT_*` unit and a relative flag (-1 `-=`,
/// 0 absolute, +1 `+=`).
pub(all) struct ParsedValue {
  /// Number of parsed numbers (`1` for a scalar, `4` for a colour).
  count : Int
  /// First parsed value (red channel for colours).
  v0 : Double
  /// Second parsed value (`0.0` when `count == 1`).
  v1 : Double
  /// Third parsed value (`0.0` for 1-component values).
  v2 : Double
  /// Fourth parsed value (alpha for 4-component colours).
  v3 : Double
  /// `BK_UNIT_*` unit id (`@bui.BK_UNIT_*`; `0` = no unit).
  unit : Int
  /// Relative prefix: `-1` for `-=`, `0` for absolute, `+1` for `+=`.
  rel : Int
}

///|
/// C: `int BK_anim_parse_value(const char * text, float r_value[4], int * r_unit, int * r_rel)`
///
/// Parses `"100"`, `"100px"`, `"50%"`, `"2rem"`, `"45deg"`, `"0.5turn"`,
/// `"#f80"`, `"rgb(...)"`, CSS colour names and `"+=50"` / `"-=50"`.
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
/// C: `int BK_anim_node_has(BKNode * node, int prop, int n)`
///
/// Whether a kit node has property `prop` as `n` numbers (4: a colour).
pub fn anim_node_has(node : Node, prop : Int, n? : Int) -> Bool {
  @bui.anim_node_has(node.inner, prop, n.unwrap_or(1)) != 0
}

// ---- motion variables, tracks and stagger ----------------------------------

///|
/// What drives a motion (C: `BK_MOTION_*_KIND`).
pub(all) enum MotionKind {
  /// Duration/easing keyframe tween (`BK_MOTION_TWEEN_KIND`, `0`).
  Tween
  /// Physical spring motion (`BK_MOTION_SPRING_KIND`, `1`).
  Spring
  /// Inertial decay with bounds (`BK_MOTION_INERTIA_KIND`, `2`).
  Inertia
}

///|
/// Returns the `BK_MOTION_*_KIND` integer (`0` tween, `1` spring, `2` inertia).
pub fn MotionKind::to_int(self : MotionKind) -> Int {
  match self {
    Tween => 0
    Spring => 1
    Inertia => 2
  }
}

///|
/// Decodes `BK_MOTION_*_KIND` (`1` Spring, `2` Inertia, else `Tween`).
pub fn MotionKind::from_int(v : Int) -> MotionKind {
  match v {
    1 => Spring
    2 => Inertia
    _ => Tween
  }
}

///|
/// The options of a motion or timeline (C: `BKMotionVars`). Callbacks are
/// passed to `tween` / `timeline` directly.
pub(all) struct MotionVars {
  /// Tween duration in seconds (default `0.5`; springs/inertia compute their own).
  duration : Double
  /// Delay before start in seconds (negative starts partway through).
  delay : Double
  /// Extra repeat count (`-1` forever; else clamped to at most `1000000`).
  repeat : Int
  /// Pause between repeats in seconds.
  repeat_delay : Double
  /// When `true`, alternate direction on each repeat.
  yoyo : Bool
  /// Playback speed multiplier (default `1.0`).
  time_scale : Double
  /// When `true`, the motion is created paused.
  paused : Bool
  /// When `true`, the motion starts playing in reverse.
  reversed : Bool
  /// Easing curve applied to tween progress (default `power1.out`).
  ease : Ease
  /// What drives the motion: `Tween`, `Spring` or `Inertia`.
  kind : MotionKind
  /// Spring parameters used when `kind` is `MotionKind::Spring`.
  spring : Spring
  /// Inertia parameters used when `kind` is `MotionKind::Inertia`.
  inertia : Inertia
  /// Overlap policy on shared properties (`@bui.BK_OVERWRITE_*`: 0/1/2).
  overwrite : Int
  /// When `true`, render starting value immediately (GSAP `from` / `set`).
  immediate : Bool
  /// Event mask for `on` (`@bui.BK_EV_MOTION_*`; `0` with `on` given means
  /// every event).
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
/// The engine's defaults (C: `BK_motion_vars_default`): 0.5 s, no delay or
/// repeat, time scale 1, `power1.out` ease, a tween.
pub fn motion_vars_default() -> MotionVars {
  vars_of_bui(@bui.motion_vars_default())
}

///|
/// Builds `MotionVars` from `motion_vars_default()` overriding supplied arguments.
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
/// C: `int BK_motion_vars_check(BKMotionVars * v)`
///
/// Normalizes the times and repeat count by the engine's contract; `None`
/// when a time or the time scale is not finite.
pub fn MotionVars::check(self : MotionVars) -> MotionVars? {
  let b = vars_to_bui(self)
  if @bui.motion_vars_check(b) != 0 {
    Some(vars_of_bui(b))
  } else {
    None
  }
}

///|
/// C: `int BK_motion_clamp_repeat(double repeat)`
///
/// A repeat count from any number: `< 0` or infinity is -1 (forever), NaN
/// is 0, at most 1000000.
pub fn motion_clamp_repeat(repeat : Double) -> Int {
  @bui.motion_clamp_repeat(repeat)
}

///|
/// C: `void BK_motion_vars_motion_defaults(int nkeys, int custom, double * r_duration, BKEase * r_ease)`
///
/// Motion's defaults for a motion of `nkeys` keyframes: the duration and the
/// ease (0.3 s / 0.8 s, or "easeInOut" when `custom`).
pub fn motion_vars_motion_defaults(nkeys : Int, custom : Bool) -> (Double, Ease) {
  let dur : FixedArray[Double] = [0.0]
  let e = @bui.Ease::new()
  @bui.motion_vars_motion_defaults(nkeys, if custom { 1 } else { 0 }, dur, e)
  (dur[0], ease_of_bui(e))
}

///|
/// One property's keyframes in a tween (C: `BKTrack`). `values` holds `nkeys * n`
/// numbers (`n` = 1, or 4 for colours; `nkeys` = 1 for `to`, 2 for `from, to`, or
/// more for keyframes). `from` starts from `values` and goes to the current value.
/// Optional overrides: `times` (0..1 per key), `eases` (per segment), `current` and
/// `rel` (+1/-1 per key).
pub(all) struct Track {
  /// Interned property id from `anim_prop`.
  prop : Int
  /// Numbers per key value (`1` for scalars, `4` for colours).
  n : Int
  /// Flat keyframe numbers of length `key_count * n`.
  values : Array[Double]
  /// When `true`, start from `values` and animate to current value (GSAP `from`).
  from : Bool
  /// Unit of the values (`@bui.BK_UNIT_*`, `0` for none).
  unit : Int
  /// Optional per-key times in `0..1` (`None` = evenly spaced).
  times : Array[Double]?
  /// Optional easing curve per segment (`nkeys - 1` entries; `None` = motion ease).
  eases : Array[Ease]?
  /// Optional per-key flags: `true` reads target's value at tween start.
  current : Array[Bool]?
  /// Optional per-key relative flags (`+1` / `-1` relative to start, `0` absolute).
  rel : Array[Int]?
}

///|
/// Builds a `Track` for named property `prop` (`anim_prop`); `values` has `key_count * n` numbers.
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
/// A track for an interned property id (see `anim_prop`).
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
/// The number of keys of a track (`values.length() / n`).
pub fn Track::key_count(self : Track) -> Int {
  if self.n <= 0 {
    0
  } else {
    self.values.length() / self.n
  }
}

///|
/// GSAP-style stagger description (C: `BKStagger`): `from` is `"start"`,
/// `"center"`, `"end"`, `"edges"`, `"random"` or an index, `axis` is `"x"` /
/// `"y"` with a `grid_rows` x `grid_cols` grid (0: a line, -1: auto), and
/// `amount` (total) wins over `each` when non-zero.
pub(all) struct Stagger {
  /// Delay between consecutive targets in seconds (used when `amount` is `0`).
  each : Double
  /// Total spread time in seconds (wins over `each` when non-zero).
  amount : Double
  /// Origin keyword: `"start"`, `"center"`, `"end"`, `"edges"`, `"random"`, `"index"` (`""` = start).
  from : String
  /// 0-based origin index (used when `from == "index"` or `from_index > 0`; `-1` default).
  from_index : Int
  /// Grid row count (`0` = single line, `-1` = auto from count).
  grid_rows : Int
  /// Grid column count (`0` = single line, `-1` = auto from count).
  grid_cols : Int
  /// Grid axis to measure along: `"x"` or `"y"` (`""` = Euclidean distance).
  axis : String
  /// Easing curve shaping the stagger spread (default `Ease::linear()`).
  ease : Ease
}

///|
/// Builds a `Stagger` config (`from = ""` means start; `ease` defaults to linear).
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
/// C: `void BK_stagger(const BKStagger * s, int count, double * r_offsets)`
///
/// The start offsets (seconds) of `count` targets.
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
/// A running (or placed) tween, timeline or callback (C: `BKMotion`). The
/// handle owns one reference: `release` drops it; the engine's timeline may
/// keep a motion alive after its handle is released.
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
/// The underlying `@bui.Motion` handle (escape hatch).
pub fn Motion::raw(self : Motion) -> @bui.Motion {
  self.inner
}

///|
/// `true` while this handle still owns its motion reference.
pub fn Motion::is_owned(self : Motion) -> Bool {
  self.owned && self.inner.is_owned()
}

///|
/// C: `void BK_motion_retain(BKMotion * m)`
///
/// Retains one extra reference on this motion, recorded in a separate owned
/// box so `release()` can drop it independently (works on borrowed handles too)
/// and GC finalizers release it even if `release()` is never called.
pub fn Motion::retain(self : Motion) -> Unit {
  match @bui.motion_retain_new_box(self.inner) {
    Some(b) => self.extra.push(b)
    None => ()
  }
}

///|
/// C: `void BK_motion_release(BKMotion * m)`
///
/// Drops one reference held by this handle: an extra reference from `retain`
/// first, otherwise this handle's base owned reference (`false` when none
/// remains, e.g. on a borrowed handle with no pending `retain`). The motion is
/// freed when no timeline or other hold keeps it.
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
/// C: `BKMotion * BK_tween(const BKAnimClass * cls, void * obj, const BKTrack * tracks, int ntracks, const BKMotionVars * vars)`
///
/// A tween of a kit node's properties (`"opacity"`, `"value"`, `"color"`,
/// `"backgroundColor"`, ... — see `anim_node_has`). `vars` defaults to
/// `MotionVars::new()`; `on` receives the motion's events (`@bui.BK_EV_MOTION_*`).
/// Returns `None` for empty or inconsistent tracks.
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
/// C: `BKMotion * BK_timeline(const BKMotionVars * vars)`
///
/// A timeline: motions are placed into it with `timeline_add`, `timeline_call`
/// and `timeline_label`.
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
/// C: `double BK_timeline_add(BKMotion * tl, BKMotion * child, const char * position)`
///
/// Places `child` at `position` (GSAP's position parameter: `"1.5"`,
/// `"+=0.5"`, `"-=0.5"`, `"<"`, `">"`, `"label"`, `"label+=1"`, `"50%"`, `""`
/// = the end). Returns the start time, or -1 for a bad position.
pub fn timeline_add(tl : Motion, child : Motion, position? : String) -> Double {
  @bui.timeline_add(tl.inner, child.inner, position.unwrap_or(""))
}

///|
/// C: `double BK_timeline_label(BKMotion * tl, const char * name, const char * position)`
///
/// Places a label at `position`; returns its time or -1 for a bad position.
pub fn timeline_label(tl : Motion, name : String, position? : String) -> Double {
  @bui.timeline_label(tl.inner, name, position.unwrap_or(""))
}

///|
/// C: `double BK_timeline_call(BKMotion * tl, BKMotionFn fn, void * data, void (*free_data)(void *), const char * position)`
///
/// Places a callback at `position` (gsap's `call()`); returns its time or -1.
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
/// C: `double BK_timeline_label_time(const BKMotion * tl, const char * name)`
///
/// The time of label `name`, or a negative value when there is none.
pub fn timeline_label_time(tl : Motion, name : String) -> Double {
  @bui.timeline_label_time(tl.inner, name)
}

///|
/// C: `void BK_motion_play(BKMotion * m)`
pub fn Motion::play(self : Motion) -> Unit {
  @bui.motion_play(self.inner)
}

///|
/// C: `void BK_motion_pause(BKMotion * m)`
pub fn Motion::pause(self : Motion) -> Unit {
  @bui.motion_pause(self.inner)
}

///|
/// C: `void BK_motion_resume(BKMotion * m)`
pub fn Motion::resume(self : Motion) -> Unit {
  @bui.motion_resume(self.inner)
}

///|
/// C: `void BK_motion_reverse(BKMotion * m)`
pub fn Motion::reverse(self : Motion) -> Unit {
  @bui.motion_reverse(self.inner)
}

///|
/// C: `void BK_motion_restart(BKMotion * m)`
pub fn Motion::restart(self : Motion) -> Unit {
  @bui.motion_restart(self.inner)
}

///|
/// C: `int BK_motion_seek(BKMotion * m, double time)`
pub fn Motion::seek(self : Motion, time : Double) -> Bool {
  @bui.motion_seek(self.inner, time) != 0
}

///|
/// C: `int BK_motion_set_progress(BKMotion * m, double progress)`
pub fn Motion::set_progress(self : Motion, progress : Double) -> Bool {
  @bui.motion_set_progress(self.inner, progress) != 0
}

///|
/// C: `int BK_motion_set_total_progress(BKMotion * m, double progress)`
pub fn Motion::set_total_progress(self : Motion, progress : Double) -> Bool {
  @bui.motion_set_total_progress(self.inner, progress) != 0
}

///|
/// C: `int BK_motion_set_time_scale(BKMotion * m, double scale)`
pub fn Motion::set_time_scale(self : Motion, scale : Double) -> Bool {
  @bui.motion_set_time_scale(self.inner, scale) != 0
}

///|
/// C: `void BK_motion_complete(BKMotion * m)`
pub fn Motion::complete(self : Motion) -> Unit {
  @bui.motion_complete(self.inner)
}

///|
/// C: `void BK_motion_kill(BKMotion * m)`
pub fn Motion::kill(self : Motion) -> Unit {
  @bui.motion_kill(self.inner)
}

///|
/// C: `int BK_motion_is_active(const BKMotion * m)`
pub fn Motion::is_active(self : Motion) -> Bool {
  @bui.motion_is_active(self.inner) != 0
}

///|
/// C: `int BK_motion_paused(const BKMotion * m)`
pub fn Motion::paused(self : Motion) -> Bool {
  @bui.motion_paused(self.inner) != 0
}

///|
/// C: `int BK_motion_reversed(const BKMotion * m)`
pub fn Motion::reversed(self : Motion) -> Bool {
  @bui.motion_reversed(self.inner) != 0
}

///|
/// C: `double BK_motion_time(const BKMotion * m)`
pub fn Motion::time(self : Motion) -> Double {
  @bui.motion_time(self.inner)
}

///|
/// C: `double BK_motion_total_time(const BKMotion * m)`
pub fn Motion::total_time(self : Motion) -> Double {
  @bui.motion_total_time(self.inner)
}

///|
/// C: `double BK_motion_duration(const BKMotion * m)`
pub fn Motion::duration(self : Motion) -> Double {
  @bui.motion_duration(self.inner)
}

///|
/// C: `double BK_motion_total_duration(const BKMotion * m)`
pub fn Motion::total_duration(self : Motion) -> Double {
  @bui.motion_total_duration(self.inner)
}

///|
/// C: `double BK_motion_progress(const BKMotion * m)`
pub fn Motion::progress(self : Motion) -> Double {
  @bui.motion_progress(self.inner)
}

///|
/// C: `double BK_motion_time_scale(const BKMotion * m)`
pub fn Motion::time_scale(self : Motion) -> Double {
  @bui.motion_time_scale(self.inner)
}

///|
/// C: `float BK_motion_velocity(const BKMotion * m, int prop)`
pub fn Motion::velocity(self : Motion, prop : Int) -> Double {
  @bui.motion_velocity(self.inner, prop).to_double()
}

// ---- clock and engine state ------------------------------------------------

///|
/// C: `int BK_anim_available(void)`
pub fn anim_available() -> Bool {
  @bui.anim_available() != 0
}

///|
/// C: `int BK_anim_tick(double now)`
///
/// Advances every motion to `now` (seconds); returns whether anything is
/// still animating. The kit's frames tick the clock themselves by default.
pub fn anim_tick(now : Double) -> Bool {
  @bui.anim_tick(now) != 0
}

///|
/// C: `int BK_anim_active(void)`
pub fn anim_active() -> Bool {
  @bui.anim_active() != 0
}

///|
/// C: `void BK_anim_exit(void)`
///
/// Frees every motion and the pools (tests and exit; held motions become
/// invalid).
pub fn anim_exit() -> Unit {
  @bui.anim_exit()
}

///|
/// C: `void BK_anim_set_host_clock(int on)`
///
/// `true`: the host calls `anim_tick` itself instead of the kit's frames.
pub fn anim_set_host_clock(on : Bool) -> Unit {
  @bui.anim_set_host_clock(if on { 1 } else { 0 })
}

///|
/// C: `int BK_anim_host_clock(void)`
pub fn anim_host_clock() -> Bool {
  @bui.anim_host_clock() != 0
}

///|
/// C: `void BK_anim_set_clock(double (*now)(void))`
///
/// The clock `anim_tick` reads when frames stop while nothing animates.
pub fn anim_set_clock(now : (() -> Double)?) -> Unit {
  @bui.anim_set_clock(now)
}

///|
/// C: `void BK_anim_set_wake(void (*wake)(void *data), void *data)`
///
/// Called when a motion starts or resumes so the host draws frames again.
pub fn anim_set_wake(wake : (() -> Unit)?) -> Unit {
  @bui.anim_set_wake(wake)
}

///|
/// C: `void BK_anim_set_reduced_motion(int on)`
///
/// Reduced motion: transforms and layout jump to their end; opacity and
/// colours still animate.
pub fn anim_set_reduced_motion(on : Bool) -> Unit {
  @bui.anim_set_reduced_motion(if on { 1 } else { 0 })
}

///|
/// C: `int BK_anim_reduced_motion(void)`
pub fn anim_reduced_motion() -> Bool {
  @bui.anim_reduced_motion() != 0
}

///|
/// C: `void BK_anim_set_time_scale(double scale)`
///
/// Every motion's speed.
pub fn anim_set_time_scale(scale : Double) -> Unit {
  @bui.anim_set_time_scale(scale)
}

///|
/// C: `void BK_anim_set_lag_smoothing(double threshold, double adjusted)`
///
/// A frame later than `threshold` seconds counts as `adjusted` (threshold 0
/// turns it off).
pub fn anim_set_lag_smoothing(threshold : Double, adjusted : Double) -> Unit {
  @bui.anim_set_lag_smoothing(threshold, adjusted)
}

///|
/// C: `void BK_anim_kill_target(void * obj, int prop)`
///
/// Stops and forgets every motion of a kit node (`prop` < 0: all of them).
pub fn anim_kill_target(node : Node, prop? : Int) -> Unit {
  @bui.anim_kill_target(@bui.node_addr(node.inner), prop.unwrap_or(-1))
}
