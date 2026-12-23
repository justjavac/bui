// Screen split tree -> absolute positioned area & region rectangles, headers,
// draggable dividers, popups, Blender top bar and bottom status bar.

fn render_editor_parts(
  ed : String,
  aid : Int,
  n : Int,
  main_w : Double,
  side_w : Double,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> (Array[@html.Html], Array[@html.Html], Array[@html.Html]) {
  match ed {
    "World Clock" => render_world_clock(n, main_w, side_w, m, emit)
    "Alarms" => render_alarms(n, main_w, side_w, m, emit)
    "Stopwatch" => render_stopwatch(n, main_w, side_w, m, emit)
    "Pomodoro" => render_pomodoro(aid, n, main_w, side_w, m, emit)
    "Settings" => render_settings(n, main_w, m, emit)
    _ => render_timers(n, main_w, m, emit)
  }
}

fn wc_add_popup_items(n : Int) -> Array[PopupItem] {
  let out : Array[PopupItem] = []
  let ps = places()
  for k = 0; k < ps.length(); k = k + 1 {
    let (name, off) = ps[k]
    out.push(pop_row("wc" + n.to_string() + "-add-opt-" + k.to_string(), name, offset_text(off), false, AddCityIdx(k)))
  }
  out
}

fn se_sound_popup_items(n : Int, m : Model) -> Array[PopupItem] {
  let out : Array[PopupItem] = []
  let names = sounds()
  for k = 0; k < names.length(); k = k + 1 {
    out.push(pop_row("se" + n.to_string() + "-sound-opt-" + k.to_string(), names[k], "", m.set.sound == k, SoundSelect(k)))
  }
  out
}

fn area_popup_view(
  aid : Int,
  n : Int,
  ed : String,
  ar : Rect,
  rr : RegionRects,
  in_focus : Bool,
  m : Model,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  if in_focus || m.open_popup.length() == 0 {
    return @html.nothing
  }
  let key = m.open_popup
  if key == area_popup_key(aid) && rr.show_header {
    let ax = (ar.w - 6.0 - 206.0).max(4.0)
    return menu_popup(key, ax, HDR_H, 206.0, area_menu_items(aid, m, emit), m, emit)
  }
  if key == "wc-add-" + n.to_string() && ed == "World Clock" && rr.show_header {
    let lx = rr.header.x - ar.x + 102.0
    let ly = rr.header.y - ar.y + HDR_H
    return menu_popup(key, lx, ly, 212.0, wc_add_popup_items(n), m, emit)
  }
  if key == "se-sound-" + n.to_string() && ed == "Settings" {
    let mx = rr.main.x - ar.x
    let my = rr.main.y - ar.y
    return menu_popup(key, mx + 143.0, my + 73.0, 140.0, se_sound_popup_items(n, m), m, emit)
  }
  if key == "swatch-" + n.to_string() && ed == "Settings" {
    let mx = rr.main.x - ar.x
    let my = rr.main.y - ar.y
    return swatch_picker_popup(n, mx + 143.0, my + 379.0, m, emit)
  }
  @html.nothing
}

fn editor_slot(ed : String) -> Int {
  match ed {
    "Timers" => 0
    "Stopwatch" => 1
    "Pomodoro" => 2
    "World Clock" => 3
    "Alarms" => 4
    "Settings" => 5
    _ => 0
  }
}

// Slot array whose `@html.nothing` entries keep `path` indices stable without
// producing layout nodes, so transitions never mix different components.
fn slot_pick(slots : Int, active : Int, item : @html.Html) -> Array[@html.Html] {
  let out : Array[@html.Html] = []
  for k = 0; k < slots; k = k + 1 {
    if k == active {
      out.push(item)
    } else {
      out.push(@html.nothing)
    }
  }
  out
}

fn area_view(aid : Int, ar : Rect, n : Int, m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let ed = area_editor(m.areas, aid)
  let shid = area_sidebar_hidden(m.areas, aid)
  let in_focus = m.focus_area == aid
  let rr = region_rects(ar, ed, shid, in_focus)
  let (main_kids, header_kids, side_kids) = render_editor_parts(ed, aid, n, rr.main.w, rr.sidebar.w, m, emit)
  let eslot = editor_slot(ed)

  let main_inner = main_shell(rr.main.w, in_focus, ed == "Pomodoro", main_kids)
  let main_kids_slots = slot_pick(6, eslot, main_inner)
  let main_body = @html.div(
    style=Style::new().relative().width(rr.main.w).height(rr.main.h),
    main_kids_slots,
  )
  let main_wrapper = if rr.main.w <= 0.0 || rr.main.h <= 0.0 {
    @html.nothing
  } else {
    @html.div(
      style=Style::new().absolute().left(rr.main.x - ar.x).top(rr.main.y - ar.y).width(rr.main.w).height(rr.main.h).z_index(0),
      [main_body],
    )
  }
  let side_inner = side_shell(rr.sidebar.w, side_kids)
  let side_wrapper = if rr.show_sidebar && rr.sidebar.w > 0.0 {
    @html.div(
      style=Style::new().absolute().left(rr.sidebar.x - ar.x).top(rr.sidebar.y - ar.y).width(rr.sidebar.w).height(rr.sidebar.h).z_index(1).bg(chex(0x2b2b2b)),
      slot_pick(6, eslot, side_inner),
    )
  } else {
    @html.nothing
  }
  let hitems = header_kids.copy()
  hitems.push(@html.div(style=spacer_style(), ""))
  hitems.push(bl_dropdown("am-" + aid.to_string(), "", 24.0, 22.0, area_popup_key(aid), m, emit))
  let hdr_inner = @html.div(style=hdr_style().width(rr.header.w), hitems)
  let header_wrapper = if rr.show_header && rr.header.w > 0.0 {
    @html.div(
      style=Style::new().absolute().left(rr.header.x - ar.x).top(rr.header.y - ar.y).width(rr.header.w).height(rr.header.h).z_index(2),
      slot_pick(6, eslot, hdr_inner),
    )
  } else {
    @html.nothing
  }
  @html.div(
    style=Style::new().absolute().left(ar.x).top(ar.y).width(ar.w).height(ar.h).overflow(@style.Overflow::Hidden).bg(chex(0x161616)),
    attrs=@html.Attrs::build()
      .on_mouseenter(fn(_ev) { emit(HoverArea(aid)) })
      .on_mouseleave(fn(_ev) { emit(LeaveArea(aid)) })
      .on_mouse("mousedown", @cmd.Emit(fn(_mev) { emit(SelectArea(aid)) })),
    [main_wrapper, side_wrapper, header_wrapper, area_popup_view(aid, n, ed, ar, rr, in_focus, m, emit)],
  )
}

fn divider_view(d : DivDrag, m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let id = if d.path.length() == 0 { "div-root" } else { "div-" + d.path }
  let hovering = m.hover_w == id
  let dragging = match m.drag_div {
    Some(cur) => cur.path == d.path
    None => false
  }
  let show_bar = hovering || dragging
  let (x, y, w, h) = if d.vertical {
    (d.line_pos - 3.0, d.rect.y, 8.0, d.rect.h)
  } else {
    (d.rect.x, d.line_pos - 3.0, d.rect.w, 8.0)
  }
  let inner_bar = if !show_bar {
    @html.nothing
  } else if d.vertical {
    @html.div(
      style=Style::new().absolute().left(2.0).top(0.0).width(2.0).height_dim(Dim::pct(100.0)).bg(accent_style(m)).pointer_events(false),
      "",
    )
  } else {
    @html.div(
      style=Style::new().absolute().left(0.0).top(2.0).width_dim(Dim::pct(100.0)).height(2.0).bg(accent_style(m)).pointer_events(false),
      "",
    )
  }
  let st = Style::new().absolute().left(x).top(y).width(w).height(h).z_index(50)
  let attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(_mev) { emit(DividerDown(d.path)) }))
    .on_mouse("mousemove", @cmd.Emit(fn(mev) { emit(DividerMove(mev.client_pos().x, mev.client_pos().y)) }))
    .on_mouse("mouseup", @cmd.Emit(fn(_mev) { emit(DividerUp) }))
    .on_mouseenter(fn(_ev) { emit(HoverW(id)) })
    .on_mouseleave(fn(_ev) { emit(LeaveW(id)) })
    .stop_propagation()
  @html.div(id=id, style=st, attrs=attrs, [inner_bar])
}

fn screen_view(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let vis = visible_area_rects(m)
  let ordinals : Array[Int] = []
  for i = 0; i < vis.length(); i = i + 1 {
    let ed = area_editor(m.areas, vis[i].0)
    let mut cnt = 0
    for j = 0; j < i; j = j + 1 {
      if area_editor(m.areas, vis[j].0) == ed {
        cnt = cnt + 1
      }
    }
    ordinals.push(cnt)
  }
  let all_ids = leaf_ids(m.tree)
  let mut max_aid = 0
  for id in all_ids {
    if id > max_aid {
      max_aid = id
    }
  }
  let area_slots : Array[@html.Html] = []
  for k = 0; k <= max_aid; k = k + 1 {
    let mut found = -1
    for i = 0; i < vis.length(); i = i + 1 {
      if vis[i].0 == k {
        found = i
      }
    }
    if found >= 0 {
      area_slots.push(area_view(vis[found].0, vis[found].1, ordinals[found], m, emit))
    } else {
      area_slots.push(@html.nothing)
    }
  }
  if m.focus_area == 0 && m.max_area == 0 {
    for d in dividers_of(m.tree, screen_rect(), "") {
      area_slots.push(divider_view(d, m, emit))
    }
  }
  let ws_inner = @html.div(
    style=Style::new().relative().width(SCREEN_W).height(SCREEN_H),
    area_slots,
  )
  @html.div(style=screen_style(), slot_pick(4, m.ws, ws_inner))
}

fn top_view(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let kids : Array[@html.Html] = [ @html.span("BUI Timer", style=brand_style()) ]
  let names = workspace_names()
  for k = 0; k < names.length(); k = k + 1 {
    kids.push(
      @html.div(
        id="ws" + k.to_string(),
        style=tab_style(k == m.ws),
        on_click=emit(SwitchWs(k)),
        names[k],
      ),
    )
  }
  kids.push(@html.div(style=spacer_style(), ""))
  match m.ringing {
    Some(r) => {
      match find_alarm(m.alarms, r.id) {
        Some(a) => {
          let (t, ap) = time_of_day((a.hour * 3600 + a.minute * 60).to_double(), m.set.h24, false)
          let label_t = if ap.length() > 0 { t + " " + ap } else { t }
          kids.push(
            @html.div(
              id="ring",
              style=ring_style(),
              [
                @html.b(label_t, style=ring_b_style()),
                @html.span(a.label, style=Style::new().white_space(@style.WhiteSpace::NoWrap)),
                bl_button("snooze", "Snooze 9 min", 110.0, SnoozeAlarm(r.id), m, emit, h=22.0),
                bl_button("dismiss", "Dismiss", 70.0, DismissRinging, m, emit, h=22.0),
              ],
            ),
          )
        }
        None => ()
      }
    }
    None => ()
  }
  let (sec, _) = local_time(m.base, m.now_s, m.set.home)
  kids.push(
    @html.span(
      time_sp(sec, m.set.h24, m.set.seconds),
      style=Style::new().color(chex(0xe6e6e6)).margin(Edge::trbl(0.0, 0.0, 0.0, 10.0)).white_space(@style.WhiteSpace::NoWrap).shrink(0.0),
    ),
  )
  @html.div(style=top_style(), kids)
}

fn soonest_running_timer(m : Model) -> Timer? {
  let mut best : Timer? = None
  for x in m.timers {
    if x.since is Some(_) {
      let better = match best {
        Some(b) => timer_left(x, m.now_s) < timer_left(b, m.now_s)
        None => true
      }
      if better {
        best = Some(x)
      }
    }
  }
  best
}

fn status_view(m : Model, _emit : @cmd.Emit[Msg]) -> @html.Html {
  let hints : Array[@html.Html] = []
  let pairs = [
    ("Space", "stopwatch"), ("L", "lap"), ("P", "pomodoro"),
    ("T", "timer"), ("N", "sidebar"), ("Ctrl+Space", "maximize"),
  ]
  for pair in pairs {
    hints.push(@html.kbd(pair.0, style=kbd_style()))
    hints.push(@html.span(pair.1 + "  ", style=Style::new().color(chex(0x9a9a9a)).white_space(@style.WhiteSpace::NoWrap)))
  }
  let running = m.timers.filter(fn(x) { x.since is Some(_) }).length()
  let next = match next_alarm(m, m.now_s) {
    Some((d, a)) => a.label + " in " + (d / 3600.0).to_int().to_string() + "h " + ((d / 60.0).to_int() % 60).to_string() + "m"
    None => "none"
  }
  let info = if m.last_notice.length() > 0 {
    m.last_notice
  } else {
    match soonest_running_timer(m) {
      Some(x) => x.label + ": " + clock_left(timer_left(x, m.now_s)) + " left"
      None => if m.last_done.length() > 0 { m.last_done } else { "BUI Timer" }
    }
  }
  @html.div(style=status_style(), [
    @html.div(style=Style::new().flex_row().align(@style.Align::Center).gap(4.0).shrink(0.0), hints),
    @html.div(style=spacer_style(), ""),
    @html.span(info, style=Style::new().color(chex(0xcfcfcf)).font_size(11.0).max_width(280.0).white_space(@style.WhiteSpace::NoWrap).text_overflow(@style.TextOverflow::Ellipsis).shrink(0.0)),
    @html.div(style=Style::new().flex_row().align(@style.Align::Center).gap(4.0).shrink(0.0), [
      @html.span("Timers"),
      @html.b(running.to_string(), style=status_b_style()),
    ]),
    @html.div(style=Style::new().flex_row().align(@style.Align::Center).gap(4.0).shrink(0.0), [
      @html.span("Next alarm"),
      @html.b(next, style=status_b_style()),
    ]),
  ])
}

fn view(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  @html.div(
    id="root",
    style=root_style(WIN_W, WIN_H),
    attrs=@html.Attrs::build()
      .on_click(fn(_ev) { emit(ClosePopups) })
      .on_mouse("mouseup", @cmd.Emit(fn(_mev) { emit(MouseReleased) })),
    [top_view(m, emit), screen_view(m, emit), status_view(m, emit)],
  )
}
