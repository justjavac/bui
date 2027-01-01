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

///|
test "custom reset keeps merged popup damage and erases closed popup" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let cust = @kit.Node::new(@kit.NodeKind::Custom).unwrap()
  cust.geom_set_manager(@kit.GeomManager::Place)
  cust.geom_set("x", 0.0)
  cust.geom_set("y", 0.0)
  cust.geom_set("width", 240.0)
  cust.geom_set("height", 160.0)
  inspect(root.add(cust), content="true")
  let cls = @kit.CustomClass::new(
    natural=@kit.Size::new(240, 160),
    draw=fn(r, rect) {
      r.fill_rect(
        rect.x.to_double(),
        rect.y.to_double(),
        rect.w.to_double(),
        rect.h.to_double(),
        @kit.Rgba::rgb(1.0, 0.0, 0.0),
      )
    },
  )
  inspect(cls.attach(cust), content="true")
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(240, 160).unwrap()
  let _ = ctx.configure(240, 160)
  let _ = ctx.render(raster, 240, 160, full=true)
  @kit.open_menu(
    ctx,
    Some(cust),
    [@kit.MenuItem::new("One", token=1), @kit.MenuItem::new("Two", token=2)],
    title="File",
    at_x=20,
    at_y=20,
  )
  let menu = @kit.popup(ctx, 0).unwrap()
  // Opening the menu queues both the popup and the owner custom canvas; the
  // custom reset must keep the popup rect after dropping the merged full-node
  // damage.
  inspect(cust.reset_damage() > 0, content="true")
  inspect(cust.invalidate_rect(@kit.Rect::new(0, 0, 8, 8)), content="true")
  let _ = ctx.render(raster, 240, 160, full=false)
  match @kit.menu_row_rect(menu, 0) {
    Some(rr) => {
      let cx = rr.x + rr.w / 2
      let cy = rr.y + rr.h / 2
      let px = raster.pixels().unwrap()
      let idx = (cy * 240 + cx) * 4
      let bg = (150 * 240 + 220) * 4
      // Red custom canvas background would mean the popup was not painted.
      inspect(
        px[idx].to_int() != px[bg].to_int() ||
        px[idx + 1].to_int() != px[bg + 1].to_int() ||
        px[idx + 2].to_int() != px[bg + 2].to_int(),
        content="true",
      )
      // Closing the popup re-invalidates the old popup bounds after reset.
      @kit.close_popups(ctx)
      inspect(cust.reset_damage() > 0, content="true")
      inspect(cust.invalidate_rect(@kit.Rect::new(0, 0, 8, 8)), content="true")
      let _ = ctx.render(raster, 240, 160, full=false)
      let px2 = raster.pixels().unwrap()
      inspect(px2[idx].to_int(), content=px[bg].to_int().to_string())
      inspect(px2[idx + 1].to_int(), content=px[bg + 1].to_int().to_string())
      inspect(px2[idx + 2].to_int(), content=px[bg + 2].to_int().to_string())
    }
    None => inspect("none", content="some")
  }
  let _ = ctx.free()
  let _ = cust.free()
  let _ = raster.free()
  let _ = root.free()
  @bui.text_sync()
}
