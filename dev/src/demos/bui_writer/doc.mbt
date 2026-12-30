// Folio document model: immutable paragraphs of formatted runs and tables,
// selection positions, find/replace, spelling table and Markdown export.
// Pure port of upstream_bui/demos/src/bin/bui_writer.rs document semantics.

const CM : Double = 37.795

fn font_names() -> Array[String] {
  ["Inter", "Georgia", "Consolas", "Times New Roman"]
}

/// `(lower_bad, good, Cap_bad, Cap_good)`
fn typo_table() -> Array[(String, String, String, String)] {
  [
    ("teh", "the", "Teh", "The"),
    ("recieve", "receive", "Recieve", "Receive"),
    ("seperate", "separate", "Seperate", "Separate"),
    ("occured", "occurred", "Occured", "Occurred"),
    ("definately", "definitely", "Definately", "Definitely"),
    ("wich", "which", "Wich", "Which"),
  ]
}

#derive(Eq)
priv struct Fmt {
  bold : Bool
  italic : Bool
  under : Bool
  strike : Bool
  font : Int
  size : Int
  color : Int?
  mark : Int?
}

fn fmt_default() -> Fmt {
  {
    bold: false,
    italic: false,
    under: false,
    strike: false,
    font: 0,
    size: 0,
    color: None,
    mark: None,
  }
}

#derive(Eq)
priv struct Run {
  text : String
  fmt : Fmt
}

#derive(Eq)
priv enum PStyle {
  Normal
  Title
  H1
  H2
  Quote
  Code
}

fn pstyle_list() -> Array[(PStyle, String)] {
  [
    (PStyle::Normal, "Normal"),
    (PStyle::Title, "Title"),
    (PStyle::H1, "Heading 1"),
    (PStyle::H2, "Heading 2"),
    (PStyle::Quote, "Quote"),
    (PStyle::Code, "Code"),
  ]
}

fn pstyle_pt(s : PStyle) -> Double {
  match s {
    PStyle::Normal | PStyle::Quote => 11.0
    PStyle::Title => 26.0
    PStyle::H1 => 18.0
    PStyle::H2 => 14.0
    PStyle::Code => 10.0
  }
}

fn pstyle_heading(s : PStyle) -> Bool {
  match s {
    PStyle::Title | PStyle::H1 | PStyle::H2 => true
    _ => false
  }
}

fn pstyle_color(s : PStyle) -> Int {
  match s {
    PStyle::Title => 0x1d2b4f
    PStyle::H1 => 0x20356a
    PStyle::H2 => 0x3b5797
    PStyle::Quote => 0x50555f
    _ => 0x1b1b1b
  }
}

fn pstyle_bold(s : PStyle) -> Bool {
  match s {
    PStyle::Title | PStyle::H1 | PStyle::H2 => true
    _ => false
  }
}

#derive(Eq)
priv enum Align {
  Left
  Center
  Right
  Justify
}

#derive(Eq)
priv enum PList {
  NoList
  BulletList
  NumberList
}

#derive(Eq)
priv struct Para {
  runs : Array[Run]
  style : PStyle
  align : Align
  list : PList
  level : Int
  indent : Double
  first : Double
  page_break : Bool
}

#derive(Eq)
priv struct Table {
  cols : Int
  cells : Array[String]
}

#derive(Eq)
priv enum Block {
  BPara(Para)
  BTable(Table)
}

#derive(Eq)
priv struct Comment {
  block : Int
  author : String
  text : String
}

#derive(Eq)
priv struct Doc {
  blocks : Array[Block]
  margin_l : Double
  margin_r : Double
  landscape : Bool
  spacing : Double
  tint : Int
  comments : Array[Comment]
}

#derive(Eq)
priv struct Pos {
  b : Int
  o : Int
}

fn pos_cmp(a : Pos, b : Pos) -> Int {
  if a.b != b.b {
    a.b - b.b
  } else {
    a.o - b.o
  }
}

fn pos_min(a : Pos, b : Pos) -> Pos {
  if pos_cmp(a, b) <= 0 { a } else { b }
}

fn pos_max(a : Pos, b : Pos) -> Pos {
  if pos_cmp(a, b) >= 0 { a } else { b }
}

fn chars_range_str(cs : Array[Char], a : Int, z : Int) -> String {
  let sb = StringBuilder()
  let lo = a.max(0)
  let hi = z.min(cs.length())
  for i = lo; i < hi; i = i + 1 {
    sb.write_char(cs[i])
  }
  sb.to_string()
}

fn char_count(s : String) -> Int {
  s.to_array().length()
}

fn char_slice(s : String, a : Int, z : Int) -> String {
  let cs = s.to_array()
  let n = cs.length()
  let lo = a.clamp(min=0, max=n)
  let hi = z.clamp(min=lo, max=n)
  let sb = StringBuilder()
  for i = lo; i < hi; i = i + 1 {
    sb.write_char(cs[i])
  }
  sb.to_string()
}

fn lower_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

fn is_alnum_char(c : Char) -> Bool {
  let n = c.to_int()
  (n >= 48 && n <= 57) || (n >= 65 && n <= 90) || (n >= 97 && n <= 122) || n >= 128
}

fn is_word_char(c : Char) -> Bool {
  is_alnum_char(c) || c == '\''
}

fn sub_eq_at(hay : Array[Char], at : Int, needle : Array[Char]) -> Bool {
  if at < 0 || at + needle.length() > hay.length() {
    return false
  }
  for k = 0; k < needle.length(); k = k + 1 {
    if hay[at + k] != needle[k] {
      return false
    }
  }
  true
}

fn count_sub(s : String, sub : String) -> Int {
  let h = s.to_array()
  let n = sub.to_array()
  if n.length() == 0 {
    return 0
  }
  let mut cnt = 0
  let mut i = 0
  while i + n.length() <= h.length() {
    if sub_eq_at(h, i, n) {
      cnt = cnt + 1
      i = i + n.length()
    } else {
      i = i + 1
    }
  }
  cnt
}

fn replace_sub(s : String, old : String, new : String) -> String {
  let h = s.to_array()
  let n = old.to_array()
  if n.length() == 0 {
    return s
  }
  let sb = StringBuilder()
  let mut i = 0
  while i < h.length() {
    if i + n.length() <= h.length() && sub_eq_at(h, i, n) {
      sb.write_string(new)
      i = i + n.length()
    } else {
      sb.write_char(h[i])
      i = i + 1
    }
  }
  sb.to_string()
}

fn para_new(style : PStyle, text : String) -> Para {
  {
    runs: [{ text, fmt: fmt_default() }],
    style,
    align: Align::Left,
    list: PList::NoList,
    level: 0,
    indent: 0.0,
    first: 0.0,
    page_break: false,
  }
}

fn para_len(p : Para) -> Int {
  let mut n = 0
  for r in p.runs {
    n = n + char_count(r.text)
  }
  n
}

fn para_text(p : Para) -> String {
  let sb = StringBuilder()
  for r in p.runs {
    sb.write_string(r.text)
  }
  sb.to_string()
}

/// Runs split so that a run boundary sits at char `o`: `(new_para, run_index)`.
fn para_cut(p : Para, o : Int) -> (Para, Int) {
  let runs = p.runs
  let mut at = 0
  for i = 0; i < runs.length(); i = i + 1 {
    if o == at {
      return (p, i)
    }
    let n = char_count(runs[i].text)
    if o < at + n {
      let head = char_slice(runs[i].text, 0, o - at)
      let tail = char_slice(runs[i].text, o - at, n)
      let fmt = runs[i].fmt
      let mid : Array[Run] = []
      for k = 0; k < i; k = k + 1 {
        mid.push(runs[k])
      }
      mid.push({ text: head, fmt })
      mid.push({ text: tail, fmt })
      for k = i + 1; k < runs.length(); k = k + 1 {
        mid.push(runs[k])
      }
      return ({ ..p, runs: mid }, i + 1)
    }
    at = at + n
  }
  (p, runs.length())
}

fn para_tidy(p : Para) -> Para {
  let keep = if p.runs.length() > 0 { p.runs[0].fmt } else { fmt_default() }
  let out : Array[Run] = []
  for r in p.runs {
    if char_count(r.text) > 0 {
      if out.length() > 0 && out[out.length() - 1].fmt == r.fmt {
        let last = out[out.length() - 1]
        out[out.length() - 1] = { text: last.text + r.text, fmt: last.fmt }
      } else {
        out.push(r)
      }
    }
  }
  if out.length() == 0 {
    out.push({ text: "", fmt: keep })
  }
  { ..p, runs: out }
}

fn para_fmt_at(p : Para, o : Int) -> Fmt {
  let mut at = 0
  for r in p.runs {
    let n = char_count(r.text)
    if o > at && o <= at + n {
      return r.fmt
    }
    at = at + n
  }
  if p.runs.length() > 0 { p.runs[0].fmt } else { fmt_default() }
}

fn insert_run_at(runs : Array[Run], i : Int, r : Run) -> Array[Run] {
  let idx = i.clamp(min=0, max=runs.length())
  let out : Array[Run] = []
  for k = 0; k < idx; k = k + 1 {
    out.push(runs[k])
  }
  out.push(r)
  for k = idx; k < runs.length(); k = k + 1 {
    out.push(runs[k])
  }
  out
}

fn para_insert(p : Para, o : Int, s : String, fmt : Fmt) -> Para {
  let (p1, i) = para_cut(p, o)
  para_tidy({ ..p1, runs: insert_run_at(p1.runs, i, { text: s, fmt }) })
}

fn para_delete(p : Para, a : Int, z : Int) -> Para {
  if z <= a {
    return p
  }
  let (p1, i) = para_cut(p, a)
  let (p2, j) = para_cut(p1, z)
  let out : Array[Run] = []
  for k = 0; k < p2.runs.length(); k = k + 1 {
    if k < i || k >= j {
      out.push(p2.runs[k])
    }
  }
  para_tidy({ ..p2, runs: out })
}

/// Tail runs from char `o` taken out; head tidied.
fn para_split_off(p : Para, o : Int) -> (Para, Array[Run]) {
  let (p1, i) = para_cut(p, o)
  let head : Array[Run] = []
  let tail : Array[Run] = []
  for k = 0; k < p1.runs.length(); k = k + 1 {
    if k < i {
      head.push(p1.runs[k])
    } else {
      tail.push(p1.runs[k])
    }
  }
  (para_tidy({ ..p1, runs: head }), tail)
}

fn para_format(p : Para, a : Int, z : Int, f : (Fmt) -> Fmt) -> Para {
  if z <= a {
    return p
  }
  let (p1, i) = para_cut(p, a)
  let (p2, j) = para_cut(p1, z)
  let out : Array[Run] = []
  for k = 0; k < p2.runs.length(); k = k + 1 {
    let r = p2.runs[k]
    if k >= i && k < j {
      out.push({ text: r.text, fmt: f(r.fmt) })
    } else {
      out.push(r)
    }
  }
  para_tidy({ ..p2, runs: out })
}

fn para_slice(p : Para, a : Int, z : Int) -> String {
  char_slice(para_text(p), a, z)
}

#derive(Eq)
priv struct WordTok {
  start : Int
  n : Int
  text : String
  fmt : Fmt
}

/// Word spans with trailing spaces, one per run slice (upstream `para_view`).
fn word_tokens(p : Para) -> Array[WordTok] {
  let out : Array[WordTok] = []
  let mut at = 0
  for r in p.runs {
    let cs = r.text.to_array()
    let mut start = 0
    let mut prev_space = false
    for k = 0; k < cs.length(); k = k + 1 {
      let space = cs[k].is_whitespace()
      if prev_space && !space {
        out.push({
          start: at + start,
          n: k - start,
          text: chars_range_str(cs, start, k),
          fmt: r.fmt,
        })
        start = k
      }
      prev_space = space
    }
    if start < cs.length() {
      out.push({
        start: at + start,
        n: cs.length() - start,
        text: chars_range_str(cs, start, cs.length()),
        fmt: r.fmt,
      })
    }
    at = at + cs.length()
  }
  out
}

fn is_typo_bare(bare : String) -> Bool {
  for t in typo_table() {
    if t.0 == bare {
      return true
    }
  }
  false
}

/// Character ranges `(a, z)` of misspelled words in a paragraph (for squiggles).
fn para_typo_ranges(p : Para, enabled : Bool) -> Array[(Int, Int)] {
  let out : Array[(Int, Int)] = []
  if !enabled {
    return out
  }
  for w in word_tokens(p) {
    let cs = w.text.to_array()
    let mut s = 0
    let mut e = cs.length()
    while e > s && cs[e - 1].is_whitespace() {
      e = e - 1
    }
    while s < e && !is_alnum_char(cs[s]) {
      s = s + 1
    }
    let bs = StringBuilder()
    for i = s; i < e; i = i + 1 {
      if is_alnum_char(cs[i]) {
        bs.write_char(cs[i].to_ascii_lowercase())
      }
    }
    if is_typo_bare(bs.to_string()) && e > s {
      out.push((w.start + s, w.start + e))
    }
  }
  out
}

fn is_alnum_str_eq_ci(w : String, target : String) -> Bool {
  lower_ascii(w) == lower_ascii(target)
}

fn doc_para(d : Doc, b : Int) -> Para? {
  if b < 0 || b >= d.blocks.length() {
    None
  } else {
    match d.blocks[b] {
      BPara(p) => Some(p)
      BTable(_) => None
    }
  }
}

fn doc_len_of(d : Doc, b : Int) -> Int {
  match doc_para(d, b) {
    Some(p) => para_len(p)
    None => 0
  }
}

fn doc_step(d : Doc, b : Int, forward : Bool) -> Int? {
  if forward {
    let mut k = b + 1
    if b < 0 {
      k = 0
    }
    while k < d.blocks.length() {
      if doc_para(d, k) is Some(_) {
        return Some(k)
      }
      k = k + 1
    }
    None
  } else {
    let mut k = b - 1
    while k >= 0 {
      if doc_para(d, k) is Some(_) {
        return Some(k)
      }
      k = k - 1
    }
    None
  }
}

fn doc_last_pos(d : Doc) -> Pos {
  let mut b = d.blocks.length() - 1
  while b >= 0 {
    if doc_para(d, b) is Some(_) {
      return { b, o: doc_len_of(d, b) }
    }
    b = b - 1
  }
  { b: 0, o: 0 }
}

fn shift_comments(comments : Array[Comment], at : Int, delta : Int) -> Array[Comment] {
  let out : Array[Comment] = []
  for c in comments {
    let keep = if delta >= 0 {
      true
    } else {
      c.block < at || c.block >= at - delta
    }
    if keep {
      let nb = if c.block >= at { (c.block + delta).max(0) } else { c.block }
      out.push({ ..c, block: nb })
    }
  }
  out
}

fn[T] cat_arr(a : Array[T], b : Array[T]) -> Array[T] {
  let out : Array[T] = []
  for x in a {
    out.push(x)
  }
  for x in b {
    out.push(x)
  }
  out
}

fn set_block_at(blocks : Array[Block], b : Int, blk : Block) -> Array[Block] {
  let out = blocks.copy()
  if b >= 0 && b < out.length() {
    out[b] = blk
  }
  out
}

fn doc_insert_block(d : Doc, at : Int, blk : Block) -> Doc {
  let idx = at.clamp(min=0, max=d.blocks.length())
  let blocks : Array[Block] = []
  for k = 0; k < idx; k = k + 1 {
    blocks.push(d.blocks[k])
  }
  blocks.push(blk)
  for k = idx; k < d.blocks.length(); k = k + 1 {
    blocks.push(d.blocks[k])
  }
  { ..d, blocks, comments: shift_comments(d.comments, idx, 1) }
}

fn doc_delete(d : Doc, a : Pos, z : Pos) -> (Doc, Pos) {
  if pos_cmp(a, z) == 0 {
    return (d, a)
  }
  let (lo, hi) = if pos_cmp(a, z) <= 0 { (a, z) } else { (z, a) }
  if lo.b == hi.b {
    match doc_para(d, lo.b) {
      Some(p) =>
        return (
          { ..d, blocks: set_block_at(d.blocks, lo.b, BPara(para_delete(p, lo.o, hi.o))) },
          lo,
        )
      None => return (d, lo)
    }
  }
  let tail = match doc_para(d, hi.b) {
    Some(p) => {
      let (_, t) = para_split_off(p, hi.o)
      t
    }
    None => []
  }
  let new_blocks = d.blocks.copy()
  match doc_para(d, lo.b) {
    Some(p0) => {
      let (head, _) = para_split_off(p0, lo.o)
      let merged_runs = cat_arr(head.runs, tail)
      let merged = para_tidy({ ..head, runs: merged_runs })
      new_blocks[lo.b] = BPara(merged)
    }
    None => ()
  }
  let kept : Array[Block] = []
  for k = 0; k < new_blocks.length(); k = k + 1 {
    if k <= lo.b || k > hi.b {
      kept.push(new_blocks[k])
    }
  }
  let removed = (hi.b - lo.b).max(1)
  let comments = shift_comments(d.comments, lo.b + 1, -removed)
  ({ ..d, blocks: kept, comments }, lo)
}

fn doc_split(d : Doc, pos : Pos) -> (Doc, Pos) {
  match doc_para(d, pos.b) {
    None => (d, pos)
    Some(para) => {
      let (head, runs) = para_split_off(para, pos.o)
      let mut next = para_tidy({ ..head, runs })
      next = { ..next, page_break: false }
      if pstyle_heading(next.style) || (next.style == PStyle::Code && para_len(next) == 0) {
        next = { ..next, style: PStyle::Normal }
      }
      let blocks = d.blocks.copy()
      let inserted : Array[Block] = []
      for k = 0; k < blocks.length(); k = k + 1 {
        if k == pos.b + 1 {
          inserted.push(BPara(next))
        }
        inserted.push(blocks[k])
      }
      if pos.b + 1 >= blocks.length() {
        inserted.push(BPara(next))
      }
      ( { ..d, blocks: inserted, comments: shift_comments(d.comments, pos.b + 1, 1) },
        { b: pos.b + 1, o: 0 } )
    }
  }
}

fn split_lines(s : String) -> Array[String] {
  let out : Array[String] = []
  let cs = s.to_array()
  let sb = StringBuilder()
  for c in cs {
    if c == '\n' {
      out.push(sb.to_string())
      sb.reset()
    } else {
      sb.write_char(c)
    }
  }
  out.push(sb.to_string())
  out
}

fn doc_insert_text(d : Doc, p : Pos, s : String, fmt : Fmt) -> (Doc, Pos) {
  let lines = split_lines(s)
  let mut doc = d
  let mut cur = p
  for k = 0; k < lines.length(); k = k + 1 {
    if k > 0 {
      let (d2, p2) = doc_split(doc, cur)
      doc = d2
      cur = p2
    }
    let line = lines[k]
    if char_count(line) > 0 {
      match doc_para(doc, cur.b) {
        Some(para) => {
          doc = { ..doc, blocks: set_block_at(doc.blocks, cur.b, BPara(para_insert(para, cur.o, line, fmt))) }
          cur = { b: cur.b, o: cur.o + char_count(line) }
        }
        None => ()
      }
    }
  }
  (doc, cur)
}

fn doc_text_between(d : Doc, a : Pos, z : Pos) -> String {
  let sb = StringBuilder()
  if z.b < a.b || a.b >= d.blocks.length() {
    return ""
  }
  let hi_b = z.b.min(d.blocks.length() - 1)
  for b = a.b; b <= hi_b; b = b + 1 {
    match doc_para(d, b) {
      Some(p) => {
        let s = if b == a.b { a.o } else { 0 }
        let e = if b == z.b { z.o } else { para_len(p) }
        if b > a.b {
          sb.write_char('\n')
        }
        sb.write_string(para_slice(p, s, e))
      }
      None => ()
    }
  }
  sb.to_string()
}

fn count_words_in(t : String) -> Int {
  let mut n = 0
  let mut in_word = false
  for c in t {
    if c.is_whitespace() {
      in_word = false
    } else if !in_word {
      in_word = true
      n = n + 1
    }
  }
  n
}

fn doc_words(d : Doc) -> (Int, Int) {
  let mut w = 0
  let mut c = 0
  for blk in d.blocks {
    match blk {
      BPara(p) => {
        let t = para_text(p)
        w = w + count_words_in(t)
        c = c + char_count(t)
      }
      BTable(t) => {
        for cell in t.cells {
          w = w + count_words_in(cell)
          c = c + char_count(cell)
        }
      }
    }
  }
  (w, c)
}

/// Every occurrence of `q` in paragraphs: `(block, from_char, to_char)`.
fn doc_find(d : Doc, q : String, case_sensitive : Bool) -> Array[(Int, Int, Int)] {
  let out : Array[(Int, Int, Int)] = []
  if q.is_empty() {
    return out
  }
  let needle = (if case_sensitive { q } else { lower_ascii(q) }).to_array()
  let qn = needle.length()
  for b = 0; b < d.blocks.length(); b = b + 1 {
    match d.blocks[b] {
      BPara(p) => {
        let raw = para_text(p)
        let t = (if case_sensitive { raw } else { lower_ascii(raw) }).to_array()
        let mut i = 0
        while i + qn <= t.length() {
          if sub_eq_at(t, i, needle) {
            out.push((b, i, i + qn))
            i = i + qn.max(1)
          } else {
            i = i + 1
          }
        }
      }
      BTable(_) => ()
    }
  }
  out
}

fn doc_typo_count(d : Doc) -> Int {
  let mut total = 0
  for blk in d.blocks {
    match blk {
      BPara(p) => {
        let t = para_text(p)
        let sb = StringBuilder()
        let tokens : Array[String] = []
        for c in t {
          if !is_alnum_char(c) {
            tokens.push(sb.to_string())
            sb.reset()
          } else {
            sb.write_char(c)
          }
        }
        tokens.push(sb.to_string())
        for w in tokens {
          if w.is_empty() {
            continue
          }
          for ty in typo_table() {
            if is_alnum_str_eq_ci(w, ty.0) {
              total = total + 1
            }
          }
        }
      }
      BTable(_) => ()
    }
  }
  total
}

fn fix_doc_spelling(d : Doc) -> (Doc, Int) {
  let mut fixed = 0
  let out_blocks : Array[Block] = []
  for blk in d.blocks {
    match blk {
      BPara(p) => {
        let out_runs : Array[Run] = []
        for r in p.runs {
          let mut t = r.text
          for ty in typo_table() {
            for pair in [(ty.0, ty.1), (ty.2, ty.3)] {
              let n = count_sub(t, pair.0)
              if n > 0 {
                fixed = fixed + n
                t = replace_sub(t, pair.0, pair.1)
              }
            }
          }
          out_runs.push({ ..r, text: t })
        }
        out_blocks.push(BPara({ ..p, runs: out_runs }))
      }
      BTable(t) => out_blocks.push(BTable(t))
    }
  }
  ({ ..d, blocks: out_blocks }, fixed)
}

fn replace_doc_matches(
  d : Doc,
  q : String,
  case_sensitive : Bool,
  with_text : String,
  all : Bool,
  current : Int
) -> (Doc, Int) {
  let hits = doc_find(d, q, case_sensitive)
  if hits.is_empty() {
    return (d, 0)
  }
  let picked : Array[(Int, Int, Int)] = if all {
    hits
  } else {
    [hits[current.clamp(min=0, max=hits.length() - 1)]]
  }
  let mut doc = d
  for k = picked.length() - 1; k >= 0; k = k - 1 {
    let (b, s, e) = picked[k]
    match doc_para(doc, b) {
      Some(p) => {
        let fmt = para_fmt_at(p, s + 1)
        let p1 = para_delete(p, s, e)
        let p2 = para_insert(p1, s, with_text, fmt)
        doc = { ..doc, blocks: set_block_at(doc.blocks, b, BPara(p2)) }
      }
      None => ()
    }
  }
  (doc, picked.length())
}

fn doc_markdown(d : Doc) -> String {
  let sb = StringBuilder()
  let mut number = 0
  for blk in d.blocks {
    match blk {
      BTable(t) => {
        let cols = t.cols.max(1)
        let rows = (t.cells.length() + cols - 1) / cols
        for r = 0; r < rows; r = r + 1 {
          let row = StringBuilder()
          row.write_string("| ")
          for c = 0; c < cols; c = c + 1 {
            if c > 0 {
              row.write_string(" | ")
            }
            let idx = r * cols + c
            if idx < t.cells.length() {
              row.write_string(t.cells[idx])
            }
          }
          row.write_string(" |\n")
          sb.write_string(row.to_string())
          if r == 0 {
            let sep = StringBuilder()
            sep.write_char('|')
            for c = 0; c < cols; c = c + 1 {
              sep.write_string("---|")
            }
            sep.write_char('\n')
            sb.write_string(sep.to_string())
          }
        }
        sb.write_char('\n')
      }
      BPara(p) => {
        let lb = StringBuilder()
        for r in p.runs {
          let m = if r.fmt.bold && r.fmt.italic {
            "***"
          } else if r.fmt.bold {
            "**"
          } else if r.fmt.italic {
            "*"
          } else {
            ""
          }
          lb.write_string(m)
          lb.write_string(r.text)
          lb.write_string(m)
        }
        let line = lb.to_string()
        number = if p.list == NumberList { number + 1 } else { 0 }
        let pad = StringBuilder()
        for i = 0; i < p.level; i = i + 1 {
          pad.write_string("  ")
        }
        let pstr = pad.to_string()
        match (p.style, p.list) {
          (PStyle::Title, _) | (PStyle::H1, _) =>
            sb.write_string("# " + line + "\n\n")
          (PStyle::H2, _) => sb.write_string("## " + line + "\n\n")
          (PStyle::Quote, _) => sb.write_string("> " + line + "\n\n")
          (PStyle::Code, _) => sb.write_string("```\n" + line + "\n```\n\n")
          (_, BulletList) => sb.write_string(pstr + "- " + line + "\n")
          (_, NumberList) => sb.write_string(pstr + number.to_string() + ". " + line + "\n")
          _ => sb.write_string(line + "\n\n")
        }
      }
    }
  }
  sb.to_string()
}

fn doc_set_cell(d : Doc, b : Int, k : Int, value : String) -> Doc {
  if b < 0 || b >= d.blocks.length() {
    return d
  }
  match d.blocks[b] {
    BTable(t) => {
      if k < 0 || k >= t.cells.length() {
        return d
      }
      if t.cells[k] == value {
        return d
      }
      let cells = t.cells.copy()
      cells[k] = value
      { ..d, blocks: set_block_at(d.blocks, b, BTable({ ..t, cells })) }
    }
    BPara(_) => d
  }
}

fn doc_add_row(d : Doc, b : Int) -> Doc {
  if b < 0 || b >= d.blocks.length() {
    return d
  }
  match d.blocks[b] {
    BTable(t) => {
      let cells = t.cells.copy()
      let cols = t.cols.max(1)
      for c = 0; c < cols; c = c + 1 {
        cells.push("")
      }
      { ..d, blocks: set_block_at(d.blocks, b, BTable({ ..t, cells })) }
    }
    BPara(_) => d
  }
}

fn doc_insert_table_at(d : Doc, at : Int, rows : Int, cols : Int) -> Doc {
  let r_n = rows.max(1)
  let c_n = cols.max(1)
  let cells : Array[String] = []
  for k = 0; k < r_n * c_n; k = k + 1 {
    cells.push("")
  }
  for c = 0; c < c_n; c = c + 1 {
    cells[c] = "Column " + (c + 1).to_string()
  }
  let d1 = doc_insert_block(d, at, BTable({ cols: c_n, cells }))
  doc_insert_block(d1, at + 1, BPara(para_new(PStyle::Normal, "")))
}

fn sample() -> Doc {
  let li = fn(list : PList, text : String) -> Block {
    let p = para_new(PStyle::Normal, text)
    BPara({ ..p, list })
  }
  let mut intro = para_new(PStyle::Normal, "")
  intro = {
    ..intro,
    runs: [
      { text: "This report follows the ", fmt: fmt_default() },
      { text: "Saltmarsh Light", fmt: { ..fmt_default(), bold: true } },
      {
        text: " restoration from survey to first lighting. It is written in Folio, a word processor whose every control is one of Blender's widgets, wich makes it a fair test of what that toolkit can carry.",
        fmt: fmt_default(),
      },
    ],
  }
  let quote = {
    ..para_new(PStyle::Quote, "A lighthouse is a promise kept in the dark, one sweep at a time."),
    align: Align::Center,
  }
  let blocks : Array[Block] = [
    BPara(para_new(PStyle::Title, "The Saltmarsh Light")),
    BPara(para_new(PStyle::H2, "Restoration report, spring season")),
    BPara(intro),
    BPara(para_new(PStyle::H1, "1. Survey")),
    BPara(para_new(PStyle::Normal, "The tower stands on a shingle spit two kilometres from the village. Teh survey team spent three days on the lantern room alone: the glazing bars had rusted through on the seaward side, and salt had worked into every joint of the gallery rail.")),
    li(BulletList, "Lantern glazing: 14 of 24 panes cracked or clouded"),
    li(BulletList, "Gallery rail: replace the seaward third"),
    li(BulletList, "Lens: second-order Fresnel, intact, needs cleaning"),
    BPara(para_new(PStyle::Normal, "We will recieve the replacement glass in two batches, and keep the lens under cover until the roof is sound.")),
    BPara(para_new(PStyle::H1, "2. Works")),
    BPara(para_new(PStyle::Normal, "Works ran in four stages. Each stage had its own crew and its own weather window, kept seperate so a delay at the top of the tower never held up the masons at its foot.")),
    li(NumberList, "Scaffold and weather-proof the lantern"),
    li(NumberList, "Strip and treat the gallery steel"),
    li(NumberList, "Re-glaze and re-seal"),
    li(NumberList, "Clean, level and re-time the lens"),
    BTable({
      cols: 3,
      cells: [
        "Stage", "Weeks", "Crew", "Scaffold", "2", "4", "Steel", "5", "6", "Glazing", "3", "3", "Lens", "2", "2",
      ],
    }),
    BPara(para_new(PStyle::Normal, "The longest stage was the steel. Most of the rail was sound once the paint was off, but a crack had occured in the bracket under the north-east stanchion, and the whole bracket was remade.")),
    BPara(quote),
    BPara(para_new(PStyle::H1, "3. First light")),
    BPara(para_new(PStyle::Normal, "The light was lit again at dusk on the last day of April. From the harbour wall it reads as it did a century ago: two white flashes every ten seconds, visible for eighteen nautical miles.")),
    BPara(para_new(PStyle::H2, "Next steps")),
    BPara(para_new(PStyle::Normal, "Over the summer the keeper's cottage will be restored as a visitor centre. The lens will definately need a second clean after the first winter storms.")),
    BPara(para_new(PStyle::Code, "flash: 2 x 0.3 s every 10 s, range 18 nmi")),
  ]
  for k = 0; k < 5; k = k + 1 {
    blocks.push(
      BPara(
        para_new(
          PStyle::Normal,
          "Appendix note " +
          (k + 1).to_string() +
          ": logbook entries for the season are kept with the trust. Each one records the weather, the crew on site and what was done, so the next restoration starts from a written record rather than memory.",
        ),
      ),
    )
  }
  {
    blocks,
    margin_l: 2.54,
    margin_r: 2.54,
    landscape: false,
    spacing: 1.15,
    tint: 0xffffff,
    comments: [
      { block: 4, author: "Ines", text: "Should we name the survey team here?" },
    ],
  }
}
