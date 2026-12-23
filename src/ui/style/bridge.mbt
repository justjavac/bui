// Mapping `ComputedStyle` -> `mizchi/css/style.Style` and layout through
// `mizchi/crater-layout`.

///|
fn color_to_values(c : Color) -> @values.Color {
  { r: c.r, g: c.g, b: c.b, a: c.a }
}

///|
fn dim_to_css(d : Dim) -> @values.Dimension {
  match d {
    Auto => @values.Dimension::Auto
    Px(v) => @values.Dimension::Length(v)
    Percent(v) => @values.Dimension::Percent(v / 100.0)
  }
}

///|
fn edge_to_rect(e : Edge) -> @values.Rect[@values.Dimension] {
  {
    left: dim_to_css(e.left),
    right: dim_to_css(e.right),
    top: dim_to_css(e.top),
    bottom: dim_to_css(e.bottom),
  }
}

///|
fn display_to_css(d : Display) -> @values.Display {
  match d {
    Block => @values.Display::Block
    Inline => @values.Display::Inline
    InlineBlock => @values.Display::InlineBlock
    Flex => @values.Display::Flex
    InlineFlex => @values.Display::InlineFlex
    Grid => @values.Display::Grid
    InlineGrid => @values.Display::InlineGrid
    None => @values.Display::None
  }
}

///|
fn position_to_css(p : Position) -> @values.Position {
  match p {
    Static => @values.Position::Static
    Relative => @values.Position::Relative
    Absolute => @values.Position::Absolute
    Fixed => @values.Position::Fixed
  }
}

///|
fn direction_to_css(d : Direction) -> @values.FlexDirection {
  match d {
    Row => @values.FlexDirection::Row
    Column => @values.FlexDirection::Column
    RowReverse => @values.FlexDirection::RowReverse
    ColumnReverse => @values.FlexDirection::ColumnReverse
  }
}

///|
fn wrap_to_css(w : Wrap) -> @values.FlexWrap {
  match w {
    NoWrap => @values.FlexWrap::NoWrap
    Wrap => @values.FlexWrap::Wrap
    WrapReverse => @values.FlexWrap::WrapReverse
  }
}

///|
fn justify_to_alignment(j : Justify) -> @values.Alignment {
  match j {
    Start => @values.Alignment::FlexStart
    End => @values.Alignment::FlexEnd
    Center => @values.Alignment::Center
    SpaceBetween => @values.Alignment::SpaceBetween
    SpaceAround => @values.Alignment::SpaceAround
    SpaceEvenly => @values.Alignment::SpaceEvenly
  }
}

///|
fn align_to_alignment(a : Align) -> @values.Alignment {
  match a {
    Start => @values.Alignment::FlexStart
    End => @values.Alignment::FlexEnd
    Center => @values.Alignment::Center
    Stretch => @values.Alignment::Stretch
    Baseline => @values.Alignment::Baseline
  }
}

///|
fn align_content_to_alignment(a : AlignContent) -> @values.Alignment {
  match a {
    Start => @values.Alignment::FlexStart
    End => @values.Alignment::FlexEnd
    Center => @values.Alignment::Center
    Stretch => @values.Alignment::Stretch
    SpaceBetween => @values.Alignment::SpaceBetween
    SpaceAround => @values.Alignment::SpaceAround
    SpaceEvenly => @values.Alignment::SpaceEvenly
  }
}

///|
fn align_self_to_css(a : AlignSelf) -> @values.AlignSelf {
  match a {
    Auto => @values.AlignSelf::Auto
    Start => @values.AlignSelf::Start
    End => @values.AlignSelf::End
    Center => @values.AlignSelf::Center
    Stretch => @values.AlignSelf::Stretch
    Baseline => @values.AlignSelf::Baseline
  }
}

///|
fn overflow_to_css(o : Overflow) -> @values.Overflow {
  match o {
    Visible => @values.Overflow::Visible
    Hidden => @values.Overflow::Hidden
    Clip => @values.Overflow::Clip
    Scroll => @values.Overflow::Scroll
    Auto => @values.Overflow::Auto
  }
}

///|
fn box_sizing_to_css(b : BoxSizing) -> @values.BoxSizing {
  match b {
    ContentBox => @values.BoxSizing::ContentBox
    BorderBox => @values.BoxSizing::BorderBox
  }
}

///|
fn text_align_to_css(a : TextAlign) -> @css_style.TextAlign {
  match a {
    Left => @css_style.TextAlign::Left
    Center => @css_style.TextAlign::Center
    Right => @css_style.TextAlign::Right
    Justify => @css_style.TextAlign::Justify
  }
}

///|
fn white_space_to_css(w : WhiteSpace) -> @css_style.WhiteSpace {
  match w {
    Normal => @css_style.WhiteSpace::Normal
    NoWrap => @css_style.WhiteSpace::Nowrap
    Pre => @css_style.WhiteSpace::Pre
    PreWrap => @css_style.WhiteSpace::PreWrap
  }
}

///|
fn text_overflow_to_css(o : TextOverflow) -> @css_style.TextOverflow {
  match o {
    Clip => @css_style.TextOverflow::Clip
    Ellipsis => @css_style.TextOverflow::Ellipsis
  }
}

///|
fn track_to_css(t : GridTrack) -> @values.TrackSizingFunction {
  match t {
    Px(v) => @values.TrackSizingFunction::Length(v)
    Percent(v) => @values.TrackSizingFunction::Percent(v / 100.0)
    Fr(v) => @values.TrackSizingFunction::Fr(v)
    Auto => @values.TrackSizingFunction::Auto
    MinContent => @values.TrackSizingFunction::MinContent
    MaxContent => @values.TrackSizingFunction::MaxContent
  }
}

///|
fn tracks_to_css(ts : Array[GridTrack]) -> Array[@values.TrackSizingFunction] {
  ts.map(track_to_css)
}

///|
fn grid_line_to_css(p : GridPlacement) -> @values.GridLine {
  match p {
    Auto => { start: @values.GridPlacement::Auto, end: @values.GridPlacement::Auto }
    Start(i) =>
      { start: @values.GridPlacement::Line(i), end: @values.GridPlacement::Auto }
    Span(n) =>
      { start: @values.GridPlacement::Span(n), end: @values.GridPlacement::Auto }
    StartSpan(s, n) =>
      { start: @values.GridPlacement::Line(s), end: @values.GridPlacement::Span(n) }
  }
}

///|
/// Converts a computed style to the crater/css `Style` consumed by the layout
/// engine. Every field is written explicitly (no reliance on matching defaults).
pub fn to_crater_style(cs : ComputedStyle) -> @css_style.Style {
  let s = @css_style.Style::default()
  s.display = display_to_css(cs.display)
  s.position = position_to_css(cs.position)
  s.box_sizing = box_sizing_to_css(cs.box_sizing)
  s.overflow_x = overflow_to_css(cs.overflow_x)
  s.overflow_y = overflow_to_css(cs.overflow_y)
  s.width = dim_to_css(cs.width)
  s.height = dim_to_css(cs.height)
  s.min_width = dim_to_css(cs.min_width)
  s.min_height = dim_to_css(cs.min_height)
  s.max_width = dim_to_css(cs.max_width)
  s.max_height = dim_to_css(cs.max_height)
  s.margin = edge_to_rect(cs.margin)
  s.padding = edge_to_rect(cs.padding)
  s.border = edge_to_rect(cs.border.width)
  s.border_color = {
    left: color_to_values(cs.border.color),
    right: color_to_values(cs.border.color),
    top: color_to_values(cs.border.color),
    bottom: color_to_values(cs.border.color),
  }
  s.border_style = {
    left: @css_style.BorderStyle::Solid,
    right: @css_style.BorderStyle::Solid,
    top: @css_style.BorderStyle::Solid,
    bottom: @css_style.BorderStyle::Solid,
  }
  s.flex_direction = direction_to_css(cs.direction)
  s.flex_wrap = wrap_to_css(cs.wrap)
  s.justify_content = justify_to_alignment(cs.justify)
  s.align_items = align_to_alignment(cs.align)
  s.align_content = align_content_to_alignment(cs.align_content)
  s.align_self = align_self_to_css(cs.align_self)
  s.flex_grow = cs.grow
  s.flex_shrink = cs.shrink
  s.flex_basis = dim_to_css(cs.basis)
  s.order = cs.order
  s.row_gap = @values.Dimension::Length(cs.row_gap)
  s.column_gap = @values.Dimension::Length(cs.column_gap)
  s.aspect_ratio = match cs.aspect_ratio {
    Some(v) => Some(v)
    None => None
  }
  s.inset = {
    left: dim_to_css(cs.left),
    right: dim_to_css(cs.right),
    top: dim_to_css(cs.top),
    bottom: dim_to_css(cs.bottom),
  }
  s.grid_template_columns = tracks_to_css(cs.grid_template_columns)
  s.grid_template_rows = tracks_to_css(cs.grid_template_rows)
  s.grid_auto_columns = tracks_to_css(cs.grid_auto_columns)
  s.grid_auto_rows = tracks_to_css(cs.grid_auto_rows)
  s.grid_column = grid_line_to_css(cs.grid_column)
  s.grid_row = grid_line_to_css(cs.grid_row)
  s.visibility = if cs.visible {
    @css_style.Visibility::Visible
  } else {
    @css_style.Visibility::Hidden
  }
  s.pointer_events = if cs.pointer_events {
    @css_style.PointerEvents::Auto
  } else {
    @css_style.PointerEvents::None
  }
  s.z_index = if cs.z_index == 0 {
    @css_style.ZIndex::Auto
  } else {
    @css_style.ZIndex::Value(cs.z_index)
  }
  s.opacity = cs.opacity
  s.color = color_to_values(cs.color)
  s.background_color = match cs.bg_paint {
    Solid(c) => color_to_values(c)
    LinearGradient(_, stops) =>
      if stops.length() > 0 {
        color_to_values(stops[0].color)
      } else {
        color_to_values(Color::transparent())
      }
    RadialGradient(_, _, _, stops) =>
      if stops.length() > 0 {
        color_to_values(stops[0].color)
      } else {
        color_to_values(Color::transparent())
      }
  }
  s.box_shadows = cs.shadow.map(fn(sh : Shadow) -> @css_style.BoxShadow {
    @css_style.BoxShadow::new(
      sh.inset,
      sh.x,
      sh.y,
      sh.blur,
      sh.spread,
      color_to_values(sh.color),
    )
  })
  s.font_size = cs.font_size
  s.font_weight = cs.font_weight
  s.font_family = cs.font_family
  s.line_height = cs.line_height
  s.text_align = text_align_to_css(cs.text_align)
  s.white_space = white_space_to_css(cs.white_space)
  s.text_overflow = text_overflow_to_css(cs.text_overflow)
  s.text_decoration_underline = cs.underline
  s.letter_spacing = cs.letter_spacing
  let csr = cs.corners4()
  s.border_top_left_radius = csr.top_left
  s.border_top_right_radius = csr.top_right
  s.border_bottom_left_radius = csr.bottom_left
  s.border_bottom_right_radius = csr.bottom_right
  s
}

// ---- Layout ----------------------------------------------------------------

///|
/// A layout input node: an id, its computed style and its children.
pub(all) struct LayoutSpec {
  /// Node identifier carried through layout and used to find matching `LayoutBox`
  /// nodes.
  id : String
  /// Fully resolved `ComputedStyle` for this node (converted via
  /// `to_crater_style` ).
  style : ComputedStyle
  /// Child layout nodes in document order.
  children : Array[LayoutSpec]
}

///|
/// Creates a `LayoutSpec` node with identifier `id` , resolved `style` and
/// optional `children` (defaults to an empty array).
pub fn LayoutSpec::new(id : String, style : ComputedStyle, children? : Array[LayoutSpec]) -> LayoutSpec {
  { id, style, children: children.unwrap_or([]) }
}

///|
/// The resulting rectangle tree mirroring `LayoutSpec`.
pub(all) struct LayoutBox {
  /// Node identifier copied from `LayoutSpec::id` .
  id : String
  /// Computed x position in pixels relative to the parent layout box.
  x : Double
  /// Computed y position in pixels relative to the parent layout box.
  y : Double
  /// Computed outer width in pixels produced by layout.
  width : Double
  /// Computed outer height in pixels produced by layout.
  height : Double
  /// Laid-out child boxes in the same order as `LayoutSpec::children` .
  children : Array[LayoutBox]
}

///|
/// Computes layout for `spec` in a `width` x `height` viewport.
pub fn compute_layout(spec : LayoutSpec, width : Double, height : Double) -> LayoutBox {
  let root = build_layout_node(spec)
  let tree = @tree.LayoutTree::new(root, width, height)
  let layout = tree.calculate_layout(width, height)
  box_of_layout(layout)
}

///|
fn build_layout_node(spec : LayoutSpec) -> @tree.LayoutNode {
  let kids = spec.children.map(build_layout_node)
  @tree.LayoutNode::new(spec.id, to_crater_style(spec.style), kids)
}

///|
fn box_of_layout(l : @crater_core.Layout) -> LayoutBox {
  {
    id: l.id,
    x: l.x,
    y: l.y,
    width: l.width,
    height: l.height,
    children: l.children.map(box_of_layout),
  }
}

///|
/// Finds a node by id in a layout result.
pub fn LayoutBox::find(self : LayoutBox, id : String) -> LayoutBox? {
  if self.id == id {
    Some(self)
  } else {
    let mut found : LayoutBox? = None
    for i = 0; i < self.children.length(); i = i + 1 {
      if found is None {
        found = self.children[i].find(id)
      }
    }
    found
  }
}

///|
/// Depth-first flattening of the layout boxes.
pub fn LayoutBox::flatten(self : LayoutBox) -> Array[LayoutBox] {
  let out : Array[LayoutBox] = [self]
  for i = 0; i < self.children.length(); i = i + 1 {
    let sub = self.children[i].flatten()
    for j = 0; j < sub.length(); j = j + 1 {
      out.push(sub[j])
    }
  }
  out
}
