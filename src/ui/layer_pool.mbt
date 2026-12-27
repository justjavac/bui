// Pooled offscreen rasters and direct C paint/composite kernels used by the
// layer, canvas, rounded-clip, backdrop, border and gradient paths.

#borrow(r)
extern "c" fn ui_raster_clear_full_ffi(r : @bui.Raster) -> Unit = "mb_ui_raster_clear_full_c"

#borrow(off, dst, p, fs)
extern "c" fn ui_layer_comp_c_ffi(
  off : @bui.Raster,
  dst : @bui.Raster,
  p : FixedArray[Double],
  fs : FixedArray[Double],
) -> Int = "mb_ui_layer_comp_c"

#borrow(dst, p, fs)
extern "c" fn ui_backdrop_fast_c_ffi(
  dst : @bui.Raster,
  p : FixedArray[Double],
  fs : FixedArray[Double],
) -> Unit = "mb_ui_backdrop_fast_c"

#borrow(dst, p)
extern "c" fn ui_border_rounded_c_ffi(
  dst : @bui.Raster,
  p : FixedArray[Double],
) -> Unit = "mb_ui_border_rounded_c"

#borrow(dst, p, lut)
extern "c" fn ui_linear_grad_c_ffi(
  dst : @bui.Raster,
  p : FixedArray[Double],
  lut : Bytes,
) -> Unit = "mb_ui_linear_grad_c"

#borrow(r, out)
extern "c" fn ui_kit_draw_clip_ffi(
  r : @bui.Raster,
  out : FixedArray[Int],
) -> Int = "mb_ui_kit_draw_clip_c"

#borrow(n)
extern "c" fn ui_custom_dirty_rect_ffi(
  n : @bui.Node,
  x : Int32,
  y : Int32,
  w : Int32,
  h : Int32,
) -> Int = "mb_ui_custom_dirty_rect_c"

#borrow(n)
extern "c" fn ui_win_dmg_begin_ffi(n : @bui.Node) -> Unit = "mb_ui_win_dmg_begin_c"

#borrow(n)
extern "c" fn ui_win_dmg_end_ffi(n : @bui.Node) -> Unit = "mb_ui_win_dmg_end_c"

#borrow(n)
extern "c" fn ui_win_invalidate_ffi(n : @bui.Node) -> Unit = "mb_ui_win_invalidate_c"

#borrow(src_r, dst, src_bytes, p)
extern "c" fn ui_composite_normal_c_ffi(
  src_r : @bui.Raster,
  dst : @bui.Raster,
  src_bytes : Bytes,
  sw : Int32,
  sh : Int32,
  p : FixedArray[Double],
) -> Int = "mb_ui_composite_normal_c"

///|
/// Parameter block for `ui_composite_normal_c_ffi`: inverse and forward
/// homography coefficients plus source-mode and optional damage rectangle.
fn normal_comp_params(
  hmap : @style.Homography,
  inv : @style.Homography,
  from_bytes : Bool,
  dmg : (Int32, Int32, Int32, Int32)?,
) -> FixedArray[Double] {
  let p : FixedArray[Double] = FixedArray::make(24, 0.0)
  p[0] = inv.a
  p[1] = inv.b
  p[2] = inv.c
  p[3] = inv.d
  p[4] = inv.e
  p[5] = inv.f
  p[6] = inv.g
  p[7] = inv.h
  p[8] = inv.i
  p[9] = hmap.a
  p[10] = hmap.b
  p[11] = hmap.c
  p[12] = hmap.d
  p[13] = hmap.e
  p[14] = hmap.f
  p[15] = hmap.g
  p[16] = hmap.h
  p[17] = hmap.i
  p[18] = if from_bytes { 1.0 } else { 0.0 }
  match dmg {
    Some(d) if d.2 > 0 && d.3 > 0 => {
      p[19] = 1.0
      p[20] = d.0.to_double()
      p[21] = d.1.to_double()
      p[22] = d.2.to_double()
      p[23] = d.3.to_double()
    }
    _ => ()
  }
  p
}

let g_off_raster_pool : Map[String, Array[@kit.Raster]] = Map([])

let g_off_pool_count : Ref[Int] = Ref(0)

let g_off_pool_bytes : Ref[Int] = Ref(0)

let g_empty_fspec : FixedArray[Double] = FixedArray::make(1, 0.0)

///|
/// Borrows a cleared alpha-keeping CPU offscreen `Raster` of `(lw, lh)` from the
/// pool (or creates one when empty). The returned raster is NOT in the pool and
/// must be released with `return_off_raster`.
fn lease_off_raster(lw : Int32, lh : Int32) -> @kit.Raster? {
  if lw <= 0 || lh <= 0 {
    return None
  }
  let key = lw.to_string() + "x" + lh.to_string()
  match g_off_raster_pool.get(key) {
    Some(arr) =>
      if arr.length() > 0 {
        let last = arr.length() - 1
        let off = arr[last]
        arr.truncate(last)
        g_off_pool_count.val = g_off_pool_count.val - 1
        g_off_pool_bytes.val = g_off_pool_bytes.val - lw.to_int() * lh.to_int() * 4
        ui_raster_clear_full_ffi(off.raw())
        return Some(off)
      }
    None => ()
  }
  match @kit.Raster::new(lw, lh) {
    Some(r) => {
      r.set_alpha(true)
      ui_raster_clear_full_ffi(r.raw())
      Some(r)
    }
    None => None
  }
}

///|
/// Returns an offscreen raster leased by `lease_off_raster` back to the pool
/// (or frees it when the pool is full).
fn return_off_raster(lw : Int32, lh : Int32, off : @kit.Raster) -> Unit {
  let nbytes = lw.to_int() * lh.to_int() * 4
  if g_off_pool_count.val >= 64 || g_off_pool_bytes.val + nbytes > 67108864 {
    let _ = off.free()
    return
  }
  g_off_pool_bytes.val = g_off_pool_bytes.val + nbytes
  let key = lw.to_string() + "x" + lh.to_string()
  match g_off_raster_pool.get(key) {
    Some(arr) => arr.push(off)
    None => {
      let arr : Array[@kit.Raster] = [off]
      g_off_raster_pool[key] = arr
    }
  }
  g_off_pool_count.val = g_off_pool_count.val + 1
}

///|
/// Encodes non-DropShadow, non-HueRotate filter lists as `[count, k0, v0, ...]`
/// for C kernels (`kind` 100 = Blur, 0..5,7 = colour filter kinds). Returns
/// `None` when a filter needs the MoonBit reference path.
fn c_filter_specs(fs : Array[@style.Filter]) -> FixedArray[Double]? {
  let out : FixedArray[Double] = FixedArray::make(1 + fs.length() * 2, 0.0)
  out[0] = fs.length().to_double()
  for i = 0; i < fs.length(); i = i + 1 {
    let (kind, v) = match fs[i] {
      @style.Blur(r) => (100, r)
      @style.Brightness(v) => (0, v)
      @style.Contrast(v) => (1, v)
      @style.Grayscale(v) => (2, v)
      @style.Sepia(v) => (3, v)
      @style.Invert(v) => (4, v)
      @style.Saturate(v) => (5, v)
      @style.Opacity(v) => (7, v)
      @style.HueRotate(_) | @style.DropShadow(_) => return None
    }
    out[1 + i * 2] = kind.to_double()
    out[2 + i * 2] = v
  }
  Some(out)
}

///|
/// True when `fx_composite_layer` takes its fast `raster.image` translation path
/// (homography is pure translation and blend mode is `Normal`).
fn hmap_pure_translation(hm : @style.Homography) -> Bool {
  hm.g == 0.0 &&
  hm.h == 0.0 &&
  hm.i == 1.0 &&
  hm.a == 1.0 &&
  hm.b == 0.0 &&
  hm.d == 0.0 &&
  hm.e == 1.0
}

