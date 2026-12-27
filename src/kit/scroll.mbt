// Pure scroll-offset / scrollbar-thumb geometry (no node tree or TEA coupling;
// usable both for custom-drawn scrollbars and for computing offsets of native
// scroll containers).

///|
/// Immutable mapping between scroll offset, scrollbar thumb length and thumb
/// position along one scroll axis (vertical or horizontal). `track_len`,
/// `content_len`, `view_len`, `max_offset`, `offset` and `thumb_len` are all
/// lengths/offsets in pixels, not window coordinates or fractions.
///
/// Always construct with `ScrollMetrics::new`, which normalises every field:
/// - `track_len`, `content_len` and `view_len` are clamped to `>= 0.0` (`NaN`
///   and negative lengths become `0.0`);
/// - `max_offset = max(0.0, content_len - view_len)` is the maximum scroll
///   offset (content travel distance), so `offset` clamped to `0..max_offset`
///   never overscrolls;
/// - `thumb_len` is `track_len * view_len / content_len` clamped to
///   `min(min_thumb, track_len)..track_len`, or `track_len` itself when content
///   fits inside the viewport (`max_offset == 0`) or `track_len == 0`.
///
/// There is no window or node handle inside `ScrollMetrics`, so one value is a
/// pure snapshot: build a fresh value per frame/offset from your model and use
/// `thumb_rect` for drawing/hit-testing and `offset_for_pointer` while dragging.
/// Although `pub(all)` fields can be read directly, prefer `ScrollMetrics::new`
/// over struct literals so the derived fields (`max_offset`, `thumb_len`) stay
/// consistent with the inputs.
///
/// Example:
/// ```mbt nocheck
/// let m = ScrollMetrics::new(400.0, 2000.0, 400.0, 800.0)
/// let thumb = m.thumb_rect(RectF::new(0.0, 100.0, 12.0, 400.0))
/// let start_frac = m.fraction()
/// let can = m.can_scroll()
/// let over = m.clamp_offset(5000.0)
/// let fits = ScrollMetrics::new(300.0, 200.0, 250.0, 50.0)
/// let _ = (thumb, start_frac, can)
/// let _ = (over, fits.thumb_len, fits.can_scroll())
/// ```
pub(all) struct ScrollMetrics {
  /// Length of the scrollbar track along the scroll direction in pixels
  /// (clamped `>= 0.0`; pass the height of a vertical track or width of a
  /// horizontal track — `thumb_len`/`thumb_offset` are computed from this
  /// value, while `thumb_rect` takes cross-axis thickness from `RectF`).
  track_len : Double
  /// Total scrollable content length along the scroll axis in pixels
  /// (clamped `>= 0.0`), e.g. full document/list height before viewport clipping.
  content_len : Double
  /// Visible viewport length along the scroll axis in pixels (clamped `>= 0.0`),
  /// i.e. how much of `content_len` is simultaneously visible.
  view_len : Double
  /// Maximum scroll offset `max(0.0, content_len - view_len)` in pixels:
  /// `0.0` when the content fits inside the viewport.
  max_offset : Double
  /// Current scroll offset in pixels, clamped to `0.0..max_offset` on
  /// construction (`NaN` becomes `0.0`), so overscroll and negative offsets
  /// are never stored.
  offset : Double
  /// Computed thumb length along the track in pixels in `0.0..track_len`
  /// (`track_len` when content fits or track is non-positive; at least
  /// `min(min_thumb, track_len)` when scrolling is possible).
  thumb_len : Double
}

///|
fn sm_clamp(v : Double, lo : Double, hi : Double) -> Double {
  let v0 = if v != v { lo } else { v }
  if v0 < lo {
    lo
  } else if v0 > hi {
    hi
  } else {
    v0
  }
}

///|
/// Builds normalised `ScrollMetrics` from track length, content length,
/// viewport length and current scroll offset (all in pixels along the same
/// axis). Pure value constructor — never touches nodes, rasters or C.
///
/// - `track_len`: length of the scrollbar track along the scroll direction
///   (track height for vertical, track width for horizontal), in pixels. Must
///   match the length of the `RectF` later passed to `thumb_rect` along that
///   axis so `thumb_len` and `thumb_offset()` line up with the drawn track.
/// - `content_len`: total scrollable content extent in pixels (e.g. full list
///   height), NOT remaining hidden height.
/// - `view_len`: visible viewport extent along the same axis in pixels (for a
///   vertical scrollbar usually the viewport height minus non-scrolling header).
/// - `offset`: desired current scroll offset in pixels from top/left (`0` =
///   start). Overscroll past `max_offset` and negative offsets are clamped into
///   `0.0..max_offset` (overscroll bounce/inset effects must be drawn by you,
///   since they are not represented here); `NaN` offset becomes `0.0`.
/// - `min_thumb`: optional minimum thumb length in pixels (default `24.0`).
///   Clamped to `0.0..track_len` (and `NaN` becomes `0.0`) so an oversized
///   minimum thumb can never exceed the track. Ignored (thumb is full track)
///   when content fits inside viewport.
///
/// Length parameters `track_len`, `content_len`, `view_len` that are `<= 0.0`
/// or `NaN` normalise to `0.0`. All internal divisions (`vl / cl`, `offset /
/// max_offset`) are guarded by positivity checks, so `ScrollMetrics` never
/// divides by zero and never stores `NaN` from those computations.
pub fn ScrollMetrics::new(
  track_len : Double,
  content_len : Double,
  view_len : Double,
  offset : Double,
  min_thumb? : Double
) -> ScrollMetrics {
  let tl = if track_len > 0.0 { track_len } else { 0.0 }
  let cl = if content_len > 0.0 { content_len } else { 0.0 }
  let vl = if view_len > 0.0 { view_len } else { 0.0 }
  let max_off = if cl > vl { cl - vl } else { 0.0 }
  let off = sm_clamp(offset, 0.0, max_off)
  let min_t = sm_clamp(min_thumb.unwrap_or(24.0), 0.0, tl)
  let th = if tl <= 0.0 {
    0.0
  } else if max_off <= 0.0 || cl <= 0.0 {
    tl
  } else {
    sm_clamp(tl * vl / cl, min_t, tl)
  }
  {
    track_len: tl,
    content_len: cl,
    view_len: vl,
    max_offset: max_off,
    offset: off,
    thumb_len: th,
  }
}

///|
/// Returns `true` iff `max_offset > 0.0 && track_len > 0.0` — i.e. the content
/// overflows the viewport (`content_len > view_len` after clamping) AND the
/// track has positive pixel length. Apps typically hide or skip hit-testing
/// the scrollbar thumb when `can_scroll()` is `false` (and draw full-track
/// tracks or nothing at all). Note `fraction()` can still be non-zero when
/// `track_len == 0` and `max_offset > 0` because `offset` itself is non-zero.
pub fn ScrollMetrics::can_scroll(self : ScrollMetrics) -> Bool {
  self.max_offset > 0.0 && self.track_len > 0.0
}

///|
/// Returns normalized scroll progress `offset / max_offset` in `0.0..1.0`,
/// or `0.0` when `max_offset <= 0.0` (content fits — avoids division by zero).
/// `0.0` is top/left start and `1.0` is bottom/right end. Also used internally
/// by `thumb_offset()` as the fraction of `scroll_range()` the thumb travels.
pub fn ScrollMetrics::fraction(self : ScrollMetrics) -> Double {
  if self.max_offset <= 0.0 {
    0.0
  } else {
    sm_clamp(self.offset / self.max_offset, 0.0, 1.0)
  }
}

///|
/// Maximum distance the thumb's leading edge can travel along the track:
/// `max(0.0, track_len - thumb_len)` in pixels. This is thumb TRAVEL distance
/// (not content scroll distance — for content scroll distance use
/// `max_offset`, where `max_offset` maps linearly onto `scroll_range()` via
/// `fraction()`). Returns `0.0` when the thumb fills the whole track
/// (`thumb_len >= track_len`) so callers never divide by a negative range.
pub fn ScrollMetrics::scroll_range(self : ScrollMetrics) -> Double {
  let r = self.track_len - self.thumb_len
  if r > 0.0 { r } else { 0.0 }
}

///|
/// Offset of the thumb's leading edge from the start of the track in pixels:
/// `fraction() * scroll_range()` (in `0.0..scroll_range()`). This is a
/// distance relative to the track start, NOT an absolute window coordinate —
/// add the track's origin (`track.y` for vertical or `track.x` for horizontal)
/// when computing the thumb rectangle (which `thumb_rect` does for you).
pub fn ScrollMetrics::thumb_offset(self : ScrollMetrics) -> Double {
  self.fraction() * self.scroll_range()
}

///|
/// Clamps an arbitrary candidate scroll offset to `0.0..max_offset` pixels
/// (`NaN` is treated as `0.0`, negative values clamp to `0.0`, values above
/// `max_offset` clamp to `max_offset`). Pure function that does not update
/// `self.offset` (`ScrollMetrics` is an immutable snapshot) — construct a new
/// `ScrollMetrics::new(..., offset=self.clamp_offset(next), ...)` to advance.
pub fn ScrollMetrics::clamp_offset(self : ScrollMetrics, offset : Double) -> Double {
  sm_clamp(offset, 0.0, self.max_offset)
}

///|
/// Computes the thumb rectangle in fractional `RectF` coordinates in the same
/// coordinate space as `track`. `track` is the track rectangle (its top-left
/// `(track.x, track.y)` is the track start origin). `vertical` defaults to
/// `true`:
/// - `vertical = true`: thumb moves along `track.y`, returning
///   `{ x: track.x, y: track.y + thumb_offset(), w: track.w, h: thumb_len }`.
/// - `vertical = false` (horizontal track): thumb moves along `track.x`,
///   returning `{ x: track.x + thumb_offset(), y: track.y, w: thumb_len, h: track.h }`.
///
/// Note `thumb_len` and `thumb_offset()` come from `self` (computed with the
/// `track_len` passed to `ScrollMetrics::new`), while cross-axis thickness
/// (`track.w` for vertical, `track.h` for horizontal) comes from `track`.
/// Pass a `track` whose length along the scroll axis matches `self.track_len`
/// so the thumb's maximum position lands flush with the track's end.
pub fn ScrollMetrics::thumb_rect(
  self : ScrollMetrics,
  track : RectF,
  vertical? : Bool
) -> RectF {
  if vertical.unwrap_or(true) {
    {
      x: track.x,
      y: track.y + self.thumb_offset(),
      w: track.w,
      h: self.thumb_len,
    }
  } else {
    {
      x: track.x + self.thumb_offset(),
      y: track.y,
      w: self.thumb_len,
      h: track.h,
    }
  }
}

///|
/// Maps a pointer coordinate along the scroll axis to a new scroll offset in
/// pixels, clamped to `0.0..max_offset` (or returning current `self.offset`
/// unchanged when `scroll_range() <= 0.0`, avoiding division by zero and never
/// jumping scroll when the thumb cannot move).
///
/// Parameters (all pixel coordinates along the SAME axis — vertical uses Y
/// coordinates, horizontal uses X coordinates — and in the same window/raster
/// origin space):
/// - `pointer_pos`: current pointer position along the axis (e.g. pointer Y
///   during a drag, or click position for a track click).
/// - `track_start`: track's leading edge coordinate along that axis (`track.y`
///   for vertical, `track.x` for horizontal — the same coordinate origin as
///   `pointer_pos`).
/// - `grab_offset`: optional distance in pixels from the thumb's leading edge
///   to the initial press point, recorded at grab time as
///   `press_pos - thumb.leading_edge` (default `0.0`). Preserving this
///   invariants means the point under the finger stays fixed relative to the
///   thumb instead of jumping so the thumb's leading edge teleports to the cursor.
///
/// Formula (when `scroll_range() > 0`): `frac = clamp((pointer_pos - track_start -
/// grab_offset) / scroll_range(), 0.0, 1.0)`, returns `frac * max_offset`.
/// For track page-click jumps that center the thumb on the click, pass
/// `grab_offset = thumb_len * 0.5`; omitting `grab_offset` puts the thumb's
/// leading edge at the pointer (useful for classic above/below-thumb page
/// stepping logic where you first check which side of the thumb was clicked).
///
/// Example:
/// ```mbt nocheck
/// let track_y = 100.0
/// let track_h = 300.0
/// let m = ScrollMetrics::new(track_h, 1500.0, 300.0, 0.0)
/// let grabbed_inside_thumb = m.offset_for_pointer(165.0, track_y, grab_offset=5.0)
/// let clicked_track_center = m.offset_for_pointer(220.0, track_y, grab_offset=m.thumb_len * 0.5)
/// let clamped_above = m.offset_for_pointer(0.0, track_y)
/// let _ = (grabbed_inside_thumb, clicked_track_center, clamped_above)
/// ```
pub fn ScrollMetrics::offset_for_pointer(
  self : ScrollMetrics,
  pointer_pos : Double,
  track_start : Double,
  grab_offset? : Double
) -> Double {
  let sr = self.scroll_range()
  if sr <= 0.0 {
    return self.clamp_offset(self.offset)
  }
  let start = pointer_pos - track_start - grab_offset.unwrap_or(0.0)
  let frac = sm_clamp(start / sr, 0.0, 1.0)
  frac * self.max_offset
}
