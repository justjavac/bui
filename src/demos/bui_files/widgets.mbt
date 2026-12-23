// Blender native widget helpers: `WidgetDraw` drawn via `@ui.canvas` +
// `r.draw_widget`, vector icons (mapping `.ic` + `::before`/`::after`), and
// procedural thumbnails (`sample_png` pixels). All embedded in Rabbita `Html`.

const WD_FLAT : Int = 256
const WD_OPEN : Int = 512

fn wd_canvas(
  id : String,
  style : @style.Style,
  attrs : @html.Attrs,
  make : (Double, Double, Double, Double) -> Array[@kit.WidgetDraw],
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

fn with_hover_attrs(a : @html.Attrs, id : String, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  a.on_mouseenter(fn(_ev) { emit(HoverW(id)) }).on_mouseleave(fn(_ev) { emit(HoverW("")) })
}

fn wd_btn_state(m : Model, id : String, base : Int) -> Int {
  if m.hover_w == id {
    base | @kit.WS_HOVER
  } else {
    base
  }
}

fn wd_button(
  id : String,
  label : String,
  st : @style.Style,
  state : Int,
  on_click : @cmd.Cmd,
  _m : Model,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  wd_canvas(
    id,
    st,
    with_hover_attrs(@html.Attrs::build().on_cmd("click", on_click), id, emit),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_align(1)
          .with_state(state),
      ]
    },
  )
}

fn wd_checkbox(
  id : String,
  label : String,
  st : @style.Style,
  checked : Bool,
  on_click : @cmd.Cmd,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let state = (if checked { @kit.WS_SELECTED } else { 0 }) |
    (if m.hover_w == id { @kit.WS_HOVER } else { 0 })
  wd_canvas(
    id,
    st,
    with_hover_attrs(@html.Attrs::build().on_cmd("click", on_click), id, emit),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_CHECKBOX, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(state),
      ]
    },
  )
}

fn wd_radio(
  id : String,
  label : String,
  st : @style.Style,
  on : Bool,
  on_click : @cmd.Cmd,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let state = (if on { @kit.WS_SELECTED } else { 0 }) |
    (if m.hover_w == id { @kit.WS_HOVER } else { 0 })
  wd_canvas(
    id,
    st,
    with_hover_attrs(@html.Attrs::build().on_cmd("click", on_click), id, emit),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_RADIO, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(state),
      ]
    },
  )
}

fn wd_menu_btn(
  id : String,
  label : String,
  st : @style.Style,
  on_click : @cmd.Cmd,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let state = wd_btn_state(m, id, 0)
  wd_canvas(
    id,
    st,
    with_hover_attrs(@html.Attrs::build().on_cmd("click", on_click), id, emit),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_align(1)
          .with_state(state),
      ]
    },
  )
}

fn wd_progress(id : String, st : @style.Style, frac : Double, text : String) -> @ui.Html {
  wd_canvas(
    id,
    st,
    @html.Attrs::build(),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_PROGRESS, @kit.RectF::new(x, y, w, h))
          .with_value(frac.clamp(min=0.0, max=1.0))
          .with_text(text),
      ]
    },
  )
}

fn wd_panel_header(
  id : String,
  title : String,
  st : @style.Style,
  open : Bool,
  on_click : @cmd.Cmd,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let state = (if open { WD_OPEN } else { 0 }) | wd_btn_state(m, id, WD_FLAT)
  wd_canvas(
    id,
    st,
    with_hover_attrs(@html.Attrs::build().on_cmd("click", on_click), id, emit),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_PANEL_HEADER, @kit.RectF::new(x, y, w, h))
          .with_text(title)
          .with_corners(0)
          .with_state(state),
      ]
    },
  )
}

// Blender popup menu (`WIDGET_MENU_BACK` + `WIDGET_MENU_ITEM` rows).
fn menu_popup(
  prefix : String,
  width : Double,
  items : Array[(String, String, @cmd.Cmd)],
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let row_h = 23.0
  let pad = 4.0
  let total_h = pad * 2.0 + row_h * items.length().to_double()
  let rows : Array[@ui.Html] = []
  rows.push(
    wd_canvas(
      prefix + "-back",
      @style.Style::new().absolute().left(0.0).top(0.0).width(width).height(total_h).z_index(0).pointer_events(false),
      @html.Attrs::build(),
      fn(x, y, w, h) {
        [
          @kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(x, y, w, h))
            .with_corners(15),
        ]
      },
    ),
  )
  for i = 0; i < items.length(); i = i + 1 {
    let (label, hint, cmd) = items[i]
    let rid = prefix + "-item" + i.to_string()
    let state = if m.hover_w == rid { @kit.WS_HOVER } else { 0 }
    rows.push(
      wd_canvas(
        rid,
        @style.Style::new()
          .relative()
          .width(width - pad * 2.0)
          .height(row_h)
          .z_index(1)
          .margin(@style.Edge::zero()),
        with_hover_attrs(
          @html.Attrs::build().on_cmd("click", cmd).stop_propagation(),
          rid,
          emit,
        ),
        fn(x, y, w, h) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, w, h))
              .with_text(label)
              .with_text2(hint)
              .with_align(0)
              .with_value(0.0)
              .with_state(state),
          ]
        },
      ),
    )
  }
  @html.div(
    style=@style.Style::new()
      .relative()
      .width(width)
      .height(total_h)
      .z_index(60)
      .padding_all(pad)
      .border_box(),
    rows,
  )
}

// ---- vector icons & thumbnails -----------------------------------------------

fn kind_color_kit(kind : String) -> @kit.Rgba {
  match kind {
    "image" => wd_rgba(0x6f, 0xb3, 0xe0)
    "text" => wd_rgba(0xde, 0xde, 0xde)
    "blend" => wd_rgba(0xe8, 0x7d, 0x0d)
    "audio" => wd_rgba(0xb0, 0x7e, 0xe0)
    "archive" => wd_rgba(0xb0, 0xa0, 0x60)
    "data" => wd_rgba(0x8a, 0xd0, 0x8a)
    _ => wd_rgba(0xcf, 0xcf, 0xcf)
  }
}

/// Draws a folder or a page with folded corner into `(x, y, w, h)` on `r`.
fn draw_icon_shape(
  r : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  is_dir : Bool,
  kind : String,
) -> Unit {
  if is_dir {
    let tab_c = wd_rgba(0xb8, 0x89, 0x38)
    let body_c = wd_rgba(0xd6, 0xa6, 0x4e)
    let hi_c = wd_rgba(0xee, 0xc6, 0x76)
    r.round_rect(x, y + h * 0.12, w * 0.48, h * 0.36, 2.0, tab_c)
    r.round_rect(x, y + h * 0.22, w, h * 0.78, 3.0, body_c)
    let hl_w = if w > 4.0 { w - 4.0 } else { 0.0 }
    r.fill_rect(x + 2.0, y + h * 0.22 + 2.0, hl_w, 1.5, hi_c)
  } else {
    let body_c = kind_color_kit(kind)
    let fold_c = wd_rgba(0x8f, 0x8f, 0x8f)
    let fw = w * 0.3
    let fh = h * 0.3
    r.round_rect(x, y, w, h, 2.0, body_c)
    r.polygon(
      [(x + w - fw, y + 1.0), (x + w - 1.0, y + fh), (x + w - fw, y + fh)],
      fold_c,
    )
    if w >= 26.0 && (kind == "text" || kind == "data") {
      let ink = wd_rgba(0x60, 0x60, 0x60)
      let lw = w * 0.6
      for i = 0; i < 3; i = i + 1 {
        let ly = y + h * 0.45 + i.to_double() * h * 0.13
        r.fill_rect(x + w * 0.18, ly, lw - i.to_double() * w * 0.12, 1.5, ink)
      }
    } else if w >= 26.0 && kind == "image" {
      let sun = wd_rgba(0xff, 0xe0, 0x80)
      r.circle(x + w * 0.68, y + h * 0.36, w * 0.08, 0.0, sun)
      r.polygon(
        [
          (x + w * 0.12, y + h * 0.78),
          (x + w * 0.38, y + h * 0.42),
          (x + w * 0.6, y + h * 0.78),
        ],
        wd_rgba(0x2f, 0x6f, 0xa8),
      )
      r.polygon(
        [
          (x + w * 0.42, y + h * 0.78),
          (x + w * 0.68, y + h * 0.52),
          (x + w * 0.88, y + h * 0.78),
        ],
        wd_rgba(0x3b, 0x82, 0xb8),
      )
    }
  }
}

/// Canvas drawing an icon fitted to the upstream `icon()` aspect ratio inside
/// its box of size `(bw, bh)`.
fn icon_canvas(id : String, e : VEntry, bw : Double, bh : Double) -> @ui.Html {
  let dir = e.dir
  let kind = ventry_kind(e)
  @ui.canvas(
    id,
    fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
      let box_ar = if dir { 1.0 / 0.74 } else { 0.78 }
      let mut iw = w
      let mut ih = w / box_ar
      if ih > h {
        ih = h
        iw = h * box_ar
      }
      draw_icon_shape(r, x + (w - iw) / 2.0, y + (h - ih) / 2.0, iw, ih, dir, kind)
    },
    style=icon_box_style(bw, bh),
    attrs=@html.Attrs::build(),
  )
}

fn folder_mini_canvas(id : String, w : Double, h : Double) -> @ui.Html {
  @ui.canvas(
    id,
    fn(r : @kit.Raster, x : Double, y : Double, cw : Double, ch : Double) {
      draw_icon_shape(r, x, y + ch * 0.1, cw, ch * 0.86, true, "folder")
    },
    style=icon_box_style(w, h),
    attrs=@html.Attrs::build(),
  )
}

fn thumb_canvas(
  id : String,
  kind : Int,
  seed : Int,
  st : @style.Style,
  attrs? : @html.Attrs,
) -> @ui.Html {
  @ui.canvas(
    id,
    fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
      paint_thumb_image(r, x, y, w, h, kind, seed)
    },
    style=st,
    attrs=attrs.unwrap_or(@html.Attrs::build()),
  )
}

/// Custom field (`field()` in upstream): draft text + solid-caret keyframe.
/// Stops propagation so clicking inside the field never starts a box/drag on
/// the underlying list or closes the draft.
fn field_box(id : String, draft : String, w : Double, accent_hex : String) -> @ui.Html {
  let kids : Array[@ui.Html] = []
  if !draft.is_empty() {
    kids.push(
      @html.span(
        style=@style.Style::new().white_space(@style.WhiteSpace::NoWrap).font_size(12.0),
        draft,
      ),
    )
  }
  kids.push(@html.div(style=caret_style(), [@html.nothing]))
  let fs = if w < 0.0 {
    field_style(100.0, true, accent_hex).width_dim(@style.Dim::pct(100.0))
  } else {
    field_style(w, true, accent_hex)
  }
  @html.div(
    id=id,
    style=fs,
    attrs=@html.Attrs::build().stop_propagation(),
    kids,
  )
}
