fn view_title_of(m : Model) -> String {
  match m.view {
    VwFolder(f) => folder_name(f)
    VwStarred => "Starred"
    VwUnread => "Unread"
    VwLabel(i) => if i >= 0 && i < m.labels.length() { m.labels[i].name } else { "Label" }
  }
}

fn view_list_main(m : Model, k : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let dense = m.rules.density < 0.5
  let pad_v = if dense { 2.0 } else if m.rules.density > 1.5 { 9.0 } else { 6.0 }
  let rs = rows(m)
  let kids : Array[@html.Html] = []
  if rs.is_empty() {
    kids.push(@html.div(style=empty_style(), "Nothing here. Drag a message onto a folder on the left to move it."))
  }
  for r in rs {
    let rid = r.id
    let is_sel = int_in_array(m.sel, rid)
    let is_cur = m.cursor == Some(rid)
    let top_kids : Array[@html.Html] = [@html.div(style=row_who_style(r.unread, is_cur), r.from)]
    if r.count > 1 {
      top_kids.push(@html.div(style=row_count_style(), r.count.to_string()))
    }
    if r.attach {
      top_kids.push(@html.span(style=@style.Style::new().font_size(12.0).color(hex_color("#c8c8c8")).shrink(0.0), "⎘"))
    }
    if r.flagged {
      top_kids.push(@html.span(style=@style.Style::new().font_size(12.0).color(hex_color("#e05a5a")).shrink(0.0), "⚑"))
    }
    top_kids.push(@html.div(style=row_time_style(is_cur), r.when))
    let mid_kids : Array[@html.Html] = [
      @html.div(style=row_top_style(), top_kids),
      @html.div(style=row_subj_style(r.unread, is_cur), r.subject),
    ]
    if m.rules.snippets && !dense {
      mid_kids.push(@html.div(style=row_snip_style(is_cur), r.snippet))
    }
    if r.labels != 0 {
      let chips : Array[@html.Html] = []
      for i = 0; i < m.labels.length(); i = i + 1 {
        if (r.labels & (1 << i)) != 0 {
          chips.push(@html.div(style=lchip_style(m.labels[i].color), m.labels[i].name))
        }
      }
      if !chips.is_empty() {
        mid_kids.push(@html.div(style=lchips_style(), chips))
      }
    }
    let cb = bl_check(m, aid(k, "c" + rid.to_string()), "", cb_box_style(), is_sel, emit, emit(Msg::RowCheck(rid, !is_sel)))
    let star = @html.div(
      style=star_style(r.starred),
      id=aid(k, "s" + rid.to_string()),
      attrs=@html.Attrs::build().on_click(fn(_ev) { emit(Msg::ToggleOneStar(rid)) }).stop_propagation(),
      if r.starred { "★" } else { "☆" },
    )
    let attrs = @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(ev : @common.Mouse) {
        let p = pointer_pos(ev)
        emit(Msg::RowMouseDown(rid, p.0, p.1))
      }))
      .on_click(fn(_ev) { emit(Msg::RowClicked(rid)) })
    kids.push(
      @html.div(
        style=row_style(is_sel, is_cur, pad_v),
        id=aid(k, "m" + rid.to_string()),
        attrs=attrs,
        [cb, star, box_div(row_dot_style(r.unread)), @html.div(style=row_mid_style(), mid_kids)],
      ),
    )
  }
  @html.div(style=main_style(), id=aid(k, "list"), kids)
}

fn view_list_toolbar(m : Model, k : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let sel_on = !m.sel.is_empty() || m.cursor is Some(_)
  let items = [
    ("t-archive", "Archive", "archive"),
    ("t-delete", "Delete", "delete"),
    ("t-spam", "Spam", "spam"),
    ("t-star", "Star", "star"),
    ("t-read", "Read", "read"),
    ("t-flag", "Flag", "flag"),
  ]
  let kids : Array[@html.Html] = []
  for it in items {
    kids.push(
      bl_button(
        m,
        aid(k, it.0),
        it.1,
        wd_fixed_style(68.0, 23.0),
        0,
        sel_on,
        emit,
        emit(Msg::ToolAction(it.2)),
      ),
    )
  }
  @html.div(style=tools_style(), kids)
}

fn view_list_header(m : Model, k : Int, uid : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let count_txt = rows(m).length().to_string() + " conversations"
  @html.div(style=hdr_style(), [
    bl_flat_button(m, "ed-btn-" + uid.to_string(), editor_glyph(EdMessages), wd_fixed_style(18.0, 20.0), emit, emit(Msg::ToggleEditorMenu(uid))),
    @html.div(style=hdr_title_style(), view_title_of(m)),
    @html.small(style=@style.Style::new().font_size(11.0).color(hex_color("#b8b8b8")).white_space(@style.WhiteSpace::NoWrap).shrink(0.0), count_txt),
    box_div(grow_style()),
    bl_button(m, aid(k, "split"), "Split", wd_fixed_style(40.0, 20.0), 0, true, emit, emit(Msg::SplitArea(uid, AxH))),
    bl_button(m, aid(k, "join"), "Join", wd_fixed_style(36.0, 20.0), 0, true, emit, emit(Msg::JoinArea(uid))),
    bl_button(m, aid(k, "max"), "Maximize", wd_fixed_style(64.0, 20.0), if m.maximized_uid == Some(uid) { @kit.WS_SELECTED } else { 0 }, true, emit, emit(Msg::ToggleMaximize(uid))),
  ])
}
