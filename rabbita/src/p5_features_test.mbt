// Pixel-level tests for the P5 runtime features: backdrop-filter, clip-path,
// per-corner radii, radial gradients, transform-origin, perspective/3D,
// mix-blend-mode, scroll containers/scrollbars and rounded overflow clipping.

///|
fn p5_bgr(s : @ui.Session, x : Int32, y : Int32) -> (Int32, Int32, Int32) {
  let px = s.pixels().unwrap()
  let w = s.width()
  let o = (y * w + x) * 4
  (px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int())
}

///|
fn p5_is_stage(p : (Int32, Int32, Int32)) -> Bool {
  p.0 >= 38 && p.0 <= 42 && p.1 >= 38 && p.1 <= 42 && p.2 >= 38 && p.2 <= 42
}

///|
test "backdrop-filter blurs pixels behind the element without affecting outside" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(140.0)
          .height(70.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="band",
            style=@style.Style::new()
              .absolute()
              .left(20.0)
              .top(10.0)
              .width(20.0)
              .height(40.0)
              .bg(@style.Color::rgb(200, 0, 0)),
            empty,
          ),
          @html.div(
            id="blur",
            style=@style.Style::new()
              .absolute()
              .left(30.0)
              .top(10.0)
              .width(30.0)
              .height(40.0)
              .backdrop_blur(4.0),
            empty,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=180, height=100)
  // inside the blur overlay over the red band: red is blurred down
  let (bb, bg, br) = p5_bgr(s, 38, 30)
  assert_true(br > 30 && br < 195)
  assert_true(bb > 8 && bg > 8)
  // the blur spreads beyond the band inside the overlay
  let (_, _, br2) = p5_bgr(s, 43, 30)
  assert_true(br2 > 42)
  // outside the overlay the backdrop is unchanged
  assert_true(p5_is_stage(p5_bgr(s, 70, 30)))
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "backdrop grayscale filters the covered backdrop" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(120.0)
          .height(60.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="band",
            style=@style.Style::new()
              .absolute()
              .left(20.0)
              .top(10.0)
              .width(60.0)
              .height(40.0)
              .bg(@style.Color::rgb(200, 0, 0)),
            empty,
          ),
          @html.div(
            id="overlay",
            style=@style.Style::new()
              .absolute()
              .left(30.0)
              .top(15.0)
              .width(30.0)
              .height(30.0)
              .backdrop_filter(@style.Grayscale(1.0)),
            empty,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=160, height=90)
  // grayscale red 200 -> ~43 gray
  let (gb, gg, gr) = p5_bgr(s, 40, 30)
  assert_true((gb - gg).abs() <= 1 && (gg - gr).abs() <= 1)
  assert_true(gr >= 41 && gr <= 46)
  // outside the overlay the red band is unchanged
  inspect(p5_bgr(s, 65, 30).to_string(), content="(0, 0, 200)")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "clip-path masks circles, polygons and insets" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(260.0)
          .height(100.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="circle",
            style=@style.Style::new()
              .absolute()
              .left(10.0)
              .top(10.0)
              .width(60.0)
              .height(60.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .clip_path(@style.ClipPath::circle(25.0)),
            empty,
          ),
          @html.div(
            id="poly",
            style=@style.Style::new()
              .absolute()
              .left(80.0)
              .top(10.0)
              .width(60.0)
              .height(60.0)
              .bg(@style.Color::rgb(0, 200, 0))
              .clip_path(
                @style.ClipPath::polygon([
                  (50.0, 0.0),
                  (100.0, 100.0),
                  (0.0, 100.0),
                ]),
              ),
            empty,
          ),
          @html.div(
            id="inset",
            style=@style.Style::new()
              .absolute()
              .left(150.0)
              .top(10.0)
              .width(60.0)
              .height(60.0)
              .bg(@style.Color::rgb(0, 0, 200))
              .clip_path(
                @style.ClipPath::inset(10.0, 10.0, 10.0, 10.0, round=8.0),
              ),
            empty,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=280, height=120)
  // circle: 25% of the 60x60 box -> radius 15 around (40, 40)
  inspect(p5_bgr(s, 40, 40).to_string(), content="(0, 0, 200)")
  assert_true(p5_is_stage(p5_bgr(s, 40, 22)))
  // polygon: bottom triangle of the 60x60 box at (80, 10)
  inspect(p5_bgr(s, 110, 55).to_string(), content="(0, 200, 0)")
  assert_true(p5_is_stage(p5_bgr(s, 88, 18)))
  // inset: centre blue, corner outside the rounded inset is background
  inspect(p5_bgr(s, 180, 40).to_string(), content="(200, 0, 0)")
  assert_true(p5_is_stage(p5_bgr(s, 153, 13)))
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "per-corner radii clip backgrounds, gradients, radial and overflow" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(340.0)
          .height(110.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="corner",
            style=@style.Style::new()
              .absolute()
              .left(10.0)
              .top(10.0)
              .width(80.0)
              .height(80.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .corners(@style.Corners::new(30.0, 0.0, 0.0, 0.0)),
            empty,
          ),
          @html.div(
            id="grad",
            style=@style.Style::new()
              .absolute()
              .left(100.0)
              .top(10.0)
              .width(60.0)
              .height(60.0)
              .radius(20.0)
              .bg_paint(
                @style.LinearGradient(90.0, [
                  { offset: 0.0, color: @style.Color::rgb(255, 0, 0), },
                  { offset: 1.0, color: @style.Color::rgb(0, 0, 255), },
                ]),
              ),
            empty,
          ),
          @html.div(
            id="radial",
            style=@style.Style::new()
              .absolute()
              .left(170.0)
              .top(10.0)
              .width(80.0)
              .height(80.0)
              .bg_paint(
                @style.Paint::radial(50.0, 50.0, 50.0, [
                  { offset: 0.0, color: @style.Color::rgb(255, 0, 0), },
                  { offset: 1.0, color: @style.Color::rgb(0, 0, 255), },
                ]),
              ),
            empty,
          ),
          @html.div(
            id="clipParent",
            style=@style.Style::new()
              .absolute()
              .left(260.0)
              .top(10.0)
              .width(60.0)
              .height(60.0)
              .overflow_xy(@style.Hidden, @style.Hidden)
              .radius(20.0)
              .bg(@style.Color::rgb(40, 40, 40)),
            [
              @html.div(
                id="clipChild",
                style=@style.Style::new()
                  .absolute()
                  .left(0.0)
                  .top(0.0)
                  .width(60.0)
                  .height(60.0)
                  .bg(@style.Color::rgb(0, 200, 0)),
                empty,
              ),
            ],
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=360, height=130)
  // corner box: top-left radius 30 cuts the corner; other corners square
  assert_true(p5_is_stage(p5_bgr(s, 12, 12)))
  inspect(p5_bgr(s, 85, 15).to_string(), content="(0, 0, 200)")
  inspect(p5_bgr(s, 15, 85).to_string(), content="(0, 0, 200)")
  inspect(p5_bgr(s, 50, 50).to_string(), content="(0, 0, 200)")
  // gradient with rounded corners: corner outside, centre painted red/blue mix
  assert_true(p5_is_stage(p5_bgr(s, 103, 13)))
  let (gb, _, gr) = p5_bgr(s, 130, 40)
  assert_true(gb > 30 && gr > 30)
  // radial: red centre, 50% blend at radius 20, blue near the corner
  let (cb, _, cr) = p5_bgr(s, 210, 50)
  assert_true(cr > 180 && cb < 80)
  let (rb, _, rr) = p5_bgr(s, 220, 50)
  assert_true(rr > 60 && rr < 180 && rb > 60 && rb < 180)
  let (eb, _, er) = p5_bgr(s, 175, 15)
  assert_true(eb > 150 && er < 80)
  // rounded overflow: green child clipped to the rounded parent; corner shows bg
  inspect(p5_bgr(s, 290, 40).to_string(), content="(0, 200, 0)")
  let corner = p5_bgr(s, 262, 12)
  assert_true(corner.1 < 100)
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "transform-origin rotates and scales around explicit origins" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(140.0)
          .height(120.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="rot",
            style=@style.Style::new()
              .absolute()
              .left(40.0)
              .top(20.0)
              .width(20.0)
              .height(40.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .rotate(90.0)
              .transform_origin(@style.Origin::top_left()),
            empty,
          ),
          @html.div(
            id="sc",
            style=@style.Style::new()
              .absolute()
              .left(80.0)
              .top(20.0)
              .width(20.0)
              .height(20.0)
              .bg(@style.Color::rgb(0, 200, 0))
              .scale(2.0)
              .transform_origin(@style.Origin::top_left()),
            empty,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=160, height=140)
  // rot box (40..60, 20..60) rotated 90deg clockwise around its top-left
  // (40, 20) becomes a horizontal strip (0..40, 20..40)
  inspect(p5_bgr(s, 20, 30).to_string(), content="(0, 0, 200)")
  assert_true(p5_is_stage(p5_bgr(s, 45, 55)))
  // sc box (80..100, 20..40) scaled 2x from top-left -> (80..120, 20..60)
  inspect(p5_bgr(s, 115, 55).to_string(), content="(0, 200, 0)")
  assert_true(p5_is_stage(p5_bgr(s, 85, 65)))
  inspect(p5_bgr(s, 85, 25).to_string(), content="(0, 200, 0)")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "3D rotation compresses layers around the centre" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(200.0)
          .height(140.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="row",
            style=@style.Style::new()
              .absolute()
              .left(20.0)
              .top(20.0)
              .width(60.0)
              .height(60.0)
              .bg(@style.Color::rgb(0, 0, 200))
              .rotate_x(60.0),
            empty,
          ),
          @html.div(
            id="card",
            style=@style.Style::new()
              .absolute()
              .left(110.0)
              .top(40.0)
              .width(70.0)
              .height(70.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .transform(
                @style.Transform::perspective(200.0).then(
                  @style.Transform::rotate_y(60.0),
                ),
              ),
            empty,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=220, height=160)
  // rotateX(60) around centre: 60x60 box (y 20..80) shrinks to y 35..65
  let (rb, _, _) = p5_bgr(s, 50, 50)
  assert_true(rb > 150)
  assert_true(p5_is_stage(p5_bgr(s, 50, 24)))
  // perspective(200) + rotateY(60) keeps the card centre painted and narrows it
  let (_, _, cr) = p5_bgr(s, 145, 75)
  assert_true(cr > 100)
  assert_true(p5_is_stage(p5_bgr(s, 115, 75)))
  assert_true(p5_is_stage(p5_bgr(s, 178, 75)))
  // parent perspective applies to a child with a 3D transform
  let app2 = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="pstage",
        style=@style.Style::new()
          .width(160.0)
          .height(120.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="scene",
            style=@style.Style::new()
              .absolute()
              .left(20.0)
              .top(20.0)
              .width(120.0)
              .height(80.0)
              .perspective(120.0),
            [
              @html.div(
                id="tilted",
                style=@style.Style::new()
                  .absolute()
                  .left(30.0)
                  .top(10.0)
                  .width(60.0)
                  .height(60.0)
                  .bg(@style.Color::rgb(0, 200, 0))
                  .rotate_y(55.0),
                empty,
              ),
            ],
          ),
        ],
      ),
    )
  })
  let s2 = app2.mount_headless(width=180, height=140)
  let (_, gg, _) = p5_bgr(s2, 80, 70)
  assert_true(gg > 100)
  s2.free()
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "mix-blend-mode multiplies and differences against the backdrop" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(160.0)
          .height(120.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="under",
            style=@style.Style::new()
              .absolute()
              .left(10.0)
              .top(10.0)
              .width(60.0)
              .height(30.0)
              .bg(@style.Color::rgb(200, 100, 50)),
            empty,
          ),
          @html.div(
            id="mul",
            style=@style.Style::new()
              .absolute()
              .left(30.0)
              .top(10.0)
              .width(60.0)
              .height(30.0)
              .bg(@style.Color::rgb(128, 128, 128))
              .mix_blend_mode(@style.Multiply),
            empty,
          ),
          @html.div(
            id="under2",
            style=@style.Style::new()
              .absolute()
              .left(10.0)
              .top(60.0)
              .width(60.0)
              .height(30.0)
              .bg(@style.Color::rgb(0, 0, 200)),
            empty,
          ),
          @html.div(
            id="diff",
            style=@style.Style::new()
              .absolute()
              .left(30.0)
              .top(60.0)
              .width(60.0)
              .height(30.0)
              .bg(@style.Color::rgb(0, 0, 100))
              .mix_blend_mode(@style.Difference),
            empty,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=180, height=140)
  // multiply in the overlap: (B,G,R) = (50,100,200)*(128,128,128)/255
  let (mb, mg, mr) = p5_bgr(s, 45, 25)
  assert_true(
    (mb - 25).abs() <= 2 && (mg - 50).abs() <= 2 && (mr - 100).abs() <= 2,
  )
  // multiply over the stage bg where only the source covers
  let (sb, _, _) = p5_bgr(s, 75, 25)
  assert_true((sb - 20).abs() <= 2)
  // difference: |200 - 100| = 100 in R, 0 in B/G
  let (db, dg, dr) = p5_bgr(s, 45, 75)
  assert_true((db - 100).abs() <= 2 && dg <= 2 && dr <= 2)
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "scroll containers move clipped children, show scrollbars and hit-test" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let (clicks, emit) = @ui.create_pure_state(0, update=fn(
    n : Int32,
    _m : Int32,
  ) -> Int32 {
    n + 1
  })
  let app = @ui.new(fn() {
    clicks.view(fn(n : Int32) -> @html.Html {
      @html.div(id="root", style=@style.Style::new().flex_col(), [
        @html.div(
          id="sc",
          style=@style.Style::new()
            .width(100.0)
            .height(60.0)
            .overflow_xy(@style.Visible, @style.Scroll)
            .bg(@style.Color::rgb(40, 40, 40)),
          [
            @html.div(
              id="band1",
              style=@style.Style::new()
                .absolute()
                .left(0.0)
                .top(0.0)
                .width(100.0)
                .height(100.0)
                .bg(@style.Color::rgb(200, 0, 0)),
              empty,
            ),
            @html.div(
              id="band2",
              style=@style.Style::new()
                .absolute()
                .left(0.0)
                .top(100.0)
                .width(100.0)
                .height(100.0)
                .bg(@style.Color::rgb(0, 0, 200)),
              empty,
            ),
            @html.div(
              id="late",
              on_click=emit(1),
              style=@style.Style::new()
                .absolute()
                .left(0.0)
                .top(120.0)
                .width(40.0)
                .height(20.0)
                .bg(@style.Color::rgb(0, 200, 0)),
              empty,
            ),
          ],
        ),
        @html.span(id="count", n.to_string()),
      ])
    })
  })
  let s = app.mount_headless(width=140, height=110)
  // initial scroll: red near the top, blue hidden below the viewport
  inspect(p5_bgr(s, 20, 20).to_string(), content="(0, 0, 200)")
  assert_true(s.scroll_bounds("sc").unwrap().3 > 100.0)
  let _ = s.scroll_to("sc", 0.0, 80.0)
  // content scrolled by 80: local y=20 shows content y=100.5 (blue band)
  inspect(p5_bgr(s, 20, 20).to_string(), content="(200, 0, 0)")
  assert_true((s.scroll_of("sc").unwrap().1 - 80.0).abs() < 0.01)
  // wheel scrolls the container under the pointer and clamps
  let _ = s.wheel(20.0, 20.0, 0.0, 20.0)
  assert_true((s.scroll_of("sc").unwrap().1 - 100.0).abs() < 0.01)
  inspect(p5_bgr(s, 20, 5).to_string(), content="(200, 0, 0)")
  // the wheel clamps at max scroll (140)
  let _ = s.wheel(20.0, 20.0, 0.0, 500.0)
  assert_true((s.scroll_of("sc").unwrap().1 - 140.0).abs() < 0.01)
  // scrollbar track/thumb at the right edge is not the plain stage bg
  let bar_px = p5_bgr(s, 95, 10)
  assert_true(!(bar_px.0 == 40 && bar_px.1 == 40 && bar_px.2 == 40))
  // the button at content y=120..140 is visible and clickable at scroll 100
  let _ = s.scroll_to("sc", 0.0, 100.0)
  inspect(p5_bgr(s, 20, 30).to_string(), content="(0, 200, 0)")
  let _ = s.click(20.0, 30.0)
  inspect(s.has_text("1"), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}
