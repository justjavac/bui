// Blender Screen recursive Split renderer: per-area regions placed with exact
// area.c rect algorithm and bui_region_style; draggable dividers; area menu popup.

fn area_abs_style(r : Rect4) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(r.0)
    .top(r.1)
    .width(r.2)
    .height(r.3)
    .overflow(@style.Overflow::Hidden)
}

fn area_editor_main_view(m : Model, area_id : Int, ed : String, emit : @cmd.Emit[Msg], mw : Double, mh : Double) -> @html.Html {
  match ed {
    "Calendar" =>
      match m.ui.view {
        Week | Day => time_grid_view(m, grid_days_for(m, area_id), tag_for_area(m, area_id, "Calendar"), emit)
        Month => month_view(m, area_id, emit)
        Agenda => agenda_view(m, area_id, mw, mh, emit)
      }
    "Day" => time_grid_view(m, [m.ui.day], tag_for_area(m, area_id, "Day"), emit)
    _ => agenda_view(m, area_id, mw, mh, emit)
  }
}

fn render_area(area_id : Int, m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  match current_area_rect(m, area_id) {
    None => @html.nothing
    Some(ar) => {
      let (_, _, aw, ah) = ar
      let st = find_area_state(m.areas, area_id)
      let regs = area_regions(st.editor, st.side_open, aw, ah)
      let kids : Array[@html.Html] = []

      // <bui-main> first (regions come after so headers/footers cover overhangs).
      let ml = regs.main
      let main_st = area_abs_style(ml).bg(sc(0x262626))
      kids.push(
        @html.div(style=main_st, [
          area_editor_main_view(m, area_id, st.editor, emit, ml.2, ml.3),
        ]),
      )

      // Header region
      match regs.header {
        Some(hr) => {
          let hs = { ..bui_region_style("header"), position: Some(@style.Position::Absolute), left: Some(@style.Dim::px(hr.0)), top: Some(@style.Dim::px(hr.1)), width: Some(@style.Dim::px(hr.2)), height: Some(@style.Dim::px(hr.3)) }
          let content = if st.editor == "Calendar" {
            main_header_view(area_id, m, emit, hr.2)
          } else {
            day_header_view(area_id, m, emit, hr.2)
          }
          kids.push(@html.div(style=hs, [content]))
        }
        None => ()
      }
      // Footer region
      match regs.footer {
        Some(fr) => {
          let fs = { ..bui_region_style("footer"), position: Some(@style.Position::Absolute), left: Some(@style.Dim::px(fr.0)), top: Some(@style.Dim::px(fr.1)), width: Some(@style.Dim::px(fr.2)), height: Some(@style.Dim::px(fr.3)) }
          kids.push(@html.div(style=fs, [footer_view(m, emit, fr.2)]))
        }
        None => ()
      }
      // Toolbar region
      match regs.toolbar {
        Some(tr) => {
          let ts = { ..bui_region_style("toolbar"), position: Some(@style.Position::Absolute), left: Some(@style.Dim::px(tr.0)), top: Some(@style.Dim::px(tr.1)), width: Some(@style.Dim::px(tr.2)), height: Some(@style.Dim::px(tr.3)) }
          kids.push(@html.div(style=ts, [tools_view(m, area_id, emit, tr.2, tr.3)]))
        }
        None => ()
      }
      // Sidebar region (N)
      match regs.sidebar {
        Some(sr) => {
          let ss = { ..bui_region_style("sidebar"), position: Some(@style.Position::Absolute), left: Some(@style.Dim::px(sr.0)), top: Some(@style.Dim::px(sr.1)), width: Some(@style.Dim::px(sr.2)), height: Some(@style.Dim::px(sr.3)) }
          kids.push(@html.div(style=ss, [editor_view(m, area_id, emit, sr.2, sr.3)]))
        }
        None => ()
      }

      @html.div(style=area_abs_style(ar).bg(sc(0x161616)), kids)
    }
  }
}

fn area_menu_items(area_id : Int, m : Model) -> Array[(String, String, Msg, Bool)] {
  let cur_ed = find_area_state(m.areas, area_id).editor
  let side_open = find_area_state(m.areas, area_id).side_open
  [
    ("Editor: Calendar", "", AreaEditorPick(area_id, "Calendar"), cur_ed == "Calendar"),
    ("Editor: Day", "", AreaEditorPick(area_id, "Day"), cur_ed == "Day"),
    ("Editor: Agenda", "", AreaEditorPick(area_id, "Agenda"), cur_ed == "Agenda"),
    ("Split Vertical", "Ctrl+Shift+V", AreaMenuAct("split-v", area_id), false),
    ("Split Horizontal", "Ctrl+Shift+H", AreaMenuAct("split-h", area_id), false),
    ("Join Area", "Ctrl+J", AreaMenuAct("join", area_id), false),
    ("Swap Areas", "Ctrl+Shift+S", AreaMenuAct("swap", area_id), false),
    ("Toggle Maximize", "Ctrl+Space", AreaMenuAct("max", area_id), m.maximized == Some(area_id)),
    ("Sidebar " + (if side_open { "on" } else { "off" }), "N", AreaMenuAct("side", area_id), false),
    ("Undo", "Ctrl+Z", AreaMenuAct("undo", area_id), false),
    ("Redo", "Ctrl+Y", AreaMenuAct("redo", area_id), false),
  ]
}

fn area_menu_popup_rect(m : Model, area_id : Int) -> Rect4 {
  let ar = current_area_rect(m, area_id).unwrap_or((0.0, 0.0, m.win_w, m.win_h))
  let pw = 248.0
  let ph = area_menu_items(area_id, m).length().to_double() * 24.0 + 12.0
  let px = (ar.0 + ar.2 - pw - 8.0).clamp(min=4.0, max=(m.win_w - pw - 4.0).max(4.0))
  let py = (ar.1 + HEADER_H + 2.0).clamp(min=4.0, max=(m.win_h - ph - 4.0).max(4.0))
  (px, py, pw, ph)
}

fn area_menu_popup_view(m : Model, area_id : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let (px, py, pw, ph) = area_menu_popup_rect(m, area_id)
  let items = area_menu_items(area_id, m)
  let bg = wd_canvas(
    "amenu-bg-" + area_id.to_string(),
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
  let kids : Array[@html.Html] = [bg]
  for i = 0; i < items.length(); i = i + 1 {
    let (label, hint, msg, sel) = items[i]
    let rid = "amitem-" + area_id.to_string() + "-" + i.to_string()
    let st = (if sel { @kit.WS_SELECTED } else { 0 }) | (if m.hover_w == rid { @kit.WS_HOVER } else { 0 })
    let rattrs = hover_attrs(
      rid,
      @html.Attrs::build()
        .stop_propagation()
        .on_mouse("mouseup", @cmd.Emit(fn(_me : @common.Mouse) { emit(msg) })),
      emit,
    )
    kids.push(
      wd_canvas(
        rid,
        @style.Style::new()
          .absolute()
          .left(5.0)
          .top(6.0 + i.to_double() * 24.0)
          .width(pw - 10.0)
          .height(24.0),
        rattrs,
        fn(x, y, cw, ch) {
          [
            @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, cw, ch))
              .with_text(label)
              .with_text2(hint)
              .with_state(st),
          ]
        },
      ),
    )
  }
  let wrap_st = @style.Style::new()
    .absolute()
    .left(px)
    .top(py)
    .width(pw)
    .height(ph)
    .z_index(95)
  @html.div(style=wrap_st, attrs=@html.Attrs::build().stop_propagation(), kids)
}

fn view(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let root_attrs = @html.Attrs::build()
    .tabindex(0)
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(me : @common.Mouse) {
        let p = me.client_pos()
        emit(RootMouseDown(p.x, p.y))
      }),
    )
    .on_mouse(
      "mouseup",
      @cmd.Emit(fn(me : @common.Mouse) {
        let p = me.client_pos()
        emit(PointerUp(p.x, p.y))
      }),
    )
  let kids : Array[@html.Html] = []
  // Areas in stable `m.areas` slots (fixed indices, @html.nothing when maximized away).
  for a in m.areas {
    kids.push(render_area(a.id, m, emit))
  }
  // Draggable split divider handles after areas so they win hit tests on the seam.
  let dvs = dividers_of(m.split, m.win_w, m.win_h, m.maximized)
  for d in dvs {
    let r = d.rect
    let active = match m.split_drag {
      Some(sd) => sd.sid == d.sid
      None => false
    }
    let st = @style.Style::new()
      .absolute()
      .left(r.0)
      .top(r.1)
      .width(r.2)
      .height(r.3)
      .bg(if active { @style.Color::rgba(140, 180, 255, 0.35) } else { @style.Color::rgba(0, 0, 0, 0.0) })
      .z_index(20)
    let attrs = @html.Attrs::build()
      .tabindex(0)
      .set_bool("pointer_capture", true)
      .on_mouse("mousedown", @cmd.Emit(fn(_me : @common.Mouse) { emit(SplitDividerDown(d.sid)) }))
    kids.push(@html.div(id="sdiv-" + d.sid.to_string(), style=st, attrs=attrs, [@html.nothing]))
  }
  // Fixed popup slots.
  match m.area_menu {
    Some(aid) => {
      if area_rect_of(m.split, aid, (0.0, 0.0, m.win_w, m.win_h)) is Some(_) {
        kids.push(area_menu_popup_view(m, aid, emit))
      } else {
        kids.push(@html.nothing)
      }
    }
    None => kids.push(@html.nothing)
  }
  if m.dd_open.length() > 0 {
    let (dk, daid) = dd_parse(m.dd_open)
    if current_area_rect(m, daid) is Some(_) {
      kids.push(dd_popup_view(m, dk, daid, emit))
    } else {
      kids.push(@html.nothing)
    }
  } else {
    kids.push(@html.nothing)
  }
  match m.color_pick_cal {
    Some(ci) => {
      if ci >= 0 && ci < m.data.cals.length() {
        kids.push(color_picker_view(m, ci, emit))
      } else {
        kids.push(@html.nothing)
      }
    }
    None => kids.push(@html.nothing)
  }
  @html.div(id="root", style=scr_style(m.win_w, m.win_h), attrs=root_attrs, kids)
}

fn dd_key(kind : String, area_id : Int) -> String {
  kind + "@" + area_id.to_string()
}

fn dd_parse(key : String) -> (String, Int) {
  let mut at = -1
  let cs = key.to_array()
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == '@' {
      at = i
      break
    }
  }
  if at < 0 {
    (key, 1)
  } else {
    let kind = key[:at].to_owned()
    let aid = parse_int_str(key[at + 1:].to_owned()).unwrap_or(1)
    (kind, aid)
  }
}

fn dd_popup_rect(m : Model, kind : String, area_id : Int) -> Rect4 {
  let ar = current_area_rect(m, area_id).unwrap_or((0.0, 0.0, m.win_w, m.win_h))
  let st = find_area_state(m.areas, area_id)
  let regs = area_regions(st.editor, st.side_open, ar.2, ar.3)
  if kind == "tz" {
    let hr = regs.header.unwrap_or((0.0, 0.0, ar.2, HEADER_H))
    let right_edge = ar.0 + hr.0 + hr.2 - 154.0
    let pw = 216.0
    let ph = ZONE_COUNT.to_double() * 24.0 + 12.0
    let px = (right_edge - pw).clamp(min=4.0, max=(m.win_w - pw - 4.0).max(4.0))
    let py = (ar.1 + hr.1 + hr.3 + 1.0).clamp(min=4.0, max=(m.win_h - ph - 4.0).max(4.0))
    (px, py, pw, ph)
  } else {
    let sr = regs.sidebar.unwrap_or((ar.2 - SIDEBAR_W, HEADER_H, SIDEBAR_W, ar.3 - HEADER_H))
    let sx = ar.0 + sr.0
    let sy = ar.1 + sr.1
    let pw = 168.0
    let ph = m.data.cals.length().to_double() * 24.0 + 12.0
    let px = (sx + sr.2 - 8.0 - pw).clamp(min=4.0, max=(m.win_w - pw - 4.0).max(4.0))
    let py = (sy + 110.0).clamp(min=4.0, max=(m.win_h - ph - 4.0).max(4.0))
    (px, py, pw, ph)
  }
}

fn dd_popup_view(m : Model, kind : String, area_id : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let (px, py, pw, ph) = dd_popup_rect(m, kind, area_id)
  let bg_id = "ddbg-" + area_id.to_string()
  let bg = wd_canvas(
    bg_id,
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
  let kids : Array[@html.Html] = [bg]
  let cur_tz = m.ui.tz
  let cur_cal = match selected_event(m) {
    Some(e) => e.cal
    None => -1
  }
  if kind == "tz" {
    for i = 0; i < ZONE_COUNT; i = i + 1 {
      let oid = "tzopt" + i.to_string()
      let st = (if cur_tz == i { @kit.WS_SELECTED } else { 0 }) | (if m.hover_w == oid { @kit.WS_HOVER } else { 0 })
      let attrs = hover_attrs(
        oid,
        @html.Attrs::build()
          .stop_propagation()
          .on_mouse("mouseup", @cmd.Emit(fn(_me : @common.Mouse) { emit(TzSelect(i.to_string())) })),
        emit,
      )
      kids.push(
        wd_canvas(
          oid,
          @style.Style::new()
            .absolute()
            .left(5.0)
            .top(6.0 + i.to_double() * 24.0)
            .width(pw - 10.0)
            .height(24.0),
          attrs,
          fn(x, y, cw, ch) {
            [
              @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, cw, ch))
                .with_text(zone_name(i))
                .with_state(st),
            ]
          },
        ),
      )
    }
  } else {
    for i = 0; i < m.data.cals.length(); i = i + 1 {
      let oid = "ecalopt" + i.to_string()
      let st = (if cur_cal == i { @kit.WS_SELECTED } else { 0 }) | (if m.hover_w == oid { @kit.WS_HOVER } else { 0 })
      let attrs = hover_attrs(
        oid,
        @html.Attrs::build()
          .stop_propagation()
          .on_mouse("mouseup", @cmd.Emit(fn(_me : @common.Mouse) { emit(EcChange(i.to_string())) })),
        emit,
      )
      kids.push(
        wd_canvas(
          oid,
          @style.Style::new()
            .absolute()
            .left(5.0)
            .top(6.0 + i.to_double() * 24.0)
            .width(pw - 10.0)
            .height(24.0),
          attrs,
          fn(x, y, cw, ch) {
            [
              @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, cw, ch))
                .with_text(m.data.cals[i].name)
                .with_state(st),
            ]
          },
        ),
      )
    }
  }
  @html.div(
    style=@style.Style::new().absolute().left(px).top(py).width(pw).height(ph).z_index(96),
    attrs=@html.Attrs::build().stop_propagation(),
    kids,
  )
}
