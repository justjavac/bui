// White-box tests for bui_calendar: pure functions, Split tree / state machine,
// and headless end-to-end interactions through the real Story / Session path.

fn kb_for(key : String, ctrl : Bool, shift : Bool) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=false,
    ctrl_key=ctrl,
    shift_key=shift,
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn expect_expr(s : String, want : Double) -> Unit raise {
  match eval_expr(s) {
    Some(v) => assert_true((v - want).abs() < 0.000001)
    None => assert_true(false)
  }
}

fn block_bg_rgb(sess : @ui.Session, id : String) -> (Int, Int, Int) {
  match sess.style_of(id) {
    Some(cs) =>
      match cs.bg_paint {
        @style.Paint::Solid(c) => (c.r.to_int(), c.g.to_int(), c.b.to_int())
        _ => (-1, -1, -1)
      }
    None => (-1, -1, -1)
  }
}

test "pure civil dates fixed wall clock timezones and math expressions" {
  @ui.reset_runtime()
  assert_eq(WALL_MIN, 29691900)
  let today = WALL_MIN / DAY_MIN
  assert_eq(today, 20619)
  assert_eq(civil(today), (2026, 6, 15))
  assert_eq(weekday(today), 0) // Monday
  assert_eq(days_from_civil(2026, 6, 15), 20619)
  assert_eq(days_in_month(2026, 6), 30)
  assert_eq(days_in_month(2026, 2), 28)
  assert_eq(days_in_month(2024, 2), 29)
  assert_eq(civil(month_start(today)), (2026, 6, 1))
  assert_eq(month_start(today), 20605)
  // End-of-month clamping when adding months (Jan 31 + 1 month = Feb 28, 2026).
  let jan31 = days_from_civil(2026, 1, 31)
  assert_eq(civil(add_months(jan31, 1)), (2026, 2, 28))

  assert_eq(clock(0), "00:00")
  assert_eq(clock(570), "09:30")
  assert_eq(clock(1440 + 30), "00:30")
  assert_eq(clock(-30), "23:30")
  assert_eq(date_label(today), "Mon Jun 15")

  let m0 = init_model()
  assert_eq(m0.ui.day, today)
  assert_eq(m0.ui.today, today)
  assert_eq(m0.now_min, WALL_MIN)
  assert_eq(title_of(m0), "Jun 15–21, 2026")
  assert_eq(month_short(6), "Jun")
  assert_eq(zone_off(0), 0)
  assert_eq(zone_off(6), 540)
  assert_eq(zone_off(1), -480)

  // Math expression parser: hours/minutes expressions like 1.5*60.
  expect_expr("1.5*60", 90.0)
  expect_expr("25*60", 1500.0)
  expect_expr("(2+3)*4", 20.0)
  expect_expr("90/3 + 5*2", 40.0)
  expect_expr("-15+45", 30.0)
  expect_expr("2*pi", 2.0 * @math.PI)
  assert_true(eval_expr("1/0") is None)
  assert_true(eval_expr("abc") is None)
  assert_true(eval_expr("12+") is None)
  assert_true(eval_expr("2*3x") is None)

  // Number field apply via pure data function: 1.5*60 minutes on duration.
  let (nd, st) = apply_num_to_data(m0.data, Some(8), "edur", 90.0, 0)
  let i8 = find_event(nd, 8)
  assert_true(i8 >= 0 && nd.events[i8].dur == 90)
  assert_eq(st, "Lasts 90 min")
  // Starts (h) uses local zone offset; switch zone to Tokyo (+540 min).
  let tz_tokyo = zone_off(6)
  let ccall_idx = find_event(m0.data, 10)
  let ccall = m0.data.events[ccall_idx]
  assert_eq(clock(ccall.start), "16:00")
  assert_eq(clock(ccall.start + tz_tokyo), "01:00")
  assert_eq(div_euclid(ccall.start + tz_tokyo, DAY_MIN), today - weekday(today) + 4) // shifted to Friday JST
  assert_eq(clock(ccall.start + zone_off(1)), "08:00") // Los Angeles UTC-8
  @kit.text_sync()
}

test "pure overlap columns occurrences and undo redo stack" {
  @ui.reset_runtime()
  // Two overlapping events -> 2 columns.
  let o1 : Array[Occ] = [
    { idx: 0, start: 600, dur: 60, k: 0 },
    { idx: 1, start: 630, dur: 60, k: 0 },
  ]
  let c1 = columns(o1)
  assert_eq(c1[0], (0, 2))
  assert_eq(c1[1], (1, 2))

  // Three mutually overlapping events -> 3 columns side by side.
  let o3 : Array[Occ] = [
    { idx: 0, start: 600, dur: 120, k: 0 },
    { idx: 1, start: 610, dur: 100, k: 0 },
    { idx: 2, start: 620, dur: 80, k: 0 },
  ]
  let c3 = columns(o3)
  assert_eq(c3[0], (0, 3))
  assert_eq(c3[1], (1, 3))
  assert_eq(c3[2], (2, 3))
  // Side-by-side pixel widths in an 81.14px column are ~1/3 each.
  let w_each = 81.142857 / 3.0 - 4.0
  assert_true(w_each > 20.0 && w_each < 30.0)

  // Chained overlap: A overlaps B, B overlaps C, A disjoint from C -> same 2-wide cluster, C reuses col 0.
  let chain : Array[Occ] = [
    { idx: 0, start: 600, dur: 60, k: 0 },
    { idx: 1, start: 630, dur: 60, k: 0 },
    { idx: 2, start: 665, dur: 60, k: 0 },
  ]
  let cc = columns(chain)
  assert_eq(cc[0], (0, 2))
  assert_eq(cc[1], (1, 2))
  assert_eq(cc[2], (0, 2))

  // Disjoint events each get their own full column.
  let sep : Array[Occ] = [
    { idx: 0, start: 600, dur: 30, k: 0 },
    { idx: 1, start: 700, dur: 30, k: 0 },
  ]
  let cs = columns(sep)
  assert_eq(cs[0], (0, 1))
  assert_eq(cs[1], (0, 1))

  let today = WALL_MIN / DAY_MIN
  let d0 = seed(today)
  assert_eq(d0.events.length(), 19)
  assert_eq(d0.cals.length(), 4)
  assert_eq(d0.next_id, 20)
  let monday = today - weekday(today)
  // Weekly repeat expansion across 3 weeks: Stand-up id 1 has k=0,1,2 7 days apart.
  let wk3 = occurrences(d0, monday, monday + 21, 0, "")
  let standups : Array[Occ] = []
  for o in wk3 {
    if d0.events[o.idx].id == 1 {
      standups.push(o)
    }
  }
  assert_eq(standups.length(), 3)
  assert_eq(standups[0].k, 0)
  assert_eq(standups[1].start - standups[0].start, 7 * DAY_MIN)
  assert_eq(standups[2].k, 2)

  // Search filter is case-insensitive on title and notes.
  let farms = occurrences(d0, monday, monday + 21, 0, "FARM")
  assert_true(farms.length() >= 3)
  for f in farms {
    let e = d0.events[f.idx]
    assert_true(lower_ascii(e.title).contains("farm") || lower_ascii(e.notes).contains("farm"))
  }

  // Undo/redo pure state machine on Model.
  let m0 = init_model()
  let m1 = create_event(m0, monday * DAY_MIN + 780, 105, false)
  assert_eq(m1.data.events.length(), 20)
  assert_eq(m1.undo.length(), 1)
  assert_eq(m1.redo.length(), 0)
  assert_eq(m1.ui.status, "Event added")
  assert_eq(m1.ui.sel, Some(20))
  assert_eq(m1.ui.born, 20)
  let m2 = edit_selected(m1, "Renamed", fn(e) { { ..e, title: "Shot 14 review" } })
  assert_eq(m2.undo.length(), 2)
  let m3 = undo_op(m2)
  assert_eq(m3.ui.status, "Undo")
  let i20b = find_event(m3.data, 20)
  assert_true(i20b >= 0 && m3.data.events[i20b].title == "New event")
  assert_eq(m3.redo.length(), 1)
  let m4 = undo_op(m3)
  assert_eq(m4.data.events.length(), 19)
  assert_eq(find_event(m4.data, 20), -1)
  let m5 = redo_op(redo_op(m4))
  assert_eq(m5.data.events.length(), 20)
  let i20r = find_event(m5.data, 20)
  assert_true(i20r >= 0 && m5.data.events[i20r].title == "Shot 14 review")
  assert_eq(m5.ui.status, "Redo")
  // Fresh change after an undo clears redo (m3 is after one undo, redo=1).
  let m_after_fresh = create_event(m3, monday * DAY_MIN + 600, 30, false)
  assert_eq(m_after_fresh.redo.length(), 0)
  // Duplicate selected event adds a copy (+60 min).
  let m5s = { ..m5, ui: { ..m5.ui, sel: Some(20) } }
  let m6 = duplicate_sel(m5s)
  assert_eq(m6.data.events.length(), 21)
  // UNDO cap at 200.
  let mc0 = { ..m0, ui: { ..m0.ui, sel: Some(8) } }
  let mut mc = mc0
  for _i = 0; _i < 205; _i = _i + 1 {
    mc = duplicate_sel(mc)
  }
  assert_eq(mc.undo.length(), UNDO_LIMIT)
  @kit.text_sync()
}

test "pure Split tree area transforms region rects and text roundtrip" {
  @ui.reset_runtime()
  let m0 = init_model()
  let rects = visible_area_rects(m0.split, m0.win_w, m0.win_h, m0.maximized)
  assert_eq(rects.length(), 2)
  assert_eq(rects[0].0, 1)
  assert_eq(rects[0].1, (0.0, 0.0, 1110.0, 920.0))
  assert_eq(rects[1].0, 2)
  assert_eq(rects[1].1, (1112.0, 0.0, 388.0, 920.0))

  let regs = area_regions("Calendar", true, 1110.0, 920.0)
  assert_eq(regs.header, Some((0.0, 0.0, 1110.0, 26.0)))
  assert_eq(regs.footer, Some((0.0, 894.0, 1110.0, 26.0)))
  assert_eq(regs.toolbar, Some((0.0, 26.0, 200.0, 868.0)))
  assert_eq(regs.sidebar, Some((820.0, 26.0, 290.0, 868.0)))
  assert_eq(regs.main, (200.0, 26.0, 620.0, 868.0))
  let regs_closed = area_regions("Calendar", false, 1110.0, 920.0)
  assert_true(regs_closed.sidebar is None)
  assert_eq(regs_closed.main, (200.0, 26.0, 910.0, 868.0))
  let regs_day = area_regions("Day", true, 388.0, 920.0)
  assert_eq(regs_day.header, Some((0.0, 0.0, 388.0, 26.0)))
  assert_eq(regs_day.main, (0.0, 26.0, 388.0, 894.0))

  // Text serialization round-trip (AreaSplit::to_text format).
  let txt = split_to_text_with(m0.split, m0.areas)
  assert_eq(txt, "v0.74(\"Calendar\",\"Day\")")
  match parse_split_text(txt, 10) {
    Some((s2, pairs)) => {
      assert_eq(pairs.length(), 2)
      assert_eq(pairs[0].1, "Calendar")
      assert_eq(pairs[1].1, "Day")
      match s2 {
        Branch(V, f, _, Leaf(_), Leaf(_)) => assert_true((f - 0.74).abs() < 0.0001)
        _ => assert_true(false)
      }
    }
    None => assert_true(false)
  }
  assert_true(parse_split_text("v1.5(\"a\",\"b\")", 10) is None)
  assert_true(parse_split_text("v0.5(\"a\"", 10) is None)

  // Split -> 3 leaves, join sibling -> back to 2 leaves, swap exchanges positions.
  let m1 = do_area_action(m0, "split-v", 2)
  assert_eq(leaf_ids(m1.split), [1, 2, 3])
  assert_eq(m1.areas.length(), 3)
  let m2 = do_area_action(m1, "join", 3)
  assert_eq(leaf_ids(m2.split).length(), 2)
  assert_eq(m2.areas.length(), 2)
  let m3 = do_area_action(m2, "swap", m2.areas[0].id)
  assert_eq(leaf_ids(m3.split)[0], m2.areas[1].id)

  // Factor clamp and divider geometry.
  let sf = set_split_factor(m0.split, 1, 0.95)
  match sf {
    Branch(V, f, _, _, _) => assert_true((f - 0.85).abs() < 0.000001)
    _ => assert_true(false)
  }
  let dvs = dividers_of(m0.split, 1500.0, 920.0, None)
  assert_eq(dvs.length(), 1)
  assert_eq(dvs[0].rect.2, 6.0)

  // Maximize / sidebar toggle via global keyboard shortcuts (not editing text).
  let m_max = global_key(m0, kb_for("space", true, false))
  assert_eq(m_max.maximized, Some(m0.active_area))
  let vrects = visible_area_rects(m_max.split, m_max.win_w, m_max.win_h, m_max.maximized)
  assert_eq(vrects.length(), 1)
  assert_eq(vrects[0].1, (0.0, 0.0, 1500.0, 920.0))
  let m_unmax = global_key(m_max, kb_for("space", true, false))
  assert_true(m_unmax.maximized is None)

  let m_side = global_key(m0, kb_for("n", false, false))
  assert_true(!find_area_state(m_side.areas, m_side.active_area).side_open)

  // While editing a text field or number expression, single-letter keys never trigger shortcuts.
  let m_edit = { ..m0, focus_field: "etitle" }
  let m_after_w = global_key(m_edit, kb_for("w", false, false))
  assert_true(m_after_w.ui.view == Week)
  let m_after_n = global_key(m_edit, kb_for("n", false, false))
  assert_true(find_area_state(m_after_n.areas, m_edit.active_area).side_open)
  @kit.text_sync()
}

test "headless storyboard drags create move resize math scrub undo and shortcuts" {
  @ui.reset_runtime()
  let app = calendar_app()
  let session = app.mount_headless(width=1500, height=920, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_bui_calendar/wb_sb", 1500, 920)

  assert_true(s.has_text("Stand-up"))
  let today = WALL_MIN / DAY_MIN
  let app_days = today - weekday(today)

  // Wheel scroll direction: positive dy scrolls down into the working day (6:00+ visible).
  let (bx0, by0, _, _) = s.bounds("wbody")
  let _ = s.wheel(bx0 + 300.0, by0 + 200.0, 0.0, 400.0)
  let col_thu = s.bounds("wcol" + (app_days + 3).to_string())
  // Week body top is 100; scrolled by max offset 262 -> grid 00:00 top at -162.
  assert_true((col_thu.1 - (100.0 - 262.0)).abs() < 0.5)

  // Drag on empty Thursday time using exact upstream storyboard formula.
  let x = col_thu.0 + col_thu.2 / 2.0
  let y0 = col_thu.1 + 13.0 * HOUR_H + 4.0
  s.drag(x, y0, x, y0 + 1.5 * HOUR_H)
  assert_true(s.has_text("Event added"))
  assert_true(s.has_text("New event"))
  let ev20 = s.bounds("wev20_0")
  assert_true((ev20.1 - (col_thu.1 + 13.0 * HOUR_H)).abs() < 1.0)
  // Day editor area synced to selected day (Thursday) and shows the new event too.
  let dev20 = s.bounds("dev20_0")
  assert_true(dev20.2 > 100.0)
  assert_true(s.has_text("Thu Jun 18"))

  // Rename in sidebar through native <input> editing + Ctrl+A + Return.
  let _ = s.click("etitle")
  s.tick(100)
  let _ = s.ctrl("a", false)
  s.type_text("Shot 14 review")
  let _ = s.key("Return")
  assert_eq(session.native_input_text("etitle"), Some("Shot 14 review"))
  assert_true(s.has_text("Renamed"))
  assert_true(s.has_text("Shot 14 review"))

  // While title field is focused, "m" shortcut is shielded; after Return it switches to Month.
  let _ = s.click("etitle")
  let _ = s.key("m")
  assert_true(session.bounds("md" + app_days.to_string()) is None)
  let _ = s.key("Return")
  let _ = s.key("m")
  assert_true(session.bounds("md" + app_days.to_string()) is Some(_))
  let _ = s.key("w")
  assert_true(session.bounds("wcol" + (app_days + 3).to_string()) is Some(_))

  // Move Climbing (id 11 occurrence k=0) from Tuesday to Wednesday +1h.
  let (ex0, ey0, ew, _) = s.bounds("wev11_0")
  let ex = ex0 + ew / 2.0
  let ey = ey0 + 10.0
  s.drag(ex, ey, ex + col_thu.2, ey + HOUR_H)
  assert_true(s.has_text("Moved to Wed Jun 17 19:30"))
  let wed_col = s.bounds("wcol" + (app_days + 2).to_string())
  let ev11_moved = s.bounds("wev11_0")
  assert_true(ev11_moved.0 >= wed_col.0 && ev11_moved.0 < wed_col.0 + wed_col.2)

  // Undo restores Tuesday position, redo moves it back to Wednesday.
  let _ = s.ctrl("z", false)
  assert_true(s.has_text("Undo"))
  let ev11_undo = s.bounds("wev11_0")
  assert_true((ev11_undo.0 - ex0).abs() < 1.5)
  let _ = s.ctrl("y", false)
  assert_true(s.has_text("Redo"))
  let ev11_redo = s.bounds("wev11_0")
  assert_true((ev11_redo.0 - ev11_moved.0).abs() < 1.0)

  // Resize Lunch with Ada (id 8) by bottom grip using storyboard formula -> 120 min.
  let (gx0, gy0, gw, gh) = s.bounds("wgrip8_0")
  let gx = gx0 + gw / 2.0
  let gy = gy0 + gh / 2.0
  s.drag(gx, gy, gx, gy + HOUR_H)
  assert_true(s.has_text("Now 120 min"))
  let ev8_r = s.bounds("wev8_0")
  assert_true((ev8_r.3 - (120.0 / 60.0 * HOUR_H)).abs() < 1.0)

  // NumberField math expression input "1.5*60" via real keyboard events -> 90 min.
  let _ = s.click("edur")
  s.type_text("1.5*60")
  let _ = s.key("Return")
  assert_true(s.has_text("Lasts 90 min"))
  let ev8_math = s.bounds("wev8_0")
  assert_true((ev8_math.3 - (90.0 / 60.0 * HOUR_H)).abs() < 1.0)

  // NumberField scrub on Starts (h): drag right +50px -> 13:30, one Ctrl+Z restores.
  let top_before_scrub = s.bounds("wev8_0").1
  let (nx, ny, nw, nh) = s.bounds("estart")
  s.drag(nx + nw / 2.0, ny + nh / 2.0, nx + nw / 2.0 + 50.0, ny + nh / 2.0)
  assert_true(s.has_text("Starts 13:30"))
  let top_after_scrub = s.bounds("wev8_0").1
  assert_true((top_after_scrub - (top_before_scrub + HOUR_H)).abs() < 1.0)
  let _ = s.ctrl("z", false)
  let top_undo_scrub = s.bounds("wev8_0").1
  assert_true((top_undo_scrub - top_before_scrub).abs() < 1.0)

  // Delete key removes selected event; Ctrl+D duplicates with +60 minute start.
  let _ = s.key("Delete")
  assert_true(s.has_text("Deleted"))
  assert_true(session.bounds("wev8_0") is None)
  // Select Client call (id 10) by clicking its block in Thursday column.
  let _ = s.click("wev10_0")
  let top10 = s.bounds("wev10_0").1
  let _ = s.ctrl("d", false)
  assert_true(s.has_text("Duplicated"))
  let dup = s.bounds("wev21_0")
  assert_true((dup.1 - (top10 + HOUR_H)).abs() < 1.5)

  session.free()
  @kit.text_sync()
}

test "headless month chip drag double-click agenda search personal hide tz color undo" {
  @ui.reset_runtime()
  let app = calendar_app()
  let session = app.mount_headless(width=1500, height=920, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_bui_calendar/wb_sb", 1500, 920)
  let today = WALL_MIN / DAY_MIN
  let app_days = today - weekday(today)

  // Month view and chip drag to next Monday.
  let _ = s.key("m")
  assert_true(s.has_text("June 2026"))
  let chip = s.bounds("mchip18_0")
  let to = s.bounds("md" + (app_days + 7).to_string())
  s.drag(
    chip.0 + 10.0,
    chip.1 + 6.0,
    to.0 + to.2 / 2.0,
    to.1 + to.3 / 2.0,
  )
  assert_true(s.has_text("Moved to Mon Jun 22"))
  let moved_chip = s.bounds("mchip18_0")
  let target_md = s.bounds("md" + (app_days + 7).to_string())
  assert_true(moved_chip.0 >= target_md.0 && moved_chip.0 < target_md.0 + target_md.2)
  assert_true(moved_chip.1 >= target_md.1 && moved_chip.1 < target_md.1 + target_md.3)

  // Double-click a day cell to add a new event at 09:00 on that day.
  let target_day = app_days + 10
  assert_true(s.dblclick("md" + target_day.to_string()))
  assert_true(s.has_text("Event added"))
  let new_chip = s.bounds("mchip20_0")
  let day_md = s.bounds("md" + target_day.to_string())
  assert_true(new_chip.0 >= day_md.0 && new_chip.0 < day_md.0 + day_md.2)
  assert_true(new_chip.1 >= day_md.1 && new_chip.1 < day_md.1 + day_md.3)

  // Agenda view + live search filter (only Farm rows rendered inside agenda).
  // Reset selected day to today so the 3-week agenda window starts Mon Jun 15.
  let _ = s.key("t")
  let _ = s.key("a")
  assert_true(session.bounds("agenda") is Some(_))
  let _ = s.click("search")
  s.tick(100)
  s.type_text("farm")
  assert_true(session.bounds("ag9_0") is Some(_))
  assert_true(session.bounds("ag14_0") is Some(_))
  assert_true(session.bounds("ag17_0") is Some(_))
  assert_true(session.bounds("ag1_0") is None)
  assert_true(session.bounds("ag13_0") is None)

  // Search with no matches shows empty hint.
  let _ = s.click("search")
  let _ = s.ctrl("a", false)
  s.type_text("zzznothing")
  assert_true(s.has_text("Nothing matches the search"))

  // Clear search with Ctrl+A / BackSpace / Return: BackSpace must NOT delete events.
  let _ = s.click("search")
  let _ = s.ctrl("a", false)
  let _ = s.key("BackSpace")
  let _ = s.key("Return")
  assert_true(s.has_text("Showing everything"))
  assert_true(s.has_text("Farm: trailer"))

  // Back to current week (T = today); Day editor on Monday also has no Personal events.
  let _ = s.key("w")
  let _ = s.key("t")
  assert_true(s.has_text("Lunch with Ada"))
  assert_true(s.has_text("Climbing"))
  assert_true(s.has_text("Market"))

  // Hide Personal calendar -> its event blocks and titles vanish from DOM.
  let _ = s.click("cal1")
  assert_true(s.has_text("Personal hidden"))
  assert_true(!s.has_text("Lunch with Ada"))
  assert_true(!s.has_text("Climbing"))
  assert_true(!s.has_text("Market"))
  assert_true(session.bounds("wev8_0") is None)

  // Undo restores the hidden calendar and all its events.
  let _ = s.ctrl("z", false)
  assert_true(s.has_text("Lunch with Ada"))
  assert_true(s.has_text("Climbing"))
  assert_true(session.bounds("wev8_0") is Some(_))

  // Timezone dropdown -> Tokyo (UTC+9): Now shifts 09:00 -> 18:00, status and gutter label update.
  let _ = s.click("tz")
  assert_true(session.bounds("tzopt6") is Some(_))
  let _ = s.click("tzopt6")
  assert_true(s.has_text("Now 18:00"))
  assert_true(s.has_text("Times in Tokyo (UTC+9)"))
  assert_true(s.has_text("Tokyo"))
  // Back to UTC.
  let _ = s.click("tz")
  let _ = s.click("tzopt0")
  assert_true(s.has_text("Now 09:00"))

  // Color swatch popover recolors all Work events immediately, undo restores.
  let work_before = block_bg_rgb(session, "wev1_0")
  assert_eq(work_before, (71, 114, 179))
  let _ = s.click("calcol0")
  assert_true(session.bounds("cpal-0-3") is Some(_))
  let _ = s.click("cpal-0-3") // preset 3 = green 0x5aa85a
  let c1 = block_bg_rgb(session, "wev1_0")
  let c2 = block_bg_rgb(session, "wev6_0")
  assert_eq(c1, (90, 168, 90))
  assert_eq(c2, (90, 168, 90))
  let _ = s.ctrl("z", false)
  let c_undo = block_bg_rgb(session, "wev1_0")
  assert_eq(c_undo, work_before)

  session.free()
  @kit.text_sync()
}
