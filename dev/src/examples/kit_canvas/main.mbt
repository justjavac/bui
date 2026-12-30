// kit_canvas: a display-list "canvas" node (rect, round rect, text, image,
// shadow, effect fallback), with set/add/put/raise/delete/truncate.
//
// Run:  moon run dev/src/examples/kit_canvas --target native -- --out kit_canvas.ppm

///|
fn solid_pixels(w : Int, h : Int, r : Int, g : Int, b : Int, a : Int) -> Bytes {
  // premultiplied 0xAARRGGBB stored little-endian: B, G, R, A
  Bytes::makei(w * h * 4, fn(i) {
    let v = match i % 4 {
      0 => b
      1 => g
      2 => r
      _ => a
    }
    if i % 4 == 3 {
      a.clamp(min=0, max=255).to_byte()
    } else {
      (v * a / 255).clamp(min=0, max=255).to_byte()
    }
  })
}

///|
fn main {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let canvas = @kit.Node::new(@kit.NodeKind::Canvas).unwrap()
  canvas.geom_set_manager(@kit.GeomManager::Pack)
  canvas.geom_set("fill", 1.0)
  canvas.geom_set("expand", 1.0)
  let _ = root.add(canvas)
  let bg = @kit.CanvasItem::rect(
    1,
    0.0,
    0.0,
    320.0,
    200.0,
    fill=@kit.Rgba::rgb(0.12, 0.12, 0.14),
  )
  let box = @kit.CanvasItem::round_rect(
    2,
    20.0,
    20.0,
    120.0,
    60.0,
    10.0,
    fill=@kit.Rgba::rgb(0.2, 0.45, 0.85),
  )
  let title = @kit.CanvasItem::text(
    3,
    "Canvas",
    30.0,
    110.0,
    color=@kit.Rgba::rgb(0.95, 0.95, 0.95),
  )
  let img = @kit.CanvasItem::image(
    4,
    160.0,
    20.0,
    64.0,
    64.0,
    Pixels(solid_pixels(4, 4, 240, 80, 40, 255), 4, 4),
    fit=@kit.Fit::Fill,
  )
  let shadow = @kit.CanvasItem::shadow(
    5,
    @kit.Rect::new(24, 124, 120, 50),
    @kit.Rect::new(20, 120, 120, 50),
    8.0,
    8.0,
    6.0,
    @kit.Rgba::new(0.0, 0.0, 0.0, 0.6),
  )
  let card = @kit.CanvasItem::round_rect(
    6,
    20.0,
    120.0,
    120.0,
    50.0,
    8.0,
    fill=@kit.Rgba::rgb(0.28, 0.28, 0.3),
  )
  let effect = @kit.CanvasItem::effect(
    7,
    240.0,
    110.0,
    60.0,
    60.0,
    0,
    fallback=Pixels(solid_pixels(4, 4, 40, 200, 120, 255), 4, 4),
  )
  @kit.canvas_set_item(canvas, bg)
  @kit.canvas_set_item(canvas, box)
  @kit.canvas_set_item(canvas, title)
  @kit.canvas_add_item(canvas, img)
  @kit.canvas_add_item(canvas, shadow)
  @kit.canvas_add_item(canvas, card)
  @kit.canvas_add_item(canvas, effect)
  let after_build = @kit.canvas_count(canvas)
  // replace the text item in place, drop the card, and rebuild two items via put
  @kit.canvas_set_item(canvas, @kit.CanvasItem::text(3, "Canvas!", 30.0, 110.0, color=@kit.Rgba::rgb(1.0, 0.9, 0.4)))
  @kit.canvas_delete(canvas, 6)
  @kit.canvas_put_item(canvas, 4, @kit.CanvasItem::rect(10, 250.0, 20.0, 40.0, 40.0, fill=@kit.Rgba::rgb(0.9, 0.9, 0.2)))
  @kit.canvas_truncate(canvas, 6)
  @kit.canvas_raise(canvas, 1, false)
  let after_edit = @kit.canvas_count(canvas)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(320, 200).unwrap()
  let regions = ctx.render(raster, 320, 200, full=true)
  let px = raster.pixels().unwrap()
  let mut lit = 0
  for i = 0; i < px.length(); i = i + 1 {
    if px[i] != b'\x00' {
      lit = lit + 1
    }
  }
  let path = @support.save_ppm(raster, "kit_canvas.ppm")
  println(
    "kit_canvas: items=" +
    after_build.to_string() +
    "->" +
    after_edit.to_string() +
    " regions=" +
    regions.to_string() +
    " lit_bytes=" +
    lit.to_string() +
    " out=" +
    path,
  )
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
}
