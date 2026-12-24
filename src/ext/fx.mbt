// `@ext` effects and render targets: `ShaderEffect`, `Fx` helpers,
// `RenderTarget` / `GpuTarget` wrappers over the kit GPU/effect APIs.

///|
/// A registered `vec4 effect(vec2 p)` shader program (wraps `@kit.Effect`).
pub struct ShaderEffect {
  priv effect : @kit.Effect
}

///|
/// Registers a shader effect: `name` identifies it in logs, `source` is the
/// GLSL-like `vec4 effect(vec2 p)` source, `inputs` (0..8 textures) and
/// `floats` (0..256 `U[n_floats]` values) declare its interface.
pub fn ShaderEffect::new(
  name : String,
  source : String,
  inputs? : Int,
  floats? : Int
) -> Result[ShaderEffect, String] {
  match @kit.Effect::new(name, source, inputs?=inputs, floats?=floats) {
    Ok(e) => Ok({ effect: e })
    Err(msg) => Err(msg)
  }
}

///|
/// The raw effect id (> 0).
pub fn ShaderEffect::id(self : ShaderEffect) -> Int {
  self.effect.id()
}

///|
/// Last compile/link log (`None` for a dead effect id, `""` when fine).
pub fn ShaderEffect::error(self : ShaderEffect) -> String? {
  self.effect.error()
}

///|
/// Frees the effect id.
pub fn ShaderEffect::free(self : ShaderEffect) -> Unit {
  self.effect.free()
}

///|
/// Draws the effect over `(x, y, w, h)` on `raster`. Returns `true` when a
/// GPU rendered it; `false` on the software raster (draw a fallback).
pub fn ShaderEffect::draw(
  self : ShaderEffect,
  raster : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  inputs? : Array[@kit.Texture],
  floats? : Array[Double]
) -> Bool {
  raster.effect(self.effect, x, y, w, h, inputs?=inputs, floats?=floats)
}

///|
/// Draws the effect into `target` (nothing is blended).
pub fn ShaderEffect::draw_to(
  self : ShaderEffect,
  raster : @kit.Raster,
  target : RenderTarget,
  inputs? : Array[@kit.Texture],
  floats? : Array[Double]
) -> Bool {
  raster.effect_to(target.raw(), self.effect, inputs?=inputs, floats?=floats)
}

///|
/// A GPU/offscreen render target (wraps `@kit.Target`, a texture id).
pub struct RenderTarget {
  priv target : @kit.Target
}

///|
/// Creates a `w` x `h` render target (`Rgba8` by default).
pub fn RenderTarget::new(
  w : Int,
  h : Int,
  format? : @kit.TargetFormat
) -> RenderTarget? {
  match @kit.Target::new(w, h, format?=format) {
    Some(t) => Some({ target: t })
    None => None
  }
}

///|
/// The raw `@kit.Target` handle.
pub fn RenderTarget::raw(self : RenderTarget) -> @kit.Target {
  self.target
}

///|
/// The target's texture id.
pub fn RenderTarget::id(self : RenderTarget) -> Int {
  self.target.id()
}

///|
/// The target as a `@kit.Texture` (for sampling as an effect input).
pub fn RenderTarget::as_texture(self : RenderTarget) -> @kit.Texture {
  self.target.as_texture()
}

///|
/// Clears the target to `(r, g, b, a)` as given (no clamping/premultiplication).
pub fn RenderTarget::clear(
  self : RenderTarget,
  raster : @kit.Raster,
  color : @kit.Rgba
) -> Bool {
  raster.target_clear(self.target, color)
}

///|
/// Frees the target (its texture id).
pub fn RenderTarget::free(self : RenderTarget) -> Unit {
  self.target.free()
}

///|
/// A GPU render target view over `RenderTarget` (same underlying texture;
/// reads back through `RenderTarget::as_texture` / `Effect` inputs).
pub struct GpuTarget {
  priv target : RenderTarget
}

///|
/// Creates a `w` x `h` GPU render target view (`Rgba8` by default); returns `None` when the underlying target cannot be created.
pub fn GpuTarget::new(
  w : Int,
  h : Int,
  format? : @kit.TargetFormat
) -> GpuTarget? {
  match RenderTarget::new(w, h, format?=format) {
    Some(t) => Some({ target: t })
    None => None
  }
}

///|
/// Returns the underlying render target texture id.
pub fn GpuTarget::id(self : GpuTarget) -> Int {
  self.target.id()
}

///|
/// Returns the target as a `@kit.Texture` for sampling as an effect input.
pub fn GpuTarget::as_texture(self : GpuTarget) -> @kit.Texture {
  self.target.as_texture()
}

///|
/// Clears the whole target to `color` as given (no clamping or premultiplication); returns whether the clear was done.
pub fn GpuTarget::clear(
  self : GpuTarget,
  raster : @kit.Raster,
  color : @kit.Rgba
) -> Bool {
  self.target.clear(raster, color)
}

///|
/// Frees the underlying render target texture id.
pub fn GpuTarget::free(self : GpuTarget) -> Unit {
  self.target.free()
}

///|
/// Free-building helpers for `ShaderEffect` programs (mirrors the demos'
/// `vec4 effect(vec2 p)` convention).
pub struct Fx {}

///|
/// A solid-colour effect source.
pub fn Fx::solid_source(r : Double, g : Double, b : Double, a : Double) -> String {
  "vec4 effect(vec2 p) { return vec4(" +
  r.to_string() +
  ", " +
  g.to_string() +
  ", " +
  b.to_string() +
  ", " +
  a.to_string() +
  "); }"
}

///|
/// A vertical gradient effect source (colour `a` at the top to colour `b` at
/// the bottom).
pub fn Fx::gradient_source(
  r1 : Double,
  g1 : Double,
  b1 : Double,
  r2 : Double,
  g2 : Double,
  b2 : Double
) -> String {
  "vec4 effect(vec2 p) { float t = clamp(p.y, 0.0, 1.0); return vec4(" +
  r1.to_string() +
  " + (" +
  r2.to_string() +
  " - " +
  r1.to_string() +
  ") * t, " +
  g1.to_string() +
  " + (" +
  g2.to_string() +
  " - " +
  g1.to_string() +
  ") * t, " +
  b1.to_string() +
  " + (" +
  b2.to_string() +
  " - " +
  b1.to_string() +
  ") * t, 1.0); }"
}

///|
/// Compiles a source into a `ShaderEffect`.
pub fn Fx::compile(
  name : String,
  source : String,
  inputs? : Int,
  floats? : Int
) -> Result[ShaderEffect, String] {
  ShaderEffect::new(name, source, inputs?=inputs, floats?=floats)
}

///|
/// Draws `effect` over a rectangle; on a GPU it returns `true`. On the
/// software raster (or a compile failure) it paints `fallback` when given and
/// returns `false`, so callers get a deterministic frame either way.
pub fn Fx::draw_with_fallback(
  raster : @kit.Raster,
  effect : ShaderEffect,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  fallback? : @kit.Rgba,
  inputs? : Array[@kit.Texture],
  floats? : Array[Double]
) -> Bool {
  if effect.draw(raster, x, y, w, h, inputs?=inputs, floats?=floats) {
    return true
  }
  match fallback {
    Some(c) => raster.fill_rect(x, y, w, h, c)
    None => ()
  }
  false
}

///|
/// Draws a source string over a rectangle with a fallback colour; the
/// compiled effect is freed after the draw.
pub fn Fx::render(
  raster : @kit.Raster,
  name : String,
  source : String,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  fallback? : @kit.Rgba,
  inputs? : Array[@kit.Texture],
  floats? : Array[Double]
) -> Bool {
  let in_arr = inputs.unwrap_or([])
  let fl_arr = floats.unwrap_or([])
  let n_in = if in_arr.length() > 8 { 8 } else { in_arr.length() }
  let n_fl = if fl_arr.length() > 256 { 256 } else { fl_arr.length() }
  match ShaderEffect::new(name, source, inputs=n_in, floats=n_fl) {
    Ok(eff) => {
      let drawn = Fx::draw_with_fallback(
        raster,
        eff,
        x,
        y,
        w,
        h,
        fallback?=fallback,
        inputs?=inputs,
        floats?=floats,
      )
      eff.free()
      drawn
    }
    Err(_) => {
      match fallback {
        Some(c) => raster.fill_rect(x, y, w, h, c)
        None => ()
      }
      false
    }
  }
}
