// White-box tests for the glass demo.

///|
test "glass update clamps brightness and toggles" {
  let m : Model = { brightness: 70.0, wifi: true, playing: true }
  let (m1, _) = update(m, Brightness(140.0))
  assert_true(m1.brightness == 100.0)
  let (m2, _) = update(m1, Brightness(-5.0))
  assert_true(m2.brightness == 0.0)
  let (m3, _) = update(m2, TogglePlay)
  assert_true(!m3.playing)
  let (m4, _) = update(m3, Wifi(false))
  assert_true(!m4.wifi)
}

///|
test "glass ORBS source and headless render interactions" {
  assert_true(ORBS.length() == 843)
  assert_true(ORBS.has_prefix("\nvec4 effect(vec2 p) {"))
  assert_true(ORBS.has_suffix("\n    return vec4(c + 0.03 * g, 1.0);\n}"))

  @ui.reset_runtime()
  let s = glass_app().mount_headless(width=900, height=560, theme=demo_theme())
  assert_true(s.has_text("Display"))
  assert_true(s.has_text("70%"))
  assert_true(s.has_text("Pause"))
  assert_true(s.has_text("Now playing"))
  // native controls mapped: range + checkbox
  assert_true(s.native_input_count() == 2)
  assert_eq(s.native_input_checked("wifi"), Some(true))

  // click play button -> label flips
  let (px, py) = {
    let b = s.bounds("play").unwrap()
    (b.0 + b.2 / 2.0, b.1 + b.3 / 2.0)
  }
  assert_true(s.click(px, py))
  assert_true(s.has_text("Play"))
  assert_true(!s.has_text("Pause"))

  // click checkbox toggles wifi off
  let cb = s.bounds("wifi").unwrap()
  assert_true(s.click(cb.0 + cb.2 / 2.0, cb.1 + cb.3 / 2.0))
  assert_eq(s.native_input_checked("wifi"), Some(false))

  // click range near low end changes brightness readout
  let rb = s.bounds("brightness").unwrap()
  assert_true(s.click(rb.0 + rb.2 * 0.2, rb.1 + rb.3 / 2.0))
  assert_true(!s.has_text("70%"))
  s.free()
  @kit.text_sync()
}
