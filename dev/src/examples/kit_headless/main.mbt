// kit_headless: immediate drawing on an offscreen Raster (rect, rounded rect,
// circle, line, polygon, gradient, shadow, text, widget), no Context/Window.
//
// Run:  moon run dev/src/examples/kit_headless --target native -- --out kit_headless.ppm

///|
fn main {
  let w = 400
  let h = 300
  let r = @kit.Raster::new(w, h).unwrap()
  let white = @kit.Rgba::rgb(0.95, 0.95, 0.95)
  let red = @kit.Rgba::rgb(0.9, 0.2, 0.2)
  let green = @kit.Rgba::rgb(0.2, 0.75, 0.3)
  let blue = @kit.Rgba::rgb(0.2, 0.4, 0.9)
  // background
  r.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), @kit.Rgba::rgb(0.11, 0.11, 0.11))
  // rectangle
  r.fill_rect(10.0, 10.0, 80.0, 50.0, red)
  // rounded rectangle with an outline
  r.round_rect(110.0, 10.0, 90.0, 50.0, 10.0, green)
  r.frame_rect(110.0, 10.0, 90.0, 50.0, 2.0, white)
  // circle and ring
  r.circle(250.0, 40.0, 25.0, 0.0, blue)
  r.circle(310.0, 40.0, 20.0, 3.0, white)
  // lines and polygon
  r.line(10.0, 90.0, 150.0, 140.0, 3.0, white)
  r.polygon([(170.0, 140.0), (210.0, 90.0), (250.0, 140.0)], green)
  // gradient
  r.gradient(270.0, 90.0, 110.0, 50.0, red, green, blue, white)
  // soft shadow around a rounded box
  r.shadow(30.0, 180.0, 100.0, 60.0, 8.0, 12.0, 0.6)
  r.round_rect(30.0, 180.0, 100.0, 60.0, 8.0, @kit.Rgba::rgb(0.25, 0.25, 0.25))
  // text
  let _ = r.text("Hello, BUI", 160.0, 215.0, 20.0, white)
  // an immediate kit widget
  let label = @kit.WidgetDraw::new(
    @kit.WIDGET_LABEL,
    @kit.RectF::new(160.0, 235.0, 140.0, 28.0),
  ).with_text("Widget").with_color(white)
  r.draw_widget(label)
  // count lit pixels as a self check
  let px = r.pixels().unwrap()
  let mut lit = 0
  for i = 0; i < px.length(); i = i + 1 {
    if px[i] != b'\x00' {
      lit = lit + 1
    }
  }
  let path = @support.save_ppm(r, "kit_headless.ppm")
  println("kit_headless: " + w.to_string() + "x" + h.to_string() + " lit_bytes=" + lit.to_string() + " out=" + path)
  let _ = r.free()
  @kit.text_sync()
}

