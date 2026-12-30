// The Pages editor: search bar, favourites, collapsible draggable page tree, results.

fn hid(ns : String, id : String) -> String {
  ns + id
}

fn icon_tile(p : Page, box_px : Double, font_px : Double) -> @ui.Html {
  let icons = icon_specs()
  let glyph = icons[p.icon % icons.length()].0
  @html.div(style=icon_style(box_px, font_px, p.cover), glyph)
}

fn btn_ws(m : Model, id : String) -> Int {
  if m.hover_w == id {
    @kit.WS_HOVER
  } else {
    0
  }
}

fn searchbar_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  area_w : Double,
) -> @ui.Html {
  let id = hid(ns, "search")
  let attrs = @html.Attrs::build()
    .on_focus(fn(_e) { emit(MFocusInput(id)) })
    .on_blur(fn(_e) { emit(MBlurInput(id)) })
  @html.div(style=searchbar_style(), [
    @html.input(
      input_type=@html.InputType::Search,
      id=id,
      value=m.query,
      placeholder="Search pages",
      on_input=@cmd.Emit(fn(s : String) { emit(MSearchInput(s)) }),
      on_change=@cmd.Emit(fn(s : String) { emit(MSearchCommit(s)) }),
      style=native_text_style((area_w - 12.0).max(20.0), 20.0, 12.0),
      attrs=attrs,
    ),
  ])
}

fn fav_row_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  p : Int,
) -> @ui.Html {
  let page = m.space.pages[p]
  let on = m.open[0] == p
  @html.div(
    id=hid(ns, "f" + p.to_string()),
    style=row_style(on, false, false, false, false, false, 2.0),
    on_click=emit(MFavRowClick(p)),
    [
      @html.div(style=row_x_style(), [@html.nothing]),
      icon_tile(page, 17.6, 11.0),
      @html.div(style=row_name_style(), title_of(page)),
    ],
  )
}

fn tree_zones(
  m : Model,
  emit : @cmd.Emit[Msg],
  p : Int,
) -> Array[@ui.Html] {
  let dragging = match m.drag {
    Some(DragPage(_, _, _, _)) => true
    _ => false
  }
  let out : Array[@ui.Html] = []
  if !dragging {
    out.push(@html.nothing)
    out.push(@html.nothing)
    out.push(@html.nothing)
    return out
  }
  let specs : Array[(Double, Double, Double)] = [
    (0.0, 30.0, 0.15),
    (30.0, 40.0, 0.5),
    (70.0, 30.0, 0.85),
  ]
  for sp in specs {
    let (top_pct, h_pct, frac) = sp
    let drop = page_drop_for_fraction(frac, p)
    let base = @style.Style::new()
      .absolute()
      .left(0.0)
      .height_dim(@style.Dim::pct(h_pct))
      .width_dim(@style.Dim::pct(100.0))
      .z_index(30)
    let st : @style.Style = {
      ..base,
      top: Some(@style.Dim::pct(top_pct)),
    }
    out.push(
      @html.div(
        style=st,
        attrs=@html.Attrs::build().on_mouse(
          "mousemove",
          @cmd.Emit(fn(mm : @common.Mouse) {
            emit(MPageDragOver(drop, mm.client_pos().y))
          }),
        ),
        [@html.nothing],
      ),
    )
  }
  out
}

fn tree_row_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  p : Int,
  depth : Int,
  open : Bool,
) -> @ui.Html {
  let page = m.space.pages[p]
  let on = m.open[0] == p
  let beside = !on && m.open[1] == p
  let mut ghost = false
  let mut over_before = false
  let mut over_after = false
  let mut over_into = false
  match m.drag {
    Some(DragPage(q, _, true, over)) => {
      if q == p {
        ghost = true
      }
      match over {
        Some(DropBefore(t)) => if t == p { over_before = true }
        Some(DropAfter(t)) => if t == p { over_after = true }
        Some(DropInto(t)) => if t == p { over_into = true }
        None => ()
      }
    }
    _ => ()
  }
  let pad_left = (2 + depth * 14).to_double()
  let arrow = if page.children.is_empty() {
    @html.div(style=row_x_style(), [@html.nothing])
  } else {
    @html.div(
      id=hid(ns, "x" + p.to_string()),
      style=row_x_style(),
      attrs=@html.Attrs::build().on_mouse(
        "mousedown",
        @cmd.Emit(fn(_mm : @common.Mouse) { emit(MArrowDown(p)) }),
      ),
      [ @html.div(style=tri_style(open, 7.0, sc(0x8a8a8a)), [@html.nothing]) ],
    )
  }
  let star = @html.div(
    id=hid(ns, "s" + p.to_string()),
    style=row_star_style(page.fav, m.hover_row == Some(p)),
    attrs=@html.Attrs::build().on_mouse(
      "mousedown",
      @cmd.Emit(fn(_mm : @common.Mouse) { emit(MStarDown(p)) }),
    ),
    "★",
  )
  let zones = tree_zones(m, emit, p)
  let kids : Array[@ui.Html] = [
    arrow,
    icon_tile(page, 17.6, 11.0),
    @html.div(style=row_name_style(), title_of(page)),
    star,
    zones[0],
    zones[1],
    zones[2],
  ]
  let attrs = @html.Attrs::build()
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(mm : @common.Mouse) {
        emit(MTreeRowDown(p, mm.client_pos().y))
      }),
    )
    .on_mouseenter(fn(_e) { emit(MRowHover(p)) })
    .on_mouseleave(fn(_e) { emit(MRowHover(-1)) })
  @html.div(
    id=hid(ns, "t" + p.to_string()),
    style=row_style(on, beside, ghost, over_into, over_before, over_after, pad_left),
    attrs=attrs,
    kids,
  )
}

fn collect_tree_rows(
  sp : Space,
  collapsed : Array[Int],
  parent_children : Array[Int],
  depth : Int,
  out : Array[(Int, Int, Bool)],
) -> Unit {
  if depth > 64 {
    return
  }
  for p in parent_children {
    let open = !collapsed.contains(p)
    out.push((p, depth, open))
    if open {
      collect_tree_rows(sp, collapsed, sp.pages[p].children, depth + 1, out)
    }
  }
}

fn tree_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
) -> @ui.Html {
  let sp = m.space
  let kids : Array[@ui.Html] = []
  if !m.query.is_empty() {
    kids.push(@html.div(style=tree_cap_style(), "Results"))
    let mut n = 0
    for p = 0; p < sp.pages.length(); p = p + 1 {
      let page = sp.pages[p]
      let bs = sp_blocks(sp, p)
      let mut hit : Int = -1
      for i = 0; i < bs.length(); i = i + 1 {
        if hit < 0 && has_sub(bs[i].text, m.query) {
          hit = i
        }
      }
      if !has_sub(page.title, m.query) && hit < 0 {
        continue
      }
      n = n + 1
      let snip = if hit >= 0 { bs[hit].text } else { "Title" }
      kids.push(
        @html.div(
          id=hid(ns, "r" + p.to_string()),
          style=result_style(),
          on_click=emit(MResultClick(p, hit)),
          [
            @html.div(
              style=@style.Style::new().flex_row().gap(6.0).align(@style.Align::Center),
              [ icon_tile(page, 19.2, 12.0), @html.div(title_of(page)) ],
            ),
            @html.div(style=result_snip_style(), snip),
          ],
        ),
      )
    }
    if n == 0 {
      kids.push(@html.div(style=tree_cap_style(), "Nothing matches"))
    }
  } else {
    kids.push(@html.div(style=tree_cap_style(), "Favourites"))
    for p = 0; p < sp.pages.length(); p = p + 1 {
      if sp.pages[p].fav {
        kids.push(fav_row_view(m, emit, ns, p))
      }
    }
    kids.push(@html.div(style=tree_cap_style(), "Pages"))
    let rows : Array[(Int, Int, Bool)] = []
    collect_tree_rows(sp, m.collapsed, sp.roots, 0, rows)
    for r in rows {
      let (p, depth, open) = r
      kids.push(tree_row_view(m, emit, ns, p, depth, open))
    }
    let nb_id = hid(ns, "new-page")
    kids.push(
      @html.div(style=new_wrap_style(), [
        bl_button(
          nb_id,
          "+ New page",
          wd_box_style(104.0, 24.0),
          btn_ws(m, nb_id),
          emit(MNewPageRoot),
          on_enter=emit(MHoverW(nb_id)),
          on_leave=emit(MHoverW("")),
        ),
      ]),
    )
  }
  @html.div(style=tree_style(), kids)
}
