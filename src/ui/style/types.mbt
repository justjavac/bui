// `@style` value types: colour, edges, dimensions, enumerations and paints.
// Pure MoonBit (no kit/C dependency); layout values are mapped to
// `mizchi/css` types in `bridge.mbt`.

///|
/// RGBA colour with 8-bit channels (`r`, `g` , `b` in `0..255` ) and alpha `a`
/// in `0..1` . Derived `Eq` compares all four components.
///
/// ```mbt nocheck
/// let brand = Color::rgb(30, 102, 245)
/// let translucent = brand.with_alpha(0.5)
/// ```
#derive(Eq)
pub(all) struct Color {
  /// Red channel in `0..255` .
  r : Int
  /// Green channel in `0..255` .
  g : Int
  /// Blue channel in `0..255` .
  b : Int
  /// Alpha opacity in `0..1` (`0.0` transparent, `1.0` opaque).
  a : Double
}

///|
/// Constructs an opaque colour (`a = 1.0`) from 8-bit RGB channels (`0..255`,
/// not clamped).
pub fn Color::rgb(r : Int, g : Int, b : Int) -> Color {
  { r, g, b, a: 1.0 }
}

///|
/// Constructs a colour from 8-bit RGB channels (`0..255`) and alpha `a` in
/// `0..1` (values are stored as given).
pub fn Color::rgba(r : Int, g : Int, b : Int, a : Double) -> Color {
  { r, g, b, a }
}

///|
/// Returns opaque white (`r = g = b = 255`, `a = 1.0` , `#ffffff` ).
pub fn Color::white() -> Color {
  { r: 255, g: 255, b: 255, a: 1.0 }
}

///|
/// Returns opaque black (`r = g = b = 0`, `a = 1.0` , `#000000` ).
pub fn Color::black() -> Color {
  { r: 0, g: 0, b: 0, a: 1.0 }
}

///|
/// Returns fully transparent black (`r = g = b = 0`, `a = 0.0` ).
pub fn Color::transparent() -> Color {
  { r: 0, g: 0, b: 0, a: 0.0 }
}

///|
/// Returns a copy of `self` with alpha set to `a` (`0..1`) and RGB channels
/// unchanged.
pub fn Color::with_alpha(self : Color, a : Double) -> Color {
  { r: self.r, g: self.g, b: self.b, a }
}

///|
fn hex_nibble(b : Int) -> Int? {
  if b >= 48 && b <= 57 {
    Some(b - 48)
  } else if b >= 97 && b <= 102 {
    Some(b - 87)
  } else if b >= 65 && b <= 70 {
    Some(b - 55)
  } else {
    None
  }
}

///|
fn hex_pair(s : String, i : Int) -> Int? {
  match (s.get_char(i), s.get_char(i + 1)) {
    (Some(a), Some(b)) =>
      match (hex_nibble(a.to_int()), hex_nibble(b.to_int())) {
        (Some(h), Some(l)) => Some(h * 16 + l)
        _ => None
      }
    _ => None
  }
}

///|
/// Parses `#rgb`, `#rrggbb` or `#rrggbbaa` (the leading `#` is optional).
pub fn Color::hex(text : String) -> Color? {
  let t = if text.length() > 0 && text.get_char(0) == Some('#') {
    text[1:].to_owned()
  } else {
    text
  }
  match t.length() {
    3 =>
      match (t.get_char(0), t.get_char(1), t.get_char(2)) {
        (Some(a), Some(b), Some(c)) =>
          match (hex_nibble(a.to_int()), hex_nibble(b.to_int()), hex_nibble(c.to_int())) {
            (Some(r), Some(g), Some(bl)) =>
              Some({ r: r * 17, g: g * 17, b: bl * 17, a: 1.0 })
            _ => None
          }
        _ => None
      }
    6 =>
      match (hex_pair(t, 0), hex_pair(t, 2), hex_pair(t, 4)) {
        (Some(r), Some(g), Some(bl)) => Some({ r, g, b: bl, a: 1.0 })
        _ => None
      }
    8 =>
      match (hex_pair(t, 0), hex_pair(t, 2), hex_pair(t, 4), hex_pair(t, 6)) {
        (Some(r), Some(g), Some(bl), Some(a)) =>
          Some({ r, g, b: bl, a: a.to_double() / 255.0 })
        _ => None
      }
    _ => None
  }
}

///|
/// Formats as CSS colour text: `"#rrggbb"` (lowercase hex, channels clamped to
/// `0..255` ) when `a >= 0.999` , otherwise `"rgba(r,g,b,a)"` with clamped
/// integer channels.
pub fn Color::to_css(self : Color) -> String {
  if self.a >= 0.999 {
    "#" + hex2(self.r) + hex2(self.g) + hex2(self.b)
  } else {
    "rgba(" +
    self.r.clamp(min=0, max=255).to_string() +
    "," +
    self.g.clamp(min=0, max=255).to_string() +
    "," +
    self.b.clamp(min=0, max=255).to_string() +
    "," +
    self.a.to_string() +
    ")"
  }
}

///|
fn hex2(v : Int) -> String {
  let n = v.clamp(min=0, max=255)
  let digits = "0123456789abcdef"
  let hi = (n / 16) & 15
  let lo = n & 15
  digits[hi:hi + 1].to_owned() + digits[lo:lo + 1].to_owned()
}

///|
/// A dimension: automatic, pixels or a percentage of the parent.
#derive(Eq)
pub(all) enum Dim {
  /// Automatic size (`auto`), resolved by the layout algorithm.
  Auto
  /// Fixed length in logical pixels.
  Px(Double)
  /// Percentage of the parent's corresponding size in `0..100` units (`50.0` =
  /// 50%).
  Percent(Double)
}

///|
/// Constructs a fixed pixel dimension `Px(v)` where `v` is in pixels.
pub fn Dim::px(v : Double) -> Dim {
  Px(v)
}

///|
/// Constructs a percentage dimension `Percent(v)` where `v` is in `0..100`
/// units (`Dim::pct(50.0)` means 50%, not `0.5` ; converted to `0.5` for crater
/// layout).
pub fn Dim::pct(v : Double) -> Dim {
  Percent(v)
}

///|
/// Constructs `Auto` (`auto` sizing; trailing underscore avoids keyword clash).
pub fn Dim::auto_() -> Dim {
  Auto
}

///|
/// Four dimensions, one per side.
#derive(Eq)
pub(all) struct Edge {
  /// Top edge length (`Dim::Px` pixels or `Dim::Percent` `0..100` ).
  top : Dim
  /// Right edge length (`Dim::Px` pixels or `Dim::Percent` `0..100` ).
  right : Dim
  /// Bottom edge length (`Dim::Px` pixels or `Dim::Percent` `0..100` ).
  bottom : Dim
  /// Left edge length (`Dim::Px` pixels or `Dim::Percent` `0..100` ).
  left : Dim
}

///|
/// Constructs an `Edge` with all four sides set to `Dim::Px(v)` (`v` in
/// pixels).
pub fn Edge::all(v : Double) -> Edge {
  { top: Dim::Px(v), right: Dim::Px(v), bottom: Dim::Px(v), left: Dim::Px(v) }
}

///|
/// Constructs an `Edge` with horizontal sides (`right`, `left` ) of `x` pixels
/// and vertical sides (`top`, `bottom` ) of `y` pixels (`Dim::Px`).
pub fn Edge::xy(x : Double, y : Double) -> Edge {
  { top: Dim::Px(y), right: Dim::Px(x), bottom: Dim::Px(y), left: Dim::Px(x) }
}

///|
/// Constructs an `Edge` from four pixel lengths in CSS order: top, right,
/// bottom, left (`Dim::Px`).
pub fn Edge::trbl(top : Double, right : Double, bottom : Double, left : Double) -> Edge {
  { top: Dim::Px(top), right: Dim::Px(right), bottom: Dim::Px(bottom), left: Dim::Px(left) }
}

///|
/// Constructs an `Edge` with `Dim::Px(0.0)` on all four sides.
pub fn Edge::zero() -> Edge {
  Edge::all(0.0)
}

///|
/// CSS `display` mode of a box (layout participation and formatting context).
#derive(Eq)
pub(all) enum Display {
  /// Block-level box on its own line in normal flow (`display: block`).
  Block
  /// Inline-level box flowing within a line (`display: inline`).
  Inline
  /// Inline-level box that establishes a block container (`display:
  /// inline-block`).
  InlineBlock
  /// Block-level flex container (`display: flex`).
  Flex
  /// Inline-level flex container (`display: inline-flex`).
  InlineFlex
  /// Block-level grid container (`display: grid`).
  Grid
  /// Inline-level grid container (`display: inline-grid`).
  InlineGrid
  /// Removes the element and its subtree from layout (`display: none`); takes no
  /// space.
  None
}

///|
/// CSS `position` scheme controlling how insets and normal flow offsets apply.
#derive(Eq)
pub(all) enum Position {
  /// Normal flow positioning (`position: static`); insets do not offset the box.
  Static
  /// Offset relative to its normal-flow position (`position: relative`).
  Relative
  /// Positioned relative to its containing block, out of normal flow (`position:
  /// absolute`).
  Absolute
  /// Positioned relative to the viewport, out of normal flow (`position: fixed`).
  Fixed
}

///|
/// Main-axis direction of a flex container (`.flex_row()` / `.flex_col()`).
#derive(Eq)
pub(all) enum Direction {
  /// Main axis runs horizontally from left to right.
  Row
  /// Main axis runs vertically from top to bottom.
  Column
  /// Main axis runs horizontally from right to left.
  RowReverse
  /// Main axis runs vertically from bottom to top.
  ColumnReverse
}

///|
/// CSS `flex-wrap` behaviour for wrapping flex items onto multiple lines.
#derive(Eq)
pub(all) enum Wrap {
  /// Single flex line; items shrink or overflow instead of wrapping.
  NoWrap
  /// Items wrap onto additional lines in normal cross-axis direction.
  Wrap
  /// Items wrap onto additional lines in reverse cross-axis direction.
  WrapReverse
}

///|
/// Main-axis distribution (`justify-content`) of flex items or grid tracks.
#derive(Eq)
pub(all) enum Justify {
  /// Packs items at the main-start edge (mapped to `flex-start` in crater).
  Start
  /// Packs items at the main-end edge (mapped to `flex-end` in crater).
  End
  /// Centers items along the main axis.
  Center
  /// Equal space between items; first and last items touch the main edges.
  SpaceBetween
  /// Equal space around each item, giving half-size gaps at the two main edges.
  SpaceAround
  /// Equal space between items and at both main edges.
  SpaceEvenly
}

///|
/// Cross-axis alignment (`align-items`) of items within a flex or grid
/// container.
#derive(Eq)
pub(all) enum Align {
  /// Aligns items to the cross-start edge (mapped to `flex-start` in crater).
  Start
  /// Aligns items to the cross-end edge (mapped to `flex-end` in crater).
  End
  /// Centers items along the cross axis.
  Center
  /// Stretches items to fill the cross axis.
  Stretch
  /// Aligns items along their first text baseline.
  Baseline
}

///|
/// Cross-axis distribution (`align-content`) of wrapped flex lines or grid
/// tracks.
#derive(Eq)
pub(all) enum AlignContent {
  /// Packs wrapped lines/tracks toward the cross-start edge.
  Start
  /// Packs wrapped lines/tracks toward the cross-end edge.
  End
  /// Centers wrapped lines/tracks along the cross axis.
  Center
  /// Stretches lines/tracks to fill remaining cross-axis space.
  Stretch
  /// Equal space between lines/tracks with none at the cross edges.
  SpaceBetween
  /// Equal space around each line/track with half-size gaps at cross edges.
  SpaceAround
  /// Equal space between lines/tracks and at both cross edges.
  SpaceEvenly
}

///|
/// Per-item cross-axis alignment (`align-self`) overriding the container's
/// `align` .
#derive(Eq)
pub(all) enum AlignSelf {
  /// Uses the container's `align` value (default).
  Auto
  /// Aligns this item to cross-start (mapped to `start` in layout).
  Start
  /// Aligns this item to cross-end.
  End
  /// Centers this item on the cross axis.
  Center
  /// Stretches this item to fill the cross axis.
  Stretch
  /// Aligns this item by its baseline.
  Baseline
}

///|
/// CSS `overflow` behaviour when child content exceeds the box on one axis.
#derive(Eq)
pub(all) enum Overflow {
  /// Content may render outside the box; no clipping (`overflow: visible`).
  Visible
  /// Clips overflowing content at the box edge without user scrollbars.
  Hidden
  /// Clips overflowing content at the overflow clip edge, forbidding scrolling.
  Clip
  /// Clips overflow and enables scrolling/scrollbars on this axis.
  Scroll
  /// Clips overflow and shows scrollbars only when content overflows on this
  /// axis.
  Auto
}

///|
/// CSS `box-sizing` : what the `width` and `height` properties measure.
#derive(Eq)
pub(all) enum BoxSizing {
  /// `width` /`height` measure content only, excluding padding and border.
  ContentBox
  /// `width` /`height` include padding and border.
  BorderBox
}

///|
/// CSS `text-align` : horizontal alignment of text lines inside their
/// container.
#derive(Eq)
pub(all) enum TextAlign {
  /// Aligns each line of text to the left edge.
  Left
  /// Centers each line of text horizontally.
  Center
  /// Aligns each line of text to the right edge.
  Right
  /// Justifies text lines to fill the line width.
  Justify
}

///|
/// CSS `white-space` : how whitespace sequences and soft line wrapping are
/// handled.
#derive(Eq)
pub(all) enum WhiteSpace {
  /// Collapses whitespace runs and wraps at soft break opportunities.
  Normal
  /// Collapses whitespace like `Normal` but suppresses soft wrapping.
  NoWrap
  /// Preserves whitespace and newlines; suppresses soft wrapping.
  Pre
  /// Preserves whitespace and newlines while still allowing soft wrapping.
  PreWrap
}

///|
/// CSS `text-overflow` : how overflowing unwrapped text lines are truncated.
#derive(Eq)
pub(all) enum TextOverflow {
  /// Hard-clips overflowing text at the edge without an ellipsis marker.
  Clip
  /// Truncates overflowing unwrapped lines with `...` (U+2026) at a grapheme
  /// boundary.
  Ellipsis
}

///|
/// `text-transform`: how text is cased before layout and painting.
#derive(Eq)
pub(all) enum TextTransform {
  /// Leaves text unchanged.
  None
  /// Converts ASCII letters `a-z` to `A-Z` before layout and painting.
  Uppercase
  /// Converts ASCII letters `A-Z` to `a-z` before layout and painting.
  Lowercase
  /// Uppercases (ASCII) the first character after each whitespace boundary.
  Capitalize
}

///|
/// One track of a grid template.
#derive(Eq)
pub(all) enum GridTrack {
  /// Fixed track size in pixels.
  Px(Double)
  /// Track size as a percentage of the grid container size on that axis (`0..100`
  /// units).
  Percent(Double)
  /// Flexible `fr` track receiving a fraction of leftover space proportional to
  /// `v` .
  Fr(Double)
  /// Automatically sized track based on item contributions (`auto`).
  Auto
  /// Track sized to the largest minimum-content contribution of its items.
  MinContent
  /// Track sized to the largest maximum-content contribution of its items.
  MaxContent
}

///|
/// Constructs a fractional grid track `Fr(v)` with flex factor `v` relative to
/// other `fr` tracks.
pub fn GridTrack::fr(v : Double) -> GridTrack {
  Fr(v)
}

///|
/// Placement of a grid item on one axis.
#derive(Eq)
pub(all) enum GridPlacement {
  /// Automatic placement on this axis (both start and end lines automatic).
  Auto
  /// Starts at explicit grid line `line` (`Line(line)`) and ends automatically.
  Start(Int)
  /// Spans `n` tracks (`Span(n)`) starting at an automatically chosen line.
  Span(Int)
  /// Starts at grid line `start` and spans `n` tracks (`start / span n`).
  StartSpan(Int, Int)
}

///|
/// One colour stop in a gradient: position `offset` in `[0, 1]` along the
/// gradient and the `color` at that position.
#derive(Eq)
pub(all) struct GradientStop {
  /// Stop position along the gradient in `[0, 1]` (fraction, not percentage).
  offset : Double
  /// Colour at this gradient stop.
  color : Color
}

///|
/// A background paint. `LinearGradient(angle_deg, stops)` follows CSS: 0deg
/// points up, 90deg points right. `RadialGradient(cx_pct, cy_pct, radius_pct,
/// stops)` is a circle centred at `(cx_pct%, cy_pct%)` where `radius_pct` scales
/// half the smaller box side (`100` = half side); `t = 1` clamps to last stop.
#derive(Eq)
pub(all) enum Paint {
  /// Uniform background colour `Color` .
  Solid(Color)
  /// `LinearGradient(angle_deg, stops)` : angle in degrees clockwise from up (`0`
  /// up, `90` right); stop offsets in `[0, 1]` .
  LinearGradient(Double, Array[GradientStop])
  /// `RadialGradient(cx_pct, cy_pct, radius_pct, stops)` : centre in `%` of box
  /// size; `t = 1` reached at `radius_pct / 100 * min(w, h) / 2` pixels; stop
  /// offsets in `[0, 1]` .
  RadialGradient(Double, Double, Double, Array[GradientStop])
}

///|
/// Constructs `RadialGradient(cx_pct, cy_pct, radius_pct, stops)` . `cx_pct`
/// /`cy_pct` are centre percentages (`0..100`) of box width/height;
/// `radius_pct` scales half the smaller box side (`100.0` = gradient reaches
/// `t = 1` at distance `min(w, h) / 2` pixels). Stops use offsets in `[0, 1]` .
pub fn Paint::radial(
  cx_pct : Double,
  cy_pct : Double,
  radius_pct : Double,
  stops : Array[GradientStop]
) -> Paint {
  RadialGradient(cx_pct, cy_pct, radius_pct, stops)
}

///|
/// Per-corner border radii in pixels (top-left, top-right, bottom-right,
/// bottom-left). Zero-radius corners are square.
#derive(Eq)
pub(all) struct Corners {
  /// Top-left corner radius in pixels (`0.0` = square).
  top_left : Double
  /// Top-right corner radius in pixels (`0.0` = square).
  top_right : Double
  /// Bottom-right corner radius in pixels (`0.0` = square).
  bottom_right : Double
  /// Bottom-left corner radius in pixels (`0.0` = square).
  bottom_left : Double
}

///|
/// Creates per-corner radii in pixels given in order
/// `(top_left, top_right, bottom_right, bottom_left)` .
pub fn Corners::new(
  top_left : Double,
  top_right : Double,
  bottom_right : Double,
  bottom_left : Double
) -> Corners {
  { top_left, top_right, bottom_right, bottom_left }
}

///|
/// Creates `Corners` with the same radius `r` (in pixels) on all four corners.
pub fn Corners::all(r : Double) -> Corners {
  { top_left: r, top_right: r, bottom_right: r, bottom_left: r }
}

///|
/// Creates square corners with radius `0.0` pixels on all four corners.
pub fn Corners::zero() -> Corners {
  Corners::all(0.0)
}

///|
/// Returns a copy with only the top-left radius set to `r` pixels.
pub fn Corners::top_left(self : Corners, r : Double) -> Corners {
  { ..self, top_left: r }
}

///|
/// Returns a copy with only the top-right radius set to `r` pixels.
pub fn Corners::top_right(self : Corners, r : Double) -> Corners {
  { ..self, top_right: r }
}

///|
/// Returns a copy with only the bottom-right radius set to `r` pixels.
pub fn Corners::bottom_right(self : Corners, r : Double) -> Corners {
  { ..self, bottom_right: r }
}

///|
/// Returns a copy with only the bottom-left radius set to `r` pixels.
pub fn Corners::bottom_left(self : Corners, r : Double) -> Corners {
  { ..self, bottom_left: r }
}

///|
/// Whether all four corners have the same radius.
pub fn Corners::is_uniform(self : Corners) -> Bool {
  self.top_left == self.top_right &&
  self.top_right == self.bottom_right &&
  self.bottom_right == self.bottom_left
}

///|
/// Whether any corner has a positive radius.
pub fn Corners::any(self : Corners) -> Bool {
  self.top_left > 0.0 ||
  self.top_right > 0.0 ||
  self.bottom_right > 0.0 ||
  self.bottom_left > 0.0
}

///|
/// The largest corner radius.
pub fn Corners::max(self : Corners) -> Double {
  let mut m = self.top_left
  if self.top_right > m {
    m = self.top_right
  }
  if self.bottom_right > m {
    m = self.bottom_right
  }
  if self.bottom_left > m {
    m = self.bottom_left
  }
  m
}

///|
/// One CSS `clip-path` shape. Coordinates are percentages of the element's
/// border box (0..100); `Inset` insets are pixels from each edge and its
/// `round` radius is in pixels.
#derive(Eq)
pub(all) enum ClipPath {
  /// `Inset(top, right, bottom, left, round)` in pixels from each edge with pixel
  /// corner radius `round` .
  Inset(Double, Double, Double, Double, Double)
  /// `Circle(radius_pct, cx_pct, cy_pct)` ; radius % of `hypot(w, h) / sqrt(2)` ,
  /// centre in `%` of box.
  Circle(Double, Double, Double)
  /// `Ellipse(rx_pct, ry_pct, cx_pct, cy_pct)` ; radii % of width/height, centre
  /// in `%` of box.
  Ellipse(Double, Double, Double, Double)
  /// `Polygon(points)` with `(x_pct, y_pct)` vertices in `0..100` percentage of
  /// box width/height.
  Polygon(Array[(Double, Double)])
}

///|
/// Creates an `Inset` clip shape with insets in pixels from each border-box
/// edge and optional corner radius `round` in pixels (default `0.0` ).
pub fn ClipPath::inset(
  top : Double,
  right : Double,
  bottom : Double,
  left : Double,
  round? : Double
) -> ClipPath {
  Inset(top, right, bottom, left, round.unwrap_or(0.0))
}

///|
/// Creates an `Inset` clip shape inset by `v` pixels on all four sides, with
/// optional corner radius `round` in pixels (default `0.0` ).
pub fn ClipPath::inset_all(v : Double, round? : Double) -> ClipPath {
  Inset(v, v, v, v, round.unwrap_or(0.0))
}

///|
/// Creates a `Circle` clip shape with radius `radius_pct` percent of
/// `hypot(w, h) / sqrt(2)` and centre `(cx_pct%, cy_pct%)` (centre defaults to
/// `50.0` , `50.0` ).
pub fn ClipPath::circle(
  radius_pct : Double,
  cx_pct? : Double,
  cy_pct? : Double
) -> ClipPath {
  Circle(radius_pct, cx_pct.unwrap_or(50.0), cy_pct.unwrap_or(50.0))
}

///|
/// Creates an `Ellipse` clip shape with horizontal radius `rx_pct` % of box
/// width, vertical radius `ry_pct` % of box height, and centre
/// `(cx_pct%, cy_pct%)` (centre defaults to `50.0` , `50.0` ).
pub fn ClipPath::ellipse(
  rx_pct : Double,
  ry_pct : Double,
  cx_pct? : Double,
  cy_pct? : Double
) -> ClipPath {
  Ellipse(rx_pct, ry_pct, cx_pct.unwrap_or(50.0), cy_pct.unwrap_or(50.0))
}

///|
/// Polygon with vertices in percentage coordinates (0..100).
pub fn ClipPath::polygon(points : Array[(Double, Double)]) -> ClipPath {
  let out : Array[(Double, Double)] = []
  for i = 0; i < points.length(); i = i + 1 {
    out.push(points[i])
  }
  Polygon(out)
}

///|
/// CSS `mix-blend-mode`.
#derive(Eq)
pub(all) enum MixBlendMode {
  /// Standard source-over compositing with no colour blending.
  Normal
  /// Multiplies backdrop and source channels (darkens).
  Multiply
  /// Inverse-multiply blend (lightens).
  Screen
  /// Multiplies or screens depending on the backdrop colour.
  Overlay
  /// Per-channel minimum of backdrop and source.
  Darken
  /// Per-channel maximum of backdrop and source.
  Lighten
  /// Brightens the backdrop to reflect the source colour.
  ColorDodge
  /// Darkens the backdrop to reflect the source colour.
  ColorBurn
  /// Multiply or screen depending on the source colour.
  HardLight
  /// Soft diffuse illumination blend depending on the source colour.
  SoftLight
  /// Absolute difference of backdrop and source channel values.
  Difference
  /// Lower-contrast difference blend.
  Exclusion
  /// Source hue with backdrop saturation and luminosity.
  Hue
  /// Source saturation with backdrop hue and luminosity.
  Saturation
  /// Source hue and saturation with backdrop luminosity.
  Color
  /// Source luminosity with backdrop hue and saturation.
  Luminosity
}

///|
/// `transform-origin`: the point within the border box around which
/// transforms apply. `Auto` resolves to 50%; default is `Origin::center()`.
#derive(Eq)
pub(all) struct Origin {
  /// Horizontal origin (`Px` pixels from left or `Percent` in `0..100` of width;
  /// `Auto` = 50%).
  x : Dim
  /// Vertical origin (`Px` pixels from top or `Percent` in `0..100` of height;
  /// `Auto` = 50%).
  y : Dim
}

///|
/// Creates an `Origin` from `Dim` offsets `x` and `y` (`Px` pixels or `Percent`
/// in `0..100` ).
pub fn Origin::new(x : Dim, y : Dim) -> Origin {
  { x, y }
}

///|
/// Creates an `Origin` at `(x%, y%)` of the border box; `x` and `y` are in
/// `0..100` units (`50.0` = centre).
pub fn Origin::percent(x : Double, y : Double) -> Origin {
  { x: Dim::Percent(x), y: Dim::Percent(y) }
}

///|
/// Pixel origin offsets from the box's top-left corner.
pub fn Origin::px(x : Double, y : Double) -> Origin {
  { x: Dim::Px(x), y: Dim::Px(y) }
}

///|
/// Returns the centre origin (`50%`, `50%` ), the default `transform-origin` .
pub fn Origin::center() -> Origin {
  { x: Dim::Percent(50.0), y: Dim::Percent(50.0) }
}

///|
/// Returns the top-left corner origin (`0%`, `0%` ).
pub fn Origin::top_left() -> Origin {
  { x: Dim::Percent(0.0), y: Dim::Percent(0.0) }
}

///|
/// Returns the top-right corner origin (`100%`, `0%` ).
pub fn Origin::top_right() -> Origin {
  { x: Dim::Percent(100.0), y: Dim::Percent(0.0) }
}

///|
/// Returns the bottom-left corner origin (`0%`, `100%` ).
pub fn Origin::bottom_left() -> Origin {
  { x: Dim::Percent(0.0), y: Dim::Percent(100.0) }
}

///|
/// Returns the bottom-right corner origin (`100%`, `100%` ).
pub fn Origin::bottom_right() -> Origin {
  { x: Dim::Percent(100.0), y: Dim::Percent(100.0) }
}

///|
/// Border widths, colour and corner radius.
#derive(Eq)
pub(all) struct Border {
  /// Per-side border widths as an `Edge` (`Px` pixels in layout).
  width : Edge
  /// Border colour applied to all four sides.
  color : Color
  /// Uniform border radius in pixels (fallback when `ComputedStyle::corners` is
  /// `None` ).
  radius : Double
}

///|
/// Creates a `Border` with uniform pixel width `width` on all four sides,
/// colour `color` and square corners (`radius = 0.0`).
pub fn Border::new(width : Double, color : Color) -> Border {
  { width: Edge::all(width), color, radius: 0.0 }
}

///|
/// Returns a copy with uniform corner/border radius `r` (in pixels), keeping
/// widths and colour.
pub fn Border::radius(self : Border, r : Double) -> Border {
  { width: self.width, color: self.color, radius: r }
}

///|
/// A drop shadow (`blur` is the blur radius in pixels).
#derive(Eq)
pub(all) struct Shadow {
  /// Horizontal shadow offset in pixels (positive shifts right).
  x : Double
  /// Vertical shadow offset in pixels (positive shifts down).
  y : Double
  /// Blur radius (standard deviation) in pixels (`0.0` = sharp).
  blur : Double
  /// Spread in pixels expanding (positive) or contracting (negative) the shadow
  /// box before blur.
  spread : Double
  /// Shadow colour.
  color : Color
  /// When `true` , shadow is drawn inside the padding box on top of the element
  /// background (`inset` box-shadow); `false` draws an outer shadow.
  inset : Bool
}

///|
/// Creates a `Shadow` . Offsets `x` , `y` , `blur` radius and `spread` are in
/// pixels (default `0.0` ), `color` defaults to `Color::rgba(0, 0, 0, 0.35)` ,
/// and `inset` defaults to `false` (outer shadow).
pub fn Shadow::new(
  x? : Double,
  y? : Double,
  blur? : Double,
  spread? : Double,
  color? : Color,
  inset? : Bool
) -> Shadow {
  {
    x: x.unwrap_or(0.0),
    y: y.unwrap_or(0.0),
    blur: blur.unwrap_or(0.0),
    spread: spread.unwrap_or(0.0),
    color: color.unwrap_or(Color::rgba(0, 0, 0, 0.35)),
    inset: inset.unwrap_or(false),
  }
}

///|
/// Returns a copy with the shadow `color` replaced by `color` .
pub fn Shadow::color(self : Shadow, color : Color) -> Shadow {
  { ..self, color }
}

///|
/// Returns a copy with horizontal offset `x` and vertical offset `y` (in
/// pixels).
pub fn Shadow::offset(self : Shadow, x : Double, y : Double) -> Shadow {
  { ..self, x, y }
}

///|
/// Interaction flags used for state overlays (`hover`/`active`/`focus`/`disabled`).
#derive(Eq)
pub(all) struct StateFlags {
  /// Whether the pointer is over the element (activates `Style::hover` ).
  hover : Bool
  /// Whether the element is being pressed (activates `Style::active` ).
  active : Bool
  /// Whether the element has focus (activates `Style::focus` ).
  focus : Bool
  /// Whether the element is disabled (activates `Style::disabled` ).
  disabled : Bool
}

///|
/// Returns `StateFlags` with all four interaction flags `false` (no state
/// overlays active).
pub fn StateFlags::none() -> StateFlags {
  { hover: false, active: false, focus: false, disabled: false }
}

///|
/// Application theme: defaults for the root `ComputedStyle` and the paint pass.
/// This is separate from the kit's built-in Blender theme (`@kit.Theme`).
#derive(Eq)
pub(all) struct Theme {
  /// Palette colour for application/window backgrounds.
  bg : Color
  /// Palette colour for elevated surfaces such as panels and cards.
  surface : Color
  /// Default foreground/text colour; seeds initial `ComputedStyle::color` .
  fg : Color
  /// Palette colour for secondary or muted text and icons.
  muted : Color
  /// Default border colour; seeds initial `ComputedStyle::border.color` .
  border : Color
  /// Palette colour for primary accents, highlights and active controls.
  accent : Color
  /// Palette foreground colour intended for text/icons on top of `accent` .
  accent_fg : Color
  /// Default font size in pixels; seeds `ComputedStyle::font_size` (`14.0` in
  /// built-in themes).
  font_size : Double
  /// Default font family name (`""` = runtime default font); seeds
  /// `ComputedStyle::font_family` .
  font_family : String
  /// Default numeric font weight (`400.0` = regular); seeds
  /// `ComputedStyle::font_weight` .
  font_weight : Double
  /// Default unitless line-height multiplier of `font_size` (`1.35`); seeds
  /// `ComputedStyle::line_height` .
  line_height : Double
  /// Default corner radius token in pixels for themed controls (`6.0` in built-in
  /// themes).
  radius : Double
}

///|
/// Returns the built-in dark theme palette (`bg` `(30,30,46)` , `fg`
/// `(205,214,244)` , font size `14.0` px, line-height multiplier `1.35` ,
/// radius token `6.0` px).
pub fn Theme::dark() -> Theme {
  {
    bg: Color::rgb(30, 30, 46),
    surface: Color::rgb(49, 50, 68),
    fg: Color::rgb(205, 214, 244),
    muted: Color::rgb(166, 173, 200),
    border: Color::rgb(69, 71, 90),
    accent: Color::rgb(137, 180, 250),
    accent_fg: Color::rgb(17, 17, 27),
    font_size: 14.0,
    font_family: "",
    font_weight: 400.0,
    line_height: 1.35,
    radius: 6.0,
  }
}

///|
/// Returns the built-in light theme palette with the same typography and radius
/// defaults as `Theme::dark` (font size `14.0` px, line-height `1.35` , radius
/// `6.0` px).
pub fn Theme::light() -> Theme {
  {
    bg: Color::rgb(239, 241, 245),
    surface: Color::rgb(204, 208, 218),
    fg: Color::rgb(76, 79, 105),
    muted: Color::rgb(108, 111, 133),
    border: Color::rgb(172, 176, 190),
    accent: Color::rgb(30, 102, 245),
    accent_fg: Color::rgb(255, 255, 255),
    font_size: 14.0,
    font_family: "",
    font_weight: 400.0,
    line_height: 1.35,
    radius: 6.0,
  }
}

///|
/// Returns the default application `Theme` , which is `Theme::dark()` .
pub fn Theme::default() -> Theme {
  Theme::dark()
}
