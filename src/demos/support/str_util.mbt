// Code-point lexicographic string comparison. MoonBit core's `String` `<`
// compares by length first (shortlex), so sorting names/paths alphabetically
// must go through these helpers.

///|
/// Lexicographic comparison by Unicode code point: negative when `a < b`,
/// `0` when equal, positive when `a > b`.
pub fn str_cmp(a : String, b : String) -> Int {
  let ca = a.to_array()
  let cb = b.to_array()
  let n = if ca.length() < cb.length() { ca.length() } else { cb.length() }
  for i = 0; i < n; i = i + 1 {
    let x = ca[i].to_int()
    let y = cb[i].to_int()
    if x != y {
      return if x < y { -1 } else { 1 }
    }
  }
  if ca.length() < cb.length() {
    -1
  } else if ca.length() > cb.length() {
    1
  } else {
    0
  }
}

///|
/// Code-point lexicographic less-than (`str_cmp(a, b) < 0`).
pub fn str_less(a : String, b : String) -> Bool {
  str_cmp(a, b) < 0
}
