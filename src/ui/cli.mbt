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
/// Returns the value following `flag` in `args` (for example `["--size", "800x600"]`
/// with `"--size"` gives `Some("800x600")`). A trailing flag with no value returns
/// `None`. Pure and independent of the process command line.
///
/// ```mbt nocheck
/// assert_eq(@ui.arg_from(["app", "--dir", "out"], "--dir"), Some("out"))
/// assert_eq(@ui.arg_from(["app", "--dir"], "--dir"), None)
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
/// Whether `flag` appears anywhere in `args`. Unlike [`arg_from`], a bare
/// trailing boolean flag is detected (`["--self-test"]` returns `true` for
/// `"--self-test"`).
///
/// ```mbt nocheck
/// assert_true(@ui.has_flag_from(["app", "--story"], "--story"))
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
/// The value after `flag` on the process command line, or `None`.
///
/// ```mbt nocheck
/// let dir = @ui.arg("--dir").unwrap_or("downloads")
/// ```
pub fn arg(flag : String) -> String? {
  arg_from(@env.args(), flag)
}

///|
/// Whether `flag` appears anywhere on the process command line.
///
/// ```mbt nocheck
/// if @ui.has_flag("--headless") {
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
/// Parses `"WxH"` (positive integers separated by one `x` or `X`, e.g.
/// `"800x600"`); returns `default` when malformed or non-positive.
///
/// ```mbt nocheck
/// assert_eq(@ui.parse_size("800x600", (640, 480)), (800, 600))
/// assert_eq(@ui.parse_size("bad", (640, 480)), (640, 480))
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
/// Resolves `--size WxH` from an explicit `args` array, falling back to
/// `(default_width, default_height)`.
///
/// ```mbt nocheck
/// assert_eq(@ui.size_arg_from(["app", "--size", "1024x768"], 640, 480), (1024, 768))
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
/// The window size from `--size WxH` on the process command line, else
/// `(default_width, default_height)`.
///
/// ```mbt nocheck
/// let (w, h) = @ui.size_arg(1040, 780)
/// ```
pub fn size_arg(default_width : Int, default_height : Int) -> (Int, Int) {
  size_arg_from(@env.args(), default_width, default_height)
}

///|
/// Encodes premultiplied `0xAARRGGBB` pixels (byte order B, G, R, A) into an
/// opaque RGB PNG, compositing alpha over the dark demo background (29, 29, 29).
/// Uses pure-MoonBit `mizchi/image` encoding; returns `b""` for non-positive
/// `w`/`h` (short `pixels` buffers are zero-padded).
///
/// ```mbt nocheck
/// let png = @ui.encode_png_rgb(session.pixels().unwrap_or(b""), session.width(), session.height())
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
/// Renders the session's current framebuffer and saves it to `path` as an RGB
/// PNG. Returns `true` on success and `false` if pixels are unavailable or the
/// file cannot be written (parent directories are not created automatically).
///
/// ```mbt nocheck
/// let session = app.mount_headless(width=640, height=480)
/// assert_true(session.save_png("out/frame.png")) // parent must exist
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
/// Resolves standard CLI flags from `args` and runs `app`. Flag precedence is
/// `--frames DIR`, then `--storyboard DIR`, then `--screenshot FILE`, otherwise a
/// native window (same order as `@demos.run_app`):
/// - `--size WxH` overrides the size used for headless frames and the window.
/// - `--storyboard DIR` mounts headlessly and calls `story(session, dir)`, or
///   saves `dir/00-initial.png` when `story` is omitted, then frees the session.
/// - `--screenshot FILE` mounts headlessly, saves one PNG and frees the session.
/// - `--frames DIR` creates `DIR` and calls `frames(DIR)` when `frames` is given;
///   without a `frames` callback it prints a warning and writes zero files
///   (never silently claiming frames were written).
///
/// This function is synchronous and never starts an async event loop. Use
/// `justjavac/bui/ui/async_window` instead when running coroutines alongside a
/// native window.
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
