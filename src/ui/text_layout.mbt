// Text layout: whitespace processing, UAX#14 line breaking
// (`moonbit-community/unicode-segmentation`), greedy wrapping, ellipsis
// truncation and line metrics. Used by the rendering runtime and testable on
// its own through `layout_text` / `measure_line_width`.

///|
/// One laid-out line: display text (with trailing whitespace preserved in
/// `Pre` mode and trimmed in other modes) and its measured advance width in
/// pixels.
///
/// Produced by `layout_text` (and its height-clamp step). For wrapped lines
/// leading whitespace at break positions is also dropped by wrapping; for
/// `Pre`/`PreWrap` interior lines leading whitespace is preserved (`PreWrap`
/// paragraph starts trim leading spaces when wrapping runs, and `PreWrap` and
/// all non-`Pre` lines have trailing whitespace trimmed).
pub(all) struct TextLine {
  /// Display text of the line: trailing whitespace characters are preserved
  /// for `white-space: Pre` (`@style.Pre`) and removed for all other modes.
  text : String
  /// Advance width of `text` in CSS pixels, equal to `measure_line_width(text, cs)`
  /// for the layout's `cs` (includes `letter_spacing` between code points).
  width : Double
}

///|
/// Result of laying out a string with a computed style via `layout_text`.
///
/// `layout_text` memoizes layout results in a process-global cache, but each
/// call returns a fresh copy of the `lines` `Array`: mutating the returned
/// `result.lines` array (for example `clear()`, `push()` or reordering) never
/// corrupts the cache or affects later `layout_text` calls.
pub(all) struct LaidOutText {
  /// Laid-out lines in visual order (a per-call array copy owned by the
  /// caller). Always contains at least one `TextLine` (empty input yields one
  /// line with `text == ""` and `width == 0.0`).
  lines : Array[TextLine]
  /// Maximum line advance width in pixels (`lines[i].width` maximum, `0.0` if
  /// all lines are empty).
  width : Double
  /// Total height in pixels: `lines.length().to_double() * cs.font_size * cs.line_height`.
  /// When `max_height` is smaller than a single line height, height clamping still
  /// keeps one line so `height` can exceed `max_height`.
  height : Double
  /// Whether `Ellipsis` truncation happened: `true` only when (a) non-wrapped
  /// `Ellipsis` lines whose untrimmed advance width exceeded `max_width` were
  /// shortened with `…` (via `fit_ellipsis`), or (b) `max_height` forced dropping
  /// tail lines AND `text_overflow` is `Ellipsis` (so the last kept line gets
  /// `…`). It stays `false` when height clamping drops lines under non-`Ellipsis`
  /// `text_overflow`, and is not set merely because a wrapped or single
  /// unbreakable grapheme overflows `max_width`.
  ellipsized : Bool
}

///|
#derive(Eq, Hash)
priv struct TextWKey {
  s : String
  fam : String
  size : Int64
  flags : Int
}

let g_text_width_cache : Map[TextWKey, Double] = Map([])

///|
/// Clears both process-global text caches: the raw advance-width cache and the
/// laid-out text cache used by `layout_text`.
///
/// Measurement and layout results are pure functions of their keys and the
/// loaded kit font metrics, so clearing only affects performance, never
/// computed widths or pixels — call explicitly after loading/unloading runtime
/// fonts or between isolated tests. Also called automatically by
/// `reset_runtime()`. Main/UI thread only.
pub fn clear_text_metrics_cache() -> Unit {
  g_text_width_cache.clear()
  g_laid_text_cache.clear()
}

///|
/// Single-style measurement without `letter_spacing`; cached by
/// `(family, size, flags, text)`.
fn measure_raw(s : String, cs : @style.ComputedStyle) -> Double {
  if s.length() == 0 {
    return 0.0
  }
  let flags = font_flags(cs)
  let key : TextWKey = { s, fam: cs.font_family, size: cs.font_size.reinterpret_as_int64(), flags }
  match g_text_width_cache.get(key) {
    Some(w) => w
    None => {
      let w = @kit.text_measure(
        s,
        family=cs.font_family,
        size=cs.font_size,
        flags~,
      )
      // Bound global cache size: measurement is a pure function of the key,
      // so evicting entries never changes computed widths or pixels.
      if g_text_width_cache.length() >= 16384 {
        g_text_width_cache.clear()
      }
      g_text_width_cache[key] = w
      w
    }
  }
}

///|
/// Advance width of `s` in pixels (`Double`) with the font metrics of `cs`,
/// including `letter_spacing` between adjacent Unicode code points.
///
/// Units, flags and exact formula:
/// - Base width comes from kit `@kit.text_measure(s, family=cs.font_family,
///   size=cs.font_size, flags=font_flags(cs))`, so `cs.font_size` is in pixels.
///   `font_flags` sets `FONT_BOLD` when `cs.font_weight >= 600.0`, `FONT_ITALIC`
///   when `cs.italic`, and `FONT_UNDERLINE` when `cs.underline` (font weights
///   below `600` all share the non-bold kit flag bits here).
/// - When `letter_spacing != 0` and `s` is non-empty, adds `cs.letter_spacing *
///   (n - 1)` pixels where `n` is the number of `Char` code points from
///   iterating `s` (grapheme-cluster combining marks / ZWJ parts each count
///   separately; single code point adds `0`).
/// - Empty `s` returns `0.0` with no `letter_spacing` addition.
///
/// What it does NOT do: `measure_line_width` measures `s` literally — it does
/// not apply `text_transform`, `white_space` collapsing or trailing-space
/// trimming itself (`layout_text` performs those steps before measuring).
///
/// Caching and threading: base widths are cached process-wide in
/// `g_text_width_cache` keyed by `(s, font_family, font_size bit pattern,
/// font_flags)` (`letter_spacing` is applied outside the cache). The cache
/// clears wholesale when it reaches 16384 entries. Calls into the kit font
/// engine — call on the main/UI thread. Use `clear_text_metrics_cache()` after
/// runtime font changes or between tests.
///
/// Example:
/// ```mbt nocheck
/// let cs0 = @style.resolve(
///   @style.Style::new().font_size(14.0).letter_spacing(0.0),
///   theme=@style.Theme::light(),
/// )
/// let cs1 = @style.resolve(
///   @style.Style::new().font_size(14.0).letter_spacing(1.0),
///   theme=@style.Theme::light(),
/// )
/// let base = measure_line_width("ab", cs0)
/// let spaced = measure_line_width("ab", cs1)
/// assert_true(base > 0.0)
/// assert_true((spaced - (base + 1.0)).abs() < 0.000001) // one 1px gap
/// assert_true(measure_line_width("", cs1) == 0.0)
/// clear_text_metrics_cache()
/// ```
pub fn measure_line_width(s : String, cs : @style.ComputedStyle) -> Double {
  let base = measure_raw(s, cs)
  if cs.letter_spacing == 0.0 || s.length() == 0 {
    return base
  }
  let mut n = 0
  for _c in s {
    n = n + 1
  }
  base + cs.letter_spacing * (n - 1).to_double()
}

///|
fn graphemes_of(s : String) -> Array[String] {
  let out : Array[String] = []
  if s.length() == 0 {
    return out
  }
  let it = @segmentation.graphemes(s)
  while true {
    let g = it.next()
    if g.is_empty() {
      break
    }
    out.push(g.to_owned())
  }
  out
}

///|
fn normalize_newlines(s : String) -> String {
  let arr = s.to_array()
  let sb = StringBuilder()
  let mut i = 0
  while i < arr.length() {
    let c = arr[i]
    if c == '\r' {
      if i + 1 < arr.length() && arr[i + 1] == '\n' {
        i = i + 1
      }
      sb.write_char('\n')
    } else {
      sb.write_char(c)
    }
    i = i + 1
  }
  sb.to_string()
}

///|
/// CSS `white-space: normal`: collapse every whitespace run to one space and
/// trim both ends.
fn collapse_whitespace(s : String) -> String {
  let sb = StringBuilder()
  let mut started = false
  let mut pending = false
  for c in s {
    if c.is_whitespace() {
      if started {
        pending = true
      }
    } else {
      if pending {
        sb.write_char(' ')
        pending = false
      }
      sb.write_char(c)
      started = true
    }
  }
  sb.to_string()
}

///|
fn split_paragraphs(s : String) -> Array[String] {
  let out : Array[String] = []
  let mut sb = StringBuilder()
  for c in s {
    if c == '\n' {
      out.push(sb.to_string())
      sb = StringBuilder()
    } else {
      sb.write_char(c)
    }
  }
  out.push(sb.to_string())
  out
}

///|
fn trim_end_spaces(s : String) -> String {
  let arr = s.to_array()
  let mut end = arr.length()
  while end > 0 && arr[end - 1].is_whitespace() {
    end = end - 1
  }
  if end == arr.length() {
    return s
  }
  let sb = StringBuilder()
  for i = 0; i < end; i = i + 1 {
    sb.write_char(arr[i])
  }
  sb.to_string()
}

///|
fn trim_start_spaces(s : String) -> String {
  let arr = s.to_array()
  let mut start = 0
  while start < arr.length() && arr[start].is_whitespace() {
    start = start + 1
  }
  if start == 0 {
    return s
  }
  let sb = StringBuilder()
  for i = start; i < arr.length(); i = i + 1 {
    sb.write_char(arr[i])
  }
  sb.to_string()
}

///|
/// Splits one paragraph into UAX#14 break units: each unit ends at an
/// `Allowed` (or `Mandatory`) opportunity and may be followed by a line break.
fn break_units(para : String) -> Array[String] {
  let out : Array[String] = []
  if para.length() == 0 {
    return out
  }
  let it = @segmentation.line_breaks(para)
  let mut sb = StringBuilder()
  while true {
    let seg = it.next()
    if seg.is_empty() {
      break
    }
    sb.write_string(seg.to_owned())
    if it.opportunity() != @segmentation.Prohibited {
      out.push(sb.to_string())
      sb = StringBuilder()
    }
  }
  let rest = sb.to_string()
  if rest.length() > 0 {
    out.push(rest)
  }
  out
}

///|
/// Greedy wrapping of one paragraph. Breaks at UAX#14 opportunities; a single
/// unit wider than `max_width` falls back to grapheme-cluster breaking.
fn wrap_paragraph(
  para : String,
  cs : @style.ComputedStyle,
  max_width : Double,
  wrap_on : Bool,
) -> Array[String] {
  let lines : Array[String] = []
  if para.length() == 0 {
    lines.push("")
    return lines
  }
  if !wrap_on || max_width <= 0.0 {
    lines.push(para)
    return lines
  }
  let eps = 0.000001
  let mut line = ""
  let units = break_units(para)
  for ui = 0; ui < units.length(); ui = ui + 1 {
    let mut pending = units[ui]
    while true {
      if trim_end_spaces(line).length() == 0 {
        line = ""
        pending = trim_start_spaces(pending)
        if pending.length() == 0 {
          break
        }
      }
      let cand = line + pending
      if measure_line_width(trim_end_spaces(cand), cs) <= max_width + eps {
        line = cand
        break
      }
      if trim_end_spaces(line).length() > 0 {
        lines.push(trim_end_spaces(line))
        line = ""
        continue
      }
      // Empty line and the unit alone does not fit: split by grapheme clusters.
      let gs = graphemes_of(pending)
      if gs.length() <= 1 {
        line = pending
        lines.push(trim_end_spaces(line))
        line = ""
        break
      }
      let mut chunk = ""
      let mut i = 0
      while i < gs.length() {
        let g = gs[i]
        let cand2 = chunk + g
        if chunk.length() == 0 ||
          measure_line_width(trim_end_spaces(cand2), cs) <= max_width + eps {
          chunk = cand2
          i = i + 1
        } else {
          lines.push(trim_end_spaces(chunk))
          chunk = ""
        }
      }
      line = chunk
      break
    }
  }
  let last = trim_end_spaces(line)
  if last.length() > 0 || lines.length() == 0 {
    lines.push(last)
  }
  lines
}

///|
/// Truncates `line` at a grapheme boundary so that `line + "…"` fits
/// `max_width` when possible.
fn fit_ellipsis(
  line : String,
  cs : @style.ComputedStyle,
  max_width : Double,
) -> String {
  let ell = "…"
  let eps = 0.000001
  let ell_w = measure_line_width(ell, cs)
  if measure_line_width(line, cs) + ell_w <= max_width + eps {
    return line + ell
  }
  let gs = graphemes_of(line)
  let mut best = ""
  let mut acc = ""
  for i = 0; i < gs.length(); i = i + 1 {
    acc = acc + gs[i]
    if measure_line_width(trim_end_spaces(acc), cs) + ell_w <= max_width + eps {
      best = acc
    } else {
      break
    }
  }
  trim_end_spaces(best) + ell
}

///|
/// Applies `text-transform` (ASCII case mapping, matching the kit font
/// engine's case coverage).
fn apply_text_transform(s : String, tt : @style.TextTransform) -> String {
  match tt {
    @style.None => s
    @style.Uppercase => {
      let sb = StringBuilder()
      for c in s {
        sb.write_char(c.to_ascii_uppercase())
      }
      sb.to_string()
    }
    @style.Lowercase => {
      let sb = StringBuilder()
      for c in s {
        sb.write_char(c.to_ascii_lowercase())
      }
      sb.to_string()
    }
    @style.Capitalize => {
      let sb = StringBuilder()
      let mut word_start = true
      for c in s {
        if c.is_whitespace() {
          sb.write_char(c)
          word_start = true
        } else if word_start {
          sb.write_char(c.to_ascii_uppercase())
          word_start = false
        } else {
          sb.write_char(c)
        }
      }
      sb.to_string()
    }
  }
}

///|
/// Lays out `s` with the typography, `white_space`, `text_transform`,
/// `text_overflow` and line metrics of `cs`. All size results are in pixels
/// (`Double`); `cs.line_height` is a unitless multiplier.
///
/// Pipeline and units (`max_width` and `max_height` default to `0.0`):
/// - Line height per line is `line_px = cs.font_size * cs.line_height` pixels.
/// - Step 1, `text_transform` (ASCII case mapping only): `Uppercase`/`Lowercase`
///   map ASCII letters of all characters via `to_ascii_uppercase`/
///   `to_ascii_lowercase`; `Capitalize` uppercases the first non-whitespace
///   character after each whitespace run and leaves other characters unchanged.
/// - Step 2, whitespace and paragraph splitting by `cs.white_space`:
///   `Pre` and `PreWrap` preserve whitespace runs, normalize `\r\n` and `\r` to
///   `\n` and split into paragraphs at `\n` (blank lines become empty lines).
///   Other modes (`Normal`, `NoWrap`, ...) collapse every Unicode whitespace run
///   (including newlines and tabs) to one ASCII `' '` and trim both ends of the
///   whole string. Empty content still produces at least one `TextLine` with
///   `text = ""`.
/// - Step 3, greedy UAX#14 wrapping per paragraph: wrapping is enabled only when
///   `white_space` is `Normal` or `PreWrap` AND `max_width > 0.0` (so `Pre` and
///   `NoWrap` never wrap, and `max_width <= 0.0` disables wrapping to natural
///   width). Breaks are taken at non-`Prohibited` `@segmentation.line_breaks`
///   opportunities; leading spaces at a new line start and trailing spaces on a
///   finished line are trimmed. A single break unit wider than `max_width` on an
///   otherwise empty line falls back to extended-grapheme-cluster splitting
///   (`@segmentation.graphemes`), never splitting inside one grapheme cluster (a
///   single grapheme wider than `max_width` still overflows its own line).
/// - Step 4, per-line ellipsis (only when `cs.text_overflow is Ellipsis` AND
///   wrapping is off `!wrap_on` AND `max_width > 0.0`): each line whose
///   untrimmed advance width (`measure_line_width(line, cs)`) exceeds
///   `max_width + 0.000001` is shortened at a grapheme boundary with trailing
///   spaces trimmed and `"…"` appended (`fit_ellipsis`). Lines that fit are
///   kept untrimmed in this pass. If `"…"` alone exceeds `max_width`, `"…"` is
///   still returned and can exceed `max_width`. With wrapping enabled, this
///   per-line ellipsis pass does not run.
/// - Step 5, height clamp (only when `max_height > 0.0` and `line_px > 0.0`):
///   allows `max(1, (max_height / line_px).to_int())` lines (so `max_height`
///   smaller than one line still keeps one line). When there are more lines,
///   lines after the last kept line are dropped, and the last kept line gets
///   `"…"` appended when `text_overflow` is `Ellipsis` (via `fit_ellipsis` when
///   `max_width > 0.0`, else `line + "…"`), or is kept as-is otherwise;
///   `ellipsized` is set to `true` only when `text_overflow` is `Ellipsis` (never
///   clearing a flag already set by Step 4). `max_height <= 0` never clamps.
/// - Step 6, final `TextLine` construction: `Pre` lines keep their trailing
///   whitespace verbatim while all other modes have trailing whitespace
///   trimmed (`trim_end_spaces`), and `TextLine.width` is measured on that
///   final `text` via `measure_line_width` (including `letter_spacing`).
///   `LaidOutText.width` is the maximum line width and `height` is
///   `lines.length() * line_px`.
///
/// Caching and thread rules: results are memoized process-wide in
/// `g_laid_text_cache` keyed by `(s, font_family, font_size, font_weight,
/// font_flags, letter_spacing, line_height, white_space mode, is Ellipsis,
/// text_transform, max_width, max_height)` (using `Double` bit patterns). The
/// cache clears wholesale at 32768 entries. The cache stores its own internal
/// result and each call returns a fresh `lines` array copy (both on cache hit
/// and cache miss), so callers may freely mutate `result.lines` without
/// affecting cached entries or later calls. Main/UI thread only (measures via
/// kit fonts). Call `clear_text_metrics_cache()` after runtime font changes or
/// between tests.
///
/// Example:
/// ```mbt nocheck
/// let cs = @style.resolve(
///   @style.Style::new()
///     .font_size(14.0)
///     .line_height(1.4)
///     .white_space(@style.Normal),
///   theme=@style.Theme::light(),
/// )
/// let one = layout_text("  hello\nworld  ", cs)
/// assert_eq(one.lines.length(), 1)
/// assert_eq(one.lines[0].text, "hello world")
/// assert_true((one.height - 19.6).abs() < 0.0001)
/// let pre = @style.resolve(
///   @style.Style::new().font_size(10.0).line_height(2.0).white_space(@style.Pre),
///   theme=@style.Theme::light(),
/// )
/// let multi = layout_text("a\nb", pre)
/// assert_eq(multi.lines.length(), 2)
/// assert_true(multi.height == 40.0) // 2 * (10.0 * 2.0)
///
/// let nw = @style.resolve(
///   @style.Style::new()
///     .font_size(14.0)
///     .white_space(@style.NoWrap)
///     .text_overflow(@style.Ellipsis),
///   theme=@style.Theme::light(),
/// )
/// let cut = layout_text("hello world hello world", nw, max_width=40.0)
/// assert_true(cut.ellipsized)
/// assert_true(cut.lines[0].text.has_suffix("…"))
/// ```
pub fn layout_text(
  s : String,
  cs : @style.ComputedStyle,
  max_width? : Double,
  max_height? : Double,
) -> LaidOutText {
  let mw = max_width.unwrap_or(0.0)
  let mh = max_height.unwrap_or(0.0)
  let to_code = if cs.text_overflow is @style.Ellipsis { 1 } else { 0 }
  let key : LaidKey = {
    s,
    fam: cs.font_family,
    size: cs.font_size.reinterpret_as_int64(),
    weight: cs.font_weight.reinterpret_as_int64(),
    flags: font_flags(cs),
    ls: cs.letter_spacing.reinterpret_as_int64(),
    lh: cs.line_height.reinterpret_as_int64(),
    ws: laid_ws_code(cs),
    to: to_code,
    tt: laid_tt_code(cs.text_transform),
    mw: mw.reinterpret_as_int64(),
    mh: mh.reinterpret_as_int64(),
  }
  match g_laid_text_cache.get(key) {
    Some(hit) => { ..hit, lines: hit.lines.copy() }
    None => {
      let res = layout_text_uncached(s, cs, mw, mh)
      if g_laid_text_cache.length() >= 32768 {
        g_laid_text_cache.clear()
      }
      g_laid_text_cache[key] = res
      { ..res, lines: res.lines.copy() }
    }
  }
}

///|
#derive(Eq, Hash)
priv struct LaidKey {
  s : String
  fam : String
  size : Int64
  weight : Int64
  flags : Int
  ls : Int64
  lh : Int64
  ws : Int
  to : Int
  tt : Int
  mw : Int64
  mh : Int64
}

let g_laid_text_cache : Map[LaidKey, LaidOutText] = Map([])

///|
fn laid_ws_code(cs : @style.ComputedStyle) -> Int {
  if cs.white_space is @style.Normal {
    0
  } else if cs.white_space is @style.Pre {
    2
  } else if cs.white_space is @style.PreWrap {
    3
  } else {
    1
  }
}

///|
fn laid_tt_code(tt : @style.TextTransform) -> Int {
  match tt {
    @style.None => 0
    @style.Uppercase => 1
    @style.Lowercase => 2
    @style.Capitalize => 3
  }
}

///|

///|
fn layout_text_uncached(
  s : String,
  cs : @style.ComputedStyle,
  mw : Double,
  mh : Double,
) -> LaidOutText {
  let preserve = cs.white_space is @style.Pre ||
    cs.white_space is @style.PreWrap
  let wrap_on = cs.white_space is @style.Normal ||
    cs.white_space is @style.PreWrap
  let transformed = apply_text_transform(s, cs.text_transform)
  let prepared = if preserve {
    normalize_newlines(transformed)
  } else {
    collapse_whitespace(transformed)
  }
  let paras = if preserve {
    split_paragraphs(prepared)
  } else if prepared.length() == 0 {
    []
  } else {
    [prepared]
  }
  let raw : Array[String] = []
  if paras.length() == 0 {
    raw.push("")
  } else {
    for pi = 0; pi < paras.length(); pi = pi + 1 {
      let ls = wrap_paragraph(paras[pi], cs, mw, wrap_on)
      for li = 0; li < ls.length(); li = li + 1 {
        raw.push(ls[li])
      }
    }
  }
  let mut ellipsized = false
  // Single-line-style ellipsis: when wrapping is off, every overflowing line
  // is truncated individually.
  let lines_buf : Array[String] = []
  if cs.text_overflow is @style.Ellipsis && !wrap_on && mw > 0.0 {
    for i = 0; i < raw.length(); i = i + 1 {
      let line = raw[i]
      if measure_line_width(line, cs) > mw + 0.000001 {
        lines_buf.push(fit_ellipsis(line, cs, mw))
        ellipsized = true
      } else {
        lines_buf.push(line)
      }
    }
  } else {
    for i = 0; i < raw.length(); i = i + 1 {
      lines_buf.push(raw[i])
    }
  }
  // Height clamp (multi-line overflow): drop / ellipsize the tail.
  let line_px = cs.font_size * cs.line_height
  if mh > 0.0 && line_px > 0.0 && lines_buf.length() > 0 {
    let mut max_lines = (mh / line_px).to_int()
    if max_lines < 1 {
      max_lines = 1
    }
    if lines_buf.length() > max_lines {
      let kept : Array[String] = []
      for i = 0; i < max_lines - 1; i = i + 1 {
        kept.push(lines_buf[i])
      }
      let last_raw = lines_buf[max_lines - 1]
      if cs.text_overflow is @style.Ellipsis {
        let base_last = if mw > 0.0 {
          fit_ellipsis(last_raw, cs, mw)
        } else {
          last_raw + "…"
        }
        kept.push(base_last)
      } else {
        kept.push(last_raw)
      }
      lines_buf.clear()
      for i = 0; i < kept.length(); i = i + 1 {
        lines_buf.push(kept[i])
      }
      if cs.text_overflow is @style.Ellipsis {
        ellipsized = true
      }
    }
  }
  let lines : Array[TextLine] = []
  let mut max_w = 0.0
  for i = 0; i < lines_buf.length(); i = i + 1 {
    let txt = if cs.white_space is @style.Pre {
      lines_buf[i]
    } else {
      trim_end_spaces(lines_buf[i])
    }
    let w = measure_line_width(txt, cs)
    if w > max_w {
      max_w = w
    }
    lines.push({ text: txt, width: w, })
  }
  let height = lines.length().to_double() * line_px
  { lines, width: max_w, height, ellipsized, }
}
