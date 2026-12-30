// White-box tests for the failed demo.

///|
fn test_click_center(session : @ui.Session, id : String) -> Bool {
  match session.bounds(id) {
    Some(b) => session.click(b.0 + b.2 / 2.0, b.1 + b.3 / 2.0)
    None => false
  }
}

///|
fn bgr_at(session : @ui.Session, x : Int32, y : Int32) -> (Int32, Int32, Int32) {
  match session.pixels() {
    Some(px) => {
      let o = (y * 1100 + x) * 4
      (px[o + 2].to_int(), px[o + 1].to_int(), px[o].to_int())
    }
    None => (-1, -1, -1)
  }
}

///|
test "failed WALL shader, constants and scatter" {
  assert_true(WALL.length() == 2294)
  assert_true(WALL.has_prefix("\nfloat hash(vec2 p)"))
  assert_true(WALL.contains("vec4 effect(vec2 p)"))
  assert_true(WALL.has_suffix("}\n"))

  assert_true(messages().length() == 5)
  assert_true(stickers().length() == 10)
  assert_true(tilts().length() == 6)
  assert_true(kernel_lines().length() == 12)
  assert_true(messages()[4] == "Not responding.")
  assert_true(stickers()[5] == "한숨 (ah!)")
  assert_true(
    kernel_lines()[11] == "Kernel panic - not syncing: Fatal exception",
  )

  assert_true((scatter(1, 0.0) - 0.618034).abs() < 0.000001)
  assert_true((scatter(5, 0.11) - 0.20017).abs() < 0.000001)
  let phases = [0.0, 0.11, 0.2, 0.3, 0.4, 0.47, 0.65, 0.9]
  for k = 0; k < 500; k = k + 1 {
    for ph in phases {
      let a = scatter(k, ph)
      let b = scatter(k, ph)
      assert_true(a == b)
      assert_true(a >= 0.0 && a < 1.0)
    }
  }

  for n = 1; n <= 100; n = n + 1 {
    let p = panic_new(n)
    assert_true(p.n == n)
    assert_true(p.x >= 20.0 && p.x < 580.0)
    assert_true(p.y >= 40.0 && p.y < 510.0)
    assert_true(p.tilt >= -8.0 && p.tilt < 5.0)
    assert_true((p.x - (20.0 + scatter(n, 0.2) * 560.0)).abs() < 0.000001)
    assert_true((p.y - (40.0 + scatter(n * 7, 0.65) * 470.0)).abs() < 0.000001)
    assert_true((p.tilt - (-8.0 + scatter(n * 3, 0.4) * 13.0)).abs() < 0.000001)
  }
  @kit.text_sync()
}

///|
test "failed pure state transitions and panic schedule" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_true(m0.warnings.is_empty())
  assert_true(m0.cascades == 0 && m0.opened == 0)
  assert_true(m0.panic_cur is None && m0.next_panic is None)

  let m1 = with_wall_click(m0, 0.0)
  assert_true(m1.warnings.length() == 5)
  assert_true(m1.cascades == 1 && m1.opened == 5)
  assert_true(m1.clicked == Some(0.0))
  for i = 0; i < 5; i = i + 1 {
    let w = m1.warnings[i]
    assert_true(w.id == i)
    assert_true(w.delay == i * 60)
    assert_true(w.message == (i == 4))
    assert_true(!w.closing)
  }
  let w4 = m1.warnings[4]
  assert_true(
    (w4.x - (150.0 + scatter(1, 0.0) * 300.0 + 96.0)).abs() < 0.000001,
  )
  assert_true(
    (w4.y - (80.0 + scatter(1, 0.3) * 170.0 + 120.0)).abs() < 0.000001,
  )
  assert_true(m1.panic_cur.unwrap().n == 1)
  assert_true(m1.leaving is None)
  let t1 = m1.next_panic.unwrap()
  assert_true(t1 > 2.5 && t1 < 6.0)
  assert_true((t1 - (0.0 + 2.5 + 3.5 * scatter(1, 0.9))).abs() < 0.000001)

  let m2 = with_wall_click(m1, 0.5)
  assert_true(m2.warnings.length() == 6)
  assert_true(m2.cascades == 1 && m2.opened == 6)
  assert_true(
    m2.warnings[5].id == 5 &&
    m2.warnings[5].message &&
    m2.warnings[5].delay == 0,
  )
  assert_true(m2.panic_cur == m1.panic_cur)
  assert_true(m2.next_panic == m1.next_panic)
  assert_true(m2.clicked == Some(0.5))

  let m3 = with_close(m2, 5, 0.6)
  assert_true(m3.warnings.length() == 7)
  assert_true(m3.opened == 7)
  assert_true(m3.clicked == Some(0.6))
  let mut closing_count = 0
  for w in m3.warnings {
    if w.closing {
      closing_count = closing_count + 1
      assert_true(w.id == 5)
    }
  }
  assert_true(closing_count == 1)
  assert_true(m3.warnings[6].id == 6 && m3.warnings[6].message)

  let m4 = with_close(m3, 6, 0.7)
  assert_true(m4.warnings.length() == 7)
  closing_count = 0
  let mut has5 = false
  for w in m4.warnings {
    if w.id == 5 {
      has5 = true
    }
    if w.closing {
      closing_count = closing_count + 1
      assert_true(w.id == 6)
    }
  }
  assert_true(!has5)
  assert_true(closing_count == 1)

  let m4b = with_close(m4, 999, 0.71)
  assert_true(m4b.warnings.length() == 7)
  for w in m4b.warnings {
    assert_true(!w.closing)
  }

  let mp1 = with_panic(m4, 1.0)
  assert_true(mp1.panic_cur.unwrap().n == 2)
  assert_true(mp1.leaving == m4.panic_cur)
  let t_mp1 = mp1.next_panic.unwrap()
  assert_true(t_mp1 > 3.5 && t_mp1 < 7.0)

  @ui.reset_runtime()
  ignore(@ui.tick(3000))
  let m_not_due = { ..mp1, next_panic: Some(10.0), }
  let (m_nd_after, _) = update(m_not_due, Frame)
  assert_true(m_nd_after.panic_cur == mp1.panic_cur)
  assert_true(m_nd_after.leaving == mp1.leaving)
  assert_true((m_nd_after.now_s - 3.0).abs() < 0.000001)

  let m_due = { ..mp1, next_panic: Some(3.0), }
  let (m_d_after, _) = update(m_due, Frame)
  assert_true(m_d_after.panic_cur.unwrap().n == 3)
  assert_true(m_d_after.leaving == mp1.panic_cur)
  let t_d = m_d_after.next_panic.unwrap()
  assert_true(t_d > 5.5 && t_d < 9.0)
  assert_true((t_d - (3.0 + 2.5 + 3.5 * scatter(3, 0.9))).abs() < 0.000001)
  @kit.text_sync()
}

///|
test "failed headless wall click, close stop_propagation and pixels" {
  @ui.reset_runtime()
  let session = failed_app(make_wall_fx()).mount_headless(
    width=1100,
    height=800,
    theme=demo_theme(),
  )
  assert_true(session.bounds("w0") is None)
  assert_true(
    session.has_text("IOI") &&
    session.has_text("DaLE") &&
    session.has_text("NEVATI"),
  )
  assert_true(session.has_text("UPLINK") && session.has_text("ERRO"))
  assert_true(!session.has_text("Windows Failed"))
  let (r0, g0, b0) = bgr_at(session, 50, 780)
  assert_true(r0 == 16 && g0 == 16 && b0 == 240)

  assert_true(session.click(1060.0, 790.0))
  for i = 0; i < 5; i = i + 1 {
    assert_true(session.bounds("w" + i.to_string()) is Some(_))
  }
  assert_true(session.bounds("w5") is None)
  assert_true(session.has_text("Windows Failed"))
  assert_true(session.has_text("Not responding."))
  assert_true(!session.has_text("Wake. Up. You."))
  assert_true(session.has_text("BUG: unable to handle kernel paging request"))
  assert_true(session.has_text("// ignore") && session.has_text("overheat."))

  session.tick(1000)
  let b4 = session.bounds("w4").unwrap()
  assert_true((b4.2 - 380.0).abs() < 1.0)
  let (rx, gx, bx) = bgr_at(
    session,
    (b4.0 + 10.0).to_int(),
    (b4.1 + 60.0).to_int(),
  )
  assert_true(rx == 205 && gx == 205 && bx == 205)
  let (rt, gt, bt) = bgr_at(
    session,
    (b4.0 + 285.0).to_int(),
    (b4.1 + 20.0).to_int(),
  )
  assert_true(rt == 20 && gt == 20 && bt == 255)
  let xb = session.bounds("x4").unwrap()
  let (rxw, gxw, bxw) = bgr_at(
    session,
    (xb.0 + 4.0).to_int(),
    (xb.1 + 4.0).to_int(),
  )
  assert_true(rxw == 255 && gxw == 255 && bxw == 255)

  assert_true(session.mouse_move(xb.0 + xb.2 / 2.0, xb.1 + xb.3 / 2.0))
  assert_true(session.hovered() == Some("x4"))
  session.tick(100)
  assert_true(session.style_of("x4").unwrap().color.r == 255)
  assert_true(session.mouse_move(20.0, 780.0))
  session.tick(100)
  assert_true(session.style_of("x4").unwrap().color.r == 0)

  assert_true(test_click_center(session, "x4"))
  assert_true(session.bounds("w5") is Some(_))
  assert_true(session.bounds("w6") is None)
  assert_true(session.bounds("w4") is Some(_))
  let w4cs = session.style_of("w4").unwrap()
  assert_true(!w4cs.pointer_events)
  session.tick(200)
  assert_true(session.style_of("w4").unwrap().opacity.abs() < 0.001)

  assert_true(session.bounds("ok5") is Some(_))
  assert_true(test_click_center(session, "ok5"))
  assert_true(session.bounds("w4") is None)
  assert_true(session.bounds("w6") is Some(_))
  assert_true(session.bounds("w7") is None)
  assert_true(!session.style_of("w5").unwrap().pointer_events)

  assert_true(session.click(1060.0, 790.0))
  assert_true(session.bounds("w5") is None)
  assert_true(session.bounds("w7") is Some(_))
  assert_true(session.bounds("w8") is None)

  session.free()
  @kit.text_sync()
}

///|
test "failed storyboard frames and timed panic replacement" {
  @ui.reset_runtime()
  let session = failed_app(make_wall_fx()).mount_headless(
    width=1100,
    height=800,
    theme=demo_theme(),
  )
  let dir = "_analysis/agent_failed/wb_sb"
  assert_true(@demos.mkdir_all(dir))
  let s = @demos.Story::new(session, dir, 1100, 800)
  story(s)
  assert_true(s.shots() == 21)
  assert_true(@demos.file_exists(dir + "/00-idle.png"))
  assert_true(@demos.file_exists(dir + "/01-cascade-0040ms.png"))
  assert_true(@demos.file_exists(dir + "/01-cascade-1000ms.png"))
  assert_true(@demos.file_exists(dir + "/02-close-0120ms.png"))
  assert_true(@demos.file_exists(dir + "/03-after-closing-5.png"))
  assert_true(@demos.file_exists(dir + "/04-wall-again-0080ms.png"))
  assert_true(@demos.file_exists(dir + "/05-wall-three-times.png"))

  assert_true(session.bounds("w12") is Some(_))
  assert_true(session.bounds("w13") is None)
  assert_true(session.bounds("p1") is Some(_))
  assert_true(session.bounds("p2") is None)

  let next_t = 2.5 + 3.5 * scatter(1, 0.9)
  assert_true(next_t > 4.3 && next_t < 4.5)
  s.tick(200)
  assert_true(session.bounds("p2") is Some(_))
  assert_true(session.bounds("p1") is Some(_))
  s.tick(200)
  assert_true(session.style_of("p1").unwrap().opacity.abs() < 0.001)
  session.free()
  @kit.text_sync()

  @ui.reset_runtime()
  let wall_fx = make_wall_fx()
  let m_star = { ..init_model(), panic_cur: Some(panic_new(5)) }
  let star_app = @ui.elmish(
    model=m_star,
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit, wall_fx) },
  )
  let star_session = star_app.mount_headless(
    width=1100,
    height=800,
    theme=demo_theme(),
  )
  star_session.tick(1000)
  let p = panic_new(5)
  let sx = (p.x + 230.0).to_int()
  let sy = (p.y - 30.0).to_int()
  let mut star_px = 0
  match star_session.pixels() {
    Some(px) =>
      for y = sy - 10; y < sy + 80; y = y + 1 {
        for x = sx - 10; x < sx + 80; x = x + 1 {
          let o = (y * 1100 + x) * 4
          if px[o].to_int() >= 254 && px[o + 1].to_int() < 30 && px[o + 2].to_int() < 30 {
            star_px = star_px + 1
          }
        }
      }
    None => ()
  }
  assert_true(star_px > 1100 && star_px < 1320)
  assert_true(star_session.bounds("p5t") is Some(_))
  assert_true(star_session.bounds("p5star") is Some(_))
  star_session.free()
  @kit.text_sync()
}
