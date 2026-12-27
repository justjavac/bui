// Shared value types for @kit.

///|
/// A colour, straight alpha, channels 0..1.
pub(all) struct Rgba {
  /// Red channel (`0.0..1.0`).
  r : Double
  /// Green channel (`0.0..1.0`).
  g : Double
  /// Blue channel (`0.0..1.0`).
  b : Double
  /// Straight (unpremultiplied) alpha (`0.0..1.0`, `1.0` = opaque).
  a : Double
}

///|
/// Builds an `Rgba` from `(r, g, b, a)` channels (`0.0..1.0`, straight alpha).
pub fn Rgba::new(r : Double, g : Double, b : Double, a : Double) -> Rgba {
  { r, g, b, a }
}

///|
/// Builds an opaque `Rgba` colour from `(r, g, b)` (`a = 1.0`).
pub fn Rgba::rgb(r : Double, g : Double, b : Double) -> Rgba {
  { r, g, b, a: 1.0 }
}

///|
fn rgba_hex_nibble(c : Char) -> Int? {
  let code = c.to_int()
  if code >= 48 && code <= 57 {
    Some(code - 48)
  } else if code >= 97 && code <= 102 {
    Some(code - 87)
  } else if code >= 65 && code <= 70 {
    Some(code - 55)
  } else {
    None
  }
}

///|
/// Parses `#rgb`, `#rgba`, `#rrggbb` or `#rrggbbaa` (the `#` is optional).
pub fn Rgba::hex(text : String) -> Rgba? {
  let chars = text.to_array()
  let n = chars.length()
  let start = if n > 0 && chars[0] == '#' { 1 } else { 0 }
  let len = n - start
  if len != 3 && len != 4 && len != 6 && len != 8 {
    return None
  }
  let vals : Array[Int] = []
  for i = 0; i < len; i = i + 1 {
    match rgba_hex_nibble(chars[start + i]) {
      Some(v) => vals.push(v)
      None => return None
    }
  }
  let byte = fn(hi : Int, lo : Int) -> Double {
    ((hi * 16 + lo) * 10000 / 255).to_double() / 10000.0
  }
  if len == 3 || len == 4 {
    let a = if len == 4 { byte(vals[3], vals[3]) } else { 1.0 }
    Some(
      Rgba::new(
        byte(vals[0], vals[0]),
        byte(vals[1], vals[1]),
        byte(vals[2], vals[2]),
        a,
      ),
    )
  } else {
    let a = if len == 8 { byte(vals[6], vals[7]) } else { 1.0 }
    Some(
      Rgba::new(
        byte(vals[0], vals[1]),
        byte(vals[2], vals[3]),
        byte(vals[4], vals[5]),
        a,
      ),
    )
  }
}

///|
/// The colour as the four floats the C API takes.
pub fn Rgba::to_floats(self : Rgba) -> FixedArray[Float] {
  let out : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  out[0] = Float::from_double(self.r)
  out[1] = Float::from_double(self.g)
  out[2] = Float::from_double(self.b)
  out[3] = Float::from_double(self.a)
  out
}

fn rgba_clamp01(v : Double) -> Double {
  if v < 0.0 {
    0.0
  } else if v > 1.0 {
    1.0
  } else {
    v
  }
}

///|
fn rgba_hex_byte(sb : StringBuilder, v : Double) -> Unit {
  let n0 = (v * 255.0 + 0.5).to_int()
  let n = if n0 < 0 { 0 } else if n0 > 255 { 255 } else { n0 }
  let digits = "0123456789abcdef".to_array()
  sb.write_char(digits[n / 16])
  sb.write_char(digits[n % 16])
}

///|
/// Returns this colour with its alpha replaced by `a` (`0.0..1.0`, clamped;
/// `r`, `g`, `b` are unchanged, still straight/unpremultiplied).
///
/// ```mbt nocheck
/// let c = @kit.Rgba::rgb(0.2, 0.5, 1.0).with_alpha(0.5)
/// ```
pub fn Rgba::with_alpha(self : Rgba, a : Double) -> Rgba {
  Rgba::new(self.r, self.g, self.b, rgba_clamp01(a))
}

///|
/// Returns this colour with alpha multiplied by `factor` (`a * factor`,
/// result clamped to `0.0..1.0`). Useful for hover/disabled fades that
/// preserve a colour's existing alpha relative scaling.
pub fn Rgba::opacity(self : Rgba, factor : Double) -> Rgba {
  Rgba::new(self.r, self.g, self.b, rgba_clamp01(self.a * factor))
}

///|
/// Linearly interpolates all four straight channels from `self` (`t = 0`)
/// to `other` (`t = 1`), with `t` clamped to `0.0..1.0`.
pub fn Rgba::mix(self : Rgba, other : Rgba, t : Double) -> Rgba {
  let u = rgba_clamp01(t)
  Rgba::new(
    self.r + (other.r - self.r) * u,
    self.g + (other.g - self.g) * u,
    self.b + (other.b - self.b) * u,
    self.a + (other.a - self.a) * u,
  )
}

///|
/// Formats as a lowercase hex colour string `#rrggbb`, or `#rrggbbaa` when
/// `alpha` is `true`. Channels are clamped to `0.0..1.0` and rounded to the
/// nearest byte, so `Rgba::hex` round-trips within half a byte (`0.002`).
pub fn Rgba::to_hex(self : Rgba, alpha? : Bool) -> String {
  let sb = StringBuilder()
  sb.write_char('#')
  rgba_hex_byte(sb, self.r)
  rgba_hex_byte(sb, self.g)
  rgba_hex_byte(sb, self.b)
  if alpha.unwrap_or(false) {
    rgba_hex_byte(sb, self.a)
  }
  sb.to_string()
}

///|
fn rgba_from_floats(a : FixedArray[Float]) -> Rgba {
  Rgba::new(a[0].to_double(), a[1].to_double(), a[2].to_double(), a[3].to_double())
}

///|
/// A rectangle in window pixels, top-left origin.
pub(all) struct Rect {
  /// Left edge x in window pixels.
  x : Int
  /// Top edge y in window pixels.
  y : Int
  /// Width in pixels.
  w : Int
  /// Height in pixels.
  h : Int
}

///|
/// Builds a `Rect` with top-left `(x, y)` and size `(w, h)` in pixels.
pub fn Rect::new(x : Int, y : Int, w : Int, h : Int) -> Rect {
  { x, y, w, h }
}

///|
/// `true` when width or height is non-positive.
pub fn Rect::is_empty(self : Rect) -> Bool {
  self.w <= 0 || self.h <= 0
}

///|
/// Half-open point containment `[x, x + w) x [y, y + h)`: the right and bottom
/// edges belong to the adjacent rectangle, so tiled button/hit boxes never
/// both claim a boundary point. Empty rectangles contain no points.
pub fn Rect::contains(self : Rect, x : Double, y : Double) -> Bool {
  !self.is_empty() &&
  x >= self.x.to_double() &&
  x < (self.x + self.w).to_double() &&
  y >= self.y.to_double() &&
  y < (self.y + self.h).to_double()
}

///|
/// `true` when `other` is non-empty and lies entirely inside this rectangle.
pub fn Rect::contains_rect(self : Rect, other : Rect) -> Bool {
  !other.is_empty() &&
  other.x >= self.x &&
  other.y >= self.y &&
  other.x + other.w <= self.x + self.w &&
  other.y + other.h <= self.y + self.h
}

///|
/// Translates top-left by `(dx, dy)` pixels, keeping width and height.
pub fn Rect::offset(self : Rect, dx : Int32, dy : Int32) -> Rect {
  { x: self.x + dx, y: self.y + dy, w: self.w, h: self.h, }
}

///|
/// Same size with top-left moved to `(0, 0)` (node-local origin). Useful for
/// `CustomClass.draw` callbacks, whose `rect` carries the node's position in
/// raster coordinates rather than `(0, 0)`.
pub fn Rect::to_local(self : Rect) -> Rect {
  { x: 0, y: 0, w: self.w, h: self.h, }
}

///|
/// Converts integer `Rect` to fractional `RectF` (exact `Double` conversion
/// for layout and hit-testing math).
pub fn Rect::to_float(self : Rect) -> RectF {
  {
    x: self.x.to_double(),
    y: self.y.to_double(),
    w: self.w.to_double(),
    h: self.h.to_double(),
  }
}

///|
/// Symmetrically shrinks all four sides by `dx` pixels (`dy` defaults to `dx`).
/// Width and height never go below `0`; when clamped, the center stays fixed.
/// Negative `dx`/`dy` expand instead (`inset(-n)` = `inflated(n)`).
pub fn Rect::inset(self : Rect, dx : Int32, dy? : Int32) -> Rect {
  let dyy = dy.unwrap_or(dx)
  let w0 = self.w - 2 * dx
  let h0 = self.h - 2 * dyy
  let cw = if w0 < 0 { 0 } else { w0 }
  let ch = if h0 < 0 { 0 } else { h0 }
  {
    x: self.x + (self.w - cw) / 2,
    y: self.y + (self.h - ch) / 2,
    w: cw,
    h: ch,
  }
}

///|
/// Symmetrically expands all four sides by `dx` pixels (`dy` defaults to
/// `dx`) — handy for enlarging hit targets around small switches/checkboxes.
/// Width and height are clamped to stay non-negative.
pub fn Rect::inflated(self : Rect, dx : Int32, dy? : Int32) -> Rect {
  let dyy = dy.unwrap_or(dx)
  let w0 = self.w + 2 * dx
  let h0 = self.h + 2 * dyy
  let cw = if w0 < 0 { 0 } else { w0 }
  let ch = if h0 < 0 { 0 } else { h0 }
  {
    x: self.x + (self.w - cw) / 2,
    y: self.y + (self.h - ch) / 2,
    w: cw,
    h: ch,
  }
}

///|
/// Overlap rectangle of two rectangles, or `None` when they do not overlap
/// with positive area (touching edges only also gives `None`).
pub fn Rect::intersect(self : Rect, other : Rect) -> Rect? {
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
  if w <= 0 || h <= 0 {
    None
  } else {
    Some({ x: nx, y: ny, w, h, })
  }
}

///|
/// Smallest rectangle containing both non-empty rectangles. An empty input
/// (`is_empty()`) is ignored and returns the other rectangle.
pub fn Rect::union(self : Rect, other : Rect) -> Rect {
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
/// Center point `(cx, cy)` as fractional `Double` coordinates (so odd pixel
/// widths/heights give exact `.5` centers).
pub fn Rect::center(self : Rect) -> (Double, Double) {
  (
    self.x.to_double() + self.w.to_double() * 0.5,
    self.y.to_double() + self.h.to_double() * 0.5,
  )
}

///|
/// A width/height pair in pixels.
pub(all) struct Size {
  /// Width in pixels.
  w : Int
  /// Height in pixels.
  h : Int
}

///|
/// Builds a `Size` of `w` x `h` pixels.
pub fn Size::new(w : Int, h : Int) -> Size {
  { w, h }
}

///|
/// Modifier / button bits for input and events (`BK_SHIFT` ... `BK_FROM_TOUCH`).
pub const MOD_SHIFT : Int = 1

///|
/// Ctrl key modifier bit (`BK_CTRL`, value `2`).
pub const MOD_CTRL : Int = 2

///|
/// Alt key modifier bit (`BK_ALT`, value `4`).
pub const MOD_ALT : Int = 4

///|
/// Left mouse button held bit (`BK_BUTTON1`, value `8`).
pub const MOD_BUTTON1 : Int = 8

///|
/// Middle mouse button held bit (`BK_BUTTON2`, value `16`).
pub const MOD_BUTTON2 : Int = 16

///|
/// Right mouse button held bit (`BK_BUTTON3`, value `32`).
pub const MOD_BUTTON3 : Int = 32

///|
/// Set by the kit on pointer / scroll / gesture events it made from touch
/// screen contacts (`BK_FROM_TOUCH`); hosts never send it.
pub const MOD_FROM_TOUCH : Int = 64

///|
/// Mouse cursor shape requested through the host (`BK_CURSOR_*`).
pub(all) enum Cursor {
  /// Default arrow pointer (`BK_CURSOR_*` value `0`).
  Arrow
  /// Horizontal (left/right) resize arrow (`1`).
  HResize
  /// Vertical (up/down) resize arrow (`2`).
  VResize
  /// Text insertion I-beam (`3`).
  IBeam
  /// Crosshair precision cursor (`4`).
  Crosshair
  /// Hand cursor (`5`).
  Hand
  /// Four-way move cursor (`6`).
  Move
  /// Hidden cursor (`7`).
  Hidden
  /// NE-SW diagonal resize cursor (`8`).
  ResizeNESW
  /// NW-SE diagonal resize cursor (`9`).
  ResizeNWSE
  /// Not-allowed cursor (`10`).
  NotAllowed
  /// Busy / wait cursor (`11`).
  Wait
  /// Background progress cursor (`12`).
  Progress
}

///|
/// Returns the C `BK_CURSOR_*` integer of this cursor shape (`0` arrow .. `12` progress).
pub fn Cursor::to_int(self : Cursor) -> Int {
  match self {
    Arrow => 0
    HResize => 1
    VResize => 2
    IBeam => 3
    Crosshair => 4
    Hand => 5
    Move => 6
    Hidden => 7
    ResizeNESW => 8
    ResizeNWSE => 9
    NotAllowed => 10
    Wait => 11
    Progress => 12
  }
}

///|
/// Decodes a `BK_CURSOR_*` integer (`1..12`); `0` and unknown values give `Arrow`.
pub fn Cursor::from_int(v : Int) -> Cursor {
  match v {
    1 => HResize
    2 => VResize
    3 => IBeam
    4 => Crosshair
    5 => Hand
    6 => Move
    7 => Hidden
    8 => ResizeNESW
    9 => ResizeNWSE
    10 => NotAllowed
    11 => Wait
    12 => Progress
    _ => Arrow
  }
}


///|
/// A position in window pixels.
pub(all) struct Pos {
  /// X coordinate in window pixels.
  x : Int
  /// Y coordinate in window pixels.
  y : Int
}

///|
/// Builds a `Pos` at window pixel coordinates `(x, y)`.
pub fn Pos::new(x : Int, y : Int) -> Pos {
  { x, y }
}

///|
/// How an image or video frame is fitted into its box (`BK_FIT_*`).
pub(all) enum Fit {
  /// Stretch to fill the box, ignoring aspect ratio (`BK_FIT_FILL`, `0`).
  Fill
  /// Fit inside the box preserving aspect ratio (`BK_FIT_CONTAIN`, `1`).
  Contain
  /// Fill the box preserving aspect ratio, cropping overflow (`BK_FIT_COVER`, `2`).
  Cover
  /// Draw at intrinsic size without scaling (`BK_FIT_NONE`, `3`).
  None
  /// Smaller of `None` (intrinsic size) and `Contain` (`BK_FIT_SCALE_DOWN`, `4`).
  ScaleDown
}

///|
/// Returns the C `BK_FIT_*` integer (`0` fill .. `4` scale-down).
pub fn Fit::to_int(self : Fit) -> Int {
  match self {
    Fill => 0
    Contain => 1
    Cover => 2
    None => 3
    ScaleDown => 4
  }
}

///|
/// Decodes a `BK_FIT_*` integer (`1` contain, `2` cover, `3` none, `4` scale-down; otherwise `Fill`).
pub fn Fit::from_int(v : Int) -> Fit {
  match v {
    1 => Contain
    2 => Cover
    3 => None
    4 => ScaleDown
    _ => Fill
  }
}
