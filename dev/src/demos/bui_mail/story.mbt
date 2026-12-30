// Storyboard: faithful port of upstream bui_mail storyboard over the virtual clock.
// 34 frames, keeping all 20 distinct upstream stage prefixes (including 07-typing and 07-search).

fn story(s : @demos.Story) -> Unit {
  s.play("00-open", [0, 300])
  let _ = s.hover("list")
  let _ = s.key("j")
  let _ = s.key("j")
  s.play("01-jk", [0, 200])

  // Shift+click on row m6 (away from checkbox/star) via real Shift down/up events.
  let _ = s.session().key("", "Shift", 1)
  let b = s.bounds("m6")
  let _ = s.session().click(b.0 + 200.0, b.1 + 10.0)
  let _ = s.session().key_up("", "Shift", 1)
  s.play("02-shift-select", [200])

  let _ = s.key("s")
  s.play("03-star", [200])
  let _ = s.key("e")
  s.play("04-archive", [200])
  let _ = s.ctrl("z", false)
  s.play("05-undo", [0, 200])

  let from = s.centre("m7")
  let to = s.centre("f-trash")
  s.drag(from.0 + 60.0, from.1, to.0, to.1)
  s.play("06-drag-to-trash", [200])

  let _ = s.click("search")
  s.type_text("cont")
  s.play("07-typing", [200])
  s.type_text("ract")
  s.play("07-search", [0, 200])
  let _ = s.key("Return")
  let _ = s.key("Escape")
  s.play("08-cleared", [200])

  let _ = s.click("m2")
  let _ = s.hover("list")
  let _ = s.key("r")
  s.play("09-reply", [0, 200])

  let _ = s.click("attach")
  s.play("10-attach", [0, 300, 1500, 4000])
  let _ = s.click("send")
  s.play("11-sending", [0, 1500])
  let _ = s.click("unsend")
  s.play("12-unsent", [0, 200])
  let _ = s.click("send")
  s.play("13-sent", [0, 5600])

  let _ = s.click("f-sent")
  s.play("14-sent-folder", [0, 200])
  let _ = s.click("f-inbox")
  let _ = s.click("folders-side")
  let _ = s.click("reader-side")
  s.play("15-sidebars", [0, 300])
  let _ = s.click("threads")
  s.play("16-no-threads", [200])
  let _ = s.click("max")
  s.play("17-maximized", [0, 300])

  s.tick(30_000)
  s.play("18-new-mail", [200])
}
