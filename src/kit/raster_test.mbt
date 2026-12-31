// Tests for raster.mbt painting (C: BUI_raster_fill_rect / round_rect /
// circle / line / ellipse / polygon / points / triangles / gradient /
// shadow / box_shadow / hsv_circle / sphere / widget / begin_frame /
// end_frame / set_clip / image / mesh / view / pixmap_read).

///|
fn px_at(px : Bytes, w : Int, x : Int, y : Int) -> (Int, Int, Int, Int) {
  let i = (y * w + x) * 4
  (px[i].to_int(), px[i + 1].to_int(), px[i + 2].to_int(), px[i + 3].to_int())
}

///|
test "fill_rect paints the requested colour (0x00RRGGBB)" {
  let r = @kit.Raster::new(16, 16).unwrap()
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  r.fill_rect(0.0, 0.0, 16.0, 16.0, red)
  let px = r.pixels().unwrap()
  inspect(px.length(), content="1024")
  let (b, g, rr, a) = px_at(px, 16, 8, 8)
  inspect(rr > 240, content="true")
  inspect(g < 15 && b < 15, content="true")
  inspect(a, content="0")
  inspect(r.free(), content="true")
}

///|
test "round_rect circle line ellipse polygon draw non-empty pixels" {
  let r = @kit.Raster::new(64, 64).unwrap()
  let white = @kit.Rgba::rgb(1.0, 1.0, 1.0)
  r.round_rect(2.0, 2.0, 20.0, 12.0, 4.0, white)
  let px = r.pixels().unwrap()
  let (_, _, rr, _) = px_at(px, 64, 12, 8)
  inspect(rr, content="255")
  r.circle(40.0, 12.0, 8.0, 0.0, white)
  let px2 = r.pixels().unwrap()
  let (_, _, rr2, _) = px_at(px2, 64, 40, 12)
  inspect(rr2, content="255")
  r.line(2.0, 30.0, 60.0, 30.0, 2.0, white)
  let px3 = r.pixels().unwrap()
  let (_, _, rr3, _) = px_at(px3, 64, 30, 30)
  inspect(rr3, content="255")
  r.ellipse(30.0, 48.0, 10.0, 4.0, 0.0, white)
  let px4 = r.pixels().unwrap()
  let (_, _, rr4, _) = px_at(px4, 64, 30, 48)
  inspect(rr4, content="255")
  r.polygon([(2.0, 56.0), (14.0, 56.0), (8.0, 62.0)], white)
  let px5 = r.pixels().unwrap()
  let (_, _, rr5, _) = px_at(px5, 64, 8, 58)
  inspect(rr5, content="255")
  inspect(r.free(), content="true")
}

///|
test "triangle_fan fills the fan interior and ignores short chains" {
  let r = @kit.Raster::new(64, 64).unwrap()
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  r.triangle_fan((10.0, 50.0), [(10.0, 10.0), (50.0, 10.0)], red)
  let px = r.pixels().unwrap()
  let (b, g, rr, _) = px_at(px, 64, 20, 30)
  inspect(rr, content="255")
  inspect(g, content="0")
  inspect(b, content="0")
  // A chain with fewer than 2 points draws nothing.
  let r2 = @kit.Raster::new(16, 16).unwrap()
  r2.triangle_fan((0.0, 0.0), [(8.0, 8.0)], red)
  let px2 = r2.pixels().unwrap()
  let (_, _, rr2, _) = px_at(px2, 16, 2, 2)
  inspect(rr2, content="0")
  inspect(r.free(), content="true")
  inspect(r2.free(), content="true")
}

///|
test "gradient corners, points, triangles, hsv, sphere, shadow" {
  let r = @kit.Raster::new(64, 64).unwrap()
  let tl = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  let tr = @kit.Rgba::rgb(0.0, 1.0, 0.0)
  let br = @kit.Rgba::rgb(0.0, 0.0, 1.0)
  let bl = @kit.Rgba::rgb(1.0, 1.0, 0.0)
  r.gradient(0.0, 0.0, 62.0, 20.0, tl, tr, br, bl)
  let px = r.pixels().unwrap()
  let (b0, g0, rr0, _) = px_at(px, 64, 1, 1)
  inspect(rr0 > 200 && g0 < 60 && b0 < 60, content="true")
  let (b1, g1, rr1, _) = px_at(px, 64, 60, 1)
  inspect(g1 > 200 && rr1 < 60 && b1 < 60, content="true")
  // one point with its own colour
  let white = @kit.Rgba::rgb(1.0, 1.0, 1.0)
  r.points([(5.0, 30.0)], [white], 4.0)
  let pxp = r.pixels().unwrap()
  let (_, _, rrp, _) = px_at(pxp, 64, 5, 30)
  inspect(rrp, content="255")
  // triangles
  r.triangles([(40.0, 28.0), (60.0, 28.0), (50.0, 44.0)], [white, white, white])
  let pxt = r.pixels().unwrap()
  let (_, _, rrt, _) = px_at(pxt, 64, 50, 34)
  inspect(rrt, content="255")
  // shapes
  r.hsv_circle(50.0, 50.0, 10.0, 1.0)
  r.sphere(12.0, 50.0, 8.0, (0.0, 0.0, 1.0), @kit.Rgba::rgb(0.5, 0.5, 0.5))
  let pxs = r.pixels().unwrap()
  let (_, gs, _, _) = px_at(pxs, 64, 12, 48)
  inspect(gs > 40, content="true")
  // shadow darkens a fresh raster beside the box
  let r2 = @kit.Raster::new(64, 64).unwrap()
  r2.fill_rect(0.0, 0.0, 64.0, 64.0, @kit.Rgba::rgb(1.0, 1.0, 1.0))
  r2.shadow(20.0, 20.0, 20.0, 20.0, 2.0, 8.0, 0.8)
  let pxs2 = r2.pixels().unwrap()
  let (bs, gs2, rs2, _) = px_at(pxs2, 64, 41, 30)
  inspect(rs2 < 250 || gs2 < 250 || bs < 250, content="true")
  let r3 = @kit.Raster::new(64, 64).unwrap()
  r3.fill_rect(0.0, 0.0, 64.0, 64.0, @kit.Rgba::rgb(1.0, 1.0, 1.0))
  r3.box_shadow(
    { x: 20, y: 20, w: 20, h: 20 },
    2.0,
    3.0,
    @kit.Rgba::rgb(0.0, 0.0, 0.0),
    { x: 20, y: 20, w: 20, h: 20 },
    2.0,
  )
  let pxs3 = r3.pixels().unwrap()
  let (_, gs3, _, _) = px_at(pxs3, 64, 42, 30)
  inspect(gs3 < 250, content="true")
  let _ = r.free()
  let _ = r2.free()
  let _ = r3.free()
}

///|
test "frames, damage and clip" {
  let r = @kit.Raster::new(32, 32).unwrap()
  r.begin_frame(32, 32)
  r.fill_rect(0.0, 0.0, 32.0, 32.0, @kit.Rgba::rgb(0.2, 0.4, 0.6))
  r.end_frame()
  let d1 = r.damage()
  inspect(d1.length() > 0, content="true")
  r.begin_frame(32, 32)
  r.end_frame()
  let d2 = r.damage()
  inspect(d2.length(), content="0")
  // clip limits the drawing
  r.begin_frame(32, 32)
  r.fill_rect(0.0, 0.0, 32.0, 32.0, @kit.Rgba::rgb(0.0, 0.0, 0.0))
  r.set_clip(0, 0, 8, 8)
  r.fill_rect(0.0, 0.0, 32.0, 32.0, @kit.Rgba::rgb(1.0, 0.0, 0.0))
  r.set_clip_none()
  r.fill_rect(0.0, 0.0, 4.0, 4.0, @kit.Rgba::rgb(0.0, 1.0, 0.0))
  r.end_frame()
  let px = r.pixels().unwrap()
  let (_, _, r_in, _) = px_at(px, 32, 6, 6)
  inspect(r_in, content="255")
  let (_, g_out, r_out, _) = px_at(px, 32, 20, 20)
  inspect(r_out, content="0")
  inspect(g_out, content="0")
  let (_, g_corner, _, _) = px_at(px, 32, 1, 1)
  inspect(g_corner, content="255")
  // partial frame damage
  r.begin_frame(32, 32)
  r.fill_rect(10.0, 10.0, 4.0, 4.0, @kit.Rgba::rgb(0.0, 0.0, 1.0))
  r.end_frame_region(10, 10, 4, 4)
  let d3 = r.damage()
  inspect(d3.length() > 0, content="true")
  inspect(r.free(), content="true")
}

///|
test "image from bytes and mesh draw pixels" {
  let r = @kit.Raster::new(16, 16).unwrap()
  // 2x2 premultiplied 0xAARRGGBB pixels (little-endian bytes B,G,R,A)
  // (0,0) red opaque, (1,0) green opaque, (0,1) blue opaque, (1,1) white
  let raw : FixedArray[Byte] = [
    b'\x00', b'\x00', b'\xff', b'\xff', b'\x00', b'\xff', b'\x00', b'\xff', b'\xff', b'\x00',
    b'\x00', b'\xff', b'\xff', b'\xff', b'\xff', b'\xff',
  ]
  let img : Bytes = Bytes::makei(16, fn(i) { raw[i] })
  r.image(0.0, 0.0, 16.0, 16.0, img, 2, 2)
  let px = r.pixels().unwrap()
  // bilinear filtering blends the 2x2 texels; the top-left quarter stays red-dominant
  let (b0, g0, rr, _a0) = px_at(px, 16, 4, 4)
  inspect(rr > 180 && g0 < 80 && b0 < 60, content="true")
  let (b2, g2, r2, _) = px_at(px, 16, 12, 4)
  inspect(g2 > 150 && r2 < 90 && b2 < 80, content="true")
  // source rect: only the top-left texel (red) scaled over the right half
  let r2 = @kit.Raster::new(16, 16).unwrap()
  r2.image(0.0, 0.0, 16.0, 16.0, img, 2, 2, src={ x: 0, y: 0, w: 1, h: 1 })
  let px2 = r2.pixels().unwrap()
  let (_, g3, r3, _) = px_at(px2, 16, 12, 12)
  inspect(r3 > 240 && g3 < 15, content="true")
  // mesh: one white triangle (col 0xFFFFFFFF)
  let r3 = @kit.Raster::new(16, 16).unwrap()
  let xyuv : FixedArray[Float] = [
    0.0, 0.0, 0.0, 0.0, 16.0, 0.0, 0.0, 0.0, 0.0, 16.0, 0.0, 0.0,
  ]
  let cols : FixedArray[Int] = [-1, -1, -1]
  let idx : FixedArray[Int] = [0, 1, 2]
  r3.mesh(xyuv, cols, idx, 3)
  let px3 = r3.pixels().unwrap()
  let (_, _, r4, _) = px_at(px3, 16, 3, 3)
  inspect(r4 > 240, content="true")
  // pixmap_read of the same bytes returns them unchanged
  let read = @kit.pixmap_read(img, 2, 2, 0, 0, 2).unwrap()
  inspect(read.length(), content="16")
  inspect(read[2], content="255")
  let _ = r.free()
  let _ = r2.free()
  let _ = r3.free()
}

///|
test "widget draws a base and view buffer size is positive" {
  let r = @kit.Raster::new(32, 32).unwrap()
  r.widget(
    2.0,
    2.0,
    28.0,
    28.0,
    3.0,
    15,
    inner_top=@kit.Rgba::rgb(0.8, 0.8, 0.8),
    inner_bottom=@kit.Rgba::rgb(0.2, 0.2, 0.2),
    outline=@kit.Rgba::rgb(0.0, 0.0, 0.0),
    outline_width=1.0,
    emboss=@kit.Rgba::rgb(0.5, 0.5, 0.5),
  )
  let px = r.pixels().unwrap()
  let (_, _, rr, _) = px_at(px, 32, 16, 16)
  inspect(rr > 20, content="true")
  inspect(@kit.raster_view_size() > 0, content="true")
  let _ = r.free()
}

///|
test "raster damage returns more than 16 rects without loss" {
  let r = @kit.Raster::new(1024, 1024).unwrap()
  let bg = @kit.Rgba::rgb(0.2, 0.4, 0.6)
  r.begin_frame(1024, 1024)
  r.fill_rect(0.0, 0.0, 1024.0, 1024.0, bg)
  r.end_frame()

  let fg = @kit.Rgba::rgb(1.0, 1.0, 1.0)
  let cols : Array[Int] = [1, 3, 5, 7, 9]
  let rows : Array[Int] = [1, 3, 5, 7, 9, 11]
  r.begin_frame(1024, 1024)
  for ri = 0; ri < rows.length(); ri = ri + 1 {
    for ci = 0; ci < cols.length(); ci = ci + 1 {
      let x = cols[ci] * 64 + 8
      let y = rows[ri] * 32 + 8
      r.fill_rect(x.to_double(), y.to_double(), 16.0, 8.0, fg)
    }
  }
  r.end_frame()

  let d1 = r.damage()
  let d2 = r.damage()
  assert_eq(d1.length(), 30)
  assert_eq(d2.length(), 30)
  for i = 0; i < d1.length(); i = i + 1 {
    assert_true(d1[i].x == d2[i].x && d1[i].y == d2[i].y)
    assert_true(d1[i].w == d2[i].w && d1[i].h == d2[i].h)
  }
  for ri = 0; ri < rows.length(); ri = ri + 1 {
    for ci = 0; ci < cols.length(); ci = ci + 1 {
      let ex = cols[ci] * 64
      let ey = rows[ri] * 32
      let mut found = false
      for i = 0; i < d1.length(); i = i + 1 {
        if d1[i].x == ex && d1[i].y == ey && d1[i].w == 64 && d1[i].h == 32 {
          found = true
        }
      }
      assert_true(found)
    }
  }
  assert_true(r.free())
}
