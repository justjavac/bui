// Shared helpers for the @kit examples: a file writer (native stub) and
// PPM encoding of a rendered raster.

///|
#borrow(path, data)
extern "c" fn write_file_ffi(path : String, data : Bytes, len : Int) -> Int = "mb_ex_write_file"

///|
/// Writes `data` to `path`; `true` on success.
pub fn write_file(path : String, data : Bytes) -> Bool {
  write_file_ffi(path, data, data.length()) == 0
}

///|
/// Returns the command-line argument right after `name` (e.g. `arg_value("--out")`), or `None` if absent or trailing.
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
/// Whether a flag (e.g. `--headless`) is present.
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
/// Encodes a raster as a binary PPM (P6): premultiplied `0xAARRGGBB` pixels
/// over the dark theme background are composited and written as RGB rows.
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
/// Encodes premultiplied `0xAARRGGBB` pixels (row-major, `w * h * 4` bytes in B,G,R,A
/// order) as an opaque binary PPM (P6), compositing alpha over `(29, 29, 29)`.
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
/// Encodes `px` (`w` x `h` B,G,R,A bytes) as PPM and writes it to `--out` (or `default_path`); returns the chosen path.
pub fn save_pixels_ppm(px : Bytes, w : Int, h : Int, default_path : String) -> String {
  let path = arg_value("--out").unwrap_or(default_path)
  let _ = write_file(path, pixels_ppm(px, w, h))
  path
}

///|
/// Encodes `r` as PPM and writes it to `--out` (or `default_path`); returns the chosen path.
pub fn save_ppm(r : @kit.Raster, default_path : String) -> String {
  let path = arg_value("--out").unwrap_or(default_path)
  let _ = write_file(path, raster_ppm(r))
  path
}
