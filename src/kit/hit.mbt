// Immediate-mode hit-region stack for custom-drawn widgets (pure MoonBit,
// no node tree or TEA coupling).

///|
/// Immediate-mode hit-region registry of type `HitStack[T]` mapping hit
/// rectangles to arbitrary host values `T` (widget ids, action tags, enum
/// indices, etc.). Hit testing follows the reverse of insertion order:
/// `hit_at` scans stored entries from last added to first added, matching
/// painter's order where regions drawn/pushed later sit visually on top and
/// win overlap tests.
///
/// All rectangles are tested with half-open containment
/// `[x, x + w) x [y, y + h)` in `RectF`'s coordinate space (fractional pixels):
/// a point exactly on a right/bottom edge belongs to the neighbour, and empty
/// rectangles (`w <= 0` or `h <= 0`) are never registered and never match.
///
/// Typical immediate-mode frame loop:
/// 1. Call `clear()` once per rebuild (e.g. per layout/draw pass), never per query.
/// 2. Push regions in paint order (background panels first, overlaid popups,
///    menus and tooltips last) via `add` (`Rect`) or `add_rectf` (`RectF`).
/// 3. Query `hit_at(pointer_x, pointer_y)` from input handlers to find the
///    topmost value (or `None` for background/no hit).
///
/// Modal scrim pattern (blocks click-through): push the full-window scrim
/// rectangle with a dedicated "swallow/dismiss" value AFTER background rows
/// and BEFORE the modal's own buttons. Clicks on modal buttons hit the buttons
/// (added later, tested first); clicks anywhere else inside the scrim hit the
/// scrim entry and never reach background rows underneath, while `None` still
/// tells you a point missed every region (for example a window close button
/// outside the scrim if you left it uncovered — cover the whole window to be sure).
///
/// This is a `pub(all)` generic struct; `items` stores `(RectF, value)` pairs
/// in insertion order and is public for inspection, but prefer `add`,
/// `add_rectf` and `clear` so empty-rectangle filtering is preserved. The
/// stack does not store or manage `T` lifetimes beyond the array itself.
///
/// Example:
/// ```mbt nocheck
/// let hits : HitStack[Int] = HitStack::new()
/// hits.add(Rect::new(0, 0, 800, 600), 1)
/// hits.add(Rect::new(0, 0, 800, 600), 0)
/// hits.add(Rect::new(300, 250, 200, 40), 2)
/// let on_button = hits.hit_at(400.0, 270.0)
/// let on_scrim = hits.hit_at(20.0, 20.0)
/// let outside = hits.hit_at(900.0, 900.0)
/// let _ = (on_button, on_scrim, outside)
/// ```
pub(all) struct HitStack[T] {
  /// Stored `(rect, value)` entries in insertion order (`items[items.length() - 1]`
  /// is tested first by `hit_at`). Prefer `add`/`add_rectf`/`clear` rather than
  /// pushing directly so empty rectangles stay excluded.
  items : Array[(RectF, T)]
}

///|
/// Creates an empty `HitStack[T]` with no regions (`count() == 0`, `hit_at`
/// always returns `None` until regions are added). Because `T` only appears in
/// return positions/method arguments, annotate the type when type inference
/// needs it, e.g. `let hits : HitStack[Int] = HitStack::new()` or
/// `let hits = HitStack::new()` once a typed `add` follows.
pub fn[T] HitStack::new() -> HitStack[T] {
  { items: [] }
}

///|
/// Removes all registered regions from `self` (`count()` becomes `0`) without
/// changing capacity invariants; typically called once per frame/layout pass
/// right before re-adding regions in paint order. Pure in-memory mutation.
pub fn[T] HitStack::clear(self : HitStack[T]) -> Unit {
  self.items.clear()
}

///|
/// Returns the number of registered hit regions currently stored (only
/// non-empty rectangles successfully added are counted; ignored empty
/// rectangles do not contribute to `count()`).
pub fn[T] HitStack::count(self : HitStack[T]) -> Int {
  self.items.length()
}

///|
/// Registers an integer `Rect` hit region with associated value `value` and
/// pushes it onto the top of hit-test priority (regions added later are tested
/// first by `hit_at`). `rect` is converted to fractional coordinates via
/// `rect.to_float()` for storage. Empty rectangles (`w <= 0` or `h <= 0`) are
/// silently ignored (nothing pushed). Duplicate values `value` at different
/// rects are allowed; overlapping rects resolve by insertion order, newest
/// first, not by smallest area.
pub fn[T] HitStack::add(self : HitStack[T], rect : Rect, value : T) -> Unit {
  if !rect.is_empty() {
    self.items.push((rect.to_float(), value))
  }
}

///|
/// Registers a fractional `RectF` hit region with associated value `value` for
/// sub-pixel layout boxes (e.g. fractional panel bounds or `RectF` items from
/// custom layout); behaves identically to `add` including topmost-last-added
/// priority and ignoring empty rectangles (`w <= 0.0` or `h <= 0.0`). Values
/// are compared with half-open containment `[x, x + w) x [y, y + h)` — points
/// exactly on right/bottom boundaries fall through to a lower region or `None`.
pub fn[T] HitStack::add_rectf(
  self : HitStack[T],
  rect : RectF,
  value : T
) -> Unit {
  if !rect.is_empty() {
    self.items.push((rect, value))
  }
}

///|
/// Hit-tests point `(x, y)` (fractional pixel coordinates in the same space as
/// the rectangles passed to `add`/`add_rectf`, e.g. `ev.x`/`ev.y` when
/// regions were built in node-local coordinates, or window coordinates for
/// window-space regions) and returns `Some(value)` for the topmost region
/// containing it — scanning from the most recently added entry backwards to
/// the first — or `None` when no stored region contains `(x, y)`. Pure query:
/// does not mutate the stack, consume hits or hide modal regions. Keep modal
/// scrims in the stack (until modal closes) to keep blocking background hits.
pub fn[T] HitStack::hit_at(self : HitStack[T], x : Double, y : Double) -> T? {
  for i = self.items.length() - 1; i >= 0; i = i - 1 {
    let item = self.items[i]
    if item.0.contains(x, y) {
      return Some(item.1)
    }
  }
  None
}
