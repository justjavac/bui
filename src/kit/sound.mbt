// Sound playback (C: BK_sound_*, BK_SOUND_*).

///|
/// Playback state of a `Sound` (`BK_SOUND_*`).
pub(all) enum SoundState {
  /// Sound track is still loading or decoding (`0`).
  Loading
  /// Actively playing (`1`).
  Playing
  /// Paused by the caller (`2`).
  Paused
  /// Playback finished (`3`).
  Ended
  /// Loading or playback error (`4`).
  Error
  /// Playing, but no audio output is available right now (`5`).
  NoOutput
}

///|
/// Returns the C `BK_SOUND_*` state integer (`0` loading .. `5` no-output).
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
/// Decodes a `BK_SOUND_*` integer (`1..5` map to Playing..NoOutput; else `Loading`).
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
/// A sound player (`BKSound`). Free it before `image_exit()`.
pub struct Sound {
  priv inner : @bui.Sound
  priv owned : Bool
}

///|
/// The underlying `@bui` handle (escape hatch).
pub fn Sound::raw(self : Sound) -> @bui.Sound {
  self.inner
}

///|
/// C: `BKSound * BK_sound_new(const char * path)`
///
/// Loads an audio file, or `None` when it cannot be opened.
pub fn Sound::new(path : String) -> Sound? {
  match @bui.sound_new(path) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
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
/// C: `void BK_sound_play(BKSound * s)`
pub fn Sound::play(self : Sound) -> Unit {
  @bui.sound_play(self.inner)
}

///|
/// C: `void BK_sound_pause(BKSound * s)`
pub fn Sound::pause(self : Sound) -> Unit {
  @bui.sound_pause(self.inner)
}

///|
/// C: `void BK_sound_seek(BKSound * s, double seconds)`
pub fn Sound::seek(self : Sound, seconds : Double) -> Unit {
  @bui.sound_seek(self.inner, seconds)
}

///|
/// C: `void BK_sound_set_volume(BKSound * s, double volume)`
pub fn Sound::set_volume(self : Sound, volume : Double) -> Unit {
  @bui.sound_set_volume(self.inner, volume)
}

///|
/// C: `double BK_sound_volume(const BKSound * s)`
pub fn Sound::volume(self : Sound) -> Double {
  @bui.sound_volume(self.inner)
}

///|
/// C: `double BK_sound_duration(const BKSound * s)`
pub fn Sound::duration(self : Sound) -> Double {
  @bui.sound_duration(self.inner)
}

///|
/// C: `double BK_sound_time(const BKSound * s)`
pub fn Sound::time(self : Sound) -> Double {
  @bui.sound_time(self.inner)
}

///|
/// C: `int BK_sound_state(const BKSound * s)`
pub fn Sound::state(self : Sound) -> SoundState {
  SoundState::from_int(@bui.sound_state(self.inner))
}
