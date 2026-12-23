// Software-raster procedural fallback scene for Gambit. On a real GPU the
// two-pass raymarched scene + halftone composite run as shaders; where GPU
// effects cannot execute (`BK_ITEM_EFFECT` falls through to its fallback
// image, or `render_frames` `draw` returns false) we paint this deterministic
// noir chess collage driven by the exact same `pose_at` uniform slots so the
// queen lift/slam, pawn topple, chip spin, shock ring and flash are visible.

///|
fn fcol(hex : Int, a : Double) -> @kit.Rgba {
  let r = (hex >> 16) & 255
  let g = (hex >> 8) & 255
  let b = hex & 255
  { r: r.to_double() / 255.0, g: g.to_double() / 255.0, b: b.to_double() / 255.0, a: a }
}

///|
fn rot2(x : Double, y : Double, px : Double, py : Double, ang : Double) -> (Double, Double) {
  let c = @math.cos(ang)
  let s = @math.sin(ang)
  let dx = x - px
  let dy = y - py
  (px + dx * c - dy * s, py + dx * s + dy * c)
}

///|
/// Maps `pts` (local coordinates relative to anchor) to raster coordinates:
/// rotate by `ang` around local `(0,0)`, then place at `(anchor_x + x, anchor_y + y)`
/// scaled into `(sx, sy)` and offset by the raster origin `(ox, oy)`.
fn scaled_poly(
  pts : Array[(Double, Double)],
  sx : Double,
  sy : Double,
  ox : Double,
  oy : Double,
  anchor_x : Double,
  anchor_y : Double,
  ang : Double
) -> Array[(Double, Double)] {
  let out : Array[(Double, Double)] = []
  for pt in pts {
    let (rx, ry) = if ang == 0.0 { pt } else { rot2(pt.0, pt.1, 0.0, 0.0, ang) }
    out.push((ox + (anchor_x + rx) * sx, oy + (anchor_y + ry) * sy))
  }
  out
}

///|
/// Paints the fallback scene onto `r` in pixel rect `(ox, oy, w, h)`.
fn draw_cpu_fallback_raster(
  r : @kit.Raster,
  ox : Double,
  oy : Double,
  w : Double,
  h : Double,
  f : Array[Double]
) -> Unit {
  let sx = w / 640.0
  let sy = h / 360.0
  let t = f[S_T]
  let shock = f[S_SHOCK]
  let flash = f[S_FLASH]
  let qy = f[S_QY]
  // Night noir backdrop with a crimson pool of light.
  r.fill_rect(ox, oy, w, h, fcol(0x0d0d12, 1.0))
  r.fill_rect(ox, oy, w, h * 0.62, fcol(0x1b1015, 1.0))
  r.ellipse(ox + 330.0 * sx, oy + 190.0 * sy, 250.0 * sx, 150.0 * sy, 0.0, fcol(0x2a1119, 0.75))
  r.ellipse(ox + 300.0 * sx, oy + 170.0 * sy, 150.0 * sy, 110.0 * sy, 0.0, fcol(0x3a1520, 0.45))
  // Diagonal noir light shafts from upper left.
  let sway = f[S_HS] * 30.0
  r.polygon(
    scaled_poly([(40.0, 0.0), (120.0, 0.0), (370.0, 360.0), (230.0, 360.0)], sx, sy, ox, oy, 0.0, 0.0, 0.0),
    fcol(0xd8d4dc, 0.06),
  )
  r.polygon(
    scaled_poly([(150.0 + sway, 0.0), (185.0 + sway, 0.0), (450.0 + sway, 360.0), (390.0 + sway, 360.0)], sx, sy, ox, oy, 0.0, 0.0, 0.0),
    fcol(0xffffff, 0.045),
  )

  // Hanging chain links in the top-left (swing with S_HS).
  for i = 0; i < 9; i = i + 1 {
    let link_x = 96.0 + (i.to_double() * i.to_double()) * 0.55 + sway * (i.to_double() * 0.12)
    let link_y = 6.0 + i.to_double() * 13.0
    r.ellipse(ox + link_x * sx, oy + link_y * sy, 3.4 * sx, 5.8 * sy, 2.0, fcol(0x5b5962, 0.85))
  }

  // Halftone dot band along the left edge and top-right corner.
  for gy = 0; gy < 14; gy = gy + 1 {
    for gx = 0; gx < 6; gx = gx + 1 {
      let fade = 1.0 - gx.to_double() / 6.0
      let rad = (1.2 + 2.2 * fade) * ((gy % 2).to_double() * 0.15 + 0.85)
      r.circle(ox + (8.0 + gx.to_double() * 11.0) * sx, oy + (20.0 + gy.to_double() * 22.0) * sy, rad * sx, 0.0, fcol(0xc81d35, 0.32 * fade))
    }
  }

  // Perspective chessboard floor (8x8) with camera sway from S_CX.
  let cam_dx = (f[S_CX] - 0.3) * 40.0
  let cx = 320.0 + cam_dx
  let y_h = 202.0
  let y_b = 364.0
  let x_lf = cx - 128.0
  let x_rf = cx + 128.0
  let x_ln = cx - 430.0
  let x_rn = cx + 430.0
  let row_y : Array[Double] = []
  for row = 0; row <= 8; row = row + 1 {
    let v = row.to_double() / 8.0
    let vv = v * v * 0.62 + v * 0.38
    row_y.push(y_h + (y_b - y_h) * vv)
  }
  let x_at = fn(v : Double, col_i : Int) -> Double {
    let xl = x_lf + (x_ln - x_lf) * v
    let xr = x_rf + (x_rn - x_rf) * v
    xl + (xr - xl) * (col_i.to_double() / 8.0)
  }
  for row = 0; row < 8; row = row + 1 {
    let v0 = (row_y[row] - y_h) / (y_b - y_h)
    let v1 = (row_y[row + 1] - y_h) / (y_b - y_h)
    for c = 0; c < 8; c = c + 1 {
      let light = (row + c) % 2 == 0
      let base = if light { 0x2c2a30 } else { 0x111116 }
      let col = if light && flash > 0.01 {
        fcol(0x7a3038, 1.0 - flash * 0.3)
      } else {
        fcol(base, 1.0)
      }
      let pts = [
        (ox + x_at(v0, c) * sx, oy + row_y[row] * sy),
        (ox + x_at(v0, c + 1) * sx, oy + row_y[row] * sy),
        (ox + x_at(v1, c + 1) * sx, oy + row_y[row + 1] * sy),
        (ox + x_at(v1, c) * sx, oy + row_y[row + 1] * sy),
      ]
      r.polygon(pts, col)
    }
  }
  // Board rim glow lines.
  r.line(ox + x_ln * sx, oy + y_b * sy, ox + x_lf * sx, oy + y_h * sy, 2.0, fcol(0xc81d35, 0.7))
  r.line(ox + x_rn * sx, oy + y_b * sy, ox + x_rf * sx, oy + y_h * sy, 2.0, fcol(0xc81d35, 0.7))

  // Queen hover height from S_QY; slam drives it up then down.
  let lift_px = (qy - 1.55) * 120.0
  let qcx = 286.0 + (f[S_QYC] - 1.0) * 12.0
  let qbase_y = 232.0 - lift_px
  let tilt = -f[S_QS] * 0.55
  // Shadow on the board softens and widens while the queen lifts.
  let sh_scale = (1.0 - lift_px * 0.0025).max(0.5)
  r.ellipse(ox + (qcx + 18.0) * sx, oy + 248.0 * sy, 52.0 * sh_scale * sx, 11.0 * sh_scale * sy, 0.0, fcol(0x000000, 0.5))
  r.ellipse(ox + qcx * sx, oy + qbase_y * sy, 44.0 * sx, 10.0 * sy, 0.0, fcol(0x0b0b10, 0.65))
  // Queen body silhouette (marble ivory with noir shadow side and crimson rim).
  let qcol = fcol(0xe6e3de, 1.0)
  let qshade = fcol(0x8c8b95, 1.0)
  let body_pts = [(-34.0, 0.0), (-24.0, -22.0), (-12.0, -56.0), (-18.0, -76.0), (18.0, -76.0), (12.0, -56.0), (24.0, -22.0), (34.0, 0.0)]
  r.polygon(scaled_poly(body_pts, sx, sy, ox, oy, qcx, qbase_y, tilt), qcol)
  let shade_pts = [(4.0, 0.0), (10.0, -22.0), (4.0, -56.0), (8.0, -76.0), (18.0, -76.0), (12.0, -56.0), (24.0, -22.0), (34.0, 0.0)]
  r.polygon(scaled_poly(shade_pts, sx, sy, ox, oy, qcx, qbase_y, tilt), qshade)
  r.ellipse(ox + qcx * sx, oy + (qbase_y - 1.0) * sy, 36.0 * sx, 7.5 * sy, 0.0, fcol(0xf4f2ee, 1.0))
  r.ellipse(ox + qcx * sx, oy + (qbase_y - 26.0) * sy, 24.0 * sx, 5.0 * sy, 0.0, fcol(0xd2d0d8, 1.0))
  r.ellipse(ox + qcx * sx, oy + (qbase_y - 76.0) * sy, 21.0 * sx, 6.0 * sy, 0.0, fcol(0xefede8, 1.0))
  // Crown spikes.
  let crown = [(-20.0, -78.0), (-24.0, -104.0), (-10.0, -90.0), (-5.0, -112.0), (0.0, -92.0), (7.0, -110.0), (11.0, -90.0), (23.0, -103.0), (19.0, -78.0)]
  r.polygon(scaled_poly(crown, sx, sy, ox, oy, qcx, qbase_y, tilt), qcol)
  let (obx, oby) = rot2(qcx, qbase_y - 115.0, qcx, qbase_y, tilt)
  r.circle(ox + obx * sx, oy + oby * sy, 7.5 * sx, 0.0, fcol(0xf6f4ef, 1.0))
  r.circle(ox + obx * sx, oy + oby * sy, 8.0 * sx, 1.6, fcol(0xc81d35, 0.85))

  // Pawn on the right that topples with S_BC (cos lean angle) and bounces back.
  let lean_t = (0.85 - f[S_BC]) * 2.4
  let p_piv_x = 446.0
  let p_piv_y = 296.0
  r.ellipse(ox + (p_piv_x + 8.0) * sx, oy + p_piv_y * sy, 30.0 * sx, 7.0 * sy, 0.0, fcol(0x000000, 0.5))
  let pawn_body = [(-20.0, 0.0), (-13.0, -14.0), (-7.0, -42.0), (7.0, -42.0), (13.0, -14.0), (20.0, 0.0)]
  let pcol = fcol(0x3b3942, 1.0)
  let plite = fcol(0x8e8b96, 1.0)
  r.polygon(scaled_poly(pawn_body, sx, sy, ox, oy, p_piv_x, p_piv_y, lean_t), pcol)
  let (pbx, pby) = rot2(p_piv_x, p_piv_y, p_piv_x, p_piv_y, lean_t)
  r.ellipse(ox + pbx * sx, oy + pby * sy, 20.0 * sx, 5.5 * sy, 0.0, plite)
  let (pcx, pcy) = rot2(p_piv_x, p_piv_y - 55.0, p_piv_x, p_piv_y, lean_t)
  r.circle(ox + pcx * sx, oy + pcy * sy, 12.5 * sx, 0.0, pcol)
  r.circle(ox + pcx * sx - 3.0, oy + pcy * sy - 3.0, 5.0 * sx, 0.0, plite)

  // Three floating/spinning poker chips using S_CiY and spin trig slots.
  let chip_cols = [0xc81d35, 0x38b6c9, 0xd8d3c8]
  let y_slots = [S_C0Y, S_C1Y, S_C2Y]
  let c_slots = [S_C0C, S_C1C, S_C2C]
  let cx_base = [196.0, 522.0, 210.0]
  let cy_base = [252.0, 226.0, 158.0]
  for k = 0; k < 3; k = k + 1 {
    let yv = f[y_slots[k]]
    let chx = cx_base[k] + (k.to_double() - 1.0) * sway * 0.3
    let chy = cy_base[k] - (yv - (1.55 - 0.47 * k.to_double())) * 90.0
    let spin_w = 0.55 + 0.45 * f[c_slots[k]].abs()
    let rx = (26.0 - k.to_double() * 4.0) * spin_w
    r.ellipse(ox + chx * sx, oy + (chy + 5.0) * sy, rx * sx, 9.0 * sy, 0.0, fcol(0x0a0a0e, 0.8))
    r.ellipse(ox + chx * sx, oy + chy * sy, rx * sx, 10.0 * sy, 0.0, fcol(chip_cols[k], 1.0))
    r.ellipse(ox + chx * sx, oy + chy * sy, rx * 0.62 * sx, 5.8 * sy, 2.0, fcol(0x1a1a20, 1.0))
  }

  // Impact shock rings and flash overlay driven by S_SHOCK / S_FLASH.
  if shock >= 0.0 && shock < 1.6 {
    let alpha = (1.0 - shock / 1.6).clamp(min=0.0, max=1.0)
    let rr = (36.0 + shock * 360.0)
    let ring_c = fcol(0xffe8e8, alpha * 0.85)
    r.ellipse(ox + qcx * sx, oy + 246.0 * sy, rr * sx, (rr * 0.28) * sy, (5.0 * alpha + 1.0), ring_c)
    if shock < 0.9 {
      let rr2 = 20.0 + shock * 220.0
      r.ellipse(ox + qcx * sx, oy + 246.0 * sy, rr2 * sx, (rr2 * 0.28) * sy, 2.5, fcol(0xff3b52, alpha * 0.7))
    }
  }
  if flash > 0.01 {
    r.fill_rect(ox, oy, w, h, fcol(0xfff0f0, (flash * 0.42).clamp(min=0.0, max=0.6)))
  }
  // Subtle top/bottom noir vignette bars.
  r.fill_rect(ox, oy, w, 10.0 * sy, fcol(0x000000, 0.5))
  r.fill_rect(ox, oy + h - 12.0 * sy, w, 12.0 * sy, fcol(0x000000, 0.55))
  let _ = t
}

///|
/// Caches one straight-RGBA `ImageSource::Pixels` fallback per `(t, age)` pose
/// so unchanged flushes do not re-rasterize or re-copy pixel buffers.
priv struct FallbackCache {
  mut key : String
  mut img : @kit.ImageSource?
  mut raster : @kit.Raster?
}

fn make_fallback_cache() -> FallbackCache {
  { key: "", img: None, raster: None }
}

///|
fn fallback_image_for(cache : FallbackCache, t : Double, age : Double) -> @kit.ImageSource {
  let key = t.to_string() + "|" + age.to_string()
  match cache.img {
    Some(img) => if cache.key == key { return img }
    None => ()
  }
  let fw = 480
  let fh = 270
  let r = match cache.raster {
    Some(rr) => rr
    None => {
      let created = @kit.Raster::new(fw, fh).unwrap()
      created.set_alpha(false)
      cache.raster = Some(created)
      created
    }
  }
  draw_cpu_fallback_raster(r, 0.0, 0.0, fw.to_double(), fh.to_double(), pose_at(t, age))
  let bgra = r.pixels().unwrap()
  // Convert opaque BGRX premultiplied bytes to straight RGBA (R,G,B,255).
  let rgba = Bytes::makei(fw * fh * 4, fn(i : Int) -> Byte {
    let o = (i / 4) * 4
    let c = i % 4
    match c {
      0 => bgra[o + 2]
      1 => bgra[o + 1]
      2 => bgra[o]
      _ => (255).to_byte()
    }
  })
  let img = @kit.ImageSource::Pixels(rgba, fw, fh)
  cache.key = key
  cache.img = Some(img)
  img
}
