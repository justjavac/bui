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
/// Applies a retained canvas display-list item built from scalar fields of
/// `item` (a `CanvasItem` template box) plus the pointer-backed optional fields
/// passed explicitly here, on a `"canvas"` node `canvas`. Returns `Unit` with
/// no status code; silently does nothing when `canvas` is NULL/invalid or is
/// not a `"canvas"` node (`n->cls != &bk_cls_canvas`), or `item` is invalid.
///
/// `mode` selects the kit insertion operation:
/// - `0`: `BK_canvas_set_item` — insert a new item or replace the existing
///   item with the same `id` (`item.get_id()`), keeping its list position.
/// - `1`: `BK_canvas_add_item` — append at the end without id lookup (does
///   not replace an existing item with the same `id`).
/// - anything else (commonly `2`): `BK_canvas_put_item` at `index` — overwrite
///   slot `index` (kit clamps `index` to `0..count`, so `index == count` or a
///   larger value appends at the end). For immediate-mode hosts rebuilding the
///   whole list every frame, follow with `canvas_truncate` to drop leftover
///   items and call `canvas_count` to get the current item count.
///
/// Scalar fields copied from `item`'s struct: `id`, `type` (`BK_ITEM_*`),
/// `fill`/`outline` (`[r, g, b, a]` straight RGBA floats `0..1`, alpha `0` =
/// none), `width`, `radius`, `size`, `start`, `extent`, `anchor`, `hidden`,
/// `text_flags`, `clip_on`, `clip`, `fit`, `frame`, `no_hit`, `effect`,
/// `fade`, and `effect_target`.
///
/// Pointer/array fields in `item` are **overwritten, never used as fallback**:
/// omitted optional arguments below pass `NULL`/empty/zero, not `item`'s own
/// pointers or counts:
/// - `coords`: float coordinates in canvas space (`x0, y0, x1, y1, ...`).
///   `it.ncoords` is set to `coords.length()` (or `0` for `None`), overriding
///   `item.get_ncoords()`. Kit copies the float array before returning.
/// - `text`: UTF-8 text; `Some(t)` stores `t` (`Some("")` is a non-NULL empty
///   C string, which kit normalizes to empty text storage), `None` passes
///   NULL. Kit copies the string before returning.
/// - `rgba`, `iw`, `ih`: raw image pixels as **straight-alpha RGBA8 bytes in
///   memory order `R, G, B, A`** (`iw * ih * 4` bytes; kit premultiplies and
///   copies them internally — unlike `raster_image_pixels`'s premultiplied
///   `0xAARRGGBB`). `iw`/`ih` default to `0` and are forced to `0` whenever
///   `rgba` is `None`. When `rgba` is `Some`, the C shim requires
///   `1 <= iw, ih <= 100000000` and `rgba.length() >= iw * ih * 4`, otherwise it
///   **aborts the whole call without applying the item**.
/// - `family`: font family name (`Some` non-empty string) interned by the C
///   shim into a process-lifetime cache so the kit's borrowed pointer stays
///   valid forever (`family` is never freed; interned memory is bounded by
///   distinct strings passed). `None` or `Some("")` passes NULL (UI font).
/// - `src`: image file path/source decoded through the kit image cache (kit
///   keeps a reference-counted source handle; the temporary UTF-8 copy is
///   freed after the call). For image items, kit accepts **exactly one** of
///   `rgba`, `imbuf`, `src`, or `video` — giving zero or more than one clears
///   the item's image source so no image is drawn.
/// - `imbuf` / `video`: **borrowed, non-retained** `BKImBuf*` / `BKVideo*`
///   pointers (kit's image ref stores them with no retain and never frees
///   them on clear). Keep the underlying C objects alive until this item is
///   replaced, deleted, or no longer drawn: for owned handles keep the
///   `ImBuf`/`Video` MoonBit values reachable (preventing their GC finalizers
///   from freeing C) and do not call `imbuf_free`/`video_free` early.
/// - `effect_inputs`: texture input ids (up to `BUI_EFFECT_MAX_INPUTS` = `8`
///   entries are copied into `item`'s inline array after zeroing all 8 slots;
///   excess entries are dropped).
/// - `effect_floats`: shader float parameters, clamped to at most
///   `BUI_EFFECT_MAX_FLOATS` = `256` entries; `None` or empty passes `NULL, 0`.
///   Kit copies these floats into its own buffer **only** when `item`'s `type`
///   is `BK_ITEM_EFFECT` or `BK_ITEM_PASS` (otherwise `n_effect_floats` becomes
///   `0`). Changed `effect_inputs`/`effect_floats` or image buffers trigger
///   canvas damage; unchanged non-image `put` slots skip redundant redraw.
///
/// C: `void BK_canvas_set_item(BKNode * canvas, const BKCanvasItem * item)` /
/// `BK_canvas_add_item` / `BK_canvas_put_item`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let canvas = node_new("canvas").unwrap()
///   let item = CanvasItem::new()
///   item.set_id(1)
///   item.set_type(BK_ITEM_RECT)
///   item.set_fill(0, 0.2)
///   item.set_fill(1, 0.5)
///   item.set_fill(2, 0.9)
///   item.set_fill(3, 1.0)
///   let coords : FixedArray[Float] = [4.0, 4.0, 40.0, 24.0]
///   canvas_apply_item(canvas, 0, 0, item, coords=coords)
///   node_free(canvas)
/// }
/// ```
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
