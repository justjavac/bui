// Typed `@style.Style` translation of upstream `const CSS` (rem at scale 1: 1rem = 16px
// at the 1600x900 design window) plus all 15 upstream `@keyframes` builders.
// No CSS strings, `style()` or `<style>` anywhere.

const HUD_FONT : String = "'Bahnschrift Condensed', Bahnschrift, 'Arial Narrow', sans-serif"
const MONO_FONT : String = "Consolas, monospace"

fn c_black() -> @style.Color {
  @style.Color::rgb(0, 0, 0)
}

fn c_yellow() -> @style.Color {
  @style.Color::rgb(243, 230, 0)
}

fn c_cyan() -> @style.Color {
  @style.Color::rgb(94, 246, 255)
}

fn c_blue() -> @style.Color {
  @style.Color::rgb(63, 140, 255)
}

fn c_serial() -> @style.Color {
  @style.Color::rgb(185, 174, 0)
}

fn c_say_fg() -> @style.Color {
  @style.Color::rgb(242, 238, 210)
}

fn c_t2() -> @style.Color {
  @style.Color::rgb(233, 228, 184)
}

fn c_goal_hover() -> @style.Color {
  @style.Color::rgb(255, 251, 176)
}

fn c_hot() -> @style.Color {
  @style.Color::rgb(255, 90, 74)
}

fn bdr(w : Double, c : @style.Color) -> @style.Border {
  @style.Border::new(w, c)
}

fn bdr_t(
  t : Double,
  r : Double,
  b : Double,
  l : Double,
  c : @style.Color,
) -> @style.Border {
  { width: @style.Edge::trbl(t, r, b, l), color: c, radius: 0.0 }
}

fn abs_style() -> @style.Style {
  @style.Style::new().absolute()
}

fn abs_at(x : Double, y : Double) -> @style.Style {
  abs_style().left(x).top(y)
}

fn with_anims(
  st : @style.Style,
  anims : Array[@style.Animation],
) -> @style.Style {
  { ..st, animation: Some(anims) }
}

// ---- transform & easing helpers --------------------------------------------

fn tx_x(x : Double) -> @style.Transform {
  @style.Transform::from_funcs([
    @style.TransformFunc::TranslateX(@style.Dim::px(x)),
  ])
}

fn tx_y(y : Double) -> @style.Transform {
  @style.Transform::from_funcs([
    @style.TransformFunc::TranslateY(@style.Dim::px(y)),
  ])
}

fn sc_x(sx : Double) -> @style.Transform {
  @style.Transform::from_funcs([@style.TransformFunc::ScaleX(sx)])
}

fn sc_y(sy : Double) -> @style.Transform {
  @style.Transform::from_funcs([@style.TransformFunc::ScaleY(sy)])
}

fn sc_uni(s : Double) -> @style.Transform {
  @style.Transform::from_funcs([@style.TransformFunc::Scale(s, s)])
}

fn sc_yx(sy : Double, sx : Double) -> @style.Transform {
  @style.Transform::from_funcs([
    @style.TransformFunc::ScaleY(sy),
    @style.TransformFunc::ScaleX(sx),
  ])
}

fn bez_out() -> @style.Easing {
  @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
}

fn bez_in() -> @style.Easing {
  @style.Easing::CubicBezier(0.4, 0.0, 1.0, 1.0)
}

// ---- @keyframes builders (offsets 0..1 fractions, all frames explicit props) -

fn kf_grow(name? : String) -> @style.Keyframes {
  @style.Keyframes::new(name.unwrap_or("grow"), [
    (0.0, @style.Style::new().transform(sc_x(0.0))),
    (1.0, @style.Style::new().transform(sc_x(1.0))),
  ])
}

fn anim_grow(ms : Int, delay_ms : Int, name? : String) -> @style.Animation {
  @style.Animation::new(
    kf_grow(name?=name),
    ms,
    easing=bez_out(),
    delay_ms=delay_ms,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn kf_drop() -> @style.Keyframes {
  @style.Keyframes::new("drop", [
    (
      0.0,
      @style.Style::new().opacity(0.0).transform(tx_y(-14.0)),
    ),
    (1.0, @style.Style::new().opacity(1.0).transform(tx_y(0.0))),
  ])
}

fn anim_drop() -> @style.Animation {
  @style.Animation::new(
    kf_drop(),
    360,
    easing=bez_out(),
    delay_ms=120,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn kf_toastin(id : Int) -> @style.Keyframes {
  fn st(op : Double, off : Double) -> @style.Style {
    @style.Style::new()
      .opacity(op)
      .transform(tx_x(-40.0 * (1.0 - off)))
  }
  @style.Keyframes::new("toastin-" + id.to_string(), [
    (0.0, st(0.0, 0.0)),
    (0.3, st(1.0, 0.3)),
    (0.45, st(0.3, 0.45)),
    (0.6, st(1.0, 0.6)),
    (1.0, st(1.0, 1.0)),
  ])
}

fn anim_toastin(id : Int) -> @style.Animation {
  @style.Animation::new(
    kf_toastin(id),
    420,
    easing=bez_out(),
    delay_ms=0,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn kf_toastout() -> @style.Keyframes {
  @style.Keyframes::new("toastout", [
    (0.0, @style.Style::new().opacity(1.0).transform(tx_x(0.0))),
    (1.0, @style.Style::new().opacity(0.0).transform(tx_x(-10.0))),
  ])
}

fn anim_toastout() -> @style.Animation {
  @style.Animation::new(
    kf_toastout(),
    220,
    easing=bez_in(),
    delay_ms=4600,
    fill_mode=@style.FillMode::Forwards,
  )
}

fn kf_crt(n : Int) -> @style.Keyframes {
  @style.Keyframes::new("crt-" + n.to_string(), [
    (0.0, @style.Style::new().opacity(0.0).transform(sc_yx(0.02, 0.6))),
    (0.45, @style.Style::new().opacity(1.0).transform(sc_yx(0.02, 1.0))),
    (1.0, @style.Style::new().opacity(1.0).transform(sc_yx(1.0, 1.0))),
  ])
}

fn anim_crt(n : Int) -> @style.Animation {
  @style.Animation::new(
    kf_crt(n),
    240,
    easing=bez_out(),
    delay_ms=0,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn kf_crtout(n : Int) -> @style.Keyframes {
  @style.Keyframes::new("crtout-" + n.to_string(), [
    (0.0, @style.Style::new().opacity(1.0).transform(sc_y(1.0))),
    (1.0, @style.Style::new().opacity(0.0).transform(sc_y(0.02))),
  ])
}

fn anim_crtout(n : Int) -> @style.Animation {
  @style.Animation::new(
    kf_crtout(n),
    160,
    easing=bez_in(),
    delay_ms=0,
    fill_mode=@style.FillMode::Forwards,
  )
}

fn kf_pop(name : String) -> @style.Keyframes {
  fn s_at(off : Double) -> Double {
    0.96 + 0.04 * off
  }
  fn st(op : Double, off : Double) -> @style.Style {
    @style.Style::new().opacity(op).transform(sc_uni(s_at(off)))
  }
  @style.Keyframes::new(name, [
    (0.0, st(0.0, 0.0)),
    (0.35, st(1.0, 0.35)),
    (0.5, st(0.35, 0.5)),
    (0.65, st(1.0, 0.65)),
    (1.0, st(1.0, 1.0)),
  ])
}

fn anim_pop(name : String, ms : Int) -> @style.Animation {
  @style.Animation::new(
    kf_pop(name),
    ms,
    easing=bez_out(),
    delay_ms=0,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn kf_fadeout(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, @style.Style::new().opacity(1.0).transform(tx_y(0.0))),
    (1.0, @style.Style::new().opacity(0.0).transform(tx_y(10.0))),
  ])
}

fn anim_fadeout(name : String) -> @style.Animation {
  @style.Animation::new(
    kf_fadeout(name),
    140,
    easing=bez_in(),
    delay_ms=0,
    fill_mode=@style.FillMode::Forwards,
  )
}

fn kf_rowin(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, @style.Style::new().opacity(0.0).transform(tx_x(-14.0))),
    (1.0, @style.Style::new().opacity(1.0).transform(tx_x(0.0))),
  ])
}

fn anim_rowin(dur_ms : Int, delay_ms : Int, name : String) -> @style.Animation {
  @style.Animation::new(
    kf_rowin(name),
    dur_ms,
    easing=bez_out(),
    delay_ms=delay_ms,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn kf_slotin(k : Int) -> @style.Keyframes {
  @style.Keyframes::new("slotin-" + k.to_string(), [
    (0.0, @style.Style::new().opacity(0.0).transform(tx_y(18.0))),
    (1.0, @style.Style::new().opacity(1.0).transform(tx_y(0.0))),
  ])
}

fn anim_slotin(delay_ms : Int, k : Int) -> @style.Animation {
  @style.Animation::new(
    kf_slotin(k),
    320,
    easing=bez_out(),
    delay_ms=delay_ms,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn kf_type(name : String, w_px : Double) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (
      0.0,
      @style.Style::new().clip_path(
        @style.ClipPath::inset(0.0, w_px, 0.0, 0.0),
      ),
    ),
    (
      1.0,
      @style.Style::new().clip_path(
        @style.ClipPath::inset(0.0, 0.0, 0.0, 0.0),
      ),
    ),
  ])
}

fn anim_type(name : String, w_px : Double) -> @style.Animation {
  @style.Animation::new(
    kf_type(name, w_px),
    700,
    easing=@style.Easing::Steps(24),
    delay_ms=0,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn kf_blink() -> @style.Keyframes {
  @style.Keyframes::new("blink", [
    (0.0, @style.Style::new().opacity(1.0)),
    (0.5, @style.Style::new().opacity(0.0)),
    (1.0, @style.Style::new().opacity(1.0)),
  ])
}

fn anim_blink() -> @style.Animation {
  @style.Animation::new(
    kf_blink(),
    1000,
    easing=@style.Easing::Steps(2),
    iterations=-1.0,
    fill_mode=@style.FillMode::None,
  )
}

// ---- base / body / stage ----------------------------------------------------

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: c_black(),
    fg: c_yellow(),
    font_size: 16.0,
    font_family: HUD_FONT,
    line_height: 1.2,
    font_weight: 400.0,
  }
}

fn body_style() -> @style.Style {
  @style.Style::new()
    .margin(@style.Edge::zero())
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .relative()
    .overflow(@style.Overflow::Hidden)
    .bg(c_black())
    .color(c_yellow())
    .font_family(HUD_FONT)
    .font_size(16.0)
    .line_height(1.2)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn screen_style() -> @style.Style {
  abs_style()
    .left(0.0)
    .top(0.0)
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
}

fn stage_wrap_style() -> @style.Style {
  abs_at(0.0, 0.0).width(DESIGN_W).height(DESIGN_H)
}

fn stage_style(ox : Double, oy : Double) -> @style.Style {
  abs_at(ox, oy).width(DESIGN_W).height(DESIGN_H)
}

// ---- small parts ------------------------------------------------------------

fn micro_style() -> @style.Style {
  @style.Style::new()
    .font_family(MONO_FONT)
    .font_size(10.0)
    .letter_spacing(1.0)
    .color(c_yellow())
    .white_space(@style.WhiteSpace::NoWrap)
}

fn tag_style() -> @style.Style {
  @style.Style::new().flex_row().align(@style.Align::Start).gap(8.0)
}

fn serial_style() -> @style.Style {
  @style.Style::new()
    .font_family(MONO_FONT)
    .font_size(5.0)
    .line_height(1.2)
    .color(c_serial())
    .white_space(@style.WhiteSpace::NoWrap)
}

fn grid_box_style(
  w : Double,
  h : Double,
  gap : Double,
  pad : Double,
  border_c : @style.Color,
) -> @style.Style {
  @style.Style::new()
    .width(w)
    .height(h)
    .border(bdr(1.5, border_c))
    .radius(2.0)
    .flex_row()
    .flex_wrap(@style.Wrap::Wrap)
    .gap(gap)
    .padding(@style.Edge::all(pad))
    .border_box()
}

fn grid_cell_style(sz : Double, fill_c : @style.Color) -> @style.Style {
  @style.Style::new().width(sz).height(sz).bg(fill_c).shrink(0.0)
}

// ---- bio monitor ------------------------------------------------------------

fn bio_style() -> @style.Style {
  abs_at(40.0, 30.0).width(380.0)
}

fn meter_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0)
    .margin(@style.Edge::trbl(4.0, 0.0, 0.0, 0.0))
}

fn track_style() -> @style.Style {
  @style.Style::new()
    .width(262.0)
    .height(14.0)
    .border(bdr(1.5, c_yellow()))
    .padding(@style.Edge::all(2.0))
    .border_box()
}

fn fill_style(battery : Double) -> @style.Style {
  @style.Style::new()
    .width_dim(@style.Dim::pct(battery))
    .height_dim(@style.Dim::pct(100.0))
    .bg(c_yellow())
    .transform_origin(@style.Origin::percent(0.0, 50.0))
    .transition([
      @style.Transition::new("width", 600, easing=bez_out()),
    ])
    .animation(anim_grow(900, 250))
}

fn num_style(size : Double) -> @style.Style {
  @style.Style::new()
    .font_size(size)
    .font_weight(600.0)
    .flex_row()
    .align(@style.Align::Start)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn num_small_style() -> @style.Style {
  @style.Style::new()
    .font_size(12.0)
    .margin(@style.Edge::trbl(2.0, 0.0, 0.0, 4.0))
}

fn cpu_row_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .gap(3.0)
    .margin(@style.Edge::trbl(8.0, 0.0, 0.0, 0.0))
}

fn cpu_bar_style(c : @style.Color) -> @style.Style {
  @style.Style::new()
    .width(8.0)
    .height(7.0)
    .bg(c)
    .shrink(0.0)
    .transition([@style.Transition::new("background-color", 120)])
}

fn brand_style() -> @style.Style {
  abs_at(40.0, 120.0)
}

fn word_style(size : Double, mt : Double) -> @style.Style {
  @style.Style::new()
    .font_size(size)
    .font_weight(800.0)
    .letter_spacing(1.0)
    .italic()
    .margin(@style.Edge::trbl(mt, 0.0, 0.0, 0.0))
    .white_space(@style.WhiteSpace::NoWrap)
}

// ---- banner -----------------------------------------------------------------

fn banner_style() -> @style.Style {
  abs_at(560.0, 118.0)
    .flex_row()
    .gap(14.0)
    .animation(anim_drop())
    .white_space(@style.WhiteSpace::NoWrap)
}

fn alert_col_style() -> @style.Style {
  @style.Style::new()
    .width(42.0)
    .flex_col()
    .align(@style.Align::Center)
    .shrink(0.0)
}

fn alert_box_style() -> @style.Style {
  @style.Style::new()
    .width(38.0)
    .height(38.0)
    .border(bdr(2.0, c_cyan()))
    .color(c_cyan())
    .font_size(26.0)
    .font_weight(700.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .border_box()
}

fn alert_micro_style() -> @style.Style {
  micro_style()
    .color(c_cyan())
    .font_size(8.0)
    .letter_spacing(0.0)
    .margin(@style.Edge::trbl(3.0, 0.0, 0.0, 0.0))
}

fn strip_style() -> @style.Style {
  @style.Style::new().width(470.0).shrink(0.0)
}

fn strip_bar_style() -> @style.Style {
  @style.Style::new()
    .height(44.0)
    .border(bdr_t(2.0, 2.0, 2.0, 12.0, c_cyan()))
    .bg(@style.Color::rgba(94, 246, 255, 0.14))
    .color(c_cyan())
    .font_size(23.0)
    .font_weight(600.0)
    .letter_spacing(0.5)
    .flex_row()
    .align(@style.Align::Center)
    .padding(@style.Edge::trbl(0.0, 0.0, 0.0, 18.0))
    .border_box()
    .white_space(@style.WhiteSpace::NoWrap)
}

fn type_inline_style(w : Double, anim : @style.Animation) -> @style.Style {
  @style.Style::new()
    .inline_block()
    .width(w)
    .white_space(@style.WhiteSpace::NoWrap)
    .animation(anim)
}

fn strip_bits_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .align(@style.Align::Start)
    .margin(@style.Edge::trbl(3.0, 0.0, 0.0, 0.0))
}

fn strip_micro_style() -> @style.Style {
  micro_style()
    .color(c_cyan())
    .font_size(7.0)
    .letter_spacing(0.0)
    .opacity(0.8)
}

fn chips_style() -> @style.Style {
  @style.Style::new().flex_row().gap(2.0)
}

fn chips_i_style() -> @style.Style {
  @style.Style::new()
    .width(36.0)
    .height(14.0)
    .border(bdr(1.0, c_cyan()))
    .shrink(0.0)
}

// ---- clock & minimap --------------------------------------------------------

fn clock_style() -> @style.Style {
  abs_at(1336.0, 26.0).width(230.0)
}

fn clock_head_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .justify(@style.Justify::End)
    .gap(10.0)
    .align(@style.Align::Start)
}

fn mapbox_style() -> @style.Style {
  @style.Style::new()
    .relative()
    .margin(@style.Edge::trbl(4.0, 0.0, 0.0, 0.0))
    .width(222.0)
    .height(252.0)
    .border(bdr(2.0, c_yellow()))
    .border_box()
    .overflow(@style.Overflow::Hidden)
}

fn map_canvas_style() -> @style.Style {
  abs_style()
    .left(0.0)
    .top(0.0)
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
}

fn time_style() -> @style.Style {
  abs_style()
    .left(8.0)
    .top(4.0)
    .font_size(22.0)
    .font_weight(600.0)
    .color(c_yellow())
    .flex_row()
    .align(@style.Align::End)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn time_utc_style() -> @style.Style {
  @style.Style::new()
    .font_size(11.0)
    .margin(@style.Edge::trbl(0.0, 0.0, 3.0, 4.0))
}

fn map_foot_style(secure : Bool) -> @style.Style {
  abs_style()
    .left(0.0)
    .bottom(0.0)
    .width(218.0)
    .height(30.0)
    .border(bdr_t(2.0, 0.0, 0.0, 0.0, c_yellow()))
    .bg(c_black())
    .font_size(21.0)
    .font_weight(600.0)
    .flex_row()
    .align(@style.Align::Center)
    .padding(@style.Edge::trbl(0.0, 0.0, 0.0, 8.0))
    .border_box()
    .color(if secure { c_cyan() } else { c_yellow() })
    .transition([@style.Transition::new("color", 200)])
    .white_space(@style.WhiteSpace::NoWrap)
}

fn signal_style() -> @style.Style {
  abs_style()
    .left(-40.0)
    .top(52.0)
    .width(30.0)
    .height(26.0)
    .flex_row()
    .align(@style.Align::End)
    .gap(3.0)
}

fn signal_bar_style(hgt : Double, op : Double) -> @style.Style {
  @style.Style::new()
    .width(4.0)
    .height(hgt)
    .bg(c_yellow())
    .opacity(op)
    .shrink(0.0)
    .transition([@style.Transition::new("opacity", 200)])
}

// ---- goals & shortcut keys --------------------------------------------------

fn goals_style() -> @style.Style {
  abs_at(1176.0, 340.0).width(390.0)
}

fn goals_head_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .justify(@style.Justify::End)
    .gap(10.0)
    .margin(@style.Edge::trbl(0.0, 0.0, 8.0, 0.0))
}

fn goal_style(done : Bool, hovered : Bool) -> @style.Style {
  @style.Style::new()
    .width(390.0)
    .flex_row()
    .justify(@style.Justify::End)
    .padding(@style.Edge::trbl(3.0, 0.0, 3.0, 0.0))
    .font_size(22.0)
    .font_weight(600.0)
    .letter_spacing(0.4)
    .color(if hovered { c_goal_hover() } else { c_yellow() })
    .white_space(@style.WhiteSpace::NoWrap)
    .opacity(if done { 0.38 } else { 1.0 })
    .clip_path(@style.ClipPath::inset(0.0, 0.0, 0.0, 0.0))
    .transition([
      @style.Transition::new("opacity", 160),
      @style.Transition::new("color", 160),
    ])
    .hover(@style.Style::new().color(c_goal_hover()))
}

fn goal_wrap_style(w : Double) -> @style.Style {
  @style.Style::new().relative().width(w).white_space(@style.WhiteSpace::NoWrap)
}

fn strike_style(w : Double) -> @style.Style {
  abs_style()
    .left(0.0)
    .top(11.0)
    .width(w)
    .height(1.5)
    .bg(c_yellow())
    .pointer_events(false)
}

fn hint_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .justify(@style.Justify::End)
    .align(@style.Align::Start)
    .gap(10.0)
    .margin(@style.Edge::trbl(8.0, 0.0, 0.0, 0.0))
    .color(c_cyan())
    .font_size(20.0)
    .line_height(1.2)
    .text_align(@style.TextAlign::Right)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn dia_style(size : Double, bg : @style.Color, mt : Double) -> @style.Style {
  @style.Style::new()
    .width(size)
    .height(size)
    .bg(bg)
    .rotate(45.0)
    .margin(@style.Edge::trbl(mt, 0.0, 0.0, 0.0))
    .shrink(0.0)
}

fn keys_style() -> @style.Style {
  abs_at(1276.0, 560.0).width(290.0)
}

fn keys_head_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .justify(@style.Justify::End)
    .gap(10.0)
    .margin(@style.Edge::trbl(0.0, 0.0, 6.0, 0.0))
}

fn key_row_style(hovered : Bool) -> @style.Style {
  @style.Style::new()
    .width(290.0)
    .height(40.0)
    .flex_row()
    .justify(@style.Justify::End)
    .align(@style.Align::Center)
    .gap(12.0)
    .color(if hovered { c_cyan() } else { c_blue() })
    .font_size(20.0)
    .font_weight(600.0)
    .letter_spacing(0.5)
    .white_space(@style.WhiteSpace::NoWrap)
    .hover(@style.Style::new().color(c_cyan()))
    .active(
      @style.Style::new().transform(@style.Transform::scale(0.96)),
    )
    .transition([
      @style.Transition::new("color", 120),
      @style.Transition::new("transform", 120),
    ])
}

fn cap_style() -> @style.Style {
  @style.Style::new()
    .width(26.0)
    .height(26.0)
    .border(bdr(2.0, c_yellow()))
    .radius(15.0)
    .color(c_yellow())
    .font_size(14.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .shrink(0.0)
}

fn who_cap_style() -> @style.Style {
  cap_style().width(30.0).height(30.0).radius(17.0)
}

// ---- toasts -----------------------------------------------------------------

fn toasts_style() -> @style.Style {
  abs_at(40.0, 226.0).width(440.0)
}

fn toast_style(id : Int) -> @style.Style {
  with_anims(
    @style.Style::new()
      .flex_row()
      .gap(14.0)
      .margin(@style.Edge::trbl(0.0, 0.0, 18.0, 0.0)),
    [anim_toastin(id), anim_toastout()],
  )
}

fn chip_style() -> @style.Style {
  @style.Style::new()
    .width(56.0)
    .height(72.0)
    .bg(c_yellow())
    .relative()
    .shrink(0.0)
    .clip_path(
      @style.ClipPath::polygon([
        (0.0, 0.0),
        (100.0, 0.0),
        (100.0, 100.0),
        (22.0, 100.0),
        (0.0, 86.0),
      ]),
    )
}

fn disc_style() -> @style.Style {
  abs_style()
    .left(13.0)
    .top(18.0)
    .width(30.0)
    .height(30.0)
    .border(bdr(3.0, c_black()))
    .radius(15.0)
    .border_box()
}

fn disc_dot_style() -> @style.Style {
  abs_style()
    .left(8.0)
    .top(8.0)
    .width(8.0)
    .height(8.0)
    .radius(4.0)
    .bg(c_black())
}

fn toast_body_style() -> @style.Style {
  @style.Style::new().white_space(@style.WhiteSpace::NoWrap)
}

fn toast_hd_style() -> @style.Style {
  @style.Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0)
    .font_size(20.0)
    .font_weight(700.0)
}

fn toast_t1_style() -> @style.Style {
  @style.Style::new()
    .font_size(20.0)
    .font_weight(600.0)
    .letter_spacing(0.5)
    .margin(@style.Edge::trbl(4.0, 0.0, 0.0, 0.0))
    .white_space(@style.WhiteSpace::NoWrap)
}

fn toast_t2_style() -> @style.Style {
  @style.Style::new()
    .font_size(13.0)
    .letter_spacing(0.5)
    .margin(@style.Edge::trbl(6.0, 0.0, 0.0, 0.0))
    .color(c_t2())
    .white_space(@style.WhiteSpace::NoWrap)
}

// ---- crosshair & focused window ---------------------------------------------

fn cross_style(op : Double) -> @style.Style {
  abs_at(760.0, 420.0)
    .width(80.0)
    .height(60.0)
    .opacity(op)
    .clip_path(@style.ClipPath::inset(0.0, 0.0, 0.0, 0.0))
    .transition([@style.Transition::new("opacity", 200)])
    .pointer_events(false)
}

fn cross_bar_style(l : Double, t : Double, w : Double, h : Double) -> @style.Style {
  abs_style().left(l).top(t).width(w).height(h).bg(c_yellow()).pointer_events(false)
}

fn win_style(leaving : Bool, n : Int) -> @style.Style {
  let base = abs_at(470.0, 210.0)
    .width(660.0)
    .z_index(5)
    .bg(@style.Color::rgba(0, 0, 0, 0.82))
    .border(bdr(1.5, c_yellow()))
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0,
        color=@style.Color::rgba(243, 230, 0, 0.15),
      ),
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=40.0,
        spread=0.0,
        color=@style.Color::rgba(243, 230, 0, 0.12),
      ),
    ])
    .color(c_yellow())
    .transform_origin(@style.Origin::center())
    .white_space(@style.WhiteSpace::NoWrap)
  if leaving {
    base.animation(anim_crtout(n)).pointer_events(false)
  } else {
    base.animation(anim_crt(n))
  }
}

fn win_title_style() -> @style.Style {
  @style.Style::new()
    .height(40.0)
    .bg(c_yellow())
    .color(c_black())
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
    .padding(@style.Edge::trbl(0.0, 0.0, 0.0, 14.0))
    .font_size(22.0)
    .font_weight(700.0)
    .letter_spacing(1.0)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn win_x_style(hovered : Bool) -> @style.Style {
  @style.Style::new()
    .width(44.0)
    .height(40.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_size(20.0)
    .shrink(0.0)
    .bg(if hovered { c_black() } else { @style.Color::rgba(0, 0, 0, 0.0) })
    .color(if hovered { c_yellow() } else { c_black() })
    .hover(@style.Style::new().bg(c_black()).color(c_yellow()))
    .transition([
      @style.Transition::new("background-color", 100),
      @style.Transition::new("color", 100),
    ])
}

fn win_body_style() -> @style.Style {
  @style.Style::new().padding(@style.Edge::trbl(14.0, 18.0, 18.0, 18.0))
}

fn line_style(r : Int, n : Int) -> @style.Style {
  @style.Style::new()
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .padding(@style.Edge::trbl(7.0, 0.0, 7.0, 0.0))
    .border(bdr_t(0.0, 0.0, 1.0, 0.0, @style.Color::rgba(243, 230, 0, 0.18)))
    .font_size(18.0)
    .letter_spacing(0.5)
    .white_space(@style.WhiteSpace::NoWrap)
    .animation(
      anim_rowin(
        260,
        160 + r * 40,
        "rowin-win-" + n.to_string() + "-" + r.to_string(),
      ),
    )
}

fn line_val_style() -> @style.Style {
  @style.Style::new().font_weight(600.0).color(c_cyan())
}

fn load_style() -> @style.Style {
  @style.Style::new()
    .margin(@style.Edge::trbl(14.0, 0.0, 0.0, 0.0))
    .height(8.0)
    .border(bdr(1.0, c_yellow()))
    .padding(@style.Edge::all(1.0))
}

fn load_fill_style() -> @style.Style {
  @style.Style::new()
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .bg(c_cyan())
    .transform_origin(@style.Origin::percent(0.0, 50.0))
    .animation(anim_grow(1200, 200, name="grow-load"))
}

fn brk_style(size : Double, color : @style.Color, corner : Int) -> @style.Style {
  match corner {
    0 =>
      abs_style()
        .left(0.0)
        .top(0.0)
        .width(size)
        .height(size)
        .border(bdr_t(2.0, 0.0, 0.0, 2.0, color))
        .pointer_events(false)
    1 =>
      abs_style()
        .right(0.0)
        .top(0.0)
        .width(size)
        .height(size)
        .border(bdr_t(2.0, 2.0, 0.0, 0.0, color))
        .pointer_events(false)
    2 =>
      abs_style()
        .left(0.0)
        .bottom(0.0)
        .width(size)
        .height(size)
        .border(bdr_t(0.0, 0.0, 2.0, 2.0, color))
        .pointer_events(false)
    _ =>
      abs_style()
        .right(0.0)
        .bottom(0.0)
        .width(size)
        .height(size)
        .border(bdr_t(0.0, 2.0, 2.0, 0.0, color))
        .pointer_events(false)
  }
}

// ---- choice list (.ask) -----------------------------------------------------

fn ask_style(leaving : Bool, n : Int) -> @style.Style {
  let base = abs_at(390.0, 560.0)
    .flex_row()
    .gap(14.0)
    .z_index(6)
    .color(c_yellow())
    .white_space(@style.WhiteSpace::NoWrap)
  if leaving {
    base
      .animation(anim_fadeout("fadeout-ask-" + n.to_string()))
      .pointer_events(false)
  } else {
    base.animation(anim_pop("pop-ask-" + n.to_string(), 200))
  }
}

fn who_style() -> @style.Style {
  @style.Style::new().flex_row().gap(12.0).align(@style.Align::Start)
}

fn who_name_style() -> @style.Style {
  @style.Style::new()
    .height(34.0)
    .border(bdr(2.0, c_yellow()))
    .padding(@style.Edge::trbl(0.0, 16.0, 0.0, 16.0))
    .font_size(22.0)
    .font_weight(700.0)
    .letter_spacing(1.0)
    .flex_row()
    .align(@style.Align::Center)
    .bg(c_black())
    .color(c_yellow())
    .white_space(@style.WhiteSpace::NoWrap)
}

fn opts_style() -> @style.Style {
  @style.Style::new()
    .width(560.0)
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=24.0,
        spread=0.0,
        color=@style.Color::rgba(0, 0, 0, 0.65),
      ),
    )
}

fn opt_style(
  selected : Bool,
  warn : Bool,
  k : Int,
  n : Int,
) -> @style.Style {
  let (border_c, bg, fg, bw) = if selected {
    (c_cyan(), @style.Color::rgba(94, 246, 255, 0.16), c_cyan(), 2.0)
  } else if warn {
    (c_yellow(), @style.Color::rgba(0, 0, 0, 0.6), c_yellow(), 0.0)
  } else {
    (c_blue(), @style.Color::rgba(0, 0, 0, 0.6), c_blue(), 0.0)
  }
  @style.Style::new()
    .height(42.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0)
    .padding(@style.Edge::trbl(0.0, 0.0, 0.0, 12.0))
    .font_size(21.0)
    .font_weight(600.0)
    .letter_spacing(0.4)
    .margin(@style.Edge::trbl(0.0, 0.0, 4.0, 0.0))
    .border(bdr_t(bw, bw, bw, 5.0, border_c))
    .bg(bg)
    .color(fg)
    .border_box()
    .white_space(@style.WhiteSpace::NoWrap)
    .transition([
      @style.Transition::new("background-color", 90),
      @style.Transition::new("color", 90),
      @style.Transition::new("border-color", 90),
    ])
    .animation(
      anim_rowin(
        220,
        60 + k * 40,
        "rowin-opt-" + n.to_string() + "-" + k.to_string(),
      ),
    )
}

fn opt_n_style() -> @style.Style {
  @style.Style::new()
    .margin(
      { ..@style.Edge::zero(), left: @style.Dim::auto_(), right: @style.Dim::px(14.0) },
    )
    .opacity(0.8)
    .shrink(0.0)
}

// ---- status line (.say) -----------------------------------------------------

fn say_style() -> @style.Style {
  abs_at(0.0, 770.0)
    .width(1600.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(24.0)
    .letter_spacing(0.4)
    .color(c_say_fg())
    .white_space(@style.WhiteSpace::NoWrap)
}

fn type_row_style(w : Double, anim : @style.Animation) -> @style.Style {
  @style.Style::new()
    .flex_row()
    .white_space(@style.WhiteSpace::Pre)
    .width(w)
    .animation(anim)
}

fn say_b_style() -> @style.Style {
  @style.Style::new().color(c_blue()).font_weight(600.0).white_space(@style.WhiteSpace::NoWrap)
}

// ---- taskbar / dock / tray --------------------------------------------------

fn taskbar_style() -> @style.Style {
  abs_at(40.0, 790.0).width(1520.0).height(96.0)
}

fn taskbar_micro_style() -> @style.Style {
  micro_style().absolute().left(0.0).top(0.0)
}

fn dock_style() -> @style.Style {
  abs_style().left(0.0).top(20.0).flex_row().gap(12.0).align(@style.Align::Start)
}

fn start_style(on : Bool) -> @style.Style {
  let base = @style.Style::new()
    .width(66.0)
    .height(66.0)
    .relative()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .margin(@style.Edge::trbl(0.0, 12.0, 0.0, 0.0))
    .shrink(0.0)
    .active(@style.Style::new().transform(@style.Transform::scale(0.96)))
    .transition([
      @style.Transition::new("transform", 140, easing=bez_out()),
      @style.Transition::new("background-color", 140, easing=bez_out()),
    ])
  if on { base.bg(c_yellow()) } else { base }
}

fn slot_wrap_style() -> @style.Style {
  @style.Style::new()
    .relative()
    .width(66.0)
    .height(66.0)
    .shrink(0.0)
    .pointer_events(false)
}

fn slot_style(focus : Bool, hovered : Bool, k : Int) -> @style.Style {
  let border_c = if focus || hovered {
    c_yellow()
  } else {
    @style.Color::rgba(243, 230, 0, 0.5)
  }
  let fg = if focus || hovered {
    c_yellow()
  } else {
    @style.Color::rgba(243, 230, 0, 0.75)
  }
  let base = abs_style()
    .left(0.0)
    .top(0.0)
    .width(66.0)
    .height(66.0)
    .border(bdr(1.5, border_c))
    .border_box()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_size(30.0)
    .color(fg)
    .shrink(0.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .hover(
      @style.Style::new()
        .border(bdr(1.5, c_yellow()))
        .color(c_yellow())
        .transform(tx_y(-3.0)),
    )
    .active(@style.Style::new().transform(@style.Transform::scale(0.96)))
    .transition([
      @style.Transition::new("transform", 140, easing=bez_out()),
      @style.Transition::new("border-color", 140, easing=bez_out()),
      @style.Transition::new("background-color", 140, easing=bez_out()),
      @style.Transition::new("color", 140, easing=bez_out()),
    ])
    .animation(anim_slotin(300 + k * 40, k))
  let base2 = if hovered { base.transform(tx_y(-3.0)) } else { base }
  if focus { base2.bg(@style.Color::rgba(243, 230, 0, 0.16)) } else { base2 }
}

fn slot_no_style(dy : Double, op : Double) -> @style.Style {
  abs_style()
    .left(0.0)
    .top(dy)
    .width(13.0)
    .height(18.0)
    .bg(c_yellow())
    .color(c_black())
    .font_size(9.0)
    .font_weight(700.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .opacity(op)
    .pointer_events(false)
}

fn slot_lbl_style(dy : Double, op : Double) -> @style.Style {
  abs_style()
    .left(1.5)
    .top(71.9 + dy)
    .font_family(MONO_FONT)
    .font_size(8.0)
    .letter_spacing(0.5)
    .color(c_serial())
    .opacity(op)
    .white_space(@style.WhiteSpace::NoWrap)
    .pointer_events(false)
}

fn slot_run_style(k : Int, dy : Double) -> @style.Style {
  abs_style()
    .left(11.5)
    .top(67.5 + dy)
    .width(43.0)
    .height(3.0)
    .bg(c_yellow())
    .transform_origin(@style.Origin::percent(50.0, 50.0))
    .animation(anim_grow(260, 0, name="grow-run-" + k.to_string()))
    .pointer_events(false)
}

fn tray_style() -> @style.Style {
  abs_style().right(0.0).top(18.0).flex_row().gap(26.0).align(@style.Align::Center)
}

fn code_style() -> @style.Style {
  @style.Style::new().flex_row().gap(2.0).height(34.0).align(@style.Align::Stretch)
}

fn code_bar_style(w : Double) -> @style.Style {
  @style.Style::new().width(w).bg(c_yellow()).opacity(0.85).shrink(0.0)
}

fn edge_style() -> @style.Style {
  abs_at(0.0, 640.0).width(30.0).flex_col().gap(2.0)
}

fn edge_bar_style(hgt : Double) -> @style.Style {
  @style.Style::new().height(hgt).bg(c_serial()).shrink(0.0)
}

// ---- launcher panel ---------------------------------------------------------

fn launch_style(leaving : Bool, n : Int) -> @style.Style {
  let base = abs_at(40.0, 396.0)
    .width(420.0)
    .z_index(7)
    .bg(@style.Color::rgba(0, 0, 0, 0.9))
    .border(bdr(1.5, c_yellow()))
    .color(c_yellow())
    .transform_origin(@style.Origin::bottom_left())
    .white_space(@style.WhiteSpace::NoWrap)
  if leaving {
    base
      .animation(anim_fadeout("fadeout-launch-" + n.to_string()))
      .pointer_events(false)
  } else {
    base.animation(anim_pop("pop-launch-" + n.to_string(), 220))
  }
}

fn launch_title_style() -> @style.Style {
  @style.Style::new()
    .height(36.0)
    .bg(c_yellow())
    .color(c_black())
    .flex_row()
    .align(@style.Align::Center)
    .padding(@style.Edge::trbl(0.0, 0.0, 0.0, 12.0))
    .font_size(19.0)
    .font_weight(700.0)
    .letter_spacing(1.0)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn launch_prompt_style() -> @style.Style {
  @style.Style::new()
    .padding(@style.Edge::trbl(10.0, 14.0, 6.0, 14.0))
    .font_family(MONO_FONT)
    .font_size(13.0)
    .color(c_cyan())
    .flex_row()
    .align(@style.Align::Center)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn caret_style() -> @style.Style {
  @style.Style::new()
    .inline_block()
    .width(8.0)
    .height(14.0)
    .bg(c_cyan())
    .margin(@style.Edge::trbl(0.0, 0.0, 0.0, 2.0))
    .shrink(0.0)
    .animation(anim_blink())
}

fn prog_style(on : Bool, k : Int, n : Int) -> @style.Style {
  let base = @style.Style::new()
    .height(40.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
    .gap(14.0)
    .padding(@style.Edge::trbl(0.0, 14.0, 0.0, 14.0))
    .font_size(19.0)
    .font_weight(600.0)
    .letter_spacing(0.5)
    .color(if on { c_black() } else { c_yellow() })
    .transition([
      @style.Transition::new("background-color", 80),
      @style.Transition::new("color", 80),
    ])
    .white_space(@style.WhiteSpace::NoWrap)
    .animation(
      anim_rowin(
        220,
        80 + k * 40,
        "rowin-prog-" + n.to_string() + "-" + k.to_string(),
      ),
    )
  if on { base.bg(c_cyan()) } else { base.bg(@style.Color::rgba(0, 0, 0, 0.0)) }
}

fn prog_left_style() -> @style.Style {
  @style.Style::new().flex_row().align(@style.Align::Center).gap(14.0)
}

fn prog_g_style() -> @style.Style {
  @style.Style::new()
    .width(26.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(20.0)
    .shrink(0.0)
}

fn prog_st_style(on : Bool) -> @style.Style {
  @style.Style::new()
    .font_family(MONO_FONT)
    .font_size(10.0)
    .color(if on { c_black() } else { c_serial() })
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
}

fn launch_foot2_style() -> @style.Style {
  @style.Style::new()
    .padding(@style.Edge::trbl(8.0, 14.0, 10.0, 14.0))
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
}

/// Resolves a plain typography-only `ComputedStyle` for `measure_line_width`.
fn measure_style(
  size : Double,
  weight : Double,
  ls : Double,
  family : String,
) -> @style.ComputedStyle {
  @style.resolve(
    @style.Style::new()
      .font_size(size)
      .font_weight(weight)
      .letter_spacing(ls)
      .font_family(family)
      .white_space(@style.WhiteSpace::NoWrap),
    theme=demo_theme(),
  )
}

fn measured_w(
  s : String,
  size : Double,
  weight : Double,
  ls : Double,
  family : String,
) -> Double {
  @ui.measure_line_width(s, measure_style(size, weight, ls, family))
}
