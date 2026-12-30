// Pure line layout, pagination and hit-testing for Folio pages.
// `layout_doc(doc, zoom)` computes every segment's position with @kit.text_measure;
// painting (Painter) and mouse hit-testing share the exact same LayoutResult.

let g_char_w_cache : Map[String, Double] = Map([])

let g_str_w_cache : Map[String, Double] = Map([])

fn run_size_px(style : PStyle, fmt : Fmt, zoom : Double) -> Double {
  let pt = if fmt.size > 0 { fmt.size.to_double() } else { pstyle_pt(style) }
  pt * (4.0 / 3.0) * zoom
}

fn run_eff_bold(style : PStyle, fmt : Fmt) -> Bool {
  fmt.bold || pstyle_bold(style)
}

fn run_eff_italic(style : PStyle, fmt : Fmt) -> Bool {
  fmt.italic || style == PStyle::Quote
}

fn run_flags(style : PStyle, fmt : Fmt) -> Int {
  let mut f = 0
  if run_eff_bold(style, fmt) {
    f = f + @kit.FONT_BOLD
  }
  if run_eff_italic(style, fmt) {
    f = f + @kit.FONT_ITALIC
  }
  f
}

fn run_family(style : PStyle, fmt : Fmt) -> String {
  let names = font_names()
  if fmt.font > 0 {
    names[fmt.font % names.length()]
  } else if style == PStyle::Code {
    "Consolas"
  } else {
    "Inter"
  }
}

fn run_color(style : PStyle, fmt : Fmt) -> Int {
  match fmt.color {
    Some(c) => c
    None => pstyle_color(style)
  }
}

fn measure_str_cached(s : String, size : Double, flags : Int, family : String) -> Double {
  if s.is_empty() {
    return 0.0
  }
  let key = flags.to_string() + "|" + family + "|" + size.to_string() + "|" + s
  match g_str_w_cache.get(key) {
    Some(w) => w
    None => {
      let raw = @kit.text_measure(s, size=size, flags=flags, family=family)
      let w = if raw > 0.0 {
        raw
      } else {
        char_count(s).to_double() * size * (if (flags & @kit.FONT_BOLD) != 0 { 0.62 } else { 0.55 })
      }
      g_str_w_cache[key] = w
      w
    }
  }
}

fn measure_char_cached(c : Char, size : Double, flags : Int, family : String) -> Double {
  let key = flags.to_string() + "|" + family + "|" + size.to_string() + "|" + c.to_string()
  match g_char_w_cache.get(key) {
    Some(w) => w
    None => {
      let raw = @kit.text_measure(c.to_string(), size=size, flags=flags, family=family)
      let w = if raw > 0.0 { raw } else { size * 0.52 }
      g_char_w_cache[key] = w
      w
    }
  }
}

#derive(Eq)
priv struct PlacedSeg {
  start : Int
  n : Int
  vis_n : Int
  draw : String
  x : Double
  adv : Double
  size : Double
  flags : Int
  family : String
  color : Int
  mark : Int?
  under : Bool
  strike : Bool
  prefix : Array[Double]
}

#derive(Eq)
priv struct PlacedLine {
  b : Int
  page : Int
  y : Double
  h : Double
  text_y : Double
  size : Double
  x0 : Double
  start : Int
  end : Int
  vis_end : Int
  segs : Array[PlacedSeg]
}

#derive(Eq)
priv struct CellRect {
  k : Int
  row : Int
  col : Int
  x : Double
  y : Double
  w : Double
  h : Double
}

#derive(Eq)
priv struct BlockBox {
  b : Int
  page : Int
  x : Double
  y : Double
  w : Double
  h : Double
  is_table : Bool
  line0 : Int
  line1 : Int
  marker : String
  marker_x : Double
  marker_y : Double
  marker_w : Double
  cells : Array[CellRect]
  add_x : Double
  add_y : Double
  add_w : Double
  add_h : Double
}

#derive(Eq)
priv struct PageInfo {
  w : Double
  h : Double
  top_in_pages : Double
}

#derive(Eq)
priv struct LayoutResult {
  blocks : Array[BlockBox]
  lines : Array[PlacedLine]
  pages : Array[PageInfo]
  page_w : Double
  page_h_min : Double
  content_left : Double
  content_w : Double
  pad_pages : Double
  gap_pages : Double
  total_h : Double
}

fn line_x_at(line : PlacedLine, o : Int) -> Double {
  if o <= line.start || line.segs.length() == 0 {
    return line.x0
  }
  for seg in line.segs {
    if o <= seg.start + seg.n {
      let k = (o - seg.start).clamp(min=0, max=seg.n)
      return seg.prefix[k]
    }
  }
  let last = line.segs[line.segs.length() - 1]
  last.prefix[last.prefix.length() - 1]
}

fn caret_geom(layout : LayoutResult, b : Int, o : Int) -> (Int, Double, Double, Double) {
  if b < 0 || b >= layout.blocks.length() {
    return (0, layout.content_left, layout.pad_pages, 16.0)
  }
  let bb = layout.blocks[b]
  if bb.line0 >= bb.line1 {
    return (bb.page, bb.x, bb.y, 16.0)
  }
  let mut chosen = bb.line1 - 1
  for i = bb.line0; i < bb.line1; i = i + 1 {
    let l = layout.lines[i]
    if o >= l.start && o < l.end {
      chosen = i
      break
    }
  }
  let l = layout.lines[chosen]
  (l.page, line_x_at(l, o), l.text_y, l.size * 1.15)
}

fn pos_on_page(layout : LayoutResult, b : Int) -> Int {
  if b >= 0 && b < layout.blocks.length() {
    layout.blocks[b].page
  } else {
    0
  }
}

fn hit_pos_in_page(
  layout : LayoutResult,
  doc : Doc,
  page : Int,
  lx : Double,
  ly : Double
) -> Pos {
  let mut best : PlacedLine? = None
  let mut best_dist = 1.0e30
  let mut best_cdist = 1.0e30
  for l in layout.lines {
    if l.page != page {
      continue
    }
    let dist = if ly < l.y {
      l.y - ly
    } else if ly > l.y + l.h {
      ly - (l.y + l.h)
    } else {
      0.0
    }
    let cdist = (ly - (l.y + l.h / 2.0)).abs()
    if dist < best_dist || (dist == best_dist && cdist < best_cdist) {
      best_dist = dist
      best_cdist = cdist
      best = Some(l)
    }
  }
  match best {
    None => {
      let pg = page.clamp(min=0, max=layout.pages.length() - 1)
      for b = 0; b < doc.blocks.length(); b = b + 1 {
        if pos_on_page(layout, b) == pg && doc_para(doc, b) is Some(_) {
          return { b, o: 0 }
        }
      }
      { b: 0, o: 0 }
    }
    Some(l) => {
      if l.segs.length() == 0 {
        return { b: l.b, o: l.start }
      }
      let mut seg = l.segs[l.segs.length() - 1]
      for s in l.segs {
        if lx <= s.x + s.adv {
          seg = s
          break
        }
      }
      let mut k = seg.n
      for j = 0; j < seg.n; j = j + 1 {
        let x0 = seg.prefix[j]
        let x1 = seg.prefix[j + 1]
        let mid = x0 + (x1 - x0) * 0.5
        if lx < mid {
          k = j
          break
        }
      }
      let hi = if l.vis_end >= l.start { l.vis_end } else { l.end }
      let off = (seg.start + k).clamp(min=l.start, max=hi)
      { b: l.b, o: off }
    }
  }
}

fn list_marker(p : Para, number : Int) -> String {
  match p.list {
    PList::NoList => ""
    PList::BulletList => {
      let marks = ["\u{2022}", "\u{25e6}", "\u{25aa}"]
      marks[p.level % 3]
    }
    PList::NumberList => number.to_string() + "."
  }
}

priv struct RawSeg {
  start : Int
  n : Int
  vis_n : Int
  text : String
  draw : String
  draw_w : Double
  trail_w : Double
  adv : Double
  size : Double
  fmt : Fmt
  flags : Int
  family : String
  color : Int
  cum : Array[Double]
}

fn raw_seg_make(start : Int, text : String, fmt : Fmt, style : PStyle, zoom : Double) -> RawSeg {
  let cs = text.to_array()
  let n = cs.length()
  let size = run_size_px(style, fmt, zoom)
  let flags = run_flags(style, fmt)
  let family = run_family(style, fmt)
  let color = run_color(style, fmt)
  let full_w = measure_str_cached(text, size, flags, family)
  let mut vis_n = n
  while vis_n > 0 && cs[vis_n - 1].is_whitespace() {
    vis_n = vis_n - 1
  }
  let mut raw_sum = 0.0
  let raw_cws : Array[Double] = []
  for c in cs {
    let w = measure_char_cached(c, size, flags, family)
    raw_cws.push(w)
    raw_sum = raw_sum + w
  }
  let cum : Array[Double] = [0.0]
  let scale = if raw_sum > 0.0 { full_w / raw_sum } else { 1.0 }
  let mut acc = 0.0
  for w in raw_cws {
    acc = acc + w * scale
    cum.push(acc)
  }
  let mut trail_w = 0.0
  for i = vis_n; i < n; i = i + 1 {
    trail_w = trail_w + (raw_cws[i] * scale)
  }
  let draw = char_slice(text, 0, vis_n)
  let draw_w = if vis_n > 0 {
    let m = measure_str_cached(draw, size, flags, family)
    if m > 0.0 { m } else { cum[vis_n] }
  } else {
    0.0
  }
  {
    start,
    n,
    vis_n,
    text,
    draw,
    draw_w,
    trail_w,
    adv: draw_w + trail_w,
    size,
    fmt,
    flags,
    family,
    color,
    cum,
  }
}

fn make_placed_seg(r : RawSeg, x : Double, extra_space_w : Double) -> PlacedSeg {
  let adv = r.adv + (r.n - r.vis_n).to_double() * extra_space_w
  let prefix : Array[Double] = []
  for i = 0; i <= r.n; i = i + 1 {
    prefix.push(x)
  }
  prefix[0] = x
  if r.vis_n > 0 {
    for i = 1; i <= r.vis_n; i = i + 1 {
      let f = if r.cum[r.vis_n] > 0.0 {
        r.cum[i] / r.cum[r.vis_n]
      } else {
        i.to_double() / r.vis_n.to_double()
      }
      prefix[i] = x + r.draw_w * f
    }
  }
  let trail_adv = adv - r.draw_w
  if r.n > r.vis_n {
    for i = (r.vis_n + 1); i <= r.n; i = i + 1 {
      let f = (i - r.vis_n).to_double() / (r.n - r.vis_n).to_double()
      prefix[i] = x + r.draw_w + trail_adv * f
    }
  }
  {
    start: r.start,
    n: r.n,
    vis_n: r.vis_n,
    draw: r.draw,
    x,
    adv,
    size: r.size,
    flags: r.flags,
    family: r.family,
    color: r.color,
    mark: r.fmt.mark,
    under: r.fmt.under,
    strike: r.fmt.strike,
    prefix,
  }
}

priv struct ParaGeom {
  box_rel_h : Double
  pad_top : Double
  lines : Array[PlacedLine]
  marker : String
  marker_w : Double
  left_pad : Double
}

fn layout_para_geom(
  p : Para,
  b : Int,
  number : Int,
  content_left : Double,
  cw : Double,
  spacing : Double,
  zoom : Double
) -> ParaGeom {
  let base_px = pstyle_pt(p.style) * (4.0 / 3.0) * zoom
  let line_mult = spacing * 1.25
  let left_pad = (p.indent + p.level.to_double() * 0.9) * CM * zoom
  let marker = list_marker(p, number)
  let has_marker = marker.length() > 0
  let marker_w = if has_marker { 1.4 * base_px } else { 0.0 }
  let quote_w = if p.style == PStyle::Quote { 1.0 * base_px } else { 0.0 }
  let code_pad = if p.style == PStyle::Code { 0.6 * base_px } else { 0.0 }
  let text_col_x = content_left + left_pad + marker_w + quote_w + code_pad
  let text_col_w = (cw - left_pad - marker_w - quote_w - code_pad).max(40.0)
  let first_px = p.first * CM * zoom
  let pad_top = if p.style == PStyle::H1 { 0.5 * base_px } else { 0.0 }
  let pad_bottom = 0.45 * base_px

  let toks = word_tokens(p)
  let queue : Array[RawSeg] = []
  for t in toks {
    queue.push(raw_seg_make(t.start, t.text, t.fmt, p.style, zoom))
  }
  let out_lines : Array[PlacedLine] = []
  let mut qi = 0
  let mut char_cursor = 0
  let mut rel_y = 0.0
  let mut line_no = 0
  while qi < queue.length() {
    let avail = (if line_no == 0 { text_col_w - first_px } else { text_col_w }).max(40.0)
    let line_x0 = text_col_x + (if line_no == 0 { first_px } else { 0.0 })
    let chosen : Array[RawSeg] = []
    let mut used_w = 0.0
    while qi < queue.length() {
      let item = queue[qi]
      if chosen.length() == 0 {
        if item.adv <= avail || item.n <= 1 {
          chosen.push(item)
          used_w = used_w + item.adv
          qi = qi + 1
        } else {
          let mut fit_k = 1
          let mut acc = 0.0
          for k = 0; k < item.n; k = k + 1 {
            let w = item.cum[k + 1] - item.cum[k]
            if k > 0 && acc + w > avail {
              break
            }
            acc = acc + w
            fit_k = k + 1
          }
          fit_k = fit_k.clamp(min=1, max=item.n - 1)
          let part1 = raw_seg_make(item.start, char_slice(item.text, 0, fit_k), item.fmt, p.style, zoom)
          let part2 = raw_seg_make(
            item.start + fit_k,
            char_slice(item.text, fit_k, item.n),
            item.fmt,
            p.style,
            zoom,
          )
          chosen.push(part1)
          queue[qi] = part2
          used_w = used_w + part1.adv
          break
        }
      } else if used_w + item.adv <= avail + 0.5 {
        chosen.push(item)
        used_w = used_w + item.adv
        qi = qi + 1
      } else {
        break
      }
    }
    let slack = (avail - used_w).max(0.0)
    let start_x = match p.align {
      Align::Left | Align::Justify => line_x0
      Align::Center => line_x0 + slack / 2.0
      Align::Right => line_x0 + slack
    }
    let is_last = qi >= queue.length()
    let mut n_trail_spaces = 0
    for r in chosen {
      n_trail_spaces = n_trail_spaces + (r.n - r.vis_n)
    }
    let extra_per_space = if p.align == Align::Justify && !is_last && n_trail_spaces > 0 {
      (slack / n_trail_spaces.to_double()).min(base_px * 1.2)
    } else {
      0.0
    }
    let segs : Array[PlacedSeg] = []
    let mut cx = start_x
    let mut line_max_size = base_px
    for r in chosen {
      segs.push(make_placed_seg(r, cx, extra_per_space))
      cx = cx + r.adv + (r.n - r.vis_n).to_double() * extra_per_space
      if r.size > line_max_size {
        line_max_size = r.size
      }
    }
    let vis_end = if chosen.length() > 0 {
      let last = chosen[chosen.length() - 1]
      last.start + last.vis_n
    } else {
      char_cursor
    }
    let lh = (line_max_size * line_mult).max(base_px)
    let start_off = char_cursor
    let mut total_chars = 0
    for r in chosen {
      total_chars = total_chars + r.n
    }
    char_cursor = char_cursor + total_chars
    out_lines.push({
      b,
      page: 0,
      y: rel_y,
      h: lh,
      text_y: rel_y + (lh - line_max_size) * 0.5,
      size: line_max_size,
      x0: start_x,
      start: start_off,
      end: char_cursor,
      vis_end,
      segs,
    })
    rel_y = rel_y + lh
    line_no = line_no + 1
  }
  if out_lines.length() == 0 {
    let lh = base_px * line_mult
    out_lines.push({
      b,
      page: 0,
      y: 0.0,
      h: lh,
      text_y: (lh - base_px) * 0.5,
      size: base_px,
      x0: text_col_x + first_px,
      start: 0,
      end: 0,
      vis_end: 0,
      segs: [],
    })
  }
  {
    box_rel_h: pad_top + rel_y + pad_bottom,
    pad_top,
    lines: out_lines,
    marker,
    marker_w,
    left_pad,
  }
}

fn shift_placed_line(l : PlacedLine, page : Int, dy : Double) -> PlacedLine {
  { ..l, page, y: l.y + dy, text_y: l.text_y + dy }
}

fn layout_doc(doc : Doc, zoom : Double) -> LayoutResult {
  let pw_cm = if doc.landscape { 29.7 } else { 21.0 }
  let ph_cm = if doc.landscape { 21.0 } else { 29.7 }
  let pw = pw_cm * CM * zoom
  let ph_min = ph_cm * CM * zoom
  let ml_px = doc.margin_l * CM * zoom
  let mr_px = doc.margin_r * CM * zoom
  let content_left = ml_px
  let cw = (pw - ml_px - mr_px).max(60.0)
  let top_px = 2.54 * CM * zoom
  let avail_h = (ph_min - 2.0 * top_px).max(100.0)

  let blocks_out : Array[BlockBox] = []
  let lines_out : Array[PlacedLine] = []
  let used_per_page : Array[Double] = [0.0]
  let mut page = 0
  let mut used = 0.0
  let mut list_num = 0

  for b = 0; b < doc.blocks.length(); b = b + 1 {
    match doc.blocks[b] {
      BPara(p) => {
        list_num = if p.list == NumberList { list_num + 1 } else { 0 }
        let g = layout_para_geom(p, b, list_num, content_left, cw, doc.spacing, zoom)
        let h = g.box_rel_h
        let forced = p.page_break
        if (forced || used + h > avail_h) && used > 0.0 {
          page = page + 1
          used = 0.0
          used_per_page.push(0.0)
        }
        let y_local = top_px + used
        let dy = y_local + g.pad_top
        let line0 = lines_out.length()
        for l in g.lines {
          lines_out.push(shift_placed_line(l, page, dy))
        }
        let line1 = lines_out.length()
        let marker_y = if line1 > line0 { lines_out[line0].text_y } else { dy }
        blocks_out.push({
          b,
          page,
          x: content_left + g.left_pad,
          y: y_local,
          w: (cw - g.left_pad).max(40.0),
          h,
          is_table: false,
          line0,
          line1,
          marker: g.marker,
          marker_x: content_left + g.left_pad,
          marker_y,
          marker_w: g.marker_w,
          cells: [],
          add_x: 0.0,
          add_y: 0.0,
          add_w: 0.0,
          add_h: 0.0,
        })
        used = used + h
        used_per_page[page] = used
      }
      BTable(t) => {
        list_num = 0
        let base_px = pstyle_pt(PStyle::Normal) * (4.0 / 3.0) * zoom
        let row_h = (28.0 * zoom).max(22.0)
        let cols = t.cols.max(1)
        let rows = ((t.cells.length() + cols - 1) / cols).max(1)
        let cell_w = cw / cols.to_double()
        let h = rows.to_double() * row_h + 4.0 + 22.0 + 0.6 * base_px
        if used + h > avail_h && used > 0.0 {
          page = page + 1
          used = 0.0
          used_per_page.push(0.0)
        }
        let y_local = top_px + used
        let cells : Array[CellRect] = []
        for r = 0; r < rows; r = r + 1 {
          for c = 0; c < cols; c = c + 1 {
            cells.push({
              k: r * cols + c,
              row: r,
              col: c,
              x: content_left + c.to_double() * cell_w,
              y: y_local + r.to_double() * row_h,
              w: cell_w,
              h: row_h,
            })
          }
        }
        let add_y = y_local + rows.to_double() * row_h + 4.0
        blocks_out.push({
          b,
          page,
          x: content_left,
          y: y_local,
          w: cw,
          h,
          is_table: true,
          line0: 0,
          line1: 0,
          marker: "",
          marker_x: 0.0,
          marker_y: 0.0,
          marker_w: 0.0,
          cells,
          add_x: content_left,
          add_y,
          add_w: 76.0,
          add_h: 22.0,
        })
        used = used + h
        used_per_page[page] = used
      }
    }
  }

  let page_count = page + 1
  let pages : Array[PageInfo] = []
  let pad_pages = 1.5 * 16.0 * zoom
  let gap_pages = 1.5 * 16.0 * zoom
  let bottom_pad = 3.0 * 16.0 * zoom
  let mut top = pad_pages
  for k = 0; k < page_count; k = k + 1 {
    let u = if k < used_per_page.length() { used_per_page[k] } else { 0.0 }
    let hk = ph_min.max(u + top_px)
    pages.push({ w: pw, h: hk, top_in_pages: top })
    top = top + hk + gap_pages
  }
  let total_h = (top - gap_pages + bottom_pad).max(ph_min)
  {
    blocks: blocks_out,
    lines: lines_out,
    pages,
    page_w: pw,
    page_h_min: ph_min,
    content_left,
    content_w: cw,
    pad_pages,
    gap_pages,
    total_h,
  }
}

/// `(x0, x1)` selection/highlight span clipped to one line's glyph advances.
fn line_span_x(line : PlacedLine, a : Int, z : Int) -> (Double, Double) {
  let s = a.max(line.start)
  let e = z.min(line.end)
  let x0 = line_x_at(line, s)
  let x1 = line_x_at(line, e)
  (x0, x1.max(x0))
}
