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
/// One sliding-window box blur pass (width `2 * radius + 1`, integer running
/// sums with edge replication) from `src` to `dst` over 4-byte pixels.
fn fx_box_pass_int(
  src : FixedArray[Int32],
  dst : FixedArray[Int32],
  w : Int32,
  h : Int32,
  radius : Int32,
  horizontal : Bool,
) -> Unit {
  if radius <= 0 {
    for i = 0; i < src.length(); i = i + 1 {
      dst[i] = src[i]
    }
    return
  }
  let size = radius * 2 + 1
  let half = size / 2
  if horizontal {
    for y = 0; y < h; y = y + 1 {
      let row = y * w * 4
      let mut sb = 0
      let mut sg = 0
      let mut sr = 0
      let mut sa = 0
      for k = 0 - radius; k <= radius; k = k + 1 {
        let mut sx = k
        if sx < 0 {
          sx = 0
        } else if sx >= w {
          sx = w - 1
        }
        let o = row + sx * 4
        sb += src[o]
        sg += src[o + 1]
        sr += src[o + 2]
        sa += src[o + 3]
      }
      for x = 0; x < w; x = x + 1 {
        let o = row + x * 4
        dst[o] = (sb + half) / size
        dst[o + 1] = (sg + half) / size
        dst[o + 2] = (sr + half) / size
        dst[o + 3] = (sa + half) / size
        let mut ax = x + radius + 1
        if ax >= w {
          ax = w - 1
        }
        let mut rx = x - radius
        if rx < 0 {
          rx = 0
        }
        let ao = row + ax * 4
        let ro = row + rx * 4
        sb = sb + src[ao] - src[ro]
        sg = sg + src[ao + 1] - src[ro + 1]
        sr = sr + src[ao + 2] - src[ro + 2]
        sa = sa + src[ao + 3] - src[ro + 3]
      }
    }
  } else {
    let stride = w * 4
    let cb : FixedArray[Int32] = FixedArray::make(w, 0)
    let cg : FixedArray[Int32] = FixedArray::make(w, 0)
    let cr : FixedArray[Int32] = FixedArray::make(w, 0)
    let ca : FixedArray[Int32] = FixedArray::make(w, 0)
    for y = 0 - radius; y <= radius; y = y + 1 {
      let mut sy = y
      if sy < 0 {
        sy = 0
      } else if sy >= h {
        sy = h - 1
      }
      let row = sy * stride
      for x = 0; x < w; x = x + 1 {
        let o = row + x * 4
        cb[x] += src[o]
        cg[x] += src[o + 1]
        cr[x] += src[o + 2]
        ca[x] += src[o + 3]
      }
    }
    for y = 0; y < h; y = y + 1 {
      let mut ay = y + radius + 1
      if ay >= h {
        ay = h - 1
      }
      let mut ry = y - radius
      if ry < 0 {
        ry = 0
      }
      let arow = ay * stride
      let rrow = ry * stride
      let drow = y * stride
      for x = 0; x < w; x = x + 1 {
        let o = x * 4
        dst[drow + o] = (cb[x] + half) / size
        dst[drow + o + 1] = (cg[x] + half) / size
        dst[drow + o + 2] = (cr[x] + half) / size
        dst[drow + o + 3] = (ca[x] + half) / size
        cb[x] = cb[x] + src[arow + o] - src[rrow + o]
        cg[x] = cg[x] + src[arow + o + 1] - src[rrow + o + 1]
        cr[x] = cr[x] + src[arow + o + 2] - src[rrow + o + 2]
        ca[x] = ca[x] + src[arow + o + 3] - src[rrow + o + 3]
      }
    }
  }
}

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
  let area = w.to_int64() * h.to_int64()
  let n = (area * 4L).to_double()
  let w_ideal = (12.0 * sigma * sigma / 3.0 + 1.0).sqrt()
  let mut wl = @math.floor(w_ideal).to_int()
  if wl % 2 == 0 {
    wl = wl - 1
  }
  if wl < 1 {
    wl = 1
  }
  let wu = wl + 2
  let m_ideal = (
      12.0 * sigma * sigma -
      3.0 * (wl * wl).to_double() -
      12.0 * wl.to_double() -
      9.0
    ) /
    (0.0 - 4.0 * wl.to_double() - 4.0)
  let mut m = (m_ideal + 0.5).to_int()
  m = m.clamp(min=0, max=3)
  let r0 = (if m >= 1 { wl } else { wu }) / 2
  let r1 = (if m >= 2 { wl } else { wu }) / 2
  let r2 = (if m >= 3 { wl } else { wu }) / 2
  let len = (area * 4L).to_int()
  let a : FixedArray[Int32] = FixedArray::make(len, 0)
  for i = 0; i < len; i = i + 1 {
    a[i] = buf[i].to_int()
  }
  let b : FixedArray[Int32] = FixedArray::make(len, 0)
  fx_box_pass_int(a, b, w, h, r0, true)
  fx_box_pass_int(b, a, w, h, r0, false)
  fx_box_pass_int(a, b, w, h, r1, true)
  fx_box_pass_int(b, a, w, h, r1, false)
  fx_box_pass_int(a, b, w, h, r2, true)
  fx_box_pass_int(b, a, w, h, r2, false)
  for i = 0; i < len; i = i + 1 {
    buf[i] = a[i].clamp(min=0, max=255).to_byte()
  }
}

///|
/// Applies `f(straight r, g, b, alpha)` to every pixel of a premultiplied
/// buffer and writes back premultiplied values.
fn fx_map_color(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  f : (Double, Double, Double, Double) -> (Double, Double, Double, Double),
) -> Unit {
  if !fx_area_valid(buf, w, h) {
    return
  }
  let n = (w.to_int64() * h.to_int64()).to_int()
  for i = 0; i < n; i = i + 1 {
    let o = i * 4
    let a = buf[o + 3].to_int().to_double() / 255.0
    if a > 0.0 {
      let sb = fx_clamp01(buf[o].to_int().to_double() / 255.0 / a)
      let sg = fx_clamp01(buf[o + 1].to_int().to_double() / 255.0 / a)
      let sr = fx_clamp01(buf[o + 2].to_int().to_double() / 255.0 / a)
      let (nr, ng, nb, na) = f(sr, sg, sb, a)
      let aa = fx_clamp01(na)
      buf[o] = fx_to_u8_round(fx_clamp01(nb) * aa * 255.0)
      buf[o + 1] = fx_to_u8_round(fx_clamp01(ng) * aa * 255.0)
      buf[o + 2] = fx_to_u8_round(fx_clamp01(nr) * aa * 255.0)
      buf[o + 3] = fx_to_u8_round(aa * 255.0)
    }
  }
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
      @style.Brightness(v) =>
        fx_map_color(buf, w, h, fn(
          sr : Double,
          sg : Double,
          sb : Double,
          sa : Double,
        ) -> (Double, Double, Double, Double) {
          (fx_clamp01(sr * v), fx_clamp01(sg * v), fx_clamp01(sb * v), sa)
        })
      @style.Contrast(v) =>
        fx_map_color(buf, w, h, fn(
          sr : Double,
          sg : Double,
          sb : Double,
          sa : Double,
        ) -> (Double, Double, Double, Double) {
          (
            fx_clamp01((sr - 0.5) * v + 0.5),
            fx_clamp01((sg - 0.5) * v + 0.5),
            fx_clamp01((sb - 0.5) * v + 0.5),
            sa,
          )
        })
      @style.Grayscale(amount) => {
        let k = fx_clamp01(amount)
        fx_map_color(buf, w, h, fn(
          sr : Double,
          sg : Double,
          sb : Double,
          sa : Double,
        ) -> (Double, Double, Double, Double) {
          let lum = 0.2126 * sr + 0.7152 * sg + 0.0722 * sb
          (
            fx_clamp01(sr + (lum - sr) * k),
            fx_clamp01(sg + (lum - sg) * k),
            fx_clamp01(sb + (lum - sb) * k),
            sa,
          )
        })
      }
      @style.Sepia(amount) => {
        let k = fx_clamp01(amount)
        fx_map_color(buf, w, h, fn(
          sr : Double,
          sg : Double,
          sb : Double,
          sa : Double,
        ) -> (Double, Double, Double, Double) {
          let r2 = 0.393 * sr + 0.769 * sg + 0.189 * sb
          let g2 = 0.349 * sr + 0.686 * sg + 0.168 * sb
          let b2 = 0.272 * sr + 0.534 * sg + 0.131 * sb
          (
            fx_clamp01(sr + (r2 - sr) * k),
            fx_clamp01(sg + (g2 - sg) * k),
            fx_clamp01(sb + (b2 - sb) * k),
            sa,
          )
        })
      }
      @style.Invert(amount) => {
        let k = fx_clamp01(amount)
        fx_map_color(buf, w, h, fn(
          sr : Double,
          sg : Double,
          sb : Double,
          sa : Double,
        ) -> (Double, Double, Double, Double) {
          (
            fx_clamp01(sr + (1.0 - sr - sr) * k),
            fx_clamp01(sg + (1.0 - sg - sg) * k),
            fx_clamp01(sb + (1.0 - sb - sb) * k),
            sa,
          )
        })
      }
      @style.Saturate(v) =>
        fx_map_color(buf, w, h, fn(
          sr : Double,
          sg : Double,
          sb : Double,
          sa : Double,
        ) -> (Double, Double, Double, Double) {
          let r2 = (0.213 + 0.787 * v) * sr +
            (0.715 - 0.715 * v) * sg +
            (0.072 - 0.072 * v) * sb
          let g2 = (0.213 - 0.213 * v) * sr +
            (0.715 + 0.285 * v) * sg +
            (0.072 - 0.072 * v) * sb
          let b2 = (0.213 - 0.213 * v) * sr +
            (0.715 - 0.715 * v) * sg +
            (0.072 + 0.928 * v) * sb
          (fx_clamp01(r2), fx_clamp01(g2), fx_clamp01(b2), sa)
        })
      @style.HueRotate(deg) => {
        let rad = deg * @math.PI / 180.0
        let c = @math.cos(rad)
        let s = @math.sin(rad)
        let m00 = 0.213 + c * 0.787 - s * 0.213
        let m01 = 0.715 - c * 0.715 - s * 0.715
        let m02 = 0.072 - c * 0.072 + s * 0.928
        let m10 = 0.213 - c * 0.213 + s * 0.143
        let m11 = 0.715 + c * 0.285 + s * 0.140
        let m12 = 0.072 - c * 0.072 - s * 0.283
        let m20 = 0.213 - c * 0.213 - s * 0.787
        let m21 = 0.715 - c * 0.715 + s * 0.715
        let m22 = 0.072 + c * 0.928 + s * 0.072
        fx_map_color(buf, w, h, fn(
          sr : Double,
          sg : Double,
          sb : Double,
          sa : Double,
        ) -> (Double, Double, Double, Double) {
          (
            fx_clamp01(m00 * sr + m01 * sg + m02 * sb),
            fx_clamp01(m10 * sr + m11 * sg + m12 * sb),
            fx_clamp01(m20 * sr + m21 * sg + m22 * sb),
            sa,
          )
        })
      }
      @style.Opacity(v) =>
        fx_map_color(buf, w, h, fn(
          sr : Double,
          sg : Double,
          sb : Double,
          sa : Double,
        ) -> (Double, Double, Double, Double) {
          (sr, sg, sb, sa * fx_clamp01(v))
        })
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
