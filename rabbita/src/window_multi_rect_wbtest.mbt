// Whitebox tests for Session::window_damage_rect_list multi-rect damage and
// sequential kit-style per-rect `draw_region` partial painting.

#derive(Eq)
priv struct MrModel {
  q : String
  extra : Int
}

fn mr_view(m : MrModel, emit : @cmd.Emit[String]) -> @html.Html {
  let rows : Array[@html.Html] = []
  for i = 0; i < 12; i = i + 1 {
    let id = "mr-row-" + i.to_string()
    rows.push(
      @html.div(
        id=id,
        style=@style.Style::new()
          .width(420.0)
          .height(40.0)
          .bg(@style.Color::rgb(30, 34, 44))
          .hover(@style.Style::new().bg(@style.Color::rgb(48, 92, 160))),
        [
          @html.span(
            style=@style.Style::new().font_size(15.0).color(@style.Color::rgb(220, 226, 238)),
            "Item number " + i.to_string() + " " + m.q,
          ),
        ],
      ),
    )
  }
  @html.div(
    style=@style.Style::new().flex_col().width(480.0).height(700.0).bg(@style.Color::rgb(14, 16, 22)),
    [
      @html.input(
        id="mr-q",
        value=m.q,
        on_input=@cmd.Emit(fn(s : String) { emit("q:" + s) }),
      ),
      @html.button(
        id="mr-btn",
        on_click=emit("inc"),
        style=@style.Style::new().width(140.0).height(32.0),
        "extra " + m.extra.to_string(),
      ),
      @html.div(style=@style.Style::new().flex_col(), rows),
    ],
  )
}

test "window_damage_rect_list multi-rect sequential draw_region equals full frame" {
  reset_runtime()
  @kit.text_sync()
  let app = elmish(
    model={ q: "", extra: 0 },
    view=mr_view,
    update=fn(m : MrModel, msg : String, _emit : @cmd.Emit[String]) -> (MrModel, @cmd.Cmd) {
      if msg == "inc" {
        ({ ..m, extra: m.extra + 1 }, @cmd.none)
      } else if msg.has_prefix("q:") {
        ({ ..m, q: msg[2:].to_owned() }, @cmd.none)
      } else {
        (m, @cmd.none)
      }
    },
  )
  let w : Int32 = 480
  let h : Int32 = 700
  let s = app.mount_headless(width=w, height=h)
  let r_win = @kit.Raster::new(w, h).unwrap()
  let r_ref = @kit.Raster::new(w, h).unwrap()
  let kit_bg : @kit.Rgba = { r: 0.12, g: 0.12, b: 0.14, a: 1.0 }

  let paint_like_kit = fn(label : String) -> Unit raise Error {
    // Mirrors kit `render_frame`: damage was queued by `flush`/`tick` against
    // `win_nodes` before any draw; `queue_window_damage` runs via `mark_window_repaint`.
    s.mark_window_repaint()
    let cur = s.nodes.val
    let cur_ov = session_overlay_snapshot(s.island.val, cur)
    let rects = s.window_damage_rect_list(cur, cur_ov, w, h)
    match rects {
      None => {
        s.render_window_draw(r_win, w, h, None)
      }
      Some(rs) =>
        for r in rs {
          if r.2 > 0 && r.3 > 0 {
            // kit `draw_region` fills region bg inside clip before tree draw.
            apply_raster_clip(r_win, (r.0, r.1, r.2, r.3))
            r_win.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), kit_bg)
            r_win.set_clip_none()
            s.render_window_draw(r_win, w, h, Some((r.0, r.1, r.2, r.3)))
          }
        }
    }
    s.paint_prepared(r_ref, s.nodes.val, w, h)
    if r_win.pixels().unwrap() != r_ref.pixels().unwrap() {
      fail("multi-rect partial differs from full frame at " + label)
    }
  }

  // Seed initial full frame on r_win.
  s.render_window_draw(r_win, w, h, None)
  paint_like_kit("initial unchanged")

  let (x0, y0, _, _) = s.bounds("mr-row-1").unwrap()
  let (x1, y1, _, _) = s.bounds("mr-row-8").unwrap()
  let mut saw_multi = false

  for step = 0; step < 8; step = step + 1 {
    let _ = s.mouse_move(x0 + 40.0, y0 + 10.0)
    paint_like_kit("hover row1 tick " + step.to_string())
    let _ = s.mouse_move(x1 + 180.0, y1 + 10.0)
    s.tick(16)
    let cur = s.nodes.val
    let cur_ov = session_overlay_snapshot(s.island.val, cur)
    match s.window_damage_rect_list(cur, cur_ov, w, h) {
      Some(rs) => if rs.length() > 1 { saw_multi = true }
      None => ()
    }
    paint_like_kit("hover jump row1->row8 tick " + step.to_string())
  }
  assert_true(saw_multi)

  // Model update via native island input and button click, partial vs full.
  s.type_text("abcd", into="mr-q")
  s.tick(30)
  paint_like_kit("island typing")
  let _ = s.click_id("mr-btn")
  s.tick(50)
  paint_like_kit("button click")
  let _ = s.wheel(200.0, 400.0, 0.0, 60.0)
  paint_like_kit("wheel scroll")

  s.free()
  reset_runtime()
  @kit.text_sync()
}


test "rounded overflow clip partial paint matches full paint across clips" {
  reset_runtime()
  @kit.text_sync()
  let app = new(fn() {
    val_new(fn() {
    @html.div(
      style=@style.Style::new().width(360.0).height(360.0).bg(@style.Color::rgb(12, 14, 20)),
      [
        @html.div(
          id="rc-box",
          style=@style.Style::new()
            .width(300.0)
            .height(260.0)
            .margin_all(16.0)
            .radius(16.0)
            .overflow(@style.Overflow::Hidden)
            .bg(@style.Color::rgb(28, 32, 44)),
          [
            @html.div(
              style=@style.Style::new().height(40.0).margin_all(10.0).radius(10.0).bg(@style.Color::rgb(44, 88, 150)),
              [@html.span("Header card")],
            ),
            @html.div(
              style=@style.Style::new().height(60.0).margin_all(10.0).bg(@style.Color::rgb(180, 60, 80)),
              [@html.span("Accent block")],
            ),
            @html.div(
              style=@style.Style::new().height(120.0).margin_all(10.0).radius(12.0)
                .bg_paint(@style.LinearGradient(90.0, [
                  { offset: 0.0, color: @style.Color::rgb(30, 120, 200) },
                  { offset: 1.0, color: @style.Color::rgb(90, 30, 140) },
                ])),
              [@html.span("Gradient")],
            ),
          ],
        ),
      ],
    )
    })
  })
  let w : Int32 = 360
  let h : Int32 = 360
  let s = app.mount_headless(width=w, height=h)
  let r_full = @kit.Raster::new(w, h).unwrap()
  let r_part = @kit.Raster::new(w, h).unwrap()
  s.paint_prepared(r_full, s.nodes.val, w, h)
  let clips : Array[(Int32, Int32, Int32, Int32)] = [
    (0, 0, 360, 360),
    (16, 16, 300, 60),
    (20, 120, 120, 90),
    (100, 180, 200, 80),
    (5, 5, 30, 30),
    (240, 20, 80, 60),
  ]
  for pc in clips {
    s.paint_prepared(r_part, s.nodes.val, w, h)
    apply_raster_clip(r_part, pc)
    r_part.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), { r: 0.12, g: 0.12, b: 0.14, a: 1.0 })
    r_part.set_clip_none()
    s.paint_prepared(r_part, s.nodes.val, w, h, paint_clip=pc)
    if r_part.pixels().unwrap() != r_full.pixels().unwrap() {
      fail("rounded clip partial differs from full at clip")
    }
  }
  s.free()
  reset_runtime()
  @kit.text_sync()
}
