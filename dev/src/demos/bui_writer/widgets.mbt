// High-level Rabbita Html components whose pixels are kit's own WidgetDraw
// Blender widgets (drawn via @ui.canvas -> @kit.Raster::draw_widget).

const WD_FLAT : Int = 256

fn uid(base : String, suffix : String) -> String {
  if suffix.is_empty() { base } else { base + suffix }
}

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
    style=style,
    attrs=attrs,
  )
}

fn wd_rgba(r : Int, g : Int, b : Int, a? : Double) -> @kit.Rgba {
  @kit.Rgba::new(
    r.to_double() / 255.0,
    g.to_double() / 255.0,
    b.to_double() / 255.0,
    a.unwrap_or(1.0),
  )
}

fn wd_hex(c : Int) -> @kit.Rgba {
  wd_rgba((c >> 16) & 255, (c >> 8) & 255, c & 255)
}

fn wd_est_w(label : String, pad : Double) -> Double {
  (char_count(label).to_double() * 6.6 + pad).max(28.0)
}

fn wd_btn(
  id : String,
  label : String,
  state : Int,
  attrs : @html.Attrs,
  w? : Double,
  h? : Double
) -> @ui.Html {
  let bw = w.unwrap_or(wd_est_w(label, 24.0))
  let bh = h.unwrap_or(22.0)
  wd_canvas(
    id,
    @style.Style::new().width(bw).height(bh).margin(@style.Edge::all(0.0)).shrink(0.0),
    attrs,
    fn(x, y, ww, hh) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(x, y, ww, hh))
          .with_text(label)
          .with_state(state)
          .with_align(1),
      ]
    },
  )
}

fn wd_toggle(
  id : String,
  label : String,
  on : Bool,
  hovered : Bool,
  attrs : @html.Attrs,
  w? : Double,
  h? : Double
) -> @ui.Html {
  let bw = w.unwrap_or(wd_est_w(label, 22.0))
  let bh = h.unwrap_or(22.0)
  let mut st = 0
  if on {
    st = st + @kit.WS_SELECTED
  }
  if hovered {
    st = st + @kit.WS_HOVER
  }
  wd_canvas(
    id,
    @style.Style::new().width(bw).height(bh).margin(@style.Edge::all(0.0)).shrink(0.0),
    attrs,
    fn(x, y, ww, hh) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_TOGGLE, @kit.RectF::new(x, y, ww, hh))
          .with_text(label)
          .with_state(st)
          .with_align(1),
      ]
    },
  )
}

fn wd_swatch(
  id : String,
  hex_c : Int,
  attrs : @html.Attrs,
  w? : Double,
  h? : Double
) -> @ui.Html {
  let bw = w.unwrap_or(34.0)
  let bh = h.unwrap_or(22.0)
  wd_canvas(
    id,
    @style.Style::new().width(bw).height(bh).margin(@style.Edge::all(0.0)).shrink(0.0),
    attrs,
    fn(x, y, ww, hh) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(x, y, ww, hh))
          .with_color(wd_hex(hex_c)),
      ]
    },
  )
}

fn wd_checkbox(
  id : String,
  label : String,
  on : Bool,
  attrs : @html.Attrs,
  w? : Double,
  h? : Double
) -> @ui.Html {
  let bw = w.unwrap_or(wd_est_w(label, 34.0))
  let bh = h.unwrap_or(22.0)
  let st = if on { @kit.WS_SELECTED } else { 0 }
  wd_canvas(
    id,
    @style.Style::new().width(bw).height(bh).margin(@style.Edge::all(0.0)).shrink(0.0),
    attrs,
    fn(x, y, ww, hh) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_CHECKBOX, @kit.RectF::new(x, y, ww, hh))
          .with_text(label)
          .with_state(st),
      ]
    },
  )
}

fn wd_menu_btn(
  id : String,
  label : String,
  attrs : @html.Attrs,
  w? : Double,
  h? : Double
) -> @ui.Html {
  let bw = w.unwrap_or(120.0)
  let bh = h.unwrap_or(24.0)
  wd_canvas(
    id,
    @style.Style::new().width(bw).height(bh).margin(@style.Edge::all(0.0)).shrink(0.0),
    attrs,
    fn(x, y, ww, hh) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, ww, hh))
          .with_text(label),
      ]
    },
  )
}

fn btn_attrs(id : String, _m : Model, emit : @cmd.Emit[Msg], cmd : @cmd.Cmd) -> @html.Attrs {
  @html.Attrs::build()
    .on_click(fn(_ev) { cmd })
    .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
    .on_mouseleave(fn(_ev) { emit(HoverW("")) })
}

fn wd_hover_state(m : Model, id : String) -> Int {
  if m.hover_w == id { @kit.WS_HOVER } else { 0 }
}

fn ink_presets() -> Array[Int] {
  [0x1b1b1b, 0x20356a, 0x4772b3, 0x2e7d32, 0xc62828, 0x8e24aa, 0xd97706, 0x6d4c41]
}

fn mark_presets() -> Array[Int] {
  [0xffe58a, 0xfff59d, 0xa5d6a7, 0x90caf9, 0xf48fb1, 0xffcc80, 0xe0e0e0, 0xffffff]
}

fn paper_presets() -> Array[Int] {
  [0xffffff, 0xfaf8f0, 0xf2f6fc, 0xf4f4f2]
}

fn swatch_palette_view(
  target : String,
  presets : Array[Int],
  suffix : String,
  x : Double,
  y : Double,
  emit : @cmd.Emit[Msg]
) -> @ui.Html {
  let cols = 4
  let rows = (presets.length() + cols - 1) / cols
  let pw = cols.to_double() * 36.0 + 14.0
  let ph = rows.to_double() * 28.0 + 14.0
  let kids : Array[@html.Html] = []
  kids.push(
    wd_canvas(
      uid("pal-back-" + target, suffix),
      @style.Style::new()
        .absolute()
        .left(0.0)
        .top(0.0)
        .width(pw)
        .height(ph)
        .pointer_events(false),
      @html.Attrs::build(),
      fn(bx, by, _w, _h) {
        [
          @kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(bx, by, pw, ph))
            .with_corners(15),
        ]
      },
    ),
  )
  for i = 0; i < presets.length(); i = i + 1 {
    let r = i / cols
    let c = i % cols
    let hex_c = presets[i]
    let kid_id = uid("pal-" + target + "-" + i.to_string(), suffix)
    kids.push(
      wd_canvas(
        kid_id,
        @style.Style::new()
          .absolute()
          .left(7.0 + c.to_double() * 36.0)
          .top(7.0 + r.to_double() * 28.0)
          .width(30.0)
          .height(22.0),
        @html.Attrs::build().on_click(fn(_ev) { emit(SwatchPickFor(target, hex_c)) }),
        fn(bx, by, ww, hh) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(bx, by, ww, hh))
              .with_color(wd_hex(hex_c)),
          ]
        },
      ),
    )
  }
  @html.div(
    style=@style.Style::new()
      .absolute()
      .left(x)
      .top(y)
      .width(pw)
      .height(ph)
      .z_index(80),
    kids,
  )
}

fn bl_range_input(
  id : String,
  value : Double,
  min_v : Double,
  max_v : Double,
  step_v : Double,
  style : @style.Style,
  emit : @cmd.Emit[Msg],
  on_val : (Double) -> Msg
) -> @html.Html {
  let a = @html.Attrs::build()
    .set_str("min", @demos.fmt_fixed(min_v, 6))
    .set_str("max", @demos.fmt_fixed(max_v, 6))
    .set_str("step", @demos.fmt_fixed(step_v, 6))
    .on_focus(fn(_ev) { emit(FocusField(id)) })
    .on_blur(fn(_ev) { emit(BlurField(id)) })
  let emit_num = @cmd.Emit(fn(s : String) {
    match @demos.parse_double(s) {
      Some(v) => emit(on_val(v))
      None => @cmd.none
    }
  })
  @html.input(
    input_type=@html.InputType::Range,
    value=@demos.fmt_fixed(value, 6),
    on_input=emit_num,
    on_change=emit_num,
    style=style,
    id=id,
    attrs=a,
  )
}

fn bl_text_input(
  id : String,
  value : String,
  placeholder : String,
  style : @style.Style,
  emit : @cmd.Emit[Msg],
  mk_msg : (String) -> Msg
) -> @html.Html {
  let a = @html.Attrs::build()
    .on_focus(fn(_ev) { emit(FocusField(id)) })
    .on_blur(fn(_ev) { emit(BlurField(id)) })
  @html.input(
    input_type=@html.InputType::Text,
    value=value,
    placeholder=placeholder,
    on_input=@cmd.Emit(fn(s : String) { emit(mk_msg(s)) }),
    style=style,
    id=id,
    attrs=a,
  )
}

fn wd_number(
  id : String,
  val_str : String,
  w : Double,
  attrs : @html.Attrs
) -> @ui.Html {
  wd_canvas(
    id,
    @style.Style::new()
      .width(w)
      .height(23.0)
      .margin(@style.Edge::all(0.0))
      .shrink(0.0),
    attrs,
    fn(x, y, ww, hh) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_NUMBER, @kit.RectF::new(x, y, ww, hh))
          .with_text("")
          .with_text2(val_str)
          .with_align(1),
      ]
    },
  )
}
