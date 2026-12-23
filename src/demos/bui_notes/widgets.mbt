// Blender native widget canvases (`@ui.canvas` + `@kit.WidgetDraw`) with Rabbita events.

fn wd_canvas(
  id : String,
  style : @style.Style,
  attrs : @html.Attrs,
  make : (Double, Double, Double, Double) -> Array[@kit.WidgetDraw],
) -> @ui.Html {
  @ui.canvas(
    id,
    fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
      let lw = @math.ceil(x + w).to_int() - @math.floor(x).to_int()
      let lh = @math.ceil(y + h).to_int() - @math.floor(y).to_int()
      if lw <= 0 || lh <= 0 {
        return
      }
      match @kit.Raster::new(lw, lh) {
        Some(off) => {
          off.set_alpha(true)
          let ox = x - @math.floor(x)
          let oy = y - @math.floor(y)
          let list = make(ox, oy, w, h)
          for wd in list {
            off.draw_widget(wd)
          }
          let px = off.pixels()
          let _ = off.free()
          match px {
            Some(bytes) =>
              r.image(
                @math.floor(x),
                @math.floor(y),
                lw.to_double(),
                lh.to_double(),
                bytes,
                lw,
                lh,
              )
            None => ()
          }
        }
        None => ()
      }
    },
    style=style,
    attrs=attrs,
  )
}

fn wd_rgba(r : Int, g : Int, b : Int, a? : Double) -> @kit.Rgba {
  @kit.Rgba::new(
    r.to_double() / 255.0,
    g.to_double() / 255.0,
    b.to_double() / 255.0,
    a.unwrap_or(1.0),
  )
}

fn wd_hex_rgba(h : Int) -> @kit.Rgba {
  wd_rgba((h >> 16) & 255, (h >> 8) & 255, h & 255, a=1.0)
}

fn wd_box_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().width(w).height(h).shrink(0.0).border_box()
}

fn bl_button(
  id : String,
  label : String,
  style : @style.Style,
  state : Int,
  on_click : @cmd.Cmd,
  on_enter? : @cmd.Cmd,
  on_leave? : @cmd.Cmd,
) -> @ui.Html {
  let ec = on_enter.unwrap_or(@cmd.none)
  let lc = on_leave.unwrap_or(@cmd.none)
  wd_canvas(
    id,
    style,
    @html.Attrs::build()
      .on_click(fn(_ev) { on_click })
      .on_mouseenter(fn(_ev) { ec })
      .on_mouseleave(fn(_ev) { lc }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_BUTTON, @kit.RectF::new(x, y, w, h))
        .with_text(label)
        .with_state(state)
        .with_align(1),
      ]
    },
  )
}

fn bl_menu_btn(
  id : String,
  label : String,
  w : Double,
  h : Double,
  state : Int,
  on_down : @cmd.Cmd,
  on_enter? : @cmd.Cmd,
  on_leave? : @cmd.Cmd,
) -> @ui.Html {
  let ec = on_enter.unwrap_or(@cmd.none)
  let lc = on_leave.unwrap_or(@cmd.none)
  wd_canvas(
    id,
    wd_box_style(w, h),
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(_m : @common.Mouse) { on_down }))
      .on_mouseenter(fn(_e) { ec })
      .on_mouseleave(fn(_e) { lc }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU, @kit.RectF::new(x, y, w, h))
        .with_text(label)
        .with_state(state),
      ]
    },
  )
}

fn bl_menu_item_row(
  id : String,
  label : String,
  text2 : String,
  w : Double,
  h : Double,
  state : Int,
  on_down : @cmd.Cmd,
  on_enter? : @cmd.Cmd,
  on_leave? : @cmd.Cmd,
) -> @ui.Html {
  let enter_c = on_enter.unwrap_or(@cmd.none)
  let leave_c = on_leave.unwrap_or(@cmd.none)
  wd_canvas(
    id,
    wd_box_style(w, h),
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(_m : @common.Mouse) { on_down }))
      .on_mouseenter(fn(_e) { enter_c })
      .on_mouseleave(fn(_e) { leave_c }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU_ITEM, @kit.RectF::new(x, y, w, h))
        .with_text(label)
        .with_text2(text2)
        .with_value(0.0)
        .with_state(state),
      ]
    },
  )
}

fn bl_menu_back(id : String, w : Double, h : Double) -> @ui.Html {
  wd_canvas(
    id,
    wd_box_style(w, h),
    @html.Attrs::build(),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_MENU_BACK, @kit.RectF::new(x, y, w, h))
        .with_corners(15),
      ]
    },
  )
}

fn bl_checkbox(
  id : String,
  checked : Bool,
  w : Double,
  h : Double,
  state : Int,
  on_down : @cmd.Cmd,
  on_enter? : @cmd.Cmd,
  on_leave? : @cmd.Cmd,
) -> @ui.Html {
  let st = state | (if checked { @kit.WS_SELECTED } else { 0 })
  let ec = on_enter.unwrap_or(@cmd.none)
  let lc = on_leave.unwrap_or(@cmd.none)
  wd_canvas(
    id,
    wd_box_style(w, h),
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(_m : @common.Mouse) { on_down }))
      .on_mouseenter(fn(_e) { ec })
      .on_mouseleave(fn(_e) { lc })
      .set_str("data-checked", if checked { "1" } else { "0" }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(
          @kit.WIDGET_CHECKBOX,
          @kit.RectF::new(x + 1.0, y + 1.0, w - 2.0, h - 2.0),
        ).with_state(st),
      ]
    },
  )
}

fn bl_swatch(
  id : String,
  col_hex : Int,
  w : Double,
  h : Double,
  state : Int,
  on_down : @cmd.Cmd,
  on_enter? : @cmd.Cmd,
  on_leave? : @cmd.Cmd,
) -> @ui.Html {
  let ec = on_enter.unwrap_or(@cmd.none)
  let lc = on_leave.unwrap_or(@cmd.none)
  wd_canvas(
    id,
    wd_box_style(w, h),
    @html.Attrs::build()
      .on_mouse("mousedown", @cmd.Emit(fn(_m : @common.Mouse) { on_down }))
      .on_mouseenter(fn(_e) { ec })
      .on_mouseleave(fn(_e) { lc }),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_SWATCH, @kit.RectF::new(x, y, w, h))
        .with_color(wd_hex_rgba(col_hex))
        .with_state(state)
        .with_corners(15),
      ]
    },
  )
}

fn bl_progress(id : String, frac : Double, w : Double, h : Double) -> @ui.Html {
  wd_canvas(
    id,
    wd_box_style(w, h),
    @html.Attrs::build(),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_PROGRESS, @kit.RectF::new(x, y, w, h))
        .with_value(frac.clamp(min=0.0, max=1.0))
        .with_corners(15),
      ]
    },
  )
}

fn bl_number(
  id : String,
  val_str : String,
  w : Double,
  h : Double,
  state : Int,
  attrs : @html.Attrs,
) -> @ui.Html {
  wd_canvas(
    id,
    wd_box_style(w, h),
    attrs.set_str("data-est", val_str),
    fn(x, y, w, h) {
      [
        @kit.WidgetDraw::new(@kit.WIDGET_NUMBER, @kit.RectF::new(x, y, w, h))
        .with_text("")
        .with_text2(val_str)
        .with_state(state),
      ]
    },
  )
}

struct PopupRow {
  id : String
  label : String
  text2 : String
  cmd : @cmd.Cmd
}

/// A Blender dropdown popup (`WIDGET_MENU_BACK` + `WIDGET_MENU_ITEM` rows).
/// Placed absolutely by the caller; rows trigger on `mousedown`.
fn dropdown_popup(
  key : String,
  x : Double,
  y : Double,
  w : Double,
  rows : Array[PopupRow],
  hover_w : String,
  active_idx : Int,
  hover_enter : (String) -> @cmd.Cmd,
  hover_leave : (String) -> @cmd.Cmd,
) -> @ui.Html {
  let row_h = 22.0
  let h = rows.length().to_double() * row_h + 8.0
  let kids : Array[@ui.Html] = []
  let mut any_hov = false
  for r in rows {
    if hover_w == r.id {
      any_hov = true
    }
  }
  for i = 0; i < rows.length(); i = i + 1 {
    let r = rows[i]
    let st = if hover_w == r.id || (!any_hov && i == active_idx) {
      @kit.WS_HOVER
    } else {
      0
    }
    kids.push(
      bl_menu_item_row(
        r.id,
        r.label,
        r.text2,
        w - 8.0,
        row_h,
        st,
        r.cmd,
        on_enter=hover_enter(r.id),
        on_leave=hover_leave(r.id),
      ),
    )
  }
  @html.div(
    style=@style.Style::new()
      .absolute()
      .left(x)
      .top(y)
      .width(w)
      .height(h)
      .z_index(80),
    attrs=@html.Attrs::build(),
    [
      bl_menu_back(key + "-back", w, h),
      @html.div(
        style=@style.Style::new()
          .absolute()
          .left(0.0)
          .top(0.0)
          .flex_col()
          .padding(@style.Edge::all(4.0))
          .width(w)
          .height(h)
          .border_box(),
        kids,
      ),
    ],
  )
}

fn swatch_presets() -> Array[Int] {
  [
    0xe5484d, 0x46a758, 0x3e63dd, 0x0b9ed6,
    0x4772b3, 0x8a5cc2, 0xc28a2e, 0xd0643b,
    0xf2c14e, 0xd6409f, 0x6b7280, 0x5a7db8,
  ]
}

/// Preset Blender color palette popup for `ColorSwatch` swatches.
fn swatch_palette(
  key : String,
  x : Double,
  y : Double,
  on_pick : (Int) -> @cmd.Cmd,
) -> @ui.Html {
  let presets = swatch_presets()
  let sw_w = 34.0
  let sw_h = 22.0
  let gap = 6.0
  let cols = 4
  let w = 4.0 * sw_w + 3.0 * gap + 12.0
  let h = 3.0 * sw_h + 2.0 * gap + 12.0
  let rows : Array[@ui.Html] = []
  for r = 0; r < 3; r = r + 1 {
    let cells : Array[@ui.Html] = []
    for c = 0; c < cols; c = c + 1 {
      let i = r * cols + c
      let col = presets[i]
      cells.push(
        bl_swatch(
          key + "-" + i.to_string(),
          col,
          sw_w,
          sw_h,
          0,
          on_pick(col),
        ),
      )
    }
    rows.push(
      @html.div(
        style=@style.Style::new().flex_row().gap(gap).height(sw_h),
        [..cells],
      ),
    )
  }
  @html.div(
    style=@style.Style::new()
      .absolute()
      .left(x)
      .top(y)
      .width(w)
      .height(h)
      .z_index(80),
    [
      bl_menu_back(key + "-back", w, h),
      @html.div(
        style=@style.Style::new()
          .absolute()
          .left(0.0)
          .top(0.0)
          .flex_col()
          .gap(gap)
          .padding(@style.Edge::all(6.0))
          .width(w)
          .height(h)
          .border_box(),
        rows,
      ),
    ],
  )
}
