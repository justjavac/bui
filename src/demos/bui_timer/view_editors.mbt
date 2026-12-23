// Declarative Rabbita views for the six Blender editors.

fn row_text_style() -> Style {
  Style::new().color(chex(0xe6e6e6)).white_space(@style.WhiteSpace::NoWrap).shrink(0.0)
}

fn bl_panel_header(id : String, title : String, open : Bool, w : Double, msg : Msg, m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let base = if open { WD_OPEN } else { 0 }
  let st = wd_hover_state(id, base, m)
  let attrs = @html.Attrs::build()
    .on_click(fn(_ev) { emit(msg) })
    .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
    .on_mouseleave(fn(_ev) { emit(LeaveW(id)) })
    .stop_propagation()
  wd_canvas(id, Style::new().width(w).height(24.0).shrink(0.0).border_box(), attrs, fn(x, y, w, h) {
    [
      @kit.WidgetDraw::new(@kit.WIDGET_PANEL_HEADER, @kit.RectF::new(x, y, w, h))
        .with_text(title)
        .with_state(st),
    ]
  })
}

fn panel_block(
  id : String,
  title : String,
  pkey : String,
  default_open : Bool,
  side_w : Double,
  body : Array[@html.Html],
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let open = panel_is_open(m, pkey, default_open)
  let w = (side_w - 16.0).max(80.0)
  let inner = @html.div(
    style=Style::new().flex_col().width_dim(Dim::pct(100.0)).border_box(),
    body,
  )
  @html.div(
    style=side_details_style(),
    [
      bl_panel_header(id, title, open, w, TogglePanel(pkey), m, emit),
      if open { inner } else { @html.nothing },
    ],
  )
}

fn grid_card_layout(content_w : Double, min_card : Double, gap : Double) -> Double {
  let n0 = @math.floor((content_w + gap) / (min_card + gap)).to_int()
  let cols = if n0 < 1 { 1 } else { n0 }
  let cw = (content_w - (cols - 1).to_double() * gap) / cols.to_double()
  cw.max(120.0)
}

fn empty_box(txt : String) -> @html.Html {
  @html.div(
    style=Style::new().width_dim(Dim::pct(100.0)).flex_row().justify(@style.Justify::Center).margin(Edge::trbl(28.0, 8.0, 0.0, 8.0)).border_box(),
    [@html.span(txt, style=empty_style().margin(Edge::zero()).text_align(@style.TextAlign::Center))],
  )
}

// Analog clock face (Painter/Pen, port of upstream face()).
fn paint_face(sec : Double, accent : @kit.Rgba) -> ( @demos.RectF, @demos.Painter) -> Unit {
  fn(b, p) {
    let pen = @demos.Pen::new(b, p, 100.0)
    let night = !(sec >= 21600.0 && sec < 72000.0)
    let bg = if night { @demos.rgb(0x1f2330) } else { @demos.rgb(0xe9e9e9) }
    let ink = if night { @demos.rgb(0xd8dcf0) } else { @demos.rgb(0x262626) }
    pen.disc(50.0, 50.0, 48.0, bg, @demos.rgb(0x1a1a1a), 1.0)
    for k = 0; k < 60; k = k + 1 {
      let long = k % 5 == 0
      pen.ray(
        50.0,
        50.0,
        k.to_double() * 6.0,
        if long { 39.0 } else { 42.0 },
        45.0,
        @demos.with_alpha(ink, if long { 0.9 } else { 0.35 }),
        if long { 1.6 } else { 0.8 },
      )
    }
    pen.ray(50.0, 50.0, (sec / 3600.0 % 12.0) * 30.0, -4.0, 24.0, ink, 3.4)
    pen.ray(50.0, 50.0, (sec / 60.0 % 60.0) * 6.0, -4.0, 34.0, ink, 2.4)
    pen.ray(50.0, 50.0, @math.floor(sec) % 60.0 * 6.0, -8.0, 38.0, accent, 1.2)
    pen.disc(50.0, 50.0, 2.6, accent, @demos.transparent(), 0.0)
  }
}

// Countdown ring: track plus remaining arc glowing in accent (port of ring_dial()).
fn paint_ring(frac : Double, color : @kit.Rgba) -> (@demos.RectF, @demos.Painter) -> Unit {
  fn(b, p) {
    let pen = @demos.Pen::new(b, p, 100.0)
    pen.arc(50.0, 50.0, 44.0, 0.0, 360.0, @demos.rgb(0x262626), 6.0)
    let to = 360.0 * (1.0 - frac.clamp(min=0.0, max=1.0))
    if to > 0.5 {
      pen.glow_arc(50.0, 50.0, 44.0, 0.0, to, color, 6.0, 2)
    }
  }
}

fn paint_sw_dial(laps : Array[Double], total : Double, accent : @kit.Rgba) -> (@demos.RectF, @demos.Painter) -> Unit {
  fn(b, p) {
    let pen = @demos.Pen::new(b, p, 100.0)
    pen.disc(50.0, 50.0, 48.0, @demos.rgb(0x262626), @demos.rgb(0x1a1a1a), 1.0)
    for k = 0; k < 60; k = k + 1 {
      let long = k % 5 == 0
      pen.ray(
        50.0,
        50.0,
        k.to_double() * 6.0,
        if long { 40.0 } else { 43.0 },
        46.0,
        @demos.rgb(if long { 0xbdbdbd } else { 0x6a6a6a }),
        0.9,
      )
    }
    for m_lap in laps {
      pen.ray(50.0, 50.0, (m_lap % 60.0) * 6.0, 30.0, 38.0, @demos.rgb(0xe0a040), 1.4)
    }
    pen.arc(50.0, 50.0, 34.0, 0.0, (total % 60.0) * 6.0, @demos.with_alpha(accent, 0.35), 3.0)
    pen.ray(50.0, 50.0, (total % 60.0) * 6.0, -8.0, 44.0, accent, 1.4)
    pen.disc(50.0, 50.0, 2.8, accent, @demos.transparent(), 0.0)
  }
}

fn side_shell(side_w : Double, kids : Array[@html.Html]) -> @html.Html {
  @html.div(style=side_style().width(side_w), kids)
}

fn main_shell(main_w : Double, focus_bg : Bool, is_pomo : Bool, kids : Array[@html.Html]) -> @html.Html {
  let base = main_style(focus_bg)
  let st = if is_pomo { base.merge(pomo_style()) } else { base }
  @html.div(style=st.width(main_w), kids)
}

// ---------------------------------------------------------------------------
// World Clock

fn render_world_clock(n : Int, main_w : Double, side_w : Double, m : Model, emit : @cmd.Emit[Msg]) -> (Array[@html.Html], Array[@html.Html], Array[@html.Html]) {
  let pfx = "wc" + n.to_string() + "-"
  let accent = accent_style(m)
  let raccent = accent_rgba(m)
  let content_w = (main_w - 24.0).max(120.0)
  let card_w = grid_card_layout(content_w, 170.0, 10.0)
  let cards : Array[@html.Html] = []
  for c in m.cities {
    let (sec, day) = local_time(m.base, m.now_s, c.offset)
    let (_, home_day) = local_time(m.base, m.now_s, m.set.home)
    let rel = match day - home_day {
      0 => "Today"
      1 => "Tomorrow"
      _ => "Yesterday"
    }
    let diff = c.offset - m.set.home
    let sign = if diff >= 0.0 { "+" } else { "−" }
    let night = !(sec >= 21600.0 && sec < 72000.0)
    let sel = m.city_sel == c.id
    let cid = c.id
    cards.push(
      @html.div(
        id=pfx + "city" + cid.to_string(),
        style=city_style(sel, night, accent, card_w),
        on_click=emit(SelectCity(cid)),
        [
          @html.div(style=face_wrap_style(), [
            @demos.kit_canvas(pfx + "face" + cid.to_string(), paint_face(sec, raccent), style=face_style()),
          ]),
          @html.div(style=Style::new().flex_row().justify(@style.Justify::Center), [
            @html.span(c.name, style=city_name_style()),
          ]),
          @html.div(style=Style::new().flex_row().justify(@style.Justify::Center), [
            @html.span(time_sp(sec, m.set.h24, m.set.seconds), style=city_t_style()),
          ]),
          @html.div(style=Style::new().flex_row().justify(@style.Justify::Center), [
            @html.span(rel + " · " + sign + fmt_hours(diff.abs()) + "h · " + offset_text(c.offset), style=city_d_style()),
          ]),
        ],
      ),
    )
  }
  let main_kids : Array[@html.Html] = []
  if m.cities.is_empty() {
    main_kids.push(empty_box("No cities: add one from the header."))
  } else {
    main_kids.push(@html.div(style=clocks_style(), cards))
  }
  let header_kids : Array[@html.Html] = [
    @html.span("World Clock", style=hdr_title_style(w=86.0)),
    bl_dropdown(pfx + "add", "Add City…", 168.0, 22.0, "wc-add-" + n.to_string(), m, emit),
    @html.div(style=hdr_sep_style(), ""),
    @html.span("Home", style=row_text_style()),
    num_field_for(NSetHome, pfx + "home", 84.0, Style::new(), m, emit),
  ]
  let input_w = (side_w - 94.0).max(60.0)
  let side_kids : Array[@html.Html] = []
  let sel_city : City? = find_city(m.cities, m.city_sel)
  match sel_city {
    Some(c) => {
      let cid = c.id
      side_kids.push(
        panel_block(
          pfx + "p-city",
          "City",
          "wc-city-" + n.to_string(),
          true,
          side_w,
          [
            @html.div(style=side_row_style(), [
              @html.span("Name", style=side_label_style()),
              native_text_input(pfx + "name", c.name, "", input_w, fn(s) { CityNameEdit(cid, s) }, emit),
            ]),
            @html.div(style=side_row_style(), [
              @html.span("UTC offset", style=side_label_style()),
              num_field_for(NCityOffset(cid), pfx + "off", input_w, Style::new(), m, emit),
            ]),
            @html.div(style=side_row_style(), [
              bl_button(pfx + "remove", "Remove City", btn_text_w("Remove City"), RemoveCity(cid), m, emit),
            ]),
          ],
          m,
          emit,
        ),
      )
      side_kids.push(
        panel_block(
          pfx + "p-disp",
          "Display",
          "wc-disp-" + n.to_string(),
          true,
          side_w,
          [
            @html.div(style=side_row_style(), [
              bl_check(pfx + "h24", "", m.set.h24, true, 24.0, 20.0, ToggleH24, m, emit),
              @html.span("24-hour time", style=row_text_style()),
            ]),
            @html.div(style=side_row_style(), [
              bl_check(pfx + "secs", "", m.set.seconds, true, 24.0, 20.0, ToggleSeconds, m, emit),
              @html.span("Show seconds", style=row_text_style()),
            ]),
          ],
          m,
          emit,
        ),
      )
      side_kids.push(@html.div(style=hint_style(), "Offsets are fixed (standard time, no daylight saving). Drag a number to scrub it, double-click to type."))
    }
    None => side_kids.push(@html.div(style=hint_style(), "Select a city."))
  }
  (main_kids, header_kids, side_kids)
}

fn find_city(cities : Array[City], id : Int) -> City? {
  for c in cities {
    if c.id == id {
      return Some(c)
    }
  }
  None
}

fn find_alarm(alarms : Array[Alarm], id : Int) -> Alarm? {
  for a in alarms {
    if a.id == id {
      return Some(a)
    }
  }
  None
}

// ---------------------------------------------------------------------------
// Alarms

fn render_alarms(n : Int, _main_w : Double, side_w : Double, m : Model, emit : @cmd.Emit[Msg]) -> (Array[@html.Html], Array[@html.Html], Array[@html.Html]) {
  let pfx = "al" + n.to_string() + "-"
  let accent = accent_style(m)
  let list_kids : Array[@html.Html] = []
  let next_txt = match next_alarm(m, m.now_s) {
    Some((d, a)) => "Next: " + a.label + " in " + (d / 3600.0).to_int().to_string() + "h " + ((d / 60.0).to_int() % 60).to_string() + "m"
    None => "No alarm set"
  }
  list_kids.push(@html.div(style=next_style(), next_txt))
  for a in m.alarms {
    let aid = a.id
    let (time, ampm) = time_of_day((a.hour * 3600 + a.minute * 60).to_double(), m.set.h24, false)
    let sel = m.alarm_sel == aid
    list_kids.push(
      @html.div(
        id=pfx + "row" + aid.to_string(),
        style=alarm_style(sel, a.on),
        on_click=emit(SelectAlarm(aid)),
        [
          if sel { @html.div(style=alarm_bar_style(accent), "") } else { @html.nothing },
          @html.div(style=alarm_when_style(), [
            @html.span(time),
            if ampm.length() > 0 { @html.small(ampm, style=alarm_ampm_style()) } else { @html.nothing },
          ]),
          @html.div(style=alarm_what_style(), [
            @html.div(style=alarm_what_title_style(), a.label),
            @html.div(style=alarm_what_sub_style(), alarm_days_text(a)),
          ]),
          bl_check(pfx + "on" + aid.to_string(), "", a.on, true, 24.0, 20.0, ToggleAlarmOn(aid), m, emit),
        ],
      ),
    )
  }
  let header_kids : Array[@html.Html] = [
    @html.span("Alarms", style=hdr_title_style()),
    bl_button(pfx + "add", "Add Alarm", 96.0, AddAlarm, m, emit, h=22.0),
  ]
  let side_kids : Array[@html.Html] = []
  let input_w = (side_w - 94.0).max(60.0)
  match find_alarm(m.alarms, m.alarm_sel) {
    Some(a) => {
      let aid = a.id
      side_kids.push(
        panel_block(
          pfx + "p-al",
          "Alarm",
          "al-p-al-" + n.to_string(),
          true,
          side_w,
          [
            @html.div(style=side_row_style(), [
              @html.span("Label", style=side_label_style()),
              native_text_input(pfx + "label", a.label, "", input_w, fn(s) { AlarmLabelEdit(aid, s) }, emit),
            ]),
            @html.div(style=side_row_style(), [
              @html.span("Hour", style=side_label_style()),
              num_field_for(NAlarmHour(aid), pfx + "hour", input_w, Style::new(), m, emit),
            ]),
            @html.div(style=side_row_style(), [
              @html.span("Minute", style=side_label_style()),
              num_field_for(NAlarmMinute(aid), pfx + "minute", input_w, Style::new(), m, emit),
            ]),
          ],
          m,
          emit,
        ),
      )
      let day_kids : Array[@html.Html] = []
      let dnames = days()
      for k = 0; k < dnames.length(); k = k + 1 {
        day_kids.push(
          @html.div(style=check_label_style(), [
            bl_check(pfx + "day" + k.to_string(), "", a.days[k], true, 20.0, 18.0, ToggleAlarmDay(aid, k), m, emit),
            @html.span(dnames[k], style=Style::new().font_size(12.0)),
          ]),
        )
      }
      side_kids.push(
        panel_block(
          pfx + "p-rep",
          "Repeat",
          "al-p-rep-" + n.to_string(),
          true,
          side_w,
          [
            @html.div(style=days_style(), day_kids),
            @html.div(style=side_row_style(), [
              bl_button(pfx + "weekdays", "Weekdays", 80.0, AlarmWeekdays(aid), m, emit),
              bl_button(pfx + "everyday", "Every Day", 84.0, AlarmEveryday(aid), m, emit),
            ]),
          ],
          m,
          emit,
        ),
      )
      side_kids.push(
        panel_block(
          pfx + "p-del",
          "Delete",
          "al-p-del-" + n.to_string(),
          false,
          side_w,
          [
            @html.div(style=side_row_style(), [
              bl_button(pfx + "delete", "Delete Alarm", btn_text_w("Delete Alarm"), DeleteAlarm(aid), m, emit),
            ]),
          ],
          m,
          emit,
        ),
      )
    }
    None => side_kids.push(@html.div(style=hint_style(), "Select an alarm."))
  }
  let main_kids : Array[@html.Html] = [ @html.div(style=Style::new().width_dim(Dim::pct(100.0)), list_kids) ]
  (main_kids, header_kids, side_kids)
}

// ---------------------------------------------------------------------------
// Timers

fn render_timers(n : Int, main_w : Double, m : Model, emit : @cmd.Emit[Msg]) -> (Array[@html.Html], Array[@html.Html], Array[@html.Html]) {
  let pfx = "tm" + n.to_string() + "-"
  let accent = accent_style(m)
  let raccent = accent_rgba(m)
  let running = m.timers.filter(fn(x) { x.since is Some(_) }).length()
  let header_kids : Array[@html.Html] = [
    @html.span("Timers", style=hdr_title_style()),
    @html.span(running.to_string() + " running, " + m.timers.length().to_string() + " in all", style=row_text_style()),
    @html.div(style=hdr_sep_style(), ""),
    bl_button(pfx + "pauseall", "Pause All", 86.0, PauseAllTimers, m, emit, h=22.0),
    bl_button(pfx + "clear", "Clear Done", 88.0, ClearDoneTimers, m, emit, h=22.0),
  ]
  let form_kids : Array[@html.Html] = [
    @html.span("Duration (s)", style=row_text_style()),
    num_field_for(NFormSecs, pfx + "secs", 120.0, Style::new(), m, emit),
    @html.div(style=new_read_style(), clock_left(m.form_secs)),
    native_text_input(pfx + "label", m.form_label, "Label", 128.0, fn(s) { FormLabelEdit(s) }, emit),
    bl_button(pfx + "add", "Start Timer", 100.0, TimerAdd, m, emit),
  ]
  let ps = presets()
  for k = 0; k < ps.length(); k = k + 1 {
    let (name, secs) = ps[k]
    form_kids.push(bl_button(pfx + "p" + k.to_string(), name, btn_text_w(name), TimerPreset(secs), m, emit))
  }
  let main_kids : Array[@html.Html] = [ @html.div(style=new_style(), form_kids) ]
  if m.timers.is_empty() {
    main_kids.push(empty_box("No timers. Pick a duration (drag the field, or double-click it and type 2*60+30) and press Start Timer."))
  } else {
    let content_w = (main_w - 24.0).max(140.0)
    let card_w = grid_card_layout(content_w, 190.0, 10.0)
    let inner_w = (card_w - 20.0).max(120.0)
    let cards : Array[@html.Html] = []
    for x in m.timers {
      let tid = x.id
      let left = timer_left(x, m.now_s)
      let frac = 1.0 - left / x.total
      let running = x.since is Some(_)
      let sel = m.timer_sel == tid
      let ring_col = if x.done { @demos.rgb(0xe06060) } else { raccent }
      let go_lbl = if running { "Pause" } else if x.done { "Again" } else { "Start" }
      let bw = (inner_w - 8.0).max(90.0)
      let go_w = bw * 0.34
      let rs_w = bw * 0.30
      let rm_w = bw - go_w - rs_w
      cards.push(
        @html.div(
          id=pfx + "t" + tid.to_string(),
          style=timer_done_style(sel, x.done, accent, card_w),
          on_click=emit(TimerSelect(tid)),
          [
            @html.div(style=timer_dial_style(), [
              @demos.kit_canvas(pfx + "ring" + tid.to_string(), paint_ring(frac, ring_col), style=ring_canvas_style(140.0)),
              @html.div(style=timer_left_style(), if x.done { "Done" } else { clock_left(left) }),
              @html.div(style=timer_lbl_style(), x.label),
            ]),
            @html.div(style=timer_progress_style(inner_w), [
              bl_progress(pfx + "bar" + tid.to_string(), frac.clamp(min=0.0, max=1.0), "", inner_w, 18.0),
            ]),
            @html.div(style=timer_btns_style(), [
              bl_button(pfx + "go" + tid.to_string(), go_lbl, go_w, TimerToggle(tid), m, emit),
              bl_button(pfx + "reset" + tid.to_string(), "Reset", rs_w, TimerReset(tid), m, emit),
              bl_button(pfx + "x" + tid.to_string(), "Remove", rm_w, TimerRemove(tid), m, emit),
            ]),
          ],
        ),
      )
    }
    main_kids.push(@html.div(style=timers_style(), cards))
  }
  (main_kids, header_kids, [])
}

// ---------------------------------------------------------------------------
// Stopwatch

fn render_stopwatch(n : Int, main_w : Double, side_w : Double, m : Model, emit : @cmd.Emit[Msg]) -> (Array[@html.Html], Array[@html.Html], Array[@html.Html]) {
  let pfx = "sw" + n.to_string() + "-"
  let sw = m.sw
  let total = sw_run(sw, m.now_s)
  let running = sw.since is Some(_)
  let laps = lap_durations(sw.laps)
  let (best, worst) = lap_best_worst(sw.laps)
  let content_w = (main_w - 24.0).max(120.0)
  let info_w = if content_w >= 486.0 { content_w - 216.0 } else { content_w }
  let header_kids : Array[@html.Html] = [
    @html.span("Stopwatch", style=hdr_title_style()),
    @html.span(laps.length().to_string() + " laps", style=row_text_style()),
  ]
  let c0 = 52.0
  let c1 = ((info_w - c0) / 2.0).max(40.0)
  let c2 = (info_w - c0 - c1).max(40.0)
  let body_rows : Array[@html.Html] = []
  body_rows.push(
    @html.div(style=Style::new().flex_row().width_dim(Dim::pct(100.0)).border_box(), [
      @html.div(style=lap_cell_style(c0, true, true, None), "Lap"),
      @html.div(style=lap_cell_style(c1, true, false, None), "Time"),
      @html.div(style=lap_cell_style(c2, true, false, None), "Total"),
    ]),
  )
  if sw.since is Some(_) || sw.before > 0.0 {
    let last_end = if sw.laps.length() > 0 { sw.laps[sw.laps.length() - 1] } else { 0.0 }
    body_rows.push(
      @html.div(style=Style::new().flex_row().width_dim(Dim::pct(100.0)).border_box(), [
        @html.div(style=lap_cell_style(c0, false, true, Some(chex(0xcfcfcf))), (laps.length() + 1).to_string()),
        @html.div(style=lap_cell_style(c1, false, false, Some(chex(0xcfcfcf))), clock_up(total - last_end)),
        @html.div(style=lap_cell_style(c2, false, false, Some(chex(0xcfcfcf))), clock_up(total)),
      ]),
    )
  }
  let mut k = laps.length() - 1
  while k >= 0 {
    let fg : Color = if k == best { chex(0x7fd17f) } else if k == worst { chex(0xe88080) } else { chex(0xe6e6e6) }
    let fresh = k + 1 == laps.length()
    body_rows.push(
      @html.div(
        id=pfx + "lap" + k.to_string(),
        style=lap_fresh_style(Style::new().flex_row().width_dim(Dim::pct(100.0)).border_box(), fresh, laps.length()),
        [
          @html.div(style=lap_cell_style(c0, false, true, Some(fg)), (k + 1).to_string()),
          @html.div(style=lap_cell_style(c1, false, false, Some(fg)), clock_up(laps[k])),
          @html.div(style=lap_cell_style(c2, false, false, Some(fg)), clock_up(sw.laps[k])),
        ],
      ),
    )
    k = k - 1
  }
  let table_or_empty = if laps.is_empty() {
    empty_box("Laps appear here (L).")
  } else {
    @html.div(style=laps_style(), body_rows)
  }
  let info_col = @html.div(style=Style::new().width(info_w).shrink(0.0).flex_col().border_box(), [
    @html.div(style=sw_big_style(), clock_up(total)),
    @html.div(style=sw_ctl_style(), [
      bl_button(pfx + "go", if running { "Stop" } else { "Start" }, 64.0, SwToggle, m, emit),
      bl_button(pfx + "lap", "Lap", 58.0, SwLap, m, emit, enabled=running),
      bl_button(pfx + "reset", "Reset", 64.0, SwReset, m, emit),
    ]),
    table_or_empty,
  ])
  let main_kids : Array[@html.Html] = [
    @html.div(style=sw_style(), [
      @demos.kit_canvas(pfx + "dial", paint_sw_dial(sw.laps, total, accent_rgba(m)), style=sw_dial_style()),
      info_col,
    ]),
  ]
  let side_kids : Array[@html.Html] = [
    panel_block(
      pfx + "p-csv",
      "Laps as CSV",
      "sw-p-csv-" + n.to_string(),
      true,
      side_w,
      [
        native_csv_textarea(pfx + "csv", csv_text(sw), emit),
      ],
      m,
      emit,
    ),
    @html.div(style=hint_style(), "Space starts and stops, L laps, R resets."),
  ]
  (main_kids, header_kids, side_kids)
}

// ---------------------------------------------------------------------------
// Pomodoro

fn render_pomodoro(aid : Int, n : Int, _main_w : Double, side_w : Double, m : Model, emit : @cmd.Emit[Msg]) -> (Array[@html.Html], Array[@html.Html], Array[@html.Html]) {
  let pfx = "po" + n.to_string() + "-"
  let p = m.pomo
  let len = pomo_length(p)
  let left = (len - pomo_run(p, m.now_s)).max(0.0)
  let color = match p.phase {
    Work => accent_rgba(m)
    Short => @demos.rgb(0x4fae6a)
    Long => @demos.rgb(0x9a6ad0)
  }
  let cyc = p.cycles.max(1)
  let focused = m.focus_area == aid
  let running = p.since is Some(_)
  let header_kids : Array[@html.Html] = [
    @html.span("Pomodoro", style=hdr_title_style()),
    @html.span(phase_name(p.phase) + " · cycle " + (p.done_cycles % cyc + 1).to_string() + " of " + cyc.to_string(), style=row_text_style()),
  ]
  let dots : Array[@html.Html] = []
  for k = 0; k < p.cycles; k = k + 1 {
    let on = k < p.done_cycles % cyc || (p.done_cycles > 0 && p.done_cycles % cyc == 0 && p.phase == Long)
    dots.push(@html.div(style=dot_style(on, accent_style(m)), ""))
  }
  let goal_frac = if p.goal > 0.0 { (p.focused / 60.0 / p.goal).clamp(min=0.0, max=1.0) } else { 0.0 }
  let main_kids : Array[@html.Html] = [
    @html.div(style=pomo_dial_style(), [
      @demos.kit_canvas(pfx + "ring", paint_ring(1.0 - left / len, color), style=ring_canvas_style(170.0)),
      @html.div(style=pomo_phase_style(), phase_name(p.phase)),
      @html.div(style=pomo_left_style(), clock_left(left)),
    ]),
    @html.div(style=dots_style(), dots),
    @html.div(style=pomo_ctl_style(), [
      bl_button(pfx + "go", if running { "Pause" } else { "Start" }, 58.0, PomoToggle, m, emit),
      bl_button(pfx + "skip", "Skip", 50.0, PomoSkip, m, emit),
      bl_button(pfx + "reset", "Reset", 54.0, PomoReset, m, emit),
      bl_button(pfx + "focus", if focused { "Leave Focus" } else { "Focus" }, if focused { 108.0 } else { 60.0 }, ToggleFocus(aid), m, emit),
    ]),
    @html.div(style=pomo_stats_style(), [
      @html.div("Focused today: " + @demos.round_int(p.focused / 60.0).to_string() + " of " + @demos.fmt_fixed(p.goal, 0) + " min"),
      bl_progress(pfx + "goal", goal_frac, "", 260.0, 18.0),
    ]),
  ]
  let slider_w = (side_w - 94.0).max(60.0)
  let side_kids : Array[@html.Html] = [
    panel_block(
      pfx + "p-len",
      "Lengths (min)",
      "po-p-len-" + n.to_string(),
      true,
      side_w,
      [
        @html.div(style=side_row_style(), [
          @html.span("Focus", style=side_label_style()),
          slider_for(NPomoWork, pfx + "work", slider_w, m, emit),
        ]),
        @html.div(style=side_row_style(), [
          @html.span("Short", style=side_label_style()),
          slider_for(NPomoShort, pfx + "short", slider_w, m, emit),
        ]),
        @html.div(style=side_row_style(), [
          @html.span("Long", style=side_label_style()),
          slider_for(NPomoLong, pfx + "long", slider_w, m, emit),
        ]),
      ],
      m,
      emit,
    ),
    panel_block(
      pfx + "p-cyc",
      "Cycle",
      "po-p-cyc-" + n.to_string(),
      true,
      side_w,
      [
        @html.div(style=side_row_style(), [
          @html.span("Long after", style=side_label_style()),
          slider_for(NPomoCycles, pfx + "cycles", slider_w, m, emit),
        ]),
        @html.div(style=side_row_style(), [
          bl_check(pfx + "auto", "", p.auto, true, 22.0, 20.0, PomoAutoToggle, m, emit),
          @html.div(style=Style::new().font_size(11.0).white_space(@style.WhiteSpace::Normal).grow(1.0).shrink(1.0).min_width(0.0), "Start the next phase by itself"),
        ]),
        @html.div(style=side_row_style(), [
          @html.span("Daily goal", style=side_label_style()),
          num_field_for(NPomoGoalMin, pfx + "goalmin", slider_w, Style::new(), m, emit),
        ]),
      ],
      m,
      emit,
    ),
  ]
  (main_kids, header_kids, side_kids)
}

// ---------------------------------------------------------------------------
// Settings

fn render_settings(n : Int, main_w : Double, m : Model, emit : @cmd.Emit[Msg]) -> (Array[@html.Html], Array[@html.Html], Array[@html.Html]) {
  let pfx = "se" + n.to_string() + "-"
  let s = m.set
  let snd_names = sounds()
  let cur_sound = snd_names[s.sound.clamp(min=0, max=3)]
  let fs_sound = @html.fieldset(style=fieldset_style(), [
    @html.legend("Sound", style=legend_style()),
    @html.div(style=set_row_style(), [
      @html.span("Chime", style=set_label_style()),
      bl_dropdown(pfx + "sound", cur_sound, 140.0, 22.0, "se-sound-" + n.to_string(), m, emit),
      bl_button(pfx + "test", "Test", 64.0, TestSound, m, emit, h=22.0),
    ]),
    @html.div(style=set_row_style(), [
      @html.span("Volume", style=set_label_style()),
      slider_for(NVolume, pfx + "vol", 220.0, m, emit),
    ]),
  ])
  let fs_time = @html.fieldset(style=fieldset_style(), [
    @html.legend("Time", style=legend_style()),
    @html.div(style=set_row_style(), [
      bl_check(pfx + "h24", "", s.h24, true, 24.0, 20.0, ToggleH24, m, emit),
      @html.span("24-hour time", style=row_text_style()),
    ]),
    @html.div(style=set_row_style(), [
      bl_check(pfx + "secs", "", s.seconds, true, 24.0, 20.0, ToggleSeconds, m, emit),
      @html.span("Show seconds", style=row_text_style()),
    ]),
    @html.div(style=set_row_style(), [
      @html.span("Home zone (h)", style=set_label_style()),
      num_field_for(NSetHome, pfx + "home", 110.0, Style::new(), m, emit),
    ]),
  ])
  let fs_look = @html.fieldset(style=fieldset_style(), [
    @html.legend("Look", style=legend_style()),
    @html.div(style=set_row_style(), [
      @html.span("Accent", style=set_label_style()),
      bl_swatch(pfx + "accent", s.accent, 38.0, 22.0, TogglePopup("swatch-" + n.to_string()), m, emit),
      @html.span(s.accent, style=Style::new().font_size(12.0).color(chex(0xa8a8a8)).margin(Edge::trbl(0.0, 8.0, 0.0, 8.0))),
    ]),
    @html.div(id=pfx + "preview", style=swatch_preview_style(accent_style(m)), ""),
    @html.div(style=set_row_style(), [
      @html.span("Presets", style=set_label_style()),
      bl_button(pfx + "blue", "Blender Blue", 104.0, SetAccent(DEFAULT_ACCENT), m, emit, h=22.0),
      bl_button(pfx + "orange", "Orange", 72.0, SetAccent("#e87d0d"), m, emit, h=22.0),
      bl_button(pfx + "green", "Green", 68.0, SetAccent("#4fae6a"), m, emit, h=22.0),
    ]),
  ])
  let main_kids : Array[@html.Html] = [ @html.div(style=set_style(), [fs_sound, fs_time, fs_look]) ]
  let header_kids : Array[@html.Html] = [ @html.span("Settings", style=hdr_title_style()) ]
  ignore(main_w)
  (main_kids, header_kids, [])
}
