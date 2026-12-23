// Week / Day time-grid view and headers (port of Snap::time_grid / block / chip
// and CalApp::header / day_editor header). Column boxes live at true screen
// positions (Model-driven scroll offset), so Story::bounds matches screen hit tests.

fn uid(ip : String, base : String) -> String {
  ip + base
}

fn area_controls_view(area_id : Int, ip : String, m : Model, emit : @cmd.Emit[Msg]) -> Array[@html.Html] {
  [
    bl_menu_btn(uid(ip, "areamenu"), find_area_state(m.areas, area_id).editor, 78.0, area_id, m, emit),
    bl_btn(uid(ip, "splitv"), "+", 24.0, 21.0, false, false, m, emit, AreaMenuAct("split-v", area_id)),
    bl_btn(
      uid(ip, "maxarea"),
      "[]",
      26.0,
      21.0,
      false,
      m.maximized == Some(area_id),
      m,
      emit,
      AreaMenuAct("max", area_id),
    ),
  ]
}

fn main_header_view(area_id : Int, m : Model, emit : @cmd.Emit[Msg], w : Double) -> @html.Html {
  let ip = if first_area_with_editor(m.areas, "Calendar") == area_id { "" } else { "a" + area_id.to_string() + "-" }
  let view_pairs : Array[@html.Html] = [
    view_radio_with_prefix("Day", Day, ip, m, emit),
    view_radio_with_prefix("Week", Week, ip, m, emit),
    view_radio_with_prefix("Month", Month, ip, m, emit),
    view_radio_with_prefix("Agenda", Agenda, ip, m, emit),
  ]
  let vp_st = @style.Style::new().flex_row().align(@style.Align::Center).gap(6.0).shrink(0.0)
  let search_attrs = @html.Attrs::build()
    .on_mouse("mousedown", @cmd.Emit(fn(_me : @common.Mouse) { emit(FieldFocus("search")) }))
    .on_focus(fn(_ev) { emit(FieldFocus("search")) })
    .on_blur(fn(_ev) { emit(FieldFocus("")) })
    .on_key(
      "keydown",
      @cmd.Emit(fn(k : @common.Keyboard) {
        if k.key() == "Return" { emit(FieldFocus("")) } else { @cmd.none }
      }),
    )
  let area_ctrls = area_controls_view(area_id, ip, m, emit)
  let kids : Array[@html.Html] = [
    bl_btn(uid(ip, "today"), "Today", 50.0, 21.0, false, false, m, emit, TodayClick),
    bl_arrow_btn(uid(ip, "prev"), 2.0, 26.0, 21.0, m, emit, StepClick(-1)),
    bl_arrow_btn(uid(ip, "next"), 0.0, 26.0, 21.0, m, emit, StepClick(1)),
    @html.div(style=hdr_title_style(180.0), title_of(m)),
    @html.div(style=hdr_sep_style(), [@html.nothing]),
    @html.div(style=vp_st, view_pairs),
    @html.div(style=hdr_sep_style(), [@html.nothing]),
    @html.input(
      input_type=@html.InputType::Text,
      id=uid(ip, "search"),
      value=m.ui.search,
      placeholder="Search events",
      style=bl_search_input_style(152.0),
      on_input=@cmd.Emit(fn(s : String) { emit(SearchInput(s)) }),
      on_change=@cmd.Emit(fn(s : String) { emit(SearchCommit(s)) }),
      attrs=search_attrs,
    ),
    @html.span(style=hdr_lbl_style(), "Zone"),
    bl_dd(
      uid(ip, "tz"),
      zone_name(m.ui.tz),
      148.0,
      m.dd_open == dd_key("tz", area_id),
      m,
      emit,
      DdToggle(dd_key("tz", area_id)),
    ),
  ]
  for k in area_ctrls {
    kids.push(k)
  }
  @html.div(style=hdr_style(w), kids)
}

fn view_radio_with_prefix(label : String, v : View, ip : String, m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let rid = uid(ip, "v" + label)
  let rattrs = hover_attrs(rid, @html.Attrs::build(), emit)
  let rc = wd_canvas(rid, @style.Style::new().width(20.0).height(20.0).shrink(0.0), rattrs, fn(x, y, _cw, _ch) {
    let st = if m.ui.view == v { @kit.WS_SELECTED } else { 0 }
    [
      @kit.WidgetDraw::new(@kit.WIDGET_RADIO, @kit.RectF::new(x, y, 20.0, 20.0)).with_state(st),
    ]
  })
  let pair_st = @style.Style::new().flex_row().align(@style.Align::Center).gap(3.0).shrink(0.0)
  @html.div(style=pair_st, on_click=emit(ViewSelect(v)), [
    rc,
    @html.span(style=hdr_lbl_style(), label),
  ])
}

fn day_header_view(area_id : Int, m : Model, emit : @cmd.Emit[Msg], w : Double) -> @html.Html {
  let ip = if first_area_with_editor(m.areas, "Day") == area_id { "" } else { "a" + area_id.to_string() + "-" }
  let ctrl_ip = if first_area_with_editor(m.areas, "Calendar") == area_id { "" } else { "a" + area_id.to_string() + "-" }
  let spacer = @style.Style::new().grow(1.0)
  let area_ctrls = area_controls_view(area_id, ctrl_ip, m, emit)
  let kids : Array[@html.Html] = [
    bl_arrow_btn(uid(ip, "dprev"), 2.0, 26.0, 21.0, m, emit, DayPrev),
    @html.div(style=hdr_title_style(130.0), date_label(m.ui.day)),
    bl_arrow_btn(uid(ip, "dnext"), 0.0, 26.0, 21.0, m, emit, DayNext),
    @html.div(style=spacer, [@html.nothing]),
  ]
  for k in area_ctrls {
    kids.push(k)
  }
  @html.div(style=hdr_style(w), kids)
}

fn chip_view(m : Model, o : Occ, tag : String, emit : @cmd.Emit[Msg]) -> @html.Html {
  let e = m.data.events[o.idx]
  let id = e.id
  let sel = m.ui.sel == Some(id)
  let ghost = match m.ui.drag {
    Some(Chip(gid, _)) => gid == id
    _ => false
  }
  let label = if e.all_day { e.title } else { clock(o.start) + " " + e.title }
  let day = div_euclid(o.start, DAY_MIN)
  let attrs = @html.Attrs::build()
    .tabindex(0)
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(_me : @common.Mouse) { emit(ChipDown(id, day)) }))
  @html.div(
    id=tag + "chip" + id.to_string() + "_" + o.k.to_string(),
    style=chip_style(color_of(m.data, e), sel, ghost),
    attrs=attrs,
    label,
  )
}

fn block_view(
  m : Model,
  o : Occ,
  c : Int,
  n : Int,
  tag : String,
  d : Int,
  col_w : Double,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let e = m.data.events[o.idx]
  let id = e.id
  let top = (o.start - d * DAY_MIN).to_double() / 60.0 * HOUR_H
  let h0 = (o.dur.to_double() / 60.0 * HOUR_H).max(18.0)
  let end = match m.ui.drag {
    Some(Resize(_, rid, _, _, _, rend)) => if rid == id { rend } else { o.start + o.dur }
    _ => o.start + o.dur
  }
  let h = if end == o.start + o.dur {
    h0
  } else {
    ((end - o.start).to_double() / 60.0 * HOUR_H).max(18.0)
  }
  let moving = match m.ui.drag {
    Some(Move(_, mid, _, _, mv)) => mv && mid == id
    _ => false
  }
  let born = m.ui.born == id && m.ui.born != 0
  let sel = m.ui.sel == Some(id)
  let n_d = n.to_double()
  let left_x = (col_w / n_d) * c.to_double() + 2.0
  let w = (col_w / n_d - 4.0).max(4.0)
  let kids : Array[@html.Html] = [
    @html.div(style=ev_t_style(w - 12.0), e.title),
  ]
  if h > 30.0 {
    kids.push(@html.div(style=ev_w_style(w - 12.0), clock(o.start) + " – " + clock(end)))
  }
  let grip_attrs = @html.Attrs::build()
    .tabindex(0)
    .set_bool("pointer_capture", true)
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(_me : @common.Mouse) { emit(GripDown(tag, id, d, o.start, o.dur)) }),
    )
  kids.push(
    @html.div(
      id=tag + "grip" + id.to_string() + "_" + o.k.to_string(),
      style=grip_style(w, h),
      attrs=grip_attrs,
      [@html.nothing],
    ),
  )
  let battrs = @html.Attrs::build()
    .tabindex(0)
    .set_bool("pointer_capture", true)
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(me : @common.Mouse) {
        let p = me.client_pos()
        emit(BlockDown(tag, d, id, o.start, p.x, p.y))
      }),
    )
  @html.div(
    id=tag + "ev" + id.to_string() + "_" + o.k.to_string(),
    style=ev_style(left_x, top, w, h, color_of(m.data, e), sel, moving, born),
    attrs=battrs,
    kids,
  )
}

fn time_grid_view(
  m : Model,
  days : Array[Int],
  tag : String,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let gm = grid_metrics(m, tag)
  let w = gm.main_w
  let h = gm.main_h
  let col_w = gm.col_w
  let body_h = gm.body_h
  let scroll_y = gm.body_y - gm.grid_top
  let tz = zone_off(m.ui.tz)
  let lo = days[0]
  let hi = days[days.length() - 1] + 1
  let occ = occurrences(m.data, lo, hi, tz, m.ui.search)

  // dayhead (rendered after wbody in DOM order so hit_test prefers headers)
  let dh_kids : Array[@html.Html] = [@html.div(style=dayhead_gut_style(DAYHEAD_H), zone_short(m.ui.tz))]
  // allday row
  let ad_kids : Array[@html.Html] = [@html.div(style=allday_gut_style(), "all day")]

  for d in days {
    let (_, _, dn) = civil(d)
    let sel = d == m.ui.day && days.length() > 1
    let dh_attrs = @html.Attrs::build()
      .on_click(fn(_ev) { emit(DayHeadClick(tag, d)) })
      .on_dblclick(fn(_ev) { emit(DayHeadDbl(tag, d)) })
    dh_kids.push(
      @html.div(id=tag + "dh" + d.to_string(), style=dh_style(col_w, sel), attrs=dh_attrs, [
        @html.div(style=dh_day_txt_style(), day_name(weekday(d))),
        @html.div(style=dh_n_style(d == m.ui.today), dn.to_string()),
      ]),
    )
    let chips : Array[@html.Html] = []
    for o in occ {
      let e = m.data.events[o.idx]
      if e.all_day && div_euclid(o.start, DAY_MIN) == d {
        chips.push(chip_view(m, o, tag, emit))
      }
    }
    ad_kids.push(@html.div(style=ad_style(col_w), chips))
  }

  // tgrid: lines + hours first (behind columns, pointer_events(false)), then columns
  let grid_kids : Array[@html.Html] = []
  for hr = 0; hr < 24; hr = hr + 1 {
    let y = hr.to_double() * HOUR_H
    grid_kids.push(@html.div(style=line_style(y, w, false), [@html.nothing]))
    grid_kids.push(@html.div(style=line_style(y + HOUR_H / 2.0, w, true), [@html.nothing]))
  }
  let hours_kids : Array[@html.Html] = []
  for hr = 1; hr < 24; hr = hr + 1 {
    let y = hr.to_double() * HOUR_H - 7.0
    hours_kids.push(@html.div(style=hl_style(y), @demos.fmt_int_pad(hr, 2) + ":00"))
  }
  grid_kids.push(@html.div(style=hours_style(), hours_kids))
  for ci = 1; ci < days.length(); ci = ci + 1 {
    grid_kids.push(@html.div(style=col_sep_style(GUTTER + ci.to_double() * col_w), [@html.nothing]))
  }

  let now_local = m.now_min + tz
  let now_day = div_euclid(now_local, DAY_MIN)
  for ci = 0; ci < days.length(); ci = ci + 1 {
    let d = days[ci]
    let col_id = tag + "col" + d.to_string()
    let col_kids : Array[@html.Html] = []
    let day_occ : Array[Occ] = []
    for o in occ {
      let e = m.data.events[o.idx]
      if !e.all_day && div_euclid(o.start, DAY_MIN) == d {
        day_occ.push(o)
      }
    }
    let cols = columns(day_occ)
    for bi = 0; bi < day_occ.length(); bi = bi + 1 {
      let (c, n) = cols[bi]
      col_kids.push(block_view(m, day_occ[bi], c, n, tag, d, col_w, emit))
    }
    // Create drag preview box
    match m.ui.drag {
      Some(Create(ctag, _, from, to)) => {
        if ctag == tag && div_euclid(from, DAY_MIN) == d {
          let a = from.min(to)
          let b = to.max(a + SNAP)
          let top = (a - d * DAY_MIN).to_double() / 60.0 * HOUR_H
          let bh = (b - a).to_double() / 60.0 * HOUR_H
          col_kids.push(@html.div(style=newbox_style(top, col_w, bh), clock(a) + " – " + clock(b)))
        }
      }
      Some(Move(mtag, mid, _, at, mv)) => {
        if mtag == tag && mv && div_euclid(at, DAY_MIN) == d {
          let ei = find_event(m.data, mid)
          if ei >= 0 {
            let e = m.data.events[ei]
            let top = (at - d * DAY_MIN).to_double() / 60.0 * HOUR_H
            let gh = (e.dur.to_double() / 60.0 * HOUR_H).max(18.0)
            col_kids.push(
              @html.div(
                style=ev_style(2.0, top, (col_w - 4.0).max(4.0), gh, color_of(m.data, e), false, true, false)
                  .pointer_events(false),
                [
                  @html.div(style=ev_t_style(col_w - 16.0), e.title),
                  @html.div(style=ev_w_style(col_w - 16.0), clock(at) + " – " + clock(at + e.dur)),
                ],
              ),
            )
          }
        }
      }
      _ => ()
    }
    if d == now_day {
      let mmin = rem_euclid(now_local, DAY_MIN)
      let top = mmin.to_double() / 60.0 * HOUR_H
      let left_min = (DAY_MIN - mmin).to_double()
      let fall_px = left_min / 60.0 * HOUR_H
      let dur_ms = (left_min * 60000.0).to_int()
      col_kids.push(
        @html.div(
          id=tag + "now" + mmin.to_string(),
          style=now_style(top, col_w, fall_px, dur_ms),
          [@html.div(style=now_dot_style(), [@html.nothing])],
        ),
      )
    }
    let col_attrs = @html.Attrs::build()
      .tabindex(0)
      .set_bool("pointer_capture", true)
      .on_mouse(
        "mousedown",
        @cmd.Emit(fn(me : @common.Mouse) { emit(ColDown(tag, d, me.client_pos().y)) }),
      )
    grid_kids.push(
      @html.div(id=col_id, style=col_style(GUTTER + ci.to_double() * col_w, col_w, d == m.ui.today), attrs=col_attrs, col_kids),
    )
  }

  let body_attrs = @html.Attrs::build().on_wheel(fn(ev) {
    match ev {
      @html.ScrollData(s) => emit(TimeWheel(tag, s.offset_pos().y))
      _ => @cmd.none
    }
  })
  let body_kids : Array[@html.Html] = [
    @html.div(id=tag + "grid", style=tgrid_style(w, -scroll_y), grid_kids),
  ]
  let max_s = (TGRID_H - body_h).max(0.0)
  if max_s > 0.0 && body_h > 0.0 {
    let thumb_h = (body_h * body_h / TGRID_H).max(24.0)
    let thumb_top = (scroll_y / max_s).clamp(min=0.0, max=1.0) * (body_h - thumb_h)
    body_kids.push(
      @html.div(
        style=@style.Style::new()
          .absolute()
          .left(w - 6.0)
          .top(thumb_top)
          .width(5.0)
          .height(thumb_h)
          .radius(2.0)
          .bg(sc(0x555555))
          .pointer_events(false),
        [@html.nothing],
      ),
    )
  }

  let view_kids : Array[@html.Html] = [
    @html.div(id=tag + "body", style=body_style(w, body_h), attrs=body_attrs, body_kids),
    @html.div(style=dayhead_style(w), dh_kids),
    @html.div(style=allday_style(w), ad_kids),
  ]
  @html.div(style=view_style(w, h), view_kids)
}
