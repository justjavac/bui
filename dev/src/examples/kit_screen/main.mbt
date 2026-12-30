// kit_screen: a "screen" with two "area"s, split/dock/layout save-restore and
// BK_EV_AREA handling, rendered headless.
//
// Run:  moon run dev/src/examples/kit_screen --target native -- --out kit_screen.ppm

///|
fn area_node(editor : String) -> @kit.Node {
  let area = @kit.new_area_node(editor).unwrap()
  area.geom_set_manager(@kit.GeomManager::Pack)
  area.geom_set("fill", 1.0)
  area.geom_set("expand", 1.0)
  area
}

///|
fn main {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let screen = @kit.Node::new(@kit.NodeKind::Screen).unwrap()
  screen.geom_set_manager(@kit.GeomManager::Pack)
  screen.geom_set("fill", 1.0)
  screen.geom_set("expand", 1.0)
  let _ = root.add(screen)
  let left = area_node("3dview")
  let _ = screen.add(left)
  let ctx = @kit.Context::new(root)
  let events : Array[String] = []
  ctx.set_host(
    Some(
      @kit.Host::new(emit=fn(ev) {
        match ev.kind {
          @kit.EventKind::Area =>
            events.push(
              "area:" + ev.a.to_int().to_string() + ":" + ev.b.to_int().to_string(),
            )
          _ => ()
        }
      }),
    ),
  )
  let raster = @kit.Raster::new(480, 300).unwrap()
  let _ = ctx.render(raster, 480, 300, full=true)
  // split horizontally: a new area becomes the second child
  let right = match @kit.area_split(left, @kit.ScreenAxis::Horizontal, factor=0.5) {
    Some(a) => a
    None => area_node("outliner")
  }
  let _ = ctx.render(raster, 480, 300)
  let after_split = screen.child_count()
  let layout = @kit.screen_layout(screen).unwrap_or("")
  // dock the right area to the bottom of the left one, then back to the side
  let docked = @kit.area_dock(right, left, @kit.Dock::Bottom, factor=0.4)
  let _ = ctx.render(raster, 480, 300)
  let restored = @kit.set_screen_layout(screen, layout)
  let _ = ctx.render(raster, 480, 300)
  let after_restore = screen.child_count()
  let closed = @kit.area_close(right)
  let _ = ctx.render(raster, 480, 300)
  let path = @support.save_ppm(raster, "kit_screen.ppm")
  let mut log = ""
  for i = 0; i < events.length(); i = i + 1 {
    if i > 0 {
      log = log + "|"
    }
    log = log + events[i]
  }
  println(
    "kit_screen: split=" +
    after_split.to_string() +
    " docked=" +
    docked.to_string() +
    " restored=" +
    restored.to_string() +
    " areas=" +
    after_restore.to_string() +
    " closed=" +
    closed.to_string() +
    " layout_len=" +
    layout.length().to_string() +
    " events=" +
    log +
    " out=" +
    path,
  )
  let _ = ctx.free()
  let _ = screen.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
}
