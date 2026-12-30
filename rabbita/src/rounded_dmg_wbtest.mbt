// Whitebox tests verifying rounded `overflow: hidden` child layers paint
// damage-clipped regions pixel-identically to full paints (pooled C mask path).

#derive(Eq)
priv struct RdModel {
  hot : Bool
}

fn rd_card(col : @style.Color, r : Double) -> @style.Style {
  @style.Style::new()
    .width(170.0)
    .height(120.0)
    .radius(r)
    .overflow(@style.Hidden)
    .bg_paint(
      @style.LinearGradient(40.0, [
        { offset: 0.0, color: col },
        { offset: 1.0, color: @style.Color::rgb(22, 28, 46) },
      ]),
    )
    .border(@style.Border::new(2.0, @style.Color::rgba(220, 230, 250, 0.7)).radius(r))
}

fn rd_view(m : RdModel) -> @html.Html {
  @html.div(
    style=@style.Style::new()
      .flex_col()
      .gap(10.0)
      .padding(@style.Edge::all(12.0))
      .width(420.0)
      .height(420.0)
      .bg(@style.Color::rgb(15, 17, 24)),
    [
      @html.div(
        id="rd-a",
        style=rd_card(@style.Color::rgb(180, 60, 90), 22.0),
        [
          @html.div(
            style=@style.Style::new()
              .width(220.0)
              .height(34.0)
              .margin_all(8.0)
              .radius(9.0)
              .overflow(@style.Hidden)
              .bg(@style.Color::rgba(250, 210, 70, 0.85)),
            [@html.span("Wide inner bar")],
          ),
          @html.div(
            style=@style.Style::new()
              .width(60.0)
              .height(40.0)
              .margin_all(6.0)
              .radius(12.0)
              .bg(@style.Color::rgb(50, 140, 220)),
            [@html.nothing],
          ),
        ],
      ),
      @html.div(
        id="rd-b",
        style=rd_card(
          if m.hot {
            @style.Color::rgb(50, 170, 120)
          } else {
            @style.Color::rgb(60, 90, 180)
          },
          30.0,
        ),
        [
          @html.span(
            style=@style.Style::new().font_size(16.0).color(@style.Color::rgb(245, 240, 225)),
            "Second rounded card",
          ),
        ],
      ),
    ],
  )
}

test "rounded-clip partial damage rects and tight corner clips equal full paint" {
  reset_runtime()
  @kit.text_sync()
  let m0 : RdModel = { hot: false }
  let app = elmish(
    model=m0,
    view=fn(m : RdModel, _emit : @cmd.Emit[Bool]) { rd_view(m) },
    update=fn(_m : RdModel, msg : Bool, _emit : @cmd.Emit[Bool]) -> (RdModel, @cmd.Cmd) {
      ({ hot: msg }, @cmd.none)
    },
  )
  let w : Int32 = 420
  let h : Int32 = 420
  let s = app.mount_headless(width=w, height=h)
  let r_win = @kit.Raster::new(w, h).unwrap()
  let r_ref = @kit.Raster::new(w, h).unwrap()
  let kit_bg : @kit.Rgba = { r: 0.12, g: 0.12, b: 0.14, a: 1.0 }

  let paint_seq = fn(rects : Array[(Int32, Int32, Int32, Int32)], label : String) -> Unit raise Error {
    for r in rects {
      if r.2 > 0 && r.3 > 0 {
        apply_raster_clip(r_win, (r.0, r.1, r.2, r.3))
        r_win.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), kit_bg)
        r_win.set_clip_none()
        s.render_window_draw(r_win, w, h, Some((r.0, r.1, r.2, r.3)))
      }
    }
    s.paint_prepared(r_ref, s.nodes.val, w, h)
    if r_win.pixels().unwrap() != r_ref.pixels().unwrap() {
      fail("rounded partial differs from full at " + label)
    }
  }

  s.render_window_draw(r_win, w, h, None)

  // Tight 18x18 corner rects directly over rounded AA corners and seams.
  let (ax, ay, aw, _ah) = s.bounds("rd-a").unwrap()
  let (bx, by, bw, bh) = s.bounds("rd-b").unwrap()
  let corner_rects : Array[(Int32, Int32, Int32, Int32)] = [
    (ax.to_int() - 2, ay.to_int() - 2, 24, 24),
    ((ax + aw).to_int() - 22, ay.to_int() - 2, 24, 24),
    ((bx).to_int() + 10, (by + bh).to_int() - 22, 36, 28),
    ((bx + bw / 2.0).to_int() - 30, (by + bh / 2.0).to_int() - 20, 60, 40),
  ]
  paint_seq(corner_rects, "initial tight corners")

  // Sequential multi-rect damage from real model/hover changes.
  let _ = s.mouse_move(bx + 30.0, by + 30.0)
  s.tick(50)
  s.mark_window_repaint()
  let cur1 = s.nodes.val
  let rs1 = s.window_damage_rect_list(
    cur1, session_overlay_snapshot(s.island.val, cur1), w, h,
  )
  match rs1 {
    None => s.render_window_draw(r_win, w, h, None)
    Some(rects) => paint_seq(rects, "after hover multi-rect")
  }
  s.paint_prepared(r_ref, s.nodes.val, w, h)
  assert_true(r_win.pixels().unwrap() == r_ref.pixels().unwrap())

  let _ = s.click(bx + 40.0, by + 40.0)
  let _ = s.mouse_move(2.0, 418.0)
  s.flush()
  s.tick(220)
  s.mark_window_repaint()
  let cur2 = s.nodes.val
  let rs2 = s.window_damage_rect_list(
    cur2, session_overlay_snapshot(s.island.val, cur2), w, h,
  )
  match rs2 {
    None => s.render_window_draw(r_win, w, h, None)
    Some(rects) => paint_seq(rects, "after leave settle")
  }
  s.paint_prepared(r_ref, s.nodes.val, w, h)
  assert_true(r_win.pixels().unwrap() == r_ref.pixels().unwrap())

  s.free()
  reset_runtime()
  @kit.text_sync()
}
