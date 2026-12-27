// `@ext` effects and render targets: `ShaderEffect`, `Fx` helpers,
// `RenderTarget` / `GpuTarget` wrappers over the kit GPU/effect APIs.

///|
/// A registered `vec4 effect(vec2 p)` shader program (wraps `@kit.Effect` over a C `BUI_effect_*` id).
///
/// Ownership and lifetime:
/// - `ShaderEffect` owns its effect id, but the wrapper contains only integer ids and has **no automatic finalizer**:
///   call `free()` explicitly on the thread that draws to release the C effect (otherwise it leaks until process exit).
/// - Creation via `ShaderEffect::new` validates arguments only -- GLSL/HLSL compilation is deferred until the first GPU draw.
/// - Effect ids are never reused after freeing, and `free()` is idempotent at the C level.
///
/// Example:
/// ```mbt nocheck
/// let src = "vec4 effect(vec2 p) { vec2 uv = p / box_size; return vec4(uv.x * U[0], uv.y, 1.0 - uv.y, 1.0); }"
/// match ShaderEffect::new("tint", src, inputs=0, floats=1) {
///   Ok(eff) => {
///     let raster = @kit.Raster::new(64, 64).unwrap()
///     let _ = eff.error()
///     let _ = Fx::draw_with_fallback(
///       raster,
///       eff,
///       0.0,
///       0.0,
///       64.0,
///       64.0,
///       fallback=@kit.Rgba::rgb(0.2, 0.3, 0.4),
///       floats=[0.75],
///     )
///     eff.free()
///     let _ = raster.free()
///     ()
///   }
///   Err(msg) => ignore(msg)
/// }
/// ()
/// ```
pub struct ShaderEffect {
  priv effect : @kit.Effect
}

///|
/// Registers a shader effect (`BUI_effect_create` via `@kit.Effect::new`) and returns `Ok(effect)` or `Err(message)`.
///
/// `name` identifies the effect in logs (any string). `source` is the portable GLSL-like dialect defining `vec4 effect(vec2 p)`.
/// `inputs` (default `0`) declares the number of texture samplers (`0..8`) and `floats` (default `0`) declares the number of
/// `float U[...]` uniforms (`0..256`) in the interface. `source` must be non-empty and at most 64 KiB (`BUI_EFFECT_MAX_SOURCE` = 65536 bytes);
/// `Err` is returned immediately when `source` is empty or over 64 KiB or `inputs`/`floats` is outside its allowed range.
///
/// Shader dialect (see `gpu/intern/gpu_effect.c` and `GPU_raster.h`):
/// - `p : vec2`: pixel position **inside the drawn box in pixels** (pixel centres at `.5`, so range roughly `0..w` by `0..h` -- not `0..1` normalized).
/// - `box_size : vec2`: drawn box size in pixels; normalize UVs with `p / box_size`.
/// - `U[i] : float`: uniform values from `floats` (`i` in `0..n_floats`).
/// - `input_color(i, texel)` / `input_raw(i, texel)` / `input_load(i, texel)`: sample input texture `i` at **texel coordinates** (use `uv * input_size(i)`,
///   not bare `0..1` UVs); `input_color` is bilinear, edge-clamped and premultiplied, `input_raw` skips premultiplying (data/render targets), `input_load` fetches the exact texel without filtering.
/// - `input_size(i) : vec2`: input texture `i` size in texels.
/// - Return value must be **premultiplied RGBA** (`rgb` multiplied by `a` for translucent pixels).
/// - Types `float`, `int`, `bool`, `vec2`/`vec3`/`vec4` (also `float2`/`float3`/`float4`); common GLSL built-ins (`mix`, `fract`, `clamp`, `smoothstep`,
///   `sin`, `cos`, `pow`, `length`, etc., `atan(y, x)` and `atan2`); no matrices or arrays other than `U`. HLSL reserved names (`line`, `sample`, ...) are rewritten automatically.
///
/// GPU compilation happens lazily on the first `draw`/`draw_to` on a GPU-attached raster; afterwards check `error()` for compiler/linker diagnostics.
/// Call on the thread that will draw the effect.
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
/// Returns the raw numeric effect id (`> 0`) used by BUI's effect registry.
///
/// Useful for `Canvas::effect(..., effect = eff.id(), ...)` and `Canvas::pass(..., effect = eff.id(), ...)`, which take raw integer effect ids.
/// The id stays valid until `free()` is called; after `free()` it is never recycled for a new effect (`draw` returns `false` and `error()` returns `None`).
pub fn ShaderEffect::id(self : ShaderEffect) -> Int {
  self.effect.id()
}

///|
/// Reads the last GPU compile/link log of this effect (`@kit.Effect::error` / `BUI_effect_error`).
///
/// Returns `Some("")` when compilation succeeded or no GPU renderer has tried compiling it yet (remember compilation is lazy until a GPU draw),
/// `Some(log)` containing compiler/linker error text when the last GPU attempt failed (in which case `draw`/`draw_to` returned `false` and drew nothing),
/// and `None` only when the effect id is not live (for example after `free()`). Borrowed read-only query.
pub fn ShaderEffect::error(self : ShaderEffect) -> String? {
  self.effect.error()
}

///|
/// Frees the underlying effect id (`@kit.Effect::free` / `BUI_effect_free`).
///
/// Returns `Unit`. Idempotent: freeing an already-freed or dead id is a harmless C no-op, and the integer id is never reused by later effects.
/// Must be called on the thread that drew the effect. Do not call `draw`/`draw_to` afterwards (`false`) and do not pass its `id()` to new canvas items.
pub fn ShaderEffect::free(self : ShaderEffect) -> Unit {
  self.effect.free()
}

///|
/// Draws `self` over rectangle `(x, y, w, h)` on `raster` (`raster.effect` / `BUI_raster_effect`).
///
/// `x`, `y`, `w`, `h` are in raster pixel coordinates and drawing respects `raster`'s current clip rectangle. `inputs` supplies up to 8
/// `@kit.Texture` values (extra entries beyond 8 are ignored; missing texture slots are padded with `0`; must match the `inputs` count declared at `new`).
/// `floats` supplies up to 256 uniform values (`U[0]` first; extra values ignored; fewer values than declared leave remaining uniforms at `0`).
///
/// Returns `true` only when the GPU renderer actually ran the effect. Returns `false` on a **software raster** (`raster` not attached to a GPU),
/// when no GPU shader compiler is available, or on shader compile failure -- and in the `false` case **nothing is drawn** (inspect `error()` for logs
/// and draw your own fallback, or use `Fx::draw_with_fallback`). The premultiplied RGBA output is blended into the raster with premultiplied source-over
/// (`ONE`, `INV_SRC_ALPHA`; `p` in pixels relative to `(x, y)`).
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
/// Draws `self` over the whole of `target` (`raster.effect_to` / `BUI_raster_effect_to`), writing straight to that offscreen texture.
///
/// The pass covers `0, 0, target_width, target_height` regardless of `raster`'s dimensions or clip: shader `p` spans the full target and
/// `box_size` equals the target's size. **Nothing is alpha-blended** -- the shader's returned RGBA replaces target texels as-is. `inputs` (up to 8
/// `@kit.Texture`s) and `floats` (up to 256 `U` values) work as in `draw`. `raster` supplies the rendering backend (`raster` must be GPU-attached).
///
/// Returns `true` when drawn on the GPU; returns `false` when `raster` has no GPU backend (software raster), `target` is dead, or shader compilation fails --
/// nothing is written to `target` in that case. Do not sample `target` itself in its own `inputs` (feedback loop); sample a previous pass's target instead.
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
/// An owned offscreen GPU render target (`@ext` wrapper over `@kit.Target` / a BUI texture id).
///
/// A render target is a texture that effects render into via `ShaderEffect::draw_to` or `clear`, then sample later as a `@kit.Texture` via `as_texture()`.
/// It has no CPU pixel array of its own (`BUI_texture_update` rejects targets and `pixels` is not on `RenderTarget` -- readback is via GPU/raster paths).
/// Like `ShaderEffect`, it wraps an integer id with **no automatic finalizer**: call `free()` explicitly when done. Not thread-safe; use on the draw thread.
///
/// Example:
/// ```mbt nocheck
/// let raster = @kit.Raster::new(32, 32).unwrap()
/// match RenderTarget::new(64, 64, format=@kit.TargetFormat::Rgba16f) {
///   Some(rt) => {
///     let _ = rt.clear(raster, @kit.Rgba::new(0.0, 0.0, 0.0, 1.0))
///     let src = "vec4 effect(vec2 p) { return vec4(p.x / box_size.x, 0.5, p.y / box_size.y, 1.0); }"
///     match ShaderEffect::new("rt_fill", src) {
///       Ok(eff) => {
///         let _ = eff.draw_to(raster, rt)
///         let tex = rt.as_texture()
///         ignore(tex)
///         eff.free()
///       }
///       Err(msg) => ignore(msg)
///     }
///     rt.free()
///   }
///   None => ()
/// }
/// let _ = raster.free()
/// ()
/// ```
pub struct RenderTarget {
  priv target : @kit.Target
}

///|
/// Creates a `w` x `h` render target texture (`BUI_target_create` via `@kit.Target::new`) with `format` (`@kit.TargetFormat::Rgba8` by default).
///
/// `format` options: `Rgba8` (8-bit RGBA, default), `Rgba16f` (16-bit float RGBA, HDR-friendly) or `Rgba32f` (32-bit float RGBA). `w` and `h` must be
/// positive and at most `16384` (`BUI_target_create` limit). The GPU texture contents start as transparent black.
///
/// Returns `Some(target)` on success (a target descriptor/texture id is registered in C even before a GPU device exists), or `None` when `w`/`h` is
/// outside `1..16384` or allocation fails. Note that `new` succeeding does not guarantee GPU drawing: `clear` and `ShaderEffect::draw_to` still return
/// `false` until called with a GPU-attached `raster`. Caller owns the target and must call `free()`; render targets cannot be updated from CPU bytes via `Texture::update`.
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
/// Returns the underlying `@kit.Target` handle (escape hatch for `@kit` APIs).
///
/// `Target` in `@kit` is a lightweight value wrapper around the texture id: it does not own a separate resource, and calling `.free()` on the returned
/// `@kit.Target` frees the **same** texture as `RenderTarget::free()`. Only use this to pass to `@kit` functions expecting `@kit.Target` (such as
/// `Raster::effect_to`); manage lifetime through one place (`RenderTarget`) so it is not freed twice while still in use.
pub fn RenderTarget::raw(self : RenderTarget) -> @kit.Target {
  self.target
}

///|
/// Returns the target's raw BUI texture id (`> 0` for a live target).
///
/// Also the value accepted as `target : Int` by `Canvas::pass` or as an entry of `effect_inputs` (`inputs : Array[Int]`) on `Canvas::effect`/`Canvas::pass`.
/// Becomes a stale/invalid id after `free()`.
pub fn RenderTarget::id(self : RenderTarget) -> Int {
  self.target.id()
}

///|
/// Returns the target as a `@kit.Texture` handle for sampling as an effect `inputs` entry.
///
/// The returned `Texture` wraps the **same texture id** as this target (no copy of texture data is made): pass it in `inputs=[tex]` to `ShaderEffect::draw`
/// or `draw_to` of a *different* pass. Lifetime warning: `Texture` is a value handle around the shared id -- do **not** call `tex.free()` on it (that would
/// free the target's texture prematurely); release lifetime once via `RenderTarget::free()` (or `GpuTarget::free()`). After the target is freed, `tex` is invalid.
pub fn RenderTarget::as_texture(self : RenderTarget) -> @kit.Texture {
  self.target.as_texture()
}

///|
/// Clears the whole target texture to `color` via `raster` (`raster.target_clear` / `BUI_raster_target_clear`).
///
/// Writes `color`'s four `Float` channels **exactly as given** -- no premultiplication and no `0..1` clamping are applied (`Rgba.r`, `g`, `b`, `a` passed raw).
/// `raster` must be a GPU-attached raster (`r->gpu` present in C). Returns `true` when the clear executed on GPU, or `false` on a software raster or dead target id.
pub fn RenderTarget::clear(
  self : RenderTarget,
  raster : @kit.Raster,
  color : @kit.Rgba
) -> Bool {
  raster.target_clear(self.target, color)
}

///|
/// Frees the target texture id (`@kit.Target::free` -> `BUI_texture_free`).
///
/// Releases the C texture entry and GPU storage (when the GPU device releases it). Idempotent in C: `BUI_texture_free` looks up the live texture and does nothing
/// if the id is already freed or stale. Invalidates any `@kit.Texture` obtained from `as_texture()` and any canvas item referencing `id()`. Call on the draw thread.
pub fn RenderTarget::free(self : RenderTarget) -> Unit {
  self.target.free()
}

///|
/// Owned GPU render target wrapper (`GpuTarget`) holding its own `RenderTarget` created by `GpuTarget::new`.
///
/// Note on naming: `GpuTarget` is not a view onto an existing target -- `GpuTarget::new` allocates a fresh target texture just like `RenderTarget::new`,
/// and this struct simply holds that owned `RenderTarget` and exposes `id`, `as_texture`, `clear` and `free`. `ShaderEffect::draw_to` takes a `RenderTarget`
/// (not a `GpuTarget`, and `GpuTarget` has no `raw()`), so prefer `RenderTarget` when you want `draw_to`; use `GpuTarget` for standalone target textures you
/// clear and sample via `as_texture()`. Like `RenderTarget`, it has no finalizer and must be freed explicitly on the draw thread.
pub struct GpuTarget {
  priv target : RenderTarget
}

///|
/// Creates a new owned `w` x `h` GPU render target (`Rgba8` by default, or `format`).
///
/// Forwards to `RenderTarget::new`: `w` and `h` must be in `1..16384`. Returns `Some(target)` when the target texture id was allocated, or `None` for
/// non-positive/oversized dimensions or allocation failure. Caller must call `free()` when done (`new` succeeding does not imply GPU `clear` works without a GPU-attached raster).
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
/// Returns the underlying render target's BUI texture id (`> 0` while live).
///
/// Useful as a raw texture id for `Canvas::pass` (`target` parameter) or canvas `inputs : Array[Int]` arrays. Invalid after `free()`.
pub fn GpuTarget::id(self : GpuTarget) -> Int {
  self.target.id()
}

///|
/// Returns the target as a `@kit.Texture` for sampling as an effect input (`inputs` array of `ShaderEffect::draw`).
///
/// Wraps the same texture id (no texture copy): pass in `inputs=[tex]` to `ShaderEffect::draw` on a GPU raster. Do not call `tex.free()` on this
/// borrowed-by-id `Texture` -- free once through `GpuTarget::free()`. Becomes invalid once `GpuTarget::free()` is called.
pub fn GpuTarget::as_texture(self : GpuTarget) -> @kit.Texture {
  self.target.as_texture()
}

///|
/// Clears the whole target texture to `color` using `raster` (no clamping or premultiplication of `color` channels).
///
/// Forwards to `RenderTarget::clear` (`BUI_raster_target_clear`). `raster` must be GPU-attached. Returns `true` when cleared on the GPU, or `false` on a software raster or dead target.
pub fn GpuTarget::clear(
  self : GpuTarget,
  raster : @kit.Raster,
  color : @kit.Rgba
) -> Bool {
  self.target.clear(raster, color)
}

///|
/// Frees the underlying render target texture id (`RenderTarget::free`).
///
/// Idempotent no-op on repeat calls (C `BUI_texture_free` ignores dead ids). Invalidates textures from `as_texture()` and any raw `id()` uses. Call on the draw thread.
pub fn GpuTarget::free(self : GpuTarget) -> Unit {
  self.target.free()
}

///|
/// Stateless namespace of convenience helpers for `vec4 effect(vec2 p)` shader programs (`Fx`).
///
/// `Fx` groups GLSL source generators (`solid_source`, `gradient_source`), compilation (`compile`), and fallback-aware drawing
/// (`draw_with_fallback`, `render`) so callers get deterministic output on both GPU and software rasters without writing fallback branches by hand.
/// Do not instantiate `Fx` (its fields are private and it holds no state) -- call `Fx::...` associated functions directly.
///
/// Example:
/// ```mbt nocheck
/// let raster = @kit.Raster::new(120, 40).unwrap()
/// let bg = @kit.Rgba::rgb(0.15, 0.16, 0.2)
/// let _ = Fx::render(
///   raster,
///   "sky",
///   Fx::gradient_source(0.3, 0.5, 1.0, 0.1, 0.15, 0.3),
///   0.0,
///   0.0,
///   120.0,
///   40.0,
///   fallback=bg,
/// )
/// let solid_src = Fx::solid_source(0.2, 0.6, 0.4, 1.0)
/// let _ = Fx::render(raster, "badge", solid_src, 10.0, 10.0, 40.0, 20.0, fallback=bg)
/// let _ = raster.free()
/// ()
/// ```
pub struct Fx {}

///|
/// Builds a `vec4 effect(vec2 p)` source string returning a constant **premultiplied** RGBA colour for every pixel of the box.
///
/// `r`, `g`, `b` are colour channels and `a` is opacity (conventionally `0.0..1.0` straight-alpha inputs). The helper multiplies RGB by `a` and emits
/// `vec4 effect(vec2 p) { return vec4(r*a, g*a, b*a, a); }` using `Double::to_string` on each computed channel (integral values such as `1.0` format as `"1"`,
/// which is valid inside `vec4(...)` constructors in both GLSL and HLSL). Alpha `a` itself is written unchanged (never premultiplied by itself), and no
/// clamping to `0..1` or normalization is applied. For `a = 1.0` the emitted RGB channels equal `(r, g, b)` unchanged (`r*1 == r`, etc.).
///
/// Premultiplication is required because `BUI_raster_effect` (`ShaderEffect::draw` / `Fx` draw helpers / `Canvas` effects) blends with **premultiplied source-over**
/// (`ONE`, `INV_SRC_ALPHA`), and the `effect` shader contract requires returning premultiplied RGBA.
/// Note that `ShaderEffect::draw_to` (`BUI_raster_effect_to`) stores shader output RGBA **verbatim** into target texels without blending: to write unmodified
/// (unpremultiplied or data) values into a render target, pass custom shader source returning the exact channels to store rather than this premultiplied helper.
/// Use with `Fx::compile`, `ShaderEffect::new`, `Fx::render` or `Canvas` source strings.
pub fn Fx::solid_source(r : Double, g : Double, b : Double, a : Double) -> String {
  "vec4 effect(vec2 p) { return vec4(" +
  (r * a).to_string() +
  ", " +
  (g * a).to_string() +
  ", " +
  (b * a).to_string() +
  ", " +
  a.to_string() +
  "); }"
}

///|
/// Builds a `vec4 effect(vec2 p)` source string interpolating RGB from `(r1, g1, b1)` to `(r2, g2, b2)` with alpha fixed at `1.0`.
///
/// Produces a vertical gradient over the full drawn box height: `float t = clamp(p.y / box_size.y, 0.0, 1.0);` normalizes box-local pixel position `p.y`
/// (pixel centers at `.5`, spanning roughly `0..box_size.y`) by box height `box_size.y`, so color1 is at the top (`t` near `0`) and color2 at the bottom
/// (`t` near `1`). `box_size` is provided by the shader prelude (`#define box_size (bui_box.zw)`) and `U` is already declared by the prelude as well, so the
/// generated source declares **no** `uniform` itself, uses no `U` floats and needs no `inputs` -- it works with `Fx::render`'s default `floats` and `Fx::compile`
/// defaults (`inputs=0, floats=0`). Alpha is opaque `1.0` (so straight and premultiplied RGB coincide). On a software raster `Fx::render` uses `fallback` and
/// ignores this source anyway.
pub fn Fx::gradient_source(
  r1 : Double,
  g1 : Double,
  b1 : Double,
  r2 : Double,
  g2 : Double,
  b2 : Double
) -> String {
  "vec4 effect(vec2 p) { float t = clamp(p.y / box_size.y, 0.0, 1.0); return vec4(" +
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
/// Compiles/registers a shader source into a `ShaderEffect` -- identical to `ShaderEffect::new`.
///
/// `name` labels the effect in logs; `source` is GLSL-like source defining `vec4 effect(vec2 p)`; `inputs` (`0..8`, default `0`) and `floats`
/// (`0..256`, default `0`) declare texture sampler and `U[...]` uniform counts. Returns `Ok(effect)` on accepted arguments (GPU compilation itself
/// still happens lazily on first GPU draw) or `Err(message)` for invalid arguments. Caller owns the returned `ShaderEffect` and must call `eff.free()` on the draw thread.
pub fn Fx::compile(
  name : String,
  source : String,
  inputs? : Int,
  floats? : Int
) -> Result[ShaderEffect, String] {
  ShaderEffect::new(name, source, inputs?=inputs, floats?=floats)
}

///|
/// Draws `effect` over `(x, y, w, h)` on `raster`, painting `fallback` when the GPU cannot run the effect.
///
/// Calls `effect.draw(raster, x, y, w, h, inputs?=inputs, floats?=floats)` first:
/// - Returns `true` when the GPU drew the effect (`fallback` is not touched).
/// - Returns `false` when `effect.draw` returned `false` (software raster, missing GPU compiler, or shader compile error -- `effect.error()` has logs):
///   if `fallback` is `Some(color)`, fills `(x, y, w, h)` with `color` using `raster.fill_rect` (normal raster blend); if `fallback` is `None`, draws nothing.
///   Either way returns `false`, so callers get a deterministic frame on both GPU and CPU and can still tell which path ran via the `Bool`.
///
/// Does not free `effect` -- caller retains ownership and reuses or frees it with `effect.free()`. Coordinates are raster pixels within `raster`'s clip.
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
/// One-shot convenience: register a temporary effect from `source`, draw it with software/compile fallback, and free the effect before returning.
///
/// Infers interface sizes from the optional arrays: `n_in = min(inputs.length(), 8)` and `n_fl = min(floats.length(), 256)`, then calls
/// `ShaderEffect::new(name, source, inputs=n_in, floats=n_fl)`. That means `U[...]` indices and `input_color(i, ...)` indices referenced by `source`
/// must fit inside the `inputs`/`floats` arrays you pass (if your shader reads `U[0]` unconditionally, pass `floats` with at least one element, e.g. `floats=[1.0]`).
/// - On `Ok(eff)`: calls `Fx::draw_with_fallback` and then `eff.free()` unconditionally (the temporary effect never leaks).
/// - On `Err(_)` (bad source/length): draws `fallback` into `(x, y, w, h)` if `fallback` is `Some`, and returns `false`.
///
/// Returns `true` only when the GPU drew the shader; `false` on software raster, compile error or registration failure (painting `fallback` when given).
/// Coordinates are raster pixels within `raster`'s clip. Good for one-off or infrequent draws; for per-frame draws prefer creating a `ShaderEffect` once and reusing it.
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
