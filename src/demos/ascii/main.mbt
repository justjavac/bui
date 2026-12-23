// ASCII Field: dark engineer's portfolio over a pointer-responsive ASCII field.
// Port of upstream demos/src/bin/ascii.rs to typed `Style` + `@ui` + `@demos.Fx`
// and `@demos.kit_canvas` (`Painter` glyph field in the CTA band). The GPU
// `FIELD` shader runs through `Fx` on GPU rasters; software rasters evaluate the
// same `effect(p)` math per cell/pixel on CPU so the 5x5 bitmap glyph field is
// really drawn without a GPU.

using @ui {type Html}
using @style {type Style, type Color, type Edge, type Dim}

const DESIGN_W : Double = 1280.0
const DESIGN_H : Double = 800.0
const COLS : Int = 56
const ROWS : Int = 9
const BAND_X : Double = 80.0
const BAND_Y : Double = 586.0
const BAND_W : Double = 1120.0
const BAND_H : Double = 180.0
const GLYPHS : String = " .:-=+*x?#@%/\\|<>{}[]()0123abcXYZ"
const DENSITY : Double = 0.18
const MORPH_HZ : Double = 1.1
const OPACITY : Double = 0.35
const REACH : Double = 180.0
const GLOW_RATE : Double = 3.835
const CARD_Y : Double = 352.0
const CARD_W : Double = 352.0
const CARD_H : Double = 190.0
const CARD_GAP : Double = 32.0
const SEED_INIT : UInt = 0x9e3779b9U
const BODY_FONT : String = "Inter, 'Segoe UI', system-ui, sans-serif"
const MONO_FONT : String = "'JetBrains Mono', Consolas, monospace"

fn dmin(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

fn dmax(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

fn cards() -> Array[(String, String, String)] {
  [
    (
      "01",
      "Agent systems",
      "Tool-using agents with evals, tracing and a rollback plan, shipped to production instead of a demo day.",
    ),
    (
      "02",
      "Realtime products",
      "Sync engines, presence and collaborative editing that stay under 50 ms on a bad hotel Wi-Fi.",
    ),
    (
      "03",
      "Performance audits",
      "Two weeks, one report, a ranked list of fixes. Typical result: a 40% faster first load.",
    ),
  ]
}

// ---- design fit (upstream `Fit::new` / `at` / `rem_css`) ---------------------

priv struct Fit {
  scale : Double
  ox : Double
  oy : Double
}

fn fit_of(vp_w : Double, vp_h : Double) -> Fit {
  let scale = dmax(dmin(vp_w / DESIGN_W, vp_h / DESIGN_H), 0.1)
  let w = vp_w / scale
  let h = vp_h / scale
  { scale, ox: (w - DESIGN_W) / 2.0, oy: (h - DESIGN_H) / 2.0 }
}

// ---- deterministic glyph field state (upstream `Ascii` rng / morph) ---------

/// xorshift32: returns `(random in 0..1, next seed)` (`(x >> 8) / 2^24`).
fn xorshift32(seed : UInt) -> (Double, UInt) {
  let mut x = seed
  x = x ^ (x << 13)
  x = x ^ (x >> 17)
  x = x ^ (x << 5)
  let r = (x >> 8).reinterpret_as_int().to_double() / 16777216.0
  (r, x)
}

fn pick_glyph(seed : UInt) -> (Int, UInt) {
  let (r, next) = xorshift32(seed)
  let n = GLYPHS.length()
  let idx = dmin((r * n.to_double()).to_int().to_double(), (n - 1).to_double()).to_int()
  (idx, next)
}

fn init_glyphs(seed0 : UInt) -> (Array[Int], UInt) {
  let total = COLS * ROWS
  let glyphs = Array::make(total, -1)
  let mut seed = seed0
  for i = 0; i < total; i = i + 1 {
    let (r, s1) = xorshift32(seed)
    seed = s1
    if r < DENSITY {
      let (g, s2) = pick_glyph(seed)
      glyphs[i] = g
      seed = s2
    } else {
      glyphs[i] = -1
    }
  }
  (glyphs, seed)
}

fn morph_glyphs(glyphs : Array[Int], seed0 : UInt) -> (Array[Int], UInt) {
  let out = glyphs.copy()
  let len = out.length()
  if len == 0 {
    return (out, seed0)
  }
  let n = dmax((len.to_double() * 0.004).to_int().to_double(), 4.0).to_int()
  let mut seed = seed0
  for _k = 0; _k < n; _k = _k + 1 {
    let (r1, s1) = xorshift32(seed)
    seed = s1
    let idx = dmin((r1 * len.to_double()).to_int().to_double(), (len - 1).to_double()).to_int()
    if out[idx] < 0 {
      let (rd, s2) = xorshift32(seed)
      seed = s2
      if rd < DENSITY {
        let (g, s3) = pick_glyph(seed)
        out[idx] = g
        seed = s3
      } else {
        out[idx] = -1
      }
    } else {
      let (rc, s2) = xorshift32(seed)
      seed = s2
      if rc < 0.18 {
        out[idx] = -1
      } else {
        let (g, s3) = pick_glyph(seed)
        out[idx] = g
        seed = s3
      }
    }
  }
  (out, seed)
}

/// How far `(u, v)` in the band (0..1) is outside the ellipses round its heading
/// and its button: below 1 inside one.
fn clear_of_copy(u : Double, v : Double) -> Double {
  let ellipse = fn(cx : Double, cy : Double, rx : Double, ry : Double) -> Double {
    let a = (u - cx) / rx
    let b = (v - cy) / ry
    (a * a + b * b).sqrt()
  }
  dmin(ellipse(0.27, 0.5, 0.29, 0.5), ellipse(0.885, 0.5, 0.12, 0.42))
}

fn glyph_char(g : Int) -> String {
  GLYPHS[g:g + 1].to_owned()
}

/// `paint_field` upstream: band glyphs in `b`, brightening within `reach` of
/// `pointer` (window px).
fn paint_band_field(
  b : @demos.RectF,
  p : @demos.Painter,
  glyphs : Array[Int],
  pointer_x : Double,
  pointer_y : Double,
  reach : Double
) -> Unit {
  let cell = b.w / COLS.to_double()
  let reach2 = reach * reach
  for i = 0; i < glyphs.length(); i = i + 1 {
    let g = glyphs[i]
    if g < 0 {
      continue
    }
    let col = i % COLS
    let row = i / COLS
    let e = clear_of_copy(
      (col.to_double() + 0.5) / COLS.to_double(),
      (row.to_double() + 0.5) / ROWS.to_double(),
    )
    if e < 0.78 || ((col == 0 || col == COLS - 1) && (row == 0 || row == ROWS - 1)) {
      continue
    }
    let edge = dmin((e - 0.78) / 0.32, 1.0)
    let x = b.x + col.to_double() * cell
    let y = b.y + row.to_double() * cell
    let dx = x + cell * 0.5 - pointer_x
    let dy = y + cell * 0.5 - pointer_y
    let d2 = dx * dx + dy * dy
    let k = if d2 < reach2 {
      dmin(OPACITY + (1.0 - d2 / reach2) * 0.65, 1.0)
    } else {
      OPACITY
    }
    let a = edge * k
    let c : @kit.Rgba = { r: 0.0, g: 1.0, b: 0.255, a }
    p.text(x, y, glyph_char(g), cell * 0.85, c)
  }
}

// ---- CPU evaluation of the `FIELD` shader for software rasters --------------

fn hash21(x : Double, y : Double) -> Double {
  let p3x = @demos.fract(x * 0.1031)
  let p3y = @demos.fract(y * 0.1031)
  let p3z = @demos.fract(x * 0.1031)
  let d = p3x * (p3y + 33.33) + p3y * (p3z + 33.33) + p3z * (p3x + 33.33)
  let qx = p3x + d
  let qy = p3y + d
  let qz = p3z + d
  @demos.fract((qx + qy) * qz)
}

fn value_noise(x : Double, y : Double) -> Double {
  let ix = @math.floor(x)
  let iy = @math.floor(y)
  let fx = x - ix
  let fy = y - iy
  let a = hash21(ix, iy)
  let b = hash21(ix + 1.0, iy)
  let c = hash21(ix, iy + 1.0)
  let d = hash21(ix + 1.0, iy + 1.0)
  let ux = fx * fx * (3.0 - 2.0 * fx)
  let uy = fy * fy * (3.0 - 2.0 * fy)
  (a * (1.0 - ux) + b * ux) + (c - a) * uy * (1.0 - ux) + (d - b) * ux * uy
}

fn fbm(x0 : Double, y0 : Double) -> Double {
  let mut v = 0.0
  let mut a = 0.5
  let mut px = x0
  let mut py = y0
  for _i = 0; _i < 5; _i = _i + 1 {
    v += a * value_noise(px, py)
    px *= 2.05
    py *= 2.05
    a *= 0.5
  }
  v
}

/// Luminance of `palette(scene(...))` (the `gray` base sampled at cell centre).
fn scene_lum(
  uvx : Double,
  uvy : Double,
  ar_x : Double,
  pix_x : Double,
  pix_y : Double,
  t : Double
) -> Double {
  let px = (uvx - 0.5) * ar_x
  let py = uvy - 0.5
  let l1 = fbm(px * 1.7 + t * 0.032, py * 1.7 + t * 0.012)
  let l2 = fbm(px * 2.3 - t * 0.018 + 3.7, py * 2.3 + t * 0.024 + 1.4)
  let warp = fbm(
    px * 1.4 + l1 * 1.8 + t * 0.015,
    py * 1.4 + l2 * 1.4 + t * 0.015,
  )
  let mut mixed = l1 * 0.42 + l2 * 0.32 + warp * 0.26
  mixed *= 1.0 - @demos.smoothstep(0.42, 0.92, (px * px + py * py).sqrt())
  mixed = (mixed + (hash21(pix_x + t * 47.0, pix_y + t * 47.0) - 0.5) * 0.022).clamp(min=0.0, max=1.0)
  let sc = mixed
  let k_mid = @demos.smoothstep(0.52, 1.0, sc)
  let k_base = @demos.smoothstep(0.0, 0.68, sc)
  let mr = 0.028 * (1.0 - k_mid) + 0.05 * k_mid
  let mg = 0.082 * (1.0 - k_mid) + 0.14 * k_mid
  let mb = 0.05 * (1.0 - k_mid) + 0.085 * k_mid
  let pr = 0.008 * (1.0 - k_base) + mr * k_base
  let pg = 0.016 * (1.0 - k_base) + mg * k_base
  let pb = 0.011 * (1.0 - k_base) + mb * k_base
  pr * 0.299 + pg * 0.587 + pb * 0.114
}

/// Glyph index `0..9` for `gray` (`0` is blank, `1..9` are the 25-bit masks).
fn glyph_id_for(gray : Double) -> Int {
  let mut id = 0
  if gray > 0.05 {
    id = 1
  }
  if gray > 0.15 {
    id = 2
  }
  if gray > 0.25 {
    id = 3
  }
  if gray > 0.35 {
    id = 4
  }
  if gray > 0.45 {
    id = 5
  }
  if gray > 0.55 {
    id = 6
  }
  if gray > 0.65 {
    id = 7
  }
  if gray > 0.75 {
    id = 8
  }
  if gray > 0.85 {
    id = 9
  }
  id
}

let bit_glyphs : Array[Int] = [
  0, 4194304, 131200, 4329604, 14815374, 4357252, 15255086, 4532014, 11512810, 27141542,
]

fn make_bit_lut() -> Array[Int] {
  let lut = Array::make(10 * 25, 0)
  for g = 0; g < 10; g = g + 1 {
    let n = bit_glyphs[g]
    for p = 0; p < 25; p = p + 1 {
      lut[g * 25 + p] = (n >> p) & 1
    }
  }
  lut
}

let bit_lut : Array[Int] = make_bit_lut()

priv struct BgCache {
  key : Array[Double]
  bytes : Bytes
  iw : Int
  ih : Int
}

let g_bg_cache : Ref[BgCache?] = Ref(None)

priv struct VigCache {
  key : Array[Double]
  vig : Array[Double]
}

let g_vig_cache : Ref[VigCache?] = Ref(None)

fn vignette_for(iw : Int, ih : Int, w : Double, h : Double) -> Array[Double] {
  let key : Array[Double] = [w, h, iw.to_double(), ih.to_double()]
  match g_vig_cache.val {
    Some(c) =>
      if c.key == key {
        return c.vig
      }
    None => ()
  }
  let vig = Array::make(iw * ih, 1.0)
  let sx = w / iw.to_double()
  let sy = h / ih.to_double()
  for j = 0; j < ih; j = j + 1 {
    let uv_y = (j.to_double() + 0.5) * sy / h - 0.5
    for i = 0; i < iw; i = i + 1 {
      let uv_x = (i.to_double() + 0.5) * sx / w - 0.5
      vig[i + j * iw] = (1.0 - (uv_x * uv_x + uv_y * uv_y).sqrt() * 0.28 * 1.2).clamp(min=0.0, max=1.0)
    }
  }
  g_vig_cache.val = Some({ key, vig })
  vig
}

fn unorm8(v : Double) -> Byte {
  let c = v.clamp(min=0.0, max=1.0)
  (c * 255.0 + 0.5).to_int().to_byte()
}

/// Paints `FIELD` over `(x, y, w, h)` on a software raster using `floats`
/// `[t, pointer_local_x, pointer_local_y, glow, logical_w]`. Exact `effect(p)`
/// math; work that is constant per cell or per pixel position is precomputed.
fn paint_bg_cpu(
  raster : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  floats : Array[Double]
) -> Unit {
  let iw = dmax(@math.ceil(w), 1.0).to_int()
  let ih = dmax(@math.ceil(h), 1.0).to_int()
  let key : Array[Double] = [w, h, floats[0], floats[1], floats[2], floats[3], floats[4]]
  match g_bg_cache.val {
    Some(c) =>
      if c.iw == iw && c.ih == ih && c.key == key {
        raster.image(x, y, w, h, c.bytes, c.iw, c.ih, nearest=true)
        return
      }
    None => ()
  }
  let t = floats[0]
  let mx_u = floats[1]
  let my_u = floats[2]
  let glow = floats[3]
  let u4 = floats[4]
  let bw = w
  let bh = h
  let s = bw / dmax(u4, 1.0)
  let cell = 13.0 * s
  let ar_x = bw / bh
  let ncols = @math.ceil(bw / cell).to_int() + 2
  let nrows = @math.ceil(bh / cell).to_int() + 2
  let ncells = ncols * nrows
  let cell_gray = Array::make(ncells, 0.0)
  let cell_gid = Array::make(ncells, 0)
  let cell_cr = Array::make(ncells, 0.0)
  let cell_cg = Array::make(ncells, 0.0)
  let cell_cb = Array::make(ncells, 0.0)
  for cy = 0; cy < nrows; cy = cy + 1 {
    let centre_y = (cy.to_double() + 0.5) * cell
    for cx = 0; cx < ncols; cx = cx + 1 {
      let centre_x = (cx.to_double() + 0.5) * cell
      let idx = cx + cy * ncols
      let g = scene_lum(centre_x / bw, centre_y / bh, ar_x, centre_x / s, centre_y / s, t)
      cell_gray[idx] = g
      cell_gid[idx] = glyph_id_for(g)
      let lit = (0.55 + g * 1.35) * g * 1.5
      cell_cr[idx] = 0.180 * lit
      cell_cg[idx] = 0.490 * lit
      cell_cb[idx] = 0.310 * lit
    }
  }
  let vig = vignette_for(iw, ih, w, h)
  let sx_scale = bw / iw.to_double()
  let sy_scale = bh / ih.to_double()
  let inv_cell = 1.0 / cell
  // Per-row scan term and 5x5 sub-pixel offsets (`-100` when outside 0..4).
  let scan_row = Array::make(ih, 0.0)
  let qoff_y = Array::make(ih, -100)
  let cj_row = Array::make(ih, 0)
  for j = 0; j < ih; j = j + 1 {
    let p_y = (j.to_double() + 0.5) * sy_scale
    let sv = @math.sin(p_y / s * 3.14159 * 2.0) * 0.5 + 0.5
    scan_row[j] = @math.pow(dmax(sv, 0.0), 1.5) * 0.07 * 0.15
    let qy = @math.floor((p_y * inv_cell - @math.floor(p_y * inv_cell)) * 2.0 * 4.0 - 4.0 + 2.5).to_int()
    if qy >= 0 && qy <= 4 {
      qoff_y[j] = qy * 5
    }
    cj_row[j] = dmin(dmax(@math.floor(p_y * inv_cell), 0.0), (nrows - 1).to_double()).to_int() * ncols
  }
  let qx_arr = Array::make(iw, -100)
  let ci_col = Array::make(iw, 0)
  for i = 0; i < iw; i = i + 1 {
    let p_x = (i.to_double() + 0.5) * sx_scale
    let lx = p_x * inv_cell - @math.floor(p_x * inv_cell)
    let qx = @math.floor(lx * 2.0 * 4.0 - 4.0 + 2.5).to_int()
    if qx >= 0 && qx <= 4 {
      qx_arr[i] = qx
    }
    ci_col[i] = dmin(dmax(@math.floor(p_x * inv_cell), 0.0), (ncols - 1).to_double()).to_int()
  }
  // Halo is non-zero only within 0.32*bh px of (mx_u*s, my_u*s) and outside the
  // inner fade disc of radius 0.18*bh around the box centre.
  let has_halo = glow > 0.001
  let pm_x = mx_u * s
  let pm_y = my_u * s
  let hr = 0.32 * bh
  let hx0 = if has_halo {
    dmax(0.0, @math.floor((pm_x - hr - 2.0) / sx_scale)).to_int()
  } else {
    iw
  }
  let hx1 = if has_halo {
    dmin((iw - 1).to_double(), @math.ceil((pm_x + hr + 2.0) / sx_scale)).to_int()
  } else {
    -1
  }
  let hy0 = if has_halo {
    dmax(0.0, @math.floor((pm_y - hr - 2.0) / sy_scale)).to_int()
  } else {
    ih
  }
  let hy1 = if has_halo {
    dmin((ih - 1).to_double(), @math.ceil((pm_y + hr + 2.0) / sy_scale)).to_int()
  } else {
    -1
  }
  let m_u_x = mx_u * s / bw
  let m_u_y = my_u * s / bh
  let inv_bw = 1.0 / bw
  let inv_bh = 1.0 / bh
  let buf : FixedArray[Byte] = FixedArray::make(iw * ih * 4, b'\x00')
  for j = 0; j < ih; j = j + 1 {
    let p_y = (j.to_double() + 0.5) * sy_scale
    let uv_y = p_y * inv_bh
    let qoff_j = qoff_y[j]
    let scan = scan_row[j]
    let row_c = cj_row[j]
    let vrow = j * iw
    let orow = j * iw * 4
    for i = 0; i < iw; i = i + 1 {
      let o = orow + i * 4
      buf[o + 3] = b'\xff'
      let ci = ci_col[i]
      let cell_idx = ci + row_c
      let bit_idx = qoff_j + qx_arr[i]
      if i >= hx0 && i <= hx1 && j >= hy0 && j <= hy1 {
        let p_x = (i.to_double() + 0.5) * sx_scale
        let uv_x = p_x * inv_bw
        let dxh = (uv_x - m_u_x) * ar_x
        let dyh = uv_y - m_u_y
        let halo = @demos.smoothstep(0.32, 0.0, (dxh * dxh + dyh * dyh).sqrt())
        if halo > 0.0 {
          let fade = @demos.smoothstep(
            0.18,
            0.42,
            ((uv_x - 0.5) * ar_x * ((uv_x - 0.5) * ar_x) + (uv_y - 0.5) * (uv_y - 0.5)).sqrt(),
          )
          let boost = halo * glow * fade
          if boost > 0.0 {
            let gray = (cell_gray[cell_idx] + boost * 0.9).clamp(min=0.0, max=1.0)
            let gid = glyph_id_for(gray)
            let ch = if bit_idx >= 0 { bit_lut[gid * 25 + bit_idx].to_double() } else { 0.0 }
            let lit_scale = (0.55 + gray * 1.35) * ch * gray * 1.5
            let bloom = boost * 0.45
            let v = vig[i + vrow]
            buf[o] = unorm8((0.310 * lit_scale + 0.310 * bloom - scan) * v)
            buf[o + 1] = unorm8((0.490 * lit_scale + 0.490 * bloom - scan) * v)
            buf[o + 2] = unorm8((0.180 * lit_scale + 0.180 * bloom - scan) * v)
            continue
          }
        }
      }
      // Outside the halo (or zero boost there): boost == 0, gray == cell base.
      if bit_idx >= 0 && bit_lut[cell_gid[cell_idx] * 25 + bit_idx] == 1 {
        let v = vig[i + vrow]
        buf[o] = unorm8((cell_cb[cell_idx] - scan) * v)
        buf[o + 1] = unorm8((cell_cg[cell_idx] - scan) * v)
        buf[o + 2] = unorm8((cell_cr[cell_idx] - scan) * v)
      }
    }
  }
  let bytes = Bytes::from_array(buf)
  g_bg_cache.val = Some({ key, bytes, iw, ih })
  raster.image(x, y, w, h, bytes, iw, ih, nearest=true)
}

// ---- model / update ---------------------------------------------------------

#derive(Eq)
priv struct Model {
  pointer_x : Double
  pointer_y : Double
  inside : Bool
  glow : Double
  last : Double
  glyphs : Array[Int]
  morphed : Double
  seed : UInt
  hover_card : Int
  vp_w : Double
  vp_h : Double
}

priv enum Msg {
  Frame
  Moved(Double, Double)
  Left
  CardHover(Int, Bool)
  Resized(Double, Double)
}

fn init_model() -> Model {
  let now = @demos.now()
  let (glyphs, seed) = init_glyphs(SEED_INIT)
  let (vpw, vph) = @demos.size_arg(DESIGN_W.to_int(), DESIGN_H.to_int())
  {
    pointer_x: -10000.0,
    pointer_y: -10000.0,
    inside: false,
    glow: 0.0,
    last: now,
    glyphs,
    morphed: now,
    seed,
    hover_card: -1,
    vp_w: vpw.to_double(),
    vp_h: vph.to_double(),
  }
}

/// Top-of-render state advance from upstream `Render::render` (glow `approach`
/// and band morph on `1 / MORPH_HZ`).
fn step_time(m : Model, t : Double) -> Model {
  let dt = (t - m.last).clamp(min=0.0, max=0.1)
  let glow = @demos.approach(m.glow, if m.inside {
    1.0
  } else {
    0.0
  }, GLOW_RATE, dt)
  if t - m.morphed > 1.0 / MORPH_HZ {
    let (glyphs, seed) = morph_glyphs(m.glyphs, m.seed)
    { ..m, glow, last: t, morphed: t, glyphs, seed }
  } else {
    { ..m, glow, last: t }
  }
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => (step_time(m, @demos.now()), @cmd.none)
    Moved(x, y) => {
      let m1 = step_time(m, @demos.now())
      ({ ..m1, pointer_x: x, pointer_y: y, inside: true }, @cmd.none)
    }
    Left => {
      let m1 = step_time(m, @demos.now())
      ({ ..m1, inside: false }, @cmd.none)
    }
    CardHover(i, on) =>
      (
        {
          ..m,
          hover_card: if on {
            i
          } else if m.hover_card == i {
            -1
          } else {
            m.hover_card
          },
        },
        @cmd.none,
      )
    Resized(w, h) => ({ ..m, vp_w: w, vp_h: h }, @cmd.none)
  }
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_resize(@cmd.Emit(fn(v : @common.Viewport) { emit(Resized(v.width, v.height)) })),
  ])
}

// ---- styles (translated from const CSS through rem_css + Fit) ----------------

fn rise_anim(s : Double, delay_ms : Int) -> @style.Animation {
  let kf = @style.Keyframes::new("rise", [
    (
      0.0,
      Style::new().opacity(0.0).transform(
        @style.Transform::from_funcs([
          @style.TransformFunc::TranslateY(Dim::px(18.0 * s)),
        ]),
      ),
    ),
    (
      1.0,
      Style::new().opacity(1.0).transform(
        @style.Transform::from_funcs([
          @style.TransformFunc::TranslateY(Dim::px(0.0)),
        ]),
      ),
    ),
  ])
  @style.Animation::new(
    kf,
    700,
    easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
    delay_ms=delay_ms,
    fill_mode=@style.FillMode::Backwards,
  )
}

fn body_style(s : Double) -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .shrink(0.0)
    .relative()
    .margin(Edge::all(0.0))
    .overflow(@style.Overflow::Hidden)
    .bg(Color::rgb(0, 0, 0))
    .color(Color::rgb(215, 228, 220))
    .font_family(BODY_FONT)
    .font_size(16.0 * s)
    .line_height(1.2)
}

fn bg_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
}

fn page_style(fit : Fit) -> Style {
  Style::new()
    .absolute()
    .left(fit.ox * fit.scale)
    .top(fit.oy * fit.scale)
    .width(DESIGN_W * fit.scale)
    .height(DESIGN_H * fit.scale)
}

fn nav_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(80.0 * s)
    .top(34.0 * s)
    .width(1120.0 * s)
    .height(44.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
    .animation(rise_anim(s, 0))
}

fn logo_style(s : Double) -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .font_family(MONO_FONT)
    .font_size(15.0 * s)
    .font_weight(700.0)
    .letter_spacing(0.5 * s)
    .line_height(1.2)
    .color(Color::rgb(232, 245, 236))
}

fn logo_dot_style(s : Double) -> Style {
  Style::new()
    .font_weight(700.0)
    .color(Color::rgb(0, 255, 65))
    .letter_spacing(0.5 * s)
}

fn links_style(s : Double) -> Style {
  Style::new().flex_row().gap(6.0 * s)
}

fn link_style(s : Double) -> Style {
  Style::new()
    .height(40.0 * s)
    .padding(Edge::trbl(0.0, 14.0 * s, 0.0, 14.0 * s))
    .flex_row()
    .align(@style.Align::Center)
    .font_size(13.0 * s)
    .line_height(1.2)
    .color(Color::rgb(141, 165, 151))
    .radius(10.0 * s)
    .transition([@style.Transition::every(150)])
    .hover(
      Style::new()
        .color(Color::rgb(232, 245, 236))
        .bg(Color::rgba(0, 255, 65, 0.06)),
    )
}

fn hero_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(80.0 * s)
    .top(120.0 * s)
    .width(1120.0 * s)
    .flex_col()
    .align(@style.Align::Center)
    .text_align(@style.TextAlign::Center)
}

fn eyebrow_style(s : Double) -> Style {
  Style::new()
    .width(1120.0 * s)
    .flex_row()
    .justify(@style.Justify::Center)
    .font_family(MONO_FONT)
    .font_size(12.0 * s)
    .line_height(1.2)
    .letter_spacing(2.0 * s)
    .color(Color::rgb(0, 255, 65))
    .animation(rise_anim(s, 80))
}

fn h1_style(s : Double) -> Style {
  Style::new()
    .margin(Edge::trbl(16.0 * s, 0.0, 0.0, 0.0))
    .width(760.0 * s)
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(58.0 * s)
    .line_height(1.02)
    .font_weight(700.0)
    .letter_spacing(-2.0 * s)
    .color(Color::rgb(242, 251, 245))
    .text_align(@style.TextAlign::Center)
    .animation(rise_anim(s, 160))
}

fn hero_p_style(s : Double) -> Style {
  Style::new()
    .margin(Edge::trbl(18.0 * s, 0.0, 0.0, 0.0))
    .width(560.0 * s)
    .flex_row()
    .justify(@style.Justify::Center)
    .font_size(16.0 * s)
    .line_height(1.5)
    .color(Color::rgb(141, 165, 151))
    .text_align(@style.TextAlign::Center)
    .animation(rise_anim(s, 240))
}

fn card_shadows(hover : Bool, s : Double) -> Array[@style.Shadow] {
  if hover {
    [
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=Color::rgba(0, 255, 65, 0.22),
      ),
      @style.Shadow::new(
        x=0.0,
        y=20.0 * s,
        blur=52.0 * s,
        spread=0.0,
        color=Color::rgba(0, 0, 0, 0.55),
      ),
    ]
  } else {
    [
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=Color::rgba(255, 255, 255, 0.08),
      ),
      @style.Shadow::new(
        x=0.0,
        y=10.0 * s,
        blur=30.0 * s,
        spread=0.0,
        color=Color::rgba(0, 0, 0, 0.45),
      ),
    ]
  }
}

fn card_transform(s : Double, active : Bool) -> @style.Transform {
  @style.Transform::from_funcs([
    @style.TransformFunc::TranslateY(Dim::px(-4.0 * s)),
    @style.TransformFunc::Scale(if active { 0.96 } else { 1.0 }, if active { 0.96 } else { 1.0 }),
  ])
}

fn card_style(s : Double, i : Int) -> Style {
  let x = 80.0 + i.to_double() * (CARD_W + CARD_GAP)
  Style::new()
    .absolute()
    .left(x * s)
    .top(CARD_Y * s)
    .width(CARD_W * s)
    .height(CARD_H * s)
    .border_box()
    .padding(Edge::all(24.0 * s))
    .radius(18.0 * s)
    .overflow(@style.Overflow::Hidden)
    .bg(Color::rgba(10, 14, 12, 0.78))
    .backdrop_blur(6.0 * s)
    .shadows(card_shadows(false, s))
    .transition([
      @style.Transition::every(200, easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)),
    ])
    .hover(
      Style::new()
        .transform(card_transform(s, false))
        .shadows(card_shadows(true, s)),
    )
    .active(Style::new().transform(card_transform(s, true)))
    .animation(rise_anim(s, 100 + i * 90))
}

fn glow_style(s : Double, gx : Double, gy : Double, hovered : Bool) -> Style {
  let st = Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(CARD_W * s)
    .height(CARD_H * s)
    .opacity(if hovered { 1.0 } else { 0.0 })
    .transition([@style.Transition::every(200)])
    .pointer_events(false)
  if gx >= 0.0 && gx < CARD_W && gy >= 0.0 && gy < CARD_H {
    st.bg_paint(
      @style.Paint::RadialGradient(
        gx / CARD_W * 100.0,
        gy / CARD_H * 100.0,
        220.0 * 2.0 / CARD_H * 100.0,
        [
          { offset: 0.0, color: Color::rgba(0, 255, 65, 0.09) },
          { offset: 0.7, color: Color::rgba(0, 255, 65, 0.0) },
        ],
      ),
    )
  } else {
    st
  }
}

fn card_num_style(s : Double) -> Style {
  Style::new()
    .relative()
    .font_family(MONO_FONT)
    .font_size(12.0 * s)
    .line_height(1.2)
    .color(Color::rgb(0, 255, 65))
    .letter_spacing(1.0 * s)
    .pointer_events(false)
}

fn card_h3_style(s : Double) -> Style {
  Style::new()
    .relative()
    .margin(Edge::trbl(14.0 * s, 0.0, 8.0 * s, 0.0))
    .font_size(21.0 * s)
    .line_height(1.2)
    .font_weight(650.0)
    .color(Color::rgb(242, 251, 245))
    .letter_spacing(-0.4 * s)
    .pointer_events(false)
}

fn card_p_style(s : Double) -> Style {
  Style::new()
    .relative()
    .margin(Edge::all(0.0))
    .font_size(13.5 * s)
    .line_height(1.5)
    .color(Color::rgb(141, 165, 151))
    .pointer_events(false)
}

fn band_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(BAND_X * s)
    .top(BAND_Y * s)
    .width(BAND_W * s)
    .height(BAND_H * s)
    .radius(22.0 * s)
    .bg(Color::rgb(5, 8, 6))
    .shadows([
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=Color::rgba(0, 255, 65, 0.14),
      ),
      @style.Shadow::new(
        x=0.0,
        y=24.0 * s,
        blur=60.0 * s,
        spread=0.0,
        color=Color::rgba(0, 0, 0, 0.6),
      ),
    ])
    .animation(rise_anim(s, 420))
}

fn field_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(BAND_W * s)
    .height(BAND_H * s)
    .pointer_events(false)
}

fn cta_row_style(s : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween)
    .padding(Edge::trbl(0.0, 48.0 * s, 0.0, 48.0 * s))
    .border_box()
}

fn cta_h2_style(s : Double) -> Style {
  Style::new()
    .margin(Edge::all(0.0))
    .font_size(30.0 * s)
    .line_height(1.2)
    .font_weight(700.0)
    .letter_spacing(-0.8 * s)
    .color(Color::rgb(242, 251, 245))
}

fn cta_small_style(s : Double) -> Style {
  Style::new()
    .block()
    .margin(Edge::trbl(6.0 * s, 0.0, 0.0, 0.0))
    .font_size(13.0 * s)
    .line_height(1.2)
    .color(Color::rgb(141, 165, 151))
}

fn btn_shadows(hover : Bool, s : Double) -> Array[@style.Shadow] {
  if hover {
    [
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=Color::rgba(0, 255, 65, 0.8),
      ),
      @style.Shadow::new(
        x=0.0,
        y=10.0 * s,
        blur=40.0 * s,
        spread=0.0,
        color=Color::rgba(0, 255, 65, 0.45),
      ),
    ]
  } else {
    [
      @style.Shadow::new(
        x=0.0,
        y=0.0,
        blur=0.0,
        spread=1.0 * s,
        color=Color::rgba(0, 255, 65, 0.5),
      ),
      @style.Shadow::new(
        x=0.0,
        y=8.0 * s,
        blur=30.0 * s,
        spread=0.0,
        color=Color::rgba(0, 255, 65, 0.25),
      ),
    ]
  }
}

fn btn_style(s : Double) -> Style {
  Style::new()
    .height(48.0 * s)
    .padding(Edge::trbl(0.0, 22.0 * s, 0.0, 22.0 * s))
    .radius(12.0 * s)
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0 * s)
    .bg(Color::rgb(0, 255, 65))
    .color(Color::rgb(2, 16, 6))
    .font_size(14.0 * s)
    .line_height(1.2)
    .font_weight(700.0)
    .shadows(btn_shadows(false, s))
    .transition([
      @style.Transition::new("transform", 150),
      @style.Transition::new("box-shadow", 150),
    ])
    .hover(Style::new().shadows(btn_shadows(true, s)))
    .active(Style::new().scale(0.96))
}

// ---- view / app -------------------------------------------------------------

fn body_attrs(emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build()
    .on_mouse("mousemove", @cmd.Emit(fn(m : @common.Mouse) {
      let p = m.client_pos()
      emit(Moved(p.x, p.y))
    }))
    .on_mouseleave(fn(_d) { emit(Left) })
}

fn card_hover_attrs(emit : @cmd.Emit[Msg], i : Int) -> @html.Attrs {
  @html.Attrs::build()
    .on_mouseenter(fn(_d) { emit(CardHover(i, true)) })
    .on_mouseleave(fn(_d) { emit(CardHover(i, false)) })
}

fn card_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  fit : Fit,
  i : Int,
  num : String,
  title : String,
  body : String
) -> Html {
  let x = 80.0 + i.to_double() * (CARD_W + CARD_GAP)
  let dx = m.pointer_x / fit.scale - fit.ox
  let dy = m.pointer_y / fit.scale - fit.oy
  let gx = dx - x
  let gy = dy - CARD_Y
  @html.div(id="card" + i.to_string(), style=card_style(fit.scale, i), attrs=card_hover_attrs(emit, i), [
    @html.div(style=glow_style(fit.scale, gx, gy, m.hover_card == i), [@html.nothing]),
    @html.div(style=card_num_style(fit.scale), num),
    @html.h3(style=card_h3_style(fit.scale), title),
    @html.p(style=card_p_style(fit.scale), body),
  ])
}

fn view(m : Model, emit : @cmd.Emit[Msg], fx : @demos.Fx) -> Html {
  let fit = fit_of(m.vp_w, m.vp_h)
  let s = fit.scale
  let glow = m.glow
  let px = m.pointer_x
  let py = m.pointer_y
  let bg = @ui.canvas(
    "ascii-bg",
    fn(raster, x, y, w, h) {
      let floats = [@demos.now(), px - x, py - y, glow, w]
      if !fx.draw(raster, x, y, w, h, floats) {
        paint_bg_cpu(raster, x, y, w, h, floats)
      }
    },
    style=bg_style(),
  )
  let nav = @html.div(style=nav_style(s), [
    @html.div(style=logo_style(s), [
      @html.text("kai"),
      @html.b(style=logo_dot_style(s), "."),
      @html.text("vance"),
    ]),
    @html.div(style=links_style(s), [
      @html.div(style=link_style(s), "Work"),
      @html.div(style=link_style(s), "Writing"),
      @html.div(style=link_style(s), "Stack"),
      @html.div(style=link_style(s), "Contact"),
    ]),
  ])
  let hero = @html.div(style=hero_style(s), [
    @html.div(style=eyebrow_style(s), "> AI FULLSTACK ENGINEER · PORTO · REMOTE"),
    @html.h1(style=h1_style(s), "I build agent systems that actually ship."),
    @html.p(style=hero_p_style(s), "Twelve years of product engineering. Now: agents, realtime sync and the boring infrastructure that keeps both alive at 3 a.m."),
  ])
  let cs = cards()
  let card_kids : Array[Html] = []
  for i = 0; i < cs.length(); i = i + 1 {
    let (num, title, body) = cs[i]
    card_kids.push(card_view(m, emit, fit, i, num, title, body))
  }
  let band_kids : Array[Html] = [
    @demos.kit_canvas(
      "ascii-band-field",
      fn(b, p) {
        paint_band_field(b, p, m.glyphs, m.pointer_x, m.pointer_y, REACH * s)
      },
      style=field_style(s),
    ),
    @html.div(style=cta_row_style(s), [
      @html.div(style=Style::new(), [
        @html.h2(style=cta_h2_style(s), "Have something hard? Let's build it."),
        @html.small(style=cta_small_style(s), "Two slots open for Q1 · replies within a day"),
      ]),
      @html.div(id="cta", style=btn_style(s), [
        @html.text("Start a project"),
        @html.span(style=Style::new().pointer_events(false), "→"),
      ]),
    ]),
  ]
  let page_kids : Array[Html] = [nav, hero]
  for k in card_kids {
    page_kids.push(k)
  }
  page_kids.push(
    @html.div(id="band", style=band_style(s), band_kids),
  )
  let page = @html.div(style=page_style(fit), page_kids)
  @html.body(style=body_style(s), attrs=body_attrs(emit), [bg, page])
}

fn field_fx() -> @demos.Fx {
  @demos.Fx::new("ascii-field", FIELD, 5, (2, 6, 4))
}

fn ascii_app_with_fx(fx : @demos.Fx) -> @ui.App {
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit, fx) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: Color::rgb(0, 0, 0),
    fg: Color::rgb(215, 228, 220),
    font_size: 16.0,
    font_family: BODY_FONT,
    line_height: 1.2,
  }
}

// ---- storyboard and GPU stills ----------------------------------------------

fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 200, 500, 1000])
  let (x, y) = s.centre("card1")
  let _ = s.hover_at(x - 60.0, y - 30.0)
  s.play("01-card", [0, 250])
  let (bx, by) = s.centre("band")
  let _ = s.hover_at(bx - 200.0, by)
  s.play("02-band", [0, 1200])
  let _ = s.hover("cta")
  s.play("03-cta", [0, 200])
  let _ = s.hover_at(-60.0, -60.0)
  s.play("04-leave", [0, 120, 400])
}

fn render_stills(fx : @demos.Fx, dir : String) -> Unit {
  let w = 1280
  let h = 800
  let stills : Array[(String, Array[Double])] = [
    ("rest", [6.0, 640.0, 400.0, 0.0, 1280.0]),
    ("glow-left", [6.0, 260.0, 300.0, 1.0, 1280.0]),
    ("glow-right", [9.0, 1050.0, 620.0, 1.0, 1280.0]),
    ("glow-centre", [9.0, 640.0, 400.0, 1.0, 1280.0]),
  ]
  match @kit.Raster::new(w, h) {
    Some(r) => {
      r.set_alpha(true)
      for item in stills {
        let (name, floats) = item
        r.clear(0, 0, w, h)
        if !fx.draw(r, 0.0, 0.0, w.to_double(), h.to_double(), floats) {
          paint_bg_cpu(r, 0.0, 0.0, w.to_double(), h.to_double(), floats)
        }
        match r.pixels() {
          Some(px) => {
            let _ = @demos.save_png(dir + "/" + name + ".png", w, h, px)
          }
          None => ()
        }
      }
      let _ = r.free()
    }
    None => ()
  }
}

fn main {
  let fx = field_fx()
  @demos.run_app(
    ascii_app_with_fx(fx),
    title="BUI · ASCII Field",
    width=DESIGN_W.to_int(),
    height=DESIGN_H.to_int(),
    theme=demo_theme(),
    story=story,
    frames=fn(dir) { render_stills(fx, dir) },
  )
}
