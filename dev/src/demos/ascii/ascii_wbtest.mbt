// Whitebox tests for the ASCII Field demo port.

fn ref_clamp(x : Double, lo : Double, hi : Double) -> Double {
  if x < lo {
    lo
  } else if x > hi {
    hi
  } else {
    x
  }
}

fn ref_smooth(e0 : Double, e1 : Double, x : Double) -> Double {
  let t = ref_clamp((x - e0) / (e1 - e0), 0.0, 1.0)
  t * t * (3.0 - 2.0 * t)
}

fn ref_hash21(px : Double, py : Double) -> Double {
  let x = (px * 0.1031) - @math.floor(px * 0.1031)
  let y = (py * 0.1031) - @math.floor(py * 0.1031)
  let d = x * (y + 33.33) + y * (x + 33.33) + x * (x + 33.33)
  let s = (x + d) + (y + d)
  let z = x + d
  s * z - @math.floor(s * z)
}

fn ref_noise(px : Double, py : Double) -> Double {
  let ix = @math.floor(px)
  let iy = @math.floor(py)
  let fx = px - ix
  let fy = py - iy
  let a = ref_hash21(ix, iy)
  let b = ref_hash21(ix + 1.0, iy)
  let c = ref_hash21(ix, iy + 1.0)
  let d = ref_hash21(ix + 1.0, iy + 1.0)
  let ux = fx * fx * (3.0 - 2.0 * fx)
  let uy = fy * fy * (3.0 - 2.0 * fy)
  (a + (b - a) * ux) + (c - a) * uy * (1.0 - ux) + (d - b) * ux * uy
}

fn ref_fbm(px0 : Double, py0 : Double) -> Double {
  let mut v = 0.0
  let mut a = 0.5
  let mut x = px0
  let mut y = py0
  for _i = 0; _i < 5; _i = _i + 1 {
    v = v + a * ref_noise(x, y)
    x = x * 2.05
    y = y * 2.05
    a = a * 0.5
  }
  v
}

fn ref_mix(a : Double, b : Double, t : Double) -> Double {
  a * (1.0 - t) + b * t
}

/// Direct line-by-line GLSL `effect(p)` evaluation (`p` in box-local px).
fn ref_effect_rgb(
  px : Double,
  py : Double,
  bw : Double,
  bh : Double,
  floats : Array[Double]
) -> (Double, Double, Double) {
  let t = floats[0]
  let u4s = if floats[4] > 1.0 { floats[4] } else { 1.0 }
  let s = bw / u4s
  let cell = 13.0 * s
  let arx = bw / bh
  let uvx = px / bw
  let uvy = py / bh
  let cx = (@math.floor(px / cell) + 0.5) * cell
  let cy = (@math.floor(py / cell) + 0.5) * cell
  // scene(centre / box_size, centre / s, U[0]) -> luminance
  let suvx = cx / bw
  let suvy = cy / bh
  let spx = (suvx - 0.5) * arx
  let spy = suvy - 0.5
  let l1 = ref_fbm(spx * 1.7 + t * 0.032, spy * 1.7 + t * 0.012)
  let l2 = ref_fbm(spx * 2.3 + -t * 0.018 + 3.7, spy * 2.3 + t * 0.024 + 1.4)
  let warp = ref_fbm(spx * 1.4 + l1 * 1.8 + t * 0.015, spy * 1.4 + l2 * 1.4 + t * 0.015)
  let mut mixed = l1 * 0.42 + l2 * 0.32 + warp * 0.26
  mixed = mixed * (1.0 - ref_smooth(0.42, 0.92, (spx * spx + spy * spy).sqrt()))
  let pix_x = cx / s
  let pix_y = cy / s
  mixed = ref_clamp(mixed + (ref_hash21(pix_x + t * 47.0, pix_y + t * 47.0) - 0.5) * 0.022, 0.0, 1.0)
  let sc = ref_clamp(mixed, 0.0, 1.0)
  let km = ref_smooth(0.52, 1.0, sc)
  let kb = ref_smooth(0.0, 0.68, sc)
  let pr = ref_mix(0.008, ref_mix(0.028, 0.05, km), kb)
  let pg = ref_mix(0.016, ref_mix(0.082, 0.14, km), kb)
  let pb = ref_mix(0.011, ref_mix(0.05, 0.085, km), kb)
  let mut gray = pr * 0.299 + pg * 0.587 + pb * 0.114
  let mut boost = 0.0
  if floats[3] > 0.001 {
    let mx = floats[1] * s / bw
    let my = floats[2] * s / bh
    let dhx = (uvx - mx) * arx
    let dhy = (uvy - my) * 1.0
    let halo = ref_smooth(0.32, 0.0, (dhx * dhx + dhy * dhy).sqrt())
    let fdx = (uvx - 0.5) * arx
    let fdy = uvy - 0.5
    let fade = ref_smooth(0.18, 0.42, (fdx * fdx + fdy * fdy).sqrt())
    boost = halo * floats[3] * fade
    gray = ref_clamp(gray + boost * 0.9, 0.0, 1.0)
  }
  let mut n = 0.0
  if gray > 0.05 { n = 4194304.0 }
  if gray > 0.15 { n = 131200.0 }
  if gray > 0.25 { n = 4329604.0 }
  if gray > 0.35 { n = 14815374.0 }
  if gray > 0.45 { n = 4357252.0 }
  if gray > 0.55 { n = 15255086.0 }
  if gray > 0.65 { n = 4532014.0 }
  if gray > 0.75 { n = 11512810.0 }
  if gray > 0.85 { n = 27141542.0 }
  let mxp = px - @math.floor(px / cell) * cell
  let myp = py - @math.floor(py / cell) * cell
  let qx = @math.floor((mxp / cell * 2.0 - 1.0) * 4.0 + 2.5)
  let qy = @math.floor((myp / cell * 2.0 - 1.0) * 4.0 + 2.5)
  let mut ch = 0.0
  if qx >= 0.0 && qx <= 4.0 && qy >= 0.0 && qy <= 4.0 {
    let fl = @math.floor(n / @math.pow(2.0, qx + 5.0 * qy))
    ch = fl - 2.0 * @math.floor(fl / 2.0)
  }
  let scan_in = @math.sin(py / s * 3.14159 * 2.0) * 0.5 + 0.5
  let scan = @math.pow(scan_in, 1.5) * 0.07 * 0.15
  let vdx = uvx - 0.5
  let vdy = uvy - 0.5
  let vig = ref_clamp(1.0 - (vdx * vdx + vdy * vdy).sqrt() * 0.28 * 1.2, 0.0, 1.0)
  let r = (0.180 * (0.55 + gray * 1.35) * ch * gray * 1.5 + 0.180 * boost * 0.45 - scan) * vig
  let g = (0.490 * (0.55 + gray * 1.35) * ch * gray * 1.5 + 0.490 * boost * 0.45 - scan) * vig
  let b = (0.310 * (0.55 + gray * 1.35) * ch * gray * 1.5 + 0.310 * boost * 0.45 - scan) * vig
  (if r > 0.0 { r } else { 0.0 }, if g > 0.0 { g } else { 0.0 }, if b > 0.0 { b } else { 0.0 })
}

test "xorshift32, glyph init, morph and pointer glow state match references" {
  @ui.reset_runtime()
  let (r1, s1) = xorshift32(SEED_INIT)
  assert_eq(s1, 1359758873U)
  assert_true((r1 - 0.3165935277938843).abs() < 0.000000000001)
  let (r2, s2) = xorshift32(s1)
  assert_eq(s2, 3761132862U)
  assert_true((r2 - 0.8757069706916809).abs() < 0.000000000001)

  let (g0, seed0) = init_glyphs(SEED_INIT)
  assert_eq(g0.length(), COLS * ROWS)
  assert_eq(g0.length(), 504)
  let (g0b, seed0b) = init_glyphs(SEED_INIT)
  assert_eq(g0, g0b)
  assert_eq(seed0, seed0b)
  let mut non_empty = 0
  let mut sum = 0
  for v in g0 {
    assert_true(v >= -1 && v < 33)
    if v >= 0 {
      non_empty = non_empty + 1
    }
    sum = sum + v
  }
  assert_eq(non_empty, 86)
  assert_eq(sum, 1047)
  let first16 = g0[0:16].to_owned()
  assert_eq(first16, [-1, -1, -1, 29, -1, -1, -1, -1, -1, 32, -1, -1, 8, 15, 31, -1])

  let (gm1, seedm1) = morph_glyphs(g0, seed0)
  assert_eq(seedm1, 0x832a8797U)
  assert_eq(gm1.length(), 504)
  let mut sum1 = 0
  let mut non_empty1 = 0
  for v in gm1 {
    sum1 = sum1 + v
    if v >= 0 {
      non_empty1 = non_empty1 + 1
    }
  }
  assert_eq(sum1, 1064)
  assert_eq(non_empty1, 87)
  let (gm1b, _) = morph_glyphs(g0, seed0)
  assert_eq(gm1, gm1b)

  assert_true(clear_of_copy(0.27, 0.5).abs() < 0.000001)
  assert_true(clear_of_copy(0.885, 0.5).abs() < 0.000001)
  assert_true((clear_of_copy(0.27, 1.0) - 1.0).abs() < 0.000001)

  assert_eq(bit_glyphs[glyph_id_for(0.04)], 0)
  assert_eq(bit_glyphs[glyph_id_for(0.06)], 4194304)
  assert_eq(bit_glyphs[glyph_id_for(0.2)], 131200)
  assert_eq(bit_glyphs[glyph_id_for(0.9)], 27141542)
  assert_eq(bit_lut.length(), 250)
  for g = 0; g < 10; g = g + 1 {
    for p = 0; p < 25; p = p + 1 {
      assert_eq(bit_lut[g * 25 + p], (bit_glyphs[g] >> p) & 1)
    }
  }
  assert_eq(bit_lut[1 * 25 + 22], 1)
  assert_eq(bit_lut[1 * 25 + 21], 0)

  let m0 = init_model()
  assert_true(!m0.inside && m0.glow == 0.0)
  let (m1, _) = update(m0, Moved(120.0, 140.0))
  assert_true(m1.inside && m1.pointer_x == 120.0 && m1.pointer_y == 140.0)
  let m2 = step_time(m1, m1.last + 0.2)
  // dt clamps to 0.1 s like upstream `(t - self.last).clamp(0.0, 0.1)`
  assert_true((m2.glow - @demos.approach(0.0, 1.0, GLOW_RATE, 0.1)).abs() < 0.000001)
  assert_true(m2.glow > 0.3 && m2.glow < 0.33)
  let m3 = step_time(m2, 1.0)
  assert_eq(m3.morphed, 1.0)
  assert_true(m3.glyphs != m2.glyphs)
  let (m4, _) = update(m3, Left)
  assert_true(!m4.inside)
  let m5 = step_time(m4, m4.last + 0.1)
  assert_true(m5.glow < m4.glow)
  @kit.text_sync()
}

test "FIELD GLSL is verbatim 3227 bytes and CPU field matches GLSL effect reference" {
  @ui.reset_runtime()
  assert_eq(FIELD.length(), 3227)
  assert_true(FIELD.has_prefix("\nfloat hash21(vec2 p)"))
  assert_true(FIELD.has_suffix("    return vec4(max(col, vec3(0.0)), 1.0);\n}\n") || FIELD.has_suffix("  return vec4(max(col, vec3(0.0)), 1.0);\n}\n"))
  assert_true(FIELD.contains("vec4 effect(vec2 p)"))
  assert_eq(GLYPHS.length(), 33)

  let fx = field_fx()
  assert_eq(fx.floats(), 5)
  assert_eq(fx.inputs(), 0)

  let w = 160
  let h = 120
  match @kit.Raster::new(w, h) {
    Some(r) => {
      r.set_alpha(true)
      let cases : Array[Array[Double]] = [
        [0.0, 30.0, 60.0, 1.0, 160.0],
        [6.0, 20.0, 110.0, 0.0, 160.0],
        [9.0, 80.0, 60.0, 1.0, 160.0],
      ]
      for floats in cases {
        r.clear(0, 0, w, h)
        paint_bg_cpu(r, 0.0, 0.0, w.to_double(), h.to_double(), floats)
        let px = r.pixels().unwrap()
        assert_eq(px.length(), w * h * 4)
        let mut lit_pixels = 0
        for y = 0; y < h; y = y + 1 {
          for x = 0; x < w; x = x + 1 {
            let o = (x + y * w) * 4
            let (er, eg, eb) = ref_effect_rgb(
              x.to_double() + 0.5,
              y.to_double() + 0.5,
              w.to_double(),
              h.to_double(),
              floats,
            )
            let rb = (er * 255.0 + 0.5).to_int().clamp(min=0, max=255)
            let gb = (eg * 255.0 + 0.5).to_int().clamp(min=0, max=255)
            let bb = (eb * 255.0 + 0.5).to_int().clamp(min=0, max=255)
            let cb = px[o].to_int()
            let cg = px[o + 1].to_int()
            let cr = px[o + 2].to_int()
            assert_true((cr - rb).abs() <= 1)
            assert_true((cg - gb).abs() <= 1)
            assert_true((cb - bb).abs() <= 1)
            assert_eq(px[o + 3].to_int(), 255)
            if cg > 40 {
              lit_pixels = lit_pixels + 1
            }
          }
        }
        if floats[3] > 0.5 && floats[1] < 40.0 {
          assert_true(lit_pixels > 500)
        }
      }
      let _ = r.free()
    }
    None => fail("raster allocation failed")
  }
  @kit.text_sync()
}

fn count_green_pixels(px : Bytes, x0 : Int, y0 : Int, x1 : Int, y1 : Int, min_g : Int) -> Int {
  let mut n = 0
  for y = y0; y < y1; y = y + 1 {
    for x = x0; x < x1; x = x + 1 {
      let o = (x + y * 1280) * 4
      let b = px[o].to_int()
      let g = px[o + 1].to_int()
      let r = px[o + 2].to_int()
      if g > min_g && g > r + 30 && g > b + 20 {
        n = n + 1
      }
    }
  }
  n
}

test "headless render paints ASCII fields and reacts to card hover and window leave" {
  @ui.reset_runtime()
  let app = ascii_app_with_fx(field_fx())
  let session = app.mount_headless(width=1280, height=800, theme=demo_theme())
  let _ = @demos.mkdir_all("_analysis/agent_ascii/wb_sb")
  let s = @demos.Story::new(session, "_analysis/agent_ascii/wb_sb", 1280, 800)
  assert_true(s.has_text("kai"))
  assert_true(s.has_text("Agent systems"))
  assert_true(s.has_text("Realtime products"))
  assert_true(s.has_text("Performance audits"))
  assert_true(s.has_text("Have something hard? Let's build it."))
  assert_true(s.has_text("Start a project"))
  let (bx, by, bw, bh) = s.bounds("band")
  assert_true((bx - 80.0).abs() < 0.5 && (by - 586.0).abs() < 0.5)
  assert_true((bw - 1120.0).abs() < 0.5 && (bh - 180.0).abs() < 0.5)
  let (c1x, c1y, _c1w, _c1h) = s.bounds("card1")
  assert_true((c1x - 464.0).abs() < 0.5 && (c1y - 352.0).abs() < 0.5)
  assert_true((_c1w - 352.0).abs() < 0.5 && (_c1h - 190.0).abs() < 0.5)

  s.tick(1300)
  assert_true(s.shot("wb-idle"))
  let px_idle = session.pixels().unwrap()
  // Band's Painter ASCII glyph field draws real green glyphs on software raster.
  let band_green = count_green_pixels(px_idle, 82, 588, 1198, 764, 55)
  assert_true(band_green > 300)

  // Pointer inside window in the unobstructed left margin drives the shader halo.
  let before_halo = count_green_pixels(px_idle, 2, 120, 78, 480, 40)
  let _ = s.hover_at(70.0, 300.0)
  for _k = 0; _k < 12; _k = _k + 1 {
    let _ = @ui.tick(100)
  }
  session.flush()
  assert_true(s.shot("wb-bg-hover"))
  let px_hover = session.pixels().unwrap()
  let after_halo = count_green_pixels(px_hover, 2, 120, 78, 480, 40)
  assert_true(after_halo > before_halo + 300)
  assert_true(after_halo > 600)

  // Leaving the window sets inside = false and eases the halo back down.
  let _ = s.hover_at(-50.0, -50.0)
  for _k = 0; _k < 20; _k = _k + 1 {
    let _ = @ui.tick(100)
  }
  session.flush()
  let px_left = session.pixels().unwrap()
  let after_leave = count_green_pixels(px_left, 2, 120, 78, 480, 40)
  assert_true(after_leave < after_halo - 300)

  // Card :hover lift via native hover state (inner labels don't steal hit test).
  let _ = s.hover("card1")
  assert_eq(s.hovered(), Some("card1"))
  assert_true(session.state_flags("card1").unwrap().hover)
  s.tick(250)
  let cs = session.style_of("card1").unwrap()
  assert_true(cs.transform.funcs.length() > 0)
  let _ = s.hover_at(30.0, 700.0)
  assert_true(s.hovered() != Some("card1"))

  session.free()
  @kit.text_sync()
}

test "story and --frames callbacks emit exact expected frame sets" {
  @ui.reset_runtime()
  let dir = "_analysis/agent_ascii/wb_story"
  let _ = @demos.mkdir_all(dir)
  let session = ascii_app_with_fx(field_fx()).mount_headless(width=1280, height=800, theme=demo_theme())
  let s = @demos.Story::new(session, dir, 1280, 800)
  story(s)
  let expected = [
    "00-enter-0000ms",
    "00-enter-0200ms",
    "00-enter-0500ms",
    "00-enter-1000ms",
    "01-card-0000ms",
    "01-card-0250ms",
    "02-band-0000ms",
    "02-band-1200ms",
    "03-cta-0000ms",
    "03-cta-0200ms",
    "04-leave-0000ms",
    "04-leave-0120ms",
    "04-leave-0400ms",
  ]
  assert_eq(s.shots(), 13)
  assert_true(s.shots() <= 25)
  for name in expected {
    assert_true(@demos.file_exists(dir + "/" + name + ".png"))
  }
  assert_true(s.has_text("Start a project"))
  session.free()

  let fdir = "_analysis/agent_ascii/wb_frames"
  let _ = @demos.mkdir_all(fdir)
  let fx = field_fx()
  render_stills(fx, fdir)
  for name in ["rest", "glow-left", "glow-right", "glow-centre"] {
    assert_true(@demos.file_exists(fdir + "/" + name + ".png"))
  }
  @kit.text_sync()
}
