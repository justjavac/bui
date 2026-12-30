// Whitebox tests: pure VFS/guard/undo/sort/split logic plus headless end-to-end
// interaction through real `Story`/`Session` input paths. No disk IO in the app;
// pixel reads (if any) are taken once outside loops.

fn test_kb(key : String, mods : Int) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=(mods & 4) != 0,
    ctrl_key=(mods & 2) != 0,
    shift_key=(mods & 1) != 0,
    meta_key=(mods & 8) != 0,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn mount_wb() -> @ui.Session {
  // Headless tests bypass `run_app_with_args`; install the same optional UI
  // assets as the demo runtime so font metrics and widgets stay identical.
  ignore(@font_inter.install())
  ignore(@icons_blender.install())
  files_app().mount_headless(width=1360, height=820, theme=demo_theme())
}

fn can_undo_steps(steps : Array[Step]) -> Bool {
  for st in steps {
    if !st.undone {
      return true
    }
  }
  false
}

fn can_redo_steps(steps : Array[Step]) -> Bool {
  for st in steps {
    if st.undone {
      return true
    }
  }
  false
}

fn visible_names(m : Model) -> Array[String] {
  let out : Array[String] = []
  for e in visible_items(m) {
    out.push(e.name)
  }
  out
}

fn names_eq(a : Array[String], b : Array[String]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    if a[i] != b[i] {
      return false
    }
  }
  true
}

fn last_log_text(m : Model) -> String {
  if m.log.is_empty() {
    ""
  } else {
    m.log[m.log.length() - 1].text
  }
}

fn parse_mb_kb_size(s : String) -> Double {
  // Parses `"<num> KB of 6.0 MB"` / `"<num> MB of ..."` / `"<num> B of ..."`.
  let parts = s.split(" ").to_array()
  if parts.length() < 2 {
    return -1.0
  }
  let v = @demos.parse_double(parts[0].to_owned()).unwrap_or(0.0)
  match parts[1] {
    "B" => v
    "KB" => v * 1024.0
    "MB" => v * 1024.0 * 1024.0
    "GB" => v * 1024.0 * 1024.0 * 1024.0
    _ => v
  }
}

fn copy_done_str(s : @demos.Story) -> String {
  for t in s.texts() {
    if t.contains(" of ") && t.contains("6.0 MB") {
      return t
    }
  }
  ""
}

fn text_index(ts : Array[String], needle : String) -> Int {
  for i = 0; i < ts.length(); i = i + 1 {
    if ts[i] == needle {
      return i
    }
  }
  -1
}

// ---- 1. Pure VFS, seed, formatting, guard, undo/redo, sort & filters ---------

test "vfs seed paths guard undo-redo and sort filters" {
  @ui.reset_runtime()
  // Path algebra.
  assert_eq(vfs_normalize("c:\\bui_files_demo\\.\\Projects\\..\\Documents"), "C:/bui_files_demo/Documents")
  assert_eq(vfs_normalize("C:/bui_files_demo/a/../../Temp"), "C:/Temp")
  assert_eq(vfs_parent("C:/bui_files_demo/Documents"), Some("C:/bui_files_demo"))
  assert_eq(vfs_parent("C:/bui_files_demo"), Some("C:"))
  assert_eq(vfs_parent("C:"), None)
  assert_eq(vfs_name(SANDBOX), "bui_files_demo")
  assert_eq(vfs_join(SANDBOX, "Textures/bricks.png"), "C:/bui_files_demo/Textures/bricks.png")
  assert_true(vfs_writable(SANDBOX + "/a/b"))
  assert_false(vfs_writable(SANDBOX))
  assert_false(vfs_writable("C:/bui_files_demo/../Temp/x"))
  assert_false(vfs_writable("C:/Temp/x"))
  assert_true(vfs_here_writable(SANDBOX))
  assert_false(vfs_here_writable(TEMP_DIR))

  // Formatting.
  assert_eq(date_text(0), "1970-01-01 00:00")
  assert_eq(date_text(BASE_EPOCH), "2026-11-26 08:58")
  assert_eq(size_text(0), "0 B")
  assert_eq(size_text(119), "119 B")
  assert_eq(size_text(2048), "2.0 KB")
  assert_eq(size_text(6 * 1024 * 1024), "6.0 MB")

  // Seed contents.
  let vfs = init_vfs()
  for d in [
    "Projects", "Projects/Spaceship", "Projects/Spaceship/renders",
    "Projects/Lighthouse", "Textures", "Documents", "Audio", ".trash",
  ] {
    assert_true(vfs_is_dir(vfs, vfs_join(SANDBOX, d)))
  }
  assert_true(vfs_is_dir(vfs, SANDBOX))
  assert_true(vfs_is_dir(vfs, "C:") && vfs_is_dir(vfs, "D:") && vfs_is_dir(vfs, HOME_DIR) && vfs_is_dir(vfs, TEMP_DIR))
  let tex_kids = vfs_children(vfs, vfs_join(SANDBOX, "Textures"))
  assert_eq(tex_kids.length(), 5)
  assert_eq(tex_kids[0].name, "bricks.png")
  assert_eq(tex_kids[0].thumb_kind, 0)
  assert_true(ventry_is_image(tex_kids[0]))
  let ren_kids = vfs_children(vfs, vfs_join(SANDBOX, "Projects/Spaceship/renders"))
  assert_eq(ren_kids.length(), 5)
  for k = 1; k <= 4; k = k + 1 {
    let e = vfs_find(vfs, vfs_join(SANDBOX, "Projects/Spaceship/renders/frame_" + pad_int(k, 4) + ".png")).unwrap()
    assert_eq(e.thumb_kind, 4)
    assert_eq(e.thumb_seed, k)
    assert_true(ventry_is_image(e))
  }
  let readme = vfs_find(vfs, SANDBOX + "/Documents/readme.txt").unwrap()
  assert_eq(readme.content, "This is the BUI Files sandbox.\n\nEverything here may be renamed, moved, copied or deleted:\nthe app writes nowhere else.\n")
  assert_eq(readme.size, 119)
  assert_eq(vfs_find(vfs, SANDBOX + "/Documents/budget.csv").unwrap().size, 45)
  assert_eq(vfs_find(vfs, SANDBOX + "/Documents/todo.md").unwrap().size, 94)
  assert_eq(vfs_find(vfs, SANDBOX + "/Projects/Spaceship/notes.md").unwrap().size, 73)
  assert_eq(vfs_find(vfs, SANDBOX + "/Projects/Lighthouse/scene.txt").unwrap().size, 49)
  assert_eq(vfs_find(vfs, SANDBOX + "/.hidden_settings").unwrap().size, 13)
  assert_eq(vfs_find(vfs, SANDBOX + "/Projects/Spaceship/spaceship.blend").unwrap().size, 47)
  assert_eq(vfs_find(vfs, SANDBOX + "/Projects/Lighthouse/lighthouse.blend").unwrap().size, 28)
  assert_eq(vfs_find(vfs, SANDBOX + "/Audio/hum.wav").unwrap().size, 12)
  assert_eq(vfs_find(vfs, SANDBOX + "/Textures/textures.zip").unwrap().size, 4096)
  assert_eq(vfs_find(vfs, SANDBOX + "/Projects/Spaceship/renders/cache.bin").unwrap().size, 6 * 1024 * 1024)

  // Pure create / rename / duplicate / trash.
  let m0 = init_model()
  assert_true(names_eq(visible_names(m0), ["Audio", "Documents", "Projects", "Textures"]))
  let m1 = new_folder_model(m0)
  let nf_path = SANDBOX + "/New Folder"
  assert_true(vfs_is_dir(m1.vfs, nf_path))
  assert_eq(m1.draft, "New Folder")
  assert_true(m1.field is FieldRename(_))
  let m2 = finish_rename_model({ ..m1, draft: "Exports" }, nf_path)
  assert_false(vfs_exists(m2.vfs, nf_path))
  assert_true(vfs_is_dir(m2.vfs, SANDBOX + "/Exports"))
  assert_eq(m2.steps.length(), 2)

  let m_doc = go_dir(m0, SANDBOX + "/Documents")
  let rd_path = SANDBOX + "/Documents/readme.txt"
  let m_dup = duplicate_model({ ..m_doc, sel: [rd_path], cursor: Some(rd_path) })
  let dup_path = SANDBOX + "/Documents/readme 2.txt"
  assert_true(vfs_exists(m_dup.vfs, dup_path))
  assert_eq(vfs_find(m_dup.vfs, dup_path).unwrap().size, 119)
  assert_eq(vfs_find(m_dup.vfs, dup_path).unwrap().content, readme.content)
  let m_tr = trash_model({ ..m_dup, sel: [dup_path], cursor: Some(dup_path) })
  assert_false(vfs_exists(m_tr.vfs, dup_path))
  assert_true(vfs_exists(m_tr.vfs, rd_path))
  let trash_kids = vfs_children(m_tr.vfs, SANDBOX + "/.trash")
  let mut found_trash = false
  for tk in trash_kids {
    if tk.name.has_suffix("_readme 2.txt") {
      found_trash = true
    }
  }
  assert_true(found_trash)

  // Multi-step undo restores every original entry at its original path; redo reapplies.
  let m_a = go_dir(m0, SANDBOX + "/Documents")
  let m_b = new_folder_model(m_a)
  let b_target = match m_b.field {
    FieldRename(p) => p
    _ => ""
  }
  let m_c = finish_rename_model({ ..m_b, draft: "Out" }, b_target)
  let m_d = trash_model({ ..m_c, sel: [rd_path], cursor: Some(rd_path) })
  assert_false(vfs_exists(m_d.vfs, rd_path))
  let mut m_u = m_d
  let mut guard_u = 0
  while can_undo_steps(m_u.steps) && guard_u < 50 {
    m_u = undo_model(m_u, false)
    guard_u += 1
  }
  for e0 in m0.vfs {
    assert_true(vfs_find(m_u.vfs, e0.path) == Some(e0))
  }
  assert_true(names_eq(visible_names({ ..m_u, dir: SANDBOX + "/Documents" }), ["budget.csv", "readme.txt", "todo.md"]))
  let mut m_r = m_u
  let mut guard_r = 0
  while can_redo_steps(m_r.steps) && guard_r < 50 {
    m_r = undo_model(m_r, true)
    guard_r += 1
  }
  assert_false(vfs_exists(m_r.vfs, rd_path))
  assert_true(vfs_is_dir(m_r.vfs, SANDBOX + "/Documents/Out"))
  assert_false(can_redo_steps(m_r.steps))

  // Sandbox guard: every write outside or escaping sandbox is refused and leaves VFS untouched.
  let bad_ops : Array[Op] = [
    Op::OpRename(rd_path, TEMP_DIR + "/readme.txt"),
    Op::OpMove(SANDBOX + "/Documents", HOME_DIR + "/MovedDocs"),
    Op::OpTrash(HOME_DIR + "/welcome.txt", SANDBOX + "/.trash/w.txt"),
    Op::OpTrash(TEMP_DIR + "/scratch.txt", TEMP_DIR + "/scratch2.txt"),
    Op::OpMkdir(TEMP_DIR + "/New Folder"),
    Op::OpMkdir(HOME_DIR + "/New Folder"),
    Op::OpMkdir("C:/bui_files_demo/../outside"),
    Op::OpTrash(SANDBOX, SANDBOX + "/.trash/sandbox"),
  ]
  for op in bad_ops {
    let (nv, err) = vfs_apply_op(vfs, op)
    assert_false(err.is_empty())
    assert_true(nv == vfs)
  }
  let (nv_conf, err_conf) = vfs_apply_op(vfs, Op::OpRename(rd_path, SANDBOX + "/Documents/todo.md"))
  assert_eq(err_conf, "todo.md exists")
  assert_true(nv_conf == vfs)

  // Model-level refusal text and unchanged VFS in Temp.
  let m_tmp = step_cursor(go_dir(m0, TEMP_DIR), 1, false)
  assert_eq(m_tmp.sel.length(), 1)
  let m_ref = trash_model(m_tmp)
  assert_true(m_ref.vfs == m_tmp.vfs)
  assert_eq(last_log_text(m_ref), "Read-only here: changes are made only in the Sandbox.")
  assert_true(m_ref.log[m_ref.log.length() - 1].bad)
  let m_ref2 = new_folder_model(m_tmp)
  assert_true(m_ref2.vfs == m_tmp.vfs)
  assert_eq(last_log_text(m_ref2), "Read-only here: changes are made only in the Sandbox.")
  let m_ref3 = move_into_model(m_tmp, [SANDBOX + "/Documents/readme.txt"], TEMP_DIR)
  assert_true(m_ref3.vfs == m_tmp.vfs)
  assert_eq(last_log_text(m_ref3), "Read-only here: changes are made only in the Sandbox.")

  // Sorting (name str_cmp / size / kind+ext / modified), hidden and live filter.
  assert_true(names_eq(visible_names(m_doc), ["budget.csv", "readme.txt", "todo.md"]))
  assert_true(names_eq(visible_names({ ..m_doc, sort: SortSize, desc: false }), ["budget.csv", "todo.md", "readme.txt"]))
  assert_true(names_eq(visible_names({ ..m_doc, sort: SortSize, desc: true }), ["readme.txt", "todo.md", "budget.csv"]))
  assert_true(names_eq(visible_names({ ..m_doc, sort: SortKind, desc: false }), ["budget.csv", "todo.md", "readme.txt"]))
  let by_mod_asc = visible_items({ ..m_doc, sort: SortModified, desc: false })
  let by_mod_desc = visible_items({ ..m_doc, sort: SortModified, desc: true })
  assert_true(by_mod_asc[0].modified <= by_mod_asc[by_mod_asc.length() - 1].modified)
  assert_true(by_mod_desc[0].modified >= by_mod_desc[by_mod_desc.length() - 1].modified)
  assert_true(visible_names({ ..m0, hidden: true }).contains(".hidden_settings"))
  assert_eq(visible_names({ ..m_doc, filter: "README" }), ["readme.txt"])
  assert_eq(visible_names({ ..m_doc, filter: "csv" }), ["budget.csv"])
  assert_eq(visible_items({ ..m_doc, filter: "zzz" }).length(), 0)
  // Lexicographic str_cmp is code-point order, not shortlex.
  assert_true(@demos.str_cmp("a", "ab") < 0)
  assert_true(@demos.str_cmp("b", "aa") > 0)
  @kit.text_sync()
}

// ---- 2. Pure selection, keyboard routing and split tree ---------------------

test "selection keyboard routing and split tree pure logic" {
  @ui.reset_runtime()
  let base = go_dir(init_model(), SANDBOX + "/Documents")
  let p0 = SANDBOX + "/Documents/budget.csv"
  let p1 = SANDBOX + "/Documents/readme.txt"
  let p2 = SANDBOX + "/Documents/todo.md"
  let m1 = click_select(base, p1, false, false)
  assert_true(m1.sel == [p1])
  let m2 = click_select(m1, p2, true, false)
  assert_true(m2.sel == [p1, p2])
  let m3 = click_select(m2, p2, true, false)
  assert_true(m3.sel == [p1])
  let m4 = click_select(click_select(base, p0, false, false), p2, false, true)
  assert_true(m4.sel == [p0, p1, p2])

  // Keyboard routing through update_pure(KeyPress).
  let ka = update_pure(base, KeyPress(test_kb("a", 2)))
  assert_eq(ka.sel.length(), 3)
  let kdown = update_pure(m1, KeyPress(test_kb("Down", 0)))
  assert_eq(kdown.cursor, Some(p2))
  let kshift = update_pure(m1, KeyPress(test_kb("Down", 1)))
  assert_eq(kshift.sel, [p1, p2])
  let kgrid = update_pure(update_pure(base, KeyPress(test_kb("2", 2))), KeyPress(test_kb("2", 2)))
  assert_true(kgrid.view == ViewGrid)
  assert_eq(kgrid.views, 1)
  let klist = update_pure(kgrid, KeyPress(test_kb("1", 2)))
  assert_true(klist.view == ViewList)
  assert_eq(klist.views, 2)

  // History Alt+Left / Alt+Right and Backspace up.
  let tdir = go_dir(base, SANDBOX + "/Textures")
  assert_eq(tdir.back.length(), 2) // SANDBOX -> Documents -> Textures
  let hb = update_pure(tdir, KeyPress(test_kb("Left", 4)))
  assert_eq(hb.dir, SANDBOX + "/Documents")
  let hf = update_pure(hb, KeyPress(test_kb("Right", 4)))
  assert_eq(hf.dir, SANDBOX + "/Textures")
  let hb2 = update_pure(update_pure(hf, KeyPress(test_kb("Left", 4))), KeyPress(test_kb("Left", 4)))
  assert_eq(hb2.dir, SANDBOX)
  let hf2 = update_pure(update_pure(hb2, KeyPress(test_kb("Right", 4))), KeyPress(test_kb("Right", 4)))
  assert_eq(hf2.dir, SANDBOX + "/Textures")
  let up = update_pure(tdir, KeyPress(test_kb("BackSpace", 0)))
  assert_eq(up.dir, SANDBOX)
  assert_eq(up.sel, [SANDBOX + "/Textures"])

  // Type-ahead buffer timeout.
  let m_t1 = type_ahead(init_model(), "t")
  assert_eq(m_t1.cursor, Some(SANDBOX + "/Textures"))
  let m_t2 = type_ahead({ ..m_t1, typed_at: @demos.now() - 5.0 }, "a")
  assert_eq(m_t2.typed, "a")

  // Draft gating: keys go to draft, Escape leaves without touching sel.
  let mp = update_pure({ ..base, sel: [p0] }, KeyPress(test_kb("l", 2)))
  assert_true(mp.field is FieldPath)
  let mp2 = update_pure(mp, KeyPress(test_kb("X", 0)))
  assert_eq(mp2.draft, base.dir + "X")
  assert_eq(mp2.sel, [p0])
  let mp3 = update_pure(mp2, KeyPress(test_kb("Escape", 0)))
  assert_true(mp3.field is FieldNone)
  assert_eq(mp3.sel, [p0])

  // Filter focus blocks global shortcuts; Escape inside filter clears filter text.
  let mf = update_pure(base, FilterFocus(true))
  let mf_h = update_pure(mf, KeyPress(test_kb("h", 2)))
  assert_false(mf_h.hidden)
  assert_true(update_pure(mf, KeyPress(test_kb("Shift", 1))).shift_down)
  let mf_up = update_pure({ ..mf, shift_down: true }, KeyRelease(test_kb("Shift", 0)))
  assert_false(mf_up.shift_down)
  assert_eq(update_pure({ ..mf, filter: "abc" }, KeyPress(test_kb("Escape", 0))).filter, "")

  // Split / join / maximize / editor / sidebar pure tree transforms.
  let t0 = init_split_tree()
  let a0 = init_areas()
  let (t1, a1) = split_area_pure(t0, a0, 2, "v", 4, 3)
  assert_eq(tree_leaves(t1).length(), 4)
  assert_eq(a1.length(), 4)
  assert_eq(find_area(a1, 4).unwrap().editor, "Files")
  let (t2, a2, ok_join) = join_area_pure(t1, a1, 4)
  assert_true(ok_join)
  assert_eq(tree_leaves(t2).length(), 3)
  assert_eq(a2.length(), 3)
  let single = SplitNode::Leaf(9)
  let (_, _, ok_single) = join_area_pure(single, [{ id: 9, editor: "Files", sidebar: true }], 9)
  assert_false(ok_single)
  let t_clamp = map_branch_factor(t0, 1, 0.99)
  match t_clamp {
    Branch(_, f, _, _, _) => assert_true(f <= 0.85 && f >= 0.84)
    _ => assert_true(false)
  }
  let a_ed = set_area_editor_pure(a0, 1, "Operations")
  assert_eq(find_area(a_ed, 1).unwrap().editor, "Operations")
  let a_sb = set_area_sidebar_pure(a0, 2, false)
  assert_false(find_area(a_sb, 2).unwrap().sidebar)
  @kit.text_sync()
}

// ---- 3. Headless end-to-end: navigation, views, preview, edit, sort, filter --

test "headless navigation grid preview rename paste delete undo filter sort" {
  @ui.reset_runtime()
  let session = mount_wb()
  let s = @demos.Story::new(session, "_analysis/agent_bui_files/wb_e2e", 1360, 820)
  for id in [
    "fl0-it0", "fl0-it3", "fl0-vgrid0", "fl0-vlist0", "fl0-list", "fl0-filter",
    "fl0-hSize", "fl0-thumb", "pl0-place0", "fl0-newdir", "fl0-browse", "fl0-edit",
    "fl0-back", "fl0-fwd", "fl0-up", "fl0-desc", "fl0-hidden", "fl0-sort",
  ] {
    assert_true(session.bounds(id) is Some(_))
  }
  // Header fixed controls never overlap horizontally.
  let hdr_ids = ["fl0-amenu", "fl0-back", "fl0-fwd", "fl0-up", "fl0-crumbs", "fl0-edit", "fl0-vlist0", "fl0-vgrid0", "fl0-sort", "fl0-desc", "fl0-hidden", "fl0-filter"]
  for i = 0; i < hdr_ids.length() - 1; i = i + 1 {
    let (x0, _, w0, _) = s.bounds(hdr_ids[i])
    let (x1, _, _, _) = s.bounds(hdr_ids[i + 1])
    assert_true(x0 + w0 <= x1 + 0.5)
  }

  // Open Textures by double-click, switch to grid, select image preview.
  assert_true(s.dblclick("fl0-it3"))
  assert_true(s.has_text("C:/bui_files_demo/Textures"))
  assert_true(s.click("fl0-vgrid0"))
  assert_true(session.bounds("fl0-vlist1") is Some(_))
  assert_true(s.click("fl0-it0"))
  assert_true(session.bounds("fl0-pvimg") is Some(_))

  // Slider drag grows thumbnails; Backspace goes up and keeps slider size.
  let (bx, by, bw, bh) = s.bounds("fl0-thumb")
  s.drag(bx + 20.0, by + bh / 2.0, bx + bw - 10.0, by + bh / 2.0)
  let (_, _, cw_big, _) = s.bounds("fl0-it0")
  assert_true(cw_big > 190.0)
  let _ = s.key("BackSpace")
  assert_false(s.has_text("C:/bui_files_demo/Textures"))
  let _ = s.ctrl("2", false)
  let (_, _, cw_after, _) = s.bounds("fl0-it0")
  assert_true(cw_after > 190.0)
  let _ = s.ctrl("1", false)

  // Back into Documents, text preview on readme.txt.
  assert_true(s.dblclick("fl0-it1"))
  assert_true(s.click("fl0-it1"))
  assert_true(s.has_text("Everything here may be renamed, moved, copied or deleted:"))

  // Selected row pixel is exact selection blue (#33496b -> B=107, G=73, R=51).
  let (rx, ry, rw, rh) = s.bounds("fl0-it1")
  let px = session.pixels().unwrap()
  let po = (((ry + rh / 2.0).to_int()) * 1360 + (rx + rw - 8.0).to_int()) * 4
  assert_true((px[po + 2].to_int() - 0x33).abs() < 4)
  assert_true((px[po + 1].to_int() - 0x49).abs() < 4)
  assert_true((px[po].to_int() - 0x6b).abs() < 4)

  // Rename todo.md -> tasks.md via F2, BackSpace, type_text, Return.
  let _ = s.key("Down")
  let _ = s.key("F2")
  assert_true(session.bounds("fl0-rename") is Some(_))
  for i = 0; i < 7; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text("tasks.md")
  assert_true(s.has_text("tasks.md"))
  let _ = s.key("Return")
  assert_true(session.bounds("fl0-rename") is None)
  assert_true(s.has_text("tasks.md"))
  assert_false(s.has_text("todo.md"))

  // Ctrl+Shift+N new folder Exports.
  let _ = s.ctrl("n", true)
  assert_true(session.bounds("fl0-rename") is Some(_))
  for i = 0; i < 12; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text("Exports")
  let _ = s.key("Return")
  assert_true(s.has_text("Exports"))

  // Copy readme.txt and paste into Exports.
  s.tick(1100)
  s.type_text("readme")
  assert_true(s.has_text("1 selected"))
  let _ = s.ctrl("c", false)
  s.tick(1100)
  s.type_text("exports")
  let _ = s.key("Return")
  assert_true(s.has_text("Empty folder"))
  let _ = s.ctrl("v", false)
  assert_true(s.has_text("readme.txt"))
  assert_true(s.has_text("Paste (1 item, 119 B)"))

  // Delete then Ctrl+Z restores the pasted file.
  assert_true(s.click("fl0-it0"))
  let _ = s.key("Delete")
  assert_false(s.has_text("readme.txt"))
  assert_true(s.has_text("Empty folder"))
  let _ = s.ctrl("z", false)
  assert_true(s.has_text("readme.txt"))
  assert_true(s.has_text("Undo Delete"))

  // Hidden toggle via Ctrl+H (also clickable checkbox fl0-hidden).
  let _ = s.click("pl0-place0")
  assert_false(s.has_text(".hidden_settings"))
  let _ = s.ctrl("h", false)
  assert_true(s.has_text(".hidden_settings") && s.has_text(".trash"))
  assert_true(s.click("fl0-hidden"))
  assert_false(s.has_text(".hidden_settings"))

  // Sort by size header on Documents files (readme 119 > tasks 94 > budget 45).
  assert_true(s.dblclick("fl0-it1"))
  let _ = s.key("Escape")
  assert_true(s.click("fl0-hSize"))
  assert_true(s.has_text("Size ▴"))
  assert_true(s.click("fl0-hSize"))
  assert_true(s.has_text("Size ▾"))
  let ts = s.texts()
  let i_rd = text_index(ts, "readme.txt")
  let i_tk = text_index(ts, "tasks.md")
  let i_bg = text_index(ts, "budget.csv")
  assert_true(i_rd >= 0 && i_tk >= 0 && i_bg >= 0)
  assert_true(i_rd < i_tk && i_tk < i_bg)

  // Native live filter input and shortcut gating while focused.
  assert_true(s.click("fl0-filter"))
  s.type_text("budget")
  assert_eq(session.native_input_text("fl0-filter"), Some("budget"))
  assert_true(s.has_text("budget.csv"))
  assert_false(s.has_text("tasks.md"))
  // Ctrl+H while filter focused must NOT toggle hidden files.
  let _ = s.ctrl("h", false)
  assert_false(s.has_text(".hidden_settings"))
  let _ = s.key("Escape")
  assert_eq(session.native_input_text("fl0-filter"), Some(""))

  session.free()
  @kit.text_sync()
}

// ---- 4. Headless modifiers, rubber band, drag move, big copy & refusal -------

test "headless shift-ctrl click rubber-band drag copy progress and refusal" {
  @ui.reset_runtime()
  let session = mount_wb()
  let s = @demos.Story::new(session, "_analysis/agent_bui_files/wb_ptr", 1360, 820)

  // Jump straight to renders via Ctrl+L virtual path draft.
  let _ = s.ctrl("l", false)
  assert_true(session.bounds("fl0-path") is Some(_))
  for i = 0; i < 40; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text(SANDBOX + "/Projects/Spaceship/renders")
  let _ = s.key("Return")
  assert_true(s.has_text("frame_0004.png") && s.has_text("cache.bin"))

  // Shift+click range then Ctrl+click toggle.
  assert_true(s.click("fl0-it0"))
  let _ = s.session().key("", "Shift", 1)
  assert_true(s.click("fl0-it2"))
  let _ = s.session().key_up("", "Shift", 0)
  assert_true(s.has_text("3 selected"))
  let _ = s.session().key("", "Control", 2)
  assert_true(s.click("fl0-it2"))
  let _ = s.session().key_up("", "Control", 0)
  assert_true(s.has_text("2 selected"))
  let _ = s.session().key("", "Control", 2)
  let _ = s.click("fl0-it4")
  let _ = s.session().key_up("", "Control", 0)
  assert_true(s.has_text("3 selected"))

  // Rubber band from empty space over rows: band div visible mid-drag, selection persists.
  let (lx, ly, _, _) = s.bounds("fl0-list")
  let sx = lx + 300.0
  let sy = ly + 240.0
  let ex = lx + 120.0
  let ey = ly + 20.0
  assert_true(s.press(sx, sy))
  let _ = s.session().mouse_move(ex, ey)
  match session.bounds("box-band") {
    Some((_, _, bw, bh)) => assert_true(bw > 100.0 && bh > 50.0)
    None => assert_true(false)
  }
  // Count DOM rows intersecting the band rect using layout bounds.
  let mut expect_sel = 0
  for k = 0; k < 5; k = k + 1 {
    let (rx, ry, rw, rh) = s.bounds("fl0-it" + k.to_string())
    if rx < sx && rx + rw > ex && ry < sy && ry + rh > ey {
      expect_sel += 1
    }
  }
  assert_true(expect_sel > 0)
  assert_true(s.has_text(expect_sel.to_string() + " selected"))
  let _ = s.release(ex, ey)
  assert_true(session.bounds("box-band") is None)
  assert_true(s.has_text(expect_sel.to_string() + " selected"))

  // Drag notes.md from Spaceship into renders folder row, checking ghost mid-drag.
  let _ = s.key("BackSpace")
  s.tick(1100)
  s.type_text("notes")
  let (x1, y1) = s.centre("fl0-it1")
  let (x2, y2) = s.centre("fl0-it0")
  let _ = s.press(x1, y1)
  for i = 1; i <= 8; i = i + 1 {
    let t = i.to_double() / 8.0
    let _ = s.session().mouse_move(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)
  }
  assert_true(session.bounds("drag-ghost") is Some(_))
  let _ = s.release(x2, y2)
  assert_true(s.has_text("Move to renders (1 item)"))
  assert_true(s.has_text("2 items"))
  assert_true(s.dblclick("fl0-it0"))
  assert_true(s.has_text("notes.md"))

  // Big cache.bin copy: progress advances monotonically at 0/16/48/120/400ms.
  s.tick(1100)
  s.type_text("cache")
  assert_true(s.has_text("1 selected"))
  let _ = s.ctrl("d", false)
  assert_true(session.bounds("op0-job") is Some(_))
  let lbl0 = copy_done_str(s)
  s.tick(16)
  let lbl1 = copy_done_str(s)
  s.tick(32)
  let lbl2 = copy_done_str(s)
  let (px0, py0, _, ph) = s.bounds("op0-job")
  let px = session.pixels().unwrap()
  let o = ((py0 + ph / 2.0).to_int() * 1360 + (px0 + 300.0).to_int()) * 4
  let bar_px_early = px[o].to_int() + px[o + 1].to_int() + px[o + 2].to_int()
  s.tick(72)
  let lbl3 = copy_done_str(s)
  s.tick(280)
  let lbl4 = copy_done_str(s)
  let sizes = [
    parse_mb_kb_size(lbl0),
    parse_mb_kb_size(lbl1),
    parse_mb_kb_size(lbl2),
    parse_mb_kb_size(lbl3),
    parse_mb_kb_size(lbl4),
  ]
  let labels = [lbl0, lbl1, lbl2, lbl3, lbl4]
  for lbl in labels {
    assert_true(!lbl.is_empty())
  }
  for i = 0; i < sizes.length() - 1; i = i + 1 {
    assert_true(sizes[i] < sizes[i + 1])
  }
  for i = 0; i < labels.length(); i = i + 1 {
    for j = i + 1; j < labels.length(); j = j + 1 {
      assert_true(labels[i] != labels[j])
    }
  }
  let (px0b, py0b, _, phb) = s.bounds("op0-job")
  let pxl = session.pixels().unwrap()
  let ol = ((py0b + phb / 2.0).to_int() * 1360 + (px0b + 300.0).to_int()) * 4
  let bar_px_late = pxl[ol].to_int() + pxl[ol + 1].to_int() + pxl[ol + 2].to_int()
  assert_true((bar_px_late - bar_px_early).abs() > 40)

  // Finish copy, verify file materialized, undo Made to trash, redo back from trash.
  s.tick(300)
  assert_true(session.bounds("op0-job") is None)
  assert_true(s.has_text("cache 2.bin"))
  assert_true(s.has_text("Duplicate (1 item, 6.0 MB)"))
  let _ = s.ctrl("z", false)
  assert_false(s.has_text("cache 2.bin"))
  assert_true(s.has_text("Undo Duplicate"))
  let _ = s.ctrl("z", true)
  assert_true(s.has_text("cache 2.bin"))
  assert_true(s.has_text("Redo Duplicate"))

  // Home refusal on Ctrl+Shift+N; back to Sandbox.
  assert_true(s.click("pl0-place1"))
  assert_true(s.has_text("Read-only here"))
  let _ = s.ctrl("n", true)
  assert_true(s.has_text("Read-only here: changes are made only in the Sandbox."))
  assert_false(s.has_text("New Folder"))
  assert_true(s.click("pl0-place0"))
  assert_true(s.has_text("Sandbox: changes allowed"))

  session.free()
  @kit.text_sync()
}

// ---- 5. Headless split/join/maximize/sidebar N/editor switch and picker ------

test "headless sidebar N split join maximize editor switch and folder picker" {
  @ui.reset_runtime()
  let session = mount_wb()
  let s = @demos.Story::new(session, "_analysis/agent_bui_files/wb_screen", 1360, 820)

  // N toggles sidebar with layout width responding.
  let (_, _, w_before, _) = s.bounds("fl0-list")
  assert_true(session.bounds("fl0-side") is Some(_))
  assert_true(s.key("n"))
  assert_true(session.bounds("fl0-side") is None)
  let (_, _, w_after, _) = s.bounds("fl0-list")
  assert_true(w_after > w_before + 200.0)
  let _ = s.key("n")
  assert_true(session.bounds("fl0-side") is Some(_))

  // Area menu split Left/Right creates fl1 Files area.
  assert_true(s.click("fl0-amenu"))
  assert_true(session.bounds("fl0-amenu-item3") is Some(_))
  assert_true(s.click("fl0-amenu-item3"))
  assert_true(session.bounds("fl0-list") is Some(_) && session.bounds("fl1-list") is Some(_))

  // Ctrl+Space maximizes active Files area then restores.
  let _ = s.session().key("", "space", 2)
  assert_true(session.bounds("pl0-place0") is None)
  assert_true(session.bounds("fl0-list") is Some(_))
  let (_, _, mw, _) = s.bounds("fl0-list")
  assert_true(mw > 1000.0)
  let _ = s.session().key("", "space", 2)
  assert_true(session.bounds("pl0-place0") is Some(_))

  // Join the second Files area back via its area menu (item 5 = Join Area).
  assert_true(s.click("fl1-amenu"))
  assert_true(session.bounds("fl1-amenu-item5") is Some(_))
  assert_true(s.click("fl1-amenu-item5"))
  assert_true(session.bounds("fl1-list") is None)
  assert_true(session.bounds("fl0-list") is Some(_))

  // Switch wide Files editor to Places and back via area menus.
  assert_true(s.click("fl0-amenu"))
  assert_true(s.click("fl0-amenu-item1"))
  assert_true(session.bounds("fl0-list") is None)
  assert_true(session.bounds("pl1-place0") is Some(_))
  assert_true(s.click("pl1-amenu"))
  assert_true(s.click("pl1-amenu-item0"))
  assert_true(session.bounds("fl0-list") is Some(_))
  assert_true(session.bounds("pl0-place0") is Some(_))

  // In-app Jump to Folder dialog (replaces BK_file_dialog) quick jump & path jump.
  assert_true(s.click("fl0-browse"))
  assert_true(session.bounds("fl0-picker") is Some(_))
  assert_true(s.has_text("Jump to Folder"))
  for k = 0; k < 6; k = k + 1 {
    assert_true(session.bounds("fl0-jump" + k.to_string()) is Some(_))
  }
  assert_true(s.click("fl0-jump1"))
  assert_true(session.bounds("fl0-picker") is None)
  assert_true(s.has_text("bricks.png"))

  // Reopen picker, type Documents path into draft field, press Jump.
  assert_true(s.click("fl0-browse"))
  for i = 0; i < 80; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text(SANDBOX + "/Documents")
  assert_true(s.has_text(SANDBOX + "/Documents"))
  assert_true(s.click("fl0-pick-go"))
  assert_true(session.bounds("fl0-picker") is None)
  assert_true(s.has_text("readme.txt"))

  // Invalid path in Ctrl+L draft is refused without changing directory.
  let _ = s.ctrl("l", false)
  for i = 0; i < 60; i = i + 1 {
    let _ = s.key("BackSpace")
  }
  s.type_text("C:/NoSuchFolder")
  let _ = s.key("Return")
  assert_true(s.has_text("Not a folder: C:/NoSuchFolder"))
  assert_true(s.has_text("readme.txt"))

  session.free()
  @kit.text_sync()
}
