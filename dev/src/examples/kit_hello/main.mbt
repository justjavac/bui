// kit_hello: minimal @kit scene ported from the C API kit hello example:
// a frame with a slider and a button, pack geometry, a host printing events,
// and a deterministic headless render saved as PPM (`--out <path>`).
//
// Always renders headlessly to a PPM file. `--events` also injects one synthetic
// button click and re-renders.
// Run:  moon run dev/src/examples/kit_hello --target native -- --out kit_hello.ppm

///|
fn build_hello() -> (@kit.Node, @kit.Node, @kit.Node) {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  slider.geom_set_manager(@kit.GeomManager::Pack)
  slider.geom_set("fill", 1.0)
  slider.geom_set("expand", 1.0)
  let _ = slider.set_num("value", 0.35)
  let button = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let _ = button.set_str("text", "Apply")
  button.geom_set_manager(@kit.GeomManager::Pack)
  button.geom_set("pady0", 4.0)
  let _ = root.add(slider)
  let _ = root.add(button)
  (root, slider, button)
}

///|
fn main {
  let (root, _slider, _button) = build_hello()
  let ctx = @kit.Context::new(root)
  let events : Array[String] = []
  ctx.set_host(
    Some(
      @kit.Host::new(emit=fn(ev) {
        let kind = match ev.kind {
          @kit.EventKind::Change => "change"
          @kit.EventKind::Click => "click"
          @kit.EventKind::Key => "key"
          @kit.EventKind::Call => "call"
          other => other.to_int().to_string()
        }
        events.push(kind)
        println("event: " + kind)
      }),
    ),
  )
  let raster = @kit.Raster::new(320, 120).unwrap()
  let regions = ctx.render(raster, 320, 120, full=true)
  // one synthetic click on the button for the event path
  if @support.has_flag("--events") {
    let _ = ctx.press(160, 100, @kit.MOD_BUTTON1)
    let _ = ctx.release(160, 100, @kit.MOD_BUTTON1)
    let _ = ctx.render(raster, 320, 120)
  }
  let path = @support.save_ppm(raster, "kit_hello.ppm")
  println(
    "kit_hello: version=" +
    @kit.version_string() +
    " theme=" +
    @kit.theme_name().unwrap_or("?") +
    " regions=" +
    regions.to_string() +
    " events=" +
    events.length().to_string() +
    " out=" +
    path,
  )
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
}
