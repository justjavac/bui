// Spreadsheet editor: toolbar header, formula bar, grid, sheet-tab footer, sidebar.

fn tb_btn_style(w : Double) -> @style.Style {
  @style.Style::new().width(w).height(20.0).shrink(1.0)
}

fn tb_menu_style(w : Double) -> @style.Style {
  @style.Style::new().width(w).height(20.0).shrink(1.0)
}

fn tb_lbl_style(w : Double) -> @style.Style {
  hdr_lbl_style().width(w)
}

fn lbl_div(w : Double, text : String) -> @ui.Html {
  @html.div(style=tb_lbl_style(w), text)
}

fn input_dom_attrs(fid : String, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build()
    .on_focus(fn(_ev) { emit(InputFocusMsg(fid)) })
    .on_blur(fn(_ev) { emit(InputBlurMsg(fid)) })
    .on_key("keydown", @cmd.Emit(fn(k : @common.Keyboard) {
      if k.key() == "Escape" {
        emit(InputEscMsg(fid))
      } else {
        @cmd.none
      }
    }))
}

fn toolbar_view(m : Model, emit : @cmd.Emit[Msg], menu_y : Double) -> @ui.Html {
  let sh = cur_sheet(m)
  let f = sheet_fmt(sh, m.ui.cur.0, m.ui.cur.1)
  let kids : Array[@ui.Html] = []
  kids.push(
    bl_button("undo", "Undo", tb_btn_style(44.0), if m.undo.length() > 0 { 0 } else { @kit.WS_DISABLED }, m.hover_w, emit(UndoAction), emit),
  )
  kids.push(
    bl_button("redo", "Redo", tb_btn_style(44.0), if m.redo.length() > 0 { 0 } else { @kit.WS_DISABLED }, m.hover_w, emit(RedoAction), emit),
  )
  kids.push(@html.div(style=hdr_sep_style(), [@html.nothing]))
  kids.push(
    bl_check("bold", "Bold", tb_btn_style(50.0), f.bold, m.hover_w, emit(BoldAction), emit),
  )
  kids.push(lbl_div(28.0, "Align"))
  kids.push(
    bl_menu_btn("align", align_label(f.align), tb_menu_style(72.0), m.open_menu == "align", menu_y, m.hover_w, emit),
  )
  kids.push(lbl_div(34.0, "Format"))
  kids.push(
    bl_menu_btn("numfmt", num_fmt_label(f.num), tb_menu_style(84.0), m.open_menu == "numfmt", menu_y, m.hover_w, emit),
  )
  kids.push(lbl_div(44.0, "Decimals"))
  let dec_val = if m.num_edit == "decimals" { m.num_draft + "|" } else { f.decimals.to_string() }
  kids.push(bl_number("decimals", "decimals", dec_val, tb_num_style(50.0), m.hover_w, emit))
  kids.push(@html.div(style=hdr_sep_style(), [@html.nothing]))
  kids.push(lbl_div(22.0, "Fill"))
  kids.push(
    bl_swatch("swfill", f.fill.unwrap_or(0x2c2c2c), 1.0, tb_btn_style(30.0), "fill", menu_y, m.hover_w, emit),
  )
  kids.push(lbl_div(24.0, "Text"))
  kids.push(
    bl_swatch("swink", f.color.unwrap_or(0xdedede), 1.0, tb_btn_style(30.0), "ink", menu_y, m.hover_w, emit),
  )
  kids.push(
    bl_button("nofill", "Plain", tb_btn_style(40.0), 0, m.hover_w, emit(PlainAction), emit),
  )
  kids.push(@html.div(style=hdr_sep_style(), [@html.nothing]))
  kids.push(
    bl_button("sortasc", "Sort A→Z", tb_btn_style(58.0), 0, m.hover_w, emit(SortAction(false)), emit),
  )
  kids.push(
    bl_button("sortdesc", "Sort Z→A", tb_btn_style(58.0), 0, m.hover_w, emit(SortAction(true)), emit),
  )
  kids.push(
    bl_button("tochart", "Chart Selection", tb_btn_style(98.0), 0, m.hover_w, emit(ChartSelectionAction), emit),
  )
  kids.push(
    bl_button("sidebar", if m.ui.sidebar { "Hide Sidebar" } else { "Sidebar" }, tb_btn_style(76.0), 0, m.hover_w, emit(SidebarToggleAction), emit),
  )
  @html.div(style=hdr_style(), kids)
}

fn formula_bar_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let (a, b) = sel_of(m.ui)
  let name_str = if a == b { addr(a) } else { addr(a) + ":" + addr(b) }
  let raw = match m.ui.draft {
    Some(d) => d
    None => sheet_raw(cur_sheet(m), m.ui.cur.0, m.ui.cur.1)
  }
  let name_val = if m.input_focus == "name" { m.name_text } else { name_str }
  let fx_val = if m.input_focus == "formula" { m.fx_text } else { raw }
  @html.div(style=fx_bar_style(), [
    input_slot(
      m.slot_gen % 2,
      @style.Style::new().width(96.0).height(24.0).flex_row().align(@style.Align::Center).shrink(0.0),
      @html.input(
        input_type=@html.InputType::Text,
        id="name",
        value=name_val,
        style=native_text_style(96.0, 22.0).shrink(0.0),
        on_input=@cmd.Emit(fn(s : String) { emit(InputTextMsg("name", s)) }),
        on_change=@cmd.Emit(fn(s : String) { emit(InputCommitMsg("name", s)) }),
        attrs=input_dom_attrs("name", emit),
      ),
    ),
    @html.div(style=fx_label_style(), "ƒx"),
    input_slot(
      (m.slot_gen + 1) % 2,
      @style.Style::new().flex_row().align(@style.Align::Center).grow(1.0).shrink(1.0).height(24.0),
      @html.input(
        input_type=@html.InputType::Text,
        id="formula",
        value=fx_val,
        placeholder="Type a value or =formula",
        style=native_formula_style(),
        on_input=@cmd.Emit(fn(s : String) { emit(InputTextMsg("formula", s)) }),
        on_change=@cmd.Emit(fn(s : String) { emit(InputCommitMsg("formula", s)) }),
        attrs=input_dom_attrs("formula", emit),
      ),
    ),
  ])
}

fn footer_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let kids : Array[@ui.Html] = []
  for i = 0; i < m.book.sheets.length(); i = i + 1 {
    let sh = m.book.sheets[i]
    kids.push(
      @html.div(
        id="tab" + i.to_string(),
        style=tab_style(i == m.ui.sheet),
        on_click=emit(GoSheetAction(i)),
        sh.name,
      ),
    )
  }
  kids.push(
    bl_button("addsheet", "+", @style.Style::new().width(28.0).height(22.0).shrink(0.0), 0, m.hover_w, emit(AddSheetAction), emit),
  )
  kids.push(@html.span(style=status_style(), m.ui.status))
  kids.push(@html.div(style=@style.Style::new().grow(1.0).shrink(1.0).pointer_events(false), [@html.nothing]))
  let (sum, count, avg) = sel_stats(m)
  let avg_s = match avg {
    Some(a) => grouped(a, 2)
    None => "—"
  }
  let stats_txt = "Sum " + grouped(sum, 2) + "   Average " + avg_s + "   Count " + count.to_string()
  kids.push(@html.span(style=stats_style(), stats_txt))
  @html.div(style=foot_style(), kids)
}

fn row_kv(k : String, v : String) -> @ui.Html {
  @html.div(style=row_style(), [
    @html.span(style=row_k_style(), k),
    @html.span(style=row_v_style(), v),
  ])
}

fn side_panel(
  idx : Int,
  title : String,
  area_id : Int,
  body_kids : Array[@ui.Html],
  m : Model,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let open = if idx >= 0 && idx < m.side_open.length() { m.side_open[idx] } else { true }
  let ph_style = @style.Style::new().width_dim(@style.Dim::pct(100.0)).height(24.0)
  let kids : Array[@ui.Html] = [
    bl_panel_header(
      "side-ph-" + area_id.to_string() + "-" + idx.to_string(),
      title,
      open,
      ph_style,
      m.hover_w,
      emit(SidebarPanelToggle(idx)),
      emit,
    ),
  ]
  if open {
    for k in body_kids {
      kids.push(k)
    }
  }
  @html.div(style=side_details_style(), kids)
}

fn sidebar_view(m : Model, emit : @cmd.Emit[Msg], area_id : Int) -> @ui.Html {
  let at = m.ui.cur
  let sh = cur_sheet(m)
  let f = sheet_fmt(sh, at.0, at.1)
  let v = computed_at(m.computed, m.ui.sheet, at.0, at.1)
  let kind = match v {
    ValEmpty => "Empty"
    ValNum(_) => "Number"
    ValText(_) => "Text"
    ValBool(_) => "Logical"
    ValErr(_) => "Error"
  }
  let (sum, count, avg) = sel_stats(m)
  let avg_s = match avg {
    Some(a) => grouped(a, 2)
    None => "—"
  }
  let mm_s = match sel_min_max(m) {
    Some((lo, hi)) => grouped(lo, 0) + " / " + grouped(hi, 0)
    None => "—"
  }
  let (a, b) = sel_of(m.ui)
  let cell_rows = [
    row_kv("Address", addr(at)),
    row_kv("Kind", kind),
    row_kv("Shows", show_val(v, f)),
    row_kv("Value", val_text(v)),
    row_kv("Raw", sheet_raw(sh, at.0, at.1)),
  ]
  let sel_rows = [
    row_kv("Range", addr(a) + ":" + addr(b)),
    row_kv("Count", count.to_string()),
    row_kv("Sum", grouped(sum, 2)),
    row_kv("Average", avg_s),
    row_kv("Min / Max", mm_s),
  ]
  let colw_val = if m.num_edit == "colw" {
    m.num_draft + "|"
  } else {
    fixed_str(sh.widths[at.1], 0)
  }
  let col_rows = [
    @html.div(style=row_style(), [
      @html.span(style=row_k_style(), "Width of " + col_name(at.1)),
      bl_number("colw", "colw", colw_val, @style.Style::new().width(104.0).height(20.0).shrink(0.0), m.hover_w, emit),
    ]),
    @html.p(style=help_p_style(), "Drag the field, or click it and type math: 92*1.5"),
  ]
  let sn_editing = m.text_edit == "sheetname"
  let sn_text = if sn_editing { m.text_draft + "|" } else { sh.name }
  let sheet_rows = [
    @html.div(style=row_style(), [
      @html.span(style=row_k_style(), "Name"),
      bl_text_field("sheetname", "sheetname", sn_text, sn_editing, @style.Style::new().width(130.0).height(22.0).shrink(0.0), m.hover_w, emit),
    ]),
    row_kv("Cells in use", sh.cells.length().to_string()),
    row_kv("Undo steps", if m.undo.length() > 0 { "yes" } else { "none" }),
  ]
  @html.div(style=side_style(), [
    side_panel(0, "Cell", area_id, cell_rows, m, emit),
    side_panel(1, "Selection", area_id, sel_rows, m, emit),
    side_panel(2, "Column", area_id, col_rows, m, emit),
    side_panel(3, "Sheet", area_id, sheet_rows, m, emit),
  ])
}

fn cell_align_mode(f : Fmt, is_num : Bool) -> String {
  match f.align {
    AlAuto => if is_num { "n" } else { "start" }
    AlLeft => "start"
    AlCenter => "mid"
    AlRight => "end"
  }
}

priv struct CellDraw {
  x : Double
  y : Double
  w : Double
  mode : String
  bold : Bool
  bg : Int
  fg : Int
  text : String
  editing : Bool
  draft : String
}

priv struct HeadDraw {
  x : Double
  y : Double
  w : Double
  label : String
  on : Bool
}

fn est_text_w(s : String, bold : Bool) -> Double {
  s.to_array().length().to_double() * (if bold { 7.4 } else { 6.9 })
}

fn paint_grid_canvas(
  b : @demos.RectF,
  p : @demos.Painter,
  ww : Double,
  wh : Double,
  chs : Array[HeadDraw],
  rhs : Array[HeadDraw],
  cells : Array[CellDraw]
) -> Unit {
  let ox = b.x
  let oy = b.y
  p.fill(@demos.RectF::new(ox, oy, ww, wh), @demos.rgb(0x262626))
  let grid_line = @demos.rgb(0x383838)
  let head_line = @demos.rgb(0x2a2a2a)
  for c in cells {
    p.fill(@demos.RectF::new(ox + c.x, oy + c.y, c.w, ROW_H), @demos.rgb(c.bg))
  }
  for c in cells {
    if c.editing || c.text.length() > 0 {
      let fg = @demos.rgb(c.fg)
      let flags = if c.bold { @kit.FONT_BOLD } else { 0 }
      p.with_clip(@demos.RectF::new(ox + c.x, oy + c.y, c.w, ROW_H), fn(pp : @demos.Painter) {
        if c.editing {
          let tx = ox + c.x + 6.0
          let ty = oy + c.y + ROW_H / 2.0
          pp.text_full(tx, ty, c.draft, 12.0, fg, flags=flags, anchor=@kit.ANCHOR_W)
          let caret_x = tx + est_text_w(c.draft, c.bold) + 1.0
          pp.fill(@demos.RectF::new(caret_x, oy + c.y + 5.0, 1.5, 14.0), @demos.rgb(0xffffff))
        } else {
          let ty = oy + c.y + ROW_H / 2.0
          match c.mode {
            "n" | "end" =>
              pp.text_full(ox + c.x + c.w - 6.0, ty, c.text, 12.0, fg, flags=flags, anchor=@kit.ANCHOR_E)
            "mid" =>
              pp.text_full(ox + c.x + c.w / 2.0, ty, c.text, 12.0, fg, flags=flags, anchor=0)
            _ =>
              pp.text_full(ox + c.x + 6.0, ty, c.text, 12.0, fg, flags=flags, anchor=@kit.ANCHOR_W)
          }
        }
      })
    }
    p.fill(@demos.RectF::new(ox + c.x + c.w - 1.0, oy + c.y, 1.0, ROW_H), grid_line)
    p.fill(@demos.RectF::new(ox + c.x, oy + c.y + ROW_H - 1.0, c.w, 1.0), grid_line)
  }
  for h in chs {
    let bg = if h.on { 0x4a5a78 } else { 0x3a3a3a }
    p.fill(@demos.RectF::new(ox + h.x, oy + h.y, h.w, ROW_H), @demos.rgb(bg))
    p.fill(@demos.RectF::new(ox + h.x + h.w - 1.0, oy + h.y, 1.0, ROW_H), head_line)
    p.fill(@demos.RectF::new(ox + h.x, oy + h.y + ROW_H - 1.0, h.w, 1.0), head_line)
    p.text_full(ox + h.x + h.w / 2.0, oy + h.y + ROW_H / 2.0, h.label, 11.0, @demos.rgb(if h.on { 0xffffff } else { 0xa6a6a6 }), anchor=0)
  }
  for h in rhs {
    let bg = if h.on { 0x4a5a78 } else { 0x3a3a3a }
    p.fill(@demos.RectF::new(ox + h.x, oy + h.y, h.w, ROW_H), @demos.rgb(bg))
    p.fill(@demos.RectF::new(ox + h.x + h.w - 1.0, oy + h.y, 1.0, ROW_H), head_line)
    p.fill(@demos.RectF::new(ox + h.x, oy + h.y + ROW_H - 1.0, h.w, 1.0), head_line)
    p.text_full(ox + h.x + h.w / 2.0, oy + h.y + ROW_H / 2.0, h.label, 11.0, @demos.rgb(if h.on { 0xffffff } else { 0xa6a6a6 }), anchor=0)
  }
  p.fill(@demos.RectF::new(ox, oy, HEAD_W, ROW_H), @demos.rgb(0x3a3a3a))
  p.fill(@demos.RectF::new(ox + HEAD_W - 1.0, oy, 1.0, ROW_H), head_line)
  p.fill(@demos.RectF::new(ox, oy + ROW_H - 1.0, HEAD_W, 1.0), head_line)
  p.text_full(ox + HEAD_W / 2.0, oy + ROW_H / 2.0, "◢", 11.0, @demos.rgb(0xa6a6a6), anchor=0)
}

fn hit_box_style(x : Double, y : Double, w : Double, h : Double) -> @style.Style {
  box_rect_style(x, y, w, h).bg(@style.Color::transparent())
}

fn grid_main_view(m : Model, emit : @cmd.Emit[Msg], main_win : Rect4, area_id : Int) -> @ui.Html {
  let sh = cur_sheet(m)
  let s_idx = m.ui.sheet
  let (a, b) = sel_of(m.ui)
  let wrap_w = main_win.2
  let wrap_h = main_win.3
  let wrap_x = main_win.0

  let cols : Array[Int] = []
  for c = m.ui.left; c < COLS; c = c + 1 {
    let x = grid_col_x(sh, m.ui.left, c)
    if x - HEAD_W > VIEW_W || (cols.length() > 0 && x >= wrap_w) {
      break
    }
    cols.push(c)
  }
  if cols.length() == 0 && m.ui.left < COLS {
    cols.push(m.ui.left)
  }

  let cells_paint : Array[CellDraw] = []
  let chs : Array[HeadDraw] = []
  let rhs : Array[HeadDraw] = []
  let hit_kids : Array[@ui.Html] = []

  hit_kids.push(
    @html.div(
      id="corner",
      style=hit_box_style(0.0, 0.0, HEAD_W, ROW_H),
      attrs=@html.Attrs::build().on_mouse("mousedown", @cmd.Emit(fn(_mo : @common.Mouse) { emit(CornerPress) })),
      [@html.nothing],
    ),
  )
  for c in cols {
    let cx = grid_col_x(sh, m.ui.left, c)
    let on = c >= a.1 && c <= b.1
    chs.push({ x: cx, y: 0.0, w: sh.widths[c], label: col_name(c), on })
    hit_kids.push(
      @html.div(
        id="ch" + c.to_string(),
        style=hit_box_style(cx, 0.0, sh.widths[c], ROW_H),
        attrs=@html.Attrs::build().on_mouse("mousedown", @cmd.Emit(fn(_mo : @common.Mouse) { emit(ColHeadPress(c)) })),
        [@html.nothing],
      ),
    )
  }

  let max_last = (m.ui.top + rows_shown(m).min(VIEW_ROWS)).min(ROWS)
  let mut last = m.ui.top
  while last < max_last && grid_row_y(m.ui.top, last) + ROW_H <= wrap_h + 0.0001 {
    last = last + 1
  }
  for r = m.ui.top; r < last; r = r + 1 {
    let ry = grid_row_y(m.ui.top, r)
    let r_on = r >= a.0 && r <= b.0
    rhs.push({ x: 0.0, y: ry, w: HEAD_W, label: (r + 1).to_string(), on: r_on })
    hit_kids.push(
      @html.div(
        id="rh" + r.to_string(),
        style=hit_box_style(0.0, ry, HEAD_W, ROW_H),
        attrs=@html.Attrs::build().on_mouse("mousedown", @cmd.Emit(fn(_mo : @common.Mouse) { emit(RowHeadPress(r)) })),
        [@html.nothing],
      ),
    )
    let mut k = 0
    while k < cols.length() {
      let span = spill_count(m, (r, cols[k]), cols, k + 1, a, b)
      let c0 = cols[k]
      let mut cw = 0.0
      for j = k; j <= k + span && j < cols.length(); j = j + 1 {
        cw = cw + sh.widths[cols[j]]
      }
      let cx = grid_col_x(sh, m.ui.left, c0)
      let f = sheet_fmt(sh, r, c0)
      let v = computed_at(m.computed, s_idx, r, c0)
      let editing = m.ui.draft is Some(_) && r == m.ui.cur.0 && c0 == m.ui.cur.1
      let inside = r >= a.0 && r <= b.0 && c0 >= a.1 && c0 <= b.1 && a != b
      let is_num = v is ValNum(_)
      let is_err = v is ValErr(_)
      let bg_hex = if editing {
        0x1d1d1d
      } else {
        match f.fill {
          Some(fc) => if inside { blend(fc, 0x4772b3) } else { fc }
          None => if inside { 0x34405a } else { 0x2c2c2c }
        }
      }
      let fg_hex = if editing {
        0xffffff
      } else {
        match f.color {
          Some(cc) => cc
          None => if is_err { 0xff7b6e } else { 0xdedede }
        }
      }
      let mode = if editing { "start" } else { cell_align_mode(f, is_num) }
      let shown = if editing { "" } else { show_val(v, f) }
      cells_paint.push({
        x: cx, y: ry, w: cw, mode, bold: f.bold, bg: bg_hex, fg: fg_hex,
        text: shown, editing, draft: m.ui.draft.unwrap_or(""),
      })
      let col_start = k
      let col_end = (k + span).min(cols.length() - 1)
      let attrs = @html.Attrs::build()
        .on_mouse("mousedown", @cmd.Emit(fn(mo : @common.Mouse) {
          let rel_x = mo.client_pos().x - wrap_x
          let mut hit_c = c0
          for j = col_start + 1; j <= col_end; j = j + 1 {
            let next_x = grid_col_x(sh, m.ui.left, cols[j])
            if rel_x >= next_x {
              hit_c = cols[j]
            }
          }
          emit(CellPress(r, hit_c))
        }))
        .on_dblclick(fn(_ev) { emit(CellDblClick(r, c0)) })
      hit_kids.push(
        @html.div(
          id="c" + r.to_string() + "_" + c0.to_string(),
          style=hit_box_style(cx, ry, cw, ROW_H),
          attrs=attrs,
          [@html.nothing],
        ),
      )
      k = k + 1 + span
    }
  }
  for c in cols {
    let gx = grid_col_x(sh, m.ui.left, c) + sh.widths[c] - 4.0
    hit_kids.push(
      @html.div(
        id="grip" + c.to_string(),
        style=grip_style(gx, 0.0, m.hover_grip == c),
        attrs=@html.Attrs::build()
          .on_mouse("mousedown", @cmd.Emit(fn(mo : @common.Mouse) {
            emit(GripPressAt(c, mo.client_pos().x))
          }))
          .on_mouseenter(fn(_ev) { emit(GripHoverChange(c)) })
          .on_mouseleave(fn(_ev) { emit(GripHoverChange(-1)) }),
        [@html.nothing],
      ),
    )
  }

  let canvas_kid = @demos.kit_canvas(
    "grid-canvas-" + area_id.to_string(),
    fn(bx : @demos.RectF, p : @demos.Painter) {
      paint_grid_canvas(bx, p, wrap_w, wrap_h, chs, rhs, cells_paint)
    },
    style=box_rect_style(0.0, 0.0, wrap_w, wrap_h).pointer_events(false),
  )
  let hit_layer = @html.div(
    style=box_rect_style(0.0, 0.0, wrap_w, wrap_h).bg(@style.Color::transparent()),
    attrs=@html.Attrs::build().on_click(fn(_ev) { emit(ClosePopups) }),
    hit_kids,
  )
  let (sx, sy, sw, sh_h) = grid_rect_of(sh, m.ui.top, m.ui.left, a, b)
  let (cur_r, cur_c) = m.ui.cur
  let (ax, ay, aw, ah) = grid_rect_of(sh, m.ui.top, m.ui.left, (cur_r, cur_c), (cur_r, cur_c))

  let fillbox_kid : @ui.Html = match m.ui.drag {
    Some(DragFill(t)) => {
      let end = if t.0 > b.0 && t.0 - b.0 >= (t.1 - b.1).max(0) {
        (t.0, b.1)
      } else {
        (b.0, t.1.max(b.1))
      }
      let (fx, fy, fw, fh) = grid_rect_of(sh, m.ui.top, m.ui.left, a, end)
      @html.div(style=fillbox_style(fx, fy, fw, fh), [@html.nothing])
    }
    _ => @html.nothing
  }
  let flash_kid : @ui.Html = match m.ui.flash_rect {
    Some((fa, fb)) =>
      if m.ui.flash > 0 {
        let (fx, fy, fw, fh) = grid_rect_of(sh, m.ui.top, m.ui.left, fa, fb)
        @html.div(id="flash" + m.ui.flash.to_string(), style=flash_style(fx, fy, fw, fh, m.ui.flash), [@html.nothing])
      } else {
        @html.nothing
      }
    None => @html.nothing
  }
  let handle_kid : @ui.Html = if m.ui.draft is None {
    @html.div(
      id="fill",
      style=handle_style(sx + sw - 6.0, sy + sh_h - 6.0),
      attrs=@html.Attrs::build().on_mouse("mousedown", @cmd.Emit(fn(_mo : @common.Mouse) { emit(FillPress) })),
      [@html.nothing],
    )
  } else {
    @html.nothing
  }

  let wrap_kids : Array[@ui.Html] = [
    canvas_kid,
    hit_layer,
    @html.div(style=selbox_style(sx, sy, sw, sh_h), [@html.nothing]),
    @html.div(style=active_box_style(ax, ay, aw, ah), [@html.nothing]),
    fillbox_kid,
    flash_kid,
    handle_kid,
  ]
  let wrap_attrs = @html.Attrs::build()
    .tabindex(0)
    .on_wheel(fn(ev) {
      match ev {
        @html.ScrollData(s) => emit(WrapWheel(s.offset_pos().y))
        _ => @cmd.none
      }
    })
  @html.div(
    id="wrap",
    style=wrap_style(),
    attrs=wrap_attrs,
    wrap_kids,
  )
}

fn sheet_editor_view(m : Model, emit : @cmd.Emit[Msg], b : AreaBox) -> @ui.Html {
  let rl = editor_regions(b.ed, b, m.ui.sidebar)
  let kids : Array[@ui.Html] = []
  let main_inner = match b.ed {
    EdSpreadsheet => grid_main_view(m, emit, rl.main, b.id)
    EdChart => chart_body_view(m, emit, b, rl.main.2, rl.main.3)
    EdFunctions => help_body_view(m, emit, b, rl.main.2, rl.main.3)
  }
  kids.push(
    @html.div(
      style=box_rect_style(rl.main.0 - b.x, rl.main.1 - b.y, rl.main.2, rl.main.3)
        .border_box()
        .overflow(@style.Overflow::Hidden)
        .bg(if b.ed == EdFunctions { sc(0x303030) } else { sc(0x262626) }),
      [main_inner],
    ),
  )
  match rl.header {
    Some(r) => {
      let menu_y = r.1 + r.3 + 1.0
      let inner = if b.ed == EdSpreadsheet {
        toolbar_view(m, emit, menu_y)
      } else if b.ed == EdChart {
        chart_toolbar_view(m, emit, menu_y)
      } else {
        @html.div(style=hdr_style(), [@html.nothing])
      }
      kids.push(
        @html.div(
          style=region_box_style("header", r, b.x, b.y),
          attrs=@html.Attrs::build().on_mouse("contextmenu", @cmd.Emit(fn(mo : @common.Mouse) {
            let p = mo.client_pos()
            emit(EditorMenuShow(b.id, p.x, p.y))
          })),
          [inner],
        ),
      )
    }
    None => kids.push(@html.nothing)
  }
  match rl.tool_header {
    Some(r) =>
      kids.push(
        @html.div(style=region_box_style("tool_header", r, b.x, b.y), [formula_bar_view(m, emit)]),
      )
    None => kids.push(@html.nothing)
  }
  match rl.footer {
    Some(r) =>
      kids.push(
        @html.div(style=region_box_style("footer", r, b.x, b.y), [footer_view(m, emit)]),
      )
    None => kids.push(@html.nothing)
  }
  match rl.sidebar {
    Some(r) =>
      kids.push(
        @html.div(style=region_box_style("sidebar", r, b.x, b.y), [sidebar_view(m, emit, b.id)]),
      )
    None => kids.push(@html.nothing)
  }
  let ctx_attrs = if b.ed == EdFunctions {
    @html.Attrs::build().on_mouse("contextmenu", @cmd.Emit(fn(mo : @common.Mouse) {
      let p = mo.client_pos()
      emit(EditorMenuShow(b.id, p.x, p.y))
    }))
  } else {
    @html.Attrs::build().on_mouse("mousedown", @cmd.Emit(fn(_mo : @common.Mouse) { emit(AreaActive(b.id)) }))
  }
  @html.div(
    id="area-" + b.id.to_string(),
    style=area_container_style(b),
    attrs=ctx_attrs
      .on_mouseenter(fn(_ev) { emit(AreaHover(b.id)) }),
    kids,
  )
}
