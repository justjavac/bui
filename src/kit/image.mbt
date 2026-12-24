// Images: decoded buffers, the decode cache and frame animations
// (C: BK_image_*, BK_imbuf_*, BK_anim_open/next/info/free,
//  BK_node_set_image/set_imbuf/set_image_source/set_image_frame,
//  BUI_image_forget).

///|
/// Header information of an image (`BKImageInfo`).
pub(all) struct ImageInfo {
  /// File format id (`@bui.BK_IMAGE_*`, e.g. `BK_IMAGE_PNG`; `0` = none).
  format : Int
  /// Intrinsic width in pixels (sizeless SVG: width for its viewBox ratio).
  width : Int
  /// Intrinsic height in pixels (sizeless SVG: height for its viewBox ratio).
  height : Int
  /// Frame count (greater than `1` for multi-frame animated formats).
  frames : Int
  /// `@bui.BK_IMAGE_INFO_*` bits (`VECTOR` 1, `NO_WIDTH` 2, `NO_HEIGHT` 4, `NO_RATIO` 8).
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
/// Counters of the image decode cache (`BKImageStats`).
pub(all) struct ImageStats {
  /// Maximum decoded pixel bytes held by the cache (default 256 MiB).
  budget : UInt64
  /// Decoded pixel bytes currently held in the cache.
  bytes : UInt64
  /// Number of settled entries currently cached.
  entries : Int
  /// Number of decodes queued or running on worker threads.
  pending : Int
  /// Cumulative completed decodes since start or `image_exit`.
  decoded : Int
  /// Cumulative failed decodes since start or `image_exit`.
  failed : Int
  /// Cumulative cache evictions since start or `image_exit`.
  evicted : Int
  /// Cumulative cancelled decodes since start or `image_exit`.
  cancelled : Int
  /// Total time workers spent decoding, in milliseconds since process start.
  decode_ms : Double
}

///|
/// A decoded image frame buffer (`BKImBuf`): premultiplied `0xAARRGGBB`
/// pixels, owned when it comes from `decode`/`load`/`from_rgba`/`next`.
pub struct ImBuf {
  priv inner : @bui.ImBuf
  priv owned : Bool
}

///|
/// The underlying `@bui` handle (escape hatch).
pub fn ImBuf::raw(self : ImBuf) -> @bui.ImBuf {
  self.inner
}

///|
/// C: `void BK_imbuf_free(BKImBuf * ib)`
///
/// Frees an owned buffer. A borrowed handle is a no-op returning `false`.
pub fn ImBuf::free(self : ImBuf) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.imbuf_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// C: `BKImBuf * BK_imbuf_decode(const void * data, size_t len, int max_w, int max_h)`
///
/// Decodes image bytes (PNG, JPEG, GIF, WebP, BMP, ...), fitted within
/// `max_w` x `max_h` when positive (never upscaled), or `None`.
pub fn ImBuf::decode(data : Bytes, max_w? : Int, max_h? : Int) -> ImBuf? {
  match @bui.imbuf_decode(data, data.length().to_uint64(), max_w.unwrap_or(0), max_h.unwrap_or(0)) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// C: `BKImBuf * BK_imbuf_decode_frame(const void * data, size_t len, int frame, int max_w, int max_h)`
///
/// Decodes one frame `frame` of an animation (0 for stills).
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
/// C: `BKImBuf * BK_imbuf_load(const char * path, int max_w, int max_h)`
///
/// Loads and decodes an image file.
pub fn ImBuf::load(path : String, max_w? : Int, max_h? : Int) -> ImBuf? {
  match @bui.imbuf_load(path, max_w.unwrap_or(0), max_h.unwrap_or(0)) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// C: `BKImBuf * BK_imbuf_from_rgba(const unsigned char * rgba, int w, int h, int stride)`
///
/// Builds a buffer from straight RGBA bytes (row stride in bytes; `0` = w*4).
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
/// C: `BKImBuf * BK_imbuf_from_argb(const uint32_t * argb, int w, int h)`
///
/// Builds a buffer from premultiplied `0xAARRGGBB` pixels.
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
/// C: `int BK_imbuf_size(const BKImBuf * ib, int * r_w, int * r_h)`
///
/// Frame size in pixels (the frame count is `frames()`).
pub fn ImBuf::size(self : ImBuf) -> (Int, Int) {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  let _ = @bui.imbuf_size(self.inner, w, h)
  (w[0], h[0])
}

///|
/// C: `int BK_imbuf_size(const BKImBuf * ib, int * r_w, int * r_h)`
///
/// Number of frames (1 for a still image).
pub fn ImBuf::frames(self : ImBuf) -> Int {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  @bui.imbuf_size(self.inner, w, h)
}

///|
/// C: `int BK_imbuf_format(const BKImBuf * ib)`
pub fn ImBuf::format(self : ImBuf) -> Int {
  @bui.imbuf_format(self.inner)
}

///|
/// C: `int BK_imbuf_delay(const BKImBuf * ib, int frame)`
///
/// How long frame `frame` shows, in milliseconds (`0` for stills).
pub fn ImBuf::delay(self : ImBuf, frame : Int) -> Int {
  @bui.imbuf_delay(self.inner, frame)
}

///|
/// C: `int BK_imbuf_loops(const BKImBuf * ib)`
///
/// Loop count of an animation (`0` = forever).
pub fn ImBuf::loops(self : ImBuf) -> Int {
  @bui.imbuf_loops(self.inner)
}

///|
/// C: `const uint32_t * BK_imbuf_pixels(const BKImBuf * ib, int frame)`
///
/// A copy of frame `frame`: `w * h * 4` bytes of premultiplied `0xAARRGGBB`.
pub fn ImBuf::pixels(self : ImBuf, frame : Int) -> Bytes? {
  @bui.imbuf_pixels(self.inner, frame)
}

///|
/// C: `int BK_imbuf_rgba(const BKImBuf * ib, int frame, unsigned char * dst)`
///
/// A copy of frame `frame` as straight RGBA bytes (`w * h * 4`).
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
/// C: `int BK_imbuf_texture(const BKImBuf * ib, int frame)`
///
/// A `BUI_texture_*` (RGBA) holding frame `frame` for textured meshes, or
/// `0` on failure. Free it with `texture_free`.
pub fn ImBuf::texture(self : ImBuf, frame : Int) -> Int {
  @bui.imbuf_texture(self.inner, frame)
}

///|
/// C: `int BK_imbuf_texture_update(const BKImBuf * ib, int frame, int tex)`
pub fn ImBuf::texture_update(self : ImBuf, frame : Int, tex : Int) -> Bool {
  @bui.imbuf_texture_update(self.inner, frame, tex) != 0
}

// ---- cache -----------------------------------------------------------------

///|
/// C: `int BK_image_probe(const void * data, size_t len, BKImageInfo * r_info)`
///
/// Reads an image header without decoding pixels.
pub fn image_probe(data : Bytes) -> ImageInfo? {
  let info = @bui.ImageInfo::new()
  if @bui.image_probe(data, data.length().to_uint64(), info) != 0 {
    Some(image_info_from_bui(info))
  } else {
    None
  }
}

///|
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
/// C: `const char * BK_image_format_name(int format)`
///
/// `"png"`, `"jpeg"`, ... or `None` for an unknown format number.
pub fn image_format_name(format : Int) -> String? {
  @bui.image_format_name(format)
}

///|
/// C: `int BK_image_poll(void)`
///
/// Hands finished background decodes to the cache; returns how many.
pub fn image_poll() -> Int {
  @bui.image_poll()
}

///|
/// C: `void BK_image_set_budget(size_t bytes)`
///
/// Byte budget of the decode cache.
pub fn image_set_budget(bytes : UInt64) -> Unit {
  @bui.image_set_budget(bytes)
}

///|
/// C: `void BK_image_set_threads(int n)`
///
/// Worker threads of the decode cache.
pub fn image_set_threads(n : Int) -> Unit {
  @bui.image_set_threads(n)
}

///|
/// C: `void BK_image_set_notify(void (*notify)(void *data), void *data)`
///
/// Called from a worker thread when a decode finished (`None` removes it):
/// keep the handler short and do not call kit functions from it.
pub fn image_set_notify(cb : (() -> Unit)?) -> Unit {
  @bui.image_set_notify(cb)
}

///|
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
/// C: `void BK_image_clear_cache(void)`
///
/// Drops every settled cache entry.
pub fn image_clear_cache() -> Unit {
  @bui.image_clear_cache()
}

///|
/// C: `void BK_image_exit(void)`
///
/// Joins the decode workers and frees the cache. Call once at shutdown,
/// after videos and sounds are freed.
pub fn image_exit() -> Unit {
  @bui.image_exit()
}

///|
/// C: `void BK_image_forget(uint64_t key)`
///
/// The pixels named `key` are gone for good (GPU renderers drop their copy).
pub fn image_forget(key : UInt64) -> Unit {
  @bui.image_forget(key)
}

///|
/// C: `int BK_image_info(const char * src, BKImageInfo * r_info)`
///
/// Intrinsic size of an image source from its header.
pub fn image_info(src : String) -> ImageInfo? {
  let info = @bui.ImageInfo::new()
  if @bui.image_info(src, info) != 0 {
    Some(image_info_from_bui(info))
  } else {
    None
  }
}

///|
/// C: `void BK_image_prefetch(const char * src, int w, int h, int fit)`
///
/// Decodes ahead at the given box size and `BK_FIT_*` fit.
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
/// canvas borrowed sources) when the node's C object is about to be freed.
fn drop_node_media_keep(node_key : UInt64) -> Unit {
  let _ = borrowed_images.remove(node_key)
  let _ = borrowed_videos.remove(node_key)
  drop_canvas_keep(node_key)
}

///|
/// C: `void BK_node_set_image(BKNode * node, const unsigned char * rgba, int w, int h)`
///
/// Shows straight RGBA pixels on a label, button or image node (copied).
/// Requires `rgba` to hold at least `w * h * 4` bytes; shorter buffers are
/// ignored so C never reads past the byte array.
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
/// C: `void BK_node_set_imbuf(BKNode * node, const BKImBuf * ib)`
///
/// Shows a decoded buffer on a node. The buffer is borrowed: `@kit` keeps it
/// alive until it is replaced on this node or the node is freed (do not `free()`
/// it before then).
pub fn Node::set_imbuf(self : Node, ib : ImBuf) -> Unit {
  keep_imbuf(@bui.node_addr(self.inner), ib)
  @bui.node_set_imbuf(self.inner, ib.inner)
}

///|
/// C: `void BK_node_set_image_source(BKNode * node, const char * src, int fit)`
///
/// Shows an image file/URL decoded through the cache, fitted by `fit`.
pub fn Node::set_image_source(self : Node, src : String, fit? : Fit) -> Unit {
  let key = @bui.node_addr(self.inner)
  let _ = borrowed_images.remove(key)
  let _ = borrowed_videos.remove(key)
  @bui.node_set_image_source(self.inner, src, fit.unwrap_or(Fit::Fill).to_int())
}

///|
/// C: `void BK_node_set_image_frame(BKNode * node, int frame)`
///
/// Animated sources play (`0`) or show frame `frame - 1` paused (`n > 0`).
pub fn Node::set_image_frame(self : Node, frame : Int) -> Unit {
  @bui.node_set_image_frame(self.inner, frame)
}

// ---- frame animations (BK_anim_*) ------------------------------------------

///|
/// An animation stepped by the caller (`BKAnim`): one frame at a time,
/// looping. Distinct from `anim.mbt` (the motion engine).
pub struct AnimFrames {
  priv inner : @bui.AnimFrames
  priv owned : Bool
}

///|
/// The underlying `@bui` handle (escape hatch).
pub fn AnimFrames::raw(self : AnimFrames) -> @bui.AnimFrames {
  self.inner
}

///|
/// C: `BKAnim * BK_anim_open(const void * data, size_t len, int max_w, int max_h)`
///
/// Opens GIF / animated WebP bytes for stepping (`None` when not an
/// animation BUI reads). The data is copied.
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
/// C: `BKImBuf * BK_anim_next(BKAnim * anim, int * r_delay_ms)`
///
/// The next frame (owned: free it with `ImBuf::free`) and its delay in
/// milliseconds, or `None` on error.
pub fn AnimFrames::next(self : AnimFrames) -> (ImBuf, Int)? {
  let delay : FixedArray[Int] = [0]
  match @bui.anim_next(self.inner, delay) {
    Some(inner) => Some(({ inner, owned: true }, delay[0]))
    None => None
  }
}

///|
/// C: `int BK_anim_info(const BKAnim * anim, int * r_w, int * r_h, int * r_loops)`
///
/// `(frames, width, height, loops)` (`loops` 0 = forever).
pub fn AnimFrames::info(self : AnimFrames) -> (Int, Int, Int, Int) {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  let loops : FixedArray[Int] = [0]
  let frames = @bui.anim_info(self.inner, w, h, loops)
  (frames, w[0], h[0], loops[0])
}

///|
/// C: `void BK_anim_free(BKAnim * anim)`
pub fn AnimFrames::free(self : AnimFrames) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.anim_free(self.inner)
    true
  } else {
    false
  }
}
