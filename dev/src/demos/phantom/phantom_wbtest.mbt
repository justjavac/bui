// White-box tests for the Phantom menu demo.

///|
fn phantom_rgb_at(s : @ui.Session, x : Int, y : Int) -> (Int, Int, Int) {
  let px = s.pixels().unwrap()
  let o = (y * 1280 + x) * 4
  (px[o + 2].to_int(), px[o + 1].to_int(), px[o].to_int())
}

///|
fn close_to(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.001
}

///|
test "phantom SCENE shader and ransom hash and letter specs" {
  assert_true(SCENE.length() == 3017)
  assert_true(SCENE.has_prefix("\nfloat hash(vec2 p)"))
  assert_true(SCENE.contains("vec4 effect(vec2 p)"))
  assert_true(SCENE.has_suffix("    return vec4(col, 1.0);\n}\n"))

  // Reference values computed in Python with Rust u32 wrapping_mul semantics.
  assert_eq(ransom_hash(0U, 0U), 0U)
  assert_eq(ransom_hash(1U, 1U), 3879208680U)
  assert_eq(ransom_hash(100U, 1U), 2926283413U)
  assert_eq(ransom_hash(7U, 1U), 2659288345U)
  assert_eq(ransom_hash(0xFFFFFFFFU, 0x12345678U), 1771871487U)
  assert_eq(ransom_hash(900U, 1U), 1506752545U)
  assert_eq(ransom_hash(108U, 10U), 3616962251U)

  // Plain letter 0 of DASHBOARD (seed 100, size 100): scale 0.82, tilt +9, weight 900.
  let d0 = letter_spec('D', 0, 100U, 100.0, false)
  assert_eq(d0.font, "Times New Roman")
  assert_true(close_to(d0.font_size, 82.0))
  assert_true(close_to(d0.tilt, 9.0))
  assert_eq(d0.shown, "D")
  assert_eq(d0.cls, "g")
  assert_true(close_to(d0.weight, 900.0))

  // Letter index 2 ('S') of DASHBOARD: lowercased to "s", Arial Black, paper block.
  let s2 = letter_spec('S', 2, 100U, 100.0, false)
  assert_eq(s2.font, "Arial Black")
  assert_true(close_to(s2.font_size, 89.0))
  assert_true(close_to(s2.tilt, -3.0))
  assert_eq(s2.shown, "s")
  assert_eq(s2.cls, "paper")
  assert_true(close_to(s2.weight, 700.0))

  // Loud 5-color sequence on PROJECTS first five letters (seed 101).
  let loud_cls : Array[String] = []
  let loud_shown : Array[String] = []
  let chars = "PROJECTS".to_array()
  for k = 0; k < 5; k = k + 1 {
    let sp = letter_spec(chars[k], k, 101U, 100.0, true)
    loud_cls.push(sp.cls)
    loud_shown.push(sp.shown)
  }
  assert_eq(loud_cls, ["paper", "paper", "blood", "sky", "paper"])
  assert_eq(loud_shown, ["P", "R", "O", "J", "E"])
  let p0 = letter_spec('P', 0, 101U, 100.0, true)
  assert_eq(p0.font, "Georgia")
  assert_true(close_to(p0.font_size, 89.0))
  assert_true(close_to(p0.tilt, -2.0))

  assert_eq(at_table().length(), 9)
  assert_eq(at_table()[0], (720.0, 128.0, 40.0))
  assert_eq(at_table()[8], (650.0, 474.0, 36.0))
  assert_eq(font_families().length(), 7)

  let sf0 = scene_floats(4.0, None)
  assert_true(close_to(sf0[0], 4.0) && close_to(sf0[1], -1.0))
  let sf1 = scene_floats(4.05, Some(4.0))
  assert_true(close_to(sf1[0], 4.05) && close_to(sf1[1], 0.05))
}

///|
test "phantom MenuState and update keyboard transitions" {
  @ui.reset_runtime()
  let m0 : Model = { menu: @demos.MenuState::new(), now_s: 0.0, exit_seq: 0 }

  let (m_up, _) = update(m0, Key("Up"))
  assert_eq(m_up.menu.sel, 8)
  assert_eq(m_up.menu.hint(), "App Settings")

  let (m_wrap, _) = update(m_up, Key("Down"))
  assert_eq(m_wrap.menu.sel, 0)

  let (m1, _) = update(m_wrap, Key("Down"))
  assert_eq(m1.menu.sel, 1)
  assert_eq(m1.menu.picks, 3)
  assert_true(m1.menu.open is None)
  assert_eq(m1.menu.hint(), "Browse Projects")

  let (m2, _) = update(m1, Key("Return"))
  assert_eq(m2.menu.open, Some(1))
  assert_eq(m2.menu.confirms, 1)
  assert_true(m2.menu.confirmed is Some(_))

  // Arrow down while a panel is open moves both selection and open panel and starts exit of old.
  let (m3, _) = update(m2, Key("Down"))
  assert_eq(m3.menu.sel, 2)
  assert_eq(m3.menu.open, Some(2))
  assert_eq(m3.menu.closing, Some(1))
  assert_eq(m3.menu.confirms, 2)
  assert_eq(m3.menu.hint(), "Ship a Deploy")

  // Space confirms again even when already open on the same item.
  let (m4, _) = update(m3, Key("space"))
  assert_eq(m4.menu.open, Some(2))
  assert_eq(m4.menu.confirms, 3)

  // Escape closes and keeps selection; unhandled keys leave the model identical.
  let (m5, _) = update(m4, Key("Escape"))
  assert_true(m5.menu.open is None)
  assert_eq(m5.menu.closing, Some(2))
  assert_eq(m5.menu.hint(), "Ship a Deploy")
  let (m5_same, _) = update(m5, Key("x"))
  assert_true(m5_same == m5)

  // Reopen via " " then close via C / c.
  let (m6, _) = update(m5, Key(" "))
  assert_eq(m6.menu.open, Some(2))
  let (m7, _) = update(m6, Key("C"))
  assert_true(m7.menu.open is None)
  let (m8, _) = update(m6, Key("c"))
  assert_true(m7 == m8)

  // Direct Msg variants used by pointer and buttons.
  let (c1, _) = update(m0, Select(5))
  assert_eq(c1.menu.sel, 5)
  let (c2, _) = update(c1, Confirm)
  assert_eq(c2.menu.open, Some(5))
  let (c3, _) = update(c2, Close)
  assert_true(c3.menu.open is None)
}

///|
test "phantom headless render keyboard hover click close and pixels" {
  @ui.reset_runtime()
  let s = phantom_app().mount_headless(width=1280, height=720, theme=demo_theme())
  s.tick(1200)

  // Static labels, cards, hint and keys are present.
  assert_true(s.has_text("Open the Dashboard"))
  assert_true(s.has_text("Acme Cloud"))
  assert_true(s.has_text("select a command"))
  assert_true(s.has_text("Close"))
  assert_true(s.has_text("Confirm"))

  // Every menu item's untransformed layout box sits with right edge at AT[i].0 and top at AT[i].1.
  for i = 0; i < 9; i = i + 1 {
    let (right_x, y, _) = at_table()[i]
    let b = s.bounds("m" + i.to_string()).unwrap()
    assert_true(b.2 > 60.0 && b.3 > 20.0)
    assert_true((b.0 + b.2 - right_x).abs() < 0.5)
    assert_true((b.1 - y).abs() < 0.5)
  }

  // Bottom-right Close sits to the left of Confirm.
  let cb = s.bounds("close").unwrap()
  let kb = s.bounds("confirm").unwrap()
  assert_true(cb.0 < kb.0)
  assert_true(cb.1 > 600.0)

  // Red scene background is painted and hint has dark ink background + white border.
  let bg = phantom_rgb_at(s, 5, 5)
  assert_true(bg.0 > 120 && bg.1 < 70 && bg.2 < 80)
  let hb = s.bounds("hint0").unwrap()
  let hp = phantom_rgb_at(s, (hb.0 + 4.0).to_int(), (hb.1 + hb.3 / 2.0).to_int())
  assert_true(hp.0 < 30 && hp.1 < 30 && hp.2 < 30)

  // Keys work without any click first (global on_key_down subscription).
  assert_true(s.key("", "Down", 0))
  assert_true(s.has_text("Browse Projects"))
  assert_true(!s.has_text("Open the Dashboard"))
  assert_true(s.bounds("hint1") is Some(_))
  assert_true(s.bounds("shard1") is Some(_))

  assert_true(s.key("", "Return", 0))
  assert_true(s.has_text("bui-core"))
  assert_true(s.has_text("main · 2m ago"))
  assert_true(s.bounds("panel1-1") is Some(_))
  s.tick(500)
  assert_true(s.style_of("panel-anim-1-1").unwrap().opacity > 0.99)

  // Arrow down while open follows selection to DEPLOY (index 2) and moves PROJECTS to closing.
  assert_true(s.key("", "Down", 0))
  assert_true(s.has_text("Ship a Deploy"))
  assert_true(s.has_text("Production"))
  assert_true(s.has_text("v2.14.0 · live"))
  assert_true(s.bounds("panel2-2") is Some(_))
  assert_true(s.bounds("panel-out-1-1") is Some(_))
  // Exit starts at opacity 1 and finishes at Forwards opacity 0 with pointer-events none.
  assert_true(s.style_of("panel-out-1-1").unwrap().opacity > 0.99)
  s.tick(350)
  let open_cs = s.style_of("panel-anim-2-2").unwrap()
  assert_true(open_cs.opacity > 0.99)
  let out_cs = s.style_of("panel-out-1-1").unwrap()
  assert_true(out_cs.opacity < 0.01)
  assert_true(!out_cs.pointer_events)

  // Click Close button closes the open panel and always replays panelout from opacity 1.
  assert_true(s.click(cb.0 + cb.2 / 2.0, cb.1 + cb.3 / 2.0))
  let exit0_cs = s.style_of("panel-out-2-2").unwrap()
  assert_true(exit0_cs.opacity > 0.99)
  s.tick(300)
  let closed_cs = s.style_of("panel-out-2-2").unwrap()
  assert_true(closed_cs.opacity < 0.01)
  assert_true(!closed_cs.pointer_events)

  // Hovering a command item selects it via on_mouseenter.
  let b7 = s.bounds("m7").unwrap()
  let _ = s.mouse_move(b7.0 + b7.2 / 2.0, b7.1 + b7.3 / 2.0)
  assert_true(s.has_text("Review Billing"))

  // Clicking m5 (INBOX) selects 5 and opens its panel.
  let b5 = s.bounds("m5").unwrap()
  assert_true(s.click(b5.0 + b5.2 / 2.0, b5.1 + b5.3 / 2.0))
  assert_true(s.has_text("Check your Inbox"))
  assert_true(s.has_text("Build failed on main"))
  assert_true(s.has_text("Invoice paid"))

  // Clicking Confirm button re-confirms selected item and bumps panel confirms key.
  assert_true(s.click(kb.0 + kb.2 / 2.0, kb.1 + kb.3 / 2.0))
  assert_true(s.bounds_by_text("Build failed on main") is Some(_))
  s.tick(400)

  // Keyboard "space" confirms after Escape close.
  assert_true(s.key("", "Escape", 0))
  assert_true(s.key("", "space", 0))
  assert_true(s.has_text("Check your Inbox"))

  s.free()
  @kit.text_sync()
  @ui.reset_runtime()
}

///|
test "phantom storyboard drives 20 frames to expected final state" {
  @ui.reset_runtime()
  let app = phantom_app()
  let session = app.mount_headless(width=1280, height=720, theme=demo_theme())
  let _ = @demos.mkdir_all("_analysis/agent_phantom/wb_sb")
  let st = @demos.Story::new(session, "_analysis/agent_phantom/wb_sb", 1280, 720)
  story(st)
  assert_eq(st.shots(), 20)
  assert_true(st.has_text("Check your Inbox"))
  assert_true(st.has_text("New sign-in"))
  assert_true(st.session().bounds("panel5-4") is Some(_))
  let out_cs = st.session().style_of("panel-out-5-3").unwrap()
  assert_true(out_cs.opacity < 0.01)
  assert_true(!out_cs.pointer_events)

  session.free()
  @kit.text_sync()
  @ui.reset_runtime()
}
