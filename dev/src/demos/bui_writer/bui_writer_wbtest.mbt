// White-box tests for Folio pure document/layout/find/spelling logic and headless TEA UI.

fn wb_near(a : Double, b : Double, tol : Double) -> Bool {
  (a - b).abs() < tol
}

fn wb_key(
  key : String,
  ctrl? : Bool,
  shift? : Bool,
  text? : String
) -> @common.Keyboard {
  let t = text.unwrap_or("")
  @common.Keyboard::new(
    key=if t.length() > 0 { t } else { key },
    code=key,
    alt_key=false,
    ctrl_key=ctrl.unwrap_or(false),
    shift_key=shift.unwrap_or(false),
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

fn wb_char_fmt(p : Para, idx : Int) -> Fmt {
  let mut at = 0
  for r in p.runs {
    let n = char_count(r.text)
    if idx >= at && idx < at + n {
      return r.fmt
    }
    at = at + n
  }
  fmt_default()
}

fn wb_bold_chars_in(p : Para, a : Int, z : Int) -> Int {
  let mut at = 0
  let mut n = 0
  for r in p.runs {
    let len = char_count(r.text)
    let rs = at
    let re = at + len
    if r.fmt.bold {
      let lo = a.max(rs)
      let hi = z.min(re)
      if hi > lo {
        n = n + (hi - lo)
      }
    }
    at = at + len
  }
  n
}

fn wb_last_heading(d : Doc) -> Int {
  let mut res = 0
  for b = 0; b < d.blocks.length(); b = b + 1 {
    match doc_para(d, b) {
      Some(p) => if pstyle_heading(p.style) { res = b }
      None => ()
    }
  }
  res
}

fn wb_empty_doc() -> Doc {
  {
    blocks: [],
    margin_l: 2.54,
    margin_r: 2.54,
    landscape: false,
    spacing: 1.15,
    tint: 0xffffff,
    comments: [],
  }
}

fn wb_para_doc(p : Para) -> Doc {
  { ..wb_empty_doc(), blocks: [BPara(p)] }
}

fn wb_style_of(d : Doc, b : Int) -> PStyle {
  match doc_para(d, b) {
    Some(p) => p.style
    None => PStyle::Normal
  }
}

fn wb_align_of(d : Doc, b : Int) -> Align {
  match doc_para(d, b) {
    Some(p) => p.align
    None => Align::Left
  }
}

fn wb_level_of(d : Doc, b : Int) -> Int {
  match doc_para(d, b) {
    Some(p) => p.level
    None => 0
  }
}

fn wb_mount_tracked() -> (@ui.Session, Ref[Model], @demos.Story) {
  @ui.reset_runtime()
  let cur = Ref(init_model())
  let app = @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) {
      let (m2, cmd) = update(m, msg)
      cur.val = m2
      (m2, cmd)
    },
    subscriptions=subscriptions,
  )
  let sess = app.mount_headless(width=1440, height=900, theme=demo_theme())
  let st = @demos.Story::new(sess, "_analysis/agent_bui_writer/wb_sb", 1440, 900)
  (sess, cur, st)
}

test "writer doc runs selection formatting undo and split tree pure" {
  @ui.reset_runtime()
  let base : Para = {
    ..para_new(PStyle::Normal, ""),
    runs: [
      { text: "Hello ", fmt: fmt_default() },
      { text: "world", fmt: { ..fmt_default(), bold: true } },
      { text: " today", fmt: { ..fmt_default(), italic: true } },
    ],
  }
  assert_eq(para_len(base), 17)
  assert_eq(para_text(base), "Hello world today")
  let ins = para_insert(base, 11, "B", fmt_default())
  assert_eq(para_text(ins), "Hello worldB today")
  let del = para_delete(base, 4, 13)
  assert_eq(para_text(del), "Helloday")
  let messy : Para = {
    ..para_new(PStyle::Normal, ""),
    runs: [
      { text: "", fmt: { ..fmt_default(), under: true } },
      { text: "a", fmt: fmt_default() },
      { text: "b", fmt: fmt_default() },
    ],
  }
  let tidied = para_tidy(messy)
  assert_eq(tidied.runs.length(), 1)
  assert_eq(tidied.runs[0].text, "ab")

  // Formatting across run boundaries splits runs and preserves outside chars.
  let fmt_p = para_format(base, 3, 14, fn(f) { { ..f, italic: true } })
  assert_eq(para_text(fmt_p), para_text(base))
  for i = 0; i < para_len(fmt_p); i = i + 1 {
    let want_it = wb_char_fmt(base, i).italic || (i >= 3 && i < 14)
    assert_true(wb_char_fmt(fmt_p, i).italic == want_it)
    assert_true(wb_char_fmt(fmt_p, i).bold == wb_char_fmt(base, i).bold)
  }
  assert_true(wb_char_fmt(fmt_p, 8).bold)
  assert_eq(wb_bold_chars_in(fmt_p, 0, para_len(fmt_p)), 5)

  // Doc cross-paragraph delete and split style rules.
  let d0 = sample()
  assert_eq(d0.blocks.length(), 28)
  let (d1, meet) = doc_delete(d0, { b: 0, o: 4 }, { b: 2, o: 5 })
  assert_eq((meet.b, meet.o), (0, 4))
  assert_eq(d1.blocks.length(), d0.blocks.length() - 2)
  match doc_para(d1, 0) {
    Some(mp) => assert_true(para_text(mp).has_prefix("The "))
    None => assert_true(false)
  }
  assert_eq(d1.comments[0].block, 2)
  let (ds, npos) = doc_split(d0, { b: 0, o: 6 })
  assert_eq((npos.b, npos.o), (1, 0))
  assert_true(wb_style_of(ds, 1) == PStyle::Normal)
  let (di, endp) = doc_insert_text(d0, { b: 3, o: 9 }, "\nNew para", fmt_default())
  assert_eq((endp.b, endp.o), (4, 8))
  match doc_para(di, 4) {
    Some(np) => assert_eq(para_text(np), "New para")
    None => assert_true(false)
  }

  // Model history, pending format on collapsed caret, list indent, keys.
  let m0 = init_model()
  assert_eq((m0.caret.b, m0.caret.o), (2, 0))
  let m1 = type_text_m(m0, "Ab")
  match doc_para(m1.doc, 2) {
    Some(p) => assert_true(para_text(p).has_prefix("AbThis report"))
    None => assert_true(false)
  }
  let m2 = do_undo(m1, true)
  assert_true(m2.doc == m0.doc)
  assert_eq(m2.status, "Undone")
  let m3 = do_undo(m2, false)
  assert_true(m3.doc == m1.doc)
  assert_eq(m3.status, "Redone")

  // Shortcut matrix: Ctrl+1/2/0 styles, alignment keys, Tab list levels, page break.
  let (m4, _) = handle_key_model(m0, wb_key("1", ctrl=true))
  assert_true(wb_style_of(m4.doc, 2) == PStyle::H1)
  let (m5, _) = handle_key_model(m4, wb_key("0", ctrl=true))
  assert_true(wb_style_of(m5.doc, 2) == PStyle::Normal)
  let (mc, _) = handle_key_model(m0, wb_key("e", ctrl=true))
  assert_true(wb_align_of(mc.doc, 2) == Align::Center)
  let (mr, _) = handle_key_model(mc, wb_key("r", ctrl=true))
  assert_true(wb_align_of(mr.doc, 2) == Align::Right)
  let (mj, _) = handle_key_model(mr, wb_key("j", ctrl=true))
  assert_true(wb_align_of(mj.doc, 2) == Align::Justify)
  let (mpb, _) = handle_key_model(m0, wb_key("Return", ctrl=true))
  assert_eq(mpb.status, "Page break")
  let l_after_pb = layout_doc(mpb.doc, 1.0)
  assert_eq(pos_on_page(l_after_pb, 2), 0)
  assert_eq(pos_on_page(l_after_pb, 3), 1)
  let mli = { ..m0, caret: { b: 5, o: 2 }, anchor: { b: 5, o: 2 } }
  let (mlt, _) = handle_key_model(mli, wb_key("Tab"))
  assert_eq(wb_level_of(mlt.doc, 5), 1)
  let (mls, _) = handle_key_model(mlt, wb_key("Tab", shift=true))
  assert_eq(wb_level_of(mls.doc, 5), 0)
  // Up/Down move by paragraph stepping over tables (block 15 is a table).
  let md0 = { ..m0, caret: { b: 14, o: 3 }, anchor: { b: 14, o: 3 } }
  let (md1, _) = handle_key_model(md0, wb_key("Down"))
  assert_eq((md1.caret.b, md1.caret.o), (16, 3))
  let (md2, _) = handle_key_model(md1, wb_key("Up"))
  assert_eq((md2.caret.b, md2.caret.o), (14, 3))

  // Split tree pure transforms and Ctrl+Space maximize.
  let ms0 = init_model()
  let (ms1, _) = update(ms0, SplitAreaMsg(0, true))
  assert_eq(area_rects(ms1).length(), 3)
  let (ms2, _) = update(ms1, JoinAreaMsg(0))
  assert_eq(area_rects(ms2).length(), 2)
  let (ms3, _) = handle_key_model(ms0, wb_key("space", ctrl=true))
  assert_true(ms3.maximized == Some(1))
  assert_eq(area_rects(ms3).length(), 1)
  let (ms4, _) = handle_key_model(ms3, wb_key("space", ctrl=true))
  assert_true(ms4.maximized is None)

  let session = writer_app().mount_headless(width=320, height=240, theme=demo_theme())
  session.free()
  @kit.text_sync()
}

test "writer layout pagination alignment hit_pos ruler pure" {
  @ui.reset_runtime()
  let doc = sample()
  let l0 = layout_doc(doc, 1.0)
  assert_true(l0.pages.length() >= 2)
  assert_true(wb_near(l0.page_w, 21.0 * CM, 0.01))
  for b = 0; b < doc.blocks.length(); b = b + 1 {
    match doc_para(doc, b) {
      Some(p) => {
        let bb = l0.blocks[b]
        assert_eq(bb.b, b)
        assert_true(!bb.is_table)
        let mut expect_off = 0
        for li = bb.line0; li < bb.line1; li = li + 1 {
          let l = l0.lines[li]
          assert_eq(l.start, expect_off)
          expect_off = l.end
        }
        assert_eq(expect_off, para_len(p))
      }
      None => assert_true(l0.blocks[b].is_table)
    }
  }
  // Explicit page_break starts a new page; no-break doc stays on one page.
  let small_d : Doc = {
    ..wb_empty_doc(),
    blocks: [
      BPara(para_new(PStyle::Normal, "First page paragraph")),
      BPara({ ..para_new(PStyle::Normal, "Second page forced"), page_break: true }),
    ],
  }
  assert_eq(layout_doc(small_d, 1.0).pages.length(), 2)
  let no_break : Doc = {
    ..wb_empty_doc(),
    blocks: [BPara(para_new(PStyle::Normal, "One")), BPara(para_new(PStyle::Normal, "Two"))],
  }
  assert_eq(layout_doc(no_break, 1.0).pages.length(), 1)

  // Long document produces >1 pages.
  assert_true(layout_doc(sample(), 1.0).pages.length() > 1)

  // Narrower margins -> wider content column; alignment moves line x.
  let d_wide = { ..doc, margin_l: 1.0, margin_r: 1.0 }
  let l_wide = layout_doc(d_wide, 1.0)
  assert_true(l_wide.content_w > l0.content_w + 100.0)
  assert_true(wb_near(l_wide.content_left, 1.0 * CM, 0.01))
  let pa = { ..para_new(PStyle::Normal, "Short line"), align: Align::Left }
  let pc = { ..pa, align: Align::Center }
  let pr = { ..pa, align: Align::Right }
  let lx = layout_doc(wb_para_doc(pa), 1.0).lines[0].x0
  let cx = layout_doc(wb_para_doc(pc), 1.0).lines[0].x0
  let rx = layout_doc(wb_para_doc(pr), 1.0).lines[0].x0
  assert_true(lx < cx && cx < rx)

  // First-line indent shifts only the first line's start x by first * CM * zoom.
  let pfi = { ..para_new(PStyle::Normal, "alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu nu xi omicron pi rho sigma tau upsilon phi chi psi omega"), first: 1.5 }
  let lfi = layout_doc(wb_para_doc(pfi), 1.0)
  let bb0 = lfi.blocks[0]
  assert_true(bb0.line1 - bb0.line0 >= 2)
  let l_first = lfi.lines[bb0.line0]
  let l_second = lfi.lines[bb0.line0 + 1]
  assert_true(wb_near(l_first.x0 - l_second.x0, 1.5 * CM, 0.01))

  // Ruler pure conversion: left margin, right margin and first indent snap to 0.25cm.
  let rx0 = 50.0
  let d_rm = ruler_to_doc(doc, Mark::RightMargin, rx0 + 18.0 * CM, rx0, 1.0, 2)
  assert_true(wb_near(d_rm.margin_r, 3.0, 0.001))
  let d_lm = ruler_to_doc(doc, Mark::LeftMargin, rx0 + 1.25 * CM, rx0, 1.0, 2)
  assert_true(wb_near(d_lm.margin_l, 1.25, 0.001))
  let d_fi = ruler_to_doc(doc, Mark::First, rx0 + (doc.margin_l + 0.75) * CM, rx0, 1.0, 2)
  assert_true(wb_near(d_fi.margin_l, doc.margin_l, 0.001))
  match doc_para(d_fi, 2) {
    Some(p) => assert_true(wb_near(p.first, 0.75, 0.001))
    None => assert_true(false)
  }

  // hit_pos is inverse of layout glyph positions for offsets inside lines.
  let bb4 = l0.blocks[4]
  let l_first4 = l0.lines[bb4.line0]
  let seg0 = l_first4.segs[0]
  assert_true(seg0.vis_n >= 2)
  let o_target = seg0.start + 1
  let xa = line_x_at(l_first4, o_target)
  let xb = line_x_at(l_first4, o_target + 1)
  let hy = l_first4.y + l_first4.h / 2.0
  let hit_l = hit_pos_in_page(l0, doc, l_first4.page, xa * 0.75 + xb * 0.25, hy)
  let hit_r = hit_pos_in_page(l0, doc, l_first4.page, xa * 0.25 + xb * 0.75, hy)
  assert_eq((hit_l.b, hit_l.o), (4, o_target))
  assert_eq((hit_r.b, hit_r.o), (4, o_target + 1))

  // Zoom scales page pixel width proportionally.
  let lz = layout_doc(doc, 0.6)
  assert_true(wb_near(lz.page_w, l0.page_w * 0.6, 0.01))

  let session = writer_app().mount_headless(width=320, height=240, theme=demo_theme())
  session.free()
  @kit.text_sync()
}

test "writer markdown find replace spelling words pure" {
  @ui.reset_runtime()
  let d = sample()
  let md = doc_markdown(d)
  assert_true(md.contains("# The Saltmarsh Light\n"))
  assert_true(md.contains("## Restoration report, spring season"))
  assert_true(md.contains("# 1. Survey"))
  assert_true(md.contains("## Next steps"))
  assert_true(md.contains("| Stage | Weeks | Crew |"))
  assert_true(md.contains("|---|---|---|"))
  assert_true(md.contains("| Scaffold | 2 | 4 |"))
  assert_true(md.contains("> A lighthouse is a promise kept in the dark"))
  assert_true(md.contains("```\nflash: 2 x 0.3 s every 10 s, range 18 nmi\n```"))
  assert_true(md.contains("- Lantern glazing: 14 of 24 panes cracked or clouded"))
  assert_true(md.contains("1. Scaffold and weather-proof the lantern"))
  assert_true(md.contains("2. Strip and treat the gallery steel"))

  let bp : Para = {
    ..para_new(PStyle::Normal, ""),
    runs: [
      { text: "B", fmt: { ..fmt_default(), bold: true } },
      { text: "I", fmt: { ..fmt_default(), italic: true } },
      { text: "BI", fmt: { ..fmt_default(), bold: true, italic: true } },
    ],
  }
  let bmd = doc_markdown(wb_para_doc(bp))
  assert_eq(bmd, "**B**" + "*I*" + "***BI***\n\n")

  let hits = doc_find(d, "light", false)
  assert_eq(hits.length(), 6)
  assert_eq(hits[0], (0, 14, 19))
  let cs_hits = doc_find(d, "light", true)
  assert_true(cs_hits.length() < hits.length())
  let non_ov = doc_find(wb_para_doc(para_new(PStyle::Normal, "aaaa")), "aa", false)
  assert_eq(non_ov.length(), 2)

  let (r1, c1) = replace_doc_matches(d, "light", false, "lamp", false, 0)
  assert_eq(c1, 1)
  assert_eq(doc_find(r1, "light", false).length(), 5)
  assert_eq(doc_find(r1, "lamp", false).length(), 1)
  let (ra, ca) = replace_doc_matches(d, "light", false, "lamp", true, 0)
  assert_eq(ca, 6)
  assert_eq(doc_find(ra, "light", false).length(), 0)
  assert_eq(doc_find(ra, "lamp", false).length(), 6)
  match doc_para(ra, 0) {
    Some(p0) => assert_true(para_text(p0).contains("Saltmarsh lamp"))
    None => assert_true(false)
  }

  assert_eq(doc_typo_count(d), 6)
  assert_eq(para_typo_ranges(para_new(PStyle::Normal, "Teh survey wich"), true).length(), 2)
  let (df, nfix) = fix_doc_spelling(d)
  assert_eq(nfix, 6)
  assert_eq(doc_typo_count(df), 0)
  let (dcap, _) = fix_doc_spelling(wb_para_doc(para_new(PStyle::Normal, "Teh teh recieve")))
  assert_eq(doc_typo_count(dcap), 0)
  match doc_para(dcap, 0) {
    Some(p) => assert_eq(para_text(p), "The the receive")
    None => assert_true(false)
  }

  let wc_doc : Doc = {
    ..wb_empty_doc(),
    blocks: [BPara(para_new(PStyle::Normal, "one two three")), BTable({ cols: 2, cells: ["four", "five six"] })],
  }
  assert_eq(doc_words(wc_doc), (6, 25))

  let session = writer_app().mount_headless(width=320, height=240, theme=demo_theme())
  session.free()
  @kit.text_sync()
}

test "writer headless editing shortcuts selection ruler undo" {
  let (sess, cur, s) = wb_mount_tracked()
  assert_eq(cur.val.doc.blocks.length(), 28)
  assert_eq(cur.val.status, "Ready")

  let w0 = s.bounds("w2_0")
  let _ = s.click_at(w0.0 + 1.0, w0.1 + w0.3 / 2.0)
  assert_eq((cur.val.caret.b, cur.val.caret.o), (2, 0))
  s.type_text("Hi ")
  match doc_para(cur.val.doc, 2) {
    Some(p) => assert_true(para_text(p).has_prefix("Hi This report follows"))
    None => assert_true(false)
  }

  // Double-click word -> Ctrl+B bold -> canvas pixels change -> Ctrl+Z restores -> Ctrl+Y redoes.
  let toks2 = match doc_para(cur.val.doc, 2) {
    Some(p) => word_tokens(p)
    None => []
  }
  let mut pick_id = "w2_0"
  for t in toks2 {
    if t.start >= 15 {
      pick_id = "w2_" + t.start.to_string()
      break
    }
  }
  let (x, y) = s.centre(pick_id)
  let _ = s.click_at(x, y)
  let _ = s.click_at(x, y)
  let (sa, sz) = sel_range(cur.val)
  assert_true(pos_cmp(sa, sz) != 0)
  assert_true(sa.b == 2 && sz.b == 2)
  let px_before = sess.pixels().unwrap()
  let doc_before_b = cur.val.doc
  let _ = s.ctrl("b", false)
  let m_bold = cur.val
  match doc_para(m_bold.doc, 2) {
    Some(p) => assert_true(wb_bold_chars_in(p, sa.o, sz.o) == sz.o - sa.o)
    None => assert_true(false)
  }
  let px_after = sess.pixels().unwrap()
  let mut diff_px = 0
  for i = 0; i + 2 < px_before.length(); i = i + 4 {
    if px_before[i] != px_after[i] || px_before[i + 1] != px_after[i + 1] || px_before[i + 2] != px_after[i + 2] {
      diff_px = diff_px + 1
    }
  }
  assert_true(diff_px > 50)
  let _ = s.ctrl("z", false)
  assert_eq(cur.val.status, "Undone")
  assert_true(cur.val.doc == doc_before_b)
  let _ = s.ctrl("y", false)
  assert_eq(cur.val.status, "Redone")
  assert_true(cur.val.doc == m_bold.doc)

  // Single click after Ctrl+Shift+Right must collapse selection (no latched shift).
  let _ = s.session().key("", "Right", 3)
  let _ = s.click("w4_0")
  assert_eq(cur.val.caret.b, 4)
  assert_true(pos_cmp(cur.val.caret, cur.val.anchor) == 0)
  let _ = s.ctrl("2", false)
  assert_true(wb_style_of(cur.val.doc, 4) == PStyle::H2)
  let _ = s.ctrl("e", false)
  assert_true(wb_align_of(cur.val.doc, 4) == Align::Center)
  let _ = s.ctrl("0", false)
  assert_true(wb_style_of(cur.val.doc, 4) == PStyle::Normal)
  let _ = s.ctrl("l", false)
  assert_true(wb_align_of(cur.val.doc, 4) == Align::Left)

  // Drag select within block 10 only.
  let (ax, ay) = s.centre("w10_0")
  let (bx, by) = s.centre("w10_45")
  s.drag(ax, ay, bx, by)
  let (da, dz) = sel_range(cur.val)
  assert_eq(da.b, 10)
  assert_eq(dz.b, 10)
  assert_true(dz.o - da.o > 20)
  assert_true(!cur.val.dragging)

  // Triple click at a point selects whole paragraph.
  let (tx, ty) = s.centre("w10_45")
  let _ = s.click_at(tx, ty)
  let _ = s.click_at(tx, ty)
  let _ = s.click_at(tx, ty)
  assert_eq(cur.val.caret.b, 10)
  assert_eq(cur.val.anchor.o, 0)
  assert_eq(cur.val.caret.o, doc_len_of(cur.val.doc, 10))

  // Internal clipboard Ctrl+C then collapse caret and Ctrl+V pastes a copy.
  let _ = s.ctrl("c", false)
  let clip = cur.val.clipboard
  assert_true(char_count(clip) > 10)
  let before_len = doc_len_of(cur.val.doc, 10)
  let _ = s.key("Right")
  let _ = s.ctrl("v", false)
  assert_eq(doc_len_of(cur.val.doc, 10), before_len + char_count(clip))

  // Ruler right margin marker drag updates margin_r.
  let mr0 = cur.val.doc.margin_r
  let (pb, rb) = match (sess.bounds("page0"), sess.bounds("ruler")) {
    (Some(a), Some(b)) => (a, b)
    _ => abort("page0/ruler bounds missing")
  }
  let rm_x = pb.0 + pb.2 - cur.val.doc.margin_r * CM * cur.val.zoom
  let rm_y = rb.1 + rb.3 - 5.0
  s.drag(rm_x, rm_y, rm_x - 40.0, rm_y, steps=5)
  assert_true(cur.val.doc.margin_r != mr0)
  assert_true(cur.val.ruler_drag is None)

  // Number field WIDGET_NUMBER scrub drag updates pending font size at collapsed caret.
  let sb_b = s.bounds("size")
  s.drag(sb_b.0 + sb_b.2 / 2.0, sb_b.1 + 10.0, sb_b.0 + sb_b.2 / 2.0 + 24.0, sb_b.1 + 10.0, steps=4)
  match cur.val.pending {
    Some(pf) => assert_true(pf.size >= 6)
    None => assert_true(false)
  }

  sess.free()
  @kit.text_sync()
}

test "writer headless tabs find comments zoom jump export split" {
  let (sess, cur, s) = wb_mount_tracked()

  assert_true(s.click("tab-insert"))
  assert_true(cur.val.tab == Tab::Insert)
  assert_true(s.has_text("Table"))
  assert_true(s.click("ins-table"))
  assert_eq(cur.val.doc.blocks.length(), 30)
  assert_true(cur.val.status.contains("Inserted a 3 x 3 table"))
  let tbl_b = cur.val.caret.b - 1
  let c0_id = "c" + tbl_b.to_string() + "_0"
  assert_eq(sess.native_input_text(c0_id), Some("Column 1"))
  assert_true(s.click("addrow" + tbl_b.to_string()))
  match doc_block_table(cur.val.doc, tbl_b) {
    Some(t) => assert_eq(t.cells.length(), 12)
    None => assert_true(false)
  }

  assert_true(s.click("tab-layout"))
  assert_true(cur.val.tab == Tab::Layout)
  assert_true(s.has_text("Orientation"))
  assert_true(s.has_text("Line spacing"))
  assert_true(sess.bounds("ruler") is Some(_))
  assert_true(s.click("ruler-on"))
  assert_true(!cur.val.ruler)
  assert_true(sess.bounds("ruler") is None)
  assert_true(s.click("ruler-on"))
  assert_true(cur.val.ruler)

  assert_true(s.click("tab-review"))
  assert_true(cur.val.tab == Tab::Review)
  assert_true(!s.has_text("Line spacing"))
  assert_true(sess.bounds("export") is Some(_))
  assert_true(s.click("spell"))
  assert_true(cur.val.spelling)
  let _ = s.ctrl("f", false)
  assert_true(cur.val.side == Side::Find)
  assert_true(sess.bounds("find") is Some(_))
  assert_true(s.click("find"))
  s.type_text("light")
  assert_eq(cur.val.query, "light")
  assert_true(s.has_text("1 of 6"))
  assert_eq(cur.val.status, "Match 1 of 6")
  assert_true(s.click("next"))
  assert_eq(cur.val.current, 1)
  assert_eq(cur.val.status, "Match 2 of 6")
  assert_true(s.click("with"))
  s.type_text("lamp")
  assert_eq(cur.val.with_text, "lamp")
  assert_true(s.click("replace-all"))
  assert_eq(cur.val.status, "Replaced 6")
  assert_eq(doc_find(cur.val.doc, "light", false).length(), 0)
  assert_eq(doc_find(cur.val.doc, "lamp", false).length(), 6)
  let _ = s.key("Escape")
  assert_true(cur.val.side == Side::Closed)
  assert_true(sess.bounds("find") is None)

  assert_true(s.click("open-notes"))
  assert_true(cur.val.side == Side::Comments)
  assert_true(s.has_text("Comments \u{00b7} 1"))
  assert_true(s.click("draft"))
  s.type_text("Nice")
  assert_eq(cur.val.draft, "Nice")
  assert_true(s.click("post"))
  assert_eq(cur.val.doc.comments.length(), 2)
  assert_eq(cur.val.status, "Comment posted")
  assert_eq(cur.val.draft, "")
  assert_true(sess.bounds("resolve0") is Some(_))
  assert_true(s.click("resolve0"))
  assert_eq(cur.val.doc.comments.length(), 1)
  assert_eq(cur.val.status, "Comment resolved")

  assert_true(s.click("fix-all"))
  assert_eq(cur.val.status, "Fixed 6 spellings")
  assert_eq(doc_typo_count(cur.val.doc), 0)
  assert_true(s.has_text("No spelling issues"))

  let w_before = s.bounds("page0").2
  let (zx, zy, zw, _zh) = s.bounds("zoom")
  s.drag(zx + zw * 0.5, zy + 8.0, zx + zw * 0.15, zy + 8.0, steps=6)
  assert_true(!wb_near(cur.val.zoom, 1.0, 0.001))
  let w_after = s.bounds("page0").2
  assert_true(!wb_near(w_after, w_before, 1.0))
  assert_true(wb_near(w_after, page_w_of(cur.val), 0.5))

  let _ = s.click("w0_0")
  let _ = s.ctrl("Home", false)
  assert_true(wb_near(cur.val.scroll_y, 0.0, 0.5))
  let last_b = wb_last_heading(cur.val.doc)
  let nav_id = "nav" + last_b.to_string()
  assert_true(sess.bounds(nav_id) is Some(_))
  assert_true(s.click(nav_id))
  assert_eq((cur.val.caret.b, cur.val.caret.o), (last_b, 0))
  assert_true(cur.val.scroll_y > 0.0)

  assert_true(s.click("export"))
  assert_eq(cur.val.export_count, 1)
  assert_true(cur.val.last_export.length() > 100)
  assert_true(cur.val.last_export.contains("# "))
  assert_true(cur.val.last_export.contains("|---|"))
  assert_eq(cur.val.status, "Exported to /tmp/folio-export.md")
  assert_true(s.has_text("Exported to /tmp/folio-export.md"))

  let _ = s.session().key("", "space", 2)
  assert_true(cur.val.maximized is Some(_))
  assert_eq(area_rects(cur.val).length(), 1)
  let _ = s.session().key("", "space", 2)
  assert_true(cur.val.maximized is None)
  assert_true(s.click("split-0"))
  assert_eq(area_rects(cur.val).length(), 3)
  assert_true(s.click("join-0"))
  assert_eq(area_rects(cur.val).length(), 2)

  sess.free()
  @kit.text_sync()
}
