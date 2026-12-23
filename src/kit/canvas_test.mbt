// Tests for canvas.mbt (C: BK_canvas_set_item / add_item / put_item /
// truncate / delete / raise / count, BKCanvasItem, BK_ITEM_*).

///|
fn cv_px(px : Bytes, w : Int, x : Int, y : Int) -> (Int, Int, Int) {
  let i = (y * w + x) * 4
  (px[i + 2].to_int(), px[i + 1].to_int(), px[i].to_int())
}

///|
fn canvas_root(w : Int, h : Int) -> (@kit.Node, @kit.Node, @kit.Context, @kit.Raster) {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let canvas = @kit.Node::new(@kit.NodeKind::Canvas).unwrap()
  canvas.geom_set_manager(@kit.GeomManager::Pack)
  canvas.geom_set("fill", 1.0)
  canvas.geom_set("expand", 1.0)
  let _ = root.add(canvas)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(w, h).unwrap()
  (root, canvas, ctx, raster)
}

///|
test "canvas items: set, replace, raise, delete and count" {
  let (root, canvas, ctx, raster) = canvas_root(120, 80)
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  let green = @kit.Rgba::rgb(0.0, 1.0, 0.0)
  let blue = @kit.Rgba::rgb(0.0, 0.0, 1.0)
  @kit.canvas_set_item(canvas, @kit.CanvasItem::rect(1, 0.0, 0.0, 40.0, 40.0, fill=red))
  @kit.canvas_set_item(canvas, @kit.CanvasItem::rect(2, 10.0, 10.0, 40.0, 40.0, fill=green))
  inspect(@kit.canvas_count(canvas), content="2")
  inspect(ctx.render(raster, 120, 80, full=true) > 0, content="true")
  let px = raster.pixels().unwrap()
  let (r1, g1, _) = cv_px(px, 120, 30, 30)
  inspect(r1 < 20 && g1 > 230, content="true")
  // raising item 1 to the top covers item 2
  @kit.canvas_raise(canvas, 1, true)
  inspect(ctx.render(raster, 120, 80, full=true) > 0, content="true")
  let px2 = raster.pixels().unwrap()
  let (r2, g2, _) = cv_px(px2, 120, 30, 30)
  inspect(r2 > 230 && g2 < 20, content="true")
  // replacing item 1 by id keeps the count and changes the colour
  @kit.canvas_set_item(canvas, @kit.CanvasItem::rect(1, 0.0, 0.0, 40.0, 40.0, fill=blue))
  inspect(@kit.canvas_count(canvas), content="2")
  inspect(ctx.render(raster, 120, 80, full=true) > 0, content="true")
  let px3 = raster.pixels().unwrap()
  let (r3, _, b3) = cv_px(px3, 120, 15, 15)
  inspect(b3 > 230 && r3 < 20, content="true")
  // delete by id, then clear everything with a negative id
  @kit.canvas_delete(canvas, 2)
  inspect(@kit.canvas_count(canvas), content="1")
  @kit.canvas_delete(canvas, -1)
  inspect(@kit.canvas_count(canvas), content="0")
  let _ = ctx.free()
  let _ = raster.free()
  let _ = root.free()
  @bui.text_sync()
}

///|
test "canvas put/truncate rebuilds a display list" {
  let (root, canvas, ctx, raster) = canvas_root(60, 40)
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  let green = @kit.Rgba::rgb(0.0, 1.0, 0.0)
  @kit.canvas_put_item(canvas, 0, @kit.CanvasItem::rect(10, 0.0, 0.0, 60.0, 40.0, fill=red))
  @kit.canvas_put_item(canvas, 1, @kit.CanvasItem::rect(11, 0.0, 0.0, 30.0, 40.0, fill=green))
  @kit.canvas_truncate(canvas, 2)
  inspect(@kit.canvas_count(canvas), content="2")
  inspect(ctx.render(raster, 60, 40, full=true) > 0, content="true")
  let px = raster.pixels().unwrap()
  let (r0, g0, _) = cv_px(px, 60, 10, 20)
  inspect(g0 > 230 && r0 < 20, content="true")
  let (r1, _, _) = cv_px(px, 60, 45, 20)
  inspect(r1 > 230, content="true")
  // shrink the list to one item
  @kit.canvas_truncate(canvas, 1)
  inspect(@kit.canvas_count(canvas), content="1")
  let _ = ctx.free()
  let _ = raster.free()
  let _ = root.free()
  @bui.text_sync()
}

///|
test "canvas shapes, shadow and image item render" {
  let (root, canvas, ctx, raster) = canvas_root(120, 80)
  let white = @kit.Rgba::rgb(1.0, 1.0, 1.0)
  @kit.canvas_add_item(
    canvas,
    @kit.CanvasItem::round_rect(
      1,
      2.0,
      2.0,
      20.0,
      16.0,
      4.0,
      fill=white,
      outline=@kit.Rgba::rgb(0.0, 0.0, 0.0),
      width=1.0,
    ),
  )
  @kit.canvas_add_item(canvas, @kit.CanvasItem::oval(2, 30.0, 2.0, 16.0, 16.0, fill=white))
  @kit.canvas_add_item(
    canvas,
    @kit.CanvasItem::line(3, [(50.0, 4.0), (70.0, 4.0)], color=white, width=3.0),
  )
  @kit.canvas_add_item(
    canvas,
    @kit.CanvasItem::polygon(4, [(75.0, 2.0), (95.0, 2.0), (85.0, 18.0)], fill=white),
  )
  @kit.canvas_add_item(
    canvas,
    @kit.CanvasItem::arc(5, 2.0, 24.0, 20.0, 20.0, 0.0, 180.0, fill=white),
  )
  @kit.canvas_add_item(
    canvas,
    @kit.CanvasItem::shadow(
      6,
      { x: 4, y: 4, w: 30, h: 24 },
      { x: 8, y: 8, w: 22, h: 16 },
      3.0,
      2.0,
      2.0,
      @kit.Rgba::rgb(0.0, 0.0, 0.0),
    ),
  )
  // 2x2 straight RGBA image: red, green / blue, white
  let raw : FixedArray[Byte] = [
    b'\xff', b'\x00', b'\x00', b'\xff', b'\x00', b'\xff', b'\x00', b'\xff', b'\x00', b'\x00',
    b'\xff', b'\xff', b'\xff', b'\xff', b'\xff', b'\xff',
  ]
  let rgba : Bytes = Bytes::makei(16, fn(i) { raw[i] })
  @kit.canvas_add_item(
    canvas,
    @kit.CanvasItem::image(
      7,
      40.0,
      30.0,
      32.0,
      32.0,
      @kit.ImageSource::Pixels(rgba, 2, 2),
      fit=@kit.Fit::Fill,
    ),
  )
  @kit.canvas_add_item(
    canvas,
    @kit.CanvasItem::text(
      8,
      "Ag",
      60.0,
      65.0,
      color=white,
      anchor=@kit.ANCHOR_W | @kit.ANCHOR_S,
      size=16.0,
    ),
  )
  inspect(@kit.canvas_count(canvas), content="8")
  inspect(ctx.render(raster, 120, 80, full=true) > 0, content="true")
  let px = raster.pixels().unwrap()
  let (r0, _, _) = cv_px(px, 120, 10, 10)
  inspect(r0 > 200, content="true")
  let (r1, _, _) = cv_px(px, 120, 38, 10)
  inspect(r1 > 200, content="true")
  let (_, g1, _) = cv_px(px, 120, 60, 4)
  inspect(g1 > 150, content="true")
  let (r2, _, _) = cv_px(px, 120, 85, 8)
  inspect(r2 > 200, content="true")
  // image item: top-left quarter is red-dominant
  let (ri, gi, bi) = cv_px(px, 120, 45, 35)
  inspect(ri > 180 && gi < 90 && bi < 90, content="true")
  // count lit pixels of text area
  let mut lit = 0
  for y = 48; y < 80; y = y + 1 {
    for x = 40; x < 100; x = x + 1 {
      let (rr, gg, bb) = cv_px(px, 120, x, y)
      if rr > 100 || gg > 100 || bb > 100 {
        lit = lit + 1
      }
    }
  }
  inspect(lit > 10, content="true")
  let _ = ctx.free()
  let _ = raster.free()
  let _ = root.free()
  @bui.text_sync()
}
