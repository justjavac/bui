fn near_eps(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() < eps
}

fn count_where(arr : Array[MailItem], f : (MailItem) -> Bool) -> Int {
  let mut n = 0
  for item in arr {
    if f(item) { n = n + 1 }
  }
  n
}

fn probe_app(slot : Ref[Model?]) -> @ui.App {
  let init = init_model()
  slot.val = Some(init)
  @ui.elmish(
    model=init,
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) {
      let (m2, c) = update(m, msg)
      slot.val = Some(m2)
      (m2, c)
    },
    subscriptions=subscriptions,
  )
}

fn probe_m(slot : Ref[Model?]) -> Model {
  slot.val.unwrap()
}

fn mk_kb(key : String, ctrl? : Bool, shift? : Bool) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=false,
    ctrl_key=ctrl.unwrap_or(false),
    shift_key=shift.unwrap_or(false),
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn tree_factor(tree : Split) -> Double {
  match tree {
    Branch(_, _, f, _, _) => f
    Leaf(_, _) => 0.0
  }
}

test "bui_mail pure seeds, account isolation, multi-select, sort and split tree" {
  @ui.reset_runtime()
  let session = mail_app().mount_headless(width=320, height=200, theme=demo_theme())
  let m0 = init_model()
  assert_eq(m0.msgs.length(), 43)
  assert_eq(m0.labels.length(), 4)
  assert_eq(m0.next_id, 44)
  let a0_inbox_unread = count_where(m0.msgs, fn(it) { it.account == 0 && it.folder == FldInbox && it.unread })
  let a1_inbox_unread = count_where(m0.msgs, fn(it) { it.account == 1 && it.folder == FldInbox && it.unread })
  assert_eq(a0_inbox_unread, 6)
  assert_eq(a1_inbox_unread, 2)
  for item in m0.msgs {
    if item.account != 0 { assert_true(!in_view(m0, item, VwFolder(FldInbox))) }
  }
  let m1 = find_msg(m0, 1).unwrap()
  assert_eq(m1.subject, "Render farm is back online")
  let m4 = find_msg(m0, 4).unwrap()
  assert_eq(m4.attachments, [("contract_v3.pdf", 412)])
  assert_eq(m4.labels, 1)
  assert_true(m0.labels[0] == { name: "Work", color: "#4772b3" })
  assert_eq(when_str(0), "09:41")
  assert_eq(when_str(14), "09:27")
  assert_eq(when_str(1500), "Yesterday")

  let rs0 = rows(m0)
  assert_eq(rs0.length(), 18)
  assert_eq(rs0[0].id, 1)
  assert_eq(rs0[3].id, 6)
  assert_eq(rs0[3].count, 3)

  let ms = click_row(m0, 6, true, false)
  assert_eq(ms.sel, [1, 2, 3, 6])
  assert_eq(ms.cursor, Some(6))
  let mc = click_row(m0, 2, false, true)
  assert_eq(mc.sel, [1, 2])
  assert_eq(click_row(mc, 2, false, true).sel, [1])
  assert_eq(step_sel(m0, true).cursor, Some(2))
  assert_eq(step_sel(step_sel(m0, true), true).cursor, Some(3))
  assert_eq(step_sel(step_sel(m0, true), false).cursor, Some(1))

  let by_sender = rows({ ..m0, sort: 2 })
  for i = 1; i < by_sender.length(); i = i + 1 {
    assert_true(@demos.str_cmp(by_sender[i - 1].from, by_sender[i].from) <= 0)
  }
  let by_subj = rows({ ..m0, sort: 3 })
  for i = 1; i < by_subj.length(); i = i + 1 {
    assert_true(@demos.str_cmp(lower_ascii(by_subj[i - 1].subject), lower_ascii(by_subj[i].subject)) <= 0)
  }
  let oldest = rows({ ..m0, sort: 1 })
  for i = 1; i < oldest.length(); i = i + 1 {
    assert_true(row_age(m0, oldest[i - 1].id) >= row_age(m0, oldest[i].id))
  }
  let starred_view = select_view(m0, VwStarred)
  for r in rows(starred_view) {
    assert_true(find_msg(starred_view, r.id).unwrap().starred)
  }

  let (areas, divs) = compute_screen_layout(m0.tree, screen_box(m0))
  assert_eq(areas.length(), 3)
  assert_eq(divs.length(), 2)
  let total_w = areas[0].rect.w + areas[1].rect.w + areas[2].rect.w + 4.0
  assert_true(near_eps(total_w, 1440.0, 2.0))
  assert_eq(editor_name(areas[0].editor), "Folders")
  assert_eq(editor_name(areas[1].editor), "Messages")
  assert_eq(editor_name(areas[2].editor), "Reader")

  let t2 = split_tree(m0.tree, 2, AxH, 0.5, 4, 3)
  assert_eq(leaf_order(t2).length(), 4)
  assert_eq(leaf_order(join_tree(t2, 2)).length(), 3)
  let t3 = set_tree_factor(t2, 1, 0.35)
  assert_true(near_eps(tree_factor(t3), 0.35, 0.0001))
  let ser = serialize_split(t3)
  match parse_split(ser) {
    Some(parsed) => {
      assert_eq(serialize_split(parsed), ser)
      assert_eq(serialize_split(parse_split(serialize_split(parsed)).unwrap()), ser)
    }
    None => fail("expected serialized split to parse")
  }
  assert_true(parse_split("v(0.5,BadEditor,Reader)") is None)
  let (m_split, _) = update(m0, Msg::SplitArea(2, AxH))
  assert_eq(leaf_order(m_split.tree).length(), 4)
  assert_eq(m_split.layout_text, serialize_split(m_split.tree))
  let (m_restored, _) = update(m_split, Msg::ResetLayout)
  assert_eq(serialize_split(m_restored.tree), m0.layout_init)

  assert_true(near_eps(eval_num_expr("7*2").unwrap(), 14.0, 0.0001))
  assert_true(near_eps(eval_num_expr("25*60").unwrap(), 1500.0, 0.0001))
  assert_true(near_eps(eval_num_expr("(7+3)/2").unwrap(), 5.0, 0.0001))
  assert_true(near_eps(eval_num_expr("-3+pi").unwrap(), 0.141592653589793, 0.0001))
  assert_true(eval_num_expr("1/0") is None)
  assert_true(eval_num_expr("7*") is None)

  session.free()
  @kit.text_sync()
}

test "bui_mail pure move, undo/redo, rules, math days and virtual-clock delayed send" {
  @ui.reset_runtime()
  let session = mail_app().mount_headless(width=320, height=200, theme=demo_theme())
  let m0 = init_model()
  let m_arch = move_to(m0, [1], FldArchive, 1.0)
  assert_true(find_msg(m_arch, 1).unwrap().folder == FldArchive)
  assert_eq(rows(m_arch).length(), 17)
  assert_eq(m_arch.undo.length(), 1)
  let m_undo = undo_action(m_arch, 2.0)
  assert_true(find_msg(m_undo, 1).unwrap().folder == FldInbox)
  assert_eq(m_undo.undo.length(), 0)
  assert_eq(m_undo.redo.length(), 1)
  let m_redo = redo_action(m_undo, 3.0)
  assert_true(find_msg(m_redo, 1).unwrap().folder == FldArchive)
  assert_eq(m_redo.redo.length(), 0)
  assert_true(find_msg(m0, 1).unwrap().folder == FldInbox)

  let m_trash = move_to(m0, [2], FldTrash, 4.0)
  assert_true(find_msg(m_trash, 2).unwrap().folder == FldTrash)
  assert_true(find_msg(undo_action(m_trash, 5.0), 2).unwrap().folder == FldInbox)

  let ms1 = star_action(m0, 6.0)
  assert_true(find_msg(ms1, 1).unwrap().starred)
  assert_true(undo_action(ms1, 7.0).toast.unwrap().text.has_prefix("Undone:"))
  let mr = toggle_read_action(open_msg(m0, 1), 8.0)
  assert_true(find_msg(mr, 1).unwrap().unread)
  assert_true(undo_action(mr, 9.0).undo.length() == 0)

  let m_open_read = open_msg(m0, 4)
  assert_true(!find_msg(m_open_read, 4).unwrap().unread)
  assert_true(!find_msg(m_open_read, 5).unwrap().unread)
  assert_true(!find_msg(m_open_read, 6).unwrap().unread)
  assert_eq(m_open_read.undo.length(), 0)
  let m_no_auto_read = { ..m0, rules: { ..m0.rules, read_on_open: false } }
  let m_open_keep = open_msg(m_no_auto_read, 4)
  assert_true(find_msg(m_open_keep, 4).unwrap().unread)

  assert_true(find_msg(handle_key(m0, mk_kb("u"), 1.0), 1).unwrap().unread == false)
  assert_eq(handle_key(m0, mk_kb("c"), 1.0).draft.unwrap().kind, "New message")
  assert_eq(handle_key(m0, mk_kb("a"), 1.0).draft.unwrap().kind, "Reply all")
  assert_eq(handle_key(m0, mk_kb("f"), 1.0).draft.unwrap().kind, "Forward")
  assert_eq(handle_key(m0, mk_kb("a", ctrl=true), 1.0).sel.length(), rows(m0).length())
  assert_true(handle_key(compose(m0, "Reply", 1.0), mk_kb("Escape"), 2.0).draft is None)
  assert_true(handle_key(m0, mk_kb("n"), 2.0).sides.1 == false)
  assert_eq(handle_key(m0, mk_kb("space", ctrl=true), 2.0).maximized_uid, Some(m0.active_area))

  let m_lbl_drop = drop_on({ ..m0, sel: [1] }, 1, Some(VwLabel(1)), 12.0)
  assert_true((find_msg(m_lbl_drop, 1).unwrap().labels & 2) != 0)
  assert_true(m_lbl_drop.undo.length() == 1)
  let m_star_drop = drop_on(m0, 3, Some(VwStarred), 13.0)
  assert_true(find_msg(m_star_drop, 3).unwrap().starred)
  let m_flag = update(m0, Msg::ToolAction("flag")).0
  assert_true(find_msg(m_flag, 1).unwrap().flagged)
  let m_one_star = update(m0, Msg::ToggleOneStar(2)).0
  assert_true(!find_msg(m_one_star, 2).unwrap().starred)

  let fwd = compose({ ..m0, cursor: Some(2) }, "Forward", 10.0).draft.unwrap()
  assert_eq(fwd.subject, "Fwd: Lighting notes for shot 052")
  assert_eq(fwd.files.length(), 1)
  assert_true(near_eps(upload_progress(fwd.files[0], 10.0), 1.0, 0.0001))
  assert_true(fwd.body.contains("---------- Forwarded message ----------"))

  let m_rule_days = { ..m0, rules: { ..m0.rules, archive_days: 1.0 } }
  let m_ruled = apply_rules(m_rule_days, 10.0)
  for orig in m0.msgs {
    if orig.account == 0 && orig.folder == FldInbox && orig.age > 1440 && !orig.starred {
      assert_true(find_msg(m_ruled, orig.id).unwrap().folder == FldArchive)
    }
    if orig.account == 1 || orig.folder != FldInbox || orig.starred || orig.age <= 1440 {
      assert_true(find_msg(m_ruled, orig.id).unwrap().folder == orig.folder)
    }
  }
  let m_rule_undo = undo_action(m_ruled, 11.0)
  for orig in m0.msgs {
    assert_true(find_msg(m_rule_undo, orig.id).unwrap().folder == orig.folder)
  }

  let base = click_row(m0, 2, false, false)
  let (mc, _) = update(base, Msg::OpenCompose("Reply"))
  let d0 = mc.draft.unwrap()
  assert_eq(d0.kind, "Reply")
  assert_eq(d0.to, "ana@lumen.studio")
  assert_eq(d0.subject, "Re: Lighting notes for shot 052")
  assert_true(d0.body.contains("> Rim light is too hot"))
  let (mc_sig, _) = update(mc, Msg::SelectSignature(2))
  let d1 = mc_sig.draft.unwrap()
  assert_eq(d1.signature, 2)
  assert_eq(d1.rev, 1)
  assert_true(!d1.body.contains("Lighting Lead"))
  assert_true(d1.body.contains("Mira"))

  let uf : UploadFile = { name: "a.bin", kb: 600, started_s: 50.0 }
  assert_true(near_eps(upload_progress(uf, 50.5), 0.5, 0.0001))
  assert_true(near_eps(upload_progress(uf, 60.0), 1.0, 0.0001))

  let m_send1 = send_draft(mc, 100.0)
  assert_true(m_send1.draft is None)
  assert_true(m_send1.outgoing is Some(_))
  assert_true(near_eps(m_send1.outgoing.unwrap().send_at_s, 105.0, 0.0001))
  assert_eq(count_where(m_send1.msgs, fn(it) { it.folder == FldSent && it.account == 0 }), 2)
  let m_send_wait = settle_time(m_send1, 104.5)
  assert_true(m_send_wait.outgoing is Some(_))
  assert_eq(count_where(m_send_wait.msgs, fn(it) { it.folder == FldSent && it.account == 0 }), 2)

  let m_unsent = undo_or_unsend(m_send_wait, 102.0)
  assert_true(m_unsent.outgoing is None)
  assert_true(m_unsent.draft is Some(_))
  assert_eq(m_unsent.toast.unwrap().text, "Sending undone")
  let m_after_cancel = settle_time(m_unsent, 200.0)
  assert_eq(count_where(m_after_cancel.msgs, fn(it) { it.folder == FldSent && it.account == 0 }), 2)

  let m_send2 = send_draft(m_unsent, 110.0)
  let m_sent_done = settle_time(m_send2, 115.6)
  assert_true(m_sent_done.outgoing is None)
  assert_true(m_sent_done.draft is None)
  assert_eq(count_where(m_sent_done.msgs, fn(it) { it.folder == FldSent && it.account == 0 }), 3)
  assert_true(m_sent_done.toast.unwrap().text.has_prefix("Sent to ana@lumen.studio"))
  let m_sent_again = settle_time(m_sent_done, 130.0)
  assert_eq(count_where(m_sent_again.msgs, fn(it) { it.folder == FldSent && it.account == 0 }), 3)

  session.free()
  @kit.text_sync()
}

test "bui_mail headless J/K, Shift/Ctrl/checkbox select, star/archive/undo and drag to Trash" {
  @ui.reset_runtime()
  let slot : Ref[Model?] = Ref(None)
  let session = probe_app(slot).mount_headless(width=1440, height=860, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_bui_mail/wb_sb1", 1440, 860)
  assert_eq(rows(probe_m(slot)).length(), 18)
  assert_true(session.bounds("m1") is Some(_))

  let m_init = probe_m(slot)
  let vis_folders = m_init.tree
  let (areas, _) = compute_screen_layout(vis_folders, screen_box(m_init))
  let farea = areas[0]
  let fitems = folder_item_rects(m_init, farea)
  let mut trash_rect : Rect? = None
  for pair in fitems {
    if pair.0 == VwFolder(FldTrash) { trash_rect = Some(pair.1) }
  }
  let tr = trash_rect.unwrap()
  let (bx, by, bw, bh) = session.bounds("f-trash").unwrap()
  assert_true(near_eps(bx, tr.x, 1.5) && near_eps(by, tr.y, 1.5) && near_eps(bw, tr.w, 1.5) && near_eps(bh, tr.h, 1.5))

  let _ = s.key("j")
  assert_eq(probe_m(slot).cursor, Some(2))
  let _ = s.key("j")
  assert_eq(probe_m(slot).cursor, Some(3))
  let _ = s.key("k")
  assert_eq(probe_m(slot).cursor, Some(2))
  let _ = s.key("Down")
  assert_eq(probe_m(slot).cursor, Some(3))

  let _ = session.key("", "Shift", 1)
  assert_true(probe_m(slot).shift_down)
  let (mx, my, _, _) = session.bounds("m6").unwrap()
  let _ = session.click(mx + 200.0, my + 10.0)
  let _ = session.key_up("", "Shift", 1)
  assert_eq(probe_m(slot).sel, [3, 6])
  assert_eq(probe_m(slot).cursor, Some(6))
  assert_true(!probe_m(slot).shift_down)

  assert_true(session.bounds("p5") is Some(_))
  assert_true(!s.has_text("Thanks Priya. Forwarding to legal now"))
  assert_true(s.click("p5"))
  assert_true(s.has_text("Thanks Priya. Forwarding to legal now"))
  assert_true(s.click("p5"))
  assert_true(!s.has_text("Thanks Priya. Forwarding to legal now"))

  let _ = session.key("", "Control", 2)
  let _ = s.click("m2")
  assert_eq(probe_m(slot).sel.length(), 3)
  assert_true(int_in_array(probe_m(slot).sel, 2))
  let _ = session.key_up("", "Control", 2)
  assert_true(!probe_m(slot).ctrl_down)
  let _ = session.key("", "Control", 2)
  let _ = s.click("m2")
  assert_eq(probe_m(slot).sel.length(), 2)
  let _ = session.key_up("", "Control", 2)

  let _ = s.ctrl("a", false)
  assert_eq(probe_m(slot).sel.length(), rows(probe_m(slot)).length())
  let _ = s.key("Escape")
  assert_eq(probe_m(slot).sel.length(), 0)

  let cur_before_cb = probe_m(slot).cursor
  assert_true(s.click("c7"))
  assert_true(int_in_array(probe_m(slot).sel, 7))
  assert_eq(probe_m(slot).cursor, cur_before_cb)
  assert_true(s.click("c7"))
  assert_true(!int_in_array(probe_m(slot).sel, 7))
  assert_eq(probe_m(slot).cursor, cur_before_cb)

  let _ = s.click("m1")
  let _ = s.key("s")
  assert_true(find_msg(probe_m(slot), 1).unwrap().starred)
  let _ = s.key("s")
  assert_true(!find_msg(probe_m(slot), 1).unwrap().starred)

  let _ = s.key("e")
  assert_true(find_msg(probe_m(slot), 1).unwrap().folder == FldArchive)
  assert_true(session.bounds("m1") is None)
  assert_true(s.has_text("1 moved to Archive"))
  let _ = s.ctrl("z", false)
  assert_true(find_msg(probe_m(slot), 1).unwrap().folder == FldInbox)
  assert_true(session.bounds("m1") is Some(_))

  let _ = s.click("m1")
  let _ = s.key("Delete")
  assert_true(find_msg(probe_m(slot), 1).unwrap().folder == FldTrash)
  let _ = s.ctrl("z", false)
  assert_true(find_msg(probe_m(slot), 1).unwrap().folder == FldInbox)

  let inbox_before_drag = rows(probe_m(slot)).length()
  let from = s.centre("m7")
  let to = s.centre("f-trash")
  s.drag(from.0 + 60.0, from.1, to.0, to.1)
  assert_true(find_msg(probe_m(slot), 7).unwrap().folder == FldTrash)
  assert_eq(rows(probe_m(slot)).length(), inbox_before_drag - 1)
  assert_true(session.bounds("m7") is None)
  assert_true(s.has_text("1 moved to Trash"))
  let _ = s.click("f-trash")
  assert_true(session.bounds("m7") is Some(_))
  assert_true(s.has_text("Geometry nodes setup for the forest"))

  let px = session.pixels().unwrap()
  let o = (845 * 1440 + 600) * 4
  assert_eq((px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int()), (35, 35, 35))

  session.free()
  @kit.text_sync()
}

test "bui_mail headless live search, focus gating, accounts, sort, swatch and rules" {
  @ui.reset_runtime()
  let slot : Ref[Model?] = Ref(None)
  let session = probe_app(slot).mount_headless(width=1440, height=860, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_bui_mail/wb_sb2", 1440, 860)

  assert_true(s.click("search"))
  s.type_text("cont")
  assert_eq(probe_m(slot).query, "cont")
  assert_eq(rows(probe_m(slot)).length(), 2)
  assert_true(session.bounds("m6") is Some(_))
  assert_true(session.bounds("m1") is None)
  s.type_text("ract")
  assert_eq(probe_m(slot).query, "contract")
  assert_eq(rows(probe_m(slot)).length(), 1)
  let _ = s.key("Return")
  let _ = s.key("Escape")
  assert_eq(probe_m(slot).query, "")
  assert_eq(session.native_input_text("search"), Some(""))
  assert_eq(probe_m(slot).sel.length(), 0)
  assert_eq(rows(probe_m(slot)).length(), 18)

  let _ = s.click("search")
  assert_eq(probe_m(slot).focus_field, "search")
  s.type_text("e")
  assert_eq(probe_m(slot).query, "e")
  assert_true(find_msg(probe_m(slot), 1).unwrap().folder == FldInbox)
  let _ = s.key("Return")
  let _ = s.key("Escape")

  let _ = s.key("/")
  assert_true(probe_m(slot).search_capture)
  s.type_text("lunch")
  assert_eq(probe_m(slot).query, "lunch")
  assert_eq(rows(probe_m(slot)).length(), 1)
  let _ = s.key("Escape")
  assert_true(!probe_m(slot).search_capture)
  assert_eq(probe_m(slot).query, "")

  let _ = s.click("account")
  assert_eq(probe_m(slot).open_menu, "account")
  assert_true(session.bounds("account-opt-1") is Some(_))
  assert_true(s.click("account-opt-1"))
  assert_eq(probe_m(slot).account, 1)
  assert_true(s.has_text("Sunday dinner"))
  assert_true(!s.has_text("Render farm is back online"))
  assert_eq(count_where(probe_m(slot).msgs, fn(it) { it.account == 1 && it.folder == FldInbox && it.unread }), 2)
  let _ = s.click("account")
  let _ = s.click("account-opt-0")
  assert_eq(probe_m(slot).account, 0)
  assert_true(s.has_text("Render farm is back online"))

  let _ = s.click("sort")
  assert_true(session.bounds("sort-opt-2") is Some(_))
  let _ = s.click("sort-opt-2")
  assert_eq(probe_m(slot).sort, 2)
  assert_eq(probe_m(slot).open_menu, "")
  let srows = rows(probe_m(slot))
  for i = 1; i < srows.length(); i = i + 1 {
    assert_true(@demos.str_cmp(srows[i - 1].from, srows[i].from) <= 0)
  }

  let _ = s.click("folders-side")
  assert_true(probe_m(slot).sides.0)
  assert_true(session.bounds("threads") is Some(_))
  assert_true(s.click("lc-0"))
  assert_eq(probe_m(slot).color_picker, Some(0))
  assert_true(session.bounds("lcpick-0-5") is Some(_))
  assert_true(s.click("lcpick-0-5"))
  assert_eq(probe_m(slot).labels[0].color, preset_colors()[5])
  assert_true(probe_m(slot).color_picker is None)

  assert_true(s.click("days"))
  assert_eq(probe_m(slot).days_edit, Some("30"))
  let _ = s.key("BackSpace")
  let _ = s.key("BackSpace")
  s.type_text("7*2")
  assert_eq(probe_m(slot).days_edit, Some("7*2"))
  let _ = s.key("Return")
  assert_true(near_eps(probe_m(slot).rules.archive_days, 14.0, 0.0001))
  assert_true(probe_m(slot).days_edit is None)

  let _ = s.click("days")
  s.type_text("*3")
  let _ = s.key("Return")
  assert_true(near_eps(probe_m(slot).rules.archive_days, 42.0, 0.0001))
  let _ = s.click("days")
  let _ = s.key("Escape")
  assert_true(probe_m(slot).days_edit is None)
  assert_true(near_eps(probe_m(slot).rules.archive_days, 42.0, 0.0001))

  let rows_before_threads = rows(probe_m(slot)).length()
  assert_true(s.click("threads"))
  assert_true(!probe_m(slot).rules.threads)
  assert_true(rows(probe_m(slot)).length() > rows_before_threads)
  assert_true(s.click("threads"))
  assert_true(probe_m(slot).rules.threads)

  assert_true(s.click("snippets"))
  assert_true(!probe_m(slot).rules.snippets)
  assert_true(s.click("snippets"))
  assert_true(probe_m(slot).rules.snippets)

  let h_normal = session.bounds("m1").unwrap().3
  assert_true(s.click("density"))
  assert_true(near_eps(probe_m(slot).rules.density, 2.0, 0.0001))
  let h_comfort = session.bounds("m1").unwrap().3
  assert_true(h_comfort > h_normal)
  assert_true(s.click("density"))
  assert_true(near_eps(probe_m(slot).rules.density, 0.0, 0.0001))
  let h_dense = session.bounds("m1").unwrap().3
  assert_true(h_dense < h_normal)

  session.free()
  @kit.text_sync()
}

test "bui_mail headless compose, signature, upload, send/undo/sent, split/maximize and arrivals" {
  @ui.reset_runtime()
  let slot : Ref[Model?] = Ref(None)
  let session = probe_app(slot).mount_headless(width=1440, height=860, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_bui_mail/wb_sb3", 1440, 860)

  let _ = s.click("m2")
  assert_eq(probe_m(slot).cursor, Some(2))
  let _ = s.key("r")
  assert_true(probe_m(slot).draft is Some(_))
  assert_eq(session.native_input_text("to"), Some("ana@lumen.studio"))
  assert_eq(session.native_input_text("subject"), Some("Re: Lighting notes for shot 052"))

  assert_true(s.click("cc"))
  s.type_text("legal@lumen.studio")
  assert_eq(probe_m(slot).draft.unwrap().cc, "legal@lumen.studio")
  assert_eq(session.native_input_text("cc"), Some("legal@lumen.studio"))

  assert_true(s.click("sig"))
  assert_eq(probe_m(slot).open_menu, "sig")
  assert_true(session.bounds("sig-opt-2") is Some(_))
  assert_true(s.click("sig-opt-2"))
  assert_eq(probe_m(slot).draft.unwrap().signature, 2)
  assert_eq(probe_m(slot).open_menu, "")
  assert_true(session.bounds("body1") is Some(_))
  assert_true(probe_m(slot).draft.unwrap().body.contains("Mira"))
  assert_true(!probe_m(slot).draft.unwrap().body.contains("Lighting Lead"))

  assert_true(s.click("attach"))
  assert_eq(probe_m(slot).draft.unwrap().files.length(), 1)
  s.tick(3000)
  let f0 = probe_m(slot).draft.unwrap().files[0]
  let p_mid = upload_progress(f0, probe_m(slot).now_s)
  assert_true(p_mid > 0.15 && p_mid < 0.23)
  s.tick(13000)
  assert_true(upload_progress(probe_m(slot).draft.unwrap().files[0], probe_m(slot).now_s) >= 1.0)
  assert_true(s.has_text("9400 KB"))

  assert_true(s.click("send"))
  assert_true(probe_m(slot).draft is None)
  assert_true(probe_m(slot).outgoing is Some(_))
  assert_true(session.bounds("sending") is Some(_))
  assert_eq(count_where(probe_m(slot).msgs, fn(it) { it.folder == FldSent && it.account == 0 }), 2)
  s.tick(2000)
  assert_true(probe_m(slot).outgoing is Some(_))
  assert_true(s.click("unsend"))
  assert_true(probe_m(slot).outgoing is None)
  assert_true(probe_m(slot).draft is Some(_))
  assert_true(s.has_text("Sending undone"))
  assert_eq(count_where(probe_m(slot).msgs, fn(it) { it.folder == FldSent && it.account == 0 }), 2)

  assert_true(s.click("send"))
  s.tick(5600)
  assert_true(probe_m(slot).outgoing is None)
  assert_true(probe_m(slot).draft is None)
  assert_eq(count_where(probe_m(slot).msgs, fn(it) { it.folder == FldSent && it.account == 0 }), 3)
  assert_true(s.has_text("Sent to ana@lumen.studio"))
  assert_true(s.click("f-sent"))
  assert_true(probe_m(slot).view == VwFolder(FldSent))
  assert_true(s.has_text("Re: Lighting notes for shot 052"))

  assert_true(s.click("split"))
  assert_eq(leaf_order(probe_m(slot).tree).length(), 4)
  assert_true(session.bounds("list-1") is Some(_))
  assert_true(s.click("layout-reset"))
  assert_eq(serialize_split(probe_m(slot).tree), probe_m(slot).layout_init)
  assert_eq(leaf_order(probe_m(slot).tree).length(), 3)
  assert_true(session.bounds("list-1") is None)

  assert_true(s.click("max"))
  assert_eq(probe_m(slot).maximized_uid, Some(2))
  assert_eq(visible_areas(probe_m(slot)).length(), 1)
  assert_true(near_eps(visible_areas(probe_m(slot))[0].rect.w, 1440.0, 0.001))
  assert_true(near_eps(session.bounds("area-2").unwrap().2, 1440.0, 0.001))
  assert_true(session.bounds("area-1") is None)
  assert_true(s.click("max"))
  assert_true(probe_m(slot).maximized_uid is None)
  assert_true(session.bounds("area-1") is Some(_))

  let f_before = tree_factor(probe_m(slot).tree)
  s.drag_id("splitter-1", 120.0, 0.0)
  let f_after = tree_factor(probe_m(slot).tree)
  assert_true(f_after > f_before + 0.04)
  assert_true(probe_m(slot).scrub is None)
  assert_true(probe_m(slot).split_drag is None)
  assert_true(parse_split(probe_m(slot).layout_text) is Some(_))
  let f_after = tree_factor(probe_m(slot).tree)
  assert_true(f_after > f_before + 0.04)
  assert_true(probe_m(slot).scrub is None)
  assert_true(probe_m(slot).split_drag is None)
  assert_true(parse_split(probe_m(slot).layout_text) is Some(_))

  let _ = s.click("f-inbox")
  let msgs_before_arr = probe_m(slot).msgs.length()
  let unread_before_arr = count_where(probe_m(slot).msgs, fn(it) { it.account == 0 && it.folder == FldInbox && it.unread })
  let arrived_before = probe_m(slot).arrived
  assert_true(arrived_before < 4)
  s.tick(150000)
  let m_end = probe_m(slot)
  assert_eq(m_end.arrived, 4)
  assert_eq(m_end.msgs.length(), msgs_before_arr + (4 - arrived_before))
  let unread_after = count_where(m_end.msgs, fn(it) { it.account == 0 && it.folder == FldInbox && it.unread })
  assert_eq(unread_after, unread_before_arr + (4 - arrived_before))
  assert_true(s.has_text("Paintover v2"))
  assert_true(s.has_text("Disk space on the share"))
  assert_true(s.has_text("New mail from Jonas Weber"))

  session.free()
  @kit.text_sync()
}
