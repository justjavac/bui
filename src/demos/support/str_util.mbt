// Code-point lexicographic string comparison. MoonBit core's `String` `<`
// compares by length first (shortlex), so sorting names/paths alphabetically
// must go through these helpers.

///|
/// Compares `a` and `b` lexicographically by Unicode code point, returning
/// exactly `-1`, `0` or `1` (negative when `a < b`, `0` when equal, positive when
/// `a > b`).
///
/// Return convention: the result is always the exact integer `-1`, `0` or `1` —
/// it is not a character-code subtraction such as `x - y` (for example
/// `str_cmp("a", "z")` returns `-1`, not `97 - 122 = -25`, and
/// `str_cmp("z", "a")` returns `1`).
///
/// Order and implementation:
///
/// - Both strings are decoded with `String::to_array()` into `Array[Char]` (one
///   `Char` per Unicode scalar value / code point; UTF-16 surrogate pairs count
///   as one `Char`) and compared element by element by code point value
///   (`Char::to_int()`).
/// - At the first index where code points differ, returns `-1` if `a`'s code
///   point is smaller and `1` if larger. If all shared positions match, the string
///   with fewer code points sorts first (`-1` if shorter, `1` if longer), and
///   returns `0` only when the code point sequences are identical (same as
///   `a == b`).
/// - Case-sensitive, non-locale order by code point value: ASCII digits
///   (`U+0030..U+0039`) sort before uppercase ASCII (`U+0041..U+005A`), which sort
///   before lowercase ASCII (`U+0061..U+007A`), which sort before most non-ASCII
///   letters and symbols. Examples: `"Z"` sorts before `"a"`
///   (`str_cmp("Z", "a") == -1`), `"B"` sorts before `"a"`, `"10"` sorts before
///   `"2"`, `"a"` sorts before `"é"` and `"z"` sorts before `"é"`. It is not
///   case-folded alphabetical collation.
///
/// Difference from core `String` `<` / `compare`: MoonBit core `String` comparison
/// is shortlex — it compares UTF-16 code-unit `.length()` first and only compares
/// code units when lengths are equal. So `"b" < "aa"` is `true` with core `<`
/// (length 1 before length 2), whereas `str_cmp("b", "aa") == 1` (since `'b'`
/// U+0062 > `'a'` U+0061). Code-point order also differs from raw UTF-16 code-unit
/// order when comparing supplementary characters (above `U+FFFF`, surrogate
/// lead `0xD800..0xDBFF`) against BMP characters `U+E000..U+FFFF` (for example
/// `str_cmp("\u{E000}", "😀") == -1` because `0xE000 < 0x1F600`). Use `str_cmp` /
/// `str_less` (never core `<` or unsorted `Map`/`Set` iteration) to order visible
/// lists and map keys deterministically. Each call allocates two temporary
/// character arrays.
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
/// Code-point lexicographic strict less-than predicate (`str_cmp(a, b) < 0`).
///
/// Returns `true` if and only if `a` sorts strictly before `b` in Unicode code
/// point order, and `false` both when `a == b` (`str_less(s, s)` is always `false`)
/// and when `a` sorts after `b`. Order details (case sensitivity, uppercase
/// before lowercase, prefix-before-extension) are those of `str_cmp`.
///
/// Use as a `<` predicate for deterministic sorting, insertion sort, dedup or
/// bounds checks on visible string lists and keys. Note `Array::sort_by` expects
/// an `Int`-returning comparator, so pass
/// `fn(a : String, b : String) -> Int { str_cmp(a, b) }` to `sort_by` rather than
/// `str_less`.
///
/// Example (sorting with `str_less` and comparing with `str_cmp`):
/// ```mbt nocheck
/// let input = ["b", "aa", "Z", "a"]
/// let sorted : Array[String] = []
/// for s in input {
///   sorted.push(s)
/// }
/// for i = 1; i < sorted.length(); i = i + 1 {
///   let mut j = i
///   while j > 0 && str_less(sorted[j], sorted[j - 1]) {
///     let prev = sorted[j - 1]
///     sorted[j - 1] = sorted[j]
///     sorted[j] = prev
///     j = j - 1
///   }
/// }
/// // sorted == ["Z", "a", "aa", "b"] (code-point order; core shortlex would
/// // give ["Z", "a", "b", "aa"] because length-1 strings come before "aa").
/// let c1 = str_cmp("a", "z")
/// let c2 = str_cmp("b", "aa")
/// let c3 = str_cmp("same", "same")
/// // c1 == -1, c2 == 1 (unlike core "b" < "aa" which is true), c3 == 0
/// ignore(sorted)
/// ignore((c1, c2, c3))
/// ```
pub fn str_less(a : String, b : String) -> Bool {
  str_cmp(a, b) < 0
}
