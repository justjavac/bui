// Typed `Style` translation of upstream `dream.rs` `const CSS` (69 rules +
// 13 `@keyframes`) and palette constants. Upstream `rem_css` turns every `px`
// into `rem` and `Fit` sets root font size to `16 * scale`, so every design px
// length here is multiplied by `scale` directly (exact for any window size).

using @style {type Style, type Color, type Edge, type Dim, type Transform}

const DESIGN_W : Double = 1280.0
const DESIGN_H : Double = 720.0

fn fit_scale(win_w : Double, win_h : Double) -> Double {
  let a = win_w / DESIGN_W
  let b = win_h / DESIGN_H
  let m = if a < b { a } else { b }
  if m > 0.1 { m } else { 0.1 }
}

// ---- palette ----------------------------------------------------------------

fn c_bg() -> Color { @demos.style_rgb(0xffd6ec) }
fn c_ink() -> Color { @demos.style_rgb(0x5b4676) }
fn c_purple() -> Color { @demos.style_rgb(0x6d4b93) }
fn c_lbl() -> Color { @demos.style_rgb(0xa58cc4) }
fn c_muted() -> Color { @demos.style_rgb(0xb3a3c9) }
fn c_mood_txt() -> Color { @demos.style_rgb(0x9c88b8) }
fn c_x_txt() -> Color { @demos.style_rgb(0x9a7bbf) }
fn c_ring() -> Color { @demos.style_rgb(0xeedff9) }
fn c_ring_hover() -> Color { @demos.style_rgb(0xdcc6f5) }
fn c_accent() -> Color { @demos.style_rgb(0xc59cf2) }
fn c_pink() -> Color { @demos.style_rgb(0xff9fd2) }
fn c_white() -> Color { @style.Color::white() }
fn c_win_bg() -> Color { @style.Color::rgba(255, 249, 253, 0.8) }
fn c_bez() -> @style.Easing { @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0) }

fn mood_name(k : Int) -> String {
  match k {
    0 => "floaty"
    1 => "sweet"
    2 => "uneasy"
    3 => "lucid"
    _ => "lost"
  }
}

fn mood_color(k : Int) -> Color {
  match k {
    0 => @demos.style_rgb(0x9fd0ff)
    1 => @demos.style_rgb(0xffa9d8)
    2 => @demos.style_rgb(0xa6e8c4)
    3 => @demos.style_rgb(0xffe27a)
    _ => @demos.style_rgb(0xc9b2ff)
  }
}

// ---- transform shapes (uniform `TransformFunc` sequences for smooth lerp) ----

fn tf_ty(y : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(y))])
}

fn tf_xy(x : Double, y : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateX(Dim::px(x)),
    @style.TransformFunc::TranslateY(Dim::px(y)),
  ])
}

fn tf_tx(x : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(x))])
}

fn tf_ty_scale(y : Double, sc : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateY(Dim::px(y)),
    @style.TransformFunc::Scale(sc, sc),
  ])
}

fn tf_nope(x : Double, y : Double, sc : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateX(Dim::px(x)),
    @style.TransformFunc::TranslateY(Dim::px(y)),
    @style.TransformFunc::Scale(sc, sc),
  ])
}

fn tf_scale(sc : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::Scale(sc, sc)])
}

// ---- keyframes (13 upstream @keyframes; `sway` is overridden by `.place`) ----

fn kf_bob(s : Double) -> @style.Keyframes {
  @style.Keyframes::new("bob", [
    (0.0, Style::new().transform(tf_xy(0.0, 0.0))),
    (1.0, Style::new().transform(tf_xy(5.0 * s, -9.0 * s))),
  ])
}

fn kf_winin(s : Double) -> @style.Keyframes {
  @style.Keyframes::new("winin", [
    (0.0, Style::new().opacity(0.0).transform(tf_ty_scale(18.0 * s, 0.97)).filters([@style.Filter::Blur(4.0 * s)])),
    (1.0, Style::new().opacity(1.0).transform(tf_ty_scale(0.0, 1.0)).filters([@style.Filter::Blur(0.0)])),
  ])
}

fn kf_rise(name : String, s : Double) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(tf_ty(-8.0 * s))),
    (1.0, Style::new().opacity(1.0).transform(tf_ty(0.0))),
  ])
}

fn kf_glow(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().bg(@style.Color::rgba(255, 240, 180, 0.9))),
    (1.0, Style::new().bg(@style.Color::rgba(255, 255, 255, 0.0))),
  ])
}

fn kf_pop(s : Double) -> @style.Keyframes {
  ignore(s)
  @style.Keyframes::new("pop", [
    (0.0, Style::new().transform(tf_scale(1.0))),
    (0.4, Style::new().transform(tf_scale(1.35))),
    (1.0, Style::new().transform(tf_scale(1.0))),
  ])
}

fn kf_nudge(n : Int, s : Double) -> @style.Keyframes {
  @style.Keyframes::new("nudge-" + n.to_string(), [
    (0.0, Style::new().transform(tf_tx(0.0))),
    (0.25, Style::new().transform(tf_tx(-5.0 * s))),
    (0.6, Style::new().transform(tf_tx(4.0 * s))),
    (1.0, Style::new().transform(tf_tx(0.0))),
  ])
}

fn kf_blink_caret() -> @style.Keyframes {
  @style.Keyframes::new("blink", [
    (0.0, Style::new().opacity(1.0)),
    (0.5, Style::new().opacity(0.0)),
    (1.0, Style::new().opacity(1.0)),
  ])
}

fn kf_lamp(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(1.0)),
    (0.5, Style::new().opacity(0.35)),
    (1.0, Style::new().opacity(1.0)),
  ])
}

fn kf_eq(s : Double) -> @style.Keyframes {
  @style.Keyframes::new("eq", [
    (0.0, Style::new().height(3.0 * s)),
    (1.0, Style::new().height(14.0 * s)),
  ])
}

fn kf_sway() -> @style.Keyframes {
  @style.Keyframes::new("sway", [
    (0.0, Style::new().transform(Transform::from_funcs([@style.TransformFunc::Rotate(-3.0)]))),
    (1.0, Style::new().transform(Transform::from_funcs([@style.TransformFunc::Rotate(3.0)]))),
  ])
}

fn kf_wave(name : String, s : Double) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().transform(tf_ty(0.0))),
    (0.5, Style::new().transform(tf_ty(-8.0 * s))),
    (1.0, Style::new().transform(tf_ty(0.0))),
  ])
}

fn kf_swap(name : String, s : Double) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).filters([@style.Filter::Blur(4.0 * s)])),
    (1.0, Style::new().opacity(1.0).filters([@style.Filter::Blur(0.0)])),
  ])
}

fn kf_nope(s : Double) -> @style.Keyframes {
  let f = fn(op : Double, x : Double, y : Double, sc : Double, ls : Double) -> Style {
    Style::new().opacity(op).letter_spacing(ls).transform(tf_nope(x, y, sc))
  }
  @style.Keyframes::new("nope", [
    (0.0, f(0.0, 0.0, 0.0, 1.06, 8.0 * s)),
    (0.1, f(1.0, -6.0 * s, 0.0, 1.0, 2.0 * s)),
    (0.14, f(1.0, 6.0 * s, 0.0, 1.0, 1.0 * s)),
    (0.18, f(1.0, 0.0, 0.0, 1.0, 0.0)),
    (0.75, f(1.0, 0.0, 0.0, 1.0, 0.0)),
    (1.0, f(0.0, 0.0, -10.0 * s, 1.0, 0.0)),
  ])
}

fn swap_anim(name : String, s : Double) -> @style.Animation {
  @style.Animation::new(kf_swap(name, s), 600, easing=c_bez(), fill_mode=@style.FillMode::Backwards)
}

// ---- windows & chrome --------------------------------------------------------

fn body_style(s : Double) -> Style {
  Style::new()
    .relative()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .margin(Edge::zero())
    .padding(Edge::zero())
    .overflow(@style.Overflow::Hidden)
    .bg(c_bg())
    .color(c_ink())
    .font_size(14.0 * s)
    .font_family("Inter, system-ui, sans-serif")
    .line_height(1.2)
}

fn world_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
}

fn drift_style(n : Int, x : Double, y : Double, s : Double) -> Style {
  // 72px transparent halo keeps the child window's outer shadows inside the
  // bob layer's offscreen surface; `pointer_events(false)` keeps the halo
  // click-through while children stay hit-testable.
  let halo = 72.0 * s
  Style::new()
    .absolute()
    .left(x * s - halo)
    .top(y * s - halo)
    .padding(Edge::all(halo))
    .pointer_events(false)
    .animation(
      @style.Animation::new(
        kf_bob(s),
        6400 + n * 1700,
        easing=@style.Easing::EaseInOut,
        delay_ms=-(n * 2300),
        iterations=-1.0,
        direction=@style.AnimDirection::Alternate,
      ),
    )
}

fn win_style(n : Int, width : Double, s : Double) -> Style {
  Style::new()
    .width(width * s)
    .radius(20.0 * s)
    .bg(c_win_bg())
    .backdrop_filters([@style.Filter::Blur(12.0 * s), @style.Filter::Saturate(1.4)])
    .overflow(@style.Overflow::Hidden)
    .shadows([
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.5 * s, color=c_white()),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=4.0 * s, color=@style.Color::rgba(196, 166, 236, 0.5)),
      @style.Shadow::new(x=0.0, y=14.0 * s, blur=30.0 * s, spread=0.0, color=@style.Color::rgba(120, 80, 170, 0.22)),
    ])
    .animation(
      @style.Animation::new(
        kf_winin(s),
        760,
        easing=c_bez(),
        delay_ms=250 + n * 180,
        fill_mode=@style.FillMode::Backwards,
      ),
    )
}

fn bar_style(s : Double) -> Style {
  Style::new()
    .height(36.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0 * s)
    .padding(Edge::trbl(0.0, 8.0 * s, 0.0, 14.0 * s))
    .corners(@style.Corners::new(20.0 * s, 20.0 * s, 0.0, 0.0))
    .bg_paint(
      @style.Paint::LinearGradient(90.0, [
        { offset: 0.0, color: @demos.style_rgb(0xffc9e7) },
        { offset: 0.55, color: @demos.style_rgb(0xdccbff) },
        { offset: 1.0, color: @demos.style_rgb(0xc3e5ff) },
      ]),
    )
    .color(c_purple())
    .bold()
    .font_size(14.0 * s)
    .font_family("Comic Sans MS, Inter, sans-serif")
}

fn lamp_style(s : Double) -> Style {
  Style::new()
    .width(10.0 * s)
    .height(10.0 * s)
    .shrink(0.0)
    .pointer_events(false)
    .radius(5.0 * s)
    .bg(c_white())
    .shadow(@style.Shadow::new(x=0.0, y=0.0, blur=6.0 * s, spread=0.0, color=c_white()))
    .animation(
      @style.Animation::new(
        kf_lamp("lamp-bar"),
        2400,
        easing=@style.Easing::EaseInOut,
        iterations=-1.0,
      ),
    )
}

fn x_style(s : Double) -> Style {
  Style::new()
    .margin({ ..Edge::zero(), left: Dim::auto_() })
    .width(28.0 * s)
    .height(28.0 * s)
    .shrink(0.0)
    .radius(14.0 * s)
    .bg(@style.Color::rgba(255, 255, 255, 0.7))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_size(16.0 * s)
    .line_height(1.0)
    .color(c_x_txt())
    .hover(Style::new().bg(c_white()))
    .active(Style::new().transform(Transform::scale(0.96)))
    .transition([
      @style.Transition::new("background-color", 140),
      @style.Transition::new("transform", 140),
    ])
}

fn content_style(folded : Bool, s : Double) -> Style {
  Style::new()
    .max_height(if folded { 0.0 } else { 560.0 * s })
    .opacity(if folded { 0.0 } else { 1.0 })
    .overflow(@style.Overflow::Hidden)
    .transition([@style.Transition::new("all", 420, easing=c_bez())])
}

fn pad_style(s : Double) -> Style {
  Style::new().padding(Edge::trbl(14.0 * s, 16.0 * s, 16.0 * s, 16.0 * s))
}

fn lbl_style(s : Double) -> Style {
  Style::new()
    .font_size(12.0 * s)
    .bold()
    .color(c_lbl())
    .letter_spacing(0.4 * s)
    .margin(Edge::trbl(0.0, 0.0, 8.0 * s, 0.0))
}

// ---- journal -----------------------------------------------------------------

fn field_style(typing : Bool, s : Double) -> Style {
  let (bw, bc) = if typing {
    (2.0 * s, c_accent())
  } else {
    (1.5 * s, c_ring())
  }
  let glow = if typing {
    @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=4.0 * s, color=@style.Color::rgba(197, 156, 242, 0.25))
  } else {
    @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=4.0 * s, color=@style.Color::rgba(197, 156, 242, 0.0))
  }
  let hover_b = if typing { Style::new() } else { Style::new().border(@style.Border::new(1.5 * s, c_ring_hover()).radius(14.0 * s)) }
  Style::new()
    .min_height(44.0 * s)
    .border_box()
    .radius(14.0 * s)
    .bg(c_white())
    .padding(Edge::trbl(12.0 * s, 14.0 * s, 12.0 * s, 14.0 * s))
    .color(if typing { c_ink() } else { c_muted() })
    .border(@style.Border::new(bw, bc))
    .shadow(glow)
    .flex_row()
    .align(@style.Align::Center)
    .hover(hover_b)
    .transition([
      @style.Transition::new("border-color", 160),
      @style.Transition::every(160),
    ])
}

fn caret_style(s : Double) -> Style {
  Style::new()
    .inline_block()
    .width(2.0 * s)
    .height(16.0 * s)
    .shrink(0.0)
    .radius(1.0 * s)
    .bg(c_accent())
    .margin(Edge::trbl(0.0, 0.0, 0.0, 1.0 * s))
    .pointer_events(false)
    .animation(@style.Animation::new(kf_blink_caret(), 1060, easing=@style.Easing::Steps(2), iterations=-1.0))
}

fn moods_style(s : Double) -> Style {
  Style::new().flex_row().gap(6.0 * s).margin(Edge::trbl(12.0 * s, 0.0, 12.0 * s, 0.0))
}

fn mood_btn_style(on : Bool, color : Color, s : Double) -> Style {
  let bw = if on { 2.0 * s } else { 0.0 }
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .height(54.0 * s)
    .radius(14.0 * s)
    .border_box()
    .flex_col()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .gap(5.0 * s)
    .font_size(11.0 * s)
    .bold()
    .bg(if on { c_white() } else { @style.Color::rgba(255, 255, 255, 0.55) })
    .color(if on { c_ink() } else { c_mood_txt() })
    .border(@style.Border::new(bw, color))
    .hover(Style::new().bg(c_white()))
    .active(Style::new().transform(Transform::scale(0.96)))
    .transition([@style.Transition::every(180, easing=c_bez())])
}

fn orb_style(color : Color, size : Double, blur : Double, s : Double, pop : Bool) -> Style {
  let st = Style::new()
    .width(size * s)
    .height(size * s)
    .shrink(0.0)
    .radius(9.0 * s)
    .bg(color)
    .shadow(@style.Shadow::new(x=0.0, y=0.0, blur=blur * s, spread=0.0, color=color))
    .pointer_events(false)
  if pop {
    st.animation(
      @style.Animation::new(
        kf_pop(s),
        420,
        easing=@style.Easing::CubicBezier(0.3, 1.6, 0.5, 1.0),
      ),
    )
  } else {
    st
  }
}

fn keep_style(off : Bool, nudges : Int, s : Double) -> Style {
  let st = Style::new()
    .height(44.0 * s)
    .radius(22.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_weight(800.0)
    .font_size(15.0 * s)
    .color(c_white())
    .bg_paint(
      @style.Paint::LinearGradient(90.0, [
        { offset: 0.0, color: c_pink() },
        { offset: 1.0, color: @demos.style_rgb(0xb79bff) },
      ]),
    )
    .shadow(@style.Shadow::new(x=0.0, y=4.0 * s, blur=12.0 * s, spread=0.0, color=@style.Color::rgba(183, 155, 255, 0.45)))
    .opacity(if off { 0.45 } else { 1.0 })
    .active(Style::new().transform(Transform::scale(0.96)))
    .transition([
      @style.Transition::new("transform", 140),
      @style.Transition::new("opacity", 140),
    ])
  if nudges > 0 && off {
    st.animation(@style.Animation::new(kf_nudge(nudges, s), 360, easing=c_bez()))
  } else {
    st
  }
}

fn entries_style(s : Double) -> Style {
  Style::new().margin(Edge::trbl(14.0 * s, 0.0, 0.0, 0.0))
}

fn entry_style(is_new : Bool, entry_key : String, s : Double) -> Style {
  let base = Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .padding(Edge::trbl(9.0 * s, 10.0 * s, 9.0 * s, 10.0 * s))
    .radius(14.0 * s)
    .bg(@style.Color::transparent())
    .hover(Style::new().bg(@style.Color::rgba(255, 255, 255, 0.7)))
    .transition([@style.Transition::new("background-color", 140)])
  if is_new {
    base.animation(@style.Animation::new(kf_glow("glow-" + entry_key), 1600, easing=@style.Easing::EaseOut))
  } else {
    base.animation(
      @style.Animation::new(kf_rise("rise-" + entry_key, s), 520, easing=c_bez(), fill_mode=@style.FillMode::Backwards),
    )
  }
}

fn entry_in_style(rise : Bool, entry_key : String, s : Double) -> Style {
  let st = Style::new()
    .flex_row()
    .width_dim(Dim::pct(100.0))
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
    .gap(10.0 * s)
    .align(@style.Align::Center)
    .pointer_events(false)
  if rise {
    st.animation(
      @style.Animation::new(kf_rise("rise-" + entry_key, s), 520, easing=c_bez(), fill_mode=@style.FillMode::Backwards),
    )
  } else {
    st
  }
}

fn entry_orb_style(color : Color, s : Double) -> Style {
  Style::new()
    .width(14.0 * s)
    .height(14.0 * s)
    .shrink(0.0)
    .radius(9.0 * s)
    .bg(color)
    .shadow(@style.Shadow::new(x=0.0, y=0.0, blur=6.0 * s, spread=0.0, color=color))
    .pointer_events(false)
}

fn entry_t_style(s : Double) -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
    .font_size(14.0 * s)
    .color(c_ink())
    .line_height(1.3)
    .pointer_events(false)
}

fn entry_when_style(s : Double) -> Style {
  Style::new()
    .font_size(11.5 * s)
    .color(c_muted())
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
    .pointer_events(false)
}

// ---- sleep companion ---------------------------------------------------------

fn dialwrap_style() -> Style {
  Style::new().flex_col().align(@style.Align::Center)
}

fn dial_style(s : Double) -> Style {
  Style::new().relative().width(176.0 * s).height(176.0 * s)
}

fn ring_canvas_style(s : Double) -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(176.0 * s).height(176.0 * s).pointer_events(false)
}

fn knob_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(34.0 * s)
    .top(34.0 * s)
    .width(108.0 * s)
    .height(108.0 * s)
    .radius(54.0 * s)
    .bg_paint(
      @style.Paint::RadialGradient(50.0, 50.0, 141.4, [
        { offset: 0.0, color: c_white() },
        { offset: 0.55, color: @demos.style_rgb(0xfbe9ff) },
        { offset: 1.0, color: @demos.style_rgb(0xe7d4fb) },
      ]),
    )
    .shadow(@style.Shadow::new(x=0.0, y=8.0 * s, blur=18.0 * s, spread=0.0, color=@style.Color::rgba(150, 110, 200, 0.3)))
    .pointer_events(false)
}

fn tick_style(deg : Double, s : Double) -> Style {
  Style::new()
    .absolute()
    .left(51.0 * s)
    .top(8.0 * s)
    .width(6.0 * s)
    .height(16.0 * s)
    .radius(3.0 * s)
    .bg(c_pink())
    .transform_origin(@style.Origin::px(3.0 * s, 46.0 * s))
    .transform(Transform::rotate(deg))
    .pointer_events(false)
}

fn depth_style(s : Double) -> Style {
  Style::new()
    .margin(Edge::trbl(4.0 * s, 0.0, 0.0, 0.0))
    .font_size(13.0 * s)
    .color(c_lbl())
    .bold()
    .flex_row()
    .align(@style.Align::End)
    .justify(@style.Justify::Center)
}

fn depth_b_style(s : Double) -> Style {
  Style::new().font_size(26.0 * s).color(c_purple()).letter_spacing(-0.5 * s).bold()
}

fn row2_style(s : Double) -> Style {
  Style::new().flex_row().gap(8.0 * s).margin(Edge::trbl(14.0 * s, 0.0, 0.0, 0.0))
}

fn btn_style(on : Bool, s : Double) -> Style {
  let ring_c = if on { c_ring() } else { c_ring() }
  let bw = if on { 0.0 } else { 1.5 * s }
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .height(44.0 * s)
    .radius(16.0 * s)
    .border_box()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .gap(8.0 * s)
    .font_weight(800.0)
    .font_size(13.5 * s)
    .bg(if on { @demos.style_rgb(0xcbb2ff) } else { c_white() })
    .color(if on { c_white() } else { c_purple() })
    .border(@style.Border::new(bw, if on { @style.Color::transparent() } else { ring_c }).radius(16.0 * s))
    .hover(if on { Style::new() } else { Style::new().border(@style.Border::new(1.5 * s, c_ring_hover()).radius(16.0 * s)) })
    .active(Style::new().transform(Transform::scale(0.96)))
    .transition([@style.Transition::every(160)])
}

fn eq_style(s : Double) -> Style {
  Style::new().flex_row().align(@style.Align::End).gap(2.0 * s).height(14.0 * s).shrink(0.0).pointer_events(false)
}

fn eq_bar_style(on : Bool, k : Int, s : Double) -> Style {
  let st = Style::new()
    .display(@style.Display::Block)
    .width(3.0 * s)
    .height(4.0 * s)
    .radius(1.5 * s)
    .bg(if on { c_white() } else { c_purple() })
    .shrink(0.0)
    .pointer_events(false)
  if on {
    st.animation(
      @style.Animation::new(
        kf_eq(s),
        900,
        easing=@style.Easing::EaseInOut,
        delay_ms=-(k * 230),
        iterations=-1.0,
        direction=@style.AnimDirection::Alternate,
      ),
    )
  } else {
    st
  }
}

fn tries_style(s : Double) -> Style {
  Style::new()
    .margin(Edge::trbl(10.0 * s, 0.0, 0.0, 0.0))
    .font_size(11.5 * s)
    .color(c_muted())
    .flex_row()
    .justify(@style.Justify::Center)
}

// ---- door --------------------------------------------------------------------

fn door_style(s : Double) -> Style {
  Style::new().absolute().left(700.0 * s).top(332.0 * s).width(112.0 * s).height(196.0 * s)
}

fn frame_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(112.0 * s)
    .height(196.0 * s)
    .corner_radius(56.0 * s, 56.0 * s, 6.0 * s, 6.0 * s)
    .bg(@demos.style_rgb(0xfff4fb))
    .shadows([
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=3.0 * s, color=@demos.style_rgb(0xf5d2ea)),
      @style.Shadow::new(x=0.0, y=14.0 * s, blur=22.0 * s, spread=0.0, color=@style.Color::rgba(140, 90, 150, 0.25)),
    ])
    .pointer_events(false)
}

fn light_style(open : Bool, s : Double) -> Style {
  Style::new()
    .absolute()
    .left(10.0 * s)
    .top(10.0 * s)
    .width(92.0 * s)
    .height(186.0 * s)
    .corner_radius(46.0 * s, 46.0 * s, 2.0 * s, 2.0 * s)
    .bg_paint(
      @style.Paint::LinearGradient(180.0, [
        { offset: 0.0, color: c_white() },
        { offset: 0.6, color: @demos.style_rgb(0xfff6c9) },
        { offset: 1.0, color: @demos.style_rgb(0xffe39b) },
      ]),
    )
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=18.0 * s,
        spread=if open { 4.0 * s } else { 0.0 },
        color=@style.Color::rgba(255, 244, 190, if open { 0.95 } else { 0.0 }),
      ),
    )
    .transition([@style.Transition::new("box-shadow", 600)])
    .pointer_events(false)
}

fn leaf_style(sx : Double, s : Double) -> Style {
  let st = Style::new()
    .absolute()
    .left(10.0 * s)
    .top(10.0 * s)
    .width(92.0 * s)
    .height(186.0 * s)
    .corner_radius(46.0 * s, 46.0 * s, 2.0 * s, 2.0 * s)
    .border_box()
    .bg_paint(
      @style.Paint::LinearGradient(180.0, [
        { offset: 0.0, color: @demos.style_rgb(0xffc7e6) },
        { offset: 1.0, color: @demos.style_rgb(0xf3a9d3) },
      ]),
    )
    .border(@style.Border::new(4.0 * s, @style.Color::rgba(255, 255, 255, 0.35)))
    .transform_origin(@style.Origin::px(0.0, 91.0 * s))
    .transition([@style.Transition::every(620, easing=c_bez())])
    .pointer_events(false)
  if sx == 1.0 {
    st
  } else {
    st.transform(Transform::from_funcs([@style.TransformFunc::ScaleX(sx)]))
  }
}

fn handle_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(68.0 * s)
    .top(96.0 * s)
    .width(10.0 * s)
    .height(10.0 * s)
    .radius(5.0 * s)
    .bg(c_white())
    .shadow(@style.Shadow::new(x=0.0, y=1.0 * s, blur=2.0 * s, spread=0.0, color=@style.Color::rgba(120, 60, 120, 0.4)))
    .pointer_events(false)
}

fn sign_style(opens : Int, s : Double) -> Style {
  Style::new()
    .absolute()
    .left(-30.0 * s)
    .top(-44.0 * s)
    .width(172.0 * s)
    .font_size(15.0 * s)
    .bold()
    .color(c_white())
    .font_family("Comic Sans MS, Inter, sans-serif")
    .white_space(@style.WhiteSpace::NoWrap)
    .flex_row()
    .justify(@style.Justify::Center)
    .pointer_events(false)
    .filters([
      @style.Filter::DropShadow(@style.Shadow::new(x=0.0, y=1.0 * s, blur=2.0 * s, color=@style.Color::rgba(120, 70, 150, 0.55))),
    ])
    .animation(swap_anim("swap-sign-" + opens.to_string(), s))
}

// ---- words -------------------------------------------------------------------

fn wave_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(616.0 * s)
    .width(DESIGN_W * s)
    .font_size(36.0 * s)
    .bold()
    .color(c_white())
    .font_family("Comic Sans MS, Inter, sans-serif")
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .pointer_events(false)
    .filters([
      @style.Filter::DropShadow(@style.Shadow::new(x=0.0, y=2.0 * s, blur=0.0, color=@style.Color::rgba(197, 156, 242, 0.8))),
    ])
}

fn wave_char_style(n : Int, s : Double) -> Style {
  Style::new()
    .inline_block()
    .white_space(@style.WhiteSpace::Pre)
    .pointer_events(false)
    .animation(
      @style.Animation::new(
        kf_wave("wave", s),
        2600,
        easing=@style.Easing::EaseInOut,
        delay_ms=n * 90,
        iterations=-1.0,
      ),
    )
}

fn wave_space_style(w : Double) -> Style {
  Style::new().width(w).shrink(0.0).pointer_events(false)
}

fn status_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(48.0 * s)
    .top(676.0 * s)
    .font_size(12.5 * s)
    .color(c_white())
    .bold()
    .flex_row()
    .gap(10.0 * s)
    .align(@style.Align::Center)
    .pointer_events(false)
    .filters([
      @style.Filter::DropShadow(@style.Shadow::new(x=0.0, y=1.0 * s, blur=2.0 * s, color=@style.Color::rgba(120, 70, 150, 0.6))),
    ])
}

fn status_dot_style(s : Double) -> Style {
  Style::new()
    .width(8.0 * s)
    .height(8.0 * s)
    .shrink(0.0)
    .radius(4.0 * s)
    .bg(@demos.style_rgb(0xff6fae))
    .display(@style.Display::Block)
    .pointer_events(false)
    .animation(@style.Animation::new(kf_lamp("lamp-rec"), 1200, easing=@style.Easing::Steps(2), iterations=-1.0))
}

fn place_style(shown : Int, s : Double) -> Style {
  Style::new().pointer_events(false).animation(swap_anim("swap-place-" + shown.to_string(), s))
}

fn nope_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(196.0 * s)
    .width(DESIGN_W * s)
    .font_size(46.0 * s)
    .bold()
    .color(c_white())
    .font_family("Comic Sans MS, Inter, sans-serif")
    .flex_row()
    .justify(@style.Justify::Center)
    .pointer_events(false)
    .filters([
      @style.Filter::DropShadow(@style.Shadow::new(x=3.0 * s, y=0.0, blur=0.0, color=@style.Color::rgba(255, 80, 160, 0.7))),
      @style.Filter::DropShadow(@style.Shadow::new(x=-3.0 * s, y=0.0, blur=0.0, color=@style.Color::rgba(80, 200, 255, 0.7))),
    ])
    .animation(
      @style.Animation::new(
        kf_nope(s),
        2600,
        easing=c_bez(),
        fill_mode=@style.FillMode::Forwards,
      ),
    )
}
