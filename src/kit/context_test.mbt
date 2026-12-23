///|
fn setup_frame_button() -> (@kit.Node, @kit.Node, @kit.Context, @kit.Raster) {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let btn = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let _ = btn.set_str("text", "Apply")
  btn.geom_set_manager(@kit.GeomManager::Pack)
  btn.geom_set("fill", 3.0)
  let _ = root.add(btn)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(200, 80).unwrap()
  (root, btn, ctx, raster)
}

///|
test "context render lifecycle" {
  let (root, btn, ctx, raster) = setup_frame_button()
  inspect(ctx.render(raster, 200, 80, full=true), content="1")
  inspect(root.rect().w, content="200")
  inspect(root.rect().h, content="80")
  inspect(btn.rect().x, content="0")
  inspect(btn.rect().y, content="0")
  inspect(btn.rect().w, content="200")
  inspect(btn.rect().h > 0, content="true")
  inspect(ctx.needs_render(), content="false")
  // nothing changed: no damaged region
  inspect(ctx.render(raster, 200, 80), content="0")
  // changing a property marks the context dirty again
  inspect(btn.set_str("text", "Apply!"), content="true")
  inspect(ctx.render(raster, 200, 80) > 0, content="true")
  inspect(ctx.configure(200, 80), content="false")
  if ctx.hover() is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  if ctx.focus() is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  inspect(ctx.modal_active(), content="false")
  inspect(ctx.tooltip_visible(), content="false")
  inspect(ctx.popup_count(), content="0")
  let (undo_n, redo_n) = ctx.undo_depth()
  inspect(undo_n, content="0")
  inspect(redo_n, content="0")
  inspect(ctx.undo(), content="false")
  inspect(ctx.redo(), content="false")
  match ctx.root() {
    Some(n) => inspect(n.kind(), content="frame")
    None => inspect("none", content="frame")
  }
  inspect(ctx.free(), content="true")
  inspect(ctx.free(), content="false")
  inspect(root.free(), content="true")
  @bui.text_sync()
}

///|
test "context pointer input: click and slider drag" {
  let (root, _btn, ctx, raster) = setup_frame_button()
  let events : Array[@kit.Event] = []
  ctx.set_host(Some(@kit.Host::new(emit=fn(ev) { events.push(ev) })))
  let _ = ctx.render(raster, 200, 80, full=true)
  match ctx.hit_at(100, 10) {
    Some(n) => inspect(n.kind(), content="button")
    None => inspect("none", content="button")
  }
  let _ = ctx.motion(100, 10, 0)
  match ctx.hover() {
    Some(n) => inspect(n.kind(), content="button")
    None => inspect("none", content="button")
  }
  inspect(ctx.press(100, 10, @kit.MOD_BUTTON1), content="true")
  inspect(ctx.release(100, 10, @kit.MOD_BUTTON1), content="true")
  inspect(events.length(), content="1")
  if events.length() > 0 {
    let ev = events[0]
    inspect(ev.kind.to_int(), content="2")
    inspect(ev.node.kind(), content="button")
  }
  @bui.text_sync()
  let _ = ctx.free()
  let _ = root.free()
  // slider drag
  let root2 = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  slider.geom_set_manager(@kit.GeomManager::Pack)
  slider.geom_set("fill", 3.0)
  let _ = root2.add(slider)
  let ctx2 = @kit.Context::new(root2)
  let events2 : Array[@kit.Event] = []
  ctx2.set_host(Some(@kit.Host::new(emit=fn(ev) { events2.push(ev) })))
  let r2 = @kit.Raster::new(200, 80).unwrap()
  let _ = ctx2.render(r2, 200, 80, full=true)
  let sr = slider.rect()
  inspect(sr.h > 0, content="true")
  inspect(slider.get_num("value"), content="0")
  let cx = sr.x + sr.w / 2
  let cy = sr.y + sr.h / 2
  let _ = ctx2.press(cx, cy, @kit.MOD_BUTTON1)
  let _ = ctx2.motion(cx + 20, cy, @kit.MOD_BUTTON1)
  let _ = ctx2.release(cx + 20, cy, @kit.MOD_BUTTON1)
  inspect(slider.get_num("value") > 0.0, content="true")
  inspect(events2.length() >= 1, content="true")
  if events2.length() >= 1 {
    let ev = events2[0]
    inspect(ev.kind.to_int(), content="1")
    inspect(ev.node.kind(), content="slider")
    inspect(ev.a > 0.0, content="true")
  }
  // setting the value programmatically notifies too
  let before = events2.length()
  inspect(slider.set_value(0.25), content="true")
  inspect(events2.length(), content=(before + 1).to_string())
  @bui.text_sync()
  let _ = ctx2.free()
  let _ = root2.free()
}

///|
test "context shortcuts, clipboard and user token" {
  let (root, _btn, ctx, _raster) = setup_frame_button()
  let events : Array[@kit.Event] = []
  ctx.set_host(Some(@kit.Host::new(emit=fn(ev) { events.push(ev) })))
  ctx.bind("ctrl+s", 7)
  inspect(ctx.key("", "s", @kit.MOD_CTRL), content="true")
  inspect(events.length(), content="1")
  if events.length() > 0 {
    inspect(events[0].kind.to_int(), content="3")
    match events[0].token() {
      Some(t) => inspect(t, content="7")
      None => inspect("none", content="some")
    }
  }
  ctx.set_user(42)
  inspect(ctx.user(), content="42")
  let _ = ctx.free()
  let _ = root.free()
  // clipboard without a host: the context keeps its own text
  let root2 = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx2 = @kit.Context::new(root2)
  ctx2.clipboard_set("hello")
  match ctx2.clipboard_get() {
    Some(s) => inspect(s, content="hello")
    None => inspect("none", content="hello")
  }
  inspect(ctx2.cursor().to_int(), content="0")
  let _ = ctx2.free()
  let _ = root2.free()
}

///|
test "raster basics" {
  let r = @kit.Raster::new(64, 48).unwrap()
  inspect(r.width(), content="64")
  inspect(r.height(), content="48")
  inspect(r.alpha(), content="false")
  r.clear(0, 0, 64, 48)
  let px = r.pixels().unwrap()
  inspect(px.length(), content="12288")
  let mut nonzero = 0
  for i = 0; i < px.length(); i = i + 1 {
    if px[i] != b'\x00' {
      nonzero = nonzero + 1
    }
  }
  inspect(nonzero, content="0")
  r.set_alpha(true)
  inspect(r.alpha(), content="true")
  r.invalidate()
  inspect(r.free(), content="true")
  inspect(r.free(), content="false")
  if @kit.Raster::new(0, 10) is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  if @kit.Raster::new(-1, 10) is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
}
