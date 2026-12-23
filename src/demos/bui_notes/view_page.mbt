// Page editor regions (header, properties sidebar, footer) and block sheet.

fn tog_view(
  id : String,
  label : String,
  on : Bool,
  on_click : @cmd.Cmd,
) -> @ui.Html {
  @html.div(style=tbtn_style(on), id=id, on_click=on_click, label)
}

fn page_header(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
) -> @ui.Html {
  let sp = m.space
  let p = m.open[slot]
  let trail = sp_trail(sp, p)
  let kids : Array[@ui.Html] = []
  for k = 0; k < trail.length(); k = k + 1 {
    let q = trail[k]
    if k > 0 {
      kids.push(@html.div(style=sep_style(), "/"))
    }
    let cid = hid(ns, "crumb" + slot.to_string() + "_" + q.to_string())
    kids.push(
      @html.div(
        id=cid,
        style=crumb_style(),
        on_click=emit(MCrumbOpen(slot, q)),
        title_of(sp.pages[q]),
      ),
    )
  }
  kids.push(@html.div(style=spacer_style(), [@html.nothing]))
  let fav_id = hid(ns, "fav" + slot.to_string())
  kids.push(
    tog_view(fav_id, "★ Favourite", sp.pages[p].fav, emit(MFavToggleSlot(slot))),
  )
  let swap_id = hid(ns, "swap" + slot.to_string())
  kids.push(
    bl_button(
      swap_id,
      "⇄ Swap",
      wd_box_style(66.0, 20.0),
      btn_ws(m, swap_id),
      emit(MSwapOpen),
      on_enter=emit(MHoverW(swap_id)),
      on_leave=emit(MHoverW("")),
    ),
  )
  if slot != 1 {
    let sub_id = hid(ns, "sub" + slot.to_string())
    kids.push(
      bl_button(
        sub_id,
        "+ Subpage",
        wd_box_style(86.0, 20.0),
        btn_ws(m, sub_id),
        emit(MSubpageNew(slot)),
        on_enter=emit(MHoverW(sub_id)),
        on_leave=emit(MHoverW("")),
      ),
    )
    let prop_id = hid(ns, "props" + slot.to_string())
    kids.push(
      tog_view(prop_id, "Properties", m.props, emit(MPropsToggle)),
    )
    let undo_id = hid(ns, "undo" + slot.to_string())
    kids.push(
      bl_button(
        undo_id,
        "Undo",
        wd_box_style(52.0, 20.0),
        btn_ws(m, undo_id),
        emit(MUndoStep(true)),
        on_enter=emit(MHoverW(undo_id)),
        on_leave=emit(MHoverW("")),
      ),
    )
    let redo_id = hid(ns, "redo" + slot.to_string())
    kids.push(
      bl_button(
        redo_id,
        "Redo",
        wd_box_style(52.0, 20.0),
        btn_ws(m, redo_id),
        emit(MUndoStep(false)),
        on_enter=emit(MHoverW(redo_id)),
        on_leave=emit(MHoverW("")),
      ),
    )
  }
  @html.div(style=bar_style(), kids)
}

fn page_footer(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
  area_w : Double,
) -> @ui.Html {
  let _ = emit
  let sp = m.space
  let p = m.open[slot]
  let bs = sp_blocks(sp, p)
  let info = match sp.pages[p].body {
    BodyBlocks(_) =>
      bs.length().to_string() +
      " blocks · " +
      word_count(bs).to_string() +
      " words"
    BodyDb(db) => {
      let mut done = 0
      for t in db.tasks {
        if t.status == StDone {
          done = done + 1
        }
      }
      db.tasks.length().to_string() +
      " tasks · " +
      done.to_string() +
      " done"
    }
  }
  let sel_here = match m.sel {
    Some(s) => s.slot == slot
    None => false
  }
  let status = if sel_here || slot == 0 { m.status } else { "" }
  let hint = if slot == 0 {
    "Ctrl+click a page to open it beside"
  } else {
    "Side page"
  }
  @html.div(style=foot_style().width(area_w), [
    @html.div(id=hid(ns, "foot-info" + slot.to_string()), style=foot_item_style(), info),
    @html.div(
      id=hid(ns, "status" + slot.to_string()),
      style=foot_grow_style(),
      status,
    ),
    @html.div(style=foot_item_style(), hint),
  ])
}

fn props_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
) -> @ui.Html {
  let p = m.open[slot]
  let page = m.space.pages[p]
  let kids : Array[@ui.Html] = []
  kids.push(@html.div(style=side_h4_style(), "Page"))
  let icon_lbl = {
    let icons = icon_specs()
    let ic = page.icon % icons.length()
    icons[ic].0 + " " + icons[ic].1
  }
  let icon_dd_id = hid(ns, "icon" + slot.to_string())
  kids.push(
    @html.div(style=side_line_style(), [
      @html.div(style=side_k_style(), "Icon"),
      bl_menu_btn(
        icon_dd_id,
        icon_lbl,
        160.0,
        20.0,
        btn_ws(m, icon_dd_id),
        emit(MDdToggle(icon_dd_id)),
        on_enter=emit(MHoverW(icon_dd_id)),
        on_leave=emit(MHoverW("")),
      ),
    ]),
  )
  let cover_id = hid(ns, "cover" + slot.to_string())
  kids.push(
    @html.div(style=side_line_style(), [
      @html.div(style=side_k_style(), "Cover"),
      bl_swatch(
        cover_id,
        page.cover,
        160.0,
        22.0,
        btn_ws(m, cover_id),
        emit(MSwatchToggle(cover_id)),
        on_enter=emit(MHoverW(cover_id)),
        on_leave=emit(MHoverW("")),
      ),
    ]),
  )
  let pfav_id = hid(ns, "pfav" + slot.to_string())
  kids.push(
    @html.div(style=side_line_style(), [
      bl_checkbox(
        pfav_id,
        page.fav,
        20.0,
        20.0,
        btn_ws(m, pfav_id),
        emit(MSetFavSlot(slot, !page.fav)),
      ),
      @html.div(style=nowrap_item_style(), "Favourite"),
    ]),
  )
  match page.body {
    BodyBlocks(b) => {
      let mut todos = 0
      let mut done = 0
      for blk in b {
        match blk.kind {
          Todo(d) => {
            todos = todos + 1
            if d {
              done = done + 1
            }
          }
          _ => ()
        }
      }
      kids.push(@html.div(style=side_h4_style(), "Stats"))
      kids.push(
        @html.div(style=side_stat_style(), [
          @html.div(
            b.length().to_string() + " blocks, " + word_count(b).to_string() + " words",
          ),
          @html.div(done.to_string() + " of " + todos.to_string() + " to-dos done"),
          @html.div(page.children.length().to_string() + " subpages"),
        ]),
      )
      if todos > 0 {
        kids.push(
          bl_progress(
            hid(ns, "progress" + slot.to_string()),
            done.to_double() / todos.to_double(),
            230.0,
            16.0,
          ),
        )
      }
    }
    BodyDb(db) => {
      kids.push(@html.div(style=side_h4_style(), "Tag colours"))
      for k = 0; k < db.tags.length(); k = k + 1 {
        let tag = db.tags[k]
        let tc_id = hid(ns, "tc" + slot.to_string() + "_" + k.to_string())
        kids.push(
          @html.div(style=side_line_style(), [
            @html.div(style=side_k_style(), tag.name),
            bl_swatch(
              tc_id,
              tag.color,
              160.0,
              22.0,
              btn_ws(m, tc_id),
              emit(MSwatchToggle(tc_id)),
              on_enter=emit(MHoverW(tc_id)),
              on_leave=emit(MHoverW("")),
            ),
          ]),
        )
      }
    }
  }
  kids.push(@html.div(style=side_h4_style(), "Keys"))
  kids.push(
    @html.div(style=side_keys_style(), [
      @html.div("/  block menu · Esc closes it"),
      @html.div("# ## ###  headings · - 1.  lists"),
      @html.div("[]  to-do · >  quote · +  toggle"),
      @html.div("Tab / Shift+Tab  indent"),
      @html.div("Alt+↑ ↓  move · drag ∷ to reorder"),
      @html.div("Double-click  edit in a field"),
      @html.div("Ctrl+Z / Ctrl+Y  undo, redo"),
    ]),
  )
  @html.div(style=side_style(), kids)
}

/// Fixed 2-slot typed text + caret content inside a `.txt`-like flex row.
fn typed_slots(
  text : String,
  caret : Bool,
  placeholder : String,
  fs : Double,
  strike : Bool,
  avail_w : Double,
  family? : String,
  bold? : Bool,
  ls? : Double,
) -> Array[@ui.Html] {
  let lsp = ls.unwrap_or(0.0)
  let c0 = if text.is_empty() {
    if caret {
      @html.div(style=caret_style(fs), [@html.nothing])
    } else {
      @html.nothing
    }
  } else {
    let fl : Int = if bold.unwrap_or(false) { 1 } else { 0 }
    let tw = @kit.text_measure(text, family=family.unwrap_or(""), size=fs, flags=fl)
    let twl = tw + text.length().to_double() * lsp
    let max_wrap = (avail_w - (if caret { 4.0 } else { 0.0 })).max(12.0)
    let ww = (twl + 2.0).min(max_wrap).max(4.0)
    let line : @ui.Html = if strike {
      @html.div(style=strike_style(fs), [@html.nothing])
    } else {
      @html.nothing
    }
    @html.div(style=txt_text_wrap_style().width(ww), [@html.text(text), line])
  }
  let c1 = if text.is_empty() && caret {
    @html.span(style=empty_style(), placeholder)
  } else if !text.is_empty() && caret {
    @html.div(style=caret_style(fs), [@html.nothing])
  } else {
    @html.nothing
  }
  [c0, c1]
}

fn slash_menu_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  items : Array[Int],
) -> @ui.Html {
  let cap = if items.is_empty() { "No results" } else { "Basic blocks" }
  let specs = kind_specs()
  let item_kids : Array[@ui.Html] = []
  for n = 0; n < items.length(); n = n + 1 {
    let k = items[n]
    let on = n == slash_highlight(m.menu, items.length())
    let (_, name, hint) = specs[k]
    item_kids.push(
      @html.div(
        id=hid(ns, "m" + k.to_string()),
        style=menu_item_style(on),
        attrs=@html.Attrs::build().on_mouse(
          "mousedown",
          @cmd.Emit(fn(_mm : @common.Mouse) { emit(MMenuPick(k)) }),
        ),
        [
          @html.div(style=@style.Style::new(), name),
          @html.div(style=menu_hint_style(on), hint),
        ],
      ),
    )
  }
  @html.div(style=menu_style(), [
    @html.div(style=menu_cap_style(), cap),
    @html.div(style=@style.Style::new().flex_col(), item_kids),
  ])
}

fn block_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
  i : Int,
  b : Block,
  number : Int,
  inner_w : Double,
) -> @ui.Html {
  let selected = sel_block(m) == Some(i) &&
    m.sel == Some({ slot, at: AtBlock(i) })
  let mut ghost = false
  let mut drop = false
  match m.drag {
    Some(DragBlock(s, from, to)) =>
      if s == slot {
        if from == i {
          ghost = true
        }
        if to == i && to != from && to != from + 1 {
          drop = true
        }
      }
    _ => ()
  }
  let gid = hid(ns, "g" + slot.to_string() + "_" + i.to_string())
  let blk_hov = m.hover_block == Some(i) && m.hover_blk_slot == slot
  let grip_hov = m.hover_w == gid
  let grip = @html.div(
    id=gid,
    style=grip_style(blk_hov || selected || grip_hov, grip_hov),
    attrs=@html.Attrs::build()
      .on_mouse(
        "mousedown",
        @cmd.Emit(fn(mm : @common.Mouse) { emit(MGripDown(slot, i, mm.client_pos().y)) }),
      )
      .on_mouseenter(fn(_e) { emit(MHoverW(gid)) })
      .on_mouseleave(fn(_e) { emit(MHoverW("")) }),
    "∷",
  )
  let fs = match b.kind {
    H1 => 24.0
    H2 => 19.0
    H3 => 16.0
    Code => 13.0
    Image => 12.0
    _ => 15.0
  }
  let mark_w = 24.0
  let body_w = (inner_w - b.indent.to_double() * 24.0 - 26.0).max(40.0)
  let body_pad_x = if b.kind == Callout { 24.0 } else { 0.0 }
  let prefix_w = match b.kind {
    Todo(_) => 26.0
    Toggle(_) => 24.0
    Bullet | Number => mark_w + 6.0
    Callout => 26.0
    _ => 0.0
  }
  let txt_w = if b.kind == Image {
    body_w
  } else {
    (body_w - body_pad_x - prefix_w).max(20.0)
  }
  let txt_pad_x = match b.kind {
    Quote => 15.0
    Code => 24.0
    _ => 0.0
  }
  let txt_avail = (txt_w - txt_pad_x).max(16.0)
  let tstyle = txt_style(b.kind)
    .width(txt_w)
    .basis(
      if b.kind == Image {
        @style.Dim::auto_()
      } else {
        @style.Dim::px(txt_w)
      },
    )
    .grow(0.0)
    .shrink(0.0)
  let text_el : @ui.Html = if m.field == Some((slot, i)) {
    let fe_id = hid(ns, "fe" + slot.to_string() + "_" + i.to_string())
    let ist = native_text_style(txt_avail, 30.0, 13.0)
      .grow(0.0)
      .shrink(0.0)
      .width(txt_avail)
      .basis(@style.Dim::px(txt_avail))
      .height(30.0)
      .border(side_border(1.0, 1.0, 1.0, 1.0, sc(0x5b8ff0)))
    @html.div(id=hid(ns, "txt" + slot.to_string() + "_" + i.to_string()), style=tstyle, [
      @html.input(
        input_type=@html.InputType::Text,
        id=fe_id,
        value=b.text,
        on_input=@cmd.Emit(fn(s : String) { emit(MFieldInput(slot, i, s)) }),
        on_change=@cmd.Emit(fn(_s : String) { emit(MFieldCommit) }),
        style=ist,
        attrs=@html.Attrs::build()
          .on_focus(fn(_e) { emit(MFocusInput(fe_id)) })
          .on_blur(fn(_e) { emit(MBlurInput(fe_id)) }),
      ),
    ])
  } else {
    @html.div(
      id=hid(ns, "txt" + slot.to_string() + "_" + i.to_string()),
      style=tstyle,
      typed_slots(
        b.text,
        selected,
        kind_placeholder(b.kind),
        fs,
        b.kind == Todo(true),
        txt_avail,
        family=if b.kind == Code { "Consolas" } else { "" },
        bold=b.kind == H1 || b.kind == H2 || b.kind == H3,
      ),
    )
  }
  let body_kids : Array[@ui.Html] = match b.kind {
    Todo(done) => {
      let cb_id = hid(ns, "cb" + slot.to_string() + "_" + i.to_string())
      [
        bl_checkbox(
          cb_id,
          done,
          20.0,
          22.0,
          btn_ws(m, cb_id),
          emit(MTodoDown(slot, i)),
          on_enter=emit(MHoverW(cb_id)),
          on_leave=emit(MHoverW("")),
        ),
        text_el,
      ]
    }
    Toggle(open) => {
      let tg_id = hid(ns, "tg" + slot.to_string() + "_" + i.to_string())
      [
        @html.div(
          id=tg_id,
          style=arrow_style(),
          attrs=@html.Attrs::build().on_mouse(
            "mousedown",
            @cmd.Emit(fn(_mm : @common.Mouse) { emit(MToggleFoldDown(slot, i)) }),
          ),
          [ @html.div(style=tri_style(open, 8.0, sc(0xb0b0b0)), [@html.nothing]) ],
        ),
        text_el,
      ]
    }
    Bullet => [ @html.div(style=mark_style(mark_w), "•"), text_el ]
    Number => [ @html.div(style=mark_style(mark_w), number.to_string() + "."), text_el ]
    Callout => [ @html.div(style=callout_icon_style(), "!"), text_el ]
    Divider => [ @html.div(style=rule_style(), [@html.nothing]) ]
    Image =>
      [
        @html.div(style=img_wrap_style().width(body_w).basis(@style.Dim::px(body_w)), [
          @html.div(style=img_frame_style(), "Image placeholder · 16 : 9"),
          text_el,
        ]),
      ]
    _ => [text_el]
  }
  let body_div = @html.div(
    id=hid(ns, "body" + slot.to_string() + "_" + i.to_string()),
    style=body_style(b.kind == Callout)
      .width(body_w)
      .basis(@style.Dim::px(body_w))
      .grow(0.0)
      .shrink(0.0),
    body_kids,
  )
  let dragging_slot = match m.drag {
    Some(DragBlock(s, _, _)) => s == slot
    _ => false
  }
  let mk_half = fn(above : Bool, top_pct : Double) -> @ui.Html {
    if !dragging_slot {
      @html.nothing
    } else {
      let base = @style.Style::new()
        .absolute()
        .left(0.0)
        .height_dim(@style.Dim::pct(50.0))
        .width_dim(@style.Dim::pct(100.0))
        .z_index(40)
      let st : @style.Style = { ..base, top: Some(@style.Dim::pct(top_pct)) }
      @html.div(
        style=st,
        attrs=@html.Attrs::build().on_mouse(
          "mousemove",
          @cmd.Emit(fn(_mm : @common.Mouse) { emit(MBlockDragOver(slot, i, above)) }),
        ),
        [@html.nothing],
      )
    }
  }
  let attrs = @html.Attrs::build()
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(_mm : @common.Mouse) { emit(MBlockPress(slot, i)) }),
    )
    .on_dblclick(fn(_e) { emit(MBlockDblClick(slot, i)) })
    .on_mouseenter(fn(_e) { emit(MBlockHover(slot, i)) })
    .on_mouseleave(fn(_e) { emit(MBlockHover(slot, -1)) })
  @html.div(
    id=hid(ns, "b" + slot.to_string() + "_" + i.to_string()),
    class="blk " + kind_class(b.kind),
    style=blk_style(selected, ghost, drop, b.indent).width(inner_w),
    attrs=attrs,
    [grip, body_div, mk_half(true, 0.0), mk_half(false, 50.0)],
  )
}

fn blocks_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
  blocks : Array[Block],
  inner_w : Double,
) -> Array[@ui.Html] {
  let hide = hidden_blocks(blocks)
  let out : Array[@ui.Html] = []
  let mut number = 0
  for i = 0; i < blocks.length(); i = i + 1 {
    let b = blocks[i]
    if b.kind == Number {
      number = number + 1
    } else if b.indent == 0 {
      number = 0
    }
    if hide[i] {
      continue
    }
    out.push(block_view(m, emit, ns, slot, i, b, number, inner_w))
    if m.sel == Some({ slot, at: AtBlock(i) }) && b.text.has_prefix("/") {
      let q = b.text[1:].to_owned()
      let specs = kind_specs()
      let items : Array[Int] = []
      for k = 0; k < specs.length(); k = k + 1 {
        if has_sub(specs[k].1, q) {
          items.push(k)
        }
      }
      out.push(slash_menu_view(m, emit, ns, items))
    }
  }
  let n = blocks.length()
  let drop = match m.drag {
    Some(DragBlock(s, from, to)) => s == slot && to == n && from + 1 != n
    _ => false
  }
  let tail_id = hid(ns, "tail" + slot.to_string())
  out.push(
    @html.div(
      id=tail_id,
      style=tail_style(drop, m.hover_w == tail_id),
      attrs=@html.Attrs::build()
        .on_mouse(
          "mousedown",
          @cmd.Emit(fn(_mm : @common.Mouse) { emit(MTailDown(slot)) }),
        )
        .on_mouse(
          "mousemove",
          @cmd.Emit(fn(_mm : @common.Mouse) { emit(MTailDragOver(slot)) }),
        )
        .on_mouseenter(fn(_e) { emit(MHoverW(tail_id)) })
        .on_mouseleave(fn(_e) { emit(MHoverW("")) }),
      "Click to add a block",
    ),
  )
  out
}

fn page_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
  pane_w : Double,
) -> @ui.Html {
  let p = m.open[slot]
  let page = m.space.pages[p]
  let title_sel = m.sel == Some({ slot, at: AtTitle })
  let meta = match page.body {
    BodyBlocks(b) =>
      page.children.length().to_string() +
      " subpages · " +
      word_count(b).to_string() +
      " words"
    BodyDb(_) => "Database · drag cards between columns on the board"
  }
  let inner_w = sheet_inner_w(pane_w)
  let tstyle = title_style().flex_row().align(@style.Align::Center).width(inner_w)
  let sheet_kids : Array[@ui.Html] = []
  sheet_kids.push(
    @html.div(
      style=big_icon_style(page.cover),
      icon_specs()[page.icon % icon_specs().length()].0,
    ),
  )
  sheet_kids.push(
    @html.div(
      id=hid(ns, "title" + slot.to_string()),
      style=tstyle,
      attrs=@html.Attrs::build().on_mouse(
        "mousedown",
        @cmd.Emit(fn(_mm : @common.Mouse) { emit(MTitleDown(slot)) }),
      ),
      typed_slots(page.title, title_sel, "Untitled", 30.0, false, inner_w, bold=true, ls=-0.6),
    ),
  )
  sheet_kids.push(@html.div(style=meta_style().width(inner_w), meta))
  match page.body {
    BodyBlocks(b) =>
      for bv in blocks_view(m, emit, ns, slot, b, inner_w) {
        sheet_kids.push(bv)
      }
    BodyDb(db) => sheet_kids.push(db_view(m, emit, ns, slot, db, pane_w))
  }
  @html.div(id=hid(ns, "pane" + slot.to_string()), style=pane_style(), [
    @html.div(
      id=hid(ns, "cover-band" + slot.to_string()),
      style=cover_style(page.cover),
      [@html.nothing],
    ),
    @html.div(style=sheet_style(pane_w), sheet_kids),
  ])
}
