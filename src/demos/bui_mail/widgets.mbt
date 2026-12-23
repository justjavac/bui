const WD_FLAT : Int = 256
const WD_OPEN : Int = 512

fn wd_canvas(
  id : String,
  style : @style.Style,
  attrs : @html.Attrs,
  make : (Double, Double, Double, Double) -> Array[@kit.WidgetDraw]
) -> @html.Html {
  @ui.canvas(
    id,
    fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
      let list = make(x, y, w, h)
      for wd in list {
        r.draw_widget(wd)
      }
    },
    style=style,
    attrs=attrs,
  )
}

fn wd_state(m : Model, id : String, extra : Int, enabled : Bool) -> Int {
  let mut s = extra
  if enabled && m.hover_w == id {
    s = s | @kit.WS_HOVER
  }
  if !enabled {
    s = s | @kit.WS_DISABLED
  }
  s
}

fn widget_attrs(id : String, enabled : Bool, emit : @cmd.Emit[Msg], cmd : @cmd.Cmd, stop : Bool) -> @html.Attrs {
  let mut a = @html.Attrs::build()
    .on_click(fn(_ev) { if enabled { cmd } else { @cmd.none } })
    .on_mouseenter(fn(_ev) { emit(Msg::HoverWidget(id)) })
    .on_mouseleave(fn(_ev) { emit(Msg::HoverWidget("")) })
  if stop { a = a.stop_propagation() }
  a
}

fn wd_fixed_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().width(w).height(h).block().shrink(0.0)
}

fn bl_button(
  m : Model,
  id : String,
  label : String,
  style : @style.Style,
  extra : Int,
  enabled : Bool,
  emit : @cmd.Emit[Msg],
  cmd : @cmd.Cmd
) -> @html.Html {
  wd_canvas(
    id,
    style,
    widget_attrs(id, enabled, emit, cmd, true),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(wd_state(m, id, extra, enabled))
          .with_align(1),
      ]
    },
  )
}

fn bl_flat_button(
  m : Model,
  id : String,
  label : String,
  style : @style.Style,
  emit : @cmd.Emit[Msg],
  cmd : @cmd.Cmd
) -> @html.Html {
  wd_canvas(
    id,
    style,
    widget_attrs(id, true, emit, cmd, true),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(wd_state(m, id, WD_FLAT, true))
          .with_align(1),
      ]
    },
  )
}

fn bl_toggle(
  m : Model,
  id : String,
  label : String,
  style : @style.Style,
  selected : Bool,
  enabled : Bool,
  emit : @cmd.Emit[Msg],
  cmd : @cmd.Cmd
) -> @html.Html {
  let extra = if selected { @kit.WS_SELECTED } else { 0 }
  wd_canvas(
    id,
    style,
    widget_attrs(id, enabled, emit, cmd, true),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_TOGGLE, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(wd_state(m, id, extra, enabled))
          .with_align(1),
      ]
    },
  )
}

fn bl_check(
  m : Model,
  id : String,
  label : String,
  style : @style.Style,
  on : Bool,
  emit : @cmd.Emit[Msg],
  cmd : @cmd.Cmd
) -> @html.Html {
  wd_canvas(
    id,
    style,
    widget_attrs(id, true, emit, cmd, true),
    fn(x, y, w, h) {
      let st = wd_state(m, id, if on { @kit.WS_SELECTED } else { 0 }, true)
      [
        @kit.WidgetDraw::new(@kit.WIDGET_CHECKBOX, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(st),
      ]
    },
  )
}

fn bl_radio(
  m : Model,
  id : String,
  label : String,
  style : @style.Style,
  on : Bool,
  emit : @cmd.Emit[Msg],
  cmd : @cmd.Cmd
) -> @html.Html {
  wd_canvas(
    id,
    style,
    widget_attrs(id, true, emit, cmd, true),
    fn(x, y, w, h) {
      let st = wd_state(m, id, if on { @kit.WS_SELECTED } else { 0 }, true)
      [
        @kit.WidgetDraw::new(@kit.WIDGET_RADIO, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(st),
      ]
    },
  )
}

fn bl_menu(
  m : Model,
  id : String,
  text : String,
  style : @style.Style,
  is_open : Bool,
  emit : @cmd.Emit[Msg],
  cmd : @cmd.Cmd
) -> @html.Html {
  wd_canvas(
    id,
    style,
    widget_attrs(id, true, emit, cmd, true),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, w, h))
          .with_text(text)
          .with_state(wd_state(m, id, if is_open { @kit.WS_SELECTED } else { 0 }, true))
          .with_align(0),
      ]
    },
  )
}

fn bl_swatch(
  id : String,
  hex : String,
  style : @style.Style,
  cmd : @cmd.Cmd
) -> @html.Html {
  wd_canvas(
    id,
    style,
    @html.Attrs::build().stop_propagation().on_click(fn(_ev) { cmd }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(x, y, w, h))
          .with_color(hex_rgba(hex)),
      ]
    },
  )
}

fn bl_progress(id : String, frac : Double, text : String, style : @style.Style) -> @html.Html {
  let f = frac.clamp(min=0.0, max=1.0)
  wd_canvas(
    id,
    style,
    @html.Attrs::build(),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_PROGRESS, @kit.RectF::new(x, y, w, h))
          .with_value(f)
          .with_text(text),
      ]
    },
  )
}

fn menu_popup(
  m : Model,
  popup_id : String,
  items : Array[(String, String)],
  selected_idx : Int,
  x : Double,
  y : Double,
  w : Double,
  emit : @cmd.Emit[Msg],
  make_msg : (Int) -> Msg
) -> @html.Html {
  let row_h = 24.0
  let total_h = items.length().to_double() * row_h + 8.0
  let outer_style = @style.Style::new()
    .absolute()
    .left(x)
    .top(y)
    .width(w)
    .height(total_h)
    .z_index(100)
  let back = wd_canvas(
    popup_id + "-back",
    @style.Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(w)
      .height(total_h)
      .pointer_events(false),
    @html.Attrs::build(),
    fn(px, py, pw, ph) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(px, py, pw, ph)),
      ]
    },
  )
  let rows_html : Array[@html.Html] = []
  for i = 0; i < items.length(); i = i + 1 {
    let item_id = items[i].0
    let label = items[i].1
    let extra = if i == selected_idx { @kit.WS_SELECTED } else { 0 }
    let st = wd_state(m, item_id, extra, true)
    let cmd = emit(make_msg(i))
    rows_html.push(
      wd_canvas(
        item_id,
        wd_fixed_style(w - 8.0, row_h),
        widget_attrs(item_id, true, emit, cmd, true),
        fn(px, py, pw, ph) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(px, py, pw, ph))
              .with_text(label)
              .with_value(0.0)
              .with_state(st),
          ]
        },
      ),
    )
  }
  let content_style = @style.Style::new()
    .relative()
    .flex_col()
    .padding(@style.Edge::all(4.0))
    .width(w)
    .border_box()
  @html.div(style=outer_style, id=popup_id, [back, @html.div(style=content_style, rows_html)])
}

fn scrub_attrs(target : Int, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .stop_propagation()
    .on_mouse("mousedown", @cmd.Emit(fn(ev : @common.Mouse) {
      let p = pointer_pos(ev)
      emit(Msg::ScrubStart(target, p.0))
    }))
    .on_mouse("mouseup", @cmd.Emit(fn(ev : @common.Mouse) {
      let p = pointer_pos(ev)
      emit(Msg::GlobalMouseUp(p.0, p.1))
    }))
}

fn bl_scrub_number(
  m : Model,
  id : String,
  w : Double,
  label : String,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let editing = m.days_edit
  @ui.canvas(
    id,
    fn(r : @kit.Raster, x : Double, y : Double, cw : Double, ch : Double) {
      match editing {
        Some(draft) => {
          let wd = @kit.WidgetDraw::new(@kit.WIDGET_NUMBER, @kit.RectF::new(x, y, cw, ch))
            .with_state(@kit.WS_EDITING)
            .with_text("")
            .with_text2("")
          r.draw_widget(wd)
          let _ = r.text(draft, x + 8.0, y + ch * 0.5 + 4.5, 12.0, hex_rgba("#f2f2f2"))
          let tw = @kit.text_measure(draft, size=12.0)
          r.fill_rect(x + 10.0 + tw, y + 4.0, 1.5, ch - 8.0, hex_rgba("#e8e8e8"))
        }
        None => {
          let wd = @kit.WidgetDraw::new(@kit.WIDGET_NUMBER, @kit.RectF::new(x, y, cw, ch))
            .with_text(label)
            .with_text2(fmt_clean(m.rules.archive_days, 2))
            .with_state(wd_state(m, id, 0, true))
          r.draw_widget(wd)
        }
      }
    },
    style=wd_fixed_style(w, 24.0),
    attrs=scrub_attrs(0, emit),
  )
}

fn bl_scrub_slider(
  m : Model,
  id : String,
  w : Double,
  label : String,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let val = m.rules.density
  wd_canvas(
    id,
    wd_fixed_style(w, 24.0),
    scrub_attrs(1, emit),
    fn(x, y, cw, ch) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_SLIDER, @kit.RectF::new(x, y, cw, ch))
          .with_value(val / 2.0)
          .with_text(label)
          .with_text2(fmt_clean(val, 1))
          .with_state(wd_state(m, id, 0, true)),
      ]
    },
  )
}

fn inline_folder_menu(
  m : Model,
  msg_id : Int,
  current : Folder,
  side_w : Double,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let box_style = @style.Style::new()
    .flex_col()
    .bg(hex_color("#282828"))
    .border(@style.Border::new(1.0, hex_color("#555555")).radius(4.0))
    .padding(@style.Edge::all(4.0))
    .margin(@style.Edge::trbl(2.0, 0.0, 6.0, 0.0))
    .shrink(0.0)
  let items : Array[@html.Html] = []
  let fs = folder_list()
  for i = 0; i < fs.length(); i = i + 1 {
    let f = fs[i]
    let iid = "moveto-opt-" + i.to_string()
    let extra = if f == current { @kit.WS_SELECTED } else { 0 }
    let st = wd_state(m, iid, extra, true)
    items.push(
      wd_canvas(
        iid,
        wd_fixed_style(side_w - 12.0, 23.0),
        widget_attrs(iid, true, emit, emit(Msg::MoveFolderTo(msg_id, f)), true),
        fn(x, y, cw, ch) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, cw, ch))
              .with_text(folder_name(f))
              .with_value(0.0)
              .with_state(st),
          ]
        },
      ),
    )
  }
  @html.div(style=box_style, items)
}

fn box_div(style : @style.Style) -> @html.Html {
  @html.div(style=style, [@html.nothing])
}

fn panel_header_simple(
  id : String,
  title : String,
  w : Double,
  open : Bool,
  m : Model,
  emit : @cmd.Emit[Msg],
  cmd : @cmd.Cmd
) -> @html.Html {
  wd_canvas(
    id,
    wd_fixed_style(w, 26.0),
    widget_attrs(id, true, emit, cmd, true),
    fn(x, y, cw, ch) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_PANEL_HEADER, @kit.RectF::new(x, y, cw, ch))
          .with_text(title)
          .with_state(wd_state(m, id, if open { WD_OPEN } else { 0 }, true)),
      ]
    },
  )
}

fn kv_row(k : String, v : String) -> @html.Html {
  @html.div(style=kv_style(), [@html.span(k), @html.span(style=kv_val_style(), v)])
}

fn conversation_panel_header(
  id : String,
  item : MailItem,
  w : Double,
  open : Bool,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let hh = 32.0
  let addr = item.addr
  let tstr = when_str(item.age)
  let hover = m.hover_w == id
  let cmd = emit(Msg::TogglePanel(item.id, open))
  @ui.canvas(
    id,
    fn(r : @kit.Raster, x : Double, y : Double, cw : Double, ch : Double) {
      let wd_st = (if open { WD_OPEN } else { 0 }) | (if hover { @kit.WS_HOVER } else { 0 })
      let addr_w = @kit.text_measure(addr, size=11.0)
      let time_w = @kit.text_measure(tstr, size=11.0)
      let reserve = addr_w + time_w + 26.0
      let wd = @kit.WidgetDraw::new(@kit.WIDGET_PANEL_HEADER, @kit.RectF::new(x, y, cw, ch))
        .with_text(item.from)
        .with_state(wd_st)
        .with_text_rect(@kit.RectF::new(x, y, (cw - reserve - 14.0).max(40.0), ch))
      r.draw_widget(wd)
      let addr_x = x + cw - time_w - addr_w - 30.0
      let baseline = y + ch * 0.5 + 4.0
      let _ = r.text(addr, addr_x, baseline, 11.0, hex_rgba("#9a9a9a"))
      let _ = r.text(tstr, x + cw - time_w - 12.0, baseline, 11.0, hex_rgba("#b4b4b4"))
    },
    style=wd_fixed_style(w, hh),
    attrs=widget_attrs(id, true, emit, cmd, true),
  )
}
