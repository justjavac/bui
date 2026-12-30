// White-box tests for the aero (Breeze) demo.

///|
fn box_w(session : @ui.Session, id : String) -> Double {
  match session.bounds(id) {
    Some(b) => b.2
    None => -1.0
  }
}

///|
fn box_h(session : @ui.Session, id : String) -> Double {
  match session.bounds(id) {
    Some(b) => b.3
    None => -1.0
  }
}

///|
fn bg_alpha(session : @ui.Session, id : String) -> Double {
  match session.style_of(id) {
    Some(cs) =>
      match cs.bg_paint {
        @style.Paint::Solid(c) => c.a
        _ => -1.0
      }
    None => -999.0
  }
}

///|
/// The last four text leaves rendered in document order are the player bar's
/// now-playing title, artist, position clock and duration clock.
fn player_clocks(session : @ui.Session) -> (String, String, String) {
  let ts = session.texts()
  let n = ts.length()
  if n < 4 {
    return ("<missing>", "<missing>", "<missing>")
  }
  (ts[n - 4], ts[n - 2], ts[n - 1])
}

///|
fn bgr_at(px : Bytes, x : Int, y : Int) -> (Int, Int, Int) {
  let o = (y * 1200 + x) * 4
  (px[o + 2].to_int(), px[o + 1].to_int(), px[o].to_int())
}

///|
test "aero pure model, uniforms, clock format, GLSL lengths and fallback art" {
  @ui.reset_runtime()
  assert_eq(SKY.length(), 4665)
  assert_eq(COVER.length(), 1361)
  assert_eq(ARTIST.length(), 12)
  assert_eq(ARTIST, "Mira Solenne")
  assert_true(SKY.has_prefix("\nfloat hash(vec2 p)"))
  assert_true(SKY.contains("vec4 effect(vec2 p)"))
  assert_true(SKY.contains("float blades("))
  assert_true(COVER.contains("vec3 hue(float h)"))
  assert_true(COVER.contains("vec4 effect(vec2 p)"))

  let sfx = @demos.Fx::new("aero-sky", SKY, 2, (74, 150, 230))
  let cfx = @demos.Fx::new("aero-cover", COVER, 3, (90, 150, 220))
  assert_true(sfx.floats() == 2 && sfx.inputs() == 0)
  assert_true(cfx.floats() == 3 && cfx.inputs() == 0)
  assert_true(sfx.fallback().r == 74 && cfx.fallback().b == 220)
  assert_true(sfx.id() > 0 && cfx.id() > 0 && sfx.id() != cfx.id())
  sfx.free()
  cfx.free()

  assert_eq(clock(0.0), "0:00")
  assert_eq(clock(42.0), "0:42")
  assert_eq(clock(236.0), "3:56")
  assert_eq(clock(59.99), "0:59")
  assert_eq(clock(-5.0), "0:00")
  assert_eq(clock(137.45), "2:17")
  assert_eq(total_secs(), 1734)
  assert_eq(tracks().length(), 8)
  assert_true(track_len_at(2) == 196.0)

  let su0 = sky_uniforms(false, 3.0, 0.72)
  assert_true(su0.length() == 2 && su0[0] == 3.0 && su0[1] == 0.0)
  let su1 = sky_uniforms(true, 3.0, 0.72)
  let exp_e = 0.5 + 0.5 * @math.sin(3.0 * 7.3).abs() * 0.72
  assert_true((su1[1] - exp_e).abs() < 0.000001)
  assert_eq(cover_uniforms(2.5, true), [2.5, 0.55, 1.0])
  assert_eq(cover_uniforms(2.5, false), [2.5, 0.55, 0.0])

  let m0 = init_model()
  assert_true(!m0.playing && m0.track == 0 && m0.pos == 42.0)
  assert_true((m0.volume.value - 0.72).abs() < 0.000001)
  assert_true((m0.seek.value - 42.0 / 236.0).abs() < 0.000001)
  assert_true(m0.playlist == 2 && m0.nav == 0)
  assert_eq(m0.liked, [true, false, false, false, true, false, false, false])

  // Same track toggles playing; different track resets pos and plays.
  let m1 = do_play(m0, 0)
  assert_true(m1.playing && m1.pos == 42.0)
  let m2 = do_play(m1, 2)
  assert_true(m2.playing && m2.track == 2 && m2.pos == 0.0)
  assert_true((m2.seek.value - 0.0).abs() < 0.000001)

  // skip: backward within 3s goes to previous track, else restarts current.
  let m3 = with_pos({ ..m2, track: 2, playing: true }, 10.0)
  let m4 = do_skip(m3, false)
  assert_true(m4.track == 2 && m4.pos == 0.0 && m4.playing)
  let m5 = do_skip(with_pos(m3, 2.0), false)
  assert_true(m5.track == 1 && m5.pos == 0.0)
  let m6 = do_skip(m3, true)
  assert_true(m6.track == 3 && m6.pos == 0.0)
  let msh = do_skip({ ..m3, shuffle: true }, true)
  assert_true(msh.track == 5) // shuffle step = 3: 2 -> 5
  let mwrap = do_skip({ ..m3, track: 7, shuffle: true }, true)
  assert_true(mwrap.track == 2) // (7 + 3) % 8 = 2
  let mbw = do_skip({ ..m3, track: 0, pos: 0.5, shuffle: false }, false)
  assert_true(mbw.track == 7)

  // tick: dt clamp 0.25, pause hold, seek drag hold, repeat vs skip on end.
  let mt = do_tick({ ..m3, last: 1.0 }, 2.0)
  assert_true((mt.pos - 10.25).abs() < 0.000001 && mt.last == 2.0)
  let mtp = do_tick({ ..m3, playing: false, last: 1.0 }, 2.0)
  assert_true(mtp.pos == 10.0 && mtp.last == 2.0)
  let md = { ..m3, seek: m3.seek.press_at(100.0, 0.0, @demos.DialAxis::Right) }
  let mtd = do_tick(md, 1.5)
  assert_true(mtd.pos == m3.pos && (mtd.seek.value - m3.seek.value).abs() < 0.000001)
  let mrep = do_tick({ ..m2, track: 0, pos: 235.9, last: 0.0, repeat: true }, 0.2)
  assert_true(mrep.track == 0 && mrep.pos == 0.0)
  let mnext = do_tick({ ..m2, track: 0, pos: 235.9, last: 0.0, repeat: false, shuffle: true }, 0.2)
  assert_true(mnext.track == 3 && mnext.pos == 0.0) // shuffle skip by 3 on track end

  // keys
  let (mk1, ok1) = do_key(m0, "space")
  assert_true(ok1 && mk1.playing)
  let (mk2, _) = do_key(m0, " ")
  assert_true(mk2.playing)
  let (mk3, _) = do_key(m0, "Right")
  assert_true(mk3.pos == 47.0)
  let (mk4, _) = do_key(with_pos(m0, 235.0), "Right")
  assert_true((mk4.pos - 235.9).abs() < 0.000001)
  let (mk5, _) = do_key(with_pos(m0, 2.0), "Left")
  assert_true(mk5.pos == 0.0)
  let (mk6, _) = do_key(m0, "Up")
  assert_true((mk6.volume.value - 0.77).abs() < 0.000001)
  let (mk7, _) = do_key({ ..m0, volume: @demos.Dial::new(0.98) }, "Up")
  assert_true(mk7.volume.value == 1.0)
  let (mk8, _) = do_key({ ..m0, volume: @demos.Dial::new(0.02) }, "Down")
  assert_true(mk8.volume.value == 0.0)
  let (mk9, ok9) = do_key(m0, "N")
  assert_true(ok9 && mk9.track == 1)
  let (mk10, _) = do_key(m0, "P")
  assert_true(mk10.track == 0 && mk10.pos == 0.0) // pos > 3s restarts current track
  let (mk10b, _) = do_key({ ..m0, pos: 0.5 }, "P")
  assert_true(mk10b.track == 7 && mk10b.pos == 0.0) // pos <= 3s goes to previous
  let (mk11, ok11) = do_key(m0, "x")
  assert_true(!ok11 && mk11 == m0)

  // ToggleLike updates immutably.
  let (ml, _) = update(m0, ToggleLike(3))
  assert_true(ml.liked[3] && !m0.liked[3] && ml.likes == 1)

  // player-bar slop hit bounds (half-open).
  assert_true(bar_slop_hit(436.0, 66.0, 444.0, 66.0, 280.0))
  assert_true(!bar_slop_hit(435.99, 70.0, 444.0, 66.0, 280.0))
  assert_true(!bar_slop_hit(732.0, 70.0, 444.0, 66.0, 280.0))
  assert_true(bar_slop_hit(731.99, 89.99, 444.0, 66.0, 280.0))
  assert_true(!bar_slop_hit(500.0, 90.0, 444.0, 66.0, 280.0))

  // Fit scaling
  let f1 = fit_for(1200.0, 776.0)
  assert_true(f1.scale == 1.0 && f1.ox == 0.0 && f1.oy == 0.0)
  let f2 = fit_for(600.0, 388.0)
  assert_true(f2.scale == 0.5 && f2.ox == 0.0 && f2.oy == 0.0)
  let f3 = fit_for(1200.0, 1200.0)
  assert_true(f3.scale == 1.0 && (f3.oy - 212.0).abs() < 0.000001)

  // CPU fallback pixel generators: sky blue on top, meadow green at bottom;
  // cover has distinct orb vs sky corner pixels.
  let sbytes = sky_smooth_rgba(64, 42, 6.0, 0.3)
  assert_eq(sbytes.length(), 64 * 42 * 4)
  let top_o = 2 * 64 * 4
  assert_true(sbytes[top_o + 2].to_int() > sbytes[top_o].to_int())
  let bot_o = (39 * 64 + 32) * 4
  assert_true(sbytes[bot_o + 1].to_int() > sbytes[bot_o + 2].to_int())
  let cbytes = cover_rgba(32, 32, 3.0, 0.55, 1.0)
  assert_eq(cbytes.length(), 32 * 32 * 4)
  let corner_o = 4 * 32 * 4
  let orb_o = (16 * 32 + 16) * 4
  assert_true(cbytes[corner_o].to_int() != cbytes[orb_o].to_int())

  @kit.text_sync()
}

///|
test "aero headless buttons, rows, like stop-propagation, nav/playlist and keys" {
  @ui.reset_runtime()
  let session = aero_app().mount_headless(width=1200, height=776, theme=aero_theme())
  let s = @demos.Story::new(session, "_analysis/agent_aero/wb_sb2", 1200, 776)
  s.tick(1200) // finish rise entrance on virtual clock

  assert_true(session.has_text("Glasswing"))
  assert_true(session.has_text("Mira Solenne"))
  assert_true(session.has_text("breeze"))
  assert_true(session.has_text("2007 · 8 songs, 28 min 54 sec"))
  let (t0, p0, l0) = player_clocks(session)
  assert_eq((t0, p0, l0), ("Cloud Harbor", "0:42", "3:56"))
  assert_true((bg_alpha(session, "row0") - 0.3).abs() < 0.02)
  assert_true((bg_alpha(session, "nav0") - 0.38).abs() < 0.02)
  assert_true((bg_alpha(session, "pl2") - 0.32).abs() < 0.02)
  // paused equalizer bar = 16 * 0.3 = 4.8px
  assert_true((box_h(session, "eq-b0") - 4.8).abs() < 0.05)

  // Click big green #play -> playing: equalizer height follows beat formula.
  assert_true(s.click("play"))
  let now_s = @demos.now()
  let exp_h = 16.0 * (0.25 + 0.75 * @math.sin(now_s * 5.0).abs())
  assert_true((exp_h - 4.8).abs() > 0.5)
  assert_true((box_h(session, "eq-b0") - exp_h).abs() < 0.2)

  // Click pearl #pp -> pause again.
  assert_true(s.click("pp"))
  assert_true((box_h(session, "eq-b0") - 4.8).abs() < 0.05)

  // Click row1 -> plays Dewfall (track 1, len 257s = 4:17, pos 0).
  assert_true(s.click("row1"))
  let (t1, p1, l1) = player_clocks(session)
  assert_eq((t1, p1, l1), ("Dewfall", "0:00", "4:17"))

  // Click row 3 like: toggles like + stop_propagation (row 3 does NOT play).
  assert_true(session.bounds("like3-0") is Some(_))
  assert_true(s.click("like3-0"))
  assert_true(session.bounds("like3-1") is Some(_))
  assert_true(session.bounds("like3-0") is None)
  let (t2, _, _) = player_clocks(session)
  assert_eq(t2, "Dewfall")
  // Player-bar mini like also works independently without changing row click.
  assert_true(s.click("now-like"))
  assert_true(session.bounds("like1-2") is Some(_))

  // Shuffle on + next -> skip step 3 from track 1 -> track 4 Greenhouse Heart.
  assert_true(s.click("shuffle"))
  assert_true(s.click("next"))
  let (t3, p3, l3) = player_clocks(session)
  assert_eq((t3, p3, l3), ("Greenhouse Heart", "0:00", "3:36"))

  // Nav & playlist clicks + bg selection after transition window.
  assert_true(s.click("nav1"))
  assert_true(s.click("pl3"))
  s.tick(200)
  assert_true((bg_alpha(session, "nav1") - 0.38).abs() < 0.03)
  assert_true((bg_alpha(session, "nav0") - 0.0).abs() < 0.03)
  assert_true((bg_alpha(session, "pl3") - 0.32).abs() < 0.03)
  assert_true((bg_alpha(session, "pl2") - 0.0).abs() < 0.03)
  assert_true((bg_alpha(session, "row4") - 0.3).abs() < 0.03)

  // Keyboard shortcuts via global @sub.on_key_down.
  // Track 4 is playing (pos advanced slightly by tick(200): check key math via
  // pos text transitions rather than exact fractional drift).
  let (_, pk0, _) = player_clocks(session)
  assert_true(s.key("Right")) // +5s
  let (_, pk1, _) = player_clocks(session)
  assert_true(pk0 != pk1)
  assert_true(s.key("Left")) // back -5s to same clock second as pk0
  let (_, pk2, _) = player_clocks(session)
  assert_eq(pk2, pk0)

  // Volume Up/Down changes vol-fill width by 5.5px (0.05 * 110) and not pos.
  let vw_before = box_w(session, "vol-fill")
  assert_true(s.key("Down"))
  let vw_down = box_w(session, "vol-fill")
  assert_true((vw_before - vw_down - 5.5).abs() < 0.1)
  assert_true(s.key("Up"))
  assert_true((box_w(session, "vol-fill") - vw_before).abs() < 0.1)

  // 'n' / 'N' next with shuffle still on steps by 3: track 4 -> 7 ("Fin").
  assert_true(s.key("N"))
  let (tn, _, _) = player_clocks(session)
  assert_eq(tn, "Fin")
  // 'space' pauses -> equalizer settles to static 0.3 height (4.8px).
  assert_true(s.key("space"))
  assert_true((box_h(session, "eq-b0") - 4.8).abs() < 0.05)

  session.free()
  @kit.text_sync()
}

///|
test "aero scrub/volume jump, captured drag, wheel, capture-mapped slop and pixels" {
  @ui.reset_runtime()
  let session = aero_app().mount_headless(width=1200, height=776, theme=aero_theme())
  let s = @demos.Story::new(session, "_analysis/agent_aero/wb_sb3", 1200, 776)
  s.tick(1200)
  // Initially paused throughout: positions stay exact after jumps.

  let (bx, by, bw, bh) = s.bounds("scrub")
  let y_mid = by + bh / 2.0
  // Press-to-jump on scrubber at 50% -> pos = 118s ("1:58"), fill = 50%.
  assert_true(s.click_at(bx + bw * 0.5, y_mid))
  let (_, ps, _) = player_clocks(session)
  assert_eq(ps, "1:58")
  assert_true((box_w(session, "scrub-fill") - bw * 0.5).abs() < 0.6)

  // Relative drag from 50% to 80% ending far outside #scrub (pointer capture).
  let x1 = bx + bw * 0.5
  let x2 = bx + bw * 0.8
  s.drag(x1, y_mid, x2, by - 40.0, steps=3)
  let (ts1, ps2, _) = player_clocks(session)
  assert_eq(ts1, "Cloud Harbor") // drag release outside did not click other buttons
  assert_eq(ps2, "3:08") // 0.8 * 236 = 188.8s
  assert_true((box_w(session, "scrub-fill") - bw * 0.8).abs() < 0.6)
  // After release outside, moving mouse back over scrub must NOT move value.
  let _ = s.hover_at(bx + bw * 0.2, y_mid)
  assert_true((box_w(session, "scrub-fill") - bw * 0.8).abs() < 0.6)

  // Wheel on scrub: delta/40 (+4.0 => +0.1 => 0.9 of 236s = 212.4s -> "3:32").
  assert_true(s.wheel(bx + bw * 0.5, y_mid, 0.0, 4.0))
  let (_, ps3, _) = player_clocks(session)
  assert_eq(ps3, "3:32")
  assert_true((box_w(session, "scrub-fill") - bw * 0.9).abs() < 0.6)
  // Large negative wheel clamps at 0.
  assert_true(s.wheel(bx + bw * 0.5, y_mid, 0.0, -80.0))
  assert_true(box_w(session, "scrub-fill") < 0.5)

  // Volume click to 30% does not touch playhead position; wheel +4 -> 40%.
  let (vx, vy, vw, vh) = s.bounds("vol")
  assert_true(s.click_at(vx + vw * 0.3, vy + vh / 2.0))
  assert_true((box_w(session, "vol-fill") - vw * 0.3).abs() < 0.5)
  assert_true(s.wheel(vx + vw * 0.3, vy + vh / 2.0, 0.0, 4.0))
  assert_true((box_w(session, "vol-fill") - vw * 0.4).abs() < 0.5)

  // Volume captured drag beyond left edge clamps to 0 and releases.
  s.drag(vx + vw * 0.4, vy + vh / 2.0, vx - 80.0, vy + vh + 60.0, steps=3)
  assert_true(box_w(session, "vol-fill") < 0.5)
  let vw_after = box_w(session, "vol-fill")
  let _ = s.hover_at(vx + vw * 0.8, vy + vh / 2.0)
  assert_true((box_w(session, "vol-fill") - vw_after).abs() < 0.01)

  // Player-bar bubble mousedown (upstream on_mouse_down_capture slop mapping):
  // set scrub to 50% first, then press left slop outside #scrub at bx-3 -> jumps.
  assert_true(s.click_at(bx + bw * 0.5, y_mid))
  assert_true(box_w(session, "scrub-fill") > 100.0)
  assert_true(s.click_at(bx - 3.0, y_mid))
  assert_true(box_w(session, "scrub-fill") < 0.5)
  let (_, ps4, _) = player_clocks(session)
  assert_eq(ps4, "0:00")

  // Pixel checks: opaque session pixels (A=255), blue sky, green fill, real cover art.
  let px = session.pixels().unwrap_or(b"")
  assert_eq(px.length(), 1200 * 776 * 4)
  assert_eq(px[3].to_int(), 255)
  let (sr, _, sb) = bgr_at(px, 730, 30)
  assert_true(sb > sr + 60 && sb > 150)

  // Set scrub to 60% so left part of fill is clear of knob, sample fill interior.
  assert_true(s.click_at(bx + bw * 0.6, y_mid))
  let fpx = session.pixels().unwrap_or(b"")
  let (fr, fg, fb) = bgr_at(fpx, (bx + 16.0).to_int(), y_mid.to_int())
  assert_true(fg > fr && fg > fb)

  // Cover art is a real non-flat fallback image (orb center vs corner differ).
  let (or_, og, ob) = bgr_at(fpx, 304 + 88, 88 + 84)
  let (cr, cg, cb) = bgr_at(fpx, 304 + 18, 88 + 14)
  let diff = (or_ - cr).abs() + (og - cg).abs() + (ob - cb).abs()
  assert_true(diff > 60)

  // Headless shell API safety (upstream calls no OS shell; verify safe headless).
  @ext.Shell::set_app_id("Breeze")
  let feats = @ext.Shell::features()
  assert_true(feats.to_int() >= 0)

  session.free()
  @kit.text_sync()
}

///|
test "aero Fit resize scaling and --frames still files exact names and sizes" {
  @ui.reset_runtime()
  let session = aero_app().mount_headless(width=1200, height=776, theme=aero_theme())
  session.resize(600, 388) // notifies on_resize -> Fit scale 0.5
  let (sx, sy, sw, sh) = session.bounds("scrub").unwrap()
  assert_true((sw - 140.0).abs() < 0.5) // 280 * 0.5
  assert_true((sx - 230.0).abs() < 0.5) // (16 + 444) * 0.5
  assert_true(sy > 0.0 && sh > 0.0)
  assert_true(session.click(sx + sw * 0.5, sy + sh * 0.5))
  // Half-size window: 50% of track 0 (236s) = 118s -> "1:58".
  let (_, ps, _) = player_clocks(session)
  assert_eq(ps, "1:58")
  assert_true((box_w(session, "scrub-fill") - 70.0).abs() < 0.8) // 50% of 140px
  session.free()
  @kit.text_sync()

  // --frames outputs: exact upstream filenames, sizes and count (3 files).
  let dir = "_analysis/agent_aero/wb_frames"
  frames_stills(dir)
  assert_true(@demos.file_exists(dir + "/sky.png"))
  assert_true(@demos.file_exists(dir + "/sky-later.png"))
  assert_true(@demos.file_exists(dir + "/cover.png"))
  match @kit.ImBuf::load(dir + "/sky.png") {
    Some(ib) => {
      let (w, h) = ib.size()
      assert_true(w.to_int() == 1200 && h.to_int() == 776)
      let _ = ib.free()
    }
    None => assert_true(false)
  }
  match @kit.ImBuf::load(dir + "/sky-later.png") {
    Some(ib) => {
      let (w, h) = ib.size()
      assert_true(w.to_int() == 1200 && h.to_int() == 776)
      let _ = ib.free()
    }
    None => assert_true(false)
  }
  match @kit.ImBuf::load(dir + "/cover.png") {
    Some(ib) => {
      let (w, h) = ib.size()
      assert_true(w.to_int() == 352 && h.to_int() == 352)
      let _ = ib.free()
    }
    None => assert_true(false)
  }
  @kit.text_sync()
}
