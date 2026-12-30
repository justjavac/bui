// White-box tests for the HUD Shell demo (`hud`).

fn bgra_at(session : @ui.Session, x : Int, y : Int) -> (Int, Int, Int, Int) {
  session.flush()
  match session.pixels() {
    Some(px) => {
      let o = (y * 1600 + x) * 4
      (
        px[o].to_int(),
        px[o + 1].to_int(),
        px[o + 2].to_int(),
        px[o + 3].to_int(),
      )
    }
    None => (-1, -1, -1, -1)
  }
}

fn deterministic_hud_bytes() -> Bytes {
  @ui.reset_runtime()
  let session = hud_app().mount_headless(
    width=1600,
    height=900,
    theme=demo_theme(),
  )
  let s = @demos.Story::new(session, "_analysis/agent_hud/wb_det", 1600, 900)
  s.tick(1250)
  let _ = s.key("s")
  s.tick(400)
  let _ = s.key("Down")
  let _ = s.key("Return")
  s.tick(350)
  let _ = s.context_click("slot4")
  s.tick(450)
  s.tick(260)
  let px = session.pixels().unwrap_or(b"")
  session.free()
  px
}

///|
test "pure state machine, deterministic clock, bio and uniform reference values" {
  @ui.reset_runtime()
  let session = hud_app().mount_headless(
    width=1600,
    height=900,
    theme=demo_theme(),
  )
  // Fixed base 2024-01-01 10:24:00 UTC + virtual seconds.
  assert_eq(CLOCK_BASE_EPOCH_S, 1704104640)
  assert_eq(clock_hm(0.0), (10, 24))
  assert_eq(clock_text(0.0), "10:24")
  assert_eq(clock_colon(0.25), ":")
  assert_eq(clock_colon(0.6), " ")
  assert_eq(clock_colon(1.1), ":")
  assert_eq(clock_text(0.6), "10 24")
  assert_eq(clock_hm(61.0), (10, 25))
  assert_eq(clock_text(61.0), "10:25")
  assert_eq(clock_hm(3600.0), (11, 24))

  assert_true((battery_pct(0.0) - 61.0).abs() < 0.000001)
  assert_eq(battery_text(0.0), "61")
  assert_eq(battery_text(600.0), "51")
  assert_true((battery_pct(10000.0) - 5.0).abs() < 0.000001)
  assert_true((cpu_load(0.0) - 0.34).abs() < 0.000001)
  assert_eq(cpu_lit_bars(0.0), 8)
  assert_eq(cpu_label(0.0), "CPU  34%")
  assert_true((cpu_load(1.0) - 0.5000204840109551).abs() < 0.000001)
  assert_eq(cpu_label(1.0), "CPU  50%")
  assert_eq(cpu_lit_bars(1.0), 12)
  for t = 0; t < 60; t = t + 1 {
    let c = cpu_load(t.to_double() * 0.7)
    assert_true(c >= 0.05 && c <= 0.98)
  }

  assert_eq(screen_uniforms(3.0, 0.0), [3.0, -1.0])
  let su = screen_uniforms(3.1, 3.0)
  assert_true((su[0] - 3.1).abs() < 0.000001)
  assert_true((su[1] - 0.1).abs() < 0.000001)
  assert_eq(minimap_uniforms(2.0, false), [2.0, 0.0])
  assert_eq(minimap_uniforms(2.0, true), [2.0, 1.0])
  assert_eq(choice_label(Choice::Open, false), "Launch")
  assert_eq(choice_label(Choice::Open, true), "Bring to front")
  assert_eq(choice_label(Choice::Restart, false), "Restart with a clean cache")
  assert_eq(choice_label(Choice::Quit, true), "Force quit")
  assert_eq(ascii_lower("TERMINAL"), "terminal")
  assert_eq(slot_entrance(0.0, 0.0, 0), (0.0, 18.0))
  assert_eq(slot_entrance(2.0, 0.0, 6), (1.0, 0.0))
  let (emid_op, emid_ty) = slot_entrance(0.5, 0.0, 0)
  assert_true(emid_op > 0.0 && emid_op < 1.0)
  assert_true(emid_ty > 0.0 && emid_ty < 18.0)

  // Panel semantics and Hud::key priority (lists on top first).
  let m0 = initial_model()
  assert_eq(m0.say_what, "I see what you see. No chatter.")
  let (m1, ok1) = hud_key(m0, "s", 0.1)
  assert_true(ok1)
  assert_true(m1.launcher.open is Some(0))
  assert_eq(m1.launch_sel, 0)
  let (m2, _) = hud_key(m1, "Down", 0.2)
  let (m3, _) = hud_key(m2, "Down", 0.25)
  assert_eq(m3.launch_sel, 2)
  let (m4, ok4) = hud_key(m3, "Return", 1.5)
  assert_true(ok4)
  assert_true(m4.launcher.open is None)
  assert_eq(m4.windows[2], 1)
  assert_true(m4.win.open is Some(2))
  assert_eq(m4.win.n, 1)
  assert_true((m4.torn - 1.5).abs() < 0.000001)
  assert_eq(m4.toasts.length(), 1)
  assert_eq(m4.toasts[0].head, "PROGRAM LOADED")
  assert_eq(m4.toasts[0].title, "MAIL")
  assert_eq(m4.toasts[0].sub, "NODE 551.98.20 · SLOT 03")
  assert_eq(m4.say_who, "ECHO")
  assert_eq(m4.say_what, "Three new. One of them matters.")

  // Slot press toggles minimise / restore when already focused.
  let m5 = press_slot_state(m4, 2, 1.6)
  assert_true(m5.win.open is None)
  assert_true(m5.win.closing is Some(2))
  assert_eq(m5.windows[2], 1)
  let m6 = press_slot_state(m5, 2, 1.7)
  assert_true(m6.win.open is Some(2))

  // Right-click ask on non-running AUDIO (slot 4): Launch label, New window flow.
  let m7 = open_ask_state(m6, 4)
  assert_true(m7.ask.open is Some(4))
  assert_eq(m7.ask_sel, 0)
  assert_true(m7.launcher.open is None)
  // While ask is open unhandled 's' returns false and leaves Model untouched.
  let (m7b, ok7b) = hud_key(m7, "s", 1.8)
  assert_true(!ok7b)
  assert_true(m7b == m7)
  let (m8, _) = hud_key(m7, "Down", 1.8)
  assert_eq(m8.ask_sel, 1)
  let (m9, ok9) = hud_key(m8, "Return", 2.0)
  assert_true(ok9)
  assert_true(m9.ask.open is None)
  assert_eq(m9.windows[4], 2)
  assert_true(m9.win.open is Some(4))
  assert_eq(m9.toasts.length(), 2)
  assert_eq(m9.toasts[1].head, "WINDOW OPENED")
  assert_eq(m9.toasts[1].sub, "2 WINDOWS RUNNING")
  assert_eq(ask_opt_note(m9, 0, 4), "2 OPEN")
  assert_eq(ask_opt_note(m9, 1, 4), "")

  // Cycle Tab among running programs, force quit, and Escape top-only.
  let (m10, ok10) = hud_key(m9, "Tab", 2.1)
  assert_true(ok10)
  // Running: 2 (MAIL) and 4 (AUDIO); after focused 4 next running is 2.
  assert_true(m10.win.open is Some(2))
  let m11 = quit_state(m10, 2)
  assert_eq(m11.windows[2], 0)
  assert_eq(m11.say_what, "Gone. Like it never ran.")
  // Goal N shortcut: all done falls back to toggling goal 0 off.
  let mut mg = initial_model()
  for k = 0; k < 3; k = k + 1 {
    mg = finish_goal_state(mg, k, k.to_double())
  }
  assert_eq(mg.goals, [true, true, true])
  assert_eq(goal_hint_text(mg), "All clear. Nothing left tonight.")
  assert_eq(mg.toasts.length(), 2) // max 2 toasts kept
  let (mg2, okn) = hud_key(mg, "n", 4.0)
  assert_true(okn)
  assert_eq(mg2.goals, [false, true, true])
  assert_eq(prune_toasts(mg.toasts, 10.0).length(), 0)

  // `update` wrapper stamps virtual clock and prunes expired toasts immutably.
  let _ = @ui.tick(150)
  let (mu, _) = update(m0, Key("1"))
  assert_true((mu.now_s - 0.15).abs() < 0.000001)
  assert_true(mu.win.open is Some(0))
  assert_eq(mu.windows[0], 1)
  let _ = @ui.tick(6000)
  let (mu2, _) = update(mu, Frame)
  assert_eq(mu2.toasts.length(), 0)

  session.free()
  @kit.text_sync()
}

///|
test "GLSL constants, Fx params, CPU minimap GLSL and shell bridge safety" {
  @ui.reset_runtime()
  assert_eq(SCREEN.length(), 1271)
  assert_eq(MINIMAP.length(), 2367)
  assert_true(SCREEN.has_prefix("\nfloat hash(vec2 p)"))
  assert_true(MINIMAP.has_prefix("\nfloat hash(vec2 p)"))
  assert_true(SCREEN.contains("vec4 effect(vec2 p)"))
  assert_true(MINIMAP.contains("vec4 effect(vec2 p)"))
  assert_true(SCREEN.contains("float g = U[1];"))
  assert_true(MINIMAP.contains("float secure = U[1];"))

  let sfx = screen_fx()
  let mfx = minimap_fx()
  assert_eq(sfx.floats(), 2)
  assert_eq(sfx.inputs(), 0)
  assert_eq(mfx.floats(), 2)
  assert_eq(mfx.inputs(), 0)
  assert_true(sfx.id() > 0)
  assert_true(mfx.id() > 0)
  assert_eq(sfx.fallback().r, 6)
  assert_eq(sfx.fallback().g, 6)
  assert_eq(sfx.fallback().b, 0)
  assert_eq(mfx.fallback().r, 28)
  assert_eq(mfx.fallback().g, 26)
  assert_eq(mfx.fallback().b, 0)
  sfx.free()
  mfx.free()

  // Deterministic CPU GLSL minimap fallback: exact size, opaque alpha, content.
  let b1 = minimap_cpu_rgba(44, 50, 2.0, false)
  let b2 = minimap_cpu_rgba(44, 50, 2.0, false)
  assert_eq(b1.length(), 44 * 50 * 4)
  assert_true(b1 == b2)
  let b3 = minimap_cpu_rgba(44, 50, 2.0, true)
  assert_true(b1 != b3)
  let mut all_opaque = true
  for i = 0; i < 44 * 50; i = i + 1 {
    if b1[i * 4 + 3].to_int() != 255 {
      all_opaque = false
    }
  }
  assert_true(all_opaque)
  let cache = MinimapCache::new()
  let c1 = cache.rgba(32, 32, 1.0, false)
  let c2 = cache.rgba(32, 32, 1.01, false) // same 30Hz bucket -> cache hit
  assert_true(c1 == c2)
  let c3 = cache.rgba(32, 32, 1.5, false)
  assert_true(c1 != c3)

  // OS shell bridge: feature bits, and headless opt-in gating never touches OS UI.
  let f = @ext.Shell::features()
  let raw = f.to_int()
  assert_true(((raw & 1) != 0) == f.tray())
  assert_true(((raw & 2) != 0) == f.notify())
  assert_true(((raw & 4) != 0) == f.progress())
  assert_true(((raw & 8) != 0) == f.recent())
  assert_eq(bridge_os_notify("HEAD", "Title", "Sub", false), 0)
  assert_true(!bridge_os_tray("VANTA//OS", false))
  assert_true(!bridge_os_progress(None, 0.5, false))
  assert_true(!bridge_os_progress(None, 0.5, true))

  // Mount a live headless session as well so shell feature queries coexist with UI.
  let session = hud_app().mount_headless(
    width=1600,
    height=900,
    theme=demo_theme(),
  )
  session.tick(100)
  session.free()
  @kit.text_sync()
}

///|
test "headless session click, hover, context menu, keys, toasts and shell actions" {
  @ui.reset_runtime()
  let session = hud_app().mount_headless(
    width=1600,
    height=900,
    theme=demo_theme(),
  )
  let s = @demos.Story::new(
    session,
    "_analysis/agent_hud/wb_session",
    1600,
    900,
  )
  s.tick(1300)
  assert_true(s.has_text("DESKTOP // NO WINDOW FOCUSED"))
  assert_true(s.has_text("LIMITED"))
  assert_true(s.has_text("10:24"))
  assert_true(s.has_text("I see what you see. No chatter."))

  // Start button opens launcher; hover updates prompt + selected row style; click launches.
  let _ = s.click("start")
  assert_true(s.has_text("LAUNCHER // 07 PROGRAMS"))
  assert_true(session.bounds("prog2") is Some(_))
  let _ = s.hover("prog2")
  s.tick(450)
  assert_true(s.has_text("> run mail"))
  match session.style_of("prog2") {
    Some(cs) =>
      match cs.bg_paint {
        @style.Solid(c) => assert_true(c.r == 94 && c.g == 246 && c.b == 255)
        _ => assert_true(false)
      }
    None => assert_true(false)
  }
  let _ = s.click("prog2")
  assert_true(session.bounds("prog2") is None)
  assert_true(s.has_text("MAIL // FOCUSED"))
  assert_true(s.has_text("PROGRAM LOADED"))
  assert_true(s.has_text("01 / 07"))

  // Dock hover border (hover enter over child glyph still hovers slot), leave restores.
  let _ = s.hover("slot0")
  s.tick(200)
  assert_true(s.hovered() is Some(_))
  match session.style_of("slot0") {
    Some(cs) =>
      assert_true(
        cs.border.color.r == 243 && cs.border.color.g == 230 && cs.border.color.a > 0.99 &&
        cs.color.r == 243,
      )
    None => assert_true(false)
  }
  let _ = s.hover_at(5.0, 5.0)
  s.tick(200)
  match session.style_of("slot0") {
    Some(cs) => assert_true(cs.border.color.a < 0.6)
    None => assert_true(false)
  }
  let _ = s.click("slot0")
  assert_true(session.bounds("win-x") is Some(_))
  assert_true(s.has_text("TERMINAL // FOCUSED"))
  let _ = s.click("slot0")
  assert_true(session.bounds("win-x") is None)
  s.tick(250)
  assert_true(session.bounds("win-x") is None)
  let _ = s.key("1")
  assert_true(session.bounds("win-x") is Some(_))

  // Right-click slot4 via context_click -> ask opens; hover + click menu item runs command & closes.
  let _ = s.context_click("slot4")
  assert_true(session.bounds("opt0") is Some(_))
  assert_true(s.has_text("Force quit"))
  assert_true(s.has_text("Restart with a clean cache"))
  s.tick(450)
  let _ = s.hover("opt1")
  s.tick(120)
  match session.style_of("opt1") {
    Some(cs) => assert_true(cs.color.r == 94 && cs.color.g == 246 && cs.color.b == 255)
    None => assert_true(false)
  }
  let _ = s.click("opt1")
  assert_true(session.bounds("opt0") is None)
  assert_true(s.has_text("AUDIO // FOCUSED"))
  assert_true(s.has_text("2 WINDOWS"))
  assert_true(s.has_text("2 WINDOWS RUNNING"))
  assert_true(s.has_text("WINDOW OPENED"))

  // X opens options for focused window; unhandled keys do nothing; Up wraps; Escape closes top list only.
  let _ = s.key("x")
  assert_true(session.bounds("opt0") is Some(_))
  s.tick(450)
  let _ = s.key("9")
  assert_true(session.bounds("opt0") is Some(_))
  let _ = s.key("Up")
  s.tick(120)
  match session.style_of("opt3") {
    Some(cs) => assert_true(cs.color.r == 94 && cs.color.g == 246 && cs.color.b == 255)
    None => assert_true(false)
  }
  let _ = s.key("Escape")
  assert_true(session.bounds("opt0") is None)
  assert_true(session.bounds("win-x") is Some(_))

  // context_click_at on slot2 then choose Restart via opt2 click.
  let (sx, sy) = s.centre("slot2")
  let _ = s.context_click_at(sx, sy)
  assert_true(session.bounds("opt0") is Some(_))
  s.tick(450)
  let _ = s.click("opt2")
  assert_true(session.bounds("opt0") is None)
  assert_true(s.has_text("Cache flushed. Fresh as the first boot."))

  // Clickable shortcut rows on the right (key-w signal) and W key both work once (no double keydown).
  let _ = s.click("key-w")
  assert_true(s.has_text("SECURE"))
  assert_true(s.has_text("Tunnel up. You're dark now."))
  let _ = s.key("w")
  assert_true(s.has_text("LIMITED"))

  // 'n' completes first open goal, mouse clicks goals, toasts capped at 2 and expire after 5s.
  let _ = s.key("n")
  assert_true(s.has_text("TASK COMPLETED"))
  assert_true(s.has_text("2 OBJECTIVES LEFT · NORTH HARBOR"))
  let _ = s.click("goal1")
  assert_true(s.has_text("1 OBJECTIVES LEFT · NORTH HARBOR"))
  let _ = s.click("goal2")
  assert_true(s.has_text("0 OBJECTIVES LEFT · NORTH HARBOR"))
  assert_true(s.has_text("All clear. Nothing left tonight."))
  assert_true(s.has_text("That's all of them. Go home."))
  let mut task_heads = 0
  for txt in s.texts() {
    if txt.contains("TASK COMPLETED") {
      task_heads = task_heads + 1
    }
  }
  assert_eq(task_heads, 2)
  s.tick(5200)
  assert_true(!s.has_text("TASK COMPLETED"))
  assert_true(!s.has_text("PROGRAM LOADED"))
  assert_true(!s.has_text("WINDOW OPENED"))

  // Tab cycles among running apps and second Escape closes focused window.
  let _ = s.key("Tab")
  assert_true(session.bounds("win-x") is Some(_))
  let _ = s.key("Escape")
  assert_true(session.bounds("win-x") is None)
  s.tick(250)
  assert_true(session.bounds("win-x") is None)

  session.free()
  @kit.text_sync()
}

///|
test "key BGRA pixels (A=255), minimap radar pixels and byte-identical determinism" {
  @ui.reset_runtime()
  // Two full headless story runs from reset clock must produce byte-identical pixels.
  let run_a = deterministic_hud_bytes()
  let run_b = deterministic_hud_bytes()
  assert_eq(run_a.length(), 1600 * 900 * 4)
  assert_true(run_a == run_b)
  @kit.text_sync()

  let session = hud_app().mount_headless(
    width=1600,
    height=900,
    theme=demo_theme(),
  )
  let s = @demos.Story::new(session, "_analysis/agent_hud/wb_px", 1600, 900)
  // screen Fx software fallback RGB (6,6,0) -> BGRA (0,6,6,255), exact A=255.
  assert_eq(bgra_at(session, 20, 20), (0, 6, 6, 255))

  // Minimap CPU GLSL fallback draws real radar structure (many yellow/cyan features, not flat 28,26,0).
  s.tick(1300)
  session.flush()
  let px = session.pixels().unwrap_or(b"")
  let mut yellowish = 0
  let mut dark_px = 0
  for y = 95; y < 260; y = y + 2 {
    for x = 1360; x < 1530; x = x + 2 {
      let o = (y * 1600 + x) * 4
      let g = px[o + 1].to_int()
      let r = px[o + 2].to_int()
      if r > 70 && g > 60 {
        yellowish = yellowish + 1
      }
      if r < 30 && g < 30 {
        dark_px = dark_px + 1
      }
    }
  }
  assert_true(yellowish > 60)
  assert_true(dark_px > 60)

  // Launch MAIL via slot2 -> yellow window title bar pixel (left of win-x, right of title text).
  let _ = s.click("slot2")
  s.tick(600)
  match session.bounds("win-x") {
    Some((wx, wy, _ww, wh)) => {
      let tx = (wx - 25.0).to_int()
      let ty = (wy + wh / 2.0).to_int()
      assert_eq(bgra_at(session, tx, ty), (0, 230, 243, 255))
    }
    None => assert_true(false)
  }

  // Right-click slot4 -> choice list borders: opt0 selected cyan, opt2 blue, opt3 warn yellow.
  let _ = s.context_click("slot4")
  s.tick(450)
  match session.bounds("opt0") {
    Some((ox, oy, _w, oh)) =>
      assert_eq(
        bgra_at(session, ox.to_int() + 2, (oy + oh / 2.0).to_int()),
        (255, 246, 94, 255),
      )
    None => assert_true(false)
  }
  match session.bounds("opt2") {
    Some((ox, oy, _w, oh)) =>
      assert_eq(
        bgra_at(session, ox.to_int() + 2, (oy + oh / 2.0).to_int()),
        (255, 140, 63, 255),
      )
    None => assert_true(false)
  }
  match session.bounds("opt3") {
    Some((ox, oy, _w, oh)) =>
      assert_eq(
        bgra_at(session, ox.to_int() + 2, (oy + oh / 2.0).to_int()),
        (0, 230, 243, 255),
      )
    None => assert_true(false)
  }

  // Click opt0 ("Launch" on AUDIO) executes command, launches AUDIO and closes menu.
  let _ = s.click("opt0")
  assert_true(session.bounds("opt0") is None)
  assert_true(s.has_text("AUDIO // FOCUSED"))

  // Reopen via context_click and close via 'x' key (upstream top-list shortcut).
  let _ = s.context_click("slot3")
  assert_true(session.bounds("opt0") is Some(_))
  s.tick(450)
  let _ = s.key("x")
  assert_true(session.bounds("opt0") is None)

  session.free()
  @kit.text_sync()
}

