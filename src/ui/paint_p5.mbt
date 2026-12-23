// P5 paint helpers: per-corner rounded-rect masks, clip-path shapes, shaped
// background/border fills (including radial gradients), backdrop filters,
// mix-blend-mode compositing and projective (3D/perspective) layer sampling.

// ---- geometry / masks -------------------------------------------------------

///|
fn fx_min2(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn fx_max2(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// Anti-aliased coverage in `[0, 1]` of a rounded rectangle with per-corner
/// radii, evaluated at pixel centre `(px, py)`.
fn fx_round_rect_cov(
  px : Double,
  py : Double,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  c : @style.Corners,
) -> Double {
  if w <= 0.0 || h <= 0.0 {
    return 0.0
  }
  if px < x - 1.0 || py < y - 1.0 || px > x + w + 1.0 || py > y + h + 1.0 {
    return 0.0
  }
  let lx = px - x
  let ly = py - y
  let maxr = fx_min2(w, h) / 2.0
  let left = lx < w / 2.0
  let top = ly < h / 2.0
  let r0 = if left {
    if top {
      c.top_left
    } else {
      c.bottom_left
    }
  } else if top {
    c.top_right
  } else {
    c.bottom_right
  }
  let r = if r0 > maxr { maxr } else if r0 < 0.0 { 0.0 } else { r0 }
  let u = if left { lx } else { w - lx }
  let v = if top { ly } else { h - ly }
  let sdf = if r > 0.0 && u < r && v < r {
    let du = r - u
    let dv = r - v
    @math.hypot(du, dv) - r
  } else {
    0.0 - fx_min2(u, v)
  }
  fx_clamp01(0.5 - sdf)
}

///|
fn fx_clip_inset_cov(
  lx : Double,
  ly : Double,
  w : Double,
  h : Double,
  top : Double,
  right : Double,
  bottom : Double,
  left : Double,
  round : Double,
) -> Double {
  let iw = w - left - right
  let ih = h - top - bottom
  if iw <= 0.0 || ih <= 0.0 {
    return 0.0
  }
  let r = if round > 0.0 { round } else { 0.0 }
  fx_round_rect_cov(lx, ly, left, top, iw, ih, @style.Corners::all(r))
}

///|
fn fx_clip_ellipse_cov(
  lx : Double,
  ly : Double,
  cx : Double,
  cy : Double,
  rx : Double,
  ry : Double,
) -> Double {
  if rx <= 0.0 || ry <= 0.0 {
    return 0.0
  }
  let dx = (lx - cx) / rx
  let dy = (ly - cy) / ry
  let f = @math.hypot(dx, dy)
  let scale = fx_min2(rx, ry)
  fx_clamp01(0.5 - (f - 1.0) * scale)
}

///|
fn fx_polygon_inside(
  pts : Array[(Double, Double)],
  lx : Double,
  ly : Double,
) -> Bool {
  let n = pts.length()
  if n < 3 {
    return false
  }
  let mut inside = false
  let mut j = n - 1
  for i = 0; i < n; i = i + 1 {
    let xi = pts[i].0
    let yi = pts[i].1
    let xj = pts[j].0
    let yj = pts[j].1
    let cross = (yi > ly) != (yj > ly)
    if cross {
      let xint = (xj - xi) * (ly - yi) / (yj - yi) + xi
      if lx < xint {
        inside = !inside
      }
    }
    j = i
  }
  inside
}

///|
/// Coverage of a `clip-path` shape at local pixel-centre coordinates
/// `(lx, ly)` inside a `w` x `h` border box.
fn fx_clip_cov(
  cp : @style.ClipPath,
  lx : Double,
  ly : Double,
  w : Double,
  h : Double,
) -> Double {
  match cp {
    @style.Inset(top, right, bottom, left, round) =>
      fx_clip_inset_cov(lx, ly, w, h, top, right, bottom, left, round)
    @style.Circle(r_pct, cx_pct, cy_pct) => {
      let diag_ref = @math.hypot(w, h) / @math.pow(2.0, 0.5)
      let r = r_pct / 100.0 * diag_ref
      fx_clip_ellipse_cov(lx, ly, w * cx_pct / 100.0, h * cy_pct / 100.0, r, r)
    }
    @style.Ellipse(rx_pct, ry_pct, cx_pct, cy_pct) =>
      fx_clip_ellipse_cov(
        lx,
        ly,
        w * cx_pct / 100.0,
        h * cy_pct / 100.0,
        rx_pct / 100.0 * w,
        ry_pct / 100.0 * h,
      )
    @style.Polygon(points) => {
      let px : Array[(Double, Double)] = []
      for i = 0; i < points.length(); i = i + 1 {
        px.push((points[i].0 / 100.0 * w, points[i].1 / 100.0 * h))
      }
      // 2x2 supersampling for edge anti-aliasing
      let mut hits = 0
      let offs = [-0.25, 0.25]
      for oy_i = 0; oy_i < 2; oy_i = oy_i + 1 {
        for ox_i = 0; ox_i < 2; ox_i = ox_i + 1 {
          if fx_polygon_inside(px, lx + offs[ox_i], ly + offs[oy_i]) {
            hits += 1
          }
        }
      }
      hits.to_double() / 4.0
    }
  }
}

///|
fn fx_clip_contains(
  cp : @style.ClipPath,
  lx : Double,
  ly : Double,
  w : Double,
  h : Double,
) -> Bool {
  fx_clip_cov(cp, lx, ly, w, h) > 0.01
}

///|
/// Multiplies a premultiplied layer buffer's channels by `cov`.
fn fx_scale_px(buf : FixedArray[Byte], o : Int32, cov : Double) -> Unit {
  if cov >= 0.9999 {
    return
  }
  if cov <= 0.0001 {
    buf[o] = b'\x00'
    buf[o + 1] = b'\x00'
    buf[o + 2] = b'\x00'
    buf[o + 3] = b'\x00'
    return
  }
  for k = 0; k < 4; k = k + 1 {
    buf[o + k] = fx_to_u8_round(buf[o + k].to_int().to_double() * cov)
  }
}

///|
/// Applies a rounded-rect mask to a premultiplied layer buffer. The shape
/// lives at `(box_x, box_y)` in layer coordinates with size `w` x `h`.
fn fx_mask_rounded_layer(
  buf : FixedArray[Byte],
  lw : Int32,
  lh : Int32,
  box_x : Double,
  box_y : Double,
  w : Double,
  h : Double,
  corners : @style.Corners,
) -> Unit {
  for y = 0; y < lh; y = y + 1 {
    let py = y.to_double() + 0.5
    for x = 0; x < lw; x = x + 1 {
      let px = x.to_double() + 0.5
      let cov = fx_round_rect_cov(px, py, box_x, box_y, w, h, corners)
      fx_scale_px(buf, (y * lw + x) * 4, cov)
    }
  }
}

///|
/// Applies a `clip-path` mask to a premultiplied layer buffer. The element's
/// border box lives at `(box_x, box_y)` in layer coordinates.
fn fx_mask_clip_path_layer(
  buf : FixedArray[Byte],
  lw : Int32,
  lh : Int32,
  box_x : Double,
  box_y : Double,
  w : Double,
  h : Double,
  cp : @style.ClipPath,
) -> Unit {
  match cp {
    @style.Polygon(points) => {
      // Pre-scale polygon vertices into layer coordinates once (not per pixel)
      // and restrict work to the polygon's bounding box.
      let px : Array[(Double, Double)] = []
      let mut minx = 0.0 - 1.0
      let mut miny = 0.0 - 1.0
      let mut maxx = w
      let mut maxy = h
      if points.length() > 0 {
        minx = 100000000.0
        miny = 100000000.0
        maxx = 0.0 - 100000000.0
        maxy = 0.0 - 100000000.0
      }
      for i = 0; i < points.length(); i = i + 1 {
        let sx = box_x + points[i].0 / 100.0 * w
        let sy = box_y + points[i].1 / 100.0 * h
        px.push((sx, sy))
        if sx < minx {
          minx = sx
        }
        if sy < miny {
          miny = sy
        }
        if sx > maxx {
          maxx = sx
        }
        if sy > maxy {
          maxy = sy
        }
      }
      let x0 = fx_floor_int(minx).max(0)
      let y0 = fx_floor_int(miny).max(0)
      let x1 = fx_ceil_int(maxx).min(lw)
      let y1 = fx_ceil_int(maxy).min(lh)
      let sub = [0.25, 0.75]
      for y = 0; y < lh; y = y + 1 {
        let row = y * lw * 4
        if y < y0 || y >= y1 {
          for o = row; o < row + lw * 4; o = o + 1 {
            buf[o] = b'\x00'
          }
        } else {
          for x = 0; x < x0; x = x + 1 {
            let o = row + x * 4
            buf[o] = b'\x00'
            buf[o + 1] = b'\x00'
            buf[o + 2] = b'\x00'
            buf[o + 3] = b'\x00'
          }
          for x = x1; x < lw; x = x + 1 {
            let o = row + x * 4
            buf[o] = b'\x00'
            buf[o + 1] = b'\x00'
            buf[o + 2] = b'\x00'
            buf[o + 3] = b'\x00'
          }
          let py0 = y.to_double()
          for x = x0; x < x1; x = x + 1 {
            let px0 = x.to_double()
            let mut hits = 0
            for sy in sub {
              for sx in sub {
                if fx_polygon_inside(px, px0 + sx, py0 + sy) {
                  hits = hits + 1
                }
              }
            }
            if hits == 0 {
              let o = (y * lw + x) * 4
              buf[o] = b'\x00'
              buf[o + 1] = b'\x00'
              buf[o + 2] = b'\x00'
              buf[o + 3] = b'\x00'
            } else if hits < 4 {
              fx_scale_px(buf, (y * lw + x) * 4, hits.to_double() / 4.0)
            }
          }
        }
      }
    }
    _ =>
      for y = 0; y < lh; y = y + 1 {
        let py = y.to_double() + 0.5
        for x = 0; x < lw; x = x + 1 {
          let px = x.to_double() + 0.5
          let cov = fx_clip_cov(cp, px - box_x, py - box_y, w, h)
          fx_scale_px(buf, (y * lw + x) * 4, cov)
        }
      }
  }
}

// ---- shaped fills (solid / gradients / borders) ----------------------------

///|
/// Fills a rounded rectangle with a solid colour using the software mask
/// (used for per-corner radii, gradients with rounded corners and AA edges).
fn fx_fill_rounded(
  raster : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  corners : @style.Corners,
  color : @style.Color,
  opacity : Double,
) -> Unit {
  if w <= 0.0 || h <= 0.0 || color.a * opacity <= 0.0 {
    return
  }
  let bx = fx_floor_int(x)
  let by = fx_floor_int(y)
  let bw = fx_ceil_int(x + w) - bx
  let bh = fx_ceil_int(y + h) - by
  if bw <= 0 || bh <= 0 {
    return
  }
  let buf : FixedArray[Byte] = FixedArray::make(bw * bh * 4, b'\x00')
  let base_a = color.a * opacity
  for j = 0; j < bh; j = j + 1 {
    let py = (by + j).to_double() + 0.5
    for i = 0; i < bw; i = i + 1 {
      let px = (bx + i).to_double() + 0.5
      let cov = fx_round_rect_cov(px, py, x, y, w, h, corners)
      if cov > 0.0 {
        let a = base_a * cov
        let o = (j * bw + i) * 4
        buf[o] = fx_to_u8_round(color.b.to_double() * a)
        buf[o + 1] = fx_to_u8_round(color.g.to_double() * a)
        buf[o + 2] = fx_to_u8_round(color.r.to_double() * a)
        buf[o + 3] = fx_to_u8_round(255.0 * a)
      }
    }
  }
  let bytes = fx_bytes(buf)
  raster.image(
    bx.to_double(),
    by.to_double(),
    bw.to_double(),
    bh.to_double(),
    bytes,
    bw,
    bh,
  )
}

///|
fn fx_linear_t(angle_deg : Double, rx : Double, ry : Double) -> Double {
  let rad = angle_deg * @math.PI / 180.0
  let dx = @math.sin(rad)
  let dy = 0.0 - @math.cos(rad)
  let denom = dx.abs() + dy.abs()
  if denom <= 0.0 {
    0.5
  } else {
    0.5 + (rx * dx + ry * dy) / denom
  }
}

///|
/// Fills a rounded rectangle with the computed background paint in software:
/// linear gradients (rounded corners), radial gradients and anti-aliased
/// rounded solid fills.

///|
/// Precomputes a 1024-entry premultiplied BGRA lookup table for `paint` at
/// `opacity` so per-pixel gradient loops never allocate `Color` values.
fn fx_paint_lut(paint : @style.Paint, opacity : Double) -> FixedArray[Byte] {
  let lut : FixedArray[Byte] = FixedArray::make(1024 * 4, b'\x00')
  for i = 0; i < 1024; i = i + 1 {
    let t = i.to_double() / 1023.0
    let c = paint.sample(t)
    let a = fx_clamp01(c.a * opacity)
    let o = i * 4
    lut[o] = fx_to_u8_round(c.b.to_double() * a)
    lut[o + 1] = fx_to_u8_round(c.g.to_double() * a)
    lut[o + 2] = fx_to_u8_round(c.r.to_double() * a)
    lut[o + 3] = fx_to_u8_round(255.0 * a)
  }
  lut
}

///|
fn fx_fill_shaped_paint(
  raster : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  corners : @style.Corners,
  cs : @style.ComputedStyle,
) -> Unit {
  if w <= 0.0 || h <= 0.0 || cs.opacity <= 0.0 {
    return
  }
  match cs.bg_paint {
    @style.Solid(c) =>
      fx_fill_rounded(raster, x, y, w, h, corners, c, cs.opacity)
    @style.LinearGradient(angle, stops) => {
      if stops.length() == 0 {
        return
      }
      let bx = fx_floor_int(x)
      let by = fx_floor_int(y)
      let bw = fx_ceil_int(x + w) - bx
      let bh = fx_ceil_int(y + h) - by
      if bw <= 0 || bh <= 0 {
        return
      }
      let lut = fx_paint_lut(cs.bg_paint, cs.opacity)
      let dt_x = fx_linear_t(angle, 1.0 / w, 0.0) - fx_linear_t(angle, 0.0, 0.0)
      let rmax = corners.max().min(fx_min2(w, h) / 2.0)
      let ix0 = x + rmax + 1.0
      let ix1 = x + w - rmax - 1.0
      let iy0 = y + rmax + 1.0
      let iy1 = y + h - rmax - 1.0
      let buf : FixedArray[Byte] = FixedArray::make(bw * bh * 4, b'\x00')
      let px_first = bx.to_double() + 0.5
      for j = 0; j < bh; j = j + 1 {
        let py = (by + j).to_double() + 0.5
        let mut t = fx_linear_t(
          angle,
          (px_first - x) / w - 0.5,
          (py - y) / h - 0.5,
        )
        for i = 0; i < bw; i = i + 1 {
          let o = (j * bw + i) * 4
          let px = (bx + i).to_double() + 0.5
          if px >= ix0 && px < ix1 && py >= iy0 && py < iy1 {
            let idx = (fx_clamp01(t) * 1023.0 + 0.5)
              .to_int()
              .clamp(min=0, max=1023) *
              4
            buf[o] = lut[idx]
            buf[o + 1] = lut[idx + 1]
            buf[o + 2] = lut[idx + 2]
            buf[o + 3] = lut[idx + 3]
          } else {
            let cov = fx_round_rect_cov(px, py, x, y, w, h, corners)
            if cov > 0.0 {
              let idx = (fx_clamp01(t) * 1023.0 + 0.5)
                .to_int()
                .clamp(min=0, max=1023) *
                4
              if cov >= 1.0 {
                buf[o] = lut[idx]
                buf[o + 1] = lut[idx + 1]
                buf[o + 2] = lut[idx + 2]
                buf[o + 3] = lut[idx + 3]
              } else {
                buf[o] = (lut[idx].to_int().to_double() * cov)
                  .to_int()
                  .clamp(min=0, max=255)
                  .to_byte()
                buf[o + 1] = (lut[idx + 1].to_int().to_double() * cov)
                  .to_int()
                  .clamp(min=0, max=255)
                  .to_byte()
                buf[o + 2] = (lut[idx + 2].to_int().to_double() * cov)
                  .to_int()
                  .clamp(min=0, max=255)
                  .to_byte()
                buf[o + 3] = (lut[idx + 3].to_int().to_double() * cov)
                  .to_int()
                  .clamp(min=0, max=255)
                  .to_byte()
              }
            }
          }
          t += dt_x
        }
      }
      let bytes = fx_bytes(buf)
      raster.image(
        bx.to_double(),
        by.to_double(),
        bw.to_double(),
        bh.to_double(),
        bytes,
        bw,
        bh,
      )
    }
    @style.RadialGradient(cx_pct, cy_pct, r_pct, stops) => {
      if stops.length() == 0 {
        return
      }
      let bx = fx_floor_int(x)
      let by = fx_floor_int(y)
      let bw = fx_ceil_int(x + w) - bx
      let bh = fx_ceil_int(y + h) - by
      if bw <= 0 || bh <= 0 {
        return
      }
      let min_dim = fx_min2(w, h)
      let cx = w * cx_pct / 100.0
      let cy = h * cy_pct / 100.0
      let radius = r_pct / 100.0 * min_dim / 2.0
      let lut = fx_paint_lut(cs.bg_paint, cs.opacity)
      let rmax = corners.max().min(min_dim / 2.0)
      let ix0 = x + rmax + 1.0
      let ix1 = x + w - rmax - 1.0
      let iy0 = y + rmax + 1.0
      let iy1 = y + h - rmax - 1.0
      let buf : FixedArray[Byte] = FixedArray::make(bw * bh * 4, b'\x00')
      for j = 0; j < bh; j = j + 1 {
        let py = (by + j).to_double() + 0.5
        for i = 0; i < bw; i = i + 1 {
          let px = (bx + i).to_double() + 0.5
          let interior = px >= ix0 && px < ix1 && py >= iy0 && py < iy1
          let cov = if interior {
            1.0
          } else {
            fx_round_rect_cov(px, py, x, y, w, h, corners)
          }
          if cov > 0.0 {
            let dx = px - x - cx
            let dy = py - y - cy
            let t = if radius <= 0.0 {
              1.0
            } else {
              @math.hypot(dx, dy) / radius
            }
            let idx = (fx_clamp01(t) * 1023.0 + 0.5)
              .to_int()
              .clamp(min=0, max=1023) *
              4
            let o = (j * bw + i) * 4
            if cov >= 1.0 {
              buf[o] = lut[idx]
              buf[o + 1] = lut[idx + 1]
              buf[o + 2] = lut[idx + 2]
              buf[o + 3] = lut[idx + 3]
            } else {
              buf[o] = (lut[idx].to_int().to_double() * cov)
                .to_int()
                .clamp(min=0, max=255)
                .to_byte()
              buf[o + 1] = (lut[idx + 1].to_int().to_double() * cov)
                .to_int()
                .clamp(min=0, max=255)
                .to_byte()
              buf[o + 2] = (lut[idx + 2].to_int().to_double() * cov)
                .to_int()
                .clamp(min=0, max=255)
                .to_byte()
              buf[o + 3] = (lut[idx + 3].to_int().to_double() * cov)
                .to_int()
                .clamp(min=0, max=255)
                .to_byte()
            }
          }
        }
      }
      let bytes = fx_bytes(buf)
      raster.image(
        bx.to_double(),
        by.to_double(),
        bw.to_double(),
        bh.to_double(),
        bytes,
        bw,
        bh,
      )
    }
  }
}

///|
/// Draws the border of a box, with per-side widths and per-corner radii, as
/// the difference of the outer and inner rounded-rect masks.
fn fx_paint_border_rounded(
  raster : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  corners : @style.Corners,
  border : @style.Border,
  opacity : Double,
) -> Unit {
  let bt = dim_px(border.width.top, h)
  let br = dim_px(border.width.right, w)
  let bb = dim_px(border.width.bottom, h)
  let bl = dim_px(border.width.left, w)
  if (bt <= 0.0 && br <= 0.0 && bb <= 0.0 && bl <= 0.0) || border.color.a <= 0.0 {
    return
  }
  let bx = fx_floor_int(x)
  let by = fx_floor_int(y)
  let bw = fx_ceil_int(x + w) - bx
  let bh = fx_ceil_int(y + h) - by
  if bw <= 0 || bh <= 0 {
    return
  }
  let iw = w - bl - br
  let ih = h - bt - bb
  let inner = @style.Corners::new(
    fx_max2(0.0, corners.top_left - (bt + bl) / 2.0),
    fx_max2(0.0, corners.top_right - (bt + br) / 2.0),
    fx_max2(0.0, corners.bottom_right - (bb + br) / 2.0),
    fx_max2(0.0, corners.bottom_left - (bb + bl) / 2.0),
  )
  let buf : FixedArray[Byte] = FixedArray::make(bw * bh * 4, b'\x00')
  let ca = border.color.a * opacity
  let ormax = corners.max().min(fx_min2(w, h) / 2.0)
  let irmax = inner.max().min(fx_min2(iw, ih) / 2.0)
  let sk_x0 = fx_max2(x + ormax + 1.0, x + bl + irmax + 1.0)
  let sk_y0 = fx_max2(y + ormax + 1.0, y + bt + irmax + 1.0)
  let sk_x1 = fx_min2(x + w - ormax - 1.0, x + bl + iw - irmax - 1.0)
  let sk_y1 = fx_min2(y + h - ormax - 1.0, y + bt + ih - irmax - 1.0)
  let has_skip = sk_x1 > sk_x0 && sk_y1 > sk_y0
  for j = 0; j < bh; j = j + 1 {
    let py = (by + j).to_double() + 0.5
    let row_in = has_skip && py >= sk_y0 && py < sk_y1
    for i = 0; i < bw; i = i + 1 {
      let px = (bx + i).to_double() + 0.5
      if row_in && px >= sk_x0 && px < sk_x1 {
        continue
      }
      let outer = fx_round_rect_cov(px, py, x, y, w, h, corners)
      let inner_cov = if iw > 0.0 && ih > 0.0 {
        fx_round_rect_cov(px, py, x + bl, y + bt, iw, ih, inner)
      } else {
        0.0
      }
      let cov = fx_clamp01(outer - inner_cov)
      if cov > 0.0 {
        let a = fx_clamp01(ca * cov)
        let o = (j * bw + i) * 4
        buf[o] = fx_to_u8_round(border.color.b.to_double() * a)
        buf[o + 1] = fx_to_u8_round(border.color.g.to_double() * a)
        buf[o + 2] = fx_to_u8_round(border.color.r.to_double() * a)
        buf[o + 3] = fx_to_u8_round(255.0 * a)
      }
    }
  }
  let bytes = fx_bytes(buf)
  raster.image(
    bx.to_double(),
    by.to_double(),
    bw.to_double(),
    bh.to_double(),
    bytes,
    bw,
    bh,
  )
}

// ---- backdrop-filter and mix-blend-mode -------------------------------------

///|
/// Applies the element's `backdrop-filter` to the pixels currently in
/// `raster` under its border box (clipped to the ancestor clip rect, the
/// rounded corners and `clip-path`), before the element itself is painted.
fn fx_apply_backdrop(
  raster : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  filters : Array[@style.Filter],
  corners : @style.Corners,
  cp : @style.ClipPath?,
  clip : (Int32, Int32, Int32, Int32)?,
) -> Unit {
  if filters.length() == 0 || w <= 0.0 || h <= 0.0 {
    return
  }
  let rw = raster.width()
  let rh = raster.height()
  let bx0 = fx_floor_int(x)
  let by0 = fx_floor_int(y)
  let bx1 = fx_ceil_int(x + w)
  let by1 = fx_ceil_int(y + h)
  let mut cx0 = fx_max2(0.0, bx0.to_double()).to_int()
  let mut cy0 = fx_max2(0.0, by0.to_double()).to_int()
  let mut cx1 = fx_min2(rw.to_double(), bx1.to_double()).to_int()
  let mut cy1 = fx_min2(rh.to_double(), by1.to_double()).to_int()
  match clip {
    Some(c) => {
      if c.0 > cx0 {
        cx0 = c.0
      }
      if c.1 > cy0 {
        cy0 = c.1
      }
      if c.0 + c.2 < cx1 {
        cx1 = c.0 + c.2
      }
      if c.1 + c.3 < cy1 {
        cy1 = c.1 + c.3
      }
    }
    None => ()
  }
  let bw = cx1 - cx0
  let bh = cy1 - cy0
  if bw <= 0 || bh <= 0 {
    return
  }
  let all = match raster.pixels() {
    Some(p) => p
    None => return
  }
  let padf = filter_pad(filters)
  let pad = if padf > 0.0 { @math.ceil(padf).to_int() } else { 0 }
  let ex0 = if cx0 - pad < 0 { 0 } else { cx0 - pad }
  let ey0 = if cy0 - pad < 0 { 0 } else { cy0 - pad }
  let ex1 = if cx1 + pad > rw { rw } else { cx1 + pad }
  let ey1 = if cy1 + pad > rh { rh } else { cy1 + pad }
  let ew = ex1 - ex0
  let eh = ey1 - ey0
  let frame_alpha = raster.alpha()
  let buf : FixedArray[Byte] = FixedArray::make(ew * eh * 4, b'\x00')
  for j = 0; j < eh; j = j + 1 {
    let sy = ey0 + j
    for i = 0; i < ew; i = i + 1 {
      let sx = ex0 + i
      let so = (sy * rw + sx) * 4
      let dof = (j * ew + i) * 4
      buf[dof] = all[so]
      buf[dof + 1] = all[so + 1]
      buf[dof + 2] = all[so + 2]
      // opaque frames store 0x00RRGGBB (alpha byte 0): treat as opaque
      buf[dof + 3] = if frame_alpha { all[so + 3] } else { b'\xff' }
    }
  }
  apply_filters(buf, ew, eh, filters)
  let out : FixedArray[Byte] = FixedArray::make(bw * bh * 4, b'\x00')
  let offx = cx0 - ex0
  let offy = cy0 - ey0
  let square_no_cp = !corners.any() && cp is None
  let brmax = corners.max().min(fx_min2(w, h) / 2.0)
  let bix0 = x + brmax + 1.0
  let bix1 = x + w - brmax - 1.0
  let biy0 = y + brmax + 1.0
  let biy1 = y + h - brmax - 1.0
  let has_interior = cp is None && bix1 > bix0 && biy1 > biy0
  for j = 0; j < bh; j = j + 1 {
    let py = (cy0 + j).to_double() + 0.5
    for i = 0; i < bw; i = i + 1 {
      let px = (cx0 + i).to_double() + 0.5
      let so = ((offy + j) * ew + (offx + i)) * 4
      let dof = (j * bw + i) * 4
      let in_int = has_interior &&
        (cx0 + i).to_double() + 0.5 >= bix0 &&
        (cx0 + i).to_double() + 0.5 < bix1 &&
        (cy0 + j).to_double() + 0.5 >= biy0 &&
        (cy0 + j).to_double() + 0.5 < biy1
      if square_no_cp || in_int {
        out[dof] = buf[so]
        out[dof + 1] = buf[so + 1]
        out[dof + 2] = buf[so + 2]
        out[dof + 3] = buf[so + 3]
      } else {
        let mut cov = fx_round_rect_cov(px, py, x, y, w, h, corners)
        match cp {
          Some(c) => {
            let cc = fx_clip_cov(c, px - x, py - y, w, h)
            if cc < cov {
              cov = cc
            }
          }
          None => ()
        }
        if cov >= 1.0 {
          out[dof] = buf[so]
          out[dof + 1] = buf[so + 1]
          out[dof + 2] = buf[so + 2]
          out[dof + 3] = buf[so + 3]
        } else if cov > 0.0 {
          out[dof] = fx_to_u8_round(buf[so].to_int().to_double() * cov)
          out[dof + 1] = fx_to_u8_round(buf[so + 1].to_int().to_double() * cov)
          out[dof + 2] = fx_to_u8_round(buf[so + 2].to_int().to_double() * cov)
          out[dof + 3] = fx_to_u8_round(buf[so + 3].to_int().to_double() * cov)
        }
      }
    }
  }
  let bytes = fx_bytes(out)
  raster.image(
    cx0.to_double(),
    cy0.to_double(),
    bw.to_double(),
    bh.to_double(),
    bytes,
    bw,
    bh,
  )
}

///|
fn fx_softlight_d(cb : Double) -> Double {
  if cb <= 0.25 {
    ((16.0 * cb - 12.0) * cb + 4.0) * cb
  } else {
    @math.pow(cb, 0.5)
  }
}

///|
fn fx_separable_blend(
  mode : @style.MixBlendMode,
  cb : Double,
  cs : Double,
) -> Double {
  match mode {
    Normal => cs
    Multiply => cb * cs
    Screen => cb + cs - cb * cs
    Overlay =>
      if cb <= 0.5 {
        2.0 * cb * cs
      } else {
        1.0 - 2.0 * (1.0 - cb) * (1.0 - cs)
      }
    Darken => fx_min2(cb, cs)
    Lighten => fx_max2(cb, cs)
    ColorDodge =>
      if cb <= 0.0 {
        0.0
      } else if cs >= 1.0 {
        1.0
      } else {
        fx_min2(1.0, cb / (1.0 - cs))
      }
    ColorBurn =>
      if cb >= 1.0 {
        1.0
      } else if cs <= 0.0 {
        0.0
      } else {
        1.0 - fx_min2(1.0, (1.0 - cb) / cs)
      }
    HardLight =>
      if cs <= 0.5 {
        2.0 * cb * cs
      } else {
        1.0 - 2.0 * (1.0 - cb) * (1.0 - cs)
      }
    SoftLight =>
      if cs <= 0.5 {
        cb - (1.0 - 2.0 * cs) * cb * (1.0 - cb)
      } else {
        cb + (2.0 * cs - 1.0) * (fx_softlight_d(cb) - cb)
      }
    Difference => (cb - cs).abs()
    Exclusion => cb + cs - 2.0 * cb * cs
    _ => cs
  }
}

///|
fn fx_lum(c : Array[Double]) -> Double {
  0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
}

///|
fn fx_clip_color(c : Array[Double]) -> Array[Double] {
  let l = fx_lum(c)
  let mut n = c[0]
  let mut x = c[0]
  for i = 1; i < 3; i = i + 1 {
    if c[i] < n {
      n = c[i]
    }
    if c[i] > x {
      x = c[i]
    }
  }
  let out = [c[0], c[1], c[2]]
  if n < 0.0 && l - n > 0.0000001 {
    let k = l / (l - n)
    for i = 0; i < 3; i = i + 1 {
      out[i] = l + (out[i] - l) * k
    }
  }
  if x > 1.0 && x - l > 0.0000001 {
    let k = (1.0 - l) / (x - l)
    for i = 0; i < 3; i = i + 1 {
      out[i] = l + (out[i] - l) * k
    }
  }
  out
}

///|
fn fx_set_lum(c : Array[Double], l : Double) -> Array[Double] {
  let d = l - fx_lum(c)
  fx_clip_color([c[0] + d, c[1] + d, c[2] + d])
}

///|
fn fx_sat(c : Array[Double]) -> Double {
  fx_max2(fx_max2(c[0], c[1]), c[2]) - fx_min2(fx_min2(c[0], c[1]), c[2])
}

///|
fn fx_set_sat(c : Array[Double], s : Double) -> Array[Double] {
  let order = [0, 1, 2]
  // find min/mid/max indices
  let mut mn = 0
  let mut mx = 0
  for i = 1; i < 3; i = i + 1 {
    if c[i] < c[mn] {
      mn = i
    }
    if c[i] > c[mx] {
      mx = i
    }
  }
  let mut mid = 0
  for i = 0; i < 3; i = i + 1 {
    if i != mn && i != mx {
      mid = i
    }
  }
  let out = [0.0, 0.0, 0.0]
  if mx != mn {
    out[mid] = (c[mid] - c[mn]) * s / (c[mx] - c[mn])
    out[mx] = s
    out[mn] = 0.0
  }
  let _ = order
  out
}

///|
/// Blends straight backdrop `cb` and source `cs` (RGB arrays in 0..1).
fn fx_blend_rgb(
  mode : @style.MixBlendMode,
  cb : Array[Double],
  cs : Array[Double],
) -> Array[Double] {
  match mode {
    Hue => fx_set_lum(fx_set_sat(cs, fx_sat(cb)), fx_lum(cb))
    Saturation => fx_set_lum(fx_set_sat(cb, fx_sat(cs)), fx_lum(cb))
    Color => fx_set_lum(cs, fx_lum(cb))
    Luminosity => fx_set_lum(cb, fx_lum(cs))
    _ =>
      [
        fx_separable_blend(mode, cb[0], cs[0]),
        fx_separable_blend(mode, cb[1], cs[1]),
        fx_separable_blend(mode, cb[2], cs[2]),
      ]
  }
}

///|
/// Adds a bilinear sample of premultiplied layer `src` at continuous
/// pixel-centre index `(fx, fy)` into `acc` (bytes summed as doubles).
fn fx_accum_bilinear(
  src : FixedArray[Byte],
  w : Int32,
  h : Int32,
  fx : Double,
  fy : Double,
  acc : FixedArray[Double],
) -> Unit {
  let x0 = fx_floor_int(fx)
  let y0 = fx_floor_int(fy)
  let tx = fx - x0.to_double()
  let ty = fy - y0.to_double()
  fx_tap(src, w, h, x0, y0, (1.0 - tx) * (1.0 - ty), acc)
  fx_tap(src, w, h, x0 + 1, y0, tx * (1.0 - ty), acc)
  fx_tap(src, w, h, x0, y0 + 1, (1.0 - tx) * ty, acc)
  fx_tap(src, w, h, x0 + 1, y0 + 1, tx * ty, acc)
}

///|
/// Composites a premultiplied layer `src` (size `sw` x `sh`) onto `raster`
/// through the homography `hmap` (mapping layer coordinates to raster
/// coordinates) using the given `mix-blend-mode`. A pure translation with
/// `Normal` blending takes the fast `Raster::image` path.
fn fx_composite_layer(
  raster : @kit.Raster,
  src : FixedArray[Byte],
  sw : Int32,
  sh : Int32,
  hmap : @style.Homography,
  blend : @style.MixBlendMode,
) -> Unit {
  if sw <= 0 || sh <= 0 {
    return
  }
  let ax = hmap.a
  let by = hmap.b
  let cx = hmap.c
  let dx = hmap.d
  let ey = hmap.e
  let fx = hmap.f
  let gx = hmap.g
  let hx = hmap.h
  let ix = hmap.i
  let is_translation = gx == 0.0 &&
    hx == 0.0 &&
    ix == 1.0 &&
    ax == 1.0 &&
    by == 0.0 &&
    dx == 0.0 &&
    ey == 1.0
  if is_translation && blend == Normal {
    let bytes = fx_bytes(src)
    raster.image(cx, fx, sw.to_double(), sh.to_double(), bytes, sw, sh)
    return
  }
  let inv = match hmap.invert() {
    Some(m) => m
    None => return
  }
  // projected bounds of the layer rectangle
  let c0 = hmap.apply(0.0, 0.0)
  let c1 = hmap.apply(sw.to_double(), 0.0)
  let c2 = hmap.apply(sw.to_double(), sh.to_double())
  let c3 = hmap.apply(0.0, sh.to_double())
  match (c0, c1, c2, c3) {
    (Some(p0), Some(p1), Some(p2), Some(p3)) => {
      // reject corners behind the camera (negative w)
      let w0 = gx * 0.0 + hx * 0.0 + ix
      let w1 = gx * sw.to_double() + ix
      let w2 = gx * sw.to_double() + hx * sh.to_double() + ix
      let w3 = hx * sh.to_double() + ix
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
      let x0 = if bx0 < 0 { 0 } else { bx0 }
      let y0 = if by0 < 0 { 0 } else { by0 }
      let x1 = if bx1 > rw { rw } else { bx1 }
      let y1 = if by1 > rh { rh } else { by1 }
      let dw = x1 - x0
      let dh = y1 - y0
      if dw <= 0 || dh <= 0 {
        return
      }
      let out : FixedArray[Byte] = FixedArray::make(dw * dh * 4, b'\x00')
      let has_blend = blend != Normal
      let frame_alpha = raster.alpha()
      let dst = if has_blend {
        match raster.pixels() {
          Some(p) => p
          None => b""
        }
      } else {
        b""
      }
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
                if !has_blend {
                  out[o] = fx_to_u8_round(acc[0])
                  out[o + 1] = fx_to_u8_round(acc[1])
                  out[o + 2] = fx_to_u8_round(acc[2])
                  out[o + 3] = fx_to_u8_round(acc[3])
                } else {
                  let sa = fx_clamp01(acc[3] / 255.0)
                  if sa > 0.0 {
                    let csr = fx_clamp01(acc[2] / 255.0 / sa)
                    let csg = fx_clamp01(acc[1] / 255.0 / sa)
                    let csb = fx_clamp01(acc[0] / 255.0 / sa)
                    let dof = ((y0 + j) * rw + (x0 + i)) * 4
                    let da = if frame_alpha {
                      dst[dof + 3].to_int().to_double() / 255.0
                    } else {
                      1.0
                    }
                    let mut cbr = 0.0
                    let mut cbg = 0.0
                    let mut cbb = 0.0
                    if da > 0.0 {
                      if frame_alpha {
                        cbb = fx_clamp01(
                          dst[dof].to_int().to_double() / 255.0 / da,
                        )
                        cbg = fx_clamp01(
                          dst[dof + 1].to_int().to_double() / 255.0 / da,
                        )
                        cbr = fx_clamp01(
                          dst[dof + 2].to_int().to_double() / 255.0 / da,
                        )
                      } else {
                        cbb = fx_clamp01(dst[dof].to_int().to_double() / 255.0)
                        cbg = fx_clamp01(
                          dst[dof + 1].to_int().to_double() / 255.0,
                        )
                        cbr = fx_clamp01(
                          dst[dof + 2].to_int().to_double() / 255.0,
                        )
                      }
                    }
                    let cs = [csr, csg, csb]
                    let cb = [cbr, cbg, cbb]
                    let bl = fx_blend_rgb(blend, cb, cs)
                    let out_r = (1.0 - da) * csr + da * bl[0]
                    let out_g = (1.0 - da) * csg + da * bl[1]
                    let out_b = (1.0 - da) * csb + da * bl[2]
                    out[o] = fx_to_u8_round(out_b * sa * 255.0)
                    out[o + 1] = fx_to_u8_round(out_g * sa * 255.0)
                    out[o + 2] = fx_to_u8_round(out_r * sa * 255.0)
                    out[o + 3] = fx_to_u8_round(sa * 255.0)
                  }
                }
              }
            }
          }
        }
      }
      let bytes = fx_bytes(out)
      raster.image(
        x0.to_double(),
        y0.to_double(),
        dw.to_double(),
        dh.to_double(),
        bytes,
        dw,
        dh,
      )
    }
    _ => ()
  }
}
