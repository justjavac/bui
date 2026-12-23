// Unit tests for the @style animation engine: easing curves, computed-style
// interpolation, keyframes and animation timing (delay/iteration/direction/fill).

///|
fn acs(extra : @style.Style) -> @style.ComputedStyle {
  @style.resolve(extra, theme=@style.Theme::dark())
}

///|
test "easing curves hit endpoints and known midpoints" {
  assert_true((@style.Linear.sample(0.25) - 0.25).abs() < 0.0001)
  assert_true((@style.Ease.sample(0.0) - 0.0).abs() < 0.0001)
  assert_true((@style.Ease.sample(1.0) - 1.0).abs() < 0.0001)
  assert_true((@style.EaseInOut.sample(0.5) - 0.5).abs() < 0.01)
  assert_true(@style.EaseIn.sample(0.5) < 0.5)
  assert_true(@style.EaseOut.sample(0.5) > 0.5)
  assert_true((@style.Steps(4).sample(0.3) - 0.25).abs() < 0.0001)
  assert_true((@style.Steps(4).sample(1.0) - 1.0).abs() < 0.0001)
  let cb = @style.CubicBezier(0.25, 0.1, 0.25, 1.0)
  assert_true((cb.sample(0.4) - @style.Ease.sample(0.4)).abs() < 0.0001)
  // clamping outside [0,1]
  assert_true((@style.Ease.sample(-1.0) - 0.0).abs() < 0.0001)
  assert_true((@style.Ease.sample(2.0) - 1.0).abs() < 0.0001)
}

///|
test "interpolate_computed lerps numeric, color, dim and border fields" {
  let a = acs(
    @style.Style::new()
      .opacity(0.0)
      .width(10.0)
      .padding(@style.Edge::all(2.0))
      .bg(@style.Color::rgb(0, 0, 0))
      .border(@style.Border::new(1.0, @style.Color::rgb(0, 0, 0)).radius(2.0)),
  )
  let b = acs(
    @style.Style::new()
      .opacity(1.0)
      .width(30.0)
      .padding(@style.Edge::all(10.0))
      .bg(@style.Color::rgb(100, 200, 40))
      .border(@style.Border::new(3.0, @style.Color::rgb(100, 0, 50)).radius(8.0)),
  )
  let mid = @style.interpolate_computed(a, b, 0.5)
  assert_true((mid.opacity - 0.5).abs() < 0.0001)
  match mid.width {
    @style.Px(v) => assert_true((v - 20.0).abs() < 0.0001)
    _ => assert_true(false)
  }
  match mid.padding.top {
    @style.Px(v) => assert_true((v - 6.0).abs() < 0.0001)
    _ => assert_true(false)
  }
  match mid.bg_paint {
    @style.Solid(c) => {
      assert_true(c.r == 50)
      assert_true(c.g == 100)
      assert_true(c.b == 20)
    }
    _ => assert_true(false)
  }
  assert_true(mid.border.color.r == 50)
  assert_true((mid.border.radius - 5.0).abs() < 0.0001)
  match mid.border.width.top {
    @style.Px(v) => assert_true((v - 2.0).abs() < 0.0001)
    _ => assert_true(false)
  }
  // t=0 and t=1 hit the endpoints
  let zero = @style.interpolate_computed(a, b, 0.0)
  assert_true((zero.opacity - 0.0).abs() < 0.0001)
  let one = @style.interpolate_computed(a, b, 1.0)
  assert_true((one.opacity - 1.0).abs() < 0.0001)
  assert_true(one.width == b.width)
}

///|
test "interpolate_computed switches discrete fields at the midpoint" {
  let a = acs(@style.Style::new().block())
  let b = acs(@style.Style::new().flex_row())
  let early = @style.interpolate_computed(a, b, 0.49)
  let late = @style.interpolate_computed(a, b, 0.5)
  assert_true(early.display == @style.Block)
  assert_true(late.display == @style.Flex)
  assert_true(late.direction == @style.Row)
}

///|
test "Transition constructors and defaults" {
  let t = @style.Transition::new("opacity", 200)
  inspect(t.property, content="opacity")
  inspect(t.duration_ms, content="200")
  assert_true(t.easing == @style.Ease)
  inspect(t.delay_ms, content="0")
  let t2 = @style.Transition::every(100, easing=@style.Linear, delay_ms=50)
  inspect(t2.property, content="all")
  assert_true(t2.easing == @style.Linear)
  inspect(t2.delay_ms, content="50")
  let t3 = @style.Transition::new("width", 300).with_easing(@style.EaseOut).with_delay(20)
  assert_true(t3.easing == @style.EaseOut)
  inspect(t3.delay_ms, content="20")
}

///|
test "Keyframes sample interpolates frames and falls back to the base style" {
  let base = acs(@style.Style::new().opacity(1.0).bg(@style.Color::rgb(10, 20, 30)))
  let kf = @style.Keyframes::new("fade", [
    (0.0, @style.Style::new().opacity(0.0)),
    (1.0, @style.Style::new().opacity(1.0)),
  ])
  inspect(kf.frames.length(), content="2")
  let q = kf.sample(0.25, base)
  assert_true((q.opacity - 0.25).abs() < 0.0001)
  // properties not animated come from the base
  match q.bg_paint {
    @style.Solid(c) => assert_true(c.r == 10 && c.g == 20 && c.b == 30)
    _ => assert_true(false)
  }
  // unsorted frames are sorted; a single middle frame interpolates from base
  let mid = @style.Keyframes::new("mid", [
    (0.5, @style.Style::new().opacity(0.5)),
  ])
  let at0 = mid.sample(0.0, base)
  assert_true((at0.opacity - 1.0).abs() < 0.0001)
  let at025 = mid.sample(0.25, base)
  assert_true((at025.opacity - 0.75).abs() < 0.0001)
  let at05 = mid.sample(0.5, base)
  assert_true((at05.opacity - 0.5).abs() < 0.0001)
  let at1 = mid.sample(1.0, base)
  assert_true((at1.opacity - 1.0).abs() < 0.0001)
}

///|
test "Animation progress handles delay, fill modes and zero iterations" {
  let kf = @style.Keyframes::new("fade", [
    (0.0, @style.Style::new().opacity(0.0)),
    (1.0, @style.Style::new().opacity(1.0)),
  ])
  let a = @style.Animation::new(kf, 200, easing=@style.Linear, delay_ms=100)
  inspect(a.progress_at(50.0), content="None")
  let p = a.progress_at(150.0).unwrap()
  assert_true((p - 0.25).abs() < 0.0001)
  inspect(a.progress_at(300.0), content="None")
  assert_true(a.is_active(299.0))
  assert_true(!a.is_active(300.0))
  let back = a.with_fill(@style.Backwards)
  assert_true((back.progress_at(50.0).unwrap() - 0.0).abs() < 0.0001)
  let fwd = a.with_fill(@style.Forwards)
  assert_true((fwd.progress_at(500.0).unwrap() - 1.0).abs() < 0.0001)
  let both = a.with_fill(@style.Both)
  assert_true(both.progress_at(50.0).is_some())
  assert_true((both.progress_at(500.0).unwrap() - 1.0).abs() < 0.0001)
  let zero = @style.Animation::new(kf, 200, iterations=0.0)
  inspect(zero.progress_at(50.0), content="None")
}

///|
test "Animation iteration, alternate and reverse directions" {
  let kf = @style.Keyframes::new("fade", [
    (0.0, @style.Style::new().opacity(0.0)),
    (1.0, @style.Style::new().opacity(1.0)),
  ])
  let a = @style.Animation::new(
    kf,
    100,
    easing=@style.Linear,
    iterations=2.0,
  )
  assert_true((a.progress_at(50.0).unwrap() - 0.5).abs() < 0.0001)
  assert_true((a.progress_at(150.0).unwrap() - 0.5).abs() < 0.0001)
  assert_true(!a.is_active(200.0))
  let alt = a.with_direction(@style.Alternate)
  assert_true((alt.progress_at(50.0).unwrap() - 0.5).abs() < 0.0001)
  assert_true((alt.progress_at(175.0).unwrap() - 0.25).abs() < 0.0001)
  let rev = a.with_direction(@style.Reverse)
  assert_true((rev.progress_at(25.0).unwrap() - 0.75).abs() < 0.0001)
  let altrev = a.with_direction(@style.AlternateReverse)
  assert_true((altrev.progress_at(25.0).unwrap() - 0.75).abs() < 0.0001)
  assert_true((altrev.progress_at(125.0).unwrap() - 0.25).abs() < 0.0001)
  let inf = a.with_iterations(-1.0)
  assert_true(inf.is_active(1000000.0))
}

///|
test "Animation sample_style and style builder helpers" {
  let kf = @style.Keyframes::new("fade", [
    (0.0, @style.Style::new().opacity(0.0).color(@style.Color::rgb(255, 0, 0))),
    (1.0, @style.Style::new().opacity(1.0).color(@style.Color::rgb(0, 0, 255))),
  ])
  let base = acs(@style.Style::new().font_size(12.0))
  let anim = @style.Animation::new(kf, 100, easing=@style.Linear)
  let mid = anim.sample_style(50.0, base).unwrap()
  assert_true((mid.opacity - 0.5).abs() < 0.0001)
  assert_true(mid.color.r == 128 || mid.color.r == 127)
  assert_true(mid.color.b == 128 || mid.color.b == 127)
  assert_true((mid.font_size - 12.0).abs() < 0.0001)
  // Style builder: keyframes/transition/animation live on the sparse style
  let st = @style.Style::new()
    .transition([@style.Transition::new("opacity", 150)])
    .keyframes(kf, 300)
    .animation(@style.Animation::new(kf, 200).with_delay(50))
  let cs = acs(st)
  inspect(cs.transition.length(), content="1")
  inspect(cs.transition[0].duration_ms, content="150")
  inspect(cs.animation.length(), content="2")
  inspect(cs.animation[1].delay_ms, content="50")
  inspect(cs.animation[0].duration_ms, content="300")
  // merge is right-biased for transition declarations
  let merged = st.merge(@style.Style::new().transition([@style.Transition::new("color", 20)]))
  let cs2 = acs(merged)
  inspect(cs2.transition[0].property, content="color")
}
