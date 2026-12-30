// Editor bodies for Channels (rail, channel list, me), Chat (messages, composer,
// thread sidebar), Voice, Members and Settings.

fn mini_person_row(
  name : String,
  color : String,
  s : Double,
  ring_hex : String
) -> @html.Html {
  @html.div(style=voiceppl_row_style(s), [
    avatar_view(av_voice_row_style(color, s), s, initial_upper(name), None, ring_hex),
    @html.text(name),
  ])
}

fn rail_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  w : Double,
  h : Double,
  k : Int
) -> @html.Html {
  let s = m.settings.scale
  let kids : Array[@html.Html] = []
  for i = 0; i < m.servers.length(); i = i + 1 {
    let srv = m.servers[i]
    let mut unread = 0
    let mut mentions = 0
    for ch in srv.channels {
      unread = unread + ch.unread
      mentions = mentions + ch.mentions
    }
    let on = i == m.active.0
    let bg_hex = srv_bg_hex(srv.color, on)
    let pip_node : @html.Html = if on || unread > 0 {
      @html.div(style=pip_style(s, on), [@html.nothing])
    } else {
      @html.nothing
    }
    let badge_node : @html.Html = if mentions > 0 {
      let bst = if m.now_s > 0.05 {
        badge_style(s).animation(pop_badge_anim())
      } else {
        badge_style(s)
      }
      @html.div(style=bst, mentions.to_string())
    } else {
      @html.nothing
    }
    let idx = i
    let attrs = @html.Attrs::build()
      .on_click(fn(_e) { emit(Msg::SelectServer(idx)) })
      .set_str("aria-label", srv.name)
    kids.push(
      @html.div(
        id=area_id("srv\{i}", k),
        style=srv_style(s, on).bg(hex_col(bg_hex)),
        attrs=attrs,
        [@html.text(srv.glyph), pip_node, badge_node],
      ),
    )
  }
  @html.div(style=rail_style(w, h, s), kids)
}

fn channel_row(
  m : Model,
  emit : @cmd.Emit[Msg],
  server_idx : Int,
  ci : Int,
  k : Int
) -> @html.Html {
  let s = m.settings.scale
  let ch = get_channel(m, server_idx, ci)
  let at = (server_idx, ci)
  let on = at == m.active
  let men_node : @html.Html = if ch.mentions > 0 {
    @html.div(style=chan_men_style(s), ch.mentions.to_string())
  } else {
    @html.nothing
  }
  let ic_node : @html.Html = if ch.kind == ChanKind::VoiceKind {
    icon_canvas(
      "cic-" + area_id("ch\{server_idx}-\{ci}", k),
      "speaker",
      @style.Style::new().width(16.0 * s).height(16.0 * s).shrink(0.0),
    )
  } else {
    @html.div(style=chan_ic_style(s), "#")
  }
  @html.div(
    id=area_id("ch\{server_idx}-\{ci}", k),
    style=chan_style(s, on, ch.unread > 0),
    attrs=@html.Attrs::build().on_click(fn(_e) {
      emit(Msg::OpenChannel(server_idx, ci))
    }),
    [
      ic_node,
      @html.div(
        style=@style.Style::new()
          .white_space(@style.WhiteSpace::NoWrap)
          .line_height(1.2)
          .shrink(0.0),
        ch.name,
      ),
      men_node,
    ],
  )
}

fn cat_block(
  m : Model,
  emit : @cmd.Emit[Msg],
  server_idx : Int,
  cat : String,
  w : Double,
  k : Int
) -> @html.Html {
  let s = m.settings.scale
  let open_flag = !is_cat_folded(m, server_idx, cat)
  let rows : Array[@html.Html] = []
  let srv = m.servers[server_idx]
  for i = 0; i < srv.channels.length(); i = i + 1 {
    let ch = srv.channels[i]
    if ch.category == cat {
      rows.push(channel_row(m, emit, server_idx, i, k))
      if ch.kind == ChanKind::VoiceKind && !ch.voice.is_empty() {
        let ppl : Array[@html.Html] = []
        for mi in ch.voice {
          let mb = m.members[mi]
          ppl.push(mini_person_row(mb.name, mb.color, s, "#303030"))
        }
        if m.in_voice == Some((server_idx, i)) {
          let me = m.members[0]
          ppl.push(mini_person_row(me.name, me.color, s, "#303030"))
        }
        rows.push(@html.div(style=voiceppl_style(s).flex_col(), ppl))
      }
    }
  }
  let body_slot : @html.Html = if open_flag {
    @html.div(style=@style.Style::new().flex_col(), rows)
  } else {
    @html.nothing
  }
  @html.div(style=@style.Style::new().flex_col(), [
    @html.div(
      id=area_id("cat-\{server_idx}-\{cat}", k),
      style=@style.Style::new()
        .flex_row()
        .align(@style.Align::Center)
        .gap(2.0 * s)
        .width(w)
        .height(24.0 * s)
        .border_box()
        .hover(@style.Style::new().bg(sc(0x363636))),
      attrs=@html.Attrs::build().on_click(fn(_e) {
        emit(Msg::ToggleCat(server_idx, cat))
      }),
      [
        warrow(
          "catarr-" + area_id("cat-\{server_idx}-\{cat}", k),
          open_flag,
          14.0 * s,
        ),
        @html.div(
          style=cat_summary_style(s).pointer_events(false),
          cat.to_upper(),
        ),
      ],
    ),
    body_slot,
  ])
}

fn channel_list_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  w : Double,
  h : Double,
  k : Int
) -> @html.Html {
  let s = m.settings.scale
  let si = m.active.0.clamp(min=0, max=m.servers.length() - 1)
  let srv = m.servers[si]
  let cats : Array[String] = []
  for ch in srv.channels {
    if !cats.contains(ch.category) {
      cats.push(ch.category)
    }
  }
  let inner : Array[@html.Html] = [
    @html.div(style=srvname_style(s), srv.name),
  ]
  for cat in cats {
    inner.push(cat_block(m, emit, si, cat, w, k))
  }
  let lines_box = @html.div(
    style=@style.Style::new().width(w).shrink(0.0),
    inner,
  )
  @html.div(style=main_style(w, h, true), [
    @html.div(
      style=scroll_style(w),
      attrs=@html.Attrs::build().set_str("data-stick", "channels"),
      [lines_box],
    ),
  ])
}

fn me_panel_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  w : Double,
  h : Double,
  k : Int
) -> @html.Html {
  let s = m.settings.scale
  let me = m.members[0]
  let gear = wbtn(
    @kit.WIDGET_TOGGLE,
    m,
    emit,
    area_id("gear", k),
    "Settings",
    wd_btn_style(74.0 * s, 28.0 * s),
    if m.show_settings { @kit.WS_SELECTED } else { 0 },
    emit(Msg::ToggleGear),
  )
  @html.div(style=me_style(w, h, s), [
    avatar_view(
      av_style(me.color, s, true),
      s,
      initial_upper(me.name),
      Some(status_hex(me.status)),
      "#262626",
    ),
    @html.div(style=me_who_style(), [
      @html.div(id=area_id("mename", k), style=me_who_name_style(me.color, s), me.name),
      @html.div(style=me_who_small_style(s), status_name(me.status)),
    ]),
    gear,
  ])
}

// ---- messages ---------------------------------------------------------------

fn quote_block(
  orig : Line,
  m : Model,
  s : Double,
  max_w : Double
) -> @html.Html {
  let om = m.members[orig.author]
  @html.div(style=quote_style(s), [
    @html.div(style=quote_bracket_style(s), [@html.nothing]),
    @html.div(
      style=@style.Style::new()
        .color(hex_col(om.color))
        .font_size(11.9 * s)
        .font_weight(600.0)
        .shrink(0.0)
        .line_height(1.2),
      "@" + om.name,
    ),
    @html.div(
      style=@style.Style::new()
        .color(sc(0xb9bbbe))
        .font_size(11.9 * s)
        .max_width(max_w)
        .white_space(@style.WhiteSpace::NoWrap)
        .overflow(@style.Overflow::Hidden)
        .text_overflow(@style.TextOverflow::Ellipsis)
        .line_height(1.2),
      take_chars(orig.text, 60),
    ),
  ])
}

fn message_body(
  m : Model,
  emit : @cmd.Emit[Msg],
  area_key : Int,
  at : (Int, Int),
  ch : Channel,
  l : Line,
  new_group : Bool,
  k : Int,
  max_txt_w : Double
) -> @html.Html {
  let s = m.settings.scale
  let stg = m.settings
  let lid = l.id
  let mb = m.members[l.author]
  let quote_slot : @html.Html = match l.reply_to {
    Some(rid) =>
      match find_top_line(ch.lines, rid) {
        Some(orig) => quote_block(orig, m, s, max_txt_w)
        None => @html.nothing
      }
    None => @html.nothing
  }
  let head_slot : @html.Html = if new_group || stg.compact {
    let id_node : @html.Html = if stg.show_ids {
      @html.span(style=idtag_style(s), "#" + lid.to_string())
    } else {
      @html.nothing
    }
    @html.div(
      style=@style.Style::new()
        .flex_row()
        .align(@style.Align::Center)
        .white_space(@style.WhiteSpace::NoWrap),
      [
        @html.div(style=author_style(mb.color, s), mb.name),
        @html.div(style=ts_style(s), hhmm(l.at)),
        id_node,
      ],
    )
  } else {
    @html.nothing
  }
  let txt_node = message_text_view(l.text, s, max_txt_w)
  let reacts_slot : @html.Html = if !l.reactions.is_empty() {
    let rkids : Array[@html.Html] = []
    for j = 0; j < l.reactions.length(); j = j + 1 {
      let r = l.reactions[j]
      let em = r.emoji
      rkids.push(
        @html.div(
          id=area_id("re\{lid}-\{j}", k),
          style=re_style(m, s, r.mine),
          attrs=@html.Attrs::build().on_click(fn(_e) {
            emit(Msg::ReactLine(area_key, at, lid, em))
          }),
          [
            icon_canvas(
              "ri-" + area_id("re\{lid}-\{j}", k),
              r.emoji,
              @style.Style::new().width(15.0 * s).height(15.0 * s).shrink(0.0),
            ),
            @html.span(style=@style.Style::new().line_height(1.2), r.count.to_string()),
          ],
        ),
      )
    }
    @html.div(style=reacts_style(s), rkids)
  } else {
    @html.nothing
  }
  let picker_slot : @html.Html = if m.picker == Some(lid) {
    let pkids : Array[@html.Html] = []
    let ems = emoji_list()
    for j = 0; j < ems.length(); j = j + 1 {
      let em = ems[j]
      pkids.push(
        wpick_btn(
          m,
          emit,
          area_id("pick\{lid}-\{j}", k),
          em,
          wd_btn_style(36.0 * s, 30.0 * s),
          emit(Msg::ReactLine(area_key, at, lid, em)),
        ),
      )
    }
    @html.div(style=picker_style(s), pkids)
  } else {
    @html.nothing
  }
  let th_slot : @html.Html = if !l.thread.is_empty() {
    let n = l.thread.length()
    let label = n.to_string() + (if n == 1 { " reply ›" } else { " replies ›" })
    @html.div(
      id=area_id("th\{lid}", k),
      style=threadlink_style(m, s),
      attrs=@html.Attrs::build().on_click(fn(_e) {
        emit(Msg::OpenThread(area_key, lid))
      }),
      label,
    )
  } else {
    @html.nothing
  }
  @html.div(style=@style.Style::new().min_width(0.0), [
    quote_slot, head_slot, txt_node, reacts_slot, picker_slot, th_slot,
  ])
}

fn chat_main_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  area_key : Int,
  at : (Int, Int),
  k : Int,
  w : Double,
  h : Double
) -> @html.Html {
  let s = m.settings.scale
  let stg = m.settings
  let ch = get_channel(m, at.0, at.1)
  let scroll_h = (h - 22.0 * s).max(40.0)
  let n = ch.lines.length()
  let (start, end) = chat_slice(m, ch, area_key, w, scroll_h)
  let items : Array[@html.Html] = []
  if start == 0 && n > 0 {
    items.push(
      @html.div(style=day_style(s), [
        @html.div(style=day_line_style(s), [@html.nothing]),
        @html.div(style=@style.Style::new().line_height(1.2).shrink(0.0), "Today"),
        @html.div(style=day_line_style(s), [@html.nothing]),
      ]),
    )
  }
  for i = start; i < end; i = i + 1 {
    let l = ch.lines[i]
    let lid = l.id
    let prev : Line? = if i > 0 { Some(ch.lines[i - 1]) } else { None }
    let ng = is_new_group(prev, l)
    let in_group = ng && !stg.compact
    let mb = m.members[l.author]
    let max_txt_w = ln_content_w(w, stg.compact, in_group, s)
    let body = message_body(m, emit, area_key, at, ch, l, ng, k, max_txt_w)
    let acts = @html.div(style=acts_style(s, m.hover_line == Some(lid)), [
      wbtn(
        @kit.WIDGET_BUTTON,
        m,
        emit,
        area_id("react\{lid}", k),
        "☺+",
        wd_btn_style(30.0 * s, 22.0 * s),
        WD_FLAT,
        emit(Msg::TogglePicker(area_key, lid)),
      ),
      wbtn(
        @kit.WIDGET_BUTTON,
        m,
        emit,
        area_id("rep\{lid}", k),
        "Reply",
        wd_btn_style(48.0 * s, 22.0 * s),
        WD_FLAT,
        emit(Msg::ReplyTo(area_key, lid)),
      ),
      wbtn(
        @kit.WIDGET_BUTTON,
        m,
        emit,
        area_id("thr\{lid}", k),
        "Thread",
        wd_btn_style(54.0 * s, 22.0 * s),
        WD_FLAT,
        emit(Msg::OpenThread(area_key, lid)),
      ),
    ])
    let ln_attrs = @html.Attrs::build()
      .on_mouseenter(fn(_e) { emit(Msg::LineEnter(lid)) })
      .on_mouseleave(fn(_e) { emit(Msg::LineLeave(lid)) })
    if in_group {
      let av = if stg.avatars {
        avatar_view(
          av_style(mb.color, s, false),
          s,
          initial_upper(mb.name),
          if l.author != 0 { Some(status_hex(mb.status)) } else { None },
          "#303030",
          id=area_id("av\{lid}", k),
        )
      } else {
        @html.div(
          style=@style.Style::new().width(36.0 * s).shrink(0.0),
          [@html.nothing],
        )
      }
      let inner_w = ln_w_for(w, s, true)
      items.push(
        @html.div(style=grp_style(s, false), [
          av,
          @html.div(
            style=grow_style().relative(),
            [
              @html.div(
                id=area_id("l\{lid}", k),
                style=ln_style(s, false, true, inner_w),
                attrs=ln_attrs,
                [body, acts],
              ),
            ],
          ),
        ]),
      )
    } else {
      let ln_w = ln_w_for(w, s, false)
      items.push(
        @html.div(
          id=area_id("l\{lid}", k),
          style=ln_style(s, stg.compact, false, ln_w),
          attrs=ln_attrs,
          [body, acts],
        ),
      )
    }
  }
  let base_ls = lines_style(w, s).max_height(scroll_h)
  let ls = if start == 0 && end == n {
    base_ls
  } else {
    base_ls.absolute().left(0.0).bottom(0.0)
  }
  let lines_div = @html.div(style=ls, items)
  let sb_node : @html.Html = if start > 0 || end < n {
    let vis = (end - start).to_double().max(1.0)
    let thumb_h = (scroll_h * vis / n.to_double()).max(24.0 * s).min(scroll_h)
    let denom = (n - (end - start)).max(1).to_double()
    let frac = (start.to_double() / denom).clamp(min=0.0, max=1.0)
    @html.div(
      style=@style.Style::new()
        .absolute()
        .right(2.0 * s)
        .top((scroll_h - thumb_h) * frac)
        .width(4.0 * s)
        .height(thumb_h)
        .radius(2.0 * s)
        .bg(sc(0x5a5e66))
        .pointer_events(false)
        .z_index(8),
      [@html.nothing],
    )
  } else {
    @html.nothing
  }
  let scroll_div = @html.div(
    id=area_id("scroll\{at.0}-\{at.1}", k),
    style=@style.Style::new()
      .relative()
      .width(w)
      .height(scroll_h)
      .overflow(@style.Overflow::Hidden)
      .shrink(0.0)
      .grow(0.0),
    attrs=@html.Attrs::build()
      .set_str("data-stick", "always")
      .on_wheel(fn(ev) {
        match ev {
          @html.ScrollData(sd) => emit(Msg::ChatWheel(area_key, sd.offset_pos().y))
          _ => @cmd.none
        }
      }),
    [lines_div, sb_node],
  )
  let typing_node : @html.Html = match typing_label(m, at, m.now_s) {
    Some(label) =>
      @html.div(style=typing_style(w, s), [
        @html.div(style=typing_dot_style(s, 0), [@html.nothing]),
        @html.div(style=typing_dot_style(s, 1), [@html.nothing]),
        @html.div(style=typing_dot_style(s, 2), [@html.nothing]),
        @html.div(style=@style.Style::new().line_height(1.2), label),
      ])
    None =>
      @html.div(style=typing_style(w, s), [
        @html.nothing, @html.nothing, @html.nothing, @html.nothing,
      ])
  }
  @html.div(
    id=area_id("lines", k),
    style=main_style(w, h, true),
    attrs=@html.Attrs::build().on_mouse(
      "mousedown",
      @cmd.Emit(fn(_ev : @common.Mouse) { emit(Msg::AreaDown(area_key)) }),
    ),
    [scroll_div, typing_node],
  )
}

fn composer_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  area_key : Int,
  at : (Int, Int),
  k : Int,
  w : Double,
  h : Double
) -> @html.Html {
  let s = m.settings.scale
  let ch = get_channel(m, at.0, at.1)
  let rbar : @html.Html = if has_replybar(m, at) {
    match reply_info(m) {
      Some(pair) =>
        @html.div(style=replybar_style(s), [
          @html.text("Replying to"),
          @html.div(style=replybar_b_style(s), pair.1),
          wbtn(
            @kit.WIDGET_BUTTON,
            m,
            emit,
            area_id("cancel-reply", k),
            "×",
            wd_btn_style(28.0 * s, 20.0 * s),
            WD_FLAT,
            emit(Msg::CancelReply),
          ),
        ])
      None => @html.nothing
    }
  } else {
    @html.nothing
  }
  let fkey = composer_field_key(area_key)
  let input_id = area_id("compose" + m.sent.to_string(), k)
  let input_w = (w - 24.0 * s - 64.0 * s - 8.0 * s).max(60.0)
  let input = @html.input(
    input_type=@html.InputType::Text,
    id=input_id,
    value=lookup_int_str(m.drafts, area_key),
    placeholder="Message #" + ch.name + "  (Enter sends)",
    style=text_input_style(input_w, 30.0 * s, s).shrink(0.0),
    on_input=@cmd.Emit(fn(t : String) { emit(Msg::ComposerInput(area_key, fkey, t)) }),
    on_change=@cmd.Emit(fn(t : String) {
      emit(Msg::ComposerSubmit(area_key, fkey, t))
    }),
    attrs=@html.Attrs::build()
      .on_focus(fn(_e) { emit(Msg::ComposerFocus(area_key, fkey)) })
      .on_blur(fn(_e) { emit(Msg::TextFieldBlur(fkey)) }),
  )
  let send_btn = wbtn(
    @kit.WIDGET_BUTTON,
    m,
    emit,
    area_id("sendmsg", k),
    "Send",
    wd_btn_style(64.0 * s, 30.0 * s),
    0,
    emit(Msg::ComposerSendClick(area_key)),
  )
  let row_w = (w - 24.0 * s).max(80.0)
  let row = @html.div(
    style=@style.Style::new()
      .flex_row()
      .align(@style.Align::Center)
      .gap(8.0 * s)
      .width(row_w)
      .shrink(0.0),
    [input, send_btn],
  )
  @html.div(style=composer_style(w, h, s), [rbar, row])
}

fn thread_sidebar_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  _area_key : Int,
  _at : (Int, Int),
  k : Int,
  parent : Line,
  w : Double,
  h : Double
) -> @html.Html {
  let s = m.settings.scale
  let pm = m.members[parent.author]
  let text_w = (w - 60.0 * s).max(80.0)
  let kids : Array[@html.Html] = []
  let p_body = @html.div(style=grow_style(), [
    @html.div(style=author_style(pm.color, s), pm.name),
    message_text_view(parent.text, s, text_w),
  ])
  kids.push(
    @html.div(style=grp_style(s, false), [
      avatar_view(
        av_style(pm.color, s, true),
        s,
        initial_upper(pm.name),
        None,
        "#2b2b2b",
      ),
      p_body,
    ]),
  )
  for r in parent.thread {
    let rm = m.members[r.author]
    let r_head = @html.div(
      style=@style.Style::new()
        .flex_row()
        .align(@style.Align::Center)
        .gap(6.0 * s),
      [
        @html.div(style=author_style(rm.color, s).margin(Edge::zero()), rm.name),
        @html.div(style=ts_style(s), hhmm(r.at)),
      ],
    )
    kids.push(
      @html.div(style=grp_style(s, true), [
        avatar_view(
          av_style(rm.color, s, true),
          s,
          initial_upper(rm.name),
          None,
          "#2b2b2b",
        ),
        @html.div(style=grow_style(), [
          r_head,
          message_text_view(r.text, s, text_w),
        ]),
      ]),
    )
  }
  let body_scroll = @html.div(
    style=@style.Style::new()
      .width(w)
      .grow(1.0)
      .shrink(1.0)
      .basis(@style.Dim::px(0.0))
      .min_height(0.0)
      .overflow(@style.Overflow::Hidden),
    kids,
  )
  let note = @html.div(
    style=@style.Style::new().padding(@style.Edge::all(8.0 * s)).shrink(0.0).border_box(),
    [
      @html.div(
        style=ts_style(s).white_space(@style.WhiteSpace::Normal),
        "Replies go in the thread while it is open.",
      ),
    ],
  )
  @html.div(style=thread_style(w, h), [
    @html.div(style=thread_th_style(w, s), [
      @html.div(style=@style.Style::new().font_weight(700.0).font_size(14.0 * s), "Thread"),
      @html.div(style=grow_style(), [@html.nothing]),
      wbtn(
        @kit.WIDGET_BUTTON,
        m,
        emit,
        area_id("close-thread", k),
        "Close",
        wd_btn_style(60.0 * s, 22.0 * s),
        0,
        emit(Msg::CloseThread),
      ),
    ]),
    body_scroll,
    note,
  ])
}

// ---- voice ------------------------------------------------------------------

fn voice_main_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  at : (Int, Int),
  k : Int,
  w : Double,
  h : Double
) -> @html.Html {
  let s = m.settings.scale
  let ch = get_channel(m, at.0, at.1)
  let joined = m.in_voice == Some(at)
  let people : Array[Int] = []
  if joined {
    people.push(0)
  }
  for p in ch.voice {
    people.push(p)
  }
  let grid_kids : Array[@html.Html] = []
  if people.is_empty() {
    grid_kids.push(
      @html.div(
        style=plain_text_style(0x8e9297, s),
        "No one is here yet. Join to start talking.",
      ),
    )
  }
  let inner_w = (w - 36.0 * s).max(120.0)
  let cols = (inner_w / (212.0 * s)).to_int().max(1)
  let card_w = (inner_w - (cols - 1).to_double() * 12.0 * s) /
    cols.to_double() -
    2.0
  for m_idx in people {
    let mb = m.members[m_idx]
    let lvl = voice_level(m_idx, mb.volume, m.muted, m.deafened, m.now_s)
    let speaking = lvl > 0.25
    let vol_row : @html.Html = if m_idx != 0 {
      @html.div(
        style=@style.Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(6.0 * s),
        [
          @html.div(
            style=@style.Style::new()
              .color(sc(0x8e9297))
              .font_size(11.0 * s)
              .line_height(1.2)
              .shrink(0.0),
            mb.role,
          ),
          @demos.range_input(
            mb.volume,
            0.0,
            2.0,
            0.05,
            fn(v : Double) { emit(Msg::SetVolume(m_idx, v)) },
            id=area_id("vol\{m_idx}", k),
            style=range_island_style(100.0),
          ),
        ],
      )
    } else {
      @html.nothing
    }
    grid_kids.push(
      @html.div(
        id=area_id("v\{m_idx}", k),
        style=vcard_style(s, card_w.max(120.0), speaking),
        [
          avatar_view(vcard_av_style(mb.color, s), s, initial_upper(mb.name), None, "#232323"),
          @html.div(
            style=@style.Style::new()
              .font_weight(700.0)
              .font_size(14.0 * s)
              .color(sc(0xf0f0f0))
              .line_height(1.2),
            mb.name,
          ),
          voice_meter_canvas(
            "meter-" + area_id("v\{m_idx}", k),
            m_idx,
            mb.volume,
            m.muted,
            m.deafened,
            meter_style(s),
          ),
          vol_row,
        ],
      ),
    )
  }
  let status_node = if joined {
    @html.span(style=vctl_live_style(s), "● Voice connected")
  } else {
    @html.span(style=plain_text_style(0xb9bbbe, s), "Not connected")
  }
  let ctl_h = 44.0 * s
  let ctl = @html.div(style=vctl_style(w, ctl_h, s), [
    status_node,
    @html.div(style=grow_style(), [@html.nothing]),
    wbtn(
      @kit.WIDGET_TOGGLE,
      m,
      emit,
      area_id("mute", k),
      if m.muted { "Unmute" } else { "Mute" },
      wd_btn_style(72.0 * s, 24.0 * s),
      if m.muted { @kit.WS_SELECTED } else { 0 },
      emit(Msg::ToggleMute),
    ),
    wbtn(
      @kit.WIDGET_TOGGLE,
      m,
      emit,
      area_id("deafen", k),
      if m.deafened { "Undeafen" } else { "Deafen" },
      wd_btn_style(84.0 * s, 24.0 * s),
      if m.deafened { @kit.WS_SELECTED } else { 0 },
      emit(Msg::ToggleDeafen),
    ),
    wbtn(
      @kit.WIDGET_BUTTON,
      m,
      emit,
      area_id("join", k),
      if joined { "Leave" } else { "Join" },
      wd_btn_style(64.0 * s, 24.0 * s),
      if joined { 0 } else { WD_FLAT },
      emit(Msg::ToggleJoinVoice(at)),
    ),
  ])
  @html.div(style=main_style(w, h, true), [
    @html.div(style=scroll_style(w), [voice_grid_view(w, s, grid_kids)]),
    ctl,
  ])
}

fn voice_grid_view(w : Double, s : Double, kids : Array[@html.Html]) -> @html.Html {
  @html.div(style=voice_grid_style(w, s), kids)
}

// ---- members ----------------------------------------------------------------

fn status_in_group(st : Status, online_grp : Bool) -> Bool {
  if online_grp {
    st != Status::Offline
  } else {
    st == Status::Offline
  }
}

fn members_main_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  k : Int,
  w : Double,
  h : Double
) -> @html.Html {
  let s = m.settings.scale
  let fkey = "field-member-filter-" + k.to_string()
  let input = @html.input(
    input_type=@html.InputType::Text,
    id=area_id("member-filter", k),
    value=m.member_filter,
    placeholder="Find a member",
    style=text_input_style(w - 16.0 * s, 28.0 * s, s),
    on_input=@cmd.Emit(fn(t : String) { emit(Msg::FilterInput(fkey, t)) }),
    on_change=@cmd.Emit(fn(t : String) { emit(Msg::FilterCommit(fkey, t)) }),
    attrs=@html.Attrs::build()
      .set_str("live", "")
      .on_focus(fn(_e) { emit(Msg::TextFieldFocus(fkey)) })
      .on_blur(fn(_e) { emit(Msg::TextFieldBlur(fkey)) }),
  )
  let q = m.member_filter.to_lower()
  let groups : Array[(String, Bool)] = [("Online", true), ("Offline", false)]
  let list_kids : Array[@html.Html] = []
  for g in groups {
    let matches : Array[(Int, Member)] = []
    for i = 0; i < m.members.length(); i = i + 1 {
      let mb = m.members[i]
      if status_in_group(mb.status, g.1) &&
        (q.length() == 0 ||
        mb.name.to_lower().contains(q) ||
        mb.role.to_lower().contains(q)) {
        matches.push((i, mb))
      }
    }
    list_kids.push(
      @html.div(
        style=grouphd_style(s),
        g.0 + " — " + matches.length().to_string(),
      ),
    )
    for pair in matches {
      let mb = pair.1
      list_kids.push(
        @html.div(style=mem_style(s, mb.status == Status::Offline), [
          avatar_view(
            av_style(mb.color, s, true),
            s,
            initial_upper(mb.name),
            Some(status_hex(mb.status)),
            "#303030",
          ),
          @html.div(style=@style.Style::new().flex_col(), [
            @html.div(
              style=@style.Style::new()
                .font_weight(700.0)
                .font_size(13.5 * s)
                .color(hex_col(mb.color))
                .line_height(1.2),
              mb.name,
            ),
            @html.div(style=mem_small_style(s), mb.role),
          ]),
        ]),
      )
    }
  }
  @html.div(style=main_style(w, h, true), [
    @html.div(
      style=@style.Style::new()
        .width(w)
        .padding(@style.Edge::trbl(8.0 * s, 8.0 * s, 0.0, 8.0 * s))
        .shrink(0.0)
        .border_box(),
      [input],
    ),
    @html.div(style=scroll_style(w), list_kids),
  ])
}

// ---- settings ---------------------------------------------------------------

fn area_renders_settings(m : Model, key : Int) -> Bool {
  let ed = area_state_of(m, key).editor
  match ed {
    EditorKind::SettingsEd => true
    EditorKind::ChatEd => {
      let ks = editor_k_map(m)
      m.show_settings && pair_lookup(ks, key, 0) == 0
    }
    _ => false
  }
}

fn settings_k_for(m : Model, key : Int) -> Int {
  let order = leaf_keys(m.split)
  let mut n = 0
  for k in order {
    if k == key {
      return n
    }
    if area_renders_settings(m, k) {
      n = n + 1
    }
  }
  0
}

fn setting_check_row(
  id : String,
  label : String,
  on : Bool,
  s : Double,
  row_w : Double,
  emit : @cmd.Emit[Msg],
  tag : Int
) -> @html.Html {
  @html.div(style=srow_style(s, row_w), [
    @demos.checkbox_input(
      on,
      fn(b : Bool) {
        match tag {
          0 => emit(Msg::SetCompact(b))
          1 => emit(Msg::SetAvatars(b))
          _ => emit(Msg::SetShowIds(b))
        }
      },
      id=id,
      style=check_island_style(),
    ),
    @html.div(
      style=@style.Style::new()
        .color(sc(0xb9bbbe))
        .font_size(13.0 * s)
        .line_height(1.2)
        .shrink(1.0)
        .white_space(@style.WhiteSpace::NoWrap),
      label,
    ),
  ])
}

fn scale_slider_widget(
  m : Model,
  emit : @cmd.Emit[Msg],
  id : String,
  sw_w : Double
) -> @html.Html {
  let stg = m.settings
  let frac = ((stg.scale - 0.8) / 0.6).clamp(min=0.0, max=1.0)
  let val_str = @demos.fmt_fixed(stg.scale, 2)
  let base_st = if m.hover_w == id { @kit.WS_HOVER } else { 0 }
  let wid = id
  let attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouseenter(fn(_e) { emit(Msg::WEnter(wid)) })
    .on_mouseleave(fn(_e) { emit(Msg::WLeave(wid)) })
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(ev : @common.Mouse) {
        emit(Msg::ScaleDragStart(ev.client_pos().x, m.settings.scale))
      }),
    )
    .on_mouse(
      "mousemove",
      @cmd.Emit(fn(ev : @common.Mouse) {
        emit(Msg::ScaleDragMove(ev.client_pos().x))
      }),
    )
    .on_mouse(
      "mouseup",
      @cmd.Emit(fn(_ev : @common.Mouse) { emit(Msg::ScaleDragEnd) }),
    )
  wd_canvas(
    id,
    @style.Style::new().width(sw_w).height(22.0).shrink(0.0),
    attrs,
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_SLIDER, @kit.RectF::new(x, y, w, h))
          .with_value(frac)
          .with_text("")
          .with_text2(val_str)
          .with_state(base_st),
      ]
    },
  )
}

fn settings_main_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  key : Int,
  w : Double,
  h : Double
) -> @html.Html {
  let s = m.settings.scale
  let set_box_w = (640.0 * s).min(w)
  let srow_w = (set_box_w - 48.0 * s).max(160.0)
  let label_w = (150.0 * s).min(srow_w * 0.28).max(56.0)
  let ctrl_w = (srow_w - label_w - 10.0 * s).max(60.0)
  let stg = m.settings
  let sk = settings_k_for(m, key)
  let me = m.members[0]

  // Profile section (fixed 2 slots: header, body)
  let name_fk = "field-name-" + sk.to_string()
  let name_input = @html.input(
    input_type=@html.InputType::Text,
    id=area_id("name", sk),
    value=m.name_draft,
    placeholder="Display name",
    style=text_input_style(ctrl_w.min(220.0).max(60.0), 28.0 * s, s).shrink(0.0),
    on_input=@cmd.Emit(fn(t : String) { emit(Msg::NameInput(name_fk, t)) }),
    on_change=@cmd.Emit(fn(t : String) { emit(Msg::NameCommit(name_fk, t)) }),
    attrs=@html.Attrs::build()
      .on_focus(fn(_e) { emit(Msg::TextFieldFocus(name_fk)) })
      .on_blur(fn(_e) { emit(Msg::TextFieldBlur(name_fk)) }),
  )
  let pal = member_palette()
  let sw_sz = 24.0 * s
  let sw_gap = 6.0 * s
  let pal_row1 : Array[@html.Html] = []
  let pal_row2 : Array[@html.Html] = []
  for j = 0; j < pal.length() && j < 5; j = j + 1 {
    pal_row1.push(
      wswatch(
        m,
        emit,
        area_id("ncol\{j}", sk),
        pal[j],
        sw_sz,
        sw_sz,
        Some(emit(Msg::SetMyColor(pal[j]))),
      ),
    )
  }
  for j = 5; j < pal.length(); j = j + 1 {
    pal_row2.push(
      wswatch(
        m,
        emit,
        area_id("ncol\{j}", sk),
        pal[j],
        sw_sz,
        sw_sz,
        Some(emit(Msg::SetMyColor(pal[j]))),
      ),
    )
  }
  let pal_col_w = ctrl_w.min((150.0 * s) + 80.0).max(120.0)
  let pal_col = @html.div(
    style=@style.Style::new()
      .flex_col()
      .gap(sw_gap)
      .width(pal_col_w)
      .height(3.0 * sw_sz + 2.0 * sw_gap)
      .shrink(0.0),
    [
      @html.div(
        style=@style.Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(10.0 * s)
          .height(sw_sz)
          .width(pal_col_w)
          .shrink(0.0),
        [
          wswatch(m, emit, area_id("namecolor", sk), me.color, 70.0 * s, sw_sz, None),
          @html.div(
            style=@style.Style::new()
              .color(sc(0xb9bbbe))
              .font_size(12.0 * s)
              .line_height(1.2),
            me.color,
          ),
        ],
      ),
      @html.div(
        style=@style.Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(sw_gap)
          .height(sw_sz)
          .width(pal_col_w)
          .shrink(0.0),
        pal_row1,
      ),
      @html.div(
        style=@style.Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(sw_gap)
          .height(sw_sz)
          .width(pal_col_w)
          .shrink(0.0),
        pal_row2,
      ),
    ],
  )
  let opts : Array[@html.Html] = []
  for st in status_all() {
    opts.push(
      @html.option(
        value=status_name(st),
        selected=me.status == st,
        status_name(st),
      ),
    )
  }
  let status_sel = @html.select(
    id=area_id("status", sk),
    style=select_island_style(ctrl_w.min(176.0 * s).max(80.0), 26.0 * s, s),
    on_change=@cmd.Emit(fn(v : String) {
      match status_from_name(v) {
        Some(st) => emit(Msg::SetStatus(st))
        None => @cmd.none
      }
    }),
    attrs=@html.Attrs::build().set_str("value", status_name(me.status)),
    opts,
  )
  let profile_open = !m.settings_shut[0]
  let profile_body : @html.Html = if profile_open {
    @html.div(style=@style.Style::new().flex_col(), [
      @html.div(style=srow_style(s, srow_w), [
        @html.div(style=srow_label_style(s, label_w), "Display name"),
        name_input,
      ]),
      @html.div(style=srow_style(s, srow_w), [
        @html.div(style=srow_label_style(s, label_w), "Name color"),
        pal_col,
      ]),
      @html.div(style=srow_style(s, srow_w), [
        @html.div(style=srow_label_style(s, label_w), "Status"),
        status_sel,
      ]),
    ])
  } else {
    @html.nothing
  }
  let profile_sec = @html.div(style=@style.Style::new().flex_col(), [
    wpanel_header(
      m,
      emit,
      area_id("set-profile", sk),
      "Profile",
      profile_open,
      srow_w,
      26.0 * s,
      emit(Msg::ToggleSetShut(0)),
    ),
    profile_body,
  ])

  // Appearance section
  let atbl = accents()
  let acc_label_style = @style.Style::new()
    .color(sc(0xb9bbbe))
    .font_size(12.5 * s)
    .line_height(1.2)
  let acc_cs = @style.resolve(acc_label_style, theme=demo_theme())
  let acc_widths : Array[Double] = []
  let acc_nodes : Array[@html.Html] = []
  for i = 0; i < atbl.length(); i = i + 1 {
    let ai = i
    let radio = @html.input(
      input_type=@html.InputType::Radio,
      id=area_id("acc\{i}", sk),
      name=area_id("accent", sk),
      value="acc" + i.to_string(),
      checked=stg.accent == i,
      style=radio_island_style(),
      on_change=@cmd.Emit(fn(v : String) {
        if v == "true" {
          emit(Msg::SetAccent(ai))
        } else {
          @cmd.none
        }
      }),
    )
    let lbl_w = @ui.measure_line_width(atbl[i].0, acc_cs)
    acc_widths.push(20.0 + 4.0 * s + lbl_w + 2.0)
    acc_nodes.push(
      @html.div(
        style=@style.Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(4.0 * s)
          .height(22.0 * s)
          .shrink(0.0),
        [
          radio,
          @html.div(style=acc_label_style, atbl[i].0),
        ],
      ),
    )
  }
  let acc_rows = pack_rows(acc_widths, 10.0 * s, ctrl_w)
  let acc_row_nodes : Array[@html.Html] = []
  for r in acc_rows {
    let row_kids : Array[@html.Html] = []
    for j = r.0; j < r.1; j = j + 1 {
      row_kids.push(acc_nodes[j])
    }
    acc_row_nodes.push(
      @html.div(
        style=@style.Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(10.0 * s)
          .height(22.0 * s)
          .width(ctrl_w)
          .shrink(0.0),
        row_kids,
      ),
    )
  }
  let nr = acc_rows.length().to_double()
  let acc_col_h = if nr > 0.0 {
    nr * (22.0 * s) + (nr - 1.0) * (4.0 * s)
  } else {
    0.0
  }
  let acc_col = @html.div(
    style=@style.Style::new()
      .flex_col()
      .gap(4.0 * s)
      .width(ctrl_w)
      .height(acc_col_h)
      .shrink(0.0),
    acc_row_nodes,
  )
  let look_open = !m.settings_shut[1]
  let look_body : @html.Html = if look_open {
    @html.div(style=@style.Style::new().flex_col(), [
      @html.div(style=srow_style(s, srow_w), [
        @html.div(style=srow_label_style(s, label_w), "Accent"),
        acc_col,
      ]),
      @html.div(style=srow_style(s, srow_w), [
        @html.div(style=srow_label_style(s, label_w), "UI scale"),
        scale_slider_widget(m, emit, area_id("scale", sk), ctrl_w.min(220.0).max(70.0)),
      ]),
      setting_check_row(
        area_id("compact", sk),
        "Compact messages",
        stg.compact,
        s,
        srow_w,
        emit,
        0,
      ),
      setting_check_row(
        area_id("avatars", sk),
        "Show avatars",
        stg.avatars,
        s,
        srow_w,
        emit,
        1,
      ),
      setting_check_row(
        area_id("ids", sk),
        "Developer mode (message ids)",
        stg.show_ids,
        s,
        srow_w,
        emit,
        2,
      ),
    ])
  } else {
    @html.nothing
  }
  let look_sec = @html.div(style=@style.Style::new().flex_col(), [
    wpanel_header(
      m,
      emit,
      area_id("set-look", sk),
      "Appearance",
      look_open,
      srow_w,
      26.0 * s,
      emit(Msg::ToggleSetShut(1)),
    ),
    look_body,
  ])
  let done_row = @html.div(style=srow_style(s, srow_w), [
    wbtn(
      @kit.WIDGET_BUTTON,
      m,
      emit,
      area_id("done", sk),
      "Done",
      wd_btn_style(96.0 * s, 28.0 * s),
      0,
      emit(Msg::DoneSettings),
    ),
  ])
  @html.div(style=main_style(w, h, false), [
    @html.div(style=settings_style(set_box_w, s), [
      @html.div(style=settings_h2_style(s), "Settings"),
      profile_sec,
      look_sec,
      done_row,
    ]),
  ])
}
