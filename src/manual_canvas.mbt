// Hand-written bindings: canvas items whose pointer fields (coords, text,
// rgba, family, imbuf, src, video, effect inputs/floats) the generated
// struct mirror cannot carry.

///|
#borrow(canvas, item, coords, text, rgba, family, src, eff_in, eff_floats)
extern "c" fn mbx_canvas_apply_ffi(
  canvas : Node,
  mode : Int,
  index : Int,
  item : CanvasItem,
  coords : FixedArray[Float],
  ncoords : Int,
  use_text : Int,
  text : String,
  use_rgba : Int,
  rgba : Bytes,
  iw : Int,
  ih : Int,
  use_family : Int,
  family : String,
  use_imbuf : Int,
  raw_imbuf : UInt64,
  use_src : Int,
  src : String,
  use_video : Int,
  raw_video : UInt64,
  eff_in : FixedArray[Int],
  n_eff_in : Int,
  eff_floats : FixedArray[Float],
  n_eff_floats : Int
) -> Unit = "mbx_canvas_apply"

///|
/// C: `void BK_canvas_set_item(BKNode * canvas, const BKCanvasItem * item)` /
/// `BK_canvas_add_item` / `BK_canvas_put_item`
///
/// Applies a canvas item built from the scalar fields of `item` (a
/// `@bui.CanvasItem` template) plus the pointer fields given here. `mode`:
/// `0` set (insert or replace by id, `BK_canvas_set_item`), `1` add (append,
/// `BK_canvas_add_item`), anything else put at `index` (`BK_canvas_put_item`).
///
/// Omitted optional fields pass `NULL`/zero (they do not fall back to `item`'s
/// own pointer fields). Coords (`ncoords = coords.length()`), `text`, `rgba`
/// (`iw`/`ih` used only with `rgba`), `src`, `effect_inputs` (clamped to
/// `BUI_EFFECT_MAX_INPUTS`) and `effect_floats` are copied or consumed by the
/// kit before this function returns. `family` is interned by the C shim and
/// kept for the process lifetime. `imbuf` and `video` are borrowed pointers:
/// the kit does not retain them, so keep both the `ImBuf`/`Video` handles (so
/// GC finalizers do not free them) and their C objects alive until the canvas
/// item is replaced or removed.
pub fn canvas_apply_item(
  canvas : Node,
  mode : Int,
  index : Int,
  item : CanvasItem,
  coords? : FixedArray[Float],
  text? : String,
  rgba? : Bytes,
  iw? : Int,
  ih? : Int,
  family? : String,
  imbuf? : ImBuf,
  src? : String,
  video? : Video,
  effect_inputs? : FixedArray[Int],
  effect_floats? : FixedArray[Float]
) -> Unit {
  let zero_f : FixedArray[Float] = [0.0]
  let zero_i : FixedArray[Int] = [0]
  let empty_b : Bytes = Bytes::make(0, b'\x00')
  let coords_v = match coords {
    Some(c) => c
    None => zero_f
  }
  let ncoords = match coords {
    Some(c) => c.length()
    None => 0
  }
  let (use_text, text_v) = match text {
    Some(t) => (1, t)
    None => (0, "")
  }
  let (use_rgba, rgba_v) = match rgba {
    Some(b) => (1, b)
    None => (0, empty_b)
  }
  let (use_family, family_v) = match family {
    Some(f) => (1, f)
    None => (0, "")
  }
  let (use_imbuf, raw_imbuf) = match imbuf {
    Some(ib) => (1, imbuf_handle_id(ib))
    None => (0, 0UL)
  }
  let (use_src, src_v) = match src {
    Some(s) => (1, s)
    None => (0, "")
  }
  let (use_video, raw_video) = match video {
    Some(v) => (1, video_handle_id(v))
    None => (0, 0UL)
  }
  let eff_in_v = match effect_inputs {
    Some(a) => a
    None => zero_i
  }
  let n_eff_in = match effect_inputs {
    Some(a) => a.length()
    None => 0
  }
  let eff_fl_v = match effect_floats {
    Some(a) => a
    None => zero_f
  }
  let n_eff_fl = match effect_floats {
    Some(a) => a.length()
    None => 0
  }
  mbx_canvas_apply_ffi(
    canvas,
    mode,
    index,
    item,
    coords_v,
    ncoords,
    use_text,
    text_v,
    use_rgba,
    rgba_v,
    iw.unwrap_or(0),
    ih.unwrap_or(0),
    use_family,
    family_v,
    use_imbuf,
    raw_imbuf,
    use_src,
    src_v,
    use_video,
    raw_video,
    eff_in_v,
    n_eff_in,
    eff_fl_v,
    n_eff_fl,
  )
}
