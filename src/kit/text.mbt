// Text measurement, fonts and prepared text runs
// (C: BUI_text_*, BK_text_width, BK_text_shadow is in theme.mbt).

///|
/// Bold glyph style bit (`BUI_FONT_BOLD`, value `1`), combined with `|` into
/// `flags` of text functions and `text_flags` of `CanvasItem`.
pub const FONT_BOLD : Int = 1

///|
/// Italic glyph style bit (`BUI_FONT_ITALIC`, value `2`). Combine with
/// `FONT_BOLD` via `|` for bold italic (`FONT_BOLD | FONT_ITALIC`).
pub const FONT_ITALIC : Int = 2

///|
/// Underlined text style bit (`BUI_FONT_UNDERLINE`, value `4`). Adds an
/// underline drawn with the run's colour; does not change glyph advance
/// widths. Only the `FONT_BOLD`/`FONT_ITALIC` bits are face-style selectors
/// when registering fonts with `text_add_font`.
pub const FONT_UNDERLINE : Int = 4

///|
/// Draw Han characters with Japanese font faces (`BUI_FONT_HAN_JA`, value
/// `16`). By default shared Han ideographs choose a face from the run's
/// script (Japanese if kana is present, Korean if Hangul is present,
/// otherwise Chinese); setting this bit forces the Japanese fallback faces
/// for a paragraph's language. Combines with `|` with other `FONT_*` bits.
pub const FONT_HAN_JA : Int = 16

///|
/// Draw Han characters with Korean font faces (`BUI_FONT_HAN_KO`, value `32`).
/// Forces Korean fallback faces for Han characters regardless of whether the
/// run itself contains Hangul. Combines with `|` with other `FONT_*` bits.
pub const FONT_HAN_KO : Int = 32

///|
/// Vertical metrics of a font face, in **em units** (`BUI_text_vmetrics`).
///
/// Multiply by a font em size in pixels (`size`) to convert to pixels:
/// `ascent * size` is the baseline-to-top distance and `descent * size` the
/// baseline-to-bottom distance. Values are face metrics (OS/2 Windows metrics
/// when present), independent of string content; the kit's own widget line
/// pitch is computed separately by the kit, not from this struct alone.
pub(all) struct TextMetrics {
  /// Ascent above the baseline in em (positive, e.g. about `0.9` for typical
  /// UI faces). At em size `size` pixels, baseline sits `ascent * size` below
  /// the top of the line box.
  ascent : Double
  /// Descent below the baseline in em (positive magnitude, per
  /// `BUI_text_vmetrics` — add it to `ascent`, do not subtract). In pixels at
  /// size `size` it is `descent * size`.
  descent : Double
  /// External leading / line gap in em added between lines for spacing
  /// (`0.0` when a face requests none). In pixels at size `size` it is
  /// `gap * size`.
  gap : Double
}

///|
/// Returns the byte length of `s` when encoded as UTF-8 — the exact value the
/// C text functions take as their `len` argument and the unit of all
/// `TextSpan` and `textarea_*` offsets.
///
/// Counts 1 byte for codepoints `U+0000..U+007F`, 2 bytes for `U+0080..U+07FF`,
/// 3 bytes for `U+0800..U+FFFF` and 4 bytes for `U+10000..U+10FFFF`. Unlike
/// `String::length()` (UTF-16 code units), this is the UTF-8 byte count. Pure
/// computation; allocates nothing and returns `0` for `""`.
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
/// Returns `true` when the text engine can open a default UI font face
/// (`BUI_text_native` tests that `font_get("", 0, 12.0)` succeeds).
///
/// True on normal desktop builds using either the native Windows text engine
/// or the portable font engine once any default face is found; returns
/// `false` when no default face can be found (for example a build without the
/// embedded default font and with no system font available). First use starts
/// the background font-index thread on platforms that build one.
///
/// C: `int BUI_text_native(void)`
pub fn text_native() -> Bool {
  @bui.text_native() != 0
}

///|
/// Measures the advance width in pixels of a single-line run `text` laid out
/// with `BUI_text_measure`.
///
/// - `size` is the em size in pixels (default `11.0`).
/// - `family` is a font family name or CSS-like family list (default `None`,
///   equivalent to `""`, which selects the UI font). In a list, the first
///   family that can be opened is used and per-character fallback covers
///   glyphs missing from it.
/// - `flags` are `FONT_*` style bits (default `0`, e.g. `FONT_BOLD` or
///   `FONT_BOLD | FONT_ITALIC`).
///
/// Returns the width as `Double` (from a C `float`). Returns `0.0` when `text`
/// is empty, and also `0.0` when no matching font face can be opened or run
/// allocation fails (so `0.0` alone does not distinguish failure from an empty
/// string; check `text_native()` for engine availability). Measurement is
/// cached by the engine; preparing new strings can flush a full run cache,
/// which increments `text_generation()` and invalidates saved `TextRun`s.
///
/// C: `int BUI_text_measure(const char * family, int flags, float size, const char * utf8, int len, float * r_width)`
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
/// Ellipsizes `text` so its rendered width — measured with `text_measure`
/// using the exact same `family`/`size`/`flags` — fits within `max_width`
/// pixels.
///
/// - Returns `text` unchanged when `text` is non-empty and already measures
///   `<= max_width` (in particular no `ellipsis` is appended in that case).
/// - Otherwise binary-searches the longest `Char` prefix (counted in Unicode
///   scalar values, never splitting a UTF-8 codepoint or CJK character) that
///   fits together with `ellipsis` (default `"..."`), and returns that prefix
///   plus `ellipsis`.
/// - Returns `""` when `max_width <= 0.0`, when `text` is empty, or when even
///   `ellipsis` alone is wider than `max_width`.
///
/// `size` defaults to `11.0` pixels, `family` defaults to the UI font (`None` /
/// `""`) and `flags` defaults to `0` (`FONT_*` bits; `flags` is `Int32`).
/// `family`, `size` and `flags` are all passed explicitly to `text_measure`,
/// so unlike bare `Raster::text(..., flags=...)` the requested style reliably
/// affects both measurement and width fitting. Prefer `Raster::text_fit` when
/// you want to ellipsize and draw in one step with explicit font state.
///
/// Example:
/// ```mbt nocheck
/// let label = "Download manager"
/// let full_w = text_measure(label, size=13.0, flags=FONT_BOLD)
/// let fitted = text_ellipsize(label, 60.0, size=13.0, flags=FONT_BOLD)
/// let fitted_w = text_measure(fitted, size=13.0, flags=FONT_BOLD)
/// ignore((full_w, fitted_w, utf8_byte_len(fitted)))
/// text_sync()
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
/// Returns the advance width in pixels of `text` in the kit's current UI font
/// (`BK_text_width`), at the current UI text size (`BK_set_font_size` points
/// times scale factor, default `11` points at scale `1`) and regular
/// (non-bold) style. Unlike `text_measure` there is no `size`/`family`/`flags`
/// parameter — it tracks the kit's global UI font settings and scale.
///
/// Has its own small width cache keyed by string, font generation, size and
/// family. Returns `0.0` for `""` (or `None` C string). When the text engine
/// fails to measure, falls back to an estimate of `utf8_byte_len(text) * size *
/// 0.55` (unlike `text_measure` which returns `0.0` on failure).
///
/// C: `float BK_text_width(const char * s, int len)`
pub fn text_width(text : String) -> Double {
  @bui.text_width(text, utf8_byte_len(text)).to_double()
}

///|
/// Returns the vertical metrics (`ascent`, `descent`, `gap` in em, all
/// non-negative with `ascent`/`descent` positive) of the face that `family`
/// draws with, or `None` when no matching face can be found.
///
/// `family` may be a single family name or a CSS-like list (`None`/`""` = UI
/// font); metrics come from the first found family (`BUI_text_vmetrics`
/// measures a `64` px probe face and divides by its em size, so results are
/// size-independent em ratios). Multiply fields by a pixel em size to get
/// pixel distances. `flags` takes `FONT_*` bits (default `0`; `FONT_BOLD`/
/// `FONT_ITALIC` select styled face variants).
///
/// C: `int BUI_text_vmetrics(const char * family, int flags, float * r_ascent, float * r_descent, float * r_gap)`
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
/// Registers TrueType/OpenType font bytes `data` with the text engine and
/// returns `true` on success or `false` on failure.
///
/// - The engine keeps its own copy/loaded font resource of `data`, so `data`
///   is borrowed only for this call and may be reused or dropped afterwards.
/// - `family` names the family under which lookups find it. On the portable
///   engine it is the exact lookup family string and `flags` registers the
///   style (`FONT_BOLD | FONT_ITALIC` mask — include `FONT_BOLD` and/or
///   `FONT_ITALIC` when registering bold/italic font files so styled requests
///   select them). On Windows GDI the bytes are loaded as process-private
///   fonts (`AddFontMemResourceEx`), which are addressable by the font's own
///   family name, so pass that family name for lookup to match.
/// - `FONT_UNDERLINE` is not a face-registration style bit (underline is a
///   drawing attribute); `flags` is otherwise ignored on GDI beyond private
///   font bookkeeping.
/// - Returns `false` for empty or invalid font bytes, allocation failure, or
///   when the engine's face/registration table capacity is full.
///
/// Side effect: flushes font slots and the prepared-run cache, which
/// increments `text_generation()` — **previously prepared `TextRun` handles
/// become stale**: `@bui` now rejects them automatically (`text_run_mask`
/// returns `None` and `raster.text_run` draws nothing for them without
/// dereferencing freed C memory). Re-prepare fresh `TextRun` handles to draw
/// text after the flush. Registered fonts remain loaded for the life of the
/// process (there is no unregister).
///
/// C: `int BUI_text_add_font(const char * family, int flags, const void * data, int len)`
pub fn text_add_font(family : String, flags : Int, data : Bytes) -> Bool {
  @bui.text_add_font(family, flags, data, data.length()) != 0
}

///|
/// Looks again on disk for fallback font files that were missing (for example
/// after a font was installed or downloaded after startup), then flushes the
/// font-slot and prepared-run caches.
///
/// Like `text_add_font`, this bumps `text_generation()`, so any saved
/// `TextRun` handles and cached width measurements from before the call are
/// stale (kit width caches check the generation and recompute automatically;
/// `@bui` rejects stale `TextRun` boxes so `text_run_mask` returns `None` and
/// `raster.text_run` draws nothing for them — re-prepare fresh runs to draw).
/// Also flushes currently open font slots, so faces reopen lazily on next
/// text use. Takes no arguments and returns `Unit`.
///
/// C: `void BUI_text_rescan_fonts(void)`
pub fn text_rescan_fonts() -> Unit {
  @bui.text_rescan_fonts()
}

///|
/// Returns the current text engine generation counter (`BUI_text_generation`,
/// an unsigned C counter returned as `Int`).
///
/// The number increases whenever the engine flushes font slots or prepared
/// runs: after `text_add_font` or `text_rescan_fonts`, and also lazily from
/// `text_measure`, `text_prepare` or drawing when the fixed-size font-slot or
/// run cache fills up and is flushed. `@bui` `TextRun` boxes now record the
/// generation at creation and reject stale handles automatically
/// (`text_run_mask` returns `None` and `Raster::text_run` draws nothing for a
/// stale run). `text_generation()` remains useful for invalidating your own
/// caller-side layout/advance-width caches keyed by font generation; re-prepare
/// and use the fresh `TextRun` handle whenever you need to draw after a flush.
///
/// C: `unsigned BUI_text_generation(void)`
pub fn text_generation() -> Int {
  @bui.text_generation()
}

///|
/// Returns the path of font folder index `i` that the text engine searches
/// (`BUI_text_font_dir`), or `None` for negative `i` and for indices past the
/// last searched folder.
///
/// Folders are listed most specific first (custom `BUI_FONT_DIR` location(s)
/// before the platform's font folders). These are directory paths only —
/// font files named `name` are read directly as `<folder>/<name>` without
/// descending into subdirectories. The path string is copied into a MoonBit
/// `String` (C buffer cap 4096 bytes, cut to fit); the returned `String` is
/// owned by MoonBit and needs no release. Enumerate `i = 0, 1, ...` until
/// `None` to list all folders.
///
/// C: `int BUI_text_font_dir(int i, char * r_dir, int cap)`
pub fn text_font_dir(i : Int) -> String? {
  if i < 0 {
    return None
  }
  @bui.text_font_dir(i)
}

///|
/// Returns a fresh MoonBit `Bytes` **copy** of the embedded default UI font
/// face (Inter — Blender's UI font, variable TrueType bytes), or `None` when
/// the build was compiled without the embedded font (or on copy failure).
///
/// The C pointer returned by `BUI_text_default_font` is static read-only
/// memory; the `@kit` wrapper copies it into a GC-managed `Bytes` that you own
/// (no `.free()` needed and it stays valid independently of font cache
/// flushes). Useful for inspecting embedded font bytes or registering them
/// with `text_add_font` under another family name. Because bytes are the raw
/// font file, size can be hundreds of KiB.
///
/// C: `const void * BUI_text_default_font(int * r_len)`
pub fn text_default_font() -> Bytes? {
  @bui.text_default_font()
}

///|
/// A prepared text run (`BuiTextRun`): glyphs laid out and an 8-bit coverage
/// mask built once so drawing may run on any thread (including band worker
/// threads drawing into disjoint `Raster::view` regions).
///
/// **Borrowed, non-owning handle**: runs live in the C engine's global run
/// cache and are **never freed by the caller** (`TextRun` has no `free()`
/// method and its wrapper box finalizer is a no-op). A run is fresh **only
/// while `text_generation()` is unchanged** — a cache flush (from
/// `text_add_font`, `text_rescan_fonts`, or preparing/measuring enough new
/// text to fill the font/run tables) frees the C run's buffers and bumps the
/// generation. `@bui` `TextRun` boxes now record the generation at creation
/// and reject stale handles automatically: `text_run_mask(stale)` returns
/// `None` and `Raster::text_run` (like `@bui.raster_text_run`) draws nothing
/// for a stale run, with no use-after-free. After a flush, call `text_prepare`
/// again and use the fresh handle to draw; `text_generation()` remains useful
/// for invalidating caller-side layout/advance caches.
pub struct TextRun {
  priv inner : @bui.TextRun
}

///|
/// Returns the underlying `@bui.TextRun` handle (escape hatch for `@bui`
/// functions such as `@bui.raster_text_run`).
///
/// The returned handle is borrowed from the C run cache: never free it via
/// `@bui` internals. The box records its creation generation, so `@bui`
/// operations that check `TextRun` generation (`text_run_mask`,
/// `raster_text_run`) safely reject it once `text_generation()` has advanced
/// past the value when `self` was prepared (re-prepare a fresh run to draw).
/// The wrapper `self` remains unchanged.
pub fn TextRun::raw(self : TextRun) -> @bui.TextRun {
  self.inner
}

///|
/// Prepares `text` at em size `size` in `family` with `flags` (`BUI_text_prepare`)
/// and returns `Some((run, advance_width))`, or `None` when there is no glyph
/// mask to draw.
///
/// - `family` defaults to `None` (`""`, the UI font; CSS-like family lists
///   supported), `size` defaults to `11.0` pixels, `flags` defaults to `0`
///   (`FONT_*` bits).
/// - On success `run` is a borrowed `TextRun` (see `TextRun` ownership and
///   generation lifetime rules — never free it; `@bui` rejects stale handles
///   automatically, and after a generation bump you re-prepare to get a fresh
///   handle that draws) and `advance_width` is its advance width in pixels
///   (`Double`, from C `float`).
/// - Returns `None` for empty `text`, for whitespace-only strings that produce
///   no glyph coverage mask (`BUI_text_prepare` explicitly returns `NULL` when
///   `mask` is null), when no matching font face can be opened, or on run/mask
///   allocation failure. Use `text_measure` if you need the advance width of
///   whitespace-only strings.
///
/// Preparing builds the coverage mask on the calling thread; afterwards the
/// run can be drawn read-only via `Raster::text_run` on any thread while the
/// generation stays unchanged.
///
/// C: `const BuiTextRun * BUI_text_prepare(const char * family, int flags, float size, const char * utf8, int len, float * r_width)`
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
/// Returns a **copy** of a prepared run's 8-bit coverage mask plus placement
/// dimensions: `Some((mask, w, h, origin_x, ascent))`, or `None` if the run has
/// no mask, its dimensions are non-positive, **or the run's generation is
/// stale** (`@bui.text_run_mask` checks the generation stored on the `TextRun`
/// box against `BUI_text_generation()` and returns `NULL` without touching
/// freed C buffers when they differ).
///
/// - `mask` is a fresh `Bytes` buffer of `w * h` bytes (not borrowed C memory),
///   row-major top-down with stride `w` bytes per row. Each byte is glyph
///   coverage `0..255` (`0` = transparent background, `255` = fully covered
///   glyph pixel). There are no colour channels — tint with your desired text
///   colour and alpha-blend coverage (`a = coverage * color.a / 255`).
/// - All four dimensions/offsets are in integer pixels. The text pen origin
///   `(pen_x, baseline_y)` maps inside the mask at pixel `(origin_x, ascent)`
///   (i.e. `ascent` is the baseline offset from the top of the mask — mask
///   top-left sits at `(round(pen_x) - origin_x, round(baseline_y) - ascent)`,
///   matching `BUI_raster_text_run`).
///
/// `mask` is copied by the wrapper into a GC-managed `Bytes`, so the returned
/// bytes remain valid indefinitely even after the run cache later flushes. If
/// `text_run_mask` returns `None` because generation advanced, re-prepare with
/// `text_prepare` and call `text_run_mask` on the fresh run.
///
/// C: `const uint8_t * BUI_text_run_mask(const BuiTextRun * run, int * r_w, int * r_h, int * r_ox, int * r_ascent)`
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
///
/// Implemented purely through public C API in `@bui.text_sync` (a lookup of a
/// non-keyword family name that waits for the index scan to complete); it does
/// not flush fonts, change `text_generation()` or invalidate `TextRun`s.
/// Returns `Unit`.
pub fn text_sync() -> Unit {
  @bui.text_sync()
}
