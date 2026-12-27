// Multi-line text areas (C: BK_textarea_* 10, BKTextSpan; text via the
// node's "value" string property; offsets are UTF-8 byte offsets).

///|
/// A styled byte range of a text area (`BKTextSpan`): optional foreground ink
/// and/or background highlight applied to `[start, end)` of the node's UTF-8
/// `"value"` string.
///
/// `start` and `end` are **UTF-8 byte offsets**, not character indices or
/// UTF-16 code units — compute them from string prefixes with `utf8_byte_len`
/// and keep them on UTF-8 character boundaries (`0 <= start <= end <=
/// utf8_byte_len(text)`). Ranges are half-open (`end` itself is not included).
/// When spans overlap, background highlights are painted first in array
/// order, and for foreground text later entries in the `spans` array win
/// (a span with `fg = None` does not clear an earlier matching `fg`).
pub(all) struct TextSpan {
  /// Start byte offset (inclusive) into the UTF-8 `"value"` text (`0` is the
  /// very beginning of the string). Keep on a UTF-8 character boundary.
  start : Int
  /// End byte offset (exclusive) of the styled range into the UTF-8
  /// `"value"` text. Use `utf8_byte_len(prefix)` of the desired prefix to
  /// obtain it without counting characters by hand.
  end : Int
  /// Foreground (text ink) colour override in straight-alpha `Rgba`
  /// (`0.0..1.0` channels). `None` keeps the text area's default text colour
  /// (and leaves any earlier overlapping span's `fg` in effect).
  fg : Rgba?
  /// Background highlight colour in straight-alpha `Rgba` (`0.0..1.0`
  /// channels), drawn behind the text of the intersected line segment.
  /// `None` draws no highlight for this span.
  bg : Rgba?
}

///|
/// Creates a `TextSpan` over the half-open UTF-8 byte range `[start, end)` of a
/// text area's `"value"` string, with optional foreground `fg` and background
/// highlight `bg` colours (`Rgba` channels `0.0..1.0`, straight alpha).
///
/// Offsets are UTF-8 byte offsets, not `String` character indices — derive
/// them with `utf8_byte_len` on UTF-8 character boundaries. Passing both
/// `fg=None` and `bg=None` creates an inert span that changes nothing visible.
pub fn TextSpan::new(
  start : Int,
  end : Int,
  fg? : Rgba,
  bg? : Rgba
) -> TextSpan {
  { start, end, fg, bg }
}

///|
/// Window position and line height of a caret/byte offset inside a text area
/// (outputs of C `BK_textarea_pos`).
///
/// All three values are in window/device pixels (the same coordinate space as
/// pointer events delivered to `Context` and `textarea_index_at`), not
/// node-local coordinates and not CSS points.
pub(all) struct TextPos {
  /// X coordinate (left edge of the caret/glyph position) in window pixels,
  /// including the text area's inner padding and line width before `offset`.
  x : Double
  /// Y coordinate of the **top** of the visual line containing `offset` in
  /// window pixels (not the text baseline), accounting for vertical scroll
  /// offset of the text area.
  y : Double
  /// Height of that visual line in window pixels. A caret rectangle can be
  /// drawn at `(x, y, width, h)`.
  h : Double
}

///|
/// Inserts `text` into the `"value"` string of a `"textarea"` node at UTF-8
/// byte offset `offset`.
///
/// - `offset` is measured in UTF-8 bytes from the start of `"value"` (use
///   `utf8_byte_len` on prefixes); it is clamped by C to `0..byte_length`.
///   Pass offsets on UTF-8 character boundaries — C clamps the numeric range
///   but does not snap mid-character offsets.
/// - Caret movement: if the caret was at `offset` or later (`caret >= offset`),
///   it advances by the inserted UTF-8 byte count so it stays after the same
///   following character; a caret strictly before `offset` is unchanged.
/// - Selection and spans: any selection is cleared (anchor collapsed), and
///   existing `TextSpan` byte ranges are shifted by the inserted length so they
///   stay attached to their text.
/// - Events: programmatic insertion invalidates the node but does **not**
///   emit `Change` (`BK_EV_CHANGE`); only interactive user edits do.
/// - Non-`"textarea"` nodes are ignored (`node.kind() != "textarea"` returns
///   immediately without touching foreign `ext` state).
///
/// To replace the entire text at once use `node.set_str("value", text)` (note
/// that setting `"value"` also clears all spans and collapses selection).
///
/// C: `void BK_textarea_insert(BKNode * n, int offset, const char * text)`
pub fn textarea_insert(node : Node, offset : Int, text : String) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_insert(node.inner, offset, text)
}

///|
/// Deletes the UTF-8 byte range `[start, end)` from the `"value"` string of a
/// `"textarea"` node and invalidates it.
///
/// Bounds are clamped in C to `start` in `0..len` and `end` in `start..len`
/// (so `end <= start` deletes nothing). `start` and `end` are UTF-8 byte
/// offsets; pass UTF-8 character boundaries to avoid splitting a multi-byte
/// character. If the caret is after `start` it moves back by the deleted byte
/// count (or to `start` if it lay inside the deleted range); any selection is
/// collapsed and existing `TextSpan` ranges are shifted/clamped. Does **not**
/// emit a `Change` event. No-op on non-`"textarea"` nodes.
///
/// C: `void BK_textarea_delete(BKNode * n, int start, int end)`
pub fn textarea_delete(node : Node, start : Int, end : Int) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_delete(node.inner, start, end)
}

///|
/// Returns the current caret position as a UTF-8 byte offset from the start of
/// the text area's `"value"` string (`0` at the very start), or `0` when
/// `node` is not a `"textarea"`. When a non-empty selection exists, the caret
/// is one endpoint of it (see `textarea_set_selection`).
///
/// C: `int BK_textarea_caret(BKNode * n)`
pub fn textarea_caret(node : Node) -> Int {
  if node.kind() != "textarea" {
    return 0
  }
  @bui.textarea_caret(node.inner)
}

///|
/// Moves the caret to UTF-8 byte offset `offset` (clamped to `0..byte_len` of
/// `"value"`) and collapses any selection to it. Pass offsets on UTF-8
/// character boundaries; C does not snap offsets to character boundaries.
/// Invalidates the node without emitting `Change`. No-op on non-`"textarea"`
/// nodes.
///
/// C: `void BK_textarea_set_caret(BKNode * n, int offset)`
pub fn textarea_set_caret(node : Node, offset : Int) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_set_caret(node.inner, offset)
}

///|
/// Returns the current selection as `Some((start, end))` with normalized UTF-8
/// byte offsets `start <= end` (`[start, end)` selected, `start` = smaller
/// offset even if the selection was made backwards), or `None` when nothing
/// is selected (`anchor` unset or `anchor == caret`) or when `node` is not a
/// `"textarea"`.
///
/// C: `int BK_textarea_selection(BKNode * n, int * r_start, int * r_end)`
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
/// Sets the text selection so the selection anchor is at byte offset `start`
/// and the caret is at byte offset `end` (both UTF-8 byte offsets into
/// `"value"`, each clamped to `0..byte_len`).
///
/// Unlike `textarea_selection()`, which always returns `(min, max)`, the two
/// endpoints here are kept as given: passing `start > end` creates a backward
/// selection whose `textarea_caret()` is `end` and whose `textarea_selection()`
/// returns `Some((end, start))`. Passing `start == end` collapses the selection
/// to a caret at that offset. Pass UTF-8 character boundary offsets. Does not
/// emit `Change`; no-op on non-`"textarea"` nodes.
///
/// C: `void BK_textarea_set_selection(BKNode * n, int start, int end)`
pub fn textarea_set_selection(node : Node, start : Int, end : Int) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_set_selection(node.inner, start, end)
}

///|
/// Replaces all styled ranges (`TextSpan` tags, e.g. syntax highlighting or
/// rich-text tags) of a `"textarea"` node with `spans`, and invalidates it.
///
/// The C kit copies the span structs and colours into its own storage before
/// this returns, so the `spans` array and its values may be discarded or
/// mutated afterwards. Pass an empty array `[]` to clear every span.
///
/// Byte offsets refer to the current UTF-8 `"value"` text: keep
/// `0 <= start <= end <= utf8_byte_len(value)` on UTF-8 character boundaries
/// for crisp highlighting. Note how other edits interact with spans:
/// `textarea_insert` and `textarea_delete` shift/clamp existing spans to stay
/// with their text, interactive user edits keep them too, but replacing the
/// whole text via `node.set_str("value", ...)` resets all spans to none (so
/// re-apply spans after setting `"value"`). No-op on non-`"textarea"` nodes.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let ta = Node::new(NodeKind::Textarea).unwrap()
/// ta.geom_set_manager(GeomManager::Pack)
/// ta.geom_set("fill", 1.0)
/// ta.geom_set("expand", 1.0)
/// let _ = ta.set_str("value", "hello world")
/// let _ = root.add(ta)
/// let ctx = Context::new(root)
/// let r = Raster::new(240, 80).unwrap()
/// ignore(ctx.render(r, 240, 80, full=true))
/// let prefix = utf8_byte_len("hello")
/// let fg = Rgba::rgb(1.0, 0.4, 0.3)
/// let bg = Rgba::new(0.2, 0.4, 0.8, 0.4)
/// textarea_set_spans(ta, [
///   TextSpan::new(0, prefix, fg=fg),
///   TextSpan::new(prefix, utf8_byte_len("hello world"), bg=bg),
/// ])
/// textarea_set_selection(ta, 0, prefix)
/// ignore(textarea_selection(ta))
/// textarea_insert(ta, utf8_byte_len("hello world"), "!")
/// textarea_delete(ta, utf8_byte_len("hello world"), utf8_byte_len("hello world") + 1)
/// let pos = textarea_pos(ta, prefix)
/// ignore(textarea_index_at(ta, pos.x.to_int(), pos.y.to_int()))
/// textarea_see(ta, prefix)
/// textarea_set_spans(ta, [])
/// let _ = ctx.free()
/// let _ = r.free()
/// let _ = root.free()
/// text_sync()
/// ```
///
/// C: `void BK_textarea_set_spans(BKNode * n, const BKTextSpan * spans, int count)`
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
/// Converts window coordinates `(x, y)` (in window/device pixels, e.g. from a
/// pointer event) into a UTF-8 byte offset in the text area's `"value"`
/// string: the insertion byte offset before the glyph at `(x, y)` (using the
/// halfway point of each character to decide before/after), or the line's end
/// byte offset (before any `\n`) when `x` is past the line's last glyph. The
/// vertical position picks the visual line, clamped to the first/last line.
///
/// Because `x`/`y` are **window** coordinates (matching `textarea_pos` output
/// and `Context` event coordinates), convert node-local coordinates first
/// with `node.local_to_window` if you have local values. Result depends on
/// current layout, scroll offset and soft-wrap state — render or lay out the
/// tree first (e.g. via `Context::render` or a window frame) so geometry and
/// line breaks are up to date. Offsets returned on characters lie on UTF-8
/// character boundaries. Returns `0` on non-`"textarea"` nodes.
///
/// C: `int BK_textarea_index_at(BKNode * n, int x, int y)`
pub fn textarea_index_at(node : Node, x : Int, y : Int) -> Int {
  if node.kind() != "textarea" {
    return 0
  }
  @bui.textarea_index_at(node.inner, x, y)
}

///|
/// Returns the window position (`TextPos`: top-left `(x, y)` in window/device
/// pixels and line height `h` in pixels) of the caret/glyph at UTF-8 byte
/// offset `offset` (clamped to `0..byte_len` of `"value"`).
///
/// `offset` is a UTF-8 byte offset — use `utf8_byte_len` on prefixes rather
/// than character counts, and keep offsets on character boundaries. The
/// position accounts for node position, inner padding and current scroll
/// offset, and `y` is the top of the visual line (wrap-dependent). Like
/// `textarea_index_at`, layout must have run for meaningful coordinates
/// (e.g. after `Context::render` or a window draw). Returns
/// `{ x: 0.0, y: 0.0, h: 0.0 }` on non-`"textarea"` nodes.
///
/// C: `void BK_textarea_pos(BKNode * n, int offset, float * r_x, float * r_y, float * r_h)`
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
/// Scrolls the text area vertically, if needed, so that the visual line
/// containing UTF-8 byte offset `offset` is within the visible lines
/// (clamped to `0..byte_len` of `"value"`). Lines above the viewport scroll
/// down minimally to show that line at the top; lines below scroll up to show
/// it at the bottom; an already-visible line causes no scroll change.
///
/// Only the vertical scroll offset changes — the caret, selection and spans
/// are left untouched. Invalidates the node; no-op on non-`"textarea"` nodes.
/// Note text lines break at `\n`, and soft wrap to the node width applies when
/// `"grow"` is non-zero (or in browser/`"html"` look when `"wrap"` is not `0`).
///
/// C: `void BK_textarea_see(BKNode * n, int offset)`
pub fn textarea_see(node : Node, offset : Int) -> Unit {
  if node.kind() != "textarea" {
    return
  }
  @bui.textarea_see(node.inner, offset)
}
