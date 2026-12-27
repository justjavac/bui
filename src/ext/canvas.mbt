// `@ext` Canvas and Painter: retained display-list canvas nodes and immediate
// raster drawing helpers for custom-painted / native-island surfaces.

///|
/// A retained display-list wrapper over a kit `"canvas"` node (`NodeKind::Canvas`), with typed `@kit.CanvasItem` builders.
///
/// `@ext.Canvas` is not a `@kit.Raster` and has no `draw()` method of its own: it stores a list of `CanvasItem` records on a kit `"canvas"`
/// node, and kit renders that list in paint order (index `0` first/bottom-most, later items on top) whenever the node is laid out and drawn
/// in a `@kit.Context` or window. It is also distinct from immediate-mode HTML `<canvas>` elements in `@ui`.
///
/// Usage flow: create with `Canvas::new`, add/update items via `rect`/`text`/`set_item` (all builders upsert by integer item `id`), attach
/// `node()` to a layout parent (for example a `Frame` with `Pack` `fill=1.0` and `expand=1.0`), render with a `@kit.Context` and `@kit.Raster`,
/// and release with `free()`. Item coordinates are in canvas-local pixels (`(0, 0)` at the canvas node's top-left).
///
/// Ownership and lifetime: wraps an owned `@kit.Node` handle; the C node and its item buffers are freed by `free()` or by freeing an owning
/// parent node (`Node` boxes have GC finalizers, but explicit `free()` is deterministic). Items copy their pixel `Bytes`, text, source strings
/// and arrays into C storage on insert/update; `family` strings are interned by the C shim so temporary strings are safe. Only `@kit.ImBuf`
/// buffers (via `image_buf`) are borrowed by C and kept alive by `@kit`'s keep-alive table until removed or the node is freed.
///
/// Example:
/// ```mbt nocheck
/// let c = Canvas::new(width=200.0, height=80.0)
/// let bg = @kit.Rgba::rgb(0.12, 0.14, 0.2)
/// let fg = @kit.Rgba::rgb(1.0, 1.0, 1.0)
/// c.rect(1, 0.0, 0.0, 200.0, 80.0, fill=bg)
/// c.round_rect(2, 10.0, 10.0, 60.0, 60.0, 8.0, fill=@kit.Rgba::rgb(0.2, 0.5, 0.9))
/// c.oval(3, 90.0, 20.0, 40.0, 40.0, outline=fg, width=2.0)
/// c.text(4, "Canvas", 120.0, 40.0, color=fg, size=14.0, anchor=@kit.ANCHOR_W | @kit.ANCHOR_N)
/// let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
/// let node = c.node()
/// node.geom_set_manager(@kit.GeomManager::Pack)
/// node.geom_set("fill", 1.0)
/// node.geom_set("expand", 1.0)
/// let _ = root.add(node)
/// let ctx = @kit.Context::new(root)
/// let raster = @kit.Raster::new(200, 80).unwrap()
/// c.raise_item(2, true)
/// c.delete(3)
/// let n = c.count()
/// let _ = ctx.render(raster, 200, 80, full=true)
/// ignore(n)
/// let _ = ctx.free()
/// let _ = c.free()
/// let _ = root.free()
/// let _ = raster.free()
/// ()
/// ```
pub struct Canvas {
  priv node : @kit.Node
}

///|
/// Creates a kit `"canvas"` node wrapper with an empty display list.
///
/// Optional `width` and `height` (in pixels) set geometry keys `"reqwidth"` and `"reqheight"` on the node (`node.geom_set`), which override the
/// kit canvas default natural size (`10u` x `5u` widget units) when the node is laid out without a stretch geometry. They do **not** attach the
/// node to any tree or fix its painted size if layout stretches it -- position/size in a tree via `@kit` geometry managers (`Pack`, `Place`, `Grid`).
/// Negative or omitted sizes are simply left unset. The returned `Canvas` is owned by the caller: attach `node()` to a tree to display it, and call `free()` when done.
pub fn Canvas::new(width? : Double, height? : Double) -> Canvas {
  let node = @kit.Node::new(@kit.NodeKind::Canvas).unwrap()
  match width {
    Some(w) => {
      let _ = node.geom_set("reqwidth", w)
    }
    None => ()
  }
  match height {
    Some(h) => {
      let _ = node.geom_set("reqheight", h)
    }
    None => ()
  }
  { node: node }
}

///|
/// Returns the underlying kit `"canvas"` `@kit.Node` handle.
///
/// Use this to attach the canvas to a layout tree (`parent.add(c.node())`), set geometry managers/keys (`geom_set_manager`, `geom_set`),
/// or query node properties such as `kind()` (`"canvas"`). The node is owned by this `Canvas` wrapper -- do not call `.free()` on the returned
/// `@kit.Node` independently of `Canvas::free()` (freeing via either handle invalidates the other; subsequent `Canvas::free()` safely returns `false`).
pub fn Canvas::node(self : Canvas) -> @kit.Node {
  self.node
}

///|
/// Frees the canvas node and its entire display list (`self.node.free()` / `BK_node_free`).
///
/// Returns `true` when this call actually freed the owned live node, or `false` if it was already freed (an earlier `free()`, or freeing an
/// ancestor node it was added to). Subsequent calls are safe no-ops returning `false`. Also detaches the node from any parent it was added to.
/// A `@kit.Context` that has rendered this canvas should be freed first (`ctx.free()`), or no longer render this canvas afterwards.
pub fn Canvas::free(self : Canvas) -> Bool {
  self.node.free()
}

///|
/// Returns the number of items currently in the display list (`@kit.canvas_count` / `BK_canvas_count`).
///
/// Counts stored slots, which may exceed the number of distinct `id`s if `add_item` was used to insert duplicate ids. Items past the last
/// slot have been removed by `truncate`. Returns `0` after `delete(-1)` or if the node has been freed. Cheap O(1) query.
pub fn Canvas::count(self : Canvas) -> Int {
  @kit.canvas_count(self.node)
}

///|
/// Inserts `item` or replaces the existing item with the same `item.id` (`@kit.canvas_set_item` / `BK_canvas_set_item`, upsert by id).
///
/// If an item with `item.id` exists, its slot is updated in place (keeping its position in draw order and damaging old + new bounds);
/// otherwise `item` is appended at the end (drawn last / on top). Item data is copied into C-owned item storage (`@kit` `CanvasItem` struct
/// itself need not be retained afterwards, and mutating your local `CanvasItem` later does not change the canvas until set again).
/// No-op if this `Canvas` node has been freed. Returns `Unit`.
pub fn Canvas::set_item(self : Canvas, item : @kit.CanvasItem) -> Unit {
  @kit.canvas_set_item(self.node, item)
}

///|
/// Appends `item` at the end of the display list **without checking or replacing existing ids** (`@kit.canvas_add_item` / `BK_canvas_add_item`).
///
/// Unlike `set_item` (and all typed builders `rect`/`text`/etc., which call `set_item`), duplicate `item.id` values are allowed to coexist:
/// `count()` grows by 1 every time. Later `delete(id)`, `raise_item(id, ...)` and id-based replacement act on the first matching id, so prefer
/// unique ids or `put_item` for predictable updates. Mainly useful for bulk/immediate rebuild patterns where indices are managed explicitly. Returns `Unit`.
pub fn Canvas::add_item(self : Canvas, item : @kit.CanvasItem) -> Unit {
  @kit.canvas_add_item(self.node, item)
}

///|
/// Overwrites the item at slot `index` in place (`@kit.canvas_put_item` / `BK_canvas_put_item`).
///
/// `index` is clamped to `0..count()`: `index == count()` appends a new item, `index < 0` is treated as `0`, and `0 <= index < count()` replaces that slot.
/// Designed for immediate-mode hosts rebuilding the list every frame by slot index: C reuses item buffers and skips assignment/redraw entirely
/// when the new item compares equal to the old one (`citem_same`), so unchanged items cost no repaint. Call `truncate(new_count)` after writing
/// slots `0..new_count-1` to drop leftover items from a previous longer frame. Note `put_item` does not match by `item.id` -- it writes by slot index.
///
/// Example:
/// ```mbt nocheck
/// let c = Canvas::new(width=100.0, height=50.0)
/// let fill = @kit.Rgba::rgb(0.9, 0.4, 0.1)
/// for frame in 0..<3 {
///   let bars = frame + 2
///   for i in 0..<bars {
///     let w = (i + 1).to_double() * 20.0
///     let it = @kit.CanvasItem::rect(i, 0.0, (i * 10).to_double(), w, 8.0, fill=fill)
///     c.put_item(i, it)
///   }
///   c.truncate(bars)
/// }
/// ignore(c.count())
/// let _ = c.free()
/// ()
/// ```
pub fn Canvas::put_item(self : Canvas, index : Int, item : @kit.CanvasItem) -> Unit {
  @kit.canvas_put_item(self.node, index, item)
}

///|
/// Drops items past `count` from the end of the display list (`@kit.canvas_truncate` / `BK_canvas_truncate`).
///
/// `count` is clamped by C to `0..count()` -- `truncate` only shrinks the list (never grows it, and negative `count` clears to `0`). Frees C storage
/// of removed items, damages their old rectangles, and invalidates the id index. Pair with `put_item` when rebuilding by slot index each frame.
/// Returns `Unit`; safe no-op on a freed canvas node.
pub fn Canvas::truncate(self : Canvas, count : Int) -> Unit {
  @kit.canvas_truncate(self.node, count)
}

///|
/// Deletes the item with `id`; passing `id < 0` clears the entire canvas (`@kit.canvas_delete` / `BK_canvas_delete`).
///
/// For `id >= 0`, removes the first item with that `id` (if present -- a missing `id` is a no-op; with duplicate ids inserted via `add_item`,
/// remaining duplicates stay until subsequent `delete(id)` calls). For `id < 0` (commonly `-1`), frees all items and resets `count()` to `0`.
/// Returns `Unit`. On a canvas with `hititems` enabled, removed items immediately stop hit-testing after the next damage/render cycle.
pub fn Canvas::delete(self : Canvas, id : Int) -> Unit {
  @kit.canvas_delete(self.node, id)
}

///|
/// Moves item `id` to the top (`to_top = true`) or bottom (`to_top = false`) of the display list (`@kit.canvas_raise` / `BK_canvas_raise`).
///
/// Items are painted in list order (`0` first = bottom/back, last index = top/front). `to_top = true` moves the item to the last index (drawn
/// last, on top of all other items); `to_top = false` moves it to index `0` (drawn first, behind all others). `id` is the item's `id` field
/// (first match if duplicated), **not** a slot index. No-op when no item has that `id` or the canvas is freed. Damages the affected area. Returns `Unit`.
pub fn Canvas::raise_item(self : Canvas, id : Int, to_top : Bool) -> Unit {
  @kit.canvas_raise(self.node, id, to_top)
}

///|
/// Upserts a rectangle item (`ItemKind::Rect`) with id `id` over `(x, y, w, h)` in canvas pixels.
///
/// Replaces any existing item with the same `id` in place, otherwise appends (via `set_item`). All coordinates and sizes are `Double` canvas pixels.
/// `fill` (default transparent, `a = 0` = no fill) fills the interior; `outline` (default transparent = no outline) strokes the border with stroke
/// thickness `width` pixels (default `0.0` -> C draws strokes of `width <= 0` at `1.0` px). Optional `radius` (`Double`, pixels, default `0.0`) rounds the corners.
/// Pass at least one of `fill` or `outline` with non-zero alpha (`a > 0`) or nothing is painted. Returns `Unit`; updates invalidate the canvas item bounds.
pub fn Canvas::rect(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double,
  radius? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::rect(
      id,
      x,
      y,
      w,
      h,
      fill?=fill,
      outline?=outline,
      width?=width,
      radius?=radius,
    ),
  )
}

///|
/// Upserts a rounded rectangle item (`ItemKind::RoundRect`) with id `id` over `(x, y, w, h)` in canvas pixels.
///
/// Positional `radius` is the corner radius in pixels (clamped by drawing as appropriate; `radius = 0` behaves square). Unlike `rect`, `radius` is required.
/// `fill` (default transparent = no fill) fills the interior; `outline` (default transparent = no border) strokes with thickness `width` (pixels; C uses `1.0` px when `width <= 0`).
/// Replaces an existing item with the same `id` in place, else appends. Returns `Unit`.
pub fn Canvas::round_rect(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::round_rect(
      id,
      x,
      y,
      w,
      h,
      radius,
      fill?=fill,
      outline?=outline,
      width?=width,
    ),
  )
}

///|
/// Upserts an ellipse / oval item (`ItemKind::Oval`) with id `id` inscribed in bounding box `(x, y, w, h)` in canvas pixels.
///
/// For a circle set `w == h`. `fill` (default transparent = no fill) fills the ellipse interior; `outline` (default transparent = no stroke) draws the
/// outline ring of thickness `width` pixels (`width <= 0`/omitted draws at `1.0` px). Replaces by `id` or appends via `set_item`. Returns `Unit`.
pub fn Canvas::oval(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::oval(
      id,
      x,
      y,
      w,
      h,
      fill?=fill,
      outline?=outline,
      width?=width,
    ),
  )
}

///|
/// Upserts an open polyline item (`ItemKind::Line`) with id `id` through `(x, y)` canvas-pixel points `pts`.
///
/// `pts` is an array of `(Double, Double)` points flattened into `coords` (copied by value). Draws connected straight segments between consecutive
/// points (needs at least 2 points to draw a segment; not closed back to `pts[0]` -- use `polygon` for a closed shape).
/// `color` sets the stroke colour (stored in item `fill` and used when `fill.a > 0`, falling back to item `outline` otherwise -- default when `color` is omitted is
/// transparent alpha `0`, which paints nothing, so pass a visible `color` with `a > 0`). `width` is stroke thickness in pixels (`<= 0`/omitted draws `1.0` px).
/// Upserts by `id`. Returns `Unit`.
pub fn Canvas::line(
  self : Canvas,
  id : Int,
  pts : Array[(Double, Double)],
  color? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(@kit.CanvasItem::line(id, pts, color?=color, width?=width))
}

///|
/// Upserts a closed polygon item (`ItemKind::Polygon`) with id `id` through `(x, y)` canvas-pixel vertices `pts`.
///
/// `pts` is flattened into `coords` (needs `pts.length() >= 3` for interior fill; C checks `np >= 3`). `fill` (default transparent, drawn only when `fill.a > 0`)
/// fills the polygon interior via even-odd polygon rasterization; `outline` (default transparent, drawn when `outline.a > 0`) strokes the closed boundary
/// (segments plus closing segment back to first point) with thickness `width` pixels (`width <= 0` -> `1.0` px). Upserts by `id`. Returns `Unit`.
pub fn Canvas::polygon(
  self : Canvas,
  id : Int,
  pts : Array[(Double, Double)],
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::polygon(id, pts, fill?=fill, outline?=outline, width?=width),
  )
}

///|
/// Upserts an arc / Tk-style pieslice item (`ItemKind::Arc`) with id `id` inside bounding box `(x, y, w, h)` in canvas pixels.
///
/// Angles are in **degrees** measured counter-clockwise from 3 o'clock: `start = 0.0` is 3 o'clock (`+x`), `start = 90.0` is 12 o'clock (`-y` on screen),
/// and `extent` is the signed sweep in degrees (positive sweeps counter-clockwise, negative clockwise). Radii are `(w/2, h/2)` centered in the box.
/// - `fill` (default transparent, drawn when `fill.a > 0`): fills a closed **pieslice** polygon (box center plus points along the arc).
/// - `outline` (default transparent, drawn when `outline.a > 0`): strokes only the curved arc segments (not the two radial edges) with width `width` pixels (`width <= 0` -> `1.0` px).
///
/// Upserts by `id` via `set_item`. Returns `Unit`.
pub fn Canvas::arc(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  start : Double,
  extent : Double,
  fill? : @kit.Rgba,
  outline? : @kit.Rgba,
  width? : Double
) -> Unit {
  self.set_item(
    @kit.CanvasItem::arc(
      id,
      x,
      y,
      w,
      h,
      start,
      extent,
      fill?=fill,
      outline?=outline,
      width?=width,
    ),
  )
}

///|
/// Upserts a text item (`ItemKind::Text`) with id `id`, string `text`, positioned relative to `(x, y)` in canvas pixels.
///
/// - `color` (optional): text colour (stored in `fill` and used when `a > 0`, else item `outline`); default is transparent `a = 0` which paints nothing -- pass a visible `color`.
/// - `anchor` (default `0`): `@kit.ANCHOR_*` bit mask (`@kit.ANCHOR_N = 1`, `ANCHOR_S = 2`, `ANCHOR_W = 4`, `ANCHOR_E = 8`) placing `(x, y)` relative to the measured text box:
///   `0` centers text on `(x, y)`; `W` (without `E`) makes `x` the left edge and `E` (without `W`) the right edge; `N` (without `S`) makes `y` the top of text and `S` (without `N`) the baseline.
///   Example: `anchor=@kit.ANCHOR_W | @kit.ANCHOR_N` anchors top-left at `(x, y)`.
/// - `size` (default `0.0`): font em size in pixels; `0` (or `<= 0` in C) uses kit's UI font size.
/// - `flags` (default `0`): font style bits (`@kit.FONT_BOLD` = `1`, `@kit.FONT_ITALIC` = `2`, `@kit.FONT_UNDERLINE` = `4`).
/// - `family` (optional): font family name (`None` = kit UI font). Strings are copied/interned by the C shim, so temporary strings are safe.
///
/// Text string is copied into C item storage. Upserts by `id`. Returns `Unit`.
pub fn Canvas::text(
  self : Canvas,
  id : Int,
  text : String,
  x : Double,
  y : Double,
  color? : @kit.Rgba,
  anchor? : Int,
  size? : Double,
  flags? : Int,
  family? : String
) -> Unit {
  self.set_item(
    @kit.CanvasItem::text(
      id,
      text,
      x,
      y,
      color?=color,
      anchor?=anchor,
      size?=size,
      flags?=flags,
      family?=family,
    ),
  )
}

///|
/// Upserts an image item (`ItemKind::Image`) with id `id` from raw **straight-alpha RGBA8** pixels `px` (`R, G, B, A` byte order in memory, not premultiplied).
///
/// Pixel buffer rules (enforced in `mbx_canvas_apply` before touching C item storage): `iw` and `ih` are source pixel dimensions and must be positive
/// (`<= 100000000`) and `px` must contain at least `iw * ih * 4` bytes. If `px` is too short or `iw`/`ih` are non-positive, the shim returns early and
/// **the entire item update is silently ignored** (an existing item with the same `id` is left unchanged). Valid `px` bytes are **copied** into C storage,
/// so `px` can be reused or dropped immediately after the call.
///
/// Destination box `(x, y, w, h)` is in canvas pixels. Shared image options:
/// - `fit?` (`@kit.Fit`, default `Fill`): how pixels scale into the box (`Fill` stretches ignoring aspect ratio, `Contain` fits inside preserving aspect,
///   `Cover` fills cropping overflow, `None` intrinsic size, `ScaleDown` smaller of `None` and `Contain`).
/// - `frame?` (default `0`): animated frame selector (`0` plays animation; for static `image_pixels` irrelevant).
/// - `fade?` (`Double`, default `0.0`): fade-out opacity factor where `0.0` = fully opaque and `1.0` = invisible/not drawn (handy for cross-fades without rebuilding pixels).
/// - `no_hit?` (`Bool`, default `false`): on a canvas with `"hititems"` enabled, `true` lets pointer hits pass through this item.
///
/// Contrast with `Painter::image`, which takes **premultiplied `0xAARRGGBB`** pixels instead. Upserts by `id` via `set_item`. Returns `Unit`.
pub fn Canvas::image_pixels(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  px : Bytes,
  iw : Int,
  ih : Int,
  fit? : @kit.Fit,
  frame? : Int,
  fade? : Double,
  no_hit? : Bool
) -> Unit {
  self.set_item(
    @kit.CanvasItem::image(
      id,
      x,
      y,
      w,
      h,
      @kit.ImageSource::Pixels(px, iw, ih),
      fit?=fit,
      frame?=frame,
      fade?=fade,
      no_hit?=no_hit,
    ),
  )
}

///|
/// Upserts an image item (`ItemKind::Image`) with id `id` sourced from a decoded `@kit.ImBuf` `buf` into box `(x, y, w, h)` in canvas pixels.
///
/// `buf` is a decoded image/animation buffer (`@kit.ImBuf`, for example from `@kit.ImBuf::load` or `ImBuf::decode`). The C canvas borrows `buf`'s C pointer
/// (`ImageSource::ImBuf`) rather than copying pixels, while `@kit`'s keep-alive table retains the `ImBuf` wrapper on the MoonBit side so GC does not collect it.
/// Lifetime rules:
/// - Do not call `buf.free()` while the item still references it -- call `self.delete(id)` (or `self.free()`) first; explicit `buf.free()` frees C memory even while `@kit` retains the wrapper.
/// - `@kit`'s keep-alive entries for a canvas are cleared on `delete(id)`, `delete(-1)` or `Node::free` of the canvas node; replacing items via `set_item`/`put_item`
///   or `truncate` intentionally over-retains earlier `ImBuf` references until one of those calls (leak-safe, never premature free).
///
/// `fit` defaults to `Fit::Fill` when omitted; `frame` (`0` plays animation using frame delays and loops as file specifies, paused while off screen; `n > 0` pauses on frame `n - 1`),
/// `fade` (`0.0` opaque .. `1.0` invisible) and `no_hit` (default `false`, pass-through on `hititems` canvases) match `image_pixels`. Returns `Unit`.
pub fn Canvas::image_buf(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  buf : @kit.ImBuf,
  fit? : @kit.Fit,
  frame? : Int,
  fade? : Double,
  no_hit? : Bool
) -> Unit {
  self.set_item(
    @kit.CanvasItem::image(
      id,
      x,
      y,
      w,
      h,
      @kit.ImageSource::ImBuf(buf),
      fit?=fit,
      frame?=frame,
      fade?=fade,
      no_hit?=no_hit,
    ),
  )
}

///|
/// Upserts an image item (`ItemKind::Image`) with id `id` loaded from file path or source string `src` fitted into `(x, y, w, h)` in canvas pixels.
///
/// `src` is an image file path or image source string resolved through kit's image cache (decoded lazily/at draw at the target box size; string is copied
/// by C). `fit` defaults to `Fit::Fill` when omitted (note `fit` is embedded in `ImageSource::Source` and applied to item `fit`), scaling the decoded image
/// into the box. `frame` (`Int`, default `0`): `0` plays animated formats (GIF/WebP/etc.) advancing frames by their delays and looping per file settings (paused
/// while off screen); `n > 0` shows frame `n - 1` paused. `fade` (`0.0` opaque .. `1.0` invisible, default `0.0`) and `no_hit` (default `false`) behave as in `image_pixels`.
/// File-backed images that cannot be decoded paint nothing (no error return). Upserts by `id` via `set_item`. Returns `Unit`.
pub fn Canvas::image_source(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  src : String,
  fit? : @kit.Fit,
  frame? : Int,
  fade? : Double,
  no_hit? : Bool
) -> Unit {
  self.set_item(
    @kit.CanvasItem::image(
      id,
      x,
      y,
      w,
      h,
      @kit.ImageSource::Source(src, fit.unwrap_or(@kit.Fill)),
      fit?=fit,
      frame?=frame,
      fade?=fade,
      no_hit?=no_hit,
    ),
  )
}

///|
/// Upserts a GPU shader effect item (`ItemKind::Effect`) with id `id` over box `(x, y, w, h)` in canvas pixels.
///
/// `effect` is the **raw integer effect id** (`> 0`, from `ShaderEffect::id()` or `@kit.Effect::id()`), **not** a `ShaderEffect` object. When the canvas is painted on a
/// GPU renderer, kit runs that shader over the box in list order, sampling `inputs` and uniforms `floats`. On a software raster, missing compiler or shader compile
/// error, kit draws the `fallback` image instead (or nothing if no `fallback` was given), so canvas frames stay deterministic without host-side branching.
///
/// Parameters and units:
/// - `inputs?` (`Array[Int]`, default `[]`): **raw BUI texture ids** (`tex.id()` on `@kit.Texture` -- an array of `Int`, not `Array[@kit.Texture]`); capped at 8 (`BUI_EFFECT_MAX_INPUTS`), remaining slots `0`.
/// - `floats?` (`Array[Double]`, default `[]`): `U[...]` float uniforms (converted to `Float` and copied; capped at 256 `BUI_EFFECT_MAX_FLOATS`; missing uniforms read as `0`).
/// - `fallback?` (`Bytes`) with `fallback_w?` and `fallback_h?` (`Int`): straight-alpha RGBA8 pixels (`R,G,B,A` in memory, `fallback_w * fallback_h * 4` bytes) drawn instead when GPU cannot run the shader.
///   **Sharp edge**: when `fallback` is `Some`, C shim `mbx_canvas_apply` validates `fallback_w`/`fallback_h` and byte length as a `rgba` source -- if you omit `fallback_w` or
///   `fallback_h` (they default to `0`) or pass a short buffer, the shim rejects and **ignores the entire item update** (item is not added/replaced). Always supply matching positive dimensions.
///   The fallback is fitted into the box with item's default `fit` (`Fit::Fill` -- stretched to fill the box). Pixel bytes are copied by C.
/// - `fade?` (`0.0` default .. `1.0` invisible): image fade-out amount (applies to fallback image rendering; does not fade shader alpha). `no_hit?` (default `false`): pointer pass-through on `hititems` canvases.
///
/// Keep the owning `ShaderEffect` alive until replacing/removing this item and call `eff.free()` only after removing the canvas item or when no longer referencing `eff.id()`.
/// Upserts by `id` via `set_item`. Returns `Unit`.
pub fn Canvas::effect(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  effect : Int,
  inputs? : Array[Int],
  floats? : Array[Double],
  fallback? : Bytes,
  fallback_w? : Int,
  fallback_h? : Int,
  fade? : Double,
  no_hit? : Bool
) -> Unit {
  let fb : @kit.ImageSource? = match fallback {
    Some(px) =>
      Some(
        @kit.ImageSource::Pixels(
          px,
          fallback_w.unwrap_or(0),
          fallback_h.unwrap_or(0),
        ),
      )
    None => None
  }
  self.set_item(
    @kit.CanvasItem::effect(
      id,
      x,
      y,
      w,
      h,
      effect,
      inputs?=inputs,
      floats?=floats,
      fallback?=fb,
      fade?=fade,
      no_hit?=no_hit,
    ),
  )
}

///|
/// Upserts an offscreen render-target pass item (`ItemKind::Pass`) with id `id` targeting texture `target`.
///
/// Forwards to `@kit.CanvasItem::pass` via `set_item` (passing `fill?=fill` and `floats?=floats` through unchanged). A `Pass` item is **never drawn into the canvas itself**:
/// it renders into an offscreen render-target texture (`target` = raw BUI texture id, e.g. `rt.id()` from a `RenderTarget` or `GpuTarget`). During full canvas redraws on a GPU
/// raster, passes run in display-list order (place `Pass` items earlier in the list than `effect` items that sample their output so subsequent items read the fresh target),
/// once per such frame, and do nothing on software rasters or for `effect_target <= 0` / `hidden`. The `(x, y, w, h)` box here is canvas-space bookkeeping coordinates --
/// the pass always covers **all** of `target` (`BUI_raster_effect_to` when `effect != 0`, or `BUI_raster_target_clear` when `effect == 0`).
///
/// Parameters:
/// - `target` (`Int`): destination BUI render-target texture id (`RenderTarget::id()` / `GpuTarget::id()` / `@kit.Target::id()`). Must outlive the pass item.
/// - `effect?` (`Int`, default `0`): raw shader effect id (`ShaderEffect::id()`) run over `target`. When `effect == 0`, C `canvas_pass` clears `effect_target` via
///   `BUI_raster_target_clear` with the first 4 floats of `effect_floats` (requires `effect_floats` to have **at least 4** entries, otherwise C does nothing).
/// - `inputs?` (`Array[Int]`): raw BUI texture ids sampled by the shader (`tex.id()`), up to 8 (extra entries capped in C shim).
/// - `floats?` (`Array[Double]`): shader `U` uniforms forwarded to `effect_floats` (up to 256), or raw clear RGBA floats when `effect == 0`. Explicit `floats` always
///   take precedence over `fill` (pass `floats=[r, g, b, a]` for raw channel clears in the style of `RenderTarget::clear` / `raster.target_clear`).
/// - `fill?` (`@kit.Rgba`): stored in item `fill` and forwarded to `@kit.CanvasItem::pass`. When `effect == 0` and `floats` is omitted, `@kit.CanvasItem::pass` maps
///   `fill` into `effect_floats = [fill.r, fill.g, fill.b, fill.a]`, so passing `fill` alone clears `target` to `fill`. When `effect != 0` or when neither `floats`
///   nor `fill` is given, `effect_floats` is `[]` -- a bare call with `effect == 0` and neither `floats` nor `fill` is therefore a clear no-op.
///
/// `BUI_raster_target_clear` writes the 4 floats **raw** (no premultiplication and no `0..1` clamping). Passes execute on GPU rasters during whole-canvas redraws only.
/// `Pass` items also skip equality-based redraw elision in C (`citem_same` returns false for `Pass`/`Effect`), so they re-run each full canvas repaint. Returns `Unit`.
pub fn Canvas::pass(
  self : Canvas,
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  target : Int,
  effect? : Int,
  inputs? : Array[Int],
  floats? : Array[Double],
  fill? : @kit.Rgba
) -> Unit {
  self.set_item(
    @kit.CanvasItem::pass(
      id,
      x,
      y,
      w,
      h,
      target,
      effect?=effect,
      inputs?=inputs,
      floats?=floats,
      fill?=fill,
    ),
  )
}

///|
/// Upserts a CSS outer box-shadow item (`ItemKind::Shadow`) with id `id`.
///
/// Models a CSS `box-shadow` outer shadow in canvas pixel coordinates (`@kit.Rect` has `Int` `x, y, w, h` fields):
/// - `shadow`: the shadow's own rectangle with offset (and spread, if any) **already applied** by the caller.
/// - `box`: the casting element's rectangle -- the shadow is painted **only outside** this box (CSS outer-shadow semantics).
/// - `radius` (`Double`, px): corner radius of the shadow rectangle `shadow`.
/// - `box_radius` (`Double`, px): corner radius of the casting box `box` (stored in `CanvasItem.size`).
/// - `blur` (`Double`, px): Gaussian blur sigma (stored in `CanvasItem.width`; `0` = hard-edged shadow, effective blur reach ~`3 * blur` px).
/// - `color` (`@kit.Rgba`): shadow colour -- painted only when `color.a > 0` (`fill` alpha check in C).
///
/// All rectangles and radii/sigma are in canvas pixels. Upserts by `id` via `set_item`. Returns `Unit`.
pub fn Canvas::shadow(
  self : Canvas,
  id : Int,
  shadow : @kit.Rect,
  box : @kit.Rect,
  radius : Double,
  box_radius : Double,
  blur : Double,
  color : @kit.Rgba
) -> Unit {
  self.set_item(
    @kit.CanvasItem::shadow(id, shadow, box, radius, box_radius, blur, color),
  )
}

// ---- Painter ---------------------------------------------------------------

///|
/// Immediate-mode drawing helper wrapping a `@kit.Raster` (used in custom `draw` callbacks, `IslandHost::new(draw=...)` backgrounds, and direct raster painting).
///
/// `Painter` forwards every method to the underlying `@kit.Raster` (`BUI_raster_*` immediate functions): drawing happens **immediately** onto the raster
/// pixels at the moment of each call (no retained list -- contrast with `Canvas`, which stores items on a kit node to render later). All shape coordinates
/// and sizes are `Double` raster pixels (`(0, 0)` top-left of the raster); `clip`/`clear` take integer pixel rectangles. Colours are straight-alpha `@kit.Rgba`
/// (`r, g, b, a` in `0.0..1.0`); drawing blends source-over within the raster's current clip rectangle unless the method says otherwise.
///
/// Ownership: `Painter` does not own `raster` and has no `free()` method -- never free `raster` while still drawing, and free `raster` yourself afterwards
/// (or let the render callback's owner manage it). Inside a `CustomClass`/`IslandHost` `draw` callback, treat painting as pure: draw with `Painter` only,
/// and do not free the raster or pump input/render recursively.
///
/// Example:
/// ```mbt nocheck
/// let raster = @kit.Raster::new(120, 60).unwrap()
/// let p = Painter::new(raster)
/// p.clip(4, 4, 112, 52)
/// p.fill_rect(0.0, 0.0, 120.0, 60.0, @kit.Rgba::rgb(0.1, 0.1, 0.14))
/// p.round_rect(10.0, 10.0, 50.0, 40.0, 6.0, @kit.Rgba::rgb(0.2, 0.5, 0.9))
/// p.circle(85.0, 30.0, 12.0, @kit.Rgba::rgb(0.9, 0.4, 0.2), line_width=3.0)
/// p.line(0.0, 58.0, 120.0, 58.0, @kit.Rgba::rgb(0.8, 0.8, 0.8), width=2.0)
/// p.clip_none()
/// let drawn_w = p.text("Hi", 62.0, 24.0, 14.0, @kit.Rgba::rgb(1.0, 1.0, 1.0))
/// ignore(drawn_w)
/// let px = raster.pixels()
/// ignore(px)
/// let _ = raster.free()
/// ()
/// ```
pub struct Painter {
  priv raster : @kit.Raster
}

///|
/// Wraps `raster` in an immediate-mode drawing helper (`Painter`); the caller retains ownership of `raster`.
///
/// Does not take ownership, copy pixels or allocate a buffer -- all subsequent `Painter` calls draw directly onto `raster`. `raster` is not freed when
/// `Painter` goes out of scope (no finalizer on `Painter`); free `raster` yourself with `raster.free()` when done (or leave borrowed rasters alone).
/// Setting a clip via `p.clip(...)` changes `raster`'s clip state shared with `raster` -- reset with `p.clip_none()` after scoped drawing.
pub fn Painter::new(raster : @kit.Raster) -> Painter {
  { raster: raster }
}

///|
/// Returns the underlying `@kit.Raster` being drawn on.
///
/// Returns the same raster handle passed to `Painter::new` (borrowed reference for inspection or calling `@kit.Raster` methods like `pixels()`,
/// `width()`, `height()`, `set_font`, `set_alpha` or `effect`). Ownership stays with the original owner -- do not call `raster.free()` on it from a shared callback.
pub fn Painter::raster(self : Painter) -> @kit.Raster {
  self.raster
}

///|
/// Fills axis-aligned rectangle `(x, y, w, h)` with `color` (`BUI_raster_fill_rect` via `raster.fill_rect`), within the current clip.
///
/// `x`, `y`, `w`, `h` are `Double` raster pixels (non-positive `w`/`h` draw nothing). `color` is straight-alpha `@kit.Rgba` (`0.0..1.0`) blended source-over.
/// Does not modify `raster`'s clip or font state. Returns `Unit`.
pub fn Painter::fill_rect(
  self : Painter,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  color : @kit.Rgba
) -> Unit {
  self.raster.fill_rect(x, y, w, h, color)
}

///|
/// Fills a rounded rectangle `(x, y, w, h)` with corner radius `radius` and colour `color` (`raster.round_rect`).
///
/// Coordinates and `radius` are in raster pixels (`radius` corner radius, `0` square corners); `color` is straight-alpha `@kit.Rgba` blended source-over
/// within the current clip. Draws fill only (for a border, follow with `frame_rect` or stroke on `Canvas`). Returns `Unit`.
pub fn Painter::round_rect(
  self : Painter,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  color : @kit.Rgba
) -> Unit {
  self.raster.round_rect(x, y, w, h, radius, color)
}

///|
/// Strokes a rectangle outline at `(x, y, w, h)` of stroke thickness `width` pixels in `color` (`raster.frame_rect`).
///
/// `x`, `y`, `w`, `h` and `width` (thickness, pixels) are `Double` raster pixels. Draws the border only (interior is left untouched), within the current clip.
/// Returns `Unit`.
pub fn Painter::frame_rect(
  self : Painter,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  width : Double,
  color : @kit.Rgba
) -> Unit {
  self.raster.frame_rect(x, y, w, h, width, color)
}

///|
/// Draws a disc or ring centered at `(cx, cy)` with radius `radius` pixels in `color` (`raster.circle`).
///
/// `cx`, `cy` are center coordinates and `radius` the radius in raster pixels. `line_width` (optional, default `0.0`) is passed to `raster.circle`'s stroke width:
/// when `line_width <= 0` (default) it fills a solid disc; when `line_width > 0` it draws a ring outline of that stroke thickness in pixels instead of filling.
/// Within current clip; returns `Unit`.
pub fn Painter::circle(
  self : Painter,
  cx : Double,
  cy : Double,
  radius : Double,
  color : @kit.Rgba,
  line_width? : Double
) -> Unit {
  self.raster.circle(cx, cy, radius, line_width.unwrap_or(0.0), color)
}

///|
/// Draws a line segment from `(x1, y1)` to `(x2, y2)` in `color` with stroke thickness `width` pixels (`raster.line`).
///
/// Coordinates and `width` are in raster pixels; `width` defaults to `1.0` when omitted. Straight-alpha `color` blended source-over within the current clip. Returns `Unit`.
pub fn Painter::line(
  self : Painter,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  color : @kit.Rgba,
  width? : Double
) -> Unit {
  self.raster.line(x1, y1, x2, y2, width.unwrap_or(1.0), color)
}

///|
/// Draws a filled (even-odd rule), anti-aliased polygon through `pts` in `color` (`raster.polygon` / `BUI_raster_polygon`).
///
/// `pts` is an array of `(Double, Double)` vertices in raster pixels (converted to flat float coordinates; array copied for the call). Interior fill only,
/// drawn with even-odd winding (self-intersecting polygons leave alternating overlaps unfilled) and anti-aliased edges. `color` is straight-alpha `@kit.Rgba`.
/// Does not stroke an outline -- draw `line` segments or use `Canvas::polygon` for outlines. Returns `Unit`.
pub fn Painter::polygon(
  self : Painter,
  pts : Array[(Double, Double)],
  color : @kit.Rgba
) -> Unit {
  self.raster.polygon(pts, color)
}

///|
/// Fills `(x, y, w, h)` with a bilinear gradient of four corner colours (`raster.gradient` / `BUI_raster_gradient`).
///
/// Corners in positional order: `tl` (top-left), `tr` (top-right), `br` (bottom-right), `bl` (bottom-left). Colour at each interior pixel is the bilinear blend
/// of the four corner `@kit.Rgba` values (straight-alpha floats passed to C). Box `(x, y, w, h)` is in raster pixels, within current clip. Returns `Unit`.
pub fn Painter::gradient(
  self : Painter,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  tl : @kit.Rgba,
  tr : @kit.Rgba,
  br : @kit.Rgba,
  bl : @kit.Rgba
) -> Unit {
  self.raster.gradient(x, y, w, h, tl, tr, br, bl)
}

///|
/// Draws `text` with baseline at `y` and pen start at `x` at em size `size` pixels in `color`, returning the drawn width in pixels (`raster.text` / `BUI_raster_text`).
///
/// - `text`: UTF-8 string; `x` is pen start and `y` is the **baseline** y (not top of text) in raster pixels; `size` is em size in pixels.
/// - `color`: straight-alpha `@kit.Rgba` text colour.
/// - `family` and `flags` font state rule (from `@kit.Raster::text`): `flags` (`@kit.FONT_BOLD` = `1`, `FONT_ITALIC` = `2`, `FONT_UNDERLINE` = `4`, default `0`) is applied
///   **only together with `family`**: when `family` is `Some(f)` this call updates the raster's current font to `(f, flags.unwrap_or(0))` **and leaves it set for subsequent draws**;
///   when `family` is `None`, `flags` is ignored and the raster's previously selected font `(family, flags)` is used and left unchanged.
///
/// Returns the drawn text width in pixels (`Int`, as returned by C `BUI_raster_text`). Drawing respects the current clip. Does not ellipsize or wrap -- for ellipsizing to a width budget use `raster().text_fit(...)`.
pub fn Painter::text(
  self : Painter,
  text : String,
  x : Double,
  y : Double,
  size : Double,
  color : @kit.Rgba,
  family? : String,
  flags? : Int
) -> Int {
  self.raster.text(text, x, y, size, color, flags?=flags, family?=family)
}

///|
/// Blends premultiplied `0xAARRGGBB` image pixels `px` (`iw` x `ih` source image) into destination rectangle `(x, y, w, h)` on the raster (`raster.image` / `BUI_raster_image`).
///
/// **Pixel format**: `px` uses `BUI_PIXMAP_ARGB` (`BUI_PIXMAP_ARGB = 0` passed by `@kit.Raster::image`): premultiplied `0xAARRGGBB` `uint32` words, row-major top-down,
/// `iw * ih * 4` bytes total (`[B, G, R, A]` byte offsets on little-endian x86/x64). This differs from `Canvas::image_pixels` and `image_buf`, which take **straight-alpha RGBA8**!
/// Destination `(x, y, w, h)` is in raster pixels (scaled into it); source-over blend of premultiplied colors times `alpha` (1:1 whole-pixel placement is an exact copy).
/// Buffers shorter than `iw * ih * 4` (or non-positive `iw`/`ih` byte size) are rejected safely by `wrapper_manual.c` without drawing.
///
/// - `src?` (`@kit.Rect`, optional): source sub-rectangle in source pixels (`x`, `y`, `w`, `h` integers); `None` uses the whole `iw` x `ih` image.
/// - `alpha?` (`Double`, default `1.0`): opacity multiplier applied on top of the image's own premultiplied alpha.
/// - `nearest?` (`Bool`, default `false`): `true` uses nearest-texel sampling (`BUI_IMAGE_NEAREST`, crisp pixelated scaling); `false` uses bilinear filtering.
///
/// Does not retain `px` after the call (pixels are consumed/uploaded synchronously by the raster draw). Returns `Unit`.
pub fn Painter::image(
  self : Painter,
  px : Bytes,
  iw : Int,
  ih : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  src? : @kit.Rect,
  alpha? : Double,
  nearest? : Bool
) -> Unit {
  self.raster.image(
    x,
    y,
    w,
    h,
    px,
    iw,
    ih,
    src?=src,
    alpha?=alpha,
    nearest?=nearest,
  )
}

///|
/// Sets the raster's clip rectangle to integer pixel box `(x, y, w, h)` (`raster.set_clip` / `BUI_raster_set_clip`).
///
/// `x`, `y`, `w`, `h` are `Int` pixels (intersected with raster bounds by C). Subsequent drawing -- including `fill_rect`, `clear` and widget rendering into the same
/// raster -- is restricted to this rectangle. When `w <= 0` or `h <= 0`, C **removes** the clip (draws unclipped again).
/// Important: this replaces the raster's single current clip rather than stacking on a previous clip. Always call `clip_none()` after a scoped clip so you do not leak
/// the clip into later painting on the shared raster. Returns `Unit`.
pub fn Painter::clip(self : Painter, x : Int, y : Int, w : Int, h : Int) -> Unit {
  self.raster.set_clip(x, y, w, h)
}

///|
/// Removes the current clip rectangle from the raster (`raster.set_clip_none()`, implemented as `set_clip(0, 0, 0, 0)`).
///
/// Subsequent drawing on this `Painter`'s raster is no longer restricted by a previous `p.clip(...)` call (only raster bounds and any outer render-pass handling apply).
/// Pair with `clip` when drawing inside custom regions. Returns `Unit`.
pub fn Painter::clip_none(self : Painter) -> Unit {
  self.raster.set_clip_none()
}

///|
/// Sets pixels in integer rectangle `(x, y, w, h)` to transparent zero (`0x00000000`), within the current clip (`raster.clear` / `BUI_raster_clear`).
///
/// `x`, `y`, `w`, `h` are `Int` pixel coordinates and sizes. Sets alpha and colour bytes to `0` (true transparent clear, **not** a paint with an opaque background colour),
/// intersected with the current raster clip (if you set a clip earlier with `clip`, only that clipped intersection is cleared -- call `clip_none()` first to clear a full rect).
/// On `IslandHost`'s premultiplied-alpha internal raster this is what produces fully transparent pixels. Returns `Unit`.
pub fn Painter::clear(self : Painter, x : Int, y : Int, w : Int, h : Int) -> Unit {
  self.raster.clear(x, y, w, h)
}
