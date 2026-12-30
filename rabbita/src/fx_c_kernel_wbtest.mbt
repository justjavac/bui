// Bit-exact parity tests for the C blur / colour-filter kernels against pure
// MoonBit reference ports of the original paint_fx implementations.

fn ref_clamp01(v : Double) -> Double {
  if v < 0.0 { 0.0 } else if v > 1.0 { 1.0 } else { v }
}

fn ref_u8(v : Double) -> Byte {
  let c = if v < 0.0 { 0.0 } else if v > 255.0 { 255.0 } else { v }
  (c + 0.5).to_int().clamp(min=0, max=255).to_byte()
}

fn ref_box_pass(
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
        if sx < 0 { sx = 0 } else if sx >= w { sx = w - 1 }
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
        if ax >= w { ax = w - 1 }
        let mut rx = x - radius
        if rx < 0 { rx = 0 }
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
      if sy < 0 { sy = 0 } else if sy >= h { sy = h - 1 }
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
      if ay >= h { ay = h - 1 }
      let mut ry = y - radius
      if ry < 0 { ry = 0 }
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

fn ref_blur(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  sigma : Double,
) -> Unit {
  if sigma <= 0.0 || !fx_area_valid(buf, w, h) {
    return
  }
  let area = w.to_int64() * h.to_int64()
  let w_ideal = (12.0 * sigma * sigma / 3.0 + 1.0).sqrt()
  let mut wl = @math.floor(w_ideal).to_int()
  if wl % 2 == 0 { wl = wl - 1 }
  if wl < 1 { wl = 1 }
  let wu = wl + 2
  let m_ideal = (
      12.0 * sigma * sigma -
      3.0 * (wl * wl).to_double() -
      12.0 * wl.to_double() -
      9.0
    ) / (0.0 - 4.0 * wl.to_double() - 4.0)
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
  ref_box_pass(a, b, w, h, r0, true)
  ref_box_pass(b, a, w, h, r0, false)
  ref_box_pass(a, b, w, h, r1, true)
  ref_box_pass(b, a, w, h, r1, false)
  ref_box_pass(a, b, w, h, r2, true)
  ref_box_pass(b, a, w, h, r2, false)
  for i = 0; i < len; i = i + 1 {
    buf[i] = a[i].clamp(min=0, max=255).to_byte()
  }
}

fn ref_map_color(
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
      let sb = ref_clamp01(buf[o].to_int().to_double() / 255.0 / a)
      let sg = ref_clamp01(buf[o + 1].to_int().to_double() / 255.0 / a)
      let sr = ref_clamp01(buf[o + 2].to_int().to_double() / 255.0 / a)
      let (nr, ng, nb, na) = f(sr, sg, sb, a)
      let aa = ref_clamp01(na)
      buf[o] = ref_u8(ref_clamp01(nb) * aa * 255.0)
      buf[o + 1] = ref_u8(ref_clamp01(ng) * aa * 255.0)
      buf[o + 2] = ref_u8(ref_clamp01(nr) * aa * 255.0)
      buf[o + 3] = ref_u8(aa * 255.0)
    }
  }
}

fn ref_apply_one(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  f : @style.Filter,
) -> Unit {
  match f {
    @style.Blur(r) => ref_blur(buf, w, h, r)
    @style.Brightness(v) =>
      ref_map_color(buf, w, h, fn(sr, sg, sb, sa) { (sr * v, sg * v, sb * v, sa) })
    @style.Contrast(v) =>
      ref_map_color(buf, w, h, fn(sr, sg, sb, sa) {
        ((sr - 0.5) * v + 0.5, (sg - 0.5) * v + 0.5, (sb - 0.5) * v + 0.5, sa)
      })
    @style.Grayscale(amount) => {
      let k = ref_clamp01(amount)
      ref_map_color(buf, w, h, fn(sr, sg, sb, sa) {
        let lum = 0.2126 * sr + 0.7152 * sg + 0.0722 * sb
        (sr + (lum - sr) * k, sg + (lum - sg) * k, sb + (lum - sb) * k, sa)
      })
    }
    @style.Sepia(amount) => {
      let k = ref_clamp01(amount)
      ref_map_color(buf, w, h, fn(sr, sg, sb, sa) {
        let r2 = 0.393 * sr + 0.769 * sg + 0.189 * sb
        let g2 = 0.349 * sr + 0.686 * sg + 0.168 * sb
        let b2 = 0.272 * sr + 0.534 * sg + 0.131 * sb
        (sr + (r2 - sr) * k, sg + (g2 - sg) * k, sb + (b2 - sb) * k, sa)
      })
    }
    @style.Invert(amount) => {
      let k = ref_clamp01(amount)
      ref_map_color(buf, w, h, fn(sr, sg, sb, sa) {
        (sr + (1.0 - sr - sr) * k, sg + (1.0 - sg - sg) * k, sb + (1.0 - sb - sb) * k, sa)
      })
    }
    @style.Saturate(v) =>
      ref_map_color(buf, w, h, fn(sr, sg, sb, sa) {
        let r2 = (0.213 + 0.787 * v) * sr + (0.715 - 0.715 * v) * sg + (0.072 - 0.072 * v) * sb
        let g2 = (0.213 - 0.213 * v) * sr + (0.715 + 0.285 * v) * sg + (0.072 - 0.072 * v) * sb
        let b2 = (0.213 - 0.213 * v) * sr + (0.715 - 0.715 * v) * sg + (0.072 + 0.928 * v) * sb
        (r2, g2, b2, sa)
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
      ref_map_color(buf, w, h, fn(sr, sg, sb, sa) {
        (m00 * sr + m01 * sg + m02 * sb, m10 * sr + m11 * sg + m12 * sb, m20 * sr + m21 * sg + m22 * sb, sa)
      })
    }
    @style.Opacity(v) =>
      ref_map_color(buf, w, h, fn(sr, sg, sb, sa) { (sr, sg, sb, sa * ref_clamp01(v)) })
    @style.DropShadow(_) => ()
  }
}

fn ref_run_chain(buf : FixedArray[Byte], w : Int32, h : Int32, fs : Array[@style.Filter]) -> Unit {
  for f in fs {
    ref_apply_one(buf, w, h, f)
  }
}

fn make_fx_buf(w : Int, h : Int, seed : Int) -> FixedArray[Byte] {
  let n = w * h * 4
  let buf : FixedArray[Byte] = FixedArray::make(n, b'\x00')
  let mut s = seed
  for i = 0; i < n; i = i + 1 {
    s = s * 1103515245 + 12345
    buf[i] = ((s >> 16) & 255).to_byte()
  }
  buf
}

fn assert_bytes_eq(a : FixedArray[Byte], b : FixedArray[Byte], label : String) -> Unit raise Error {
  assert_eq(a.length(), b.length())
  for i = 0; i < a.length(); i = i + 1 {
    if a[i] != b[i] {
      fail("pixel mismatch at byte " + i.to_string() + " in " + label + ": got " + a[i].to_int().to_string() + " want " + b[i].to_int().to_string())
    }
  }
}

test "C blur kernel is byte-identical to MoonBit reference" {
  let sizes : Array[(Int, Int)] = [(1, 1), (2, 3), (7, 5), (33, 17), (64, 64), (128, 90), (211, 137)]
  let sigmas : Array[Double] = [0.0, 0.3, 0.8, 1.5, 2.7, 3.0, 7.0, 18.0]
  let mut seed = 12345
  for pair in sizes {
    let (w, h) = pair
    for sigma in sigmas {
      seed = seed + 17
      let a = make_fx_buf(w, h, seed)
      let b = a.copy()
      fx_blur_in_place(a, w, h, sigma)
      ref_blur(b, w, h, sigma)
      assert_bytes_eq(a, b, "blur " + w.to_string() + "x" + h.to_string() + " sigma=" + sigma.to_string())
    }
  }
}

test "C colour filter kernels are byte-identical to MoonBit reference" {
  let filters : Array[@style.Filter] = [
    @style.Brightness(0.52),
    @style.Brightness(1.8),
    @style.Contrast(1.35),
    @style.Contrast(0.4),
    @style.Grayscale(0.7),
    @style.Grayscale(1.4),
    @style.Sepia(0.6),
    @style.Sepia(1.5),
    @style.Invert(0.5),
    @style.Invert(1.3),
    @style.Saturate(1.2),
    @style.Saturate(0.2),
    @style.HueRotate(45.0),
    @style.HueRotate(-137.0),
    @style.Opacity(0.37),
    @style.Opacity(1.4),
  ]
  let mut seed = 777
  for f in filters {
    for dims in [(1, 1), (5, 3), (41, 29), (160, 91)] {
      seed = seed + 31
      let (w, h) = dims
      let a = make_fx_buf(w, h, seed)
      let b = a.copy()
      apply_filters(a, w, h, [f])
      ref_run_chain(b, w, h, [f])
      assert_bytes_eq(a, b, "single filter chain")
    }
  }
  let chains : Array[Array[@style.Filter]] = [
    [@style.Blur(3.0), @style.Brightness(0.52), @style.Saturate(1.2)],
    [@style.Contrast(1.2), @style.Blur(6.0), @style.Opacity(0.8), @style.HueRotate(33.0), @style.Grayscale(0.4)],
    [@style.Blur(10.0), @style.Blur(2.0), @style.Invert(0.3), @style.Sepia(0.5), @style.Brightness(1.1)],
  ]
  for chain in chains {
    for dims in [(120, 80), (333, 211)] {
      seed = seed + 97
      let (w, h) = dims
      let a = make_fx_buf(w, h, seed)
      let b = a.copy()
      apply_filters(a, w, h, chain)
      ref_run_chain(b, w, h, chain)
      assert_bytes_eq(a, b, "multi filter chain")
    }
  }
}

fn ref_comp_normal_hmap(
  raster : @kit.Raster,
  src : FixedArray[Byte],
  sw : Int32,
  sh : Int32,
  hmap : @style.Homography,
  dmg : (Int32, Int32, Int32, Int32)?,
) -> Unit {
  let inv = match hmap.invert() {
    Some(m) => m
    None => return
  }
  let c0 = hmap.apply(0.0, 0.0)
  let c1 = hmap.apply(sw.to_double(), 0.0)
  let c2 = hmap.apply(sw.to_double(), sh.to_double())
  let c3 = hmap.apply(0.0, sh.to_double())
  match (c0, c1, c2, c3) {
    (Some(p0), Some(p1), Some(p2), Some(p3)) => {
      let w0 = hmap.g * 0.0 + hmap.h * 0.0 + hmap.i
      let w1 = hmap.g * sw.to_double() + hmap.i
      let w2 = hmap.g * sw.to_double() + hmap.h * sh.to_double() + hmap.i
      let w3 = hmap.h * sh.to_double() + hmap.i
      if w0 <= 0.0001 || w1 <= 0.0001 || w2 <= 0.0001 || w3 <= 0.0001 {
        return
      }
      let mut minx = p0.0
      let mut maxx = p0.0
      let mut miny = p0.1
      let mut maxy = p0.1
      let pts = [p1, p2, p3]
      for k = 0; k < 3; k = k + 1 {
        if pts[k].0 < minx {
          minx = pts[k].0
        }
        if pts[k].0 > maxx {
          maxx = pts[k].0
        }
        if pts[k].1 < miny {
          miny = pts[k].1
        }
        if pts[k].1 > maxy {
          maxy = pts[k].1
        }
      }
      let rw = raster.width()
      let rh = raster.height()
      let bx0 = fx_floor_int(minx)
      let by0 = fx_floor_int(miny)
      let bx1 = fx_ceil_int(maxx)
      let by1 = fx_ceil_int(maxy)
      let mut x0 = if bx0 < 0 { 0 } else { bx0 }
      let mut y0 = if by0 < 0 { 0 } else { by0 }
      let mut x1 = if bx1 > rw { rw } else { bx1 }
      let mut y1 = if by1 > rh { rh } else { by1 }
      match dmg {
        Some(d) => {
          if d.0 > x0 {
            x0 = d.0
          }
          if d.1 > y0 {
            y0 = d.1
          }
          if d.0 + d.2 < x1 {
            x1 = d.0 + d.2
          }
          if d.1 + d.3 < y1 {
            y1 = d.1 + d.3
          }
        }
        None => ()
      }
      let dw = x1 - x0
      let dh = y1 - y0
      if dw <= 0 || dh <= 0 {
        return
      }
      let zb : Byte = 0
      let out : FixedArray[Byte] = FixedArray::make(dw * dh * 4, zb)
      let acc : FixedArray[Double] = FixedArray::make(4, 0.0)
      for j = 0; j < dh; j = j + 1 {
        let gy = (y0 + j).to_double() + 0.5
        for i = 0; i < dw; i = i + 1 {
          let gxx = (x0 + i).to_double() + 0.5
          match inv.apply(gxx, gy) {
            None => ()
            Some((sx, sy)) => {
              acc[0] = 0.0
              acc[1] = 0.0
              acc[2] = 0.0
              acc[3] = 0.0
              fx_accum_bilinear(src, sw, sh, sx - 0.5, sy - 0.5, acc)
              let o = (j * dw + i) * 4
              if acc[3] > 0.0 {
                out[o] = fx_to_u8_round(acc[0])
                out[o + 1] = fx_to_u8_round(acc[1])
                out[o + 2] = fx_to_u8_round(acc[2])
                out[o + 3] = fx_to_u8_round(acc[3])
              }
            }
          }
        }
      }
      raster.image(x0.to_double(), y0.to_double(), dw.to_double(), dh.to_double(), fx_bytes(out), dw, dh)
    }
    _ => ()
  }
}

test "C normal homography composite matches MoonBit reference byte for byte" {
  let sw : Int32 = 64
  let sh : Int32 = 48
  let zb : Byte = 0
  let src = FixedArray::make((sw * sh * 4).to_int(), zb)
  let mut seed = 12345
  for i = 0; i < sw * sh; i = i + 1 {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff
    let a = seed % 256
    src[i * 4] = (seed >> 8).to_byte()
    src[i * 4 + 1] = ((seed >> 16) % 256).to_byte()
    src[i * 4 + 2] = ((seed >> 24) & 0xff).to_byte()
    src[i * 4 + 3] = a.to_byte()
  }
  let hmaps : Array[@style.Homography] = [
    { a: 1.0, b: 0.0, c: 17.3, d: 0.0, e: 1.0, f: -9.6, g: 0.0, h: 0.0, i: 1.0 },
    { a: 1.031, b: 0.0, c: 21.2, d: 0.0, e: 1.028, f: 14.7, g: 0.0, h: 0.0, i: 1.0 },
    { a: 0.984, b: -0.173, c: 33.1, d: 0.173, e: 0.984, f: -5.4, g: 0.0, h: 0.0, i: 1.0 },
    { a: 0.91, b: 0.11, c: 120.5, d: -0.08, e: 1.12, f: -40.3, g: 0.002, h: -0.003, i: 1.0 },
    { a: -1.0, b: 0.0, c: 90.0, d: 0.0, e: -1.0, f: 80.0, g: 0.0, h: 0.0, i: 1.0 },
    { a: 0.0, b: 0.0, c: 5.0, d: 0.0, e: 0.0, f: 5.0, g: 0.0, h: 0.0, i: 1.0 },
    { a: 1.2, b: 0.0, c: -300.0, d: 0.0, e: 1.2, f: -200.0, g: 0.0, h: 0.0, i: 1.0 },
  ]
  let dmgs : Array[(Int32, Int32, Int32, Int32)?] = [
    None,
    Some((10, 12, 60, 50)),
    Some((0, 0, 33, 200)),
  ]
  for hm in hmaps {
    for d in dmgs {
      for alpha in [false, true] {
        let r_c = @kit.Raster::new(160, 120).unwrap()
        let r_ref = @kit.Raster::new(160, 120).unwrap()
        r_c.set_alpha(alpha)
        r_ref.set_alpha(alpha)
        r_c.clear(0, 0, 160, 120)
        r_ref.clear(0, 0, 160, 120)
        let bg : @kit.Rgba = { r: 0.23, g: 0.41, b: 0.67, a: 1.0 }
        r_c.fill_rect(0.0, 0.0, 160.0, 120.0, bg)
        r_ref.fill_rect(0.0, 0.0, 160.0, 120.0, bg)
        let inv = hm.invert()
        match inv {
          Some(iv) => {
            let m = normal_comp_params(hm, iv, true, d)
            let src_b = fx_bytes(src)
            let got_c = ui_composite_normal_c_ffi(r_c.raw(), r_c.raw(), src_b, sw, sh, m)
            assert_true(got_c != 0)
          }
          None => ()
        }
        ref_comp_normal_hmap(r_ref, src, sw, sh, hm, d)
        let pc = r_c.pixels().unwrap()
        let pr = r_ref.pixels().unwrap()
        if pc != pr {
          fail("C homography composite differs from reference")
        }
        let _ = r_c.free()
        let _ = r_ref.free()
      }
    }
  }
  // Also test direct offscreen-raster pixel source path (src_is_bytes = 0)
  let off = @kit.Raster::new(sw, sh).unwrap()
  off.set_alpha(true)
  let bg2 : @kit.Rgba = { r: 0.4, g: 0.2, b: 0.6, a: 0.8 }
  off.fill_rect(0.0, 0.0, sw.to_double(), sh.to_double(), bg2)
  let src_bytes = off.pixels().unwrap()
  let src_fixed = src_bytes.to_fixedarray()
  let hm : @style.Homography = { a: 1.05, b: 0.12, c: 13.4, d: -0.09, e: 0.97, f: 22.1, g: 0.0, h: 0.0, i: 1.0 }
  let iv = hm.invert().unwrap()
  let r_c = @kit.Raster::new(160, 120).unwrap()
  let r_ref = @kit.Raster::new(160, 120).unwrap()
  r_c.set_alpha(true)
  r_ref.set_alpha(true)
  r_c.clear(0, 0, 160, 120)
  r_ref.clear(0, 0, 160, 120)
  let m = normal_comp_params(hm, iv, false, Some((20, 20, 80, 60)))
  let _ = ui_composite_normal_c_ffi(off.raw(), r_c.raw(), b"", sw, sh, m)
  ref_comp_normal_hmap(r_ref, src_fixed, sw, sh, hm, Some((20, 20, 80, 60)))
  if r_c.pixels().unwrap() != r_ref.pixels().unwrap() {
    fail("C homography composite from raster pixels differs from reference")
  }
  let _ = off.free()
  let _ = r_c.free()
  let _ = r_ref.free()
}
