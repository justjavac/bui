// Canvas display lists: a "canvas" node holds items drawn in order
// (C: BK_canvas_set_item/add_item/put_item/truncate/delete/raise/count,
//  BKCanvasItem, BK_ITEM_*, BK_FIT_*, BK_ANCHOR_*).

///|
/// The kinds of item a canvas display list can hold (`BK_ITEM_*`).
///
/// Items belong to a `"canvas"` node (`Node::new(NodeKind::Canvas)`) and are
/// painted in display-list order (index `0` first / bottom-most, later indices
/// on top), clipped to the canvas node's rectangle. Convert to/from the C
/// integer code with `ItemKind::to_int` and `ItemKind::from_int`. Prefer the
/// `CanvasItem::rect` / `oval` / `line` / `polygon` / `arc` / `text` / `image` /
/// `round_rect` / `effect` / `pass` / `shadow` constructors, which also fill
/// `coords` and kind-specific fields correctly.
pub(all) enum ItemKind {
  /// Axis-aligned rectangle (`BK_ITEM_RECT`, C code `0`). `coords` are two
  /// corner points `(x0, y0, x1, y1)` (2 points = 4 numbers). Filled with
  /// `fill` when `fill.a > 0` and outlined with `outline` when `outline.a > 0`
  /// (`width` stroke px). When `radius > 0` a `Rect` item draws rounded too.
  Rect
  /// Ellipse inscribed in the item's bounding box (`BK_ITEM_OVAL`, C code `1`).
  /// `coords` hold `(x0, y0, x1, y1)` corners of the box; center and radii are
  /// derived from the box. `fill` fills interior when `a > 0`; `outline`
  /// strokes an ellipse ring of `width` px when `outline.a > 0`.
  Oval
  /// Open polyline through `coords` pairs `(x0, y0, x1, y1, ...)`
  /// (`BK_ITEM_LINE`, C code `2`; not closed back to the first point). Stroked
  /// with `fill` when `fill.a > 0`, otherwise `outline` (`width` px, `0` ->
  /// 1 px). Needs at least 2 points to draw any segment. For pointer hits its
  /// hit box gets at least ~3 px of half-thickness around the line.
  Line
  /// Polygon through `coords` pairs `(x0, y0, ...)` (`BK_ITEM_POLYGON`, C code
  /// `3`). `fill` fills the even-odd polygon when `a > 0` and at least 3 points
  /// are given; `outline` strokes a **closed** polyline (last point connected
  /// back to first) of `width` px when `outline.a > 0`.
  Polygon
  /// Text string (`BK_ITEM_TEXT`, C code `4`) from `text` at the single point
  /// `(x, y)` in `coords` (`coords` = `[x, y]`). Positioned by `anchor`
  /// (`0` = centered on `(x, y)`), sized by `size` px (`0` = UI font size),
  /// styled by `text_flags` (`FONT_*`) and `family`, drawn with `fill` when
  /// `fill.a > 0` else `outline` — set at least one non-transparent colour.
  Text
  /// Tk-style pieslice / arc sector inside the item box (`BK_ITEM_ARC`, C code
  /// `5`). `coords` are `(x0, y0, x1, y1)` bounding box corners; `start` and
  /// `extent` are degrees counter-clockwise from 3 o'clock. `fill` fills the
  /// closed sector (center + arc) when `a > 0`; `outline` strokes only the
  /// curved arc rim (not the two radial edges) when `outline.a > 0`.
  Arc
  /// Image item (`BK_ITEM_IMAGE`, C code `6`) sourced from `rgba`+`iw`+`ih`,
  /// `imbuf`, `src` or `video` (exactly one source set — see `ImageSource`).
  /// With 4 `coords` values `(x0, y0, x1, y1)` the image is fitted into that
  /// box by `fit`; with 2 `coords` values it is drawn at intrinsic size placed
  /// by `anchor`. `frame` controls animation play/pause, `fade` opacity fade,
  /// `no_hit` pointer pass-through and `hidden` visibility. Drawn with
  /// premultiplied source-over alpha (`1 - fade`).
  Image
  /// Rounded rectangle (`BK_ITEM_ROUNDRECT`, C code `7`) over `(x0, y0, x1, y1)`
  /// in `coords` with `radius` corner radius in canvas pixels. Same `fill` /
  /// `outline` / `width` painting rules as `Rect` (draws via rounded widget
  /// base when fill+outline or `radius` given).
  RoundRect
  /// GPU shader effect over the box `(x0, y0, x1, y1)` (`BK_ITEM_EFFECT`, C
  /// code `8`): runs effect id `effect` (`Effect::id()`) sampling texture ids
  /// `effect_inputs` and reading `effect_floats`. Where no GPU can run it
  /// (software raster, no shader compiler, compile error), falls back to
  /// drawing the item's image source (like `Image`, fitted by `fit`, alpha
  /// `1 - fade`) if one is set — otherwise draws nothing.
  Effect
  /// Offscreen render-target pass (`BK_ITEM_PASS`, C code `9`); **not** drawn
  /// into the canvas itself. Runs `effect` over the whole `effect_target`
  /// texture (or clears it from `effect_floats[0..4]` via
  /// `BUI_raster_target_clear` when `effect == 0` and `n_effect_floats >= 4` —
  /// C never reads `it.fill`; `CanvasItem::pass` maps `fill` into
  /// `effect_floats` when `floats` is omitted) once per whole-canvas redraw
  /// frame, in list order, on GPU rasters only. `coords` holds 4 box values
  /// belonging to the canvas's coordinate space (not used as a target
  /// sub-rectangle — the whole target is written).
  Pass
  /// CSS outer box-shadow (`BK_ITEM_SHADOW`, C code `10`). Uses 8 `coords`
  /// values (`shadow x0 y0 x1 y1` then casting `box x0 y0 x1 y1`), `radius` =
  /// shadow box corner radius px, `size` = casting box corner radius px,
  /// `width` = Gaussian blur sigma px (`0` = hard edge) and `fill` = shadow
  /// colour (`fill.a > 0` required). Drawn only outside the rounded casting
  /// box. Build with `CanvasItem::shadow`.
  Shadow
}

///|
/// Returns the C `BK_ITEM_*` integer code of this item kind (`0` for `Rect`,
/// `1` `Oval`, `2` `Line`, `3` `Polygon`, `4` `Text`, `5` `Arc`, `6` `Image`,
/// `7` `RoundRect`, `8` `Effect`, `9` `Pass`, `10` `Shadow`).
///
/// `CanvasItem` application already calls `item.kind.to_int()` for you; use
/// this for raw `@bui` calls or inspecting C item type codes.
pub fn ItemKind::to_int(self : ItemKind) -> Int {
  match self {
    Rect => 0
    Oval => 1
    Line => 2
    Polygon => 3
    Text => 4
    Arc => 5
    Image => 6
    RoundRect => 7
    Effect => 8
    Pass => 9
    Shadow => 10
  }
}

///|
/// Decodes a C `BK_ITEM_*` integer code back into an `ItemKind` (`0` -> `Rect`,
/// `1` -> `Oval`, ..., `10` -> `Shadow`).
///
/// Unknown values (negative numbers or `11` and above) fall back to `Rect`
/// rather than failing. Inverse of `ItemKind::to_int` on all valid codes.
pub fn ItemKind::from_int(v : Int) -> ItemKind {
  match v {
    1 => Oval
    2 => Line
    3 => Polygon
    4 => Text
    5 => Arc
    6 => Image
    7 => RoundRect
    8 => Effect
    9 => Pass
    10 => Shadow
    _ => Rect
  }
}

///|
/// Where an image item (`ImageSource`) gets its pixels from, used by
/// `CanvasItem::image(..., source)` and `CanvasItem::effect(..., fallback=...)`.
///
/// **Exactly one source per item**: `CanvasItem` stores each source in a
/// separate field (`rgba`/`iw`/`ih`, `imbuf`, `src` or `video`) and C validates
/// that an image/effect item has **exactly one** non-null source
/// (`citem_assign` clears the image reference if zero or more than one source
/// is non-null). The constructors set only the matching field for you; when
/// mutating fields manually afterwards, clear the other source fields. Also
/// for `Pixels`, `rgba` must have `iw > 0`, `ih > 0` and at least `iw * ih * 4`
/// bytes or `@bui`'s C shim silently drops the whole item call.
pub(all) enum ImageSource {
  /// Straight RGBA8 pixel bytes (`w * h * 4` bytes in `R, G, B, A` order with
  /// straight alpha — `Pixels(bytes, w, h)` payload order is `(rgba, w, h)`).
  /// Copied by C into a kit-owned `ImBuf` during the `canvas_*` call and
  /// premultiplied internally, so the caller's `Bytes` can be reused or
  /// dropped immediately after `canvas_set_item`/`add_item`/`put_item`
  /// returns. Sets `rgba`, `iw` and `ih` on the `CanvasItem`. Width/height
  /// must be positive (`<= 100000000`).
  Pixels(Bytes, Int, Int)
  /// A decoded `ImBuf` (`ImBuf(buf)`), **borrowed** by C (the kit does not take
  /// ownership of the `BKImBuf`). `@kit` keeps the wrapper alive in its
  /// per-canvas keep-alive table until `canvas_delete(id)` for the item id,
  /// `canvas_delete(canvas, -1)` (clear all), or freeing the canvas node
  /// itself — note replacing/truncating alone does not drop old keep-alive
  /// entries. **Never call `buf.free()` while the item may still be on the
  /// canvas**: explicit `.free()` frees the C buffer immediately and leaves
  /// C's borrowed pointer dangling. Sets `imbuf` on the `CanvasItem`.
  ImBuf(ImBuf)
  /// A local image file path decoded asynchronously through the shared image
  /// cache (`Source(path, fit)`), fitted into the item box by `fit`.
  /// `path` is a local filesystem path read from disk by the cache workers
  /// (`imb_read_file`), not a network URL. When passed to `CanvasItem::image`,
  /// `Source`'s `fit` sets `it.fit` (and the optional `fit=` argument of
  /// `CanvasItem::image`, if also passed, overrides it). While not yet decoded
  /// the item draws no pixels and requests the decode during draw; the window
  /// wake handler polls and redraws on arrival. Sets `src` and `fit`.
  Source(String, Fit)
  /// A video's current frame (`Video(video)`), **borrowed** from a `Video`
  /// (`BKVideo`) like `ImBuf`: `@kit` retains the `Video` wrapper in the
  /// canvas keep-alive table under the same lifetime rules as `ImBuf` (until
  /// `canvas_delete` for that id, `canvas_delete(-1)` clear, or canvas node
  /// free). Do not call `video.free()` while any item still references the
  /// video. The image follows the video's currently decoded frame; `fit` and
  /// `fade` apply as for `Image`. Sets `video` on the `CanvasItem`.
  Video(Video)
}

///|
/// One canvas display-list item (`BKCanvasItem`).
///
/// Build one with a constructor such as `CanvasItem::rect`, `oval`, `line`,
/// `polygon`, `arc`, `text`, `image`, `round_rect`, `effect`, `pass` or
/// `shadow`, then set any public field directly before (or between) calls to
/// `canvas_set_item` / `canvas_add_item` / `canvas_put_item`.
///
/// General coordinate and drawing rules:
/// - Coordinates are in **canvas space** (floating-point `Double` values in
///   fields, narrowed to C `float` when applied): canvas origin `(0, 0)` sits
///   at the canvas node's top-left content origin shifted by scroll
///   (`window_x = node.x - scroll_x + coord_x`), and drawing is clipped to the
///   canvas node's rectangle (`node.x, node.y, node.w, node.h`).
/// - Items paint in display-list order (index `0` drawn first / bottom-most,
///   higher indices painted on top of earlier ones).
/// - All `Rgba` colours use straight-alpha channels `0.0..1.0` and mean "none"
///   when `a <= 0` for `fill`/`outline`.
/// - Applying an item copies scalar/pointer fields into C-owned storage
///   (except borrowed `imbuf`/`video` and interned `family`); mutating a
///   `CanvasItem` value after calling `canvas_set_item` has no effect on the
///   canvas until you apply that item again with a `canvas_*` call.
pub(all) struct CanvasItem {
  /// Item shape/behaviour kind (`ItemKind`, default set by constructor; maps
  /// to `BKCanvasItem.type` via `ItemKind::to_int`). Determines how `coords`
  /// and the other fields are interpreted at draw time.
  mut kind : ItemKind
  /// Caller-chosen item identifier (`Int`). Used by `canvas_set_item`
  /// (insert or replace by id), `canvas_delete` (removes **all** items with
  /// that id; `id < 0` clears the whole canvas) and `canvas_raise` (moves one
  /// matching item). Not checked for uniqueness by `canvas_add_item` (which
  /// can create duplicate ids) and not used as slot index by
  /// `canvas_put_item` (which takes a 0-based slot index). No C requirement
  /// that ids be positive (negative ids cannot be deleted individually
  /// because `canvas_delete(id < 0)` means clear-all — prefer ids `>= 0`).
  mut id : Int
  /// Flat coordinate list `(x0, y0, x1, y1, ...)` in canvas space, converted
  /// to `float` when applied. Required counts/interpretation by `kind`:
  /// `Rect`/`RoundRect`/`Oval`/`Arc`/`Image`/`Effect` use 4 values (two corners
  /// `(x0, y0)` and `(x1, y1)` — box width/height computed as `|x1-x0|` etc.);
  /// `Line` and `Polygon` use `ncoords / 2` `(x, y)` points; `Text` uses 2
  /// values `(x, y)` anchor point; `Shadow` requires 8 values (shadow box 4
  /// corners values then casting box 4); `Pass` carries 4 canvas-space values
  /// (`coords` list length must be `>= 2` or drawing skips the item).
  mut coords : Array[Double]
  /// Fill colour (`Rgba`, straight alpha `0.0..1.0`; `a <= 0` = no fill).
  /// Fills `Rect`/`RoundRect`/`Oval`/`Polygon`/`Arc` interiors. Also:
  /// `Line` stroke colour when `fill.a > 0` (else falls back to `outline`),
  /// `Text` ink colour when `fill.a > 0` (else `outline`), and `Shadow` shadow
  /// colour (`a > 0` required for shadow to draw). For `Pass` items C never
  /// reads `it.fill` directly: target clear reads `effect_floats[0..4]` when
  /// `effect == 0` and `n_effect_floats >= 4`. `CanvasItem::pass` maps `fill`
  /// into those 4 floats at construction when `floats` is omitted (including
  /// transparent `fill`), so mutating `it.fill` afterwards does not change the
  /// pass clear colour — update `it.effect_floats` manually for that.
  /// Constructors default to transparent (`a = 0`) unless you pass `fill`/`color`.
  mut fill : Rgba
  /// Outline/stroke colour (`Rgba`, straight alpha `0.0..1.0`; `a <= 0` draws
  /// no outline). Strokes `Rect`/`RoundRect` border (inside edge), `Oval` rim,
  /// closed `Polygon` perimeter, and `Arc`'s curved edge (not its radial
  /// sides). Fallback stroke colour for `Line` when `fill.a == 0` and fallback
  /// text colour for `Text` when `fill.a == 0` (with default transparent
  /// `fill` and `outline`, a `Text` or `Line` item draws nothing until one of
  /// these colours is given non-zero alpha). Width comes from `width` field.
  mut outline : Rgba
  /// Stroke/outline width in canvas pixels (`Double`). For `Line`,
  /// `Polygon`, `Oval` and `Rect`/`RoundRect` outlines, values `<= 0` are
  /// treated by C as `1.0` px (`lw = width > 0 ? width : 1.0`). For `Shadow`
  /// items this field holds the **Gaussian blur sigma in pixels** (`0` =
  /// hard edge; also used to size the shadow's damage margin as `3 * sigma`).
  /// Default in constructors is `0.0` (unless `width` given).
  mut width : Double
  /// Corner radius in canvas pixels (`Double`): for `Rect` items `radius > 0`
  /// switches the `Rect` to rounded drawing; for `RoundRect` items it is the
  /// rounded-corner radius; for `Shadow` items it is the **shadow box's**
  /// corner radius (in px). C clamps corner radius to half the box size in
  /// raster drawing. Default `0.0` (square corners on `Rect`).
  mut radius : Double
  /// For `Text` items: font em size in pixels (`Double`); `0` (or `<= 0`)
  /// selects the kit's current UI font size (`bk_font_size()`). For `Shadow`
  /// items: repurposed to store the **casting box's corner radius** in pixels
  /// (`box_radius` in `CanvasItem::shadow`). Unused by other kinds. Default
  /// `0.0` in base items (`CanvasItem::text` sets `size` from `size?` or `0.0`).
  mut size : Double
  /// Arc start angle in degrees for `Arc` items (`Double`): measured
  /// counter-clockwise from 3 o'clock (`0` = right/east, `90` = up/north on
  /// screen, `180` = left/west). Default `0.0`. Ignored by other kinds.
  mut start : Double
  /// Arc sweep angle in degrees for `Arc` items (`Double`): positive sweeps
  /// counter-clockwise from `start` (`90` quarter pie, `180` half pie, `360`
  /// full ellipse), negative values sweep clockwise. Default `0.0` (zero
  /// sweep draws no arc segments). Ignored by other kinds.
  mut extent : Double
  /// UTF-8 string to draw for `Text` items (`String?`). `None` (default) or an
  /// empty string draws nothing. Copied into C-owned item storage when
  /// applied, so the MoonBit `String` need only stay alive for the `canvas_*`
  /// call. `CanvasItem::text` sets `Some(text)`.
  mut text : String?
  /// Anchor bit mask `ANCHOR_N | ANCHOR_S | ANCHOR_W | ANCHOR_E` (`Int`,
  /// values `1 | 2 | 4 | 8`; `0` = centered on both axes). For `Text` items
  /// positions `(x, y)` from `coords`: `ANCHOR_W` places left pen at `x`,
  /// `ANCHOR_E` right edge at `x`, neither/both centers text width on `x`;
  /// vertically `ANCHOR_N` puts top of a ~`0.72 * size` em box at `y`,
  /// `ANCHOR_S` puts baseline at `y`, neither/both centers that box on `y`.
  /// For `Image` items only used when `coords` has 2 values (intrinsic-size
  /// placement of image at `(x, y)`); ignored for the 4-value box placement
  /// produced by `CanvasItem::image`. Default `0`.
  mut anchor : Int
  /// Straight RGBA8 pixel bytes (`iw * ih * 4` bytes, `R, G, B, A` per pixel,
  /// straight alpha) when using a `Pixels` source (`ImageSource::Pixels` or
  /// `CanvasItem::image` with `Pixels`, or `Effect` fallback `Pixels`).
  /// Copied by C into an owned `ImBuf` (and premultiplied) during apply — not
  /// retained by pointer. Must be `Some` with valid positive `iw`/`ih` and
  /// enough bytes (`>= iw * ih * 4`), otherwise C shim drops the entire item
  /// update. Leave `None` when using `imbuf`, `src` or `video` instead (only
  /// one source field may be non-null/non-None for image/effect items).
  mut rgba : Bytes?
  /// Width in pixels of the `rgba` pixel buffer (`Int`, `> 0` required when
  /// `rgba` is `Some`, at most `100000000`). Ignored and set to `0` in C when
  /// `rgba` is `None`. Set automatically by `ImageSource::Pixels` constructor
  /// path in `CanvasItem::image`/`effect`.
  mut iw : Int
  /// Height in pixels of the `rgba` pixel buffer (`Int`, `> 0` required when
  /// `rgba` is `Some`, at most `100000000`; `iw * ih * 4` must not exceed
  /// `rgba.length()`). Ignored and set to `0` in C when `rgba` is `None`.
  mut ih : Int
  /// When `true`, the item is skipped for **both drawing and hit testing**
  /// (invisible and lets pointer hits go elsewhere), while remaining in the
  /// display list and counted by `canvas_count` (`BKCanvasItem.hidden`).
  /// Default `false`. To hide without removing and keep id alive, toggle this
  /// field and re-apply with `canvas_set_item`.
  mut hidden : Bool
  /// Font style bit flags for `Text` items (`Int`): `FONT_BOLD` (`1`),
  /// `FONT_ITALIC` (`2`), `FONT_UNDERLINE` (`4`), `FONT_HAN_JA` (`16`),
  /// `FONT_HAN_KO` (`32`), combined with `|` (`BKCanvasItem.text_flags` takes
  /// `BUI_FONT_*` bits). Default `0` (regular style). Used both for text width
  /// measurement (anchor placement) and glyph drawing.
  mut text_flags : Int
  /// Optional per-item clip rectangle `(x, y, w, h)` in **canvas space**
  /// (`Rect?` with integer `Rect` fields converted to float extents; `w`/`h`
  /// are width/height extents so right edge is `r.x + r.w`, bottom `r.y + r.h`).
  /// `None` (default) disables item clipping (`clip_on = 0`) so only the canvas
  /// node's own bounds clip the item. When `Some(r)`, sets `clip_on = 1` and
  /// restricts both drawing and hit testing to `r` (a non-positive `r.w` or
  /// `r.h` yields an empty clip that draws nothing).
  mut clip : Rect?
  /// Font family name or CSS-like family list for `Text` items (`String?`).
  /// `None` (default) passes `NULL` to C and uses the UI font. The wrapper
  /// interns this string in C for process lifetime (`intern_cstr`), so the C
  /// item's borrowed `family` pointer never dangles even after the MoonBit
  /// `String` is collected — safe to pass dynamic strings.
  mut family : String?
  /// Image source file path (`String?`) for `Image` items or `Effect` fallback,
  /// decoded asynchronously through the shared image cache at the box size
  /// and `fit` mode. `None` (default) = no path source; `Some(path)` should be
  /// a non-empty local filesystem image path (kit cache reads from disk).
  /// Only one of `src`, `rgba`, `imbuf`, `video` should supply the item's
  /// pixels (C clears the image ref if source count != 1).
  mut src : String?
  /// How an image (or effect fallback image) is fitted into its box `(x0, y0,
  /// x1, y1)` (`Fit`, CSS `object-fit` mapping to `BK_FIT_*`): `Fit::Fill`
  /// (`0`, stretch to box ignoring aspect ratio — default), `Fit::Contain`
  /// (`1`), `Fit::Cover` (`2`), `Fit::None` (`3`), `Fit::ScaleDown` (`4`).
  /// Also used as decode target fit for `Source` image items. Default `Fill`.
  mut fit : Fit
  /// Animated source frame selector (`Int`): `0` (default) **plays** the
  /// animation (each frame for its file delay, looping per file metadata,
  /// paused while off screen); `n > 0` shows **1-based frame `n - 1` paused**
  /// (`1` = first frame). Negative values are clamped to `0` by C's image
  /// target builder. Applies to animated `src` sources (and `frame` field
  /// passed into image resolution); irrelevant for single still pixels.
  mut frame : Int
  /// When `true`, pointer hits pass through this item so it cannot be hit
  /// (`BKCanvasItem.no_hit`). **Only takes effect on a canvas whose
  /// `"hititems"` numeric property is enabled** (`canvas.set_num("hititems",
  /// 1.0)`): by default `"hititems"` is `0` and the canvas node itself receives
  /// pointer hits anywhere in its rect regardless of items. When `"hititems"`
  /// is on, hit testing checks items topmost-last first and skips `hidden`,
  /// `no_hit` and points cut away by `clip`. Default `false`.
  mut no_hit : Bool
  /// GPU shader effect id (`Int`) for `Effect` and `Pass` items: pass
  /// `Effect::id()` from a live `@kit.Effect` created with `Effect::new(...)`
  /// (raw `BUI_effect_*` registry id `> 0`). Keep that `Effect` unfreed
  /// (`Effect::free()` not called) while items use it — C stores only the
  /// integer id. On `Effect` items: when `0` or not runnable on the current
  /// raster, C's `BUI_raster_effect` returns `0` and the fallback image (if
  /// any) is drawn instead. On `Pass` items: `0` selects target-clear mode
  /// using `effect_floats[0..4]` (C `canvas_pass` requires `effect_floats !=
  /// NULL` and `n_effect_floats >= 4`, otherwise skips the clear) instead of
  /// running a shader; C never reads `it.fill` for a pass. Default `0`.
  mut effect : Int
  /// Texture ids sampled as `input_color(i, ...)` by an `Effect`/`Pass` GPU
  /// shader (`Array[Int]` of `BUI_texture_*` ids, e.g. `Texture::id()` or
  /// `ImBuf::texture(frame)`; unused slots `0`). At most 8 inputs are used
  /// (`BUI_EFFECT_MAX_INPUTS` = `8`): C shim zero-fills all 8 slots and copies
  /// `min(inputs.length(), 8)` entries — extra entries are ignored. Array is
  /// copied into C item storage during apply. Default `[]` (all slots `0`).
  mut effect_inputs : Array[Int]
  /// Float uniforms passed to an `Effect`/`Pass` GPU shader as `U[n]`
  /// (`Array[Double]`, converted to C `float` and copied into C item storage).
  /// At most `BUI_EFFECT_MAX_FLOATS` = `256` values are passed; the effect's
  /// declared `n_floats` are read and missing indices read as `0`. For a
  /// `Pass` item with `effect == 0`, the first 4 entries (`[r, g, b, a]`) are
  /// passed raw to `BUI_raster_target_clear` (not premultiplied or clamped);
  /// fewer than 4 entries leave the target unchanged. Only meaningful for
  /// `Effect` and `Pass` items (ignored for other kinds by C). Default `[]`.
  mut effect_floats : Array[Double]
  /// Image fade-out amount (`Double`, `0.0` opaque default .. `1.0` fully
  /// faded out / not drawn): drawn opacity multiplier is
  /// `1.0 - clamp(fade, 0.0, 1.0)`. Applies to `Image` items and to the
  /// **fallback image** of `Effect` items (and fully faded-out `Source` items
  /// are not even decoded). Note `fade` does **not** dim the GPU shader output
  /// of an `Effect` item when the GPU shader runs successfully. Values outside
  /// `0.0..1.0` are clamped by C at draw time.
  mut fade : Double
  /// Render-target texture id that a `Pass` item draws into (`Int`): pass
  /// `Target::id()` from a `@kit.Target` created with `Target::new(w, h,
  /// format=...)` (equivalently a `BUI_target_create` texture id; target ids
  /// are registry texture ids). The whole target is written by the pass; free
  /// it with `Target::free()` (or `@bui.texture_free`) when done — keep the
  /// target alive while passes reference its id. Unused by non-`Pass` items.
  /// Default `0`.
  mut effect_target : Int
  /// Decoded `ImBuf` source (`ImBuf?`) for `Image` items or `Effect` fallback
  /// (set from `ImageSource::ImBuf`). **Borrowed by C**: `@kit` retains the
  /// wrapper in its canvas keep-alive list for `item.id` (preventing GC
  /// finalization) until `canvas_delete(id)`, `canvas_delete(canvas, -1)` or
  /// freeing the canvas node — **not** on replace or `canvas_truncate`.
  /// Never call `.free()` on the buffer while the item may still exist on the
  /// canvas. Must be the only non-None source among `rgba`/`imbuf`/`src`/
  /// `video`. Default `None`.
  mut imbuf : ImBuf?
  /// `Video` source (`Video?`) whose current frame is drawn by an `Image`
  /// item or `Effect` fallback (set from `ImageSource::Video`). **Borrowed by
  /// C** with the same `@kit` keep-alive and explicit `.free()` cautions as
  /// `imbuf` (kept alive until `canvas_delete` for this id, clear-all delete,
  /// or node free). Must be the only source set for the item. Default `None`.
  mut video : Video?
}

///|
fn transparent() -> Rgba {
  { r: 0.0, g: 0.0, b: 0.0, a: 0.0 }
}

///|
fn canvas_item_base(kind : ItemKind, id : Int, coords : Array[Double]) -> CanvasItem {
  {
    kind,
    id,
    coords,
    fill: transparent(),
    outline: transparent(),
    width: 0.0,
    radius: 0.0,
    size: 0.0,
    start: 0.0,
    extent: 0.0,
    text: None,
    anchor: 0,
    rgba: None,
    iw: 0,
    ih: 0,
    hidden: false,
    text_flags: 0,
    clip: None,
    family: None,
    src: None,
    fit: Fill,
    frame: 0,
    no_hit: false,
    effect: 0,
    effect_inputs: [],
    effect_floats: [],
    fade: 0.0,
    effect_target: 0,
    imbuf: None,
    video: None,
  }
}

///|
fn flat_pts(pts : Array[(Double, Double)]) -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < pts.length(); i = i + 1 {
    let (x, y) = pts[i]
    out.push(x)
    out.push(y)
  }
  out
}

///|
fn with_paint(item : CanvasItem, fill? : Rgba, outline? : Rgba, width? : Double) -> CanvasItem {
  let it = item
  match fill {
    Some(c) => it.fill = c
    None => ()
  }
  match outline {
    Some(c) => it.outline = c
    None => ()
  }
  match width {
    Some(w) => it.width = w
    None => ()
  }
  it
}

///|
/// Creates a `Rect` (`ItemKind::Rect`) item over `(x, y, w, h)` in canvas
/// pixels (`coords` set to `[x, y, x + w, y + h]`) with item id `id` (`Int`).
///
/// - `fill` (optional `Rgba`): interior fill; omitted leaves `fill` transparent
///   (`a = 0`, no fill). `Rgba` channels are `0.0..1.0` straight alpha.
/// - `outline` (optional `Rgba`) and `width` (optional `Double`, stroke px):
///   border drawn inside the edges when `outline.a > 0` (`width <= 0` or omitted
///   defaults to a 1 px stroke in C).
/// - `radius` (optional `Double`, corner radius in px): when omitted or `<= 0`
///   corners are square; when `> 0` C draws the `Rect` rounded.
///
/// Default paint is fully transparent — pass `fill` and/or `outline` so the
/// item is visible. Apply with `canvas_set_item` or `canvas_add_item`; mutate
/// public fields and re-apply to change appearance without changing `id`.
///
/// Example:
/// ```mbt nocheck
/// let accent = Rgba::rgb(0.25, 0.6, 1.0)
/// let fill = Rgba::new(0.15, 0.35, 0.65, 0.9)
/// let card = CanvasItem::rect(1, 0.0, 0.0, 200.0, 120.0, fill=fill, outline=accent, width=1.0, radius=8.0)
/// let dot = CanvasItem::oval(2, 16.0, 16.0, 24.0, 24.0, fill=accent)
/// let label = CanvasItem::text(3, "Ready", 30.0, 24.0, color=accent, anchor=ANCHOR_W, size=14.0)
/// label.size = 16.0
/// let rule = CanvasItem::line(4, [(0.0, 48.0), (200.0, 48.0)], color=accent, width=1.0)
/// ignore((card, dot, label, rule))
/// ```
pub fn CanvasItem::rect(
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  fill? : Rgba,
  outline? : Rgba,
  width? : Double,
  radius? : Double
) -> CanvasItem {
  let it = with_paint(canvas_item_base(Rect, id, [x, y, x + w, y + h]), fill?=fill, outline?=outline, width?=width)
  match radius {
    Some(r) => it.radius = r
    None => ()
  }
  it
}

///|
/// Creates a `RoundRect` (`ItemKind::RoundRect`) item over `(x, y, w, h)` in
/// canvas pixels with corner radius `radius` (positional `Double` in px) and
/// optional `fill`, `outline` and `width` (`Double` stroke px).
///
/// Unlike `CanvasItem::rect` (where `radius` is an optional labeled argument),
/// `radius` is a **required positional** argument here. `fill` and `outline`
/// default to transparent (`a = 0`); pass at least one for visible output.
/// `width` omitted or `<= 0` draws a 1 px outline when `outline.a > 0`.
pub fn CanvasItem::round_rect(
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  radius : Double,
  fill? : Rgba,
  outline? : Rgba,
  width? : Double
) -> CanvasItem {
  let it = with_paint(
    canvas_item_base(RoundRect, id, [x, y, x + w, y + h]),
    fill?=fill,
    outline?=outline,
    width?=width,
  )
  it.radius = radius
  it
}

///|
/// Creates an `Oval` (`ItemKind::Oval`) ellipse item inscribed in the bounding
/// box `(x, y, w, h)` in canvas pixels with optional `fill` (`Rgba`), `outline`
/// (`Rgba`) and stroke `width` (`Double` in px).
///
/// `coords` is set to `[x, y, x + w, y + h]` and C computes center and radii
/// from those corners. `fill` fills the interior when `fill.a > 0`; `outline`
/// strokes an ellipse ring of width `width` when `outline.a > 0` (`width <= 0`
/// or omitted -> 1 px). Default `fill`/`outline` are transparent, so supply at
/// least one to draw something visible.
pub fn CanvasItem::oval(
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  fill? : Rgba,
  outline? : Rgba,
  width? : Double
) -> CanvasItem {
  with_paint(canvas_item_base(Oval, id, [x, y, x + w, y + h]), fill?=fill, outline?=outline, width?=width)
}

///|
/// Creates a `Line` (`ItemKind::Line`) open polyline item through `pts` (an
/// `Array[(Double, Double)]` of `(x, y)` points in canvas space, flattened to
/// `coords`), stroked in `color` (sets `fill`) with stroke width `width`.
///
/// - The polyline is **open**: segments connect consecutive points only, no
///   closing segment back to `pts[0]` (use `Polygon` for a closed outline).
/// - Stroke colour at draw time is `fill` when `fill.a > 0` (set via `color`),
///   falling back to `outline`. Omitting `color` leaves both `fill` and
///   `outline` transparent, so the line will be **invisible** unless you also
///   set `outline` manually before applying.
/// - `width` (px) omitted or `<= 0` is treated as `1.0` px by C (`width` field
///   stays `0.0` when omitted). Fewer than 2 points draws no segments. For
///   pointer hit testing on a `"hititems"` canvas a line gets a minimum ~3 px
///   half-thickness around its path.
pub fn CanvasItem::line(
  id : Int,
  pts : Array[(Double, Double)],
  color? : Rgba,
  width? : Double
) -> CanvasItem {
  with_paint(canvas_item_base(Line, id, flat_pts(pts)), fill?=color, width?=width)
}

///|
/// Creates a `Polygon` (`ItemKind::Polygon`) item from `pts` (`(x, y)` points
/// in canvas space, flattened to `coords`) with optional `fill` (interior
/// colour), `outline` (perimeter stroke colour) and outline `width` (px).
///
/// Fill uses C's even-odd polygon rule when `fill.a > 0` and there are at
/// least 3 points. When `outline.a > 0`, the perimeter is stroked **closed**
/// (a segment from the last point back to `pts[0]` is drawn) with `width` px
/// (`<= 0` or omitted -> 1 px). All defaults are transparent, so pass `fill`
/// and/or `outline` for visible output.
pub fn CanvasItem::polygon(
  id : Int,
  pts : Array[(Double, Double)],
  fill? : Rgba,
  outline? : Rgba,
  width? : Double
) -> CanvasItem {
  with_paint(canvas_item_base(Polygon, id, flat_pts(pts)), fill?=fill, outline?=outline, width?=width)
}

///|
/// Creates an `Arc` (`ItemKind::Arc`) Tk-style pieslice item inscribed in the
/// bounding box `(x, y, w, h)` in canvas pixels, starting at `start` degrees
/// and sweeping `extent` degrees counter-clockwise from 3 o'clock (`start` and
/// `extent` are positional `Double` degree values: `0` = 3 o'clock right,
/// `90` = 12 o'clock up on screen, `extent=90` sweeps a quarter pie upward).
///
/// - `coords` is `[x, y, x + w, y + h]`; center and radii come from the box.
/// - `fill` (optional `Rgba`) fills the closed sector (center plus arc) when
///   `fill.a > 0`; `outline` (optional `Rgba`) strokes **only the curved arc
///   rim** (not the two straight radius edges) with `width` px (`<= 0` ->
///   1 px) when `outline.a > 0`. Both default transparent.
/// - Set `start`/`extent` or `radius`-like fields afterwards by mutating the
///   returned item's public `start`/`extent` fields and re-applying.
pub fn CanvasItem::arc(
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  start : Double,
  extent : Double,
  fill? : Rgba,
  outline? : Rgba,
  width? : Double
) -> CanvasItem {
  let it = with_paint(canvas_item_base(Arc, id, [x, y, x + w, y + h]), fill?=fill, outline?=outline, width?=width)
  it.start = start
  it.extent = extent
  it
}

///|
/// Creates a `Text` (`ItemKind::Text`) item displaying `text` at point `(x, y)`
/// in canvas space (`coords` = `[x, y]`).
///
/// - `color` (optional `Rgba`): sets `fill` when given. At draw time C uses
///   `fill` when `fill.a > 0` and falls back to `outline` otherwise. If `color`
///   is omitted both default to transparent (`a = 0`), making the text
///   **invisible** — always pass `color` (or set `fill`/`outline` afterwards).
/// - `anchor` (optional `Int`, default `0`): `ANCHOR_*` bitmask (`ANCHOR_N` |
///   `ANCHOR_S` | `ANCHOR_W` | `ANCHOR_E`). `0` centers text on `(x, y)` (using
///   an approximate cap height of `0.72 * size`); `ANCHOR_W` left-aligns pen
///   at `x`, `ANCHOR_E` right-aligns at `x`, `ANCHOR_N`/`ANCHOR_S` align top
///   or baseline vertically.
/// - `size` (optional `Double`, font em size in pixels, default `0.0`): `0`
///   uses the kit's current UI font size at draw time.
/// - `flags` (optional `Int`, default `0`): `FONT_*` bits (`FONT_BOLD`,
///   `FONT_ITALIC`, `FONT_UNDERLINE`, `FONT_HAN_JA`, `FONT_HAN_KO`) stored in
///   `text_flags`.
/// - `family` (optional `String`, default `None`): font family name or list;
///   omitted/`None` uses the UI font. Strings are interned in C by the wrapper
///   so family lifetime is safe.
///
/// `text` is copied into C item storage on apply. Only single-line text is
/// drawn (`Raster` text run draw — newlines are not laid out as paragraphs by
/// `BK_ITEM_TEXT`; split lines into separate `Text` items yourself).
pub fn CanvasItem::text(
  id : Int,
  text : String,
  x : Double,
  y : Double,
  color? : Rgba,
  anchor? : Int,
  size? : Double,
  flags? : Int,
  family? : String
) -> CanvasItem {
  let it = canvas_item_base(Text, id, [x, y])
  it.text = Some(text)
  match color {
    Some(c) => it.fill = c
    None => ()
  }
  it.anchor = anchor.unwrap_or(0)
  it.size = size.unwrap_or(0.0)
  it.text_flags = flags.unwrap_or(0)
  it.family = family
  it
}

///|
/// Creates an `Image` (`ItemKind::Image`) item from `source` (an `ImageSource`)
/// fitted into the box `(x, y, w, h)` in canvas pixels (`coords` = `[x, y,
/// x + w, y + h]`).
///
/// - `source` (positional `ImageSource`): `Pixels(rgba, w, h)` sets `rgba`,
///   `iw`, `ih` (straight RGBA bytes, copied & premultiplied by C); `ImBuf(ib)`
///   sets borrowed `imbuf`; `Source(path, f)` sets `src` and `fit` to `f`;
///   `Video(v)` sets borrowed `video`. Borrowed `imbuf`/`video` sources are
///   retained by `@kit`'s keep-alive table (see `ImageSource` lifetime rules)
///   — never call `.free()` on them while the item may still exist on canvas.
/// - `fit` (optional `Fit`): when given, **overrides** `it.fit` even if
///   `source` was `Source(_, f)` (so `CanvasItem::image(..., Source(p, f), fit=g)`
///   draws with `g`); when omitted, keeps `Source`'s `f` or `Fit::Fill` for
///   other sources. `Fit` controls CSS `object-fit` placement into the box.
/// - `frame` (optional `Int`, default `0`): `0` plays an animated `Source`
///   (loops per file); `n > 0` pauses on 1-based frame `n - 1`.
/// - `fade` (optional `Double`, default `0.0`): fade-out amount in `0.0..1.0`
///   (`0.0` = fully opaque, `1.0` = not drawn at all and skipped from source
///   decode). Useful for cross-fading images without allocating new items.
/// - `no_hit` (optional `Bool`, default `false`): when `true`, pointer hits
///   pass through this item on canvases with `"hititems"` enabled
///   (`canvas.set_num("hititems", 1.0)`).
///
/// Apply with `canvas_set_item` (replace/insert by id) or `canvas_add_item`
/// (append). Only one pixel source field is set by this constructor.
pub fn CanvasItem::image(
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  source : ImageSource,
  fit? : Fit,
  frame? : Int,
  fade? : Double,
  no_hit? : Bool
) -> CanvasItem {
  let it = canvas_item_base(Image, id, [x, y, x + w, y + h])
  match source {
    Pixels(px, iw, ih) => {
      it.rgba = Some(px)
      it.iw = iw
      it.ih = ih
    }
    ImBuf(ib) => it.imbuf = Some(ib)
    Source(src, f) => {
      it.src = Some(src)
      it.fit = f
    }
    Video(v) => it.video = Some(v)
  }
  match fit {
    Some(f) => it.fit = f
    None => ()
  }
  it.frame = frame.unwrap_or(0)
  it.fade = fade.unwrap_or(0.0)
  it.no_hit = no_hit.unwrap_or(false)
  it
}

///|
/// Creates an `Effect` (`ItemKind::Effect`) item running GPU shader effect id
/// `effect` over the box `(x, y, w, h)` in canvas pixels (`coords` = `[x, y,
/// x + w, y + h]`).
///
/// - `effect` (`Int`): raw C effect registry id from `Effect::id()` of a
///   `@kit.Effect` (`Effect::new(name, source, inputs=..., floats=...)`). Keep
///   that `Effect` value from being `.free()`d while items use its id (GC does
///   not free `Effect` C entries; only `Effect::free()` does).
/// - `inputs` (optional `Array[Int]` of texture ids, default `[]`): `BUI_
///   texture_*` ids sampled by the shader (`Texture::id()`, or `ImBuf::
///   texture(frame)` raw ids), at most 8 (`BUI_EFFECT_MAX_INPUTS`), unused
///   slots `0`. Copied by C.
/// - `floats` (optional `Array[Double]`, default `[]`): float uniforms `U[n]`
///   (`Double` narrowed to `float`), at most 256 used, missing ones `0` in
///   shader. Copied by C.
/// - `fallback` (optional `ImageSource`, default `None`): image drawn **when
///   the GPU cannot run the effect** (software raster, no shader compiler or
///   effect compile error — see `Effect::error()`). The fallback uses the same
///   fields and draw path as an `Image` item, fitted into the box by `it.fit`
///   (default `Fit::Fill` unless `fallback` is `Source(_, f)` which sets
///   `it.fit = f`, or set `it.fit` manually afterwards). When `None` and the
///   effect cannot run, nothing is drawn for this item.
/// - `fade` (optional `Double`, default `0.0`) applies only to that fallback
///   image (`1 - fade` opacity), not to GPU shader output. `no_hit` (optional
///   `Bool`, default `false`) makes pointer hits pass through on `"hititems"`
///   canvases.
///
/// Shader `effect` runs in paint order on GPU rasters (`BUI_raster_effect`);
/// `inputs` and `floats` are copied at apply time while `imbuf`/`video`
/// fallback sources are borrowed with the usual keep-alive rules.
pub fn CanvasItem::effect(
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  effect : Int,
  inputs? : Array[Int],
  floats? : Array[Double],
  fallback? : ImageSource,
  fade? : Double,
  no_hit? : Bool
) -> CanvasItem {
  let it = canvas_item_base(Effect, id, [x, y, x + w, y + h])
  it.effect = effect
  it.effect_inputs = inputs.unwrap_or([])
  it.effect_floats = floats.unwrap_or([])
  match fallback {
    Some(Pixels(px, iw, ih)) => {
      it.rgba = Some(px)
      it.iw = iw
      it.ih = ih
    }
    Some(ImBuf(ib)) => it.imbuf = Some(ib)
    Some(Source(src, f)) => {
      it.src = Some(src)
      it.fit = f
    }
    Some(Video(v)) => it.video = Some(v)
    None => ()
  }
  it.fade = fade.unwrap_or(0.0)
  it.no_hit = no_hit.unwrap_or(false)
  it
}

///|
/// Creates a `Pass` (`ItemKind::Pass`, `BK_ITEM_PASS`) render-target pass item:
/// when the whole canvas is redrawn on a GPU raster, runs `effect` over the
/// **entire** render target `target` (or clears it via `BUI_raster_target_clear`
/// when `effect` is omitted/`0`) once per such frame, in display-list order,
/// before items that sample what it wrote.
///
/// **How C `canvas_pass` clears/fills (`effect == 0`)**: C never reads `it.fill`
/// for a `Pass` item. Instead it checks `it->effect_floats != NULL &&
/// it->n_effect_floats >= 4` and passes `it->effect_floats` (`[r, g, b, a]` in
/// `effect_floats[0..4]`) to `BUI_raster_target_clear` (`< 4` floats or NULL
/// pointer leaves the target unchanged — a safe no-op). This constructor
/// bridges the two fields for you:
///
/// - `floats` explicit (`Some(fl)`): `it.effect_floats = fl` **always wins**
///   (even when `effect == 0` and `fill` is also given — pass 4 floats yourself
///   to control the clear colour together with `floats`).
/// - `floats` omitted (`None`) and `effect` omitted/`0` and `fill` is `Some(c)`:
///   `it.effect_floats = [c.r, c.g, c.b, c.a]` (4 floats, also for transparent
///   `a = 0` fills).
/// - Otherwise (`floats` omitted and either `effect != 0` or `fill` omitted):
///   `it.effect_floats = []`. So a bare `pass(...)` call with neither `floats`
///   nor `fill` keeps `effect_floats = []` and performs **no target clear**.
///
/// Parameters:
/// - `target` (`Int`, positional): target texture id — `Target::id()` of a
///   `@kit.Target` (`Target::new(w, h)`), also a `BUI_target_create` texture
///   id. Keep the target alive (un-freed) for as long as passes write to it;
///   release with `Target::free()` when no longer used. C skips passes with
///   `effect_target <= 0` or `hidden == true`.
/// - `effect` (optional `Int`, default `0`): `Effect::id()` shader id, or `0`
///   for the target-clear path described above.
/// - `inputs` (optional `Array[Int]` of texture ids, default `[]`): textures
///   sampled by the pass shader (`effect_inputs`, up to 8 used, `0` unused).
///   Can include other targets via `Target::as_texture().id()` / `Target::id()`
///   — do not sample a target in the same pass that writes it (feedback loop;
///   ping-pong between two targets instead).
/// - `floats` (optional `Array[Double]`): explicit `effect_floats` (up to 256
///   used, converted to `float`, copied by C) — see precedence rules above.
/// - `fill` (optional `Rgba`): also stored on `it.fill` for introspection; for
///   `effect == 0` its `r, g, b, a` floats (written **as given**, nothing
///   premultiplied or clamped by `BUI_raster_target_clear`) seed
///   `effect_floats` only when `floats` is omitted.
///
/// Because C reads `effect_floats` rather than `it.fill`, mutating `it.fill`
/// directly after construction does **not** change what a pass clears to — set
/// `it.effect_floats = [r, g, b, a]` (at least 4 entries) manually before
/// applying in that case.
///
/// A `Pass` item is **never drawn into the canvas itself** and draws nothing
/// on software/CPU-only rasters. Passes run only during a **whole-canvas
/// redraw** (`whole`) on GPU rasters, not partial region redraws. Its `coords`
/// (`[x, y, x+w, y+h]` here) are the canvas's own box metadata, not a sub-rect
/// of the target. To read what a pass produced, reference `target` in `inputs`
/// of a later `Effect` item.
pub fn CanvasItem::pass(
  id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  target : Int,
  effect? : Int,
  inputs? : Array[Int],
  floats? : Array[Double],
  fill? : Rgba
) -> CanvasItem {
  let it = canvas_item_base(Pass, id, [x, y, x + w, y + h])
  it.effect_target = target
  it.effect = effect.unwrap_or(0)
  it.effect_inputs = inputs.unwrap_or([])
  match fill {
    Some(c) => it.fill = c
    None => ()
  }
  it.effect_floats = match floats {
    Some(fl) => fl
    None =>
      if it.effect == 0 {
        match fill {
          Some(c) => [c.r, c.g, c.b, c.a]
          None => []
        }
      } else {
        []
      }
  }
  it
}

///|
/// Creates a `Shadow` (`ItemKind::Shadow`, `BK_ITEM_SHADOW`) CSS outer
/// box-shadow item (`BUI_raster_box_shadow`).
///
/// - `shadow` (`Rect`, positional): the **shadow's box** in integer canvas
///   pixels — apply desired offset and spread yourself beforehand (the
///   constructor applies no offset or spread of its own, it converts
///   `shadow` to corner coords `x0 y0 x1 y1` = `shadow.x`, `shadow.y`,
///   `shadow.x + shadow.w`, `shadow.y + shadow.h`). Stored in `coords[0..4]`.
/// - `box` (`Rect`, positional): the rounded **casting box** (typically the
///   element's border box) that covers the shadow so the shadow is drawn
///   **only outside** `box`. Stored as `coords[4..8]`.
/// - `radius` (`Double`, positional): corner radius in px of the **shadow**
///   box (`shape` radius passed to `BUI_raster_box_shadow`), stored in
///   `item.radius`.
/// - `box_radius` (`Double`, positional): corner radius in px of the
///   **casting** `box`, stored in `item.size` (reusing `size` field as
///   `BK_ITEM_SHADOW` specifies).
/// - `blur` (`Double`, positional): Gaussian blur `sigma` in pixels, stored
///   in `item.width` (`0` gives a hard-edged shadow, negative clamped to `0`).
/// - `color` (`Rgba`, positional): shadow colour stored in `item.fill`
///   (straight RGBA `0.0..1.0`; `color.a <= 0` draws no shadow).
///
/// Draw order note: place the shadow item before the element's own background
/// item(s) in the display list (earlier in list order) so the element paints
/// on top of the soft edge outside `box`. Also keep in mind `shadow`/`box`
/// fields are integer `Rect`s (`Int` pixels) whereas `radius`/`box_radius`/
/// `blur` are fractional-capable `Double` pixel values.
pub fn CanvasItem::shadow(
  id : Int,
  shadow : Rect,
  box : Rect,
  radius : Double,
  box_radius : Double,
  blur : Double,
  color : Rgba
) -> CanvasItem {
  let it = canvas_item_base(
    Shadow,
    id,
    [
      shadow.x.to_double(),
      shadow.y.to_double(),
      (shadow.x + shadow.w).to_double(),
      (shadow.y + shadow.h).to_double(),
      box.x.to_double(),
      box.y.to_double(),
      (box.x + box.w).to_double(),
      (box.y + box.h).to_double(),
    ],
  )
  it.radius = radius
  it.size = box_radius
  it.width = blur
  it.fill = color
  it
}

///|
/// Retains borrowed `ImBuf`/`Video` sources referenced by C canvas items.
/// Keyed by `(canvas C address, item.id)` -> list of sources seen for that id
/// since the last `canvas_delete(id)` or node free. Lists never drop a source
/// eagerly on replace/truncate, so duplicate-id items from `canvas_add_item`
/// and slot reorders from `canvas_raise` can never lose a source still
/// borrowed by C (over-retention until delete/clear/free is always UAF-safe).
let canvas_keep_alive : Map[UInt64, Map[Int, Array[ImageSource]]] = Map([])

///|
fn canvas_keep_for(canvas_key : UInt64) -> Map[Int, Array[ImageSource]] {
  match canvas_keep_alive.get(canvas_key) {
    Some(m) => m
    None => {
      let m : Map[Int, Array[ImageSource]] = Map([])
      canvas_keep_alive[canvas_key] = m
      m
    }
  }
}

///|
fn drop_canvas_keep(canvas_key : UInt64) -> Unit {
  canvas_keep_alive.remove(canvas_key)
}

///|
fn keep_item_source(canvas_key : UInt64, item : CanvasItem) -> Unit {
  let src : ImageSource? = match item.imbuf {
    Some(ib) => Some(ImBuf(ib))
    None =>
      match item.video {
        Some(v) => Some(Video(v))
        None => None
      }
  }
  match src {
    Some(s) => {
      let m = canvas_keep_for(canvas_key)
      match m.get(item.id) {
        Some(list) => list.push(s)
        None => m[item.id] = [s]
      }
    }
    None => ()
  }
}

///|
fn drop_item_source(canvas_key : UInt64, id : Int) -> Unit {
  match canvas_keep_alive.get(canvas_key) {
    Some(m) => m.remove(id)
    None => ()
  }
}

///|
fn apply_canvas_item(canvas : Node, mode : Int, index : Int, item : CanvasItem) -> Unit {
  if canvas.kind() != "canvas" {
    return
  }
  let tmpl = @bui.CanvasItem::new()
  tmpl.set_id(item.id)
  tmpl.set_type(item.kind.to_int())
  tmpl.set_fill(0, Float::from_double(item.fill.r))
  tmpl.set_fill(1, Float::from_double(item.fill.g))
  tmpl.set_fill(2, Float::from_double(item.fill.b))
  tmpl.set_fill(3, Float::from_double(item.fill.a))
  tmpl.set_outline(0, Float::from_double(item.outline.r))
  tmpl.set_outline(1, Float::from_double(item.outline.g))
  tmpl.set_outline(2, Float::from_double(item.outline.b))
  tmpl.set_outline(3, Float::from_double(item.outline.a))
  tmpl.set_width(Float::from_double(item.width))
  tmpl.set_radius(Float::from_double(item.radius))
  tmpl.set_size(Float::from_double(item.size))
  tmpl.set_start(Float::from_double(item.start))
  tmpl.set_extent(Float::from_double(item.extent))
  tmpl.set_anchor(item.anchor)
  tmpl.set_hidden(if item.hidden { 1 } else { 0 })
  tmpl.set_text_flags(item.text_flags)
  match item.clip {
    Some(r) => {
      tmpl.set_clip_on(1)
      tmpl.set_clip(0, Float::from_double(r.x.to_double()))
      tmpl.set_clip(1, Float::from_double(r.y.to_double()))
      tmpl.set_clip(2, Float::from_double(r.w.to_double()))
      tmpl.set_clip(3, Float::from_double(r.h.to_double()))
    }
    None => tmpl.set_clip_on(0)
  }
  tmpl.set_fit(item.fit.to_int())
  tmpl.set_frame(item.frame)
  tmpl.set_no_hit(if item.no_hit { 1 } else { 0 })
  tmpl.set_effect(item.effect)
  tmpl.set_effect_target(item.effect_target)
  tmpl.set_fade(Float::from_double(item.fade))
  let coords : FixedArray[Float] = FixedArray::make(item.coords.length(), 0.0)
  for i = 0; i < item.coords.length(); i = i + 1 {
    coords[i] = Float::from_double(item.coords[i])
  }
  let eff_in : FixedArray[Int] = FixedArray::make(item.effect_inputs.length(), 0)
  for i = 0; i < item.effect_inputs.length(); i = i + 1 {
    eff_in[i] = item.effect_inputs[i]
  }
  let eff_fl : FixedArray[Float] = FixedArray::make(item.effect_floats.length(), 0.0)
  for i = 0; i < item.effect_floats.length(); i = i + 1 {
    eff_fl[i] = Float::from_double(item.effect_floats[i])
  }
  @bui.canvas_apply_item(
    canvas.inner,
    mode,
    index,
    tmpl,
    coords?=Some(coords),
    text?=item.text,
    rgba?=item.rgba,
    iw?=Some(item.iw),
    ih?=Some(item.ih),
    family?=item.family,
    imbuf?=item.imbuf.map(fn(ib) { ib.inner }),
    src?=item.src,
    video?=item.video.map(fn(v) { v.inner }),
    effect_inputs?=Some(eff_in),
    effect_floats?=Some(eff_fl),
  )
  let key = @bui.node_addr(canvas.inner)
  keep_item_source(key, item)
}

///|
/// Inserts `item` into the `"canvas"` node's display list, or replaces an
/// existing item that has the same `item.id` (`BK_canvas_set_item`).
///
/// - **Insert vs replace**: looks up `item.id` via C's id hash index. If found,
///   overwrites that existing slot in place (its **list position / paint
///   order does not change** — to move it use `canvas_raise`); if not found,
///   appends a new slot at the end (`d->n` increases by 1, drawn on top).
///   `canvas_count` only increases when `id` was not already present.
/// - **Damage tracking**: marks both the old item's bounding box and the new
///   item's bounding box dirty (clipped to canvas rect, with margins for
///   outlines/AA; when cumulative damaged pixels exceed ~50% of the canvas
///   area it escalates to full-canvas damage) — only changed regions repaint
///   on next `Context::render`/window draw.
/// - **Copies vs borrows**: `coords`, `text`, `rgba` (`iw*ih*4` bytes copied
///   and premultiplied into a kit-owned `ImBuf`), `effect_inputs` (up to 8),
///   `effect_floats` (up to 256) and numeric fields are copied into C before
///   returning; `family` string is interned for process lifetime by the C
///   shim; `imbuf` and `video` are **borrowed** pointers whose wrappers
///   `@kit` retains in its per-canvas keep-alive table until `canvas_delete`
///   for this `id`, `canvas_delete(canvas, -1)`, or node free (not dropped on
///   later replace — intentional safe over-retention). Never `.free()` a
///   borrowed `ImBuf`/`Video` while items referencing it can remain.
/// - `canvas` must be a `"canvas"` node (`Node::new(NodeKind::Canvas)`):
///   `@kit` checks `canvas.kind() != "canvas"` at entry and returns
///   immediately without calling C **and without touching `canvas_keep_alive`**
///   on any non-canvas node or dead/freed handle (`node.kind()` returns `""`
///   for a dead handle). This also covers `canvas_add_item` and
///   `canvas_put_item` (all three share `apply_canvas_item`), preventing
///   keep-alive pollution on rejected calls. Still silently drops the item
///   when `rgba` is `Some` with invalid `iw`/`ih` or short byte length (C shim
///   rejects it; note `keep_item_source` only tracks `imbuf`/`video` sources).
///
/// Example:
/// ```mbt nocheck
/// let canvas = Node::new(NodeKind::Canvas).unwrap()
/// let red = Rgba::rgb(1.0, 0.0, 0.0)
/// let blue = Rgba::rgb(0.0, 0.0, 1.0)
/// canvas_set_item(canvas, CanvasItem::rect(1, 0.0, 0.0, 40.0, 40.0, fill=red))
/// canvas_add_item(canvas, CanvasItem::rect(1, 4.0, 4.0, 10.0, 10.0, fill=blue))
/// ignore(canvas_count(canvas))
/// canvas_set_item(canvas, CanvasItem::rect(1, 0.0, 0.0, 20.0, 20.0, fill=blue))
/// canvas_raise(canvas, 1, true)
/// canvas_delete(canvas, 1)
/// canvas_truncate(canvas, 0)
/// canvas_delete(canvas, -1)
/// let _ = canvas.free()
/// ```
///
/// C: `void BK_canvas_set_item(BKNode * canvas, const BKCanvasItem * item)`
pub fn canvas_set_item(canvas : Node, item : CanvasItem) -> Unit {
  apply_canvas_item(canvas, 0, 0, item)
}

///|
/// Appends `item` to the **end** of the canvas's display list **without
/// checking or deduplicating `item.id`** (`BK_canvas_add_item`).
///
/// Unlike `canvas_set_item`, `canvas_add_item` never looks up existing ids:
/// calling it twice with the same `id` creates **two** items in the list, and
/// `canvas_count` increases by 1 each call. The appended item draws last
/// (topmost) in paint order (unless `Pass` or reordering changes effective
/// overlap via `canvas_raise`).
///
/// Consequences of duplicate ids to keep in mind: `canvas_delete(canvas, id)`
/// later removes **all** items with that `id`, whereas `canvas_raise(canvas,
/// id, ...)` moves only one matching item found by the id index, and
/// `canvas_set_item` replaces one matching slot. Keep ids unique when using
/// `set_item`/`raise` and reserve `add_item` for lists you rebuild or clear
/// wholesale. Copy/borrow/keep-alive rules for fields (`coords`, `text`,
/// `rgba` copied; `family` interned; `imbuf`/`video` borrowed and retained by
/// `@kit`) are identical to `canvas_set_item`. Intended for `"canvas"` nodes
/// (`NodeKind::Canvas`).
///
/// C: `void BK_canvas_add_item(BKNode * canvas, const BKCanvasItem * item)`
pub fn canvas_add_item(canvas : Node, item : CanvasItem) -> Unit {
  apply_canvas_item(canvas, 1, 0, item)
}

///|
/// Overwrites the display-list slot at 0-based `index` with `item`, reusing
/// the slot's internal buffers (`BK_canvas_put_item`). Designed for
/// immediate-mode hosts that rebuild a whole display list every frame.
///
/// - `index` is a **slot index, not an item id**: C clamps it to `0..count`
///   (`BK_CLAMP(index, 0, d->n)`). `index < 0` writes slot `0`; `index ==
///   count` (and `index > count` after clamping) **appends** a new item at
///   the end and increases `count` by 1; otherwise replaces slot `index`.
/// - Does not match by `item.id`: `item.id` simply becomes the id stored at
///   that slot (and C invalidates its id hash index). Changed or new items
///   are damaged for redraw; when an existing slot's item is unchanged
///   (`citem_same` — for non-buffer items matching fields) and canvas is not
///   already fully damaged, C skips re-damaging it ("only items that changed
///   are redrawn"). Note pixel/`ImBuf`/`Video` items are conservatively
///   treated as changed because their buffers can change contents in place.
/// - Typical rebuild pattern: for `i` in `0..new_items.length()` call
///   `canvas_put_item(canvas, i, items[i])`, then call `canvas_truncate(canvas,
///   items.length())` once to drop leftover slots from a previously longer
///   frame. `canvas_truncate` never grows count, so `put_item` must be what
///   appends new slots first.
/// - Field copy/borrow and keep-alive rules (`imbuf`/`video` borrowed and
///   retained by `@kit` until `canvas_delete`/node free) match `canvas_set_item`.
///   Guarded by `@kit` on `canvas.kind() != "canvas"`: no-op on non-canvas or
///   dead nodes with no C call and no keep-alive change (C also checks class).
///
/// C: `void BK_canvas_put_item(BKNode * canvas, int index, const BKCanvasItem * item)`
pub fn canvas_put_item(canvas : Node, index : Int, item : CanvasItem) -> Unit {
  apply_canvas_item(canvas, 2, index, item)
}

///|
/// Drops display-list items past index `count` (`BK_canvas_truncate`):
/// items at indices `0 .. min(count, current_count) - 1` survive and items
/// from `count` to the end are freed and marked damaged for repaint.
///
/// - `count` is clamped by C to `0..current_count`: `count <= 0` removes all
///   items, `count >= current_count` changes nothing. **`canvas_truncate`
///   never grows the item count** — growing is done by `canvas_put_item`
///   (append at `index == count`), `canvas_add_item` or `canvas_set_item`.
/// - Invalidates C's id lookup index. C item memory (`coords`, `text`,
///   buffers, `fx_floats`) of removed slots is freed immediately.
/// - **Keep-alive over-retention note**: `@kit`'s `canvas_keep_alive` table
///   deliberately does **not** remove retained borrowed `ImBuf`/`Video`
///   wrappers on `canvas_truncate` (so surviving duplicate-id items or slot
///   moves can never lose a buffer C still borrows). Retained wrappers for
///   truncated-away items are only released by `canvas_delete(canvas, id)`
///   for their specific id, `canvas_delete(canvas, -1)` (clears all
///   keep-alives for the canvas), or freeing the canvas node via `Node::free`
///   (directly or through an ancestor). Keep that in mind if cycling many
///   borrowed images through changing ids. `@kit` returns early when
///   `canvas.kind() != "canvas"` (non-canvas or dead handle), so non-canvas
///   calls are safe no-ops (C also checks class).
///
/// C: `void BK_canvas_truncate(BKNode * canvas, int count)`
pub fn canvas_truncate(canvas : Node, count : Int) -> Unit {
  if canvas.kind() != "canvas" {
    return
  }
  @bui.canvas_truncate(canvas.inner, count)
}

///|
/// Deletes item(s) by id from a canvas's display list (`BK_canvas_delete`):
///
/// - `id >= 0`: removes **every** item whose `item.id == id` (loops via the
///   id lookup index until no match remains — so even duplicate ids created
///   by `canvas_add_item` are all removed, compacting slots in order), marking
///   each removed item's bounding box damaged. Also drops `@kit`'s retained
///   keep-alive list of borrowed `ImBuf`/`Video` wrappers registered for this
///   `id`, so if you held the last external reference to one of those buffers
///   and now want it freed, C no longer references it and you may free it.
/// - `id < 0`: clears **all** items on the canvas (frees every slot's C item
///   data, sets item count to `0`), invalidates the whole node, and clears
///   `@kit`'s entire borrowed-source keep-alive map for this canvas (safe to
///   free any `ImBuf`s you exclusively own afterwards, provided no other node
///   or canvas still borrows them).
///
/// **Kind guard**: `@kit` checks `canvas.kind() != "canvas"` before anything
/// else and returns without calling C and **without touching
/// `canvas_keep_alive`** when given a non-canvas node or a dead/freed handle
/// (`node.kind()` is `""` on dead handles). This guard lives in `@kit` because
/// unguarded C `BK_canvas_delete` reads `CANVAS(n)` (`n->ext` cast) without a
/// class check (undefined behaviour on non-canvas nodes). Borrows/keep-alives
/// released on a valid canvas do not affect other ids' entries.
///
/// C: `void BK_canvas_delete(BKNode * canvas, int id)`
pub fn canvas_delete(canvas : Node, id : Int) -> Unit {
  if canvas.kind() != "canvas" {
    return
  }
  @bui.canvas_delete(canvas.inner, id)
  let key = @bui.node_addr(canvas.inner)
  if id < 0 {
    canvas_keep_alive.remove(key)
  } else {
    drop_item_source(key, id)
  }
}

///|
/// Moves an item with `id` to the **top** (`to_top = true`) or **bottom**
/// (`to_top = false`) of the canvas display list (`BK_canvas_raise`).
///
/// - Top (`to_top = true`): item is moved to the last slot (`d->n - 1`) and is
///   drawn **last / on top of all other items**.
/// - Bottom (`to_top = false`): item is moved to slot `0` and is drawn
///   **first / behind all other items**.
/// - Only one matching item is moved (`canvas_find` finds a single slot; if
///   duplicate ids exist others stay put). Item count, `id`, fields and
///   borrowed keep-alive entries are unchanged. No-op when `id` is not in the
///   list (`canvas_find` returns `< 0`).
/// - Invalidates C's id index and marks the destination bounding box damaged.
///
/// **Kind guard**: `@kit` checks `canvas.kind() != "canvas"` first and returns
/// cleanly on non-canvas or dead nodes without calling C. Unguarded C
/// `BK_canvas_raise` casts `n->ext` to `CanvasData` without checking node
/// class, which is why `@kit` guards it.
///
/// C: `void BK_canvas_raise(BKNode * canvas, int id, int to_top)`
pub fn canvas_raise(canvas : Node, id : Int, to_top : Bool) -> Unit {
  if canvas.kind() != "canvas" {
    return
  }
  @bui.canvas_raise(canvas.inner, id, if to_top { 1 } else { 0 })
}

///|
/// Returns the current number of items in a `"canvas"` node's display list
/// (`BK_canvas_count`, C `CANVAS(n)->n`).
///
/// Counts all slots including `hidden` items and `Pass` items, and including
/// duplicate-id items added via `canvas_add_item`. Returns `0` for a fresh
/// empty canvas, after `canvas_truncate(canvas, 0)` or `canvas_delete(canvas,
/// -1)`. Useful as the next append index for `canvas_put_item(canvas,
/// canvas_count(canvas), item)` or to size loops over `0..count`.
///
/// **Kind guard**: `@kit` checks `canvas.kind() != "canvas"` first and returns
/// `0` on any non-canvas node or dead/freed handle without calling C. Unguarded
/// C `BK_canvas_count` has **no class check** (`CANVAS(n)->n` dereferences
/// `n->ext` directly — undefined behaviour on other node types), which is why
/// `@kit` guards it. Returns `Int` (C `int`) on a live `"canvas"` node.
///
/// C: `int BK_canvas_count(BKNode * canvas)`
pub fn canvas_count(canvas : Node) -> Int {
  if canvas.kind() != "canvas" {
    return 0
  }
  @bui.canvas_count(canvas.inner)
}
