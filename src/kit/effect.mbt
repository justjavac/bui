// GPU effects (C: BUI_effect_create/error/free, BUI_raster_effect,
// BUI_raster_effect_to, BUI_raster_target_clear; GLSL-like `vec4 effect(vec2 p)`).

///|
/// A registered application pixel shader (wraps a C `BUI_effect_*` registry id).
/// Create it once with `Effect::new`, draw it with `Raster::effect` or
/// `Raster::effect_to`, and release it explicitly with `Effect::free` on the
/// thread that draws.
///
/// Ownership: `Effect` is a small value handle (`id : Int`) with NO automatic
/// GC finalizer — forgetting `free()` leaks the registry entry until process
/// exit. Copying an `Effect` or calling `Effect::id` shares the same underlying
/// shader registration; `free()` invalidates every copy at once. Compiling the
/// shader program happens per GPU device on its first draw, not in `Effect::new`.
pub struct Effect {
  priv id : Int
}

///|
/// Registers an application pixel shader written in BUI's portable GLSL-like
/// dialect and returns its owned `Effect` handle (`Ok`, `id() > 0`), or `Err`
/// when registration fails. The shader interface (`inputs` textures and
/// `floats` uniforms) is fixed up front and nothing is compiled until a GPU
/// raster draws it.
///
/// Parameters and limits:
/// - `name`: diagnostic label copied into the registry (used in logs; any
///   string accepted, names need not be unique).
/// - `source`: shader source text of 1..65536 bytes inclusive (64 KiB maximum,
///   measured in bytes). Must define `vec4 effect(vec2 p)` where `p` is pixel
///   position inside the drawn box (pixel centers at `.5`, row 0 first).
/// - `inputs`: declared input texture count (`0..8`, default `0`;
///   `BUI_EFFECT_MAX_INPUTS` = 8).
/// - `floats`: declared uniform float count (`0..256`, default `0`;
///   `BUI_EFFECT_MAX_FLOATS` = 256), exposed as `float U[n_floats]`.
///
/// Built-ins available to `source`: `vec2 box_size` (draw box or target size in
/// pixels), `float U[n_floats]`, `input_color(i, texel)` (bilinear, edge-clamped,
/// premultiplied RGBA), `input_raw(i, texel)` (bilinear, not premultiplied, for
/// data targets), `input_load(i, texel)` (exact texel, no filtering) and
/// `input_size(i)` (`vec2` texel dimensions). Dialect types are `float`, `int`,
/// `bool`, `vec2`..`vec4` (plus `float2`..`float4`), with no matrices or arrays
/// other than `U`, plus standard GLSL math builtins (`mix`, `clamp`,
/// `smoothstep`, `sin`, `cos`, `pow`, `exp`, `log`, `atan2`, etc.).
///
/// Returns `Err(message)` when `source` is empty or over 65536 bytes, `inputs`
/// is outside `0..8`, `floats` is outside `0..256`, or the registry runs out of
/// slots (`> 65535` live effects) / memory. The `Err` text is a fixed argument
/// message, not a compiler diagnostic: syntax/type errors only surface later
/// from the GPU compiler via `Effect::error()` after a draw attempt on a GPU
/// raster. Registration itself works without a GPU device or window (software
/// rasters simply cannot draw effects).
///
/// Example:
/// ```mbt nocheck
/// let src = "vec4 effect(vec2 p) { float k = U[0]; return vec4(k, 0.0, 1.0 - k, 1.0); }"
/// match Effect::new("blue-tint", src, inputs=0, floats=4) {
///   Ok(eff) => {
///     let raw_id = eff.id()
///     ignore(raw_id)
///     match Raster::new(64, 64) {
///       Some(r) => {
///         let drawn = r.effect(eff, 0.0, 0.0, 64.0, 64.0, floats=[0.25])
///         if !drawn {
///           r.fill_rect(0.0, 0.0, 64.0, 64.0, Rgba::rgb(0.25, 0.0, 0.75))
///         }
///         match eff.error() {
///           Some(log) => ignore(log)
///           None => ()
///         }
///         eff.free()
///         let _ = r.free()
///       }
///       None => eff.free()
///     }
///   }
///   Err(msg) => {
///     ignore(msg)
///     ()
///   }
/// }
/// ()
/// ```
///
/// C: `int BUI_effect_create(const char * name, const char * source, int n_inputs, int n_floats)`
pub fn Effect::new(
  name : String,
  source : String,
  inputs? : Int,
  floats? : Int
) -> Result[Effect, String] {
  let n_inputs = inputs.unwrap_or(0)
  let n_floats = floats.unwrap_or(0)
  let id = @bui.effect_create(name, source, n_inputs, n_floats)
  if id <= 0 {
    Err(
      "effect_create rejected the arguments (empty or >64KiB source, inputs outside 0..8, floats outside 0..256)",
    )
  } else {
    Ok({ id })
  }
}

///|
/// The raw C effect registry id (an `Int` `> 0` for effects returned by
/// `Effect::new`). The id encodes a slot and a serial number so a stale id is
/// not mistaken for a newer effect reusing the slot; do not assume ids are
/// contiguous. Pass it to low-level `@bui` effect functions that take an
/// integer `effect` id (such as `@bui.raster_effect`).
///
/// Ownership stays with the `Effect` registry entry: this getter neither
/// retains nor frees anything, and it still returns the same integer after
/// `Effect::free()` (after which the id is no longer live).
pub fn Effect::id(self : Effect) -> Int {
  self.id
}

///|
/// Returns the compile/link log of the most recent GPU compile attempt for
/// this effect: `Some("")` while the id is live and no GPU renderer has tried
/// compiling it yet or the last compile succeeded; `Some(log)` with non-empty
/// compiler/linker text (trailing spaces/newlines trimmed) after a failed
/// compile or pipeline build; and `None` when `self.id()` is not a live effect
/// id (never registered, already `Effect::free()`d, or a stale serial).
///
/// Nothing is compiled on a software raster, so `error()` stays `Some("")`
/// there even though `Raster::effect` returns `false`. On a GPU raster, check
/// `error()` when a draw returns `false` to see why the shader failed (a draw
/// can also return `false` on GPU without a shader error, e.g. feedback loop or
/// non-target destination for `effect_to`).
///
/// C: `const char * BUI_effect_error(int id)`
pub fn Effect::error(self : Effect) -> String? {
  @bui.effect_error(self.id)
}

///|
/// Unregisters and frees the underlying C effect (`BUI_effect_free`): releases
/// the registry slot, its stored name/source/log and marks compiled programs
/// on GPU devices for cleanup on their next sweep. Call on the thread that
/// draws, after the frame using the effect has finished recording.
///
/// Safe to call more than once (and on stale ids): freeing an already-freed or
/// unknown id is a no-op, and the serial number prevents freeing a newer
/// effect that reused the slot. `self` and every copy sharing its id become
/// dead immediately: `error()` returns `None` and `Raster::effect` /
/// `Raster::effect_to` return `false` for it, while `id()` still returns the
/// old raw integer. Does not free any `Texture` or `Target` inputs.
///
/// C: `void BUI_effect_free(int id)`
pub fn Effect::free(self : Effect) -> Unit {
  @bui.effect_free(self.id)
}

///|
fn effect_inputs_array(inputs : Array[Texture]) -> FixedArray[Int] {
  let arr : FixedArray[Int] = FixedArray::make(8, 0)
  let n = if inputs.length() > 8 { 8 } else { inputs.length() }
  for i = 0; i < n; i = i + 1 {
    arr[i] = inputs[i].id
  }
  arr
}

///|
fn effect_floats_array(floats : Array[Double]) -> (FixedArray[Float], Int) {
  let n = if floats.length() > 256 { 256 } else { floats.length() }
  if n == 0 {
    let empty : FixedArray[Float] = [0.0]
    return (empty, 0)
  }
  let arr : FixedArray[Float] = FixedArray::make(n, 0.0)
  for i = 0; i < n; i = i + 1 {
    arr[i] = Float::from_double(floats[i])
  }
  (arr, n)
}

///|
/// Records a GPU pixel-shader draw of `effect` over the axis-aligned pixel box
/// `(x, y, w, h)` on this raster and returns whether it was recorded.
///
/// Units and box: `x`, `y`, `w`, `h` are pixel coordinates and sizes (Doubles
/// converted to C floats), clipped against the raster's current clip
/// rectangle. `p` inside `effect(vec2 p)` is relative to the box origin with
/// pixel centers at `.5` and `box_size` is `(w, h)`. The shader returns
/// premultiplied RGBA for frame draws. Draw during the raster's frame on the
/// drawing thread, like other `Raster` draw calls.
///
/// Inputs and uniforms: `inputs` (default `[]`) supplies the BUI `Texture`
/// handles (including `Target::as_texture()` values) for the input textures
/// declared by `Effect::new(inputs: ...)`; the wrapper copies at most the first
/// 8 ids into a fixed 8-slot array (extra entries beyond index 7 are ignored
/// and unsupplied slots up to 8 are `0`), and C reads the first `n_inputs`
/// slots declared at effect creation — pass at least that many textures for
/// defined input sampling. `floats` (default `[]`) supplies `U[]` uniform
/// values (converted to C `float`); the wrapper passes at most the first 256
/// values and C reads `min(provided, declared floats)` values, zero-filling
/// any remaining declared `U[]` elements. Passing `floats` never changes the
/// declared uniform count.
///
/// Return value and fallback: `true` only when the draw was recorded for the
/// GPU (`r->gpu` active and backend accepted the pass). Returns `false` with
/// nothing drawn — so the caller must draw its own CPU/fallback appearance —
/// when: `self` is a software raster (`!is_gpu()`, which includes `Raster::new`
/// before any `gpu_attach`), `w <= 0` or `h <= 0` or the box misses the clip,
/// `effect` was freed or invalid, the shader failed to compile/link or build
/// its pipeline (`effect.error()` holds the log), input/target device objects
/// could not be made, or the build/backend has no GPU effect support (C stub
/// returns 0). A GPU driver/compiler failure latches `failed` for that
/// effect+device pair, so subsequent draws with it also return `false`.
///
/// C: `int BUI_raster_effect(BuiRaster * r, float x, float y, float w, float h, int effect, const int inputs[BUI_EFFECT_MAX_INPUTS], const float * floats, int n_floats)`
pub fn Raster::effect(
  self : Raster,
  effect : Effect,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  inputs? : Array[Texture],
  floats? : Array[Double]
) -> Bool {
  let ins = effect_inputs_array(inputs.unwrap_or([]))
  let (fl, n) = effect_floats_array(floats.unwrap_or([]))
  @bui.raster_effect(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    effect.id,
    ins,
    fl,
    n,
  ) != 0
}

///|
/// Records a GPU pass that draws `effect` over all of `target` instead of the
/// raster's frame, sampling `inputs` and `floats`, and returns whether the
/// pass was recorded.
///
/// Target and shader output: `target` must be a live render target created by
/// `Target::new` (a `Target` wrapping a plain `Texture` id via raw handles is
/// rejected because it is not a render target). The whole target `(0, 0, w, h)`
/// is drawn: `p` is pixel position inside `target` (row 0 first, centers at
/// `.5`) and `box_size` is the target's size. Nothing is blended and the shader
/// result is written to `target` as-is: not premultiplied, and not clamped for
/// `TargetFormat::Rgba16f`/`Rgba32f` float formats (RGBA8 storage quantizes to
/// 8 bits). Target contents stay on the device until overwritten, cleared or
/// the device is released.
///
/// Inputs, uniforms and feedback rule: `inputs` (default `[]`) and `floats`
/// (default `[]`) follow the same 8-texture / 256-float wrapper caps and
/// `n_inputs`/`n_floats` declared-count rules as `Raster::effect` (here inputs
/// may also be other render targets via `as_texture()`). A pass must not
/// sample the target it draws into: returns `false` if any `inputs[k]` for
/// `k < declared n_inputs` equals `target.id()`. Ping-pong between two targets
/// across separate passes for feedback; passes execute in frame order with
/// other draws so a target filled earlier in the frame is sampled with its new
/// contents. Keep `target` and input textures alive until the frame's GPU work
/// has been submitted/presented before freeing them.
///
/// Returns `false` (nothing drawn) when `self` is a software raster, `target`
/// is not a live render target or its device framebuffer could not be created,
/// `effect` is dead or failed to compile (`effect.error()`), the pass samples
/// its own target, allocation fails, or GPU effects are unsupported in this
/// build. Callers needing a CPU fallback must run one when this returns
/// `false`.
///
/// Example:
/// ```mbt nocheck
/// let src = "vec4 effect(vec2 p) { return input_raw(0, p) * U[0]; }"
/// match Effect::new("decay-pass", src, inputs=1, floats=1) {
///   Ok(eff) => {
///     let r = Raster::new(32, 32).unwrap()
///     let a = Target::new(32, 32, format=TargetFormat::Rgba16f).unwrap()
///     let b = Target::new(32, 32, format=TargetFormat::Rgba16f).unwrap()
///     let cleared = r.target_clear(a, Rgba::new(0.0, 0.0, 0.0, 1.0))
///     let pass1 = r.effect_to(b, eff, inputs=[a.as_texture()], floats=[0.5])
///     let pass2 = r.effect_to(a, eff, inputs=[b.as_texture()], floats=[0.5])
///     ignore((cleared, pass1, pass2))
///     eff.free()
///     a.free()
///     b.free()
///     let _ = r.free()
///   }
///   Err(msg) => ignore(msg)
/// }
/// ()
/// ```
///
/// C: `int BUI_raster_effect_to(BuiRaster * r, int target, int effect, const int inputs[BUI_EFFECT_MAX_INPUTS], const float * floats, int n_floats)`
pub fn Raster::effect_to(
  self : Raster,
  target : Target,
  effect : Effect,
  inputs? : Array[Texture],
  floats? : Array[Double]
) -> Bool {
  let ins = effect_inputs_array(inputs.unwrap_or([]))
  let (fl, n) = effect_floats_array(floats.unwrap_or([]))
  @bui.raster_effect_to(self.inner, target.id, effect.id, ins, fl, n) != 0
}

///|
/// Records filling all of render `target` with `rgba` on the GPU and returns
/// whether the operation was accepted.
///
/// `rgba` supplies four straight channel values (`r`, `g`, `b`, `a`, converted
/// from `Double` to C `float`): nothing is premultiplied or clamped by the
/// call (float formats `Rgba16f`/`Rgba32f` store values outside `0..1` as-is;
/// `Rgba8` stores 8-bit channels). Recorded in order with other frame passes,
/// so clears and effect passes compose in submission order.
///
/// Returns `true` when queued on a GPU raster for a live render `target`;
/// `false` (nothing drawn) on a software raster (`!is_gpu()`), for an invalid,
/// freed or non-target `target` id, or when GPU targets are unsupported by the
/// build/backend. Draw on the raster's drawing thread during the frame.
///
/// C: `int BUI_raster_target_clear(BuiRaster * r, int target, const float rgba[4])`
pub fn Raster::target_clear(self : Raster, target : Target, rgba : Rgba) -> Bool {
  @bui.raster_target_clear(self.inner, target.id, rgba.to_floats()) != 0
}
