// Colour helpers matching upstream demos' `rgb(0xRRGGBB)` and
// `rgba(0xRRGGBBAA)` plus hex string conversion for colour swatches.

///|
/// Converts a `0xRRGGBB` integer into an opaque `@kit.Rgba` with straight alpha.
///
/// Red, green and blue are the bytes in bits `16..23`, `8..15` and `0..7` (masked
/// with `& 0xff`, so bits above bit 23 are ignored), each divided by `255.0` into
/// `0.0..1.0`. Alpha `a` is always `1.0`. Channels are straight (unpremultiplied)
/// sRGB values for kit canvas/painter APIs.
///
/// Use `style_rgb` instead when an `@style.Color` for `Style` builders is needed,
/// and `rgba` for a `0xRRGGBBAA` `UInt` with an explicit alpha byte.
///
/// Example (palette builders, alpha helpers and mixing):
/// ```mbt nocheck
/// let base = rgb(0x336699)
/// let packed = rgba(0x33669980U)
/// let half_red = mix_rgba(rgb(0x000000), rgb(0xff0000), 0.5)
/// let soft = with_alpha(half_red, 0.5)
/// let faded = fade(soft, 0.25)
/// let clear = transparent()
/// let s_rgb = style_rgb(0x336699)
/// let s_rgba = style_rgba(0x33669980U)
/// // base: r = 0.2, g = 0.4, b = 0.6, a = 1.0
/// // packed: r = 0.2, g = 0.4, b = 0.6, a = 128.0 / 255.0
/// // half_red: r = 0.5, g = 0.0, b = 0.0, a = 1.0 (input alphas ignored by mix_rgba)
/// // soft.a = 0.5, faded.a = 0.125, clear: all four channels 0.0
/// // s_rgb: r/g/b = 51/102/153 (Int), a = 1.0; s_rgba.a = 128.0 / 255.0
/// ignore((base, packed))
/// ignore((half_red, soft, faded, clear))
/// ignore((s_rgb.r, s_rgba.a))
/// ```
pub fn rgb(hex : Int) -> @kit.Rgba {
  {
    r: ((hex >> 16) & 0xff).to_double() / 255.0,
    g: ((hex >> 8) & 0xff).to_double() / 255.0,
    b: (hex & 0xff).to_double() / 255.0,
    a: 1.0,
  }
}

///|
/// Converts a `0xRRGGBBAA` `UInt` into a straight-alpha `@kit.Rgba`.
///
/// Bytes are read from bits `24..31` (red), `16..23` (green), `8..15` (blue) and
/// `0..7` (alpha), each divided by `255.0` into `0.0..1.0`. Alpha is straight
/// (unpremultiplied): RGB channels are not multiplied by `a`. Because `hex` is
/// unsigned `UInt`, bit 31 does not sign-extend.
///
/// For example `rgba(0x33669980U)` has `r = 0.2`, `g = 0.4`, `b = 0.6` and
/// `a = 128.0 / 255.0` (about `0.50196`), and `rgba(0x00000000U)` equals
/// `transparent()`.
pub fn rgba(hex : UInt) -> @kit.Rgba {
  let ch = fn(shift : Int) -> Double {
    ((hex >> shift) & 0xffU).reinterpret_as_int().to_double() / 255.0
  }
  { r: ch(24), g: ch(16), b: ch(8), a: ch(0) }
}

///|
/// Returns fully transparent black `{ r: 0.0, g: 0.0, b: 0.0, a: 0.0 }` (straight
/// alpha `rgba(0, 0, 0, 0)`).
///
/// Unlike `with_alpha(rgb(0xffffff), 0.0)` which keeps white RGB channels, this
/// also zeroes the RGB channels. Useful for `Pen::quad` outlines, cleared canvas
/// pixels or initial blend colours.
pub fn transparent() -> @kit.Rgba {
  { r: 0.0, g: 0.0, b: 0.0, a: 0.0 }
}

///|
/// Returns a copy of `c` with its alpha channel replaced by `alpha`, leaving
/// `r`, `g` and `b` unchanged.
///
/// `alpha` is stored as given: it is neither clamped to `0.0..1.0` nor premultiplied
/// into the RGB channels. Pass values in `0.0..1.0` for standard kit colours (note
/// that this differs from the `@kit.Rgba::with_alpha` method, which clamps).
pub fn with_alpha(c : @kit.Rgba, alpha : Double) -> @kit.Rgba {
  { ..c, a: alpha }
}

///|
/// Returns a copy of `c` with its alpha channel multiplied by `factor`
/// (`c.a * factor`), leaving `r`, `g` and `b` unchanged.
///
/// The resulting alpha is not clamped to `0.0..1.0`: `factor` values above `1.0`
/// can push alpha above `1.0` and negative `factor` values can make it negative,
/// so callers doing opacity fades should pass `factor` in `0.0..1.0`. RGB channels
/// are not premultiplied.
pub fn fade(c : @kit.Rgba, factor : Double) -> @kit.Rgba {
  { ..c, a: c.a * factor }
}

///|
/// Mixes the sRGB channels of `a` towards `b` by fraction `k` and always returns
/// an opaque colour (`a = 1.0`), matching upstream `pen::mix`.
///
/// `r`, `g` and `b` are linearly interpolated with `lerp` (`from + (to - from) * k`).
/// Both input alphas (`a.a` and `b.a`) are ignored, and `k` is not clamped: `k = 0.0`
/// gives `a`'s RGB, `k = 1.0` gives `b`'s RGB, and `k` outside `0.0..1.0` extrapolates
/// (potentially producing RGB channels outside `0.0..1.0`). To mix translucent
/// colours or keep alpha, apply `with_alpha`/`fade` afterwards.
pub fn mix_rgba(a : @kit.Rgba, b : @kit.Rgba, k : Double) -> @kit.Rgba {
  {
    r: lerp(a.r, b.r, k),
    g: lerp(a.g, b.g, k),
    b: lerp(a.b, b.b, k),
    a: 1.0,
  }
}

///|
/// Converts `0xRRGGBB` into an opaque `@style.Color` for `Style` builders.
///
/// Returns `@style.Color` whose `r`, `g` and `b` are `Int` channels in `0..255`
/// (masked from bits `16..23`, `8..15` and `0..7`; higher bits ignored) and whose
/// `a` is `1.0` (`Double`). Compare `rgb`, which returns `@kit.Rgba` with `0.0..1.0`
/// `Double` channels for kit drawing.
pub fn style_rgb(hex : Int) -> @style.Color {
  @style.Color::rgb((hex >> 16) & 0xff, (hex >> 8) & 0xff, hex & 0xff)
}

///|
/// Converts `0xRRGGBBAA` into a straight-alpha `@style.Color` for `Style` builders.
///
/// `r`, `g` and `b` are `Int` channels in `0..255` from bits `24..31`, `16..23` and
/// `8..15`; `a` is a `Double` in `0.0..1.0` equal to the low byte (`bits 0..7`)
/// divided by `255.0`. Alpha is straight (not premultiplied into `r`, `g`, `b`).
/// For example `style_rgba(0x11223380U)` has `r = 17`, `g = 34`, `b = 51` and
/// `a = 128.0 / 255.0`.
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
/// Formats `c` as a lowercase `"#rrggbb"` hex string (matches upstream
/// `color::hex`).
///
/// Always emits `'#'` followed by exactly 6 lowercase hex digits (`0-9`, `a-f`)
/// with leading zeros preserved. Only the low 24 bits of `c` are used; bits
/// `24..31` (such as an alpha byte in `0xRRGGBBAA`) are ignored and never emitted.
/// Examples: `hex_str(0x1a2b3cU)` returns `"#1a2b3c"`, `hex_str(0x0a0b0cU)` returns
/// `"#0a0b0c"` and `hex_str(0xffffffffU)` returns `"#ffffff"`.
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
/// Parses `"#rrggbb"` or `"rrggbb"` into `Some(0xRRGGBB : UInt)` (matches upstream
/// `color::parse_hex`).
///
/// Leading and trailing whitespace (`' '`, `'\t'`, `'\r'`, `'\n'`) is trimmed and
/// one optional leading `'#'` is removed. The remaining text must contain at
/// least 6 characters (`Char` code points, so non-BMP input is counted safely)
/// and its first 6 characters must all be ASCII hex digits (`0-9`, `a-f` or
/// `A-F`). Any characters after the first 6 are ignored, so `"#11223344"`
/// drops the alpha byte and trailing non-hex suffixes are also ignored. Returns
/// `None` when fewer than 6 characters remain (3-digit shorthand like `"#abc"` is
/// not supported) or when any of the first 6 characters is not hex. The result is
/// a `UInt` RGB integer in `0x000000..0xffffff`, not a colour struct.
///
/// Example:
/// ```mbt nocheck
/// let a = parse_hex("#1A2b3C")
/// let b = parse_hex("  1a2b3cff  ")
/// let short = parse_hex("#abc")
/// let bad = parse_hex("#zz0011")
/// let back = match a {
///   Some(v) => hex_str(v)
///   None => ""
/// }
/// // a == Some(0x1a2b3cU), b == Some(0x1a2b3cU) (trailing ff ignored)
/// // short == None, bad == None, back == "#1a2b3c"
/// ignore((a, b))
/// ignore((short, bad))
/// ignore(back)
/// ```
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
