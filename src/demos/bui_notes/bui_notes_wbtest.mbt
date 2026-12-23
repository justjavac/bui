// White-box tests for Tessera pure logic and headless end-to-end interactions.

fn mk_key(
  key : String,
  ctrl? : Bool,
  shift? : Bool,
  alt? : Bool,
) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=alt.unwrap_or(false),
    ctrl_key=ctrl.unwrap_or(false),
    shift_key=shift.unwrap_or(false),
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn press_key_pure(
  m : Model,
  key : String,
  ctrl? : Bool,
  shift? : Bool,
  alt? : Bool,
) -> Model {
  let (m1, _) = key_action(m, mk_key(key, ctrl?=ctrl, shift?=shift, alt?=alt))
  m1
}

fn type_chars_pure(m : Model, s : String) -> Model {
  let mut cur = m
  for c in s {
    cur = press_key_pure(cur, c.to_string())
  }
  cur
}

fn db_of(m : Model, slot : Int) -> Db {
  match sp_db(m.space, m.open[slot]) {
    Some(d) => d
    None => abort("expected database page in slot")
  }
}

fn blocks_of_page(m : Model, p : Int) -> Array[Block] {
  sp_blocks(m.space, p)
}

fn sel_block_idx(m : Model) -> Int? {
  match m.sel {
    Some(s) =>
      match s.at {
        AtBlock(i) => Some(i)
        AtTitle => Some(-1)
      }
    None => None
  }
}

fn solid_rgb(s : @ui.Session, id : String) -> (Int, Int, Int)? {
  match s.style_of(id) {
    Some(cs) =>
      match cs.bg_paint {
        @style.Paint::Solid(c) => Some((c.r, c.g, c.b))
        _ => None
      }
    None => None
  }
}

fn bb_x(b : (Double, Double, Double, Double)?) -> Double {
  match b {
    Some(t) => t.0
    None => -1.0
  }
}

fn bb_y(b : (Double, Double, Double, Double)?) -> Double {
  match b {
    Some(t) => t.1
    None => -1.0
  }
}

fn bb_w(b : (Double, Double, Double, Double)?) -> Double {
  match b {
    Some(t) => t.2
    None => -1.0
  }
}

fn count_text_nodes(s : @ui.Session, target : String) -> Int {
  let mut n = 0
  for t in s.texts() {
    if t == target {
      n = n + 1
    }
  }
  n
}

test "bui_notes markdown shortcuts kind rules hidden toggles slash filter and edit_text" {
  @ui.reset_runtime()
  let rules : Array[(String, Kind)] = [
    ("# ", H1),
    ("## ", H2),
    ("### ", H3),
    ("- ", Bullet),
    ("* ", Bullet),
    ("1. ", Number),
    ("[] ", Todo(false)),
    ("[ ] ", Todo(false)),
    ("> ", Quote),
    ("+ ", Toggle(true)),
    ("! ", Callout),
    ("``` ", Code),
    ("--- ", Divider),
  ]
  for r in rules {
    let (src, want) = r
    assert_true(shortcut(src) == Some(want))
    match apply_markdown_shortcut(src) {
      Some((k, rest)) => {
        assert_true(k == want)
        assert_true(rest == "")
      }
      None => assert_true(false)
    }
  }
  assert_true(shortcut("+ ") != Some(Callout))
  let non_hits = ["#", "##", "###", "-", "*", "1.", "[]", ">", "+", "!", "```", "---", "/", "abc", ""]
  for s in non_hits {
    assert_true(shortcut(s) is None)
    assert_true(apply_markdown_shortcut(s) is None)
  }

  assert_true(kind_next(Todo(true)) == Todo(false))
  assert_true(kind_next(Bullet) == Bullet)
  assert_true(kind_next(Number) == Number)
  assert_true(kind_next(Toggle(true)) == Text)
  assert_true(kind_next(Quote) == Text)
  assert_true(kind_next(H1) == Text)
  assert_true(kind_listed(Todo(false)) && kind_listed(Quote) && kind_listed(Callout))
  assert_true(kind_listed(Toggle(true)) && kind_listed(Bullet) && kind_listed(Number))
  assert_true(!kind_listed(Text) && !kind_listed(Code) && !kind_listed(Divider))
  assert_true(!kind_texty(Divider) && kind_texty(Image) && kind_texty(Todo(false)))
  assert_true(kind_placeholder(Text) == "Type ‘/’ for commands")
  assert_true(kind_placeholder(Image) == "Add a caption")

  let nested = [
    { kind: Toggle(false), text: "a", indent: 0 },
    { kind: Text, text: "b", indent: 1 },
    { kind: Toggle(false), text: "c", indent: 1 },
    { kind: Text, text: "d", indent: 2 },
    { kind: Text, text: "e", indent: 0 },
  ]
  assert_eq(hidden_blocks(nested), [false, true, true, true, false])
  let sp = sample_space()
  let open_hide = hidden_blocks(sp_blocks(sp, 0))
  assert_true(open_hide.length() == 18 && !open_hide[8] && !open_hide[9])

  assert_true(slash_items_for_text("abc") is None)
  assert_true(slash_items_for_text("/") == Some([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]))
  assert_true(slash_items_for_text("/to") == Some([4, 5]))
  assert_true(slash_items_for_text("/TO") == Some([4, 5]))
  assert_true(slash_items_for_text("/cod") == Some([10]))
  assert_true(slash_items_for_text("/zzz") == Some([]))
  assert_eq(slash_highlight(5, 2), 1)
  assert_eq(slash_highlight(0, 0), 0)

  assert_true(has_sub("Hello World", "wor") && has_sub("abc", "") && !has_sub("abc", "abcd"))
  assert_eq(word_count(sp_blocks(sp, 0)), 119)
  assert_true(title_of(sp.pages[0]) == "Welcome")

  let (t1, e1) = @demos.edit_text("ab", mk_key("c"), 10)
  assert_true(t1 == "abc" && e1 == @demos.Edit::Typed)
  let (t2, e2) = @demos.edit_text("ab", mk_key("BackSpace"), 10)
  assert_true(t2 == "a" && e2 == @demos.Edit::Typed)
  let (_, e3) = @demos.edit_text("ab", mk_key("Return"), 10)
  assert_true(e3 == @demos.Edit::Submit)
  let (_, e4) = @demos.edit_text("ab", mk_key("Escape"), 10)
  assert_true(e4 == @demos.Edit::Leave)
  let (t5, e5) = @demos.edit_text("ab", mk_key("x", ctrl=true), 10)
  assert_true(t5 == "ab" && e5 == @demos.Edit::Ignored)
}

test "bui_notes block state machine Enter Backspace slash indent move and undo redo" {
  @ui.reset_runtime()
  let m0 = init_model()
  assert_true(m0.open == [0, 5] && m0.props)
  assert_eq(blocks_of_page(m0, 0).length(), 18)
  let m_initdb = open_slot_page(init_model(), 0, 2)
  assert_eq(db_of(m_initdb, 0).tasks.length(), 7)

  let m1 = select_at(m0, 0, AtBlock(1))
  let m2 = press_key_pure(m1, "Return")
  assert_eq(blocks_of_page(m2, 0).length(), 19)
  assert_eq(sel_block_idx(m2), Some(2))
  let m3 = type_chars_pure(m2, "/to")
  assert_true(menu_items(m3) == Some([4, 5]))
  let m4 = press_key_pure(m3, "Down")
  assert_eq(m4.menu, 1)
  let m5 = press_key_pure(m4, "Down")
  assert_eq(m5.menu, 0)
  let m5b = press_key_pure(m5, "Up")
  assert_eq(m5b.menu, 1)
  let m6 = press_key_pure(m5b, "Up")
  assert_eq(m6.menu, 0)
  let m7 = press_key_pure(m6, "Return")
  assert_true(blocks_of_page(m7, 0)[2].kind == Todo(false))
  assert_true(blocks_of_page(m7, 0)[2].text == "")
  assert_true(menu_items(m7) is None)
  assert_eq(m7.status, "Turned into To-do list")

  // Slash menu with Down chooses second match (Toggle list)
  let m_alt1 = press_key_pure(m3, "Down")
  let m_alt2 = press_key_pure(m_alt1, "Return")
  assert_true(blocks_of_page(m_alt2, 0)[2].kind == Toggle(true))

  let m_step0 = select_at(m0, 0, AtBlock(7))
  let m_step1 = press_key_pure(m_step0, "Down")
  assert_eq(sel_block_idx(m_step1), Some(8))

  let m_t1 = type_chars_pure(m7, "Fix the shed door")
  let m_t2 = press_key_pure(m_t1, "Return")
  assert_true(blocks_of_page(m_t2, 0)[3].kind == Todo(false))
  let m_t3 = press_key_pure(m_t2, "Return")
  assert_true(blocks_of_page(m_t3, 0)[3].kind == Text)
  assert_eq(blocks_of_page(m_t3, 0).length(), 20)
  let m_t4 = type_chars_pure(m_t3, "## Tools")
  assert_true(blocks_of_page(m_t4, 0)[3].kind == H2)
  assert_eq(blocks_of_page(m_t4, 0)[3].text, "Tools")

  let m_tog = select_at(m0, 0, AtBlock(7))
  let m_tog_e = press_key_pure(m_tog, "Return")
  assert_eq(blocks_of_page(m_tog_e, 0).length(), 19)
  assert_true(blocks_of_page(m_tog_e, 0)[8].kind == Text)
  assert_eq(blocks_of_page(m_tog_e, 0)[8].indent, 1)
  let m_todo = select_at(m0, 0, AtBlock(5))
  let m_todo_c = press_key_pure(m_todo, "Return", ctrl=true)
  assert_true(blocks_of_page(m_todo_c, 0)[5].kind == Todo(true))
  assert_eq(blocks_of_page(m_todo_c, 0).length(), 18)

  let m_div0 = select_at(m0, 0, AtBlock(1))
  let m_div1 = press_key_pure(m_div0, "Return")
  let m_div2 = type_chars_pure(m_div1, "--- ")
  assert_true(blocks_of_page(m_div2, 0)[2].kind == Divider)
  assert_true(blocks_of_page(m_div2, 0)[3].kind == Text)
  assert_eq(sel_block_idx(m_div2), Some(3))

  let custom_blocks = [
    blk(H2, ""),
    { kind: Text, text: "", indent: 2 },
    blk(Text, "abc"),
  ]
  let m_custom = edit_space(m0, false, fn(sp) {
    sp_map_page(sp, 0, fn(pg) { { ..pg, body: BodyBlocks(custom_blocks) } })
  })
  let mb1 = press_key_pure(select_at(m_custom, 0, AtBlock(0)), "BackSpace")
  assert_true(blocks_of_page(mb1, 0)[0].kind == Text)
  assert_eq(blocks_of_page(mb1, 0).length(), 3)
  let mb2 = press_key_pure(select_at(mb1, 0, AtBlock(1)), "BackSpace")
  assert_eq(blocks_of_page(mb2, 0)[1].indent, 1)
  let mb3 = press_key_pure(mb2, "BackSpace")
  assert_eq(blocks_of_page(mb3, 0)[1].indent, 0)
  let mb4 = press_key_pure(mb3, "BackSpace")
  assert_eq(blocks_of_page(mb4, 0).length(), 2)
  assert_eq(sel_block_idx(mb4), Some(0))
  let mb5 = press_key_pure(mb4, "BackSpace")
  assert_eq(blocks_of_page(mb5, 0).length(), 1)
  assert_true(mb5.sel == Some({ slot: 0, at: AtTitle }))
  let mb6 = press_key_pure(select_at(mb5, 0, AtBlock(0)), "BackSpace")
  assert_eq(blocks_of_page(mb6, 0)[0].text, "ab")
  assert_eq(blocks_of_page(mb6, 0).length(), 1)

  let ms_base = insert_block(m0, 0, 18, blk(Text, ""))
  let ms2 = type_chars_pure(ms_base, "/quo")
  assert_true(menu_items(ms2) is Some(_))
  let ms3 = press_key_pure(ms2, "Escape")
  assert_eq(blocks_of_page(ms3, 0)[18].text, "")
  assert_true(ms3.sel is Some(_))
  let ms4 = press_key_pure(ms3, "Escape")
  assert_true(ms4.sel is None)

  let mi1 = press_key_pure(select_at(m0, 0, AtBlock(0)), "Tab")
  assert_eq(blocks_of_page(mi1, 0)[0].indent, 0)
  let mi2 = press_key_pure(select_at(m0, 0, AtBlock(1)), "Tab")
  assert_eq(blocks_of_page(mi2, 0)[1].indent, 1)
  let mi3 = press_key_pure(mi2, "Tab")
  assert_eq(blocks_of_page(mi3, 0)[1].indent, 1)
  let mi4 = press_key_pure(mi3, "Tab", shift=true)
  assert_eq(blocks_of_page(mi4, 0)[1].indent, 0)

  let orig_b4 = blocks_of_page(m0, 0)[4].text
  let orig_b5 = blocks_of_page(m0, 0)[5].text
  let mm1 = press_key_pure(select_at(m0, 0, AtBlock(4)), "Down", alt=true)
  assert_eq(blocks_of_page(mm1, 0)[4].text, orig_b5)
  assert_eq(blocks_of_page(mm1, 0)[5].text, orig_b4)
  assert_eq(sel_block_idx(mm1), Some(5))
  let mm2 = press_key_pure(select_at(m0, 0, AtBlock(0)), "Up", alt=true)
  assert_true(mm2.space == m0.space && mm2.undo.length() == m0.undo.length())
  let mm3 = move_block(m0, 0, 3, 0)
  assert_eq(blocks_of_page(mm3, 0)[0].text, blocks_of_page(m0, 0)[3].text)
  assert_eq(blocks_of_page(mm3, 0).length(), 18)
  assert_eq(sel_block_idx(mm3), Some(0))
  assert_eq(mm3.status, "Moved block")
  assert_true(move_block(m0, 0, 3, 4) == m0)
  assert_true(move_block(m0, 0, 3, 3) == m0)

  let mu0 = select_at(m0, 0, AtBlock(1))
  let mu1 = type_chars_pure(mu0, "XYZ")
  assert_eq(mu1.undo.length(), 1)
  assert_true(blocks_of_page(mu1, 0)[1].text.has_suffix("XYZ"))
  let mu2 = press_key_pure(mu1, "z", ctrl=true)
  assert_eq(blocks_of_page(mu2, 0)[1].text, blocks_of_page(m0, 0)[1].text)
  assert_eq(mu2.status, "Undone")
  let mu3 = press_key_pure(mu2, "y", ctrl=true)
  assert_true(blocks_of_page(mu3, 0)[1].text.has_suffix("XYZ"))
  assert_eq(mu3.status, "Redone")
  let mu4 = press_key_pure(mu2, "z", ctrl=true, shift=true)
  assert_true(blocks_of_page(mu4, 0)[1].text.has_suffix("XYZ"))

  // Title Return moves to first block and typing edits title via edit_text
  let mt1 = select_at(m0, 0, AtTitle)
  let mt2 = type_chars_pure(mt1, "!")
  assert_true(m2 != mt2)
  let mt3 = press_key_pure(mt2, "Return")
  assert_eq(sel_block_idx(mt3), Some(0))
}

test "bui_notes database sort filter tree move drop cycle guard and Split pure logic" {
  @ui.reset_runtime()
  let sp = sample_space()
  let db = match sp.pages[2].body {
    BodyDb(d) => d
    _ => abort("page 2 is db")
  }
  assert_eq(db_order(db), [0, 1, 2, 3, 4, 5, 6])
  let dn = db_order({ ..db, sort: SName })
  assert_eq(dn.length(), 7)
  assert_eq(db.tasks[dn[0]].name, "Book the skip")
  assert_eq(db.tasks[dn[6]].name, "Treat the frame")
  let de = db_order({ ..db, sort: SEstimate })
  assert_eq(db.tasks[de[0]].name, "Fit new panes")
  assert_eq(db.tasks[de[6]].name, "Book the skip")
  let ds = db_order({ ..db, sort: SStatus })
  let mut prev_st = 0
  for idx in ds {
    let st = status_index(db.tasks[idx].status)
    assert_true(st >= prev_st)
    prev_st = st
  }
  let dt = db_order({ ..db, filter: Some(StTodo) })
  assert_eq(dt, [2, 3, 4, 5])
  assert_eq(estimate_sum(db.tasks, dt), 14.0)
  assert_eq(db_order({ ..db, filter: Some(StDone) }), [0, 6])

  assert_true(sp_within(sp, 2, 1) && sp_within(sp, 5, 4))
  assert_true(!sp_within(sp, 1, 2) && sp_within(sp, 0, 0))
  let moved = sp_move_page(sp, 6, DropInto(4))
  assert_true(moved.pages[6].parent == Some(4))
  assert_eq(moved.pages[4].children, [5, 6])
  assert_eq(moved.roots, [0, 1, 4])
  assert_eq(sp_trail(moved, 6), [4, 6])
  assert_true(sp.pages[6].parent is None && sp.roots == [0, 1, 4, 6] && sp.pages[4].children == [5])

  assert_eq(sp_move_page(sp, 6, DropBefore(0)).roots, [6, 0, 1, 4])
  assert_eq(sp_move_page(sp, 6, DropAfter(4)).roots, [0, 1, 4, 6])
  let sib = sp_move_page(sp, 3, DropBefore(2))
  assert_eq(sib.pages[1].children, [3, 2])
  assert_true(sib.pages[3].parent == Some(1))

  assert_true(sp_move_page(sp, 1, DropInto(2)) == sp)
  assert_true(sp_move_page(sp, 1, DropBefore(3)) == sp)
  assert_true(sp_move_page(sp, 4, DropInto(5)) == sp)

  assert_true(page_drop_for_fraction(0.1, 3) == DropBefore(3))
  assert_true(page_drop_for_fraction(0.3, 3) == DropInto(3))
  assert_true(page_drop_for_fraction(0.5, 3) == DropInto(3))
  assert_true(page_drop_for_fraction(0.7, 3) == DropInto(3))
  assert_true(page_drop_for_fraction(0.8, 3) == DropAfter(3))

  let m0 = init_model()
  let d_page = { ..m0, drag: Some(DragPage(3, 100.0, false, None)) }
  assert_eq(drop_action(d_page, false).open, [3, 5])
  let d_open1 = drop_action(d_page, true)
  assert_eq(d_open1.open, [0, 3])
  assert_eq(d_open1.status, "Opened beside")

  let m_db0 = open_slot_page(m0, 0, 2)
  let d_card = { ..m_db0, drag: Some(DragCard(0, 3, 100.0, true, Some(StDone))) }
  let m_card = drop_action(d_card, false)
  assert_true(db_of(m_card, 0).tasks[3].status == StDone)
  assert_eq(m_card.status, "Moved to Done")
  assert_true(m_card.drag is None)
  let m_card_undo = undo_step(m_card, true)
  assert_true(db_of(m_card_undo, 0).tasks[3].status == StTodo)

  let ms1 = update_pure(m_db0, MDbSortClick(0, SEstimate))
  assert_true(db_of(ms1, 0).sort == SEstimate)
  let ms2 = update_pure(ms1, MDbSortClick(0, SEstimate))
  assert_true(db_of(ms2, 0).sort == SManual)

  // New page with collapsed parent uncollapses parent, selects title
  let mnp = new_page({ ..m0, collapsed: [1] }, Some(1))
  assert_eq(mnp.open[0], 7)
  assert_true(mnp.sel == Some({ slot: 0, at: AtTitle }))
  assert_true(mnp.collapsed.is_empty())
  assert_eq(mnp.space.pages[1].children, [2, 3, 7])
  assert_true(mnp.space.pages[7].parent == Some(1))
  assert_eq(mnp.status, "New page: type its title")

  // Split tree and region geometry pure functions
  let (leaves0, divs0) = layout_split(initial_split(), 0.0, 0.0, 1440.0, 900.0)
  assert_eq(leaves0.length(), 3)
  assert_eq(divs0.length(), 2)
  assert_eq(leaves0[0].w, 244.0)
  assert_eq(leaves0[1].x, 246.0)
  assert_eq(leaves0[1].w, 716.0)
  assert_eq(leaves0[2].x, 964.0)
  assert_eq(leaves0[2].w, 476.0)
  assert_eq(leaves0[2].x + leaves0[2].w, 1440.0)

  let ar0 = area_region_rects(0.0, 0.0, 716.0, 900.0, EdPage(0), true)
  assert_eq(ar0.main, (0.0, 26.0, 466.0, 848.0))
  assert_eq(ar0.footer, Some((0.0, 874.0, 716.0, 26.0)))
  assert_eq(ar0.sidebar, Some((466.0, 26.0, 250.0, 848.0)))
  let ar_nosb = area_region_rects(0.0, 0.0, 716.0, 900.0, EdPage(0), false)
  assert_true(ar_nosb.sidebar is None)
  assert_eq(ar_nosb.main, (0.0, 26.0, 716.0, 848.0))
  let ar_s1 = area_region_rects(0.0, 0.0, 476.0, 900.0, EdPage(1), true)
  assert_true(ar_s1.sidebar is None)

  let (sp4, ok_sp) = split_leaf_in(initial_split(), 11, true, 20, 10)
  assert_true(ok_sp)
  let (leaves_sp, _) = layout_split(sp4, 0.0, 0.0, 1440.0, 900.0)
  assert_eq(leaves_sp.length(), 4)
  assert_true(join_leaf_in(sp4, 20) == initial_split())
  let f_clamped = set_branch_factor(initial_split(), 1, 0.99)
  let (lf_c, _) = layout_split(f_clamped, 0.0, 0.0, 1440.0, 900.0)
  assert_true(lf_c[0].w < 1440.0 * 0.86 && lf_c[0].w > 1440.0 * 0.84)
}

test "bui_notes headless block typing slash todo drag undo and field editing" {
  @ui.reset_runtime()
  let s = bui_notes_app().mount_headless(width=1440, height=900, theme=demo_theme())
  let st = @demos.Story::new(s, "_analysis/agent_bui_notes/wb_a", 1440, 900)
  assert_true(s.bounds("b0_0") is Some(_) && s.bounds("b1_0") is Some(_))
  assert_true(st.has_text("Welcome to the co-op wiki") && st.has_text("Week 47"))
  match s.pixels() {
    Some(px) => {
      let oh = (5 * 1440 + 400) * 4
      assert_eq((px[oh + 2].to_int(), px[oh + 1].to_int(), px[oh].to_int()), (42, 42, 42))
      let os = (500 * 1440 + 245) * 4
      assert_eq((px[os + 2].to_int(), px[os + 1].to_int(), px[os].to_int()), (22, 22, 22))
    }
    None => assert_true(false)
  }

  assert_true(st.click("b0_1"))
  st.type_text(" Welcome aboard.")
  assert_true(st.has_text("Welcome aboard."))
  assert_true(st.key("Return"))
  st.type_text("/to")
  assert_true(s.bounds("m4") is Some(_) && s.bounds("m5") is Some(_))
  assert_true(st.has_text("To-do list") && st.has_text("Toggle list"))
  assert_true(st.key("Down"))
  assert_true(s.markup().contains(";menu=1"))
  assert_true(st.key("Up"))
  assert_true(s.markup().contains(";menu=0"))
  assert_true(st.key("Return"))
  assert_true(s.bounds("cb0_2") is Some(_))
  assert_true(s.bounds("m4") is None)
  assert_true(st.has_text("Turned into To-do list"))

  st.type_text("First chore")
  assert_true(st.key("Return"))
  st.type_text("/")
  assert_true(st.key("Down"))
  assert_true(st.key("Return"))
  assert_true(st.has_text("Turned into Heading 1"))
  s.free()

  let s2 = bui_notes_app().mount_headless(width=1440, height=900, theme=demo_theme())
  let st2 = @demos.Story::new(s2, "_analysis/agent_bui_notes/wb_b", 1440, 900)
  assert_true(st2.has_text("1 of 3 to-dos done"))
  assert_true(st2.click("cb0_5"))
  assert_true(st2.has_text("2 of 3 to-dos done"))
  assert_true(st2.click("cb0_5"))
  assert_true(st2.has_text("1 of 3 to-dos done"))

  assert_true(st2.has_text("Weekdays: 7"))
  assert_true(st2.click("tg0_7"))
  assert_true(s2.bounds("b0_8") is None && !st2.has_text("Weekdays: 7"))
  assert_true(st2.click("tg0_7"))
  assert_true(s2.bounds("b0_8") is Some(_))

  let (top_x, top_y, _, _) = st2.bounds("b0_0")
  assert_true(st2.hover("b0_3"))
  let (gx, gy) = st2.centre("g0_3")
  st2.drag(gx, gy, top_x + 40.0, top_y + 2.0, steps=6)
  assert_true(st2.has_text("Moved block"))
  let y_this1 = bb_y(s2.bounds_by_text("This week"))
  let y_wel1 = bb_y(s2.bounds_by_text("Welcome to the co-op wiki"))
  assert_true(y_this1 < y_wel1)
  assert_true(st2.ctrl("z", false))
  let y_this2 = bb_y(s2.bounds_by_text("This week"))
  let y_wel2 = bb_y(s2.bounds_by_text("Welcome to the co-op wiki"))
  assert_true(y_wel2 < y_this2 && st2.has_text("Undone"))
  assert_true(st2.ctrl("z", true))
  let y_this3 = bb_y(s2.bounds_by_text("This week"))
  assert_true(y_this3 < bb_y(s2.bounds_by_text("Welcome to the co-op wiki")))
  assert_true(st2.has_text("Redone"))
  assert_true(st2.ctrl("z", false))

  assert_true(st2.click("b0_0"))
  assert_true(st2.click("b0_0"))
  assert_true(bb_w(s2.bounds("fe0_0")) > 200.0)
  assert_eq(s2.native_input_text("fe0_0"), Some("Welcome to the co-op wiki"))
  assert_true(st2.click("fe0_0"))
  assert_true(st2.key("Home"))
  st2.type_text("Today: ")
  assert_eq(s2.native_input_text("fe0_0"), Some("Today: Welcome to the co-op wiki"))
  assert_true(st2.key("Return"))
  assert_true(s2.bounds("fe0_0") is None)
  assert_true(st2.has_text("Today: Welcome to the co-op wiki") && st2.has_text("Text updated"))
  assert_eq(count_text_nodes(s2, "Today: Welcome to the co-op wiki"), 1)
  s2.free()
  @kit.text_sync()
}

test "bui_notes headless db board tree search beside new page sidebar and splits" {
  @ui.reset_runtime()
  let s = bui_notes_app().mount_headless(width=1440, height=900, theme=demo_theme())
  let st = @demos.Story::new(s, "_analysis/agent_bui_notes/wb_db", 1440, 900)

  // Open database page in main slot
  assert_true(st.click("t2"))
  assert_true(s.bounds("sort0_3") is Some(_) && st.has_text("7 of 7 tasks"))
  assert_eq(s.native_input_text("name0_0"), Some("Strip broken glazing"))
  assert_true(bb_y(s.bounds("name0_0")) < bb_y(s.bounds("name0_3")))

  // Sort by Estimate descending, click again returns to Manual
  assert_true(st.click("sort0_3"))
  assert_true(bb_y(s.bounds("name0_3")) < bb_y(s.bounds("name0_0")))
  assert_true(st.has_text("Hours ↓"))
  assert_true(st.click("sort0_3"))
  assert_true(bb_y(s.bounds("name0_0")) < bb_y(s.bounds("name0_3")))

  // Filter by status
  assert_true(st.click("f0_1"))
  assert_true(s.bounds("name0_0") is None && s.bounds("name0_3") is Some(_))
  assert_true(st.has_text("4 of 7 tasks · 14 h estimated"))
  assert_true(st.click("f0_0"))
  assert_true(s.bounds("name0_0") is Some(_))

  // Number field scrub via drag (task 4 estimate 3 -> 5 after +16px at 8px/h)
  assert_true(s.markup().contains("data-est=\"3\""))
  let (ex, ey) = st.centre("est0_4")
  st.drag(ex, ey, ex + 16.0, ey, steps=4)
  assert_true(st.has_text("7 of 7 tasks · 26.5 h estimated"))
  assert_true(s.markup().contains("data-est=\"5\""))
  assert_true(st.ctrl("z", false))
  assert_true(st.has_text("7 of 7 tasks · 24.5 h estimated"))

  // Sidebar tag color swatch changes table tag dot immediately
  assert_eq(solid_rgb(s, "tdot0_3"), Some((229, 72, 77)))
  assert_true(st.click("tc0_0"))
  assert_true(s.bounds("pal-tc0_0-1") is Some(_))
  assert_true(st.click("pal-tc0_0-1"))
  assert_true(s.bounds("pal-tc0_0-1") is None)
  assert_eq(solid_rgb(s, "tdot0_3"), Some((70, 167, 88)))
  // Undo restores tag color
  assert_true(st.ctrl("z", false))
  assert_eq(solid_rgb(s, "tdot0_3"), Some((229, 72, 77)))

  // Cover swatch changes cover band color
  assert_true(st.click("cover0"))
  assert_true(s.bounds("pal-cover0-5") is Some(_))
  assert_true(st.click("pal-cover0-5"))
  assert_eq(solid_rgb(s, "cover-band0"), Some((138, 92, 194)))

  // Board view and card drag between columns
  assert_true(st.click("view0_1"))
  assert_true(s.bounds("col0_0") is Some(_) && s.bounds("col0_2") is Some(_))
  let x_col0_a = bb_x(s.bounds("col0_0"))
  let x_card_a = bb_x(s.bounds("card0_3"))
  let x_col0_end_a = x_col0_a + bb_w(s.bounds("col0_0"))
  assert_true(x_card_a >= x_col0_a && x_card_a < x_col0_end_a)
  let (cx, cy) = st.centre("col0_2")
  let (kx, ky) = st.centre("card0_3")
  st.drag(kx, ky, cx, cy, steps=8)
  assert_true(st.has_text("Moved to Done"))
  let x_col2_b = bb_x(s.bounds("col0_2"))
  let x_card_b = bb_x(s.bounds("card0_3"))
  assert_true(x_card_b >= x_col2_b - 2.0)
  assert_true(st.ctrl("z", false))
  let x_card_c = bb_x(s.bounds("card0_3"))
  assert_true(x_card_c >= x_col0_a - 2.0 && x_card_c < x_col0_end_a)

  // Status dropdown menu via WIDGET_MENU and WIDGET_MENU_ITEM
  assert_true(st.click("view0_0"))
  assert_true(st.click("st0_3"))
  assert_true(s.bounds("stopt0_3_2") is Some(_))
  assert_true(st.click("stopt0_3_2"))
  assert_true(s.bounds("stopt0_3_2") is None)
  assert_true(st.has_text("7 tasks · 3 done"))

  // Search filters to results, result opens & selects block, BackSpace x7 clears
  assert_true(st.click("search"))
  st.type_text("glazing")
  assert_true(s.bounds("r0") is Some(_) && s.bounds("t0") is None)
  assert_true(st.has_text("Results") && st.has_text("Nothing matches") == false)
  assert_true(st.click("r0"))
  assert_true(s.markup().contains("sel=0:b") && s.markup().contains(";fi=-;"))
  assert_true(st.has_text("Order glazing clips for the greenhouse"))
  assert_true(st.click("search"))
  for i = 0; i < 7; i = i + 1 {
    assert_true(st.key("BackSpace"))
  }
  assert_true(s.bounds("r0") is None && s.bounds("t0") is Some(_))
  assert_eq(s.native_input_text("search"), Some(""))

  // Two Page editors side by side, Ctrl+click opens beside, Swap swaps
  assert_true(s.markup().contains("data-open0=\"0\"") && s.markup().contains("data-open1=\"5\""))
  let _ = s.key("", "Control", 2)
  assert_true(st.click("t3"))
  let _ = s.key_up("", "Control", 0)
  assert_true(s.markup().contains("data-open0=\"0\"") && s.markup().contains("data-open1=\"3\""))
  assert_true(st.has_text("Shelves") && !st.has_text("Twelve members at the Saturday work party"))
  assert_true(st.click("t6"))
  assert_true(s.markup().contains("data-open0=\"6\"") && s.markup().contains("data-open1=\"3\""))
  assert_true(st.has_text("Glut chutney") && st.has_text("Shelves"))
  assert_true(st.click("swap0"))
  assert_true(s.markup().contains("data-open0=\"3\"") && s.markup().contains("data-open1=\"6\""))
  s.free()

  // Fresh session: tree edge reorder, middle nesting, cycle guard, collapse, new page,
  // sidebar toggle, draggable split divider, maximize, split/join keys
  let s3 = bui_notes_app().mount_headless(width=1440, height=900, theme=demo_theme())
  let st3 = @demos.Story::new(s3, "_analysis/agent_bui_notes/wb_tree", 1440, 900)
  assert_true(bb_y(s3.bounds("t1")) < bb_y(s3.bounds("t6")))
  let (t0x, t0y, t0w, t0h) = st3.bounds("t0")
  let (t6x, t6y) = st3.centre("t6")
  st3.drag(t6x, t6y, t0x + t0w * 0.5, t0y + t0h * 0.15, steps=8)
  assert_true(st3.has_text("Moved “Recipes”"))
  assert_true(bb_y(s3.bounds("t6")) < bb_y(s3.bounds("t1")))

  let (t4x, t4y) = st3.centre("t4")
  let (t6x2, t6y2) = st3.centre("t6")
  st3.drag(t6x2, t6y2, t4x, t4y, steps=8)
  assert_true(s3.markup().contains(";p6=4;"))

  let (t1x, t1y) = st3.centre("t1")
  let (t2x, t2y) = st3.centre("t2")
  st3.drag(t1x, t1y, t2x, t2y, steps=8)
  assert_true(s3.markup().contains(";p1=-;"))

  assert_true(s3.bounds("t5") is Some(_))
  assert_true(st3.click("x4"))
  assert_true(s3.bounds("t5") is None)
  assert_true(st3.click("x4"))
  assert_true(s3.bounds("t5") is Some(_))

  assert_true(bb_w(s3.bounds("pane0")) == 466.0)
  assert_true(st3.click("props0"))
  assert_true(bb_w(s3.bounds("pane0")) == 716.0)
  assert_true(st3.click("props0"))
  assert_true(bb_w(s3.bounds("pane0")) == 466.0)

  assert_true(st3.click("new-page"))
  st3.type_text("Harvest plan")
  assert_true(st3.key("Return"))
  st3.type_text("First beans")
  assert_true(st3.has_text("Harvest plan") && st3.has_text("First beans"))
  assert_true(count_text_nodes(s3, "Harvest plan") >= 2)

  let px1 = bb_x(s3.bounds("pane1"))
  st3.drag_id("div-sep-2", 60.0, 0.0, steps=6)
  let px2 = bb_x(s3.bounds("pane1"))
  assert_true(px2 - px1 > 40.0)

  assert_true(st3.click("pane0"))
  assert_true(s3.key(" ", "space", 2))
  assert_true(s3.markup().contains("data-max=\""))
  assert_true(!s3.markup().contains("data-max=\"-\""))
  assert_true(s3.bounds("pane1") is None)
  assert_true(bb_w(s3.bounds("pane0")) == 1190.0)
  assert_true(st3.key("Escape"))
  assert_true(st3.key("Escape"))
  assert_true(s3.markup().contains("data-max=\"-\"") && s3.bounds("pane1") is Some(_))

  assert_true(s3.key("", "v", 6))
  assert_true(s3.markup().contains(";lv=4;") && s3.bounds("div-sep-10") is Some(_))
  assert_true(s3.key("", "j", 6))
  assert_true(s3.markup().contains(";lv=3;") && s3.bounds("div-sep-10") is None)
  s3.free()
  @kit.text_sync()
}
