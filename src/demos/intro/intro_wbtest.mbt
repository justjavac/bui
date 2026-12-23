// White-box tests for the intro demo.

fn near(a : Double, b : Double, tol : Double) -> Bool {
  (a - b).abs() < tol
}

///|
test "intro constants, typing schedule, spring and swipe math" {
  @ui.reset_runtime()
  assert_eq(METAL.length(), 1296)
  assert_true(METAL.has_prefix("\nfloat chrome(float x)"))
  assert_true(METAL.contains("vec4 effect(vec2 p)"))
  assert_true(METAL.contains("U[3]"))
  assert_eq(CMD, "npx start @maraoki")
  assert_eq(CMD.length(), 18)
  assert_eq(lines().length(), 9)
  assert_eq(projects().length(), 10)
  assert_eq(stats().length(), 4)

  assert_true(near(line_at(0), 0.0, 0.000001))
  assert_true(near(line_at(3), 0.36, 0.000001))
  assert_true(near(line_at(4), 0.6, 0.000001))
  assert_true(near(line_at(8), 1.48, 0.000001))
  assert_true(near(RUN, 2.08, 0.000001))
  assert_true(near(LEAVE, 1.1, 0.000001))

  // Python reference: 1.0 + sum_{i<k}(0.045 + 0.07 * abs(fract(sin(i*12.9898)*43758.547)))
  assert_true(near(typed_at(0), 1.0, 0.000001))
  assert_true(near(typed_at(1), 1.045, 0.000001))
  assert_true(near(typed_at(5), 1.359130360671, 0.00005))
  assert_true(near(typed_at(10), 1.750771905583, 0.00005))
  assert_true(near(typed_at(18), 2.322787332361, 0.00005))
  for k = 0; k < 18; k = k + 1 {
    assert_true(typed_at(k + 1) > typed_at(k))
  }

  // BK_spring_settle / BK_spring_eval references for stiffness=210, damping=26, mass=1.
  assert_true(near(spring_settle(0.0, 1.0, 0.0), 0.4693139003, 0.00001))
  let (p05, v05) = spring_eval(0.0, 1.0, 0.0, 0.05)
  assert_true(near(p05, 0.17091881, 0.000001))
  assert_true(near(v05, 5.38831744, 0.000001))
  let (p10, v10) = spring_eval(0.0, 1.0, 0.0, 0.1)
  assert_true(near(p10, 0.45088135, 0.000001))
  assert_true(near(v10, 5.34002392, 0.000001))
  let (p15, v15) = spring_eval(0.0, 1.0, 0.0, 0.15)
  assert_true(near(p15, 0.68175389, 0.000001))
  assert_true(near(v15, 3.82367541, 0.000001))
  let (pi, vi) = spring_eval(0.45088135, 2.0, 5.34002392, 0.1)
  assert_true(near(pi, 1.28513985, 0.000001))
  assert_true(near(vi, 7.67410286, 0.000001))

  // Swipe release: threshold 40 design px, step 300 px, capped at 3 panels.
  assert_true(near(swipe_release_target(2.3, -350.0), 4.0, 0.000001))
  assert_true(near(swipe_release_target(2.3, -20.0), 2.0, 0.000001))
  assert_true(near(swipe_release_target(1.0, -1000.0), 4.0, 0.000001))
  assert_true(near(swipe_release_target(5.2, 250.0), 4.0, 0.000001))

  // Active index wrap-around and shortest-path neighbour offset.
  assert_eq(active_index(0.0), 0)
  assert_eq(active_index(9.6), 0)
  assert_eq(active_index(-1.0), 9)
  assert_eq(active_index(-0.6), 9)
  assert_true(near(rem_euclid(-4.5, 10.0), 5.5, 0.000001))

  // approach / exponential follow reference.
  assert_true(near(@demos.approach(0.0, 100.0, 9.0, 0.1), 59.34303402594, 0.000001))
  assert_true(near(@demos.approach(0.0, 100.0, 9.0, 0.05), 36.23718483782, 0.000001))

  // Grab threshold: 3 window px before held becomes true.
  let g0 = { from: 100.0, start: 0.0, held: false }
  let (g1, d1) = grab_moved(g0, 102.5, 1.0)
  assert_true(!g1.held && d1 is None)
  let (g2, d2) = grab_moved(g1, 104.0, 1.0)
  assert_true(g2.held)
  match d2 {
    Some(dx) => assert_true(near(dx, 4.0, 0.000001))
    None => assert_true(false)
  }
  @kit.text_sync()
}

///|
test "intro state machine phases, scroll follow, spring interruption, auto advance" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_eq(typed_count(m0.intro, m0.started, 1.0), 0)
  let mid_n = typed_count(m0.intro, 0.0, 1.2)
  assert_true(mid_n > 0 && mid_n < 18)
  assert_eq(typed_count(m0.intro, 0.0, 3.0), 18)

  // Escape skips straight towards the page; scroll and keys blocked before done.
  let m_esc = update_at(m0, KeyPressed("Escape", false), 0.5)
  assert_true(m_esc.intro is Leaving(_))
  let m_esc_wheel = update_at(m_esc, Wheel(200.0), 0.6)
  assert_eq(m_esc_wheel.scroll, 0.0)
  let m_esc_right = update_at(m_esc_wheel, KeyPressed("Right", false), 0.7)
  assert_eq(m_esc_right.steps, 0)
  let m_esc_done = update_at(m_esc_right, Frame, 0.5 + 1.2)
  assert_true(intro_is_done(m_esc_done.intro))

  // Ready -> Return -> Running -> Leaving -> Done.
  let m_ready = update_at(m0, Frame, 2.4)
  assert_true(m_ready.intro is Ready(_))
  let m_run = update_at(m_ready, KeyPressed("Return", false), 2.5)
  assert_true(m_run.intro == Running(2.5))
  let m_run2 = update_at(m_run, RunIntro, 2.6)
  assert_true(m_run2.intro == m_run.intro)
  let m_leave = update_at(m_run2, Frame, 2.5 + 2.2)
  assert_true(m_leave.intro is Leaving(_))
  let l_t = match m_leave.intro {
    Leaving(l) => l
    _ => 0.0
  }
  let m_done = update_at(m_leave, Frame, l_t + 1.2)
  assert_true(intro_is_done(m_done.intro))

  // Wheel only scrolls once done; scroll target clamps to PAGE_H - fit.h = 860.
  let m_sc0 = update_at(m_done, Wheel(500.0), m_done.now_s + 0.1)
  assert_true(m_sc0.scroll > 0.0 && m_sc0.shown > 0.0 && m_sc0.shown < m_sc0.scroll)
  let mut m_sc = m_sc0
  for i = 0; i < 8; i = i + 1 {
    m_sc = update_at(m_sc, Wheel(180.0), m_sc.now_s + 0.06)
  }
  assert_true(near(m_sc.scroll, 860.0, 0.001))
  for i = 0; i < 20; i = i + 1 {
    m_sc = update_at(m_sc, Frame, m_sc.now_s + 0.1)
  }
  assert_true(near(m_sc.shown, 860.0, 1.0))

  // Keys when done: Down +120, Next/space +520, Up -120, PageUp ("Prior") -520.
  let m_k0 = { ..m_sc, scroll: 200.0, shown: 200.0 }
  assert_true(near(update_at(m_k0, KeyPressed("Down", false), m_k0.now_s).scroll, 320.0, 0.001))
  assert_true(near(update_at(m_k0, KeyPressed("Next", false), m_k0.now_s).scroll, 720.0, 0.001))
  assert_true(near(update_at(m_k0, KeyPressed("space", false), m_k0.now_s).scroll, 720.0, 0.001))
  assert_true(near(update_at(m_k0, KeyPressed("Up", false), m_k0.now_s).scroll, 80.0, 0.001))
  assert_true(near(update_at(m_k0, KeyPressed("Prior", false), m_k0.now_s).scroll, 0.0, 0.001))

  // Carousel spring: interruption inherits velocity and caption swaps on active cross.
  let m_car = { ..init_model(), intro: Done(0.0), scroll: 0.0, shown: 0.0 }
  let mk1 = update_at(m_car, KeyPressed("Right", false), 10.0)
  assert_true(near(mk1.pos_to, 1.0, 0.000001))
  assert_true(mk1.pos_animating && mk1.steps == 1)
  let mk1b = update_at(mk1, Frame, 10.12)
  assert_true(near(mk1b.pos, 0.55240906, 0.0001))
  assert_eq(mk1b.caption_idx, 1)
  assert_true(near(mk1b.caption_t, 10.109405226633, 0.00001))
  let mk2 = update_at(mk1b, KeyPressed("Right", false), 10.15)
  assert_true(near(mk2.pos_to, 2.0, 0.000001))
  assert_true(mk2.pos_v0 > 3.0 && mk2.pos_v0 < 4.5)
  let mk3 = update_at(mk2, Frame, 11.2)
  assert_true(!mk3.pos_animating)
  assert_eq(mk3.caption_idx, 2)

  // Auto-advance every 3.5 s once scrolled into view, suppressed on hover or drag.
  let m_auto_base = {
    ..init_model(),
    intro: Done(0.0),
    scroll: 860.0,
    shown: 860.0,
    now_s: 20.0,
    last: 20.0,
    stepped: 20.0,
  }
  let m_auto_hover = { ..m_auto_base, hover: true }
  let m_ah = update_at(m_auto_hover, Frame, 24.0)
  assert_eq(m_ah.steps, 0)
  let m_a_idle = update_at({ ..m_ah, hover: false }, Frame, 24.1)
  assert_eq(m_a_idle.steps, 1)
  @kit.text_sync()
}

///|
test "intro headless terminal typing, run button, transcript and hero stats" {
  @ui.reset_runtime()
  let app = intro_app()
  let sess = app.mount_headless(width=1280, height=800, theme=demo_theme())
  let s = @demos.Story::new(sess, "_analysis/agent_intro/wb_sb", 1280, 800)
  assert_true(s.has_text("mara@oki ~ zsh"))
  assert_true(s.has_text("Skip intro · esc"))
  assert_true(!s.has_text("Press"))
  match sess.pixels() {
    Some(px) => {
      let o = (20 * 1280 + 20) * 4
      assert_true(px[o + 2].to_int() < 25) // R: dark cover
      assert_true(px[o].to_int() < 25) // B
      assert_eq(px[o + 3].to_int(), 255)
    }
    None => assert_true(false)
  }

  // Mid-typing: partial command only, hint not yet shown.
  s.tick(1300)
  assert_true(s.has_text("npx"))
  assert_true(!s.has_text("npx start @maraoki"))

  // Ready: full command, hint with kbd and Run button.
  s.tick(1200)
  assert_true(s.has_text("npx start @maraoki"))
  assert_true(s.has_text("return"))
  assert_true(s.has_text("Run"))
  assert_true(s.markup().contains("data-intro=\"ready\""))

  // Click Run after hint entrance settles.
  s.tick(1300)
  assert_true(s.click("run"))
  assert_true(!s.has_text("return"))
  assert_true(s.has_text("Need to install"))
  assert_true(s.markup().contains("data-intro=\"running\""))

  s.tick(1600)
  assert_true(s.has_text("maraoki.design"))
  s.tick(1000)
  assert_true(s.markup().contains("data-intro=\"leaving\""))
  assert_true(!s.has_text("Skip intro · esc"))
  assert_true(s.has_text("mara@oki ~ zsh"))
  s.tick(1200)
  assert_true(s.markup().contains("data-intro=\"done\""))
  assert_true(!s.has_text("mara@oki ~ zsh"))
  assert_true(s.has_text("Hello, I'm Mara."))

  // Stats count up and settle at exact values.
  s.tick(2000)
  assert_true(s.has_text("12+"))
  assert_true(s.has_text("05"))
  assert_true(s.has_text("14"))
  assert_true(s.has_text("#3"))
  assert_true(s.has_text("1 / 10"))

  // Scroll down to the projects, then click next/prev at their visual positions.
  for i = 0; i < 8; i = i + 1 {
    let _ = s.wheel(640.0, 400.0, 0.0, 180.0)
    s.tick(60)
  }
  for i = 0; i < 12; i = i + 1 {
    s.tick(100)
  }
  assert_true(s.has_text("Launched & building"))
  let active_before = markup_num(s.markup(), "active")
  let (nx, ny) = screen_centre(s, "next")
  assert_true(ny > 600.0 && ny < 780.0)
  assert_true(s.click_at(nx, ny))
  s.tick(600)
  assert_eq(markup_num(s.markup(), "active"), ((active_before.to_int() + 1) % 10).to_double())
  let (px, py) = screen_centre(s, "prev")
  assert_true(s.click_at(px, py))
  s.tick(600)
  assert_eq(markup_num(s.markup(), "active"), active_before)
  assert_true(markup_num(s.markup(), "steps") >= 2.0)

  sess.free()
  @kit.text_sync()

  // Skip button click + Escape no-op after done.
  @ui.reset_runtime()
  let sess2 = intro_app().mount_headless(width=1280, height=800, theme=demo_theme())
  let s2 = @demos.Story::new(sess2, "_analysis/agent_intro/wb_sb2", 1280, 800)
  assert_true(s2.click("skip"))
  assert_true(s2.markup().contains("data-intro=\"leaving\""))
  s2.tick(1200)
  assert_true(s2.markup().contains("data-intro=\"done\""))
  let _ = s2.key("Escape")
  assert_true(s2.markup().contains("data-intro=\"done\""))
  sess2.free()
  @kit.text_sync()
}

///|
test "intro headless wheel, drag release outside row, shift wheel, hover pause, fling" {
  @ui.reset_runtime()
  let sess = intro_app().mount_headless(width=1280, height=800, theme=demo_theme())
  let s = @demos.Story::new(sess, "_analysis/agent_intro/wb_sb3", 1280, 800)

  // Return immediately from Typing runs transcript; then reach Done.
  assert_true(s.key("Return"))
  assert_true(s.markup().contains("data-intro=\"running\""))
  s.tick(2200)
  s.tick(1200)
  assert_true(s.markup().contains("data-intro=\"done\""))

  // Wheel scrolls page target by dy pixels and shown follows; max 860.
  let _ = s.hover_at(640.0, 400.0)
  for i = 0; i < 8; i = i + 1 {
    let _ = s.wheel(640.0, 400.0, 0.0, 180.0)
    s.tick(60)
  }
  assert_true(near(markup_num(s.markup(), "scroll"), 860.0, 0.01))
  assert_true(markup_num(s.markup(), "shown-px") > 780.0)
  for i = 0; i < 10; i = i + 1 {
    s.tick(100)
  }

  // Colourful product panel gradients are painted in the carousel band, and the
  // page background around them is exact #f3f3f1.
  let (rx, ry) = screen_centre(s, "row")
  let row_visual_top = ry - 190.0
  let px_frame = sess.pixels().unwrap()
  let mut colorful = 0
  for yy = row_visual_top.to_int() + 40; yy < row_visual_top.to_int() + 340; yy = yy + 4 {
    for xx = 420; xx < 860; xx = xx + 4 {
      let o = (yy * 1280 + xx) * 4
      let r = px_frame[o + 2].to_int()
      let g = px_frame[o + 1].to_int()
      let b = px_frame[o].to_int()
      let mx = r.max(g).max(b)
      let mn = r.min(g).min(b)
      if mx - mn > 45 {
        colorful = colorful + 1
      }
    }
  }
  assert_true(colorful > 200)
  let o_bg = (760 * 1280 + 40) * 4
  assert_eq(px_frame[o_bg + 2].to_int(), 243)
  assert_eq(px_frame[o_bg + 1].to_int(), 243)
  assert_eq(px_frame[o_bg].to_int(), 241)

  // Carousel drag: press, move, move far outside row, release outside row.
  let pos_start = markup_num(s.markup(), "pos")
  assert_true(s.press(rx, ry))
  assert_eq(markup_num(s.markup(), "grab"), 1.0)
  let _ = sess.mouse_move(rx - 90.0, ry)
  assert_true(near(markup_num(s.markup(), "pos"), pos_start + 0.3, 0.02))
  let out_x = rx - 260.0
  let out_y = 30.0
  let _ = sess.mouse_move(out_x, out_y)
  assert_eq(markup_num(s.markup(), "grab"), 1.0)
  assert_true(near(markup_num(s.markup(), "pos"), pos_start + 260.0 / 300.0, 0.02))
  let steps_before_drag = markup_num(s.markup(), "steps")
  let _ = sess.release(out_x, out_y)
  assert_eq(markup_num(s.markup(), "grab"), 0.0)
  assert_eq(markup_num(s.markup(), "steps"), steps_before_drag + 1.0)
  s.tick(800)
  let pos_settled = markup_num(s.markup(), "pos")
  assert_true(near(pos_settled, round_d(pos_settled), 0.01))

  // Hover over row pauses auto-advance; leaving resumes it.
  let _ = s.hover_at(rx, ry)
  assert_eq(markup_num(s.markup(), "hover"), 1.0)
  let steps_h = markup_num(s.markup(), "steps")
  s.tick(4000)
  assert_eq(markup_num(s.markup(), "steps"), steps_h)
  let _ = s.hover_at(5.0, 5.0)
  assert_eq(markup_num(s.markup(), "hover"), 0.0)
  s.tick(30)
  assert_eq(markup_num(s.markup(), "steps"), steps_h + 1.0)

  // Shift + wheel on row steps carousel once (220 ms throttle) without page scroll.
  let _ = s.hover_at(rx, ry)
  let steps_sw = markup_num(s.markup(), "steps")
  let scroll_sw = markup_num(s.markup(), "scroll")
  assert_true(sess.key("", "Shift", 1))
  let _ = s.wheel(rx, ry, 0.0, 120.0)
  assert_eq(markup_num(s.markup(), "steps"), steps_sw + 1.0)
  assert_true(near(markup_num(s.markup(), "scroll"), scroll_sw, 0.001))
  let _ = s.wheel(rx, ry, 0.0, 120.0) // throttled within 220 ms
  assert_eq(markup_num(s.markup(), "steps"), steps_sw + 1.0)
  assert_true(sess.key_up("", "Shift", 0))

  // Non-shift wheel over row bubbles to page scroll (handled on row).
  let _ = s.wheel(rx, ry, 0.0, -180.0)
  assert_eq(markup_num(s.markup(), "steps"), steps_sw + 1.0)
  assert_true(near(markup_num(s.markup(), "scroll"), scroll_sw - 180.0, 0.01))

  // Page drag outside row: moves scroll immediately, release outside ends grab + fling.
  s.tick(400)
  let (_, rb_y, _, rb_h) = s.bounds("row")
  let page_x = 30.0
  let page_y = if rb_y > 200.0 { 100.0 } else { rb_y + rb_h + 30.0 }
  let _ = s.hover_at(page_x, page_y)
  assert_true(s.press(page_x, page_y))
  assert_eq(markup_num(s.markup(), "page-grab"), 1.0)
  let _ = sess.mouse_move(page_x, page_y - 40.0)
  s.tick(50)
  let _ = sess.mouse_move(page_x, page_y - 120.0)
  let scroll_during = markup_num(s.markup(), "scroll")
  assert_true(scroll_during > 0.0)
  let _ = sess.release(30.0, 100.0) // release elsewhere in window
  assert_eq(markup_num(s.markup(), "page-grab"), 0.0)
  let scroll_after_release = markup_num(s.markup(), "scroll")
  assert_true(scroll_after_release > scroll_during) // fling impulse carried on
  for i = 0; i < 6; i = i + 1 {
    s.tick(100)
  }
  let shown_final = markup_num(s.markup(), "shown-px")
  let scroll_final = markup_num(s.markup(), "scroll")
  assert_true(near(shown_final, scroll_final, 2.0))

  sess.free()
  @kit.text_sync()
}
