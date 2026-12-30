// Ribbon tabs, ribbon tool groups, sidebar panels, status bar and Navigator views.
// All widgets are native Blender controls: WidgetDraw canvases or native HTML
// input/select islands (which @ui maps to real kit widgets).

fn area_controls_row(m : Model, area_id : Int, editor_label : String, emit : @cmd.Emit[Msg]) -> Array[@html.Html] {
  let sp_id = "split-" + area_id.to_string()
  let jp_id = "join-" + area_id.to_string()
  let mx_id = "max-" + area_id.to_string()
  let ed_id = "editor-menu-" + area_id.to_string()
  [
    wd_menu_btn(
      ed_id,
      editor_label,
      btn_attrs(ed_id, m, emit, emit(CycleEditorMsg(area_id))),
      w=82.0,
      h=21.0,
    ),
    wd_btn(
      sp_id,
      "Split",
      WD_FLAT + wd_hover_state(m, sp_id),
      btn_attrs(sp_id, m, emit, emit(SplitAreaMsg(area_id, true))),
      w=40.0,
      h=20.0,
    ),
    wd_btn(
      jp_id,
      "Join",
      WD_FLAT + wd_hover_state(m, jp_id),
      btn_attrs(jp_id, m, emit, emit(JoinAreaMsg(area_id))),
      w=38.0,
      h=20.0,
    ),
    wd_btn(
      mx_id,
      "Max",
      WD_FLAT + wd_hover_state(m, mx_id) + (if m.maximized == Some(area_id) { @kit.WS_SELECTED } else { 0 }),
      btn_attrs(mx_id, m, emit, emit(MaxAreaMsg(area_id))),
      w=34.0,
      h=20.0,
    ),
  ]
}

fn tabs_view(m : Model, emit : @cmd.Emit[Msg], area_id : Int, suffix : String, area_w : Double) -> @ui.Html {
  let (words, _) = doc_words(m.doc)
  let kids : Array[@html.Html] = [
    @html.div(
      id=uid("tab-home", suffix),
      style=tab_style(m.tab == Tab::Home),
      on_click=emit(SetTab(Tab::Home)),
      "Home",
    ),
    @html.div(
      id=uid("tab-insert", suffix),
      style=tab_style(m.tab == Tab::Insert),
      on_click=emit(SetTab(Tab::Insert)),
      "Insert",
    ),
    @html.div(
      id=uid("tab-layout", suffix),
      style=tab_style(m.tab == Tab::Layout),
      on_click=emit(SetTab(Tab::Layout)),
      "Layout",
    ),
    @html.div(
      id=uid("tab-review", suffix),
      style=tab_style(m.tab == Tab::Review),
      on_click=emit(SetTab(Tab::Review)),
      "Review",
    ),
    @html.div(style=tabs_spacer_style(), [@html.nothing]),
  ]
  if area_w >= 980.0 {
    kids.push(
      @html.div(
        style=tabs_doc_style(),
        "saltmarsh-report.folio \u{00b7} " + words.to_string() + " words",
      ),
    )
  } else {
    kids.push(@html.nothing)
  }
  for k in area_controls_row(m, area_id, "TEXT", emit) {
    kids.push(k)
  }
  @html.div(style=tabs_style(), kids)
}

fn area_bar_navigator(m : Model, emit : @cmd.Emit[Msg], area_id : Int, area_w : Double) -> @ui.Html {
  let kids : Array[@html.Html] = []
  for b in area_controls_only(m, area_id, emit) {
    kids.push(b)
  }
  if area_w >= 165.0 {
    let mw = (area_w - 128.0).min(112.0).max(40.0)
    kids.push(
      wd_menu_btn(
        "editor-menu-" + area_id.to_string(),
        "Navigator",
        btn_attrs("editor-menu-" + area_id.to_string(), m, emit, emit(CycleEditorMsg(area_id))),
        w=mw,
        h=21.0,
      ),
    )
  } else {
    kids.push(@html.nothing)
  }
  let row = @html.div(
    style=@style.Style::new()
      .flex_row()
      .align(@style.Align::Center)
      .gap(2.0)
      .width_dim(@style.Dim::pct(100.0))
      .height(26.0)
      .padding(@style.Edge::trbl(2.0, 3.0, 2.0, 3.0))
      .bg(col(0x2a2a2a))
      .border(side_border(0.0, 0.0, 1.0, 0.0, col(0x1c1c1c)))
      .border_box()
      .overflow(@style.Overflow::Hidden),
    kids,
  )
  @html.div(style=bui_region_style("header").width_dim(@style.Dim::pct(100.0)).height(26.0), [row])
}

fn area_controls_only(m : Model, area_id : Int, emit : @cmd.Emit[Msg]) -> Array[@html.Html] {
  let sp_id = "split-" + area_id.to_string()
  let jp_id = "join-" + area_id.to_string()
  let mx_id = "max-" + area_id.to_string()
  [
    wd_btn(
      sp_id,
      "Split",
      WD_FLAT + wd_hover_state(m, sp_id),
      btn_attrs(sp_id, m, emit, emit(SplitAreaMsg(area_id, true))),
      w=40.0,
      h=20.0,
    ),
    wd_btn(
      jp_id,
      "Join",
      WD_FLAT + wd_hover_state(m, jp_id),
      btn_attrs(jp_id, m, emit, emit(JoinAreaMsg(area_id))),
      w=38.0,
      h=20.0,
    ),
    wd_btn(
      mx_id,
      "Max",
      WD_FLAT + wd_hover_state(m, mx_id) + (if m.maximized == Some(area_id) { @kit.WS_SELECTED } else { 0 }),
      btn_attrs(mx_id, m, emit, emit(MaxAreaMsg(area_id))),
      w=32.0,
      h=20.0,
    ),
  ]
}

fn num_attrs(which : String, m : Model, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(ev : @common.Mouse) {
      emit(NumScrubDown(which, ev.client_pos().x))
    }))
    .on_mouse("mousemove", @cmd.Emit(fn(ev : @common.Mouse) {
      if m.num_drag_id == which {
        emit(NumScrubMove(ev.client_pos().x))
      } else {
        @cmd.none
      }
    }))
    .on_mouse("mouseup", @cmd.Emit(fn(_ev : @common.Mouse) {
      if m.num_drag_id == which {
        emit(NumScrubUp)
      } else {
        @cmd.none
      }
    }))
    .on_wheel(fn(ev) {
      match ev {
        @html.ScrollData(s) => {
          let dy = s.offset_pos().y
          if dy < 0.0 {
            emit(NumStep(which, 1))
          } else if dy > 0.0 {
            emit(NumStep(which, -1))
          } else {
            @cmd.none
          }
        }
        _ => @cmd.none
      }
    })
}

fn cap_div(s : String) -> @html.Html {
  @html.div(style=cap_style(), s)
}

fn group_box(is_last : Bool, kids : Array[@html.Html]) -> @ui.Html {
  let all : Array[@html.Html] = []
  for k in kids {
    all.push(k)
  }
  if is_last {
    @html.div(style=group_style(), all)
  } else {
    let sep = @html.div(style=group_sep_style(false), [@html.nothing])
    all.push(sep)
    @html.div(style=group_style(), all)
  }
}

fn native_select_box(
  id : String,
  sel_val : String,
  options : Array[(String, String)],
  w : Double,
  emit : @cmd.Emit[Msg],
  mk_msg : (String) -> Msg
) -> @html.Html {
  let opts : Array[@html.Html] = []
  for opt in options {
    let v = opt.0
    let lbl = opt.1
    opts.push(
      @html.option(value=v, label=lbl, selected=v == sel_val, lbl),
    )
  }
  let a = @html.Attrs::build()
    .set_str("value", sel_val)
    .on_focus(fn(_ev) { emit(FocusField(id)) })
    .on_blur(fn(_ev) { emit(BlurField(id)) })
  @html.select(
    id=id,
    style=select_style(w),
    on_change=@cmd.Emit(fn(s : String) { emit(mk_msg(s)) }),
    attrs=a,
    opts,
  )
}

fn ribbon_view(m : Model, emit : @cmd.Emit[Msg], suffix : String) -> @ui.Html {
  let (fmt, para_opt) = current_fmt_para(m)
  let pstyle = match para_opt {
    Some(p) => p.style
    None => PStyle::Normal
  }
  let palign = match para_opt {
    Some(p) => p.align
    None => Align::Left
  }
  let plist = match para_opt {
    Some(p) => p.list
    None => PList::NoList
  }
  let groups : Array[@html.Html] = match m.tab {
    Tab::Home => {
      let style_idx = {
        let names = pstyle_list()
        let mut found = 0
        for i = 0; i < names.length(); i = i + 1 {
          if names[i].0 == pstyle {
            found = i
          }
        }
        found.to_string()
      }
      let font_idx = (fmt.font % 4).to_string()
      let size_now = if fmt.size > 0 { fmt.size } else { pstyle_pt(pstyle).to_int() }
      let g1 = group_box(false, [
        cap_div("Style"),
        native_select_box(
          uid("style", suffix),
          style_idx,
          pstyle_index_options(),
          108.0,
          emit,
          fn(s) { StyleSelect(s) },
        ),
      ])
      let g2 = group_box(false, [
        native_select_box(
          uid("font", suffix),
          font_idx,
          font_index_options(),
          108.0,
          emit,
          fn(s) { FontSelect(s) },
        ),
        wd_number(
          uid("size", suffix),
          size_now.to_string(),
          64.0,
          num_attrs("size", m, emit),
        ),
        wd_toggle(uid("bold", suffix), "B", fmt.bold, m.hover_w == uid("bold", suffix), btn_attrs(uid("bold", suffix), m, emit, emit(ToggleBold)), w=26.0, h=22.0),
        wd_toggle(uid("italic", suffix), "I", fmt.italic, m.hover_w == uid("italic", suffix), btn_attrs(uid("italic", suffix), m, emit, emit(ToggleItalic)), w=26.0, h=22.0),
        wd_toggle(uid("under", suffix), "U", fmt.under, m.hover_w == uid("under", suffix), btn_attrs(uid("under", suffix), m, emit, emit(ToggleUnder)), w=26.0, h=22.0),
        wd_toggle(uid("strike", suffix), "S", fmt.strike, m.hover_w == uid("strike", suffix), btn_attrs(uid("strike", suffix), m, emit, emit(ToggleStrike)), w=26.0, h=22.0),
      ])
      let ink_hex = match fmt.color {
        Some(c) => c
        None => 0x1b1b1b
      }
      let mark_hex = match fmt.mark {
        Some(c) => c
        None => 0xffe58a
      }
      let g3 = group_box(false, [
        cap_div("Ink"),
        wd_swatch(uid("ink", suffix), ink_hex, btn_attrs(uid("ink", suffix), m, emit, emit(SwatchToggle("ink"))), w=30.0, h=22.0),
        cap_div("Marker"),
        wd_swatch(uid("marker", suffix), mark_hex, btn_attrs(uid("marker", suffix), m, emit, emit(SwatchToggle("marker"))), w=30.0, h=22.0),
        wd_btn(uid("nomark", suffix), "Clear", wd_hover_state(m, uid("nomark", suffix)), btn_attrs(uid("nomark", suffix), m, emit, emit(ClearColors)), w=44.0, h=22.0),
      ])
      let g4 = group_box(false, [
        wd_toggle(uid("al-l", suffix), "Left", palign == Align::Left, m.hover_w == uid("al-l", suffix), btn_attrs(uid("al-l", suffix), m, emit, emit(SetAlign(Align::Left))), w=44.0, h=22.0),
        wd_toggle(uid("al-c", suffix), "Center", palign == Align::Center, m.hover_w == uid("al-c", suffix), btn_attrs(uid("al-c", suffix), m, emit, emit(SetAlign(Align::Center))), w=52.0, h=22.0),
        wd_toggle(uid("al-r", suffix), "Right", palign == Align::Right, m.hover_w == uid("al-r", suffix), btn_attrs(uid("al-r", suffix), m, emit, emit(SetAlign(Align::Right))), w=46.0, h=22.0),
        wd_toggle(uid("al-j", suffix), "Justify", palign == Align::Justify, m.hover_w == uid("al-j", suffix), btn_attrs(uid("al-j", suffix), m, emit, emit(SetAlign(Align::Justify))), w=54.0, h=22.0),
      ])
      let g5 = group_box(true, [
        wd_toggle(uid("bul", suffix), "\u{2022} List", plist == PList::BulletList, m.hover_w == uid("bul", suffix), btn_attrs(uid("bul", suffix), m, emit, emit(ToggleList(PList::BulletList))), w=52.0, h=22.0),
        wd_toggle(uid("num", suffix), "1. List", plist == PList::NumberList, m.hover_w == uid("num", suffix), btn_attrs(uid("num", suffix), m, emit, emit(ToggleList(PList::NumberList))), w=58.0, h=22.0),
        wd_btn(uid("outdent", suffix), "\u{2190}", wd_hover_state(m, uid("outdent", suffix)), btn_attrs(uid("outdent", suffix), m, emit, emit(Outdent)), w=28.0, h=22.0),
        wd_btn(uid("indent", suffix), "\u{2192}", wd_hover_state(m, uid("indent", suffix)), btn_attrs(uid("indent", suffix), m, emit, emit(Indent)), w=28.0, h=22.0),
      ])
      [g1, g2, g3, g4, g5]
    }
    Tab::Insert => [
      group_box(false, [
        cap_div("Table"),
        wd_number(uid("rows", suffix), m.rows.to_string(), 52.0, num_attrs("rows", m, emit)),
        cap_div("\u{00d7}"),
        wd_number(uid("cols", suffix), m.cols.to_string(), 52.0, num_attrs("cols", m, emit)),
        wd_btn(uid("ins-table", suffix), "Insert table", wd_hover_state(m, uid("ins-table", suffix)), btn_attrs(uid("ins-table", suffix), m, emit, emit(InsertTableMsg)), w=100.0, h=23.0),
      ]),
      group_box(false, [
        wd_btn(uid("ins-break", suffix), "Page break", wd_hover_state(m, uid("ins-break", suffix)), btn_attrs(uid("ins-break", suffix), m, emit, emit(InsertBreakMsg)), w=90.0, h=23.0),
        wd_btn(uid("ins-date", suffix), "Date", wd_hover_state(m, uid("ins-date", suffix)), btn_attrs(uid("ins-date", suffix), m, emit, emit(InsertDateMsg)), w=52.0, h=23.0),
        wd_btn(uid("ins-rule", suffix), "Divider", wd_hover_state(m, uid("ins-rule", suffix)), btn_attrs(uid("ins-rule", suffix), m, emit, emit(InsertRuleMsg)), w=62.0, h=23.0),
      ]),
      group_box(true, [
        wd_btn(uid("ins-comment", suffix), "Comment", wd_hover_state(m, uid("ins-comment", suffix)), btn_attrs(uid("ins-comment", suffix), m, emit, emit(SetSide(Side::Comments))), w=80.0, h=23.0),
      ]),
    ]
    Tab::Layout => {
      let mval = if m.doc.margin_l < 2.0 {
        "narrow"
      } else if m.doc.margin_l > 3.5 {
        "wide"
      } else {
        "normal"
      }
      [
        group_box(false, [
          cap_div("Margins"),
          native_select_box(
            uid("margins", suffix),
            mval,
            [("narrow", "Narrow"), ("normal", "Normal"), ("wide", "Wide")],
            120.0,
            emit,
            fn(s) { MarginsSelect(s) },
          ),
        ]),
        group_box(false, [
          cap_div("Orientation"),
          native_select_box(
            uid("orient", suffix),
            if m.doc.landscape { "landscape" } else { "portrait" },
            [("portrait", "Portrait"), ("landscape", "Landscape")],
            120.0,
            emit,
            fn(s) { OrientSelect(s) },
          ),
        ]),
        group_box(false, [
          cap_div("Line spacing"),
          bl_range_input(
            uid("spacing", suffix),
            m.doc.spacing,
            1.0,
            2.5,
            0.05,
            @style.Style::new().width(150.0).height(20.0).margin(@style.Edge::all(0.0)).shrink(0.0),
            emit,
            fn(v) { SpacingSlide(v) },
          ),
          @html.div(style=side_count_style(), @demos.fmt_fixed(m.doc.spacing, 2)),
        ]),
        group_box(false, [
          cap_div("Paper"),
          wd_swatch(uid("paper", suffix), m.doc.tint, btn_attrs(uid("paper", suffix), m, emit, emit(SwatchToggle("paper"))), w=34.0, h=23.0),
        ]),
        group_box(true, [
          wd_toggle(uid("ruler-on", suffix), "Ruler", m.ruler, m.hover_w == uid("ruler-on", suffix), btn_attrs(uid("ruler-on", suffix), m, emit, emit(ToggleRuler)), w=68.0, h=23.0),
        ]),
      ]
    }
    Tab::Review => [
      group_box(false, [
        wd_toggle(uid("spell", suffix), "Check spelling", m.spelling, m.hover_w == uid("spell", suffix), btn_attrs(uid("spell", suffix), m, emit, emit(ToggleSpell)), w=122.0, h=23.0),
        wd_btn(uid("fix-all", suffix), "Fix all", wd_hover_state(m, uid("fix-all", suffix)), btn_attrs(uid("fix-all", suffix), m, emit, emit(FixAll)), w=70.0, h=23.0),
      ]),
      group_box(false, [
        wd_toggle(uid("open-find", suffix), "Find & replace", m.side == Side::Find, m.hover_w == uid("open-find", suffix), btn_attrs(uid("open-find", suffix), m, emit, emit(SetSide(Side::Find))), w=124.0, h=23.0),
        wd_toggle(uid("open-notes", suffix), "Comments", m.side == Side::Comments, m.hover_w == uid("open-notes", suffix), btn_attrs(uid("open-notes", suffix), m, emit, emit(SetSide(Side::Comments))), w=100.0, h=23.0),
      ]),
      group_box(true, [
        wd_btn(uid("export", suffix), "Export .md", wd_hover_state(m, uid("export", suffix)), btn_attrs(uid("export", suffix), m, emit, emit(ExportMsg)), w=92.0, h=23.0),
      ]),
    ]
  }
  @html.div(style=row_style(33.0), groups)
}

fn pstyle_index_options() -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  let ps = pstyle_list()
  for i = 0; i < ps.length(); i = i + 1 {
    out.push((i.to_string(), ps[i].1))
  }
  out
}

fn font_index_options() -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  let fs = font_names()
  for i = 0; i < fs.length(); i = i + 1 {
    out.push((i.to_string(), fs[i]))
  }
  out
}

fn ribbon_overlay_palettes(m : Model, emit : @cmd.Emit[Msg], area_x : Double, area_y : Double) -> Array[@html.Html] {
  let suffix = ""
  let out : Array[@html.Html] = []
  let clamp_x = fn(x : Double) -> Double { x.clamp(min=4.0, max=(m.win_w - 168.0).max(4.0)) }
  let y0 = (area_y + 58.0).min(m.win_h - 80.0).max(4.0)
  if m.swatch_open == "ink" {
    out.push(swatch_palette_view("ink", ink_presets(), suffix, clamp_x(area_x + 430.0), y0, emit))
  } else {
    out.push(@html.nothing)
  }
  if m.swatch_open == "marker" {
    out.push(swatch_palette_view("marker", mark_presets(), suffix, clamp_x(area_x + 510.0), y0, emit))
  } else {
    out.push(@html.nothing)
  }
  if m.swatch_open == "paper" {
    out.push(swatch_palette_view("paper", paper_presets(), suffix, clamp_x(area_x + 760.0), y0, emit))
  } else {
    out.push(@html.nothing)
  }
  out
}

fn find_panel(m : Model, emit : @cmd.Emit[Msg], suffix : String) -> @ui.Html {
  let hits = doc_find(m.doc, m.query, m.case_sensitive)
  let counter = if m.query.is_empty() {
    "Type a word, press Enter"
  } else if hits.is_empty() {
    "No matches"
  } else {
    (m.current.min(hits.length() - 1) + 1).to_string() + " of " + hits.length().to_string()
  }
  let prev_id = uid("prev", suffix)
  let next_id = uid("next", suffix)
  let rep_id = uid("replace", suffix)
  let rall_id = uid("replace-all", suffix)
  @html.div(style=side_style(), [
    @html.h4(style=side_h4_style(), "Find"),
    bl_text_input(
      uid("find", suffix),
      m.query,
      "Find in document",
      side_input_style(),
      emit,
      fn(s) { FindInput(s) },
    ),
    @html.div(style=side_line_style(), [
      wd_checkbox(
        uid("case", suffix),
        "Match case",
        m.case_sensitive,
        btn_attrs(uid("case", suffix), m, emit, emit(CaseToggle(!m.case_sensitive))),
        w=124.0,
        h=22.0,
      ),
      @html.div(style=tabs_spacer_style(), [@html.nothing]),
      @html.div(style=side_count_style(), counter),
    ]),
    @html.div(style=side_line_style(), [
      wd_btn(prev_id, "Previous", wd_hover_state(m, prev_id), btn_attrs(prev_id, m, emit, emit(FindPrevMsg)), w=118.0, h=23.0),
      wd_btn(next_id, "Next", wd_hover_state(m, next_id), btn_attrs(next_id, m, emit, emit(FindNextMsg)), w=118.0, h=23.0),
    ]),
    @html.h4(style=side_h4_style(), "Replace with"),
    bl_text_input(
      uid("with", suffix),
      m.with_text,
      "Replacement",
      side_input_style(),
      emit,
      fn(s) { WithInput(s) },
    ),
    @html.div(style=side_line_style(), [
      wd_btn(rep_id, "Replace", wd_hover_state(m, rep_id), btn_attrs(rep_id, m, emit, emit(ReplaceOneMsg)), w=118.0, h=23.0),
      wd_btn(rall_id, "Replace all", wd_hover_state(m, rall_id), btn_attrs(rall_id, m, emit, emit(ReplaceAllMsg)), w=122.0, h=23.0),
    ]),
  ])
}

fn comments_panel(m : Model, emit : @cmd.Emit[Msg], suffix : String) -> @ui.Html {
  let doc = m.doc
  let kids : Array[@html.Html] = [
    @html.h4(style=side_h4_style(), "New comment on this paragraph"),
    bl_text_input(
      uid("draft", suffix),
      m.draft,
      "Write a comment",
      side_input_style(),
      emit,
      fn(s) { DraftInput(s) },
    ),
    wd_btn(uid("post", suffix), "Post comment", wd_hover_state(m, uid("post", suffix)), btn_attrs(uid("post", suffix), m, emit, emit(PostCommentMsg)), w=124.0, h=23.0),
    @html.h4(style=side_h4_style(), "Comments \u{00b7} " + doc.comments.length().to_string()),
  ]
  for k = 0; k < doc.comments.length(); k = k + 1 {
    let c = doc.comments[k]
    let excerpt = match doc_para(doc, c.block) {
      Some(p) => char_slice(para_text(p), 0, 60)
      None => ""
    }
    let who = c.author
    let quote_s = "\u{201c}" + excerpt + "\u{2026}\u{201d}"
    let body = c.text
    let rk_id = uid("resolve" + k.to_string(), suffix)
    let ra = @html.Attrs::build()
      .on_click(fn(_ev) { emit(ResolveComment(k)) })
      .stop_propagation()
    kids.push(
      @html.div(
        id=uid("note" + k.to_string(), suffix),
        style=note_style(),
        on_click=emit(NoteJump(c.block)),
        [
          @html.div(style=who_style(), who),
          @html.div(style=quote_of_style(), quote_s),
          @html.div(style=@style.Style::new().font_size(12.0).color(col(0xdcdcdc)), body),
          wd_canvas(
            rk_id,
            @style.Style::new().width(76.0).height(22.0).margin(@style.Edge::all(0.0)),
            ra,
            fn(bx, by, ww, hh) {
              [
                @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(bx, by, ww, hh))
                  .with_text("Resolve")
                  .with_align(1),
              ]
            },
          ),
        ],
      ),
    )
  }
  @html.div(style=side_style(), kids)
}

fn status_bar(m : Model, layout : LayoutResult, emit : @cmd.Emit[Msg], suffix : String) -> @ui.Html {
  let (words, chars) = doc_words(m.doc)
  let pages_total = layout.pages.length().max(1)
  let page_now = pos_on_page(layout, m.caret.b).clamp(min=0, max=pages_total - 1) + 1
  let typos = doc_typo_count(m.doc)
  let spell_s = if typos == 0 { "No spelling issues" } else { typos.to_string() + " spelling issues" }
  @html.div(style=status_style(), [
    @html.div(style=status_item_style(), "Page " + page_now.to_string() + " of " + pages_total.to_string()),
    @html.div(style=status_item_style(), words.to_string() + " words"),
    @html.div(style=status_item_style(), chars.to_string() + " characters"),
    @html.div(style=status_item_style(), spell_s),
    @html.div(style=status_grow_style(), m.status),
    @html.div(style=status_item_style(), "Zoom"),
    bl_range_input(
      uid("zoom", suffix),
      @math.floor(m.zoom * 100.0 + 0.5),
      50.0,
      200.0,
      5.0,
      zoom_input_style(),
      emit,
      fn(v) { ZoomSlide(v) },
    ),
  ])
}

fn status_item_style() -> @style.Style {
  @style.Style::new().white_space(@style.WhiteSpace::NoWrap).shrink(0.0)
}

fn navigator_view(m : Model, emit : @cmd.Emit[Msg], suffix : String) -> @ui.Html {
  let doc = m.doc
  let max_b = m.caret.b.min(doc.blocks.length() - 1)
  let mut here = -1
  for b = 0; b <= max_b; b = b + 1 {
    match doc_para(doc, b) {
      Some(p) => if pstyle_heading(p.style) { here = b }
      None => ()
    }
  }
  let kids : Array[@html.Html] = []
  for b = 0; b < doc.blocks.length(); b = b + 1 {
    match doc_para(doc, b) {
      Some(p) =>
        if pstyle_heading(p.style) {
          let lvl = if p.style == PStyle::Title {
            0
          } else if p.style == PStyle::H1 {
            1
          } else {
            2
          }
          kids.push(
            @html.div(
              id=uid("nav" + b.to_string(), suffix),
              style=nav_item_style(lvl, here == b),
              on_click=emit(NavJump(b)),
              para_text(p),
            ),
          )
        }
      None => ()
    }
  }
  let (words, chars) = doc_words(doc)
  let read_min = @math.ceil(words.to_double() / 230.0).to_int()
  kids.push(
    @html.div(style=nav_stats_style(), [
      @html.div(style=nav_stat_line_style(), words.to_string() + " words"),
      @html.div(style=nav_stat_line_style(), chars.to_string() + " characters"),
      @html.div(style=nav_stat_line_style(), doc.comments.length().to_string() + " comments"),
      @html.div(style=nav_stat_line_style(), "about " + read_min.to_string() + " min to read"),
    ]),
  )
  @html.div(style=nav_style(), kids)
}

fn nav_stat_line_style() -> @style.Style {
  @style.Style::new().font_size(12.0).line_height(1.6)
}
