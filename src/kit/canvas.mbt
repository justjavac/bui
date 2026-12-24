// Canvas display lists: a "canvas" node holds items drawn in order
// (C: BK_canvas_set_item/add_item/put_item/truncate/delete/raise/count,
//  BKCanvasItem, BK_ITEM_*, BK_FIT_*, BK_ANCHOR_*).

///|
/// The kinds of item a canvas draws (`BK_ITEM_*`).
pub(all) enum ItemKind {
  /// Axis-aligned rectangle (`BK_ITEM_RECT`, `0`).
  Rect
  /// Ellipse inscribed in the item box (`BK_ITEM_OVAL`, `1`).
  Oval
  /// Polyline through `coords` (`BK_ITEM_LINE`, `2`).
  Line
  /// Polygon through `coords` (`BK_ITEM_POLYGON`, `3`).
  Polygon
  /// Text string (`BK_ITEM_TEXT`, `4`).
  Text
  /// Arc / pieslice inside the item box (`BK_ITEM_ARC`, `5`).
  Arc
  /// Image fitted or placed in canvas space (`BK_ITEM_IMAGE`, `6`).
  Image
  /// Rounded rectangle (`BK_ITEM_ROUNDRECT`, `7`).
  RoundRect
  /// GPU shader effect over a box, with fallback image (`BK_ITEM_EFFECT`, `8`).
  Effect
  /// Offscreen render-target pass (`BK_ITEM_PASS`, `9`); not drawn directly.
  Pass
  /// CSS outer box-shadow (`BK_ITEM_SHADOW`, `10`).
  Shadow
}

///|
/// Returns the C `BK_ITEM_*` integer of this item kind (`0` rect .. `10` shadow).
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
/// Decodes a `BK_ITEM_*` integer code (`0..10`); unknown values fall back to `Rect`.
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
/// Where an image item gets its pixels from.
pub(all) enum ImageSource {
  /// Straight RGBA bytes `w * h * 4` (copied by the kit).
  Pixels(Bytes, Int, Int)
  /// A decoded buffer (borrowed: `@kit` keeps it alive while the item lives).
  ImBuf(ImBuf)
  /// A file/URL decoded through the image cache; `fit` fits it into the box.
  Source(String, Fit)
  /// A video's current frame (borrowed: `@kit` keeps it alive while the item lives).
  Video(Video)
}

///|
/// One canvas display-list item (`BKCanvasItem`). Build one with a
/// constructor such as `CanvasItem::rect` and set any public field directly.
pub(all) struct CanvasItem {
  /// Item shape/kind (`ItemKind`).
  mut kind : ItemKind
  /// Caller-chosen item id (`canvas_set_item` replaces by id, `canvas_delete` removes by id).
  mut id : Int
  /// Flat coordinate list (x0, y0, x1, y1, ...) in canvas space.
  mut coords : Array[Double]
  /// Fill colour (also `Line` stroke colour when `a > 0`; `a = 0` = none).
  mut fill : Rgba
  /// Outline/stroke colour (`a = 0` draws no outline; `Line` fallback colour).
  mut outline : Rgba
  /// Line/outline width in canvas pixels (blur sigma for `Shadow`).
  mut width : Double
  /// Corner radius (shadow box radius for `Shadow` items).
  mut radius : Double
  /// Text size in pixels (`0` = UI font size; casting-box radius for `Shadow`).
  mut size : Double
  /// Arc start angle in degrees counter-clockwise from 3 o'clock.
  mut start : Double
  /// Arc sweep in degrees (positive counter-clockwise).
  mut extent : Double
  /// Text string for `Text` items (`None` when unset).
  mut text : String?
  /// `ANCHOR_N | ANCHOR_S | ANCHOR_W | ANCHOR_E` bits (`0` = centered).
  mut anchor : Int
  /// Straight RGBA pixels (`iw * ih * 4` bytes) for a `Pixels` source (copied by C).
  mut rgba : Bytes?
  /// Width in pixels of the `rgba` pixel buffer.
  mut iw : Int
  /// Height in pixels of the `rgba` pixel buffer.
  mut ih : Int
  /// When `true`, the item is skipped for drawing and hit testing.
  mut hidden : Bool
  /// Font style bits (`FONT_BOLD | FONT_ITALIC | FONT_UNDERLINE`).
  mut text_flags : Int
  /// Optional clip rectangle `(x, y, w, h)` in canvas space (`None` = no item clip).
  mut clip : Rect?
  /// Font family for `Text` items (`None` = UI font).
  mut family : String?
  /// Image source path or URL decoded through the image cache.
  mut src : String?
  /// How an image is fitted into its box (`Fit`, CSS `object-fit`).
  mut fit : Fit
  /// Animated source frame: `0` plays animation, `n > 0` shows frame `n - 1` paused.
  mut frame : Int
  /// When `true`, pointer hits pass through this item (with canvas `hititems`).
  mut no_hit : Bool
  /// GPU effect id (`Pass` with `0` fills `effect_target` with `fill`).
  mut effect : Int
  /// BUI texture ids sampled by the GPU effect (unused slots `0`).
  mut effect_inputs : Array[Int]
  /// Float uniforms passed to the GPU effect.
  mut effect_floats : Array[Double]
  /// Image fade-out amount (`0.0` opaque .. `1.0` invisible / not drawn).
  mut fade : Double
  /// Render-target texture id that a `Pass` item draws into.
  mut effect_target : Int
  /// Decoded `ImBuf` source (kept alive by `@kit` while set on the canvas).
  mut imbuf : ImBuf?
  /// `Video` source for its current frame (kept alive by `@kit` while set).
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
/// Creates a `Rect` item over `(x, y, w, h)` in canvas space (optional `radius` rounds it; default paint is transparent).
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
/// Creates a `RoundRect` item over `(x, y, w, h)` with corner radius `radius` and optional paint.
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
/// Creates an `Oval` item inscribed in `(x, y, w, h)` with optional `fill`, `outline` and stroke `width`.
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
/// Creates a `Line` polyline through `pts` (`(x, y)` canvas pairs); `color` sets `fill` and `width` the stroke width.
pub fn CanvasItem::line(
  id : Int,
  pts : Array[(Double, Double)],
  color? : Rgba,
  width? : Double
) -> CanvasItem {
  with_paint(canvas_item_base(Line, id, flat_pts(pts)), fill?=color, width?=width)
}

///|
/// Creates a `Polygon` from `pts` in canvas space with optional `fill`, `outline` and outline `width`.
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
/// Creates an `Arc` pieslice in `(x, y, w, h)` from `start` degrees sweeping `extent` counter-clockwise (0 = 3 o'clock).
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
/// A text item at `(x, y)`; `anchor` uses `ANCHOR_*` bits (`0` centres).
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
/// An image item fitted into the box `(x, y, w, h)`.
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
/// A GPU effect item over the box `(x, y, w, h)`. Where no GPU can run the
/// effect, the fallback image (`fallback`) is drawn if given.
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
/// A render-target pass (`BK_ITEM_PASS`): runs `effect` over `target` when
/// the canvas is redrawn; `effect == 0` fills the target with `fill`.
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
  it.effect_floats = floats.unwrap_or([])
  match fill {
    Some(c) => it.fill = c
    None => ()
  }
  it
}

///|
/// A CSS outer box-shadow (`BK_ITEM_SHADOW`): `shadow` is the shadow's box
/// (offset and spread applied), `box` the box that casts it; `radius` is
/// the shadow box's corner radius, `box_radius` the casting box's, `blur`
/// the Gaussian sigma (`0` = hard edge).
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
/// C: `void BK_canvas_set_item(BKNode * canvas, const BKCanvasItem * item)`
///
/// Inserts an item or replaces the one with the same id.
pub fn canvas_set_item(canvas : Node, item : CanvasItem) -> Unit {
  apply_canvas_item(canvas, 0, 0, item)
}

///|
/// C: `void BK_canvas_add_item(BKNode * canvas, const BKCanvasItem * item)`
///
/// Appends an item (ids are not checked).
pub fn canvas_add_item(canvas : Node, item : CanvasItem) -> Unit {
  apply_canvas_item(canvas, 1, 0, item)
}

///|
/// C: `void BK_canvas_put_item(BKNode * canvas, int index, const BKCanvasItem * item)`
///
/// Overwrites the item at `index` (`index == count` appends), reusing its
/// buffers: call `canvas_truncate` with the new count after a rebuild.
pub fn canvas_put_item(canvas : Node, index : Int, item : CanvasItem) -> Unit {
  apply_canvas_item(canvas, 2, index, item)
}

///|
/// C: `void BK_canvas_truncate(BKNode * canvas, int count)`
///
/// Drops the items past `count` (`count` is clamped by C to `0..current count`;
/// `canvas_truncate` never grows the item count). Keep-alive references are
/// retained for any surviving items and cleaned up on `canvas_delete` or node
/// free so surviving borrowed buffers can never be collected early.
pub fn canvas_truncate(canvas : Node, count : Int) -> Unit {
  @bui.canvas_truncate(canvas.inner, count)
}

///|
/// C: `void BK_canvas_delete(BKNode * canvas, int id)`
///
/// Deletes the item with `id` (`id < 0` clears the canvas).
pub fn canvas_delete(canvas : Node, id : Int) -> Unit {
  @bui.canvas_delete(canvas.inner, id)
  let key = @bui.node_addr(canvas.inner)
  if id < 0 {
    canvas_keep_alive.remove(key)
  } else {
    drop_item_source(key, id)
  }
}

///|
/// C: `void BK_canvas_raise(BKNode * canvas, int id, int to_top)`
///
/// Moves the item `id` to the top (`true`) or bottom (`false`) of the list.
pub fn canvas_raise(canvas : Node, id : Int, to_top : Bool) -> Unit {
  @bui.canvas_raise(canvas.inner, id, if to_top { 1 } else { 0 })
}

///|
/// C: `int BK_canvas_count(BKNode * canvas)`
pub fn canvas_count(canvas : Node) -> Int {
  @bui.canvas_count(canvas.inner)
}
