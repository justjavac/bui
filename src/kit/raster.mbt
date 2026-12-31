// Offscreen raster target (C: BUI_raster_create / BUI_raster_free /
// BUI_raster_width / BUI_raster_height / BUI_raster_pixels / ...).
//
// The immediate drawing methods (fill_rect, text, image, ...) are added in
// milestone M3; lifecycle and pixels live here from M1 on.

///|
/// An offscreen frame buffer the kit renders into (`BuiRaster`).
///
/// Ownership and lifetime:
/// - `owned` rasters come from `Raster::new(width, height)` (`owned = true`):
///   release them deterministically with `.free()` (returns `true` on first
///   release, `false` afterwards) or let the `@bui` box GC finalizer free them.
/// - `Window::raster()` returns a **borrowed** wrapper (`free()` is a no-op
///   returning `false` — the window owns that raster). After `self.view(src,
///   ...)` rebinds `self` to a view, `self` also becomes non-owning (`free()`
///   returns `false`).
/// - `.raw()` exposes the underlying `@bui.Raster` handle for `@bui` escape
///   hatch calls (e.g. GPU attach functions).
///
/// Coordinate space and pixel layout:
/// - Drawing coordinates and sizes are in pixels with origin `(0, 0)` at the
///   top-left, `x` increasing right and `y` increasing down. Shapes/text/
///   images/meshes take `Double` pixel coordinates narrowed to C `float`;
///   clip/clear/frame rectangles take integer `Int` pixel bounds.
/// - All shape/text colours are `Rgba` with **straight (unpremultiplied)
///   alpha** channels in `0.0..1.0` (`Rgba::to_floats()` passes `[r, g, b, a]`
///   floats to C, which clamps them to `0..1` and premultiplies/blends
///   internally). Drawing respects the current clip and alpha mode
///   (`set_alpha`).
/// - `pixels()` returns `width * height * 4` bytes: native-endian `uint32_t`
///   words of `0x00RRGGBB` by default (alpha byte stays `0`) or premultiplied
///   `0xAARRGGBB` when `set_alpha(true)` is active. On little-endian hosts
///   each 4-byte pixel in memory is `[B, G, R, A]`.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(64, 48).unwrap()
/// r.fill_rect(0.0, 0.0, 64.0, 48.0, Rgba::rgb(0.1, 0.2, 0.3))
/// r.circle(32.0, 24.0, 12.0, 0.0, Rgba::rgb(1.0, 0.5, 0.0))
/// let px = r.pixels().unwrap()
/// let i = (24 * r.width() + 32) * 4
/// ignore((px[i], px[i + 1], px[i + 2], px[i + 3]))
/// let _ = r.free()
/// ```
pub struct Raster {
  priv mut inner : @bui.Raster
  priv mut owned : Bool
}

///|
/// Returns the underlying `@bui.Raster` handle (escape hatch for `@bui` calls
/// such as `@bui.raster_gpu_attach` or custom sink attachment).
///
/// The handle points to the raster currently bound to `self`: after
/// `self.view(...)` or `.free()` it reflects the rebound view handle or a
/// dead handle respectively. Do not free the C raster behind the wrapper's
/// back (`@bui.raster_free(r.raw())`); use `self.free()` so ownership state
/// stays consistent.
pub fn Raster::raw(self : Raster) -> @bui.Raster {
  self.inner
}

///|
/// Creates a new **owned** offscreen software frame buffer of `width` x
/// `height` pixels (`BUI_raster_create`), or returns `None` when allocation
/// fails.
///
/// - `width` and `height` are `Int` pixel dimensions: if either is `<= 0` the
///   wrapper returns `None` immediately without calling C. (Internally C
///   `raster_alloc` also clamps stored dimensions to at least `1` pixel, but
///   `Raster::new` never passes non-positive sizes.)
/// - Initial pixel contents are zeroed (`0` words), alpha keeping is **off**
///   by default (`alpha()` returns `false` — pixels are `0x00RRGGBB` once
///   drawn), the clip rectangle is the full raster, and the initial `damage()`
///   list is empty until the first `end_frame`/`end_frame_region` (the first
///   `end_frame` will report the whole frame because creation sets
///   `full_damage = 1`).
/// - Returns `Some(raster)` with `owned = true` (`is_owned()` on `.raw()`
///   handle is `true`); free with `raster.free()`. GPU acceleration is not
///   attached by this constructor (offscreen rasters draw on CPU unless GPU
///   attached via `@bui`).
///
/// C: `BuiRaster * BUI_raster_create(int width, int height)`
pub fn Raster::new(width : Int, height : Int) -> Raster? {
  if width <= 0 || height <= 0 {
    return None
  }
  match @bui.raster_create(width, height) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Frees an owned raster and releases its pixel/damage buffers (and any GPU
/// device via C `BUI_raster_free`), returning `true` on actual release.
///
/// Returns `false` without doing anything for **borrowed** handles
/// (`self.owned == false`, such as views created by `Raster::view`, or any
/// non-owning `@bui` box) and when `self.inner` is no longer owned (e.g.
/// `.free()` already called). Safe to call multiple times — second call
/// returns `false`. Do not draw on or read `pixels()` of this wrapper after
/// `free()` returned `true` (C handle box pointer is cleared). If `self` was
/// rebound as a view over `src` via `view()`, the view struct storage itself
/// is reclaimed by GC finalization rather than `BUI_raster_free` on shared
/// buffers, and `src` is unaffected.
///
/// C: `void BUI_raster_free(BuiRaster * r)`
pub fn Raster::free(self : Raster) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.raster_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// Returns the current pixel width of the raster's buffer (`BUI_raster_width`,
/// `Int` pixels).
///
/// Equals the `width` passed to `Raster::new` (or the most recent resize in
/// `begin_frame`). For a view created with `Raster::view`, C copies `*src` so
/// `width()` (and `height()`) still report **`src`'s full buffer width**, not
/// the view rectangle's width — the view rectangle is expressed by its clip
/// bounds. Used with `pixels()` to index `(x, y)` as `(y * width() + x) * 4`.
///
/// C: `int BUI_raster_width(const BuiRaster * r)`
pub fn Raster::width(self : Raster) -> Int {
  @bui.raster_width(self.inner)
}

///|
/// Returns the current pixel height of the raster's buffer
/// (`BUI_raster_height`, `Int` pixels).
///
/// Equals the `height` passed to `Raster::new` or set by `begin_frame`. On a
/// view (`Raster::view`) it still returns `src`'s full buffer height because
/// views share `src`'s buffer geometry. Returns `0` only on a null/freed C
/// handle (`mb_raster_ptr` guard in `@bui` C wrapper).
///
/// C: `int BUI_raster_height(const BuiRaster * r)`
pub fn Raster::height(self : Raster) -> Int {
  @bui.raster_height(self.inner)
}

///|
/// Returns a **copy** of the raster's frame pixels as `Bytes` of
/// `width * height * 4` bytes, or `None` if the frame buffer/copy is
/// unavailable or has non-positive dimensions.
///
/// Pixel layout (`BUI_raster_pixels` raw `uint32_t` array `memcpy`-ed into
/// MoonBit `Bytes`):
/// - Top-down row-major order, tight stride `width * 4` bytes per row. Pixel
///   `(x, y)` is at byte offset `(y * width + x) * 4`. As a native-endian
///   `uint32_t` integer each pixel is `0x00RRGGBB` when `alpha()` is `false`
///   (default — the alpha byte is `0`, frame is opaque `RGB32`), or
///   premultiplied `0xAARRGGBB` when `alpha()` is `true` (alpha byte `0..255`
///   and `R, G, B` already multiplied by alpha).
/// - On little-endian machines (x86_64, ARM64 Windows/macOS/Linux) byte order
///   within each 4-byte pixel is `[B, G, R, A]`: `px[i]` is blue, `px[i + 1]`
///   is green, `px[i + 2]` is red, `px[i + 3]` is alpha (`0` when alpha mode
///   is off). Always use `px[i + 3]` for alpha (it is `0`, not `255`, in
///   default `0x00RRGGBB` mode).
/// - On a GPU-backed raster `BUI_raster_pixels` reads the GPU frame back into
///   C staging memory first; this wrapper then copies it. On a view, reads
///   `width() * height()` pixels starting at shared `pix` base (i.e. full
///   `src` frame). Cost is O(width * height) per call — hoist out of
///   per-pixel loops. Returned `Bytes` is independent of the raster's lifetime.
///
/// C: `const uint32_t * BUI_raster_pixels(const BuiRaster * r)`
pub fn Raster::pixels(self : Raster) -> Bytes? {
  @bui.raster_pixels(self.inner)
}

///|
/// Enables (`on = true`) or disables (`on = false`, the default) keeping an
/// alpha channel in the frame (`BUI_raster_set_alpha`).
///
/// - With `on = true`, frames are stored and blended as **premultiplied
///   `0xAARRGGBB`** (alpha byte `0xFF` for opaque primitives, blended alpha
///   for translucent draws; `clear` writes `0` = transparent pixels). Used for
///   transparent native windows (where pixels are premultiplied BGRA/ARGB in
///   the platform window surface).
/// - With `on = false` (default), shape blending leaves the alpha byte `0`
///   and the frame is opaque `0x00RRGGBB` (RGB32 / Win32 `BI_RGB` layout).
/// - Side effect: setting alpha mode sets C `full_damage = 1`, so the next
///   `end_frame` reports the whole frame as damaged. It does **not** clear or
///   rewrite existing pixels' alpha bytes — call `clear` (or redraw the whole
///   frame) after switching so untouched pixels have matching alpha values.
/// - For a GPU-rendered transparent window, call `set_alpha(true)` **before**
///   attaching the GPU renderer so it picks up an alpha surface (32-bit visual
///   / composition swap chain), per `GPU_raster.h`.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(32, 32).unwrap()
/// r.set_alpha(true)
/// ignore(r.alpha())
/// r.clear(0, 0, 32, 32)
/// r.fill_rect(0.0, 0.0, 32.0, 32.0, Rgba::new(1.0, 0.0, 0.0, 0.5))
/// let px = r.pixels().unwrap()
/// let alpha_at_origin = px[3].to_int()
/// ignore(alpha_at_origin)
/// r.set_alpha(false)
/// ignore(r.alpha())
/// let _ = r.free()
/// ```
///
/// C: `void BUI_raster_set_alpha(BuiRaster * r, int on)`
pub fn Raster::set_alpha(self : Raster, on : Bool) -> Unit {
  @bui.raster_set_alpha(self.inner, if on { 1 } else { 0 })
}

///|
/// Returns `true` when this raster keeps alpha (`set_alpha(true)` is in
/// effect, C `BUI_raster_alpha(r) != 0`) and `false` when drawing into an
/// opaque `0x00RRGGBB` frame (default). Pure query; no side effects.
///
/// C: `int BUI_raster_alpha(const BuiRaster * r)`
pub fn Raster::alpha(self : Raster) -> Bool {
  @bui.raster_alpha(self.inner) != 0
}

///|
/// Sets the pixels of integer rectangle `(x, y, w, h)` to all-zero
/// (`0x00000000` — transparent black with both RGB and alpha bytes zero),
/// within the current clip (`BUI_raster_clear`).
///
/// `x, y, w, h` are `Int` pixel coordinates/sizes (`[x, x + w) x [y, y + h)`),
/// intersected by C with the current raster clip and buffer bounds
/// (`clip_box`): parts outside the clip or raster are left untouched, and if
/// `w <= 0` or `h <= 0` nothing is cleared. Works on both software and GPU
/// rasters (`bui_gpu_clear` on GPU rasters) and in views (only clears inside
/// the view's clip). When `alpha()` is `false`, `0` writes `0x00RRGGBB` = black
/// pixels (with zero alpha byte); for an opaque background fill use
/// `fill_rect` with an opaque `Rgba` instead of `clear`.
///
/// C: `void BUI_raster_clear(BuiRaster * r, int x, int y, int w, int h)`
pub fn Raster::clear(self : Raster, x : Int, y : Int, w : Int, h : Int) -> Unit {
  @bui.raster_clear(self.inner, x, y, w, h)
}

///|
/// Forces the next `end_frame` (or `end_frame_region`, which delegates to
/// `end_frame` when `full_damage` is set) to report the **whole frame**
/// `(0, 0, width, height)` as damaged (`BUI_raster_invalidate`).
///
/// Sets C `full_damage = 1` without modifying any pixel data. At the next
/// `end_frame` the damage list becomes a single full-frame rectangle and the
/// `prev` comparison buffer is updated wholesale. Useful after mutating
/// pixels through external means or switching renderers, when partial tile
/// diffing cannot be trusted. `damage()` itself does not change until
/// `end_frame` runs.
///
/// C: `void BUI_raster_invalidate(BuiRaster * r)`
pub fn Raster::invalidate(self : Raster) -> Unit {
  @bui.raster_invalidate(self.inner)
}

///|
/// Returns the damaged rectangles (`Array[Rect]`, each `Rect` with integer
/// pixel fields `x`, `y`, `w`, `h` giving `[x, x+w) x [y, y+h)`) recorded by
/// the most recent `end_frame` or `end_frame_region` (`BUI_raster_damage`).
///
/// - C computes damage by comparing the current frame against the `prev`
///   frame snapshot on **`64 x 32` pixel tiles** (so returned rectangles are
///   unions of changed tiles and may extend beyond exact changed pixels):
///   horizontally adjacent dirty tiles in a tile row are merged into spans
///   and vertically stacked spans with identical `x` and `w` are merged;
///   `end_frame` after `invalidate()`/creation/size change reports one
///   `(0, 0, width, height)` rect (on GPU rasters `end_frame` always reports
///   the whole frame). A frame with no pixel changes after `begin_frame` and
///   `end_frame` reports an empty array `[]`.
/// - **Complete non-destructive snapshot**: `@bui.raster_damage` copies **all**
///   damage rectangles from C `BUI_raster_damage` (its C string/rect buffer
///   grows to fit `damage_len` rather than truncating at 16), so summing the
///   returned rectangles covers every dirty tile of the frame. Calling
///   `damage()` repeatedly without another `end_frame` returns the same list
///   (it does not consume C's damage list).
/// - Results are a fresh MoonBit `Array[Rect]` snapshot, valid after later
///   draws; before any `end_frame`/`end_frame_region` call it is `[]`.
///
/// C: `int BUI_raster_damage(const BuiRaster * r, const int (**r_rects)[4])`
pub fn Raster::damage(self : Raster) -> Array[Rect] {
  let raw = @bui.raster_damage(self.inner)
  let out : Array[Rect] = []
  for i = 0; i < raw.length(); i = i + 1 {
    let (x, y, w, h) = raw[i]
    out.push({ x, y, w, h })
  }
  out
}

// ---- frames and clipping ---------------------------------------------------

///|
/// Starts a raster frame (`BUI_raster_begin_frame`) with target buffer size
/// `width` x `height` pixels (`Int`).
///
/// - Resizing: when `width > 0`, `height > 0` and `(width, height)` differs
///   from the current raster size, C reallocates/reuses pixel and `prev`
///   buffers (zeroes current pixels on size change, sets `full_damage = 1` so
///   the frame diffs as fully damaged, resets clip to the new full raster).
///   Non-positive `width`/`height` skip resizing.
/// - **Always resets the clip rectangle to the full raster bounds** on every
///   call (`raster_reset_clip`) — any clip set before `begin_frame` is cleared.
/// - Does **not** clear or erase existing pixels when the size is unchanged:
///   draw your background (`fill_rect` or `clear`) inside the frame bracket.
/// - Pair every `begin_frame` with `end_frame()` or `end_frame_region(...)` to
///   compute `damage()`. Views should not be driven with frame calls (views
///   are draw-only sub-targets over `src`).
///
/// C: `void BUI_raster_begin_frame(BuiRaster * r, int width, int height)`
pub fn Raster::begin_frame(self : Raster, width : Int, height : Int) -> Unit {
  @bui.raster_begin_frame(self.inner, width, height)
}

///|
/// Ends a frame started with `begin_frame` and computes the `damage()` list
/// against the previous frame snapshot (`BUI_raster_end_frame`).
///
/// On a software raster, if `full_damage` is set (initial creation, size
/// change, `invalidate()` or `set_alpha`) it records one full-frame
/// `(0, 0, width, height)` damage rect and copies `pix` into `prev` wholesale;
/// otherwise it diffs `64 x 32` tiles between `pix` and `prev`, pushes changed
/// tile runs (merging adjacent/vertically stacked runs), copies only those
/// changed spans into `prev`, and leaves `damage` empty when nothing changed.
/// On a GPU raster C records GPU damage and reports the full frame. Calling
/// `end_frame` again without intervening draws and without `begin_frame`
/// overwrites `damage()` with the new diff (typically `[]` since `prev` was
/// already updated).
///
/// C: `void BUI_raster_end_frame(BuiRaster * r)`
pub fn Raster::end_frame(self : Raster) -> Unit {
  @bui.raster_end_frame(self.inner)
}

///|
/// Ends a frame where drawing only changed the given pixel region `(x, y, w,
/// h)` (`BUI_raster_end_frame_region`): diffs `prev` against `pix` only for
/// `64 x 32` tiles touching that region, making partial redraws O(region)
/// rather than O(window).
///
/// - `(x, y, w, h)` are `Int` pixel coordinates/sizes: you are asserting that
///   **nothing outside `(x, y, w, h)` changed** during this frame. Pixels
///   changed outside the region are not copied to `prev` and will not appear
///   in `damage()`, which can leave stale `prev` comparisons for future
///   frames — only pass a region covering all modified pixels (and the clip
///   bounds you drew within).
/// - Falls back to a full `end_frame()` automatically when `full_damage` is
///   set or `w <= 0` / `h <= 0` (C condition `r->full_damage || rw <= 0 || rh
///   <= 0`). Note when falling back with non-positive `w`/`h` but no
///   `full_damage`, full `end_frame` still runs and diffs the whole frame.
/// - On a GPU raster calls `bui_gpu_damage` and pushes `(x, y, w, h)` as the
///   damage rect. Updates `damage()` just like `end_frame()`.
///
/// C: `void BUI_raster_end_frame_region(BuiRaster * r, int x, int y, int w, int h)`
pub fn Raster::end_frame_region(self : Raster, x : Int, y : Int, w : Int, h : Int) -> Unit {
  @bui.raster_end_frame_region(self.inner, x, y, w, h)
}

///|
/// Sets the axis-aligned clip rectangle for subsequent drawing to integer
/// pixel rectangle `(x, y, w, h)` (`BUI_raster_set_clip`).
///
/// - `w <= 0 || h <= 0` **removes** the clip entirely (resets to full raster
///   bounds), matching `GPU_raster.h` and `set_clip_none()`. Otherwise the
///   half-open region `[x, x + w) x [y, y + h)` is used, clamped on each edge
///   to the raster bounds `0..width` and `0..height` (a clip completely
///   outside the raster clamps to an empty range and draws nothing).
/// - **Replaces** (does not intersect with) any previously set clip — to nest
///   clips, compute their intersection yourself with `Rect::intersect` and
///   pass it in, then restore the outer clip afterwards.
/// - Applies to immediate primitives, text, images and meshes drawn after
///   this call (`Raster::mesh` also intersects its `clip?` with this clip).
///   Does not itself draw anything or mark damage. Reset automatically by
///   `begin_frame` and by `set_clip_none()`.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(64, 64).unwrap()
/// r.begin_frame(64, 64)
/// r.fill_rect(0.0, 0.0, 64.0, 64.0, Rgba::rgb(0.0, 0.0, 0.0))
/// r.end_frame()
/// r.begin_frame(64, 64)
/// r.set_clip(8, 8, 16, 16)
/// r.fill_rect(0.0, 0.0, 64.0, 64.0, Rgba::rgb(1.0, 1.0, 1.0))
/// r.set_clip_none()
/// r.end_frame()
/// let dirty : Array[Rect] = r.damage()
/// ignore(dirty.length())
/// let _ = r.free()
/// ```
///
/// C: `void BUI_raster_set_clip(BuiRaster * r, int x, int y, int w, int h)`
pub fn Raster::set_clip(self : Raster, x : Int, y : Int, w : Int, h : Int) -> Unit {
  @bui.raster_set_clip(self.inner, x, y, w, h)
}

///|
/// Removes the clip rectangle so subsequent drawing is only bounded by the
/// full raster rectangle (`0, 0, width(), height()`).
///
/// Implemented as `@bui.raster_set_clip(self.inner, 0, 0, 0, 0)` — C's
/// `BUI_raster_set_clip` treats `w <= 0 || h <= 0` as "reset clip to full
/// raster" (`raster_reset_clip`), hence the `C:` reference to
/// `BUI_raster_set_clip` below. Equivalent to `set_clip(0, 0, 0, 0)` or
/// `set_clip` with any non-positive `w`/`h`. Also happens implicitly at every
/// `begin_frame`.
///
/// C: `void BUI_raster_set_clip(BuiRaster * r, int x, int y, int w, int h)`
pub fn Raster::set_clip_none(self : Raster) -> Unit {
  @bui.raster_set_clip(self.inner, 0, 0, 0, 0)
}

// ---- immediate drawing -----------------------------------------------------

///|
/// Fills an axis-aligned rectangle `(x, y, w, h)` with `color` (`BUI_raster_
/// fill_rect`).
///
/// - `x, y, w, h` are pixel coordinates/sizes in `Double` (converted to C
///   `float`); fractional edges are anti-aliased by analytic pixel coverage.
/// - `color` is `Rgba` with straight-alpha channels `0.0..1.0` (`a` is
///   opacity `0.0..1.0`); C clamps channels to `0..1` and alpha-blends
///   source-over onto existing pixels within the current clip. `color.a <= 0`
///   or non-positive width/height draws nothing.
/// - Respects the raster's alpha mode: on default opaque rasters the alpha
///   byte remains `0`; with `set_alpha(true)` premultiplied alpha is blended
///   and stored.
///
/// C: `void BUI_raster_fill_rect(BuiRaster * r, float x, float y, float w, float h, const float rgba[4])`
pub fn Raster::fill_rect(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  color : Rgba
) -> Unit {
  @bui.raster_fill_rect(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    color.to_floats(),
  )
}

///|
/// Draws a rectangular border (frame outline) of `thickness` pixels inside
/// the box `(x, y, w, h)` in pixel coordinates (`BUI_raster_frame_rect`).
///
/// - All parameters `x, y, w, h, thickness` are `Double` pixel values
///   (`Float` in C); `color` is straight-alpha `Rgba` (`0.0..1.0` channels).
/// - Draws nothing when `thickness <= 0.0`, `w <= 0.0` or `h <= 0.0`. When
///   `thickness * 2 >= w` or `thickness * 2 >= h` the border would fill the
///   whole box, so C delegates to `fill_rect` and fills `(x, y, w, h)`.
/// - The four sides are drawn as **non-overlapping** rectangles (top/bottom
///   full width, left/right only the middle height), so translucent border
///   colours blend exactly once at corners without dark double-blended
///   overlaps. Respects current clip and alpha mode.
///
/// C: `void BUI_raster_frame_rect(BuiRaster * r, float x, float y, float w, float h, float thickness, const float rgba[4])`
pub fn Raster::frame_rect(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  thickness : Double,
  color : Rgba
) -> Unit {
  @bui.raster_frame_rect(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    Float::from_double(thickness),
    color.to_floats(),
  )
}

///|
/// Draws a **filled** rounded rectangle at `(x, y, w, h)` in pixels with
/// corner radius `radius` in pixels (`BUI_raster_round_rect`).
///
/// `x, y, w, h, radius` are `Double` values narrowed to `float`. `radius` is
/// clamped to `0 .. min(w/2, h/2)` in C, and radii `<= 0.25` px draw a plain
/// sharp-cornered rectangle; `w <= 0` or `h <= 0` draws nothing. Fills the
/// interior only with straight-alpha `color` (anti-aliased rounded rim,
/// source-over blend within current clip) — to draw a rounded outline use
/// `round_outline` (border only) or `widget` / `round_box` (fill + outline).
///
/// C: `void BUI_raster_round_rect(BuiRaster * r, float x, float y, float w, float h, float radius, const float rgba[4])`
pub fn Raster::round_rect(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  color : Rgba
) -> Unit {
  @bui.raster_round_rect(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    Float::from_double(radius),
    color.to_floats(),
  )
}

///|
/// Draws a circle centered at `(cx, cy)` pixel coordinates with radius
/// `radius` pixels (`BUI_raster_circle`).
///
/// `cx, cy, radius, line_width` are `Double` pixel values converted to C
/// `float`; `color` is straight-alpha `Rgba` (`0.0..1.0`).
/// - `radius <= 0.0` draws nothing.
/// - `line_width <= 0.0` fills a solid **disc** out to `radius`.
/// - `line_width > 0.0` strokes an anti-aliased **ring** of stroke width
///   `line_width` pixels **centered on the circle of `radius`** (so the ring
///   extends from `radius - line_width/2` to `radius + line_width/2`, i.e.
///   slightly outside `radius` as well as inside — pass a slightly smaller
///   `radius` if you need a ring strictly inside a given outer diameter).
/// Respects current clip and alpha mode.
///
/// C: `void BUI_raster_circle(BuiRaster * r, float cx, float cy, float radius, float line_width, const float rgba[4])`
pub fn Raster::circle(
  self : Raster,
  cx : Double,
  cy : Double,
  radius : Double,
  line_width : Double,
  color : Rgba
) -> Unit {
  @bui.raster_circle(
    self.inner,
    Float::from_double(cx),
    Float::from_double(cy),
    Float::from_double(radius),
    Float::from_double(line_width),
    color.to_floats(),
  )
}

///|
/// Draws a straight line segment from `(x1, y1)` to `(x2, y2)` in pixel
/// coordinates with stroke width `width` pixels (`BUI_raster_line`).
///
/// - All coordinate/width arguments are `Double` pixels (`float` in C);
///   `color` is straight-alpha `Rgba` (`0.0..1.0`).
/// - `width <= 0.0` is replaced by `1.0` px (`width` never draws nothing due
///   to being zero — pass `color` with `a = 0` to draw nothing).
/// - Axis-aligned lines (`y1 == y2` or `x1 == x2`) are drawn as **pixel-exact
///   crisp spans** (integer coordinates address the pixel to the right or
///   below; span thickness extends symmetrically around `y1 - (width - 1)/2`
///   or `x1 - (width - 1)/2`, with minimum span length `1` px so a point
///   segment still paints 1 px). Diagonal segments are anti-aliased capsules
///   between pixel centers. Respects current clip and alpha mode.
///
/// C: `void BUI_raster_line(BuiRaster * r, float x1, float y1, float x2, float y2, float width, const float rgba[4])`
pub fn Raster::line(
  self : Raster,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  width : Double,
  color : Rgba
) -> Unit {
  @bui.raster_line(
    self.inner,
    Float::from_double(x1),
    Float::from_double(y1),
    Float::from_double(x2),
    Float::from_double(y2),
    Float::from_double(width),
    color.to_floats(),
  )
}

///|
/// Draws an axis-aligned ellipse centered at `(cx, cy)` with horizontal and
/// vertical radii `rx` and `ry` in pixels (`BUI_raster_ellipse`).
///
/// - `cx, cy, rx, ry, line_width` are `Double` pixel values converted to
///   `float`; `color` is straight-alpha `Rgba` (`0.0..1.0`).
/// - C takes absolute values of `rx` and `ry` (`fabsf`), and draws nothing if
///   either is `0`. Pass positive radii for clarity (`rx` = half width, `ry` =
///   half height).
/// - `line_width <= 0.0` fills the ellipse interior; `line_width > 0.0`
///   draws a ring stroke of width `line_width` around the ellipse outline.
/// - Nearly circular ellipses (`|rx - ry| < 0.001`) delegate to `circle` for
///   the best ring quality. Respects current clip and alpha mode.
///
/// C: `void BUI_raster_ellipse(BuiRaster * r, float cx, float cy, float rx, float ry, float line_width, const float rgba[4])`
pub fn Raster::ellipse(
  self : Raster,
  cx : Double,
  cy : Double,
  rx : Double,
  ry : Double,
  line_width : Double,
  color : Rgba
) -> Unit {
  @bui.raster_ellipse(
    self.inner,
    Float::from_double(cx),
    Float::from_double(cy),
    Float::from_double(rx),
    Float::from_double(ry),
    Float::from_double(line_width),
    color.to_floats(),
  )
}

///|
fn points_flat(pts : Array[(Double, Double)]) -> FixedArray[Float] {
  let out : FixedArray[Float] = FixedArray::make(pts.length() * 2, 0.0)
  for i = 0; i < pts.length(); i = i + 1 {
    let (x, y) = pts[i]
    out[i * 2] = Float::from_double(x)
    out[i * 2 + 1] = Float::from_double(y)
  }
  out
}

///|
fn colors_flat(colors : Array[Rgba]) -> FixedArray[Float] {
  let out : FixedArray[Float] = FixedArray::make(colors.length() * 4, 0.0)
  for i = 0; i < colors.length(); i = i + 1 {
    let c = colors[i].to_floats()
    out[i * 4] = c[0]
    out[i * 4 + 1] = c[1]
    out[i * 4 + 2] = c[2]
    out[i * 4 + 3] = c[3]
  }
  out
}

///|
/// Draws a **filled** anti-aliased polygon through the `(x, y)` pixel points
/// in `pts` (`Array[(Double, Double)]`, pixel `Double` pairs) using the
/// **even-odd** fill rule (`BUI_raster_polygon`).
///
/// - `pts` coordinates are converted to `float` (`x, y` pairs flattened for
///   C); `color` is straight-alpha `Rgba` (`0.0..1.0`).
/// - The polygon is implicitly closed from the last point back to the first.
///   Fewer than 3 points (`pts.length() < 3`) draws nothing.
/// - Fill rule is **even-odd** (overlapping lobes with two crossings per ray
///   become holes, matching `GPU_raster.h`), with 4x subsample anti-aliasing,
///   source-over alpha blending and current clip / alpha-mode handling. For
///   a polygon outline use `line` segments or a canvas `Polygon` item.
///
/// C: `void BUI_raster_polygon(BuiRaster * r, const float (*points)[2], int n, const float rgba[4])`
pub fn Raster::polygon(self : Raster, pts : Array[(Double, Double)], color : Rgba) -> Unit {
  let flat = points_flat(pts)
  @bui.raster_polygon(self.inner, flat, pts.length(), color.to_floats())
}

///|
/// Draws a filled triangle fan through `pts` around `apex` in `color`
/// (`BUI_raster_triangles` batch, one triangle per consecutive pair).
///
/// - Triangle `i` connects `apex`, `pts[i]` and `pts[i + 1]`, so `pts` is the
///   ordered outer chain (at least 2 points) and is not closed automatically.
///   Fewer than 2 points draws nothing.
/// - Every vertex uses the same straight-alpha `color`; coordinates are raster
///   pixels and respect the current clip and alpha mode.
/// - Triangles are not edge-antialiased (the GPU records them as a batched
///   triangle list rather than a software coverage mask). Use `polygon` when
///   the polygon boundary needs the even-odd anti-aliased mask; a stroked
///   `line` painted over the fan covers the curve edge when desired.
pub fn Raster::triangle_fan(
  self : Raster,
  apex : (Double, Double),
  pts : Array[(Double, Double)],
  color : Rgba
) -> Unit {
  let n = pts.length()
  if n < 2 {
    return
  }
  let tris = n - 1
  let coords : FixedArray[Float] = FixedArray::make(tris * 6, 0.0)
  let colors : FixedArray[Float] = FixedArray::make(tris * 12, 0.0)
  let ax = Float::from_double(apex.0)
  let ay = Float::from_double(apex.1)
  let rgba = color.to_floats()
  for i = 0; i < tris; i = i + 1 {
    let base = i * 6
    coords[base] = ax
    coords[base + 1] = ay
    coords[base + 2] = Float::from_double(pts[i].0)
    coords[base + 3] = Float::from_double(pts[i].1)
    coords[base + 4] = Float::from_double(pts[i + 1].0)
    coords[base + 5] = Float::from_double(pts[i + 1].1)
    let cbase = i * 12
    for k = 0; k < 4; k = k + 1 {
      colors[cbase + k] = rgba[k]
      colors[cbase + 4 + k] = rgba[k]
      colors[cbase + 8 + k] = rgba[k]
    }
  }
  @bui.raster_triangles(self.inner, coords, colors, tris * 3)
}

///|
/// Draws one point marker per `(x, y)` position in `pts`, each in its
/// corresponding colour `colors[i]` (`BUI_raster_points`).
///
/// **Marker shape and size**: C `BUI_raster_points` draws **filled discs
/// (circles)** of radius `max(0.5, size / 2.0)` pixels centered at each
/// `(x, y)` (`BUI_raster_circle(..., rad, 0.0f, col)` — it is a disc, not an
/// axis-aligned square). `size` is the nominal diameter in pixels (`Double`,
/// minimum effective radius `0.5` px, so markers are at least ~1 px across).
///
/// - `pts` is `Array[(Double, Double)]` pixel coordinates; `colors` is
///   `Array[Rgba]` straight-alpha colours, one per point.
/// - Safety guard: draws **nothing** (returns immediately) when `pts` is
///   empty **or** `colors.length() != pts.length()` — lengths must match
///   exactly. Both arrays are borrowed only for the call. Respects current
///   clip and alpha mode.
///
/// C: `void BUI_raster_points(BuiRaster * r, const float (*coords)[2], const float (*colors)[4], int count, float size)`
pub fn Raster::points(
  self : Raster,
  pts : Array[(Double, Double)],
  colors : Array[Rgba],
  size : Double
) -> Unit {
  if pts.length() == 0 || colors.length() != pts.length() {
    return
  }
  @bui.raster_points(
    self.inner,
    points_flat(pts),
    colors_flat(colors),
    pts.length(),
    Float::from_double(size),
  )
}

///|
/// Draws a non-indexed list of triangles from `pts` and `colors`
/// (`BUI_raster_triangles`).
///
/// - Consecutive groups of **3** points in `pts` (`(x, y)` `Double` pixel
///   pairs) form one triangle: `pts[0..3]` is triangle 0, `pts[3..6]` triangle
///   1, etc. Each vertex takes its matching colour from `colors[i]` (same
///   index). Vertex winding order does not matter (C flips negative-area
///   triangles before rasterizing).
/// - Colours are straight-alpha `Rgba` (`0.0..1.0`) interpolated across each
///   triangle (Gouraud shading) and blended source-over onto the raster
///   within current clip and alpha mode. Triangles with zero area are skipped.
/// - Safety guards and C counts: wrapper draws **nothing** if `pts` is empty
///   or `colors.length() != pts.length()`. C iterates triples `i` with
///   `i + 2 < count` where `count = pts.length()`, so 1 or 2 trailing vertices
///   that do not complete a triple are ignored. Buffers borrowed for call.
///   For indexed geometry with texture coordinates use `Raster::mesh` instead.
///
/// C: `void BUI_raster_triangles(BuiRaster * r, const float (*coords)[2], const float (*colors)[4], int count)`
pub fn Raster::triangles(
  self : Raster,
  pts : Array[(Double, Double)],
  colors : Array[Rgba]
) -> Unit {
  if pts.length() == 0 || colors.length() != pts.length() {
    return
  }
  @bui.raster_triangles(self.inner, points_flat(pts), colors_flat(colors), pts.length())
}

///|
/// Fills the rectangle `(x, y, w, h)` in pixels with a **bilinear** gradient
/// interpolated between four corner colours (`BUI_raster_gradient`).
///
/// - `x, y, w, h` are `Double` pixel bounds (`Float` in C). Argument order of
///   the corner colours is positional **`tl, tr, br, bl`** (clockwise from
///   top-left: top-left, top-right, **bottom-right**, bottom-left) — note
///   `br` comes before `bl`. Horizontal interpolation runs between `tl..tr`
///   (top edge) and `bl..br` (bottom edge), then vertically top-to-bottom.
/// - Each corner is a straight-alpha `Rgba` (`0.0..1.0` channels); channels
///   and alpha are interpolated linearly and blended source-over inside the
///   current clip and alpha mode. Non-positive `w`/`h` clips to nothing.
///
/// C: `void BUI_raster_gradient(BuiRaster * r, float x, float y, float w, float h, const float tl[4], const float tr[4], const float br[4], const float bl[4])`
pub fn Raster::gradient(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  tl : Rgba,
  tr : Rgba,
  br : Rgba,
  bl : Rgba
) -> Unit {
  @bui.raster_gradient(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    tl.to_floats(),
    tr.to_floats(),
    br.to_floats(),
    bl.to_floats(),
  )
}

///|
/// Draws a horizontal two-colour gradient capsule (pill / progress-bar fill
/// shape) at `(x, y, w, h)` in pixels from `c0` on the left to `c1` on the
/// right. All four bounds are `Double` pixels, `c0`/`c1` straight `Rgba`.
///
/// Built from two filled end discs plus a middle bilinear gradient so there
/// are no seams between the round caps and the body. When `w <= h` (too narrow
/// for two non-overlapping caps) draws a solid rounded pill of midpoint
/// colour `c0.mix(c1, 0.5)` with corner radius `h * 0.5` instead. Non-positive
/// `w` (`w <= 0.0`) or `h` (`h <= 0.0`) draws nothing.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(140, 24).unwrap()
/// let c0 = Rgba::rgb(0.2, 0.5, 1.0)
/// let c1 = Rgba::rgb(1.0, 0.3, 0.2)
/// r.gradient_pill(10.0, 10.0, 120.0, 6.0, c0, c1)
/// let _ = r.free()
/// ```
pub fn Raster::gradient_pill(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  c0 : Rgba,
  c1 : Rgba
) -> Unit {
  if w <= 0.0 || h <= 0.0 {
    return
  }
  if w <= h {
    self.round_rect(x, y, w, h, h * 0.5, c0.mix(c1, 0.5))
    return
  }
  let rad = h * 0.5
  let cy = y + rad
  self.circle(x + rad, cy, rad, 0.0, c0)
  self.circle(x + w - rad, cy, rad, 0.0, c1)
  self.gradient(x + rad, y, w - h, h, c0, c1, c1, c0)
}

///|
/// Draws a soft black drop shadow (the style used for menus and popups)
/// around a rounded box `(x, y, w, h)` with corner `radius`, fading out over
/// `size` pixels (`BUI_raster_shadow`).
///
/// - All bounds/radius/size/alpha are `Double` values (`float` in C). Bounds
///   `(x, y, w, h)` are in pixels; `radius` is box corner radius in pixels;
///   `size` is the shadow spread/fade distance in pixels (`size <= 0.0` draws
///   nothing); `alpha` is peak shadow opacity in `0.0..1.0` (`alpha <= 0.0`
///   draws nothing).
/// - Shadow colour is fixed black (`rgb = 0`) with opacity driven by `alpha`;
///   it is offset slightly **downward** by `size * 0.25` pixels (`shape.y =
///   y + size * 0.25`, as if lit from above) and occluded by the box itself
///   (`box` = `(x, y, w, h)` with `radius`) so it appears around the box edge.
/// - Draw this **before** painting the box/background itself so the box sits
///   cleanly over the shadow. For a custom shadow colour, Gaussian sigma
///   blur and exact CSS offset/shape use `box_shadow` (or `CanvasItem::shadow`).
///
/// C: `void BUI_raster_shadow(BuiRaster * r, float x, float y, float w, float h, float radius, float size, float alpha)`
pub fn Raster::shadow(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  size : Double,
  alpha : Double
) -> Unit {
  @bui.raster_shadow(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    Float::from_double(radius),
    Float::from_double(size),
    Float::from_double(alpha),
  )
}

///|
/// Draws a CSS outer `box-shadow` (`BUI_raster_box_shadow`): the rounded
/// shadow box `shape` blurred by a Gaussian of `sigma`, drawn **only outside**
/// the rounded element box `box` that covers it.
///
/// - `shape` (`Rect`, integer pixel `x, y, w, h`): the shadow's own box — CSS
///   offset and spread must already be applied by the caller (this method
///   converts `Rect` integer fields to float `[x, y, w, h]` directly).
///   `radius` (`Double` px) is `shape`'s corner radius.
/// - `sigma` (`Double` px): Gaussian standard deviation of blur (`sigma <= 0`
///   is clamped to `0` -> hard-edged shadow, no soft falloff).
/// - `color` (`Rgba`): straight-alpha shadow colour (`r, g, b, a` floats in
///   `0.0..1.0`); opacity comes from `color.a` (unlike `shadow()`, color is
///   customizable and `alpha` is not separate).
/// - `box` (`Rect`, integer pixel `x, y, w, h`): the element's border box that
///   masks out the interior of the shadow; `box_radius` (`Double` px) is `box`'s
///   corner radius. Pixels inside the rounded `box` keep whatever was drawn
///   there before (the shadow only darkens outside `box`).
/// - Respects current raster clip and alpha mode. Draw before the element's
///   background/border so the element sits over the shadow.
///
/// C: `void BUI_raster_box_shadow(BuiRaster * r, const float shape[4], float radius, float sigma, const float rgba[4], const float box[4], float box_radius)`
pub fn Raster::box_shadow(
  self : Raster,
  shape : Rect,
  radius : Double,
  sigma : Double,
  color : Rgba,
  box : Rect,
  box_radius : Double
) -> Unit {
  let sh : FixedArray[Float] = [
    Float::from_double(shape.x.to_double()),
    Float::from_double(shape.y.to_double()),
    Float::from_double(shape.w.to_double()),
    Float::from_double(shape.h.to_double()),
  ]
  let bx : FixedArray[Float] = [
    Float::from_double(box.x.to_double()),
    Float::from_double(box.y.to_double()),
    Float::from_double(box.w.to_double()),
    Float::from_double(box.h.to_double()),
  ]
  @bui.raster_box_shadow(
    self.inner,
    sh,
    Float::from_double(radius),
    Float::from_double(sigma),
    color.to_floats(),
    bx,
    Float::from_double(box_radius),
  )
}

///|
/// Draws a Blender-style HSV colour wheel centered at `(cx, cy)` with radius
/// `radius` pixels at brightness/value `value` (`BUI_raster_hsv_circle`).
///
/// - `cx, cy, radius` are `Double` pixel values (`radius <= 0` draws nothing;
///   wheel edge is anti-aliased). `value` is HSV brightness (`V`, normally in
///   `0.0..1.0` — `1.0` full bright colours, `0.0` black).
/// - Layout matches Blender's `ui_hsvcircle_vals_from_pos`: **red is at the
///   bottom** of the circle, hue varies by angle around the center and
///   saturation grows radially outward from `0` at the center to `1` at
///   `radius` (`saturation = min(dist / radius, 1)`). The wheel is fully
///   opaque inside the disc (`rgba[3] = 1.0` in C). Respects current clip.
///
/// C: `void BUI_raster_hsv_circle(BuiRaster * r, float cx, float cy, float radius, float value)`
pub fn Raster::hsv_circle(self : Raster, cx : Double, cy : Double, radius : Double, value : Double) -> Unit {
  @bui.raster_hsv_circle(
    self.inner,
    Float::from_double(cx),
    Float::from_double(cy),
    Float::from_double(radius),
    Float::from_double(value),
  )
}

///|
/// Draws a lit shaded sphere ("normal ball" preview) centered at `(cx, cy)`
/// with radius `radius` pixels, tinted by `color` (`BUI_raster_sphere`).
///
/// - `cx, cy, radius` are `Double` pixel values (`radius <= 0` draws nothing).
/// - `light` is `(Double, Double, Double)` direction vector `(lx, ly, lz)`
///   where `x` points right, **`y` points up** (C negates screen pixel row
///   offset when computing surface normal `ny` so lighting space is
///   y-up/z-out) and `z` points out of the screen toward the viewer. C
///   normalizes `light` to unit length (a zero-length vector defaults to
///   `(0, 0, 1)` straight at the viewer) and computes a specular half-vector
///   for a viewer looking down `-z` — e.g. `(0.0, 0.0, 1.0)` lights evenly
///   from the front, `(-0.5, 0.7, 0.5)` lights from upper-left-front.
/// - `color` is straight-alpha `Rgba` base colour (`0.0..1.0` channels).
///   Respects current clip and alpha mode.
///
/// C: `void BUI_raster_sphere(BuiRaster * r, float cx, float cy, float radius, const float light[3], const float rgba[4])`
pub fn Raster::sphere(
  self : Raster,
  cx : Double,
  cy : Double,
  radius : Double,
  light : (Double, Double, Double),
  color : Rgba
) -> Unit {
  let (lx, ly, lz) = light
  let l : FixedArray[Float] = [
    Float::from_double(lx),
    Float::from_double(ly),
    Float::from_double(lz),
  ]
  @bui.raster_sphere(
    self.inner,
    Float::from_double(cx),
    Float::from_double(cy),
    Float::from_double(radius),
    l,
    color.to_floats(),
  )
}

///|
/// Rounded-box corner bit for the **top-left** corner: value `1` (`1 << 0`,
/// `BUI_CORNER_TOP_LEFT` = `@bui.BUI_CORNER_TOP_LEFT`).
///
/// `Int` bitmask used in `Raster::widget` `corners` and `round_box` /
/// `round_outline` `corners`. Corners **not** included in `corners` are drawn
/// square. Combine selected corners with `|`, or use `CORNER_ALL` (`15`) for
/// all four corners.
pub const CORNER_TOP_LEFT : Int32 = @bui.BUI_CORNER_TOP_LEFT

///|
/// Rounded-box corner bit for the **top-right** corner: value `2` (`1 << 1`,
/// `BUI_CORNER_TOP_RIGHT` = `@bui.BUI_CORNER_TOP_RIGHT`).
///
/// `Int` bitmask for `corners` arguments of `widget`, `round_box` and
/// `round_outline`; combine with other `CORNER_*` bits via `|` (unlisted
/// corners stay square).
pub const CORNER_TOP_RIGHT : Int32 = @bui.BUI_CORNER_TOP_RIGHT

///|
/// Rounded-box corner bit for the **bottom-right** corner: value `4` (`1 << 2`,
/// `BUI_CORNER_BOTTOM_RIGHT` = `@bui.BUI_CORNER_BOTTOM_RIGHT`).
///
/// `Int` bitmask for `corners` arguments of `widget`, `round_box` and
/// `round_outline`; combine with other `CORNER_*` bits via `|`.
pub const CORNER_BOTTOM_RIGHT : Int32 = @bui.BUI_CORNER_BOTTOM_RIGHT

///|
/// Rounded-box corner bit for the **bottom-left** corner: value `8` (`1 << 3`,
/// `BUI_CORNER_BOTTOM_LEFT` = `@bui.BUI_CORNER_BOTTOM_LEFT`).
///
/// `Int` bitmask for `corners` arguments of `widget`, `round_box` and
/// `round_outline`; combine with other `CORNER_*` bits via `|`.
pub const CORNER_BOTTOM_LEFT : Int32 = @bui.BUI_CORNER_BOTTOM_LEFT

///|
/// Mask selecting **all four** rounded corners: value `15` (`1 | 2 | 4 | 8`,
/// `BUI_CORNER_ALL` = `@bui.BUI_CORNER_ALL`, equal to `CORNER_TOP_LEFT |
/// CORNER_TOP_RIGHT | CORNER_BOTTOM_RIGHT | CORNER_BOTTOM_LEFT`).
///
/// Default `corners` value used by `Raster::round_box` and `Raster::round_
/// outline` when `corners` is omitted. Pass a subset of bits to `widget`,
/// `round_box` or `round_outline` when only some corners should be rounded
/// (for example `CORNER_TOP_LEFT | CORNER_TOP_RIGHT` rounds only the top edge
/// corners of a bottom-docked sheet).
pub const CORNER_ALL : Int32 = @bui.BUI_CORNER_ALL

///|
/// Draws one Blender widget base in a single pass (`BUI_raster_widget`): a
/// gradient-filled rounded shape with an optional inside outline band and an
/// optional bottom emboss highlight line.
///
/// Parameters (pixel coordinates/sizes are `Double` values narrowed to C
/// `float`):
/// - `x, y, w, h` define the outer box in pixels; `w <= 0` or `h <= 0` draws
///   nothing. `radius` (px) is corner radius, clamped by C to `0..min(w/2, h/2)`.
/// - `corners` (**positional `Int`**, required — no default) is a mask of
///   `CORNER_*` bits (`CORNER_TOP_LEFT` `1`, `CORNER_TOP_RIGHT` `2`,
///   `CORNER_BOTTOM_RIGHT` `4`, `CORNER_BOTTOM_LEFT` `8`, or `CORNER_ALL`
///   `15` for all four). Corners whose bit is **not** set in `corners` are
///   drawn square.
/// - `inner_top?` and `inner_bottom?` (optional `Rgba`, `0.0..1.0` straight
///   alpha) shade the inner fill from `inner_top` (top) to `inner_bottom`
///   (bottom). When only **one** of them is `Some`, C uses that colour for
///   both ends (`top = inner_top ? inner_top : inner_bottom`), giving a
///   **solid** fill of that colour; when **both** are `None` no inner fill is
///   drawn (`NULL` fill pointers -> outline-only / emboss-only shape).
/// - `outline?` (optional `Rgba`) draws an inside outline of width
///   `outline_width` pixels **only when `outline` is `Some` AND
///   `outline_width > 0.0`**. `outline_width` defaults to `0.0` — so passing
///   `outline` alone draws **no visible outline** unless you also pass
///   `outline_width` (use `round_box` or `round_outline` for wrappers whose
///   default `outline_width` is `1.0`).
/// - `emboss?` (optional `Rgba`) draws a 1 px emboss line just below the box's
///   bottom edge (outer shape shifted down 1 px, bottom half only); only
///   drawn when `emboss` is `Some(c)` with `c.a > 0.0`.
///
/// Respects current raster clip and alpha mode (`set_alpha`). Colours passed
/// as `None` are not borrowed; all colour arrays are temporary stack buffers
/// for the call.
///
/// C: `void BUI_raster_widget(BuiRaster * r, float x, float y, float w, float h, float radius, int corners, const float inner_top[4], const float inner_bottom[4], const float outline[4], float outline_width, const float emboss[4])`
pub fn Raster::widget(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  corners : Int,
  inner_top? : Rgba,
  inner_bottom? : Rgba,
  outline? : Rgba,
  outline_width? : Double,
  emboss? : Rgba
) -> Unit {
  let z : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  let mut have = 0
  let it = match inner_top {
    Some(c) => {
      have = have | 1
      c.to_floats()
    }
    None => z
  }
  let ib = match inner_bottom {
    Some(c) => {
      have = have | 2
      c.to_floats()
    }
    None => z
  }
  let ol = match outline {
    Some(c) => {
      have = have | 4
      c.to_floats()
    }
    None => z
  }
  let em = match emboss {
    Some(c) => {
      have = have | 8
      c.to_floats()
    }
    None => z
  }
  @bui.raster_widget_opts(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    Float::from_double(radius),
    corners,
    have,
    it,
    ib,
    ol,
    Float::from_double(outline_width.unwrap_or(0.0)),
    em,
  )
}

///|
/// Draws a rounded box on `rect` (`Rect`, integer pixel `x, y, w, h` fields
/// converted to `Double`) with solid fill or vertical gradient fill, an
/// optional inside border, and selectable rounded corners.
///
/// - `rect` is `Rect` (`x, y, w, h` `Int` pixels); `radius` is positional
///   corner radius in `Double` pixels (C `widget` clamps it to half box size).
/// - `fill` (optional `Rgba`): top/inner-start fill colour. `fill_bottom`
///   (optional `Rgba`): bottom gradient end — when `fill_bottom` is omitted,
///   `fill` itself is used for both ends (solid fill of `fill`); when `fill` is
///   `None` and `fill_bottom` is `Some(b)`, C uses `b` for both ends as well;
///   when both are `None` the interior has no fill (outline-only box).
/// - `outline` (optional `Rgba`): inside border colour. `outline_width`
///   (optional `Double` px) defaults to **`1.0`**, so unlike `widget` passing
///   `outline` alone draws a visible 1 px border. Pass `outline_width = 0.0`
///   (or omit `outline`) for fill without border.
/// - `corners` (optional `Int`, `CORNER_*` bit mask) defaults to `CORNER_ALL`
///   (`15`, all four corners rounded). Unlisted corners draw square.
///
/// All colours are straight-alpha `Rgba` (`0.0..1.0`); respects current clip
/// and alpha mode. For outline-only boxes `round_outline` is a shorter call.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(140, 48).unwrap()
/// let bg = Rgba::rgb(0.2, 0.25, 0.35)
/// let border = Rgba::rgb(0.8, 0.85, 1.0)
/// r.round_box(Rect::new(8, 8, 120, 32), 6.0, fill=bg, outline=border)
/// r.round_outline(Rect::new(8, 8, 120, 32), 6.0, border, width=2.0)
/// let _ = r.free()
/// ```
pub fn Raster::round_box(
  self : Raster,
  rect : Rect,
  radius : Double,
  fill? : Rgba,
  fill_bottom? : Rgba,
  outline? : Rgba,
  outline_width? : Double,
  corners? : Int
) -> Unit {
  let ib = match fill_bottom {
    Some(b) => Some(b)
    None => fill
  }
  let cs = corners.unwrap_or(CORNER_ALL)
  self.widget(
    rect.x.to_double(),
    rect.y.to_double(),
    rect.w.to_double(),
    rect.h.to_double(),
    radius,
    cs,
    inner_top?=fill,
    inner_bottom?=ib,
    outline?=outline,
    outline_width=outline_width.unwrap_or(1.0),
  )
}

///|
/// Draws a rounded-rectangle outline (border only, **no interior fill**) on
/// `rect` (`Rect`, integer pixel `x, y, w, h`) with `color` and corner
/// `radius` (`Double` pixels).
///
/// - `color` is positional straight-alpha `Rgba` (`0.0..1.0`); `width` is an
///   optional `Double` stroke width in pixels defaulting to `1.0` (passed as
///   `outline_width`; since `round_box` forwards it as `widget`'s
///   `outline_width`, a positive `width` draws the outline band inside the
///   shape edge, and `width <= 0` draws nothing visible).
/// - `corners` (optional `Int` `CORNER_*` mask) defaults to `CORNER_ALL`
///   (`15`); unlisted corners are square.
/// - Delegates to `round_box` with `fill`/`fill_bottom` omitted (so no inner
///   fill) and `outline = color`. To draw a filled rounded box with a border
///   in one pass use `round_box(fill=..., outline=...)` instead.
pub fn Raster::round_outline(
  self : Raster,
  rect : Rect,
  radius : Double,
  color : Rgba,
  width? : Double,
  corners? : Int
) -> Unit {
  self.round_box(
    rect,
    radius,
    outline=color,
    outline_width=width.unwrap_or(1.0),
    corners=corners.unwrap_or(CORNER_ALL),
  )
}

// ---- text ------------------------------------------------------------------

///|
/// Selects the font face `(family, flags)` stored persistently on this raster
/// and used by subsequent `Raster::text` calls (`BUI_raster_set_font`).
///
/// - `family` is a font family name or CSS-like comma-separated family list
///   (stored in a fixed 256-byte C `font_family` field, cut to 255 bytes max);
///   `""` (empty string) selects the platform/default UI font (embedded
///   Inter by default).
/// - `flags` are `FONT_*` style bits (`Int`): `FONT_BOLD` (`1`), `FONT_ITALIC`
///   (`2`), `FONT_UNDERLINE` (`4`), `FONT_HAN_JA` (`16`), `FONT_HAN_KO` (`32`)
///   combined with `|`.
/// - This face stays selected on the raster until changed by another
///   `set_font`, by `text` with `family=...`, or by `text_fit` (which always
///   sets `(family, flags)`). It does **not** affect `text_run` (a prepared
///   `TextRun` already carries its own glyphs and face).
/// - Font lookup starts the background font-index thread on first text use —
///   short-lived headless/example programs should call `text_sync()` before
///   exiting.
///
/// C: `void BUI_raster_set_font(BuiRaster * r, const char * family, int flags)`
pub fn Raster::set_font(self : Raster, family : String, flags : Int) -> Unit {
  @bui.raster_set_font(self.inner, family, flags)
}

///|
/// Draws `text` at pixel position `(x, y)` with **baseline at `y`** and pen
/// start at `x`, em size `size` pixels and straight-alpha `color` (`BUI_
/// raster_text`).
///
/// **Return value — status flag, not width**: returns an `Int` status code
/// from C `BUI_raster_text`, which is **`1` on success (including when `text`
/// is empty / `len <= 0`, where it returns `1` immediately without drawing)
/// and `0` when the font face could not be opened** (`font_get` failed). It is
/// **not the drawn pixel width** (older docstrings calling it "drawn width"
/// were inaccurate). To get pixel advance width, call `text_measure` with
/// the same effective `family`, `size` and `flags` (or `text_ellipsize` which
/// measures for you).
///
/// Font state trap (important): the raster keeps its current `(family, flags)`
/// font face selected by `set_font` or previous draws. This wrapper only
/// calls `set_font` when `family` is `Some(f)` — so **`flags` is silently
/// ignored when `family` is omitted/`None`** (`flags.unwrap_or(0)` is never
/// passed to `set_font` in that case). Thus `r.text("Hi", ..., flags=FONT_BOLD)`
/// without `family` draws with the previously selected flags, not bold! To
/// use `FONT_BOLD` on the UI font pass `family=""` together with `flags`, or
/// call `set_font` explicitly, or prefer `Raster::text_fit` which always sets
/// `(family, flags)` explicitly. When `family` IS given, this method mutates
/// the raster's font state and leaves it set for later draws.
///
/// Drawing parameters: `text` is UTF-8 (byte length computed via
/// `utf8_byte_len`); `x` (pen origin px) and `y` (baseline px) are `Double`
/// (positions snapped to integer pixels inside C run drawing), `size` is em
/// size in `Double` pixels (`float` in C), `color` is `Rgba` (`a = 0` draws
/// nothing). Respects current clip and alpha mode; whitespace-only strings
/// with no glyph mask draw nothing (still return `1`). Call `text_sync()`
/// before process exit in short-lived programs using text.
///
/// C: `int BUI_raster_text(BuiRaster * r, float x, float y, const char * utf8, int len, float size, const float rgba[4])`
pub fn Raster::text(
  self : Raster,
  text : String,
  x : Double,
  y : Double,
  size : Double,
  color : Rgba,
  flags? : Int,
  family? : String
) -> Int {
  let fl = flags.unwrap_or(0)
  match family {
    Some(f) => self.set_font(f, fl)
    None => ()
  }
  @bui.raster_text(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    text,
    utf8_byte_len(text),
    Float::from_double(size),
    color.to_floats(),
  )
}

///|
/// Draws `text` ellipsized to fit within `max_width` pixels (using `"..."`
/// via `text_ellipsize`), with its baseline at `y` and pen start at `x`, at
/// em size `size` pixels and straight-alpha `color`.
///
/// Unlike `Raster::text`, this **always sets the raster font first** to
/// `(family.unwrap_or(""), flags.unwrap_or(0))` (`""` = UI font) before
/// measuring and drawing:
/// - `flags` (`FONT_*` bits, optional `Int32` here — same `Int` type, e.g.
///   `FONT_BOLD`) **always take effect**, and `family` defaults to the UI
///   font (`""`) — so previous font choices left on the raster do **not**
///   leak into this draw (note the reverse: calling `text_fit` with default
///   `family`/`flags` resets the raster font back to regular UI font for
///   subsequent `Raster::text` calls too).
/// - Ellipsizing and drawing use identical `(family, flags, size)`: `text`
///   is shortened on `Char` boundaries with `"..."` appended to fit
///   `max_width` px (`text_ellipsize` rules: returns `""` if `max_width <= 0`
///   or `"..."` alone is wider than `max_width`). There is no `ellipsis=`
///   parameter on `text_fit` — call `text_ellipsize` yourself with a custom
///   `ellipsis` and draw via `Raster::text` or `text_run` if you need one.
///
/// **Return value — status flag, not width**: returns the `Int32` status
/// from `BUI_raster_text` (`1` when accepted/drawn, including when the
/// ellipsized string is empty `""` and nothing was drawn; `0` when the font
/// face could not be opened). It is **not** the drawn pixel width — measure
/// the ellipsized string with `text_measure` if you need its width. For bare
/// non-ellipsizing text with explicit `flags` and no truncation you can also
/// pass `max_width` larger than measured width.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(160, 40).unwrap()
/// let status = r.text_fit("Quarterly report summary", 4.0, 22.0, 120.0, 13.0, Rgba::rgb(1.0, 1.0, 1.0), flags=FONT_BOLD)
/// ignore(status)
/// let label_w = text_measure("Quarterly report summary", size=13.0, flags=FONT_BOLD)
/// ignore(label_w)
/// let _ = r.free()
/// text_sync()
/// ```
pub fn Raster::text_fit(
  self : Raster,
  text : String,
  x : Double,
  y : Double,
  max_width : Double,
  size : Double,
  color : Rgba,
  flags? : Int32,
  family? : String,
) -> Int32 {
  let fam = family.unwrap_or("")
  let fl = flags.unwrap_or(0)
  self.set_font(fam, fl)
  let fitted = text_ellipsize(text, max_width, family=fam, size~, flags=fl)
  @bui.raster_text(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    fitted,
    utf8_byte_len(fitted),
    Float::from_double(size),
    color.to_floats(),
  )
}

///|
/// Draws a prepared text run `run` (from `text_prepare`) at pen origin `x`
/// and baseline `y` with straight-alpha `color` (`BUI_raster_text_run`).
///
/// - `x` and `y` are `Double` pixel coordinates (`float` in C): baseline sits
///   at `y` and pen starts at `x`, snapped to nearest whole pixels
///   (`floor(x + 0.5)`, `floor(y + 0.5)`) when positioning the coverage mask.
///   `color` (`Rgba`, `0.0..1.0` straight alpha) is multiplied by each
///   pixel's 8-bit glyph coverage and alpha-blended onto the raster inside
///   current clip and alpha mode (`color.a <= 0` draws nothing).
/// - **Independent of raster font**: `run` already holds its own prepared
///   glyphs and advance layout; `set_font` has no effect on how `run` draws
///   (only where `x, y` place it). Does not return width (unit return).
/// - **Lifetime / generation safety**: `run` is **borrowed** from the C run
///   cache — never free it (there is no `TextRun::free` and wrapper finalizer
///   is a no-op). A run-cache flush (font additions, `text_rescan_fonts`, or
///   preparing/measuring enough new distinct strings to fill the fixed run
///   table) frees the C run buffers and bumps `text_generation()`. `@bui`
///   `TextRun` boxes now record the generation at creation and reject stale
///   handles automatically: passing a stale `TextRun` here is a safe **no-op
///   that draws nothing** (never a use-after-free). After a flush, re-prepare
///   and draw the fresh `TextRun` handle to display text again.
/// - Designed for parallel/band drawing: prepare on one thread, then draw
///   the same run read-only on band threads into disjoint `Raster::view`
///   targets while generation stays unchanged.
///
/// C: `void BUI_raster_text_run(BuiRaster * r, float x, float y, const BuiTextRun * run, const float rgba[4])`
pub fn Raster::text_run(self : Raster, x : Double, y : Double, run : TextRun, color : Rgba) -> Unit {
  @bui.raster_text_run(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    run.inner,
    color.to_floats(),
  )
}

// ---- images, meshes, views ------------------------------------------------

///|
/// Draws premultiplied `0xAARRGGBB` pixel data `px` of dimensions `iw` x `ih`
/// into destination rectangle `(x, y, w, h)` in pixels (`BUI_raster_image`
/// with a temporary `BUI_PIXMAP_ARGB` `BuiPixmap` around `px`).
///
/// Pixel buffer `px` (`Bytes`):
/// - Holds `iw * ih` pixels as native-endian `uint32_t` words `0xAARRGGBB`
///   (premultiplied alpha: `R, G, B` already multiplied by `A/255`, alpha in
///   top byte `0..255`). On little-endian machines byte order per pixel is
///   **`B, G, R, A`** (`px[0]` blue, `px[1]` green, `px[2]` red, `px[3]` alpha).
///   This matches `ImBuf::pixels(frame)` and `Raster::pixels()` after
///   `set_alpha(true)` — it is **not** the straight `R,G,B,A` byte layout of
///   `ImBuf::rgba` (convert straight RGBA via `ImBuf::from_rgba` first).
/// - `iw` and `ih` are `Int` pixel dimensions (`> 0`). Wrapper requires
///   `px.length() >= iw * ih * 4` bytes — the C shim checks this and returns
///   **without drawing anything** when `px` is shorter or dimensions invalid
///   (`iw <= 0`, `ih <= 0`, etc.). `px` is borrowed for the call only.
///
/// Destination, source crop, filtering and cache key:
/// - `(x, y, w, h)` (`Double` px) is destination rectangle scaled from the
///   source crop. `src` (optional `Rect` with `Int` pixel `x, y, w, h`) selects
///   a source sub-rectangle **in source image pixels** (`None` = whole `iw x
///   ih` image); C clamps `src` inside the image and draws nothing if clamped
///   `src.w`/`src.h` is `<= 0` or destination clips to empty.
/// - `alpha` (optional `Double`, default `1.0`): opacity multiplier in
///   `0.0..1.0` (clamped by C; `alpha <= 0` draws nothing). Blended
///   **premultiplied source-over** into the raster (`s + d * (1 - s.a)`);
///   whole-pixel 1:1 placement is an exact copy per header. `nearest`
///   (optional `Bool`, default `false`) selects nearest-texel sampling
///   (`BUI_IMAGE_NEAREST`, pixel-art crisp) instead of bilinear filtering.
/// - `key` (optional `UInt64`, default `0`): GPU texture cache key for `px`
///   contents. `key = 0` hashes `px` pixels on every draw (safe default for
///   small or short-lived buffers; larger `px` may still go to GPU atlas).
///   For repeated large images pass a nonzero `key` that is **unique and
///   stable per pixel content** (never reuse the same `key` for different
///   bytes — GPU would draw the stale cached texture), and when that content
///   is retired permanently call `image_forget(key)` to release GPU copies.
///
/// Example:
/// ```mbt nocheck
/// let r = Raster::new(32, 16).unwrap()
/// let px : Bytes = b"\x00\x00\xff\xff\x00\xff\x00\xff"
/// r.image(0.0, 0.0, 32.0, 16.0, px, 2, 1, src=Rect::new(0, 0, 1, 1), nearest=true)
/// r.image(0.0, 0.0, 16.0, 16.0, px, 2, 1, alpha=0.5, key=0UL)
/// let _ = r.free()
/// ```
///
/// C: `void BUI_raster_image(BuiRaster * r, float x, float y, float w, float h, const BuiPixmap * img, const float src[4], float alpha, int flags)`
pub fn Raster::image(
  self : Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  px : Bytes,
  iw : Int,
  ih : Int,
  src? : Rect,
  alpha? : Double,
  nearest? : Bool,
  key? : UInt64
) -> Unit {
  let srcf : FixedArray[Float]? = match src {
    Some(r) =>
      Some([
        Float::from_double(r.x.to_double()),
        Float::from_double(r.y.to_double()),
        Float::from_double(r.w.to_double()),
        Float::from_double(r.h.to_double()),
      ])
    None => None
  }
  @bui.raster_image_pixels(
    self.inner,
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(w),
    Float::from_double(h),
    px,
    iw,
    ih,
    srcf,
    key.unwrap_or(0UL),
    @bui.BUI_PIXMAP_ARGB,
    0UL,
    Float::from_double(alpha.unwrap_or(1.0)),
    if nearest.unwrap_or(false) {
      @bui.BUI_IMAGE_NEAREST
    } else {
      0
    },
  )
}

///|
/// Draws an indexed triangle mesh with per-vertex position, texture
/// coordinates and straight-alpha colour (`BUI_raster_mesh` — the Dear ImGui
/// `ImDrawList` style geometry path).
///
/// Array layouts and required lengths (all borrowed for the call only):
/// - `xyuv` (`FixedArray[Float]`): **4 floats per vertex** `(x, y, u, v)` in
///   that order — position `(x, y)` in vertex-space pixels (shifted by
///   `(ox, oy)` before rasterizing) and normalized texture coordinates
///   `(u, v)` (`0.0..1.0` across the texture; C shader/raster clamps or wraps
///   per sampler, typically `0..1` over texture).
/// - `cols` (`FixedArray[Int]`): one colour per vertex in **`0xAABBGGRR`**
///   integer format — alpha in bits `24..31`, blue in `16..23`, green in
///   `8..15`, **red in bits `0..7`**, with **straight (unpremultiplied)
///   alpha** (in little-endian memory the bytes are `R, G, B, A` — Dear ImGui
///   `IM_COL32` layout). Note this differs from `pixels()`'s `0xAARRGGBB`
///   word order! For example opaque red is `0xFF0000FF` (or `(0xFF << 24) |
///   0xFF`) and `-1` (`0xFFFFFFFF`) is opaque white.
/// - `idx` (`FixedArray[Int]`): triangle vertex indices. `BUI_MESH_INDEX32`
///   is **always** set by this wrapper so indices are read as `uint32_t`;
///   pass non-negative indices. C draws triangles from consecutive triples
///   while `i + 2 < idx.length()` (so `idx.length() < 3` draws nothing and 1–2
///   trailing indices are ignored); any triangle with an index `>= n_vertices`
///   is skipped.
/// - `n_vertices` (`Int`): vertex count; must be `> 0`, satisfy
///   `n_vertices <= cols.length()` and `n_vertices * 4 <= xyuv.length()`
///   (also `idx.length() > 0`), otherwise C shim returns without drawing.
///
/// Options (all optional labeled):
/// - `texture` (`Int`, default `0`): `BUI_texture_*` texture id to sample
///   (`0` = sample solid white, so `cols` alone colours the mesh — use for
///   untextured geometry or white-textured UI shapes). Nonzero ids come from
///   `@bui.texture_create` or `ImBuf::texture(frame)` and are caller-owned
///   (free on drawing thread). Each fragment multiplies vertex `col` by
///   sampled texel `texel(u, v)` and blends source-over using straight alpha
///   (`SRC_ALPHA, ONE_MINUS_SRC_ALPHA`).
/// - `nearest` (`Bool`, default `false`): `true` uses nearest-texel sampling
///   (`BUI_MESH_NEAREST`), `false` bilinear sampling.
/// - `ox` / `oy` (`Float` — **note `Float`, not `Double`**, default `0.0`):
///   pixel offset added to every vertex's `(x, y)` position (and to `clip`
///   bounds) at draw time.
/// - `clip` (`FixedArray[Float]`, optional): `[x0, y0, x1, y1]` **exclusive
///   edge coordinates** (not `x, y, w, h`) in pre-offset vertex space — `ox`
///   and `oy` are added to `clip[0]`/`clip[2]` and `clip[1]`/`clip[3]`
///   respectively, then intersected with the raster's current clip and
///   truncated to whole integer pixels like a scissor rectangle. `None` or a
///   `FixedArray` shorter than 4 means no extra mesh clip (raster clip still
///   applies).
///
/// Rasterization uses top-left rule at `1/256` px vertex precision **without**
/// built-in anti-aliasing — supply AA fringe triangles in the mesh geometry
/// (like ImGui's `ImDrawList` does) when smooth edges are wanted. Works inside
/// `Raster::view` band targets and respects raster alpha mode.
///
/// C: `void BUI_raster_mesh(BuiRaster * r, const BuiMeshVertex * vtx, int n_vtx, const void * idx, int n_idx, int flags, int tex, const float clip[4], float ox, float oy)`
pub fn Raster::mesh(
  self : Raster,
  xyuv : FixedArray[Float],
  cols : FixedArray[Int],
  idx : FixedArray[Int],
  n_vertices : Int,
  nearest? : Bool,
  texture? : Int,
  clip? : FixedArray[Float],
  ox? : Float,
  oy? : Float
) -> Unit {
  let flags = if nearest.unwrap_or(false) {
    @bui.BUI_MESH_NEAREST
  } else {
    0
  }
  @bui.raster_mesh_arrays(
    self.inner,
    xyuv,
    n_vertices,
    cols,
    idx,
    idx.length(),
    flags,
    texture.unwrap_or(0),
    clip,
    ox.unwrap_or(0.0),
    oy.unwrap_or(0.0),
  )
}

///|
/// Rebinds `self` **in place** into a non-owning drawing view over a
/// sub-rectangle of `src`'s pixel buffer (`BUI_raster_view` via
/// `raster_view_create`), intended for parallel band rendering.
///
/// Region, clip and **coordinate space**:
/// - The view is clipped to the intersection of `[x0, x1) x [y0, y1)` (half-open
///   `Int` pixel bounds: `x0` inclusive, `x1` exclusive; pass `x1 > x0` and
///   `y1 > y0` for a non-empty view), `src`'s **current clip rectangle** and
///   `src`'s pixel bounds `0..src.width()`, `0..src.height()`. Changing
///   `src`'s clip *after* creating the view does not update the view's clip
///   (C copied `cx0..cy1` at view creation time), but drawing still shares
///   pixels.
/// - **Drawing coordinates are in `src`'s full-frame pixel coordinates, NOT
///   local to `(x0, y0)`**: C's `BUI_raster_view` copies `*src` (same `pix`
///   base pointer, same `w`/`h`) and only narrows `cx0..cy1` to the band
///   rectangle. So to draw into a band `[0, w) x [100, 120)` you draw at
///   `y` values around `100..120` just as you would on `src` — drawing at
///   `(0, 0)` lands outside the view's clip and paints nothing. Likewise
///   `self.width()`/`self.height()` return `src`'s full dimensions and
///   `self.pixels()` reads full `src`-sized frame data.
/// - Views are for **drawing only**: per `GPU_raster.h` ("Views only draw:
///   no frames, damage or present"), draw immediate primitives/text/images
///   or render into them, and do **not** call `begin_frame`, `end_frame`,
///   `end_frame_region` or `present` on a view (view struct shares `prev` and
///   `damage` pointers with `src`, so frame-diff calls on a view would
///   corrupt `src`'s frame tracking). Disjoint views over **disjoint** pixel
///   rectangles may be drawn into from different worker threads (each view
///   wrapper must stay distinct per thread).
///
/// Ownership and lifetime:
/// - Allocates fresh C `BuiRaster` view struct storage (`BUI_raster_view_size`
///   bytes) first; only on success frees `self`'s previous owned raster (if
///   any) and replaces `self.inner`, setting `self.owned = false`. On
///   allocation failure returns `Unit` and **leaves `self` unchanged**.
/// - After rebinding, `self.free()` is a **no-op returning `false`**
///   (`owned = false` and underlying box `is_owned()` false); the view
///   struct's own storage is freed automatically by its GC box finalizer
///   (`mbx_raster_view_finalize` frees only view storage, never `src` pixels).
/// - **Keep `src` alive and unfreed** while drawing into or reading `self` —
///   the view borrows `src`'s raw pixel pointer, so calling `src.free()` (or
///   `src.view(...)` re-binding `src` to another buffer) while using the view
///   can leave dangling pixel pointers. To turn `self` back into an owned
///   standalone raster create a new one via `Raster::new` and assign it.
///
/// C: `void BUI_raster_view(const BuiRaster * src, BuiRaster * dst, int x0, int y0, int x1, int y1)`
pub fn Raster::view(self : Raster, src : Raster, x0 : Int, y0 : Int, x1 : Int, y1 : Int) -> Unit {
  match @bui.raster_view_create(src.inner, x0, y0, x1, y1) {
    Some(v) => {
      if self.owned && self.inner.is_owned() {
        @bui.raster_free(self.inner)
      }
      self.inner = v
      self.owned = false
    }
    None => ()
  }
}

///|
/// Returns the byte size (`Int`) of C `sizeof(BuiRaster)` — how many bytes a
/// caller-allocated `BuiRaster` destination buffer for raw C `BUI_raster_view`
/// needs (`BUI_raster_view_size`).
///
/// Wrapper callers almost never need this: `Raster::view` allocates, manages
/// and garbage-collects that view struct storage internally. Use this only if
/// you are calling `@bui.raster_view` or raw C view APIs with your own storage.
/// Returns a positive `Int` (C `size_t` converted with `.to_int()`).
///
/// C: `size_t BUI_raster_view_size(void)`
pub fn raster_view_size() -> Int {
  @bui.raster_view_size().to_int()
}

///|
/// Draws one Blender widget base using a full parameter struct
/// (`BUI_raster_widget_base` with `const BuiWidgetBase * params`), exposing
/// shader parameters not covered by the simpler `Raster::widget` method.
///
/// Build `params` as an `@bui.WidgetBase` via `@bui.WidgetBase::new()` and its
/// setters (`params` box is borrowed for the duration of the call; C copies
/// fields/instances before returning):
/// - `set_rect(i, Float)` for `rect[0..4]` = `(x, y, w, h)` of outer shape in
///   pixels (`w <= 0` or `h <= 0` draws nothing). `set_rad(Float)` outer corner
///   radius px (`rad`) and `set_radi(Float)` **inner** corner radius px
///   (`radi` — lets inner gradient corners differ from outer outline corners).
/// - `set_corners(Int)` corner mask (`CORNER_*` bits `1, 2, 4, 8`; `15` all).
/// - `set_inner1(i, Float)` / `set_inner2(i, Float)` for `inner1`/`inner2`
///   shade colours as 4-float `[r, g, b, a]` straight-alpha arrays (`0.0..1.0`).
///   `set_shade_horizontal(Int)`: `0` shades vertically top->bottom (or left->
///   right when non-zero — `shade_horizontal != 0` means horizontal gradient
///   direction per `GPU_raster.h` "top (or left when shade_horizontal)",
///   Blender `shade_dir == 0`). Inner fill is drawn when either `inner1[3] > 0`
///   or `inner2[3] > 0` or `alpha_checker` is non-zero.
/// - `set_outline(i, Float)` for `outline[4]` straight `[r, g, b, a]` and
///   `set_emboss(i, Float)` for `emboss[4]` (`outline[3] > 0` draws outline
///   band, `emboss[3] > 0` draws emboss line).
/// - `set_pixelsize(Float)`: outline band thickness / pixel inset in pixels
///   (`<= 0` treated by C as `1.0` px — set to `1.0` for a standard 1 px border).
/// - `set_alpha_checker(Int)`: non-zero draws an alpha checkerboard under the
///   inner colour (for transparency swatch previews).
///
/// Respects current clip and raster alpha mode. Use `Raster::widget` or
/// `round_box` when you do not need separate inner radii/checkerboard/angle
/// direction.
///
/// C: `void BUI_raster_widget_base(BuiRaster * r, const BuiWidgetBase * params)`
pub fn Raster::widget_base(self : Raster, params : @bui.WidgetBase) -> Unit {
  @bui.raster_widget_base(self.inner, params)
}

///|
/// Draws one immediate-mode kit widget described by a raw `@bui.WidgetDraw`
/// box (`BKWidgetDraw`) directly through `@bui.draw_widget` (`BK_draw_widget`)
/// into this raster (`self`).
///
/// - Configure numeric fields of `w` (`@bui.WidgetDraw::new()` plus setters):
///   `set_kind` (`WIDGET_*` / `@bui.BK_WIDGET_*` kind, e.g. `WIDGET_BUTTON`
///   = 1), `set_rect(i, Float)` for `[x, y, w, h]` pixel box, `set_state`
///   (`WS_*` / `@bui.BK_WS_*` state bits such as hover/pressed/selected/
///   disabled), `set_corners` (`15` all corners), `set_align` (`0` left, `1`
///   center, `2` right, `-1` widget default), `set_value` (`Float` fill factor
///   for slider/progress or mode for arrow/menu-item), `set_color(i, Float)`
///   (swatch colour or label ink; alpha `< 0` uses theme ink), `set_aux(i,
///   Float)`, `set_clip(i, Float)` and `set_text_rect(i, Float)`.
/// - Strings: `w.set_text(s)` and `w.set_text2(s)` (`@bui` methods) store UTF-8
///   C copies whose slot ownership is now tracked by `@bui` — overwriting a
///   slot frees the previous owned string and the box's GC finalizer frees
///   any remaining owned string, so repeated `set_text` calls on a reused box
///   **no longer leak C strings**. A freshly created `WidgetDraw::new()` has
///   `NULL` `text`/`text2` until set.
/// - **Typed `Raster::draw_widget` for per-frame convenience**: the typed
///   `@kit` overload in `specialised.mbt` takes `@kit.WidgetDraw` (built with
///   `WidgetDraw::new(kind, rectf)` and `.with_text(...)` / `.with_state(...)`
///   etc.) and passes temporary stack strings via `draw_widget_strings` that
///   are freed before returning — convenient for building and drawing value
///   structs per frame without managing a raw `@bui.WidgetDraw` box and its
///   setter calls (a convenience/ergonomics choice, not leak avoidance).
/// - `w` is borrowed for this call only (C draws synchronously and retains no
///   pointers to `w` or its strings after returning). Respects raster clip
///   and draws using kit theme/widget metrics.
///
/// C: `void BK_draw_widget(BuiRaster * r, const BKWidgetDraw * w)`
pub fn Raster::draw_widget_raw(self : Raster, w : @bui.WidgetDraw) -> Unit {
  @bui.draw_widget(self.inner, w)
}

///|
/// Converts rows `y0 .. y0 + rows` of a `iw` x `ih` pixmap pixel buffer
/// `px` into premultiplied `0xAARRGGBB` pixels (`BUI_pixmap_read` via
/// `@bui.pixmap_read_rgba`), or returns `None` for invalid arguments.
///
/// Despite the underlying C-shim/helper name `pixmap_read_rgba`, the returned
/// bytes are **`0xAARRGGBB` `uint32_t` words in native byte order** (per C
/// `BUI_pixmap_read` doc and verified tests: little-endian byte order
/// `[B, G, R, A]` per pixel, premultiplied alpha) — the same pixel layout as
/// `ImBuf::pixels` and `Raster::image` input, **not** straight `R, G, B, A`
/// bytes. Length of returned `Bytes` on success is `iw * rows * 4`.
///
/// - `px` must contain a **complete `iw` x `ih` frame**, even when reading
///   only some rows (`y0`..`y0+rows` just selects which rows to read): C shim
///   requires `px.length()` >= full-frame byte size for `format`:
///   `iw * ih * 4` for `BUI_PIXMAP_ARGB`, or `(iw * ih * 3 + 1) / 2` for NV12.
/// - `format` is an `Int` `BUI_PIXMAP_*` value (`@bui.BUI_PIXMAP_ARGB` = `0`,
///   premultiplied `0xAARRGGBB` 32-bit pixels; or NV12 video frame formats
///   `@bui.BUI_PIXMAP_NV12_BT601` = `1`, SD BT.601, and `@bui.BUI_PIXMAP_
///   NV12_BT709` = `2`, HD BT.709 — luma plane `iw * ih` bytes followed by
///   half-resolution interleaved CbCr, even `iw`/`ih` expected; limited
///   range). NV12 rows are colour-converted to premultiplied ARGB the same
///   way drawing converts them; `ARGB` rows are copied.
/// - Returns `None` when `iw <= 0`, `ih <= 0`, `rows <= 0`, `y0 < 0`, `y0 +
///   rows > ih` (computed overflow-safely in `Int64`), `iw`/`ih` exceed
///   `100000000`, `iw * rows * 4 > 2147483647` (> 2 GiB output), `px` is
///   shorter than a full source frame, or the C write falls short. `px` is
///   borrowed for the call only; returned `Bytes` is owned by MoonBit GC.
///
/// C: `void BUI_pixmap_read(const BuiPixmap * img, int y0, int rows, uint32_t * dst)`
pub fn pixmap_read(
  px : Bytes,
  iw : Int,
  ih : Int,
  format : Int,
  y0 : Int,
  rows : Int
) -> Bytes? {
  @bui.pixmap_read_rgba(px, iw, ih, format, y0, rows)
}
