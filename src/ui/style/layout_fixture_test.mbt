// Layout conformance fixtures on top of crater-layout: flex wrap/shrink/
// justify/order, absolute right/bottom, grid, aspect-ratio and gap_xy.

///|
fn lr(s : @style.Style) -> @style.ComputedStyle {
  @style.resolve(s, theme=@style.Theme::dark())
}

///|
fn fspec(id : String, s : @style.Style) -> @style.LayoutSpec {
  @style.LayoutSpec::new(id, lr(s))
}

///|
test "fixture: flex wrap moves overflowing items to the next line" {
  let root = @style.LayoutSpec::new(
    "root",
    lr(@style.Style::new().flex_row().wrap().size(width=100.0, height=100.0)),
    children=[
      fspec("a", @style.Style::new().width(60.0).height(10.0)),
      fspec("b", @style.Style::new().width(60.0).height(10.0)),
      fspec("c", @style.Style::new().width(30.0).height(10.0)),
    ],
  )
  let l = @style.compute_layout(root, 100.0, 100.0)
  let a = l.find("a").unwrap()
  let b = l.find("b").unwrap()
  let c = l.find("c").unwrap()
  // a on row 1, b wraps to row 2, c fits beside b
  assert_true(a.y == b.y && b.y < c.y || c.y == b.y)
  assert_true(b.y > a.y)
  assert_true(c.y == b.y || c.y > b.y)
}

///|
test "fixture: flex shrink shares an overflowing row by shrink factor" {
  let root = @style.LayoutSpec::new(
    "root",
    lr(@style.Style::new().flex_row().size(width=100.0, height=20.0)),
    children=[
      fspec("a", @style.Style::new().width(80.0).height(20.0).shrink(1.0)),
      fspec("b", @style.Style::new().width(80.0).height(20.0).shrink(1.0)),
    ],
  )
  let l = @style.compute_layout(root, 100.0, 20.0)
  let a = l.find("a").unwrap()
  let b = l.find("b").unwrap()
  assert_true((a.width - 50.0).abs() < 0.01)
  assert_true((b.width - 50.0).abs() < 0.01)
  assert_true((b.x - 50.0).abs() < 0.01)
}

///|
test "fixture: justify space-between places first and last at the edges" {
  let root = @style.LayoutSpec::new(
    "root",
    lr(@style.Style::new().flex_row().justify(@style.Justify::SpaceBetween).size(width=200.0, height=20.0)),
    children=[
      fspec("a", @style.Style::new().width(30.0).height(20.0)),
      fspec("b", @style.Style::new().width(30.0).height(20.0)),
      fspec("c", @style.Style::new().width(30.0).height(20.0)),
    ],
  )
  let l = @style.compute_layout(root, 200.0, 20.0)
  let a = l.find("a").unwrap()
  let b = l.find("b").unwrap()
  let c = l.find("c").unwrap()
  assert_true(a.x.abs() < 0.01)
  assert_true((c.x + c.width - 200.0).abs() < 0.01)
  assert_true(b.x > a.x && b.x < c.x)
}

///|
test "fixture: order reorders flex items" {
  let root = @style.LayoutSpec::new(
    "root",
    lr(@style.Style::new().flex_row().size(width=100.0, height=20.0)),
    children=[
      fspec("a", @style.Style::new().width(20.0).height(20.0).order(2)),
      fspec("b", @style.Style::new().width(20.0).height(20.0).order(1)),
    ],
  )
  let l = @style.compute_layout(root, 100.0, 20.0)
  let a = l.find("a").unwrap()
  let b = l.find("b").unwrap()
  assert_true(b.x < a.x)
}

///|
test "fixture: absolute right/bottom inset positions against the container" {
  let root = @style.LayoutSpec::new(
    "root",
    lr(@style.Style::new().width(100.0).height(100.0)),
    children=[
      fspec(
        "abs",
        @style.Style::new().absolute().right(10.0).bottom(10.0).width(20.0).height(20.0),
      ),
    ],
  )
  let l = @style.compute_layout(root, 100.0, 100.0)
  let ab = l.find("abs").unwrap()
  assert_true((ab.x - 70.0).abs() < 0.01)
  assert_true((ab.y - 70.0).abs() < 0.01)
}

///|
test "fixture: grid template columns with fr and px lays items in tracks" {
  let root = @style.LayoutSpec::new(
    "root",
    lr(
      @style.Style::new()
        .grid()
        .grid_template_columns([@style.GridTrack::fr(1.0), @style.GridTrack::Px(50.0)])
        .grid_template_rows([@style.GridTrack::Px(20.0), @style.GridTrack::Px(20.0)])
        .size(width=150.0, height=40.0),
    ),
    children=[
      fspec("a", @style.Style::new().height(20.0)),
      fspec("b", @style.Style::new().height(20.0)),
      fspec("c", @style.Style::new().height(20.0)),
    ],
  )
  let l = @style.compute_layout(root, 150.0, 40.0)
  let a = l.find("a").unwrap()
  let b = l.find("b").unwrap()
  let c = l.find("c").unwrap()
  assert_true(a.x.abs() < 0.01)
  assert_true((a.width - 100.0).abs() < 0.01)
  assert_true((b.x - 100.0).abs() < 0.01)
  assert_true((b.width - 50.0).abs() < 0.01)
  assert_true(c.y > a.y)
}

///|
test "fixture: gap_xy maps to column_gap and row_gap and spaces flex items" {
  let root = @style.LayoutSpec::new(
    "root",
    lr(
      @style.Style::new()
        .flex_row()
        .gap_xy(10.0, 4.0)
        .size(width=100.0, height=20.0),
    ),
    children=[
      fspec("a", @style.Style::new().width(20.0).height(20.0)),
      fspec("b", @style.Style::new().width(20.0).height(20.0)),
    ],
  )
  let cs = lr(@style.Style::new().gap_xy(10.0, 4.0))
  inspect(cs.column_gap, content="10")
  inspect(cs.row_gap, content="4")
  let l = @style.compute_layout(root, 100.0, 20.0)
  let b = l.find("b").unwrap()
  assert_true((b.x - 30.0).abs() < 0.01)
}

///|
test "fixture: aspect_ratio derives height from width" {
  let root = @style.LayoutSpec::new(
    "root",
    lr(@style.Style::new().flex_row().align(@style.Align::Start).size(width=200.0, height=200.0)),
    children=[fspec("box", @style.Style::new().width(40.0).aspect_ratio(2.0))],
  )
  let l = @style.compute_layout(root, 200.0, 200.0)
  let b = l.find("box").unwrap()
  assert_true((b.width - 40.0).abs() < 0.01)
  assert_true((b.height - 20.0).abs() < 0.01)
}
