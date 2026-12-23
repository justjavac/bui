// `ComputedStyle`: fully resolved style values and the pure resolver
// (theme defaults -> inheritance -> base patch -> state overlays -> anim patch).

///|
/// Fully resolved style of one element. All values are concrete; fields documented
/// as `(inherited; ...)` (text properties) follow the parent element.
#derive(Eq)
pub(all) struct ComputedStyle {
  // layout
  /// Resolved display mode (initial `Block` ).
  display : Display
  /// Resolved positioning scheme (initial `Static` ).
  position : Position
  /// Resolved stacking order; `0` maps to `z-index: auto` in `to_crater_style`
  /// (initial `0` ).
  z_index : Int
  /// Resolved horizontal overflow behaviour (initial `Visible` ).
  overflow_x : Overflow
  /// Resolved vertical overflow behaviour (initial `Visible` ).
  overflow_y : Overflow
  /// Whether painted and hit-tested (`false` = `visibility: hidden` , layout
  /// space kept; initial `true` ).
  visible : Bool
  /// Whether pointer hit tests target this element (initial `true` ).
  pointer_events : Bool
  /// Resolved width (`Dim::Auto`, `Px` pixels, or `Percent` `0..100` ; initial
  /// `Auto` ).
  width : Dim
  /// Resolved height (initial `Auto` ).
  height : Dim
  /// Resolved minimum width (initial `Auto` ).
  min_width : Dim
  /// Resolved minimum height (initial `Auto` ).
  min_height : Dim
  /// Resolved maximum width (initial `Auto` ).
  max_width : Dim
  /// Resolved maximum height (initial `Auto` ).
  max_height : Dim
  /// Resolved inner padding per side (initial `Edge::zero()` ).
  padding : Edge
  /// Resolved outer margin per side (initial `Edge::zero()` ).
  margin : Edge
  /// Whether `width` /`height` exclude or include padding and border (initial
  /// `ContentBox` ).
  box_sizing : BoxSizing
  /// Resolved `width / height` ratio, or `None` when unconstrained (initial
  /// `None` ).
  aspect_ratio : Double?
  /// Resolved flex main-axis direction (initial `Row` ).
  direction : Direction
  /// Resolved flex wrap mode (initial `NoWrap` ).
  wrap : Wrap
  /// Resolved main-axis justification (initial `Start` , mapped to `FlexStart` ).
  justify : Justify
  /// Resolved cross-axis item alignment (initial `Stretch` ).
  align : Align
  /// Resolved cross-axis distribution of wrapped lines/tracks (initial `Start` ).
  align_content : AlignContent
  /// Resolved per-item cross-axis alignment override (initial `Auto` ).
  align_self : AlignSelf
  /// Resolved row gap in pixels (initial `0.0` ).
  row_gap : Double
  /// Resolved column gap in pixels (initial `0.0` ).
  column_gap : Double
  /// Resolved flex grow factor (initial `0.0` ).
  grow : Double
  /// Resolved flex shrink factor (initial `1.0` ).
  shrink : Double
  /// Resolved flex base size `Dim` (initial `Auto` ).
  basis : Dim
  /// Resolved flex/grid item order index (initial `0` ).
  order : Int
  /// Explicit grid column tracks (initial `[]` ).
  grid_template_columns : Array[GridTrack]
  /// Explicit grid row tracks (initial `[]` ).
  grid_template_rows : Array[GridTrack]
  /// Implicit grid row track sizing list (initial `[]` ).
  grid_auto_rows : Array[GridTrack]
  /// Implicit grid column track sizing list (initial `[]` ).
  grid_auto_columns : Array[GridTrack]
  /// Grid column placement on this item (initial `GridPlacement::Auto` ).
  grid_column : GridPlacement
  /// Grid row placement on this item (initial `GridPlacement::Auto` ).
  grid_row : GridPlacement
  /// Resolved `top` inset (`Dim`, initial `Auto` ).
  top : Dim
  /// Resolved `right` inset (`Dim`, initial `Auto` ).
  right : Dim
  /// Resolved `bottom` inset (`Dim`, initial `Auto` ).
  bottom : Dim
  /// Resolved `left` inset (`Dim`, initial `Auto` ).
  left : Dim
  // paint
  /// Resolved background `Paint` (initial transparent `Solid` ; `to_crater_style`
  /// uses first stop for gradients).
  bg_paint : Paint
  /// Resolved opacity multiplier in `0..1` applied to painted primitives (initial
  /// `1.0` ).
  opacity : Double
  /// Resolved border (`width` `Edge` default zero, theme `border.color` ,
  /// `radius` `0.0` px).
  border : Border
  /// Box shadow list painted around/inside the border box (initial `[]` ).
  shadow : Array[Shadow]
  // text (inherited)
  /// Text foreground colour (inherited; initial theme `fg` ).
  color : Color
  /// Font size in pixels (inherited; initial theme `font_size` = `14.0` ).
  font_size : Double
  /// Numeric font weight (inherited; initial theme `font_weight` = `400.0` ,
  /// `>= 600.0` renders bold).
  font_weight : Double
  /// Font family name (inherited; initial theme `font_family` , `""` = default
  /// font).
  font_family : String
  /// Italic text flag (inherited; initial `false` ).
  italic : Bool
  /// Underline flag (inherited; initial `false` ).
  underline : Bool
  /// Unitless line-height multiplier of `font_size` (inherited; initial theme
  /// `line_height` = `1.35` ).
  line_height : Double
  /// Extra inter-character spacing in pixels (inherited; initial `0.0` ).
  letter_spacing : Double
  /// Horizontal text alignment (inherited; initial `Left` ).
  text_align : TextAlign
  /// Whitespace collapsing/wrapping mode (inherited; initial `Normal` ).
  white_space : WhiteSpace
  /// Overflow truncation of unwrapped text lines (inherited; initial `Clip` ).
  text_overflow : TextOverflow
  /// Case transform applied before layout/painting (inherited; initial `None` ).
  text_transform : TextTransform
  /// Resolved transition declarations driven by the runtime clock (initial `[]`
  /// ).
  transition : Array[Transition]
  /// Resolved keyframe animation declarations driven by the runtime clock
  /// (initial `[]` ).
  animation : Array[Animation]
  /// Resolved transform function list around `transform_origin` (initial identity
  /// `Transform::new()` ).
  transform : Transform
  /// Resolved `filter` function list applied to an offscreen layer of element and
  /// descendants (initial `[]` ).
  filter : Array[Filter]
  /// Explicit per-corner radii, or `None` to fall back to `border.radius` via
  /// `corners4()` (initial `None` ).
  corners : Corners?
  /// Pivot for `transform` within the border box (initial `Origin::center()` =
  /// `50% 50%` ).
  transform_origin : Origin
  /// 3D perspective depth in pixels applied to children's 3D transforms, or
  /// `None` (initial `None` ).
  perspective : Double?
  /// Optional clip shape masking painting and hit testing of element and subtree
  /// (initial `None` ).
  clip_path : ClipPath?
  /// Blend mode when compositing the element's layer with the backdrop (initial
  /// `Normal` ).
  mix_blend_mode : MixBlendMode
  /// `backdrop-filter` function list applied to pixels behind the element box
  /// (initial `[]` ).
  backdrop : Array[Filter]
}

///|
/// The neutral starting point for a root element: no background, block
/// display, transparent border and theme typography.
pub fn ComputedStyle::initial(theme? : Theme) -> ComputedStyle {
  let t = theme.unwrap_or(Theme::default())
  {
    display: Block,
    position: Static,
    z_index: 0,
    overflow_x: Visible,
    overflow_y: Visible,
    visible: true,
    pointer_events: true,
    width: Auto,
    height: Auto,
    min_width: Auto,
    min_height: Auto,
    max_width: Auto,
    max_height: Auto,
    padding: Edge::zero(),
    margin: Edge::zero(),
    box_sizing: ContentBox,
    aspect_ratio: None,
    direction: Row,
    wrap: NoWrap,
    justify: Start,
    align: Stretch,
    align_content: Start,
    align_self: Auto,
    row_gap: 0.0,
    column_gap: 0.0,
    grow: 0.0,
    shrink: 1.0,
    basis: Auto,
    order: 0,
    grid_template_columns: [],
    grid_template_rows: [],
    grid_auto_rows: [],
    grid_auto_columns: [],
    grid_column: GridPlacement::Auto,
    grid_row: GridPlacement::Auto,
    top: Auto,
    right: Auto,
    bottom: Auto,
    left: Auto,
    bg_paint: Paint::Solid(Color::transparent()),
    opacity: 1.0,
    border: { width: Edge::zero(), color: t.border, radius: 0.0 },
    shadow: [],
    color: t.fg,
    font_size: t.font_size,
    font_weight: t.font_weight,
    font_family: t.font_family,
    italic: false,
    underline: false,
    line_height: t.line_height,
    letter_spacing: 0.0,
    text_align: Left,
    white_space: Normal,
    text_overflow: Clip,
    text_transform: None,
    transition: [],
    animation: [],
    transform: Transform::new(),
    filter: [],
    corners: None,
    transform_origin: Origin::center(),
    perspective: None,
    clip_path: None,
    mix_blend_mode: Normal,
    backdrop: [],
  }
}

///|
/// Resolution order: theme/neutral defaults -> inherited fields from `parent`
/// -> base `style` -> state overlays (`hover`, `active`, `focus`, `disabled`)
/// -> `anim` patch (highest priority).
pub fn resolve(
  style : Style,
  parent? : ComputedStyle,
  theme? : Theme,
  flags? : StateFlags,
  anim? : Style
) -> ComputedStyle {
  let t = theme.unwrap_or(Theme::default())
  let base = ComputedStyle::initial(theme=t)
  let inherited = match parent {
    Some(p) =>
      {
        ..base,
        color: p.color,
        font_size: p.font_size,
        font_weight: p.font_weight,
        font_family: p.font_family,
        italic: p.italic,
        underline: p.underline,
        line_height: p.line_height,
        letter_spacing: p.letter_spacing,
        text_align: p.text_align,
        white_space: p.white_space,
        text_overflow: p.text_overflow,
        text_transform: p.text_transform,
      }
    None => base
  }
  let f = flags.unwrap_or(StateFlags::none())
  let mut out = apply_patch(inherited, style)
  if f.hover {
    match style.hover {
      Some(s) => out = apply_patch(out, s)
      None => ()
    }
  }
  if f.active {
    match style.active {
      Some(s) => out = apply_patch(out, s)
      None => ()
    }
  }
  if f.focus {
    match style.focus {
      Some(s) => out = apply_patch(out, s)
      None => ()
    }
  }
  if f.disabled {
    match style.disabled {
      Some(s) => out = apply_patch(out, s)
      None => ()
    }
  }
  match anim {
    Some(a) => apply_patch(out, a)
    None => out
  }
}

///|
/// Resolves `style` directly against the theme without a parent element.
pub fn resolve_root(style : Style, theme? : Theme, flags? : StateFlags, anim? : Style) -> ComputedStyle {
  resolve(style, theme?=theme, flags?=flags, anim?=anim)
}

///|
/// Applies every field that is set in `p` onto `base`.
pub fn apply_patch(base : ComputedStyle, p : Style) -> ComputedStyle {
  let mut out = base
  match p.display {
    Some(v) => out = { ..out, display: v }
    None => ()
  }
  match p.position {
    Some(v) => out = { ..out, position: v }
    None => ()
  }
  match p.z_index {
    Some(v) => out = { ..out, z_index: v }
    None => ()
  }
  match p.overflow_x {
    Some(v) => out = { ..out, overflow_x: v }
    None => ()
  }
  match p.overflow_y {
    Some(v) => out = { ..out, overflow_y: v }
    None => ()
  }
  match p.visible {
    Some(v) => out = { ..out, visible: v }
    None => ()
  }
  match p.pointer_events {
    Some(v) => out = { ..out, pointer_events: v }
    None => ()
  }
  match p.width {
    Some(v) => out = { ..out, width: v }
    None => ()
  }
  match p.height {
    Some(v) => out = { ..out, height: v }
    None => ()
  }
  match p.min_width {
    Some(v) => out = { ..out, min_width: v }
    None => ()
  }
  match p.min_height {
    Some(v) => out = { ..out, min_height: v }
    None => ()
  }
  match p.max_width {
    Some(v) => out = { ..out, max_width: v }
    None => ()
  }
  match p.max_height {
    Some(v) => out = { ..out, max_height: v }
    None => ()
  }
  match p.padding {
    Some(v) => out = { ..out, padding: v }
    None => ()
  }
  match p.margin {
    Some(v) => out = { ..out, margin: v }
    None => ()
  }
  match p.box_sizing {
    Some(v) => out = { ..out, box_sizing: v }
    None => ()
  }
  match p.aspect_ratio {
    Some(v) => out = { ..out, aspect_ratio: Some(v) }
    None => ()
  }
  match p.direction {
    Some(v) => out = { ..out, direction: v }
    None => ()
  }
  match p.wrap {
    Some(v) => out = { ..out, wrap: v }
    None => ()
  }
  match p.justify {
    Some(v) => out = { ..out, justify: v }
    None => ()
  }
  match p.align {
    Some(v) => out = { ..out, align: v }
    None => ()
  }
  match p.align_content {
    Some(v) => out = { ..out, align_content: v }
    None => ()
  }
  match p.align_self {
    Some(v) => out = { ..out, align_self: v }
    None => ()
  }
  match p.row_gap {
    Some(v) => out = { ..out, row_gap: v }
    None => ()
  }
  match p.column_gap {
    Some(v) => out = { ..out, column_gap: v }
    None => ()
  }
  match p.grow {
    Some(v) => out = { ..out, grow: v }
    None => ()
  }
  match p.shrink {
    Some(v) => out = { ..out, shrink: v }
    None => ()
  }
  match p.basis {
    Some(v) => out = { ..out, basis: v }
    None => ()
  }
  match p.order {
    Some(v) => out = { ..out, order: v }
    None => ()
  }
  match p.grid_template_columns {
    Some(v) => out = { ..out, grid_template_columns: v }
    None => ()
  }
  match p.grid_template_rows {
    Some(v) => out = { ..out, grid_template_rows: v }
    None => ()
  }
  match p.grid_auto_rows {
    Some(v) => out = { ..out, grid_auto_rows: v }
    None => ()
  }
  match p.grid_auto_columns {
    Some(v) => out = { ..out, grid_auto_columns: v }
    None => ()
  }
  match p.grid_column {
    Some(v) => out = { ..out, grid_column: v }
    None => ()
  }
  match p.grid_row {
    Some(v) => out = { ..out, grid_row: v }
    None => ()
  }
  match p.top {
    Some(v) => out = { ..out, top: v }
    None => ()
  }
  match p.right {
    Some(v) => out = { ..out, right: v }
    None => ()
  }
  match p.bottom {
    Some(v) => out = { ..out, bottom: v }
    None => ()
  }
  match p.left {
    Some(v) => out = { ..out, left: v }
    None => ()
  }
  match p.bg {
    Some(v) => out = { ..out, bg_paint: v }
    None => ()
  }
  match p.opacity {
    Some(v) => out = { ..out, opacity: v }
    None => ()
  }
  match p.border {
    Some(b) =>
      out = { ..out, border: { width: b.width, color: b.color, radius: b.radius } }
    None => ()
  }
  match p.radius {
    Some(r) =>
      out = {
        ..out,
        border: { ..out.border, radius: r },
        corners: Some(Corners::all(r)),
      }
    None => ()
  }
  match p.corners {
    Some(v) => out = { ..out, corners: Some(v) }
    None => ()
  }
  match p.shadow {
    Some(v) => out = { ..out, shadow: v }
    None => ()
  }
  match p.color {
    Some(v) => out = { ..out, color: v }
    None => ()
  }
  match p.font_size {
    Some(v) => out = { ..out, font_size: v }
    None => ()
  }
  match p.font_weight {
    Some(v) => out = { ..out, font_weight: v }
    None => ()
  }
  match p.font_family {
    Some(v) => out = { ..out, font_family: v }
    None => ()
  }
  match p.italic {
    Some(v) => out = { ..out, italic: v }
    None => ()
  }
  match p.underline {
    Some(v) => out = { ..out, underline: v }
    None => ()
  }
  match p.line_height {
    Some(v) => out = { ..out, line_height: v }
    None => ()
  }
  match p.letter_spacing {
    Some(v) => out = { ..out, letter_spacing: v }
    None => ()
  }
  match p.text_align {
    Some(v) => out = { ..out, text_align: v }
    None => ()
  }
  match p.white_space {
    Some(v) => out = { ..out, white_space: v }
    None => ()
  }
  match p.text_overflow {
    Some(v) => out = { ..out, text_overflow: v }
    None => ()
  }
  match p.text_transform {
    Some(v) => out = { ..out, text_transform: v }
    None => ()
  }
  match p.transition {
    Some(v) => out = { ..out, transition: v }
    None => ()
  }
  match p.animation {
    Some(v) => out = { ..out, animation: v }
    None => ()
  }
  match p.transform {
    Some(v) => out = { ..out, transform: v }
    None => ()
  }
  match p.filter {
    Some(v) => out = { ..out, filter: v }
    None => ()
  }
  match p.transform_origin {
    Some(v) => out = { ..out, transform_origin: v }
    None => ()
  }
  match p.perspective {
    Some(v) => out = { ..out, perspective: Some(v) }
    None => ()
  }
  match p.clip_path {
    Some(v) => out = { ..out, clip_path: Some(v) }
    None => ()
  }
  match p.mix_blend_mode {
    Some(v) => out = { ..out, mix_blend_mode: v }
    None => ()
  }
  match p.backdrop {
    Some(v) => out = { ..out, backdrop: v }
    None => ()
  }
  out
}


///|
/// Effective per-corner radii: explicit `corners` when set, otherwise the
/// uniform `border.radius` expanded to all four corners.
pub fn ComputedStyle::corners4(self : ComputedStyle) -> Corners {
  match self.corners {
    Some(c) => c
    None => Corners::all(self.border.radius)
  }
}
