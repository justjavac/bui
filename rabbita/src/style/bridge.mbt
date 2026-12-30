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
/// Converts a resolved `@style` `ComputedStyle` into a fresh `mizchi/css`
/// `@css_style.Style` (starting from `@css_style.Style::default()`) for
/// crater-layout. Never returns `None`: values that `@css_style.Style` cannot
/// represent are approximated or left at their default rather than failing.
///
/// Direct mappings:
/// - Dimensions (`Dim`): `Auto` -> `Dimension::Auto`, `Px(v)` ->
///   `Dimension::Length(v)` (pixels), `Percent(v)` -> `Dimension::Percent(v / 100.0)`
///   (converts `0..100` percentage points to `0.0..1.0` fraction, so `50.0` ->
///   `0.5`). Applied to `width`, `height`, `min_width`, `min_height`,
///   `max_width`, `max_height`, `margin`, `padding`, `border` widths, `flex_basis`
///   (`cs.basis`) and `inset` (`left`/`right`/`top`/`bottom`).
/// - Pixel lengths copied directly: `row_gap` and `column_gap` (always
///   `Dimension::Length`, never `Percent`), `font_size` (px) and `letter_spacing` (px).
/// - `line_height`: `cs.line_height` is a unitless multiplier of `font_size` in
///   `@style` (default `1.35`); converted to pixels as `cs.font_size * cs.line_height`
///   because `@css_style.Style.line_height` and crater-layout expect pixels
///   (crater uses positive `line_height` pixels directly and falls back to
///   `font_size` for `<= 0`). `@ui`'s own text layout uses `cs.font_size *
///   cs.line_height` too and gives `#text` leaves explicit `Px(laid.height)`
///   heights, so crater does not double-apply line height in `@ui` layout.
/// - Typography/paint copied verbatim: `font_weight` (numeric `Double`),
///   `font_family`, `color`, `opacity`, `text_align`, `white_space`,
///   `text_overflow`, `text_decoration_underline` (`cs.underline`).
/// - Flex/grid/position enums mapped 1:1 except `Justify::Start`/`End`,
///   `Align::Start`/`End` and `AlignContent::Start`/`End`, which map to
///   `FlexStart`/`FlexEnd` (while `AlignSelf::Start`/`End` map to
///   `AlignSelf::Start`/`End`).
///
/// Lossy or approximated mappings:
/// - `bg_paint`: `Solid(c)` sets `background_color` to `c`. Gradients set
///   `background_color` to the first stop's colour (`stops[0].color`), or
///   `Color::transparent()` when `stops` is empty; `background_image` is left at
///   its default (no image). Real gradient rendering belongs to `@ui`'s paint pass.
/// - `z_index`: `0` maps to `ZIndex::Auto`, any non-zero value maps to
///   `ZIndex::Value(z)` (so explicit `z-index: 0` and `auto` are conflated).
/// - `visible`: `true` -> `Visibility::Visible`, `false` -> `Visibility::Hidden`
///   (layout space is kept, unlike `Display::None`).
/// - `pointer_events`: `true` -> `PointerEvents::Auto`, `false` ->
///   `PointerEvents::None`.
/// - `border_style`: hardcoded to `Solid` on all four sides; `border_color` uses
///   `cs.border.color` on all four sides.
/// - Corner radii: `cs.corners4()` (explicit `cs.corners` if `Some`, otherwise
///   uniform `cs.border.radius`) written to `border_*_radius` fields in pixels.
/// - `box_shadows`: each `Shadow` maps to `BoxShadow::new(sh.inset, sh.x, sh.y,
///   sh.blur, sh.spread, colour)` with pixel offsets/blur/spread.
/// - `Color` channels and alpha are copied verbatim into `@values.Color`
///   (`r`, `g`, `b` `Int` expected `0..255`, `a` `Double` straight alpha `0..1`)
///   without clamping or premultiplying.
///
/// Known caveats and unmapped fields:
/// - Left at `@css_style.Style::default()` (not bridged from `ComputedStyle`):
///   `transform`, `clip_path` (`s.clip_path`), `background_image`, `italic` and
///   `text_transform` (`@css_style.Style` has no fields for italic or text
///   transform, so `cs.italic` and `cs.text_transform` are dropped), plus
///   `filter`, `backdrop`, `perspective`, `mix_blend_mode`, `transition` and
///   `animation`. `@ui` applies these in its own layout/paint pipeline.
///
/// Example:
/// ```mbt nocheck
/// let cs = resolve_root(
///   Style::new()
///     .flex_row()
///     .width_dim(Dim::pct(50.0))
///     .height(120.0)
///     .justify(Justify::SpaceBetween),
///   theme=Theme::light(),
/// )
/// let css = to_crater_style(cs)
/// ignore(css.width == @values.Dimension::Percent(0.5))
/// ignore(css.height == @values.Dimension::Length(120.0))
/// ignore(css.display == @values.Display::Flex)
/// ```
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
  s.line_height = cs.font_size * cs.line_height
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
/// An input node for `compute_layout`: a string identifier, a fully resolved
/// `ComputedStyle` and child `LayoutSpec` nodes in document order.
///
/// `LayoutSpec` is a pure description: construct `style` with `resolve` or
/// `resolve_root` before passing it in (a sparse `Style` patch must be resolved
/// first). `LayoutSpec` does not derive `Eq`; compare fields directly if needed.
pub(all) struct LayoutSpec {
  /// Node identifier string carried through crater layout and copied to the
  /// matching `LayoutBox.id`. Used by `LayoutBox::find`. Uniqueness is not
  /// enforced; use distinct IDs when looking nodes up by ID.
  id : String
  /// Fully resolved `ComputedStyle` for this node. Converted via
  /// `to_crater_style` during `compute_layout`, so `to_crater_style` mappings
  /// and approximations apply.
  style : ComputedStyle
  /// Child layout nodes in document order (empty array for leaf nodes).
  /// Result `LayoutBox.children` preserves this document order.
  children : Array[LayoutSpec]
}

///|
/// Creates a `LayoutSpec` node with identifier `id`, resolved `style` and
/// optional `children` (default `[]` when omitted).
///
/// Stores `style` and a provided `children` array as given (no deep copy).
/// `style` should already be resolved via `resolve` or `resolve_root`.
pub fn LayoutSpec::new(id : String, style : ComputedStyle, children? : Array[LayoutSpec]) -> LayoutSpec {
  { id, style, children: children.unwrap_or([]) }
}

///|
/// The result rectangle tree returned by `compute_layout`, mirroring the input
/// `LayoutSpec` tree node-for-node (including zero-sized boxes for
/// `Display::None` nodes).
///
/// Coordinates are in logical pixels, and each `LayoutBox` has the same `id`
/// and `children` structure as the corresponding `LayoutSpec`. `LayoutBox`
/// does not derive `Eq`; compare its fields individually.
pub(all) struct LayoutBox {
  /// Node identifier string copied from the corresponding `LayoutSpec.id`.
  id : String
  /// Computed x position in pixels relative to the parent layout box's origin
  /// (for children of normal flex/grid/block flow this includes the parent's
  /// border and padding offset). Root x is relative to the layout origin;
  /// `Position::Fixed` boxes are positioned by crater relative to the viewport.
  x : Double
  /// Computed y position in pixels relative to the parent layout box's origin
  /// (with the same parent border/padding and root/`Fixed` conventions as `x`).
  y : Double
  /// Computed outer border-box width in pixels produced by layout (includes
  /// padding and border; `0.0` for `Display::None` boxes).
  width : Double
  /// Computed outer border-box height in pixels produced by layout (includes
  /// padding and border; `0.0` for `Display::None` boxes).
  height : Double
  /// Laid-out child boxes in the same document order as `LayoutSpec.children`
  /// (crater flex layout restores original child order by DOM index even when
  /// flex `order` reorders visual positions).
  children : Array[LayoutBox]
}

///|
/// Computes layout for the `spec` tree inside a viewport of `width` x `height`
/// logical pixels using `mizchi/crater-layout` and returns the root `LayoutBox`
/// (whose subtree mirrors `spec`).
///
/// Each `LayoutSpec` node (and its children recursively) is converted with
/// `to_crater_style` into an `@tree.LayoutNode` keyed by `LayoutSpec.id`, placed
/// in a fresh `@tree.LayoutTree`, laid out via `calculate_layout(width, height)`,
/// and converted back to immutable `LayoutBox` values. `spec` is not modified,
/// and each call builds a fresh layout tree.
///
/// Units and result conventions:
/// - `width` and `height` are the viewport dimensions in pixels used as the
///   containing-block size for percentages (so `Dim::Percent(50.0)` resolves
///   against half the containing block width/height) and for root layout.
/// - Result `x`/`y` are offsets relative to the parent box origin (with parent
///   border/padding offsets included, and `Fixed` children positioned relative
///   to the viewport by crater); `width`/`height` are outer border-box sizes.
/// - `Display::None` nodes produce zero-sized `LayoutBox` entries rather than
///   disappearing from the tree, and `children` arrays stay in `LayoutSpec`
///   document order (flex `order` affects positions, not `children` order).
/// - Layout sees only what `to_crater_style` forwards: text transform, italic,
///   transforms, filters and clip paths are not applied by this bridge.
///
/// Example:
/// ```mbt nocheck
/// let root = LayoutSpec::new(
///   "root",
///   resolve_root(Style::new().flex_row().size(width=300.0, height=100.0)),
///   children=[
///     LayoutSpec::new(
///       "fixed",
///       resolve_root(Style::new().size(width=100.0, height=40.0)),
///     ),
///     LayoutSpec::new(
///       "grow",
///       resolve_root(Style::new().width(60.0).height(40.0).grow(1.0)),
///     ),
///   ],
/// )
/// let laid = compute_layout(root, 300.0, 100.0)
/// let grow_box = laid.find("grow")
/// let all_boxes = laid.flatten()
/// ignore(grow_box)
/// ignore(all_boxes.length())
/// ```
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
/// Searches this layout result subtree for a box with `box.id == id` (exact
/// string equality) and returns `Some(LayoutBox)` for the first match in
/// depth-first pre-order, or `None` if no box in the subtree has that `id`.
///
/// Pre-order visits `self` first, then each child subtree from left to right
/// (`children[0]` subtree before `children[1]`, etc.). Once a match is found,
/// further branches are not descended into (`found is None` guard), so if
/// `LayoutSpec` contained duplicate IDs the first node in pre-order wins. The
/// search covers `self` itself as well as descendants, so `root.find(root.id)`
/// returns `Some(root)`.
///
/// Example:
/// ```mbt nocheck
/// let cs = resolve_root(Style::new().size(width=50.0, height=20.0))
/// let spec = LayoutSpec::new("root", cs, children=[LayoutSpec::new("item", cs)])
/// let laid = compute_layout(spec, 100.0, 100.0)
/// let hit = laid.find("item")
/// let miss = laid.find("missing")
/// ignore(hit)
/// ignore(miss)
/// ```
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
/// Flattens this layout subtree into a newly allocated `Array[LayoutBox]` in
/// depth-first pre-order: `self` first, then each child's flattened subtree in
/// left-to-right `children` order (parent always precedes its descendants).
///
/// The result array is non-empty (`length() >= 1`, including `self` even for a
/// leaf box) and its length equals the total number of `LayoutBox` nodes in the
/// subtree. Boxes are copied by value into the result array; mutating the
/// returned array does not change the tree structure of `self`.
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
