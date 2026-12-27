// Tests for pure MoonBit ScrollMetrics (scroll.mbt), HitStack (hit.mbt),
// KeyInfo helpers (event.mbt) and Node coordinate conversions (node.mbt).

///|
fn s_approx(a : Double, b : Double, eps : Double) -> Bool {
  let d = a - b
  (if d < 0.0 { -d } else { d }) <= eps
}

///|
test "ScrollMetrics basic thumb geometry and rect orientation" {
  let m = @kit.ScrollMetrics::new(200.0, 1000.0, 500.0, 250.0, min_thumb=20.0)
  assert_true(s_approx(m.max_offset, 500.0, 0.0001))
  assert_true(s_approx(m.offset, 250.0, 0.0001))
  assert_true(m.can_scroll())
  assert_true(s_approx(m.fraction(), 0.5, 0.0001))
  assert_true(s_approx(m.thumb_len, 100.0, 0.0001))
  assert_true(s_approx(m.scroll_range(), 100.0, 0.0001))
  assert_true(s_approx(m.thumb_offset(), 50.0, 0.0001))

  let vt = @kit.RectF::new(10.0, 20.0, 8.0, 200.0)
  let vr = m.thumb_rect(vt)
  assert_true(
    s_approx(vr.x, 10.0, 0.0001) && s_approx(vr.y, 70.0, 0.0001) &&
    s_approx(vr.w, 8.0, 0.0001) && s_approx(vr.h, 100.0, 0.0001),
  )
  let ht = @kit.RectF::new(10.0, 20.0, 200.0, 8.0)
  let hr = m.thumb_rect(ht, vertical=false)
  assert_true(
    s_approx(hr.x, 60.0, 0.0001) && s_approx(hr.y, 20.0, 0.0001) &&
    s_approx(hr.w, 100.0, 0.0001) && s_approx(hr.h, 8.0, 0.0001),
  )
}

///|
test "ScrollMetrics clamping, min-thumb caps and drag roundtrip" {
  // Non-scrollable content: offset clamps to 0, thumb fills track.
  let fit = @kit.ScrollMetrics::new(200.0, 300.0, 500.0, 120.0)
  assert_true(!fit.can_scroll() && fit.max_offset == 0.0 && fit.offset == 0.0)
  assert_true(s_approx(fit.thumb_len, 200.0, 0.0001) && fit.fraction() == 0.0)
  assert_true(s_approx(fit.offset_for_pointer(180.0, 0.0), 0.0, 0.0001))

  // Oversized min_thumb never exceeds track; negative inputs sanitised.
  let big_min = @kit.ScrollMetrics::new(150.0, 1000.0, 400.0, -50.0, min_thumb=500.0)
  assert_true(big_min.thumb_len <= 150.0 && big_min.thumb_len > 0.0)
  assert_true(big_min.offset == 0.0 && big_min.scroll_range() == 0.0)
  let neg = @kit.ScrollMetrics::new(-10.0, -20.0, -5.0, 0.0)
  assert_true(neg.track_len == 0.0 && neg.content_len == 0.0 && neg.thumb_len == 0.0)

  let high = @kit.ScrollMetrics::new(200.0, 1000.0, 500.0, 99999.0)
  assert_true(s_approx(high.offset, high.max_offset, 0.0001))
  assert_true(high.clamp_offset(-999.0) == 0.0)

  // Thumb grab does not jump when pointer starts inside the thumb, and
  // pointer->offset inverts thumb_offset exactly across offsets.
  let m = @kit.ScrollMetrics::new(240.0, 1800.0, 620.0, 0.0, min_thumb=40.0)
  let track_start = 37.0
  let grab = 12.5
  for off in [0.0, 1.0, 137.25, 500.0, 911.75, 1180.0] {
    let at = @kit.ScrollMetrics::new(240.0, 1800.0, 620.0, off, min_thumb=40.0)
    let pointer = track_start + at.thumb_offset() + grab
    let mapped = at.offset_for_pointer(pointer, track_start, grab_offset=grab)
    assert_true(s_approx(mapped, at.offset, 0.000001))
  }
  // Dragging way before track start or past track end clamps to 0 / max_offset.
  assert_true(m.offset_for_pointer(track_start - 500.0, track_start, grab_offset=grab) == 0.0)
  assert_true(
    s_approx(
      m.offset_for_pointer(track_start + 5000.0, track_start, grab_offset=grab),
      m.max_offset,
      0.0001,
    ),
  )
}

///|
test "HitStack topmost wins, scrim blocks background, half-open and clear" {
  let hs : @kit.HitStack[String] = @kit.HitStack::new()
  assert_true(hs.count() == 0 && hs.hit_at(10.0, 10.0) is None)

  // Paint order: row first, modal scrim over window, modal button last.
  hs.add(@kit.Rect::new(0, 0, 400, 400), "row")
  hs.add(@kit.Rect::new(0, 0, 400, 400), "scrim")
  hs.add(@kit.Rect::new(100, 100, 60, 30), "modal_btn")
  match hs.hit_at(120.0, 110.0) {
    Some(v) => assert_true(v == "modal_btn")
    None => assert_true(false)
  }
  match hs.hit_at(10.0, 10.0) {
    Some(v) => assert_true(v == "scrim")
    None => assert_true(false)
  }

  // Half-open boundary between adjacent boxes: right edge x=20 belongs to second box.
  let adj : @kit.HitStack[Int] = @kit.HitStack::new()
  adj.add(@kit.Rect::new(10, 10, 10, 10), 1)
  adj.add(@kit.Rect::new(20, 10, 10, 10), 2)
  assert_true(adj.hit_at(19.999, 15.0) == Some(1))
  assert_true(adj.hit_at(20.0, 15.0) == Some(2))

  // Zero-size rects ignored; fractional RectF boxes supported.
  adj.add(@kit.Rect::new(15, 12, 0, 5), 99)
  adj.add_rectf(@kit.RectF::new(50.5, 50.5, 4.0, 4.0), 7)
  assert_true(adj.count() == 3)
  assert_true(adj.hit_at(51.0, 51.0) == Some(7))
  assert_true(adj.hit_at(54.5, 52.0) is None)

  // Tuple payloads and clear work generically.
  let pair_hits : @kit.HitStack[(Int, String)] = @kit.HitStack::new()
  pair_hits.add(@kit.Rect::new(0, 0, 10, 10), (3, "three"))
  assert_true(pair_hits.hit_at(1.0, 1.0) == Some((3, "three")))
  pair_hits.clear()
  assert_true(pair_hits.count() == 0 && pair_hits.hit_at(1.0, 1.0) is None)
}

///|
test "KeyInfo keysym alias and case-insensitive letter helpers" {
  assert_true(({ text: "", keysym: "Return" } : @kit.KeyInfo).is_enter())
  assert_true(({ text: "\n", keysym: "KP_Enter" } : @kit.KeyInfo).is_enter())
  assert_true(!({ text: "", keysym: "a" } : @kit.KeyInfo).is_enter())

  assert_true(({ text: "", keysym: "Escape" } : @kit.KeyInfo).is_escape())
  assert_true(({ text: "", keysym: "Esc" } : @kit.KeyInfo).is_escape())
  assert_true(({ text: "", keysym: "Tab" } : @kit.KeyInfo).is_tab())
  assert_true(({ text: "", keysym: "BackSpace" } : @kit.KeyInfo).is_backspace())
  assert_true(({ text: "", keysym: "Backspace" } : @kit.KeyInfo).is_backspace())
  assert_true(({ text: " ", keysym: "space" } : @kit.KeyInfo).is_space())
  assert_true(({ text: "", keysym: " " } : @kit.KeyInfo).is_space())
  assert_true(({ text: " ", keysym: "Space" } : @kit.KeyInfo).is_space())

  assert_true(({ text: "", keysym: "n" } : @kit.KeyInfo).letter() == Some('n'))
  assert_true(({ text: "", keysym: "N" } : @kit.KeyInfo).letter() == Some('n'))
  assert_true(({ text: "", keysym: "Z" } : @kit.KeyInfo).letter() == Some('z'))
  assert_true(({ text: "", keysym: "a" } : @kit.KeyInfo).letter() == Some('a'))
  assert_true(({ text: "", keysym: "F1" } : @kit.KeyInfo).letter() is None)
  assert_true(({ text: "", keysym: "1" } : @kit.KeyInfo).letter() is None)
  assert_true(({ text: "", keysym: "é" } : @kit.KeyInfo).letter() is None)
  assert_true(({ text: "", keysym: "" } : @kit.KeyInfo).letter() is None)
}

///|
test "Node local_to_window and window_to_local roundtrip after layout" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let child = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  assert_true(root.add(child))
  child.geom_set_manager(@kit.GeomManager::Pack)
  let _ = child.set_str("text", "Hi")
  let ctx = @kit.Context::new(root)
  let r = @kit.Raster::new(200, 120).unwrap()
  let _ = ctx.render(r, 200, 120, full=true)

  let cr = child.rect()
  let (wx, wy) = child.local_to_window(3.5, 7.25)
  assert_true(s_approx(wx, cr.x.to_double() + 3.5, 0.0001))
  assert_true(s_approx(wy, cr.y.to_double() + 7.25, 0.0001))
  let (lx, ly) = child.window_to_local(wx, wy)
  assert_true(s_approx(lx, 3.5, 0.0001) && s_approx(ly, 7.25, 0.0001))

  ignore(ctx.free())
  ignore(child.free())
  ignore(r.free())
  ignore(root.free())
  @kit.text_sync()
}
