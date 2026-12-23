// Tests for specialised.mbt (C: BK_ramp_*, BK_curve_*, BK_histogram_set,
// BK_gridview_set_colors, BK_draw_widget + BKWidgetDraw) and filebrowser.mbt.

///|
test "colour ramp stops round-trip and evaluate" {
  let ramp = @kit.Node::new(@kit.NodeKind::Ramp).unwrap()
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  let blue = @kit.Rgba::rgb(0.0, 0.0, 1.0)
  @kit.ramp_set(ramp, [(0.0, red), (1.0, blue)])
  inspect(@kit.ramp_count(ramp), content="2")
  let (p0, c0) = @kit.ramp_get(ramp, 0).unwrap()
  inspect(p0, content="0")
  inspect(c0.r > 0.99 && c0.b < 0.01, content="true")
  let (p1, c1) = @kit.ramp_get(ramp, 1).unwrap()
  inspect(p1, content="1")
  inspect(c1.b > 0.99 && c1.r < 0.01, content="true")
  inspect(@kit.ramp_get(ramp, 2) is None, content="true")
  inspect(@kit.ramp_active(ramp), content="0")
  let mid = @kit.ramp_evaluate(ramp, 0.5)
  inspect(mid.r > 0.2 && mid.b > 0.2 && mid.r < 0.8 && mid.b < 0.8, content="true")
  let start = @kit.ramp_evaluate(ramp, 0.0)
  inspect(start.r > 0.95 && start.b < 0.05, content="true")
  let green = @kit.Rgba::rgb(0.0, 1.0, 0.0)
  @kit.ramp_set_active_color(ramp, green)
  let (_, c0b) = @kit.ramp_get(ramp, 0).unwrap()
  inspect(c0b.g > 0.99, content="true")
  let _ = ramp.free()
  @bui.text_sync()
}

///|
test "curve points round-trip and evaluate" {
  let curve = @kit.Node::new(@kit.NodeKind::Curve).unwrap()
  @kit.curve_set(curve, 0, [(0.0, 0.0), (0.5, 0.75), (1.0, 1.0)])
  inspect(@kit.curve_count(curve, 0), content="3")
  let (x0, y0) = @kit.curve_get(curve, 0, 0).unwrap()
  inspect(x0, content="0")
  inspect(y0, content="0")
  let (x1, y1) = @kit.curve_get(curve, 0, 1).unwrap()
  inspect(x1, content="0.5")
  inspect(y1, content="0.75")
  inspect(@kit.curve_get(curve, 0, 3) is None, content="true")
  let e0 = @kit.curve_evaluate(curve, 0, 0.0)
  let e1 = @kit.curve_evaluate(curve, 0, 1.0)
  inspect(e0 < 0.01, content="true")
  inspect(e1 > 0.99, content="true")
  let mid = @kit.curve_evaluate(curve, 0, 0.5)
  inspect(mid > 0.6 && mid < 0.9, content="true")
  // channels are independent: clearing one leaves the other intact
  @kit.curve_set(curve, 1, [])
  inspect(@kit.curve_count(curve, 1), content="0")
  inspect(@kit.curve_count(curve, 0), content="3")
  let _ = curve.free()
  @bui.text_sync()
}

///|
test "histogram and gridview accept their data" {
  let hist = @kit.Node::new(@kit.NodeKind::Histogram).unwrap()
  let bins : FixedArray[Float] = [0.1, 0.4, 0.8, 0.2, 0.6, 0.3]
  @kit.histogram_set(hist, bins, 3)
  @kit.histogram_set(hist, FixedArray::make(0, 0.0), 1)
  let grid = @kit.Node::new(@kit.NodeKind::Gridview).unwrap()
  @kit.gridview_set_colors(grid, [
    @kit.Rgba::rgb(1.0, 0.0, 0.0),
    @kit.Rgba::new(0.0, 0.0, 0.0, 0.0),
  ])
  @kit.gridview_set_colors(grid, [])
  let a = @kit.Node::new(@kit.NodeKind::Number).unwrap()
  let b = @kit.Node::new(@kit.NodeKind::Number).unwrap()
  @kit.link_fields([a, b])
  @kit.link_fields([])
  let _ = hist.free()
  let _ = grid.free()
  let _ = a.free()
  let _ = b.free()
  @bui.text_sync()
}

///|
test "draw_widget paints a kit label into a raster" {
  let r = @kit.Raster::new(160, 40).unwrap()
  r.fill_rect(0.0, 0.0, 160.0, 40.0, @kit.Rgba::rgb(0.0, 0.0, 0.0))
  let w = @kit.WidgetDraw::new(
    @bui.BK_WIDGET_LABEL,
    @kit.RectF::new(4.0, 4.0, 150.0, 30.0),
  ).with_text("Hello").with_color(@kit.Rgba::rgb(1.0, 1.0, 1.0))
  r.draw_widget(w)
  let px = r.pixels().unwrap()
  let mut lit = 0
  for i = 0; i < px.length(); i = i + 1 {
    if px[i] != b'\x00' {
      lit = lit + 1
    }
  }
  inspect(lit > 20, content="true")
  // the raw escape hatch accepts a @bui.WidgetDraw box as well
  let raw = @bui.WidgetDraw::new()
  raw.set_kind(@bui.BK_WIDGET_LABEL)
  raw.set_rect(0, 4.0)
  raw.set_rect(1, 4.0)
  raw.set_rect(2, 100.0)
  raw.set_rect(3, 24.0)
  raw.set_color(0, 1.0)
  raw.set_color(1, 1.0)
  raw.set_color(2, 1.0)
  raw.set_color(3, 1.0)
  raw.set_text("Raw")
  r.draw_widget_raw(raw)
  let _ = r.free()
  @bui.text_sync()
}

///|
test "file dialog mode mapping" {
  inspect(@kit.FileDialogMode::Open.to_int(), content="0")
  inspect(@kit.FileDialogMode::Save.to_int(), content="1")
  inspect(@kit.FileDialogMode::Directory.to_int(), content="2")
  match @kit.FileDialogMode::from_int(99) {
    @kit.FileDialogMode::Open => inspect("open", content="open")
    _ => inspect("other", content="open")
  }
  // (the modal dialog itself needs a display; it is exercised only by the
  // manual window checklist, never in headless CI)
}
