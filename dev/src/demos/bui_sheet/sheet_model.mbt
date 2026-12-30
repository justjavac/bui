// Workbook data: number formats, alignment, cell format, sheets, books, seed data.

#derive(Eq)
priv enum NumFmt {
  NumGeneral
  NumNumber
  NumCurrency
  NumPercent
}

fn num_fmt_label(n : NumFmt) -> String {
  match n {
    NumGeneral => "General"
    NumNumber => "Number"
    NumCurrency => "Currency"
    NumPercent => "Percent"
  }
}

fn num_fmt_index(n : NumFmt) -> Int {
  match n {
    NumGeneral => 0
    NumNumber => 1
    NumCurrency => 2
    NumPercent => 3
  }
}

fn num_fmt_at(i : Int) -> NumFmt {
  match i {
    1 => NumNumber
    2 => NumCurrency
    3 => NumPercent
    _ => NumGeneral
  }
}

#derive(Eq)
priv enum Align {
  AlAuto
  AlLeft
  AlCenter
  AlRight
}

fn align_label(a : Align) -> String {
  match a {
    AlAuto => "Auto"
    AlLeft => "Left"
    AlCenter => "Center"
    AlRight => "Right"
  }
}

fn align_index(a : Align) -> Int {
  match a {
    AlAuto => 0
    AlLeft => 1
    AlCenter => 2
    AlRight => 3
  }
}

fn align_at(i : Int) -> Align {
  match i {
    1 => AlLeft
    2 => AlCenter
    3 => AlRight
    _ => AlAuto
  }
}

#derive(Eq)
priv struct Fmt {
  num : NumFmt
  decimals : Int
  bold : Bool
  align : Align
  fill : Int?
  color : Int?
}

fn default_fmt() -> Fmt {
  { num: NumGeneral, decimals: 2, bold: false, align: AlAuto, fill: None, color: None }
}

#derive(Eq)
priv struct Cell {
  raw : String
  fmt : Fmt
}

fn default_cell() -> Cell {
  { raw: "", fmt: default_fmt() }
}

#derive(Eq)
priv struct CellSlot {
  key : Int
  raw : String
  fmt : Fmt
}

#derive(Eq)
priv struct Sheet {
  name : String
  cells : Array[CellSlot]
  widths : Array[Double]
}

fn sheet_new(name : String) -> Sheet {
  let widths : Array[Double] = []
  for i = 0; i < COLS; i = i + 1 {
    widths.push(COL_W)
  }
  { name, cells: [], widths }
}

fn cell_key(r : Int, c : Int) -> Int {
  r * COLS + c
}

/// First index in sorted `cells` whose `key` >= target key.
fn cells_lower_bound(cells : Array[CellSlot], key : Int) -> Int {
  let mut lo = 0
  let mut hi = cells.length()
  while lo < hi {
    let mid = (lo + hi) / 2
    if cells[mid].key < key {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  lo
}

fn in_grid(r : Int, c : Int) -> Bool {
  r >= 0 && r < ROWS && c >= 0 && c < COLS
}

fn sheet_slot(sh : Sheet, r : Int, c : Int) -> CellSlot? {
  if !in_grid(r, c) {
    return None
  }
  let key = cell_key(r, c)
  let idx = cells_lower_bound(sh.cells, key)
  if idx < sh.cells.length() && sh.cells[idx].key == key {
    Some(sh.cells[idx])
  } else {
    None
  }
}

fn sheet_raw(sh : Sheet, r : Int, c : Int) -> String {
  match sheet_slot(sh, r, c) {
    Some(s) => s.raw
    None => ""
  }
}

fn sheet_fmt(sh : Sheet, r : Int, c : Int) -> Fmt {
  match sheet_slot(sh, r, c) {
    Some(s) => s.fmt
    None => default_fmt()
  }
}

fn sheet_cell(sh : Sheet, r : Int, c : Int) -> Cell {
  match sheet_slot(sh, r, c) {
    Some(s) => { raw: s.raw, fmt: s.fmt }
    None => default_cell()
  }
}

fn sheet_with_cell(sh : Sheet, r : Int, c : Int, cell : Cell) -> Sheet {
  if !in_grid(r, c) {
    return sh
  }
  let key = cell_key(r, c)
  let arr = sh.cells.copy()
  let idx = cells_lower_bound(arr, key)
  let found = idx < arr.length() && arr[idx].key == key
  if cell.raw == "" && cell.fmt == default_fmt() {
    if found {
      let _ = arr.remove(idx)
      return { ..sh, cells: arr }
    }
    return sh
  }
  let slot : CellSlot = { key, raw: cell.raw, fmt: cell.fmt }
  if found {
    arr[idx] = slot
  } else {
    arr.insert(idx, slot)
  }
  { ..sh, cells: arr }
}

fn sheet_with_raw(sh : Sheet, r : Int, c : Int, raw : String) -> Sheet {
  let fmt = sheet_fmt(sh, r, c)
  sheet_with_cell(sh, r, c, { raw, fmt })
}

fn sheet_with_fmt_fn(sh : Sheet, r : Int, c : Int, f : (Fmt) -> Fmt) -> Sheet {
  let cell = sheet_cell(sh, r, c)
  sheet_with_cell(sh, r, c, { raw: cell.raw, fmt: f(cell.fmt) })
}

fn sheet_with_width(sh : Sheet, c : Int, w : Double) -> Sheet {
  if c < 0 || c >= sh.widths.length() {
    return sh
  }
  let widths = sh.widths.copy()
  widths[c] = w
  { ..sh, widths }
}

fn sheet_with_name(sh : Sheet, name : String) -> Sheet {
  { ..sh, name }
}

#derive(Eq)
priv struct Book {
  sheets : Array[Sheet]
}

fn book_sheet_index(book : Book, name : String) -> Int {
  let up = name.to_upper()
  for i = 0; i < book.sheets.length(); i = i + 1 {
    if book.sheets[i].name.to_upper() == up {
      return i
    }
  }
  -1
}

fn book_with_sheet(book : Book, s : Int, sh : Sheet) -> Book {
  if s < 0 || s >= book.sheets.length() {
    return book
  }
  let sheets = book.sheets.copy()
  sheets[s] = sh
  { sheets, }
}

fn book_with_raw(book : Book, s : Int, r : Int, c : Int, raw : String) -> Book {
  if s < 0 || s >= book.sheets.length() {
    return book
  }
  book_with_sheet(book, s, sheet_with_raw(book.sheets[s], r, c, raw))
}

fn book_with_cell(book : Book, s : Int, r : Int, c : Int, cell : Cell) -> Book {
  if s < 0 || s >= book.sheets.length() {
    return book
  }
  book_with_sheet(book, s, sheet_with_cell(book.sheets[s], r, c, cell))
}

fn book_with_width(book : Book, s : Int, c : Int, w : Double) -> Book {
  if s < 0 || s >= book.sheets.length() {
    return book
  }
  book_with_sheet(book, s, sheet_with_width(book.sheets[s], c, w))
}

fn seed_put(sh : Sheet, at : String, raw : String, f : Fmt) -> Sheet {
  match parse_ref(at) {
    Some((r, c, _, _)) => sheet_with_cell(sh, r, c, { raw, fmt: f })
    None => sh
  }
}

fn seed_book() -> Book {
  let base = default_fmt()
  let head : Fmt = { ..base, bold: true, fill: Some(0x3b4a63) }
  let money : Fmt = { ..base, num: NumCurrency, decimals: 0 }
  let title : Fmt = { ..base, bold: true, color: Some(0x8cb4ff) }

  let mut budget = sheet_new("Budget")
  budget = seed_put(budget, "A1", "Little Moth Studio · 2026 budget", title)
  let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun"]
  budget = seed_put(budget, "A2", "Category", head)
  for i = 0; i < months.length(); i = i + 1 {
    let col = col_name(1 + i)
    budget = seed_put(budget, col + "2", months[i], { ..head, align: AlRight })
  }
  budget = seed_put(budget, "H2", "Total", { ..head, align: AlRight })
  budget = seed_put(budget, "I2", "Share", { ..head, align: AlRight })
  let cats = ["Render farm", "Software", "Workstations", "Freelancers", "Asset store", "Coffee"]
  let vals : Array[Array[Int]] = [
    [1800, 2100, 2650, 2400, 3100, 3300],
    [640, 640, 640, 720, 720, 720],
    [0, 4200, 0, 0, 3900, 0],
    [3200, 2800, 4100, 3600, 4400, 5200],
    [180, 260, 90, 310, 220, 150],
    [95, 110, 120, 105, 130, 140],
  ]
  for i = 0; i < 6; i = i + 1 {
    let r = 3 + i
    let rs = r.to_string()
    budget = seed_put(budget, "A" + rs, cats[i], base)
    for j = 0; j < 6; j = j + 1 {
      budget = seed_put(budget, col_name(1 + j) + rs, vals[i][j].to_string(), money)
    }
    budget = seed_put(budget, "H" + rs, "=SUM(B" + rs + ":G" + rs + ")", { ..money, bold: true })
    budget = seed_put(budget, "I" + rs, "=H" + rs + "/$H$9", { ..base, num: NumPercent, decimals: 1 })
  }
  budget = seed_put(budget, "A9", "Total", head)
  for j = 0; j < 7; j = j + 1 {
    let c = col_name(1 + j)
    budget = seed_put(budget, c + "9", "=SUM(" + c + "3:" + c + "8)", { ..money, bold: true, fill: Some(0x3b4a63) })
  }
  budget = seed_put(budget, "I9", "=SUM(I3:I8)", { ..head, num: NumPercent, decimals: 0 })
  budget = seed_put(budget, "A11", "Average month", base)
  budget = seed_put(budget, "B11", "=ROUND(AVERAGE(B9:G9), 0)", money)
  budget = seed_put(budget, "A12", "Busiest month", base)
  budget = seed_put(budget, "B12", "=MAX(B9:G9)", money)
  budget = seed_put(budget, "A13", "Under 40k?", base)
  budget = seed_put(budget, "B13", "=IF(H9<40000, \"on track\", \"over budget\")", base)
  budget = seed_put(budget, "A14", "Render share", base)
  budget = seed_put(budget, "B14", "=H3/H9", { ..base, num: NumPercent, decimals: 1 })
  budget = sheet_with_width(budget, 0, 150.0)

  let mut sales = sheet_new("Sales")
  sales = seed_put(sales, "A1", "Course sales by region", title)
  let sheads = ["Region", "Q1", "Q2", "Q3", "Q4", "Year", "Growth"]
  for i = 0; i < sheads.length(); i = i + 1 {
    sales = seed_put(sales, col_name(i) + "2", sheads[i], head)
  }
  let regions = ["North", "South", "East", "West", "Online"]
  let qvals : Array[Array[Int]] = [
    [12400, 13900, 15100, 17800],
    [9800, 9100, 10600, 12200],
    [14300, 15700, 14900, 18300],
    [7600, 8800, 11200, 12900],
    [21000, 24600, 27300, 33100],
  ]
  for i = 0; i < 5; i = i + 1 {
    let r = 3 + i
    let rs = r.to_string()
    sales = seed_put(sales, "A" + rs, regions[i], base)
    for j = 0; j < 4; j = j + 1 {
      sales = seed_put(sales, col_name(1 + j) + rs, qvals[i][j].to_string(), money)
    }
    sales = seed_put(sales, "F" + rs, "=SUM(B" + rs + ":E" + rs + ")", { ..money, bold: true })
    sales = seed_put(sales, "G" + rs, "=E" + rs + "/B" + rs + "-1", { ..base, num: NumPercent, decimals: 1 })
  }
  sales = seed_put(sales, "A8", "All", head)
  let scols = ['B', 'C', 'D', 'E', 'F']
  for c in scols {
    let cs = c.to_string()
    sales = seed_put(sales, cs + "8", "=SUM(" + cs + "3:" + cs + "7)", { ..money, bold: true, fill: Some(0x3b4a63) })
  }
  sales = sheet_with_width(sales, 0, 110.0)

  let mut summary = sheet_new("Summary")
  summary = seed_put(summary, "A1", "Across sheets", title)
  summary = seed_put(summary, "A3", "Spent (Budget)", base)
  summary = seed_put(summary, "B3", "=Budget!H9", money)
  summary = seed_put(summary, "A4", "Earned (Sales)", base)
  summary = seed_put(summary, "B4", "=Sales!F8", money)
  summary = seed_put(summary, "A5", "Margin", head)
  summary = seed_put(summary, "B5", "=B4-B3", { ..money, bold: true })
  summary = seed_put(summary, "A6", "Margin %", base)
  summary = seed_put(summary, "B6", "=B5/B4", { ..base, num: NumPercent, decimals: 1 })
  summary = seed_put(summary, "A7", "Verdict", base)
  summary = seed_put(summary, "B7", "=IF(AND(B5>0, B6>0.5), \"healthy\", \"watch it\") & \" (\" & ROUND(B6*100, 0) & \"%)\"", base)
  summary = sheet_with_width(summary, 0, 140.0)
  summary = sheet_with_width(summary, 1, 160.0)

  { sheets: [budget, sales, summary] }
}

fn show_val(v : Val, f : Fmt) -> String {
  match v {
    ValNum(n) =>
      match f.num {
        NumGeneral => general(n)
        NumNumber => grouped(n, f.decimals)
        NumCurrency => {
          let g = grouped(n.abs(), f.decimals)
          if n < 0.0 { "-$" + g } else { "$" + g }
        }
        NumPercent => grouped(n * 100.0, f.decimals) + "%"
      }
    _ => val_text(v)
  }
}
