// Typed `Style` translations of `_analysis/wave3_css/bui_files.css` (91 selector
// rules + 2 keyframes). No CSS strings, no inline `style()`, no `<style>` tags.

fn rgb8(h : Int) -> @style.Color {
  @style.Color::rgb((h >> 16) & 255, (h >> 8) & 255, h & 255)
}

fn sc_spacer() -> @style.Style {
  @style.Style::new().grow(1.0).shrink(1.0).basis(@style.Dim::px(0.0)).min_width(0.0)
}

// html, body & body
fn root_style(win_w : Double, win_h : Double) -> @style.Style {
  @style.Style::new()
    .relative()
    .flex_col()
    .width(win_w)
    .height(win_h)
    .font_size(13.0)
    .color(rgb8(0xe6e6e6))
    .bg(rgb8(0x303030))
    .overflow(@style.Overflow::Hidden)
}

fn top_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(30.0)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0)
    .padding(@style.Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .bg(rgb8(0x232323))
    .border({ width: @style.Edge::trbl(0.0, 0.0, 1.0, 0.0), color: rgb8(0x161616), radius: 0.0 })
    .border_box()
}

fn brand_style() -> @style.Style {
  @style.Style::new().bold().color(rgb8(0xf0f0f0)).shrink(0.0).white_space(@style.WhiteSpace::NoWrap)
}

fn chip_style(writable : Bool) -> @style.Style {
  if writable {
    @style.Style::new()
      .padding(@style.Edge::trbl(2.0, 8.0, 2.0, 8.0))
      .radius(9.0)
      .bg(rgb8(0x3d4a2d))
      .color(rgb8(0xcfe8a8))
      .font_size(11.0)
      .shrink(0.0)
      .white_space(@style.WhiteSpace::NoWrap)
  } else {
    @style.Style::new()
      .padding(@style.Edge::trbl(2.0, 8.0, 2.0, 8.0))
      .radius(9.0)
      .bg(rgb8(0x3a3a3a))
      .color(rgb8(0xb8b8b8))
      .font_size(11.0)
      .shrink(0.0)
      .white_space(@style.WhiteSpace::NoWrap)
  }
}

fn screen_box_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .relative()
    .width(w)
    .height(h)
    .shrink(0.0)
    .bg(rgb8(0x161616))
    .overflow(@style.Overflow::Hidden)
}

fn status_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(22.0)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0)
    .padding(@style.Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .bg(rgb8(0x232323))
    .border({ width: @style.Edge::trbl(1.0, 0.0, 0.0, 0.0), color: rgb8(0x161616), radius: 0.0 })
    .color(rgb8(0x9a9a9a))
    .font_size(11.0)
    .border_box()
}

fn status_b_style() -> @style.Style {
  @style.Style::new().color(rgb8(0xd6d6d6)).font_weight(600.0)
}

fn msg_style(ok : Bool) -> @style.Style {
  @style.Style::new().color(if ok { rgb8(0x9ad27a) } else { rgb8(0xe8c070) }).font_size(11.0).white_space(@style.WhiteSpace::NoWrap)
}

fn kbd_style() -> @style.Style {
  @style.Style::new()
    .font_size(10.0)
    .color(rgb8(0xd6d6d6))
    .bg(rgb8(0x2d2d2d))
    .border(@style.Border::new(1.0, rgb8(0x474747)).radius(3.0))
    .padding(@style.Edge::trbl(0.0, 3.0, 0.0, 3.0))
    .margin(@style.Edge::trbl(0.0, 2.0, 0.0, 2.0))
    .radius(3.0)
    .border_box()
}

fn region_abs_style(r : Rect, z : Int) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(r.x)
    .top(r.y)
    .width(r.w)
    .height(r.h)
    .z_index(z)
    .overflow(@style.Overflow::Hidden)
    .border_box()
}

// regions
fn hdr_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(HDR_H)
    .flex_row()
    .align(@style.Align::Center)
    .gap(4.0)
    .padding(@style.Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .bg(rgb8(0x2b2b2b))
    .overflow(@style.Overflow::Hidden)
    .border_box()
}

fn hdr_sep_style() -> @style.Style {
  @style.Style::new()
    .width(7.0)
    .height(16.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .shrink(0.0)
    .margin(@style.Edge::zero())
}

fn hdr_sep_bar_style() -> @style.Style {
  @style.Style::new().width(1.0).height(16.0).bg(rgb8(0x444444)).shrink(0.0)
}

fn filter_input_style(focused : Bool, accent_hex : String) -> @style.Style {
  @style.Style::new()
    .width(130.0)
    .height(21.0)
    .min_width(40.0)
    .margin(@style.Edge::zero())
    .padding(@style.Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .bg(rgb8(0x1d1d1d))
    .color(rgb8(0xe6e6e6))
    .radius(4.0)
    .border(
      @style.Border::new(1.0, if focused { rgb8_hex(accent_hex) } else { rgb8(0x3d3d3d) }).radius(4.0),
    )
    .font_size(12.0)
    .border_box()
    .shrink(0.0)
}

fn side_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(h)
    .overflow(@style.Overflow::Auto)
    .bg(rgb8(0x2b2b2b))
    .padding_all(4.0)
    .border_box()
}

fn details_wrap_style() -> @style.Style {
  @style.Style::new().margin(@style.Edge::trbl(0.0, 0.0, 4.0, 0.0))
}

fn prop_row_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .gap(8.0)
    .margin(@style.Edge::trbl(3.0, 6.0, 3.0, 6.0))
}

fn prop_key_style() -> @style.Style {
  @style.Style::new()
    .width(70.0)
    .shrink(0.0)
    .color(rgb8(0x9a9a9a))
    .font_size(12.0)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn prop_val_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .min_width(0.0)
    .color(rgb8(0xe6e6e6))
    .font_size(12.0)
    .white_space(@style.WhiteSpace::Normal)
    .line_height(1.25)
    .overflow(@style.Overflow::Hidden)
}

fn preview_style(w : Double) -> @style.Style {
  @style.Style::new()
    .margin_all(6.0)
    .radius(4.0)
    .bg(rgb8(0x1f1f1f))
    .flex_col()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .min_height(120.0)
    .overflow(@style.Overflow::Hidden)
    .width(w)
    .border_box()
}

fn preview_text_style(w : Double) -> @style.Style {
  preview_style(w).justify(@style.Justify::Start).align(@style.Align::Stretch)
}

fn preview_pre_style(w : Double) -> @style.Style {
  @style.Style::new()
    .margin_all(0.0)
    .padding_all(8.0)
    .width(w)
    .max_height(260.0)
    .font_size(11.0)
    .font_family("monospace")
    .color(rgb8(0xcfcfcf))
    .white_space(@style.WhiteSpace::PreWrap)
    .overflow(@style.Overflow::Hidden)
    .border_box()
    .line_height(1.35)
}

fn footer_wrap_style(r : Rect) -> @style.Style {
  region_abs_style(r, 1).bg(rgb8(0x2b2b2b))
}

fn footer_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(26.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(12.0)
    .padding(@style.Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .bg(rgb8(0x2b2b2b))
    .color(rgb8(0xa8a8a8))
    .font_size(11.0)
    .overflow(@style.Overflow::Hidden)
    .border_box()
}

// own fields (path & rename drafts)
fn field_style(w : Double, on : Bool, accent_hex : String) -> @style.Style {
  let acc = rgb8_hex(accent_hex)
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .height(20.0)
    .padding(@style.Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .radius(4.0)
    .bg(if on { rgb8(0x161616) } else { rgb8(0x1d1d1d) })
    .color(rgb8(0xe6e6e6))
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0,
        color=if on { acc } else { rgb8(0x3d3d3d) },
        inset=true,
      ),
    )
    .min_width(0.0)
    .overflow(@style.Overflow::Hidden)
    .white_space(@style.WhiteSpace::NoWrap)
    .font_size(12.0)
    .width(w)
    .border_box()
    .shrink(0.0)
}

fn rgb8_hex(hex : String) -> @style.Color {
  match @style.Color::hex(hex) {
    Some(c) => c
    None => rgb8(0x4772b3)
  }
}

fn caret_style() -> @style.Style {
  let kf = @style.Keyframes::new("blink", [(0.5, @style.Style::new().opacity(0.0))])
  let anim = @style.Animation::new(
    kf,
    1000,
    easing=@style.Easing::Steps(1),
    iterations=-1.0,
  )
  @style.Style::new()
    .width(1.0)
    .height(14.0)
    .bg(rgb8(0xffffff))
    .margin(@style.Edge::trbl(0.0, 0.0, 0.0, 1.0))
    .shrink(0.0)
    .opacity(1.0)
    .animation(anim)
}

fn where_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .shrink(0.0)
    .min_width(0.0)
    .flex_row()
    .overflow(@style.Overflow::Hidden)
}

fn crumbs_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::End)
    .min_width(0.0)
    .overflow(@style.Overflow::Hidden)
}

fn crumb_style(is_drop : Bool, accent_hex : String) -> @style.Style {
  let acc = rgb8_hex(accent_hex)
  let base = @style.Style::new()
    .padding(@style.Edge::trbl(2.0, 5.0, 2.0, 5.0))
    .radius(3.0)
    .color(rgb8(0xcfcfcf))
    .font_size(12.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
  if is_drop {
    base.bg(acc).color(rgb8(0xffffff)).hover(@style.Style::new().bg(acc).color(rgb8(0xffffff)))
  } else {
    base.hover(@style.Style::new().bg(rgb8(0x3d3d3d)).color(rgb8(0xffffff)))
  }
}

fn slash_style() -> @style.Style {
  @style.Style::new().color(rgb8(0x666666)).margin(@style.Edge::trbl(0.0, 1.0, 0.0, 1.0)).shrink(0.0).font_size(12.0)
}

// places
fn places_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(h)
    .overflow(@style.Overflow::Auto)
    .bg(rgb8(0x303030))
    .padding(@style.Edge::trbl(6.0, 4.0, 6.0, 4.0))
    .border_box()
}

fn place_style(is_on : Bool, is_drop : Bool, accent_hex : String, depth : Int) -> @style.Style {
  let pl = (8 + depth * 12).to_double()
  let base = @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .padding(@style.Edge::trbl(3.0, 8.0, 3.0, pl))
    .radius(4.0)
    .height(23.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .border_box()
    .shrink(0.0)
  if is_drop {
    base.bg(rgb8_hex(accent_hex)).hover(@style.Style::new().bg(rgb8_hex(accent_hex)))
  } else if is_on {
    base.bg(rgb8(0x4a4a4a)).hover(@style.Style::new().bg(rgb8(0x4a4a4a)))
  } else {
    base.bg(rgb8(0x303030)).hover(@style.Style::new().bg(rgb8(0x3d3d3d)))
  }
}

fn place_n_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .overflow(@style.Overflow::Hidden)
    .white_space(@style.WhiteSpace::NoWrap)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .font_size(12.0)
}

// the file list
fn list_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(h)
    .overflow(@style.Overflow::Hidden)
    .bg(rgb8(0x303030))
    .relative()
    .border_box()
}

fn th_cell_style(w : Double, num : Bool) -> @style.Style {
  let st = @style.Style::new()
    .width(w)
    .height(TH_H)
    .flex_row()
    .align(@style.Align::Center)
    .justify(if num { @style.Justify::End } else { @style.Justify::Start })
    .padding(@style.Edge::trbl(4.0, 8.0, 4.0, 8.0))
    .bg(rgb8(0x2b2b2b))
    .font_weight(400.0)
    .color(rgb8(0xa8a8a8))
    .font_size(12.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
    .shrink(0.0)
    .z_index(1)
    .border_box()
  st.hover(@style.Style::new().color(rgb8(0xffffff)))
}

fn td_cell_style(w : Double, num : Bool, dim : Bool, cur_left : Bool, accent_hex : String) -> @style.Style {
  let st = @style.Style::new()
    .width(w)
    .height(ROW_H)
    .flex_row()
    .align(@style.Align::Center)
    .justify(if num { @style.Justify::End } else { @style.Justify::Start })
    .padding(
      if cur_left {
        @style.Edge::trbl(3.0, 8.0, 3.0, 6.0)
      } else {
        @style.Edge::trbl(3.0, 8.0, 3.0, 8.0)
      },
    )
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
    .font_size(12.0)
    .color(if dim { rgb8(0x8a8a8a) } else { rgb8(0xe6e6e6) })
    .shrink(0.0)
    .border_box()
  if cur_left {
    st.border({
      width: @style.Edge::trbl(0.0, 0.0, 0.0, 2.0),
      color: rgb8_hex(accent_hex),
      radius: 0.0,
    })
  } else {
    st
  }
}

fn row_it_style(is_sel : Bool, is_drop : Bool, is_even : Bool, is_cut : Bool, accent_hex : String) -> @style.Style {
  let base = @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .margin(@style.Edge::zero())
  let with_bg = if is_drop {
    base.bg(rgb8_hex(accent_hex)).hover(@style.Style::new().bg(rgb8_hex(accent_hex)))
  } else if is_sel {
    base.bg(rgb8(0x33496b)).hover(@style.Style::new().bg(rgb8(0x33496b)))
  } else if is_even {
    base.bg(rgb8(0x333333)).hover(@style.Style::new().bg(rgb8(0x3a3a3a)))
  } else {
    base.bg(rgb8(0x303030)).hover(@style.Style::new().bg(rgb8(0x3a3a3a)))
  }
  let cut_st = if is_cut { with_bg.opacity(0.5) } else { with_bg }
  cut_st
}

fn icon_box_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().relative().width(w).height(h).shrink(0.0)
}

fn grid_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .flex_row()
    .wrap()
    .gap(6.0)
    .padding_all(8.0)
    .align_content(@style.AlignContent::Start)
    .border_box()
}

fn cell_style(
  t : Double,
  is_sel : Bool,
  is_cur : Bool,
  is_drop : Bool,
  is_cut : Bool,
  accent_hex : String,
) -> @style.Style {
  let acc = rgb8_hex(accent_hex)
  let base = @style.Style::new()
    .flex_col()
    .align(@style.Align::Center)
    .gap(4.0)
    .padding_all(6.0)
    .radius(6.0)
    .width(t + 16.0)
    .height(grid_cell_height(t))
    .margin(@style.Edge::zero())
    .border_box()
  let bgd = if is_drop {
    base.bg(acc).hover(@style.Style::new().bg(acc))
  } else if is_sel {
    base.bg(rgb8(0x33496b)).hover(@style.Style::new().bg(rgb8(0x33496b)))
  } else {
    base.bg(rgb8(0x303030)).hover(@style.Style::new().bg(rgb8(0x3a3a3a)))
  }
  let curd = if is_cur {
    bgd.shadow(@style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0, color=acc, inset=true))
  } else {
    bgd
  }
  if is_cut {
    curd.opacity(0.5)
  } else {
    curd
  }
}

fn thumb_box_style(t : Double) -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .width(t)
    .height(t * 0.75)
    .overflow(@style.Overflow::Hidden)
    .radius(3.0)
}

fn cap_style(t : Double) -> @style.Style {
  @style.Style::new()
    .width(t)
    .height(16.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .font_size(11.0)
    .color(rgb8(0xe6e6e6))
    .overflow(@style.Overflow::Hidden)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn empty_style(w : Double) -> @style.Style {
  @style.Style::new()
    .color(rgb8(0x8a8a8a))
    .width(w)
    .margin(@style.Edge::trbl(40.0, 0.0, 0.0, 0.0))
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(12.0)
}

fn more_style(w : Double) -> @style.Style {
  @style.Style::new()
    .color(rgb8(0x8a8a8a))
    .width(w)
    .padding_all(8.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(12.0)
}

fn band_style(r : Rect, accent_hex : String) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(r.x)
    .top(r.y)
    .width(r.w)
    .height(r.h)
    .border(@style.Border::new(1.0, rgb8_hex(accent_hex)))
    .bg(@style.Color::rgba(71, 114, 179, 0.18))
    .pointer_events(false)
    .z_index(30)
    .border_box()
}

fn ghost_style(x : Double, y : Double) -> @style.Style {
  @style.Style::new()
    .absolute()
    .z_index(40)
    .left(x)
    .top(y)
    .padding(@style.Edge::trbl(3.0, 8.0, 3.0, 8.0))
    .radius(4.0)
    .bg(rgb8(0x222222))
    .shadow(@style.Shadow::new(x=0.0, y=4.0, blur=14.0, color=@style.Color::rgba(0, 0, 0, 0.5)))
    .pointer_events(false)
    .font_size(11.0)
    .color(rgb8(0xe6e6e6))
    .white_space(@style.WhiteSpace::NoWrap)
}

// operations
fn ops_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(h)
    .overflow(@style.Overflow::Auto)
    .bg(rgb8(0x303030))
    .padding_all(8.0)
    .border_box()
}

fn job_style() -> @style.Style {
  @style.Style::new().margin(@style.Edge::trbl(0.0, 0.0, 8.0, 0.0))
}

fn job_what_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .margin(@style.Edge::trbl(0.0, 0.0, 3.0, 0.0))
    .font_size(12.0)
    .color(rgb8(0xe6e6e6))
}

fn hist_style(undone : Bool, current : Bool) -> @style.Style {
  let base = @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .padding(@style.Edge::trbl(2.0, 4.0, 2.0, 4.0))
    .font_size(12.0)
    .color(rgb8(0xe6e6e6))
    .radius(3.0)
  if undone {
    base.opacity(0.45)
  } else if current {
    base.bg(rgb8(0x3a3a3a))
  } else {
    base
  }
}

fn hist_k_style(current : Bool, accent_hex : String) -> @style.Style {
  @style.Style::new()
    .width(64.0)
    .shrink(0.0)
    .color(if current { rgb8_hex(accent_hex) } else { rgb8(0x9a9a9a) })
    .font_size(12.0)
}

fn log_style(bad : Bool) -> @style.Style {
  @style.Style::new()
    .color(if bad { rgb8(0xe8a070) } else { rgb8(0xa8a8a8) })
    .font_size(11.0)
    .margin(@style.Edge::trbl(2.0, 4.0, 2.0, 4.0))
    .white_space(@style.WhiteSpace::Normal)
    .line_height(1.3)
}

fn h4_style() -> @style.Style {
  @style.Style::new()
    .margin(@style.Edge::trbl(10.0, 4.0, 4.0, 4.0))
    .color(rgb8(0xb8b8b8))
    .font_weight(600.0)
    .font_size(11.0)
    .uppercase()
    .letter_spacing(0.6)
    .height(16.0)
    .shrink(0.0)
}
