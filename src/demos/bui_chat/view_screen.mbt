// Screen / area / region layout and area headers (Blender Screen mapped to HTML).

fn wd_btn_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().width(w).height(h).shrink(0.0)
}

fn reply_info(m : Model) -> (Int, String)? {
  match m.replying {
    Some(id) => {
      let ch = get_channel(m, m.active.0, m.active.1)
      match find_top_line(ch.lines, id) {
        Some(l) => Some((l.id, m.members[l.author].name))
        None => None
      }
    }
    None => None
  }
}

fn has_replybar(m : Model, at : (Int, Int)) -> Bool {
  reply_info(m) is Some(_) && m.active == at
}

fn thread_line_for(m : Model, at : (Int, Int)) -> Line? {
  match m.thread {
    Some(tid) => find_top_line(get_channel(m, at.0, at.1).lines, tid)
    None => None
  }
}

fn header_h_for(ed : EditorKind) -> Double {
  match ed {
    EditorKind::ChatEd | EditorKind::MembersEd | EditorKind::SettingsEd => 28.0
    EditorKind::ChannelsEd => 26.0
  }
}

fn view(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let s = m.settings.scale
  let ks = editor_k_map(m)
  let scr = rect_box(0.0, 0.0, m.win_w, m.win_h)
  let rects = area_rects_of(m.split, scr, m.maximized)
  let area_kids : Array[@html.Html] = []
  for pair in rects {
    let key = pair.0
    let ar = pair.1
    let k = pair_lookup(ks, key, 0)
    area_kids.push(render_area(m, emit, key, k, ar))
  }
  let areas_layer = @html.div(
    style=@style.Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(m.win_w)
      .height(m.win_h),
    area_kids,
  )
  let scr_kids : Array[@html.Html] = [areas_layer]
  let divs = collect_dividers(m.split, scr, m.maximized, [])
  for i = 0; i < divs.length(); i = i + 1 {
    scr_kids.push(divider_strip(m, emit, s, divs[i], "divsplit-" + i.to_string()))
  }
  let screen_div = @html.div(
    style=screen_style(m),
    attrs=@html.Attrs::build().with_id("chat-screen"),
    scr_kids,
  )
  let shell = @html.div(style=shell_style(m), [screen_div])
  let toast_slot : @html.Html = match m.toast {
    Some(pair) =>
      @html.div(style=toast_overlay_style(m), [
        @html.div(style=toast_style(s), pair.0),
      ])
    None => @html.nothing
  }
  @html.div(
    id="root",
    style=root_style(m),
    attrs=@html.Attrs::build().tabindex(0),
    [shell, @html.nothing, toast_slot],
  )
}

fn divider_strip(
  _m : Model,
  emit : @cmd.Emit[Msg],
  _s : Double,
  d : DividerInfo,
  did : String
) -> @html.Html {
  let dp = d.path
  let dax = d.axis
  let dfac = d.factor
  let dspan = d.span
  let r = d.hit
  let st = @style.Style::new()
    .absolute()
    .left(r.x)
    .top(r.y)
    .width(r.w)
    .height(r.h)
    .z_index(40)
    .bg(@style.Color::transparent())
  let attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(ev : @common.Mouse) {
        let p = ev.client_pos()
        let pos = if dax == AxisV { p.x } else { p.y }
        emit(Msg::DividerDown(dp, pos, dfac, dspan))
      }),
    )
    .on_mouse(
      "mousemove",
      @cmd.Emit(fn(ev : @common.Mouse) {
        let p = ev.client_pos()
        let pos = if dax == AxisV { p.x } else { p.y }
        emit(Msg::DividerMove(pos))
      }),
    )
    .on_mouse(
      "mouseup",
      @cmd.Emit(fn(_ev : @common.Mouse) { emit(Msg::DividerUp) }),
    )
  @html.div(id=did, style=st, attrs=attrs, [@html.nothing])
}

fn region_specs_for(
  m : Model,
  key : Int,
  k : Int,
  ed : EditorKind,
  at : (Int, Int)
) -> Array[RegionSpec] {
  let s = m.settings.scale
  let st_area = area_state_of(m, key)
  let specs : Array[RegionSpec] = [
    {
      kind: "header",
      side: "top",
      size: header_h_for(ed),
      overlap: false,
      hidden: false,
    },
  ]
  match ed {
    EditorKind::ChannelsEd => {
      specs.push({
        kind: "footer",
        side: "bottom",
        size: 52.0 * s,
        overlap: false,
        hidden: false,
      })
      specs.push({
        kind: "toolbar",
        side: "left",
        size: 64.0 * s,
        overlap: false,
        hidden: st_area.toolbar_hidden,
      })
    }
    EditorKind::ChatEd =>
      if !(m.show_settings && k == 0) {
        if get_channel(m, at.0, at.1).kind == ChanKind::TextKind {
          specs.push({
            kind: "footer",
            side: "bottom",
            size: if has_replybar(m, at) { 80.0 * s } else { 56.0 * s },
            overlap: false,
            hidden: false,
          })
        }
        let th = thread_line_for(m, at)
        specs.push({
          kind: "sidebar",
          side: "right",
          size: 300.0 * s,
          overlap: false,
          hidden: st_area.sidebar_hidden || th is None,
        })
      }
    EditorKind::MembersEd | EditorKind::SettingsEd => ()
  }
  specs
}

fn render_area(
  m : Model,
  emit : @cmd.Emit[Msg],
  key : Int,
  k : Int,
  ar : RectBox
) -> @html.Html {
  let st_area = area_state_of(m, key)
  let ed = st_area.editor
  let at = if ed == EditorKind::ChatEd || ed == EditorKind::SettingsEd {
    channel_of_area(m, Some(key))
  } else {
    m.active
  }
  let specs = region_specs_for(m, key, k, ed, at)
  let (placed, main_r) = place_regions(ar, specs)
  let children : Array[@html.Html] = []
  for kind in region_kinds() {
    match placed_of(placed, kind) {
      Some(pr) => {
        let local_x = pr.rect.x - ar.x
        let local_y = pr.rect.y - ar.y
        let rst = bui_region_style(kind)
          .left(local_x)
          .top(local_y)
          .width(pr.rect.w)
          .height(pr.rect.h)
          .z_index(if pr.overlap { 2 } else { 1 })
        let body = region_body(m, emit, ed, kind, key, k, at, pr.rect.w, pr.rect.h)
        children.push(
          @html.div(
            id="breg-" + kind + "-" + key.to_string(),
            style=rst,
            [body],
          ),
        )
      }
      None => children.push(@html.nothing)
    }
  }
  // Slot 10: main view
  let main_st = bui_region_style("main")
    .left(main_r.x - ar.x)
    .top(main_r.y - ar.y)
    .width(main_r.w)
    .height(main_r.h)
    .z_index(0)
  let main_inner = area_main_view(m, emit, ed, key, k, at, main_r.w, main_r.h)
  children.push(
    @html.div(
      id="bmain-" + key.to_string(),
      style=main_st,
      [main_inner],
    ),
  )
  // Slot 11: editor dropdown popup (fixed slot -> stable paths)
  children.push(editor_menu_overlay(m, emit, key, ed, specs))

  @html.div(
    id="area-" + key.to_string(),
    style=@style.Style::new()
      .absolute()
      .left(ar.x)
      .top(ar.y)
      .width(ar.w)
      .height(ar.h)
      .overflow(@style.Overflow::Hidden)
      .bg(sc(0x303030)),
    children,
  )
}

fn editor_menu_overlay(
  m : Model,
  emit : @cmd.Emit[Msg],
  key : Int,
  ed : EditorKind,
  specs : Array[RegionSpec]
) -> @html.Html {
  if m.editor_menu_for != Some(key) {
    return @html.nothing
  }
  let mut top_y = 26.0
  for sp in specs {
    if sp.kind == "header" {
      top_y = sp.size + 2.0
    }
  }
  let mw = 196.0
  let mh = 4.0 * 28.0 + 12.0
  let eds = [
    EditorKind::ChannelsEd,
    EditorKind::ChatEd,
    EditorKind::MembersEd,
    EditorKind::SettingsEd,
  ]
  let items : Array[@html.Html] = []
  for i = 0; i < eds.length(); i = i + 1 {
    let target = eds[i]
    items.push(
      wmenu_item_canvas(
        m,
        emit,
        "editem-" + key.to_string() + "-" + i.to_string(),
        editor_name(target),
        "",
        ed == target,
        mw - 12.0,
        26.0,
        emit(Msg::SetEditor(key, target)),
      ),
    )
  }
  let col = @html.div(
    style=@style.Style::new()
      .relative()
      .z_index(3)
      .flex_col()
      .width(mw - 12.0),
    items,
  )
  let box_st = @style.Style::new()
    .absolute()
    .left(4.0)
    .top(top_y)
    .width(mw)
    .height(mh)
    .bg(sc(0x2b2b2b))
    .radius(6.0)
    .padding(@style.Edge::all(6.0))
    .border(@style.Border::new(1.0, sc(0x1a1a1a)).radius(6.0))
    .border_box()
    .overflow(@style.Overflow::Hidden)
    .z_index(80)
  @html.div(style=box_st, [
    wmenu_back_canvas("mb-" + key.to_string(), mw, mh),
    col,
  ])
}

fn area_main_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ed : EditorKind,
  key : Int,
  k : Int,
  at : (Int, Int),
  w : Double,
  h : Double
) -> @html.Html {
  match ed {
    EditorKind::ChannelsEd => channel_list_view(m, emit, w, h, k)
    EditorKind::MembersEd => members_main_view(m, emit, k, w, h)
    EditorKind::SettingsEd => settings_main_view(m, emit, key, w, h)
    EditorKind::ChatEd =>
      if m.show_settings && k == 0 {
        settings_main_view(m, emit, key, w, h)
      } else {
        let ch = get_channel(m, at.0, at.1)
        if ch.kind == ChanKind::VoiceKind {
          voice_main_view(m, emit, at, k, w, h)
        } else {
          chat_main_view(m, emit, key, at, k, w, h)
        }
      }
  }
}

fn region_body(
  m : Model,
  emit : @cmd.Emit[Msg],
  ed : EditorKind,
  kind : String,
  key : Int,
  k : Int,
  at : (Int, Int),
  w : Double,
  h : Double
) -> @html.Html {
  match kind {
    "header" => area_header_view(m, emit, ed, key, k, at, w, h)
    "footer" =>
      if ed == EditorKind::ChannelsEd {
        me_panel_view(m, emit, w, h, k)
      } else {
        composer_view(m, emit, key, at, k, w, h)
      }
    "toolbar" => rail_view(m, emit, w, h, k)
    "sidebar" =>
      match thread_line_for(m, at) {
        Some(parent) =>
          thread_sidebar_view(m, emit, key, at, k, parent, w, h)
        None => @html.nothing
      }
    _ => @html.nothing
  }
}

fn compact_area_btns(
  m : Model,
  emit : @cmd.Emit[Msg],
  key : Int,
  h : Double,
  axis : Axis
) -> Array[@html.Html] {
  let bh = (h - 8.0).max(16.0)
  [
    wbtn(
      @kit.WIDGET_BUTTON,
      m,
      emit,
      "hdr-split-" + key.to_string(),
      "+",
      wd_btn_style(24.0, bh),
      WD_FLAT,
      emit(Msg::SplitArea(axis, key)),
      title="Split area",
    ),
    wbtn(
      @kit.WIDGET_BUTTON,
      m,
      emit,
      "hdr-join-" + key.to_string(),
      "J",
      wd_btn_style(24.0, bh),
      WD_FLAT,
      emit(Msg::JoinArea(key)),
      title="Join with neighbor area",
    ),
    wbtn(
      @kit.WIDGET_BUTTON,
      m,
      emit,
      "hdr-max-" + key.to_string(),
      if m.maximized == Some(key) { "Back" } else { "Max" },
      wd_btn_style(36.0, bh),
      WD_FLAT,
      emit(Msg::ToggleMaximize(key)),
      title="Maximize / Restore area",
    ),
  ]
}

fn area_header_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ed : EditorKind,
  key : Int,
  k : Int,
  at : (Int, Int),
  w : Double,
  h : Double
) -> @html.Html {
  let s = m.settings.scale
  let ed_btn_id = "hdr-edmenu-" + key.to_string()
  let ed_btn = wmenu_btn(
    m,
    emit,
    ed_btn_id,
    "≡",
    wd_btn_style(32.0, (h - 6.0).max(16.0)),
    emit(Msg::ToggleEditorMenu(key)),
  )
  let is_settings_hdr = ed == EditorKind::SettingsEd ||
    (ed == EditorKind::ChatEd && m.show_settings && k == 0)
  if is_settings_hdr {
    return @html.div(style=hdr_style(w, h, s), [
      ed_btn,
      @html.div(style=hdr_name_style(s), "User settings"),
      @html.div(style=grow_style(), [@html.nothing]),
    ])
  }
  let small_title = @style.Style::new()
    .font_weight(700.0)
    .color(sc(0xf0f0f0))
    .font_size(12.5)
    .shrink(0.0)
    .line_height(1.2)
  match ed {
    EditorKind::ChannelsEd => {
      let kids : Array[@html.Html] = [ed_btn, @html.div(style=small_title, "Channels")]
      let rest = compact_area_btns(m, emit, key, h, AxisH)
      kids.push(@html.div(style=grow_style(), [@html.nothing]))
      for r in rest {
        kids.push(r)
      }
      @html.div(style=hdr_style(w, h, s), kids)
    }
    EditorKind::MembersEd => {
      let kids : Array[@html.Html] = [ed_btn, @html.div(style=small_title, "Members")]
      let rest = compact_area_btns(m, emit, key, h, AxisH)
      kids.push(@html.div(style=grow_style(), [@html.nothing]))
      for r in rest {
        kids.push(r)
      }
      @html.div(style=hdr_style(w, h, s), kids)
    }
    EditorKind::ChatEd => {
      let ch = get_channel(m, at.0, at.1)
      let bh = (h - 8.0).max(16.0)
      let mx_label = if m.maximized == Some(key) { "Restore" } else { "Maximize" }
      let hash_node : @html.Html = if ch.kind == ChanKind::VoiceKind {
        icon_canvas(
          "hic-" + key.to_string(),
          "speaker",
          @style.Style::new().width(18.0 * s).height(18.0 * s).shrink(0.0),
        )
      } else {
        @html.div(style=hdr_hash_style(s), "#")
      }
      @html.div(style=hdr_style(w, h, s), [
        ed_btn,
        hash_node,
        @html.div(style=hdr_name_style(s), ch.name),
        @html.div(style=hdr_topic_style(s), ch.topic),
        wbtn(
          @kit.WIDGET_BUTTON,
          m,
          emit,
          area_id("split", k),
          "Split",
          wd_btn_style(56.0 * s, bh),
          WD_FLAT,
          emit(Msg::SplitArea(AxisV, key)),
        ),
        wbtn(
          @kit.WIDGET_BUTTON,
          m,
          emit,
          area_id("ajoin", k),
          "Join",
          wd_btn_style(48.0 * s, bh),
          WD_FLAT,
          emit(Msg::JoinArea(key)),
        ),
        wbtn(
          @kit.WIDGET_BUTTON,
          m,
          emit,
          area_id("max", k),
          mx_label,
          wd_btn_style(if m.maximized == Some(key) { 68.0 * s } else { 80.0 * s }, bh),
          WD_FLAT,
          emit(Msg::ToggleMaximize(key)),
        ),
      ])
    }
    EditorKind::SettingsEd => @html.nothing
  }
}
