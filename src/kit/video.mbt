// Video: one player for GIF, WebP and video files (C: BK_video_*,
// BK_node_set_video, BK_VIDEO_*).

///|
/// Playback/loading state of a `Video` (`BK_VIDEO_*` integer codes `0..4`).
///
/// These are `BK_VIDEO_*` state codes (not event kinds): `Loading` `0`,
/// `Playing` `1`, `Paused` `2`, `Ended` `3`, `Error` `4`. `Video::state()`
/// returns this enum and `Video::set_listener` delivers it to its callback.
pub(all) enum VideoState {
  /// Player is still opening or decoding the first frame (`BK_VIDEO_LOADING`,
  /// `0`). Also returned by `from_int` for `0` or unrecognized integers.
  Loading
  /// Clock is running and playback is active (`BK_VIDEO_PLAYING`, `1`). At a
  /// `rate != 1.0` frames still advance while sound output stays paused.
  Playing
  /// Paused via `Video::pause` or the built-in controls (`BK_VIDEO_PAUSED`, `2`).
  /// A pause before the first frame keeps the first frame displayed once loaded.
  Paused
  /// Reached the end of a non-looping play (`BK_VIDEO_ENDED`, `3`); the last
  /// frame stays on screen. `Video::play` restarts an ended video from `0.0`.
  Ended
  /// Opening or decoding the media failed (`BK_VIDEO_ERROR`, `4`). `from_int`
  /// also returns `Loading` rather than `Error` for unknown codes.
  Error
}

///|
/// Returns the `BK_VIDEO_*` integer code: `0` `Loading`, `1` `Playing`,
/// `2` `Paused`, `3` `Ended`, `4` `Error`.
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
/// Decodes a `BK_VIDEO_*` integer state code: `1` -> `Playing`, `2` -> `Paused`,
/// `3` -> `Ended`, `4` -> `Error`; `0` and any other integer map to `Loading`.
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
/// A video or animated-image player (`BKVideo`) for movies (MP4/MOV, WebM/MKV,
/// etc. via OS/GStreamer backends), GIF and animated WebP (and other animated
/// formats decoded by the image animation codecs).
///
/// Lifecycle and rendering model (from `BUI_kit.h` and `video.c`):
/// - UI-thread API (window loop thread); the state listener installed with
///   `Video::set_listener` also runs on the UI thread.
/// - `Video::new` creates a **lazy** player that autoplays with sound by default
///   (`rate = 1.0`, `volume = 1.0`, `loop = false`, `muted = false`, `controls`
///   off) once first drawn on a node or queried via `Video::texture`. State is
///   `VideoState::Loading` until the first frame is ready.
/// - Frames advance only while the player is shown and drawn (`Video` on a
///   visible, unclipped node in a visible window, or `Video::texture` called
///   each frame by a custom host); hidden/off-screen videos decode nothing new,
///   though sound (when playing at `rate == 1.0`) keeps playing and the picture
///   catches up with the sound clock when shown again.
/// - Free with `Video::free()` before `image_exit()` at shutdown. Detach the
///   video from nodes first (e.g. free the nodes or replace their image);
///   `video.free()` automatically removes the listener closure from the
///   binding's registry (calling `video.set_listener(None)` beforehand is
///   optional and safe).
///
/// Example:
/// ```mbt nocheck
/// let node = Node::new(NodeKind::Image).unwrap()
/// match Video::new("media/intro.mp4") {
///   Some(v) => {
///     v.set_muted(true)
///     v.set_loop(true)
///     v.set_volume(0.8)
///     v.set_rate(1.0)
///     v.set_controls(false)
///     v.set_poster("media/poster.png")
///     v.set_listener(Some(fn(st : VideoState) -> Unit { ignore(st.to_int()) }))
///     node.set_video(v, fit=Fit::Contain)
///     v.play()
///     v.seek(2.0)
///     ignore(v.state())
///     ignore(v.duration())
///     ignore(v.time())
///     ignore(v.size())
///     ignore(v.muted())
///     ignore(v.has_audio())
///     ignore(video_backends().unwrap_or(""))
///     let _ = node.free()
///     v.set_listener(None)
///     let _ = v.free()
///   }
///   None => {
///     let _ = node.free()
///   }
/// }
/// ()
/// ```
pub struct Video {
  priv inner : @bui.Video
  priv owned : Bool
}

///|
/// Returns the underlying owned `@bui.Video` handle (escape hatch). Prefer the
/// `Video` methods and `Video::free()` for normal ownership-safe teardown.
pub fn Video::raw(self : Video) -> @bui.Video {
  self.inner
}

///|
/// Creates an **owned** lazy video/animation player for `path` (file path or
/// source string readable by the image/animation/video loader — movies such as
/// MP4/MOV/WebM/MKV via Media Foundation / AVFoundation / GStreamer, plus GIF
/// and animated WebP via BUI's image animation codecs).
///
/// Defaults and lazy failure semantics (verified in `video.c` and `cache.c`):
/// - Returns `None` **only when `path` is empty (`""`)** (or source interning
///   failed), **not** merely because the file does not exist or cannot be
///   decoded. Nonexistent files and unsupported formats return `Some(player)`
///   and later report `VideoState::Error` once loading is attempted.
/// - The player does not decode on `Video::new`: loading starts when the video
///   is first drawn on a `"video"` or `"image"` node (via `Node::set_video`) or
///   requested via `Video::texture`. Until loaded, `state()` is
///   `VideoState::Loading` and `duration()` is `0.0`.
/// - Autoplays with sound by default: initial `rate` is `1.0`, `volume` is
///   `1.0`, `muted` is `false`, `loop` is `false` (plays once), `controls` is
///   `false`. Call `set_muted(true)` **before the first draw** for silent
///   autoplay, or `pause()` before the first draw to show the first frame
///   paused instead of autoplaying.
/// - Sound plays on the default output once the first frame loads (first
///   decodable audio track only); when `rate != 1.0` sound pauses and frames
///   run on their own clock.
///
/// C: `BKVideo * BK_video_new(const char * src)`
pub fn Video::new(path : String) -> Video? {
  match @bui.video_new(path) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Frees an owned `Video` player and returns `true`; returns `false` without
/// side effects on borrowed handles or handles already freed. Audio output is
/// released asynchronously on its own thread and the private image-cache entry
/// is released (an in-flight cache request may finish before its entry is
/// dropped; the video's sound clock pointer is detached first so freed memory
/// is never referenced by the clock).
///
/// Teardown notes:
/// 1. Ensure no node still displays this video — free the node(s) (e.g.
///    `node.free()`) or replace the node's image (`node.set_image_source("")`,
///    `node.set_image`, `node.set_imbuf`, or another `set_video`), because C
///    `BKNode` borrows `BKVideo*` without refcounting it. Freeing a node through
///    `@kit` `Node::free` also drops `@kit`'s per-node video keep-alive entries
///    for the whole C-freed subtree.
/// 2. Listener cleanup is automatic: `@bui.video_free` unregisters the
///    listener from `@bui`'s callback registry before freeing the C video, so
///    calling `v.free()` directly is safe even after `set_listener(Some(...))`.
///    Calling `set_listener(None)` before `free()` is also fine (idempotent).
/// 3. Free any texture handle still owned from `Video::texture` via
///    `@bui.texture_free` (this method does not free external `BUI_texture`
///    handles). Free all videos before calling `image_exit()` at shutdown.
///
/// C: `void BK_video_free(BKVideo * v)`
pub fn Video::free(self : Video) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.video_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// Resumes playback (or starts playing if paused). If the video is in
/// `VideoState::Ended`, it restarts from the beginning (`0.0` seconds; audio is
/// sought back to `0.0` too). Requests an immediate clock/frame step and redraw
/// via `changed(v)`. Sound resumes only when `rate == 1.0` and not muted (muting
/// still advances the clock).
///
/// C: `void BK_video_play(BKVideo * v)`
pub fn Video::play(self : Video) -> Unit {
  @bui.video_play(self.inner)
}

///|
/// Pauses playback at its current position and pauses audio output. Frames and
/// sound hold position until `play` or `seek`; `state()` becomes
/// `VideoState::Paused` once loaded (before first load completes, `state()`
/// remains `VideoState::Loading` per `imb_play_state`, and the video will show
/// its first frame paused once loaded).
///
/// C: `void BK_video_pause(BKVideo * v)`
pub fn Video::pause(self : Video) -> Unit {
  @bui.video_pause(self.inner)
}

///|
/// Seeks to `seconds` (media position in seconds). Non-finite values (`NaN` or
/// infinities) are ignored (`isfinite` guard in C). Finite values are clamped to
/// `0.0..duration` when `duration > 0.0` (and to `>= 0.0` otherwise).
///
/// Does not change the play/pause flag (`p->paused`): a paused video stays
/// paused and a playing video keeps playing, while the target frame is decoded
/// and shown as soon as it is ready whether paused or playing. `time()` returns
/// the seek target immediately while that seek is being decoded. Seeking also
/// clears the `Ended` flag and resets loop/play counters, so seeking an ended
/// non-paused video resumes `Playing` state once the frame is ready.
///
/// C: `void BK_video_seek(BKVideo * v, double seconds)`
pub fn Video::seek(self : Video, seconds : Double) -> Unit {
  @bui.video_seek(self.inner, seconds)
}

///|
/// Enables (`on == true`) or disables (`on == false`) looping. With looping on,
/// `Video` loops forever (`BKImPlay` loop count `0`); with looping off it plays
/// once (`loops = 1`) and finishes in `VideoState::Ended`. Default is `false`
/// (play once). Enabling loop on an already ended video clears its finished
/// state so it continues from the top again.
///
/// C: `void BK_video_set_loop(BKVideo * v, int on)`
pub fn Video::set_loop(self : Video, on : Bool) -> Unit {
  @bui.video_set_loop(self.inner, if on { 1 } else { 0 })
}

///|
/// Shows (`on == true`) or hides (`on == false`) the Blender-style overlay
/// controls bar on nodes of class `"video"`: play/pause button, scrubber with
/// elapsed/total time, and a mute button when `has_audio()` is true. Controls
/// also respond to space (`"space"` key toggles play/pause when `controls` is
/// on). Default is `false` (`controls` starts off in `BK_video_new`).
///
/// Controls are drawn and handled **only by `"video"` nodes** (`bk_cls_video` in
/// `video.c`), not by `"image"` nodes — on an `"image"` node with `set_video`
/// only the fitted frame is drawn. Use `Node::new_raw("video")` or
/// `NodeKind::Raw("video")` to create a `"video"` node (`NodeKind` has no
/// dedicated `Video` enum variant).
///
/// C: `void BK_video_set_controls(BKVideo * v, int on)`
pub fn Video::set_controls(self : Video, on : Bool) -> Unit {
  @bui.video_set_controls(self.inner, if on { 1 } else { 0 })
}

///|
/// Mutes (`on == true`) or unmutes (`on == false`) the video's audio output
/// without stopping the audio clock: the frames still follow sound timing while
/// muted ("the clock still follows it"). Default is `false` (unmuted). Set
/// `muted` before the first draw for a silent autoplay.
///
/// C: `void BK_video_set_muted(BKVideo * v, int on)`
pub fn Video::set_muted(self : Video, on : Bool) -> Unit {
  @bui.video_set_muted(self.inner, if on { 1 } else { 0 })
}

///|
/// Returns whether the video's audio is currently muted (`true` = muted).
/// Default is `false`. Reflects the `muted` flag set by `set_muted` (gain is
/// applied to the audio stream; the clock still advances when muted).
///
/// C: `int BK_video_muted(const BKVideo * v)`
pub fn Video::muted(self : Video) -> Bool {
  @bui.video_muted(self.inner) != 0
}

///|
/// Sets audio volume in `0.0..=1.0` (`0.0` silent, `1.0` full; C clamps values
/// outside that range). Non-finite values (`NaN` or infinities) are **ignored**
/// (`isfinite` guard in `video.c` line 300). Default is `1.0`. Applies to the
/// audio gain without changing mute state or playback state (`set_muted(true)`
/// keeps its mute flag while `volume()` still reports this gain).
///
/// C: `void BK_video_set_volume(BKVideo * v, double volume)`
pub fn Video::set_volume(self : Video, volume : Double) -> Unit {
  @bui.video_set_volume(self.inner, volume)
}

///|
/// Returns the video's audio gain volume (`0.0..=1.0`, default `1.0`), as
/// stored by `set_volume` (independent of `muted()`).
///
/// C: `double BK_video_volume(const BKVideo * v)`
pub fn Video::volume(self : Video) -> Double {
  @bui.video_volume(self.inner)
}

///|
/// Sets playback speed multiplier `rate`. Only finite values `> 0.0` are
/// accepted (`rate <= 0.0`, `NaN` and infinities are ignored). The effective
/// rate is clamped to `1/16 .. 16` (`0.0625 .. 16.0`).
///
/// Audio interaction (verified in `video.c` `sound_follow` and `play.c`):
/// - When `rate == 1.0` and the video is playing, audio plays and the frames
///   follow the audio clock (A/V sync).
/// - At any other rate (`rate != 1.0`), **sound is paused** while video frames
///   continue advancing at `rate` times normal speed on their own frame clock.
///   Returning to `1.0` re-syncs the audio clock from the current video time.
/// - Rate does not change `state()` (`Playing` stays `Playing`) and does not
///   scale the units of `time()`/`duration()`, which remain media seconds.
///
/// C: `void BK_video_set_rate(BKVideo * v, double rate)`
pub fn Video::set_rate(self : Video, rate : Double) -> Unit {
  @bui.video_set_rate(self.inner, rate)
}

///|
/// Sets whether platform system audio "effects"/enhancements are kept (`on`)
/// for the video's sound output.
///
/// Semantics (`BUI_kit.h` and `video.c`):
/// - Default is `off` (`false`): on Windows sound is opened **RAW**, bypassing
///   system audio effects chains (Realtek, Dolby, Nahimic enhancements), which
///   also opens the output in about half the time.
/// - Turning `on = true` keeps system effects. If audio is already open, the
///   audio output is closed and reopened immediately at the current playback
///   position with the new setting (so call before the first draw to avoid a
///   reopen, or change live to apply right away).
/// - Only Windows uses this flag when opening audio; other platforms store and
///   report the flag (`audio_effects()` reflects it) but ignore its effect.
///   The environment variable `BUI_AUDIO_EFFECTS=1` enables it for every video.
///
/// C: `void BK_video_set_audio_effects(BKVideo * v, int on)`
pub fn Video::set_audio_effects(self : Video, on : Bool) -> Unit {
  @bui.video_set_audio_effects(self.inner, if on { 1 } else { 0 })
}

///|
/// Returns the stored audio-effects flag (`false` by default). See
/// `set_audio_effects` for when it affects audio output (Windows) versus only
/// being recorded (`set_audio_effects` updates and reopens audio output when
/// the flag changes).
///
/// C: `int BK_video_audio_effects(const BKVideo * v)`
pub fn Video::audio_effects(self : Video) -> Bool {
  @bui.video_audio_effects(self.inner) != 0
}

///|
/// Sets a poster image file to show until the video's first frame is available
/// (like HTML `<video poster>`). `path` is an image file/source string decoded
/// through the image cache; passing `""` clears the poster (`NULL` source).
/// The poster image is loaded asynchronously via the image cache and does not
/// replace the media source. Before video frames are loaded, `Video::size()`
/// can report the poster's intrinsic size once its header is probed.
///
/// C: `void BK_video_set_poster(BKVideo * v, const char * src)`
pub fn Video::set_poster(self : Video, path : String) -> Unit {
  @bui.video_set_poster(self.inner, path)
}

///|
/// Installs (`Some(cb)`) or removes (`None`) the playback **state-change**
/// listener for this video. `cb` receives a decoded `VideoState` (`Loading`,
/// `Playing`, `Paused`, `Ended` or `Error`), converted by `@kit` from C's
/// integer `state` (`BK_VIDEO_*` codes `0..4`) passed to
/// `BK_video_set_listener`'s `void (*fn)(BKVideo *v, int state, void *data)`.
///
/// Callback and lifetime rules (verified in `video.c` and `manual_misc.mbt`):
/// - Runs on the **UI thread** (window loop thread) on state changes (loaded,
///   playing, paused, ended, error, and internal clock/entry change
///   notifications routed through `heard`).
/// - `@kit`'s `cb` takes only `VideoState`; the underlying `@bui` callback's
///   borrowed `Video` parameter is ignored by this wrapper.
/// - C stores only `fn` and `data` (the binding passes a registry token as
///   `data`). `@bui` stores the MoonBit closure in `video_listener_registry`
///   keyed by the C `BKVideo*` address, shared by wrappers of the same video
///   and replaced by a later `set_listener` call.
/// - Automatic cleanup on free: `@bui.video_free` now unregisters the video's
///   listener entry from the callback registry before freeing the C video
///   (`Video::free` calls `@bui.video_free`), so the closure is released on
///   `free()` even without an explicit `set_listener(None)` and a future
///   `BKVideo` allocated at the same address cannot inherit it. Calling
///   `self.set_listener(None)` before `self.free()` remains safe and
///   idempotent.
/// - `None` both sets C's listener to `NULL` and removes the registry entry.
///
/// C: `void BK_video_set_listener(BKVideo * v, void (*fn)(BKVideo * v, int state, void * data), void * data)`
pub fn Video::set_listener(self : Video, cb : ((VideoState) -> Unit)?) -> Unit {
  let wrapped : ((@bui.Video, Int) -> Unit)? = match cb {
    Some(f) => Some(fn(_v : @bui.Video, st : Int) { f(VideoState::from_int(st)) })
    None => None
  }
  @bui.video_set_listener(self.inner, wrapped)
}

///|
/// Returns the current playback state as `VideoState` (decoded from C's
/// `BK_VIDEO_*` integer `0..4` via `VideoState::from_int`). Before the first
/// frame has loaded this is `VideoState::Loading` (unless decoding already
/// failed with `Error`); once loaded it reflects `Paused`, `Ended` or
/// `Playing`. UI-thread query.
///
/// C: `int BK_video_state(const BKVideo * v)`
pub fn Video::state(self : Video) -> VideoState {
  VideoState::from_int(@bui.video_state(self.inner))
}

///|
/// Returns the media duration in **seconds**, or `0.0` until loaded or when
/// duration is unknown (e.g. some streams/animations). Does not scale with
/// `set_rate` — values are always media seconds.
///
/// C: `double BK_video_duration(const BKVideo * v)`
pub fn Video::duration(self : Video) -> Double {
  @bui.video_duration(self.inner)
}

///|
/// Returns the current playback position in **seconds** (media time): the
/// shown frame's timestamp (`pts`), or the pending seek target while a seek is
/// being decoded (`seek_t` when `seeking`). With audio playing at `rate == 1.0`
/// the frames follow the sound clock. `0.0` before first frame load.
///
/// C: `double BK_video_time(const BKVideo * v)`
pub fn Video::time(self : Video) -> Double {
  @bui.video_time(self.inner)
}

///|
/// Returns intrinsic frame size as `Some((w, h))` in pixels, or `None` when
/// size is not known yet. Once the video has loaded, `w`/`h` are its source
/// pixel dimensions; before video load completes, C `bk_video_size` falls back
/// to a set poster image's probed header size when one exists (`bk_video_size`
/// checks `imb_play_size(...) || bk_image_ref_size(&v->poster, ...)`). So
/// `Some` before `Loading` finishes can be the poster size rather than the
/// video's frame size.
///
/// C: `int BK_video_size(const BKVideo * v, int * r_w, int * r_h)`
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
/// Returns `true` only once the video's audio track is actually open and
/// playable on an audio output device (`bk_audio_has_track(v->audio)`):
/// `false` before playback has started/opened audio, when the file has no
/// decodable audio track for this system, or when no output device could be
/// opened yet. As the header notes: "0 until it has started". Therefore
/// `false` early in `Loading` does not by itself prove the media lacks sound;
/// check again after playback starts (and speaker button on `"video"` controls
/// appears only when this is `true`).
///
/// C: `int BK_video_has_audio(const BKVideo * v)`
pub fn Video::has_audio(self : Video) -> Bool {
  @bui.video_has_audio(self.inner) != 0
}

///|
/// Copies the player's **current frame** into a `BUI_texture` for custom GPU /
/// textured-mesh / Dear ImGui style drawing and returns its integer texture
/// handle (`0` before the first frame exists or on failure).
///
/// Parameters (forwarded directly to `@bui.video_texture(self.inner, tex,
/// max_w, max_h)` and C `BK_video_texture(v, tex, max_w, max_h)`):
/// - `tex` (`Int`): an **existing `BUI_texture` integer handle to reuse/update
///   in place**, or `0` to create a new texture. Pass the handle returned by
///   the previous call on each subsequent frame.
/// - `max_w` (`Int`) and `max_h` (`Int`): **maximum fit bounds in pixels**
///   (width and height fit target bounds via `imb_fit_within`, not an existing
///   texture handle, fixed output size or frame index). `BK_video_texture`
///   always uploads the player's current frame and has no frame-index
///   parameter.
///
/// Texture lifecycle and playback driving (`video.c` `BK_video_texture`):
/// - With `tex == 0` a new RGBA `BUI_texture` is created via `BK_imbuf_texture`
///   when a frame is ready and its handle returned. When a new frame was
///   decoded the texture is updated **in place** (`BK_imbuf_texture_update`).
///   If the reused texture's size differs from the frame size it is freed by C
///   and a new texture created — a size change can recreate the texture and
///   change the handle value, so always store the returned `Int`!
/// - Returns `0` before the first frame is available (or on failure); pass
///   returned `0` back as `tex = 0` next time so a texture gets created once
///   ready. In C's poster / not-yet-decoded branch (`!ib || ib->format ==
///   BUI_PIXMAP_ARGB`) it returns a new `BK_imbuf_texture(ib, 0)` only when an
///   image buffer `ib` exists and `tex` is `0`, and otherwise returns `tex`
///   unchanged (or `0` if `ib` is NULL and `tex` was `0`).
/// - Calling this every frame is what drives loading and frame stepping for a
///   texture-based host (`bk_image_entry_get` marks the frame shown by the
///   host). Keep rendering while `state() == VideoState::Playing`.
/// - Ownership of the returned `BUI_texture` handle belongs to the caller:
///   `Video::free()` does **not** free it. When completely done with a nonzero
///   handle (and no longer passing it back into `texture`), free it with
///   `@bui.texture_free(tex)` (`BUI_texture_free`).
///
/// Example:
/// ```mbt nocheck
/// let v = Video::new("clip.mp4").unwrap()
/// v.set_muted(true)
/// let mut tex = 0
/// for i = 0; i < 3; i = i + 1 {
///   tex = v.texture(tex, 640, 360)
///   ignore(v.state())
/// }
/// if tex != 0 {
///   @bui.texture_free(tex)
/// }
/// v.set_listener(None)
/// let _ = v.free()
/// ()
/// ```
///
/// C: `int BK_video_texture(BKVideo * v, int tex, int max_w, int max_h)`
pub fn Video::texture(self : Video, tex : Int, max_w : Int, max_h : Int) -> Int {
  @bui.video_texture(self.inner, tex, max_w, max_h)
}

///|
/// Returns the comma-separated names of **movie backends** compiled into this
/// build (`BK_video_backends()`): `"mf"` (Windows Media Foundation),
/// `"avfoundation"` (macOS AVFoundation) and/or `"gstreamer"` (Linux/other
/// GStreamer builds), e.g. `Some("mf")` or `Some("gstreamer")`.
///
/// Empty-string and `Option` semantics (verified in `movie.c` and `runtime.mbt`):
/// - C `BK_video_backends()` returns a pointer to a **static non-NULL buffer**
///   whose contents are `""` when built without any movie backend — it never
///   returns `NULL` in current C code. `@bui` converts via `cstr_to_opt`, which
///   returns `None` only on `NULL`, so a build without movie backends yields
///   `Some("")` (an **empty `Some` string**, **not** `None`). Test emptiness
///   (e.g. `video_backends().unwrap_or("")`) rather than checking `is Some` to
///   detect movie support.
/// - GIF and animated WebP playback by `Video` use BUI's image animation codecs
///   (not listed in `BK_video_backends`, which lists only movie container
///   backends), so an empty string here does not mean animated GIF/WebP is
///   unavailable.
///
/// C: `const char * BK_video_backends(void)`
pub fn video_backends() -> String? {
  @bui.video_backends()
}

///|
/// Displays `video`'s current frame on this `Node` with fit mode `fit`
/// (default `Fit::Contain` — preserves aspect ratio inside the node box;
/// other `Fit` variants map to `BK_FIT_*` codes). Sets `n->image_fit` and
/// relayouts and invalidates the node (`BK_node_set_video`). Intended for
/// `"video"` nodes (which also draw `controls` overlay when enabled and handle
/// its input) and `"image"` nodes (which draw only the fitted image); create a
/// `"video"` node with `Node::new_raw("video")` or `NodeKind::Raw("video")`.
///
/// Borrowing and keep-alive rules (verified in `draw.c`, `video.c` and `image.mbt`):
/// - C `BKNode.image` stores a **borrowed** `BKVideo*` (`BK_IMREF_VIDEO`); C
///   neither refcounts nor frees `BKVideo` (the owner frees it). Forgetting to
///   detach before `video.free()` leaves the node pointing at freed C memory.
/// - `@kit` keeps a `Video` wrapper reference in a module map `borrowed_videos`
///   keyed by the C node address so the `Video` value (and its owned box) stays
///   reachable and is not GC-finalized while attached, and removes any
///   `ImBuf` image keep-alive for that node (`set_image`/`set_imbuf`/
///   `set_image_source` on the node likewise clear `borrowed_videos`).
/// - There is **no `Video?` parameter** to pass `None`/`NULL` here, and C's
///   `@bui` wrapper `node_set_video` returns early on a NULL video — so to let
///   go of the video on this node before `video.free()`, either call
///   `node.set_image_source("")` (clears `n->image` and drops the map entry),
///   set another image (`set_image` / `set_imbuf`) or video (`set_video`), or
///   free the node with `node.free()` (drops the map entry for this node and
///   every C-freed descendant node after C `BK_node_free` frees the subtree).
/// - Replacing the video on this node replaces the map's single slot for that
///   node. Do not call `video.free()` while any node still references it.
/// - Playback of frames advances only while the node is actually drawn
///   (visible, not clipped out, window visible); call `video.play()` after
///   attaching if you paused earlier.
///
/// C: `void BK_node_set_video(BKNode * node, BKVideo * v, int fit)`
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
