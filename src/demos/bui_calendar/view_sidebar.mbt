// Toolbar (mini month + calendars) and sidebar (event editor) and footer,
// plus the floating Blender color picker popover (ColorSwatch -> palette).

fn side_row(label : String, ctrl : @html.Html) -> @html.Html {
  @html.div(style=row_style(), [
    @html.span(style=row_k_style(), label),
    ctrl,
  ])
}

fn value_span(txt : String) -> @html.Html {
  @html.span(style=@style.Style::new().color(sc(0xdedede)).font_size(12.0), txt)
}

fn tools_view(m : Model, area_id : Int, emit : @cmd.Emit[Msg], rw : Double, rh : Double) -> @html.Html {
  let ip = if first_area_with_editor(m.areas, "Calendar") == area_id { "" } else { "a" + area_id.to_string() + "-" }
  let first = month_start(m.ui.day)
  let grid0 = first - weekday(first)
  let (y, mo, _) = civil(m.ui.day)
  let tz = zone_off(m.ui.tz)
  let busy = occurrences(m.data, grid0, grid0 + 42, tz, "")

  let mhead = @html.div(style=mhead_style(), [
    @html.div(
      id=uid(ip, "miniprev"),
      style=mini_arrow_style(),
      on_click=emit(MiniPrev),
      "‹",
    ),
    @html.span(style=@style.Style::new().color(sc(0xdedede)).font_size(12.0).bold(), month_short(mo) + " " + y.to_string()),
    @html.div(
      id=uid(ip, "mininext"),
      style=mini_arrow_style(),
      on_click=emit(MiniNext),
      "›",
    ),
  ])

  let mini_kids : Array[@html.Html] = []
  let heads : Array[@html.Html] = []
  for htxt in ["M", "T", "W", "T", "F", "S", "S"] {
    heads.push(@html.div(style=mini_h_style(), htxt))
  }
  mini_kids.push(@html.div(style=mini_row_style(), heads))
  for r = 0; r < 6; r = r + 1 {
    let row_k : Array[@html.Html] = []
    for c = 0; c < 7; c = c + 1 {
      let z = grid0 + r * 7 + c
      let (_, zm, zd) = civil(z)
      let out = zm != mo
      let mut busy_z = false
      for o in busy {
        if div_euclid(o.start, DAY_MIN) == z {
          busy_z = true
        }
      }
      row_k.push(
        @html.div(
          id=uid(ip, "mini" + z.to_string()),
          style=mini_d_style(out, busy_z, z == m.ui.day, z == m.ui.today),
          on_click=emit(MiniPick(z)),
          zd.to_string(),
        ),
      )
    }
    mini_kids.push(@html.div(style=mini_row_style(), row_k))
  }

  let panel_kids : Array[@html.Html] = [
    bl_panel_header(uid(ip, "panel-cal"), "Calendars", m.cal_panel_open, 182.0, m, emit, "calendars"),
  ]
  if m.cal_panel_open {
    for i = 0; i < m.data.cals.length(); i = i + 1 {
      let c = m.data.cals[i]
      let mut n = 0
      for e in m.data.events {
        if e.cal == i {
          n = n + 1
        }
      }
      panel_kids.push(
        @html.div(style=calrow_style(), [
          bl_check(uid(ip, "cal" + i.to_string()), c.shown, 20.0, 20.0, m, emit, CalToggle(i, !c.shown)),
          @html.span(style=calrow_nm_style(), c.name + " (" + n.to_string() + ")"),
          bl_swatch(uid(ip, "calcol" + i.to_string()), c.color, 34.0, 20.0, m, emit, SwatchToggle(i)),
        ]),
      )
    }
  }
  let cal_panel = @html.div(style=side_panel_style(), panel_kids)

  let hint = @html.p(
    style=hint_style().width(176.0),
    "Drag on empty time to add an event. Drag an event to move it, its bottom edge to resize it.",
  )
  @html.div(style=tools_style().width(rw).height(rh).border_box(), [
    mhead,
    @html.div(style=mini_style(), mini_kids),
    cal_panel,
    hint,
  ])
}

fn editor_view(m : Model, area_id : Int, emit : @cmd.Emit[Msg], rw : Double, rh : Double) -> @html.Html {
  let ip = if first_area_with_editor(m.areas, "Calendar") == area_id { "" } else { "a" + area_id.to_string() + "-" }
  let tz = zone_off(m.ui.tz)
  let inner_w = (rw - 16.0).max(100.0)
  let ev_head = bl_panel_header(uid(ip, "panel-ev"), "Event", m.ev_panel_open, inner_w, m, emit, "event")

  match selected_event(m) {
    None => {
      let hint = @html.p(
        style=hint_style().width(inner_w - 8.0),
        "No event selected. Click one, or drag on empty time in the week to make one.",
      )
      let ev_kids : Array[@html.Html] = [ev_head]
      if m.ev_panel_open {
        ev_kids.push(hint)
      }
      return @html.div(style=side_style().width(rw).height(rh).border_box(), [
        @html.div(style=side_panel_style(), ev_kids),
      ])
    }
    Some(e) => {
      let loc = e.start + tz
      let ev_kids : Array[@html.Html] = [ev_head]
      if m.ev_panel_open {
        let title_val = if m.title_dirty { m.title_draft } else { e.title }
        let title_attrs = @html.Attrs::build()
          .on_mouse("mousedown", @cmd.Emit(fn(_me : @common.Mouse) { emit(FieldFocus("etitle")) }))
          .on_focus(fn(_ev) { emit(FieldFocus("etitle")) })
          .on_blur(fn(_ev) { emit(FieldFocus("")) })
          .on_key(
            "keydown",
            @cmd.Emit(fn(k : @common.Keyboard) {
              if k.key() == "Return" { emit(FieldFocus("")) } else { @cmd.none }
            }),
          )
        ev_kids.push(
          side_row(
            "Title",
            @html.input(
              input_type=@html.InputType::Text,
              id=uid(ip, "etitle"),
              value=title_val,
              style=bl_text_input_style(170.0),
              on_input=@cmd.Emit(fn(s : String) { emit(TitleInput(s)) }),
              on_change=@cmd.Emit(fn(s : String) { emit(TitleCommit(s)) }),
              attrs=title_attrs,
            ),
          ),
        )
        ev_kids.push(
          side_row(
            "Calendar",
            bl_dd(
              uid(ip, "ecal"),
              m.data.cals[e.cal].name,
              140.0,
              m.dd_open == dd_key("ecal", area_id),
              m,
              emit,
              DdToggle(dd_key("ecal", area_id)),
            ),
          ),
        )
        ev_kids.push(side_row("Day", value_span(date_label(div_euclid(loc, DAY_MIN)))))
        ev_kids.push(side_row("Starts (h)", bl_num(uid(ip, "estart"), "estart", m, emit)))
        ev_kids.push(side_row("Minutes", bl_num(uid(ip, "edur"), "edur", m, emit)))
        ev_kids.push(@html.p(style=hint_style().width(inner_w - 8.0), "Drag the numbers, or double-click and type math: 1.5*60"))
        ev_kids.push(
          side_row("All day", bl_check(uid(ip, "eallday"), e.all_day, 22.0, 20.0, m, emit, EalldayClick)),
        )
        ev_kids.push(
          side_row("Weekly", bl_check(uid(ip, "erepeat"), e.repeat > 1, 22.0, 20.0, m, emit, ErepeatClick)),
        )
        ev_kids.push(side_row("Times", bl_num(uid(ip, "ecount"), "ecount", m, emit)))
      }
      let ev_panel = @html.div(style=side_panel_style(), ev_kids)

      let notes_val = if m.notes_dirty { m.notes_draft } else { e.notes }
      let notes_attrs = @html.Attrs::build()
        .on_mouse("mousedown", @cmd.Emit(fn(_me : @common.Mouse) { emit(FieldFocus("enotes")) }))
        .on_focus(fn(_ev) { emit(FieldFocus("enotes")) })
        .on_blur(fn(_ev) { emit(FieldFocus("")) })
      let notes_kids : Array[@html.Html] = [
        bl_panel_header(uid(ip, "panel-notes"), "Notes", m.notes_panel_open, inner_w, m, emit, "notes"),
      ]
      if m.notes_panel_open {
        notes_kids.push(
          @html.textarea(
            id=uid(ip, "enotes"),
            value=notes_val,
            rows=5,
            style=bl_textarea_style(inner_w, 86.0),
            on_input=@cmd.Emit(fn(s : String) { emit(NotesInput(s)) }),
            on_change=@cmd.Emit(fn(s : String) { emit(NotesCommit(s)) }),
            attrs=notes_attrs,
            [@html.nothing],
          ),
        )
      }
      let notes_panel = @html.div(style=side_panel_style(), notes_kids)

      let btn_row = @html.div(style=row_style(), [
        bl_btn(uid(ip, "edup"), "Duplicate", 100.0, 22.0, false, false, m, emit, DupClick),
        bl_btn(uid(ip, "edel"), "Delete", 90.0, 22.0, false, false, m, emit, DelClick),
      ])
      @html.div(style=side_style().width(rw).height(rh).border_box(), [
        @html.div(style=colorbar_style(color_of(m.data, e)), [@html.nothing]),
        ev_panel,
        notes_panel,
        btn_row,
      ])
    }
  }
}

fn footer_view(m : Model, _emit : @cmd.Emit[Msg], w : Double) -> @html.Html {
  let tz = zone_off(m.ui.tz)
  let days = week_days_of(m)
  let occ = occurrences(m.data, days[0], days[days.length() - 1] + 1, tz, m.ui.search)
  let mut mins = 0
  for o in occ {
    if !m.data.events[o.idx].all_day {
      mins = mins + o.dur
    }
  }
  let stats = occ.length().to_string() +
    " events · " +
    (mins / 60).to_string() +
    "h " +
    @demos.fmt_int_pad(mins % 60, 2) +
    "m booked"
  let now_txt = "Now " + clock(m.now_min + tz)
  @html.div(style=foot_style(w), [
    @html.span(style=foot_st_style(), m.ui.status),
    @html.span(style=@style.Style::new().color(sc(0xa8a8a8)).font_size(12.0), stats),
    @html.div(style=@style.Style::new().grow(1.0), [@html.nothing]),
    @html.span(style=@style.Style::new().color(sc(0xa8a8a8)).font_size(12.0), now_txt),
  ])
}

// ---- Color picker popover ----

fn cal_palette() -> Array[Int] {
  [
    0x4772b3, 0x5b8dd9, 0x3a5f9b, 0x5aa85a, 0x7cc47c, 0x3f7a3f, 0xe0913a, 0xf0b45e,
    0xb86924, 0x9b6bd1, 0xba8fe8, 0x6f47a8, 0xd95656, 0xe88585, 0x9e3a3a, 0x4db6c4,
    0x79d4de, 0x2c7e8a, 0xd16b9b, 0xe39ec0, 0x8c8c8c, 0xb8b8b8, 0x555555, 0x2b2b2b,
  ]
}

fn color_popup_rect(m : Model, ci : Int) -> Rect4 {
  let aid = first_area_with_editor(m.areas, "Calendar")
  let ar = current_area_rect(m, aid).unwrap_or((0.0, 0.0, 1000.0, 900.0))
  let st = find_area_state(m.areas, aid)
  let regs = area_regions(st.editor, st.side_open, ar.2, ar.3)
  let (tw, tx, ty) = match regs.toolbar {
    Some(r) => (r.2, ar.0 + r.0, ar.1 + r.1)
    None => (200.0, ar.0, ar.1 + HEADER_H)
  }
  let pw = 232.0
  let ph = 138.0
  let px = (tx + tw - 24.0).clamp(min=4.0, max=(m.win_w - pw - 4.0).max(4.0))
  let py = (ty + 165.0 + ci.to_double() * 30.0).clamp(min=ty + 4.0, max=(m.win_h - ph - 4.0).max(4.0))
  (px, py, pw, ph)
}

fn color_picker_view(m : Model, ci : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let (px, py, pw, ph) = color_popup_rect(m, ci)
  let pal = cal_palette()
  let wrap_st = @style.Style::new()
    .absolute()
    .left(px)
    .top(py)
    .width(pw)
    .height(ph)
    .z_index(90)
  let wrap_attrs = @html.Attrs::build().stop_propagation()
  let bg = wd_canvas(
    "cpal-bg",
    @style.Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(pw)
      .height(ph)
      .pointer_events(false),
    @html.Attrs::build(),
    fn(x, y, _cw, _ch) {
      [@kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(x, y, pw, ph))]
    },
  )
  let title_lbl = @html.div(
    style=@style.Style::new()
      .absolute()
      .left(12.0)
      .top(8.0)
      .font_size(12.0)
      .color(sc(0xdedede))
      .pointer_events(false),
    "Calendar color · " + m.data.cals[ci].name,
  )
  let kids : Array[@html.Html] = [bg, title_lbl]
  for j = 0; j < pal.length(); j = j + 1 {
    let col_j = j % 8
    let row_j = j / 8
    let cid = "cpal-" + ci.to_string() + "-" + j.to_string()
    let sw_attrs = @html.Attrs::build()
      .stop_propagation()
      .on_mouse(
        "mouseup",
        @cmd.Emit(fn(_me : @common.Mouse) { emit(CalColorPick(ci, pal[j])) }),
      )
    kids.push(
      wd_canvas(
        cid,
        @style.Style::new()
          .absolute()
          .left(12.0 + col_j.to_double() * 26.5)
          .top(32.0 + row_j.to_double() * 32.0)
          .width(23.0)
          .height(26.0),
        sw_attrs,
        fn(x, y, cw, ch) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(x, y, cw, ch))
              .with_color(u32_rgba(pal[j])),
          ]
        },
      ),
    )
  }
  @html.div(style=wrap_st, attrs=wrap_attrs, kids)
}
