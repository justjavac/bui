// Deterministic CPU fallback images for `Painter.effect` on software rasters:
// - `cover_rgba` is a 1:1 CPU port of the COVER GLSL at still `t` (sunrise sea +
//   swirling glass orb).
// - `sky_smooth_rgba` renders SKY's palette and composition (deep-blue to
//   horizon sky, soft clouds, sun glow/rays, green meadow hill) as smooth
//   low-entropy gradients without per-pixel hash grain or thin blade stripes,
//   so software backdrop filtering stays fast and PNG encoding compresses
//   cleanly. Upstream `Fx` fallback is a flat 16x16 colour; on GPU rasters
//   `p.effect` runs the unmodified SKY/COVER GLSL shaders and ignores fallback.

///|
type Vec3 = (Double, Double, Double)

///|
fn v3_add(a : Vec3, b : Vec3) -> Vec3 {
  (a.0 + b.0, a.1 + b.1, a.2 + b.2)
}

///|
fn v3_scale(a : Vec3, s : Double) -> Vec3 {
  (a.0 * s, a.1 * s, a.2 * s)
}

///|
fn v3_mix(a : Vec3, b : Vec3, t : Double) -> Vec3 {
  (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
}

///|
fn v3_clamp01(a : Vec3) -> Vec3 {
  (a.0.clamp(min=0.0, max=1.0), a.1.clamp(min=0.0, max=1.0), a.2.clamp(min=0.0, max=1.0))
}

///|
fn sstep(e0 : Double, e1 : Double, x : Double) -> Double {
  if e1 == e0 {
    if x >= e1 { 1.0 } else { 0.0 }
  } else {
    let t = ((x - e0) / (e1 - e0)).clamp(min=0.0, max=1.0)
    t * t * (3.0 - 2.0 * t)
  }
}

///|
fn fract_d(x : Double) -> Double {
  x - @math.floor(x)
}

///|
fn hash2(x : Double, y : Double) -> Double {
  fract_d(@math.sin(x * 127.1 + y * 311.7) * 43758.5453)
}

///|
fn noise2(x : Double, y : Double) -> Double {
  let ix = @math.floor(x)
  let iy = @math.floor(y)
  let fx0 = x - ix
  let fy0 = y - iy
  let fx = fx0 * fx0 * (3.0 - 2.0 * fx0)
  let fy = fy0 * fy0 * (3.0 - 2.0 * fy0)
  let a = hash2(ix, iy)
  let b = hash2(ix + 1.0, iy)
  let c = hash2(ix, iy + 1.0)
  let d = hash2(ix + 1.0, iy + 1.0)
  let lo = a + (b - a) * fx
  let hi = c + (d - c) * fx
  lo + (hi - lo) * fy
}

///|
fn cover_hue(h : Double) -> Vec3 {
  let one = fn(s : Double) -> Double {
    let v = fract_d(h + s) * 6.0 - 3.0
    (v.abs() - 1.0).clamp(min=0.0, max=1.0)
  }
  (one(0.0), one(0.66), one(0.33))
}

///|
fn cover_rgb(u : Double, v : Double, _w : Double, _h : Double, t : Double, hue_turn : Double, playing : Double) -> Vec3 {
  let mut c = v3_mix((1.0, 0.78, 0.55), (0.2, 0.55, 0.95), sstep(0.1, 0.62, v))
  let wave = 0.12 * @math.sin(u * 40.0 + t * 2.0 * playing) * sstep(0.62, 1.0, v)
  let sea = (0.05 + wave, 0.3 + wave, 0.6 + wave)
  c = v3_mix(c, sea, sstep(0.6, 0.64, v))
  let ox = u - 0.5
  let oy = v - 0.48
  let d = (ox * ox + oy * oy).sqrt()
  let r = 0.3
  if d < r {
    let a = @math.atan2(oy, ox) + t * 0.6 * playing
    let sw = 0.5 + 0.5 * @math.sin(a * 3.0 + d * 22.0 - t * 1.5 * playing)
    let mut inner = v3_scale(v3_mix(cover_hue(hue_turn + d * 1.6 + 0.1 * sw), (1.0, 1.0, 1.0), 0.25), 0.75 + 0.35 * sw)
    let edge = sstep(r * 0.65, r, d)
    inner = v3_mix(inner, (0.75, 0.92, 1.0), edge * 0.6)
    let gdx = ox - -0.1
    let gdy = oy - -0.12
    let hl = sstep(0.1, 0.0, (gdx * gdx + gdy * gdy).sqrt()) * 0.9
    inner = v3_add(inner, (hl, hl, hl))
    c = v3_mix(c, inner, sstep(r, r - 0.006, d))
  }
  let gdx = u - 0.15
  let gdy = v - 0.1
  let glow = 0.12 * sstep(0.5, 0.0, (gdx * gdx + gdy * gdy).sqrt())
  v3_clamp01(v3_add(c, v3_scale((1.0, 0.9, 0.7), glow)))
}

///|
fn u8_norm(v : Double) -> Byte {
  (v.clamp(min=0.0, max=1.0) * 255.0 + 0.5).to_int().to_byte()
}

///|
fn vec3_to_rgba(w : Int, h : Int, shade : (Double, Double) -> Vec3) -> Bytes {
  let raw : FixedArray[Byte] = FixedArray::make(w * h * 4, b'\x00')
  for j = 0; j < h; j = j + 1 {
    let v = (j.to_double() + 0.5) / h.to_double()
    for i = 0; i < w; i = i + 1 {
      let u = (i.to_double() + 0.5) / w.to_double()
      let c = shade(u, v)
      let o = (j * w + i) * 4
      raw[o] = u8_norm(c.0)
      raw[o + 1] = u8_norm(c.1)
      raw[o + 2] = u8_norm(c.2)
      raw[o + 3] = b'\xff'
    }
  }
  Bytes::makei(raw.length(), fn(i) { raw[i] })
}

///|
fn cover_rgba(w : Int, h : Int, t : Double, hue_turn : Double, playing : Double) -> Bytes {
  vec3_to_rgba(w, h, fn(u, v) {
    cover_rgb(u, v, w.to_double(), h.to_double(), t, hue_turn, playing)
  })
}

///|
/// Smooth low-entropy Aero sky fallback matching SKY's palette & composition
/// (deep-blue to horizon blue sky, soft low-frequency clouds, sun glow and soft
/// rays, green meadow hill). Omits per-pixel hash grain and razor-thin blade
/// stripes so CPU backdrop blur has clean gradients and PNG fixed-Huffman
/// encoding finds long matches quickly.
fn sky_smooth_rgb(u : Double, v : Double, a : Double, t : Double, beat : Double) -> Vec3 {
  let mut c = v3_mix((0.07, 0.36, 0.86), (0.55, 0.83, 1.0), sstep(0.0, 0.78, v))
  let cl = noise2(u * a * 2.0 + t * 0.012, v * 3.4) * 0.65 + noise2(u * a * 4.0 + 1.3, v * 6.8) * 0.35
  let cloud = sstep(0.46, 0.82, cl) * (1.0 - sstep(0.25, 0.66, v))
  c = v3_mix(c, (0.97, 0.99, 1.0), cloud * 0.55)
  let spx = 0.9 * a
  let spy = 0.12
  let dvx = u * a - spx
  let dvy = v - spy
  let d = (dvx * dvx + dvy * dvy).sqrt()
  let ang = @math.atan2(dvy, dvx)
  c = v3_add(c, v3_scale((1.0, 0.97, 0.86), (0.022 / (d + 0.03)) * (1.0 + 0.25 * beat)))
  let rays = @math.pow(0.5 + 0.5 * @math.sin(ang * 10.0 + t * 0.1), 6.0) * @math.exp(-d * 3.0) * 0.22
  c = v3_add(c, v3_scale((1.0, 0.95, 0.8), rays))
  let hill = 0.74 + 0.04 * @math.sin(u * a * 2.1 + 0.4) + 0.025 * @math.sin(u * a * 5.7 + 1.0)
  let field = sstep(hill - 0.012, hill + 0.012, v)
  let grass = v3_mix((0.55, 0.86, 0.25), (0.14, 0.46, 0.07), sstep(hill, 1.0, v))
  c = v3_mix(c, grass, field)
  let vdx = u - 0.5
  let vdy = v - 0.45
  let shade = 1.0 - 0.12 * (vdx * vdx + vdy * vdy).sqrt()
  v3_clamp01(v3_scale(c, shade))
}

///|
fn sky_smooth_rgba(w : Int, h : Int, t : Double, energy : Double) -> Bytes {
  vec3_to_rgba(w, h, fn(u, v) {
    sky_smooth_rgb(u, v, w.to_double() / h.to_double(), t, energy)
  })
}
