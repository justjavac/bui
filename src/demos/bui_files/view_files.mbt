// Files editor view: header controls, breadcrumbs / path draft, list or
// thumbnail grid, preview + properties sidebar, and footer.

fn btn_st(w : Double) -> @style.Style {
  @style.Style::new().width(w).height(21.0).shrink(0.0)
}

fn sep_el() -> @ui.Html {
  @html.div(style=hdr_sep_style(), [@html.div(style=hdr_sep_bar_style(), [@html.nothing])])
}

fn foot_txt_style() -> @style.Style {
  @style.Style::new().font_size(11.0).color(rgb8(0xa8a8a8)).shrink(0.0).white_space(@style.WhiteSpace::NoWrap)
}

fn panel_hdr_st(w : Double) -> @style.Style {
  @style.Style::new().width(w).height(24.0).shrink(0.0)
}

fn name_span_style(max_w : Double, hidden_name : Bool) -> @style.Style {
  @style.Style::new()
    .color(if hidden_name { rgb8(0x8a8a8a) } else { rgb8(0xe6e6e6) })
    .font_size(12.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .max_width(max_w)
    .overflow(@style.Overflow::Hidden)
}

fn preview_bin_cap_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .margin(@style.Edge::trbl(6.0, 0.0, 4.0, 0.0))
    .font_size(11.0)
    .color(rgb8(0x9a9a9a))
    .flex_row()
    .justify(@style.Justify::Center)
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
}

fn thumb_pv_style(w : Double) -> @style.Style {
  let iw = w
  let ih0 = iw * (SAMPLE_H.to_double() / SAMPLE_W.to_double())
  let ih = if ih0 > 220.0 { 220.0 } else { ih0 }
  @style.Style::new().width(iw).height(ih).margin(@style.Edge::trbl(4.0, 0.0, 4.0, 0.0))
}

fn crumb_parts(dir : String) -> Array[(String, String)] {
  let n = vfs_normalize(dir)
  let cs = n.to_array()
  let parts : Array[String] = []
  let mut cur = 0
  for i = 0; i <= cs.length(); i = i + 1 {
    if i == cs.length() || cs[i] == '/' {
      if i > cur {
        parts.push(chars_sub(cs, cur, i))
      }
      cur = i + 1
    }
  }
  let out : Array[(String, String)] = []
  let mut acc = ""
  for seg in parts {
    acc = if acc.is_empty() { seg } else { acc + "/" + seg }
    out.push((seg, acc))
  }
  out
}

fn binary_preview_caption(e : VEntry) -> String {
  let k = ventry_kind(e)
  match k {
    "blend" => "Blender scene (.blend) · binary"
    "audio" => "Audio file (." + ventry_ext(e) + ") · binary"
    "archive" => "Archive (." + ventry_ext(e) + ") · binary"
    _ => {
      if e.dir {
        "Folder"
      } else {
        let ext = ventry_ext(e)
        if ext.is_empty() {
          "File · binary"
        } else {
          "Binary file (." + ext + ")"
        }
      }
    }
  }
}

fn files_header_view(
  m : Model,
  area_id : Int,
  p : String,
  hdr_w : Double,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let fid = fn(x : String) -> String { p + "-" + x }
  let hl = files_hdr_layout(hdr_w)
  let starts = hl.0
  let eff_w = hl.1
  let ws = files_hdr_widths()
  let where_w = eff_w[HDR_FLEX_IDX]
  let kids : Array[@ui.Html] = []
  // 0 area menu button (always visible at left, like Blender's editor selector)
  kids.push(
    wd_button(
      fid("amenu"),
      "≡",
      btn_st(ws[0]),
      wd_btn_state(m, fid("amenu"), 0),
      emit(ToggleAreaMenu(area_id)),
      m,
      emit,
    ),
  )
  // 1 back
  kids.push(
    wd_button(
      fid("back"),
      "◀",
      btn_st(ws[1]),
      (if m.back.is_empty() { @kit.WS_DISABLED } else { 0 }) | wd_btn_state(m, fid("back"), 0),
      if m.back.is_empty() { @cmd.none } else { emit(GoHistory(false)) },
      m,
      emit,
    ),
  )
  // 2 fwd
  kids.push(
    wd_button(
      fid("fwd"),
      "▶",
      btn_st(ws[2]),
      (if m.fwd.is_empty() { @kit.WS_DISABLED } else { 0 }) | wd_btn_state(m, fid("fwd"), 0),
      if m.fwd.is_empty() { @cmd.none } else { emit(GoHistory(true)) },
      m,
      emit,
    ),
  )
  // 3 up
  kids.push(wd_button(fid("up"), "Up", btn_st(ws[3]), wd_btn_state(m, fid("up"), 0), emit(GoUp), m, emit))
  // 4 sep
  kids.push(sep_el())
  let path_child = match m.field {
    FieldPath => field_box(fid("path"), m.draft, -1.0, m.accent)
    _ => {
      let parts = crumb_parts(m.dir)
      let ckids : Array[@ui.Html] = []
      for k = 0; k < parts.length(); k = k + 1 {
        let (label, to_path) = parts[k]
        if k > 0 {
          ckids.push(@html.span(style=slash_style(), "›"))
        }
        ckids.push(
          @html.div(
            id=fid("cr" + k.to_string()),
            style=crumb_style(m.drop == Some(to_path), m.accent),
            on_click=emit(GoDir(to_path)),
            attrs=@html.Attrs::build()
              .on_mouseenter(fn(_ev) { emit(FolderEnter(to_path)) })
              .on_mouseleave(fn(_ev) { emit(FolderLeave(to_path)) }),
            label,
          ),
        )
      }
      @html.div(id=fid("crumbs"), style=crumbs_style(where_w), ckids)
    }
  }
  let is_path = match m.field {
    FieldPath => true
    _ => false
  }
  let where_kids : Array[@ui.Html] = [
    if is_path { @html.nothing } else { path_child },
    if is_path { path_child } else { @html.nothing },
  ]
  kids.push(@html.div(style=where_style(where_w), where_kids))
  // 6 Path…
  kids.push(
    wd_button(fid("edit"), "Path…", btn_st(ws[6]), wd_btn_state(m, fid("edit"), 0), emit(BeginPathEdit), m, emit),
  )
  // 7 List radio
  kids.push(
    wd_radio(
      fid("vlist" + m.views.to_string()),
      "List",
      btn_st(ws[7]),
      m.view == ViewList,
      emit(SetView(ViewList)),
      m,
      emit,
    ),
  )
  // 8 Grid radio
  kids.push(
    wd_radio(
      fid("vgrid" + m.views.to_string()),
      "Grid",
      btn_st(ws[8]),
      m.view == ViewGrid,
      emit(SetView(ViewGrid)),
      m,
      emit,
    ),
  )
  // 9 sep
  kids.push(sep_el())
  // 10 sort dropdown button
  kids.push(
    wd_menu_btn(
      fid("sort"),
      sort_label(m.sort),
      btn_st(ws[10]),
      emit(ToggleSortMenu(p)),
      m,
      emit,
    ),
  )
  // 11 Desc checkbox
  kids.push(wd_checkbox(fid("desc"), "Desc", btn_st(ws[11]), m.desc, emit(ToggleDesc), m, emit))
  // 12 Hidden checkbox
  kids.push(wd_checkbox(fid("hidden"), "Hidden", btn_st(ws[12]), m.hidden, emit(ToggleHidden), m, emit))
  // 13 sep
  kids.push(sep_el())
  // 14 live filter (native kit text control island)
  kids.push(
    @html.input(
      input_type=@html.InputType::Text,
      id=fid("filter"),
      value=m.filter,
      placeholder="Filter",
      on_input=@cmd.Emit(fn(s : String) { emit(FilterChanged(s)) }),
      on_change=@cmd.Emit(fn(s : String) { emit(FilterChanged(s)) }),
      style=filter_input_style(m.filter_focused, m.accent),
      attrs=@html.Attrs::build()
        .on_focus(fn(_ev) { emit(FilterFocus(true)) })
        .on_blur(fn(_ev) { emit(FilterFocus(false)) }),
    ),
  )
  let fitted : Array[@ui.Html] = []
  for i = 0; i < kids.length(); i = i + 1 {
    if i == HDR_FLEX_IDX || starts[i] + eff_w[i] <= hdr_w - 2.0 {
      fitted.push(kids[i])
    } else {
      fitted.push(@html.nothing)
    }
  }
  @html.div(style=hdr_style(hdr_w).absolute().left(0.0).top(0.0).z_index(1), fitted)
}

fn list_view_body(
  m : Model,
  area_id : Int,
  p : String,
  list_w : Double,
  items : Array[VEntry],
  draw_n : Int,
  cut_paths : Array[String],
  emit : @cmd.Emit[Msg],
) -> Array[@ui.Html] {
  let fid = fn(x : String) -> String { p + "-" + x }
  let size_w = 96.0
  let type_w = 112.0
  let mod_w = 142.0
  let name_w = list_w - size_w - type_w - mod_w
  let out : Array[@ui.Html] = []
  let head_specs : Array[(SortKey, String, String, Double, Bool)] = [
    (SortName, "Name", "hName", name_w, false),
    (SortSize, "Size", "hSize", size_w, true),
    (SortKind, "Type", "hType", type_w, false),
    (SortModified, "Modified", "hModified", mod_w, false),
  ]
  let hkids : Array[@ui.Html] = []
  for h in head_specs {
    let arrow = if m.sort == h.0 {
      if m.desc { " ▾" } else { " ▴" }
    } else {
      ""
    }
    hkids.push(
      @html.div(
        id=fid(h.2),
        style=th_cell_style(h.3, h.4),
        attrs=@html.Attrs::build()
          .on_mouse("mousedown", @cmd.Emit(fn(_ev : @common.Mouse) { emit(HeaderDown(area_id)) }))
          .on_cmd("click", emit(SortHeader(h.0))),
        h.1 + arrow,
      ),
    )
  }
  out.push(
    @html.div(
      style=@style.Style::new().flex_row().width(list_w).height(TH_H).bg(rgb8(0x2b2b2b)).margin(@style.Edge::zero()),
      hkids,
    ),
  )
  for k = 0; k < draw_n; k = k + 1 {
    let e = items[k]
    let path = e.path
    let is_sel = str_arr_has(m.sel, path)
    let is_cur = m.cursor == Some(path)
    let is_drop = m.drop == Some(path) && e.dir
    let is_cut = str_arr_has(cut_paths, path)
    let base_attrs = @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(mev : @common.Mouse) {
        let pos = mev.client_pos()
        emit(ItemDown(area_id, path, pos.x, pos.y))
      }))
      .on_dblclick(fn(_ev) { emit(OpenPath(path)) })
    let attrs = if e.dir {
      base_attrs
        .on_mouseenter(fn(_ev) { emit(FolderEnter(path)) })
        .on_mouseleave(fn(_ev) { emit(FolderLeave(path)) })
    } else {
      base_attrs
    }
    let ren = is_renaming(m, path)
    let rw0 = if name_w - 30.0 < 220.0 { name_w - 30.0 } else { 220.0 }
    let rw = if rw0 > 60.0 { rw0 } else { 60.0 }
    let name_cell_kids : Array[@ui.Html] = [
      icon_canvas(fid("ic" + k.to_string()), e, 14.0, 14.0),
      if ren { field_box(fid("rename"), m.draft, rw, m.accent) } else { @html.nothing },
      if ren {
        @html.nothing
      } else {
        @html.span(style=name_span_style(name_w - 32.0, ventry_hidden(e)), e.name)
      },
    ]
    let c1 = td_cell_style(name_w, false, false, is_cur, m.accent).gap(6.0)
    let c2 = td_cell_style(size_w, true, false, false, m.accent)
    let c3 = td_cell_style(type_w, false, true, false, m.accent)
    let c4 = td_cell_style(mod_w, false, true, false, m.accent)
    let row_kids : Array[@ui.Html] = [
      @html.div(style=c1, name_cell_kids),
      @html.div(style=c2, if e.dir { "—" } else { size_text(e.size) }),
      @html.div(style=c3, ventry_type_label(e)),
      @html.div(style=c4, date_text(e.modified)),
    ]
    out.push(
      @html.div(
        id=fid("it" + k.to_string()),
        style=row_it_style(is_sel, is_drop, k % 2 == 1, is_cut, m.accent).width(list_w).height(ROW_H),
        attrs=attrs,
        row_kids,
      ),
    )
  }
  out
}

fn is_renaming(m : Model, path : String) -> Bool {
  match m.field {
    FieldRename(p) => p == path
    _ => false
  }
}

fn grid_view_body(
  m : Model,
  area_id : Int,
  p : String,
  list_w : Double,
  items : Array[VEntry],
  draw_n : Int,
  cut_paths : Array[String],
  emit : @cmd.Emit[Msg],
) -> Array[@ui.Html] {
  let fid = fn(x : String) -> String { p + "-" + x }
  let cells : Array[@ui.Html] = []
  for k = 0; k < draw_n; k = k + 1 {
    let e = items[k]
    let path = e.path
    let is_sel = str_arr_has(m.sel, path)
    let is_cur = m.cursor == Some(path)
    let is_drop = m.drop == Some(path) && e.dir
    let is_cut = str_arr_has(cut_paths, path)
    let base_attrs = @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(mev : @common.Mouse) {
        let pos = mev.client_pos()
        emit(ItemDown(area_id, path, pos.x, pos.y))
      }))
      .on_dblclick(fn(_ev) { emit(OpenPath(path)) })
    let attrs = if e.dir {
      base_attrs
        .on_mouseenter(fn(_ev) { emit(FolderEnter(path)) })
        .on_mouseleave(fn(_ev) { emit(FolderLeave(path)) })
    } else {
      base_attrs
    }
    let thumb_st = thumb_box_style(m.thumb)
    let thumb_child = if ventry_is_image(e) && e.thumb_kind >= 0 {
      thumb_canvas(fid("th" + k.to_string()), e.thumb_kind, e.thumb_seed, thumb_st)
    } else {
      @html.div(style=thumb_st, [icon_canvas(fid("th" + k.to_string()), e, m.thumb * 0.5, m.thumb * 0.5)])
    }
    let ren = is_renaming(m, path)
    let cell_kids : Array[@ui.Html] = [
      thumb_child,
      if ren { field_box(fid("rename"), m.draft, m.thumb, m.accent) } else { @html.nothing },
      if ren { @html.nothing } else { @html.div(style=cap_style(m.thumb), e.name) },
    ]
    cells.push(
      @html.div(
        id=fid("it" + k.to_string()),
        style=cell_style(m.thumb, is_sel, is_cur, is_drop, is_cut, m.accent),
        attrs=attrs,
        cell_kids,
      ),
    )
  }
  [@html.div(style=grid_style(list_w), cells)]
}

fn files_sidebar_view(
  m : Model,
  p : String,
  sw : Double,
  sh : Double,
  cur : VEntry?,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let fid = fn(x : String) -> String { p + "-" + x }
  let pw = sw - 20.0
  match cur {
    None =>
      @html.div(
        id=fid("side"),
        style=side_style(sw, sh),
        [
          @html.div(
            style=preview_style(pw),
            [@html.span(style=@style.Style::new().color(rgb8(0x8a8a8a)).font_size(11.0), "Select a file to preview it")],
          ),
        ],
      )
    Some(e) => {
      let kids : Array[@ui.Html] = []
      // Preview details
      let prev_kids : Array[@ui.Html] = [
        wd_panel_header(
          fid("ph-prev"),
          "Preview",
          panel_hdr_st(sw - 8.0),
          m.sec_preview,
          emit(TogglePreviewSec),
          m,
          emit,
        ),
      ]
      if m.sec_preview {
        let pv = if ventry_is_image(e) && e.thumb_kind >= 0 {
          @html.div(style=preview_style(pw), [thumb_canvas(fid("pvimg"), e.thumb_kind, e.thumb_seed, thumb_pv_style(pw - 12.0))])
        } else if ventry_kind(e) == "text" || ventry_kind(e) == "data" {
          @html.div(style=preview_text_style(pw), [@html.pre(style=preview_pre_style(pw), e.content)])
        } else {
          @html.div(style=preview_style(pw), [
            icon_canvas(fid("pvic"), e, 64.0, 64.0),
            @html.div(style=preview_bin_cap_style(pw - 12.0), binary_preview_caption(e)),
          ])
        }
        prev_kids.push(pv)
      }
      kids.push(@html.div(style=details_wrap_style(), prev_kids))

      // Properties details
      let prop_kids : Array[@ui.Html] = [
        wd_panel_header(
          fid("ph-props"),
          "Properties",
          panel_hdr_st(sw - 8.0),
          m.sec_props,
          emit(TogglePropsSec),
          m,
          emit,
        ),
      ]
      if m.sec_props {
        let vw = if sw > 158.0 { sw - 98.0 } else { 60.0 }
        let loc = match vfs_parent(e.path) {
          Some(pp) => pp
          None => ""
        }
        let writable_txt = if vfs_inside_or_self(e.path, SANDBOX) {
          "Yes (sandbox)"
        } else {
          "No (read-only here)"
        }
        let props : Array[(String, String)] = [
          ("Name", e.name),
          ("Kind", if e.dir { "Folder" } else { ventry_kind(e) }),
          (
            "Size",
            if e.dir {
              "—"
            } else {
              size_text(e.size) + " (" + e.size.to_string() + " bytes)"
            },
          ),
          ("Modified", date_text(e.modified)),
          ("Location", loc),
          ("Writable", writable_txt),
        ]
        for pr in props {
          prop_kids.push(
            @html.div(style=prop_row_style(), [
              @html.div(style=prop_key_style(), pr.0),
              @html.div(style=prop_val_style(vw), pr.1),
            ]),
          )
        }
      }
      kids.push(@html.div(style=details_wrap_style(), prop_kids))
      @html.div(
        id=fid("side"),
        style=side_style(sw, sh),
        kids,
      )
    }
  }
}

fn files_footer_view(
  m : Model,
  p : String,
  fr : Rect,
  shown : Int,
  items : Array[VEntry],
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let fid = fn(x : String) -> String { p + "-" + x }
  let mut total_sel = 0
  for e in items {
    if str_arr_has(m.sel, e.path) {
      total_sel += e.size
    }
  }
  let writable = vfs_here_writable(m.dir)
  let thumb_frac = ((m.thumb - 48.0) / 144.0).clamp(min=0.0, max=1.0)
  let slider = wd_canvas(
    fid("thumb"),
    @style.Style::new().width(150.0).height(20.0).shrink(0.0),
    @demos.dial_attrs(m.thumb_dial, @demos.DialAxis::Right, 130.0, fn(nd : @demos.Dial) {
      emit(ThumbDial(nd))
    }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_SLIDER, @kit.RectF::new(x, y, w, h))
          .with_value(thumb_frac)
          .with_text("")
          .with_text2(m.thumb.to_int().to_string()),
      ]
    },
  )
  @html.div(
    style=footer_style(fr.w),
    [
      @html.span(style=foot_txt_style(), shown.to_string() + " item" + (if shown == 1 { "" } else { "s" })),
      @html.span(
        style=foot_txt_style(),
        m.sel.length().to_string() + " selected (" + size_text(total_sel) + ")",
      ),
      @html.div(style=sc_spacer(), [@html.nothing]),
      @html.span(style=foot_txt_style(), "Thumbnails"),
      slider,
      wd_button(
        fid("newdir"),
        "New Folder",
        btn_st(94.0),
        (if writable { 0 } else { @kit.WS_DISABLED }) | wd_btn_state(m, fid("newdir"), 0),
        if writable { emit(NewFolderMsg) } else { @cmd.none },
        m,
        emit,
      ),
      wd_button(
        fid("browse"),
        "Blender File Browser…",
        btn_st(172.0),
        wd_btn_state(m, fid("browse"), 0),
        emit(BrowseMsg),
        m,
        emit,
      ),
    ],
  )
}

/// Renders a complete Files area (header, main list/grid, optional sidebar,
/// footer) inside an area wrapper `div` positioned by the caller.
fn files_area_content(
  m : Model,
  area_state : AreaState,
  r : Rect,
  inst_n : Int,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let aid = area_state.id
  let p = "fl" + inst_n.to_string()
  let fid = fn(x : String) -> String { p + "-" + x }
  let rl = region_layout_of(r.w, r.h, true, true, area_state.sidebar)
  let items = visible_items(m)
  let shown = items.length()
  let draw_n = if shown > 600 { 600 } else { shown }
  let cut_paths = match m.clip {
    Some((ps, true)) => ps
    _ => []
  }
  let children : Array[@ui.Html] = []

  // Header (local y = 0, height HDR_H)
  match rl.header {
    Some(hr) => children.push(files_header_view(m, aid, p, hr.w, emit))
    None => ()
  }

  // Main list / grid (id fl{n}-list) with fixed child slots so List and Grid
  // subtrees never share layout `path` prefixes.
  let ml = rl.main
  let is_grid = m.view == ViewGrid
  let list_table_kids = list_view_body(m, aid, p, ml.w, items, draw_n, cut_paths, emit)
  let list_slot : @ui.Html = if is_grid {
    @html.nothing
  } else {
    @html.div(style=@style.Style::new().block().width(ml.w).margin(@style.Edge::zero()), list_table_kids)
  }
  let grid_slot : @ui.Html = if is_grid {
    let gk = grid_view_body(m, aid, p, ml.w, items, draw_n, cut_paths, emit)
    @html.div(style=@style.Style::new().block().width(ml.w).margin(@style.Edge::zero()), gk)
  } else {
    @html.nothing
  }
  let empty_slot : @ui.Html = if draw_n == 0 {
    @html.div(
      style=empty_style(ml.w),
      if m.filter.is_empty() { "Empty folder" } else { "Nothing matches the filter" },
    )
  } else {
    @html.nothing
  }
  let hidden_more = shown - draw_n
  let more_slot : @ui.Html = if hidden_more > 0 {
    @html.div(
      style=more_style(ml.w),
      hidden_more.to_string() + " more: narrow them down with the filter",
    )
  } else {
    @html.nothing
  }
  let list_kids : Array[@ui.Html] = [list_slot, grid_slot, empty_slot, more_slot]
  children.push(
    @html.div(
      id=fid("list"),
      style=list_style(ml.w, ml.h).absolute().left(ml.x).top(ml.y).z_index(0),
      attrs=@html.Attrs::build().on_mouse("mousedown", @cmd.Emit(fn(mev : @common.Mouse) {
        let pos = mev.client_pos()
        emit(BlankDown(aid, pos.x, pos.y))
      })),
      list_kids,
    ),
  )

  // Sidebar (absolute position applied by wrapper)
  match rl.sidebar {
    Some(sr) =>
      children.push(
        @html.div(
          style=@style.Style::new().absolute().left(sr.x).top(sr.y).width(sr.w).height(sr.h).z_index(1).overflow(@style.Overflow::Hidden),
          [files_sidebar_view(m, p, sr.w, sr.h, cursor_entry(m, items), emit)],
        ),
      )
    None => ()
  }

  // Footer
  match rl.footer {
    Some(fr) =>
      children.push(
        @html.div(
          style=footer_wrap_style(fr),
          [files_footer_view(m, p, fr, shown, items, emit)],
        ),
      )
    None => ()
  }

  @html.div(style=@style.Style::new().relative().width(r.w).height(r.h).overflow(@style.Overflow::Hidden), children)
}
