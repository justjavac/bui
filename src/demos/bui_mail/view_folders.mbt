fn win_of_local(r : Rect) -> Rect {
  { x: r.x, y: r.y + TOPBAR_H, w: r.w, h: r.h }
}

fn visible_areas(m : Model) -> Array[AreaRect] {
  let (areas, _) = compute_screen_layout(m.tree, screen_box(m))
  match m.maximized_uid {
    None => areas
    Some(mu) => {
      for a in areas {
        if a.uid == mu { return [{ ..a, rect: screen_box(m) }] }
      }
      areas
    }
  }
}

fn effective_side_on(m : Model, ed : EditorKind) -> Bool {
  side_on_for(ed, m.sides) && !(ed == EdReader && m.draft is Some(_))
}

fn folder_item_rects(m : Model, area : AreaRect) -> Array[(View, Rect)] {
  let regs = area_regions(area.editor, area.rect, effective_side_on(m, area.editor))
  let main_w = win_of_local(regs.main)
  let out : Array[(View, Rect)] = []
  let mut cy = main_w.y + 24.0
  for f in folder_list() {
    out.push((VwFolder(f), { x: main_w.x + 4.0, y: cy + 1.0, w: (main_w.w - 8.0).max(0.0), h: 26.0 }))
    cy = cy + 28.0
  }
  cy = cy + 24.0
  for v in [VwStarred, VwUnread] {
    out.push((v, { x: main_w.x + 4.0, y: cy + 1.0, w: (main_w.w - 8.0).max(0.0), h: 26.0 }))
    cy = cy + 28.0
  }
  cy = cy + 24.0
  for i = 0; i < m.labels.length(); i = i + 1 {
    out.push((VwLabel(i), { x: main_w.x + 4.0, y: cy + 1.0, w: (main_w.w - 8.0).max(0.0), h: 26.0 }))
    cy = cy + 28.0
  }
  out
}

fn drop_target_at(m : Model, x : Double, y : Double) -> View? {
  for area in visible_areas(m) {
    if area.editor != EdFolders { continue }
    let regs = area_regions(area.editor, area.rect, effective_side_on(m, area.editor))
    let main_w = win_of_local(regs.main)
    if point_in_rect(x, y, main_w) {
      let items = folder_item_rects(m, area)
      for pair in items {
        if point_in_rect(x, y, pair.1) { return Some(pair.0) }
      }
      return None
    }
  }
  None
}

fn folder_counts(m : Model, v : View) -> (Int, Int) {
  let mut unread = 0
  let mut all = 0
  for item in m.msgs {
    if in_view(m, item, v) {
      all = all + 1
      if item.unread { unread = unread + 1 }
    }
  }
  match v {
    VwFolder(f) => (unread, if f == FldInbox { 0 } else { all })
    VwStarred => (0, all)
    VwUnread => (0, all)
    VwLabel(_) => (unread, all)
  }
}

fn folder_item_dom(
  m : Model,
  k : Int,
  v : View,
  glyph : String,
  label_text : String,
  color : String,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let on = m.view == v
  let dragging = match m.drag {
    Some(d) => d.moved
    None => false
  }
  let drop = dragging && m.hover_drop == Some(v)
  let counts = folder_counts(m, v)
  let unread_arg = counts.0
  let all_arg = counts.1
  let count_txt = if unread_arg > 0 {
    unread_arg.to_string()
  } else if all_arg > 0 {
    all_arg.to_string()
  } else {
    ""
  }
  let lead = if v is VwLabel(_) {
    @html.div(style=folder_g_style(on), [box_div(chip_style(color))])
  } else {
    @html.div(style=folder_g_style(on), glyph)
  }
  let attrs = @html.Attrs::build()
    .on_click(fn(_ev) { emit(Msg::FolderClicked(v)) })
    .on_mouse("mouseup", @cmd.Emit(fn(ev : @common.Mouse) {
      let p = pointer_pos(ev)
      emit(Msg::GlobalMouseUp(p.0, p.1))
    }))
    .on_mouseenter(fn(_ev) { emit(Msg::FolderHover(v, true)) })
    .on_mouseleave(fn(_ev) { emit(Msg::FolderHover(v, false)) })
  @html.div(
    style=folder_style(on, drop),
    id=aid(k, view_dom_id(v)),
    attrs=attrs,
    [
      lead,
      @html.div(style=folder_name_style(), label_text),
      @html.div(style=folder_n_style(unread_arg > 0, on), count_txt),
    ],
  )
}

fn view_folders_main(m : Model, k : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let kids : Array[@html.Html] = [@html.div(style=sect_style(), "Mailboxes")]
  for f in folder_list() {
    kids.push(folder_item_dom(m, k, VwFolder(f), folder_glyph(f), folder_name(f), "", emit))
  }
  kids.push(@html.div(style=sect_style(), "Views"))
  kids.push(folder_item_dom(m, k, VwStarred, "★", "Starred", "", emit))
  kids.push(folder_item_dom(m, k, VwUnread, "●", "Unread", "", emit))
  kids.push(@html.div(style=sect_style(), "Labels"))
  for i = 0; i < m.labels.length(); i = i + 1 {
    let l = m.labels[i]
    kids.push(folder_item_dom(m, k, VwLabel(i), "", l.name, l.color, emit))
  }
  @html.div(style=main_style(), id=aid(k, "folders"), kids)
}

fn preset_colors() -> Array[String] {
  [
    "#4772b3", "#5c9cff", "#3f9cb3", "#5aa05a", "#8ab85a", "#e0a030",
    "#e3913c", "#d9653b", "#b35a5a", "#d95a8a", "#b35a9e", "#7a5ab3",
  ]
}

fn palette_box(m : Model, label_idx : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let l = m.labels[label_idx]
  let swatches : Array[@html.Html] = []
  let presets = preset_colors()
  for j = 0; j < presets.length(); j = j + 1 {
    let hex = presets[j]
    swatches.push(
      bl_swatch(
        "lcpick-" + label_idx.to_string() + "-" + j.to_string(),
        hex,
        wd_fixed_style(29.0, 22.0),
        emit(Msg::PickLabelColor(label_idx, hex)),
      ),
    )
  }
  let grid_style = @style.Style::new().flex_row().wrap().gap(4.0).margin(@style.Edge::trbl(4.0, 0.0, 0.0, 0.0))
  let box_style = @style.Style::new()
    .flex_col()
    .bg(hex_color("#2b2b2b"))
    .border(@style.Border::new(1.0, hex_color("#4f4f4f")).radius(4.0))
    .padding(@style.Edge::all(6.0))
    .margin(@style.Edge::trbl(2.0, 0.0, 6.0, 0.0))
    .shrink(0.0)
  @html.div(style=box_style, [
    @html.div(style=side_h4_style(), "Pick color: " + l.name),
    @html.div(style=grid_style, swatches),
  ])
}

fn view_folders_sidebar(m : Model, k : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let kids : Array[@html.Html] = [@html.h4(style=side_h4_style(), "Label colors")]
  for i = 0; i < m.labels.length(); i = i + 1 {
    let l = m.labels[i]
    kids.push(
      @html.div(style=labelrow_style(), [
        @html.div(style=grow_style(), l.name),
        bl_swatch(aid(k, "lc-" + i.to_string()), l.color, wd_fixed_style(56.0, 22.0), emit(Msg::ToggleSwatch(i))),
      ]),
    )
    if m.color_picker == Some(i) {
      kids.push(palette_box(m, i, emit))
    }
  }
  let side_w = (sidebar_size(EdFolders) - 16.0).max(80.0)
  kids.push(
    panel_header_simple(
      aid(k, "rules"),
      "Rules",
      side_w,
      m.rules_open,
      m,
      emit,
      emit(Msg::ToggleRulesPanel),
    ),
  )
  if m.rules_open {
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_scrub_number(m, aid(k, "days"), side_w, "Archive after", emit),
      ]),
    )
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_check(m, aid(k, "auto"), "Archive automatically", wd_fixed_style(side_w, 22.0), m.rules.auto_archive, emit, emit(Msg::SetAutoArchive(!m.rules.auto_archive))),
      ]),
    )
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_button(m, aid(k, "apply-rules"), "Apply now", wd_fixed_style(104.0, 22.0), 0, true, emit, emit(Msg::ApplyRulesNow)),
      ]),
    )
  }
  kids.push(
    panel_header_simple(
      aid(k, "display"),
      "Display",
      side_w,
      m.display_open,
      m,
      emit,
      emit(Msg::ToggleDisplayPanel),
    ),
  )
  if m.display_open {
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_check(m, aid(k, "read-open"), "Mark read when opened", wd_fixed_style(side_w, 22.0), m.rules.read_on_open, emit, emit(Msg::SetReadOpen(!m.rules.read_on_open))),
      ]),
    )
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_check(m, aid(k, "snippets"), "Show snippets", wd_fixed_style(side_w, 22.0), m.rules.snippets, emit, emit(Msg::SetSnippets(!m.rules.snippets))),
      ]),
    )
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_check(m, aid(k, "threads"), "Conversations", wd_fixed_style(side_w, 22.0), m.rules.threads, emit, emit(Msg::SetThreads(!m.rules.threads))),
      ]),
    )
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_scrub_slider(m, aid(k, "density"), side_w, "Density", emit),
      ]),
    )
  }
  @html.div(style=side_style(), kids)
}

fn view_folders_header(m : Model, k : Int, uid : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  @html.div(style=hdr_style(), [
    bl_flat_button(m, "ed-btn-" + uid.to_string(), editor_glyph(EdFolders), wd_fixed_style(18.0, 20.0), emit, emit(Msg::ToggleEditorMenu(uid))),
    @html.div(style=hdr_title_style(), "Folders"),
    box_div(grow_style()),
    bl_button(m, aid(k, "folders-side"), if m.sides.0 { "Rules ◂" } else { "Rules ▸" }, wd_fixed_style(54.0, 20.0), 0, true, emit, emit(Msg::ToggleFoldersSide)),
    bl_button(m, aid(k, "split-folders"), "Split", wd_fixed_style(35.0, 20.0), 0, true, emit, emit(Msg::SplitArea(uid, AxH))),
    bl_button(m, aid(k, "join-folders"), "Join", wd_fixed_style(31.0, 20.0), 0, true, emit, emit(Msg::JoinArea(uid))),
    bl_button(m, "max-folders-" + uid.to_string(), "Max", wd_fixed_style(30.0, 20.0), if m.maximized_uid == Some(uid) { @kit.WS_SELECTED } else { 0 }, true, emit, emit(Msg::ToggleMaximize(uid))),
  ])
}
