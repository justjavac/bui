// Hand-written bindings: GPU_backend_sink.h entry points and custom MoonBit BuiGpuSink.
//
// C: GPU_backend_sink_set, GPU_backend_sink_get, GPU_viewport_size_set, BuiGpuSink

///|
/// Callback handlers for a custom `BuiGpuSink` render sink. Every handler is
/// optional: omitted handlers become `NULL` C function pointers in the
/// `BuiGpuSink` struct so callers skip them with their own NULL checks.
///
/// Units and values follow `GPU_backend_sink.h`: positions, sizes and rects are
/// pixels; colors are straight (non-premultiplied) RGBA floats in `0..1`. Array
/// and string arguments passed to handlers are fresh MoonBit values copied for
/// that call, so retaining them after the handler returns is safe. Handlers run
/// synchronously on the thread calling the rendering backend.
pub(all) struct GpuSinkOps {
  /// Called once before a batch of primitives with viewport `(width, height)` in pixels.
  begin_frame : ((Int, Int) -> Unit)?
  /// Clip rectangle `(x, y, w, h)` in pixels; width/height `<= 0` removes the clip.
  scissor : ((Int, Int, Int, Int) -> Unit)?
  /// Non-indexed triangles: `coords` is flat `[x0, y0, ...]` of length `2 * count`
  /// and `colors` is flat RGBA of length `4 * count` for `count` vertices.
  triangles : ((FixedArray[Float], FixedArray[Float], Int) -> Unit)?
  /// Line list: `coords` (length `2 * count`) and `colors` (length `4 * count`)
  /// for `count` vertices.
  lines : ((FixedArray[Float], FixedArray[Float], Int) -> Unit)?
  /// Points: `coords` (length `2 * count`), `colors` (length `4 * count`) for
  /// `count` vertices, drawn at point `size` in pixels.
  points : ((FixedArray[Float], FixedArray[Float], Int, Float) -> Unit)?
  /// Text at baseline `(x, y)` in pixels: `text`, glyph `size` in pixels and
  /// `rgba` of length 4 (`[r, g, b, a]` in `0..1`).
  text : ((Float, Float, String, Float, FixedArray[Float]) -> Unit)?
  /// Called once after a batch of primitives finishes.
  end_frame : (() -> Unit)?
}

///|
let gpu_sink_registry : Map[UInt64, GpuSinkOps] = Map([])

///|
let g_gpu_sink_next_token : Ref[UInt64] = Ref(1UL)

///|
let gpu_sink_tramps_ready : Ref[Bool] = Ref(false)

///|
extern "c" fn reg_gs_begin_frame(f : FuncRef[(UInt64, Int, Int) -> Unit]) -> Unit = "mb_register_gs_begin_frame"

///|
extern "c" fn reg_gs_scissor(f : FuncRef[(UInt64, Int, Int, Int, Int) -> Unit]) -> Unit = "mb_register_gs_scissor"

///|
extern "c" fn reg_gs_triangles(f : FuncRef[(UInt64, FixedArray[Float], FixedArray[Float], Int) -> Unit]) -> Unit = "mb_register_gs_triangles"

///|
extern "c" fn reg_gs_lines(f : FuncRef[(UInt64, FixedArray[Float], FixedArray[Float], Int) -> Unit]) -> Unit = "mb_register_gs_lines"

///|
extern "c" fn reg_gs_points(f : FuncRef[(UInt64, FixedArray[Float], FixedArray[Float], Int, Float) -> Unit]) -> Unit = "mb_register_gs_points"

///|
extern "c" fn reg_gs_text(f : FuncRef[(UInt64, Float, Float, UInt64, Float, FixedArray[Float]) -> Unit]) -> Unit = "mb_register_gs_text"

///|
extern "c" fn reg_gs_end_frame(f : FuncRef[(UInt64) -> Unit]) -> Unit = "mb_register_gs_end_frame"

///|
extern "c" fn mbx_custom_gpusink_new_ffi(token : UInt64, mask : Int) -> GpuSink = "mbx_custom_gpusink_new"

///|
extern "c" fn mbx_custom_gpusink_token_live_ffi(token : UInt64) -> Bool = "mbx_custom_gpusink_token_live"

///|
extern "c" fn mbx_gpu_backend_sink_set_ffi(sink_box : UInt64) -> Unit = "mbx_gpu_backend_sink_set"

///|
extern "c" fn mbx_gpu_backend_sink_get_ffi() -> GpuSink = "mbx_gpu_backend_sink_get"

///|
extern "c" fn mbx_gpu_viewport_size_set_ffi(width : Int, height : Int) -> Unit = "mbx_gpu_viewport_size_set"

///|
fn gs_tramp_begin_frame(token : UInt64, w : Int, h : Int) -> Unit {
  match gpu_sink_registry.get(token) {
    Some(ops) =>
      match ops.begin_frame {
        Some(f) => f(w, h)
        None => ()
      }
    None => ()
  }
}

///|
fn gs_tramp_scissor(token : UInt64, x : Int, y : Int, w : Int, h : Int) -> Unit {
  match gpu_sink_registry.get(token) {
    Some(ops) =>
      match ops.scissor {
        Some(f) => f(x, y, w, h)
        None => ()
      }
    None => ()
  }
}

///|
fn gs_tramp_triangles(token : UInt64, coords : FixedArray[Float], colors : FixedArray[Float], count : Int) -> Unit {
  match gpu_sink_registry.get(token) {
    Some(ops) =>
      match ops.triangles {
        Some(f) => f(coords, colors, count)
        None => ()
      }
    None => ()
  }
}

///|
fn gs_tramp_lines(token : UInt64, coords : FixedArray[Float], colors : FixedArray[Float], count : Int) -> Unit {
  match gpu_sink_registry.get(token) {
    Some(ops) =>
      match ops.lines {
        Some(f) => f(coords, colors, count)
        None => ()
      }
    None => ()
  }
}

///|
fn gs_tramp_points(token : UInt64, coords : FixedArray[Float], colors : FixedArray[Float], count : Int, size : Float) -> Unit {
  match gpu_sink_registry.get(token) {
    Some(ops) =>
      match ops.points {
        Some(f) => f(coords, colors, count, size)
        None => ()
      }
    None => ()
  }
}

///|
fn gs_tramp_text(token : UInt64, x : Float, y : Float, raw_text : UInt64, size : Float, rgba : FixedArray[Float]) -> Unit {
  match gpu_sink_registry.get(token) {
    Some(ops) =>
      match ops.text {
        Some(f) => f(x, y, cstr_from_raw(raw_text), size, rgba)
        None => ()
      }
    None => ()
  }
}

///|
fn gs_tramp_end_frame(token : UInt64) -> Unit {
  match gpu_sink_registry.get(token) {
    Some(ops) =>
      match ops.end_frame {
        Some(f) => f()
        None => ()
      }
    None => ()
  }
}

///|
fn gpu_sink_ensure_tramps() -> Unit {
  if gpu_sink_tramps_ready.val {
    return
  }
  gpu_sink_tramps_ready.val = true
  reg_gs_begin_frame(fn(token, w, h) { gs_tramp_begin_frame(token, w, h) })
  reg_gs_scissor(fn(token, x, y, w, h) { gs_tramp_scissor(token, x, y, w, h) })
  reg_gs_triangles(fn(token, co, col, n) { gs_tramp_triangles(token, co, col, n) })
  reg_gs_lines(fn(token, co, col, n) { gs_tramp_lines(token, co, col, n) })
  reg_gs_points(fn(token, co, col, n, sz) { gs_tramp_points(token, co, col, n, sz) })
  reg_gs_text(fn(token, x, y, raw, sz, rgba) { gs_tramp_text(token, x, y, raw, sz, rgba) })
  reg_gs_end_frame(fn(token) { gs_tramp_end_frame(token) })
}

///|
/// Drops callback handlers from the MoonBit registry for custom sink records
/// that C has already released, and prunes uninstalled dead C records.
fn gpu_sink_sweep_registry() -> Unit {
  let dead : Array[UInt64] = []
  for token, _ops in gpu_sink_registry {
    if !mbx_custom_gpusink_token_live_ffi(token) {
      dead.push(token)
    }
  }
  for token in dead {
    gpu_sink_registry.remove(token)
  }
}

///|
/// Builds a `GpuSinkOps` record with named optional handlers; omitted handlers
/// are `None` and produce `NULL` C function pointers.
pub fn GpuSinkOps::new(
  begin_frame? : (Int, Int) -> Unit,
  scissor? : (Int, Int, Int, Int) -> Unit,
  triangles? : (FixedArray[Float], FixedArray[Float], Int) -> Unit,
  lines? : (FixedArray[Float], FixedArray[Float], Int) -> Unit,
  points? : (FixedArray[Float], FixedArray[Float], Int, Float) -> Unit,
  text? : (Float, Float, String, Float, FixedArray[Float]) -> Unit,
  end_frame? : () -> Unit,
) -> GpuSinkOps {
  { begin_frame, scissor, triangles, lines, points, text, end_frame }
}

///|
/// C: `void GPU_backend_sink_set(const BuiGpuSink * sink)`
///
/// Installs the global render-backend sink (`None` passes `NULL` and restores
/// the pure null backend). Shares the same underlying global sink pointer as
/// `bui_set_render_sink`, so `bui_set_render_sink` and this function interoperate.
///
/// Upstream stores the C struct pointer without copying it. Custom sinks made
/// with `gpu_sink_new` keep their C struct and callbacks alive automatically
/// while installed globally, even if the MoonBit handle is dropped. When
/// passing a borrowed sink from `BUI_raster_sink`/`bui_get_render_sink`, the
/// caller must ensure its underlying owner outlives the installation.
pub fn gpu_backend_sink_set(sink : GpuSink?) -> Unit {
  gpu_sink_sweep_registry()
  match sink {
    Some(s) => mbx_gpu_backend_sink_set_ffi(gpusink_handle_id(s))
    None => mbx_gpu_backend_sink_set_ffi(0UL)
  }
}

///|
/// C: `const BuiGpuSink * GPU_backend_sink_get(void)`
///
/// Returns the currently installed global render sink as a **borrowed**
/// `GpuSink?` handle (`is_owned()` returns `false`; the underlying struct is
/// never freed through this handle). Returns `None` when the pure null backend
/// is active (no sink installed).
pub fn gpu_backend_sink_get() -> GpuSink? {
  gpu_sink_sweep_registry()
  gpusink_opt(mbx_gpu_backend_sink_get_ffi())
}

///|
/// C: `void GPU_viewport_size_set(int width, int height)`
///
/// Records the backend viewport size `(width, height)` in pixels for the
/// render sink layer.
pub fn gpu_viewport_size_set(width : Int, height : Int) -> Unit {
  mbx_gpu_viewport_size_set_ffi(width, height)
}

///|
/// Creates a custom `BuiGpuSink` from MoonBit `GpuSinkOps` and returns an
/// **owned** `GpuSink` handle (`is_owned()` is `true`).
///
/// Ownership and lifetime: keep the returned handle in a reference or rely on
/// global installation. Its heap-allocated C `BuiGpuSink` struct stays alive
/// while either (a) the handle box is still reachable or (b) the struct is the
/// currently installed global sink (`gpu_backend_sink_get()` equals it). Once
/// it is both uninstalled (`gpu_backend_sink_set(None)` or replaced by another
/// sink) and its handle garbage-collected, the C struct is freed and its
/// callbacks removed from the registry on a subsequent sweep/`gpu_sink_collect`.
/// Never manually free the C struct.
///
/// ```mbt nocheck
/// let tris : Array[Int] = []
/// let sink = @bui.gpu_sink_new(@bui.GpuSinkOps::new(
///   triangles=fn(_coords, _colors, count) { tris.push(count) },
/// ))
/// @bui.gpu_backend_sink_set(Some(sink))
/// // ... render through the backend that emits into the sink ...
/// @bui.gpu_backend_sink_set(None)
/// ```
pub fn gpu_sink_new(ops : GpuSinkOps) -> GpuSink {
  gpu_sink_ensure_tramps()
  gpu_sink_sweep_registry()
  let mut token = g_gpu_sink_next_token.val
  while gpu_sink_registry.contains(token) || token == 0UL {
    token = token + 1UL
  }
  g_gpu_sink_next_token.val = token + 1UL
  let mut mask = 0
  if ops.begin_frame is Some(_) {
    mask = mask | 1
  }
  if ops.scissor is Some(_) {
    mask = mask | 2
  }
  if ops.triangles is Some(_) {
    mask = mask | 4
  }
  if ops.lines is Some(_) {
    mask = mask | 8
  }
  if ops.points is Some(_) {
    mask = mask | 16
  }
  if ops.text is Some(_) {
    mask = mask | 32
  }
  if ops.end_frame is Some(_) {
    mask = mask | 64
  }
  let h = mbx_custom_gpusink_new_ffi(token, mask)
  gpu_sink_registry[token] = ops
  h
}

///|
/// Runs deferred cleanup of uninstalled, garbage-collected custom GPU sink C
/// records and removes their callback handlers from the registry. Called
/// automatically by `gpu_sink_new` and `gpu_backend_sink_set`; call manually
/// after detaching sinks for prompt reclamation. Custom sinks still installed
/// globally or still owned by a live handle are never freed by this call.
pub fn gpu_sink_collect() -> Unit {
  gpu_sink_sweep_registry()
}
