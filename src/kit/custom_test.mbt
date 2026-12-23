// Tests for custom.mbt (C: BK_custom_set / BK_custom_request_frame /
// BK_custom_set_cursor / BK_custom_set_touch / BK_custom_has_focus,
// BKCustomEvent, BKCustomClass).

///|
test "custom node: draw, pointer and key events, free callback" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let cust = @kit.Node::new(@kit.NodeKind::Custom).unwrap()
  cust.geom_set_manager(@kit.GeomManager::Pack)
  cust.geom_set("fill", 1.0)
  cust.geom_set("expand", 1.0)
  inspect(root.add(cust), content="true")
  let events : Array[@kit.CustomEvent] = []
  let freed : Ref[Int] = Ref(0)
  let rects : Array[@kit.Rect] = []
  let cls = @kit.CustomClass::new(
    natural=@kit.Size::new(200, 120),
    event=fn(e) {
      events.push(e)
      match e.kind {
        @kit.CustomEventKind::Key => true
        _ => false
      }
    },
    draw=fn(r, rect) {
      rects.push(rect)
      r.fill_rect(
        rect.x.to_double(),
        rect.y.to_double(),
        rect.w.to_double(),
        rect.h.to_double(),
        @kit.Rgba::rgb(1.0, 0.0, 0.0),
      )
    },
    free=fn() { freed.val = freed.val + 1 },
  )
  inspect(cls.attach(cust), content="true")
  @kit.custom_set_cursor(cust, @kit.Cursor::Hand)
  @kit.custom_set_touch(cust, @kit.TouchMode::Raw)
  @kit.custom_request_frame(cust, 0)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(200, 120).unwrap()
  let regions = ctx.render(raster, 200, 120, full=true)
  inspect(regions > 0, content="true")
  inspect(rects.length() > 0, content="true")
  inspect(rects[0].w, content="200")
  inspect(rects[0].h, content="120")
  let px = raster.pixels().unwrap()
  let idx = (60 * 200 + 100) * 4
  inspect(px[idx + 2].to_int(), content="255")
  inspect(px[idx + 1].to_int(), content="0")
  // pointer press and release over the node
  let _ = ctx.press(50, 40, @kit.MOD_BUTTON1)
  let _ = ctx.release(50, 40, @kit.MOD_BUTTON1)
  let _ = ctx.motion(20, 30, 0)
  let _ = ctx.wheel(50, 40, 1, 0)
  // key event is handled by the custom node
  let _ = ctx.key("a", "a", 0)
  let mut has_press = false
  let mut has_release = false
  let mut has_key = false
  let mut press_x = -1.0
  let mut press_y = -1.0
  let mut key_text = ""
  for i = 0; i < events.length(); i = i + 1 {
    let e = events[i]
    match e.kind {
      @kit.CustomEventKind::Press => {
        has_press = true
        press_x = e.x
        press_y = e.y
      }
      @kit.CustomEventKind::Release => has_release = true
      @kit.CustomEventKind::Key => {
        has_key = true
        key_text = e.text
      }
      _ => ()
    }
  }
  inspect(has_press, content="true")
  inspect(has_release, content="true")
  inspect(has_key, content="true")
  inspect(press_x, content="50")
  inspect(press_y, content="40")
  inspect(key_text, content="a")
  // focus was taken by the click
  inspect(@kit.custom_has_focus(cust), content="true")
  inspect(@kit.custom_data(cust) != 0UL, content="true")
  let _ = ctx.free()
  inspect(freed.val, content="0")
  inspect(cust.free(), content="true")
  inspect(freed.val, content="1")
  let _ = raster.free()
  let _ = root.free()
  @bui.text_sync()
}

///|
test "custom event kind round-trips and attach rejects non-custom nodes" {
  for i = 1; i <= 12; i = i + 1 {
    inspect(@kit.CustomEventKind::from_int(i).to_int(), content=i.to_string())
  }
  match @kit.CustomEventKind::from_int(77) {
    @kit.CustomEventKind::Unknown(v) => inspect(v, content="77")
    _ => inspect("known", content="unknown")
  }
  inspect(@kit.TouchMode::Scroll.to_int(), content="0")
  inspect(@kit.TouchMode::Pointer.to_int(), content="1")
  inspect(@kit.TouchMode::Raw.to_int(), content="2")
  let label = @kit.Node::new(@kit.NodeKind::Label).unwrap()
  let cls = @kit.CustomClass::new()
  inspect(cls.attach(label), content="false")
  let _ = label.free()
}
