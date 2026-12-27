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
  priv base_arr : Ref[Array[@style.ComputedStyle]]
  priv base_flags_arr : Ref[Array[@style.StateFlags]]
  priv paint_scene_gen : Ref[Int]
  priv children_cache : Ref[(Int, Array[Array[Int32]])?]
  priv pb_cache : Ref[(Int, PaintBounds)?]
  priv win_dmg_bb_cache : Ref[(Int, FixedArray[Double])?]
  priv win_nodes_gen : Ref[Int]
  priv cur_dmg_bb_cache : Ref[(Int, FixedArray[Double])?]
  priv prepared_clock_ms : Ref[Int32]
  priv canvas_sync_dirty : Ref[Bool]
  priv transitions : Ref[Map[String, Array[ActiveTransition]]]
  priv keyframes : Ref[Map[String, ActiveKeyframes]]
  priv scroll : Ref[Map[String, (Double, Double)]]
  priv island : Ref[InputIsland?]
  priv free_hooks : Array[() -> Unit]
  priv mut freed : Bool
  priv popup_capture : Ref[Bool]
  priv last_click : Ref[(Int32, String)?]
  priv kf_active : Ref[Bool]
  priv laid_w : Ref[Int32]
  priv laid_h : Ref[Int32]
  priv last_flags : Ref[Map[String, @style.StateFlags]]
  priv last_scroll : Ref[Map[String, (Double, Double)]]
  priv laid_from_base : Ref[Bool]
  priv win_custom : Ref[@kit.Node?]
  priv win_nodes : Ref[Array[RNode]?]
  priv win_overlays : Ref[Map[String, (Int32, Int32, Int32, Int32, Bytes)]]
  priv win_canvas_rev : Ref[Map[String, Int]]
  priv win_popups : Ref[Bool]
  priv win_pw : Ref[Int32]
  priv win_ph : Ref[Int32]
  priv win_overlay_gen : Ref[Int]
  priv win_canvas_epoch : Ref[Int]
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
    base_arr: Ref([]),
    base_flags_arr: Ref([]),
    paint_scene_gen: Ref(0),
    children_cache: Ref(None),
    pb_cache: Ref(None),
    win_dmg_bb_cache: Ref(None),
    win_nodes_gen: Ref(-1),
    cur_dmg_bb_cache: Ref(None),
    prepared_clock_ms: Ref(-1),
    canvas_sync_dirty: Ref(true),
    transitions: Ref(Map([])),
    keyframes: Ref(Map([])),
    scroll: Ref(Map([])),
    island: Ref(None),
    free_hooks: free_hooks.unwrap_or([]),
    freed: false,
    popup_capture: Ref(false),
    last_click: Ref(None),
    kf_active: Ref(false),
    laid_w: Ref(-1),
    laid_h: Ref(-1),
    last_flags: Ref(Map([])),
    last_scroll: Ref(Map([])),
    laid_from_base: Ref(false),
    win_custom: Ref(None),
    win_nodes: Ref(None),
    win_overlays: Ref(Map([])),
    win_canvas_rev: Ref(Map([])),
    win_popups: Ref(false),
    win_pw: Ref(-1),
    win_ph: Ref(-1),
    win_overlay_gen: Ref(-1),
    win_canvas_epoch: Ref(-1),
  }
}

///|
fn flags_map_eq(
  a : Map[String, @style.StateFlags],
  b : Map[String, @style.StateFlags],
) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for k, v in a {
    match b.get(k) {
      Some(vb) => if v != vb { return false }
      None => return false
    }
  }
  true
}

///|
fn scroll_map_eq(
  a : Map[String, (Double, Double)],
  b : Map[String, (Double, Double)],
) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for k, v in a {
    match b.get(k) {
      Some(vb) => if v.0 != vb.0 || v.1 != vb.1 { return false }
      None => return false
    }
  }
  true
}

///|
fn copy_scroll_map(
  a : Map[String, (Double, Double)],
) -> Map[String, (Double, Double)] {
  let out : Map[String, (Double, Double)] = Map([])
  for k, v in a {
    out[k] = v
  }
  out
}

///|
/// Copies the latest `Html` attributes (including fresh event handler closures)
/// onto reused layout nodes in pre-order. `nodes[0]` is the synthetic `__root`
/// wrapper produced by layout, so callers start the cursor at `1`. Call only
/// when `Html::equal` holds so node order already matches.
fn sync_html_attrs(html : Html, nodes : Array[RNode], cursor : Ref[Int]) -> Unit {
  match html {
    @html.HNothing => ()
    @html.HFragment(kids) =>
      for kid in kids {
        sync_html_attrs(kid, nodes, cursor)
      }
    @html.HText(_) => cursor.val = cursor.val + 1
    @html.HElement(_, attrs, kids) => {
      let i = cursor.val
      if i >= 0 && i < nodes.length() {
        nodes[i] = { ..nodes[i], attrs }
      }
      cursor.val = i + 1
      for kid in kids {
        sync_html_attrs(kid, nodes, cursor)
      }
    }
  }
}

///|
/// Element `StateFlags` on a render node: interaction flags from `flags_map`
/// combined with `disabled`/`aria-disabled` attributes (matches `build_nodes`).
fn elem_node_flags(
  attrs : @html.Attrs,
  path : String,
  flags_map : Map[String, @style.StateFlags],
) -> @style.StateFlags {
  let base_flags = match flags_map.get(path) {
    Some(f) => f
    None => @style.StateFlags::none()
  }
  let disabled_attr = (match attrs.get("disabled") {
      Some(v) => v == "true" || v == "disabled"
      None => false
    }) ||
    (match attrs.get("aria-disabled") {
      Some(v) => v == "true"
      None => false
    })
  { ..base_flags, disabled: base_flags.disabled || disabled_attr }
}

///|
/// Compares two `ComputedStyle`s ignoring only pure paint fields (`bg_paint`,
/// `shadow`, `transform`, `transform_origin`, `filter`, `backdrop`, `corners`,
/// `clip_path`, `opacity`, `color`, and border color/radius — border width is
/// still compared). When true (and text leaves copy parent `color`/`opacity`
/// onto their style), element boxes and text layouts (`laid`) are unchanged.
fn layout_style_eq(a : @style.ComputedStyle, b : @style.ComputedStyle) -> Bool {
  if a == b {
    return true
  }
  a.display == b.display && a.position == b.position &&
  a.z_index == b.z_index && a.overflow_x == b.overflow_x &&
  a.overflow_y == b.overflow_y && a.visible == b.visible &&
  a.pointer_events == b.pointer_events && a.width == b.width &&
  a.height == b.height && a.min_width == b.min_width &&
  a.min_height == b.min_height && a.max_width == b.max_width &&
  a.max_height == b.max_height && a.padding == b.padding &&
  a.margin == b.margin && a.box_sizing == b.box_sizing &&
  a.aspect_ratio == b.aspect_ratio && a.direction == b.direction &&
  a.wrap == b.wrap && a.justify == b.justify && a.align == b.align &&
  a.align_content == b.align_content &&
  a.align_self == b.align_self && a.row_gap == b.row_gap &&
  a.column_gap == b.column_gap && a.grow == b.grow &&
  a.shrink == b.shrink && a.basis == b.basis && a.order == b.order &&
  a.grid_template_columns == b.grid_template_columns &&
  a.grid_template_rows == b.grid_template_rows &&
  a.grid_auto_rows == b.grid_auto_rows &&
  a.grid_auto_columns == b.grid_auto_columns &&
  a.grid_column == b.grid_column && a.grid_row == b.grid_row &&
  a.top == b.top && a.right == b.right && a.bottom == b.bottom &&
  a.left == b.left && a.font_size == b.font_size &&
  a.font_weight == b.font_weight && a.font_family == b.font_family &&
  a.italic == b.italic && a.underline == b.underline &&
  a.line_height == b.line_height &&
  a.letter_spacing == b.letter_spacing &&
  a.text_align == b.text_align && a.white_space == b.white_space &&
  a.text_overflow == b.text_overflow &&
  a.text_transform == b.text_transform &&
  a.transition == b.transition && a.animation == b.animation &&
  a.perspective == b.perspective &&
  a.mix_blend_mode == b.mix_blend_mode &&
  a.border.width.top == b.border.width.top &&
  a.border.width.right == b.border.width.right &&
  a.border.width.bottom == b.border.width.bottom &&
  a.border.width.left == b.border.width.left
}
///|
fn overrides_layout_paint_only(
  overrides : Map[String, @style.ComputedStyle],
  base_styles : Map[String, @style.ComputedStyle],
) -> Bool {
  for path, o in overrides {
    match base_styles.get(path) {
      Some(b) => if !layout_style_eq(b, o) { return false }
      None => return false
    }
  }
  true
}


///|
fn attrs_geom_eq(a : @html.Attrs, b : @html.Attrs) -> Bool {
  if a.id != b.id ||
    a.class_name != b.class_name ||
    a.title != b.title ||
    a.hidden != b.hidden ||
    a.inner_html != b.inner_html ||
    a.values.length() != b.values.length() {
    return false
  }
  for i = 0; i < a.values.length(); i = i + 1 {
    if a.values[i] != b.values[i] {
      return false
    }
  }
  true
}

///|
fn html_kids_shape_eq(a : Array[Html], b : Array[Html]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    if !html_shape_eq(a[i], b[i]) {
      return false
    }
  }
  true
}

///|
/// Structural HTML equality ignoring `attrs.style`, non-layout attributes (such as
/// `tabindex`/`aria-*`/`id`) and handler closures: tags, text strings, child
/// structure, `hidden` and input `type` must match. Together
/// with `layout_style_eq` on every element this guarantees identical geometry.
fn html_shape_eq(a : Html, b : Html) -> Bool {
  match (a, b) {
    (@html.HNothing, @html.HNothing) => true
    (@html.HText(sa), @html.HText(sb)) => sa == sb
    (@html.HElement(t1, a1, k1), @html.HElement(t2, a2, k2)) =>
      t1 == t2 && a1.hidden == a2.hidden && a1.get("type") == a2.get("type") && html_kids_shape_eq(k1, k2)
    (@html.HFragment(k1), @html.HFragment(k2)) => html_kids_shape_eq(k1, k2)
    _ => false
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
/// Cached per-frame base-style walk state. Base styles live in arrays parallel
/// to the flattened pre-order `nodes` array (`out_base[i]` is the base style of
/// `nodes[i]`; `#text` slots hold an unused inherited placeholder) so hot frames
/// avoid string-keyed `Map` inserts/lookups for every element.
priv struct BaseWalk {
  theme : @style.Theme
  flags_map : Map[String, @style.StateFlags]
  can_index : Bool
  old_nodes : Array[RNode]
  old_base_arr : Array[@style.ComputedStyle]
  old_base_flags : Array[@style.StateFlags]
  old_map : Map[String, @style.ComputedStyle]?
  out_base : Array[@style.ComputedStyle]
  out_base_flags : Array[@style.StateFlags]
  paths : Array[String]
  changed : Array[(String, @style.ComputedStyle, @style.ComputedStyle)]
  anim_list : Array[(String, @style.ComputedStyle)]
  cursor : Ref[Int]
  mut elem_count : Int
  mut layout_changed : Bool
}

fn BaseWalk::base_style_map(self : BaseWalk) -> Map[String, @style.ComputedStyle] {
  let m : Map[String, @style.ComputedStyle] = Map([])
  for i = 0; i < self.out_base.length(); i = i + 1 {
    let p = self.paths[i]
    if p != "" {
      m[p] = self.out_base[i]
    }
  }
  m
}

///|
/// Pre-order walk collecting element base `ComputedStyle`s into `out_base`
/// (parallel to render nodes). When `can_index` and a node's interaction flags
/// and inherited parent style are unchanged, reuses `old_base_arr[i]` without
/// calling `@style.resolve`. Records `(path, old_cs, new_cs)` in `changed` only
/// for elements that existed before and changed.
fn BaseWalk::run(
  self : BaseWalk,
  html : Html,
  parent_style : @style.ComputedStyle,
  parent_changed : Bool,
  path : String,
) -> Unit {
  match html {
    @html.HNothing => ()
    @html.HFragment(kids) =>
      for j = 0; j < kids.length(); j = j + 1 {
        let cp = if self.can_index {
          ""
        } else {
          path + "_" + j.to_string()
        }
        self.run(kids[j], parent_style, parent_changed, cp)
      }
    @html.HText(s) => {
      let i = self.cursor.val
      self.cursor.val = i + 1
      if i >= self.old_nodes.length() || self.old_nodes[i].text != Some(s) {
        self.layout_changed = true
      }
      self.out_base.push(parent_style)
      self.out_base_flags.push(@style.StateFlags::none())
      self.paths.push("")
    }
    @html.HElement(tag, attrs, kids) => {
      let i = self.cursor.val
      self.cursor.val = i + 1
      self.elem_count = self.elem_count + 1
      let npath = if self.can_index && i < self.old_nodes.length() {
        self.old_nodes[i].path
      } else {
        path
      }
      let base_flags = match self.flags_map.get(npath) {
        Some(f) => f
        None => @style.StateFlags::none()
      }
      self.out_base_flags.push(base_flags)
      self.paths.push(npath)

      let mut reused_cs : @style.ComputedStyle? = None
      if !parent_changed && self.can_index &&
        i < self.old_base_arr.length() &&
        i < self.old_base_flags.length() {
        let pf = self.old_base_flags[i]
        if pf.hover == base_flags.hover &&
          pf.active == base_flags.active &&
          pf.focus == base_flags.focus &&
          pf.disabled == base_flags.disabled {
          reused_cs = Some(self.old_base_arr[i])
        }
      }

      let (cs, old_cs_opt, cs_changed) = match reused_cs {
        Some(old_cs) => (old_cs, Some(old_cs), false)
        None => {
          let disabled_attr = (match attrs.get("disabled") {
              Some(v) => v == "true" || v == "disabled"
              None => false
            }) ||
            (match attrs.get("aria-disabled") {
              Some(v) => v == "true"
              None => false
            })
          let flags : @style.StateFlags = {
            ..base_flags,
            disabled: base_flags.disabled || disabled_attr,
          }
          let new_cs = @style.resolve(
            elem_style_patch(tag, attrs),
            parent=parent_style,
            theme=self.theme,
            flags~,
          )
          let old_o : @style.ComputedStyle? = if self.can_index &&
            i < self.old_base_arr.length() {
            Some(self.old_base_arr[i])
          } else {
            match self.old_map {
              Some(om) => om.get(npath)
              None => None
            }
          }
          let chg = match old_o {
            Some(o) => o != new_cs
            None => true
          }
          (new_cs, old_o, chg)
        }
      }

      self.out_base.push(cs)
      match old_cs_opt {
        Some(o) =>
          if o != cs {
            self.changed.push((npath, o, cs))
            if !layout_style_eq(o, cs) {
              self.layout_changed = true
            }
          }
        None => self.layout_changed = true
      }
      if cs.animation.length() > 0 {
        self.anim_list.push((npath, cs))
      }

      for j = 0; j < kids.length(); j = j + 1 {
        let cp = if self.can_index {
          ""
        } else {
          npath + "_" + j.to_string()
        }
        self.run(kids[j], cs, cs_changed, cp)
      }
    }
  }
}

///|
/// Evaluates the root `Val`, runs transitions / keyframe animations against
/// the virtual clock and returns the render tree for a `w` x `h` viewport.
fn Session::compute_nodes(self : Session, w : Int32, h : Int32) -> Array[RNode] {
  let html = self.root_val.evaluate()
  let now = now_ms()
  let flags = self.current_flags()
  let prev_html = self.html.val
  let same_doc = self.nodes.val.length() > 0 && html.equal(prev_html)
  let same_flags = flags_map_eq(flags, self.last_flags.val)
  let inputs_same =
    same_doc &&
    same_flags &&
    self.laid_from_base.val &&
    w == self.laid_w.val &&
    h == self.laid_h.val &&
    scroll_map_eq(self.scroll.val, self.last_scroll.val)
  // Whole-layout reuse: when no animations are running, or when the virtual
  // clock has not advanced since the last compute (e.g. multiple `draw_region`
  // passes within one kit `render_frame`), transitions/keyframes sample to the
  // exact same values. Refresh handler closures and keep laid-out nodes.
  if inputs_same &&
    (
      (self.transitions.val.is_empty() && self.keyframes.val.is_empty() && !self.kf_active.val) ||
      now == self.prepared_clock_ms.val
    ) {
    let out = self.nodes.val.copy()
    sync_html_attrs(html, out, Ref(1))
    return out
  }

  self.html.val = html
  if !same_doc {
    self.canvas_sync_dirty.val = true
  }
  let root_sz_same = w == self.laid_w.val && h == self.laid_h.val
  let old_base_arr = self.base_arr.val
  let old_base_flags = self.base_flags_arr.val
  let old_nodes = self.nodes.val
  let can_index = same_doc && root_sz_same &&
    old_base_arr.length() == old_nodes.length() &&
    old_base_flags.length() == old_nodes.length()
  let mut old_elem_count = 0
  let lim0 = if old_base_arr.length() < old_nodes.length() {
    old_base_arr.length()
  } else {
    old_nodes.length()
  }
  for k = 1; k < lim0; k = k + 1 {
    if old_nodes[k].tag != "#text" {
      old_elem_count = old_elem_count + 1
    }
  }
  let old_map : Map[String, @style.ComputedStyle]? = if can_index {
    None
  } else {
    let m : Map[String, @style.ComputedStyle] = Map([])
    for k = 1; k < lim0; k = k + 1 {
      if old_nodes[k].tag != "#text" {
        m[old_nodes[k].path] = old_base_arr[k]
      }
    }
    Some(m)
  }
  let root_style = @style.resolve(
    @style.Style::new().flex_col().size(width=w.to_double(), height=h.to_double()),
    theme=self.theme,
  )
  let bctx = {
    theme: self.theme,
    flags_map: flags,
    can_index,
    old_nodes,
    old_base_arr,
    old_base_flags,
    old_map,
    out_base: [root_style],
    out_base_flags: [@style.StateFlags::none()],
    paths: [""],
    changed: [],
    anim_list: [],
    cursor: Ref(1),
    elem_count: 0,
    layout_changed: !root_sz_same,
  }
  // `nodes[0]` is the synthetic `"__root"` wrapper (`out_base[0]` placeholder);
  // `html` root maps to `nodes[1]` with `build_nodes` path `"n"`.
  bctx.run(html, root_style, !root_sz_same, "n")
  if bctx.elem_count != old_elem_count {
    bctx.layout_changed = true
  }
  self.base_arr.val = bctx.out_base
  self.base_flags_arr.val = bctx.out_base_flags

  let base_styles_map : Map[String, @style.ComputedStyle]? = if !self.transitions.val.is_empty() {
    Some(bctx.base_style_map())
  } else {
    None
  }

  let overrides : Map[String, @style.ComputedStyle] = Map([])
  // 1. advance running transitions onto target base styles, composed in order
  let next_t : Map[String, Array[ActiveTransition]] = Map([])
  match base_styles_map {
    Some(bm) =>
      for path, list in self.transitions.val {
        match bm.get(path) {
          Some(bcs) => {
            let mut acc = bcs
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
          None => ()
        }
      }
    None => ()
  }
  // 2. start transitions for elements whose base style changed. Each matching
  // declaration gets its own ActiveTransition; new declarations supersede
  // running ones on overlapping properties, and unrelated running transitions
  // keep going.
  for item in bctx.changed {
    let (path, old_cs, new_cs) = item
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
  // 3. keyframe animations declared on the element's base style.
  // Keep each `ak` in `self.keyframes.val` while its declaration is present,
  // even after playback finishes: fill-mode samples (and non-filling base
  // fallbacks) must not restart the clock on the next frame.
  let next_k : Map[String, ActiveKeyframes] = Map([])
  let mut any_kf_playing = false
  for item in bctx.anim_list {
    let (path, base_cs) = item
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
  self.transitions.val = next_t
  self.keyframes.val = next_k
  self.kf_active.val = any_kf_playing

  let base_geom_ok =
    self.laid_from_base.val &&
    old_nodes.length() > 0 &&
    w == self.laid_w.val &&
    h == self.laid_h.val &&
    (same_doc || html_shape_eq(html, prev_html)) &&
    !bctx.layout_changed
  let mut res_base_geom = true

  let overrides_paint_only = if overrides.is_empty() {
    true
  } else {
    let bm = match base_styles_map {
      Some(m) => m
      None => bctx.base_style_map()
    }
    overrides_layout_paint_only(overrides, bm)
  }

  let result : Array[RNode] = if base_geom_ok && overrides_paint_only {
    // Geometry (box positions/sizes and text `laid`) is unchanged: patch element
    // styles, scroll offsets and handler closures directly on laid-out nodes.
    let out = old_nodes.copy()
    patch_laid_nodes(
      html, out, Ref(1), overrides, bctx.out_base, self.scroll.val, flags,
    )
    out
  } else {
    let (n3, converged) = layout_html_iter(
      html, w, h, self.theme, flags, overrides, None, self.scroll.val,
    )
    // Only converged layouts without animation overrides are safe geometry
    // reuse anchors: starting again from empty wraps next time otherwise keeps
    // the canonical fixed point identical to an uncached layout.
    res_base_geom = overrides.is_empty() && converged
    self.canvas_sync_dirty.val = true
    n3
  }
  self.paint_scene_gen.val = self.paint_scene_gen.val + 1
  self.prepared_clock_ms.val = now
  self.laid_w.val = w
  self.laid_h.val = h
  self.last_flags.val = flags
  self.last_scroll.val = copy_scroll_map(self.scroll.val)
  self.laid_from_base.val = res_base_geom
  result
}

///|
/// Patches laid-out `RNode`s in pre-order (single walk aligned with `html`,
/// which `base_geom_ok` guarantees has the same node shape as `self.nodes`)
/// refreshing `attrs`, effective style, `flags` and scroll offsets while
/// keeping box geometry and `laid` text layouts. `base_arr` is parallel to
/// `out` by node index (element slots only read).
fn patch_laid_nodes(
  html : Html,
  out : Array[RNode],
  cursor : Ref[Int],
  overrides : Map[String, @style.ComputedStyle],
  base_arr : Array[@style.ComputedStyle],
  scroll_map : Map[String, (Double, Double)],
  flags : Map[String, @style.StateFlags],
) -> Unit {
  match html {
    @html.HNothing => ()
    @html.HFragment(kids) =>
      for kid in kids {
        patch_laid_nodes(
          kid, out, cursor, overrides, base_arr, scroll_map, flags,
        )
      }
    @html.HText(_) => {
      let i = cursor.val
      cursor.val = i + 1
      if i >= 0 && i < out.length() {
        let n = out[i]
        let sc = match scroll_map.get(n.path) {
          Some(s) => s
          None => (0.0, 0.0)
        }
        // `#text` `leaf_style` inherits `color` and `opacity` from its parent
        // (`n.parent < i` in pre-order so parent style is already patched).
        let pstyle = if n.parent >= 0 && n.parent.to_int() < i {
          out[n.parent.to_int()].style
        } else {
          n.style
        }
        let ts : @style.ComputedStyle = {
          ..n.style,
          color: pstyle.color,
          opacity: pstyle.opacity,
        }
        out[i] = { ..n, style: ts, scroll_x: sc.0, scroll_y: sc.1 }
      }
    }
    @html.HElement(_, attrs, kids) => {
      let i = cursor.val
      cursor.val = i + 1
      if i >= 0 && i < out.length() {
        let n = out[i]
        let sc = match scroll_map.get(n.path) {
          Some(s) => s
          None => (0.0, 0.0)
        }
        let bcs : @style.ComputedStyle = if i < base_arr.length() {
          base_arr[i]
        } else {
          n.style
        }
        let es = match overrides.get(n.path) {
          Some(o) => o
          None => bcs
        }
        let nf = elem_node_flags(attrs, n.path, flags)
        out[i] = { ..n, style: es, flags: nf, scroll_x: sc.0, scroll_y: sc.1, attrs }
      }
      for kid in kids {
        patch_laid_nodes(
          kid, out, cursor, overrides, base_arr, scroll_map, flags,
        )
      }
    }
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
  if self.canvas_sync_dirty.val {
    session_canvas_sync(self.canvas_sid, nodes)
    self.canvas_sync_dirty.val = false
  }
  self.prepare_islands(w, h)
  nodes
}

///|
fn Session::paint_children_list(
  self : Session,
  nodes : Array[RNode],
) -> Array[Array[Int32]] {
  let gen = self.paint_scene_gen.val
  match self.children_cache.val {
    Some((g, ch)) if g == gen => ch
    _ => {
      let ch = build_paint_children(nodes)
      self.children_cache.val = Some((gen, ch))
      ch
    }
  }
}

fn Session::paint_bounds_cached(
  self : Session,
  nodes : Array[RNode],
  children : Array[Array[Int32]],
) -> PaintBounds {
  let gen = self.paint_scene_gen.val
  match self.pb_cache.val {
    Some((g, pb)) if g == gen => pb
    _ => {
      let pb = compute_paint_bounds(nodes, children)
      self.pb_cache.val = Some((gen, pb))
      pb
    }
  }
}

///|
fn Session::hit_idx(self : Session, x : Double, y : Double) -> Int32 {
  let nodes = self.nodes.val
  if nodes.length() == 0 {
    return 0
  }
  let ch = self.paint_children_list(nodes)
  let pb = self.paint_bounds_cached(nodes, ch)
  hit_test(nodes, x, y, kids_map=ch, pbounds=pb)
}

fn Session::paint_prepared(
  self : Session,
  raster : @kit.Raster,
  nodes : Array[RNode],
  w : Int32,
  h : Int32,
  paint_clip? : (Int32, Int32, Int32, Int32),
) -> Unit {
  push_island_paint_context(self.island.val)
  defer pop_island_paint_context()
  let ch = self.paint_children_list(nodes)
  let pb = self.paint_bounds_cached(nodes, ch)
  paint_nodes(raster, nodes, w, h, self.theme, ch, pb, paint_clip?)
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
  self.record_window_paint(nodes, w, h)
}


///|
/// Visual margin around a node's border box (shadows, filter blur, transforms,
/// safety padding) used when computing damage rectangles.
fn node_dmg_margin(cs : @style.ComputedStyle) -> Double {
  let bd_pad = if cs.backdrop.length() > 0 { filter_pad(cs.backdrop) } else { 0.0 }
  let mut m = 32.0 + filter_pad(cs.filter) + bd_pad
  for sh in cs.shadow {
    if !sh.inset {
      let sm = sh.x.abs() + sh.y.abs() + sh.spread.abs() + sh.blur + 8.0
      if sm > m {
        m = sm
      }
    }
  }
  m
}

///|
/// Bottom-up painted-subtree bounds (`[minx, miny, maxx, maxy]` per node index)
/// including each node's paint margin. Assumes pre-order `parent < i`.
fn subtree_dmg_bounds(nodes : Array[RNode]) -> FixedArray[Double] {
  let n = nodes.length()
  let bb : FixedArray[Double] = FixedArray::make(n * 4, 0.0)
  for i = 0; i < n; i = i + 1 {
    let nd = nodes[i]
    let m = node_dmg_margin(nd.style) +
      (if nd.style.transform.is_empty() { 0.0 } else { (nd.w.abs() + nd.h.abs()) * 0.5 + 16.0 })
    let x0 = nd.x - m
    let y0 = nd.y - m
    let x1 = nd.x + nd.w + m
    let y1 = nd.y + nd.h + m
    let o = i * 4
    bb[o] = x0
    bb[o + 1] = y0
    bb[o + 2] = x1
    bb[o + 3] = y1
  }
  let mut i = n - 1
  while i >= 1 {
    let p = nodes[i].parent.to_int()
    if p >= 0 && p < i {
      let io = i * 4
      let po = p * 4
      if bb[io] < bb[po] {
        bb[po] = bb[io]
      }
      if bb[io + 1] < bb[po + 1] {
        bb[po + 1] = bb[io + 1]
      }
      if bb[io + 2] > bb[po + 2] {
        bb[po + 2] = bb[io + 2]
      }
      if bb[io + 3] > bb[po + 3] {
        bb[po + 3] = bb[io + 3]
      }
    }
    i -= 1
  }
  bb
}

///|
/// Absolute (generously padded) pixel crop and bytes of each native control
/// overlay, for exact overlay-change detection between window paints.
fn session_overlay_snapshot(
  island : InputIsland?,
  nodes : Array[RNode],
) -> Map[String, (Int32, Int32, Int32, Int32, Bytes)] {
  let out : Map[String, (Int32, Int32, Int32, Int32, Bytes)] = Map([])
  match island {
    Some(st) =>
      if st.overlays.length() > 0 {
        for i = 0; i < nodes.length(); i = i + 1 {
          if nodes[i].tag == "input" || nodes[i].tag == "textarea" || nodes[i].tag == "select" {
            let n = nodes[i]
            match st.overlays.get(n.id) {
              Some(img) =>
                out[n.id] = (
                  fx_floor_int(n.x - img.dx) - 16,
                  fx_floor_int(n.y - img.dy) - 16,
                  img.w + 32,
                  img.h + 32,
                  img.pixels,
                )
              None => ()
            }
          }
        }
      }
    None => ()
  }
  out
}

///|
/// Merges two rectangles into their bounding rectangle.
fn union_rect4(
  a : (Int32, Int32, Int32, Int32),
  b : (Int32, Int32, Int32, Int32),
) -> (Int32, Int32, Int32, Int32) {
  let x0 = if a.0 < b.0 { a.0 } else { b.0 }
  let y0 = if a.1 < b.1 { a.1 } else { b.1 }
  let x1 = if a.0 + a.2 > b.0 + b.2 { a.0 + a.2 } else { b.0 + b.2 }
  let y1 = if a.1 + a.3 > b.1 + b.3 { a.1 + a.3 } else { b.1 + b.3 }
  (x0, y0, x1 - x0, y1 - y0)
}

///|
/// True when two rectangles overlap or are within `gap` pixels of each other.
fn rects_near(a : (Int32, Int32, Int32, Int32), b : (Int32, Int32, Int32, Int32), gap : Int32) -> Bool {
  a.0 <= b.0 + b.2 + gap &&
  b.0 <= a.0 + a.2 + gap &&
  a.1 <= b.1 + b.3 + gap &&
  b.1 <= a.1 + a.3 + gap
}

///|
fn Session::cur_subtree_dmg_bb(
  self : Session,
  nodes : Array[RNode],
) -> FixedArray[Double] {
  let gen = self.paint_scene_gen.val
  match self.cur_dmg_bb_cache.val {
    Some((g, bb)) if g == gen && bb.length() == nodes.length() * 4 => bb
    _ => {
      let bb = subtree_dmg_bounds(nodes)
      self.cur_dmg_bb_cache.val = Some((gen, bb))
      bb
    }
  }
}

fn Session::record_window_paint(
  self : Session,
  nodes : Array[RNode],
  w : Int32,
  h : Int32,
) -> Unit {
  self.win_nodes.val = Some(nodes)
  self.win_nodes_gen.val = self.paint_scene_gen.val
  let need_bb = match self.win_dmg_bb_cache.val {
    Some((g, bb)) if g == self.paint_scene_gen.val && bb.length() == nodes.length() * 4 => false
    _ => true
  }
  if need_bb {
    self.win_dmg_bb_cache.val = Some((self.paint_scene_gen.val, subtree_dmg_bounds(nodes)))
  }
  self.win_pw.val = w
  self.win_ph.val = h
  self.win_overlay_gen.val = match self.island.val {
    Some(st) => st.overlay_gen
    None => -1
  }
  self.win_canvas_epoch.val = g_canvas_epoch.val
  self.win_overlays.val = session_overlay_snapshot(self.island.val, nodes)
  let revs : Map[String, Int] = Map([])
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].tag == "canvas" {
      match g_canvas_rev.get(nodes[i].id) {
        Some(rv) => revs[nodes[i].id] = rv
        None => ()
      }
    }
  }
  self.win_canvas_rev.val = revs
  self.win_popups.val = match self.island.val {
    Some(st) => st.popups.length() > 0
    None => false
  }
}



///|
/// Merges `r` into the small cluster list (up to `max_k` rects). Clusters that
/// overlap or come within `pad` pixels of each other are merged so kit's
/// `render_frame` (which invokes `draw` once per queued dirty rect) gets a few
/// disjoint tight rects instead of one huge bounding box spanning disjoint
/// dirty rows. Returns `false` when damage should fall back to full invalidate.
fn add_damage_cluster(
  clusters : Array[(Int32, Int32, Int32, Int32)],
  r : (Int32, Int32, Int32, Int32),
  max_k : Int,
  pad : Int32,
) -> Bool {
  if r.2 <= 0 || r.3 <= 0 {
    return true
  }
  let mut cur = r
  let mut i = 0
  while i < clusters.length() {
    let c = clusters[i]
    // Merge if overlapping or separated by less than `pad` px.
    if rects_near(cur, c, pad) {
      cur = union_rect4(cur, c)
      let _ = clusters.remove(i)
      i = 0
    } else {
      i = i + 1
    }
  }
  if clusters.length() < max_k {
    clusters.push(cur)
    return true
  }
  // Full: merge into cluster with smallest area increase (or overlapping one).
  let mut best = 0
  let mut best_inc : Double = -1.0
  for k = 0; k < clusters.length(); k = k + 1 {
    let u = union_rect4(clusters[k], cur)
    let inc = u.2.to_double() * u.3.to_double() -
      clusters[k].2.to_double() * clusters[k].3.to_double()
    if best_inc < 0.0 || inc < best_inc {
      best_inc = inc
      best = k
    }
  }
  clusters[best] = union_rect4(clusters[best], cur)
  true
}

///|
/// O(1) proof that `window_damage_rect_list` would find zero damage since the
/// last window paint: layout/patch scene generation (`paint_scene_gen`),
/// native overlay generation (`overlay_gen`), and canvas revision epoch
/// (`g_canvas_epoch`) all match what was recorded at the last window paint,
/// viewport size matches, and no native popups are open now or at that paint.
/// Early-return `compute_nodes` passes keep geometry, styles and scroll equal,
/// so equal `paint_scene_gen` guarantees an empty per-node diff.
fn Session::window_damage_unchanged_fast(
  self : Session,
  cur : Array[RNode],
  w : Int32,
  h : Int32,
) -> Bool {
  let prev = match self.win_nodes.val {
    Some(p) => p
    None => return false
  }
  if self.win_pw.val != w || self.win_ph.val != h || prev.length() != cur.length() || cur.length() == 0 {
    return false
  }
  if self.win_popups.val {
    return false
  }
  match self.island.val {
    Some(st) if st.popups.length() > 0 => return false
    _ => ()
  }
  self.paint_scene_gen.val == self.win_nodes_gen.val &&
  self.win_canvas_epoch.val == g_canvas_epoch.val &&
  self.win_overlay_gen.val == (match self.island.val {
    Some(st) => st.overlay_gen
    None => -1
  })
}

///|
/// Computes visual damage since the last window paint as `None` for full-frame
/// repaint (first paint, node count change, resize, popups, or >50% damage
/// union), `Some([])` when nothing changed, or `Some(rects)` with 1..6 disjoint
/// tight rects. Pushing a few disjoint rects to kit lets `draw_region` paint only
/// those small clips while kit still presents only their bounding union.
fn Session::window_damage_rect_list(
  self : Session,
  cur : Array[RNode],
  cur_ov : Map[String, (Int32, Int32, Int32, Int32, Bytes)],
  w : Int32,
  h : Int32,
) -> Array[(Int32, Int32, Int32, Int32)]? {
  let prev = match self.win_nodes.val {
    Some(p) => p
    None => return None
  }
  if self.win_pw.val != w || self.win_ph.val != h || prev.length() != cur.length() || cur.length() == 0 {
    return None
  }
  let has_popups = match self.island.val {
    Some(st) => st.popups.length() > 0
    None => false
  }
  if has_popups || self.win_popups.val {
    return None
  }
  if self.window_damage_unchanged_fast(cur, w, h) {
    return Some([])
  }
  let prev_bb = match self.win_dmg_bb_cache.val {
    Some((g, bb)) if bb.length() == prev.length() * 4 && g == self.win_nodes_gen.val => bb
    _ => subtree_dmg_bounds(prev)
  }
  let cur_bb = self.cur_subtree_dmg_bb(cur)
  let prev_ov = self.win_overlays.val
  let n = cur.length()
  let raw : Array[(Int32, Int32, Int32, Int32)] = []
  let win_wd = w.to_double()
  let win_ht = h.to_double()

  let add_box = fn(x0 : Double, y0 : Double, x1 : Double, y1 : Double) {
    if x1 > x0 && y1 > y0 {
      let cx0 = if x0 < 0.0 { 0.0 } else { x0 }
      let cy0 = if y0 < 0.0 { 0.0 } else { y0 }
      let cx1 = if x1 > win_wd { win_wd } else { x1 }
      let cy1 = if y1 > win_ht { win_ht } else { y1 }
      if cx1 > cx0 && cy1 > cy0 {
        raw.push((fx_floor_int(cx0), fx_floor_int(cy0), fx_ceil_int(cx1) - fx_floor_int(cx0), fx_ceil_int(cy1) - fx_floor_int(cy0)))
      }
    }
  }

  for i = 0; i < n; i = i + 1 {
    if prev[i].x != cur[i].x ||
      prev[i].y != cur[i].y ||
      prev[i].w != cur[i].w ||
      prev[i].h != cur[i].h ||
      prev[i].parent != cur[i].parent ||
      prev[i].scroll_x != cur[i].scroll_x ||
      prev[i].scroll_y != cur[i].scroll_y ||
      prev[i].tag != cur[i].tag ||
      prev[i].id != cur[i].id ||
      prev[i].text != cur[i].text ||
      prev[i].style != cur[i].style ||
      !attrs_geom_eq(prev[i].attrs, cur[i].attrs) {
      let co = i * 4
      let x0 = if cur_bb[co] < prev_bb[co] { cur_bb[co] } else { prev_bb[co] }
      let y0 = if cur_bb[co + 1] < prev_bb[co + 1] { cur_bb[co + 1] } else { prev_bb[co + 1] }
      let x1 = if cur_bb[co + 2] > prev_bb[co + 2] { cur_bb[co + 2] } else { prev_bb[co + 2] }
      let y1 = if cur_bb[co + 3] > prev_bb[co + 3] { cur_bb[co + 3] } else { prev_bb[co + 3] }
      add_box(x0, y0, x1, y1)
    } else if cur[i].tag == "input" || cur[i].tag == "textarea" || cur[i].tag == "select" {
      if prev_ov.get(cur[i].id) != cur_ov.get(cur[i].id) {
        let co = i * 4
        add_box(cur_bb[co], cur_bb[co + 1], cur_bb[co + 2], cur_bb[co + 3])
      }
    }
  }
  for i = 1; i < n; i = i + 1 {
    if cur[i].tag == "canvas" {
      let b_id = cur[i].id
      let rev_same = match g_canvas_rev.get(b_id) {
        Some(rv) =>
          match self.win_canvas_rev.val.get(b_id) {
            Some(prv) => rv == prv
            None => false
          }
        None => true
      }
      if !rev_same {
        let co = i * 4
        add_box(cur_bb[co], cur_bb[co + 1], cur_bb[co + 2], cur_bb[co + 3])
      }
    }
  }
  for k, r in prev_ov {
    if !cur_ov.contains(k) {
      add_box(r.0.to_double(), r.1.to_double(), (r.0 + r.2).to_double(), (r.1 + r.3).to_double())
    }
  }

  if raw.length() == 0 {
    return Some([])
  }
  if raw.length() > 400 {
    return None
  }

  let win_area = win_wd * win_ht
  let max_area = win_area * 0.5
  // Collect backdrop rects once (usually empty on non-blur screens).
  let bd_rects : Array[(Int32, Int32, Int32, Int32)] = []
  for i = 0; i < n; i = i + 1 {
    if cur[i].style.backdrop.length() > 0 {
      let bp = filter_pad(cur[i].style.backdrop) + 16.0
      let x0 = fx_floor_int(cur[i].x - bp)
      let y0 = fx_floor_int(cur[i].y - bp)
      let x1 = fx_ceil_int(cur[i].x + cur[i].w + bp)
      let y1 = fx_ceil_int(cur[i].y + cur[i].h + bp)
      bd_rects.push((x0, y0, x1 - x0, y1 - y0))
    }
  }

  let clusters : Array[(Int32, Int32, Int32, Int32)] = []
  for r in raw {
    if !add_damage_cluster(clusters, r, 6, 8) {
      return None
    }
  }

  // Expand each cluster over intersecting backdrop blur rects (fixpoint <= 4).
  // Kit's `bk_ctx_dirty_rect` merges overlapping rects at queue time anyway.
  let out : Array[(Int32, Int32, Int32, Int32)] = []
  for c0 in clusters {
    let mut c = c0
    if bd_rects.length() > 0 {
      let mut pass = 0
      let mut grew = true
      while pass < 4 && grew {
        pass = pass + 1
        grew = false
        for bd in bd_rects {
          if c.0 + c.2 > bd.0 && c.0 < bd.0 + bd.2 &&
            c.1 + c.3 > bd.1 && c.1 < bd.1 + bd.3 {
            let u = union_rect4(c, bd)
            if u != c {
              if u.2.to_double() * u.3.to_double() > max_area {
                return None
              }
              c = u
              grew = true
            }
          }
        }
      }
    }
    if c.2 > 0 && c.3 > 0 {
      if c.2.to_double() * c.3.to_double() > max_area {
        return None
      }
      out.push(c)
    }
  }
  if out.length() == 0 {
    return Some([])
  }
  if out.length() == 1 {
    return Some(out)
  }
  // If the union of the rects is small anyway, or many clusters exceed kit's
  // comfort budget, keep them disjoint (kit merges overlapping ones itself).
  Some(out)
}

///|
/// Queues precise kit damage computed from `nodes` (up to 6 disjoint tight
/// rects, or nothing when unchanged, or full invalidate for `None`). Inside a
/// `WindowHost` custom event these requests are staged and reconciled into
/// kit's dirty list at event end; outside an event kit merges overlapping rects
/// and collapses to one bbox beyond `BK_MAX_DIRTY` (24).
fn Session::queue_window_damage(self : Session, nodes : Array[RNode]) -> Unit {
  if self.freed {
    return
  }
  let c = match self.win_custom.val {
    Some(cc) => cc
    None => return
  }
  let w = self.width.val
  let h = self.height.val
  if self.window_damage_unchanged_fast(nodes, w, h) {
    return
  }
  let cur_ov = session_overlay_snapshot(self.island.val, nodes)
  match self.window_damage_rect_list(nodes, cur_ov, w, h) {
    None => ui_win_invalidate_ffi(c.raw())
    Some(rs) =>
      for r in rs {
        if r.2 > 0 && r.3 > 0 {
          if ui_custom_dirty_rect_ffi(c.raw(), r.0, r.1, r.2, r.3) == 0 {
            ui_win_invalidate_ffi(c.raw())
            break
          }
        }
      }
  }
}

/// Queues precise kit damage for visual changes since the last window paint
/// (instead of invalidating the whole custom widget), or nothing when the
/// rendered scene did not change. Call outside `BK_render` (events/timers).
fn Session::mark_window_repaint(self : Session) -> Unit {
  if self.freed {
    return
  }
  let w = self.width.val
  let h = self.height.val
  let nodes = self.compute_and_prepare(w, h)
  self.queue_window_damage(nodes)
}

/// Event-path variant for `WindowHost`: `handle_custom_event` branches all end
/// with `Session::flush()`, which already ran `compute_and_prepare` on the final
/// post-event state. Reusing `self.nodes.val` avoids recomputing layout and
/// native island preparation a second time for the same event.
fn Session::mark_window_repaint_after_flush(self : Session) -> Unit {
  if self.freed {
    return
  }
  let nodes = if self.nodes.val.length() > 0 {
    self.nodes.val
  } else {
    self.compute_and_prepare(self.width.val, self.height.val)
  }
  self.queue_window_damage(nodes)
}

///|
/// Window `draw` callback entry: paints all of kit's current draw clip (which
/// kit already cleared for this damage region). Main-raster pixel writes,
/// subtree culling and rounded-clip child layers are restricted to `kit_clip`;
/// effect layers/backdrops compute their sampled neighborhoods while leaving
/// pixels outside `kit_clip` untouched on the persistent window raster.
fn Session::render_window_draw(
  self : Session,
  raster : @kit.Raster,
  w : Int32,
  h : Int32,
  kit_clip : (Int32, Int32, Int32, Int32)?,
) -> Unit {
  let size_changed = self.width.val != w || self.height.val != h
  self.width.val = w
  self.height.val = h
  if size_changed {
    let _ = emit_resize(w.to_double(), h.to_double())
  }
  let nodes = self.compute_and_prepare(w, h)
  if size_changed {
    self.paint_prepared(raster, nodes, w, h)
  } else {
    self.paint_prepared(raster, nodes, w, h, paint_clip?=kit_clip)
  }
  self.record_window_paint(nodes, w, h)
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
  let idx = self.hit_idx(x, y)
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
  let idx = self.hit_idx(x, y)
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
fn key_spec_matches(spec : String, name : String) -> Bool {
  name.length() > 0 && spec.contains("\n" + name + "\n")
}

///|
fn key_default_prevented(
  nodes : Array[RNode],
  idx : Int32,
  k : @common.Keyboard,
  keysym : String,
) -> Bool {
  let mut i = idx
  while i >= 0 && i < nodes.length() {
    let n = nodes[i]
    match n.attrs.get("prevent_key_default") {
      Some(spec) =>
        if spec != "" {
          let kk = k.key()
          if key_spec_matches(spec, kk) || key_spec_matches(spec, keysym) {
            return true
          }
          if (kk == "Enter" || keysym == "Enter") && key_spec_matches(spec, "Return") {
            return true
          }
          if (kk == "Return" || keysym == "Return") && key_spec_matches(spec, "Enter") {
            return true
          }
        }
      None => ()
    }
    let stop = match n.attrs.get("stop_propagation") {
      Some(v) => v == "true"
      None => false
    }
    if stop {
      break
    }
    i = n.parent
  }
  false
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
        Some(st) => {
          st.render_dirty.val = true
          ignore(st.host.press(x.to_int(), y.to_int(), mods=@kit.MOD_BUTTON1))
        }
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
      Some(st) => {
        st.render_dirty.val = true
        ignore(st.host.press(x.to_int(), y.to_int(), mods=@kit.MOD_BUTTON1))
      }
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
              st.render_dirty.val = true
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
      Some(st) => {
        st.render_dirty.val = true
        ignore(st.host.release(x.to_int(), y.to_int(), mods=@kit.MOD_BUTTON1))
      }
      None => ()
    }
  } else if was_pressed && self.path_is_island(press_path) {
    match self.island.val {
      Some(st) => {
        st.render_dirty.val = true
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
          st.render_dirty.val = true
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
fn Session::focus_index_set(self : Session, idx : Int32) -> Bool {
  let nodes = self.nodes.val
  if idx <= 0 || idx >= nodes.length() || disabled_in_chain(nodes, idx) {
    return false
  }
  let target = Some(nodes[idx].path)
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
/// Moves focus to the element with HTML `id` (`focus`/`blur` boundary events
/// fire as for a pointer click). Returns `false` when no element has `id` or the
/// element is disabled.
pub fn Session::focus_id(self : Session, id : String) -> Bool {
  let nodes = self.nodes.val
  let mut found = -1
  for i = 1; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id && nodes[i].tag != "#text" {
      found = i
      break
    }
  }
  if found < 0 {
    return false
  }
  self.focus_index_set(found)
}

///|
/// Removes focus from the currently focused element (sets the DOM focus path
/// to `None`, releases native input-island text focus and dispatches `blur`).
/// Unlike focusing another widget to steal focus away, no other element gains
/// a focus ring. Safe to call when nothing is focused. Borrowed session state
/// is updated in place; no handles are transferred.
///
/// ```mbt nocheck
/// s.blur()
/// assert_false(s.text_input_focused())
/// ```
pub fn Session::blur(self : Session) -> Unit {
  let old = self.focus_path.val
  if old is Some(_) {
    self.focus_path.val = None
    ignore(self.focus_boundary(old, None))
  }
  ignore(self.sync_island_focus())
  ignore(self.drain_island_events())
  self.flush()
}

///|
/// Moves focus to the next (or previous when `backwards=true`) focusable
/// element in document order, wrapping around and skipping text nodes,
/// disabled elements, zero-size elements and elements with `tabindex="-1"`.
/// Returns `true` when a target was focused. Borrowed session state is updated
/// in place; no handles are transferred.
///
/// Call this from a `Tab` key handler to implement standard keyboard Tab
/// traversal. It is explicit rather than automatic so apps that use `Tab` as
/// their own shortcut (editors, spreadsheets, launchers) are not broken.
///
/// ```mbt nocheck
/// if k.key() == "Tab" {
///   let _ = s.focus_next(backwards=k.shift_key())
/// }
/// ```
pub fn Session::focus_next(self : Session, backwards? : Bool) -> Bool {
  self.flush()
  let nodes = self.nodes.val
  let n = nodes.length()
  if n <= 1 {
    return false
  }
  let back = backwards.unwrap_or(false)
  let cur = node_index_of_path(nodes, self.focus_path.val)
  let mut steps = 0
  let mut i = cur
  while steps < n {
    steps = steps + 1
    if back {
      i = if i <= 0 { n - 1 } else { i - 1 }
    } else {
      i = if i + 1 >= n { 1 } else { i + 1 }
    }
    if i <= 0 {
      continue
    }
    let nd = nodes[i]
    if nd.tag == "#text" || !nd.focusable || nd.flags.disabled {
      continue
    }
    let skip_tab = match nd.attrs.get("tabindex") {
      Some(tv) => tv == "-1"
      None => false
    }
    if skip_tab || nd.w <= 0.0 || nd.h <= 0.0 || disabled_in_chain(nodes, i) {
      continue
    }
    return self.focus_index_set(i)
  }
  false
}

///|
/// Synthesises a click on the currently focused element if that element itself
/// has a `click` handler (and is not disabled). Returns `true` when a click was
/// dispatched. Borrowed session state is read synchronously; no handles are
/// transferred. Use with `focus_next` so Enter/Space can activate the focused
/// button or clickable row without maintaining an id-prefix list.
///
/// ```mbt nocheck
/// let _ = s.focus_id("save-btn")
/// let activated = s.click_focused()
/// ```
pub fn Session::click_focused(self : Session) -> Bool {
  let nodes = self.nodes.val
  match self.focus_path.val {
    Some(p) => {
      let idx = node_index_of_path(nodes, Some(p))
      if idx <= 0 || disabled_in_chain(nodes, idx) {
        return false
      }
      let n = nodes[idx]
      if !n.attrs.has_handler("click") {
        return false
      }
      let mx = n.x + n.w * 0.5
      let my = n.y + n.h * 0.5
      let any = self.dispatch_to_path(n.path, "click", MouseData(mouse_at(mx, my)))
      self.flush()
      any
    }
    None => false
  }
}

///|
/// Synthesises a pointer move at `(x, y)`: updates the hover flag, dispatches
/// `mousemove` / `pointermove` / `mouse_move`, and notifies `on_mouse_move`
/// subscriptions. Recomputes layout/prepared overlays only when one of those
/// handlers/subscriptions/boundary events ran, hover path changed, or native
/// island work is pending; pure same-node moves with no handlers skip `flush`.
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
    Some(st) => {
      if st.control_count() > 0 {
        let hk = match self.island_key_at_index(hit_idx) {
          Some(k) => k
          None => ""
        }
        if self.pressed.val is Some(_) || hk != st.hover_key {
          st.render_dirty.val = true
          st.hover_key = hk
        }
        if self.island_has_popup() {
          ignore(st.host.motion(x.to_int(), y.to_int(), mods~))
        } else {
          match self.island_host_point(hit_idx, x, y) {
            Some(pt) => ignore(st.host.motion(pt.0, pt.1, mods~))
            None => ignore(st.host.motion(0 - 10000, 0 - 10000, mods~))
          }
        }
      }
    }
    None => ()
  }
  let native_events = self.drain_island_events()
  let mut ev_gen = self.paint_scene_gen.val
  let mut ev_idx = hit_idx
  let a = self.dispatch_from(ev_idx, "mousemove", MouseData(m))
  if self.paint_scene_gen.val != ev_gen {
    ev_gen = self.paint_scene_gen.val
    ev_idx = self.hit_idx(x, y)
  }
  let pm = self.dispatch_from(ev_idx, "pointermove", MouseData(m))
  if self.paint_scene_gen.val != ev_gen {
    ev_gen = self.paint_scene_gen.val
    ev_idx = self.hit_idx(x, y)
  }
  let b = self.dispatch_from(ev_idx, "mouse_move", MouseData(m))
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
  let island_touched = match self.island.val {
    Some(st) => st.render_dirty.val || st.host.needs_render()
    None => false
  }
  let changed = a || pm || b || cap || sub_fired || boundary || native_events || hover_changed
  // No handler, subscription, boundary event, native island effect or hover
  // path change and no island render work pending: `compute_nodes` would
  // early-return unchanged nodes, so skip the full flush/prepare pass
  // (high-frequency pointer moves within one element often hit this case).
  if changed || island_touched {
    self.flush()
  }
  changed
}

///|
/// Synthesises a key event on the focused node (falling back to node index 1
/// when nothing has focus and a stale focus path is ignored): dispatches
/// `keydown` and, when text was typed,
/// `input`; then notifies `on_key_down` subscriptions. Keys listed in
/// `Attrs::prevent_key_default` on the focused node or its ancestors skip the
/// native widget / default text insertion step while still dispatching DOM
/// `keydown` and notifying `on_key_down` subscriptions. If native Escape
/// (`TE_CANCEL`) dropped kit focus on an earlier key, later keys do not
/// resurrect native focus or insert text into that control; explicit `focus_id`
/// or a pointer press focuses it again as usual. Return (`TE_CONFIRM`) keeps
/// focus so editing continues after submit as before.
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
  // and emits `input` events through the native change callback. Keys listed in
  // `prevent_key_default` on the focused node or its ancestors skip only this
  // default native/text insertion step, never DOM keydown or subscriptions.
  let pidx = if self.focus_path.val is None && self.nodes.val.length() > 1 {
    1
  } else {
    self.focus_index()
  }
  let prevent_native = key_default_prevented(self.nodes.val, pidx, k, keysym)
  let mut native = false
  let mut native_events = false
  match self.desired_focus_key() {
    Some(key) => {
      // Native Escape (`TE_CANCEL`) releases kit focus without emitting a
      // change; `esc_blur_key` marks that input so subsequent keys do not
      // resurrect native focus or inject text into it. Return (`TE_CONFIRM`)
      // intentionally does not set it so editing continues after submit.
      // DOM `keydown` and `emit_key_down` always fire; `focus_path` is not
      // mutated here. Explicit `focus_id`/clicks focus native controls through
      // `sync_island_focus`, which clears `esc_blur_key`.
      let skip_native = match self.island.val {
        Some(st) => st.esc_blur_key == Some(key) && st.host.focused() is None
        None => false
      }
      if !skip_native {
        let focus_sync = self.sync_island_focus()
        let allow = !prevent_native && (!self.island_focus_read_only() ||
          readonly_key_allowed(text, keysym, mods))
        match self.island.val {
          Some(st) =>
            if allow {
              st.render_dirty.val = true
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
        match self.island.val {
          Some(st) =>
            match st.controls.get(key) {
              Some(c) =>
                if is_text_like(c.kind) {
                  let is_esc = keysym == "Escape" || keysym == "Esc"
                  st.esc_blur_key = if is_esc && st.host.focused() is None { Some(key) } else { None }
                } else {
                  st.esc_blur_key = None
                }
              None => st.esc_blur_key = None
            }
          None => ()
        }
      }
    }
    None => {
      if !prevent_native && text.length() > 0 && pidx > 0 {
        native = self.dispatch_from(pidx, "input", TextData(text))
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
  let children = self.paint_children_list(nodes)
  let mut idx = self.hit_idx(x, y)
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
        st.render_dirty.val = true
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
/// to its content extent) and repaints. When the clamped target already equals
/// the laid-out scroll offset, returns `true` without an extra layout/paint.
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
  if n.scroll_x == x && n.scroll_y == y {
    self.scroll.val[n.path] = (x, y)
    return true
  }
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
        session.flush()
      }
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
    _ => session.flush()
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
/// 1s per wake so resuming from a long stall does not burst catch-up ticks) and
/// returns the number of runtime jobs drained. Never call from inside `draw`.
fn pump_window_clock(last_wall : Ref[Int32]) -> Int32 {
  let now_w = window_clock_ms_ffi()
  let dt = now_w - last_wall.val
  last_wall.val = now_w
  if dt > 0 {
    let step = if dt > 1000 { 1000 } else { dt }
    tick(step)
  } else {
    drain()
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

