// Software post-processing for the paint runtime: offscreen layer helpers,
// CSS filters (colour matrices, Gaussian blur, drop shadow) and transformed
// compositing (inverse-mapped bilinear sampling of premultiplied layers).
//
// Layer pixel layout matches the kit raster with alpha kept: bytes are
// B, G, R, A (premultiplied) for one pixel, rows top-down.

///|
/// Maximum pixel count of an offscreen filter/shadow layer (~128 MiB RGBA).
/// Keeps `w * h * 4` well within Int32 range and bounds temporary buffers.
const MAX_FX_PIXELS : Int64 = 33554432L

///|
fn fx_area_valid(buf : FixedArray[Byte], w : Int32, h : Int32) -> Bool {
  if w <= 0 || h <= 0 {
    return false
  }
  let area = w.to_int64() * h.to_int64()
  area > 0L && area <= MAX_FX_PIXELS && area * 4L <= buf.length().to_int64()
}

///|
fn fx_clamp(v : Double, lo : Double, hi : Double) -> Double {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
fn fx_clamp01(v : Double) -> Double {
  fx_clamp(v, 0.0, 1.0)
}

///|
fn fx_to_u8_round(v : Double) -> Byte {
  (fx_clamp(v, 0.0, 255.0) + 0.5).to_int().clamp(min=0, max=255).to_byte()
}

///|
fn fx_floor_int(v : Double) -> Int32 {
  let t = v.to_int()
  if v < t.to_double() {
    t - 1
  } else {
    t
  }
}

///|
fn fx_ceil_int(v : Double) -> Int32 {
  let t = v.to_int()
  if v > t.to_double() {
    t + 1
  } else {
    t
  }
}

///|
fn fx_round_int(v : Double) -> Int32 {
  if v >= 0.0 {
    (v + 0.5).to_int()
  } else {
    (v - 0.5).to_int()
  }
}

///|
fn fx_bytes(arr : FixedArray[Byte]) -> Bytes {
  // All call sites hand ownership to `raster.image` (or `Session::pixels` return)
  // and never mutate `arr` afterwards; `FixedArray[Byte]` and `Bytes` share the
  // exact runtime representation (same primitive `Bytes::makei` uses), so this
  // is an O(1) view conversion instead of a per-byte closure copy.
  FixedArray::unsafe_reinterpret_as_bytes(arr)
}

///|
/// Extra margin around an element box so blur filters and drop shadows are
/// not cropped by the offscreen layer bounds.
fn filter_pad(filters : Array[@style.Filter]) -> Double {
  let mut pad = 0.0
  for i = 0; i < filters.length(); i = i + 1 {
    let p = match filters[i] {
      @style.Blur(r) => if r > 0.0 { @math.ceil(r * 3.0) + 1.0 } else { 0.0 }
      @style.DropShadow(sh) => {
        let b = if sh.blur > 0.0 {
          @math.ceil(sh.blur * 3.0) + 1.0
        } else {
          0.0
        }
        let sx = sh.x.abs()
        let sy = sh.y.abs()
        let off = if sx > sy { sx } else { sy }
        off + b + (if sh.spread > 0.0 { sh.spread } else { 0.0 })
      }
      _ => 0.0
    }
    if p > pad {
      pad = p
    }
  }
  pad
}

///|
#borrow(buf)
extern "c" fn ui_blur_c_ffi(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  sigma : Double,
) -> Unit = "mb_ui_blur_in_place"

#borrow(buf, m)
extern "c" fn ui_color_filter_c_ffi(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  kind : Int,
  v : Double,
  m : FixedArray[Double],
) -> Unit = "mb_ui_color_filter"

let g_unused_color_mat : FixedArray[Double] = FixedArray::make(9, 0.0)

///|
/// Separable Gaussian blur (standard deviation `sigma`) over premultiplied
/// pixels, computed with three box-blur passes using Kovesi's box widths (the
/// same Gaussian approximation Skia uses for CSS blur) and integer running
/// sums. O(w * h) independent of `sigma`; out-of-bounds taps replicate the
/// edge pixel. Deterministic integer math across platforms.
fn fx_blur_in_place(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  sigma : Double,
) -> Unit {
  if sigma <= 0.0 || !fx_area_valid(buf, w, h) {
    return
  }
  ui_blur_c_ffi(buf, w, h, sigma)
}

///|
/// Source-over `src` onto `sh` in place (both premultiplied RGBA).
fn fx_over_onto(
  sh : FixedArray[Byte],
  so : Int32,
  src : FixedArray[Byte],
) -> Unit {
  let sa = src[so + 3].to_int().to_double() / 255.0
  if sa <= 0.0 {
    return
  }
  let inv = 1.0 - sa
  let db = sh[so].to_int().to_double()
  let dg = sh[so + 1].to_int().to_double()
  let dr = sh[so + 2].to_int().to_double()
  let da = sh[so + 3].to_int().to_double()
  let sb = src[so].to_int().to_double()
  let sg = src[so + 1].to_int().to_double()
  let sr = src[so + 2].to_int().to_double()
  sh[so] = fx_to_u8_round(sb + db * inv)
  sh[so + 1] = fx_to_u8_round(sg + dg * inv)
  sh[so + 2] = fx_to_u8_round(sr + dr * inv)
  sh[so + 3] = fx_to_u8_round(sa * 255.0 + da * inv)
}

///|
/// CSS `drop-shadow(...)` filter: the alpha mask of the current layer is
/// shifted by `(x, y)`, tinted with the shadow colour, blurred by `blur`,
/// and composited underneath the layer.
fn fx_drop_shadow_in_place(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  sh : @style.Shadow,
) -> Unit {
  if !fx_area_valid(buf, w, h) {
    return
  }
  let area = (w.to_int64() * h.to_int64()).to_int()
  let n = area * 4
  let shadow : FixedArray[Byte] = FixedArray::make(n, b'\x00')
  let dx = fx_round_int(sh.x)
  let dy = fx_round_int(sh.y)
  let ca = fx_clamp01(sh.color.a)
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let o = (y * w + x) * 4
      let a = buf[o + 3].to_int().to_double() / 255.0
      if a > 0.0 {
        let tx = x + dx
        let ty = y + dy
        if tx >= 0 && tx < w && ty >= 0 && ty < h {
          let to = (ty * w + tx) * 4
          let sa = a * ca
          shadow[to] = fx_to_u8_round(sh.color.b.to_double() * sa)
          shadow[to + 1] = fx_to_u8_round(sh.color.g.to_double() * sa)
          shadow[to + 2] = fx_to_u8_round(sh.color.r.to_double() * sa)
          shadow[to + 3] = fx_to_u8_round(255.0 * sa)
        }
      }
    }
  }
  if sh.blur > 0.0 {
    fx_blur_in_place(shadow, w, h, sh.blur)
  }
  for i = 0; i < area; i = i + 1 {
    fx_over_onto(shadow, i * 4, buf)
  }
  for i = 0; i < n; i = i + 1 {
    buf[i] = shadow[i]
  }
}

///|
/// Runs a `filter` list in order over a premultiplied layer buffer.
fn apply_filters(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  filters : Array[@style.Filter],
) -> Unit {
  for i = 0; i < filters.length(); i = i + 1 {
    match filters[i] {
      @style.Blur(r) => fx_blur_in_place(buf, w, h, r)
      @style.Brightness(v) => ui_color_filter_c_ffi(buf, w, h, 0, v, g_unused_color_mat)
      @style.Contrast(v) => ui_color_filter_c_ffi(buf, w, h, 1, v, g_unused_color_mat)
      @style.Grayscale(amount) => ui_color_filter_c_ffi(buf, w, h, 2, amount, g_unused_color_mat)
      @style.Sepia(amount) => ui_color_filter_c_ffi(buf, w, h, 3, amount, g_unused_color_mat)
      @style.Invert(amount) => ui_color_filter_c_ffi(buf, w, h, 4, amount, g_unused_color_mat)
      @style.Saturate(v) => ui_color_filter_c_ffi(buf, w, h, 5, v, g_unused_color_mat)
      @style.HueRotate(deg) => {
        let rad = deg * @math.PI / 180.0
        let c = @math.cos(rad)
        let s = @math.sin(rad)
        let m = FixedArray::make(9, 0.0)
        m[0] = 0.213 + c * 0.787 - s * 0.213
        m[1] = 0.715 - c * 0.715 - s * 0.715
        m[2] = 0.072 - c * 0.072 + s * 0.928
        m[3] = 0.213 - c * 0.213 + s * 0.143
        m[4] = 0.715 + c * 0.285 + s * 0.140
        m[5] = 0.072 - c * 0.072 - s * 0.283
        m[6] = 0.213 - c * 0.213 - s * 0.787
        m[7] = 0.715 - c * 0.715 + s * 0.715
        m[8] = 0.072 + c * 0.928 + s * 0.072
        ui_color_filter_c_ffi(buf, w, h, 6, deg, m)
      }
      @style.Opacity(v) => ui_color_filter_c_ffi(buf, w, h, 7, v, g_unused_color_mat)
      @style.DropShadow(sh) => fx_drop_shadow_in_place(buf, w, h, sh)
    }
  }
}

///|
fn fx_tap(
  src : FixedArray[Byte],
  w : Int32,
  h : Int32,
  x : Int32,
  y : Int32,
  wt : Double,
  acc : FixedArray[Double],
) -> Unit {
  if x >= 0 && x < w && y >= 0 && y < h {
    let o = (y * w + x) * 4
    for k = 0; k < 4; k = k + 1 {
      acc[k] = acc[k] + src[o + k].to_int().to_double() * wt
    }
  }
}
