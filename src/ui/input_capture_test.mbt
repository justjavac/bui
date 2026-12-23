// Regression tests: pointer-capture release inside window on another node,
// opaque headless pixel alpha bytes, layer shadow padding, easing overshoot.

///|
test "pointer capture delivers mouseup to pressed node when released on sibling" {
  @ui.reset_runtime()
  let ups = Ref(0)
  let other_ups = Ref(0)
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(style=@style.Style::new().width(300.0).height(100.0), [
        @html.div(
          id="knob",
          style=@style.Style::new()
            .absolute()
            .left(10.0)
            .top(10.0)
            .width(40.0)
            .height(40.0)
            .bg(@style.Color::rgb(80, 80, 80)),
          attrs=@html.Attrs::build()
            .set_bool("pointer_capture", true)
            .on_mouse(
              "mouseup",
              @cmd.Emit(fn(_m) {
                ups.val = ups.val + 1
                @cmd.none
              }),
            ),
          "",
        ),
        @html.div(
          id="other",
          style=@style.Style::new()
            .absolute()
            .left(120.0)
            .top(10.0)
            .width(100.0)
            .height(60.0)
            .bg(@style.Color::rgb(40, 40, 40)),
          attrs=@html.Attrs::build().on_mouse(
            "mouseup",
            @cmd.Emit(fn(_m) {
              other_ups.val = other_ups.val + 1
              @cmd.none
            }),
          ),
          "",
        ),
      ]),
    )
  })
  let s = app.mount_headless(width=300, height=100)
  let _ = s.press(30.0, 30.0)
  let _ = s.mouse_move(160.0, 30.0) // drag well outside knob, over `other`
  let _ = s.release(160.0, 30.0) // release inside window on `other`
  assert_eq(ups.val, 1)
  assert_eq(other_ups.val, 1)
  s.free()
  @kit.text_sync()

  // Non-captured elements do not receive synthetic capture mouseup when
  // pressed and released on different nodes.
  @ui.reset_runtime()
  let non_cap = Ref(0)
  let app2 = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(style=@style.Style::new().width(300.0).height(100.0), [
        @html.div(
          style=@style.Style::new()
            .absolute()
            .left(10.0)
            .top(10.0)
            .width(40.0)
            .height(40.0),
          attrs=@html.Attrs::build().on_mouse(
            "mouseup",
            @cmd.Emit(fn(_m) {
              non_cap.val = non_cap.val + 1
              @cmd.none
            }),
          ),
          "",
        ),
      ]),
    )
  })
  let s2 = app2.mount_headless(width=300, height=100)
  let _ = s2.press(30.0, 30.0)
  let _ = s2.release(160.0, 30.0)
  assert_eq(non_cap.val, 0)
  s2.free()
  @kit.text_sync()
}

///|
test "opaque headless pixels report alpha 255 and exact RGB" {
  @ui.reset_runtime()
  let st = @style.Style::new()
    .width(40.0)
    .height(40.0)
    .bg(@style.Color::rgb(35, 35, 35))
  let app = @ui.new(fn() { @ui.Val::constant(@html.div(style=st, "")) })
  let s = app.mount_headless(width=40, height=40)
  let px = s.pixels().unwrap()
  assert_eq(px[0].to_int(), 35) // B
  assert_eq(px[1].to_int(), 35) // G
  assert_eq(px[2].to_int(), 35) // R
  assert_eq(px[3].to_int(), 255) // A
  s.free()
  @kit.text_sync()
}

///|
test "layer node with transform keeps outer box-shadow pixels beyond border box" {
  @ui.reset_runtime()
  let child = @html.div(
    style=@style.Style::new()
      .absolute()
      .left(20.0)
      .top(20.0)
      .width(40.0)
      .height(40.0)
      .bg(@style.Color::rgb(0, 0, 255))
      .shadow(
        @style.Shadow::new(
          x=20.0,
          y=0.0,
          blur=0.0,
          spread=0.0,
          color=@style.Color::rgb(255, 0, 0),
        ),
      )
      .translate(5.0, 0.0),
    "",
  )
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(140.0)
          .height(100.0)
          .bg(@style.Color::black()),
        [child],
      ),
    )
  })
  let s = app.mount_headless(width=140, height=100)
  let px = s.pixels().unwrap()
  // Node right edge after translate is 65; shadow box spans x = 45..85 -> beyond 65.
  // Pick a point at x=75 (outside node 25..65, inside shadow 45..85).
  let o = (40 * 140 + 75) * 4
  assert_true(px[o + 2].to_int() > 200) // R high (shadow visible outside layer border box)
  s.free()
  @kit.text_sync()
}

///|
test "interpolate_computed allows transform/font numeric overshoot" {
  let a = @style.ComputedStyle::initial()
  let b = { ..a, font_size: 20.0, }
  let base_a = { ..a, font_size: 10.0, }
  let cs = @style.interpolate_computed(base_a, b, 1.5)
  assert_true((cs.font_size - 25.0).abs() < 0.0001)
}
