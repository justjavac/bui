// Procedural sample patterns from upstream `sample_png` (bui_files.rs L168-210).
// Pixels are produced once per (kind, seed) into straight-alpha-opaque
// premultiplied 0xAARRGGBB byte order (B, G, R, 255 in memory) and cached in a
// pure content-keyed map; no files are read or written.

const SAMPLE_W : Int = 192
const SAMPLE_H : Int = 128

fn sample_hash(x : Int, y : Int, seed : Int) -> Int {
  let h = ((x.to_int64() * 374761393L) ^
    (y.to_int64() * 668265263L) ^
    (seed.to_int64() * 2654435761L)) & 0xFFFFFFFFL
  ((h >> 13) & 255L).to_int()
}

fn sample_pixel(kind : Int, seed : Int, x : Int, y : Int) -> (Int, Int, Int) {
  match kind {
    0 => {
      let row = y / 16
      let off = if row % 2 == 0 { 0 } else { 16 }
      let mortar = y % 16 < 2 || (x + off) % 32 < 2
      if mortar {
        (200, 196, 186)
      } else {
        (150 + sample_hash(x / 32, row, seed) % 40, 70, 52)
      }
    }
    1 => {
      if (x / 16 + y / 16) % 2 == 0 {
        (230, 230, 230)
      } else {
        (40, 40, 40)
      }
    }
    2 => {
      let v = sample_hash(x / 3, y / 3, seed)
      (v, v, v)
    }
    3 => (x * 255 / SAMPLE_W, y * 255 / SAMPLE_H, 200)
    _ => {
      // A "render": a lit sphere on a floor (upstream `_` branch).
      let cx = 96.0 + seed.to_double() * 6.0
      let cy = 58.0
      let r = 34.0
      let dx = x.to_double() - cx
      let dy = y.to_double() - cy
      let d = (dx * dx + dy * dy).sqrt()
      if d < r {
        let l = (1.0 - (dx + dy * 1.4) / (r * 2.6)).clamp(min=0.2, max=1.0)
        ((230.0 * l).to_int(), (120.0 * l).to_int(), (40.0 * l).to_int())
      } else if y > 86 {
        (60, 64, 72)
      } else {
        (28 + y / 4, 32 + y / 4, 44 + y / 3)
      }
    }
  }
}

let g_thumb_cache : Map[String, Bytes] = Map([])

/// Premultiplied `0xAARRGGBB` bytes (B, G, R, 255 per pixel) for `SAMPLE_W x SAMPLE_H`.
fn thumb_argb_bytes(kind : Int, seed : Int) -> Bytes {
  let key = kind.to_string() + ":" + seed.to_string()
  match g_thumb_cache.get(key) {
    Some(b) => b
    None => {
      let buf : FixedArray[Byte] = FixedArray::make(SAMPLE_W * SAMPLE_H * 4, b'\x00')
      for y = 0; y < SAMPLE_H; y = y + 1 {
        for x = 0; x < SAMPLE_W; x = x + 1 {
          let (r, g, b) = sample_pixel(kind, seed, x, y)
          let o = (y * SAMPLE_W + x) * 4
          buf[o] = b.to_byte()
          buf[o + 1] = g.to_byte()
          buf[o + 2] = r.to_byte()
          buf[o + 3] = b'\xff'
        }
      }
      let bytes = Bytes::from_array(buf)
      g_thumb_cache[key] = bytes
      bytes
    }
  }
}

fn thumb_cache_key(kind : Int, seed : Int) -> UInt64 {
  (kind * 1000 + seed + 1).to_uint64() + 900000UL
}

/// Pure image lookup on `Raster` preserving the 3:2 source aspect ratio.
fn paint_thumb_image(
  r : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  kind : Int,
  seed : Int,
) -> Unit {
  let src_ar = SAMPLE_W.to_double() / SAMPLE_H.to_double()
  let mut iw = w
  let mut ih = w / src_ar
  if ih > h {
    ih = h
    iw = h * src_ar
  }
  let ix = x + (w - iw) / 2.0
  let iy = y + (h - ih) / 2.0
  r.image(ix, iy, iw, ih, thumb_argb_bytes(kind, seed), SAMPLE_W, SAMPLE_H, key=thumb_cache_key(kind, seed))
  r.frame_rect(ix, iy, iw, ih, 1.0, @kit.Rgba::new(1.0, 1.0, 1.0, 0.12))
}
