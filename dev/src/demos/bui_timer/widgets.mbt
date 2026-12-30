// Blender native widget helpers: Rabbita Html canvas elements painting real kit
// widgets via @kit.WidgetDraw and Raster.draw_widget, plus native <input>/<textarea>
// islands for text editing. All state lives in Model; events emit Msg.

const WD_FLAT : Int = 256
const WD_OPEN : Int = 512
const WD_HOVER : Int = 1
const WD_SEL : Int = 4
const WD_DIS : Int = 8
const WD_EDIT : Int = 16

fn wd_canvas(
  id : String,
  style : Style,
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

fn wd_hover_state(id : String, base : Int, m : Model) -> Int {
  if (base & WD_HOVER) == 0 && m.hover_w == id {
    base | WD_HOVER
  } else {
    base
  }
}

fn btn_text_w(label : String) -> Double {
  let n = label.length()
  (n.to_double() * 7.4 + 22.0).max(44.0)
}

// Standard Blender button (WIDGET_BUTTON) or toggle button (WIDGET_TOGGLE).
fn bl_button(
  id : String,
  label : String,
  w : Double,
  msg : Msg,
  m : Model,
  emit : @cmd.Emit[Msg],
  h? : Double,
  enabled? : Bool,
  selected? : Bool,
  flat? : Bool,
  toggle? : Bool,
) -> @html.Html {
  let height = h.unwrap_or(24.0)
  let en = enabled.unwrap_or(true)
  let sel = selected.unwrap_or(false)
  let is_flat = flat.unwrap_or(false)
  let is_toggle = toggle.unwrap_or(false)
  let kind = if is_toggle { @kit.WIDGET_TOGGLE } else { @kit.WIDGET_BUTTON }
  let base = (if !en { WD_DIS } else if sel { WD_SEL } else { 0 }) | (if is_flat { WD_FLAT } else { 0 })
  let st = wd_hover_state(id, base, m)
  let attrs = if en {
    @html.Attrs::build()
      .on_click(fn(_ev) { emit(msg) })
      .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveW(id)) })
      .stop_propagation()
  } else {
    @html.Attrs::build()
      .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveW(id)) })
      .stop_propagation()
  }
  wd_canvas(
    id,
    Style::new().width(w).height(height).shrink(0.0).border_box(),
    attrs,
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(kind, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_align(1)
          .with_state(st),
      ]
    },
  )
}

fn bl_check(
  id : String,
  label : String,
  checked : Bool,
  enabled : Bool,
  w : Double,
  h : Double,
  msg : Msg,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let base = (if checked { WD_SEL } else { 0 }) | (if !enabled { WD_DIS } else { 0 })
  let st = wd_hover_state(id, base, m)
  let attrs = if enabled {
    @html.Attrs::build()
      .on_click(fn(_ev) { emit(msg) })
      .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
      .on_mouseleave(fn(_ev) { emit(LeaveW(id)) })
      .stop_propagation()
  } else {
    @html.Attrs::build().stop_propagation()
  }
  wd_canvas(
    id,
    Style::new().width(w).height(h).shrink(0.0).border_box(),
    attrs,
    fn(x, y, w, h) {
      let r = if label.length() == 0 {
        @kit.RectF::new(x + 4.0, y + (h - 20.0) * 0.5, 20.0, 20.0)
      } else {
        @kit.RectF::new(x, y, w, h)
      }
      [@kit.WidgetDraw::new(@kit.WIDGET_CHECKBOX, r).with_text(label).with_state(st)]
    },
  )
}

fn bl_progress(id : String, frac : Double, label : String, w : Double, h : Double) -> @html.Html {
  wd_canvas(
    id,
    Style::new().width(w).height(h).shrink(0.0).border_box(),
    @html.Attrs::build(),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_PROGRESS, @kit.RectF::new(x, y, w, h))
          .with_value(frac.clamp(min=0.0, max=1.0))
          .with_text(label),
      ]
    },
  )
}

// NumberField (WIDGET_NUMBER) and NumberSlider (WIDGET_SLIDER) with horizontal
// drag scrub, wheel step, and click-to-type math expression draft editing.
fn num_widget(
  id : String,
  key : NumKey,
  label : String,
  val_text : String,
  val : Double,
  w : Double,
  h : Double,
  style : Style,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let spec = num_spec(key)
  if m.num_edit == id {
    let box_style = Style::new().absolute().left(0.0).top(0.0).width(w).height(h).pointer_events(false)
    let bg = wd_canvas(id + "-editbox", box_style, @html.Attrs::build(), fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_NUMBER, @kit.RectF::new(x, y, w, h))
          .with_state(WD_EDIT),
      ]
    })
    let txt = @html.div(
      style=Style::new().absolute().left(0.0).top(0.0).width(w).height(h).padding(Edge::xy(8.0, 0.0)).flex_row().align(@style.Align::Center).color(@style.Color::white()).font_size(12.0).pointer_events(false),
      [
        @html.span(m.num_draft, style=Style::new().white_space(@style.WhiteSpace::NoWrap)),
        @html.div(style=Style::new().width(1.5).height(14.0).bg(@style.Color::white()).margin(Edge::trbl(0.0, 0.0, 0.0, 1.0)).shrink(0.0), ""),
      ],
    )
    return @html.div(
      id=id,
      style=style.width(w).height(h).relative().shrink(0.0).border_box(),
      attrs=@html.Attrs::build().stop_propagation(),
      [bg, txt],
    )
  }
  let kind = if spec.slider { @kit.WIDGET_SLIDER } else { @kit.WIDGET_NUMBER }
  let frac = if spec.max_v > spec.min_v { (val - spec.min_v) / (spec.max_v - spec.min_v) } else { 0.0 }
  let st = wd_hover_state(id, 0, m)
  let attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(mev) { emit(NumDown(key, id, mev.client_pos().x, w)) }))
    .on_mouse("mousemove", @cmd.Emit(fn(mev) { emit(NumMove(mev.client_pos().x)) }))
    .on_mouse("mouseup", @cmd.Emit(fn(_mev) { emit(NumUp) }))
    .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
    .on_mouseleave(fn(_ev) { emit(LeaveW(id)) })
    .on_wheel(fn(ev) {
      match ev {
        @html.ScrollData(s) => emit(NumWheel(key, s.offset_pos().y))
        _ => @cmd.none
      }
    })
    .stop_propagation()
  wd_canvas(id, style.width(w).height(h).shrink(0.0).border_box(), attrs, fn(x, y, w, h) {
    [
      @kit.WidgetDraw::new(kind, @kit.RectF::new(x, y, w, h))
        .with_text(label)
        .with_text2(val_text)
        .with_value(frac.clamp(min=0.0, max=1.0))
        .with_state(st),
    ]
  })
}

fn num_field_for(key : NumKey, id : String, w : Double, style : Style, m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  num_widget(id, key, "", num_text(m, key), num_value(m, key), w, 22.0, style, m, emit)
}

fn slider_for(key : NumKey, id : String, w : Double, m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  num_widget(id, key, "", num_text(m, key), num_value(m, key), w, 22.0, Style::new(), m, emit)
}

// Native <input type="text"> island (kit text widget, bare look over typed CSS box).
fn native_text_input(
  id : String,
  value : String,
  placeholder : String,
  w : Double,
  on_text : (String) -> Msg,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let attrs = @html.Attrs::build()
    .on_focus(fn(_ev) { emit(FocusInput(id)) })
    .on_blur(fn(_ev) { emit(BlurInput(id)) })
  let st = text_input_style(w)
  @html.input(
    input_type=@html.InputType::Text,
    id=id,
    value=value,
    placeholder=placeholder,
    style=st,
    attrs=attrs,
    on_input=@cmd.Emit(fn(s : String) { emit(on_text(s)) }),
    on_change=@cmd.Emit(fn(s : String) { emit(on_text(s)) }),
  )
}

fn native_csv_textarea(id : String, value : String, emit : @cmd.Emit[Msg]) -> @html.Html {
  let attrs = @html.Attrs::build()
    .on_focus(fn(_ev) { emit(FocusInput(id)) })
    .on_blur(fn(_ev) { emit(BlurInput(id)) })
  @html.textarea(
    id=id,
    value=value,
    read_only=true,
    style=csv_input_style(),
    attrs=attrs,
    "",
  )
}

// Dropdown button (WIDGET_MENU) whose popup menu is rendered separately in the
// area's last slot so hit-testing and z-order place it above the area's content.
fn bl_dropdown(
  id : String,
  label : String,
  w : Double,
  h : Double,
  popup_key : String,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let open = m.open_popup == popup_key
  let base = (if open { WD_SEL } else { 0 })
  let st = wd_hover_state(id, base, m)
  let attrs = @html.Attrs::build()
    .on_click(fn(_ev) { emit(TogglePopup(popup_key)) })
    .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
    .on_mouseleave(fn(_ev) { emit(LeaveW(id)) })
    .stop_propagation()
  wd_canvas(id, Style::new().width(w).height(h).shrink(0.0).border_box(), attrs, fn(x, y, w, h) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, w, h))
        .with_text(label)
        .with_align(0)
        .with_state(st),
    ]
  })
}

priv struct PopupItem {
  id : String
  label : String
  text2 : String
  selected : Bool
  enabled : Bool
  sep : Bool
  msg : Msg
}

fn pop_row(id : String, label : String, text2 : String, selected : Bool, msg : Msg) -> PopupItem {
  { id, label, text2, selected, enabled: true, sep: false, msg }
}

fn pop_sep(id : String) -> PopupItem {
  { id, label: "", text2: "", selected: false, enabled: false, sep: true, msg: ClosePopups }
}

fn menu_popup(
  popup_key : String,
  anchor_x : Double,
  anchor_y : Double,
  width : Double,
  items : Array[PopupItem],
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let mut rows_h = 8.0
  for it in items {
    rows_h = rows_h + (if it.sep { 8.0 } else { 22.0 })
  }
  let total_h = rows_h
  let inner_w = width - 10.0
  let back = wd_canvas(
    popup_key + "-back",
    Style::new().absolute().left(0.0).top(0.0).width(width).height(total_h).pointer_events(false),
    @html.Attrs::build(),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(x, y, w, h))
          .with_corners(15)
          .with_state(0),
      ]
    },
  )
  let rows : Array[@html.Html] = []
  for it in items {
    if it.sep {
      rows.push(
        wd_canvas(
          it.id,
          Style::new().width(inner_w).height(8.0).shrink(0.0),
          @html.Attrs::build().stop_propagation(),
          fn(x, y, w, _h) {
            [
              @kit.WidgetDraw::new(@kit.WIDGET_SEPARATOR, @kit.RectF::new(x, y + 3.0, w, 2.0)),
            ]
          },
        ),
      )
    } else {
      let base = if it.selected { WD_SEL } else { 0 }
      let base2 = if !it.enabled { base | WD_DIS } else { base }
      let st = wd_hover_state(it.id, base2, m)
      let iid = it.id
      let imsg = it.msg
      let en = it.enabled
      let it_label = it.label
      let it_t2 = it.text2
      let attrs = @html.Attrs::build()
        .on_click(fn(_ev) { if en { emit(imsg) } else { @cmd.none } })
        .on_mouseenter(fn(_ev) { emit(HoverW(iid)) })
        .on_mouseleave(fn(_ev) { emit(LeaveW(iid)) })
        .stop_propagation()
      rows.push(
        wd_canvas(
          iid,
          Style::new().width(inner_w).height(22.0).shrink(0.0),
          attrs,
          fn(x, y, w, h) {
            [
              @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, w, h))
                .with_text(it_label)
                .with_text2(it_t2)
                .with_value(0.0)
                .with_state(st),
            ]
          },
        ),
      )
    }
  }
  @html.div(
    style=Style::new().absolute().left(anchor_x).top(anchor_y).width(width).height(total_h).z_index(600),
    attrs=@html.Attrs::build().stop_propagation(),
    [back, @html.div(style=Style::new().absolute().left(5.0).top(4.0).flex_col().width(inner_w), rows)],
  )
}

fn area_popup_key(aid : Int) -> String {
  "area-menu-" + aid.to_string()
}

fn area_menu_items(aid : Int, m : Model, emit : @cmd.Emit[Msg]) -> Array[PopupItem] {
  ignore(emit)
  let cur_ed = area_editor(m.areas, aid)
  let out : Array[PopupItem] = []
  let eds = editor_names()
  for i = 0; i < eds.length(); i = i + 1 {
    let ed = eds[i]
    out.push(pop_row("area-ed-" + aid.to_string() + "-" + i.to_string(), ed, "", cur_ed == ed, SetAreaEditor(aid, ed)))
  }
  out.push(pop_sep("area-sep1-" + aid.to_string()))
  out.push(pop_row("area-splitv-" + aid.to_string(), "Split Vertical", "", false, SplitArea(aid, true)))
  out.push(pop_row("area-splith-" + aid.to_string(), "Split Horizontal", "", false, SplitArea(aid, false)))
  out.push(pop_row("area-join-" + aid.to_string(), "Join Area", "", false, JoinArea(aid)))
  out.push(pop_row("area-swap-" + aid.to_string(), "Swap Area", "", false, SwapArea(aid)))
  out.push(pop_sep("area-sep2-" + aid.to_string()))
  out.push(pop_row("area-max-" + aid.to_string(), if m.max_area == aid { "Un-maximize" } else { "Maximize" }, "Ctrl+Space", m.max_area == aid, ToggleMax(aid)))
  let has_side = sidebar_width_for(cur_ed) > 0.0
  out.push({
    id: "area-side-" + aid.to_string(),
    label: "Toggle Sidebar",
    text2: "N",
    selected: false,
    enabled: has_side,
    sep: false,
    msg: ToggleSidebar(aid),
  })
  out
}

fn swatch_presets() -> Array[(String, String)] {
  [
    ("Blue", "#4772b3"),
    ("Orange", "#e87d0d"),
    ("Green", "#4fae6a"),
    ("Red", "#c95a5a"),
    ("Purple", "#9a6ad0"),
    ("Yellow", "#e0b83f"),
    ("Cyan", "#4faec4"),
    ("Silver", "#d6d6d6"),
  ]
}

fn bl_swatch(id : String, hex : String, w : Double, h : Double, msg : Msg, m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let col = match @demos.parse_hex(hex) {
    Some(u) => @demos.rgb(u.reinterpret_as_int())
    None => @demos.rgb(0x4772b3)
  }
  let st = wd_hover_state(id, 0, m)
  let attrs = @html.Attrs::build()
    .on_click(fn(_ev) { emit(msg) })
    .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
    .on_mouseleave(fn(_ev) { emit(LeaveW(id)) })
    .stop_propagation()
  wd_canvas(id, Style::new().width(w).height(h).shrink(0.0).border_box(), attrs, fn(x, y, w, h) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(x, y, w, h))
        .with_color(col)
        .with_state(st),
    ]
  })
}

fn swatch_picker_popup(
  n : Int,
  anchor_x : Double,
  anchor_y : Double,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let key = "swatch-" + n.to_string()
  let pw = 224.0
  let ph = 132.0
  let back = wd_canvas(
    key + "-back",
    Style::new().absolute().left(0.0).top(0.0).width(pw).height(ph).pointer_events(false),
    @html.Attrs::build(),
    fn(x, y, w, h) {
      [@kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(x, y, w, h)).with_corners(15)]
    },
  )
  let presets = swatch_presets()
  let grid_items : Array[@html.Html] = []
  for i = 0; i < presets.length(); i = i + 1 {
    let (name, hex) = presets[i]
    let cell : Array[@html.Html] = [
      bl_swatch("se" + n.to_string() + "-swpick-" + i.to_string(), hex, 30.0, 20.0, SetAccent(hex), m, emit),
      @html.div(style=Style::new().font_size(9.0).color(chex(0xb8b8b8)).white_space(@style.WhiteSpace::NoWrap), name),
    ]
    grid_items.push(@html.div(style=Style::new().flex_col().align(@style.Align::Center).gap(2.0).width(48.0).shrink(0.0), cell))
  }
  let grid = @html.div(style=Style::new().flex_row().wrap().gap_xy(2.0, 6.0).width(204.0), grid_items)
  let hint = @html.div(
    style=Style::new().absolute().left(12.0).top(106.0).font_size(10.0).color(chex(0xb8b8b8)),
    "Accent: " + m.set.accent,
  )
  @html.div(
    style=Style::new().absolute().left(anchor_x).top(anchor_y).width(pw).height(ph).z_index(600),
    attrs=@html.Attrs::build().stop_propagation(),
    [
      back,
      @html.div(style=Style::new().absolute().left(10.0).top(8.0).width(204.0).flex_col(), [grid]),
      hint,
    ],
  )
}
