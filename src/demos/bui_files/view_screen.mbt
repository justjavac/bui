// Root Rabbita view: top bar, Blender screen split tree + area editors +
// dividers, overlay menus / Jump to Folder dialog, status bar, band & drag ghost.

/// Per-leaf instance indices matching upstream `ids("fl", n)` where `n` is the
/// k-th area running that editor kind (0-based).
fn assign_instances(m : Model) -> Array[(Int, String, Int, Rect)] {
  let layout = model_screen_layout(m)
  let out : Array[(Int, String, Int, Rect)] = []
  let mut nf = 0
  let mut np = 0
  let mut no = 0
  for pair in layout.leaves {
    let aid = pair.0
    let r = pair.1
    match find_area(m.areas, aid) {
      Some(a) =>
        match a.editor {
          "Files" => {
            out.push((aid, "fl", nf, r))
            nf += 1
          }
          "Places" => {
            out.push((aid, "pl", np, r))
            np += 1
          }
          _ => {
            out.push((aid, "op", no, r))
            no += 1
          }
        }
      None => ()
    }
  }
  out
}

fn status_hints_view() -> @ui.Html {
  let pairs : Array[(String, String)] = [
    ("F2", "rename"),
    ("Del", "delete"),
    ("Ctrl+C", "copy"),
    ("Ctrl+V", "paste"),
    ("Ctrl+Z", "undo"),
    ("Ctrl+L", "path"),
    ("N", "sidebar"),
  ]
  let kids : Array[@ui.Html] = []
  for pr in pairs {
    kids.push(@html.kbd(style=kbd_style(), pr.0))
    kids.push(
      @html.span(
        style=@style.Style::new().font_size(11.0).color(rgb8(0x9a9a9a)).margin(@style.Edge::trbl(0.0, 4.0, 0.0, 2.0)).shrink(0.0),
        pr.1,
      ),
    )
  }
  @html.div(style=@style.Style::new().flex_row().align(@style.Align::Center).shrink(0.0), kids)
}

fn sort_menu_overlay(m : Model, pfx : String, r : Rect, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let starts = files_hdr_layout(r.w).0
  let px = r.x + starts[HDR_SORT_IDX]
  let py = (r.y - TOP_H) + 24.0
  let specs : Array[(SortKey, String)] = [
    (SortName, "Name"),
    (SortSize, "Size"),
    (SortKind, "Type"),
    (SortModified, "Modified"),
  ]
  let items : Array[(String, String, @cmd.Cmd)] = []
  for sp in specs {
    items.push((sp.1, "", emit(SetSortOption(sp.0))))
  }
  @html.div(
    style=@style.Style::new().absolute().left(px).top(py).z_index(70),
    [menu_popup(pfx + "-sortmenu", 150.0, items, m, emit)],
  )
}

fn area_menu_overlay(
  m : Model,
  aid : Int,
  pfx : String,
  editor : String,
  r : Rect,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let menu_w = 236.0
  let starts = files_hdr_layout(r.w).0
  let btn_left = if editor == "Files" {
    starts[HDR_AMENU_IDX]
  } else {
    6.0
  }
  let px0 = r.x + btn_left + 26.0 - menu_w
  let px = if px0 >= r.x { px0 } else { r.x }
  let items : Array[(String, String, @cmd.Cmd)] = [
    ("Editor: Files", "", emit(SwitchEditor(aid, "Files"))),
    ("Editor: Places", "", emit(SwitchEditor(aid, "Places"))),
    ("Editor: Operations", "", emit(SwitchEditor(aid, "Operations"))),
    ("Split Left / Right", "", emit(SplitAreaMsg(aid, "v"))),
    ("Split Top / Bottom", "", emit(SplitAreaMsg(aid, "h"))),
    ("Join Area", "", emit(JoinAreaMsg(aid))),
    (
      if m.maximized == Some(aid) { "Restore Area" } else { "Maximize Area" },
      "Ctrl+Space",
      emit(ToggleMaximizeMsg(aid)),
    ),
  ]
  let menu_h = 8.0 + 23.0 * items.length().to_double()
  let screen_h = m.win_h - TOP_H - STATUS_H
  let natural_py = (r.y - TOP_H) + 24.0
  let py = if natural_py + menu_h <= screen_h - 2.0 {
    natural_py
  } else {
    let up = (r.y - TOP_H) - menu_h - 2.0
    if up >= 0.0 { up } else { 0.0 }
  }
  @html.div(
    style=@style.Style::new().absolute().left(px).top(py).z_index(75),
    [menu_popup(pfx + "-amenu", menu_w, items, m, emit)],
  )
}

fn pick_label_style() -> @style.Style {
  @style.Style::new().font_size(11.0).color(rgb8(0x9a9a9a)).margin(@style.Edge::trbl(2.0, 0.0, 0.0, 0.0))
}

fn pick_quick_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(25.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0)
    .padding(@style.Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .bg(rgb8(0x353535))
    .color(rgb8(0xe6e6e6))
    .radius(4.0)
    .font_size(12.0)
    .border_box()
    .hover(@style.Style::new().bg(rgb8(0x455a78)))
}

fn picker_modal_view(m : Model, fl_prefix : String, emit : @cmd.Emit[Msg]) -> Array[@ui.Html] {
  let out : Array[@ui.Html] = []
  let screen_h = m.win_h - TOP_H - STATUS_H
  // Dim backdrop; click outside dialog cancels.
  out.push(
    @html.div(
      id="pick-backdrop",
      style=@style.Style::new()
        .absolute()
        .left(0.0)
        .top(0.0)
        .width(m.win_w)
        .height(screen_h)
        .bg(@style.Color::rgba(0, 0, 0, 0.5))
        .z_index(85),
      on_click=emit(PickerClose),
      [@html.nothing],
    ),
  )
  let w = 470.0
  let inner_w = w - 28.0
  let quick : Array[(String, String)] = [
    ("Sandbox", SANDBOX),
    ("Textures", vfs_join(SANDBOX, "Textures")),
    ("Documents", vfs_join(SANDBOX, "Documents")),
    ("Spaceship / renders", vfs_join(SANDBOX, "Projects/Spaceship/renders")),
    ("Home", HOME_DIR),
    ("Temp", TEMP_DIR),
  ]
  let body_kids : Array[@ui.Html] = [
    @html.div(style=pick_label_style(), "Folder path (virtual VFS paths; edits stay inside Sandbox):"),
    field_box(fl_prefix + "-pick-path", m.draft, inner_w, m.accent),
    @html.div(style=pick_label_style(), "Jump to:"),
  ]
  for k = 0; k < quick.length(); k = k + 1 {
    let (label, path) = quick[k]
    body_kids.push(
      @html.div(
        id=fl_prefix + "-jump" + k.to_string(),
        style=pick_quick_style(inner_w),
        on_click=emit(PickerJump(path)),
        [folder_mini_canvas(fl_prefix + "-jic" + k.to_string(), 13.0, 11.0), @html.span(label)],
      ),
    )
  }
  body_kids.push(
    @html.div(
      style=@style.Style::new()
        .flex_row()
        .justify(@style.Justify::End)
        .gap(8.0)
        .margin(@style.Edge::trbl(6.0, 0.0, 0.0, 0.0)),
      [
        wd_button(
          fl_prefix + "-pick-go",
          "Jump",
          btn_st(80.0),
          0,
          emit(PickerGo),
          m,
          emit,
        ),
        wd_button(
          fl_prefix + "-pick-cancel",
          "Cancel",
          btn_st(80.0),
          0,
          emit(PickerClose),
          m,
          emit,
        ),
      ],
    ),
  )
  let dlg = @html.div(
    id=fl_prefix + "-picker",
    style=@style.Style::new()
      .width(w)
      .flex_col()
      .bg(rgb8(0x2b2b2b))
      .border(@style.Border::new(1.0, rgb8(0x161616)).radius(6.0))
      .radius(6.0)
      .shadow(@style.Shadow::new(x=0.0, y=8.0, blur=24.0, color=@style.Color::rgba(0, 0, 0, 0.6)))
      .border_box()
      .overflow(@style.Overflow::Hidden),
    attrs=@html.Attrs::build().stop_propagation(),
    [
      @html.div(
        style=@style.Style::new()
          .width(w)
          .height(32.0)
          .flex_row()
          .align(@style.Align::Center)
          .padding(@style.Edge::trbl(0.0, 12.0, 0.0, 12.0))
          .bg(rgb8(0x232323))
          .border(@style.Border::new(1.0, rgb8(0x161616)))
          .border_box(),
        [
          @html.b(style=status_b_style(), "Jump to Folder"),
          @html.div(style=sc_spacer(), [@html.nothing]),
          @html.div(
            id=fl_prefix + "-pick-x",
            style=@style.Style::new().width(20.0).height(20.0).flex_row().justify(@style.Justify::Center).color(rgb8(0xb8b8b8)).font_size(12.0),
            on_click=emit(PickerClose),
            "X",
          ),
        ],
      ),
      @html.div(
        style=@style.Style::new().flex_col().gap(6.0).padding_all(14.0).width(w).border_box(),
        body_kids,
      ),
    ],
  )
  out.push(
    @html.div(
      style=@style.Style::new()
        .absolute()
        .left((m.win_w - w) / 2.0)
        .top(90.0)
        .width(w)
        .z_index(90),
      [dlg],
    ),
  )
  out
}

fn view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let writable = vfs_here_writable(m.dir)
  let screen_h = m.win_h - TOP_H - STATUS_H

  // Top bar.
  let top = @html.div(
    style=top_style(m.win_w),
    [
      @html.span(style=brand_style(), "BUI Files"),
      @html.span(
        style=chip_style(writable),
        if writable { "Sandbox: changes allowed" } else { "Read-only here" },
      ),
      @html.div(style=sc_spacer(), [@html.nothing]),
      @html.span(
        style=@style.Style::new().color(rgb8(0x9a9a9a)).font_size(12.0).white_space(@style.WhiteSpace::NoWrap).shrink(0.0),
        m.dir,
      ),
    ],
  )

  // Screen areas and dividers.
  let leaf_inst = assign_instances(m)
  let layout = model_screen_layout(m)
  let screen_kids : Array[@ui.Html] = []
  for li in leaf_inst {
    let (aid, _, inst_n, r) = li
    match find_area(m.areas, aid) {
      Some(ast) => {
        let inner = match ast.editor {
          "Files" => files_area_content(m, ast, r, inst_n, emit)
          "Places" => places_area_content(m, ast, r, inst_n, emit)
          _ => ops_area_content(m, ast, r, inst_n, emit)
        }
        screen_kids.push(
          @html.div(
            style=@style.Style::new()
              .absolute()
              .left(r.x)
              .top(r.y - TOP_H)
              .width(r.w)
              .height(r.h)
              .z_index(1)
              .bg(rgb8(0x303030)),
            [inner],
          ),
        )
      }
      None => ()
    }
  }
  for dv in layout.dividers {
    let (sid, _axis, hit_r, _seam) = dv
    let is_drag = m.drag_split == Some(sid)
    screen_kids.push(
      @html.div(
        id="split-div-" + sid.to_string(),
        style=@style.Style::new()
          .absolute()
          .left(hit_r.x)
          .top(hit_r.y - TOP_H)
          .width(hit_r.w)
          .height(hit_r.h)
          .z_index(5)
          .bg(if is_drag { @style.Color::rgba(71, 114, 179, 0.55) } else { @style.Color::transparent() }),
        attrs=@html.Attrs::build()
          .set_bool("pointer_capture", true)
          .on_mouse("mousedown", @cmd.Emit(fn(_ev : @common.Mouse) { emit(SplitDragStart(sid)) }))
          .on_mouse("mousemove", @cmd.Emit(fn(mm : @common.Mouse) {
            let pos = mm.client_pos()
            emit(SplitDragMove(pos.x, pos.y))
          })),
        [@html.nothing],
      ),
    )
  }

  // Overlay dropdowns / area menus (outside `.hdr` so `overflow:hidden` never clips them).
  let mut first_fl_prefix = "fl0"
  for li in leaf_inst {
    let (aid, kind_pfx, inst_n, r) = li
    let pfx = kind_pfx + inst_n.to_string()
    if kind_pfx == "fl" {
      first_fl_prefix = pfx
    }
    match find_area(m.areas, aid) {
      Some(ast) => {
        if kind_pfx == "fl" && m.sort_menu_for == Some(pfx) {
          screen_kids.push(sort_menu_overlay(m, pfx, r, emit))
        }
        if m.area_menu_for == Some(aid) {
          screen_kids.push(area_menu_overlay(m, aid, pfx, ast.editor, r, emit))
        }
      }
      None => ()
    }
  }

  // Folder picker modal (in-app replacement for BK_file_dialog).
  if m.picker_open {
    for x in picker_modal_view(m, first_fl_prefix, emit) {
      screen_kids.push(x)
    }
  }

  let screen = @html.div(id="screen", style=screen_box_style(m.win_w, screen_h), screen_kids)

  // Status bar.
  let last_msg : @ui.Html = if m.log.is_empty() {
    @html.nothing
  } else {
    let l = m.log[m.log.length() - 1]
    @html.span(style=msg_style(!l.bad), l.text)
  }
  let status = @html.div(
    style=status_style(m.win_w),
    [
      status_hints_view(),
      @html.div(style=sc_spacer(), [@html.nothing]),
      last_msg,
    ],
  )

  // Rubber-band rectangle and drag ghost (window coordinates, pointer-transparent).
  let overlay_kids : Array[@ui.Html] = []
  match m.band {
    Some(b) => {
      let x0 = if b.from_x < b.to_x { b.from_x } else { b.to_x }
      let y0 = if b.from_y < b.to_y { b.from_y } else { b.to_y }
      let w0 = (b.to_x - b.from_x).abs()
      let h0 = (b.to_y - b.from_y).abs()
      overlay_kids.push(
        @html.div(
          id="box-band",
          style=band_style(rect_of(x0, y0, w0, h0), m.accent),
          [@html.nothing],
        ),
      )
    }
    None => ()
  }
  match m.drag {
    Some(d) => {
      if d.live {
        let extra = match m.drop {
          Some(t) => " → " + vfs_name(t)
          None => ""
        }
        overlay_kids.push(
          @html.div(
            id="drag-ghost",
            style=ghost_style(d.at_x + 14.0, d.at_y + 10.0),
            items_phrase(d.paths.length()) + extra,
          ),
        )
      }
    }
    None => ()
  }

  @html.div(
    id="root",
    style=root_style(m.win_w, m.win_h),
    attrs=@html.Attrs::build().on_mouse("mouseup", @cmd.Emit(fn(_ev : @common.Mouse) { emit(PointerUp) })),
    [
      top,
      screen,
      status,
      @html.div(
        style=@style.Style::new()
          .absolute()
          .left(0.0)
          .top(0.0)
          .width(0.0)
          .height(0.0)
          .z_index(95)
          .pointer_events(false),
        overlay_kids,
      ),
    ],
  )
}
