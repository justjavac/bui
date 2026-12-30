// Port of upstream `storyboard` driving the real session input path on the virtual clock.

fn goto_name(s : @demos.Story, to : String) -> Unit {
  let _ = s.click("name")
  s.tick(100)
  // Ctrl+A inside the focused native text field.
  let _ = s.session().key("a", "a", 2)
  s.type_text(to)
  let _ = s.key("Return")
  s.tick(400)
}

fn story(s : @demos.Story) -> Unit {
  s.play("00-open", [0, 300])
  let _ = s.hover_at(5.0, 5.0)
  // B15: a number, then a formula
  let _ = s.click("c14_1")
  s.type_text("1234.5")
  s.play("01-typing", [0])
  let _ = s.key("Return")
  s.type_text("=B15*2+SUM(B3:B8)")
  s.play("02-formula-typed", [0])
  let _ = s.key("Return")
  s.play("03-formula-done", [0])
  // select B3:G8 by dragging
  let (x0, y0) = s.centre("c2_1")
  let (x1, y1) = s.centre("c7_6")
  s.drag(x0, y0, x1, y1)
  s.play("04-drag-select", [0])
  let _ = s.click("bold")
  s.play("05-bold", [0])
  // the Name box goes anywhere: copy the totals H3:H5, paste them at J3
  s.tick(400)
  goto_name(s, "H3:H5")
  let _ = s.session().key("c", "c", 2)
  goto_name(s, "J3")
  let _ = s.session().key("v", "v", 2)
  s.play("06-paste", [0, 200])
  // a series: 10, 20 then the fill handle down four rows
  goto_name(s, "A16")
  s.type_text("10")
  let _ = s.key("Return")
  s.type_text("20")
  let _ = s.key("Return")
  goto_name(s, "A16:A17")
  s.play("07-before-fill", [0])
  let (hx, hy) = s.centre("fill")
  let (tx, ty) = s.centre("c20_0")
  s.drag(hx, hy, tx, ty)
  s.play("08-filled", [0, 300])
  // widen column C by its header's edge
  let (bx, by, bw, bh) = s.bounds("grip2")
  let gx = bx + bw / 2.0
  let gy = by + bh / 2.0
  s.drag(gx, gy, gx + 70.0, gy)
  s.play("09-resized", [0])
  // errors
  s.tick(400)
  let _ = s.click("c23_1")
  s.type_text("=1/0")
  let _ = s.key("Return")
  s.type_text("=B25")
  let _ = s.key("Return")
  s.type_text("=NOPE(2)")
  let _ = s.key("Return")
  s.play("10-errors", [0])
  // the chart of a sales range, then another sheet
  let _ = s.click("tab1")
  s.play("11-sales", [0])
  let (sx0, sy0) = s.centre("c1_0")
  let (sx1, sy1) = s.centre("c6_4")
  s.drag(sx0, sy0, sx1, sy1)
  let _ = s.click("tochart")
  s.play("12-chart", [0])
  let _ = s.click("tab2")
  s.play("13-summary", [0])
  let _ = s.session().key("z", "z", 2)
  s.play("14-undo", [0])
  let _ = s.click("addsheet")
  s.play("15-new-sheet", [0, 400])
}
