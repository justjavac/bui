// View tree for Dayline, typed Style only, with Painter kit_canvas checks & rings.

using @ui {type Html}

fn dbox(st : Style) -> Html {
  @html.div(style=st, [@html.nothing])
}

fn dbox_id(id : String, st : Style) -> Html {
  @html.div(id=id, style=st, [@html.nothing])
}

fn hex_col(s : String) -> Color {
  Color::hex(s).unwrap()
}

fn st_style(m : Model, base : Style, id : Int, born : Int, k : Int) -> Style {
  base.animation(
    st_animation(
      m,
      "rise-p-" + id.to_string() + "-" + born.to_string() + "-" + k.to_string(),
      60 + k * 45,
    ),
  )
}

fn lens_view(m : Model) -> Html {
  let col = sc(0x7d7d82)
  @html.div(style=Style::new().relative().width(m.u(14.0)).height(m.u(14.0)).shrink(0.0).pointer_events(false), [
    dbox(
      Style::new()
        .absolute()
        .left(0.0)
        .top(0.0)
        .width(m.u(14.0))
        .height(m.u(14.0))
        .border_box()
        .border({ width: Edge::all(m.u(2.0)), color: col, radius: m.u(7.0) })
        .radius(m.u(7.0))
        .pointer_events(false),
    ),
    dbox(
      Style::new()
        .absolute()
        .left(m.u(11.0))
        .top(m.u(13.0))
        .width(m.u(5.0))
        .height(m.u(2.0))
        .bg(col)
        .transform(@style.Transform::rotate(45.0))
        .pointer_events(false),
    ),
  ])
}

fn bars_view(m : Model, w : Double, h : Double, col : Color) -> Html {
  let kids : Array[Html] = []
  for y in [0.0, 4.0, 8.0] {
    if y < h {
      kids.push(
        dbox(
          Style::new()
            .absolute()
            .left(0.0)
            .top(m.u(y))
            .width(m.u(w))
            .height(m.u(2.0))
            .bg(col)
            .pointer_events(false),
        ),
      )
    }
  }
  @html.div(
    style=Style::new().relative().width(m.u(w)).height(m.u(h)).shrink(0.0).overflow(@style.Overflow::Hidden).pointer_events(false),
    kids,
  )
}

fn cols_view(m : Model, col : Color) -> Html {
  @html.div(style=Style::new().relative().width(m.u(12.0)).height(m.u(10.0)).shrink(0.0).pointer_events(false), [
    dbox(
      Style::new()
        .absolute()
        .left(m.u(3.5))
        .top(0.0)
        .width(m.u(1.5))
        .height(m.u(10.0))
        .bg(col)
        .pointer_events(false),
    ),
    dbox(
      Style::new()
        .absolute()
        .left(0.0)
        .top(0.0)
        .width(m.u(12.0))
        .height(m.u(10.0))
        .border_box()
        .border({ width: Edge::all(m.u(1.5)), color: col, radius: m.u(2.0) })
        .radius(m.u(2.0))
        .pointer_events(false),
    ),
  ])
}

fn nav_icon_view(m : Model, k : Int, col : Color) -> Html {
  match k {
    0 => {
      let r = m.u(8.0)
      dbox(
        Style::new()
          .width(m.u(12.0))
          .height(m.u(12.0))
          .margin(Edge::all(m.u(2.0)))
          .border_box()
          .border({ width: Edge::all(m.u(2.0)), color: col, radius: r })
          .radius(r)
          .shadows([
            @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=m.u(2.0), color=sc(0x0c0c0d)),
            @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=m.u(3.5), color=col),
          ])
          .shrink(0.0)
          .pointer_events(false),
      )
    }
    1 =>
      dbox(
        Style::new()
          .width(m.u(16.0))
          .height(m.u(16.0))
          .border_box()
          .border({
            width: Edge::trbl(m.u(4.0), m.u(2.0), m.u(2.0), m.u(2.0)),
            color: col,
            radius: m.u(4.0),
          })
          .radius(m.u(4.0))
          .shrink(0.0)
          .pointer_events(false),
      )
    2 =>
      @html.div(style=Style::new().relative().width(m.u(16.0)).height(m.u(16.0)).shrink(0.0).pointer_events(false), [
        dbox(
          Style::new()
            .absolute()
            .left(0.0)
            .top(0.0)
            .width(m.u(16.0))
            .height(m.u(16.0))
            .border_box()
            .border({ width: Edge::all(m.u(2.0)), color: col, radius: m.u(4.0) })
            .radius(m.u(4.0))
            .pointer_events(false),
        ),
        dbox(
          Style::new()
            .absolute()
            .left(m.u(4.0))
            .top(m.u(4.0))
            .width(m.u(4.0))
            .height(m.u(4.0))
            .radius(m.u(1.0))
            .bg(col)
            .pointer_events(false),
        ),
      ])
    3 => {
      let bars : Array[Html] = []
      for y in [0.0, 6.0, 12.0] {
        bars.push(
          dbox(
            Style::new()
              .absolute()
              .left(0.0)
              .top(m.u(y))
              .width(m.u(14.0))
              .height(m.u(2.0))
              .bg(col)
              .pointer_events(false),
          ),
        )
      }
      @html.div(
        style=Style::new().relative().width(m.u(14.0)).height(m.u(16.0)).margin(Edge::trbl(m.u(2.0), 0.0, 0.0, m.u(1.0))).shrink(0.0).pointer_events(false),
        bars,
      )
    }
    4 =>
      @html.div(style=Style::new().relative().width(m.u(16.0)).height(m.u(16.0)).radius(m.u(4.0)).bg(sc(0xe5484d)).shrink(0.0).pointer_events(false), [
        dbox(
          Style::new()
            .absolute()
            .left(m.u(4.0))
            .top(m.u(3.0))
            .width(m.u(4.0))
            .height(m.u(7.0))
            .border({ width: Edge::trbl(0.0, m.u(2.0), m.u(2.0), 0.0), color: sc(0xffffff), radius: 0.0 })
            .transform(@style.Transform::rotate(40.0))
            .pointer_events(false),
        ),
      ])
    _ =>
      @html.div(style=Style::new().relative().width(m.u(16.0)).height(m.u(16.0)).shrink(0.0).pointer_events(false), [
        dbox(
          Style::new()
            .absolute()
            .left(0.0)
            .top(m.u(2.0))
            .width(m.u(16.0))
            .height(m.u(13.0))
            .border_box()
            .border({ width: Edge::all(m.u(2.0)), color: col, radius: m.u(4.0) })
            .radius(m.u(4.0))
            .pointer_events(false),
        ),
        dbox(
          Style::new()
            .absolute()
            .left(m.u(8.0))
            .top(m.u(8.0))
            .width(m.u(4.0))
            .height(m.u(3.0))
            .radius(m.u(1.0))
            .bg(col)
            .pointer_events(false),
        ),
      ])
  }
}

fn dot_icon(m : Model, hex_s : String) -> Html {
  dbox(
    Style::new()
      .width(m.u(16.0))
      .height(m.u(16.0))
      .radius(m.u(5.0))
      .bg(hex_col(hex_s))
      .shrink(0.0)
      .pointer_events(false),
  )
}

fn check_view(
  m : Model,
  html_id : String,
  ring : Ring,
  done_at : Double?,
  neg_margin : Bool,
  from_row : Bool,
  task_id : Int,
  pointer_on : Bool,
  emit : @cmd.Emit[Msg]
) -> Html {
  let hover_key = "chkhover-" + html_id
  let hovered = m.hover == hover_key
  let canvas_id = "cv-" + html_id
  let cv_style = Style::new().width(m.u(22.0)).height(m.u(22.0)).shrink(0.0).pointer_events(false)
  let cv = @demos.kit_canvas(
    canvas_id,
    fn(b, p) {
      let s = b.w / 22.0
      let cx = b.x + b.w / 2.0
      let cy = b.y + b.h / 2.0
      let done = done_at is Some(_)
      let dt = match done_at {
        Some(d) => @demos.now() - d
        None => 0.0
      }
      let mut sc_fill = 1.0
      if done && dt >= 0.0 && dt < 0.28 {
        let u = dt / 0.28
        if u < 0.45 {
          sc_fill = 1.0 + (0.86 - 1.0) * ease_calm().sample(u / 0.45)
        } else {
          sc_fill = 0.86 + (1.0 - 0.86) * ease_calm().sample((u - 0.45) / 0.55)
        }
      }
      let bw_d = if done || ring == Ring::RingPlain { 1.6 } else { 2.0 }
      let r = (11.0 - bw_d / 2.0) * s * sc_fill
      let bw = bw_d * s * sc_fill
      let tr = @demos.transparent()
      if done {
        p.oval(@demos.RectF::new(cx - r, cy - r, r * 2.0, r * 2.0), @demos.rgb(0x1d1d1f), tr, 0.0)
      } else if ring == Ring::RingRed {
        p.with_clip(
          @demos.RectF::new(cx - 11.0 * s * sc_fill, cy - 11.0 * s * sc_fill, 9.0 * s * sc_fill, 22.0 * s * sc_fill),
          fn(p2) {
            p2.oval(
              @demos.RectF::new(cx - 11.0 * s * sc_fill, cy - 11.0 * s * sc_fill, 22.0 * s * sc_fill, 22.0 * s * sc_fill),
              @demos.rgb(0xe5484d),
              tr,
              0.0,
            )
          },
        )
      }
      let base_bc = if done {
        @demos.rgb(0x1d1d1f)
      } else {
        match ring {
          Ring::RingOrange => @demos.rgb(0xf5a524)
          Ring::RingRed => @demos.rgb(0xe5484d)
          Ring::RingPlain => @demos.rgb(0xc4c4c8)
        }
      }
      let bc = if hovered { @demos.rgb(0x8e8e93) } else { base_bc }
      p.line(@demos.arc_points(cx, cy, r, 0.0, 360.0), bc, bw)
      if done {
        let white = @demos.rgb(0xffffff)
        let e1 = @style.Easing::CubicBezier(0.4, 0.0, 1.0, 1.0).sample(
          ((dt - 0.060) / 0.120).clamp(min=0.0, max=1.0),
        )
        let e2 = ease_calm().sample(
          ((dt - 0.175) / 0.170).clamp(min=0.0, max=1.0),
        )
        let pt = fn(lx : Double, ly : Double) -> (Double, Double) {
          (cx + (lx - 11.0) * s * sc_fill, cy + (ly - 11.0) * s * sc_fill)
        }
        let rad1 = 45.0 * @math.PI / 180.0
        let rad2 = -52.0 * @math.PI / 180.0
        let (x0, y0) = pt(bw_d + 4.5, bw_d + 10.0)
        let (x1, y1) = pt(
          bw_d + 4.5 + 5.0 * @math.cos(rad1),
          bw_d + 10.0 + 5.0 * @math.sin(rad1),
        )
        let (x2, y2) = pt(bw_d + 7.6, bw_d + 13.4)
        let (x3, y3) = pt(
          bw_d + 7.6 + 9.0 * @math.cos(rad2),
          bw_d + 13.4 + 9.0 * @math.sin(rad2),
        )
        if e1 > 0.001 {
          p.line([(x0, y0), (x0 + (x1 - x0) * e1, y0 + (y1 - y0) * e1)], white, 2.0 * s * sc_fill)
        }
        if e2 > 0.001 {
          p.line([(x2, y2), (x2 + (x3 - x2) * e2, y2 + (y3 - y2) * e2)], white, 2.0 * s * sc_fill)
        }
      }
    },
    style=cv_style,
  )
  let mut attrs = @html.Attrs::build()
    .on_mouseenter(fn(_d) { emit(Msg::HoverSet(hover_key)) })
    .on_mouseleave(fn(_d) { emit(Msg::HoverClear(hover_key)) })
  if from_row {
    attrs = attrs.stop_propagation()
  }
  @html.div(
    id=html_id,
    style=check_hit_style(m, neg_margin, pointer_on),
    on_click=emit(Msg::ToggleCheck(task_id, from_row)),
    attrs=attrs,
    [cv],
  )
}

fn ring_canvas(
  canvas_id : String,
  m : Model,
  size : Double,
  width : Double,
  track : Int,
  col : Int,
  style : Style
) -> Html {
  @demos.kit_canvas(
    canvas_id,
    fn(b, p) {
      let s = b.w / size
      let cx = b.x + b.w / 2.0
      let cy = b.y + b.h / 2.0
      let r = (size - width) / 2.0 * s
      p.line(@demos.arc_points(cx, cy, r, 0.0, 360.0), @demos.rgb(track), width * s)
      let v = ring_value_at(m, @demos.now()).clamp(min=0.0, max=1.0)
      if v > 0.002 {
        p.line(@demos.arc_points(cx, cy, r, 0.0, 360.0 * v), @demos.rgb(col), width * s)
      }
    },
    style=style.pointer_events(false),
  )
}

fn top_view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let lights = @html.div(
    style=Style::new().flex_row().gap(m.u(8.0)).margin(Edge::trbl(0.0, m.u(12.0), 0.0, 0.0)).shrink(0.0).pointer_events(false),
    [
      dbox(Style::new().width(m.u(12.0)).height(m.u(12.0)).radius(m.u(6.0)).bg(sc(0xff5f57)).shrink(0.0).pointer_events(false)),
      dbox(Style::new().width(m.u(12.0)).height(m.u(12.0)).radius(m.u(6.0)).bg(sc(0xfebc2e)).shrink(0.0).pointer_events(false)),
      dbox(Style::new().width(m.u(12.0)).height(m.u(12.0)).radius(m.u(6.0)).bg(sc(0x28c840)).shrink(0.0).pointer_events(false)),
    ],
  )
  let side_btn = @html.div(
    id="side-toggle",
    style=tb_style(m, false),
    on_click=emit(Msg::ToggleSidebar),
    [
      @html.div(
        style=Style::new().relative().width(m.u(16.0)).height(m.u(16.0)).shrink(0.0).pointer_events(false),
        [
          dbox(
            Style::new()
              .absolute()
              .left(0.0)
              .top(0.0)
              .width(m.u(16.0))
              .height(m.u(16.0))
              .border_box()
              .border({ width: Edge::all(m.u(2.0)), color: sc(0xb4b4b8), radius: m.u(4.0) })
              .radius(m.u(4.0))
              .pointer_events(false),
          ),
          dbox(
            Style::new()
              .absolute()
              .left(m.u(4.0))
              .top(m.u(4.0))
              .width(m.u(4.0))
              .height(m.u(4.0))
              .radius(m.u(1.0))
              .bg(sc(0xb4b4b8))
              .pointer_events(false),
          ),
        ],
      ),
    ],
  )
  let compose_btn = @html.div(
    id="compose",
    style=tb_style(m, false),
    on_click=emit(Msg::ComposeTask),
    [
      @html.div(
        style=Style::new().font_size(m.u(17.0)).line_height(1.0).color(sc(0xb4b4b8)).pointer_events(false),
        "+",
      ),
    ],
  )
  let fwd_btn = @html.div(style=tb_style(m, false), [
    dbox(chev_style(m, 8.0, 2.0, 45.0, 0.0, sc(0xb4b4b8)).margin(Edge::trbl(0.0, 0.0, 0.0, m.u(3.0)))),
  ])
  let back_btn = @html.div(style=tb_style(m, true), [
    dbox(chev_style(m, 8.0, 2.0, -135.0, 0.0, sc(0x4a4a4e)).margin(Edge::trbl(0.0, m.u(3.0), 0.0, 0.0))),
  ])

  let search_kids : Array[Html] = [lens_view(m)]
  if m.query.is_empty() && m.field != Field::FieldSearch {
    search_kids.push(
      @html.div(
        style=Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).min_width(0.0).white_space(@style.WhiteSpace::NoWrap).overflow(@style.Overflow::Hidden).pointer_events(false),
        "Search, or create anything…",
      ),
    )
  } else {
    let q_kids : Array[Html] = []
    if !m.query.is_empty() {
      q_kids.push(@html.text(m.query))
    }
    if m.field == Field::FieldSearch {
      q_kids.push(dbox(caret_style(m, 0x8b8bf5, "blink-search")))
    }
    search_kids.push(
      @html.div(
        style=Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).min_width(0.0).flex_row().align(@style.Align::Center).white_space(@style.WhiteSpace::NoWrap).text_overflow(@style.TextOverflow::Ellipsis).overflow(@style.Overflow::Hidden).color(sc(0xe9e9eb)).font_size(m.u(14.0)).pointer_events(false),
        q_kids,
      ),
    )
  }
  search_kids.push(@html.div(style=kbd_style(m), "Ctrl K"))
  let search = @html.div(
    id="search",
    style=search_style(m, m.field == Field::FieldSearch),
    on_click=emit(Msg::FocusSearch),
    attrs=@html.Attrs::build().stop_propagation(),
    search_kids,
  )
  @html.div(style=top_style(m), [
    lights,
    side_btn,
    compose_btn,
    fwd_btn,
    back_btn,
    search,
  ])
}

fn sidebar_view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let nav_kids : Array[Html] = [dbox(pill_style(m))]
  for k = 0; k < 6; k = k + 1 {
    let on = k == m.nav
    let col = if on { sc(0xffffff) } else { sc(0xa3a3a8) }
    nav_kids.push(
      @html.div(
        id="nav" + k.to_string(),
        style=side_item_style(m, on, 80 + k * 35, "rise-nav-" + k.to_string(), m.sidebar),
        on_click=emit(Msg::SelectNav(k)),
        [
          nav_icon_view(m, k, col),
          @html.div(style=Style::new().pointer_events(false), nav_name(k)),
        ],
      ),
    )
  }
  let kids : Array[Html] = [@html.div(style=Style::new().relative().pointer_events(false), nav_kids)]
  let mut at = 300
  let groups : Array[(String, Array[(String, String)])] = [
    ("Favorites", favorites()),
    ("Recent", recent_items()),
  ]
  for group_pair in groups {
    let (title, items) = group_pair
    kids.push(
      @html.div(style=side_sec_style(m, at, title), [
        @html.div(style=Style::new().pointer_events(false), title),
        dbox(chev_style(m, 5.0, 1.5, -45.0, -3.0, sc(0x6c6c71))),
      ]),
    )
    at = at + 35
    for item in items {
      let (name, hex_s) = item
      kids.push(
        @html.div(
          style=side_item_style(m, false, at, "rise-side-dot-" + title + "-" + name, m.sidebar),
          [
            dot_icon(m, hex_s),
            @html.div(style=Style::new().pointer_events(false), name),
          ],
        ),
      )
      at = at + 35
    }
    at = at + 35
  }
  @html.div(style=side_style(m), kids)
}

fn meta_text_style(m : Model, col : Color, bold : Bool) -> Style {
  Style::new()
    .font_size(m.u(12.5))
    .line_height(1.4)
    .color(col)
    .font_weight(if bold { 600.0 } else { 400.0 })
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
    .pointer_events(false)
}

fn row_view(
  m : Model,
  t : Task,
  k_idx : Int,
  body_w_px : Double,
  pointer_on : Bool,
  emit : @cmd.Emit[Msg]
) -> Html {
  let id = t.id
  let sel = match m.sel {
    Some(s) => s == id
    None => false
  }
  let done = t.done is Some(_)
  let hovered = m.hover == "row-hover-" + id.to_string()
  let meta_kids : Array[Html] = []
  match t.link {
    Some(lk) =>
      meta_kids.push(
        @html.div(style=tag_style(m, None, false), [
          dbox(
            Style::new()
              .width(m.u(9.0))
              .height(m.u(9.0))
              .radius(m.u(2.0))
              .bg(sc(0xf5b200))
              .transform(@style.Transform::rotate(45.0))
              .shrink(0.0)
              .pointer_events(false),
          ),
          @html.text(lk),
        ]),
      )
    None => ()
  }
  match t.when {
    Some(w) => {
      meta_kids.push(@html.div(style=meta_text_style(m, sc(0x8e8e93), false), w.0))
      if !w.1.is_empty() {
        meta_kids.push(@html.div(style=meta_text_style(m, sc(0xe5484d), true), w.1))
      }
    }
    None => ()
  }
  match t.tag {
    Some(tg) => meta_kids.push(@html.div(style=tag_style(m, Some(tg), false), tag_name(tg)))
    None => ()
  }

  let nat_w = @kit.text_measure(t.title, size=m.u(15.5))
  let tw_px = if body_w_px < nat_w { body_w_px } else { nat_w }
  let title_style = Style::new()
    .relative()
    .width(tw_px)
    .min_height(m.u(22.0))
    .font_size(m.u(15.5))
    .font_weight(500.0)
    .line_height(22.0 / 15.5)
    .color(if done { sc(0xa1a1a6) } else { sc(0x1d1d1f) })
    .pointer_events(false)
    .transition([@style.Transition::new("color", 240)])

  let body_kids : Array[Html] = [
    @html.div(style=title_style, [@html.text(t.title), dbox(strike_style(m, tw_px, done, id))]),
  ]
  if meta_kids.length() > 0 {
    body_kids.push(
      @html.div(
        style=Style::new()
          .flex_row()
          .wrap()
          .align(@style.Align::Center)
          .column_gap(m.u(8.0))
          .row_gap(m.u(4.0))
          .margin(Edge::trbl(m.u(5.0), 0.0, 0.0, 0.0))
          .font_size(m.u(12.5))
          .color(sc(0x8e8e93))
          .pointer_events(false),
        meta_kids,
      ),
    )
  }
  let row_key = "row-hover-" + id.to_string()
  let attrs = @html.Attrs::build()
    .on_mouseenter(fn(_d) { emit(Msg::HoverSet(row_key)) })
    .on_mouseleave(fn(_d) { emit(Msg::HoverClear(row_key)) })
  @html.div(
    id="row" + id.to_string() + "-" + t.born.to_string(),
    style=row_style(m, sel, hovered, m.board, pointer_on).animation(row_anim(m, id, t.born, done, k_idx)),
    on_click=emit(Msg::SelectRow(id)),
    attrs=attrs,
    [
      check_view(
        m,
        "chk" + id.to_string(),
        t.ring,
        t.done,
        true,
        true,
        id,
        pointer_on,
        emit,
      ),
      @html.div(
        style=Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).min_width(0.0).pointer_events(false),
        body_kids,
      ),
    ],
  )
}

fn group_view(
  m : Model,
  g : Int,
  first : Bool,
  n : Int,
  sheet_w : Double,
  emit : @cmd.Emit[Msg]
) -> Html {
  let shut = m.shut[g]
  let count = group_count(m, g)
  let cols = nav_groups(m.nav).length()
  let group_w = if m.board {
    if cols > 0 {
      (sheet_w - 28.0 - 26.0 - 12.0 * (cols - 1).to_double()) / cols.to_double()
    } else {
      0.0
    }
  } else {
    sheet_w - 46.0
  }
  let rows_w = if m.board { group_w - 12.0 } else { group_w - 150.0 }
  let body_w_px = m.u(rows_w - 65.0)

  let count_label_text = count.to_string() + " task" + (if count == 1 { "" } else { "s" })
  let ghead = @html.div(
    id="grp" + g.to_string(),
    style=ghead_style(m, m.board),
    on_click=emit(Msg::ToggleGroup(g)),
    [
      @html.div(style=gname_style(m), [
        dbox(gname_chev_style(m, shut)),
        @html.text(group_name(g)),
      ]),
      @html.div(
        style=Style::new().height(m.u(16.0)).margin(Edge::trbl(m.u(3.0), 0.0, 0.0, m.u(16.0))).overflow(@style.Overflow::Hidden).pointer_events(false),
        [
          @html.div(
            id="c" + g.to_string() + "-" + count.to_string(),
            style=count_span_style(m, g, count),
            [@html.div(style=Style::new().pointer_events(false), count_label_text)],
          ),
        ],
      ),
    ],
  )
  let rows_data = group_rows(m, g)
  let rows_kids : Array[Html] = []
  if rows_data.length() == 0 {
    rows_kids.push(
      @html.div(
        style=empty_style(m, None).pointer_events(false),
        if m.query.is_empty() { "All clear." } else { "No matches." },
      ),
    )
  } else {
    let k0 = row_k_base(m, g)
    let mut idx = 0
    for t in rows_data {
      rows_kids.push(row_view(m, t, k0 + idx, body_w_px, !shut, emit))
      idx = idx + 1
    }
  }
  let rows = @html.div(
    id="rows" + g.to_string(),
    style=rows_style(m, shut),
    rows_kids,
  )
  let _ = ghead
  @html.div(
    id="g" + g.to_string() + "-" + m.navs.to_string(),
    style=group_style(m, g, first, n, m.board),
    [ghead, rows],
  )
}

fn sheet_view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let fw = fit_w(m)
  let left = if m.sidebar { SIDEBAR } else { GAP }
  let pane_w = if m.open { PANE + GAP } else { 0.0 }
  let width = fw - left - GAP - pane_w
  let groups = nav_groups(m.nav)
  let name = nav_name(m.nav)

  let seg = @html.div(style=seg_style(m), [
    dbox(
      Style::new()
        .absolute()
        .left(m.u(3.0))
        .top(m.u(3.0))
        .width(m.u(34.0))
        .height(m.u(26.0))
        .radius(m.u(13.0))
        .bg(sc(0x1d1d1f))
        .transform(@style.Transform::translate(m.u(if m.board { 34.0 } else { 0.0 }), 0.0))
        .transition(tr_calm(260))
        .pointer_events(false),
    ),
    @html.div(
      id="list-view",
      style=seg_opt_style(m, !m.board),
      on_click=emit(Msg::SetBoard(false)),
      [bars_view(m, 12.0, 10.0, if !m.board { sc(0xffffff) } else { sc(0x8e8e93) })],
    ),
    @html.div(
      id="board-view",
      style=seg_opt_style(m, m.board),
      on_click=emit(Msg::SetBoard(true)),
      [cols_view(m, if m.board { sc(0xffffff) } else { sc(0x8e8e93) })],
    ),
  ])
  let head = @html.div(style=head_style(m), [
    @html.h1(id="h1-" + m.navs.to_string(), style=h1_style(m), [
      @html.div(style=Style::new().pointer_events(false), name),
    ]),
    @html.div(style=chip_style(m, false), [
      @html.text("Due date"),
      dbox(chev_style(m, 5.0, 1.5, -45.0, -3.0, sc(0x48484c))),
    ]),
    @html.div(style=chip_style(m, true), [bars_view(m, 12.0, 8.0, sc(0x48484c))]),
    seg,
  ])

  let list_kids : Array[Html] = [@html.nothing, @html.nothing, @html.nothing]
  if groups.is_empty() {
    list_kids[0] = @html.div(
      id="empty" + m.navs.to_string(),
      style=empty_style(m, Some(m.navs)).pointer_events(false),
      [
        @html.div(
          style=Style::new().pointer_events(false),
          "Nothing in " + name + " yet. Press + to add something.",
        ),
      ],
    )
  } else {
    let mut n = 0
    for g in groups {
      list_kids[g] = group_view(m, g, n == 0, n, width, emit)
      n = n + 1
    }
  }
  @html.div(
    style=sheet_style(m, left, width),
    [
      head,
      @html.div(id="list", style=list_style(m, m.board), list_kids),
    ],
  )
}

fn sub_box_view(m : Model, on : Bool) -> Html {
  let kids : Array[Html] = [
    dbox(
      Style::new()
        .absolute()
        .left(0.0)
        .top(0.0)
        .width(m.u(16.0))
        .height(m.u(16.0))
        .border_box()
        .radius(m.u(5.0))
        .bg(if on { sc(0x1d1d1f) } else { Color::transparent() })
        .border({
          width: Edge::all(m.u(1.5)),
          color: if on { sc(0x1d1d1f) } else { sc(0xc4c4c8) },
          radius: m.u(5.0),
        })
        .transition(tr_all(160))
        .pointer_events(false),
    ),
  ]
  if on {
    kids.push(
      dbox(
        Style::new()
          .absolute()
          .left(m.u(5.5))
          .top(m.u(3.0))
          .width(m.u(4.0))
          .height(m.u(7.0))
          .border({
            width: Edge::trbl(0.0, m.u(1.8), m.u(1.8), 0.0),
            color: sc(0xffffff),
            radius: 0.0,
          })
          .transform(@style.Transform::rotate(40.0))
          .pointer_events(false),
      ),
    )
  }
  @html.div(style=Style::new().relative().width(m.u(16.0)).height(m.u(16.0)).shrink(0.0).pointer_events(false), kids)
}

fn float_plus_anim(m : Model, streak : Int) -> @style.Animation {
  let frames : Array[(Double, Style)] = []
  for i = 0; i <= 24; i = i + 1 {
    let f = i.to_double() / 24.0
    let (op, y) = if f <= 0.25 {
      let e = ease_calm().sample(f / 0.25)
      (ease_lerp(0.0, 1.0, e), ease_lerp(6.0, 0.0, e))
    } else {
      let e = ease_calm().sample((f - 0.25) / 0.75)
      (ease_lerp(1.0, 0.0, e), ease_lerp(0.0, -18.0, e))
    }
    frames.push((f, Style::new().opacity(op).transform(ty_tf(m.u(y)))))
  }
  @style.Animation::new(
    @style.Keyframes::new("float-" + streak.to_string(), frames),
    900,
    easing=@style.Easing::Linear,
    fill_mode=@style.FillMode::Forwards,
  )
}

fn pane_view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let box_style = pane_style(m)
  let t_opt = match m.sel {
    Some(id) => find_task(m.tasks, id)
    None => None
  }
  match t_opt {
    None => @html.div(style=box_style, [@html.nothing])
    Some(t) => {
      let id = t.id
      let born = t.born
      let done = t.done is Some(_)
      let pointer_on = m.open
      let top_id = "p" + id.to_string() + "-" + born.to_string() + "-1"
      let ptop = @html.div(
        id=top_id,
        style=st_style(
          m,
          Style::new().flex_row().align(@style.Align::Center).gap(m.u(4.0)).height(m.u(40.0)).pointer_events(false),
          id,
          born,
          1,
        ),
        [
          check_view(
            m,
            "pchk" + id.to_string(),
            t.ring,
            t.done,
            false,
            false,
            id,
            pointer_on,
            emit,
          ),
          dbox(Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).pointer_events(false)),
          @html.div(style=rb_style(m, 15.0, 0.0, pointer_on), "↗"),
          @html.div(style=rb_style(m, 9.0, 1.0, pointer_on), "•••"),
          @html.div(
            id="close",
            style=rb_style(m, 20.0, 0.0, pointer_on),
            on_click=emit(Msg::ClosePane),
            "×",
          ),
        ],
      )

      let ptitle = @html.div(
        id="p" + id.to_string() + "-" + born.to_string() + "-2",
        style=st_style(
          m,
          Style::new()
            .font_size(m.u(26.0))
            .font_weight(800.0)
            .letter_spacing(m.u(-0.7))
            .margin(Edge::trbl(m.u(10.0), 0.0, m.u(12.0), 0.0))
            .line_height(1.15)
            .color(if done { sc(0xa1a1a6) } else { sc(0x1d1d1f) })
            .transition([@style.Transition::new("color", 240)])
            .pointer_events(false),
          id,
          born,
          2,
        ),
        [@html.div(style=Style::new().pointer_events(false), t.title)],
      )

      let chips_kids : Array[Html] = []
      if t.daily {
        let mut pk_style = Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(m.u(6.0))
          .pointer_events(false)
        if m.streak > 5 {
          pk_style = pk_style.animation(pop_anim("pop-pk-" + m.streak.to_string()))
        }
        let pk = @html.div(
          id="streak" + m.streak.to_string(),
          style=pk_style,
          [
            dbox(
              Style::new()
                .width(m.u(8.0))
                .height(m.u(8.0))
                .corners({
                  top_left: m.u(4.0),
                  top_right: 0.0,
                  bottom_right: m.u(4.0),
                  bottom_left: m.u(4.0),
                })
                .bg(sc(0xffffff))
                .margin(Edge::trbl(0.0, m.u(1.0), 0.0, m.u(2.0)))
                .transform(@style.Transform::rotate(-45.0))
                .shrink(0.0)
                .pointer_events(false),
            ),
            @html.text(m.streak.to_string() + " in a row"),
          ],
        )
        let streak_kids : Array[Html] = [pk]
        if m.streak > 5 {
          streak_kids.push(
            @html.div(style=Style::new().relative().width(0.0).height(0.0).pointer_events(false), [
              @html.b(
                id="plus" + m.streak.to_string(),
                style=Style::new()
                  .absolute()
                  .left(m.u(30.0))
                  .top(m.u(-2.0))
                  .width(m.u(30.0))
                  .margin(Edge::all(0.0))
                  .color(sc(0xff4b36))
                  .font_size(m.u(14.0))
                  .font_weight(800.0)
                  .white_space(@style.WhiteSpace::NoWrap)
                  .pointer_events(false)
                  .animation(float_plus_anim(m, m.streak)),
                [@html.div(style=Style::new().pointer_events(false), "+1")],
              ),
            ]),
          )
        }
        chips_kids.push(@html.div(style=pchip_style(m, "streak"), streak_kids))
        chips_kids.push(
          @html.div(style=pchip_style(m, "daily"), [
            ring_canvas(
              "cv-ring-mini-" + id.to_string(),
              m,
              14.0,
              2.5,
              0xd5d5d0,
              0xff4b36,
              Style::new().width(m.u(14.0)).height(m.u(14.0)).shrink(0.0),
            ),
            @html.text("Daily · " + m.reps.to_string() + "/100"),
          ]),
        )
      }
      match t.when {
        Some(w) => {
          let label = if w.1.is_empty() { w.0 } else { w.0 + ", " + w.1 }
          chips_kids.push(@html.div(style=pchip_style(m, "when"), label))
        }
        None => ()
      }
      match t.tag {
        Some(tg) => chips_kids.push(@html.div(style=tag_style(m, Some(tg), true), tag_name(tg)))
        None => ()
      }
      chips_kids.push(
        @html.div(
          style=Style::new()
            .width(m.u(28.0))
            .height(m.u(28.0))
            .radius(m.u(14.0))
            .border_box()
            .border({
              width: Edge::all(m.u(1.5)),
              color: sc(0xc4c4c8),
              radius: m.u(14.0),
            })
            .flex_row()
            .align(@style.Align::Center)
            .justify(@style.Justify::Center)
            .color(sc(0x8e8e93))
            .font_size(m.u(16.0))
            .shrink(0.0)
            .pointer_events(false),
          "+",
        ),
      )
      let chips = @html.div(
        id="p" + id.to_string() + "-" + born.to_string() + "-3",
        style=st_style(
          m,
          Style::new().flex_row().wrap().gap(m.u(8.0)).margin(Edge::trbl(0.0, 0.0, m.u(8.0), 0.0)).pointer_events(false),
          id,
          born,
          3,
        ),
        chips_kids,
      )

      let inner : Array[Html] = [ptop, ptitle, chips]
      let mut next_k = 4
      if t.daily {
        let days_kids : Array[Html] = []
        let filled = if m.streak < 7 { m.streak } else { 7 }
        let names = week_names()
        for d = 0; d < 7; d = d + 1 {
          let on = d < filled
          let is_now = on && d + 1 == filled && m.streak > 5
          let dot_base = Style::new()
            .width(m.u(20.0))
            .height(m.u(20.0))
            .margin(Edge::trbl(0.0, m.u(2.0), m.u(4.0), m.u(2.0)))
            .bg(if on { sc(0xff4b36) } else { sc(0xe3e3df) })
            .radius(m.u(10.0))
            .pointer_events(false)
          let dot_st = if is_now {
            dot_base
              .shadow(
                @style.Shadow::new(
                  x=0.0,
                  y=0.0,
                  blur=0.0,
                  spread=m.u(3.0),
                  color=Color::rgba(255, 75, 54, 0.25),
                ),
              )
              .animation(pop_anim("pop-day-" + m.streak.to_string()))
          } else {
            dot_base
          }
          days_kids.push(
            @html.div(
              style=Style::new().width(m.u(24.0)).flex_col().align(@style.Align::Center).font_size(m.u(10.5)).line_height(1.3).color(sc(0xa1a1a6)).font_weight(600.0).shrink(0.0).pointer_events(false),
              [
                dbox_id("wk" + d.to_string() + "-" + m.streak.to_string(), dot_st),
                @html.text(names[d]),
              ],
            ),
          )
        }
        let ring_box = @html.div(
          style=Style::new().relative().width(m.u(64.0)).height(m.u(64.0)).shrink(0.0).pointer_events(false),
          [
            ring_canvas(
              "cv-ring-big-" + id.to_string(),
              m,
              64.0,
              7.0,
              0xe1e1dc,
              0xff4b36,
              Style::new().absolute().left(0.0).top(0.0).width(m.u(64.0)).height(m.u(64.0)),
            ),
            @html.div(
              style=Style::new().absolute().left(0.0).top(0.0).width(m.u(64.0)).height(m.u(64.0)).flex_row().align(@style.Align::Center).justify(@style.Justify::Center).font_size(m.u(15.0)).font_weight(800.0).letter_spacing(m.u(-0.3)).color(sc(0x1d1d1f)).pointer_events(false),
              m.reps.to_string() + "%",
            ),
          ],
        )
        inner.push(
          @html.div(
            id="p" + id.to_string() + "-" + born.to_string() + "-4",
            style=st_style(
              m,
              Style::new()
                .margin(Edge::trbl(m.u(14.0), 0.0, 0.0, 0.0))
                .radius(m.u(18.0))
                .bg(sc(0xf2f2ef))
                .padding(Edge::all(m.u(14.0)))
                .border_box()
                .flex_row()
                .gap(m.u(14.0))
                .align(@style.Align::Center)
                .pointer_events(false),
              id,
              born,
              4,
            ),
            [
              ring_box,
              @html.div(
                style=Style::new().grow(1.0).shrink(1.0).min_width(0.0).pointer_events(false),
                [
                  @html.div(style=Style::new().font_size(m.u(12.0)).color(sc(0x8e8e93)).font_weight(600.0).margin(Edge::trbl(0.0, 0.0, m.u(8.0), 0.0)).pointer_events(false), "This week"),
                  @html.div(style=Style::new().flex_row().gap(m.u(3.0)).pointer_events(false), days_kids),
                ],
              ),
            ],
          ),
        )
        next_k = 5
      }

      let subs_kids : Array[Html] = []
      let mut n = 0
      for sub in t.subs {
        subs_kids.push(
          @html.div(
            id="sub" + id.to_string() + "-" + n.to_string(),
            style=sub_row_style(m, sub.1, id, born, pointer_on),
            on_click=emit(Msg::ToggleSubtask(id, n)),
            [
              sub_box_view(m, sub.1),
              @html.div(style=Style::new().pointer_events(false), sub.0),
            ],
          ),
        )
        n = n + 1
      }
      let editing = m.field == Field::FieldNote
      let note_kids : Array[Html] = []
      if m.note.is_empty() && !editing {
        note_kids.push(@html.text("Write a subtask or a note…"))
      } else {
        if !m.note.is_empty() {
          note_kids.push(@html.text(m.note))
        }
        note_kids.push(dbox(caret_style(m, 0x5b5bd6, "blink-note")))
      }
      subs_kids.push(
        @html.div(
          id="note",
          style=note_style(m, editing),
          on_click=emit(Msg::FocusNote),
          attrs=@html.Attrs::build().stop_propagation(),
          note_kids,
        ),
      )
      inner.push(
        @html.div(
          id="p" + id.to_string() + "-" + born.to_string() + "-" + next_k.to_string(),
          style=st_style(
            m,
            Style::new().margin(Edge::trbl(m.u(16.0), 0.0, 0.0, 0.0)).pointer_events(false),
            id,
            born,
            next_k,
          ),
          subs_kids,
        ),
      )

      @html.div(id="detail-pane", style=box_style, [
        @html.div(
          style=Style::new().padding(Edge::trbl(m.u(18.0), m.u(18.0), 0.0, m.u(22.0))).pointer_events(false),
          inner,
        ),
      ])
    }
  }
}

fn toast_slot_view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  match m.toast {
    Some((tid, _)) =>
      match find_task(m.tasks, tid) {
        Some(t) => {
          let ok_icon = @html.div(
            style=Style::new().relative().width(m.u(18.0)).height(m.u(18.0)).radius(m.u(9.0)).bg(sc(0x30a46c)).shrink(0.0).pointer_events(false),
            [
              dbox(
                Style::new()
                  .absolute()
                  .left(m.u(6.0))
                  .top(m.u(3.0))
                  .width(m.u(4.0))
                  .height(m.u(8.0))
                  .border({
                    width: Edge::trbl(0.0, m.u(2.0), m.u(2.0), 0.0),
                    color: sc(0xffffff),
                    radius: 0.0,
                  })
                  .transform(@style.Transform::rotate(40.0))
                  .pointer_events(false),
              ),
            ],
          )
          let undo_btn = @html.div(
            id="undo",
            style=Style::new()
              .height(m.u(32.0))
              .padding(Edge::trbl(0.0, m.u(14.0), 0.0, m.u(14.0)))
              .radius(m.u(16.0))
              .bg(sc(0x2e2e31))
              .color(sc(0xffffff))
              .font_weight(600.0)
              .flex_row()
              .align(@style.Align::Center)
              .shrink(0.0)
              .transition(tr_all(140))
              .hover(Style::new().bg(sc(0x3a3a3e)))
              .active(Style::new().transform(@style.Transform::scale(0.96))),
            on_click=emit(Msg::UndoToast),
            attrs=@html.Attrs::build().stop_propagation(),
            "Undo",
          )
          @html.div(style=toasts_style(m), [
            @html.div(
              id="toast" + m.toasts.to_string(),
              style=toast_style(m),
              [
                ok_icon,
                @html.div(
                  style=Style::new().white_space(@style.WhiteSpace::NoWrap).pointer_events(false),
                  "Completed “" + t.title + "”",
                ),
                undo_btn,
              ],
            ),
          ])
        }
        None => @html.nothing
      }
    None => @html.nothing
  }
}

fn view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  @html.body(
    id="root",
    style=body_style(m),
    attrs=@html.Attrs::build().tabindex(0).on_click(fn(_d) { emit(Msg::RootClick) }),
    [
      @html.div(style=ui_root_style(m), [
        top_view(m, emit),
        sidebar_view(m, emit),
        sheet_view(m, emit),
        pane_view(m, emit),
        toast_slot_view(m, emit),
      ]),
    ],
  )
}
