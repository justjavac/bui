// Standard command-line flags, size parsing, PNG encoding and headless capture
// for `@ui.App` entry points (`--size`, `--screenshot`, `--storyboard`, `--frames`).
// File and directory output uses the root package's C helpers via `extern "c"`,
// so user packages need no `native-stub` of their own.

///|
#borrow(path, data)
extern "c" fn ui_write_file_ffi(path : String, data : Bytes, len : Int) -> Int = "mb_ui_write_file"

///|
#borrow(path)
extern "c" fn ui_mkdirs_ffi(path : String) -> Int = "mb_ui_mkdirs"

///|
fn write_bytes_to_file(path : String, data : Bytes) -> Bool {
  ui_write_file_ffi(path, data, data.length()) == 0
}

///|
fn mkdir_all_path(path : String) -> Bool {
  if path.is_empty() {
    return false
  }
  ui_mkdirs_ffi(path) == 0
}

///|
fn parent_dir_of(path : String) -> String {
  let norm = path.replace_all(old="\\", new="/")
  match norm.rev_find("/") {
    Some(p) if p > 0 => norm[:p].to_owned()
    _ => ""
  }
}

///|
/// Returns the value token immediately following the first exact `flag` token
/// in `args` (for example `["app", "--size", "800x600"]` with `"--size"` gives
/// `Some("800x600")`), or `None` when `flag` is absent or is the last element.
///
/// Rules and edge cases:
/// - Only the separate-token form `--flag value` is recognized. `--flag=value`
///   is not split and does not match `"--flag"`.
/// - Exact string comparison (`args[i] == flag`); scans indices
///   `0 .. args.length() - 1`. Program name at `args[0]` is just another token
///   (not specially skipped).
/// - First match wins. A following token that looks like another flag (e.g.
///   `"--other"`) is still returned verbatim as the value.
/// - Pure and independent of process arguments. For bare boolean flags
///   (including a trailing `--flag` with no value), use `has_flag_from`.
///
/// ```mbt nocheck
/// assert_eq(arg_from(["app", "--dir", "out"], "--dir"), Some("out"))
/// assert_eq(arg_from(["app", "--dir"], "--dir"), None)
/// assert_eq(arg_from(["app", "--dir=out"], "--dir"), None)
/// assert_eq(arg_from(["app", "--a", "--dir", "x"], "--a"), Some("--dir"))
/// ```
pub fn arg_from(args : Array[String], flag : String) -> String? {
  for i = 0; i < args.length() - 1; i = i + 1 {
    if args[i] == flag {
      return Some(args[i + 1])
    }
  }
  None
}

///|
/// Whether the exact token `flag` appears anywhere in `args`, including the
/// last position (so bare trailing boolean flags like `["--self-test"]` are
/// detected).
///
/// Uses exact `args[i] == flag` comparison: `"--flag=true"` does not match
/// `"--flag"`, and this helper does not track whether a matching token was
/// consumed as another flag's value (`has_flag_from(["--mode", "--x"], "--x")`
/// is `true`). Pure and independent of the process command line.
///
/// ```mbt nocheck
/// assert_true(has_flag_from(["app", "--story"], "--story"))
/// assert_true(has_flag_from(["app", "--self-test"], "--self-test"))
/// assert_false(has_flag_from(["app", "--story=yes"], "--story"))
/// ```
pub fn has_flag_from(args : Array[String], flag : String) -> Bool {
  for i = 0; i < args.length(); i = i + 1 {
    if args[i] == flag {
      return true
    }
  }
  false
}

///|
/// Returns the value after `flag` on the process command line (`@env.args()`),
/// or `None`.
///
/// Process-argv wrapper around `arg_from` with identical rules: separate token
/// `--flag value` only (`--flag=value` is not recognized), first match wins,
/// trailing `--flag` without a value returns `None`.
///
/// ```mbt nocheck
/// let dir = arg("--dir").unwrap_or("downloads")
/// ignore(dir)
/// ```
pub fn arg(flag : String) -> String? {
  arg_from(@env.args(), flag)
}

///|
/// Whether `flag` appears as an exact token anywhere on the process command
/// line (`@env.args()`).
///
/// Process-argv wrapper around `has_flag_from`, so a trailing bare boolean flag
/// returns `true` and `--flag=value` does not match `"--flag"`.
///
/// ```mbt nocheck
/// if has_flag("--headless") {
///   println("headless mode")
/// }
/// ```
pub fn has_flag(flag : String) -> Bool {
  has_flag_from(@env.args(), flag)
}

///|
fn parse_uint_strict(s : String) -> Int {
  if s.is_empty() {
    return -1
  }
  let mut n = 0L
  for c in s {
    let d = c.to_int() - 48
    if d < 0 || d > 9 {
      return -1
    }
    n = n * 10L + d.to_int64()
    if n > 2147483647L {
      return -1
    }
  }
  n.to_int()
}

///|
/// Parses `"WxH"` (positive integers separated by exactly one `x` or `X`, e.g.
/// `"800x600"`) into `(width, height)` in pixels; returns `default` when
/// malformed or non-positive.
///
/// Accepted syntax and edge cases:
/// - Each side must be non-empty ASCII digits `0`–`9`: no signs, spaces or
///   decimals. Leading zeros are accepted (`"080x060"` -> `(80, 60)`).
/// - Exactly one separator (`"800x600x2"`, `"800"`, `"x600"`, `"800x"` all
///   return `default`). Both lowercase `'x'` and uppercase `'X'` are accepted.
/// - Both numbers must be in `1..=2147483647` (`Int32` max): `0` and values
///   above `2147483647` return `default`. Accumulation uses `Int64` with an
///   explicit upper guard so oversized digit strings do not wrap.
/// - `default` is returned verbatim when invalid (it is not itself validated).
///
/// ```mbt nocheck
/// assert_eq(parse_size("800x600", (640, 480)), (800, 600))
/// assert_eq(parse_size("1280X720", (640, 480)), (1280, 720))
/// assert_eq(parse_size("bad", (640, 480)), (640, 480))
/// assert_eq(parse_size("0x600", (640, 480)), (640, 480))
/// assert_eq(parse_size("800x600x1", (640, 480)), (640, 480))
/// ```
pub fn parse_size(text : String, default : (Int, Int)) -> (Int, Int) {
  let left = StringBuilder()
  let right = StringBuilder()
  let mut seen_sep = false
  for c in text {
    if c == 'x' || c == 'X' {
      if seen_sep {
        return default
      }
      seen_sep = true
    } else if seen_sep {
      right.write_char(c)
    } else {
      left.write_char(c)
    }
  }
  let a = parse_uint_strict(left.to_string())
  let b = parse_uint_strict(right.to_string())
  if a > 0 && b > 0 {
    (a, b)
  } else {
    default
  }
}

///|
/// Resolves `--size WxH` from an explicit `args` array via `arg_from(args,
/// "--size")` and `parse_size`, falling back to `(default_width,
/// default_height)` when `--size` is absent, has no following token, or has an
/// invalid size value.
///
/// Only separate-token `--size 1024x768` is recognized (`--size=1024x768` falls
/// back). Default components are returned unvalidated on fallback.
///
/// ```mbt nocheck
/// assert_eq(size_arg_from(["app", "--size", "1024x768"], 640, 480), (1024, 768))
/// assert_eq(size_arg_from(["app", "--size=1024x768"], 640, 480), (640, 480))
/// assert_eq(size_arg_from(["app", "--size", "0x5"], 640, 480), (640, 480))
/// ```
pub fn size_arg_from(
  args : Array[String],
  default_width : Int,
  default_height : Int,
) -> (Int, Int) {
  match arg_from(args, "--size") {
    Some(s) => parse_size(s, (default_width, default_height))
    None => (default_width, default_height)
  }
}

///|
/// Window/headless size from `--size WxH` on the process command line
/// (`@env.args()`), else `(default_width, default_height)`.
///
/// Process-argv wrapper around `size_arg_from` (same `--size WxH` separate-token
/// format and fallback rules).
///
/// ```mbt nocheck
/// let (w, h) = size_arg(1040, 780)
/// ignore(w)
/// ignore(h)
/// ```
pub fn size_arg(default_width : Int, default_height : Int) -> (Int, Int) {
  size_arg_from(@env.args(), default_width, default_height)
}

///|
/// Encodes premultiplied BGRA pixels into an opaque RGB PNG.
///
/// Input format and units:
/// - `pixels` is `w * h * 4` bytes in row-major order: 4 bytes per pixel, byte
///   offsets `0 = B`, `1 = G`, `2 = R`, `3 = A` (little-endian `0xAARRGGBB`),
///   with R, G, B already premultiplied by alpha. This matches
///   `Session::pixels()` — it is not packed 3-byte `w * h * 3` RGB input.
/// - Each pixel is composited over the constant dark background `(29, 29, 29)`
///   with integer math `out = clamp(channel + 29 * (255 - A) / 255, 0, 255)`,
///   then encoded with alpha removed (`PngColorMode::Rgb`,
///   `PngCompression::Fast`, pure-MoonBit `mizchi/image`).
/// - Extra trailing bytes beyond `w * h * 4` are ignored. If `pixels` is short,
///   any pixel missing its 4th byte keeps its zero-initialized RGB `(0, 0, 0)`
///   (opaque black, with alpha slot `255`) rather than blending with the `(29,
///   29, 29)` background.
/// - Returns `b""` when `w <= 0 || h <= 0` or when PNG encoding raises an error.
///
/// Example:
/// ```mbt nocheck
/// // One 1x1 opaque white premultiplied BGRA pixel (B, G, R, A = 255 each).
/// let pixels = Bytes::make(4, b'\xff')
/// let png = encode_png_rgb(pixels, 1, 1)
/// assert_true(png.length() > 0)
/// assert_true(png[0] == b'\x89')
/// assert_eq(encode_png_rgb(pixels, 0, 1).length(), 0)
/// ```
///
/// Encoding a headless session framebuffer:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div([@html.text("capture")]))
/// })
/// let session = app.mount_headless(width=64, height=32)
/// let png = match session.pixels() {
///   Some(px) => encode_png_rgb(px, session.width(), session.height())
///   None => b""
/// }
/// assert_true(png.length() > 0)
/// session.free()
/// @kit.text_sync()
/// ```
pub fn encode_png_rgb(pixels : Bytes, w : Int, h : Int) -> Bytes {
  if w <= 0 || h <= 0 {
    return b""
  }
  let bg = 29
  let n = w * h * 4
  let buf : FixedArray[Byte] = FixedArray::make(n, b'\x00')
  let plen = pixels.length()
  let npix = w * h
  for p = 0; p < npix; p = p + 1 {
    let base = p * 4
    buf[base + 3] = b'\xff'
    if base + 3 < plen {
      let bl = pixels[base].to_int()
      let g = pixels[base + 1].to_int()
      let r = pixels[base + 2].to_int()
      let a = pixels[base + 3].to_int()
      let inv = 255 - a
      buf[base] = (r + bg * inv / 255).clamp(min=0, max=255).to_byte()
      buf[base + 1] = (g + bg * inv / 255).clamp(min=0, max=255).to_byte()
      buf[base + 2] = (bl + bg * inv / 255).clamp(min=0, max=255).to_byte()
    }
  }
  let rgba = FixedArray::unsafe_reinterpret_as_bytes(buf)
  let img : @image.ImageData = { width: w, height: h, data: rgba }
  @image.encode_png(
    img,
    color=@image.PngColorMode::Rgb,
    compression=@image.PngCompression::Fast,
  ) catch {
    _ => b""
  }
}

///|
/// Saves the session's current framebuffer to `path` as an opaque RGB PNG
/// (encodes `self.pixels()` via `encode_png_rgb` and writes the bytes).
///
/// Returns `true` on success and `false` when framebuffer pixels are
/// unavailable (`pixels()` is `None` or non-positive dimensions), PNG encoding
/// fails, or the file cannot be opened/written. Writing uses C `fopen("wb")` via
/// `mb_ui_write_file`: parent directories are NOT created automatically and an
/// existing file at `path` is truncated/overwritten. Use `App::run_cli`
/// (`--screenshot` and `--storyboard` create their target directories) or
/// create parent directories beforehand.
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div([@html.text("capture")]))
/// })
/// let session = app.mount_headless(width=640, height=480)
/// assert_true(session.save_png("out/frame.png")) // caller creates "out" first
/// session.free()
/// @kit.text_sync()
/// ```
pub fn Session::save_png(self : Session, path : String) -> Bool {
  match self.pixels() {
    Some(px) => {
      let png = encode_png_rgb(px, self.width(), self.height())
      png.length() > 0 && write_bytes_to_file(path, png)
    }
    None => false
  }
}

///|
/// Resolves standard CLI flags from the process command line (`@env.args()`)
/// and runs `app`. Flag precedence is `--frames DIR`, then `--storyboard DIR`,
/// then `--screenshot FILE`, otherwise a native window (same order as
/// `@demos.run_app`). All flags use `arg_from` rules (separate token values
/// only; `--flag=value` is not recognized; first match wins).
///
/// - `--size WxH` overrides the size used for headless storyboard/screenshot
///   sessions and the native window. Base defaults are `width.unwrap_or(640)`
///   and `height.unwrap_or(480)`; malformed or non-positive `--size` values
///   fall back to that base pair via `parse_size`.
/// - `--storyboard DIR` creates `DIR` (and missing parents, best effort), mounts
///   a headless session at `(w, h)` with `theme`, calls `story(session, dir)`
///   (or saves `dir/00-initial.png` when `story` is omitted), then frees the
///   session and calls `@kit.text_sync()`. When `story` is provided it owns
///   driving and naming frames in `dir` (e.g. `session.save_png(dir + "/01.png")`);
///   `dir` is passed verbatim from the command line.
/// - `--screenshot FILE` creates `FILE`'s parent directory path when non-empty
///   (best effort; bare filenames skip `mkdir`), mounts headlessly at `(w, h)`
///   with `theme`, saves one PNG via `session.save_png`, frees the session and
///   calls `@kit.text_sync()`.
/// - `--frames DIR` creates `DIR` (best effort) and calls `frames(DIR)` ONLY
///   when `frames` is given; `run_cli` does NOT mount a session in this branch
///   and `frames` receives only `dir` (capture `app` and manage session sizes
///   yourself inside it). Without a `frames` callback it prints a warning and
///   writes zero files (never silently claiming frames were written).
/// - When none of those flags are present, calls `app.run(title?=title,
///   width=w, height=h, theme?=theme)` (blocking native window). `title` is
///   only used by this native window branch; `theme` is also forwarded to
///   headless `mount_headless` calls, but never passed to `frames(DIR)`.
///
/// This function is synchronous, never starts an async event loop, and ignores
/// directory-creation/write failures inside its default capture paths (check
/// `session.save_png`'s `Bool` return or write your own files in `story`/
/// `frames` when failures must be reported). Use `justjavac/bui-rabbita/async_window`
/// instead when running `core/async` coroutines alongside a native window.
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div([@html.text("hello")]))
/// })
/// app.run_cli(
///   title="Capture demo",
///   width=640,
///   height=480,
///   story=fn(session : Session, dir : String) -> Unit {
///     session.tick(16)
///     let _ = session.save_png(dir + "/01-frame.png")
///   },
/// )
/// ```
pub fn App::run_cli(
  self : App,
  title? : String,
  width? : Int,
  height? : Int,
  theme? : @style.Theme,
  story? : (Session, String) -> Unit,
  frames? : (String) -> Unit,
) -> Unit {
  run_cli_with_args(
    self,
    @env.args(),
    title?=title,
    width?=width,
    height?=height,
    theme?=theme,
    story?=story,
    frames?=frames,
  )
}

///|
fn run_cli_with_args(
  app : App,
  args : Array[String],
  title? : String,
  width? : Int,
  height? : Int,
  theme? : @style.Theme,
  story? : (Session, String) -> Unit,
  frames? : (String) -> Unit,
) -> Unit {
  let base_w = width.unwrap_or(640)
  let base_h = height.unwrap_or(480)
  let (w, h) = match arg_from(args, "--size") {
    Some(s) => parse_size(s, (base_w, base_h))
    None => (base_w, base_h)
  }
  match arg_from(args, "--frames") {
    Some(dir) => {
      match frames {
        Some(f) => {
          let _ = mkdir_all_path(dir)
          f(dir)
        }
        None =>
          println(
            "bui warning: --frames " +
            dir +
            " ignored: no `frames` callback was passed to App::run_cli (0 files written)",
          )
      }
    }
    None =>
      match arg_from(args, "--storyboard") {
        Some(dir) => {
          let _ = mkdir_all_path(dir)
          let session = app.mount_headless(width=w, height=h, theme?=theme)
          match story {
            Some(f) => f(session, dir)
            None => {
              let _ = session.save_png(dir + "/00-initial.png")
            }
          }
          session.free()
          @kit.text_sync()
        }
        None =>
          match arg_from(args, "--screenshot") {
            Some(path) => {
              let parent = parent_dir_of(path)
              if parent.length() > 0 {
                let _ = mkdir_all_path(parent)
              }
              let session = app.mount_headless(width=w, height=h, theme?=theme)
              let _ = session.save_png(path)
              session.free()
              @kit.text_sync()
            }
            None => app.run(title?=title, width=w, height=h, theme?=theme)
          }
      }
  }
}
