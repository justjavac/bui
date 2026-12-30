// Whitebox tests for the shaders canary demo: model/update, shader uniform
// formulas and the rendered fallback frame.

///|
fn shaders_pixel_bgr(s : @ui.Session, x : Int, y : Int) -> (Int, Int, Int) {
  let px = s.pixels().unwrap()
  let o = (y * s.width() + x) * 4
  (px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int())
}

///|
test "shader uniforms follow hover, cursor and click age" {
  @ui.reset_runtime()
  let m0 : Model = {
    hover: 0.0,
    hover_target: 0.0,
    mouse_x: 0.0,
    mouse_y: 0.0,
    click_time: None,
    click_x: 0.0,
    click_y: 0.0,
  }
  let pf = plasma_floats(1.5, m0)
  inspect(pf.length(), content="2")
  assert_true((pf[0] - 1.5).abs() < 0.0001)
  assert_true(pf[1].abs() < 0.0001)
  let (m1, _) = update(m0, Hover(true))
  assert_true((m1.hover_target - 1.0).abs() < 0.0001)
  let (m2, _) = update(m1, Frame)
  assert_true((m2.hover - 0.1).abs() < 0.00001)
  let (m3, _) = update(m2, Moved(150.0, 125.0))
  assert_true((m3.mouse_x - 150.0).abs() < 0.0001)
  assert_true((m3.mouse_y - 125.0).abs() < 0.0001)
  let af = aurora_floats(2.0, m3, (0.0, 0.0, 300.0, 250.0))
  inspect(af.length(), content="3")
  assert_true((af[0] - 2.0).abs() < 0.0001)
  assert_true((af[1] - 0.5).abs() < 0.0001)
  assert_true((af[2] - 0.5).abs() < 0.0001)
  // ripple before any click: age -1 and neutral uv
  let rf0 = ripple_floats(2.0, m3, (0.0, 0.0, 300.0, 250.0))
  inspect(rf0.length(), content="4")
  assert_true((rf0[1] + 1.0).abs() < 0.0001)
  inspect(rf0[2], content="0.5")
  inspect(rf0[3], content="0.5")
  // click at the canvas top-left (0,0): uv (0,1), saved 1-v = 0; age = now
  let (m4, _) = update(m3, Pressed(0.0, 0.0))
  let rf1 = ripple_floats(2.0, m4, (0.0, 0.0, 300.0, 250.0))
  assert_true((rf1[1] - 2.0).abs() < 0.0001)
  assert_true(rf1[2].abs() < 0.0001)
  assert_true(rf1[3].abs() < 0.0001)
  // leaving clears the hover target
  let (m5, _) = update(m4, Hover(false))
  assert_true(m5.hover_target.abs() < 0.0001)
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "shaders renders three rounded fallback panels with captions" {
  @ui.reset_runtime()
  let s = shaders_app().mount_headless(width=990, height=290, theme=demo_theme())
  // the animation-frame subscription keeps the session active for the window loop
  inspect(s.has_active_animations(), content="true")
  // plasma fallback (120, 60, 200) at card 1 (x=18..318, y=18..268)
  let (b1, g1, r1) = shaders_pixel_bgr(s, 48, 48)
  inspect(r1, content="120")
  inspect(g1, content="60")
  inspect(b1, content="200")
  // aurora fallback (20, 120, 100) at card 2 (x=336..636)
  let (b2, g2, r2) = shaders_pixel_bgr(s, 366, 48)
  inspect(r2, content="20")
  inspect(g2, content="120")
  inspect(b2, content="100")
  // ripple fallback (20, 90, 140) at card 3 (x=654..954)
  let (b3, g3, r3) = shaders_pixel_bgr(s, 684, 48)
  inspect(r3, content="20")
  inspect(g3, content="90")
  inspect(b3, content="140")
  // 14px rounded corner of the first canvas shows the #232323 page background
  let (bc, gc, rc) = shaders_pixel_bgr(s, 19, 19)
  inspect(rc, content="35")
  inspect(gc, content="35")
  inspect(bc, content="35")
  // captions
  assert_true(s.has_text("Plasma Button"))
  assert_true(s.has_text("Aurora Card"))
  assert_true(s.has_text("Ripple Field"))
  assert_true(s.has_text("hover to speed up"))
  assert_true(s.has_text("follows your cursor"))
  assert_true(s.has_text("click to drop a wave"))
  // interactions walk the same path as the storyboard
  let _ = s.hovered()
  let _ = s.mouse_move(168.0, 143.0)
  // click the ripple card and advance one animation frame
  let _ = s.click(804.0, 143.0)
  s.tick(16)
  let (b4, g4, r4) = shaders_pixel_bgr(s, 684, 48)
  inspect(r4, content="20")
  inspect(g4, content="90")
  inspect(b4, content="140")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}
