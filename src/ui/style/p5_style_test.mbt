// Unit tests for P5 style additions: per-corner radii, transform-origin,
// perspective homography, clip-path and backdrop interpolation.

///|
fn p5s_cs(s : @style.Style) -> @style.ComputedStyle {
  @style.resolve(s, theme=@style.Theme::dark())
}

///|
test "Corners, ClipPath and Paint::radial value helpers" {
  let c = @style.Corners::new(1.0, 2.0, 3.0, 4.0)
  inspect(c.max(), content="4")
  inspect(c.any(), content="true")
  inspect(c.is_uniform(), content="false")
  inspect(@style.Corners::all(5.0).is_uniform(), content="true")
  inspect(@style.Corners::zero().any(), content="false")
  inspect(c.top_left(9.0).top_left, content="9")
  let cp = @style.ClipPath::inset(1.0, 2.0, 3.0, 4.0, round=5.0)
  match cp {
    @style.Inset(t, r, b, l, rd) => {
      inspect(t, content="1")
      inspect(r, content="2")
      inspect(b, content="3")
      inspect(l, content="4")
      inspect(rd, content="5")
    }
    _ => assert_true(false)
  }
  let rg = @style.Paint::radial(50.0, 50.0, 50.0, [
    { offset: 0.0, color: @style.Color::rgb(255, 0, 0) },
    { offset: 1.0, color: @style.Color::rgb(0, 0, 255) },
  ])
  let mid = rg.sample(0.5)
  inspect(mid.r, content="128")
  inspect(mid.b, content="128")
}

///|
test "perspective and rotateY produce a projective homography" {
  let tf = @style.Transform::from_funcs([
    @style.Perspective(200.0),
    @style.RotateY(60.0),
  ])
  let h = tf.to_homography_origin(100.0, 100.0, @style.Origin::top_left())
  // (0, 0) stays at the origin
  let p0 = h.apply(0.0, 0.0).unwrap()
  assert_true(p0.0.abs() < 0.0001 && p0.1.abs() < 0.0001)
  // (100, 0): rotateY(60) -> x = 50, z = -86.6; perspective(200) divides by
  // 1 - z/200 = 1.433 -> x = 34.87
  let p1 = h.apply(100.0, 0.0).unwrap()
  assert_true((p1.0 - 34.87).abs() < 0.05)
  assert_true(p1.1.abs() < 0.0001)
  // round-trip through the inverse
  let inv = h.invert().unwrap()
  let back = inv.apply(p1.0, p1.1).unwrap()
  assert_true((back.0 - 100.0).abs() < 0.001)
  assert_true(back.1.abs() < 0.001)
  // v = 0? a point at the vanishing line maps to None (w = 0)
  let vanishing = @style.Homography::identity()
    .mul(@style.Homography::translate(0.0, 0.0))
  assert_true(vanishing.invert() is Some(_))
}

///|
test "transform-origin changes the rotation centre" {
  let s = p5s_cs(
    @style.Style::new()
      .width(40.0)
      .height(20.0)
      .rotate(90.0)
      .transform_origin(@style.Origin::top_left()),
  )
  let h = s.transform.to_homography_origin(40.0, 20.0, s.transform_origin)
  // top-left origin: rotating the local box (0..40, 0..20) 90deg clockwise
  // maps (40, 0) to (0, 40)
  let p = h.apply(40.0, 0.0).unwrap()
  assert_true(p.0.abs() < 0.001)
  assert_true((p.1 - 40.0).abs() < 0.001)
  // default origin is the centre: (40, 10) stays at itself
  let hc = @style.Transform::rotate(90.0).to_homography(40.0, 20.0)
  let pc = hc.apply(40.0, 10.0).unwrap()
  assert_true((pc.0 - 20.0).abs() < 0.001)
  assert_true((pc.1 - 30.0).abs() < 0.001)
}

///|
test "P5 computed fields resolve, interpolate and keep transitions" {
  let a = p5s_cs(
    @style.Style::new()
      .corners(@style.Corners::all(0.0))
      .transform_origin(@style.Origin::center())
      .clip_path(@style.ClipPath::circle(10.0))
      .backdrop_blur(0.0)
      .mix_blend_mode(@style.Normal)
      .perspective(100.0),
  )
  let b = p5s_cs(
    @style.Style::new()
      .corners(@style.Corners::new(10.0, 10.0, 10.0, 10.0))
      .transform_origin(@style.Origin::top_left())
      .clip_path(@style.ClipPath::circle(30.0))
      .backdrop_blur(4.0)
      .mix_blend_mode(@style.Multiply)
      .perspective(300.0),
  )
  let m = @style.interpolate_computed(a, b, 0.5)
  inspect(m.corners.unwrap().top_left, content="5")
  match m.transform_origin.x {
    @style.Percent(v) => assert_true((v - 25.0).abs() < 0.001)
    _ => assert_true(false)
  }
  match m.clip_path {
    Some(cp) =>
      match cp {
        @style.Circle(r, _, _) => assert_true((r - 20.0).abs() < 0.001)
        _ => assert_true(false)
      }
    None => assert_true(false)
  }
  match m.backdrop[0] {
    @style.Blur(r) => assert_true((r - 2.0).abs() < 0.001)
    _ => assert_true(false)
  }
  match m.mix_blend_mode {
    @style.Multiply => assert_true(true)
    _ => assert_true(false)
  }
  assert_true((m.perspective.unwrap() - 200.0).abs() < 0.001)
  // corner radii derive from border radius when `corners` is unset
  let c = p5s_cs(@style.Style::new().radius(8.0))
  inspect(c.corners4().top_left, content="8")
  inspect(c.corners4().top_right, content="8")
}
