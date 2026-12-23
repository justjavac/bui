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
