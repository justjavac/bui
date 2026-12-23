// White-box tests: pure math/alarm/timer/pomodoro/split logic plus real headless
// TEA interaction (native input islands, WidgetDraw buttons, scrubs, popups).

fn test_key(key : String, code : String, mods : Int) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=code,
    alt_key=(mods & 4) != 0,
    ctrl_key=(mods & 2) != 0,
    shift_key=(mods & 1) != 0,
    meta_key=(mods & 8) != 0,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn near(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() < eps
}

test "math expression parser evaluates math and rejects bad input" {
  assert_eq(eval_expr("2*60+30"), Some(150.0))
  assert_eq(eval_expr("25*60"), Some(1500.0))
  assert_eq(eval_expr("(2+3)*4"), Some(20.0))
  assert_eq(eval_expr("2+3*4"), Some(14.0))
  assert_eq(eval_expr("2^3^2"), Some(512.0))
  assert_eq(eval_expr("2^-2"), Some(0.25))
  assert_eq(eval_expr("-2*3+10"), Some(4.0))
  assert_eq(eval_expr(".5*60"), Some(30.0))
  assert_eq(eval_expr("  90 / 3 + 0.5  "), Some(30.5))
  assert_eq(eval_expr("1e3"), Some(1000.0))
  match eval_expr("2*pi") {
    Some(v) => assert_true(near(v, 6.283185307179586, 0.000001))
    None => fail("2*pi should parse")
  }
  let bad = ["", "   ", "2*", "1/0", "1/(2-2)", "2+", "(1+2", "1+2)", "abc", "2 3", "1e", "3..5", "()", "-", "0.5/0.0"]
  for s in bad {
    assert_true(eval_expr(s) is None)
  }
  assert_eq(eval_expr("86400*2"), Some(172800.0))
}

test "alarm ring snooze dismiss dedupe and timer finish pure logic" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_eq(m0.base, 1795683520.0)
  let (sec0, day0) = local_time(m0.base, 0.0, m0.set.home)
  assert_eq(sec0, 9.0 * 3600.0 + 58.0 * 60.0 + 40.0)
  assert_eq(weekday(day0), 3) // Thursday 2026-11-26, Mon=0

  // Construct an alarm due one minute after base local time (09:59 home UTC+1).
  let a : Alarm = {
    id: 40,
    label: "Standup test",
    hour: 9,
    minute: 59,
    days: [false, false, false, true, false, false, false], // Thu only
    on: true,
    rang: -1,
    snooze_until: None,
  }
  let m_base = { ..m0, alarms: [a], ringing: None, chime_count: 0 }
  let m_before = advance_time({ ..m_base, now_s: 10.0 }, 10.0)
  assert_true(m_before.ringing is None)
  let m_ring = advance_time(m_before, 61.0)
  assert_true(m_ring.ringing == Some({ id: 40, since: 61.0 }))
  assert_eq(m_ring.alarms[0].rang, day0)
  assert_eq(m_ring.chime_count, 1)

  // Snooze 9 minutes: clears ringing, sets snooze_until; rings again after 540s.
  let m_snz = snooze_alarm(m_ring, 40)
  assert_true(m_snz.ringing is None)
  assert_eq(m_snz.alarms[0].snooze_until, Some(m_ring.base + 61.0 + 540.0))
  let m_notyet = advance_time(m_snz, 61.0 + 539.0)
  assert_true(m_notyet.ringing is None)
  let m_again = advance_time(m_notyet, 61.0 + 540.5)
  assert_true(m_again.ringing is Some(_))

  // Escape dismisses ringing via key handler when no text field focused.
  let m_esc = handle_key(m_again, test_key("Escape", "Escape", 0))
  assert_true(m_esc.ringing is None)

  // Dismiss within same minute never re-rings that minute (rang == day).
  let m_dismiss = { ..m_again, ringing: None }
  assert_true(m_dismiss.ringing is None)
  let m_later = advance_time(m_dismiss, 62.0)
  assert_true(m_later.ringing is None)
  // Turning alarm off prevents future ringing; next_alarm skips off alarms.
  let m_off = { ..m_dismiss, alarms: [{ ..m_dismiss.alarms[0], rang: -1, on: false }] }
  assert_true(next_alarm(m_off, 62.0) is None)
  // Editing hour/minute resets rang so it can ring again.
  let m_reedit = apply_num(m_off, NAlarmHour(40), 10.0)
  assert_eq(m_reedit.alarms[0].rang, -1)
  assert_eq(m_reedit.alarms[0].hour, 10)

  // Timer countdown math, completion, Again restart and Clear Done.
  let mt = { ..init_model(), form_secs: 60.0, form_label: "Tea", now_s: 5.0 }
  let mt1 = add_timer(mt)
  assert_eq(mt1.timers.length(), 1)
  assert_eq(mt1.timers[0].total, 60.0)
  assert_eq(timer_left(mt1.timers[0], 5.0), 60.0)
  assert_eq(timer_left(mt1.timers[0], 35.5), 29.5)
  assert_eq(clock_left(timer_left(mt1.timers[0], 35.5)), "0:30") // ceil
  let mt2 = advance_time(mt1, 70.0)
  assert_true(mt2.timers[0].done)
  assert_eq(timer_left(mt2.timers[0], 70.0), 0.0)
  assert_eq(mt2.last_done, "Tea done")
  let mt3 = toggle_timer(mt2, mt2.timers[0].id) // Again
  assert_true(!mt3.timers[0].done)
  assert_eq(timer_left(mt3.timers[0], mt3.now_s), 60.0)
}

test "stopwatch laps best worst csv and pomodoro cycle state machine" {
  @ui.reset_runtime()
  let m0 = { ..init_model(), now_s: 100.0 }
  let m1 = sw_toggle(m0)
  assert_true(m1.sw.since is Some(_))
  assert_true(near(sw_run(m1.sw, 103.5), 3.5, 0.0001))
  let m2 = sw_lap({ ..m1, now_s: 103.5 })
  assert_eq(m2.sw.laps.length(), 1)
  assert_true(sw_run(m2.sw, 104.0) > 3.5) // still running after lap
  let m3 = sw_lap({ ..m2, now_s: 106.0 })
  let m4 = sw_lap({ ..m3, now_s: 111.0 })
  let (b, w) = lap_best_worst(m4.sw.laps)
  assert_eq(b, 1) // 2.5s lap is best
  assert_eq(w, 2) // 5.0s lap is worst
  assert_eq(csv_text(m4.sw), "lap,time,total\n1,3.50,3.50\n2,2.50,6.00\n3,5.00,11.00")
  let m5 = sw_toggle({ ..m4, now_s: 112.0 })
  assert_true(m5.sw.since is None)
  let m6 = sw_lap({ ..m5, now_s: 120.0 })
  assert_eq(m6.sw.laps.length(), 3) // no lap while stopped
  assert_true(near(sw_run(m6.sw, 500.0), 12.0, 0.0001))
  let m7 = sw_reset(m6)
  assert_eq(m7.sw.laps.length(), 0)
  assert_true(near(sw_run(m7.sw, 500.0), 0.0, 0.0001))

  // Pomodoro: work -> short break -> work, focused seconds accumulate on finish.
  let p0 = { ..init_model(), now_s: 10.0 }
  let p1 = pomo_toggle(p0)
  assert_true(p1.pomo.since is Some(_))
  let p2 = advance_time(p1, 10.0 + 1499.0)
  assert_true(p2.pomo.phase == Work)
  let p3 = advance_time(p2, 10.0 + 1500.0)
  assert_true(p3.pomo.phase == Short)
  assert_eq(p3.pomo.done_cycles, 1)
  assert_eq(p3.pomo.focused, 1500.0)
  assert_eq(p3.pomo.since, Some(1510.0)) // auto-start next phase
  let p4 = advance_time(p3, 1510.0 + 300.0)
  assert_true(p4.pomo.phase == Work)
  assert_eq(p4.pomo.done_cycles, 1)
  assert_eq(p4.pomo.focused, 1500.0) // breaks do not add focused work

  // Long break after `cycles` completed work periods; manual skip pauses.
  let p_cyc = { ..p4, now_s: 2000.0, pomo: { ..p4.pomo, phase: Work, done_cycles: 3, since: Some(499.0), before: 0.0 } }
  let p_long = advance_time(p_cyc, 2000.0)
  assert_true(p_long.pomo.phase == Long)
  assert_eq(p_long.pomo.done_cycles, 4)
  let p_skip = pomo_next(p_long, false)
  assert_true(p_skip.pomo.phase == Work)
  assert_true(p_skip.pomo.since is None) // skip does not auto-start

  // Key handling: 'p' and 't' work outside text fields, quiet inside text fields.
  let k_p = handle_key({ ..init_model(), focus_input: "" }, test_key("p", "p", 0))
  assert_true(k_p.pomo.since is Some(_))
  let k_p2 = handle_key({ ..k_p, now_s: 25.0 }, test_key("p", "p", 0))
  assert_true(k_p2.pomo.since is None) // P pauses again
  let k_r = handle_key({ ..m6, focus_input: "" }, test_key("r", "r", 0))
  assert_eq(k_r.sw.laps.length(), 0) // R resets stopwatch via key handler
  let k_p_typing = handle_key({ ..init_model(), focus_input: "tm0-label" }, test_key("p", "p", 0))
  assert_true(k_p_typing.pomo.since is None)
  assert_eq(handle_key(k_p_typing, test_key("t", "t", 0)).timers.length(), 0)
}

test "split tree factors serialization workspace persistence and hotkeys" {
  @ui.reset_runtime()
  let s0 = workspace_tree(0)
  let txt = split_to_text(s0)
  assert_eq(txt, "v0.6(1,h0.52(2,3))")
  assert_true(split_from_text(txt) == Some(s0))
  let s_complex = split_v(0.3333333333333333, split_h(0.618034, Leaf(5), Leaf(6)), Leaf(7))
  assert_true(split_from_text(split_to_text(s_complex)) == Some(s_complex))
  assert_true(split_from_text("v1.5(1,2)") is None)
  assert_true(split_from_text("v0.5(1,2") is None)
  assert_true(split_from_text("x0.5(1,2)") is None)
  assert_true(split_from_text("v0.5(1,2)extra") is None)
  assert_true(split_from_text("0") is None)

  let sr = screen_rect()
  let rects = area_rects_of(s0, sr)
  assert_eq(rects.length(), 3)
  let r1 = rects[0].1
  let r2 = rects[1].1
  let r3 = rects[2].1
  assert_true(near(r1.w, 768.0, 0.01) && near(r1.h, 748.0, 0.01))
  assert_true(near(r2.x, 770.0, 0.01) && near(r2.w, 510.0, 0.01))
  assert_true(near(r2.h, 388.0, 0.01) && near(r3.y, 390.0, 0.01) && near(r3.h, 358.0, 0.01))
  assert_eq(leaf_ids(s0), [1, 2, 3])

  // Factor set clamped and reflected in area widths.
  let s_f = split_set_factor(s0, "", 0.75)
  let rf = area_rects_of(s_f, sr)[0].1
  assert_true(near(rf.w, 960.0, 0.01))
  let s_clamped = split_set_factor(s0, "", 0.01)
  match s_clamped {
    Branch(_, f, _, _) => assert_true(near(f, 0.15, 0.0001))
    Leaf(_) => fail("expected branch")
  }

  // Region rects: header 26 non-overlap, sidebar right non-overlap, focus hides all.
  let rr_al = region_rects(r1, "Alarms", false, false)
  assert_true(rr_al.show_header && rr_al.show_sidebar)
  assert_true(near(rr_al.header.h, 26.0, 0.01) && near(rr_al.sidebar.w, 250.0, 0.01))
  assert_true(near(rr_al.main.y, 26.0, 0.01) && near(rr_al.main.w, r1.w - 250.0, 0.01))
  let rr_hid = region_rects(r1, "Alarms", true, false)
  assert_true(!rr_hid.show_sidebar && near(rr_hid.main.w, r1.w, 0.01))
  let rr_foc = region_rects(r1, "Pomodoro", false, true)
  assert_true(!rr_foc.show_header && !rr_foc.show_sidebar)
  assert_true(rr_foc.main == r1)

  // Workspace save/restore round-trip via layout string + per-area settings.
  let w0 = init_model()
  let w1 = switch_workspace(w0, 1)
  assert_eq(w1.ws, 1)
  assert_eq(area_editor(w1.areas, 1), "World Clock")
  let w1_custom = do_toggle_sidebar(do_split_area(do_set_editor(w1, 1, "Pomodoro"), 1, false), 2)
  let tree_custom = w1_custom.tree
  let w_back0 = switch_workspace(w1_custom, 0)
  assert_eq(w_back0.ws, 0)
  assert_eq(area_editor(w_back0.areas, 1), "Timers")
  let w_restored = switch_workspace(w_back0, 1)
  assert_eq(w_restored.ws, 1)
  assert_true(w_restored.tree == tree_custom)
  assert_eq(area_editor(w_restored.areas, 1), "Pomodoro")
  assert_eq(area_sidebar_hidden(w_restored.areas, 2), true) // sidebar on area 2 was toggled off
  assert_true(w_restored.areas == w1_custom.areas)

  // Split/join/swap pure transforms on Model.
  let m_sp = do_split_area(w0, 1, true)
  assert_eq(leaf_ids(m_sp.tree).length(), 4)
  let m_jn = do_join_area(m_sp, fresh_area_id(w0.areas))
  assert_eq(leaf_ids(m_jn.tree), [1, 2, 3])
  let m_sw = do_swap_area(w0, 1)
  assert_eq(leaf_ids(m_sw.tree), [2, 1, 3])
  assert_eq(area_editor(m_sw.areas, first_leaf_of(m_sw.tree)), "Stopwatch")

  // Ctrl+PageUp / Ctrl+PageDown workspace keys and N sidebar hotkey gating.
  let k_next = handle_key(w0, test_key("PageDown", "PageDown", 2))
  assert_eq(k_next.ws, 1)
  let k_prev = handle_key(w0, test_key("PageUp", "PageUp", 2))
  assert_eq(k_prev.ws, 3)
  let m_al_ws = switch_workspace(w0, 1)
  let hov_al = { ..m_al_ws, hover_area: 2, focus_input: "" } // Alarms area
  let n1 = handle_key(hov_al, test_key("n", "n", 0))
  assert_eq(area_sidebar_hidden(n1.areas, 2), true)
  let n_typing = handle_key({ ..n1, focus_input: "al0-label" }, test_key("n", "n", 0))
  assert_eq(area_sidebar_hidden(n_typing.areas, 2), true) // still hidden, N ignored while typing
}

fn first_leaf_of(s : Split) -> Int {
  match s {
    Leaf(id) => id
    Branch(_, _, a, _) => first_leaf_of(a)
  }
}

fn sample_rgb(sess : @ui.Session, x : Double, y : Double) -> (Int, Int, Int) {
  let px = sess.pixels().unwrap_or(b"")
  let xi = x.to_int().clamp(min=0, max=1279)
  let yi = y.to_int().clamp(min=0, max=799)
  let o = (yi * 1280 + xi) * 4
  (px[o + 2].to_int(), px[o + 1].to_int(), px[o].to_int())
}

test "headless end-to-end real clicks keys scrubs native inputs popups and pixels" {
  @ui.reset_runtime()
  let app = bui_timer_app()
  let sess = app.mount_headless(width=1280, height=800, theme=demo_theme())
  let s = @demos.Story::new(sess, "_analysis/agent_bui_timer/wb_sb", 1280, 800)

  // -- NumberField scrub then click-to-edit math expression --------------------
  assert_true(s.has_text("5:00"))
  s.drag_id("tm0-secs", 60.0, 0.0, steps=4)
  assert_true(s.has_text("5:10")) // 300 + 60px/6px = 310s
  let _ = s.click("tm0-secs") // click without drag opens math draft
  for i = 0; i < 3; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text("2*60+30")
  let _ = s.key("Return")
  assert_true(s.has_text("2:30")) // 150s

  // -- Native <input> label edit, typing 't' must not add timers ---------------
  let _ = s.click("tm0-label")
  let _ = s.key("End")
  for i = 0; i < 3; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  assert_eq(sess.native_input_text("tm0-label"), Some(""))
  s.type_text("Pasta")
  assert_eq(sess.native_input_text("tm0-label"), Some("Pasta"))
  assert_true(s.has_text("0 running, 0 in all")) // 't' in Pasta did not call add_timer
  let _ = s.key("l") // 'l' while editing must not lap stopwatch
  assert_true(sess.bounds("sw0-lap0") is None)
  let _ = s.key("Return")
  let _ = s.click("tm0-add") // adds 150s Pasta timer
  assert_true(s.has_text("1 running, 1 in all"))
  assert_true(s.has_text("Pasta"))
  s.tick(151000)
  assert_true(s.has_text("Done"))
  assert_true(s.has_text("Pasta done")) // most-recently-done shown in status

  // -- Stopwatch Space / L / R keys, N sidebar and CSV textarea ----------------
  let _ = s.hover("sw0-go")
  let _ = s.key("space")
  s.tick(2000)
  let _ = s.key("l")
  s.tick(3000)
  let _ = s.key("l")
  assert_true(sess.bounds("sw0-lap0") is Some(_))
  assert_true(sess.bounds("sw0-lap1") is Some(_))
  let _ = s.key("space") // stop
  assert_true(sess.bounds("sw0-csv") is None) // Stopwatch sidebar hidden by default
  let _ = s.key("n") // N over Stopwatch shows its sidebar
  assert_true(sess.bounds("sw0-csv") is Some(_))
  let csv = sess.native_input_text("sw0-csv").unwrap_or("")
  assert_true(csv.has_prefix("lap,time,total\n1,") && csv.contains("\n2,"))
  let _ = s.key("n")
  assert_true(sess.bounds("sw0-csv") is None)

  // -- Pomodoro focus hides header/regions; Esc leaves; Ctrl+Space maximizes ---
  let po_area_id = 3
  let _ = s.click("po0-go")
  let _ = s.click("po0-focus")
  assert_true(sess.bounds("tm0-add") is None)
  assert_true(sess.bounds("am-" + po_area_id.to_string()) is None) // header hidden in focus
  let _ = s.key("Escape")
  assert_true(sess.bounds("tm0-add") is Some(_))
  assert_true(sess.bounds("am-" + po_area_id.to_string()) is Some(_))
  let _ = s.ctrl("space", false) // maximize area under pointer (Pomodoro)
  assert_true(sess.bounds("tm0-add") is None)
  assert_true(sess.bounds("am-" + po_area_id.to_string()) is Some(_)) // header kept in maximize
  let _ = s.ctrl("space", false)
  assert_true(sess.bounds("tm0-add") is Some(_))

  // -- Area header menu: split vertical then join back -------------------------
  let _ = s.click("am-1")
  assert_true(sess.bounds("area-splitv-1") is Some(_))
  let _ = s.click("area-splitv-1")
  assert_true(sess.bounds("tm1-add") is Some(_)) // second Timers instance n=1
  assert_true(sess.bounds("area-splitv-1") is None) // menu closed after action
  let _ = s.click("am-4")
  assert_true(sess.bounds("area-join-4") is Some(_))
  let _ = s.click("area-join-4")
  assert_true(sess.bounds("tm1-add") is None)
  assert_true(sess.bounds("tm0-add") is Some(_))

  // -- Workspaces, World Clock select + dropdown add, alarm rename/ring/snooze -
  let _ = s.click("ws1")
  assert_true(sess.bounds("wc0-add") is Some(_))
  assert_true(sess.bounds("al0-add") is Some(_))
  assert_true(sess.bounds("tm0-add") is None)
  let _ = s.click("wc0-city2") // New York id=2
  assert_eq(sess.native_input_text("wc0-name"), Some("New York"))
  let (wbx, _, _, _) = s.bounds("wc0-add")
  let _ = s.click("wc0-add")
  let (opt0x, _, _, _) = s.bounds("wc0-add-opt-0")
  assert_true((opt0x - wbx - 5.0).abs() < 4.0) // popup item aligned under trigger
  let _ = s.click("wc0-add-opt-18") // PLACES[18] = Singapore
  assert_eq(sess.native_input_text("wc0-name"), Some("Singapore"))
  assert_true(sess.bounds("wc0-add-opt-18") is None) // popup closed after pick

  let t_add = @demos.now()
  let _ = s.click("al0-add")
  let (sec_add, _) = local_time(BASE_TIME, t_add, 1.0)
  let due_min = ((sec_add / 60.0).to_int() + 1) % 1440
  let due_s = (due_min * 60).to_double()
  let _ = s.click("al0-label")
  s.type_text(" run")
  assert_eq(sess.native_input_text("al0-label"), Some("Alarm 4 run"))
  assert_true(sess.bounds("al0-label") is Some(_)) // 'n' typed did not hide sidebar
  let _ = s.key("n") // explicit N while input focused: still must not toggle sidebar
  assert_true(sess.bounds("al0-label") is Some(_))
  let _ = s.key("Return")
  // Click top bar empty clock area to blur text input, then N toggles sidebar normally.
  let _ = s.click_at(1000.0, 15.0)
  let _ = s.key("n")
  assert_true(sess.bounds("al0-label") is None)
  let _ = s.key("n")
  assert_true(sess.bounds("al0-label") is Some(_))

  // Advance into the new alarm's due minute using one single big tick.
  assert_eq(@demos.now(), t_add) // clicks/keys do not advance virtual clock
  let mut delta = due_s - sec_add
  if delta <= 0.0 {
    delta = delta + 86400.0
  }
  s.tick(((delta + 1.0) * 1000.0).to_int())
  assert_true(sess.bounds("ring") is Some(_))
  assert_true(s.has_text("Alarm 4 run"))
  let _ = s.click("snooze")
  assert_true(sess.bounds("ring") is None)
  s.tick(541000)
  assert_true(sess.bounds("ring") is Some(_))
  let _ = s.click("dismiss")
  assert_true(sess.bounds("ring") is None)

  // -- Settings accent pixels (preview + native WidgetDraw slider fill) --------
  let _ = s.click("ws3")
  assert_true(sess.bounds("se0-orange") is Some(_))
  let (px, py, pw, ph) = s.bounds("se0-preview")
  let (r0, _, b0) = sample_rgb(sess, px + pw / 2.0, py + ph / 2.0)
  assert_true(b0 > r0 + 50) // default blue
  let (vx, vy, vw, vh) = s.bounds("se0-vol")
  let (vr0, _, vb0) = sample_rgb(sess, vx + vw * 0.08, vy + vh / 2.0)
  assert_true(vb0 > vr0 + 40) // native slider fill initially blue
  let _ = s.click("se0-orange")
  let (r1, _, b1) = sample_rgb(sess, px + pw / 2.0, py + ph / 2.0)
  assert_true(r1 > 200 && b1 < 50) // orange preview
  let (vr1, _, vb1) = sample_rgb(sess, vx + vw * 0.08, vy + vh / 2.0)
  assert_true(vr1 > 180 && vb1 < 80) // native WIDGET_SLIDER fill also turned orange!

  // ColorSwatch picker popup -> preset swatch -> green, then back to blue.
  let _ = s.click("se0-accent")
  assert_true(sess.bounds("se0-swpick-2") is Some(_))
  let _ = s.click("se0-swpick-2")
  assert_true(sess.bounds("se0-swpick-2") is None)
  let (rg, gg, _) = sample_rgb(sess, px + pw / 2.0, py + ph / 2.0)
  assert_true(gg > 140 && gg > rg + 40) // green accent
  let _ = s.click("se0-blue")
  let (rb, _, bb) = sample_rgb(sess, px + pw / 2.0, py + ph / 2.0)
  assert_true(bb > rb + 50)

  // Ctrl+PageDown / Ctrl+PageUp workspace switching through real key subscriptions.
  let _ = s.ctrl("PageDown", false)
  assert_true(sess.bounds("tm0-add") is Some(_)) // ws3 -> ws0
  let _ = s.ctrl("PageUp", false)
  assert_true(sess.bounds("se0-orange") is Some(_)) // ws0 -> ws3
  let _ = s.click("ws0")

  // Draggable divider changes area widths live (one drag).
  let (sx0, _, _, _) = s.bounds("sw0-dial")
  let (dx, dy, dw, _) = s.bounds("div-root")
  s.drag(dx + dw / 2.0, dy + 200.0, dx + dw / 2.0 + 100.0, dy + 200.0, steps=6)
  let (sx1, _, _, _) = s.bounds("sw0-dial")
  assert_true((sx1 - sx0 - 100.0).abs() < 4.0)

  sess.free()
  @kit.text_sync()
  apply_theme_accent(DEFAULT_ACCENT)
  @ui.reset_runtime()
}
