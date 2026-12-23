// Colour helpers matching upstream demos' `rgb(0xRRGGBB)` and
// `rgba(0xRRGGBBAA)` plus hex string conversion for colour swatches.

///|
/// `0xRRGGBB` as an opaque kit RGBA colour (straight alpha, channels 0..1).
pub fn rgb(hex : Int) -> @kit.Rgba {
  {
    r: ((hex >> 16) & 0xff).to_double() / 255.0,
    g: ((hex >> 8) & 0xff).to_double() / 255.0,
    b: (hex & 0xff).to_double() / 255.0,
    a: 1.0,
  }
}

///|
/// `0xRRGGBBAA` as a kit RGBA colour (straight alpha).
pub fn rgba(hex : UInt) -> @kit.Rgba {
  let ch = fn(shift : Int) -> Double {
    ((hex >> shift) & 0xffU).reinterpret_as_int().to_double() / 255.0
  }
  { r: ch(24), g: ch(16), b: ch(8), a: ch(0) }
}

///|
/// Transparent colour (`rgba(0, 0, 0, 0)`).
pub fn transparent() -> @kit.Rgba {
  { r: 0.0, g: 0.0, b: 0.0, a: 0.0 }
}

///|
/// The same colour with `alpha` as its alpha channel.
pub fn with_alpha(c : @kit.Rgba, alpha : Double) -> @kit.Rgba {
  { ..c, a: alpha }
}

///|
/// The same colour with its alpha multiplied by `factor`.
pub fn fade(c : @kit.Rgba, factor : Double) -> @kit.Rgba {
  { ..c, a: c.a * factor }
}

///|
/// sRGB mix of `a` to `b` by `k`, opaque (matches upstream `pen::mix`).
pub fn mix_rgba(a : @kit.Rgba, b : @kit.Rgba, k : Double) -> @kit.Rgba {
  {
    r: lerp(a.r, b.r, k),
    g: lerp(a.g, b.g, k),
    b: lerp(a.b, b.b, k),
    a: 1.0,
  }
}

///|
/// `0xRRGGBB` as an opaque `@style.Color` for `Style` builders.
pub fn style_rgb(hex : Int) -> @style.Color {
  @style.Color::rgb((hex >> 16) & 0xff, (hex >> 8) & 0xff, hex & 0xff)
}

///|
/// `0xRRGGBBAA` as an `@style.Color` (straight alpha) for `Style` builders.
pub fn style_rgba(hex : UInt) -> @style.Color {
  let ch = fn(shift : Int) -> Int { ((hex >> shift) & 0xffU).reinterpret_as_int() }
  @style.Color::rgba(
    ch(24),
    ch(16),
    ch(8),
    (hex & 0xffU).reinterpret_as_int().to_double() / 255.0,
  )
}

///|
fn hex_digit(n : Int) -> String {
  let chars : Array[Char] = [
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f',
  ]
  chars[n.clamp(min=0, max=15)].to_string()
}

///|
/// `0xRRGGBB` as `"#rrggbb"` (matches upstream `color::hex`).
pub fn hex_str(c : UInt) -> String {
  let mut s = "#"
  let shifts = [20, 16, 12, 8, 4, 0]
  for sh in shifts {
    s = s + hex_digit(((c >> sh) & 0xfU).reinterpret_as_int())
  }
  s
}

///|
fn hex_val(ch : Int) -> Int {
  if ch >= 48 && ch <= 57 {
    ch - 48
  } else if ch >= 97 && ch <= 102 {
    ch - 97 + 10
  } else if ch >= 65 && ch <= 70 {
    ch - 65 + 10
  } else {
    -1
  }
}

///|
/// Parses `"#rrggbb"` or `"rrggbb"` (ignoring trailing alpha digits) into
/// `0xRRGGBB` (matches upstream `color::parse_hex`).
pub fn parse_hex(s : String) -> UInt? {
  let t = s.trim().to_owned()
  let body = if t.has_prefix("#") {
    t[1:].to_owned()
  } else {
    t
  }
  let chars = body.to_array()
  if chars.length() < 6 {
    return None
  }
  let mut v : UInt = 0U
  for i = 0; i < 6; i = i + 1 {
    let d = hex_val(chars[i].to_int())
    if d < 0 {
      return None
    }
    v = (v << 4) | d.reinterpret_as_uint()
  }
  Some(v)
}
