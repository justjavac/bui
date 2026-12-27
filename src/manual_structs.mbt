// Hand-written accessors for struct fields the generated struct boxes skip:
// string and pointer fields (`RowIcon.color/item`, `A11yNode.name/description/
// value/widget`, `A11yRequest.text`, `WidgetDraw.text/text2`), plus a helper to
// pass a contiguous `BKTextSpan` array.

///|
#borrow(span, starts, ends, fg, bg, has_fg, has_bg)
extern "c" fn mbx_textarea_set_spans_ffi(
  span : Node,
  starts : FixedArray[Int],
  ends : FixedArray[Int],
  fg : FixedArray[Float],
  bg : FixedArray[Float],
  has_fg : FixedArray[Int],
  has_bg : FixedArray[Int],
  count : Int
) -> Unit = "mbx_textarea_set_spans"

///|
/// Replaces the styled text ranges (syntax highlight / text tags) of a kit
/// `"textarea"` node `n` with `spans`.
///
/// Each `TextSpan` supplies:
/// - `start` and `end`: half-open range `[start, end)` as **byte offsets** into
///   the textarea's UTF-8 text (not character or UTF-16 indices).
/// - `fg` and `bg`: 4 straight-alpha RGBA floats `[r, g, b, a]` in `0.0..1.0`,
///   used only when `has_fg` / `has_bg` is non-zero respectively.
///
/// Ranges may overlap; later entries in `spans` take precedence over earlier
/// ones on overlapping positions. The wrapper reads each handle's fields into
/// temporary parallel arrays and the C shim builds one temporary contiguous
/// `BKTextSpan` array, calls `BK_textarea_set_spans` (which copies the span
/// structs into kit-owned memory), and frees the temporary array before
/// returning. Neither the `TextSpan` handles nor their backing memory are
/// retained after the call. The kit shifts span offsets on subsequent text
/// insertions and deletions and invalidates the node.
///
/// Passing an empty `spans` array returns immediately in MoonBit without
/// calling C, so it **leaves existing spans unchanged** (this helper cannot
/// clear all spans even though C `BK_textarea_set_spans(..., 0)` would).
/// `n` must be a valid `"textarea"` node: upstream accesses `n->ext` as
/// textarea state without checking the node's class, so passing another node
/// type causes undefined behavior. Returns no status code.
///
/// C: `void BK_textarea_set_spans(BKNode * n, const BKTextSpan * spans, int count)`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let n = node_new("textarea").unwrap()
///   let sp = TextSpan::new()
///   sp.set_start(0)
///   sp.set_end(5)
///   sp.set_has_fg(1)
///   sp.set_fg(0, 1.0)
///   sp.set_fg(1, 0.2)
///   sp.set_fg(2, 0.2)
///   sp.set_fg(3, 1.0)
///   sp.set_has_bg(0)
///   textarea_set_spans_array(n, [sp])
///   node_free(n)
/// }
/// ```
pub fn textarea_set_spans_array(n : Node, spans : Array[TextSpan]) -> Unit {
  let count = spans.length()
  if count <= 0 {
    return
  }
  let starts : FixedArray[Int] = FixedArray::make(count, 0)
  let ends : FixedArray[Int] = FixedArray::make(count, 0)
  let fg : FixedArray[Float] = FixedArray::make(count * 4, 0.0)
  let bg : FixedArray[Float] = FixedArray::make(count * 4, 0.0)
  let has_fg : FixedArray[Int] = FixedArray::make(count, 0)
  let has_bg : FixedArray[Int] = FixedArray::make(count, 0)
  for i = 0; i < count; i = i + 1 {
    let sp = spans[i]
    starts[i] = sp.get_start()
    ends[i] = sp.get_end()
    has_fg[i] = sp.get_has_fg()
    has_bg[i] = sp.get_has_bg()
    for k = 0; k < 4; k = k + 1 {
      fg[i * 4 + k] = sp.get_fg(k)
      bg[i * 4 + k] = sp.get_bg(k)
    }
  }
  mbx_textarea_set_spans_ffi(n, starts, ends, fg, bg, has_fg, has_bg, count)
}

///|
#borrow(icon, out)
extern "c" fn mbx_row_icon_color_ffi(icon : RowIcon, out : FixedArray[Float]) -> Unit = "mbx_row_icon_color"

///|
/// Reads `BKRowIcon.color` (the row label's ink) into a fresh
/// `FixedArray[Float]` of 4 straight-alpha floats `[r, g, b, a]` in `0.0..1.0`.
///
/// The C field stores `unsigned char` bytes in `0..255` in RGBA order; each
/// byte is divided by `255.0`. Because the returned array is a new MoonBit
/// value filled by value, it remains valid after the enclosing
/// `tree_set_row_icon` draw callback returns (unlike borrowed pointer fields
/// such as `row_icon_item`). Returns `[0.0, 0.0, 0.0, 0.0]` when `self` is a
/// NULL or invalid struct box.
pub fn RowIcon::color(self : RowIcon) -> FixedArray[Float] {
  let out : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  mbx_row_icon_color_ffi(self, out)
  out
}

///|
#borrow(icon)
extern "c" fn mbx_row_icon_item_ffi(icon : RowIcon) -> TreeItem = "mbx_row_icon_item"

///|
/// Returns `BKRowIcon.item` (the tree item of the row being drawn) as a
/// **borrowed** `TreeItem?`, or `None` when `self` is invalid or `item` is NULL.
///
/// The returned handle has `is_owned()` equal to `false` and `tree_item_free`
/// on it is a no-op; never attempt to take ownership of or free it. The
/// underlying `BKTreeItem*` is owned by the tree and is borrowed for the
/// duration of the row-icon draw callback — read it during the callback and do
/// not retain or dereference the borrowed handle after the item or tree may
/// have been mutated or freed.
pub fn row_icon_item(icon : RowIcon) -> TreeItem? {
  treeitem_opt(mbx_row_icon_item_ffi(icon))
}

// ---- A11yNode string/pointer fields ----------------------------------------

///|
#borrow(h, s)
extern "c" fn mbx_a11y_node_set_name_ffi(h : A11yNode, s : String) -> Unit = "mbx_a11y_node_set_name"

///|
#borrow(h)
extern "c" fn mbx_a11y_node_get_name_ffi(h : A11yNode) -> String = "mbx_a11y_node_get_name"

///|
/// Sets `BKA11yNode.name` (the accessibility label, UTF-8) to a newly
/// `malloc`'d NUL-terminated UTF-8 copy of `v`, storing it in this box's
/// tracked slot `owned[0]` and pointing `name` at it.
///
/// `""` is stored as a non-NULL empty C string, never `NULL` (upstream treats
/// `NULL` and `""` both as "no name", and `get_name` returns `""` for both).
/// Safe on all public `A11yNode` boxes: plain `A11yNode::new()`,
/// `a11y_node_new_strings()`, `a11y_tree` copies (which start with deep-copied
/// strings in `owned`), and shallow struct value copies.
///
/// Memory ownership: overwrites free the previous string in `owned[0]` (the
/// slot this box itself allocated or deep-copied), never a borrowed C pointer
/// that was only shallow-copied into `v.name` at box creation. The box's GC
/// finalizer frees the last tracked string in `owned[0]` (plain `A11yNode::new()`
/// no longer leaks its last string either). `set_widget` pointers and untracked
/// borrowed `name` pointers in `v` are never freed. `a11y_set_subtree` copies
/// structs and strings again into kit-owned memory.
pub fn A11yNode::set_name(self : A11yNode, v : String) -> Unit {
  mbx_a11y_node_set_name_ffi(self, v)
}

///|
/// Returns `BKA11yNode.name` as a freshly allocated MoonBit `String` decoded
/// from its NUL-terminated UTF-8 bytes, or `""` when `name` is NULL or `self`
/// is NULL/invalid. The returned `String` owns its storage and remains valid
/// after `self` or its C string changes. Because NULL and `""` both produce
/// `""`, this getter cannot distinguish an unset name from an empty name.
pub fn A11yNode::get_name(self : A11yNode) -> String {
  mbx_a11y_node_get_name_ffi(self)
}

///|
#borrow(h, s)
extern "c" fn mbx_a11y_node_set_description_ffi(h : A11yNode, s : String) -> Unit = "mbx_a11y_node_set_description"

///|
#borrow(h)
extern "c" fn mbx_a11y_node_get_description_ffi(h : A11yNode) -> String = "mbx_a11y_node_get_description"

///|
/// Sets `BKA11yNode.description` (auxiliary accessibility description, UTF-8)
/// to a newly `malloc`'d NUL-terminated UTF-8 copy of `v`, calling `free()` on
/// the previous slot pointer first. `""` stores an empty C string, not `NULL`.
///
/// Memory rules match `A11yNode::set_name` (tracked slot `owned[1]`): overwrites
/// free the previous tracked copy and the box's GC finalizer frees the last
/// tracked string on every `A11yNode` box (including plain `A11yNode::new()`);
/// borrowed `description` pointers shallow-copied into `v` are never freed.
pub fn A11yNode::set_description(self : A11yNode, v : String) -> Unit {
  mbx_a11y_node_set_description_ffi(self, v)
}

///|
/// Returns `BKA11yNode.description` as a freshly copied MoonBit `String` (`""`
/// when the C pointer is NULL or `self` is invalid). The result is independent
/// of the box and safe to keep; NULL and `""` are indistinguishable here.
pub fn A11yNode::get_description(self : A11yNode) -> String {
  mbx_a11y_node_get_description_ffi(self)
}

///|
#borrow(h, s)
extern "c" fn mbx_a11y_node_set_value_ffi(h : A11yNode, s : String) -> Unit = "mbx_a11y_node_set_value"

///|
#borrow(h)
extern "c" fn mbx_a11y_node_get_value_ffi(h : A11yNode) -> String = "mbx_a11y_node_get_value"

///|
/// Sets `BKA11yNode.value` (value as text, e.g. for text fields or combo boxes,
/// UTF-8) to a newly `malloc`'d NUL-terminated UTF-8 copy of `v`, calling
/// `free()` on the previous slot pointer first. `""` stores an empty C string,
/// not `NULL`.
///
/// Memory rules match `A11yNode::set_name` (tracked slot `owned[2]`): overwrites
/// free prior tracked copies and every `A11yNode` box's GC finalizer (including
/// plain `A11yNode::new()`) frees the last tracked string on collection; borrowed
/// `value` pointers in `v` are never freed.
pub fn A11yNode::set_value(self : A11yNode, v : String) -> Unit {
  mbx_a11y_node_set_value_ffi(self, v)
}

///|
/// Returns `BKA11yNode.value` as a freshly copied MoonBit `String` (`""` when
/// the C pointer is NULL or `self` is invalid). The result owns its own memory
/// and stays valid after `self` is changed or collected.
pub fn A11yNode::get_value(self : A11yNode) -> String {
  mbx_a11y_node_get_value_ffi(self)
}

///|
#borrow(h, node)
extern "c" fn mbx_a11y_node_set_widget_ffi(h : A11yNode, node : Node) -> Unit = "mbx_a11y_node_set_widget"

///|
#borrow(h)
extern "c" fn mbx_a11y_node_get_widget_ffi(h : A11yNode) -> Node = "mbx_a11y_node_get_widget"

///|
/// Sets `BKA11yNode.widget` to the raw `BKNode *` pointer behind `v` — an
/// existing kit node that this accessibility entry stands for. Per
/// `BUI_kit.h`, such an entry takes its role, value, states and actions from
/// the kit node (while a non-empty `name` given here replaces the kit node's
/// own name).
///
/// Ownership and lifetime: the pointer is **borrowed and not retained** by this
/// box. Neither the `A11yNode` box's GC finalizer nor `set_widget` ever frees or
/// retains the C node, and the MoonBit `Node` wrapper box `v` itself is not kept
/// alive by `self` — what must outlive uses of this `A11yNode` is the underlying
/// C `BKNode` in the UI tree. Passing an invalid/NULL inner `Node` stores NULL.
/// When `self` is later passed to `a11y_set_subtree` (`BK_a11y_set_subtree`), the
/// kit validates `widget` (must belong to the same tree, not be an ancestor/self
/// of the subtree holder or already held by another subtree holder) and clears
/// the kit's stored `widget` pointer automatically if that C node is freed.
pub fn A11yNode::set_widget(self : A11yNode, v : Node) -> Unit {
  mbx_a11y_node_set_widget_ffi(self, v)
}

///|
/// Returns `BKA11yNode.widget` as a **borrowed** `Node?` handle, or `None` when
/// `widget` is NULL or `self` is invalid.
///
/// The returned handle has `is_owned()` equal to `false` and `node_free` on it
/// is a no-op (the kit node belongs to its tree, never to this `A11yNode` box).
/// The handle wraps the raw `BKNode*` at call time: use it while that kit node
/// is known to be alive, and do not retain it past tree teardown.
pub fn A11yNode::get_widget(self : A11yNode) -> Node? {
  node_opt(mbx_a11y_node_get_widget_ffi(self))
}

// ---- A11yRequest text ------------------------------------------------------

///|
#borrow(h, s)
extern "c" fn mbx_a11y_request_set_text_ffi(h : A11yRequest, s : String) -> Unit = "mbx_a11y_request_set_text"

///|
#borrow(h)
extern "c" fn mbx_a11y_request_get_text_ffi(h : A11yRequest) -> String = "mbx_a11y_request_get_text"

///|
/// Sets `BKA11yRequest.text` (the string payload for `BK_A11Y_SET_VALUE` and
/// screen-reader action requests) to a newly `malloc`'d NUL-terminated UTF-8
/// copy of `v`, calling `free()` on the pointer currently in this box's `text`
/// slot.
///
/// `""` is stored as a non-NULL empty C string (`""`), NOT the NULL pointer that
/// selects the numeric value. Upstream `kit_do` for `BK_A11Y_SET_VALUE` checks
/// `text` by pointer:
/// - non-NULL `text` (even `""`) is applied as text (via textarea set-text or
///   the widget class's `from_text` handler);
/// - `num` is used **only when `text` is NULL** (and `num` is finite — not
///   NaN/Inf — and the target widget has `CLS_VALUE`).
/// Therefore never call `set_text("")` to request a numeric `num` update: to
/// leave `text` NULL, simply do not call `set_text` on a fresh box whose `text`
/// started NULL (and verify with `get_text_opt()`, which returns `None` iff
/// the C `text` pointer is NULL).
///
/// Ownership rules (tracked slot `owned[0]`): `set_text` frees the previously
/// tracked string in `owned[0]` (NULL initially on fresh boxes, or the
/// deep-copied initial string on `a11y_request_from_raw` copies) and never
/// frees a borrowed C `text` pointer that was only shallow-copied into `v`.
/// Every `A11yRequest` box's GC finalizer (`A11yRequest::new()`,
/// `a11y_request_new_strings()`, and `a11y_request_from_raw`) frees the last
/// tracked string when the box is collected — no per-request leak on any box
/// source. Boxes from `a11y_request_new_strings()` and `A11yRequest::new()`
/// start with genuine `NULL` `text`.
pub fn A11yRequest::set_text(self : A11yRequest, v : String) -> Unit {
  mbx_a11y_request_set_text_ffi(self, v)
}

///|
/// Returns `BKA11yRequest.text` as a freshly allocated MoonBit `String` copied
/// from the NUL-terminated UTF-8 C string, or `""` when `text` is NULL or `self`
/// is NULL/invalid. The returned `String` is independent of the box and safe to
/// retain after `self` is changed or garbage-collected.
///
/// Because NULL is mapped to `""`, `get_text` cannot distinguish NULL (`num`
/// fallback for `BK_A11Y_SET_VALUE`) from a non-NULL empty C string `""` (set
/// empty text). Use `A11yRequest::get_text_opt` when you need that NULL vs
/// non-NULL distinction.
pub fn A11yRequest::get_text(self : A11yRequest) -> String {
  mbx_a11y_request_get_text_ffi(self)
}

///|
#borrow(h)
extern "c" fn mbx_a11y_request_text_ptr_ffi(h : A11yRequest) -> CStr = "mbx_a11y_request_text_ptr"

///|
/// Returns `BKA11yRequest.text` as `Some(s)` when the C `text` pointer is
/// non-NULL (including `Some("")` for a non-NULL empty string) and `None` when
/// it is `NULL` (the case where `BK_A11Y_SET_VALUE` uses numeric `num` instead).
///
/// Unlike `get_text()` (which maps both `NULL` and `""` to `""`), this method
/// preserves the NULL versus non-NULL pointer distinction and also returns
/// `None` when `self` is NULL/invalid. The returned `String` is a freshly
/// allocated MoonBit copy of the NUL-terminated UTF-8 bytes, so it stays valid
/// independently of the box's lifetime and of later `set_text` overwrites.
///
/// C: `const char *` field `BKA11yRequest.text` (read via `mbx_a11y_request_text_ptr`)
pub fn A11yRequest::get_text_opt(self : A11yRequest) -> String? {
  cstr_to_opt(mbx_a11y_request_text_ptr_ffi(self))
}

// ---- WidgetDraw text fields ------------------------------------------------

///|
#borrow(h, s)
extern "c" fn mbx_widget_draw_set_text_ffi(h : WidgetDraw, s : String) -> Unit = "mbx_widget_draw_set_text"

///|
#borrow(h)
extern "c" fn mbx_widget_draw_get_text_ffi(h : WidgetDraw) -> String = "mbx_widget_draw_get_text"

///|
/// Sets `BKWidgetDraw.text` (the widget label, UTF-8) to a newly `malloc`'d
/// NUL-terminated UTF-8 copy of `v`. `""` stores a non-NULL empty C string,
/// never `NULL` (both draw as no text).
///
/// Memory ownership (tracked slot `owned[0]`): the new `malloc`'d string is
/// recorded in `self`'s `owned[0]` slot. Overwriting `text` frees the previous
/// tracked string in `owned[0]`, and `WidgetDraw` boxes free their remaining
/// tracked strings in their GC finalizer — so repeated `set_text` calls do
/// NOT leak. Borrowed C `text` pointers shallow-copied into `wd.v` (e.g. from
/// a C struct value copy) start with `owned[0] == NULL` and are never freed.
///
/// `draw_widget_strings(r, wd, text, text2)` remains useful when you want to
/// pass per-frame strings without mutating `wd`'s own string slots. Numeric
/// fields of `wd` (`kind`, `state`, `corners`, `align`, `rect`, `clip`,
/// `text_rect`, `value`, `color`, `aux`) use their generated numeric setters.
pub fn WidgetDraw::set_text(self : WidgetDraw, v : String) -> Unit {
  mbx_widget_draw_set_text_ffi(self, v)
}

///|
/// Returns `BKWidgetDraw.text` as a freshly allocated MoonBit `String` decoded
/// from its UTF-8 bytes, or `""` when `text` is NULL or `self` is NULL/invalid.
///
/// The returned `String` is a copy owned by MoonBit and safe to keep even if
/// `self`'s C string slot is later overwritten or `self` is collected (unlike
/// borrowing the C pointer). NULL and `""` both produce `""`. This getter
/// allocates only the returned MoonBit `String` and never frees C memory.
pub fn WidgetDraw::get_text(self : WidgetDraw) -> String {
  mbx_widget_draw_get_text_ffi(self)
}

///|
#borrow(h, s)
extern "c" fn mbx_widget_draw_set_text2_ffi(h : WidgetDraw, s : String) -> Unit = "mbx_widget_draw_set_text2"

///|
#borrow(h)
extern "c" fn mbx_widget_draw_get_text2_ffi(h : WidgetDraw) -> String = "mbx_widget_draw_get_text2"

///|
/// Sets `BKWidgetDraw.text2` — the secondary label string (`BUI_kit.h`: value
/// text drawn right of `text` for `BK_WIDGET_NUMBER` / `BK_WIDGET_SLIDER`, or
/// the shortcut text for `BK_WIDGET_MENU_ITEM`) — to a newly `malloc`'d
/// NUL-terminated UTF-8 copy of `v`. `""` stores an empty C string, not `NULL`.
///
/// Memory rules match `WidgetDraw::set_text` (tracked slot `owned[1]`): the
/// new string is tracked by `self`, overwrites free the previous tracked
/// string, and the box's GC finalizer frees the last tracked string — no leak
/// per call. Borrowed `text2` pointers in `wd.v` are never freed. Use
/// `draw_widget_strings(r, wd, text, text2)` when you prefer to leave `wd`'s
/// own string slots untouched during drawing.
pub fn WidgetDraw::set_text2(self : WidgetDraw, v : String) -> Unit {
  mbx_widget_draw_set_text2_ffi(self, v)
}

///|
/// Returns `BKWidgetDraw.text2` (secondary value/shortcut text) as a freshly
/// copied MoonBit `String`, or `""` when `text2` is NULL or `self` is
/// NULL/invalid. The result is an independent copy safe to retain; NULL and
/// `""` both yield `""`. Does not allocate or free C memory.
pub fn WidgetDraw::get_text2(self : WidgetDraw) -> String {
  mbx_widget_draw_get_text2_ffi(self)
}

// ---- ImeEvent string fields ------------------------------------------------

///|
#borrow(h, s)
extern "c" fn mbx_ime_event_set_result_ffi(h : ImeEvent, s : String) -> Unit = "mbx_ime_event_set_result"

///|
#borrow(h)
extern "c" fn mbx_ime_event_get_result_ffi(h : ImeEvent) -> String = "mbx_ime_event_get_result"

///|
/// Sets `BKImeEvent.result` — the text committed by the input method editor
/// (IME), UTF-8 — to a newly `malloc`'d NUL-terminated UTF-8 copy of `v`.
/// `""` stores a non-NULL empty C string (kit checks `e->result && e->result[0]`
/// when deciding whether to insert committed text), not `NULL`.
///
/// Memory ownership (tracked slot `owned[0]`): the new string is tracked by
/// `self`, overwrites free the previous tracked string, and `ImeEvent` box GC
/// finalizers free remaining tracked strings — repeated `set_result` calls do
/// not leak. Borrowed `result` pointers in `ev` are never freed.
/// `ime_event_strings(ctx, type_, ev, result, composite)` is also available
/// when you want to pass strings for one `BK_ime_event` call without mutating
/// `ev`'s string slots at all. Numeric IME fields (`cursor_pos`, `sel_start`,
/// `sel_end` — byte offsets in `composite`, `-1` for none) are set via their
/// generated setters on `ev`.
pub fn ImeEvent::set_result(self : ImeEvent, v : String) -> Unit {
  mbx_ime_event_set_result_ffi(self, v)
}

///|
/// Returns `BKImeEvent.result` (committed IME text) as a freshly allocated
/// MoonBit `String`, or `""` when `result` is NULL or `self` is NULL/invalid.
/// The result is an owned copy safe to keep after `self` changes. NULL and
/// `""` both yield `""` (kit treats both as "no committed text" anyway).
pub fn ImeEvent::get_result(self : ImeEvent) -> String {
  mbx_ime_event_get_result_ffi(self)
}

///|
#borrow(h, s)
extern "c" fn mbx_ime_event_set_composite_ffi(h : ImeEvent, s : String) -> Unit = "mbx_ime_event_set_composite"

///|
#borrow(h)
extern "c" fn mbx_ime_event_get_composite_ffi(h : ImeEvent) -> String = "mbx_ime_event_get_composite"

///|
/// Sets `BKImeEvent.composite` — the in-progress composition string still being
/// edited by the IME (UTF-8), drawn underlined at the caret — to a newly
/// `malloc`'d NUL-terminated UTF-8 copy of `v`. `""` stores a non-NULL empty C
/// string, not `NULL`. Pair with `cursor_pos` (byte offset of the IME caret in
/// `composite`, `-1` for none) and `sel_start`/`sel_end` (byte offsets of the
/// clause being converted, `-1` for none) via `ev.set_cursor_pos(...)` etc.
///
/// Like `ImeEvent::set_result` (tracked slot `owned[1]`), this setter tracks
/// the new string on the box, frees the previous tracked copy on overwrite,
/// and frees the last tracked string on GC — repeated calls do not leak and
/// borrowed `composite` pointers in `ev` are never freed. Use
/// `ime_event_strings(ctx, type_, ev, result, composite)` when you prefer to
/// leave `ev`'s string slots untouched while forwarding IME events.
pub fn ImeEvent::set_composite(self : ImeEvent, v : String) -> Unit {
  mbx_ime_event_set_composite_ffi(self, v)
}

///|
/// Returns `BKImeEvent.composite` (the current in-progress composition text)
/// as a freshly allocated MoonBit `String`, or `""` when `composite` is NULL or
/// `self` is NULL/invalid. The returned `String` is an independent MoonBit copy
/// and remains valid after `self` or its C string changes.
pub fn ImeEvent::get_composite(self : ImeEvent) -> String {
  mbx_ime_event_get_composite_ffi(self)
}

///|
#borrow(h_wd, text, text2)
extern "c" fn mbx_draw_widget_strings_ffi(
  h_raster : Raster,
  h_wd : WidgetDraw,
  text : String,
  text2 : String
) -> Unit = "mbx_draw_widget_strings"

///|
/// Immediately draws widget description `wd` into raster `r` via
/// `BK_draw_widget` with `text` and `text2` supplied directly as strings,
/// without touching or leaking `wd`'s own string fields.
///
/// How the shim works: makes a stack copy `tmp = *wd` (so all numeric fields —
/// `kind` (`BK_WIDGET_*`), `state` (`BK_WS_*` flags), `corners` (`BK_CORNERS_*`
/// bits, `BK_CORNERS_ALL` = `15` for a lone widget), `align` (`0` left, `1`
/// center, `2` right, `-1` widget default), `rect` `[x, y, w, h]` in pixels,
/// `clip` `[x0, y0, x1, y1]`, `text_rect`, `value`, `color` and `aux` floats) —
/// and overrides `tmp.text` and `tmp.text2` with temporary `malloc`'d UTF-8
/// copies of `text` and `text2`. Both temporary strings are non-NULL during C
/// (`""` is passed as a non-NULL empty C string, never NULL) and are `free()`d
/// immediately after `BK_draw_widget` returns. Nothing is retained from `text`
/// or `text2` and `wd` itself is never modified — safe to call every frame
/// without changing `wd`'s string fields (unlike `WidgetDraw::set_text` /
/// `set_text2`, which also remain leak-free). Returns `Unit` and does
/// nothing when `r` or `wd` wraps a NULL C pointer.
///
/// Clipping behavior of `BK_draw_widget`: if called outside an active
/// `BK_render` on `r` (when `r` is not the kit's current draw raster), it
/// temporarily binds kit drawing to `r` and resets kit's draw clip to the full
/// raster (`0, 0, width, height`); otherwise it uses the active render pass's
/// current clip. If `wd`'s `clip` has `clip[2] > clip[0]` (i.e. `x1 > x0`), that
/// rectangle (floored/ceiled to whole pixels) is pushed as an additional
/// narrowing clip for the duration of the draw and popped afterwards. A
/// `text_rect` with width `<= 0` means the widget's default text placement;
/// `color` alpha `< 0` on label kinds means theme text color.
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let r = raster_create(120, 32).unwrap()
///   let wd = WidgetDraw::new()
///   wd.set_kind(BK_WIDGET_BUTTON)
///   wd.set_corners(BK_CORNERS_ALL)
///   wd.set_rect(0, 2.0)
///   wd.set_rect(1, 2.0)
///   wd.set_rect(2, 116.0)
///   wd.set_rect(3, 28.0)
///   draw_widget_strings(r, wd, "OK", "Ctrl+O")
///   let _ = raster_width(r)
///   raster_free(r)
/// }
/// ```
pub fn draw_widget_strings(
  r : Raster,
  wd : WidgetDraw,
  text : String,
  text2 : String
) -> Unit {
  mbx_draw_widget_strings_ffi(r, wd, text, text2)
}

///|
#borrow(h_ctx, h_ev, result, composite)
extern "c" fn mbx_ime_event_strings_ffi(
  h_ctx : Context,
  type_ : Int,
  h_ev : ImeEvent,
  result : String,
  composite : String
) -> Int = "mbx_ime_event_strings"

///|
/// Forwards one platform IME composition event to `ctx` via `BK_ime_event`,
/// supplying `result` and `composite` strings safely for the duration of the
/// call without mutating `ev` or leaking heap strings.
///
/// Implementation: copies `ev` by value into a C stack `BKImeEvent tmp` (so
/// numeric fields `cursor_pos`, `sel_start`, `sel_end` — byte offsets in
/// `composite` or `-1` — come from `ev`'s setters), points `tmp.result` and
/// `tmp.composite` at temporary `malloc`'d UTF-8 copies of `result` and
/// `composite` (always non-NULL; `""` gives an empty C string), calls
/// `BK_ime_event(ctx, type_, &tmp)`, frees both temporary strings immediately
/// after it returns, and returns C's status. `BK_ime_event` itself copies any
/// composition text it keeps into kit-owned state (`bk_ime_comp_set`) and
/// handles committed `result` synchronously, so nothing borrows the freed
/// strings afterwards. `ev` is never modified, and calling this repeatedly per
/// composition keystroke is leak-free and leaves `ev`'s string slots unchanged.
///
/// `type_` must be one of the `BK_IME_*` constants:
/// - `BK_IME_COMPOSITION_START` (`0`): begins composition, sets `composing`
///   and deletes the current text selection in the focused field; resets
///   composition text to `""` (ignores `result`/`composite` arguments on this
///   branch). Pass `""` for both strings and an `ImeEvent::new()` template.
/// - `BK_IME_COMPOSITION` (`1`): updates in-progress composition text from
///   `composite` (and caret/selection byte offsets from `ev`). If `result` is
///   non-empty (its first C byte is nonzero, `e->result[0] != 0`), its UTF-8
///   text is inserted as typed text through
///   `BK_key(ctx, result, "", 0)` (normal undoable text insertion and change
///   notification) and composition continues per `c->composing` state.
/// - `BK_IME_COMPOSITION_END` (`2`): ends composition (`composing = false`)
///   and clears stored composition text; upstream `BK_ime_event` does **not**
///   commit `result` on this branch (commit text via a `BK_IME_COMPOSITION`
///   event with non-empty `result` instead).
/// Any other `type_` is rejected by C and returns `0`.
///
/// Returns C's `Int` result: `1` when handled (a valid `type_` and a focused
/// widget in `ctx` with an IME composition target — an editable text field or
/// textarea), `0` otherwise (including `ctx`/`ev` with NULL C pointers, no
/// focused IME-capable widget, or invalid `type_`). `ctx` and `ev` are borrowed
/// only during the call.
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let root = node_new("frame").unwrap()
///   let ctx = context_new(root).unwrap()
///   let ev = ImeEvent::new()
///   ev.set_cursor_pos(1)
///   ev.set_sel_start(-1)
///   ev.set_sel_end(-1)
///   let handled = ime_event_strings(ctx, BK_IME_COMPOSITION, ev, "a", "a")
///   let _ = handled
///   context_free(ctx)
///   node_free(root)
/// }
/// ```
pub fn ime_event_strings(
  ctx : Context,
  type_ : Int,
  ev : ImeEvent,
  result : String,
  composite : String
) -> Int {
  mbx_ime_event_strings_ffi(ctx, type_, ev, result, composite)
}

///|
extern "c" fn mbx_a11y_node_owned_new_ffi() -> A11yNode = "mbx_a11y_node_owned_new"

///|
/// Allocates a zero-initialized `A11yNode` value-struct box whose string fields
/// (`name`, `description`, `value`) are tracked in the box's `owned` slots and
/// freed by its tracked-string GC finalizer.
///
/// Initial state: all numeric fields (`id`, `parent`, `role`, `level`, `flags`,
/// `x/y/w/h`, `num/min/max/step`) are `0`, `widget` is NULL, and the three
/// string pointers are genuine `NULL` (not `""`). `get_name()`, `get_description()`
/// and `get_value()` return `""` initially because NULL maps to `""` in getters.
///
/// Pair with `A11yNode::set_name`, `set_description`, and `set_value`, which
/// free the previous tracked slot string and install fresh `malloc`'d UTF-8 copies:
/// - overwriting fields repeatedly frees each replaced tracked string immediately
///   (no string leak on overwrites);
/// - when the `A11yNode` box itself is garbage-collected, its finalizer frees
///   the last tracked `name`, `description`, and `value` strings and clears
///   their `owned` slots (never touching borrowed pointers only present in `v`).
/// Plain `A11yNode::new()` also starts with NULL string slots and uses the same
/// tracked-string GC finalizer, so it has the same no-leak behavior on setters.
/// (`A11yNode` boxes returned by `a11y_tree` also track their deep-copied
/// initial strings in `owned`, so `set_*` and GC finalization free those
/// copies too.)
///
/// Ownership boundary: the finalizer frees **only** the three C strings — it
/// never frees `widget` (`BKNode*` borrowed via `set_widget`) and does not own
/// any kit node. When attaching a subtree with `a11y_set_subtree`, the kit
/// copies all node structs and strings into kit-owned memory, so these boxes
/// and their strings only need to stay alive for the `a11y_set_subtree` call.
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let info = a11y_node_new_strings()
///   info.set_id(1UL)
///   info.set_parent(-1)
///   info.set_role(BK_ROLE_BUTTON)
///   info.set_name("Apply")
///   info.set_value("ready")
///   let _ = info.get_name()
///   let _ = info.get_value()
/// }
/// ```
pub fn a11y_node_new_strings() -> A11yNode {
  mbx_a11y_node_owned_new_ffi()
}

///|
extern "c" fn mbx_a11y_request_owned_new_ffi() -> A11yRequest = "mbx_a11y_request_owned_new"

///|
/// Allocates a zero-initialized `A11yRequest` value-struct box whose `text`
/// string slot is **owned by the box** and `free()`d by its custom GC finalizer.
///
/// Initial state: `id = 0UL`, `action = 0` (`BK_A11Y_CLICK`), `num = 0.0`, and
/// `text` is genuine `NULL` (so `get_text()` returns `""` and `get_text_opt()`
/// returns `None`, while the C pointer remains NULL until `set_text` is called).
///
/// Why NULL `text` matters: for `BK_A11Y_SET_VALUE` (`action` = `2`, constant
/// `BK_A11Y_SET_VALUE`), upstream `BK_a11y_action` uses `num` only when C `text`
/// is NULL (and `num` is finite); non-NULL `text` — including `""` set by
/// `set_text("")` — is treated as string text instead. So for numeric set-value
/// requests leave `set_text` uncalled on this box; for string set-value requests
/// call `set_text(v)`, which replaces (and `free()`s) any prior string copy and
/// installs a fresh `malloc`'d UTF-8 copy.
///
/// Lifetime: `set_text` frees the previous tracked pointer in `owned[0]` on
/// overwrite, and the box's GC finalizer frees whatever tracked string copy
/// (if any) remains when the box becomes unreachable — no per-request string
/// leak. Plain `A11yRequest::new()` now uses the same tracked finalizer too
/// (identical NULL-start and free-on-GC behavior). Boxes from
/// `a11y_request_from_raw` also track their deep-copied initial `text`, so
/// `set_text` is safe on them too. When passed to `a11y_action(ctx, req)`, C
/// reads `id`/`action`/`num`/`text` synchronously during the call and never
/// retains or frees the box's `text` pointer.
pub fn a11y_request_new_strings() -> A11yRequest {
  mbx_a11y_request_owned_new_ffi()
}
