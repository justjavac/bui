// Regression tests for keyframe lifecycle, text-leaf layout styles and
// group opacity on composited layers.

///|
test "finite keyframes do not restart after finishing (none and forwards)" {
  @ui.reset_runtime()
  // Backwards/None fill: after finishing, element stays at its base colour
  // instead of replaying the 0% frame on subsequent ticks.
  let kf = @style.Keyframes::new("blink-once", [
    (0.0, @style.Style::new().bg(@style.Color::rgb(255, 0, 0)).opacity(0.0)),
    (1.0, @style.Style::new().bg(@style.Color::rgb(255, 0, 0)).opacity(1.0)),
  ])
  let anim = @style.Animation::new(kf, 100, fill_mode=@style.FillMode::None)
  let base_st = @style.Style::new()
    .width(100.0)
    .height(100.0)
    .bg(@style.Color::rgb(0, 255, 0))
    .animation(anim)
  let app = @ui.new(fn() { @ui.Val::constant(@html.div(style=base_st, "")) })
  let s = app.mount_headless(width=100, height=100)
  // At t=0 with Backwards/None fill, no override -> base green.
  s.tick(60) // mid animation -> red
  let px_mid = s.pixels().unwrap()
  assert_true(px_mid[(50 * 100 + 50) * 4 + 2].to_int() > 200) // red high
  s.tick(200) // t=260 > 100 -> finished, back to base green
  s.flush()
  let px_end1 = s.pixels().unwrap()
  s.flush()
  let px_end2 = s.pixels().unwrap()
  for p in [px_end1, px_end2] {
    let o = (50 * 100 + 50) * 4
    assert_true(p[o + 1].to_int() > 200) // green high
    assert_true(p[o + 2].to_int() < 40) // red low (not replayed 0% red/black)
  }

  // Forwards fill holds final frame across extra flushes.
  let kf2 = @style.Keyframes::new("to-blue", [
    (0.0, @style.Style::new().bg(@style.Color::rgb(255, 0, 0))),
    (1.0, @style.Style::new().bg(@style.Color::rgb(0, 0, 255))),
  ])
  let app2 = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(50.0)
          .height(50.0)
          .bg(@style.Color::white())
          .animation(
            @style.Animation::new(kf2, 80, fill_mode=@style.FillMode::Forwards),
          ),
        "",
      ),
    )
  })
  let s2 = app2.mount_headless(width=60, height=60)
  s2.tick(200)
  for _i = 0; _i < 4; _i = _i + 1 {
    s2.flush()
    let px = s2.pixels().unwrap()
    // BGRA byte order: blue byte index 0 high, red index 2 low
    println(
      "px bytes: \{px[0].to_int()}, \{px[1].to_int()}, \{px[2].to_int()}, \{px[3].to_int()}",
    )
    assert_true(px[0].to_int() > 230)
    assert_true(px[2].to_int() < 25)
  }
  s.free()
  s2.free()
  @kit.text_sync()
}

///|
test "text leaf inside absolute rotated box sizes parent and lands once" {
  @ui.reset_runtime()
  let parent_st = @style.Style::new()
    .absolute()
    .left(50.0)
    .top(60.0)
    .font_size(30.0)
    .color(@style.Color::rgb(255, 255, 255))
  let app = @ui.new(fn() {
    @ui.Val::constant(@html.div(style=parent_st, "HELLO WORLD"))
  })
  let s = app.mount_headless(width=400, height=300, theme=@style.Theme::dark())
  // Parent had no explicit width; text must give it a non-zero box (text leaf
  // must NOT inherit position:absolute and leave shrink-to-fit at 0).
  let b = s.bounds_by_text("HELLO WORLD")
  assert_true(b is Some(_))
  let bb = b.unwrap()
  assert_true(bb.2 > 80.0 && bb.3 > 10.0)
  s.free()
  @kit.text_sync()
}

///|
test "group opacity on layer node fades child boxes together" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(100.0)
          .height(100.0)
          .bg(@style.Color::rgb(0, 0, 0))
          .opacity(0.5)
          .translate(10.0, 0.0), // non-empty transform -> offscreen layer
        [
          @html.div(
            style=@style.Style::new()
              .width(100.0)
              .height(100.0)
              .bg(@style.Color::rgb(255, 0, 0)),
            "",
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=140, height=100, theme=@style.Theme::dark())
  let px = s.pixels().unwrap()
  let o = (50 * 140 + 30) * 4
  // Child red box inside group-opacity 0.5 layer over black theme: R ~128.
  let r = px[o + 2].to_int()
  assert_true(r > 105 && r < 150)
  s.free()
  @kit.text_sync()
}
