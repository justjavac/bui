// `@style` value types: colour, edges, dimensions, enumerations and paints.
// Pure MoonBit (no kit/C dependency); layout values are mapped to
// `mizchi/css` types in `bridge.mbt`.

///|
/// RGBA colour value with 8-bit integer RGB channels (`r`, `g`, `b` in `0..255`)
/// and `Double` alpha (`a` in `0.0..1.0`, where `0.0` is fully transparent and
/// `1.0` is fully opaque). Alpha is straight (unpremultiplied): RGB channels are
/// not multiplied by `a`.
///
/// Constructors and `with_alpha` store all four fields verbatim without
/// clamping. Clamping happens at the point of use: `to_css` clamps integer
/// channels to `0..255`, and `@ui` paint converts RGB to `0.0..1.0` (`r / 255.0`,
/// etc.), multiplies alpha by element `opacity`, clamps alpha to `0..1` and
/// composites into premultiplied raster pixels. `Color` derives `Eq`, comparing
/// all four components.
///
/// Example:
/// ```mbt nocheck
/// let brand = Color::rgb(30, 102, 245)
/// let half = brand.with_alpha(0.5)
/// let warm = Color::rgba(255, 128, 0, 1.0)
/// ignore(half.to_css())
/// ignore(warm.to_css())
/// ignore(brand.a)
/// ```
#derive(Eq)
pub(all) struct Color {
  /// Red channel in `0..255` (`Int`). Stored unclamped by constructors; clamped
  /// to `0..255` by `to_css` and paint conversion.
  r : Int
  /// Green channel in `0..255` (`Int`). Stored unclamped by constructors;
  /// clamped to `0..255` by `to_css` and paint conversion.
  g : Int
  /// Blue channel in `0..255` (`Int`). Stored unclamped by constructors;
  /// clamped to `0..255` by `to_css` and paint conversion.
  b : Int
  /// Alpha opacity in `0.0..1.0` (`Double`: `0.0` transparent, `1.0` opaque).
  /// Straight (unpremultiplied) and stored unclamped.
  a : Double
}

///|
/// Constructs an opaque `Color` (`a = 1.0`) from 8-bit RGB channels `r`, `g`,
/// `b` (`Int` in `0..255`). Channels are stored as given, without clamping.
pub fn Color::rgb(r : Int, g : Int, b : Int) -> Color {
  { r, g, b, a: 1.0 }
}

///|
/// Constructs a `Color` from 8-bit RGB channels `r`, `g`, `b` (`Int` in
/// `0..255`) and straight alpha `a` (`Double` in `0.0..1.0`, `0.0` transparent
/// to `1.0` opaque). All four values are stored verbatim without clamping or
/// premultiplication.
pub fn Color::rgba(r : Int, g : Int, b : Int, a : Double) -> Color {
  { r, g, b, a }
}

///|
/// Returns opaque white (`r = 255, g = 255, b = 255, a = 1.0`, CSS `#ffffff`).
pub fn Color::white() -> Color {
  { r: 255, g: 255, b: 255, a: 1.0 }
}

///|
/// Returns opaque black (`r = 0, g = 0, b = 0, a = 1.0`, CSS `#000000`).
pub fn Color::black() -> Color {
  { r: 0, g: 0, b: 0, a: 1.0 }
}

///|
/// Returns fully transparent black (`r = 0, g = 0, b = 0, a = 0.0`). Use
/// `c.with_alpha(0.0)` instead when fading an existing colour while preserving
/// its RGB channels.
pub fn Color::transparent() -> Color {
  { r: 0, g: 0, b: 0, a: 0.0 }
}

///|
/// Returns a new `Color` with alpha replaced by `a` (expected in `0.0..1.0`,
/// stored unclamped and unpremultiplied) and `r`, `g`, `b` unchanged. `self` is
/// immutable and is not modified.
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
/// Parses a hex colour string into `Some(Color)`, returning `None` on invalid
/// input. A single leading `#` is optional and hex digits are case-insensitive
/// (`0-9`, `a-f`, `A-F`).
///
/// Supported digit counts after the optional `#`:
/// - 3 digits (`rgb`): each nibble `h` expands to `h * 17` (`"0af"` gives
///   `r = 0, g = 170, b = 255`); alpha is `1.0`.
/// - 6 digits (`rrggbb`): direct 8-bit channels; alpha is `1.0`.
/// - 8 digits (`rrggbbaa`): RGB channels `0..255` and alpha `aa / 255.0` (for
///   example `"80"` becomes `128.0 / 255.0`, about `0.502`).
///
/// Returns `None` for other digit counts (including CSS 4-digit `#rgba` and
/// 5/7-digit forms), non-hex characters, whitespace-padded strings (input is
/// not trimmed), or CSS named colours such as `"red"`. Also does not parse the
/// `"rgba(...)"` strings returned by `to_css` for translucent colours.
///
/// Example:
/// ```mbt nocheck
/// let short = Color::hex("0af").unwrap()
/// let upper = Color::hex("#FF0080").unwrap()
/// let alpha = Color::hex("#ff008080").unwrap()
/// let bad = Color::hex("#abcd")
/// ignore(short.b)
/// ignore(upper.r)
/// ignore(alpha.a)
/// ignore(bad)
/// ```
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
/// Formats `self` as CSS colour text:
/// - When `a >= 0.999`: lowercase `"#rrggbb"` with `r`, `g`, `b` clamped to
///   `0..255` and alpha omitted (alpha values in `0.999..1.0` therefore become
///   fully opaque hex).
/// - When `a < 0.999`: `"rgba(r,g,b,a)"` with no spaces after commas, integer
///   `r`, `g`, `b` clamped to `0..255`, and `a` formatted via `Double.to_string`
///   without clamping.
///
/// Because alpha near `1.0` is folded into hex and `rgba` alpha is not clamped,
/// `to_css` is not an exact round-trip for every `Color`.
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
/// A dimension used for box sizes (`width`, `height`, `min_*`, `max_*`), flex
/// basis, positional insets and `Edge` sides.
///
/// Only three forms exist: `Auto` (`auto`), `Px` (logical pixels) and `Percent`
/// (`0..100` percentage points, so `50.0` means 50% and NOT `0.5`). There are
/// no `em`, `rem`, `vw` or `vh` variants — convert such units to pixels or a
/// parent percentage before constructing `Dim`.
///
/// In `to_crater_style`, `Auto` maps to `Dimension::Auto`, `Px(v)` maps to
/// `Dimension::Length(v)` pixels, and `Percent(v)` maps to
/// `Dimension::Percent(v / 100.0)` (fraction `0.0..1.0`). `@ui` layout likewise
/// resolves `Percent(v)` as `base * v / 100.0` pixels. `v` is never clamped to
/// `0..100`, so values such as `150.0` (150%) or negative percentages pass
/// through unchanged.
///
/// Example:
/// ```mbt nocheck
/// let fixed = Dim::px(240.0)
/// let half = Dim::pct(50.0)
/// let auto = Dim::auto_()
/// let s = Style::new().width_dim(half).height_dim(fixed)
/// ignore(s)
/// ignore(auto)
/// ```
#derive(Eq)
pub(all) enum Dim {
  /// Automatic dimension (`auto`), resolved by the layout algorithm from
  /// content, constraints and flex rules (or an `auto` inset offset).
  Auto
  /// Fixed length in logical pixels: `Dim::Px(v)` has length `v` px (`v` stored
  /// as given, unclamped).
  Px(Double)
  /// Percentage of the parent's corresponding size in `0..100` percentage
  /// points (`50.0` = 50%, NOT `0.5`; converted to fraction `v / 100.0` for
  /// layout). Stored unclamped.
  Percent(Double)
}

///|
/// Constructs a fixed pixel dimension `Dim::Px(v)` where `v` is in logical
/// pixels (stored unclamped).
pub fn Dim::px(v : Double) -> Dim {
  Px(v)
}

///|
/// Constructs a percentage dimension `Dim::Percent(v)` where `v` is in
/// `0..100` percentage points: `Dim::pct(50.0)` means 50%, NOT `0.5`.
/// `to_crater_style` converts it to fraction `v / 100.0` (`0.5`) for
/// `mizchi/css` and crater-layout. `v` is stored unclamped.
pub fn Dim::pct(v : Double) -> Dim {
  Percent(v)
}

///|
/// Constructs `Dim::Auto` (`auto` sizing, resolved by layout). The trailing
/// underscore in `auto_` avoids a clash with the `auto` keyword.
pub fn Dim::auto_() -> Dim {
  Auto
}

///|
/// Four per-side `Dim` values used for spacing and borders: `margin`,
/// `padding` and `border.width` in `ComputedStyle` (positional insets are
/// individual `Dim` fields `top`/`right`/`bottom`/`left`).
///
/// In `to_crater_style`, `Edge` converts to `@values.Rect[@values.Dimension]`
/// via `dim_to_css`, so each side may be `Px` (pixels), `Percent` (`0..100`
/// percentage points, converted to `v / 100.0`) or `Auto`.
///
/// Example:
/// ```mbt nocheck
/// let pad = Edge::xy(12.0, 6.0)
/// let margin = Edge::trbl(4.0, 8.0, 4.0, 8.0)
/// let full = Edge::all(2.0)
/// let zero = Edge::zero()
/// let s = Style::new().padding(pad).margin(margin)
/// ignore(s)
/// ignore(full.top)
/// ignore(zero.left)
/// ```
#derive(Eq)
pub(all) struct Edge {
  /// Top side as a `Dim` (`Px` pixels, `Percent` in `0..100`, or `Auto`).
  top : Dim
  /// Right side as a `Dim` (`Px` pixels, `Percent` in `0..100`, or `Auto`).
  right : Dim
  /// Bottom side as a `Dim` (`Px` pixels, `Percent` in `0..100`, or `Auto`).
  bottom : Dim
  /// Left side as a `Dim` (`Px` pixels, `Percent` in `0..100`, or `Auto`).
  left : Dim
}

///|
/// Constructs an `Edge` with all four sides (`top`, `right`, `bottom`, `left`)
/// set to `Dim::Px(v)` where `v` is in logical pixels.
pub fn Edge::all(v : Double) -> Edge {
  { top: Dim::Px(v), right: Dim::Px(v), bottom: Dim::Px(v), left: Dim::Px(v) }
}

///|
/// Constructs an `Edge` with horizontal sides (`right` and `left`) set to
/// `Dim::Px(x)` and vertical sides (`top` and `bottom`) set to `Dim::Px(y)`,
/// where `x` and `y` are in logical pixels.
pub fn Edge::xy(x : Double, y : Double) -> Edge {
  { top: Dim::Px(y), right: Dim::Px(x), bottom: Dim::Px(y), left: Dim::Px(x) }
}

///|
/// Constructs an `Edge` from four pixel lengths in CSS clockwise order: `top`,
/// `right`, `bottom`, `left` (each in logical pixels, stored as `Dim::Px`).
pub fn Edge::trbl(top : Double, right : Double, bottom : Double, left : Double) -> Edge {
  { top: Dim::Px(top), right: Dim::Px(right), bottom: Dim::Px(bottom), left: Dim::Px(left) }
}

///|
/// Constructs an `Edge` with `Dim::Px(0.0)` on all four sides (equivalent to
/// `Edge::all(0.0)`).
pub fn Edge::zero() -> Edge {
  Edge::all(0.0)
}

///|
/// CSS `display` mode: how a box participates in outer flow and which inner
/// formatting context (block, flex or grid) it establishes for children.
///
/// `Display::None` removes the box from layout flow (`to_crater_style` maps it
/// to `@values.Display::None`, and crater emits zero-sized boxes in
/// `compute_layout`); use `ComputedStyle.visible = false` (`Visibility::Hidden`)
/// instead to hide painting while keeping layout size.
#derive(Eq)
pub(all) enum Display {
  /// Block-level box on its own line in normal flow (`display: block`).
  Block
  /// Inline-level box flowing within a line box (`display: inline`); vertical
  /// width/height do not apply as block sizes per CSS inline rules.
  Inline
  /// Inline-level box that establishes a block container for its contents
  /// (`display: inline-block`); sits on a line and accepts block-like sizes.
  InlineBlock
  /// Block-level flex container (`display: flex`); establishes a flex
  /// formatting context for children.
  Flex
  /// Inline-level flex container (`display: inline-flex`); flows inline like
  /// an inline-block while laying out children as a flex container.
  InlineFlex
  /// Block-level grid container (`display: grid`); establishes a grid
  /// formatting context and uses `grid_*` track/placement fields.
  Grid
  /// Inline-level grid container (`display: inline-grid`); inline-level outer
  /// box with a grid formatting context inside.
  InlineGrid
  /// Keyword `none` (`display: none`): removes the element and its subtree
  /// from normal layout flow so they take no space (crater still emits
  /// zero-sized result boxes in `compute_layout`). Distinct from `Paint::Solid`
  /// transparency and from `visible = false`.
  None
}

///|
/// CSS `position` scheme controlling whether a box stays in normal flow and
/// how insets (`top`, `right`, `bottom`, `left` as `Dim` values) apply.
/// `ComputedStyle` initial is `Static`. `Position` has four variants; CSS
/// `position: sticky` is not represented by this enum.
#derive(Eq)
pub(all) enum Position {
  /// Keyword `static` (`position: static`): normal flow positioning; inset
  /// properties do not offset the box.
  Static
  /// Keyword `relative` (`position: relative`): keeps its normal-flow slot and
  /// space, and offsets the painted box relative to its normal-flow position
  /// using `left`/`top`/`right`/`bottom` insets.
  Relative
  /// Keyword `absolute` (`position: absolute`): removed from normal flow (no
  /// space reserved in parent flow); positioned relative to its containing
  /// block by the `top`/`right`/`bottom`/`left` insets.
  Absolute
  /// Keyword `fixed` (`position: fixed`): removed from normal flow and
  /// positioned relative to the viewport by insets. In `compute_layout`,
  /// fixed boxes remain nested under their `LayoutSpec` parent in the
  /// `LayoutBox` tree while crater computes their position against the
  /// viewport.
  Fixed
}

///|
/// Flex main-axis direction (`flex-direction`) for `Flex` and `InlineFlex`
/// containers. `Style::flex_row()` sets `Flex` + `Row`; `Style::flex_col()`
/// sets `Flex` + `Column`. `ComputedStyle` initial is `Direction::Row`.
#derive(Eq)
pub(all) enum Direction {
  /// CSS `row`: main axis horizontal, items laid out from left to right.
  Row
  /// CSS `column`: main axis vertical, items laid out from top to bottom.
  Column
  /// CSS `row-reverse`: main axis horizontal, items laid out from right to
  /// left (main-start at right).
  RowReverse
  /// CSS `column-reverse`: main axis vertical, items laid out from bottom to
  /// top (main-start at bottom).
  ColumnReverse
}

///|
/// CSS `flex-wrap` behaviour controlling whether flex items stay on one line
/// or wrap onto additional lines. `ComputedStyle` initial is `Wrap::NoWrap`.
#derive(Eq)
pub(all) enum Wrap {
  /// CSS `nowrap`: all items stay on a single flex line; items shrink
  /// according to `shrink` or overflow instead of wrapping.
  NoWrap
  /// CSS `wrap`: items wrap onto additional flex lines in the normal
  /// cross-axis direction (top to bottom in default row flex).
  Wrap
  /// CSS `wrap-reverse`: items wrap onto additional flex lines in the
  /// reversed cross-axis direction (bottom to top in default row flex).
  WrapReverse
}

///|
/// CSS `justify-content`: distribution of flex items along the container's
/// main axis (also maps to crater's `justify_content` for grid). `ComputedStyle`
/// initial is `Justify::Start`.
///
/// In `to_crater_style`, `Start` maps to `@values.Alignment::FlexStart` and
/// `End` to `FlexEnd` (flex-relative edges, not CSS writing-mode `start`/`end`).
#derive(Eq)
pub(all) enum Justify {
  /// Pack items at the main-start edge (mapped to `FlexStart` in `to_crater_style`).
  Start
  /// Pack items at the main-end edge (mapped to `FlexEnd` in `to_crater_style`).
  End
  /// Centre items along the main axis with equal free space on both sides.
  Center
  /// CSS `space-between`: equal space between adjacent items; first and last
  /// items sit flush against the main-start and main-end edges.
  SpaceBetween
  /// CSS `space-around`: equal space around each item, producing half-size
  /// gaps at the two outer main edges.
  SpaceAround
  /// CSS `space-evenly`: equal space between items and equally sized gaps at
  /// both main edges.
  SpaceEvenly
}

///|
/// CSS `align-items`: cross-axis alignment of items within a flex or grid
/// container (`ComputedStyle.align`). `ComputedStyle` initial is `Align::Stretch`.
///
/// In `to_crater_style`, `Start` maps to `@values.Alignment::FlexStart` and
/// `End` to `FlexEnd`.
#derive(Eq)
pub(all) enum Align {
  /// Align items to the cross-start edge (mapped to `FlexStart` in `to_crater_style`).
  Start
  /// Align items to the cross-end edge (mapped to `FlexEnd` in `to_crater_style`).
  End
  /// Centre items on the cross axis within their flex line or grid area.
  Center
  /// Stretch items that have an auto cross size to fill the cross axis of
  /// their flex line or grid area (`stretch`).
  Stretch
  /// Align items along their first text baseline so text baselines line up
  /// across items (`baseline`).
  Baseline
}

///|
/// CSS `align-content`: cross-axis distribution of multiple wrapped flex
/// lines or grid tracks within a container (`ComputedStyle.align_content`,
/// initial `AlignContent::Start`). `Start` and `End` map to `FlexStart` and
/// `FlexEnd` in `to_crater_style`.
///
/// In crater flex layout, `align-content` positions lines in multi-line
/// (`Wrap`/`WrapReverse`) containers; in a single-line `NoWrap` container line
/// positions stay at cross-start, though `Stretch` still stretches the line's
/// cross size.
#derive(Eq)
pub(all) enum AlignContent {
  /// Pack lines or tracks toward the cross-start edge with no extra space
  /// between them (mapped to `FlexStart` in `to_crater_style`).
  Start
  /// Pack lines or tracks toward the cross-end edge (mapped to `FlexEnd` in
  /// `to_crater_style`).
  End
  /// Centre the group of lines or tracks along the cross axis.
  Center
  /// Stretch lines or tracks equally to absorb remaining cross-axis space.
  Stretch
  /// Equal space between lines/tracks with none at the two cross edges.
  SpaceBetween
  /// Equal space around each line/track with half-size gaps at the cross edges.
  SpaceAround
  /// Equal space between lines/tracks and equally sized gaps at both cross
  /// edges.
  SpaceEvenly
}

///|
/// CSS `align-self`: per-item cross-axis alignment that overrides the
/// container's `align` (`align-items`) for one flex or grid item. `ComputedStyle`
/// initial is `AlignSelf::Auto`.
#derive(Eq)
pub(all) enum AlignSelf {
  /// Keyword `auto` (`align-self: auto`): inherit the container's `align`
  /// value instead of overriding it. Default in `ComputedStyle`.
  Auto
  /// Align this item to the cross-start edge (`align-self: start`); maps to
  /// `@values.AlignSelf::Start` (unlike `Align::Start` which maps to `FlexStart`).
  Start
  /// Align this item to the cross-end edge (`align-self: end`); maps to
  /// `@values.AlignSelf::End`.
  End
  /// Centre this item along the cross axis (`align-self: center`).
  Center
  /// Stretch this item to fill the cross axis when its cross size is auto
  /// (`align-self: stretch`).
  Stretch
  /// Align this item by its first text baseline (`align-self: baseline`).
  Baseline
}

///|
/// CSS `overflow` behaviour on one axis when child content exceeds the box's
/// padding box. `ComputedStyle` holds `overflow_x` and `overflow_y` separately
/// (both initial `Visible`); `Style::overflow(o)` sets both axes. `to_crater_style`
/// maps all five variants 1:1 to `@values.Overflow`. Non-`Visible` overflow also
/// enables `@ui`'s overflow clipping of child painting (including rounded
/// corners when combined with non-zero radii).
#derive(Eq)
pub(all) enum Overflow {
  /// Keyword `visible` (`overflow: visible`): overflowing content may paint
  /// outside the box; no clipping at the box edge. Default in `ComputedStyle`.
  Visible
  /// Keyword `hidden` (`overflow: hidden`): clips content at the padding box
  /// and shows no scrollbars (remains a CSS scroll container for programmatic
  /// scrolling).
  Hidden
  /// Keyword `clip` (`overflow: clip`): clips content at the overflow clip
  /// edge and forbids scrolling entirely; never a scroll container (unlike
  /// `Hidden`, which permits programmatic scroll in CSS).
  Clip
  /// Keyword `scroll` (`overflow: scroll`): clips overflow and enables
  /// scrolling/scrollbars on this axis whether or not content overflows.
  Scroll
  /// Keyword `auto` (`overflow: auto`): clips overflow and enables
  /// scrolling/scrollbars only when content overflows on this axis.
  Auto
}

///|
/// CSS `box-sizing`: what the `width` and `height` properties (and min/max
/// constraints) measure. `ComputedStyle` initial is `BoxSizing::ContentBox`;
/// `Style::border_box()` patches `BorderBox`.
#derive(Eq)
pub(all) enum BoxSizing {
  /// CSS `content-box`: `width`/`height` specify only the content box;
  /// padding and border are added outside to form the outer border box.
  ContentBox
  /// CSS `border-box`: `width`/`height` include padding and border (content
  /// box is the specified size minus padding and border).
  BorderBox
}

///|
/// CSS `text-align`: horizontal alignment of text lines inside their line
/// container. Inherited in `resolve`; initial is `TextAlign::Left`. Maps 1:1
/// to `@css_style.TextAlign` in `to_crater_style` (note `Left`/`Right` map to
/// `TextAlign::Left`/`Right`, not logical `Start`/`End`).
#derive(Eq)
pub(all) enum TextAlign {
  /// Aligns each line of text to the left edge (`text-align: left`).
  Left
  /// Centres each line of text horizontally (`text-align: center`).
  Center
  /// Aligns each line of text to the right edge (`text-align: right`).
  Right
  /// Justifies text lines by expanding internal spacing to fill the line
  /// width (`text-align: justify`).
  Justify
}

///|
/// CSS `white-space`: how whitespace sequences, newlines and soft line
/// wrapping are handled. Inherited in `resolve`; initial is `WhiteSpace::Normal`.
#derive(Eq)
pub(all) enum WhiteSpace {
  /// CSS `normal`: collapses runs of spaces and newlines into single spaces
  /// and wraps text at soft break opportunities.
  Normal
  /// CSS `nowrap`: collapses whitespace like `Normal` but suppresses soft
  /// line wrapping (maps to `@css_style.WhiteSpace::Nowrap`).
  NoWrap
  /// CSS `pre`: preserves whitespace sequences and explicit newlines;
  /// suppresses soft line wrapping.
  Pre
  /// CSS `pre-wrap`: preserves whitespace sequences and explicit newlines
  /// while still allowing soft wrapping at the available line width.
  PreWrap
}

///|
/// CSS `text-overflow`: how text lines that overflow the available inline
/// width are handled. Inherited in `resolve`; initial is `TextOverflow::Clip`.
/// Maps to `@css_style.TextOverflow` in `to_crater_style` and drives `@ui`'s
/// `layout_text` truncation.
#derive(Eq)
pub(all) enum TextOverflow {
  /// Keyword `clip` (`text-overflow: clip`): overflow is cut off without
  /// adding an ellipsis marker.
  Clip
  /// Keyword `ellipsis` (`text-overflow: ellipsis`): truncates overflowing
  /// text with a single ellipsis character `…` (U+2026) at a grapheme boundary.
  /// In `@ui` text layout, with positive `max_width` and soft wrapping off,
  /// each overflowing line is shortened to fit `max_width` with `…`; when
  /// `max_height` clamps line count, the last kept line also gets `…` (fitted
  /// to `max_width` when `max_width > 0`, otherwise appended directly).
  Ellipsis
}

///|
/// CSS `text-transform`: letter case mapping applied to text before font
/// measurement, line breaking and painting in `@ui` (inherited in `resolve`,
/// initial `TextTransform::None`). All mappings are ASCII-only: non-ASCII
/// letters (such as accented or CJK characters) pass through unchanged.
///
/// Not bridged by `to_crater_style` (`@css_style.Style` has no text-transform
/// field); `@ui` applies it in its own text pipeline.
#derive(Eq)
pub(all) enum TextTransform {
  /// Keyword `none` (`text-transform: none`): leaves text case unchanged.
  None
  /// Keyword `uppercase` (`text-transform: uppercase`): maps ASCII `a-z` to
  /// `A-Z` using ASCII uppercase conversion.
  Uppercase
  /// Keyword `lowercase` (`text-transform: lowercase`): maps ASCII `A-Z` to
  /// `a-z` using ASCII lowercase conversion.
  Lowercase
  /// Keyword `capitalize` (`text-transform: capitalize`): uppercases the
  /// first character after each whitespace boundary (ASCII uppercase) and
  /// leaves all remaining non-whitespace characters unchanged.
  Capitalize
}

///|
/// One grid track sizing function in `grid_template_columns` /
/// `grid_template_rows` or implicit track lists (`grid_auto_columns` /
/// `grid_auto_rows`). `to_crater_style` maps every variant 1:1 to a
/// `@values.TrackSizingFunction` (`Px` -> `Length`, `Percent` -> `Percent` with
/// fraction `v / 100.0`, `Fr` -> `Fr`, and `Auto`/`MinContent`/`MaxContent` to
/// their matching variants).
#derive(Eq)
pub(all) enum GridTrack {
  /// Fixed track size in logical pixels (`grid-template: <length>`); maps to
  /// `TrackSizingFunction::Length(v)` pixels. `v` stored unclamped.
  Px(Double)
  /// Track size as a percentage of the grid container's size on that axis in
  /// `0..100` percentage points (`50.0` = 50%, converted to `0.5` fraction for
  /// crater). `v` stored unclamped.
  Percent(Double)
  /// Flexible CSS `fr` track: receives a share of leftover free space on its
  /// axis proportional to flex factor `v` relative to all other `Fr` tracks on
  /// the same axis (e.g. `Fr(1.0)` vs `Fr(2.0)` shares leftover space 1:2).
  Fr(Double)
  /// CSS `auto` track sizing (`auto`): track size is determined automatically
  /// from item content contributions and available space.
  Auto
  /// CSS `min-content` track sizing (`min-content`): sized to the largest
  /// minimum-content contribution of items in the track (minimum size before
  /// content overflows).
  MinContent
  /// CSS `max-content` track sizing (`max-content`): sized to the largest
  /// maximum-content contribution of items in the track (preferred size
  /// without soft wrapping).
  MaxContent
}

///|
/// Constructs a fractional grid track `GridTrack::Fr(v)` with `fr` flex factor
/// `v`. Leftover space on the grid axis after sizing non-flexible tracks is
/// distributed among `Fr` tracks in proportion to their flex factors.
pub fn GridTrack::fr(v : Double) -> GridTrack {
  Fr(v)
}

///|
/// Placement of a grid item on one axis (`ComputedStyle.grid_column` or
/// `ComputedStyle.grid_row`, initial `GridPlacement::Auto`). `to_crater_style`
/// converts it to a crater `@values.GridLine` pair `{ start, end }` of
/// `@values.GridPlacement` values (`Auto`, `Line(i)` or `Span(n)`).
#derive(Eq)
pub(all) enum GridPlacement {
  /// Automatic placement on this axis: `start` is `Auto` and `end` is `Auto`,
  /// so grid auto-placement selects the track and default span.
  Auto
  /// Starts at explicit grid line `line` and ends automatically: `Start(line)`
  /// maps to `start: Line(line), end: Auto`. `line` is an `Int` CSS grid line
  /// number passed directly to crater as `Line(line)`.
  Start(Int)
  /// Spans `n` tracks starting from an automatically placed line: `Span(n)`
  /// maps to `start: Span(n), end: Auto`. Use positive `n` for a track span
  /// count (`n` is passed to crater as `Span(n)`).
  Span(Int)
  /// Starts at explicit grid line `start` and spans `n` tracks:
  /// `StartSpan(start, n)` maps to `start: Line(start), end: Span(n)` (like
  /// CSS `start / span n`).
  StartSpan(Int, Int)
}

///|
/// One colour stop in a gradient colour ramp (`Paint::LinearGradient` or
/// `Paint::RadialGradient`).
///
/// Gradient arrays of stops are used in the order given and are expected to be
/// sorted by ascending `offset`; `Paint` constructors do not sort or clamp stop
/// offsets. Between two stops with offsets `a < b`, `Paint::sample` linearly
/// interpolates all four `Color` components (`r`, `g`, `b`, `a`) by
/// `(t - a) / (b - a)` clamped to `0..1`.
#derive(Eq)
pub(all) struct GradientStop {
  /// Stop position along the gradient parameter in `[0.0, 1.0]` as a fraction
  /// (`0.0` = gradient start, `0.5` = midpoint, `1.0` = gradient end). This is
  /// a fraction, NOT a `0..100` percentage. Stored unclamped.
  offset : Double
  /// Colour at this gradient stop (straight-alpha `Color`; interpolated
  /// component-wise with neighbouring stops).
  color : Color
}

///|
/// A background paint for an element (`ComputedStyle.bg_paint`, initial
/// `Paint::Solid(Color::transparent())`). Use `Style::bg(c)` for a solid
/// background or `Style::bg_paint(p)` for any `Paint`.
///
/// Gradient conventions (follow CSS):
/// - `LinearGradient(angle_deg, stops)`: `angle_deg` is the direction angle in
///   degrees clockwise from up (`0.0` points up / to top, `90.0` points right,
///   `180.0` points down). Stop `offset` values are fractions in `[0, 1]`.
/// - `RadialGradient(cx_pct, cy_pct, radius_pct, stops)`: a circle centred at
///   `(cx_pct%, cy_pct%)` of the box size where `radius_pct` scales half the
///   smaller box side (`100.0` = half the smaller side). Parameter `t = 1` is
///   reached at distance `radius_pct / 100.0 * min(w, h) / 2` pixels from the
///   centre and clamps to the last stop colour beyond that radius.
///
/// Sampling and rendering details:
/// - `Paint::sample(t)` clamps `t` to `[0, 1]`; for gradients with empty `stops`
///   it returns `Color::transparent()`, before/at the first stop offset returns
///   the first stop colour, after the last stop offset returns the last stop
///   colour, and interpolates between adjacent stops otherwise (adjacent stops
///   with equal/decreasing offsets step immediately to the later colour).
/// - `@ui` paint renders gradients clipped to the element's corner radii and
///   multiplied by element `opacity`; a gradient with empty `stops` paints
///   nothing in `@ui`.
/// - `to_crater_style` only writes a solid fallback `background_color` for
///   gradients (first stop colour, or `Color::transparent()` when `stops` is
///   empty) and leaves `background_image` at its default — gradients themselves
///   are not represented as crater CSS background images.
///
/// Example:
/// ```mbt nocheck
/// let stops : Array[GradientStop] = [
///   { offset: 0.0, color: Color::hex("#1e66f5").unwrap() },
///   { offset: 1.0, color: Color::white() },
/// ]
/// let linear = Paint::LinearGradient(90.0, stops)
/// let radial = Paint::radial(50.0, 50.0, 100.0, stops)
/// let s = Style::new().bg_paint(linear)
/// let s2 = s.bg_paint(radial)
/// let fallback = linear.sample(0.5)
/// ignore(s2)
/// ignore(fallback.r)
/// ```
#derive(Eq)
pub(all) enum Paint {
  /// Uniform background colour fill `Solid(c)`. Painted with element `opacity`
  /// and rounded by corner radii; `Paint::sample` returns `c` for any `t`.
  Solid(Color)
  /// Linear gradient `LinearGradient(angle_deg, stops)`: `angle_deg` is angle
  /// in degrees clockwise from up (`0` up, `90` right); `stops` hold colours
  /// at fraction `offset` values in `[0, 1]` (ascending order expected).
  LinearGradient(Double, Array[GradientStop])
  /// Radial circle gradient `RadialGradient(cx_pct, cy_pct, radius_pct, stops)`:
  /// `cx_pct`/`cy_pct` are centre coordinates in `0..100` percentage points of
  /// box width/height; `radius_pct` scales half the smaller box side (`t = 1`
  /// reached at `radius_pct / 100.0 * min(w, h) / 2` pixels). Stop `offset`
  /// values are fractions in `[0, 1]`.
  RadialGradient(Double, Double, Double, Array[GradientStop])
}

///|
/// Constructs a circular `RadialGradient(cx_pct, cy_pct, radius_pct, stops)`
/// paint (identical to `Paint::RadialGradient(cx_pct, cy_pct, radius_pct, stops)`).
///
/// `cx_pct` and `cy_pct` are centre percentages in `0..100` of box width and
/// height (`50.0, 50.0` is the box centre). `radius_pct` scales half the smaller
/// box side (`100.0` means the gradient reaches `t = 1` at pixel distance
/// `min(w, h) / 2` from the centre). `stops` use fraction offsets in `[0, 1]`
/// and are stored without copying or sorting.
pub fn Paint::radial(
  cx_pct : Double,
  cy_pct : Double,
  radius_pct : Double,
  stops : Array[GradientStop]
) -> Paint {
  RadialGradient(cx_pct, cy_pct, radius_pct, stops)
}

///|
/// Per-corner border radii in logical pixels in clockwise order from top-left:
/// `(top_left, top_right, bottom_right, bottom_left)`. A radius of `0.0` makes
/// that corner square.
///
/// On `ComputedStyle`, explicit `corners` takes precedence over `border.radius`:
/// `ComputedStyle::corners4()` returns `cs.corners` when `Some` and
/// `Corners::all(cs.border.radius)` otherwise. `Style::radius(r)` patches both
/// `border.radius` and uniform `corners`, while `Style::corners(c)` patches
/// `corners` directly.
#derive(Eq)
pub(all) struct Corners {
  /// Top-left corner radius in logical pixels (`0.0` = square corner; stored
  /// unclamped, non-negative values expected for rendering).
  top_left : Double
  /// Top-right corner radius in logical pixels (`0.0` = square corner; stored
  /// unclamped).
  top_right : Double
  /// Bottom-right corner radius in logical pixels (`0.0` = square corner;
  /// stored unclamped).
  bottom_right : Double
  /// Bottom-left corner radius in logical pixels (`0.0` = square corner;
  /// stored unclamped).
  bottom_left : Double
}

///|
/// Creates `Corners` from four pixel radii in clockwise order:
/// `(top_left, top_right, bottom_right, bottom_left)`.
pub fn Corners::new(
  top_left : Double,
  top_right : Double,
  bottom_right : Double,
  bottom_left : Double
) -> Corners {
  { top_left, top_right, bottom_right, bottom_left }
}

///|
/// Creates `Corners` with the same radius `r` (in logical pixels) on all four
/// corners (`top_left = top_right = bottom_right = bottom_left = r`).
pub fn Corners::all(r : Double) -> Corners {
  { top_left: r, top_right: r, bottom_right: r, bottom_left: r }
}

///|
/// Creates square corners with radius `0.0` pixels on all four corners
/// (equivalent to `Corners::all(0.0)`).
pub fn Corners::zero() -> Corners {
  Corners::all(0.0)
}

///|
/// Returns a copy of `self` with only the `top_left` radius set to `r` logical
/// pixels (the other three radii are unchanged; `self` is not mutated). Call
/// with parentheses (`c.top_left(r)`) to distinguish from the `top_left` field.
pub fn Corners::top_left(self : Corners, r : Double) -> Corners {
  { ..self, top_left: r }
}

///|
/// Returns a copy of `self` with only the `top_right` radius set to `r` logical
/// pixels (the other three radii are unchanged; `self` is not mutated). Call
/// with parentheses (`c.top_right(r)`) to distinguish from the field.
pub fn Corners::top_right(self : Corners, r : Double) -> Corners {
  { ..self, top_right: r }
}

///|
/// Returns a copy of `self` with only the `bottom_right` radius set to `r`
/// logical pixels (the other three radii are unchanged; `self` is not mutated).
/// Call with parentheses (`c.bottom_right(r)`) to distinguish from the field.
pub fn Corners::bottom_right(self : Corners, r : Double) -> Corners {
  { ..self, bottom_right: r }
}

///|
/// Returns a copy of `self` with only the `bottom_left` radius set to `r`
/// logical pixels (the other three radii are unchanged; `self` is not mutated).
/// Call with parentheses (`c.bottom_left(r)`) to distinguish from the field.
pub fn Corners::bottom_left(self : Corners, r : Double) -> Corners {
  { ..self, bottom_left: r }
}

///|
/// Returns `true` when all four corner radii are equal by exact `Double`
/// comparison (`top_left == top_right == bottom_right == bottom_left`).
/// Returns `true` for square corners (`Corners::zero()`) as well as for uniform
/// non-zero radii.
pub fn Corners::is_uniform(self : Corners) -> Bool {
  self.top_left == self.top_right &&
  self.top_right == self.bottom_right &&
  self.bottom_right == self.bottom_left
}

///|
/// Returns `true` when at least one corner has a strictly positive radius
/// (`> 0.0`), and `false` when all corners are `0.0` (or negative). Paint code
/// uses this to decide whether rounded-corner geometry/clipping is needed.
pub fn Corners::any(self : Corners) -> Bool {
  self.top_left > 0.0 ||
  self.top_right > 0.0 ||
  self.bottom_right > 0.0 ||
  self.bottom_left > 0.0
}

///|
/// Returns the largest of the four corner radii in pixels (raw maximum of the
/// four `Double` fields, not clamped to `0.0`). Used by paint code for corner
/// bounds and layer padding estimates.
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
/// One CSS `clip-path` shape (`ComputedStyle.clip_path`, initial `None` = no
/// clip shape; patch with `Style::clip_path`). Applied by `@ui` to both
/// painting and hit testing of the element and its descendants.
///
/// Units — pay attention to the two different conventions:
/// - `Inset` arguments (`top`, `right`, `bottom`, `left`, `round`) are logical
///   PIXELS (insets from border-box edges and pixel corner radius), NOT
///   percentages.
/// - `Circle`, `Ellipse` and `Polygon` arguments are percentages in `0..100`
///   (`50.0` = 50%, NOT `0.5`), resolved against the border box of pixel size
///   `w` x `h` at paint time.
///
/// Percentage references: `Circle` radius `r_pct` maps to `r_pct / 100.0 *
/// (hypot(w, h) / sqrt(2))` pixels (CSS `circle()` percentage reference),
/// `Ellipse` radii `rx_pct`/`ry_pct` map to `rx_pct / 100.0 * w` and
/// `ry_pct / 100.0 * h` pixels, and `Polygon` `(x_pct, y_pct)` maps to
/// `(x_pct / 100.0 * w, y_pct / 100.0 * h)` pixels.
///
/// Bridge note: `to_crater_style` does NOT copy `clip_path` into
/// `@css_style.Style` (`s.clip_path` stays at its default), so `ClipPath` is
/// only applied by `@ui`'s renderer/hit-test, not by standalone
/// `compute_layout`.
///
/// Example:
/// ```mbt nocheck
/// let inset_px = ClipPath::inset(4.0, 8.0, 4.0, 8.0, round=2.0)
/// let inset_uniform = ClipPath::inset_all(6.0)
/// let circle_pct = ClipPath::circle(40.0)
/// let tri = ClipPath::polygon([(50.0, 0.0), (100.0, 100.0), (0.0, 100.0)])
/// let s = Style::new().clip_path(inset_px).clip_path(circle_pct)
/// ignore(s)
/// ignore(inset_uniform)
/// ignore(tri)
/// ```
#derive(Eq)
pub(all) enum ClipPath {
  /// `Inset(top, right, bottom, left, round)` — ALL FIVE values in logical
  /// pixels: edge insets from `top`/`right`/`bottom`/`left` border-box edges
  /// (CSS order) plus corner rounding radius `round` in pixels (`0.0` square).
  Inset(Double, Double, Double, Double, Double)
  /// `Circle(radius_pct, cx_pct, cy_pct)` — all in percentage points: radius is
  /// `radius_pct` % of `hypot(w, h) / sqrt(2)`, centre at `(cx_pct%, cy_pct%)`
  /// of box width/height from top-left.
  Circle(Double, Double, Double)
  /// `Ellipse(rx_pct, ry_pct, cx_pct, cy_pct)` — `rx_pct` % of box width and
  /// `ry_pct` % of box height are the horizontal/vertical radii; centre at
  /// `(cx_pct%, cy_pct%)` from top-left. Percentages in `0..100`.
  Ellipse(Double, Double, Double, Double)
  /// `Polygon(points)` — `(x_pct, y_pct)` vertex pairs in `0..100` percentage
  /// of box width/height, connected in order and closed from last to first
  /// vertex (vertices are scaled by `w / 100` and `h / 100`).
  Polygon(Array[(Double, Double)])
}

///|
/// Creates an `Inset` clip shape with `top`, `right`, `bottom`, `left` insets
/// in logical PIXELS from each border-box edge and optional pixel corner
/// radius `round` (default `0.0` = square corners). Insets here are pixels,
/// never percentages.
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
/// Creates an `Inset` clip shape inset by `v` logical pixels on all four sides
/// (`top = right = bottom = left = v`), with optional corner radius `round` in
/// pixels (default `0.0` = square corners).
pub fn ClipPath::inset_all(v : Double, round? : Double) -> ClipPath {
  Inset(v, v, v, v, round.unwrap_or(0.0))
}

///|
/// Creates a `Circle` clip shape with radius `radius_pct` percent (`0..100`
/// units) of `hypot(w, h) / sqrt(2)` and centre `(cx_pct%, cy_pct%)` of box
/// size. `cx_pct` defaults to `50.0` and `cy_pct` defaults to `50.0` (centre of
/// the box). Pass optional centres by label (`cx_pct=...`, `cy_pct=...`) or
/// position.
pub fn ClipPath::circle(
  radius_pct : Double,
  cx_pct? : Double,
  cy_pct? : Double
) -> ClipPath {
  Circle(radius_pct, cx_pct.unwrap_or(50.0), cy_pct.unwrap_or(50.0))
}

///|
/// Creates an `Ellipse` clip shape with horizontal radius `rx_pct` percent of
/// box width, vertical radius `ry_pct` percent of box height, and centre
/// `(cx_pct%, cy_pct%)` of box size. `cx_pct` and `cy_pct` both default to
/// `50.0` (box centre).
pub fn ClipPath::ellipse(
  rx_pct : Double,
  ry_pct : Double,
  cx_pct? : Double,
  cy_pct? : Double
) -> ClipPath {
  Ellipse(rx_pct, ry_pct, cx_pct.unwrap_or(50.0), cy_pct.unwrap_or(50.0))
}

///|
/// Creates a `Polygon` clip shape from `(x_pct, y_pct)` vertices given in
/// percentage coordinates (`0..100` of box width and height; `50.0` = 50%).
///
/// Copies `points` into a fresh array before storing it, so later pushes or
/// removals on the caller's `points` array do not affect the `ClipPath`.
pub fn ClipPath::polygon(points : Array[(Double, Double)]) -> ClipPath {
  let out : Array[(Double, Double)] = []
  for i = 0; i < points.length(); i = i + 1 {
    out.push(points[i])
  }
  Polygon(out)
}

///|
/// CSS `mix-blend-mode`: blend equation used when compositing an element's
/// isolated offscreen layer with the backdrop beneath it
/// (`ComputedStyle.mix_blend_mode`, initial `MixBlendMode::Normal`; patch with
/// `Style::mix_blend_mode` or property `"mix-blend-mode"` animation).
///
/// Standard CSS blend modes are named here with CamelCase variant names for
/// their kebab-case CSS keywords (`ColorDodge` = `color-dodge`, `ColorBurn` =
/// `color-burn`, `HardLight` = `hard-light`, `SoftLight` = `soft-light`).
/// Not bridged by `to_crater_style`; `@ui` layer compositing applies it.
#derive(Eq)
pub(all) enum MixBlendMode {
  /// CSS `normal`: standard source-over alpha compositing with no colour
  /// blending between source and backdrop (default).
  Normal
  /// CSS `multiply`: multiplies backdrop and source channel values per
  /// channel; result is always darker than either input (white is neutral).
  Multiply
  /// CSS `screen`: multiplies the inverse of backdrop and source and inverts
  /// again (`1 - (1 - b)(1 - s)`); result is always lighter (black is neutral).
  Screen
  /// CSS `overlay`: multiplies or screens depending on the backdrop colour
  /// (multiply when backdrop is dark, screen when backdrop is light).
  Overlay
  /// CSS `darken`: selects the per-channel minimum of backdrop and source
  /// colour values.
  Darken
  /// CSS `lighten`: selects the per-channel maximum of backdrop and source
  /// colour values.
  Lighten
  /// CSS `color-dodge`: brightens the backdrop to reflect the source colour
  /// (pure black source leaves backdrop unchanged).
  ColorDodge
  /// CSS `color-burn`: darkens the backdrop to reflect the source colour
  /// (pure white source leaves backdrop unchanged).
  ColorBurn
  /// CSS `hard-light`: multiplies or screens depending on the source colour
  /// (multiply when source is dark, screen when source is light).
  HardLight
  /// CSS `soft-light`: soft diffuse illumination blend that darkens or
  /// lightens the backdrop depending on whether source is dark or light.
  SoftLight
  /// CSS `difference`: absolute difference of backdrop and source channel
  /// values (inverting where source is white).
  Difference
  /// CSS `exclusion`: similar to `difference` but with lower contrast
  /// (produces mid-grey where `difference` would produce pure black).
  Exclusion
  /// CSS `hue` (non-separable): takes hue from the source colour while keeping
  /// saturation and luminosity from the backdrop.
  Hue
  /// CSS `saturation` (non-separable): takes saturation from the source colour
  /// while keeping hue and luminosity from the backdrop.
  Saturation
  /// CSS `color` (non-separable): takes hue and saturation from the source
  /// colour while keeping luminosity from the backdrop.
  Color
  /// CSS `luminosity` (non-separable): takes luminosity from the source colour
  /// while keeping hue and saturation from the backdrop.
  Luminosity
}

///|
/// CSS `transform-origin`: the pivot point within an element's border box
/// around which `ComputedStyle.transform` (rotation, scale, skew, 3D functions)
/// is applied (`ComputedStyle.transform_origin`, initial `Origin::center()` =
/// `(50%, 50%)`; patch with `Style::transform_origin(o)`).
///
/// `Origin` uses `Dim` components: `Dim::Px(v)` is an offset in logical pixels
/// from the left/top border-box edge, `Dim::Percent(p)` is `p` percent of the
/// box width/height (`0..100` percentage points, `50.0` = centre, NOT `0.5`),
/// and `Dim::Auto` resolves to `50%` (centre). `to_crater_style` does not
/// forward `transform_origin` or `transform`; `@ui`'s transform compositor
/// applies them.
#derive(Eq)
pub(all) struct Origin {
  /// Horizontal origin offset from the left border-box edge (`Dim::Px` logical
  /// pixels, `Dim::Percent` in `0..100` percentage points of box width, or
  /// `Dim::Auto` = 50%).
  x : Dim
  /// Vertical origin offset from the top border-box edge (`Dim::Px` logical
  /// pixels, `Dim::Percent` in `0..100` percentage points of box height, or
  /// `Dim::Auto` = 50%).
  y : Dim
}

///|
/// Creates an `Origin` from `Dim` offsets `x` and `y` (`Dim::Px` logical pixels
/// from left/top edge, `Dim::Percent` in `0..100` percentage points of box
/// width/height, or `Dim::Auto` which resolves to 50%).
pub fn Origin::new(x : Dim, y : Dim) -> Origin {
  { x, y }
}

///|
/// Creates an `Origin` at `(x%, y%)` of the border box, stored as
/// `Dim::Percent(x)` and `Dim::Percent(y)`. `x` and `y` are percentage points
/// in `0..100` (`50.0` = centre, `0.0` = left/top edge, `100.0` = right/bottom
/// edge — `50.0` is 50%, not `0.5`). Values are stored unclamped.
pub fn Origin::percent(x : Double, y : Double) -> Origin {
  { x: Dim::Percent(x), y: Dim::Percent(y) }
}

///|
/// Creates an `Origin` at pixel offsets `x` and `y` (logical pixels) from the
/// box's top-left border-box corner (`x` measured rightwards from the left
/// edge, `y` downwards from the top edge), stored as `Dim::Px(x)` and
/// `Dim::Px(y)`.
pub fn Origin::px(x : Double, y : Double) -> Origin {
  { x: Dim::Px(x), y: Dim::Px(y) }
}

///|
/// Returns the centre origin `(50%, 50%)` (`Dim::Percent(50.0)` on both axes),
/// which is the default `ComputedStyle.transform_origin` and CSS initial value.
pub fn Origin::center() -> Origin {
  { x: Dim::Percent(50.0), y: Dim::Percent(50.0) }
}

///|
/// Returns the top-left corner origin `(0%, 0%)` (`Dim::Percent(0.0)` on both
/// axes): transforms pivot around the box's top-left corner.
pub fn Origin::top_left() -> Origin {
  { x: Dim::Percent(0.0), y: Dim::Percent(0.0) }
}

///|
/// Returns the top-right corner origin `(100%, 0%)` (`Dim::Percent(100.0)` for
/// `x` and `Dim::Percent(0.0)` for `y`).
pub fn Origin::top_right() -> Origin {
  { x: Dim::Percent(100.0), y: Dim::Percent(0.0) }
}

///|
/// Returns the bottom-left corner origin `(0%, 100%)` (`Dim::Percent(0.0)` for
/// `x` and `Dim::Percent(100.0)` for `y`).
pub fn Origin::bottom_left() -> Origin {
  { x: Dim::Percent(0.0), y: Dim::Percent(100.0) }
}

///|
/// Returns the bottom-right corner origin `(100%, 100%)` (`Dim::Percent(100.0)`
/// on both axes): transforms pivot around the box's bottom-right corner.
pub fn Origin::bottom_right() -> Origin {
  { x: Dim::Percent(100.0), y: Dim::Percent(100.0) }
}

///|
/// Border specification: per-side widths (`Edge` of `Dim`), one uniform colour
/// for all four sides, and a fallback uniform corner radius (`ComputedStyle.border`,
/// initial `width: Edge::zero()`, `color: theme.border`, `radius: 0.0`).
///
/// In `to_crater_style`, border widths are mapped via `Edge` to `@values.Dimension`
/// values (`Px` -> `Length` pixels, `Percent(v)` -> `Percent(v / 100.0)`),
/// `border_color` is set to `color` on all four sides, and `border_style` is
/// always forced to `Solid` on all four sides (so zero `width` yields no visible
/// border, and non-zero `width` draws a solid border).
///
/// `radius` (in logical pixels) is only a fallback for rounded painting:
/// `ComputedStyle::corners4()` returns `cs.corners` when `cs.corners` is `Some`,
/// and falls back to `Corners::all(cs.border.radius)` when `cs.corners` is
/// `None`. `Style::radius(r)` sets both `border.radius` and uniform `corners`.
#derive(Eq)
pub(all) struct Border {
  /// Per-side border widths as an `Edge` (`Dim::Px` values in logical pixels
  /// are standard; `Dim::Percent` maps to fractional `Percent` in bridge).
  width : Edge
  /// Border colour applied uniformly to all four sides (straight-alpha
  /// `Color`).
  color : Color
  /// Uniform border/corner radius in logical pixels used as fallback by
  /// `ComputedStyle::corners4()` when `ComputedStyle.corners` is `None` (default
  /// `0.0` = square corners).
  radius : Double
}

///|
/// Creates a `Border` with uniform logical pixel width `width` on all four
/// sides (`Edge::all(width)`), uniform colour `color` and square corners
/// (`radius = 0.0`). `width` is in pixels.
pub fn Border::new(width : Double, color : Color) -> Border {
  { width: Edge::all(width), color, radius: 0.0 }
}

///|
/// Returns a copy of `self` with `radius` set to `r` logical pixels, keeping
/// `width` and `color` unchanged.
///
/// Note: this only sets `border.radius`. If applied via `Style::border(b)` onto
/// a `ComputedStyle` that already has `Some(corners)`, `corners4()` still
/// prefers `corners`; use `Style::radius(r)` to update both `border.radius` and
/// uniform `corners`.
pub fn Border::radius(self : Border, r : Double) -> Border {
  { width: self.width, color: self.color, radius: r }
}

///|
/// A CSS-like `box-shadow` entry (`ComputedStyle.shadow` is `Array[Shadow]`;
/// `Style::shadow(s)` sets the shadow list to the single-element `[s]`).
///
/// Outer shadows (`inset = false`) are painted behind the element's background
/// box; inset shadows (`inset = true`) are painted inside the box on top of the
/// background. Shadows with `color.a <= 0.0` are skipped by `@ui` painting.
/// Offsets, blur and spread are all in logical pixels.
#derive(Eq)
pub(all) struct Shadow {
  /// Horizontal shadow offset in logical pixels (positive shifts the shadow
  /// right, negative shifts it left; `0.0` aligned with box).
  x : Double
  /// Vertical shadow offset in logical pixels (positive shifts the shadow
  /// down, negative shifts it up; `0.0` aligned with box).
  y : Double
  /// Blur radius in logical pixels (CSS `box-shadow` blur value; `0.0` = sharp
  /// shadow with no blur, larger positive values soften edges outward).
  blur : Double
  /// Spread in logical pixels expanding (`> 0.0`) or contracting (`< 0.0`) the
  /// shadow box symmetrically on all sides before blur (`0.0` = matches box
  /// size).
  spread : Double
  /// Shadow colour (straight-alpha `Color`; alpha `0.0` skips drawing this
  /// shadow).
  color : Color
  /// When `true`, draws an inner shadow inside the box on top of the element
  /// background (`box-shadow: inset ...`); when `false` (default) draws an
  /// outer shadow behind the element background.
  inset : Bool
}

///|
/// Creates a `Shadow` from optional named arguments; omitted arguments use
/// their defaults:
/// - `x`: horizontal offset in logical pixels (default `0.0`).
/// - `y`: vertical offset in logical pixels (default `0.0`).
/// - `blur`: blur radius in logical pixels (default `0.0` = sharp).
/// - `spread`: spread in logical pixels (default `0.0`).
/// - `color`: shadow `Color` (default `Color::rgba(0, 0, 0, 0.35)`, translucent
///   black).
/// - `inset`: inner-shadow flag (default `false` = outer shadow).
///
/// With all defaults zero for `x`, `y`, `blur` and `spread`, an outer shadow
/// coincides with the box and is hidden behind it — pass a non-zero offset,
/// `blur` or `spread` (for example `Shadow::new(y=2.0, blur=8.0)`) for a visible
/// outer shadow.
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
/// Returns a copy of `self` with shadow colour replaced by `color`, keeping
/// `x`, `y`, `blur`, `spread` and `inset` unchanged (`self` is not mutated).
/// Call with parentheses (`sh.color(c)`) to distinguish from the `color` field.
pub fn Shadow::color(self : Shadow, color : Color) -> Shadow {
  { ..self, color }
}

///|
/// Returns a copy of `self` with horizontal offset `x` and vertical offset `y`
/// (both in logical pixels), keeping `blur`, `spread`, `color` and `inset`
/// unchanged (`self` is not mutated).
pub fn Shadow::offset(self : Shadow, x : Double, y : Double) -> Shadow {
  { ..self, x, y }
}

///|
/// Interaction flags used by `resolve` and `resolve_root` to select which state
/// overlays of a `Style` patch are active (`hover`, `active`, `focus`,
/// `disabled`). Any subset of flags may be `true` simultaneously (they are not
/// mutually exclusive).
///
/// Overlay priority order in `resolve`: the base `Style` patch is applied first,
/// then active overlays in the fixed order `hover` -> `active` -> `focus` ->
/// `disabled` (so later overlays win on fields set by more than one active
/// overlay), and finally the optional `anim` patch when provided.
///
/// Example:
/// ```mbt nocheck
/// let button = Style::new()
///   .bg(Color::rgb(49, 50, 68))
///   .hover(Style::new().bg(Color::rgb(69, 71, 90)))
/// let flags = { ..StateFlags::none(), hover: true }
/// let cs = resolve_root(button, theme=Theme::dark(), flags=flags)
/// ignore(cs.bg_paint)
/// ```
#derive(Eq)
pub(all) struct StateFlags {
  /// When `true`, the element is hovered by the pointer and its `Style.hover`
  /// overlay is applied (first of the four state overlays).
  hover : Bool
  /// When `true`, the element is actively pressed and its `Style.active`
  /// overlay is applied after `hover` and before `focus`.
  active : Bool
  /// When `true`, the element has keyboard/focus state and its `Style.focus`
  /// overlay is applied after `active` and before `disabled`.
  focus : Bool
  /// When `true`, the element is disabled and its `Style.disabled` overlay is
  /// applied last among state overlays (highest state-overlay priority).
  disabled : Bool
}

///|
/// Returns `StateFlags` with all four interaction flags `false`
/// (`hover = false, active = false, focus = false, disabled = false`), so no
/// state overlays are applied. This is also the default `flags` value used by
/// `resolve` when `flags` is omitted.
pub fn StateFlags::none() -> StateFlags {
  { hover: false, active: false, focus: false, disabled: false }
}

///|
/// Application theme: palette and default typography/radius tokens that seed
/// `ComputedStyle::initial(theme)`, `resolve(style, theme=...)` and
/// `resolve_root(style, theme=...)`. This is a pure MoonBit value struct,
/// separate from the native kit's built-in theme (`@kit.Theme`).
///
/// Fields `fg`, `border`, `font_size`, `font_family`, `font_weight` and
/// `line_height` seed initial/inherited `ComputedStyle` values directly.
/// Palette tokens `bg`, `surface`, `muted`, `accent`, `accent_fg` and `radius`
/// are convenience tokens for application/widget styles — `ComputedStyle::initial`
/// leaves `bg_paint` transparent, `border.radius` `0.0` and `corners` `None`
/// (apply `theme.bg` or `theme.radius` explicitly in widget `Style` builders).
#derive(Eq)
pub(all) struct Theme {
  /// Palette token for application/window backgrounds (`Color`). Not written
  /// to `ComputedStyle.bg_paint` by `initial` (initial `bg_paint` is transparent).
  bg : Color
  /// Palette token for elevated surfaces such as panels, cards and dialogs
  /// (`Color`); applied by app/widget styles as needed.
  surface : Color
  /// Default foreground/text colour (`Color`); seeds `ComputedStyle.color`
  /// (which is inherited by child elements).
  fg : Color
  /// Palette token for secondary or muted text and icons (`Color`); used by
  /// app/widget styles.
  muted : Color
  /// Default border colour (`Color`); seeds `ComputedStyle.border.color`
  /// (initial border `width` remains `Edge::zero()` = 0 px).
  border : Color
  /// Palette token for primary accents, highlights and active controls
  /// (`Color`); used by app/widget styles.
  accent : Color
  /// Palette token for foreground text/icons intended to sit on top of
  /// `accent` fills (`Color`).
  accent_fg : Color
  /// Default font size in logical pixels (`14.0` in built-in themes); seeds
  /// `ComputedStyle.font_size` (inherited).
  font_size : Double
  /// Default font family name (`""` = runtime default font family); seeds
  /// `ComputedStyle.font_family` (inherited).
  font_family : String
  /// Default numeric font weight (`400.0` = regular in built-in themes, `700.0`
  /// typical bold; `@ui` selects bold face when `font_weight >= 600.0`); seeds
  /// `ComputedStyle.font_weight` (inherited).
  font_weight : Double
  /// Default unitless line-height multiplier of `font_size` (`1.35` in built-in
  /// themes, so line height in pixels is `font_size * line_height`); seeds
  /// `ComputedStyle.line_height` (inherited).
  line_height : Double
  /// Default corner radius token in logical pixels for themed controls (`6.0`
  /// in built-in themes). Token only: apply via `Style::radius(theme.radius)`;
  /// `ComputedStyle::initial` does not apply it to `border.radius` or `corners`.
  radius : Double
}

///|
/// Returns the built-in dark theme palette: `bg` `(30, 30, 46)`, `surface`
/// `(49, 50, 68)`, `fg` `(205, 214, 244)`, `muted` `(166, 173, 200)`, `border`
/// `(69, 71, 90)`, `accent` `(137, 180, 250)`, `accent_fg` `(17, 17, 27)` (all
/// opaque, `a = 1.0`), with defaults `font_size = 14.0` px, `font_family = ""`,
/// `font_weight = 400.0`, `line_height = 1.35` (unitless multiplier) and
/// `radius = 6.0` px.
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
/// Returns the built-in light theme palette: `bg` `(239, 241, 245)`, `surface`
/// `(204, 208, 218)`, `fg` `(76, 79, 105)`, `muted` `(108, 111, 133)`, `border`
/// `(172, 176, 190)`, `accent` `(30, 102, 245)`, `accent_fg` `(255, 255, 255)`
/// (all opaque, `a = 1.0`), with the same typography and radius defaults as
/// `Theme::dark` (`font_size = 14.0` px, `font_family = ""`, `font_weight =
/// 400.0`, `line_height = 1.35` unitless, `radius = 6.0` px).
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
/// Returns the default application `Theme`, which is `Theme::dark()`. Used as
/// the fallback theme when `theme` is omitted in `ComputedStyle::initial`,
/// `resolve` and `resolve_root`.
pub fn Theme::default() -> Theme {
  Theme::dark()
}
