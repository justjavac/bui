// Pure scroll-offset / scrollbar-thumb geometry (no node tree or TEA coupling;
// usable both for custom-drawn scrollbars and for computing offsets of native
// scroll containers).

///|
/// Immutable mapping between scroll offset, thumb size and thumb position on
/// one scroll axis (`track_len`, `content_len`, `view_len` all in pixels).
///
/// Construct with `ScrollMetrics::new`; values are normalised on construction:
/// `max_offset` is `max(0, content_len - view_len)`, `offset` is clamped to
/// `0..max_offset`, and `thumb_len` is in `0..track_len` (`track_len` when the
/// content fits inside the viewport).
pub(all) struct ScrollMetrics {
  /// Length of the scrollbar track along the scroll direction (pixels).
  track_len : Double
  /// Total scrollable content length along the scroll direction (pixels).
  content_len : Double
  /// Visible viewport length along the scroll direction (pixels).
  view_len : Double
  /// Maximum scroll offset (`max(0, content_len - view_len)`, pixels).
  max_offset : Double
  /// Clamped current scroll offset in `0..max_offset` (pixels).
  offset : Double
  /// Computed thumb length along the track in `0..track_len` (pixels).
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
/// viewport length and current offset (all in pixels). `min_thumb` (default
/// `24.0` pixels) sets the minimum thumb size, clamped to `0..track_len` so a
/// tiny minimum can never push the thumb outside the track.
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
/// `true` when the content overflows the viewport and the track has positive
/// length (i.e. scrolling is possible). Apps typically hide the thumb when
/// `can_scroll()` is `false`.
pub fn ScrollMetrics::can_scroll(self : ScrollMetrics) -> Bool {
  self.max_offset > 0.0 && self.track_len > 0.0
}

///|
/// Scroll position as a fraction in `0.0..1.0` (`0.0` when `max_offset == 0`).
pub fn ScrollMetrics::fraction(self : ScrollMetrics) -> Double {
  if self.max_offset <= 0.0 {
    0.0
  } else {
    sm_clamp(self.offset / self.max_offset, 0.0, 1.0)
  }
}

///|
/// Maximum distance the thumb's leading edge can travel along the track
/// (`max(0, track_len - thumb_len)`).
pub fn ScrollMetrics::scroll_range(self : ScrollMetrics) -> Double {
  let r = self.track_len - self.thumb_len
  if r > 0.0 { r } else { 0.0 }
}

///|
/// Leading edge of the thumb relative to the start of the track (pixels).
pub fn ScrollMetrics::thumb_offset(self : ScrollMetrics) -> Double {
  self.fraction() * self.scroll_range()
}

///|
/// Clamps an arbitrary scroll offset to `0..max_offset` (`NaN` treated as `0`).
pub fn ScrollMetrics::clamp_offset(self : ScrollMetrics, offset : Double) -> Double {
  sm_clamp(offset, 0.0, self.max_offset)
}

///|
/// Thumb rectangle in fractional `RectF` coordinates. `track` is the track
/// rectangle (its origin is the track start); `vertical` defaults to `true`
/// (thumb moves along `track.y`, height = `thumb_len`; pass `false` for a
/// horizontal track where the thumb moves along `track.x`).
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
/// Maps a pointer coordinate (window/raster pixels) along the scroll axis to a
/// new scroll offset (clamped to `0..max_offset`).
///
/// `track_start` is the track's leading coordinate along the axis (`track.y`
/// for a vertical scrollbar, `track.x` for horizontal). When dragging a thumb
/// that was grabbed inside its interior, pass `grab_offset` = distance from
/// the thumb's leading edge to the initial press point so the thumb does not
/// jump on grab. Track page-click above/below the thumb can pass the click
/// position without `grab_offset` (or offset by half a thumb to center it).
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
