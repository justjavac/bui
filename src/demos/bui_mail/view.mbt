fn area_box_style(r : Rect) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(r.x)
    .top(r.y)
    .width(r.w)
    .height(r.h)
    .bg(hex_color("#303030"))
    .overflow(@style.Overflow::Hidden)
}

fn region_box_style(r : Rect, area : Rect) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(r.x - area.x)
    .top(r.y - area.y)
    .width(r.w)
    .height(r.h)
    .overflow(@style.Overflow::Hidden)
}

fn view_area(m : Model, area : AreaRect, emit : @cmd.Emit[Msg]) -> @html.Html {
  let auid = area.uid
  let k = editor_k_for(m.tree, auid)
  let ed = area.editor
  let regs = area_regions(ed, area.rect, effective_side_on(m, ed))
  let hdr = match ed {
    EdFolders => view_folders_header(m, k, auid, emit)
    EdMessages => view_list_header(m, k, auid, emit)
    EdReader => view_reader_header(m, k, auid, emit)
  }
  let main_v = match ed {
    EdFolders => view_folders_main(m, k, emit)
    EdMessages => view_list_main(m, k, emit)
    EdReader => view_reader_main(m, k, regs.main.w, emit)
  }
  let kids : Array[@html.Html] = [
    @html.div(style=region_box_style(regs.header, area.rect), [hdr]),
    @html.div(style=region_box_style(regs.main, area.rect), [main_v]),
  ]
  match regs.toolbar {
    Some(tr) => {
      if ed == EdMessages {
        kids.push(@html.div(style=region_box_style(tr, area.rect), [view_list_toolbar(m, k, emit)]))
      }
    }
    None => ()
  }
  match regs.sidebar {
    Some(sr) => {
      let sv = match ed {
        EdFolders => view_folders_sidebar(m, k, emit)
        EdReader => view_reader_sidebar(m, k, emit)
        EdMessages => @html.nothing
      }
      kids.push(@html.div(style=region_box_style(sr, area.rect), [sv]))
    }
    None => ()
  }
  @html.div(
    style=area_box_style(area.rect),
    id="area-" + auid.to_string(),
    attrs=@html.Attrs::build().on_click(fn(_ev) { emit(Msg::SetActiveArea(auid)) }),
    kids,
  )
}

fn divider_strip(d : DividerGeom, emit : @cmd.Emit[Msg]) -> @html.Html {
  let r = if d.axis == AxV {
    @style.Style::new().absolute().left(d.bar.x - 3.0).top(d.bar.y).width(8.0).height(d.bar.h)
  } else {
    @style.Style::new().absolute().left(d.bar.x).top(d.bar.y - 3.0).width(d.bar.w).height(8.0)
  }
  let nid = d.node_id
  let axis = d.axis
  let fac = d.factor
  let pw = d.parent.w
  let ph = d.parent.h
  let attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(ev : @common.Mouse) {
      let p = pointer_pos(ev)
      emit(Msg::SplitDragStart(nid, axis, p.0, p.1, fac, pw, ph))
    }))
  @html.div(style=r, id="splitter-" + nid.to_string(), attrs=attrs, [@html.nothing])
}

fn view_screen(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let sb = screen_box(m)
  let areas = visible_areas(m)
  let (_, divs) = compute_screen_layout(m.tree, sb)
  let kids : Array[@html.Html] = []
  for a in areas {
    kids.push(view_area(m, a, emit))
  }
  if m.maximized_uid is None {
    for d in divs {
      kids.push(divider_strip(d, emit))
    }
  }
  @html.div(style=screen_style(sb.w, sb.h), id="mail-screen", kids)
}

fn view_topbar(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let acct = accounts()[m.account.clamp(min=0, max=accounts().length() - 1)]
  let srt = sort_names()[m.sort.clamp(min=0, max=sort_names().length() - 1)]
  let search_inp = @html.input(
    input_type=@html.InputType::Search,
    value=m.query,
    placeholder="Search mail",
    on_input=@cmd.Emit(fn(s : String) { emit(Msg::SearchInput(s)) }),
    id="search",
    style=search_input_style(m.search_capture || m.focus_field == "search"),
    attrs=@html.Attrs::build()
      .on_focus(fn(_ev) { emit(Msg::SearchFocus) })
      .on_blur(fn(_ev) { emit(Msg::SearchBlur) }),
  )
  let can_undo = !m.undo.is_empty() || m.outgoing is Some(_)
  @html.div(style=topbar_style(), [
    @html.div(style=brand_style(), [@html.span("BUI "), @html.b(style=brand_b_style(), "Mail")]),
    bl_menu(m, "account", acct.0, wd_fixed_style(168.0, 24.0), m.open_menu == "account", emit, emit(Msg::ToggleMenu("account"))),
    bl_button(m, "compose", "Compose", wd_fixed_style(78.0, 24.0), 0, true, emit, emit(Msg::OpenCompose("New message"))),
    bl_button(m, "layout-reset", "Reset layout", wd_fixed_style(88.0, 24.0), WD_FLAT, true, emit, emit(Msg::ResetLayout)),
    box_div(grow_style()),
    blur_wrap(wd_fixed_style(280.0, 24.0), wd_fixed_style(280.0, 24.0), m.blur_gen % 2 == 1, search_inp),
    bl_menu(m, "sort", srt, wd_fixed_style(152.0, 24.0), m.open_menu == "sort", emit, emit(Msg::ToggleMenu("sort"))),
    bl_button(m, "undo", "Undo", wd_fixed_style(62.0, 24.0), 0, can_undo, emit, emit(Msg::UndoOrUnsend)),
  ])
}

fn status_key_hint() -> @html.Html {
  let st = @style.Style::new().white_space(@style.WhiteSpace::NoWrap)
  let kst = kbd_style()
  @html.div(
    style=@style.Style::new().flex_row().align(@style.Align::Center).white_space(@style.WhiteSpace::NoWrap).shrink(0.0),
    [
      @html.kbd(style=kst, "J"),
      @html.span(style=st, " "),
      @html.kbd(style=kst, "K"),
      @html.span(style=st, " move  "),
      @html.kbd(style=kst, "E"),
      @html.span(style=st, " archive  "),
      @html.kbd(style=kst, "R"),
      @html.span(style=st, " reply  "),
      @html.kbd(style=kst, "Ctrl"),
      @html.kbd(style=kst, "Z"),
      @html.span(style=st, " undo  "),
      @html.kbd(style=kst, "N"),
      @html.span(style=st, " sidebar"),
    ],
  )
}

fn view_status(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let kids : Array[@html.Html] = []
  match m.outgoing {
    Some(o) => {
      let left = (o.send_at_s - m.now_s).max(0.0)
      let txt = "Sending “" + o.msg.subject + "” in " + @demos.fmt_fixed(left.ceil(), 0) + " s"
      kids.push(
        @html.div(
          style=toast_style(m.toast_seq, false),
          id="sending",
          [
            box_div(toast_dot_style(true)),
            @html.span(style=@style.Style::new().white_space(@style.WhiteSpace::NoWrap), txt),
            bl_progress("send-progress", (5.0 - left) / 5.0, "", wd_fixed_style(90.0, 14.0)),
            bl_button(m, "unsend", "Undo", wd_fixed_style(52.0, 20.0), 0, true, emit, emit(Msg::UndoOrUnsend)),
          ],
        ),
      )
    }
    None => {
      match m.toast {
        Some(t) => {
          let tkids : Array[@html.Html] = [
            box_div(toast_dot_style(false)),
            @html.span(style=@style.Style::new().white_space(@style.WhiteSpace::NoWrap), t.text),
          ]
          if t.can_undo {
            tkids.push(bl_button(m, "toast-undo", "Undo", wd_fixed_style(52.0, 20.0), 0, true, emit, emit(Msg::UndoOnly)))
          }
          kids.push(@html.div(style=toast_style(m.toast_seq, m.toast_anim), id="toast-" + m.undo.length().to_string(), tkids))
        }
        None => ()
      }
    }
  }
  let mut unread = 0
  for item in m.msgs {
    if item.account == m.account && item.folder == FldInbox && item.unread {
      unread = unread + 1
    }
  }
  kids.push(box_div(grow_style()))
  kids.push(status_key_hint())
  kids.push(
    @html.span(
      style=@style.Style::new().white_space(@style.WhiteSpace::NoWrap).color(hex_color("#c8c8c8")).shrink(0.0),
      unread.to_string() + " unread · " + m.sel.length().to_string() + " selected",
    ),
  )
  @html.div(style=status_style(), id="mail-status", kids)
}

fn sig_anchor_win(m : Model) -> (Double, Double) {
  let vis = visible_areas(m)
  for a in vis {
    if a.editor == EdReader {
      let x = a.rect.x + a.rect.w - 270.0
      let y = TOPBAR_H + a.rect.y + HEADER_H
      return (x, y)
    }
  }
  (m.vp_w * 0.6, TOPBAR_H + HEADER_H)
}

fn view_popups(m : Model, emit : @cmd.Emit[Msg]) -> Array[@html.Html] {
  let out : Array[@html.Html] = []
  if m.open_menu == "account" {
    let items = [("account-opt-0", accounts()[0].0), ("account-opt-1", accounts()[1].0)]
    out.push(menu_popup(m, "account-popup", items, m.account, 100.0, TOPBAR_H, 196.0, emit, fn(i) { Msg::SelectAccount(i) }))
  }
  if m.open_menu == "sort" {
    let names = sort_names()
    let items : Array[(String, String)] = []
    for i = 0; i < names.length(); i = i + 1 {
      items.push(("sort-opt-" + i.to_string(), names[i]))
    }
    let sx = m.vp_w - 8.0 - 62.0 - 8.0 - 152.0
    out.push(menu_popup(m, "sort-popup", items, m.sort, sx, TOPBAR_H, 180.0, emit, fn(i) { Msg::SelectSort(i) }))
  }
  if m.open_menu == "sig" && m.draft is Some(d) {
    let sigs = signatures()
    let items : Array[(String, String)] = []
    for i = 0; i < sigs.length(); i = i + 1 {
      items.push(("sig-opt-" + i.to_string(), sigs[i].0))
    }
    let sel = d.signature
    let anchor = sig_anchor_win(m)
    out.push(menu_popup(m, "sig-popup", items, sel, anchor.0, anchor.1, 112.0, emit, fn(i) { Msg::SelectSignature(i) }))
  }
  match m.editor_menu_uid {
    Some(uid) => {
      for a in visible_areas(m) {
        if a.uid == uid {
          let eds = [EdFolders, EdMessages, EdReader]
          let items : Array[(String, String)] = []
          let mut sel_idx = 0
          for i = 0; i < eds.length(); i = i + 1 {
            items.push(("edopt-" + uid.to_string() + "-" + i.to_string(), editor_name(eds[i])))
            if eds[i] == a.editor { sel_idx = i }
          }
          let r_win = win_of_local(a.rect)
          out.push(menu_popup(m, "editor-popup-" + uid.to_string(), items, sel_idx, r_win.x + 4.0, r_win.y + HEADER_H, 168.0, emit, fn(i) { Msg::SetAreaEditor(uid, eds[i]) }))
        }
      }
    }
    None => ()
  }
  out
}

fn view(m : Model, emit : @cmd.Emit[Msg]) -> @html.Html {
  let kids : Array[@html.Html] = [view_topbar(m, emit), view_screen(m, emit), view_status(m, emit)]
  for p in view_popups(m, emit) {
    kids.push(p)
  }
  match m.drag {
    Some(d) if d.moved => {
      let n = if int_in_array(m.sel, d.id) { m.sel.length() } else { 1 }
      let subject = match find_msg(m, d.id) {
        Some(item) => item.subject
        None => ""
      }
      let label = if n > 1 { n.to_string() + " messages" } else { subject }
      kids.push(@html.div(style=ghost_style(d.x + 12.0, d.y + 10.0), id="drag-ghost", label))
    }
    _ => ()
  }
  @html.div(
    style=shell_style(m.vp_w, m.vp_h),
    id="root",
    attrs=@html.Attrs::build()
      .tabindex(0)
      .on_click(fn(_ev) { emit(Msg::ClosePopups) })
      .on_mouse("mouseup", @cmd.Emit(fn(ev : @common.Mouse) {
        let p = pointer_pos(ev)
        emit(Msg::GlobalMouseUp(p.0, p.1))
      })),
    kids,
  )
}
