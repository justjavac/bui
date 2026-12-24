// Video: one player for GIF, WebP and video files (C: BK_video_*,
// BK_node_set_video, BK_VIDEO_*).

///|
/// Playback state of a `Video` (`BK_VIDEO_*`).
pub(all) enum VideoState {
  /// Video is opening or buffering (`BK_VIDEO_LOADING`, `0`).
  Loading
  /// Actively playing (`1`).
  Playing
  /// Paused (`2`).
  Paused
  /// Playback reached the end (`3`).
  Ended
  /// Playback error (`4`).
  Error
}

///|
/// Returns the C `BK_VIDEO_*` state integer (`0` loading .. `4` error).
pub fn VideoState::to_int(self : VideoState) -> Int {
  match self {
    Loading => 0
    Playing => 1
    Paused => 2
    Ended => 3
    Error => 4
  }
}

///|
/// Decodes a `BK_VIDEO_*` integer (`1` Playing, `2` Paused, `3` Ended, `4` Error; else `Loading`).
pub fn VideoState::from_int(v : Int) -> VideoState {
  match v {
    1 => Playing
    2 => Paused
    3 => Ended
    4 => Error
    _ => Loading
  }
}

///|
/// A video / animation player (`BKVideo`). Free it before `image_exit()`.
pub struct Video {
  priv inner : @bui.Video
  priv owned : Bool
}

///|
/// The underlying `@bui` handle (escape hatch).
pub fn Video::raw(self : Video) -> @bui.Video {
  self.inner
}

///|
/// C: `BKVideo * BK_video_new(const char * path)`
///
/// Opens a media file, or `None` when it cannot be opened.
pub fn Video::new(path : String) -> Video? {
  match @bui.video_new(path) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// C: `void BK_video_free(BKVideo * v)`
///
/// Frees an owned player (audio streams are released on their own thread).
pub fn Video::free(self : Video) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.video_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// C: `void BK_video_play(BKVideo * v)`
pub fn Video::play(self : Video) -> Unit {
  @bui.video_play(self.inner)
}

///|
/// C: `void BK_video_pause(BKVideo * v)`
pub fn Video::pause(self : Video) -> Unit {
  @bui.video_pause(self.inner)
}

///|
/// C: `void BK_video_seek(BKVideo * v, double seconds)`
pub fn Video::seek(self : Video, seconds : Double) -> Unit {
  @bui.video_seek(self.inner, seconds)
}

///|
/// C: `void BK_video_set_loop(BKVideo * v, int on)`
pub fn Video::set_loop(self : Video, on : Bool) -> Unit {
  @bui.video_set_loop(self.inner, if on { 1 } else { 0 })
}

///|
/// C: `void BK_video_set_controls(BKVideo * v, int on)`
pub fn Video::set_controls(self : Video, on : Bool) -> Unit {
  @bui.video_set_controls(self.inner, if on { 1 } else { 0 })
}

///|
/// C: `void BK_video_set_muted(BKVideo * v, int on)`
pub fn Video::set_muted(self : Video, on : Bool) -> Unit {
  @bui.video_set_muted(self.inner, if on { 1 } else { 0 })
}

///|
/// C: `int BK_video_muted(const BKVideo * v)`
pub fn Video::muted(self : Video) -> Bool {
  @bui.video_muted(self.inner) != 0
}

///|
/// C: `void BK_video_set_volume(BKVideo * v, double volume)`
pub fn Video::set_volume(self : Video, volume : Double) -> Unit {
  @bui.video_set_volume(self.inner, volume)
}

///|
/// C: `double BK_video_volume(const BKVideo * v)`
pub fn Video::volume(self : Video) -> Double {
  @bui.video_volume(self.inner)
}

///|
/// C: `void BK_video_set_rate(BKVideo * v, double rate)`
pub fn Video::set_rate(self : Video, rate : Double) -> Unit {
  @bui.video_set_rate(self.inner, rate)
}

///|
/// C: `void BK_video_set_audio_effects(BKVideo * v, int on)`
pub fn Video::set_audio_effects(self : Video, on : Bool) -> Unit {
  @bui.video_set_audio_effects(self.inner, if on { 1 } else { 0 })
}

///|
/// C: `int BK_video_audio_effects(const BKVideo * v)`
pub fn Video::audio_effects(self : Video) -> Bool {
  @bui.video_audio_effects(self.inner) != 0
}

///|
/// C: `void BK_video_set_poster(BKVideo * v, const char * path)`
pub fn Video::set_poster(self : Video, path : String) -> Unit {
  @bui.video_set_poster(self.inner, path)
}

///|
/// C: `void BK_video_set_listener(BKVideo * v, void (*fn)(void * data, int state), void * data)`
///
/// Called when the playback state changes (`None` removes the handler).
pub fn Video::set_listener(self : Video, cb : ((VideoState) -> Unit)?) -> Unit {
  let wrapped : ((@bui.Video, Int) -> Unit)? = match cb {
    Some(f) => Some(fn(_v : @bui.Video, st : Int) { f(VideoState::from_int(st)) })
    None => None
  }
  @bui.video_set_listener(self.inner, wrapped)
}

///|
/// C: `int BK_video_state(const BKVideo * v)`
pub fn Video::state(self : Video) -> VideoState {
  VideoState::from_int(@bui.video_state(self.inner))
}

///|
/// C: `double BK_video_duration(const BKVideo * v)`
pub fn Video::duration(self : Video) -> Double {
  @bui.video_duration(self.inner)
}

///|
/// C: `double BK_video_time(const BKVideo * v)`
pub fn Video::time(self : Video) -> Double {
  @bui.video_time(self.inner)
}

///|
/// C: `int BK_video_size(const BKVideo * v, int * r_w, int * r_h)`
///
/// Intrinsic frame size, or `None` when unknown.
pub fn Video::size(self : Video) -> (Int, Int)? {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  if @bui.video_size(self.inner, w, h) != 0 {
    Some((w[0], h[0]))
  } else {
    None
  }
}

///|
/// C: `int BK_video_has_audio(const BKVideo * v)`
pub fn Video::has_audio(self : Video) -> Bool {
  @bui.video_has_audio(self.inner) != 0
}

///|
/// C: `int BK_video_texture(BKVideo * v, int w, int h, int frame)`
///
/// A `BUI_texture_*` holding the current frame at `w` x `h` (or `0`).
pub fn Video::texture(self : Video, w : Int, h : Int, frame : Int) -> Int {
  @bui.video_texture(self.inner, w, h, frame)
}

///|
/// C: `const char * BK_video_backends(void)`
///
/// The media backends compiled in (e.g. `"ffmpeg"`), or `None`.
pub fn video_backends() -> String? {
  @bui.video_backends()
}

///|
/// C: `void BK_node_set_video(BKNode * node, BKVideo * v, int fit)`
///
/// Shows `video`'s current frame on a node, fitted by `fit`. The player is
/// borrowed: `@kit` keeps it alive until it is replaced on this node or the
/// node is freed.
pub fn Node::set_video(self : Node, video : Video, fit? : Fit) -> Unit {
  keep_video(@bui.node_addr(self.inner), video)
  @bui.node_set_video(self.inner, video.inner, fit.unwrap_or(Fit::Contain).to_int())
}

///|
/// Keeps the currently borrowed `Video` of each node alive (keyed by C
/// `BKNode*` address, one slot per node matching `BKNode.image`).
let borrowed_videos : Map[UInt64, Video] = Map([])

///|
fn keep_video(owner_key : UInt64, v : Video) -> Unit {
  borrowed_videos[owner_key] = v
  let _ = borrowed_images.remove(owner_key)
}
