// Deterministic string, size and UTC civil-date formatting (port of upstream
// `size_text` / `date_text` / `Entry::ext` / `Entry::kind`).

const BASE_EPOCH : Int = 1795683520

fn floor_div(a : Int, b : Int) -> Int {
  let q = a / b
  let r = a % b
  if r != 0 && ((r < 0) != (b < 0)) {
    q - 1
  } else {
    q
  }
}

fn lower_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

fn upper_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_uppercase())
  }
  sb.to_string()
}

fn utf8_len(s : String) -> Int {
  let mut n = 0
  for c in s {
    let u = c.to_int()
    if u < 0x80 {
      n += 1
    } else if u < 0x800 {
      n += 2
    } else if u < 0x10000 {
      n += 3
    } else {
      n += 4
    }
  }
  n
}

fn pad_int(n : Int, width : Int) -> String {
  let s = n.to_string()
  if s.length() >= width {
    return s
  }
  let sb = StringBuilder()
  for i = 0; i < width - s.length(); i = i + 1 {
    sb.write_char('0')
  }
  sb.write_string(s)
  sb.to_string()
}

fn chars_sub(cs : Array[Char], start : Int, end : Int) -> String {
  let sb = StringBuilder()
  let a = start.clamp(min=0, max=cs.length())
  let b = end.clamp(min=a, max=cs.length())
  for i = a; i < b; i = i + 1 {
    sb.write_char(cs[i])
  }
  sb.to_string()
}

fn size_text(b : Int) -> String {
  let units = ["B", "KB", "MB", "GB", "TB"]
  let mut v = b.to_double()
  let mut u = 0
  while v >= 1024.0 && u < units.length() - 1 {
    v = v / 1024.0
    u += 1
  }
  if u == 0 {
    b.to_string() + " B"
  } else {
    @demos.fmt_fixed(v, 1) + " " + units[u]
  }
}

/// `YYYY-MM-DD HH:MM` (UTC) from epoch seconds (civil date from day count).
fn date_text(s : Int) -> String {
  let days = floor_div(s, 86400)
  let rem = s - days * 86400
  let z = days + 719468
  let era = floor_div(z, 146097)
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let d = doy - (153 * mp + 2) / 5 + 1
  let m = if mp < 10 { mp + 3 } else { mp - 9 }
  let y = yoe + era * 400 + (if m <= 2 { 1 } else { 0 })
  pad_int(y, 4) + "-" + pad_int(m, 2) + "-" + pad_int(d, 2) + " " +
    pad_int(rem / 3600, 2) + ":" + pad_int(rem / 60 % 60, 2)
}
