// Formula engine: lexer, recursive-descent parser, memoized evaluator with cycle
// detection, Excel-like errors and relative-reference shifting for copy/fill.

#derive(Eq)
priv enum Val {
  ValEmpty
  ValNum(Double)
  ValText(String)
  ValBool(Bool)
  ValErr(String)
}

fn val_num(v : Val) -> Result[Double, String] {
  match v {
    ValNum(n) => Ok(n)
    ValEmpty => Ok(0.0)
    ValBool(b) => Ok(if b { 1.0 } else { 0.0 })
    ValText(t) =>
      match literal_num(t) {
        Some(n) => Ok(n)
        None => Err("#VALUE!")
      }
    ValErr(e) => Err(e)
  }
}

fn val_truthy(v : Val) -> Result[Bool, String] {
  match v {
    ValBool(b) => Ok(b)
    ValText(t) => Ok(t.length() > 0)
    _ =>
      match val_num(v) {
        Ok(n) => Ok(n != 0.0)
        Err(e) => Err(e)
      }
  }
}

fn val_text(v : Val) -> String {
  match v {
    ValEmpty => ""
    ValNum(n) => general(n)
    ValText(t) => t
    ValBool(b) => if b { "TRUE" } else { "FALSE" }
    ValErr(e) => e
  }
}

priv enum Tok {
  TokNum(Double)
  TokStr(String)
  TokWord(String)
  TokOp(String)
  TokOpen
  TokClose
  TokComma
  TokColon
  TokBang
}

fn lex_formula(s : String) -> Array[Tok]? {
  let cs = s.to_array()
  let n = cs.length()
  let out : Array[Tok] = []
  let mut i = 0
  while i < n {
    let ch = cs[i]
    if ch == ' ' || ch == '\t' {
      i = i + 1
    } else if ch == '(' {
      out.push(TokOpen)
      i = i + 1
    } else if ch == ')' {
      out.push(TokClose)
      i = i + 1
    } else if ch == ',' || ch == ';' {
      out.push(TokComma)
      i = i + 1
    } else if ch == ':' {
      out.push(TokColon)
      i = i + 1
    } else if ch == '!' {
      out.push(TokBang)
      i = i + 1
    } else if ch == '"' {
      let mut j = i + 1
      while j < n && cs[j] != '"' {
        j = j + 1
      }
      if j >= n {
        return None
      }
      out.push(TokStr(chars_str(cs, i + 1, j)))
      i = j + 1
    } else if is_ascii_digit(ch) || ch == '.' {
      let mut j = i
      while j < n && (is_ascii_digit(cs[j]) || cs[j] == '.') {
        j = j + 1
      }
      match parse_num_exact(chars_str(cs, i, j)) {
        Some(nv) => out.push(TokNum(nv))
        None => return None
      }
      i = j
    } else if ch == '<' || ch == '>' {
      let next = if i + 1 < n { cs[i + 1] } else { '\u0000' }
      if ch == '<' && next == '=' {
        out.push(TokOp("<="))
        i = i + 2
      } else if ch == '>' && next == '=' {
        out.push(TokOp(">="))
        i = i + 2
      } else if ch == '<' && next == '>' {
        out.push(TokOp("<>"))
        i = i + 2
      } else if ch == '<' {
        out.push(TokOp("<"))
        i = i + 1
      } else {
        out.push(TokOp(">"))
        i = i + 1
      }
    } else if ch == '+' || ch == '-' || ch == '*' || ch == '/' || ch == '^' ||
      ch == '&' || ch == '=' || ch == '%' {
      out.push(TokOp(ch.to_string()))
      i = i + 1
    } else if is_ascii_alpha(ch) || ch == '$' || ch == '_' {
      let mut j = i
      while j < n &&
        (is_ascii_alnum(cs[j]) || cs[j] == '$' || cs[j] == '_' || cs[j] == '.') {
        j = j + 1
      }
      out.push(TokWord(chars_str(cs, i, j)))
      i = j
    } else {
      return None
    }
  }
  Some(out)
}

priv enum Ex {
  ExNum(Double)
  ExStr(String)
  ExBool(Bool)
  ExRef(String?, (Int, Int))
  ExRange(String?, (Int, Int), (Int, Int))
  ExNeg(Ex)
  ExPct(Ex)
  ExBin(String, Ex, Ex)
  ExCall(String, Array[Ex])
  ExBad(String)
}

priv struct Parser {
  t : Array[Tok]
  mut i : Int
}

fn Parser::peek(self : Parser) -> Tok? {
  if self.i >= 0 && self.i < self.t.length() {
    Some(self.t[self.i])
  } else {
    None
  }
}

fn Parser::next_tok(self : Parser) -> Tok? {
  let r = self.peek()
  self.i = self.i + 1
  r
}

fn Parser::take_op(self : Parser, ops : Array[String]) -> String? {
  match self.peek() {
    Some(TokOp(o)) =>
      if ops.contains(o) {
        self.i = self.i + 1
        Some(o)
      } else {
        None
      }
    _ => None
  }
}

fn Parser::level(self : Parser, ops : Array[String], next_fn : (Parser) -> Ex) -> Ex {
  let mut a = next_fn(self)
  while true {
    match self.take_op(ops) {
      Some(o) => {
        let b = next_fn(self)
        a = ExBin(o, a, b)
      }
      None => break
    }
  }
  a
}

fn Parser::compare(self : Parser) -> Ex {
  self.level(["=", "<>", "<", ">", "<=", ">="], fn(p) { p.concat() })
}

fn Parser::concat(self : Parser) -> Ex {
  self.level(["&"], fn(p) { p.add() })
}

fn Parser::add(self : Parser) -> Ex {
  self.level(["+", "-"], fn(p) { p.mul() })
}

fn Parser::mul(self : Parser) -> Ex {
  self.level(["*", "/"], fn(p) { p.pow() })
}

fn Parser::pow(self : Parser) -> Ex {
  self.level(["^"], fn(p) { p.unary() })
}

fn Parser::unary(self : Parser) -> Ex {
  if self.take_op(["-"]) is Some(_) {
    return ExNeg(self.unary())
  }
  if self.take_op(["+"]) is Some(_) {
    return self.unary()
  }
  let mut e = self.primary()
  while self.take_op(["%"]) is Some(_) {
    e = ExPct(e)
  }
  e
}

fn Parser::reference(self : Parser, sheet : String?, w : String) -> Ex {
  let (r, c) = match parse_ref(w) {
    Some(t) => (t.0, t.1)
    None => return ExBad("#REF!")
  }
  match self.peek() {
    Some(TokColon) => {
      self.i = self.i + 1
      let w2 = match self.next_tok() {
        Some(TokWord(w2)) => w2
        _ => return ExBad("#REF!")
      }
      let (r2, c2) = match parse_ref(w2) {
        Some(t) => (t.0, t.1)
        None => return ExBad("#REF!")
      }
      ExRange(sheet, (r.min(r2), c.min(c2)), (r.max(r2), c.max(c2)))
    }
    _ => ExRef(sheet, (r, c))
  }
}

fn Parser::primary(self : Parser) -> Ex {
  match self.next_tok() {
    Some(TokNum(n)) => ExNum(n)
    Some(TokStr(s)) => ExStr(s)
    Some(TokOpen) => {
      let e = self.compare()
      match self.next_tok() {
        Some(TokClose) => e
        _ => ExBad("#ERROR!")
      }
    }
    Some(TokWord(w)) => {
      match self.peek() {
        Some(TokBang) => {
          self.i = self.i + 1
          let cell = match self.next_tok() {
            Some(TokWord(cw)) => cw
            _ => return ExBad("#REF!")
          }
          return self.reference(Some(w), cell)
        }
        _ => ()
      }
      match self.peek() {
        Some(TokOpen) => {
          self.i = self.i + 1
          let args : Array[Ex] = []
          match self.peek() {
            Some(TokClose) => {
              self.i = self.i + 1
              return ExCall(w.to_upper(), args)
            }
            _ => ()
          }
          while true {
            args.push(self.compare())
            match self.next_tok() {
              Some(TokComma) => ()
              Some(TokClose) => break
              _ => return ExBad("#ERROR!")
            }
          }
          return ExCall(w.to_upper(), args)
        }
        _ => ()
      }
      let up = w.to_upper()
      if up == "TRUE" {
        ExBool(true)
      } else if up == "FALSE" {
        ExBool(false)
      } else if parse_ref(w) is Some(_) {
        self.reference(None, w)
      } else {
        ExBad("#NAME?")
      }
    }
    _ => ExBad("#ERROR!")
  }
}

fn parse_formula(src : String) -> Ex {
  match lex_formula(src) {
    None => ExBad("#ERROR!")
    Some(t) => {
      let p : Parser = { t, i: 0 }
      let e = p.compare()
      if p.i < p.t.length() {
        ExBad("#ERROR!")
      } else {
        e
      }
    }
  }
}

priv struct Calc {
  book : Book
  data : Array[Val]
  done : Array[Bool]
  busy : Array[Bool]
}

fn dense_idx(s : Int, r : Int, c : Int) -> Int {
  s * (ROWS * COLS) + cell_key(r, c)
}

fn calc_sheet_index(book : Book, here : Int, name : String?) -> Int {
  match name {
    None => if here >= 0 && here < book.sheets.length() { here } else { -1 }
    Some(n) => book_sheet_index(book, n)
  }
}

fn Calc::cell(self : Calc, s : Int, r : Int, c : Int) -> Val {
  if s < 0 || s >= self.book.sheets.length() || !in_grid(r, c) {
    return ValErr("#REF!")
  }
  let idx = dense_idx(s, r, c)
  if self.done[idx] {
    return self.data[idx]
  }
  if self.busy[idx] {
    return ValErr("#CYCLE!")
  }
  self.busy[idx] = true
  let raw = sheet_raw(self.book.sheets[s], r, c)
  let v = if raw.strip_prefix("=") is Some(sv) {
    let e = parse_formula(sv.to_owned())
    match self.eval(s, e) {
      ValEmpty => ValNum(0.0)
      other => other
    }
  } else if raw.trim().length() == 0 {
    ValEmpty
  } else {
    match literal_num(raw) {
      Some(n) => ValNum(n)
      None => {
        let low = raw.to_lower()
        if low == "true" || low == "false" {
          ValBool(low == "true")
        } else {
          ValText(raw)
        }
      }
    }
  }
  self.busy[idx] = false
  self.data[idx] = v
  self.done[idx] = true
  v
}

fn Calc::flat(self : Calc, s : Int, e : Ex, out : Array[Val]) -> Unit {
  match e {
    ExRange(name, a, b) => {
      let t = calc_sheet_index(self.book, s, name)
      if t < 0 {
        out.push(ValErr("#REF!"))
      } else {
        for r = a.0; r <= b.0; r = r + 1 {
          for c = a.1; c <= b.1; c = c + 1 {
            out.push(self.cell(t, r, c))
          }
        }
      }
    }
    _ => out.push(self.eval(s, e))
  }
}

fn Calc::eval(self : Calc, s : Int, e : Ex) -> Val {
  match e {
    ExNum(n) => ValNum(n)
    ExStr(t) => ValText(t)
    ExBool(b) => ValBool(b)
    ExBad(err) => ValErr(err)
    ExRef(name, at) => {
      let t = calc_sheet_index(self.book, s, name)
      if t < 0 { ValErr("#REF!") } else { self.cell(t, at.0, at.1) }
    }
    ExRange(name, a, _) => {
      let t = calc_sheet_index(self.book, s, name)
      if t < 0 { ValErr("#REF!") } else { self.cell(t, a.0, a.1) }
    }
    ExNeg(a) =>
      match val_num(self.eval(s, a)) {
        Ok(n) => ValNum(0.0 - n)
        Err(e) => ValErr(e)
      }
    ExPct(a) =>
      match val_num(self.eval(s, a)) {
        Ok(n) => ValNum(n / 100.0)
        Err(e) => ValErr(e)
      }
    ExBin(op, a, b) => {
      let va = self.eval(s, a)
      let vb = self.eval(s, b)
      binary_op(op, va, vb)
    }
    ExCall(name, args) => self.call(s, name, args)
  }
}

fn Calc::num_arg(self : Calc, s : Int, args : Array[Ex], i : Int) -> Result[Double, String] {
  if i >= 0 && i < args.length() {
    val_num(self.eval(s, args[i]))
  } else {
    Ok(0.0)
  }
}

fn Calc::call(self : Calc, s : Int, name : String, args : Array[Ex]) -> Val {
  match name {
    "SUM" | "AVERAGE" | "MIN" | "MAX" | "COUNT" => {
      let vals : Array[Val] = []
      for a in args {
        self.flat(s, a, vals)
      }
      let nums : Array[Double] = []
      for v in vals {
        match v {
          ValNum(n) => nums.push(n)
          ValBool(b) => nums.push(if b { 1.0 } else { 0.0 })
          ValErr(e) => return ValErr(e)
          ValEmpty | ValText(_) => ()
        }
      }
      match name {
        "SUM" => {
          let mut sum = 0.0
          for n in nums {
            sum = sum + n
          }
          ValNum(sum)
        }
        "COUNT" => ValNum(nums.length().to_double())
        "AVERAGE" =>
          if nums.length() == 0 {
            ValErr("#DIV/0!")
          } else {
            let mut sum = 0.0
            for n in nums {
              sum = sum + n
            }
            ValNum(sum / nums.length().to_double())
          }
        "MIN" => {
          if nums.length() == 0 {
            ValNum(0.0)
          } else {
            let mut m = nums[0]
            for i = 1; i < nums.length(); i = i + 1 {
              if nums[i] < m {
                m = nums[i]
              }
            }
            ValNum(m)
          }
        }
        _ => {
          // MAX
          if nums.length() == 0 {
            ValNum(0.0)
          } else {
            let mut m = nums[0]
            for i = 1; i < nums.length(); i = i + 1 {
              if nums[i] > m {
                m = nums[i]
              }
            }
            ValNum(m)
          }
        }
      }
    }
    "AND" | "OR" => {
      let vals : Array[Val] = []
      for a in args {
        self.flat(s, a, vals)
      }
      let mut acc = name == "AND"
      let mut err = ""
      for v in vals {
        match val_truthy(v) {
          Ok(b) => if name == "AND" { acc = acc && b } else { acc = acc || b }
          Err(e) => err = e
        }
      }
      if err != "" { ValErr(err) } else { ValBool(acc) }
    }
    "IF" =>
      if args.length() == 0 {
        ValErr("#VALUE!")
      } else {
        match val_truthy(self.eval(s, args[0])) {
          Ok(true) => if args.length() > 1 { self.eval(s, args[1]) } else { ValBool(true) }
          Ok(false) => if args.length() > 2 { self.eval(s, args[2]) } else { ValBool(false) }
          Err(e) => ValErr(e)
        }
      }
    "ROUND" => {
      let x = match self.num_arg(s, args, 0) {
        Ok(v) => v
        Err(e) => return ValErr(e)
      }
      let d = match self.num_arg(s, args, 1) {
        Ok(v) => v
        Err(e) => return ValErr(e)
      }
      let di = if d.is_nan() {
        0
      } else if d > 300.0 {
        300
      } else if d < -300.0 {
        -300
      } else {
        d.to_int()
      }
      let k = pow10_double(di)
      ValNum(round_half_away(x * k) / k)
    }
    "ABS" =>
      match self.num_arg(s, args, 0) {
        Ok(x) => ValNum(x.abs())
        Err(e) => ValErr(e)
      }
    "SQRT" =>
      match self.num_arg(s, args, 0) {
        Ok(x) => if x < 0.0 { ValErr("#NUM!") } else { ValNum(x.sqrt()) }
        Err(e) => ValErr(e)
      }
    "PI" => ValNum(@math.PI)
    _ => ValErr("#NAME?")
  }
}

fn round_half_away(v : Double) -> Double {
  if v >= 0.0 {
    @math.floor(v + 0.5)
  } else {
    0.0 - @math.floor(0.0 - v + 0.5)
  }
}

fn binary_op(op : String, a : Val, b : Val) -> Val {
  match a {
    ValErr(e) => return ValErr(e)
    _ => ()
  }
  match b {
    ValErr(e) => return ValErr(e)
    _ => ()
  }
  if op == "&" {
    return ValText(val_text(a) + val_text(b))
  }
  if op == "=" || op == "<>" || op == "<" || op == ">" || op == "<=" || op == ">=" {
    let ord : Int? = match (val_num(a), val_num(b)) {
      (Ok(x), Ok(y)) => {
        if (a is ValText(_)) || (b is ValText(_)) {
          Some(@demos.str_cmp(val_text(a).to_lower(), val_text(b).to_lower()))
        } else if x.is_nan() || y.is_nan() {
          None
        } else if x < y {
          Some(-1)
        } else if x > y {
          Some(1)
        } else {
          Some(0)
        }
      }
      _ => Some(@demos.str_cmp(val_text(a).to_lower(), val_text(b).to_lower()))
    }
    match ord {
      None => return ValErr("#VALUE!")
      Some(o) =>
        return ValBool(match op {
          "=" => o == 0
          "<>" => o != 0
          "<" => o < 0
          ">" => o > 0
          "<=" => o <= 0
          _ => o >= 0
        })
    }
  }
  let (x, y) = match (val_num(a), val_num(b)) {
    (Ok(x), Ok(y)) => (x, y)
    (Err(e), _) => return ValErr(e)
    (_, Err(e)) => return ValErr(e)
  }
  match op {
    "+" => ValNum(x + y)
    "-" => ValNum(x - y)
    "*" => ValNum(x * y)
    "/" => if y == 0.0 { ValErr("#DIV/0!") } else { ValNum(x / y) }
    _ => ValNum(@math.pow(x, y))
  }
}

/// Dense memo table: index `s * ROWS * COLS + r * COLS + c`.
fn compute_book(book : Book) -> Array[Val] {
  let total = book.sheets.length() * ROWS * COLS
  let data : Array[Val] = Array::make(total, ValEmpty)
  let done : Array[Bool] = Array::make(total, false)
  let busy : Array[Bool] = Array::make(total, false)
  let calc : Calc = { book, data, done, busy }
  for s = 0; s < book.sheets.length(); s = s + 1 {
    let cells = book.sheets[s].cells
    for slot in cells {
      let r = slot.key / COLS
      let c = slot.key % COLS
      let _ = calc.cell(s, r, c)
    }
  }
  calc.data
}

fn computed_at(computed : Array[Val], s : Int, r : Int, c : Int) -> Val {
  if !in_grid(r, c) || s < 0 {
    return ValEmpty
  }
  let idx = s * (ROWS * COLS) + cell_key(r, c)
  if idx >= computed.length() {
    ValEmpty
  } else {
    computed[idx]
  }
}

fn push_str_chars(out : Array[Char], s : String) -> Unit {
  for c in s {
    out.push(c)
  }
}

/// A formula moved by (`dr`, `dc`): relative refs follow, `$` ones stay.
fn shift_formula_refs(raw : String, dr : Int, dc : Int) -> String {
  let body = match raw.strip_prefix("=") {
    Some(sv) => sv.to_owned()
    None => return raw
  }
  let cs = body.to_array()
  let n = cs.length()
  let out : Array[Char] = []
  out.push('=')
  let mut i = 0
  while i < n {
    if cs[i] == '"' {
      let mut j = i + 1
      while j < n && cs[j] != '"' {
        j = j + 1
      }
      let end = if j < n { j + 1 } else { n }
      for k = i; k < end; k = k + 1 {
        out.push(cs[k])
      }
      i = end
    } else {
      let starts = (is_ascii_alpha(cs[i]) || cs[i] == '$') &&
        (i == 0 || !is_ascii_alnum(cs[i - 1]))
      if !starts {
        out.push(cs[i])
        i = i + 1
      } else {
        let mut j = i
        while j < n && (is_ascii_alnum(cs[j]) || cs[j] == '$') {
          j = j + 1
        }
        let word = chars_str(cs, i, j)
        let call = j < n && (cs[j] == '(' || cs[j] == '!')
        match parse_ref(word) {
          Some((r, c, ra, ca)) if !call => {
            let nr = if ra { r } else { r + dr }
            let nc = if ca { c } else { c + dc }
            if nr < 0 || nc < 0 || nr >= ROWS || nc >= COLS {
              push_str_chars(out, "#REF!")
            } else {
              if ca {
                out.push('$')
              }
              push_str_chars(out, col_name(nc))
              if ra {
                out.push('$')
              }
              push_str_chars(out, (nr + 1).to_string())
            }
          }
          _ => push_str_chars(out, word)
        }
        i = j
      }
    }
  }
  String::from_array(out)
}
