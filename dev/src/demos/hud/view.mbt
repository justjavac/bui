// Component tree for the HUD Shell demo, faithful to upstream element trees,
// CSS classes (mapped to typed Styles in styles.mbt), HTML ids and mouse handlers.

/// Strips handlers, ids on interactive controls, and hit-testability from an
/// exiting (`.out`) panel subtree: upstream `.win.out` / `.ask.out` / `.launch.out`
/// all set `pointer-events: none` while `opacity` fades to 0 (`Forwards`).
fn no_hit(h : @ui.Html) -> @ui.Html {
  match h {
    @html.HNothing => @html.nothing
    @html.HText(s) => @html.HText(s)
    @html.HFragment(kids) =>
      @html.HFragment(kids.map(fn(k) { no_hit(k) }))
    @html.HElement(tag, attrs, kids) => {
      let st = attrs.style.unwrap_or(@style.Style::new()).pointer_events(false)
      let a2 : @html.Attrs = { ..attrs, style: Some(st), handlers: [] }
      @html.HElement(tag, a2, kids.map(fn(k) { no_hit(k) }))
    }
  }
}

fn empty_div(st : @style.Style) -> @ui.Html {
  @html.div(style=st, [@html.nothing])
}

fn tag(label : String) -> @ui.Html {
  @html.div(style=tag_style(), [
    @html.div(style=serial_style(), [
      @html.div("404181"),
      @html.div("415185"),
      @html.div("0001364"),
    ]),
    @html.div(style=micro_style(), label),
  ])
}

fn grid_glyph(cells : Int, on_dark : Bool) -> @ui.Html {
  let is_start = cells == 9
  let w = if is_start { 30.0 } else { 24.0 }
  let h = if is_start { 30.0 } else { 17.0 }
  let gap = if is_start { 3.0 } else { 2.0 }
  let pad = if is_start { 3.0 } else { 2.0 }
  let cell_sz = if is_start { 5.0 } else { 4.0 }
  let c = if on_dark { c_black() } else { c_yellow() }
  let kids : Array[@ui.Html] = []
  for k = 0; k < cells; k = k + 1 {
    ignore(k)
    kids.push(empty_div(grid_cell_style(cell_sz, c)))
  }
  @html.div(style=grid_box_style(w, h, gap, pad, c), kids)
}

fn brackets(size : Double, color : @style.Color) -> Array[@ui.Html] {
  let out : Array[@ui.Html] = []
  for corner = 0; corner < 4; corner = corner + 1 {
    out.push(empty_div(brk_style(size, color, corner)))
  }
  out
}

fn barcode_len_unit(k : Int) -> Double {
  let pat : Array[Double] = [1.0, 2.0, 1.0, 3.0, 1.0, 1.0, 2.0, 4.0, 1.0, 2.0]
  pat[(k * 7 + 3) % 10]
}

fn code_barcode() -> @ui.Html {
  let kids : Array[@ui.Html] = []
  for k = 0; k < 28; k = k + 1 {
    kids.push(empty_div(code_bar_style(barcode_len_unit(k))))
  }
  @html.div(style=code_style(), kids)
}

fn edge_barcode() -> @ui.Html {
  let kids : Array[@ui.Html] = []
  for k = 0; k < 34; k = k + 1 {
    kids.push(empty_div(edge_bar_style(barcode_len_unit(k))))
  }
  @html.div(style=edge_style(), kids)
}

fn bio_view(t : Double) -> @ui.Html {
  let lit = cpu_lit_bars(t)
  let bars : Array[@ui.Html] = []
  for k = 0; k < 24; k = k + 1 {
    let c = if k >= lit {
      @style.Color::rgba(243, 230, 0, 0.18)
    } else if k >= 19 {
      c_hot()
    } else {
      c_yellow()
    }
    bars.push(empty_div(cpu_bar_style(c)))
  }
  @html.div(style=bio_style(), [
    tag("BIO MONITOR 129 936"),
    @html.div(style=meter_style(), [
      @html.div(style=track_style(), [
        empty_div(fill_style(battery_pct(t))),
      ]),
      @html.div(style=num_style(28.0), [
        @html.span(battery_text(t)),
        @html.small(style=num_small_style(), "100"),
      ]),
    ]),
    @html.div(style=meter_style(), [
      @html.div(style=cpu_row_style(), bars),
      @html.div(style=micro_style(), cpu_label(t)),
    ]),
  ])
}

fn banner_view(m : Model) -> @ui.Html {
  let n = match m.win.open {
    Some(_) => m.win.n
    None => 0
  }
  let text = banner_text(m)
  let w = measured_w(text, 23.0, 600.0, 0.5, HUD_FONT) + 16.0
  @html.div(style=banner_style(), [
    @html.div(style=alert_col_style(), [
      @html.div(style=alert_box_style(), "!"),
      @html.div(style=alert_micro_style(), "PROTOCOL"),
      @html.div(style=alert_micro_style(), "7754_S25A"),
    ]),
    @html.div(style=strip_style(), [
      @html.div(style=strip_bar_style(), [
        @html.span(
          id="banner" + n.to_string(),
          style=type_inline_style(w, anim_type("type-banner-" + n.to_string(), w)),
          text,
        ),
      ]),
      @html.div(style=strip_bits_style(), [
        @html.div(style=@style.Style::new(), [
          @html.div(style=strip_micro_style(), "PAGE NAME: SHELL-2.18.20"),
          @html.div(
            style=strip_micro_style(),
            "PAGE TYPE: HUD OVERLAY · LOAD ADDRESS 00000000",
          ),
        ]),
        @html.div(style=chips_style(), [
          empty_div(chips_i_style()),
          empty_div(chips_i_style()),
        ]),
      ]),
    ]),
  ])
}

fn clock_box_view(
  m : Model,
  fx : @demos.Fx,
  cache : MinimapCache,
) -> @ui.Html {
  let signal = @html.div(style=signal_style(), [
    empty_div(signal_bar_style(8.0, 1.0)),
    empty_div(signal_bar_style(13.0, 1.0)),
    empty_div(signal_bar_style(18.0, if m.secure { 1.0 } else { 0.25 })),
    empty_div(signal_bar_style(24.0, if m.secure { 1.0 } else { 0.25 })),
  ])
  let foot_txt = if m.secure { "SECURE" } else { "LIMITED" }
  @html.div(style=clock_style(), [
    @html.div(style=clock_head_style(), [
      tag("CONNECTION 551.98.20"),
      grid_glyph(6, false),
    ]),
    @html.div(style=mapbox_style(), [
      minimap_canvas(fx, m.secure, cache),
      @html.div(style=time_style(), [
        @html.span(clock_text(m.now_s)),
        @html.span(style=time_utc_style(), "UTC"),
      ]),
      @html.div(style=map_foot_style(m.secure), foot_txt),
    ]),
    signal,
  ])
}

fn goals_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let gd = goals_data()
  let kids : Array[@ui.Html] = [
    @html.div(style=goals_head_style(), [
      tag("CONNECTION 985.20.54"),
      grid_glyph(6, false),
    ]),
  ]
  for k = 0; k < 3; k = k + 1 {
    let done = m.goals[k]
    let label = gd[k].0
    let gid = "goal" + k.to_string()
    let w = measured_w(label, 22.0, 600.0, 0.4, HUD_FONT) + 2.0
    let strike : @ui.Html = if done {
      empty_div(strike_style(w))
    } else {
      @html.nothing
    }
    kids.push(
      @html.div(
        id=gid,
        style=goal_style(done, m.hover_id == gid),
        attrs=@html.Attrs::build()
          .on_click(fn(_ev) { emit(GoalToggle(k)) })
          .on_mouseenter(fn(_ev) { emit(Hover(gid, true)) })
          .on_mouseleave(fn(_ev) { emit(Hover(gid, false)) }),
        [
          @html.div(style=goal_wrap_style(w), [
            @html.span(label),
            strike,
          ]),
        ],
      ),
    )
  }
  kids.push(
    @html.div(style=hint_style(), [
      empty_div(dia_style(14.0, c_cyan(), 6.0)),
      @html.div(goal_hint_text(m)),
    ]),
  )
  @html.div(style=goals_style(), kids)
}

fn keys_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  ignore(m)
  let spec : Array[(String, String, String)] = [
    ("LAUNCHER", "S", "s"),
    ("CYCLE APPS", "⇥", "Tab"),
    ("OPTIONS", "X", "x"),
    ("SIGNAL", "W", "w"),
  ]
  let kids : Array[@ui.Html] = [
    @html.div(style=keys_head_style(), [
      tag("CONNECTION 411.10.28"),
      grid_glyph(6, false),
    ]),
  ]
  for i = 0; i < spec.length(); i = i + 1 {
    let (name, cap, key) = spec[i]
    let hid = "key-" + key
    kids.push(
      @html.div(
        id=hid,
        style=key_row_style(m.hover_id == hid),
        attrs=@html.Attrs::build()
          .on_click(fn(_ev) { emit(Key(key)) })
          .on_mouseenter(fn(_ev) { emit(Hover(hid, true)) })
          .on_mouseleave(fn(_ev) { emit(Hover(hid, false)) }),
        [
          @html.span(name),
          @html.div(style=cap_style(), cap),
        ],
      ),
    )
  }
  @html.div(style=keys_style(), kids)
}

fn toasts_view(m : Model) -> @ui.Html {
  let kids : Array[@ui.Html] = []
  for t in m.toasts {
    kids.push(
      @html.div(
        id="toast" + t.id.to_string(),
        style=toast_style(t.id),
        [
          @html.div(style=chip_style(), [
            @html.div(style=disc_style(), [
              empty_div(disc_dot_style()),
            ]),
          ]),
          @html.div(style=toast_body_style(), [
            @html.div(style=toast_hd_style(), [
              empty_div(dia_style(12.0, c_yellow(), 0.0)),
              @html.span(t.head),
            ]),
            @html.div(style=toast_t1_style(), t.title),
            @html.div(style=toast_t2_style(), t.sub),
          ]),
        ],
      ),
    )
  }
  @html.div(style=toasts_style(), kids)
}

fn cross_view(m : Model) -> @ui.Html {
  let op = if m.win.open is Some(_) { 0.0 } else { 1.0 }
  let spec : Array[(Double, Double, Double, Double)] = [
    (0.0, 29.0, 30.0, 2.0),
    (50.0, 29.0, 30.0, 2.0),
    (39.0, 0.0, 2.0, 14.0),
    (39.0, 46.0, 2.0, 14.0),
    (36.0, 27.0, 8.0, 6.0),
  ]
  let kids : Array[@ui.Html] = []
  for i = 0; i < spec.length(); i = i + 1 {
    let (l, t, w, h) = spec[i]
    kids.push(empty_div(cross_bar_style(l, t, w, h)))
  }
  @html.div(style=cross_style(op), kids)
}

fn window_view(
  m : Model,
  k : Int,
  leaving : Bool,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let p = programs()[k]
  let lines : Array[@ui.Html] = []
  for r = 0; r < p.rows.length(); r = r + 1 {
    let row = p.rows[r]
    lines.push(
      @html.div(style=line_style(r, m.win.n), [
        @html.span(row.0),
        @html.b(style=line_val_style(), row.1),
      ]),
    )
  }
  lines.push(
    @html.div(style=load_style(), [
      empty_div(load_fill_style()),
    ]),
  )
  let x_btn : @ui.Html = if leaving {
    @html.div(style=win_x_style(false), "✕")
  } else {
    @html.div(
      id="win-x",
      style=win_x_style(m.hover_id == "win-x"),
      attrs=@html.Attrs::build()
        .on_click(fn(_ev) { emit(WinClose) })
        .on_mouseenter(fn(_ev) { emit(Hover("win-x", true)) })
        .on_mouseleave(fn(_ev) { emit(Hover("win-x", false)) }),
      "✕",
    )
  }
  let title = @html.div(style=win_title_style(), [
    @html.span(window_title_text(m, k)),
    x_btn,
  ])
  let id = if leaving {
    "win-out-" + k.to_string() + "-" + m.win.n.to_string()
  } else {
    "win" + k.to_string() + "-" + m.win.n.to_string()
  }
  let kids : Array[@ui.Html] = [title, @html.div(style=win_body_style(), lines)]
  for b in brackets(16.0, c_cyan()) {
    kids.push(b)
  }
  let w = @html.div(id=id, style=win_style(leaving, m.win.n), kids)
  if leaving { no_hit(w) } else { w }
}

fn ask_view(
  m : Model,
  i : Int,
  leaving : Bool,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let running = is_running(m, i)
  let order = choice_order()
  let opts_kids : Array[@ui.Html] = []
  for k = 0; k < CHOICES; k = k + 1 {
    let c = order[k]
    let selected = k == m.ask_sel
    let st = opt_style(selected, c == Choice::Quit, k, m.ask.n)
    let label : @ui.Html = @html.span(choice_label(c, running))
    let note : @ui.Html = @html.span(style=opt_n_style(), ask_opt_note(m, k, i))
    if leaving {
      opts_kids.push(@html.div(style=st, [label, note]))
    } else {
      opts_kids.push(
        @html.div(
          id="opt" + k.to_string(),
          style=st,
          attrs=@html.Attrs::build()
            .on_mouseenter(fn(_ev) { emit(OptHover(k)) })
            .on_click(fn(_ev) { emit(OptChoose(k)) }),
          [label, note],
        ),
      )
    }
  }
  let id = if leaving {
    "ask-out-" + m.ask.n.to_string()
  } else {
    "ask" + m.ask.n.to_string()
  }
  let panel = @html.div(id=id, style=ask_style(leaving, m.ask.n), [
    @html.div(style=who_style(), [
      @html.div(style=who_name_style(), programs()[i].name),
      @html.div(style=who_cap_style(), "X"),
    ]),
    @html.div(style=opts_style(), opts_kids),
  ])
  if leaving { no_hit(panel) } else { panel }
}

fn launcher_panel(
  m : Model,
  leaving : Bool,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let ps = programs()
  let sel = m.launch_sel.clamp(min=0, max=N_PROGRAMS - 1)
  let prompt_text = "> run " + ascii_lower(ps[sel].name)
  let kids : Array[@ui.Html] = [
    @html.div(
      style=launch_title_style(),
      "LAUNCHER // " + @demos.fmt_int_pad(N_PROGRAMS, 2) + " PROGRAMS",
    ),
    @html.div(style=launch_prompt_style(), [
      @html.span(prompt_text),
      empty_div(caret_style()),
    ]),
  ]
  for k = 0; k < ps.length(); k = k + 1 {
    let on = k == sel
    let st = if is_running(m, k) { "RUNNING" } else { "IDLE" }
    let style = prog_style(on, k, m.launcher.n)
    let inner : Array[@ui.Html] = [
      @html.div(style=prog_left_style(), [
        @html.div(style=prog_g_style(), ps[k].glyph),
        @html.span(ps[k].name),
      ]),
      @html.span(style=prog_st_style(on), st),
    ]
    if leaving {
      kids.push(@html.div(style=style, inner))
    } else {
      kids.push(
        @html.div(
          id="prog" + k.to_string(),
          style=style,
          attrs=@html.Attrs::build()
            .on_mouseenter(fn(_ev) { emit(ProgHover(k)) })
            .on_click(fn(_ev) { emit(ProgClick(k)) }),
          inner,
        ),
      )
    }
  }
  kids.push(
    @html.div(style=launch_foot2_style(), [
      @html.div(style=micro_style(), "↑ ↓ SELECT · ENTER RUN · ESC CLOSE"),
      @html.div(style=micro_style(), "SHARD-07"),
    ]),
  )
  let id = if leaving {
    "launch-out-" + m.launcher.n.to_string()
  } else {
    "launch" + m.launcher.n.to_string()
  }
  let panel = @html.div(id=id, style=launch_style(leaving, m.launcher.n), kids)
  if leaving { no_hit(panel) } else { panel }
}

fn taskbar_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let on = m.launcher.open is Some(_)
  let start_kids : Array[@ui.Html] = []
  for b in brackets(12.0, c_yellow()) {
    start_kids.push(b)
  }
  start_kids.push(grid_glyph(9, on))
  let dock_kids : Array[@ui.Html] = [
    @html.div(
      id="start",
      style=start_style(on),
      attrs=@html.Attrs::build().on_click(fn(_ev) { emit(ToggleLauncher) }),
      start_kids,
    ),
  ]
  let ps = programs()
  for k = 0; k < ps.length(); k = k + 1 {
    let focus = match m.win.open {
      Some(w) => w == k
      None => false
    }
    let sid = "slot" + k.to_string()
    let hovered = m.hover_id == sid
    let (sop, sty) = slot_entrance(m.now_s, m.t0_s, k)
    let hover_dy = if sty == 0.0 && hovered { -3.0 } else { 0.0 }
    let dy = sty + hover_dy
    let slot_box = @html.div(
      id=sid,
      style=slot_style(focus, hovered, k),
      attrs=@html.Attrs::build()
        .on_click(fn(_ev) { emit(SlotClick(k)) })
        .on_contextmenu(fn(_ev) { emit(OpenAsk(k)) })
        .on_mouseenter(fn(_ev) { emit(Hover(sid, true)) })
        .on_mouseleave(fn(_ev) { emit(Hover(sid, false)) }),
      [@html.span(ps[k].glyph)],
    )
    let run_ind : @ui.Html = if is_running(m, k) {
      empty_div(slot_run_style(k, dy))
    } else {
      @html.nothing
    }
    dock_kids.push(
      @html.div(style=slot_wrap_style(), [
        slot_box,
        @html.div(style=slot_no_style(dy, sop), (k + 1).to_string()),
        @html.div(style=slot_lbl_style(dy, sop), ps[k].name),
        run_ind,
      ]),
    )
  }
  let open_n = running_apps_count(m)
  let tray = @html.div(style=tray_style(), [
    @html.div(style=@style.Style::new(), [
      @html.div(style=micro_style(), "RUNNING"),
      @html.div(
        style=num_style(22.0),
        @demos.fmt_int_pad(open_n, 2) + " / " + @demos.fmt_int_pad(N_PROGRAMS, 2),
      ),
    ]),
    code_barcode(),
    @html.div(style=@style.Style::new(), [
      @html.div(style=micro_style(), "57491 00745"),
      @html.div(style=word_style(22.0, 0.0), "VANTA//OS"),
    ]),
  ])
  @html.div(style=taskbar_style(), [
    @html.div(style=taskbar_micro_style(), "CONNECTION 541.84.45 · DOCK"),
    @html.div(style=dock_style(), dock_kids),
    tray,
  ])
}

fn hud_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  sfx : @demos.Fx,
  mfx : @demos.Fx,
  map_cache : MinimapCache,
) -> @ui.Html {
  let torn = m.torn
  let screen_cv = sfx.canvas(
    "hud-screen",
    fn(_b) { screen_uniforms(@demos.now(), torn) },
    style=screen_style(),
  )
  let say_who = m.say_who
  let say_what = m.say_what
  let say_n = m.say_n
  let w1 = measured_w(say_who + ":", 24.0, 600.0, 0.4, HUD_FONT)
  let w2 = measured_w(" " + say_what, 24.0, 400.0, 0.4, HUD_FONT)
  let w_box = w1 + w2 + 16.0
  let say_div = @html.div(style=say_style(), [
    @html.div(
      id="say" + say_n.to_string(),
      style=type_row_style(w_box, anim_type("type-say-" + say_n.to_string(), w_box)),
      [
        @html.span(style=say_b_style(), say_who + ":"),
        @html.span(" " + say_what),
      ],
    ),
  ])

  // Fixed child slots (index never shifts when conditional panels open/close):
  // 9/10 win out/in, 11/12 ask out/in, 13 say, 14 taskbar, 15/16 launch out/in.
  let win_out : @ui.Html = match m.win.closing {
    Some(i) => window_view(m, i, true, emit)
    None => @html.nothing
  }
  let win_open : @ui.Html = match m.win.open {
    Some(i) => window_view(m, i, false, emit)
    None => @html.nothing
  }
  let ask_out : @ui.Html = match m.ask.closing {
    Some(i) => ask_view(m, i, true, emit)
    None => @html.nothing
  }
  let ask_open : @ui.Html = match m.ask.open {
    Some(i) => ask_view(m, i, false, emit)
    None => @html.nothing
  }
  let launch_out : @ui.Html = match m.launcher.closing {
    Some(_) => launcher_panel(m, true, emit)
    None => @html.nothing
  }
  let launch_open : @ui.Html = match m.launcher.open {
    Some(_) => launcher_panel(m, false, emit)
    None => @html.nothing
  }
  let stage_kids : Array[@ui.Html] = [
    bio_view(m.now_s),
    @html.div(style=brand_style(), [
      tag("SYSTEM MNGMNT PANEL"),
      @html.div(style=word_style(30.0, 6.0), "VANTA//OS"),
    ]),
    banner_view(m),
    clock_box_view(m, mfx, map_cache),
    goals_view(m, emit),
    keys_view(m, emit),
    toasts_view(m),
    cross_view(m),
    edge_barcode(),
    win_out,
    win_open,
    ask_out,
    ask_open,
    say_div,
    taskbar_view(m, emit),
    launch_out,
    launch_open,
  ]
  let stage = @html.div(style=stage_style(0.0, 0.0), stage_kids)
  @html.body(id="root", style=body_style(), attrs=@html.Attrs::build().tabindex(0), [
    screen_cv,
    @html.div(style=stage_wrap_style(), [stage]),
  ])
}
