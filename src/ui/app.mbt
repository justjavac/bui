// `App`, `elmish` and headless/windowed sessions.

///|
/// An application: a thunk returning the root `Val[Html]` (called once when
/// the app is mounted; state helpers inside create their cells at that moment).
///
/// Construct with `App::new`, `new`, or the TEA helper `elmish`. Run it in a
/// native window with `run` (blocking), embed it in an external event loop with
/// `mount_window` (non-blocking `WindowHost`), or drive it offscreen in tests
/// with `mount_headless` (`Session`).
///
/// ```mbt nocheck
/// enum Msg {
///   Inc
/// }
///
/// fn counter() -> @ui.App {
///   @ui.elmish(
///     model=0,
///     view=fn(n : Int, emit : @cmd.Emit[Msg]) {
///       @html.div([
///         @html.span(n.to_string()),
///         @html.button(on_click=emit(Inc), "+"),
///       ])
///     },
///     update=fn(n : Int, msg : Msg, _emit : @cmd.Emit[Msg]) {
///       match msg {
///         Inc => (n + 1, @cmd.none)
///       }
///     },
///   )
/// }
/// ```
pub struct App {
  priv mount : () -> (Val[Html], Array[() -> Unit])
}

///|
/// Creates an `App` from a root view thunk returning `Val[Html]`.
/// The thunk is called once when the app is mounted.
pub fn App::new(view : () -> Val[Html]) -> App {
  { mount: fn() -> (Val[Html], Array[() -> Unit]) { (view(), []) }, }
}

///|
/// Top-level constructor (rabbita parity: `@ui.new(view)`).
pub fn new(view : () -> Val[Html]) -> App {
  App::new(view)
}

///|
/// Elmish-style app: one state cell, `view(model, emit)` and
/// `update(model, msg, emit) -> (model, cmd)`.
pub fn[Model : Eq, Msg] elmish(
  model~ : Model,
  view~ : (Model, Emit[Msg]) -> Html,
  update~ : (Model, Msg, Emit[Msg]) -> (Model, Cmd),
  subscriptions? : (Model, Emit[Msg]) -> @sub.Sub,
) -> App {
  {
    mount: fn() -> (Val[Html], Array[() -> Unit]) {
      let (m, emit, cell) = match subscriptions {
        Some(sub_fn) => create_state_cell(model, update=update, subscriptions=sub_fn)
        None => create_state_cell(model, update=update)
      }
      let root = m.view(fn(x : Model) -> Html { view(x, emit) })
      let hooks : Array[() -> Unit] = [fn() { dispose_state_cell(cell) }]
      (root, hooks)
    },
  }
}

///|
/// A mounted application (headless or windowed): owns the evaluated HTML, the
/// layout/render node list and (headless) an offscreen raster.
///
/// In headless sessions (`App::mount_headless`), synthesise input with `click`,
/// `press`/`release`, `key`, `mouse_move`, `wheel`, etc., advance timers,
/// `Cmd::delay` and subscriptions with `tick(ms)`, and release resources with
/// `free` when finished.
///
/// ```mbt nocheck
/// let session = app.mount_headless(width=320, height=240)
/// let _ = session.click(40.0, 30.0)
/// session.tick(100)
/// session.free()
/// ```
pub struct Session {
  priv root_val : Val[Html]
  priv canvas_sid : Int
  priv width : Ref[Int32]
  priv height : Ref[Int32]
  priv theme : @style.Theme
  priv raster : Ref[@kit.Raster?]
  priv nodes : Ref[Array[RNode]]
  priv html : Ref[Html]
  priv pressed : Ref[(Double, Double)?]
  priv hover_path : Ref[String?]
  priv active_path : Ref[String?]
  priv focus_path : Ref[String?]
  priv prev_styles : Ref[Map[String, @style.ComputedStyle]]
  priv transitions : Ref[Map[String, Array[ActiveTransition]]]
  priv keyframes : Ref[Map[String, ActiveKeyframes]]
  priv scroll : Ref[Map[String, (Double, Double)]]
  priv island : Ref[InputIsland?]
  priv free_hooks : Array[() -> Unit]
  priv mut freed : Bool
  priv popup_capture : Ref[Bool]
  priv last_click : Ref[(Int32, String)?]
  priv kf_active : Ref[Bool]
}

///|
fn session_of(
  root_val : Val[Html],
  w : Int32,
  h : Int32,
  theme : @style.Theme,
  raster : @kit.Raster?,
  free_hooks? : Array[() -> Unit],
) -> Session {
  {
    root_val,
    canvas_sid: alloc_canvas_session_sid(),
    width: Ref(w),
    height: Ref(h),
    theme,
    raster: Ref(raster),
    nodes: Ref([]),
    html: Ref(@html.Html::nothing()),
    pressed: Ref(None),
    hover_path: Ref(None),
    active_path: Ref(None),
    focus_path: Ref(None),
    prev_styles: Ref(Map([])),
    transitions: Ref(Map([])),
    keyframes: Ref(Map([])),
    scroll: Ref(Map([])),
    island: Ref(None),
    free_hooks: free_hooks.unwrap_or([]),
    freed: false,
    popup_capture: Ref(false),
    last_click: Ref(None),
    kf_active: Ref(false),
  }
}

///|
/// Mounts the app offscreen: evaluates the view, drains initial commands and
/// renders the first frame into a `w` x `h` raster.
pub fn App::mount_headless(
  self : App,
  width? : Int32,
  height? : Int32,
  theme? : @style.Theme,
) -> Session {
  let w = width.unwrap_or(640)
  let h = height.unwrap_or(480)
  let th = theme.unwrap_or(@style.Theme::dark())
  let (root_val, hooks) = (self.mount)()
  let raster = @kit.Raster::new(w, h)
  let s = session_of(root_val, w, h, th, raster, free_hooks=hooks)
  let _ = drain()
  s.flush()
  s
}

///|
/// Evaluates the root `Val`, runs transitions / keyframe animations against
/// the virtual clock and returns the render tree for a `w` x `h` viewport.
fn Session::compute_nodes(self : Session, w : Int32, h : Int32) -> Array[RNode] {
  let html = self.root_val.evaluate()
  self.html.val = html
  let now = now_ms()
  let flags = self.current_flags()
  // Discovery pass: compute base (unanimated) styles for every element path.
  let base_styles : Map[String, @style.ComputedStyle] = Map([])
  let empty : Map[String, @style.ComputedStyle] = Map([])
  let probe_nodes = layout_html(
    html,
    w,
    h,
    self.theme,
    flags,
    empty,
    Some(base_styles),
    self.scroll.val,
  )
  let overrides : Map[String, @style.ComputedStyle] = Map([])
  // 1. advance running transitions onto target base styles, composed in order
  let next_t : Map[String, Array[ActiveTransition]] = Map([])
  for path, list in self.transitions.val {
    if base_styles.contains(path) {
      let mut acc = base_styles[path]
      let keep : Array[ActiveTransition] = []
      for at in list {
        let (finished, next_acc) = transition_project(at, now, acc)
        acc = next_acc
        if !finished {
          keep.push(at)
        }
      }
      if keep.length() > 0 {
        next_t[path] = keep
        overrides[path] = acc
      }
    }
  }
  // 2. start transitions for elements whose base style changed. Each matching
  // declaration gets its own ActiveTransition; new declarations supersede
  // running ones on overlapping properties, and unrelated running transitions
  // keep going.
  let prev = self.prev_styles.val
  for path, new_cs in base_styles {
    match prev.get(path) {
      Some(old_cs) =>
        if old_cs != new_cs {
          let specs = if new_cs.transition.length() > 0 {
            transition_specs_for_change(new_cs.transition, old_cs, new_cs)
          } else {
            []
          }
          if specs.length() > 0 || next_t.contains(path) {
            let from_cs = match overrides.get(path) {
              Some(o) => o
              None => old_cs
            }
            let surviving : Array[ActiveTransition] = []
            match next_t.get(path) {
              Some(cur) =>
                for at in cur {
                  let mut superseded = false
                  for spec in specs {
                    if transition_specs_overlap(at.spec, spec) {
                      superseded = true
                      break
                    }
                  }
                  if !superseded &&
                    !transition_property_changed(at.spec.property, old_cs, new_cs) {
                    surviving.push(at)
                  }
                }
              None => ()
            }
            for spec in specs {
              surviving.push({
                from: from_cs,
                to: new_cs,
                start_ms: now,
                spec,
              })
            }
            let mut acc = new_cs
            let keep : Array[ActiveTransition] = []
            for at in surviving {
              let (finished, next_acc) = transition_project(at, now, acc)
              acc = next_acc
              if !finished {
                keep.push(at)
              }
            }
            if keep.length() > 0 {
              next_t[path] = keep
              overrides[path] = acc
            } else {
              let _ = next_t.remove(path)
              let _ = overrides.remove(path)
            }
          }
        }
      None => ()
    }
  }
  // 3. keyframe animations declared on the element's base style.
  // Keep each `ak` in `self.keyframes.val` while its declaration is present,
  // even after playback finishes: fill-mode samples (and non-filling base
  // fallbacks) must not restart the clock on the next frame.
  let next_k : Map[String, ActiveKeyframes] = Map([])
  let mut any_kf_playing = false
  for path, base_cs in base_styles {
    if base_cs.animation.length() > 0 {
      let ak = match self.keyframes.val.get(path) {
        Some(prev_ak) =>
          if prev_ak.anims != base_cs.animation {
            { start_ms: now, anims: base_cs.animation, }
          } else {
            prev_ak
          }
        None => { start_ms: now, anims: base_cs.animation, }
      }
      let (cs_opt, active) = keyframes_at(ak, now, base_cs)
      if active {
        any_kf_playing = true
      }
      next_k[path] = ak
      match cs_opt {
        Some(cs) => overrides[path] = cs
        None => ()
      }
    }
  }
  self.prev_styles.val = base_styles
  self.transitions.val = next_t
  self.keyframes.val = next_k
  self.kf_active.val = any_kf_playing
  if overrides.is_empty() {
    // No transition or keyframe overrides: the second layout pass would receive
    // identical inputs (`style_sink` is write-only and `wraps` restarts empty
    // inside each `layout_html` call), so `probe_nodes` already is the exact
    // render tree. Skipping it avoids re-running layout and text-wrap iterations.
    probe_nodes
  } else {
    layout_html(html, w, h, self.theme, flags, overrides, None, self.scroll.val)
  }
}

///|
/// Whether any transition or keyframe animation is still active (used by the
/// window loop to keep requesting frames).
pub fn Session::has_active_animations(self : Session) -> Bool {
  !self.transitions.val.is_empty() ||
  self.kf_active.val ||
  has_animation_frame_listeners()
}

///|
/// Re-evaluates the root `Val`, recomputes layout and repaints (headless).
pub fn Session::flush(self : Session) -> Unit {
  let w = self.width.val
  let h = self.height.val
  let nodes = self.compute_and_prepare(w, h)
  match self.raster.val {
    Some(r) => self.paint_prepared(r, nodes, w, h)
    None => ()
  }
}

///|
fn Session::compute_and_prepare(
  self : Session,
  w : Int32,
  h : Int32,
) -> Array[RNode] {
  let nodes = self.compute_nodes(w, h)
  self.nodes.val = nodes
  session_canvas_sync(self.canvas_sid, nodes)
  self.prepare_islands(w, h)
  nodes
}

///|
fn Session::paint_prepared(
  self : Session,
  raster : @kit.Raster,
  nodes : Array[RNode],
  w : Int32,
  h : Int32,
) -> Unit {
  push_island_paint_context(self.island.val)
  defer pop_island_paint_context()
  paint_nodes(raster, nodes, w, h, self.theme)
}

///|
/// Recomputes layout at the given size and paints into `raster` (window mode).
fn Session::render_into(
  self : Session,
  raster : @kit.Raster,
  w : Int32,
  h : Int32,
) -> Unit {
  let size_changed = self.width.val != w || self.height.val != h
  self.width.val = w
  self.height.val = h
  if size_changed {
    // Native window size changed (window resize): notify `on_resize`
    // subscribers just like headless `Session::resize` before computing nodes.
    let _ = emit_resize(w.to_double(), h.to_double())
  }
  let nodes = self.compute_and_prepare(w, h)
  self.paint_prepared(raster, nodes, w, h)
}

///|
/// Current viewport width in pixels.
pub fn Session::width(self : Session) -> Int32 {
  self.width.val
}

///|
/// Current viewport height in pixels.
pub fn Session::height(self : Session) -> Int32 {
  self.height.val
}

///|
#borrow(r, out)
extern "c" fn ui_raster_pixels_copy_ffi(r : @bui.Raster, out : Bytes, cap : Int, set_alpha : Int) -> Int = "mb_ui_raster_pixels_copy"

///|
/// RGBA pixels of the headless raster (premultiplied, `0xAARRGGBB` little
/// endian: bytes B, G, R, A). Copies directly from C into a freshly allocated
/// `Bytes` buffer; when the target raster is opaque, alpha bytes are set to 255
/// in the same native pass so callers get exact straight RGB without a second
/// MoonBit-side buffer copy.
pub fn Session::pixels(self : Session) -> Bytes? {
  match self.raster.val {
    Some(r) => {
      let w = r.width()
      let h = r.height()
      if w <= 0 || h <= 0 {
        return None
      }
      let n = w * h * 4
      let buf = Bytes::make(n, b'\x00')
      let set_alpha = if r.alpha() { 0 } else { 1 }
      if ui_raster_pixels_copy_ffi(r.raw(), buf, n, set_alpha) == n {
        Some(buf)
      } else {
        None
      }
    }
    None => None
  }
}

///|
/// The HTML tree of the last rendered frame.
pub fn Session::html(self : Session) -> Html {
  self.html.val
}

///|
/// HTML string of the last rendered frame (debug/test snapshot).
pub fn Session::markup(self : Session) -> String {
  self.html.val.render_to_string()
}

///|
/// Number of nodes in the flat render tree of the last computed frame.
pub fn Session::node_count(self : Session) -> Int32 {
  self.nodes.val.length()
}

///|
/// Absolute rectangle `(x, y, w, h)` of the first node with element id `id`.
pub fn Session::bounds(
  self : Session,
  id : String,
) -> (Double, Double, Double, Double)? {
  let nodes = self.nodes.val
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id {
      let n = nodes[i]
      return Some((n.x, n.y, n.w, n.h))
    }
  }
  None
}

///|
/// All text strings currently rendered, in document order.
pub fn Session::texts(self : Session) -> Array[String] {
  let out : Array[String] = []
  let nodes = self.nodes.val
  for i = 0; i < nodes.length(); i = i + 1 {
    match nodes[i].text {
      Some(t) => out.push(t)
      None => ()
    }
  }
  out
}

///|
/// Whether the current HTML contains the given string in any text node.
pub fn Session::has_text(self : Session, needle : String) -> Bool {
  let ts = self.texts()
  for i = 0; i < ts.length(); i = i + 1 {
    if ts[i].contains(needle) {
      return true
    }
  }
  false
}

///|
/// Bounds of the element whose own text node equals `label` (e.g. a button
/// with that label), searching from the last painted node backwards.
pub fn Session::bounds_by_text(
  self : Session,
  label : String,
) -> (Double, Double, Double, Double)? {
  let nodes = self.nodes.val
  for i = nodes.length() - 1; i >= 0; i = i - 1 {
    match nodes[i].text {
      Some(t) =>
        if t == label && nodes[i].parent >= 0 {
          let p = nodes[nodes[i].parent]
          return Some((p.x, p.y, p.w, p.h))
        }
      None => ()
    }
  }
  None
}

///|
/// Builds the interaction-flag map (hover/active/focus paths) for the next
/// style resolution pass.
fn Session::current_flags(self : Session) -> Map[String, @style.StateFlags] {
  let map : Map[String, @style.StateFlags] = Map([])
  // CSS `:hover` / `:active` also match ancestors of the hovered / pressed
  // node (e.g. hovering a `<span>` inside a button activates the button's
  // `:hover` rule). `focus` stays on the focused element only.
  self.flag_chain_add(map, self.hover_path.val, true, false)
  self.flag_chain_add(map, self.active_path.val, false, true)
  flag_add(map, self.focus_path.val, focus=true)
  map
}

///|
fn Session::flag_chain_add(
  self : Session,
  map : Map[String, @style.StateFlags],
  path_opt : String?,
  hover : Bool,
  active : Bool,
) -> Unit {
  match path_opt {
    Some(path) => {
      let nodes = self.nodes.val
      let mut idx = -1
      for i = 1; i < nodes.length(); i = i + 1 {
        if nodes[i].path == path {
          idx = i
          break
        }
      }
      if idx < 0 {
        flag_add(map, Some(path), hover~, active~)
        return
      }
      let mut cur = idx
      let mut steps = 0
      while cur > 0 && steps <= nodes.length() {
        flag_add(map, Some(nodes[cur].path), hover~, active~)
        cur = nodes[cur].parent
        steps = steps + 1
      }
    }
    None => ()
  }
}

///|
fn flag_add(
  map : Map[String, @style.StateFlags],
  path_opt : String?,
  hover? : Bool,
  active? : Bool,
  focus? : Bool,
) -> Unit {
  match path_opt {
    Some(path) => {
      let base = match map.get(path) {
        Some(f) => f
        None => @style.StateFlags::none()
      }
      map[path] = {
        hover: base.hover || hover.unwrap_or(false),
        active: base.active || active.unwrap_or(false),
        focus: base.focus || focus.unwrap_or(false),
        disabled: base.disabled,
      }
    }
    None => ()
  }
}

///|
/// Id of the currently hovered element (if any).
pub fn Session::hovered(self : Session) -> String? {
  self.id_of_path(self.hover_path.val)
}

///|
/// Id of the currently pressed (active) element (if any).
pub fn Session::active(self : Session) -> String? {
  self.id_of_path(self.active_path.val)
}

///|
/// Id of the currently focused element (if any).
pub fn Session::focused(self : Session) -> String? {
  self.id_of_path(self.focus_path.val)
}

///|
/// Interaction flags of the first rendered node with element id `id`.
pub fn Session::state_flags(self : Session, id : String) -> @style.StateFlags? {
  let nodes = self.nodes.val
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id {
      return Some(nodes[i].flags)
    }
  }
  None
}

///|
/// Resolved style of the first rendered node with element id `id`.
pub fn Session::style_of(self : Session, id : String) -> @style.ComputedStyle? {
  let nodes = self.nodes.val
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id {
      return Some(nodes[i].style)
    }
  }
  None
}

///|
/// Frees session resources (headless raster, native islands and canvas painter
/// registrations); idempotent.
pub fn Session::free(self : Session) -> Unit {
  if self.freed {
    return
  }
  self.freed = true
  for hook in self.free_hooks {
    hook()
  }
  self.free_hooks.clear()
  session_canvas_release(self.canvas_sid)
  match self.raster.val {
    Some(r) => {
      let _ = r.free()
      self.raster.val = None
    }
    None => ()
  }
  match self.island.val {
    Some(st) => {
      st.host.free()
      st.controls.clear()
      st.by_addr.clear()
      self.island.val = None
    }
    None => ()
  }
}

///|
/// Bubbles `name` from node `idx` up through ancestors, running returned
/// commands. Drains when any handler ran; the caller flushes.
fn Session::dispatch_from(
  self : Session,
  idx : Int32,
  name : String,
  data : EventData,
) -> Bool {
  let nodes = self.nodes.val
  let mut i = idx
  let mut any = false
  while i >= 0 {
    let n = nodes[i]
    if n.attrs.has_handler(name) {
      let cmds = n.attrs.dispatch(name, data)
      any = true
      for k = 0; k < cmds.length(); k = k + 1 {
        run_cmd(cmds[k])
      }
    }
    let mut stop = match n.attrs.get("stop_propagation") {
      Some(v) => v == "true"
      None => false
    }
    if !stop && name == "keydown" {
      let plain_stop = match n.attrs.get("stop_plain_keydown") {
        Some(v) => v == "true"
        None => false
      }
      if plain_stop {
        match data {
          KeyData(k) => stop = is_plain_text_key(k)
          _ => ()
        }
      }
    }
    if stop {
      break
    }
    i = n.parent
  }
  if any {
    let _ = drain()
  }
  any
}

///|
/// Dispatches an element-level event on `idx` only (no bubbling: focus/blur).
fn Session::dispatch_self(
  self : Session,
  idx : Int32,
  name : String,
  data : EventData,
) -> Bool {
  let nodes = self.nodes.val
  if idx <= 0 || idx >= nodes.length() {
    return false
  }
  let n = nodes[idx]
  if !n.attrs.has_handler(name) {
    return false
  }
  let cmds = n.attrs.dispatch(name, data)
  for k = 0; k < cmds.length(); k = k + 1 {
    run_cmd(cmds[k])
  }
  let _ = drain()
  true
}

///|
/// Dispatches element-level `blur` / `focus` events when the focus path
/// changes, blur first (matching DOM focus order).
fn Session::focus_boundary(
  self : Session,
  old_path : String?,
  new_path : String?,
) -> Bool {
  if old_path == new_path {
    return false
  }
  let mut any = false
  match old_path {
    Some(_) => {
      let idx = node_index_of_path(self.nodes.val, old_path)
      if idx > 0 && self.dispatch_self(idx, "blur", NoData) {
        any = true
      }
    }
    None => ()
  }
  match new_path {
    Some(_) => {
      let idx = node_index_of_path(self.nodes.val, new_path)
      if idx > 0 && self.dispatch_self(idx, "focus", NoData) {
        any = true
      }
    }
    None => ()
  }
  any
}

///|
fn node_index_of_path(nodes : Array[RNode], path : String?) -> Int32 {
  match path {
    Some(p) =>
      for i = 0; i < nodes.length(); i = i + 1 {
        if nodes[i].path == p {
          return i
        }
      }
    None => ()
  }
  -1
}

///|
fn chain_to_root(nodes : Array[RNode], idx : Int32) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut cur = idx
  while cur >= 0 {
    out.push(cur)
    cur = nodes[cur].parent
  }
  out
}

///|
/// Fires `mouseleave` on nodes that left the hover chain and `mouseenter` on
/// nodes that entered it (element-level, no bubbling, like DOM
/// `mouseenter`/`mouseleave`). Runs the returned commands and drains; the
/// caller flushes.
fn Session::hover_boundary(
  self : Session,
  old_path : String?,
  new_path : String?,
) -> Bool {
  let nodes = self.nodes.val
  let old_idx = node_index_of_path(nodes, old_path)
  let new_idx = node_index_of_path(nodes, new_path)
  if old_idx == new_idx {
    return false
  }
  let old_chain = chain_to_root(nodes, old_idx)
  let new_chain = chain_to_root(nodes, new_idx)
  let mut i = old_chain.length() - 1
  let mut j = new_chain.length() - 1
  while i >= 0 && j >= 0 && old_chain[i] == new_chain[j] {
    i = i - 1
    j = j - 1
  }
  let mut any = false
  for k = 0; k <= i; k = k + 1 {
    let idx = old_chain[k]
    if idx > 0 {
      let n = nodes[idx]
      if n.attrs.has_handler("mouseleave") {
        let cmds = n.attrs.dispatch("mouseleave", NoData)
        any = true
        for c = 0; c < cmds.length(); c = c + 1 {
          run_cmd(cmds[c])
        }
      }
    }
  }
  for k = 0; k <= j; k = k + 1 {
    let idx = new_chain[k]
    if idx > 0 {
      let n = nodes[idx]
      if n.attrs.has_handler("mouseenter") {
        let cmds = n.attrs.dispatch("mouseenter", NoData)
        any = true
        for c = 0; c < cmds.length(); c = c + 1 {
          run_cmd(cmds[c])
        }
      }
    }
  }
  if any {
    let _ = drain()
  }
  any
}

///|
/// Dispatches an event at `(x, y)` starting from the deepest hit node and
/// bubbling up through ancestors.
fn Session::dispatch(
  self : Session,
  name : String,
  data : EventData,
  x : Double,
  y : Double,
) -> Bool {
  let nodes = self.nodes.val
  if nodes.length() == 0 {
    return false
  }
  let idx = hit_test(nodes, x, y)
  self.dispatch_from(idx, name, data)
}

///|
/// Re-resolves `path` against the current render list and bubbles `name` from
/// there. Safe across handlers that re-render the tree.
fn Session::dispatch_to_path(
  self : Session,
  path : String,
  name : String,
  data : EventData,
) -> Bool {
  let idx = node_index_of_path(self.nodes.val, Some(path))
  if idx > 0 {
    self.dispatch_from(idx, name, data)
  } else {
    false
  }
}

///|
/// Hit test result: `(idx, path, disabled)`; `idx` is 0 when nothing is hit.
fn Session::hit_info(
  self : Session,
  x : Double,
  y : Double,
) -> (Int32, String?, Bool) {
  let nodes = self.nodes.val
  if nodes.length() == 0 {
    return (0, None, false)
  }
  let idx = hit_test(nodes, x, y)
  if idx <= 0 {
    (0, None, false)
  } else {
  let n = nodes[idx]
    (idx, Some(n.path), disabled_in_chain(nodes, idx))
  }
}

///|
/// Whether node `idx` or any of its ancestors has `flags.disabled` (mirrors
/// `focus_target_from`'s ancestor walk; prevents clicking child spans/icons
/// inside a disabled button from firing the disabled button's handlers).
fn disabled_in_chain(nodes : Array[RNode], idx : Int) -> Bool {
  let mut cur = idx
  while cur >= 0 && cur < nodes.length() {
    if nodes[cur].flags.disabled {
      return true
    }
    cur = nodes[cur].parent
  }
  false
}

///|
fn Session::focus_target_from(self : Session, idx : Int32) -> String? {
  let nodes = self.nodes.val
  let mut i = idx
  while i > 0 {
    let n = nodes[i]
    if n.tag != "#text" && n.focusable {
      if n.flags.disabled {
        return None
      }
      return Some(n.path)
    }
    i = n.parent
  }
  None
}

///|
fn Session::id_of_path(self : Session, path_opt : String?) -> String? {
  match path_opt {
    Some(path) => {
      let nodes = self.nodes.val
      for i = 0; i < nodes.length(); i = i + 1 {
        if nodes[i].path == path {
          return Some(nodes[i].id)
        }
      }
      None
    }
    None => None
  }
}

///|
fn Session::focus_index(self : Session) -> Int32 {
  let nodes = self.nodes.val
  match self.focus_path.val {
    Some(p) =>
      for i = 0; i < nodes.length(); i = i + 1 {
        if nodes[i].path == p {
          return i
        }
      }
    None => ()
  }
  match self.focus_path.val {
    Some(_) =>
      // Stale focus path (node unmounted): fall back to root child so keydown
      // still bubbles to root handlers rather than dropping or hitting (0, 0).
      if nodes.length() > 1 {
        1
      } else {
        0
      }
    None =>
      if nodes.length() == 0 {
        0
      } else {
        hit_test(nodes, 0.0, 0.0)
      }
  }
}

///|
fn mouse_at(x : Double, y : Double) -> @common.Mouse {
  let pos : @common.Pos = { x, y, }
  @common.Mouse::new(screen=pos, offset=pos, client=pos)
}

///|
fn keyboard_from(
  text : String,
  keysym : String,
  mods : Int32,
) -> @common.Keyboard {
  @common.Keyboard::new(
    key=if text.length() > 0 { text } else { keysym },
    code=keysym,
    alt_key=(mods & 4) != 0,
    ctrl_key=(mods & 2) != 0,
    shift_key=(mods & 1) != 0,
    meta_key=(mods & 8) != 0,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

///|
/// Synthesises a pointer press at `(x, y)`: updates hover/active/focus flags
/// and dispatches `mousedown` bubbling from the hit node. Disabled nodes
/// ignore pointer presses.
pub fn Session::press(self : Session, x : Double, y : Double) -> Bool {
  let m = mouse_at(x, y)
  let (idx, path, disabled) = self.hit_info(x, y)
  let old_hover = self.hover_path.val
  let mut boundary = false
  if old_hover != path {
    self.hover_path.val = path
    boundary = self.hover_boundary(old_hover, path)
  }
  if idx == 0 || disabled {
    self.active_path.val = None
    self.pressed.val = None
    let old_focus = self.focus_path.val
    let focus_changed = old_focus is Some(_)
    if focus_changed {
      self.focus_path.val = None
    }
    let focus_boundary = if focus_changed {
      self.focus_boundary(old_focus, None)
    } else {
      false
    }
    if focus_changed {
      ignore(self.sync_island_focus())
    }
    let focus_events = self.drain_island_events()
    if self.island_has_popup() {
      self.popup_capture.val = true
      match self.island.val {
        Some(st) =>
          ignore(st.host.press(x.to_int(), y.to_int(), mods=@kit.MOD_BUTTON1))
        None => ()
      }
    }
    let native_events = self.drain_island_events()
    self.flush()
    return boundary || focus_boundary || focus_events || native_events
  }
  self.active_path.val = path
  self.pressed.val = Some((x, y))
  let focus_target = self.focus_target_from(idx)
  let old_focus = self.focus_path.val
  let focus_changed = old_focus != focus_target
  if focus_changed {
    self.focus_path.val = focus_target
  }
  let focus_boundary = if focus_changed {
    self.focus_boundary(old_focus, focus_target)
  } else {
    false
  }
  // Focus moves to/from a native input island: update the kit focus first
  // (this also commits editing and may emit blur `change` events).
  ignore(self.sync_island_focus())
  let focus_events = self.drain_island_events()
  // A blur/change handler may have re-rendered the tree; resolve the hit node
  // again before forwarding the press to a native control.
  let (idx2, _, disabled2) = self.hit_info(x, y)
  let mut popup_consumed = false
  if self.island_has_popup() {
    // An open select popup consumes pointer presses in host coordinates.
    popup_consumed = true
    self.popup_capture.val = true
    match self.island.val {
      Some(st) =>
        ignore(st.host.press(x.to_int(), y.to_int(), mods=@kit.MOD_BUTTON1))
      None => ()
    }
  } else if idx2 > 0 && !disabled2 {
    match self.island_key_at_index(idx2) {
      Some(key) => {
        let _ = self.sync_island_focus()
        match self.island.val {
          Some(st) => {
            let skip = match st.controls.get(key) {
              Some(c) if c.kind == IRadio && c.ctrl.checked() => {
                st.pressed_checked = true
                true
              }
              _ => {
                st.pressed_checked = false
                false
              }
            }
            if !skip {
              let pt = match self.island_host_point(idx2, x, y) {
                Some(p) => p
                None => (x.to_int(), y.to_int())
              }
              ignore(st.host.press(pt.0, pt.1, mods=@kit.MOD_BUTTON1))
            }
          }
          None => ()
        }
      }
      None => ()
    }
  }
  let native_events = self.drain_island_events()
  let a = if idx2 > 0 && !popup_consumed {
    self.dispatch_from(idx2, "mousedown", MouseData(m))
  } else {
    false
  }
  let pd = if idx2 > 0 && !popup_consumed {
    self.dispatch("pointerdown", MouseData(m), x, y)
  } else {
    false
  }
  self.flush()
  a || pd || boundary || focus_boundary || focus_events || native_events
}

///|
/// Path of the node currently holding explicit pointer capture (marked with
/// `pointer_capture` attr, e.g. knobs/faders), while the button is held.
fn Session::captured_path(self : Session) -> String? {
  if self.pressed.val is None {
    return None
  }
  match self.active_path.val {
    Some(ap) => {
      let idx = node_index_of_path(self.nodes.val, Some(ap))
      if idx > 0 {
        match self.nodes.val[idx].attrs.get("pointer_capture") {
          Some(v) => if v == "true" { Some(ap) } else { None }
          None => None
        }
      } else {
        None
      }
    }
    None => None
  }
}

///|
/// Synthesises a pointer release at `(x, y)`: clears the active flag,
/// dispatches `mouseup` and (when the press started on the same node)
/// `click`, bubbling from the hit node.
pub fn Session::release(self : Session, x : Double, y : Double) -> Bool {
  let m = mouse_at(x, y)
  let press_path = self.active_path.val
  let cap_path = self.captured_path()
  let was_pressed = self.pressed.val is Some(_)
  self.active_path.val = None
  self.pressed.val = None
  let (idx, path, disabled) = self.hit_info(x, y)
  let old_hover = self.hover_path.val
  let mut boundary = false
  if old_hover != path {
    self.hover_path.val = path
    boundary = self.hover_boundary(old_hover, path)
  }
  let popup_consumed = self.popup_capture.val
  self.popup_capture.val = false
  let mut commit_key : String? = None
  if popup_consumed {
    match self.island.val {
      Some(st) =>
        ignore(st.host.release(x.to_int(), y.to_int(), mods=@kit.MOD_BUTTON1))
      None => ()
    }
  } else if was_pressed && self.path_is_island(press_path) {
    match self.island.val {
      Some(st) => {
        if self.island_has_popup() {
          ignore(st.host.release(x.to_int(), y.to_int(), mods=@kit.MOD_BUTTON1))
        } else if st.pressed_checked {
          // Clicking an already-checked radio keeps it checked: no widget press needed.
          ()
        } else {
          let idx_press = node_index_of_path(self.nodes.val, press_path)
          let pt = if idx_press > 0 {
            match self.island_host_point(idx_press, x, y) {
              Some(p) => p
              None => (x.to_int(), y.to_int())
            }
          } else {
            (x.to_int(), y.to_int())
          }
          ignore(st.host.release(pt.0, pt.1, mods=@kit.MOD_BUTTON1))
          let idx_after = node_index_of_path(self.nodes.val, press_path)
          if idx_after > 0 {
            commit_key = self.island_key_at_index(idx_after)
          }
        }
        st.pressed_checked = false
      }
      None => ()
    }
  }
  let native_events = self.drain_island_events()
  match commit_key {
    Some(key) => ignore(self.commit_range_change(key))
    None => ()
  }
  let mut any = false
  if idx > 0 && !disabled && !popup_consumed {
    let b = self.dispatch("mouseup", MouseData(m), x, y)
    any = any || b
    let pu = self.dispatch("pointerup", MouseData(m), x, y)
    any = any || pu
    if was_pressed && path == press_path {
      match press_path {
        Some(pp) => {
          let c = self.dispatch_to_path(pp, "click", MouseData(m))
          any = any || c
          let now = now_ms()
          let is_dbl = match self.last_click.val {
            Some((t0, p0)) => p0 == pp && now - t0 >= 0 && now - t0 <= 500
            None => false
          }
          if is_dbl {
            self.last_click.val = None
            let dc = self.dispatch_to_path(pp, "dblclick", MouseData(m))
            any = any || dc
          } else {
            self.last_click.val = Some((now, pp))
          }
        }
        None => ()
      }
    }
  }
  if !popup_consumed {
    // Explicit pointer capture: a release outside the captured element still
    // reaches it (for controls that opted in via `pointer_capture`).
    match cap_path {
      Some(cp) =>
        if path != cap_path {
          let r1 = self.dispatch_to_path(cp, "mouseup", MouseData(m))
          let r2 = self.dispatch_to_path(cp, "pointerup", MouseData(m))
          any = r1 || r2 || any
        }
      None => ()
    }
  }
  self.flush()
  any || boundary || native_events
}

///|
/// Synthesises a pointer click at `(x, y)`: `press` then `release`. Returns
/// whether any handler ran.
pub fn Session::click(self : Session, x : Double, y : Double) -> Bool {
  let a = self.press(x, y)
  let b = self.release(x, y)
  a || b
}

///|
/// Clicks the center of the element with `id` (via [`Session::click`]). When
/// `tick_ms` is positive, advances the virtual clock by that amount afterwards.
/// Returns `true` when `id` had layout bounds and was clicked, and `false` only
/// when `id` has no layout bounds (independent of whether handlers marked the
/// click handled).
///
/// ```mbt nocheck
/// assert_true(session.click_id("btn-add", tick_ms=16))
/// ```
pub fn Session::click_id(self : Session, id : String, tick_ms? : Int32) -> Bool {
  match self.bounds(id) {
    Some((x, y, w, h)) => {
      let _ = self.click(x + w / 2.0, y + h / 2.0)
      let ms = tick_ms.unwrap_or(0)
      if ms > 0 {
        self.tick(ms)
      }
      true
    }
    None => false
  }
}

///|
/// Types `text` through [`Session::key`] as individual key events. When `into`
/// (an element `id`) is given, clicks that element and sets focus first. Spaces
/// use the `"space"` keysym. Each character goes through normal key dispatch
/// (DOM `keydown`, native island edit, `input` events, `flush`).
///
/// ```mbt nocheck
/// session.type_text("https://example.com/a.zip", into="url-input")
/// assert_eq(session.native_input_text("url-input"), Some("https://example.com/a.zip"))
/// ```
pub fn Session::type_text(self : Session, text : String, into? : String) -> Unit {
  match into {
    Some(id) => {
      let _ = self.click_id(id)
      let _ = self.focus_id(id)
    }
    None => ()
  }
  for c in text {
    let s = c.to_string()
    let ks = if c == ' ' { "space" } else { s }
    let _ = self.key(s, ks, 0)
  }
}

///|
fn hover_path_ne(cur : String?, target : String) -> Bool {
  match cur {
    Some(p) => p != target
    None => true
  }
}

///|
/// Dispatches a `contextmenu` event at `(x, y)` (right-click equivalent).
pub fn Session::context_menu(self : Session, x : Double, y : Double) -> Bool {
  let a = self.dispatch("contextmenu", MouseData(mouse_at(x, y)), x, y)
  self.flush()
  a
}

///|
/// Dispatches a pinch/magnify gesture (`"magnify"`, `DoubleData(amount)`)
/// bubbling from the element under `(x, y)`.
pub fn Session::magnify(
  self : Session,
  x : Double,
  y : Double,
  amount : Double,
) -> Bool {
  let a = self.dispatch("magnify", DoubleData(amount), x, y)
  self.flush()
  a
}

///|
/// Moves focus to the element with HTML `id` (`focus`/`blur` boundary events
/// fire as for a pointer click). Returns `false` when no element has `id`.
pub fn Session::focus_id(self : Session, id : String) -> Bool {
  let nodes = self.nodes.val
  let mut found = -1
  for i = 1; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id && nodes[i].tag != "#text" {
      found = i
      break
    }
  }
  if found < 0 || disabled_in_chain(nodes, found) {
    return false
  }
  let target = Some(nodes[found].path)
  let old = self.focus_path.val
  let changed = old != target
  self.focus_path.val = target
  if changed {
    ignore(self.focus_boundary(old, target))
  }
  ignore(self.sync_island_focus())
  ignore(self.drain_island_events())
  self.flush()
  true
}

///|
/// Synthesises a pointer move at `(x, y)`: updates the hover flag, dispatches
/// `mousemove` / `mouse_move`, and notifies `on_mouse_move` subscriptions.
pub fn Session::mouse_move(self : Session, x : Double, y : Double) -> Bool {
  let m = mouse_at(x, y)
  let (hit_idx, path, _) = self.hit_info(x, y)
  let old_hover = self.hover_path.val
  let hover_changed = old_hover != path
  let mut boundary = false
  if hover_changed {
    self.hover_path.val = path
    boundary = self.hover_boundary(old_hover, path)
  }
  // Native input islands track hover and text-selection dragging themselves.
  let mods = if self.pressed.val is Some(_) { @kit.MOD_BUTTON1 } else { 0 }
  match self.island.val {
    Some(st) =>
      if st.control_count() > 0 {
        if self.island_has_popup() {
          ignore(st.host.motion(x.to_int(), y.to_int(), mods~))
        } else {
          match self.island_host_point(hit_idx, x, y) {
            Some(pt) => ignore(st.host.motion(pt.0, pt.1, mods~))
            None => ignore(st.host.motion(0 - 10000, 0 - 10000, mods~))
          }
        }
      }
    None => ()
  }
  let native_events = self.drain_island_events()
  let a = self.dispatch("mousemove", MouseData(m), x, y)
  let pm = self.dispatch("pointermove", MouseData(m), x, y)
  let b = self.dispatch("mouse_move", MouseData(m), x, y)
  // Pointer capture while the primary button is held: moves outside the
  // pressed element are also delivered to the pressed element.
  let mut cap = false
  match self.captured_path() {
    Some(ap) =>
      if hover_path_ne(self.hover_path.val, ap) {
        let c1 = self.dispatch_to_path(ap, "mousemove", MouseData(m))
        let c2 = self.dispatch_to_path(ap, "pointermove", MouseData(m))
        cap = c1 || c2
      }
    None => ()
  }
  let sub_fired = emit_mouse_move(m)
  self.flush()
  a || pm || b || cap || sub_fired || boundary || native_events || hover_changed
}

///|
/// Synthesises a key event on the focused node (falling back to node index 1
/// when nothing has focus and a stale focus path is ignored): dispatches
/// `keydown` and, when text was typed,
/// `input`; then notifies `on_key_down` subscriptions.
pub fn Session::key(
  self : Session,
  text : String,
  keysym : String,
  mods : Int32,
) -> Bool {
  let k = keyboard_from(text, keysym, mods)
  let idx = if self.focus_path.val is None && self.nodes.val.length() > 1 {
    1
  } else {
    self.focus_index()
  }
  let a = if idx > 0 {
    self.dispatch_from(idx, "keydown", KeyData(k))
  } else {
    false
  }
  // Route the key to the native control when the focused element is an
  // `<input>` / `<textarea>` backed by the island; the widget edits its text
  // and emits `input` events through the native change callback.
  let mut native = false
  let mut native_events = false
  match self.desired_focus_key() {
    Some(key) => {
      let focus_sync = self.sync_island_focus()
      let allow = !self.island_focus_read_only() ||
        readonly_key_allowed(text, keysym, mods)
      match self.island.val {
        Some(st) =>
          if allow {
            native = st.host.key(text, keysym, mods~) || focus_sync
          } else {
            native = focus_sync
          }
        None => ()
      }
      native_events = self.drain_island_events()
      if allow && self.commit_range_change(key) {
        native = true
      }
    }
    None => {
      let idx2 = if self.focus_path.val is None && self.nodes.val.length() > 1 {
        1
      } else {
        self.focus_index()
      }
      if text.length() > 0 && idx2 > 0 {
        native = self.dispatch_from(idx2, "input", TextData(text))
      }
    }
  }
  let c = emit_key_down(k)
  self.flush()
  a || native || native_events || c
}

///|
/// Synthesises a key-up event on the focused node and notifies `on_key_up`
/// subscriptions.
pub fn Session::key_up(
  self : Session,
  text : String,
  keysym : String,
  mods : Int32,
) -> Bool {
  let k = keyboard_from(text, keysym, mods)
  let idx = if self.focus_path.val is None && self.nodes.val.length() > 1 {
    1
  } else {
    self.focus_index()
  }
  let a = if idx > 0 {
    self.dispatch_from(idx, "keyup", KeyData(k))
  } else {
    false
  }
  let mut native = false
  match self.desired_focus_key() {
    Some(_) =>
      match self.island.val {
        Some(st) => native = st.host.key_release(keysym, mods~)
        None => ()
      }
    None => ()
  }
  let b = emit_key_up(k)
  self.flush()
  a || b || native
}

///|
/// Resizes the headless viewport (recreates the raster), notifies `on_resize`
/// subscriptions and repaints.
pub fn Session::resize(self : Session, width : Int32, height : Int32) -> Unit {
  self.width.val = width
  self.height.val = height
  match self.raster.val {
    Some(r) => {
      self.raster.val = None
      let _ = r.free()
      self.raster.val = @kit.Raster::new(width, height)
    }
    None => ()
  }
  let _ = emit_resize(width.to_double(), height.to_double())
  self.flush()
}

///|
/// Changes the simulated window visibility (`hidden=true` notifies
/// `on_visibility_change` subscribers with `true`).
pub fn Session::set_hidden(self : Session, hidden : Bool) -> Unit {
  let fired = emit_visibility_change(hidden)
  if fired {
    self.flush()
  }
}

///|
/// Builds per-parent child index lists from the flat render node array.
fn nodes_children(nodes : Array[RNode]) -> Array[Array[Int32]] {
  let children : Array[Array[Int32]] = []
  for i = 0; i < nodes.length(); i = i + 1 {
    children.push([])
  }
  for i = 1; i < nodes.length(); i = i + 1 {
    let p = nodes[i].parent
    if p >= 0 && p < children.length() {
      children[p].push(i)
    }
  }
  children
}

///|
/// Scrolls the nearest scrollable ancestor under `(x, y)` by `(dx, dy)`,
/// clamped to the container's content extent. Returns whether any offset
/// changed.
fn Session::apply_scroll_at(
  self : Session,
  x : Double,
  y : Double,
  dx : Double,
  dy : Double,
) -> Bool {
  if dx == 0.0 && dy == 0.0 {
    return false
  }
  let nodes = self.nodes.val
  if nodes.length() == 0 {
    return false
  }
  let children = nodes_children(nodes)
  let mut idx = hit_test(nodes, x, y)
  let mut changed = false
  while idx > 0 && !changed {
    let n = nodes[idx]
    let cs = n.style
    let (ext_w, ext_h) = scroll_content_extent(nodes, children, idx)
    let can_x = cs.overflow_x == @style.Scroll ||
      (cs.overflow_x == @style.Auto && ext_w > n.w + 0.5)
    let can_y = cs.overflow_y == @style.Scroll ||
      (cs.overflow_y == @style.Auto && ext_h > n.h + 0.5)
    let cur = match self.scroll.val.get(n.path) {
      Some(v) => v
      None => (0.0, 0.0)
    }
    let mut nx = cur.0
    let mut ny = cur.1
    if can_x && dx != 0.0 {
      let max_s = fx_max2(0.0, ext_w - n.w)
      nx = fx_clamp(cur.0 + dx, 0.0, max_s)
    }
    if can_y && dy != 0.0 {
      let max_s = fx_max2(0.0, ext_h - n.h)
      ny = fx_clamp(cur.1 + dy, 0.0, max_s)
    }
    if nx != cur.0 || ny != cur.1 {
      self.scroll.val[n.path] = (nx, ny)
      changed = true
    }
    idx = n.parent
  }
  changed
}

///|
/// Synthesises a wheel/scroll event at `(x, y)`: scrolls the nearest scrollable
/// container under the pointer, dispatches `scroll` and notifies `on_scroll`
/// subscriptions.
pub fn Session::wheel(
  self : Session,
  x : Double,
  y : Double,
  dx : Double,
  dy : Double,
) -> Bool {
  let s = @common.Scroll::new(offset={ x: dx, y: dy, }, width=0.0, height=0.0)
  // Over a native input island the wheel scrolls the widget's own text
  // (multi-line fields) instead of a parent scroll container.
  let mut native = false
  let (idx, _, disabled) = self.hit_info(x, y)
  let on_island = idx > 0 &&
    !disabled &&
    self.island_key_at_index(idx) is Some(_)
  let scrolled = if on_island {
    match self.island.val {
      Some(st) => {
        let delta = if dy > 0.0 { -1 } else if dy < 0.0 { 1 } else { 0 }
        let pt = match self.island_host_point(idx, x, y) {
          Some(p) => p
          None => (x.to_int(), y.to_int())
        }
        native = st.host.wheel(pt.0, pt.1, delta, mods=0)
        false
      }
      None => self.apply_scroll_at(x, y, dx, dy)
    }
  } else {
    self.apply_scroll_at(x, y, dx, dy)
  }
  let a = self.dispatch("scroll", ScrollData(s), x, y)
  let w = self.dispatch("wheel", ScrollData(s), x, y)
  let b = emit_scroll(s)
  self.flush()
  a || w || b || scrolled || native
}

///|
/// Programmatically scrolls the element with id `id` to `(sx, sy)` (clamped
/// to its content extent) and repaints.
pub fn Session::scroll_to(
  self : Session,
  id : String,
  sx : Double,
  sy : Double,
) -> Bool {
  let nodes = self.nodes.val
  let mut found = -1
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id {
      found = i
      break
    }
  }
  if found <= 0 {
    return false
  }
  let n = nodes[found]
  if n.tag == "#text" {
    return false
  }
  let children = nodes_children(nodes)
  let (ext_w, ext_h) = scroll_content_extent(nodes, children, found)
  let x = fx_clamp(sx, 0.0, fx_max2(0.0, ext_w - n.w))
  let y = fx_clamp(sy, 0.0, fx_max2(0.0, ext_h - n.h))
  self.scroll.val[n.path] = (x, y)
  self.flush()
  true
}

///|
/// Current scroll offset `(x, y)` of the element with id `id`.
pub fn Session::scroll_of(self : Session, id : String) -> (Double, Double)? {
  let nodes = self.nodes.val
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id {
      return match self.scroll.val.get(nodes[i].path) {
        Some(v) => Some(v)
        None => Some((0.0, 0.0))
      }
    }
  }
  None
}

///|
/// Sets the scroll offset of the element with id `id` directly (delegates to
/// `scroll_to`, which clamps immediately to scrollable extent) and repaints.
pub fn Session::scroll_offset(
  self : Session,
  id : String,
  sx : Double,
  sy : Double,
) -> Bool {
  self.scroll_to(id, sx, sy)
}

///|
/// Current scroll bounds `(scroll_x, scroll_y, max_x, max_y)` of an element.
pub fn Session::scroll_bounds(
  self : Session,
  id : String,
) -> (Double, Double, Double, Double)? {
  let nodes = self.nodes.val
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id {
      let n = nodes[i]
      let children = nodes_children(nodes)
      let (ext_w, ext_h) = scroll_content_extent(nodes, children, i)
      let cur = match self.scroll.val.get(n.path) {
        Some(v) => v
        None => (0.0, 0.0)
      }
      return Some(
        (cur.0, cur.1, fx_max2(0.0, ext_w - n.w), fx_max2(0.0, ext_h - n.h)),
      )
    }
  }
  None
}

///|
/// Advances the virtual clock by `ms` milliseconds (timers / `Cmd::delay` /
/// `every` / animation-frame subscriptions), drains messages and repaints.
pub fn Session::tick(self : Session, ms : Int32) -> Unit {
  let _ = tick(ms)
  self.flush()
}

// ---- window mode -----------------------------------------------------------

///|
fn handle_custom_event(session : Session, e : @kit.CustomEvent) -> Unit {
  let x = e.x
  let y = e.y
  match e.kind {
    @kit.CustomEventKind::Press => {
      if e.button == 3 {
        // Right button opens context menu, never starts a left press/click.
        let _ = session.context_menu(x, y)
      } else if e.button != 2 {
        let _ = session.press(x, y)
      }
    }
    @kit.CustomEventKind::Release => {
      if e.button != 3 && e.button != 2 {
        // Ignore releases with no matching left press (e.g. popup capture).
        if session.pressed.val is Some(_) {
          let _ = session.release(x, y)
        }
      }
    }
    @kit.CustomEventKind::Motion => {
      let _ = session.mouse_move(x, y)
    }
    @kit.CustomEventKind::Leave => {
      // Pointer left the window: clear hover path and :hover / mouseleave.
      let old_hover = session.hover_path.val
      session.hover_path.val = None
      if old_hover is Some(_) {
        let _ = session.hover_boundary(old_hover, None)
      }
      session.flush()
    }
    @kit.CustomEventKind::Magnify => {
      let _ = session.magnify(x, y, e.magnify)
    }
    @kit.CustomEventKind::Key => {
      let _ = session.key(e.text, e.keysym, e.mods)
    }
    @kit.CustomEventKind::KeyUp => {
      let _ = session.key_up("", e.keysym, e.mods)
    }
    @kit.CustomEventKind::Wheel => {
      let _ = session.wheel(x, y, e.wheel_x, e.wheel_y)
    }
    _ => ()
  }
}

///|
extern "c" fn window_clock_ms_ffi() -> Int32 = "mb_ui_monotonic_ms"

///|
/// Milliseconds until the window loop should next run `tick` for CSS animations,
/// `on_animation_frame`, `Cmd::delay` timers or `@sub.every` subscriptions.
/// `None` means nothing is scheduled and the window can sleep without timers.
fn min_ms(a : Int32?, b : Int32?) -> Int32? {
  match (a, b) {
    (Some(x), Some(y)) => Some(if x < y { x } else { y })
    (Some(x), None) | (None, Some(x)) => Some(x)
    (None, None) => None
  }
}

///|
fn window_wake_delay(
  active_anim : Bool,
  delay_ms : Int32?,
  every_ms : Int32?,
) -> Int32? {
  let timers = min_ms(delay_ms, every_ms)
  let best = if active_anim { min_ms(timers, Some(16)) } else { timers }
  match best {
    Some(b) => Some(if b < 1 { 1 } else { b })
    None => None
  }
}

///|
/// Advances the runtime virtual clock by real elapsed monotonic time (capped at
/// 1s per wake so resuming from a long stall does not burst catch-up ticks).
fn pump_window_clock(last_wall : Ref[Int32]) -> Unit {
  let now_w = window_clock_ms_ffi()
  let dt = now_w - last_wall.val
  last_wall.val = now_w
  if dt > 0 {
    let step = if dt > 1000 { 1000 } else { dt }
    let _ = tick(step)
  } else {
    let _ = drain()
  }
}

///|
/// Runs the app in a BUI window: the root is a `"custom"` node that fills the
/// window and paints the virtual tree with the kit raster. Blocks in the
/// native event loop until the window closes. Timer subscriptions (`every`)
/// and `Cmd::delay` are serviced by native timers scheduled on demand, so the
/// window sleeps at zero wakeups when no timer, animation, or
/// `on_animation_frame` subscription is active. `gpu`, `resizable` and
/// `scale` are accepted for source compatibility and currently ignored.
pub fn App::run(
  self : App,
  title? : String,
  width? : Int32,
  height? : Int32,
  gpu? : Bool,
  resizable? : Bool,
  theme? : @style.Theme,
  scale? : Double,
) -> Unit {
  match self.mount_window(
    title?=title, width?=width, height?=height, gpu?=gpu, resizable?=resizable,
    theme?=theme, scale?=scale,
  ) {
    Some(host) => {
      @kit.run_event_loop()
      host.free()
    }
    None => ()
  }
}

///|
/// Starts the native window for this app. Kept under the `mount` name so
/// ported entry points keep working: the desktop runtime has no DOM, so
/// `element_id` is accepted for source compatibility and ignored.
pub fn App::mount(self : App, element_id : String) -> Unit {
  let _ = element_id
  self.run()
}

///|
/// Starts the native window for this app (handling step; there is no
/// server-rendered DOM to hydrate on the desktop runtime).
pub fn App::hydrate(self : App) -> Unit {
  self.run()
}
