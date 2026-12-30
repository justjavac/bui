// White-box tests for Dayline pure state machine, key routing and headless UI.

fn mk_key(key : String, ctrl? : Bool) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=false,
    ctrl_key=ctrl.unwrap_or(false),
    shift_key=false,
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn type_via_keys(m : Model, s : String) -> Model {
  let mut cur = m
  for c in s {
    cur = handle_key(cur, mk_key(c.to_string()), 1.0)
  }
  cur
}

fn near(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.0001
}

fn count_exact(s : @ui.Session, needle : String) -> Int {
  let mut n = 0
  for t in s.texts() {
    if t == needle {
      n = n + 1
    }
  }
  n
}

test "tasks pure toggle, immediate count drop, fold settle, undo born and gone quirk" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_true(m0.tasks.length() == 8)
  assert_true(m0.sel == Some(3) && m0.nav == 4 && m0.open)
  assert_true(m0.streak == 5 && m0.reps == 12)
  assert_true(group_count(m0, 0) == 2)
  assert_true(group_count(m0, 1) == 3 && group_count(m0, 2) == 3)
  let ids0 = visible_ids(m0)
  assert_true(ids0.length() == 8 && ids0[0] == 1 && ids0[7] == 8)

  let m1 = toggle_task(m0, 2, 1.0)
  assert_true(group_count(m1, 0) == 1)
  assert_true(group_count(m0, 0) == 2)
  assert_true(m0.tasks[1].done is None)
  assert_true(m1.tasks[1].done == Some(1.0))
  assert_true(visible_ids(m1).contains(2))
  assert_true(m1.toast == Some((2, 1.0)) && m1.toasts == 1)
  assert_true(m1.sel == Some(3))

  let m2 = settle_model(m1, 2.05)
  assert_true(m2.tasks[1].gone)
  assert_true(!visible_ids(m2).contains(2))
  assert_true(m2.tasks.length() == 8)
  assert_true(m2.toast is Some(_))
  assert_true(settle_model(m2, 6.0).toast is None)

  // Upstream toggle does not clear `gone` (only undo resets it and bumps born).
  let m3 = toggle_task(m2, 2, 2.1)
  assert_true(m3.tasks[1].done is None && m3.tasks[1].gone)
  assert_true(!visible_ids(m3).contains(2))
  assert_true(group_count(m3, 0) == 2 && m3.toast is None)

  // Unchecking inside the 1s fold window keeps the row on the sheet.
  let m4 = toggle_task(m1, 2, 1.3)
  assert_true(m4.tasks[1].done is None && !m4.tasks[1].gone)
  assert_true(settle_model(m4, 3.0).tasks[1].gone == false)
  assert_true(visible_ids(m4).contains(2))

  let md = toggle_task(m0, 3, 10.0)
  assert_true(md.streak == 6 && md.reps == 13)
  assert_true(near(md.ring_to, 0.13) && near(ring_value_at(md, 10.0), 0.12))
  assert_true(near(ring_value_at(md, 11.0), 0.13))
  assert_true(ring_animating(md, 10.3) && !ring_animating(md, 10.8))
  let mid = ring_value_at(md, 10.175)
  assert_true(mid > 0.125 && mid < 0.13)

  let md2 = toggle_task(md, 3, 10.175)
  assert_true(near(md2.ring_from, mid) && near(md2.ring_to, 0.12))
  assert_true(md2.streak == 5 && md2.reps == 12 && md2.toast is None)
  assert_true(near(md.ring_from, 0.12))

  let mu = undo_task(md, 10.5)
  assert_true(mu.tasks[2].done is None && !mu.tasks[2].gone && mu.tasks[2].born == 1)
  assert_true(mu.streak == 5 && mu.reps == 12 && mu.toast is None)
  assert_true(md.tasks[2].born == 0 && m0.streak == 5)
  assert_true(undo_task(m0, 1.0) == m0)
}

test "tasks key routing and edit_text drafts with focus gating and submit semantics" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_true(handle_key(m0, mk_key("Up"), 0.0).sel == Some(2))
  assert_true(handle_key(m0, mk_key("Down"), 0.0).sel == Some(4))
  assert_true(step_selection({ ..m0, sel: Some(1) }, false).sel == Some(8))
  assert_true(step_selection({ ..m0, sel: Some(99) }, true).sel == Some(1))
  assert_true(step_selection({ ..m0, sel: Some(99) }, false).sel == Some(8))
  let nomatch = { ..m0, query: "zzz-no-match", sel: Some(99) }
  assert_true(step_selection(nomatch, true).sel == Some(99))

  let sp = handle_key(m0, mk_key("space"), 5.0)
  assert_true(find_task(sp.tasks, 3).unwrap().done == Some(5.0) && sp.streak == 6)
  assert_true(sp.sel == Some(3))

  let mc = { ..m0, open: false, sel: Some(2) }
  assert_true(handle_key(mc, mk_key("Return"), 0.0).open)
  assert_true(handle_key(mc, mk_key("KP_Enter"), 0.0).open)
  assert_true(!handle_key({ ..m0, sel: None }, mk_key("Return"), 0.0).open)
  assert_true(!handle_key({ ..m0, query: "re" }, mk_key("Escape"), 0.0).open)
  assert_true(handle_key({ ..m0, query: "re" }, mk_key("Escape"), 0.0).query == "re")

  assert_true(handle_key(m0, mk_key("k", ctrl=true), 0.0).field == Field::FieldSearch)
  assert_true(handle_key(m0, mk_key("K", ctrl=true), 0.0).field == Field::FieldSearch)
  assert_true(handle_key(m0, mk_key("k"), 0.0).field == Field::FieldNone)

  let ms0 = handle_key(m0, mk_key("k", ctrl=true), 0.0)
  let ms1 = type_via_keys(ms0, "Re")
  assert_true(ms1.query == "Re" && ms1.field == Field::FieldSearch)
  assert_true(matches_query(ms1, find_task(ms1.tasks, 1).unwrap()))
  assert_true(!matches_query(ms1, find_task(ms1.tasks, 8).unwrap()))
  assert_true(handle_key(ms1, mk_key("b", ctrl=true), 0.0).query == "Re")
  let ms2 = handle_key(ms1, mk_key("BackSpace"), 0.0)
  assert_true(ms2.query == "R")

  let esc1 = handle_key(ms2, mk_key("Escape"), 0.0)
  assert_true(esc1.field == Field::FieldNone && esc1.query == "R" && esc1.open)
  let esc2 = handle_key(esc1, mk_key("Escape"), 0.0)
  assert_true(esc2.open == false && esc2.query == "R")

  let ms_sub = handle_key(ms1, mk_key("Return"), 0.0)
  assert_true(ms_sub.field == Field::FieldNone && ms_sub.query == "Re")

  let mn0 = { ..m0, field: Field::FieldNote, note: "", sel: Some(4) }
  let empty_ret = handle_key(mn0, mk_key("Return"), 0.0)
  assert_true(empty_ret.field == Field::FieldNote && empty_ret.note == "")
  assert_true(find_task(empty_ret.tasks, 4).unwrap().subs.length() == 2)

  let ws_ret = handle_key({ ..mn0, note: "  " }, mk_key("Return"), 0.0)
  assert_true(ws_ret.note == "  " && ws_ret.field == Field::FieldNote)

  let typed = type_via_keys(mn0, "Call you")
  assert_true(typed.note == "Call you")
  assert_true(handle_key(typed, mk_key("BackSpace"), 0.0).note == "Call yo")
  let t2 = type_via_keys(handle_key(typed, mk_key("BackSpace"), 0.0), "u")
  let sub1 = handle_key(t2, mk_key("Return"), 0.0)
  let t4subs = find_task(sub1.tasks, 4).unwrap().subs
  assert_true(t4subs.length() == 3 && t4subs[2] == ("Call you", false))
  assert_true(sub1.note == "" && sub1.field == Field::FieldNote)

  let cont = type_via_keys(sub1, "Next")
  assert_true(cont.note == "Next" && cont.field == Field::FieldNote)
  let left = handle_key(cont, mk_key("Escape"), 0.0)
  assert_true(left.field == Field::FieldNone && left.note == "Next" && left.open)
  let (reopen_note, _) = update(left, Msg::FocusNote)
  assert_true(reopen_note.field == Field::FieldNote && reopen_note.note == "Next")

  let sb = StringBuilder()
  for _i = 0; _i < 200; _i = _i + 1 {
    sb.write_char('a')
  }
  let s200 = sb.to_string()
  let cap_m = handle_key({ ..mn0, note: s200 }, mk_key("a"), 0.0)
  assert_true(cap_m.note.length() == 200 && cap_m.field == Field::FieldNote)
  assert_true(handle_key(cap_m, mk_key("BackSpace"), 0.0).note.length() == 199)

  let no_sel = handle_key({ ..mn0, note: "orphan", sel: None }, mk_key("Return"), 0.0)
  assert_true(no_sel.note == "" && no_sel.tasks == m0.tasks)
}

test "tasks pure compose, nav groups, fold count and visibility rules" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_true(nav_groups(0) == [0, 1])
  assert_true(nav_groups(1) == [2])
  assert_true(nav_groups(4) == [0, 1, 2])
  assert_true(nav_groups(2).is_empty() && nav_groups(3).is_empty() && nav_groups(5).is_empty())

  assert_true(select_nav(m0, 4) == m0)
  let today = select_nav(m0, 0)
  assert_true(today.nav == 0 && today.navs == 1)
  let tids = visible_ids(today)
  assert_true(tids == [1, 2, 3, 4, 5])

  let folded = toggle_group(today, 0)
  assert_true(folded.shut[0] && !today.shut[0])
  assert_true(visible_ids(folded) == [3, 4, 5])
  assert_true(group_count(folded, 0) == 2)
  assert_true(!toggle_group(folded, 0).shut[0])

  let mq = { ..m0, query: "re" }
  assert_true(matches_query(mq, find_task(mq.tasks, 1).unwrap()))
  assert_true(matches_query(mq, find_task(mq.tasks, 4).unwrap()))
  assert_true(matches_query(mq, find_task(mq.tasks, 5).unwrap()))
  assert_true(!matches_query(mq, find_task(mq.tasks, 3).unwrap()))
  assert_true(group_count(mq, 2) == 0 && group_rows(mq, 2).is_empty())

  let up_shut = { ..m0, shut: [true, false, false], open: false, nav: 1 }
  let c = compose_task(up_shut)
  assert_true(c.nav == 4 && c.navs == up_shut.navs + 1)
  assert_true(!c.shut[0] && c.sel == Some(9) && c.open && c.next_id == 10)
  assert_true(c.tasks.length() == 9)
  assert_true(c.tasks[0].id == 9 && c.tasks[0].title == "New task" && c.tasks[0].group == 0)
  assert_true(up_shut.tasks.length() == 8 && up_shut.shut[0])

  let c2 = compose_task(m0)
  assert_true(c2.nav == 4 && c2.navs == 0 && c2.sel == Some(9))
  let (mrs, _) = update(m0, Msg::ViewportResize(560.0, 340.0))
  assert_eq((mrs.vp_w, mrs.vp_h, mrs.u(40.0)), (560.0, 340.0, 20.0))
}

test "tasks headless check undo keys note draft fold search and pane shortcuts" {
  @ui.reset_runtime()
  let session = tasks_app().mount_headless(width=1120, height=680, theme=demo_theme())
  let st = @demos.Story::new(session, "_analysis/agent_tasks/wb_sb", 1120, 680)
  st.tick(1200)
  assert_true(session.has_text("Reply to Anna about the kickoff"))
  assert_true(count_exact(session, "2 tasks") == 1)

  assert_true(st.click("chk2"))
  st.tick(200)
  assert_true(count_exact(session, "1 task") == 1 && count_exact(session, "2 tasks") == 0)
  assert_true(session.bounds("undo") is Some(_))
  assert_true(session.has_text("Completed “Check this off to see it complete”"))
  match session.style_of("row2-0") {
    Some(cs) => assert_eq((cs.border.color.r, cs.border.color.g, cs.border.color.b), (43, 43, 46))
    None => assert_true(false)
  }

  st.tick(1300)
  assert_true(session.bounds("row2-0") is None)
  assert_true(session.bounds("row1-0") is Some(_))
  assert_true(st.click("undo"))
  assert_true(session.bounds("row2-1") is Some(_))
  assert_true(session.bounds("row2-0") is None)
  assert_true(session.bounds("undo") is None)
  assert_true(count_exact(session, "2 tasks") == 1)

  assert_true(st.key("Down"))
  st.tick(200)
  match session.style_of("row3-0") {
    Some(cs) => assert_eq(cs.border.color.r, 43)
    None => assert_true(false)
  }
  assert_true(st.key("Up"))
  assert_true(st.click("row1-0"))
  assert_true(st.key("Up"))
  st.tick(200)
  match session.style_of("row8-0") {
    Some(cs) => assert_eq(cs.border.color.r, 43)
    None => assert_true(false)
  }
  assert_true(st.key("space"))
  assert_true(session.has_text("Completed “Water the plants”"))
  assert_true(count_exact(session, "2 tasks") == 2)

  assert_true(st.click("row4-0"))
  assert_true(st.has_text("Confirm the room"))
  assert_true(st.click("note"))
  assert_true(!st.has_text("Write a subtask or a note…"))
  st.type_text("Book the venue")
  assert_true(count_exact(session, "Book the venue") == 1)
  assert_true(st.key("BackSpace"))
  assert_true(!session.has_text("Book the venue") && st.has_text("Book the venu"))
  st.type_text("e")
  assert_true(st.key("Return"))
  assert_true(session.bounds("sub4-2") is Some(_))
  assert_true(count_exact(session, "Book the venue") == 1)

  st.type_text("Second step")
  assert_true(st.has_text("Second step"))
  assert_true(st.key("Return"))
  assert_true(session.bounds("sub4-3") is Some(_))
  assert_true(st.key("Return"))
  assert_true(session.bounds("sub4-4") is None)
  st.type_text("Third")
  assert_true(st.has_text("Third"))
  assert_true(st.key("Escape"))
  assert_true(st.has_text("Third"))
  match session.style_of("detail-pane") {
    Some(cs) => assert_true(cs.opacity > 0.99)
    None => assert_true(false)
  }

  match session.style_of("sub4-1") {
    Some(cs) => assert_true(cs.color.r == 29)
    None => assert_true(false)
  }
  assert_true(st.click("sub4-1"))
  match session.style_of("sub4-1") {
    Some(cs) => assert_true(cs.color.r == 161)
    None => assert_true(false)
  }
  assert_true(st.click("sub4-1"))
  match session.style_of("sub4-1") {
    Some(cs) => assert_true(cs.color.r == 29)
    None => assert_true(false)
  }
  assert_true(st.has_text("Third"))

  assert_true(st.click("grp0"))
  st.tick(400)
  let (_, _, _, rh_shut) = st.bounds("rows0")
  assert_true(rh_shut < 1.0)
  assert_true(st.click("grp0"))
  st.tick(400)
  let (_, _, _, rh_open) = st.bounds("rows0")
  assert_true(rh_open > 20.0)

  assert_true(st.click("search"))
  st.type_text("lisbon")
  assert_true(count_exact(session, "lisbon") == 1)
  assert_true(session.bounds("row6-0") is Some(_))
  assert_true(session.bounds("row1-0") is None)
  assert_true(session.bounds("row4-0") is None)
  assert_true(st.has_text("No matches."))

  assert_true(st.key("Escape"))
  assert_true(count_exact(session, "lisbon") == 1)
  assert_true(session.bounds("row6-0") is Some(_))
  assert_true(st.key("BackSpace"))
  assert_true(count_exact(session, "lisbon") == 1 && session.bounds("row6-0") is Some(_))
  match session.style_of("detail-pane") {
    Some(cs) => assert_true(cs.opacity > 0.99)
    None => assert_true(false)
  }

  assert_true(st.ctrl("k", false))
  st.type_text("x")
  assert_true(count_exact(session, "lisbonx") == 1 && session.bounds("row6-0") is None)
  assert_true(st.click_at(214.0, 70.0))
  assert_true(count_exact(session, "lisbonx") == 1)
  assert_true(st.key("BackSpace"))
  assert_true(count_exact(session, "lisbonx") == 1 && session.bounds("row6-0") is None)
  match session.style_of("detail-pane") {
    Some(cs) => assert_true(cs.opacity > 0.99)
    None => assert_true(false)
  }

  assert_true(st.key("Escape"))
  st.tick(400)
  match session.style_of("detail-pane") {
    Some(cs) => assert_true(cs.opacity < 0.01 && !cs.pointer_events)
    None => assert_true(false)
  }
  assert_true(st.key("Return"))
  st.tick(400)
  match session.style_of("detail-pane") {
    Some(cs) => assert_true(cs.opacity > 0.99 && cs.pointer_events)
    None => assert_true(false)
  }

  session.free()
  @kit.text_sync()
}

test "tasks headless board list compose from calendar subtask resize and pixels" {
  @ui.reset_runtime()
  let session = tasks_app().mount_headless(width=1120, height=680, theme=demo_theme())
  let st = @demos.Story::new(session, "_analysis/agent_tasks/wb_sb2", 1120, 680)
  st.tick(1200)

  assert_true(st.click("board-view"))
  st.tick(400)
  let (bx0, by0, _, _) = st.bounds("g0-0")
  let (bx1, by1, _, _) = st.bounds("g1-0")
  let (bx2, by2, _, _) = st.bounds("g2-0")
  assert_true((by0 - by1).abs() < 1.0 && (by1 - by2).abs() < 1.0)
  assert_true(bx0 < bx1 && bx1 < bx2)

  assert_true(st.click("list-view"))
  st.tick(100)
  let (lx0, ly0, _, _) = st.bounds("g0-0")
  let (lx1, ly1, _, _) = st.bounds("g1-0")
  assert_true((lx0 - lx1).abs() < 1.0 && ly1 > ly0 + 50.0)

  assert_true(st.click("nav2"))
  assert_true(st.has_text("Nothing in Calendar yet. Press + to add something."))
  assert_true(st.click("compose"))
  assert_true(session.bounds("empty1") is None)
  assert_true(session.bounds("g0-2") is Some(_))
  assert_true(session.bounds("row9-0") is Some(_))
  assert_true(count_exact(session, "New task") == 2)

  assert_true(st.click("compose"))
  st.tick(600)
  assert_true(session.bounds("row10-0") is Some(_))
  assert_true(count_exact(session, "New task") == 3)
  match session.style_of("row10-0") {
    Some(cs) => assert_true(cs.border.color.r == 43)
    None => assert_true(false)
  }

  match session.pixels() {
    Some(px) => {
      let o1 = (5 * 1120 + 5) * 4
      assert_eq(
        (px[o1].to_int(), px[o1 + 1].to_int(), px[o1 + 2].to_int(), px[o1 + 3].to_int()),
        (13, 12, 12, 255),
      )
      let o2 = (246 * 1120 + 16) * 4
      let (pb, pg, pr) = (px[o2].to_int(), px[o2 + 1].to_int(), px[o2 + 2].to_int())
      assert_true((pb - 38).abs() <= 2 && (pg - 35).abs() <= 2 && (pr - 35).abs() <= 2)
    }
    None => assert_true(false)
  }

  session.resize(560, 340)
  let (_, _, cw, ch) = st.bounds("compose")
  assert_eq((cw, ch), (20.0, 20.0))
  let (_, _, pw, _) = st.bounds("detail-pane")
  assert_eq(pw, 170.0)
  session.resize(1120, 680)
  let (_, _, cw2, _) = st.bounds("compose")
  assert_eq(cw2, 40.0)

  session.free()
  @kit.text_sync()
}
