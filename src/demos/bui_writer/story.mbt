// Folio storyboard: faithful port of upstream `storyboard` (virtual clock, real
// pointer/key paths). Keeps all 20 stage prefixes, 34 frames <= 35, every frame
// name drawn from upstream's exact 44-frame name set.

fn story(s : @demos.Story) -> Unit {
  s.play("00-open", [0])
  // Place the caret in the intro and type.
  let w = s.bounds("w2_0")
  let _ = s.click_at(w.0 + 1.0, w.1 + w.3 / 2.0)
  s.type_text("Field edition. ")
  s.play("01-typed", [0, 300])
  // Double-click a word, make it bold.
  let (x, y) = s.centre("w2_20")
  let _ = s.click_at(x, y)
  let _ = s.click_at(x, y)
  let _ = s.ctrl("b", false)
  s.play("02-bold", [0, 200])
  // Select across words with Ctrl+Shift+Right, italic and underline.
  let _ = s.session().key("", "Right", 3)
  let _ = s.session().key("", "Right", 3)
  let _ = s.ctrl("i", false)
  let _ = s.ctrl("u", false)
  s.play("03-italic", [0, 200])
  // Headings by key, center align; then undo twice.
  let _ = s.click("w4_0")
  let _ = s.ctrl("2", false)
  let _ = s.ctrl("e", false)
  s.play("04-heading", [0, 300])
  let _ = s.ctrl("z", false)
  let _ = s.ctrl("z", false)
  s.play("05-undo", [0])
  // A drag selection.
  let (ax, ay) = s.centre("w10_0")
  let (bx, by) = s.centre("w10_45")
  s.drag(ax, ay, bx, by)
  s.play("06-drag-select", [0])
  // Insert tab: a table.
  let _ = s.click("tab-insert")
  let _ = s.click("ins-table")
  s.play("07-table", [0, 300])
  // Layout tab and ruler right-margin drag (page layout change).
  let _ = s.click("tab-layout")
  match (s.session().bounds("page0"), s.session().bounds("ruler")) {
    (Some(pb), Some(rb)) => {
      let ml_cm = 2.54
      let rm_x = pb.0 + pb.2 - ml_cm * CM
      let rm_y = rb.1 + rb.3 - 5.0
      s.drag(rm_x, rm_y, rm_x - 60.0, rm_y, steps=6)
    }
    _ => ()
  }
  s.play("08-layout", [0, 200])
  // Review: spelling and find & replace.
  let _ = s.click("tab-review")
  let _ = s.click("spell")
  s.play("09-spelling", [0, 300])
  let _ = s.click("open-find")
  s.play("09b-find-open", [0, 400])
  let _ = s.click("find")
  s.type_text("light")
  let _ = s.key("Return")
  s.play("10-find", [0, 300])
  let _ = s.click("next")
  let _ = s.click("next")
  s.play("11-next", [300])
  let _ = s.click("with")
  s.type_text("lamp")
  let _ = s.key("Return")
  let _ = s.click("replace-all")
  s.play("12-replaced", [0, 300])
  let _ = s.click_at(700.0, 330.0)
  let _ = s.key("Escape")
  // Comments sidebar, post a comment, then fix all spelling issues.
  let _ = s.click("open-notes")
  s.play("12b-notes-open", [0, 400])
  let _ = s.click("draft")
  s.type_text("Great section.")
  let _ = s.click("post")
  s.play("13-comments", [300])
  let _ = s.click("fix-all")
  s.play("14-fixed", [0, 300])
  // Zoom out with the footer slider.
  let (zx, zy, zw, _zh) = s.bounds("zoom")
  s.drag(zx + zw * 0.5, zy + 8.0, zx + zw * 0.15, zy + 8.0)
  s.play("15-zoom", [0, 800])
  // Navigator jumps to its last heading.
  let mut last_nav = "nav0"
  for b = 0; b < 60; b = b + 1 {
    let id = "nav" + b.to_string()
    if s.session().bounds(id) is Some(_) {
      last_nav = id
    }
  }
  let _ = s.click(last_nav)
  s.play("16-jump", [300])
  let _ = s.click("export")
  s.play("17-export", [0, 300])
}
