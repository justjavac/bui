// Sound playback (C: BK_sound_*, BK_SOUND_*).

///|
/// Playback state of a `Sound` (`BK_SOUND_*` integer codes `0..5`), returned by
/// `Sound::state()`. Poll `Sound::state()` on the UI thread; sounds have no
/// listener callback in `@kit`.
pub(all) enum SoundState {
  /// Track is still being opened or no audio track has finished opening yet
  /// (`BK_SOUND_LOADING`, `0`). Returned by `from_int` for `0` or any unknown code.
  Loading
  /// Actively playing on the default audio output (`BK_SOUND_PLAYING`, `1`).
  Playing
  /// Paused by `Sound::pause` (`BK_SOUND_PAUSED`, `2`).
  Paused
  /// Track played to its end (or non-looping stream ended and output drained)
  /// (`BK_SOUND_ENDED`, `3`). Call `Sound::play` to start again from `0.0`.
  Ended
  /// Reader/decoder failed or failed to open the track (e.g. nonexistent file or
  /// unsupported codec — reported asynchronously after `Sound::new` succeeded)
  /// (`BK_SOUND_ERROR`, `4`).
  Error
  /// Playing was requested, but there is no usable audio output right now (none
  /// connected or sound server unavailable) (`BK_SOUND_NO_OUTPUT`, `5`).
  /// Playback continues from its current position once an output is available.
  NoOutput
}

///|
/// Returns the `BK_SOUND_*` integer code: `0` `Loading`, `1` `Playing`,
/// `2` `Paused`, `3` `Ended`, `4` `Error`, `5` `NoOutput`.
pub fn SoundState::to_int(self : SoundState) -> Int {
  match self {
    Loading => 0
    Playing => 1
    Paused => 2
    Ended => 3
    Error => 4
    NoOutput => 5
  }
}

///|
/// Decodes a `BK_SOUND_*` integer state code: `1` -> `Playing`, `2` -> `Paused`,
/// `3` -> `Ended`, `4` -> `Error`, `5` -> `NoOutput`; `0` and any unrecognized
/// integer map to `Loading` (so `from_int(x).to_int() == 0` for unknown `x`).
pub fn SoundState::from_int(v : Int) -> SoundState {
  match v {
    1 => Playing
    2 => Paused
    3 => Ended
    4 => Error
    5 => NoOutput
    _ => Loading
  }
}

///|
/// An audio-only sound player (`BKSound`) playing the first audio track of a
/// file or URL on the default output device (no picture), using the platform's
/// video/audio backend (Media Foundation on Windows, AVFoundation on macOS,
/// GStreamer where compiled on Linux).
///
/// Lifecycle and threading rules:
/// - UI-thread API (all calls on the UI / window loop thread). Opening, decoding
///   and seeking run on the audio device's own thread, so methods do not block
///   on disk or network IO.
/// - `Sound::new` **autoplays immediately** at volume `1.0` and plays once (no
///   loop or playback-rate API exists on `Sound`). Poll `state()` for `Ended` or
///   `Error`; `play()` on an ended sound restarts it from `0.0`.
/// - Sounds borrow image-cache/loader infrastructure: free every `Sound` with
///   `Sound::free()` before calling `image_exit()` at process shutdown.
/// - `Sound::free()` returns `true` once for an owned handle and `false` on
///   borrowed or already-freed handles. It normally returns at once while audio
///   output winds down on a separate reaper thread; if the OS cannot start that
///   thread it closes on the calling thread (which may wait for a decoder).
///
/// Example:
/// ```mbt nocheck
/// match Sound::new("sounds/chime.wav") {
///   Some(s) => {
///     s.set_volume(0.5)
///     ignore(s.volume())
///     s.seek(0.25)
///     s.pause()
///     match s.state() {
///       SoundState::Paused => s.play()
///       SoundState::Ended => s.play()
///       _ => ()
///     }
///     ignore(s.time())
///     ignore(s.duration())
///     ignore(s.state().to_int())
///     let _ = s.free()
///   }
///   None => ()
/// }
/// ()
/// ```
pub struct Sound {
  priv inner : @bui.Sound
  priv owned : Bool
}

///|
/// Returns the underlying owned `@bui.Sound` handle (escape hatch). Prefer the
/// `Sound` methods for normal use and `Sound::free()` for ownership-safe
/// teardown.
pub fn Sound::raw(self : Sound) -> @bui.Sound {
  self.inner
}

///|
/// Creates an **owned** sound player for `path` (a local audio file path or URL
/// readable by the platform's audio backend: MP3, WAV, m4a/AAC, etc. — whatever
/// the compiled video backend decodes) and **starts playback immediately**.
///
/// When `None` is returned (verified in `sound.c` and `audio.c`):
/// - `path` is empty (`""`); or
/// - this build has no sound-capable media backend (`sound_codec()` is `NULL`);
///   or
/// - the audio output device could not be opened (`bk_audio_new` failed to open
///   `BKAudio` / `bk_audio_device_open`).
///
/// Important lazy failure behavior: `Sound::new` does **not** read or decode
/// the file on the calling thread. A nonexistent file, unreachable URL or
/// unsupported codec can still return `Some(sound)` — the failure is discovered
/// on the audio thread and later reported by `Sound::state()` as
/// `SoundState::Error`. Initial `volume()` is `1.0` and `state()` is
/// `Loading` until the track opens (or `NoOutput` if an output is temporarily
/// unavailable). There is no looping API: non-looping playback ends in
/// `SoundState::Ended`. Returns an owned handle (`owned = true`).
///
/// C: `BKSound * BK_sound_new(const char * src)`
pub fn Sound::new(path : String) -> Sound? {
  match @bui.sound_new(path) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Releases an owned `Sound` player and returns `true` on the first successful
/// free. Returns `false` without side effects for borrowed handles or handles
/// already freed.
///
/// Normally `BK_sound_free` returns at once and closes the audio output on a
/// separate reaper thread; if the OS cannot start a reaper thread it closes
/// synchronously on the calling thread (which can block until the output thread
/// leaves a decoder call). Always free all sounds **before** calling
/// `image_exit()` at shutdown. Do not use `self` after `free()` returned `true`.
///
/// C: `void BK_sound_free(BKSound * s)`
pub fn Sound::free(self : Sound) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.sound_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// Starts or resumes playback on the default audio output. Calling `play()` on
/// a sound in `SoundState::Ended` rewinds to `0.0` seconds and plays from the
/// beginning again. Calling it while already playing is harmless.
///
/// C: `void BK_sound_play(BKSound * s)`
pub fn Sound::play(self : Sound) -> Unit {
  @bui.sound_play(self.inner)
}

///|
/// Pauses playback and remembers the current playback position (in seconds)
/// for `time()` and later `play()`. Calling `pause()` when not playing is a
/// no-op. Does not close the audio output or unload the track.
///
/// C: `void BK_sound_pause(BKSound * s)`
pub fn Sound::pause(self : Sound) -> Unit {
  @bui.sound_pause(self.inner)
}

///|
/// Seeks the playback position to `seconds` (in seconds) without changing
/// whether the sound is playing or paused.
///
/// Clamping (`sound.c` lines 79–87): values `<= 0.0` and `NaN` seek to `0.0`;
/// when the track duration is known (`duration > 0.0`), values above `duration`
/// are clamped to `duration`. The position is applied asynchronously to the
/// audio reader/output on its thread and `time()` reflects `seconds` (clamped)
/// while paused or until the audio clock resumes.
///
/// C: `void BK_sound_seek(BKSound * s, double seconds)`
pub fn Sound::seek(self : Sound, seconds : Double) -> Unit {
  @bui.sound_seek(self.inner, seconds)
}

///|
/// Sets playback volume. Values are clamped to `0.0..=1.0` (`0.0` is silence,
/// `1.0` is full gain), and `NaN` becomes `0.0` (`bk_audio_clamp_gain`).
/// Default volume at `Sound::new` is `1.0`. Volume changes take effect on the
/// audio output without changing `state()`.
///
/// C: `void BK_sound_set_volume(BKSound * s, double volume)`
pub fn Sound::set_volume(self : Sound, volume : Double) -> Unit {
  @bui.sound_set_volume(self.inner, volume)
}

///|
/// Returns the current playback volume in `0.0..=1.0` (the last value set via
/// `set_volume` after clamping, initially `1.0`).
///
/// C: `double BK_sound_volume(const BKSound * s)`
pub fn Sound::volume(self : Sound) -> Double {
  @bui.sound_volume(self.inner)
}

///|
/// Returns the track length in **seconds**, or `0.0` until the track has been
/// opened and its duration is known (and for streams with unknown duration).
/// Poll this or `state()` on the UI thread before relying on duration-based
/// progress bars or seeking.
///
/// C: `double BK_sound_duration(const BKSound * s)`
pub fn Sound::duration(self : Sound) -> Double {
  @bui.sound_duration(self.inner)
}

///|
/// Returns the current playback position in **seconds**: the audio output
/// clock position while playing with a running clock, the held position when
/// paused or before the clock starts, or the track duration (when known) once
/// playback has ended in `SoundState::Ended`.
///
/// C: `double BK_sound_time(const BKSound * s)`
pub fn Sound::time(self : Sound) -> Double {
  @bui.sound_time(self.inner)
}

///|
/// Polls and returns the current playback state as `SoundState` (mapping C's
/// `BK_SOUND_*` integer `0..5` via `SoundState::from_int`). Checked in order by C
/// (`sound.c` lines 102–117): `Error` if the reader/device failed; `Ended` if the
/// track finished and output drained; `Paused` if paused by `pause`; `NoOutput`
/// if playing but the device has no output to play to right now; `Playing` once
/// the audio track is open; otherwise `Loading`. Call on the UI thread — there
/// is no state listener callback for `Sound`.
///
/// C: `int BK_sound_state(const BKSound * s)`
pub fn Sound::state(self : Sound) -> SoundState {
  SoundState::from_int(@bui.sound_state(self.inner))
}
