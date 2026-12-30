// Pixel-level runtime tests for P5 `transform` layers and CSS `filter`
// post-processing (translate/rotate/scale, grayscale/brightness/invert/
// contrast, Gaussian blur, drop shadow, transformed hit testing and
// transform transitions).

///|
fn tfx_pixel_bgr(
  s : @ui.Session,
  x : Int32,
  y : Int32,
) -> (Int32, Int32, Int32) {
  let px = s.pixels().unwrap()
  let w = s.width()
  let o = (y * w + x) * 4
  (px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int())
}

///|
fn tfx_bg(p : (Int32, Int32, Int32)) -> Bool {
  p.0 >= 38 && p.0 <= 42 && p.1 >= 38 && p.1 <= 42 && p.2 >= 38 && p.2 <= 42
}

///|
test "transform translate moves the layer, its subtree and hit testing" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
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
          id="stage",
          style=@style.Style::new()
            .width(120.0)
            .height(100.0)
            .bg(@style.Color::rgb(40, 40, 40)),
          [
            @html.div(
              id="btn",
              on_click=emit(1),
              style=@style.Style::new()
                .absolute()
                .left(0.0)
                .top(0.0)
                .width(20.0)
                .height(20.0)
                .bg(@style.Color::rgb(200, 0, 0))
                .translate(60.0, 40.0),
              [
                @html.div(
                  id="inner",
                  style=@style.Style::new()
                    .absolute()
                    .left(10.0)
                    .top(0.0)
                    .width(10.0)
                    .height(20.0)
                    .bg(@style.Color::rgb(0, 200, 0)),
                  empty_kids,
                ),
              ],
            ),
          ],
        ),
        @html.span(id="count", n.to_string()),
      ])
    })
  })
  let s = app.mount_headless(width=160, height=150)
  // original layout position stays empty
  assert_true(tfx_bg(tfx_pixel_bgr(s, 5, 5)))
  // translated box: red at (60..80, 40..60); its child occupies x 70..80
  inspect(tfx_pixel_bgr(s, 65, 50), content="(0, 0, 200)")
  inspect(tfx_pixel_bgr(s, 75, 50), content="(0, 200, 0)")
  assert_true(tfx_bg(tfx_pixel_bgr(s, 85, 50)))
  // clicking the original location misses the transformed button
  let _ = s.click(5.0, 5.0)
  inspect(s.has_text("0"), content="true")
  // clicking the moved position hits it through the inverse transform
  let _ = s.click(65.0, 50.0)
  inspect(s.has_text("1"), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "transform rotate and scale draw around the element center" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(id="root", style=@style.Style::new().flex_col(), [
        @html.div(
          id="stage1",
          style=@style.Style::new()
            .width(120.0)
            .height(60.0)
            .bg(@style.Color::rgb(40, 40, 40)),
          [
            @html.div(
              id="bar",
              style=@style.Style::new()
                .absolute()
                .left(40.0)
                .top(20.0)
                .width(40.0)
                .height(20.0)
                .bg(@style.Color::rgb(0, 0, 200))
                .rotate(90.0),
              empty_kids,
            ),
          ],
        ),
        @html.div(
          id="stage2",
          style=@style.Style::new()
            .width(120.0)
            .height(100.0)
            .bg(@style.Color::rgb(40, 40, 40)),
          [
            @html.div(
              id="sq",
              style=@style.Style::new()
                .absolute()
                .left(40.0)
                .top(40.0)
                .width(20.0)
                .height(20.0)
                .bg(@style.Color::rgb(200, 0, 0))
                .scale(2.0),
              empty_kids,
            ),
          ],
        ),
      ]),
    )
  })
  let s = app.mount_headless(width=160, height=200)
  // bar: 40x20 rotated 90 deg around its centre -> 20x40 vertical
  let (bx, by, bw, bh) = s.bounds("bar").unwrap()
  let bcx = (bx + bw / 2.0).to_int()
  let bcy = (by + bh / 2.0).to_int()
  inspect(tfx_pixel_bgr(s, bcx, bcy).to_string(), content="(200, 0, 0)")
  // 12 px above centre: now inside the tall rotated bar
  inspect(tfx_pixel_bgr(s, bcx, bcy - 12).to_string(), content="(200, 0, 0)")
  // 15 px left of centre: was inside the unrotated wide box, outside the
  // rotated tall box
  assert_true(tfx_bg(tfx_pixel_bgr(s, bcx - 15, bcy)))
  // sq: 20x20 scaled 2x around its centre -> 40x40
  let (sx, sy, sw, sh) = s.bounds("sq").unwrap()
  let scx = (sx + sw / 2.0).to_int()
  let scy = (sy + sh / 2.0).to_int()
  inspect(tfx_pixel_bgr(s, scx, scy).to_string(), content="(0, 0, 200)")
  // 15 px left: outside the original 10 px half-width, inside the scaled 20 px
  inspect(tfx_pixel_bgr(s, scx - 15, scy).to_string(), content="(0, 0, 200)")
  assert_true(tfx_bg(tfx_pixel_bgr(s, scx - 25, scy)))
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "filters grayscale, brightness, invert and contrast transform pixels" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(190.0)
          .height(40.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="g",
            style=@style.Style::new()
              .absolute()
              .left(10.0)
              .top(10.0)
              .width(20.0)
              .height(20.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .grayscale(1.0),
            empty_kids,
          ),
          @html.div(
            id="b",
            style=@style.Style::new()
              .absolute()
              .left(50.0)
              .top(10.0)
              .width(20.0)
              .height(20.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .brightness(0.5),
            empty_kids,
          ),
          @html.div(
            id="i",
            style=@style.Style::new()
              .absolute()
              .left(90.0)
              .top(10.0)
              .width(20.0)
              .height(20.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .invert(1.0),
            empty_kids,
          ),
          @html.div(
            id="c",
            style=@style.Style::new()
              .absolute()
              .left(130.0)
              .top(10.0)
              .width(20.0)
              .height(20.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .contrast(0.5),
            empty_kids,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=220, height=80)
  // grayscale red 200 -> luminance 42.5 (BGR equal gray)
  let (gb, gg, gr) = tfx_pixel_bgr(s, 20, 20)
  assert_true((gb - gg).abs() <= 1 && (gg - gr).abs() <= 1)
  assert_true(gr >= 42 && gr <= 44)
  // brightness(0.5): red 200 -> 100
  inspect(tfx_pixel_bgr(s, 60, 20).to_string(), content="(0, 0, 100)")
  // invert(1): red 200 -> (55, 255, 255)
  inspect(tfx_pixel_bgr(s, 100, 20).to_string(), content="(255, 255, 55)")
  // contrast(0.5): channels move halfway toward 0.5: r 164, g/b 64
  let (cb, cg, cr) = tfx_pixel_bgr(s, 140, 20)
  assert_true((cr - 164).abs() <= 2)
  assert_true((cg - 64).abs() <= 2)
  assert_true((cb - 64).abs() <= 2)
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "blur spreads outside the box and drop-shadow darkens underneath" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new()
          .width(160.0)
          .height(80.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="blurred",
            style=@style.Style::new()
              .absolute()
              .left(20.0)
              .top(20.0)
              .width(20.0)
              .height(20.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .blur(3.0),
            empty_kids,
          ),
          @html.div(
            id="shadowed",
            style=@style.Style::new()
              .absolute()
              .left(80.0)
              .top(20.0)
              .width(20.0)
              .height(20.0)
              .bg(@style.Color::rgb(0, 200, 0))
              .drop_shadow(
                @style.Shadow::new(
                  x=6.0,
                  y=6.0,
                  blur=2.0,
                  color=@style.Color::rgba(0, 0, 0, 1.0),
                ),
              ),
            empty_kids,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=200, height=100)
  // blur: centre stays red, 5 px outside the box gets a red tint, far is bg
  let (_, _, center_r) = tfx_pixel_bgr(s, 30, 30)
  assert_true(center_r > 150)
  let (eb, _, er) = tfx_pixel_bgr(s, 45, 30)
  // the blur tail adds a red tint outside the box while B stays near theme bg
  assert_true(er > eb + 4 && er < 190)
  assert_true(tfx_bg(tfx_pixel_bgr(s, 70, 30)))
  // drop shadow: the green box itself is intact; just outside its lower-right
  // corner the black shadow darkens the stage background
  inspect(tfx_pixel_bgr(s, 90, 30).to_string(), content="(0, 200, 0)")
  let (sb, sg, sr) = tfx_pixel_bgr(s, 104, 44)
  assert_true(sb < 38 && sg < 38 && sr < 38)
  assert_true(tfx_bg(tfx_pixel_bgr(s, 130, 60)))
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "transition animates transform over the virtual clock" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let (on, emit) = @ui.create_pure_state(false, update=fn(
    _b : Bool,
    msg : Bool,
  ) -> Bool {
    msg
  })
  let app = @ui.new(fn() {
    on.view(fn(active : Bool) -> @html.Html {
      let tf = if active {
        @style.Transform::translate(80.0, 0.0)
      } else {
        @style.Transform::new()
      }
      @html.div(id="root", style=@style.Style::new().flex_col(), [
        @html.button(id="go", on_click=emit(true), "go"),
        @html.div(
          id="track",
          style=@style.Style::new()
            .width(120.0)
            .height(60.0)
            .bg(@style.Color::rgb(40, 40, 40)),
          [
            @html.div(
              id="box",
              style=@style.Style::new()
                .absolute()
                .left(0.0)
                .top(20.0)
                .width(20.0)
                .height(20.0)
                .bg(@style.Color::rgb(200, 0, 0))
                .transform(tf)
                .transition([
                  @style.Transition::new("transform", 200, easing=@style.Linear),
                ]),
              empty_kids,
            ),
          ],
        ),
      ])
    })
  })
  let s = app.mount_headless(width=160, height=140)
  let (tx, ty, _, _) = s.bounds("track").unwrap()
  let gy = ty.to_int() + 30
  inspect(
    tfx_pixel_bgr(s, tx.to_int() + 10, gy).to_string(),
    content="(0, 0, 200)",
  )
  let (gx, gyb, gw, gh) = s.bounds("go").unwrap()
  let _ = s.click(gx + gw / 2.0, gyb + gh / 2.0)
  // started from the old (untranslated) position
  inspect(
    tfx_pixel_bgr(s, tx.to_int() + 10, gy).to_string(),
    content="(0, 0, 200)",
  )
  assert_true(tfx_bg(tfx_pixel_bgr(s, tx.to_int() + 90, gy)))
  inspect(s.has_active_animations(), content="true")
  s.tick(100)
  // halfway: translated 40 px
  assert_true(tfx_bg(tfx_pixel_bgr(s, tx.to_int() + 10, gy)))
  inspect(
    tfx_pixel_bgr(s, tx.to_int() + 50, gy).to_string(),
    content="(0, 0, 200)",
  )
  s.tick(100)
  assert_true(tfx_bg(tfx_pixel_bgr(s, tx.to_int() + 50, gy)))
  inspect(
    tfx_pixel_bgr(s, tx.to_int() + 90, gy).to_string(),
    content="(0, 0, 200)",
  )
  inspect(s.has_active_animations(), content="false")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}
