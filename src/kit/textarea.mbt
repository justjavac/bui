// Multi-line text areas (C: BK_textarea_* 10, BKTextSpan; text via the
// node's "value" string property; offsets are UTF-8 byte offsets).

///|
/// A styled byte range of a text area (C: `BKTextSpan`): foreground and/or
/// background colour for `[start, end)`.
pub(all) struct TextSpan {
  /// Start byte offset (inclusive) into the UTF-8 `"value"` text.
  start : Int
  /// End byte offset (exclusive) of the styled range.
  end : Int
  /// Foreground colour override (`None` keeps default text colour).
  fg : Rgba?
  /// Background highlight colour (`None` for no highlight).
  bg : Rgba?
}

///|
/// Creates a span over UTF-8 byte range `[start, end)` with optional `fg` and `bg` colours.
pub fn TextSpan::new(
  start : Int,
  end : Int,
  fg? : Rgba,
  bg? : Rgba
) -> TextSpan {
  { start, end, fg, bg }
}

///|
/// A glyph position inside a text area, in window pixels: the top-left of the
/// glyph at the offset and the line height (C: `BK_textarea_pos` outputs).
pub(all) struct TextPos {
  /// Glyph position x (top-left x) in window pixels.
  x : Double
  /// Glyph position y (top-left y) in window pixels.
  y : Double
  /// Line height at that position in pixels.
  h : Double
}

///|
/// C: `void BK_textarea_insert(BKNode * n, int offset, const char * text)`
///
/// Inserts `text` at byte offset `offset` of the text area's `"value"` (no-op
/// on non-`"textarea"` nodes, which otherwise would dereference foreign `ext` state).
pub fn textarea_insert(node : Node, offset : Int, text : String) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_insert(node.inner, offset, text)
}

///|
/// C: `void BK_textarea_delete(BKNode * n, int start, int end)`
///
/// Deletes the bytes `[start, end)` of the text area's `"value"`.
pub fn textarea_delete(node : Node, start : Int, end : Int) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_delete(node.inner, start, end)
}

///|
/// C: `int BK_textarea_caret(BKNode * n)`
///
/// The caret's byte offset.
pub fn textarea_caret(node : Node) -> Int {
  if node.kind() != "textarea" {
    return 0
  }
  @bui.textarea_caret(node.inner)
}

///|
/// C: `void BK_textarea_set_caret(BKNode * n, int offset)`
pub fn textarea_set_caret(node : Node, offset : Int) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_set_caret(node.inner, offset)
}

///|
/// C: `int BK_textarea_selection(BKNode * n, int * r_start, int * r_end)`
///
/// The selected byte range, or `None` when nothing is selected.
pub fn textarea_selection(node : Node) -> (Int, Int)? {
  if node.kind() != "textarea" {
    return None
  }
  let start : FixedArray[Int] = [0]
  let end : FixedArray[Int] = [0]
  if @bui.textarea_selection(node.inner, start, end) != 0 {
    Some((start[0], end[0]))
  } else {
    None
  }
}

///|
/// C: `void BK_textarea_set_selection(BKNode * n, int start, int end)`
pub fn textarea_set_selection(node : Node, start : Int, end : Int) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_set_selection(node.inner, start, end)
}

///|
/// C: `void BK_textarea_set_spans(BKNode * n, const BKTextSpan * spans, int count)`
///
/// Replaces the text area's styled ranges (copied by the kit).
pub fn textarea_set_spans(node : Node, spans : Array[TextSpan]) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  let n = spans.length()
  if n == 0 {
    @bui.textarea_set_spans(node.inner, @bui.TextSpan::new(), 0)
    return
  }
  let boxes : Array[@bui.TextSpan] = []
  for i = 0; i < n; i = i + 1 {
    let sp = spans[i]
    let b = @bui.TextSpan::new()
    b.set_start(sp.start)
    b.set_end(sp.end)
    match sp.fg {
      Some(c) => {
        b.set_has_fg(1)
        let f = c.to_floats()
        for k = 0; k < 4; k = k + 1 {
          b.set_fg(k, f[k])
        }
      }
      None => b.set_has_fg(0)
    }
    match sp.bg {
      Some(c) => {
        b.set_has_bg(1)
        let f = c.to_floats()
        for k = 0; k < 4; k = k + 1 {
          b.set_bg(k, f[k])
        }
      }
      None => b.set_has_bg(0)
    }
    boxes.push(b)
  }
  @bui.textarea_set_spans_array(node.inner, boxes)
}

///|
/// C: `int BK_textarea_index_at(BKNode * n, int x, int y)`
///
/// The byte offset of the glyph at window coordinates `(x, y)`.
pub fn textarea_index_at(node : Node, x : Int, y : Int) -> Int {
  if node.kind() != "textarea" {
    return 0
  }
  @bui.textarea_index_at(node.inner, x, y)
}

///|
/// C: `void BK_textarea_pos(BKNode * n, int offset, float * r_x, float * r_y, float * r_h)`
///
/// The window position (device pixels) of the glyph at byte offset `offset`.
pub fn textarea_pos(node : Node, offset : Int) -> TextPos {
  if node.kind() != "textarea" {
    return { x: 0.0, y: 0.0, h: 0.0 }
  }
  let x : FixedArray[Float] = [0.0]
  let y : FixedArray[Float] = [0.0]
  let h : FixedArray[Float] = [0.0]
  @bui.textarea_pos(node.inner, offset, x, y, h)
  { x: x[0].to_double(), y: y[0].to_double(), h: h[0].to_double() }
}

///|
/// C: `void BK_textarea_see(BKNode * n, int offset)`
///
/// Scrolls the text area so the line at byte offset `offset` is visible.
pub fn textarea_see(node : Node, offset : Int) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_see(node.inner, offset)
}
