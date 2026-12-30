// White-box tests for the headphones port.

///|
fn near(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() < eps
}

///|
fn dial_val(m : Model, i : Int32) -> Double {
  m.d[i].value
}

///|
test "headphones hz, db and level formatting" {
  assert_eq(hz(0.0), "20 Hz")
  assert_eq(hz(0.08), "35 Hz")
  assert_eq(hz(0.5), "632 Hz")
  assert_eq(hz(0.92), "11.5 kHz")
  assert_eq(hz(1.0), "20.0 kHz")
  assert_eq(db(0.0), "−∞ dB")
  assert_eq(db(0.001), "−∞ dB")
  assert_eq(db(0.5), "-24.0 dB")
  assert_eq(db(0.62), "-18.2 dB")
  assert_eq(kval_text(0.5), "50%  ·  -24.0 dB")
  assert_eq(gain_read(0.5), "+0.0 dB")
  assert_eq(gain_read(0.25), "-6.0 dB")
  assert_eq(gain_read(0.75), "+6.0 dB")

  let m = { ..init_model(0.0), power: false, }
  assert_eq(level(m, 1.25), (0.0, 0.0))
}

///|
test "headphones model glide, link, sync, power and presets" {
  @ui.reset_runtime()
  let m0 = init_model(0.0)
  assert_true(near(dial_val(m0, LEFT), 0.0, 0.000001))
  assert_true(near(dial_val(m0, LPASS), 0.08, 0.000001))
  assert_true(near(dial_val(m0, HPASS), 0.92, 0.000001))
  assert_true(m0.spatial && m0.power && !m0.link)
  assert_true(m0.from_side == SRight)
  match m0.glide {
    Some(g) => {
      assert_true(near(g.secs, 1.4, 0.000001))
      assert_true(near(g.to_v[SEAM], 0.5, 0.000001))
    }
    None => assert_true(false)
  }
  // midway glide moves values toward target; completing lands exactly on target
  let m_mid = tick_model(m0, 0.5)
  assert_true(dial_val(m_mid, LEFT) > 0.0 && dial_val(m_mid, LEFT) < 0.62)
  let m_done = tick_model(m0, 1.4)
  assert_true(m_done.glide is None)
  let pv = presets()[0].v
  for i = 0; i < 6; i = i + 1 {
    assert_true(near(dial_val(m_done, i), pv[i], 0.0000001))
  }
  assert_true(near(dial_val(m_done, SEAM), 0.5, 0.0000001))

  // link keeps the offset that existed when LINK was switched on
  let ml = toggle_link(m_done)
  assert_true(ml.link)
  assert_true(near(ml.offset, 0.0, 0.000001))
  let arr = ml.d.copy()
  arr[LEFT] = arr[LEFT].with_value(0.8)
  let m_followed = follow({ ..ml, d: arr, }, LEFT)
  assert_true(near(dial_val(m_followed, RIGHT), 0.8, 0.000001))
  assert_true(m_followed.glide is None)

  // nudge moves both ears and clears glide
  let mn = nudge(m_followed, 0.04)
  assert_true(near(dial_val(mn, LEFT), 0.84, 0.000001))
  assert_true(near(dial_val(mn, RIGHT), 0.84, 0.000001))

  // sync copies ear i onto the other ear and resets offset
  let ms = sync({ ..mn, offset: 0.2, link: true, }, LEFT)
  assert_true(near(ms.offset, 0.0, 0.000001))
  let ms_done = tick_model(ms, @demos.now() + GLIDE)
  assert_true(
    near(dial_val(ms_done, LEFT), dial_val(ms_done, RIGHT), 0.0000001),
  )

  // preset stepping wraps and slides from the side stepped to
  let mp_prev = step_preset(m_done, SLeft)
  assert_eq(mp_prev.preset, 3)
  assert_eq(mp_prev.picks, m_done.picks + 1)
  assert_true(mp_prev.from_side == SLeft)
  assert_eq(presets()[mp_prev.preset].name, "NIGHT")
  let mp_next = step_preset(mp_prev, SRight)
  assert_eq(mp_next.preset, 0)
  assert_true(mp_next.from_side == SRight)

  // power off silences level; power back on winds knobs up from zero to saved target
  let moff = toggle_power(m_done)
  assert_true(!moff.power)
  assert_eq(level(moff, 2.0), (0.0, 0.0))
  @ui.reset_runtime()
  let mon = toggle_power({ ..moff, d: m_done.d, })
  assert_true(mon.power)
  assert_true(near(dial_val(mon, LEFT), 0.0, 0.000001))
  assert_true(near(dial_val(mon, RIGHT), 0.0, 0.000001))
  let mon_done = tick_model(mon, 1.0)
  assert_true(near(dial_val(mon_done, LEFT), pv[LEFT], 0.0000001))
  assert_true(near(dial_val(mon_done, RIGHT), pv[RIGHT], 0.0000001))

  // keyboard shortcuts
  assert_true(key_model(m_done, "a").listen == Ambient)
  assert_true(key_model(m_done, "A").listen == Ambient)
  assert_true(!key_model(m_done, "s").spatial)
  assert_true(key_model(m_done, "l").link)
  let mk_up = key_model(m_done, "Up")
  assert_true(near(dial_val(mk_up, LEFT), pv[LEFT] + 0.04, 0.000001))
}

///|
test "headphones headless layout, drag, link keys and seam regions" {
  @ui.reset_runtime()
  let app = headphones_app()
  let session = app.mount_headless(width=1600, height=900, theme=demo_theme())
  let s = @demos.Story::new(
    session, "_analysis/agent_headphones/wb_sb", 1600, 900,
  )
  s.tick(1700)

  // seam settled at W * 0.5 = 742; grip sits at window x = 58 + seam - 20
  let (gx, gy, gw, gh) = s.bounds("grip")
  assert_true(near(gx, 780.0, 1.0))
  assert_true(near(gy, 804.0, 1.0))
  assert_true(near(gw, 40.0, 0.01) && near(gh, 40.0, 0.01))

  // both presets' readouts rendered in HTML text (both layers share Model)
  assert_true(s.has_text("62%  ·  -18.2 dB"))
  assert_true(s.has_text("HALO ONE · ANC"))
  assert_true(s.has_text("STUDIO"))

  // grounds of the two halves at clean background points (premultiplied BGRA)
  match session.pixels() {
    Some(px) => {
      let o_l = (500 * 1600 + 170) * 4
      assert_true(px[o_l + 2].to_int() >= 240 && px[o_l + 2].to_int() <= 250)
      let o_r = (500 * 1600 + 1400) * 4
      assert_true(px[o_r + 2].to_int() >= 65 && px[o_r + 2].to_int() <= 76)
    }
    None => assert_true(false)
  }

  // drag left knob up 90px: LEFT rises by 90/320, RIGHT stays
  s.drag_id("knob0-l", 0.0, -90.0)
  assert_true(s.has_text("90%  ·  -4.7 dB"))
  assert_true(s.has_text("62%  ·  -18.2 dB"))

  // LINK on via keyboard, then dragging left knob also moves right knob
  let _ = s.key("l")
  s.drag_id("knob0-l", 0.0, 32.0)
  assert_true(s.has_text("80%  ·  -9.5 dB"))
  assert_true(s.has_text("52%  ·  -23.0 dB"))

  // ambient mode click on the visible right segment switches mode text
  let _ = s.click("mode1-r")
  assert_true(s.has_text("HALO ONE · AMBIENT"))

  // dragging grip moves seam and grip bounds by the dragged amount
  let (gx0, _, _, _) = s.bounds("grip")
  s.drag_id("grip", -300.0, 0.0)
  let (gx1, _, _, _) = s.bounds("grip")
  assert_true(near(gx1, gx0 - 300.0, 1.0))

  // power button on the visible left side dims to standby and back on
  let _ = s.click("power-l")
  s.tick(450)
  assert_true(s.has_text("standby"))
  let _ = s.click("power-l")
  assert_true(s.has_text("L 82%  R 79%"))

  session.free()
  @kit.text_sync()
}

///|
test "headphones storyboard smoke and frame count" {
  @ui.reset_runtime()
  let app = headphones_app()
  let session = app.mount_headless(width=1600, height=900, theme=demo_theme())
  let dir = "_analysis/agent_headphones/wb_story"
  let _ = @demos.mkdir_all(dir)
  let s = @demos.Story::new(session, dir, 1600, 900)
  story(s)
  assert_eq(s.shots(), 27)
  // final frame is after preset Left from preset 1 (BASS BOOST -> STUDIO)
  assert_true(s.has_text("STUDIO"))
  session.free()
  @kit.text_sync()
}
