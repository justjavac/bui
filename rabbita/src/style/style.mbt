// `Style`: the sparse, immutable author-facing style patch and its builder.

///|
/// A sparse, immutable style patch: every field is option `None` until set by a
/// builder method or record update, and `Style::new()` starts all fields unset.
///
/// Builder methods take `self` by value and return a new `Style` via struct
/// update (`{ ..self, field: ... }`); they never mutate the receiver or earlier
/// bindings, so base styles can be shared and branched freely. Array-valued
/// builders that append (`.animation`, `.filter`, `.backdrop_filter`) copy into
/// a fresh array rather than mutating the existing array.
///
/// `merge` is right-biased per field (`pick(other.x, self.x)`): fields left
/// `None` in `other` inherit `self`'s value, and explicit resets such as
/// `.padding(Edge::zero())`, `.opacity(1.0)` or `.filters([])` are representable
/// because setting a default value is distinct from leaving the patch field
/// `None`. The four state overlay fields (`hover`, `active`, `focus`,
/// `disabled`) merge recursively in `merge` and are applied only by `resolve`
/// when the matching `StateFlags` flag is set; `apply_patch` ignores them.
///
/// Units follow `@style` conventions (typed builders only, no CSS string DSL):
/// lengths use logical pixels (`Dim::Px`); `Dim::Percent`/`Dim::pct` take
/// `0..100` units (`50.0` = 50%, converted to `0.5` for crater layout);
/// `line_height` is a unitless multiplier (`font_size * line_height` px);
/// `opacity` is `0.0..1.0`; angles are in degrees; transition/animation
/// durations are in milliseconds (`Int`). A `Style` resolves to a concrete
/// `ComputedStyle` via `resolve`/`resolve_root` (theme defaults, parent text
/// inheritance, base patch, state overlays, animation patch), and
/// `to_crater_style` bridges layout fields to `mizchi/css` and crater-layout.
/// Parameter value types are defined in this package: `Dim`, `Edge`, `Color`,
/// `Paint`, `Border`, `Shadow`, alignment enums, `GridTrack`, `StateFlags`,
/// `Theme`, `Origin`, `ClipPath`, `MixBlendMode` in `types.mbt`, `Transform` and
/// `Filter` in `transform.mbt`, and `Transition`/`Animation`/`Keyframes` in
/// `anim.mbt`.
#derive(Eq)
pub(all) struct Style {
  /// CSS `display` patch (`Display` enum: `Block`, `Inline`, `InlineBlock`,
  /// `Flex`, `InlineFlex`, `Grid`, `InlineGrid`, or `Display::None`); option
  /// `None` leaves `display` unset. `Some(Display::None)` removes layout box.
  display : Display?
  /// CSS `position` patch (`Position` enum: `Static`, `Relative`, `Absolute`
  /// or `Fixed`); option `None` leaves `position` unset (initial `Static`).
  position : Position?
  /// Stacking order patch (`Int`, negative values allowed); `0` maps to
  /// `z-index: auto` in `to_crater_style` and non-zero to `z-index: v`. Option
  /// `None` leaves `z_index` unset (resolved initial `0`).
  z_index : Int?
  /// Horizontal CSS `overflow-x` patch (`Overflow`: `Visible`, `Hidden`,
  /// `Clip`, `Scroll` or `Auto`); option `None` leaves unset (initial `Visible`).
  overflow_x : Overflow?
  /// Vertical CSS `overflow-y` patch (`Overflow`: `Visible`, `Hidden`, `Clip`,
  /// `Scroll` or `Auto`); option `None` leaves unset (initial `Visible`).
  overflow_y : Overflow?
  /// CSS `visibility` patch (`Bool`); `Some(false)` hides painting of this
  /// element and its subtree while keeping layout space (`visibility: hidden`),
  /// `Some(true)` makes visible, option `None` leaves unset (initial `true`).
  visible : Bool?
  /// CSS `pointer-events` patch (`Bool`); `Some(false)` excludes this element
  /// itself as a pointer hit-test target (`pointer-events: none`) without
  /// hiding it, `Some(true)` allows targeting, option `None` leaves unset.
  pointer_events : Bool?
  /// CSS `width` patch (`Dim`: `Dim::Px` pixels, `Dim::Percent` in `0..100`
  /// units where `50.0` = 50%, or `Dim::Auto`); option `None` leaves unset.
  width : Dim?
  /// CSS `height` patch (`Dim`: `Px` pixels, `Percent` in `0..100` units, or
  /// `Auto`); option `None` leaves `height` unset (resolved initial `Auto`).
  height : Dim?
  /// CSS `min-width` patch (`Dim::Px` pixels, `Dim::Percent` in `0..100` units
  /// of parent width, or `Dim::Auto`); option `None` leaves unset (initial `Auto`).
  min_width : Dim?
  /// CSS `min-height` patch (`Dim::Px` pixels, `Dim::Percent` in `0..100` units
  /// of parent height, or `Dim::Auto`); option `None` leaves unset (initial `Auto`).
  min_height : Dim?
  /// CSS `max-width` patch (`Dim::Px` pixels, `Dim::Percent` in `0..100` units
  /// of parent width, or `Dim::Auto` for no explicit cap); initial `Auto`.
  max_width : Dim?
  /// CSS `max-height` patch (`Dim::Px` pixels, `Dim::Percent` in `0..100` units
  /// of parent height, or `Dim::Auto` for no explicit cap); initial `Auto`.
  max_height : Dim?
  /// Inner CSS `padding` per side as an `Edge` of `Dim` values (`Px` pixels or
  /// `Percent` `0..100`); replaces all four sides together. Option `None`
  /// leaves `padding` unset (resolved initial `Edge::zero()`).
  padding : Edge?
  /// Outer CSS `margin` per side as an `Edge` of `Dim` values (`Px` pixels
  /// including negative values, `Percent` `0..100`, or `Auto`); replaces all
  /// four sides together. Option `None` leaves unset (initial `Edge::zero()`).
  margin : Edge?
  /// CSS `box-sizing` patch (`BoxSizing::ContentBox` or `BoxSizing::BorderBox`);
  /// option `None` leaves `box_sizing` unset (resolved initial `ContentBox`).
  box_sizing : BoxSizing?
  /// Preferred CSS `aspect-ratio` patch (`width / height` ratio such as
  /// `16.0 / 9.0`); option `None` leaves patch unset (`ComputedStyle` initial
  /// is `None`, meaning no preferred ratio).
  aspect_ratio : Double?
  /// Flex `flex-direction` main-axis patch (`Direction`: `Row`, `Column`,
  /// `RowReverse` or `ColumnReverse`); does not set `display` by itself.
  direction : Direction?
  /// CSS `flex-wrap` patch (`Wrap`: `NoWrap`, `Wrap` or `WrapReverse`); option
  /// `None` leaves unset (resolved initial `NoWrap`).
  wrap : Wrap?
  /// Main-axis `justify-content` patch (`Justify`: `Start`, `End`, `Center`,
  /// `SpaceBetween`, `SpaceAround` or `SpaceEvenly`; initial `Start`).
  justify : Justify?
  /// Cross-axis `align-items` patch (`Align`: `Start`, `End`, `Center`,
  /// `Stretch` or `Baseline`; resolved initial `Stretch`).
  align : Align?
  /// Cross-axis `align-content` patch for wrapped flex lines / grid tracks
  /// (`AlignContent`: `Start`, `End`, `Center`, `Stretch`, `SpaceBetween`,
  /// `SpaceAround` or `SpaceEvenly`; resolved initial `Start`).
  align_content : AlignContent?
  /// Per-item cross-axis `align-self` override patch (`AlignSelf`: `Auto`,
  /// `Start`, `End`, `Center`, `Stretch` or `Baseline`; resolved initial `Auto`).
  align_self : AlignSelf?
  /// CSS `row-gap` patch in pixels between rows / wrapped lines (in a `Column`
  /// flex container, vertical spacing between items along the main axis).
  row_gap : Double?
  /// CSS `column-gap` patch in pixels between columns (in a `Row` flex
  /// container, horizontal spacing between items along the main axis).
  column_gap : Double?
  /// CSS `flex-grow` factor patch (`Double`): share of leftover main-axis
  /// space relative to other growing items (`0.0` disables growing; resolved
  /// initial `0.0`).
  grow : Double?
  /// CSS `flex-shrink` factor patch (`Double`): shrink share relative to other
  /// shrinking items (`0.0` prevents shrinking below flex base size; initial `1.0`).
  shrink : Double?
  /// CSS `flex-basis` patch (`Dim`: `Px` pixels, `Percent` `0..100` of main-axis
  /// size, or `Auto`); initial main-axis size before grow/shrink (initial `Auto`).
  basis : Dim?
  /// CSS `order` layout patch (`Int`, negative allowed; resolved initial `0`).
  /// Reorders flex/grid item layout positions; `@ui` sibling paint stacking
  /// sorts by `z_index` then document order rather than `order`.
  order : Int?
  /// Explicit grid column tracks patch (`Array[GridTrack]`: `Px` pixels,
  /// `Percent` `0..100`, `Fr`, `Auto`, `MinContent` or `MaxContent`); `Some`
  /// replaces whole track list (`Some([])` clears; option `None` leaves unset).
  grid_template_columns : Array[GridTrack]?
  /// Explicit grid row tracks patch (`Array[GridTrack]`: `Px`, `Percent` in
  /// `0..100`, `Fr`, `Auto`, `MinContent` or `MaxContent`); `Some` replaces the
  /// whole list on apply (initial `[]` on resolve).
  grid_template_rows : Array[GridTrack]?
  /// Implicit grid row track sizing list patch (`Array[GridTrack]`): sizing
  /// used for grid rows created implicitly outside `grid_template_rows`.
  grid_auto_rows : Array[GridTrack]?
  /// Implicit grid column track sizing list patch (`Array[GridTrack]`): sizing
  /// used for grid columns created implicitly outside `grid_template_columns`.
  grid_auto_columns : Array[GridTrack]?
  /// Grid column placement patch (`GridPlacement`: `GridPlacement::Auto`,
  /// `Start(line)`, `Span(n)` or `StartSpan(line, n)`); option `None` = unset.
  grid_column : GridPlacement?
  /// Grid row placement patch (`GridPlacement`: `GridPlacement::Auto`,
  /// `Start(line)`, `Span(n)` or `StartSpan(line, n)`); option `None` = unset.
  grid_row : GridPlacement?
  /// CSS `top` inset patch (`Dim`: `Px` pixels, `Percent` `0..100` of
  /// containing-block height, or `Auto`); offsets non-`Static` positioned boxes
  /// (option `None` leaves unset; initial `Dim::Auto`).
  top : Dim?
  /// CSS `right` inset patch (`Dim`: `Px` pixels, `Percent` `0..100` of
  /// containing-block width, or `Auto`); applies for non-`Static` `position`
  /// (option `None` leaves unset; initial `Dim::Auto`).
  right : Dim?
  /// CSS `bottom` inset patch (`Dim`: `Px` pixels, `Percent` `0..100` of
  /// containing-block height, or `Auto`); applies for non-`Static` `position`
  /// (option `None` leaves unset; initial `Dim::Auto`).
  bottom : Dim?
  /// CSS `left` inset patch (`Dim`: `Px` pixels, `Percent` `0..100` of
  /// containing-block width, or `Auto`); applies for non-`Static` `position`
  /// (option `None` leaves unset; initial `Dim::Auto`).
  left : Dim?
  /// Background `Paint` patch (`Paint::Solid`, `LinearGradient` or
  /// `RadialGradient`); resolves to `ComputedStyle.bg_paint` (replaces any
  /// previous background paint on apply; option `None` leaves unset).
  bg : Paint?
  /// Opacity patch in `0.0..1.0` (`Double`, `1.0` opaque, `0.0` transparent).
  /// Stored unclamped on the patch; `@ui` multiplies painted alpha (clamped to
  /// `0..1` when compositing colours) and skips painting when `opacity <= 0.0`.
  opacity : Double?
  /// `Border` patch (`width` per-side `Edge`, `color`, fallback uniform
  /// `radius` in pixels); `Some` replaces whole `Border` on apply. The crater
  /// bridge always maps `border_style` to `Solid`.
  border : Border?
  /// Uniform corner radius patch in pixels (`Double`); on apply (`apply_patch`)
  /// sets `border.radius = r` and `corners = Some(Corners::all(r))`. When both
  /// `radius` and `corners` are `Some` on one `Style`, `corners` wins for
  /// `corners4()` regardless of builder call order.
  radius : Double?
  /// Box shadow list patch (`Array[Shadow]` with pixel `x`/`y`/`blur`/`spread`,
  /// `color` and `inset` flag); `Some` replaces the whole list on apply and
  /// `Some([])` clears all shadows. Option `None` leaves shadows unchanged.
  shadow : Array[Shadow]?
  /// Text foreground colour `color` patch (`Color`; inherited from `parent`
  /// in `resolve`); option `None` leaves `color` unset (initial `theme.fg`).
  color : Color?
  /// Font size patch in pixels (`Double`; inherited); rendered line height in
  /// pixels is `font_size * line_height`. Option `None` leaves `font_size` unset.
  font_size : Double?
  /// Numeric font weight patch (`Double`, e.g. `400.0` normal, `700.0` bold;
  /// inherited). In `@ui` weights `>= 600.0` select bold font flags.
  font_weight : Double?
  /// Font family name or comma-separated fallback list patch (`String`;
  /// inherited); `""` selects the runtime default font (`theme.font_family`).
  font_family : String?
  /// Italic text flag patch (`Bool`; inherited); `Some(true)` enables italic
  /// and `Some(false)` explicitly disables it. `.italic()` sets `Some(true)`.
  italic : Bool?
  /// Underline flag patch (`Bool`; inherited); `Some(true)` enables underline
  /// and `Some(false)` explicitly disables it. `.underline()` sets `Some(true)`.
  underline : Bool?
  /// Unitless line-height multiplier patch (`Double`; inherited), NOT pixels:
  /// line height in pixels is `font_size * line_height` (initial theme `1.35`).
  line_height : Double?
  /// Extra inter-character spacing patch in pixels (`Double`; inherited),
  /// added between consecutive characters; negative values tighten spacing.
  letter_spacing : Double?
  /// CSS `text-align` horizontal alignment patch (`TextAlign`: `Left`,
  /// `Center`, `Right` or `Justify`; inherited; initial `Left`).
  text_align : TextAlign?
  /// CSS `white-space` patch (`WhiteSpace`: `Normal`, `NoWrap`, `Pre` or
  /// `PreWrap`; inherited; initial `Normal`) controlling space collapsing and
  /// soft line wrapping.
  white_space : WhiteSpace?
  /// CSS `text-overflow` patch (`TextOverflow::Clip` or `TextOverflow::Ellipsis`;
  /// inherited in `@style`; initial `Clip`). `Ellipsis` truncates overflowing
  /// text lines with an ellipsis when width/height is bounded.
  text_overflow : TextOverflow?
  /// CSS `text-transform` patch (`TextTransform?`; inherited): option `None`
  /// leaves patch unset, `Some(TextTransform::None)` explicitly resets to no
  /// transform, and `Some(Uppercase)`/`Lowercase`/`Capitalize` apply ASCII case
  /// mapping before layout and painting.
  text_transform : TextTransform?
  /// Overlay `Style` applied on top of base when `StateFlags.hover` is true
  /// (first state overlay in `resolve`, before `active`/`focus`/`disabled`).
  /// Option `None` = no hover overlay; `.hover(s)` replaces this field.
  hover : Style?
  /// Overlay `Style` applied on top of hover/base when `StateFlags.active` is
  /// true (after `hover`, before `focus`/`disabled` in `resolve`). Option `None`
  /// = no active overlay; `.active(s)` replaces this field.
  active : Style?
  /// Overlay `Style` applied on top of active/base when `StateFlags.focus` is
  /// true (after `hover` and `active`, before `disabled` in `resolve`). Option
  /// `None` = no focus overlay; `.focus(s)` replaces this field.
  focus : Style?
  /// Overlay `Style` applied last among state overlays when
  /// `StateFlags.disabled` is true in `resolve`. Option `None` = no disabled
  /// overlay; `.disabled(s)` replaces this field.
  disabled : Style?
  /// Transition declarations patch (`Array[Transition]`); `Some` replaces the
  /// whole `ComputedStyle.transition` list on apply (initial `[]`). Driven by
  /// the `@ui` runtime clock on computed-style changes (`duration_ms > 0`).
  transition : Array[Transition]?
  /// Keyframe animation declarations patch (`Array[Animation]`); `Some`
  /// replaces the whole `ComputedStyle.animation` list on apply (initial `[]`).
  /// `.animation(a)` appends one entry; `.keyframes(kf, ms)` appends one default
  /// `Animation`. Driven by the `@ui` runtime clock.
  animation : Array[Animation]?
  /// CSS `transform` function list patch (`Transform`); `Some` replaces the
  /// whole list on apply. Affects painting (offscreen layer + homography) and
  /// hit testing around `transform_origin`, never crater layout geometry.
  transform : Transform?
  /// CSS `filter` function list patch (`Array[Filter]`); `Some` replaces the
  /// whole list on apply (`Some([])` clears). Filters an offscreen layer of the
  /// element and its descendants in list order; does not affect layout.
  filter : Array[Filter]?
  /// Explicit per-corner radii patch (`Corners` in pixels); `Some(c)` sets
  /// `ComputedStyle.corners = Some(c)`. Applied after `radius` in `apply_patch`,
  /// so explicit `corners` wins for `corners4()` and `to_crater_style`.
  corners : Corners?
  /// CSS `transform-origin` pivot patch (`Origin` with `Dim` `x`/`y` in `Px`
  /// pixels or `Percent` `0..100`, `Auto` = 50%); initial `Origin::center()`
  /// (`50% 50%`).
  transform_origin : Origin?
  /// CSS `perspective` depth patch in pixels (`Double`): `Some(d)` sets
  /// `ComputedStyle.perspective = Some(d)`; `@ui` applies it to a parent's
  /// children's 3D transforms when `d > 0.0` (option `None` leaves unset).
  perspective : Double?
  /// CSS `clip-path` shape patch (`ClipPath`) applied to element and subtree:
  /// `Inset` insets and `round` are in PIXELS, while `Circle`/`Ellipse`/`Polygon`
  /// use percentage (`0..100`) coordinates. Masks painting and hit testing.
  clip_path : ClipPath?
  /// CSS `mix-blend-mode` compositing mode patch (`MixBlendMode`: `Normal`,
  /// `Multiply`, `Screen`, `Overlay`, etc. — 16 variants; initial `Normal`).
  mix_blend_mode : MixBlendMode?
  /// CSS `backdrop-filter` function list patch (`Array[Filter]`); `Some`
  /// replaces whole list (`Some([])` clears). Filters pixels behind the element
  /// within its border box before the element paints. Option `None` = unset.
  backdrop : Array[Filter]?
}

///|
/// Creates an empty `Style` patch with every field (including the `hover`,
/// `active`, `focus` and `disabled` state overlays) set to option `None`.
///
/// An empty patch changes nothing when resolved or merged: `resolve` then
/// yields `ComputedStyle::initial` values (plus parent text inheritance), and
/// `base.merge(Style::new())` equals `base`. Builder methods are chained on the
/// returned value; each returns a new `Style` and leaves earlier bindings
/// unchanged.
///
/// Example:
/// ```mbt nocheck
/// let card = Style::new()
///   .flex_col()
///   .padding_all(12.0)
///   .radius(8.0)
///   .bg(Color::rgb(49, 50, 68))
///   .fg(Color::rgb(205, 214, 244))
///   .hover(Style::new().opacity(0.9))
/// let cs = resolve(card, theme=Theme::dark(), flags={ ..StateFlags::none(), hover: true })
/// ignore(cs)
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
/// Alias for `Style::new()` returning an empty sparse `Style` patch with every
/// field set to option `None` (satisfies default-style construction without a
/// custom constructor name).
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
/// Merges `other` on top of `self` and returns a new `Style` (neither input is
/// modified). This is the primitive used to layer theme/component/override
/// patches without CSS cascade rules or selectors.
///
/// - Ordinary fields are right-biased per field: if `other.field` is `Some(v)`
///   the result uses `v`, otherwise it keeps `self.field`. Fields left unset
///   (`None`) in `other` therefore inherit `self`, while explicit values in
///   `other` (including defaults like `Edge::zero()`, `0.0`, `false` or empty
///   arrays `Some([])`) override `self`.
/// - Array fields (`shadow`, grid tracks, `transition`, `animation`, `filter`,
///   `backdrop`) are replaced wholesale when `Some` in `other`, never
///   concatenated. To append to `animation`/`filter`/`backdrop` on `self`, use
///   `.animation(a)`, `.filter(f)` or `.backdrop_filter(f)` instead of `merge`.
/// - The four state overlay fields (`hover`, `active`, `focus`, `disabled`)
///   merge recursively via `merge_opt`: when both sides have an overlay, the
///   two overlay `Style` patches are merged with these same rules. Contrast
///   `.hover(s)` on a single `Style`, which replaces the `hover` field outright.
/// - `radius` and `corners` are merged independently. Because `apply_patch`
///   applies `corners` after `radius`, a `corners` patch inherited from `self`
///   still takes precedence over a `radius` patch introduced by `other` in
///   `corners4()` (see `apply_patch`).
///
/// Example:
/// ```mbt nocheck
/// let base = Style::new()
///   .padding_all(8.0)
///   .bg(Color::rgb(30, 30, 46))
///   .hover(Style::new().opacity(0.9))
/// let override_style = Style::new()
///   .padding(Edge::xy(16.0, 8.0))
///   .hover(Style::new().bg(Color::rgb(69, 71, 90)))
/// let merged = base.merge(override_style)
/// let cs = resolve(merged, flags={ ..StateFlags::none(), hover: true })
/// ignore(cs)
/// ```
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
/// Applies `patch` on top of `self` via `self.merge(patch)` only when `cond`
/// is `true`; when `cond` is `false` returns `self` unchanged.
///
/// `cond` is evaluated immediately when this `Style` value is built (it is not
/// a stored conditional expression). Inside `@ui` view functions the view
/// re-runs when reactive model values change, so `cond` is naturally
/// re-evaluated each render. `patch` uses right-biased `merge` semantics
/// (fields set in `patch` override `self`; overlays merge recursively). Neither
/// `self` nor `patch` is modified.
pub fn Style::when(self : Style, cond : Bool, patch : Style) -> Style {
  if cond {
    self.merge(patch)
  } else {
    self
  }
}

// ---- Display / position / overflow -----------------------------------------

///|
/// Sets `display` to `Block` (`display: block`): a block-level box that starts
/// on its own line in normal flow and formats children as a block container.
///
/// Resolved initial `display` in `ComputedStyle::initial` is already `Block`,
/// so `.block()` is mainly useful for overriding a `.flex()`/`.grid()`/
/// `.display_none()` patch or UA tag default. Leaves `direction`, `wrap` and
/// other flex/grid fields untouched on `Style`.
pub fn Style::block(self : Style) -> Style {
  { ..self, display: Some(Block) }
}

///|
/// Sets `display` to `InlineBlock` (`display: inline-block`): an inline-level
/// box that flows inline with surrounding content like text but formats its
/// children as a block container and honours `width`/`height`/margins.
///
/// Compare `.block()` (starts on its own line), `.display(Display::Inline)`
/// (pure inline box — `@style` has no dedicated `.inline()` method), and
/// `.inline_flex()` (inline-level box with flex children instead of block).
pub fn Style::inline_block(self : Style) -> Style {
  { ..self, display: Some(InlineBlock) }
}

///|
/// Sets `display` to `Flex` (`display: flex`): a block-level flex container
/// whose children are flex items. Only sets `display` — `direction` on `self`
/// is left unchanged (`Row` initial on a fresh `Style`, or whatever direction
/// patch was already chained, such as `Column` after `.flex_col()`).
///
/// Unlike the CSS `flex` shorthand property (`flex: 1 1 0%`), `.flex()` is
/// purely `display: flex` and never sets `grow`/`shrink`/`basis`. Use
/// `.flex_row()` or `.flex_col()` to set both `display` and `direction`, and
/// chain `.grow(...)`/`.shrink(...)`/`.basis(...)` on flex items themselves.
pub fn Style::flex(self : Style) -> Style {
  { ..self, display: Some(Flex) }
}

///|
/// Sets `display` to `InlineFlex` (`display: inline-flex`): an inline-level
/// flex container that flows inline like an inline-block while laying out its
/// children along the flex main axis.
///
/// Leaves `direction` unchanged on `self` (`Row` unless already set). Compare
/// `.flex()` (block-level flex container, starts on its own line) and
/// `.inline_block()` (inline-level box with block, not flex, child layout).
pub fn Style::inline_flex(self : Style) -> Style {
  { ..self, display: Some(InlineFlex) }
}

///|
/// Sets `display` to `Grid` (`display: grid`): a block-level grid container
/// whose children are placed into grid tracks.
///
/// Does not define tracks by itself — combine with `grid_template_columns` /
/// `grid_template_rows` (or `grid_auto_rows`/`grid_auto_columns`) and size
/// gaps with `gap`/`row_gap`/`column_gap`. Track elements use `GridTrack`
/// variants (`Px`, `Percent` in `0..100`, `Fr`, `Auto`, `MinContent`,
/// `MaxContent`) and placement uses `GridPlacement`. Compare `.inline_grid()`
/// (inline-level grid container).
pub fn Style::grid(self : Style) -> Style {
  { ..self, display: Some(Grid) }
}

///|
/// Sets `display` to `InlineGrid` (`display: inline-grid`): an inline-level
/// grid container that participates in inline flow around the box while
/// formatting its children with grid track layout.
///
/// Behaves like `.grid()` for child grid tracks and placement, but sits inline
/// rather than starting a new block line (compare `.grid()` and
/// `.inline_block()`).
pub fn Style::inline_grid(self : Style) -> Style {
  { ..self, display: Some(InlineGrid) }
}

///|
/// Sets `display` to `Display::None` (`display: none`; stored as `Some(None)`
/// where inner `None` is the `Display` variant), removing the element and its
/// layout subtree from layout entirely so it occupies zero space.
///
/// Compare the other two ways to hide content:
/// - `.visible(false)` sets `visibility: hidden` — keeps the layout box and
///   occupied space, skips painting.
/// - `.opacity(0.0)` sets `opacity` to `0.0` — keeps layout space, makes
///   painting fully transparent.
///
/// Because `display_none()` sets a `Some` field, merging an empty
/// `Style::new()` on top does not undo it; override with `.block()`, `.flex()`,
/// `.grid()` or `.display(d)` to restore a box.
pub fn Style::display_none(self : Style) -> Style {
  { ..self, display: Some(None) }
}

///|
/// Sets `display` to the explicit `Display` enum value `d` (`Block`, `Inline`,
/// `InlineBlock`, `Flex`, `InlineFlex`, `Grid`, `InlineGrid` or `Display::None`,
/// defined in `types.mbt`), overwriting any previous `display` patch on `self`.
///
/// General form behind `.block()`, `.inline_block()`, `.flex()`, `.grid()` and
/// `.display_none()`. Use `.display(Display::Inline)` (or `.display(Inline)`)
/// for CSS `display: inline`, which has no dedicated shorthand method.
/// Does not change `direction` or any other field.
pub fn Style::display(self : Style, d : Display) -> Style {
  { ..self, display: Some(d) }
}

///|
/// Sets CSS `position` to `Static` (`position: static`): normal-flow
/// positioning where `top`/`right`/`bottom`/`left` insets are ignored and the
/// box stays in its ordinary flow position.
///
/// Trailing underscore in `static_` avoids the `static` keyword. Resolved
/// initial `position` is already `Static`; call `.static_()` to override an
/// earlier `.relative()`/`.absolute()`/`position(...)` patch on a shared base
/// style back to normal flow.
pub fn Style::static_(self : Style) -> Style {
  { ..self, position: Some(Static) }
}

///|
/// Sets CSS `position` to `Relative` (`position: relative`): the box keeps its
/// normal-flow slot and size, and `top`/`right`/`bottom`/`left` insets shift it
/// relative to where normal flow placed it without displacing neighbouring
/// in-flow boxes.
///
/// Also establishes a containing block for `Absolute` positioned descendants
/// in CSS layout. Compare `.absolute()` (removed from normal flow, positioned
/// relative to containing block) and `.fixed()` (relative to viewport).
/// Insets default to `Dim::Auto` until set with `.top(...)`/`.left(...)` etc.
pub fn Style::relative(self : Style) -> Style {
  { ..self, position: Some(Relative) }
}

///|
/// Sets CSS `position` to `Absolute` (`position: absolute`): takes the box out
/// of normal flow (reserves no space among in-flow siblings) and positions it
/// relative to its containing block using `top`/`right`/`bottom`/`left` insets
/// and `width`/`height`.
///
/// Pair with `.relative()` on an ancestor container to position an overlay or
/// badge inside that container rather than against an outer containing block.
/// Leaves `width`/`height` as their current patches (`Dim::Auto` initial
/// shrink-to-fit behaviour is resolved by crater layout). Compare `.fixed()`
/// (viewport-relative instead of containing-block-relative).
pub fn Style::absolute(self : Style) -> Style {
  { ..self, position: Some(Absolute) }
}

///|
/// Sets CSS `position` to `Fixed` (`position: fixed`): takes the box out of
/// normal flow and positions it relative to the viewport using `top`/`right`/
/// `bottom`/`left` insets, so it stays pinned relative to the viewport rather
/// than scrolling away with document content.
///
/// Compare `.absolute()` (positioned relative to its containing block, moves
/// with ancestor content/scrolling) and `.relative()` (stays in flow).
pub fn Style::fixed(self : Style) -> Style {
  { ..self, position: Some(Fixed) }
}

///|
/// Sets CSS `position` to the explicit `Position` value `p` (`Position::Static`,
/// `Position::Relative`, `Position::Absolute` or `Position::Fixed`, defined in
/// `types.mbt`), overwriting any previous `position` patch on `self`.
///
/// General setter behind `.static_()`, `.relative()`, `.absolute()` and
/// `.fixed()`. Only writes the `position` field — `top`/`right`/`bottom`/`left`
/// insets and `z_index` keep their existing patches on `self`.
pub fn Style::position(self : Style, p : Position) -> Style {
  { ..self, position: Some(p) }
}

///|
/// Sets stacking order `z_index` to `v` (an `Int`; negative values allowed).
/// Resolved initial value is `0`.
///
/// In `to_crater_style`, `v == 0` maps to CSS `z-index: auto` and any non-zero
/// `v` maps to `z-index: v` (`ZIndex::Value(v)`), so `0` acts as the sentinel
/// for `auto` rather than an explicit `z-index: 0` value. In `@ui` sibling
/// painting (`build_paint_children`), children are painted sorted by ascending
/// `cs.z_index` with ties broken by document order (and hit testing visits in
/// reverse). Does not change `position` — combine with `.relative()` or
/// `.absolute()` when you also want positioned-box semantics.
pub fn Style::z_index(self : Style, v : Int) -> Style {
  { ..self, z_index: Some(v) }
}

///|
/// Sets BOTH `overflow_x` and `overflow_y` patches to `o` (single-value CSS
/// `overflow` shorthand).
///
/// `o` is an `Overflow` enum value from `types.mbt` (`Overflow::Visible`,
/// `Hidden`, `Clip`, `Scroll` or `Auto`), never a string. Resolved initial
/// value on both axes is `Overflow::Visible`. In `@ui` paint, having either
/// axis different from `Visible` activates overflow clipping of descendants
/// (rounded when corners are rounded); `Scroll`/`Auto` also participate in
/// scroll-container behaviour (scroll offsets and scrollbars). Use
/// `.overflow_xy(x, y)` when horizontal and vertical axes need different
/// `Overflow` values.
pub fn Style::overflow(self : Style, o : Overflow) -> Style {
  { ..self, overflow_x: Some(o), overflow_y: Some(o) }
}

///|
/// Sets `overflow_x` (horizontal CSS `overflow-x`) to `x` and `overflow_y`
/// (vertical CSS `overflow-y`) to `y` independently, using `Overflow` values
/// from `types.mbt` (`Visible`, `Hidden`, `Clip`, `Scroll` or `Auto`).
///
/// Unlike `.overflow(o)` (same value on both axes), this supports mixed axes
/// such as `overflow_xy(Overflow::Hidden, Overflow::Auto)` for horizontal
/// clipping with vertical scrolling. Both sides of `self` are overwritten;
/// pass `Overflow::Visible` to reset one axis back to visible (no dedicated
/// single-axis builder method exists). In `@ui` painting, any non-`Visible`
/// axis enables box overflow clipping.
pub fn Style::overflow_xy(self : Style, x : Overflow, y : Overflow) -> Style {
  { ..self, overflow_x: Some(x), overflow_y: Some(y) }
}

///|
/// Sets CSS `visibility` to `visible` (`v == true`) or `hidden` (`v == false`)
/// via the `visible` patch field (`Bool`). Resolved initial value is `true`.
///
/// When `false`, crater receives `visibility: hidden`: the box keeps its
/// layout geometry and occupied space (unlike `.display_none()`, which removes
/// it from layout), and `@ui` skips painting this element and its subtree.
/// The element itself is also excluded from hit-test matching. Compare
/// `.pointer_events(false)`, which keeps the element visible and painted while
/// making only the element itself transparent to pointer hit tests, and
/// `.display_none()`, which collapses the box out of layout.
pub fn Style::visible(self : Style, v : Bool) -> Style {
  { ..self, visible: Some(v) }
}

///|
/// Sets `pointer_events` to `v` (`Bool`), mapping to CSS `pointer-events: auto`
/// (`true`) or `pointer-events: none` (`false`) in `to_crater_style`. Resolved
/// initial value is `true`.
///
/// When `false`, the element stays fully painted and laid out, but `@ui` hit
/// testing skips matching this element itself as a target (`node.style.pointer_events`
/// gate). Children are visited before that check, so descendants with
/// `pointer_events == true` can still be hit. Independent of `visible` and
/// `opacity`, and does not itself block bubbling of events delivered to other
/// targets.
pub fn Style::pointer_events(self : Style, v : Bool) -> Style {
  { ..self, pointer_events: Some(v) }
}

// ---- Box model -------------------------------------------------------------

///|
/// Sets CSS `width` to a fixed logical pixel length `Dim::Px(v)` (`v` in
/// pixels, `Double`; stored unclamped). Resolved initial `width` is `Dim::Auto`.
///
/// Sibling sizing methods differ in what they accept and touch:
/// - `.width_dim(d)` accepts any `Dim` — `Dim::Percent` in `0..100` units
///   (`50.0` = 50% of parent width) or `Dim::Auto` (`Dim::auto_()`).
/// - `.size(width?=..., height?=...)` sets pixel `width` and/or `height`
///   together without touching an omitted dimension.
/// - `.min_width(v)` and `.max_width(v)` only constrain layout width without
///   setting the preferred `width` itself (they do not overwrite `width`).
/// - `.height(v)` / `.height_dim(d)` set the vertical size independently.
/// Whether `v` includes padding and border is controlled by `box_sizing`
/// (`ContentBox` initial, or `BorderBox` via `.border_box()`).
pub fn Style::width(self : Style, v : Double) -> Style {
  { ..self, width: Some(Dim::Px(v)) }
}

///|
/// Sets CSS `width` to any `Dim` value `d`: `Dim::Px(v)` logical pixels,
/// `Dim::Percent(v)` in `0..100` units (`50.0` means 50% of containing-block
/// width, NOT `0.5` — `to_crater_style` divides by `100.0`), or `Dim::Auto`.
///
/// `Dim` (defined in `types.mbt`) can be constructed with `Dim::px(v)`,
/// `Dim::pct(v)`, `Dim::auto_()` or directly as `Px(v)`/`Percent(v)`/`Auto`.
/// Percentages and `Auto` are resolved into pixel widths by crater layout
/// (`compute_layout`), so `ComputedStyle.width` keeps the `Dim` itself. General
/// form of `.width(v)`; use `Dim::auto_()` to reset a fixed width patch back to
/// automatic sizing (an empty `Style` patch would leave it unchanged).
///
/// Example:
/// ```mbt nocheck
/// let sidebar = Style::new()
///   .width_dim(Dim::pct(30.0))
///   .min_width(180.0)
///   .max_width(360.0)
///   .height_dim(Dim::auto_())
///   .border_box()
/// let cs = resolve(sidebar)
/// ignore(cs)
/// ```
pub fn Style::width_dim(self : Style, d : Dim) -> Style {
  { ..self, width: Some(d) }
}

///|
/// Sets CSS `height` to a fixed logical pixel length `Dim::Px(v)` (`v` in
/// pixels, `Double`; stored unclamped). Resolved initial `height` is `Dim::Auto`.
///
/// Counterpart of `.width(v)` on the vertical axis. Use `.height_dim(d)` for
/// `Dim::Percent` (`0..100` of parent height) or `Dim::Auto`, `.size(width?=...,
/// height?=...)` to set both dimensions' pixels in one call, and
/// `.min_height(v)`/`.max_height(v)` for bounds. `box_sizing` (`ContentBox`
/// initial vs `.border_box()`) determines whether padding and border are
/// included inside `v`.
pub fn Style::height(self : Style, v : Double) -> Style {
  { ..self, height: Some(Dim::Px(v)) }
}

///|
/// Sets CSS `height` to any `Dim` value `d` (`Dim::Px` pixels, `Dim::Percent`
/// in `0..100` units of containing-block height, or `Dim::Auto`), overwriting
/// any previous `height` patch on `self`.
///
/// General form of `.height(v)`. Passing `Dim::auto_()` (or `Dim::Auto`)
/// explicitly sets the patch to automatic height — useful for overriding a
/// fixed `.height(v)` in a shared base style. See `.width_dim` for `Dim` units
/// and percentage conversion details.
pub fn Style::height_dim(self : Style, d : Dim) -> Style {
  { ..self, height: Some(d) }
}

///|
/// Sets `width` and/or `height` to pixel lengths (`Dim::Px`) through optional
/// labeled arguments `width` (`Double` pixels) and `height` (`Double` pixels).
///
/// An omitted optional argument preserves that dimension's CURRENT patch
/// value on `self` — it does NOT clear the field to `None` and does NOT reset
/// it to `Dim::Auto`. For example, `.width(100.0).size(height=50.0)` keeps
/// `width` at `Dim::Px(100.0)`, and calling `.size()` with no arguments
/// returns an equal `Style`. To reset one axis to automatic sizing use
/// `.width_dim(Dim::auto_())` / `.height_dim(Dim::auto_())`, or use
/// `.width(v)`/`.height(v)` for single-axis pixel sizing.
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
/// Sets CSS `min-width` to `Dim::Px(v)` logical pixels (`v` in `Double`,
/// stored unclamped). Resolved initial `min_width` is `Dim::Auto` (no explicit
/// minimum length).
///
/// Constrains the width chosen during crater layout without replacing the
/// preferred `width` patch — use `.width(v)`/`.width_dim(d)` for preferred size
/// and chain `.min_width(...)` alongside it for a floor (as in the `.width_dim`
/// example). There is no `min_width_dim` method on `Style` for percentage
/// bounds; percentage `Dim::Percent` (`0..100`) or `Dim::Auto` bounds can be set
/// via a `Style` record update (`{ ..s, min_width: Some(Dim::pct(20.0)) }`).
pub fn Style::min_width(self : Style, v : Double) -> Style {
  { ..self, min_width: Some(Dim::Px(v)) }
}

///|
/// Sets CSS `min-height` to `Dim::Px(v)` logical pixels (`v` in `Double`,
/// stored unclamped). Resolved initial `min_height` is `Dim::Auto` (no explicit
/// minimum length).
///
/// Constrains vertical layout height without changing the preferred `height`
/// patch. Counterpart of `.min_width(v)` on the vertical axis; combine with
/// `.max_height(v)` to bound height within a pixel range.
pub fn Style::min_height(self : Style, v : Double) -> Style {
  { ..self, min_height: Some(Dim::Px(v)) }
}

///|
/// Sets CSS `max-width` to `Dim::Px(v)` logical pixels (`v` in `Double`,
/// stored unclamped). Resolved initial `max_width` is `Dim::Auto` (no explicit
/// maximum length).
///
/// Caps the width chosen during layout without replacing preferred `width`.
/// For percentage caps use a `Style` record update with `Dim::Percent`
/// (`0..100` units) or `Dim::auto_()` via `merge`/`resolve` (no `max_width_dim`
/// builder method exists).
pub fn Style::max_width(self : Style, v : Double) -> Style {
  { ..self, max_width: Some(Dim::Px(v)) }
}

///|
/// Sets CSS `max-height` to `Dim::Px(v)` logical pixels (`v` in `Double`,
/// stored unclamped). Resolved initial `max_height` is `Dim::Auto` (no explicit
/// maximum length).
///
/// Caps vertical layout height without replacing preferred `height` — handy
/// for bounding scroll containers paired with `.overflow(Overflow::Auto)` or
/// `.overflow_y` via `.overflow_xy(...)`. Compare `.min_height(v)` (floor).
pub fn Style::max_height(self : Style, v : Double) -> Style {
  { ..self, max_height: Some(Dim::Px(v)) }
}

///|
/// Sets inner CSS `padding` on all four sides to `Edge` `e`, storing `Some(e)`
/// in `padding`. Replaces the ENTIRE previous `padding` patch on `self` (it
/// does not merge per side with a previously set `Edge`).
///
/// `Edge` (defined in `types.mbt`) holds `top`, `right`, `bottom`, `left`
/// `Dim` fields. Build it with:
/// - `Edge::all(v)` — same `Dim::Px(v)` pixels on all four sides.
/// - `Edge::xy(x, y)` — `x` px horizontally (`right`/`left`), `y` px vertically
///   (`top`/`bottom`).
/// - `Edge::trbl(top, right, bottom, left)` — four pixel lengths in CSS order.
/// - `Edge::zero()` — `Dim::Px(0.0)` everywhere (explicit reset that overrides
///   a base padding when merged, unlike `None`).
/// - A record literal with all four fields `top`/`right`/`bottom`/`left` set to
///   per-side `Dim` values such as `Dim::pct(2.0)` or `Dim::px(8.0)` when
///   individual sides need percentages or mixed units.
/// Padding is inner space inside the border (unlike `.margin(e)` which is
/// outer space outside the border); `box_sizing` decides whether `width`/
/// `height` include it.
pub fn Style::padding(self : Style, e : Edge) -> Style {
  { ..self, padding: Some(e) }
}

///|
/// Sets inner `padding` to `v` logical pixels on all four sides via
/// `Edge::all(v)` (`Dim::Px(v)`), replacing any previous `padding` `Edge`
/// patch on `self`.
///
/// Equivalent to `.padding(Edge::all(v))`. Simpler than `.padding(e)` when all
/// sides share one pixel value, but cannot express per-side or percentage
/// padding — for those use `.padding(Edge::xy(x, y))` or `.padding(Edge::trbl(...))`.
/// Pass `0.0` (or `.padding(Edge::zero())`) to explicitly zero out padding
/// inherited from a merged base style. Does not change `margin` or `width`.
pub fn Style::padding_all(self : Style, v : Double) -> Style {
  { ..self, padding: Some(Edge::all(v)) }
}

///|
/// Sets outer CSS `margin` on all four sides to `Edge` `e`, storing `Some(e)`
/// in `margin`. Replaces the ENTIRE previous `margin` patch on `self` (no
/// per-side merge with an earlier `margin`/`margin_all` call).
///
/// Each side of `Edge` (see `types.mbt`) is a `Dim`:
/// - `Dim::Px(v)` logical pixels — negative values ARE allowed and passed
///   unclamped to crater layout (negative margins pull boxes closer or overlap
///   adjacent boxes).
/// - `Dim::Percent(v)` in `0..100` units (`50.0` = 50%, resolved by crater).
/// - `Dim::Auto` (`Dim::auto_()`) — automatic margin (crater supports `auto`
///   margin resolution, e.g. absorbing free space for centering).
/// Construct `Edge` with `Edge::all(v)`, `Edge::xy(x, y)` (horizontal `x`, vertical
/// `y` pixels), `Edge::trbl(t, r, b, l)` (CSS top/right/bottom/left pixel order),
/// `Edge::zero()`, or a field record literal for mixed `Dim` sides. Compare
/// `.margin_all(v)` (one pixel value for all sides) and `.padding(e)` (inner
/// spacing inside the border).
///
/// Example:
/// ```mbt nocheck
/// let spaced = Style::new()
///   .margin(Edge::trbl(4.0, 8.0, 4.0, 8.0))
///   .padding(Edge::xy(12.0, 6.0))
/// let tightened = spaced.margin(Edge::all(-2.0))
/// let cs = resolve(tightened)
/// ignore(cs)
/// ```
pub fn Style::margin(self : Style, e : Edge) -> Style {
  { ..self, margin: Some(e) }
}

///|
/// Sets outer `margin` to `v` logical pixels on all four sides via
/// `Edge::all(v)` (`Dim::Px(v)`), replacing any previous `margin` `Edge` patch
/// on `self`.
///
/// `v` (`Double`) is NOT clamped: negative `v` sets negative margins on all
/// four sides (passed straight to crater layout). Equivalent to
/// `.margin(Edge::all(v))`. Use `.margin(Edge::xy(x, y))` or
/// `.margin(Edge::trbl(t, r, b, l))` when sides differ; pass `0.0` to reset
/// margins from a merged base style to explicit zero.
pub fn Style::margin_all(self : Style, v : Double) -> Style {
  { ..self, margin: Some(Edge::all(v)) }
}

///|
/// Sets CSS `box-sizing` to `v`, a `BoxSizing` enum value from `types.mbt`:
/// - `BoxSizing::ContentBox` (`content-box`): `width` and `height` measure the
///   content box only — padding and border widths are added outside them.
///   This is the resolved initial default.
/// - `BoxSizing::BorderBox` (`border-box`): `width` and `height` include inner
///   padding and border widths.
///
/// `to_crater_style` writes this explicitly onto crater's `box_sizing`. Does
/// not set `width`, `height`, `padding` or `border` values — only how sizes are
/// measured. Use `.border_box()` as a no-argument shorthand for `BorderBox`.
pub fn Style::box_sizing(self : Style, v : BoxSizing) -> Style {
  { ..self, box_sizing: Some(v) }
}

///|
/// Sets `box_sizing` to `BorderBox` (`box-sizing: border-box`) so explicit
/// `width`/`height` include inner padding and border widths rather than
/// having them added on top.
///
/// Equivalent to `.box_sizing(BoxSizing::BorderBox)` and the usual choice when
/// combining fixed `.width(...)`/`.height(...)` with `.padding_all(...)` and
/// `.border(...)` on cards or buttons. Only writes `box_sizing` — leaves
/// `width`, `height`, `padding` and `border` patches untouched.
pub fn Style::border_box(self : Style) -> Style {
  { ..self, box_sizing: Some(BorderBox) }
}

///|
/// Sets preferred CSS `aspect-ratio` (`width / height`) to `v` (`Double`
/// ratio, e.g. `16.0 / 9.0` for 16:9 or `1.0` for square), stored as `Some(v)`
/// on `Style.aspect_ratio` and applied to `ComputedStyle.aspect_ratio`.
///
/// Resolved initial value is `None` (no preferred ratio). Crater layout uses
/// `aspect_ratio` together with a definite `width` or `height` to compute an
/// automatic (`Dim::Auto`) counterpart dimension; when both `width` and
/// `height` are fixed lengths the explicit sizes take precedence. `v` is
/// stored unclamped — pass a positive finite ratio. Because `Style` uses `None`
/// to mean "leave unchanged", merging cannot reset an already-set ratio back
/// to `ComputedStyle`'s `None` via a patch (see `apply_patch`).
pub fn Style::aspect_ratio(self : Style, v : Double) -> Style {
  { ..self, aspect_ratio: Some(v) }
}

// ---- Flex / grid -----------------------------------------------------------

///|
/// Shorthand setting `display` to `Flex` and `direction` to `Row`
/// (`flex-direction: row`): horizontal main axis running left to right and
/// cross axis running vertically.
///
/// Unlike `.flex()` (which sets only `display` and keeps an existing
/// `direction` patch), `.flex_row()` forces `direction` back to `Row` — later
/// calls on the chain win per field. Leaves `wrap` (`NoWrap` initial),
/// `justify`, `align`, gaps and item `grow`/`shrink` patches untouched; chain
/// `.justify(...)`/`.align(...)`/`.gap(...)` for alignment and spacing. Item
/// sizing along the main axis is controlled on each child's own `Style` with
/// `.grow(...)`, `.shrink(...)` and `.basis(...)`. Compare `.flex_col()`
/// (vertical `Column` main axis).
///
/// Example:
/// ```mbt nocheck
/// let toolbar = Style::new()
///   .flex_row()
///   .justify(Justify::SpaceBetween)
///   .align(Align::Center)
///   .gap(8.0)
/// let flexible_item = Style::new().grow(1.0).basis(Dim::px(120.0))
/// let bar_cs = resolve(toolbar)
/// let item_cs = resolve(flexible_item, parent=bar_cs)
/// ignore(item_cs)
/// ```
pub fn Style::flex_row(self : Style) -> Style {
  { ..self, display: Some(Flex), direction: Some(Row) }
}

///|
/// Shorthand setting `display` to `Flex` and `direction` to `Column`
/// (`flex-direction: column`): vertical main axis running top to bottom and
/// horizontal cross axis.
///
/// Sets both `display` and `direction` patches (overriding any earlier
/// `.flex_row()`/`direction(...)` on the chain). Note the axis mapping when
/// chaining alignment: in a `Column` flex container `justify` distributes
/// items VERTICALLY (main axis), `align` aligns them HORIZONTALLY (cross axis),
/// and `row_gap` is the vertical gap between items (see `row_gap`). Compare
/// `.flex_row()` (horizontal main axis) and `.flex()` (`display: Flex` only).
pub fn Style::flex_col(self : Style) -> Style {
  { ..self, display: Some(Flex), direction: Some(Column) }
}

///|
/// Shorthand setting `display` to `Flex` and `direction` to `RowReverse`
/// (`flex-direction: row-reverse`): horizontal main axis running right to left.
///
/// Items are laid out along the reversed main axis while cross-axis alignment
/// (`align`) is unchanged. Sets both `display` and `direction` patches
/// (overriding an earlier `direction` on `self`). Compare `.flex_row()`
/// (left-to-right main axis).
pub fn Style::flex_row_reverse(self : Style) -> Style {
  { ..self, display: Some(Flex), direction: Some(RowReverse) }
}

///|
/// Shorthand setting `display` to `Flex` and `direction` to `ColumnReverse`
/// (`flex-direction: column-reverse`): vertical main axis running bottom to
/// top.
///
/// Sets both `display` and `direction` patches (overriding an earlier
/// `direction` on `self`). Compare `.flex_col()` (top-to-bottom main axis).
pub fn Style::flex_col_reverse(self : Style) -> Style {
  { ..self, display: Some(Flex), direction: Some(ColumnReverse) }
}

///|
/// Sets flex main-axis `direction` (`flex-direction`) to `d` (`Direction` enum
/// from `types.mbt`: `Direction::Row`, `Column`, `RowReverse` or `ColumnReverse`)
/// WITHOUT changing `display` or any other field.
///
/// Takes effect only on flex containers — on a `Block` or `Grid` box the
/// `direction` patch is inert. Use `.flex_row()` / `.flex_col()` (or chain
/// `.flex()`) when you also want `display: Flex`. Resolved initial `direction`
/// is `Row`. Later calls overwrite the single `direction` field on the
/// returned `Style` without mutating `self`.
pub fn Style::direction(self : Style, d : Direction) -> Style {
  { ..self, direction: Some(d) }
}

///|
/// Sets flex line wrapping `wrap` (`flex-wrap`) to `w`, a `Wrap` enum value
/// from `types.mbt`: `Wrap::NoWrap` (single flex line — items shrink per
/// `flex-shrink` or overflow instead of wrapping), `Wrap::Wrap` (wrap onto new
/// lines in normal cross-axis direction) or `Wrap::WrapReverse` (wrap in
/// reverse cross-axis direction).
///
/// Only writes `wrap` — does not change `display` (applies to flex containers).
/// Resolved initial `wrap` is `NoWrap`. Contrast `.wrap()` which forces
/// `Wrap` with no argument; to turn wrapping off on a shared style use
/// `.flex_wrap(Wrap::NoWrap)` (there is no `.nowrap()` method). Wrapped lines
/// can be distributed along the cross axis with `.align_content(...)`.
pub fn Style::flex_wrap(self : Style, w : Wrap) -> Style {
  { ..self, wrap: Some(w) }
}

///|
/// No-argument shorthand setting `wrap` (`flex-wrap`) to `Wrap` so flex items
/// can wrap onto multiple lines when they exceed the container's main size.
///
/// Equivalent to `.flex_wrap(Wrap)`. Only sets `wrap` — chain after `.flex()`,
/// `.flex_row()` or `.flex_col()` because `display` is unchanged. To forbid
/// wrapping use `.flex_wrap(Wrap::NoWrap)`; to distribute multiple wrapped
/// lines along the cross axis use `.align_content(...)`.
pub fn Style::wrap(self : Style) -> Style {
  { ..self, wrap: Some(Wrap) }
}

///|
/// Sets main-axis `justify-content` alignment `justify` to `j`, a `Justify`
/// enum value from `types.mbt`: `Justify::Start` (mapped to `FlexStart` in
/// `to_crater_style`), `End` (`FlexEnd`), `Center`, `SpaceBetween` (space
/// between items, none at edges), `SpaceAround` (half-size outer gaps) or
/// `SpaceEvenly` (equal gaps including edges).
///
/// The main axis is horizontal for `Row`/`RowReverse` and vertical for
/// `Column`/`ColumnReverse`. Sets `justify` on a container's `Style` only
/// (does not change `display`); resolved initial value is `Start`. Compare
/// `.align(...)` (`align-items`, cross-axis alignment of items within a line)
/// and `.text_align(...)` (text lines inside a text box).
pub fn Style::justify(self : Style, j : Justify) -> Style {
  { ..self, justify: Some(j) }
}

///|
/// Sets cross-axis `align-items` alignment `align` to `a`, an `Align` enum
/// value from `types.mbt`: `Align::Start` (mapped to `FlexStart` in bridge),
/// `End` (`FlexEnd`), `Center`, `Stretch` (stretches items to fill cross-axis
/// space; resolved initial default) or `Baseline` (aligns along first text
/// baseline).
///
/// The cross axis is perpendicular to the container's `direction` (vertical
/// for `Row`, horizontal for `Column`). Placed on the container's `Style`;
/// affects items within each flex line. Compare `.align_self(a)` which is set
/// on an individual CHILD item to override the container's `align`, and
/// `.align_content(a)` which distributes whole wrapped lines/tracks.
pub fn Style::align(self : Style, a : Align) -> Style {
  { ..self, align: Some(a) }
}

///|
/// Sets cross-axis `align-content` distribution of wrapped flex lines or grid
/// tracks to `a`, an `AlignContent` enum value from `types.mbt`: `Start`
/// (mapped to `FlexStart` in bridge), `End` (`FlexEnd`), `Center`, `Stretch`,
/// `SpaceBetween`, `SpaceAround` or `SpaceEvenly`.
///
/// Only becomes visible when there are multiple flex lines (with wrapping
/// enabled via `.wrap()`/`.flex_wrap(...)`) or grid tracks that do not fill the
/// container's cross size. Resolved initial value is `Start` (mapped to
/// `FlexStart`). Differs from `.align(a)` (aligns items inside each line) and
/// `.align_self(a)` (per-item override). Only writes `align_content` on `self`.
pub fn Style::align_content(self : Style, a : AlignContent) -> Style {
  { ..self, align_content: Some(a) }
}

///|
/// Sets per-item cross-axis `align-self` override to `a`, an `AlignSelf` enum
/// value from `types.mbt`: `AlignSelf::Auto` (default — uses the parent
/// container's `align`), `Start` (mapped to crater `AlignSelf::Start`, unlike
/// `Align::Start` which maps to `FlexStart`), `End`, `Center`, `Stretch` or
/// `Baseline`.
///
/// Chain `.align_self(a)` on the CHILD ITEM's `Style`, not the container's, to
/// override that one item's cross-axis position without affecting siblings.
/// Resolved initial value is `Auto`. Compare `.align(a)` (`align-items` on the
/// parent container).
pub fn Style::align_self(self : Style, a : AlignSelf) -> Style {
  { ..self, align_self: Some(a) }
}

///|
/// Sets `column_gap` (`column-gap`, horizontal `x` axis spacing) to `x` pixels
/// and `row_gap` (`row-gap`, vertical `y` axis spacing) to `y` pixels, both as
/// `Dim` pixel lengths (`Dim::Px` via `Dimension::Length` in bridge).
///
/// Note parameter order and units:
/// - Arguments are `(x, y)` — horizontal column gap FIRST (`x`), vertical row
///   gap SECOND (`y`). This is the reverse of CSS two-value `gap: row column`
///   shorthand, which lists row gap first.
/// - Both values are `Double` logical PIXELS (gaps do not accept `Dim`
///   percentages or strings here) and are passed unclamped to layout.
/// - Overwrites both gap patches on `self` — if you only want to change one axis
///   while preserving the other, chain `.row_gap(y)` or `.column_gap(x)` instead.
/// Resolved initial gaps are both `0.0`. Applies to flex and grid containers;
/// only writes `column_gap` and `row_gap` fields.
pub fn Style::gap_xy(self : Style, x : Double, y : Double) -> Style {
  { ..self, column_gap: Some(x), row_gap: Some(y) }
}

///|
/// Sets BOTH row and column gap patches to `v` logical pixels (`Double`):
/// `column_gap = Some(v)` and `row_gap = Some(v)`.
///
/// Equivalent to `.gap_xy(v, v)`. Units are pixels only (passed to crater as
/// `Dimension::Length(v)`), not percentages and not CSS strings. Use this for
/// uniform gutters between flex items or grid tracks; for unequal horizontal
/// and vertical spacing use `.gap_xy(x, y)` (remember `x` = column gap first)
/// or `.row_gap(y).column_gap(x)`. Resolved initial gaps are `0.0` and `0.0`.
/// Does not change `display` or `direction`.
pub fn Style::gap(self : Style, v : Double) -> Style {
  { ..self, column_gap: Some(v), row_gap: Some(v) }
}

///|
/// Sets `row_gap` (CSS `row-gap`) to `v` logical pixels (`Double`, mapped to
/// `Dimension::Length(v)`) while leaving `column_gap` on `self` unchanged.
///
/// Vertical spacing between grid rows and between wrapped flex lines. In a
/// `Column` flex container (`flex_col`), items each occupy a row-like line
/// along the vertical main axis, so `row_gap` is the vertical spacing between
/// successive flex items. Contrast `.column_gap(v)` (horizontal gutters) and
/// `.gap(v)` (sets both axes). Resolved initial value is `0.0`.
pub fn Style::row_gap(self : Style, v : Double) -> Style {
  { ..self, row_gap: Some(v) }
}

///|
/// Sets `column_gap` (CSS `column-gap`) to `v` logical pixels (`Double`, mapped
/// to `Dimension::Length(v)`) while leaving `row_gap` on `self` unchanged.
///
/// Horizontal spacing between grid columns and between flex items within a
/// row line: in a `Row` flex container (`flex_row`), `column_gap` is the
/// horizontal spacing between successive items along the main axis. Contrast
/// `.row_gap(v)` (between rows/lines) and `.gap(v)` (sets both axes). Resolved
/// initial value is `0.0`.
pub fn Style::column_gap(self : Style, v : Double) -> Style {
  { ..self, column_gap: Some(v) }
}

///|
/// Sets CSS `flex-grow` factor to `v` (`Double`): this flex item's share of
/// leftover main-axis space proportional to its `grow` value relative to
/// sibling `grow` values. `0.0` disables growing (the resolved initial default).
///
/// Chain on the flex ITEM's `Style`, not the container's; only writes the
/// `grow` field (`display`, `basis` and `shrink` keep their current patches).
/// Stored unclamped — pass non-negative factors. For CSS `flex: 1` behaviour
/// chain `.grow(1.0).shrink(1.0).basis(Dim::px(0.0))` (there is no multi-arg
/// `flex` shorthand builder — `.flex()` only sets `display: Flex`).
pub fn Style::grow(self : Style, v : Double) -> Style {
  { ..self, grow: Some(v) }
}

///|
/// Sets CSS `flex-shrink` factor to `v` (`Double`): this flex item's relative
/// rate of shrinking when main-axis space is insufficient compared with other
/// flex items. `0.0` prevents shrinking below the flex base size (resolved
/// initial `shrink` is `1.0`, matching CSS's initial shrink factor).
///
/// Chain on the flex ITEM's `Style` alongside `.grow(...)` and `.basis(d)`.
/// Only writes `shrink` on the returned `Style` (input `self` is unmodified);
/// values are stored unclamped — pass non-negative factors.
pub fn Style::shrink(self : Style, v : Double) -> Style {
  { ..self, shrink: Some(v) }
}

///|
/// Sets CSS `flex-basis` (initial main-axis size before `grow`/`shrink`
/// distribution) to `Dim` `d`, stored as `Some(d)`.
///
/// `d` is any `Dim` from `types.mbt`: `Dim::Px(v)` or `Dim::px(v)` pixels,
/// `Dim::Percent(v)` or `Dim::pct(v)` in `0..100` units of the container's
/// main-axis size (`50.0` = 50%), or `Dim::Auto`/`Dim::auto_()`. Resolved
/// initial `basis` is `Dim::Auto` (defers to the item's main-axis `width` or
/// `height` size). Unlike `.width(v)` which only takes pixel `Double`, `basis`
/// takes `Dim` directly so percentage bases need no wrapper method. Chain on
/// flex items alongside `.grow(...)` and `.shrink(...)`.
pub fn Style::basis(self : Style, d : Dim) -> Style {
  { ..self, basis: Some(d) }
}

///|
/// Sets CSS `order` on a flex or grid item to `v` (`Int`, negative values
/// allowed; resolved initial value is `0`).
///
/// Items with lower `order` are positioned EARLIER in layout order by crater
/// (so `.order(1)` places an item before `.order(2)` along the main axis, with
/// ties broken by source/document order — verified by `compute_layout`).
/// Important distinction from the old "painted first" shorthand: in `@ui`,
/// sibling paint stacking (`build_paint_children`) sorts by `z_index` and then
/// document node order, NOT `order`. `order` moves boxes to new layout
/// positions without changing overlap stacking; use `.z_index(v)` to change
/// stacking among overlapping siblings. Only writes `order` on `self`.
pub fn Style::order(self : Style, v : Int) -> Style {
  { ..self, order: Some(v) }
}

///|
/// Sets explicit grid column track list (`grid-template-columns`) to `tracks`,
/// an `Array[GridTrack]`. On apply (`apply_patch`) `Some(tracks)` replaces the
/// whole `grid_template_columns` array (lists are never concatenated by `merge`
/// or `apply_patch`).
///
/// Each `GridTrack` (enum in `types.mbt`) is one track sizing function:
/// - `GridTrack::Px(v)` — fixed track size in `v` logical pixels.
/// - `GridTrack::Percent(v)` — percentage of grid container width in `0..100`
///   units (`50.0` = 50%, divided by 100 for crater).
/// - `GridTrack::Fr(v)` or `GridTrack::fr(v)` — fractional `fr` share of
///   leftover free space proportional to `v` (`fr` is the only lowercase
///   constructor helper on `GridTrack`).
/// - `GridTrack::Auto`, `GridTrack::MinContent`, `GridTrack::MaxContent` —
///   content/automatic track sizing.
/// Combine with `.grid()` (or `.inline_grid()`) on the container, `.gap(...)`
/// for gutters, and `.grid_column(...)` on items. Pass `[]` to clear explicit
/// column tracks back to the resolved initial `[]`; `None` leaves them
/// unchanged in a merge.
pub fn Style::grid_template_columns(self : Style, tracks : Array[GridTrack]) -> Style {
  { ..self, grid_template_columns: Some(tracks) }
}

///|
/// Sets explicit grid row track list (`grid-template-rows`) to `tracks`, an
/// `Array[GridTrack]` replacing any previous row track patch on `self`.
///
/// Accepts the same `GridTrack` variants as `grid_template_columns`
/// (`GridTrack::Px(v)` pixels, `GridTrack::Percent(v)` in `0..100` of container
/// height, `GridTrack::Fr(v)`/`GridTrack::fr(v)` fractions, `GridTrack::Auto`,
/// `GridTrack::MinContent`, `GridTrack::MaxContent`) and applies as a whole-list
/// replacement. Rows created beyond this explicit list use `grid_auto_rows`.
/// Use on a `.grid()`/`.inline_grid()` container; pass `[]` to clear explicit
/// row tracks (resolved initial is `[]`).
pub fn Style::grid_template_rows(self : Style, tracks : Array[GridTrack]) -> Style {
  { ..self, grid_template_rows: Some(tracks) }
}

///|
/// Sets track sizing list (`Array[GridTrack]`) for IMPLICIT grid rows — rows
/// that crater creates automatically when items are placed outside the
/// explicit `grid_template_rows` tracks (CSS `grid-auto-rows` mapped to crater's
/// `grid_auto_rows` track list).
///
/// Uses the same `GridTrack` values (`Px` pixels, `Percent` `0..100`, `Fr` via
/// `GridTrack::fr(v)`, `Auto`, `MinContent`, `MaxContent`) and replaces the
/// whole array patch when applied. Does not size rows explicitly declared in
/// `grid_template_rows`. Resolved initial value is `[]` (empty list passed to
/// crater); pass `[]` to clear an inherited list from a base `Style`.
pub fn Style::grid_auto_rows(self : Style, tracks : Array[GridTrack]) -> Style {
  { ..self, grid_auto_rows: Some(tracks) }
}

///|
/// Sets track sizing list (`Array[GridTrack]`) for IMPLICIT grid columns —
/// columns created outside explicit `grid_template_columns` (CSS
/// `grid-auto-columns` mapped to crater's `grid_auto_columns` track list).
///
/// Same `GridTrack` element types and units as `grid_template_columns`
/// (`Px` pixels, `Percent` in `0..100`, `Fr` via `GridTrack::fr(v)`, `Auto`,
/// `MinContent`, `MaxContent`), applied as a whole-list replacement on
/// `ComputedStyle`. Does not affect tracks already listed in
/// `grid_template_columns`. Resolved initial is `[]`; pass `[]` to clear.
pub fn Style::grid_auto_columns(self : Style, tracks : Array[GridTrack]) -> Style {
  { ..self, grid_auto_columns: Some(tracks) }
}

///|
/// Sets grid column placement of THIS grid item (`grid_column`, mapped to
/// crater `grid_column` `GridLine` and CSS `grid-column`) to `p`, a
/// `GridPlacement` value from `types.mbt`:
/// - `GridPlacement::Auto` — automatic placement on both start and end lines
///   (resolved initial default).
/// - `GridPlacement::Start(line)` — starts at explicit grid line `line` (`Int`)
///   and ends automatically (`Line(line)`).
/// - `GridPlacement::Span(n)` — spans `n` column tracks starting at an
///   automatically chosen line (`Span(n)`).
/// - `GridPlacement::StartSpan(line, n)` — starts at grid line `line` and
///   spans `n` tracks (`start / span n` in CSS).
///
/// Chain on the grid ITEM's `Style` (inside a `.grid()` parent), not the
/// container's. Use `grid_row(...)` for the row axis. Qualifying as
/// `GridPlacement::Auto` avoids ambiguity with `Dim::Auto`/`Overflow::Auto`.
pub fn Style::grid_column(self : Style, p : GridPlacement) -> Style {
  { ..self, grid_column: Some(p) }
}

///|
/// Sets grid row placement of THIS grid item (`grid_row`, mapped to crater
/// `grid_row` `GridLine` and CSS `grid-row`) to `p`, a `GridPlacement` value
/// from `types.mbt`: `GridPlacement::Auto` (automatic, initial default),
/// `GridPlacement::Start(line)` (start at grid line `line`, end `Auto`),
/// `GridPlacement::Span(n)` (span `n` row tracks from an auto line), or
/// `GridPlacement::StartSpan(line, n)` (start at line `line` and span `n` rows).
///
/// Chain on the grid ITEM's `Style`; row tracks themselves are defined on the
/// container with `grid_template_rows` and `grid_auto_rows`. Only overwrites
/// `grid_row` on the returned `Style` — `grid_column` on `self` is preserved.
pub fn Style::grid_row(self : Style, p : GridPlacement) -> Style {
  { ..self, grid_row: Some(p) }
}

// ---- Inset -----------------------------------------------------------------

///|
/// Sets CSS `top` inset to `Dim::Px(v)` logical pixels (`v` in `Double`,
/// stored unclamped so negative offsets are allowed).
///
/// Insets offset a box only when `position` is NOT `Static` (see `.relative()`,
/// `.absolute()`, `.fixed()`): on `Static` boxes `top` is ignored by layout.
/// Meaning of `top` depends on positioning scheme (distance from containing
/// block's top edge for absolute/fixed; upward shift from normal-flow position
/// for relative). Only writes `top` — `right`/`bottom`/`left` keep their current
/// patches on `self` (use `.inset(v)` to set all four). There is no `top_dim`
/// method for percentage/auto insets; set `top: Some(Dim::pct(10.0))` or
/// `Dim::auto_()` via a `Style` record update if needed (resolved initial `top`
/// is `Dim::Auto`).
pub fn Style::top(self : Style, v : Double) -> Style {
  { ..self, top: Some(Dim::Px(v)) }
}

///|
/// Sets CSS `right` inset to `Dim::Px(v)` logical pixels (`v` in `Double`,
/// unclamped, negative values allowed).
///
/// Applies only to non-`Static` positioned boxes (insets do not offset
/// `position: static` boxes). For `absolute`/`fixed` it is the distance from
/// the containing block's right edge; for `relative` a positive `right`
/// shifts the box leftwards per CSS inset rules as resolved by crater. Only
/// overwrites `right` on the returned `Style` (compare `.inset(v)` which sets
/// all four sides, and `.margin` which is outer box spacing rather than an
/// inset). Resolved initial `right` is `Dim::Auto`.
pub fn Style::right(self : Style, v : Double) -> Style {
  { ..self, right: Some(Dim::Px(v)) }
}

///|
/// Sets CSS `bottom` inset to `Dim::Px(v)` logical pixels (`v` in `Double`,
/// unclamped, negative values allowed).
///
/// Applies only to non-`Static` positioned boxes. Only writes `bottom` on the
/// returned `Style` — `top`/`right`/`left` patches on `self` are preserved.
/// Pair with `.absolute()` (or `.fixed()`) and `.right(...)` to anchor a badge
/// or overlay at a corner of its containing block. Resolved initial `bottom`
/// is `Dim::Auto`; use a `Style` record update on `bottom` for `Percent`
/// (`0..100`) or `Auto` values since no `bottom_dim` method exists.
pub fn Style::bottom(self : Style, v : Double) -> Style {
  { ..self, bottom: Some(Dim::Px(v)) }
}

///|
/// Sets CSS `left` inset to `Dim::Px(v)` logical pixels (`v` in `Double`,
/// unclamped, negative values allowed).
///
/// Applies only to non-`Static` positioned boxes (`left` is ignored for
/// `Static`). Only overwrites `left` on the returned `Style` (compare
/// `.inset(v)` which sets all four sides at once). Resolved initial `left` is
/// `Dim::Auto`; no `left_dim` method exists — use a `Style` record update on
/// `left` with `Dim::Percent` (`0..100`) when a percentage inset is needed.
pub fn Style::left(self : Style, v : Double) -> Style {
  { ..self, left: Some(Dim::Px(v)) }
}

///|
/// Sets all four CSS inset fields — `top`, `right`, `bottom` and `left` — to
/// `Dim::Px(v)` logical pixels at once (`v` in `Double`, unclamped, negative
/// values allowed).
///
/// Replaces any per-side inset patches previously chained on `self` (all four
/// fields become `Some(Dim::Px(v))`). Takes pixel `Double` only, not CSS inset
/// strings or percentages — and unlike a CSS `inset` shorthand it does not
/// parse `auto`. Insets only offset boxes whose `position` is non-`Static`
/// (`relative`, `absolute` or `fixed`); on default `Static` boxes all four are
/// ignored by layout. Distinct from `.padding_all(v)` and `.margin_all(v)`
/// which set box-model spacing rather than positioning insets.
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
/// Sets the background to a solid colour `c` by storing `Paint::Solid(c)` in
/// the `bg` patch field. Replaces any previous background paint patch on
/// `self` (a `LinearGradient`/`RadialGradient` set via `.bg_paint(...)` is
/// replaced by the solid colour).
///
/// `c` is a `Color` from `types.mbt` (`Color::rgb(r, g, b)` with `0..255`
/// channels, `Color::rgba(r, g, b, a)` with `a` in `0..1`, `Color::hex(...)`,
/// `Color::white()`/`black()`/`transparent()`). Resolves to
/// `ComputedStyle.bg_paint` (initial `Paint::Solid(Color::transparent())`).
/// Background is NOT inherited by child elements in `resolve`, and layout box
/// sizes are unaffected. To explicitly clear a background over a merged base
/// use `.bg(Color::transparent())` (an empty `Style` patch leaves base `bg`
/// unchanged). Compare `.bg_paint(p)` (gradients or `Paint::Solid`) and
/// `.fg(c)`/`.color(c)` (text foreground colour, not background).
pub fn Style::bg(self : Style, c : Color) -> Style {
  { ..self, bg: Some(Paint::Solid(c)) }
}

///|
/// Sets the background `Paint` patch (`bg` field) to `p` directly — a
/// `Paint::Solid(c)`, `Paint::LinearGradient(angle_deg, stops)` or
/// `Paint::RadialGradient(cx_pct, cy_pct, radius_pct, stops)` value from
/// `types.mbt`.
///
/// Units and angles (`types.mbt` `Paint` and `GradientStop`):
/// - `LinearGradient` `angle_deg` is in degrees CLOCKWISE from straight up:
///   `0.0` points up (to top), `90.0` points right (to right), `180.0` down.
/// - `GradientStop` values are records `{ offset: ..., color: ... }` where
///   `offset` is a FRACTION in `[0, 1]` (`0.0` start, `1.0` end — NOT `0..100`
///   percent like `Dim::Percent`). Stop list is passed as `Array[GradientStop]`.
/// - `RadialGradient` / `Paint::radial(cx_pct, cy_pct, radius_pct, stops)`:
///   centre `(cx_pct, cy_pct)` in `0..100` box percentages, `radius_pct` scales
///   half the smaller box side (`100.0` reaches `t = 1` at `min(w, h) / 2` px).
/// In `@ui` painting, full gradients are drawn per pixel; `to_crater_style`
/// (layout bridge) sets crater's solid `background_color` to a `Solid` colour
/// or the first stop's colour of a gradient (or transparent if `stops` is
/// empty). Replaces previous `bg` patch; `.bg(c)` is shorthand for
/// `.bg_paint(Paint::Solid(c))`.
///
/// Example:
/// ```mbt nocheck
/// let stops : Array[GradientStop] = [
///   { offset: 0.0, color: Color::rgb(30, 102, 245) },
///   { offset: 1.0, color: Color::rgb(137, 180, 250) },
/// ]
/// let banner = Style::new().bg_paint(Paint::LinearGradient(90.0, stops))
/// let solid = banner.bg(Color::rgb(30, 102, 245))
/// ignore(banner)
/// ignore(solid)
/// ```
pub fn Style::bg_paint(self : Style, p : Paint) -> Style {
  { ..self, bg: Some(p) }
}

///|
/// Sets `opacity` to `v` (`Double` in `0.0..1.0` convention: `1.0` fully
/// opaque, `0.0` fully transparent; resolved initial `1.0`).
///
/// `v` is NOT clamped by this builder — it is stored as-is on `Style.opacity`
/// and copied unchanged onto `ComputedStyle.opacity` by `apply_patch`. In
/// `@ui` painting the value scales painted alpha (resulting colour alpha is
/// clamped to `0..1` when colours are converted), `cs.opacity <= 0.0` skips
/// painting of the element and its subtree, and values `>= 1.0` behave as
/// opaque (`to_crater_style` also writes `cs.opacity` through unclamped).
///
/// `opacity` is not an inherited `ComputedStyle` field (children do not copy
/// `parent.opacity` in `resolve`), but visually affects descendants because
/// they paint inside the element's render pass. It never changes layout box
/// geometry. Compare `Color::rgba(...)` or `Color::with_alpha(a)` which set
/// alpha on a single colour (e.g. just the background `bg`) while `opacity(v)`
/// scales all of the element's painted primitives.
///
/// Example:
/// ```mbt nocheck
/// let tint = Color::rgb(30, 102, 245).with_alpha(0.5)
/// let panel = Style::new().bg(tint).opacity(0.8)
/// let hidden_by_opacity = panel.opacity(0.0)
/// ignore(panel)
/// ignore(hidden_by_opacity)
/// ```
pub fn Style::opacity(self : Style, v : Double) -> Style {
  { ..self, opacity: Some(v) }
}

///|
/// Sets the `border` patch to `b` (`Border` struct from `types.mbt`), replacing
/// any previous `Border` on `self` as a whole.
///
/// `Border` has three public fields:
/// - `width : Edge` — per-side border widths as `Dim` values (`Border::new(w,
///   color)` sets `Edge::all(w)` pixel widths on all four sides; `Dim::Px` px
///   are used by layout via `to_crater_style`).
/// - `color : Color` — uniform colour on all four sides.
/// - `radius : Double` — fallback uniform corner radius in pixels (`0.0` from
///   `Border::new`, adjustable via `b.radius(r)`), used by `corners4()` when
///   `ComputedStyle.corners` is `None`.
/// In `to_crater_style`, `border_style` is always set to `Solid` on every side.
/// In `apply_patch`, `p.border` applies first, then `p.radius` and `p.corners`
/// (if present on the same `Style`) — so `.border(b)` combined with an explicit
/// `.radius(r)` or `.corners(c)` uses `r`/`c` for resolved radii, while a
/// `corners` already set to `Some` on `ComputedStyle` also overrides `b.radius`
/// in `corners4()`. Border widths participate in layout and `border_box()`
/// measurement (unlike `shadow`).
pub fn Style::border(self : Style, b : Border) -> Style {
  { ..self, border: Some(b) }
}

///|
/// Sets uniform corner `radius` to `r` logical pixels (`Double`, stored
/// unclamped — pass `r >= 0.0`), setting the `radius` patch field to `Some(r)`.
///
/// On apply in `apply_patch`, a `Some(r)` `radius` does TWO things to
/// `ComputedStyle`: sets `border.radius = r` AND sets
/// `corners = Some(Corners::all(r))`. `corners4()` (used by painting and
/// `to_crater_style` layout border radii) returns `corners` when non-`None`.
///
/// Precedence with `.corners(...)` / `.corner_radius(...)`: `apply_patch`
/// applies fields in fixed order `border` -> `radius` -> `corners`, NOT in
/// builder chaining order. Therefore if both `radius` and `corners` end up
/// `Some` on the same `Style` (even when `.radius(r)` was chained AFTER
/// `.corners(c)`, or `corners` came from a base `Style` in `merge`), `corners`
/// still wins for `corners4()`. Setting `.radius(r)` alone on a fresh
/// `Style::new()` sets `corners` to `Some(Corners::all(r))` and gives uniform
/// rounding of `r` pixels on all four corners. For per-corner radii use
/// `.corners(Corners::new(...))` or `.corner_radius(tl, tr, br, bl)`.
pub fn Style::radius(self : Style, r : Double) -> Style {
  { ..self, radius: Some(r) }
}

///|
/// Sets box shadows (`shadow` patch) to the single-element list `[s]`,
/// replacing any previous shadow list on `self` (even if several shadows had
/// been chained via `.shadow(...)` before).
///
/// `s` is a `Shadow` struct (`types.mbt`), typically `Shadow::new(...)` with
/// optional labeled arguments `x`, `y`, `blur`, `spread` (all pixel `Double`,
/// default `0.0`), `color` (`Color`, default `rgba(0, 0, 0, 0.35)`) and `inset`
/// (`Bool`, default `false` = outer drop shadow, `true` = inset shadow painted
/// inside padding box above background). `blur` is blur radius/std-dev in
/// pixels (`0.0` sharp); `spread` expands (positive) or contracts (negative)
/// the shadow box before blur. Shadows do not affect layout box geometry.
/// To set multiple shadows at once use `.shadows([s1, s2])`; to clear shadows
/// over a merged base use `.shadows([])` (`Some([])` replaces list with empty).
pub fn Style::shadow(self : Style, s : Shadow) -> Style {
  { ..self, shadow: Some([s]) }
}

///|
/// Sets the box shadow list (`shadow` patch) to `s` (`Array[Shadow]`) and
/// replaces ALL previous shadows on `self` (`Some(s)`). On apply,
/// `ComputedStyle.shadow` becomes this array (initial resolved value is `[]`).
///
/// Multiple `Shadow` entries are painted in the list as box shadows of the
/// element with pixel offsets `x`/`y`, blur `blur`, spread `spread`, colour
/// `color` and `inset` flag (see `Shadow::new` in `types.mbt`). Unlike
/// `.shadow(s)` which wraps ONE shadow into `[s]`, `.shadows(s)` accepts the
/// whole array directly. Pass `[]` to explicitly remove shadows from a base
/// style in a merge (merging an empty `Style` leaves `self.shadow` untouched).
/// Box shadows never affect crater layout dimensions.
pub fn Style::shadows(self : Style, s : Array[Shadow]) -> Style {
  { ..self, shadow: Some(s) }
}

// ---- Text ------------------------------------------------------------------

///|
/// Sets text foreground colour (CSS `color`) to `c` by storing `Some(c)` in the
/// `color` patch field.
///
/// `c` is a `Color` from `types.mbt` (`0..255` RGB channels, `0..1` alpha; e.g.
/// `Color::rgb(205, 214, 244)` or `base_color.with_alpha(0.8)`). Inherited by
/// descendant text in `resolve` (`parent.color` is one of the 12 inherited
/// fields); resolved initial is `theme.fg`. Sets text colour ONLY — for
/// background use `.bg(c)` or `.bg_paint(p)`, and for border colour use
/// `.border(b)` (which carries its own `color` field). `fg` and `.color(c)`
/// produce identical patches; `.color` is simply the CSS property name alias.
pub fn Style::fg(self : Style, c : Color) -> Style {
  { ..self, color: Some(c) }
}

///|
/// Sets text foreground colour (`color`) to `c` — exact alias of `.fg(c)`
/// (`{ ..self, color: Some(c) }`).
///
/// Named after the CSS `color` property for callers who prefer property-named
/// builders; despite sharing the name `color` with `Style`'s public field
/// `color`, `.color(c)` is a method call and `.color` (without arguments) on a
/// `Style` value is field access. Inherited by descendants in `resolve` and
/// initially `theme.fg`. Does not set background (`.bg`) or border colour
/// (`.border`). Neither form mutates `self`.
pub fn Style::color(self : Style, c : Color) -> Style {
  { ..self, color: Some(c) }
}

///|
/// Sets CSS `font-size` (`font_size` patch) to `v` logical pixels (`Double`,
/// stored unclamped — pass positive sizes).
///
/// Inherited by descendants via `parent.font_size` in `resolve`; resolved
/// initial is `theme.font_size` (`14.0` in built-in `Theme::dark()`/`light()`).
/// Pixel units only (there are no `em`/`rem` or percentage string units in
/// `@style`). In `@ui` text layout, line height in pixels is computed as
/// `cs.font_size * cs.line_height` (see `.line_height(v)` — that argument is a
/// unitless multiplier, NOT pixels), and glyph advance widths scale with
/// `font_size`, so changing font size affects measured text widths, wrapping
/// and layout height. For character spacing use `.letter_spacing(v)` px.
///
/// Example:
/// ```mbt nocheck
/// let title = Style::new()
///   .font_size(20.0)
///   .font_weight(700.0)
///   .line_height(1.25)
///   .fg(Color::rgb(30, 30, 46))
/// let subtitle = Style::new().font_size(14.0).bold().line_height(1.35)
/// let cs_title = resolve(title, theme=Theme::light())
/// let cs_sub = resolve(subtitle, parent=cs_title)
/// ignore(cs_sub)
/// ```
pub fn Style::font_size(self : Style, v : Double) -> Style {
  { ..self, font_size: Some(v) }
}

///|
/// Sets numeric CSS `font-weight` to `v` (`Double`, e.g. `400.0` regular,
/// `700.0` bold). Stored unclamped on `Style.font_weight` and copied unchanged
/// onto `ComputedStyle.font_weight` (and crater's `font_weight`).
///
/// Inherited by descendants in `resolve`; initial `theme.font_weight` is
/// `400.0` in built-in themes. Font selection for rasterization in `@ui`
/// (`font_flags` in `runtime.mbt`) is threshold-based: weights `>= 600.0` set
/// `FONT_BOLD` and weights `< 600.0` select the regular face, so intermediate
/// weights such as `500.0` render with regular font glyphs. Pass conventional
/// values like `400.0` or `600.0`/`700.0`. Use `.bold()` as shorthand for
/// `.font_weight(700.0)` and `.font_weight(400.0)` to reset a bold/merged
/// weight back to regular (does not change `font_size` or `italic`).
pub fn Style::font_weight(self : Style, v : Double) -> Style {
  { ..self, font_weight: Some(v) }
}

///|
/// Sets `font_weight` to `Some(700.0)` — shorthand for `.font_weight(700.0)`
/// (`font-weight: bold` equivalent, since `700.0 >= 600.0` selects `FONT_BOLD`
/// rendering in `@ui`).
///
/// Writes only `font_weight` on the returned `Style`: `font_size`, `italic`
/// and `font_family` patches on `self` are unchanged (`bold` composes cleanly
/// with `.italic()` or `.font_size(...)`). Inherited by child text in `resolve`.
/// To undo bold on a derived style, chain `.font_weight(400.0)` afterwards.
pub fn Style::bold(self : Style) -> Style {
  { ..self, font_weight: Some(700.0) }
}

///|
/// Sets `font_family` (`font-family`) to `v` (`String`), stored as `Some(v)`.
///
/// `v` is a font family name such as `"Arial"` or `"Consolas"`, or a
/// comma-separated fallback list such as `"Inter, Arial, sans-serif"` — kit's
/// font lookup checks later entries in a list for glyphs missing from earlier
/// faces (`list_fallback`). Passing `""` (empty string) selects the runtime
/// default font, which is also the initial `theme.font_family` in built-in
/// themes. Inherited by descendants in `resolve` (`parent.font_family`).
/// Glyph metrics of the chosen family affect measured text widths and line
/// breaking; `font_size` and `font_weight` patches are left unchanged.
pub fn Style::font_family(self : Style, v : String) -> Style {
  { ..self, font_family: Some(v) }
}

///|
/// Enables italic text by setting `italic` patch to `Some(true)`.
///
/// Inherited by descendants in `resolve` (initial `false`). In `@ui`, `italic`
/// adds kit's `FONT_ITALIC` flag when rasterizing text (`font_flags` in
/// `runtime.mbt`) and is applied on glyph measurement/painting (it is not a
/// crater layout flag). Only sets `Some(true)` — this method takes NO boolean
/// parameter. To explicitly turn italic OFF on a derived or merged style
/// (e.g. inside italic parent text), create a patch whose `italic` field is
/// `Some(false)` — such as `{ ..Style::new(), italic: Some(false) }` — and
/// apply it with `.merge(...)` or pass it to `resolve`/`apply_patch` (`None`
/// from `Style::new()` would leave italic inherited).
pub fn Style::italic(self : Style) -> Style {
  { ..self, italic: Some(true) }
}

///|
/// Enables underline text decoration by setting `underline` patch to
/// `Some(true)` (underline flag is inherited, initial `false`).
///
/// In `@ui` painting, `cs.underline` adds kit's `FONT_UNDERLINE` flag
/// (`font_flags` in `runtime.mbt`), and `to_crater_style` also maps it to
/// crater's `text_decoration_underline`. Takes no boolean argument and only
/// sets `Some(true)`; to explicitly remove underline from an inherited or
/// merged base style, pass a patch with `underline: Some(false)` (for example
/// `{ ..Style::new(), underline: Some(false) }` via `.merge(...)`), because
/// option `None` in a patch means "keep previous/inherited value".
pub fn Style::underline(self : Style) -> Style {
  { ..self, underline: Some(true) }
}

///|
/// Sets unitless CSS `line-height` multiplier `line_height` to `v` (`Double`).
///
/// This is a MULTIPLIER of `font_size`, NEVER a pixel length: rendered line
/// height in pixels is `font_size * v` (`line_px = cs.font_size * cs.line_height`
/// in `@ui` text layout and painting). `to_crater_style` passes
/// `cs.font_size * cs.line_height` pixels to crater's pixel-valued `line_height`
/// via `s.line_height`, while `ComputedStyle.line_height` remains the unitless
/// multiplier. Because the multiplier itself is inherited in `resolve`, a child
/// with its own `.font_size(20.0)` and inherited `v` gets `20.0 * v` pixels of
/// line height — matching CSS unitless `line-height` inheritance. Resolved
/// initial is `theme.line_height` (`1.35` in built-in themes, i.e.
/// `14.0 * 1.35 = 18.9` px by default). Typical values are around `1.0..2.0`
/// (`1.0` = exact font-size line height); stored unclamped.
pub fn Style::line_height(self : Style, v : Double) -> Style {
  { ..self, line_height: Some(v) }
}

///|
/// Sets extra CSS `letter-spacing` between characters to `v` logical pixels
/// (`Double`), stored as `Some(v)`.
///
/// Inherited by descendants in `resolve` (initial `0.0` px). In `@ui` text
/// measurement (`text_layout.mbt`), `v` is added BETWEEN consecutive characters
/// of a text run (`base + letter_spacing * (n - 1)` px for `n` characters) and
/// passed to kit text measurement/drawing — so it increases or decreases
/// measured line widths and affects wrapping and ellipsis. Values are not
/// clamped: negative `v` tightens spacing (overly negative values can make
/// glyphs overlap), and `0.0` explicitly restores default spacing over a
/// merged base patch.
pub fn Style::letter_spacing(self : Style, v : Double) -> Style {
  { ..self, letter_spacing: Some(v) }
}

///|
/// Sets horizontal CSS `text-align` to `v`, a `TextAlign` enum value from
/// `types.mbt`: `TextAlign::Left` (initial default), `Center`, `Right` or
/// `Justify` (justifies lines to fill line width).
///
/// Inherited by descendants in `resolve` (`parent.text_align`) and mapped to
/// crater's `text_align` by `to_crater_style`. Aligns TEXT LINES inside their
/// text container — distinct from `.align(a)` (`align-items`, cross-axis box
/// alignment in flex/grid) and `.justify(j)` (`justify-content`, main-axis box
/// distribution). Only writes `text_align` on the returned `Style`.
pub fn Style::text_align(self : Style, v : TextAlign) -> Style {
  { ..self, text_align: Some(v) }
}

///|
/// Sets CSS `white-space` mode `white_space` to `v`, a `WhiteSpace` enum value
/// from `types.mbt`:
/// - `WhiteSpace::Normal` (initial default): collapses whitespace runs and
///   wraps text at soft break opportunities.
/// - `WhiteSpace::NoWrap`: collapses whitespace like `Normal` but suppresses
///   soft wrapping (mapped to `Nowrap` in `@css_style` bridge).
/// - `WhiteSpace::Pre`: preserves whitespace and newlines, suppresses soft
///   wrapping.
/// - `WhiteSpace::PreWrap`: preserves whitespace and newlines while still
///   allowing soft wrapping.
///
/// Inherited by descendants in `resolve`. Only writes `white_space` on `self`.
/// To get single-line ellipsis truncation with `.text_overflow(Ellipsis)` in
/// `@ui`, pair with `WhiteSpace::NoWrap` (ellipsis per line is applied in
/// `text_layout.mbt` when soft wrapping is off and width is bounded).
pub fn Style::white_space(self : Style, v : WhiteSpace) -> Style {
  { ..self, white_space: Some(v) }
}

///|
/// Sets CSS `text-overflow` mode to `v`, a `TextOverflow` enum value from
/// `types.mbt`: `TextOverflow::Clip` (initial default — hard-clips overflowing
/// text without a marker) or `TextOverflow::Ellipsis` (truncates overflowing
/// lines with `…`, U+2026).
///
/// Inherited in `@style` (`resolve` copies `parent.text_overflow` among its
/// 12 inherited fields — note this differs from web CSS where `text-overflow`
/// is not inherited). In `@ui` text layout (`text_layout.mbt`), `Ellipsis`
/// shortens lines whose measured width exceeds the available width `mw > 0`
/// when soft wrapping is off (`white_space` `NoWrap`/`Pre`), and ellipsizes the
/// last kept line when line count exceeds the height budget (`mh > 0`). For
/// typical single-line truncation chain `.white_space(WhiteSpace::NoWrap)` and
/// a bounded width such as `.width(...)` (plus `.overflow(Overflow::Hidden)`
/// for clean box clipping). Only sets `text_overflow` patch on `self`.
pub fn Style::text_overflow(self : Style, v : TextOverflow) -> Style {
  { ..self, text_overflow: Some(v) }
}


///|
/// Sets CSS `text-transform` (`text_transform` patch) to `Some(v)` where `v`
/// is a `TextTransform` enum value from `types.mbt`:
/// - `TextTransform::None` — leave text unchanged (explicit reset value).
/// - `TextTransform::Uppercase` — convert ASCII `a-z` to `A-Z`.
/// - `TextTransform::Lowercase` — convert ASCII `A-Z` to `a-z`.
/// - `TextTransform::Capitalize` — uppercase ASCII letters at the start of
///   whitespace-delimited words (after whitespace boundaries).
///
/// Inherited by descendants in `resolve`; resolved initial is
/// `TextTransform::None`. Applied as ASCII case mapping BEFORE text layout and
/// painting (in `@ui` text layout preprocessing), so glyph measurement,
/// wrapping and painting all see the transformed string — non-ASCII characters
/// are left unchanged by case mapping. Because `Style.text_transform` is
/// `TextTransform?` (an option over the enum which itself has a `None`
/// variant), passing `.text_transform(TextTransform::None)` stores
/// `Some(TextTransform::None)` and DOES override a base/inherited transform,
/// unlike leaving `Style.text_transform` as option `None`. Shorthands:
/// `.uppercase()`, `.lowercase()`, `.capitalize()`.
pub fn Style::text_transform(self : Style, v : TextTransform) -> Style {
  { ..self, text_transform: Some(v) }
}

///|
/// Shorthand for `.text_transform(TextTransform::Uppercase)` — sets
/// `text_transform` patch to `Some(Uppercase)` (ASCII `a-z` converted to `A-Z`).
///
/// Inherited by descendants and applied before text measurement and painting
/// (changes glyph widths where uppercase letters are wider). Only ASCII
/// letters are case-mapped. Use `.text_transform(TextTransform::None)` to
/// explicitly clear a text transform set by a base style. Does not mutate
/// `self` or change other text fields.
pub fn Style::uppercase(self : Style) -> Style {
  { ..self, text_transform: Some(Uppercase) }
}

///|
/// Shorthand for `.text_transform(TextTransform::Lowercase)` — sets
/// `text_transform` patch to `Some(Lowercase)` (ASCII `A-Z` converted to `a-z`).
///
/// Inherited and applied before text measurement and painting. ASCII-only
/// case mapping; non-ASCII text is unchanged. Use
/// `.text_transform(TextTransform::None)` to reset to unchanged casing over a
/// base patch. Leaves `font_weight`, `font_size` and other fields untouched.
pub fn Style::lowercase(self : Style) -> Style {
  { ..self, text_transform: Some(Lowercase) }
}

///|
/// Shorthand for `.text_transform(TextTransform::Capitalize)` — sets
/// `text_transform` patch to `Some(Capitalize)`.
///
/// Per `TextTransform` semantics in `types.mbt`, uppercases (ASCII) the first
/// character after each whitespace boundary; other characters are not
/// lowercased (input casing on non-initial letters is preserved). Inherited
/// and applied before layout measurement and painting. Use
/// `.text_transform(TextTransform::None)` to reset over a base patch.
pub fn Style::capitalize(self : Style) -> Style {
  { ..self, text_transform: Some(Capitalize) }
}

// ---- State overlays --------------------------------------------------------

///|
/// Sets the `hover` state overlay patch on `self` to `Some(s)` (replacing any
/// previous `hover` overlay field). When `resolve` runs with `flags` having
/// `hover == true`, `s` is applied via `apply_patch` on top of the resolved
/// base `style` — FIRST among state overlays, before `active`, `focus` and
/// `disabled`.
///
/// Semantics and caveats:
/// - Fields left `None` in `s` keep the base style's values (overlays are
///   partial patches, not complete styles).
/// - `.hover(s)` REPLACES `self.hover`: chaining `.hover(s1).hover(s2)` keeps
///   only `s2`. To combine hover patches, pass `s1.merge(s2)` to `.hover(...)`,
///   or combine whole styles with `.merge(...)` (which merges `hover` fields
///   recursively via `merge_opt`).
/// - `resolve` reads overlays only from the top-level `style` argument — a
///   `hover` field nested INSIDE `s` is not recursively activated.
/// - Overlays resolve to concrete `ComputedStyle` fields (they are not stored
///   on `ComputedStyle` and are not passed down to children's `resolve` as
///   patches). In `@ui`, `Session` supplies per-node `StateFlags` from pointer
///   hover (and `disabled` attr); passing `flags` manually works in tests and
///   headless code. Overlays can set layout properties too, which re-layouts
///   when active — paint-only overlays (`bg`, `opacity`, `shadow`) avoid layout
///   shifts. Pair with `.transition(...)` on base style to animate hover
///   transitions on the runtime clock.
///
/// Example:
/// ```mbt nocheck
/// let button_style = Style::new()
///   .bg(Color::rgb(137, 180, 250))
///   .hover(Style::new().bg(Color::rgb(120, 160, 240)))
///   .focus(Style::new().underline())
///   .active(Style::new().opacity(0.85))
///   .disabled(Style::new().opacity(0.5))
/// let flags = { ..StateFlags::none(), hover: true, focus: true }
/// let cs = resolve(button_style, flags=flags)
/// ignore(cs)
/// ```
pub fn Style::hover(self : Style, s : Style) -> Style {
  { ..self, hover: Some(s) }
}

///|
/// Sets the `active` (pressed) state overlay patch to `Some(s)` (replacing
/// `self.active`), applied by `resolve` when `flags.active` is `true` AFTER
/// `hover` and BEFORE `focus` and `disabled`.
///
/// When several state flags are true simultaneously, later overlays win on
/// fields they set (`disabled` > `focus` > `active` > `hover` > base `style`),
/// while `None` fields in `s` keep values from earlier layers. Like `.hover(s)`
/// and the other state builders, `.active(s)` replaces the `active` field
/// rather than merging with a previous `.active(...)` call — pass
/// `s1.merge(s2)` or use whole-style `.merge(...)` to combine. Applied via
/// `apply_patch`, so `s`'s own nested `active`/`hover` fields are ignored by
/// that overlay application. Leaves `self` unmodified.
pub fn Style::active(self : Style, s : Style) -> Style {
  { ..self, active: Some(s) }
}

///|
/// Sets the `focus` state overlay patch to `Some(s)` (replacing `self.focus`),
/// applied by `resolve` when `flags.focus` is `true` AFTER `hover` and `active`
/// and BEFORE `disabled`.
///
/// `s`'s `Some` fields override base/hover/active results, and its `None`
/// fields inherit those results. Typically used for focus rings (`.border`,
/// `.shadow`) or focus background tints — if you change `border` widths or
/// `padding` here, crater layout will shift when focus toggles (keeping border
/// width constant between base and focus avoids geometry changes). Replaces
/// any previous `.focus(...)` overlay field outright (`merge` on whole styles
/// merges `focus` patches recursively instead). Only top-level `style.focus`
/// is consulted by `resolve`.
pub fn Style::focus(self : Style, s : Style) -> Style {
  { ..self, focus: Some(s) }
}

///|
/// Sets the `disabled` state overlay patch to `Some(s)` (replacing
/// `self.disabled`), applied LAST among state overlays by `resolve` when
/// `flags.disabled` is `true` (after `hover`, `active` and `focus`).
///
/// Because it runs last, `s`'s `Some` fields win over base and all other active
/// state overlays on the same properties (`opacity`, `bg` or `fg` are common
/// disabled-dimming choices); fields left `None` in `s` keep prior values.
/// In pure `@style` `resolve`, this method ONLY attaches a visual style patch
/// selected by `StateFlags.disabled` — `resolve` itself does not set
/// `pointer_events` or block events unless `s` explicitly patches
/// `pointer_events(false)`. In `@ui` sessions, `StateFlags.disabled` (including
/// the HTML `disabled` attribute) is also consulted by focus/hit/disabled
/// checks. Replaces previous `disabled` overlay rather than merging it; `self`
/// is not mutated.
pub fn Style::disabled(self : Style, s : Style) -> Style {
  { ..self, disabled: Some(s) }
}


// ---- Animations -------------------------------------------------------------

///|
/// Sets the CSS-style `transition` declarations patch to `Some(transitions)`
/// (`Array[Transition]`). REPLACES the entire transition list on `self` (and
/// on apply replaces `ComputedStyle.transition` as a whole — never appends
/// and never merges element-by-element).
///
/// `Transition` values (`anim.mbt`) are built with
/// `Transition::new(property, duration_ms, easing?=..., delay_ms?=...)` or
/// `Transition::every(duration_ms, ...)` (wildcard `"all"`):
/// - `property` (`String`) is a CSS property NAME such as `"opacity"`,
///   `"background-color"`, `"width"`, `"transform"`, or `transition_all`
///   (`"all"`, also `"*"` wildcard; aliases like `"bg"`/`"radius"` are
///   recognised by `@ui`'s `anim_runtime.mbt`). Comma-separated property
///   lists are supported by the runtime (`Transition.property` doc).
/// - `duration_ms` (`Int` milliseconds) must be `> 0` for a transition to
///   trigger (`anim_runtime.mbt` skips `duration_ms <= 0`).
/// - `easing` defaults to `Easing::Ease` and `delay_ms` (milliseconds) to `0`;
///   customize via labeled args or `.with_easing(...)`/`.with_delay(...)`.
/// - Use `Transition::every(ms)` or `transition_all` to transition all
///   animatable properties.
/// `resolve` and `apply_patch` do NOT run the animation themselves — they only
/// store the declarations on `ComputedStyle.transition` (initial `[]`). The
/// `@ui` runtime drives interpolation between old and new computed styles on
/// the virtual clock (`Session::tick` in headless mode). Pass `[]` to
/// explicitly clear transitions inherited from a base `Style` (`None` leaves
/// them unchanged). Contrast `.animation(anim)` which APPENDS to the animation
/// list rather than replacing it.
pub fn Style::transition(self : Style, transitions : Array[Transition]) -> Style {
  { ..self, transition: Some(transitions) }
}

///|
/// Appends one keyframe `anim` (`Animation` from `anim.mbt`) to the END of this
/// style's `animation` list, returning a new `Style` with `animation:
/// Some(next)`.
///
/// Unlike `.transition(...)` (which replaces its list) and `.shadows(...)`
/// (which replaces shadows), `.animation(anim)` accumulates: calling
/// `.animation(a1).animation(a2)` yields `[a1, a2]` (both play concurrently
/// on the node). It builds a FRESH array copying previous entries, so `self`
/// and any shared base `Style` are never mutated. Note that on apply in
/// `apply_patch`, a `Some` `animation` list still replaces `ComputedStyle`'s
/// whole animation list — the append happens at `Style` build time. There is
/// no clear-animations builder; use a record update such as
/// `{ ..s, animation: Some([]) }` to explicitly set an empty list that
/// overrides a base's list on `merge`/`apply_patch`.
///
/// `Animation` values carry `keyframes`, `duration_ms` (per iteration, `Int`
/// ms), `easing` (`Easing::Ease` default), `delay_ms` (`0` default), `iterations`
/// (`1.0` default; negative e.g. `-1.0` = infinite loop, fractional allowed),
/// `direction` (`AnimDirection::Normal` default) and `fill_mode`
/// (`FillMode::None` default) — customize with `Animation::new(...)` labeled
/// args or `.with_easing`/`.with_delay`/`.with_iterations`/`.with_direction`/
/// `.with_fill` in `anim.mbt`. Driven by the `@ui` runtime clock.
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
/// Convenience that appends a keyframe animation built as
/// `Animation::new(keyframes, duration_ms)` via `self.animation(...)`.
///
/// Because it delegates to `.animation(...)`, it APPENDS to any animations
/// already on `self` (does not replace them) and copies into a fresh list
/// without mutating `self`.
///
/// Parameters:
/// - `keyframes` is a `Keyframes` value created by
///   `Keyframes::new(name, [(offset, patch), ...])` (`anim.mbt`), where each
///   `offset` is a progress FRACTION in `0.0..1.0` (`0.0` = start, `1.0` = end
///   — clamped to `[0, 1]` and sorted by `Keyframes::new`), and each frame's
///   `Style` is a patch applied over the node's base style. Missing start/end
///   frames fall back to `base` during sampling.
/// - `duration_ms` (`Int`) is the duration of ONE iteration in milliseconds.
///
/// Defaults inherited from `Animation::new` here: single play (`iterations`
/// `1.0`), `Easing::Ease` easing, `delay_ms` `0`, `AnimDirection::Normal`
/// direction, and `FillMode::None` fill mode (no keyframe values applied
/// before start or held after the animation ends). For looping, holding the
/// final frame, or custom timing use `.animation(Animation::new(...))` with
/// `iterations=`/`fill_mode=` (e.g. `fill_mode=FillMode::Forwards`) or chain
/// `.with_iterations(...)` / `.with_fill(...)` on an `Animation` value.
pub fn Style::keyframes(self : Style, keyframes : Keyframes, duration_ms : Int) -> Style {
  self.animation(Animation::new(keyframes, duration_ms))
}


// ---- Transform / filter -----------------------------------------------------

///|
/// Sets the `transform` patch to `Some(t)` where `t` is a `Transform` value
/// (`transform.mbt` — an ordered `funcs : Array[TransformFunc]` list, or
/// identity `Transform::new()`), replacing the WHOLE `transform` list on `self`.
///
/// Behaviour:
/// - Functions in `t` are applied around `transform_origin` (default
///   `Origin::center()` = `50% 50%`, configurable via `.transform_origin(o)`).
///   To combine multiple transforms into one `t`, chain `Transform` values
///   with `.then(other)` (`Transform::translate(x, y).then(Transform::rotate(d))`)
///   or build from an array with `Transform::from_funcs([...])`.
/// - Applies to painting of the element and its descendants (non-empty
///   transforms render through an offscreen layer sampled with a 2D affine
///   matrix or 3D projective homography) and to hit testing (pointer position
///   mapped by the inverse transform before containment checks). Parent
///   `.perspective(d)` is prepended to the homography for 3D depth.
/// - Does NOT affect crater layout: `LayoutBox` positions and sizes and
///   sibling flow positions are unchanged (transforms are paint/hit-test only).
///
/// Important contrast with shorthands AND filters: every transform shorthand
/// on `Style` (`.translate`, `.rotate`, `.scale`, etc.) OVERWRITES `self.transform`
/// with a single-function `Transform`, so `.translate(10.0, 0.0).rotate(45.0)`
/// keeps only `rotate(45)` (whereas `.filter(...)` shorthands APPEND!). Use
/// `Transform::then` and pass the combined value to `.transform(t)` when you
/// want multiple functions together. `.transform(Transform::new())` explicitly
/// resets a transform patch to identity on `self`.
///
/// Example:
/// ```mbt nocheck
/// let combined = Transform::translate(10.0, 0.0).then(Transform::rotate(15.0))
/// let card = Style::new().transform(combined).transform_origin(Origin::center())
/// let only_rotated = card.rotate(45.0)
/// ignore(card)
/// ignore(only_rotated)
/// ```
pub fn Style::transform(self : Style, t : Transform) -> Style {
  { ..self, transform: Some(t) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::translate(x, y)`
/// (a single `Translate(Px(x), Px(y))` function list) — offsets the element
/// and its painted subtree by `x` horizontal and `y` vertical logical pixels
/// (`Double`, negative values move left/up).
///
/// Affects painting (offscreen transform layer) and inverse-mapped hit
/// testing, never crater layout box coordinates. Unlike `Transform` `Translate`
/// which can take percentage `Dim` values for offsets relative to the element's
/// OWN size, this convenience method takes pixels only (use `.transform(...)`
/// with `Transform::from_funcs` for percentage `Translate` functions).
///
/// WARNING on chaining: overwrites any previous transform on `self` — chaining
/// `.translate(x, y).rotate(deg)` discards the translation. For combined
/// transforms build one `Transform` with `Transform::then` and call
/// `.transform(...)` once.
pub fn Style::translate(self : Style, x : Double, y : Double) -> Style {
  { ..self, transform: Some(Transform::translate(x, y)) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::rotate(deg)`
/// (`[Rotate(deg)]`): 2D rotation by `deg` DEGREES (not radians) clockwise in
/// the y-down screen plane around `transform_origin` (default center
/// `50% 50%`).
///
/// Affects painting and inverse-transformed hit testing, never crater layout
/// geometry. `0.0` produces an identity rotation function (still a non-empty
/// `funcs` list of length 1). Overwrites any previous `transform` functions on
/// `self` — combine with translation/scale via `Transform::then` and
/// `.transform(...)` if multiple functions must compose. For 3D X-axis rotation
/// use `.rotate_x(...)`; rotation direction around other origins can be set
/// with `.transform_origin(...)`.
pub fn Style::rotate(self : Style, deg : Double) -> Style {
  { ..self, transform: Some(Transform::rotate(deg)) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::scale(s)`
/// (`[Scale(s, s)]`): uniform 2D scale by factor `s` (`Double`) around
/// `transform_origin` (`1.0` = identity, `0.5` = half scale, `2.0` = double
/// scale).
///
/// Scale factors are stored unclamped (negative `s` flips both axes). Applies
/// to painting and inverse-mapped hit testing only — layout box sizes and
/// positions in `LayoutBox` do not change. Overwrites previous `transform`
/// functions on `self` (e.g. discards an earlier `.translate(...)` on the same
/// chain); use `.scale_xy(x, y)` for different horizontal/vertical factors or
/// `Transform::then` + `.transform(...)` to compose multiple functions.
pub fn Style::scale(self : Style, s : Double) -> Style {
  { ..self, transform: Some(Transform::scale(s)) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::scale_xy(x, y)`
/// (`[Scale(x, y)]`): non-uniform 2D scale with horizontal factor `x` and
/// vertical factor `y` around `transform_origin` (`1.0` per axis = identity).
///
/// Factors are unclamped `Double` values. Affects painting (offscreen layer)
/// and inverse-transformed hit testing; never affects crater layout sizes.
/// Overwrites any previous `transform` on `self` rather than appending to it
/// (unlike `.filter` which appends). Compare `.scale(s)` (same factor for `x`
/// and `y`) and `Transform` `ScaleX`/`ScaleY` single-axis functions for
/// one-axis-only lists via `.transform(...)`.
pub fn Style::scale_xy(self : Style, x : Double, y : Double) -> Style {
  { ..self, transform: Some(Transform::scale_xy(x, y)) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::skew(x, y)`
/// (`[Skew(x, y)]`): 2D skew by `x` degrees horizontally and `y` degrees
/// vertically around `transform_origin` (default center).
///
/// Angles are in DEGREES; `transform.mbt` computes skew matrix terms using
/// `tan` of each angle. Affects painting and hit testing only — does not change
/// layout box positions or sizes. Overwrites previous `transform` patch on
/// `self` (like all transform shorthands — compose with `.then` and
/// `.transform(...)` for multi-function transforms).
pub fn Style::skew(self : Style, x : Double, y : Double) -> Style {
  { ..self, transform: Some(Transform::skew(x, y)) }
}

///|
/// Appends ONE `Filter` function `f` to the `filter` list of `self`, returning
/// a new `Style` with `filter: Some(out)` containing a copy of prior filters
/// plus `f` at the end.
///
/// Contrast with the other collection setters:
/// - `.filter(f)` and ALL filter shorthands (`.blur`, `.brightness`, etc.)
///   APPEND — so `.blur(2.0).brightness(1.2)` produces `[Blur(2.0),
///   Brightness(1.2)]`. (This is the opposite of `transform` shorthands, which
///   overwrite!)
/// - `.filters(fs)` REPLACES the entire list with `fs` (pass `[]` to clear).
/// - `merge` on `Style` replaces a `Some` `filter` array wholesale.
/// `f` is a `Filter` enum variant from `transform.mbt`: `Blur`, `Brightness`,
/// `Contrast`, `Grayscale`, `Sepia`, `Invert`, `Saturate`, `HueRotate`,
/// `Opacity(amount)` (alpha multiplier `0..1` — available here as
/// `.filter(Opacity(0.5))` even though there is no dedicated builder for it),
/// or `DropShadow(shadow)`. On resolve the whole list is stored on
/// `ComputedStyle.filter` and applied sequentially on the same offscreen layer
/// of the element and its descendants in list order (paint-time filtering;
/// layout geometry is unchanged). `self` and its array are never mutated.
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
/// Replaces the whole `filter` list on `self` with a FRESH COPY of `fs`
/// (`Array[Filter]`) — `Some(out)` where `out` contains all elements of `fs`
/// copied into a new array (later mutations of caller's `fs` array would not
/// alter the stored patch's list).
///
/// Contrast `.filter(f)` (appends one filter to existing list) and `merge`
/// (replaces list with `other`'s array reference when `Some`). Because `fs`
/// becomes `Some` on `Style.filter`, `apply_patch` overwrites
/// `ComputedStyle.filter` with this list. Pass `[]` to explicitly clear all
/// filters over a merged base style (an empty `Style::new()` has `filter: None`
/// and leaves base filters in place). Filters run sequentially on one
/// offscreen layer in array order without changing layout box sizes.
pub fn Style::filters(self : Style, fs : Array[Filter]) -> Style {
  let out : Array[Filter] = []
  for i = 0; i < fs.length(); i = i + 1 {
    out.push(fs[i])
  }
  { ..self, filter: Some(out) }
}

///|
/// Shorthand equivalent to `.filter(Blur(sigma))` — APPENDS `Filter::Blur`
/// to the current `filter` list (does not replace existing filters or mutate
/// `self`).
///
/// `sigma` is the Gaussian blur radius / standard deviation in logical pixels
/// (`Double`; `transform.mbt` describes `Blur(sigma)` with standard deviation
/// `sigma`, and `0.0` = identity — paint kernels skip `sigma <= 0.0`). Larger
/// `sigma` softens the rendered offscreen layer of the element and its
/// descendants more strongly. Chainable with other filter shorthands:
/// `.blur(4.0).saturate(1.5)` blurs first, then saturates on the same layer.
/// Affects paint only, never crater layout sizes. See `.backdrop_blur` for
/// blurring pixels BEHIND the box instead of the element itself.
pub fn Style::blur(self : Style, sigma : Double) -> Style {
  self.filter(Blur(sigma))
}

///|
/// Shorthand equivalent to `.filter(Brightness(factor))` — APPENDS
/// `Brightness(factor)` to the `filter` list on `self` (keeps earlier filters).
///
/// `factor` (`Double`) multiplies RGB channels by `factor` (`transform.mbt`):
/// `1.0` is identity (no change), `0.0` produces black, values `> 1.0` brighten
/// and `0.0..1.0` darken; alpha channel is unchanged. Applied to the offscreen
/// layer of the element and its descendants in sequence with any other
/// chained filters. Non-destructive to `self` and does not affect layout.
pub fn Style::brightness(self : Style, factor : Double) -> Style {
  self.filter(Brightness(factor))
}

///|
/// Shorthand equivalent to `.filter(Contrast(factor))` — APPENDS
/// `Contrast(factor)` to the `filter` list on `self` (keeps earlier filters).
///
/// `factor` (`Double`) scales colour channels around midpoint `0.5` via
/// `(c - 0.5) * factor + 0.5` (`transform.mbt` and filter kernel semantics):
/// `1.0` is identity, `0.0` collapses colours to uniform mid-grey, values
/// `> 1.0` increase contrast. Applied on the element's offscreen layer after
/// previously chained filters; never affects crater layout. Non-mutating on
/// `self`.
pub fn Style::contrast(self : Style, factor : Double) -> Style {
  self.filter(Contrast(factor))
}

///|
/// Shorthand equivalent to `.filter(Grayscale(amount))` — APPENDS
/// `Grayscale(amount)` to the `filter` list on `self` (keeps earlier filters).
///
/// `amount` (`Double`) blends the rendered layer toward luminance grey:
/// `0.0` is identity, `1.0` full greyscale, intermediate values blend
/// linearly; per `transform.mbt` semantics `amount` is clamped to `0..1` when
/// applied (values outside `0..1` saturate at the endpoints). Chainable with
/// other filters in append order; affects painting only, not layout. `self`
/// is not modified.
pub fn Style::grayscale(self : Style, amount : Double) -> Style {
  self.filter(Grayscale(amount))
}

///|
/// Shorthand equivalent to `.filter(Sepia(amount))` — APPENDS `Sepia(amount)`
/// to the `filter` list on `self` (keeps earlier filters).
///
/// `amount` (`Double`) blends colours toward a sepia tone: `0.0` identity,
/// `1.0` full sepia, fractional values partial blend (`amount` clamped to
/// `0..1` in filter effect per `transform.mbt`). Appended filters run in
/// sequence on the shared offscreen layer of element and descendants; layout
/// is unaffected and `self` is unchanged.
pub fn Style::sepia(self : Style, amount : Double) -> Style {
  self.filter(Sepia(amount))
}

///|
/// Shorthand equivalent to `.filter(Invert(amount))` — APPENDS `Invert(amount)`
/// to the `filter` list on `self` (keeps earlier filters).
///
/// `amount` (`Double`) blends colour channels toward inverted `1 - c`:
/// `0.0` is identity, `1.0` fully inverted colours (`amount` clamped to `0..1`
/// in filter effect per `transform.mbt`). Appends in chain order on the
/// element's offscreen filter layer; does not alter layout geometry or mutate
/// `self`.
pub fn Style::invert(self : Style, amount : Double) -> Style {
  self.filter(Invert(amount))
}

///|
/// Shorthand equivalent to `.filter(Saturate(factor))` — APPENDS
/// `Saturate(factor)` to the `filter` list on `self` (keeps earlier filters).
///
/// `factor` (`Double`) scales colour saturation around luminance
/// (`transform.mbt`): `1.0` is identity, `0.0` desaturates to greyscale,
/// values `> 1.0` intensify colours. Appended to any filters already on
/// `self` and run sequentially on the offscreen layer; paint-only effect,
/// no layout impact, non-mutating. Compare `.backdrop_saturate(factor)`
/// which saturates pixels BEHIND the element instead.
pub fn Style::saturate(self : Style, factor : Double) -> Style {
  self.filter(Saturate(factor))
}

///|
/// Shorthand equivalent to `.filter(HueRotate(deg))` — APPENDS `HueRotate(deg)`
/// to the `filter` list on `self` (keeps earlier filters).
///
/// `deg` is the hue rotation angle in DEGREES (`Double`, not radians),
/// rotating hues through a colour matrix (`0.0` = identity, `360.0` = full
/// turn; `transform.mbt`). Appended in filter chain order on the element's
/// offscreen layer along with its descendants. Affects painting only and
/// leaves `self` unchanged.
pub fn Style::hue_rotate(self : Style, deg : Double) -> Style {
  self.filter(HueRotate(deg))
}

///|
/// Shorthand equivalent to `.filter(DropShadow(shadow))` — APPENDS
/// `DropShadow(shadow)` to the `filter` list on `self` (keeps earlier filters).
///
/// `shadow` is a `Shadow` value (`types.mbt`, built with `Shadow::new(...)`) —
/// per `Filter::DropShadow` semantics (`transform.mbt`), it casts a shadow
/// from the rendered layer's ALPHA SHAPE using `shadow`'s pixel offsets `x`/`y`,
/// blur radius `blur` and `color` (rather than a plain rectangle).
///
/// Compare with `.shadow(s)` / `.shadows(...)` which set CSS `box-shadow` on
/// `ComputedStyle.shadow`: box-shadow follows the border box (and rounded
/// corners) and supports `inset`/`spread`, whereas `drop_shadow` filters the
/// offscreen alpha layer and APPENDS to `filter` (so chaining `.drop_shadow`
/// stacks multiple filters instead of replacing a box-shadow list). Both are
/// paint-only and do not affect layout dimensions.
pub fn Style::drop_shadow(self : Style, shadow : Shadow) -> Style {
  self.filter(DropShadow(shadow))
}


// ---- P5 additions: corners / origin / 3D / clip / backdrop / blend ---------

///|
/// Sets explicit per-corner border radii patch `corners` to `Some(c)` where
/// `c` is a `Corners` struct (`types.mbt`) with `top_left`, `top_right`,
/// `bottom_right` and `bottom_left` radii in PIXELS (`0.0` = square corner).
///
/// Build `Corners` with `Corners::new(top_left, top_right, bottom_right,
/// bottom_left)` (clockwise order starting at top-left), `Corners::all(r)`
/// (same `r` px on all four), `Corners::zero()`, or copy helpers such as
/// `c.top_left(r)` / `c.top_right(r)` / `c.bottom_right(r)` / `c.bottom_left(r)`
/// (each returns a new `Corners` with only that corner changed).
///
/// Precedence on resolve (`apply_patch` applies `border` -> `radius` ->
/// `corners` in fixed field order, independent of builder call order):
/// - Whenever `self.corners` is `Some(c)`, `c` wins for `ComputedStyle.corners`,
///   `corners4()` and `to_crater_style` border radii — EVEN IF `.radius(r)` was
///   chained after `.corners(c)` or `corners` was inherited from a base
///   `Style` in `merge`.
/// - Unlike `.radius(r)`, `.corners(c)` writes ONLY the `corners` field —
///   `border` and `radius` patches on `self` are unchanged (so
///   `ComputedStyle.border.radius` keeps its prior value while `corners4()`
///   uses `c`).
/// Values are pixel `Double` lengths (stored unclamped; pass `>= 0.0`), rounded
/// radii participate in rounded border/background painting and overflow child
/// clipping. Once set, `ComputedStyle.corners` cannot be reset to `None` via a
/// `Style` patch (see `apply_patch`). For one shared value on all corners,
/// `.radius(r)` also updates `border.radius` and is more concise.
pub fn Style::corners(self : Style, c : Corners) -> Style {
  { ..self, corners: Some(c) }
}

///|
/// Shorthand equivalent to `.corners(Corners::new(top_left, top_right,
/// bottom_right, bottom_left))` — sets `corners` patch to `Some` of those four
/// pixel radii in CSS clockwise order `(top_left, top_right, bottom_right,
/// bottom_left)` starting at the top-left corner.
///
/// All four arguments are required positional `Double` pixel lengths (stored
/// unclamped; pass non-negative radii). Sets ONLY `corners` on the returned
/// `Style` (`radius` and `border` patches stay as they were on `self`).
///
/// Compare `.radius(r)` and `.corners(...)`:
/// - Against `.radius(r)`: `.radius(r)` sets ONE uniform `r` and on apply also
///   updates `border.radius = r`, whereas `.corner_radius(r, r, r, r)` sets
///   only `corners`. When `corners` is `Some` it always wins over `radius` in
///   `apply_patch`/`corners4()` regardless of chaining order.
/// - Against `.corners(c)`: identical result for `corners`, just without
///   constructing the `Corners` value yourself.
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
/// Sets CSS `transform-origin` pivot patch to `Some(o)` where `o` is an
/// `Origin` struct (`types.mbt`) with `x : Dim` and `y : Dim` coordinates
/// within the element's border box (`x` measured from left edge, `y` from top
/// edge).
///
/// `Origin` constructors and helpers in `types.mbt`:
/// - `Origin::center()` — `50% 50%` (the resolved initial default).
/// - `Origin::percent(x, y)` — `Dim::Percent` in `0..100` units (`50.0` = 50%,
///   `0.0` left/top, `100.0` right/bottom — NOT `0..1` fractions).
/// - `Origin::px(x, y)` — `Dim::Px` pixel offsets from the box's top-left.
/// - `Origin::top_left()`, `Origin::top_right()`, `Origin::bottom_left()`,
///   `Origin::bottom_right()` — corner pivots.
/// - `Origin::new(x_dim, y_dim)` — explicit `Dim` values (`Dim::Auto` resolves
///   to 50% per `Origin` doc in `types.mbt`).
///
/// The pivot determines the fixed point of `transform` functions (rotation,
/// scale, skew, 3D rotations) via `to_homography_origin(w, h, origin)` — it
/// affects painting and inverse-mapped hit testing, NOT crater layout
/// positions, and does not itself apply any transform. Only overwrites
/// `transform_origin` on `self`; `transform` list is preserved.
pub fn Style::transform_origin(self : Style, o : Origin) -> Style {
  { ..self, transform_origin: Some(o) }
}

///|
/// Sets CSS `perspective` depth patch to `Some(d)` (`d` in `Double` pixels),
/// which `apply_patch` writes as `ComputedStyle.perspective = Some(d)`.
///
/// CSS `perspective` applies to a PARENT's CHILDREN 3D transforms, not to the
/// element's own flat box: in `@ui` (`node_homography` in `runtime.mbt`), for a
/// child whose parent's computed `perspective` is `Some(d)` with `d > 0.0`,
/// `TransformFunc::Perspective(d)` is prepended ahead of the child's own
/// `transform` functions when building the child's projective homography
/// (around the child's `transform_origin`). Consequently:
/// - Chain `.perspective(...)` on the PARENT container's `Style`, and
///   `.rotate_x(...)`/`.rotate_y(...)`/`.translate_z(...)`/`.transform(...)` on
///   the CHILDREN.
/// - Only positive `d > 0.0` activates perspective (`d <= 0.0` is stored but
///   skipped by homography building). Smaller positive `d` gives stronger
///   depth foreshortening (`Perspective(d)` denominator `w = 1 - z/d`).
/// - Initial `ComputedStyle.perspective` is `None`; once set to `Some`, a
///   `Style` patch cannot reset it back to `None` (`None` in `Style` means
///   unchanged — use a `ComputedStyle` record update to clear directly).
/// Does not alter layout box sizes or positions.
pub fn Style::perspective(self : Style, d : Double) -> Style {
  { ..self, perspective: Some(d) }
}

///|
/// Sets CSS `clip-path` shape patch to `Some(cp)` where `cp` is a `ClipPath`
/// enum value (`types.mbt`), masking the element AND its descendants for both
/// painting (layer alpha mask) and hit testing (`fx_clip_contains` in hit
/// testing rejects points outside the shape). Does NOT affect crater layout
/// boxes — the box keeps its layout position/size and only painting/hit area
/// are clipped.
///
/// CRITICAL UNITS (`types.mbt` `ClipPath`):
/// - `ClipPath::inset(top, right, bottom, left, round?=0.0)` (or
///   `ClipPath::inset_all(v, round?=0.0)` / `Inset(...)` variant): insets from
///   each border-box edge AND `round` corner radius are in PIXELS — NOT
///   percentages.
/// - `ClipPath::circle(radius_pct, cx_pct?=50.0, cy_pct?=50.0)` (or `Circle`):
///   percentages — `radius_pct` is percent of `hypot(w, h) / sqrt(2)` (centre
///   `(cx_pct, cy_pct)` defaults to `50%` `50%` of box width/height).
/// - `ClipPath::ellipse(rx_pct, ry_pct, cx_pct?=50.0, cy_pct?=50.0)` (or
///   `Ellipse`): `rx_pct` percent of box width, `ry_pct` percent of box
///   height, centre in `0..100` percent of box width/height.
/// - `ClipPath::polygon(points)` (or `Polygon(points)`): `points` is an
///   `Array[(Double, Double)]` of `(x_pct, y_pct)` vertex pairs in `0..100`
///   percentages of box width and height (copied into a new array by
///   `ClipPath::polygon`).
/// Percentages are `0..100` units throughout (`50.0` = 50%). Initial resolved
/// `clip_path` is `None`; replaces `clip_path` patch on `self`, and once set on
/// `ComputedStyle` cannot be cleared back to `None` by a `Style` patch.
pub fn Style::clip_path(self : Style, cp : ClipPath) -> Style {
  { ..self, clip_path: Some(cp) }
}

///|
/// Sets CSS `mix-blend-mode` compositing patch to `Some(m)` where `m` is a
/// `MixBlendMode` enum value from `types.mbt` (16 variants: `MixBlendMode::Normal`
/// plus `Multiply`, `Screen`, `Overlay`, `Darken`, `Lighten`, `ColorDodge`,
/// `ColorBurn`, `HardLight`, `SoftLight`, `Difference`, `Exclusion`, `Hue`,
/// `Saturation`, `Color` and `Luminosity`).
///
/// `MixBlendMode::Normal` (initial resolved default) is standard source-over
/// alpha compositing with no colour blending. Non-`Normal` modes cause the
/// element and its descendants to be painted as an isolated offscreen layer
/// which is then composited against the backdrop pixels using that blend mode
/// (`style-reference.md` blend layer semantics). Not inherited as a field from
/// `parent` in `resolve` and never affects crater layout geometry. Only writes
/// `mix_blend_mode` on the returned `Style` (`self` unchanged).
pub fn Style::mix_blend_mode(self : Style, m : MixBlendMode) -> Style {
  { ..self, mix_blend_mode: Some(m) }
}

///|
/// Appends ONE `Filter` function `f` to the `backdrop` (`backdrop-filter`)
/// list on `self` and returns a new `Style` with `backdrop: Some(out)` where
/// `out` is a fresh array copy of prior backdrop filters plus `f`.
///
/// Differences from related builders:
/// - `.backdrop_filter(f)` and backdrop shorthands (`.backdrop_blur`,
///   `.backdrop_saturate`) APPEND to `self.backdrop` (chaining stacks
///   multiple backdrop functions in call order).
/// - `.backdrop_filters(fs)` REPLACES the whole list (pass `[]` to clear).
/// - `merge` on `Style` replaces `Some` `backdrop` lists wholesale, and on
///   apply `apply_patch` sets `ComputedStyle.backdrop` to the whole list.
///
/// CSS `backdrop-filter` effect in `@ui` (`style-reference.md`): filters pixels
/// BEHIND the element within its border box (sampling background pixels around
/// the box, masked/feathered by the element's corner radii and `clip_path`)
/// BEFORE the element itself is painted. Use any `Filter` variant (typically
/// `Blur(sigma)` or `Saturate(factor)`). Compare `.filter(f)` which filters the
/// element's OWN rendered content and descendants rather than the scenery
/// behind it. Pair with a translucent background `.bg(Color::rgba(...))` so the
/// filtered backdrop is visible through the box; classic frosted glass is
/// `.backdrop_blur(sigma)` on a translucent card. Paint-only, layout unchanged,
/// `self` and its array never mutated (resolved initial list is `[]`).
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
/// Replaces the whole `backdrop` (`backdrop-filter`) list on `self` with a
/// FRESH COPY of `fs` (`Array[Filter]`, copied element-by-element into `out`
/// then stored as `Some(out)`).
///
/// Contrast `.backdrop_filter(f)` which appends one filter to the existing
/// list. On apply (`apply_patch`) `Some` sets `ComputedStyle.backdrop` to this
/// list (resolved initial is `[]`), replacing any inherited-from-patch list.
/// Pass `[]` to explicitly remove backdrop filters from a merged base style
/// (merging `Style::new()` leaves base backdrop filters unchanged because
/// its `backdrop` field is option `None`). Filters apply in array order to
/// pixels behind the element's border box before the element paints; no
/// layout geometry change and `fs` itself is not aliased into the result.
pub fn Style::backdrop_filters(self : Style, fs : Array[Filter]) -> Style {
  let out : Array[Filter] = []
  for i = 0; i < fs.length(); i = i + 1 {
    out.push(fs[i])
  }
  { ..self, backdrop: Some(out) }
}

///|
/// Shorthand equivalent to `.backdrop_filter(Blur(sigma))` — APPENDS
/// `Filter::Blur(sigma)` to `backdrop` (keeps earlier backdrop filters and
/// leaves `self` unmodified).
///
/// `sigma` is the Gaussian blur radius / standard deviation in pixels
/// (`Double`; `0.0` = identity, values `<= 0.0` skipped by blur kernels — same
/// parameter meaning as `.blur(sigma)`). Blurs the scenery BEHIND the element
/// within its border box (masked/feathered by rounded corners `.radius(r)` /
/// `.corners(...)` and `clip_path`) rather than blurring the element's own
/// text or children (use `.blur(sigma)` for filtering the element's own
/// content). Commonly combined with a semi-transparent `.bg(Color::rgba(...))`
/// for frosted-glass panels. Paint-only; does not affect layout.
pub fn Style::backdrop_blur(self : Style, sigma : Double) -> Style {
  self.backdrop_filter(Blur(sigma))
}

///|
/// Shorthand equivalent to `.backdrop_filter(Saturate(factor))` — APPENDS
/// `Filter::Saturate(factor)` to `backdrop` (keeps earlier backdrop filters).
///
/// `factor` (`Double`) scales the saturation of pixels behind the element
/// within its border box around luminance: `1.0` identity, `0.0` greyscale
/// backdrop, values `> 1.0` boost background colour saturation. Appended in
/// call order on `self.backdrop` (e.g. `.backdrop_blur(8.0).backdrop_saturate(1.4)`
/// blurs first then saturates the backdrop, whereas reversing the chain
/// reverses that order). Affects only backdrop pixels behind the box — not
/// the element's own foreground — and has no layout effect. `self` unchanged.
pub fn Style::backdrop_saturate(self : Style, factor : Double) -> Style {
  self.backdrop_filter(Saturate(factor))
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::rotate_x(deg)`
/// (`[RotateX(deg)]`): 3D rotation by `deg` DEGREES around the X (horizontal)
/// axis around `transform_origin` (default `50% 50%` center).
///
/// Rendering paths (`transform.mbt` and `runtime.mbt` homography):
/// - Full projective homography used by the software compositor handles true
///   3D perspective rotation — strongest visual 3D effect when the PARENT
///   sets `.perspective(d)` (`d > 0` px).
/// - 2D affine `Transform::to_matrix` approximates `RotateX` as vertical
///   squash by `cos(deg)`.
/// Affects painting and inverse-transformed hit testing only, never crater
/// layout positions/sizes. Overwrites any previous `transform` functions on
/// `self` (like all transform shorthands — use `Transform::then` with
/// `.transform(...)` to combine rotate_x with rotate_y or translate).
pub fn Style::rotate_x(self : Style, deg : Double) -> Style {
  { ..self, transform: Some(Transform::rotate_x(deg)) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::rotate_y(deg)`
/// (`[RotateY(deg)]`): 3D rotation by `deg` DEGREES around the Y (vertical)
/// axis around `transform_origin` (default center).
///
/// In the projective homography compositor path, combines with a parent's
/// `.perspective(d)` (`d > 0` px) for real 3D depth foreshortening; in 2D
/// `Transform::to_matrix` it is approximated by horizontal squash `cos(deg)`.
/// Paint and inverse hit-test effect only — layout geometry is unchanged.
/// Overwrites prior `transform` patch on `self` rather than appending (compose
/// multiple rotations/translations into one `Transform` via `.then` and pass
/// to `.transform(...)`).
pub fn Style::rotate_y(self : Style, deg : Double) -> Style {
  { ..self, transform: Some(Transform::rotate_y(deg)) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::translate_z(z)`
/// (`[TranslateZ(z)]`): moves the element along the 3D Z axis by `z` pixels
/// (`Double`, positive `z` moves toward viewer under perspective projection).
///
/// In 2D `Transform::to_matrix`, `TranslateZ` is the IDENTITY matrix (pure
/// 2D projection ignores Z translation — `transform.mbt`). Z depth becomes
/// visible in the projective homography path, where pairing the parent with
/// `.perspective(d)` (`d > 0`) gives `w = 1 - z/d` perspective scaling. Does
/// not change layout coordinates or reserve space. Overwrites previous
/// `transform` functions on `self`.
pub fn Style::translate_z(self : Style, z : Double) -> Style {
  { ..self, transform: Some(Transform::translate_z(z)) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::translate_3d(x,
/// y, z)` (`[Translate3d(x, y, z)]`): 3D pixel translation by `x` horizontal,
/// `y` vertical and `z` depth pixels (all `Double`, in pixels not percent).
///
/// In 2D `Transform::to_matrix`, `z` is omitted (`Translate3d` maps to
/// `Matrix2D::translate(x, y)` per `transform.mbt`), while the full projective
/// homography path uses all three coordinates (especially expressive with
/// parent `.perspective(d)`). Affects painting and inverse hit testing only,
/// never crater layout. Overwrites any previous `transform` on `self` — use
/// `Transform::translate(...)` etc. combined with `.then` + `.transform(...)`
/// when chaining several transforms.
pub fn Style::translate_3d(self : Style, x : Double, y : Double, z : Double) -> Style {
  { ..self, transform: Some(Transform::translate_3d(x, y, z)) }
}

///|
/// Shorthand that REPLACES `self.transform` with `Transform::scale_3d(x, y, z)`
/// (`[Scale3d(x, y, z)]`): 3D scale factors along X, Y and Z (`Double`, `1.0`
/// per axis = identity) around `transform_origin` (default center).
///
/// `x` and `y` scale the 2D box appearance; `z` affects 3D depth only in the
/// full 3D/projective path (`transform.mbt` notes `sz` only affects 3D depth
/// in the full path), while 2D `to_matrix` uses `Scale(x, y)`. Factors are
/// unclamped. Paint and inverse-transformed hit testing only — layout box
/// sizes are not scaled. Overwrites earlier `transform` patch on `self`
/// (compare `.scale(s)` uniform 2D and `.scale_xy(x, y)` non-uniform 2D).
pub fn Style::scale_3d(self : Style, x : Double, y : Double, z : Double) -> Style {
  { ..self, transform: Some(Transform::scale_3d(x, y, z)) }
}
