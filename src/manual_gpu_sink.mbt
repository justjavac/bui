// Hand-written bindings: GPU_backend_sink.h entry points and custom MoonBit BuiGpuSink.
//
// C: GPU_backend_sink_set, GPU_backend_sink_get, GPU_viewport_size_set, BuiGpuSink

///|
/// Callback handlers for a custom `BuiGpuSink` render sink created with
/// `gpu_sink_new`. Every handler is optional, and unlike `HostOps` omitted
/// (`None`) handlers become genuine `NULL` function pointers in the C
/// `BuiGpuSink` struct, so backend callers skip them with their own NULL
/// checks (and `gpu_sink_new` builds the C slot mask only from `Some` fields).
///
/// Units and values follow `GPU_backend_sink.h`:
/// - Positions, sizes and rects are in pixels; `coords` positions are in the
///   current 2D model space (equal to screen pixel coordinates when the model
///   matrix is identity). Note the null backend applies its current model
///   matrix to vertices before emitting them.
/// - Colors are **straight (non-premultiplied)** RGBA floats in `0.0..1.0`,
///   stored flat as `[r, g, b, a, ...]` in `colors`/`rgba`.
/// - All `FixedArray[Float]` and `String` arguments passed to your handlers are
///   freshly allocated MoonBit copies made for that call (text is decoded from
///   C UTF-8 into a new `String`), so keeping or mutating them after the handler
///   returns is completely safe — nothing borrowed from C is exposed here.
///
/// Handlers run synchronously on the thread calling into the rendering backend
/// (normally the main/drawing thread). Avoid re-entering kit/GPU drawing calls
/// from inside a handler. Custom sink C shims do not touch their C record again
/// after invoking a handler, but do main-thread cleanup (`gpu_sink_collect`,
/// detaching sinks) outside sink callbacks.
pub(all) struct GpuSinkOps {
  /// Called once before a batch of primitives with viewport `(width, height)`
  /// in pixels, when emitted by the backend driving the sink. Not every
  /// backend emits frame brackets (upstream's built-in null backend emits
  /// primitive/scissor calls directly without calling `begin_frame` or
  /// `end_frame`).
  begin_frame : ((Int, Int) -> Unit)?
  /// Clip rectangle `(x, y, w, h)` in pixels; `w <= 0` or `h <= 0` removes the
  /// clip (upstream `GPU_scissor_test(false)` emits `(0, 0, 0, 0)` through this
  /// callback, and `GPU_scissor` emits its arguments directly).
  scissor : ((Int, Int, Int, Int) -> Unit)?
  /// Non-indexed triangles: `coords` is flat `[x0, y0, x1, y1, ...]` of length
  /// `2 * count` and `colors` is flat straight-alpha RGBA of length
  /// `4 * count` for `count` vertices (`count / 3` triangles for a plain
  /// triangle list). Both arrays are freshly copied for the call.
  triangles : ((FixedArray[Float], FixedArray[Float], Int) -> Unit)?
  /// Line list: `count` is the number of endpoints (vertices) supplied —
  /// `count / 2` line segments for a plain line list (`GPU_PRIM_LINES`).
  /// `coords` has length `2 * count` and `colors` (straight RGBA) has length
  /// `4 * count`, freshly copied for the call. Line width is not passed through
  /// this sink interface.
  lines : ((FixedArray[Float], FixedArray[Float], Int) -> Unit)?
  /// Points: `coords` (length `2 * count`) and `colors` (length `4 * count`,
  /// straight RGBA) for `count` vertices, each drawn at point `size` in pixels
  /// (the current `GPU_point_size`, default `1.0`). Arrays are freshly copied.
  points : ((FixedArray[Float], FixedArray[Float], Int, Float) -> Unit)?
  /// Text at baseline position `(x, y)` in pixels (current model space): `text`
  /// is a freshly copied UTF-8 `String` (`""` for NULL/empty C text), `size` is
  /// the glyph/em size in pixels (`Float`), and `rgba` is a fresh
  /// `FixedArray[Float]` of length 4 (`[r, g, b, a]` straight alpha in `0..1`,
  /// defaulting to opaque black `[0, 0, 0, 1]` if C passed a NULL color array).
  /// Only invoked by backends/hosts that emit text runs into the sink (the
  /// built-in null backend's immediate-mode stub emits no text runs itself).
  text : ((Float, Float, String, Float, FixedArray[Float]) -> Unit)?
  /// Called once after a batch of primitives finishes, when emitted by the
  /// backend driving the sink (paired with `begin_frame`).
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
/// Builds a `GpuSinkOps` record from named optional handler arguments;
/// omitted handlers are `None`, which `gpu_sink_new` translates into `NULL`
/// function pointers in the C `BuiGpuSink` struct (leaving the C slots unset so
/// the backend's NULL checks skip them). Equivalent to constructing the
/// `GpuSinkOps` record literal directly.
///
/// Handler types, units (pixels), straight-alpha RGBA color floats (`0..1`),
/// and copied-array/string argument lifetimes are documented on `GpuSinkOps`
/// and its fields. Only handlers supplied as `Some` here are enabled in the C
/// struct (`gpu_sink_new` computes a bit mask from which fields are `Some`).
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
/// Installs `sink` (or `None` to clear) as the process-global render-backend
/// sink pointer used by the GPU seam (`GPU_backend_sink_set`). Passing `None`
/// passes a `NULL` C pointer and restores the pure null backend (immediate-mode
/// and batch geometry is discarded instead of emitted to a sink).
///
/// Interoperates directly with `bui_set_render_sink` / `bui_get_render_sink`:
/// `bui_set_render_sink(s)` calls `GPU_backend_sink_set` with the exact same C
/// pointer and both getters read `GPU_backend_sink_get()`, so installing or
/// replacing a sink through one API replaces it for the other. (`bui_set_render_sink`
/// takes a non-optional `GpuSink` and cannot pass `NULL`; use
/// `gpu_backend_sink_set(None)` to uninstall.)
///
/// Upstream stores the C `BuiGpuSink` struct pointer **without copying it**, so
/// the C struct must remain alive at its current address for the whole time it
/// is installed (and while any backend still holds and uses that pointer):
/// - Custom sinks from `gpu_sink_new`: the C `MbCustomSink` record (whose first
///   member is the `BuiGpuSink` struct) is kept alive while it is the currently
///   installed global sink, even if you drop your local MoonBit `GpuSink` handle
///   (`mb_handle_dead` only flags the record for deferred pruning; pruning skips
///   any record where `GPU_backend_sink_get() == &rec->sink`). Reinstalling or
///   passing `None` later lets a flagged dead handle's record be freed on a
///   subsequent main-thread prune.
/// - Raster sinks from `raster_sink(r)` (`BUI_raster_sink`): the C `BuiGpuSink`
///   struct is embedded inside raster `r` (`&r->sink`). Keep `r` alive and never
///   call `raster_free(r)` (nor let an owned `r` handle be GC'd) while its sink
///   is installed; detach with `gpu_backend_sink_set(None)` before freeing `r`.
/// - Borrowed handles from `gpu_backend_sink_get()`: `Some(s)` extracts the C
///   pointer from `s`'s box (`mb_gpusink_ptr`); if `s` wraps a NULL inner pointer
///   the result is `NULL` (same as clearing).
///
/// Sweep/pruning side effects: this function calls `gpu_sink_sweep_registry`
/// on entry and runs C list pruning before and after `GPU_backend_sink_set`,
/// freeing uninstalled custom sink records whose MoonBit handle box has been
/// finalized and dropping their closures from `gpu_sink_registry`. Because of
/// that C-list pruning, call `gpu_backend_sink_set` on the main/drawing thread
/// (never from a GC finalizer or background thread). Returns `Unit` and never
/// frees the MoonBit handle box itself.
///
/// C: `void GPU_backend_sink_set(const BuiGpuSink * sink)`
pub fn gpu_backend_sink_set(sink : GpuSink?) -> Unit {
  gpu_sink_sweep_registry()
  match sink {
    Some(s) => mbx_gpu_backend_sink_set_ffi(gpusink_handle_id(s))
    None => mbx_gpu_backend_sink_set_ffi(0UL)
  }
}

///|
/// Returns the currently installed global render sink as a **borrowed**
/// `GpuSink?` handle, or `None` when `GPU_backend_sink_get()` returns NULL (the
/// pure null backend is active).
///
/// Handle semantics:
/// - Every call allocates a fresh borrowed `MbBox` wrapper (`owned = 0`, so
///   `is_owned()` returns `false`) around the raw `const BuiGpuSink *`. The box
///   never owns, frees, or keeps alive the underlying C struct — even for a
///   custom sink originally created by `gpu_sink_new`, whose `owned` flag was
///   `1` on the original handle. Dropping this borrowed box never marks the
///   custom sink dead and never frees it.
/// - Returns `Some(_)` for any installed sink: custom MoonBit sinks, raster
///   sinks from `raster_sink(r)`, or C sinks installed via `bui_set_render_sink`.
///   Do not infer ownership from `Some`; always check `is_owned()` on a handle
///   when ownership matters.
/// - **Dangling-box hazard**: the returned borrowed box caches the C struct
///   pointer at call time. If the installed custom sink is later detached and
///   its original handle collected (freeing the C `MbCustomSink`), or a raster
///   owner is freed, an older borrowed box returned by `gpu_backend_sink_get()`
///   would point to freed C memory. Use or re-install the borrowed handle only
///   while you know the underlying sink is still alive/installed; re-query with
///   `gpu_backend_sink_get()` after changing sinks instead of caching old
///   borrowed handles.
///
/// Like `gpu_backend_sink_set`, this function sweeps dead custom-sink registry
/// entries and runs main-thread C list pruning on entry — call it on the main
/// thread, not from a GC finalizer.
///
/// C: `const BuiGpuSink * GPU_backend_sink_get(void)`
pub fn gpu_backend_sink_get() -> GpuSink? {
  gpu_sink_sweep_registry()
  gpusink_opt(mbx_gpu_backend_sink_get_ffi())
}

///|
/// Records the active backend viewport size `(width, height)` in pixels via
/// `GPU_viewport_size_set` (`bui_viewport_wh` in the GPU null/seam state).
///
/// Width or height `0` means "unknown" per `GPU_backend_sink.h`. This is plain
/// bookkeeping for the GPU backend seam: it does **not** call any sink handler
/// itself, does not resize a `Raster`, window, or kit `Context`, and does not
/// change the model matrix or clip. Whether and how `begin_frame` receives
/// viewport dimensions depends on the backend/host driving the render sink
/// (upstream's built-in null backend stores `width`/`height` without emitting
/// `begin_frame` itself).
///
/// C: `void GPU_viewport_size_set(int width, int height)`
pub fn gpu_viewport_size_set(width : Int, height : Int) -> Unit {
  mbx_gpu_viewport_size_set_ffi(width, height)
}

///|
/// Creates a custom `BuiGpuSink` render sink backed by MoonBit handlers `ops`
/// and returns an **owned** `GpuSink` handle (`is_owned()` returns `true` on
/// the returned box while its inner C pointer is live).
///
/// C record, trampoline, and registry design (see AGENTS.md custom `GpuSink`
/// invariants and `wrapper_manual.c`):
/// - C allocates a `MbCustomSink` record via `calloc` in which `BuiGpuSink sink`
///   is the **first member**, so `&rec->sink == rec` (pointer identity with
///   `GPU_backend_sink_get()`). `rec->sink.user` stores only the integer
///   `token` (from an incrementing counter starting at `1`, never `0`), cast to
///   `void *`; upstream passes `user` back verbatim to callbacks and never
///   dereferences it.
/// - Only handlers that are `Some` in `ops` get non-NULL `shim_gs_*` pointers in
///   the C struct (mask bits `1`..`64`); `None` handlers are genuine NULL C
///   function pointers. `ops` closures are stored in `gpu_sink_registry`
///   under `token` as GC roots, and capture-less MoonBit `FuncRef` trampolines
///   are registered once in C.
/// - Each C trampoline boxes/copies arguments into fresh MoonBit arrays/strings
///   and looks up `token` in `gpu_sink_registry`. If `token` is absent from the
///   registry (already swept) the call safely no-ops.
///
/// Lifetime and reclamation (never manually free):
/// - The returned `GpuSink` `MbBox` has `owned = 1` and a special-cased finalizer
///   that calls `mbx_custom_gpusink_mark_dead`, which performs only a single
///   volatile flag store (`mb_handle_dead = 1`) on the C record and clears the
///   box fields — it never walks lists, calls `free()`, or touches GC objects.
///   **Never free a `GpuSink` C struct yourself**, and never free a **borrowed**
///   `GpuSink` handle (from `gpu_backend_sink_get()`, `raster_sink`, or
///   `bui_get_render_sink`, which have `is_owned() == false`). This package
///   exposes no `GpuSink` free function; reclamation is automatic.
/// - A C record stays alive while either (a) its owned MoonBit handle box is
///   still reachable by GC (`mb_handle_dead == 0`), or (b) it is the currently
///   installed global sink (`GPU_backend_sink_get() == &rec->sink`). Even if
///   you drop the local `sink` handle right after `gpu_backend_sink_set(Some(sink))`,
///   global installation keeps the C struct and its `ops` callbacks alive.
/// - Reclamation requires BOTH: global installation removed/replaced
///   (`gpu_backend_sink_set(None)` or installing another sink) AND the original
///   `GpuSink` handle box garbage-collected (finalizer sets `mb_handle_dead`).
///   Then `c_prune_custom_sinks` frees the C record on a later main-thread
///   sweep, and `gpu_sink_sweep_registry` removes its token from
///   `gpu_sink_registry`, dropping the last strong reference to `ops`.
///
/// Threading and callback safety: create and manage sinks on the main/render
/// thread (not in GC finalizers or worker threads), and serialize with backend
/// rendering so no other thread is invoking the sink while C prunes. Handlers
/// themselves run synchronously on whatever thread the rendering backend is
/// using to emit primitives. Call `gpu_sink_collect()` on the main thread
/// outside sink callbacks for prompt cleanup after a detached handle has been
/// garbage-collected.
///
/// Out-of-memory edge case: the return type is non-optional `GpuSink`. If C
/// `calloc` or box allocation fails, the returned handle wraps a NULL C pointer
/// (`is_owned()` is `false`, and `mbx_gpu_backend_sink_set` would pass `NULL`
/// for it); the token's temporary `gpu_sink_registry` entry has no live C
/// record and is cleaned up automatically by a later sweep. Check
/// `sink.is_owned()` or `gpu_backend_sink_get()` if allocation failure matters.
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let tris : Array[Int] = []
///   let ops = GpuSinkOps::new(
///     triangles=fn(_coords, _colors, count) { tris.push(count) },
///   )
///   let sink = gpu_sink_new(ops)
///   gpu_backend_sink_set(Some(sink))
///   gpu_viewport_size_set(640, 480)
///   // Render through a backend that emits primitives to the installed sink.
///   // Detach on the main thread outside sink callbacks when finished; once
///   // `sink` itself becomes unreachable, GC + `gpu_sink_collect` reclaim it.
///   gpu_backend_sink_set(None)
/// }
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
/// Runs deferred cleanup of dead custom GPU sink C records and drops their
/// callback handlers from `gpu_sink_registry`.
///
/// Internally calls `gpu_sink_sweep_registry()`, which for each token in
/// `gpu_sink_registry` calls C `mbx_custom_gpusink_token_live_ffi`:
/// 1. That C entry point runs `c_prune_custom_sinks()` first, unlinking and
///    `free()`ing `MbCustomSink` records that have **both**
///    `rec->mb_handle_dead != 0` (their original `gpu_sink_new` `MbBox` was
///    garbage-collected and ran its mark-dead finalizer) **and**
///    `GPU_backend_sink_get() != &rec->sink` (they are no longer the installed
///    global sink).
/// 2. It then reports whether any live C record in the custom-sink list still
///    carries `token`; tokens with no remaining C record are removed from
///    `gpu_sink_registry`, releasing their `GpuSinkOps` closures for GC.
///
/// What it never frees: records still installed globally, records whose
/// `GpuSink` handle box is still reachable (or has not been GC-finalized yet),
/// and borrowed `GpuSink` handles/boxes (`owned == 0` from `gpu_backend_sink_get`,
/// `raster_sink`, etc., which are not custom `MbCustomSink` records at all).
///
/// Already run automatically on entry to `gpu_sink_new`, `gpu_backend_sink_set`,
/// and `gpu_backend_sink_get`. Call manually on the **main thread, outside any
/// sink callback and never from a GC finalizer**, after detaching sinks when you
/// want prompt reclamation. Because a record is only pruned after GC finalizes
/// its handle box, calling `gpu_sink_collect()` while a local `let sink = ...`
/// variable still keeps the handle reachable will (correctly) leave that sink's
/// C record allocated. Takes no arguments and returns `Unit`.
pub fn gpu_sink_collect() -> Unit {
  gpu_sink_sweep_registry()
}
