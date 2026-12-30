// Dates, clock formatting, time zones and math expression parsing (port of
// upstream bui_calendar.rs L30-97). Fixed epoch-minute base replaces SystemTime.

const HOUR_H : Double = 44.0
const SNAP : Int = 15
const DAY_MIN : Int = 1440
const GUTTER : Double = 52.0
const TGRID_H : Double = 1056.0
const UNDO_LIMIT : Int = 200
const WALL_MIN : Int = 29691900
const DAYHEAD_H : Double = 46.0
const ALDAY_H : Double = 28.0
const HEADER_H : Double = 26.0
const FOOTER_H : Double = 26.0
const TOOLBAR_W : Double = 200.0
const SIDEBAR_W : Double = 290.0
const SPLIT_GAP : Double = 2.0

fn rem_euclid(a : Int, b : Int) -> Int {
  let r = a % b
  if r < 0 {
    r + b
  } else {
    r
  }
}

fn div_euclid(a : Int, b : Int) -> Int {
  (a - rem_euclid(a, b)) / b
}

fn days_from_civil(y0 : Int, m : Int, d : Int) -> Int {
  let y = if m <= 2 { y0 - 1 } else { y0 }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = (m + 9) % 12
  let doy = (153 * mp + 2) / 5 + d - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

fn civil(z0 : Int) -> (Int, Int, Int) {
  let z = z0 + 719468
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let d = doy - (153 * mp + 2) / 5 + 1
  let m = if mp < 10 { mp + 3 } else { mp - 9 }
  ((if m <= 2 { y + 1 } else { y }), m, d)
}

/// 0 Monday ... 6 Sunday.
fn weekday(z : Int) -> Int {
  rem_euclid(z + 3, 7)
}

fn month_name(m : Int) -> String {
  match m {
    1 => "January"
    2 => "February"
    3 => "March"
    4 => "April"
    5 => "May"
    6 => "June"
    7 => "July"
    8 => "August"
    9 => "September"
    10 => "October"
    11 => "November"
    12 => "December"
    _ => "January"
  }
}

fn month_short(m : Int) -> String {
  month_name(m)[:3].to_owned()
}

fn day_name(w : Int) -> String {
  match rem_euclid(w, 7) {
    0 => "Mon"
    1 => "Tue"
    2 => "Wed"
    3 => "Thu"
    4 => "Fri"
    5 => "Sat"
    _ => "Sun"
  }
}

fn month_start(z : Int) -> Int {
  let (y, m, _) = civil(z)
  days_from_civil(y, m, 1)
}

fn add_months(z : Int, n : Int) -> Int {
  let (y, m, d) = civil(z)
  let k = y * 12 + (m - 1) + n
  let ny = div_euclid(k, 12)
  let nm = rem_euclid(k, 12) + 1
  let last = days_in_month(ny, nm)
  days_from_civil(ny, nm, d.min(last))
}

fn days_in_month(y : Int, m : Int) -> Int {
  let a = days_from_civil(y, m, 1)
  let nm = if m == 12 { 1 } else { m + 1 }
  let ny = if m == 12 { y + 1 } else { y }
  days_from_civil(ny, nm, 1) - a
}

fn clock(min : Int) -> String {
  let m = rem_euclid(min, DAY_MIN)
  @demos.fmt_int_pad(m / 60, 2) + ":" + @demos.fmt_int_pad(m % 60, 2)
}

fn date_label(z : Int) -> String {
  let (_, m, d) = civil(z)
  day_name(weekday(z)) + " " + month_short(m) + " " + d.to_string()
}

const ZONE_COUNT : Int = 7

fn zone_name(z : Int) -> String {
  match z {
    0 => "UTC"
    1 => "Los Angeles (UTC−8)"
    2 => "New York (UTC−5)"
    3 => "London (UTC+0)"
    4 => "Berlin (UTC+1)"
    5 => "Delhi (UTC+5:30)"
    6 => "Tokyo (UTC+9)"
    _ => "UTC"
  }
}

fn zone_short(z : Int) -> String {
  match z {
    0 => "UTC"
    1 => "Los"
    2 => "New"
    3 => "London"
    4 => "Berlin"
    5 => "Delhi"
    6 => "Tokyo"
    _ => "UTC"
  }
}

fn zone_off(z : Int) -> Int {
  match z {
    0 => 0
    1 => -480
    2 => -300
    3 => 0
    4 => 60
    5 => 330
    6 => 540
    _ => 0
  }
}

fn lower_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

// ---- Math expression evaluator (+, -, *, /, parens, unary sign, pi, decimals) ----

fn is_digit_char(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

fn skip_expr_ws(cs : Array[Char], p : Ref[Int]) -> Unit {
  while p.val < cs.length() && cs[p.val].is_whitespace() {
    p.val = p.val + 1
  }
}

fn expr_factor(cs : Array[Char], p : Ref[Int]) -> Double? {
  skip_expr_ws(cs, p)
  if p.val >= cs.length() {
    return None
  }
  let c = cs[p.val]
  if c == '+' {
    p.val = p.val + 1
    return expr_factor(cs, p)
  }
  if c == '-' {
    p.val = p.val + 1
    match expr_factor(cs, p) {
      Some(v) => return Some(0.0 - v)
      None => return None
    }
  }
  if c == '(' {
    p.val = p.val + 1
    match expr_sum(cs, p) {
      Some(v) => {
        skip_expr_ws(cs, p)
        if p.val < cs.length() && cs[p.val] == ')' {
          p.val = p.val + 1
          return Some(v)
        }
        None
      }
      None => None
    }
  } else if c == 'p' || c == 'P' {
    if p.val + 1 < cs.length() {
      let c2 = cs[p.val + 1]
      if c2 == 'i' || c2 == 'I' {
        p.val = p.val + 2
        return Some(@math.PI)
      }
    }
    None
  } else if is_digit_char(c) || c == '.' {
    let start = p.val
    let mut seen_dot = false
    while p.val < cs.length() &&
      (is_digit_char(cs[p.val]) || (cs[p.val] == '.' && !seen_dot)) {
      if cs[p.val] == '.' {
        seen_dot = true
      }
      p.val = p.val + 1
    }
    let sb = StringBuilder()
    for i = start; i < p.val; i = i + 1 {
      sb.write_char(cs[i])
    }
    @demos.parse_double(sb.to_string())
  } else {
    None
  }
}

fn expr_term(cs : Array[Char], p : Ref[Int]) -> Double? {
  let mut left = match expr_factor(cs, p) {
    Some(v) => v
    None => return None
  }
  while true {
    skip_expr_ws(cs, p)
    if p.val >= cs.length() {
      break
    }
    let op = cs[p.val]
    if op != '*' && op != '/' {
      break
    }
    p.val = p.val + 1
    let r = match expr_factor(cs, p) {
      Some(v) => v
      None => return None
    }
    if op == '*' {
      left = left * r
    } else {
      if r == 0.0 {
        return None
      }
      left = left / r
    }
  }
  Some(left)
}

fn expr_sum(cs : Array[Char], p : Ref[Int]) -> Double? {
  let mut left = match expr_term(cs, p) {
    Some(v) => v
    None => return None
  }
  while true {
    skip_expr_ws(cs, p)
    if p.val >= cs.length() {
      break
    }
    let op = cs[p.val]
    if op != '+' && op != '-' {
      break
    }
    p.val = p.val + 1
    let r = match expr_term(cs, p) {
      Some(v) => v
      None => return None
    }
    if op == '+' {
      left = left + r
    } else {
      left = left - r
    }
  }
  Some(left)
}

fn eval_expr(s : String) -> Double? {
  let cs = s.to_array()
  let p : Ref[Int] = { val: 0 }
  let r = match expr_sum(cs, p) {
    Some(v) => v
    None => return None
  }
  skip_expr_ws(cs, p)
  if p.val != cs.length() || r != r || r.abs() > 1000000000.0 {
    None
  } else {
    Some(r)
  }
}
