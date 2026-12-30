// Whitebox tests for y2k (Orbit Messenger).

///|
fn assert_close(a : Double, b : Double, tol : Double) -> Unit raise {
  assert_true((a - b).abs() < tol)
}

///|
fn expect_input_text(
  session : @ui.Session,
  id : String,
  want : String
) -> Unit raise {
  match session.native_input_text(id) {
    Some(t) => assert_eq(t, want)
    None => assert_true(false)
  }
}

///|
test "chrome shader constant, fx params, uniforms, mood colour and fit" {
  @ui.reset_runtime()
  assert_eq(CHROME.length(), 3378)
  assert_true(CHROME.has_prefix("\nfloat hash(vec2 p)"))
  assert_true(CHROME.contains("vec4 effect(vec2 p)"))
  assert_true(CHROME.contains("float field(vec2 q, float t, float a, vec2 m)"))

  let fx = @demos.Fx::new("orbit-chrome", CHROME, 6, (200, 216, 250))
  assert_eq(fx.floats(), 6)
  assert_eq(fx.inputs(), 0)
  let fb = fx.fallback()
  assert_eq((fb.r, fb.g, fb.b), (200, 216, 250))

  let f_none = chrome_floats(
    6.0,
    0.2,
    None,
    0.0,
    0.0,
    (0.0, 0.0, 1280.0, 800.0),
  )
  assert_eq(f_none.length(), 6)
  let want_none = [6.0, 0.2, -1.0, -1.0, -1.0, -1.0]
  for i = 0; i < 6; i = i + 1 {
    assert_close(f_none[i], want_none[i], 0.000001)
  }

  // Top-down pointer uv (upstream uv_in flips to y-up then 1.0 - v back).
  let f_pt = chrome_floats(
    12.0,
    0.45,
    Some((320.0, 160.0)),
    10.0,
    11.0,
    (0.0, 0.0, 1280.0, 800.0),
  )
  let want_pt = [12.0, 0.45, 0.25, 0.2, 2.0, 1.0]
  for i = 0; i < 6; i = i + 1 {
    assert_close(f_pt[i], want_pt[i], 0.000001)
  }

  let f_off = chrome_floats(
    5.0,
    0.5,
    Some((600.0, 300.0)),
    0.0,
    4.0,
    (100.0, 50.0, 1000.0, 500.0),
  )
  assert_close(f_off[2], 0.5, 0.000001)
  assert_close(f_off[3], 0.5, 0.000001)
  assert_close(f_off[4], -1.0, 0.000001)
  assert_close(f_off[5], 1.0, 0.000001)

  // mood_color iridescent formula reference values (checked in Python).
  assert_eq(mood_rgb(0.0), (6, 220, 151))
  assert_eq(mood_rgb(0.3), (159, 220, 4))
  assert_eq(mood_rgb(0.5), (249, 104, 35))
  assert_eq(mood_rgb(1.0), (53, 73, 254))

  let (s0, ox0, oy0) = fit_metrics(1280.0, 800.0)
  assert_close(s0, 1.0, 0.000001)
  assert_close(ox0, 0.0, 0.000001)
  assert_close(oy0, 0.0, 0.000001)
  let (s1, ox1, oy1) = fit_metrics(1280.0, 1000.0)
  assert_close(s1, 1.0, 0.000001)
  assert_close(ox1, 0.0, 0.000001)
  assert_close(oy1, 100.0, 0.000001)

  // Pure pointer update / mouse-leave state transitions.
  let m0 = initial_model()
  let (m1, _) = update(m0, MouseMoved(320.0, 160.0))
  assert_eq(m1.pointer, Some((320.0, 160.0)))
  let (m2, _) = update(m1, MouseLeft)
  assert_true(m2.pointer is None)
  @kit.text_sync()
}

///|
test "pure orbit state machine: seed, send, buzz, replies, unread, dial" {
  @ui.reset_runtime()
  let m0 = initial_model()
  assert_eq(m0.sel, 0)
  assert_eq(m0.msg_n, 6)
  assert_eq(m0.unread, [0, 2, 0, 1, 0, 0])
  assert_eq(m0.chats[0].length(), 3)
  assert_eq(m0.chats[1].length(), 2)
  assert_eq(m0.chats[3].length(), 1)

  let (m_sent, ok) = send_draft({ ..m0, draft: "  hello orbit  " }, 2.0)
  assert_true(ok)
  assert_eq(m_sent.draft, "")
  assert_eq(m_sent.bursts, 1)
  assert_eq(m_sent.chats[0].length(), 4)
  assert_eq(m_sent.chats[0][3].text, "hello orbit")
  assert_true(m_sent.chats[0][3].from_me)
  assert_eq(m_sent.typing, Some((0, 2.0)))

  let (m_noop, ok2) = send_draft({ ..m_sent, draft: "   " }, 3.0)
  assert_true(!ok2)
  assert_eq(m_noop.msg_n, m_sent.msg_n)

  // Not yet past TYPING (1.3s): still typing, no reply.
  let m_early = tick_orbit(m_sent, 3.29)
  assert_eq(m_early.chats[0].length(), 4)
  assert_eq(m_early.typing, Some((0, 2.0)))
  // Past TYPING: canned reply #0 appended, said advances, typing cleared.
  let m_rep = tick_orbit(m_early, 3.31)
  assert_eq(m_rep.chats[0].length(), 5)
  assert_eq(m_rep.chats[0][4].text, "omg yes!!! ✦")
  assert_true(!m_rep.chats[0][4].from_me)
  assert_eq(m_rep.said[0], 1)
  assert_true(m_rep.typing is None)

  let m_bz = buzz_now(m_rep, 4.0)
  assert_eq(m_bz.buzzes, 1)
  assert_eq(m_bz.bursts, m_sent.bursts + 1)
  assert_eq(m_bz.buzzed_at, 4.0)
  assert_eq(m_bz.chats[0][m_bz.chats[0].length() - 1].text, "✦ BUZZ! ✦")

  // Reply to another buddy (or while not selected) increments unread.
  let m_pick = pick_buddy(m_bz, 1)
  assert_eq(m_pick.sel, 1)
  assert_true(m_pick.tab == Tab::Chat)
  assert_eq(m_pick.unread[1], 0)
  let m_away = set_tab(m_pick, Tab::Files)
  let m_inc = push_chat(m_away, 1, false, false, "ping while files")
  assert_eq(m_inc.unread[1], 1)

  // Log caps at 7 entries like upstream push.
  let mut m_cap = m0
  for i = 0; i < 10; i = i + 1 {
    m_cap = push_chat(m_cap, 0, true, false, "line " + i.to_string())
  }
  assert_eq(m_cap.chats[0].length(), 7)
  assert_eq(m_cap.chats[0][0].text, "line 3")

  // Dial relative drag travel=520 and wheel delta/40 (upstream draggable).
  let d0 = @demos.Dial::new(0.3)
  let d1 = d0.press_at(100.0, 10.0, @demos.DialAxis::Right).drag_to(
    320.0,
    10.0,
    @demos.DialAxis::Right,
    520.0,
  )
  assert_true(d1.dragging())
  assert_close(d1.value, 0.3 + 220.0 / 520.0, 0.000001)
  let d2 = d1.wheel_step(8.0)
  assert_close(d2.value, d1.value + 0.2, 0.000001)
  let d3 = d1.release_drag()
  assert_true(!d3.dragging())
  assert_close(d3.wheel_step(200.0).value, 1.0, 0.000001)
  @kit.text_sync()
}

///|
test "headless chat typing, Enter send, reply, buzz, send orb and pointer" {
  @ui.reset_runtime()
  let fx = @demos.Fx::new("orbit-chrome", CHROME, 6, (200, 216, 250))
  let app = y2k_app(fx)
  let session = app.mount_headless(width=1280, height=800, theme=demo_theme())
  let s = @demos.Story::new(
    session,
    "_analysis/agent_y2k/wb_chat",
    1280,
    800,
  )

  // Initial chrome world and app chrome are present after entrance settles.
  s.tick(700)
  assert_true(session.bounds("app") is Some(_))
  assert_true(session.bounds("field0") is Some(_))
  assert_eq(session.native_input_count(), 1)
  expect_input_text(session, "field0", "")

  // Pointer hover on bubble button lifts it via hover transform transition.
  assert_true(s.hover("buzz"))
  s.tick(200)
  match session.state_flags("buzz") {
    Some(f) => assert_true(f.hover)
    None => assert_true(false)
  }
  match session.style_of("buzz") {
    Some(cs) => {
      assert_eq(cs.transform.funcs.length(), 1)
      match cs.transform.funcs[0] {
        @style.TransformFunc::TranslateY(d) =>
          match d {
            @style.Dim::Px(v) => assert_close(v, -2.0, 0.01)
            _ => assert_true(false)
          }
        _ => assert_true(false)
      }
    }
    None => assert_true(false)
  }

  // Click field, type text: native control text and Model.draft both update.
  s.tick(200)
  let _ = s.click("field0")
  match session.focused() {
    Some(id) => assert_eq(id, "field0")
    None => assert_true(false)
  }
  s.type_text("hey orbit")
  expect_input_text(session, "field0", "hey orbit")
  let _ = s.hover_at(640.0, 200.0)

  // Enter commits and sends: message bubble appears, field recreated empty.
  let _ = s.key("Return")
  assert_true(s.has_text("hey orbit"))
  expect_input_text(session, "field1", "")
  assert_true(session.native_input_text("field0") is None)

  // Buddy types three dots and answers after TYPING (1.3s).
  s.tick(1500)
  assert_true(s.has_text("omg yes!!! ✦"))

  // BUZZ! sends buzz message and starla answers after TYPING.
  assert_true(s.click("buzz"))
  assert_true(s.has_text("✦ BUZZ! ✦"))
  s.tick(1500)
  assert_true(s.has_text("brb changing my away msg"))

  // Send orb (#send) also sends typed draft (bursts = 2 -> field2 now).
  expect_input_text(session, "field2", "")
  let _ = s.click("field2")
  s.type_text("via send orb")
  expect_input_text(session, "field2", "via send orb")
  assert_true(s.click("send"))
  assert_true(s.has_text("via send orb"))

  // Moving outside the window root clears hover chain via mouseleave.
  let _ = session.mouse_move(-20.0, -20.0)

  session.free()
  @kit.text_sync()
}

///|
test "headless buddy badges, files download, status mood drag and wheel" {
  @ui.reset_runtime()
  let fx = @demos.Fx::new("orbit-chrome", CHROME, 6, (200, 216, 250))
  let app = y2k_app(fx)
  let session = app.mount_headless(width=1280, height=800, theme=demo_theme())
  let s = @demos.Story::new(
    session,
    "_analysis/agent_y2k/wb_tabs",
    1280,
    800,
  )

  s.tick(700)
  // Initial unread badges on buddy1 (2) and buddy3 (1).
  assert_true(session.bounds("badge1-2") is Some(_))
  assert_true(session.bounds("badge3-1") is Some(_))

  // Pick buddy1: unread cleared, buddy1 chat lines shown.
  assert_true(s.click("buddy1"))
  assert_true(s.has_text("u there?"))
  assert_true(session.bounds("badge1-2") is None)

  // FILES tab: grid visible, download disc 0 -> fill -> saved.
  assert_true(s.click("FILES"))
  s.tick(400)
  assert_true(s.has_text("Shared files"))
  assert_true(s.has_text("summer_mix_2000.mp3"))
  assert_true(session.bounds("file0") is Some(_))
  assert_true(session.bounds("file3") is Some(_))
  assert_true(s.click("file0"))
  s.tick(800)
  assert_true(session.bounds("prog0") is Some(_))
  assert_true(!s.has_text("✓ SAVED"))
  s.tick(1000)
  assert_true(s.has_text("✓ SAVED"))
  // Clicking a finished file does not restart download.
  assert_true(s.click("file0"))
  s.tick(50)
  assert_true(s.has_text("✓ SAVED"))

  // STATUS tab: mood fader drag and wheel update value and label, status pills.
  assert_true(s.click("STATUS"))
  s.tick(300)
  assert_true(s.has_text("orbit_me_2000"))
  assert_true(s.has_text("MOOD · DRAG OR SCROLL"))
  assert_true(s.has_text("30%"))
  let (x, y) = s.centre("mood")
  s.drag(x - 100.0, y, x + 120.0, y)
  assert_true(s.has_text("72%"))
  assert_true(s.wheel(x, y, 0.0, 8.0))
  assert_true(s.has_text("92%"))

  assert_true(s.click("state2"))
  s.tick(200)
  assert_true(s.has_text("INVISIBLE"))
  match session.style_of("state2") {
    Some(cs) => assert_true(cs.opacity > 0.99)
    None => assert_true(false)
  }
  match session.style_of("state0") {
    Some(cs) => assert_true(cs.opacity < 0.8)
    None => assert_true(false)
  }

  session.free()
  @kit.text_sync()
}
