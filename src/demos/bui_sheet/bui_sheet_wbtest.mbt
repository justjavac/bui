// White-box tests for BUI Sheet formula engine, pure state machine and headless TEA UI.

fn near(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.000001
}

fn assert_near(a : Double, b : Double) -> Unit raise {
  assert_true(near(a, b))
}

fn expect_num(v : Val, b : Double) -> Unit raise {
  match v {
    ValNum(n) => assert_near(n, b)
    other => assert_eq(val_text(other), "<expected number " + b.to_string() + ">")
  }
}

fn expect_text(v : Val, s : String) -> Unit raise {
  assert_eq(val_text(v), s)
}

fn cells_book(pairs : Array[(String, String)]) -> Book {
  let mut sh = sheet_new("Main")
  for p in pairs {
    match parse_ref(p.0) {
      Some((r, c, _, _)) => sh = sheet_with_raw(sh, r, c, p.1)
      None => ()
    }
  }
  { sheets: [sh] }
}

fn eval_at(book : Book, s : Int, r : Int, c : Int, raw : String) -> Val {
  let b = book_with_raw(book, s, r, c, raw)
  let comp = compute_book(b)
  computed_at(comp, s, r, c)
}

fn eval_expr(src : String) -> Val {
  eval_at({ sheets: [sheet_new("S")] }, 0, 199, 25, src)
}

fn after_label(texts : Array[String], label : String) -> String {
  for i = 0; i + 1 < texts.length(); i = i + 1 {
    if texts[i] == label {
      return texts[i + 1]
    }
  }
  "<missing " + label + ">"
}

fn count_str(texts : Array[String], s : String) -> Int {
  let mut n = 0
  for t in texts {
    if t == s {
      n = n + 1
    }
  }
  n
}

test "formula syntax precedence refs ranges and percent" {
  @ui.reset_runtime()
  // arithmetic precedence, associativity and unary operators (upstream order)
  expect_num(eval_expr("=2+3*4"), 14.0)
  expect_num(eval_expr("=(2+3)*4"), 20.0)
  expect_num(eval_expr("=10-2-3"), 5.0)
  expect_num(eval_expr("=2^3"), 8.0)
  // upstream pow is left-associative and unary minus binds tighter than ^
  expect_num(eval_expr("=2^3^2"), 64.0)
  expect_num(eval_expr("=-2^2"), 4.0)
  expect_num(eval_expr("=2^-2"), 0.25)
  expect_num(eval_expr("=+5- -3"), 8.0)
  // % is postfix percentage (divide by 100), not modulo
  expect_num(eval_expr("=50%"), 0.5)
  expect_num(eval_expr("=-50%"), -0.5)
  expect_num(eval_expr("=200*10%"), 20.0)
  expect_num(eval_expr("=25%%"), 0.0025)
  // string concatenation &
  expect_text(eval_expr("=\"Total: \" & 12.5"), "Total: 12.5")
  expect_text(eval_expr("=TRUE & \"/\" & FALSE"), "TRUE/FALSE")
  expect_text(eval_expr("=\"a\" & \"\" & \"b\""), "ab")
  // comparisons (= <> < > <= >=)
  expect_text(eval_expr("=3>2"), "TRUE")
  expect_text(eval_expr("=3<2"), "FALSE")
  expect_text(eval_expr("=\"b\"<>\"B\""), "FALSE")
  expect_text(eval_expr("=\"10\"=10"), "TRUE")
  expect_text(eval_expr("=3<=3"), "TRUE")
  expect_text(eval_expr("=3>=4"), "FALSE")

  // $ absolute / relative flags and cell address helpers
  assert_eq(parse_ref("$B$12"), Some((11, 1, true, true)))
  assert_eq(parse_ref("$A1"), Some((0, 0, false, true)))
  assert_eq(parse_ref("A$1"), Some((0, 0, true, false)))
  assert_eq(parse_ref("A200"), Some((199, 0, false, false)))
  assert_true(parse_ref("A201") is None)
  assert_true(parse_ref("AA1") is None)
  assert_true(parse_ref("B0") is None)
  assert_eq(col_name(0), "A")
  assert_eq(col_name(25), "Z")
  assert_eq(addr((11, 1)), "B12")

  let b = cells_book([
    ("A1", "10"), ("B1", "20"), ("B2", "2"), ("B3", "4"), ("B4", "6"),
    ("B5", "8"), ("B6", "10"), ("C2", "5"),
  ])
  expect_num(eval_at(b, 0, 20, 20, "=$A$1+$A1+A$1+A1"), 40.0)
  expect_num(eval_at(b, 0, 20, 20, "=SUM(B2:B6)"), 30.0)
  expect_num(eval_at(b, 0, 20, 20, "=SUM(B6:B2)"), 30.0)
  expect_num(eval_at(b, 0, 20, 20, "=B2:C6"), 2.0) // bare range yields top-left cell
  expect_num(eval_at(b, 0, 20, 20, "=Z199"), 0.0) // empty ref formula -> 0
  assert_true(computed_at(compute_book(b), 0, 150, 20) is ValEmpty)

  // cross-sheet refs and cross-sheet ranges
  let main_sh = sheet_with_raw(sheet_new("Main"), 0, 0, "1")
  let mut sales_sh = sheet_new("Sales")
  for r = 0; r < 10; r = r + 1 {
    sales_sh = sheet_with_raw(sales_sh, r, 0, (r + 1).to_string())
  }
  sales_sh = sheet_with_raw(sales_sh, 1, 1, "42") // Sales!B2
  let cb : Book = { sheets: [main_sh, sales_sh] }
  expect_num(eval_at(cb, 0, 10, 10, "=Sales!B2*2"), 84.0)
  expect_num(eval_at(cb, 0, 10, 10, "=SUM(Sales!A1:A10)"), 55.0)
  expect_num(eval_at(cb, 0, 10, 10, "=sum(sales!a1:b2)"), 45.0) // single sheet prefix on range

  // typed literal numbers, booleans and text in non-formula cells
  assert_eq(val_text(eval_at(cells_book([]), 0, 0, 0, "1,200")), "1200")
  expect_num(eval_at(cells_book([]), 0, 0, 0, "$45.50"), 45.5)
  expect_num(eval_at(cells_book([]), 0, 0, 0, "12%"), 0.12)
  assert_eq(val_text(eval_at(cells_book([]), 0, 0, 0, "true")), "TRUE")
  assert_eq(val_text(eval_at(cells_book([]), 0, 0, 0, "abc")), "abc")
  @ui.reset_runtime()
}

test "formula all functions exact values and lazy IF" {
  @ui.reset_runtime()
  let b = cells_book([
    ("A1", "1"), ("A2", "2"), ("A3", "3"), ("A4", "4"), ("A5", "5"),
    ("B1", "hello"), ("B3", "TRUE"), ("C1", "-4.5"),
  ])
  let ev = fn(src : String) -> Val { eval_at(b, 0, 190, 25, src) }
  expect_num(ev("=SUM(A1:A5)"), 15.0)
  expect_num(ev("=SUM(A1:A5, 10)"), 25.0)
  expect_num(ev("=SUM(A1, B1, 3)"), 4.0) // text skipped by numbers()
  expect_num(ev("=SUM(TRUE, FALSE)"), 1.0) // bools counted as 1/0 in numbers()
  expect_num(ev("=sum(1;2;3)"), 6.0) // lowercase fn and semicolon arg separator

  expect_num(ev("=AVERAGE(A1:A5)"), 3.0)
  expect_text(ev("=AVERAGE(C10:C12)"), "#DIV/0!")
  expect_text(ev("=AVERAGE(\"t\")"), "#DIV/0!")

  expect_num(ev("=MIN(A1:A5)"), 1.0)
  expect_num(ev("=MAX(A1:A5)"), 5.0)
  expect_num(ev("=MIN()"), 0.0)
  expect_num(ev("=MAX()"), 0.0)
  expect_num(ev("=MIN(C10:C12)"), 0.0)
  expect_num(ev("=COUNT(A1:A5, \"a\", TRUE)"), 6.0) // numbers() includes bools, skips text

  expect_text(ev("=IF(1>0, \"yes\", \"no\")"), "yes")
  expect_text(ev("=IF(0, \"yes\", \"no\")"), "no")
  expect_num(ev("=IF(TRUE, 7, 1/0)"), 7.0) // lazy true branch
  expect_num(ev("=IF(FALSE, 1/0, 42)"), 42.0) // lazy false branch
  expect_text(ev("=IF(1)"), "TRUE")
  expect_text(ev("=IF(0)"), "FALSE")
  expect_text(ev("=IF()"), "#VALUE!")

  expect_num(ev("=ROUND(123.456, 2)"), 123.46)
  expect_num(ev("=ROUND(2.5, 0)"), 3.0) // half away from zero
  expect_num(ev("=ROUND(-2.5, 0)"), -3.0)
  expect_num(ev("=ROUND(12.345)"), 12.0) // default decimals 0
  expect_num(ev("=ROUND(12345, -2)"), 12300.0)
  expect_num(ev("=ABS(-4.5)"), 4.5)
  expect_num(ev("=ABS()"), 0.0)
  expect_num(ev("=SQRT(9)"), 3.0)
  expect_text(ev("=SQRT(-1)"), "#NUM!")

  expect_text(ev("=AND(TRUE, 1, \"a\")"), "TRUE")
  expect_text(ev("=AND(TRUE, 0)"), "FALSE")
  expect_text(ev("=AND()"), "TRUE")
  expect_text(ev("=OR(FALSE, 0)"), "FALSE")
  expect_text(ev("=OR(0, \"x\")"), "TRUE")
  expect_text(ev("=OR()"), "FALSE")
  expect_num(ev("=PI()"), @math.PI)
  assert_near(@math.PI, 3.141592653589793)

  // show formatting: General, grouped, Currency, Percent
  assert_eq(general(1234.5), "1234.5")
  assert_eq(general(1.25), "1.25")
  assert_eq(general(1000.0), "1000")
  assert_eq(general(0.000000001), "0.000000001")
  assert_eq(grouped(1234567.891, 2), "1,234,567.89")
  assert_eq(grouped(-1234.5, 1), "-1,234.5")
  let cf = { ..default_fmt(), num: NumCurrency, decimals: 2 }
  assert_eq(show_val(ValNum(-1234.5), cf), "-$1,234.50")
  let pf = { ..default_fmt(), num: NumPercent, decimals: 1 }
  assert_eq(show_val(ValNum(0.2914), pf), "29.1%")
  @ui.reset_runtime()
}

test "formula five error kinds propagation cycles and determinism" {
  @ui.reset_runtime()
  // #DIV/0!
  expect_text(eval_expr("=1/0"), "#DIV/0!")
  expect_text(eval_expr("=5/(3-3)"), "#DIV/0!")
  expect_text(eval_expr("=1/0+5"), "#DIV/0!")
  // #NAME? unknown functions / identifiers
  expect_text(eval_expr("=NOPE(2)"), "#NAME?")
  expect_text(eval_expr("=NOPE(1)"), "#NAME?")
  expect_text(eval_expr("=UNKNOWN"), "#NAME?")
  expect_text(eval_expr("=PI"), "#NAME?") // bare PI without () is not a ref -> #NAME?
  // #VALUE! type mismatch
  expect_text(eval_expr("=\"abc\"+2"), "#VALUE!")
  expect_text(eval_expr("=ROUND(\"xyz\", 1)"), "#VALUE!")
  let vb = cells_book([("A1", "abc"), ("B1", "2")])
  expect_text(eval_at(vb, 0, 5, 5, "=A1*3"), "#VALUE!")
  // #REF! invalid sheet-qualified ref, missing sheet, bad range end
  expect_text(eval_expr("=Ghost!B2"), "#REF!")
  expect_text(eval_expr("=Sales!A201"), "#REF!") // sheet-qualified ref checked by reference()
  expect_text(eval_expr("=SUM(A1:A201)"), "#REF!") // range end invalid -> #REF!

  // Error priority: left operand error wins (evaluated & checked first)
  let eb = cells_book([("A1", "=1/0"), ("B1", "=NOPE(1)")])
  expect_text(eval_at(eb, 0, 10, 10, "=A1+B1"), "#DIV/0!")
  expect_text(eval_at(eb, 0, 10, 10, "=B1+A1"), "#NAME?")

  // #CYCLE! two-cell mutual reference
  let c2 = cells_book([("A1", "=B1"), ("B1", "=A1"), ("C1", "=A1+10"), ("D1", "=5+5")])
  let v2 = compute_book(c2)
  assert_true(computed_at(v2, 0, 0, 0) == ValErr("#CYCLE!"))
  assert_true(computed_at(v2, 0, 0, 1) == ValErr("#CYCLE!"))
  assert_true(computed_at(v2, 0, 0, 2) == ValErr("#CYCLE!")) // depends on cycle
  assert_true(computed_at(v2, 0, 0, 3) == ValNum(10.0)) // unrelated normal cell unaffected
  assert_true(compute_book(c2) == v2) // deterministic memoization

  // 3-cycle indirect + self-cycle + lazy IF avoiding cycle
  let c3 = cells_book([
    ("A1", "=B1"), ("B1", "=C1"), ("C1", "=A1"),
    ("D1", "=D1"), ("E1", "=IF(FALSE, A1, 99)"), ("F1", "=SUM(2,3)"),
  ])
  let v3 = compute_book(c3)
  for col in [0, 1, 2, 3] {
    assert_true(computed_at(v3, 0, 0, col) == ValErr("#CYCLE!"))
  }
  expect_num(computed_at(v3, 0, 0, 4), 99.0)
  expect_num(computed_at(v3, 0, 0, 5), 5.0)

  // #ERROR! syntax errors and #NUM! from non-finite general
  expect_text(eval_expr("=1+"), "#ERROR!")
  expect_text(eval_expr("=(1+2"), "#ERROR!")
  expect_text(eval_expr("=1 2"), "#ERROR!")
  expect_text(eval_expr("=\"unclosed"), "#ERROR!")
  expect_text(eval_expr("=SUM(1,2"), "#ERROR!")
  expect_text(eval_expr("=1@2"), "#ERROR!")
  assert_eq(general(pos_inf()), "#NUM!")

  // cross-sheet cycle detection is per (sheet, row, col)
  let s1 = sheet_with_raw(sheet_new("S1"), 0, 0, "=S2!A1")
  let s2 = sheet_with_raw(sheet_new("S2"), 0, 0, "=S1!A1")
  let vc = compute_book({ sheets: [s1, s2] })
  assert_true(computed_at(vc, 0, 0, 0) == ValErr("#CYCLE!"))
  assert_true(computed_at(vc, 1, 0, 0) == ValErr("#CYCLE!"))
  @ui.reset_runtime()
}

fn mk_k(key : String, ctrl : Bool, shift : Bool) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=false,
    ctrl_key=ctrl,
    shift_key=shift,
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

test "shift refs fill series sort width undo split and chart data" {
  @ui.reset_runtime()
  assert_eq(shift_formula_refs("=B2", 1, 1), "=C3")
  assert_eq(shift_formula_refs("=$B$2", 5, 3), "=$B$2")
  assert_eq(shift_formula_refs("=$B2", 2, 3), "=$B4")
  assert_eq(shift_formula_refs("=B$2", 2, 3), "=E$2")
  assert_eq(shift_formula_refs("=Sales!B2+$A$1", 1, 2), "=Sales!D3+$A$1")
  assert_eq(shift_formula_refs("=SUM(B2:B5,$C2,D$3)", 1, 1), "=SUM(C3:C6,$C3,E$3)")
  assert_eq(shift_formula_refs("=\"A1\"&B2", 0, 1), "=\"A1\"&C2")
  assert_eq(shift_formula_refs("B2", 1, 1), "B2")
  assert_eq(shift_formula_refs("=A1", -1, 0), "=#REF!")
  assert_eq(shift_formula_refs("=SUMIF(Sales!A1:A5,B2)", 1, 1), "=SUMIF(Sales!B2:B6,C3)")

  // fill series from two numbers 10,20 -> 30,40,50,60, with undo/redo
  let m0 = init_model(1440.0, 900.0)
  let mut b1 = m0.book
  b1 = book_with_raw(b1, 0, 15, 0, "10")
  b1 = book_with_raw(b1, 0, 16, 0, "20")
  let m1 : Model = {
    ..m0,
    book: b1,
    computed: compute_book(b1),
    ui: { ..m0.ui, sheet: 0, anchor: (15, 0), cur: (16, 0) },
  }
  let uf = fill_sel(m1, (20, 0))
  for i = 0; i < 4; i = i + 1 {
    expect_num(computed_at(uf.computed, 0, 17 + i, 0), (30 + 10 * i).to_double())
  }
  assert_eq(uf.ui.anchor, (15, 0))
  assert_eq(uf.ui.cur, (20, 0))
  assert_eq(uf.ui.status, "Filled")
  assert_eq(uf.undo.length(), m1.undo.length() + 1)
  let un = undo_model(uf)
  assert_eq(sheet_raw(cur_sheet(un), 17, 0), "")
  let rd = redo_model(un)
  assert_eq(sheet_raw(cur_sheet(rd), 20, 0), "60")

  // single literal number copies (upstream requires >=2 numbers for a series)
  let sb = cells_book([("C1", "5")])
  let ms : Model = {
    ..m0, book: sb, computed: compute_book(sb),
    ui: { ..m0.ui, sheet: 0, anchor: (0, 2), cur: (0, 2) },
  }
  let fsingle = fill_sel(ms, (3, 2))
  for r = 1; r <= 3; r = r + 1 {
    assert_eq(sheet_raw(cur_sheet(fsingle), r, 2), "5")
  }
  // formula fill shifts relative refs
  let fb = cells_book([("A1", "2"), ("A2", "=$B$1*0+A1*3")])
  let mf : Model = {
    ..m0, book: fb, computed: compute_book(fb),
    ui: { ..m0.ui, sheet: 0, anchor: (1, 0), cur: (1, 0) },
  }
  let ff = fill_sel(mf, (3, 0))
  assert_eq(sheet_raw(cur_sheet(ff), 2, 0), "=$B$1*0+A2*3")
  assert_eq(sheet_raw(cur_sheet(ff), 3, 0), "=$B$1*0+A3*3")
  // invalid upward fill is a no-op
  assert_true(fill_sel(ms, (0, 0)) == ms)

  // sort rows by active column ascending/descending preserving row association
  let rows_b = cells_book([
    ("A1", "pear"), ("B1", "30"), ("A2", "apple"), ("B2", "10"), ("A3", "Banana"), ("B3", "20"),
  ])
  let mrows : Model = {
    ..m0, book: rows_b, computed: compute_book(rows_b),
    ui: { ..m0.ui, sheet: 0, anchor: (0, 1), cur: (2, 0) },
  }
  let sa = sort_sel(mrows, false)
  assert_eq(sheet_raw(cur_sheet(sa), 0, 0), "apple")
  assert_eq(sheet_raw(cur_sheet(sa), 1, 0), "Banana")
  assert_eq(sheet_raw(cur_sheet(sa), 2, 0), "pear")
  assert_eq(sheet_raw(cur_sheet(sa), 0, 1), "10")
  assert_eq(sa.ui.status, "Sorted A to Z")
  let sd = sort_sel(sa, true)
  assert_eq(sheet_raw(cur_sheet(sd), 0, 0), "pear")
  assert_eq(sd.ui.status, "Sorted Z to A")

  // width clamp and formatting / plain
  assert_near(resize_col_width(92.0, 70.0), 162.0)
  assert_near(resize_col_width(50.0, -100.0), 28.0)
  assert_near(resize_col_width(550.0, 200.0), 600.0)
  let mb = format_sel(m0, "Bold", fn(f) { { ..f, bold: true } })
  assert_true(sheet_fmt(cur_sheet(mb), m0.ui.cur.0, m0.ui.cur.1).bold)
  let mp = format_sel(mb, "Plain", fn(_f) { default_fmt() })
  assert_true(sheet_fmt(cur_sheet(mp), m0.ui.cur.0, m0.ui.cur.1) == default_fmt())

  // add sheet / go sheet
  let ma = add_sheet_model(m0)
  assert_eq(ma.book.sheets.length(), 4)
  assert_eq(ma.book.sheets[3].name, "Sheet4")
  assert_eq(ma.ui.sheet, 3)
  assert_eq(ma.ui.status, "Sheet Sheet4")

  // split tree ops and split factor clamp
  let (l2, nsid, narea) = split_area_leaf(m0.layout, 2, 10, 10, true)
  assert_true(find_leaf_ed(l2, 10) is Some(_))
  assert_eq((nsid, narea), (11, 11))
  let l3 = set_split_factor(l2, 1, 0.99)
  match l3 {
    BranchSplit(_, _, f, _, _) => assert_near(f, 0.85)
    _ => assert_true(false)
  }
  let l4 = set_area_editor(m0.layout, 3, EdChart)
  assert_true(find_leaf_ed(l4, 3) == Some(EdChart))

  // chart data tracks recalculated cell values
  let cd0 = chart_data(m0.book, m0.computed, m0.ui.chart)
  assert_eq(cd0.labels.length(), 6)
  assert_eq(cd0.series_names.length(), 5)
  assert_eq(cd0.series_names[0], "Render farm")
  expect_num(ValNum(cd0.series_vals[0][0]), 1800.0)
  let b_changed = book_with_raw(m0.book, 0, 2, 1, "5000")
  let cd1 = chart_data(b_changed, compute_book(b_changed), m0.ui.chart)
  expect_num(ValNum(cd1.series_vals[0][0]), 5000.0)
  // keyboard shortcuts in pure key_grid: cut, paste, undo/redo, PageDown, Ctrl+Home
  let kb0 = cells_book([("B2", "11"), ("C2", "=B2*2")])
  let mk0 : Model = {
    ..m0, book: kb0, computed: compute_book(kb0),
    ui: { ..m0.ui, sheet: 0, anchor: (1, 1), cur: (1, 2) },
  }
  let (mc1, hcut) = key_grid(mk0, mk_k("x", true, false))
  assert_true(hcut)
  assert_eq(sheet_raw(cur_sheet(mc1), 1, 1), "") // cut cleared B2
  let m_after_go = { ..mc1, ui: { ..mc1.ui, anchor: (5, 3), cur: (5, 3), draft: None } }
  let (mp2, hp) = key_grid(m_after_go, mk_k("v", true, false))
  assert_true(hp)
  assert_eq(sheet_raw(cur_sheet(mp2), 5, 3), "11")
  assert_eq(sheet_raw(cur_sheet(mp2), 5, 4), "=D6*2") // C2 =B2*2 shifted by dr=4,dc=2 -> D6*2
  let (mu, hu) = key_grid(mp2, mk_k("z", true, false))
  assert_true(hu && sheet_raw(cur_sheet(mu), 5, 3) == "")
  let (mr, hr) = key_grid(mu, mk_k("y", true, false))
  assert_true(hr && sheet_raw(cur_sheet(mr), 5, 3) == "11")
  let (mpd, _) = key_grid(m0, mk_k("Page_Down", false, false))
  assert_true(mpd.ui.cur.0 > m0.ui.cur.0)
  let (mch, _) = key_grid(mpd, mk_k("Home", true, false))
  assert_eq(mch.ui.cur, (0, 0))
  // draft editing Up commits and steps, Tab commits and steps right
  let md0 : Model = { ..m0, ui: { ..m0.ui, draft: Some("77") } }
  let (mtab, _) = key_grid(md0, mk_k("Tab", false, false))
  assert_eq(sheet_raw(cur_sheet(mtab), m0.ui.cur.0, m0.ui.cur.1), "77")
  assert_eq(mtab.ui.draft, None)
  @ui.reset_runtime()
}

test "headless grid typing selection bold clipboard and name box" {
  @ui.reset_runtime()
  let app = bui_sheet_app(1440.0, 900.0)
  let sess = app.mount_headless(width=1440, height=900, theme=demo_theme())
  let s = @demos.Story::new(sess, "_analysis/agent_bui_sheet/wb1", 1440, 900)

  assert_eq(sess.native_input_text("name"), Some("B3"))
  assert_eq(sess.native_input_text("formula"), Some("1800"))
  assert_eq(after_label(sess.texts(), "Shows"), "$1,800")
  assert_true(sess.node_count() > 200 && sess.node_count() < 1500)
  assert_true(sess.bounds("corner") is Some(_))

  // type into B15, Enter commits and moves to B16, then formula
  assert_true(s.click("c14_1"))
  s.type_text("1234.5")
  assert_eq(sess.native_input_text("formula"), Some("1234.5"))
  assert_true(s.key("Return"))
  assert_eq(sess.native_input_text("name"), Some("B16"))
  s.type_text("=B15*2+SUM(B3:B8)")
  assert_eq(sess.native_input_text("formula"), Some("=B15*2+SUM(B3:B8)"))
  assert_true(s.key("Return"))
  assert_true(s.click("c15_1"))
  assert_eq(sess.native_input_text("formula"), Some("=B15*2+SUM(B3:B8)"))
  assert_eq(after_label(sess.texts(), "Shows"), "8384")

  // F2 edit + Escape cancels draft without changing cell raw
  assert_true(s.key("F2"))
  s.type_text("999")
  assert_eq(sess.native_input_text("formula"), Some("=B15*2+SUM(B3:B8)999"))
  assert_true(s.key("Escape"))
  assert_eq(sess.native_input_text("formula"), Some("=B15*2+SUM(B3:B8)"))
  assert_true(s.texts().contains("Edit cancelled"))

  // double-click starts editing existing raw
  assert_true(s.dblclick("c3_1"))
  assert_eq(sess.native_input_text("formula"), Some("640"))
  assert_true(s.key("Escape"))

  // drag-select B3:G8 and Ctrl+B / Bold button toggle
  let (x0, y0) = s.centre("c2_1")
  let (x1, y1) = s.centre("c7_6")
  s.drag(x0, y0, x1, y1)
  assert_eq(sess.native_input_text("name"), Some("B3:G8"))
  assert_eq(after_label(sess.texts(), "Range"), "B3:G8")
  assert_eq(after_label(sess.texts(), "Count"), "36")
  assert_true(s.click("bold"))
  assert_true(s.texts().contains("Bold"))
  assert_true(s.ctrl("b", false))
  assert_true(s.texts().contains("Not bold"))
  assert_true(s.ctrl("b", false))
  assert_true(s.texts().contains("Bold"))

  // pixel check: selected col B header is highlighted #4a5a78 (single snapshot read)
  let px = sess.pixels().unwrap()
  assert_eq(px.length(), 1440 * 900 * 4)
  let hb = sess.bounds("ch1").unwrap()
  let xoff = (hb.0 + 20.0).to_int()
  let yoff = (hb.1 + 4.0).to_int()
  assert_eq(px[(yoff * 1440 + xoff) * 4 + 2].to_int(), 74)

  // name box goto + copy/paste with relative formula shift
  goto_name(s, "H3:H5")
  assert_eq(sess.native_input_text("name"), Some("H3:H5"))
  assert_true(s.ctrl("c", false))
  assert_true(s.texts().contains("Copied 3 cells"))
  goto_name(s, "J3")
  assert_eq(sess.native_input_text("name"), Some("J3"))
  assert_true(s.ctrl("v", false))
  assert_eq(sess.native_input_text("name"), Some("J3:J5"))
  assert_true(s.texts().contains("Pasted"))
  assert_true(s.click("c2_9"))
  assert_eq(sess.native_input_text("formula"), Some("=SUM(D3:I3)"))

  // keyboard navigation: Home to col A, Ctrl+A all, arrows & Shift extend, headers
  goto_name(s, "B2")
  assert_eq(sess.native_input_text("name"), Some("B2"))
  assert_true(s.key("Right"))
  assert_eq(sess.native_input_text("name"), Some("C2"))
  assert_true(s.key("Down"))
  assert_eq(sess.native_input_text("name"), Some("C3"))
  assert_true(s.key("Home"))
  assert_eq(sess.native_input_text("name"), Some("A3"))
  assert_true(s.ctrl("a", false))
  assert_eq(sess.native_input_text("name"), Some("A1:Z200"))
  assert_true(s.click("c5_1"))
  assert_true(sess.key("", "Down", 1)) // Shift+Down extends
  assert_eq(sess.native_input_text("name"), Some("B6:B7"))
  assert_true(sess.key("", "Shift", 1))
  assert_true(s.click("c8_1"))
  assert_true(sess.key_up("", "Shift", 0))
  assert_eq(sess.native_input_text("name"), Some("B6:B9"))

  assert_true(s.click("ch1"))
  assert_eq(sess.native_input_text("name"), Some("B1:B200"))
  assert_true(s.click("rh2"))
  assert_eq(sess.native_input_text("name"), Some("A3:Z3"))
  assert_true(s.click("corner"))
  assert_eq(sess.native_input_text("name"), Some("A1:Z200"))

  // Delete clears raw content
  assert_true(s.click("c11_1"))
  assert_true(s.key("Delete"))
  assert_eq(sess.native_input_text("formula"), Some(""))

  sess.free()
  @kit.text_sync()
  @ui.reset_runtime()
}

test "headless fill resize errors chart functions undo screen and split" {
  @ui.reset_runtime()
  let app = bui_sheet_app(1440.0, 900.0)
  let sess = app.mount_headless(width=1440, height=900, theme=demo_theme())
  let s = @demos.Story::new(sess, "_analysis/agent_bui_sheet/wb2", 1440, 900)

  // Functions editor initial probe and expandable manual
  assert_true(s.has_text("= 8,790.00"))
  assert_true(s.click("fn-h-3-0"))
  assert_true(s.has_text("Adds numbers and ranges; text is skipped."))
  assert_true(s.click("fn-try-3-0"))
  assert_true(s.has_text("= 15,450.00"))

  // try field draft edit via WIDGET_TEXT + edit_text
  let tb = sess.bounds("try").unwrap()
  assert_true(s.click_at(tb.0 + 20.0, tb.1 + tb.3 / 2.0))
  for i = 0; i < 20; i = i + 1 {
    assert_true(s.key("BackSpace"))
  }
  s.type_text("=SUM(Budget!H3:H8)/2")
  assert_true(s.key("Return"))
  assert_true(s.has_text("= 26,370.00"))

  // fill handle drag 10,20 -> series down to A21
  goto_name(s, "A16")
  s.type_text("10")
  assert_true(s.key("Return"))
  s.type_text("20")
  assert_true(s.key("Return"))
  goto_name(s, "A16:A17")
  let (hx, hy) = s.centre("fill")
  let (tx, ty) = s.centre("c20_0")
  s.drag(hx, hy, tx, ty)
  assert_eq(sess.native_input_text("name"), Some("A16:A21"))
  assert_true(s.texts().contains("Filled"))
  assert_true(s.click("c20_0"))
  assert_eq(after_label(sess.texts(), "Shows"), "60")

  // column width drag via grip2
  let (gx0, gy0, gw, gh) = s.bounds("grip2")
  s.drag(gx0 + gw / 2.0, gy0 + gh / 2.0, gx0 + gw / 2.0 + 70.0, gy0 + gh / 2.0)
  assert_near(sess.bounds("ch2").unwrap().2, 162.0)
  assert_true(s.texts().contains("Column C is 162 px"))

  // colw WIDGET_NUMBER click then type value and Enter
  assert_true(s.click("colw"))
  s.type_text("135")
  assert_true(s.key("Return"))
  assert_near(sess.bounds("ch0").unwrap().2, 135.0)

  // three distinct errors in B24/B25/B26
  assert_true(s.click("c23_1"))
  s.type_text("=1/0")
  assert_true(s.key("Return"))
  s.type_text("=B25")
  assert_true(s.key("Return"))
  s.type_text("=NOPE(2)")
  assert_true(s.key("Return"))
  assert_true(s.click("c23_1"))
  assert_eq(after_label(sess.texts(), "Shows"), "#DIV/0!")
  assert_eq(after_label(sess.texts(), "Kind"), "Error")
  assert_true(s.click("c24_1"))
  assert_eq(after_label(sess.texts(), "Shows"), "#CYCLE!")
  assert_true(s.click("c25_1"))
  assert_eq(after_label(sess.texts(), "Shows"), "#NAME?")

  // Sales tab, chart range and chart kind dropdown pixel change
  assert_true(s.click("tab1"))
  assert_true(s.texts().contains("Sheet Sales"))
  let (ax0, ay0) = s.centre("c1_0")
  let (ax1, ay1) = s.centre("c6_4")
  s.drag(ax0, ay0, ax1, ay1)
  assert_true(s.click("tochart"))
  assert_true(s.texts().contains("Sales!A2:E7"))
  assert_true(sess.bounds("chart-canvas-2") is Some(_))
  let px_before = sess.pixels().unwrap()
  assert_true(s.click("ckind"))
  assert_true(sess.bounds("dd-row-ckind-1") is Some(_))
  assert_true(s.click("dd-row-ckind-1"))
  assert_true(sess.bounds("dd-row-ckind-1") is None)
  let px_after = sess.pixels().unwrap()
  let cb = sess.bounds("chart-canvas-2").unwrap()
  let mut changed = 0
  let x_start = cb.0.to_int()
  let x_end = (cb.0 + cb.2).to_int()
  let y_start = cb.1.to_int()
  let y_end = (cb.1 + cb.3).to_int()
  for y in y_start..<y_end {
    for x in x_start..<x_end {
      let o = (y * 1440 + x) * 4
      if px_before[o] != px_after[o] || px_before[o + 1] != px_after[o + 1] {
        changed = changed + 1
      }
    }
  }
  assert_true(changed > 500)

  // Summary sheet cross-sheet formulas + undo restores B26 on Budget
  assert_true(s.click("tab2"))
  assert_true(s.click("c6_1")) // B7 Verdict
  assert_eq(after_label(sess.texts(), "Shows"), "healthy (83%)")
  assert_true(s.click("c5_1")) // B6 Margin %
  assert_eq(after_label(sess.texts(), "Shows"), "83.0%")
  let _ = s.session().key("z", "z", 2)
  assert_true(s.texts().contains("Undo"))
  assert_true(s.click("tab0"))
  assert_true(s.click("c25_1"))
  assert_eq(sess.native_input_text("formula"), Some("")) // =NOPE(2) undone
  assert_true(s.click("redo"))
  assert_true(s.texts().contains("Redo"))

  // color swatch picker via palette preset changes fill format
  assert_true(s.click("swfill"))
  assert_true(sess.bounds("pal-c-5") is Some(_))
  assert_true(s.click("pal-c-5"))
  assert_true(sess.bounds("pal-c-5") is None)

  // numfmt dropdown menu applies format
  assert_true(s.click("numfmt"))
  assert_true(sess.bounds("dd-row-numfmt-1") is Some(_))
  assert_true(s.click("dd-row-numfmt-1")) // Number
  assert_true(sess.bounds("dd-row-numfmt-1") is None)

  // Screen editor switch via header context menu (Chart area -> Functions -> Chart)
  let (cx, cy) = s.centre("chrange")
  assert_true(s.context_click_at(cx, cy))
  assert_true(sess.bounds("edmenu-row-2") is Some(_))
  assert_true(s.click("edmenu-row-2")) // Functions in area 2
  assert_eq(count_str(sess.texts(), "Try a formula"), 2)
  let ab = sess.bounds("area-2").unwrap()
  assert_true(s.context_click_at(ab.0 + 5.0, ab.1 + 5.0))
  assert_true(s.click("edmenu-row-1")) // back to Chart
  assert_eq(count_str(sess.texts(), "Try a formula"), 1)

  // Divider drag and Ctrl+Space maximize/restore
  let aw_before = sess.bounds("area-1").unwrap().2
  let (dbx, dby, dbw, dbh) = s.bounds("divbar-1")
  s.drag(dbx + dbw / 2.0, dby + dbh / 2.0, dbx + dbw / 2.0 + 40.0, dby + dbh / 2.0)
  assert_true(sess.bounds("area-1").unwrap().2 > aw_before + 20.0)
  assert_true(s.click("c0_0"))
  let w_pre_max = sess.bounds("wrap").unwrap().2
  assert_true(s.ctrl("space", false))
  assert_true(sess.bounds("wrap").unwrap().2 > 1100.0)
  assert_true(s.ctrl("space", false))
  assert_near(sess.bounds("wrap").unwrap().2, w_pre_max)

  // Add sheet creates Sheet4 and switches to it
  assert_true(s.click("addsheet"))
  assert_true(s.has_text("Sheet4"))
  assert_true(s.texts().contains("Sheet Sheet4"))
  assert_eq(after_label(sess.texts(), "Cells in use"), "0")

  sess.free()
  @kit.text_sync()
  @ui.reset_runtime()
}
