// Column/address helpers, exact decimal number parsing and value formatting.

const COLS : Int = 26
const ROWS : Int = 200
const ROW_H : Double = 24.0
const HEAD_W : Double = 46.0
const COL_W : Double = 92.0
const VIEW_ROWS : Int = 44
const VIEW_W : Double = 1900.0
const VIEW_GUESS_W : Double = 680.0
const VIEW_GUESS_H : Double = 700.0
const UNDO : Int = 200

fn is_ascii_digit(c : Char) -> Bool {
  c.to_int() >= 48 && c.to_int() <= 57
}

fn is_ascii_alpha(c : Char) -> Bool {
  let n = c.to_int()
  (n >= 65 && n <= 90) || (n >= 97 && n <= 122)
}

fn is_ascii_alnum(c : Char) -> Bool {
  is_ascii_digit(c) || is_ascii_alpha(c)
}

fn upper_char(c : Char) -> Char {
  let n = c.to_int()
  if n >= 97 && n <= 122 {
    (n - 32).to_byte().to_char()
  } else {
    c
  }
}

fn col_name(c : Int) -> String {
  if c < 0 || c >= COLS {
    return "?"
  }
  (65 + c).to_byte().to_char().to_string()
}

fn addr_of(r : Int, c : Int) -> String {
  col_name(c) + (r + 1).to_string()
}

fn addr(at : (Int, Int)) -> String {
  addr_of(at.0, at.1)
}

/// `(row, col, row_abs, col_abs)` (0-based row/col), like upstream `parse_ref`.
fn parse_ref(w : String) -> (Int, Int, Bool, Bool)? {
  let cs = w.to_array()
  let n = cs.length()
  let mut i = 0
  let col_abs = n > 0 && cs[0] == '$'
  if col_abs {
    i = i + 1
  }
  if i >= n {
    return None
  }
  let letter = cs[i]
  if !is_ascii_alpha(letter) {
    return None
  }
  let c = upper_char(letter).to_int() - 65
  i = i + 1
  let row_abs = i < n && cs[i] == '$'
  if row_abs {
    i = i + 1
  }
  if i >= n {
    return None
  }
  let mut r = 0
  for k = i; k < n; k = k + 1 {
    if !is_ascii_digit(cs[k]) {
      return None
    }
    if r <= ROWS {
      r = r * 10 + (cs[k].to_int() - 48)
    }
  }
  if r >= 1 && r <= ROWS && c < COLS {
    Some((r - 1, c, row_abs, col_abs))
  } else {
    None
  }
}

fn slice_chars(cs : Array[Char], a : Int, b : Int) -> Array[Char] {
  let out : Array[Char] = []
  for i = a; i < b; i = i + 1 {
    out.push(cs[i])
  }
  out
}

fn chars_str(cs : Array[Char], a : Int, b : Int) -> String {
  String::from_array(slice_chars(cs, a, b))
}

fn pow10_double(d : Int) -> Double {
  if d >= 0 {
    let n = d.min(308)
    let mut p = 1.0
    for i = 0; i < n; i = i + 1 {
      p = p * 10.0
    }
    p
  } else {
    1.0 / pow10_double(0 - d)
  }
}

fn pos_inf() -> Double {
  @math.pow(10.0, 400.0)
}

fn pos_nan() -> Double {
  @math.pow(-1.0, 0.5)
}

/// Parses decimal numbers including optional `.`, exponent, matching Rust `f64` FromStr.
fn parse_num_exact(src : String) -> Double? {
  let cs = src.to_array()
  let n = cs.length()
  if n == 0 {
    return None
  }
  let mut i = 0
  let mut neg = false
  if cs[i] == '-' || cs[i] == '+' {
    neg = cs[i] == '-'
    i = i + 1
  }
  let rest = String::from_array(slice_chars(cs, i, n)).to_lower()
  if rest == "inf" || rest == "infinity" {
    return Some(if neg { 0.0 - pos_inf() } else { pos_inf() })
  }
  if rest == "nan" {
    return Some(pos_nan())
  }
  let mut mant = 0.0
  let mut exp10 = 0
  let mut any_digit = false
  while i < n && is_ascii_digit(cs[i]) {
    let d = (cs[i].to_int() - 48).to_double()
    if mant < 1000000000000000.0 {
      mant = mant * 10.0 + d
    } else {
      exp10 = exp10 + 1
    }
    any_digit = true
    i = i + 1
  }
  if i < n && cs[i] == '.' {
    i = i + 1
    while i < n && is_ascii_digit(cs[i]) {
      let d = (cs[i].to_int() - 48).to_double()
      if mant < 1000000000000000.0 {
        mant = mant * 10.0 + d
        exp10 = exp10 - 1
      }
      any_digit = true
      i = i + 1
    }
  }
  if !any_digit {
    return None
  }
  if i < n && (cs[i] == 'e' || cs[i] == 'E') {
    i = i + 1
    let mut eneg = false
    if i < n && (cs[i] == '-' || cs[i] == '+') {
      eneg = cs[i] == '-'
      i = i + 1
    }
    let mut ed = 0
    let mut eany = false
    while i < n && is_ascii_digit(cs[i]) {
      eany = true
      if ed < 100000 {
        ed = ed * 10 + (cs[i].to_int() - 48)
      }
      i = i + 1
    }
    if !eany {
      return None
    }
    exp10 = exp10 + (if eneg { 0 - ed } else { ed })
  }
  if i != n {
    return None
  }
  let mut val = mant
  if exp10 >= 0 {
    if exp10 > 308 {
      return Some(if neg { 0.0 - pos_inf() } else { pos_inf() })
    }
    val = val * pow10_double(exp10)
  } else {
    let e = 0 - exp10
    if e <= 22 {
      val = val / pow10_double(e)
    } else if e > 360 {
      val = 0.0
    } else {
      val = val * @math.pow(10.0, exp10.to_double())
    }
  }
  Some(if neg { 0.0 - val } else { val })
}

/// A typed number: `1,200`, `$45.50`, `12%`.
fn literal_num(t : String) -> Double? {
  let mut s = t.trim().to_owned()
  let mut pct = false
  if s.strip_suffix("%") is Some(sv) {
    s = sv.to_owned()
    pct = true
  }
  if s.strip_prefix("$") is Some(sv2) {
    s = sv2.to_owned()
  }
  let chars : Array[Char] = []
  for c in s {
    if c != ',' {
      chars.push(c)
    }
  }
  if chars.length() == 0 {
    return None
  }
  let clean = String::from_array(chars)
  match parse_num_exact(clean) {
    Some(n) => Some(if pct { n / 100.0 } else { n })
    None => None
  }
}

/// Decimal digits of a non-negative integer-valued Double.
fn double_digits_int(n : Double) -> String {
  if n <= 0.0 {
    return "0"
  }
  let mut v = @math.floor(n)
  let mut out = ""
  let mut guard_n = 0
  while v >= 1.0 && guard_n < 30 {
    guard_n = guard_n + 1
    let q = @math.floor(v / 10.0)
    let d = (v - q * 10.0).to_int().clamp(min=0, max=9)
    out = (48 + d).to_byte().to_char().to_string() + out
    v = q
  }
  if out == "" {
    "0"
  } else {
    out
  }
}

/// Fixed-point decimal formatting with `decimals` places (handles large values).
fn fixed_str(v : Double, decimals : Int) -> String {
  if v.is_nan() {
    return "NaN"
  }
  if !v.is_finite() {
    return if v < 0.0 { "-inf" } else { "inf" }
  }
  let d = decimals.clamp(min=0, max=20)
  let p = pow10_double(d)
  let av = v.abs()
  let mut scaled = av * p
  if !scaled.is_finite() || scaled > 9000000000000000.0 {
    let ip_s = double_digits_int(av)
    if d == 0 {
      return (if v < 0.0 { "-" } else { "" }) + ip_s
    }
    return (if v < 0.0 { "-" } else { "" }) + ip_s
  }
  scaled = @math.floor(scaled + 0.5)
  let ip = @math.floor(scaled / p)
  let fp = scaled - ip * p
  let ip_s = double_digits_int(ip)
  let fp_s = if d == 0 {
    ""
  } else {
    "." + @demos.pad_left(double_digits_int(fp), d, ch='0')
  }
  (if v < 0.0 { "-" } else { "" }) + ip_s + fp_s
}

fn trim_zeros_right(s : String) -> String {
  let cs = s.to_array()
  let mut end = cs.length()
  while end > 0 && cs[end - 1] == '0' {
    end = end - 1
  }
  if end > 0 && cs[end - 1] == '.' {
    end = end - 1
  }
  chars_str(cs, 0, end)
}

/// A number as General shows it: an integer as is, else up to ten decimals trimmed.
fn general(n : Double) -> String {
  if !n.is_finite() {
    return "#NUM!"
  }
  let is_int = n - @math.floor(n) == 0.0
  if is_int && n.abs() < 1000000000000000.0 {
    if n == 0.0 {
      return "0"
    }
    let body = double_digits_int(n.abs())
    return (if n < 0.0 { "-" } else { "" }) + body
  }
  trim_zeros_right(fixed_str(n, 10))
}

/// `1234567.891` with `d` decimals and thousands separators.
fn grouped(n : Double, d : Int) -> String {
  let s = fixed_str(n.abs(), d)
  let (int_part, frac_part) = match s.split_once(".") {
    Some((a, b)) => (a.to_owned(), b.to_owned())
    None => (s, "")
  }
  let ic = int_part.to_array()
  let out : Array[Char] = []
  if n < 0.0 {
    out.push('-')
  }
  for k = 0; k < ic.length(); k = k + 1 {
    if k > 0 && (ic.length() - k) % 3 == 0 {
      out.push(',')
    }
    out.push(ic[k])
  }
  if frac_part.length() > 0 {
    out.push('.')
    for c in frac_part {
      out.push(c)
    }
  }
  String::from_array(out)
}

/// Half and half midpoint of two `0xRRGGBB` colours.
fn blend(a : Int, b : Int) -> Int {
  let ch = fn(shift : Int) -> Int {
    (((a >> shift) & 255) + ((b >> shift) & 255)) / 2
  }
  (ch(16) << 16) | (ch(8) << 8) | ch(0)
}

fn resize_col_width(w0 : Double, dx : Double) -> Double {
  (w0 + dx).clamp(min=28.0, max=600.0)
}
