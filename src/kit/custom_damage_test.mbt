// Tests for custom_damage.mbt: partial custom-node damage, full-node damage
// reset, and active draw-clip queries.

///|
test "custom partial damage clips paint and reset drops full-node damage" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let cust = @kit.Node::new(@kit.NodeKind::Custom).unwrap()
  cust.geom_set_manager(@kit.GeomManager::Pack)
  cust.geom_set("fill", 1.0)
  cust.geom_set("expand", 1.0)
  inspect(root.add(cust), content="true")
  let clips : Array[@kit.Rect?] = []
  let color : Ref[@kit.Rgba] = Ref(@kit.Rgba::rgb(1.0, 0.0, 0.0))
  let cls = @kit.CustomClass::new(
    natural=@kit.Size::new(200, 120),
    draw=fn(r, rect) {
      clips.push(r.draw_clip())
      let c = color.val
      r.fill_rect(
        rect.x.to_double(),
        rect.y.to_double(),
        rect.w.to_double(),
        rect.h.to_double(),
        c,
      )
    },
  )
  inspect(cls.attach(cust), content="true")
  @kit.custom_request_frame(cust, 0)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(200, 120).unwrap()
  let regions0 = ctx.render(raster, 200, 120, full=true)
  inspect(regions0 > 0, content="true")
  match clips.last() {
    Some(Some(c)) => {
      inspect(c.x, content="0")
      inspect(c.y, content="0")
      inspect(c.w, content="200")
      inspect(c.h, content="120")
    }
    _ => inspect("missing clip", content="full clip")
  }
  // Queue only a small sub-rectangle after changing the paint color.
  color.val = @kit.Rgba::rgb(0.0, 0.0, 1.0)
  inspect(cust.reset_damage(), content="0")
  inspect(cust.invalidate_rect(@kit.Rect::new(50, 30, 40, 20)), content="true")
  let regions1 = ctx.render(raster, 200, 120, full=false)
  inspect(regions1, content="1")
  match clips.last() {
    Some(Some(c)) => {
      inspect(c.x, content="50")
      inspect(c.y, content="30")
      inspect(c.w, content="40")
      inspect(c.h, content="20")
    }
    _ => inspect("missing clip", content="partial clip")
  }
  let px = raster.pixels().unwrap()
  let inside = (35 * 200 + 60) * 4
  inspect(px[inside].to_int(), content="255")
  let outside = (35 * 200 + 20) * 4
  inspect(px[outside + 2].to_int(), content="255")
  // Kit queues full-node damage on press; reset_damage removes it before the
  // tight rectangle is queued, so only the tight rectangle is painted.
  let _ = ctx.press(50, 40, @kit.MOD_BUTTON1)
  inspect(cust.reset_damage() > 0, content="true")
  color.val = @kit.Rgba::rgb(0.0, 1.0, 0.0)
  inspect(cust.invalidate_rect(@kit.Rect::new(10, 10, 20, 20)), content="true")
  let regions2 = ctx.render(raster, 200, 120, full=false)
  inspect(regions2, content="1")
  match clips.last() {
    Some(Some(c)) => {
      inspect(c.x, content="10")
      inspect(c.y, content="10")
      inspect(c.w, content="20")
      inspect(c.h, content="20")
    }
    _ => inspect("missing clip", content="event clip")
  }
  let px2 = raster.pixels().unwrap()
  let hit = (15 * 200 + 15) * 4
  inspect(px2[hit + 1].to_int(), content="255")
  let untouched = (35 * 200 + 60) * 4
  inspect(px2[untouched].to_int(), content="255")
  let _ = ctx.free()
  let _ = cust.free()
  let _ = raster.free()
  let _ = root.free()
  @bui.text_sync()
}
