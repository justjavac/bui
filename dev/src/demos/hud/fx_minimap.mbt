// Shader Fx instances (exact upstream Fx::new arguments: 0 input textures,
// 2 floats, fallback RGB [6,6,0] for SCREEN and [28,26,0] for MINIMAP), a
// deterministic CPU evaluation of MINIMAP's GLSL math used as its software
// fallback bitmap, and the two-shader `--frames` stills renderer.

fn screen_fx() -> @demos.Fx {
  @demos.Fx::new("hud-screen", SCREEN, 2, (6, 6, 0))
}

fn minimap_fx() -> @demos.Fx {
  @demos.Fx::new("hud-minimap", MINIMAP, 2, (28, 26, 0))
}

fn abs_d(x : Double) -> Double {
  if x < 0.0 { 0.0 - x } else { x }
}

fn gl_fract(x : Double) -> Double {
  x - @math.floor(x)
}

fn gl_step(edge : Double, x : Double) -> Double {
  if x < edge { 0.0 } else { 1.0 }
}

fn gl_smoothstep(e0 : Double, e1 : Double, x : Double) -> Double {
  let d = e1 - e0
  let t = if abs_d(d) < 0.0000000001 {
    if x < e0 { 0.0 } else { 1.0 }
  } else {
    clamp_d((x - e0) / d, 0.0, 1.0)
  }
  t * t * (3.0 - 2.0 * t)
}

fn gl_hash(x : Double, y : Double) -> Double {
  gl_fract(@math.sin(x * 127.1 + y * 311.7) * 43758.5453)
}

fn mix3(
  a : (Double, Double, Double),
  b : (Double, Double, Double),
  t : Double,
) -> (Double, Double, Double) {
  (
    a.0 + (b.0 - a.0) * t,
    a.1 + (b.1 - a.1) * t,
    a.2 + (b.2 - a.2) * t,
  )
}

/// Evaluates MINIMAP `effect(p)` at local box pixel `(px, py)` (`box_size = (bw, bh)`)
/// with `U[0] = t`, `U[1] = secure_f` (1.0 or 0.0). Returns straight RGB (alpha 1).
fn minimap_rgb(
  px : Double,
  py : Double,
  bw : Double,
  bh : Double,
  t : Double,
  secure_f : Double,
) -> (Double, Double, Double) {
  let y : (Double, Double, Double) = (0.95, 0.9, 0.0)
  let cy : (Double, Double, Double) = (0.25, 0.75, 1.0)
  let uvx = px / bw
  let uvy = py / bh
  let aspect = bw / bh
  let qx = (uvx - 0.55) * aspect
  let qy = (uvy - 0.45) * 1.0

  // city blocks, turned 35 degrees, drifting as you walk
  let ca = 0.82
  let sa = 0.572
  let wx = qx
  let wy = qy + t * 0.012
  let mx = (ca * wx - sa * wy) * 4.2
  let my = (sa * wx + ca * wy) * 4.2
  let idx = @math.floor(mx)
  let idy = @math.floor(my)
  let fx = gl_fract(mx) - 0.5
  let fy = gl_fract(my) - 0.5
  let h = gl_hash(idx, idy)
  let szx = 0.3 + 0.12 * h
  let szy = 0.27 + 0.16 * gl_hash(idx + 3.1, idy + 3.1)
  let dd = dmax(abs_d(fx) - szx, abs_d(fy) - szy)
  let on = gl_step(0.22, h)
  let blk = on * (0.07 * gl_step(dd, 0.0) + 0.5 * gl_smoothstep(0.018, 0.0, abs_d(dd)))
  let stripe = 0.25 *
    on *
    gl_step(0.75, h) *
    gl_step(dd, -0.05) *
    gl_step(0.8, gl_fract(fx * 9.0))
  let yb = blk + stripe
  let mut cr = y.0 * yb
  let mut cg = y.1 * yb
  let mut cb = y.2 * yb

  // range rings and the sweep
  let r = (qx * qx + qy * qy).sqrt()
  let rk = 0.12 * gl_smoothstep(0.006, 0.0, abs_d(gl_fract(r * 3.2) - 0.5) - 0.49)
  cr = cr + y.0 * rk
  cg = cg + y.1 * rk
  cb = cb + y.2 * rk
  let ang = @math.atan2(qx, qy) / 6.2831853 + 0.5
  let sweep = gl_fract(ang - t * 0.3)
  let u1 = 1.0 - sweep
  let u2 = u1 * u1
  let s8 = u2 * u2 * u2 * u2
  let swk = s8 * 0.32
  let sc = mix3(y, cy, secure_f)
  cr = cr + sc.0 * swk
  cg = cg + sc.1 * swk
  cb = cb + sc.2 * swk

  // blips: a few blocks light as the sweep passes
  let bidx = @math.floor(qx * 6.0)
  let bidy = @math.floor(qy * 6.0)
  let bfx = gl_fract(qx * 6.0) - 0.5
  let bfy = gl_fract(qy * 6.0) - 0.5
  let bl_dist = (bfx * bfx + bfy * bfy).sqrt()
  let bl = gl_step(0.93, gl_hash(bidx + 17.0, bidy + 17.0)) *
    gl_smoothstep(0.12, 0.0, bl_dist)
  let since = gl_fract(
    @math.atan2(bidx + 0.5, bidy + 0.5) / 6.2831853 + 0.5 - t * 0.3,
  )
  let su = 1.0 - since
  let blk2 = bl * (su * su * su) * 1.4
  cr = cr + 1.0 * blk2
  cg = cg + 0.35 * blk2
  cb = cb + 0.3 * blk2

  // you: a cone of view and a triangle
  let ox = qx - -0.02
  let oy = qy - 0.06
  let view = @math.atan2(ox, oy)
  let olen = (ox * ox + oy * oy).sqrt()
  let cone = gl_smoothstep(0.5, 0.0, abs_d(view + 0.9)) *
    gl_smoothstep(0.32, 0.0, olen)
  let ck = cone * 0.45
  cr = cr + cy.0 * ck
  cg = cg + cy.1 * ck
  cb = cb + cy.2 * ck
  let tqx = ox * 22.0
  let tqy = oy * 22.0
  let tri = dmax(abs_d(tqx) * 0.866 + tqy * 0.5, 0.0 - tqy) - 0.5
  let tc = mix3((cr, cg, cb), cy, gl_smoothstep(0.08, 0.0, abs_d(tri)) * 0.9)
  cr = tc.0
  cg = tc.1
  cb = tc.2

  // the noise you are making: rings off a point to the west
  let sx = qx - -0.33
  let sy = qy - 0.12
  let slen = (sx * sx + sy * sy).sqrt()
  let ns1 = gl_smoothstep(0.03, 0.0, slen)
  cr = cr + y.0 * ns1
  cg = cg + y.1 * ns1
  cb = cb + y.2 * ns1
  let ring = gl_fract(slen * 7.0 - t * 1.2)
  let ns2 = 0.4 *
    gl_smoothstep(0.1, 0.0, abs_d(ring - 0.5) - 0.4) *
    gl_smoothstep(0.2, 0.0, slen) *
    gl_step(0.0, sx)
  cr = cr + y.0 * ns2
  cg = cg + y.1 * ns2
  cb = cb + y.2 * ns2

  let scan = 0.85 + 0.15 * @math.sin(py * 3.14159)
  (cr * scan, cg * scan, cb * scan)
}

fn u8_of(v : Double) -> Byte {
  (clamp_d(v, 0.0, 1.0) * 255.0 + 0.5).to_int().to_byte()
}

fn minimap_cpu_rgba(w : Int, h : Int, t : Double, secure : Bool) -> Bytes {
  let bw = if w > 0 { w } else { 1 }
  let bh = if h > 0 { h } else { 1 }
  let n = bw * bh
  let buf = FixedArray::make(n * 4, b'\xff')
  let sec_f = if secure { 1.0 } else { 0.0 }
  for y = 0; y < bh; y = y + 1 {
    let py = y.to_double() + 0.5
    for x = 0; x < bw; x = x + 1 {
      let px = x.to_double() + 0.5
      let c = minimap_rgb(px, py, bw.to_double(), bh.to_double(), t, sec_f)
      let o = (y * bw + x) * 4
      buf[o] = u8_of(c.0)
      buf[o + 1] = u8_of(c.1)
      buf[o + 2] = u8_of(c.2)
      buf[o + 3] = b'\xff'
    }
  }
  Bytes::makei(n * 4, fn(i) { buf[i] })
}

/// One-entry memo for the CPU GLSL minimap bitmap (~30 Hz time quantisation).
/// Pure deterministic function of virtual clock time and `secure`.
priv struct MinimapCache {
  mut key_t : Int
  mut key_sec : Bool
  mut key_w : Int
  mut key_h : Int
  mut valid : Bool
  mut bytes : Bytes
}

fn MinimapCache::new() -> MinimapCache {
  {
    key_t: 0,
    key_sec: false,
    key_w: 0,
    key_h: 0,
    valid: false,
    bytes: b"",
  }
}

fn MinimapCache::rgba(
  self : MinimapCache,
  w : Int,
  h : Int,
  t : Double,
  secure : Bool,
) -> Bytes {
  let tq = @math.floor(t * 30.0 + 0.0001).to_int()
  if self.valid && self.key_t == tq && self.key_sec == secure && self.key_w == w &&
    self.key_h == h {
    return self.bytes
  }
  let b = minimap_cpu_rgba(w, h, tq.to_double() / 30.0, secure)
  self.key_t = tq
  self.key_sec = secure
  self.key_w = w
  self.key_h = h
  self.valid = true
  self.bytes = b
  b
}

/// Minimap canvas: emits `Painter::effect` with the `MINIMAP` `Fx` (runs the GLSL
/// on GPU canvas surfaces) with a CPU-evaluated GLSL bitmap as software fallback,
/// plus non-shader `Painter` reticle ticks drawn over both paths.
fn minimap_canvas(
  fx : @demos.Fx,
  secure : Bool,
  cache : MinimapCache,
) -> @ui.Html {
  @demos.kit_canvas(
    "hud-minimap-canvas",
    fn(b, p) {
      let t = @demos.now()
      let w = if b.w.to_int() > 0 { b.w.to_int() } else { 1 }
      let h = if b.h.to_int() > 0 { b.h.to_int() } else { 1 }
      let fb = @kit.ImageSource::Pixels(cache.rgba(w, h, t, secure), w, h)
      p.effect(b, fx.id(), [], minimap_uniforms(t, secure), fallback=fb)
      let bw = b.w
      let bh = b.h
      let cx = b.x + bw / 2.0
      let cy = b.y + bh / 2.0
      let cy_col = @demos.rgba(0x5ef6ff88U)
      let y_col = @demos.rgba(0xf3e600a6U)
      // edge midpoint reticle ticks
      p.line([(cx, b.y), (cx, b.y + 7.0)], cy_col, 1.0)
      p.line([(cx, b.y + bh - 7.0), (cx, b.y + bh)], cy_col, 1.0)
      p.line([(b.x, cy), (b.x + 7.0, cy)], cy_col, 1.0)
      p.line([(b.x + bw - 7.0, cy), (b.x + bw, cy)], cy_col, 1.0)
      // small corner L reticles inside the bezel
      let m = 5.0
      let l = 7.0
      let x0 = b.x + m
      let x1 = b.x + bw - m
      let y0 = b.y + m
      let y1 = b.y + bh - m
      p.line([(x0, y0 + l), (x0, y0), (x0 + l, y0)], y_col, 1.0)
      p.line([(x1 - l, y0), (x1, y0), (x1, y0 + l)], y_col, 1.0)
      p.line([(x0, y1 - l), (x0, y1), (x0 + l, y1)], y_col, 1.0)
      p.line([(x1 - l, y1), (x1, y1), (x1, y1 - l)], y_col, 1.0)
    },
    style=map_canvas_style(),
  )
}

/// Upstream `main` `--frames` (`gpu_stills`) exact file names, sizes and floats:
/// screen 1600x900 (`screen` [3,-1], `screen-torn` [3.1,0.08]) and minimap 444x504
/// (`minimap` [2,0], `minimap-secure` [3.3,1]). Software raster fills fallback RGB.
fn render_frames(dir : String) -> Unit {
  let _ = @demos.mkdir_all(dir)
  let sfx = screen_fx()
  match @kit.Raster::new(1600, 900) {
    Some(r) => {
      r.set_alpha(true)
      let stills : Array[(String, Array[Double])] = [
        ("screen", [3.0, -1.0]),
        ("screen-torn", [3.1, 0.08]),
      ]
      for i = 0; i < stills.length(); i = i + 1 {
        let (name, f) = stills[i]
        r.clear(0, 0, 1600, 900)
        @demos.draw_fx_or_fallback(
          sfx,
          r,
          @demos.RectF::new(0.0, 0.0, 1600.0, 900.0),
          f,
        )
        match r.pixels() {
          Some(px) => {
            let _ = @demos.save_png(dir + "/" + name + ".png", 1600, 900, px)
          }
          None => ()
        }
      }
      let _ = r.free()
    }
    None => ()
  }
  sfx.free()
  let mfx = minimap_fx()
  match @kit.Raster::new(444, 504) {
    Some(r) => {
      r.set_alpha(true)
      let stills : Array[(String, Array[Double])] = [
        ("minimap", [2.0, 0.0]),
        ("minimap-secure", [3.3, 1.0]),
      ]
      for i = 0; i < stills.length(); i = i + 1 {
        let (name, f) = stills[i]
        r.clear(0, 0, 444, 504)
        @demos.draw_fx_or_fallback(
          mfx,
          r,
          @demos.RectF::new(0.0, 0.0, 444.0, 504.0),
          f,
        )
        match r.pixels() {
          Some(px) => {
            let _ = @demos.save_png(dir + "/" + name + ".png", 444, 504, px)
          }
          None => ()
        }
      }
      let _ = r.free()
    }
    None => ()
  }
  mfx.free()
}
