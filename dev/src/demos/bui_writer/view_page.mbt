// Ruler and white A4 page rendering with @demos.kit_canvas + Painter, plus the
// viewport-sized pointer overlay sharing layout.mbt's LayoutResult for hit tests.

fn wavy_pts(x0 : Double, x1 : Double, y : Double, amp : Double) -> Array[(Double, Double)] {
  let pts : Array[(Double, Double)] = []
  if x1 <= x0 {
    return pts
  }
  let n = ((x1 - x0) / 2.2).to_int().max(2)
  for i = 0; i <= n; i = i + 1 {
    let x = x0 + (x1 - x0) * i.to_double() / n.to_double()
    let yy = if i % 2 == 0 { y - amp } else { y + amp }
    pts.push((x, yy))
  }
  pts
}

fn tri_pts(x : Double, y0 : Double, y1 : Double) -> Array[(Double, Double)] {
  [(x - 5.0, y0), (x + 5.0, y0), (x, y1)]
}

fn ruler_view(
  m : Model,
  area_id : Int,
  suffix : String,
  rr : Rect4,
  ruler_x : Double,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let doc = m.doc
  let zoom = m.zoom
  let ml = doc.margin_l
  let mr = doc.margin_r
  let width_cm = if doc.landscape { 29.7 } else { 21.0 }
  let (ind, first) = match doc_para(doc, m.caret.b) {
    Some(p) => (p.indent, p.first)
    None => (0.0, 0.0)
  }
  let cid = "ruler-canvas-" + area_id.to_string()
  let cstyle = @style.Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(rr.w)
    .height(22.0)
    .pointer_events(false)
  let canvas = @demos.kit_canvas(
    cid,
    fn(b : @demos.RectF, p : @demos.Painter) {
      let cm = CM * zoom
      let ox = b.x + ruler_x
      let oy = b.y
      let h = b.h
      p.fill(@demos.RectF::new(b.x, b.y, b.w, b.h), @demos.rgb(0x262626))
      p.fill(@demos.RectF::new(ox, oy + 3.0, width_cm * cm, h - 6.0), @demos.rgb(0x3d3d3d))
      p.fill(@demos.RectF::new(ox + ml * cm, oy + 3.0, (width_cm - ml - mr) * cm, h - 6.0), @demos.rgb(0xe8e8e8))
      let ticks = (width_cm * 4.0).to_int()
      for k = 0; k <= ticks; k = k + 1 {
        let x = ox + k.to_double() * cm / 4.0
        let tall = if k % 4 == 0 { 7.0 } else if k % 2 == 0 { 4.0 } else { 2.5 }
        p.fill(@demos.RectF::new(x, oy + h - 4.0 - tall, 1.0, tall), @demos.rgb(0x666666))
        if k % 4 == 0 && k > 0 {
          let in_light = x >= ox + ml * cm && x <= ox + (width_cm - mr) * cm
          p.text(x - 3.0, oy + 2.0, (k / 4).to_string(), 9.0, @demos.rgb(if in_light { 0x2f2f2f } else { 0xbdbdbd }))
        }
      }
      // Triangles: first-line (top), body indent (bottom), margins (bottom).
      p.polygon(tri_pts(ox + (ml + ind + first) * cm, oy + 2.0, oy + 10.0), @demos.rgb(0x4772b3))
      p.polygon(tri_pts(ox + (ml + ind) * cm, oy + h - 2.0, oy + h - 10.0), @demos.rgb(0x4772b3))
      p.polygon(tri_pts(ox + ml * cm, oy + h - 2.0, oy + h - 10.0), @demos.rgb(0x9a9a9a))
      p.polygon(tri_pts(ox + (width_cm - mr) * cm, oy + h - 2.0, oy + h - 10.0), @demos.rgb(0x9a9a9a))
      // Active drag marker highlight ring.
      match m.ruler_drag {
        Some(mark) => {
          let mx = match mark {
            Mark::LeftMargin => ox + ml * cm
            Mark::RightMargin => ox + (width_cm - mr) * cm
            Mark::Indent => ox + (ml + ind) * cm
            Mark::First => ox + (ml + ind + first) * cm
          }
          p.line([(mx, oy + 1.0), (mx, oy + h - 1.0)], @demos.rgba(0x4772b388U), 2.0)
        }
        None => ()
      }
    },
    style=cstyle,
  )
  let attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(ev : @common.Mouse) {
      emit(RulerDown(area_id, ev.client_pos().x, ev.client_pos().y))
    }))
    .on_mouse("mousemove", @cmd.Emit(fn(ev : @common.Mouse) {
      if m.ruler_drag is Some(_) {
        emit(RulerMove(ev.client_pos().x))
      } else {
        @cmd.none
      }
    }))
    .on_mouse("mouseup", @cmd.Emit(fn(_ev : @common.Mouse) {
      if m.ruler_drag is Some(_) {
        emit(RulerUp)
      } else {
        @cmd.none
      }
    }))
  @html.div(
    id=uid("ruler", suffix),
    style=ruler_style().width(rr.w),
    attrs=attrs,
    [canvas],
  )
}

fn paint_one_page(
  m : Model,
  layout : LayoutResult,
  page_idx : Int,
  b : @demos.RectF,
  p : @demos.Painter
) -> Unit {
  let doc = m.doc
  let zoom = m.zoom
  let hits = if m.side == Side::Find { doc_find(doc, m.query, m.case_sensitive) } else { [] }
  let cur_hit_idx = if hits.is_empty() { -1 } else { m.current.min(hits.length() - 1) }
  let (sa, sz) = sel_range(m)

  // 1. Background boxes (code background, quote bars, table grid + header fill).
  for bb in layout.blocks {
    if bb.page != page_idx {
      continue
    }
    if bb.is_table {
      for cr in bb.cells {
        let fill_c = if cr.row == 0 { @demos.rgb(0xeef1f7) } else { @demos.rgb(doc.tint) }
        p.quad(
          @demos.RectF::new(b.x + cr.x, b.y + cr.y, cr.w, cr.h),
          0.0,
          fill_c,
          @demos.rgb(0xc8ccd4),
          1.0,
        )
      }
    } else {
      match doc_para(doc, bb.b) {
        Some(par) => {
          let base_px = pstyle_pt(par.style) * (4.0 / 3.0) * zoom
          if par.style == PStyle::Code {
            p.quad(
              @demos.RectF::new(b.x + bb.x, b.y + bb.y, bb.w, (bb.h - 0.25 * base_px).max(10.0)),
              0.3 * base_px,
              @demos.rgb(0xf1f2f4),
              @demos.transparent(),
              0.0,
            )
          }
          if par.style == PStyle::Quote {
            p.fill(
              @demos.RectF::new(b.x + bb.x + bb.marker_w, b.y + bb.y, 0.2 * base_px, (bb.h - 0.3 * base_px).max(10.0)),
              @demos.rgb(0xc9d3ea),
            )
          }
        }
        None => ()
      }
    }
  }

  // 2-5. Highlights and inline formatted segments per block/line.
  for bb in layout.blocks {
    if bb.page != page_idx || bb.is_table {
      continue
    }
    match doc_para(doc, bb.b) {
      None => ()
      Some(par) => {
        let base_px = pstyle_pt(par.style) * (4.0 / 3.0) * zoom
        let para_len_v = para_len(par)
        let has_sel = pos_cmp(sa, sz) != 0 && sa.b <= bb.b && bb.b <= sz.b
        let (sel_s, sel_e) = if has_sel {
          (if sa.b == bb.b { sa.o } else { 0 }, if sz.b == bb.b { sz.o } else { para_len_v })
        } else {
          (0, 0)
        }
        let typos = para_typo_ranges(par, m.spelling)

        // Highlights first (text draws over them).
        for li = bb.line0; li < bb.line1; li = li + 1 {
          let l = layout.lines[li]
          for seg in l.segs {
            match seg.mark {
              Some(mc) => {
                if seg.vis_n > 0 {
                  let mw = seg.prefix[seg.vis_n] - seg.x
                  let sy = l.text_y + (l.size - seg.size).max(0.0)
                  p.fill(
                    @demos.RectF::new(b.x + seg.x, b.y + sy - 1.0, mw, seg.size * 1.18),
                    @demos.rgb(mc),
                  )
                }
              }
              None => ()
            }
          }
          if has_sel {
            let x0 = line_x_at(l, sel_s)
            let x1 = line_x_at(l, sel_e)
            if x1 > x0 + 0.2 {
              p.fill(@demos.RectF::new(b.x + x0, b.y + l.y + 0.5, x1 - x0, (l.h - 1.0).max(4.0)), @demos.rgb(0xb8cdf2))
            }
          }
          for hi = 0; hi < hits.length(); hi = hi + 1 {
            let (hb, hs, he) = hits[hi]
            if hb == bb.b && he > l.start && hs < l.end {
              let (x0, x1) = line_span_x(l, hs, he)
              if x1 > x0 + 0.2 {
                p.fill(
                  @demos.RectF::new(b.x + x0, b.y + l.y + 1.0, x1 - x0, (l.h - 2.0).max(4.0)),
                  @demos.rgb(if hi == cur_hit_idx { 0xffa94d } else { 0xffe58a }),
                )
              }
            }
          }
        }

        // Text runs.
        for li = bb.line0; li < bb.line1; li = li + 1 {
          let l = layout.lines[li]
          for seg in l.segs {
            if seg.draw.length() > 0 {
              let sy = l.text_y + (l.size - seg.size).max(0.0)
              p.text_full(
                b.x + seg.x,
                b.y + sy,
                seg.draw,
                seg.size,
                @demos.rgb(seg.color),
                flags=seg.flags,
                family=seg.family,
              )
            }
          }
        }

        // Markers, decorations, squiggles.
        if !bb.marker.is_empty() {
          p.text_full(b.x + bb.marker_x, b.y + bb.marker_y, bb.marker, base_px, @demos.rgb(0x4a4a4a))
        }
        for li = bb.line0; li < bb.line1; li = li + 1 {
          let l = layout.lines[li]
          for seg in l.segs {
            if seg.vis_n == 0 {
              continue
            }
            let ux1 = seg.prefix[seg.vis_n]
            let sy = l.text_y + (l.size - seg.size).max(0.0)
            if seg.under {
              let uy = b.y + sy + seg.size * 1.05
              p.line([(b.x + seg.x, uy), (b.x + ux1, uy)], @demos.rgb(seg.color), 1.0)
            }
            if seg.strike {
              let sty = b.y + sy + seg.size * 0.54
              p.line([(b.x + seg.x, sty), (b.x + ux1, sty)], @demos.rgb(seg.color), 1.0)
            }
          }
          for tr in typos {
            if tr.1 > l.start && tr.0 < l.end {
              let (x0, x1) = line_span_x(l, tr.0, tr.1)
              if x1 > x0 {
                let wy = b.y + l.text_y + l.size * 1.12
                p.line(wavy_pts(b.x + x0, b.x + x1, wy, 1.25), @demos.rgb(0xe5484d), 1.2)
              }
            }
          }
        }

        // .commented::after explicit canvas marker in the right page margin.
        let mut commented = false
        for c in doc.comments {
          if c.block == bb.b {
            commented = true
          }
        }
        if commented {
          let cx = b.x + layout.content_left + layout.content_w + 0.45 * base_px
          let cy = b.y + bb.y + 2.0
          p.quad(
            @demos.RectF::new(cx, cy, 0.35 * base_px, 1.0 * base_px),
            0.2 * base_px,
            @demos.rgb(0xf2c14e),
            @demos.transparent(),
            0.0,
          )
        }
      }
    }
  }

  // 6. Caret on this page (blue 2px bar).
  let (cpage, cx, cy, ch) = caret_geom(layout, m.caret.b, m.caret.o)
  if cpage == page_idx {
    p.fill(@demos.RectF::new(b.x + cx - 1.0, b.y + cy, 2.0, ch), @demos.rgb(0x2f6df6))
  }
}

fn abs_wd_btn(
  id : String,
  label : String,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  state : Int,
  attrs : @html.Attrs
) -> @ui.Html {
  wd_canvas(
    id,
    @style.Style::new()
      .absolute()
      .left(x)
      .top(y)
      .width(w)
      .height(h)
      .pointer_events(true)
      .z_index(5),
    attrs,
    fn(bx, by, ww, hh) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(bx, by, ww, hh))
          .with_text(label)
          .with_state(state)
          .with_align(1),
      ]
    },
  )
}

fn pages_view(
  m : Model,
  layout : LayoutResult,
  area_id : Int,
  main_rect : Rect4,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let suffix = if area_id == primary_doc_area(m) { "" } else { "-a" + area_id.to_string() }
  let overlay_attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(ev : @common.Mouse) {
      emit(PageDown(area_id, ev.client_pos().x, ev.client_pos().y))
    }))
    .on_mouse("mousemove", @cmd.Emit(fn(ev : @common.Mouse) {
      if m.dragging {
        emit(PageMove(ev.client_pos().x, ev.client_pos().y))
      } else {
        @cmd.none
      }
    }))
    .on_mouse("mouseup", @cmd.Emit(fn(_ev : @common.Mouse) {
      if m.dragging { emit(PageUp) } else { @cmd.none }
    }))
  let overlay = @html.div(
    style=@style.Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(main_rect.w)
      .height(main_rect.h)
      .pointer_events(true),
    attrs=overlay_attrs,
    [@html.nothing],
  )

  let page_kids_all : Array[@html.Html] = []
  for k = 0; k < layout.pages.length(); k = k + 1 {
    let pinfo = layout.pages[k]
    let px = (main_rect.w - pinfo.w) / 2.0
    let py = pinfo.top_in_pages
    let pstyle = page_style(pinfo.w, pinfo.h, px, py, m.doc.tint, m.zoom)
    let cid = "page-canvas-" + area_id.to_string() + "-" + k.to_string()
    let cstyle = @style.Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(pinfo.w)
      .height(pinfo.h)
      .pointer_events(false)
    let page_children : Array[@html.Html] = []
    page_children.push(
      @demos.kit_canvas(
        cid,
        fn(b : @demos.RectF, p : @demos.Painter) { paint_one_page(m, layout, k, b, p) },
        style=cstyle,
      ),
    )
    // Word span anchors `w{b}_{start}` and block anchors `blk{b}` (exact upstream ids).
    for bb in layout.blocks {
      if bb.page != k {
        continue
      }
      page_children.push(
        @html.div(
          id=uid("blk" + bb.b.to_string(), suffix),
          style=word_box_style(bb.x, bb.y, bb.w, bb.h),
          [@html.nothing],
        ),
      )
      if !bb.is_table {
        for li = bb.line0; li < bb.line1; li = li + 1 {
          let l = layout.lines[li]
          for seg in l.segs {
            page_children.push(
              @html.div(
                id=uid("w" + bb.b.to_string() + "_" + seg.start.to_string(), suffix),
                style=word_box_style(seg.x, l.y, seg.adv, l.h),
                [@html.nothing],
              ),
            )
          }
        }
      } else {
        match doc_block_table(m.doc, bb.b) {
          Some(t) => {
            for cr in bb.cells {
              if cr.k >= 0 && cr.k < t.cells.length() {
                let input_id = uid("c" + bb.b.to_string() + "_" + cr.k.to_string(), suffix)
                let cell_idx = cr.k
                let block_idx = bb.b
                let ist = {
                  ..cell_input_style(cr, cr.row == 0),
                  font_size: Some((11.5 * m.zoom).max(9.0)),
                }
                page_children.push(
                  @html.input(
                    input_type=@html.InputType::Text,
                    value=t.cells[cr.k],
                    id=input_id,
                    style=ist,
                    on_input=@cmd.Emit(fn(s : String) { emit(CellInput(block_idx, cell_idx, s)) }),
                    attrs=@html.Attrs::build()
                      .on_focus(fn(_ev) { emit(FocusField(input_id)) })
                      .on_blur(fn(_ev) { emit(BlurField(input_id)) }),
                  ),
                )
              }
            }
            let add_id = uid("addrow" + bb.b.to_string(), suffix)
            page_children.push(
              abs_wd_btn(
                add_id,
                "+ Row",
                bb.add_x,
                bb.add_y,
                bb.add_w,
                bb.add_h,
                wd_hover_state(m, add_id),
                btn_attrs(add_id, m, emit, emit(AddRowMsg(bb.b))),
              ),
            )
          }
          None => ()
        }
      }
    }
    page_children.push(
      @html.div(
        style=folio_style(pinfo.w, pinfo.h, m.zoom),
        (k + 1).to_string() + " / " + layout.pages.length().to_string(),
      ),
    )
    page_kids_all.push(@html.div(id=uid("page" + k.to_string(), suffix), style=pstyle, page_children))
  }

  let inner = @html.div(
    style=@style.Style::new()
      .absolute()
      .left(0.0)
      .top(-m.scroll_y)
      .width(main_rect.w)
      .height(layout.total_h)
      .pointer_events(false),
    page_kids_all,
  )
  let pages_attrs = @html.Attrs::build()
    .on_wheel(fn(ev) {
      match ev {
        @html.ScrollData(s) => emit(WheelPages(s.offset_pos().y))
        _ => @cmd.none
      }
    })
  @html.div(
    id=uid("pages", suffix),
    style=pages_style(main_rect.w, main_rect.h).left(0.0).top(0.0),
    attrs=pages_attrs,
    [overlay, inner],
  )
}
