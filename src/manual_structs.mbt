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
/// C: `void BK_textarea_set_spans(BKNode * n, const BKTextSpan * spans, int count)`
///
/// Sets the text area's styled ranges from an array of `TextSpan` handles
/// (read field-by-field into one temporary contiguous `BKTextSpan` array for
/// the call and freed afterwards; the kit copies what it needs). An empty
/// `spans` array returns without calling C and does not clear existing spans.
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
/// `BKRowIcon.color`: the row's ink as straight-alpha floats `[r, g, b, a]` in
/// `0.0..1.0` (the C `0..255` bytes scaled by `1/255`).
pub fn RowIcon::color(self : RowIcon) -> FixedArray[Float] {
  let out : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  mbx_row_icon_color_ffi(self, out)
  out
}

///|
#borrow(icon)
extern "c" fn mbx_row_icon_item_ffi(icon : RowIcon) -> TreeItem = "mbx_row_icon_item"

///|
/// The row's tree item as a borrowed `TreeItem?` (`None` when the C pointer is
/// NULL). The handle is not owned (`is_owned()` is `false`, and `tree_item_free`
/// on it is a no-op); use it only during the draw callback.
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
/// Sets `BKA11yNode.name` to a newly allocated UTF-8 C copy (freeing the
/// previous string pointer in this box). `""` is stored as an empty C string,
/// not `NULL`.
pub fn A11yNode::set_name(self : A11yNode, v : String) -> Unit {
  mbx_a11y_node_set_name_ffi(self, v)
}

///|
/// Returns `BKA11yNode.name` as a MoonBit `String` (`""` when NULL).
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
/// Sets `BKA11yNode.description` to a newly allocated UTF-8 C copy (freeing
/// the previous string pointer in this box). `""` stores an empty C string,
/// not `NULL`.
pub fn A11yNode::set_description(self : A11yNode, v : String) -> Unit {
  mbx_a11y_node_set_description_ffi(self, v)
}

///|
/// Returns `BKA11yNode.description` as a MoonBit `String` (`""` when NULL).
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
/// Sets `BKA11yNode.value` to a newly allocated UTF-8 C copy (freeing the
/// previous string pointer in this box). `""` stores an empty C string,
/// not `NULL`.
pub fn A11yNode::set_value(self : A11yNode, v : String) -> Unit {
  mbx_a11y_node_set_value_ffi(self, v)
}

///|
/// Returns `BKA11yNode.value` as a MoonBit `String` (`""` when NULL).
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
/// Sets `BKA11yNode.widget` to the raw `BKNode *` behind `v`: the kit node this
/// entry stands for. The pointer is borrowed (not retained); `v` must outlive
/// uses of this `A11yNode`.
pub fn A11yNode::set_widget(self : A11yNode, v : Node) -> Unit {
  mbx_a11y_node_set_widget_ffi(self, v)
}

///|
/// Returns `BKA11yNode.widget` as a borrowed `Node?` (`None` when NULL). The
/// handle has `is_owned()` == `false` and `node_free` on it is a no-op.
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
/// Sets `BKA11yRequest.text` (`BK_A11Y_SET_VALUE`'s text) to a newly allocated
/// UTF-8 C copy, freeing the previous `text` pointer in this box. `""` stores
/// an empty C string, not the `NULL` that tells `BK_a11y_action` to use `num`.
pub fn A11yRequest::set_text(self : A11yRequest, v : String) -> Unit {
  mbx_a11y_request_set_text_ffi(self, v)
}

///|
/// Returns `BKA11yRequest.text` as a MoonBit `String` (`""` when NULL).
pub fn A11yRequest::get_text(self : A11yRequest) -> String {
  mbx_a11y_request_get_text_ffi(self)
}

// ---- WidgetDraw text fields ------------------------------------------------

///|
#borrow(h, s)
extern "c" fn mbx_widget_draw_set_text_ffi(h : WidgetDraw, s : String) -> Unit = "mbx_widget_draw_set_text"

///|
#borrow(h)
extern "c" fn mbx_widget_draw_get_text_ffi(h : WidgetDraw) -> String = "mbx_widget_draw_get_text"

///|
/// Sets `BKWidgetDraw.text` (the label) to a newly allocated UTF-8 C copy (`""`
/// stores an empty string, not `NULL`). The previous slot pointer is not freed
/// (shallow boxes may hold borrowed C strings there). For repeated immediate
/// drawing without string leaks prefer `@kit.Raster::draw_widget`, which passes
/// stack strings to `mbx_draw_widget_strings`.
pub fn WidgetDraw::set_text(self : WidgetDraw, v : String) -> Unit {
  mbx_widget_draw_set_text_ffi(self, v)
}

///|
/// Returns `BKWidgetDraw.text` as a MoonBit `String` (`""` when NULL).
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
/// Sets `BKWidgetDraw.text2` (the value text / shortcut) to a newly allocated
/// UTF-8 C copy (`""` stores an empty string, not `NULL`). Like `set_text`, the
/// previous slot pointer is not freed because it may be C-owned on shallow boxes.
pub fn WidgetDraw::set_text2(self : WidgetDraw, v : String) -> Unit {
  mbx_widget_draw_set_text2_ffi(self, v)
}

///|
/// Returns `BKWidgetDraw.text2` as a MoonBit `String` (`""` when NULL).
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
/// Sets `BKImeEvent.result` (the text the IME committed) to a newly allocated
/// UTF-8 C copy (`""` stores an empty string, not `NULL`). The previous slot
/// pointer is not freed (it may point to C-owned memory on shallow boxes).
pub fn ImeEvent::set_result(self : ImeEvent, v : String) -> Unit {
  mbx_ime_event_set_result_ffi(self, v)
}

///|
/// Returns `BKImeEvent.result` as a MoonBit `String` (`""` when NULL).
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
/// Sets `BKImeEvent.composite` (the text still being composed) to a newly
/// allocated UTF-8 C copy (`""` stores an empty string, not `NULL`). Like
/// `set_result`, the previous slot pointer is not freed.
pub fn ImeEvent::set_composite(self : ImeEvent, v : String) -> Unit {
  mbx_ime_event_set_composite_ffi(self, v)
}

///|
/// Returns `BKImeEvent.composite` as a MoonBit `String` (`""` when NULL).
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
/// Calls `BK_draw_widget` with a stack copy of `wd` whose `text` and `text2`
/// fields are temporary UTF-8 copies of `text` and `text2` (freed before
/// returning). Numeric fields come from `wd` (use `@bui.WidgetDraw::new()` plus
/// its numeric setters); nothing is leaked or retained after the call.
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
/// Calls `BK_ime_event` with a stack copy of `ev` whose `result` and `composite`
/// fields are temporary UTF-8 copies of `result` and `composite` (freed before
/// returning). Returns C's result (`1` when handled, `0` otherwise); no heap
/// strings or struct boxes leak per call.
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
/// Allocates a zero-initialized `A11yNode` box with a custom finalizer that
/// frees its `name`/`description`/`value` strings when the box is collected.
/// Use this (with `set_name`/`set_description`/`set_value`, which replace and
/// free prior owned strings) instead of `A11yNode::new()` when filling string
/// fields repeatedly without leaks.
pub fn a11y_node_new_strings() -> A11yNode {
  mbx_a11y_node_owned_new_ffi()
}

///|
extern "c" fn mbx_a11y_request_owned_new_ffi() -> A11yRequest = "mbx_a11y_request_owned_new"

///|
/// Allocates a zero-initialized `A11yRequest` box whose `text` string is freed
/// by the box's GC finalizer (and freed again safely on overwrite by `set_text`).
pub fn a11y_request_new_strings() -> A11yRequest {
  mbx_a11y_request_owned_new_ffi()
}
