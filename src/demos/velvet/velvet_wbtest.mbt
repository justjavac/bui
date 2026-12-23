// White-box tests for the Velvet menu demo.

///|
test "velvet keyframes and update transitions" {
  let m : Model = {
    menu: @demos.MenuState::new(),
    started: 0.0,
    now_s: 0.0,
  }
  let (m1, _) = update(m, Key("Down"))
  assert_true(m1.menu.sel == 1)
  assert_true(m1.menu.hint() == "Browse Projects")
  let (m2, _) = update(m1, Key("Return"))
  assert_eq(m2.menu.open, Some(1))
  // Arrow down while open moves both selection and open sub-menu.
  let (m3, _) = update(m2, Key("Down"))
  assert_true(m3.menu.sel == 2)
  assert_eq(m3.menu.open, Some(2))
  assert_true(m3.menu.closing == Some(1))
  let (m4, _) = update(m3, Key("Escape"))
  assert_true(m4.menu.open is None)
  let (m5, _) = update(m4, Confirm)
  assert_true(m5.menu.open == Some(2))
  assert_true(WATER.length() == 1964)
}

///|
test "velvet headless keyboard without click and panel text" {
  @ui.reset_runtime()
  let s = velvet_app().mount_headless(width=1280, height=720, theme=demo_theme())
  s.tick(1300)
  assert_true(s.has_text("Open the Dashboard"))
  assert_true(s.has_text("73,797") || s.has_text("requests today"))
  // Keys arrive without clicking first (via global key_down subscription).
  assert_true(s.key("", "Down", 0))
  assert_true(s.has_text("Browse Projects"))
  assert_true(s.key("", "Return", 0))
  assert_true(s.has_text("bui-core"))
  assert_true(s.has_text("main · 2m ago"))
  // Click a command item (m3: ANALYTICS) opens its panel.
  let _ = s.click(560.0, 345.0)
  s.free()
  @kit.text_sync()
}
