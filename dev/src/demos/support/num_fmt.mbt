// Small dependency-free number parsing / formatting helpers shared by demos
// (formats upstream wrote with Rust's `format!`).

///|
/// Parses a plain decimal number into `Some(Double)`, or `None` when malformed.
///
/// Leading and trailing `' '`, `'\t'`, `'\r'` and `'\n'` are trimmed (default
/// `String::trim` set). Accepted grammar is an optional single `'+'` or `'-'`
/// sign, optional ASCII digits `0-9` before an optional `'.'`, and optional ASCII
/// digits after `'.'`, with at least one digit total (`any_digit`) and nothing
/// left over afterwards. Integers (`"3"`, `"-12"`), fractions (`"-12.5"`, `".5"`,
/// `"-.25"`, `"5."`) and a leading `+` (`"+.25"`) are accepted.
///
/// Rejected (`None`): empty/whitespace-only strings, sign-only strings, bare
/// `"."`, scientific notation (`"1e3"`), hex (`"0x10"`), thousands separators
/// (`"1,234"`), underscores, internal spaces (`"1 2"`) and special words
/// (`"NaN"`, `"inf"`, `"Infinity"`). Digits are accumulated directly in `Double`
/// arithmetic, so ordinary binary floating-point rounding applies and extremely
/// long digit strings can overflow `Double` to infinity and still return `Some`.
///
/// Example:
/// ```mbt nocheck
/// let a = parse_double("  -12.5  ")
/// let b = parse_double(".5")
/// let c = parse_double("+.25")
/// let sci = parse_double("1e3")
/// let dot = parse_double(".")
/// let r1 = round_int(2.5)
/// let r2 = round_int(-2.5)
/// // a == Some(-12.5), b == Some(0.5), c == Some(0.25)
/// // sci == None, dot == None, r1 == 3, r2 == -3
/// ignore((a, b, c))
/// ignore((sci, dot))
/// ignore((r1, r2))
/// ```
pub fn parse_double(s : String) -> Double? {
  let t = s.trim().to_owned()
  if t.length() == 0 {
    return None
  }
  let chars = t.to_array()
  let mut i = 0
  let mut neg = false
  if chars[i] == '-' || chars[i] == '+' {
    neg = chars[i] == '-'
    i = i + 1
  }
  let mut whole : Double = 0.0
  let mut any_digit = false
  while i < chars.length() {
    let c = chars[i].to_int()
    if c >= 48 && c <= 57 {
      whole = whole * 10.0 + (c - 48).to_double()
      any_digit = true
      i = i + 1
    } else {
      break
    }
  }
  let mut frac : Double = 0.0
  let mut scale = 0.1
  if i < chars.length() && chars[i] == '.' {
    i = i + 1
    while i < chars.length() {
      let c = chars[i].to_int()
      if c >= 48 && c <= 57 {
        frac = frac + (c - 48).to_double() * scale
        scale = scale * 0.1
        any_digit = true
        i = i + 1
      } else {
        break
      }
    }
  }
  if !any_digit || i != chars.length() {
    return None
  }
  Some(if neg { 0.0 - (whole + frac) } else { whole + frac })
}

///|
/// Rounds `v` to the nearest `Int`, with exact `.5` ties rounded away from zero.
///
/// For `v >= 0.0` computes `(v + 0.5).to_int()` and for `v < 0.0` computes
/// `(v - 0.5).to_int()`. Because `Double::to_int()` truncates towards zero and
/// saturates, this rounds half away from zero for finite values within the `Int`
/// range (`round_int(2.5) == 3`, `round_int(-2.5) == -3`, `round_int(2.4) == 2`,
/// `round_int(-2.4) == -2`, `round_int(0.5) == 1`, `round_int(-0.5) == -1`), while
/// out-of-range values saturate to `2147483647` or `-2147483648` and `NaN` returns
/// `0` (inherited from `Double::to_int()`).
pub fn round_int(v : Double) -> Int {
  if v >= 0.0 {
    (v + 0.5).to_int()
  } else {
    (v - 0.5).to_int()
  }
}

///|
/// Formats `v` as a fixed-point decimal string with `decimals` places after `.`
/// (`fmt_fixed(1.25, 2)` is `"1.25"`, `fmt_fixed(70.0, 0)` is `"70"`).
///
/// `decimals` is clamped to `0..6` before formatting: negative values behave as
/// `0` (no rounding to tens/hundreds) and values above `6` behave as `6`. `v` is
/// multiplied by `10^d` (`d` the clamped decimals) and rounded half away from zero
/// via `Double::to_int()` on `scaled +/- 0.5`. When `d == 0` the result is the
/// rounded integer string with no decimal point; when `d > 0` the fractional part
/// is zero-padded on the left to exactly `d` digits (for example `fmt_fixed(12.5, 3)`
/// returns `"12.500"`). There are no thousands separators and no prefix or suffix;
/// the decimal point is always `'.'`.
///
/// Negative sign and special values:
///
/// - `'-'` is emitted only when the rounded integer is negative, so tiny negative
///   values that round to zero format without a minus sign (`fmt_fixed(-0.004, 2)`
///   returns `"0.00"`). Rounding itself happens on `v * scale` before decimal
///   splitting, so it is subject to prior `Double` multiplication rounding.
/// - The scaled value is converted with saturating `Int32` `Double::to_int()`:
///   when `|v * 10^d|` exceeds the `Int` range (roughly `2.147e9`), the integer
///   saturates at `2147483647` / `-2147483648` and the formatted digits no longer
///   represent `v`. `NaN` converts to `0` and formats as `"0"` (for `d = 0`) or
///   `"0."` plus `d` zeros (for example `"0.00"`); infinities saturate like large
///   finite values. The function never emits `"NaN"` or `"inf"` text and never
///   raises errors.
///
/// Example:
/// ```mbt nocheck
/// let a = fmt_fixed(1.125, 2)
/// let b = fmt_fixed(-0.004, 2)
/// let c = pad_left(a, 8, ch='0')
/// let d = fmt_int_pad(-42, 5)
/// let e = commas(-2147483648)
/// let f = fmt_int_pad(7, 3)
/// // a == "1.13", b == "0.00", c == "00001.13"
/// // d == "-0042", e == "-2,147,483,648", f == "007"
/// ignore(a)
/// ignore(b)
/// ignore(c)
/// ignore(d)
/// ignore(e)
/// ignore(f)
/// ```
pub fn fmt_fixed(v : Double, decimals : Int) -> String {
  let d = decimals.clamp(min=0, max=6)
  let mut scale = 1
  for i = 0; i < d; i = i + 1 {
    ignore(i)
    scale = scale * 10
  }
  let scaled_f = v * scale.to_double()
  let scaled = if scaled_f >= 0.0 {
    (scaled_f + 0.5).to_int()
  } else {
    (scaled_f - 0.5).to_int()
  }
  if d == 0 {
    return scaled.to_string()
  }
  let neg = scaled < 0
  let scaled64 = scaled.to_int64()
  let mag64 = if neg { 0L - scaled64 } else { scaled64 }
  let sc64 = scale.to_int64()
  let ip = mag64 / sc64
  let fp = (mag64 % sc64).to_int()
  let frac_s = pad_left(fp.to_string(), d, ch='0')
  (if neg { "-" } else { "" }) + ip.to_string() + "." + frac_s
}

///|
/// Left-pads `s` with `ch` until it is `width` characters long (default `ch` is `' '`).
///
/// Length and padding counts use Unicode code points (`s.to_array().length()`),
/// not UTF-8 bytes or UTF-16 code units, so `"é"` has length `1`. The optional
/// labelled argument `ch` defaults to `' '` (`pad_left("7", 3)` is `"  7"`); pass
/// `ch='0'` explicitly for zero padding (`pad_left("7", 3, ch='0')` is `"007"`).
/// When `s` already has `n >= width` code points (including negative `width`), `s`
/// is returned unchanged — this function never truncates. Returns a new string
/// when padding is needed.
pub fn pad_left(s : String, width : Int, ch? : Char) -> String {
  let c = ch.unwrap_or(' ')
  let n = s.to_array().length()
  if n >= width {
    return s
  }
  let pad = StringBuilder()
  for i = 0; i < width - n; i = i + 1 {
    pad.write_char(c)
  }
  pad.to_string() + s
}

///|
/// Formats integer `n` zero-padded to total field `width` (like Rust `{:0width$}`).
///
/// For `n >= 0` returns `pad_left(n.to_string(), width, ch='0')`:
/// `fmt_int_pad(4, 2)` is `"04"`, `fmt_int_pad(0, 3)` is `"000"` and
/// `fmt_int_pad(123, 2)` is `"123"` (never truncated).
///
/// For `n < 0` the minus sign is placed before the padding and counts towards
/// `width`: the magnitude is computed in `Int64` (`0L - n.to_int64()`, safe for
/// `Int` minimum `-2147483648`) and left-padded with `'0'` to `width - 1` digits,
/// then prefixed with `"-"`. Examples: `fmt_int_pad(-42, 5)` returns `"-0042"`,
/// `fmt_int_pad(-2147483648, 12)` returns `"-02147483648"` and
/// `fmt_int_pad(-123, 2)` returns `"-123"` (width smaller than digits never
/// truncates).
pub fn fmt_int_pad(n : Int, width : Int) -> String {
  if n < 0 {
    let mag = 0L - n.to_int64()
    return "-" + pad_left(mag.to_string(), width - 1, ch='0')
  }
  pad_left(n.to_string(), width, ch='0')
}

///|
/// Formats integer `n` in base-10 with `','` thousands separators every 3 digits
/// (`73797` becomes `"73,797"`).
///
/// Only the integer `n` is formatted (no decimals, no currency symbol, no extra
/// padding). Negative numbers get a single leading `'-'` before the grouped
/// digits (`commas(-1234567)` returns `"-1,234,567"`). Magnitude is computed in
/// `Int64`, so `Int` minimum is formatted correctly:
/// `commas(-2147483648)` returns `"-2,147,483,648"`. Numbers with fewer than 4
/// digits or `0` have no commas (`commas(999)` is `"999"`, `commas(0)` is `"0"`).
pub fn commas(n : Int) -> String {
  let n64 = n.to_int64()
  let neg = n64 < 0L
  let mag = if neg { 0L - n64 } else { n64 }
  let s = mag.to_string()
  let chars = s.to_array()
  let mut out = ""
  for i = 0; i < chars.length(); i = i + 1 {
    if i > 0 && (chars.length() - i) % 3 == 0 {
      out = out + ","
    }
    out = out + chars[i].to_string()
  }
  (if neg { "-" } else { "" }) + out
}
