// Whitebox tests for Session::window_damage_rect_list multi-rect partial repaint
// and caller-supplied canvas `rev` dirty gating.

#derive(Eq)
priv struct WbModel {
  n : Int
  other : Int
  q : String
}

priv enum WbMsg {
  WbRev
  WbOther
  WbQ(String)
}

fn wb_view(m : WbModel, emit : @cmd.Emit[WbMsg]) -> @html.Html {
  let rgba : @kit.Rgba = if m.n % 2 == 0 {
    { r: 0.2, g: 0.8, b: 0.4, a: 1.0 }
  } else {
    { r: 0.85, g: 0.3, b: 0.25, a: 1.0 }
  }
  @html.div(
    style=@style.Style::new().width(360.0).height(420.0).bg(@style.Color::rgb(18, 20, 28)),
    [
      @html.button(
        id="wb-btn",
        style=@style.Style::new()
          .width(140.0)
          .height(36.0)
          .bg(@style.Color::rgb(40, 60, 100))
          .hover(@style.Style::new().bg(@style.Color::rgb(70, 120, 210))),
        "Hover me",
      ),
      canvas(
        "wb-cv",
        fn(r : @kit.Raster, x, y, w, h) { r.fill_rect(x + 2.0, y + 2.0, w - 4.0, h - 4.0, rgba) },
        style=@style.Style::new().width(80.0).height(60.0),
        rev=m.n,
      ),
      @html.button(id="wb-inc-rev", on_click=emit(WbRev), "rev " + m.n.to_string()),
      @html.button(id="wb-other", on_click=emit(WbOther), "other " + m.other.to_string()),
      @html.input(
        id="wb-in",
        value=m.q,
        on_input=@cmd.Emit(fn(s : String) { emit(WbQ(s)) }),
      ),
    ],
  )
}

test "window_damage_rect_list partial paint equals full repaint and respects rev" {
  reset_runtime()
  @kit.text_sync()
  let app = elmish(
    model={ n: 0, other: 0, q: "" },
    view=wb_view,
    update=fn(m : WbModel, msg : WbMsg, _emit : @cmd.Emit[WbMsg]) -> (WbModel, @cmd.Cmd) {
      match msg {
        WbRev => ({ ..m, n: m.n + 1 }, @cmd.none)
        WbOther => ({ ..m, other: m.other + 1 }, @cmd.none)
        WbQ(s) => ({ ..m, q: s }, @cmd.none)
      }
    },
  )
  let w : Int32 = 360
  let h : Int32 = 420
  let s = app.mount_headless(width=w, height=h)
  let r_win = @kit.Raster::new(w, h).unwrap()
  let r_ref = @kit.Raster::new(w, h).unwrap()
  let kit_bg : @kit.Rgba = { r: 0.12, g: 0.12, b: 0.14, a: 1.0 }

  let step_and_verify = fn(label : String, expect_tight : Bool) -> Unit raise Error {
    s.flush()
    let cur = s.nodes.val
    let cur_ov = session_overlay_snapshot(s.island.val, cur)
    let db = s.window_damage_rect_list(cur, cur_ov, w, h)
    match db {
      None =>
        // Full frame case: paint full into r_win like full window draw.
        s.render_window_draw(r_win, w, h, None)
      Some(rs) => {
        if rs.is_empty() {
          s.record_window_paint(cur, w, h)
        } else {
          for r in rs {
            if expect_tight {
              assert_true(r.2 > 0 && r.3 > 0)
              assert_true(r.2 < 240 && r.3 < 140)
            }
            if r.2 > 0 && r.3 > 0 {
              apply_raster_clip(r_win, (r.0, r.1, r.2, r.3))
              r_win.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), kit_bg)
              r_win.set_clip_none()
              s.render_window_draw(r_win, w, h, Some((r.0, r.1, r.2, r.3)))
            }
          }
        }
      }
    }
    s.paint_prepared(r_ref, cur, w, h)
    let got = r_win.pixels().unwrap()
    let want = r_ref.pixels().unwrap()
    if got != want {
      fail("window_damage_rect_list partial differs from full repaint at " + label)
    }
  }

  r_win.set_clip_none()
  s.paint_prepared(r_win, s.nodes.val, w, h)
  s.record_window_paint(s.nodes.val, w, h)

  step_and_verify("unchanged baseline", false)

  // Pure CSS hover: tight damage box and byte-identical partial paint.
  let (bx, by, bw, bh) = s.bounds("wb-btn").unwrap()
  let _ = s.mouse_move(bx + bw / 2.0, by + bh / 2.0)
  s.tick(50)
  step_and_verify("css hover enter", true)
  let _ = s.mouse_move(2.0, 400.0)
  s.tick(50)
  step_and_verify("css hover leave", true)

  // Unrelated model field update: canvas rev unchanged, canvas must not dirty box.
  let _ = s.click_id("wb-other")
  s.tick(20)
  step_and_verify("unrelated model update does not dirty rev canvas", true)

  // Change canvas rev: canvas rect must be repainted and pixels match full.
  let _ = s.click_id("wb-inc-rev")
  s.tick(20)
  step_and_verify("rev change repaints canvas", false)

  // Native input typing updates island overlays inside single box damage.
  s.type_text("hi", into="wb-in")
  s.tick(60)
  step_and_verify("native input text update", false)

  s.free()
  reset_runtime()
  @kit.text_sync()
}
