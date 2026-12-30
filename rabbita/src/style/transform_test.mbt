// Unit tests for CSS transform matrices and transform/filter interpolation.

///|
fn tfcs(s : @style.Style) -> @style.ComputedStyle {
  @style.resolve(s, theme=@style.Theme::dark())
}

///|
test "Transform::to_matrix translates, rotates, scales and inverts" {
  // translation (unaffected by the center origin)
  let t = @style.Transform::translate(10.0, 20.0).to_matrix(100.0, 50.0)
  let (tx, ty) = t.apply(0.0, 0.0)
  assert_true((tx - 10.0).abs() < 0.0001)
  assert_true((ty - 20.0).abs() < 0.0001)
  // rotate 90 deg clockwise around the center (50, 25)
  let r = @style.Transform::rotate(90.0).to_matrix(100.0, 50.0)
  let (rx, ry) = r.apply(100.0, 25.0)
  assert_true((rx - 50.0).abs() < 0.001)
  assert_true((ry - 75.0).abs() < 0.001)
  // scale 2 around the center of a 40 x 20 box
  let s = @style.Transform::scale(2.0).to_matrix(40.0, 20.0)
  let (sx, sy) = s.apply(0.0, 0.0)
  assert_true((sx + 20.0).abs() < 0.0001)
  assert_true((sy + 10.0).abs() < 0.0001)
  // chained: rotate first, then translate (CSS order)
  let chained = @style.Transform::translate(10.0, 0.0).then(@style.Transform::rotate(90.0))
  let cm = chained.to_matrix(100.0, 100.0)
  let (cx, cy) = cm.apply(100.0, 50.0)
  assert_true((cx - 60.0).abs() < 0.001)
  assert_true((cy - 100.0).abs() < 0.001)
  // inverse round-trips
  let inv = cm.invert().unwrap()
  let (bx, by) = inv.apply(cx, cy)
  assert_true((bx - 100.0).abs() < 0.001)
  assert_true((by - 50.0).abs() < 0.001)
  // percentage translation resolves against the element box
  let pct = @style.Transform::from_funcs([
    @style.Translate(@style.Percent(50.0), @style.Percent(25.0)),
  ])
  let (px2, py2) = pct.to_matrix(40.0, 20.0).apply(0.0, 0.0)
  assert_true((px2 - 20.0).abs() < 0.0001)
  assert_true((py2 - 5.0).abs() < 0.0001)
  // skew by 45 degrees maps (1, 0) to (1, 1)
  let sk = @style.Transform::skew(45.0, 0.0).to_matrix(10.0, 10.0)
  let (kx, ky) = sk.apply(6.0, 6.0)
  assert_true((kx - 7.0).abs() < 0.0001)
  assert_true((ky - 6.0).abs() < 0.0001)
  // singular matrix has no inverse
  let zero = @style.Transform::scale(0.0).to_matrix(10.0, 10.0)
  assert_true(zero.invert() is None)
}

///|
test "transform and filter interpolate through computed styles" {
  let a = tfcs(
    @style.Style::new()
      .transform(@style.Transform::rotate(0.0))
      .filter(@style.Blur(0.0)),
  )
  let b = tfcs(
    @style.Style::new()
      .transform(@style.Transform::rotate(90.0))
      .filter(@style.Blur(4.0)),
  )
  let mid = @style.interpolate_computed(a, b, 0.5)
  match mid.transform.funcs[0] {
    @style.Rotate(deg) => assert_true((deg - 45.0).abs() < 0.001)
    _ => assert_true(false)
  }
  match mid.filter[0] {
    @style.Blur(r) => assert_true((r - 2.0).abs() < 0.001)
    _ => assert_true(false)
  }
  // `transform: none` / `filter: none` interpolate from identity
  let empty = tfcs(@style.Style::new())
  let moved = tfcs(@style.Style::new().translate(10.0, 0.0).brightness(0.5))
  let m2 = @style.interpolate_computed(empty, moved, 0.5)
  match m2.transform.funcs[0] {
    @style.Translate(x, y) =>
      match (x, y) {
        (@style.Px(xv), @style.Px(yv)) => {
          assert_true((xv - 5.0).abs() < 0.0001)
          assert_true(yv.abs() < 0.0001)
        }
        _ => assert_true(false)
      }
    _ => assert_true(false)
  }
  match m2.filter[0] {
    @style.Brightness(v) => assert_true((v - 0.75).abs() < 0.0001)
    _ => assert_true(false)
  }
  // mismatched shapes switch discretely at t >= 0.5
  let other = tfcs(@style.Style::new().scale(2.0))
  let low = @style.interpolate_computed(a, other, 0.25)
  match low.transform.funcs[0] {
    @style.Rotate(_) => assert_true(true)
    _ => assert_true(false)
  }
  let high = @style.interpolate_computed(a, other, 0.75)
  match high.transform.funcs[0] {
    @style.Scale(_, _) => assert_true(true)
    _ => assert_true(false)
  }
}
