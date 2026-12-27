// Specialised widget data and immediate widget drawing (C: BK_ramp_*,
// BK_curve_*, BK_histogram_set, BK_gridview_set_colors, BK_link_fields,
// BK_draw_widget + BKWidgetDraw).

///|
/// Returns the number of stops of a `"ramp"` colour ramp node.
///
/// Operates only on nodes whose kind is `"ramp"` (`Node::new(NodeKind::Ramp)`).
/// Returns `0` for any other node kind (`ramp.kind() != "ramp"`, checked in
/// MoonBit before FFI) and for a dead/NULL node handle. A freshly created
/// `"ramp"` node starts with 2 stops (`0` black opaque, `1` white opaque);
/// after `ramp_set` it equals `min(stops.length(), 32)` because C caps ramp
/// capacity at `RAMP_MAX` = 32 stops. Return `Int` count, never negative.
///
/// C: `int BK_ramp_count(BKNode * ramp)`
pub fn ramp_count(ramp : Node) -> Int {
  if ramp.kind() != "ramp" {
    return 0
  }
  @bui.ramp_count(ramp.inner)
}

///|
/// Returns stop `i` of a `"ramp"` node as `Some((position, colour))`, or
/// `None` when `i` is out of range or the node is not a ramp.
///
/// Bounds-checked in MoonBit: returns `None` for `i < 0` or
/// `i >= ramp_count(ramp)` (which also returns `0` for non-`"ramp"` or dead
/// nodes, so non-ramp nodes always give `None`). `position` is the stop
/// position `Double` (converted from C `float`, in `0.0..1.0` for stops set
/// via `ramp_set` or dragged by pointer). `colour` is straight-alpha `Rgba`
/// from the C `float[4]` RGBA buffer (`0.0..1.0` channels in normal use; C
/// stores the float channels given to `ramp_set` / `ramp_set_active_color`
/// without clamping them).
///
/// Order caveat: stops are returned in STORED insertion order, not sorted by
/// position (`BK_ramp_get` reads `d->pos[i]`/`d->col[i]` directly). Moving a
/// stop's position does not reorder indices; `ramp_evaluate` and painting sort
/// internally by position instead.
///
/// C: `void BK_ramp_get(BKNode * ramp, int i, float * r_pos, float r_rgba[4])`
pub fn ramp_get(ramp : Node, i : Int) -> (Double, Rgba)? {
  if i < 0 || i >= ramp_count(ramp) {
    return None
  }
  let pos : FixedArray[Float] = [0.0]
  let rgba : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  @bui.ramp_get(ramp.inner, i, pos, rgba)
  Some((pos[0].to_double(), rgba_from_floats(rgba)))
}

///|
/// Replaces all stops of a `"ramp"` colour ramp with `stops`.
///
/// `stops` is an `Array[(Double, Rgba)]` of `(position, colour)` pairs:
/// - `position` is the stop position along the band, normally `0.0..1.0`.
///   C clamps each position to `0.0..1.0` (`BK_CLAMP`) and stores it as a
///   32-bit `float` (so `ramp_get` round-trips have `Float` precision, compare
///   with tolerance for values like `0.1`).
/// - `colour` is straight-alpha `Rgba` (`r`, `g`, `b`, `a` normally `0..1`).
///   Channels are copied into C `float[4]` as given (not premultiplied).
///
/// C `BK_ramp_set` behavior:
/// - Stores at most `RAMP_MAX` = 32 stops: `d->n = min(stops.length(), 32)`.
///   Stops past index 31 are silently dropped (C receives `stops.length()`
///   and applies its own `BK_MIN(count, RAMP_MAX)` cap).
/// - Does NOT sort `stops` in storage — `ramp_get`/`ramp_count` see input
///   order; drawing and `ramp_evaluate` sort a temporary index order by
///   position internally.
/// - Resets the active stop index to `0` unconditionally (`d->active = 0`).
/// - Passing `[]` sets stop count to `0` (an empty ramp: `ramp_evaluate`
///   then returns opaque black `(0, 0, 0, 1)` until stops are added again).
/// - Copies data out of temporary buffers during the call (no C pointers
///   retained), calls `bk_invalidate` so the node repaints, and does NOT emit
///   `BK_EV_CHANGE`. Only acts on `"ramp"` nodes (`ramp.kind() != "ramp"` is
///   a safe `Unit` no-op).
///
/// Related `"ramp"` properties via `ramp.set_num` (returns `Bool`, `true`
/// when key handled; `"active"`/`"active_pos"`/`"interpolation"` only call
/// `bk_invalidate` and emit no `Change` event):
/// - `"active"`: sets active stop index (`ramp_active`) clamped to
///   `0 .. max(0, count - 1)` — use this to change the active stop.
/// - `"active_pos"`: sets active stop position clamped to `0..1` (returns
///   `false` from `set_num` when stop count is `0`).
/// - `"interpolation"`: `0` linear, `1` ease, `2` bspline, `3` constant
///   (clamped `0..3`). In C evaluation both `1` and `2` use smoothstep
///   `f*f*(3 - 2*f)` between stops, `0` uses linear `f`, and `3` holds the
///   left stop's colour.
/// - `"add"` (value = position): when below 32 stops, adds a stop with
///   colour sampled from the ramp and emits `EventKind::Change`; at 32 stops
///   changes nothing and emits nothing (`set_num` still returns `true`).
/// - `"remove"`: when more than 1 stop exists, removes active stop, moves
///   `active` to the lowest-position stop and emits `EventKind::Change`;
///   at `count <= 1` changes nothing (`set_num` still returns `true`).
///
/// Example:
/// ```mbt nocheck
/// let ramp = Node::new(NodeKind::Ramp).unwrap()
/// let red = Rgba::rgb(1.0, 0.0, 0.0)
/// let blue = Rgba::rgb(0.0, 0.0, 1.0)
/// ramp_set(ramp, [(0.0, red), (0.5, Rgba::rgb(0.0, 1.0, 0.0)), (1.0, blue)])
/// ignore(ramp_count(ramp) == 3 && ramp_active(ramp) == 0)
/// let _ = ramp.set_num("active", 1.0) // select middle stop (silent, invalidates)
/// ramp_set_active_color(ramp, Rgba::new(0.2, 0.4, 0.8, 0.5))
/// match ramp_get(ramp, 1) {
///   Some((p, c)) => ignore(p == 0.5 && c.a > 0.49 && c.a < 0.51)
///   None => ignore(false)
/// }
/// let mid = ramp_evaluate(ramp, 0.25)
/// ignore(mid.r >= 0.0 && mid.r <= 1.0)
/// ignore(ramp_get(ramp, 3) is None)
/// let _ = ramp.free()
/// ```
///
/// C: `void BK_ramp_set(BKNode * ramp, const float * pos, const float (*rgba)[4], int n)`
pub fn ramp_set(ramp : Node, stops : Array[(Double, Rgba)]) -> Unit {
  if ramp.kind() != "ramp" {
    return
  }
  let n = stops.length()
  let pos : FixedArray[Float] = FixedArray::make(if n == 0 { 1 } else { n }, 0.0)
  let rgba : FixedArray[Float] = FixedArray::make(if n == 0 { 4 } else { n * 4 }, 0.0)
  for i = 0; i < n; i = i + 1 {
    let (p, c) = stops[i]
    pos[i] = Float::from_double(p)
    rgba[i * 4] = Float::from_double(c.r)
    rgba[i * 4 + 1] = Float::from_double(c.g)
    rgba[i * 4 + 2] = Float::from_double(c.b)
    rgba[i * 4 + 3] = Float::from_double(c.a)
  }
  @bui.ramp_set(ramp.inner, pos, rgba, n)
}

///|
/// Returns the index of the active stop of a `"ramp"` node (`Int`).
///
/// The active index indexes the STORED stop order directly: `ramp_get(ramp,
/// ramp_active(ramp))` is the active stop when `ramp_count(ramp) > 0`, and
/// `ramp_set_active_color` recolours that same stop. Default is `0` on a new
/// `"ramp"` and reset to `0` by `ramp_set`.
///
/// Returns `0` (not `-1`) when `ramp` is not a `"ramp"` node or is dead/NULL.
/// On an empty ramp (`ramp_count == 0`, e.g. after `ramp_set(ramp, [])`) it
/// also returns `0`, which is NOT a valid stop index then — check
/// `ramp_count(ramp) > 0` before using it. Change the active index with
/// `ramp.set_num("active", i)` (clamped to `0 .. max(0, count - 1)`) or user
/// click on the band (which selects the nearest stop in stored order and
/// emits `EventKind::Change` with `ev.a` = active index, `ev.b` = `0.0`).
///
/// C: `int BK_ramp_active(BKNode * ramp)`
pub fn ramp_active(ramp : Node) -> Int {
  if ramp.kind() != "ramp" {
    return 0
  }
  @bui.ramp_active(ramp.inner)
}

///|
/// Evaluates the colour of a `"ramp"` at parameter `t` and returns `Rgba`.
///
/// `t` is the band coordinate, normally in `0.0..1.0` (converted to C `float`).
/// Outside the lowest/highest stop positions C holds the end stops' colours:
/// `t` at or below the minimum stop position returns the lowest-position
/// stop's colour, and `t` at or above the maximum position returns the
/// highest-position stop's colour (so values like `-1` or `2` clamp to the
/// end stops). Stops are sorted by position on the fly (stable order for
/// equal positions; stored array order is unchanged and `ramp_active` is
/// ignored during evaluation).
///
/// Between two adjacent sorted stops `a` and `b` with local fraction `f`:
/// - interpolation `0` (default linear): `col = col[a] + (col[b] - col[a]) * f`
///   for each of the four straight RGBA channels,
/// - interpolation `1` or `2`: `f` remapped through smoothstep `f*f*(3 - 2*f)`
///   before linear channel blend,
/// - interpolation `3` (constant): returns `col[a]` without blending.
///
/// Colour channels are `Double` widened from C `float` (straight alpha, not
/// premultiplied). Special returns:
/// - non-`"ramp"` node (including dead node): `Rgba(0, 0, 0, 0)` (transparent
///   black — `@kit` returns a zeroed buffer before calling C),
/// - live `"ramp"` with `0` stops: C returns `Rgba(0, 0, 0, 1)` (opaque black).
///
/// Pure read: does not mutate stops or active index, does not invalidate or
/// emit events.
///
/// C: `void BK_ramp_evaluate(BKNode * ramp, float t, float r_rgba[4])`
pub fn ramp_evaluate(ramp : Node, t : Double) -> Rgba {
  let rgba : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  if ramp.kind() != "ramp" {
    return rgba_from_floats(rgba)
  }
  @bui.ramp_evaluate(ramp.inner, Float::from_double(t), rgba)
  rgba_from_floats(rgba)
}

///|
/// Sets the straight-alpha RGBA colour of a `"ramp"`'s active stop.
///
/// `color` (`Rgba::new(r, g, b, a)` or `Rgba::rgb(r, g, b)`) has channels in
/// `0.0..1.0`, straight (unpremultiplied) alpha; it is converted to four C
/// `float` values (`color.to_floats()`) and copied into `d->col[active]`
/// without clamping in C, leaving stop position and active index unchanged.
///
/// Only acts on `"ramp"` nodes (`ramp.kind() != "ramp"` is a `Unit` no-op).
/// On a `"ramp"` with 0 stops C's helper returns early without writing
/// anything (safe no-op). On success invalidates the node for redraw but
/// emits NO `BK_EV_CHANGE` event and does not touch other stops. Read back
/// with `ramp_get(ramp, ramp_active(ramp))` or sample with `ramp_evaluate`.
///
/// C: `void BK_ramp_set_active_color(BKNode * ramp, const float rgba[4])`
pub fn ramp_set_active_color(ramp : Node, color : Rgba) -> Unit {
  if ramp.kind() != "ramp" {
    return
  }
  @bui.ramp_set_active_color(ramp.inner, color.to_floats())
}

///|
/// Returns the number of control points stored in a `"curve"` channel.
///
/// Only acts on `"curve"` nodes (`NodeKind::Curve`): returns `0` for any other
/// node kind (`curve.kind() != "curve"`) or dead/NULL handle. `channel` is an
/// `Int` slot index `0..3` — C clamps it with `BK_CLAMP(channel, 0, 3)`, so
/// negative values read slot `0` and values above `3` read slot `3` (never an
/// error). Slots `1..3` exist and are readable/settable even when the widget
/// only draws one curve (`"channels"` numeric property defaults to `1`).
///
/// C `CurveData` holds 4 independent point arrays; in a 4-channel setup the
/// kit draws slot `0` in combined/white grey and slots `1`, `2`, `3` in red,
/// green, blue respectively (with `nchannels == 1` it draws slot `0` alone).
/// Use `curve.set_num("channels", n)` (`1..4`) to choose how many curves are
/// drawn and `curve.set_num("channel", ch)` (`0 .. nchannels - 1`) to choose
/// the active interactive channel — neither limits what `curve_count` can
/// query. Default point count is `2` per slot (`(0, 0)` and `(1, 1)` on a fresh
/// node). Return is `Int` in `0..64` (`CURVE_MAX_PTS` = 64).
///
/// C: `int BK_curve_count(BKNode * curve, int channel)`
pub fn curve_count(curve : Node, channel : Int) -> Int {
  if curve.kind() != "curve" {
    return 0
  }
  @bui.curve_count(curve.inner, channel)
}

///|
/// Returns point `i` of a curve `channel` as `Some((x, y))`, or `None` when
/// out of range (or `curve` is not a `"curve"` node).
///
/// Bounds-checked in MoonBit against `curve_count(curve, channel)`: returns
/// `None` for `i < 0`, `i >= curve_count(curve, channel)`, non-`"curve"` nodes
/// or dead handles. `channel` follows `curve_count` rules (C clamps it to
/// `0..3`). `x` and `y` are `Double` widened from the stored C `float`s, in
/// stored order — NOT sorted by `x` (dragging or `curve_set` with unsorted
/// `x` coordinates stores points in the order given). Point coordinates are
/// curve-space values (UI editing keeps `0.0..1.0` with `y` up, bottom = 0,
/// top = 1, but `curve_set` itself does not clamp `x` or `y`).
///
/// C: `void BK_curve_get(BKNode * curve, int channel, int i, float r_xy[2])`
pub fn curve_get(curve : Node, channel : Int, i : Int) -> (Double, Double)? {
  if i < 0 || i >= curve_count(curve, channel) {
    return None
  }
  let xy : FixedArray[Float] = [0.0, 0.0]
  @bui.curve_get(curve.inner, channel, i, xy)
  Some((xy[0].to_double(), xy[1].to_double()))
}

///|
/// Replaces the control points of one `channel` of a `"curve"` node.
///
/// `points` is an `Array[(Double, Double)]` of `(x, y)` pairs; `@kit` packs it
/// into a temporary `FixedArray[Float]` of `max(2, 2 * points.length())` floats
/// laid out `x0, y0, x1, y1, ...` and passes `points.length()` to C (you do not
/// allocate C buffers yourself; C copies values before returning).
///
/// C `BK_curve_set` behavior:
/// - `channel` is clamped to `0..3` in C (`BK_CLAMP`), independent of the
///   node's active `"channel"` property — setting channel `1` does not switch
///   which channel the user is editing and does not affect other channels.
/// - Stores at most `CURVE_MAX_PTS` = 64 points (`min(points.length(), 64)`);
///   points past index 63 are silently dropped.
/// - Copies `x` and `y` as `Float` values WITHOUT clamping to `0..1` (only
///   interactive pointer add/drag clamps to `0..1` and snaps to `1/8` grid
///   with Ctrl). For standard curve mapping keep `x` and `y` in `0.0..1.0`.
/// - Preserves input array order in storage (does not sort by `x`);
///   `curve_get`/`curve_count` see the stored order while `curve_evaluate`
///   sorts a temporary copy by `x` when sampling.
/// - Resets the selected-point index (`"selected"` via `get_num`) to `-1`,
///   calls `bk_invalidate` so the curve repaints, and emits NO `EventKind::Change`
///   event. User edits (click curve or Ctrl+click empty area to add, drag point,
///   Delete/`x` to remove while more than 2 points exist) emit `EventKind::Change`
///   with `ev.a` = active channel index, `ev.b` = `0.0` via `Host`.
///
/// `points = []` empties just that channel (`curve_count` becomes `0`;
/// `curve_evaluate` on an empty channel returns `x` unchanged). Non-`"curve"`
/// nodes are ignored with a `Unit` return. Related keys on `curve.set_num`:
/// `"channels"` (`1..4`, how many curves are drawn), `"channel"` (active edit
/// channel, clamped `0 .. nchannels - 1`, resets selection), and
/// `"remove_selected"` (removes currently selected point only if `npts > 2`).
///
/// Example:
/// ```mbt nocheck
/// let curve = Node::new(NodeKind::Curve).unwrap()
/// curve_set(curve, 0, [(0.0, 0.0), (0.5, 0.8), (1.0, 1.0)])
/// ignore(curve_count(curve, 0) == 3)
/// match curve_get(curve, 0, 1) {
///   Some((x, y)) => ignore(x == 0.5 && y > 0.79 && y < 0.81)
///   None => ignore(false)
/// }
/// ignore(curve_evaluate(curve, 0, 0.0) < 0.01)
/// ignore(curve_evaluate(curve, 0, 1.0) > 0.99)
/// curve_set(curve, 1, [(0.0, 0.25), (1.0, 0.75)])
/// ignore(curve_count(curve, 1) == 2 && curve_count(curve, 0) == 3)
/// curve_set(curve, 1, []) // clear channel 1 only
/// ignore(curve_count(curve, 1) == 0 && curve_count(curve, 0) == 3)
/// // Empty channel evaluates to identity `y = x`:
/// ignore(curve_evaluate(curve, 1, 0.5) == 0.5)
/// ignore(curve_get(curve, 0, 99) is None)
/// let _ = curve.free()
/// ```
///
/// C: `void BK_curve_set(BKNode * curve, int channel, const float (*xy)[2], int n)`
pub fn curve_set(curve : Node, channel : Int, points : Array[(Double, Double)]) -> Unit {
  if curve.kind() != "curve" {
    return
  }
  let n = points.length()
  let xy : FixedArray[Float] = FixedArray::make(if n == 0 { 2 } else { n * 2 }, 0.0)
  for i = 0; i < n; i = i + 1 {
    let (x, y) = points[i]
    xy[i * 2] = Float::from_double(x)
    xy[i * 2 + 1] = Float::from_double(y)
  }
  @bui.curve_set(curve.inner, channel, xy, n)
}

///|
/// Evaluates a `"curve"` channel at `x` and returns the curve's `y` value.
///
/// `channel` is clamped to `0..3` by C (`BK_CLAMP`), `x` is converted to C
/// `float`, and the returned `Double` is widened from C's `float` result.
/// Sampling (C `curve_eval`):
/// - Points are sorted by `x` into a temporary array first (stored order
///   and `curve_get` results are untouched).
/// - `0` points in channel: returns `x` itself (identity `y = x` on a live
///   curve — note this differs from the `0.0` returned on non-curve nodes!).
/// - `1` point: returns that point's `y` for every `x` (constant curve).
/// - `>= 2` points: for `x` at or below the smallest point `x` returns the
///   first point's `y`, and for `x` at or above the largest point `x` returns
///   the last point's `y` (end values held flat outside point range, whether
///   or not that range is `0..1`). Between points evaluates a Fritsch–Carlson
///   monotone cubic Hermite spline with auto-clamped tangents (smooth and
///   monotone-preserving — never overshoots flat sections).
///
/// Returns `0.0` immediately for non-`"curve"` or dead node handles
/// (`curve.kind() != "curve"`). Pure read: does not mutate points, invalidate
/// or emit events. Note the widget draws `y` bottom-up (`0` at bottom of box,
/// `1` at top).
///
/// C: `float BK_curve_evaluate(BKNode * curve, int channel, float x)`
pub fn curve_evaluate(curve : Node, channel : Int, x : Double) -> Double {
  if curve.kind() != "curve" {
    return 0.0
  }
  @bui.curve_evaluate(curve.inner, channel, Float::from_double(x)).to_double()
}

///|
/// Replaces the bins of a `"histogram"` widget node.
///
/// Operates only on `"histogram"` nodes (`NodeKind::Histogram`): any other
/// kind (or dead node) is an immediate `Unit` no-op (`C` returns `void`, no
/// status code). `bins` is passed directly as a `FixedArray[Float]` (unlike
/// `ramp_set`/`curve_set` which take `Array` tuples) and C copies its contents
/// into freshly allocated memory during the call — `bins` can be temporary.
///
/// Parameter rules and units:
/// - `channels` (`Int`) is clamped by `@kit` to `1..3` (`< 1` -> `1`, `> 3` ->
///   `3`). It is stored on the histogram to choose channel count on draw.
/// - `bins` is channel-interleaved per bin, NOT planar: for bin `i` (`Int`
///   index) and channel `c` (`0 .. ch - 1`) the value is at
///   `bins[i * ch + c]`. C is given `count = bins.length() / ch` (integer
///   floor division), so any trailing `bins.length() % ch` floats at the end
///   are ignored — pass an exact multiple of `ch` (`num_bins * ch`) floats.
/// - Bin values are normalized heights in `0.0..1.0`. C clamps each value to
///   `0..1` at draw time and places bin `i` horizontally at
///   `i / (count - 1)` across node width (`0` bottom, `1` top of plot box).
/// - Emptying: `bins.length() == 0` (or `< ch`) gives `count == 0` and clears
///   the histogram to 0 bins (safe, `C` copies 0 floats).
///
/// Painting behavior (C `hist_draw`, write-only data — no `histogram_get`):
/// curves are drawn only when `count >= 2` (fewer than 2 bins paints only the
/// rounded backdrop and grid lines). With `channels == 3`, channels 0/1/2 draw
/// in red/green/blue (`g_channel_colors[1..3]`); with `channels == 1` OR `2`
/// every channel draws in the same grey/white colour (`channels == 2` overlaps
/// two grey curves — prefer 1 or 3 channels). Fills use alpha `0.35` and lines
/// alpha `0.9`. Invalidates the node for repaint and emits no event. A fresh
/// `"histogram"` starts with 0 bins.
///
/// Example:
/// ```mbt nocheck
/// let hist = Node::new(NodeKind::Histogram).unwrap()
/// // 4 bins x 3 channels (R, G, B interleaved per bin):
/// let rgb : FixedArray[Float] = [
///   0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 0.6, 0.4, 0.2,
/// ]
/// histogram_set(hist, rgb, 3)
/// let mono : FixedArray[Float] = [0.0, 0.25, 0.5, 1.0]
/// histogram_set(hist, mono, 1) // single grey/white curve
/// let none_bins : FixedArray[Float] = []
/// histogram_set(hist, none_bins, 1) // clears all bins
/// let _ = hist.free()
/// ```
///
/// C: `void BK_histogram_set(BKNode * hist, const float * bins, int n, int channels)`
pub fn histogram_set(hist : Node, bins : FixedArray[Float], channels : Int) -> Unit {
  if hist.kind() != "histogram" {
    return
  }
  let ch = if channels < 1 { 1 } else if channels > 3 { 3 } else { channels }
  let count = bins.length() / ch
  if count <= 0 {
    @bui.histogram_set(hist.inner, bins, 0, ch)
  } else {
    @bui.histogram_set(hist.inner, bins, count, ch)
  }
}

///|
/// Sets per-tile preview colours of a `"gridview"` node.
///
/// Operates only on `"gridview"` nodes (`NodeKind::Gridview`): non-gridview
/// or dead nodes are a `Unit` no-op. `colors[i]` applies to tile/item index
/// `i` (tiles correspond 1:1 with the grid's `"items"` string-list property
/// set via `grid.set_strs("items", labels)`).
///
/// How colours are used (C `gridview_draw`):
/// - Tile `i` paints `colors[i]` as its rounded preview swatch ONLY when
///   `i < colors.length()` AND `colors[i].a > 0.0` (strictly positive alpha
///   after conversion to C `float`). Any `0 < a < 1` alpha is passed straight
///   to the rounded-box fill over the tile's background.
/// - Otherwise (`i >= colors.length()`, or `a <= 0.0` such as `a == 0.0`) the
///   tile draws its icon instead: icon `i` from the grid's `"icons"` string
///   names (`grid.set_strs("icons", icon_names)`), or no icon if the grid has
///   no icon entry at `i`. That is why alpha `0` is the "use the item's icon"
///   sentinel — and why `colors` does NOT need to match the item count: you
///   can color just a prefix of tiles and let the rest show icons.
///
/// `@kit` packs `colors` into `n * 4` `Float` values (`r, g, b, a` straight
/// alpha per entry, `0..1` expected) and C copies all `n` RGBA quads into its
/// own heap buffer during the call (`ncolors = n`, no borrowed pointers).
/// Passing `[]` sets `ncolors = 0`, reverting every tile to icon previews.
/// Item label text and tile selection (`n->value`) are unaffected. Invalidates
/// the node to repaint and emits no `BK_EV_*` event.
///
/// Example:
/// ```mbt nocheck
/// let grid = Node::new(NodeKind::Gridview).unwrap()
/// let _ = grid.set_strs("items", ["Albedo", "Normal", "Roughness"])
/// let _ = grid.set_strs("icons", ["FILE_FOLDER", "FILE_BLANK", "FILE_FOLDER"])
/// gridview_set_colors(grid, [
///   Rgba::rgb(0.85, 0.4, 0.2), // tile 0: orange preview swatch
///   Rgba::new(0.0, 0.0, 0.0, 0.0), // tile 1: alpha 0 -> show its icon
/// ]) // tile 2 has no entry -> also shows its icon
/// gridview_set_colors(grid, []) // clear all overrides back to icons
/// let _ = grid.free()
/// ```
///
/// C: `void BK_gridview_set_colors(BKNode * grid, const float (*colors)[4], int n)`
pub fn gridview_set_colors(grid : Node, colors : Array[Rgba]) -> Unit {
  if grid.kind() != "gridview" {
    return
  }
  let n = colors.length()
  let flat : FixedArray[Float] = FixedArray::make(if n == 0 { 4 } else { n * 4 }, 0.0)
  for i = 0; i < n; i = i + 1 {
    let c = colors[i]
    flat[i * 4] = Float::from_double(c.r)
    flat[i * 4 + 1] = Float::from_double(c.g)
    flat[i * 4 + 2] = Float::from_double(c.b)
    flat[i * 4 + 3] = Float::from_double(c.a)
  }
  @bui.gridview_set_colors(grid.inner, flat, n)
}

///|
/// Looks up a sub-part of an open colour picker popup by `name`.
///
/// Node kind requirement: `picker` must be a live node of C class `"picker"`
/// (`picker.kind() == "picker"`). C checks `picker->cls != &bk_cls_picker` and
/// returns NULL otherwise. `"picker"` is an internal kit class NOT offered by
/// `NodeKind` or `BK_node_new` (`Node::new_raw("picker")` returns `None`): the
/// kit creates it internally (`bk_picker_new`) when a `"swatch"` node opens
/// its colour picker popup. Pass a picker popup node obtained from an open
/// `Context` — iterate `0 .. ctx.popup_count() - 1` via `ctx.popup(i)` (or
/// package-level `popup(ctx, i)`) and select one whose `kind()` is `"picker"`
/// (optionally check `ctx.popup_owner(i)` matches your `swatch` node). Do NOT
/// pass a `"swatch"` node directly — `picker_part(swatch, ...)` returns `None`.
///
/// Recognized `name` values and the returned part's `kind()` (all parts are
/// created eagerly when the picker opens, so every documented name below
/// returns `Some` on a live `"picker"` — including `"alpha"` even when its
/// slider is hidden):
/// - `"area"`: HSV/SV area — `"hsv_circle"` in default wheel mode, or
///   `"hsv_square"` in square mode (chosen from the swatch's `"square"` flag
///   when picker opened).
/// - `"strip"`: companion strip — `"value_strip"` in wheel mode or
///   `"hue_strip"` in square mode.
/// - `"tabs"`: `"enum"` mode tabs (`items` = `["RGB", "HSV", "HSL"]`; current
///   mode index via `get_num("value")` is `0` RGB, `1` HSV (default), `2` HSL).
/// - `"slider0"`, `"slider1"`, `"slider2"`: `"slider"` channel sliders for the
///   3 components in the current tabs mode (labels `R`/`G`/`B`, `H`/`S`/`V` or
///   `H`/`S`/`L`; `get_num("value")` is `0..1`, hue included — not degrees).
///   Only indices `0..2` exist (`"slider3"` returns `None`). C parses the
///   suffix after `"slider"` with `atoi`, so non-numeric suffixes like
///   `"slider"` itself would alias `"slider0"` — always pass exact names.
/// - `"alpha"`: `"slider"` alpha slider (`value` `0..1`). Always present as a
///   node; hidden (C `NF_VISIBLE` flag cleared in `picker_arrange`) unless
///   owning swatch has the `"alpha"` flag set (swatches enable alpha by default).
/// - `"hex"`: `"text"` hex field (`get_str("text")` or `get_str("value")` is
///   the uppercase `"#RRGGBB"` string; alpha is separate, on `"alpha"`).
/// - `"dropper"`: `"button"` eyedropper button (icon `EYEDROPPER`); clicking
///   it starts the screen eyedropper modal for this picker.
///
/// `None` cases and ownership:
/// - Returns `None` for non-`"picker"` or dead/freed `picker` handles (C NULL
///   box pointer guarded in wrapper) and for unrecognized `name` strings.
/// - Returned handle is BORROWED (`node_wrap(inner, false)`): `is_owned()` is
///   `false` and `Node::free()` returns `false` without freeing anything.
///   Parts are child nodes of the picker node, owned and freed by the kit
///   when the picker popup closes or is destroyed. Use them only while the
///   popup is open (`ctx.close_popups()` or popup teardown invalidates them);
///   do not store the handles past popup lifetime. `picker_part` itself is a
///   pure pointer lookup (no invalidation, no events).
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let ctx = Context::new(root)
/// let mut hex_text : String? = None
/// for i = 0; i < ctx.popup_count(); i = i + 1 {
///   match ctx.popup(i) {
///     Some(p) =>
///       if p.kind() == "picker" {
///         match picker_part(p, "hex") {
///           Some(hex_node) =>
///             if hex_node.kind() == "text" {
///               hex_text = hex_node.get_str("value")
///             }
///           None => ()
///         }
///       }
///     None => ()
///   }
/// }
/// // A non-picker node has no picker parts:
/// ignore(picker_part(root, "area") is None)
/// ignore(hex_text is None)
/// let _ = ctx.free()
/// let _ = root.free()
/// ```
///
/// C: `BKNode * BK_picker_part(BKNode * picker, const char * name)`
pub fn picker_part(picker : Node, name : String) -> Node? {
  match @bui.picker_part(picker.inner, name) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// A rectangle with fractional `Double` coordinates `(x, y, w, h)` (for
/// `WidgetDraw.rect` and `WidgetDraw.text_rect`, layout, and hit math).
///
/// `x`, `y` is the top-left corner (kit coordinates have y increasing
/// downward) and `w`, `h` the width and height. When used in `WidgetDraw`,
/// coordinates are in target raster pixels (multiply logical UI units by
/// `scale()` yourself — `BK_draw_widget` rounds edges to integer raster
/// pixels and does not multiply by `BK_scale()`).
///
/// `RectF` is an immutable value struct: every geometry method returns a new
/// `RectF` (or `Rect`/`RectF?`/`(Double, Double)` value) and leaves `self`
/// unchanged. `RectF::new` does not clamp `w`/`h`, so empty rectangles can
/// have `w <= 0` or `h <= 0`.
///
/// Example:
/// ```mbt nocheck
/// let r = RectF::new(10.0, 20.0, 100.0, 50.0)
/// ignore(!r.is_empty() && r.contains(10.0, 20.0) && !r.contains(110.0, 20.0))
/// let inner = r.inset(5.0)
/// let wide = inner.inflated(2.0, dy=1.0)
/// let moved = wide.offset(10.0, -5.0)
/// ignore(moved.w > inner.w)
/// let overlap = r.intersect(RectF::new(50.0, 40.0, 100.0, 100.0)).unwrap()
/// ignore(overlap.w == 60.0 && overlap.h == 30.0)
/// ignore(r.intersect(RectF::new(110.0, 20.0, 10.0, 10.0)) is None)
/// let both = r.union(RectF::new(0.0, 0.0, 5.0, 5.0))
/// let (cx, cy) = both.center()
/// let px : Rect = r.round_rect_px()
/// ignore(cx > 0.0 && cy > 0.0 && px.w == 100 && px.h == 50)
/// ```
pub(all) struct RectF {
  /// Left/top-left x coordinate in fractional pixels (raster pixels when used
  /// with `WidgetDraw`; at current `scale()`). Unclamped, may be negative.
  x : Double
  /// Top-left y coordinate in fractional pixels (same space and scale as `x`).
  y : Double
  /// Width in fractional pixels. `RectF::new` does not clamp it — `w <= 0.0`
  /// makes the rectangle empty (`is_empty()`).
  w : Double
  /// Height in fractional pixels. `RectF::new` does not clamp it — `h <= 0.0`
  /// makes the rectangle empty (`is_empty()`).
  h : Double
}

///|
/// Builds a `RectF` with top-left `(x, y)` and size `(w, h)` in fractional pixels.
///
/// All four arguments are positional `Double` values and are stored verbatim
/// without clamping or rounding (`w < 0`/`h < 0` are kept as given and count
/// as empty via `is_empty()`).
pub fn RectF::new(x : Double, y : Double, w : Double, h : Double) -> RectF {
  { x, y, w, h }
}

fn rf_round_half(v : Double) -> Int32 {
  if v >= 0.0 {
    (v + 0.5).to_int()
  } else {
    (v - 0.5).to_int()
  }
}

///|
/// Returns `true` when width or height is `<= 0.0` (`w <= 0.0 || h <= 0.0`).
///
/// Zero-size and negative-size rectangles are empty; positive-size rectangles
/// (even smaller than 1 pixel) are non-empty. Pure query.
pub fn RectF::is_empty(self : RectF) -> Bool {
  self.w <= 0.0 || self.h <= 0.0
}

///|
/// Tests whether point `(x, y)` lies in half-open `[x, x + w) × [y, y + h)`.
///
/// Left and top edges are inclusive (`>=`), right and bottom edges exclusive
/// (`<`), in fractional `Double` coordinates, so adjacent tiled rectangles
/// never both contain a shared boundary point. Empty rectangles (`w <= 0` or
/// `h <= 0`) contain no points (returns `false`). Pure query.
pub fn RectF::contains(self : RectF, x : Double, y : Double) -> Bool {
  !self.is_empty() &&
  x >= self.x &&
  x < self.x + self.w &&
  y >= self.y &&
  y < self.y + self.h
}

///|
/// Returns a copy translated by `(dx, dy)` in fractional pixels.
///
/// Moves `x` by `+dx` and `y` by `+dy`, keeping `w` and `h` unchanged (even if
/// they are `<= 0`). Both offsets are positional `Double` arguments.
pub fn RectF::offset(self : RectF, dx : Double, dy : Double) -> RectF {
  { x: self.x + dx, y: self.y + dy, w: self.w, h: self.h, }
}

///|
/// Shrinks all four sides inward symmetrically by `dx` (`dy` defaults to `dx`).
///
/// Each side moves inward by its margin (`dy` optional `Double` passed as
/// `inset(d)` or `inset(dx, dy=v)`), so width shrinks by `2 * dx` and height by
/// `2 * dy`. Width and height are clamped to `>= 0.0`, and the center is ALWAYS
/// preserved: if `dx >= w / 2` (or `dy >= h / 2`), that dimension clamps to
/// `0.0` and the box collapses to its center line/point on that axis. Negative
/// margins expand outward (`inset(-2.0)` equals `inflated(2.0)`).
/// Returns a new `RectF` value.
pub fn RectF::inset(self : RectF, dx : Double, dy? : Double) -> RectF {
  let dyy = dy.unwrap_or(dx)
  let w0 = self.w - 2.0 * dx
  let h0 = self.h - 2.0 * dyy
  let cw = if w0 < 0.0 { 0.0 } else { w0 }
  let ch = if h0 < 0.0 { 0.0 } else { h0 }
  {
    x: self.x + (self.w - cw) * 0.5,
    y: self.y + (self.h - ch) * 0.5,
    w: cw,
    h: ch,
  }
}

///|
/// Expands all four sides outward symmetrically by `dx` (`dy` defaults to `dx`).
///
/// Each side moves outward by its margin, adding `2 * dx` to width and `2 * dy`
/// to height, preserving the rectangle's center. `dx` is positional and `dy`
/// optional (`inflated(d)` or `inflated(dx, dy=v)`). Result width/height are
/// clamped to `>= 0.0`, so large negative margins over-shrink to `0` size at
/// the original center (`inflated(dx, dy=dyy)` computes exactly the same
/// formula as `inset(-dx, dy=-dyy)` for every input). Returns a new value.
pub fn RectF::inflated(self : RectF, dx : Double, dy? : Double) -> RectF {
  let dyy = dy.unwrap_or(dx)
  let w0 = self.w + 2.0 * dx
  let h0 = self.h + 2.0 * dyy
  let cw = if w0 < 0.0 { 0.0 } else { w0 }
  let ch = if h0 < 0.0 { 0.0 } else { h0 }
  {
    x: self.x + (self.w - cw) * 0.5,
    y: self.y + (self.h - ch) * 0.5,
    w: cw,
    h: ch,
  }
}

///|
/// Returns the overlap rectangle `Some(RectF)` with `other`, or `None`.
///
/// Returns `Some` only when the overlap has strictly positive width AND
/// height (`w > 0.0 && h > 0.0`). Touching only along an edge or at a corner
/// (zero overlap width or height) and disjoint boxes both return `None`, as
/// do empty inputs. Pure query (`self` and `other` unchanged).
pub fn RectF::intersect(self : RectF, other : RectF) -> RectF? {
  let nx = if self.x > other.x { self.x } else { other.x }
  let ny = if self.y > other.y { self.y } else { other.y }
  let r0 = self.x + self.w
  let r1 = other.x + other.w
  let b0 = self.y + self.h
  let b1 = other.y + other.h
  let rx = if r0 < r1 { r0 } else { r1 }
  let ry = if b0 < b1 { b0 } else { b1 }
  let w = rx - nx
  let h = ry - ny
  if w <= 0.0 || h <= 0.0 {
    None
  } else {
    Some({ x: nx, y: ny, w, h, })
  }
}

///|
/// Returns the bounding rectangle of both non-empty rectangles.
///
/// Empty operands (`is_empty()`, i.e. `w <= 0` or `h <= 0`) are ignored as
/// boxes, not treated as degenerate points: if `self` is empty returns `other`
/// verbatim, and if `other` is empty returns `self` verbatim (so when BOTH are
/// empty it returns `other`). For two non-empty rectangles returns the minimal
/// rectangle containing both (`min` of top-lefts, `max` of right/bottom edges).
/// Returns a `RectF` value.
pub fn RectF::union(self : RectF, other : RectF) -> RectF {
  if self.is_empty() {
    return other
  }
  if other.is_empty() {
    return self
  }
  let x0 = if self.x < other.x { self.x } else { other.x }
  let y0 = if self.y < other.y { self.y } else { other.y }
  let r0 = self.x + self.w
  let r1 = other.x + other.w
  let b0 = self.y + self.h
  let b1 = other.y + other.h
  let rx = if r0 > r1 { r0 } else { r1 }
  let ry = if b0 > b1 { b0 } else { b1 }
  { x: x0, y: y0, w: rx - x0, h: ry - y0, }
}

///|
/// Returns the fractional center `(cx, cy)` as a `(Double, Double)` tuple.
///
/// Computed as `(x + w * 0.5, y + h * 0.5)` directly — works for any width and
/// height including empty (`0`) rectangles (returns the midpoint point).
pub fn RectF::center(self : RectF) -> (Double, Double) {
  (self.x + self.w * 0.5, self.y + self.h * 0.5)
}

///|
/// Converts to an integer `Rect` by rounding `x`, `y`, `w`, `h` individually.
///
/// Each of the four fields is rounded to the nearest `Int` with halves away
/// from zero (`rf_round_half`: `x >= 0` -> `(x + 0.5).to_int()`, `x < 0` ->
/// `(x - 0.5).to_int()`, so `10.5 -> 11`, `-10.5 -> -11`, `20.25 -> 20`).
/// It does NOT clamp `w`/`h` and does NOT round right/bottom edges `x + w` —
/// unlike `BK_draw_widget`'s internal `wd_rect`, which rounds `x` and `x + w`
/// edges separately and can differ by 1 px from this conversion. Returns
/// `Rect { x, y, w, h }` (`Int` fields).
pub fn RectF::round_rect_px(self : RectF) -> Rect {
  {
    x: rf_round_half(self.x),
    y: rf_round_half(self.y),
    w: rf_round_half(self.w),
    h: rf_round_half(self.h),
  }
}



///|
/// A clip box `[x0, y0, x1, y1]` for `WidgetDraw.clip` (C `BKWidgetDraw.clip`).
///
/// Edge coordinates are `Double` values in target raster pixels. `Clip` is a
/// value struct and stores its edges verbatim without swapping or clamping.
///
/// How C `BK_draw_widget` applies it:
/// - Disabled when `x1 <= x0`: C checks only `w->clip[2] > w->clip[0]` to decide
///   whether to push a clip (`None` is encoded by `@kit` as `[0, 0, 0, 0]`,
///   which also has `x1 <= x0`). When disabled, drawing uses the raster's
///   current clip (full raster when drawing outside a kit render pass).
/// - When `x1 > x0`, C pushes `[floor(x0), floor(y0), ceil(x1), ceil(y1)]`
///   intersected with the current raster clip (`bk_clip_push` narrows, never
///   widens) and pops it after this widget's draw — other draws are unaffected.
/// - `wd_draw` runs only if the resulting clip rectangle has positive width
///   and height. So `x1 > x0` combined with `y1 <= y0` (or a box completely
///   outside the current clip) produces an empty clip and draws NOTHING
///   (rather than drawing unclipped).
pub(all) struct Clip {
  /// Left clip edge x0 in raster pixels (floored to `Int` by C when active).
  x0 : Double
  /// Top clip edge y0 in raster pixels (floored to `Int` by C when active).
  y0 : Double
  /// Right clip edge x1 in raster pixels (ceiled by C). `x1 <= x0` disables
  /// clipping entirely for this draw.
  x1 : Double
  /// Bottom clip edge y1 in raster pixels (ceiled by C). When `x1 > x0` is
  /// active, `y1 <= y0` yields an empty clip (draws nothing).
  y1 : Double
}

///|
/// Builds a `Clip` from left/top/right/bottom edge coordinates in raster pixels.
///
/// Arguments are four positional `Double` values stored verbatim — does NOT
/// reorder `x0`/`x1` or `y0`/`y1`. To enable clipping pass `x1 > x0` and
/// `y1 > y0`; pass `x1 <= x0` (or leave `WidgetDraw.clip` as `None`) for no
/// extra clip.
pub fn Clip::new(x0 : Double, y0 : Double, x1 : Double, y1 : Double) -> Clip {
  { x0, y0, x1, y1 }
}

///|
/// Description of one immediate widget draw (C: `BKWidgetDraw`), consumed by
/// `Raster::draw_widget`.
///
/// Draws one of Blender's kit-styled widgets straight into a raster outside
/// any `Node` or `Context`, using the kit's active theme (`dark`/`light`),
/// widget unit and UI font. There is NO `Node` created, NO layout engine
/// invoked, and NO event handling, focus, or state storage: your host owns
/// hit-testing, pointer capture, hover/pressed state and timers, and passes
/// that state in `state`/`value`/`text` each frame.
///
/// `WidgetDraw` is a value struct (`pub(all)`): all 12 fields are readable and
/// all `with_*` methods return a modified copy without touching `self`, so
/// you can keep one base description and branch states cheaply (or use struct
/// update syntax `{ ..w, field: value }` to also reset optional fields back
/// to `None` — builders `with_clip`/`with_text_rect` only ever set `Some`).
///
/// Field units and scope summary (verified against C `wd_draw`):
/// - Geometry (`rect`, `clip`, `text_rect`, and `aux` positions): target
///   raster pixels. Coordinates are used as given in raster space (multiply
///   logical units by `scale()` yourself); C rounds `rect` and `text_rect`
///   edges to integer pixels via `wd_rect`.
/// - `kind`: `WIDGET_*` constants (`1..22`, `BK_WIDGET_*`).
/// - `state`: OR-ed `WS_*` bits (`BK_WS_*`); note `@kit` re-exports `WS_HOVER`,
///   `WS_PRESSED`, `WS_SELECTED`, `WS_DISABLED`, `WS_EDITING`, `WS_HOVER_LEFT`,
///   `WS_HOVER_RIGHT`, `WS_MIXED`, while two additional state bits exist only
///   via `@bui`: `@bui.BK_WS_FLAT` (`256`, `1 << 8`) and `@bui.BK_WS_OPEN`
///   (`512`, `1 << 9`). Use `@bui.BK_WS_FLAT`/`@bui.BK_WS_OPEN` directly (there
///   is no `WS_FLAT`/`WS_OPEN` constant in `@kit`).
/// - `color` is used ONLY by `WIDGET_SWATCH` and `WIDGET_LABEL`; `aux` carries
///   coordinates (`aux[0]`/`aux[1]`), never colours, and `aux[2]`/`aux[3]`
///   are unused. `text`/`text2` are UTF-8 strings passed transiently during
///   `draw_widget` and never retained by C.
///
/// Example:
/// ```mbt nocheck
/// let rect = RectF::new(0.0, 0.0, 220.0, 22.0)
/// // Disclosure row with hover + open state and triangle centre x = 14:
/// let open_row = WidgetDraw::new(WIDGET_DISCLOSURE, rect)
///   .with_state(WS_HOVER | @bui.BK_WS_OPEN)
///   .with_aux(Rgba::new(14.0, 0.0, 0.0, 0.0))
///   .with_text("Scene")
/// // Checked menu row: value 2 = checked box, box centre at (16, 35):
/// let menu_item = WidgetDraw::new(WIDGET_MENU_ITEM, RectF::new(0.0, 24.0, 220.0, 22.0))
///   .with_text("Save")
///   .with_text2("Ctrl+S")
///   .with_value(2.0)
///   .with_aux(Rgba::new(16.0, 35.0, 0.0, 0.0))
/// // Original `open_row` was not mutated by building `menu_item`:
/// ignore(open_row.state == (WS_HOVER | @bui.BK_WS_OPEN))
/// ignore(menu_item.value == 2.0 && open_row.corners == 15)
/// ```
pub(all) struct WidgetDraw {
  /// Widget kind: one of the `WIDGET_*` constants (`BK_WIDGET_*`, values
  /// `1..22`). Unrecognized kinds hit `default: break` in C and draw nothing.
  kind : Int
  /// State bitmask of OR-ed `WS_*` bits (`BK_WS_*`, e.g. `WS_HOVER`,
  /// `WS_SELECTED`, `WS_DISABLED`); can also include `@bui.BK_WS_FLAT` and
  /// `@bui.BK_WS_OPEN` for widgets that read those bits. `0` = normal idle.
  state : Int
  /// Rounded-corner bitmask: top-left `1`, top-right `2`, bottom-right `4`,
  /// bottom-left `8`; `15` (`BK_CORNERS_ALL`, `@bui.BK_CORNERS_ALL`) = all
  /// four (`WidgetDraw::new` default). Used by box/roundbox widgets (`BUTTON`,
  /// `TOGGLE`, `ARROW`, `NUMBER`, `SLIDER`, `TEXT`, `MENU`, `PULLDOWN`,
  /// `SWATCH`, `PROGRESS`, `TAB`, `PANEL_HEADER`, `MENU_BACK`, `BOX`);
  /// ignored by `CHECKBOX`, `RADIO`, `MENU_ITEM`, `LIST_ITEM`, `DISCLOSURE`,
  /// `TOOLTIP_BACK`, `SEPARATOR`, `LABEL`.
  corners : Int
  /// Text alignment `Int`: `0` left, `1` centre, `2` right, `-1` widget default
  /// (`-1` resolves to centre for `BUTTON`, left for `MENU`/`LABEL`/
  /// `LIST_ITEM`, centre for `PULLDOWN`). Honored by `BUTTON`, `MENU`,
  /// `PULLDOWN`, `LIST_ITEM`, `LABEL`; also by `TAB` ONLY when
  /// `text_rect` has `w > 0` (without `text_rect`, `TAB` text is always
  /// centred). Ignored by `CHECKBOX`, `RADIO`, `NUMBER`, `SLIDER`, `TEXT`,
  /// `PROGRESS`, `PANEL_HEADER`, `DISCLOSURE`, `MENU_ITEM` label and `ARROW`.
  align : Int
  /// Widget box `(x, y, w, h)` in target raster pixels. C `wd_rect` rounds
  /// `x` and `x + w` (and `y`, `y + h`) independently to integer edges
  /// (`bk_iround`), so fractional `w`/`h` affect rounded span; no scale
  /// multiplication is done by `BK_draw_widget`.
  rect : RectF
  /// Optional clip `[x0, y0, x1, y1]` in raster pixels narrowing the current
  /// raster clip (`None` = none). C pushes a clip only when `x1 > x0`;
  /// intersection with current clip applies, and an empty resulting clip
  /// draws nothing (see `Clip`). Restored after the call.
  clip : Clip?
  /// Optional text box in raster pixels (`None` or `w <= 0` = widget's own
  /// text placement). For `LABEL`, `LIST_ITEM`, `MENU_ITEM`, `DISCLOSURE`,
  /// `PULLDOWN` places text baseline vertically centred in the rounded
  /// `text_rect` starting at `text_rect.x` (adjusted for centre/right
  /// `align`, no padding/ellipsis). Also used by `TAB` (when `w > 0`),
  /// `PANEL_HEADER` (right edge `text_rect.x + text_rect.w` only) and
  /// `MENU_ITEM` shortcut right edge. Ignored by other kinds.
  text_rect : RectF?
  /// Auxiliary `Double` value: `SLIDER` and `PROGRESS` fill factor (clamped
  /// to `0.0..1.0` in C; `0` progress still draws minimum corner radius bar);
  /// `ARROW` direction (`0` right, `1` down, `2` left, `3` up — cast to C
  /// `int`, other values give right); `MENU_ITEM` accessory mode (`0`/other
  /// none, `1` unchecked box, `2` checked box, `3` submenu arrow).
  value : Double
  /// Straight-alpha `Rgba` used ONLY by `WIDGET_SWATCH` and `WIDGET_LABEL`:
  /// - `SWATCH`: swatch colour — always set explicitly with `a` in `0..1`
  ///   (default `a = -1` is NOT a valid swatch alpha). When `color.a < 1.0`,
  ///   C draws two passes: solid opaque `(r, g, b, 1)` across the swatch,
  ///   then re-draws the right half clipped with checkerboard alpha preview
  ///   and `color`'s alpha — left half solid opaque, right half transparency
  ///   preview. `WS_SELECTED` is masked out for swatches.
  /// - `LABEL`: text colour when `color.a >= 0.0` (channels clamped to
  ///   `0..255` bytes), or active theme text colour when `color.a < 0.0`
  ///   (default; theme alpha halved if `WS_DISABLED`).
  /// All other widget kinds ignore `color` and use their theme `wcol` set.
  color : Rgba
  /// Auxiliary four floats mapped to C `aux[0..3]` from `(r, g, b, a)` —
  /// coordinate slots, NOT colour values:
  /// - `MENU_ITEM` (`value` `1` or `2`): `aux.r` (`aux[0]`) and `aux.g`
  ///   (`aux[1]`) are the checkbox CENTRE x and y in raster pixels (square
  ///   box of side `round(0.6 * unit())` centred there in theme option
  ///   colours, drawn before the row-local text clip is pushed — still
  ///   subject to the raster's own and `WidgetDraw.clip` clipping).
  /// - `DISCLOSURE`: `aux.r` (`aux[0]`) is the disclosure triangle centre x
  ///   in raster pixels; triangle is drawn ONLY when `aux.r > 0.0` (its
  ///   centre y is the row's vertical centre `rect` middle, not `aux.g`;
  ///   direction is right vs down via `@bui.BK_WS_OPEN`). `aux.r <= 0`
  ///   draws no triangle (so `WidgetDraw::new`'s default `aux` draws none).
  /// - `aux.b` (`aux[2]`) and `aux.a` (`aux[3]`) are unused by current C code.
  aux : Rgba
  /// Primary UTF-8 text. Passed as a temporary stack C string for the call.
  /// Drawn by `BUTTON`, `CHECKBOX`, `RADIO`, `NUMBER`/`SLIDER` (label), `TEXT`,
  /// `MENU`, `PULLDOWN`, `MENU_ITEM`, `LIST_ITEM`, `DISCLOSURE`, `PROGRESS`
  /// (centred), `TAB`, `PANEL_HEADER` and `LABEL`. Not drawn for `ARROW`,
  /// `MENU_BACK`, `TOOLTIP_BACK`, `SEPARATOR`, `SWATCH`, `BOX`, or for
  /// `NUMBER`/`SLIDER` in `WS_EDITING` state (edit overlay drawn by host).
  text : String
  /// Secondary UTF-8 text (also a temporary stack C string):
  /// - `NUMBER` / `SLIDER`: value text — when BOTH `text` and `text2` are
  ///   non-empty, `text` is drawn left-aligned and `text2` right-aligned
  ///   (label area shortened by value width); when only one is non-empty,
  ///   that one is drawn centred (and if both empty, nothing is drawn).
  /// - `MENU_ITEM`: shortcut text drawn right-aligned in `0.55` alpha text
  ///   ink at `text_rect.x + text_rect.w` (when `text_rect.w > 0`) or at the
  ///   row's right edge minus padding.
  /// - Ignored by all other widget kinds.
  text2 : String
}

///|
/// Builds `WidgetDraw` for widget kind `kind` over `rect` with neutral defaults.
///
/// Exact initial field values:
/// - `kind` = `kind`, `rect` = `rect` (both as passed),
/// - `state = 0` (normal enabled idle), `corners = 15` (`BK_CORNERS_ALL`),
/// - `align = -1` (widget default alignment),
/// - `clip = None`, `text_rect = None`,
/// - `value = 0.0`,
/// - `color = Rgba(0.0, 0.0, 0.0, -1.0)` — `a < 0` selects theme text ink for
///   `WIDGET_LABEL`, but for `WIDGET_SWATCH` you MUST call `with_color` with a
///   proper `0..1` swatch `Rgba` (especially `a` in `0..1`, e.g. `1.0`),
/// - `aux = Rgba(0.0, 0.0, 0.0, 0.0)` (`aux[0] = 0` so `WIDGET_DISCLOSURE` draws
///   no triangle until `with_aux` sets `r > 0`),
/// - `text = ""`, `text2 = ""` (empty strings).
///
/// `kind` is an `Int` — pass `WIDGET_*` constants (`WIDGET_BUTTON`, etc.).
/// Customize via chained `with_*` calls (each returns a new copy).
pub fn WidgetDraw::new(kind : Int, rect : RectF) -> WidgetDraw {
  {
    kind,
    state: 0,
    corners: 15,
    align: -1,
    rect,
    clip: None,
    text_rect: None,
    value: 0.0,
    color: Rgba::new(0.0, 0.0, 0.0, -1.0),
    aux: Rgba::new(0.0, 0.0, 0.0, 0.0),
    text: "",
    text2: "",
  }
}

///|
/// Returns a new `WidgetDraw` with `state` replaced by `state` bitmask.
///
/// REPLACES the field (does NOT OR into existing `state`): to add a bit to an
/// existing description pass `w.with_state(w.state | WS_HOVER)`. `state` is an
/// `Int` bitmask of `WS_*` bits plus optional `@bui.BK_WS_FLAT` (`256`) or
/// `@bui.BK_WS_OPEN` (`512`). `self` is unchanged.
pub fn WidgetDraw::with_state(self : WidgetDraw, state : Int) -> WidgetDraw {
  { ..self, state }
}

///|
/// Returns a new `WidgetDraw` with `corners` rounded-corner mask replaced.
///
/// `corners` (`Int`) is a bitmask of top-left `1`, top-right `2`, bottom-right
/// `4`, bottom-left `8` (`15` = all corners rounded, `0` = all square).
/// Replaces the whole mask rather than merging bits. Only affects widget
/// kinds that honour `corners` (see `corners` field). `self` is unchanged.
pub fn WidgetDraw::with_corners(self : WidgetDraw, corners : Int) -> WidgetDraw {
  { ..self, corners }
}

///|
/// Returns a new `WidgetDraw` with `align` text alignment mode replaced.
///
/// `align` (`Int`) is `0` left, `1` centre, `2` right, or `-1` for the widget's
/// own default alignment. Only affects widget kinds that read `align` (see
/// `align` field for exact list and `TAB` caveat). `self` is unchanged.
pub fn WidgetDraw::with_align(self : WidgetDraw, align : Int) -> WidgetDraw {
  { ..self, align }
}

///|
/// Returns a new `WidgetDraw` with `clip` set to `Some(clip)`.
///
/// `clip` is a `Clip` value (positional, non-optional parameter). C uses it
/// only when `clip.x1 > clip.x0` and narrows the current raster clip; if the
/// resulting clip is empty the widget draws nothing. There is no builder to
/// reset `clip` back to `None` — use struct update `{ ..w, clip: None }` on
/// this `pub(all)` struct or start from `WidgetDraw::new`. `self` unchanged.
pub fn WidgetDraw::with_clip(self : WidgetDraw, clip : Clip) -> WidgetDraw {
  { ..self, clip: Some(clip) }
}

///|
/// Returns a new `WidgetDraw` with `text_rect` set to `Some(text_rect)`.
///
/// `text_rect` is a `RectF` value (positional `Double` coordinates already in
/// raster pixels). C honours it only when its width `text_rect.w > 0.0` — a
/// `text_rect` with `w <= 0.0` falls back to the widget's own text placement
/// (same as `None`), and kinds that ignore `text_rect` are unaffected. To
/// clear back to `None` use `{ ..w, text_rect: None }`. `self` is unchanged.
pub fn WidgetDraw::with_text_rect(self : WidgetDraw, text_rect : RectF) -> WidgetDraw {
  { ..self, text_rect: Some(text_rect) }
}

///|
/// Returns a new `WidgetDraw` with `value` replaced by `value` (`Double`).
///
/// Meaning depends on `kind`: fill factor `0.0..1.0` for `WIDGET_SLIDER` and
/// `WIDGET_PROGRESS` (clamped in C); direction code for `WIDGET_ARROW`
/// (`0.0` right, `1.0` down, `2.0` left, `3.0` up, cast to `int` in C);
/// accessory code for `WIDGET_MENU_ITEM` (`0` none, `1` unchecked checkbox,
/// `2` checked checkbox, `3` submenu arrow). Ignored by other kinds.
/// `self` is unchanged.
pub fn WidgetDraw::with_value(self : WidgetDraw, value : Double) -> WidgetDraw {
  { ..self, value }
}

///|
/// Returns a new `WidgetDraw` with `color` replaced by `color` (`Rgba`).
///
/// Only affects `WIDGET_SWATCH` (swatch colour, straight-alpha `Rgba` with
/// `0.0..1.0` channels — supply `a` between `0` and `1`) and `WIDGET_LABEL`
/// (text ink when `color.a >= 0.0`, theme text ink when `color.a < 0.0`).
/// All other widget kinds draw in their theme colours regardless. `self`
/// is unchanged.
pub fn WidgetDraw::with_color(self : WidgetDraw, color : Rgba) -> WidgetDraw {
  { ..self, color }
}

///|
/// Returns a new `WidgetDraw` with `aux` replaced by `aux` (`Rgba` container).
///
/// Despite the `Rgba` type, `aux` is just 4 floats mapped `(r, g, b, a)` to
/// C `aux[0..3]` — these are coordinates, not colours:
/// - `WIDGET_MENU_ITEM` with `value` `1`/`2`: pass `Rgba::new(cx, cy, 0.0, 0.0)`
///   where `(cx, cy)` is the checkbox centre in raster pixels.
/// - `WIDGET_DISCLOSURE`: pass `Rgba::new(tri_cx, 0.0, 0.0, 0.0)` with
///   `tri_cx > 0.0` (in raster pixels) to draw a triangle at that x;
///   `tri_cx <= 0.0` draws no triangle.
/// `self` is unchanged.
pub fn WidgetDraw::with_aux(self : WidgetDraw, aux : Rgba) -> WidgetDraw {
  { ..self, aux }
}

///|
/// Returns a new `WidgetDraw` with primary `text` string replaced.
///
/// `text` is UTF-8; empty `""` draws no label (C text helpers skip empty
/// strings). Passed to C as a temporary UTF-8 copy freed after `draw_widget`
/// returns, so the string is never retained by the kit. `self` unchanged.
pub fn WidgetDraw::with_text(self : WidgetDraw, text : String) -> WidgetDraw {
  { ..self, text }
}

///|
/// Returns a new `WidgetDraw` with secondary `text2` string replaced.
///
/// `text2` is UTF-8 (`""` clears secondary text). Used as right-hand value
/// text on `WIDGET_NUMBER`/`WIDGET_SLIDER` and right-aligned shortcut text on
/// `WIDGET_MENU_ITEM`; ignored by other widget kinds. Temporary during draw,
/// never stored by C. `self` is unchanged.
pub fn WidgetDraw::with_text2(self : WidgetDraw, text2 : String) -> WidgetDraw {
  { ..self, text2 }
}

///|
fn widget_draw_to_bui(self : WidgetDraw) -> @bui.WidgetDraw {
  let w = @bui.WidgetDraw::new()
  w.set_kind(self.kind)
  w.set_state(self.state)
  w.set_corners(self.corners)
  w.set_align(self.align)
  w.set_rect(0, Float::from_double(self.rect.x))
  w.set_rect(1, Float::from_double(self.rect.y))
  w.set_rect(2, Float::from_double(self.rect.w))
  w.set_rect(3, Float::from_double(self.rect.h))
  match self.clip {
    Some(c) => {
      w.set_clip(0, Float::from_double(c.x0))
      w.set_clip(1, Float::from_double(c.y0))
      w.set_clip(2, Float::from_double(c.x1))
      w.set_clip(3, Float::from_double(c.y1))
    }
    None => {
      w.set_clip(0, 0.0)
      w.set_clip(1, 0.0)
      w.set_clip(2, 0.0)
      w.set_clip(3, 0.0)
    }
  }
  match self.text_rect {
    Some(t) => {
      w.set_text_rect(0, Float::from_double(t.x))
      w.set_text_rect(1, Float::from_double(t.y))
      w.set_text_rect(2, Float::from_double(t.w))
      w.set_text_rect(3, Float::from_double(t.h))
    }
    None => {
      w.set_text_rect(0, 0.0)
      w.set_text_rect(1, 0.0)
      w.set_text_rect(2, 0.0)
      w.set_text_rect(3, 0.0)
    }
  }
  w.set_value(Float::from_double(self.value))
  let c = self.color
  let a = self.aux
  w.set_color(0, Float::from_double(c.r))
  w.set_color(1, Float::from_double(c.g))
  w.set_color(2, Float::from_double(c.b))
  w.set_color(3, Float::from_double(c.a))
  w.set_aux(0, Float::from_double(a.r))
  w.set_aux(1, Float::from_double(a.g))
  w.set_aux(2, Float::from_double(a.b))
  w.set_aux(3, Float::from_double(a.a))
  w
}

///|
/// Draws one kit-styled widget immediately into this `Raster` (no node needed).
///
/// Calls C `BK_draw_widget` with a stack copy of `draw` converted to C
/// `BKWidgetDraw`: numeric fields are packed into a temporary `@bui.WidgetDraw`
/// box, and `draw.text` and `draw.text2` are passed as freshly allocated UTF-8
/// C strings freed immediately after the call returns. Nothing is retained or
/// stored by C after `draw_widget` returns — `self` and `draw` keep no C-side
/// references from this call.
///
/// Raster and clip behavior (C `BK_draw_widget`):
/// - Drawing target: pixels are written directly into `self`'s raster buffer
///   in raster pixel coordinates (`BK_draw_widget` itself does not multiply
///   `rect` by `scale()`, though fonts/icons use kit's scaled metrics).
/// - Outside a kit render pass (or when `self` is not kit's current draw target
///   raster), C temporarily switches its draw target to `self` and resets the
///   clip stack to the full raster (`0..width`, `0..height`), then restores all
///   saved kit draw state afterwards. When called on kit's current target
///   raster during painting, it keeps the existing clip as base instead.
/// - `draw.clip` (when `Some` with `x1 > x0`) narrows that base clip only for
///   this draw; if the effective clip becomes empty nothing is painted.
///
/// State and effects:
/// - Purely visual: creates no `Node`, runs no layout, handles no input or
///   focus, and emits no events. Caller tracks hover/press/selection itself
///   and passes `WS_*` state bits (see `WIDGET_*` constants for each kind's
///   fields). Fonts must be ready (kit draws text with its UI font; headless
///   tests can render labels directly, as in `specialised_test.mbt`).
/// - Safe no-op returning `Unit` on a freed/NULL `Raster` handle (wrapper
///   checks `mb_raster_ptr` and `WidgetDraw` box pointer for NULL).
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(200, 80).unwrap()
/// r.fill_rect(0.0, 0.0, 200.0, 80.0, Rgba::rgb(0.15, 0.15, 0.15))
/// let label = WidgetDraw::new(WIDGET_LABEL, RectF::new(4.0, 4.0, 192.0, 24.0))
///   .with_text("Immediate label")
///   .with_align(1) // centre
///   .with_color(Rgba::rgb(1.0, 1.0, 1.0))
/// r.draw_widget(label)
/// let bar = WidgetDraw::new(WIDGET_PROGRESS, RectF::new(8.0, 34.0, 184.0, 20.0))
///   .with_value(0.6)
///   .with_text("60%")
///   .with_clip(Clip::new(8.0, 34.0, 160.0, 54.0)) // clip to left part
/// r.draw_widget(bar)
/// let sw = WidgetDraw::new(WIDGET_SWATCH, RectF::new(150.0, 4.0, 40.0, 24.0))
///   .with_color(Rgba::new(0.9, 0.3, 0.2, 0.6))
/// r.draw_widget(sw)
/// let _ = r.free()
/// ```
///
/// C: `void BK_draw_widget(BuiRaster * r, const BKWidgetDraw * w)`
pub fn Raster::draw_widget(self : Raster, draw : WidgetDraw) -> Unit {
  @bui.draw_widget_strings(
    self.inner, widget_draw_to_bui(draw), draw.text, draw.text2,
  )
}

// ---- immediate widget kinds and states (BK_WIDGET_* / BK_WS_*) --------

///|
/// `@bui.BK_WIDGET_BUTTON` (`1`): push button (`wcol_regular`).
///
/// Uses `rect`, `corners`, `state`, `text` and `align` (`align < 0` centres
/// text with padding/ellipsis; `color` and `value` are ignored). `WS_SELECTED`
/// or `WS_PRESSED` gives the active/selected look (`ST_SELECT`); with
/// `@bui.BK_WS_FLAT` (`256`) draws background only on hover/select, no
/// outline/emboss, and uses theme `text` ink.
pub const WIDGET_BUTTON : Int = @bui.BK_WIDGET_BUTTON

///|
/// `@bui.BK_WIDGET_TOGGLE` (`2`): toggle button (`wcol_toggle`, `WS_SELECTED` = on).
///
/// Same drawing path as `WIDGET_BUTTON` (`bk_widget_but` + centred text via
/// `wd_text_in` by default) but uses the theme's `toggle` widget colour set.
/// `WS_SELECTED` (or `WS_PRESSED`, both mapped to `ST_SELECT`) means toggled
/// on. Honours `corners` and `align` (default `-1` = centre); ignores `color`
/// and `value`; supports `@bui.BK_WS_FLAT`.
pub const WIDGET_TOGGLE : Int = @bui.BK_WIDGET_TOGGLE

///|
/// `@bui.BK_WIDGET_CHECKBOX` (`3`): option box + label (`wcol_option`).
///
/// Draws square rounded option box on the left and `text` left-aligned after
/// it (label area advanced past the box by C `bk_widget_optionbut`).
/// `WS_SELECTED` (`ST_SELECT`) draws the checkmark; `WS_MIXED` (`ST_INDETERMINATE`)
/// draws the indeterminate dash INSTEAD of a checkmark (mixed wins if both
/// bits are set). Label ink alpha is halved when `WS_DISABLED`. Ignores
/// `align` (always left), `text_rect`, `text2`, `value`, `color` and `corners`
/// (option box always uses theme roundness with all corners).
pub const WIDGET_CHECKBOX : Int = @bui.BK_WIDGET_CHECKBOX

///|
/// `@bui.BK_WIDGET_RADIO` (`4`): round radio option + label (`wcol_option`).
///
/// Draws a round circle on the left (diameter based on `rect` height) and a
/// centred dot inside when `WS_SELECTED`/`WS_PRESSED` (`ST_SELECT`) is set.
/// `text` is drawn left-aligned to the right of the circle, with alpha halved
/// when `WS_DISABLED`. Ignores `WS_MIXED` (only `ST_SELECT` is tested), and
/// ignores `align`, `text_rect`, `text2`, `value`, `color`, `corners`.
pub const WIDGET_RADIO : Int = @bui.BK_WIDGET_RADIO

///|
/// `@bui.BK_WIDGET_NUMBER` (`5`): number field with step arrows (`wcol_num`).
///
/// Normal state: draws number field background with left/right step arrows
/// (`WS_HOVER_LEFT`/`WS_HOVER_RIGHT` highlight the corresponding arrow;
/// `corners` honoured), and texts via `wd_number_texts`: if both `text` and
/// `text2` are non-empty, `text` is left-aligned label and `text2` right-aligned
/// value; if only one is non-empty it is centred (`text2` preferred).
///
/// With `WS_EDITING`: draws an active text-field backdrop (`wcol_textfield`
/// with `ST_SELECT | ST_TEXT_INPUT`) and returns WITHOUT drawing `text` or
/// `text2` (your toolkit draws its own edit string on top). `value`, `align`,
/// `text_rect` and `color` are ignored in both modes.
pub const WIDGET_NUMBER : Int = @bui.BK_WIDGET_NUMBER

///|
/// `@bui.BK_WIDGET_SLIDER` (`6`): number slider (`wcol_numslider`).
///
/// `value` is the slider fill factor in `0.0..1.0` (clamped to `0..1` by C
/// `bk_widget_numslider`). Normal text drawing matches `WIDGET_NUMBER`
/// (`text`/`text2` left/right when both non-empty, centred when one non-empty,
/// using `wcol_numslider.text` ink); `WS_SELECTED`/`WS_PRESSED` (`ST_SELECT`)
/// switches slider to active shading, `corners` honoured. `WS_HOVER_LEFT`/
/// `WS_HOVER_RIGHT` do not apply to slider thumbs (used for number steppers).
///
/// Shares `WIDGET_NUMBER`'s `WS_EDITING` branch: with `WS_EDITING` set it draws
/// the text-field editing backdrop and NO `text`/`text2`/`value` fill. Ignores
/// `color` and `text_rect`.
pub const WIDGET_SLIDER : Int = @bui.BK_WIDGET_SLIDER

///|
/// `@bui.BK_WIDGET_TEXT` (`7`): single-line text field (`wcol_textfield`).
///
/// Draws text-field box with `corners` and `text` left-aligned via `bk_text_in`
/// (padded and ellipsized to fit `rect` in theme `wc.text` ink). `WS_EDITING`
/// switches state to `ST_SELECT | ST_TEXT_INPUT` (active editing text-field
/// look) and STILL draws `text` — unlike `NUMBER`/`SLIDER` editing mode, the
/// text string is drawn here, with no caret drawn (draw a caret separately
/// if your host uses this outside kit nodes). Ignores `text2`, `value`,
/// `align`, `text_rect` and `color`.
pub const WIDGET_TEXT : Int = @bui.BK_WIDGET_TEXT

///|
/// `@bui.BK_WIDGET_MENU` (`8`): menu button with pulldown arrows (`wcol_menu`).
///
/// Draws dropdown menu button chrome (`bk_widget_menubut` with `corners`) and
/// `text` via `wd_text_in` (`align < 0` defaults to LEFT, or pass `align` 0/1/2).
/// `WS_SELECTED`/`WS_PRESSED` (`ST_SELECT`) gives the open/active menu look.
/// Ignores `text2`, `value`, `color` and `text_rect`.
pub const WIDGET_MENU : Int = @bui.BK_WIDGET_MENU

///|
/// `@bui.BK_WIDGET_PULLDOWN` (`9`): header pulldown button (`wcol_pulldown`).
///
/// Draws pulldown chrome via `bk_widget_pulldownbut` with `corners` and `text`
/// via `wd_text_at` (honours `text_rect` when `text_rect.w > 0`; `align < 0`
/// defaults to centre, or `0`/`1`/`2`). `WS_SELECTED`/`WS_PRESSED` (`ST_SELECT`)
/// is converted to `ST_HOVER` for the pulldown background (open-menu highlight
/// look rather than pressed look). Ignores `text2`, `value` and `color`.
pub const WIDGET_PULLDOWN : Int = @bui.BK_WIDGET_PULLDOWN

///|
/// `@bui.BK_WIDGET_MENU_ITEM` (`10`): menu row (`wcol_menu_item`).
///
/// Row background (`bk_widget_menu_itembut`) is drawn ONLY on hover
/// (`WS_HOVER`) or active (`WS_SELECTED`/`WS_PRESSED` -> `ST_ACTIVE_DEFAULT`),
/// so idle rows have transparent background. `text` is drawn left-aligned
/// (`text_rect` used when `w > 0`, else row rect; `align` ignored) inside a
/// row-local clip. `text2` is shortcut text drawn right-aligned in dimmed
/// (`0.55` alpha) ink at the `text_rect` right edge (if `w > 0`) or row right
/// minus padding. `WS_DISABLED` uses disabled menu-item colours.
///
/// `value` (`(int)value` in C):
/// - `1` or `2`: draws an option checkbox (`1` unchecked, `2` checked) of
///   side `round(0.6 * unit())` centred at `(aux.r, aux.g)` (`aux[0]`, `aux[1]`)
///   in raster pixels — pass these via `.with_aux(Rgba::new(cx, cy, 0, 0))`
///   (they are coordinates, not a colour). Drawn before row text clip.
/// - `3`: draws a `RIGHTARROW` submenu arrow icon near `rect` right edge
///   (`r.xmax - 0.5 * unit()`, vertically centred in `rect`).
/// - Other values (`0` etc.): no checkbox and no submenu arrow.
///
/// Ignores `color` and `corners`.
pub const WIDGET_MENU_ITEM : Int = @bui.BK_WIDGET_MENU_ITEM

///|
/// `@bui.BK_WIDGET_LIST_ITEM` (`11`): list row (`wcol_list_item`).
///
/// Draws list-item row background via `bk_widget_list_itembut` with hover /
/// select states (`WS_HOVER` -> hover shade, `WS_SELECTED`/`WS_PRESSED` ->
/// `ST_SELECT` selected fill). Label `text` uses `text_sel` theme ink when
/// `ST_SELECT`, else `list_item.text` (alpha halved when `WS_DISABLED`).
/// Text placed via `wd_text_at`: `text_rect` when `w > 0`, else `rect`, and
/// `align` (`-1` defaults to left). Ignores `text2`, `value`, `color` and
/// `corners`.
pub const WIDGET_LIST_ITEM : Int = @bui.BK_WIDGET_LIST_ITEM

///|
/// `@bui.BK_WIDGET_SWATCH` (`12`): colour swatch (`wcol_regular` frame).
///
/// `color` is the straight-alpha `Rgba` swatch colour — set it explicitly via
/// `with_color` with `0..1` channels and alpha (`WidgetDraw::new`'s default
/// `color.a = -1` is meant for labels, not swatches):
/// - Always draws an outer swatch frame (`bk_widget_swatch` with `corners`).
/// - When `color.a >= 1.0`: single solid opaque `(r, g, b)` fill.
/// - When `color.a < 1.0`: draws left half as solid opaque colour and right
///   half (clipped to `rect` right half) with alpha checkerboard preview under
///   `color`'s alpha. `WS_DISABLED` halves alpha inside `bk_widget_swatch`.
///
/// `WS_SELECTED` is masked off (`st & ~ST_SELECT`); ignores `text`, `text2`,
/// `value`, `align` and `text_rect`.
pub const WIDGET_SWATCH : Int = @bui.BK_WIDGET_SWATCH

///|
/// `@bui.BK_WIDGET_PROGRESS` (`13`): progress bar (`wcol_progress`).
///
/// `value` is the progress fill factor in `0.0..1.0` (clamped to `0..1` by C
/// `bk_widget_progress`; bar width is `factor * width` with a minimum of the
/// corner radius `ofs`, so even `value = 0` shows a tiny rounded cap).
/// `text` is drawn centred over the bar in `wcol.text` ink (`text2` ignored).
/// `WS_DISABLED` uses disabled `wcol` shading (`enabled` false -> `ST_DISABLED`).
/// Honours `corners`; ignores `align`, `text_rect` and `color`.
pub const WIDGET_PROGRESS : Int = @bui.BK_WIDGET_PROGRESS

///|
/// `@bui.BK_WIDGET_TAB` (`14`): tab (`wcol_tab`, `WS_SELECTED` = current tab).
///
/// Draws rounded tab background (`corners` honoured, theme `tab` roundness):
/// active tab (`WS_SELECTED`) fills with `tw.inner_sel`, inactive fills with
/// `tw.inner` (or hover-active colour when `WS_HOVER` and not selected).
/// Text ink is `text_sel` on active tab or `text` otherwise, halved alpha when
/// `WS_DISABLED`. `text` placement: when `text_rect` is set with `w > 0`, text
/// is drawn in `text_rect` with `align` (`-1` -> centre); otherwise always
/// centred in `rect` (`align` ignored in that branch). Ignores `text2`,
/// `value` and `color`.
pub const WIDGET_TAB : Int = @bui.BK_WIDGET_TAB

///|
/// `@bui.BK_WIDGET_PANEL_HEADER` (`15`): panel header bar.
///
/// Top-level panel header (`panel_header` theme colour in `regular` wcol,
/// `panel_roundness` rounding with `corners`, `panel_outline` border when its
/// alpha > 0). Background highlights with active colour on `WS_HOVER`.
///
/// Open/expanded state comes from `@bui.BK_WS_OPEN` (`512`, `1 << 9` — not
/// re-exported as an `@kit` `WS_*` constant): `@bui.BK_WS_OPEN` draws a down
/// arrow (`DOWNARROW_HLT`), its absence draws a right arrow (`RIGHTARROW`).
/// Pass `@bui.BK_WS_FLAT` (`256`) to omit the arrow entirely (leaf header).
/// `text` is the title drawn left-aligned with UI text shadow (`align` ignored)
/// starting after the arrow area (`r.xmin + 1.1 * unit() - pad`); when
/// `text_rect.w > 0`, only `text_rect.x + text_rect.w` is used to narrow the
/// title's right edge. `WS_DISABLED` halves title alpha and dims the arrow.
/// Ignores `value` and `color`.
pub const WIDGET_PANEL_HEADER : Int = @bui.BK_WIDGET_PANEL_HEADER

///|
/// `@bui.BK_WIDGET_DISCLOSURE` (`16`): tree disclosure row.
///
/// Draws row highlight background only on hover (`WS_HOVER` -> `ST_HOVER`) or
/// selection (`WS_SELECTED`/`WS_PRESSED` -> `ST_SELECT`), then optional
/// triangle and label `text` (always left-aligned via `wd_text_at`; `align`
/// ignored). Text ink is `list_item.text_sel` on selected rows, theme text
/// otherwise (alpha halved when `WS_DISABLED`).
///
/// Triangle and text geometry:
/// - `aux.r` (`aux[0]`) is triangle centre x in raster pixels — drawn ONLY
///   when `aux.r > 0.0` (`0` or negative draws NO triangle, which is also
///   the default from `WidgetDraw::new`). Centre y is the row's vertical
///   centre (`rect` middle), NOT `aux.g`.
/// - Open state uses `@bui.BK_WS_OPEN` (`512`): set -> down triangle
///   (`DISCLOSURE_TRI_DOWN`), unset -> right triangle (`DISCLOSURE_TRI_RIGHT`),
///   drawn at `0.8` alpha of text ink. Pass it via
///   `.with_state(WS_HOVER | @bui.BK_WS_OPEN)` etc.
/// - `text` uses `text_rect` when `text_rect.w > 0` (baseline from
///   `text_rect`, x at `text_rect.x`), else `rect` left-aligned.
///
/// Ignores `value`, `text2`, `color` and `corners`.
pub const WIDGET_DISCLOSURE : Int = @bui.BK_WIDGET_DISCLOSURE

///|
/// `@bui.BK_WIDGET_MENU_BACK` (`17`): menu/popup backdrop with shadow.
///
/// Calls C `bk_widget_menu_back(&r, corners)` — draws Blender's popup/menu
/// background with drop shadow using only `rect` and `corners`. Ignores
/// `state`, `align`, `value`, `color`, `aux`, `text`, `text2` and `text_rect`.
pub const WIDGET_MENU_BACK : Int = @bui.BK_WIDGET_MENU_BACK

///|
/// `@bui.BK_WIDGET_TOOLTIP_BACK` (`18`): tooltip backdrop.
///
/// Calls C `bk_widget_tooltip_back(&r)` — draws Blender's tooltip box with its
/// own rounding/outline using only `rect`. Ignores `corners` (tooltip uses
/// fixed tooltip shape) and every other field (`state`, `text`, `color`, etc.).
pub const WIDGET_TOOLTIP_BACK : Int = @bui.BK_WIDGET_TOOLTIP_BACK

///|
/// `@bui.BK_WIDGET_SEPARATOR` (`19`): separator line (`rect.h <= rect.w` = horizontal).
///
/// Draws a 1 px line in theme text ink at `0.15` alpha (`0.15 * 0.5` when
/// `WS_DISABLED`):
/// - When `rect.h <= rect.w` (including square): horizontal line at vertical
///   centre (`ymin + rh/2`) spanning `rw` width.
/// - When `rect.h > rect.w`: vertical line at horizontal centre (`xmin + rw/2`)
///   spanning `rh` height.
///
/// Uses `rect` and `WS_DISABLED` only; ignores `corners`, `text`, `align`,
/// `value`, `color`, `aux` and `text_rect`.
pub const WIDGET_SEPARATOR : Int = @bui.BK_WIDGET_SEPARATOR

///|
/// `@bui.BK_WIDGET_LABEL` (`20`): standalone text label (no background box).
///
/// Draws `text` alone with NO background rectangle:
/// - Ink colour: `color` converted to `0..255` bytes when `color.a >= 0.0`;
///   when `color.a < 0.0` (the `WidgetDraw::new` default `-1`) uses active
///   theme text colour (`bk_theme.text`), with alpha halved if `WS_DISABLED`.
/// - Placement via `wd_text_at`: `text_rect` when `text_rect.w > 0` (baseline
///   vertically centred in rounded `text_rect`, x from `text_rect.x` with
///   `align` centre/right offset, no ellipsis or padding), otherwise `rect`
///   with padding/ellipsis. `align` defaults `-1` to left (`0` left, `1` centre,
///   `2` right).
///
/// Ignores `text2`, `value`, `corners` and `aux`.
pub const WIDGET_LABEL : Int = @bui.BK_WIDGET_LABEL

///|
/// `@bui.BK_WIDGET_ARROW` (`21`): push button with a triangle icon.
///
/// Uses the same button chrome as `WIDGET_BUTTON` (`wcol_regular`,
/// `bk_widget_but` with `corners`, `WS_HOVER`/`WS_SELECTED`/`WS_PRESSED`/
/// `WS_DISABLED` states, optional `@bui.BK_WS_FLAT` flat look) but draws a
/// centred triangle instead of `text`:
/// - `value` is cast to C `int` `dir`: `0` -> right (`'h'`), `1` -> down (`'v'`),
///   `2` -> left (`'l'`), `3` -> up (`'t'`); any other value falls back to right.
/// - Triangle radius/size is `0.2 * min(rect.w, rect.h) + 0.5` pixels at the
///   centre of `rect`; ink is theme button text colour (or theme `text` ink
///   under `@bui.BK_WS_FLAT`).
///
/// Ignores `text`, `text2`, `align`, `text_rect`, `color` and `aux`.
pub const WIDGET_ARROW : Int = @bui.BK_WIDGET_ARROW

///|
/// `@bui.BK_WIDGET_BOX` (`22`): box backdrop (`wcol_box`).
///
/// Calls C `bk_widget_box(&bk_theme.box, &r, corners, NULL)` — draws Blender's
/// panel/group box background with `rect` and `corners`. Ignores `state`,
/// `align`, `value`, `color`, `aux`, `text`, `text2` and `text_rect`.
pub const WIDGET_BOX : Int = @bui.BK_WIDGET_BOX

///|
/// `@bui.BK_WS_HOVER` (`1`, `1 << 0`): pointer is hovering the widget.
///
/// Sets `ST_HOVER` in C `ws_state` unless `WS_DISABLED` is also set (disabled
/// suppresses hover in `ws_state`). Used by buttons, toggles, sliders, menus,
/// list items, tabs (`wcol` hover shade/active accent), panel headers,
/// disclosure rows and menu items (`MENU_ITEM` also reads `WS_HOVER` directly).
/// Combine with other `WS_*` bits using `|`, e.g. `WS_HOVER | WS_SELECTED`.
pub const WS_HOVER : Int = @bui.BK_WS_HOVER

///|
/// `@bui.BK_WS_PRESSED` (`2`, `1 << 1`): momentary press state.
///
/// In C `BK_draw_widget` `ws_state` maps BOTH `WS_PRESSED` and `WS_SELECTED`
/// identically to `ST_SELECT` (clearing `ST_HOVER`: `st = (st & ~ST_HOVER) |
/// ST_SELECT`), and `MENU_ITEM` also maps both to `ST_ACTIVE_DEFAULT`. So in
/// immediate `draw_widget` drawing `WS_PRESSED` produces the same active /
/// pressed-selected theme look as `WS_SELECTED` (Blender's `ST_SELECT` shade
/// is its pressed look). Prefer `WS_SELECTED` for persistent toggles/tabs and
/// `WS_PRESSED` for momentary buttons for clarity.
pub const WS_PRESSED : Int = @bui.BK_WS_PRESSED

///|
/// `@bui.BK_WS_SELECTED` (`4`, `1 << 2`): selected / toggled-on / current state.
///
/// Sets `ST_SELECT` in C `ws_state` (and clears `ST_HOVER`): toggles a toggle
/// button on, draws a checkbox checkmark, fills a radio dot, selects a list
/// item or tab, highlights a menu button, and (like `WS_PRESSED`) sets
/// `ST_ACTIVE_DEFAULT` on menu items. `PULLDOWN` maps `ST_SELECT` to hover
/// shading on its button; `SWATCH` explicitly masks `ST_SELECT` out; `LABEL`,
/// `SEPARATOR`, `BOX`, `MENU_BACK`, `TOOLTIP_BACK` ignore it.
pub const WS_SELECTED : Int = @bui.BK_WS_SELECTED

///|
/// `@bui.BK_WS_DISABLED` (`8`, `1 << 3`): widget is disabled (non-interactive).
///
/// Sets `ST_DISABLED` (and prevents `WS_HOVER` from setting `ST_HOVER` in
/// `ws_state`) and marks `enabled` false in C: dims label text ink by halving
/// alpha (`CHECKBOX`, `RADIO`, `TAB`, `LIST_ITEM`, `DISCLOSURE`, theme label),
/// uses disabled `wcol` colours for buttons/fields/progress/separators, and
/// dims panel header titles and arrows. Purely visual here — input gating is
/// the host's job since `draw_widget` handles no events.
pub const WS_DISABLED : Int = @bui.BK_WS_DISABLED

///|
/// `@bui.BK_WS_EDITING` (`16`, `1 << 4`): text field / number being typed.
///
/// Not part of `ws_state` mapping — tested directly via `ws & BK_WS_EDITING`
/// by only three widget kinds:
/// - `WIDGET_TEXT`: sets state to `ST_SELECT | ST_TEXT_INPUT` (editing
///   text-field look) and still draws `text` left-aligned.
/// - `WIDGET_NUMBER` and `WIDGET_SLIDER`: draws only an active text-field
///   backdrop (`wcol_textfield`, `bk_widget_textbut` with `corners`) and
///   returns without drawing `text`, `text2` or the slider fill — the host
///   toolkit is expected to draw its own editing string over it.
///
/// Ignored by all other `WIDGET_*` kinds.
pub const WS_EDITING : Int = @bui.BK_WS_EDITING

///|
/// `@bui.BK_WS_HOVER_LEFT` (`32`, `1 << 5`): pointer over left step arrow.
///
/// Sets `ST_HOVER_LEFT` in C `ws_state`, which C consumes only inside
/// `bk_widget_numbut` — i.e. `WIDGET_NUMBER` (highlights the left decrement
/// step zone with theme active colour, lines `745`–`747` of `kit_draw.c`).
/// Has no visual effect on `WIDGET_SLIDER` or other widget kinds.
pub const WS_HOVER_LEFT : Int = @bui.BK_WS_HOVER_LEFT

///|
/// `@bui.BK_WS_HOVER_RIGHT` (`64`, `1 << 6`): pointer over right step arrow.
///
/// Sets `ST_HOVER_RIGHT` in C `ws_state`, consumed only by `bk_widget_numbut`
/// (`WIDGET_NUMBER` — highlights the right increment step zone with theme
/// active colour). Suppresses the middle value zone's default accent tint
/// while either left or right zone is hovered (`!(state & (ST_HOVER_LEFT |
/// ST_HOVER_RIGHT))` in C). No effect on `WIDGET_SLIDER`.
pub const WS_HOVER_RIGHT : Int = @bui.BK_WS_HOVER_RIGHT

///|
/// `@bui.BK_WS_MIXED` (`128`, `1 << 7`): indeterminate checkbox state.
///
/// Sets `ST_INDETERMINATE` in C `ws_state`. On `WIDGET_CHECKBOX` draws a
/// horizontal dash (`shape_preset_trias_from_rect_dash`) instead of a
/// checkmark — so `WS_MIXED` overrides the checkmark even if `WS_SELECTED` is
/// also set — and blends option inner colour 75% toward `inner_sel`. Ignored
/// by `WIDGET_RADIO` (radio only tests `ST_SELECT`).
///
/// Two more `BK_WS_*` bits exist in C but are NOT re-exported as `@kit`
/// constants (pass them via `@bui`): `@bui.BK_WS_FLAT` (`256`, `1 << 8`) and
/// `@bui.BK_WS_OPEN` (`512`, `1 << 9`) — see `WidgetDraw.state`.
pub const WS_MIXED : Int = @bui.BK_WS_MIXED
