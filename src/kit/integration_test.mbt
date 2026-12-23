///|
fn render_hello() -> (Int, Bytes) {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  slider.geom_set_manager(@kit.GeomManager::Pack)
  slider.geom_set("fill", 1.0)
  slider.geom_set("expand", 1.0)
  let btn = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let _ = btn.set_str("text", "Apply")
  btn.geom_set_manager(@kit.GeomManager::Pack)
  btn.geom_set("pady0", 4.0)
  let _ = root.add(slider)
  let _ = root.add(btn)
  let ctx = @kit.Context::new(root)
  let events : Array[@kit.Event] = []
  ctx.set_host(Some(@kit.Host::new(emit=fn(ev) { events.push(ev) })))
  let raster = @kit.Raster::new(320, 120).unwrap()
  let regions = ctx.render(raster, 320, 120, full=true)
  let px = raster.pixels().unwrap()
  let _ = ctx.free()
  let _ = root.free()
  @bui.text_sync()
  (regions, px)
}

///|
test "hello headless render is deterministic and non-empty" {
  let (ra, a) = render_hello()
  let (rb, b) = render_hello()
  inspect(ra > 0, content="true")
  inspect(rb > 0, content="true")
  inspect(a.length(), content="153600")
  let mut nonzero = 0
  for i = 0; i < a.length(); i = i + 1 {
    if a[i] != b'\x00' {
      nonzero = nonzero + 1
    }
  }
  inspect(nonzero > 1000, content="true")
  let mut same = true
  for i = 0; i < a.length(); i = i + 1 {
    if a[i] != b[i] {
      same = false
    }
  }
  inspect(same, content="true")
}

///|
test "event kind mapping round-trips" {
  for i = 1; i <= 26; i = i + 1 {
    let k = @kit.EventKind::from_int(i)
    inspect(k.to_int(), content=i.to_string())
  }
  match @kit.EventKind::from_int(999) {
    @kit.EventKind::Unknown(v) => inspect(v, content="999")
    _ => inspect("known", content="unknown")
  }
}

///|
test "event decode: key, gesture, scroll" {
  let node = @kit.Node::new(@kit.NodeKind::Text).unwrap()
  // key event: ref = "text\tkeysym", a = mods
  let key_ev = @kit.Event::decode(node.raw(), 14, @bui.cstr_alloc("s\ts"), 2.0, 0.0)
  inspect(key_ev.kind.to_int(), content="14")
  match key_ev.key() {
    Some(k) => {
      inspect(k.text, content="s")
      inspect(k.keysym, content="s")
    }
    None => inspect("none", content="some")
  }
  // key release: ref = "\tReturn"
  let rel_ev = @kit.Event::decode(node.raw(), 20, @bui.cstr_alloc("\tReturn"), 64.0, 0.0)
  match rel_ev.key() {
    Some(k) => {
      inspect(k.text, content="")
      inspect(k.keysym, content="Return")
    }
    None => inspect("none", content="some")
  }
  inspect(rel_ev.kind.to_int(), content="20")
  // from_touch: a = mods with BK_FROM_TOUCH (64)
  inspect(rel_ev.from_touch(), content="true")
  let mouse_key = @kit.Event::decode(node.raw(), 14, @bui.cstr_alloc("a\ta"), 0.0, 0.0)
  inspect(mouse_key.from_touch(), content="false")
  // gesture event: ref = "mods kind x y"
  let g = @kit.Event::decode(node.raw(), 26, @bui.cstr_alloc("64 1 10 20"), 0.1, 0.0)
  match g.gesture() {
    Some(gi) => {
      inspect(gi.mods, content="64")
      inspect(gi.kind, content="1")
      inspect(gi.x, content="10")
      inspect(gi.y, content="20")
    }
    None => inspect("none", content="some")
  }
  inspect(g.from_touch(), content="true")
  inspect(g.a, content="0.1")
  // scroll event: a = kind, b = value
  let s = @kit.Event::decode(node.raw(), 18, 0UL, 0.0, 0.25)
  match s.scroll() {
    Some(si) => inspect(si.value, content="0.25")
    None => inspect("none", content="some")
  }
  // call event: ref is a token
  let c = @kit.Event::decode(node.raw(), 3, 9UL, 0.0, 0.0)
  match c.token() {
    Some(t) => inspect(t, content="9")
    None => inspect("none", content="some")
  }
  inspect(node.free(), content="true")
}
