// Typed `Style` translation of upstream aero.rs `const CSS` (81 style rules +
// 2 @keyframes `rise` / `pop`). Every CSS px value is multiplied by `sc`
// (upstream `rem_css` + `Fit` root font scaling). No CSS strings are used.
//
// Unsupported CSS-only properties with no `Style` counterpart are omitted:
// `text-shadow`, `cursor: pointer`, `user-select: none`,
// `-webkit-font-smoothing`, `font-variant-numeric: tabular-nums`.

using @style {type Style, type Color, type Edge, type Dim}

///|
fn rgba_c(r : Int, g : Int, b : Int, a : Double) -> Color {
  @style.Color::rgba(r, g, b, a)
}

///|
fn lin2(angle : Double, c1 : Int, c2 : Int) -> @style.Paint {
  @style.Paint::LinearGradient(angle, [
    { offset: 0.0, color: @demos.style_rgb(c1) },
    { offset: 1.0, color: @demos.style_rgb(c2) },
  ])
}

///|
fn lin_a(angle : Double, stops : Array[(Double, Double)]) -> @style.Paint {
  @style.Paint::LinearGradient(angle, [
    { offset: stops[0].0, color: rgba_c(255, 255, 255, stops[0].1) },
    { offset: stops[1].0, color: rgba_c(255, 255, 255, stops[1].1) },
  ])
}

///|
fn cubic_btn() -> @style.Easing {
  @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
}

// ---- root / canvas ---------------------------------------------------------

///|
fn root_style(win_w : Double, win_h : Double, sc : Double) -> Style {
  Style::new()
    .relative()
    .margin(Edge::all(0.0))
    .width(win_w)
    .height(win_h)
    .overflow(@style.Overflow::Hidden)
    .bg(@demos.style_rgb(0x3d8ee6))
    .color(Color::rgb(255, 255, 255))
    .font_size(14.0 * sc)
    .font_family("Segoe UI")
}

///|
fn sky_style(win_w : Double, win_h : Double) -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(win_w).height(win_h)
}

///|
fn app_style(ox : Double, oy : Double, sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(ox)
    .top(oy)
    .width(1200.0 * sc)
    .height(776.0 * sc)
}

// ---- glass, gloss, rise ----------------------------------------------------

///|
fn glass_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .radius(22.0 * sc)
    .bg(rgba_c(255, 255, 255, 0.13))
    .backdrop_filters([
      @style.Filter::Saturate(1.5),
    ])
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=14.0 * sc,
        blur=40.0 * sc,
        color=rgba_c(8, 50, 120, 0.28),
      ),
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * sc,
        color=rgba_c(255, 255, 255, 0.42),
      ),
      @style.Shadow::new(
        x=0.0,
        y=1.0 * sc,
        blur=0.0,
        color=rgba_c(255, 255, 255, 0.75),
        inset=true,
      ),
    ])
}

///|
fn gloss_style(sc : Double) -> Style {
  // Starts at y = 22px (past the 22px corner arc) with no corner radius so the
  // shared painter uses native C `raster.gradient`: smooth sheen, zero band edge.
  Style::new()
    .absolute()
    .left(0.0)
    .top(22.0 * sc)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(44.0))
    .bg_paint(lin_a(180.0, [(0.0, 0.16), (1.0, 0.0)]))
    .pointer_events(false)
}

///|
fn rise_kf(sc : Double) -> @style.Keyframes {
  @style.Keyframes::new("rise", [
    (
      0.0,
      Style::new()
        .opacity(0.0)
        .transform(
          @style.Transform::from_funcs([
            @style.TransformFunc::TranslateY(Dim::px(14.0 * sc)),
          ]),
        ),
    ),
    (
      1.0,
      Style::new()
        .opacity(1.0)
        .transform(
          @style.Transform::from_funcs([
            @style.TransformFunc::TranslateY(Dim::px(0.0)),
          ]),
        ),
    ),
  ])
}

///|
fn rise_style(sc : Double, delay_ms : Int, enabled : Bool) -> Style {
  if enabled {
    Style::new().animation(
      @style.Animation::new(
        rise_kf(sc),
        520,
        easing=cubic_btn(),
        delay_ms=delay_ms,
        fill_mode=@style.FillMode::Backwards,
      ),
    )
  } else {
    Style::new()
  }
}

// ---- buttons / shine / swap ------------------------------------------------

///|
fn btn_style(_sc : Double) -> Style {
  Style::new()
    .relative()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .active(Style::new().scale(0.96))
    .transition([
      @style.Transition::new("transform", 140, easing=cubic_btn()),
      @style.Transition::new("background-color", 140, easing=cubic_btn()),
    ])
}

///|
fn orb_style(sc : Double, d : Double) -> Style {
  let stops = fn(hover : Bool) -> @style.Paint {
    let lift = fn(a : Double) -> Double { if hover { 0.22 + 0.78 * a } else { a } }
    @style.Paint::LinearGradient(180.0, [
      { offset: 0.0, color: rgba_c(255, 255, 255, lift(0.55)) },
      { offset: 0.55, color: rgba_c(255, 255, 255, lift(0.18)) },
      { offset: 1.0, color: rgba_c(255, 255, 255, lift(0.3)) },
    ])
  }
  btn_style(sc)
    .width(d * sc)
    .height(d * sc)
    .radius(d * sc * 0.5)
    .bg_paint(stops(false))
    .shadows([
      @style.Shadow::new(x=0.0, y=4.0 * sc, blur=12.0 * sc, color=rgba_c(10, 60, 140, 0.25)),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(255, 255, 255, 0.6)),
      @style.Shadow::new(x=0.0, y=1.0 * sc, blur=0.0, color=rgba_c(255, 255, 255, 1.0), inset=true),
    ])
    .hover(Style::new().bg_paint(stops(true)))
}

///|
fn go_style(sc : Double) -> Style {
  btn_style(sc)
    .width(60.0 * sc)
    .height(60.0 * sc)
    .radius(30.0 * sc)
    .bg_paint(
      @style.Paint::LinearGradient(180.0, [
        { offset: 0.0, color: @demos.style_rgb(0xb8ff8a) },
        { offset: 0.48, color: @demos.style_rgb(0x4fd12f) },
        { offset: 0.52, color: @demos.style_rgb(0x2a9e18) },
        { offset: 1.0, color: @demos.style_rgb(0x4ec431) },
      ]),
    )
    .shadows([
      @style.Shadow::new(x=0.0, y=6.0 * sc, blur=18.0 * sc, color=rgba_c(30, 120, 10, 0.45)),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(255, 255, 255, 0.7)),
      @style.Shadow::new(x=0.0, y=2.0 * sc, blur=1.0 * sc, color=rgba_c(255, 255, 255, 0.8), inset=true),
    ])
}

///|
fn pearl_style(sc : Double) -> Style {
  btn_style(sc)
    .width(48.0 * sc)
    .height(48.0 * sc)
    .radius(24.0 * sc)
    .bg_paint(
      @style.Paint::LinearGradient(180.0, [
        { offset: 0.0, color: @demos.style_rgb(0xffffff) },
        { offset: 0.5, color: @demos.style_rgb(0xe9f4ff) },
        { offset: 0.52, color: @demos.style_rgb(0xcfe3f7) },
        { offset: 1.0, color: @demos.style_rgb(0xf4f9ff) },
      ]),
    )
    .shadows([
      @style.Shadow::new(x=0.0, y=4.0 * sc, blur=14.0 * sc, color=rgba_c(10, 60, 140, 0.3)),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(255, 255, 255, 0.9)),
    ])
}

///|
fn shine_style(sc : Double) -> Style {
  let s = Style::new()
    .absolute()
    .width_dim(Dim::pct(72.0))
    .height_dim(Dim::pct(42.0))
    .radius(50.0 * sc)
    .bg_paint(lin_a(180.0, [(0.0, 0.85), (1.0, 0.0)]))
    .pointer_events(false)
  { ..s, left: Some(Dim::pct(14.0)), top: Some(Dim::pct(5.0)) }
}

// ---- top bar ---------------------------------------------------------------

///|
fn logo_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(18.0 * sc)
    .top(14.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0 * sc)
    .font_size(22.0 * sc)
    .font_weight(700.0)
    .letter_spacing(-0.5 * sc)
}

///|
fn mark_style(sc : Double) -> Style {
  Style::new()
    .relative()
    .width(34.0 * sc)
    .height(34.0 * sc)
    .radius(17.0 * sc)
    .shrink(0.0)
    .bg_paint(
      @style.Paint::LinearGradient(180.0, [
        { offset: 0.0, color: @demos.style_rgb(0xa6ff7a) },
        { offset: 0.55, color: @demos.style_rgb(0x3cc522) },
        { offset: 1.0, color: @demos.style_rgb(0x1f8f12) },
      ]),
    )
    .shadows([
      @style.Shadow::new(x=0.0, y=3.0 * sc, blur=10.0 * sc, color=rgba_c(20, 110, 10, 0.45)),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(255, 255, 255, 0.7)),
    ])
    .pointer_events(false)
}

///|
fn search_style(sc : Double) -> Style {
  glass_style(sc)
    .backdrop_filters([
      @style.Filter::Blur(20.0 * sc),
      @style.Filter::Saturate(1.5),
    ])
    .left(280.0 * sc)
    .top(12.0 * sc)
    .width(420.0 * sc)
    .height(40.0 * sc)
    .radius(20.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0 * sc)
    .padding(Edge::trbl(0.0, 16.0 * sc, 0.0, 16.0 * sc))
    .border_box()
    .font_size(14.0 * sc)
    .color(rgba_c(255, 255, 255, 0.85))
}

///|
fn pill_style(sc : Double) -> Style {
  glass_style(sc)
    .height(40.0 * sc)
    .radius(20.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0 * sc)
    .padding(Edge::trbl(0.0, 16.0 * sc, 0.0, 16.0 * sc))
    .border_box()
    .font_size(14.0 * sc)
    .font_weight(600.0)
}

///|
fn avatar_style(sc : Double, d : Double) -> Style {
  Style::new()
    .width(d * sc)
    .height(d * sc)
    .radius(d * sc * 0.5)
    .shrink(0.0)
    .bg_paint(
      @style.Paint::LinearGradient(135.0, [
        { offset: 0.0, color: @demos.style_rgb(0xffd27a) },
        { offset: 0.55, color: @demos.style_rgb(0xff7aa8) },
        { offset: 1.0, color: @demos.style_rgb(0x7a8cff) },
      ]),
    )
    .shadows([
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(255, 255, 255, 0.8)),
    ])
    .pointer_events(false)
}

// ---- sidebar ---------------------------------------------------------------

///|
fn nav_box_style(sc : Double) -> Style {
  Style::new()
    .block()
    .width(232.0 * sc)
    .border_box()
    .margin(Edge::all(10.0 * sc))
    .padding(Edge::all(6.0 * sc))
    .radius(16.0 * sc)
    .bg(rgba_c(255, 255, 255, 0.14))
    .shadows([
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(255, 255, 255, 0.3)),
    ])
}

///|
fn navi_style(sc : Double, sel : Bool) -> Style {
  let s = Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0 * sc)
    .height(40.0 * sc)
    .width(220.0 * sc)
    .border_box()
    .padding(Edge::trbl(0.0, 12.0 * sc, 0.0, 12.0 * sc))
    .radius(10.0 * sc)
    .font_size(15.0 * sc)
    .font_weight(600.0)
    .transition([@style.Transition::new("background-color", 140)])
  if sel {
    s.bg(rgba_c(255, 255, 255, 0.38)).shadows([
      @style.Shadow::new(x=0.0, y=1.0 * sc, blur=0.0, color=rgba_c(255, 255, 255, 0.8), inset=true),
    ])
  } else {
    s.hover(Style::new().bg(rgba_c(255, 255, 255, 0.16)))
  }
}

///|
fn plhead_style(sc : Double) -> Style {
  Style::new()
    .width(252.0 * sc)
    .border_box()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
    .padding(Edge::trbl(8.0 * sc, 18.0 * sc, 6.0 * sc, 18.0 * sc))
    .font_size(13.0 * sc)
    .font_weight(700.0)
}

///|
fn pl_style(sc : Double, sel : Bool) -> Style {
  let s = Style::new()
    .width(232.0 * sc)
    .border_box()
    .margin(Edge::trbl(0.0, 10.0 * sc, 0.0, 10.0 * sc))
    .padding(Edge::trbl(0.0, 8.0 * sc, 0.0, 8.0 * sc))
    .flex_row()
    .align(@style.Align::Center)
    .gap(12.0 * sc)
    .height(56.0 * sc)
    .radius(12.0 * sc)
    .transition([@style.Transition::new("background-color", 140)])
  if sel {
    s.bg(rgba_c(255, 255, 255, 0.32))
  } else {
    s.hover(Style::new().bg(rgba_c(255, 255, 255, 0.16)))
  }
}

///|
fn pl_art_style(sc : Double, c1 : Int, c2 : Int) -> Style {
  Style::new()
    .relative()
    .width(44.0 * sc)
    .height(44.0 * sc)
    .radius(8.0 * sc)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .bg_paint(lin2(135.0, c1, c2))
    .shadows([
      @style.Shadow::new(x=0.0, y=2.0 * sc, blur=6.0 * sc, color=rgba_c(0, 40, 100, 0.25)),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(0, 0, 0, 0.1)),
    ])
    .pointer_events(false)
}

///|
fn pl_art_shine_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(44.0 * sc)
    .height(22.0 * sc)
    .corner_radius(8.0 * sc, 8.0 * sc, 0.0, 0.0)
    .bg_paint(lin_a(180.0, [(0.0, 0.55), (1.0, 0.0)]))
    .pointer_events(false)
}

// ---- album header / tracks -------------------------------------------------

///|
fn cover_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(24.0 * sc)
    .top(24.0 * sc)
    .width(176.0 * sc)
    .height(176.0 * sc)
    .radius(12.0 * sc)
    .shadows([
      @style.Shadow::new(x=0.0, y=12.0 * sc, blur=28.0 * sc, color=rgba_c(0, 40, 110, 0.4)),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(0, 0, 0, 0.1)),
    ])
}

///|
fn kind_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(228.0 * sc)
    .top(46.0 * sc)
    .font_size(13.0 * sc)
    .font_weight(600.0)
}

///|
fn title_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(224.0 * sc)
    .top(62.0 * sc)
    .font_size(64.0 * sc)
    .font_weight(800.0)
    .letter_spacing(-2.0 * sc)
    .line_height(1.1)
}

///|
fn by_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(228.0 * sc)
    .top(146.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0 * sc)
    .font_size(14.0 * sc)
    .font_weight(700.0)
}

///|
fn meta2_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(228.0 * sc)
    .top(178.0 * sc)
    .font_size(13.0 * sc)
    .opacity(0.9)
}

///|
fn actions_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(24.0 * sc)
    .top(222.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .gap(16.0 * sc)
}

///|
fn thead_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(16.0 * sc)
    .top(296.0 * sc)
    .width(872.0 * sc)
    .height(30.0 * sc)
    .border_box()
    .flex_row()
    .align(@style.Align::Center)
    .font_size(13.0 * sc)
    .font_weight(600.0)
    .opacity(0.85)
    .border({
      width: Edge::trbl(0.0, 0.0, 1.0 * sc, 0.0),
      color: rgba_c(255, 255, 255, 0.3),
      radius: 0.0,
    })
}

///|
fn list_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(16.0 * sc)
    .top(332.0 * sc)
    .width(872.0 * sc)
    .height(240.0 * sc)
    .overflow(@style.Overflow::Auto)
}

///|
fn row_style(sc : Double, on : Bool, hover : Bool) -> Style {
  let s = Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .height(46.0 * sc)
    .width(872.0 * sc)
    .radius(10.0 * sc)
    .font_size(14.0 * sc)
    .transition([
      @style.Transition::new("background-color", 120),
      @style.Transition::new("box-shadow", 120),
    ])
  if on {
    s.bg(rgba_c(255, 255, 255, 0.3)).shadows([
      @style.Shadow::new(x=0.0, y=1.0 * sc, blur=0.0, color=rgba_c(255, 255, 255, 0.7), inset=true),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(255, 255, 255, 0.35)),
    ])
  } else if hover {
    s.bg(rgba_c(255, 255, 255, 0.18))
  } else {
    s.bg(rgba_c(255, 255, 255, 0.0))
  }
}

///|
fn cn_style(sc : Double) -> Style {
  Style::new()
    .width(48.0 * sc)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .opacity(0.9)
    .pointer_events(false)
}

///|
fn ct_style(_sc : Double) -> Style {
  Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).pointer_events(false)
}

///|
fn cp_style(sc : Double) -> Style {
  Style::new().width(200.0 * sc).opacity(0.9).pointer_events(false)
}

///|
fn cl_style(sc : Double) -> Style {
  Style::new().width(44.0 * sc).flex_row().justify(@style.Justify::Center).align(@style.Align::Center)
}

///|
fn cd_style(sc : Double) -> Style {
  Style::new().width(60.0 * sc).flex_row().justify(@style.Justify::End).align(@style.Align::Center).pointer_events(false)
}

///|
fn cm_style(sc : Double, hover : Bool) -> Style {
  Style::new()
    .width(44.0 * sc)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .opacity(if hover { 1.0 } else { 0.0 })
    .transition([@style.Transition::new("opacity", 120)])
    .pointer_events(false)
}

///|
fn eq_style(sc : Double) -> Style {
  Style::new().flex_row().align(@style.Align::End).gap(2.0 * sc).height(16.0 * sc).width(18.0 * sc).pointer_events(false)
}

///|
fn eq_bar_style(sc : Double, h_px : Double) -> Style {
  Style::new()
    .width(3.0 * sc)
    .height(h_px * sc)
    .shrink(0.0)
    .radius(1.5 * sc)
    .bg(@demos.style_rgb(0xb9ff8f))
    .pointer_events(false)
}

///|
fn like_style(sc : Double, yes : Bool) -> Style {
  let base = Style::new()
    .width(22.0 * sc)
    .height(22.0 * sc)
    .radius(11.0 * sc)
    .border_box()
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::Center)
    .shrink(0.0)
    .border(@style.Border::new(1.5 * sc, rgba_c(255, 255, 255, 0.75)).radius(11.0 * sc))
    .active(Style::new().scale(0.96))
    .transition([@style.Transition::new("transform", 120)])
  if yes {
    base
      .bg_paint(lin2(180.0, 0x8af06a, 0x2fae1c))
      .border(@style.Border::new(1.5 * sc, rgba_c(255, 255, 255, 0.9)).radius(11.0 * sc))
      .shadows([
        @style.Shadow::new(x=0.0, y=1.0 * sc, blur=4.0 * sc, color=rgba_c(20, 100, 10, 0.4)),
      ])
  } else {
    base
  }
}

///|
fn pop_animation(likes : Int, duration : Int) -> @style.Animation {
  let f = fn(s : Double) -> Style {
    Style::new().transform(
      @style.Transform::from_funcs([@style.TransformFunc::Scale(s, s)]),
    )
  }
  @style.Animation::new(
    @style.Keyframes::new("pop-" + likes.to_string(), [
      (0.0, f(0.6)),
      (0.6, f(1.15)),
      (1.0, f(1.0)),
    ]),
    duration,
    easing=cubic_btn(),
    fill_mode=@style.FillMode::None,
  )
}

// ---- player bar ------------------------------------------------------------

///|
fn now_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(18.0 * sc)
    .top(20.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0 * sc)
}

///|
fn mini_style(sc : Double) -> Style {
  Style::new()
    .width(64.0 * sc)
    .height(64.0 * sc)
    .radius(10.0 * sc)
    .shrink(0.0)
    .shadows([
      @style.Shadow::new(x=0.0, y=6.0 * sc, blur=14.0 * sc, color=rgba_c(0, 40, 110, 0.35)),
      @style.Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0 * sc, color=rgba_c(0, 0, 0, 0.1)),
    ])
}

///|
fn ctrl_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(384.0 * sc)
    .top(12.0 * sc)
    .width(400.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .gap(22.0 * sc)
}

///|
fn tog_style(sc : Double, lit : Bool) -> Style {
  Style::new()
    .relative()
    .width(40.0 * sc)
    .height(40.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .opacity(if lit { 1.0 } else { 0.75 })
    .active(Style::new().scale(0.96))
    .transition([
      @style.Transition::new("opacity", 140, easing=cubic_btn()),
      @style.Transition::new("transform", 140, easing=cubic_btn()),
    ])
}

///|
fn time_style(sc : Double, left : Double, right_align : Bool) -> Style {
  let s = Style::new()
    .absolute()
    .top(70.0 * sc)
    .width(44.0 * sc)
    .font_size(12.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .pointer_events(false)
  if right_align {
    s.left(left).justify(@style.Justify::End)
  } else {
    s.left(left).justify(@style.Justify::Start)
  }
}

///|
fn bar_style(sc : Double, left : Double, top : Double, w : Double) -> Style {
  Style::new()
    .absolute()
    .left(left * sc)
    .top(top * sc)
    .width(w * sc)
    .height(24.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
}

///|
fn track_style(sc : Double, w : Double) -> Style {
  Style::new()
    .relative()
    .width(w * sc)
    .height(6.0 * sc)
    .radius(3.0 * sc)
    .bg(rgba_c(255, 255, 255, 0.32))
    .shadows([
      @style.Shadow::new(x=0.0, y=1.0 * sc, blur=2.0 * sc, color=rgba_c(0, 40, 100, 0.3), inset=true),
    ])
    .pointer_events(false)
}

///|
fn fill_style(sc : Double, w_px : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(w_px)
    .height(6.0 * sc)
    .radius(3.0 * sc)
    .bg_paint(lin2(180.0, 0xc6ff9e, 0x45c42a))
    .pointer_events(false)
}

///|
fn knob_style(sc : Double, left_px : Double, scale : Double) -> Style {
  Style::new()
    .absolute()
    .left(left_px)
    .top(-5.0 * sc)
    .width(16.0 * sc)
    .height(16.0 * sc)
    .radius(8.0 * sc)
    .bg_paint(lin2(180.0, 0xffffff, 0xdbeaf7))
    .shadows([
      @style.Shadow::new(x=0.0, y=1.0 * sc, blur=4.0 * sc, color=rgba_c(0, 40, 100, 0.4)),
    ])
    .scale(scale)
    .transition([@style.Transition::new("transform", 140)])
    .pointer_events(false)
}

///|
fn right_style(sc : Double) -> Style {
  Style::new()
    .absolute()
    .left(920.0 * sc)
    .top(32.0 * sc)
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0 * sc)
}
