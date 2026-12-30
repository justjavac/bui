// White-box tests for the motion editor demo.

///|
test "layer_at smoothstep interpolation and key_layer immutable edits" {
  let l = initial_layers()[1] // btn bg, keys at 0, 2, 4
  let a = layer_at(l, -1.0)
  assert_true(a.x == 0.2 && a.s == 1.0)
  let b = layer_at(l, 99.0)
  assert_true(b.x == 0.8 && (b.y - 0.78).abs() < 0.0001)
  let mid = layer_at(l, 1.0) // u=0.5 smoothstep = 0.5
  assert_true((mid.x - 0.35).abs() < 0.0001)

  let before_len = l.keys.length()
  let l2 = key_layer(l, 1.0, fn(x) { { ..x, s: 2.2 } })
  assert_true(l.keys.length() == before_len) // original untouched
  assert_true(l2.keys.length() == before_len + 1)
  // inserted in sorted position
  for i = 0; i < l2.keys.length() - 1; i = i + 1 {
    assert_true(l2.keys[i].0 < l2.keys[i + 1].0)
  }
  // replacing near existing time keeps count
  let l3 = key_layer(l2, 1.0 + 0.1 / FPS, fn(x) { { ..x, s: 2.5 } })
  assert_true(l3.keys.length() == l2.keys.length())
  assert_true((layer_at(l3, 1.0).s - 2.5).abs() < 0.01)
}

///|
test "editor set_t frame snapping and jump_to" {
  assert_true((set_t(0.5 / FPS) - 1.0 / FPS).abs() < 0.0001)
  assert_true(set_t(99.0) == DUR)
  assert_true(set_t(-1.0) == 0.0)
  let m : Model = { layers: initial_layers(), sel: 1, t: 0.0, playing: None }
  assert_true((jump_to(m, 1.0) - 2.0).abs() < 0.0001)
  let m2 = { ..m, t: 2.5 }
  assert_true((jump_to(m2, -1.0) - 2.0).abs() < 0.0001)
  assert_true((jump_to(m2, 1.0) - 4.0).abs() < 0.0001)
}

///|
test "editor headless render scrub and slider keyframe" {
  @ui.reset_runtime()
  let s = editor_app().mount_headless(width=1240, height=680, theme=demo_theme())
  assert_true(s.has_text("Effect Controls"))
  assert_true(s.has_text("nav bg (GPU shader)"))
  assert_true(s.has_text("btn bg"))
  assert_true(s.has_text("3 ◆"))
  // 4 prop sliders + 1 scrub slider = 5 native ranges
  assert_true(s.native_input_count() == 5)

  let story_dir = "_analysis/editor_wb_sb"
  let st = @demos.Story::new(s, story_dir, 1240, 680)
  let _ = st.click("next-key")
  assert_true(st.has_text("0:00:02:00")) // btn bg first key after t=0 is at 2.0s -> frame 48
  let (px, py, pw, ph) = st.bounds("prop-2")
  st.drag(px + pw * 0.3, py + ph / 2.0, px + pw * 0.8, py + ph / 2.0)
  assert_true(st.has_text("4 ◆")) // new keyframe added on btn bg
  s.free()
  @kit.text_sync()
}
