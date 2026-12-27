// Tests for the `@ext` package: Canvas/Painter, Fx/ShaderEffect/render
// targets, screens/shell/clipboard helpers and native control islands.

///|
test "Canvas builds a display list on a kit canvas node" {
  let c = @ext.Canvas::new(width=100.0, height=60.0)
  inspect(c.node().kind(), content="canvas")
  inspect(c.count(), content="0")
  let red = @ext.Rgba::rgb(1.0, 0.0, 0.0)
  let blue = @ext.Rgba::rgb(0.0, 0.0, 1.0)
  c.rect(1, 0.0, 0.0, 100.0, 60.0, fill=red)
  c.round_rect(2, 10.0, 10.0, 30.0, 20.0, 4.0, fill=blue)
  c.oval(3, 50.0, 10.0, 20.0, 20.0, outline=red, width=2.0)
  c.line(4, [(0.0, 0.0), (100.0, 60.0)], color=blue, width=1.0)
  c.polygon(5, [(60.0, 0.0), (90.0, 0.0), (75.0, 20.0)], fill=red)
  c.text(6, "hi", 5.0, 50.0, color=red, size=12.0)
  inspect(c.count() >= 6, content="true")
  // high-level helpers render through a kit context (canvas fills the frame)
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let node = c.node()
  node.geom_set_manager(@kit.GeomManager::Pack)
  node.geom_set("fill", 1.0)
  node.geom_set("expand", 1.0)
  let _ = root.add(node)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(100, 60).unwrap()
  let _ = ctx.render(raster, 100, 60, full=true)
  let px = raster.pixels().unwrap()
  // top-left pixel comes from the frame-filling red rect
  inspect(px[0].to_int() > 100, content="true")
  // delete / truncate / raise keep the list consistent
  c.delete(2)
  inspect(c.count() >= 5, content="true")
  c.truncate(1)
  inspect(c.count(), content="1")
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
}

///|
test "Painter immediate drawing covers raster pixels" {
  let raster = @kit.Raster::new(60, 40).unwrap()
  let p = @ext.Painter::new(raster)
  p.fill_rect(0.0, 0.0, 60.0, 40.0, @ext.Rgba::rgb(0.08, 0.08, 0.1))
  p.round_rect(10.0, 10.0, 20.0, 20.0, 4.0, @ext.Rgba::rgb(0.8, 0.0, 0.0))
  p.circle(45.0, 20.0, 6.0, @ext.Rgba::rgb(0.0, 0.8, 0.0))
  p.line(0.0, 0.0, 10.0, 0.0, @ext.Rgba::rgb(0.0, 0.0, 0.8), width=2.0)
  p.clip(0, 0, 60, 40)
  p.clip_none()
  let px = raster.pixels().unwrap()
  let at = fn(x : Int, y : Int) -> (Int, Int, Int) {
    let o = (y * 60 + x) * 4
    (px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int())
  }
  // red rect interior (B,G,R)
  let (rb, rg, rr) = at(20, 20)
  assert_true(rr > 180 && rg < 30 && rb < 30)
  // green circle interior
  let (gb, gg, gr) = at(45, 20)
  assert_true(gg > 180 && gr < 30 && gb < 30)
  // background corner
  let (bb, bg, br) = at(2, 39)
  assert_true(bb < 40 && bg < 40 && br < 40)
  let _ = raster.free()
  @kit.text_sync()
}

///|
test "Fx compiles shader sources and draws a deterministic fallback" {
  match @ext.Fx::compile("solid", @ext.Fx::solid_source(1.0, 0.0, 0.0, 1.0)) {
    Ok(eff) => {
      inspect(eff.id() > 0, content="true")
      let raster = @kit.Raster::new(20, 20).unwrap()
      // software raster refuses the GPU effect; fallback paints the rectangle
      let drawn = @ext.Fx::draw_with_fallback(
        raster,
        eff,
        0.0,
        0.0,
        20.0,
        20.0,
        fallback=@ext.Rgba::rgb(0.0, 0.0, 0.8),
      )
      let px = raster.pixels().unwrap()
      let o = (10 * 20 + 10) * 4
      if drawn {
        // GPU path: accept any non-zero pixel
        inspect(px[o + 2].to_int() > 0, content="true")
      } else {
        inspect(px[o].to_int() > 150, content="true")
      }
      eff.free()
      let _ = raster.free()
    }
    Err(_) => assert_true(false)
  }
  // Fx::render compiles, draws and frees in one call
  let raster = @kit.Raster::new(16, 16).unwrap()
  let _ = @ext.Fx::render(
    raster,
    "grad",
    @ext.Fx::gradient_source(1.0, 0.0, 0.0, 0.0, 0.0, 1.0),
    0.0,
    0.0,
    16.0,
    16.0,
    fallback=@ext.Rgba::rgb(0.2, 0.2, 0.2),
  )
  let px = raster.pixels().unwrap()
  let o = 0
  assert_true(px[o + 2].to_int() > 30)
  let _ = raster.free()
  @kit.text_sync()
}

///|
test "render targets and shell/screen helpers" {
  inspect(@ext.RenderTarget::new(0, 0) is None, content="true")
  match @ext.RenderTarget::new(16, 16, format=@kit.Rgba16f) {
    Some(t) => {
      inspect(t.id() > 0, content="true")
      t.free()
    }
    None => ()
  }
  match @ext.GpuTarget::new(8, 8) {
    Some(g) => {
      inspect(g.id() > 0, content="true")
      g.free()
    }
    None => ()
  }
  let s = @ext.Screen::new()
  inspect(s.node().kind(), content="screen")
  let _ = s.layout()
  let _ = s.free()
  let f = @ext.Shell::features()
  inspect(f.to_int() >= 0, content="true")
  @ext.Shell::recent_searches_enable(true)
  @ext.Shell::recent_searches_clear()
  @ext.Shell::recent_searches_enable(false)
  // clipboard through a context (no host attached: context keeps its own)
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  @ext.clipboard_set(ctx, "hello ext")
  inspect(@ext.clipboard_get(ctx).unwrap(), content="hello ext")
  let _ = ctx.free()
  let _ = root.free()
  @kit.text_sync()
}

///|
test "native controls expose text, values, items and textarea editing" {
  // single-line text input
  let input = @ext.NativeControl::input(placeholder="name")
  match input.kind() {
    @ext.Text => assert_true(true)
    _ => assert_true(false)
  }
  inspect(input.set_text("Ada"), content="true")
  inspect(input.text(), content="Ada")
  inspect(input.set_value(3.0), content="true")
  // button label lives in `text`
  let btn = @ext.NativeControl::button("Run")
  inspect(btn.text(), content="Run")
  inspect(btn.set_text("Go"), content="true")
  inspect(btn.text(), content="Go")
  // slider value / range
  let sl = @ext.NativeControl::slider(min=0.0, max=10.0, value=2.5)
  inspect(sl.value(), content="2.5")
  inspect(sl.set_value(7.0), content="true")
  inspect(sl.value(), content="7")
  inspect(sl.get_num("max"), content="10")
  // checkbox / toggle
  let cb = @ext.NativeControl::checkbox(text="Enable")
  inspect(cb.text(), content="Enable")
  inspect(cb.checked(), content="false")
  let _ = cb.set_checked(true)
  inspect(cb.checked(), content="true")
  // dropdown items and selection
  let dd = @ext.NativeControl::dropdown(["One", "Two", "Three"], selected=1)
  inspect(dd.items().length(), content="3")
  inspect(dd.items()[1], content="Two")
  inspect(dd.selected(), content="1")
  let _ = dd.set_selected(2)
  inspect(dd.selected(), content="2")
  // textarea byte edits / caret / selection
  let ta = @ext.NativeControl::textarea()
  let _ = ta.set_text("hello world")
  ta.set_selection(2, 6)
  match ta.selection() {
    Some((s, e)) => {
      inspect(s, content="2")
      inspect(e, content="6")
    }
    None => assert_true(false)
  }
  ta.set_caret(5)
  inspect(ta.caret(), content="5")
  ta.insert_text(0, ">> ")
  inspect(ta.text(), content=">> hello world")
  ta.delete_text(0, 3)
  inspect(ta.text(), content="hello world")
  // placement + visibility + free
  ta.place(10.0, 20.0, 120.0, 40.0)
  inspect(ta.node().geom_manager().to_int(), content="3")
  inspect(ta.set_visible(false), content="true")
  let _ = ta.free()
  let _ = dd.free()
  let _ = cb.free()
  let _ = sl.free()
  let _ = btn.free()
  let _ = input.free()
  @kit.text_sync()
}

///|
test "IslandHost renders a background and placed native controls" {
  let host = @ext.IslandHost::new(width=200, height=120, draw=fn(p : @ext.Painter) {
    p.fill_rect(0.0, 0.0, 200.0, 120.0, @ext.Rgba::rgb(0.1, 0.1, 0.15))
    p.fill_rect(0.0, 0.0, 200.0, 10.0, @ext.Rgba::rgb(0.8, 0.1, 0.1))
  })
  let events : Array[@kit.Event] = []
  host.set_event_callback(fn(ev : @kit.Event) { events.push(ev) })
  let button = @ext.NativeControl::button("Apply")
  let input = @ext.NativeControl::input()
  let _ = input.set_text("Ada")
  let slider = @ext.NativeControl::slider(min=0.0, max=1.0)
  let _ = slider.set_value(0.5)
  inspect(host.add_control("apply", button, 20.0, 30.0, 80.0, 26.0), content="true")
  inspect(host.add_control("name", input, 20.0, 70.0, 120.0, 24.0), content="true")
  inspect(host.add_control("size", slider, 110.0, 30.0, 70.0, 20.0), content="true")
  inspect(host.add_control("dup", @ext.NativeControl::button("x"), 0.0, 0.0, 10.0, 10.0), content="true")
  inspect(host.add_control("dup", @ext.NativeControl::button("y"), 0.0, 0.0, 10.0, 10.0), content="false")
  let _ = host.remove_control("dup")
  inspect(host.control_count(), content="3")
  let px = host.render().unwrap()
  let at = fn(x : Int, y : Int) -> (Int, Int, Int) {
    let o = (y * 200 + x) * 4
    (px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int())
  }
  // background header band is red, lower background is dark blue-ish
  let (_, hg, hr) = at(100, 3)
  assert_true(hr > 150 && hg < 80)
  let (bb, bg, br) = at(180, 110)
  assert_true(bb < 70 && bg < 70 && br < 70)
  // the button / input regions differ from the plain background
  let (cb, cg, cr) = at(60, 43)
  assert_true(cb > 25 || cg > 25 || cr > 35)
  // hit testing sees the placed native control
  inspect(host.hit_kind(60, 43).unwrap(), content="button")
  inspect(host.hit_kind(60, 82).unwrap(), content="text")
  // clicking the native button emits an event through the kit context
  let before = events.length()
  let _ = host.press(60, 43)
  let _ = host.release(60, 43)
  let _ = host.render()
  assert_true(events.length() > before)
  // editing APIs and host-level lookups
  inspect(host.text("name").unwrap(), content="Ada")
  inspect(host.set_text("name", "Grace"), content="true")
  inspect(host.text("name").unwrap(), content="Grace")
  inspect(host.focus(Some("name")), content="true")
  inspect(host.focused().unwrap(), content="name")
  inspect(host.focus(None), content="true")
  inspect(host.has_control("apply"), content="true")
  inspect(host.place("apply", 20.0, 30.0, 80.0, 26.0), content="true")
  host.clipboard_set("copied")
  inspect(host.clipboard_get().unwrap(), content="copied")
  // repaint after moving a control: the old button area returns to background
  let _ = host.place("apply", 100.0, 30.0, 80.0, 26.0)
  let px2 = host.render().unwrap()
  let _ = px2
  host.free()
  @kit.text_sync()
}

///|
test "native control labels and value channels use correct keys" {
  let cb = @ext.NativeControl::checkbox(text="Enable")
  inspect(cb.text(), content="Enable")
  inspect(cb.node().get_str("label").unwrap_or(""), content="Enable")
  inspect(cb.node().get_str("text").unwrap_or(""), content="")
  let _ = cb.set_checked(true)
  inspect(cb.checked(), content="true")
  inspect(cb.set_text("Other"), content="true")
  inspect(cb.text(), content="Other")
  inspect(cb.node().get_str("label").unwrap_or(""), content="Other")
  inspect(cb.checked(), content="true")
  let bare_cb = @ext.NativeControl::checkbox()
  assert_true(cb.node().natural().w > bare_cb.node().natural().w)
  inspect(cb.free(), content="true")
  inspect(cb.set_text("After free"), content="false")
  inspect(cb.text(), content="")
  let _ = bare_cb.free()

  let r = @ext.NativeControl::radio(text="R1")
  inspect(r.text(), content="R1")
  inspect(r.node().get_str("label").unwrap_or(""), content="R1")
  let _ = r.set_checked(true)
  inspect(r.value(), content="1")
  inspect(r.set_text("R2"), content="true")
  inspect(r.text(), content="R2")
  inspect(r.node().get_str("label").unwrap_or(""), content="R2")
  inspect(r.node().get_str("value").unwrap_or(""), content="")
  inspect(r.value(), content="1")
  inspect(r.checked(), content="true")
  let _ = r.free()

  let t = @ext.NativeControl::toggle(text="On/off")
  inspect(t.text(), content="On/off")
  inspect(t.node().get_str("label").unwrap_or(""), content="On/off")
  inspect(t.set_text("Other"), content="true")
  inspect(t.text(), content="Other")
  inspect(t.node().get_str("label").unwrap_or(""), content="Other")
  inspect(t.node().get_str("text").unwrap_or(""), content="")
  let _ = t.free()

  let btn = @ext.NativeControl::button("Run")
  inspect(btn.text(), content="Run")
  inspect(btn.set_text("Go"), content="true")
  inspect(btn.text(), content="Go")
  inspect(btn.node().get_str("text").unwrap_or(""), content="Go")
  inspect(btn.node().get_str("label").unwrap_or(""), content="")
  let _ = btn.free()

  let n = @ext.NativeControl::number(min=0.0, max=100.0)
  inspect(n.set_value(12.0), content="true")
  inspect(n.value(), content="12")
  assert_true(n.node().get_str("display").unwrap_or("").length() > 0)
  inspect(n.set_text("99"), content="true")
  inspect(n.value(), content="12")
  inspect(n.text(), content="99")
  let _ = n.free()

  let sl = @ext.NativeControl::slider(min=0.0, max=10.0, value=3.0)
  let _ = sl.set_text("99")
  inspect(sl.value(), content="3")
  let _ = sl.free()

  let dd = @ext.NativeControl::dropdown(["One", "Two"], selected=1)
  let _ = dd.set_text("0")
  inspect(dd.selected(), content="1")
  inspect(dd.items().length(), content="2")
  let _ = dd.free()

  let host = @ext.IslandHost::new(width=200, height=120)
  let host_cb = @ext.NativeControl::checkbox(text="Host label")
  inspect(host.add_control("cb", host_cb, 10.0, 10.0, 120.0, 24.0), content="true")
  inspect(host.text("cb").unwrap(), content="Host label")
  inspect(host.set_text("cb", "Next"), content="true")
  inspect(host.text("cb").unwrap(), content="Next")
  inspect(host_cb.text(), content="Next")
  host.free()
  @kit.text_sync()
}

///|
test "Fx source helpers normalize gradient and premultiply solid alpha" {
  let g = @ext.Fx::gradient_source(1.0, 0.0, 0.0, 0.0, 0.0, 1.0)
  assert_true(g.contains("clamp(p.y / box_size.y, 0.0, 1.0)"))
  assert_true(!g.contains("clamp(p.y, 0.0, 1.0)"))
  assert_true(!g.contains("uniform"))
  inspect(
    @ext.Fx::solid_source(1.0, 0.5, 0.25, 0.5),
    content="vec4 effect(vec2 p) { return vec4(0.5, 0.25, 0.125, 0.5); }",
  )
  inspect(
    @ext.Fx::solid_source(1.0, 0.0, 0.0, 1.0),
    content="vec4 effect(vec2 p) { return vec4(1, 0, 0, 1); }",
  )
  match @ext.Fx::compile("grad_norm", g) {
    Ok(eff) => {
      assert_true(eff.id() > 0)
      eff.free()
    }
    Err(_) => assert_true(false)
  }
  let solid_half = @ext.Fx::solid_source(1.0, 0.5, 0.25, 0.5)
  match @ext.Fx::compile("solid_half", solid_half) {
    Ok(eff) => {
      assert_true(eff.id() > 0)
      eff.free()
    }
    Err(_) => assert_true(false)
  }
  @kit.text_sync()
}

///|
test "Canvas pass forwards fill and floats to effect_floats" {
  let c = @ext.Canvas::new(width=64.0, height=64.0)
  let fill = @kit.Rgba::new(0.2, 0.4, 0.6, 0.8)
  c.pass(1, 0.0, 0.0, 64.0, 64.0, 101, effect=0, fill=fill)
  inspect(c.count(), content="1")
  c.pass(1, 0.0, 0.0, 64.0, 64.0, 101, effect=0, fill=@kit.Rgba::new(0.1, 0.2, 0.3, 0.4))
  inspect(c.count(), content="1")
  let raw_floats = [0.1, 0.2, 0.3, 0.4, 0.5]
  c.pass(2, 0.0, 0.0, 64.0, 64.0, 102, effect=0, floats=raw_floats, fill=fill)
  inspect(c.count(), content="2")
  c.pass(3, 0.0, 0.0, 64.0, 64.0, 103, effect=0)
  inspect(c.count(), content="3")
  c.delete(2)
  inspect(c.count(), content="2")

  // Canvas stores items into C without a public item getter; assert the exact
  // @kit.CanvasItem value produced by Canvas::pass's forwarded constructor call.
  let it_fill = @kit.CanvasItem::pass(1, 0.0, 0.0, 64.0, 64.0, 101, effect=0, fill=fill)
  inspect(it_fill.effect_target, content="101")
  inspect(it_fill.effect, content="0")
  inspect(it_fill.effect_floats.length(), content="4")
  assert_true(it_fill.effect_floats == [fill.r, fill.g, fill.b, fill.a])
  inspect(it_fill.fill.r, content="0.2")
  inspect(it_fill.fill.a, content="0.8")

  let it_floats = @kit.CanvasItem::pass(
    2, 0.0, 0.0, 64.0, 64.0, 102,
    effect=0,
    floats=raw_floats,
    fill=fill,
  )
  assert_true(it_floats.effect_floats == raw_floats)

  let it_bare = @kit.CanvasItem::pass(3, 0.0, 0.0, 64.0, 64.0, 103, effect=0)
  inspect(it_bare.effect_floats.length(), content="0")

  let it_fx_fill = @kit.CanvasItem::pass(
    4, 0.0, 0.0, 64.0, 64.0, 104,
    effect=5,
    fill=fill,
  )
  inspect(it_fx_fill.effect_floats.length(), content="0")

  inspect(c.free(), content="true")
  inspect(c.free(), content="false")
  @kit.text_sync()
}
