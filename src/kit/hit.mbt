// Immediate-mode hit-region stack for custom-drawn widgets (pure MoonBit,
// no node tree or TEA coupling).

///|
/// Hit-region registry whose hit order is the reverse of insertion order
/// (matching paint order: regions drawn later / on top are tested first).
///
/// Typical immediate-mode loop: call `clear()` before (re)building regions in
/// paint order, `add` / `add_rectf` each interactive box, then query `hit_at`.
/// Zero-area rectangles are ignored, and empty `RectF`s never match.
///
/// To prevent clicks passing through a modal scrim into background rows, push
/// the full-window scrim rectangle with a scrim value (e.g. `Some(HitDismiss)`)
/// AFTER background rows and BEFORE the modal's buttons: clicks outside the
/// modal buttons hit the scrim instead of background rows underneath.
///
/// ```mbt nocheck
/// let hits : @kit.HitStack[Int] = @kit.HitStack::new()
/// hits.add(@kit.Rect::new(0, 0, 800, 600), 1)      // background row/button
/// hits.add(@kit.Rect::new(0, 0, 800, 600), 0)      // modal scrim (swallows clicks)
/// hits.add(@kit.Rect::new(300, 250, 200, 40), 2)   // modal button
/// hits.hit_at(400.0, 270.0) // Some(2); hits.hit_at(20.0, 20.0) -> Some(0)
/// ```
pub(all) struct HitStack[T] {
  /// Stored hit entries in insertion order (prefer `add` / `clear`).
  items : Array[(RectF, T)]
}

///|
/// Creates an empty `HitStack` (no regions, `hit_at` returns `None`).
pub fn[T] HitStack::new() -> HitStack[T] {
  { items: [] }
}

///|
/// Removes all registered regions (typically once per frame before rebuilding
/// the hit map in paint order).
pub fn[T] HitStack::clear(self : HitStack[T]) -> Unit {
  self.items.clear()
}

///|
/// Number of registered regions currently stored.
pub fn[T] HitStack::count(self : HitStack[T]) -> Int {
  self.items.length()
}

///|
/// Registers an integer `Rect` hit region with value `value`. Regions added
/// later sit on top (are tested first). Empty rectangles (`w <= 0` or `h <= 0`)
/// are ignored.
pub fn[T] HitStack::add(self : HitStack[T], rect : Rect, value : T) -> Unit {
  if !rect.is_empty() {
    self.items.push((rect.to_float(), value))
  }
}

///|
/// Registers a fractional `RectF` hit region with value `value` (for
/// sub-pixel layout boxes). Empty rectangles are ignored.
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
/// Returns the value of the topmost (most recently added) region containing
/// `(x, y)` under half-open containment `[x, x+w) x [y, y+h)`, or `None` when
/// no region contains the point.
pub fn[T] HitStack::hit_at(self : HitStack[T], x : Double, y : Double) -> T? {
  for i = self.items.length() - 1; i >= 0; i = i - 1 {
    let item = self.items[i]
    if item.0.contains(x, y) {
      return Some(item.1)
    }
  }
  None
}
