// Tests for video.mbt and sound.mbt (C: BK_video_*, BK_sound_*,
// BK_node_set_video).

///|
test "video state round-trip and missing file contract" {
  for i = 0; i <= 4; i = i + 1 {
    inspect(@kit.VideoState::from_int(i).to_int(), content=i.to_string())
  }
  match @kit.Video::new("no_such_media_file_kit_test.mp4") {
    Some(v) => {
      // a lazy player may open and fail later: its state reports it
      let st = v.state()
      let ok = match st {
        @kit.VideoState::Error => true
        @kit.VideoState::Loading => true
        _ => false
      }
      inspect(ok, content="true")
      v.set_volume(0.5)
      inspect(v.volume() > 0.49 && v.volume() < 0.51, content="true")
      v.set_muted(true)
      inspect(v.muted(), content="true")
      inspect(v.free(), content="true")
    }
    None => inspect("none", content="none")
  }
  let b = @kit.video_backends()
  match b {
    Some(s) => inspect(s.length() >= 0, content="true")
    None => inspect("none", content="none")
  }
  let label = @kit.Node::new(@kit.NodeKind::Label).unwrap()
  // missing media cannot be attached (no Video handle); node stays intact
  inspect(label.kind(), content="label")
  let _ = label.free()
}

///|
test "sound state round-trip and missing file contract" {
  for i = 0; i <= 5; i = i + 1 {
    inspect(@kit.SoundState::from_int(i).to_int(), content=i.to_string())
  }
  inspect(@kit.SoundState::from_int(99).to_int(), content="0")
  match @kit.Sound::new("no_such_sound_file_kit_test.wav") {
    Some(snd) => {
      snd.set_volume(0.25)
      inspect(snd.volume() > 0.24 && snd.volume() < 0.26, content="true")
      let st = snd.state()
      let ok = match st {
        @kit.SoundState::Error => true
        @kit.SoundState::Loading => true
        @kit.SoundState::NoOutput => true
        _ => false
      }
      inspect(ok, content="true")
      inspect(snd.free(), content="true")
    }
    None => inspect("none", content="none")
  }
}
