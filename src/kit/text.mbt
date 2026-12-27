// Text measurement, fonts and prepared text runs
// (C: BUI_text_*, BK_text_width, BK_text_shadow is in theme.mbt).

///|
/// Glyph style bits (`BUI_FONT_*`).
pub const FONT_BOLD : Int = 1

///|
/// Italic glyph style bit (`BUI_FONT_ITALIC`, value `2`).
pub const FONT_ITALIC : Int = 2

///|
/// Underlined text style bit (`BUI_FONT_UNDERLINE`, value `4`).
pub const FONT_UNDERLINE : Int = 4

///|
/// Draw Han characters with Japanese faces (a paragraph's language).
pub const FONT_HAN_JA : Int = 16

///|
/// Draw Han characters with Korean faces.
pub const FONT_HAN_KO : Int = 32

///|
/// Vertical metrics of a face, in em (`BUI_text_vmetrics`).
pub(all) struct TextMetrics {
  /// Ascent above the baseline in em (positive).
  ascent : Double
  /// Descent below the baseline in em (positive, per `BUI_text_vmetrics`).
  descent : Double
  /// Line gap in em added between lines for spacing.
  gap : Double
}

///|
/// Byte length of `s` encoded as UTF-8 (what the C text functions take as
/// their `len` argument).
pub fn utf8_byte_len(s : String) -> Int {
  let mut n = 0
  for c in s {
    let code = c.to_int()
    if code < 0x80 {
      n = n + 1
    } else if code < 0x800 {
      n = n + 2
    } else if code < 0x10000 {
      n = n + 3
    } else {
      n = n + 4
    }
  }
  n
}

///|
/// C: `int BUI_text_native(void)`
///
/// Whether the build has a native text engine (`1` on Windows/desktop).
pub fn text_native() -> Bool {
  @bui.text_native() != 0
}

///|
/// C: `int BUI_text_measure(const char * family, int flags, float size, const char * utf8, int len, float * r_width)`
///
/// Width in pixels of `text` at `size` (em size in pixels) in `family`
/// (`None` = the UI font). Returns `0.0` when the engine cannot measure.
pub fn text_measure(text : String, family? : String, size? : Double, flags? : Int) -> Double {
  let fam = match family {
    Some(f) => f
    None => ""
  }
  let sz = size.unwrap_or(11.0)
  let fl = flags.unwrap_or(0)
  let w : FixedArray[Float] = [0.0]
  let ok = @bui.text_measure(fam, fl, Float::from_double(sz), text, utf8_byte_len(text), w)
  if ok != 0 {
    w[0].to_double()
  } else {
    0.0
  }
}

fn text_char_prefix(chars : Array[Char], k : Int32) -> String {
  let sb = StringBuilder()
  for i in 0..<k {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
/// Ellipsizes `text` so its rendered width (measured with `text_measure` in
/// the same `family`/`size`/`flags`) fits within `max_width` pixels.
///
/// Returns `text` unchanged when it already fits. Otherwise binary-searches
/// the longest `Char` prefix (never splitting UTF-8 codepoints or CJK
/// characters) that fits followed by `ellipsis` (default `"..."`). Returns
/// `""` when `max_width <= 0` or even `ellipsis` itself is wider than
/// `max_width`.
///
/// ```mbt nocheck
/// let short = @kit.text_ellipsize("Download manager", 60.0, size=13.0)
/// ```
pub fn text_ellipsize(
  text : String,
  max_width : Double,
  family? : String,
  size? : Double,
  flags? : Int32,
  ellipsis? : String,
) -> String {
  if max_width <= 0.0 || text.is_empty() {
    return ""
  }
  let fam = family.unwrap_or("")
  let sz = size.unwrap_or(11.0)
  let fl = flags.unwrap_or(0)
  let dots = ellipsis.unwrap_or("...")
  let measure = fn(s : String) -> Double {
    text_measure(s, family=fam, size=sz, flags=fl)
  }
  if measure(text) <= max_width {
    return text
  }
  if measure(dots) > max_width {
    return ""
  }
  let chars = text.to_array()
  let n = chars.length()
  let mut lo = 0
  let mut hi = n + 1
  while lo + 1 < hi {
    let mid = (lo + hi) / 2
    let cand = text_char_prefix(chars, mid) + dots
    if measure(cand) <= max_width {
      lo = mid
    } else {
      hi = mid
    }
  }
  text_char_prefix(chars, lo) + dots
}

///|
/// C: `float BK_text_width(const char * s, int len)`
///
/// Width in pixels of `text` in the UI font at the current UI size
/// (`set_font_size`).
pub fn text_width(text : String) -> Double {
  @bui.text_width(text, utf8_byte_len(text)).to_double()
}

///|
/// C: `int BUI_text_vmetrics(const char * family, int flags, float * r_ascent, float * r_descent, float * r_gap)`
///
/// Ascent, descent (both positive) and line gap of `family` in em, or `None`
/// when no face is found.
pub fn text_vmetrics(family? : String, flags? : Int) -> TextMetrics? {
  let fam = match family {
    Some(f) => f
    None => ""
  }
  let fl = flags.unwrap_or(0)
  let a : FixedArray[Float] = [0.0]
  let d : FixedArray[Float] = [0.0]
  let g : FixedArray[Float] = [0.0]
  if @bui.text_vmetrics(fam, fl, a, d, g) != 0 {
    Some({ ascent: a[0].to_double(), descent: d[0].to_double(), gap: g[0].to_double() })
  } else {
    None
  }
}

///|
/// C: `int BUI_text_add_font(const char * family, int flags, const void * data, int len)`
///
/// Registers a TrueType/OpenType font (copied) under `family` with style
/// `flags`. Returns `false` for bad font data.
pub fn text_add_font(family : String, flags : Int, data : Bytes) -> Bool {
  @bui.text_add_font(family, flags, data, data.length()) != 0
}

///|
/// C: `void BUI_text_rescan_fonts(void)`
///
/// Looks again for fallback font files that were missing.
pub fn text_rescan_fonts() -> Unit {
  @bui.text_rescan_fonts()
}

///|
/// C: `unsigned BUI_text_generation(void)`
///
/// A number that changes whenever the font set changes (prepared runs stay
/// valid while it is unchanged).
pub fn text_generation() -> Int {
  @bui.text_generation()
}

///|
/// C: `int BUI_text_font_dir(int i, char * r_dir, int cap)`
///
/// Font folder `i` the text engine searches, or `None` past the last.
pub fn text_font_dir(i : Int) -> String? {
  if i < 0 {
    return None
  }
  @bui.text_font_dir(i)
}

///|
/// C: `const void * BUI_text_default_font(int * r_len)`
///
/// The embedded default UI face (Inter) as font bytes, or `None` when the
/// build left it out.
pub fn text_default_font() -> Bytes? {
  @bui.text_default_font()
}

///|
/// A prepared text run (`BuiTextRun`): glyphs laid out once so drawing may
/// run on any thread. Valid while `text_generation()` is unchanged; never
/// freed by the caller.
pub struct TextRun {
  priv inner : @bui.TextRun
}

///|
/// The underlying `@bui` handle (escape hatch).
pub fn TextRun::raw(self : TextRun) -> @bui.TextRun {
  self.inner
}

///|
/// C: `const BuiTextRun * BUI_text_prepare(const char * family, int flags, float size, const char * utf8, int len, float * r_width)`
///
/// Lays out `text` at `size` in `family` (`None` = UI font): returns the run
/// and its width, or `None` when there is nothing to draw.
pub fn text_prepare(
  text : String,
  family? : String,
  size? : Double,
  flags? : Int
) -> (TextRun, Double)? {
  let fam = match family {
    Some(f) => f
    None => ""
  }
  let sz = size.unwrap_or(11.0)
  let fl = flags.unwrap_or(0)
  let w : FixedArray[Float] = [0.0]
  match @bui.text_prepare(fam, fl, Float::from_double(sz), text, utf8_byte_len(text), w) {
    Some(inner) => Some(({ inner }, w[0].to_double()))
    None => None
  }
}

///|
/// C: `const uint8_t * BUI_text_run_mask(const BuiTextRun * run, int * r_w, int * r_h, int * r_ox, int * r_ascent)`
///
/// A prepared run's 8-bit coverage mask with `(w, h, origin_x, ascent)`
/// (row-major, `w` x `h` bytes).
pub fn text_run_mask(run : TextRun) -> (Bytes, Int, Int, Int, Int)? {
  match @bui.text_run_mask(run.inner) {
    Some((mask, dims)) => Some((mask, dims[0], dims[1], dims[2], dims[3]))
    None => None
  }
}

///|
/// Blocks until the kit's background font-index thread has finished.
///
/// The kit starts that thread on the first text call (measuring, drawing
/// text, rendering a widget with a label). A short-lived program (example,
/// headless renderer, test binary) should call this before it exits: a
/// process that exits while the thread is still building the index can crash
/// in the C runtime's exit handlers. Long-running applications never need it.
pub fn text_sync() -> Unit {
  @bui.text_sync()
}
