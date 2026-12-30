// Root Blender Screen view: areas, split dividers, corner hotzones and popups.

fn view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let (areas, divs) = layout_geom(m)
  let area_kids : Array[@ui.Html] = []
  for b in areas {
    area_kids.push(sheet_editor_view(m, emit, b))
  }
  let kids : Array[@ui.Html] = []
  kids.push(
    @html.div(
      style=box_rect_style(0.0, 0.0, m.win_w, m.win_h),
      area_kids,
    ),
  )
  for d in divs {
    let did = "div-" + d.sid.to_string()
    kids.push(
      @html.div(
        id="divbar-" + d.sid.to_string(),
        style=box_rect_style(d.x, d.y, d.w, d.h)
          .bg(if m.hover_w == did { rgba_c(140, 180, 255, 0.35) } else { @style.Color::transparent() }),
        attrs=@html.Attrs::build()
          .on_mouse("mousedown", @cmd.Emit(fn(_mo : @common.Mouse) { emit(DividerGrab(d)) }))
          .on_mouseenter(fn(_ev) { emit(HoverWMsg(did)) })
          .on_mouseleave(fn(_ev) { emit(LeaveWMsg(did)) })
          ,
        [@html.nothing],
      ),
    )
  }
  for b in areas {
    kids.push(
      @html.div(
        id="azone-" + b.id.to_string(),
        style=box_rect_style(b.x + b.w - 14.0, b.y + b.h - 14.0, 14.0, 14.0),
        attrs=@html.Attrs::build()
          .on_mouse("mousedown", @cmd.Emit(fn(mo : @common.Mouse) {
            let p = mo.client_pos()
            emit(CornerGrabAt(b.id, p.x, p.y))
          }))
          ,
        [@html.nothing],
      ),
    )
  }
  // Popups occupy the last fixed slots (nothing after them to shift).
  if m.open_menu != "" {
    kids.push(dropdown_popup_view(m, emit))
  } else {
    kids.push(@html.nothing)
  }
  if m.swatch_target != "" {
    kids.push(swatch_picker_view(m, emit))
  } else {
    kids.push(@html.nothing)
  }
  if m.ed_menu_area != 0 {
    kids.push(editor_menu_view(m, emit))
  } else {
    kids.push(@html.nothing)
  }

  let root_attrs = @html.Attrs::build()
    .tabindex(0)
    .on_key("keydown", @cmd.Emit(fn(k : @common.Keyboard) { emit(KeyDownGrid(k)) }))
    .on_mouse("mousemove", @cmd.Emit(fn(mo : @common.Mouse) { emit(MouseMoveRoot(mo)) }))
    .on_mouse("mouseup", @cmd.Emit(fn(_mo : @common.Mouse) { emit(MouseUpRoot) }))

  @html.div(
    id="root",
    style=scr_style(m.win_w, m.win_h),
    attrs=root_attrs,
    kids,
  )
}
