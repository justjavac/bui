// Typed Style translations of tasks.rs `const CSS` and its keyframes.

using @style {type Style, type Color, type Edge, type Dim}

fn sc(h : Int) -> Color {
  @demos.style_rgb(h)
}

fn ease_calm() -> @style.Easing {
  @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
}

fn ease_lerp(a : Double, b : Double, e : Double) -> Double {
  a + (b - a) * e
}

fn tr_all(ms : Int) -> Array[@style.Transition] {
  [@style.Transition::new("all", ms, easing=@style.Easing::Ease)]
}

fn tr_calm(ms : Int) -> Array[@style.Transition] {
  [@style.Transition::new("all", ms, easing=ease_calm())]
}

fn tr_props(props : Array[String], ms : Int, ease : @style.Easing) -> Array[@style.Transition] {
  let out : Array[@style.Transition] = []
  for p in props {
    out.push(@style.Transition::new(p, ms, easing=ease))
  }
  out
}

fn ty_tf(y : Double) -> @style.Transform {
  @style.Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(y))])
}

fn sx_tf(x : Double) -> @style.Transform {
  @style.Transform::from_funcs([@style.TransformFunc::ScaleX(x)])
}

fn ts_tf(y : Double, s : Double) -> @style.Transform {
  @style.Transform::from_funcs([
    @style.TransformFunc::TranslateY(Dim::px(y)),
    @style.TransformFunc::Scale(s, s),
  ])
}

fn anim_cal(
  kf : @style.Keyframes,
  ms : Int,
  delay_ms : Int,
  fill : @style.FillMode
) -> @style.Animation {
  @style.Animation::new(
    kf,
    ms,
    easing=@style.Easing::Linear,
    delay_ms=delay_ms,
    iterations=1.0,
    fill_mode=fill,
  )
}

fn kf_eased_ty(m : Model, name : String, dy : Double, op0 : Double, op1 : Double) -> @style.Keyframes {
  let frames : Array[(Double, Style)] = []
  for i = 0; i <= 16; i = i + 1 {
    let u = i.to_double() / 16.0
    let e = ease_calm().sample(u)
    let op = ease_lerp(op0, op1, e)
    let y = m.u(dy * (1.0 - e))
    frames.push((u, Style::new().opacity(op).transform(ty_tf(y))))
  }
  @style.Keyframes::new(name, frames)
}

fn rise_cal(
  m : Model,
  name : String,
  dy : Double,
  ms : Int,
  delay_ms : Int
) -> @style.Animation {
  anim_cal(kf_eased_ty(m, name, dy, 0.0, 1.0), ms, delay_ms, @style.FillMode::Backwards)
}

fn st_animation(m : Model, key : String, delay_ms : Int) -> @style.Animation {
  rise_cal(m, key, 8.0, 380, delay_ms)
}

fn sheet_shadows(m : Model) -> Array[@style.Shadow] {
  [
    @style.Shadow::new(
      x=0.0,
      y=0.0,
      blur=0.0,
      spread=m.u(1.0),
      color=Color::rgba(0, 0, 0, 0.4),
    ),
    @style.Shadow::new(
      x=0.0,
      y=m.u(14.0),
      blur=m.u(30.0),
      spread=0.0,
      color=Color::rgba(0, 0, 0, 0.4),
    ),
  ]
}

fn ring_box_shadow() -> Array[@style.Shadow] {
  [
    @style.Shadow::new(
      x=0.0,
      y=0.0,
      blur=0.0,
      spread=0.0,
      color=Color::rgba(0, 0, 0, 0.0),
    ),
    @style.Shadow::new(
      x=0.0,
      y=0.0,
      blur=0.0,
      spread=0.0,
      color=Color::rgba(0, 0, 0, 0.0),
    ),
  ]
}

fn body_style(m : Model) -> Style {
  Style::new()
    .block()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .margin(Edge::all(0.0))
    .bg(sc(0x0c0c0d))
    .color(sc(0xe9e9eb))
    .font_size(m.u(14.0))
    .overflow(@style.Overflow::Hidden)
}

fn ui_root_style(m : Model) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(m.u(fit_w(m)))
    .height(m.u(fit_h(m)))
    .overflow(@style.Overflow::Hidden)
}

fn top_style(m : Model) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(m.u(fit_w(m)))
    .height(m.u(60.0))
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(10.0))
    .padding(Edge::trbl(0.0, 0.0, 0.0, m.u(18.0)))
    .border_box()
}

fn tb_style(m : Model, off : Bool) -> Style {
  let base = Style::new()
    .width(m.u(40.0))
    .height(m.u(40.0))
    .radius(m.u(12.0))
    .bg(sc(0x1b1b1d))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .shrink(0.0)
    .font_size(m.u(14.0))
  if off {
    base
      .color(sc(0x4a4a4e))
      .transition(tr_props(["background-color", "color", "transform"], 140, ease_calm()))
      .hover(Style::new().bg(sc(0x1b1b1d)).color(sc(0x4a4a4e)))
  } else {
    base
      .color(sc(0xb4b4b8))
      .transition(tr_props(["background-color", "color", "transform"], 140, ease_calm()))
      .hover(Style::new().bg(sc(0x262629)).color(sc(0xffffff)))
      .active(Style::new().transform(@style.Transform::scale(0.96)))
  }
}

fn chev_style(m : Model, size : Double, bw : Double, deg : Double, mt : Double, col : Color) -> Style {
  Style::new()
    .width(m.u(size))
    .height(m.u(size))
    .margin(Edge::trbl(m.u(mt), 0.0, 0.0, 0.0))
    .border({
      width: Edge::trbl(0.0, 0.0, m.u(bw), m.u(bw)),
      color: col,
      radius: 0.0,
    })
    .transform(@style.Transform::rotate(deg))
    .shrink(0.0)
    .pointer_events(false)
}

fn gname_chev_style(m : Model, shut : Bool) -> Style {
  let deg = if shut { -135.0 } else { -45.0 }
  let mt = if shut { 0.0 } else { -4.0 }
  chev_style(m, 6.0, 1.8, deg, mt, sc(0x8e8e93))
    .transition(tr_props(["transform", "margin"], 240, ease_calm()))
}

fn caret_style(m : Model, hex : Int, name : String) -> Style {
  Style::new()
    .width(m.u(1.5))
    .height(m.u(16.0))
    .margin(Edge::trbl(0.0, 0.0, 0.0, m.u(1.0)))
    .bg(sc(hex))
    .shrink(0.0)
    .pointer_events(false)
    .animation(
      @style.Animation::new(
        @style.Keyframes::new(name, [
          (0.0, Style::new().opacity(1.0)),
          (0.499, Style::new().opacity(1.0)),
          (0.5, Style::new().opacity(0.0)),
          (1.0, Style::new().opacity(0.0)),
        ]),
        1060,
        easing=@style.Easing::Linear,
        iterations=-1.0,
        fill_mode=@style.FillMode::None,
      ),
    )
}

fn search_style(m : Model, on : Bool) -> Style {
  let base = Style::new()
    .width(m.u(360.0))
    .height(m.u(40.0))
    .margin(Edge::trbl(0.0, 0.0, 0.0, m.u(70.0)))
    .padding(Edge::trbl(0.0, m.u(8.0), 0.0, m.u(16.0)))
    .border_box()
    .radius(m.u(20.0))
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(10.0))
    .color(sc(0x7d7d82))
    .font_size(m.u(14.0))
    .shrink(0.0)
    .transition(tr_props(["box-shadow", "background-color"], 160, @style.Easing::Ease))
  if on {
    base
      .bg(sc(0x222225))
      .shadows([
        @style.Shadow::new(
          x=0.0,
          y=0.0,
          blur=0.0,
          spread=m.u(1.5),
          color=sc(0x5b5bd6),
        ),
        @style.Shadow::new(
          x=0.0,
          y=0.0,
          blur=0.0,
          spread=m.u(5.0),
          color=Color::rgba(91, 91, 214, 0.22),
        ),
      ])
  } else {
    base
      .bg(sc(0x1b1b1d))
      .shadows([
        @style.Shadow::new(
          x=0.0,
          y=0.0,
          blur=0.0,
          spread=m.u(1.0),
          color=Color::rgba(255, 255, 255, 0.04),
        ),
        @style.Shadow::new(
          x=0.0,
          y=0.0,
          blur=0.0,
          spread=0.0,
          color=Color::rgba(0, 0, 0, 0.0),
        ),
      ])
      .hover(Style::new().bg(sc(0x202023)))
  }
}

fn kbd_style(m : Model) -> Style {
  Style::new()
    .height(m.u(24.0))
    .padding(Edge::trbl(0.0, m.u(8.0), 0.0, m.u(8.0)))
    .radius(m.u(8.0))
    .bg(sc(0x2a2a2d))
    .color(sc(0x9a9a9f))
    .font_size(m.u(12.0))
    .font_weight(600.0)
    .flex_row()
    .align(@style.Align::Center)
    .shrink(0.0)
    .pointer_events(false)
}

fn side_style(m : Model) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(m.u(60.0))
    .width(m.u(SIDEBAR))
    .height(m.u(fit_h(m) - 60.0))
    .padding(Edge::trbl(m.u(6.0), m.u(12.0), m.u(6.0), m.u(12.0)))
    .border_box()
    .transform(@style.Transform::translate(m.u(if m.sidebar { 0.0 } else { -220.0 }), 0.0))
    .opacity(if m.sidebar { 1.0 } else { 0.0 })
    .pointer_events(m.sidebar)
    .transition(tr_props(["transform", "opacity"], 320, ease_calm()))
}

fn pill_style(m : Model) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width_dim(Dim::pct(100.0))
    .height(m.u(40.0))
    .radius(m.u(12.0))
    .bg(sc(0x232326))
    .transform(@style.Transform::translate(0.0, m.u(m.nav.to_double() * 40.0)))
    .transition([
      @style.Transition::new(
        "transform",
        300,
        easing=@style.Easing::CubicBezier(0.3, 1.25, 0.5, 1.0),
      ),
    ])
    .pointer_events(false)
}

fn side_item_style(m : Model, on : Bool, delay_ms : Int, key : String, pointer_on : Bool) -> Style {
  let base = Style::new()
    .relative()
    .height(m.u(40.0))
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(12.0))
    .padding(Edge::trbl(0.0, m.u(12.0), 0.0, m.u(12.0)))
    .font_size(m.u(14.5))
    .radius(m.u(12.0))
    .pointer_events(pointer_on)
    .transition(tr_props(["color"], 160, @style.Easing::Ease))
    .animation(rise_cal(m, key, 8.0, 420, delay_ms))
  let col = if on { sc(0xffffff) } else { sc(0xa3a3a8) }
  let b = if on { base.font_weight(600.0).color(col) } else { base.font_weight(400.0).color(col) }
  b.hover(Style::new().color(if on { sc(0xffffff) } else { sc(0xe9e9eb) }))
}

fn side_sec_style(m : Model, delay_ms : Int, title : String) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(6.0))
    .margin(Edge::trbl(m.u(18.0), m.u(12.0), m.u(6.0), m.u(12.0)))
    .font_size(m.u(12.0))
    .color(sc(0x6c6c71))
    .font_weight(600.0)
    .pointer_events(false)
    .animation(rise_cal(m, "rise-sec-" + title, 8.0, 420, delay_ms))
}

fn sheet_style(m : Model, left : Double, width : Double) -> Style {
  Style::new()
    .absolute()
    .left(m.u(left))
    .top(m.u(64.0))
    .width(m.u(width))
    .height(m.u(fit_h(m) - 40.0))
    .radius(m.u(24.0))
    .bg(sc(0xfafaf8))
    .color(sc(0x1d1d1f))
    .overflow(@style.Overflow::Hidden)
    .border_box()
    .shadows(sheet_shadows(m))
    .transition(tr_props(["width"], 320, ease_calm()))
    .animation(
      anim_cal(
        kf_eased_ty(m, "sheetin", 18.0, 0.0, 1.0),
        520,
        0,
        @style.FillMode::Backwards,
      ),
    )
}

fn head_style(m : Model) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .padding(Edge::trbl(m.u(26.0), m.u(26.0), m.u(10.0), m.u(28.0)))
    .gap(m.u(8.0))
}

fn h1_style(m : Model) -> Style {
  let frames : Array[(Double, Style)] = []
  for i = 0; i <= 16; i = i + 1 {
    let u = i.to_double() / 16.0
    let e = ease_calm().sample(u)
    frames.push(
      (
        u,
        Style::new()
          .opacity(e)
          .transform(ty_tf(m.u(6.0 * (1.0 - e))))
          .blur(m.u(4.0 * (1.0 - e))),
      ),
    )
  }
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
    .margin(Edge::all(0.0))
    .font_size(m.u(36.0))
    .font_weight(800.0)
    .letter_spacing(m.u(-1.2))
    .line_height(1.2)
    .color(sc(0x1d1d1f))
    .white_space(@style.WhiteSpace::NoWrap)
    .pointer_events(false)
    .animation(
      anim_cal(
        @style.Keyframes::new("swap-" + m.navs.to_string(), frames),
        320,
        0,
        @style.FillMode::Backwards,
      ),
    )
}

fn chip_style(m : Model, square : Bool) -> Style {
  let base = Style::new()
    .height(m.u(32.0))
    .radius(m.u(16.0))
    .bg(sc(0xefefec))
    .color(sc(0x48484c))
    .font_size(m.u(13.0))
    .font_weight(600.0)
    .flex_row()
    .align(@style.Align::Center)
    .shrink(0.0)
    .transition(tr_props(["background-color", "transform"], 140, @style.Easing::Ease))
    .hover(Style::new().bg(sc(0xe6e6e2)))
    .active(Style::new().transform(@style.Transform::scale(0.96)))
  if square {
    base.width(m.u(32.0)).padding(Edge::all(0.0)).justify(@style.Justify::Center)
  } else {
    base
      .padding(Edge::trbl(0.0, m.u(12.0), 0.0, m.u(12.0)))
      .gap(m.u(6.0))
  }
}

fn seg_style(m : Model) -> Style {
  Style::new()
    .relative()
    .flex_row()
    .height(m.u(32.0))
    .radius(m.u(16.0))
    .bg(sc(0xefefec))
    .padding(Edge::all(m.u(3.0)))
    .border_box()
    .shrink(0.0)
}

fn seg_opt_style(m : Model, on : Bool) -> Style {
  Style::new()
    .relative()
    .width(m.u(34.0))
    .height(m.u(26.0))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .color(if on { sc(0xffffff) } else { sc(0x8e8e93) })
    .shrink(0.0)
    .transition([@style.Transition::new("color", 200)])
}

fn list_style(m : Model, board : Bool) -> Style {
  if board {
    Style::new()
      .flex_row()
      .gap(m.u(12.0))
      .padding(Edge::trbl(0.0, m.u(26.0), 0.0, m.u(28.0)))
  } else {
    Style::new()
      .block()
      .padding(Edge::trbl(0.0, m.u(18.0), 0.0, m.u(28.0)))
  }
}

fn group_style(m : Model, g : Int, first : Bool, n : Int, board : Bool) -> Style {
  let btop = if board || first { 0.0 } else { m.u(1.0) }
  let base = Style::new()
    .border({
      width: Edge::trbl(btop, 0.0, 0.0, 0.0),
      color: sc(0xececea),
      radius: 0.0,
    })
    .border_box()
    .animation(
      rise_cal(m, "rise-g-" + g.to_string() + "-" + m.navs.to_string(), 8.0, 480, 180 + n * 70),
    )
  if board {
    base
      .grow(1.0)
      .shrink(1.0)
      .basis(Dim::px(0.0))
      .min_width(0.0)
      .flex_col()
      .bg(sc(0xf2f2ef))
      .radius(m.u(20.0))
      .padding(Edge::trbl(m.u(12.0), m.u(6.0), m.u(6.0), m.u(6.0)))
  } else {
    base
      .flex_row()
      .padding(Edge::trbl(m.u(16.0), 0.0, m.u(10.0), 0.0))
  }
}

fn ghead_style(m : Model, board : Bool) -> Style {
  if board {
    Style::new()
      .padding(Edge::trbl(m.u(4.0), m.u(10.0), m.u(8.0), m.u(10.0)))
      .border_box()
      .pointer_events(true)
  } else {
    Style::new()
      .width(m.u(150.0))
      .shrink(0.0)
      .grow(0.0)
      .padding(Edge::trbl(m.u(6.0), 0.0, 0.0, 0.0))
      .pointer_events(true)
  }
}

fn gname_style(m : Model) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(8.0))
    .font_size(m.u(18.0))
    .font_weight(700.0)
    .letter_spacing(m.u(-0.3))
    .color(sc(0x1d1d1f))
    .pointer_events(false)
}

fn count_span_style(m : Model, g : Int, count : Int) -> Style {
  Style::new()
    .block()
    .font_size(m.u(12.5))
    .line_height(1.2)
    .color(sc(0x8e8e93))
    .pointer_events(false)
    .animation(
      rise_cal(m, "roll-g-" + g.to_string() + "-" + count.to_string(), 10.0, 360, 0),
    )
}

fn strike_style(m : Model, width_px : Double, done : Bool, id : Int) -> Style {
  let base = Style::new()
    .absolute()
    .left(m.u(-2.0))
    .top(m.u(11.0))
    .width(width_px + m.u(4.0))
    .height(m.u(1.5))
    .bg(sc(0xa1a1a6))
    .transform(sx_tf(0.0))
    .transform_origin(@style.Origin::px(0.0, 0.0))
    .pointer_events(false)
  if done {
    let frames : Array[(Double, Style)] = []
    for i = 0; i <= 12; i = i + 1 {
      let u = i.to_double() / 12.0
      frames.push((u, Style::new().transform(sx_tf(ease_calm().sample(u)))))
    }
    base.animation(
      anim_cal(
        @style.Keyframes::new("draw-" + id.to_string(), frames),
        240,
        140,
        @style.FillMode::Forwards,
      ),
    )
  } else {
    base
  }
}

fn rows_style(m : Model, shut : Bool) -> Style {
  Style::new()
    .block()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
    .overflow(@style.Overflow::Hidden)
    .max_height(if shut { 0.0 } else { m.u(900.0) })
    .pointer_events(!shut)
    .transition(tr_calm(340))
}

fn empty_style(m : Model, nav_empty_navs : Int?) -> Style {
  let base = Style::new()
    .font_size(m.u(13.5))
    .color(sc(0xa1a1a6))
    .padding(Edge::trbl(m.u(10.0), m.u(14.0), m.u(12.0), m.u(14.0)))
    .pointer_events(false)
  match nav_empty_navs {
    Some(nv) =>
      base.animation(rise_cal(m, "rise-empty-" + nv.to_string(), 8.0, 380, 0))
    None => base
  }
}

fn row_style(m : Model, sel : Bool, hovered : Bool, board : Bool, pointer_on : Bool) -> Style {
  let bg = if sel {
    sc(0xfafaf8)
  } else if hovered {
    if board { sc(0xebebe7) } else { sc(0xf3f3f0) }
  } else {
    Color::transparent()
  }
  Style::new()
    .flex_row()
    .gap(m.u(12.0))
    .padding(Edge::trbl(m.u(10.0), m.u(14.0), m.u(10.0), m.u(14.0)))
    .radius(m.u(16.0))
    .border({
      width: Edge::all(m.u(1.5)),
      color: if sel { sc(0x2b2b2e) } else { Color::transparent() },
      radius: m.u(16.0),
    })
    .bg(bg)
    .width_dim(Dim::pct(100.0))
    .max_height(m.u(130.0))
    .overflow(@style.Overflow::Hidden)
    .border_box()
    .pointer_events(pointer_on)
    .transition(tr_props(["border-color", "background-color"], 160, @style.Easing::Ease))
}

fn row_anim(m : Model, id : Int, born : Int, done : Bool, k_idx : Int) -> @style.Animation {
  if done {
    let frames : Array[(Double, Style)] = []
    for i = 0; i <= 16; i = i + 1 {
      let u = i.to_double() / 16.0
      let e = ease_calm().sample(u)
      frames.push(
        (
          u,
          Style::new()
            .opacity(1.0 - e)
            .transform(ty_tf(m.u(-6.0 * e)))
            .max_height(m.u(130.0 * (1.0 - e)))
            .padding(Edge::trbl(m.u(10.0 * (1.0 - e)), m.u(14.0), m.u(10.0 * (1.0 - e)), m.u(14.0))),
        ),
      )
    }
    anim_cal(
      @style.Keyframes::new("leave-r-" + id.to_string() + "-" + born.to_string(), frames),
      300,
      650,
      @style.FillMode::Forwards,
    )
  } else {
    rise_cal(m, "rise-r-" + id.to_string() + "-" + born.to_string(), 8.0, 420, 260 + k_idx * 40)
  }
}

fn check_hit_style(m : Model, neg_margin : Bool, pointer_on : Bool) -> Style {
  Style::new()
    .width(m.u(40.0))
    .height(m.u(40.0))
    .margin(
      if neg_margin {
        Edge::all(m.u(-9.0))
      } else {
        Edge::all(0.0)
      },
    )
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .shrink(0.0)
    .pointer_events(pointer_on)
    .transition(tr_props(["transform"], 180, ease_calm()))
    .active(Style::new().transform(@style.Transform::scale(0.96)))
}

fn tag_style(m : Model, tag : Tag?, h28 : Bool) -> Style {
  let (bg, col) = match tag {
    Some(Tag::Health) => (sc(0xe2f4e5), sc(0x2b8a3e))
    Some(Tag::Work) => (sc(0xe5eefc), sc(0x3466d1))
    Some(Tag::Ideas) => (sc(0xefe7fc), sc(0x7a4bd4))
    Some(Tag::Home) => (sc(0xfdf0de), sc(0xb46d12))
    None => (sc(0xf0f0ed), sc(0x5d5d62))
  }
  let base = Style::new()
    .height(m.u(if h28 { 28.0 } else { 22.0 }))
    .padding(Edge::trbl(0.0, m.u(9.0), 0.0, m.u(9.0)))
    .font_size(m.u(12.0))
    .font_weight(600.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(5.0))
    .bg(bg)
    .color(col)
    .shrink(0.0)
    .pointer_events(false)
  if h28 { base.radius(m.u(14.0)) } else { base.radius(m.u(11.0)) }
}

fn pane_style(m : Model) -> Style {
  Style::new()
    .absolute()
    .left(m.u(fit_w(m) - GAP - PANE))
    .top(m.u(64.0))
    .width(m.u(PANE))
    .height(m.u(fit_h(m) - 40.0))
    .radius(m.u(24.0))
    .bg(sc(0xfafaf8))
    .color(sc(0x1d1d1f))
    .overflow(@style.Overflow::Hidden)
    .border_box()
    .shadows(sheet_shadows(m))
    .transform(@style.Transform::translate(m.u(if m.open { 0.0 } else { 40.0 }), 0.0))
    .opacity(if m.open { 1.0 } else { 0.0 })
    .pointer_events(m.open)
    .transition(tr_props(["transform", "opacity"], 340, ease_calm()))
}

fn rb_style(m : Model, fs : Double, ls : Double, pointer_on : Bool) -> Style {
  Style::new()
    .width(m.u(32.0))
    .height(m.u(32.0))
    .radius(m.u(16.0))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .color(sc(0x8e8e93))
    .font_size(m.u(fs))
    .letter_spacing(m.u(ls))
    .shrink(0.0)
    .pointer_events(pointer_on)
    .transition(tr_props(["background-color", "color", "transform"], 140, @style.Easing::Ease))
    .hover(Style::new().bg(sc(0xefefec)).color(sc(0x1d1d1f)))
    .active(Style::new().transform(@style.Transform::scale(0.96)))
}

fn pchip_style(m : Model, kind : String) -> Style {
  let (bg, col) = match kind {
    "streak" => (sc(0xff4b36), sc(0xffffff))
    "when" => (sc(0xfde9e9), sc(0xd93036))
    _ => (sc(0xefefec), sc(0x48484c))
  }
  let base = Style::new()
    .height(m.u(28.0))
    .padding(Edge::trbl(0.0, m.u(11.0), 0.0, m.u(11.0)))
    .radius(m.u(14.0))
    .font_size(m.u(12.5))
    .font_weight(700.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(6.0))
    .bg(bg)
    .color(col)
    .shrink(0.0)
    .pointer_events(false)
  if kind == "streak" {
    base.shadow(
      @style.Shadow::new(
        x=0.0,
        y=m.u(3.0),
        blur=m.u(8.0),
        spread=0.0,
        color=Color::rgba(255, 75, 54, 0.3),
      ),
    )
  } else {
    base
  }
}

fn pop_anim(name : String) -> @style.Animation {
  let ease = @style.Easing::CubicBezier(0.3, 1.6, 0.5, 1.0)
  let frames : Array[(Double, Style)] = []
  for i = 0; i <= 24; i = i + 1 {
    let f = i.to_double() / 24.0
    let s = if f <= 0.4 {
      let e = ease.sample(f / 0.4)
      ease_lerp(1.0, 1.18, e)
    } else {
      let e = ease.sample((f - 0.4) / 0.6)
      ease_lerp(1.18, 1.0, e)
    }
    frames.push((f, Style::new().transform(@style.Transform::scale(s))))
  }
  @style.Animation::new(
    @style.Keyframes::new(name, frames),
    460,
    easing=@style.Easing::Linear,
    fill_mode=@style.FillMode::None,
  )
}

fn sub_row_style(m : Model, on : Bool, id : Int, born : Int, pointer_on : Bool) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(10.0))
    .height(m.u(34.0))
    .font_size(m.u(14.0))
    .color(if on { sc(0xa1a1a6) } else { sc(0x1d1d1f) })
    .pointer_events(pointer_on)
    .animation(
      rise_cal(m, "rise-sub-" + id.to_string() + "-" + born.to_string(), 8.0, 340, 0),
    )
}

fn note_style(m : Model, editing : Bool) -> Style {
  let base = Style::new()
    .margin(Edge::trbl(m.u(6.0), 0.0, 0.0, 0.0))
    .min_height(m.u(40.0))
    .radius(m.u(12.0))
    .padding(Edge::trbl(m.u(10.0), m.u(12.0), m.u(10.0), m.u(12.0)))
    .border_box()
    .flex_row()
    .align(@style.Align::Center)
    .overflow(@style.Overflow::Hidden)
    .font_size(m.u(14.0))
    .line_height(1.4)
    .pointer_events(m.open)
    .transition(tr_props(["background-color", "box-shadow"], 160, @style.Easing::Ease))
  if editing {
    base
      .bg(sc(0xffffff))
      .color(sc(0x1d1d1f))
      .shadows([
        @style.Shadow::new(
          x=0.0,
          y=0.0,
          blur=0.0,
          spread=m.u(1.5),
          color=sc(0x5b5bd6),
        ),
        @style.Shadow::new(
          x=0.0,
          y=0.0,
          blur=0.0,
          spread=m.u(5.0),
          color=Color::rgba(91, 91, 214, 0.16),
        ),
      ])
  } else {
    base
      .color(sc(0xa1a1a6))
      .shadows(ring_box_shadow())
      .hover(Style::new().bg(sc(0xf2f2ef)))
  }
}

fn toasts_style(m : Model) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .bottom(m.u(26.0))
    .width(m.u(fit_w(m)))
    .height(m.u(44.0))
    .flex_row()
    .justify(@style.Justify::Center)
    .pointer_events(false)
}

fn toast_style(m : Model) -> Style {
  let frames : Array[(Double, Style)] = []
  for i = 0; i <= 80; i = i + 1 {
    let f = i.to_double() / 80.0
    let (op, y, s) = if f <= 0.08 {
      let e = ease_calm().sample(f / 0.08)
      (ease_lerp(0.0, 1.0, e), ease_lerp(14.0, 0.0, e), ease_lerp(0.98, 1.0, e))
    } else if f <= 0.9 {
      (1.0, 0.0, 1.0)
    } else {
      let e = ease_calm().sample((f - 0.9) / 0.1)
      (ease_lerp(1.0, 0.0, e), ease_lerp(0.0, 6.0, e), 1.0)
    }
    frames.push((f, Style::new().opacity(op).transform(ts_tf(m.u(y), s))))
  }
  Style::new()
    .height(m.u(44.0))
    .radius(m.u(22.0))
    .bg(sc(0x1d1d1f))
    .color(sc(0xe9e9eb))
    .flex_row()
    .align(@style.Align::Center)
    .gap(m.u(14.0))
    .padding(Edge::trbl(0.0, m.u(6.0), 0.0, m.u(18.0)))
    .font_size(m.u(13.5))
    .pointer_events(true)
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=m.u(1.0),
        color=Color::rgba(255, 255, 255, 0.1),
      ),
      @style.Shadow::new(
        x=0.0,
        y=m.u(10.0),
        blur=m.u(22.0),
        spread=0.0,
        color=Color::rgba(0, 0, 0, 0.38),
      ),
    ])
    .animation(
      anim_cal(
        @style.Keyframes::new("toast-" + m.toasts.to_string(), frames),
        4000,
        0,
        @style.FillMode::Forwards,
      ),
    )
}
