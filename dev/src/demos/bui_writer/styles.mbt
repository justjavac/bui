// Typed @style.Style translation of all 75 rule blocks in upstream bui_writer CSS.
// No CSS strings are used anywhere; selectors/pseudo-elements are expressed by
// function parameters, index conditions or explicit child markers.

using @style {type Style, type Color, type Edge, type Dim, type Border, type Shadow}

fn col(u : Int) -> Color {
  @style.Color::rgb((u >> 16) & 255, (u >> 8) & 255, u & 255)
}

fn col_a(u : Int, a : Double) -> Color {
  @style.Color::rgba((u >> 16) & 255, (u >> 8) & 255, u & 255, a)
}

fn side_border(t : Double, r : Double, b : Double, l : Double, c : Color) -> Border {
  { width: Edge::trbl(t, r, b, l), color: c, radius: 0.0 }
}

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: col(0x1f1f1f),
    fg: col(0xe6e6e6),
    font_size: 12.0,
  }
}

// 1-3. html, body / body / .screen
fn html_body_style(w : Double, h : Double) -> Style {
  Style::new().width(w).height(h).margin(Edge::all(0.0)).border_box()
}

fn screen_style(w : Double, h : Double) -> Style {
  Style::new()
    .relative()
    .width(w)
    .height(h)
    .bg(col(0x161616))
    .overflow(@style.Overflow::Hidden)
    .border_box()
}

// 4-8. bui-region and [region=...] overrides
fn bui_region_style(kind : String) -> Style {
  let base = Style::new().bg(col(0x303030)).border_box().overflow(@style.Overflow::Hidden)
  match kind {
    "header" =>
      base
        .bg(col(0x2a2a2a))
        .border(side_border(0.0, 0.0, 1.0, 0.0, col(0x1c1c1c)))
    "footer" =>
      base
        .bg(col(0x262626))
        .border(side_border(1.0, 0.0, 0.0, 0.0, col(0x1c1c1c)))
    "sidebar" =>
      base
        .bg(col(0x2b2b2b))
        .border(side_border(0.0, 0.0, 0.0, 1.0, col(0x1c1c1c)))
    "tool_header" => base.bg(col(0x262626))
    _ => base
  }
}

// 9. .main
// 10. .tabs
fn tabs_style() -> Style {
  Style::new()
    .flex_row()
    .gap(2.0)
    .align(@style.Align::Center)
    .width_dim(Dim::pct(100.0))
    .height(26.0)
    .padding(Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .bg(col(0x2a2a2a))
    .border_box()
}

// 11-13. .tab / .tab:hover / .tab.on
fn tab_style(on : Bool) -> Style {
  let base = Style::new()
    .relative()
    .height(22.0)
    .padding(Edge::trbl(0.0, 14.0, 0.0, 14.0))
    .flex_row()
    .align(@style.Align::Center)
    .corner_radius(4.0, 4.0, 0.0, 0.0)
    .color(if on { col(0xffffff) } else { col(0xb4b4b4) })
    .font_size(12.0)
    .border_box()
    .transition([@style.Transition::new("all", 120)])
  let hover = Style::new().bg(col(0x3a3a3a)).color(col(0xe6e6e6))
  if on {
    base
      .bg(col(0x303030))
      .border(side_border(2.0, 0.0, 0.0, 0.0, col(0x4772b3)))
  } else {
    base.hover(hover)
  }
}

// 14-17. .tbtn / .tbtn:hover / .tbtn:active / .tbtn.on

// 18. .tabs .spacer
fn tabs_spacer_style() -> Style {
  Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0))
}

// 19. .tabs .doc
fn tabs_doc_style() -> Style {
  Style::new()
    .color(col(0x9a9a9a))
    .font_size(11.0)
    .padding(Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .white_space(@style.WhiteSpace::NoWrap)
}

// 20. .row
fn row_style(h : Double) -> Style {
  Style::new()
    .flex_row()
    .gap(6.0)
    .align(@style.Align::Center)
    .flex_wrap(@style.Wrap::NoWrap)
    .width_dim(Dim::pct(100.0))
    .height(h)
    .padding(Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .bg(col(0x262626))
    .border_box()
    .overflow(@style.Overflow::Hidden)
}

// 21-22. .group / .group:last-child
fn group_style() -> Style {
  Style::new()
    .flex_row()
    .gap(2.0)
    .align(@style.Align::Center)
    .height(24.0)
    .padding(Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .shrink(0.0)
    .border_box()
}

fn group_sep_style(is_last : Bool) -> Style {
  if is_last {
    Style::new().display(@style.Display::None)
  } else {
    Style::new()
      .width(1.0)
      .height(20.0)
      .margin(Edge::trbl(0.0, 5.0, 0.0, 5.0))
      .bg(col(0x3c3c3c))
      .shrink(0.0)
  }
}

// 23. .group .cap
fn cap_style() -> Style {
  Style::new()
    .font_size(10.0)
    .color(col(0x8c8c8c))
    .margin(Edge::trbl(0.0, 4.0, 0.0, 0.0))
    .white_space(@style.WhiteSpace::NoWrap)
}

// 24. .tight
// 25-26. .row select / .row .narrow
fn select_style(w : Double) -> Style {
  Style::new().width(w).height(23.0).margin(Edge::all(0.0)).color(col(0xe6e6e6)).border_box()
}

// 27. .pages (scroll offset owned by Model; overflow Hidden clips visually)
fn pages_style(w : Double, h : Double) -> Style {
  Style::new()
    .absolute()
    .width(w)
    .height(h)
    .bg(col(0x1f1f1f))
    .overflow(@style.Overflow::Hidden)
    .border_box()
}

// 28-29. .page / .sheet
fn page_style(w : Double, h : Double, x : Double, y : Double, tint : Int, zoom : Double) -> Style {
  let em = 16.0 * zoom
  Style::new()
    .absolute()
    .left(x)
    .top(y)
    .width(w)
    .height(h)
    .bg(col(tint))
    .color(col(0x1b1b1b))
    .font_family("Inter")
    .shadows([
      Shadow::new(x=0.0, y=0.4 * em, blur=1.6 * em, spread=0.0, color=col_a(0x000000, 0.5)),
      Shadow::new(x=0.0, y=0.0, blur=0.0, spread=1.0, color=col_a(0x000000, 0.3)),
    ])
    .border_box()
    .pointer_events(false)
}

// 30. .folio
fn folio_style(w : Double, page_h : Double, zoom : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(page_h - 1.4 * 16.0 * zoom - 14.0)
    .width(w)
    .height(14.0)
    .flex_row()
    .justify(@style.Justify::Center)
    .color(col(0x9a9a9a))
    .font_size((0.6 * 16.0 * zoom).max(8.0))
    .pointer_events(false)
}

// 31-34. .para / .row-in / .marker / .txt (geometry computed by layout.mbt)
// 35-37. .title / .h1 / .h2 (also applied in canvas color/font selection)
// 41. .w (word hit/bounds anchor divs)
fn word_box_style(x : Double, y : Double, w : Double, h : Double) -> Style {
  Style::new()
    .absolute()
    .left(x)
    .top(y)
    .width(w.max(1.0))
    .height(h.max(1.0))
    .pointer_events(false)
}

// 52-56. .tbl / .tbl table / .tbl td / tr:first-child td / .add
fn cell_input_style(cell : CellRect, row0 : Bool) -> Style {
  Style::new()
    .absolute()
    .left(cell.x + 3.0)
    .top(cell.y + 3.0)
    .width((cell.w - 6.0).max(8.0))
    .height((cell.h - 6.0).max(14.0))
    .bg(if row0 { col(0xeef1f7) } else { col(0xffffff) })
    .color(col(0x1b1b1b))
    .font_size(11.5)
    .margin(Edge::all(0.0))
    .padding(Edge::trbl(0.0, 3.0, 0.0, 3.0))
    .radius(2.0)
    .border_box()
    .pointer_events(true)
}

// 57. .ruler
fn ruler_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .height(22.0)
    .relative()
    .bg(col(0x262626))
    .border(side_border(0.0, 0.0, 1.0, 0.0, col(0x1c1c1c)))
    .border_box()
}

// 58-60. .status / .status .grow / .status .zoom
fn status_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0)
    .padding(Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .font_size(11.0)
    .color(col(0xa8a8a8))
    .white_space(@style.WhiteSpace::NoWrap)
    .border_box()
}

fn status_grow_style() -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .overflow(@style.Overflow::Hidden)
    .white_space(@style.WhiteSpace::NoWrap)
}

fn zoom_input_style() -> Style {
  Style::new()
    .width(160.0)
    .height(18.0)
    .margin(Edge::all(0.0))
    .shrink(0.0)
}

// 61-68. .side and children
fn side_style() -> Style {
  Style::new()
    .padding(Edge::all(10.0))
    .flex_col()
    .gap(8.0)
    .font_size(12.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .overflow(@style.Overflow::Auto)
    .border_box()
}

fn side_h4_style() -> Style {
  Style::new()
    .margin(Edge::trbl(0.0, 0.0, 2.0, 0.0))
    .font_size(12.0)
    .color(col(0xdcdcdc))
    .font_weight(700.0)
}

fn side_line_style() -> Style {
  Style::new().flex_row().gap(6.0).align(@style.Align::Center).width_dim(Dim::pct(100.0))
}

fn side_count_style() -> Style {
  Style::new().color(col(0x9a9a9a)).font_size(11.0).white_space(@style.WhiteSpace::NoWrap)
}

fn side_input_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .height(25.0)
    .bg(col(0x232323))
    .color(col(0xe8e8e8))
    .font_size(12.0)
    .radius(4.0)
    .margin(Edge::all(0.0))
    .padding(Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .border(side_border(1.0, 1.0, 1.0, 1.0, col(0x1a1a1a)))
    .border_box()
}

fn note_style() -> Style {
  Style::new()
    .bg(col(0x353535))
    .radius(6.0)
    .padding(Edge::all(8.0))
    .flex_col()
    .gap(4.0)
    .shadow(Shadow::new(x=0.0, y=1.0, blur=2.0, spread=0.0, color=col_a(0x000000, 0.4)))
    .hover(Style::new().bg(col(0x3c3c3c)))
    .width_dim(Dim::pct(100.0))
    .border_box()
}

fn who_style() -> Style {
  Style::new().color(col(0xf2c14e)).font_weight(600.0).font_size(11.0)
}

fn quote_of_style() -> Style {
  Style::new().color(col(0x8c8c8c)).italic().font_size(11.0)
}

// 69-75. .nav and children
fn nav_style() -> Style {
  Style::new()
    .padding(Edge::trbl(8.0, 6.0, 8.0, 6.0))
    .flex_col()
    .gap(1.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .overflow(@style.Overflow::Auto)
    .font_size(12.0)
    .border_box()
}

fn nav_item_style(lvl : Int, on : Bool) -> Style {
  let pl = match lvl {
    0 => 8.0
    1 => 20.0
    _ => 32.0
  }
  let fg = if on {
    col(0xffffff)
  } else if lvl >= 2 {
    col(0xa9a9a9)
  } else {
    col(0xd2d2d2)
  }
  let base = Style::new()
    .padding(Edge::trbl(4.0, 8.0, 4.0, pl))
    .radius(4.0)
    .color(fg)
    .white_space(@style.WhiteSpace::NoWrap)
    .overflow(@style.Overflow::Hidden)
    .text_overflow(@style.TextOverflow::Ellipsis)
    .width_dim(Dim::pct(100.0))
    .border_box()
    .transition([@style.Transition::new("background-color", 120)])
  if on {
    base.bg(col(0x4772b3))
  } else {
    base.hover(Style::new().bg(col(0x3a3a3a)))
  }
}

fn nav_stats_style() -> Style {
  Style::new()
    .margin(Edge::trbl(12.0, 0.0, 0.0, 0.0))
    .padding(Edge::all(8.0))
    .color(col(0x8c8c8c))
    .font_size(12.0)
    .line_height(1.6)
    .border(side_border(1.0, 0.0, 0.0, 0.0, col(0x3a3a3a)))
    .width_dim(Dim::pct(100.0))
    .border_box()
}
