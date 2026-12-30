// Typed @style.Style translations of the 85 top-level CSS rules and 3 @keyframes
// blocks in _analysis/wave3_css/bui_timer.css (91 `{` blocks total).
// `var(--accent)` is passed in as `accent` from Model.settings.accent.

using @style {type Style, type Color, type Edge, type Dim}

fn chex(h : Int) -> Color {
  @demos.style_rgb(h)
}

fn bdr_tb(top_w : Double, bot_w : Double, c : Color) -> @style.Border {
  let b = @style.Border::new(0.0, c)
  { ..b, width: Edge::trbl(top_w, 0.0, bot_w, 0.0) }
}

// html, body + body
fn root_style(w : Double, h : Double) -> Style {
  Style::new()
    .width(w)
    .height(h)
    .flex_col()
    .font_size(13.0)
    .color(chex(0xe6e6e6))
    .bg(chex(0x232323))
    .overflow(@style.Overflow::Hidden)
    .border_box()
}

// .top
fn top_style() -> Style {
  Style::new()
    .height(TOP_H)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(2.0)
    .padding(Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .bg(chex(0x232323))
    .border(bdr_tb(0.0, 1.0, chex(0x161616)))
    .border_box()
}

// .brand
fn brand_style() -> Style {
  Style::new()
    .font_weight(700.0)
    .margin(Edge::trbl(0.0, 10.0, 0.0, 0.0))
    .color(chex(0xf0f0f0))
    .letter_spacing(0.2)
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
}

// .tab, .tab:hover, .tab.on
fn tab_style(on : Bool) -> Style {
  Style::new()
    .padding(Edge::xy(12.0, 4.0))
    .radius(4.0)
    .color(chex(0xb8b8b8))
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
    .when(on, Style::new().bg(chex(0x4a4a4a)).color(@style.Color::white()))
    .hover(Style::new().bg(chex(0x3a3a3a)).color(@style.Color::white()))
    .transition([
      @style.Transition::new("background-color", 120),
      @style.Transition::new("color", 120),
    ])
}

// .spacer
fn spacer_style() -> Style {
  Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).min_width(0.0)
}

// @keyframes ringing
fn kf_ringing() -> @style.Keyframes {
  @style.Keyframes::new("ringing", [
    (0.0, Style::new().bg(chex(0x6b2d2d))),
    (1.0, Style::new().bg(chex(0x9a3a3a))),
  ])
}

// .ring
fn ring_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0)
    .padding(Edge::trbl(2.0, 4.0, 2.0, 10.0))
    .radius(4.0)
    .bg(chex(0x6b2d2d))
    .shrink(0.0)
    .animation(
      @style.Animation::new(
        kf_ringing(),
        900,
        easing=@style.Easing::EaseInOut,
        iterations=-1.0,
        direction=@style.AnimDirection::Alternate,
      ),
    )
}

// .ring b (tabular-nums dropped, unsupported)
fn ring_b_style() -> Style {
  Style::new().bold()
}

// .screen
fn screen_style() -> Style {
  Style::new()
    .relative()
    .width(SCREEN_W)
    .height(SCREEN_H)
    .shrink(0.0)
    .min_height(0.0)
    .bg(chex(0x161616))
}

// .status
fn status_style() -> Style {
  Style::new()
    .height(STATUS_H)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0)
    .padding(Edge::trbl(0.0, 10.0, 3.0, 10.0))
    .bg(chex(0x232323))
    .border(bdr_tb(1.0, 0.0, chex(0x161616)))
    .color(chex(0x9a9a9a))
    .font_size(11.0)
    .line_height(1.1)
    .border_box()
}

// .status b
fn status_b_style() -> Style {
  Style::new().color(chex(0xd6d6d6)).font_weight(600.0)
}

// kbd
fn kbd_style() -> Style {
  Style::new().font_size(10.0)
}

// .hdr
fn hdr_style() -> Style {
  Style::new()
    .height_dim(Dim::pct(100.0))
    .flex_row()
    .align(@style.Align::Center)
    .gap(4.0)
    .padding(Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .bg(chex(0x2b2b2b))
    .border_box()
}

// .hdr .title
fn hdr_title_style(w? : Double) -> Style {
  let s = Style::new()
    .font_weight(600.0)
    .margin(Edge::trbl(0.0, 6.0, 0.0, 0.0))
    .white_space(@style.WhiteSpace::NoWrap)
  match w {
    Some(width) => s.width(width).shrink(0.0)
    None => s.shrink(0.0)
  }
}

// .hdr .sep
fn hdr_sep_style() -> Style {
  Style::new().width(1.0).height(16.0).bg(chex(0x444444)).margin(Edge::xy(4.0, 0.0)).shrink(0.0)
}

// .side (overflow-x hidden avoids horizontal bars on narrow sidebars)
fn side_style() -> Style {
  Style::new()
    .flex_col()
    .align(@style.Align::Stretch)
    .height_dim(Dim::pct(100.0))
    .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
    .bg(chex(0x2b2b2b))
    .padding(Edge::all(4.0))
    .border_box()
}

// .side details
fn side_details_style() -> Style {
  Style::new()
    .margin(Edge::trbl(0.0, 0.0, 4.0, 0.0))
    .padding(Edge::xy(4.0, 0.0))
    .flex_col()
    .width_dim(Dim::pct(100.0))
    .border_box()
}

// .side .row
fn side_row_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .margin(Edge::trbl(5.0, 0.0, 5.0, 0.0))
    .width_dim(Dim::pct(100.0))
    .border_box()
}

// .side .row > span
fn side_label_style() -> Style {
  Style::new().width(72.0).color(chex(0xa8a8a8)).shrink(0.0).white_space(@style.WhiteSpace::NoWrap)
}

// .side .days
fn days_style() -> Style {
  Style::new().flex_row().wrap().gap_xy(10.0, 4.0).margin(Edge::trbl(4.0, 0.0, 4.0, 0.0)).width_dim(Dim::pct(100.0)).border_box()
}

// .side .days label, .row label
fn check_label_style() -> Style {
  Style::new().flex_row().align(@style.Align::Center).gap(4.0)
}

// .side .hint (text-wrap: pretty approximated by Normal wrap)
fn hint_style() -> Style {
  Style::new()
    .color(chex(0x8a8a8a))
    .font_size(11.0)
    .margin(Edge::trbl(6.0, 4.0, 6.0, 4.0))
    .white_space(@style.WhiteSpace::Normal)
    .line_height(1.35)
}

// .main, .pomo.focus
fn main_style(focus_bg : Bool) -> Style {
  Style::new()
    .height_dim(Dim::pct(100.0))
    .overflow(@style.Overflow::Auto)
    .border_box()
    .padding(Edge::all(12.0))
    .bg(chex(if focus_bg { 0x1c1c1c } else { 0x303030 }))
}

// .empty (wrapped in flex justify-center row so single-line text centers)
fn empty_style() -> Style {
  Style::new()
    .color(chex(0x8a8a8a))
    .margin(Edge::trbl(40.0, 0.0, 0.0, 0.0))
    .white_space(@style.WhiteSpace::Normal)
}

// .clocks (auto-fill minmax(170px, 1fr) resolved to flex-wrap + computed card widths)
fn clocks_style() -> Style {
  Style::new().flex_row().wrap().gap(10.0).width_dim(Dim::pct(100.0)).border_box()
}

// .city, .city:hover, .city.sel, .city.night
fn city_style(sel : Bool, night : Bool, accent : Color, w : Double) -> Style {
  let base_bg = chex(if night { 0x2c3140 } else { 0x3a3a3a })
  let drop : @style.Shadow = @style.Shadow::new(x=0.0, y=1.0, blur=2.0, spread=0.0, color=@style.Color::rgba(0, 0, 0, 0.3))
  let shadows : Array[@style.Shadow] = if sel {
    [shadow_ring(accent), drop]
  } else {
    [drop]
  }
  Style::new()
    .width(w)
    .shrink(0.0)
    .flex_col()
    .align(@style.Align::Center)
    .padding(Edge::all(10.0))
    .radius(8.0)
    .bg(base_bg)
    .border_box()
    .shadows(shadows)
    .hover(Style::new().bg(chex(0x424242)))
    .transition([
      @style.Transition::new("background-color", 120),
      @style.Transition::new("box-shadow", 120),
    ])
}

fn shadow_ring(c : Color) -> @style.Shadow {
  @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=2.0, color=c)
}

// .city .face
fn face_wrap_style() -> Style {
  Style::new().flex_row().justify(@style.Justify::Center).margin(Edge::trbl(0.0, 0.0, 6.0, 0.0))
}

fn face_style() -> Style {
  Style::new().width(120.0).height(120.0).shrink(0.0)
}

// .city .name (text-wrap: balance approximated by Normal)
fn city_name_style() -> Style {
  Style::new().font_weight(600.0)
}

// .city .t
fn city_t_style() -> Style {
  Style::new().font_size(20.0).font_weight(300.0).margin(Edge::trbl(4.0, 0.0, 2.0, 0.0))
}

// .city .d
fn city_d_style() -> Style {
  Style::new().color(chex(0x9a9a9a)).font_size(11.0)
}

// .alarm, .alarm:hover, .alarm.sel (inset bar as explicit child), .alarm.off
fn alarm_style(sel : Bool, on : Bool) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(12.0)
    .padding(Edge::trbl(8.0, 12.0, 8.0, 12.0))
    .margin(Edge::trbl(0.0, 0.0, 6.0, 0.0))
    .radius(6.0)
    .bg(chex(if sel { 0x444444 } else { 0x3a3a3a }))
    .opacity(if on { 1.0 } else { 0.55 })
    .relative()
    .overflow(@style.Overflow::Hidden)
    .border_box()
    .transition([
      @style.Transition::new("background-color", 120),
      @style.Transition::new("opacity", 120),
    ])
    .hover(Style::new().bg(chex(0x424242)))
}

fn alarm_bar_style(accent : Color) -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(3.0).height_dim(Dim::pct(100.0)).bg(accent).pointer_events(false)
}

// .alarm .when
fn alarm_when_style() -> Style {
  Style::new().font_size(26.0).font_weight(300.0).width(110.0).shrink(0.0).flex_row().align(@style.Align::Baseline)
}

// .alarm .when small
fn alarm_ampm_style() -> Style {
  Style::new().font_size(12.0).margin(Edge::trbl(0.0, 0.0, 0.0, 3.0)).color(chex(0xa8a8a8))
}

// .alarm .what
fn alarm_what_style() -> Style {
  Style::new().grow(1.0).shrink(1.0).min_width(0.0).flex_col()
}

// .alarm .what div:first-child
fn alarm_what_title_style() -> Style {
  Style::new().font_weight(600.0).white_space(@style.WhiteSpace::Normal)
}

// .alarm .what div + div
fn alarm_what_sub_style() -> Style {
  Style::new().color(chex(0x9a9a9a)).font_size(11.0)
}

// .next
fn next_style() -> Style {
  Style::new().color(chex(0xa8a8a8)).margin(Edge::trbl(0.0, 2.0, 10.0, 2.0))
}

// .timers
fn timers_style() -> Style {
  Style::new().flex_row().wrap().gap(10.0).width_dim(Dim::pct(100.0)).border_box()
}

// .timer, .timer.sel
fn timer_style(sel : Bool, accent : Color, w : Double) -> Style {
  let s = Style::new()
    .width(w)
    .shrink(0.0)
    .flex_col()
    .align(@style.Align::Center)
    .padding(Edge::all(10.0))
    .radius(8.0)
    .bg(chex(0x3a3a3a))
    .border_box()
    .transition([
      @style.Transition::new("box-shadow", 120),
      @style.Transition::new("background-color", 120),
    ])
  if sel {
    s.shadow(shadow_ring(accent))
  } else {
    s
  }
}

// @keyframes done + .timer.done
fn kf_done() -> @style.Keyframes {
  @style.Keyframes::new("done", [
    (0.0, Style::new().bg(chex(0x3a3a3a))),
    (1.0, Style::new().bg(chex(0x5a3434))),
  ])
}

fn timer_done_style(sel : Bool, done : Bool, accent : Color, w : Double) -> Style {
  let base = timer_style(sel, accent, w)
  if done {
    base.animation(
      @style.Animation::new(
        kf_done(),
        700,
        easing=@style.Easing::EaseInOut,
        iterations=-1.0,
        direction=@style.AnimDirection::Alternate,
      ),
    )
  } else {
    base
  }
}

// .timer .dial
fn timer_dial_style() -> Style {
  Style::new().width(140.0).height(140.0).relative().shrink(0.0)
}

fn ring_canvas_style(size : Double) -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(size).height(size)
}

// .timer .left
fn timer_left_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(50.0)
    .width(140.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(24.0)
    .font_weight(300.0)
}

// .timer .lbl
fn timer_lbl_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(84.0)
    .width(140.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .color(chex(0xa8a8a8))
    .font_size(11.0)
}

// .timer .btns
fn timer_btns_style() -> Style {
  Style::new().flex_row().gap(4.0).justify(@style.Justify::Center).margin(Edge::trbl(8.0, 0.0, 0.0, 0.0)).height(24.0)
}

// .timer progress (drawn with WIDGET_PROGRESS)
fn timer_progress_style(w : Double) -> Style {
  Style::new().width(w).height(18.0).margin(Edge::trbl(8.0, 0.0, 0.0, 0.0))
}

// .new
fn new_style() -> Style {
  Style::new()
    .flex_row()
    .wrap()
    .align(@style.Align::Center)
    .gap(6.0)
    .margin(Edge::trbl(0.0, 0.0, 12.0, 0.0))
    .padding(Edge::all(8.0))
    .radius(6.0)
    .bg(chex(0x2b2b2b))
    .width_dim(Dim::pct(100.0))
    .border_box()
}

// .new .read
fn new_read_style() -> Style {
  Style::new().width(64.0).flex_row().justify(@style.Justify::End).color(chex(0xcfcfcf)).shrink(0.0)
}

// .sw
fn sw_style() -> Style {
  Style::new().flex_row().gap(16.0).align(@style.Align::Start).wrap().width_dim(Dim::pct(100.0)).border_box()
}

// .sw .dial
fn sw_dial_style() -> Style {
  Style::new().width(200.0).height(200.0).shrink(0.0)
}

// .sw .big
fn sw_big_style() -> Style {
  Style::new().font_size(44.0).font_weight(200.0).letter_spacing(-1.0).white_space(@style.WhiteSpace::NoWrap)
}

// .sw .ctl
fn sw_ctl_style() -> Style {
  Style::new().flex_row().gap(6.0).margin(Edge::trbl(8.0, 0.0, 12.0, 0.0)).height(24.0)
}

// .laps (flex-column table, no UA <table> dependency)
fn laps_style() -> Style {
  Style::new().width_dim(Dim::pct(100.0)).flex_col().border_box()
}

// .laps td, .laps th, first-child, .laps th, tr.best td, tr.worst td
fn lap_cell_style(w : Double, is_head : Bool, first : Bool, fg : Color?) -> Style {
  let align = if first { @style.Justify::Start } else { @style.Justify::End }
  let c = match fg {
    Some(col) => col
    None => chex(if is_head { 0x9a9a9a } else { 0xe6e6e6 })
  }
  Style::new()
    .width(w)
    .shrink(0.0)
    .flex_row()
    .justify(align)
    .align(@style.Align::Center)
    .padding(Edge::xy(6.0, 4.0))
    .border_box()
    .white_space(@style.WhiteSpace::NoWrap)
    .font_weight(400.0)
    .color(c)
}

// @keyframes lapin + .laps tr.fresh
fn kf_lapin(seq : Int) -> @style.Keyframes {
  @style.Keyframes::new("lapin-" + seq.to_string(), [
    (0.0, Style::new().opacity(0.0).transform(@style.Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(-6.0))]))),
    (1.0, Style::new().opacity(1.0).transform(@style.Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(0.0))]))),
  ])
}

fn lap_fresh_style(base : Style, fresh : Bool, seq : Int) -> Style {
  if fresh {
    base
      .transform(@style.Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(0.0))]))
      .animation(
        @style.Animation::new(
          kf_lapin(seq),
          260,
          easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
        ),
      )
  } else {
    base
  }
}

// .pomo
fn pomo_style() -> Style {
  Style::new().flex_col().align(@style.Align::Center).gap(8.0).width_dim(Dim::pct(100.0)).border_box()
}

// .pomo .dial
fn pomo_dial_style() -> Style {
  Style::new().width(170.0).height(170.0).relative().shrink(0.0)
}

// .pomo .phase
fn pomo_phase_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(52.0)
    .width(170.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .uppercase()
    .letter_spacing(2.0)
    .font_size(11.0)
    .color(chex(0xb8b8b8))
    .white_space(@style.WhiteSpace::NoWrap)
}

// .pomo .left
fn pomo_left_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(68.0)
    .width(170.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(32.0)
    .font_weight(200.0)
}

// .pomo .dots
fn dots_style() -> Style {
  Style::new().flex_row().gap(6.0)
}

// .pomo .dot, .pomo .dot.on
fn dot_style(on : Bool, accent : Color) -> Style {
  Style::new()
    .width(10.0)
    .height(10.0)
    .radius(5.0)
    .bg(if on { accent } else { chex(0x4a4a4a) })
    .transition([@style.Transition::new("background-color", 200)])
}

// .pomo .ctl
fn pomo_ctl_style() -> Style {
  Style::new().flex_row().wrap().justify(@style.Justify::Center).gap(6.0).min_height(24.0)
}

// .pomo .stats
fn pomo_stats_style() -> Style {
  Style::new().width(260.0).max_width(260.0).color(chex(0xa8a8a8)).font_size(11.0).flex_col().gap(4.0)
}

// .set
fn set_style() -> Style {
  Style::new().width(420.0).max_width(420.0).flex_col()
}

// .set .row
fn set_row_style() -> Style {
  Style::new().flex_row().align(@style.Align::Center).gap(8.0).margin(Edge::trbl(8.0, 0.0, 8.0, 0.0)).height(26.0).shrink(0.0).width_dim(Dim::pct(100.0)).border_box()
}

// .set .row > span
fn set_label_style() -> Style {
  Style::new().width(110.0).color(chex(0xa8a8a8)).shrink(0.0).white_space(@style.WhiteSpace::NoWrap)
}

// .swatch-preview
fn swatch_preview_style(accent : Color) -> Style {
  Style::new().height(6.0).radius(3.0).bg(accent).margin(Edge::trbl(10.0, 0.0, 10.0, 0.0)).width_dim(Dim::pct(100.0))
}

// fieldset/legend: styled with Blender box/panel look via typed Style
fn fieldset_style() -> Style {
  Style::new()
    .border(@style.Border::new(1.0, chex(0x1e1e1e)).radius(6.0))
    .padding(Edge::trbl(6.0, 12.0, 8.0, 12.0))
    .margin(Edge::trbl(0.0, 0.0, 10.0, 0.0))
    .bg(chex(0x2b2b2b))
    .flex_col()
    .width_dim(Dim::pct(100.0))
    .border_box()
}

fn legend_style() -> Style {
  Style::new().font_weight(600.0).font_size(12.0).color(chex(0xcfcfcf)).height(18.0).shrink(0.0).margin(Edge::trbl(0.0, 0.0, 4.0, 0.0))
}

// Native bare <input type="text"> box: island draws text/caret with color on top of this CSS box
fn text_input_style(w : Double) -> Style {
  Style::new()
    .width(w)
    .height(24.0)
    .min_width(0.0)
    .padding(Edge::xy(6.0, 2.0))
    .margin(Edge::zero())
    .bg(chex(0x232323))
    .border(@style.Border::new(1.0, chex(0x161616)).radius(4.0))
    .color(chex(0xe6e6e6))
    .font_size(12.0)
    .border_box()
    .shrink(0.0)
}

fn csv_input_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .height(160.0)
    .min_width(0.0)
    .padding(Edge::all(6.0))
    .margin(Edge::zero())
    .bg(chex(0x232323))
    .border(@style.Border::new(1.0, chex(0x161616)).radius(4.0))
    .color(chex(0xd6d6d6))
    .font_size(11.0)
    .font_family("monospace")
    .border_box()
}

