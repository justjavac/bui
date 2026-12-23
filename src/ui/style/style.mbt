// `Style`: the sparse, immutable author-facing style patch and its builder.

///|
/// A sparse style patch: every field is `None` until set by a builder method.
/// `merge` is right-biased (`pick(next.x, self.x)`), so unset fields inherit and
/// explicit resets such as `.padding(Edge::zero())` or `.opacity(0.0)` are
/// representable.
#derive(Eq)
pub(all) struct Style {
  /// Display mode patch (`Block`, `Flex` , `None` , etc.); `None` leaves
  /// `display` unset.
  display : Display?
  /// Positioning scheme patch (`Static`, `Relative` , `Absolute` , `Fixed` ).
  position : Position?
  /// Stacking order patch; `0` maps to `z-index: auto` in the crater bridge.
  z_index : Int?
  /// Horizontal overflow behaviour patch.
  overflow_x : Overflow?
  /// Vertical overflow behaviour patch.
  overflow_y : Overflow?
  /// Visibility patch (`false` = `visibility: hidden` , keeps layout space).
  visible : Bool?
  /// Pointer hit-testing patch (`false` = `pointer-events: none` ).
  pointer_events : Bool?
  /// Width patch (`Dim::Px` pixels, `Dim::Percent` `0..100` or `Dim::Auto` ).
  width : Dim?
  /// Height patch (`Dim::Px` pixels, `Dim::Percent` `0..100` or `Dim::Auto` ).
  height : Dim?
  /// Minimum width constraint patch (`Dim`).
  min_width : Dim?
  /// Minimum height constraint patch (`Dim`).
  min_height : Dim?
  /// Maximum width constraint patch (`Dim`).
  max_width : Dim?
  /// Maximum height constraint patch (`Dim`).
  max_height : Dim?
  /// Inner padding per side patch (`Edge`).
  padding : Edge?
  /// Outer margin per side patch (`Edge`).
  margin : Edge?
  /// `box-sizing` patch (`ContentBox` or `BorderBox` ).
  box_sizing : BoxSizing?
  /// Aspect ratio patch (`width / height`); `Some(v)` sets the ratio (`None`
  /// leaves patch unset).
  aspect_ratio : Double?
  /// Flex main-axis direction patch (`Row`, `Column` , etc.).
  direction : Direction?
  /// Flex wrap behaviour patch.
  wrap : Wrap?
  /// Main-axis `justify-content` patch.
  justify : Justify?
  /// Cross-axis `align-items` patch.
  align : Align?
  /// Cross-axis `align-content` patch for wrapped lines / tracks.
  align_content : AlignContent?
  /// Per-item `align-self` patch.
  align_self : AlignSelf?
  /// Row gap patch in pixels between flex/grid rows.
  row_gap : Double?
  /// Column gap patch in pixels between flex/grid columns.
  column_gap : Double?
  /// Flex `grow` factor patch.
  grow : Double?
  /// Flex `shrink` factor patch.
  shrink : Double?
  /// Flex `basis` patch (`Dim`).
  basis : Dim?
  /// Flex/grid item `order` patch.
  order : Int?
  /// Explicit grid column tracks patch.
  grid_template_columns : Array[GridTrack]?
  /// Explicit grid row tracks patch.
  grid_template_rows : Array[GridTrack]?
  /// Implicit grid row sizing tracks patch.
  grid_auto_rows : Array[GridTrack]?
  /// Implicit grid column sizing tracks patch.
  grid_auto_columns : Array[GridTrack]?
  /// Grid column placement patch (`GridPlacement`).
  grid_column : GridPlacement?
  /// Grid row placement patch (`GridPlacement`).
  grid_row : GridPlacement?
  /// `top` inset patch (`Dim`).
  top : Dim?
  /// `right` inset patch (`Dim`).
  right : Dim?
  /// `bottom` inset patch (`Dim`).
  bottom : Dim?
  /// `left` inset patch (`Dim`).
  left : Dim?
  /// Background `Paint` patch (solid or gradient); resolves to
  /// `ComputedStyle::bg_paint` .
  bg : Paint?
  /// Opacity patch in `0..1` (`1.0` opaque, `0.0` transparent).
  opacity : Double?
  /// `Border` patch (per-side `width` `Edge` , `color` , uniform `radius` px).
  border : Border?
  /// Uniform radius patch in pixels; on apply also sets `border.radius` and
  /// uniform `corners` .
  radius : Double?
  /// Box shadow list patch (`Array[Shadow]` replaces previous list on apply).
  shadow : Array[Shadow]?
  /// Text foreground colour patch (inherited).
  color : Color?
  /// Font size patch in pixels (inherited).
  font_size : Double?
  /// Numeric font weight patch (`400.0` normal, `700.0` bold; inherited).
  font_weight : Double?
  /// Font family name patch (`""` = runtime default font; inherited).
  font_family : String?
  /// Italic text flag patch (inherited).
  italic : Bool?
  /// Underline flag patch (inherited).
  underline : Bool?
  /// Unitless line-height multiplier patch (`font_size * v` px; inherited).
  line_height : Double?
  /// Extra inter-character spacing patch in pixels (inherited).
  letter_spacing : Double?
  /// Text alignment patch (inherited).
  text_align : TextAlign?
  /// Whitespace handling patch (inherited).
  white_space : WhiteSpace?
  /// Text overflow truncation patch (inherited).
  text_overflow : TextOverflow?
  /// Text case transform patch (inherited; ASCII case mapping).
  text_transform : TextTransform?
  /// Overlay `Style` applied when `StateFlags.hover` is set.
  hover : Style?
  /// Overlay `Style` applied when `StateFlags.active` is set (after `hover` ).
  active : Style?
  /// Overlay `Style` applied when `StateFlags.focus` is set (after `active` ).
  focus : Style?
  /// Overlay `Style` applied when `StateFlags.disabled` is set (last).
  disabled : Style?
  /// Transition declarations patch (`Array[Transition]`).
  transition : Array[Transition]?
  /// Keyframe animation declarations patch (`Array[Animation]`).
  animation : Array[Animation]?
  /// Transform function list patch (paint/hit-test only; does not affect layout).
  transform : Transform?
  /// `filter` function list patch applied to an offscreen layer of the element.
  filter : Array[Filter]?
  /// Explicit per-corner radii patch (`Corners` in pixels; overrides uniform
  /// `radius` for corners).
  corners : Corners?
  /// `transform-origin` pivot patch (`Origin`); default on resolve is `50% 50%` .
  transform_origin : Origin?
  /// 3D perspective depth patch in pixels for children's transforms (`Some(d)`
  /// sets it).
  perspective : Double?
  /// `clip-path` shape patch (`ClipPath`) applied to element and subtree.
  clip_path : ClipPath?
  /// `mix-blend-mode` compositing mode patch.
  mix_blend_mode : MixBlendMode?
  /// `backdrop-filter` function list patch filtering pixels behind the element
  /// box.
  backdrop : Array[Filter]?
}

///|
/// Creates an empty `Style` patch with every field and state overlay set to
/// `None` .
///
/// ```mbt nocheck
/// let card = Style::new()
///   .flex_col()
///   .padding_all(12.0)
///   .radius(8.0)
///   .bg(Color::rgb(49, 50, 68))
///   .hover(Style::new().opacity(0.9))
/// ```
pub fn Style::new() -> Style {
  {
    display: None,
    position: None,
    z_index: None,
    overflow_x: None,
    overflow_y: None,
    visible: None,
    pointer_events: None,
    width: None,
    height: None,
    min_width: None,
    min_height: None,
    max_width: None,
    max_height: None,
    padding: None,
    margin: None,
    box_sizing: None,
    aspect_ratio: None,
    direction: None,
    wrap: None,
    justify: None,
    align: None,
    align_content: None,
    align_self: None,
    row_gap: None,
    column_gap: None,
    grow: None,
    shrink: None,
    basis: None,
    order: None,
    grid_template_columns: None,
    grid_template_rows: None,
    grid_auto_rows: None,
    grid_auto_columns: None,
    grid_column: None,
    grid_row: None,
    top: None,
    right: None,
    bottom: None,
    left: None,
    bg: None,
    opacity: None,
    border: None,
    radius: None,
    shadow: None,
    color: None,
    font_size: None,
    font_weight: None,
    font_family: None,
    italic: None,
    underline: None,
    line_height: None,
    letter_spacing: None,
    text_align: None,
    white_space: None,
    text_overflow: None,
    text_transform: None,
    hover: None,
    active: None,
    focus: None,
    disabled: None,
    transition: None,
    animation: None,
    transform: None,
    filter: None,
    corners: None,
    transform_origin: None,
    perspective: None,
    clip_path: None,
    mix_blend_mode: None,
    backdrop: None,
  }
}

///|
/// Alias for `Style::new()` : an empty sparse style patch with no fields set.
pub fn Style::default() -> Style {
  Style::new()
}

///|
fn[A] pick(a : A?, b : A?) -> A? {
  match a {
    Some(_) => a
    None => b
  }
}

///|
/// Right-biased merge: fields set in `other` override `self`.
pub fn Style::merge(self : Style, other : Style) -> Style {
  {
    display: pick(other.display, self.display),
    position: pick(other.position, self.position),
    z_index: pick(other.z_index, self.z_index),
    overflow_x: pick(other.overflow_x, self.overflow_x),
    overflow_y: pick(other.overflow_y, self.overflow_y),
    visible: pick(other.visible, self.visible),
    pointer_events: pick(other.pointer_events, self.pointer_events),
    width: pick(other.width, self.width),
    height: pick(other.height, self.height),
    min_width: pick(other.min_width, self.min_width),
    min_height: pick(other.min_height, self.min_height),
    max_width: pick(other.max_width, self.max_width),
    max_height: pick(other.max_height, self.max_height),
    padding: pick(other.padding, self.padding),
    margin: pick(other.margin, self.margin),
    box_sizing: pick(other.box_sizing, self.box_sizing),
    aspect_ratio: pick(other.aspect_ratio, self.aspect_ratio),
    direction: pick(other.direction, self.direction),
    wrap: pick(other.wrap, self.wrap),
    justify: pick(other.justify, self.justify),
    align: pick(other.align, self.align),
    align_content: pick(other.align_content, self.align_content),
    align_self: pick(other.align_self, self.align_self),
    row_gap: pick(other.row_gap, self.row_gap),
    column_gap: pick(other.column_gap, self.column_gap),
    grow: pick(other.grow, self.grow),
    shrink: pick(other.shrink, self.shrink),
    basis: pick(other.basis, self.basis),
    order: pick(other.order, self.order),
    grid_template_columns: pick(other.grid_template_columns, self.grid_template_columns),
    grid_template_rows: pick(other.grid_template_rows, self.grid_template_rows),
    grid_auto_rows: pick(other.grid_auto_rows, self.grid_auto_rows),
    grid_auto_columns: pick(other.grid_auto_columns, self.grid_auto_columns),
    grid_column: pick(other.grid_column, self.grid_column),
    grid_row: pick(other.grid_row, self.grid_row),
    top: pick(other.top, self.top),
    right: pick(other.right, self.right),
    bottom: pick(other.bottom, self.bottom),
    left: pick(other.left, self.left),
    bg: pick(other.bg, self.bg),
    opacity: pick(other.opacity, self.opacity),
    border: pick(other.border, self.border),
    radius: pick(other.radius, self.radius),
    shadow: pick(other.shadow, self.shadow),
    color: pick(other.color, self.color),
    font_size: pick(other.font_size, self.font_size),
    font_weight: pick(other.font_weight, self.font_weight),
    font_family: pick(other.font_family, self.font_family),
    italic: pick(other.italic, self.italic),
    underline: pick(other.underline, self.underline),
    line_height: pick(other.line_height, self.line_height),
    letter_spacing: pick(other.letter_spacing, self.letter_spacing),
    text_align: pick(other.text_align, self.text_align),
    white_space: pick(other.white_space, self.white_space),
    text_overflow: pick(other.text_overflow, self.text_overflow),
    text_transform: pick(other.text_transform, self.text_transform),
    hover: merge_opt(self.hover, other.hover),
    active: merge_opt(self.active, other.active),
    focus: merge_opt(self.focus, other.focus),
    disabled: merge_opt(self.disabled, other.disabled),
    transition: pick(other.transition, self.transition),
    animation: pick(other.animation, self.animation),
    transform: pick(other.transform, self.transform),
    filter: pick(other.filter, self.filter),
    corners: pick(other.corners, self.corners),
    transform_origin: pick(other.transform_origin, self.transform_origin),
    perspective: pick(other.perspective, self.perspective),
    clip_path: pick(other.clip_path, self.clip_path),
    mix_blend_mode: pick(other.mix_blend_mode, self.mix_blend_mode),
    backdrop: pick(other.backdrop, self.backdrop),
  }
}

///|
fn merge_opt(a : Style?, b : Style?) -> Style? {
  match (a, b) {
    (Some(x), Some(y)) => Some(x.merge(y))
    (Some(x), None) => Some(x)
    (None, Some(y)) => Some(y)
    (None, None) => None
  }
}

///|
/// Applies `patch` on top of `self` only when `cond` is true.
pub fn Style::when(self : Style, cond : Bool, patch : Style) -> Style {
  if cond {
    self.merge(patch)
  } else {
    self
  }
}

// ---- Display / position / overflow -----------------------------------------

///|
/// Sets `display` to `Block` (block-level box).
pub fn Style::block(self : Style) -> Style {
  { ..self, display: Some(Block) }
}

///|
/// Sets `display` to `InlineBlock` (inline-level block container).
pub fn Style::inline_block(self : Style) -> Style {
  { ..self, display: Some(InlineBlock) }
}

///|
/// Sets `display` to `Flex` (block-level flex container).
pub fn Style::flex(self : Style) -> Style {
  { ..self, display: Some(Flex) }
}

///|
/// Sets `display` to `InlineFlex` (inline-level flex container).
pub fn Style::inline_flex(self : Style) -> Style {
  { ..self, display: Some(InlineFlex) }
}

///|
/// Sets `display` to `Grid` (block-level grid container).
pub fn Style::grid(self : Style) -> Style {
  { ..self, display: Some(Grid) }
}

///|
/// Sets `display` to `InlineGrid` (inline-level grid container).
pub fn Style::inline_grid(self : Style) -> Style {
  { ..self, display: Some(InlineGrid) }
}

///|
/// Sets `display` to `None` , removing the element from layout entirely (unlike
/// `.visible(false)` , which hides without removing layout space).
pub fn Style::display_none(self : Style) -> Style {
  { ..self, display: Some(None) }
}

///|
/// Sets `display` to the explicit `Display` value `d` .
pub fn Style::display(self : Style, d : Display) -> Style {
  { ..self, display: Some(d) }
}

///|
/// Sets `position` to `Static` (normal flow; trailing underscore avoids
/// keyword).
pub fn Style::static_(self : Style) -> Style {
  { ..self, position: Some(Static) }
}

///|
/// Sets `position` to `Relative` (offset from normal-flow position).
pub fn Style::relative(self : Style) -> Style {
  { ..self, position: Some(Relative) }
}

///|
/// Sets `position` to `Absolute` (relative to containing block, out of normal
/// flow).
pub fn Style::absolute(self : Style) -> Style {
  { ..self, position: Some(Absolute) }
}

///|
/// Sets `position` to `Fixed` (relative to viewport, out of normal flow).
pub fn Style::fixed(self : Style) -> Style {
  { ..self, position: Some(Fixed) }
}

///|
/// Sets `position` to the explicit `Position` value `p` .
pub fn Style::position(self : Style, p : Position) -> Style {
  { ..self, position: Some(p) }
}

///|
/// Sets stacking `z_index` to `v` (`0` maps to `z-index: auto` in
/// `to_crater_style` ).
pub fn Style::z_index(self : Style, v : Int) -> Style {
  { ..self, z_index: Some(v) }
}

///|
/// Sets both `overflow_x` and `overflow_y` to `o` .
pub fn Style::overflow(self : Style, o : Overflow) -> Style {
  { ..self, overflow_x: Some(o), overflow_y: Some(o) }
}

///|
/// Sets `overflow_x` to `x` and `overflow_y` to `y` independently.
pub fn Style::overflow_xy(self : Style, x : Overflow, y : Overflow) -> Style {
  { ..self, overflow_x: Some(x), overflow_y: Some(y) }
}

///|
/// Sets `visible` to `v` . `false` hides painting and hit testing (`visibility:
/// hidden`) while keeping layout space; `true` shows the element.
pub fn Style::visible(self : Style, v : Bool) -> Style {
  { ..self, visible: Some(v) }
}

///|
/// Sets `pointer_events` to `v` ; `false` ignores the element in pointer hit
/// tests (`pointer-events: none`).
pub fn Style::pointer_events(self : Style, v : Bool) -> Style {
  { ..self, pointer_events: Some(v) }
}

// ---- Box model -------------------------------------------------------------

///|
/// Sets `width` to a fixed pixel length `Dim::Px(v)` (`v` in pixels). Use
/// `.width_dim` for `%` or `Auto` .
pub fn Style::width(self : Style, v : Double) -> Style {
  { ..self, width: Some(Dim::Px(v)) }
}

///|
/// Sets `width` to any `Dim` (`Px` pixels, `Percent` in `0..100` units, or
/// `Auto` ).
pub fn Style::width_dim(self : Style, d : Dim) -> Style {
  { ..self, width: Some(d) }
}

///|
/// Sets `height` to a fixed pixel length `Dim::Px(v)` (`v` in pixels).
pub fn Style::height(self : Style, v : Double) -> Style {
  { ..self, height: Some(Dim::Px(v)) }
}

///|
/// Sets `height` to any `Dim` (`Px` pixels, `Percent` in `0..100` units, or
/// `Auto` ).
pub fn Style::height_dim(self : Style, d : Dim) -> Style {
  { ..self, height: Some(d) }
}

///|
/// Sets `width` and/or `height` to pixel values (`Dim::Px`). An omitted
/// optional argument leaves that dimension's current patch value on `self`
/// unchanged (it does not clear it to `None` ).
pub fn Style::size(self : Style, width? : Double, height? : Double) -> Style {
  {
    ..self,
    width: match width {
      Some(v) => Some(Dim::Px(v))
      None => self.width
    },
    height: match height {
      Some(v) => Some(Dim::Px(v))
      None => self.height
    },
  }
}

///|
/// Sets `min_width` to `Dim::Px(v)` pixels.
pub fn Style::min_width(self : Style, v : Double) -> Style {
  { ..self, min_width: Some(Dim::Px(v)) }
}

///|
/// Sets `min_height` to `Dim::Px(v)` pixels.
pub fn Style::min_height(self : Style, v : Double) -> Style {
  { ..self, min_height: Some(Dim::Px(v)) }
}

///|
/// Sets `max_width` to `Dim::Px(v)` pixels.
pub fn Style::max_width(self : Style, v : Double) -> Style {
  { ..self, max_width: Some(Dim::Px(v)) }
}

///|
/// Sets `max_height` to `Dim::Px(v)` pixels.
pub fn Style::max_height(self : Style, v : Double) -> Style {
  { ..self, max_height: Some(Dim::Px(v)) }
}

///|
/// Sets inner `padding` to `Edge` `e` (typically `Dim::Px` pixel values per
/// side).
pub fn Style::padding(self : Style, e : Edge) -> Style {
  { ..self, padding: Some(e) }
}

///|
/// Sets inner `padding` to `v` pixels on all four sides (`Edge::all(v)`).
pub fn Style::padding_all(self : Style, v : Double) -> Style {
  { ..self, padding: Some(Edge::all(v)) }
}

///|
/// Sets outer `margin` to `Edge` `e` (`Dim::Px` pixels or `Dim::Percent`
/// `0..100` ).
pub fn Style::margin(self : Style, e : Edge) -> Style {
  { ..self, margin: Some(e) }
}

///|
/// Sets outer `margin` to `v` pixels on all four sides (`Edge::all(v)`).
pub fn Style::margin_all(self : Style, v : Double) -> Style {
  { ..self, margin: Some(Edge::all(v)) }
}

///|
/// Sets `box_sizing` to `v` (`ContentBox` or `BorderBox` ).
pub fn Style::box_sizing(self : Style, v : BoxSizing) -> Style {
  { ..self, box_sizing: Some(v) }
}

///|
/// Sets `box_sizing` to `BorderBox` so `width` /`height` include padding and
/// border.
pub fn Style::border_box(self : Style) -> Style {
  { ..self, box_sizing: Some(BorderBox) }
}

///|
/// Sets preferred `aspect_ratio` (`width / height` ratio, e.g. `16.0 / 9.0` )
/// to `v` .
pub fn Style::aspect_ratio(self : Style, v : Double) -> Style {
  { ..self, aspect_ratio: Some(v) }
}

// ---- Flex / grid -----------------------------------------------------------

///|
/// Shorthand setting `display` to `Flex` and `direction` to `Row` (horizontal
/// main axis).
pub fn Style::flex_row(self : Style) -> Style {
  { ..self, display: Some(Flex), direction: Some(Row) }
}

///|
/// Shorthand setting `display` to `Flex` and `direction` to `Column` (vertical
/// main axis).
pub fn Style::flex_col(self : Style) -> Style {
  { ..self, display: Some(Flex), direction: Some(Column) }
}

///|
/// Shorthand setting `display` to `Flex` and `direction` to `RowReverse` .
pub fn Style::flex_row_reverse(self : Style) -> Style {
  { ..self, display: Some(Flex), direction: Some(RowReverse) }
}

///|
/// Shorthand setting `display` to `Flex` and `direction` to `ColumnReverse` .
pub fn Style::flex_col_reverse(self : Style) -> Style {
  { ..self, display: Some(Flex), direction: Some(ColumnReverse) }
}

///|
/// Sets flex main-axis `direction` to `d` without changing `display` .
pub fn Style::direction(self : Style, d : Direction) -> Style {
  { ..self, direction: Some(d) }
}

///|
/// Sets flex line wrapping `wrap` to `w` (`NoWrap`, `Wrap` or `WrapReverse` ).
pub fn Style::flex_wrap(self : Style, w : Wrap) -> Style {
  { ..self, wrap: Some(w) }
}

///|
/// Sets `wrap` to `Wrap` , allowing flex items to wrap onto multiple lines.
pub fn Style::wrap(self : Style) -> Style {
  { ..self, wrap: Some(Wrap) }
}

///|
/// Sets main-axis alignment `justify` (`justify-content`) to `j` .
pub fn Style::justify(self : Style, j : Justify) -> Style {
  { ..self, justify: Some(j) }
}

///|
/// Sets cross-axis alignment `align` (`align-items`) to `a` .
pub fn Style::align(self : Style, a : Align) -> Style {
  { ..self, align: Some(a) }
}

///|
/// Sets cross-axis line/track distribution `align_content` to `a` .
pub fn Style::align_content(self : Style, a : AlignContent) -> Style {
  { ..self, align_content: Some(a) }
}

///|
/// Sets per-item cross-axis override `align_self` to `a` .
pub fn Style::align_self(self : Style, a : AlignSelf) -> Style {
  { ..self, align_self: Some(a) }
}

///|
/// Sets the column gap (`x` axis) and row gap (`y` axis).
pub fn Style::gap_xy(self : Style, x : Double, y : Double) -> Style {
  { ..self, column_gap: Some(x), row_gap: Some(y) }
}

///|
/// Sets both row and column gap.
pub fn Style::gap(self : Style, v : Double) -> Style {
  { ..self, column_gap: Some(v), row_gap: Some(v) }
}

///|
/// Sets `row_gap` (vertical gap between rows) to `v` pixels.
pub fn Style::row_gap(self : Style, v : Double) -> Style {
  { ..self, row_gap: Some(v) }
}

///|
/// Sets `column_gap` (horizontal gap between columns) to `v` pixels.
pub fn Style::column_gap(self : Style, v : Double) -> Style {
  { ..self, column_gap: Some(v) }
}

///|
/// Sets flex `grow` factor to `v` (share of leftover main-axis space; `0.0`
/// disables growing).
pub fn Style::grow(self : Style, v : Double) -> Style {
  { ..self, grow: Some(v) }
}

///|
/// Sets flex `shrink` factor to `v` (`0.0` prevents shrinking below flex
/// basis).
pub fn Style::shrink(self : Style, v : Double) -> Style {
  { ..self, shrink: Some(v) }
}

///|
/// Sets flex `basis` (initial main-axis size before grow/shrink) to `Dim` `d` .
pub fn Style::basis(self : Style, d : Dim) -> Style {
  { ..self, basis: Some(d) }
}

///|
/// Sets flex/grid item `order` to `v` (items with lower `order` are laid
/// out/painted first).
pub fn Style::order(self : Style, v : Int) -> Style {
  { ..self, order: Some(v) }
}

///|
/// Sets explicit grid column track definitions to `tracks` .
pub fn Style::grid_template_columns(self : Style, tracks : Array[GridTrack]) -> Style {
  { ..self, grid_template_columns: Some(tracks) }
}

///|
/// Sets explicit grid row track definitions to `tracks` .
pub fn Style::grid_template_rows(self : Style, tracks : Array[GridTrack]) -> Style {
  { ..self, grid_template_rows: Some(tracks) }
}

///|
/// Sets track sizing list for implicitly created grid rows.
pub fn Style::grid_auto_rows(self : Style, tracks : Array[GridTrack]) -> Style {
  { ..self, grid_auto_rows: Some(tracks) }
}

///|
/// Sets track sizing list for implicitly created grid columns.
pub fn Style::grid_auto_columns(self : Style, tracks : Array[GridTrack]) -> Style {
  { ..self, grid_auto_columns: Some(tracks) }
}

///|
/// Sets grid column placement of this item to `p` (`GridPlacement`).
pub fn Style::grid_column(self : Style, p : GridPlacement) -> Style {
  { ..self, grid_column: Some(p) }
}

///|
/// Sets grid row placement of this item to `p` (`GridPlacement`).
pub fn Style::grid_row(self : Style, p : GridPlacement) -> Style {
  { ..self, grid_row: Some(p) }
}

// ---- Inset -----------------------------------------------------------------

///|
/// Sets `top` inset to `Dim::Px(v)` pixels.
pub fn Style::top(self : Style, v : Double) -> Style {
  { ..self, top: Some(Dim::Px(v)) }
}

///|
/// Sets `right` inset to `Dim::Px(v)` pixels.
pub fn Style::right(self : Style, v : Double) -> Style {
  { ..self, right: Some(Dim::Px(v)) }
}

///|
/// Sets `bottom` inset to `Dim::Px(v)` pixels.
pub fn Style::bottom(self : Style, v : Double) -> Style {
  { ..self, bottom: Some(Dim::Px(v)) }
}

///|
/// Sets `left` inset to `Dim::Px(v)` pixels.
pub fn Style::left(self : Style, v : Double) -> Style {
  { ..self, left: Some(Dim::Px(v)) }
}

///|
/// Sets `top` , `right` , `bottom` and `left` insets all to `Dim::Px(v)`
/// pixels.
pub fn Style::inset(self : Style, v : Double) -> Style {
  {
    ..self,
    top: Some(Dim::Px(v)),
    right: Some(Dim::Px(v)),
    bottom: Some(Dim::Px(v)),
    left: Some(Dim::Px(v)),
  }
}

// ---- Paint / decoration ----------------------------------------------------

///|
/// Sets background to solid colour `Paint::Solid(c)` (replaces any previous
/// background patch).
pub fn Style::bg(self : Style, c : Color) -> Style {
  { ..self, bg: Some(Paint::Solid(c)) }
}

///|
/// Sets background paint `Paint` to `p` (`Solid`, `LinearGradient` or
/// `RadialGradient` ).
pub fn Style::bg_paint(self : Style, p : Paint) -> Style {
  { ..self, bg: Some(p) }
}

///|
/// Sets `opacity` to `v` in `0..1` (`1.0` fully opaque, `0.0` fully
/// transparent; not clamped here).
pub fn Style::opacity(self : Style, v : Double) -> Style {
  { ..self, opacity: Some(v) }
}

///|
/// Sets `border` (`width`, `color` , `radius` ) to `b` .
pub fn Style::border(self : Style, b : Border) -> Style {
  { ..self, border: Some(b) }
}

///|
/// Sets uniform corner `radius` to `r` pixels. On resolve, updates both
/// `border.radius` and `corners` (an explicit `.corners(...)` patch overrides
/// `corners` when applied after it).
pub fn Style::radius(self : Style, r : Double) -> Style {
  { ..self, radius: Some(r) }
}

///|
/// Sets box shadows to the single-element list `[s]` (replaces any previous
/// shadow list).
pub fn Style::shadow(self : Style, s : Shadow) -> Style {
  { ..self, shadow: Some([s]) }
}

///|
/// Sets the box shadow list to `s` (replaces all previous shadows).
pub fn Style::shadows(self : Style, s : Array[Shadow]) -> Style {
  { ..self, shadow: Some(s) }
}

// ---- Text ------------------------------------------------------------------

///|
/// Sets text foreground colour (`color`) to `c` (inherited by descendants).
pub fn Style::fg(self : Style, c : Color) -> Style {
  { ..self, color: Some(c) }
}

///|
/// Sets text foreground colour (`color`) to `c` (alias of `.fg(c)` ;
/// inherited).
pub fn Style::color(self : Style, c : Color) -> Style {
  { ..self, color: Some(c) }
}

///|
/// Sets `font_size` to `v` pixels (inherited).
pub fn Style::font_size(self : Style, v : Double) -> Style {
  { ..self, font_size: Some(v) }
}

///|
/// Sets numeric `font_weight` (`400.0` regular, `700.0` bold; weights
/// `>= 600.0` select bold font rendering).
pub fn Style::font_weight(self : Style, v : Double) -> Style {
  { ..self, font_weight: Some(v) }
}

///|
/// Sets `font_weight` to `700.0` (shorthand for `.font_weight(700.0)` ).
pub fn Style::bold(self : Style) -> Style {
  { ..self, font_weight: Some(700.0) }
}

///|
/// Sets `font_family` to font family name `v` (`""` = runtime default font;
/// inherited).
pub fn Style::font_family(self : Style, v : String) -> Style {
  { ..self, font_family: Some(v) }
}

///|
/// Enables italic text (`italic = true`, inherited).
pub fn Style::italic(self : Style) -> Style {
  { ..self, italic: Some(true) }
}

///|
/// Enables underline decoration (`underline = true`, inherited).
pub fn Style::underline(self : Style) -> Style {
  { ..self, underline: Some(true) }
}

///|
/// Sets unitless `line_height` multiplier to `v` ; line height in pixels is
/// `font_size * v` (inherited).
pub fn Style::line_height(self : Style, v : Double) -> Style {
  { ..self, line_height: Some(v) }
}

///|
/// Sets extra spacing between characters to `v` pixels (inherited).
pub fn Style::letter_spacing(self : Style, v : Double) -> Style {
  { ..self, letter_spacing: Some(v) }
}

///|
/// Sets horizontal text alignment to `v` (inherited).
pub fn Style::text_align(self : Style, v : TextAlign) -> Style {
  { ..self, text_align: Some(v) }
}

///|
/// Sets whitespace collapsing/wrapping mode to `v` (inherited).
pub fn Style::white_space(self : Style, v : WhiteSpace) -> Style {
  { ..self, white_space: Some(v) }
}

///|
/// Sets text overflow mode (`Clip` or `Ellipsis` ) to `v` ; `Ellipsis`
/// truncates overflowing unwrapped lines (inherited).
pub fn Style::text_overflow(self : Style, v : TextOverflow) -> Style {
  { ..self, text_overflow: Some(v) }
}


///|
/// Sets `text-transform`.
pub fn Style::text_transform(self : Style, v : TextTransform) -> Style {
  { ..self, text_transform: Some(v) }
}

///|
/// Shorthand for `.text_transform(Uppercase)`.
pub fn Style::uppercase(self : Style) -> Style {
  { ..self, text_transform: Some(Uppercase) }
}

///|
/// Shorthand for `.text_transform(Lowercase)`.
pub fn Style::lowercase(self : Style) -> Style {
  { ..self, text_transform: Some(Lowercase) }
}

///|
/// Shorthand for `.text_transform(Capitalize)`.
pub fn Style::capitalize(self : Style) -> Style {
  { ..self, text_transform: Some(Capitalize) }
}

// ---- State overlays --------------------------------------------------------

///|
/// Replaces the `hover` overlay patch on `self` with `s` . Applied on top of
/// base style when `StateFlags.hover` is true (`merge` merges `hover` patches
/// recursively).
pub fn Style::hover(self : Style, s : Style) -> Style {
  { ..self, hover: Some(s) }
}

///|
/// Sets the `active` overlay patch to `s` , applied when `StateFlags.active` is
/// true (after `hover` , before `focus` in `resolve` ).
pub fn Style::active(self : Style, s : Style) -> Style {
  { ..self, active: Some(s) }
}

///|
/// Sets the `focus` overlay patch to `s` , applied when `StateFlags.focus` is
/// true (after `hover` and `active` , before `disabled` in `resolve` ).
pub fn Style::focus(self : Style, s : Style) -> Style {
  { ..self, focus: Some(s) }
}

///|
/// Sets the `disabled` overlay patch to `s` , applied when
/// `StateFlags.disabled` is true (last among state overlays in `resolve` ).
pub fn Style::disabled(self : Style, s : Style) -> Style {
  { ..self, disabled: Some(s) }
}


// ---- Animations -------------------------------------------------------------

///|
/// Declares the CSS-style transitions applied when this node's computed style
/// changes (driven by the runtime's virtual clock).
pub fn Style::transition(self : Style, transitions : Array[Transition]) -> Style {
  { ..self, transition: Some(transitions) }
}

///|
/// Appends a keyframe animation to this style.
pub fn Style::animation(self : Style, anim : Animation) -> Style {
  let cur : Array[Animation] = match self.animation {
    Some(a) => a
    None => []
  }
  let next : Array[Animation] = []
  for i = 0; i < cur.length(); i = i + 1 {
    next.push(cur[i])
  }
  next.push(anim)
  { ..self, animation: Some(next) }
}

///|
/// Convenience: appends a keyframe animation defined by `keyframes` and
/// `duration_ms`.
pub fn Style::keyframes(self : Style, keyframes : Keyframes, duration_ms : Int) -> Style {
  self.animation(Animation::new(keyframes, duration_ms))
}


// ---- Transform / filter -----------------------------------------------------

///|
/// Sets the `transform` list (applies to the element and its descendants; does
/// not affect layout).
pub fn Style::transform(self : Style, t : Transform) -> Style {
  { ..self, transform: Some(t) }
}

///|
/// Shorthand: translate by `(x, y)` pixels around the element center.
pub fn Style::translate(self : Style, x : Double, y : Double) -> Style {
  { ..self, transform: Some(Transform::translate(x, y)) }
}

///|
/// Shorthand: rotate clockwise by `deg` degrees around the element center.
pub fn Style::rotate(self : Style, deg : Double) -> Style {
  { ..self, transform: Some(Transform::rotate(deg)) }
}

///|
/// Shorthand: uniform scale around the element center.
pub fn Style::scale(self : Style, s : Double) -> Style {
  { ..self, transform: Some(Transform::scale(s)) }
}

///|
/// Shorthand: non-uniform scale around the element center.
pub fn Style::scale_xy(self : Style, x : Double, y : Double) -> Style {
  { ..self, transform: Some(Transform::scale_xy(x, y)) }
}

///|
/// Shorthand: skew by `(x, y)` degrees.
pub fn Style::skew(self : Style, x : Double, y : Double) -> Style {
  { ..self, transform: Some(Transform::skew(x, y)) }
}

///|
/// Appends one `filter` function (the element and its descendants are painted
/// into an offscreen layer and filtered as a whole).
pub fn Style::filter(self : Style, f : Filter) -> Style {
  let cur : Array[Filter] = match self.filter {
    Some(list) => list
    None => []
  }
  let out : Array[Filter] = []
  for i = 0; i < cur.length(); i = i + 1 {
    out.push(cur[i])
  }
  out.push(f)
  { ..self, filter: Some(out) }
}

///|
/// Replaces the whole `filter` list.
pub fn Style::filters(self : Style, fs : Array[Filter]) -> Style {
  let out : Array[Filter] = []
  for i = 0; i < fs.length(); i = i + 1 {
    out.push(fs[i])
  }
  { ..self, filter: Some(out) }
}

///|
/// `.filter(Blur(sigma))`.
pub fn Style::blur(self : Style, sigma : Double) -> Style {
  self.filter(Blur(sigma))
}

///|
/// `.filter(Brightness(factor))`.
pub fn Style::brightness(self : Style, factor : Double) -> Style {
  self.filter(Brightness(factor))
}

///|
/// `.filter(Contrast(factor))`.
pub fn Style::contrast(self : Style, factor : Double) -> Style {
  self.filter(Contrast(factor))
}

///|
/// `.filter(Grayscale(amount))`.
pub fn Style::grayscale(self : Style, amount : Double) -> Style {
  self.filter(Grayscale(amount))
}

///|
/// `.filter(Sepia(amount))`.
pub fn Style::sepia(self : Style, amount : Double) -> Style {
  self.filter(Sepia(amount))
}

///|
/// `.filter(Invert(amount))`.
pub fn Style::invert(self : Style, amount : Double) -> Style {
  self.filter(Invert(amount))
}

///|
/// `.filter(Saturate(factor))`.
pub fn Style::saturate(self : Style, factor : Double) -> Style {
  self.filter(Saturate(factor))
}

///|
/// `.filter(HueRotate(deg))`.
pub fn Style::hue_rotate(self : Style, deg : Double) -> Style {
  self.filter(HueRotate(deg))
}

///|
/// `.filter(DropShadow(shadow))`.
pub fn Style::drop_shadow(self : Style, shadow : Shadow) -> Style {
  self.filter(DropShadow(shadow))
}


// ---- P5 additions: corners / origin / 3D / clip / backdrop / blend ---------

///|
/// Sets the per-corner border radii (overrides `.radius(...)` for corners).
pub fn Style::corners(self : Style, c : Corners) -> Style {
  { ..self, corners: Some(c) }
}

///|
/// Shorthand: `.corners(Corners::new(top_left, top_right, bottom_right, bottom_left))`.
pub fn Style::corner_radius(
  self : Style,
  top_left : Double,
  top_right : Double,
  bottom_right : Double,
  bottom_left : Double
) -> Style {
  { ..self, corners: Some(Corners::new(top_left, top_right, bottom_right, bottom_left)) }
}

///|
/// Sets `transform-origin` (defaults to center).
pub fn Style::transform_origin(self : Style, o : Origin) -> Style {
  { ..self, transform_origin: Some(o) }
}

///|
/// CSS `perspective` property: the parent's 3D perspective depth applied to
/// its children's 3D transforms (a positive pixel distance).
pub fn Style::perspective(self : Style, d : Double) -> Style {
  { ..self, perspective: Some(d) }
}

///|
/// Sets the `clip-path` shape (applied to the element and its descendants).
pub fn Style::clip_path(self : Style, cp : ClipPath) -> Style {
  { ..self, clip_path: Some(cp) }
}

///|
/// Sets `mix-blend-mode` (the element is composited as an isolated layer with
/// the given blend mode against the backdrop).
pub fn Style::mix_blend_mode(self : Style, m : MixBlendMode) -> Style {
  { ..self, mix_blend_mode: Some(m) }
}

///|
/// Appends one `backdrop-filter` function (filters the pixels behind the
/// element within its border box before the element is painted).
pub fn Style::backdrop_filter(self : Style, f : Filter) -> Style {
  let cur : Array[Filter] = match self.backdrop {
    Some(list) => list
    None => []
  }
  let out : Array[Filter] = []
  for i = 0; i < cur.length(); i = i + 1 {
    out.push(cur[i])
  }
  out.push(f)
  { ..self, backdrop: Some(out) }
}

///|
/// Replaces the whole `backdrop-filter` list.
pub fn Style::backdrop_filters(self : Style, fs : Array[Filter]) -> Style {
  let out : Array[Filter] = []
  for i = 0; i < fs.length(); i = i + 1 {
    out.push(fs[i])
  }
  { ..self, backdrop: Some(out) }
}

///|
/// `.backdrop_filter(Blur(sigma))`.
pub fn Style::backdrop_blur(self : Style, sigma : Double) -> Style {
  self.backdrop_filter(Blur(sigma))
}

///|
/// `.backdrop_filter(Saturate(factor))`.
pub fn Style::backdrop_saturate(self : Style, factor : Double) -> Style {
  self.backdrop_filter(Saturate(factor))
}

///|
/// Shorthand: rotate around the X axis (3D).
pub fn Style::rotate_x(self : Style, deg : Double) -> Style {
  { ..self, transform: Some(Transform::rotate_x(deg)) }
}

///|
/// Shorthand: rotate around the Y axis (3D).
pub fn Style::rotate_y(self : Style, deg : Double) -> Style {
  { ..self, transform: Some(Transform::rotate_y(deg)) }
}

///|
/// Shorthand: translate along Z (3D).
pub fn Style::translate_z(self : Style, z : Double) -> Style {
  { ..self, transform: Some(Transform::translate_z(z)) }
}

///|
/// Shorthand: 3D translation.
pub fn Style::translate_3d(self : Style, x : Double, y : Double, z : Double) -> Style {
  { ..self, transform: Some(Transform::translate_3d(x, y, z)) }
}

///|
/// Shorthand: 3D scale.
pub fn Style::scale_3d(self : Style, x : Double, y : Double, z : Double) -> Style {
  { ..self, transform: Some(Transform::scale_3d(x, y, z)) }
}
