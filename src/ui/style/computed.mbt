// `ComputedStyle`: fully resolved style values and the pure resolver
// (theme defaults -> inheritance -> base patch -> state overlays -> anim patch).

///|
/// Fully resolved style of one element after applying theme defaults, parent
/// text inheritance, the base `Style` patch, active state overlays and optional
/// animation patches (see `resolve`).
///
/// Unlike `Style`, fields here are concrete values rather than option patches
/// (except inherently optional CSS values such as `aspect_ratio`, `corners`,
/// `perspective` and `clip_path`). "Resolved" means patch combination and
/// inheritance are finished, NOT that layout geometry has been computed:
/// `width`/`height`/`min_*`/`max_*`/`top` and per-side `padding`/`margin` remain
/// `Dim` values (`Dim::Px` pixels, `Dim::Percent` in `0..100` units, or
/// `Dim::Auto`). Layout resolves percentages and auto sizes into pixel
/// rectangles (`LayoutBox`) through `to_crater_style` and `compute_layout`.
/// Fields marked `(inherited; ...)` copy from `parent` in `resolve` when a
/// parent `ComputedStyle` is given; other fields never inherit from `parent`.
#derive(Eq)
pub(all) struct ComputedStyle {
  // layout
  /// Resolved CSS `display` mode (initial `Block` — `@style` defaults to block,
  /// not CSS `inline`; `Display::None` removes the box and subtree from layout).
  display : Display
  /// Resolved CSS `position` scheme (initial `Static`; insets such as `top`
  /// and `left` offset boxes only when `position` is not `Static`).
  position : Position
  /// Resolved stacking order integer (initial `0`; `0` maps to `z-index: auto`
  /// and non-zero values to `z-index: v` in `to_crater_style`).
  z_index : Int
  /// Resolved horizontal CSS `overflow-x` (initial `Overflow::Visible`; any
  /// non-`Visible` overflow axis enables subtree clipping in `@ui` paint).
  overflow_x : Overflow
  /// Resolved vertical CSS `overflow-y` (initial `Overflow::Visible`; any
  /// non-`Visible` overflow axis enables subtree clipping in `@ui` paint).
  overflow_y : Overflow
  /// Resolved CSS `visibility` flag (`true` = visible; `false` maps to
  /// `visibility: hidden`, skipping paint while keeping layout space; initial
  /// `true`).
  visible : Bool
  /// Resolved CSS `pointer-events` flag (`true` = targetable, `false` = this
  /// element itself skipped in pointer hit tests; initial `true`).
  pointer_events : Bool
  /// Resolved CSS `width` as a `Dim` (`Dim::Px` pixels, `Dim::Percent` in
  /// `0..100` units, or `Dim::Auto`; initial `Dim::Auto`).
  width : Dim
  /// Resolved CSS `height` as a `Dim` (`Px` pixels, `Percent` `0..100` of
  /// parent height, or `Auto`; initial `Dim::Auto`).
  height : Dim
  /// Resolved CSS `min-width` as a `Dim` (`Px` pixels, `Percent` `0..100` of
  /// parent width, or `Auto`; initial `Dim::Auto`).
  min_width : Dim
  /// Resolved CSS `min-height` as a `Dim` (`Px` pixels, `Percent` `0..100` of
  /// parent height, or `Auto`; initial `Dim::Auto`).
  min_height : Dim
  /// Resolved CSS `max-width` as a `Dim` (same units as `min_width`; initial
  /// `Dim::Auto`, which imposes no explicit maximum).
  max_width : Dim
  /// Resolved CSS `max-height` as a `Dim` (same units as `min_height`; initial
  /// `Dim::Auto`, which imposes no explicit maximum).
  max_height : Dim
  /// Resolved CSS `padding` per side as `Edge` `Dim` values (initial
  /// `Edge::zero()`, i.e. `Dim::Px(0.0)` on all four sides).
  padding : Edge
  /// Resolved CSS `margin` per side as `Edge` `Dim` values (may be negative
  /// pixels, percentages or `Dim::Auto`; initial `Edge::zero()`).
  margin : Edge
  /// Resolved CSS `box-sizing`: `ContentBox` excludes padding and border from
  /// `width`/`height`, `BorderBox` includes them (initial `ContentBox`).
  box_sizing : BoxSizing
  /// Resolved preferred CSS `aspect-ratio` (`width / height` ratio), or `None`
  /// when unconstrained (initial `None`).
  aspect_ratio : Double?
  /// Resolved flex `flex-direction` main-axis direction (`Row`, `Column`,
  /// `RowReverse` or `ColumnReverse`; initial `Row`).
  direction : Direction
  /// Resolved CSS `flex-wrap` mode (`NoWrap`, `Wrap` or `WrapReverse`; initial
  /// `NoWrap`).
  wrap : Wrap
  /// Resolved `justify-content` main-axis alignment (initial `Justify::Start`,
  /// mapped to `FlexStart` in `to_crater_style`).
  justify : Justify
  /// Resolved `align-items` cross-axis item alignment (initial `Align::Stretch`).
  align : Align
  /// Resolved `align-content` distribution of wrapped flex lines or grid tracks
  /// (initial `AlignContent::Start`, mapped to `FlexStart` in bridge).
  align_content : AlignContent
  /// Resolved per-item `align-self` cross-axis override (initial
  /// `AlignSelf::Auto`, which defers to the container's `align`).
  align_self : AlignSelf
  /// Resolved CSS `row-gap` in pixels — vertical spacing between rows/wrapped
  /// lines (in `Column` flex, spacing between items; initial `0.0`).
  row_gap : Double
  /// Resolved CSS `column-gap` in pixels — horizontal spacing between columns
  /// (in `Row` flex, spacing between items; initial `0.0`).
  column_gap : Double
  /// Resolved CSS `flex-grow` factor (`0.0` disables growing; initial `0.0`).
  grow : Double
  /// Resolved CSS `flex-shrink` factor (`0.0` prevents shrinking; initial `1.0`).
  shrink : Double
  /// Resolved CSS `flex-basis` initial main-axis size as a `Dim` (`Px` pixels,
  /// `Percent` `0..100` or `Auto`; initial `Dim::Auto`).
  basis : Dim
  /// Resolved flex/grid `order` layout index (reorders flex/grid item layout
  /// positions; `@ui` paint order uses `z_index` and document order; initial `0`).
  order : Int
  /// Explicit grid column track list (`GridTrack`: `Px`, `Percent` in `0..100`,
  /// `Fr`, `Auto`, `MinContent` or `MaxContent`; initial `[]`).
  grid_template_columns : Array[GridTrack]
  /// Explicit grid row track list (`GridTrack` values; initial `[]`).
  grid_template_rows : Array[GridTrack]
  /// Track sizing list for implicitly created grid rows (initial `[]`, using
  /// crater's default implicit track sizing when empty).
  grid_auto_rows : Array[GridTrack]
  /// Track sizing list for implicitly created grid columns (initial `[]`).
  grid_auto_columns : Array[GridTrack]
  /// Resolved grid column placement on this item (`GridPlacement::Auto`,
  /// `Start(line)`, `Span(n)` or `StartSpan(line, n)`; initial `GridPlacement::Auto`).
  grid_column : GridPlacement
  /// Resolved grid row placement on this item (same `GridPlacement` forms as
  /// `grid_column`; initial `GridPlacement::Auto`).
  grid_row : GridPlacement
  /// Resolved CSS `top` inset as a `Dim` (`Px` pixels, `Percent` `0..100` of
  /// containing-block height, or `Auto`; initial `Dim::Auto`).
  top : Dim
  /// Resolved CSS `right` inset as a `Dim` (same units as `top`; initial `Dim::Auto`).
  right : Dim
  /// Resolved CSS `bottom` inset as a `Dim` (same units as `top`; initial `Dim::Auto`).
  bottom : Dim
  /// Resolved CSS `left` inset as a `Dim` (same units as `top`; initial `Dim::Auto`).
  left : Dim
  // paint
  /// Resolved background `Paint` (initial `Paint::Solid(Color::transparent())`).
  /// `@ui` paint draws gradients directly; `to_crater_style` sets crater's
  /// solid `background_color` to `Solid` colour or first gradient stop.
  bg_paint : Paint
  /// Resolved opacity multiplier in `0.0..1.0` (`1.0` opaque, `0.0` transparent;
  /// initial `1.0`). Stored unclamped; `@ui` multiplies painted alpha (clamped to
  /// `0..1` per colour) and skips painting when `opacity <= 0.0`.
  opacity : Double
  /// Resolved border: per-side `width` `Edge` (initial zero), `color` (initial
  /// `theme.border`), and fallback uniform `radius` in px (initial `0.0`).
  /// `to_crater_style` always maps `border_style` to `Solid`.
  border : Border
  /// Box shadow list painted outside or (`Shadow.inset` = `true`) inside the
  /// border box, with pixel offsets/blur/spread (initial `[]`).
  shadow : Array[Shadow]
  // text (inherited)
  /// Text foreground colour `color` (inherited from `parent`; initial
  /// `theme.fg`). Independent of background `bg_paint`.
  color : Color
  /// Font size in pixels (inherited; initial `theme.font_size` = `14.0` in
  /// built-in themes).
  font_size : Double
  /// Numeric font weight (inherited; initial `theme.font_weight` = `400.0`;
  /// weights `>= 600.0` select bold font flags in `@ui`).
  font_weight : Double
  /// Font family name or comma-separated fallback list (inherited; initial
  /// `theme.font_family`, where `""` selects the runtime default font).
  font_family : String
  /// Italic text flag (inherited; initial `false`).
  italic : Bool
  /// Underline decoration flag (inherited; initial `false`).
  underline : Bool
  /// Unitless line-height multiplier of `font_size`, giving `font_size *
  /// line_height` pixels per line (NOT pixels; inherited; initial
  /// `theme.line_height` = `1.35` in built-in themes).
  line_height : Double
  /// Extra inter-character spacing in pixels added between consecutive
  /// characters (inherited; initial `0.0`; negative values tighten spacing).
  letter_spacing : Double
  /// Horizontal text alignment (`Left`, `Center`, `Right` or `Justify`;
  /// inherited; initial `Left`).
  text_align : TextAlign
  /// Whitespace collapsing/wrapping mode (`Normal`, `NoWrap`, `Pre` or
  /// `PreWrap`; inherited; initial `Normal`).
  white_space : WhiteSpace
  /// Overflow truncation of text lines (`Clip` or `Ellipsis`; inherited in
  /// `@style`; initial `Clip`). `Ellipsis` ellipsizes lines that overflow a
  /// bounded width (when unwrapped) or bounded height.
  text_overflow : TextOverflow
  /// ASCII case transform applied before text layout and painting
  /// (`TextTransform::None`, `Uppercase`, `Lowercase` or `Capitalize`;
  /// inherited; initial `TextTransform::None`). Changes measured text width.
  text_transform : TextTransform
  /// Resolved transition declarations (`Array[Transition]`; initial `[]`).
  /// Read by the `@ui` runtime's transition driver (`anim_runtime`), which
  /// interpolates computed styles on the virtual clock; `apply_patch` only
  /// stores the list.
  transition : Array[Transition]
  /// Resolved keyframe animation declarations (`Array[Animation]`; initial
  /// `[]`). Driven by the `@ui` runtime clock; animated values reach a node via
  /// the `anim` patch argument to `resolve`.
  animation : Array[Animation]
  /// Resolved `transform` function list applied around `transform_origin`
  /// (initial `Transform::new()`, i.e. identity). Affects painting (offscreen
  /// layer + homography) and hit testing, never layout box geometry.
  transform : Transform
  /// Resolved CSS `filter` function list applied to an offscreen layer of the
  /// element and its descendants in list order (initial `[]`).
  filter : Array[Filter]
  /// Explicit per-corner radii in pixels, or `None` to fall back to
  /// `border.radius` via `corners4()` (initial `None`). Layout border radii in
  /// `to_crater_style` come from `corners4()`.
  corners : Corners?
  /// Pivot for `transform` within the border box (`Origin` with `Px` or
  /// `Percent` `0..100` coordinates; initial `Origin::center()` = `50% 50%`).
  transform_origin : Origin
  /// CSS `perspective` depth in pixels applied to children's 3D transforms
  /// when positive (`d > 0.0`), or `None` (initial `None`).
  perspective : Double?
  /// Optional CSS `clip-path` shape masking painting and hit testing of the
  /// element and its subtree (`Inset` uses pixel insets; `Circle`/`Ellipse`/
  /// `Polygon` use percentages; initial `None`).
  clip_path : ClipPath?
  /// CSS `mix-blend-mode` used when compositing the element's layer against the
  /// backdrop (initial `MixBlendMode::Normal`).
  mix_blend_mode : MixBlendMode
  /// CSS `backdrop-filter` function list applied to pixels behind the element
  /// box before the element is painted (initial `[]`).
  backdrop : Array[Filter]
}

///|
/// Returns the neutral starting `ComputedStyle` for a root element, with
/// defaults derived from `theme` (defaults to `Theme::default()`, i.e.
/// `Theme::dark()`). This is the base value `resolve` starts from before
/// inheritance and patches, and is useful on its own as an unstyled baseline.
///
/// Layout defaults: `display` `Block` (unlike CSS `inline`), `position`
/// `Static`, `z_index` `0` (mapped to crater `z-index: auto`), `overflow_x` and
/// `overflow_y` `Visible`, `visible` and `pointer_events` `true`, all `Dim`
/// widths/heights/insets `Dim::Auto`, `padding` and `margin` `Edge::zero()`,
/// `box_sizing` `ContentBox`, `aspect_ratio` `None`, `direction` `Row`, `wrap`
/// `NoWrap`, `justify` and `align_content` `Start` (mapped to `FlexStart`),
/// `align` `Stretch`, `align_self` `Auto`, gaps `0.0` px, `grow` `0.0`, `shrink`
/// `1.0`, `basis` `Auto`, `order` `0`, empty grid track lists and
/// `GridPlacement::Auto` grid placements.
///
/// Paint defaults: transparent background `Paint::Solid(Color::transparent())`,
/// `opacity` `1.0`, zero-width border coloured `theme.border` with radius
/// `0.0` px (invisible because width is zero; `border_style` maps to `Solid`),
/// `shadow` `[]`, identity `transform` (`Transform::new()`), `filter` `[]`,
/// `corners` `None` (so `corners4()` falls back to `border.radius`, which is
/// `0.0`), `transform_origin` `Origin::center()` (`50% 50%`), `perspective`
/// `None`, `clip_path` `None`, `mix_blend_mode` `Normal`, `backdrop` `[]`.
///
/// Text defaults (also inherited by children in `resolve`): `theme.fg`,
/// `theme.font_size` (`14.0` px in built-in themes), `theme.font_weight`
/// (`400.0`), `theme.font_family` (`""` = runtime default font), `theme.line_height`
/// (`1.35` multiplier), and `italic`/`underline` `false`, `letter_spacing` `0.0`
/// px, `text_align` `Left`, `white_space` `Normal`, `text_overflow` `Clip`,
/// `text_transform` `TextTransform::None`. `transition` and `animation` are `[]`.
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
/// Resolves `style` into a concrete `ComputedStyle` by layering patches in a
/// fixed priority order (lowest to highest):
///
/// 1. `ComputedStyle::initial(theme=t)` — neutral layout/paint defaults plus
///    `theme` typography, foreground and border colour (`theme` defaults to
///    `Theme::default()` = `Theme::dark()`).
/// 2. Inherited text fields from `parent` when `Some(p)` is passed: `color`,
///    `font_size`, `font_weight`, `font_family`, `italic`, `underline`,
///    `line_height`, `letter_spacing`, `text_align`, `white_space`,
///    `text_overflow` and `text_transform` (12 fields). Non-text fields never
///    inherit from `parent` — `opacity`, `visible` and background propagate to
///    descendants through painting/layout instead.
/// 3. Base `style` via `apply_patch` — every `Some` field overrides; `None`
///    fields keep the inherited/default value. `style`'s state overlay fields
///    (`hover`, `active`, `focus`, `disabled`) are not applied by `apply_patch`.
/// 4. State overlays read from top-level `style` in this exact order, each
///    applied via `apply_patch` when the corresponding `flags` field is `true`:
///    `style.hover` (`flags.hover`) -> `style.active` (`flags.active`) ->
///    `style.focus` (`flags.focus`) -> `style.disabled` (`flags.disabled`).
///    `flags` defaults to `StateFlags::none()` (no overlays applied). Later
///    active overlays win on fields they set and keep earlier values on fields
///    they leave `None`. Nested overlays inside an overlay style (such as
///    `style.hover.hover`) are not applied. `disabled` here only applies this
///    style patch; input/event suppression for disabled controls is handled by
///    `@ui` from `StateFlags`.
/// 5. `anim` patch when `Some(a)` via `apply_patch` — highest priority, used by
///    the runtime to apply sampled transition/keyframe values (`anim`'s own
///    state overlay fields are also ignored).
///
/// The function is pure and side-effect-free: none of its inputs are mutated,
/// and numeric fields (`opacity`, `line_height`, etc.) are not clamped here.
/// Use `resolve_root` when there is no parent element, and `apply_patch` when
/// you already have a `ComputedStyle` and want to overlay a `Style` without
/// re-running inheritance or `StateFlags` handling.
///
/// Example:
/// ```mbt nocheck
/// let parent_style = Style::new().font_size(16.0).fg(Color::rgb(76, 79, 105))
/// let child_style = Style::new()
///   .bg(Color::rgb(239, 241, 245))
///   .hover(Style::new().opacity(0.8))
/// let parent_cs = resolve_root(parent_style, theme=Theme::light())
/// let child_cs = resolve(
///   child_style,
///   parent=parent_cs,
///   theme=Theme::light(),
///   flags={ ..StateFlags::none(), hover: true }
/// )
/// let line_px = child_cs.font_size * child_cs.line_height
/// ignore(line_px)
/// ```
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
/// Resolves `style` with no parent element: equivalent to calling `resolve`
/// with `parent` omitted (`resolve(style, theme=theme, flags=flags, anim=anim)`).
///
/// Inherited text fields (`color`, `font_size`, `font_weight`, `font_family`,
/// `italic`, `underline`, `line_height`, `letter_spacing`, `text_align`,
/// `white_space`, `text_overflow`, `text_transform`) therefore start from
/// `theme` defaults (`Theme::default()` when `theme` is omitted) rather than
/// copying a parent's values. State overlays from `style` still apply in
/// `hover` -> `active` -> `focus` -> `disabled` order according to `flags`
/// (default `StateFlags::none()`), and `anim` (if `Some`) still applies last.
/// Prefer `resolve` when the element has a resolved parent `ComputedStyle`
/// whose typography should inherit.
pub fn resolve_root(style : Style, theme? : Theme, flags? : StateFlags, anim? : Style) -> ComputedStyle {
  resolve(style, theme?=theme, flags?=flags, anim?=anim)
}

///|
/// Applies every field of the sparse patch `p` that is `Some(v)` onto `base`
/// and returns a new `ComputedStyle`, leaving `base` and `p` unchanged.
///
/// Fields of `p` that are option `None` keep `base`'s current value (they do
/// not reset to defaults). Assignment is a struct copy: array fields such as
/// `shadow`, `filter` or `transition` share the array reference from `p` when
/// replaced, not a deep copy. Two important behaviours follow from `Style`
/// being a sparse patch:
///
/// - State overlay fields (`p.hover`, `p.active`, `p.focus`, `p.disabled`) are
///   IGNORED here — they are only interpreted by `resolve` with `StateFlags`.
///   Use `resolve` instead of `apply_patch` if state overlays should honour
///   `flags`.
/// - Optional-on-computed fields (`aspect_ratio`, `corners`, `perspective`,
///   `clip_path`) and multi-field radii cannot be reset back to option `None`
///   on `ComputedStyle` through a `Style` patch once set: `None` in `Style`
///   always means "leave `base` unchanged". To clear them on a concrete
///   `ComputedStyle`, use a record update such as `{ ..cs, perspective: None }`.
///
/// Overlapping property fields apply in fixed code order, independent of the
/// order builder methods were chained on `p`:
/// - `p.bg` writes `bg_paint`.
/// - `p.border` writes the whole `Border` (`width`, `color`, `radius`), then
///   `p.radius` (when `Some(r)`) overwrites `border.radius = r` AND sets
///   `corners = Some(Corners::all(r))`, then `p.corners` (when `Some(c)`)
///   overwrites `corners`. Thus when both `radius` and `corners` are set on
///   `p`, `corners` always wins for `corners4()` and layout border radii, even
///   if `.corners(...)` was chained before `.radius(...)`.
///
/// Example:
/// ```mbt nocheck
/// let base = ComputedStyle::initial(theme=Theme::dark())
/// let patch = Style::new()
///   .opacity(0.9)
///   .border(Border::new(1.0, Color::rgb(69, 71, 90)))
///   .radius(8.0)
/// let cs = apply_patch(base, patch)
/// let radii = cs.corners4()
/// ignore(radii)
/// ```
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
/// Returns the effective per-corner border radii in pixels (`Corners`) for
/// layout and painting: `self.corners` when it is `Some(c)`, otherwise
/// `Corners::all(self.border.radius)` (uniform `border.radius` on all four
/// corners).
///
/// This is the exact value `to_crater_style` writes into crater's four
/// `border_*_radius` fields and that `@ui` rounded-rectangle painting uses.
/// Because `apply_patch` sets `corners` to `Some(Corners::all(r))` whenever
/// `Style.radius` is `Some(r)` and then applies `p.corners` afterwards, an
/// explicit `corners` value on `ComputedStyle` wins over `border.radius` (and
/// over `Style::radius`) whenever it is non-`None`. Returns a `Corners` value
/// without mutating `self`.
pub fn ComputedStyle::corners4(self : ComputedStyle) -> Corners {
  match self.corners {
    Some(c) => c
    None => Corners::all(self.border.radius)
  }
}
