// White-box tests for BUI Chat pure logic and headless Rabbita TEA interactions.

fn wb_key(
  key : String,
  ctrl? : Bool,
  alt? : Bool
) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=alt.unwrap_or(false),
    ctrl_key=ctrl.unwrap_or(false),
    shift_key=false,
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn wb_count_exact(s : @ui.Session, needle : String) -> Int {
  let mut n = 0
  for t in s.texts() {
    if t == needle {
      n = n + 1
    }
  }
  n
}

fn wb_dim_px(d : @style.Dim) -> Double {
  match d {
    @style.Dim::Px(v) => v
    _ => -1.0
  }
}

fn wb_solid_alpha(cs : @style.ComputedStyle) -> Double {
  match cs.bg_paint {
    @style.Paint::Solid(c) => c.a
    _ => -1.0
  }
}

fn wb_count_green(px : Bytes, x0 : Int, y0 : Int, w : Int, h : Int, rw : Int) -> Int {
  let mut n = 0
  for y = y0; y < y0 + h; y = y + 1 {
    for x = x0; x < x0 + w; x = x + 1 {
      let o = (y * rw + x) * 4
      if o >= 0 && o + 2 < px.length() {
        let b = px[o].to_int()
        let g = px[o + 1].to_int()
        let r = px[o + 2].to_int()
        if g > 130 && r < 110 && g > b + 30 {
          n = n + 1
        }
      }
    }
  }
  n
}

test "bui_chat pure reactions reply undo stack and toast expiry" {
  @ui.reset_runtime()
  let m0 = init_model()
  let ch0 = get_channel(m0, 0, 0)
  assert_eq(ch0.lines.length(), 9)
  assert_eq(ch0.unread, 0)
  assert_eq(ch0.mentions, 0)
  // Seed line 1 has [("👍", 4, false)]: toggle on -> 5/mine, toggle off -> 4/not mine, never duplicated.
  let l1 = ch0.lines[0]
  let r1a = toggle_reaction_line(l1, "👍")
  assert_eq(r1a.reactions.length(), 1)
  assert_eq(r1a.reactions[0].count, 5)
  assert_true(r1a.reactions[0].mine)
  let r1b = toggle_reaction_line(r1a, "👍")
  assert_eq(r1b.reactions.length(), 1)
  assert_eq(r1b.reactions[0].count, 4)
  assert_true(!r1b.reactions[0].mine)
  // New emoji adds, second toggle removes entry completely when count reaches zero.
  let r2a = toggle_reaction_line(l1, "🎉")
  assert_eq(r2a.reactions.length(), 2)
  assert_eq(r2a.reactions[1].emoji, "🎉")
  assert_eq(r2a.reactions[1].count, 1)
  assert_true(r2a.reactions[1].mine)
  let r2b = toggle_reaction_line(r2a, "🎉")
  assert_eq(r2b.reactions.length(), 1)
  assert_eq(r2b.reactions[0].emoji, "👍")
  assert_true(l1.reactions[0].count == 4 && !l1.reactions[0].mine)

  // react_at works on thread replies as well as top-level lines and closes picker.
  let m_pick = toggle_picker(m0, 6)
  assert_eq(m_pick.picker, Some(6))
  let m_th_re = react_at(m_pick, (0, 0), 900, "🔥")
  assert_true(m_th_re.picker is None)
  let ch_th = get_channel(m_th_re, 0, 0)
  let t0 = find_top_line(ch_th.lines, 6).unwrap()
  assert_eq(t0.thread.length(), 3)
  assert_eq(t0.thread[0].reactions.length(), 2)
  assert_eq(t0.thread[0].reactions[1].emoji, "🔥")
  assert_true(t0.thread[0].reactions[1].mine)

  // Reply then post attaches reply_to, clears replying, records quote and queues typing answer.
  let m_rep = { ..m0, replying: Some(9), thread: None }
  let m_p1 = post_message(m_rep, (0, 0), "  hello there  ", 1.0)
  assert_true(m_p1.replying is None)
  assert_eq(m_p1.sent, 1)
  assert_eq(m_p1.my_stack.length(), 1)
  assert_eq(m_p1.next_id, 1001)
  let ch_p1 = get_channel(m_p1, 0, 0)
  assert_eq(ch_p1.lines.length(), 10)
  let posted1 = ch_p1.lines[9]
  assert_eq(posted1.text, "hello there")
  assert_eq(posted1.author, 0)
  assert_eq(posted1.reply_to, Some(9))
  assert_eq(posted1.at, 581)
  assert_eq(typing_label(m_p1, (0, 0), 1.2), Some("Ana is typing…"))

  // Thread post goes into open thread instead of main channel.
  let m_tpost = post_message({ ..m_p1, thread: Some(6), replying: Some(1) }, (0, 0), "in thread", 1.3)
  let ch_tp = get_channel(m_tpost, 0, 0)
  assert_eq(ch_tp.lines.length(), 10)
  let p6 = find_top_line(ch_tp.lines, 6).unwrap()
  assert_eq(p6.thread.length(), 4)
  assert_eq(p6.thread[3].text, "in thread")
  assert_eq(p6.thread[3].reply_to, Some(1))

  // Undo stack pops LIFO across both thread and main lines and sets toast; stack drains to empty.
  let u1 = unsend_last(m_tpost, 2.0)
  let u1c = get_channel(u1, 0, 0)
  assert_eq(find_top_line(u1c.lines, 6).unwrap().thread.length(), 3)
  assert_eq(u1c.lines.length(), 10)
  assert_true(u1.toast is Some(_))
  assert_eq(u1.my_stack.length(), 1)
  let u2 = unsend_last(u1, 2.2)
  assert_eq(get_channel(u2, 0, 0).lines.length(), 9)
  assert_eq(u2.my_stack.length(), 0)
  assert_true(u2 == unsend_last(u2, 2.2))
  assert_true(tick_to(u2, 7.5).toast is None)
  assert_true(tick_to(u2, 6.1).toast is Some(_))

  // Empty/whitespace posts are ignored.
  assert_eq(post_message(m0, (0, 0), "   ", 1.0).sent, 0)

  // Escape chain: reply -> thread -> picker -> maximized.
  let esc = wb_key("Escape")
  let e0 = { ..m0, replying: Some(3), thread: Some(6), picker: Some(9), maximized: Some(2) }
  let e1 = handle_key(e0, esc, 0.0)
  assert_true(e1.replying is None && e1.thread == Some(6) && e1.picker == Some(9))
  let e2 = handle_key(e1, esc, 0.0)
  assert_true(e2.thread is None && e2.picker == Some(9))
  let e3 = handle_key(e2, esc, 0.0)
  assert_true(e3.picker is None && e3.maximized == Some(2))
  let e4 = handle_key(e3, esc, 0.0)
  assert_true(e4.maximized is None)
  @kit.text_sync()
}

test "bui_chat pure split tree regions channels editor k and slice window" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_eq(leaf_keys(m0.split), [1, 2, 3])
  let scr = rect_box(0.0, 0.0, 1440.0, 860.0)
  let rects0 = area_rects_of(m0.split, scr, None)
  assert_eq(rects0.length(), 3)
  assert_true(near(rects0[0].1.w, 316.0, 0.01))
  assert_true(near(rects0[0].1.x + rects0[0].1.w + 2.0, rects0[1].1.x, 0.01))
  assert_true(near(rects0[2].1.x + rects0[2].1.w, 1440.0, 0.01))

  // Split chat area vertically: both halves start on same channel, then diverge independently.
  let m_s = split_area(m0, 2, AxisV)
  assert_eq(leaf_keys(m_s.split), [1, 2, 4, 3])
  assert_eq(leaf_keys(m_s.split).length(), 4)
  assert_true(area_state_of(m_s, 4).editor == EditorKind::ChatEd)
  assert_eq(channel_of_area(m_s, Some(2)), (0, 0))
  assert_eq(channel_of_area(m_s, Some(4)), (0, 0))
  let rs = area_rects_of(m_s.split, scr, None)
  assert_eq(rs.length(), 4)
  for pair in rs {
    if pair.0 == 2 || pair.0 == 4 {
      assert_true(pair.1.w > 380.0 && pair.1.w < 470.0)
      assert_true(near(pair.1.h, 860.0, 0.01))
    }
  }
  // Area 2 focuses and switches to renders; area 4 keeps general.
  let m_ind = open_channel(take_area(m_s, 2), (0, 1))
  assert_eq(channel_of_area(m_ind, Some(2)), (0, 1))
  assert_eq(channel_of_area(m_ind, Some(4)), (0, 0))
  assert_eq(m_ind.active, (0, 1))
  // Area 4 clicked via take_area becomes focus and channel list acts on area 4 next.
  let m_ind2 = open_channel(take_area(m_ind, 4), (1, 0))
  assert_eq(channel_of_area(m_ind2, Some(2)), (0, 1))
  assert_eq(channel_of_area(m_ind2, Some(4)), (1, 0))
  assert_eq(m_ind2.active, (1, 0))

  // Editor k map matches upstream area_id suffixes (first Chat k=0, second k=1).
  let ks = editor_k_map(m_s)
  assert_eq(pair_lookup(ks, 2, -1), 0)
  assert_eq(pair_lookup(ks, 4, -1), 1)
  assert_eq(area_id("split", pair_lookup(ks, 4, -1)), "split-1")

  // Join removes neighbor and restores original split tree.
  let m_j = join_area(m_ind, 2)
  assert_true(m_j.split == m0.split)
  assert_eq(leaf_keys(m_j.split).length(), 3)
  assert_true(!m_j.area_states.any(fn(a) { a.key == 4 }))

  // Horizontal split and divider factor update geometry + clamp.
  let m_h = split_area(m0, 3, AxisH)
  let rh = area_rects_of(m_h.split, scr, None)
  assert_eq(rh.length(), 4)
  assert_true(rh[2].1.w > 100.0 && rh[2].1.y != rh[3].1.y || rh[3].1.y != rh[2].1.y)
  let m_f = set_factor_global(m0, [], 0.7)
  assert_true(m_f.split != m0.split)
  let rf = area_rects_of(m_f.split, scr, None)
  assert_true(near(rf[0].1.w, @math.floor(1440.0 * 0.7), 0.01))
  let m_fc = set_factor_global(m0, [], 0.05)
  let r_fc = area_rects_of(m_fc.split, scr, None)
  assert_true(near(r_fc[0].1.w, @math.floor(1440.0 * 0.15), 0.01))

  // Maximize occupies whole screen and Ctrl+Space toggles it.
  let m_m = toggle_maximize(m0, 2)
  let rm = area_rects_of(m_m.split, scr, m_m.maximized)
  assert_eq(rm.length(), 1)
  assert_true(near(rm[0].1.w, 1440.0, 0.01) && near(rm[0].1.h, 860.0, 0.01))
  let m_cs = handle_key(m0, wb_key("space", ctrl=true), 0.0)
  assert_true(m_cs.maximized is Some(_))
  let m_cs2 = handle_key(m_cs, wb_key("space", ctrl=true), 0.0)
  assert_true(m_cs2.maximized is None)

  // Region placement: non-overlap cuts rem; overlap cuts ov_rem and leaves main intact.
  let specs = [
    { kind: "header", side: "top", size: 28.0, overlap: false, hidden: false },
    { kind: "footer", side: "bottom", size: 56.0, overlap: false, hidden: false },
    { kind: "toolbar", side: "left", size: 64.0, overlap: false, hidden: false },
    { kind: "sidebar", side: "right", size: 300.0, overlap: false, hidden: false },
  ]
  let (placed, mrect) = place_regions(rect_box(100.0, 50.0, 800.0, 600.0), specs)
  assert_eq(placed.length(), 4)
  assert_true(near(mrect.x, 164.0, 0.01) && near(mrect.y, 78.0, 0.01))
  assert_true(near(mrect.w, 800.0 - 64.0 - 300.0, 0.01))
  assert_true(near(mrect.h, 600.0 - 28.0 - 56.0, 0.01))
  let (placed_ov, mrect_ov) = place_regions(
    rect_box(0.0, 0.0, 800.0, 600.0),
    [
      { kind: "header", side: "top", size: 26.0, overlap: false, hidden: false },
      { kind: "sidebar", side: "right", size: 200.0, overlap: true, hidden: false },
    ],
  )
  assert_eq(placed_ov.length(), 2)
  assert_true(near(mrect_ov.w, 800.0, 0.01))
  assert_true(placed_ov[1].overlap && near(placed_ov[1].rect.x, 600.0, 0.01))
  let _ = bui_region_style("header")
  let _ = bui_region_style("sidebar")

  // Divider collection & path-addressed factor update.
  let divs = collect_dividers(m_s.split, scr, None, [])
  assert_eq(divs.length(), 3)
  assert_true(divs[1].path.length() >= 1)

  // Category fold pure state and pack_rows helper.
  let m_cf = toggle_cat_fold(m0, 0, "Studio")
  assert_true(is_cat_folded(m_cf, 0, "Studio"))
  assert_true(!is_cat_folded(m_cf, 0, "Voice"))
  assert_true(!is_cat_folded(toggle_cat_fold(m_cf, 0, "Studio"), 0, "Studio"))
  let pk = pack_rows([100.0, 100.0, 100.0, 100.0], 10.0, 220.0)
  assert_eq(pk, [(0, 2), (2, 4)])

  // Slice window always contains last line and fits budget on normal heights.
  let (s0, e0) = chat_slice(m0, ch_lines(m0), 2, 875.0, 754.0)
  assert_eq(s0, 0)
  assert_eq(e0, 9)
  let many = build_many_lines(m0, 40)
  let ch_many = get_channel(many, 0, 0)
  let (s1, e1) = chat_slice(many, ch_many, 2, 437.0, 500.0)
  assert_eq(e1, ch_many.lines.length())
  assert_true(s1 > 0 && s1 < e1)
  let mut sum_h = 20.0
  for i = s1; i < e1; i = i + 1 {
    let prev : Line? = if i > 0 { Some(ch_many.lines[i - 1]) } else { None }
    sum_h = sum_h + line_item_est_h(many, ch_many.lines[i], prev, ch_many, 437.0)
  }
  assert_true(sum_h <= 500.0)
  @kit.text_sync()
}

fn near(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() < eps
}

fn ch_lines(m : Model) -> Channel {
  get_channel(m, 0, 0)
}

fn build_many_lines(m : Model, n : Int) -> Model {
  let mut cur = m
  for i = 0; i < n; i = i + 1 {
    cur = post_message(cur, (0, 0), "message number " + i.to_string(), i.to_double())
  }
  cur
}

test "bui_chat pure virtual clock due events and shortcuts batch settlement" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_eq(get_channel(m0, 0, 1).unread, 0)
  // Two quick posts at t=1.0 and t=1.2 queue two answers due at 2.6 and 2.8.
  let p1 = post_message(m0, (0, 0), "first", 1.0)
  let p2 = post_message(p1, (0, 0), "second", 1.2)
  assert_eq(p2.pending.length(), 3) // 2 answers + initial chatter at 12.0
  assert_true(typing_label(p2, (0, 0), 2.0) is Some(_))
  assert_true(typing_label(p2, (0, 0), 2.7) is Some(_))
  // One big virtual jump to t=30.0 settles EVERY due answer in one pass (none lost).
  let big = tick_to(p2, 30.0)
  assert_true(near(big.now_s, 30.0, 0.0001))
  assert_eq(big.answered, 2)
  assert_true(typing_label(big, (0, 0), 30.0) is None)
  let mut no_due_left = true
  for ev in big.pending {
    if ev.due_s <= 30.0 {
      no_due_left = false
    }
  }
  assert_true(no_due_left)
  let ch_after = get_channel(big, 0, 0)
  // 9 seed + 2 posts + 2 auto answers = 13 lines.
  assert_eq(ch_after.lines.length(), 13)
  let last = ch_after.lines[12]
  let prev_last = ch_after.lines[11]
  assert_eq(prev_last.author, 1) // ANSWERS[0] author Ana
  assert_eq(prev_last.text, "oh nice, on it")
  assert_eq(last.text, "makes sense to me 👍")
  assert_eq(last.author, 2)
  // Background chatter fired once (index 0 -> renders (0,1), hidden channel) and scheduled next at now+12.
  assert_eq(big.chatter, 1)
  let renders = get_channel(big, 0, 1)
  assert_eq(renders.lines.length(), 5)
  assert_eq(renders.unread, 1)
  assert_eq(renders.mentions, 0)
  // Second chatter at t=30+12=42 is not due at 41.9, is due at 42.0.
  let b41 = tick_to(big, 41.9)
  assert_eq(b41.chatter, 1)
  let b42 = tick_to(b41, 42.0)
  assert_eq(b42.chatter, 2)

  // Shown channels do not accumulate unread; @you chatter increments mentions when hidden.
  let m_shown = open_channel({ ..m0, focus_area: Some(2) }, (0, 1))
  assert_eq(get_channel(m_shown, 0, 1).unread, 0)
  let c_ev : PendingEvent = { due_s: 5.0, start_s: 0.0, kind: PendingKind::ChatterTick }
  // Fire 3 chatter events at explicit now values via tick_to with re-due: build state with chatter=2 directly.
  let m_ment = { ..m_shown, chatter: 2, next_id: 2000 }
  let m_fired = fire_pending(m_ment, c_ev, 20.0)
  assert_eq(m_fired.chatter, 3)
  let lounge = get_channel(m_fired, 2, 0)
  // lounge (2,0) not in area_channels and active == (0,1): gets unread +1 and mention +1.
  assert_eq(lounge.unread, 6)
  assert_eq(lounge.mentions, 3)

  // Reply scheduling only on text channels: voice channel post adds line without typing answer.
  let mv = post_message(m0, (0, 5), "in voice", 1.0)
  assert_true(typing_label(mv, (0, 5), 1.1) is None)

  // Alt+Up / Alt+Down cycle channels on active server and wrap around; unread cleared on open.
  let ma0 = { ..m0, active: (0, 0) }
  let ma1 = handle_key(ma0, wb_key("Down", alt=true), 0.0)
  assert_eq(ma1.active, (0, 1))
  let ma2 = handle_key(ma1, wb_key("Up", alt=true), 0.0)
  assert_eq(ma2.active, (0, 0))
  let ma_wrap = handle_key(ma2, wb_key("Up", alt=true), 0.0)
  assert_eq(ma_wrap.active, (0, 6)) // wraps to last channel (Quiet room voice)
  assert_eq(ma_wrap.in_voice, Some((0, 6)))

  // Editing field blocks chat shortcuts; clearing editing field re-enables Ctrl+Z.
  let m_ed = { ..m_p2_for_keys(), editing_field: "composer-2" }
  let m_blocked = handle_key(m_ed, wb_key("z", ctrl=true), 2.0)
  assert_eq(m_blocked.my_stack.length(), m_ed.my_stack.length())
  let m_en = { ..m_ed, editing_field: "" }
  let m_un = handle_key(m_en, wb_key("z", ctrl=true), 2.0)
  assert_eq(m_un.my_stack.length(), m_ed.my_stack.length() - 1)

  // Voice level formula deterministic, mute/deafen zero levels.
  assert_true(voice_level(1, 1.0, false, false, 1.23) == voice_level(1, 1.0, false, false, 1.23))
  assert_eq(voice_level(0, 1.0, true, false, 1.23), 0.0)
  assert_eq(voice_level(2, 2.0, false, true, 1.23), 0.0)
  let lv = voice_level(1, 1.0, false, false, 3.4)
  assert_true(lv >= 0.0 && lv <= 1.0)

  // Region hidden flags and settings check pure update handlers.
  let (m_av, _) = update(m0, Msg::SetAvatars(false), 0.0)
  assert_true(!m_av.settings.avatars)
  let (m_ac, _) = update(m0, Msg::SetAccent(2), 0.0)
  assert_eq(m_ac.settings.accent, 2)
  assert_eq(accent_hex(m_ac), "#43b581")
  @kit.text_sync()
}

fn m_p2_for_keys() -> Model {
  post_message(post_message(init_model(), (0, 0), "m1", 0.1), (0, 0), "m2", 0.2)
}

test "bui_chat headless storyboard ids reactions send thread split channels keys" {
  @ui.reset_runtime()
  let session = chat_app().mount_headless(width=1440, height=860, theme=demo_theme())
  let st = @demos.Story::new(session, "_analysis/agent_bui_chat/wb_t4", 1440, 860)
  assert_true(session.bounds("re1-0") is Some(_))
  assert_true(session.has_text("Online — 10"))
  let topic_gen = "Everything Lumen. Be kind, post renders."
  let topic_ren = "Post your frames. Critique welcome, be specific."
  assert_true(session.has_text(topic_gen))

  // Hover & reaction toggle on re1-0.
  assert_true(st.hover("lines"))
  assert_true(st.click("re1-0"))
  st.tick(200)
  match session.style_of("re1-0") {
    Some(cs) => assert_true(wb_solid_alpha(cs) < 0.5) // .re.mine accent translucent bg
    None => assert_true(false)
  }
  assert_true(st.click("re1-0")) // toggle back off
  st.tick(200)
  match session.style_of("re1-0") {
    Some(cs) => assert_true(wb_solid_alpha(cs) > 0.9)
    None => assert_true(false)
  }

  // Picker open / pick9-3 adds selected emoji once and closes picker.
  assert_true(st.hover("l9"))
  assert_true(st.click("react9"))
  assert_true(session.bounds("pick9-3") is Some(_))
  st.tick(250)
  assert_true(st.click("pick9-3"))
  assert_true(session.bounds("pick9-3") is None)
  st.tick(200)
  match session.style_of("re9-0") {
    Some(cs) => assert_true(wb_solid_alpha(cs) < 0.5)
    None => assert_true(false)
  }

  // Reply bar opens; composer Enter submits exactly once and clears input under new compose1 id.
  assert_true(st.hover("l9"))
  assert_true(st.click("rep9"))
  assert_true(session.has_text("Replying to"))
  assert_true(st.click("compose0"))
  assert_eq(session.focused(), Some("compose0"))
  st.type_text("rim ok")
  assert_eq(session.native_input_text("compose0"), Some("rim ok"))
  assert_true(st.key("Return"))
  assert_eq(session.native_input_text("compose1"), Some(""))
  assert_eq(wb_count_exact(session, "rim ok"), 1)
  assert_true(st.focus("root"))
  assert_eq(session.focused(), Some("root"))
  assert_eq(wb_count_exact(session, "rim ok"), 1)
  assert_eq(session.native_input_text("compose1"), Some(""))
  assert_true(session.has_text("Replying to") == false)
  assert_true(session.has_text("is typing"))
  // One big tick settles typing -> answer arrival deterministically on virtual clock.
  st.tick(2000)
  assert_true(session.has_text("oh nice, on it"))
  assert_true(!session.has_text("is typing"))

  // Thread open, thread reply via compose1, answer arrives into thread, close-thread closes.
  assert_true(session.bounds("th6") is Some(_))
  assert_true(st.click("th6"))
  assert_true(session.bounds("close-thread") is Some(_))
  assert_true(session.has_text("rolled back, smooth again. thanks!"))
  assert_true(st.click("compose1"))
  st.type_text("thread ok")
  assert_true(st.key("Return"))
  assert_eq(wb_count_exact(session, "thread ok"), 1)
  assert_eq(session.native_input_text("compose2"), Some(""))
  st.tick(2000)
  assert_true(session.has_text("makes sense to me"))
  assert_true(st.click("close-thread"))
  assert_true(session.bounds("close-thread") is None)

  // Split into two chat areas; channel list acts on focused area so channels differ.
  assert_true(st.click("split"))
  assert_true(session.bounds("split-1") is Some(_))
  assert_true(session.bounds("area-4") is Some(_))
  let b2 = session.bounds("area-2").unwrap()
  let b4 = session.bounds("area-4").unwrap()
  assert_true(b2.2 > 350.0 && b4.2 > 350.0 && b2.0 + b2.2 < b4.0)
  assert_true(st.click("ch0-1"))
  assert_true(session.has_text(topic_ren))
  assert_true(session.has_text(topic_gen))
  assert_true(session.has_text("lookdev turntable for the lantern, v3"))

  // Server rail srv2 -> Weekend Crew lounge in focused area, srv0 + ch0-5 voice, ch0-0 general.
  assert_true(st.click("srv2"))
  assert_true(session.has_text("Weekend Crew"))
  assert_true(session.has_text("The couch."))
  assert_true(session.has_text(topic_gen))
  assert_true(st.click("srv0"))
  assert_true(st.click("ch0-5"))
  assert_true(session.has_text("Voice connected"))
  assert_true(session.bounds("vol1") is Some(_))
  assert_true(st.click("ch0-0"))
  assert_true(session.has_text(topic_gen))

  // Alt+Down / Alt+Up switch channel on focused chat area (pointer not in text field).
  assert_true(!session.has_text(topic_ren))
  let _ = session.key("", "Down", 4)
  assert_true(session.has_text(topic_ren))
  let _ = session.key("", "Up", 4)
  assert_true(!session.has_text(topic_ren))

  // Esc closes thread when no reply pending.
  assert_true(st.click("th6"))
  assert_true(session.bounds("close-thread") is Some(_))
  assert_true(st.key("Escape"))
  assert_true(session.bounds("close-thread") is None)

  // Exact upstream 17-member-filter -> 18-unsend tail: type "li", Return, Ctrl+Z.
  assert_true(st.click("member-filter"))
  assert_eq(session.focused(), Some("member-filter"))
  st.type_text("li")
  assert_true(st.focus("root"))
  assert_true(session.has_text("Online — 3"))
  assert_true(st.key("Return"))
  let _ = session.key("z", "z", 2)
  assert_true(session.has_text("Message deleted"))
  assert_true(session.has_text("Online — 3"))
  // Second Ctrl+Z pops the earlier main-channel message "rim ok" from the undo stack.
  let _ = session.key("z", "z", 2)
  assert_eq(wb_count_exact(session, "rim ok"), 0)

  session.free()
  @kit.text_sync()
}

test "bui_chat headless voice settings scale palette status editor menu divider" {
  @ui.reset_runtime()
  let session = chat_app().mount_headless(width=1440, height=860, theme=demo_theme())
  let st = @demos.Story::new(session, "_analysis/agent_bui_chat/wb_t5", 1440, 860)
  assert_true(session.bounds("av9") is Some(_))
  assert_true(session.bounds("ch0-6") is Some(_))

  // Category fold / unfold via styled category header row with WidgetDraw arrow.
  assert_true(st.click("cat-0-Voice"))
  assert_true(session.bounds("ch0-6") is None)
  assert_true(st.click("cat-0-Voice"))
  assert_true(session.bounds("ch0-6") is Some(_))

  // Voice view: volume native range drag, live level meter pixels, mute, join/leave.
  assert_true(st.click("ch0-5"))
  assert_true(session.has_text("Voice connected"))
  assert_true(session.bounds("meter-v0") is Some(_))
  let vb = session.bounds("vol1").unwrap()
  let v0s = session.native_input_text("vol1")
  st.drag(vb.0 + 40.0, vb.1 + 8.0, vb.0 + 90.0, vb.1 + 8.0, steps=3)
  let v1s = session.native_input_text("vol1")
  assert_true(v0s != v1s)
  match @demos.parse_double(v1s.unwrap_or("")) {
    Some(v) => assert_true(v > 1.2 && v <= 2.0)
    None => assert_true(false)
  }

  let now0 = @demos.now()
  let mut best_t = now0 + 0.2
  let mut best_l = 0.0
  for i = 0; i < 80; i = i + 1 {
    let t = now0 + 0.2 + i.to_double() * 0.05
    let lv = voice_level(0, 1.0, false, false, t)
    if lv > best_l {
      best_l = lv
      best_t = t
    }
  }
  let dt_ms = ((best_t - @demos.now()) * 1000.0).to_int().max(20)
  st.tick(dt_ms)
  assert_true(voice_level(0, 1.0, false, false, @demos.now()) > 0.3)
  let mb = session.bounds("meter-v0").unwrap()
  let mx0 = mb.0.to_int()
  let my0 = mb.1.to_int()
  let mw = mb.2.to_int()
  let mh = mb.3.to_int()
  let px_before = session.pixels().unwrap()
  let g_before = wb_count_green(px_before, mx0, my0, mw, mh, 1440)
  assert_true(st.click("mute"))
  let px_after = session.pixels().unwrap()
  let g_after = wb_count_green(px_after, mx0, my0, mw, mh, 1440)
  assert_true(g_before > 40)
  assert_true(g_after * 3 < g_before)
  assert_true(st.click("mute"))
  assert_true(st.click("deafen"))
  assert_true(st.click("deafen"))
  assert_true(st.click("join"))
  assert_true(session.has_text("Not connected"))
  assert_true(st.click("join"))
  assert_true(session.has_text("Voice connected"))

  // Settings: radios, swatch palette color, display name, native select status,
  // avatars/ids checkboxes, WIDGET_SLIDER UI scale drag and non-overlap layout.
  assert_true(st.click("gear"))
  for id in ["done", "acc1", "compact", "avatars", "ids", "scale", "namecolor", "status", "name"] {
    assert_true(session.bounds(id) is Some(_))
  }
  assert_true(st.click("acc1"))
  assert_eq(session.native_input_checked("acc1"), Some(true))
  assert_eq(session.native_input_checked("acc0"), Some(false))

  assert_true(st.click("ncol1"))
  match session.style_of("mename") {
    Some(cs) => assert_eq((cs.color.r, cs.color.g, cs.color.b), (90, 160, 224))
    None => assert_true(false)
  }

  assert_true(st.click("name"))
  st.type_text("X")
  let _ = st.key("Return")
  assert_eq(session.native_input_text("name"), Some("youX"))
  assert_true(session.has_text("youX"))

  let _ = st.click("status")
  let _ = st.key("Down")
  let _ = st.key("Return")
  assert_eq(session.native_select_index("status"), Some(1))
  assert_true(session.has_text("Idle"))

  assert_true(st.click("avatars"))
  assert_eq(session.native_input_checked("avatars"), Some(false))
  assert_true(st.click("ids"))
  assert_eq(session.native_input_checked("ids"), Some(true))

  let sb0 = session.bounds("scale").unwrap()
  let rf0 = session.style_of("root").unwrap().font_size
  st.drag(sb0.0 + 60.0, sb0.1 + 8.0, sb0.0 + 150.0, sb0.1 + 8.0, steps=4)
  let rf1 = session.style_of("root").unwrap().font_size
  let sb1 = session.bounds("scale").unwrap()
  assert_true(rf1 > rf0 + 1.5)
  assert_true(near(sb1.2, sb0.2, 1.0))

  let n5 = session.bounds("ncol5").unwrap()
  let stb = session.bounds("status").unwrap()
  assert_true(n5.1 + n5.3 <= stb.1 + 0.5)
  assert_true(sb1.1 > stb.1 + stb.3)
  let a3b = session.bounds("acc3").unwrap()
  let ab2 = session.bounds("area-2").unwrap()
  assert_true(a3b.0 + a3b.2 <= ab2.0 + ab2.2 + 0.5)

  assert_true(st.click("done"))
  assert_true(session.bounds("done") is None)
  // Switch area back from voice to general text chat to verify message settings.
  assert_true(st.click("ch0-0"))
  assert_true(session.bounds("av9") is None)
  assert_true(session.has_text("#9"))
  // Accent changed to Orange (#e3913c) -> thread link text color reflects accent.
  match session.style_of("th6") {
    Some(cs) => assert_true(cs.color.r > 215 && cs.color.b < 80)
    None => assert_true(false)
  }

  assert_true(st.click("gear"))
  assert_true(st.click("compact"))
  assert_true(st.click("done"))
  match session.style_of("l9") {
    Some(cs) => {
      let pl = wb_dim_px(cs.padding.left)
      assert_true(pl > 10.0 && pl < 40.0)
    }
    None => assert_true(false)
  }

  // Draggable split divider via pointer capture changes area width.
  let wb_before = session.bounds("area-1").unwrap().2
  let db0 = session.bounds("divsplit-0").unwrap()
  let gx = db0.0 + db0.2 / 2.0
  st.drag(gx, 300.0, gx + 40.0, 300.0, steps=4)
  let wb_after = session.bounds("area-1").unwrap().2
  assert_true(wb_after > wb_before + 20.0)

  // Per-area editor switch menu: Chat -> Members -> Chat on area key 2.
  assert_true(st.click("hdr-edmenu-2"))
  assert_true(session.bounds("editem-2-2") is Some(_))
  assert_true(st.click("editem-2-2"))
  assert_true(session.bounds("editem-2-2") is None)
  let mf_b = session.bounds("member-filter").unwrap()
  let a2_b = session.bounds("area-2").unwrap()
  assert_true(mf_b.0 >= a2_b.0 && mf_b.0 + mf_b.2 <= a2_b.0 + a2_b.2 + 1.0)
  assert_true(st.click("hdr-edmenu-2"))
  assert_true(st.click("editem-2-1"))
  assert_true(session.bounds("lines") is Some(_))

  // Split via header then Join via header restores 3 areas.
  assert_true(st.click("split"))
  assert_true(session.bounds("area-4") is Some(_))
  assert_true(st.click("ajoin"))
  assert_true(session.bounds("area-4") is None)
  assert_true(session.bounds("area-3") is Some(_))

  // Maximize header button + Esc restore + Ctrl+Space twice.
  assert_true(st.click("max"))
  assert_true(session.bounds("area-1") is None)
  assert_true(session.bounds("area-3") is None)
  assert_true(near(session.bounds("area-2").unwrap().2, 1440.0, 1.0))
  assert_true(st.key("Escape"))
  assert_true(session.bounds("area-1") is Some(_))
  assert_true(session.bounds("area-3") is Some(_))

  let _ = session.key("", "space", 2)
  let visible1 = (if session.bounds("area-1") is Some(_) { 1 } else { 0 }) +
    (if session.bounds("area-2") is Some(_) { 1 } else { 0 }) +
    (if session.bounds("area-3") is Some(_) { 1 } else { 0 })
  assert_eq(visible1, 1)
  let _ = session.key("", "space", 2)
  let visible3 = (if session.bounds("area-1") is Some(_) { 1 } else { 0 }) +
    (if session.bounds("area-2") is Some(_) { 1 } else { 0 }) +
    (if session.bounds("area-3") is Some(_) { 1 } else { 0 })
  assert_eq(visible3, 3)

  session.free()
  @kit.text_sync()
}
