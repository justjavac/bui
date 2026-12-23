// White-box tests for the Dreamlog (`dream`) demo.

fn kbd(key : String) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=false,
    ctrl_key=false,
    shift_key=false,
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn same_tf_kind(a : @style.TransformFunc, b : @style.TransformFunc) -> Bool {
  match (a, b) {
    (@style.TransformFunc::Translate(_, _), @style.TransformFunc::Translate(_, _)) => true
    (@style.TransformFunc::TranslateX(_), @style.TransformFunc::TranslateX(_)) => true
    (@style.TransformFunc::TranslateY(_), @style.TransformFunc::TranslateY(_)) => true
    (@style.TransformFunc::Scale(_, _), @style.TransformFunc::Scale(_, _)) => true
    (@style.TransformFunc::ScaleX(_), @style.TransformFunc::ScaleX(_)) => true
    (@style.TransformFunc::ScaleY(_), @style.TransformFunc::ScaleY(_)) => true
    (@style.TransformFunc::Rotate(_), @style.TransformFunc::Rotate(_)) => true
    _ => false
  }
}

fn tf_funcs(st : Style) -> Array[@style.TransformFunc] {
  match st.transform {
    Some(t) => t.funcs
    None => []
  }
}

fn kf_tf_uniform(kf : @style.Keyframes) -> Bool {
  let n = kf.frames.length()
  if n == 0 {
    return false
  }
  let ref_funcs = tf_funcs(kf.frames[0].1)
  for i = 1; i < n; i = i + 1 {
    let fs = tf_funcs(kf.frames[i].1)
    if fs.length() != ref_funcs.length() {
      return false
    }
    for j = 0; j < fs.length(); j = j + 1 {
      if !same_tf_kind(fs[j], ref_funcs[j]) {
        return false
      }
    }
  }
  true
}

fn count_eq(texts : Array[String], needle : String) -> Int {
  let mut n = 0
  for t in texts {
    if t == needle {
      n = n + 1
    }
  }
  n
}

fn solid_bg(session : @ui.Session, id : String) -> (Int, Int, Int, Double) {
  match session.style_of(id) {
    Some(cs) =>
      match cs.bg_paint {
        @style.Paint::Solid(c) => (c.r, c.g, c.b, c.a)
        _ => (-1, -1, -1, 0.0)
      }
    None => (-1, -1, -1, 0.0)
  }
}

fn field_border_w(session : @ui.Session) -> Double {
  match session.style_of("field") {
    Some(cs) =>
      match cs.border.width.top {
        @style.Dim::Px(v) => v
        _ => -1.0
      }
    None => -1.0
  }
}

/// Returns `(R, G, B, A)` from premultiplied BGRA main raster bytes.
fn pixel_rgba(session : @ui.Session, w : Int, x : Int, y : Int) -> (Int, Int, Int, Int) {
  session.flush()
  match session.pixels() {
    Some(px) => {
      let o = (y * w + x) * 4
      (px[o + 2].to_int(), px[o + 1].to_int(), px[o].to_int(), px[o + 3].to_int())
    }
    None => (-1, -1, -1, -1)
  }
}

fn near(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.000001
}

///|
test "dream WORLD shader bytes, frames list and keyframe shapes" {
  @ui.reset_runtime()
  assert_eq(utf8_byte_len(WORLD), 10095)
  assert_eq(WORLD.length(), 10095)
  assert_true(WORLD.has_prefix("\nfloat hash(vec2 p)"))
  assert_true(WORLD.has_suffix("    return vec4(clamp(c, 0.0, 1.0), 1.0);\n}\n"))
  assert_true(WORLD.contains("vec4 effect(vec2 p) {"))
  assert_true(WORLD.contains("vec3 field(vec2 uv"))
  assert_true(WORLD.contains("vec3 pool(vec2 uv"))
  assert_true(WORLD.contains("vec3 eyes(vec3 c"))
  assert_true(WORLD.contains("vec3 place(float id"))
  assert_true(WORLD.contains("float blink = U[8];"))
  assert_true(WAVE == "are you still dreaming?")
  assert_eq(utf8_byte_len(WAVE), 23)

  let stills = frame_stills()
  let expected_names = ["field", "field-deep", "pool", "night", "crossing", "wake"]
  assert_eq(stills.length(), 6)
  for i = 0; i < 6; i = i + 1 {
    assert_eq(stills[i].0, expected_names[i])
    assert_eq(stills[i].1.length(), 11)
    assert_true(near(stills[i].1[0], 7.0))
    assert_true(near(stills[i].1[1], 0.32))
    assert_true(near(stills[i].1[2], 0.7))
    assert_true(near(stills[i].1[8], -1.0))
  }
  assert_true(near(stills[0].1[6], 0.42))
  assert_true(near(stills[1].1[6], 0.95))
  assert_true(near(stills[2].1[3], 1.0))
  assert_true(near(stills[3].1[3], 2.0))
  assert_true(near(stills[4].1[5], 0.45) && near(stills[4].1[4], 1.0))
  assert_true(near(stills[5].1[7], 0.15))

  assert_true(kf_tf_uniform(kf_bob(1.0)))
  assert_true(kf_tf_uniform(kf_winin(1.0)))
  assert_true(kf_tf_uniform(kf_rise("rise-x", 1.0)))
  assert_true(kf_tf_uniform(kf_pop(1.0)))
  assert_true(kf_tf_uniform(kf_nudge(1, 1.0)))
  assert_true(kf_tf_uniform(kf_wave("wave", 1.0)))
  assert_true(kf_tf_uniform(kf_nope(1.0)))
  assert_true(kf_tf_uniform(kf_swap("swap", 1.0)))
  assert_eq(kf_nope(1.0).frames.length(), 6)
  assert_eq(tf_funcs(kf_nope(1.0).frames[0].1).length(), 3)
  assert_eq(kf_sway().frames.length(), 2)
  let pop_frames = kf_pop(1.0).frames
  assert_true(near(pop_frames[1].0, 0.4))

  let session = dream_app().mount_headless(width=1280, height=720, theme=demo_theme())
  session.free()
  @kit.text_sync()
}

///|
test "dream pure motion, uniforms, fit and journal state machine" {
  @ui.reset_runtime()
  assert_true(near(crossing_tween(0.0).0, 0.0) && crossing_tween(0.0).1)
  assert_true(near(crossing_tween(0.2).0, 0.0) && crossing_tween(0.2).1)
  assert_true(near(crossing_tween(0.45).0, 0.0) && crossing_tween(0.45).1)
  assert_true(near(crossing_tween(0.8).0, 0.146446609407) && crossing_tween(0.8).1)
  assert_true(near(crossing_tween(1.15).0, 0.5) && crossing_tween(1.15).1)
  assert_true(near(crossing_tween(1.5).0, 0.853553390593) && crossing_tween(1.5).1)
  assert_true(near(crossing_tween(1.849).0, 0.999998741122) && crossing_tween(1.849).1)
  assert_true(near(crossing_tween(1.85).0, 1.0) && !crossing_tween(1.85).1)
  assert_true(near(crossing_tween(2.6).0, 1.0) && !crossing_tween(2.6).1)

  assert_true(near(fit_scale(1280.0, 720.0), 1.0))
  assert_true(near(fit_scale(640.0, 360.0), 0.5))
  assert_true(near(fit_scale(1600.0, 720.0), 1.0))
  assert_true(near(fit_scale(64.0, 64.0), 0.1))

  let m0 = initial_model()
  assert_true(near(m0.depth.value, 0.42))
  assert_eq(m0.mood, 1)
  assert_true(m0.lullaby)
  assert_eq(m0.entries.length(), 3)
  assert_eq(m0.opens, 0)

  let (mp, _) = update(m0, PointerMove(860.0, 180.0))
  assert_true(near(mp.pointer_x, 860.0) && near(mp.pointer_y, 180.0))
  let m_dt1 = { ..mp, last_s: 1.0, look_x: 640.0, look_y: 300.0 }
  let m_s1 = step_time(m_dt1, 1.1)
  assert_true(near(m_s1.look_x, 704.968620261883))
  assert_true(near(m_s1.look_y, 264.562570766246))
  // dt clamped to 0.1s on big clock jumps (upstream render dt clamp).
  let m_s5 = step_time(m_dt1, 6.0)
  assert_true(near(m_s5.look_x, m_s1.look_x))
  assert_true(near(m_s5.look_y, m_s1.look_y))

  // Uniform packing (Python reference: look uv (0.25, 0.25), touch uv (0.5, 0.5)).
  let u1 = world_floats(
    12.5,
    (320.0, 540.0),
    1,
    2,
    0.25,
    0.6,
    Some(10.0),
    Some((11.0, 640.0, 360.0)),
    (0.0, 0.0, 1280.0, 720.0),
  )
  let exp1 = [12.5, 0.25, 0.25, 1.0, 2.0, 0.25, 0.6, 2.5, 1.5, 0.5, 0.5]
  assert_eq(u1.length(), 11)
  for i = 0; i < 11; i = i + 1 {
    assert_true(near(u1[i], exp1[i]))
  }
  let u0 = world_floats(3.0, (0.0, 720.0), 0, 0, 0.0, 0.42, None, None, (0.0, 0.0, 1280.0, 720.0))
  assert_true(near(u0[1], 0.0) && near(u0[2], 0.0))
  assert_true(near(u0[7], -1.0) && near(u0[8], -1.0) && near(u0[9], 0.0) && near(u0[10], 0.0))

  // Door crossing: guard while animating, commit place at end, 3-place cycle.
  let d1 = open_door(m0, 0.0)
  assert_eq(d1.opens, 1)
  assert_eq(d1.next, 1)
  assert_true(d1.crossing_anim)
  let d_dup = open_door(d1, 0.3)
  assert_eq(d_dup.opens, 1)
  let d_mid = step_time(d1, 1.15)
  assert_true(near(d_mid.crossing_val, 0.5))
  assert_eq(d_mid.place, 0)
  let d_end = step_time(d1, 1.85)
  assert_true(!d_end.crossing_anim)
  assert_eq(d_end.place, 1)
  assert_true(near(d_end.crossing_val, 0.0))
  let d2 = open_door(d_end, 10.0)
  let d2_end = step_time(d2, 12.0)
  assert_eq(d2_end.place, 2)
  assert_eq(d2_end.next, 2)
  let d3_end = step_time(open_door(d2_end, 20.0), 22.0)
  assert_eq(d3_end.place, 0)
  assert_eq(d3_end.opens, 3)
  assert_eq(sign_text(0), "do not open")
  assert_eq(sign_text(3), "you've been here before")
  assert_eq(sign_text(9), "you've been here before")

  // Keep refuses blank draft with nudge, keeps trimmed entry at front capped at 5.
  let blank = { ..m0, draft: "   ", typing: true }
  let b1 = keep_dream(blank)
  assert_eq(b1.nudges, 1)
  assert_eq(b1.entries.length(), 3)
  assert_true(b1.typing)
  let typed_m = { ..m0, draft: "  lucid picnic  ", mood: 4, typing: true }
  let k1 = keep_dream(typed_m)
  assert_eq(k1.entries[0].text, "lucid picnic")
  assert_eq(k1.entries[0].mood, 4)
  assert_eq(k1.entries[0].when_text, "just now")
  assert_true(k1.entries[0].is_new)
  assert_true(!k1.entries[1].is_new)
  assert_true(k1.draft == "" && !k1.typing)
  assert_eq(m0.entries.length(), 3) // original model untouched
  let mut mk = m0
  for i = 0; i < 7; i = i + 1 {
    mk = keep_dream({ ..mk, draft: "dream " + i.to_string(), mood: i % 5 })
  }
  assert_eq(mk.entries.length(), 5)
  assert_eq(mk.entries[0].text, "dream 6")
  assert_eq(mk.entries[4].text, "dream 2")
  assert_eq(utf8_byte_len("é"), 2)

  // Key gating: global shortcuts outside typing, edit_text inside typing.
  assert_true(near(handle_key(m0, kbd("Up")).depth.value, 0.52))
  let m_up10 = { ..m0, depth: @demos.Dial::new(1.0) }
  assert_true(near(handle_key(m_up10, kbd("Up")).depth.value, 1.0))
  assert_eq(handle_key(m0, kbd("w")).wakes, 1)
  assert_true(handle_key(m0, kbd("space")).touch is Some(_))
  let md = handle_key(m0, kbd("d"))
  assert_eq(md.opens, 1)
  let mt = { ..m0, typing: true }
  let mt_w = handle_key(mt, kbd("w"))
  assert_eq(mt_w.wakes, 0)
  assert_eq(mt_w.draft, "w")
  let mt_esc = handle_key(mt, kbd("Escape"))
  assert_true(!mt_esc.typing)
  assert_eq(mt_esc.draft, "")
  assert_eq(nope_text(1), "you can't wake up yet")
  assert_eq(nope_text(2), "not yet.")
  assert_eq(nope_text(6), "you can't wake up yet")
  assert_eq(place_name(0), "the field")
  assert_eq(place_name(1), "the pool rooms")
  assert_eq(place_name(2), "the night field")

  let session = dream_app().mount_headless(width=1280, height=720, theme=demo_theme())
  session.free()
  @kit.text_sync()
}

///|
test "dream headless typing keep moods and keyboard mode gating" {
  @ui.reset_runtime()
  let session = dream_app().mount_headless(width=1280, height=720, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_dream/wb_journal", 1280, 720)
  s.tick(1500)
  assert_true(s.has_text("dreamlog.exe"))
  assert_true(s.has_text("sleep.exe"))
  assert_true(s.has_text("what did you dream about?"))
  assert_true(s.has_text("now: the field"))
  assert_true(s.has_text("42%"))

  // Exact CSS body / fallback colour on open sky pixel.
  let (pr, pg, pb, pa) = pixel_rgba(session, 1280, 5, 5)
  assert_true((pr - 255).abs() <= 2 && (pg - 214).abs() <= 2 && (pb - 236).abs() <= 2 && pa == 255)

  // Global keys work before field is clicked.
  let _ = s.key("Up")
  assert_true(s.has_text("52%"))
  let _ = s.key("Down")
  assert_true(s.has_text("42%"))
  let _ = s.key("w")
  assert_true(s.has_text("attempts to wake up: 1"))
  assert_true(s.has_text("you can't wake up yet"))
  s.tick(2700)
  assert_true(!s.has_text("you can't wake up yet"))

  // Empty keep refused: nudges -> keep id becomes keep1, nudge anim applied.
  let _ = s.click("keep0")
  s.tick(50)
  assert_true(session.bounds("keep0") is None)
  assert_true(session.bounds("keep1") is Some(_))
  assert_true(s.has_text("what did you dream about?"))
  assert_eq(count_eq(s.texts(), "just now"), 0)

  // Field click + typing; global letters swallowed into draft while typing.
  let _ = s.click("field")
  s.type_text("house with no doors")
  s.tick(200)
  assert_true(s.has_text("house with no doors"))
  assert_true((field_border_w(session) - 2.0).abs() < 0.05)
  let _ = s.key("d")
  assert_true(s.has_text("house with no doorsd"))
  assert_true(s.has_text("do not open"))
  assert_true(!s.has_text("again?"))
  let _ = s.key("w")
  assert_true(s.has_text("house with no doorsdw"))
  assert_true(s.has_text("attempts to wake up: 1"))
  assert_true(!s.has_text("attempts to wake up: 2"))
  let _ = s.key("Up")
  assert_true(s.has_text("42%"))
  let _ = s.key("BackSpace")
  assert_true(s.has_text("house with no doorsd"))
  assert_true(!s.has_text("house with no doorsdw"))

  // Escape leaves typing (draft stays); now "d" is the global door shortcut.
  let _ = s.key("Escape")
  s.tick(250)
  assert_true((field_border_w(session) - 1.5).abs() < 0.05)
  assert_true(s.has_text("house with no doorsd"))
  let _ = s.key("d")
  assert_true(s.has_text("again?"))
  assert_true(!s.has_text("do not open"))

  // Pick mood 4 (lost), re-focus field and press Return to keep.
  assert_true(s.click("mood4"))
  let _ = s.click("field")
  let _ = s.key("Return")
  s.tick(100)
  assert_eq(count_eq(s.texts(), "just now"), 1)
  assert_true(s.has_text("what did you dream about?"))

  // Mouse click on keep button keeps a second typed dream.
  let _ = s.click("field")
  s.type_text("second dream")
  let _ = s.click("keep1")
  s.tick(100)
  assert_eq(count_eq(s.texts(), "just now"), 2)
  assert_true(s.has_text("second dream"))
  assert_true(s.has_text("what did you dream about?"))

  session.free()
  @kit.text_sync()
}

///|
test "dream headless dial drag wheel wake door fold hover and sky click" {
  @ui.reset_runtime()
  let session = dream_app().mount_headless(width=1280, height=720, theme=demo_theme())
  let s = @demos.Story::new(session, "_analysis/agent_dream/wb_controls", 1280, 720)
  s.tick(1500)

  // Lullaby toggle changes .btn.on background (#cbb2ff <-> #fff) and EQ state.
  let (lr0, lg0, lb0, la0) = solid_bg(session, "lull")
  assert_true(lr0 == 203 && lg0 == 178 && lb0 == 255 && near(la0, 1.0))
  let _ = s.click("lull")
  s.tick(250)
  let (lr1, lg1, lb1, _) = solid_bg(session, "lull")
  assert_true(lr1 == 255 && lg1 == 255 && lb1 == 255)
  let _ = s.click("lull")
  s.tick(250)
  let (lr2, _, _, _) = solid_bg(session, "lull")
  assert_true(lr2 == 203)

  // Dial drag up by 90px (travel 220): 0.42 + 90/220 = 0.82909 -> "83%".
  let (x, y) = s.centre("depth")
  s.drag(x, y, x, y - 90.0)
  s.tick(50)
  assert_true(s.has_text("83%"))
  // Wheel dy=-4 -> -0.1 -> 0.72909 -> "73%"; wheel dy=40 -> +1 clamps to "100%".
  let _ = s.wheel(x, y, 0.0, -4.0)
  assert_true(s.has_text("73%"))
  let _ = s.wheel(x, y, 0.0, 40.0)
  assert_true(s.has_text("100%"))
  let _ = s.key("Down")
  assert_true(s.has_text("90%"))

  // Pointer capture: drag far outside dial and release; later moves do not drag.
  let _ = s.press(x, y)
  let _ = s.hover_at(x + 500.0, y + 200.0)
  let _ = s.release(x + 500.0, y + 200.0)
  let _ = s.hover_at(x, y - 60.0)
  s.tick(30)
  assert_true(s.has_text("0%"))

  // Wake button and W key cycle NOPE lines; auto-clears after 2.6s.
  let _ = s.click("wake")
  assert_true(s.has_text("attempts to wake up: 1"))
  assert_true(s.has_text("you can't wake up yet"))
  let _ = s.key("w")
  assert_true(s.has_text("attempts to wake up: 2"))
  assert_true(s.has_text("not yet."))
  s.tick(2700)
  assert_true(!s.has_text("not yet."))

  // Mood hover via .hover() -> white background; leave restores rgba(...,0.55).
  let _ = s.hover("mood2")
  assert_true(s.hovered() == Some("mood2"))
  s.tick(250)
  let (_, _, _, ma_hov) = solid_bg(session, "mood2")
  assert_true(near(ma_hov, 1.0))
  let _ = s.hover_at(640.0, 560.0)
  s.tick(250)
  let (_, _, _, ma_off) = solid_bg(session, "mood2")
  assert_true((ma_off - 0.55).abs() < 0.03)

  // Door hover hit target is #door itself.
  let _ = s.hover("door")
  assert_true(s.hovered() == Some("door"))

  // Door click, re-click guard during crossing, then full crossings cycle places.
  let _ = s.click("door")
  assert_true(s.has_text("again?"))
  assert_true(!s.has_text("do not open"))
  let _ = s.click("door")
  assert_true(s.has_text("again?"))
  assert_true(!s.has_text("it's warmer in there"))
  s.tick(2600)
  assert_true(s.has_text("now: the pool rooms"))
  assert_true(!s.has_text("now: the field"))
  let _ = s.click("door")
  assert_true(s.has_text("it's warmer in there"))
  s.tick(2600)
  assert_true(s.has_text("now: the night field"))
  let _ = s.click("door")
  assert_true(s.has_text("you've been here before"))
  s.tick(2600)
  assert_true(s.has_text("now: the field"))

  // Fold window 0 via x0: "+" label and white field pixels replaced by world bg.
  let fb = session.bounds("field").unwrap()
  let sx = (fb.0 + 7.0).to_int()
  let sy = (fb.1 + fb.3 / 2.0).to_int()
  let (wr0, wg0, wb0, _) = pixel_rgba(session, 1280, sx, sy)
  assert_true(wr0 == 255 && wg0 == 255 && wb0 == 255)
  let _ = s.click("x0")
  s.tick(500)
  assert_true(s.has_text("+"))
  let (wr1, wg1, wb1, _) = pixel_rgba(session, 1280, sx, sy)
  assert_true((wr1 - 255).abs() <= 2 && (wg1 - 214).abs() <= 3 && (wb1 - 236).abs() <= 3)
  let _ = s.click("x0")
  s.tick(500)
  assert_true(!s.has_text("+"))
  let (wr2, wg2, wb2, _) = pixel_rgba(session, 1280, sx, sy)
  assert_true(wr2 == 255 && wg2 == 255 && wb2 == 255)

  // Sky click on #bg reaches world canvas, clears typing and sets touch uniform state.
  let _ = s.click("field")
  s.tick(250)
  assert_true((field_border_w(session) - 2.0).abs() < 0.05)
  let _ = s.click_at(640.0, 160.0)
  s.tick(250)
  assert_true((field_border_w(session) - 1.5).abs() < 0.05)
  let _ = s.key("space")
  s.tick(50)

  session.free()
  @kit.text_sync()
}
