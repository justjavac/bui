// White-box tests for the clock demo.

///|
fn pixel_r(session : @ui.Session, x : Int, y : Int) -> Int {
  session.flush()
  match session.pixels() {
    Some(px) => {
      let o = (y * 1240 + x) * 4
      px[o + 2].to_int()
    }
    None => -1
  }
}

///|
test "stopwatch formatting and pure clock helpers" {
  assert_eq(stopwatch(0.0), "00:00.00")
  assert_eq(stopwatch(65.25), "01:05.25")
  assert_eq(stopwatch(3700.0), "1:01:40")
  assert_eq(stopwatch(59.5), "00:59.50")

  let m = initial_model()
  assert_true((day_seconds(m) - 36610.0).abs() < 0.000001)
  assert_eq(next_alarm(m.alarms, day_seconds(m)), Some(1130))
  assert_eq(next_alarm_text(m.alarms, day_seconds(m)), "Next alarm in 18h 50m")
  let all_off = m.alarms.map(fn(a) { { ..a, on: false } })
  assert_eq(next_alarm(all_off, day_seconds(m)), None)
  assert_eq(next_alarm_text(all_off, day_seconds(m)), "No alarms set")

  let w : Watch = { since: Some(10.0), banked: 2.5, laps: [] }
  assert_true((watch_elapsed(w, 14.0) - 6.5).abs() < 0.000001)

  assert_true((step_timer_value(25.0 / 60.0, 1.0) - 26.0 / 60.0).abs() < 0.000001)
  assert_eq(step_timer_value(0.0, -1.0), 0.0)
  assert_eq(step_timer_value(1.0, 5.0), 1.0)
  assert_true((timer_turned_value(20.5 / 60.0) - 0.35).abs() < 0.000001)
}

///|
test "update state machine immutability and timer countdown" {
  @ui.reset_runtime()
  let m0 = initial_model()
  let (m1, _) = update(m0, ToggleTab(0, TabTimer))
  assert_true(m1.tabs[0] == TabTimer)
  assert_true(m1.tabs[1] == TabWatch)
  assert_true(m0.tabs[0] == TabClock)

  let (m2, _) = update(m1, ToggleAlarm(1))
  assert_true(m2.alarms[1].on)
  assert_true(!m0.alarms[1].on)

  let (md, _) = update(m0, ToggleTheme(true))
  assert_true(md.dark)
  let _ = @ui.tick(100)
  let (md1, _) = update(md, Frame)
  assert_true(md1.theme_mix > 0.4)
  assert_true(md1.theme_mix < 1.0)

  let m_one_min : Model = { ..m0, timer: @demos.Dial::new(1.0 / 60.0) }
  let (mrun, _) = update(m_one_min, RunTimer)
  assert_true(mrun.ends is Some(_))
  let _ = @ui.tick(10000)
  let (mrun2, _) = update(mrun, Frame)
  assert_true(mrun2.ends is Some(_))
  assert_true(mrun2.timer.value < 1.0 / 60.0)
  assert_true(mrun2.timer.value > 0.0)
  let _ = @ui.tick(60000)
  let (mend, _) = update(mrun2, Frame)
  assert_true(mend.ends is None)
  assert_eq(mend.timer.value, 0.0)
  assert_eq(mend.rang, 1)
  let (mzero, _) = update(mend, RunTimer)
  assert_true(mzero.ends is None)

  let (mw, _) = update(m0, ToggleWatch)
  assert_true(mw.watch.since is Some(_))
  let (mw2, _) = update(mw, LapOrReset)
  assert_eq(mw2.watch.laps.length(), 1)
  let (mw3, _) = update(mw2, ToggleWatch)
  assert_true(mw3.watch.since is None)
  let (mw4, _) = update(mw3, LapOrReset)
  assert_eq(mw4.watch.laps.length(), 0)
  assert_eq(mw4.watch.banked, 0.0)
  @ui.reset_runtime()
}

///|
test "clock headless watch alarms and global keyboard" {
  @ui.reset_runtime()
  let session = clock_app().mount_headless(width=1240, height=860, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_clock/wb_watch", 1240, 860)
  s.tick(1000)
  assert_true(s.has_text("Clock"))
  assert_true(s.has_text("Soft Light Style"))
  assert_true(s.has_text("Night Knob Style"))
  assert_true(s.has_text("Run club"))
  assert_true(s.has_text("Wake up"))
  assert_true(s.has_text("Next alarm in 18h 50m"))
  assert_true(s.has_text("Stopwatch"))
  assert_true(s.has_text("00:00.00"))
  assert_true(s.has_text("ready"))
  assert_true(session.bounds("knob0") is None)

  assert_true(s.key("space"))
  assert_true(s.has_text("running"))
  s.tick(1200)
  assert_true(!s.has_text("00:00.00"))
  assert_true(s.has_text("running"))
  assert_true(s.key("space"))
  assert_true(s.has_text("paused"))
  assert_true(s.has_text("Start"))

  assert_true(s.click("lap1"))
  assert_true(s.has_text("00:00.00"))
  assert_true(s.has_text("ready"))

  assert_true(s.click("start1"))
  assert_true(s.has_text("Stop"))
  s.tick(800)
  assert_true(s.click("lap1"))
  assert_true(s.has_text("1 laps"))

  assert_true(s.click("tab0-1"))
  s.tick(900)
  assert_true(s.has_text("Alarms"))
  assert_true(s.has_text("2 of 4 on"))
  assert_true(s.has_text("Stand-up"))
  assert_true(s.has_text("Wind down"))
  assert_true(s.has_text("5:00"))
  assert_true(session.bounds("tog0-1") is Some(_))
  assert_true(s.click("tog0-1"))
  assert_true(s.has_text("3 of 4 on"))

  session.free()
  @kit.text_sync()
}

///|
test "clock headless timer knob wheel drag ring and theme" {
  @ui.reset_runtime()
  let session = clock_app().mount_headless(width=1240, height=860, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_clock/wb_timer", 1240, 860)
  s.tick(1000)

  assert_true(s.click("tab0-3"))
  s.tick(400)
  assert_true(s.has_text("Timer"))
  assert_true(s.has_text("Night knob · one hour dial"))
  assert_true(s.has_text("25:00"))
  assert_true(s.has_text("drag the knob · scroll to fine-tune"))
  assert_true(session.bounds("knob0") is Some(_))
  assert_true(session.bounds("knob1") is None)

  let (kx, ky) = s.centre("knob0")
  assert_true(s.wheel(kx, ky, 0.0, -3.0))
  assert_true(!s.has_text("25:00"))
  assert_true(s.has_text("21:00"))

  s.drag_id("knob0", 0.0, -60.0)
  assert_true(s.has_text("33:00"))
  s.tick(300)
  match session.style_of("knob0") {
    Some(cs) => assert_true(cs.transform.funcs.length() == 0)
    None => fail("knob0 must stay mounted after drag")
  }
  assert_true(s.click("minus0"))
  assert_true(s.has_text("32:00"))
  assert_true(s.click("plus0"))
  assert_true(s.has_text("33:00"))

  for _i = 0; _i < 32; _i = _i + 1 {
    assert_true(s.click("minus0"))
  }
  assert_true(s.has_text("01:00"))
  assert_true(s.click("power0"))
  assert_true(s.has_text("counting down · drag to pause"))
  s.tick(60500)
  assert_true(s.has_text("00:00"))
  assert_true(session.bounds("ring1") is Some(_))
  s.tick(3000)
  match session.style_of("ring1") {
    Some(cs) => assert_true(cs.opacity < 0.001)
    None => fail("ring1 should stay mounted after its pulse")
  }

  let settle_theme = fn() {
    for _i = 0; _i < 12; _i = _i + 1 {
      s.tick(100)
    }
  }
  let r_light = pixel_r(session, 10, 10)
  assert_true(r_light > 200)
  assert_true(s.click("gear0"))
  settle_theme()
  let r_dark = pixel_r(session, 10, 10)
  assert_true(r_dark < 80)

  assert_true(s.click("light"))
  settle_theme()
  assert_true(pixel_r(session, 10, 10) > 200)

  assert_true(s.key("t"))
  settle_theme()
  assert_true(pixel_r(session, 10, 10) < 80)
  assert_true(s.key("T"))
  settle_theme()
  assert_true(pixel_r(session, 10, 10) > 200)

  session.free()
  @kit.text_sync()
}
