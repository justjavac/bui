// GPU effects (C: BUI_effect_create/error/free, BUI_raster_effect,
// BUI_raster_effect_to, BUI_raster_target_clear; GLSL-like `vec4 effect(vec2 p)`).

///|
/// An application shader (C: `BUI_effect_create`): create it once with
/// `Effect::new`, draw with `Raster::effect` / `Raster::effect_to`, free it
/// with `Effect::free` on the thread that draws.
pub struct Effect {
  priv id : Int
}

///|
/// C: `int BUI_effect_create(const char * name, const char * source, int n_inputs, int n_floats)`
///
/// Registers an effect over GLSL-like source defining `vec4 effect(vec2 p)`
/// (see the "GPU effects" docs). `inputs` (0..8 textures) and `floats` (0..256
/// `U[n_floats]` values) declare the interface up front; nothing is compiled
/// until the first frame draws it. Returns `Err` for bad arguments (no
/// source, over 64 KiB, inputs/floats out of range).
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
/// The raw effect id (> 0).
pub fn Effect::id(self : Effect) -> Int {
  self.id
}

///|
/// C: `const char * BUI_effect_error(int id)`
///
/// The compile/link log of the last GPU attempt: `""` when it went fine or no
/// GPU renderer tried it yet; `None` for an id that is not live.
pub fn Effect::error(self : Effect) -> String? {
  @bui.effect_error(self.id)
}

///|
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
/// C: `int BUI_raster_effect(BuiRaster * r, float x, float y, float w, float h, int effect, const int inputs[BUI_EFFECT_MAX_INPUTS], const float * floats, int n_floats)`
///
/// Draws `effect` over `(x, y, w, h)` on the GPU, sampling `inputs` and
/// reading `floats`. Returns `true` when it was drawn; `false` when it cannot
/// run here (software raster, no compiler, compile error — see
/// `Effect::error`): nothing was drawn and the caller draws its fallback.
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
/// C: `int BUI_raster_effect_to(BuiRaster * r, int target, int effect, const int inputs[BUI_EFFECT_MAX_INPUTS], const float * floats, int n_floats)`
///
/// Draws `effect` over all of `target` (nothing is blended: the target takes
/// the shader's RGBA as it is). Returns `true` when it was drawn.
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
/// C: `int BUI_raster_target_clear(BuiRaster * r, int target, const float rgba[4])`
///
/// Fills all of `target` with `rgba` as given (nothing is premultiplied or
/// clamped). Returns whether it was done.
pub fn Raster::target_clear(self : Raster, target : Target, rgba : Rgba) -> Bool {
  @bui.raster_target_clear(self.inner, target.id, rgba.to_floats()) != 0
}
