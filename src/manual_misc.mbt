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
/// C: `void BK_context_set_header(BKContext * ctx, BKNode * header)`
///
/// Sets (or clears with `None`) the context's fixed top bar.
pub fn context_set_header(ctx : Context, header : Node?) -> Unit {
  match header {
    Some(h) => mbx_context_set_header_ffi(ctx, node_handle_id(h))
    None => mbx_context_set_header_ffi(ctx, 0UL)
  }
}

///|
/// C: `void BK_focus_node(BKContext * ctx, BKNode * n)`
///
/// Gives a text-editing node keyboard focus (`None` ends the current edit).
pub fn focus_node(ctx : Context, node : Node?) -> Unit {
  match node {
    Some(h) => mbx_focus_node_ffi(ctx, node_handle_id(h))
    None => mbx_focus_node_ffi(ctx, 0UL)
  }
}

///|
/// C: `void BK_tree_select(BKNode * tree, BKTreeItem * item)`
///
/// Selects a tree row (`None` clears the selection).
pub fn tree_select(tree : Node, item : TreeItem?) -> Unit {
  match item {
    Some(h) => mbx_tree_select_ffi(tree, treeitem_handle_id(h))
    None => mbx_tree_select_ffi(tree, 0UL)
  }
}

// ---- clipboard -------------------------------------------------------------

///|
/// C: `char * BK_clipboard_get(BKContext * ctx)`
///
/// Returns the clipboard text (the malloc'd C string is copied and freed).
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
/// C: `const uint32_t * BUI_raster_pixels(const BuiRaster * r)`
///
/// Returns a copy of the frame pixels (`0x00RRGGBB` or premultiplied
/// `0xAARRGGBB` with alpha, row-major, `width * height * 4` bytes).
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
/// C: `const uint32_t * BK_imbuf_pixels(const BKImBuf * ib, int frame)`
///
/// Returns a copy of one frame's pixels (premultiplied `0xAARRGGBB`,
/// `width * height * 4` bytes), or `None` for a bad frame.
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
/// C: `int BUI_raster_damage(const BuiRaster * r, const int (**r_rects)[4])`
///
/// Returns the damaged rectangles `(x, y, w, h)` from the last frame.
pub fn raster_damage(r : Raster) -> Array[(Int, Int, Int, Int)] {
  let tmp : FixedArray[Int] = FixedArray::make(64, 0)
  let n = mbx_raster_damage_copy_ffi(r, tmp, 16)
  let out : Array[(Int, Int, Int, Int)] = []
  for i = 0; i < n; i = i + 1 {
    out.push((tmp[i * 4], tmp[i * 4 + 1], tmp[i * 4 + 2], tmp[i * 4 + 3]))
  }
  out
}

// ---- text ------------------------------------------------------------------

///|
/// C: `int BUI_text_font_dir(int i, char * r_dir, int cap)`
///
/// Font folder `i` the text engine looks in, or `None` past the last.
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
/// C: `const void * BUI_text_default_font(int * r_len)`
///
/// A copy of the embedded default UI face (variable Inter), or `None`.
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
/// C: `const uint8_t * BUI_text_run_mask(const BuiTextRun * run, int * r_w, int * r_h, int * r_ox, int * r_ascent)`
///
/// Copies the run's 8-bit coverage mask into `Bytes`. `dims` (length >= 4)
/// receives `w`, `h`, `ox`, `ascent`. Returns `(mask, dims)` or `None`.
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
/// C: `void BK_link_fields(BKNode *const * fields, int n)`
///
/// Links the widgets of an array as sibling navigation fields.
pub fn link_fields(fields : FixedArray[Node]) -> Unit {
  mbx_link_fields_ffi(fields)
}

///|
/// C: `void BK_tree_set_roots(BKNode * tree, BKTreeItem *const * roots, int n)`
///
/// Sets the tree's root items (the items stay owned by the caller).
pub fn tree_set_roots(tree : Node, roots : FixedArray[TreeItem]) -> Unit {
  mbx_tree_set_roots_ffi(tree, roots)
}

// ---- accessibility ---------------------------------------------------------

///|
/// C: `int BK_a11y_set_subtree(BKNode * node, const BKA11yNode * nodes, int n)`
///
/// Attaches a flat accessibility subtree to `node` (the structs and their
/// strings are copied by the kit, so `nodes` and its `A11yNode` handles only
/// need to live for the call). `nodes` may be empty to remove the subtree.
/// Returns `1` on success, or `0` for invalid input (the previous subtree
/// then stays unchanged; e.g. bad ids/parents, invalid strings or widgets
/// outside `node`'s tree).
pub fn a11y_set_subtree(node : Node, nodes : FixedArray[A11yNode]) -> Int {
  mbx_a11y_set_subtree_ffi(node, nodes)
}

///|
/// C: `int BK_a11y_tree(BKContext * ctx, const char * title, const BKA11yNode ** r_nodes, uint64_t * r_focus)`
///
/// Reads the accessibility tree the kit currently describes for window title
/// `title` (the root node first, named `title`), returning `(nodes, focus_id)`
/// or `None` when C returns a negative count (e.g. a null context handle).
/// When the count is `0` (feature off), returns `Some(([], focus_id))`. Each
/// `A11yNode` in the result is an independent struct copy owning a copy of its
/// strings (its box's finalizer frees them), so the result stays valid after
/// subsequent calls (unlike C's borrowed array).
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
let video_listener_registry : Map[UInt64, (Video, Int) -> Unit] = Map([])

///|
let image_notify_cb : Ref[(() -> Unit)?] = Ref(None)

///|
/// Shell callbacks (`BKTray` events: `kind` is a `BK_EV_*` value).
pub(all) struct ShellCallbacksOps {
  /// Called for shell/tray events as `(tray, kind, ref_addr, a, b)`. `tray` is
  /// a borrowed `Tray` handle (`None` when the event carries no tray; `is_owned()`
  /// is `false`); `kind` is a `BK_EV_*` value; `ref_addr` is the raw `void *`
  /// `ref` value as an integer (`0` when NULL, decode strings with `cstr_from_raw`);
  /// `a` and `b` are the event's numeric payload.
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
/// C: `void BK_tree_set_row_icon(BKNode * tree, BKRowIconFn draw, void * user)`
///
/// Draws tree row marks with `cb` (or restores the kit's icons with `None`).
/// `cb` receives a `RowIcon` struct copy for one mark (its `item`/`raster`
/// pointers and `row_icon_item` result are borrowed and only valid during the
/// call). Registrations are keyed by `tree`'s C `BKNode*` address in a module map
/// and have no C destructor hook: call `tree_set_row_icon(tree, None)` before
/// freeing the tree so the closure is removed from the map. Non-`"tree"` or null
/// nodes are ignored without registering anything.
pub fn tree_set_row_icon(tree : Node, cb : ((RowIcon) -> Unit)?) -> Unit {
  if node_type(tree) != Some("tree") {
    return
  }
  misc_ensure_tramps()
  let token = node_addr(tree)
  if token == 0UL {
    return
  }
  match cb {
    Some(f) => {
      row_icon_registry[token] = f
      mbx_tree_set_row_icon_ffi(tree, token)
    }
    None => {
      row_icon_registry.remove(token)
      mbx_tree_set_row_icon_ffi(tree, 0UL)
    }
  }
}

///|
#borrow(video)
extern "c" fn mbx_video_ptr_addr_ffi(video : Video) -> UInt64 = "mbx_video_ptr_addr"

///|
/// C: `void BK_video_set_listener(BKVideo * v, void (*fn)(BKVideo *, int state, void *data), void * data)`
///
/// Called on every video state change as `(video, state)` where `video` is a
/// borrowed `Video` handle (`is_owned()` is `false`). Registrations are keyed
/// by `video`'s handle identity in a module map with no C destructor hook:
/// call `video_set_listener(video, None)` before freeing the video so the
/// closure is dropped from the map. Different wrappers around the same C
/// `BKVideo*` share one registry key.
pub fn video_set_listener(video : Video, cb : ((Video, Int) -> Unit)?) -> Unit {
  misc_ensure_tramps()
  let token = mbx_video_ptr_addr_ffi(video)
  if token == 0UL {
    return
  }
  match cb {
    Some(f) => {
      video_listener_registry[token] = f
      mbx_video_set_listener_ffi(video, token)
    }
    None => {
      video_listener_registry.remove(token)
      mbx_video_set_listener_ffi(video, 0UL)
    }
  }
}

///|
/// C: `void BK_image_set_notify(void (*notify)(void *), void * data)`
///
/// Installs the global callback called from the image worker thread when
/// decoded images are ready (`None` removes it). Only one callback is held in
/// a module-level `Ref`. The callback must only post/wake the UI thread (e.g.
/// `window_wake`) and must never call kit APIs from the worker thread.
pub fn image_set_notify(cb : (() -> Unit)?) -> Unit {
  misc_ensure_tramps()
  image_notify_cb.val = cb
  match cb {
    Some(_) => mbx_image_set_notify_ffi(1UL)
    None => mbx_image_set_notify_ffi(0UL)
  }
}

///|
/// C: `void BK_shell_set_callbacks(const BKShellCallbacks * cb)`
///
/// Installs the process-wide shell (tray) callbacks (`None` passes NULL to C
/// and clears them). Only one `ShellCallbacksOps` is kept in a module-level
/// `Ref`; a later call replaces the previous one.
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
/// C: `int BK_file_dialog(const char * title, int mode, const char * dir, const char * file, const char *const * filters, int nfilters, int multiple, char *** r_paths)`
///
/// Opens the kit's file dialog (mode: 0 open, 1 save, ... see the header) and
/// returns the chosen paths, or an empty array when cancelled.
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
/// C: `void BK_file_dialog_free(char ** paths)`
///
/// Frees a path array returned by the C API. `file_dialog` above already
/// copies and frees its result; this entry exists for callers that go
/// through the raw C API directly and is a no-op on 0.
pub fn file_dialog_free(paths : UInt64) -> Unit {
  mbx_file_dialog_free_paths_ffi(paths)
}

///|
extern "c" fn a11y_request_from_raw_ffi(raw : UInt64) -> A11yRequest = "mbx_a11y_request_copy"

///|
#borrow(x)
extern "c" fn a11y_request_is_null_ffi(x : A11yRequest) -> Bool = "mb_handle_is_null"

///|
/// Copies a `BKA11yRequest` (the raw `ref` of a `BK_EV_A11Y_ACTION` event, e.g.
/// obtained from an event's ref address) into an owned struct box, returning
/// `None` when `raw` is `0` (`NULL`). The struct and its `text`
/// string are deep-copied (`text` is freed by the box's GC finalizer), so the
/// result can be kept and passed to `a11y_action` after the event call ends.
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
/// The address of the C `BKNode` behind `node` (`0` for a null handle). An
/// identity key for host-side registries.
pub fn node_addr(node : Node) -> UInt64 {
  node_ptr_addr_ffi(node)
}
