// High-level Rabbita Html wrappers drawing native Blender widgets via kit
// WidgetDraw inside @ui.canvas (guide section 10.3). Canvas element styles avoid
// .radius/.opacity layers so kit paints directly in page pixel coordinates.

const WD_FLAT : Int = 256
const WD_OPEN : Int = 512

fn wd_canvas(
  id : String,
  style : @style.Style,
  attrs : @html.Attrs,
  make : (Double, Double, Double, Double) -> Array[@kit.WidgetDraw],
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

fn wd_rgba(r : Int, g : Int, b : Int, a? : Double) -> @kit.Rgba {
  @kit.Rgba::new(r.to_double() / 255.0, g.to_double() / 255.0, b.to_double() / 255.0, a.unwrap_or(1.0))
}

fn u32_rgba(hex : Int) -> @kit.Rgba {
  let r = (hex / 65536) % 256
  let g = (hex / 256) % 256
  let b = hex % 256
  wd_rgba(r, g, b)
}

fn hover_attrs(id : String, base : @html.Attrs, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  base
  .on_mouseenter(fn(_ev) { emit(WHover(id)) })
  .on_mouseleave(fn(_ev) { emit(WHover("")) })
}

fn bl_btn(
  id : String,
  label : String,
  w : Double,
  h : Double,
  toggle : Bool,
  selected : Bool,
  m : Model,
  emit : @cmd.Emit[Msg],
  click_msg : Msg,
) -> @html.Html {
  let st = (if m.hover_w == id { @kit.WS_HOVER } else { 0 }) |
    (if selected { @kit.WS_SELECTED } else { 0 })
  let attrs = hover_attrs(
    id,
    @html.Attrs::build().on_click(fn(_ev) { emit(click_msg) }),
    emit,
  )
  wd_canvas(id, @style.Style::new().width(w).height(h).shrink(0.0), attrs, fn(x, y, cw, ch) {
    let kind = if toggle { @kit.WIDGET_TOGGLE } else { @kit.WIDGET_BUTTON }
    [
      @kit.WidgetDraw::new(kind, @kit.RectF::new(x, y, cw, ch))
        .with_text(label)
        .with_align(1)
        .with_state(st),
    ]
  })
}

fn bl_arrow_btn(
  id : String,
  dir_val : Double,
  w : Double,
  h : Double,
  m : Model,
  emit : @cmd.Emit[Msg],
  click_msg : Msg,
) -> @html.Html {
  let st = if m.hover_w == id { @kit.WS_HOVER } else { 0 }
  let attrs = hover_attrs(
    id,
    @html.Attrs::build().on_click(fn(_ev) { emit(click_msg) }),
    emit,
  )
  wd_canvas(id, @style.Style::new().width(w).height(h).shrink(0.0), attrs, fn(x, y, cw, ch) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(x, y, cw, ch)).with_state(st),
      @kit.WidgetDraw::new(@kit.WIDGET_ARROW, @kit.RectF::new(x + cw * 0.25, y + ch * 0.22, cw * 0.5, ch * 0.56))
        .with_value(dir_val)
        .with_state(WD_FLAT | st),
    ]
  })
}

fn bl_check(
  id : String,
  checked : Bool,
  w : Double,
  h : Double,
  m : Model,
  emit : @cmd.Emit[Msg],
  click_msg : Msg,
) -> @html.Html {
  let st = (if m.hover_w == id { @kit.WS_HOVER } else { 0 }) |
    (if checked { @kit.WS_SELECTED } else { 0 })
  let attrs = hover_attrs(
    id,
    @html.Attrs::build().on_click(fn(_ev) { emit(click_msg) }),
    emit,
  )
  wd_canvas(id, @style.Style::new().width(w).height(h).shrink(0.0), attrs, fn(x, y, cw, ch) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_CHECKBOX, @kit.RectF::new(x, y, cw, ch)).with_state(st),
    ]
  })
}

fn bl_swatch(
  id : String,
  color_hex : Int,
  w : Double,
  h : Double,
  _m : Model,
  emit : @cmd.Emit[Msg],
  click_msg : Msg,
) -> @html.Html {
  let attrs = hover_attrs(
    id,
    @html.Attrs::build()
      .on_click(fn(_ev) { emit(click_msg) })
      .on_mouse("mouseup", @cmd.Emit(fn(me : @common.Mouse) { emit(PointerUp(me.client_pos().x, me.client_pos().y)) })),
    emit,
  ).stop_propagation()
  wd_canvas(id, @style.Style::new().width(w).height(h).shrink(0.0), attrs, fn(x, y, _cw, _ch) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(x, y, w, h)).with_color(u32_rgba(color_hex)),
    ]
  })
}

fn bl_num(
  id : String,
  field_key : String,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let w = 120.0
  let h = 21.0
  let disabled = num_disabled(m, field_key)
  let editing = match m.num_text {
    Some(nt) => nt.key == field_key
    None => false
  }
  let txt = match m.num_text {
    Some(nt) if nt.key == field_key => nt.draft
    _ => num_str(m, field_key)
  }
  let base_st = (if m.hover_w == id { @kit.WS_HOVER } else { 0 }) |
    (if disabled { @kit.WS_DISABLED } else { 0 })
  let attrs = hover_attrs(
    id,
    @html.Attrs::build()
      .tabindex(0)
      .set_bool("pointer_capture", true)
      .on_mouse(
        "mousedown",
        @cmd.Emit(fn(me : @common.Mouse) { emit(NumDown(field_key, me.client_pos().x)) }),
      ),
    emit,
  )
  wd_canvas(id, @style.Style::new().width(w).height(h).shrink(0.0), attrs, fn(x, y, _cw, _ch) {
    if editing {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_NUMBER, @kit.RectF::new(x, y, w, h)).with_state(@kit.WS_EDITING),
        @kit.WidgetDraw::new(@kit.WIDGET_LABEL, @kit.RectF::new(x + 4.0, y, w - 8.0, h))
          .with_text(txt + "|")
          .with_align(1),
      ]
    } else {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_NUMBER, @kit.RectF::new(x, y, w, h))
          .with_text2(txt)
          .with_state(base_st),
      ]
    }
  })
}

fn bl_panel_header(
  id : String,
  title : String,
  open : Bool,
  w : Double,
  m : Model,
  emit : @cmd.Emit[Msg],
  panel_key : String,
) -> @html.Html {
  let st = (if open { WD_OPEN } else { 0 }) | (if m.hover_w == id { @kit.WS_HOVER } else { 0 })
  let attrs = hover_attrs(
    id,
    @html.Attrs::build().on_click(fn(_ev) { emit(PanelToggle(panel_key)) }),
    emit,
  )
  wd_canvas(id, @style.Style::new().width(w).height(24.0).shrink(0.0), attrs, fn(x, y, _cw, _ch) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_PANEL_HEADER, @kit.RectF::new(x, y, w, 24.0))
        .with_text(title)
        .with_state(st),
    ]
  })
}

fn bl_menu_btn(
  id : String,
  label : String,
  w : Double,
  area_id : Int,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let st = (if m.hover_w == id { @kit.WS_HOVER } else { 0 }) |
    (if m.area_menu == Some(area_id) { @kit.WS_SELECTED } else { 0 })
  let attrs = hover_attrs(
    id,
    @html.Attrs::build()
      .on_click(fn(_ev) { emit(AreaMenuToggle(area_id)) })
      .on_mouse("mouseup", @cmd.Emit(fn(me : @common.Mouse) { emit(PointerUp(me.client_pos().x, me.client_pos().y)) })),
    emit,
  ).stop_propagation()
  wd_canvas(id, @style.Style::new().width(w).height(21.0).shrink(0.0), attrs, fn(x, y, _cw, _ch) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, w, 21.0))
        .with_text(label)
        .with_align(0)
        .with_state(st),
    ]
  })
}

fn bl_dd(
  id : String,
  label : String,
  w : Double,
  open : Bool,
  m : Model,
  emit : @cmd.Emit[Msg],
  click_msg : Msg,
) -> @html.Html {
  let st = (if m.hover_w == id { @kit.WS_HOVER } else { 0 }) | (if open { @kit.WS_SELECTED } else { 0 })
  let attrs = hover_attrs(
    id,
    @html.Attrs::build()
      .on_click(fn(_ev) { emit(click_msg) })
      .on_mouse("mouseup", @cmd.Emit(fn(me : @common.Mouse) { emit(PointerUp(me.client_pos().x, me.client_pos().y)) })),
    emit,
  ).stop_propagation()
  wd_canvas(id, @style.Style::new().width(w).height(21.0).shrink(0.0), attrs, fn(x, y, _cw, _ch) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, w, 21.0))
        .with_text(label)
        .with_align(0)
        .with_state(st),
    ]
  })
}
