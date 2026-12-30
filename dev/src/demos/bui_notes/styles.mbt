// Typed Style translations of every rule in upstream bui_notes `const CSS`
// (_analysis/wave3_css/bui_notes.css: 10334 bytes, 118 rule blocks).
// No CSS strings, no <style> tags, no inline `style()` strings.

using @style {type Style, type Color, type Edge, type Dim}

fn sc(h : Int) -> Color {
  @demos.style_rgb(h)
}

fn sca(r : Int, g : Int, b : Int, a : Double) -> Color {
  @style.Color::rgba(r, g, b, a)
}

fn hex_str_i(h : Int) -> String {
  let digits = "0123456789abcdef".to_array()
  let mut out = "#"
  for shift = 20; shift >= 0; shift = shift - 4 {
    let nib = (h >> shift) & 0xf
    out = out + digits[nib].to_string()
  }
  out
}

fn ease_cubic() -> @style.Easing {
  @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
}

fn tr_props(props : Array[String], ms : Int) -> Array[@style.Transition] {
  tr_eased(props, ms, @style.Easing::Ease)
}

fn tr_eased(
  props : Array[String],
  ms : Int,
  easing : @style.Easing,
) -> Array[@style.Transition] {
  let out : Array[@style.Transition] = []
  for p in props {
    out.push(@style.Transition::new(p, ms, easing=easing))
  }
  out
}

fn side_border(
  t : Double,
  r : Double,
  b : Double,
  l : Double,
  col : Color,
) -> @style.Border {
  { width: Edge::trbl(t, r, b, l), color: col, radius: 0.0 }
}

fn inset_line(x : Double, y : Double, spread : Double, col : Color) -> @style.Shadow {
  @style.Shadow::new(x=x, y=y, blur=0.0, spread=spread, color=col, inset=true)
}

// 1-2. `html, body` (`height: 100%` folded into `.screen`; `user-select`/smoothing ignored)
fn body_root_style() -> Style {
  Style::new().font_size(12.0).color(sc(0xe2e2e2))
}

// 3. `.screen { width: 100%; height: 100%; }` + `#161616` area border gaps
fn screen_style(w : Double, h : Double) -> Style {
  Style::new()
    .relative()
    .width(w)
    .height(h)
    .bg(sc(0x161616))
    .overflow(@style.Overflow::Hidden)
}

// 4. `bui-region`
// 5. `bui-region[region="header"]`
// 6. `bui-region[region="footer"]`
// 7. `bui-region[region="sidebar"]`
fn bui_region_style(kind : String) -> Style {
  let base = Style::new().bg(sc(0x303030)).border_box()
  match kind {
    "header" =>
      base
      .bg(sc(0x2a2a2a))
      .border(side_border(0.0, 0.0, 1.0, 0.0, sc(0x1c1c1c)))
    "footer" =>
      base
      .bg(sc(0x262626))
      .border(side_border(1.0, 0.0, 0.0, 0.0, sc(0x1c1c1c)))
    "sidebar" =>
      base
      .bg(sc(0x2b2b2b))
      .border(side_border(0.0, 1.0, 0.0, 0.0, sc(0x1c1c1c)))
    _ => base
  }
}

// 8. `.bar`
fn bar_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(4.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .padding(Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .font_size(12.0)
    .color(sc(0xb4b4b4))
    .border_box()
}

// 9. `.bar .spacer` and 65. `.dbbar .spacer`
fn spacer_style() -> Style {
  Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).height(1.0)
}

// 10-11. `.crumb` and `.crumb:hover`
fn crumb_style() -> Style {
  Style::new()
    .padding(Edge::trbl(2.0, 6.0, 2.0, 6.0))
    .radius(4.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .transition(tr_props(["background-color", "color"], 120))
    .hover(Style::new().bg(sc(0x3a3a3a)).color(sc(0xffffff)))
    .shrink(0.0)
}

// 12. `.sep`
fn sep_style() -> Style {
  Style::new().color(sc(0x6a6a6a)).shrink(0.0)
}

// 13-16. `.tbtn`, `.tbtn:hover`, `.tbtn:active`, `.tbtn.on`
// (`.tbtn.on` follows `.tbtn:hover` in CSS so an active toggle keeps blue on hover.)
fn tbtn_style(on : Bool) -> Style {
  let base = Style::new()
    .height(20.0)
    .padding(Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .radius(4.0)
    .bg(sc(if on { 0x4772b3 } else { 0x545454 }))
    .color(sc(if on { 0xffffff } else { 0xe6e6e6 }))
    .font_size(12.0)
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=1.0,
        blur=1.0,
        spread=0.0,
        color=sca(0, 0, 0, 0.35),
      ),
    )
    .transition(tr_props(["background-color", "transform"], 100))
    .active(Style::new().scale(0.96))
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
    .border_box()
  if on {
    base
  } else {
    base.hover(Style::new().bg(sc(0x656565)))
  }
}

// 17. `.foot` (`font-variant-numeric` unsupported -> ignored)
fn foot_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .padding(Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .font_size(11.0)
    .color(sc(0xa0a0a0))
    .white_space(@style.WhiteSpace::NoWrap)
    .border_box()
}

// 18. `.foot .grow`
fn foot_grow_style() -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .min_width(0.0)
    .overflow(@style.Overflow::Hidden)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn foot_item_style() -> Style {
  Style::new().white_space(@style.WhiteSpace::NoWrap).shrink(0.0)
}

fn nowrap_item_style() -> Style {
  Style::new().white_space(@style.WhiteSpace::NoWrap).shrink(0.0)
}

fn fmt_num1(v : Double) -> String {
  if (v - @math.floor(v)).abs() < 0.000001 {
    v.to_int().to_string()
  } else {
    @demos.fmt_fixed(v, 1)
  }
}

// 19. `.pane`
fn pane_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
    .bg(sc(0x262626))
    .color(sc(0xe2e2e2))
}

// 20. `.cover`
fn cover_style(col : Int) -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .height(64.0)
    .opacity(0.85)
    .bg(sc(col))
    .shrink(0.0)
}

fn sheet_outer_w(pane_w : Double) -> Double {
  pane_w.min(816.0).max(40.0)
}

fn sheet_inner_w(pane_w : Double) -> Double {
  (sheet_outer_w(pane_w) - 96.0).max(40.0)
}

// 21. `.sheet` (`max-width: 720px` content + 48px horizontal padding = 816 border box)
fn sheet_style(pane_w : Double) -> Style {
  Style::new()
    .width(sheet_outer_w(pane_w))
    .max_width(816.0)
    .margin({ ..Edge::zero(), left: Dim::auto_(), right: Dim::auto_() })
    .padding(Edge::trbl(0.0, 48.0, 120.0, 48.0))
    .border_box()
}

// 22. `.icon`
fn icon_style(box_px : Double, font_px : Double, bg_col : Int) -> Style {
  Style::new()
    .width(box_px)
    .height(box_px)
    .radius(font_px * 0.3)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .color(sc(0xffffff))
    .font_size(font_px)
    .shrink(0.0)
    .grow(0.0)
    .basis(Dim::px(box_px))
    .bg(sc(bg_col))
    .shadow(inset_line(0.0, 0.0, 1.0, sca(255, 255, 255, 0.12)))
    .border_box()
}

// 23. `.big-icon`
fn big_icon_style(col : Int) -> Style {
  icon_style(54.4, 34.0, col)
    .margin(Edge::trbl(-28.0, 0.0, 0.0, 0.0))
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=4.0,
        blur=12.0,
        spread=0.0,
        color=sca(0, 0, 0, 0.45),
      ),
      inset_line(0.0, 0.0, 1.0, sca(255, 255, 255, 0.12)),
    ])
}

// 24. `.title` (`text-wrap: balance` unsupported -> normal wrap)
fn title_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .font_size(30.0)
    .font_weight(700.0)
    .letter_spacing(-0.6)
    .padding(Edge::trbl(10.0, 0.0, 4.0, 0.0))
    .radius(4.0)
    .border_box()
}

// 25. `.meta`
fn meta_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .font_size(11.0)
    .color(sc(0x8a8a8a))
    .margin(Edge::trbl(0.0, 0.0, 14.0, 0.0))
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
}

// 26. `.empty`
fn empty_style() -> Style {
  Style::new().color(sc(0x6c6c6c))
}

// 27. `.caret`
fn caret_style(font_px : Double) -> Style {
  Style::new()
    .width(2.0)
    .height(font_px * 1.1)
    .margin(Edge::trbl(0.0, 0.0, 0.0, 1.0))
    .bg(sc(0x5b8ff0))
    .shrink(0.0)
}

// 28-32. `.blk`, `.blk:hover`, `.blk.sel`, `.blk.ghost`, `.blk.drop`
fn blk_style(
  selected : Bool,
  ghost : Bool,
  drop : Bool,
  indent : Int,
) -> Style {
  let bg = if selected { 0x2e3442 } else { 0x262626 }
  let mut s = Style::new()
    .flex_row()
    .align(@style.Align::Start)
    .gap(4.0)
    .radius(4.0)
    .padding(Edge::trbl(2.0, 4.0, 2.0, indent.to_double() * 24.0))
    .relative()
    .width_dim(Dim::pct(100.0))
    .font_size(15.0)
    .line_height(1.5)
    .transition(tr_props(["background-color"], 120))
    .bg(sc(bg))
    .border_box()
  if !selected {
    s = s.hover(Style::new().bg(sc(0x2c2c2c)))
  }
  if ghost {
    s = s.opacity(0.4)
  }
  if drop {
    s = s.shadow(inset_line(0.0, 2.0, 0.0, sc(0x5b8ff0)))
  }
  s
}

// 33 & 55-56. `.tail.drop`, `.tail`, `.tail:hover`
fn tail_style(drop : Bool, hovered : Bool) -> Style {
  let mut s = Style::new()
    .height(40.0)
    .radius(4.0)
    .color(if hovered { sc(0x6c6c6c) } else { sc(0x6c6c6c).with_alpha(0.0) })
    .font_size(12.0)
    .padding(Edge::trbl(10.0, 22.0, 10.0, 22.0))
    .transition(tr_props(["color"], 120))
    .border_box()
  if drop {
    s = s.shadow(inset_line(0.0, 2.0, 0.0, sc(0x5b8ff0)))
  }
  s
}

// 34-36. `.grip`, `.blk:hover .grip` / `.blk.sel .grip`, `.grip:hover`
fn grip_style(show_col : Bool, grip_hover : Bool) -> Style {
  let col = if grip_hover {
    0xd0d0d0
  } else if show_col {
    0x7a7a7a
  } else {
    -1
  }
  Style::new()
    .width(18.0)
    .grow(0.0)
    .shrink(0.0)
    .basis(Dim::px(18.0))
    .height(24.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .radius(3.0)
    .font_size(12.0)
    .bg(if grip_hover { sc(0x3a3a3a) } else { sc(0x262626).with_alpha(0.0) })
    .color(if col < 0 { sc(0x7a7a7a).with_alpha(0.0) } else { sc(col) })
    .transition(tr_props(["color", "background-color"], 120))
    .border_box()
}

// 37 & 45. `.body` and `.callout .body`
fn body_style(callout : Bool) -> Style {
  let base = Style::new()
    .grow(0.0)
    .shrink(0.0)
    .min_width(0.0)
    .flex_row()
    .align(@style.Align::Start)
    .gap(6.0)
    .border_box()
  if callout {
    base
      .bg(sc(0x343434))
      .radius(8.0)
      .padding(Edge::trbl(10.0, 12.0, 10.0, 12.0))
      .shadow(
        @style.Shadow::new(
          x=0.0,
          y=1.0,
          blur=2.0,
          spread=0.0,
          color=sca(0, 0, 0, 0.3),
        ),
      )
  } else {
    base
  }
}

// 38. `.txt` (+ 40 `.h1 .txt`, 41 `.h2 .txt`, 42 `.h3 .txt`, 43 `.done .txt`,
// 44 `.quote .txt`, 47 `.code .txt`, 51 `.img .txt`)
fn txt_style(kind : Kind) -> Style {
  let fs = match kind {
    H1 => 24.0
    H2 => 19.0
    H3 => 16.0
    Image => 12.0
    Code => 13.0
    _ => 15.0
  }
  let mut s = Style::new()
    .grow(0.0)
    .shrink(0.0)
    .min_width(0.0)
    .min_height(fs * 1.5)
    .white_space(@style.WhiteSpace::PreWrap)
    .flex_row()
    .align(@style.Align::Center)
    .font_size(fs)
    .line_height(1.5)
    .border_box()
  s = match kind {
    H1 => s.font_weight(700.0).padding(Edge::trbl(14.0, 0.0, 0.0, 0.0))
    H2 => s.font_weight(650.0).padding(Edge::trbl(10.0, 0.0, 0.0, 0.0))
    H3 => s.font_weight(600.0).padding(Edge::trbl(6.0, 0.0, 0.0, 0.0))
    Todo(true) => s.color(sc(0x7c7c7c))
    Quote =>
      s
        .italic()
        .color(sc(0xcfcfcf))
        .padding(Edge::trbl(0.0, 0.0, 0.0, 12.0))
        .border(side_border(0.0, 0.0, 0.0, 3.0, sc(0xd0d0d0)))
    Code =>
      s
        .font_family("Consolas")
        .bg(sc(0x1d1d1d))
        .radius(6.0)
        .padding(Edge::trbl(10.0, 12.0, 10.0, 12.0))
        .color(sc(0x9fd3a8))
    Image => s.color(sc(0x9a9a9a))
    _ => s
  }
  s
}

// 39. `.mark`
fn mark_style(w : Double) -> Style {
  Style::new()
    .width(w)
    .min_width(w)
    .shrink(0.0)
    .flex_row()
    .justify(@style.Justify::End)
    .align(@style.Align::Center)
    .color(sc(0x9a9a9a))
}

// 43. line-through bar for `.done .txt` (`text-decoration: line-through` mapped to explicit bar)
fn strike_style(font_px : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(font_px * 0.55)
    .width_dim(Dim::pct(100.0))
    .height(1.0)
    .bg(sc(0x7c7c7c))
}

fn txt_text_wrap_style() -> Style {
  Style::new()
    .relative()
    .grow(0.0)
    .shrink(0.0)
    .min_width(0.0)
    .white_space(@style.WhiteSpace::PreWrap)
}

// 46. `.callout .icon`
fn callout_icon_style() -> Style {
  Style::new()
    .width(20.0)
    .height(20.0)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .radius(4.0)
    .bg(sc(0xc28a2e))
    .font_weight(700.0)
    .font_size(12.0)
    .color(sc(0xffffff))
}

// 48. `.rule`
fn rule_style() -> Style {
  Style::new().grow(1.0).height(1.0).bg(sc(0x4a4a4a)).margin(Edge::trbl(11.0, 0.0, 11.0, 0.0))
}

// 49-51. `.img`, `.img .frame`
fn img_wrap_style() -> Style {
  Style::new().grow(1.0).min_width(0.0).flex_col().gap(6.0)
}

fn img_frame_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .height(150.0)
    .radius(8.0)
    .bg_paint(
      @style.Paint::LinearGradient(135.0, [
        { offset: 0.0, color: sc(0x3a4a3a) },
        { offset: 1.0, color: sc(0x2f3a4c) },
      ]),
    )
    .shadow(inset_line(0.0, 0.0, 1.0, sca(255, 255, 255, 0.1)))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .color(sc(0x9aa7b8))
    .font_size(12.0)
    .border_box()
}

// 52-54. `.arrow`, `.arrow:hover`, `.arrow.open`
fn arrow_style() -> Style {
  Style::new()
    .width(18.0)
    .height(24.0)
    .shrink(0.0)
    .basis(Dim::px(18.0))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .radius(3.0)
    .color(sc(0xb0b0b0))
    .hover(Style::new().bg(sc(0x3a3a3a)))
}

fn tri_style(open : Bool, size : Double, col : Color) -> Style {
  Style::new()
    .width(size)
    .height(size)
    .bg(col)
    .clip_path(@style.ClipPath::polygon([(15.0, 12.0), (85.0, 50.0), (15.0, 88.0)]))
    .rotate(if open { 90.0 } else { 0.0 })
    .transition(tr_eased(["transform", "background-color"], 160, ease_cubic()))
}

// 57. `.menu`
fn menu_style() -> Style {
  Style::new()
    .margin(Edge::trbl(2.0, 0.0, 6.0, 22.0))
    .width(300.0)
    .bg(sc(0x1f1f1f))
    .radius(8.0)
    .padding(Edge::all(4.0))
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=8.0,
        blur=24.0,
        spread=0.0,
        color=sca(0, 0, 0, 0.5),
      ),
      inset_line(0.0, 0.0, 1.0, sca(255, 255, 255, 0.08)),
    ])
    .font_size(12.0)
    .flex_col()
    .border_box()
}

// 58. `.menu .cap` (also shared by `.tree .cap` variant below)
fn menu_cap_style() -> Style {
  Style::new().color(sc(0x8a8a8a)).padding(Edge::trbl(4.0, 8.0, 4.0, 8.0)).font_size(11.0)
}

// 59-61. `.menu .item`, `.menu .item:hover`, `.menu .item.on`
fn menu_item_style(on : Bool) -> Style {
  let base = Style::new()
    .flex_col()
    .padding(Edge::trbl(5.0, 8.0, 5.0, 8.0))
    .radius(4.0)
    .bg(sc(if on { 0x4772b3 } else { 0x1f1f1f }))
    .transition(tr_props(["background-color"], 100))
    .border_box()
  if on {
    base
  } else {
    base.hover(Style::new().bg(sc(0x2c2c2c)))
  }
}

// 62-63. `.menu .hint`, `.menu .item.on .hint`
fn menu_hint_style(on : Bool) -> Style {
  Style::new().color(sc(if on { 0xdce6f7 } else { 0x9a9a9a })).font_size(11.0)
}

// 64-67 & 72-74. `.dbbar`, `.dbbar .gap`, `table.db`, `.db .est/.st/.tg`
fn dbbar_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(4.0)
    .margin(Edge::trbl(0.0, 0.0, 10.0, 0.0))
    .font_size(12.0)
    .width_dim(Dim::pct(100.0))
}

fn db_table_style() -> Style {
  Style::new().width_dim(Dim::pct(100.0)).font_size(12.0).flex_col().relative()
}

fn db_row_style() -> Style {
  Style::new().flex_row().width_dim(Dim::pct(100.0)).height(32.0).relative()
}

// 68-70. `.db th`, `.db th:hover`, `.db th.on`
fn db_th_style(on : Bool, width : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .width(width)
    .height(30.0)
    .padding(Edge::trbl(6.0, 4.0, 6.0, 4.0))
    .border(side_border(0.0, 0.0, 1.0, 0.0, sc(0x3c3c3c)))
    .color(sc(if on { 0x8fb3f0 } else { 0x9a9a9a }))
    .font_size(12.0)
    .font_weight(500.0)
    .white_space(@style.WhiteSpace::NoWrap)
    .transition(tr_props(["color"], 120))
    .hover(Style::new().color(sc(0xffffff)))
    .shrink(0.0)
    .border_box()
}

// 71. `.db td`
fn db_td_style(width : Double) -> Style {
  Style::new()
    .width(width)
    .height(32.0)
    .padding(Edge::trbl(3.0, 4.0, 3.0, 4.0))
    .border(side_border(0.0, 0.0, 1.0, 0.0, sc(0x333333)))
    .flex_row()
    .align(@style.Align::Center)
    .shrink(0.0)
    .border_box()
}

// 75 & 78-80. `.chip`, `.s-todo`, `.s-doing`, `.s-done`
fn chip_style(st : Status) -> Style {
  let (bg, fg) = match st {
    StTodo => (0x3c3c3c, 0xcfcfcf)
    StDoing => (0x24406e, 0xcfe0ff)
    StDone => (0x23502c, 0xc9f0d1)
  }
  Style::new()
    .inline_flex()
    .flex_row()
    .align(@style.Align::Center)
    .gap(5.0)
    .padding(Edge::trbl(1.0, 7.0, 1.0, 7.0))
    .radius(9.0)
    .font_size(11.0)
    .bg(sc(bg))
    .color(sc(fg))
    .white_space(@style.WhiteSpace::NoWrap)
    .shrink(0.0)
}

// 76. `.dot`
fn dot_style(col : Int) -> Style {
  Style::new()
    .width(8.0)
    .height(8.0)
    .radius(4.0)
    .shrink(0.0)
    .grow(0.0)
    .basis(Dim::px(8.0))
    .bg(sc(col))
}

// 77. `.tagcell`
fn tagcell_style() -> Style {
  Style::new().flex_row().align(@style.Align::Center).gap(6.0)
}

// 81. `.sum`
fn sum_style() -> Style {
  Style::new().color(sc(0x8a8a8a)).font_size(11.0).padding(Edge::trbl(8.0, 4.0, 8.0, 4.0))
}

// 82. `.board`
fn board_style() -> Style {
  Style::new().flex_row().gap(10.0).align(@style.Align::Start).width_dim(Dim::pct(100.0))
}

// 83-84. `.col`, `.col.over`
fn col_style(over : Bool) -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
    .bg(sc(if over { 0x2e3442 } else { 0x2b2b2b }))
    .radius(10.0)
    .padding(Edge::all(6.0))
    .flex_col()
    .gap(6.0)
    .shadow(
      inset_line(
        0.0,
        0.0,
        1.0,
        if over {
          sc(0x5b8ff0)
        } else {
          sca(91, 143, 240, 0.0)
        },
      ),
    )
    .transition(tr_props(["background-color", "box-shadow"], 120))
    .border_box()
}

// 85-86. `.col .head`, `.col .head .n`
fn col_head_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .font_size(12.0)
    .padding(Edge::trbl(2.0, 4.0, 2.0, 4.0))
    .color(sc(0xcfcfcf))
    .width_dim(Dim::pct(100.0))
    .border_box()
}

fn col_n_style() -> Style {
  Style::new().color(sc(0x8a8a8a)).white_space(@style.WhiteSpace::NoWrap).shrink(0.0)
}

// 87-89. `.card`, `.card:hover`, `.card.ghost`
fn card_style(ghost : Bool) -> Style {
  let base = Style::new()
    .width_dim(Dim::pct(100.0))
    .bg(sc(0x383838))
    .radius(4.0)
    .padding(Edge::all(8.0))
    .flex_col()
    .gap(6.0)
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=1.0,
        blur=2.0,
        spread=0.0,
        color=sca(0, 0, 0, 0.4),
      ),
      inset_line(0.0, 0.0, 1.0, sca(255, 255, 255, 0.05)),
    ])
    .font_size(12.0)
    .transition(tr_props(["background-color", "transform"], 120))
    .hover(Style::new().bg(sc(0x404040)))
    .border_box()
  if ghost {
    base.opacity(0.45).scale(0.96)
  } else {
    base
  }
}

fn card_title_style() -> Style {
  Style::new().width_dim(Dim::pct(100.0)).color(sc(0xe2e2e2)).white_space(@style.WhiteSpace::Normal)
}

// 90. `.card .row`
fn card_row_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(6.0)
    .color(sc(0x9a9a9a))
    .font_size(12.0)
    .width_dim(Dim::pct(100.0))
}

// 91-96. `.side`, `.side h4`, `.side .line`, `.side .line .k`, `.side .stat`, `.side .keys`
fn side_style() -> Style {
  Style::new()
    .padding(Edge::all(10.0))
    .flex_col()
    .gap(8.0)
    .font_size(12.0)
    .width(250.0)
    .border_box()
}

fn side_h4_style() -> Style {
  Style::new().margin(Edge::trbl(6.0, 0.0, 0.0, 0.0)).font_size(12.0).color(sc(0xdcdcdc)).font_weight(600.0)
}

fn side_line_style() -> Style {
  Style::new().flex_row().gap(6.0).align(@style.Align::Center).width_dim(Dim::pct(100.0))
}

fn side_k_style() -> Style {
  Style::new().width(64.0).color(sc(0x9a9a9a)).shrink(0.0)
}

fn side_stat_style() -> Style {
  Style::new().color(sc(0xa8a8a8)).line_height(1.6).flex_col()
}

fn side_keys_style() -> Style {
  Style::new().color(sc(0x8f8f8f)).line_height(1.7).flex_col()
}

// 97. `.tree`
fn tree_style() -> Style {
  Style::new()
    .padding(Edge::all(6.0))
    .flex_col()
    .gap(1.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
    .font_size(12.0)
    .border_box()
}

// 98. `.tree .cap`
fn tree_cap_style() -> Style {
  Style::new().color(sc(0x8a8a8a)).font_size(11.0).padding(Edge::trbl(10.0, 8.0, 4.0, 8.0))
}

// 99-106. `.row`, `.row:hover`, `.row.on`, `.row.beside`, `.row.ghost`,
// `.row.before`, `.row.after`, `.row.into`
fn row_style(
  on : Bool,
  beside : Bool,
  ghost : Bool,
  over_into : Bool,
  over_before : Bool,
  over_after : Bool,
  pad_left : Double,
) -> Style {
  let bg = if over_into {
    0x2e3442
  } else if on {
    0x4772b3
  } else {
    0x303030
  }
  let fg = if on && !over_into { 0xffffff } else { 0xd2d2d2 }
  let mut s = Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(4.0)
    .height(24.0)
    .padding(Edge::trbl(0.0, 4.0, 0.0, pad_left))
    .radius(4.0)
    .bg(sc(bg))
    .color(sc(fg))
    .white_space(@style.WhiteSpace::NoWrap)
    .transition(tr_props(["background-color"], 120))
    .width_dim(Dim::pct(100.0))
    .shrink(0.0)
    .relative()
    .border_box()
  if !on && !over_into {
    s = s.hover(Style::new().bg(sc(0x3a3a3a)))
  }
  if ghost {
    s = s.opacity(0.4)
  }
  if over_before {
    s = s.shadow(inset_line(0.0, 2.0, 0.0, sc(0x5b8ff0)))
  } else if over_after {
    s = s.shadow(inset_line(0.0, -2.0, 0.0, sc(0x5b8ff0)))
  } else if over_into {
    s = s.shadow(inset_line(0.0, 0.0, 1.0, sc(0x5b8ff0)))
  } else if beside {
    s = s.shadow(inset_line(2.0, 0.0, 0.0, sc(0xc28a2e)))
  }
  s
}

// 107 & 108. `.row .icon`, `.row .name`
fn row_name_style() -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .white_space(@style.WhiteSpace::NoWrap)
}

// 109-110. `.row .x`, `.row .x.open`
fn row_x_style() -> Style {
  Style::new()
    .width(16.0)
    .height(22.0)
    .shrink(0.0)
    .basis(Dim::px(16.0))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .radius(3.0)
    .color(sc(0x8a8a8a))
}

// 111-113. `.row .star`, `.row:hover .star`, `.row .star.on`
fn row_star_style(fav : Bool, row_hover : Bool) -> Style {
  let col = if fav {
    sc(0xf2c14e)
  } else if row_hover {
    sc(0x7a7a7a)
  } else {
    sc(0x7a7a7a).with_alpha(0.0)
  }
  Style::new()
    .width(18.0)
    .height(22.0)
    .shrink(0.0)
    .basis(Dim::px(18.0))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .color(col)
    .transition(tr_props(["color"], 120))
}

// 114-116. `.result`, `.result:hover`, `.result .snip`
fn result_style() -> Style {
  Style::new()
    .padding(Edge::trbl(6.0, 8.0, 6.0, 8.0))
    .radius(4.0)
    .flex_col()
    .gap(2.0)
    .bg(sc(0x303030))
    .hover(Style::new().bg(sc(0x3a3a3a)))
    .transition(tr_props(["background-color"], 120))
    .width_dim(Dim::pct(100.0))
    .border_box()
}

fn result_snip_style() -> Style {
  Style::new()
    .color(sc(0x8f8f8f))
    .font_size(11.0)
    .width_dim(Dim::pct(100.0))
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .white_space(@style.WhiteSpace::NoWrap)
}

// 117. `.searchbar`
fn searchbar_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .padding(Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .border_box()
}

// 118. `.new`
fn new_wrap_style() -> Style {
  Style::new().margin(Edge::trbl(10.0, 0.0, 0.0, 0.0)).flex_row()
}

// Native `bare` text input style (CSS box drawn by Style, text/caret by kit).
fn native_text_style(width : Double, height : Double, font_px : Double) -> Style {
  Style::new()
    .width(width)
    .height(height)
    .min_width(0.0)
    .padding(Edge::trbl(0.0, 5.0, 0.0, 5.0))
    .bg(sc(0x1d1d1d))
    .border(side_border(1.0, 1.0, 1.0, 1.0, sc(0x161616)))
    .radius(4.0)
    .color(sc(0xe6e6e6))
    .font_size(font_px)
    .border_box()
}
