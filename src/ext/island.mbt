// Native control islands: a custom-painted background node with real kit
// widget nodes placed at absolute layout rectangles on top of it, in one kit
// `Context` (headless raster or a window's context).

///|
/// A host that owns a kit `Frame` with a full-size custom-painted background
/// and a set of `NativeControl` widgets placed at arbitrary rectangles.
///
/// ```mbt nocheck
/// let host = IslandHost::new(width=200, height=80)
/// let input = NativeControl::input(placeholder="Name")
/// let _ = host.add_control("name", input, 10.0, 10.0, 180.0, 26.0)
/// let _ = host.set_text("name", "Ada")
/// let pixels = host.render()
/// host.free()
/// ```
pub struct IslandHost {
  priv root : @kit.Node
  priv custom : @kit.Node
  priv ctx : @kit.Context
  priv raster : @kit.Raster
  priv width : Int
  priv height : Int
  priv controls : Map[String, NativeControl]
}

///|
/// Creates an island host of `width` x `height`. `draw` paints the
/// background each frame (receives a `Painter` over the raster); without it
/// the background is a dark solid fill.
pub fn IslandHost::new(
  width? : Int,
  height? : Int,
  draw? : (Painter) -> Unit
) -> IslandHost {
  let wr = width.unwrap_or(320)
  let hr = height.unwrap_or(200)
  let w = if wr < 1 { 1 } else { wr }
  let h = if hr < 1 { 1 } else { hr }
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  // An opaque root stops kit from clearing the target raster with the theme
  // region background, so the island composites over what is already there.
  let _ = root.set_num("opaque", 1.0)
  let custom = @kit.Node::new(@kit.NodeKind::Custom).unwrap()
  custom.geom_set_manager(@kit.GeomManager::Pack)
  custom.geom_set("fill", 1.0)
  custom.geom_set("expand", 1.0)
  let bg_fn : (Painter) -> Unit = match draw {
    Some(f) => f
    None => fn(p : Painter) {
      p.fill_rect(
        0.0,
        0.0,
        w.to_double(),
        h.to_double(),
        { r: 0.12, g: 0.12, b: 0.18, a: 1.0 },
      )
    }
  }
  let cls = @kit.CustomClass::new(
    draw=fn(raster : @kit.Raster, _rect : @kit.Rect) -> Unit {
      let p = Painter::new(raster)
      bg_fn(p)
    },
  )
  let _ = cls.attach(custom)
  let _ = root.add(custom)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(w, h).unwrap()
  // Transparent target: premultiplied 0xAARRGGBB so the rendered island can be
  // composited over a previously painted page.
  raster.set_alpha(true)
  {
    root,
    custom,
    ctx,
    raster,
    width: w,
    height: h,
    controls: Map([]),
  }
}

///|
/// The root kit node (add it to a window or inspect its subtree).
pub fn IslandHost::root(self : IslandHost) -> @kit.Node {
  self.root
}

///|
/// Returns the full-size custom-painted background `@kit.Node` inside the host frame.
pub fn IslandHost::background_node(self : IslandHost) -> @kit.Node {
  self.custom
}

///|
/// Adds a control with an id at `(x, y, w, h)` (Place geometry). Returns
/// `false` when the id is already used or the node could not be added.
pub fn IslandHost::add_control(
  self : IslandHost,
  id : String,
  ctrl : NativeControl,
  x : Double,
  y : Double,
  w : Double,
  h : Double
) -> Bool {
  if self.controls.contains(id) {
    return false
  }
  ctrl.place(x, y, w, h)
  if !self.root.add(ctrl.node) {
    return false
  }
  self.controls[id] = ctrl
  true
}

///|
/// Removes a control from the host frame (the node is not freed; its wrapper
/// remains valid and can be re-added).
pub fn IslandHost::remove_control(self : IslandHost, id : String) -> Bool {
  match self.controls.get(id) {
    Some(c) => {
      self.root.remove(c.node)
      let _ = self.controls.remove(id)
      true
    }
    None => false
  }
}

///|
/// Moves / resizes a control.
pub fn IslandHost::place(
  self : IslandHost,
  id : String,
  x : Double,
  y : Double,
  w : Double,
  h : Double
) -> Bool {
  match self.controls.get(id) {
    Some(c) => {
      c.place(x, y, w, h)
      true
    }
    None => false
  }
}

///|
/// Returns `true` when a control with `id` is currently hosted.
pub fn IslandHost::has_control(self : IslandHost, id : String) -> Bool {
  self.controls.contains(id)
}

///|
/// Returns the number of controls currently hosted.
pub fn IslandHost::control_count(self : IslandHost) -> Int {
  self.controls.length()
}

///|
/// Sets the text of a hosted control.
pub fn IslandHost::set_text(self : IslandHost, id : String, text : String) -> Bool {
  match self.controls.get(id) {
    Some(c) => c.set_text(text)
    None => false
  }
}

///|
/// Reads the text of a hosted control.
pub fn IslandHost::text(self : IslandHost, id : String) -> String? {
  match self.controls.get(id) {
    Some(c) => Some(c.text())
    None => None
  }
}

///|
/// Sets the numeric value of hosted control `id`; forwards the control's result, or `false` when `id` is not hosted.
pub fn IslandHost::set_value(self : IslandHost, id : String, value : Double) -> Bool {
  match self.controls.get(id) {
    Some(c) => c.set_value(value)
    None => false
  }
}

///|
/// Reads the numeric value of hosted control `id` (`None` when `id` is not hosted).
pub fn IslandHost::value(self : IslandHost, id : String) -> Double? {
  match self.controls.get(id) {
    Some(c) => Some(c.value())
    None => None
  }
}

///|
/// Gives keyboard focus to a hosted control (or clears focus when `id` is
/// `None`).
pub fn IslandHost::focus(self : IslandHost, id : String?) -> Bool {
  match id {
    Some(key) =>
      match self.controls.get(key) {
        Some(c) => {
          self.ctx.focus_node(Some(c.node))
          true
        }
        None => false
      }
    None => {
      self.ctx.focus_node(None)
      true
    }
  }
}

///|
/// The id of the focused control (`None` when focus is elsewhere).
pub fn IslandHost::focused(self : IslandHost) -> String? {
  match self.ctx.focus() {
    Some(f) => {
      let addr = @bui.node_addr(f.raw())
      for id, c in self.controls {
        if @bui.node_addr(c.node.raw()) == addr {
          return Some(id)
        }
      }
      None
    }
    None => None
  }
}

///|
/// Renders the whole island tree into the offscreen raster (`full` redraw)
/// and returns its pixels (`0xAARRGGBB` premultiplied / `0x00RRGGBB`).
pub fn IslandHost::render(self : IslandHost) -> Bytes? {
  let _ = self.ctx.render(self.raster, self.width, self.height, full=true)
  self.raster.pixels()
}

///|
/// Renders the island tree into a caller-provided raster (window mode).
pub fn IslandHost::render_to(
  self : IslandHost,
  raster : @kit.Raster,
  width : Int,
  height : Int
) -> Int {
  self.ctx.render(raster, width, height, full=true)
}

///|
/// Synthesises a plain paint of the background (without re-rendering widgets)
/// for tests/diagnostics; returns the latest rendered pixels.
pub fn IslandHost::pixels(self : IslandHost) -> Bytes? {
  self.raster.pixels()
}

///|
/// Renders the island into its own raster after clearing it to transparent
/// (premultiplied `0xAARRGGBB`, 4 bytes per pixel), for compositing over a
/// previously painted page. Returns the pixels (`width * height * 4` bytes).
pub fn IslandHost::render_transparent(self : IslandHost) -> Bytes? {
  self.raster.clear(0, 0, self.width, self.height)
  let _ = self.ctx.render(self.raster, self.width, self.height, full=true)
  self.raster.pixels()
}

///|
/// Clears and renders the island into its internal transparent raster (same
/// rendering as `render_transparent`) and returns that raster so callers can
/// crop individual control rectangles directly without copying a full-frame
/// `Bytes` buffer on every frame.
///
/// The returned handle is **borrowed**: it is owned by this `IslandHost`, must
/// never be freed by the caller, and its pixels are overwritten by the next
/// render on this host. Its lifetime ends with `IslandHost::free`.
pub fn IslandHost::render_transparent_raster(self : IslandHost) -> @kit.Raster {
  self.raster.clear(0, 0, self.width, self.height)
  let _ = self.ctx.render(self.raster, self.width, self.height, full=true)
  self.raster
}

///|
/// Returns an opaque O(1) token for the node currently holding kit focus in
/// this island's context (`0` when no node has focus). Unlike `focused`, which
/// maps focus back to a registered control id and can return `None` when kit
/// focus sits on an inner child node, this reads `Context::focus` directly.
/// Borrowed read-only query: transfers no ownership and never frees anything.
pub fn IslandHost::focus_token(self : IslandHost) -> UInt64 {
  match self.ctx.focus() {
    Some(f) => @bui.node_addr(f.raw())
    None => 0UL
  }
}

///|
/// Reports whether the island's kit context still needs a fresh render pass:
/// either kit tracks dirty layout/repaint regions (`Context::needs_render`) or
/// kit widget/scroll/custom animations are still running (`Context::animating`).
/// Overlay caches in `@ui` must not reuse previously captured overlay bitmaps
/// while this is `true`, because kit's `render` advances widget animations.
/// Reads borrowed state only; ownership of the host is unchanged.
pub fn IslandHost::needs_render(self : IslandHost) -> Bool {
  self.ctx.needs_render() || self.ctx.animating()
}

///|
/// Whether a popup (an open dropdown/select list or menu) is currently open
/// in this host's kit context.
pub fn IslandHost::has_popup(self : IslandHost) -> Bool {
  @kit.popup_count(self.ctx) > 0
}

///|
/// The rectangles of the currently open popups, in host pixel coordinates.
pub fn IslandHost::popup_rects(self : IslandHost) -> Array[@kit.Rect] {
  let out : Array[@kit.Rect] = []
  let n = @kit.popup_count(self.ctx)
  for i = 0; i < n; i = i + 1 {
    match @kit.popup(self.ctx, i) {
      Some(p) => out.push(p.rect())
      None => ()
    }
  }
  out
}

///|
/// Returns the host offscreen raster width in pixels.
pub fn IslandHost::width(self : IslandHost) -> Int {
  self.width
}

///|
/// Returns the host offscreen raster height in pixels.
pub fn IslandHost::height(self : IslandHost) -> Int {
  self.height
}

///|
/// Forwards a pointer press at `(x, y)` to the kit context.
pub fn IslandHost::press(self : IslandHost, x : Int, y : Int, mods? : Int) -> Bool {
  self.ctx.press(x, y, mods.unwrap_or(@kit.MOD_BUTTON1))
}

///|
/// Forwards a pointer button release at `(x, y)` to the kit context (`mods` defaults to `MOD_BUTTON1`).
pub fn IslandHost::release(self : IslandHost, x : Int, y : Int, mods? : Int) -> Bool {
  self.ctx.release(x, y, mods.unwrap_or(@kit.MOD_BUTTON1))
}

///|
/// Forwards pointer motion to `(x, y)` to the kit context (`mods` defaults to `0`).
pub fn IslandHost::motion(self : IslandHost, x : Int, y : Int, mods? : Int) -> Bool {
  self.ctx.motion(x, y, mods.unwrap_or(0))
}

///|
/// Forwards a key press with typed `text`, `keysym` and modifier bitmask `mods` (default `0`) to the kit context.
pub fn IslandHost::key(self : IslandHost, text : String, keysym : String, mods? : Int) -> Bool {
  self.ctx.key(text, keysym, mods.unwrap_or(0))
}

///|
/// Forwards a key release for `keysym` with modifier bitmask `mods` (default `0`) to the kit context.
pub fn IslandHost::key_release(self : IslandHost, keysym : String, mods? : Int) -> Bool {
  self.ctx.key_release(keysym, mods.unwrap_or(0))
}

///|
/// Forwards a mouse-wheel event at `(x, y)` with `delta` and modifier bitmask `mods` (default `0`) to the kit context.
pub fn IslandHost::wheel(self : IslandHost, x : Int, y : Int, delta : Int, mods? : Int) -> Bool {
  self.ctx.wheel(x, y, delta, mods.unwrap_or(0))
}

///|
/// Forwards an undo command to the host's kit context; returns whether it succeeded.
pub fn IslandHost::undo(self : IslandHost) -> Bool {
  self.ctx.undo()
}

///|
/// Forwards a redo command to the host's kit context; returns whether it succeeded.
pub fn IslandHost::redo(self : IslandHost) -> Bool {
  self.ctx.redo()
}

///|
/// Reads clipboard text through the host's kit context.
pub fn IslandHost::clipboard_get(self : IslandHost) -> String? {
  self.ctx.clipboard_get()
}

///|
/// Writes `text` to the clipboard through the host's kit context.
pub fn IslandHost::clipboard_set(self : IslandHost, text : String) -> Unit {
  self.ctx.clipboard_set(text)
}

///|
/// The node hit at `(x, y)` (for diagnostics / tests).
pub fn IslandHost::hit_kind(self : IslandHost, x : Int, y : Int) -> String? {
  match self.ctx.hit_at(x, y) {
    Some(n) => Some(n.kind())
    None => None
  }
}

///|
/// Installs an event callback on the host's context (`kind` is the raw kit
/// `BK_EV_*` kind, `a`/`b` the payload numbers).
pub fn IslandHost::set_event_callback(
  self : IslandHost,
  emit : (@kit.Event) -> Unit
) -> Unit {
  self.ctx.set_host(Some(@kit.Host::new(emit=emit)))
}

///|
/// Frees the context, raster and node tree (idempotent).
pub fn IslandHost::free(self : IslandHost) -> Unit {
  let _ = self.ctx.free()
  let _ = self.raster.free()
  let _ = self.root.free()
}
