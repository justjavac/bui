// White-box tests for the morning demo.

///|
fn assert_rect_near(r : MRect, x : Double, y : Double, w : Double, h : Double) -> Unit raise {
  assert_true((r.x - x).abs() < 0.001)
  assert_true((r.y - y).abs() < 0.001)
  assert_true((r.w - w).abs() < 0.001)
  assert_true((r.h - h).abs() < 0.001)
}

///|
fn assert_fold_near(
  f : Fold,
  page_x : Double,
  page_y : Double,
  page_w : Double,
  page_h : Double,
  zoom : Double,
  drop : Double,
  stack_alpha : Double,
  card : Double,
  wash : Double,
  dark : Double,
  blur : Double,
  chrome : Double
) -> Unit raise {
  assert_rect_near(f.page, page_x, page_y, page_w, page_h)
  assert_true((f.zoom - zoom).abs() < 0.001)
  assert_true((f.drop - drop).abs() < 0.001)
  assert_true((f.stack_alpha - stack_alpha).abs() < 0.001)
  assert_true((f.card - card).abs() < 0.001)
  assert_true((f.wash - wash).abs() < 0.001)
  assert_true((f.dark - dark).abs() < 0.001)
  assert_true((f.blur - blur).abs() < 0.001)
  assert_true((f.chrome - chrome).abs() < 0.001)
}

///|
test "morning fold geometry matches upstream reference" {
  assert_fold_near(
    fold_at(0.0),
    0.0, 0.0, 390.0, 844.0,
    0.72, 70.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0,
  )
  assert_fold_near(
    fold_at(0.1),
    0.429626, 2.696777, 389.140749, 839.459719,
    0.72, 70.0, 0.0, 0.006794, 0.103067, 0.0, 0.0, 0.886364,
  )
  assert_fold_near(
    fold_at(0.25),
    6.712899, 42.137135, 376.574202, 773.058116,
    0.72, 70.0, 0.113636, 0.106150, 0.379141, 0.0, 0.0, 0.318182,
  )
  assert_fold_near(
    fold_at(0.4),
    27.496035, 172.593706, 335.007931, 553.422044,
    0.72, 70.0, 0.681818, 0.434789, 0.584, 0.170455, 2.485030, 0.0,
  )
  assert_fold_near(
    fold_at(0.5),
    41.161935, 310.918062, 307.676131, 293.186607,
    0.800702, 49.824617, 1.0, 0.849197, 0.184, 0.738636, 5.0, 0.0,
  )
  assert_fold_near(
    fold_at(0.6),
    30.673469, 328.979592, 328.653061, 219.102041,
    0.897959, 25.510204, 1.0, 1.0, 0.0, 1.0, 4.111842, 0.0,
  )
  assert_fold_near(
    fold_at(1.0),
    12.0, 290.0, 366.0, 244.0,
    1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 0.0, 0.0,
  )
  assert_true(fold_at(0.5) == fold_at(0.5))

  let th = fold_through(0.8, 20.0, home_rect())
  assert_rect_near(th, 48.6, 336.4, 292.8, 195.2)
  assert_rect_near(
    rect_scaled(rect(10.0, 20.0, 100.0, 50.0), 2.0),
    20.0, 40.0, 200.0, 100.0,
  )
  assert_rect_near(
    rect_lerp(rect(0.0, 10.0, 100.0, 200.0), rect(20.0, 30.0, 40.0, 80.0), 0.25),
    5.0, 15.0, 85.0, 170.0,
  )

  let qs = quote_snap()
  assert_rect_near(fold_inner(fold_at(0.0), qs.page, qs.card), 44.0, 278.0, 150.0, 140.0)
  assert_rect_near(
    fold_inner(fold_at(0.4), qs.page, qs.card),
    53.669700, 200.955450, 108.573337, 109.182180,
  )
  assert_rect_near(fold_inner(fold_at(1.0), qs.page, qs.card), 92.0, 140.0, 76.0, 96.0)

  let c0 = mix_hex(0xffffff, 0xf2cfdc, 0.0)
  assert_true(c0.r == 255 && c0.g == 255 && c0.b == 255)
  let c5 = mix_hex(0xffffff, 0xf2cfdc, 0.5)
  assert_true(c5.r == 249 && c5.g == 231 && c5.b == 238)
  let c1 = mix_hex(0xffffff, 0xf2cfdc, 1.0)
  assert_true(c1.r == 242 && c1.g == 207 && c1.b == 220)

  assert_true((pinch_fold_delta(-0.037) - 0.08751941).abs() < 0.000001)
  assert_true((pinch_fold_delta(0.04) - -0.09104519).abs() < 0.000001)
  assert_true((wheel_fold_delta(-120.0) - 0.09).abs() < 0.000001)
  assert_true((wheel_fold_delta(120.0) - -0.09).abs() < 0.000001)
}

///|
test "morning model tween and pinch let-go rules" {
  @ui.reset_runtime()
  let m0 = initial_model()
  let m1 = go_to(m0, 1.0, 0.0)
  assert_true(m1.anim == Some((0.0, 1.0, 0.0)))
  let mh = step_frame(m1, 0.5)
  assert_true((mh.progress - 0.5).abs() < 0.0001)
  assert_true(mh.anim is Some(_) && mh.frames == 1)
  let mdone = step_frame(mh, 1.0)
  assert_true(mdone.progress == 1.0 && mdone.anim is None)

  // Partial fold duration is FOLD * |to - progress|.
  let m2 = go_to(mh, 1.0, 10.0)
  assert_true((step_frame(m2, 10.25).progress - 0.75).abs() < 0.0001)
  assert_true(step_frame(m2, 10.5).progress == 1.0)
  let mstop = go_to(mh, 0.0, 20.0)
  assert_true((step_frame(mstop, 20.25).progress - 0.25).abs() < 0.0001)

  // Scrub stops animation and clamps progress to 0..1.
  let sc = scrub_to(mh, 0.7, 1.0)
  assert_true(sc.progress == 1.0 && sc.anim is None)
  assert_true(sc.pinch == Some((mh.frames, 1.0)))
  let sc2 = scrub_to(sc, -3.0, 1.1)
  assert_true(sc2.progress == 0.0)
  match sc2.pinch {
    Some((_, dir)) => assert_true(dir < 0.0)
    None => assert_true(false)
  }

  // 3 pinch events reach u ~ 0.2626 > 0.2: let-go after 8 frames commits to 1.
  let mut p = scrub_to(m0, 3.0 * pinch_fold_delta(-0.037), 0.0)
  for j = 1; j <= 8; j = j + 1 {
    p = step_frame(p, j.to_double() * 0.016)
  }
  assert_true(p.pinch is Some(_))
  p = step_frame(p, 9.0 * 0.016)
  assert_true(p.pinch is None && p.anim is Some(_))
  let p_done = step_frame(p, 3.0)
  assert_true(p_done.progress > 0.99 && p_done.anim is None)

  // 1 pinch event reaches only ~0.0875 (< 0.2): let-go returns to 0.
  let mut q = scrub_to(m0, pinch_fold_delta(-0.037), 0.0)
  for j = 1; j <= 20; j = j + 1 {
    q = step_frame(q, j.to_double() * 0.02)
  }
  q = step_frame(q, 3.0)
  assert_true(q.progress < 0.001)

  // From folded (u=1): 3 spread events reach ~0.727 (< 0.8) -> opens to 0.
  let folded : Model = { ..m0, progress: 1.0 }
  let mut sp = folded
  for _i = 0; _i < 3; _i = _i + 1 {
    sp = scrub_to(sp, pinch_fold_delta(0.04), 0.0)
  }
  for j = 1; j <= 40; j = j + 1 {
    sp = step_frame(sp, j.to_double() * 0.05)
  }
  assert_true(sp.progress < 0.001 && sp.pinch is None)

  // 1 spread event from 1 only reaches ~0.909 (> 0.8) -> stays folded at 1.
  let mut back = scrub_to(folded, pinch_fold_delta(0.04), 0.0)
  for j = 1; j <= 40; j = j + 1 {
    back = step_frame(back, j.to_double() * 0.05)
  }
  assert_true(back.progress > 0.999)

  // Message handlers and key mapping.
  assert_true((update(m0, FoldTo(1.0))).0.anim is Some(_))
  assert_true(((update(m0, ProgressScrub(0.3))).0.progress - 0.3).abs() < 0.0001)
  assert_true((update(m0, Pinch(-0.037))).0.progress > 0.08)
  assert_true((update(m0, TogglePage)).0.anim == Some((0.0, 1.0, 0.0)))
  let high : Model = { ..m0, progress: 0.6 }
  match (update(high, TogglePage)).0.anim {
    Some((_, to, _)) => assert_true(to == 0.0)
    None => assert_true(false)
  }
  assert_true(key_fold_target("space", "space") == Some(1.0))
  assert_true(key_fold_target(" ", "") == Some(1.0))
  assert_true(key_fold_target("Return", "") == Some(1.0))
  assert_true(key_fold_target("KP_Enter", "") == Some(1.0))
  assert_true(key_fold_target("Down", "") == Some(1.0))
  assert_true(key_fold_target("Escape", "") == Some(0.0))
  assert_true(key_fold_target("Up", "") == Some(0.0))
  assert_true(key_fold_target("BackSpace", "") == Some(0.0))
  assert_true(key_fold_target("", "Return") == Some(1.0))
  assert_true(key_fold_target("a", "KeyA") is None)
}

///|
fn advance_session(session : @ui.Session, ticks : Int, ms : Int) -> Unit {
  for _i = 0; _i < ticks; _i = _i + 1 {
    let _ = @ui.tick(ms)
  }
  session.flush()
}

///|
test "morning headless keyboard click bounds and pixels" {
  @ui.reset_runtime()
  let session = morning_app().mount_headless(
    width=390,
    height=844,
    theme=demo_theme(),
  )
  let s = @demos.Story::new(session, "_analysis/agent_morning/wb_sb", 390, 844)

  let b0 = session.bounds("page").unwrap()
  assert_true((b0.2 - 390.0).abs() < 0.01 && (b0.3 - 844.0).abs() < 0.01)
  assert_true(s.has_text("Good") && s.has_text("Morning"))
  assert_true(s.has_text("Share with Dot") && s.has_text("11:01"))
  assert_true(s.has_text("Daily Affirmation") && s.has_text("Friday"))

  let px = session.pixels().unwrap()
  let oi = (25 * 390 + 195) * 4
  assert_true(px[oi + 2].to_int() < 30 && px[oi + 1].to_int() < 30 && px[oi].to_int() < 30)
  let op = (700 * 390 + 320) * 4
  assert_true(px[op + 2].to_int() > 210 && px[op + 1].to_int() > 160)

  // Space folds to HOME card box (12, 290, 366, 244).
  assert_true(s.key("space"))
  advance_session(session, 30, 50)
  let b1 = s.session().bounds("page").unwrap()
  assert_true((b1.0 - 12.0).abs() < 0.5)
  assert_true((b1.1 - 290.0).abs() < 0.5)
  assert_true((b1.2 - 366.0).abs() < 0.5 && b1.2 < 370.0)
  assert_true((b1.3 - 244.0).abs() < 0.5)
  assert_true(s.has_text("Personality Quiz") && s.has_text("Weekend Plans"))
  assert_true(s.has_text("Brunch Recipe Ideas") && !s.has_text("11:01"))

  // Escape opens back to full width.
  assert_true(s.key("Escape"))
  advance_session(session, 30, 50)
  assert_true(session.bounds("page").unwrap().2 > 389.0)

  // Click on #page folds, click again on its folded card opens.
  assert_true(s.click("page"))
  advance_session(session, 30, 50)
  assert_true((session.bounds("page").unwrap().2 - 366.0).abs() < 0.5)
  assert_true(s.click("page"))
  advance_session(session, 30, 50)
  assert_true(session.bounds("page").unwrap().2 > 389.0)

  // Other supported keys.
  assert_true(s.key("Down"))
  advance_session(session, 30, 50)
  assert_true(session.bounds("page").unwrap().2 < 370.0)
  assert_true(s.key("Up"))
  advance_session(session, 30, 50)
  assert_true(session.bounds("page").unwrap().2 > 389.0)
  assert_true(session.key(" ", "space", 0))
  advance_session(session, 30, 50)
  assert_true(session.bounds("page").unwrap().2 < 370.0)
  assert_true(session.key("", "BackSpace", 0))
  advance_session(session, 30, 50)
  assert_true(session.bounds("page").unwrap().2 > 389.0)

  session.free()
  @kit.text_sync()
}

///|
test "morning headless magnify let-go and spread return to open" {
  @ui.reset_runtime()
  let session = morning_app().mount_headless(
    width=390,
    height=844,
    theme=demo_theme(),
  )
  let s = @demos.Story::new(session, "_analysis/agent_morning/wb_sb", 390, 844)

  // Small single pinch below commit threshold returns to open on let-go.
  assert_true(s.magnify(195.0, 420.0, -0.037))
  advance_session(session, 40, 50)
  assert_true(session.bounds("page").unwrap().2 > 389.0)

  // 3 closing pinches scrub the page, then let-go finishes folding to the card.
  for _i = 0; _i < 3; _i = _i + 1 {
    assert_true(s.magnify(195.0, 420.0, -0.037))
    let _ = @ui.tick(40)
  }
  session.flush()
  let w_scrub = session.bounds("page").unwrap().2
  assert_true(w_scrub < 390.0 && w_scrub > 350.0)
  advance_session(session, 40, 50)
  let w_folded = session.bounds("page").unwrap().2
  assert_true(w_folded < 370.0 && (w_folded - 366.0).abs() < 0.5)

  // 3 spreading pinches scrub open and let-go unfolds back to full page.
  for _i = 0; _i < 3; _i = _i + 1 {
    assert_true(s.magnify(195.0, 420.0, 0.04))
    let _ = @ui.tick(40)
  }
  advance_session(session, 45, 50)
  let b_end = session.bounds("page").unwrap()
  assert_true(b_end.2 > 389.0 && b_end.3 > 843.0 && b_end.0.abs() < 0.5)

  session.free()
  @kit.text_sync()
}
