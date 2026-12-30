// Unit tests for `@style`: values, sparse patch/merge, inheritance, state
// overlays and the `to_crater_style` bridge.
// Contract tests for the crater-layout mapping (P0-B probes).

///|
fn r(s : @style.Style) -> @style.ComputedStyle {
  @style.resolve(s, theme=@style.Theme::dark())
}

///|
fn is_px(d : @style.Dim, v : Double) -> Bool {
  match d {
    Px(x) => x == v
    _ => false
  }
}

///|
fn bg_is(p : @style.Paint, r : Int, g : Int, b : Int, a : Double) -> Bool {
  match p {
    Solid(c) => c.r == r && c.g == g && c.b == b && c.a == a
    _ => false
  }
}

///|
test "colour parsing and printing" {
  let c = @style.Color::hex("#1e1e2e").unwrap()
  inspect((c.r, c.g, c.b, c.a).to_string(), content="(30, 30, 46, 1)")
  inspect(c.to_css(), content="#1e1e2e")
  let short = @style.Color::hex("#abc").unwrap()
  inspect((short.r, short.g, short.b).to_string(), content="(170, 187, 204)")
  let with_a = @style.Color::hex("#11223380").unwrap()
  inspect(with_a.a > 0.49 && with_a.a < 0.51, content="true")
  inspect(@style.Color::hex("nope") is None, content="true")
  inspect(@style.Color::hex("#12345") is None, content="true")
  inspect(@style.Color::rgba(0, 0, 0, 0.5).to_css(), content="rgba(0,0,0,0.5)")
}

///|
test "sparse patch merge is right biased and represents explicit resets" {
  let a = @style.Style::new().padding(@style.Edge::all(16.0)).opacity(0.5).bg(@style.Color::rgb(1, 2, 3))
  let b = @style.Style::new().padding(@style.Edge::zero()).opacity(0.0)
  let m = a.merge(b)
  let c = r(m)
  inspect(is_px(c.padding.top, 0.0), content="true")
  inspect(c.opacity, content="0")
  inspect(bg_is(c.bg_paint, 1, 2, 3, 1.0), content="true")
  // unset fields of b keep a's values
  let m2 = b.merge(a)
  inspect(is_px(r(m2).padding.top, 16.0), content="true")
  inspect(r(m2).opacity, content="0.5")
}

///|
test "inheritance copies only text fields" {
  let parent = @style.resolve(
    @style.Style::new().fg(@style.Color::rgb(200, 100, 50)).font_size(20.0).bold().padding(@style.Edge::all(8.0)),
    theme=@style.Theme::dark(),
  )
  let child = @style.resolve(@style.Style::new().font_size(12.0), parent=parent, theme=@style.Theme::dark())
  inspect((child.color.r, child.color.g, child.color.b).to_string(), content="(200, 100, 50)")
  inspect(child.font_size, content="12")
  inspect(child.font_weight, content="700")
  inspect(is_px(child.padding.top, 0.0), content="true")
  inspect(bg_is(child.bg_paint, 0, 0, 0, 0.0), content="true")
}

///|
test "state overlays apply in order hover -> active -> focus -> disabled" {
  let s = @style.Style::new()
    .bg(@style.Color::rgb(0, 0, 0))
    .hover(@style.Style::new().bg(@style.Color::rgb(10, 0, 0)))
    .active(@style.Style::new().bg(@style.Color::rgb(20, 0, 0)).opacity(0.8))
    .focus(@style.Style::new().opacity(0.5))
    .disabled(@style.Style::new().bg(@style.Color::rgb(30, 0, 0)))
  let normal = @style.resolve(s, theme=@style.Theme::dark())
  inspect(bg_is(normal.bg_paint, 0, 0, 0, 1.0), content="true")
  let hover = @style.resolve(
    s,
    theme=@style.Theme::dark(),
    flags={ ..@style.StateFlags::none(), hover: true },
  )
  inspect(bg_is(hover.bg_paint, 10, 0, 0, 1.0), content="true")
  let all = @style.resolve(
    s,
    theme=@style.Theme::dark(),
    flags={ hover: true, active: true, focus: true, disabled: true },
  )
  inspect(bg_is(all.bg_paint, 30, 0, 0, 1.0), content="true")
  inspect(all.opacity, content="0.5")
}

///|
test "anim patch has highest priority" {
  let base = @style.Style::new().bg(@style.Color::rgb(0, 0, 0)).opacity(1.0)
  let c = @style.resolve(base, theme=@style.Theme::dark(), anim=@style.Style::new().opacity(0.25))
  inspect(c.opacity, content="0.25")
}

///|
test "theme defaults and border/radius" {
  let dark = @style.resolve(@style.Style::new(), theme=@style.Theme::dark())
  inspect((dark.color.r, dark.color.g, dark.color.b).to_string(), content="(205, 214, 244)")
  inspect(dark.font_size, content="14")
  let s = @style.resolve(
    @style.Style::new().border(@style.Border::new(1.0, @style.Color::rgb(9, 9, 9)).radius(8.0)),
    theme=@style.Theme::dark(),
  )
  inspect(is_px(s.border.width.top, 1.0), content="true")
  inspect(s.border.radius, content="8")
  let s2 = @style.resolve(@style.Style::new().radius(4.0), theme=@style.Theme::dark())
  inspect(s2.border.radius, content="4")
  inspect(is_px(s2.border.width.top, 0.0), content="true")
}

///|
test "to_crater_style maps layout and paint fields explicitly" {
  let cs = @style.resolve(
    @style.Style::new()
      .flex_col()
      .gap(6.0)
      .padding(@style.Edge::all(10.0))
      .margin(@style.Edge::xy(4.0, 2.0))
      .size(width=300.0, height=200.0)
      .bg(@style.Color::rgb(1, 2, 3))
      .radius(5.0)
      .border(@style.Border::new(2.0, @style.Color::rgb(4, 5, 6))),
    theme=@style.Theme::dark(),
  )
  let css = @style.to_crater_style(cs)
  inspect(css.display == @values.Display::Flex, content="true")
  inspect(css.flex_direction == @values.FlexDirection::Column, content="true")
  inspect(css.width == @values.Dimension::Length(300.0), content="true")
  inspect(css.height == @values.Dimension::Length(200.0), content="true")
  inspect(css.padding.top == @values.Dimension::Length(10.0), content="true")
  inspect(css.margin.left == @values.Dimension::Length(4.0), content="true")
  inspect(css.row_gap == @values.Dimension::Length(6.0), content="true")
  inspect(css.column_gap == @values.Dimension::Length(6.0), content="true")
  inspect(css.background_color == { r: 1, g: 2, b: 3, a: 1.0 }, content="true")
  inspect(css.border.top == @values.Dimension::Length(2.0), content="true")
  inspect(css.border_top_left_radius, content="5")
  inspect(css.border_color.left == { r: 4, g: 5, b: 6, a: 1.0 }, content="true")
  inspect(css.pointer_events == @css_style.PointerEvents::Auto, content="true")
}

///|
fn spec_of(s : @style.Style, kids? : Array[@style.LayoutSpec]) -> @style.LayoutSpec {
  @style.LayoutSpec::new("n", r(s), children?=kids)
}

///|
test "crater flex row: grow and fixed width (P0-B expectation)" {
  let root = spec_of(
    @style.Style::new().flex_row().size(width=300.0, height=100.0),
    kids=[
      @style.LayoutSpec::new("a", r(@style.Style::new().width(100.0).height(50.0).grow(1.0))),
      @style.LayoutSpec::new("b", r(@style.Style::new().width(60.0).height(30.0))),
    ],
  )
  let l = @style.compute_layout(root, 300.0, 100.0)
  let a = l.children[0]
  let b = l.children[1]
  inspect((a.x, a.y, a.width, a.height).to_string(), content="(0, 0, 240, 50)")
  inspect((b.x, b.y, b.width, b.height).to_string(), content="(240, 0, 60, 30)")
}

///|
test "crater flex column, gap, justify, align and padding" {
  let root = spec_of(
    @style.Style::new()
      .flex_col()
      .gap(10.0)
      .justify(@style.Justify::Center)
      .align(@style.Align::Center)
      .padding(@style.Edge::all(20.0))
      .size(width=200.0, height=200.0),
    kids=[
      @style.LayoutSpec::new("a", r(@style.Style::new().size(width=50.0, height=40.0))),
      @style.LayoutSpec::new("b", r(@style.Style::new().size(width=60.0, height=20.0))),
    ],
  )
  let l = @style.compute_layout(root, 200.0, 200.0)
  let a = l.children[0]
  let b = l.children[1]
  inspect((a.x, a.y, b.x, b.y).to_string(), content="(75, 65, 70, 115)")
}

///|
test "crater percent, min/max and display none" {
  let root = spec_of(
    @style.Style::new().flex_row().align(@style.Align::Start).size(width=300.0, height=100.0),
    kids=[
      @style.LayoutSpec::new("pct", r(@style.Style::new().width_dim(@style.Dim::Percent(50.0)).height(20.0))),
      @style.LayoutSpec::new("cap", r(@style.Style::new().width(100.0).max_width(60.0).height(20.0))),
      @style.LayoutSpec::new("min", r(@style.Style::new().width(20.0).min_height(80.0))),
      @style.LayoutSpec::new("gone", r(@style.Style::new().display_none().size(width=40.0, height=40.0))),
    ],
  )
  let l = @style.compute_layout(root, 300.0, 100.0)
  inspect(l.children[0].width, content="150")
  inspect(l.children[1].width, content="60")
  inspect(l.children[2].height, content="80")
  inspect(l.children[3].width, content="0")
  inspect(l.children[3].height, content="0")
}

///|
test "crater absolute positioning and inset" {
  let root = spec_of(
    @style.Style::new().relative().size(width=300.0, height=200.0),
    kids=[
      @style.LayoutSpec::new("a", r(@style.Style::new().absolute().left(10.0).top(20.0).size(width=50.0, height=30.0))),
      @style.LayoutSpec::new("b", r(@style.Style::new().absolute().inset(0.0))),
    ],
  )
  let l = @style.compute_layout(root, 300.0, 200.0)
  inspect((l.children[0].x, l.children[0].y, l.children[0].width, l.children[0].height).to_string(), content="(10, 20, 50, 30)")
  inspect((l.children[1].x, l.children[1].y, l.children[1].width, l.children[1].height).to_string(), content="(0, 0, 300, 200)")
}

///|
test "crater grid columns with fr and px" {
  let root = spec_of(
    @style.Style::new()
      .grid()
      .grid_template_columns([@style.GridTrack::fr(1.0), @style.GridTrack::Px(100.0)])
      .size(width=300.0, height=100.0),
    kids=[
      @style.LayoutSpec::new("a", r(@style.Style::new().height(30.0))),
      @style.LayoutSpec::new("b", r(@style.Style::new().height(30.0))),
    ],
  )
  let l = @style.compute_layout(root, 300.0, 100.0)
  inspect((l.children[0].x, l.children[0].width).to_string(), content="(0, 200)")
  inspect((l.children[1].x, l.children[1].width).to_string(), content="(200, 100)")
}

///|
test "crater border_box sizing" {
  let root = spec_of(
    @style.Style::new().flex_col().size(width=200.0, height=100.0),
    kids=[
      @style.LayoutSpec::new(
        "a",
        r(
          @style.Style::new()
            .border_box()
            .padding(@style.Edge::all(10.0))
            .border(@style.Border::new(2.0, @style.Color::black()))
            .size(width=50.0, height=50.0),
        ),
      ),
    ],
  )
  let l = @style.compute_layout(root, 200.0, 100.0)
  inspect(l.children[0].width, content="50")
  inspect(l.children[0].height, content="50")
}

///|
test "to_crater_style converts line_height multiplier to pixels" {
  let cs = r(@style.Style::new().font_size(20.0).line_height(1.5))
  let css = @style.to_crater_style(cs)
  assert_true((css.font_size - 20.0).abs() < 1.0e-9)
  assert_true((css.line_height - 30.0).abs() < 1.0e-9)
  let cs0 = r(@style.Style::new())
  let c0 = @style.to_crater_style(cs0)
  assert_true(cs0.line_height > 1.0)
  assert_true((c0.line_height - cs0.font_size * cs0.line_height).abs() < 1.0e-9)
  assert_true(c0.line_height > c0.font_size)
  let cs32 = r(@style.Style::new().font_size(32.0).line_height(1.5))
  let c32 = @style.to_crater_style(cs32)
  assert_true((c32.line_height - 48.0).abs() < 1.0e-9)
  let cs40 = r(@style.Style::new().font_size(20.0).line_height(2.0))
  let c40 = @style.to_crater_style(cs40)
  assert_true((c40.line_height - 40.0).abs() < 1.0e-9)
}

///|
test "compute_layout inline child uses pixel line height" {
  let child_cs = r(
    @style.Style::new()
      .display(@style.Display::Inline)
      .font_size(20.0)
      .line_height(2.0)
      .padding(@style.Edge::all(2.0)),
  )
  let css = @style.to_crater_style(child_cs)
  assert_true((css.line_height - 40.0).abs() < 1.0e-9)
  let root = @style.LayoutSpec::new(
    "root",
    r(@style.Style::new().size(width=200.0, height=200.0)),
    children=[@style.LayoutSpec::new("item", child_cs)],
  )
  let l = @style.compute_layout(root, 200.0, 200.0)
  inspect(l.children.length(), content="1")
  let item = l.children[0]
  assert_true(item.height >= 40.0)
  assert_true((item.height - 44.0).abs() < 1.0e-6)
}
