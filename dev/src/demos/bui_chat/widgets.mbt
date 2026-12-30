// Blender native widget helpers built on @ui.canvas + @kit.WidgetDraw and
// @demos.kit_canvas + Painter, embedded in a Rabbita Html tree.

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

fn wd_rgba(r : Int, g : Int, b : Int, a? : Double) -> @kit.Rgba {
  @kit.Rgba::new(
    r.to_double() / 255.0,
    g.to_double() / 255.0,
    b.to_double() / 255.0,
    a.unwrap_or(1.0),
  )
}

fn rgba_hex(h : String, alpha : Double) -> @kit.Rgba {
  let clean = h.trim().to_owned()
  match @demos.parse_hex(clean) {
    Some(u) => {
      let r = ((u >> 16) & 0xffU).reinterpret_as_int()
      let g = ((u >> 8) & 0xffU).reinterpret_as_int()
      let b = (u & 0xffU).reinterpret_as_int()
      wd_rgba(r, g, b, a=alpha)
    }
    None => wd_rgba(71, 114, 179, a=alpha)
  }
}

fn hover_click_attrs(
  emit : @cmd.Emit[Msg],
  id : String,
  click : @cmd.Cmd,
  with_press : Bool
) -> @html.Attrs {
  let mut a = @html.Attrs::build()
    .on_cmd("click", click)
    .on_mouseenter(fn(_e) { emit(Msg::WEnter(id)) })
    .on_mouseleave(fn(_e) { emit(Msg::WLeave(id)) })
  if with_press {
    a = a
      .on_mouse(
        "mousedown",
        @cmd.Emit(fn(_m : @common.Mouse) { emit(Msg::WDown(id)) }),
      )
      .on_mouse(
        "mouseup",
        @cmd.Emit(fn(_m : @common.Mouse) { emit(Msg::WUp) }),
      )
  }
  a
}

fn widget_state(m : Model, id : String, base : Int) -> Int {
  let mut st = base
  if m.hover_w == id {
    st = st | @kit.WS_HOVER
  }
  if m.press_w == id {
    st = st | @kit.WS_PRESSED
  }
  st
}

fn wbtn(
  kind : Int,
  m : Model,
  emit : @cmd.Emit[Msg],
  id : String,
  label : String,
  style : @style.Style,
  base_state : Int,
  click : @cmd.Cmd,
  title? : String
) -> @html.Html {
  let st = widget_state(m, id, base_state)
  let attrs0 = hover_click_attrs(emit, id, click, true)
  let attrs = match title {
    Some(t) => attrs0.with_title(t)
    None => attrs0
  }
  wd_canvas(
    id,
    style,
    attrs,
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(kind, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(st)
          .with_align(1),
      ]
    },
  )
}

fn wmenu_btn(
  m : Model,
  emit : @cmd.Emit[Msg],
  id : String,
  label : String,
  style : @style.Style,
  click : @cmd.Cmd
) -> @html.Html {
  let st = widget_state(m, id, 0)
  wd_canvas(
    id,
    style,
    hover_click_attrs(emit, id, click, false),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, w, h))
          .with_text(label)
          .with_state(st)
          .with_align(1),
      ]
    },
  )
}

fn wpanel_header(
  m : Model,
  emit : @cmd.Emit[Msg],
  id : String,
  label : String,
  open_flag : Bool,
  w : Double,
  h : Double,
  click : @cmd.Cmd
) -> @html.Html {
  let base = if open_flag { WD_OPEN } else { 0 }
  let st = widget_state(m, id, base)
  wd_canvas(
    id,
    @style.Style::new().width(w).height(h).shrink(0.0),
    @html.Attrs::build()
      .on_cmd("click", click)
      .on_mouseenter(fn(_e) { emit(Msg::WEnter(id)) })
      .on_mouseleave(fn(_e) { emit(Msg::WLeave(id)) }),
    fn(x, y, bw, bh) {
      [
        @kit.WidgetDraw::new(
          @kit.WIDGET_PANEL_HEADER,
          @kit.RectF::new(x, y, bw, bh),
        )
          .with_text(label)
          .with_state(st)
          .with_corners(0)
          .with_align(0),
      ]
    },
  )
}

fn wswatch(
  m : Model,
  emit : @cmd.Emit[Msg],
  id : String,
  hex : String,
  w : Double,
  h : Double,
  click : @cmd.Cmd?
) -> @html.Html {
  let col = rgba_hex(hex, 1.0)
  let mut st = 0
  if m.hover_w == id {
    st = st | @kit.WS_HOVER
  }
  if m.press_w == id {
    st = st | @kit.WS_PRESSED
  }
  let clickable = click is Some(_)
  let mut attrs = @html.Attrs::build()
    .on_mouseenter(fn(_e) { emit(Msg::WEnter(id)) })
    .on_mouseleave(fn(_e) { emit(Msg::WLeave(id)) })
  if clickable {
    attrs = attrs
      .on_mouse(
        "mousedown",
        @cmd.Emit(fn(_m : @common.Mouse) { emit(Msg::WDown(id)) }),
      )
      .on_mouse(
        "mouseup",
        @cmd.Emit(fn(_m : @common.Mouse) { emit(Msg::WUp) }),
      )
    match click {
      Some(c) => attrs = attrs.on_cmd("click", c)
      None => ()
    }
  }
  let stl = @style.Style::new()
    .width(w)
    .height(h)
    .shrink(0.0)
    .pointer_events(clickable)
  wd_canvas(
    id,
    stl,
    attrs,
    fn(x, y, bw, bh) {
      [
        @kit.WidgetDraw::new(
          @kit.WIDGET_SWATCH,
          @kit.RectF::new(x, y, bw, bh),
        )
          .with_color(col)
          .with_state(st),
      ]
    },
  )
}

fn wmenu_back_canvas(
  id : String,
  w : Double,
  h : Double
) -> @html.Html {
  wd_canvas(
    id,
    @style.Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(w)
      .height(h)
      .pointer_events(false),
    @html.Attrs::build(),
    fn(x, y, bw, bh) {
      [
        @kit.WidgetDraw::new(
          @kit.WIDGET_MENU_BACK,
          @kit.RectF::new(x, y, bw, bh),
        ),
      ]
    },
  )
}

fn wmenu_item_canvas(
  m : Model,
  emit : @cmd.Emit[Msg],
  id : String,
  label : String,
  right_hint : String,
  selected : Bool,
  w : Double,
  h : Double,
  click : @cmd.Cmd
) -> @html.Html {
  let mut st = 0
  if selected {
    st = st | @kit.WS_SELECTED
  }
  let st2 = widget_state(m, id, st)
  wd_canvas(
    id,
    @style.Style::new().width(w).height(h).shrink(0.0),
    @html.Attrs::build()
      .on_cmd("click", click)
      .on_mouseenter(fn(_e) { emit(Msg::WEnter(id)) })
      .on_mouseleave(fn(_e) { emit(Msg::WLeave(id)) })
      .stop_propagation(),
    fn(x, y, bw, bh) {
      [
        @kit.WidgetDraw::new(
          @kit.WIDGET_MENU_ITEM,
          @kit.RectF::new(x, y, bw, bh),
        )
          .with_text(label)
          .with_text2(right_hint)
          .with_state(st2),
      ]
    },
  )
}

// Avatar circle with initial and optional status dot. ring_hex is the panel bg
// behind the avatar for the status dot's cutout ring.
fn avatar_view(
  st : @style.Style,
  s : Double,
  initial : String,
  dot_hex : String?,
  ring_hex : String,
  id? : String
) -> @html.Html {
  let kids : Array[@html.Html] = []
  kids.push(
    @html.span(style=@style.Style::new().pointer_events(false), initial),
  )
  match dot_hex {
    Some(hex) =>
      kids.push(@html.div(style=dot_style_ring(s, hex, ring_hex), [@html.nothing]))
    None => ()
  }
  match id {
    Some(i) => @html.div(id=i, style=st.pointer_events(false), kids)
    None => @html.div(style=st.pointer_events(false), kids)
  }
}

fn mention_words(t : String) -> Array[(Bool, String)] {
  let out : Array[(Bool, String)] = []
  let mut rest = t
  while true {
    match rest.find("@you") {
      Some(at) => {
        let before = rest[:at].to_owned()
        for w in before.split(" ") {
          let ws = w.to_owned()
          if ws.length() > 0 {
            out.push((false, ws))
          }
        }
        out.push((true, "@you"))
        rest = rest[at + 4:].to_owned()
      }
      None => {
        for w in rest.split(" ") {
          let ws = w.to_owned()
          if ws.length() > 0 {
            out.push((false, ws))
          }
        }
        break
      }
    }
  }
  out
}

fn message_text_view(t : String, s : Double, max_w : Double) -> @html.Html {
  if !t.contains("@you") {
    return @html.div(style=txt_style(s), t)
  }
  let items = mention_words(t)
  let kids : Array[@html.Html] = []
  for pair in items {
    if pair.0 {
      kids.push(@html.span(style=ment_style(s).shrink(0.0), "@you"))
    } else {
      kids.push(
        @html.span(
          style=@style.Style::new()
            .color(sc(0xdcddde))
            .font_size(14.0 * s)
            .line_height(1.45)
            .shrink(0.0)
            .white_space(@style.WhiteSpace::NoWrap),
          pair.1,
        ),
      )
    }
  }
  @html.div(
    style=txt_style(s)
      .flex_row()
      .wrap()
      .width(max_w)
      .column_gap(4.5 * s)
      .row_gap(0.0),
    kids,
  )
}

fn voice_meter_canvas(
  id : String,
  m_idx : Int,
  vol : Double,
  muted : Bool,
  deafened : Bool,
  st : @style.Style
) -> @html.Html {
  @demos.kit_canvas(
    id,
    fn(b, p) {
      let lvl = voice_level(m_idx, vol, muted, deafened, @demos.now())
      let n = 12
      let bw = b.w / n.to_double()
      for i = 0; i < n; i = i + 1 {
        let x = b.x + i.to_double() * bw
        let f = 1.0 - (i.to_double() - n.to_double() / 2.0).abs() /
          (n.to_double() / 2.0)
        let h = (lvl * f * 1.4 + 0.08).min(1.0) * b.h
        let col = if i.to_double() / n.to_double() > 0.8 && lvl > 0.8 {
          @demos.rgb(0xf04747)
        } else {
          @demos.rgb(0x43b581)
        }
        p.quad(
          @demos.RectF::new(x + 1.0, b.y + (b.h - h) / 2.0, bw - 2.0, h),
          1.5,
          col,
          @demos.transparent(),
          0.0,
        )
      }
    },
    style=st,
  )
}

// Vector reaction / voice icons: kit's UI font has no color-emoji glyphs on all
// platforms, so draw crisp deterministic vector icons on the raster directly.

fn draw_emoji_icon(r : @kit.Raster, x : Double, y : Double, sz : Double, kind : String) -> Unit {
  let s = sz
  let px = fn(u : Double) -> Double { x + u * s }
  let py = fn(v : Double) -> Double { y + v * s }
  let lw = (s / 14.0).max(0.8)
  match kind {
    "👍" => {
      let gold = @demos.rgb(0xf2c14e)
      let cuff = @demos.rgb(0x5b8dd9)
      r.polygon([
        (px(0.30), py(0.50)),
        (px(0.45), py(0.50)),
        (px(0.60), py(0.16)),
        (px(0.47), py(0.10)),
        (px(0.34), py(0.32)),
      ], gold)
      r.round_rect(px(0.30), py(0.44), 0.54 * s, 0.46 * s, 0.10 * s, gold)
      r.round_rect(px(0.09), py(0.46), 0.19 * s, 0.44 * s, 0.04 * s, cuff)
      let shade = @demos.rgb(0xd49b26)
      r.line(px(0.42), py(0.59), px(0.80), py(0.59), lw, shade)
      r.line(px(0.42), py(0.72), px(0.78), py(0.72), lw, shade)
    }
    "🔥" => {
      let orange = @demos.rgb(0xf06d24)
      let yellow = @demos.rgb(0xffd15c)
      r.polygon([
        (px(0.50), py(0.06)),
        (px(0.68), py(0.28)),
        (px(0.86), py(0.48)),
        (px(0.88), py(0.72)),
        (px(0.74), py(0.92)),
        (px(0.26), py(0.92)),
        (px(0.12), py(0.72)),
        (px(0.14), py(0.46)),
        (px(0.34), py(0.28)),
      ], orange)
      r.circle(px(0.50), py(0.70), 0.20 * s, 0.0, orange)
      r.polygon([
        (px(0.50), py(0.42)),
        (px(0.68), py(0.66)),
        (px(0.64), py(0.86)),
        (px(0.36), py(0.86)),
        (px(0.32), py(0.66)),
      ], yellow)
    }
    "😂" => {
      let yellow = @demos.rgb(0xf7cf46)
      let edge = @demos.rgb(0xd9a520)
      let dark = @demos.rgb(0x5a3d1e)
      r.circle(px(0.50), py(0.50), 0.43 * s, 0.0, yellow)
      r.circle(px(0.50), py(0.50), 0.43 * s, lw * 0.7, edge)
      r.line(px(0.22), py(0.38), px(0.31), py(0.31), lw, dark)
      r.line(px(0.31), py(0.31), px(0.40), py(0.38), lw, dark)
      r.line(px(0.60), py(0.38), px(0.69), py(0.31), lw, dark)
      r.line(px(0.69), py(0.31), px(0.78), py(0.38), lw, dark)
      r.ellipse(px(0.50), py(0.64), 0.20 * s, 0.14 * s, 0.0, dark)
      r.ellipse(px(0.50), py(0.70), 0.11 * s, 0.06 * s, 0.0, @demos.rgb(0xe86a8a))
      let tear = @demos.rgb(0x5aa0e0)
      r.ellipse(px(0.15), py(0.50), 0.065 * s, 0.11 * s, 0.0, tear)
      r.ellipse(px(0.85), py(0.50), 0.065 * s, 0.11 * s, 0.0, tear)
    }
    "🎉" => {
      r.polygon([
        (px(0.08), py(0.90)),
        (px(0.44), py(0.34)),
        (px(0.78), py(0.68)),
      ], @demos.rgb(0xe06b8f))
      r.line(px(0.20), py(0.74), px(0.52), py(0.50), lw * 0.9, @demos.rgb(0xe3913c))
      r.line(px(0.30), py(0.84), px(0.64), py(0.60), lw * 0.9, @demos.rgb(0xe3913c))
      r.fill_rect(px(0.42), py(0.08), 0.12 * s, 0.12 * s, @demos.rgb(0xf04747))
      r.fill_rect(px(0.66), py(0.18), 0.12 * s, 0.12 * s, @demos.rgb(0x43b581))
      r.fill_rect(px(0.80), py(0.40), 0.11 * s, 0.11 * s, @demos.rgb(0x5aa0e0))
      r.fill_rect(px(0.56), py(0.26), 0.10 * s, 0.10 * s, @demos.rgb(0xe0c35a))
      r.line(px(0.52), py(0.16), px(0.62), py(0.06), lw, @demos.rgb(0x43b581))
      r.line(px(0.76), py(0.26), px(0.88), py(0.20), lw, @demos.rgb(0xf04747))
    }
    "👀" => {
      let white = @demos.rgb(0xf4f4f5)
      let rim = @demos.rgb(0x6b6e75)
      let pupil = @demos.rgb(0x1f2024)
      r.ellipse(px(0.27), py(0.52), 0.20 * s, 0.25 * s, 0.0, white)
      r.ellipse(px(0.27), py(0.52), 0.20 * s, 0.25 * s, lw * 0.6, rim)
      r.ellipse(px(0.73), py(0.52), 0.20 * s, 0.25 * s, 0.0, white)
      r.ellipse(px(0.73), py(0.52), 0.20 * s, 0.25 * s, lw * 0.6, rim)
      r.circle(px(0.31), py(0.53), 0.095 * s, 0.0, pupil)
      r.circle(px(0.77), py(0.53), 0.095 * s, 0.0, pupil)
      r.circle(px(0.34), py(0.49), 0.032 * s, 0.0, white)
      r.circle(px(0.80), py(0.49), 0.032 * s, 0.0, white)
    }
    "✔" => {
      let green = @demos.rgb(0x43b581)
      r.line(px(0.18), py(0.52), px(0.40), py(0.74), 0.15 * s, green)
      r.line(px(0.40), py(0.74), px(0.84), py(0.24), 0.15 * s, green)
    }
    "speaker" => {
      let col = @demos.rgb(0xb9bbbe)
      r.fill_rect(px(0.08), py(0.36), 0.20 * s, 0.28 * s, col)
      r.polygon([
        (px(0.28), py(0.36)),
        (px(0.50), py(0.18)),
        (px(0.50), py(0.82)),
        (px(0.28), py(0.64)),
      ], col)
      let wcol = @demos.rgb(0x8e9297)
      r.line(px(0.62), py(0.34), px(0.72), py(0.50), lw, wcol)
      r.line(px(0.72), py(0.50), px(0.62), py(0.66), lw, wcol)
      r.line(px(0.76), py(0.24), px(0.90), py(0.50), lw, wcol)
      r.line(px(0.90), py(0.50), px(0.76), py(0.76), lw, wcol)
    }
    _ => ()
  }
}

fn icon_canvas(id : String, kind : String, st : @style.Style) -> @html.Html {
  @ui.canvas(
    id,
    fn(r, x, y, w, h) { draw_emoji_icon(r, x, y, w.min(h), kind) },
    style=st.pointer_events(false),
  )
}

fn wpick_btn(
  m : Model,
  emit : @cmd.Emit[Msg],
  id : String,
  emoji : String,
  style : @style.Style,
  click : @cmd.Cmd
) -> @html.Html {
  let st = widget_state(m, id, 0)
  let em = emoji
  wd_canvas_with_icon(id, style, hover_click_attrs(emit, id, click, false), st, em)
}

fn wd_canvas_with_icon(
  id : String,
  style : @style.Style,
  attrs : @html.Attrs,
  st : Int,
  emoji : String
) -> @html.Html {
  @ui.canvas(
    id,
    fn(r, x, y, w, h) {
      r.draw_widget(
        @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(x, y, w, h))
          .with_text("")
          .with_state(st)
          .with_align(1),
      )
      let sz = (h - 8.0).min(w - 8.0).max(8.0)
      draw_emoji_icon(r, x + (w - sz) / 2.0, y + (h - sz) / 2.0, sz, emoji)
    },
    style=style,
    attrs=attrs,
  )
}

fn warrow(id : String, open_flag : Bool, size : Double) -> @html.Html {
  wd_canvas(
    id,
    @style.Style::new()
      .width(size)
      .height(size)
      .shrink(0.0)
      .pointer_events(false),
    @html.Attrs::build(),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_ARROW, @kit.RectF::new(x, y, w, h))
          .with_value(if open_flag { 1.0 } else { 0.0 }),
      ]
    },
  )
}
