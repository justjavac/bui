// White-box tests for the Gambit two-pass noir chess demo.

fn close_to(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.001
}

///|
test "gambit pose curves and uniform slots" {
  assert_true(slam(-1.0) == 0.0)
  assert_true(slam(0.0) == 0.0)
  assert_true(close_to(slam(0.11), 0.3375))
  assert_true(close_to(slam(0.22), 0.45))
  assert_true(close_to(slam(0.34), -0.259092155))
  assert_true(settle(-1.0) == 0.0)
  assert_true(close_to(settle(0.11), 0.161382017))
  assert_true(close_to(settle(1.0), 0.798103482))
  assert_true(topple(0.33) == 0.0)
  assert_true(topple(0.34) == 0.0)
  assert_true(close_to(topple(0.42), 0.036281179))
  assert_true(close_to(topple(0.76), 1.0))
  assert_true(close_to(topple(4.0), 1.0))
  assert_true(close_to(topple(5.0), 0.629910156))
  assert_true(topple(6.0) == 0.0)

  // age < 0 (no move yet; camera intro dolly at t=0 and t=1.2)
  let u0 = pose_at(0.0, -1.0)
  assert_eq(u0.length(), N_SLOTS)
  assert_eq(N_SLOTS, 55)
  assert_true(close_to(u0[S_SHOCK], -1.0))
  assert_true(close_to(u0[S_FLASH], 0.0))
  assert_true(close_to(u0[S_QX], -0.5))
  assert_true(close_to(u0[S_QY], 1.55))
  assert_true(close_to(u0[S_QZ], -1.55))
  assert_true(close_to(u0[S_QC], 0.985584767))
  assert_true(close_to(u0[S_QS], 0.169182349))
  assert_true(close_to(u0[S_QYC], 1.0))
  assert_true(close_to(u0[S_QYS], 0.0))
  assert_true(close_to(u0[S_BC], 0.852524522))
  assert_true(close_to(u0[S_BS], 0.522687229))
  assert_true(close_to(u0[S_C0Y], 1.55))
  assert_true(close_to(u0[S_C1Y], 1.134557846))
  assert_true(close_to(u0[S_C2Y], 0.564591850))
  assert_true(close_to(u0[S_C0S], 0.479425539))
  assert_true(close_to(u0[S_C0YS], 0.0))
  assert_true(close_to(u0[S_C2YC], 1.0))
  assert_true(close_to(u0[S_CY], 2.7))
  assert_true(close_to(u0[S_CZ], -9.2))
  assert_true(close_to(u0[S_MARCH], 72.0))
  assert_true(close_to(u0[S_REFLECT], 28.0))
  assert_true(close_to(u0[S_SHADOWS], 14.0))
  assert_true(close_to(u0[S_BOUNCES], 2.0))
  assert_true(close_to(u0[S_TAPS], 4.0))
  assert_true(close_to(u0[S_LX] * u0[S_LX] + u0[S_LY] * u0[S_LY] + u0[S_LZ] * u0[S_LZ], 1.0))

  let u_intro = pose_at(1.2, -1.0)
  assert_true(close_to(u_intro[S_CY], 2.565809703))
  assert_true(close_to(u_intro[S_CZ], -8.330661858))

  // lift phase (0 < age < 0.22)
  let u_lift = pose_at(9.2, 0.2)
  assert_true(close_to(u_lift[S_SHOCK], -1.0))
  assert_true(close_to(u_lift[S_FLASH], 0.0))
  assert_true(close_to(u_lift[S_QY], 1.902262071))
  assert_true(close_to(u_lift[S_QC], 0.992938005))
  assert_true(close_to(u_lift[S_QS], 0.118634385))

  // exact impact (age == IMPACT): shock starts at 0, flash peaks at 1
  let u_imp = pose_at(9.34, 0.34)
  assert_true(close_to(u_imp[S_SHOCK], 0.0))
  assert_true(close_to(u_imp[S_FLASH], 1.0))
  assert_true(close_to(u_imp[S_QY], 1.199787940))

  // post-impact slam & pawn knocked over (topple curve)
  let u_hit = pose_at(9.4, 0.4)
  assert_true(close_to(u_hit[S_SHOCK], 0.06))
  assert_true(close_to(u_hit[S_FLASH], 0.657046820))
  assert_true(close_to(u_hit[S_QY], 1.121084468))
  assert_true(close_to(u_hit[S_BC], 0.858375569))
  assert_true(close_to(u_hit[S_BS], 0.513021814))

  let u_fallen = pose_at(10.3, 1.3)
  assert_true(close_to(u_fallen[S_SHOCK], 0.96))
  assert_true(close_to(u_fallen[S_BC], 0.268787772))
  assert_true(close_to(u_fallen[S_BS], 0.963199426))
  assert_true(close_to(u_fallen[S_C2YC], -0.666472652))

  // recovered after 4s+ (topple back to 0, settle near 1)
  let u_after = pose_at(15.0, 6.0)
  assert_true(close_to(u_after[S_SHOCK], 5.66))
  assert_true(close_to(u_after[S_QY], 1.642260425))
  assert_true(close_to(u_after[S_BC], 0.826213656))
  assert_true(close_to(u_after[S_BS], 0.563356899))

  assert_true(move_age(None, 5.0) == -1.0)
  assert_true(move_age(Some(2.0), 5.0) == 3.0)
}

///|
test "gambit shader sources and defines byte lengths" {
  assert_eq(NOISE.length(), 475)
  assert_eq(NOISE.length(), 475)
  assert_eq(SCENE.length(), 11746)
  assert_eq(COMPOSITE.length(), 2527)
  assert_eq(slot_names().length(), 55)
  let defines = shader_defines()
  assert_eq(defines.length(), 982)
  assert_eq(defines.length(), 982)
  assert_true(defines.has_prefix("#define T U[0]\n#define SHOCK U[1]\n#define FLASH U[2]\n"))
  assert_true(defines.has_suffix("#define BOUNCES U[53]\n#define TAPS U[54]\n"))

  let s_glsl = scene_glsl()
  let c_glsl = composite_glsl()
  assert_eq(s_glsl.length(), 13203)
  assert_eq(c_glsl.length(), 3984)
  assert_true(s_glsl.contains("#define TAPS U[54]\n\nfloat hash(vec2 p)"))
  assert_true(s_glsl.contains("    return s;\n}\n\nfloat smin("))
  assert_true(s_glsl.contains("vec4 effect(vec2 p)"))
  assert_true(c_glsl.contains("#define TAPS U[54]\n\nfloat hash(vec2 p)"))
  assert_true(c_glsl.contains("    return s;\n}\n\nfloat halftone("))
  assert_true(c_glsl.contains("input_raw(0,"))
  assert_true(c_glsl.contains("vec4 effect(vec2 p)"))
}

///|
test "gambit headless render, click move and frames output" {
  @ui.reset_runtime()
  let session = gambit_app().mount_headless(
    width=1280,
    height=720,
    theme=demo_theme(),
  )
  session.tick(16)
  match session.bounds("gambit-scene") {
    Some(b) => {
      assert_true(b.0.abs() < 0.01)
      assert_true(b.1.abs() < 0.01)
      assert_true(close_to(b.2, 1280.0))
      assert_true(close_to(b.3, 720.0))
    }
    None => fail("gambit-scene canvas missing")
  }
  assert_true(session.markup().contains("data-moved=\"none\""))
  let idle_px = session.pixels().unwrap()
  assert_eq(idle_px.length(), 1280 * 720 * 4)
  // Software-raster fallback paints a rich noir chess scene, not a flat square.
  let mut bright = 0
  let mut dark = 0
  for yy = 20; yy < 700; yy = yy + 10 {
    for xx = 20; xx < 1260; xx = xx + 10 {
      let o = (yy * 1280 + xx) * 4
      let r = idle_px[o + 2].to_int()
      if r > 170 {
        bright = bright + 1
      } else if r < 25 {
        dark = dark + 1
      }
    }
  }
  assert_true(bright > 120 && dark > 500)

  // Pure update transitions and real click path through Session.
  let base = init_model()
  let (m_clicked, _) = update(base, Clicked)
  assert_true(m_clicked.moved is Some(_))
  assert_true(session.click(640.0, 360.0))
  session.flush()
  let mark1 = session.markup()
  assert_true(!mark1.contains("data-moved=\"none\""))
  session.tick(200)
  // Trigger another move's impact window and check pixels change visibly.
  session.tick(140)
  let _ = session.click(640.0, 360.0)
  session.tick(360)
  let impact_px = session.pixels().unwrap()
  assert_true(impact_px != idle_px)
  assert_true(session.click(300.0, 500.0))
  session.flush()
  let mark2 = session.markup()
  assert_true(mark1 != mark2)
  session.tick(1200)
  session.free()
  @kit.text_sync()

  render_frames("_analysis/agent_gambit/wb_frames")
  for name in ["intro", "t09", "lift", "impact", "fallen", "after"] {
    assert_true(
      @demos.file_exists("_analysis/agent_gambit/wb_frames/" + name + ".png"),
    )
  }
  @ui.reset_runtime()
}
