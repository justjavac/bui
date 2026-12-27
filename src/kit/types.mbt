// Shared value types for @kit.

///|
/// An RGBA colour value with straight (unpremultiplied) alpha and channels in
/// `0.0..1.0` (not `0..255`): `0.0` is none and `1.0` is full. `r`, `g`, `b` are
/// colour intensities independent of `a` (`a = 0.0` fully transparent, `a = 1.0`
/// opaque); alpha is not multiplied into `r`, `g`, `b`.
///
/// This is a `pub(all)` value struct with public fields, so `{ r: ..., g: ..., b: ..., a: ... }`
/// literals work; prefer `Rgba::new` or `Rgba::rgb` for clarity. Constructors and
/// channel methods do not clamp `r`, `g`, `b` on storage (only `a` helpers clamp
/// alpha), while `to_hex` and C raster/theme entry points clamp when encoding.
///
/// Premultiplication for blending is done by the C raster functions that consume
/// these colours, not by `Rgba` or `to_floats`; pixel buffers read back with
/// `Raster::pixels()` are stored as premultiplied `0xAARRGGBB` when alpha is kept.
///
/// Example:
/// ```mbt nocheck
/// let base = Rgba::rgb(0.2, 0.4, 0.8)
/// let faded = base.opacity(0.5)
/// let quarter = base.with_alpha(0.25)
/// let mixed = faded.mix(Rgba::rgb(1.0, 1.0, 1.0), 0.5)
/// let hex_tag = mixed.to_hex(alpha=true)
/// let _ = (quarter.a, hex_tag)
/// ```
pub(all) struct Rgba {
  /// Red intensity in `0.0..1.0` (straight, not multiplied by `a`).
  r : Double
  /// Green intensity in `0.0..1.0` (straight, not multiplied by `a`).
  g : Double
  /// Blue intensity in `0.0..1.0` (straight, not multiplied by `a`).
  b : Double
  /// Straight (unpremultiplied) opacity in `0.0..1.0` (`0.0` fully transparent, `1.0` opaque).
  a : Double
}

///|
/// Builds an `Rgba` from `(r, g, b, a)` straight (unpremultiplied) channels in
/// `0.0..1.0`. Values are stored verbatim without clamping; pass values in
/// `0.0..1.0` unless you intend to clamp later (for example via `to_hex`).
pub fn Rgba::new(r : Double, g : Double, b : Double, a : Double) -> Rgba {
  { r, g, b, a }
}

///|
/// Builds an opaque `Rgba` from `(r, g, b)` channels in `0.0..1.0` with
/// `a = 1.0`. Channels are stored verbatim without clamping.
pub fn Rgba::rgb(r : Double, g : Double, b : Double) -> Rgba {
  { r, g, b, a: 1.0 }
}

///|
fn rgba_hex_nibble(c : Char) -> Int? {
  let code = c.to_int()
  if code >= 48 && code <= 57 {
    Some(code - 48)
  } else if code >= 97 && code <= 102 {
    Some(code - 87)
  } else if code >= 65 && code <= 70 {
    Some(code - 55)
  } else {
    None
  }
}

///|
/// Parses a hex colour string in `#rgb`, `#rgba`, `#rrggbb` or `#rrggbbaa` form;
/// the leading `#` is optional and hex digits are case-insensitive (`0-9`,
/// `a-f`, `A-F`).
///
/// - 3- and 4-digit forms expand each nibble `h` to byte `0xhh` (`h * 17`).
/// - Alpha defaults to `1.0` (opaque) for the 3- and 6-digit forms.
/// - Each byte `b` is converted to `Double` via integer arithmetic
///   `floor(b * 10000 / 255) / 10000.0` (4-decimal-place truncation, within
///   `0.0001` below the exact `b / 255`), so `Rgba::hex` -> `to_hex` recovers
///   the exact input bytes.
///
/// Returns `None` for any other length (including leading/trailing whitespace,
/// which is not trimmed) or non-hex characters (such as `"#12"`, `"#gggggg"`,
/// or `" #fff"`).
///
/// Example:
/// ```mbt nocheck
/// let c1 = Rgba::hex("#f80").unwrap()
/// let c2 = Rgba::hex("f8a8").unwrap()
/// let c3 = Rgba::hex("#89b4fa80").unwrap()
/// let bad = Rgba::hex("#12")
/// let hex_rgb = c1.to_hex()
/// let hex_rgba = c2.to_hex(alpha=true)
/// let floats : FixedArray[Float] = c3.to_floats()
/// let _ = (hex_rgb, hex_rgba, floats[3], bad)
/// ```
pub fn Rgba::hex(text : String) -> Rgba? {
  let chars = text.to_array()
  let n = chars.length()
  let start = if n > 0 && chars[0] == '#' { 1 } else { 0 }
  let len = n - start
  if len != 3 && len != 4 && len != 6 && len != 8 {
    return None
  }
  let vals : Array[Int] = []
  for i = 0; i < len; i = i + 1 {
    match rgba_hex_nibble(chars[start + i]) {
      Some(v) => vals.push(v)
      None => return None
    }
  }
  let byte = fn(hi : Int, lo : Int) -> Double {
    ((hi * 16 + lo) * 10000 / 255).to_double() / 10000.0
  }
  if len == 3 || len == 4 {
    let a = if len == 4 { byte(vals[3], vals[3]) } else { 1.0 }
    Some(
      Rgba::new(
        byte(vals[0], vals[0]),
        byte(vals[1], vals[1]),
        byte(vals[2], vals[2]),
        a,
      ),
    )
  } else {
    let a = if len == 8 { byte(vals[6], vals[7]) } else { 1.0 }
    Some(
      Rgba::new(
        byte(vals[0], vals[1]),
        byte(vals[2], vals[3]),
        byte(vals[4], vals[5]),
        a,
      ),
    )
  }
}

///|
/// Returns the colour as a freshly allocated 4-element `FixedArray[Float]` in
/// `[r, g, b, a]` order (`Float::from_double` of each `Double` channel). This is
/// the exact layout C `const float rgba[4]` parameters expect (used by
/// `theme_set_color`, raster fills, etc.). Alpha is straight/unpremultiplied:
/// `r`, `g`, `b` are not multiplied by `a` here, and mutating the returned
/// array does not affect this `Rgba`.
pub fn Rgba::to_floats(self : Rgba) -> FixedArray[Float] {
  let out : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  out[0] = Float::from_double(self.r)
  out[1] = Float::from_double(self.g)
  out[2] = Float::from_double(self.b)
  out[3] = Float::from_double(self.a)
  out
}

fn rgba_clamp01(v : Double) -> Double {
  if v < 0.0 {
    0.0
  } else if v > 1.0 {
    1.0
  } else {
    v
  }
}

///|
fn rgba_hex_byte(sb : StringBuilder, v : Double) -> Unit {
  let n0 = (v * 255.0 + 0.5).to_int()
  let n = if n0 < 0 { 0 } else if n0 > 255 { 255 } else { n0 }
  let digits = "0123456789abcdef".to_array()
  sb.write_char(digits[n / 16])
  sb.write_char(digits[n % 16])
}

///|
/// Returns this colour with its alpha replaced by `a`, clamped to `0.0..1.0`.
/// The `r`, `g`, `b` channels are unchanged (still straight/unpremultiplied,
/// never multiplied by the new alpha). For example,
/// `Rgba::rgb(0.2, 0.5, 1.0).with_alpha(0.5)` gives `(0.2, 0.5, 1.0, 0.5)`.
pub fn Rgba::with_alpha(self : Rgba, a : Double) -> Rgba {
  Rgba::new(self.r, self.g, self.b, rgba_clamp01(a))
}

///|
/// Returns this colour with its alpha multiplied by `factor` (`a * factor`,
/// result clamped to `0.0..1.0`; `r`, `g`, `b` unchanged). Useful for
/// hover/disabled fades that scale an existing colour's alpha relatively
/// (e.g. `color.opacity(0.6)`) instead of overwriting alpha outright.
pub fn Rgba::opacity(self : Rgba, factor : Double) -> Rgba {
  Rgba::new(self.r, self.g, self.b, rgba_clamp01(self.a * factor))
}

///|
/// Linearly interpolates all four straight (unpremultiplied) channels from
/// `self` at `t = 0.0` to `other` at `t = 1.0`, with `t` clamped to `0.0..1.0`.
/// Channels are blended independently in straight RGBA space (not in
/// premultiplied space, and not gamma-corrected); the result stays straight.
pub fn Rgba::mix(self : Rgba, other : Rgba, t : Double) -> Rgba {
  let u = rgba_clamp01(t)
  Rgba::new(
    self.r + (other.r - self.r) * u,
    self.g + (other.g - self.g) * u,
    self.b + (other.b - self.b) * u,
    self.a + (other.a - self.a) * u,
  )
}

///|
/// Formats as a lowercase hex colour string `#rrggbb`, or `#rrggbbaa` when
/// `alpha` is `true` (`alpha` defaults to `false`). Each channel is clamped to
/// `0.0..1.0` and rounded to the nearest byte (`floor(c * 255.0 + 0.5)`), so
/// strings parsed by `Rgba::hex` round-trip byte-exactly and arbitrary colours
/// round-trip within half a byte (`0.5 / 255`, about `0.002`).
pub fn Rgba::to_hex(self : Rgba, alpha? : Bool) -> String {
  let sb = StringBuilder()
  sb.write_char('#')
  rgba_hex_byte(sb, self.r)
  rgba_hex_byte(sb, self.g)
  rgba_hex_byte(sb, self.b)
  if alpha.unwrap_or(false) {
    rgba_hex_byte(sb, self.a)
  }
  sb.to_string()
}

///|
fn rgba_from_floats(a : FixedArray[Float]) -> Rgba {
  Rgba::new(a[0].to_double(), a[1].to_double(), a[2].to_double(), a[3].to_double())
}

///|
/// An integer rectangle in window/raster pixels with a top-left origin
/// (`x` increases rightward, `y` increases downward). Geometry is half-open:
/// a non-empty `Rect` covers `[x, x + w) x [y, y + h)`, so right and bottom
/// edges (`x + w`, `y + h`) belong to the adjacent rectangle and touching
/// edges do not overlap. A rectangle with `w <= 0` or `h <= 0` is empty and
/// contains no points.
///
/// This is a `pub(all)` value struct with public fields; methods such as
/// `contains`, `intersect`, `union`, `inset` and `offset` never mutate `self`
/// but return a new `Rect` (or `None`). For sub-pixel boxes see `RectF`
/// (`Rect::to_float`).
///
/// Example:
/// ```mbt nocheck
/// let a = Rect::new(0, 0, 100, 50)
/// let b = Rect::new(80, 20, 60, 40)
/// let overlap = a.intersect(b)
/// let merged = a.union(b)
/// let inner = a.inset(4)
/// let touch_target = a.inflated(6, dy=2)
/// let moved = inner.offset(10, 20)
/// let local = a.to_local()
/// let (cx, cy) = a.center()
/// let right_edge_inside = a.contains(100.0, 10.0)
/// let area = match overlap {
///   Some(r) => r.w * r.h
///   None => 0
/// }
/// let _ = (merged, touch_target, moved, local)
/// let _ = (cx, cy, right_edge_inside, area)
/// ```
pub(all) struct Rect {
  /// Left edge x coordinate in window/raster pixels (inclusive; part of `[x, x + w)`).
  x : Int
  /// Top edge y coordinate in window/raster pixels (inclusive; part of `[y, y + h)`).
  y : Int
  /// Width in pixels; `w <= 0` makes the rectangle empty. Covered span is `[x, x + w)`.
  w : Int
  /// Height in pixels; `h <= 0` makes the rectangle empty. Covered span is `[y, y + h)`.
  h : Int
}

///|
/// Builds a `Rect` with top-left corner at `(x, y)` and size `(w, h)` in
/// pixels. `x`/`y` may be negative (off-screen coordinates are allowed) and
/// `w`/`h` are stored verbatim (`w <= 0` or `h <= 0` yields an empty rectangle
/// for `is_empty`/`contains`/`intersect`/`union`).
pub fn Rect::new(x : Int, y : Int, w : Int, h : Int) -> Rect {
  { x, y, w, h }
}

///|
/// Returns `true` when width or height is non-positive (`w <= 0 || h <= 0`).
/// Empty rectangles contain no points and never intersect with positive area.
pub fn Rect::is_empty(self : Rect) -> Bool {
  self.w <= 0 || self.h <= 0
}

///|
/// Half-open point containment `[x, x + w) x [y, y + h)` in pixels: a point is
/// inside iff `w > 0`, `h > 0`, `x <= px < x + w` and `y <= py < y + h` (here
/// `x`/`y` parameters are the tested point coordinates). The right and bottom
/// edges belong to the adjacent rectangle, so tiled button/hit boxes never both
/// claim a boundary point. Empty rectangles contain no points. Parameters are
/// `Double` so fractional pointer positions work without rounding.
pub fn Rect::contains(self : Rect, x : Double, y : Double) -> Bool {
  !self.is_empty() &&
  x >= self.x.to_double() &&
  x < (self.x + self.w).to_double() &&
  y >= self.y.to_double() &&
  y < (self.y + self.h).to_double()
}

///|
/// Returns `true` when `other` is non-empty (`w > 0` and `h > 0`) and lies
/// entirely inside this rectangle (`other` left/top `>= self` left/top and
/// `other` right/bottom `<= self` right/bottom, so edge-aligned containment
/// holds). Returns `false` when `other` is empty, even if `other` sits inside
/// this rectangle.
pub fn Rect::contains_rect(self : Rect, other : Rect) -> Bool {
  !other.is_empty() &&
  other.x >= self.x &&
  other.y >= self.y &&
  other.x + other.w <= self.x + self.w &&
  other.y + other.h <= self.y + self.h
}

///|
/// Returns a new rectangle translated by `(dx, dy)` pixels (negative values
/// move left/up), keeping width and height unchanged (including emptiness).
/// Takes `Int32` pixel offsets.
pub fn Rect::offset(self : Rect, dx : Int32, dy : Int32) -> Rect {
  { x: self.x + dx, y: self.y + dy, w: self.w, h: self.h, }
}

///|
/// Returns the same size at node-local origin `(0, 0)` (`{ x: 0, y: 0, w, h }`).
/// Useful for local layout or `HitStack` rects built from a `CustomClass.draw`
/// `rect`, whose `x`/`y` carry the node's window/raster position rather than
/// `(0, 0)`. Remember to add `self.x`/`self.y` back before passing coordinates
/// to `Raster` drawing calls, which also use window/raster coordinates.
pub fn Rect::to_local(self : Rect) -> Rect {
  { x: 0, y: 0, w: self.w, h: self.h, }
}

///|
/// Converts this integer `Rect` to a fractional `RectF` by exact `Double`
/// conversion of `x`, `y`, `w` and `h` (for layout, hit-testing and
/// `ScrollMetrics` math that takes `RectF`).
pub fn Rect::to_float(self : Rect) -> RectF {
  {
    x: self.x.to_double(),
    y: self.y.to_double(),
    w: self.w.to_double(),
    h: self.h.to_double(),
  }
}

///|
/// Returns a new rectangle symmetrically shrunk on all four sides by `dx`
/// pixels horizontally and `dy` pixels vertically (`dy` defaults to `dx`).
/// Width and height are clamped to `>= 0`; when clamped, the rectangle's center
/// stays fixed (`x`/`y` adjusted by `(w - cw) / 2` with integer division, so an
/// odd shrink difference rounds down by half a pixel). Negative `dx`/`dy`
/// expand instead (`inset(-n)` equals `inflated(n)`).
pub fn Rect::inset(self : Rect, dx : Int32, dy? : Int32) -> Rect {
  let dyy = dy.unwrap_or(dx)
  let w0 = self.w - 2 * dx
  let h0 = self.h - 2 * dyy
  let cw = if w0 < 0 { 0 } else { w0 }
  let ch = if h0 < 0 { 0 } else { h0 }
  {
    x: self.x + (self.w - cw) / 2,
    y: self.y + (self.h - ch) / 2,
    w: cw,
    h: ch,
  }
}

///|
/// Returns a new rectangle symmetrically expanded on all four sides by `dx`
/// pixels horizontally and `dy` pixels vertically (`dy` defaults to `dx`),
/// keeping its center (up to integer division on odd differences). Handy for
/// enlarging hit targets around small switches/checkboxes. Width and height
/// are clamped to `>= 0`, so large negative arguments shrink down to an empty
/// (`w = 0` and/or `h = 0`) rectangle rather than a negative size
/// (`inflated(-n)` equals `inset(n)`).
pub fn Rect::inflated(self : Rect, dx : Int32, dy? : Int32) -> Rect {
  let dyy = dy.unwrap_or(dx)
  let w0 = self.w + 2 * dx
  let h0 = self.h + 2 * dyy
  let cw = if w0 < 0 { 0 } else { w0 }
  let ch = if h0 < 0 { 0 } else { h0 }
  {
    x: self.x + (self.w - cw) / 2,
    y: self.y + (self.h - ch) / 2,
    w: cw,
    h: ch,
  }
}

///|
/// Returns the overlap rectangle of two rectangles, or `None` when they do
/// not overlap with positive area. Touching edges/corners alone give `None`
/// (`w <= 0 || h <= 0`), and `None` is also returned if either input is empty.
/// The returned `Some(r)` always has `r.w > 0` and `r.h > 0` and satisfies
/// `contains_rect` on both inputs.
pub fn Rect::intersect(self : Rect, other : Rect) -> Rect? {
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
  if w <= 0 || h <= 0 {
    None
  } else {
    Some({ x: nx, y: ny, w, h, })
  }
}

///|
/// Returns the smallest axis-aligned rectangle containing both non-empty
/// rectangles (bounding box). An empty input (`is_empty()`, i.e. `w <= 0` or
/// `h <= 0`) is ignored and the other rectangle is returned verbatim; if both
/// are empty, `other` is returned.
pub fn Rect::union(self : Rect, other : Rect) -> Rect {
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
/// Returns the center point `(cx, cy)` of the rectangle in the same coordinate
/// space as `x`/`y`, as fractional `Double` coordinates (`x + w/2.0`,
/// `y + h/2.0`, so odd pixel widths/heights give exact `.5` centers). Does not
/// require a non-empty rectangle.
pub fn Rect::center(self : Rect) -> (Double, Double) {
  (
    self.x.to_double() + self.w.to_double() * 0.5,
    self.y.to_double() + self.h.to_double() * 0.5,
  )
}

///|
/// A width/height size pair in pixels (`w` width, `h` height; not a position
/// or bounds box — there is no `x`/`y` origin). `pub(all)` value struct with
/// public fields; construct with `Size::new(w, h)` or `{ w: ..., h: ... }`.
/// Used for natural sizes (such as `CustomClass::new(natural=...)`), node
/// natural sizes and image/widget dimensions.
pub(all) struct Size {
  /// Width in pixels (for `CustomClass` natural size, `<= 0` selects the kit
  /// default of `8` widget units).
  w : Int
  /// Height in pixels (for `CustomClass` natural size, `<= 0` selects the kit
  /// default of `8` widget units).
  h : Int
}

///|
/// Builds a `Size` of `w` x `h` pixels. Values are stored verbatim without
/// clamping; callers that interpret `w`/`h` as dimensions decide how to treat
/// non-positive values.
pub fn Size::new(w : Int, h : Int) -> Size {
  { w, h }
}

///|
/// Shift key modifier bit (`BK_SHIFT`, value `1`).
///
/// The `MOD_*` constants are bit flags for modifier/button state `Int` masks
/// used by `Context` input calls (`press`, `motion`, `key`, `wheel`),
/// `CustomEvent.mods`, `Event` key payloads and `ShortcutMap`. Combine flags
/// with bitwise OR (`|`), test a single flag with `(mods & MOD_SHIFT) != 0`,
/// and test a required combination with `(mods & mask) == mask`.
///
/// Values: `MOD_SHIFT = 1`, `MOD_CTRL = 2`, `MOD_ALT = 4`, `MOD_BUTTON1 = 8`
/// (left button held), `MOD_BUTTON2 = 16` (middle button held), `MOD_BUTTON3 = 32`
/// (right button held), `MOD_FROM_TOUCH = 64` (kit-set touch-origin marker).
///
/// Example:
/// ```mbt nocheck
/// let mods = MOD_CTRL | MOD_SHIFT
/// let is_chord = (mods & MOD_CTRL) != 0 && (mods & MOD_ALT) == 0
/// let with_button = mods | MOD_BUTTON1
/// let _ = (is_chord, with_button)
/// ```
pub const MOD_SHIFT : Int = 1

///|
/// Ctrl key modifier bit (`BK_CTRL`, value `2`). Combine with other `MOD_*`
/// bits using `|` (e.g. `MOD_CTRL | MOD_SHIFT` = `3`); do not confuse with key
/// text (`"ctrl"` is a shortcut modifier name in `shortcut_normalize`, `2` is
/// the runtime modifier mask bit). Mask out button/touch bits with
/// `mods & (MOD_SHIFT | MOD_CTRL | MOD_ALT)` when matching keyboard chords.
pub const MOD_CTRL : Int = 2

///|
/// Alt (Option on macOS) key modifier bit (`BK_ALT`, value `4`). Combine with
/// other `MOD_*` flags via `|`. In `shortcut_normalize` combo strings this
/// corresponds to the `"alt"` or `"option"` modifier token (`"alt+..."`).
pub const MOD_ALT : Int = 4

///|
/// Left mouse button held/pressed bit (`BK_BUTTON1`, value `8`). Present in
/// pointer-event modifier masks (such as `CustomEvent.mods` or the `mods`
/// argument to `Context::press`/`motion`); combine with keyboard modifier
/// bits using `|` and test with `(mods & MOD_BUTTON1) != 0`.
pub const MOD_BUTTON1 : Int = 8

///|
/// Middle mouse button held/pressed bit (`BK_BUTTON2`, value `16`). Combine
/// with other modifier/button flags using `|`. Also passed to `Context::press`/
/// `button` style APIs or `CustomEvent.mods` where button state is reported.
pub const MOD_BUTTON2 : Int = 16

///|
/// Right mouse button held/pressed bit (`BK_BUTTON3`, value `32`). Combine
/// with other modifier/button flags using `|`. Right-click context menus in
/// kit read this bit in pointer modifier masks.
pub const MOD_BUTTON3 : Int = 32

///|
/// Touch-origin marker bit (`BK_FROM_TOUCH`, value `64`): set by the kit on
/// pointer, wheel/gesture or key events that it synthesized from touch screen
/// contacts (for example `TouchMode::Pointer` drags or touch-tap clicks).
/// Hosts never pass `MOD_FROM_TOUCH` in input `mods` arguments — kit ORs it in
/// itself. `ShortcutMap::match_key` ignores bits outside
/// `MOD_SHIFT | MOD_CTRL | MOD_ALT`, so this bit does not affect shortcut
/// matching; `Event::from_touch()` checks it for you.
pub const MOD_FROM_TOUCH : Int = 64

///|
/// Mouse pointer cursor shape (`BK_CURSOR_*` values `0..12`), requested
/// through the host's `set_cursor` callback or per custom node via
/// `custom_set_cursor` (and readable back via `Context::cursor()`). Pure
/// value enum; convert to the C integer with `Cursor::to_int()`. `Cursor`
/// does not derive `Eq` — use `match` or compare `.to_int()` if needed.
pub(all) enum Cursor {
  /// Default arrow pointer (`BK_CURSOR_DEFAULT`, value `0`). Also the fallback
  /// result of `Cursor::from_int` for `0` and any unrecognized integer.
  Arrow
  /// Horizontal (left/right) resize arrows (`BK_CURSOR_EW`, value `1`): used
  /// over number fields in Blender and along vertical split edges.
  HResize
  /// Vertical (up/down) resize arrow (`BK_CURSOR_NS`, value `2`): for
  /// horizontal split borders and row height resizers.
  VResize
  /// Text insertion I-beam (`BK_CURSOR_TEXT`, value `3`): over editable text
  /// fields and text areas.
  IBeam
  /// Crosshair precision cursor (`BK_CURSOR_CROSSHAIR`, value `4`): eyedroppers
  /// and color/sampling areas.
  Crosshair
  /// Hand cursor (`BK_CURSOR_HAND`, value `5`): clickable links, draggable
  /// handles or pressable canvas affordances.
  Hand
  /// Four-way move cursor (`BK_CURSOR_MOVE`, value `6`): panel grips, window
  /// or item move drags.
  Move
  /// Hidden cursor (`BK_CURSOR_NONE`, value `7`): cursor hidden on screen,
  /// intended for continuous grab while scrubbing values (the host hides the
  /// pointer and may warp it back so relative motion continues).
  Hidden
  /// NE-SW diagonal resize cursor (`BK_CURSOR_NESW`, value `8`): bottom-left /
  /// top-right diagonal corner resize handles.
  ResizeNESW
  /// NW-SE diagonal resize cursor (`BK_CURSOR_NWSE`, value `9`): top-left /
  /// bottom-right diagonal corner resize handles.
  ResizeNWSE
  /// Not-allowed (forbidden/prohibition) cursor (`BK_CURSOR_NOT_ALLOWED`,
  /// value `10`): disabled targets, rejected drops or invalid actions.
  NotAllowed
  /// Busy / wait cursor (`BK_CURSOR_WAIT`, value `11`): blocking operation in
  /// progress; pointer is a wait spinner/hourglass.
  Wait
  /// Background progress cursor (`BK_CURSOR_PROGRESS`, value `12`): work is
  /// busy in the background while the UI stays interactive (`BUI_kit.h`
  /// comment: "busy in the background, still interactive").
  Progress
}

///|
/// Returns the C `BK_CURSOR_*` integer of this cursor shape: `Arrow` = `0`
/// (`BK_CURSOR_DEFAULT`), `HResize` = `1` .. `Progress` = `12`, matching the
/// C `BK_CURSOR_*` enum order one-to-one. Pass this integer to `@bui` cursor
/// APIs or `Context` host callbacks (or use `custom_set_cursor(node, cursor)`
/// which calls `.to_int()` for you).
pub fn Cursor::to_int(self : Cursor) -> Int {
  match self {
    Arrow => 0
    HResize => 1
    VResize => 2
    IBeam => 3
    Crosshair => 4
    Hand => 5
    Move => 6
    Hidden => 7
    ResizeNESW => 8
    ResizeNWSE => 9
    NotAllowed => 10
    Wait => 11
    Progress => 12
  }
}

///|
/// Decodes a C `BK_CURSOR_*` integer into `Cursor`: `1..12` map to the matching
/// shapes (`1` `HResize` .. `12` `Progress`), while `0` (`BK_CURSOR_DEFAULT`)
/// and every unknown/out-of-range value (negative or `> 12`) map to `Arrow`.
/// Round-trips every variant shape: `Cursor::from_int(c.to_int())` returns
/// `c`'s shape for every `c` (`Arrow` has `to_int() == 0` and `from_int(0)` is
/// also `Arrow`).
pub fn Cursor::from_int(v : Int) -> Cursor {
  match v {
    1 => HResize
    2 => VResize
    3 => IBeam
    4 => Crosshair
    5 => Hand
    6 => Move
    7 => Hidden
    8 => ResizeNESW
    9 => ResizeNWSE
    10 => NotAllowed
    11 => Wait
    12 => Progress
    _ => Arrow
  }
}


///|
/// An integer 2D position `(x, y)` in window/raster pixels with top-left
/// origin (`x` increases right, `y` increases down). Unlike `Rect`, `Pos` has
/// no size/extent and no containment methods. `pub(all)` value struct with
/// public fields; construct with `Pos::new(x, y)` or `{ x: ..., y: ... }`.
pub(all) struct Pos {
  /// X coordinate in window/raster pixels from the left edge (may be negative
  /// for off-screen/relative positions).
  x : Int
  /// Y coordinate in window/raster pixels from the top edge (may be negative).
  y : Int
}

///|
/// Builds a `Pos` at window/raster pixel coordinates `(x, y)` (top-left origin).
/// Values are stored verbatim without clamping to window bounds.
pub fn Pos::new(x : Int, y : Int) -> Pos {
  { x, y }
}

///|
/// How an image or video frame is scaled and fitted into its target box
/// (`BK_FIT_*` values `0..4`, set via `Node::set_image_source` fit parameter
/// or image node properties taking a fit code). Pure value enum; convert with
/// `Fit::to_int()` / `Fit::from_int()`. Does not derive `Eq` — use `match` or
/// compare `to_int()`.
pub(all) enum Fit {
  /// Stretch the image to fill the target box exactly, ignoring its aspect
  /// ratio (`BK_FIT_FILL`, value `0`). The default from `Fit::from_int` for
  /// `0` and unrecognized codes.
  Fill
  /// Scale preserving aspect ratio so the whole image fits INSIDE the box
  /// (`BK_FIT_CONTAIN`, value `1`): never crops, may leave letterbox bars on
  /// sides or top/bottom, and may upscale smaller images.
  Contain
  /// Scale preserving aspect ratio to completely FILL the box (`BK_FIT_COVER`,
  /// value `2`): overflow beyond the box is cropped (centered according to
  /// kit's draw offset rules), so no background bars appear.
  Cover
  /// Draw at the image's intrinsic pixel size without scaling (`BK_FIT_NONE`,
  /// value `3`). Note the variant name is `None` (`Fit::None` when qualified
  /// to distinguish from `Option`'s `None`).
  None
  /// Smaller of `Fit::None` (intrinsic unscaled size) and `Fit::Contain`
  /// (`BK_FIT_SCALE_DOWN`, value `4`): fits inside the box like `Contain` when
  /// the image is too big, but never upscales images already smaller than
  /// the box (draws them at intrinsic size like `Fit::None`).
  ScaleDown
}

///|
/// Returns the C `BK_FIT_*` integer code for this fit mode: `Fill` = `0`
/// (`BK_FIT_FILL`), `Contain` = `1`, `Cover` = `2`, `Fit::None` = `3`
/// (`BK_FIT_NONE`), `ScaleDown` = `4` (`BK_FIT_SCALE_DOWN`).
pub fn Fit::to_int(self : Fit) -> Int {
  match self {
    Fill => 0
    Contain => 1
    Cover => 2
    None => 3
    ScaleDown => 4
  }
}

///|
/// Decodes a C `BK_FIT_*` integer into `Fit`: `1` -> `Contain`, `2` -> `Cover`,
/// `3` -> `Fit::None`, `4` -> `ScaleDown`; `0` (`BK_FIT_FILL`) and every other
/// value (negative or `>= 5`) fall back to `Fill`. Round-trips every variant:
/// `Fit::from_int(f.to_int())` is the same fit mode for every `f` (including
/// `Fit::None` since `3` is handled explicitly).
pub fn Fit::from_int(v : Int) -> Fit {
  match v {
    1 => Contain
    2 => Cover
    3 => None
    4 => ScaleDown
    _ => Fill
  }
}
