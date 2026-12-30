// Chart editor: range/kind/width/colors header and live Painter chart from cell values.

priv struct ChartData {
  labels : Array[String]
  series_names : Array[String]
  series_vals : Array[Array[Double]]
}

fn palette_colors_chart() -> Array[Int] {
  [0x4772b3, 0xe0913a, 0x5aa85a, 0xc9567a, 0x8b6bd1, 0x3fb5b0]
}

/// First row of labels and first column of series names when they are text.
fn chart_data(book : Book, computed : Array[Val], ch : Chart) -> ChartData {
  let s = ch.sheet.min(book.sheets.length() - 1).max(0)
  let a = ch.a
  let b = ch.b
  let mut head_row = false
  for c = a.1 + 1; c <= b.1; c = c + 1 {
    if computed_at(computed, s, a.0, c) is ValText(_) {
      head_row = true
    }
  }
  let mut head_col = true
  let rstart = a.0 + (if head_row { 1 } else { 0 })
  for r = rstart; r <= b.0; r = r + 1 {
    let v = computed_at(computed, s, r, a.1)
    if !(v is ValText(_) || v is ValEmpty) {
      head_col = false
    }
  }
  let r0 = a.0 + (if head_row { 1 } else { 0 })
  let c0 = a.1 + (if head_col { 1 } else { 0 })
  let labels : Array[String] = []
  for c = c0; c <= b.1; c = c + 1 {
    if head_row {
      labels.push(val_text(computed_at(computed, s, a.0, c)))
    } else {
      labels.push(col_name(c))
    }
  }
  let series_names : Array[String] = []
  let series_vals : Array[Array[Double]] = []
  for r = r0; r <= b.0; r = r + 1 {
    let name = if head_col {
      val_text(computed_at(computed, s, r, a.1))
    } else {
      "Row " + (r + 1).to_string()
    }
    series_names.push(name)
    let vals : Array[Double] = []
    for c = c0; c <= b.1; c = c + 1 {
      match val_num(computed_at(computed, s, r, c)) {
        Ok(n) => vals.push(n)
        Err(_) => vals.push(0.0)
      }
    }
    series_vals.push(vals)
  }
  { labels, series_names, series_vals }
}

fn nice_step(max : Double) -> Double {
  let raw = (max / 5.0).max(0.000000001)
  let mut mag = 1.0
  if raw >= 1.0 {
    while mag * 10.0 <= raw {
      mag = mag * 10.0
    }
  } else {
    while mag > raw {
      mag = mag / 10.0
    }
  }
  let n = raw / mag
  let k = if n <= 1.0 { 1.0 } else if n <= 2.0 { 2.0 } else if n <= 5.0 { 5.0 } else { 10.0 }
  mag * k
}

fn chart_color_at(colors : Array[Int], i : Int) -> Int {
  let pal = palette_colors_chart()
  if i < 3 && i < colors.length() {
    colors[i]
  } else {
    pal[i % pal.length()]
  }
}

fn chart_title_text(m : Model) -> String {
  let ch = m.ui.chart
  let sh = m.book.sheets[ch.sheet.min(m.book.sheets.length() - 1).max(0)]
  sh.name + " · " + addr(ch.a) + ":" + addr(ch.b)
}

fn draw_chart(
  b : @demos.RectF,
  p : @demos.Painter,
  d : ChartData,
  kind : Int,
  width : Double,
  colors : Array[Int],
  title : String
) -> Unit {
  let x0 = b.x
  let y0 = b.y
  let w = b.w
  let h = b.h
  let text = @demos.rgb(0xb8b8b8)
  if title.length() > 0 {
    p.text_full(x0 + 14.0, y0 + 7.0, title, 13.0, @demos.rgb(0xe4e4e4), flags=@kit.FONT_BOLD)
  }
  if d.series_vals.length() == 0 || d.labels.length() == 0 || w < 60.0 || h < 60.0 {
    p.text(x0 + 16.0, y0 + 16.0, "Select a range and press Chart Selection", 13.0, text)
    return
  }
  // legend along the top below the title
  let mut lx = x0 + 62.0
  for i = 0; i < d.series_names.length(); i = i + 1 {
    let name = d.series_names[i]
    p.quad(@demos.RectF::new(lx, y0 + 26.0, 10.0, 10.0), 2.0, @demos.rgb(chart_color_at(colors, i)), @demos.transparent(), 0.0)
    p.text(lx + 14.0, y0 + 23.0, name, 11.0, text)
    lx = lx + 22.0 + name.length().to_double() * 6.5
  }
  let plot_x = x0 + 62.0
  let plot_y = y0 + 44.0
  let plot_w = (w - 82.0).max(1.0)
  let plot_h = (h - 78.0).max(1.0)
  if kind == 3 {
    // pie of each series' total
    let totals : Array[Double] = []
    for vals in d.series_vals {
      let mut s = 0.0
      for v in vals {
        s = s + v
      }
      totals.push(s.max(0.0))
    }
    let mut sum = 0.0
    for t in totals {
      sum = sum + t
    }
    let r = plot_w.min(plot_h) / 2.0 * width.clamp(min=0.3, max=1.0)
    let cx = plot_x + plot_w / 2.0
    let cy = plot_y + plot_h / 2.0
    let mut at = 90.0
    for i = 0; i < totals.length(); i = i + 1 {
      let t = totals[i]
      let ext = t / sum.max(0.000000001) * 360.0
      p.arc(@demos.RectF::new(cx - r, cy - r, 2.0 * r, 2.0 * r), at, 0.0 - ext, @demos.rgb(chart_color_at(colors, i)))
      let mid = (at - ext / 2.0) * (@math.PI / 180.0)
      let pct = t / sum.max(0.000000001) * 100.0
      if pct > 4.0 {
        p.text(cx + @math.cos(mid) * r * 0.62 - 14.0, cy - @math.sin(mid) * r * 0.62 - 6.0, fixed_str(pct, 0) + "%", 12.0, @demos.rgb(0xffffff))
      }
      at = at - ext
    }
    return
  }
  let mut max_v = 0.0
  for vals in d.series_vals {
    for v in vals {
      if v > max_v {
        max_v = v
      }
    }
  }
  let step = nice_step(max_v)
  let top = (@math.ceil(max_v / step)).max(1.0) * step
  let y_of = fn(v : Double) -> Double { plot_y + plot_h - (v / top) * plot_h }
  // grid lines and their values
  let mut v = 0.0
  let mut guard_n = 0
  while v <= top + step * 0.01 && guard_n < 64 {
    guard_n = guard_n + 1
    let y = y_of(v)
    p.line([(plot_x, y), (plot_x + plot_w, y)], @demos.rgb(if v == 0.0 { 0x5a5a5a } else { 0x343434 }), 1.0)
    p.text(x0 + 6.0, y - 7.0, grouped(v, 0), 11.0, text)
    v = v + step
  }
  p.line([(plot_x, plot_y), (plot_x, plot_y + plot_h)], @demos.rgb(0x4a4a4a), 1.0)
  let n = d.labels.length().to_double()
  let slot = plot_w / n
  for k = 0; k < d.labels.length(); k = k + 1 {
    let l = d.labels[k]
    p.text(plot_x + slot * (k.to_double() + 0.5) - l.length().to_double() * 3.2, plot_y + plot_h + 6.0, l, 11.0, text)
  }
  let ns = d.series_vals.length().to_double()
  match kind {
    0 => {
      let group = slot * width
      let bar = group / ns
      for i = 0; i < d.series_vals.length(); i = i + 1 {
        let vals = d.series_vals[i]
        for k = 0; k < vals.length(); k = k + 1 {
          let v = vals[k]
          let x = plot_x + slot * k.to_double() + (slot - group) / 2.0 + bar * i.to_double()
          let y = y_of(v.max(0.0))
          let bh = (plot_y + plot_h) - y
          p.quad(
            @demos.RectF::new(x + 0.5, y, (bar - 1.0).max(1.0), bh.max(0.0)),
            2.0.min(bar / 3.0),
            @demos.rgb(chart_color_at(colors, i)),
            @demos.transparent(),
            0.0,
          )
        }
      }
    }
    _ => {
      for i = 0; i < d.series_vals.length(); i = i + 1 {
        let vals = d.series_vals[i]
        let pts : Array[(Double, Double)] = []
        for k = 0; k < vals.length(); k = k + 1 {
          pts.push((plot_x + slot * (k.to_double() + 0.5), y_of(vals[k])))
        }
        let c = @demos.rgb(chart_color_at(colors, i))
        if kind == 2 && pts.length() > 0 {
          let poly = pts.copy()
          poly.push((pts[pts.length() - 1].0, y_of(0.0)))
          poly.push((pts[0].0, y_of(0.0)))
          p.polygon(poly, { ..c, a: 0.28 })
        }
        if pts.length() >= 2 {
          p.line(pts, c, 1.0 + width * 3.0)
        }
        for pt in pts {
          p.oval(@demos.RectF::new(pt.0 - 3.0, pt.1 - 3.0, 6.0, 6.0), c, @demos.rgb(0x262626), 1.0)
        }
      }
    }
  }
}

fn chart_toolbar_view(m : Model, emit : @cmd.Emit[Msg], menu_y : Double) -> @ui.Html {
  let ch = m.ui.chart
  let sh_idx = ch.sheet.min(m.book.sheets.length() - 1).max(0)
  let label = m.book.sheets[sh_idx].name + "!" + addr(ch.a) + ":" + addr(ch.b)
  let kinds = ["Bars", "Lines", "Area", "Pie"]
  let kind_idx = ch.kind.clamp(min=0, max=3)
  let kids : Array[@ui.Html] = []
  kids.push(
    @html.div(
      id="chrange",
      style=hdr_lbl_style().shrink(0.0).margin(@style.Edge::trbl(0.0, 0.0, 0.0, 4.0)),
      label,
    ),
  )
  kids.push(
    bl_menu_btn("ckind", kinds[kind_idx], tb_menu_style(90.0), m.open_menu == "ckind", menu_y, m.hover_w, emit),
  )
  kids.push(lbl_div(34.0, if ch.kind == 1 { "Line" } else { "Width" }))
  let frac = ((ch.width - 0.1) / 0.9).clamp(min=0.0, max=1.0)
  kids.push(
    wd_canvas(
      "cwidth",
      @style.Style::new().width(120.0).height(20.0).shrink(0.0),
      @html.Attrs::build()
        .on_mouse("mousedown", @cmd.Emit(fn(mo : @common.Mouse) {
          emit(ChartWidthDown(mo.client_pos().x))
        }))
        .on_wheel(fn(ev) {
          match ev {
            @html.ScrollData(s) => emit(ChartWidthWheel(s.offset_pos().y))
            _ => @cmd.none
          }
        })
        .on_mouseenter(fn(_ev) { emit(HoverWMsg("cwidth")) })
        .on_mouseleave(fn(_ev) { emit(LeaveWMsg("cwidth")) })
        ,
      fn(x, y, w, h) {
        [
          @kit.WidgetDraw::new(@kit.WIDGET_SLIDER, @kit.RectF::new(x, y, w, h))
            .with_value(frac)
            .with_text2(fixed_str(ch.width, 2))
            .with_state(hover_bit(m.hover_w, "cwidth")),
        ]
      },
    ),
  )
  for k = 0; k < 3; k = k + 1 {
    kids.push(
      bl_swatch(
        "ccol" + k.to_string(),
        ch.colors[k],
        1.0,
        @style.Style::new().width(34.0).height(20.0).shrink(0.0),
        "ccol" + k.to_string(),
        menu_y,
        m.hover_w,
        emit,
      ),
    )
  }
  @html.div(style=hdr_style(), kids)
}

fn chart_body_view(m : Model, _emit : @cmd.Emit[Msg], b : AreaBox, w : Double, h : Double) -> @ui.Html {
  let ch = m.ui.chart
  let data = chart_data(m.book, m.computed, ch)
  let kind = ch.kind
  let width = ch.width
  let colors = ch.colors.copy()
  let title = chart_title_text(m)
  @html.div(
    style=chartwrap_style().width(w).height(h),
    [
      @demos.kit_canvas(
        "chart-canvas-" + b.id.to_string(),
        fn(box, p) { draw_chart(box, p, data, kind, width, colors, title) },
        style=@style.Style::new().absolute().left(0.0).top(0.0).width(w).height(h),
      ),
    ],
  )
}
