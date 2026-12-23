// Small dependency-free number parsing / formatting helpers shared by demos
// (formats upstream wrote with Rust's `format!`).

///|
/// Parses a decimal number (`-12.5`, `3`, `.5`); returns `None` when invalid.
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
/// Round half away from zero to an `Int`.
pub fn round_int(v : Double) -> Int {
  if v >= 0.0 {
    (v + 0.5).to_int()
  } else {
    (v - 0.5).to_int()
  }
}

///|
/// Fixed-point decimal formatting with `decimals` places (e.g. `fmt_fixed(1.25, 2) == "1.25"`,
/// `fmt_fixed(70.0, 0) == "70"`).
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
/// Left-pads `s` with `ch` to `width` characters.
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
/// `{:0width}` zero-padded integer (e.g. `fmt_int_pad(4, 2) == "04"`).
pub fn fmt_int_pad(n : Int, width : Int) -> String {
  if n < 0 {
    let mag = 0L - n.to_int64()
    return "-" + pad_left(mag.to_string(), width - 1, ch='0')
  }
  pad_left(n.to_string(), width, ch='0')
}

///|
/// Thousands-separated decimal integer (e.g. `73797` -> `"73,797"`).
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
