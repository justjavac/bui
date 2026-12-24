// GPU rendering settings, textures and render targets (C: BUI_gpu_* 8,
// BUI_texture_* 4, BUI_target_create, BUI_raster_gpu_attach/poll/pending/
// release/api/is_gpu, BUI_raster_sink).

///|
/// The graphics API of the GPU renderer (C: `BuiGpuApi`): Direct3D 11 and 12
/// on Windows, OpenGL elsewhere.
pub(all) enum GpuApi {
  /// No choice: what comes next in the order (the default).
  Default
  /// Direct3D 11 (`1`, Windows).
  D3D11
  /// Direct3D 12 (`2`, Windows).
  D3D12
  /// OpenGL (`3`).
  OpenGL
}

///|
/// Returns the `BuiGpuApi` integer (`0` default, `1` D3D11, `2` D3D12, `3` OpenGL).
pub fn GpuApi::to_int(self : GpuApi) -> Int {
  match self {
    Default => 0
    D3D11 => 1
    D3D12 => 2
    OpenGL => 3
  }
}

///|
/// Decodes a `BuiGpuApi` integer (`1` D3D11, `2` D3D12, `3` OpenGL; else `Default`).
pub fn GpuApi::from_int(v : Int) -> GpuApi {
  match v {
    1 => D3D11
    2 => D3D12
    3 => OpenGL
    _ => Default
  }
}

///|
/// Which GPU renders on a machine with two (C: `BuiGpuAdapter`).
pub(all) enum GpuAdapter {
  /// The display's GPU (the integrated one of hybrid laptops).
  Default
  /// The high-performance (discrete) GPU.
  HighPerformance
}

///|
/// Returns the `BuiGpuAdapter` integer (`0` default, `1` high-performance).
pub fn GpuAdapter::to_int(self : GpuAdapter) -> Int {
  match self {
    Default => 0
    HighPerformance => 1
  }
}

///|
/// Decodes a `BuiGpuAdapter` integer (`1` HighPerformance; else `Default`).
pub fn GpuAdapter::from_int(v : Int) -> GpuAdapter {
  match v {
    1 => HighPerformance
    _ => Default
  }
}

///|
/// C: `void BUI_gpu_set_default(int on)`
///
/// Whether new windows use the GPU renderer (off by default).
pub fn gpu_set_default(on : Bool) -> Unit {
  @bui.gpu_set_default(if on { 1 } else { 0 })
}

///|
/// C: `int BUI_gpu_default(void)`
pub fn gpu_default() -> Bool {
  @bui.gpu_default() != 0
}

///|
/// C: `void BUI_gpu_set_api(BuiGpuApi api)`
///
/// The app's choice for devices created from now on.
pub fn gpu_set_api(api : GpuApi) -> Unit {
  @bui.gpu_set_api(api.to_int())
}

///|
/// C: `BuiGpuApi BUI_gpu_api(void)`
///
/// The API new devices start on.
pub fn gpu_api() -> GpuApi {
  GpuApi::from_int(@bui.gpu_api())
}

///|
/// C: `void BUI_gpu_set_adapter(BuiGpuAdapter adapter)`
pub fn gpu_set_adapter(adapter : GpuAdapter) -> Unit {
  @bui.gpu_set_adapter(adapter.to_int())
}

///|
/// C: `BuiGpuAdapter BUI_gpu_adapter(void)`
pub fn gpu_adapter() -> GpuAdapter {
  GpuAdapter::from_int(@bui.gpu_adapter())
}

///|
/// C: `void BUI_gpu_set_slug(int on)`
///
/// Whether the GPU renderer draws text with Slug (outline shader) instead of
/// a glyph atlas.
pub fn gpu_set_slug(on : Bool) -> Unit {
  @bui.gpu_set_slug(if on { 1 } else { 0 })
}

///|
/// C: `int BUI_gpu_slug(void)`
pub fn gpu_slug() -> Bool {
  @bui.gpu_slug() != 0
}

// ---- textures --------------------------------------------------------------

///|
/// A `BUI_texture_*` RGBA texture (C texture id). Also what an `ImBuf` or a
/// `Video` frame can turn into (`ImBuf::texture`, `Video::texture`).
pub struct Texture {
  priv id : Int
}

///|
/// Adopts a raw `BUI_texture_*` id (> 0), or `None` for 0.
pub fn Texture::from_id(id : Int) -> Texture? {
  if id <= 0 {
    None
  } else {
    Some({ id })
  }
}

///|
/// The raw C texture id (for `CanvasItem::with_effect`, `Raster::effect`).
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
/// C: `int BUI_texture_create(int w, int h, const void * rgba, int pitch)`
///
/// Creates a `w` x `h` RGBA texture, transparent when `rgba` is `None` (else
/// copied from straight-alpha RGBA8 bytes `R, G, B, A` in memory, rows `pitch`
/// bytes apart with default `w * 4` and minimum `pitch = w * 4`; buffers too
/// short for `h` rows return `None`). Returns `None` on failure.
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
/// C: `int BUI_texture_update(int tex, int x, int y, int w, int h, const void * rgba, int pitch)`
///
/// Replaces a `w` x `h` sub-rectangle from straight-alpha RGBA8 pixels
/// (`R, G, B, A` in memory; `pitch` bytes between rows, default `w * 4`).
/// Returns whether it worked (`false` without calling C when `rgba` or `pitch`
/// is invalid or too short).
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
/// C: `int BUI_texture_size(int tex, int * r_w, int * r_h)`
///
/// The texture's size (`(w, h)`), or `None` when `tex` is not a live texture id
/// (render targets are textures too and report their size).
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
/// C: `void BUI_texture_free(int tex)`
pub fn Texture::free(self : Texture) -> Unit {
  @bui.texture_free(self.id)
}

// ---- render targets --------------------------------------------------------

///|
/// A render target's format (C: `BUI_TARGET_*`).
pub(all) enum TargetFormat {
  /// 8 bits per channel RGBA (`BUI_TARGET_RGBA8`, `0`).
  Rgba8
  /// 16-bit half-float per channel RGBA (`BUI_TARGET_RGBA16F`, `1`).
  Rgba16f
  /// 32-bit float per channel RGBA (`BUI_TARGET_RGBA32F`, `2`).
  Rgba32f
}

///|
/// Returns the C `BUI_TARGET_*` format integer (`0` RGBA8, `1` RGBA16F, `2` RGBA32F).
pub fn TargetFormat::to_int(self : TargetFormat) -> Int {
  match self {
    Rgba8 => 0
    Rgba16f => 1
    Rgba32f => 2
  }
}

///|
/// A texture an effect draws into instead of the raster's frame (C:
/// `BUI_target_create`). Its id is a BUI texture id: it can be sampled by
/// effects and freed with `BUI_texture_free` (`Target::free`).
pub struct Target {
  priv id : Int
}

///|
/// C: `int BUI_target_create(int w, int h, int format)`
///
/// A `w` x `h` target, transparent black until drawn into; `None` on failure.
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
/// The raw texture id of the target.
pub fn Target::id(self : Target) -> Int {
  self.id
}

///|
/// The target as a `Texture` (to sample it as an effect input).
pub fn Target::as_texture(self : Target) -> Texture {
  { id: self.id }
}

///|
/// Frees the target (its texture id).
pub fn Target::free(self : Target) -> Unit {
  @bui.texture_free(self.id)
}

// ---- raster GPU attach -----------------------------------------------------

///|
/// C: `int BUI_raster_gpu_attach(BuiRaster * r, void * window_handle, int wait)`
///
/// Switches the raster to the GPU renderer for `window_handle` (an HWND on
/// Windows, 0 for offscreen). `wait` creates the device synchronously.
pub fn Raster::gpu_attach(
  self : Raster,
  window_handle : UInt64,
  wait? : Bool
) -> Bool {
  @bui.raster_gpu_attach(self.inner, window_handle, if wait.unwrap_or(false) { 1 } else { 0 }) != 0
}

///|
/// C: `int BUI_raster_gpu_poll(BuiRaster * r)`
///
/// Switches over once the device is ready; `true` when the renderer changed
/// (the caller must redraw the whole frame).
pub fn Raster::gpu_poll(self : Raster) -> Bool {
  @bui.raster_gpu_poll(self.inner) != 0
}

///|
/// C: `int BUI_raster_gpu_pending(const BuiRaster * r)`
///
/// `true` while attach still creates the device.
pub fn Raster::gpu_pending(self : Raster) -> Bool {
  @bui.raster_gpu_pending(self.inner) != 0
}

///|
/// C: `void BUI_raster_gpu_release(BuiRaster * r)`
pub fn Raster::gpu_release(self : Raster) -> Unit {
  @bui.raster_gpu_release(self.inner)
}

///|
/// C: `int BUI_raster_is_gpu(const BuiRaster * r)`
pub fn Raster::is_gpu(self : Raster) -> Bool {
  @bui.raster_is_gpu(self.inner) != 0
}

///|
/// C: `BuiGpuApi BUI_raster_gpu_api(const BuiRaster * r)`
///
/// The API the raster's device runs on, `GpuApi::Default` on the CPU.
pub fn Raster::gpu_api(self : Raster) -> GpuApi {
  GpuApi::from_int(@bui.raster_gpu_api(self.inner))
}

// ---- render sink and native present ----------------------------------------

///|
/// A `BUI_gpu_sink` render sink (C: `BuiGpuSink`), e.g. the one a `Raster`
/// exposes for embedding the kit's drawing in a GPU pipeline.
pub struct GpuSink {
  priv inner : @bui.GpuSink
}

///|
/// The underlying `@bui.GpuSink` handle (escape hatch).
pub fn GpuSink::raw(self : GpuSink) -> @bui.GpuSink {
  self.inner
}

///|
/// C: `const BuiGpuSink * BUI_raster_sink(BuiRaster * r)`
///
/// A render sink that draws into this raster, or `None` when the raster has
/// none.
pub fn Raster::sink(self : Raster) -> GpuSink? {
  match @bui.raster_sink(self.inner) {
    Some(inner) => Some({ inner })
    None => None
  }
}

///|
/// C: `int BUI_raster_present_native(BuiRaster * r, void * window_handle, int full)`
///
/// Blits damaged regions (or everything when `full`) straight to a native
/// window (`window_handle`: an HWND on Windows, an `X11 Window`/Cocoa view
/// elsewhere per platform). Returns `false` when unsupported.
pub fn Raster::present_native(
  self : Raster,
  window_handle : UInt64,
  full? : Bool
) -> Bool {
  @bui.raster_present_native(self.inner, window_handle, if full.unwrap_or(false) { 1 } else { 0 }) != 0
}
