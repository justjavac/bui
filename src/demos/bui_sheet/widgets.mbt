// Blender native widget canvases (kit WidgetDraw via @ui.canvas) and popup menus.

const WD_FLAT : Int = 256
const WD_OPEN : Int = 512

fn wd_canvas(
  id : String,
  style : @style.Style,
  attrs : @html.Attrs,
  make : (Double, Double, Double, Double) -> Array[@kit.WidgetDraw]
) -> @ui.Html {
  @ui.canvas(
    id,
    fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
      let list = make(x, y, w, h)
      for wd in list {
        r.draw_widget(wd)
      }
    },
    style=style.block(),
    attrs=attrs,
  )
}

fn hover_bit(hover_w : String, id : String) -> Int {
  if hover_w == id { @kit.WS_HOVER } else { 0 }
}

fn bl_button(
  id : String,
  label : String,
  style : @style.Style,
  base_state : Int,
  hover_w : String,
  on_click : @cmd.Cmd,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let st = base_state | hover_bit(hover_w, id)
  wd_canvas(
    id,
    style,
    @html.Attrs::build()
      .on_click(fn(_ev) { on_click })
      .on_mouseenter(fn(_ev) { emit(HoverWMsg(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveWMsg(id)) }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(st)
          .with_align(1),
      ]
    },
  )
}

fn bl_check(
  id : String,
  label : String,
  style : @style.Style,
  selected : Bool,
  hover_w : String,
  on_click : @cmd.Cmd,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let st = (if selected { @kit.WS_SELECTED } else { 0 }) | hover_bit(hover_w, id)
  wd_canvas(
    id,
    style,
    @html.Attrs::build()
      .on_click(fn(_ev) { on_click })
      .on_mouseenter(fn(_ev) { emit(HoverWMsg(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveWMsg(id)) }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_CHECKBOX, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(st),
      ]
    },
  )
}

fn bl_menu_btn(
  id : String,
  label : String,
  style : @style.Style,
  open : Bool,
  menu_y : Double,
  hover_w : String,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let st = hover_bit(hover_w, id) | (if open { @kit.WS_HOVER } else { 0 })
  wd_canvas(
    id,
    style,
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(m : @common.Mouse) {
        let p = m.client_pos()
        emit(RecordDown(p.x, p.y))
      }))
      .on_click(fn(_ev) { emit(DropdownToggle(id, menu_y)) })
      .on_mouseenter(fn(_ev) { emit(HoverWMsg(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveWMsg(id)) })
      ,
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(st)
          .with_align(0),
      ]
    },
  )
}

fn bl_swatch(
  id : String,
  color_hex : Int,
  alpha : Double,
  style : @style.Style,
  target : String,
  menu_y : Double,
  hover_w : String,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let st = hover_bit(hover_w, id)
  let c = @demos.rgb(color_hex)
  wd_canvas(
    id,
    style,
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(m : @common.Mouse) {
        let p = m.client_pos()
        emit(RecordDown(p.x, p.y))
      }))
      .on_click(fn(_ev) { emit(SwatchOpenAction(target, menu_y)) })
      .on_mouseenter(fn(_ev) { emit(HoverWMsg(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveWMsg(id)) })
      ,
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(x, y, w, h))
          .with_color(@kit.Rgba::new(c.r, c.g, c.b, alpha))
          .with_state(st),
      ]
    },
  )
}

fn bl_panel_header(
  id : String,
  title : String,
  open : Bool,
  style : @style.Style,
  hover_w : String,
  on_click : @cmd.Cmd,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let st = (if open { WD_OPEN } else { 0 }) | hover_bit(hover_w, id)
  wd_canvas(
    id,
    style,
    @html.Attrs::build()
      .on_click(fn(_ev) { on_click })
      .on_mouseenter(fn(_ev) { emit(HoverWMsg(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveWMsg(id)) }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_PANEL_HEADER, @kit.RectF::new(x, y, w, h))
          .with_text(title)
          .with_state(st),
      ]
    },
  )
}

/// Keeps `input` in a fixed-size wrapper while toggling its positional child
/// slot on commit so `Session.focus_path` detaches from the old `layout_id`.
fn input_slot(bit : Int, wrap_style : @style.Style, input : @html.Html) -> @html.Html {
  if bit == 0 {
    @html.div(style=wrap_style, [input, @html.nothing])
  } else {
    @html.div(style=wrap_style, [@html.nothing, input])
  }
}

fn dropdown_items_for(key : String) -> Array[String] {
  match key {
    "align" => ["Auto", "Left", "Center", "Right"]
    "numfmt" => ["General", "Number", "Currency", "Percent"]
    _ => ["Bars", "Lines", "Area", "Pie"]
  }
}

fn dropdown_width_for(key : String) -> Double {
  match key {
    "align" => 104.0
    "numfmt" => 128.0
    _ => 116.0
  }
}

fn dropdown_selected_idx(key : String, m : Model) -> Int {
  match key {
    "align" => align_index(sheet_fmt(cur_sheet(m), m.ui.cur.0, m.ui.cur.1).align)
    "numfmt" => num_fmt_index(sheet_fmt(cur_sheet(m), m.ui.cur.0, m.ui.cur.1).num)
    _ => m.ui.chart.kind
  }
}

fn dropdown_popup_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let key = m.open_menu
  let labels = dropdown_items_for(key)
  let mw = dropdown_width_for(key)
  let row_h = 22.0
  let total_h = labels.length().to_double() * row_h + 8.0
  let px = m.menu_x.clamp(min=0.0, max=(m.win_w - mw).max(0.0))
  let py = m.menu_y.clamp(min=0.0, max=(m.win_h - total_h).max(0.0))
  let sel_idx = dropdown_selected_idx(key, m)
  let kids : Array[@ui.Html] = []
  kids.push(
    wd_canvas(
      "dd-back-" + key,
      box_rect_style(0.0, 0.0, mw, total_h).pointer_events(false),
      @html.Attrs::build(),
      fn(x, y, w, h) {
        [@kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(x, y, w, h))]
      },
    ),
  )
  for i = 0; i < labels.length(); i = i + 1 {
    let iid = "dd-row-" + key + "-" + i.to_string()
    let st = (if m.hover_w == iid { @kit.WS_HOVER } else { 0 }) |
      (if i == sel_idx { @kit.WS_SELECTED } else { 0 })
    kids.push(
      wd_canvas(
        iid,
        box_rect_style(4.0, 4.0 + i.to_double() * row_h, mw - 8.0, row_h),
        @html.Attrs::build()
          .on_click(fn(_ev) { emit(MenuOptionPick(key, i)) })
          .on_mouseenter(fn(_ev) { emit(HoverWMsg(iid)) })
          .on_mouseleave(fn(_ev) { emit(LeaveWMsg(iid)) })
          ,
        fn(x, y, w, h) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, w, h))
              .with_text(labels[i])
              .with_state(st)
              .with_value(0.0),
          ]
        },
      ),
    )
  }
  @html.div(
    style=box_rect_style(px, py, mw, total_h).z_index(80),
    attrs=@html.Attrs::build(),
    kids,
  )
}

fn palette_colors() -> Array[Int] {
  [
    0x2c2c2c, 0x3b4a63, 0x4a5a78, 0x6b96e6, 0x4772b3, 0x8cb4ff,
    0x5aa85a, 0x3fb5b0, 0x3f8a6a, 0xe0913a, 0xd4b43a, 0xc9567a,
    0x8b6bd1, 0x7a4a3a, 0xffffff, 0xdedede, 0x9a9a9a, 0x1a1a1a,
  ]
}

fn swatch_picker_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let cols = 6
  let cell_w = 28.0
  let cell_h = 22.0
  let gap = 4.0
  let pad = 6.0
  let colors = palette_colors()
  let rows = 3
  let has_clear = m.swatch_target == "fill" || m.swatch_target == "ink"
  let grid_h = rows.to_double() * cell_h + (rows - 1).to_double() * gap
  let clear_h = if has_clear { 26.0 } else { 0.0 }
  let total_w = cols.to_double() * cell_w + (cols - 1).to_double() * gap + 2.0 * pad
  let total_h = grid_h + clear_h + 2.0 * pad + 4.0
  let px = m.menu_x.clamp(min=0.0, max=(m.win_w - total_w).max(0.0))
  let py = m.menu_y.clamp(min=0.0, max=(m.win_h - total_h).max(0.0))
  let kids : Array[@ui.Html] = []
  kids.push(
    wd_canvas(
      "pal-back",
      box_rect_style(0.0, 0.0, total_w, total_h).pointer_events(false),
      @html.Attrs::build(),
      fn(x, y, w, h) {
        [@kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(x, y, w, h))]
      },
    ),
  )
  for i = 0; i < colors.length(); i = i + 1 {
    let r = i / cols
    let c = i % cols
    let x = pad + c.to_double() * (cell_w + gap)
    let y = pad + r.to_double() * (cell_h + gap)
    let col_hex = colors[i]
    let sid = "pal-c-" + i.to_string()
    kids.push(
      wd_canvas(
        sid,
        box_rect_style(x, y, cell_w, cell_h),
        @html.Attrs::build()
          .on_click(fn(_ev) { emit(SwatchColorPick(col_hex)) })
          .on_mouseenter(fn(_ev) { emit(HoverWMsg(sid)) })
          .on_mouseleave(fn(_ev) { emit(LeaveWMsg(sid)) })
          ,
        fn(bx, by, bw, bh) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(bx, by, bw, bh))
              .with_color(@demos.rgb(col_hex))
              .with_state(hover_bit(m.hover_w, sid)),
          ]
        },
      ),
    )
  }
  if has_clear {
    kids.push(
      bl_button(
        "pal-clear",
        "No fill / Plain color",
        box_rect_style(pad, pad + grid_h + 6.0, total_w - 2.0 * pad, 22.0),
        WD_FLAT,
        m.hover_w,
        emit(SwatchColorPick(-1)),
        emit,
      ),
    )
  }
  @html.div(
    style=box_rect_style(px, py, total_w, total_h).z_index(85),
    attrs=@html.Attrs::build(),
    kids,
  )
}

fn editor_menu_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let eds = [EdSpreadsheet, EdChart, EdFunctions]
  let mw = 168.0
  let row_h = 22.0
  let total_h = eds.length().to_double() * row_h + 8.0
  let px = m.menu_x.clamp(min=0.0, max=(m.win_w - mw).max(0.0))
  let py = m.menu_y.clamp(min=0.0, max=(m.win_h - total_h).max(0.0))
  let cur_ed = match find_leaf_ed(m.layout, m.ed_menu_area) {
    Some(e) => e
    None => EdSpreadsheet
  }
  let kids : Array[@ui.Html] = []
  kids.push(
    wd_canvas(
      "edmenu-back",
      box_rect_style(0.0, 0.0, mw, total_h).pointer_events(false),
      @html.Attrs::build(),
      fn(x, y, w, h) {
        [@kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(x, y, w, h))]
      },
    ),
  )
  for i = 0; i < eds.length(); i = i + 1 {
    let ed = eds[i]
    let iid = "edmenu-row-" + i.to_string()
    let st = (if m.hover_w == iid { @kit.WS_HOVER } else { 0 }) |
      (if ed == cur_ed { @kit.WS_SELECTED } else { 0 })
    kids.push(
      wd_canvas(
        iid,
        box_rect_style(4.0, 4.0 + i.to_double() * row_h, mw - 8.0, row_h),
        @html.Attrs::build()
          .on_click(fn(_ev) { emit(EditorMenuChoose(ed)) })
          .on_mouseenter(fn(_ev) { emit(HoverWMsg(iid)) })
          .on_mouseleave(fn(_ev) { emit(LeaveWMsg(iid)) })
          ,
        fn(x, y, w, h) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, w, h))
              .with_text(ed_kind_label(ed))
              .with_text2(if ed == cur_ed { "●" } else { "" })
              .with_state(st)
              .with_value(0.0),
          ]
        },
      ),
    )
  }
  @html.div(
    style=box_rect_style(px, py, mw, total_h).z_index(90),
    attrs=@html.Attrs::build(),
    kids,
  )
}

fn bl_number(
  id : String,
  fid : String,
  text : String,
  style : @style.Style,
  hover_w : String,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let st = hover_bit(hover_w, id)
  wd_canvas(
    id,
    style,
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(mo : @common.Mouse) {
        emit(NumScrubDown(fid, mo.client_pos().x))
      }))
      .on_mouseenter(fn(_ev) { emit(HoverWMsg(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveWMsg(id)) })
      .on_wheel(fn(ev) {
        match ev {
          @html.ScrollData(s) => emit(NumWheel(fid, s.offset_pos().y))
          _ => @cmd.none
        }
      })
      ,
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_NUMBER, @kit.RectF::new(x, y, w, h))
          .with_text2(text)
          .with_state(st),
      ]
    },
  )
}

fn bl_text_field(
  id : String,
  fid : String,
  text : String,
  editing : Bool,
  style : @style.Style,
  hover_w : String,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let st = hover_bit(hover_w, id) | (if editing { @kit.WS_EDITING } else { 0 })
  wd_canvas(
    id,
    style,
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(_mo : @common.Mouse) { emit(TextFieldDown(fid)) }))
      .on_mouseenter(fn(_ev) { emit(HoverWMsg(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveWMsg(id)) }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_TEXT, @kit.RectF::new(x, y, w, h))
          .with_text(text)
          .with_state(st),
      ]
    },
  )
}
