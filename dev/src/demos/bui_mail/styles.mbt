fn hex_color(h : String) -> @style.Color {
  match @style.Color::hex(h) {
    Some(c) => c
    None => @style.Color::rgb(0x47, 0x72, 0xb3)
  }
}

fn hex_rgba(h : String) -> @kit.Rgba {
  let raw = match @demos.parse_hex(h) {
    Some(v) => v
    None => 0x4772b3U
  }
  let u = raw.reinterpret_as_int()
  @kit.Rgba::new(((u >> 16) & 255).to_double() / 255.0, ((u >> 8) & 255).to_double() / 255.0, (u & 255).to_double() / 255.0, 1.0)
}

fn fmt_clean(v : Double, decimals : Int) -> String {
  let s = @demos.fmt_fixed(v, decimals)
  let cs = s.to_array()
  let mut dpos = -1
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == '.' {
      dpos = i
      break
    }
  }
  if dpos < 0 { return s }
  let mut end = cs.length()
  while end > dpos + 1 && cs[end - 1] == '0' {
    end = end - 1
  }
  if end == dpos + 1 { end = dpos }
  s[0:end].to_owned()
}

fn side_border(t : Double, r : Double, b : Double, l : Double, c : @style.Color) -> @style.Border {
  let b0 = @style.Border::new(0.0, c)
  { ..b0, width: @style.Edge::trbl(t, r, b, l), radius: 0.0 }
}

fn c2323() -> @style.Color {
  hex_color("#232323")
}

fn c1616() -> @style.Color {
  hex_color("#161616")
}

fn body_style() -> @style.Style {
  @style.Style::new().font_size(13.0).color(hex_color("#dcdcdc"))
}

fn shell_style(w : Double, h : Double) -> @style.Style {
  body_style()
    .relative()
    .flex_col()
    .width(w)
    .height(h)
    .bg(hex_color("#303030"))
    .overflow(@style.Overflow::Hidden)
}

fn topbar_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0)
    .height(TOPBAR_H)
    .shrink(0.0)
    .padding(@style.Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .bg(c2323())
    .border(side_border(0.0, 0.0, 1.0, 0.0, c1616()))
    .border_box()
}

fn brand_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .width(84.0)
    .shrink(0.0)
    .font_weight(700.0)
    .color(hex_color("#e8e8e8"))
    .letter_spacing(0.2)
}

fn brand_b_style() -> @style.Style {
  @style.Style::new().color(hex_color("#e3913c")).font_weight(700.0)
}

fn grow_style() -> @style.Style {
  @style.Style::new().grow(1.0).shrink(1.0).basis(@style.Dim::px(0.0))
}

fn screen_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .relative()
    .width(w)
    .height(h)
    .shrink(0.0)
    .bg(c1616())
    .overflow(@style.Overflow::Hidden)
}

fn status_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0)
    .height(STATUS_H)
    .shrink(0.0)
    .padding(@style.Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .bg(c2323())
    .border(side_border(1.0, 0.0, 0.0, 0.0, c1616()))
    .color(hex_color("#a8a8a8"))
    .font_size(12.0)
    .border_box()
}

fn kbd_style() -> @style.Style {
  @style.Style::new()
    .font_size(10.5)
    .color(hex_color("#d4d4d4"))
    .bg(hex_color("#2d2d2d"))
    .padding(@style.Edge::trbl(0.0, 4.0, 0.0, 4.0))
    .radius(3.0)
    .margin(@style.Edge::trbl(0.0, 1.0, 0.0, 1.0))
}

fn rise_kf(seq : Int) -> @style.Keyframes {
  @style.Keyframes::new("rise-" + seq.to_string(), [
    (0.0, @style.Style::new().opacity(0.0).translate(0.0, 6.0)),
    (1.0, @style.Style::new().opacity(1.0).translate(0.0, 0.0)),
  ])
}

fn toast_style(seq : Int, anim : Bool) -> @style.Style {
  let base = @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0)
    .color(hex_color("#e8e8e8"))
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
  if anim {
    base
      .translate(0.0, 0.0)
      .animation(@style.Animation::new(rise_kf(seq), 220, easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)))
  } else {
    base
  }
}

fn toast_dot_style(sending : Bool) -> @style.Style {
  @style.Style::new()
    .width(8.0)
    .height(8.0)
    .radius(4.0)
    .bg(hex_color(if sending { "#e3913c" } else { "#5aa05a" }))
    .shrink(0.0)
}

fn hdr_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(4.0)
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .padding(@style.Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .bg(hex_color("#3d3d3d"))
    .color(hex_color("#e0e0e0"))
    .overflow(@style.Overflow::Hidden)
    .border_box()
}

fn hdr_title_style() -> @style.Style {
  @style.Style::new()
    .font_weight(600.0)
    .margin(@style.Edge::trbl(0.0, 2.0, 0.0, 0.0))
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
    .color(hex_color("#e8e8e8"))
}

fn tools_style() -> @style.Style {
  @style.Style::new()
    .flex_col()
    .gap(4.0)
    .padding(@style.Edge::trbl(6.0, 4.0, 6.0, 4.0))
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .bg(hex_color("#2a2a2a"))
    .border_box()
}

fn side_style() -> @style.Style {
  @style.Style::new()
    .flex_col()
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .padding(@style.Edge::trbl(6.0, 8.0, 6.0, 8.0))
    .bg(hex_color("#383838"))
    .overflow(@style.Overflow::Auto)
    .border_box()
}

fn side_h4_style() -> @style.Style {
  @style.Style::new()
    .font_size(12.0)
    .color(hex_color("#bdbdbd"))
    .font_weight(600.0)
    .margin(@style.Edge::trbl(4.0, 0.0, 5.0, 0.0))
    .height(19.0)
    .shrink(0.0)
}

fn kv_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .gap(8.0)
    .padding(@style.Edge::trbl(2.0, 0.0, 2.0, 0.0))
    .color(hex_color("#bfbfbf"))
    .font_size(12.0)
    .shrink(0.0)
}

fn kv_val_style() -> @style.Style {
  @style.Style::new()
    .color(hex_color("#e6e6e6"))
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
}

fn main_style() -> @style.Style {
  @style.Style::new()
    .flex_col()
    .align(@style.Align::Stretch)
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .bg(hex_color("#303030"))
    .overflow(@style.Overflow::Auto)
    .border_box()
}

fn folder_style(on : Bool, drop : Bool) -> @style.Style {
  let bg = if drop {
    hex_color("#5a7fbf")
  } else if on {
    hex_color("#4772b3")
  } else {
    @style.Color::transparent()
  }
  let hover_bg = if drop {
    hex_color("#5a7fbf")
  } else if on {
    hex_color("#4772b3")
  } else {
    hex_color("#3c3c3c")
  }
  let s = @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0)
    .height(26.0)
    .shrink(0.0)
    .padding(@style.Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .margin(@style.Edge::trbl(1.0, 4.0, 1.0, 4.0))
    .radius(4.0)
    .min_width(0.0)
    .overflow(@style.Overflow::Hidden)
    .color(if on || drop { @style.Color::rgb(255, 255, 255) } else { hex_color("#cfcfcf") })
    .transition([@style.Transition::new("background-color", 120), @style.Transition::new("color", 120)])
    .hover(@style.Style::new().bg(hover_bg))
  let s2 = if drop {
    s.shadow(@style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0, color=hex_color("#9fc0ff"), inset=true))
  } else {
    s
  }
  s2.bg(bg)
}

fn folder_g_style(on : Bool) -> @style.Style {
  @style.Style::new()
    .width(14.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .shrink(0.0)
    .color(if on { @style.Color::rgb(255, 255, 255) } else { hex_color("#9a9a9a") })
}

fn folder_name_style() -> @style.Style {
  @style.Style::new().grow(1.0).white_space(@style.WhiteSpace::NoWrap).overflow(@style.Overflow::Hidden).text_overflow(@style.TextOverflow::Ellipsis)
}

fn folder_n_style(unread_badge : Bool, on : Bool) -> @style.Style {
  let base = @style.Style::new()
    .font_size(11.0)
    .color(if unread_badge || on { @style.Color::rgb(255, 255, 255) } else { hex_color("#9a9a9a") })
    .flex_row()
    .shrink(0.0)
  if unread_badge {
    base.bg(hex_color("#5a5a5a")).radius(8.0).padding(@style.Edge::trbl(1.0, 6.0, 1.0, 6.0)).justify(@style.Justify::Center)
  } else {
    base.justify(@style.Justify::End)
  }
}

fn sect_style() -> @style.Style {
  @style.Style::new()
    .height(24.0)
    .shrink(0.0)
    .padding(@style.Edge::trbl(9.0, 10.0, 2.0, 10.0))
    .font_size(11.0)
    .color(hex_color("#8a8a8a"))
    .uppercase()
    .letter_spacing(0.6)
    .white_space(@style.WhiteSpace::NoWrap)
    .border_box()
}

fn chip_style(hex : String) -> @style.Style {
  @style.Style::new().width(10.0).height(10.0).radius(3.0).bg(hex_color(hex)).shrink(0.0)
}

fn labelrow_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .padding(@style.Edge::trbl(2.0, 0.0, 2.0, 0.0))
    .min_height(24.0)
    .shrink(0.0)
}

fn row_style(is_sel : Bool, is_cur : Bool, pad_v : Double) -> @style.Style {
  let bg = if is_cur {
    hex_color("#4772b3")
  } else if is_sel {
    hex_color("#334d80")
  } else {
    @style.Color::transparent()
  }
  let hbg = if is_cur {
    hex_color("#4772b3")
  } else if is_sel {
    hex_color("#334d80")
  } else {
    hex_color("#363636")
  }
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Start)
    .gap(8.0)
    .padding(@style.Edge::trbl(pad_v, 8.0, pad_v, 6.0))
    .border(side_border(0.0, 0.0, 1.0, 0.0, hex_color("#2a2a2a")))
    .bg(bg)
    .shrink(0.0)
    .border_box()
    .transition([@style.Transition::new("background-color", 100)])
    .hover(@style.Style::new().bg(hbg))
}

fn row_mid_style() -> @style.Style {
  grow_style().flex_col().min_width(0.0)
}

fn row_top_style() -> @style.Style {
  @style.Style::new().flex_row().align(@style.Align::Baseline).gap(6.0)
}

fn row_who_style(unread : Bool, is_cur : Bool) -> @style.Style {
  @style.Style::new()
    .grow(1.0)
    .min_width(0.0)
    .overflow(@style.Overflow::Hidden)
    .white_space(@style.WhiteSpace::NoWrap)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .font_weight(if unread { 700.0 } else { 400.0 })
    .color(if unread { hex_color("#f2f2f2") } else if is_cur { hex_color("#eef3ff") } else { hex_color("#cfcfcf") })
}

fn row_time_style(is_cur : Bool) -> @style.Style {
  @style.Style::new()
    .font_size(11.5)
    .color(if is_cur { hex_color("#dbe6fb") } else { hex_color("#9a9a9a") })
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
}

fn row_subj_style(unread : Bool, is_cur : Bool) -> @style.Style {
  @style.Style::new()
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .font_weight(if unread { 700.0 } else { 400.0 })
    .color(if unread { hex_color("#f2f2f2") } else if is_cur { hex_color("#f5f8ff") } else { hex_color("#d6d6d6") })
}

fn row_snip_style(is_cur : Bool) -> @style.Style {
  @style.Style::new()
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .font_size(12.0)
    .color(if is_cur { hex_color("#dbe6fb") } else { hex_color("#8f8f8f") })
}

fn row_count_style() -> @style.Style {
  @style.Style::new()
    .font_size(11.0)
    .color(hex_color("#d0d0d0"))
    .padding(@style.Edge::trbl(0.0, 5.0, 0.0, 5.0))
    .radius(7.0)
    .bg(hex_color("#444444"))
    .shrink(0.0)
    .flex_row()
    .justify(@style.Justify::Center)
}

fn row_dot_style(unread : Bool) -> @style.Style {
  @style.Style::new()
    .width(7.0)
    .height(7.0)
    .radius(4.0)
    .bg(hex_color("#5c9cff"))
    .margin(@style.Edge::trbl(6.0, 0.0, 0.0, 0.0))
    .shrink(0.0)
    .opacity(if unread { 1.0 } else { 0.0 })
}

fn star_style(on : Bool) -> @style.Style {
  @style.Style::new()
    .width(18.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .shrink(0.0)
    .font_size(14.0)
    .color(if on { hex_color("#f0b429") } else { hex_color("#6a6a6a") })
    .transition([@style.Transition::new("color", 140)])
    .active(@style.Style::new().scale(0.96))
}

fn lchips_style() -> @style.Style {
  @style.Style::new().flex_row().gap(3.0).margin(@style.Edge::trbl(3.0, 0.0, 0.0, 0.0)).shrink(0.0)
}

fn lchip_style(hex : String) -> @style.Style {
  @style.Style::new()
    .font_size(10.0)
    .padding(@style.Edge::trbl(1.0, 5.0, 1.0, 5.0))
    .radius(3.0)
    .color(hex_color("#111111"))
    .bg(hex_color(hex))
    .shrink(0.0)
}

fn empty_style() -> @style.Style {
  @style.Style::new()
    .padding(@style.Edge::all(40.0))
    .color(hex_color("#888888"))
    .flex_row()
    .justify(@style.Justify::Center)
    .shrink(0.0)
}

fn read_style() -> @style.Style {
  @style.Style::new()
    .flex_col()
    .align(@style.Align::Stretch)
    .padding(@style.Edge::trbl(14.0, 18.0, 30.0, 18.0))
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .bg(hex_color("#303030"))
    .overflow(@style.Overflow::Auto)
    .border_box()
}

fn read_h1_style() -> @style.Style {
  @style.Style::new()
    .font_size(19.0)
    .font_weight(600.0)
    .color(hex_color("#f0f0f0"))
    .margin(@style.Edge::trbl(0.0, 0.0, 10.0, 0.0))
    .line_height(1.3)
    .shrink(0.0)
}

fn msg_style() -> @style.Style {
  @style.Style::new().margin(@style.Edge::trbl(0.0, 0.0, 8.0, 0.0)).shrink(0.0).flex_col()
}

fn msg_body_style() -> @style.Style {
  @style.Style::new()
    .padding(@style.Edge::trbl(8.0, 4.0, 4.0, 34.0))
    .color(hex_color("#d8d8d8"))
    .line_height(1.55)
    .white_space(@style.WhiteSpace::PreWrap)
    .font_size(13.0)
}

fn att_wrap_style() -> @style.Style {
  @style.Style::new().flex_row().wrap().shrink(0.0)
}

fn att_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .margin(@style.Edge::trbl(8.0, 6.0, 0.0, 34.0))
    .padding(@style.Edge::trbl(6.0, 10.0, 6.0, 10.0))
    .radius(4.0)
    .bg(hex_color("#3a3a3a"))
    .shadow(@style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0, color=hex_color("#4a4a4a"), inset=true))
    .color(hex_color("#d0d0d0"))
    .font_size(12.0)
    .align_self(@style.AlignSelf::Start)
    .shrink(0.0)
}

fn att_small_style() -> @style.Style {
  @style.Style::new().color(hex_color("#9a9a9a")).font_size(11.0)
}

fn compose_style() -> @style.Style {
  @style.Style::new()
    .flex_col()
    .align(@style.Align::Stretch)
    .gap(6.0)
    .padding(@style.Edge::trbl(12.0, 16.0, 12.0, 16.0))
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .bg(hex_color("#303030"))
    .overflow(@style.Overflow::Auto)
    .border_box()
}

fn compose_line_style() -> @style.Style {
  @style.Style::new().flex_row().align(@style.Align::Center).gap(8.0).shrink(0.0)
}

fn compose_label_style() -> @style.Style {
  @style.Style::new().width(54.0).flex_row().justify(@style.Justify::End).color(hex_color("#a8a8a8")).shrink(0.0)
}

fn text_input_style() -> @style.Style {
  @style.Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(@style.Dim::px(0.0))
    .height(26.0)
    .bg(hex_color("#232323"))
    .color(hex_color("#e8e8e8"))
    .font_size(13.0)
    .border(@style.Border::new(1.0, hex_color("#505050")).radius(4.0))
    .padding(@style.Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .border_box()
}

fn body_input_style() -> @style.Style {
  @style.Style::new()
    .width_dim(@style.Dim::pct(100.0))
    .height(260.0)
    .shrink(0.0)
    .bg(hex_color("#232323"))
    .color(hex_color("#e4e4e4"))
    .font_size(13.0)
    .line_height(1.45)
    .border(@style.Border::new(1.0, hex_color("#505050")).radius(4.0))
    .padding(@style.Edge::all(8.0))
    .white_space(@style.WhiteSpace::PreWrap)
    .border_box()
}

fn compose_file_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0)
    .padding(@style.Edge::trbl(2.0, 0.0, 2.0, 62.0))
    .shrink(0.0)
}

fn compose_file_name_style() -> @style.Style {
  @style.Style::new()
    .width(160.0)
    .shrink(0.0)
    .color(hex_color("#cfcfcf"))
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
}

fn compose_file_info_style() -> @style.Style {
  @style.Style::new()
    .width(64.0)
    .shrink(0.0)
    .flex_row()
    .justify(@style.Justify::End)
    .color(hex_color("#9a9a9a"))
    .font_size(11.5)
}

fn ghost_style(x : Double, y : Double) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(x)
    .top(y)
    .padding(@style.Edge::trbl(4.0, 10.0, 4.0, 10.0))
    .radius(4.0)
    .bg(hex_color("#4772b3"))
    .color(@style.Color::rgb(255, 255, 255))
    .font_size(12.0)
    .shadow(@style.Shadow::new(x=0.0, y=6.0, blur=16.0, spread=0.0, color=@style.Color::rgba(0, 0, 0, 0.45)))
    .pointer_events(false)
    .z_index(120)
}

fn cb_box_style() -> @style.Style {
  @style.Style::new()
    .width(20.0)
    .height(20.0)
    .shrink(0.0)
    .margin(@style.Edge::trbl(2.0, 0.0, 0.0, 0.0))
}

fn search_input_style(active : Bool) -> @style.Style {
  @style.Style::new()
    .width(280.0)
    .height(24.0)
    .font_size(12.5)
    .bg(hex_color("#262626"))
    .color(hex_color("#e8e8e8"))
    .border(@style.Border::new(1.0, if active { hex_color("#4772b3") } else { hex_color("#4d4d4d") }).radius(4.0))
    .padding(@style.Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .border_box()
}


