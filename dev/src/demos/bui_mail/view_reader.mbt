fn blur_wrap(outer : @style.Style, inner : @style.Style, twist : Bool, child : @html.Html) -> @html.Html {
  if twist {
    @html.div(style=outer, [@html.div(style=inner, [child])])
  } else {
    @html.div(style=outer, [child])
  }
}

fn utf8_byte_len(s : String) -> Int {
  let mut n = 0
  for c in s {
    let v = c.to_int()
    if v < 128 {
      n = n + 1
    } else if v < 2048 {
      n = n + 2
    } else if v < 65536 {
      n = n + 3
    } else {
      n = n + 4
    }
  }
  n
}

fn compose_text_line(
  field_name : String,
  label_txt : String,
  value : String,
  blur_gen : Int,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let inp = @html.input(
    input_type=@html.InputType::Text,
    value=value,
    id=field_name,
    style=text_input_style(),
    on_input=@cmd.Emit(fn(s : String) { emit(Msg::ComposeFieldInput(field_name, s)) }),
    attrs=@html.Attrs::build()
      .on_focus(fn(_ev) { emit(Msg::ComposeFieldFocus(field_name)) })
      .on_blur(fn(_ev) { emit(Msg::ComposeFieldBlur(field_name)) }),
  )
  @html.div(style=compose_line_style(), [
    @html.div(style=compose_label_style(), label_txt),
    blur_wrap(grow_style().height(26.0), grow_style().height(26.0), blur_gen % 2 == 1, inp),
  ])
}

fn compose_main(m : Model, k : Int, d : Draft, emit : @cmd.Emit[Msg]) -> @html.Html {
  let kids : Array[@html.Html] = [
    compose_text_line(aid(k, "to"), "To", d.to, m.blur_gen, emit),
    compose_text_line(aid(k, "cc"), "Cc", d.cc, m.blur_gen, emit),
    compose_text_line(aid(k, "subject"), "Subject", d.subject, m.blur_gen, emit),
  ]
  let body_inp = @html.textarea(
    value=d.body,
    id=aid(k, "body" + d.rev.to_string()),
    style=body_input_style(),
    on_input=@cmd.Emit(fn(s : String) { emit(Msg::ComposeFieldInput("body", s)) }),
    attrs=@html.Attrs::build()
      .on_focus(fn(_ev) { emit(Msg::ComposeFieldFocus("body")) })
      .on_blur(fn(_ev) { emit(Msg::ComposeFieldBlur("body")) }),
    [@html.nothing],
  )
  kids.push(blur_wrap(@style.Style::new().width_dim(@style.Dim::pct(100.0)).height(260.0).shrink(0.0), @style.Style::new().width_dim(@style.Dim::pct(100.0)).height(260.0).shrink(0.0), m.blur_gen % 2 == 1, body_inp))
  for i = 0; i < d.files.length(); i = i + 1 {
    let f = d.files[i]
    let p = upload_progress(f, m.now_s)
    let info = if p >= 1.0 { f.kb.to_string() + " KB" } else { @demos.fmt_fixed(p * 100.0, 0) + "%" }
    kids.push(
      @html.div(style=compose_file_style(), [
        @html.div(style=compose_file_name_style(), "⎘ " + f.name),
        bl_progress(aid(k, "up" + i.to_string()), p, "", wd_fixed_style(160.0, 16.0)),
        @html.div(style=compose_file_info_style(), info),
      ]),
    )
  }
  kids.push(
    @html.div(
      style=@style.Style::new().font_size(11.0).color(hex_color("#8f8f8f")).margin(@style.Edge::trbl(8.0, 0.0, 0.0, 62.0)).shrink(0.0),
      "Sends after 5 s — Undo in the status bar brings the draft back.",
    ),
  )
  @html.div(style=compose_style(), kids)
}

fn view_reader_main(m : Model, k : Int, main_w : Double, emit : @cmd.Emit[Msg]) -> @html.Html {
  match m.draft {
    Some(d) => compose_main(m, k, d, emit)
    None => {
      let ritems = reader_items(m)
      let n = ritems.length()
      if n == 0 {
        return @html.div(style=read_style(), [@html.div(style=empty_style(), "Pick a message. J and K walk the list.")])
      }
      let head = ritems[n - 1]
      let kids : Array[@html.Html] = [@html.h1(style=read_h1_style(), head.subject)]
      let hdr_w = (main_w - 42.0).max(80.0)
      for i = 0; i < n; i = i + 1 {
        let item = ritems[i]
        let default_open = panel_default_open(m, item, i, n)
        let open = panel_is_open(m, item.id, default_open)
        let panel_kids : Array[@html.Html] = [
          conversation_panel_header(aid(k, "p" + item.id.to_string()), item, hdr_w, open, m, emit),
        ]
        if open {
          panel_kids.push(@html.div(style=msg_body_style(), item.body))
          if !item.attachments.is_empty() {
            let atts : Array[@html.Html] = []
            for a in item.attachments {
              atts.push(
                @html.div(style=att_style(), [
                  @html.span("⎘"),
                  @html.span(a.0),
                  @html.small(style=att_small_style(), a.1.to_string() + " KB"),
                ]),
              )
            }
            panel_kids.push(@html.div(style=att_wrap_style(), atts))
          }
        }
        kids.push(@html.div(style=msg_style(), panel_kids))
      }
      @html.div(style=read_style(), kids)
    }
  }
}

fn view_compose_header(m : Model, k : Int, d : Draft, uid : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let sig_idx = d.signature.clamp(min=0, max=signatures().length() - 1)
  @html.div(style=hdr_style(), [
    bl_flat_button(m, "ed-btn-" + uid.to_string(), editor_glyph(EdReader), wd_fixed_style(18.0, 20.0), emit, emit(Msg::ToggleEditorMenu(uid))),
    @html.div(style=hdr_title_style(), d.kind),
    box_div(grow_style()),
    @html.small(style=@style.Style::new().font_size(11.0).color(hex_color("#b8b8b8")).white_space(@style.WhiteSpace::NoWrap).shrink(0.0), "Signature"),
    bl_menu(m, aid(k, "sig"), signatures()[sig_idx].0, wd_fixed_style(92.0, 20.0), m.open_menu == "sig", emit, emit(Msg::ToggleMenu("sig"))),
    bl_button(m, aid(k, "attach"), "Attach", wd_fixed_style(54.0, 20.0), 0, true, emit, emit(Msg::AttachFile)),
    bl_button(m, aid(k, "discard"), "Discard", wd_fixed_style(58.0, 20.0), 0, true, emit, emit(Msg::DiscardDraft)),
    bl_button(m, aid(k, "send"), "Send", wd_fixed_style(48.0, 20.0), 0, true, emit, emit(Msg::SendDraft)),
  ])
}

fn view_reader_header(m : Model, k : Int, uid : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  match m.draft {
    Some(d) => view_compose_header(m, k, d, uid, emit)
    None =>
      @html.div(style=hdr_style(), [
        bl_flat_button(m, "ed-btn-" + uid.to_string(), editor_glyph(EdReader), wd_fixed_style(18.0, 20.0), emit, emit(Msg::ToggleEditorMenu(uid))),
        bl_button(m, aid(k, "reply"), "Reply", wd_fixed_style(50.0, 20.0), 0, true, emit, emit(Msg::OpenCompose("Reply"))),
        bl_button(m, aid(k, "reply-all"), "Reply all", wd_fixed_style(64.0, 20.0), 0, true, emit, emit(Msg::OpenCompose("Reply all"))),
        bl_button(m, aid(k, "forward"), "Forward", wd_fixed_style(62.0, 20.0), 0, true, emit, emit(Msg::OpenCompose("Forward"))),
        box_div(grow_style()),
        bl_toggle(m, aid(k, "reader-side"), "Properties", wd_fixed_style(74.0, 20.0), m.sides.1, true, emit, emit(Msg::ToggleReaderSide)),
        bl_button(m, "rsplit-" + uid.to_string(), "Split", wd_fixed_style(38.0, 20.0), 0, true, emit, emit(Msg::SplitArea(uid, AxH))),
        bl_button(m, "rjoin-" + uid.to_string(), "Join", wd_fixed_style(34.0, 20.0), 0, true, emit, emit(Msg::JoinArea(uid))),
        bl_button(m, aid(k, "rmax"), "Maximize", wd_fixed_style(64.0, 20.0), if m.maximized_uid == Some(uid) { @kit.WS_SELECTED } else { 0 }, true, emit, emit(Msg::ToggleMaximize(uid))),
      ])
  }
}

fn view_reader_sidebar(m : Model, k : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let ritems = reader_items(m)
  if ritems.is_empty() {
    return @html.div(style=side_style(), [@html.div(style=side_h4_style(), "No message selected.")])
  }
  let item = ritems[ritems.length() - 1]
  let id = item.id
  let mut att_kb = 0
  for a in item.attachments { att_kb = att_kb + a.1 }
  let size_kb = 3 + utf8_byte_len(item.body) / 40 + att_kb
  let av_style = @style.Style::new()
    .width(26.0)
    .height(26.0)
    .radius(13.0)
    .bg(hex_color(tint_hex(item.from)))
    .color(@style.Color::rgb(255, 255, 255))
    .font_weight(700.0)
    .font_size(12.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .shrink(0.0)
  let av_block = @html.div(style=av_style, first_char_of(item.from))
  let av_row = @html.div(style=labelrow_style(), [
    av_block,
    @html.div(style=grow_style(), [@html.div(style=@style.Style::new().font_weight(600.0), item.from), @html.small(style=att_small_style(), item.addr)]),
  ])
  let kids : Array[@html.Html] = [
    @html.h4(style=side_h4_style(), "Message"),
    av_row,
    kv_row("Date", when_str(item.age)),
    kv_row("Size", size_kb.to_string() + " KB"),
    kv_row("In conversation", ritems.length().to_string()),
    @html.h4(style=side_h4_style(), "Labels"),
  ]
  let side_w = (sidebar_size(EdReader) - 16.0).max(80.0)
  for i = 0; i < m.labels.length(); i = i + 1 {
    let on = (item.labels & (1 << i)) != 0
    let label = m.labels[i]
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_check(m, aid(k, "ml" + i.to_string()), "", cb_box_style(), on, emit, emit(Msg::ToggleLabelOnMsg(id, i, !on))),
        box_div(chip_style(label.color)),
        @html.div(style=folder_name_style(), label.name),
      ]),
    )
  }
  kids.push(@html.h4(style=side_h4_style(), "Importance"))
  let imps = [(0, "Low"), (1, "Normal"), (2, "High")]
  for pair in imps {
    let v = pair.0
    kids.push(
      @html.div(style=labelrow_style(), [
        bl_radio(m, aid(k, "imp" + v.to_string()), pair.1, wd_fixed_style(side_w, 21.0), item.importance == v, emit, emit(Msg::SetImportance(id, v))),
      ]),
    )
  }
  kids.push(@html.h4(style=side_h4_style(), "Move to"))
  kids.push(
    bl_menu(m, aid(k, "moveto"), folder_name(item.folder), wd_fixed_style(side_w, 22.0), m.open_menu == "moveto", emit, emit(Msg::ToggleMenu("moveto"))),
  )
  if m.open_menu == "moveto" {
    kids.push(inline_folder_menu(m, id, item.folder, side_w, emit))
  }
  @html.div(style=side_style(), kids)
}
