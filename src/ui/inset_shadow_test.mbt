// Regression tests for CSS `inset` box-shadow painting: z-order above the
// element's own background, offset direction, padding-box clipping and
// rounded-corner masking.

///|
test "inset box-shadow paints above background with offset and stays inside padding box" {
  @ui.reset_runtime()
  let child = @html.div(
    style=@style.Style::new()
      .absolute()
      .left(10.0)
      .top(10.0)
      .width(100.0)
      .height(80.0)
      .bg(@style.Color::rgb(200, 200, 200))
      .radius(12.0)
      .shadow(
        @style.Shadow::new(
          x=0.0,
          y=8.0,
          blur=4.0,
          spread=0.0,
          color=@style.Color::rgba(0, 0, 0, 0.8),
          inset=true,
        ),
      ),
    "",
  )
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(120.0)
          .height(100.0)
          .bg(@style.Color::rgb(30, 30, 30)),
        [child],
      ),
    )
  })
  let s = app.mount_headless(width=120, height=100)
  let px = s.pixels().unwrap()
  let red_at = fn(x, y) { px[(y * 120 + x) * 4 + 2].to_int() }
  // Child spans y=10..90. With inset y=+8 the shadow band hugs the top inner edge.
  let top_r = red_at(60, 14)
  let center_r = red_at(60, 50)
  let bottom_r = red_at(60, 86)
  assert_true(top_r < center_r - 60)
  assert_true(top_r < bottom_r - 40)
  // Centre stays the solid background colour; shadow does not cover the middle.
  assert_true(center_r > 180)
  // Outside the element (and in the rounded top-left corner outside padding
  // curve) stays the root background (no inset bleed outside padding box).
  assert_true(red_at(60, 5) > 20 && red_at(60, 5) < 40)
  assert_true(red_at(11, 11) > 20 && red_at(11, 11) < 60)
  s.free()
  @kit.text_sync()
}

///|
test "cached inset shadow blits at each element's own position on cache hit" {
  @ui.reset_runtime()
  let box = fn(x, y) {
    @html.div(
      style=@style.Style::new()
        .absolute()
        .left(x)
        .top(y)
        .width(60.0)
        .height(40.0)
        .bg(@style.Color::rgb(200, 200, 200))
        .shadow(
          @style.Shadow::new(
            x=0.0,
            y=5.0,
            blur=0.0,
            spread=0.0,
            color=@style.Color::rgba(0, 0, 0, 0.9),
            inset=true,
          ),
        ),
      "",
    )
  }
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(300.0)
          .height(120.0)
          .bg(@style.Color::black()),
        [box(10.0, 10.0), box(180.0, 60.0)],
      ),
    )
  })
  let s = app.mount_headless(width=300, height=120)
  let px = s.pixels().unwrap()
  let red_at = fn(x, y) { px[(y * 300 + x) * 4 + 2].to_int() }
  // Box A at (10,10), box B at (180,60): both must have darkened top inner band
  // and bright centre at their OWN coordinates (box B is a cache hit).
  assert_true(red_at(40, 13) < red_at(40, 30) - 60)
  assert_true(red_at(210, 63) < red_at(210, 80) - 60)
  // Neither element's shadow leaks into the gap or onto the other box.
  assert_true(red_at(120, 30) < 5)
  assert_true(red_at(40, 45) > 180)
  assert_true(red_at(210, 90) > 180)
  s.free()
  @kit.text_sync()
}
