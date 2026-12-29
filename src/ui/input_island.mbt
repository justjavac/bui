// HTML form controls (`<input>`, `<textarea>`, `<select>`) mapped onto native
// kit widgets hosted in an `@ext.IslandHost`: the native controls provide
// real editing/selection/clipboard/undo/IME, while their pixels are captured
// per control and painted inside the normal @ui element paint traversal so
// transforms, filters, clip paths, clipping and opacity apply to them too.
//
// Events flow back into the Elmish loop as `input` / `change` with the
// control's value as `TextData`.

///|
#derive(Eq)
priv enum InputKind {
  IText
  IPassword
  ISearch
  INumber
  ITextarea
  ICheckbox
  IRadio
  IRange
  ISelect
}

///|
priv struct IslandControl {
  ctrl : @ext.NativeControl
  kind : InputKind
  mut x : Double
  mut y : Double
  mut w : Double
  mut h : Double
  mut placeholder : String
  mut visible : Bool
  mut enabled : Bool
  mut read_only : Bool
  mut r : Double
  mut g : Double
  mut b : Double
  mut a : Double
  mut last_change : String
  mut group : String
  mut options : Array[(String, String)]
  mut params : String
}

///|
priv struct InputIsland {
  mut host : @ext.IslandHost
  mut width : Int32
  mut height : Int32
  controls : Map[String, IslandControl]
  by_addr : Map[UInt64, String]
  pending : Ref[Array[(String, String)]]
  mut pressed_checked : Bool
  mut esc_blur_key : String?
  overlays : Map[String, NativeOverlayImage]
  mut popups : Array[NativePopupOverlay]
  render_dirty : Ref[Bool]
  mut sig_hash : Int64
  mut last_render_ms : Int32
  mut hover_key : String
  mut overlay_gen : Int
}

// ---- Per-control native pixel overlays ------------------------------------

///|
/// Cropped premultiplied pixels of one native control, drawn inside the
/// element's paint pass. `(dx, dy)` is the element origin relative to the
/// crop's top-left corner.
priv struct NativeOverlayImage {
  w : Int32
  h : Int32
  dx : Double
  dy : Double
  pixels : Bytes
}

///|
/// A screen-space popup (open `<select>` list) drawn above the whole page.
priv struct NativePopupOverlay {
  x : Int32
  y : Int32
  w : Int32
  h : Int32
  pixels : Bytes
}

///|
/// Paint-scoped stack of the active session's native island state, so painting
/// reads the session's own overlays/popups even when a custom canvas painter
/// callback flushes or frees another session reentrantly.
let g_island_paint_stack : Array[InputIsland?] = []

///|
fn push_island_paint_context(st : InputIsland?) -> Unit {
  g_island_paint_stack.push(st)
}

///|
fn pop_island_paint_context() -> Unit {
  if g_island_paint_stack.length() > 0 {
    let _ = g_island_paint_stack.pop()
  }
}

///|
fn current_paint_island() -> InputIsland? {
  if g_island_paint_stack.length() == 0 {
    None
  } else {
    g_island_paint_stack[g_island_paint_stack.length() - 1]
  }
}

///|
/// Paints the captured native control image of node `n` at its painted
/// position `(nx, ny)` (called by `paint_element` before the border).
fn paint_native_control(
  raster : @kit.Raster,
  n : RNode,
  nx : Double,
  ny : Double,
) -> Unit {
  if n.tag != "input" && n.tag != "textarea" && n.tag != "select" {
    return
  }
  match current_paint_island() {
    Some(st) =>
      match st.overlays.get(n.id) {
        Some(img) => {
          let op = n.style.opacity
          if op <= 0.0 || img.w <= 0 || img.h <= 0 {
            return
          }
          raster.image(
            nx - img.dx,
            ny - img.dy,
            img.w.to_double(),
            img.h.to_double(),
            img.pixels,
            img.w,
            img.h,
            alpha?=if op < 1.0 { Some(op) } else { None },
          )
        }
        None => ()
      }
    None => ()
  }
}

///|
fn paint_native_popups(raster : @kit.Raster) -> Unit {
  let popups = match current_paint_island() {
    Some(st) => st.popups
    None => return
  }
  for i = 0; i < popups.length(); i = i + 1 {
    let p = popups[i]
    if p.w > 0 && p.h > 0 {
      raster.image(
        p.x.to_double(),
        p.y.to_double(),
        p.w.to_double(),
        p.h.to_double(),
        p.pixels,
        p.w,
        p.h,
      )
    }
  }
}

// ---- Host and event plumbing ----------------------------------------------

///|
fn new_island_host(w : Int32, h : Int32) -> @ext.IslandHost {
  // Transparent background: the @ui pass already painted the element's CSS
  // box underneath; the island only draws the native widget on top of it.
  @ext.IslandHost::new(width=w, height=h, draw=fn(_p : @ext.Painter) { () })
}

///|
fn attach_island_events(
  host : @ext.IslandHost,
  by_addr : Map[UInt64, String],
  pending : Ref[Array[(String, String)]],
  render_dirty : Ref[Bool],
) -> Unit {
  host.set_event_callback(fn(e : @kit.Event) {
    render_dirty.val = true
    let raw = match e.kind {
      @kit.EventKind::Change => Some("change")
      @kit.EventKind::Submit => Some("submit")
      _ => None
    }
    match raw {
      Some(name) => {
        let addr = @bui.node_addr(e.node.raw())
        match by_addr.get(addr) {
          Some(key) => pending.val.push((name, key))
          None => ()
        }
      }
      None => ()
    }
  })
}

///|
fn make_island_state(w : Int32, h : Int32) -> InputIsland {
  let by_addr : Map[UInt64, String] = Map([])
  let pending : Ref[Array[(String, String)]] = Ref([])
  let host = new_island_host(w, h)
  let render_dirty : Ref[Bool] = Ref(true)
  attach_island_events(host, by_addr, pending, render_dirty)
  {
    host,
    width: w,
    height: h,
    controls: Map([]),
    by_addr,
    pending,
    pressed_checked: false,
    esc_blur_key: None,
    overlays: Map([]),
    popups: [],
    render_dirty,
    sig_hash: 0L,
    last_render_ms: 0,
    hover_key: "",
    overlay_gen: 0,
  }
}

///|
fn make_native_control(kind : InputKind) -> @ext.NativeControl {
  match kind {
    IText | IPassword => @ext.NativeControl::input()
    ISearch => @ext.NativeControl::search()
    INumber => @ext.NativeControl::number()
    ITextarea => @ext.NativeControl::textarea()
    ICheckbox => @ext.NativeControl::new(@ext.ControlKind::Checkbox)
    IRadio => @ext.NativeControl::new(@ext.ControlKind::Radio)
    IRange => @ext.NativeControl::new(@ext.ControlKind::Slider)
    ISelect => @ext.NativeControl::new(@ext.ControlKind::Dropdown)
  }
}

///|
fn is_text_like(kind : InputKind) -> Bool {
  match kind {
    IText | IPassword | ISearch | INumber | ITextarea => true
    _ => false
  }
}

///|
/// Programmatic value write that does NOT emit kit `BK_EV_CHANGE` and does
/// not push an undo record (`set_value` in kit is the notifying setter).
fn set_value_silent(ctrl : @ext.NativeControl, v : Double) -> Unit {
  let _ = ctrl.node().set_num("value", v)
}

///|
/// Programmatic dropdown selection index write (silent).
fn set_index_silent(ctrl : @ext.NativeControl, idx : Int32) -> Unit {
  set_value_silent(ctrl, idx.to_double())
}

///|
/// Text representing the control's current user value (`number` formats its
/// numeric value, text-like controls return their text).
fn ctrl_value_text(c : IslandControl) -> String {
  if c.kind == INumber {
    fmt_num(c.ctrl.value())
  } else {
    c.ctrl.text()
  }
}

///|
fn configure_native_control(
  ctrl : @ext.NativeControl,
  kind : InputKind,
) -> Unit {
  let node = ctrl.node()
  // `html`: Chrome form-control look and interaction; `bare`: no frame or
  // focus ring so the @ui element's CSS box shows through.
  let _ = node.set_num("html", 1.0)
  match kind {
    IText | IPassword | ISearch | ITextarea => {
      let _ = node.set_num("bare", 1.0)
      let _ = node.set_num("live", 1.0)
      // Let Enter emit Submit (`change`) from single-line fields.
      let _ = node.set_num("events", 1.0)
    }
    INumber => {
      let _ = node.set_num("live", 1.0)
      let _ = node.set_num("events", 1.0)
    }
    _ => ()
  }
  match kind {
    IPassword => {
      let _ = node.set_str("mask", "*")
    }
    _ => ()
  }
}

///|
/// Converts a kit RGBA colour to the `0xAARRGGBB` integer expected by the
/// HTML-look `text_color` property. Arithmetic stays in `Double` so the
/// 32-bit result never overflows a signed MoonBit `Int`.
fn rgba_to_argb(c : @kit.Rgba) -> Double {
  let a = (c.a.clamp(min=0.0, max=1.0) * 255.0 + 0.5)
    .to_int()
    .clamp(min=0, max=255)
  let r = (c.r.clamp(min=0.0, max=1.0) * 255.0 + 0.5)
    .to_int()
    .clamp(min=0, max=255)
  let g = (c.g.clamp(min=0.0, max=1.0) * 255.0 + 0.5)
    .to_int()
    .clamp(min=0, max=255)
  let bl = (c.b.clamp(min=0.0, max=1.0) * 255.0 + 0.5)
    .to_int()
    .clamp(min=0, max=255)
  a.to_double() * 16777216.0 +
  r.to_double() * 65536.0 +
  g.to_double() * 256.0 +
  bl.to_double()
}

// ---- Attribute helpers -----------------------------------------------------

///|
fn attr_bool_true(attrs : Attrs, key : String) -> Bool {
  match attrs.get(key) {
    Some(v) => v != "false" && v != "0" && v != "off"
    None => false
  }
}

///|
fn attr_bool_opt(attrs : Attrs, key : String) -> Bool? {
  match attrs.get(key) {
    Some(v) => Some(v != "false" && v != "0" && v != "off")
    None => None
  }
}

///|
fn parse_num_text(text : String) -> Double? {
  let s = text.trim().to_owned()
  if s.length() == 0 {
    return None
  }
  let mut pos = 0
  let mut sign = 1.0
  let mut value = 0.0
  let mut seen = false
  let mut dot = false
  let mut frac = 0.0
  let mut scale = 1.0
  for c in s {
    let code = c.to_int()
    if code == 45 && pos == 0 {
      sign = 0.0 - 1.0
    } else if code == 43 && pos == 0 {
      ()
    } else if code == 46 && !dot {
      dot = true
    } else if code >= 48 && code <= 57 {
      let d = (code - 48).to_double()
      if dot {
        scale = scale * 10.0
        frac = frac + d / scale
      } else {
        value = value * 10.0 + d
      }
      seen = true
    } else {
      return None
    }
    pos = pos + 1
  }
  if !seen {
    return None
  }
  Some(sign * (value + frac))
}

///|
fn attr_double(attrs : Attrs, key : String, default : Double) -> Double {
  match attrs.get(key) {
    Some(s) =>
      match parse_num_text(s) {
        Some(v) => v
        None => default
      }
    None => default
  }
}

///|
fn fmt_num(v : Double) -> String {
  let rounded = if v >= 0.0 {
    @math.floor(v + 0.5)
  } else {
    0.0 - @math.floor(0.0 - v + 0.5)
  }
  if (v - rounded).abs() < 0.000000001 {
    rounded.to_int().to_string()
  } else {
    v.to_string()
  }
}

///|
fn options_equal(
  a : Array[(String, String)],
  b : Array[(String, String)],
) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    if a[i].0 != b[i].0 || a[i].1 != b[i].1 {
      return false
    }
  }
  true
}

// ---- Node queries ---------------------------------------------------------

///|
fn input_kind_of_node(n : RNode) -> InputKind? {
  if n.tag == "textarea" {
    return Some(ITextarea)
  }
  if n.tag == "select" {
    return Some(ISelect)
  }
  if n.tag != "input" {
    return None
  }
  match n.attrs.get("type") {
    Some("hidden")
    | Some("button")
    | Some("submit")
    | Some("reset")
    | Some("image")
    | Some("date")
    | Some("time")
    | Some("month")
    | Some("week")
    | Some("datetime-local")
    | Some("color")
    | Some("file") => None
    Some("search") => Some(ISearch)
    Some("number") => Some(INumber)
    Some("password") => Some(IPassword)
    Some("checkbox") => Some(ICheckbox)
    Some("radio") => Some(IRadio)
    Some("range") => Some(IRange)
    _ => Some(IText)
  }
}

///|
/// Concatenates the text of all descendant `#text` nodes (used for the initial
/// value of a `<textarea>` and `<option>` labels).
fn island_text_content(nodes : Array[RNode], idx : Int32) -> String {
  let sb = StringBuilder()
  for j = idx + 1; j < nodes.length(); j = j + 1 {
    if !is_descendant_of(nodes, j, idx) {
      break
    }
    if nodes[j].tag == "#text" {
      match nodes[j].text {
        Some(t) => sb.write_string(t)
        None => ()
      }
    }
  }
  sb.to_string().trim().to_owned()
}

///|
fn is_descendant_of(nodes : Array[RNode], j : Int32, idx : Int32) -> Bool {
  let mut cur = nodes[j].parent
  while cur >= 0 {
    if cur == idx {
      return true
    }
    cur = nodes[cur].parent
  }
  false
}

///|
fn collect_select_options(
  nodes : Array[RNode],
  idx : Int32,
) -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  for j = idx + 1; j < nodes.length(); j = j + 1 {
    if !is_descendant_of(nodes, j, idx) {
      break
    }
    if nodes[j].tag == "option" {
      let label = match nodes[j].attrs.get("label") {
        Some(l) if l.length() > 0 => l
        _ => island_text_content(nodes, j)
      }
      let value = match nodes[j].attrs.get("value") {
        Some(v) => v
        None => label
      }
      out.push((label, value))
    }
  }
  out
}

///|
fn select_index_of_value(
  options : Array[(String, String)],
  value : String,
) -> Int32 {
  for i = 0; i < options.length(); i = i + 1 {
    if options[i].1 == value {
      return i
    }
  }
  -1
}

///|
fn initial_select_index(
  nodes : Array[RNode],
  idx : Int32,
  options : Array[(String, String)],
) -> (Int32, Bool) {
  let mut controlled = false
  match nodes[idx].attrs.get("value") {
    Some(v) => {
      let found = select_index_of_value(options, v)
      if found >= 0 {
        return (found, true)
      }
    }
    None => ()
  }
  let mut selected_idx = -1
  let mut opt_i = 0
  for j = idx + 1; j < nodes.length(); j = j + 1 {
    if !is_descendant_of(nodes, j, idx) {
      break
    }
    if nodes[j].tag == "option" {
      if attr_bool_true(nodes[j].attrs, "selected") {
        controlled = true
        if selected_idx < 0 {
          selected_idx = opt_i
        }
      }
      opt_i = opt_i + 1
    }
  }
  if selected_idx < 0 {
    selected_idx = 0
  }
  (selected_idx, controlled)
}

///|
fn node_visible_in_tree(nodes : Array[RNode], idx : Int32) -> Bool {
  let mut cur = idx
  while cur >= 0 {
    let n = nodes[cur]
    if !n.style.visible || n.style.opacity <= 0.0 {
      return false
    }
    cur = n.parent
  }
  true
}

///|
/// Layout origin of a node adjusted by the scroll offsets of its ancestors.
fn island_painted_origin(nodes : Array[RNode], idx : Int32) -> (Double, Double) {
  let n = nodes[idx]
  let mut x = n.x
  let mut y = n.y
  let mut cur = n.parent
  while cur >= 0 {
    let p = nodes[cur]
    x -= p.scroll_x
    y -= p.scroll_y
    cur = p.parent
  }
  (x, y)
}

///|
/// Whether the rectangle `(x, y, w, h)` still intersects the clip boxes of all
/// overflowing ancestors.
fn island_clip_ok(
  nodes : Array[RNode],
  idx : Int32,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Bool {
  let mut cur = nodes[idx].parent
  while cur >= 0 {
    let p = nodes[cur]
    if overflow_clips(p.style) {
      let (px, py) = island_painted_origin(nodes, cur)
      if x + w <= px || x >= px + p.w || y + h <= py || y >= py + p.h {
        return false
      }
    }
    cur = p.parent
  }
  true
}

///|
fn remove_island_control(st : InputIsland, key : String) -> Unit {
  match st.controls.get(key) {
    Some(c) => {
      if st.host.focused() == Some(key) {
        let _ = st.host.focus(None)
      }
      let addr = @bui.node_addr(c.ctrl.node().raw())
      let _ = st.by_addr.remove(addr)
      let _ = st.host.remove_control(key)
      let _ = c.ctrl.free()
      let _ = st.controls.remove(key)
    }
    None => ()
  }
}

///|
fn InputIsland::control_count(self : InputIsland) -> Int32 {
  self.controls.length()
}

///|
fn InputIsland::has_key(self : InputIsland, key : String) -> Bool {
  self.controls.contains(key)
}

///|
fn uncheck_radio_group(
  st : InputIsland,
  group : String,
  keep_key : String,
) -> Unit {
  for key, c in st.controls {
    if key != keep_key && c.kind == IRadio && c.group == group {
      if c.ctrl.checked() {
        set_value_silent(c.ctrl, 0.0)
      }
    }
  }
}

///|
fn selected_option_value(c : IslandControl) -> String {
  let idx = c.ctrl.selected()
  if idx >= 0 && idx < c.options.length() {
    c.options[idx].1
  } else {
    ""
  }
}

// ---- Native control synchronisation ---------------------------------------

///|
priv struct IslandSnapshot {
  text : String
  checked : Bool
  value : Double
  selected : Int32
}

///|
/// Creates, positions, styles and removes native controls so they mirror the
/// form elements in `self.nodes` for the current viewport.
fn Session::sync_input_island(self : Session, w : Int32, h : Int32) -> Unit {
  if w <= 0 || h <= 0 {
    // Zero-area viewport (minimized window or `resize(0, 0)`): never allocate
    // a 0x0 host raster. Hide existing native controls in place and keep the
    // island state so uncontrolled text survives restoring the window size.
    match self.island.val {
      Some(st) => {
        for _key, c in st.controls {
          if c.visible {
            let _ = c.ctrl.set_visible(false)
            c.visible = false
          }
        }
        st.overlays.clear()
        st.popups = []
        st.overlay_gen = st.overlay_gen + 1
        st.render_dirty.val = true
      }
      None => ()
    }
    return
  }
  let nodes = self.nodes.val
  let mut has_any = false
  for i = 1; i < nodes.length(); i = i + 1 {
    if input_kind_of_node(nodes[i]) is Some(_) {
      has_any = true
      break
    }
  }
  if !has_any && self.island.val is None {
    return
  }
  if self.island.val is None {
    self.island.val = Some(make_island_state(w, h))
  }
  let st = self.island.val.unwrap()
  // Keep widget state across a host rebuild (window resize).
  let restore : Map[String, IslandSnapshot] = Map([])
  if st.width != w || st.height != h {
    for key, c in st.controls {
      restore[key] = {
        text: ctrl_value_text(c),
        checked: c.ctrl.checked(),
        value: c.ctrl.value(),
        selected: c.ctrl.selected(),
      }
    }
    st.host.free()
    st.by_addr.clear()
    st.controls.clear()
    // Preserve user events queued before the resize rebuild; programmatic
    // sync notifications appended below are still trimmed past pending_before.
    let host = new_island_host(w, h)
    attach_island_events(host, st.by_addr, st.pending, st.render_dirty)
    st.host = host
    st.width = w
    st.height = h
    st.render_dirty.val = true
  }
  // Drop any native change notifications caused by programmatic sync below:
  // model-driven value writes must not echo back as user `input`/`change`.
  let pending_before = st.pending.val.length()
  let seen : Map[String, Bool] = Map([])
  for i = 1; i < nodes.length(); i = i + 1 {
    let kind = match input_kind_of_node(nodes[i]) {
      Some(k) => k
      None => continue
    }
    let n = nodes[i]
    let key = n.id
    if seen.contains(key) {
      continue
    }
    seen[key] = true
    match st.controls.get(key) {
      Some(c) => if c.kind != kind { remove_island_control(st, key) }
      None => ()
    }
    let visible = node_visible_in_tree(nodes, i) && n.w > 0.0 && n.h > 0.0
    let (px, py) = island_painted_origin(nodes, i)
    let shown = visible && island_clip_ok(nodes, i, px, py, n.w, n.h)
    let disabled = n.flags.disabled
    let read_only = attr_bool_true(n.attrs, "read_only") ||
      attr_bool_true(n.attrs, "readonly")
    let placeholder = match n.attrs.get("placeholder") {
      Some(v) => v
      None => ""
    }
    let group = match n.attrs.get("name") {
      Some(g) => g
      None => ""
    }
    let col = to_rgba(n.style.color)
    let col_a = if n.style.opacity > 0.0 { 1.0 } else { 0.0 }
    let col : @kit.Rgba = { ..col, a: col_a, }
    let value_attr = n.attrs.get("value")
    let checked_attr = attr_bool_opt(n.attrs, "checked")
    let options : Array[(String, String)] = if kind == ISelect {
      collect_select_options(nodes, i)
    } else {
      []
    }
    let sel_tuple : (Int32, Bool) = if kind == ISelect {
      initial_select_index(nodes, i, options)
    } else {
      (0, false)
    }
    let sel_index = sel_tuple.0
    let sel_controlled = sel_tuple.1
    let range_min = attr_double(n.attrs, "min", 0.0)
    let range_max = attr_double(n.attrs, "max", 100.0)
    let range_step = attr_double(n.attrs, "step", 1.0)
    let range_desired = match value_attr {
      Some(v) =>
        match parse_num_text(v) {
          Some(f) => f
          None => range_min + (range_max - range_min) / 2.0
        }
      None => range_min + (range_max - range_min) / 2.0
    }
    let range_params = fmt_num(range_min) +
      "," +
      fmt_num(range_max) +
      "," +
      fmt_num(range_step)
    let markup_text = if kind == ITextarea {
      island_text_content(nodes, i)
    } else {
      ""
    }
    match st.controls.get(key) {
      None => {
        let ctrl = make_native_control(kind)
        configure_native_control(ctrl, kind)
        let snap = restore.get(key)
        match kind {
          IText | IPassword | ISearch | ITextarea => {
            if placeholder.length() > 0 {
              let _ = ctrl.set_placeholder(placeholder)
            }
            let init_text = match value_attr {
              Some(v) => v
              None =>
                match snap {
                  Some(s) => s.text
                  None => markup_text
                }
            }
            if init_text.length() > 0 || snap is Some(_) {
              let _ = ctrl.set_text(init_text)
            }
            let _ = ctrl.node().set_num("text_color", rgba_to_argb(col))
          }
          INumber => {
            if n.attrs.get("min") is Some(_) {
              let _ = ctrl.node().set_num("min", range_min)
            }
            if n.attrs.get("max") is Some(_) {
              let _ = ctrl.node().set_num("max", range_max)
            }
            if n.attrs.get("step") is Some(_) {
              let _ = ctrl.node().set_num("step", range_step)
            }
            let init_num = match value_attr {
              Some(v) => parse_num_text(v).unwrap_or(0.0)
              None =>
                match snap {
                  Some(s) => s.value
                  None => 0.0
                }
            }
            set_value_silent(ctrl, init_num)
            let _ = ctrl.node().set_num("text_color", rgba_to_argb(col))
          }
          ICheckbox | IRadio => {
            let init_checked = match checked_attr {
              Some(b) => b
              None =>
                match snap {
                  Some(s) => s.checked
                  None => false
                }
            }
            let cb_val = if init_checked { 1.0 } else { 0.0 }
            set_value_silent(ctrl, cb_val)
          }
          IRange => {
            let _ = ctrl.node().set_num("min", range_min)
            let _ = ctrl.node().set_num("max", range_max)
            let _ = ctrl.node().set_num("step", range_step)
            let init_v = match value_attr {
              Some(_) => range_desired
              None =>
                match snap {
                  Some(s) => s.value
                  None => range_desired
                }
            }
            set_value_silent(ctrl, init_v)
          }
          ISelect => {
            let labels : Array[String] = []
            for j = 0; j < options.length(); j = j + 1 {
              labels.push(options[j].0)
            }
            let _ = ctrl.set_items(labels)
            let init_sel = if sel_controlled {
              sel_index
            } else {
              match snap {
                Some(s) =>
                  if s.selected >= 0 && s.selected < options.length() {
                    s.selected
                  } else {
                    sel_index
                  }
                None => sel_index
              }
            }
            set_index_silent(ctrl, init_sel)
          }
        }
        let _ = ctrl.set_enabled(!disabled)
        let _ = ctrl.set_visible(shown)
        if st.host.add_control(key, ctrl, px, py, n.w, n.h) {
          st.by_addr[@bui.node_addr(ctrl.node().raw())] = key
          let c : IslandControl = {
            ctrl,
            kind,
            x: px,
            y: py,
            w: n.w,
            h: n.h,
            placeholder,
            visible: shown,
            enabled: !disabled,
            read_only,
            r: col.r,
            g: col.g,
            b: col.b,
            a: col.a,
            last_change: "",
            group,
            options,
            params: range_params,
          }
          match kind {
            ICheckbox | IRadio =>
              c.last_change = if ctrl.checked() { "true" } else { "false" }
            IRange | INumber => c.last_change = fmt_num(ctrl.value())
            ISelect => c.last_change = selected_option_value(c)
            _ => c.last_change = ctrl.text()
          }
          st.controls[key] = c
          if kind == IRadio && ctrl.checked() && group.length() > 0 {
            uncheck_radio_group(st, group, key)
          }
        } else {
          let _ = ctrl.free()
        }
      }
      Some(c) => {
        if c.read_only != read_only {
          c.read_only = read_only
        }
        if c.group != group {
          c.group = group
        }
        match kind {
          IText | IPassword | ISearch | ITextarea => {
            match value_attr {
              Some(v) =>
                if c.ctrl.text() != v {
                  let _ = c.ctrl.set_text(v)
                  c.last_change = v
                }
              None => ()
            }
            if c.placeholder != placeholder {
              c.placeholder = placeholder
              let _ = c.ctrl.set_placeholder(placeholder)
            }
            if c.r != col.r || c.g != col.g || c.b != col.b || c.a != col.a {
              c.r = col.r
              c.g = col.g
              c.b = col.b
              c.a = col.a
              let _ = c.ctrl.node().set_num("text_color", rgba_to_argb(col))
            }
          }
          INumber => {
            if n.attrs.get("min") is Some(_) {
              let _ = c.ctrl.node().set_num("min", range_min)
            }
            if n.attrs.get("max") is Some(_) {
              let _ = c.ctrl.node().set_num("max", range_max)
            }
            if n.attrs.get("step") is Some(_) {
              let _ = c.ctrl.node().set_num("step", range_step)
            }
            match value_attr {
              Some(v) =>
                match parse_num_text(v) {
                  Some(num) =>
                    if (c.ctrl.value() - num).abs() > 0.000000001 {
                      set_value_silent(c.ctrl, num)
                      c.last_change = fmt_num(c.ctrl.value())
                    }
                  None => ()
                }
              None => ()
            }
            if c.r != col.r || c.g != col.g || c.b != col.b || c.a != col.a {
              c.r = col.r
              c.g = col.g
              c.b = col.b
              c.a = col.a
              let _ = c.ctrl.node().set_num("text_color", rgba_to_argb(col))
            }
          }
          ICheckbox | IRadio =>
            match checked_attr {
              Some(b) =>
                if c.ctrl.checked() != b {
                  let bv = if b { 1.0 } else { 0.0 }
                  set_value_silent(c.ctrl, bv)
                }
              None => ()
            }
          IRange => {
            if c.params != range_params {
              c.params = range_params
              let _ = c.ctrl.node().set_num("min", range_min)
              let _ = c.ctrl.node().set_num("max", range_max)
              let _ = c.ctrl.node().set_num("step", range_step)
            }
            match value_attr {
              Some(_) => {
                let hi = if range_max >= range_min {
                  range_max
                } else {
                  range_min
                }
                let lo = if range_min <= hi { range_min } else { hi }
                let v = range_desired.clamp(min=lo, max=hi)
                if (c.ctrl.value() - v).abs() > 0.0000001 {
                  set_value_silent(c.ctrl, v)
                }
              }
              None => ()
            }
          }
          ISelect => {
            let old_sel_val = selected_option_value(c)
            if !options_equal(c.options, options) {
              c.options = options
              let labels : Array[String] = []
              for j = 0; j < options.length(); j = j + 1 {
                labels.push(options[j].0)
              }
              let _ = c.ctrl.set_items(labels)
              if !sel_controlled {
                let idx = select_index_of_value(options, old_sel_val)
                if idx >= 0 {
                  set_index_silent(c.ctrl, idx)
                } else if options.length() > 0 &&
                  c.ctrl.selected() >= options.length() {
                  set_index_silent(c.ctrl, 0)
                }
              }
            }
            if sel_controlled {
              if sel_index >= 0 && c.ctrl.selected() != sel_index {
                set_index_silent(c.ctrl, sel_index)
              }
              c.last_change = selected_option_value(c)
            } else {
              if c.ctrl.selected() < 0 && c.options.length() > 0 {
                set_index_silent(c.ctrl, 0)
              } else if c.options.length() > 0 &&
                c.ctrl.selected() >= c.options.length() {
                set_index_silent(c.ctrl, 0)
              }
              c.last_change = selected_option_value(c)
            }
          }
        }
        if c.visible != shown {
          c.visible = shown
          let _ = c.ctrl.set_visible(shown)
        }
        if c.enabled != !disabled {
          c.enabled = !disabled
          let _ = c.ctrl.set_enabled(!disabled)
        }
        if (c.x - px).abs() > 0.001 ||
          (c.y - py).abs() > 0.001 ||
          (c.w - n.w).abs() > 0.001 ||
          (c.h - n.h).abs() > 0.001 {
          c.x = px
          c.y = py
          c.w = n.w
          c.h = n.h
          let _ = st.host.place(key, px, py, n.w, n.h)
        }
      }
    }
  }
  let stale : Array[String] = []
  for key, _c in st.controls {
    if !seen.contains(key) {
      stale.push(key)
    }
  }
  for j = 0; j < stale.length(); j = j + 1 {
    remove_island_control(st, stale[j])
  }
  if st.pending.val.length() > pending_before {
    let kept : Array[(String, String)] = []
    for i = 0; i < pending_before; i = i + 1 {
      kept.push(st.pending.val[i])
    }
    st.pending.val = kept
  }
}

// ---- Native pixel capture --------------------------------------------------

///|
fn in_rect(
  x : Int32,
  y : Int32,
  rx : Int32,
  ry : Int32,
  rw : Int32,
  rh : Int32,
) -> Bool {
  x >= rx && x < rx + rw && y >= ry && y < ry + rh
}

///|
fn clamp_rect(
  x0 : Int32,
  y0 : Int32,
  x1 : Int32,
  y1 : Int32,
  w : Int32,
  h : Int32,
) -> (Int32, Int32, Int32, Int32) {
  let cx0 = if x0 < 0 { 0 } else { x0 }
  let cy0 = if y0 < 0 { 0 } else { y0 }
  let cx1 = if x1 > w { w } else { x1 }
  let cy1 = if y1 > h { h } else { y1 }
  (cx0, cy0, cx1 - cx0, cy1 - cy0)
}

///|
fn crop_bytes(
  src : Bytes,
  sw : Int32,
  sx : Int32,
  sy : Int32,
  cw : Int32,
  ch : Int32,
) -> Bytes {
  // Contiguous row copy avoids per-byte `k / cw` and `k % cw` divisions and
  // closure calls; `FixedArray[Byte]` converts to `Bytes` in O(1).
  let out : FixedArray[Byte] = FixedArray::make(cw * ch * 4, b'\x00')
  let row_bytes = cw * 4
  for row = 0; row < ch; row = row + 1 {
    let src_off = ((sy + row) * sw + sx) * 4
    let dst_off = row * row_bytes
    for b = 0; b < row_bytes; b = b + 1 {
      out[dst_off + b] = src[src_off + b]
    }
  }
  FixedArray::unsafe_reinterpret_as_bytes(out)
}

///|
fn capture_native_overlays(
  st : InputIsland,
  src : Bytes,
  w : Int32,
  h : Int32,
) -> Unit {
  if w <= 0 || h <= 0 || src.length() < w * h * 4 {
    return
  }
  let popups : Array[(Int32, Int32, Int32, Int32)] = []
  let prects = st.host.popup_rects()
  for i = 0; i < prects.length(); i = i + 1 {
    let r = prects[i]
    let c = clamp_rect(r.x, r.y, r.x + r.w, r.y + r.h, w, h)
    if c.2 > 0 && c.3 > 0 {
      popups.push(c)
    }
  }
  // Per-control crops for the in-tree paint pass (popup regions blanked out:
  // the popup is drawn topmost separately).
  for key, c in st.controls {
    if !c.visible {
      continue
    }
    let x0 = fx_floor_int(c.x)
    let y0 = fx_floor_int(c.y)
    let x1 = fx_ceil_int(c.x + c.w)
    let y1 = fx_ceil_int(c.y + c.h)
    let (sx, sy, cw, ch) = clamp_rect(x0, y0, x1, y1, w, h)
    if cw <= 0 || ch <= 0 {
      continue
    }
    let out_arr : FixedArray[Byte] = FixedArray::make(cw * ch * 4, b'\x00')
    let row_bytes = cw * 4
    if popups.is_empty() {
      // Common case: no popup to mask, copy contiguous source rows directly.
      for row = 0; row < ch; row = row + 1 {
        let src_off = ((sy + row) * w + sx) * 4
        let dst_off = row * row_bytes
        for b = 0; b < row_bytes; b = b + 1 {
          out_arr[dst_off + b] = src[src_off + b]
        }
      }
    } else {
      // Mask check runs once per pixel (masked pixels stay 0) instead of once
      // per byte channel inside a `makei` closure.
      for y = 0; y < ch; y = y + 1 {
        let gy = sy + y
        for x = 0; x < cw; x = x + 1 {
          let gx = sx + x
          let mut masked = false
          for j = 0; j < popups.length(); j = j + 1 {
            let pr = popups[j]
            if in_rect(gx, gy, pr.0, pr.1, pr.2, pr.3) {
              masked = true
              break
            }
          }
          if !masked {
            let so = (gy * w + gx) * 4
            let doff = y * row_bytes + x * 4
            out_arr[doff] = src[so]
            out_arr[doff + 1] = src[so + 1]
            out_arr[doff + 2] = src[so + 2]
            out_arr[doff + 3] = src[so + 3]
          }
        }
      }
    }
    let pixels = FixedArray::unsafe_reinterpret_as_bytes(out_arr)
    st.overlays[key] = {
      w: cw,
      h: ch,
      dx: c.x - sx.to_double(),
      dy: c.y - sy.to_double(),
      pixels,
    }
  }
  // Open popups drawn above the whole page in screen space.
  let arr : Array[NativePopupOverlay] = []
  for i = 0; i < popups.length(); i = i + 1 {
    let pr = popups[i]
    let pixels = crop_bytes(src, w, pr.0, pr.1, pr.2, pr.3)
    arr.push({ x: pr.0, y: pr.1, w: pr.2, h: pr.3, pixels, })
  }
  st.popups = arr
}

///|
/// Re-synchronises the native controls with `self.nodes`, renders them to a
/// transparent buffer and captures per-control overlay images. Call before
/// `paint_nodes` so `paint_element` can draw them inside the element layer.
#borrow(r, out)
extern "c" fn mb_ui_crop_raster_ffi(
  r : @bui.Raster,
  sx : Int,
  sy : Int,
  cw : Int,
  ch : Int,
  out : Bytes,
) -> Int = "mb_ui_crop_rgba_c"

///|
/// C row-memcpy crop of each visible control straight from the borrowed island
/// raster. Only called when no native popups are open (popup masking uses the
/// full-frame path in `capture_native_overlays`). Produces byte-identical
/// overlay `pixels` to the full-frame copy path.
fn capture_native_overlays_fast(st : InputIsland, r : @kit.Raster, w : Int32, h : Int32) -> Unit {
  for key, c in st.controls {
    if !c.visible {
      continue
    }
    let x0 = fx_floor_int(c.x)
    let y0 = fx_floor_int(c.y)
    let x1 = fx_ceil_int(c.x + c.w)
    let y1 = fx_ceil_int(c.y + c.h)
    let (sx, sy, cw, ch) = clamp_rect(x0, y0, x1, y1, w, h)
    if cw <= 0 || ch <= 0 {
      continue
    }
    let arr : FixedArray[Byte] = FixedArray::make(cw * ch * 4, b'\x00')
    let bytes = FixedArray::unsafe_reinterpret_as_bytes(arr)
    let got = mb_ui_crop_raster_ffi(r.raw(), sx, sy, cw, ch, bytes)
    if got == cw * ch * 4 {
      st.overlays[key] = {
        w: cw,
        h: ch,
        dx: c.x - sx.to_double(),
        dy: c.y - sy.to_double(),
        pixels: bytes,
      }
    }
  }
}

///|
fn island_mix_i64(h : Int64, v : Int64) -> Int64 {
  (h ^ v) * 1099511628211L
}

///|
fn island_hash_str(h : Int64, s : String) -> Int64 {
  let mut acc = h
  for ch in s {
    acc = island_mix_i64(acc, ch.to_int().to_int64())
  }
  acc
}

///|
/// Order-independent state signature of native control pixels/properties used
/// to reuse captured overlay bitmaps when nothing visible changed. Event-driven
/// changes that do not alter control values (caret moves, selection, hover) set
/// `st.render_dirty` explicitly at the input forwarding sites.
fn island_state_sig(st : InputIsland, w : Int32, h : Int32) -> Int64 {
  let mut acc : Int64 = 1469598103934665603L
  acc = island_mix_i64(acc, w.to_int64())
  acc = island_mix_i64(acc, h.to_int64())
  acc = island_mix_i64(acc, st.controls.length().to_int64())
  acc = island_mix_i64(acc, if st.host.has_popup() { 1L } else { 0L })
  acc = island_mix_i64(acc, st.host.focus_token().reinterpret_as_int64())
  for key, c in st.controls {
    let mut ch : Int64 = 1469598103934665603L
    ch = island_hash_str(ch, key)
    ch = island_hash_str(ch, ctrl_value_text(c))
    ch = island_hash_str(ch, c.placeholder)
    ch = island_hash_str(ch, c.params)
    ch = island_hash_str(ch, c.last_change)
    for pair in c.options {
      ch = island_hash_str(ch, pair.0)
      ch = island_hash_str(ch, pair.1)
    }
    ch = island_mix_i64(ch, c.x.reinterpret_as_int64())
    ch = island_mix_i64(ch, c.y.reinterpret_as_int64())
    ch = island_mix_i64(ch, c.w.reinterpret_as_int64())
    ch = island_mix_i64(ch, c.h.reinterpret_as_int64())
    ch = island_mix_i64(ch, c.r.reinterpret_as_int64())
    ch = island_mix_i64(ch, c.g.reinterpret_as_int64())
    ch = island_mix_i64(ch, c.b.reinterpret_as_int64())
    ch = island_mix_i64(ch, c.a.reinterpret_as_int64())
    ch = island_mix_i64(ch, c.ctrl.value().reinterpret_as_int64())
    ch = island_mix_i64(ch, if c.visible { 1L } else { 0L })
    ch = island_mix_i64(ch, if c.enabled { 1L } else { 0L })
    ch = island_mix_i64(ch, if c.read_only { 1L } else { 0L })
    ch = island_mix_i64(ch, if c.ctrl.checked() { 1L } else { 0L })
    ch = island_mix_i64(ch, c.ctrl.selected().to_int64())
    // Commutative accumulation across map entries (order-independent sum).
    acc = acc + ch * 0x9E3779B97F4A7C15L
  }
  acc
}

///|
/// Re-synchronises native controls with `self.nodes` and refreshes per-control
/// overlay bitmaps. Skips native re-render and pixel copies only when the island
/// state signature and dirty flags are unchanged, `st.overlays` is populated, kit
/// focus is absent (`focus_token() == 0`, including inner child focus; focused
/// text controls blink carets on kit render timing so they re-render every pass
/// like the uncached baseline), and the kit context has no dirty flags or running
/// animations (`IslandHost::needs_render`). Bumps `overlay_gen` whenever
/// `st.overlays`/`st.popups` change so window damage can check it in O(1).
fn Session::prepare_islands(self : Session, w : Int32, h : Int32) -> Unit {
  self.sync_input_island(w, h)
  if w <= 0 || h <= 0 {
    return
  }
  match self.island.val {
    Some(st) => {
      if st.control_count() == 0 {
        if st.overlays.length() > 0 {
          st.overlays.clear()
        }
        if st.popups.length() > 0 {
          st.popups = []
        }
        st.overlay_gen = st.overlay_gen + 1
        return
      }
      let now = now_ms()
      if st.host.focus_token() != 0UL && now - st.last_render_ms >= 200 {
        // Keep caret blink fresh while a native text control is focused.
        st.render_dirty.val = true
      }
      let sig = island_state_sig(st, w, h)
      if !st.render_dirty.val &&
        sig == st.sig_hash &&
        st.overlays.length() > 0 &&
        st.host.focus_token() == 0UL &&
        !st.host.needs_render() {
        return
      }
      st.render_dirty.val = false
      st.sig_hash = sig
      st.last_render_ms = now
      st.overlays.clear()
      st.popups = []
      if st.host.has_popup() {
        match st.host.render_transparent() {
          Some(src) => capture_native_overlays(st, src, w, h)
          None => ()
        }
      } else {
        let r = st.host.render_transparent_raster()
        capture_native_overlays_fast(st, r, w, h)
      }
      st.overlay_gen = st.overlay_gen + 1
    }
    None => ()
  }
}

// ---- Focus and events ------------------------------------------------------

///|
/// The focus key (`element id`) of the focused node when it is backed by a
/// native control.
fn Session::desired_focus_key(self : Session) -> String? {
  let path = match self.focus_path.val {
    Some(p) => p
    None => return None
  }
  let nodes = self.nodes.val
  for i = 1; i < nodes.length(); i = i + 1 {
    if nodes[i].path == path {
      let n = nodes[i]
      if input_kind_of_node(n) is Some(_) {
        match self.island.val {
          Some(st) if st.has_key(n.id) => return Some(n.id)
          _ => return None
        }
      }
      return None
    }
  }
  None
}

///|
fn queue_blur_change(st : InputIsland, actual : String?) -> Unit {
  match actual {
    Some(key) =>
      match st.controls.get(key) {
        Some(c) =>
          if is_text_like(c.kind) {
            st.pending.val.push(("blur", key))
          }
        None => ()
      }
    None => ()
  }
}

///|
/// Synchronises native keyboard focus with `focus_path`. Text fields receive
/// kit focus; other widgets (checkbox/radio/range/select) do not hold a kit
/// text focus, so any previous text focus is simply ended. Leaving a text
/// field queues a `change` when its text differs from the last commit.
fn blur_island_to_none(st : InputIsland, actual : String?) -> Bool {
  match actual {
    Some(_) => {
      queue_blur_change(st, actual)
      let _ = st.host.focus(None)
      st.render_dirty.val = true
      true
    }
    None => false
  }
}

///|
fn Session::sync_island_focus(self : Session) -> Bool {
  let desired = self.desired_focus_key()
  match self.island.val {
    Some(st) => {
      let actual = st.host.focused()
      match desired {
        Some(key) =>
          match st.controls.get(key) {
            Some(c) =>
              match c.kind {
                IText | IPassword | ISearch | INumber | ITextarea => {
                  if actual == desired {
                    return false
                  }
                  queue_blur_change(st, actual)
                  let _ = st.host.focus(Some(key))
                  st.render_dirty.val = true
                  st.esc_blur_key = None
                  c.last_change = ctrl_value_text(c)
                  match c.kind {
                    ITextarea => ()
                    _ => {
                      // Put the caret at the end so a fresh focus behaves
                      // like a click at the end of the seeded text.
                      let _ = st.host.key("", "End", mods=0)
                    }
                  }
                  true
                }
                _ => blur_island_to_none(st, actual)
              }
            None => blur_island_to_none(st, actual)
          }
        None => blur_island_to_none(st, actual)
      }
    }
    None => false
  }
}

///|
fn Session::dispatch_island_value(
  self : Session,
  key : String,
  event : String,
  text : String,
) -> Bool {
  let mut idx = 0
  let nodes = self.nodes.val
  for j = 1; j < nodes.length(); j = j + 1 {
    let n = nodes[j]
    if n.id == key &&
      (n.tag == "input" || n.tag == "textarea" || n.tag == "select") {
      idx = j
      break
    }
  }
  if idx > 0 {
    self.dispatch_from(idx, event, TextData(text))
  } else {
    false
  }
}

///|
fn Session::commit_range_change(self : Session, key : String) -> Bool {
  match self.island.val {
    Some(st) =>
      match st.controls.get(key) {
        Some(c) if c.kind == IRange => {
          let text = fmt_num(c.ctrl.value())
          if text != c.last_change {
            c.last_change = text
            return self.dispatch_island_value(key, "change", text)
          }
          false
        }
        _ => false
      }
    None => false
  }
}

///|
/// Drains queued native control events and dispatches `input` / `change`
/// (as `TextData` carrying the element's value) from the matching node.
fn Session::drain_island_events(self : Session) -> Bool {
  let st = match self.island.val {
    Some(s) => s
    None => return false
  }
  if st.pending.val.length() == 0 {
    return false
  }
  let events = st.pending.val
  st.pending.val = []
  let mut any = false
  for i = 0; i < events.length(); i = i + 1 {
    let (raw, key) = events[i]
    match st.controls.get(key) {
      None => ()
      Some(c) =>
        if raw == "change" {
          match c.kind {
            ICheckbox | IRadio => {
              let checked = c.ctrl.checked()
              let text = if checked { "true" } else { "false" }
              if c.kind == IRadio && checked && c.group.length() > 0 {
                uncheck_radio_group(st, c.group, key)
              }
              c.last_change = text
              if self.dispatch_island_value(key, "input", text) {
                any = true
              }
              if self.dispatch_island_value(key, "change", text) {
                any = true
              }
            }
            IRange => {
              let text = fmt_num(c.ctrl.value())
              if self.dispatch_island_value(key, "input", text) {
                any = true
              }
            }
            ISelect => {
              let text = selected_option_value(c)
              c.last_change = text
              if self.dispatch_island_value(key, "input", text) {
                any = true
              }
              if self.dispatch_island_value(key, "change", text) {
                any = true
              }
            }
            _ => {
              let text = ctrl_value_text(c)
              if self.dispatch_island_value(key, "input", text) {
                any = true
              }
            }
          }
        } else if raw == "submit" || raw == "blur" {
          if is_text_like(c.kind) {
            let text = ctrl_value_text(c)
            if text != c.last_change {
              c.last_change = text
              if self.dispatch_island_value(key, "change", text) {
                any = true
              }
            }
          }
        }
    }
  }
  any
}

///|
/// The island control key backing the node at `idx`, if any.
fn Session::island_key_at_index(self : Session, idx : Int32) -> String? {
  let nodes = self.nodes.val
  if idx <= 0 || idx >= nodes.length() {
    return None
  }
  let n = nodes[idx]
  if input_kind_of_node(n) is None {
    return None
  }
  match self.island.val {
    Some(st) => if st.has_key(n.id) { Some(n.id) } else { None }
    None => None
  }
}

///|
/// Whether the node at `path_opt` is backed by a native control.
fn Session::path_is_island(self : Session, path_opt : String?) -> Bool {
  let path = match path_opt {
    Some(p) => p
    None => return false
  }
  match self.island.val {
    Some(st) => {
      let nodes = self.nodes.val
      for i = 1; i < nodes.length(); i = i + 1 {
        if nodes[i].path == path {
          let n = nodes[i]
          return input_kind_of_node(n) is Some(_) && st.has_key(n.id)
        }
      }
      false
    }
    None => false
  }
}

///|
/// Maps a pointer position `(x, y)` at node `idx` into host pixel
/// coordinates for the control's untransformed widget rectangle.
fn Session::island_host_point(
  self : Session,
  idx : Int32,
  x : Double,
  y : Double,
) -> (Int32, Int32)? {
  let key = match self.island_key_at_index(idx) {
    Some(k) => k
    None => return None
  }
  match self.island.val {
    Some(st) =>
      match st.controls.get(key) {
        Some(c) => {
          let nodes = self.nodes.val
          let n = nodes[idx]
          let (hx, hy) = hit_local_point(nodes, idx, x, y)
          let wx = c.x + (hx - n.x)
          let wy = c.y + (hy - n.y)
          Some((wx.to_int(), wy.to_int()))
        }
        None => None
      }
    None => None
  }
}

///|
/// Whether the island's kit context currently owns an open popup.
fn Session::island_has_popup(self : Session) -> Bool {
  match self.island.val {
    Some(st) => st.host.has_popup()
    None => false
  }
}

///|
/// Whether the native control focused by the session is read-only (its
/// keyboard input filters out editing keys).
fn Session::island_focus_read_only(self : Session) -> Bool {
  match self.desired_focus_key() {
    Some(key) =>
      match self.island.val {
        Some(st) =>
          match st.controls.get(key) {
            Some(c) => c.read_only
            None => false
          }
        None => false
      }
    None => false
  }
}

///|
/// Whether a read-only input should receive this key: navigation, selection
/// extension, Escape/Tab and Ctrl+A / Ctrl+C are allowed; edits are not.
fn readonly_key_allowed(text : String, keysym : String, mods : Int32) -> Bool {
  if (mods & @kit.MOD_ALT) != 0 {
    return false
  }
  let ctrl = (mods & @kit.MOD_CTRL) != 0
  if keysym == "Left" ||
    keysym == "Right" ||
    keysym == "Up" ||
    keysym == "Down" ||
    keysym == "Home" ||
    keysym == "End" ||
    keysym == "Prior" ||
    keysym == "Next" ||
    keysym == "Page_Up" ||
    keysym == "Page_Down" ||
    keysym == "Escape" ||
    keysym == "Tab" ||
    keysym == "ISO_Left_Tab" {
    return true
  }
  if ctrl && (keysym == "a" || keysym == "A" || keysym == "c" || keysym == "C") {
    return true
  }
  // Pure modifier presses carry no text and change nothing.
  text.length() == 0
}

///|
/// Number of native input-island controls currently hosted for this session
/// (`InputIsland.controls.length()`).
///
/// Counts distinct form elements backed by a native kit control in the input
/// island and present at the last island sync (sync runs during layout/paint
/// preparation, so after `mount_headless`, `flush` or `tick` it reflects the
/// current mounted scene). Hosted kinds are:
/// - `<input>` text-like types (`text` or other non-excluded `type`, `search`,
///   `password`, `number`), `checkbox`, `radio`, `range`.
/// - `<textarea>` and `<select>`.
///
/// Excluded `<input>` `type`s (`button`, `submit`, `reset`, `hidden`, `image`,
/// `date`, `time`, `month`, `week`, `datetime-local`, `color`, `file`) are not
/// backed by native island controls and are not counted. Elements sharing the
/// same element key (DOM `id` attribute, or internal layout path when no `id`
/// is set) are deduplicated to the first node in tree order. A zero-size
/// viewport hides controls without removing them from the map; returns `0`
/// only when the session has no island state or the map is empty.
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div([
///     @html.input(id="name", input_type=@html.Text),
///     @html.input(id="ok", input_type=@html.Checkbox),
///     @html.input(id="go", input_type=@html.Button),
///   ]))
/// })
/// let s = app.mount_headless(width=240, height=100)
/// assert_eq(s.native_input_count(), 2) // button-type input is not island-hosted
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn Session::native_input_count(self : Session) -> Int32 {
  match self.island.val {
    Some(st) => st.control_count()
    None => 0
  }
}

///|
/// Whether a text-like native control (`text`, `search`, `password`, `number`,
/// `textarea`) currently holds the native input island's real keyboard focus.
///
/// Unlike tracking `focused` from `on_focus`/`on_blur` or reading the DOM
/// `focus_path` (which can linger after Return/submit), this queries
/// `IslandHost::focused()` directly and checks that the focused control's
/// kind is one of `IText`, `IPassword`, `ISearch`, `INumber` or `ITextarea`.
/// Focus on `checkbox`, `radio`, `range` or `select`, or no kit focus at all,
/// returns `false`, as does a session with no input island. Useful in imperative
/// handlers and tests to decide whether single-letter shortcuts should be
/// suppressed.
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div([
///     @html.input(id="url-input"),
///     @html.button(id="btn-add", "Add"),
///   ]))
/// })
/// let session = app.mount_headless(width=320, height=120)
/// let _ = session.click_id("url-input")
/// assert_true(session.text_input_focused())
/// let _ = session.click_id("btn-add")
/// assert_false(session.text_input_focused())
/// session.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn Session::text_input_focused(self : Session) -> Bool {
  match self.island.val {
    Some(st) =>
      match st.host.focused() {
        Some(key) =>
          match st.controls.get(key) {
            Some(c) => is_text_like(c.kind)
            None => false
          }
        None => false
      }
    None => false
  }
}

///|
/// Current value/text of the native control mapped to element `id`, or `None`
/// when the session has no input island or no hosted control under `id`.
///
/// `id` is the node key: the element's DOM `id` attribute when set, otherwise
/// its internal layout path (e.g. `"n_0"`). Values are read from the live
/// native kit controls (last synced during island preparation), not from the
/// HTML `value` attribute:
/// - Checkbox/radio: `"true"` or `"false"`.
/// - `range` and `number` input: numeric `value()` formatted via `fmt_num`
///   (integer string such as `"50"` when within `1e-9` of an integer, else
///   `Double.to_string()`).
/// - `<select>`: selected option's `value` attribute (falling back to its label
///   when `value` is omitted), or `""` when the selected index is out of range.
/// - Other hosted text controls (`IText`, `IPassword`, `ISearch`, `ITextarea`):
///   the native control's current `NativeControl.text()`.
///
/// Non-hosted elements (`<div>`, `<input type="button">`, `<input type="hidden">`,
/// etc.) return `None`. Use `native_input_checked`/`native_select_index` for
/// typed boolean/index queries that return `None` on non-matching control kinds.
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div([
///     @html.input(id="name", value="Ada"),
///     @html.select(id="lang", [
///       @html.option(value="moonbit", "MoonBit"),
///       @html.option(value="c", "C"),
///     ]),
///   ]))
/// })
/// let s = app.mount_headless(width=320, height=120)
/// assert_true(s.native_input_text("name") == Some("Ada"))
/// assert_true(s.native_input_text("lang") == Some("moonbit"))
/// assert_true(s.native_input_text("absent") is None)
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn Session::native_input_text(self : Session, id : String) -> String? {
  match self.island.val {
    Some(st) =>
      match st.controls.get(id) {
        Some(c) =>
          match c.kind {
            ICheckbox | IRadio =>
              Some(if c.ctrl.checked() { "true" } else { "false" })
            IRange => Some(fmt_num(c.ctrl.value()))
            ISelect => Some(selected_option_value(c))
            _ => Some(ctrl_value_text(c))
          }
        None => None
      }
    None => None
  }
}

///|
/// Whether the native control mapped to `id` is checked, for `checkbox` and
/// `radio` inputs only.
///
/// Returns `Some(c.ctrl.checked())` when `id` maps to an `ICheckbox` or `IRadio`
/// control. Returns `None` for all other hosted kinds (text, number, range,
/// select, textarea), for elements without a hosted native control, or when
/// the session has no input island. Use `native_input_text(id)` for the string
/// form (`"true"`/`"false"`).
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   Val::constant(@html.input(id="agree", input_type=@html.Checkbox))
/// })
/// let s = app.mount_headless(width=160, height=60)
/// assert_true(s.native_input_checked("agree") == Some(false))
/// let _ = s.click_id("agree")
/// assert_true(s.native_input_checked("agree") == Some(true))
/// assert_true(s.native_input_checked("missing") is None)
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn Session::native_input_checked(self : Session, id : String) -> Bool? {
  match self.island.val {
    Some(st) =>
      match st.controls.get(id) {
        Some(c) =>
          match c.kind {
            ICheckbox | IRadio => Some(c.ctrl.checked())
            _ => None
          }
        None => None
      }
    None => None
  }
}

///|
/// Selected option index (`0`-based) of the native `<select>` dropdown mapped
/// to `id`, or `None` when `id` is not a hosted `<select>` control (or the
/// session has no island / no control under `id`).
///
/// Reads `NativeControl.selected()` directly (can be negative when kit reports
/// no selection). Use `native_input_text(id)` for the selected option's string
/// `value` instead (`""` when the index is out of range). Indices refer to
/// descendant `<option>` elements in document order as collected by
/// `collect_select_options`.
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   Val::constant(@html.select(id="sel", [
///     @html.option(value="alpha", "Alpha"),
///     @html.option(value="beta", "Beta"),
///   ]))
/// })
/// let s = app.mount_headless(width=200, height=80)
/// assert_true(s.native_select_index("sel") == Some(0))
/// let _ = s.click_id("sel")
/// let _ = s.key("", "Down", 0)
/// let _ = s.key("", "Return", 0)
/// assert_true(s.native_select_index("sel") == Some(1))
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn Session::native_select_index(self : Session, id : String) -> Int32? {
  match self.island.val {
    Some(st) =>
      match st.controls.get(id) {
        Some(c) =>
          if c.kind == ISelect {
            Some(c.ctrl.selected())
          } else {
            None
          }
        None => None
      }
    None => None
  }
}
