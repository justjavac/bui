// Shared helpers for the @kit examples: a file writer (native stub) and
// PPM encoding of a rendered raster.

///|
#borrow(path, data)
extern "c" fn write_file_ffi(path : String, data : Bytes, len : Int) -> Int = "mb_ex_write_file"

///|
/// Writes `data` to file `path` through the native stub; returns `true` on
/// reported write success and `false` on failure (never raises MoonBit errors).
///
/// Implementation behavior (`mb_ex_write_file` in `stub.c` via `fopen`):
///
/// - Path handling: `path` (a MoonBit UTF-16 string) is converted to a freshly
///   allocated, NUL-terminated UTF-8 C string and opened with C
///   `fopen(utf8_path, "wb")`. Because it uses narrow `fopen` rather than wide
///   `_wfopen`, on Windows non-ASCII paths depend on the CRT locale/codepage,
///   whereas UTF-8 paths work directly on Unix-like systems.
/// - Mode and directories: `"wb"` opens in binary write mode, truncating an
///   existing file to zero length or creating a new file. Parent directories are
///   not created — if a parent directory of `path` does not exist, `fopen` fails
///   and this returns `false`. Create directories beforehand with a separate
///   directory-creation API or external tool (this package does not create them).
/// - Bytes written: writes exactly `data.length()` bytes with one `fwrite` and
///   calls `fclose` before returning. `true` is returned iff `fopen` succeeded
///   and `fwrite` reported all `len` bytes written (`0` from the stub); `false`
///   is returned on buffer allocation failure, `fopen` failure (missing parent,
///   permission denied, directory path, empty path), or a short/partial write
///   (partial writes are not retried). For empty `data` (`b""`, length 0), it
///   creates or truncates the file to empty and returns `true` when `fopen`
///   succeeds.
/// - Close errors: `fclose`'s return code is ignored, so write errors that only
///   surface when stdio flushes its buffer at close are not reported; `true`
///   means open and `fwrite` byte counts succeeded, not a post-close fsync.
///
/// `path` and `data` are borrowed (`#borrow`): ownership stays with the caller,
/// `data` is not mutated or consumed and can be reused after the call. The call
/// blocks synchronously until `fclose` completes. Returns `Bool`, not an error
/// object — check the returned `Bool` if failure matters.
///
/// Example (writes `w` x `h` pixels to a caller-supplied path):
/// ```mbt nocheck
/// fn write_ppm_file(path : String, px : Bytes, w : Int, h : Int) -> Bool {
///   let ppm = pixels_ppm(px, w, h)
///   write_file(path, ppm)
/// }
/// ```
pub fn write_file(path : String, data : Bytes) -> Bool {
  write_file_ffi(path, data, data.length()) == 0
}

///|
/// Returns the command-line argument immediately after `name` (for example
/// `arg_value("--out")`), or `None` if `name` is absent or only appears as the
/// last argument.
///
/// Reads `@env.args()`, which includes the executable/program path at index `0`.
/// Scans `i` from `0` to `args.length() - 2` (`i < args.length() - 1`) for the
/// first exact, case-sensitive match `args[i] == name` and returns
/// `Some(args[i + 1])`:
///
/// - A trailing `name` at the final index (`args.length() - 1`) is never matched
///   by the loop, so `--out` with no following value yields `None` unless an
///   earlier non-trailing `--out` exists (in which case that earlier value wins).
/// - Only the first non-trailing occurrence is used; later duplicates are ignored.
/// - The value token is not validated — if the next argument is another flag
///   (for example `--out --headless`), it is still returned as `Some("--headless")`.
///
/// Pure read of process arguments (no file or environment mutation); allocates
/// the argument array via `@env.args()` on each call.
pub fn arg_value(name : String) -> String? {
  let args = @env.args()
  for i = 0; i < args.length() - 1; i = i + 1 {
    if args[i] == name {
      return Some(args[i + 1])
    }
  }
  None
}

///|
/// Returns `true` if flag `name` (for example `"--headless"`) is present anywhere
/// in the command-line arguments, `false` otherwise.
///
/// Scans all elements of `@env.args()` (`0` to `args.length() - 1`) for exact,
/// case-sensitive string equality. Unlike `arg_value`, a trailing occurrence as
/// the last argument does match, and no following value is required. Presence of
/// `name=value` combined forms is not checked unless you pass that exact string
/// (`has_flag("--size")` does not match `"--size=100"`). Pure query with no side
/// effects.
pub fn has_flag(name : String) -> Bool {
  let args = @env.args()
  for i = 0; i < args.length(); i = i + 1 {
    if args[i] == name {
      return true
    }
  }
  false
}

///|
/// Encodes `@kit.Raster` `r` as a binary PPM (P6) `Bytes` value (in memory only).
///
/// Reads `w = r.width()` and `h = r.height()`, fetches a copy of the pixel bytes
/// via `r.pixels()` (`Bytes?`) and delegates to `pixels_ppm(px, w, h)`. Pixel
/// input is therefore interpreted as row-major, 4 bytes per pixel in B, G, R, A
/// byte order with premultiplied alpha (`0xAARRGGBB` in little-endian words, as
/// produced by kit rasters with alpha kept via `r.set_alpha(true)`), composited
/// over `(29, 29, 29)` and emitted as opaque RGB rows after the
/// `"P6\n<w> <h>\n255\n"` header.
///
/// If `r.pixels()` returns `None`, `px` falls back to `b""` and `pixels_ppm` then
/// fills every pixel byte with `0x00` (producing an all-zero black pixel section
/// of length `w * h * 3`, not `None` and not `(29, 29, 29)`). Does not write any
/// file — pair with `write_file` or use `save_ppm` to save to disk. Returns a new
/// `Bytes` buffer; does not mutate `r`.
pub fn raster_ppm(r : @kit.Raster) -> Bytes {
  let w = r.width()
  let h = r.height()
  let px = match r.pixels() {
    Some(p) => p
    None => b""
  }
  pixels_ppm(px, w, h)
}

///|
/// Encodes premultiplied `0xAARRGGBB` pixels (row-major, `w * h * 4` bytes in
/// B, G, R, A byte order) as an opaque binary PPM (P6) `Bytes` over `(29, 29, 29)`.
///
/// Pure encoding function (allocates and returns `Bytes`, performs no file I/O):
///
/// - Header: ASCII `"P6\n<w> <h>\n255\n"` (P6 magic, space-separated decimal `w`
///   and `h`, maxval `255`, trailing newline; no comments), UTF-8 encoded with
///   `@utf8.encode`. `hb` bytes are copied verbatim at the start of the output.
/// - Pixel layout expected in `px`: `w * h` pixels in row-major order, 4 bytes
///   per pixel at `base = pix * 4` holding blue (`px[base]`), green (`px[base+1]`),
///   red (`px[base+2]`) and alpha (`px[base+3]`), with premultiplied color
///   channels. Output length is `header_len + w * h * 3` (for non-negative `w`,
///   `h`), with 3 bytes per pixel written in R, G, B order (RGB, not BGR).
/// - Alpha compositing: `a` (`0..255`) and premultiplied channel `c` are read as
///   `Int`; for each output channel `v` (`rr`, `g` or `bl`), computes
///   `(v + bg * inv / 255).clamp(min=0, max=255).to_byte()` where `bg = 29` and
///   `inv = 255 - a`, using integer division for `bg * inv / 255` (`29` times
///   inverse alpha divided by `255`, floored). Because `v` is premultiplied, it
///   is added directly without multiplying by `a` again, and output alpha is
///   implicitly `255` (opaque). `a = 255` leaves `v` unchanged; `a = 0` (with
///   premultiplied `v = 0`) yields `(29, 29, 29)`.
/// - Short `px` buffer: if `base + 3 >= px.length()` for pixel `pix` (including
///   an empty `px`), every output byte for that pixel is written as `b'\x00'`
///   (zero byte / black), not the `(29, 29, 29)` background color. Extra bytes in
///   `px` past `w * h * 4` are ignored.
///
/// Example (1x1 opaque red and 1x1 transparent pixel buffers):
/// ```mbt nocheck
/// let red_px = b"\x00\x00\xc8\xff"
/// let clear_px = b"\x00\x00\x00\x00"
/// let red_ppm = pixels_ppm(red_px, 1, 1)
/// let clear_ppm = pixels_ppm(clear_px, 1, 1)
/// let short_ppm = pixels_ppm(b"", 1, 1)
/// // Header "P6\n1 1\n255\n" is 11 bytes, so each result is 14 bytes long.
/// // red_ppm pixel bytes are [200, 0, 0] (R=200, G=0, B=0).
/// // clear_ppm pixel bytes are [29, 29, 29] (composited over dark background).
/// // short_ppm pixel bytes are [0, 0, 0] (short px yields zero bytes).
/// ignore(red_ppm)
/// ignore(clear_ppm)
/// ignore(short_ppm)
/// ```
pub fn pixels_ppm(px : Bytes, w : Int, h : Int) -> Bytes {
  let header = "P6\n" + w.to_string() + " " + h.to_string() + "\n255\n"
  let hb = @utf8.encode(header[:])
  let hlen = hb.length()
  Bytes::makei(hlen + w * h * 3, fn(i) {
    if i < hlen {
      hb[i]
    } else {
      let k = i - hlen
      let pix = k / 3
      let ch = k % 3
      let base = pix * 4
      if base + 3 >= px.length() {
        b'\x00'
      } else {
        let bl = px[base].to_int()
        let g = px[base + 1].to_int()
        let rr = px[base + 2].to_int()
        let a = px[base + 3].to_int()
        let bg = 29
        let inv = 255 - a
        let v = if ch == 0 {
          rr
        } else if ch == 1 {
          g
        } else {
          bl
        }
        (v + bg * inv / 255).clamp(min=0, max=255).to_byte()
      }
    }
  })
}

///|
/// Encodes `px` (`w` x `h` premultiplied B, G, R, A bytes) as PPM and writes it
/// to `--out` (or `default_path`); returns the chosen path.
///
/// Chooses `path = arg_value("--out").unwrap_or(default_path)` (so `--out FILE`
/// on the command line overrides `default_path`, while a trailing `--out` with no
/// value falls back to `default_path`), encodes via `pixels_ppm(px, w, h)` and
/// calls `write_file(path, ...)` synchronously. Parent directories are not
/// created by `write_file`.
///
/// The return value is always the chosen path string, not a success indicator:
/// `write_file`'s `Bool` result is explicitly discarded (`let _ = write_file(...)`),
/// so `save_pixels_ppm` returns `path` even when opening or writing the file
/// failed (for example missing parent directory or permission denied). If you
/// need to know whether the write succeeded, call
/// `write_file(path, pixels_ppm(px, w, h))` yourself and use its `Bool` result.
pub fn save_pixels_ppm(px : Bytes, w : Int, h : Int, default_path : String) -> String {
  let path = arg_value("--out").unwrap_or(default_path)
  let _ = write_file(path, pixels_ppm(px, w, h))
  path
}

///|
/// Encodes `r` as PPM via `raster_ppm` and writes it to `--out` (or `default_path`);
/// returns the chosen path.
///
/// Chooses `path = arg_value("--out").unwrap_or(default_path)` and calls
/// `write_file(path, raster_ppm(r))`, discarding `write_file`'s `Bool` result.
/// Like `save_pixels_ppm`, always returns the chosen path string even if the file
/// write failed, and never creates missing parent directories. Pass `default_path`
/// as a parameter so the fallback location is explicit at the call site.
///
/// Example (honors `--out` via `save_ppm`, or uses `write_file` when checking `Bool`):
/// ```mbt nocheck
/// fn save_frame_or_check(r : @kit.Raster, default_path : String) -> (String, Bool) {
///   if has_flag("--strict-write") {
///     let target = arg_value("--out").unwrap_or(default_path)
///     let ok = write_file(target, raster_ppm(r))
///     (target, ok)
///   } else {
///     let chosen = save_ppm(r, default_path)
///     (chosen, true)
///   }
/// }
/// ```
pub fn save_ppm(r : @kit.Raster, default_path : String) -> String {
  let path = arg_value("--out").unwrap_or(default_path)
  let _ = write_file(path, raster_ppm(r))
  path
}
