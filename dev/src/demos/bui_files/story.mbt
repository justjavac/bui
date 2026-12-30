// Storyboard on the virtual clock (35 frames, every upstream stage prefix kept).
// Replaces real-FS paths with SANDBOX / TEMP_DIR and uses Shift key state around
// clicks for Shift range selection.

fn story_shift_click_at(s : @demos.Story, x : Double, y : Double) -> Unit {
  let _ = s.session().key("", "Shift", 1)
  let _ = s.click_at(x, y)
  let _ = s.session().key_up("", "Shift", 0)
}

fn story(s : @demos.Story) -> Unit {
  s.play("00-open", [0, 300])
  let _ = s.hover_at(600.0, 300.0)
  // Into Textures (sorted folders: Audio, Documents, Projects, Textures), grid view.
  let _ = s.dblclick("fl0-it3")
  s.play("01-textures", [0])
  let _ = s.click("fl0-vgrid0")
  s.play("02-grid", [0, 200])
  let _ = s.click("fl0-it0")
  s.play("03-preview-image", [0])
  // Blender slider dragged for thumbnail size.
  let (bx, by, bw, bh) = s.bounds("fl0-thumb")
  s.drag(bx + 20.0, by + bh / 2.0, bx + bw - 10.0, by + bh / 2.0)
  s.play("04-big-thumbs", [0, 200])
  // Backspace is the app's: goes up, slider keeps its size.
  let _ = s.key("BackSpace")
  let _ = s.click("fl0-vlist1")
  s.play("04b-list", [0])
  let _ = s.dblclick("fl0-it1")
  s.play("05a-documents", [0])
  let _ = s.click("fl0-it1")
  s.play("05-text-preview", [0, 200])
  // Rename todo.md (F2) to tasks.md.
  let _ = s.key("Down")
  let _ = s.key("F2")
  for i = 0; i < 7; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text("tasks.md")
  s.play("06-renaming", [0])
  let _ = s.key("Return")
  s.play("07-renamed", [0, 300])
  // New folder named Exports.
  let _ = s.ctrl("n", true)
  for i = 0; i < 12; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text("Exports")
  let _ = s.key("Return")
  s.play("08-new-folder", [0])
  // Copy readme.txt, paste it into Exports.
  s.tick(1100)
  s.type_text("readme")
  let _ = s.ctrl("c", false)
  s.tick(1100)
  s.type_text("exports")
  let _ = s.key("Return")
  let _ = s.ctrl("v", false)
  s.play("09-pasted", [0, 100, 400])
  let _ = s.key("BackSpace")
  // Big copy with progress: up to Sandbox, Projects/Spaceship/renders, cache.bin.
  let _ = s.key("BackSpace")
  s.tick(1100)
  s.type_text("projects")
  let _ = s.key("Return")
  s.tick(1100)
  s.type_text("spaceship")
  let _ = s.key("Return")
  s.tick(1100)
  s.type_text("renders")
  let _ = s.key("Return")
  s.tick(1100)
  s.type_text("cache")
  let _ = s.ctrl("d", false)
  s.play("10-copying", [0, 16, 48, 120, 400])
  // Finish the 6 MB copy before the Shift/box/delete stages.
  s.tick(300)
  // Shift range select over 3 items.
  let _ = s.click("fl0-it1")
  let (x, y) = s.centre("fl0-it3")
  story_shift_click_at(s, x, y)
  s.play("11-shift", [0])
  // Rubber-band box from empty space under the rows up over the last three.
  let (zx, zy, _, zh) = s.bounds("fl0-it4")
  s.drag(zx + 300.0, zy + zh + 40.0, zx + 120.0, zy - zh * 1.5)
  s.play("12-box", [0])
  // Ctrl+A, delete everything selected, then undo it.
  let _ = s.ctrl("a", false)
  let _ = s.key("Delete")
  s.play("13-deleted", [0, 300])
  let _ = s.ctrl("z", false)
  s.play("14-undone", [0])
  // Up to Spaceship, find notes.md by typing, and drag it into renders.
  let _ = s.key("BackSpace")
  s.tick(1100)
  s.type_text("notes")
  let (x1, y1) = s.centre("fl0-it1")
  let (x2, y2) = s.centre("fl0-it0")
  s.drag(x1, y1, x2, y2)
  s.play("15-dragged", [0])
  // Live filter and hidden files.
  let _ = s.click("fl0-filter")
  s.type_text("ren")
  s.play("16-filter", [0])
  let _ = s.key("Escape")
  let _ = s.click("pl0-place0")
  let _ = s.ctrl("h", false)
  s.play("17-hidden", [0])
  // Sort by size desc by its header, bookmark, jump to read-only Temp via path field and delete (refused).
  let _ = s.click("fl0-hSize")
  let _ = s.click("fl0-hSize")
  s.play("18-sorted", [0])
  let _ = s.ctrl("b", false)
  let _ = s.ctrl("l", false)
  for i = 0; i < 200; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text(TEMP_DIR)
  let _ = s.key("Return")
  let _ = s.key("Down")
  let _ = s.key("Delete")
  s.play("19-refused", [0])
  let _ = s.click("pl0-place0")
  s.play("20-back-home", [0])
}
