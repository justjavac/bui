// Images: decoded buffers, the decode cache and frame animations
// (C: BK_image_*, BK_imbuf_*, BK_anim_open/next/info/free,
//  BK_node_set_image/set_imbuf/set_image_source/set_image_frame,
//  BUI_image_forget).

///|
/// Header information of an image (`BKImageInfo`) as reported by `image_probe`,
/// `image_probe_file` and `image_info` — read from the file/stream header
/// without decoding pixel buffers.
pub(all) struct ImageInfo {
  /// Source file format id: one of the `@bui.BK_IMAGE_*` constants
  /// (`@bui.BK_IMAGE_PNG` = `1`, `JPEG` = `2`, `WEBP` = `3`, `GIF` = `4`,
  /// `BMP` = `5`, `TGA` = `6`, `QOI` = `7`, `HDR` = `8`, `PNM` = `9`, `SVG` = `10`,
  /// `TIFF` = `12`, `EXR` = `13`, `AVIF` = `14`, `JXL` = `15`, `HEIC` = `16`;
  /// `0` = `BK_IMAGE_NONE`). Use `image_format_name(format)` for a lowercase
  /// name such as `"png"`. This is a container/codec id, not a pixel layout.
  format : Int
  /// Intrinsic display width in pixels from the header. For sizeless vector
  /// images (an SVG with percentage or missing `width`) this is a width chosen
  /// for its `viewBox` aspect ratio (`BK_IMAGE_INFO_NO_WIDTH` set), or `300`
  /// when there is no ratio either (`BK_IMAGE_INFO_NO_RATIO` set, `300 x 150`
  /// fallback). Use `width` together with `flags` when sizing layout.
  width : Int
  /// Intrinsic display height in pixels from the header. For sizeless SVGs
  /// this is the ratio-matching height (with `NO_HEIGHT` flag), or `150` for
  /// the `300 x 150` fallback when no viewBox ratio is known (`NO_RATIO`).
  height : Int
  /// Number of frames (`>= 1` for images BUI reads; `1` for still images,
  /// greater than `1` for multi-frame animated formats such as animated GIF
  /// or WebP).
  frames : Int
  /// Bitmask of `@bui.BK_IMAGE_INFO_*` flags (`0` for plain raster images):
  /// `BK_IMAGE_INFO_VECTOR` (`1`, vector image such as SVG that can rasterize
  /// sharply at other sizes), `BK_IMAGE_INFO_NO_WIDTH` (`2`, no natural
  /// width), `BK_IMAGE_INFO_NO_HEIGHT` (`4`, no natural height) and
  /// `BK_IMAGE_INFO_NO_RATIO` (`8`, no intrinsic aspect ratio — CSS `300 x 150`
  /// default box applies). Combine/test with bitwise `&`.
  flags : Int
}

///|
fn image_info_from_bui(info : @bui.ImageInfo) -> ImageInfo {
  {
    format: info.get_format(),
    width: info.get_width(),
    height: info.get_height(),
    frames: info.get_frames(),
    flags: info.get_flags(),
  }
}

///|
/// Counters and memory totals of the shared image decode cache
/// (`BKImageStats`, returned by `image_stats()` as a snapshot value).
///
/// Byte totals (`budget`, `bytes`) are `UInt64` byte counts of **decoded
/// pixels** (not compressed file sizes); counts (`entries`, `pending`,
/// `decoded`, `failed`, `evicted`, `cancelled`) are `Int`. Cumulative counters
/// accumulate since process start and are reset to `0` by `image_exit()`.
pub(all) struct ImageStats {
  /// Maximum decoded pixel bytes the cache tries to retain before evicting
  /// least-recently-used entries (default 256 MiB = `268435456` bytes;
  /// changed with `image_set_budget`).
  budget : UInt64
  /// Decoded pixel bytes currently held by settled entries in the cache.
  bytes : UInt64
  /// Number of settled (finished and cached) entries currently in the cache.
  entries : Int
  /// Number of decode requests currently queued for or running on background
  /// worker threads.
  pending : Int
  /// Cumulative number of decodes completed successfully since process start
  /// (or since `image_exit` reset the statistics).
  decoded : Int
  /// Cumulative number of failed decodes (missing files, bad data or
  /// unsupported formats) since start or `image_exit`.
  failed : Int
  /// Cumulative number of settled cache entries evicted to stay within
  /// `budget` (or on cache pressure) since start or `image_exit`.
  evicted : Int
  /// Cumulative number of queued/in-flight decode requests cancelled (for
  /// example when no node draws them any more) since start or `image_exit`.
  cancelled : Int
  /// Total time worker threads spent inside decoding, in **milliseconds**,
  /// summed across workers (thread CPU/wall time spent decoding, not elapsed
  /// wall-clock time since process start).
  decode_ms : Double
}

///|
/// A decoded image frame buffer (`BKImBuf`).
///
/// Pixel storage for normal images is premultiplied `0xAARRGGBB` (each pixel
/// a `uint32_t` with alpha in bits `24..31` and RGB already multiplied by
/// alpha; see `pixels`). Video frames can use NV12 pixel storage internally.
///
/// Ownership: instances from `ImBuf::decode`, `decode_frame`, `load`,
/// `from_rgba`, `from_argb` and `AnimFrames::next` are **owned** (`owned =
/// true`) — release them deterministically with `.free()` (returns `true` on
/// first release, `false` thereafter) or let their GC box finalizer free them
/// eventually. The C buffer can be **borrowed** by nodes (`Node::set_imbuf`)
/// and canvas items (`ImageSource::ImBuf` / `CanvasItem.imbuf`): while
/// borrowed there, **never call `.free()` on it yourself**, because the node
/// or item keeps a raw C pointer and would read freed memory on its next draw.
pub struct ImBuf {
  priv inner : @bui.ImBuf
  priv owned : Bool
}

///|
/// Returns the underlying `@bui.ImBuf` handle (escape hatch for `@bui`
/// functions). Borrowed wrapper semantics apply: pass it to `@bui` functions
/// that take a `BKImBuf*`, but release lifetime through this wrapper's
/// `.free()` rather than calling `@bui.imbuf_free` behind the wrapper (which
/// would bypass wrapper state).
pub fn ImBuf::raw(self : ImBuf) -> @bui.ImBuf {
  self.inner
}

///|
/// Releases this `ImBuf` if it is owned and still alive, returning `true`
/// when it actually freed the C buffer.
///
/// Returns `false` without doing anything when `self` is a borrowed handle
/// (`owned == false`), when the underlying `@bui` box is non-owning, or when
/// this buffer was already freed — so calling `.free()` twice is safe
/// and idempotent. Never call `.free()` while a node or canvas item still
/// borrows this buffer (see `Node::set_imbuf` and `ImageSource`).
///
/// C: `void BK_imbuf_free(BKImBuf * ib)`
pub fn ImBuf::free(self : ImBuf) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.imbuf_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// Decodes encoded image bytes `data` synchronously on the calling thread
/// into an owned `ImBuf`, or returns `None` on failure.
///
/// Formats: formats compiled into this build — PNG, JPEG, WebP, GIF, BMP, TGA,
/// QOI, HDR, PNM, SVG, TIFF, and optional EXR, AVIF, JXL, HEIC only when their
/// codec features were enabled (the default `build_kit.py` profile omits EXR,
/// AVIF and JXL). Unrecognized signatures, corrupt/truncated data, unsupported
/// codecs and allocation failure all return `None`. EXIF orientation metadata
/// is applied to decoded pixels and output dimensions.
///
/// Sizing: `max_w` and `max_h` (both optional `Int` pixels, default `0`) bound
/// the result proportionally with CSS `contain` semantics — the decoded image
/// fits within `max_w` x `max_h` preserving aspect ratio and is **never
/// upscaled**; `0` leaves that side unconstrained (both omitted/`0` decodes at
/// intrinsic size). C side and total-pixel caps still apply.
///
/// Multi-frame inputs: for still images `frames()` is `1`. For animated
/// sources (GIF, animated WebP, AVIF sequences, animated JXL) `decode`
/// decodes all frames into one multi-frame `ImBuf` (`frames() > 1`, per-frame
/// `delay(frame)` and `loops()` populated), capped to at most `2^25` pixels
/// (~128 MiB of RGBA pixels) total so extremely large animations can be
/// truncated to fewer frames. To step frames lazily one at a time instead, use
/// `AnimFrames::open`/`next` or `decode_frame`. The returned buffer is owned:
/// release with `.free()`. `data` is only borrowed for the duration of the call.
///
/// C: `BKImBuf * BK_imbuf_decode(const void * data, size_t len, int max_w, int max_h)`
pub fn ImBuf::decode(data : Bytes, max_w? : Int, max_h? : Int) -> ImBuf? {
  match @bui.imbuf_decode(data, data.length().to_uint64(), max_w.unwrap_or(0), max_h.unwrap_or(0)) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Decodes a single zero-based frame `frame` from encoded image bytes `data`
/// (synchronously on the calling thread), returning an **owned** `ImBuf` or
/// `None`.
///
/// - `frame` is `0`-based (`0` = first frame); `frame < 0` returns `None`
///   immediately. For animated sources (GIF / animated WebP / sequences) C
///   decodes forward up to `frame` and returns just that one frame, so the
///   returned `ImBuf` has **`frames() == 1`** — read its pixels with
///   `pixels(0)` / `rgba(0)` and size with `size()`, **not** `pixels(frame)`.
/// - Returns `None` when `frame` is past the end of the animation (stepping
///   wraps before reaching it), for invalid bytes, unsupported codecs or
///   allocation failure. For non-animated (still) images C ignores which
///   non-negative `frame` was requested and decodes the still image.
/// - `max_w` and `max_h` behave exactly as in `ImBuf::decode` (fit within
///   those pixel dimensions, preserving aspect ratio, never upscaling; `0`
///   leaves that side free).
///
/// C: `BKImBuf * BK_imbuf_decode_frame(const void * data, size_t len, int frame, int max_w, int max_h)`
pub fn ImBuf::decode_frame(
  data : Bytes,
  frame : Int,
  max_w? : Int,
  max_h? : Int
) -> ImBuf? {
  match @bui.imbuf_decode_frame(
    data,
    data.length().to_uint64(),
    frame,
    max_w.unwrap_or(0),
    max_h.unwrap_or(0),
  ) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Loads and decodes an image from a local filesystem file `path` (UTF-8
/// path, converted to wide characters on Windows), returning an owned
/// `ImBuf` or `None`.
///
/// This is the file equivalent of `ImBuf::decode` (it reads the file from disk
/// and calls `BK_imbuf_decode` on its bytes): `max_w`/`max_h` fit within those
/// pixel bounds without upscaling (`0` = unconstrained on that side), still
/// images yield 1 frame, animated files yield a multi-frame `ImBuf` (subject
/// to the same ~128 MiB total pixel cap), and pixels are premultiplied
/// `0xAARRGGBB`. Returns `None` when the file does not exist, cannot be opened
/// or read, is empty or >= 2 GiB, has an unsupported/uncompiled format, or on
/// allocation failure. Synchronous I/O runs on the calling thread. `path` is
/// copied for the C call and not retained.
///
/// C: `BKImBuf * BK_imbuf_load(const char * path, int max_w, int max_h)`
pub fn ImBuf::load(path : String, max_w? : Int, max_h? : Int) -> ImBuf? {
  match @bui.imbuf_load(path, max_w.unwrap_or(0), max_h.unwrap_or(0)) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Builds an owned, single-frame `ImBuf` from straight (unpremultiplied)
/// RGBA8 bytes and premultiplies it internally.
///
/// - `rgba` is `Bytes` in `R, G, B, A` byte order per pixel (red first, alpha
///   last — e.g. opaque red is `\xff\x00\x00\xff`), **not** `0xAARRGGBB` words.
/// - `w` and `h` are pixel dimensions (`1..=100000000`, subject also to C
///   engine side/pixel caps).
/// - `stride` is the row stride in bytes (distance from row `y` start to row
///   `y+1` start, allowing padded rows). Omit or pass `0` for tightly packed
///   `w * 4` bytes per row. Negative `stride` is rejected (`None`); positive
///   `stride` must satisfy `w * 4 <= stride <= 400000000`.
/// - `rgba` must contain at least `(h - 1) * stride + w * 4` bytes (padding
///   after the last row is not required). The wrapper checks all sizes
///   overflow-safely before calling C and returns `None` if any check fails or
///   allocation fails.
///
/// The C buffer stores premultiplied `0xAARRGGBB` words (`pixels(0)` exposes
/// that premultiplied form; `rgba(0)` round-trips to straight RGBA). The
/// caller's `rgba` bytes are copied during conversion and never mutated. Free
/// the returned handle with `ImBuf::free` when done.
///
/// Example:
/// ```mbt nocheck
/// let rgba : Bytes = b"\xff\x00\x00\xff\x00\x80\xff\x80"
/// match ImBuf::from_rgba(rgba, 2, 1, stride=8) {
///   Some(ib) => {
///     let size = ib.size()
///     let premul = ib.pixels(0)
///     let back = ib.rgba(0)
///     ignore((size, premul, back, ib.format(), ib.frames()))
///     let _ = ib.free()
///   }
///   None => ()
/// }
/// ```
///
/// C: `BKImBuf * BK_imbuf_from_rgba(const unsigned char * rgba, int w, int h, int stride)`
pub fn ImBuf::from_rgba(rgba : Bytes, w : Int, h : Int, stride? : Int) -> ImBuf? {
  if w <= 0 || h <= 0 || w > 100000000 || h > 100000000 {
    return None
  }
  let st = match stride {
    Some(s) if s > 0 => s
    Some(s) if s < 0 => return None
    _ => w * 4
  }
  if st < w * 4 || st > 400000000 {
    return None
  }
  let need64 = (h.to_int64() - 1L) * st.to_int64() + (w.to_int64() * 4L)
  if need64 > rgba.length().to_int64() {
    return None
  }
  match @bui.imbuf_from_rgba(rgba, w, h, stride.unwrap_or(0)) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Builds an owned, single-frame `ImBuf` by copying premultiplied `0xAARRGGBB`
/// pixels from `argb`.
///
/// `argb` is laid out as `w * h` consecutive native-endian `uint32_t` words,
/// each `0xAARRGGBB` (`A` in bits `24..31`, RGB already premultiplied by `A`).
/// On little-endian machines each 4-byte group in `argb` is `[B, G, R, A]`:
/// byte 0 blue, byte 1 green, byte 2 red, byte 3 alpha (this is exactly the
/// layout produced by `ImBuf::pixels` and by `Raster::pixels()` after
/// `set_alpha(true)`). Rows are tightly packed with stride `w * 4` bytes.
///
/// Requires `w, h` in `1..=100000000` and `argb.length() >= w * h * 4`
/// (checked with 64-bit math), plus C side/pixel-limit and allocation checks —
/// returns `None` otherwise. Pixels are `memcpy`-copied into a new 1-frame
/// buffer (`frames() == 1`), so `argb` is borrowed only during the call and
/// not modified. Free the result with `ImBuf::free`.
///
/// C: `BKImBuf * BK_imbuf_from_argb(const uint32_t * argb, int w, int h)`
pub fn ImBuf::from_argb(argb : Bytes, w : Int, h : Int) -> ImBuf? {
  if w <= 0 || h <= 0 || w > 100000000 || h > 100000000 {
    return None
  }
  if w.to_int64() * h.to_int64() * 4L > argb.length().to_int64() {
    return None
  }
  match @bui.imbuf_from_argb(argb, w, h) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Returns the pixel dimensions `(width, height)` in pixels of this buffer's
/// frames (`w`, `h` outputs of `BK_imbuf_size`). Does not vary per frame.
///
/// Note C `BK_imbuf_size` also returns the frame count, which this wrapper
/// discards — call `frames()` for that count. Use `(width, height)` to compute
/// byte offsets into `pixels(frame)` or `rgba(frame)` or to size a texture for
/// `texture_update`.
///
/// C: `int BK_imbuf_size(const BKImBuf * ib, int * r_w, int * r_h)`
pub fn ImBuf::size(self : ImBuf) -> (Int, Int) {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  let _ = @bui.imbuf_size(self.inner, w, h)
  (w[0], h[0])
}

///|
/// Returns the number of frames stored in this `ImBuf` (`1` for a still image
/// or a single frame decoded with `decode_frame` or `AnimFrames::next`, `> 1`
/// for a multi-frame animation decoded with `ImBuf::decode`/`load`).
///
/// This is the integer return value of C `BK_imbuf_size` (which fills `w`/`h`
/// as a side effect and returns the frame count). Valid indices passed to
/// `pixels(frame)`, `rgba(frame)` and `delay(frame)` are `0..frames() - 1`.
///
/// C: `int BK_imbuf_size(const BKImBuf * ib, int * r_w, int * r_h)`
pub fn ImBuf::frames(self : ImBuf) -> Int {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  @bui.imbuf_size(self.inner, w, h)
}

///|
/// Returns the source file format id of this buffer (`ib->ftype`), i.e. one of
/// the `@bui.BK_IMAGE_*` constants such as `@bui.BK_IMAGE_PNG` (`1`),
/// `@bui.BK_IMAGE_GIF` (`4`) or `@bui.BK_IMAGE_VIDEO` (`11`), or
/// `@bui.BK_IMAGE_NONE` (`0`) for an unset/empty format.
///
/// Pair with `image_format_name(self.format())` to get `"png"`, `"gif"`, etc.
/// Note this is the **file format** id, not the internal pixel layout enum
/// (`BUI_PIXMAP_*`): even PNG buffers decoded to premultiplied `0xAARRGGBB`
/// return `BK_IMAGE_PNG` here.
///
/// C: `int BK_imbuf_format(const BKImBuf * ib)`
pub fn ImBuf::format(self : ImBuf) -> Int {
  @bui.imbuf_format(self.inner)
}

///|
/// Returns how long frame `frame` should be displayed during animation
/// playback, in **milliseconds** (`BK_imbuf_delay`).
///
/// `frame` is zero-based (`0` = first frame). Returns `0` for still images,
/// for single-frame buffers (`frames() == 1` has no per-frame delay table),
/// and for out-of-range `frame` values. Animation loop count comes from
/// `loops()`, not from this value.
///
/// C: `int BK_imbuf_delay(const BKImBuf * ib, int frame)`
pub fn ImBuf::delay(self : ImBuf, frame : Int) -> Int {
  @bui.imbuf_delay(self.inner, frame)
}

///|
/// Returns the animation loop count requested by the file (`BK_imbuf_loops`):
/// `0` means **loop forever**, and a positive value `n` means the number of
/// loops specified by the format's metadata. Returns `0` (loop forever / no
/// loop metadata) for still images or non-animated buffers.
///
/// Used by kit playback for animated image sources; a caller stepping
/// `AnimFrames::next` manually reads the same value from `AnimFrames::info()`.
///
/// C: `int BK_imbuf_loops(const BKImBuf * ib)`
pub fn ImBuf::loops(self : ImBuf) -> Int {
  @bui.imbuf_loops(self.inner)
}

///|
/// Returns a **copy** of frame `frame`'s pixels as `Bytes` of `w * h * 4`
/// bytes (`w` and `h` from `size()`), in premultiplied `0xAARRGGBB` `uint32_t`
/// word layout.
///
/// Each pixel is a native-endian `uint32_t` `0xAARRGGBB` (RGB channels already
/// multiplied by alpha/255). On little-endian machines the four bytes per
/// pixel are `[B, G, R, A]` at offsets `(y * w + x) * 4 + 0..3` — do not treat
/// them as straight `R, G, B, A` (use `rgba(frame)` for straight `R, G, B, A`).
///
/// Returns `None` when `frame < 0` or `frame >= frames()`, when pixel storage
/// is not premultiplied ARGB (for example an NV12 video frame buffer — use
/// `rgba(frame)` which converts NV12 for you), or on copy/size failure. The
/// returned `Bytes` is an independent MoonBit copy and stays valid after
/// `ib.free()`. Suitable directly as `px` for `Raster::image` or
/// `ImBuf::from_argb`.
///
/// C: `const uint32_t * BK_imbuf_pixels(const BKImBuf * ib, int frame)`
pub fn ImBuf::pixels(self : ImBuf, frame : Int) -> Bytes? {
  @bui.imbuf_pixels(self.inner, frame)
}

///|
/// Returns a **copy** of frame `frame` as straight (unpremultiplied) RGBA8
/// bytes in `R, G, B, A` order — `w * h * 4` bytes, `w` and `h` from `size()`
/// with tight row stride `w * 4`.
///
/// Byte `0` is red, byte `1` green, byte `2` blue and byte `3` straight alpha
/// (all `0..255` as `Byte`). Internal premultiplied ARGB pixels are
/// unpremultiplied (and NV12 video frames converted via `BUI_pixmap_read` then
/// unpremultiplied), so this works even where `pixels(frame)` returns `None`
/// for NV12. Returns `None` when `w <= 0` or `h <= 0`, when `frame` is outside
/// `0..frames() - 1`, or if the C conversion fails. The returned `Bytes` is a
/// fresh MoonBit buffer owned by the caller (no `.free()` needed).
///
/// C: `int BK_imbuf_rgba(const BKImBuf * ib, int frame, unsigned char * dst)`
pub fn ImBuf::rgba(self : ImBuf, frame : Int) -> Bytes? {
  let (w, h) = self.size()
  if w <= 0 || h <= 0 {
    return None
  }
  let n = w * h * 4
  let out = Bytes::make(n, b'\x00')
  if @bui.imbuf_rgba(self.inner, frame, out) != 0 {
    Some(out)
  } else {
    None
  }
}

///|
/// Uploads frame `frame` as a **new** library-owned RGBA8 texture
/// (`BUI_texture_*`) for textured meshes (`Raster::mesh`) or effects, and
/// returns its texture id (`Int`).
///
/// Texture pixels are straight (unpremultiplied) RGBA8 bytes (`R, G, B, A` in
/// memory), matching `BUI_texture_*` and Dear ImGui conventions. The returned
/// id is `> 0` on success, or `0` on failure (out-of-range `frame`, frame too
/// wide for C's band conversion buffer — width above 16384 pixels — or
/// allocation/upload failure).
///
/// Ownership: texture ids live in a library-global registry shared by all
/// rasters (CPU and GPU); they are **not** freed by `ImBuf::free()` or by GC.
/// Release a texture you own with `@bui.texture_free(tex)` (or wrap with
/// `Texture::from_id(tex)` and use `Texture::free()`) on the thread that draws.
/// To update an existing texture with the next animation frame without
/// allocating a new texture each frame, use `texture_update(frame, tex)`.
///
/// C: `int BK_imbuf_texture(const BKImBuf * ib, int frame)`
pub fn ImBuf::texture(self : ImBuf, frame : Int) -> Int {
  @bui.imbuf_texture(self.inner, frame)
}

///|
/// Replaces the entire contents of an existing texture `tex` with frame
/// `frame` of this buffer (converted to straight RGBA8), returning `true` on
/// success and `false` on failure.
///
/// Constraints checked by C before touching the texture: `tex` must be `> 0`
/// and name a live texture (`BUI_texture_size` succeeds), `frame` must be in
/// `0..frames() - 1`, and the texture's dimensions must **exactly equal** this
/// buffer's `(w, h)` pixel size. Returns `false` (leaving the texture's
/// contents unchanged on size/argument rejection) if any check fails or a row
/// update fails. Does not create or free `tex` — the texture id remains owned
/// by you and must eventually be freed with `@bui.texture_free(tex)`. Typical
/// use: create once with `texture(0)` and call `texture_update(f, tex)` as
/// animation advances on the drawing thread.
///
/// C: `int BK_imbuf_texture_update(const BKImBuf * ib, int frame, int tex)`
pub fn ImBuf::texture_update(self : ImBuf, frame : Int, tex : Int) -> Bool {
  @bui.imbuf_texture_update(self.inner, frame, tex) != 0
}

// ---- cache -----------------------------------------------------------------

///|
/// Probes encoded image bytes `data` **without decoding pixels**
/// (`BK_image_probe`) and returns header `ImageInfo`, or `None` when `data`
/// is not an image format this build of BUI recognizes (including formats
/// whose codec support was compiled out).
///
/// Reads only header bytes (works on a prefix slice as long as the header and
/// metadata chunks fit in `data` — full file bytes always work). Returned
/// `ImageInfo` contains `format` (`BK_IMAGE_*`), `width`, `height`, `frames`
/// and `flags` (`BK_IMAGE_INFO_*`); `ImageInfo` is a plain MoonBit struct value
/// with no C handle to free. Safe to call on any thread for header inspection.
///
/// C: `int BK_image_probe(const void * data, size_t len, BKImageInfo * r_info)`
pub fn image_probe(data : Bytes) -> ImageInfo? {
  let info = @bui.ImageInfo::new()
  if @bui.image_probe(data, data.length().to_uint64(), info) != 0 {
    Some(image_info_from_bui(info))
  } else {
    None
  }
}

///|
/// Probes a local image file `path` header-only (`BK_image_probe_file`) and
/// returns its `ImageInfo`, or `None` if the file cannot be read, is empty, or
/// its header is not a supported image format.
///
/// Reads the first 64 KiB of the file first, falling back to reading the whole
/// file when the header is not found there (for example JPEG files with large
/// EXIF/ICC segments). Decodes no pixels, does not populate the decode cache
/// and returns an ordinary MoonBit `ImageInfo` value. `path` is UTF-8 and only
/// used during the call.
///
/// C: `int BK_image_probe_file(const char * path, BKImageInfo * r_info)`
pub fn image_probe_file(path : String) -> ImageInfo? {
  let info = @bui.ImageInfo::new()
  if @bui.image_probe_file(path, info) != 0 {
    Some(image_info_from_bui(info))
  } else {
    None
  }
}

///|
/// Returns the lowercase format name for a `BK_IMAGE_*` format number (such
/// as `info.format` from `image_probe` or `ib.format()` from `ImBuf::format`),
/// or `None` for an unknown format number.
///
/// Examples: `@bui.BK_IMAGE_PNG` (`1`) -> `"png"`, `@bui.BK_IMAGE_JPEG` (`2`)
/// -> `"jpeg"`, `@bui.BK_IMAGE_GIF` (`4`) -> `"gif"`, etc. Unknown integers
/// (and format ids with no registered name, such as `BK_IMAGE_NONE` where not
/// named) map to `None`. The returned `String` is copied into MoonBit memory;
/// nothing to free.
///
/// C: `const char * BK_image_format_name(int format)`
pub fn image_format_name(format : Int) -> String? {
  @bui.image_format_name(format)
}

///|
/// Hands finished background decodes from the worker completion queue to the
/// shared image cache on the **calling thread** (the UI thread) and returns
/// how many completed requests were processed.
///
/// When the image cache uses its default notification (`image_set_notify(None)`,
/// which calls `BK_window_wake()`), the kit's native window loops wake and call
/// `BK_image_poll()` for you, and redraw only the rectangles showing the new
/// images. If you installed a custom notify callback with `image_set_notify`
/// (or run a custom event loop without kit windows), your UI thread must call
/// `image_poll()` itself — otherwise finished decodes sit unclaimed in the
/// completion queue and nodes never update. Returns `0` when nothing finished.
///
/// C: `int BK_image_poll(void)`
pub fn image_poll() -> Int {
  @bui.image_poll()
}

///|
/// Sets the byte budget (`UInt64` decoded pixel bytes) of the shared decoded
/// image cache (`BK_image_set_budget`).
///
/// Default budget is 256 MiB (`268435456` bytes). Cache entries are decoded
/// pixel buffers keyed by source and target box size/fit; setting a smaller
/// budget causes least-recently-used settled entries above the budget to be
/// evicted on subsequent cache maintenance, while larger budgets keep more
/// decoded sizes resident. This only changes decoded pixel caching, not
/// `ImBuf` handles you already own yourself.
///
/// C: `void BK_image_set_budget(size_t bytes)`
pub fn image_set_budget(bytes : UInt64) -> Unit {
  @bui.image_set_budget(bytes)
}

///|
/// Sets the number of background worker threads used for image cache decodes
/// (`BK_image_set_threads`).
///
/// `n` is clamped to `0..64`. `n = 0` selects the default pool size
/// (`clamp(cpu_cores - 1, 1, 4)`, leaving one core for the UI, capped at 4
/// because decoding is memory-bound). The pool is created lazily on the first
/// decode request: call `image_set_threads` **before** any node image,
/// prefetch or cache decode request to have an effect on pool size — once
/// workers have started, changing `n` does not resize the running pool.
///
/// C: `void BK_image_set_threads(int n)`
pub fn image_set_threads(n : Int) -> Unit {
  @bui.image_set_threads(n)
}

///|
/// Installs or removes the callback invoked when background image decodes
/// finish (`BK_image_set_notify`).
///
/// - Pass `Some(cb)` to install `cb`: it is called on a **decode worker thread**
///   when the done queue transitions from empty to non-empty (so one wakeup
///   can cover several finished images). The default when `notify` is NULL is
///   `BK_window_wake()`, which wakes kit's native window loop so that loop
///   calls `BK_image_poll()` on the UI thread and redraws affected nodes.
/// - Pass `None` to restore the default `BK_window_wake()` behaviour — `None`
///   does **not** mute notifications.
/// - Keep a custom `cb` tiny and thread-safe: it runs on a worker thread, so
///   do not call kit rendering/layout functions or touch UI state from it
///   (post a message / wake your event loop instead), and ensure `image_poll()`
///   gets called later on the UI thread to move results into the cache.
///
/// C: `void BK_image_set_notify(void (*notify)(void *data), void *data)`
pub fn image_set_notify(cb : (() -> Unit)?) -> Unit {
  @bui.image_set_notify(cb)
}

///|
/// Returns a snapshot `ImageStats` of the shared image decode cache and
/// worker loader (`BK_image_stats`): budget and held pixel bytes, settled
/// `entries`, in-flight `pending` count, cumulative `decoded`/`failed`/
/// `evicted`/`cancelled` counters and cumulative worker `decode_ms`.
///
/// Pure read query returning a MoonBit value struct (no handle ownership).
/// Cache statistics APIs are intended for the UI thread.
///
/// C: `void BK_image_stats(BKImageStats * r_stats)`
pub fn image_stats() -> ImageStats {
  let st = @bui.ImageStats::new()
  @bui.image_stats(st)
  {
    budget: st.get_budget(),
    bytes: st.get_bytes(),
    entries: st.get_entries(),
    pending: st.get_pending(),
    decoded: st.get_decoded(),
    failed: st.get_failed(),
    evicted: st.get_evicted(),
    cancelled: st.get_cancelled(),
    decode_ms: st.get_decode_ms(),
  }
}

///|
/// Drops every settled (non-in-flight) entry from the shared image decode
/// cache (`BK_image_clear_cache`), evicting least-recently-used entries first
/// until only entries still attached to active requests remain.
///
/// Frees their `BKImBuf` pixel buffers and releases associated GPU copies via
/// the kit's image-free path. In-flight decodes (`pending` requests) are not
/// cancelled and will still enter the cache when they complete. Nodes holding
/// borrowed direct `ImBuf`s from `set_imbuf` are unaffected (those buffers are
/// not cache entries). Intended for the UI thread.
///
/// C: `void BK_image_clear_cache(void)`
pub fn image_clear_cache() -> Unit {
  @bui.image_clear_cache()
}

///|
/// Shuts down the shared image cache and loader at process shutdown
/// (`BK_image_exit`): joins decode worker threads (queued requests are
/// cancelled, running ones finish), drains finished results, clears all
/// cache entries, zeroes cumulative statistics and releases worker audio
/// state for freed videos.
///
/// Call once at shutdown, **after** all videos and sounds (and windows/nodes
/// showing cached images) have been freed, so no UI object requests another
/// background decode afterwards. Synchronous `ImBuf::decode` on `Bytes` does
/// not need the cache. Call on the main/UI thread.
///
/// C: `void BK_image_exit(void)`
pub fn image_exit() -> Unit {
  @bui.image_exit()
}

///|
/// Tells GPU renderers that the pixel content named by `key` is gone for good,
/// so they free any GPU texture or atlas copy cached for it (`BUI_image_forget`).
///
/// Pass the nonzero `key` value you supplied to `Raster::image` (or a video
/// `stream` id passed to low-level pixel APIs) once that content will never
/// be drawn again — failing to call `image_forget` for large non-atlas images
/// leaks their dedicated GPU textures until device teardown. Conversely,
/// never reuse a `key` for different pixel bytes while its old GPU copy may
/// still be cached (GPU draws would show stale pixels). Safe to call from any
/// thread. The kit itself calls this when freeing its own decoded `ImBuf`s
/// with large dimensions.
///
/// C: `void BK_image_forget(uint64_t key)`
pub fn image_forget(key : UInt64) -> Unit {
  @bui.image_forget(key)
}

///|
/// Reads header metadata (`ImageInfo`: format, intrinsic width/height, frame
/// count, flags) for an image source path `src` **without decoding pixels**
/// (`BK_image_info`).
///
/// `src` is a local image **file path** (`BK_image_info` probes the path on
/// disk via `BK_image_probe_file` under the cache's interned `BKImageSource`
/// table). Returns `None` for an empty `src`, missing/unreadable file or an
/// unsupported image format. Unlike `image_probe_file` (stateless direct
/// probe), `image_info` goes through the shared `BKImageSource` header cache:
/// its header result is cached while cache entries, prefetches or node/canvas
/// image references hold that source alive, and probed fresh when the source
/// is not currently retained. Call on the UI thread.
///
/// C: `int BK_image_info(const char * src, BKImageInfo * r_info)`
pub fn image_info(src : String) -> ImageInfo? {
  let info = @bui.ImageInfo::new()
  if @bui.image_info(src, info) != 0 {
    Some(image_info_from_bui(info))
  } else {
    None
  }
}

///|
/// Queues a low-priority background decode of local image file `src` into the
/// shared cache ahead of time (`BK_image_prefetch`), for rows or cards a list
/// is about to show next.
///
/// - `src` is a local filesystem image path (the cache reads files from disk
///   via `imb_read_file`, not network URLs). Empty/missing paths queue nothing.
/// - `w` and `h` are the target box dimensions in **pixels** that the decoded
///   image will be fitted into, and `fit` (optional `Fit`, default `Fit::Fill`)
///   is the CSS `object-fit` mode (`Fit::Contain`, `Fit::Cover`, etc.) that will
///   be used when drawing. Pass the same box size and `fit` you expect to draw
///   with so the prefetched entry's cache key matches what drawing later asks
///   the cache for.
/// - Decoding runs at prefetch priority on background workers (visible images
///   requested by drawing take priority). Completion wakes the window loop by
///   default (or invokes your `image_set_notify` callback); `image_poll()` on
///   the UI thread moves finished results into the cache. Returns immediately
///   (`Unit`) without waiting for the decode.
///
/// C: `void BK_image_prefetch(const char * src, int w, int h, int fit)`
pub fn image_prefetch(src : String, w : Int, h : Int, fit? : Fit) -> Unit {
  @bui.image_prefetch(src, w, h, fit.unwrap_or(Fit::Fill).to_int())
}

// ---- frames on nodes -------------------------------------------------------

///|
/// Keeps the currently borrowed `ImBuf` of each node alive (keyed by the
/// node's C `BKNode*` address, one slot per node matching `BKNode.image`).
let borrowed_images : Map[UInt64, ImBuf] = Map([])

///|
fn keep_imbuf(owner_key : UInt64, ib : ImBuf) -> Unit {
  borrowed_images[owner_key] = ib
  let _ = borrowed_videos.remove(owner_key)
}

///|
/// Drops all per-node keep-alive references (borrowed `ImBuf`/`Video` and
/// canvas borrowed sources) for a C node address that was just freed by
/// `@bui.node_free`. `Node::free` calls this after the C free for every node
/// address in the C-freed subtree (collected pre-free), never for host-`ref`
/// children that C only detached and left alive.
fn drop_node_media_keep(node_key : UInt64) -> Unit {
  let _ = borrowed_images.remove(node_key)
  let _ = borrowed_videos.remove(node_key)
  drop_canvas_keep(node_key)
}

///|
/// Sets the image of a node from raw straight RGBA8 pixels `rgba` of size
/// `w` x `h` pixels (`BK_node_set_image`), copying and premultiplying them
/// internally into a kit-owned `ImBuf`.
///
/// - `rgba` byte layout is `R, G, B, A` per pixel (red first, straight alpha
///   last, tight row stride `w * 4` bytes) — not `0xAARRGGBB` words.
/// - Safety guard in `@kit`: if `w <= 0`, `h <= 0`, `w > 100000000`,
///   `h > 100000000`, or `rgba.length() < w * h * 4` (checked with 64-bit
///   arithmetic), this function returns **without changing the node at all**
///   so C never reads past the slice. (Because of that guard, passing `0` size
///   does not clear an existing image — setting an empty image source via
///   `set_image_source("")` clears the source reference instead.)
/// - Pixel ownership: pixels are converted into a kit-owned buffer on the node
///   (`rgba` is only read during the call and may be modified/freed after).
///   Replaces any previous image or borrowed buffer on the node and drops
///   `@kit`'s borrowed `ImBuf`/`Video` keep-alive reference for this node.
/// - How it draws depends on node class: on `"image"` nodes (`NodeKind::Image`)
///   the image is fitted into the node's box using the node's current fit
///   (`n->image_fit`, `Fit::Fill` by default or the last `fit` passed to
///   `set_image_source`); on labels and buttons with an image slot it is drawn
///   centered at its intrinsic pixel size. Setting the same pixel size again
///   reuses the internal buffer in place (only re-keys GPU texture when pixels
///   changed) and relayouts only when dimensions changed; always invalidates
///   and emits no `Change` event.
///
/// C: `void BK_node_set_image(BKNode * node, const unsigned char * rgba, int w, int h)`
pub fn Node::set_image(self : Node, rgba : Bytes, w : Int, h : Int) -> Unit {
  if w <= 0 || h <= 0 || w > 100000000 || h > 100000000 {
    return
  }
  if w.to_int64() * h.to_int64() * 4L > rgba.length().to_int64() {
    return
  }
  let key = @bui.node_addr(self.inner)
  let _ = borrowed_images.remove(key)
  let _ = borrowed_videos.remove(key)
  @bui.node_set_image(self.inner, rgba, w, h)
}

///|
/// Shows a decoded `ImBuf` on a node (`BK_node_set_imbuf`) — an `"image"` node
/// (fitted into its box by its current fit, default `Fit::Fill`) or a label/
/// button with image support (drawn centered at intrinsic size).
///
/// **Borrowed lifetime contract**: C stores the raw `BKImBuf*` pointer without
/// taking ownership or a reference count. `@kit` keeps the MoonBit `ImBuf`
/// wrapper itself in a per-node table (`borrowed_images`, keyed by C node
/// address) so the wrapper is not garbage-collected (which would run its box
/// finalizer and free the C buffer), replacing the previous entry on that
/// node. However, this keep-alive **cannot stop an explicit `.free()`**:
///
/// - **Never call `ib.free()` while this node (or another node/item) still
///   uses `ib`.** Explicit `.free()` immediately frees the C `BKImBuf` and the
///   node will dereference a dangling pointer on its next render. Free `ib`
///   only **after** replacing the node's image (`set_image`, another
///   `set_imbuf`, `set_image_source`) or freeing the node, in the order:
///   free/replace node image first, then `ib.free()`.
/// - `set_image_source` and `set_image` drop the keep-alive entry for this
///   node, after which `ib` is no longer held by the node (and can be freed if
///   you hold no other use of it). Freeing the node via `Node::free()` (or
///   freeing an ancestor with `Node::free()`) also drops this keep-alive entry
///   for every C-freed node after the C free.
/// - This call also clears any `Video` keep-alive slot for the same node,
///   relayouts and invalidates the node. No-op lifetime transfer of C
///   ownership: you retain ownership and must eventually call `ib.free()`.
///
/// Example:
/// ```mbt nocheck
/// let node = Node::new(NodeKind::Image).unwrap()
/// let rgba : Bytes = b"\x00\x80\xff\xff"
/// match ImBuf::from_rgba(rgba, 1, 1) {
///   Some(ib) => {
///     node.set_imbuf(ib)
///     node.set_image_frame(0)
///     let _ = node.free()
///     let _ = ib.free()
///   }
///   None => {
///     let _ = node.free()
///   }
/// }
/// ```
///
/// C: `void BK_node_set_imbuf(BKNode * node, const BKImBuf * ib)`
pub fn Node::set_imbuf(self : Node, ib : ImBuf) -> Unit {
  keep_imbuf(@bui.node_addr(self.inner), ib)
  @bui.node_set_imbuf(self.inner, ib.inner)
}

///|
/// Shows an image from a local file `src` on a node, decoded asynchronously
/// through the shared image cache (`BK_node_set_image_source`).
///
/// - `src` is a local filesystem image path: the cache worker reads file
///   bytes from disk (`imb_read_file`) and decodes them on worker threads. It
///   is not a network URL downloader. Passing `""` (empty string) clears the
///   image reference on the node so nothing is drawn (`BK_image_source_get`
///   returns NULL for empty strings).
/// - `fit` (optional `Fit`, default `Fit::Fill`) sets `n->image_fit` — how the
///   image is fitted into an `"image"` node's box (`Fit::Fill` stretches to
///   fill ignoring aspect ratio; `Fit::Contain` fits inside preserving aspect;
///   `Fit::Cover` fills and crops; `Fit::None` intrinsic size; `Fit::ScaleDown`
///   smaller of `None` and `Contain`). This `image_fit` stays set on the node
///   and is also reused by later `set_image`/`set_imbuf` on an `"image"` node.
/// - Asynchronous behaviour: while pixels are not yet in cache the image draws
///   nothing (no placeholder buffer from this call); drawing the node requests
///   a decode at the target box size, and when finished the window wake
///   handler (or your custom notify + `image_poll()`) inserts it into the cache
///   and redraws the node's rectangle.
/// - Replaces any prior pixel/borrowed `ImBuf`/source image on this node and
///   drops `@kit`'s borrowed `ImBuf`/`Video` keep-alive references for it, so
///   after calling this an `ImBuf` previously given via `set_imbuf` (and not
///   kept alive by anything else) may be freed. Invalidates and relayouts the
///   node; emits no `Change` event.
///
/// C: `void BK_node_set_image_source(BKNode * node, const char * src, int fit)`
pub fn Node::set_image_source(self : Node, src : String, fit? : Fit) -> Unit {
  let key = @bui.node_addr(self.inner)
  let _ = borrowed_images.remove(key)
  let _ = borrowed_videos.remove(key)
  @bui.node_set_image_source(self.inner, src, fit.unwrap_or(Fit::Fill).to_int())
}

///|
/// Controls playback of an animated image source on a node
/// (`BK_node_set_image_frame`), and also affects `frame` selection passed to
/// the node's image draw (`n->image_frame`):
///
/// - `frame = 0` (the default for a new node): **play** the animation —
///   advance through frames using each frame's delay while the node is on
///   screen, looping according to the source's loop count (`0` loops forever),
///   and pause playback while off screen. Passing a negative `frame` is also
///   clamped by C to `0` (play).
/// - `frame > 0`: **pause on 1-based frame `n - 1`** — i.e.
///   `set_image_frame(1)` displays the first frame (`index 0`) paused,
///   `set_image_frame(2)` displays the second frame, and so on. This is
///   intentionally 1-based unlike zero-based `ImBuf::pixels(frame)`.
///
/// Only invalidates the node when the stored value actually changes. Most
/// visible for animated sources set via `Node::set_image_source` (also passed
/// into canvas/node image frame resolution).
///
/// C: `void BK_node_set_image_frame(BKNode * node, int frame)`
pub fn Node::set_image_frame(self : Node, frame : Int) -> Unit {
  @bui.node_set_image_frame(self.inner, frame)
}

// ---- frame animations (BK_anim_*) ------------------------------------------

///|
/// An animation player stepped by the caller (`BKAnim`, GIF / animated WebP):
/// yields one composited frame at a time via `next()`, looping around to the
/// start when it reaches the end.
///
/// Distinct from `src/kit/anim.mbt` (`Motion`, the property animation/motion
/// engine): `AnimFrames` decodes frames of an animated image file's bytes.
/// The input bytes are copied on `open`, each frame produced by `next()` is a
/// **new owned `ImBuf` you must free with `ImBuf::free()`**, and the
/// `AnimFrames` handle itself is owned and released with `AnimFrames::free()`.
pub struct AnimFrames {
  priv inner : @bui.AnimFrames
  priv owned : Bool
}

///|
/// Returns the underlying `@bui.AnimFrames` handle (escape hatch for `@bui`
/// animation functions). Ownership of the C `BKAnim` remains governed by this
/// wrapper: free via `AnimFrames::free()`, not behind the wrapper.
pub fn AnimFrames::raw(self : AnimFrames) -> @bui.AnimFrames {
  self.inner
}

///|
/// Opens encoded animation bytes (`GIF` or animated `WebP`) for incremental,
/// caller-driven frame stepping, returning an owned `AnimFrames` or `None`.
///
/// - `data` is **copied** into an internal C buffer (the wrapper allocates and
///   copies `data.length()` bytes and C `BK_anim_open` copies again into the
///   `BKAnim` — either way `data` is not borrowed after this returns).
/// - Returns `None` when `data` is empty, is not an animation format BUI steps
///   (still PNG/JPEG and non-animated files return `None` here — use
///   `ImBuf::decode` for stills), has a bad header/dimensions, or on
///   allocation failure. Note `GIF` and animated `WebP` support depends on
///   those codecs being in the build.
/// - `max_w` and `max_h` (optional `Int` pixels, default `0`) bound each
///   yielded frame to fit within `max_w` x `max_h` preserving aspect ratio
///   (CSS `contain` fit, never upscaled); `0` leaves that side unconstrained.
///
/// Release the returned player with `AnimFrames::free()` when finished (or
/// let GC's owned box finalizer release it). Frame stepping is manual: call
/// `next()` once per frame and hold each frame on screen for the returned
/// delay in milliseconds.
///
/// C: `BKAnim * BK_anim_open(const void * data, size_t len, int max_w, int max_h)`
pub fn AnimFrames::open(data : Bytes, max_w? : Int, max_h? : Int) -> AnimFrames? {
  match @bui.anim_open(
    data,
    data.length().to_uint64(),
    max_w.unwrap_or(0),
    max_h.unwrap_or(0),
  ) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Steps the animation to the next composited frame and returns
/// `Some((frame, delay_ms))`, or `None` on decode/allocation error.
///
/// - `frame` is a freshly allocated, **owned** single-frame `ImBuf`
///   (`frame.frames() == 1`, `frame.size()` is the fitted size after
///   `max_w`/`max_h` scaling — read pixels with `frame.pixels(0)` or
///   `frame.rgba(0)`, and note `frame.delay(0)` is `0` because single-frame
///   buffers carry no delay table). The caller **must free `frame`** with
///   `frame.free()` after drawing it (or keep it until replaced and free it
///   then) — `AnimFrames::free()` does not free frames you already received.
/// - `delay_ms` (`Int`) is how long this frame should be displayed, in
///   **milliseconds** (`lround(dur * 1000.0)` from the animation timing).
/// - Stepping past the last frame **wraps around** and continues looping from
///   the first frame on subsequent calls (`AnimFrames` steps continuously for
///   the caller; see `info()` `loops` for the file's declared loop metadata).
///
/// C: `BKImBuf * BK_anim_next(BKAnim * anim, int * r_delay_ms)`
pub fn AnimFrames::next(self : AnimFrames) -> (ImBuf, Int)? {
  let delay : FixedArray[Int] = [0]
  match @bui.anim_next(self.inner, delay) {
    Some(inner) => Some(({ inner, owned: true }, delay[0]))
    None => None
  }
}

///|
/// Returns `(frames, width, height, loops)` metadata of the animation
/// (`BK_anim_info`):
///
/// - `frames` (`Int`): total number of frames in the file (as reported in
///   header info, at least `1`).
/// - `width` and `height` (`Int`): the animation's **unscaled frame/canvas**
///   dimensions in pixels (`a->info.w` / `a->info.h` from the codec header),
///   before the `max_w` x `max_h` fit scaling requested in `AnimFrames::open`.
///   When `open` downscaled the stream, buffers yielded by `next()` are
///   smaller than these values — query `frame.size()` on a yielded frame for
///   its actual pixel dimensions.
/// - `loops` (`Int`): loop count metadata stored in the file (`0` = loop
///   forever). `next()` itself keeps wrapping regardless of this number.
///
/// Pure query; all four values are plain `Int`s and no handle ownership changes.
///
/// C: `int BK_anim_info(const BKAnim * anim, int * r_w, int * r_h, int * r_loops)`
pub fn AnimFrames::info(self : AnimFrames) -> (Int, Int, Int, Int) {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  let loops : FixedArray[Int] = [0]
  let frames = @bui.anim_info(self.inner, w, h, loops)
  (frames, w[0], h[0], loops[0])
}

///|
/// Releases an owned `AnimFrames` player and its internal codec/file copy,
/// returning `true` when freed and `false` if this handle is borrowed or was
/// already freed (safe to call twice; second call returns `false`).
///
/// Does **not** free `ImBuf` frames previously returned by `next()` — free
/// each of those separately with `ImBuf::free()`. After `free()` returns
/// `true`, do not call `next()` or `info()` on this `AnimFrames` value.
///
/// C: `void BK_anim_free(BKAnim * anim)`
pub fn AnimFrames::free(self : AnimFrames) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.anim_free(self.inner)
    true
  } else {
    false
  }
}
