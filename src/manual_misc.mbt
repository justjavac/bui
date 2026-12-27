// Hand-written bindings: small manual wrappers (nullables, out buffers,
// callbacks for tree marks / video / image / shell, handle arrays).

///|
extern "c" fn video_borrow_raw_ffi(raw : UInt64) -> Video = "mbx_video_borrow_raw"

///|
extern "c" fn tray_borrow_raw_ffi(raw : UInt64) -> Tray = "mbx_tray_borrow_raw"


///|
#borrow(ctx)
extern "c" fn mbx_context_set_header_ffi(ctx : Context, header_box : UInt64) -> Unit = "mbx_context_set_header"

///|
#borrow(ctx)
extern "c" fn mbx_focus_node_ffi(ctx : Context, node_box : UInt64) -> Unit = "mbx_focus_node"

///|
#borrow(tree)
extern "c" fn mbx_tree_select_ffi(tree : Node, item_box : UInt64) -> Unit = "mbx_tree_select"

///|
#borrow(ctx, out_ok)
extern "c" fn mbx_clipboard_get_ffi(ctx : Context, out_ok : FixedArray[Int]) -> String = "mbx_clipboard_get"

///|
#borrow(out, r)
extern "c" fn mbx_raster_pixels_copy_ffi(r : Raster, out : Bytes, cap : Int) -> Int = "mbx_raster_pixels_copy"

///|
#borrow(ib, out)
extern "c" fn mbx_imbuf_pixels_copy_ffi(ib : ImBuf, frame : Int, out : Bytes, cap : Int) -> Int = "mbx_imbuf_pixels_copy"

///|
#borrow(out, r)
extern "c" fn mbx_raster_damage_copy_ffi(r : Raster, out : FixedArray[Int], cap_rects : Int) -> Int = "mbx_raster_damage_copy"

///|
#borrow(out_ok)
extern "c" fn mbx_text_font_dir_ffi(i : Int, out_ok : FixedArray[Int]) -> String = "mbx_text_font_dir"

///|
extern "c" fn mbx_text_default_font_len_ffi() -> Int = "mbx_text_default_font_len"

///|
#borrow(out)
extern "c" fn mbx_text_default_font_copy_ffi(out : Bytes, cap : Int) -> Int = "mbx_text_default_font_copy"

///|
#borrow(dims, run)
extern "c" fn mbx_text_run_mask_info_ffi(run : TextRun, dims : FixedArray[Int]) -> Int = "mbx_text_run_mask_info"

///|
#borrow(out, run)
extern "c" fn mbx_text_run_mask_copy_ffi(run : TextRun, out : Bytes, cap : Int) -> Int = "mbx_text_run_mask_copy"

///|
#borrow(handles)
extern "c" fn mbx_link_fields_ffi(handles : FixedArray[Node]) -> Unit = "mbx_link_fields"

///|
#borrow(handles, tree)
extern "c" fn mbx_tree_set_roots_ffi(tree : Node, handles : FixedArray[TreeItem]) -> Unit = "mbx_tree_set_roots"

///|
#borrow(handles, node)
extern "c" fn mbx_a11y_set_subtree_ffi(node : Node, handles : FixedArray[A11yNode]) -> Int = "mbx_a11y_set_subtree"

///|
#borrow(ctx, out_focus, out_nodes, title)
extern "c" fn mbx_a11y_tree_ffi(ctx : Context, title : String, out_nodes : FixedArray[A11yNode], cap : Int, out_focus : FixedArray[UInt64]) -> Int = "mbx_a11y_tree"

///|
#borrow(dir, file, filters, out_paths, title)
extern "c" fn mbx_file_dialog_count_ffi(title : String, mode : Int, dir : String, file : String, filters : FixedArray[String], nfilters : Int, multiple : Int, out_paths : FixedArray[UInt64]) -> Int = "mbx_file_dialog_count"

///|
extern "c" fn mbx_path_to_string_ffi(paths : UInt64, i : Int) -> String = "mbx_path_to_string"

///|
extern "c" fn mbx_file_dialog_free_paths_ffi(paths : UInt64) -> Unit = "mbx_file_dialog_free_paths"

// ---- nullable handle parameters ------------------------------------------

///|
/// Sets the context's fixed top bar (or clears it with `None`, `NULL` in C).
///
/// The header is a borrowed node laid out across the top of the context's
/// window above the scrollable root content: its natural height becomes
/// `header_h` (pixels), it is arranged at `(0, 0, win_w, header_h)`, painted
/// after the root, hit-tested before the root, and walked by accessibility.
/// Replacing a header clears the previous header's `ctx_root` back-pointer,
/// sets the new header's `ctx_root` to `ctx`, and marks layout dirty.
///
/// Ownership and lifetime: `ctx` borrows `header` and never frees it, and
/// `context_free(ctx)` only clears `header->ctx_root` (it does not free the
/// node). Freeing an attached `header` with `node_free` (or dropping its owning
/// box to GC) safely detaches it from `ctx` and clears context references into
/// the header subtree (`bk_forget`) before freeing, so `ctx` never dereferences
/// a dangling header and `ctx->root` is preserved. Explicitly calling
/// `context_set_header(ctx, None)` before freeing `header` is also fine (and
/// detaches without freeing `header`). A null or already-freed `ctx` handle is
/// ignored by the shim. UI thread only.
///
/// C: `void BK_context_set_header(BKContext * ctx, BKNode * header)`
pub fn context_set_header(ctx : Context, header : Node?) -> Unit {
  match header {
    Some(h) => mbx_context_set_header_ffi(ctx, node_handle_id(h))
    None => mbx_context_set_header_ffi(ctx, 0UL)
  }
}

///|
/// Starts keyboard text editing on `node`, or ends the current edit when
/// `node` is `None` (`NULL` in C).
///
/// With `Some(n)` only enabled text-editing nodes are accepted: `"textarea"`
/// (ends any current edit with confirm, sets `ctx->focus` to `n` and
/// invalidates it) and `"text"`, `"search"`, `"number"` (runs the widget's
/// `activate` handler, like a click). Other node classes, disabled nodes and
/// the already-focused node are ignored. With `None`, if `ctx` has a focused
/// node C calls `bk_end_edit(ctx, true)`, committing pending IME composition
/// and finishing the edit with confirm before clearing `ctx->focus`. A null
/// or already-freed `ctx` handle is ignored. UI thread only.
///
/// C: `void BK_focus_node(BKContext * ctx, BKNode * n)`
pub fn focus_node(ctx : Context, node : Node?) -> Unit {
  match node {
    Some(h) => mbx_focus_node_ffi(ctx, node_handle_id(h))
    None => mbx_focus_node_ffi(ctx, 0UL)
  }
}

///|
/// Selects `item` in a `"tree"` node (or clears selection with `None`) and
/// invalidates the tree.
///
/// `item` should be a root or descendant belonging to `tree` (via
/// `tree_set_roots` / `tree_item_add`); C's `tree_set_selected` does not check
/// membership — it just retains `item`'s `ref` (releasing the previous
/// selected item's `ref`) and stores the pointer. Passing `None` releases the
/// current selection's ref hold and sets selection to NULL. Selecting the
/// already selected item leaves selection unchanged, and `tree` is still
/// invalidated. Non-`"tree"` nodes and null/freed handles are ignored by the
/// shim without touching C.
///
/// The selection retains only the C item's `ref` (via kit's ref hooks), not a
/// MoonBit `TreeItem` box: an item created with `tree_item_new` stays alive in
/// C while selected even after `tree_item_free` drops the box's own hold.
/// `item` itself is only borrowed for the call. UI thread only.
///
/// C: `void BK_tree_select(BKNode * tree, BKTreeItem * item)`
pub fn tree_select(tree : Node, item : TreeItem?) -> Unit {
  match item {
    Some(h) => mbx_tree_select_ffi(tree, treeitem_handle_id(h))
    None => mbx_tree_select_ffi(tree, 0UL)
  }
}

// ---- clipboard -------------------------------------------------------------

///|
/// Reads clipboard text as a MoonBit `String` (`None` for a null context).
///
/// C calls `ctx`'s host `clipboard_get` if installed and non-NULL; otherwise
/// (or when that returns NULL) it falls back to the kit's internal clipboard
/// string, returning `""` when nothing has been copied. The shim copies the
/// returned malloc'd UTF-8 C string into a MoonBit `String` and immediately
/// calls `free()` on the C allocation, so no C memory is retained. Returns
/// `Some(text)` (including `Some("")` for empty clipboard text) for any live
/// `ctx` handle; `None` indicates a null/already-freed `ctx` (or C allocation
/// failure), not an empty clipboard. UI thread only.
///
/// C: `char * BK_clipboard_get(BKContext * ctx)`
pub fn clipboard_get(ctx : Context) -> String? {
  let ok : FixedArray[Int] = [0]
  let s = mbx_clipboard_get_ffi(ctx, ok)
  if ok[0] != 0 {
    Some(s)
  } else {
    None
  }
}

// ---- pixels ----------------------------------------------------------------

///|
/// Copies the raster's current frame into a fresh MoonBit `Bytes` buffer, or
/// `None` if pixels are unavailable.
///
/// The buffer holds `width * height * 4` bytes in row-major top-down order
/// (pixel stride `width`, byte stride `width * 4`), copied from native-endian
/// 32-bit pixel words: opaque `0x00RRGGBB` by default (alpha byte is `0x00`,
/// not `0xFF`), or premultiplied `0xAARRGGBB` when alpha was enabled with
/// `raster_set_alpha(r, 1)`. On little-endian targets each pixel's 4 bytes
/// are `[B, G, R, A]`. On GPU-backed rasters `BUI_raster_pixels` first reads
/// the GPU frame back into an internal C buffer. The returned `Bytes` is an
/// independent MoonBit copy and owns no C memory. Returns `None` when `r` is
/// null/already freed, `raster_width <= 0` or `raster_height <= 0`, or C copy
/// fails. Call on the raster's/UI thread.
///
/// C: `const uint32_t * BUI_raster_pixels(const BuiRaster * r)`
pub fn raster_pixels(r : Raster) -> Bytes? {
  let w = raster_width(r)
  let h = raster_height(r)
  if w <= 0 || h <= 0 {
    return None
  }
  let n = w * h * 4
  let buf = Bytes::make(n, b'\x00')
  if mbx_raster_pixels_copy_ffi(r, buf, n) == n {
    Some(buf)
  } else {
    None
  }
}

///|
/// Copies one 0-based frame of a decoded `ImBuf` into a fresh MoonBit `Bytes`
/// buffer, or `None` for an invalid frame/image.
///
/// The buffer holds `width * height * 4` bytes in row-major top-down order,
/// premultiplied `0xAARRGGBB` native-endian `uint32_t` words (bytes `[B, G, R, A]`
/// per pixel on little-endian targets). Returns `None` when `ib` is null or
/// freed, `BK_imbuf_size` reports `0` frames or non-positive `w`/`h`, `frame`
/// is outside `0 .. frame_count` (still images have frame count `1` and only
/// frame `0`), or C's internal format is not `BUI_PIXMAP_ARGB` / copy fails.
/// The returned `Bytes` is a `memcpy` copy and never aliases `ib`'s pixels.
///
/// C: `const uint32_t * BK_imbuf_pixels(const BKImBuf * ib, int frame)`
pub fn imbuf_pixels(ib : ImBuf, frame : Int) -> Bytes? {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  if imbuf_size(ib, w, h) == 0 || w[0] <= 0 || h[0] <= 0 {
    return None
  }
  let n = w[0] * h[0] * 4
  let buf = Bytes::make(n, b'\x00')
  if mbx_imbuf_pixels_copy_ffi(ib, frame, buf, n) == n {
    Some(buf)
  } else {
    None
  }
}

///|
/// Returns all damage rectangles `(x, y, w, h)` from the raster's last
/// `raster_end_frame` (not truncated to 16 rectangles).
///
/// Each tuple's `x`, `y`, `w`, `h` are `Int` pixels in raster coordinates.
/// `BUI_raster_end_frame` resets and recomputes C's damage list (merging
/// vertically adjacent same-column rects, with a dynamically growing array
/// so C can hold more than 16 rects). Reading via `BUI_raster_damage` is
/// non-destructive: it borrows C's array and does NOT clear it, and results
/// stay the same until the next `raster_end_frame`. The C shim returns C's
/// total rectangle count and copies up to the given buffer capacity; this
/// wrapper retries with a larger buffer (bounded retries, and tuple count
/// always bounded by copied capacity) so all C rectangles are returned.
/// Returns `[]` for a null/freed `r` or when no damage was recorded.
///
/// C: `int BUI_raster_damage(const BuiRaster * r, const int (**r_rects)[4])`
///
/// Example:
/// ```mbt nocheck
/// let r = raster_create(64, 64).unwrap()
/// let rgba : FixedArray[Float] = [1.0, 0.25, 0.0, 1.0]
/// raster_begin_frame(r, 64, 64)
/// raster_fill_rect(r, 4.0, 4.0, 20.0, 12.0, rgba)
/// raster_end_frame(r)
/// let rects = raster_damage(r)
/// if rects.length() > 0 {
///   let (x, y, w, h) = rects[0]
///   let _ = (x, y, w, h)
/// }
/// raster_free(r)
/// ```
pub fn raster_damage(r : Raster) -> Array[(Int, Int, Int, Int)] {
  let out : Array[(Int, Int, Int, Int)] = []
  let mut cap = 64
  let mut last_n = 0
  let mut last_tmp : FixedArray[Int] = FixedArray::make(0, 0)
  for _i = 0; _i < 5; _i = _i + 1 {
    let tmp : FixedArray[Int] = FixedArray::make(cap * 4, 0)
    let n = mbx_raster_damage_copy_ffi(r, tmp, cap)
    if n <= 0 {
      return []
    }
    last_n = n
    last_tmp = tmp
    if n <= cap {
      break
    }
    cap = n
  }
  let limit = last_tmp.length() / 4
  let count = if last_n < limit { last_n } else { limit }
  for i = 0; i < count; i = i + 1 {
    out.push((last_tmp[i * 4], last_tmp[i * 4 + 1], last_tmp[i * 4 + 2], last_tmp[i * 4 + 3]))
  }
  out
}

// ---- text ------------------------------------------------------------------

///|
/// Returns font folder `i` (0-based) searched by the text engine, or `None`
/// past the last folder or for negative `i`.
///
/// Folders are ordered most specific first: `BUI_FONT_DIR` folders first,
/// then the platform's font folders. A font file `name` in folder `d` is read
/// as `<d>/<name>` (that folder only, not its subfolders). The shim passes a
/// `4096`-byte buffer to C, so paths longer than 4095 bytes are truncated to
/// fit (`snprintf`). Returns `Some(path)` when C returns a positive string
/// length and `None` when C returns `0`; the result is a MoonBit `String` copy.
///
/// C: `int BUI_text_font_dir(int i, char * r_dir, int cap)`
pub fn text_font_dir(i : Int) -> String? {
  let ok : FixedArray[Int] = [0]
  let s = mbx_text_font_dir_ffi(i, ok)
  if ok[0] != 0 {
    Some(s)
  } else {
    None
  }
}

///|
/// Returns a copy of the embedded default UI font (variable Inter TrueType)
/// as MoonBit `Bytes`, or `None` if this build omitted it.
///
/// `BUI_text_default_font` exposes a static read-only C array owned by the
/// engine; the wrapper reads its byte length and `memcpy`s those bytes into a
/// newly allocated MoonBit `Bytes`, so nothing in C is freed or shared and the
/// returned buffer can be kept indefinitely. Pass it to `text_add_font` (with
/// a family name, `BUI_FONT_*` flags and `bytes.length()`) to register it under
/// a family. Returns `None` when `BUI_NO_INTER` left length at `0` (`None` from
/// C's `NULL` data) or when copy fails.
///
/// C: `const void * BUI_text_default_font(int * r_len)`
pub fn text_default_font() -> Bytes? {
  let len = mbx_text_default_font_len_ffi()
  if len <= 0 {
    return None
  }
  let buf = Bytes::make(len, b'\x00')
  if mbx_text_default_font_copy_ffi(buf, len) == len {
    Some(buf)
  } else {
    None
  }
}

///|
/// Copies a prepared `TextRun`'s 8-bit coverage mask into `(mask, dims)`, or
/// `None` when the run is stale/invalid or has no non-empty mask.
///
/// `mask` is a fresh MoonBit `Bytes` of `w * h` bytes: 1 byte per pixel,
/// row-major top-down, coverage values `0..255` (not RGBA pixels). `dims` is a
/// `FixedArray[Int]` of length 4 holding `[w, h, ox, ascent]` in pixels. The
/// pen origin is at `(ox, ascent)` inside the mask (`dims[2]`, `dims[3]`): for
/// pen origin `(x, y)` as given to `BUI_raster_text_run`, the mask's top-left
/// lands at `(floor(x + 0.5) - ox, floor(y + 0.5) - ascent)`.
///
/// `run` is typically the borrowed `TextRun?` from `text_prepare` (owned by
/// the text engine; `text_run_mask` never frees it). Each `TextRun` box stores
/// `BUI_text_generation()` from when it was prepared: after the generation
/// changes (e.g. `text_rescan_fonts` or a run/font cache flush), stale handles
/// are rejected safely by the binding even if C reused the run-cache slot —
/// `text_run_mask` returns `None` and `raster_text_run` draws nothing. Call
/// `text_prepare` again to get a fresh run. Because `mask` is an independent
/// copy, a mask already returned stays valid after a generation change.
/// Returns `None` if `run` is stale/null/freed, C's mask pointer is NULL,
/// `w <= 0` or `h <= 0`, or the copy fails. `BUI_text_prepare` requires `len > 0`
/// (UTF-8 byte length) and returns NULL for whitespace-only text or without a
/// native text engine.
///
/// C: `const uint8_t * BUI_text_run_mask(const BuiTextRun * run, int * r_w, int * r_h, int * r_ox, int * r_ascent)`
///
/// Example:
/// ```mbt nocheck
/// let text = "Ag"
/// let width_out : FixedArray[Float] = [0.0]
/// let size : Float = 20.0
/// match text_prepare("sans-serif", 0, size, text, text.length(), width_out) {
///   Some(run) => {
///     match text_run_mask(run) {
///       Some((mask, dims)) => {
///         let _ = (mask.length(), dims[0], dims[1], dims[2], dims[3])
///       }
///       None => ()
///     }
///   }
///   None => ()
/// }
/// ```
pub fn text_run_mask(run : TextRun) -> (Bytes, FixedArray[Int])? {
  let dims : FixedArray[Int] = [0, 0, 0, 0]
  if mbx_text_run_mask_info_ffi(run, dims) == 0 {
    return None
  }
  let w = dims[0]
  let h = dims[1]
  if w <= 0 || h <= 0 {
    return None
  }
  let n = w * h
  let buf = Bytes::make(n, b'\x00')
  if mbx_text_run_mask_copy_ffi(run, buf, n) == n {
    Some((buf, dims))
  } else {
    None
  }
}

// ---- handle arrays ---------------------------------------------------------

///|
/// Links number fields together so Alt-drag scrubbing one edits all of them
/// together (vector fields such as an XYZ position or RGB triple).
///
/// This is NOT keyboard focus / Tab sibling navigation: C `BK_link_fields`
/// (`kit_core.c`) frees and reallocates each field's `linked` array of raw,
/// unretained `BKNode*` pointers to all OTHER elements of `fields`
/// (`nlinked = n - 1`), resets `linked_start`, and sets `fields[0]`'s parent
/// `NF_VECTOR` flag. During an Alt-modified number scrub on one field, C
/// snapshots all linked fields' starting values (`linked_start`) and applies
/// the same value delta to each linked field (cancelling/restoring together).
///
/// Lifetime and safety rules (important):
/// - C stores raw pointers with NO reference count. Freeing a node frees its
///   own `linked` array (`kit_core.c:303`) but does NOT clear other fields'
///   `linked` arrays pointing back to it — freeing one linked field while
///   others still reference it leaves dangling `BKNode*` pointers used on the
///   next Alt scrub (use-after-free). Before freeing/removing one field, call
///   `link_fields` with a 1-element `FixedArray` `[f]` for each affected field
///   (sets its `nlinked = 0`; note this also sets its parent's `NF_VECTOR` flag,
///   which `BK_link_fields` never clears) and relink the surviving group.
/// - Pass ONLY valid, non-null `Node` handles: C dereferences `f->linked`
///   without checking `f` for NULL, so a null/freed `Node` element can crash.
///   Typically link sibling number fields sharing one parent (`fields[0]`'s
///   parent gets `NF_VECTOR`). An empty `fields` array returns in the shim
///   without calling C and leaves existing links unchanged.
/// - The shim copies the handles into a temporary malloc'd `BKNode**` array
///   and `free()`s that array after `BK_link_fields` returns (C copies the
///   element pointers into its own per-node arrays). UI thread only.
///
/// C: `void BK_link_fields(BKNode *const * fields, int n)`
pub fn link_fields(fields : FixedArray[Node]) -> Unit {
  mbx_link_fields_ffi(fields)
}

///|
/// Replaces the root items of a `"tree"` node with `roots` (a
/// `FixedArray[TreeItem]`; an empty `roots` array removes all roots).
///
/// `tree` must be a live node of class `"tree"` (`node_type(tree) == Some("tree")`);
/// the shim checks `mbx_node_is_kind(tree, "tree")` and returns without calling
/// C for other node kinds or null/freed handles. The shim unpacks `BKTreeItem*`
/// pointers from `roots` into a temporary `malloc`'d pointer array and `free()`s
/// only that pointer array after `BK_tree_set_roots` returns. Pass ONLY valid,
/// non-null `TreeItem` handles (`BK_tree_set_roots` dereferences `roots[i]->ref`
/// and `roots[i]->parent` without NULL checks on elements).
///
/// What C does (`BK_tree_set_roots` in `kit_views.c`):
/// - Retains each new root's `ref` (`bk_retain(roots[i]->ref)`) while set and
///   releases previous roots' refs (`bk_release`), after clearing non-promoted
///   previous roots' cached tree data (`tree_clear_items`).
/// - Any `roots[i]` that already has a `parent` is marked `promoting` and
///   detached out of that old parent's child array via `tree_item_compact` /
///   `tree_item_detach` (also invalidating the source tree if it belonged to a
///   different tree). After the call each new root's `tree` pointer is `tree`.
/// - Clears the tree's current selection (`tree_set_selected(n, NULL)` — any
///   previously selected item loses the selection's ref hold), flattens rows
///   and invalidates the node. Items in `roots` do NOT become MoonBit-box-owned
///   by `tree`: their C `BKTreeItem` stays alive as long as any ref hold exists
///   (each box from `tree_item_new`, tree root hold, parent hold, selection hold).
///
/// Ownership of inputs: `roots` `TreeItem` handles stay owned by the caller
/// (`is_owned()` unchanged) — C does NOT consume the boxes. Because the tree
/// holds C refs independently of the boxes, `tree_item_free(item)` only drops
/// that box's ref hold (sets `is_owned()` false on that box); the C item itself
/// is freed only when its last hold (box, parent, tree root or selection) is
/// released. Conversely dropping all MoonBit references to an `item` box lets
/// GC finalizer drop the box hold while the tree's root hold still keeps the C
/// item alive. Empty `roots` clears the root list (and selection). UI thread only.
///
/// C: `void BK_tree_set_roots(BKNode * tree, BKTreeItem *const * roots, int n)`
pub fn tree_set_roots(tree : Node, roots : FixedArray[TreeItem]) -> Unit {
  mbx_tree_set_roots_ffi(tree, roots)
}

// ---- accessibility ---------------------------------------------------------

///|
/// Attaches a flat accessibility subtree of `A11yNode` entries to `node` (or
/// removes `node`'s current subtree when `nodes` is empty), returning `Int`
/// status `1` on success or `0` on invalid input / when `a11y` feature is off.
///
/// This is for hosts that draw their own content into a kit node (e.g. an HTML
/// canvas) and describe its accessible children themselves. Typical flow:
/// install host `emit` handling `BK_EV_A11Y_TREE` (sent to `ctx` root when a
/// screen reader or `a11y_tree` starts reading), call `a11y_set_subtree` there
/// to publish subtrees (while `a11y_wanted(node) != 0`), and handle
/// `BK_EV_A11Y_ACTION` (decode `ref` with `a11y_request_from_raw` and respond).
///
/// Validation (all checked in C BEFORE touching the old subtree; returns `0`
/// and leaves the previous subtree completely unchanged on any failure):
/// - `nodes.length() == 0` is valid (removes subtree) in `a11y`-enabled builds.
/// - Every `id` (`UInt64`, `A11yNode::set_id`) is nonzero and unique within
///   `nodes`, and kept stable across updates.
/// - Every `parent` (`Int`) is `-1` (direct child of `node` itself) or the index
///   of an EARLIER entry in `nodes` (`parent < i`, parent precedes children);
///   siblings appear in reading order.
/// - `role` (`uint16_t` `BK_ROLE_*`), `level` (`uint16_t`, headings `1..6`, tree
///   depth from `1`, `0` none), `flags` (`uint32_t` within `BK_A11Y_FLAGS_ALL`),
///   strings (`name`, `description`, `value` via `set_name` etc.) valid UTF-8,
///   bounds `x, y, w, h` (`Float`, window pixels), numeric fields `num`, `min`,
///   `max`, `step` (`Double`, `NaN` = unbounded range per header) pass C's
///   `bui_a11y_validate`. Null/freed `A11yNode` elements become zeroed structs
///   in the shim (`id = 0`) so they fail validation and return `0` safely.
/// - Each optional `widget` (`A11yNode::set_widget`, a raw `BKNode*` in C) must
///   satisfy: `widget != node` and NOT an ancestor of `node` (`around(w, node)`
///   is false), `top_of(widget) == top_of(node)` (same parentless top node in
///   the tree hierarchy), and `widget` is not already owned by a DIFFERENT
///   holder's subtree (`widget->a11y_holder` is NULL or `node`).
///
/// Memory, `widget` pointers and side effects on success: the shim builds a
/// temporary `malloc`'d `BKA11yNode[n]` array (shallow struct copies), calls C
/// and `free()`s only that temporary array. C allocates one kit-owned block
/// copying all structs AND their strings (`str_copy`), then calls `sub_release`
/// on the old subtree first — clearing old `widget` nodes' `a11y_holder` back
/// to NULL (only when `w->a11y_holder == node`) — and sets new `widget` nodes'
/// `a11y_holder = node`. Input `A11yNode` handles and strings only need to live
/// for the call. C does NOT retain `widget` `BKNode*` pointers or their MoonBit
/// boxes: keep `widget` nodes alive while referenced (or update/clear the
/// subtree before freeing them), and keep `node` in the tree (removing/freeing
/// `node` runs `bk_a11y_node_free`). On success C marks a11y dirty and requests
/// a context render (`bk_ctx_request`). When built without `a11y`
/// (`a11y_supported() == 0`), `a11y_off.c` always returns `0` (even for empty
/// `nodes` and never removes anything). UI thread only.
///
/// C: `int BK_a11y_set_subtree(BKNode * node, const BKA11yNode * nodes, int n)`
///
/// Example:
/// ```mbt nocheck
/// let root = node_new("frame").unwrap()
/// let canvas = node_new("canvas").unwrap()
/// let _ = node_add(root, canvas, -1)
/// let row = A11yNode::new()
/// row.set_id(1UL)
/// row.set_parent(-1)
/// row.set_role(BK_ROLE_BUTTON)
/// row.set_name("OK")
/// row.set_x(10.0)
/// row.set_y(10.0)
/// row.set_w(80.0)
/// row.set_h(24.0)
/// let items : FixedArray[A11yNode] = [row]
/// let ok = a11y_set_subtree(canvas, items)
/// let _ = ok == 1
/// let removed = a11y_set_subtree(canvas, [])
/// let _ = (ok, removed)
/// node_free(canvas)
/// node_free(root)
/// ```
pub fn a11y_set_subtree(node : Node, nodes : FixedArray[A11yNode]) -> Int {
  mbx_a11y_set_subtree_ffi(node, nodes)
}

///|
/// Builds and reads the context's full accessibility tree now, returning
/// `Some((nodes, focus_id))` or `None` when `ctx` is null/already freed.
///
/// Contents and ids:
/// - `nodes` (`Array[A11yNode]`) has the root window node first (role
///   `BK_ROLE_WINDOW` with `id = ROOT_ID = 1UL`, named `title`, bounds `x, y,
///   w, h` in window pixels), then visible kit nodes (skipping generic
///   containers without roles and nodes that stand for a kit widget via
///   `a11y_holder`) and attached host subtrees from `a11y_set_subtree` (a node
///   with `a11y_sub` shows its subtree instead of its kit children).
/// - In the returned array, `parent` fields are remapped to indices into this
///   flat `nodes` array (`-1` or an earlier index, matching `walk`/`add_subtree`
///   positions — NOT your raw subtree indices). For entries coming from a
///   host subtree, `id` is C's hashed `host_id(holder, key)` (with `HOST_BIT`
///   set), NOT the raw `key` you supplied in `A11yNode.id`; kit node `id`s come
///   from node/item addresses (`kit_id`). `parent` and `id` in your input to
///   `a11y_set_subtree` are not modified by this read.
/// - `focus_id` (`UInt64`) is `focus_of`'s result: the focused popup's hot row
///   or popup id, else `ctx->focus` kit id, else an entry carrying
///   `BK_A11Y_FOCUSED` flag's `id`, else the root id `1UL` (`ROOT_ID`). It is
///   `0UL` in builds without `a11y` (where `a11y_off.c` returns `0` count and
///   writes `*r_focus = 0`).
///
/// Ownership and lifetime of result: C's raw `r_nodes` array and its strings
/// stay valid only until the next `BK_a11y_tree` call. The wrapper calls the
/// shim twice (first to get count `n`, then with `cap = n` to fill `n` slots),
/// and the shim deep-copies each entry via `mbx_a11y_node_copy` into its own
/// GC-managed external box with finalizer `mbx_a11y_node_owned_finalize`.
/// Each returned `A11yNode` is an independent struct copy whose `name`,
/// `description` and `value` C strings were deep-copied (`malloc`) and are
/// freed by that box's GC finalizer, so the result stays valid across later
/// `a11y_tree` calls (unlike C's borrowed array). Its `widget` pointer field
/// (if any) is still a borrowed raw `BKNode*` (`A11yNode::get_widget` wraps it
/// as a borrowed `Node?` handle with `is_owned()` false).
///
/// Side effects and return edge cases: on the FIRST call for a context, C sets
/// `a->read = true` (from then on the context counts as read by an accessibility
/// client and `a11y_wanted` reports true — hosts should keep subtrees populated)
/// and emits `BK_EV_A11Y_TREE` on `ctx->root` (`ref = NULL`, `a = b = 0`) via
/// `bk_emit` before rebuilding the tree. Returns `Some(([], 0UL))` when C
/// returns count `0` (feature disabled, `a11y_supported() == 0`). `None` is
/// returned when the C shim returns negative (`-1` for null/freed `ctx` handle,
/// or C count `< 0` — enabled `BK_a11y_tree` returns `a->n >= 0` for live `ctx`).
/// Mainly useful in headless hosts/tests and introspection tools; screen
/// readers on desktop normally query the native `bui-a11y` bridge instead.
/// UI thread only.
///
/// C: `int BK_a11y_tree(BKContext * ctx, const char * title, const BKA11yNode ** r_nodes, uint64_t * r_focus)`
pub fn a11y_tree(ctx : Context, title : String) -> (Array[A11yNode], UInt64)? {
  let focus : FixedArray[UInt64] = [0UL]
  let empty : FixedArray[A11yNode] = FixedArray::make(0, A11yNode::new())
  let n = mbx_a11y_tree_ffi(ctx, title, empty, 0, focus)
  if n < 0 {
    return None
  }
  if n == 0 {
    return Some(([], focus[0]))
  }
  let slots : FixedArray[A11yNode] = FixedArray::make(n, A11yNode::new())
  let _ = mbx_a11y_tree_ffi(ctx, title, slots, n, focus)
  let out : Array[A11yNode] = []
  for i = 0; i < n; i = i + 1 {
    out.push(slots[i])
  }
  Some((out, focus[0]))
}

// ---- callbacks: tree marks, video, image, shell ---------------------------

///|
#borrow(tree)
extern "c" fn mbx_tree_set_row_icon_ffi(tree : Node, token : UInt64) -> Unit = "mbx_tree_set_row_icon"

///|
#borrow(video)
extern "c" fn mbx_video_set_listener_ffi(video : Video, token : UInt64) -> Unit = "mbx_video_set_listener"

///|
extern "c" fn mbx_image_set_notify_ffi(token : UInt64) -> Unit = "mbx_image_set_notify"

///|
extern "c" fn mbx_shell_set_callbacks_ffi(token : UInt64) -> Unit = "mbx_shell_set_callbacks"

///|
extern "c" fn row_icon_from_raw_ffi(raw : UInt64) -> RowIcon = "mbx_identity_box"

///|
let row_icon_registry : Map[UInt64, (RowIcon) -> Unit] = Map([])

///|
let row_icon_key_by_box : Map[UInt64, UInt64] = Map([])

///|
let video_listener_registry : Map[UInt64, (Video, Int) -> Unit] = Map([])

///|
let video_listener_key_by_box : Map[UInt64, UInt64] = Map([])

///|
let image_notify_cb : Ref[(() -> Unit)?] = Ref(None)

///|
/// Callback record for the process-wide desktop shell listener, installed with
/// `shell_set_callbacks(Some(ops))` and removed with `shell_set_callbacks(None)`.
///
/// C's `BKShellCallbacks` struct has two fields (`void *data` and `emit`
/// function pointer); this `@bui` binding exposes only the MoonBit event
/// handler `emit` (`None` handler means shell events are ignored by the
/// trampoline even while C `emit` points to the shim). C copies one
/// `BKShellCallbacks` struct into its process-global `g_cb` (`shell.c`), while
/// `@bui` stores at most ONE `ShellCallbacksOps` in the module `Ref` `shell_cb`.
/// Construct with a struct literal `{ emit: Some(...) }` (or reuse and update a
/// binding). Delivered on the UI/message-loop thread.
pub(all) struct ShellCallbacksOps {
  /// Called on the UI/message-loop thread as `(tray, kind, ref_addr, a, b)`
  /// for shell/tray/notification events (from `bk_shell_emit`):
  /// - `tray`: `Some(borrowed_tray)` for tray events — a fresh borrowed `Tray`
  ///   handle wrapping C `BKTray*` (`is_owned()` is `false`, `tray_free` on it
  ///   is a no-op; underlying tray is owned elsewhere, so do not use after
  ///   its owner's `tray_free`); `None` when C `tray` is NULL (e.g.
  ///   `BK_EV_ACTIVATE` from a notification click).
  /// - `kind` (`Int`): `BK_EV_CLICK` (`2`, tray clicked: `a` = mouse button
  ///   `1.0` left / `2.0` middle / `3.0` right; a right click on a tray icon
  ///   with a menu opens the menu instead of emitting), `BK_EV_DOUBLE` (`10`,
  ///   tray double-clicked, Windows: `a = 1.0`), `BK_EV_CALL` (`3`, a tray menu
  ///   item set by `tray_set_menu` was chosen), or `BK_EV_ACTIVATE` (`5`, a
  ///   notification from `notify` was clicked: `tray` = `None`, `ref_addr` =
  ///   `0UL`, `a` = notification id `Double`, `b = 0.0`).
  /// - `ref_addr` (`UInt64`): C's raw `void *ref` cast to an integer (`0UL`
  ///   when NULL). For tray `BK_EV_CALL` it is EXACTLY the `MenuEntry.token`
  ///   integer (`token` cast to `void*` then back — not heap-retained or
  ///   dereferenced); for click/double/activate events `ref_addr` is `0UL`.
  ///   Compare `ref_addr` directly to your integer `token` values. NEVER pass
  ///   `ref_addr` to `cstr_from_raw` for shell events — shell events do not
  ///   carry string `ref`s, and treating a small `token` or `0` as a `char*`
  ///   would read invalid memory (`0UL` -> `cstr_from_raw` returns `""` only
  ///   because helper guards NULL, nonzero small tokens are unsafe).
  /// - For `BK_EV_CALL` from a tray menu: `a` (`Double`) is the item's 1-based
  ///   id counted in pre-order over ALL entries (counting separators and
  ///   submenu parents in the numbering — see `menu_find` in `shell.c`), and
  ///   `b` is `0.0`. `a` and `b` are `0.0` for other payloads as listed above.
  emit : ((Tray?, Int, UInt64, Double, Double) -> Unit)?
}

///|
let shell_cb : Ref[ShellCallbacksOps?] = Ref(None)

///|
let misc_tramps_ready : Ref[Bool] = Ref(false)

///|
extern "c" fn reg_row_icon(f : FuncRef[(UInt64, UInt64) -> Unit]) -> Unit = "mb_register_row_icon"

///|
extern "c" fn reg_video_listener(f : FuncRef[(UInt64, Int, UInt64) -> Unit]) -> Unit = "mb_register_video_listener"

///|
extern "c" fn reg_image_notify(f : FuncRef[(UInt64) -> Unit]) -> Unit = "mb_register_image_notify"

///|
extern "c" fn reg_shell_emit(f : FuncRef[(UInt64, UInt64, Int, UInt64, Double, Double) -> Unit]) -> Unit = "mb_register_shell_emit"

///|
fn row_icon_tramp(token : UInt64, mark_raw : UInt64) -> Unit {
  match row_icon_registry.get(token) {
    Some(f) => f(row_icon_from_raw_ffi(mark_raw))
    None => ()
  }
}

///|
fn video_listener_tramp(video_raw : UInt64, state : Int, token : UInt64) -> Unit {
  match video_listener_registry.get(token) {
    Some(f) => f(video_borrow_raw_ffi(video_raw), state)
    None => ()
  }
}

///|
fn image_notify_tramp(_token : UInt64) -> Unit {
  match image_notify_cb.val {
    Some(f) => f()
    None => ()
  }
}

///|
fn shell_emit_tramp(
  _token : UInt64,
  tray_raw : UInt64,
  kind : Int,
  r : UInt64,
  a : Double,
  b : Double
) -> Unit {
  match shell_cb.val {
    Some(ops) =>
      match ops.emit {
        Some(f) =>
          if tray_raw == 0UL {
            f(None, kind, r, a, b)
          } else {
            f(Some(tray_borrow_raw_ffi(tray_raw)), kind, r, a, b)
          }
        None => ()
      }
    None => ()
  }
}

///|
fn misc_ensure_tramps() -> Unit {
  if misc_tramps_ready.val {
    return
  }
  misc_tramps_ready.val = true
  reg_row_icon(fn(token, mark) { row_icon_tramp(token, mark) })
  reg_video_listener(fn(video, state, token) { video_listener_tramp(video, state, token) })
  reg_image_notify(fn(token) { image_notify_tramp(token) })
  reg_shell_emit(fn(token, tray, kind, r, a, b) {
    shell_emit_tramp(token, tray, kind, r, a, b)
  })
}

///|
fn node_forget_callback_maps_before_free(node : Node) -> Unit {
  if !ffi_node_owned(node) {
    return
  }
  let root_addr = node_addr(node)
  if root_addr == 0UL {
    return
  }
  let addrs : Array[UInt64] = [root_addr]
  let stack : Array[Node] = [node]
  while stack.length() > 0 {
    let cur = stack.pop().unwrap()
    let nkids = node_child_count(cur)
    for i = 0; i < nkids; i = i + 1 {
      match node_child(cur, i) {
        Some(c) =>
          if node_ref(c) == 0UL {
            let ca = node_addr(c)
            if ca != 0UL {
              addrs.push(ca)
              stack.push(c)
            }
          }
        None => ()
      }
    }
  }
  for a in addrs {
    row_icon_registry.remove(a)
  }
  let drop_box_ids : Array[UInt64] = []
  for box_id, tok in row_icon_key_by_box {
    let mut hit = false
    for a in addrs {
      if a == tok {
        hit = true
        break
      }
    }
    if hit {
      drop_box_ids.push(box_id)
    }
  }
  for bid in drop_box_ids {
    row_icon_key_by_box.remove(bid)
  }
  row_icon_key_by_box.remove(node_handle_id(node))
}

///|
fn remove_row_icon_token_entry(tok : UInt64) -> Unit {
  if tok == 0UL {
    return
  }
  row_icon_registry.remove(tok)
  let stale_boxes : Array[UInt64] = []
  for box_id, t in row_icon_key_by_box {
    if t == tok {
      stale_boxes.push(box_id)
    }
  }
  for box_id in stale_boxes {
    row_icon_key_by_box.remove(box_id)
  }
}

///|
fn remove_video_listener_token_entry(tok : UInt64) -> Unit {
  if tok == 0UL {
    return
  }
  video_listener_registry.remove(tok)
  let stale_boxes : Array[UInt64] = []
  for box_id, t in video_listener_key_by_box {
    if t == tok {
      stale_boxes.push(box_id)
    }
  }
  for box_id in stale_boxes {
    video_listener_key_by_box.remove(box_id)
  }
}

///|
fn video_forget_listener_before_free(video : Video) -> Unit {
  if !ffi_video_owned(video) {
    return
  }
  let token = mbx_video_ptr_addr_ffi(video)
  remove_video_listener_token_entry(token)
  let box_id = video_handle_id(video)
  match video_listener_key_by_box.get(box_id) {
    Some(saved) => remove_video_listener_token_entry(saved)
    None => ()
  }
  video_listener_key_by_box.remove(box_id)
}

///|
/// Installs a custom drawing callback for a `"tree"` node's disclosure and
/// item icon marks, or restores kit's built-in icons with `None` (`NULL`).
///
/// When set, C still computes row/mark metrics, layout and label placement —
/// only the marks differ (`kit_views.c` `tree_row_mark`). During tree row paint
/// on the UI thread, `cb` is called once per visible mark, ONLY when the kit's
/// mark `icon` id is nonzero (`if (!icon) return;` skips mark with no icon):
/// - `mark.get_part() == BK_ROW_ICON_DISCLOSURE` (`0`): expander mark, called
///   only for rows with children (`it->nkids != 0`).
/// - `mark.get_part() == BK_ROW_ICON_ITEM` (`1`): item icon mark, called only
///   for items with an `icon`.
/// `RowIcon` passed to `cb` is a GC-managed struct copy (`MbRowIcon` from
/// `mb_RowIcon_val` via C's `shim_row_icon`; `row_icon_from_raw_ffi` identity
/// box passes that box straight to `cb`). Its numeric getters
/// (`get_part()`, `get_icon()`, `get_cx()`, `get_cy()`, `get_size()`,
/// `get_selected()`) and `color()` (straight-alpha RGBA floats `0.0..1.0` —
/// C applies row alpha to `color[3]` before calling) read the copied struct.
/// `cx`, `cy` are mark centre coordinates in the tree's draw pixels and `size`
/// is the square mark size in pixels (`Float`).
///
/// Borrowed pointers inside `mark`: `mark.item` (`BKTreeItem*`) and
/// `mark.raster` (`BuiRaster*`, frame's paint target) point into the current
/// frame/tree state. `row_icon_item(mark)` returns a fresh borrowed `TreeItem?`
/// handle (`is_owned()` false, `None` if `item` NULL) — use it ONLY during the
/// callback and never `tree_item_free` it. Note `@bui`'s `RowIcon` has NO
/// public getter for `raster` (use your window/paint target raster or draw
/// helpers active in the frame), and do NOT mutate/free `tree` or change layout
/// from inside the mark callback (it runs inside tree painting; `node_free`
/// on `tree` during its own draw would free data being painted). C's raw
/// `mark` stack pointer itself never leaves the C shim (`shim_row_icon`
/// copies struct into box before calling MoonBit).
///
/// Registry retention and cleanup: C `BK_tree_set_row_icon` stores raw
/// `draw`/`user` only and never retains them ("The tree keeps neither" —
/// `BUI_kit.h`). This wrapper stores `cb` in module map `row_icon_registry`
/// keyed by `node_addr(tree)` (the C `BKNode*` address, so two `Node` wrappers
/// around the same C tree share one key and later `Some` overwrites the old
/// closure) and tracks each handle box's last token in `row_icon_key_by_box`.
/// Explicit `node_free` on an owned node also removes `row_icon_registry` and
/// `row_icon_key_by_box` entries for every node that C free destroys directly
/// (the node and descendants with `ref == NULL`) before freeing C memory.
/// `None` removes `row_icon_registry` entries (by live `node_addr`, or by the
/// saved per-box token when the box's C pointer is already NULL) and removes
/// the per-box mapping; it calls C `BK_tree_set_row_icon(tree, NULL, NULL)`
/// (which also invalidates the tree) only when `live_addr != 0UL`, so calling
/// `None` after `node_free` is safe and still cleans map entries.
///
/// Remaining boundaries: a GC finalizer releasing a leaked owned node does not
/// sweep MoonBit maps, and `node_free` on a borrowed (`is_owned() == false`)
/// handle is a no-op that leaves callbacks on that still-live C node installed.
/// `Some` on a non-`"tree"` node (`node_type(tree) != Some("tree")`) or with
/// `node_addr(tree) == 0UL` returns early without inserting map entries.
/// Also note `node_clear_marks(node)` (`BK_node_clear_marks`) clears C's
/// `row_icon` pointers on a subtree without invoking them, but does NOT clean
/// this MoonBit map. Passing `None` on a live `"tree"` restores kit's default
/// icon drawing.
///
/// C: `void BK_tree_set_row_icon(BKNode * tree, BKRowIconFn draw, void * user)`
pub fn tree_set_row_icon(tree : Node, cb : ((RowIcon) -> Unit)?) -> Unit {
  match cb {
    Some(f) => {
      if node_type(tree) != Some("tree") {
        return
      }
      let token = node_addr(tree)
      if token == 0UL {
        return
      }
      misc_ensure_tramps()
      let box_id = node_handle_id(tree)
      match row_icon_key_by_box.get(box_id) {
        Some(old_token) =>
          if old_token != token {
            row_icon_registry.remove(old_token)
          }
        None => ()
      }
      row_icon_registry[token] = f
      row_icon_key_by_box[box_id] = token
      mbx_tree_set_row_icon_ffi(tree, token)
    }
    None => {
      let box_id = node_handle_id(tree)
      let live_addr = node_addr(tree)
      if live_addr != 0UL {
        remove_row_icon_token_entry(live_addr)
      } else {
        match row_icon_key_by_box.get(box_id) {
          Some(saved) => remove_row_icon_token_entry(saved)
          None => ()
        }
      }
      row_icon_key_by_box.remove(box_id)
      if live_addr != 0UL {
        mbx_tree_set_row_icon_ffi(tree, 0UL)
      }
    }
  }
}

///|
#borrow(video)
extern "c" fn mbx_video_ptr_addr_ffi(video : Video) -> UInt64 = "mbx_video_ptr_addr"

///|
/// Installs (or removes with `None`) the state-change listener for a `Video`
/// player (`video_new`), called as `(video, state)`.
///
/// `state` (`Int`) is one of `BK_VIDEO_LOADING` (`0`), `BK_VIDEO_PLAYING` (`1`),
/// `BK_VIDEO_PAUSED` (`2`), `BK_VIDEO_ENDED` (`3`) or `BK_VIDEO_ERROR` (`4`)
/// (`BK_VIDEO_*` constants). `BUI_kit.h` documents `BK_video_set_listener` as
/// called on state changes (`loaded, playing, paused, ended, error`) and
/// states the video API is UI-thread only and the state listener runs on the
/// UI thread (call `video_state(video)` for current state polling outside
/// transitions). `video` passed to `cb` is a BORROWED handle created via
/// `mbx_video_borrow_raw` (`is_owned()` is `false`; `video_free` on it is a
/// no-op). Do not release it as owned or assume the handle box persists past
/// the callback; keep the original `Video` owner handle to control playback
/// (`video_play`, `video_pause`, etc.). C stores only ONE `(fn, data)` pair
/// per `BKVideo*`, so a later C `BK_video_set_listener` call replaces it.
///
/// Registry and lifetime (module map `video_listener_registry`): key `token`
/// is `mbx_video_ptr_addr` = the underlying C `BKVideo*` ADDRESS (not the
/// MoonBit box address). Therefore different `Video` wrappers around the
/// same C `BKVideo*` share one map entry: `Some` overwrites the previous
/// closure for that C pointer (dropping old closure reference from map) and
/// sets C `fn = shim_video_listener, data = token` (`Some` on a handle with
/// NULL inner C pointer returns early without touching map or C). This
/// wrapper also records the box's last token in `video_listener_key_by_box`.
/// `video_free(video)` (`@bui.video_free`) removes that registry entry and the
/// per-box mapping before freeing an owned C video. `None` removes the map
/// entry (by live C pointer token, or by the saved per-box token when the
/// box's C pointer is already NULL), removes the per-box mapping, and calls
/// C `BK_video_set_listener(v, NULL, NULL)` only when `live_token != 0UL` —
/// so calling `None` after `video_free` still cleans maps and is safe.
///
/// Remaining boundaries: GC finalization of a leaked owned video does not
/// sweep MoonBit maps, `video_free` on a borrowed box is a no-op leaving C's
/// listener alone, and a borrowed box wrapping a C video already freed
/// elsewhere still has a non-NULL stale `b->ptr` (passing `None` to it would
/// write to freed C memory — only use handles whose C video is live or owned
/// by that box). UI thread only.
///
/// C: `void BK_video_set_listener(BKVideo * v, void (*fn)(BKVideo *, int state, void *data), void * data)`
pub fn video_set_listener(video : Video, cb : ((Video, Int) -> Unit)?) -> Unit {
  misc_ensure_tramps()
  match cb {
    Some(f) => {
      let token = mbx_video_ptr_addr_ffi(video)
      if token == 0UL {
        return
      }
      let box_id = video_handle_id(video)
      match video_listener_key_by_box.get(box_id) {
        Some(old_token) =>
          if old_token != token {
            video_listener_registry.remove(old_token)
          }
        None => ()
      }
      video_listener_registry[token] = f
      video_listener_key_by_box[box_id] = token
      mbx_video_set_listener_ffi(video, token)
    }
    None => {
      let box_id = video_handle_id(video)
      let live_token = mbx_video_ptr_addr_ffi(video)
      if live_token != 0UL {
        remove_video_listener_token_entry(live_token)
      } else {
        match video_listener_key_by_box.get(box_id) {
          Some(saved) => remove_video_listener_token_entry(saved)
          None => ()
        }
      }
      video_listener_key_by_box.remove(box_id)
      if live_token != 0UL {
        mbx_video_set_listener_ffi(video, 0UL)
      }
    }
  }
}

///|
/// Installs (or resets to default with `None`) the process-global notification
/// callback fired from image decode worker threads when background image
/// decodes finish and results are queued.
///
/// `None` does NOT disable notifications! In C `BK_image_set_notify(NULL, NULL)`
/// sets `L.notify = NULL`, and `bk_loader_notify()` (`loader.c`) branches on
/// `if (L.notify) L.notify(L.notify_data) else BK_window_wake();` — so `None`
/// RESTORES the kit's default `BK_window_wake()` behavior (used on first use /
/// before any custom `image_set_notify`). Notifications are COALESCED:
/// `push_done` returns true only when the done list was previously empty and
/// `bk_loader_notify` is called after releasing `L.lock` on that worker thread,
/// so at most one notify is fired while completed results sit unpolled.
///
/// Threading and required behavior of custom `Some(cb)`:
/// - `cb` (`() -> Unit`) runs on a NATIVE IMAGE WORKER THREAD (outside UI
///   thread), synchronously from C `shim_image_notify`. It MUST ONLY perform
///   thread-safe wake/post work — typically call `window_wake()` (C FFI wake,
///   thread-safe, coalesced by platform). NEVER call kit UI/layout/render APIs,
///   `image_poll()`, or touch MoonBit UI state from `cb` on the worker thread:
///   all of those kit/result-polling APIs are UI-thread APIs and calling them
///   from a decode worker races kit's UI state. Post to a thread-safe queue or
///   call `window_wake()` instead.
/// - When `Some(cb)` is installed it REPLACES the default `BK_window_wake`
///   branch (C calls ONLY `L.notify`, not also `BK_window_wake`). Therefore
///   your `cb` must itself wake the UI loop (e.g. `window_wake()`), otherwise
///   finished decodes sit in the loader done list and are not picked up until
///   something else wakes/polls the loop.
/// - Results reach the image cache via `BK_image_poll` (`image_poll()` in
///   `@bui`, returning count of images handed to cache) ON THE UI THREAD.
///   Native window loops' wake handlers call `BK_image_poll()` automatically
///   BEFORE invoking the wake callback on wake (Win32 `wake_proc` `WM_BK_WAKE`,
///   X11 `drain_wake`), so a custom `cb` that only calls `window_wake()` still
///   gets decoded results polled by `window_run`/`window_pump` on Win32/X11.
///   Hosts with a completely custom event loop that don't run those wake
///   handlers must wake their loop and call `image_poll()` on its UI thread.
///
/// Storage and replacement: C stores one global `L.notify`/`L.notify_data`
/// (`data` is unused — shim passes `1UL` token or NULL, C shim ignores data).
/// MoonBit keeps one closure in module `Ref` `image_notify_cb`; later
/// `image_set_notify` calls replace and drop the previous closure from that
/// `Ref`, and `None` clears the `Ref` to `None`. C never calls into a removed
/// `cb` once `BK_image_set_notify` has switched `L.notify` (a worker already
/// inside `shim_image_notify` that loaded old fn pointer before switch could
/// still be finishing — keep `cb` side-effect-free). Call on UI thread to
/// install/clear; safe to call multiple times.
///
/// C: `void BK_image_set_notify(void (*notify)(void *), void * data)`
pub fn image_set_notify(cb : (() -> Unit)?) -> Unit {
  misc_ensure_tramps()
  image_notify_cb.val = cb
  match cb {
    Some(_) => mbx_image_set_notify_ffi(1UL)
    None => mbx_image_set_notify_ffi(0UL)
  }
}

///|
/// Installs (or with `None` clears) the process-wide desktop shell/tray
/// callback listener used for tray icon clicks, tray menu selections and
/// notification activations.
///
/// C's `BK_shell_set_callbacks(const BKShellCallbacks *cb)` copies `*cb` by
/// value into one process-global static `BKShellCallbacks g_cb` (or `memset`s
/// `g_cb` to zero when `cb` is NULL — `shell.c`), replacing any previous
/// callback struct immediately. It keeps no C destructor hook because C only
/// holds function pointer + `data` pointer. Events are delivered on the UI /
/// message-loop thread ("UI-thread API (the window loop's thread; on macOS the
/// main thread); the loop delivers the events" — `BUI_kit.h`), never on
/// arbitrary OS worker threads.
///
/// How this wrapper wires C to `ops`:
/// - With `Some(ops)` the C shim (`mbx_shell_set_callbacks`) passes a stack
///   `BKShellCallbacks` with `cb.data = (void*)1UL` and `cb.emit = shim_shell_emit`
///   (non-NULL `emit` in C even when `ops.emit` is `None`; in that case C calls
///   the trampoline which finds `ops.emit == None` and does nothing).
/// - `shell_cb` module `Ref` stores `ops`; the C-to-MoonBit trampoline
///   `shell_emit_tramp` IGNORES C's `data`/`_token` and reads `shell_cb.val`
///   each time, invoking current `ops.emit` with `(tray, kind, ref_addr, a, b)`
///   (wrapping non-zero C `tray` via `tray_borrow_raw_ffi` into a borrowed
///   `Tray` handle with `is_owned()` false, or `None` when `tray_raw == 0UL`).
/// - A later `shell_set_callbacks(Some(ops2))` overwrites `shell_cb.val` (so
///   old `ops` closures are released from the module and can be GC'd — no
///   separate `forget` needed on replacement) and keeps C `emit` installed.
/// - `shell_set_callbacks(None)` sets `shell_cb.val = None` AND calls C
///   `BK_shell_set_callbacks(NULL)`, zeroing `g_cb` so C stops calling the
///   trampoline altogether.
///
/// Event kinds and payloads are detailed on `ShellCallbacksOps.emit`: mainly
/// `BK_EV_CLICK` (`2`), `BK_EV_DOUBLE` (`10`), `BK_EV_CALL` (`3` from tray menus
/// set with `tray_set_menu` — `ref_addr` equals `MenuEntry.token`, `a` is the
/// 1-based item id) and `BK_EV_ACTIVATE` (`5` from `notify` notifications).
/// Check `shell_features()` (`BK_SHELL_TRAY` bit `1`, `BK_SHELL_NOTIFY` bit
/// `2`) to know whether this build and OS actually provide tray/notification
/// backends (without them tray creation returns `None` and events never fire).
/// `tray` handles passed into `emit` are borrowed views for the duration of
/// the event — keep the original `tray_new` owner handle to call `tray_free`,
/// and call `shell_set_callbacks(None)` before shutting down shell/trays if
/// you no longer want callbacks. Do not call `context_set_host` expecting
/// shell events there — shell events bypass `BKHost` and go ONLY to
/// `BKShellCallbacks.emit`. UI thread only.
///
/// C: `void BK_shell_set_callbacks(const BKShellCallbacks * cb)`
pub fn shell_set_callbacks(ops : ShellCallbacksOps?) -> Unit {
  misc_ensure_tramps()
  shell_cb.val = ops
  match ops {
    Some(_) => mbx_shell_set_callbacks_ffi(1UL)
    None => mbx_shell_set_callbacks_ffi(0UL)
  }
}

// ---- file dialog -----------------------------------------------------------

///|
/// Runs the kit's built-in file browser as a modal-like native dialog window
/// in its OWN temporary window/context, blocking until answered or cancelled,
/// and returning chosen paths as a MoonBit `Array[String]`.
///
/// This is `BK_file_dialog` (kit's own file browser widget in a new native
/// window via `BK_file_dialog` in `kit_filebrowser.c`), NOT the OS native file
/// picker — it creates its own `"filebrowser"` node, `BKContext` and
/// `BKWindow`, shows the window and runs a nested `BK_window_pump` loop until
/// the user chooses/cancels or closes the dialog window. Must be called on
/// the main/UI window thread (`window_supported() != 0`, macOS main thread).
///
/// Parameters:
/// - `title`: dialog window title (`String` -> UTF-8 C copy). `""` is empty in
///   C and C substitutes a default title for `mode`: `"Open"`, `"Save As"` or
///   `"Select Folder"`.
/// - `mode` (`Int`): `0` = open (`FB_MODE_OPEN`), `1` = save (`FB_MODE_SAVE`),
///   `2` = select directory (`FB_MODE_DIRECTORY`). C's `mode` number setter
///   clamps value to `[0, 2]` (`BK_CLAMP`), so out-of-range values clamp to
///   nearest valid mode.
/// - `dir`: initial folder path (UTF-8); `""` is skipped so file browser uses
///   its default directory. `file`: initial file name or full path (for a
///   path, its folder becomes the initial `"dir"`); `""` is skipped.
/// - `filters`: `FixedArray[String]` of filter strings, each in the format
///   `"Label\tpattern pattern ..."` (e.g. `"Images\t*.png *.jpg"`, `"Python\t*.py"`,
///   or plain `".py"`/`"*.py"` as supported by filebrowser). `nfilters` passed
///   to C is `filters.length()` (all elements, including `""` entries — avoid
///   empty filter strings); pass `FixedArray::make(0, "")` for no filters.
///   Shim duplicates `filters` into temporary C `char **` and frees them after
///   `BK_file_dialog` returns.
/// - `multiple` (`Bool`): `true` passes `1` (allow multiple selection in open
///   mode), `false` passes `0`.
///
/// Return value and failure cases: returns the chosen file/folder paths as an
/// `Array[String]` (UTF-8 strings copied into MoonBit). Returns `[]` (empty
/// array) BOTH when the user cancelled/closed with no selection AND when
/// dialog could not run at all — C `BK_file_dialog` returns `-1` for
/// `BK_window_supported() == 0` (headless/null window backend) or builds
/// without `BUI_FILEBROWSER`, or when `BK_window_new` fails, and the shim maps
/// every `n <= 0` to `0` (freeing any `paths` C allocated and returning
/// `NULL` out-pointer), so callers cannot distinguish "cancelled" from
/// "unsupported/no window host" from `[]` alone. Only a confirmed non-empty
/// selection yields a non-empty `Array[String]` (chosen paths also for save
/// mode). Dialog's temporary context/window/node are all freed by C before
/// `BK_file_dialog` returns.
///
/// C memory lifecycle (IMPORTANT for `file_dialog` vs `file_dialog_free`):
/// raw C `BK_file_dialog` returns a heap `char **` array (`calloc` `count + 1`
/// NULL-terminated pointers) of `malloc`'d/`strdup`'d UTF-8 strings that must
/// be released with `BK_file_dialog_free` (`file_dialog_free` wrapper below).
/// This `file_dialog` wrapper handles ALL of that internally: shim stores C's
/// `char **` in a `UInt64` out-slot, wrapper converts each of the `n` strings
/// to a MoonBit `String` (`mbx_path_to_string_ffi`), and then calls
/// `mbx_file_dialog_free_paths_ffi(paths)` -> `BK_file_dialog_free` whenever
/// `paths != 0UL` BEFORE returning `Array[String]`. Callers NEVER receive a
/// C pointer from `file_dialog` and must NOT call `file_dialog_free` for its
/// result — returned `Array[String]` is pure GC-managed MoonBit data with no
/// C ownership. Side effect note: because `BK_file_dialog` internally calls
/// `BK_context_new`, creating its temporary context also resets C's global
/// animation wake and clock hooks to kit defaults (`anim_wake`, `bk_time`).
/// UI/main thread only (blocks caller's thread in nested pump loop).
///
/// C: `int BK_file_dialog(const char * title, int mode, const char * dir, const char * file, const char *const * filters, int nfilters, int multiple, char *** r_paths)`
///
/// Example:
/// ```mbt nocheck
/// let filters : FixedArray[String] = ["Images\t*.png *.jpg", "Python\t*.py"]
/// let chosen = file_dialog("Choose files", 0, "", "", filters, true)
/// let save_name = file_dialog("Save report", 1, "", "report.txt", filters, false)
/// let _ = (chosen.length(), save_name)
/// ```
pub fn file_dialog(
  title : String,
  mode : Int,
  dir : String,
  file : String,
  filters : FixedArray[String],
  multiple : Bool
) -> Array[String] {
  let out : FixedArray[UInt64] = [0UL]
  let n = mbx_file_dialog_count_ffi(
    title,
    mode,
    dir,
    file,
    filters,
    filters.length(),
    if multiple { 1 } else { 0 },
    out,
  )
  let paths = out[0]
  let result : Array[String] = []
  if n > 0 && paths != 0UL {
    for i = 0; i < n; i = i + 1 {
      result.push(mbx_path_to_string_ffi(paths, i))
    }
  }
  if paths != 0UL {
    mbx_file_dialog_free_paths_ffi(paths)
  }
  result
}

///|
/// Frees a raw C `char **` NULL-terminated path array previously returned by
/// C `BK_file_dialog` (or another C API documented as using `BK_file_dialog_free`
/// layout). Passing `paths = 0UL` is a no-op.
///
/// `paths` is the C heap ADDRESS of the `char **` array cast to `UInt64` —
/// NOT a MoonBit `Array[String]`, NOT a `Bytes` pointer, and NOT a string
/// address. The C shim calls `BK_file_dialog_free((char **)paths)` when
/// `paths != 0` (`mbx_file_dialog_free_paths` checks `if (paths)`). C's
/// `BK_file_dialog_free` walks `for (char **p = paths; p && *p; p++) free(*p);`
/// and then `free(paths)`: it relies on the array being NULL-terminated and
/// every non-NULL entry being a `malloc`/`strdup` heap pointer that `free()`
/// can release, and finally `free()`s the outer array itself.
///
/// Lifecycle rules and dangers:
/// - `file_dialog` (the MoonBit wrapper above) ALREADY converts and frees its
///   C array internally and returns `Array[String]` — it never returns a
///   `UInt64` path pointer, so never call `file_dialog_free` for `file_dialog`
///   results or pass `0UL` expecting cleanup of a MoonBit array. `file_dialog_free`
///   is ONLY for raw `UInt64` `char **` pointers obtained by calling the raw C
///   `BK_file_dialog` symbol directly from your own C FFI declarations (e.g.
///   in a host crate/package with its own `extern "c"` FFI).
/// - Each `char **` array from `BK_file_dialog` must be freed EXACTLY ONCE:
///   calling `file_dialog_free` twice on the same non-zero address, or calling
///   `BK_file_dialog_free` elsewhere and then here, is a double `free()`
///   (heap corruption). Calling on non-NULL pointers that are not a C-allocated
///   NULL-terminated `char **` array (e.g. small integer `token`s, `node_addr`
///   results, borrowed string literals or MoonBit heap pointers) causes C to
///   dereference and `free()` arbitrary memory — undefined behavior / crash.
/// - Passing `0UL` calls shim `if (paths)` check -> no C call, safe no-op. In
///   builds without `BUI_FILEBROWSER` C's `BK_file_dialog_free` is an empty
///   stub anyway (and `BK_file_dialog` never produces arrays there).
///
/// C: `void BK_file_dialog_free(char ** paths)`
pub fn file_dialog_free(paths : UInt64) -> Unit {
  mbx_file_dialog_free_paths_ffi(paths)
}

///|
extern "c" fn a11y_request_from_raw_ffi(raw : UInt64) -> A11yRequest = "mbx_a11y_request_copy"

///|
#borrow(x)
extern "c" fn a11y_request_is_null_ffi(x : A11yRequest) -> Bool = "mb_handle_is_null"

///|
/// Deep-copies the C `BKA11yRequest` struct pointed to by raw C pointer `raw`
/// (`UInt64` address, e.g. `ref_addr` of a `BK_EV_A11Y_ACTION` host event) into
/// a GC-managed struct box, or returns `None` when `raw` is `0UL` / alloc fails.
///
/// Why and when to call it: for actions requested on a host subtree node by a
/// screen reader, C's `BK_a11y_action` (`a11y.c:666-671`) creates a STACK local
/// `BKA11yRequest q = *req; q.id = src.key;` and delivers it via
/// `bk_emit(src.node, BK_EV_A11Y_ACTION, &q, req->action, 0)` -> your
/// `HostOps.emit` as `(n, kind, ref_addr, a, b)` where:
/// - `kind == BK_EV_A11Y_ACTION` (`25`), `n` is the subtree's holder `Node`
///   (borrowed handle), `ref_addr` is the address of stack `q` (valid ONLY
///   during the synchronous `emit` call — it dangles as soon as `emit` returns!),
///   `a` is `req->action` as `Double` and `b` is `0.0`.
/// Always call `a11y_request_from_raw(ref_addr)` INSIDE that callback if you
/// want to process the request after returning from `emit` (e.g. queueing UI
/// updates). Never save `ref_addr` and call this helper later with a stale
/// stack address, or pass arbitrary non-zero integers: for nonzero `raw` C
/// dereferences `src` (`*src` struct copy) and `strlen`/`memcpy`s `src->text`
/// without validation — invalid addresses crash or read garbage.
///
/// What is copied and field semantics: the shim allocates a fresh
/// `MbA11yRequest` external object (`moonbit_make_external_object`) with
/// finalizer `mbx_a11y_request_owned_finalize`, copies struct `b->v = *src`
/// and deep-copies `text` with `malloc` (`mbx_cstr_copy`; NULL stays NULL,
/// non-NULL UTF-8 copied). Reads after the event ends:
/// - `req.get_id()` (`UInt64`): `src.key` — for `BK_EV_A11Y_ACTION` this is your
///   ORIGINAL host item key (`A11yNode.id` you supplied in `a11y_set_subtree`,
///   NOT the hashed `host_id` seen in `a11y_tree` output).
/// - `req.get_action()` (`Int`): `BK_A11Y_*` action code (`BK_A11Y_CLICK` `0`,
///   `BK_A11Y_FOCUS` `1`, `BK_A11Y_SET_VALUE` `2`, increment/decrement/expand/
///   collapse/scroll-into-view/context-menu etc.).
/// - `req.get_num()` (`Double`): numeric value (for increment/set-value numeric
///   etc.). `req.get_text()` (`String`): copied `text` string or `""` when C
///   `text` was NULL (`get_text` returns `""` for both NULL and empty text).
///
/// Ownership and lifetime: returned `A11yRequest` is a struct box (not an
/// owned `MbBox` C object — do not pass to `node_free` or `is_owned`), fully
/// independent of C's stack struct and event lifetime. Its GC finalizer calls
/// `free()` on the box's copied `text` string (`free(NULL)` safe for NULL text)
/// and MoonBit GC reclaims the box itself; never `free()` anything manually.
///
/// Return `None` cases: returns `None` immediately when `raw == 0UL` (NULL
/// `ref`, e.g. non-action events or missing ref), and `None` if C returned a
/// null box (`a11y_request_is_null_ffi` -> `mb_handle_is_null`, i.e. `raw` NULL
/// or external box allocation failure). Never returns `Some` for `raw == 0`.
///
/// Relation to `a11y_action(ctx, req)` (important correction of naive usage):
/// `BK_a11y_action` performs `find(a, req->id)` looking up `req.get_id()` among
/// the LAST BUILT a11y tree's node `id`s (`a11y_tree` output `get_id()` values,
/// which for host subtree entries are hashed `host_id` values with `HOST_BIT`).
/// A `BK_EV_A11Y_ACTION` request delivered to you has ALREADY been delegated
/// to the host with `q.id` rewritten to your raw key `src.key` — handle it in
/// your host code by matching `get_id()` against your own item keys (updating
/// `a11y_set_subtree` afterwards as needed). Passing the unchanged copied `q`
/// into `a11y_action` looks up raw `src.key` in the tree's `id` column and
/// typically returns `0` (not found); to forward an action through `a11y_action`
/// instead, set `req.set_id(tree_node_id)` to an `id` from `a11y_tree` (for
/// `action` outside `0 .. BK_A11Y_ACTION_COUNT` C returns `0`). UI thread only.
pub fn a11y_request_from_raw(raw : UInt64) -> A11yRequest? {
  if raw == 0UL {
    return None
  }
  let x = a11y_request_from_raw_ffi(raw)
  if a11y_request_is_null_ffi(x) {
    None
  } else {
    Some(x)
  }
}

///|
extern "c" fn node_ptr_addr_ffi(node : Node) -> UInt64 = "mbx_node_ptr_addr"

///|
/// Returns the address of the underlying C `BKNode*` pointer behind `node`
/// as a `UInt64` (`0UL` for a null or already-freed `Node` handle).
///
/// Calls `mbx_node_ptr_addr` (`wrapper_manual.c`) which extracts `mb_node_ptr(h)`
/// (NULL-safe check of box pointer and magic) and casts the `BKNode*` to
/// `uintptr_t`. Unlike internal box-id helpers (`mb_handle_id` / `node_handle_id`,
/// which return the address of the MoonBit `MbBox` wrapper), `node_addr` is a
/// property of the C node itself, so two DIFFERENT MoonBit `Node` handle boxes
/// wrapping the same C `BKNode*` return the SAME `node_addr` value. That makes
/// it suitable as a per-node key in host-side registries (used by
/// `tree_set_row_icon` and `video`/`host` identity comparisons; for instance
/// comparing `Node` handles that might be different boxes for the same widget).
///
/// Non-owning identity only: `node_addr` neither retains the C node nor keeps
/// the MoonBit box alive. After `node_free` on the owning handle (or parent
/// free), C frees the `BKNode` and `node_addr` on an already-released `Node`
/// box returns `0UL` — while an integer `addr` saved before free is just a
/// number that may match a newly allocated `BKNode*` later (address reuse).
/// Remove user registry entries keyed by `node_addr` BEFORE freeing the node
/// and never cache `node_addr` across node frees (`@bui`'s own `row_icon`
/// registry entries are cleaned by explicit `node_free`). Also returns `0UL` when
/// `node` is a borrowed handle wrapping NULL (as `n` passed to `HostOps.emit`
/// for `BK_EV_CALL` from `open_pie` pie menus). Do not pass the returned
/// `UInt64` back to APIs expecting a `Node` box handle (they expect a box
/// pointer, not a raw `BKNode*`, and would fail magic checks or be rejected).
pub fn node_addr(node : Node) -> UInt64 {
  node_ptr_addr_ffi(node)
}
