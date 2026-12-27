// GPU rendering settings, textures and render targets (C: BUI_gpu_* 8,
// BUI_texture_* 4, BUI_target_create, BUI_raster_gpu_attach/poll/pending/
// release/api/is_gpu, BUI_raster_sink).

///|
/// Graphics API selector for BUI's GPU renderer (`BuiGpuApi` in C; integer
/// values `0..3` matching `@bui.BUI_GPU_API_*`). Direct3D 11 is the default on
/// Windows, Direct3D 12 is opt-in there, and Linux devices always run OpenGL.
/// Use `gpu_set_api`/`gpu_api` for startup preference and `Raster::gpu_api`
/// for the API an already-attached device actually runs on.
pub(all) enum GpuApi {
  /// No explicit choice (`0`, `BUI_GPU_API_DEFAULT`): use the normal selection
  /// order. Passed to `gpu_set_api` it clears the programmatic override. Also
  /// returned by `Raster::gpu_api()` while the raster draws on the CPU.
  Default
  /// Direct3D 11 (`1`, `BUI_GPU_API_D3D11`), Windows.
  D3D11
  /// Direct3D 12 (`2`, `BUI_GPU_API_D3D12`), opt-in on Windows (falls back to
  /// Direct3D 11 if a Direct3D 12 device cannot start).
  D3D12
  /// OpenGL (`3`, `BUI_GPU_API_OPENGL`): reported by `Raster::gpu_api()` on
  /// Linux GPU devices, but ignored if passed to `gpu_set_api` (C's
  /// `BUI_gpu_set_api` only stores `Default`, `D3D11` or `D3D12`).
  OpenGL
}

///|
/// Converts this `GpuApi` to its C `BuiGpuApi` integer: `Default` -> `0`,
/// `D3D11` -> `1`, `D3D12` -> `2`, `OpenGL` -> `3` (matches
/// `@bui.BUI_GPU_API_DEFAULT` .. `BUI_GPU_API_OPENGL`). Used by `gpu_set_api`
/// to pass the value to C.
pub fn GpuApi::to_int(self : GpuApi) -> Int {
  match self {
    Default => 0
    D3D11 => 1
    D3D12 => 2
    OpenGL => 3
  }
}

///|
/// Decodes a C `BuiGpuApi` integer into `GpuApi`: `1` -> `D3D11`, `2` ->
/// `D3D12`, `3` -> `OpenGL`, and `0` or any other integer (negative, out of
/// range) -> `Default`. Inverse of `GpuApi::to_int` for all four variants.
pub fn GpuApi::from_int(v : Int) -> GpuApi {
  match v {
    1 => D3D11
    2 => D3D12
    3 => OpenGL
    _ => Default
  }
}

///|
/// Which physical GPU a new GPU device should render on a dual-GPU machine
/// (`BuiGpuAdapter` in C; `0` or `1` matching `@bui.BUI_GPU_ADAPTER_*`).
/// Applies on Windows (DXGI adapter selection); elsewhere the display's GPU
/// is used.
pub(all) enum GpuAdapter {
  /// Display's default adapter (`0`): typically the integrated GPU on hybrid
  /// laptops, which costs the least power and avoids cross-GPU copies.
  Default
  /// High-performance adapter (`1`): the discrete GPU chosen by DXGI for high
  /// performance on Windows.
  HighPerformance
}

///|
/// Converts this `GpuAdapter` to its C `BuiGpuAdapter` integer: `Default` ->
/// `0`, `HighPerformance` -> `1` (matches `@bui.BUI_GPU_ADAPTER_DEFAULT` and
/// `@bui.BUI_GPU_ADAPTER_HIGH_PERFORMANCE`).
pub fn GpuAdapter::to_int(self : GpuAdapter) -> Int {
  match self {
    Default => 0
    HighPerformance => 1
  }
}

///|
/// Decodes a C `BuiGpuAdapter` integer: `1` -> `HighPerformance`, and `0` or
/// any other value -> `Default`. Inverse of `GpuAdapter::to_int`.
pub fn GpuAdapter::from_int(v : Int) -> GpuAdapter {
  match v {
    1 => HighPerformance
    _ => Default
  }
}

///|
/// Sets whether newly created kit windows default to the GPU renderer
/// process-wide (`true` = on, `false` = off). Default is `off` until enabled.
///
/// Call before creating windows: the setting is read when a window chooses
/// its renderer and does not switch existing windows. The `BUI_GPU`
/// environment variable, when non-empty, overrides this setter in
/// `gpu_default()` (`1`/`y`/`t` in any case enable; any other non-empty value
/// disables). On builds without the GPU renderer or on systems where device
/// creation fails, enabling the default still lets windows fall back to the
/// software raster. Process-global state, not a `GpuApi` or handle owner.
///
/// Example:
/// ```mbt nocheck
/// let was_default = gpu_default()
/// let prev_api = gpu_api()
/// let prev_adapter = gpu_adapter()
/// let prev_slug = gpu_slug()
/// gpu_set_default(true)
/// gpu_set_api(GpuApi::D3D12)
/// gpu_set_adapter(GpuAdapter::HighPerformance)
/// gpu_set_slug(true)
/// let enabled = gpu_default()
/// let chosen_api = gpu_api()
/// let chosen_adapter = gpu_adapter()
/// let slug_on = gpu_slug()
/// ignore((enabled, chosen_api, chosen_adapter, slug_on))
/// gpu_set_default(was_default)
/// gpu_set_api(prev_api)
/// gpu_set_adapter(prev_adapter)
/// gpu_set_slug(prev_slug)
/// ```
///
/// C: `void BUI_gpu_set_default(int on)`
pub fn gpu_set_default(on : Bool) -> Unit {
  @bui.gpu_set_default(if on { 1 } else { 0 })
}

///|
/// Returns whether new windows should use the GPU renderer by default
/// (`Bool`; off by default). A non-empty `BUI_GPU` environment variable wins
/// over `gpu_set_default` and returns `true` iff its first character is `'1'`,
/// `'y'`, `'Y'`, `'t'` or `'T'`; otherwise returns whether `gpu_set_default`
/// was last called with `true`.
///
/// This is a startup preference query only: it does not check GPU hardware,
/// device creation or window state and is `true` even on machines where GPU
/// attach will fail. For an existing raster query `Raster::is_gpu()`.
///
/// C: `int BUI_gpu_default(void)`
pub fn gpu_default() -> Bool {
  @bui.gpu_default() != 0
}

///|
/// Sets the graphics API preference for GPU devices created from now on
/// (`GpuApi`); devices already attached keep their current API.
///
/// Accepted by C (`BUI_gpu_set_api`): `GpuApi::Default` (`0`) clears the
/// programmatic choice, `GpuApi::D3D11` (`1`) and `GpuApi::D3D12` (`2`) set
/// it. `GpuApi::OpenGL` (`3`) and any other value are ignored by C (Linux
/// always creates OpenGL devices regardless of this setting). `gpu_api()`
/// reports the resolved preference, while the `BUI_GPU_API` environment
/// variable (`"d3d11"` or `"d3d12"`, case-insensitive) still takes precedence
/// over `gpu_set_api` when non-empty and valid.
///
/// C: `void BUI_gpu_set_api(BuiGpuApi api)`
pub fn gpu_set_api(api : GpuApi) -> Unit {
  @bui.gpu_set_api(api.to_int())
}

///|
/// Returns the graphics API preference new devices start on, resolved in
/// order: non-empty `BUI_GPU_API` environment variable (`"d3d11"` or
/// `"d3d12"`, case-insensitive; other values ignored with a stderr note when
/// `BUI_GPU_DEBUG` is set), then a non-`Default` choice from `gpu_set_api`,
/// then the baked executable marker (`"BUIGPUAPI=d3d11"`/`"d3d12"`), then
/// `GpuApi::D3D11`. In the current C code this returns `D3D11` or `D3D12`
/// (never `Default`).
///
/// This is a startup preference, not the active device API: on Linux the
/// OpenGL device runs OpenGL regardless, and Direct3D 12 can fall back to
/// Direct3D 11 at device creation. Use `Raster::gpu_api()` for the API a
/// specific raster's device actually runs on (`GpuApi::Default` on CPU).
///
/// C: `BuiGpuApi BUI_gpu_api(void)`
pub fn gpu_api() -> GpuApi {
  GpuApi::from_int(@bui.gpu_api())
}

///|
/// Sets which physical GPU new GPU devices should use (`GpuAdapter::Default`
/// display/integrated GPU or `GpuAdapter::HighPerformance` discrete GPU),
/// process-wide for devices created from now on. Already-created devices are
/// unaffected. Other values never arise from `GpuAdapter` (`to_int` is `0` or
/// `1`, both stored by C). On non-Windows platforms the display's GPU is used.
///
/// The `BUI_GPU_ADAPTER` environment variable (`"high-performance"` or
/// `"default"`, exact lowercase) overrides this choice in `gpu_adapter()`.
///
/// C: `void BUI_gpu_set_adapter(BuiGpuAdapter adapter)`
pub fn gpu_set_adapter(adapter : GpuAdapter) -> Unit {
  @bui.gpu_set_adapter(adapter.to_int())
}

///|
/// Returns the adapter preference new GPU devices start on (`GpuAdapter`),
/// resolved from: non-empty `BUI_GPU_ADAPTER` environment variable
/// (`"high-performance"` -> `HighPerformance`, `"default"` -> `Default`; other
/// values ignored, with a stderr note under `BUI_GPU_DEBUG`), then the last
/// valid `gpu_set_adapter` call, otherwise `GpuAdapter::Default`.
///
/// This is a preference query, not a query of a specific raster's adapter
/// hardware.
///
/// C: `BuiGpuAdapter BUI_gpu_adapter(void)`
pub fn gpu_adapter() -> GpuAdapter {
  GpuAdapter::from_int(@bui.gpu_adapter())
}

///|
/// Sets whether the GPU renderer draws text with the Slug outline shader
/// (`true`) or the glyph bitmap atlas (`false`) process-wide, taking effect on
/// the next frame. Slug evaluates glyph outlines in the pixel shader (sharp at
/// any size, handles synthetic italic slant); the atlas caches bitmaps and
/// costs less GPU work for small UI text.
///
/// Without an explicit choice (`gpu_set_slug` or `BUI_SLUG` environment
/// variable), the build's `BUI_SLUG` option decides (`ON` by default: Slug for
/// text of 40 px and larger plus synthetic italic, atlas below 40 px; `OFF`:
/// atlas). Precedence: `BUI_SLUG` env var (read once and cached by C) beats
/// `gpu_set_slug`, which beats the size-based default.
///
/// C: `void BUI_gpu_set_slug(int on)`
pub fn gpu_set_slug(on : Bool) -> Unit {
  @bui.gpu_set_slug(if on { 1 } else { 0 })
}

///|
/// Returns whether Slug text rendering is enabled by the current explicit
/// choice or default (`Bool`): the `BUI_SLUG` env var if set (`1`/`y`/`t` in
/// any case -> `true`, other non-empty -> `false`, cached on first read), else
/// the `gpu_set_slug` choice if one was made, else the build-time
/// `BUI_SLUG_DEFAULT` (`true` unless built with `BUI_SLUG` OFF).
///
/// Note: when no explicit choice is set and this returns `true`, the renderer
/// still draws text below 40 px (and non-italic) from the glyph atlas; this
/// getter reports the global Slug enable flag, not a per-run layout decision.
///
/// C: `int BUI_gpu_slug(void)`
pub fn gpu_slug() -> Bool {
  @bui.gpu_slug() != 0
}

// ---- textures --------------------------------------------------------------

///|
/// A handle to a library-owned RGBA texture registry entry (wraps a
/// `BUI_texture_*` integer texture id). Also what an `ImBuf` or a `Video`
/// frame can turn into (`ImBuf::texture`, `Video::texture`), and what effect
/// passes sample via `Raster::effect` / `Raster::effect_to`.
///
/// Ownership and lifetime: textures are owned by the C registry and shared by
/// every raster (CPU or GPU); a GPU device uploads a texture on first use and
/// only changed rectangles after `update`. A `Texture` value itself has NO GC
/// finalizer — call `Texture::free()` explicitly on the drawing thread to
/// release the registry entry (otherwise it lives until process exit).
/// Copying `Texture` or wrapping the same `id` (via `Texture::from_id` or
/// `Target::as_texture`) aliases the same underlying texture without
/// retaining it: free once, and treat all aliases as invalid afterwards
/// (`size()` becomes `None`). Create, update and free on the thread that
/// draws; drawing only reads them. IDs fit in a positive `Int` and carry a
/// slot serial so stale ids are rejected rather than aliasing a new texture.
pub struct Texture {
  priv id : Int
}

///|
/// Wraps an existing raw `BUI_texture_*` id (`> 0`) as a `Texture` handle, or
/// returns `None` for `id <= 0` (and never calls C).
///
/// Does not create or retain a texture and does not verify that `id` is
/// currently live (`size()` checks liveness). Because `free()` releases the
/// underlying shared registry entry, only wrap ids you are allowed to free
/// (or treat the wrapper as borrowed and never call `free()` on it). For a
/// `Target`, prefer `Target::as_texture()` / `Target::free()` which use the
/// same id semantics.
pub fn Texture::from_id(id : Int) -> Texture? {
  if id <= 0 {
    None
  } else {
    Some({ id })
  }
}

///|
/// The raw C texture registry id (`Int`, `> 0` when created by
/// `Texture::new`): pass it to APIs taking a texture id (such as
/// `CanvasItem::with_effect` or `@bui` textured-mesh/effect calls), or to
/// `Texture::from_id`. Still returns the same integer after `free()` or after
/// another alias freed the underlying texture, even though the id is then
/// dead (`size()` returns `None`).
pub fn Texture::id(self : Texture) -> Int {
  self.id
}

///|
/// Returns `true` when `pitch` is a valid row stride (`>= w * 4`) and `px`
/// holds all rows of a `w` x `h` RGBA8 image (computed in `Int64`).
fn rgba_rows_fit(px : Bytes, w : Int, h : Int, pitch : Int) -> Bool {
  if w <= 0 || h <= 0 || w > 100000000 || h > 100000000 {
    return false
  }
  if pitch < w * 4 || pitch > 1000000000 {
    return false
  }
  let need = (h.to_int64() - 1L) * pitch.to_int64() + w.to_int64() * 4L
  need <= px.length().to_int64()
}

///|
/// Creates a `w` x `h` RGBA8 texture in the shared registry and returns it
/// (`Some`), or `None` on invalid size/stride/buffer or allocation/registry
/// failure. Works without a GPU or window (textures are shared CPU-side
/// registry entries that GPU devices upload on first draw).
///
/// Parameters and units:
/// - `w`, `h`: pixel dimensions (`Int`), must be positive. The wrapper's
///   pre-check allows up to `100000000`, and C additionally rejects dimensions
///   over `16384` (`1..16384` is the effective range).
/// - `rgba`: optional initial pixels as straight-alpha RGBA8 bytes (`R, G, B,
///   A` per pixel in memory — NOT `0xAARRGGBB` words and not premultiplied).
///   `None` (default) creates a fully transparent `(0, 0, 0, 0)` texture.
/// - `pitch`: optional row stride in bytes. Omit it to use `w * 4` (and C
///   itself also treats `pitch <= 0` as `w * 4`, but this MoonBit wrapper
///   rejects an explicit `pitch <= 0` before calling C — so omit `pitch`
///   rather than passing `0`). With `rgba` given, `pitch` must be `>= w * 4`
///   and `<= 1000000000` and `rgba.length() >= (h - 1) * pitch + w * 4`
///   (checked in `Int64` so trailing padding after the last row is optional);
///   short buffers return `None` without calling C. With `rgba=None`, only
///   `pitch > 0` is required.
///
/// Ownership: returns a new registry texture you must `free()` (no GC free).
///
/// Example:
/// ```mbt nocheck
/// let px : Bytes = b"\xff\x00\x00\xff\xff\x00\x00\xff\xff\x00\x00\xff\xff\x00\x00\xff"
/// let tex = Texture::new(2, 2, rgba=px).unwrap()
/// let _ = tex.update(0, 0, 2, 2, px)
/// let dims = tex.size()
/// let same_id = Texture::from_id(tex.id())
/// let alias_id = match same_id {
///   Some(t) => t.id()
///   None => 0
/// }
/// ignore((dims, alias_id))
/// tex.free()
/// let after_free = tex.size()
/// ignore(after_free)
/// ```
///
/// C: `int BUI_texture_create(int w, int h, const void * rgba, int pitch)`
pub fn Texture::new(
  w : Int,
  h : Int,
  rgba? : Bytes,
  pitch? : Int
) -> Texture? {
  if w <= 0 || h <= 0 || w > 100000000 || h > 100000000 {
    return None
  }
  let p = match pitch {
    Some(v) => v
    None => w * 4
  }
  match rgba {
    Some(b) => if !rgba_rows_fit(b, w, h, p) { return None }
    None => if p <= 0 { return None }
  }
  let id = @bui.texture_create_nullable(w, h, rgba, p)
  if id <= 0 {
    None
  } else {
    Some({ id })
  }
}

///|
/// Copies a `w` x `h` block of straight-alpha RGBA8 pixels (`R, G, B, A` in
/// memory) into this texture at `(x, y)` and returns whether it succeeded.
/// GPU devices upload only the changed rectangle on their next draw.
///
/// Parameters and units: `x`, `y`, `w`, `h` in pixels; `rgba` holds the full
/// source `w` x `h` block (`pitch` bytes per row, default `w * 4` when omitted;
/// explicit `pitch` must satisfy `w * 4 <= pitch <= 1000000000` and buffer
/// length `(h - 1) * pitch + w * 4` with `1 <= w, h <= 100000000` — an explicit
/// `pitch = 0` fails this wrapper check and returns `false`).
///
/// Return value: returns `false` without calling C if `w <= 0`, `h <= 0` or
/// `rgba`/`pitch` is too small for the block. Also returns `false` from C for
/// a dead/unknown `self.id()` or when `self` is a render `Target` (targets
/// have no CPU pixel copy). Returns `true` from C for a valid CPU texture even
/// when the rectangle is partly or wholly outside the texture bounds (C clips
/// negative `x`/`y` by advancing into `rgba` accordingly, clips width/height
/// to the texture edge, and returns `1` without copying or bumping the upload
/// generation if the block misses the texture entirely). Call on the drawing
/// thread.
///
/// C: `int BUI_texture_update(int tex, int x, int y, int w, int h, const void * rgba, int pitch)`
pub fn Texture::update(
  self : Texture,
  x : Int,
  y : Int,
  w : Int,
  h : Int,
  rgba : Bytes,
  pitch? : Int
) -> Bool {
  let p = match pitch {
    Some(v) => v
    None => w * 4
  }
  if !rgba_rows_fit(rgba, w, h, p) {
    return false
  }
  @bui.texture_update(self.id, x, y, w, h, rgba, p) != 0
}

///|
/// Returns this texture's pixel dimensions as `Some((w, h))` (both `Int`,
/// `>= 1`), or `None` when `self.id()` is not a live texture in the C registry
/// (never valid, already freed via `free()` or an alias, or stale serial).
/// Render targets are registry textures too, so a live `Target` also reports
/// its `(w, h)` here. Pure query, does not allocate GPU resources.
///
/// C: `int BUI_texture_size(int tex, int * r_w, int * r_h)`
pub fn Texture::size(self : Texture) -> (Int, Int)? {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  if @bui.texture_size(self.id, w, h) != 0 {
    Some((w[0], h[0]))
  } else {
    None
  }
}

///|
/// Frees the underlying C texture (`BUI_texture_free`): removes it from the
/// shared registry, frees its CPU pixel buffer and lets GPU devices drop their
/// uploaded copy on their next sweep.
///
/// Call on the drawing thread after frames sampling the texture have finished
/// (and after any GPU effect passes reading it have been submitted/presented).
/// Idempotent and safe on stale ids: freeing an already-freed id is a C no-op,
/// and serial-checked ids prevent freeing a newer texture that reused the
/// slot. `self.id()` still returns the old integer, while `size()` now returns
/// `None` and every alias (`from_id`, `Target::as_texture`) refers to a dead
/// texture. There is no `is_owned` flag on `Texture`; the caller manages the
/// single free explicitly.
///
/// C: `void BUI_texture_free(int tex)`
pub fn Texture::free(self : Texture) -> Unit {
  @bui.texture_free(self.id)
}

// ---- render targets --------------------------------------------------------

///|
/// Pixel format of a GPU render `Target` (`BUI_TARGET_*` in C, matching
/// `@bui.BUI_TARGET_RGBA8` .. `BUI_TARGET_RGBA32F`). Simple value enum; pass to
/// `Target::new(format=...)` via its default or explicitly. Convert with
/// `TargetFormat::to_int` (`@kit` has no `TargetFormat::from_int` function).
pub(all) enum TargetFormat {
  /// 8 bits per channel RGBA (`BUI_TARGET_RGBA8` = 0, default): 8-bit color,
  /// values stored quantized to bytes (`0..1` range).
  Rgba8
  /// 16-bit half-float per channel RGBA (`BUI_TARGET_RGBA16F` = 1): keeps
  /// HDR/simulation values beyond `0..1` (precision of half-float).
  Rgba16f
  /// 32-bit float per channel RGBA (`BUI_TARGET_RGBA32F` = 2): full float32
  /// precision for data/simulation channels (velocities, positions, etc.).
  Rgba32f
}

///|
/// Converts this `TargetFormat` to its C `BUI_TARGET_*` integer: `Rgba8` ->
/// `0`, `Rgba16f` -> `1`, `Rgba32f` -> `2` (matching `@bui.BUI_TARGET_RGBA8`,
/// `BUI_TARGET_RGBA16F`, `BUI_TARGET_RGBA32F`). Used by `Target::new` to pass
/// the format to C; `TargetFormat` has no `from_int` counterpart in `@kit`.
pub fn TargetFormat::to_int(self : TargetFormat) -> Int {
  match self {
    Rgba8 => 0
    Rgba16f => 1
    Rgba32f => 2
  }
}

///|
/// A render target: a registry texture an effect draws into instead of the
/// raster's frame (`BUI_target_create` in C), such as simulation buffers or
/// multi-pass intermediates. Its `id` IS a BUI texture id, so it can be
/// sampled by other effect passes (`Target::as_texture()`) and its size read
/// with `Texture::size` on `as_texture()`.
///
/// Ownership and lifetime: `Target` is a small value handle (`id : Int`) with
/// NO GC finalizer — call `Target::free()` explicitly on the drawing thread
/// (which calls `BUI_texture_free` on `id`). `Target::as_texture()` returns a
/// `Texture` with the SAME id and does not retain it: free once (normally via
/// `target.free()`), and afterwards both `target` and its `as_texture()`
/// alias are invalid. A target has no CPU pixel copy (`Texture::update` on it
/// returns `false`) and its device-side storage is created on the GPU device
/// that first draws into it (transparent black until drawn into), belonging
/// to that device (`Raster::gpu_release` drops device contents; the registry
/// id remains valid and is recreated transparent on a future device).
pub struct Target {
  priv id : Int
}

///|
/// Creates a `w` x `h` render target registry entry of the given `format`
/// (`TargetFormat`, default `TargetFormat::Rgba8`), transparent black until
/// drawn into. Returns `Some(target)` on success or `None` on failure.
///
/// Units and validation: `w` and `h` are pixel dimensions (`Int`), must be
/// `> 0` (wrapper check) and `<= 16384` (C limit; dimensions `> 16384` pass
/// the wrapper check and are rejected by C as `0` -> `None`). Returns `None`
/// also on out-of-memory or registry slot exhaustion, and when built without
/// GPU target support. Creation registers the texture descriptor only and
/// does not need an open window or a GPU-attached raster yet: the GPU
/// framebuffer is made on the drawing device on first use.
///
/// The returned `Target` owns one registry texture entry and must be freed
/// once with `Target::free()` (no automatic GC release).
///
/// C: `int BUI_target_create(int w, int h, int format)`
pub fn Target::new(
  w : Int,
  h : Int,
  format? : TargetFormat
) -> Target? {
  if w <= 0 || h <= 0 {
    return None
  }
  let id = @bui.target_create(w, h, format.unwrap_or(Rgba8).to_int())
  if id <= 0 {
    None
  } else {
    Some({ id })
  }
}

///|
/// The raw BUI texture id of this target (`Int`, `> 0` for a `Target` from
/// `Target::new`): use it where APIs take a texture/target `Int` id, such as
/// `@bui.raster_effect_to(r.raw(), target.id(), ...)` or texture size queries.
/// Still returns the same integer after `free()`, though the id is then dead.
/// Getter only: retains nothing and frees nothing.
pub fn Target::id(self : Target) -> Int {
  self.id
}

///|
/// Returns this target as a `Texture` handle with the same texture `id`, so
/// it can be passed in `inputs` arrays to `Raster::effect` or
/// `Raster::effect_to` as an input texture.
///
/// Ownership: aliases the target's single registry texture entry — it is
/// borrowed in ownership terms, not an independent copy and not retained.
/// Do not call `Texture::free()` on this handle while you still use the
/// `Target`, and never free both (`t.free()` frees it once; calling `free` on
/// both is a safe no-op on the second call but leaves the other wrapper dead
/// in between). `size()` on the returned `Texture` reports `(w, h)` while the
/// target is live; `update()` on it returns `false` because targets have no
/// CPU pixel buffer.
pub fn Target::as_texture(self : Target) -> Texture {
  { id: self.id }
}

///|
/// Frees the target's underlying registry texture (`BUI_texture_free` on
/// `self.id()`), releasing its CPU descriptor and letting the GPU device drop
/// its framebuffer texture on next sweep.
///
/// Equivalent to calling `Texture::free` on `as_texture()` (and distinct only
/// in name). Call once on the drawing thread after the frame using the target
/// has finished. Idempotent and serial-safe on C side: repeated calls are
/// no-ops. After freeing, `id()` still returns the old integer, `target` and
/// any `as_texture()` values are dead (`Texture::size()` -> `None`), and using
/// them as an `effect_to` destination or input fails / samples nothing valid.
///
/// Ownership cleanup, `Unit` return.
pub fn Target::free(self : Target) -> Unit {
  @bui.texture_free(self.id)
}

// ---- raster GPU attach -----------------------------------------------------

///|
/// Switches a raster to the GPU renderer for `window_handle` and returns
/// whether attach was accepted (`Bool`). A raster starts on the software
/// rasterizer (`Raster::new`); with `wait = false` (default) device creation
/// runs on a worker thread while drawing continues on software until
/// `gpu_poll()` switches over.
///
/// Parameters and handles:
/// - `window_handle`: `UInt64` native handle address, cast by FFI to C
///   `(void *)(uintptr_t)window_handle`. Pass `0UL` (`NULL`) for an offscreen
///   GPU raster (no window needed; read pixels back via `Raster` frame APIs).
///   On Windows pass the window's `HWND` value as `UInt64`. On X11/Linux, C
///   expects a POINTER to a `BuiGpuX11Window` C struct (`display`, `window`,
///   `visual` fields — see `GPU_raster.h`), copied during the call, NOT a raw
///   X11 window integer: because this signature takes `UInt64`, only pass a
///   real struct address if you obtained one from native code, otherwise use
///   `0UL`. Kit windows pass their own `BuiGpuX11Window` internally.
/// - `wait`: when `false` (default), returns `true` once background device
///   creation starts; poll `gpu_poll()` and check `gpu_pending()` each frame.
///   When `true`, waits synchronously for the worker thread to finish device
///   creation, runs `gpu_poll()` and returns whether GPU mode is now active
///   (`is_gpu()`).
///
/// Returns `true` immediately without creating anything if already attached
/// or an attach is already pending (`is_gpu() || gpu_pending()`). Returns
/// `false` when device creation could not start or (with `wait=true`) failed
/// — e.g. GPU feature `BUI_GPU` not compiled in, no GPU/driver, headless
/// machine without EGL/software GL support, or invalid window handle.
/// Available GPU renderers: Direct3D 11/12 on Windows, OpenGL 3.3 on Linux.
/// Raster `self` must be a live raster and calls happen on its drawing thread.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(64, 64).unwrap()
/// let started = r.gpu_attach(0UL)
/// let mut redraw_full = false
/// for _i = 0; _i < 1000 && r.gpu_pending(); _i = _i + 1 {
///   if r.gpu_poll() {
///     redraw_full = true
///   }
/// }
/// if r.gpu_poll() {
///   redraw_full = true
/// }
/// let using_gpu = r.is_gpu()
/// let active_api = r.gpu_api()
/// ignore((started, redraw_full, using_gpu, active_api))
/// r.gpu_release()
/// let _ = r.free()
/// ```
///
/// C: `int BUI_raster_gpu_attach(BuiRaster * r, void * window_handle, int wait)`
pub fn Raster::gpu_attach(
  self : Raster,
  window_handle : UInt64,
  wait? : Bool
) -> Bool {
  @bui.raster_gpu_attach(self.inner, window_handle, if wait.unwrap_or(false) { 1 } else { 0 }) != 0
}

///|
/// Checks whether an asynchronous GPU attach (or device-loss recovery state)
/// has changed the raster's renderer, switching to the ready GPU device if
/// its background creation succeeded. Returns `true` once when the renderer
/// changed — either switched from CPU to GPU (`r->gpu` installed and CPU pixel
/// buffers dropped) or switched back from GPU to CPU after a device-loss drop
/// — so the caller must redraw the whole frame when it sees `true`.
///
/// Returns `false` while creation is still pending (`bui_gpu_state` = 0), when
/// creation failed (which also clears `gpu_pending` and stays on CPU), or on
/// subsequent calls after the one-shot change flag was consumed. Safe to call
/// every frame (or in a pump loop while `gpu_pending()` is `true`); costs
/// little when nothing is pending (`gpu_poll` checks `gpu_pending` then
/// returns and clears the sticky `gpu_switched` flag, which device-loss
/// fallback also sets). Call on the raster's drawing thread.
///
/// C: `int BUI_raster_gpu_poll(BuiRaster * r)`
pub fn Raster::gpu_poll(self : Raster) -> Bool {
  @bui.raster_gpu_poll(self.inner) != 0
}

///|
/// Returns `true` while a background `gpu_attach` is still creating its GPU
/// device on the worker thread (`r->gpu_pending != NULL`), `false` once the
/// device is ready/failed (and `gpu_poll()` has consumed it), attached with
/// `wait=true`, released, or never attached.
///
/// A host polling on its event loop (rather than blocking with `wait=true`)
/// should keep polling `gpu_poll()` until `gpu_pending()` becomes `false`, so
/// even an otherwise idle window switches over promptly. Pure query on the
/// raster's state pointer, no device or window required to call.
///
/// C: `int BUI_raster_gpu_pending(const BuiRaster * r)`
pub fn Raster::gpu_pending(self : Raster) -> Bool {
  @bui.raster_gpu_pending(self.inner) != 0
}

///|
/// Frees the raster's GPU device (waiting for worker-thread device creation
/// that is still starting) and drops any pending attach, returning the raster
/// to the software renderer from its next frame. Safe to call when never
/// attached or already released (C frees NULL pointers as no-ops).
///
/// Call BEFORE destroying the native window the GPU swapchain/context draws
/// to, and before recreating GPU state. Does not free the `Raster` itself
/// (`Raster::free()` calls this internally before freeing the raster), does
/// not touch registry `Texture` or `Target` descriptors (device-specific GPU
/// copies/render-target framebuffers belonging to this device are released
/// with the device), and leaves `is_gpu()` `false` and `gpu_api()`
/// `GpuApi::Default` afterwards. Clears the raster's CPU width/height slots to
/// 0 until the next frame's begin/alloc resizes the software framebuffer.
///
/// C: `void BUI_raster_gpu_release(BuiRaster * r)`
pub fn Raster::gpu_release(self : Raster) -> Unit {
  @bui.raster_gpu_release(self.inner)
}

///|
/// Returns `true` iff this raster currently renders on an active GPU device
/// (`r->gpu != NULL` — after a `gpu_attach` succeeded and completed, or a
/// `wait=true` attach completed), and `false` while drawing on the CPU
/// software raster (including while `gpu_pending()` is still creating a
/// device, after `gpu_release()`, or after a device-loss fallback to CPU).
///
/// Availability query: this is the authoritative per-raster GPU status
/// (unlike `gpu_default()` or `gpu_api()` which are global startup settings).
/// On CPU rasters `Raster::effect`, `effect_to` and `target_clear` return
/// `false`. Pure C flag read on the drawing thread; no handles created/freed.
///
/// C: `int BUI_raster_is_gpu(const BuiRaster * r)`
pub fn Raster::is_gpu(self : Raster) -> Bool {
  @bui.raster_is_gpu(self.inner) != 0
}

///|
/// Returns the graphics API that this raster's GPU device actually runs on
/// (after any device fallback, e.g. D3D12 request falling back to D3D11):
/// `GpuApi::D3D11` or `GpuApi::D3D12` on Windows, `GpuApi::OpenGL` on Linux
/// OpenGL devices, and `GpuApi::Default` (`0`) whenever the raster draws on
/// the CPU (`!is_gpu()`, including while `gpu_pending()`).
///
/// Use this rather than global `gpu_api()` when you need the API of a specific
/// raster's live device (`gpu_api()` is the process-wide startup preference,
/// which never reflects per-device D3D12->D3D11 fallback or OpenGL on Linux).
/// Pure query, returns a value enum, no cleanup needed.
///
/// C: `BuiGpuApi BUI_raster_gpu_api(const BuiRaster * r)`
pub fn Raster::gpu_api(self : Raster) -> GpuApi {
  GpuApi::from_int(@bui.raster_gpu_api(self.inner))
}

// ---- render sink and native present ----------------------------------------

///|
/// A borrowed render-sink wrapper (C `BuiGpuSink` callback table wrapped by
/// an `@bui.GpuSink` handle) that routes BUI's primitive batch callbacks into
/// a specific `Raster` — obtained from `Raster::sink()`.
///
/// What the sink does: its C callbacks forward to `BUI_raster_begin_frame`,
/// `BUI_raster_set_clip`, `BUI_raster_triangles`, `BUI_raster_line` (1 px
/// segments), `BUI_raster_points`, `BUI_raster_text` and `BUI_raster_end_frame`
/// on the owning `BuiRaster`, so it works for both software and GPU rasters.
/// Install its raw handle globally with `@bui.gpu_backend_sink_set(Some(s.raw()))`
/// (C `GPU_backend_sink_set`, which stores the C struct pointer WITHOUT
/// copying) so BUI immediate-mode/batch drawing renders into that raster.
///
/// Ownership and lifetime: strictly BORROWED from the owning `Raster`. The C
/// `BuiGpuSink` lives inside the `BuiRaster` allocation (`&r->sink`), and the
/// `@bui.GpuSink` box is non-owning (`raw().is_owned()` is `false`, never freed
/// through this handle). Keeping this MoonBit `GpuSink` value alive does NOT
/// keep the `Raster` alive: the `Raster` (and its C `BuiRaster`) must outlive
/// every use and installation of the sink. If installed globally, call
/// `@bui.gpu_backend_sink_set(None)` (or install another sink) BEFORE calling
/// `Raster::free()` or letting the raster's GC ownership free it, or the global
/// sink pointer will dangle. `@kit.GpuSink` itself has no `free` method.
pub struct GpuSink {
  priv inner : @bui.GpuSink
}

///|
/// Returns the underlying `@bui.GpuSink` handle for escape-hatch calls into
/// `@bui` (for example `@bui.gpu_backend_sink_set(Some(s.raw()))` or
/// `@bui.gpu_backend_sink_get()` interop).
///
/// Ownership unchanged: the returned handle wraps the same borrowed C
/// `BuiGpuSink*` (`raw().is_owned()` is `false` for sinks from `Raster::sink()`);
/// never call freeing APIs on it and keep the source `Raster` alive for as long
/// as the returned handle is used or installed anywhere.
pub fn GpuSink::raw(self : GpuSink) -> @bui.GpuSink {
  self.inner
}

///|
/// Returns the render sink that draws primitive batches into this raster
/// (`&r->sink` in C) as a borrowed `GpuSink` (`Some` for every valid live
/// `Raster`, CPU or GPU; `None` only if C returns NULL, which never happens for
/// a non-NULL raster).
///
/// Borrowed lifetime: the returned `GpuSink` (and the `@bui.GpuSink` inside
/// `raw()`) points at a struct embedded in `self`'s C `BuiRaster`, not a heap
/// allocation of its own. Do not free it; do not use or leave it installed via
/// `@bui.gpu_backend_sink_set` after `self` has been freed (`self.free()`) or
/// garbage-collected. Because `@kit.GpuSink` holds only the non-owning C box,
/// hold your own reference to `self` while the sink is in use.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(32, 32).unwrap()
/// match r.sink() {
///   Some(sink) => {
///     let raw : @bui.GpuSink = sink.raw()
///     ignore(raw.is_owned())
///     @bui.gpu_backend_sink_set(Some(raw))
///     @bui.gpu_backend_sink_set(None)
///   }
///   None => ()
/// }
/// let _ = r.free()
/// ```
///
/// C: `const BuiGpuSink * BUI_raster_sink(BuiRaster * r)`
pub fn Raster::sink(self : Raster) -> GpuSink? {
  match @bui.raster_sink(self.inner) {
    Some(inner) => Some({ inner })
    None => None
  }
}

///|
/// Presents this raster's frame straight to a native window (or its GPU
/// swapchain target) and returns whether presentation was performed.
///
/// Behavior by backend:
/// - When `self.is_gpu()` (any platform): calls `bui_gpu_present(r->gpu, full)`
///   using the swapchain/drawable already chosen at `gpu_attach` time
///   (`window_handle` is not read in this branch). If present fails (device
///   lost), drops the GPU device back to CPU raster (`gpu_drop`, setting the
///   renderer-change flag for `gpu_poll()`) and STILL returns `true`.
/// - On Windows CPU raster: treats `window_handle` as an `HWND` pointer value
///   (`UInt64`), validates it with `IsWindow` and `GetDC`, and blits damaged
///   regions from `r->damage` (or the whole `w` x `h` frame when `full` is
///   `true`) via `SetDIBitsToDevice` (top-down 32-bit DIB rows). Returns `false`
///   if `window_handle == 0UL`, the HWND is invalid or `GetDC` fails; `true`
///   after blitting (`GdiFlush` included). Does not reset `r->damage` itself
///   (frame cycle reset happens in raster begin/end frame).
/// - On non-Windows CPU raster: ignores `window_handle` and `full` and always
///   returns `false` (CPU software present is implemented by kit's platform
///   window code on Linux, not this entry point).
///
/// Units and parameters: `window_handle` is a native pointer/handle address
/// as `UInt64` (`0UL` = NULL; on Windows CPU path an HWND, never an X11 id on
/// CPU since non-Windows CPU ignores it). `full` defaults to `false` (blit
/// only damaged regions on Windows CPU path); `true` forces whole-frame blit.
/// Call on the drawing/UI thread after drawing a frame. Kit-managed windows
/// already call this in their own present step — use directly only when
/// driving a `Raster` yourself.
///
/// C: `int BUI_raster_present_native(BuiRaster * r, void * window_handle, int full)`
pub fn Raster::present_native(
  self : Raster,
  window_handle : UInt64,
  full? : Bool
) -> Bool {
  @bui.raster_present_native(self.inner, window_handle, if full.unwrap_or(false) { 1 } else { 0 }) != 0
}
