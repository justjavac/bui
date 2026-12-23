// Tests for screen.mbt (C: BK_area_split/join/dock/swap/close,
// BKScreenAxis, BKDock, BK_AREA_*, BK_EV_AREA, "screen"/"area" properties).

///|
test "screen axis, dock and area event mappings round-trip" {
  inspect(@kit.ScreenAxis::Horizontal.to_int(), content="104")
  inspect(@kit.ScreenAxis::Vertical.to_int(), content="118")
  match @kit.ScreenAxis::from_int(118) {
    @kit.ScreenAxis::Vertical => inspect("v", content="v")
    _ => inspect("h", content="v")
  }
  for i = 0; i <= 4; i = i + 1 {
    let d = @kit.Dock::from_int(i)
    inspect(d.to_int(), content=i.to_string())
  }
  inspect(@kit.AreaEvent::New.to_int(), content="1")
  inspect(@kit.AreaEvent::Close.to_int(), content="2")
  inspect(@kit.AreaEvent::Window.to_int(), content="3")
  match @kit.AreaEvent::from_int(7) {
    @kit.AreaEvent::Other(v) => inspect(v, content="7")
    _ => inspect("known", content="other")
  }
}

///|
test "screen split, swap, join, close and layout" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let screen = @kit.Node::new(@kit.NodeKind::Screen).unwrap()
  screen.geom_set_manager(@kit.GeomManager::Pack)
  screen.geom_set("fill", 1.0)
  screen.geom_set("expand", 1.0)
  let _ = root.add(screen)
  let area = @kit.new_area_node("3dview").unwrap()
  area.geom_set_manager(@kit.GeomManager::Pack)
  area.geom_set("fill", 1.0)
  area.geom_set("expand", 1.0)
  inspect(screen.add(area), content="true")
  inspect(area.get_str("editor").unwrap(), content="3dview")
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(400, 300).unwrap()
  let _ = ctx.render(raster, 400, 300, full=true)
  // split the area: the new area is the second child of the screen
  let second = @kit.area_split(area, @kit.ScreenAxis::Horizontal, factor=0.5).unwrap()
  inspect(screen.child_count(), content="2")
  inspect(@kit.screen_layout(screen) is Some(_), content="true")
  let layout = @kit.screen_layout(screen).unwrap()
  inspect(layout.length() > 0, content="true")
  let _ = ctx.render(raster, 400, 300)
  // swap the two areas, then swap back
  inspect(@kit.area_swap(area, second), content="true")
  let _ = ctx.render(raster, 400, 300)
  inspect(@kit.area_swap(area, second), content="true")
  // the areas are neighbors: joining one into the other leaves a single area
  inspect(@kit.area_join(area, second), content="true")
  inspect(screen.child_count(), content="1")
  // splitting again and docking into the centre keeps two areas
  let third = @kit.area_split(area, @kit.ScreenAxis::Vertical, factor=0.5).unwrap()
  inspect(screen.child_count(), content="2")
  let _ = ctx.render(raster, 400, 300)
  // restoring the saved layout applies to the areas in child order
  inspect(@kit.set_screen_layout(screen, layout), content="true")
  let _ = ctx.render(raster, 400, 300)
  // closing the second area hands its place to its neighbor
  inspect(@kit.area_close(third), content="true")
  inspect(screen.child_count(), content="1")
  let _ = ctx.free()
  let _ = screen.free()
  let _ = root.free()
  let _ = raster.free()
  @bui.text_sync()
}

///|
test "area events decode a and b" {
  let n = @kit.Node::new(@kit.NodeKind::Area).unwrap()
  let ev : @kit.Event = {
    node: n,
    kind: @kit.EventKind::Area,
    ref: @kit.EventRef::RefNone,
    a: 2.0,
    b: 1.0,
  }
  match ev.area_info() {
    Some(info) => {
      inspect(info.index, content="2")
      match info.event {
        @kit.AreaEvent::New => inspect("new", content="new")
        _ => inspect("other", content="new")
      }
    }
    None => inspect("none", content="some")
  }
  let _ = n.free()
  @bui.text_sync()
}
