// Typed @style.Style translations of bui_chat.css (98 brace blocks: 92 top-level
// rules / @keyframes blocks, 6 inner keyframe steps). No CSS strings anywhere.

using @style {type Style, type Color, type Edge, type Dim}

fn sc(hex : Int) -> Color {
  @demos.style_rgb(hex)
}

fn hex_col(h : String) -> Color {
  @style.Color::hex(h).unwrap_or(sc(0x4772b3))
}

fn accent_hex(m : Model) -> String {
  let tbl = accents()
  let i = m.settings.accent.clamp(min=0, max=tbl.length() - 1)
  tbl[i].1
}

fn accent_color(m : Model) -> Color {
  hex_col(accent_hex(m))
}

fn accent_soft(m : Model) -> Color {
  let c = accent_color(m)
  @style.Color::rgba(c.r, c.g, c.b, 0.25)
}

fn cubic_srv() -> @style.Easing {
  @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
}

fn tf_scale(v : Double) -> @style.Transform {
  @style.Transform::from_funcs([@style.TransformFunc::Scale(v, v)])
}

fn tf_ty(y : Double) -> @style.Transform {
  @style.Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(y))])
}

// 90. @keyframes pop { from { opacity:0; transform:scale(0.6) } to { ... scale(1) } }
fn pop_kf() -> @style.Keyframes {
  @style.Keyframes::new("pop", [
    (0.0, Style::new().opacity(0.0).transform(tf_scale(0.6))),
    (1.0, Style::new().opacity(1.0).transform(tf_scale(1.0))),
  ])
}

fn pop_anim(dur : Int) -> @style.Animation {
  @style.Animation::new(pop_kf(), dur, easing=cubic_srv())
}

fn pop_badge_anim() -> @style.Animation {
  pop_anim(260)
}

fn pop_picker_anim() -> @style.Animation {
  pop_anim(200)
}

// 91. @keyframes rise (flex overlay already centers horizontally; translateY only)
fn rise_kf(s : Double) -> @style.Keyframes {
  @style.Keyframes::new("rise", [
    (0.0, Style::new().opacity(0.0).transform(tf_ty(8.0 * s))),
    (1.0, Style::new().opacity(1.0).transform(tf_ty(0.0))),
  ])
}

fn rise_anim(s : Double) -> @style.Animation {
  @style.Animation::new(rise_kf(s), 220, easing=cubic_srv())
}

// 92. @keyframes bob { 0%,100% { translateY(0), opacity .5 } 50% { translateY(-3px), opacity 1 } }
fn bob_kf(s : Double) -> @style.Keyframes {
  @style.Keyframes::new("bob", [
    (0.0, Style::new().opacity(0.5).transform(tf_ty(0.0))),
    (0.5, Style::new().opacity(1.0).transform(tf_ty(-3.0 * s))),
    (1.0, Style::new().opacity(0.5).transform(tf_ty(0.0))),
  ])
}

fn bob_anim(s : Double, delay_ms : Int) -> @style.Animation {
  @style.Animation::new(
    bob_kf(s),
    900,
    easing=@style.Easing::EaseInOut,
    delay_ms=delay_ms,
    iterations=-1.0,
  )
}

// 1. body { color: #dcddde; ... }
fn body_color() -> Color {
  sc(0xdcddde)
}

fn root_style(m : Model) -> Style {
  Style::new()
    .relative()
    .width(m.win_w)
    .height(m.win_h)
    .overflow(@style.Overflow::Hidden)
    .bg(sc(0x303030))
    .color(body_color())
    .font_size(14.0 * m.settings.scale)
}

// 2. .shell
fn shell_style(m : Model) -> Style {
  Style::new()
    .flex_col()
    .width(m.win_w)
    .height(m.win_h)
    .bg(sc(0x303030))
}

// 3. .screen
fn screen_style(m : Model) -> Style {
  Style::new()
    .relative()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_height(0.0)
    .width(m.win_w)
    .bg(sc(0x161616))
}

// 4. .main ; 5. .main.col (overflow Hidden so hit boxes never extend outside)
fn main_style(w : Double, h : Double, col : Bool) -> Style {
  let base = Style::new()
    .width(w)
    .height(h)
    .bg(sc(0x303030))
    .overflow(@style.Overflow::Hidden)
    .border_box()
  if col {
    base.flex_col()
  } else {
    base.block()
  }
}

// 6. .scroll (Hidden overflow + slice window; runtime scroll map stays unused)
fn scroll_style(w : Double) -> Style {
  Style::new()
    .relative()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_height(0.0)
    .width(w)
    .overflow(@style.Overflow::Hidden)
}

// 7. .hdr
fn hdr_style(w : Double, h : Double, s : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0 * s)
    .width(w)
    .height(h)
    .padding(Edge::xy(8.0, 0.0))
    .bg(sc(0x3d3d3d))
    .border_box()
}

// 8. .hdr .hash
fn hdr_hash_style(s : Double) -> Style {
  Style::new()
    .color(sc(0x8e9297))
    .font_size(16.1 * s)
    .shrink(0.0)
    .line_height(1.2)
}

// 9. .hdr .name
fn hdr_name_style(s : Double) -> Style {
  Style::new()
    .font_weight(700.0)
    .color(sc(0xf0f0f0))
    .font_size(14.0 * s)
    .shrink(0.0)
    .line_height(1.2)
    .white_space(@style.WhiteSpace::NoWrap)
}

// 10. .hdr .topic
fn hdr_topic_style(s : Double) -> Style {
  Style::new()
    .color(sc(0xa0a0a0))
    .font_size(12.88 * s)
    .overflow(@style.Overflow::Hidden)
    .white_space(@style.WhiteSpace::NoWrap)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
    .padding(Edge::trbl(0.0, 0.0, 0.0, 8.0 * s))
    .margin(Edge::trbl(0.0, 0.0, 0.0, 4.0 * s))
    .border({
      width: Edge::trbl(0.0, 0.0, 0.0, 1.0),
      color: sc(0x555555),
      radius: 0.0,
    })
    .line_height(1.2)
}

// 11. .grow
fn grow_style() -> Style {
  Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).min_width(0.0)
}

// 12. .rail
fn rail_style(w : Double, h : Double, s : Double) -> Style {
  Style::new()
    .width(w)
    .height(h)
    .bg(sc(0x1f1f1f))
    .flex_col()
    .align(@style.Align::Center)
    .gap(8.0 * s)
    .padding(Edge::trbl(8.0 * s, 0.0, 0.0, 0.0))
    .border_box()
    .overflow(@style.Overflow::Hidden)
}

// 13-16. .srv, .srv:hover, .srv:active, .srv.on
fn srv_style(s : Double, on : Bool) -> Style {
  Style::new()
    .relative()
    .width(44.0 * s)
    .height(44.0 * s)
    .radius(if on { 14.0 * s } else { 22.0 * s })
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_weight(800.0)
    .font_size(16.1 * s)
    .color(sc(0xffffff))
    .shrink(0.0)
    .border_box()
    .transition([
      @style.Transition::new("border-radius", 180, easing=cubic_srv()),
      @style.Transition::new("background-color", 180, easing=cubic_srv()),
      @style.Transition::new("transform", 180, easing=cubic_srv()),
    ])
    .hover(Style::new().radius(14.0 * s))
    .active(Style::new().transform(tf_scale(0.96)))
}

fn srv_bg_hex(color_hex : String, on : Bool) -> String {
  if on {
    color_hex
  } else {
    "#36393f"
  }
}

// 17. .pip ; 18. .srv.on .pip
fn pip_style(s : Double, on : Bool) -> Style {
  Style::new()
    .absolute()
    .left(-9.0 * s)
    .top(if on { 6.0 * s } else { 18.0 * s })
    .width(4.0 * s)
    .height(if on { 32.0 * s } else { 8.0 * s })
    .corner_radius(0.0, 4.0 * s, 4.0 * s, 0.0)
    .bg(sc(0xffffff))
    .pointer_events(false)
}

// 19. .badge (pop keyframes defined in pop_badge_anim)
fn badge_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .right(-4.0 * s)
    .bottom(-4.0 * s)
    .min_width(16.0 * s)
    .height(16.0 * s)
    .padding(Edge::xy(4.0 * s, 0.0))
    .radius(8.0 * s)
    .bg(sc(0xf04747))
    .color(sc(0xffffff))
    .font_size(11.0 * s)
    .font_weight(700.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=3.0 * s,
        color=sc(0x1f1f1f),
        inset=false,
      ),
    )
    .border_box()
    .pointer_events(false)
}

// 20. .srvname
fn srvname_style(s : Double) -> Style {
  Style::new()
    .padding(Edge::trbl(12.0 * s, 12.0 * s, 8.0 * s, 12.0 * s))
    .font_weight(700.0)
    .font_size(14.0 * s)
    .color(sc(0xf0f0f0))
    .border({
      width: Edge::trbl(0.0, 0.0, 1.0, 0.0),
      color: sc(0x262626),
      radius: 0.0,
    })
    .border_box()
}

// 21. .cat summary (fallback styled row helper; also drawn via WIDGET_PANEL_HEADER)
fn cat_summary_style(s : Double) -> Style {
  Style::new()
    .font_size(11.2 * s)
    .uppercase()
    .letter_spacing(0.5 * s)
    .color(sc(0x8e9297))
}

// 22-25. .chan, .chan:hover, .chan.on, .chan.unread
fn chan_style(s : Double, on : Bool, unread : Bool) -> Style {
  let fg = if on || unread { sc(0xffffff) } else { sc(0x8e9297) }
  let base = Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0 * s)
    .height(30.0 * s)
    .padding(Edge::xy(8.0 * s, 0.0))
    .margin(Edge::xy(6.0 * s, 1.0 * s))
    .radius(4.0 * s)
    .color(fg)
    .font_size(14.0 * s)
    .font_weight(if unread && !on { 600.0 } else { 400.0 })
    .line_height(1.2)
    .border_box()
    .transition([
      @style.Transition::new("background-color", 120),
      @style.Transition::new("color", 120),
    ])
  if on {
    base.bg(sc(0x45484d)).color(sc(0xffffff))
  } else {
    base
      .bg(@style.Color::transparent())
      .hover(Style::new().bg(sc(0x3a3a3a)).color(sc(0xdcddde)))
  }
}

// 26. .chan .ic
fn chan_ic_style(s : Double) -> Style {
  Style::new()
    .width(16.0 * s)
    .shrink(0.0)
    .text_align(@style.TextAlign::Center)
    .line_height(1.2)
}

// 27. .chan .men
fn chan_men_style(s : Double) -> Style {
  Style::new()
    .margin({ ..Edge::zero(), left: Dim::auto_() })
    .min_width(16.0 * s)
    .height(16.0 * s)
    .padding(Edge::xy(4.0 * s, 0.0))
    .radius(8.0 * s)
    .bg(sc(0xf04747))
    .color(sc(0xffffff))
    .font_size(11.0 * s)
    .font_weight(700.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .shrink(0.0)
    .border_box()
}

// 28. .voiceppl
fn voiceppl_style(s : Double) -> Style {
  Style::new().padding(Edge::trbl(0.0, 0.0, 4.0 * s, 34.0 * s))
}

// 29. .voiceppl div
fn voiceppl_row_style(s : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0 * s)
    .height(22.0 * s)
    .color(sc(0xa0a0a0))
    .font_size(12.88 * s)
    .line_height(1.2)
}

// 30. .me
fn me_style(w : Double, h : Double, s : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0 * s)
    .width(w)
    .height(h)
    .shrink(0.0)
    .padding(Edge::xy(8.0 * s, 0.0))
    .bg(sc(0x262626))
    .border_box()
}

// 31. .me .who ; 32. .me .who b ; 33. .me .who small
fn me_who_style() -> Style {
  Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).min_width(0.0)
}

fn me_who_name_style(hex : String, s : Double) -> Style {
  Style::new()
    .color(hex_col(hex))
    .font_weight(700.0)
    .font_size(13.0 * s)
    .overflow(@style.Overflow::Hidden)
    .white_space(@style.WhiteSpace::NoWrap)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .line_height(1.2)
}

fn me_who_small_style(s : Double) -> Style {
  Style::new()
    .color(sc(0xa0a0a0))
    .font_size(11.0 * s)
    .line_height(1.2)
}

// 34. .av ; 35. .av.s ; 36. .dot
fn av_style(hex : String, s : Double, small : Bool) -> Style {
  let d = if small { 28.0 * s } else { 36.0 * s }
  Style::new()
    .relative()
    .width(d)
    .height(d)
    .radius(d / 2.0)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_weight(700.0)
    .font_size(if small { 11.9 * s } else { 14.0 * s })
    .color(sc(0xffffff))
    .bg(hex_col(hex))
    .line_height(1.0)
    .border_box()
}

fn av_voice_row_style(hex : String, s : Double) -> Style {
  av_style(hex, s, true)
    .width(18.0 * s)
    .height(18.0 * s)
    .font_size(10.0 * s)
}

fn dot_style_ring(s : Double, hex : String, ring_hex : String) -> Style {
  Style::new()
    .absolute()
    .right(-2.0 * s)
    .bottom(-2.0 * s)
    .width(10.0 * s)
    .height(10.0 * s)
    .radius(5.0 * s)
    .bg(hex_col(hex))
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=3.0 * s,
        color=hex_col(ring_hex),
        inset=false,
      ),
    )
    .pointer_events(false)
}

// 37. .lines
fn lines_style(w : Double, s : Double) -> Style {
  Style::new()
    .width(w)
    .padding(Edge::trbl(12.0 * s, 0.0, 8.0 * s, 0.0))
    .shrink(0.0)
    .border_box()
}

// 38. .day ; 39. .day::before, .day::after
fn day_style(s : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0 * s)
    .margin(Edge::trbl(6.0 * s, 16.0 * s, 10.0 * s, 16.0 * s))
    .color(sc(0x8e9297))
    .font_size(11.2 * s)
    .font_weight(600.0)
    .line_height(1.2)
}

fn day_line_style(_s : Double) -> Style {
  Style::new()
    .grow(1.0)
    .height(1.0)
    .shrink(1.0)
    .bg(sc(0x3f4147))
}

// 40. .grp ; 41. .grp.compact
fn grp_style(s : Double, compact : Bool) -> Style {
  Style::new()
    .flex_row()
    .gap(12.0 * s)
    .padding(Edge::trbl(4.0 * s, 16.0 * s, 2.0 * s, 16.0 * s))
    .margin(Edge::trbl(if compact { 2.0 * s } else { 10.0 * s }, 0.0, 0.0, 0.0))
    .border_box()
}

// 42. .ln ; 43. .compact .ln, .ln.compact ; 44. .ln:hover
fn ln_style(s : Double, compact : Bool, in_group : Bool, w : Double) -> Style {
  let pl = ln_pl_for(s, compact, in_group)
  Style::new()
    .relative()
    .width(w)
    .padding(Edge::trbl(2.0 * s, 16.0 * s, 2.0 * s, pl))
    .bg(@style.Color::transparent())
    .transition([@style.Transition::new("background-color", 100)])
    .hover(Style::new().bg(sc(0x2a2a2a)))
    .border_box()
}

// 45. .ln .acts ; 46. .ln:hover .acts (visibility driven by Model hover_line;
// discrete opacity 0/1 avoids mid-opacity layers over canvas buttons)
fn acts_style(s : Double, visible : Bool) -> Style {
  Style::new()
    .absolute()
    .right(16.0 * s)
    .top(-12.0 * s)
    .width(142.0 * s)
    .height(28.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .gap(2.0 * s)
    .padding(Edge::all(2.0 * s))
    .radius(4.0 * s)
    .bg(sc(0x3a3a3a))
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=2.0,
        blur=8.0 * s,
        spread=0.0,
        color=@style.Color::rgba(0, 0, 0, 0.35),
        inset=false,
      ),
    )
    .opacity(if visible { 1.0 } else { 0.0 })
    .z_index(5)
    .border_box()
}

// 47-48. .act / .act:hover -> WidgetDraw WIDGET_BUTTON (WD_FLAT in .acts, native in picker)

// 49. .author
fn author_style(hex : String, s : Double) -> Style {
  Style::new()
    .font_weight(600.0)
    .margin(Edge::trbl(0.0, 6.0 * s, 0.0, 0.0))
    .color(hex_col(hex))
    .font_size(14.0 * s)
    .line_height(1.2)
    .white_space(@style.WhiteSpace::NoWrap)
}

// 50. .ts
fn ts_style(s : Double) -> Style {
  Style::new()
    .color(sc(0x72767d))
    .font_size(11.2 * s)
    .line_height(1.2)
    .shrink(0.0)
}

// 51. .txt
fn txt_style(s : Double) -> Style {
  Style::new()
    .color(sc(0xdcddde))
    .font_size(14.0 * s)
    .line_height(1.45)
}

// 52. .txt .ment
fn ment_style(s : Double) -> Style {
  Style::new()
    .bg(@style.Color::rgba(250, 166, 26, 0.18))
    .color(sc(0xfaa61a))
    .padding(Edge::xy(2.0 * s, 0.0))
    .radius(3.0 * s)
    .font_size(14.0 * s)
    .line_height(1.3)
    .border_box()
}

// 53. .mine .txt { } — empty rule in upstream, base txt_style applies

// 54. .quote ; 55. .quote::before (explicit L-bracket divs)
fn quote_style(s : Double) -> Style {
  Style::new()
    .flex_row()
    .gap(6.0 * s)
    .align(@style.Align::Center)
    .color(sc(0xb9bbbe))
    .font_size(11.9 * s)
    .margin(Edge::trbl(0.0, 0.0, 2.0 * s, 0.0))
    .line_height(1.2)
}

fn quote_bracket_style(s : Double) -> Style {
  Style::new()
    .width(20.0 * s)
    .height(9.0 * s)
    .margin(Edge::trbl(5.0 * s, 0.0, 0.0, 0.0))
    .shrink(0.0)
    .border({
      width: Edge::trbl(2.0 * s, 0.0, 0.0, 2.0 * s),
      color: sc(0x4f545c),
      radius: 0.0,
    })
    .corner_radius(6.0 * s, 0.0, 0.0, 0.0)
    .border_box()
}

// 56. .reacts
fn reacts_style(s : Double) -> Style {
  Style::new()
    .flex_row()
    .wrap()
    .gap(4.0 * s)
    .margin(Edge::trbl(4.0 * s, 0.0, 2.0 * s, 0.0))
}

// 57-59. .re, .re:active, .re.mine
fn re_style(m : Model, s : Double, mine : Bool) -> Style {
  let mine_bg = accent_soft(m)
  let mine_border = accent_color(m)
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .gap(4.0 * s)
    .padding(Edge::xy(6.0 * s, 0.0))
    .height(22.0 * s)
    .radius(6.0 * s)
    .bg(if mine { mine_bg } else { sc(0x2f3136) })
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=if mine { mine_border } else { sc(0x3f4147) },
        inset=true,
      ),
    )
    .font_size(11.9 * s)
    .color(body_color())
    .transition([
      @style.Transition::new("background-color", 120),
      @style.Transition::new("box-shadow", 120),
      @style.Transition::new("transform", 120),
    ])
    .active(Style::new().transform(tf_scale(0.96)))
    .border_box()
}

// 60. .picker ; 61. .picker .act (items drawn with WidgetDraw)
fn picker_style(s : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(2.0 * s)
    .padding(Edge::all(4.0 * s))
    .radius(6.0 * s)
    .bg(sc(0x3a3a3a))
    .margin(Edge::trbl(4.0 * s, 0.0, 4.0 * s, 0.0))
    .shrink(0.0)
    .border_box()
    .animation(pop_picker_anim())
}

// 62. .threadlink
fn threadlink_style(m : Model, s : Double) -> Style {
  Style::new()
    .color(accent_color(m))
    .font_size(11.9 * s)
    .font_weight(600.0)
    .margin(Edge::trbl(2.0 * s, 0.0, 0.0, 0.0))
    .line_height(1.2)
    .width(112.0 * s)
    .shrink(0.0)
}

// 63. .typing ; 64-66. .typing i, nth-child(2), nth-child(3)
fn typing_style(w : Double, s : Double) -> Style {
  Style::new()
    .width(w)
    .height(22.0 * s)
    .padding(Edge::xy(16.0 * s, 0.0))
    .color(sc(0xb9bbbe))
    .font_size(11.9 * s)
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0 * s)
    .shrink(0.0)
    .border_box()
    .line_height(1.2)
}

fn typing_dot_style(s : Double, idx : Int) -> Style {
  Style::new()
    .width(6.0 * s)
    .height(6.0 * s)
    .radius(3.0 * s)
    .bg(sc(0xb9bbbe))
    .shrink(0.0)
    .transform(tf_ty(0.0))
    .animation(bob_anim(s, idx * 150))
    .pointer_events(false)
}

// 67. .idtag
fn idtag_style(s : Double) -> Style {
  Style::new()
    .color(sc(0x72767d))
    .font_size(10.5 * s)
    .margin(Edge::trbl(0.0, 0.0, 0.0, 6.0 * s))
    .line_height(1.2)
}

// 68. .composer
fn composer_style(w : Double, h : Double, s : Double) -> Style {
  Style::new()
    .flex_col()
    .justify(@style.Justify::Center)
    .gap(4.0 * s)
    .width(w)
    .height(h)
    .padding(Edge::xy(12.0 * s, 8.0 * s))
    .bg(sc(0x383838))
    .shrink(0.0)
    .border_box()
}

// 69. .replybar ; 70. .replybar b
fn replybar_style(s : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0 * s)
    .color(sc(0xb9bbbe))
    .font_size(11.9 * s)
    .height(22.0 * s)
    .shrink(0.0)
    .line_height(1.2)
}

fn replybar_b_style(s : Double) -> Style {
  Style::new()
    .color(sc(0xffffff))
    .font_weight(700.0)
    .font_size(11.9 * s)
    .line_height(1.2)
}

// 71. .thread ; 72. .thread .th
fn thread_style(w : Double, h : Double) -> Style {
  Style::new()
    .width(w)
    .height(h)
    .bg(sc(0x2b2b2b))
    .flex_col()
    .overflow(@style.Overflow::Hidden)
}

fn thread_th_style(w : Double, s : Double) -> Style {
  Style::new()
    .width(w)
    .padding(Edge::trbl(10.0 * s, 12.0 * s, 10.0 * s, 12.0 * s))
    .font_weight(700.0)
    .font_size(14.0 * s)
    .color(body_color())
    .border({
      width: Edge::trbl(0.0, 0.0, 1.0, 0.0),
      color: sc(0x222222),
      radius: 0.0,
    })
    .flex_row()
    .align(@style.Align::Center)
    .border_box()
    .shrink(0.0)
}

// 73. .grouphd
fn grouphd_style(s : Double) -> Style {
  Style::new()
    .padding(Edge::trbl(14.0 * s, 12.0 * s, 4.0 * s, 12.0 * s))
    .font_size(11.2 * s)
    .uppercase()
    .letter_spacing(0.5 * s)
    .color(sc(0x8e9297))
    .line_height(1.2)
}

// 74-76. .mem, .mem:hover, .mem.off
fn mem_style(s : Double, off : Bool) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0 * s)
    .padding(Edge::xy(10.0 * s, 4.0 * s))
    .margin(Edge::xy(6.0 * s, 0.0))
    .radius(4.0 * s)
    .opacity(if off { 0.4 } else { 1.0 })
    .hover(Style::new().bg(sc(0x3a3a3a)))
    .border_box()
}

// 77. .mem small
fn mem_small_style(s : Double) -> Style {
  Style::new()
    .color(sc(0x8e9297))
    .font_size(11.2 * s)
    .line_height(1.2)
}

// 78. .voice
fn voice_grid_style(w : Double, s : Double) -> Style {
  Style::new()
    .width(w)
    .flex_row()
    .wrap()
    .padding(Edge::all(18.0 * s))
    .gap(12.0 * s)
    .border_box()
    .shrink(0.0)
}

// 79-81. .vcard, .vcard.speaking, .vcard .av
fn vcard_style(s : Double, w : Double, speaking : Bool) -> Style {
  Style::new()
    .relative()
    .width(w)
    .height(164.0 * s)
    .radius(10.0 * s)
    .bg(sc(0x232323))
    .flex_col()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .gap(7.0 * s)
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=2.0,
        color=if speaking {
          sc(0x43b581)
        } else {
          @style.Color::transparent()
        },
        inset=false,
      ),
    )
    .transition([@style.Transition::new("box-shadow", 120)])
    .border_box()
}

fn vcard_av_style(hex : String, s : Double) -> Style {
  av_style(hex, s, false)
    .width(56.0 * s)
    .height(56.0 * s)
    .radius(28.0 * s)
    .font_size(18.2 * s)
}

// 82. .vcard .meter
fn meter_style(s : Double) -> Style {
  Style::new().width(120.0 * s).height(22.0 * s).shrink(0.0)
}

// 83. .vctl ; 84. .vctl .live
fn vctl_style(w : Double, h : Double, s : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0 * s)
    .width(w)
    .height(h)
    .shrink(0.0)
    .padding(Edge::xy(12.0 * s, 0.0))
    .bg(sc(0x262626))
    .border_box()
}

fn vctl_live_style(s : Double) -> Style {
  Style::new()
    .color(sc(0x43b581))
    .font_weight(600.0)
    .font_size(13.0 * s)
    .line_height(1.2)
}

fn plain_text_style(hex : Int, s : Double) -> Style {
  Style::new().color(sc(hex)).font_size(13.0 * s).line_height(1.2)
}

// 85. .settings ; 86. .settings h2
fn settings_style(w : Double, s : Double) -> Style {
  Style::new()
    .width(w)
    .padding(Edge::xy(24.0 * s, 18.0 * s))
    .border_box()
}

fn settings_h2_style(s : Double) -> Style {
  Style::new()
    .margin(Edge::trbl(0.0, 0.0, 12.0 * s, 0.0))
    .font_size(17.5 * s)
    .font_weight(700.0)
    .color(sc(0xf0f0f0))
    .line_height(1.25)
}

// 87. .srow ; 88. .srow label (explicit NoWrap rows + explicit inner heights)
fn srow_style(s : Double, max_w : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .flex_wrap(@style.Wrap::NoWrap)
    .gap(10.0 * s)
    .padding(Edge::xy(0.0, 5.0 * s))
    .width(max_w)
    .shrink(0.0)
    .border_box()
}

fn srow_label_style(s : Double, w : Double) -> Style {
  Style::new()
    .width(w)
    .shrink(0.0)
    .color(sc(0xb9bbbe))
    .font_size(13.0 * s)
    .line_height(1.2)
    .white_space(@style.WhiteSpace::NoWrap)
}

// 89. .toast (centered by flex overlay; rise keyframes above)
fn toast_style(s : Double) -> Style {
  Style::new()
    .padding(Edge::xy(14.0 * s, 6.0 * s))
    .radius(6.0 * s)
    .bg(sc(0x111111))
    .color(sc(0xffffff))
    .font_size(13.0 * s)
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=8.0 * s,
        blur=24.0 * s,
        spread=0.0,
        color=@style.Color::rgba(0, 0, 0, 0.5),
        inset=false,
      ),
    )
    .animation(rise_anim(s))
    .pointer_events(false)
    .border_box()
}

fn toast_overlay_style(m : Model) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(m.win_w)
    .height(m.win_h)
    .flex_row()
    .justify(@style.Justify::Center)
    .align(@style.Align::End)
    .padding(Edge::trbl(0.0, 0.0, 74.0 * m.settings.scale, 0.0))
    .pointer_events(false)
    .z_index(100)
    .border_box()
}

// Guide 10.2: bui-region container style by region kind. CSS has no `bui-region`
// override rules, so non-overlap regions use kit region.background (#303030).
fn bui_region_style(kind : String) -> Style {
  let base = Style::new()
    .absolute()
    .overflow(@style.Overflow::Hidden)
    .border_box()
  match kind {
    "hud" => base
    _ => base.bg(sc(0x303030))
  }
}

// Native input island styles (kit text / slider / checkbox / radio / select).
fn text_input_style(w : Double, h : Double, s : Double) -> Style {
  Style::new()
    .width(w)
    .height(h)
    .min_width(0.0)
    .padding(Edge::zero())
    .margin(Edge::zero())
    .bg(sc(0x262626))
    .color(body_color())
    .font_size(13.0 * s)
    .border_box()
}

fn range_island_style(w : Double) -> Style {
  Style::new()
    .width(w)
    .height(16.0)
    .min_width(0.0)
    .padding(Edge::zero())
    .margin(Edge::zero())
    .bg(sc(0x262626))
    .border_box()
    .shrink(0.0)
}

fn check_island_style() -> Style {
  Style::new()
    .width(20.0)
    .height(19.0)
    .min_width(0.0)
    .padding(Edge::zero())
    .margin(Edge::zero())
    .border(@style.Border::new(0.0, @style.Color::transparent()))
    .border_box()
    .shrink(0.0)
}

fn radio_island_style() -> Style {
  Style::new()
    .width(20.0)
    .height(19.0)
    .min_width(0.0)
    .padding(Edge::zero())
    .margin(Edge::zero())
    .border(@style.Border::new(0.0, @style.Color::transparent()))
    .border_box()
    .shrink(0.0)
}

fn select_island_style(w : Double, h : Double, s : Double) -> Style {
  Style::new()
    .width(w)
    .height(h)
    .min_width(0.0)
    .padding(Edge::zero())
    .margin(Edge::zero())
    .bg(sc(0x303030))
    .color(body_color())
    .font_size(13.0 * s)
    .border_box()
    .shrink(0.0)
}
