// kit_custom: a "custom" node with event/frame/draw handlers, driven by a
// synthetic input sequence (press, release, motion), rendered headless.
//
// Run:  moon run dev/src/examples/kit_custom --target native -- --out kit_custom.ppm

///|
fn main {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let custom = @kit.Node::new(@kit.NodeKind::Custom).unwrap()
  custom.geom_set_manager(@kit.GeomManager::Pack)
  custom.geom_set("fill", 1.0)
  custom.geom_set("expand", 1.0)
  let _ = root.add(custom)
  let state : Ref[Int] = Ref(0) // 0 idle, 1 pressed, 2 hover
  let clicks : Ref[Int] = Ref(0)
  let hover : Ref[Bool] = Ref(false)
  let frames : Ref[Int] = Ref(0)
  let log : Array[String] = []
  let cls = @kit.CustomClass::new(
    natural=@kit.Size::new(160, 80),
    event=fn(ev) {
      match ev.kind {
        @kit.CustomEventKind::Press => {
          state.val = 1
          clicks.val = clicks.val + 1
          log.push("press:" + ev.x.to_string() + "," + ev.y.to_string())
          true
        }
        @kit.CustomEventKind::Release => {
          state.val = 2
          log.push("release")
          true
        }
        @kit.CustomEventKind::Motion => {
          hover.val = true
          if state.val == 0 {
            state.val = 2
          }
          log.push("motion:" + ev.x.to_string())
          true
        }
        @kit.CustomEventKind::Leave => {
          hover.val = false
          state.val = 0
          log.push("leave")
          true
        }
        @kit.CustomEventKind::Key => {
          log.push("key:" + ev.text)
          true
        }
        other => {
          log.push("other:" + other.to_int().to_string())
          false
        }
      }
    },
    frame=fn() { frames.val = frames.val + 1 },
    draw=fn(raster, rect) {
      let base = match state.val {
        1 => @kit.Rgba::rgb(0.9, 0.4, 0.2)
        2 => @kit.Rgba::rgb(0.2, 0.75, 0.4)
        _ => @kit.Rgba::rgb(0.25, 0.45, 0.85)
      }
      raster.fill_rect(0.0, 0.0, rect.w.to_double(), rect.h.to_double(), base)
      raster.round_rect(8.0, 8.0, rect.w.to_double() - 16.0, rect.h.to_double() - 16.0, 8.0, @kit.Rgba::rgb(1.0, 1.0, 1.0))
      raster.fill_rect(16.0, 16.0, rect.w.to_double() - 32.0, rect.h.to_double() - 32.0, base)
    },
  )
  if !cls.attach(custom) {
    println("kit_custom: attach failed")
    return
  }
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(240, 140).unwrap()
  let _ = ctx.render(raster, 240, 140, full=true)
  // synthetic interaction: motion over the node, press, release, key, leave
  let _ = ctx.motion(120, 70, 0)
  let _ = ctx.press(120, 70, @kit.MOD_BUTTON1)
  let _ = ctx.render(raster, 240, 140)
  let _ = ctx.release(120, 70, @kit.MOD_BUTTON1)
  let _ = ctx.key("a", "a", 0)
  let _ = ctx.motion(400, 140, 0)
  let _ = ctx.render(raster, 240, 140)
  @kit.custom_request_frame(custom, 0)
  let _ = ctx.render(raster, 240, 140)
  let path = @support.save_ppm(raster, "kit_custom.ppm")
  let mut joined = ""
  for i = 0; i < log.length(); i = i + 1 {
    if i > 0 {
      joined = joined + "|"
    }
    joined = joined + log[i]
  }
  println(
    "kit_custom: clicks=" +
    clicks.val.to_string() +
    " frames=" +
    frames.val.to_string() +
    " log=" +
    joined +
    " out=" +
    path,
  )
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
}
