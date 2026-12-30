// Whitebox regression tests for the Session layout cache and window partial
// repaint (`paint_clip`): cached results must match a from-scratch uncached
// layout byte-for-byte, and partial painting must touch only its clip rect.

#derive(Eq)
priv struct LcModel {
  query : String
  open : Bool
  count : Int
}

priv enum LcMsg {
  LcIn(String)
  LcToggle
  LcBump
}

fn lc_update(m : LcModel, msg : LcMsg) -> LcModel {
  match msg {
    LcIn(s) => { ..m, query: s }
    LcToggle => { ..m, open: !m.open }
    LcBump => { ..m, count: m.count + 1 }
  }
}

fn lc_card_style(active_col : @style.Color) -> @style.Style {
  @style.Style::new()
  .width(150.0)
  .height(64.0)
  .radius(12.0)
  .overflow(@style.Hidden)
  .bg_paint(
    @style.LinearGradient(35.0, [
      { offset: 0.0, color: active_col },
      { offset: 1.0, color: @style.Color::rgb(20, 40, 90) },
    ]),
  )
  .border(@style.Border::new(1.0, @style.Color::rgb(80, 90, 110)).radius(12.0))
  .hover(
    @style.Style::new()
    .bg(@style.Color::rgb(60, 120, 200))
    .transform(@style.Transform::scale(1.03)),
  )
  .transition([
    @style.Transition::new("background-color", 200, easing=@style.Linear),
    @style.Transition::new("transform", 200, easing=@style.Linear),
  ])
}

fn lc_view(m : LcModel, emit : @cmd.Emit[LcMsg]) -> @html.Html {
  let rows : Array[@html.Html] = []
  for i = 0; i < 14; i = i + 1 {
    rows.push(
      @html.div(
        style=@style.Style::new().padding(@style.Edge::xy(4.0, 5.0)),
        [@html.span("Row item " + i.to_string())],
      ),
    )
  }
  let root_kids : Array[@html.Html] = [
    @html.button(
      id="btn",
      style=@style.Style::new()
        .width(140.0)
        .padding(@style.Edge::xy(10.0, 6.0))
        .bg(@style.Color::rgb(30, 50, 80))
        .border(@style.Border::new(1.0, @style.Color::rgb(60, 70, 90)))
        .color(@style.Color::rgb(230, 230, 240))
        .hover(@style.Style::new().bg(@style.Color::rgb(50, 90, 150)))
        .active(@style.Style::new().bg(@style.Color::rgb(80, 120, 190)))
        .focus(@style.Style::new().border(@style.Border::new(1.0, @style.Color::rgb(255, 200, 0))))
        .transition([
          @style.Transition::new("background-color", 200, easing=@style.Linear),
        ]),
      on_click=emit(LcBump),
      "Action " + m.count.to_string(),
    ),
    @html.div(
      id="card",
      style=lc_card_style(@style.Color::rgb(90, 40, 140)),
      [@html.div(style=@style.Style::new().color(@style.Color::rgb(250, 220, 120)).opacity(0.85), [@html.text("Card text")])],
    ),
    @html.div(
      id="fxlayer",
      style=@style.Style::new()
        .width(120.0)
        .height(30.0)
        .opacity(0.88)
        .filter(@style.Brightness(1.15)),
      [@html.span("Filtered layer")],
    ),
    @html.div(
      id="list",
      style=@style.Style::new()
        .height(90.0)
        .width(220.0)
        .overflow(@style.Auto)
        .color(@style.Color::rgb(180, 220, 200)),
      rows,
    ),
    @html.input(
      id="q",
      value=m.query,
      on_input=@cmd.Emit(fn(s : String) { emit(LcIn(s)) }),
      attrs=@html.Attrs::build().stop_plain_keydown(),
    ),
    @html.span(id="echo", "q=" + m.query),
    @html.button(
      id="toggle",
      on_click=emit(LcToggle),
      "Modal",
    ),
  ]
  if m.open {
    root_kids.push(
      @html.div(
        id="modal",
        style=@style.Style::new()
          .width(200.0)
          .height(120.0)
          .radius(16.0)
          .backdrop_blur(3.0)
          .bg(@style.Color::rgba(20, 24, 40, 0.7))
          .transition([
            @style.Transition::new("opacity", 180, easing=@style.Linear),
          ]),
        [@html.span("Modal body")],
      ),
    )
  }
  @html.div(
    id="root",
    style=@style.Style::new()
      .flex_col()
      .gap(6.0)
      .padding(@style.Edge::all(8.0))
      .bg(@style.Color::rgb(18, 20, 28))
      .color(@style.Color::rgb(220, 220, 225)),
    root_kids,
  )
}

fn lc_snapshot(s : Session) -> (Bytes, Array[@style.StateFlags?], Array[(Double, Double, Double, Double)?]) {
  let px = s.pixels().unwrap()
  let flags : Array[@style.StateFlags?] = []
  let ids = ["btn", "card", "list", "q", "toggle", "modal"]
  for id in ids {
    flags.push(s.state_flags(id))
  }
  let bnds : Array[(Double, Double, Double, Double)?] = []
  for id in ids {
    bnds.push(s.bounds(id))
  }
  (px, flags, bnds)
}

fn lc_assert_uncached_equal(s : Session, label : String) -> Unit raise Error {
  s.flush()
  let (px_cached, fl_cached, bd_cached) = lc_snapshot(s)
  s.nodes.val = []
  s.laid_from_base.val = false
  s.laid_w.val = -1
  s.laid_h.val = -1
  s.last_flags.val = Map([])
  s.last_scroll.val = Map([])
  s.flush()
  let (px_ref, fl_ref, bd_ref) = lc_snapshot(s)
  if px_cached != px_ref {
    fail("cached pixels differ from uncached layout at step: " + label)
  }
  if fl_cached != fl_ref {
    fail("cached node flags differ from uncached layout at step: " + label)
  }
  if bd_cached != bd_ref {
    fail("cached bounds differ from uncached layout at step: " + label)
  }
}

test "layout cache matches uncached layout across hover press scroll input resize and transitions" {
  reset_runtime()
  @kit.text_sync()
  let app = new(fn() {
    let (model, emit) = create_pure_state(
      { query: "", open: false, count: 0 },
      update=lc_update,
    )
    model.view(fn(m : LcModel) { lc_view(m, emit) })
  })
  let s = app.mount_headless(width=360, height=440)
  lc_assert_uncached_equal(s, "initial")

  let (bx, by, bw, bh) = s.bounds("btn").unwrap()
  let (cx, cy) = (bx + bw / 2.0, by + bh / 2.0)
  let _ = s.mouse_move(cx, cy)
  lc_assert_uncached_equal(s, "hover enter")

  let _ = s.press(cx, cy)
  lc_assert_uncached_equal(s, "press active")
  assert_true(s.state_flags("btn").unwrap().active)

  s.tick(60)
  lc_assert_uncached_equal(s, "active transition mid 60ms")

  let _ = s.release(cx, cy)
  lc_assert_uncached_equal(s, "release click focus")
  assert_true(s.state_flags("btn").unwrap().focus)
  assert_true(!s.state_flags("btn").unwrap().active)

  s.tick(60)
  lc_assert_uncached_equal(s, "post release transition")
  s.tick(200)
  lc_assert_uncached_equal(s, "transition settled")

  let (kx, ky, kw, kh) = s.bounds("card").unwrap()
  let _ = s.mouse_move(kx + kw / 2.0, ky + kh / 2.0)
  lc_assert_uncached_equal(s, "card hover transform enter")
  s.tick(70)
  lc_assert_uncached_equal(s, "card hover transform mid")
  let _ = s.mouse_move(2.0, 2.0)
  s.tick(50)
  lc_assert_uncached_equal(s, "card hover transform leave mid")

  let (lx, ly, _lw, _lh) = s.bounds("list").unwrap()
  let _ = s.wheel(lx + 10.0, ly + 10.0, 0.0, 60.0)
  lc_assert_uncached_equal(s, "wheel scroll list")
  assert_true(s.scroll_to("list", 0.0, 35.0))
  lc_assert_uncached_equal(s, "scroll_to list")

  s.type_text("zelda", into="q")
  lc_assert_uncached_equal(s, "native input type_text")
  assert_true(s.has_text("q=zelda"))

  let _ = s.click_id("toggle")
  lc_assert_uncached_equal(s, "modal open start")
  s.tick(40)
  lc_assert_uncached_equal(s, "modal backdrop mid transition")
  s.tick(250)
  lc_assert_uncached_equal(s, "modal backdrop settled")

  s.resize(410, 390)
  lc_assert_uncached_equal(s, "resize viewport")

  let _ = s.click_id("toggle")
  s.tick(200)
  lc_assert_uncached_equal(s, "modal closed")

  s.free()
  @kit.text_sync()
}

fn lc_fmt_clip(c : (Int32, Int32, Int32, Int32)) -> String {
  "(" + c.0.to_string() + "," + c.1.to_string() + "," + c.2.to_string() + "," + c.3.to_string() + ")"
}

fn lc_px_eq_at(a : Bytes, b : Bytes, idx : Int) -> Bool {
  let o = idx * 4
  a[o] == b[o] && a[o + 1] == b[o + 1] && a[o + 2] == b[o + 2] && a[o + 3] == b[o + 3]
}

test "paint_clip partial repaint matches full paint inside clip and preserves outside" {
  reset_runtime()
  @kit.text_sync()
  let app = new(fn() {
    let (model, emit) = create_pure_state(
      { query: "hi", open: false, count: 1 },
      update=lc_update,
    )
    model.view(fn(m : LcModel) { lc_view(m, emit) })
  })
  let w : Int32 = 360
  let h : Int32 = 440
  let s = app.mount_headless(width=w, height=h)
  s.tick(300)
  s.flush()
  let r_full = @kit.Raster::new(w, h).unwrap()
  let r_part = @kit.Raster::new(w, h).unwrap()
  let r_sent = @kit.Raster::new(w, h).unwrap()
  let sentinel : @kit.Rgba = { r: 0.95, g: 0.05, b: 0.85, a: 1.0 }
  let kit_bg : @kit.Rgba = { r: 0.12, g: 0.12, b: 0.14, a: 1.0 }
  r_sent.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), sentinel)
  s.paint_prepared(r_full, s.nodes.val, w, h)
  let full_px = r_full.pixels().unwrap()
  let sent_px = r_sent.pixels().unwrap()

  let clips : Array[(Int32, Int32, Int32, Int32)] = [
    (0, 0, 40, 30),
    (15, 15, 90, 70),
    (40, 60, 140, 90),
    (0, 180, 360, 120),
    (10, 300, 180, 120),
    (355, 435, 20, 20),
    (-15, -10, 80, 60),
    (120, 100, 1, 1),
    (0, 0, 360, 440),
  ]
  for ci = 0; ci < clips.length(); ci = ci + 1 {
    let pc = clips[ci]
    let ix0 = if pc.0 < 0 { 0 } else { pc.0 }
    let iy0 = if pc.1 < 0 { 0 } else { pc.1 }
    let ix1_raw = pc.0 + pc.2
    let iy1_raw = pc.1 + pc.3
    let ix1 = if ix1_raw > w { w } else { ix1_raw }
    let iy1 = if iy1_raw > h { h } else { iy1_raw }

    r_part.set_clip_none()
    r_part.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), sentinel)
    s.paint_prepared(r_part, s.nodes.val, w, h, paint_clip=pc)
    let part_out = r_part.pixels().unwrap()
    for y = 0; y < h; y = y + 1 {
      for x = 0; x < w; x = x + 1 {
        if x < ix0 || x >= ix1 || y < iy0 || y >= iy1 {
          let idx = (y * w + x).to_int()
          if !lc_px_eq_at(part_out, sent_px, idx) {
            fail("paint_clip wrote outside clip " + lc_fmt_clip(pc))
          }
        }
      }
    }

    r_part.set_clip_none()
    s.paint_prepared(r_part, s.nodes.val, w, h)
    apply_raster_clip(r_part, (ix0, iy0, ix1 - ix0, iy1 - iy0))
    r_part.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), kit_bg)
    r_part.set_clip_none()
    s.paint_prepared(r_part, s.nodes.val, w, h, paint_clip=pc)
    let part_px = r_part.pixels().unwrap()
    for y = 0; y < h; y = y + 1 {
      for x = 0; x < w; x = x + 1 {
        let idx = (y * w + x).to_int()
        if !lc_px_eq_at(part_px, full_px, idx) {
          fail(
            "paint_clip mismatch at (" +
            x.to_string() +
            ", " +
            y.to_string() +
            ") for clip " +
            lc_fmt_clip(pc) +
            " inside=" +
            (x >= ix0 && x < ix1 && y >= iy0 && y < iy1).to_string(),
          )
        }
      }
    }
  }

  let _ = r_full.free()
  let _ = r_part.free()
  let _ = r_sent.free()
  s.free()
  @kit.text_sync()
}

///|
/// Mirrors kit's `bk_ctx_dirty_rect` insertion and overlap merging on a small
/// simulated `ctx->dirty` array (max 24 rects before merging everything).
fn sim_dirty_push(
  dirty : Array[(Int32, Int32, Int32, Int32)],
  r : (Int32, Int32, Int32, Int32),
) -> Unit {
  if r.2 <= 0 || r.3 <= 0 {
    return
  }
  for i = 0; i < dirty.length(); i = i + 1 {
    let d = dirty[i]
    if rects_near(d, r, 0) {
      dirty[i] = union_rect4(d, r)
      return
    }
  }
  if dirty.length() >= 24 {
    let mut u = r
    for d in dirty {
      u = union_rect4(u, d)
    }
    dirty.clear()
    dirty.push(u)
    return
  }
  dirty.push(r)
}

test "window_damage_rect_list incremental repaint yields byte-identical full framebuffer" {
  reset_runtime()
  @kit.text_sync()
  let app = new(fn() {
    let (model, emit) = create_pure_state(
      { query: "", open: false, count: 0 },
      update=lc_update,
    )
    model.view(fn(m : LcModel) { lc_view(m, emit) })
  })
  let w : Int32 = 360
  let h : Int32 = 440
  let s = app.mount_headless(width=w, height=h)
  let r_win = @kit.Raster::new(w, h).unwrap()
  let r_ref = @kit.Raster::new(w, h).unwrap()
  let kit_bg : @kit.Rgba = { r: 0.12, g: 0.12, b: 0.14, a: 1.0 }
  let partial_count : Ref[Int] = Ref(0)
  let hover_tight : Ref[Bool] = Ref(false)

  let step_and_verify = fn(label : String) -> Unit raise Error {
    s.flush()
    let cur = s.nodes.val
    let cur_ov = session_overlay_snapshot(s.island.val, cur)
    let dr = s.window_damage_rect_list(cur, cur_ov, w, h)
    let dirty : Array[(Int32, Int32, Int32, Int32)] = []
    match dr {
      None => sim_dirty_push(dirty, (0, 0, w, h))
      Some(rects) =>
        for r in rects {
          sim_dirty_push(dirty, r)
        }
    }
    if dirty.length() > 0 {
      partial_count.val = partial_count.val + 1
      // Simulate kit render_frame: draw_region clears each dirty rect, calls
      // custom draw with bk_draw.clip = d, then paints native popups.
      for d in dirty {
        apply_raster_clip(r_win, d)
        r_win.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), kit_bg)
        r_win.set_clip_none()
        s.render_window_draw(r_win, w, h, Some(d))
      }
    } else {
      // No draw_region ran: still compute_and_prepare happened above; keep
      // window snapshot fresh for pixels outside dirty (which are unchanged).
      s.record_window_paint(cur, w, h)
    }
    if label == "btn hover transition tick" {
      match dr {
        Some(rs) if rs.length() > 0 => {
          let mut ub = rs[0]
          for r in rs {
            ub = union_rect4(ub, r)
          }
          hover_tight.val = ub.2 < 260 && ub.3 < 120
        }
        _ => hover_tight.val = false
      }
    }
    s.paint_prepared(r_ref, cur, w, h)
    let got = r_win.pixels().unwrap()
    let want = r_ref.pixels().unwrap()
    if got != want {
      let mut first = -1
      for i = 0; i < want.length(); i = i + 1 {
        if got[i] != want[i] {
          first = i
          break
        }
      }
      let px = first / 4
      fail(
        "window damage incremental paint differs at step " +
        label +
        " dirty_n=" +
        dirty.length().to_string() +
        " px=(" +
        (px % w.to_int()).to_string() +
        ", " +
        (px / w.to_int()).to_string() +
        ") byte_off=" +
        first.to_string(),
      )
    }
  }

  s.paint_prepared(r_win, s.nodes.val, w, h)
  s.record_window_paint(s.nodes.val, w, h)
  step_and_verify("baseline unchanged")

  let (bx, by, bw, bh) = s.bounds("btn").unwrap()
  let _ = s.mouse_move(bx + bw / 2.0, by + bh / 2.0)
  step_and_verify("btn hover enter")
  s.tick(40)
  step_and_verify("btn hover transition tick")
  let _ = s.press(bx + bw / 2.0, by + bh / 2.0)
  step_and_verify("btn press")
  s.tick(50)
  step_and_verify("btn active mid transition")
  let _ = s.release(bx + bw / 2.0, by + bh / 2.0)
  step_and_verify("btn release")

  let (kx, ky, kw, kh) = s.bounds("card").unwrap()
  let _ = s.mouse_move(kx + kw / 2.0, ky + kh / 2.0)
  step_and_verify("card hover transform enter")
  s.tick(50)
  step_and_verify("card hover transform tick")
  let _ = s.mouse_move(1.0, 1.0)
  step_and_verify("hover leave")
  s.tick(30)
  step_and_verify("hover leave transition mid")

  let (lx, ly, _lw, _lh) = s.bounds("list").unwrap()
  let _ = s.wheel(lx + 20.0, ly + 20.0, 0.0, 48.0)
  step_and_verify("list wheel scroll")

  s.type_text("abc", into="q")
  step_and_verify("type into native input")

  let _ = s.click_id("toggle")
  step_and_verify("open modal")
  s.tick(60)
  step_and_verify("modal transition mid")
  s.tick(300)
  step_and_verify("modal settled")
  let _ = s.wheel(lx + 20.0, ly + 20.0, 0.0, 60.0)
  step_and_verify("scroll under open modal backdrop")
  step_and_verify("unchanged modal frame")
  let _ = s.click_id("toggle")
  s.tick(300)
  step_and_verify("close modal")
  assert_true(partial_count.val >= 10)
  assert_true(hover_tight.val)

  let _ = r_win.free()
  let _ = r_ref.free()
  s.free()
  @kit.text_sync()
}

test "width transition and text edits never cache unconverged or stale text wraps" {
  reset_runtime()
  @kit.text_sync()
  let app = new(fn() {
    let (m, emit) = create_pure_state(
      { query: "", open: false, count: 0 },
      update=fn(m : LcModel, msg : LcMsg) {
        match msg {
          LcToggle => { ..m, open: !m.open }
          LcIn(s) => { ..m, query: s }
          LcBump => { ..m, count: m.count + 1 }
        }
      },
    )
    m.view(fn(m : LcModel) {
      let w1 = if m.open { 58.0 } else { 24.0 }
      let w2 = if m.open { 30.0 } else { 64.0 }
      @html.div(
        style=@style.Style::new().flex_col().padding(@style.Edge::all(6.0)),
        [
          @html.div(
            id="box",
            style=@style.Style::new()
              .flex_row()
              .width_dim(@style.Dim::Percent(w1 + w2))
              .transition([@style.Transition::new("width", 200, easing=@style.Linear)]),
            [
              @html.div(
                style=@style.Style::new()
                  .width_dim(@style.Dim::Percent(w1))
                  .transition([@style.Transition::new("width", 200, easing=@style.Linear)]),
                [@html.span("Alarm 4 run in 0h 0m remaining today")],
              ),
              @html.div(
                style=@style.Style::new()
                  .width_dim(@style.Dim::Percent(w2))
                  .transition([@style.Transition::new("width", 200, easing=@style.Linear)]),
                [@html.span("Years designing products 12+ projects 05 talks 14")],
              ),
            ],
          ),
          @html.input(
            id="w_in",
            value=m.query,
            on_input=@cmd.Emit(fn(s : String) { emit(LcIn(s)) }),
            attrs=@html.Attrs::build().stop_plain_keydown(),
          ),
          @html.span("Echo text " + m.query),
          @html.button(id="wb", on_click=emit(LcToggle), "toggle width"),
        ],
      )
    })
  })
  let s = app.mount_headless(width=320, height=200)
  lc_assert_uncached_equal(s, "width init")
  let _ = s.click_id("wb")
  for step = 0; step < 16; step = step + 1 {
    s.tick(15)
    lc_assert_uncached_equal(s, "width transition step " + step.to_string())
  }
  s.type_text("abc", into="w_in")
  lc_assert_uncached_equal(s, "type after width settled")
  let _ = s.click_id("wb")
  for step = 0; step < 14; step = step + 1 {
    s.tick(14)
    if step == 3 {
      s.type_text("z", into="w_in")
    }
    lc_assert_uncached_equal(s, "reverse width transition step " + step.to_string())
  }
  s.tick(400)
  lc_assert_uncached_equal(s, "reverse width settled")
  s.free()
  @kit.text_sync()
}
