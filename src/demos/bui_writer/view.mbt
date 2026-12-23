// Root declarative Rabbita view: Blender Screen -> Split tree areas -> regions.

fn primary_nav_area(m : Model) -> Int {
  let ids = area_ids_in_tree(m.tree)
  let mut best = -1
  for id in ids {
    if area_editor_in(m.areas, id) == "Navigator" {
      if best < 0 || id < best {
        best = id
      }
    }
  }
  if best >= 0 { best } else { ids[0] }
}

fn region_abs_style(r : Rect4, ar : AreaRect, kind : String) -> @style.Style {
  bui_region_style(kind)
    .absolute()
    .left(r.x - ar.x)
    .top(r.y - ar.y)
    .width(r.w)
    .height(r.h)
}

fn render_area(m : Model, layout : LayoutResult, ar : AreaRect, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let ed = area_editor_in(m.areas, ar.id)
  let area_style = @style.Style::new()
    .absolute()
    .left(ar.x)
    .top(ar.y)
    .width(ar.w)
    .height(ar.h)
    .bg(col(0x303030))
    .overflow(@style.Overflow::Hidden)
    .border_box()
  if ed == "Navigator" {
    let nav_p = primary_nav_area(m)
    let nsuffix = if ar.id == nav_p { "" } else { "-a" + ar.id.to_string() }
    @html.div(id="area-" + ar.id.to_string(), style=area_style, [
      area_bar_navigator(m, emit, ar.id, ar.w),
      @html.div(
        style=region_abs_style({ x: ar.x, y: ar.y + 26.0, w: ar.w, h: (ar.h - 26.0).max(0.0) }, ar, "main"),
        [navigator_view(m, emit, nsuffix)],
      ),
    ])
  } else {
    let dsuffix = if ar.id == primary_doc_area(m) { "" } else { "-a" + ar.id.to_string() }
    let dr = doc_regions(m, ar)
    let hr = region_abs_style(dr.header, ar, "header")
    let header_view = @html.div(style=hr, [
      tabs_view(m, emit, ar.id, dsuffix, ar.w),
      @html.div(style=row_style(33.0).bg(col(0x262626)).width(dr.header.w), [ribbon_view(m, emit, dsuffix)]),
    ])
    let ruler_view_opt = if m.ruler {
      let (_, rx) = ruler_rect_x_for(m, ar.id)
      @html.div(style=region_abs_style(dr.ruler, ar, "tool_header"), [
        ruler_view(m, ar.id, dsuffix, dr.ruler, rx, emit),
      ])
    } else {
      @html.nothing
    }
    let sidebar_opt = if m.side != Side::Closed {
      let inner = match m.side {
        Side::Find => find_panel(m, emit, dsuffix)
        Side::Comments => comments_panel(m, emit, dsuffix)
        Side::Closed => @html.nothing
      }
      @html.div(
        id=uid("sidebar", dsuffix),
        style=region_abs_style(dr.sidebar, ar, "sidebar"),
        [inner],
      )
    } else {
      @html.nothing
    }
    let footer_view = @html.div(style=region_abs_style(dr.footer, ar, "footer"), [
      status_bar(m, layout, emit, dsuffix),
    ])
    let main_style0 = region_abs_style(dr.main, ar, "main").bg(col(0x1f1f1f))
    let main_view = @html.div(style=main_style0, [
      pages_view(m, layout, ar.id, dr.main, emit),
    ])
    @html.div(id="area-" + ar.id.to_string(), style=area_style, [
      header_view,
      ruler_view_opt,
      sidebar_opt,
      footer_view,
      main_view,
    ])
  }
}

fn divider_view(d : SplitDiv, m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let active = m.drag_split_idx == d.idx
  let bgc = if active { col_a(0x4772b3, 0.65) } else { @style.Color::transparent() }
  let attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse("mousedown", @cmd.Emit(fn(_ev : @common.Mouse) { emit(SplitDragDown(d.idx)) }))
    .on_mouse("mousemove", @cmd.Emit(fn(ev : @common.Mouse) {
      if m.drag_split_idx == d.idx {
        emit(SplitDragMove(ev.client_pos().x, ev.client_pos().y))
      } else {
        @cmd.none
      }
    }))
    .on_mouse("mouseup", @cmd.Emit(fn(_ev : @common.Mouse) { emit(SplitDragUp) }))
  @html.div(
    id="split-divider-" + d.idx.to_string(),
    style=@style.Style::new()
      .absolute()
      .left(d.x)
      .top(d.y)
      .width(d.w)
      .height(d.h)
      .bg(bgc)
      .z_index(50),
    attrs=attrs,
    [@html.nothing],
  )
}

fn view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let layout = layout_doc(m.doc, m.zoom)
  let areas_html : Array[@html.Html] = []
  for ar in area_rects(m) {
    areas_html.push(render_area(m, layout, ar, emit))
  }
  let screen_div = @html.div(
    id="screen",
    class="screen",
    style=screen_style(m.win_w, m.win_h),
    areas_html,
  )
  let root_kids : Array[@html.Html] = [screen_div]
  for d in split_divs(m) {
    root_kids.push(divider_view(d, m, emit))
  }
  // Fixed palette slots as last root children (above screen, unique ids).
  let pal_pr = find_area_rect(m, primary_doc_area(m))
  for pv in ribbon_overlay_palettes(m, emit, pal_pr.x, pal_pr.y) {
    root_kids.push(pv)
  }
  let root_attrs = @html.Attrs::build()
    .tabindex(0)
    .on_mouse("mouseup", @cmd.Emit(fn(_ev : @common.Mouse) { emit(AnyMouseUp) }))
  @html.div(
    id="root",
    style=html_body_style(m.win_w, m.win_h)
      .relative()
      .bg(col(0x161616))
      .overflow(@style.Overflow::Hidden)
      .border_box(),
    attrs=root_attrs,
    root_kids,
  )
}
