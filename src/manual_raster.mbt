// Hand-written bindings: raster painting with pixel buffers and mesh arrays
// (the generated bindings cannot express the `BuiPixmap.px` / `idx` pointers).

///|
#borrow(r, px)
extern "c" fn mbx_raster_image_pixels_ffi(
  r : Raster,
  x : Float,
  y : Float,
  w : Float,
  h : Float,
  px : Bytes,
  iw : Int,
  ih : Int,
  format : Int,
  use_src : Int,
  sx : Float,
  sy : Float,
  sw : Float,
  sh : Float,
  key : UInt64,
  stream : UInt64,
  alpha : Float,
  flags : Int
) -> Unit = "mbx_raster_image_pixels"

///|
/// C: `void BUI_raster_widget(...)`
///
/// Immediate-mode raster drawing (unlike the retained `canvas_apply_item`
/// items): paints one widget-base box with rounded corners `corners`
/// (`BUI_CORNER_*` bits) and `radius` directly into `r`. `have` bits select
/// which colour arrays are passed (1 inner_top, 2 inner_bottom, 4 outline,
/// 8 emboss); absent ones are passed to C as `NULL` (their arrays are then
/// ignored and may be empty placeholders, e.g. `[]`). Colour arrays hold
/// straight-alpha `[r, g, b, a]` floats in `0.0..1.0`.
pub fn raster_widget_opts(
  r : Raster,
  x : Float,
  y : Float,
  w : Float,
  h : Float,
  radius : Float,
  corners : Int,
  have : Int,
  inner_top : FixedArray[Float],
  inner_bottom : FixedArray[Float],
  outline : FixedArray[Float],
  outline_width : Float,
  emboss : FixedArray[Float]
) -> Unit {
  mbx_raster_widget_opts_ffi(
    r, x, y, w, h, radius, corners, have, inner_top, inner_bottom, outline, outline_width, emboss,
  )
}

///|
/// C: `void BUI_raster_image(BuiRaster * r, float x, float y, float w, float h, const BuiPixmap * img, const float src[4], float alpha, int flags)`
///
/// Immediate-mode image draw: draws `px` (`iw` x `ih` pixels) into `(x, y, w, h)`
/// of raster `r`, filtered and multiplied by `alpha` with premultiplied
/// source-over. `format` is a `BUI_PIXMAP_*` value (`BUI_PIXMAP_ARGB` = `0` for
/// premultiplied `0xAARRGGBB`, or `BUI_PIXMAP_NV12_*` for NV12 video frames).
/// `src` is a source rect `[x, y, w, h]` in image pixels or `None` for all of it.
/// `key` names pixel content for the GPU cache (`0` hashes pixels each draw);
/// nonzero `stream` groups successive frames of one video stream (free its GPU
/// texture later with `image_forget(stream)` when done). `flags` are
/// `BUI_IMAGE_*` bits (e.g. `BUI_IMAGE_NEAREST`). `px` is borrowed for the call.
pub fn raster_image_pixels(
  r : Raster,
  x : Float,
  y : Float,
  w : Float,
  h : Float,
  px : Bytes,
  iw : Int,
  ih : Int,
  src : FixedArray[Float]?,
  key : UInt64,
  format : Int,
  stream : UInt64,
  alpha : Float,
  flags : Int
) -> Unit {
  let (use_src, sx, sy, sw, sh) = match src {
    Some(s) if s.length() >= 4 => (1, s[0], s[1], s[2], s[3])
    _ => (0, 0.0, 0.0, 0.0, 0.0)
  }
  mbx_raster_image_pixels_ffi(
    r, x, y, w, h, px, iw, ih, format, use_src, sx, sy, sw, sh, key, stream, alpha, flags,
  )
}

///|
#borrow(r, xyuv, cols, idx)
extern "c" fn mbx_raster_mesh_arrays_ffi(
  r : Raster,
  xyuv : FixedArray[Float],
  n_vtx : Int,
  cols : FixedArray[Int],
  idx : FixedArray[Int],
  n_idx : Int,
  flags : Int,
  tex : Int,
  use_clip : Int,
  cx0 : Float,
  cy0 : Float,
  cx1 : Float,
  cy1 : Float,
  ox : Float,
  oy : Float
) -> Unit = "mbx_raster_mesh_arrays"

///|
/// C: `void BUI_raster_mesh(BuiRaster * r, const BuiMeshVertex * vtx, int n_vtx, const void * idx, int n_idx, int flags, int tex, const float clip[4], float ox, float oy)`
///
/// Immediate-mode indexed triangle mesh draw into `r`: `xyuv` holds
/// `(x, y, u, v)` per vertex (length `>= 4 * n_vtx`), `cols` one `0xAABBGGRR`
/// colour per vertex (in-memory bytes `R, G, B, A`), `idx` 32-bit triangle
/// indices (`BUI_MESH_INDEX32` is OR'd into `flags` by the shim regardless of
/// the caller's `flags` value), sampling texture id `tex` (`BUI_texture_*`).
/// `clip` is `(x0, y0, x1, y1)` or `None` for no scissor rect; `ox`/`oy` offset
/// positions. The shim copies vertices into a temporary C array and frees it
/// before returning; nothing is drawn when `r` is invalid, `n_vtx <= 0` or
/// `n_idx <= 0`.
pub fn raster_mesh_arrays(
  r : Raster,
  xyuv : FixedArray[Float],
  n_vtx : Int,
  cols : FixedArray[Int],
  idx : FixedArray[Int],
  n_idx : Int,
  flags : Int,
  tex : Int,
  clip : FixedArray[Float]?,
  ox : Float,
  oy : Float
) -> Unit {
  let (use_clip, cx0, cy0, cx1, cy1) = match clip {
    Some(c) if c.length() >= 4 => (1, c[0], c[1], c[2], c[3])
    _ => (0, 0.0, 0.0, 0.0, 0.0)
  }
  mbx_raster_mesh_arrays_ffi(
    r, xyuv, n_vtx, cols, idx, n_idx, flags, tex, use_clip, cx0, cy0, cx1, cy1, ox, oy,
  )
}

///|
#borrow(px, out)
extern "c" fn mbx_pixmap_read_rgba_ffi(
  px : Bytes,
  iw : Int,
  ih : Int,
  format : Int,
  y0 : Int,
  rows : Int,
  out : Bytes,
  cap : Int
) -> Int = "mbx_pixmap_read_rgba"

///|
#borrow(r, inner_top, inner_bottom, outline, emboss)
extern "c" fn mbx_raster_widget_opts_ffi(
  r : Raster,
  x : Float,
  y : Float,
  w : Float,
  h : Float,
  radius : Float,
  corners : Int,
  have : Int,
  inner_top : FixedArray[Float],
  inner_bottom : FixedArray[Float],
  outline : FixedArray[Float],
  outline_width : Float,
  emboss : FixedArray[Float]
) -> Unit = "mbx_raster_widget_opts"

///|
/// C: `void BUI_pixmap_read(const BuiPixmap * img, int y0, int rows, uint32_t * dst)`
///
/// Rows `y0` up to (not including) `y0 + rows` of `px` (`iw` x `ih` pixels in
/// `format`, a `BUI_PIXMAP_*` value) converted/copied to premultiplied
/// `0xAARRGGBB` (`iw * rows * 4` bytes), or `None` for bad arguments
/// (`iw <= 0`, `ih <= 0`, `rows <= 0`, `y0 < 0`, `y0 + rows > ih` (computed
/// overflow-safely), or a `px` buffer shorter than a full `iw` x `ih` frame)
/// or a short C write. NV12 input is converted the way drawing converts it.
/// `px` is borrowed only for the duration of the call.
pub fn pixmap_read_rgba(
  px : Bytes,
  iw : Int,
  ih : Int,
  format : Int,
  y0 : Int,
  rows : Int
) -> Bytes? {
  if iw <= 0 || ih <= 0 || rows <= 0 || y0 < 0 ||
    iw > 100000000 || ih > 100000000 ||
    y0.to_int64() + rows.to_int64() > ih.to_int64() {
    return None
  }
  let need64 = iw.to_int64() * rows.to_int64() * 4L
  if need64 > 2147483647L {
    return None
  }
  let need = need64.to_int()
  let out = Bytes::make(need, b'\x00')
  if mbx_pixmap_read_rgba_ffi(px, iw, ih, format, y0, rows, out, need) == need {
    Some(out)
  } else {
    None
  }
}

///|
#borrow(src)
extern "c" fn mbx_raster_view_create_ffi(
  src : Raster,
  x0 : Int,
  y0 : Int,
  x1 : Int,
  y1 : Int
) -> Raster = "mbx_raster_view_create"

///|
/// Allocates non-owning view storage (`BUI_raster_view_size()` bytes), calls
/// `BUI_raster_view(src, view, x0, y0, x1, y1)` and returns a handle box whose
/// GC finalizer frees only the view struct storage (never `src`'s pixels or
/// sub-buffers). The returned handle has `is_owned() == false`; drawing into
/// it draws into the view rectangle of `src`. `None` on allocation failure or
/// null `src`.
pub fn raster_view_create(
  src : Raster,
  x0 : Int,
  y0 : Int,
  x1 : Int,
  y1 : Int
) -> Raster? {
  raster_opt(mbx_raster_view_create_ffi(src, x0, y0, x1, y1))
}

///|
#borrow(rgba)
extern "c" fn mbx_texture_create_ffi(
  w : Int,
  h : Int,
  rgba : Bytes,
  has_rgba : Int,
  pitch : Int
) -> Int = "mbx_texture_create"

///|
/// C: `int BUI_texture_create(int w, int h, const void * rgba, int pitch)`
///
/// Like `texture_create`, but `rgba` of `None` passes a NULL data pointer
/// (a transparent texture; the plain binding has no way to pass NULL).
/// Pixels are straight-alpha RGBA8 bytes (`R, G, B, A` in memory); `pitch` is
/// the row stride in bytes (`0` means `w * 4`). Returns the texture id (`> 0`,
/// `0` on failure). Textures are owned by the library, shared across rasters,
/// and released with `texture_free(tex)` on the drawing thread.
pub fn texture_create_nullable(w : Int, h : Int, rgba : Bytes?, pitch : Int) -> Int {
  match rgba {
    Some(b) => mbx_texture_create_ffi(w, h, b, 1, pitch)
    None => mbx_texture_create_ffi(w, h, b"", 0, pitch)
  }
}
