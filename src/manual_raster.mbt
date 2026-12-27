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
/// Paints one immediate-mode widget-base box (Blender's widget-base look)
/// directly into raster `r` with a vertical two-color inner gradient, an
/// outline, and an emboss line. Unlike `canvas_apply_item` items, nothing is
/// retained after this call.
///
/// Geometry and colors:
/// - `(x, y, w, h)` is the destination rectangle in raster pixels; `radius` is
///   the corner radius in pixels and `corners` is a `BUI_CORNER_*` bitmask
///   (`BUI_CORNER_TOP_LEFT`, `BUI_CORNER_TOP_RIGHT`, `BUI_CORNER_BOTTOM_RIGHT`,
///   `BUI_CORNER_BOTTOM_LEFT`, or `BUI_CORNER_ALL`); corners outside the mask
///   stay square.
/// - All four color arrays hold straight-alpha `[r, g, b, a]` floats in
///   `0.0..1.0`. `outline_width` is the outline thickness in pixels inside the
///   box edge; `emboss` is the color of the line just below the box.
///
/// `have` is a bitmask choosing which arrays are passed to C instead of
/// `NULL`: `1` selects `inner_top`, `2` selects `inner_bottom`, `4` selects
/// `outline`, and `8` selects `emboss` (other bits are ignored). For an absent
/// bit the corresponding array argument is ignored and may be an empty
/// placeholder such as `[]`. For a set bit the array **must have length at
/// least 4**, otherwise the C shim returns early and draws nothing at all
/// (there is no error return). Also draws nothing when `r` is NULL/invalid or
/// when clipped to an empty destination rect. Respects `r`'s current clip.
///
/// C: `void BUI_raster_widget(...)`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let r = raster_create(80, 40).unwrap()
///   let inner_top : FixedArray[Float] = [0.25, 0.3, 0.35, 1.0]
///   let inner_bottom : FixedArray[Float] = [0.15, 0.2, 0.25, 1.0]
///   let unused : FixedArray[Float] = []
///   raster_widget_opts(
///     r, 4.0, 4.0, 72.0, 32.0, 4.0, BUI_CORNER_ALL, 1 | 2,
///     inner_top, inner_bottom, unused, 0.0, unused,
///   )
///   raster_free(r)
/// }
/// ```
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
/// Draws an immediate-mode pixel buffer `px` (`iw` x `ih` source pixels, row
/// stride `iw`) into destination rectangle `(x, y, w, h)` in raster pixels of
/// `r`, scaled/filtered and multiplied by `alpha` (clamped to `0.0..1.0` by the
/// rasterizer) with premultiplied source-over blending. Drawing only: nothing
/// is retained from `px` or `src` after this call returns.
///
/// Pixel formats (`format`):
/// - `BUI_PIXMAP_ARGB` (`0`): premultiplied `0xAARRGGBB` values stored as
///   native-endian `uint32_t` words in `px`, so on little-endian platforms the
///   byte order per pixel is `B, G, R, A` (NOT straight RGBA bytes). Buffer
///   must hold at least `iw * ih * 4` bytes. Note that `raster_pixels` and
///   `imbuf_pixels` return this same `uint32` word layout, while
///   `texture_create_nullable` and `canvas_apply_item` take straight `R,G,B,A`
///   bytes instead.
/// - `BUI_PIXMAP_NV12_BT601` (`1`) or `BUI_PIXMAP_NV12_BT709` (`2`): limited-range
///   NV12 video frame (`iw * ih` luma bytes followed by `iw * ih / 2` interleaved
///   Cb/Cr bytes; needs `iw` and `ih` **even**, and buffer at least
///   `(iw * ih * 3 + 1) / 2` bytes). Converted to opaque ARGB on draw.
/// Pass only these three format constants.
///
/// `src` is an optional source rectangle `[sx, sy, sw, sh]` in image pixels:
/// values are clamped inside `0..iw`/`0..ih` by the rasterizer and drawing is
/// skipped if the resulting width or height is `<= 0`. Pass `None` (or a
/// `FixedArray` shorter than 4 elements, which is also treated as no `src`) to
/// draw the whole image. `alpha <= 0.0` draws nothing.
///
/// GPU texture caching (used by GPU renderers; software raster draws directly):
/// - `key` names the pixel content (`0` hashes the pixels on each draw; nonzero
///   keys let GPU renderers cache/reuse a texture — use a unique, content-stable
///   key and call `image_forget(key)` when the content is permanently gone).
/// - `stream` (`0` for still images): a nonzero id groups successive frames of
///   one video stream so GPU renderers keep one texture and update it in place
///   when `key` changes; call `image_forget(stream)` when done with the stream.
///
/// `flags` is `BUI_IMAGE_*` bits (`BUI_IMAGE_NEAREST` = `1` for nearest-texel
/// sampling, default `0` is bilinear). Silently does nothing (returns `Unit`)
/// when `r` or `px` is invalid, `iw <= 0 || ih <= 0`, `iw` or `ih` exceeds
/// `100000000`, or `px` is shorter than the format's required byte size.
///
/// C: `void BUI_raster_image(BuiRaster * r, float x, float y, float w, float h, const BuiPixmap * img, const float src[4], float alpha, int flags)`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let r = raster_create(16, 16).unwrap()
///   // iw=2, ih=1 -> two premultiplied 0xAARRGGBB pixels (red, blue), bytes B,G,R,A.
///   let px : Bytes = b"\x00\x00\xff\xff\xff\x00\x00\xff"
///   raster_image_pixels(
///     r, 0.0, 0.0, 16.0, 16.0, px, 2, 1, None, 0UL,
///     BUI_PIXMAP_ARGB, 0UL, 1.0, BUI_IMAGE_NEAREST,
///   )
///   raster_free(r)
/// }
/// ```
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
/// Draws an immediate-mode indexed triangle mesh into `r` (`n_idx / 3`
/// triangles, Dear ImGui draw-list style) sampling one shared texture `tex`.
///
/// - `xyuv`: flat `(x, y, u, v)` floats per vertex, position in pixels before
///   offset, texture coordinates `0.0..1.0` over the texture. Must have
///   `xyuv.length() >= 4 * n_vtx`.
/// - `cols`: one vertex color per vertex as `0xAABBGGRR` (in memory on
///   little-endian machines the bytes are `R, G, B, A`), **straight alpha**.
///   Must have `cols.length() >= n_vtx`.
/// - `idx`: 32-bit vertex indices into `0..n_vtx`, length `>= n_idx`
///   (`idx.length() >= n_idx`). `BUI_MESH_INDEX32` is OR'd into `flags` by the
///   C shim regardless of the caller's `flags`, so indices are always read as
///   32-bit integers.
/// - `tex`: texture id from `texture_create`/`texture_create_nullable` (or
///   `0` to sample solid white, useful for pure per-vertex colors).
/// - `flags`: `BUI_MESH_*` bits (`BUI_MESH_NEAREST` for nearest-texel sampling,
///   otherwise bilinear). `BUI_MESH_INDEX32` is added automatically.
///
/// Vertices are offset by `(ox, oy)` in pixels. `clip`, when `Some(c)` with
/// `c.length() >= 4`, is `(x0, y0, x1, y1)` in vertex space (it is also shifted
/// by `(ox, oy)` and truncated to whole pixels) and **narrows** `r`'s current
/// clip; `None` or a `Some` array shorter than 4 elements applies no extra mesh
/// clip. Blending is straight-alpha source-over of vertex color times sampled
/// texel.
///
/// The C shim builds a temporary `BuiMeshVertex[n_vtx]` array and frees it
/// before returning; none of the MoonBit arrays are retained. Returns `Unit`
/// and draws nothing when `r` or an array is invalid, `n_vtx <= 0` or
/// `n_idx <= 0`, any of the length checks above fails, or temporary allocation
/// fails.
///
/// C: `void BUI_raster_mesh(BuiRaster * r, const BuiMeshVertex * vtx, int n_vtx, const void * idx, int n_idx, int flags, int tex, const float clip[4], float ox, float oy)`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let r = raster_create(64, 64).unwrap()
///   let xyuv : FixedArray[Float] = [
///     4.0, 4.0, 0.0, 0.0,
///     60.0, 4.0, 1.0, 0.0,
///     4.0, 60.0, 0.0, 1.0,
///   ]
///   // 0x7F00FF00 is 0xAABBGGRR (alpha 0x7F, green 0xFF); positive Int32 literal.
///   let cols : FixedArray[Int] = [0x7F00FF00, 0x7F00FF00, 0x7F00FF00]
///   let idx : FixedArray[Int] = [0, 1, 2]
///   let clip : FixedArray[Float] = [0.0, 0.0, 64.0, 64.0]
///   raster_mesh_arrays(r, xyuv, 3, cols, idx, 3, BUI_MESH_NEAREST, 0, Some(clip), 0.0, 0.0)
///   raster_free(r)
/// }
/// ```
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
/// Converts or copies rows `[y0, y0 + rows)` (from `y0` up to but excluding
/// `y0 + rows`) of a full `iw` x `ih` source pixel buffer `px` in `format` into
/// a newly allocated `Bytes` buffer of exactly `iw * rows * 4` bytes.
///
/// Despite the `_rgba` name, the output is **premultiplied `0xAARRGGBB` stored
/// as native-endian `uint32_t` words**, the same layout as `raster_pixels` and
/// `imbuf_pixels` — NOT straight-alpha `R, G, B, A` byte order:
/// - On little-endian machines each pixel's 4 bytes at offset `4 * i` are
///   `out[4*i]` = blue, `out[4*i + 1]` = green, `out[4*i + 2]` = red, and
///   `out[4*i + 3]` = alpha (i.e. bytes `B, G, R, A` in memory).
/// - For `BUI_PIXMAP_ARGB` (`0`) input the `uint32_t` words are copied verbatim
///   (`px` must already contain premultiplied `0xAARRGGBB`).
/// - For `BUI_PIXMAP_NV12_BT601` (`1`) / `BUI_PIXMAP_NV12_BT709` (`2`) input each
///   pixel is converted from limited-range YCbCr to opaque premultiplied
///   `0xFFRRGGBB` (alpha byte `255`). Supply even `iw`/`ih` per the NV12 format
///   contract (NV12 UV row stride is `iw` bytes at half vertical resolution).
///
/// `px` is borrowed read-only for the duration of the call; the returned
/// `Bytes` is a fresh MoonBit-owned copy. Always pass a valid `BUI_PIXMAP_*`
/// format constant: upstream `BUI_pixmap_read` copies words only for format
/// `0` and runs NV12 conversion for anything else, while the shim's size check
/// assumes `iw * ih * 4` bytes for non-NV12 format numbers.
///
/// Returns `None` (allocating nothing on early validation failure) when:
/// - `iw <= 0`, `ih <= 0`, `rows <= 0`, or `y0 < 0`;
/// - `y0 + rows > ih` (evaluated in `Int64` so `y0 + rows` cannot overflow);
/// - `iw > 100000000` or `ih > 100000000`;
/// - output byte count `iw * rows * 4` exceeds `2147483647` (`Int` max);
/// - `px` is shorter than one full source frame (`iw * ih * 4` bytes for
///   non-NV12 formats, `(iw * ih * 3 + 1) / 2` bytes for the two NV12 formats);
/// - the C shim fails its buffer/capacity checks or reports a short write.
///
/// C: `void BUI_pixmap_read(const BuiPixmap * img, int y0, int rows, uint32_t * dst)`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   // One premultiplied opaque red pixel (0xFFFF0000): bytes B=0, G=0, R=255, A=255.
///   let px : Bytes = b"\x00\x00\xff\xff"
///   match pixmap_read_rgba(px, 1, 1, BUI_PIXMAP_ARGB, 0, 1) {
///     Some(out) => {
///       let byte_count = out.length()
///       let alpha_byte = out[3]
///       let _ = (byte_count, alpha_byte)
///     }
///     None => ()
///   }
/// }
/// ```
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
/// Creates a non-owning sub-rectangle raster **view** sharing `src`'s pixels,
/// for parallel or banded drawing into rectangle `[x0, x1) x [y0, y1)`.
///
/// C allocates `BUI_raster_view_size()` bytes of separate `BuiRaster` struct
/// storage, runs `BUI_raster_view(src, view, x0, y0, x1, y1)` (which shallowly
/// copies `*src` and intersects the clip rectangle), and wraps `view` in a
/// handle box with a custom GC finalizer. Key properties:
///
/// - **Coordinate frame and size**: `BUI_raster_view` copies `*src`, so the view
///   keeps `src`'s full pixel width/height (`raster_width`/`raster_height`) and
///   `src`'s coordinate origin — `(x0, y0)` is NOT remapped to `(0, 0)`. Only the
///   clip rectangle changes: drawing through the view touches pixels inside the
///   intersection of `src`'s **current clip** and `[x0, x1) x [y0, y1)` clamped
///   to `[0, src_w] x [0, src_h]`. Passing an empty/inverted rect yields an empty
///   clip (view handle still returned).
/// - **Shared pixels, no ownership of pixels**: drawing into the view writes
///   directly into `src`'s pixel buffer. Views only draw — they do not run
///   frame brackets or compute damage for `src` (`BUI_raster_end_frame` on
///   `src` compares `src`'s own `prev` buffer, so damage `src` or draw in a way
///   you account for when presenting).
/// - **Handle ownership**: the returned handle has `is_owned() == false`, so
///   `raster_free(view)` is a **no-op**. The separate view `BuiRaster` struct
///   allocation itself is freed automatically by the view box's own GC
///   finalizer when the returned handle becomes unreachable — never `free()`
///   its pointer manually and never pass it as `src` to `raster_free`.
/// - **Source lifetime (critical)**: `src`'s underlying `BuiRaster` and pixel
///   buffer must stay alive and **un-resized** for as long as the view exists or
///   is used. The view stores a raw copy of `src`'s pixel pointer: freeing `src`
///   (`raster_free(src)` or GC of an owned `src` handle), or resizing `src` via
///   `raster_begin_frame(src, new_w, new_h)` with a different size (which
///   reallocates pixels), leaves the view pointing at freed memory. Keep the
///   `src` handle reachable and draw only while its pixel buffer is stable.
/// - **Threading**: views over disjoint rectangles may draw concurrently from
///   different worker/band threads (drawing primitives only; not frame/present
///   calls).
///
/// Returns `None` when `src` is NULL/invalid (its C `BuiRaster*` is NULL) or on
/// allocation failure of the view struct or box.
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
/// Creates a library-owned RGBA8 texture from optional pixel data (nullable
/// variant of `texture_create`: passing `None` passes a NULL data pointer to C,
/// which allocates a fully transparent `w` x `h` texture).
///
/// Pixel format and row stride:
/// - Pixels are **straight-alpha RGBA8 bytes in memory order `R, G, B, A`** (4
///   bytes per pixel; not premultiplied and not `0xAARRGGBB` — that differs
///   from `raster_image_pixels` and `pixmap_read_rgba`). Pixels are copied into
///   library-owned memory before returning, so `rgba` is borrowed only during
///   the call and never retained.
/// - `pitch` is the source row stride in bytes. `pitch <= 0` means `w * 4` (tightly
///   packed). For `Some(rgba)` with positive `pitch`, the shim requires
///   `pitch >= w * 4` and `rgba.length() >= (h - 1) * pitch + w * 4` (the last
///   row needs `w * 4` bytes, earlier rows need the full stride step); invalid
///   pitch or a short buffer returns `0` without calling C.
/// - Dimensions: the C shim pre-check allows `1..100000000`, but upstream
///   `BUI_texture_create` additionally rejects `w > 16384` or `h > 16384`, so
///   successful textures require `1 <= w <= 16384` and `1 <= h <= 16384`.
///
/// Returns the texture id (`> 0`) on success or `0` on failure (bad size/pitch,
/// short `rgba`, or allocation/registry failure).
///
/// Ownership and lifetime: textures are owned by the library (not by MoonBit GC
/// — the returned value is a plain `Int` id) and shared by every raster, CPU or
/// GPU. Create, update (`texture_update`) and free (`texture_free(tex)`) on the
/// thread that draws; drawing only reads them (including from band threads).
/// You must explicitly call `texture_free(tex)` once you are done with a nonzero
/// id, or the texture stays registered in the library.
///
/// C: `int BUI_texture_create(int w, int h, const void * rgba, int pitch)`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   // Two straight-alpha RGBA8 pixels: opaque red then opaque green.
///   let rgba : Bytes = b"\xff\x00\x00\xff\x00\xff\x00\xff"
///   let tex = texture_create_nullable(2, 1, Some(rgba), 0)
///   if tex > 0 {
///     let w : FixedArray[Int] = [0]
///     let h : FixedArray[Int] = [0]
///     let ok = texture_size(tex, w, h)
///     let _ = ok
///     texture_free(tex)
///   }
///   let blank = texture_create_nullable(4, 4, None, 0)
///   if blank > 0 {
///     texture_free(blank)
///   }
/// }
/// ```
pub fn texture_create_nullable(w : Int, h : Int, rgba : Bytes?, pitch : Int) -> Int {
  match rgba {
    Some(b) => mbx_texture_create_ffi(w, h, b, 1, pitch)
    None => mbx_texture_create_ffi(w, h, b"", 0, pitch)
  }
}
