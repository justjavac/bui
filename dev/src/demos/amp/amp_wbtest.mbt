// White-box tests for the Lagoon (`amp`) demo.

///|
fn tol(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() < eps
}

///|
fn has_exact(sess : @ui.Session, s : String) -> Bool {
  for t in sess.texts() {
    if t == s {
      return true
    }
  }
  false
}

///|
fn st_of(sess : @ui.Session, id : String) -> @style.ComputedStyle {
  match sess.style_of(id) {
    Some(c) => c
    None => abort("test: no style for #" + id)
  }
}

///|
fn bounds_of(sess : @ui.Session, id : String) -> (Double, Double, Double, Double) {
  match sess.bounds(id) {
    Some(b) => b
    None => abort("test: no bounds for #" + id)
  }
}

///|
fn bg_rgb(sess : @ui.Session, id : String) -> (Int, Int, Int) {
  match st_of(sess, id).bg_paint {
    @style.Paint::Solid(c) => (c.r.to_int(), c.g.to_int(), c.b.to_int())
    _ => (-1, -1, -1)
  }
}

///|
fn color_rgb(sess : @ui.Session, id : String) -> (Int, Int, Int) {
  let c = st_of(sess, id).color
  (c.r.to_int(), c.g.to_int(), c.b.to_int())
}

///|
fn ring_rgb(sess : @ui.Session, id : String) -> (Int, Int, Int) {
  let sh = st_of(sess, id).shadow
  if sh.length() > 1 {
    let c = sh[1].color
    (c.r.to_int(), c.g.to_int(), c.b.to_int())
  } else {
    (-1, -1, -1)
  }
}

///|
fn cur_lib_of(sess : @ui.Session) -> Int {
  for lib = 0; lib < library().length(); lib = lib + 1 {
    let id = "r" + lib.to_string()
    if sess.bounds(id) is Some(_) && color_rgb(sess, id) == (15, 79, 184) {
      return lib
    }
  }
  -1
}

///|
fn pl_ty(sess : @ui.Session) -> Double {
  let funcs = st_of(sess, "slot-pl").transform.funcs
  if funcs.length() > 0 {
    match funcs[0] {
      @style.TransformFunc::TranslateY(d) =>
        match d {
          @style.Dim::Px(v) => v
          _ => -99999.0
        }
      _ => -99999.0
    }
  } else {
    -99999.0
  }
}

///|
fn px_of(sess : @ui.Session) -> Bytes {
  sess.pixels().unwrap_or(b"")
}

///|
fn region_diff(
  a : Bytes,
  b : Bytes,
  w : Int,
  h : Int,
  r : (Double, Double, Double, Double),
  pad : Int
) -> Int {
  let (rx, ry, rw, rh) = r
  let x0 = (rx.to_int() - pad).clamp(min=0, max=w)
  let y0 = (ry.to_int() - pad).clamp(min=0, max=h)
  let x1 = ((rx + rw).to_int() + pad).clamp(min=0, max=w)
  let y1 = ((ry + rh).to_int() + pad).clamp(min=0, max=h)
  let mut n = 0
  for y = y0; y < y1; y = y + 1 {
    for x = x0; x < x1; x = x + 1 {
      let o = (y * w + x) * 4
      if o + 2 < a.length() && o + 2 < b.length() {
        if a[o] != b[o] || a[o + 1] != b[o + 1] || a[o + 2] != b[o + 2] {
          n = n + 1
        }
      }
    }
  }
  n
}

///|
test "amp pure formulas, ease slide and model state machine" {
  @ui.reset_runtime()
  assert_eq(mmss(0), "00:00")
  assert_eq(mmss(240), "04:00")
  assert_eq(mmss(1366), "22:46")
  assert_eq(fmt_signed_db(0.0), "+0.0")
  assert_eq(fmt_signed_db(8.64), "+8.6")
  assert_eq(fmt_signed_db(-12.0), "-12.0")

  let bass = presets()[3].vals
  let rock = presets()[1].vals
  let fs = [0.0, 0.25, 0.5, 0.75, 1.0]
  let gains = [1.576, 1.264, 0.904, 0.84, 0.84]
  for i = 0; i < fs.length(); i = i + 1 {
    assert_true(tol(eq_gain_of(bass, true, fs[i]), gains[i], 0.0001))
    assert_true(tol(eq_gain_of(bass, false, fs[i]), 1.0, 0.0001))
  }

  let us = [0.0, 0.5, 1.0, 2.5, 4.5, 7.3, 9.0]
  let cr_bass = [0.86, 0.83625, 0.8, 0.63, 0.435, 0.4, 0.4]
  let cr_rock = [0.72, 0.68625, 0.64, 0.475, 0.44125, 0.71104, 0.72]
  for i = 0; i < us.length(); i = i + 1 {
    assert_true(tol(curve_value_at(us[i], bass), cr_bass[i], 0.0001))
    assert_true(tol(curve_value_at(us[i], rock), cr_rock[i], 0.0001))
  }
  let cps = curve_points(bass, 100.0, 200.0, 220.0, 44.0)
  assert_eq(cps.length(), 46)
  assert_true(tol(cps[0].0, 106.0, 0.0001))
  assert_true(tol(cps[45].0, 314.0, 0.0001))
  assert_true(tol(cps[0].2, 0.86, 0.0001))
  assert_eq(curve_color(0.7, true), 0xf08a2a)
  assert_eq(curve_color(0.55, true), 0xd8c83a)
  assert_eq(curve_color(0.45, true), 0x3cbf6a)
  assert_eq(curve_color(0.3, true), 0x18a0aa)
  assert_eq(curve_color(0.7, false), 0x8cc3c8)

  assert_true(tol(hash1(1.0, 2.0), 0.483446, 0.000002))
  assert_true(tol(hash1(12.5, 7.0), 0.5685, 0.000002))
  assert_true(tol(hash1(0.0, 3.0), 0.404094, 0.000002))

  let f0 = fit_of(560.0, 700.0)
  assert_true(tol(f0.scale, 1.0, 0.0001) && tol(f0.ox, 0.0, 0.0001) && tol(f0.oy, 0.0, 0.0001))
  let f1 = fit_of(1120.0, 700.0)
  assert_true(tol(f1.scale, 1.0, 0.0001) && tol(f1.ox, 280.0, 0.0001))
  let f2 = fit_of(280.0, 350.0)
  assert_true(tol(f2.scale, 0.5, 0.0001) && tol(f2.ox, 0.0, 0.0001))

  let m0 = initial_model(560.0, 700.0)
  assert_eq(m0.seek.value, 0.0125)
  assert_true(tol(m0.seek.value, 3.0 / 240.0, 0.000001))
  assert_eq(m0.pos, 3.0)
  assert_true(m0.play == Play::Stopped && m0.cur == 2 && m0.sel == 2)

  // Preset BASS (3) -> VOCAL (4), halfway time 0.21s: ease_out(0.5) = 0.875.
  let m1 = apply_preset_at(m0, 4, 0.0)
  let m_half = tick_model(m1, 0.21)
  let want_half = [0.5, 0.4225, 0.4675, 0.5775, 0.6825, 0.705, 0.6475, 0.5225, 0.4525, 0.4175, 0.4]
  for i = 0; i < 11; i = i + 1 {
    assert_true(tol(m_half.eq[i].value, want_half[i], 0.0001))
  }
  assert_true(tick_model(m_half, 0.42).slide is None)

  // Band wheel/drag only cancels the preset slide when the value changes.
  let pressed = m1.eq[2].press_at(200.0, 400.0, @demos.DialAxis::Up)
  let (after_press, _) = update(m1, BandDial(2, pressed))
  assert_true(after_press.slide is Some(_))
  let moved = pressed.drag_to(200.0, 384.0, @demos.DialAxis::Up, 96.0)
  assert_true(tol(moved.value, m1.eq[2].value + 16.0 / 96.0, 0.000001))
  let (after_move, _) = update(m1, BandDial(2, moved))
  assert_true(after_move.slide is None)

  // Balance centre detent and wheel step (delta / 40).
  let (b_snap, _) = update(m0, SliderDial("balance", @demos.Dial::new(0.53)))
  assert_true(tol(b_snap.balance.value, 0.5, 0.000001))
  let (b_keep, _) = update(m0, SliderDial("balance", @demos.Dial::new(0.62)))
  assert_true(tol(b_keep.balance.value, 0.62, 0.000001))
  assert_true(tol(@demos.Dial::new(0.5).wheel_step(4.0).value, 0.6, 0.000001))
  assert_true(tol(@demos.Dial::new(0.5).wheel_step(-4.0).value, 0.4, 0.000001))

  // Seek drag pauses clock advance; AUTO applies a preset on start.
  let holding = {
    ..m0,
    play: Play::Playing,
    seek: m0.seek.press_at(100.0, 100.0, @demos.DialAxis::Right),
  }
  assert_eq(tick_model(holding, 1.0).pos, 3.0)
  assert_true(tol(tick_model({ ..m0, play: Play::Playing }, 0.25).pos, 3.25, 0.000001))
  let auto_m = start_track({ ..m0, auto: true }, 4, 0.0)
  assert_eq(auto_m.preset, 5)
  assert_true(auto_m.play == Play::Playing && auto_m.pos == 0.0 && auto_m.slide is Some(_))

  // Playlist edit rules: rem refuses the playing track; add appends; sort is by title.
  let rem_cur = edit_at(m0, "rem", 0.0)
  assert_eq(rem_cur.list.length(), 6)
  let sel0 = edit_at({ ..m0, sel: 0 }, "rem", 0.0)
  assert_eq(sel0.list.length(), 5)
  let added = edit_at(m0, "add", 0.0)
  assert_eq(added.list.length(), 7)
  assert_eq(added.added, Some(6))
  assert_eq(added.sel, 6)
  let sorted = edit_at(added, "sort", 0.0)
  assert_eq(sorted.list, [3, 5, 6, 1, 0, 2, 4])
  assert_true(str_lex_less("Paper Lanterns (Short One)", "Pastel Riot"))
  assert_true(!str_lex_less("Pastel Riot", "Glass Arcade"))
  let selected_lib = added.list[added.sel]
  assert_eq(sorted.list[sorted.sel], selected_lib)
  let loaded = edit_at(sorted, "load", 0.0)
  assert_eq(loaded.list, start_list())
  assert_eq(loaded.added, None)

  // Skip preserves Stopped/Paused play state and wraps around the list.
  let sk = skip_track(m0, false, 0.0)
  assert_eq(sk.cur, m0.list[1])
  assert_true(sk.play == Play::Stopped)
  let sk_wrap = skip_track({ ..m0, play: Play::Playing, cur: 0, pos: 5.0 }, false, 0.0)
  assert_eq(sk_wrap.cur, 5)
  assert_true(sk_wrap.play == Play::Playing)

  // Keyboard state transitions.
  let (_, ok_unknown) = apply_key(m0, "q", 0.0)
  assert_true(!ok_unknown)
  let (k_down, _) = apply_key(m0, "Down", 0.0)
  assert_eq(k_down.sel, 3)
  let (k_up, _) = apply_key(k_down, "Up", 0.0)
  assert_eq(k_up.sel, 2)
  let (k_space, _) = apply_key({ ..m0, play: Play::Playing }, "space", 0.0)
  assert_true(k_space.play == Play::Paused)
  @kit.text_sync()
}

///|
test "amp headless transport, preset/EQ switches and keyboard shortcuts" {
  @ui.reset_runtime()
  let sess = amp_app().mount_headless(width=560, height=700, theme=demo_theme())
  let st = @demos.Story::new(sess, "_analysis/agent_amp/wb_sb2", 560, 700)

  assert_true(has_exact(sess, "00:03"))
  assert_true(has_exact(sess, "00:03/22:46"))
  assert_true(has_exact(sess, "L A G O O N"))
  assert_true(has_exact(sess, "E Q U A L I Z E R"))
  assert_true(has_exact(sess, "P L A Y L I S T"))
  assert_true(has_exact(sess, "1. Dune Static - Low Tide Signal"))
  let (tx, _, tw, _) = bounds_of(sess, "time")
  assert_true(tx > 30.0 && tw > 50.0 && tw < 170.0)
  assert_eq(bg_rgb(sess, "state-icon"), (13, 79, 88))

  // Let the 520ms entrance drop (plus 160ms delay) finish before pointer clicks,
  // matching upstream storyboard order (00-enter runs before any click).
  st.tick(700)
  assert_true(has_exact(sess, "00:03"))

  // Play button starts the selected track (lib 2) from 0 and lights the state icon.
  assert_true(st.click("play"))
  assert_true(has_exact(sess, "00:00"))
  assert_eq(bg_rgb(sess, "state-icon"), (28, 155, 58))
  let p0 = px_of(sess)
  st.tick(250)
  st.tick(250)
  let p1 = px_of(sess)
  assert_true(region_diff(p0, p1, 560, 700, bounds_of(sess, "viz"), 0) > 20)

  // Space pauses (and clock can blink), c resumes, v stops.
  let _ = st.key("space")
  assert_true(st_of(sess, "state-icon").clip_path is Some(_))
  assert_eq(bg_rgb(sess, "state-icon"), (13, 79, 88))
  let _ = st.key("c")
  assert_eq(bg_rgb(sess, "state-icon"), (28, 155, 58))
  let _ = st.key("v")
  assert_true(st_of(sess, "state-icon").clip_path is None)
  assert_eq(bg_rgb(sess, "state-icon"), (13, 79, 88))
  assert_true(has_exact(sess, "00:00"))
  let _ = st.key("x")
  assert_eq(bg_rgb(sess, "state-icon"), (28, 155, 58))
  assert_true(st.click("stop"))
  assert_eq(bg_rgb(sess, "state-icon"), (13, 79, 88))

  // Clock click toggles remaining time display.
  assert_true(st.click("time"))
  assert_true(has_exact(sess, "-04:00"))
  assert_true(st.click("time"))
  assert_true(has_exact(sess, "00:00"))

  // PRESETS slides curve values; ON bypasses EQ and changes curve colours.
  let curve_b = bounds_of(sess, "curve")
  let c0 = px_of(sess)
  assert_true(st.click("presets"))
  assert_true(has_exact(sess, "VOCAL"))
  st.tick(120)
  let c1 = px_of(sess)
  assert_true(region_diff(c0, c1, 560, 700, curve_b, 0) > 20)
  st.tick(600)
  let c2 = px_of(sess)
  assert_true(st.click("on"))
  st.tick(200)
  assert_eq(ring_rgb(sess, "on"), (90, 170, 178))
  let c3 = px_of(sess)
  assert_true(region_diff(c2, c3, 560, 700, curve_b, 0) > 20)
  assert_true(st.click("on"))
  st.tick(200)
  assert_eq(ring_rgb(sess, "on"), (43, 154, 165))

  // AUTO + Return applies a preset for the started track.
  assert_true(st.click("auto"))
  st.tick(600)
  let c_auto0 = px_of(sess)
  let _ = st.key("Return")
  st.tick(200)
  let c_auto1 = px_of(sess)
  assert_true(region_diff(c_auto0, c_auto1, 560, 700, curve_b, 0) > 20)
  // Turn AUTO back off for clean later key checks (EQ stays ON).
  assert_true(st.click("auto"))
  let _ = st.key("v")

  // Up/Down move selection; Return plays it; z/b skip backwards/forwards.
  let _ = st.key("Down")
  st.tick(150)
  assert_eq(color_rgb(sess, "r3"), (11, 74, 82))
  let _ = st.key("Down")
  st.tick(150)
  assert_eq(color_rgb(sess, "r4"), (11, 74, 82))
  assert_eq(color_rgb(sess, "r3"), (29, 110, 120))
  let _ = st.key("Return")
  st.tick(150)
  assert_eq(cur_lib_of(sess), 4)
  let _ = st.key("b")
  st.tick(150)
  assert_eq(cur_lib_of(sess), 5)
  let _ = st.key("z")
  st.tick(150)
  assert_eq(cur_lib_of(sess), 4)
  assert_true(st.click("shuffle"))
  st.tick(150)
  assert_eq(ring_rgb(sess, "shuffle"), (43, 154, 165))
  assert_true(st.click("repeat"))
  st.tick(150)
  assert_eq(ring_rgb(sess, "repeat"), (43, 154, 165))

  sess.free()
  @kit.text_sync()
}

///|
test "amp headless slider drag with capture, dB badge, wheel and seek jump" {
  @ui.reset_runtime()
  let sess = amp_app().mount_headless(width=560, height=700, theme=demo_theme())
  let st = @demos.Story::new(sess, "_analysis/agent_amp/wb_sb3", 560, 700)
  st.tick(700)

  // Drag band9 (initial 0.4) outside the element horizontally: pointer capture
  // keeps the drag alive and updates the dB badge and slider pixels.
  let (bx, by, bw, _) = bounds_of(sess, "band9")
  let p_before = px_of(sess)
  let px = bx + bw / 2.0
  assert_true(st.press(px, by + 80.0))
  assert_true(st.session().mouse_move(px + 80.0, by + 44.0))
  st.tick(200)
  let expected_v = 0.4 + 36.0 / 96.0
  assert_true(tol(expected_v, 0.775, 0.000001))
  assert_eq(st_of(sess, "db9").opacity, 1.0)
  assert_true(has_exact(sess, fmt_signed_db((expected_v - 0.5) * 24.0)))
  assert_true(has_exact(sess, "+6.6"))
  let p_during = px_of(sess)
  assert_true(region_diff(p_before, p_during, 560, 700, bounds_of(sess, "band9"), 20) > 15)
  assert_true(st.release(px + 80.0, by + 44.0))
  st.tick(200)
  assert_true(st_of(sess, "db9").opacity < 0.01)

  // Wheel on volume decreases value for negative delta (delta / 40).
  let (vx, vy, vw, vh) = bounds_of(sess, "volume")
  let v_before = px_of(sess)
  assert_true(st.wheel(vx + vw / 2.0, vy + vh / 2.0, 0.0, -4.0))
  let v_after = px_of(sess)
  assert_true(region_diff(v_before, v_after, 560, 700, bounds_of(sess, "volume"), 15) > 10)

  // Wheel on band0 cancels an in-flight preset slide; band0 then holds still.
  assert_true(st.click("presets"))
  st.tick(100)
  let (b0x, b0y, b0w, b0h) = bounds_of(sess, "band0")
  assert_true(st.wheel(b0x + b0w / 2.0, b0y + b0h / 2.0, 0.0, 4.0))
  st.tick(200)
  let s1 = px_of(sess)
  st.tick(300)
  let s2 = px_of(sess)
  assert_eq(region_diff(s1, s2, 560, 700, (b0x, b0y, b0w, b0h), 2), 0)

  // Click on seek jumps immediately (upstream mouse-down capture behaviour).
  let (sx, sy, sw, sh) = bounds_of(sess, "seek")
  assert_true(st.click_at(sx + sw * 0.5, sy + sh / 2.0))
  assert_true(has_exact(sess, "02:00"))
  assert_true(has_exact(sess, "02:00/22:46"))
  assert_true(st.click_at(sx + sw * 0.25, sy + sh / 2.0))
  assert_true(has_exact(sess, "01:00"))
  assert_true(has_exact(sess, "01:00/22:46"))

  // Seek drag is relative to the jumped press value and seeks while dragging.
  // Binary-exact fractions: 0.125 + 0.375 = 0.5 -> 0.5 * 240s = 120s = 02:00.
  let sk_p0 = px_of(sess)
  let start_x = sx + sw * 0.125
  let end_x = sx + sw * 0.5
  assert_true(st.press(start_x, sy + sh / 2.0))
  assert_true(st.session().mouse_move(end_x, sy + sh / 2.0))
  assert_true(has_exact(sess, "02:00"))
  assert_true(st.release(end_x, sy + sh / 2.0))
  assert_true(region_diff(sk_p0, px_of(sess), 560, 700, bounds_of(sess, "seek"), 15) > 10)

  sess.free()
  @kit.text_sync()
}

///|
test "amp headless playlist edit, click vs dblclick and dock folding" {
  @ui.reset_runtime()
  let sess = amp_app().mount_headless(width=560, height=700, theme=demo_theme())
  let st = @demos.Story::new(sess, "_analysis/agent_amp/wb_sb4", 560, 700)
  st.tick(700)

  // Single click selects without playing; double-click plays that library track.
  assert_true(st.click("r3"))
  st.tick(120)
  assert_eq(color_rgb(sess, "r3"), (11, 74, 82))
  assert_eq(cur_lib_of(sess), 2)
  st.tick(600)
  assert_true(st.dblclick("r3"))
  st.tick(150)
  assert_eq(cur_lib_of(sess), 3)
  assert_eq(bg_rgb(sess, "state-icon"), (28, 155, 58))
  assert_true(has_exact(sess, "00:00"))
  let _ = st.key("v")

  // Playlist buttons: +FILE adds first missing library track; -FILE removes selected.
  assert_true(st.click("add"))
  assert_true(sess.bounds("r6") is Some(_))
  assert_true(has_exact(sess, "7. Saltwater Choir - Dial-Up Hymn"))
  assert_true(st.click("add"))
  assert_true(sess.bounds("r7") is Some(_))
  // Selection is on the just-added r7 (not current track) -> removable.
  assert_true(st.click("rem"))
  assert_true(sess.bounds("r7") is None)
  assert_true(st.click("shuf"))
  assert_true(st.click("sort"))
  // Sorted by title: Bad Signal(3), CRT Sunset(5), Dial-Up Hymn(6), Glass Arcade(1),
  // Low Tide Signal(0), Paper Lanterns(2), Pastel Riot(4).
  let order = [3, 5, 6, 1, 0, 2, 4]
  for i = 0; i < order.length(); i = i + 1 {
    let (rx, ry, _, _) = bounds_of(sess, "r" + order[i].to_string())
    assert_true(tol(rx, 30.0, 0.5))
    if i > 0 {
      let (_, prev_y, _, _) = bounds_of(sess, "r" + order[i - 1].to_string())
      assert_true(tol(ry - prev_y, 21.0, 0.5))
    }
  }
  assert_true(st.click("load"))
  assert_true(sess.bounds("r6") is None)
  for lib = 0; lib < 6; lib = lib + 1 {
    assert_true(sess.bounds("r" + lib.to_string()) is Some(_))
  }

  // Fold EQ: playlist transform translates up by 216px, pixels change, EQ stops
  // receiving hits; unfold restores the transform.
  let (_, py_before, _, _) = bounds_of(sess, "playlist-list")
  assert_true(tol(py_before, 472.0, 0.5))
  assert_true(tol(pl_ty(sess), 0.0, 0.01))
  let (onx, ony, onw, onh) = bounds_of(sess, "on")
  assert_eq(ring_rgb(sess, "on"), (43, 154, 165))
  let fold_px0 = px_of(sess)
  assert_true(st.click("eqb"))
  st.tick(300)
  assert_true(tol(pl_ty(sess), -216.0, 0.01))
  assert_eq(ring_rgb(sess, "eqb"), (90, 170, 178))
  assert_eq(ring_rgb(sess, "on"), (43, 154, 165))
  assert_true(region_diff(fold_px0, px_of(sess), 560, 700, (20.0, 220.0, 520.0, 250.0), 0) > 5000)
  // A click where EQ's ON button used to be must not toggle EQ (it is hidden).
  let _ = st.click_at(onx + onw / 2.0, ony + onh / 2.0)
  assert_eq(ring_rgb(sess, "on"), (43, 154, 165))
  assert_true(st.click("eqb"))
  st.tick(300)
  assert_true(tol(pl_ty(sess), 0.0, 0.01))
  assert_eq(ring_rgb(sess, "eqb"), (43, 154, 165))
  assert_true(st.click("on"))
  st.tick(150)
  assert_eq(ring_rgb(sess, "on"), (90, 170, 178))

  // Fold playlist with PL key and EJECT brings it back with reset list.
  assert_true(st.click("plb"))
  st.tick(150)
  assert_eq(ring_rgb(sess, "plb"), (90, 170, 178))
  assert_true(st.click("eject"))
  st.tick(150)
  assert_eq(ring_rgb(sess, "plb"), (43, 154, 165))
  assert_true(sess.bounds("r0") is Some(_))

  sess.free()
  @kit.text_sync()
}
