// Whitebox tests for no-op mouse_move flush skip and O(1) window damage clean gate.

#derive(Eq)
priv struct FdModel {
  cv : Int
  q : String
}

priv enum FdMsg {
  BumpCv
  SetQ(String)
}

fn fd_view(m : FdModel, emit : @cmd.Emit[FdMsg]) -> @html.Html {
  @html.div(
    style=@style.Style::new().width(300.0).height(260.0).bg(@style.Color::rgb(20, 22, 30)),
    [
      @html.button(
        id="fd-btn",
        style=@style.Style::new()
          .width(120.0)
          .height(36.0)
          .bg(@style.Color::rgb(40, 50, 70))
          .hover(@style.Style::new().bg(@style.Color::rgb(90, 130, 200))),
        "hover target",
      ),
      canvas(
        "fd-cv",
        fn(r : @kit.Raster, x, y, w, h) {
          let col : @kit.Rgba = if m.cv % 2 == 0 {
            { r: 0.9, g: 0.2, b: 0.2, a: 1.0 }
          } else {
            { r: 0.2, g: 0.85, b: 0.3, a: 1.0 }
          }
          r.fill_rect(x, y, w, h, col)
        },
        style=@style.Style::new().width(40.0).height(40.0),
        rev=m.cv,
      ),
      @html.button(id="fd-bump", on_click=emit(BumpCv), "bump"),
      @html.input(
        id="fd-in",
        value=m.q,
        on_input=@cmd.Emit(fn(s : String) { emit(SetQ(s)) }),
      ),
    ],
  )
}

test "no-op mouse_move within one node skips full recompute and keeps hover correct" {
  reset_runtime()
  @kit.text_sync()
  let app = elmish(
    model={ cv: 0, q: "" },
    view=fn(_m : FdModel, emit : @cmd.Emit[FdMsg]) { fd_view({ cv: 0, q: "" }, emit) },
    update=fn(m : FdModel, _msg : FdMsg, _emit : @cmd.Emit[FdMsg]) -> (FdModel, @cmd.Cmd) {
      (m, @cmd.none)
    },
  )
  let s = app.mount_headless(width=300, height=200)
  let (bx, by, bw, bh) = s.bounds("fd-btn").unwrap()
  let cx = bx + bw / 2.0
  let cy = by + bh / 2.0
  assert_true(s.mouse_move(cx, cy))
  let s1 = s.style_of("fd-btn").unwrap()

  // Find a nearby point hitting the exact same node path (no hover_path change).
  let (_, p_first, _) = s.hit_info(cx, cy)
  let mut nx = cx
  let mut ny = cy
  let mut found = false
  for dx in [-4.0, 4.0, -2.0, 2.0, 0.0] {
    for dy in [-4.0, 4.0, 0.0] {
      let (_, pp, _) = s.hit_info(cx + dx, cy + dy)
      if pp == p_first {
        nx = cx + dx
        ny = cy + dy
        found = true
      }
    }
  }
  assert_true(found)
  let gen_before = s.paint_scene_gen.val
  let nodes_before = s.nodes.val
  let r = s.mouse_move(nx, ny)
  assert_true(!r)
  assert_true(s.paint_scene_gen.val == gen_before)
  assert_true(s.nodes.val.length() == nodes_before.length())
  assert_true(s.style_of("fd-btn").unwrap() == s1)

  // Moving outside the button still flushes and updates :hover visuals.
  let _ = s.mouse_move(5.0, 195.0)
  assert_true(s.style_of("fd-btn").unwrap() != s1)
  s.free()
  reset_runtime()
  @kit.text_sync()
}

test "window_damage_unchanged_fast respects canvas epoch, island gen and scene gen" {
  reset_runtime()
  @kit.text_sync()
  let app = elmish(
    model={ cv: 0, q: "" },
    view=fn(m : FdModel, emit : @cmd.Emit[FdMsg]) { fd_view(m, emit) },
    update=fn(m : FdModel, msg : FdMsg, _emit : @cmd.Emit[FdMsg]) -> (FdModel, @cmd.Cmd) {
      match msg {
        BumpCv => ({ ..m, cv: m.cv + 1 }, @cmd.none)
        SetQ(s) => ({ ..m, q: s }, @cmd.none)
      }
    },
  )
  let w : Int32 = 300
  let h : Int32 = 260
  let s = app.mount_headless(width=w, height=h)
  let r_win = @kit.Raster::new(w, h).unwrap()
  let r_ref = @kit.Raster::new(w, h).unwrap()
  let kit_bg : @kit.Rgba = { r: 0.12, g: 0.12, b: 0.14, a: 1.0 }

  let partial_or_full = fn(label : String) -> Unit raise Error {
    s.flush()
    let cur = s.nodes.val
    let cur_ov = session_overlay_snapshot(s.island.val, cur)
    match s.window_damage_rect_list(cur, cur_ov, w, h) {
      None => s.render_window_draw(r_win, w, h, None)
      Some(rs) =>
        for r in rs {
          if r.2 > 0 && r.3 > 0 {
            apply_raster_clip(r_win, (r.0, r.1, r.2, r.3))
            r_win.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), kit_bg)
            r_win.set_clip_none()
            s.render_window_draw(r_win, w, h, Some((r.0, r.1, r.2, r.3)))
          }
        }
    }
    s.paint_prepared(r_ref, s.nodes.val, w, h)
    if r_win.pixels().unwrap() != r_ref.pixels().unwrap() {
      fail("partial differs from full at " + label)
    }
    s.record_window_paint(s.nodes.val, w, h)
  }

  s.render_window_draw(r_win, w, h, None)
  s.record_window_paint(s.nodes.val, w, h)
  let cur_ov0 = session_overlay_snapshot(s.island.val, s.nodes.val)
  assert_true(s.window_damage_unchanged_fast(s.nodes.val, w, h))
  assert_true(s.window_damage_rect_list(s.nodes.val, cur_ov0, w, h) == Some([]))

  // Canvas epoch alone changes: O(1) gate must conservatively refuse to skip,
  // then record_window_paint re-syncs it.
  let gen0 = s.paint_scene_gen.val
  g_canvas_epoch.val = g_canvas_epoch.val + 1
  assert_true(s.paint_scene_gen.val == gen0)
  assert_true(!s.window_damage_unchanged_fast(s.nodes.val, w, h))
  partial_or_full("epoch_guard")
  assert_true(s.window_damage_unchanged_fast(s.nodes.val, w, h))

  // Real model-driven canvas rev + painter change repaints into partial pixels.
  assert_true(s.click_id("fd-bump"))
  s.flush()
  assert_true(!s.window_damage_unchanged_fast(s.nodes.val, w, h))
  let before_cv_px = r_win.pixels().unwrap()
  partial_or_full("canvas_rev_change")
  assert_true(r_win.pixels().unwrap() != before_cv_px)

  // Island overlay change after native input typing must also defeat O(1) skip.
  s.type_text("ab", into="fd-in")
  s.flush()
  assert_true(!s.window_damage_unchanged_fast(s.nodes.val, w, h))
  partial_or_full("island_typing")
  assert_true(s.window_damage_unchanged_fast(s.nodes.val, w, h))

  s.free()
  reset_runtime()
  @kit.text_sync()
}

test "native island presence alone does not defeat no-op mouse_move flush skip" {
  reset_runtime()
  @kit.text_sync()
  let m0 : FdModel = { cv: 0, q: "" }
  let app = elmish(
    model=m0,
    view=fn(m : FdModel, emit : @cmd.Emit[FdMsg]) { fd_view(m, emit) },
    update=fn(m : FdModel, _msg : FdMsg, _emit : @cmd.Emit[FdMsg]) -> (FdModel, @cmd.Cmd) {
      (m, @cmd.none)
    },
  )
  let s = app.mount_headless(width=300, height=260)
  for _i = 0; _i < 5; _i = _i + 1 {
    s.flush()
  }
  let st = match s.island.val {
    Some(st) =>
      st
    None =>
      fail("expected native input island state")
  }
  assert_true(st.control_count() > 0)

  let (bx, by, bw, bh) = s.bounds("fd-btn").unwrap()
  let cx = bx + bw / 2.0
  let cy = by + bh / 2.0
  let _ = s.mouse_move(cx, cy)
  for _i = 0; _i < 5 && (st.render_dirty.val || st.host.needs_render()); _i = _i + 1 {
    s.flush()
  }
  assert_true(!st.render_dirty.val)
  assert_true(!st.host.needs_render())

  let (_, p_first, _) = s.hit_info(cx, cy)
  let mut nx = cx
  let mut ny = cy
  let mut found = false
  for dx in [-4.0, 4.0, -2.0, 2.0] {
    let (_, pp, _) = s.hit_info(cx + dx, cy)
    if pp == p_first {
      nx = cx + dx
      ny = cy
      found = true
    }
  }
  assert_true(found)

  let gen_before = s.paint_scene_gen.val
  assert_true(!s.mouse_move(nx, ny))
  assert_true(s.paint_scene_gen.val == gen_before)

  // Entering the native input control still marks island hover work and flushes.
  let (ix, iy, iw, ih) = s.bounds("fd-in").unwrap()
  let _ = s.mouse_move(ix + iw / 2.0, iy + ih / 2.0)
  assert_true(st.hover_key != "")

  s.free()
  reset_runtime()
  @kit.text_sync()
}
