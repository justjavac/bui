// Specialised widget data and immediate widget drawing (C: BK_ramp_*,
// BK_curve_*, BK_histogram_set, BK_gridview_set_colors, BK_link_fields,
// BK_draw_widget + BKWidgetDraw).

///|
/// C: `int BK_ramp_count(BKNode * ramp)`
///
/// Number of stops of a `"ramp"` colour ramp (`0` for a non-ramp node).
pub fn ramp_count(ramp : Node) -> Int {
  if ramp.kind() != "ramp" {
    return 0
  }
  @bui.ramp_count(ramp.inner)
}

///|
/// C: `void BK_ramp_get(BKNode * ramp, int i, float * r_pos, float r_rgba[4])`
///
/// Stop `i` of a colour ramp as `(position, colour)`, or `None` out of range.
pub fn ramp_get(ramp : Node, i : Int) -> (Double, Rgba)? {
  if i < 0 || i >= ramp_count(ramp) {
    return None
  }
  let pos : FixedArray[Float] = [0.0]
  let rgba : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  @bui.ramp_get(ramp.inner, i, pos, rgba)
  Some((pos[0].to_double(), rgba_from_floats(rgba)))
}

///|
/// C: `void BK_ramp_set(BKNode * ramp, const float * pos, const float (*rgba)[4], int n)`
///
/// Replaces the ramp's stops (`position` 0..1, colour straight alpha).
pub fn ramp_set(ramp : Node, stops : Array[(Double, Rgba)]) -> Unit {
  if ramp.kind() != "ramp" {
    return
  }
  let n = stops.length()
  let pos : FixedArray[Float] = FixedArray::make(if n == 0 { 1 } else { n }, 0.0)
  let rgba : FixedArray[Float] = FixedArray::make(if n == 0 { 4 } else { n * 4 }, 0.0)
  for i = 0; i < n; i = i + 1 {
    let (p, c) = stops[i]
    pos[i] = Float::from_double(p)
    rgba[i * 4] = Float::from_double(c.r)
    rgba[i * 4 + 1] = Float::from_double(c.g)
    rgba[i * 4 + 2] = Float::from_double(c.b)
    rgba[i * 4 + 3] = Float::from_double(c.a)
  }
  @bui.ramp_set(ramp.inner, pos, rgba, n)
}

///|
/// C: `int BK_ramp_active(BKNode * ramp)`
///
/// Index of the active stop.
pub fn ramp_active(ramp : Node) -> Int {
  if ramp.kind() != "ramp" {
    return 0
  }
  @bui.ramp_active(ramp.inner)
}

///|
/// C: `void BK_ramp_evaluate(BKNode * ramp, float t, float r_rgba[4])`
///
/// The ramp's colour at `t` in `0..1`.
pub fn ramp_evaluate(ramp : Node, t : Double) -> Rgba {
  let rgba : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  if ramp.kind() != "ramp" {
    return rgba_from_floats(rgba)
  }
  @bui.ramp_evaluate(ramp.inner, Float::from_double(t), rgba)
  rgba_from_floats(rgba)
}

///|
/// C: `void BK_ramp_set_active_color(BKNode * ramp, const float rgba[4])`
///
/// Sets the colour of the active stop.
pub fn ramp_set_active_color(ramp : Node, color : Rgba) -> Unit {
  if ramp.kind() != "ramp" {
    return
  }
  @bui.ramp_set_active_color(ramp.inner, color.to_floats())
}

///|
/// C: `int BK_curve_count(BKNode * curve, int channel)`
///
/// Number of points of a curve channel (0..3: combined, R, G, B).
pub fn curve_count(curve : Node, channel : Int) -> Int {
  if curve.kind() != "curve" {
    return 0
  }
  @bui.curve_count(curve.inner, channel)
}

///|
/// C: `void BK_curve_get(BKNode * curve, int channel, int i, float r_xy[2])`
///
/// Point `i` of a curve channel as `(x, y)`, or `None` out of range.
pub fn curve_get(curve : Node, channel : Int, i : Int) -> (Double, Double)? {
  if i < 0 || i >= curve_count(curve, channel) {
    return None
  }
  let xy : FixedArray[Float] = [0.0, 0.0]
  @bui.curve_get(curve.inner, channel, i, xy)
  Some((xy[0].to_double(), xy[1].to_double()))
}

///|
/// C: `void BK_curve_set(BKNode * curve, int channel, const float (*xy)[2], int n)`
///
/// Replaces the points of a curve channel.
pub fn curve_set(curve : Node, channel : Int, points : Array[(Double, Double)]) -> Unit {
  if curve.kind() != "curve" {
    return
  }
  let n = points.length()
  let xy : FixedArray[Float] = FixedArray::make(if n == 0 { 2 } else { n * 2 }, 0.0)
  for i = 0; i < n; i = i + 1 {
    let (x, y) = points[i]
    xy[i * 2] = Float::from_double(x)
    xy[i * 2 + 1] = Float::from_double(y)
  }
  @bui.curve_set(curve.inner, channel, xy, n)
}

///|
/// C: `float BK_curve_evaluate(BKNode * curve, int channel, float x)`
///
/// Evaluates a curve channel at `x`.
pub fn curve_evaluate(curve : Node, channel : Int, x : Double) -> Double {
  if curve.kind() != "curve" {
    return 0.0
  }
  @bui.curve_evaluate(curve.inner, channel, Float::from_double(x)).to_double()
}

///|
/// C: `void BK_histogram_set(BKNode * hist, const float * bins, int n, int channels)`
///
/// Replaces a histogram's bins. `bins` holds `count * channels` values
/// (per bin, one value per channel); `channels` is 1..3.
pub fn histogram_set(hist : Node, bins : FixedArray[Float], channels : Int) -> Unit {
  if hist.kind() != "histogram" {
    return
  }
  let ch = if channels < 1 { 1 } else if channels > 3 { 3 } else { channels }
  let count = bins.length() / ch
  if count <= 0 {
    @bui.histogram_set(hist.inner, bins, 0, ch)
  } else {
    @bui.histogram_set(hist.inner, bins, count, ch)
  }
}

///|
/// C: `void BK_gridview_set_colors(BKNode * grid, const float (*colors)[4], int n)`
///
/// Per-tile preview colours (alpha 0 lets the tile's icon show).
pub fn gridview_set_colors(grid : Node, colors : Array[Rgba]) -> Unit {
  if grid.kind() != "gridview" {
    return
  }
  let n = colors.length()
  let flat : FixedArray[Float] = FixedArray::make(if n == 0 { 4 } else { n * 4 }, 0.0)
  for i = 0; i < n; i = i + 1 {
    let c = colors[i]
    flat[i * 4] = Float::from_double(c.r)
    flat[i * 4 + 1] = Float::from_double(c.g)
    flat[i * 4 + 2] = Float::from_double(c.b)
    flat[i * 4 + 3] = Float::from_double(c.a)
  }
  @bui.gridview_set_colors(grid.inner, flat, n)
}

///|
/// C: `BKNode * BK_picker_part(BKNode * picker, const char * name)`
///
/// A colour picker popup's part by name: `"area"`, `"strip"`, `"tabs"`,
/// `"slider0"`..`"slider2"`, `"alpha"`, `"hex"`, `"dropper"` (borrowed, or
/// `None` when the node has no such part).
pub fn picker_part(picker : Node, name : String) -> Node? {
  match @bui.picker_part(picker.inner, name) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// A rectangle with fractional coordinates (for `WidgetDraw`).
pub(all) struct RectF {
  /// Left x in raster pixels (at `BK_scale()`).
  x : Double
  /// Top y in raster pixels (at `BK_scale()`).
  y : Double
  /// Width in raster pixels.
  w : Double
  /// Height in raster pixels.
  h : Double
}

///|
/// Builds a fractional `RectF` from position `(x, y)` and size `(w, h)` in raster pixels.
pub fn RectF::new(x : Double, y : Double, w : Double, h : Double) -> RectF {
  { x, y, w, h }
}

fn rf_round_half(v : Double) -> Int32 {
  if v >= 0.0 {
    (v + 0.5).to_int()
  } else {
    (v - 0.5).to_int()
  }
}

///|
/// `true` when width or height is `<= 0.0`.
pub fn RectF::is_empty(self : RectF) -> Bool {
  self.w <= 0.0 || self.h <= 0.0
}

///|
/// Half-open point containment `[x, x + w) x [y, y + h)` in fractional
/// coordinates. Empty rectangles contain no points.
pub fn RectF::contains(self : RectF, x : Double, y : Double) -> Bool {
  !self.is_empty() &&
  x >= self.x &&
  x < self.x + self.w &&
  y >= self.y &&
  y < self.y + self.h
}

///|
/// Translates top-left by `(dx, dy)` in fractional pixels.
pub fn RectF::offset(self : RectF, dx : Double, dy : Double) -> RectF {
  { x: self.x + dx, y: self.y + dy, w: self.w, h: self.h, }
}

///|
/// Symmetrically shrinks all four sides by `dx` (`dy` defaults to `dx`)
/// fractional pixels. Width and height stay `>= 0.0` and keep their center
/// when clamped; negative values expand.
pub fn RectF::inset(self : RectF, dx : Double, dy? : Double) -> RectF {
  let dyy = dy.unwrap_or(dx)
  let w0 = self.w - 2.0 * dx
  let h0 = self.h - 2.0 * dyy
  let cw = if w0 < 0.0 { 0.0 } else { w0 }
  let ch = if h0 < 0.0 { 0.0 } else { h0 }
  {
    x: self.x + (self.w - cw) * 0.5,
    y: self.y + (self.h - ch) * 0.5,
    w: cw,
    h: ch,
  }
}

///|
/// Symmetrically expands all four sides by `dx` (`dy` defaults to `dx`).
pub fn RectF::inflated(self : RectF, dx : Double, dy? : Double) -> RectF {
  let dyy = dy.unwrap_or(dx)
  let w0 = self.w + 2.0 * dx
  let h0 = self.h + 2.0 * dyy
  let cw = if w0 < 0.0 { 0.0 } else { w0 }
  let ch = if h0 < 0.0 { 0.0 } else { h0 }
  {
    x: self.x + (self.w - cw) * 0.5,
    y: self.y + (self.h - ch) * 0.5,
    w: cw,
    h: ch,
  }
}

///|
/// Overlap rectangle, or `None` when there is no positive-area overlap.
pub fn RectF::intersect(self : RectF, other : RectF) -> RectF? {
  let nx = if self.x > other.x { self.x } else { other.x }
  let ny = if self.y > other.y { self.y } else { other.y }
  let r0 = self.x + self.w
  let r1 = other.x + other.w
  let b0 = self.y + self.h
  let b1 = other.y + other.h
  let rx = if r0 < r1 { r0 } else { r1 }
  let ry = if b0 < b1 { b0 } else { b1 }
  let w = rx - nx
  let h = ry - ny
  if w <= 0.0 || h <= 0.0 {
    None
  } else {
    Some({ x: nx, y: ny, w, h, })
  }
}

///|
/// Bounding rectangle of both non-empty rectangles (an empty input is ignored).
pub fn RectF::union(self : RectF, other : RectF) -> RectF {
  if self.is_empty() {
    return other
  }
  if other.is_empty() {
    return self
  }
  let x0 = if self.x < other.x { self.x } else { other.x }
  let y0 = if self.y < other.y { self.y } else { other.y }
  let r0 = self.x + self.w
  let r1 = other.x + other.w
  let b0 = self.y + self.h
  let b1 = other.y + other.h
  let rx = if r0 > r1 { r0 } else { r1 }
  let ry = if b0 > b1 { b0 } else { b1 }
  { x: x0, y: y0, w: rx - x0, h: ry - y0, }
}

///|
/// Fractional center `(cx, cy)` of this rectangle.
pub fn RectF::center(self : RectF) -> (Double, Double) {
  (self.x + self.w * 0.5, self.y + self.h * 0.5)
}

///|
/// Converts to integer `Rect` (same size/position, fractional parts kept only
/// after nearest rounding of `x`, `y`, `w`, `h` half away from zero).
pub fn RectF::round_rect_px(self : RectF) -> Rect {
  {
    x: rf_round_half(self.x),
    y: rf_round_half(self.y),
    w: rf_round_half(self.w),
    h: rf_round_half(self.h),
  }
}



///|
/// A clip box `[x0, y0, x1, y1]` (for `WidgetDraw`; `x1 <= x0` = no clip).
pub(all) struct Clip {
  /// Left clip edge in raster pixels.
  x0 : Double
  /// Top clip edge in raster pixels.
  y0 : Double
  /// Right clip edge (`<= x0` disables the clip).
  x1 : Double
  /// Bottom clip edge in raster pixels.
  y1 : Double
}

///|
/// Builds a `Clip` box from edge coordinates `(x0, y0, x1, y1)` in raster pixels.
pub fn Clip::new(x0 : Double, y0 : Double, x1 : Double, y1 : Double) -> Clip {
  { x0, y0, x1, y1 }
}

///|
/// One immediate widget draw (C: `BKWidgetDraw`), passed to
/// `Raster::draw_widget`. `kind` and `state` are the kit's `BK_WIDGET_*` /
/// `BK_WS_*` values; `corners` are `BK_CORNERS_*` bits (`15` = all);
/// `align` is `0` left, `1` centre, `2` right, `-1` the widget's own.
/// `color` is the swatch colour or the label ink (alpha `< 0` = theme).
pub(all) struct WidgetDraw {
  /// Widget kind (`WIDGET_*` constants).
  kind : Int
  /// State bitmask of `WS_*` bits (`WS_HOVER`, `WS_PRESSED`, `WS_SELECTED`, ...).
  state : Int
  /// Rounded-corner mask: TL 1, TR 2, BR 4, BL 8 (`15` = all).
  corners : Int
  /// Text align: `0` left, `1` centre, `2` right, `-1` widget default.
  align : Int
  /// Widget box `(x, y, w, h)` in raster pixels at `BK_scale()`.
  rect : RectF
  /// Optional clip `[x0, y0, x1, y1]` narrowing the raster clip (`None` = none).
  clip : Clip?
  /// Optional text box for label/list/menu-item/disclosure (`None` or `w <= 0` = own layout).
  text_rect : RectF?
  /// Value: fill factor for slider/progress, direction/mode for arrow/menu-item.
  value : Double
  /// Swatch colour or label ink (alpha `< 0` uses theme ink).
  color : Rgba
  /// Auxiliary floats (menu-item check colour at `[0..1]`, disclosure arrow centre x at `[0]`).
  aux : Rgba
  /// Primary UTF-8 label text.
  text : String
  /// Secondary text (number/slider right text; menu-item shortcut).
  text2 : String
}

///|
/// Builds `WidgetDraw` for `kind` over `rect`: `state = 0`, `corners = 15`, `align = -1`, theme `color`, empty texts.
pub fn WidgetDraw::new(kind : Int, rect : RectF) -> WidgetDraw {
  {
    kind,
    state: 0,
    corners: 15,
    align: -1,
    rect,
    clip: None,
    text_rect: None,
    value: 0.0,
    color: Rgba::new(0.0, 0.0, 0.0, -1.0),
    aux: Rgba::new(0.0, 0.0, 0.0, 0.0),
    text: "",
    text2: "",
  }
}

///|
/// Returns a copy of this `WidgetDraw` with `state` bitmask set.
pub fn WidgetDraw::with_state(self : WidgetDraw, state : Int) -> WidgetDraw {
  { ..self, state }
}

///|
/// Returns a copy of this `WidgetDraw` with `corners` mask set.
pub fn WidgetDraw::with_corners(self : WidgetDraw, corners : Int) -> WidgetDraw {
  { ..self, corners }
}

///|
/// Returns a copy of this `WidgetDraw` with `align` mode set.
pub fn WidgetDraw::with_align(self : WidgetDraw, align : Int) -> WidgetDraw {
  { ..self, align }
}

///|
/// Returns a copy of this `WidgetDraw` with `clip` set to `Some(clip)`.
pub fn WidgetDraw::with_clip(self : WidgetDraw, clip : Clip) -> WidgetDraw {
  { ..self, clip: Some(clip) }
}

///|
/// Returns a copy of this `WidgetDraw` with `text_rect` set to `Some(text_rect)`.
pub fn WidgetDraw::with_text_rect(self : WidgetDraw, text_rect : RectF) -> WidgetDraw {
  { ..self, text_rect: Some(text_rect) }
}

///|
/// Returns a copy of this `WidgetDraw` with `value` set.
pub fn WidgetDraw::with_value(self : WidgetDraw, value : Double) -> WidgetDraw {
  { ..self, value }
}

///|
/// Returns a copy of this `WidgetDraw` with `color` set.
pub fn WidgetDraw::with_color(self : WidgetDraw, color : Rgba) -> WidgetDraw {
  { ..self, color }
}

///|
/// Returns a copy of this `WidgetDraw` with `aux` set.
pub fn WidgetDraw::with_aux(self : WidgetDraw, aux : Rgba) -> WidgetDraw {
  { ..self, aux }
}

///|
/// Returns a copy of this `WidgetDraw` with `text` set.
pub fn WidgetDraw::with_text(self : WidgetDraw, text : String) -> WidgetDraw {
  { ..self, text }
}

///|
/// Returns a copy of this `WidgetDraw` with `text2` set.
pub fn WidgetDraw::with_text2(self : WidgetDraw, text2 : String) -> WidgetDraw {
  { ..self, text2 }
}

///|
fn widget_draw_to_bui(self : WidgetDraw) -> @bui.WidgetDraw {
  let w = @bui.WidgetDraw::new()
  w.set_kind(self.kind)
  w.set_state(self.state)
  w.set_corners(self.corners)
  w.set_align(self.align)
  w.set_rect(0, Float::from_double(self.rect.x))
  w.set_rect(1, Float::from_double(self.rect.y))
  w.set_rect(2, Float::from_double(self.rect.w))
  w.set_rect(3, Float::from_double(self.rect.h))
  match self.clip {
    Some(c) => {
      w.set_clip(0, Float::from_double(c.x0))
      w.set_clip(1, Float::from_double(c.y0))
      w.set_clip(2, Float::from_double(c.x1))
      w.set_clip(3, Float::from_double(c.y1))
    }
    None => {
      w.set_clip(0, 0.0)
      w.set_clip(1, 0.0)
      w.set_clip(2, 0.0)
      w.set_clip(3, 0.0)
    }
  }
  match self.text_rect {
    Some(t) => {
      w.set_text_rect(0, Float::from_double(t.x))
      w.set_text_rect(1, Float::from_double(t.y))
      w.set_text_rect(2, Float::from_double(t.w))
      w.set_text_rect(3, Float::from_double(t.h))
    }
    None => {
      w.set_text_rect(0, 0.0)
      w.set_text_rect(1, 0.0)
      w.set_text_rect(2, 0.0)
      w.set_text_rect(3, 0.0)
    }
  }
  w.set_value(Float::from_double(self.value))
  let c = self.color
  let a = self.aux
  w.set_color(0, Float::from_double(c.r))
  w.set_color(1, Float::from_double(c.g))
  w.set_color(2, Float::from_double(c.b))
  w.set_color(3, Float::from_double(c.a))
  w.set_aux(0, Float::from_double(a.r))
  w.set_aux(1, Float::from_double(a.g))
  w.set_aux(2, Float::from_double(a.b))
  w.set_aux(3, Float::from_double(a.a))
  w
}

///|
/// C: `void BK_draw_widget(BuiRaster * r, const BKWidgetDraw * w)`
///
/// Draws one kit-styled widget (label, button, slider, ...) immediately.
/// `text` and `text2` are passed as temporary stack strings (freed after the
/// call, never stored in the struct box).
pub fn Raster::draw_widget(self : Raster, draw : WidgetDraw) -> Unit {
  @bui.draw_widget_strings(
    self.inner, widget_draw_to_bui(draw), draw.text, draw.text2,
  )
}

// ---- immediate widget kinds and states (BK_WIDGET_* / BK_WS_*) --------

///|
/// `@bui.BK_WIDGET_BUTTON`: push button, text centred.
pub const WIDGET_BUTTON : Int = @bui.BK_WIDGET_BUTTON

///|
/// `@bui.BK_WIDGET_TOGGLE`: toggle button (`WS_SELECTED` = on).
pub const WIDGET_TOGGLE : Int = @bui.BK_WIDGET_TOGGLE

///|
/// `@bui.BK_WIDGET_CHECKBOX`: option box + text (`WS_SELECTED` = checked).
pub const WIDGET_CHECKBOX : Int = @bui.BK_WIDGET_CHECKBOX

///|
/// `@bui.BK_WIDGET_RADIO`: round option + text (`WS_SELECTED` = chosen).
pub const WIDGET_RADIO : Int = @bui.BK_WIDGET_RADIO

///|
/// `@bui.BK_WIDGET_NUMBER`: number field with step arrows.
pub const WIDGET_NUMBER : Int = @bui.BK_WIDGET_NUMBER

///|
/// `@bui.BK_WIDGET_SLIDER`: number slider (`value` = fill factor).
pub const WIDGET_SLIDER : Int = @bui.BK_WIDGET_SLIDER

///|
/// `@bui.BK_WIDGET_TEXT`: text field.
pub const WIDGET_TEXT : Int = @bui.BK_WIDGET_TEXT

///|
/// `@bui.BK_WIDGET_MENU`: menu button with pulldown arrows.
pub const WIDGET_MENU : Int = @bui.BK_WIDGET_MENU

///|
/// `@bui.BK_WIDGET_PULLDOWN`: header pulldown.
pub const WIDGET_PULLDOWN : Int = @bui.BK_WIDGET_PULLDOWN

///|
/// `@bui.BK_WIDGET_MENU_ITEM`: menu row (`text2` = shortcut; `value` 1/2 = check off/on, 3 = submenu arrow).
pub const WIDGET_MENU_ITEM : Int = @bui.BK_WIDGET_MENU_ITEM

///|
/// `@bui.BK_WIDGET_LIST_ITEM`: list row.
pub const WIDGET_LIST_ITEM : Int = @bui.BK_WIDGET_LIST_ITEM

///|
/// `@bui.BK_WIDGET_SWATCH`: colour swatch (`color` = rgba, checker under alpha).
pub const WIDGET_SWATCH : Int = @bui.BK_WIDGET_SWATCH

///|
/// `@bui.BK_WIDGET_PROGRESS`: progress bar (`value` = factor).
pub const WIDGET_PROGRESS : Int = @bui.BK_WIDGET_PROGRESS

///|
/// `@bui.BK_WIDGET_TAB`: tab (`WS_SELECTED` = current tab).
pub const WIDGET_TAB : Int = @bui.BK_WIDGET_TAB

///|
/// `@bui.BK_WIDGET_PANEL_HEADER`: panel header (disclosure arrow + title; `WS_OPEN`).
pub const WIDGET_PANEL_HEADER : Int = @bui.BK_WIDGET_PANEL_HEADER

///|
/// `@bui.BK_WIDGET_DISCLOSURE`: tree disclosure row (`aux[0]` = triangle centre x, `0` = none).
pub const WIDGET_DISCLOSURE : Int = @bui.BK_WIDGET_DISCLOSURE

///|
/// `@bui.BK_WIDGET_MENU_BACK`: menu/popup backdrop with shadow.
pub const WIDGET_MENU_BACK : Int = @bui.BK_WIDGET_MENU_BACK

///|
/// `@bui.BK_WIDGET_TOOLTIP_BACK`: tooltip backdrop.
pub const WIDGET_TOOLTIP_BACK : Int = @bui.BK_WIDGET_TOOLTIP_BACK

///|
/// `@bui.BK_WIDGET_SEPARATOR`: separator line (horizontal unless `h > w`).
pub const WIDGET_SEPARATOR : Int = @bui.BK_WIDGET_SEPARATOR

///|
/// `@bui.BK_WIDGET_LABEL`: text alone at `text_rect`.
pub const WIDGET_LABEL : Int = @bui.BK_WIDGET_LABEL

///|
/// `@bui.BK_WIDGET_ARROW`: button with triangle (`value`: 0 right, 1 down, 2 left, 3 up).
pub const WIDGET_ARROW : Int = @bui.BK_WIDGET_ARROW

///|
/// `@bui.BK_WIDGET_BOX`: box backdrop.
pub const WIDGET_BOX : Int = @bui.BK_WIDGET_BOX

///|
/// `@bui.BK_WS_HOVER`: state bit for pointer hovering the widget (`1 << 0`).
pub const WS_HOVER : Int = @bui.BK_WS_HOVER

///|
/// `@bui.BK_WS_PRESSED`: state bit for widget pressed (`1 << 1`).
pub const WS_PRESSED : Int = @bui.BK_WS_PRESSED

///|
/// `@bui.BK_WS_SELECTED`: state bit for selected / toggled on (`1 << 2`).
pub const WS_SELECTED : Int = @bui.BK_WS_SELECTED

///|
/// `@bui.BK_WS_DISABLED`: state bit for disabled widget (`1 << 3`).
pub const WS_DISABLED : Int = @bui.BK_WS_DISABLED

///|
/// `@bui.BK_WS_EDITING`: state bit for text being typed (`1 << 4`).
pub const WS_EDITING : Int = @bui.BK_WS_EDITING

///|
/// `@bui.BK_WS_HOVER_LEFT`: state bit for pointer over left step arrow (`1 << 5`).
pub const WS_HOVER_LEFT : Int = @bui.BK_WS_HOVER_LEFT

///|
/// `@bui.BK_WS_HOVER_RIGHT`: state bit for pointer over right step arrow (`1 << 6`).
pub const WS_HOVER_RIGHT : Int = @bui.BK_WS_HOVER_RIGHT

///|
/// `@bui.BK_WS_MIXED`: state bit for indeterminate checkbox state (`1 << 7`).
pub const WS_MIXED : Int = @bui.BK_WS_MIXED
