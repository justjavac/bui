// Tests for native canvas elements, hover boundary events and the
// animation-frame keep-alive flag in the @ui runtime.

///|
fn ct_pixel_bgr(s : @ui.Session, x : Int32, y : Int32) -> (Int32, Int32, Int32) {
  let px = s.pixels().unwrap()
  let o = (y * s.width() + x) * 4
  (px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int())
}

///|
test "canvas painter draws clipped to the rounded box" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(id="box", style=@style.Style::new().width(100.0).height(60.0), [
        @ui.canvas(
          "cv",
          fn(raster, x, y, w, h) {
            raster.fill_rect(x, y, w, h, { r: 1.0, g: 0.0, b: 0.0, a: 1.0, })
          },
          style=@style.Style::new()
            .absolute()
            .left(0.0)
            .top(0.0)
            .width(100.0)
            .height(60.0)
            .radius(20.0),
        ),
      ]),
    )
  })
  let s = app.mount_headless(width=100, height=60)
  let (b, g, r) = ct_pixel_bgr(s, 50, 30)
  inspect(r, content="255")
  inspect(g, content="0")
  inspect(b, content="0")
  // inside the rounded corner (radius 20): pixel (10,10) is inside the arc
  let (b2, g2, r2) = ct_pixel_bgr(s, 10, 10)
  inspect(r2, content="255")
  inspect(g2, content="0")
  inspect(b2, content="0")
  // outside the arc: pixel (2,2) shows the theme background (30,30,46)
  let (bb, gb, rb) = ct_pixel_bgr(s, 2, 2)
  inspect(rb, content="30")
  inspect(gb, content="30")
  inspect(bb, content="46")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "canvas painter respects element opacity" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @ui.canvas(
        "cv",
        fn(raster, x, y, w, h) {
          raster.fill_rect(x, y, w, h, { r: 1.0, g: 0.0, b: 0.0, a: 1.0, })
        },
        style=@style.Style::new().width(100.0).height(60.0).opacity(0.5),
      ),
    )
  })
  let s = app.mount_headless(width=100, height=60)
  let (b, g, r) = ct_pixel_bgr(s, 50, 30)
  // 50% red over (30,30,46)
  assert_true(r >= 135 && r <= 150)
  assert_true(g >= 10 && g <= 20)
  assert_true(b >= 18 && b <= 28)
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
#derive(Eq)
priv struct HoverModel {
  entered : Int32
  left : Int32
  moves : Int32
}

///|
priv enum HoverMsg {
  Enter
  Leave
  Move
}

///|
fn hover_app() -> @ui.App {
  @ui.new(fn() {
    let (m, emit) = @ui.create_pure_state({ entered: 0, left: 0, moves: 0, }, update=fn(
      m : HoverModel,
      msg : HoverMsg,
    ) -> HoverModel {
      match msg {
        Enter => { ..m, entered: m.entered + 1, }
        Leave => { ..m, left: m.left + 1, }
        Move => { ..m, moves: m.moves + 1, }
      }
    })
    m.view(fn(m : HoverModel) {
      @html.div(
        id="outer",
        style=@style.Style::new().relative().width(200.0).height(200.0),
        [
          @html.div(
            id="box",
            style=@style.Style::new()
              .absolute()
              .left(20.0)
              .top(20.0)
              .width(100.0)
              .height(100.0),
            attrs=@html.Attrs::build()
              .on_mouseenter(fn(_d) { emit(Enter) })
              .on_mouseleave(fn(_d) { emit(Leave) })
              .on_mouse("mousemove", @cmd.Emit(fn(_m) { emit(Move) })),
            [
              @html.span(id="state", "e=" + m.entered.to_string()),
              @html.span(id="left", "l=" + m.left.to_string()),
              @html.span(id="moves", "m=" + m.moves.to_string()),
            ],
          ),
        ],
      )
    })
  })
}

///|
test "mouseenter and mouseleave fire only when crossing element boundaries" {
  @ui.reset_runtime()
  let s = hover_app().mount_headless(width=200, height=200)
  let _ = s.mouse_move(50.0, 50.0)
  inspect(s.texts().join(","), content="e=1,l=0,m=1")
  // moving within the same element: mousemove only, no enter/leave
  let _ = s.mouse_move(70.0, 60.0)
  inspect(s.texts().join(","), content="e=1,l=0,m=2")
  // leaving the element
  let _ = s.mouse_move(150.0, 150.0)
  inspect(s.texts().join(","), content="e=1,l=1,m=2")
  // moving over blank space again: no repeat leave
  let _ = s.mouse_move(170.0, 170.0)
  inspect(s.texts().join(","), content="e=1,l=1,m=2")
  // re-entering
  let _ = s.mouse_move(50.0, 50.0)
  inspect(s.texts().join(","), content="e=2,l=1,m=3")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "on_animation_frame subscription keeps the session active" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (n, emit) = @ui.create_state(
      0,
      update=fn(
        n : Int32,
        _m : Int32,
        _e : @cmd.Emit[Int32],
      ) -> (Int32, @cmd.Cmd) {
        (n + 1, @cmd.none)
      },
      subscriptions=fn(_n : Int32, emit : @cmd.Emit[Int32]) {
        @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(1) }))
      },
    )
    n.view(fn(n : Int32) { @html.div(id="n", n.to_string()) })
  })
  let s = app.mount_headless(width=100, height=40)
  inspect(s.has_active_animations(), content="true")
  s.tick(16)
  inspect(s.texts().join(","), content="1")
  s.tick(16)
  inspect(s.texts().join(","), content="2")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}
