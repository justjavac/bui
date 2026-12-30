// Typed @style.Style translation of all 90 CSS blocks (86 rules + 2 keyframes
// with 2 inner blocks each) from _analysis/wave3_css/bui_calendar.css (7254 B).
// Zero CSS strings. Selector combinations become compositional style helpers.

fn sc(hex : Int) -> @style.Color {
  @demos.style_rgb(hex)
}

fn b_all(w : Double, hex : Int, r? : Double) -> @style.Border {
  @style.Border::new(w, sc(hex)).radius(r.unwrap_or(0.0))
}

fn b_side(t : Double, r : Double, b : Double, l : Double, hex : Int) -> @style.Border {
  { ..@style.Border::new(0.0, sc(hex)), width: @style.Edge::trbl(t, r, b, l) }
}

// 1: .scr
fn scr_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .relative()
    .width(w)
    .height(h)
    .overflow(@style.Overflow::Hidden)
    .bg(sc(0x161616))
}

// 2-5: bui-region, bui-region[region=sidebar], bui-region[region=toolbar], bui-region[region=footer]
fn bui_region_style(kind : String) -> @style.Style {
  let base = @style.Style::new().bg(sc(0x303030)).border_box()
  match kind {
    "sidebar" =>
      base
      .bg(sc(0x2b2b2b))
      .border(b_side(0.0, 0.0, 0.0, 1.0, 0x1f1f1f))
      .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
    "toolbar" =>
      base
      .bg(sc(0x2b2b2b))
      .border(b_side(0.0, 1.0, 0.0, 0.0, 0x1f1f1f))
      .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
    "footer" =>
      base
      .bg(sc(0x2e2e2e))
      .border(b_side(1.0, 0.0, 0.0, 0.0, 0x1f1f1f))
    _ => base
  }
}

// 6: .hdr
fn hdr_style(w : Double) -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .width(w)
    .height(HEADER_H)
    .padding(@style.Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .white_space(@style.WhiteSpace::NoWrap)
    .border_box()
    .overflow(@style.Overflow::Hidden)
    .bg(sc(0x303030))
}

// 7: .hdr .title (font-variant-numeric ignored; unsupported)
fn hdr_title_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .shrink(0.0)
    .font_size(15.0)
    .bold()
    .color(sc(0xececec))
    .margin(@style.Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .white_space(@style.WhiteSpace::NoWrap)
    .line_height(1.2)
}

// 8: .hdr .sep
fn hdr_sep_style() -> @style.Style {
  @style.Style::new()
    .width(1.0)
    .height(16.0)
    .shrink(0.0)
    .bg(sc(0x4a4a4a))
    .margin(@style.Edge::trbl(0.0, 4.0, 0.0, 4.0))
}

// 9: .hdr .lbl
fn hdr_lbl_style() -> @style.Style {
  @style.Style::new().color(sc(0x9a9a9a)).font_size(11.0).shrink(0.0).line_height(1.2)
}

// 10: .foot
fn foot_style(w : Double) -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .width(w)
    .height(FOOTER_H)
    .padding(@style.Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .font_size(12.0)
    .color(sc(0xa8a8a8))
    .gap(14.0)
    .border_box()
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
}

// 11: .foot .st
fn foot_st_style() -> @style.Style {
  @style.Style::new().color(sc(0x8cb4ff))
}

// 12: .view (user-select: none unsupported)
fn view_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .flex_col()
    .width(w)
    .height(h)
    .bg(sc(0x262626))
    .relative()
    .overflow(@style.Overflow::Hidden)
}

// 13: .dayhead
fn dayhead_style(w : Double) -> @style.Style {
  @style.Style::new()
    .flex_row()
    .shrink(0.0)
    .width(w)
    .height(DAYHEAD_H)
    .border(b_side(0.0, 0.0, 1.0, 0.0, 0x1d1d1d))
    .bg(sc(0x2e2e2e))
    .border_box()
    .absolute()
    .left(0.0)
    .top(0.0)
}

// 14: .dayhead .gut
fn dayhead_gut_style(h : Double) -> @style.Style {
  @style.Style::new()
    .width(GUTTER)
    .shrink(0.0)
    .height(h)
    .font_size(10.0)
    .color(sc(0x8a8a8a))
    .padding(@style.Edge::trbl(6.0, 0.0, 0.0, 0.0))
    .flex_col()
    .align(@style.Align::Center)
    .border_box()
}

// 15, 16, 19, 21: .dh, .dh:hover, .dh.sel (width explicit for exact column alignment)
fn dh_style(w : Double, sel : Bool) -> @style.Style {
  let base = @style.Style::new()
    .width(w)
    .shrink(0.0)
    .height(DAYHEAD_H)
    .padding(@style.Edge::trbl(5.0, 8.0, 5.0, 8.0))
    .font_size(12.0)
    .color(sc(0xb6b6b6))
    .border(b_side(0.0, 0.0, 0.0, 1.0, 0x222222))
    .border_box()
    .transition([@style.Transition::new("background-color", 120)])
    .hover(@style.Style::new().bg(sc(0x363636)))
    .flex_col()
  if sel {
    base.bg(sc(0x34405a))
  } else {
    base
  }
}

// 17, 18: .dh .n, .dh.today .n
fn dh_n_style(today : Bool) -> @style.Style {
  @style.Style::new()
    .font_size(18.0)
    .bold()
    .color(if today { sc(0xff6a5e) } else { sc(0xe6e6e6) })
    .line_height(1.2)
    .pointer_events(false)
}

fn dh_day_txt_style() -> @style.Style {
  @style.Style::new()
    .font_size(12.0)
    .color(sc(0xb6b6b6))
    .line_height(1.2)
    .pointer_events(false)
}

// 20: .allday
fn allday_style(w : Double) -> @style.Style {
  @style.Style::new()
    .flex_row()
    .shrink(0.0)
    .width(w)
    .height(ALDAY_H)
    .border(b_side(0.0, 0.0, 1.0, 0.0, 0x1d1d1d))
    .bg(sc(0x2a2a2a))
    .border_box()
    .absolute()
    .left(0.0)
    .top(DAYHEAD_H)
}

// 21: .allday .gut
fn allday_gut_style() -> @style.Style {
  @style.Style::new()
    .width(GUTTER)
    .shrink(0.0)
    .height(ALDAY_H)
    .font_size(10.0)
    .color(sc(0x8a8a8a))
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .border_box()
}

// 22: .ad
fn ad_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .shrink(0.0)
    .height(ALDAY_H)
    .padding(@style.Edge::trbl(2.0, 3.0, 2.0, 3.0))
    .border(b_side(0.0, 0.0, 0.0, 1.0, 0x222222))
    .border_box()
    .flex_col()
    .gap(2.0)
    .overflow(@style.Overflow::Hidden)
}

// 23: .body (Model-driven scroll inside overflow:hidden so s.bounds == screen box)
fn body_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(0.0)
    .top(DAYHEAD_H + ALDAY_H)
    .width(w)
    .height(h)
    .overflow(@style.Overflow::Hidden)
}

// 24: .tgrid
fn tgrid_style(w : Double, top_y : Double) -> @style.Style {
  @style.Style::new()
    .relative()
    .width(w)
    .height(TGRID_H)
    .shrink(0.0)
    .margin(@style.Edge::trbl(top_y, 0.0, 0.0, 0.0))
}

// 25: .hours
fn hours_style() -> @style.Style {
  @style.Style::new()
    .width(GUTTER)
    .height(TGRID_H)
    .relative()
    .pointer_events(false)
}

// 26: .hl (right: 6px equivalent via right-aligned wrapper width GUTTER - 6)
fn hl_style(top_y : Double) -> @style.Style {
  @style.Style::new()
    .position(@style.Position::Absolute)
    .left(0.0)
    .width(GUTTER - 6.0)
    .top(top_y)
    .font_size(10.0)
    .color(sc(0x8a8a8a))
    .line_height(1.1)
    .text_align(@style.TextAlign::Right)
    .pointer_events(false)
}

// 27, 28: .line, .line.half
fn line_style(top_y : Double, w : Double, half : Bool) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(GUTTER)
    .top(top_y)
    .width((w - GUTTER).max(0.0))
    .height(1.0)
    .bg(sc(if half { 0x2c2c2c } else { 0x333333 }))
    .pointer_events(false)
}

fn col_sep_style(left_x : Double) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(left_x)
    .top(0.0)
    .width(1.0)
    .height(TGRID_H)
    .bg(sc(0x222222))
    .pointer_events(false)
}

// 29, 30: .col, .col.today (border-left drawn by col_sep divs so inner origin is exact)
fn col_style(left_x : Double, w : Double, today : Bool) -> @style.Style {
  let base = @style.Style::new()
    .absolute()
    .left(left_x)
    .top(0.0)
    .width(w)
    .height(TGRID_H)
  if today {
    base.bg(@style.Color::rgba(255, 106, 94, 0.035))
  } else {
    base
  }
}

fn ev_shadow() -> @style.Shadow {
  @style.Shadow::new(x=0.0, y=1.0, blur=2.0, color=@style.Color::rgba(0, 0, 0, 0.35))
}

fn ev_hover_shadow() -> @style.Shadow {
  @style.Shadow::new(x=0.0, y=2.0, blur=8.0, color=@style.Color::rgba(0, 0, 0, 0.45))
}

fn ev_sel_shadow() -> Array[@style.Shadow] {
  [
    @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=2.0, color=sc(0xffffff)),
    @style.Shadow::new(x=0.0, y=4.0, blur=14.0, color=@style.Color::rgba(0, 0, 0, 0.5)),
  ]
}

// 31, 32, 35, 36, 37: .ev + :hover, .sel, .ghost, .born
fn ev_style(
  left_x : Double,
  top_y : Double,
  w : Double,
  h : Double,
  bg_hex : Int,
  sel : Bool,
  ghost : Bool,
  born : Bool,
) -> @style.Style {
  let mut s = @style.Style::new()
    .absolute()
    .left(left_x)
    .top(top_y)
    .width(w)
    .height(h)
    .radius(5.0)
    .padding(@style.Edge::trbl(3.0, 6.0, 3.0, 6.0))
    .font_size(11.0)
    .color(sc(0xffffff))
    .bg(sc(bg_hex))
    .overflow(@style.Overflow::Hidden)
    .border_box()
    .opacity(if ghost { 0.55 } else { 1.0 })
    .shadow(ev_shadow())
    .hover(@style.Style::new().shadow(ev_hover_shadow()))
    .flex_col()
  if sel {
    s = s.shadows(ev_sel_shadow())
  }
  if born {
    let kf = @style.Keyframes::new("pop", [
      (
        0.0,
        @style.Style::new().opacity(0.0).transform(
          @style.Transform::from_funcs([@style.TransformFunc::Scale(0.96, 0.96)]),
        ),
      ),
      (
        1.0,
        @style.Style::new().opacity(1.0).transform(
          @style.Transform::from_funcs([@style.TransformFunc::Scale(1.0, 1.0)]),
        ),
      ),
    ])
    s = s.animation(
      @style.Animation::new(kf, 260, easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)),
    )
  }
  s
}

// 33: .ev .t
fn ev_t_style(w : Double) -> @style.Style {
  @style.Style::new()
    .font_weight(700.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .width(w.max(1.0))
    .color(sc(0xffffff))
    .line_height(1.2)
    .pointer_events(false)
}

// 34: .ev .w (alpha baked into text color instead of an opacity layer)
fn ev_w_style(w : Double) -> @style.Style {
  @style.Style::new()
    .color(@style.Color::rgba(255, 255, 255, 0.85))
    .white_space(@style.WhiteSpace::NoWrap)
    .font_size(11.0)
    .width(w.max(1.0))
    .line_height(1.2)
    .pointer_events(false)
}

// 38: .grip
fn grip_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .position(@style.Position::Absolute)
    .left(0.0)
    .top((h - 7.0).max(0.0))
    .width(w)
    .height(7.0)
}

// 39: .newbox (dashed border -> solid 1px #9cc0ff, recorded in parity)
fn newbox_style(top_y : Double, w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(2.0)
    .top(top_y)
    .width((w - 4.0).max(4.0))
    .height(h)
    .radius(5.0)
    .bg(@style.Color::rgba(140, 180, 255, 0.35))
    .border(b_all(1.0, 0x9cc0ff))
    .font_size(11.0)
    .color(sc(0xffffff))
    .padding(@style.Edge::trbl(3.0, 6.0, 3.0, 6.0))
    .border_box()
    .pointer_events(false)
}

// 40: .now + 37 @keyframes fall
fn now_style(top_y : Double, w : Double, fall_px : Double, dur_ms : Int) -> @style.Style {
  let kf = @style.Keyframes::new("fall", [
    (
      0.0,
      @style.Style::new().transform(
        @style.Transform::from_funcs([@style.TransformFunc::TranslateY(@style.Dim::px(0.0))]),
      ),
    ),
    (
      1.0,
      @style.Style::new().transform(
        @style.Transform::from_funcs([@style.TransformFunc::TranslateY(@style.Dim::px(fall_px))]),
      ),
    ),
  ])
  @style.Style::new()
    .absolute()
    .left(0.0)
    .top(top_y)
    .width(w)
    .height(2.0)
    .bg(sc(0xff5a4e))
    .pointer_events(false)
    .animation(@style.Animation::new(kf, dur_ms, easing=@style.Easing::Linear, fill_mode=@style.FillMode::Forwards))
}

// 41: .now::before (explicit child dot div)
fn now_dot_style() -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(-5.0)
    .top(-4.0)
    .width(10.0)
    .height(10.0)
    .radius(5.0)
    .bg(sc(0xff5a4e))
    .pointer_events(false)
}

// 42-44: .chip, .chip.sel, .chip.ghost
fn chip_style(bg_hex : Int, sel : Bool, ghost : Bool) -> @style.Style {
  let mut s = @style.Style::new()
    .height(18.0)
    .shrink(0.0)
    .radius(4.0)
    .padding(@style.Edge::trbl(1.0, 6.0, 1.0, 6.0))
    .font_size(11.0)
    .color(sc(0xffffff))
    .bg(sc(bg_hex))
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .border_box()
    .line_height(1.3)
    .opacity(if ghost { 0.45 } else { 1.0 })
    .flex_row()
    .align(@style.Align::Center)
  if sel {
    s = s.shadow(
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=2.0, color=sc(0xffffff)),
    )
  }
  s
}

// 45: .month (7x7 grid geometry rendered as 1 header row + 6 week rows for exact math)
fn month_wrap_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().flex_col().width(w).height(h).bg(sc(0x262626))
}

fn month_row_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().flex_row().width(w).height(h).shrink(0.0)
}

// 46: .mh
fn mh_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .shrink(0.0)
    .height(28.0)
    .font_size(11.0)
    .color(sc(0x8a8a8a))
    .padding(@style.Edge::trbl(6.0, 8.0, 6.0, 8.0))
    .border(b_side(0.0, 0.0, 1.0, 0.0, 0x1d1d1d))
    .border_box()
}

// 47-54: .md, :hover, .out, .sel, .drop, .n variants
fn md_style(w : Double, h : Double, sel : Bool, drop : Bool) -> @style.Style {
  let base = @style.Style::new()
    .width(w)
    .shrink(0.0)
    .height(h)
    .border(b_side(0.0, 0.0, 1.0, 1.0, 0x222222))
    .padding(@style.Edge::all(4.0))
    .border_box()
    .flex_col()
    .gap(2.0)
    .overflow(@style.Overflow::Hidden)
    .transition([@style.Transition::new("background-color", 100)])
    .hover(@style.Style::new().bg(sc(0x2c2c2c)))
  if drop {
    base.bg(sc(0x3b4a63))
  } else if sel {
    base.bg(sc(0x34405a))
  } else {
    base
  }
}

fn md_n_style(out : Bool, today : Bool) -> @style.Style {
  let base = @style.Style::new()
    .font_size(12.0)
    .color(if out { sc(0x6a6a6a) } else { sc(0xc8c8c8) })
    .line_height(1.2)
    .pointer_events(false)
  if today {
    base
      .color(sc(0xffffff))
      .bg(sc(0xff5a4e))
      .radius(9.0)
      .padding(@style.Edge::trbl(0.0, 6.0, 0.0, 6.0))
      .align_self(@style.AlignSelf::Start)
      .margin(@style.Edge::zero())
  } else {
    base
  }
}

// 55: .more
fn more_style() -> @style.Style {
  @style.Style::new()
    .font_size(10.0)
    .color(sc(0x9a9a9a))
    .padding(@style.Edge::trbl(0.0, 0.0, 0.0, 4.0))
    .pointer_events(false)
}

// 56: .agenda
fn agenda_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(h)
    .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
    .padding(@style.Edge::trbl(10.0, 14.0, 10.0, 14.0))
    .border_box()
    .flex_col()
    .bg(sc(0x262626))
}

// 57: .ag-day
fn ag_day_style() -> @style.Style {
  @style.Style::new()
    .font_size(12.0)
    .bold()
    .color(sc(0x8cb4ff))
    .margin(@style.Edge::trbl(12.0, 0.0, 4.0, 0.0))
}

// 58-60: .ag, .ag:hover, .ag.sel
fn ag_style(sel : Bool) -> @style.Style {
  let base = @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0)
    .padding(@style.Edge::trbl(6.0, 8.0, 6.0, 8.0))
    .radius(4.0)
    .font_size(12.0)
    .color(sc(0xececec))
    .border_box()
    .shrink(0.0)
    .hover(@style.Style::new().bg(sc(0x333333)))
  if sel {
    base.bg(sc(0x34405a))
  } else {
    base
  }
}

// 61: .ag .dot
fn ag_dot_style(bg_hex : Int) -> @style.Style {
  @style.Style::new()
    .width(9.0)
    .height(9.0)
    .radius(5.0)
    .shrink(0.0)
    .bg(sc(bg_hex))
}

// 62: .ag .tm
fn ag_tm_style() -> @style.Style {
  @style.Style::new().width(96.0).shrink(0.0).color(sc(0xa8a8a8)).font_size(12.0)
}

// 63: .ag .nt (margin-left:auto via auto margin Dim)
fn ag_nt_style() -> @style.Style {
  let s = @style.Style::new()
    .color(sc(0x8a8a8a))
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .white_space(@style.WhiteSpace::NoWrap)
    .font_size(12.0)
  {
    ..s,
    max_width: Some(@style.Dim::pct(40.0)),
  }.margin({ ..@style.Edge::zero(), left: @style.Dim::auto_() })
}

// 64: .empty
fn empty_style() -> @style.Style {
  @style.Style::new()
    .color(sc(0x8a8a8a))
    .padding(@style.Edge::all(24.0))
    .font_size(12.0)
    .flex_row()
    .justify(@style.Justify::Center)
}

// 65: .tools
fn tools_style() -> @style.Style {
  @style.Style::new().padding(@style.Edge::all(8.0)).font_size(12.0).flex_col().bg(sc(0x2b2b2b))
}

// 66: .mini
fn mini_style() -> @style.Style {
  @style.Style::new()
    .flex_col()
    .gap(1.0)
    .margin(@style.Edge::trbl(6.0, 0.0, 12.0, 0.0))
}

fn mini_row_style() -> @style.Style {
  @style.Style::new().flex_row().gap(1.0).width(184.0)
}

// 67: .mini .h
fn mini_h_style() -> @style.Style {
  @style.Style::new()
    .grow(1.0)
    .basis(@style.Dim::px(0.0))
    .font_size(9.0)
    .color(sc(0x7a7a7a))
    .flex_row()
    .justify(@style.Justify::Center)
    .height(14.0)
    .align(@style.Align::Center)
}

// 68-73: .mini .d with :hover/.out/.busy/.sel/.today precedence in CSS order
fn mini_d_style(out : Bool, busy : Bool, sel : Bool, today : Bool) -> @style.Style {
  let mut s = @style.Style::new()
    .grow(1.0)
    .basis(@style.Dim::px(0.0))
    .height(22.0)
    .font_size(11.0)
    .color(sc(0xc8c8c8))
    .radius(11.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .line_height(2.0)
    .transition([@style.Transition::new("background-color", 100)])
    .hover(@style.Style::new().bg(sc(0x3d3d3d)))
  if out {
    s = s.color(sc(0x5a5a5a))
  }
  if busy {
    s = s.bold().color(sc(0xffffff))
  }
  if sel {
    s = s.bg(sc(0x4772b3)).color(sc(0xffffff))
  }
  if today {
    s = s.shadow(
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0, color=sc(0xff5a4e), inset=true),
    )
  }
  s
}

// 74: .mhead
fn mhead_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
    .bold()
    .color(sc(0xdedede))
    .font_size(12.0)
}

// 75, 76: .mhead .arrow, :hover
fn mini_arrow_style() -> @style.Style {
  @style.Style::new()
    .width(26.0)
    .height(22.0)
    .color(sc(0xaaaaaa))
    .radius(4.0)
    .font_size(13.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .hover(@style.Style::new().bg(sc(0x3d3d3d)))
}

// 77, 78: .calrow, .calrow .nm
fn calrow_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .margin(@style.Edge::trbl(5.0, 0.0, 5.0, 0.0))
    .height(22.0)
}

fn calrow_nm_style() -> @style.Style {
  @style.Style::new().grow(1.0).color(sc(0xdedede)).font_size(12.0)
}

// 79, 80: .side, .side details (panel container margin-bottom 6)
fn side_style() -> @style.Style {
  @style.Style::new().padding(@style.Edge::all(8.0)).font_size(12.0).flex_col().bg(sc(0x2b2b2b))
}

fn side_panel_style() -> @style.Style {
  @style.Style::new().margin(@style.Edge::trbl(0.0, 0.0, 6.0, 0.0)).flex_col()
}

// 81, 82: .row, .row .k
fn row_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
    .gap(8.0)
    .margin(@style.Edge::trbl(5.0, 0.0, 5.0, 0.0))
    .min_height(22.0)
}

fn row_k_style() -> @style.Style {
  @style.Style::new().color(sc(0x9a9a9a)).shrink(0.0).font_size(12.0)
}

// 83: .hint (text-wrap: pretty unsupported -> normal wrap)
fn hint_style() -> @style.Style {
  @style.Style::new()
    .color(sc(0x8a8a8a))
    .margin(@style.Edge::trbl(10.0, 2.0, 10.0, 2.0))
    .line_height(1.45)
    .font_size(12.0)
    .white_space(@style.WhiteSpace::Normal)
}

// 84: .colorbar
fn colorbar_style(bg_hex : Int) -> @style.Style {
  @style.Style::new()
    .height(4.0)
    .radius(2.0)
    .margin(@style.Edge::trbl(2.0, 0.0, 8.0, 0.0))
    .bg(sc(bg_hex))
}

// Native kit input island boxes (bare=1 text/textarea, so CSS frame shows through).
fn bl_text_input_style(w : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(21.0)
    .shrink(0.0)
    .bg(sc(0x1e1e1e))
    .color(sc(0xececec))
    .font_size(12.0)
    .border(b_all(1.0, 0x141414))
    .radius(3.0)
    .border_box()
    .padding(@style.Edge::trbl(0.0, 5.0, 0.0, 5.0))
}

fn bl_search_input_style(w : Double) -> @style.Style {
  bl_text_input_style(w)
}

fn bl_textarea_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(h)
    .bg(sc(0x1e1e1e))
    .color(sc(0xececec))
    .font_size(12.0)
    .border(b_all(1.0, 0x141414))
    .radius(3.0)
    .border_box()
}

