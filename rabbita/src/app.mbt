// `App`, `elmish` and headless/windowed sessions.

///|
/// An application: a reusable mount specification wrapping a thunk that returns
/// the root `Val[Html]` (plus mount cleanup hooks). `App` itself is not a window
/// or a mounted view: the thunk is called once per mount (in `mount_headless`,
/// `mount_window` or `run`), and state helpers called inside it create fresh
/// cells at that moment, so one `App` value can be mounted more than once.
///
/// Construct with `App::new`, `new`, or the TEA helper `elmish`. Choose a host:
/// - `run` (or `mount` / `hydrate`): blocking native window loop (`@kit.run_event_loop()`),
///   owning and freeing its internal `WindowHost` automatically.
/// - `run_cli` (defined in `cli.mbt`): synchronous CLI entry point handling
///   `--size WxH`, `--screenshot FILE`, `--storyboard DIR` and `--frames DIR`,
///   falling back to `run` when none of those flags is given.
/// - `mount_window`: non-blocking native window returning `WindowHost?` for a
///   custom or external main-thread event loop. The `WindowHost` owns its
///   `Session` (`host.session()` is borrowed — never `free()` it directly).
/// - `mount_headless`: offscreen `Session` for tests and screenshots; the caller
///   drives input and `tick(ms)` and must call `session.free()` when done.
///
/// For `moonbitlang/core/async` coroutine IO (HTTP, sockets, files) alongside a
/// native window, use `justjavac/bui-rabbita/async_window`'s `run_window` instead of
/// `run`, which owns and blocks inside the default native event loop.
///
/// ```mbt nocheck
/// enum Msg {
///   Inc
/// }
///
/// fn counter() -> App {
///   elmish(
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
/// Creates an `App` from a root view thunk `view : () -> Val[Html]`.
///
/// The thunk is called once per mount (when `mount_headless`, `mount_window` or
/// `run` runs), not when `App::new` is called. Put `create_state`,
/// `create_pure_state` or `create_variable` calls inside `view` so each mount
/// gets its own state cells; create static trees with `Val::constant`.
///
/// Ownership note: `App::new` registers no mount cleanup hooks. `Session::free`
/// only disposes state cells whose mount registered hooks (such as `elmish`).
/// If `view` calls `create_state(..., subscriptions=...)` directly, those cells'
/// `@sub` listeners are not unloaded by `session.free()` alone — prefer `elmish`
/// for subscription-owning TEA apps, and call `reset_runtime()` between isolated
/// headless tests to clear global timers, listeners and the virtual clock.
///
/// Example:
/// ```mbt nocheck
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div(id="hello", "Hello, bui"))
/// })
/// let s : Session = app.mount_headless(width=240, height=80)
/// ignore(s.has_text("Hello, bui")) // true
/// s.free()
/// reset_runtime()
/// ```
pub fn App::new(view : () -> Val[Html]) -> App {
  { mount: fn() -> (Val[Html], Array[() -> Unit]) { (view(), []) }, }
}

///|
/// Top-level constructor equivalent to `App::new(view)` (Rabbita parity:
/// `@ui.new(view)` from user packages, `new(view)` inside `@ui`). The `view`
/// thunk is called once per mount; see `App::new` for state-cell and cleanup
/// ownership rules.
pub fn new(view : () -> Val[Html]) -> App {
  App::new(view)
}

///|
/// Elmish-style TEA app: one state cell holding `model`, rendered by
/// `view(model, emit)` and transitioned by `update(model, msg, emit) -> (model, cmd)`.
///
/// - `model~` is the initial model; `Model` must implement `Eq`, which the root
///   `Val` uses to skip `view` re-evaluation when the model compares equal.
/// - `view~` receives the current model and a `Emit[Msg]` message emitter and
///   returns an `Html` tree.
/// - `update~` returns `(next_model, cmd)`. Messages emitted through `emit` are
///   enqueued and applied in FIFO order during `drain()` (run after DOM/native
///   handlers, inside `emit_key_down`, inside `tick`, etc.).
/// - `subscriptions?` (`(Model, Emit[Msg]) -> @sub.Sub`) is loaded at mount and
///   diffed after every model update.
///
/// Lifecycle and ownership: `elmish` registers a mount cleanup hook that calls
/// `dispose_state_cell` on `Session::free()` or `WindowHost::free()` (or when
/// `App::run` exits). That unloads the cell's running subscriptions and detaches
/// its emitter so queued or delayed messages arriving after teardown become
/// no-ops. The virtual clock (`now_ms`), `Cmd::delay` timer queue and window-level
/// `@sub` listeners remain process-global and shared across mounted sessions.
///
/// Async effects: under default synchronous `App::run`, `@cmd.effect` /
/// `perform` / `attempt` block the UI thread until the async function returns —
/// do not run long network or file downloads inside them there. Use
/// `justjavac/bui-rabbita/async_window`'s `run_window` for `core/async` IO apps.
///
/// Example:
/// ```mbt nocheck
/// reset_runtime()
/// let app : App = elmish(
///   model=0,
///   view=fn(n : Int, _emit : @cmd.Emit[Int]) -> Html {
///     @html.div(id="counter", n.to_string())
///   },
///   update=fn(n : Int, msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
///     (n + msg, @cmd.none)
///   },
///   subscriptions=fn(_n : Int, emit : @cmd.Emit[Int]) -> @sub.Sub {
///     @sub.every(100, emit(1))
///   },
/// )
/// let s : Session = app.mount_headless(width=200, height=80)
/// ignore(s.texts()) // ["0"] at virtual t=0
/// s.tick(100)
/// ignore(s.texts()) // ["1"] after one 100 ms interval
/// s.free()
/// ignore(active_subscriptions()) // 0: elmish free hook unloaded `every`
/// reset_runtime()
/// ```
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
/// A mounted application (headless or windowed): holds the evaluated root `Val`,
/// the last `Html` tree and flat layout/paint node list, interaction and scroll
/// state, and (for headless mounts with a valid size) an offscreen raster.
///
/// Ownership depends on how it was created:
/// - `App::mount_headless` returns a session owned by the caller (with an
///   offscreen raster). Always call `session.free()` when done. Input helpers
///   synthesise events, `tick(ms)` advances the virtual clock in milliseconds,
///   and `pixels()` / `save_png` read the rendered raster.
/// - `App::mount_window` creates a session owned by the `WindowHost`.
///   `WindowHost::session()` returns a **borrowed `Session`**: never call
///   `session.free()` on it — release it with `host.free()`. Windowed sessions
///   have no session raster (`pixels()` returns `None`); painting goes into kit's
///   window raster via `WindowHost` draw callbacks.
///
/// Shared runtime state: the virtual clock (`now_ms()`), `Cmd::delay` timer
/// queue, `@sub.every` timers and window-level `@sub` listeners (`on_key_down`,
/// `on_key_up`, `on_mouse_move`, `on_scroll`, `on_resize`, `on_visibility_change`,
/// `on_animation_frame`) live in process-global registries shared by every
/// session in the process. `s.tick(ms)` advances that shared clock and fires
/// shared timers, and `s.key(...)`/`mouse_move`/`wheel`/`resize` also notify
/// matching global `@sub` listeners from other live sessions. `elmish` unloads
/// its own cell's subscriptions via its `free` hooks; `reset_runtime()` clears
/// all queued jobs, timers, subscriptions and resets `now_ms` to `0` — use it
/// between independent headless tests (after `session.free()`).
///
/// Native controls vs DOM state (`<input>`, `<textarea>`, `<select>`):
/// - Native input controls are backed by real kit widgets hosted in an offscreen
///   `IslandHost` (painted into the page via overlay snapshots; query their live
///   values with `native_input_text`, `native_input_checked`, `native_select_index`
///   and real native text focus with `text_input_focused()`).
/// - Omitting `value` on a text `<input>` (or `checked` on checkbox/radio, `value`
///   on range) leaves that control **uncontrolled**: flushes do not overwrite
///   what the user or `type_text` typed. Passing `value=`/`checked=` (or a
///   controlled `select` selection via `attrs` `value` or `selected` on
///   `@html.option`) makes it **controlled**: pair it with `on_input`/`on_change`
///   updating the model, or your model's value overwrites edits on flush.
/// - Programmatic native checkbox/range/select changes are pushed **silently**
///   (no `on_change` echo) using `set_num("value", v)` on the native node
///   (`set_value` in kit is the notifying setter that emits change). There is
///   no `Session::set_num` method: use controlled `@html` props from state, or
///   `node.set_num("value", v)` / `NativeControl::set_num("value", v)` when
///   working with native handles directly. Use `click_id`/`key`/`type_text` to
///   simulate *user* edits that should fire events.
/// - Native text edits emit `input`; `change` fires on blur/submit when text
///   changed (native Enter/Return also triggers submit `change`, so bind either
///   `on_change` or `keydown` Return for form submit, not both). Checkbox/radio
///   `on_change`/`on_input` receive string `"true"`/`"false"` (`TextData`), not
///   `BoolData`.
/// - Elements without an explicit `id` attribute use an internal layout path
///   (such as `"n_0"`) as their render-node `id`, which `bounds`/`focused()` and
///   `native_input_text` also match. Prefer explicit `id` values in tests.
///
/// Example:
/// ```mbt nocheck
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div(id="root", "hello"))
/// })
/// let session = app.mount_headless(width=320, height=240)
/// ignore(session.click(40.0, 30.0))
/// session.tick(100)
/// ignore(session.texts()) // includes "hello"
/// session.free()
/// reset_runtime()
/// ```
pub struct Session {
  priv root_val : Val[Html]
  priv canvas_sid : Int
  priv width : Ref[Int32]
  priv height : Ref[Int32]
  priv theme : @style.Theme
  priv raster : Ref[@kit.Raster?]
  priv headless_raster : Bool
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
  headless_raster? : Bool,
) -> Session {
  {
    root_val,
    canvas_sid: alloc_canvas_session_sid(),
    width: Ref(w),
    height: Ref(h),
    theme,
    raster: Ref(raster),
    headless_raster: headless_raster.unwrap_or(false),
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
/// Mounts the app offscreen for tests, storyboards and screenshots.
///
/// Evaluates the app mount thunk once (creating fresh state cells inside it),
/// allocates an offscreen `@kit.Raster` of `width` x `height` pixels (`Int32`,
/// defaults `640` x `480`), builds a caller-owned `Session` (default theme
/// `@style.Theme::dark()`), drains pending initial runtime jobs (`drain()`) and
/// renders the first frame (`s.flush()`). Native input controls
/// (`<input>`/`<textarea>`/`<select>`) are hosted in an offscreen kit context and
/// composited into that raster on flush.
///
/// - The caller owns the returned `Session` and must call `session.free()` when
///   finished. The `App` value itself is not freed and can be mounted again.
/// - Pass positive `width`/`height`: `@kit.Raster::new` returns `None` for
///   non-positive dimensions (or allocation failure), leaving a session that
///   still computes layout and processes input but initially has no raster
///   (`pixels()` returns `None`); a later positive `resize` allocates the raster.
/// - The session shares the process-global virtual clock, timer queue and `@sub`
///   listeners with any other sessions. Call `reset_runtime()` before mounting
///   in isolated tests (and after `free()`) so leftover timers or `now_ms` from
///   earlier tests do not leak in.
///
/// Example:
/// ```mbt nocheck
/// reset_runtime()
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(
///     @html.div(
///       id="box",
///       style=@style.Style::new().width(120.0).height(40.0),
///       "box",
///     ),
///   )
/// })
/// let s = app.mount_headless(width=320, height=200, theme=@style.Theme::light())
/// let w : Int32 = s.width()
/// let h : Int32 = s.height()
/// ignore((w, h)) // (320, 200)
/// match s.bounds("box") {
///   Some((_, _, bw, bh)) => ignore((bw, bh))
///   None => ()
/// }
/// ignore(s.pixels()) // Some(BGRA bytes)
/// s.free()
/// ignore(s.pixels()) // None after free
/// reset_runtime()
/// ```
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
  let s = session_of(
    root_val,
    w,
    h,
    th,
    raster,
    free_hooks=hooks,
    headless_raster=true,
  )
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
          let profiling = g_prof.frame_active
          let cascade_t0 = if profiling {
            prof_now()
          } else {
            0.0
          }
          let new_cs = @style.resolve(
            elem_style_patch(tag, attrs),
            parent=parent_style,
            theme=self.theme,
            flags~,
          )
          if profiling {
            prof_elapsed_add(ProfStage::Cascade, cascade_t0)
          }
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
  let profiling = prof_active()
  let render_t0 = if profiling {
    prof_now()
  } else {
    0.0
  }
  let html = self.root_val.evaluate()
  if profiling {
    prof_elapsed_add(ProfStage::Render, render_t0)
  }
  let build_t0 = if profiling {
    prof_now()
  } else {
    0.0
  }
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
    if profiling {
      prof_elapsed_add(ProfStage::Build, build_t0)
    }
    let place_t0 = if profiling {
      prof_now()
    } else {
      0.0
    }
    let out = self.nodes.val.copy()
    sync_html_attrs(html, out, Ref(1))
    if profiling {
      prof_elapsed_add(ProfStage::Place, place_t0)
    }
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
  let cascade_root_t0 = if profiling {
    prof_now()
  } else {
    0.0
  }
  let root_style = @style.resolve(
    @style.Style::new().flex_col().size(width=w.to_double(), height=h.to_double()),
    theme=self.theme,
  )
  if profiling {
    prof_elapsed_add(ProfStage::Cascade, cascade_root_t0)
  }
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
  if profiling {
    prof_elapsed_add(ProfStage::Build, build_t0)
  }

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
    let place_t0 = if profiling {
      prof_now()
    } else {
      0.0
    }
    let out = old_nodes.copy()
    patch_laid_nodes(
      html, out, Ref(1), overrides, bctx.out_base, self.scroll.val, flags,
    )
    if profiling {
      prof_elapsed_add(ProfStage::Place, place_t0)
    }
    out
  } else {
    let layout_t0 = if profiling {
      prof_now()
    } else {
      0.0
    }
    let (n3, converged) = layout_html_iter(
      html, w, h, self.theme, flags, overrides, None, self.scroll.val,
    )
    if profiling {
      prof_elapsed_add(ProfStage::Layout, layout_t0)
    }
    let place_t0 = if profiling {
      prof_now()
    } else {
      0.0
    }
    // Only converged layouts without animation overrides are safe geometry
    // reuse anchors: starting again from empty wraps next time otherwise keeps
    // the canonical fixed point identical to an uncached layout.
    res_base_geom = overrides.is_empty() && converged
    self.canvas_sync_dirty.val = true
    if profiling {
      prof_elapsed_add(ProfStage::Place, place_t0)
    }
    n3
  }
  let place_tail_t0 = if profiling {
    prof_now()
  } else {
    0.0
  }
  self.paint_scene_gen.val = self.paint_scene_gen.val + 1
  self.prepared_clock_ms.val = now
  self.laid_w.val = w
  self.laid_h.val = h
  self.last_flags.val = flags
  self.last_scroll.val = copy_scroll_map(self.scroll.val)
  self.laid_from_base.val = res_base_geom
  if profiling {
    prof_elapsed_add(ProfStage::Place, place_tail_t0)
  }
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
/// Whether any transition or keyframe animation is active, or any global
/// `@sub.on_animation_frame` listener exists.
///
/// Checks non-empty CSS `transitions` and `kf_active` from the last
/// `compute_nodes` pass (so call `flush()` or `tick()` after changing styles
/// before reading this if you want it refreshed), plus the process-global
/// `@sub.on_animation_frame` listener list (`has_animation_frame_listeners()` —
/// listeners from other sessions in the same process count too). Window mode
/// uses this to schedule ~16 ms timer wakeups in `window_wake_delay`.
pub fn Session::has_active_animations(self : Session) -> Bool {
  !self.transitions.val.is_empty() ||
  self.kf_active.val ||
  has_animation_frame_listeners()
}

///|
/// Recomputes the virtual tree and layout at the current virtual clock and
/// prepares islands/canvas painters; headless sessions also repaint the whole
/// offscreen raster.
///
/// Steps: `compute_and_prepare` (evaluates root `Val`, resolves styles and
/// interaction flags, samples transitions/keyframes at `now_ms()` without
/// advancing the clock, lays out nodes, syncs canvas painters and prepares
/// native island overlays), then `paint_prepared` when `self.raster.val` is
/// `Some` (headless `Session::flush` always full-paints without a damage clip).
///
/// - Does **not** advance the virtual clock or fire timers — use `tick(ms)` for
///   that. Calling `flush()` repeatedly at the same `now_ms()` samples
///   animations at the same timestamp.
/// - Windowed sessions have `raster = None`: `flush()` updates the computed
///   node tree and native overlays but paints no window pixels (kit's `draw`
///   callback paints the window on its next render pass). `WindowHost` normally
///   calls `mark_window_repaint*` itself after events and timers.
/// - Most input helpers (`press`, `release`, `click`, `key`, `wheel`,
///   `focus_id`, `blur`, `scroll_to` on change) already call `flush()` — call it
///   manually after imperative model mutations made outside `Session` helpers.
///   Known intentional skips: `mouse_move` skips `flush()` on no-op same-node
///   moves, and `set_hidden` skips it when no visibility listener fired.
pub fn Session::flush(self : Session) -> Unit {
  let headless = match self.raster.val {
    Some(_) => true
    None => false
  }
  let prof_started = if headless {
    prof_frame_begin()
  } else {
    false
  }
  let w = self.width.val
  let h = self.height.val
  let nodes = self.compute_and_prepare(w, h)
  match self.raster.val {
    Some(r) => self.paint_prepared(r, nodes, w, h)
    None => ()
  }
  if prof_started {
    prof_frame_end(prof_started)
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
  let profiling = prof_active()
  let place_t0 = if profiling {
    prof_now()
  } else {
    0.0
  }
  if self.canvas_sync_dirty.val {
    session_canvas_sync(self.canvas_sid, nodes)
    self.canvas_sync_dirty.val = false
  }
  self.prepare_islands(w, h)
  if profiling {
    prof_elapsed_add(ProfStage::Place, place_t0)
  }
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
  let profiling = prof_active()
  let paint_t0 = if profiling {
    prof_now()
  } else {
    0.0
  }
  push_island_paint_context(self.island.val)
  defer pop_island_paint_context()
  let ch = self.paint_children_list(nodes)
  let pb = self.paint_bounds_cached(nodes, ch)
  paint_nodes(raster, nodes, w, h, self.theme, ch, pb, paint_clip?)
  if profiling {
    prof_elapsed_add(ProfStage::Paint, paint_t0)
  }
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
  let profiling = prof_active()
  let flush_t0 = if profiling {
    prof_now()
  } else {
    0.0
  }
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
  if profiling {
    prof_elapsed_add(ProfStage::Flush, flush_t0)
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
  let prof_started = prof_frame_begin()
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
  if prof_started {
    prof_frame_end(prof_started)
  }
}

///|
/// Current viewport width in pixels, returned as `Int32`.
///
/// Set from `mount_headless`/`mount_window` `width` and updated by
/// `Session::resize` (headless) or when window render/draw observes a resized
/// native viewport (`render_into` / `render_window_draw`). Returns `Int32`
/// pixels (layout boxes in `bounds` are `Double`). See `height` and the example
/// on `App::mount_headless`.
pub fn Session::width(self : Session) -> Int32 {
  self.width.val
}

///|
/// Current viewport height in pixels, returned as `Int32`.
///
/// Companion to `width()`: comes from the mount `height` (`Int32`, default
/// `480`) and tracks `Session::resize` or native window viewport size changes.
pub fn Session::height(self : Session) -> Int32 {
  self.height.val
}

///|
#borrow(r, out)
extern "c" fn ui_raster_pixels_copy_ffi(r : @bui.Raster, out : Bytes, cap : Int, set_alpha : Int) -> Int = "mb_ui_raster_pixels_copy"

///|
/// Packed pixels of the headless raster, or `None` when no raster exists.
///
/// Returns a freshly allocated `Bytes` of `width * height * 4` bytes in
/// little-endian `0xAARRGGBB` order — byte sequence `B, G, R, A` per pixel, with
/// premultiplied alpha as stored in kit's raster. When the target raster is
/// opaque (`r.alpha()` is `false`), alpha bytes are set to `255` in the same
/// native copy pass so callers get exact RGB bytes without a second MoonBit
/// buffer copy.
///
/// Returns `None` for windowed sessions (`mount_window` creates its session
/// with `raster = None`), after `Session::free()` (which frees and clears the
/// raster), after a non-positive `Session::resize` on a headless session (which
/// frees its raster until the next positive `resize`), on a headless session
/// mounted with non-positive dimensions that has not yet received a positive
/// `resize`, or on a native copy size mismatch. Does not itself call `flush()`
/// (input helpers already flushed).
///
/// Performance: each call allocates and copies the entire framebuffer. Never
/// call `pixels()` inside a per-pixel loop — hoist `let px = session.pixels().unwrap()`
/// outside the loop and index `px` directly. To write a PNG file, prefer
/// `Session::save_png(path)` (in `cli.mbt`).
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
/// The evaluated `Html` tree (`@html.Html`) stored from the last `compute_nodes`
/// pass (`self.html.val`).
///
/// This is the virtual element tree (tags, `Attrs` and child structure), not
/// layout boxes: for positions and sizes use `bounds` or `style_of`, for plain
/// text use `texts`/`has_text`, and for a serialized string snapshot use
/// `markup()`. Event handler closures in `Attrs` are runtime values refreshed
/// on layout reuse; inspect structure via `@html` or serialize with `markup`.
pub fn Session::html(self : Session) -> Html {
  self.html.val
}

///|
/// HTML string of the last computed `Html` tree (`html.render_to_string()`),
/// intended for debug prints and test snapshots.
///
/// Serializes tag names, `id`/`class`/`title`/`hidden` fields, deduplicated
/// string entries in `attrs.values` (attribute-escaped), escaped child text
/// (or raw `inner_html` when set) and omits closing tags for void elements.
/// Note it does **not** serialize typed `attrs.style` (`@style.Style` builders
/// passed via `style=`) or event handlers — use `style_of(id)` to inspect
/// resolved styles.
pub fn Session::markup(self : Session) -> String {
  self.html.val.render_to_string()
}

///|
/// Number of nodes in the flat pre-order render tree of the last computed
/// frame (`self.nodes.val.length()`), returned as `Int32`.
///
/// Includes the synthetic `"__root"` wrapper at index `0` (`html` root maps to
/// index `1`), all element nodes (including `hidden` / `display: none` ones)
/// and `#text` leaf nodes — so it is larger than just the element count.
pub fn Session::node_count(self : Session) -> Int32 {
  self.nodes.val.length()
}

///|
/// Layout rectangle `(x, y, width, height)` in pixels (`Double` tuple) of the
/// first node in the flat render tree with render-node `id` equal to `id`, or
/// `None` when no node matches.
///
/// - Render-node `id` is the element's `id` attribute when present, otherwise
///   its internal layout path (such as `"n_0"`).
/// - `x`/`y` accumulate ancestor layout offsets from the viewport top-left
///   and `width`/`height` are computed outer layout sizes. Returned `x`/`y` do
///   **not** subtract ancestor scroll offsets and do not apply CSS `transform`;
///   `click(x, y)` hit testing works in actual viewport screen coordinates.
///   Use `click_id(id)` to click scrolled or transformed elements by id without
///   converting `bounds` manually.
/// - Nodes with `hidden` / `display: none` remain in the render tree with
///   zero-size boxes, so `bounds` can return `Some` for them.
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
/// All text leaf strings currently in the flat render tree, in pre-order
/// document order (`nodes[i].text` values in node order).
///
/// Text leaves are separate `#text` nodes: multiple text children or sibling
/// text runs produce multiple entries rather than one concatenated string per
/// element. Also includes text under `hidden` / `display: none` elements
/// because those nodes remain in the flat render tree. Use `has_text(needle)`
/// for substring presence checks.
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
/// Whether at least one rendered text leaf contains `needle` as a case-sensitive
/// substring (`String::contains`), checked against each `texts()` entry.
///
/// Does not match across sibling text nodes or across elements (text split
/// across two leaves is not searched as one string) and does not search
/// attributes or HTML markup. Use `texts()` when you need the exact strings or
/// `markup()` for serialized HTML.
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
/// Bounds `(x, y, w, h)` (`Double`) of the **parent element** of the last text
/// leaf (searching backwards from the end of the flat node list) whose own text
/// string equals `label` exactly (`t == label`, not substring).
///
/// Designed for labels such as a button's caption: returns the matching
/// `#text` leaf's parent box (`parent >= 0` required), e.g. the button's
/// rectangle, or `None` when no text node has that exact label. Use `has_text`
/// for substring checks and `bounds`/`click_id` for lookup by element `id`.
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
/// `id` of the deepest currently hovered element, or `None` when the pointer
/// is not over an element (or after window pointer `Leave`).
///
/// Reads `hover_path` (deepest hit node only — unlike `state_flags().hover`,
/// which applies CSS `:hover` to ancestors too). Returns the element's `id`
/// attribute when set, otherwise its internal layout path such as `"n_0"`;
/// returns `None` when the stored path is no longer in the render tree.
pub fn Session::hovered(self : Session) -> String? {
  self.id_of_path(self.hover_path.val)
}

///|
/// `id` (or internal layout path when no `id` attribute) of the currently
/// pressed (`active_path`) element, or `None` when no element is held down.
///
/// Set by `press` on an enabled element and cleared by `release` (and by
/// presses on empty/disabled targets). `:active` styling also applies to
/// ancestors via `state_flags`, while `active()` names only the pressed node.
pub fn Session::active(self : Session) -> String? {
  self.id_of_path(self.active_path.val)
}

///|
/// `id` (or internal layout path when no `id` attribute) of the element at the
/// session's DOM focus path (`focus_path`), or `None` when unfocused or when
/// that node is no longer mounted.
///
/// This is DOM/session focus, which is not always identical to native widget
/// focus: native Escape (`TE_CANCEL`) or Return (`TE_CONFIRM`) on a native text
/// input drops kit focus without rewriting `focus_path` (Escape sets internal
/// suppression state; Return allows subsequent keys to refocus). To check
/// whether a text-like native control currently holds real native keyboard
/// focus, call `text_input_focused()` (queries `IslandHost::focused()` directly).
/// Prefer these queries over maintaining `Model.focused_input` mirrors via
/// `on_focus`/`on_blur` for shortcut filtering — see `Session::key`.
pub fn Session::focused(self : Session) -> String? {
  self.id_of_path(self.focus_path.val)
}

///|
/// Interaction `StateFlags` (`hover`, `active`, `focus`, `disabled` booleans)
/// of the first rendered node with render-node `id` equal to `id`, or `None`
/// when no node has that `id` (or internal layout path for id-less elements).
///
/// `hover` and `active` follow CSS chain semantics (`flag_chain_add` marks the
/// hovered/pressed node and its ancestors), `focus` is set only on the focused
/// element itself, and `disabled` also includes `disabled` / `aria-disabled`
/// attributes via `elem_node_flags`.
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
/// Resolved `ComputedStyle` (`@style.ComputedStyle`) of the first rendered node
/// with render-node `id` equal to `id`, or `None` when no node matches.
///
/// This is the effective style stored on the render node: UA/tag defaults and
/// author typed `Style` merged, `@style.Theme` and parent inheritance applied,
/// interaction overlays (`hover`/`active`/`focus`/`disabled`) resolved, and
/// active CSS transition or keyframe overrides applied. Use this rather than
/// `markup()` to assert styles because typed `style=` builders do not appear
/// in `render_to_string()`.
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
/// Releases this session's resources; idempotent (safe to call twice).
///
/// What it releases:
/// - Runs and clears mount `free_hooks` (`elmish` registers `dispose_state_cell`,
///   which unloads that cell's running subscriptions and detaches its emitter).
/// - Releases this session's canvas painter registrations (`canvas_sid`).
/// - Frees and clears the headless offscreen raster (`pixels()` then returns
///   `None`); windowed sessions never had one.
/// - Frees the native `InputIsland` `IslandHost` (its own kit context, raster
///   and controls) and clears its control maps and overlay ref.
///
/// What it does **not** do: it does not close or free a native `WindowHost`
/// window (never call it on a borrowed `host.session()` — use `host.free()`),
/// and it does not reset the shared virtual clock (`now_ms`), queued global
/// `Cmd::delay` timers or other sessions' listeners (`reset_runtime()` does
/// that between isolated headless tests).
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
/// Synthesises a primary-button pointer press at viewport pixel coordinates
/// `(x, y)` (`Double`, origin top-left): updates hover/active/focus flags and
/// dispatches bubbling `mousedown` and `pointerdown` from the hit node.
///
/// Behavior details (verified in `press`):
/// - Hit testing skips `#text` nodes, `visible = false` nodes and
///   `pointer-events: none` nodes, and checks ancestor `disabled` flags.
///   Presses on disabled elements or empty space (`idx == 0`) do **not**
///   dispatch `mousedown`/`pointerdown`: they clear `active_path` and `pressed`,
///   clear `focus_path` (firing `blur` on the previously focused node), sync
///   native focus, and forward to an open native `<select>` popup if one is open.
/// - On an enabled target, moves focus to the nearest focusable ancestor
///   (`input`/`textarea`/`select`/`button`/`a` or `tabindex` attribute), fires
///   non-bubbling `blur`/`focus` handlers on focus change, syncs native island
///   focus and forwards the press to a native control when hit (an open select
///   popup instead consumes the press via `popup_capture`).
/// - Re-hit tests after focus/blur handlers in case a handler re-rendered the
///   tree. Calls `flush()` before returning.
/// - Returns `true` when a `mousedown`/`pointerdown` handler, a hover-boundary
///   (`mouseenter`/`mouseleave`) handler, a focus-boundary handler or native
///   island focus/input/change event handling reported activity — not simply
///   "pointer went down" (a bare click on an unhandled `<div>` can return `false`).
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
/// Synthesises a primary-button pointer release at viewport pixel coordinates
/// `(x, y)` (`Double`): clears `active_path`/`pressed` and dispatches `mouseup`,
/// `pointerup` and (when matching the press target) `click`.
///
/// - When a `<select>` popup captured the press (`popup_capture`), forwards the
///   release to the native island host and skips DOM pointer/click dispatch.
/// - When the press started on a native island control, forwards release to the
///   native widget (an already-checked radio is not toggled off), commits range
///   changes via `commit_range_change` (`change` event) and drains native
///   `input`/`change` events.
/// - On an enabled non-popup hit target, dispatches bubbling `mouseup` and
///   `pointerup` (and their explicit-capture equivalents to `pointer_capture`
///   widgets when released off-target), and dispatches `click` (bubbling from
///   the pressed path via `dispatch_to_path`) only when `was_pressed` and
///   `path == press_path` (press and release on the same element).
/// - Double-click tracking: a release on the same path within `0..500` virtual
///   ms of the previous click also dispatches `dblclick` and clears the stored
///   last-click record. Two `click()` calls in a row without advancing the
///   clock share the same `now_ms()` and therefore fire `dblclick` on the
///   second one — advance with `tick` or pass `tick_ms` to `click_id` when a
///   test needs distinct single clicks.
/// - Calls `flush()` before returning and returns `true` if any `mouseup`,
///   `pointerup`, `click`, `dblclick`, hover-boundary or native island change
///   handler/event reported activity.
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
/// Synthesises a primary-button pointer click at viewport pixel `(x, y)`:
/// calls `press(x, y)` then `release(x, y)` and returns `a || b`.
///
/// Return-value trap: the `Bool` is whether `press` or `release` reported
/// handler/boundary/native-island activity — **not** "did the `click` handler
/// fire". It is `false` for many native inputs and also `false` when clicking a
/// plain element with no handlers even if hover or focus changed. Do not use
/// `session.click(...)`'s result as proof that "element was clicked":
/// prefer `click_id(id)` for `id`-based clicks (whose return value means the
/// target had bounds) and assert observable model/DOM/native state.
///
/// Two `click` calls at the same point without advancing the virtual clock fall
/// inside the `0..500` ms double-click window and fire `dblclick` on the second
/// release (see `release`).
///
/// Example:
/// ```mbt nocheck
/// reset_runtime()
/// let app : App = elmish(
///   model=0,
///   view=fn(n : Int, emit : @cmd.Emit[Int]) -> Html {
///     @html.div([
///       @html.button(id="inc", on_click=emit(1), "Inc"),
///       @html.span(id="label", "n=" + n.to_string()),
///     ])
///   },
///   update=fn(n : Int, msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
///     (n + msg, @cmd.none)
///   },
/// )
/// let s = app.mount_headless(width=200, height=80)
/// let (bx, by, bw, bh) = s.bounds("inc").unwrap()
/// let btn_handled = s.click(bx + bw / 2.0, by + bh / 2.0)
/// ignore(btn_handled) // true: button click handler ran
/// ignore(s.texts()) // includes "n=1"
/// let (lx, ly, lw, lh) = s.bounds("label").unwrap()
/// let label_handled = s.click(lx + lw / 2.0, ly + lh / 2.0)
/// ignore(label_handled) // false: label has no handlers
/// s.free()
/// reset_runtime()
/// ```
pub fn Session::click(self : Session, x : Double, y : Double) -> Bool {
  let a = self.press(x, y)
  let b = self.release(x, y)
  a || b
}

///|
/// Clicks the center of element `id` mapped from layout coordinates into
/// viewport coordinates via `Session::click` and discards `click`'s handled
/// flag.
///
/// The first matching node's layout center `(n.x + n.w / 2.0, n.y + n.h / 2.0)`
/// is converted into viewport coordinates by subtracting ancestor scroll
/// offsets and applying CSS transforms (the exact inverse of hit-test mapping),
/// so scrolled and transformed elements can be clicked directly by id without
/// calling `scroll_to` or converting `bounds` manually. `bounds(id)` itself
/// still returns untransformed, unscrolled layout coordinates unchanged.
///
/// When `tick_ms` is `Some(ms)` with `ms > 0` (`Int32` milliseconds), advances
/// the virtual clock by `tick_ms` with `tick(ms)` *after* the click (an extra
/// tick and flush; `None` or `ms <= 0` does not tick).
///
/// Returns `true` iff a node with render-node `id` equal to `id` exists in the
/// flat render tree and the center click was executed, and `false` iff no such
/// node exists. This is independent of whether any click handler ran, whether
/// the click actually hit the target or whether the element is disabled — so
/// assert resulting text/native values after clicking.
///
/// Caveats: like a real click at that viewport point, the click can miss the
/// target when it is scrolled out of view, clipped by an ancestor or covered by
/// another element. `hidden` / `display: none` nodes still exist in the render
/// tree with zero-size bounds, so `click_id` still returns `true` on an
/// invisible target. If a CSS transform homography cannot be mapped, falls back
/// to the untransformed layout center.
///
/// ```mbt nocheck
/// reset_runtime()
/// let app : App = elmish(
///   model=0,
///   view=fn(n : Int, emit : @cmd.Emit[Int]) -> Html {
///     @html.button(id="btn-add", on_click=emit(1), "Add " + n.to_string())
///   },
///   update=fn(n : Int, msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
///     (n + msg, @cmd.none)
///   },
/// )
/// let session = app.mount_headless(width=200, height=80)
/// let clicked = session.click_id("btn-add", tick_ms=16)
/// ignore(clicked) // true: "btn-add" exists in the render tree
/// ignore(session.texts()) // includes "Add 1"
/// ignore(session.click_id("missing")) // false: no matching node
/// session.free()
/// reset_runtime()
/// ```
pub fn Session::click_id(self : Session, id : String, tick_ms? : Int32) -> Bool {
  let nodes = self.nodes.val
  let mut found = -1
  for i = 0; i < nodes.length(); i = i + 1 {
    if nodes[i].id == id {
      found = i
      break
    }
  }
  if found < 0 {
    return false
  }
  let n = nodes[found]
  let lx = n.x + n.w / 2.0
  let ly = n.y + n.h / 2.0
  let (vx, vy) = match layout_point_to_viewport(nodes, found, lx, ly) {
    Some((x, y)) => (x, y)
    None => (lx, ly)
  }
  let _ = self.click(vx, vy)
  let ms = tick_ms.unwrap_or(0)
  if ms > 0 {
    self.tick(ms)
  }
  true
}

///|
/// Types `text` through `Session::key` one character at a time as individual
/// key events (each character runs full `key` dispatch and `flush`, so this
/// performs one layout/paint flush per character).
///
/// - When `into` (an element `id`) is `Some(id)`, first calls `click_id(id)`
///   and `focus_id(id)` (both results ignored: if the target is missing or
///   disabled, focus stays where it was). When `into` is omitted, types into
///   whatever currently holds focus — with no native control focused, `key`
///   falls back to DOM `TextData` `input` events on the focus fallback node.
/// - Spaces send `text = " "` with `keysym = "space"`; every other character
///   `c` sends `text = c.to_string()` and `keysym = c.to_string()` with
///   `mods = 0`. Thus `Keyboard::key()` is the typed character while
///   `Keyboard::code()` (`keysym`) is `"space"` for spaces.
/// - For native `<input>`/`<textarea>` controls, leave `value` omitted (or keep
///   model `value` updated from `on_input`) so the model's prop does not
///   overwrite typed text on the next `flush`. To verify what a native control
///   holds, read `native_input_text(id)` rather than `markup()`.
///
/// ```mbt nocheck
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(@html.input(id="url-input"))
/// })
/// let session = app.mount_headless(width=420, height=80)
/// session.type_text("https://example.com/a.zip", into="url-input")
/// let _ = session.native_input_text("url-input") // Some("https://example.com/a.zip")
/// session.free()
/// reset_runtime()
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
/// Dispatches a `contextmenu` event at viewport pixel `(x, y)` (right-click
/// equivalent), bubbling `MouseData` from the hit node, then flushes.
///
/// Returns `true` iff at least one `contextmenu` handler ran (handlers attach
/// via `attrs` such as `Attrs::on_cmd("contextmenu", cmd)` or
/// `Attrs::on_mouse("contextmenu", emit_mouse)`). This does not run `press`/
/// `release`, does not set active/focus state, and does not open any native menu
/// by itself — handle the event in your view to open a custom popup/menu.
///
/// Window mode routing: in `handle_custom_event`, right-button press
/// (`e.button == 3`) calls `context_menu` and its release is ignored, while
/// middle-button (`e.button == 2`) press/release is ignored. Pointer capture
/// popups do not intercept `context_menu` because it calls `dispatch` directly.
pub fn Session::context_menu(self : Session, x : Double, y : Double) -> Bool {
  let a = self.dispatch("contextmenu", MouseData(mouse_at(x, y)), x, y)
  self.flush()
  a
}

///|
/// Dispatches a pinch/magnify gesture (`"magnify"` event carrying
/// `DoubleData(amount)`) bubbling from the element under viewport `(x, y)`, then
/// flushes.
///
/// Returns `true` iff at least one `"magnify"` handler ran. Generated element
/// constructors have no `on_magnify` label, so attach via `attrs` with
/// `Attrs::on_double("magnify", emit_double)` (`on_double` matches `DoubleData`).
/// `amount` is passed through unchanged in pixels-independent units chosen by
/// the platform gesture source (`WindowHost` forwards `CustomEvent.magnify`
/// for `CustomEventKind::Magnify`).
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
/// Moves session DOM focus (`focus_path`) to the first non-`#text` node whose
/// render-node `id` equals `id` (the `id` attribute, or internal layout path
/// for id-less nodes).
///
/// Returns `false` when no node matches or when `disabled_in_chain` finds the
/// node or an ancestor disabled. Unlike `focus_next`, this does not check
/// `focusable` tag or non-zero size (`focus_index_set` checks index and disabled
/// chain only), so it also focuses custom containers programmatically.
///
/// Side effects (`focus_index_set`): updates `focus_path`, and when it changes
/// fires element-level (non-bubbling, `dispatch_self`) `blur` on the old target
/// then `focus` on the new target; syncs native input-island focus via
/// `sync_island_focus` (which also clears any `esc_blur_key` suppression so a
/// previously Escape-blurred input focuses natively again); drains pending
/// native island events (including blur `change` commits) and calls `flush()`.
/// Returns `true` whenever the target node is accepted, even if it was already
/// focused (re-focusing the same path skips `blur`/`focus` boundary handlers
/// but still syncs island focus and flushes).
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
/// Removes focus from the currently focused element (sets DOM `focus_path` to
/// `None`, releases native input-island focus and dispatches `blur`).
///
/// Steps: if `focus_path` was `Some`, clears it and fires element-level
/// (non-bubbling) `blur` on the old target; then calls `sync_island_focus()`
/// (with no desired focus, releases native widget focus — queueing a blur
/// `change` on edited native text controls), drains native island events so
/// those `change` handlers run, and always calls `flush()` (even when nothing
/// was focused).
///
/// Unlike focusing another widget to move focus away, no other element gains
/// a focus ring. Safe to call when nothing is focused or on a borrowed session
/// (`host.session()`): state is updated in place and no handles are transferred.
/// After `blur()`, `focused()` is `None` and `text_input_focused()` is `false`.
///
/// ```mbt nocheck
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(@html.input(id="name"))
/// })
/// let s = app.mount_headless(width=240, height=80)
/// let _ = s.focus_id("name")
/// ignore(s.text_input_focused()) // true
/// s.blur()
/// ignore(s.text_input_focused()) // false
/// ignore(s.focused()) // None
/// s.free()
/// reset_runtime()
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
/// element in document order, wrapping around, and returns `true` when a
/// target was focused (`backwards` defaults to `false`).
///
/// First calls `self.flush()` so layout boxes and node list are current, then
/// scans at most `nodes.length()` positions from the current `focus_path`
/// (when unfocused or the focus path is stale/unmounted, forward starts after
/// index `0` and backward starts at the last node). Skips:
/// - index `0` (synthetic `__root`) and `#text` leaves;
/// - elements without `focusable` (`input`/`textarea`/`select`/`button`/`a` or
///   an explicit `tabindex` attribute make an element focusable);
/// - `tabindex="-1"`, disabled elements or elements with a disabled ancestor
///   (`disabled_in_chain`), and zero-size elements (`w <= 0.0 || h <= 0.0`,
///   which also skips `display: none` boxes).
///
/// When found, delegates to `focus_index_set` (fires non-bubbling `blur`/`focus`
/// handlers on change, syncs native island focus, drains island events and
/// flushes again). Returns `false` if no candidate qualifies (the initial
/// `flush()` still ran). Session state is updated in place; no handles move.
///
/// `Tab` traversal is **explicit**, not automatic, so apps that use `Tab` as
/// their own shortcut (editors, spreadsheets, launchers) are unaffected. When
/// binding `Tab` on a DOM `keydown` handler over a native text input, also use
/// `Attrs::prevent_key_default(["Tab"])` on the input or an ancestor if you
/// want to suppress the native widget's own Tab action while keeping DOM
/// `keydown` and `@sub.on_key_down` delivery (see `Session::key`).
///
/// Example:
/// ```mbt nocheck
/// fn handle_tab_focus_next(s : Session, k : @common.Keyboard) -> Unit {
///   if k.key() == "Tab" {
///     let _ = s.focus_next(backwards=k.shift_key())
///   }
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
/// Synthesises a DOM `click` on the currently focused element only when that
/// focused element itself has a `click` handler and is not disabled (itself or
/// via an ancestor in `disabled_in_chain`). Returns `true` when dispatched.
///
/// Pre-checks on `self.nodes.val` / `focus_path`: returns `false` immediately
/// when nothing is focused, the focused path is no longer mounted, `idx <= 0`
/// (synthetic root), the focus chain is disabled, or the focused node itself
/// lacks `has_handler("click")` (an ancestor's `click` handler alone is not
/// enough). Because it checks handlers rather than a tag list, native `<input>`
/// controls without an explicit `click` handler return `false` (use `click_id`,
/// `press`/`release` or `key` for native widget activation).
///
/// When eligible, computes the focused box center `(mx, my)` and calls
/// `dispatch_to_path` for `"click"` (`MouseData` at `(mx, my)`) — dispatching
/// `click` bubbling from the focused node through its ancestors, running
/// returned commands and `drain()` — then calls `flush()`. It does **not**
/// synthesise `mousedown`/`mouseup` or run native widget `press`/`release`.
///
/// Use with `focus_next` and `@ui.is_plain_shortcut` (for `" "`/`"Enter"`) in a
/// keyboard handler so Enter/Space activate the focused button or clickable
/// row without maintaining an id-prefix list. Borrowed session state is read
/// synchronously; no handles are transferred.
///
/// ```mbt nocheck
/// reset_runtime()
/// let app : App = elmish(
///   model=0,
///   view=fn(n : Int, emit : @cmd.Emit[Int]) -> Html {
///     @html.div([
///       @html.button(id="save-btn", on_click=emit(1), "Save " + n.to_string()),
///       @html.div(id="plain", "Not a button"),
///     ])
///   },
///   update=fn(n : Int, msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
///     (n + msg, @cmd.none)
///   },
/// )
/// let s = app.mount_headless(width=240, height=100)
/// let _ = s.focus_id("save-btn")
/// ignore(s.click_focused()) // true
/// ignore(s.texts()) // includes "Save 1"
/// let _ = s.focus_id("plain")
/// ignore(s.click_focused()) // false: "plain" has no click handler
/// s.free()
/// reset_runtime()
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
/// Synthesises pointer motion at viewport pixel `(x, y)` (`Double`): updates
/// hover state, forwards native island hover/drag tracking, dispatches pointer
/// events and notifies global `@sub.on_mouse_move` subscriptions.
///
/// Order of work:
/// 1. Hit tests `(x, y)` and updates `hover_path`. When the hovered path changes,
///    fires element-level (non-bubbling) `mouseleave`/`mouseenter` on the old/new
///    chain difference (`hover_boundary`) and `drain()`s their commands.
/// 2. Updates native input island hover tracking and forwards `motion` to the
///    island host (using `@kit.MOD_BUTTON1` in `mods` while `pressed` is active,
///    or popup/host-local coordinates as appropriate), then drains native
///    island events.
/// 3. Dispatches bubbling `"mousemove"`, `"pointermove"` and `"mouse_move"` in
///    that order — three separate DOM event names, so attach one, not all three.
///    Re-hit-tests between them if an earlier handler changed `paint_scene_gen`
///    (re-rendered the tree).
/// 4. While the button is held (`pressed` set), elements with `pointer_capture`
///    also receive `mousemove`/`pointermove` via `dispatch_to_path` when the
///    hover target moves away.
/// 5. Emits global `on_mouse_move` subscriptions (`emit_mouse_move`, which also
///    notifies listeners belonging to other sessions and calls `drain()`).
///
/// `flush()` (recompute layout and prepared overlays) runs only when
/// `changed || island_touched`, where `island_touched` is native island
/// `render_dirty || host.needs_render()`. Pure same-node moves with no handlers,
/// subscriptions, boundary events or island work skip `flush()` entirely.
/// Returns `changed` (whether handlers, subscriptions, hover/boundary changes
/// or native island events reported activity) — note a flush triggered solely
/// by `island_touched` can still return `false`.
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
/// Synthesises a key-down event and runs the full `@ui` key pipeline once.
///
/// Parameters (all positional): `text` is the text produced for insertion
/// (`"a"`, `"A"`, `" "`); pass `""` for non-text keys. `keysym` is the key
/// symbol forwarded to native widgets and used as `Keyboard.code()` (kit/X11
/// style names such as `"Left"`, `"Right"`, `"BackSpace"`, `"Return"`,
/// `"Escape"`, `"space"` or a letter `"a"`). `mods` (`Int32` bitmask) is decoded
/// by `keyboard_from` as `1` Shift (`@kit.MOD_SHIFT`), `2` Ctrl
/// (`@kit.MOD_CTRL`), `4` Alt (`@kit.MOD_ALT`) and `8` Meta (`meta_key`) — pass
/// `0` for none and do not pass pointer button masks (`@kit.MOD_BUTTON1` is
/// also `8` and would read as Meta). Native kit key routing itself only
/// consumes modifier bits `1`/`2`/`4` (`MOD_SHIFT`/`MOD_CTRL`/`MOD_ALT`), so
/// bit `8` is an `@ui` `Keyboard.meta_key` payload flag (kit has no Meta
/// modifier bit). `Keyboard.key()` is `text` when non-empty, otherwise
/// `keysym`.
///
/// Dispatch order in `key`:
/// 1. Target selection: `pidx` is node index `1` (root element child) when
///    `focus_path` is `None` and nodes exist, otherwise `focus_index()`
///    (which falls back to node index `1` for a stale unmounted `focus_path`).
///    DOM `keydown` bubbles from `idx` (`focus_index()`) via `dispatch_from`
///    with `KeyData(k)`: runs handlers and their `Cmd`s and `drain()`s if any
///    handler ran. Bubbling stops at `Attrs::stop_propagation` or, for plain
///    text keys (`Attrs::stop_plain_keydown`), at single-character `key()`
///    (`length() == 1`, no Ctrl/Alt/Meta) — Enter, Escape, Tab, arrows and
///    modified chords still bubble.
/// 2. Default/native routing (only this stage is skipped by
///    `prevent_key_default`): `key_default_prevented` walks from `pidx` up
///    through ancestors **stopping at `stop_propagation`** (`stop_plain_keydown`
///    does not stop this walk). A `prevent_key_default` list entry matches
///    `k.key()` or `keysym` (`code`), with `"Enter"` and `"Return"`
///    interchangeable. If not prevented:
///    - When `desired_focus_key()` is `Some(key)` (focused native island
///      control, requires `focus_path` pointing to one) and not suppressed by
///      `esc_blur_key`: syncs native focus, checks read-only permission
///      (`readonly_key_allowed` lets navigation arrows/Home/End/PageUp/
///      PageDown/Escape/Tab, Ctrl+A/C without Alt and empty-text modifier
///      presses through on read-only widgets), forwards `host.key(text,
///      keysym, mods)` to the native widget, drains native `input`/`change`
///      events and commits range `change` via `commit_range_change`.
///    - Otherwise (no focused native control, including `focus_path == None`):
///      when `text.length() > 0` and `pidx > 0`, dispatches bubbling DOM
///      `"input"` with `TextData(text)` from `pidx`.
/// 3. Subscriptions: `emit_key_down(k)` notifies process-global
///    `@sub.on_key_down` listeners (including other sessions' listeners) and
///    calls `drain()`.
/// 4. `self.flush()` recomputes layout and repaints/prepares once at the end.
///
/// Native Escape vs Return focus behavior:
/// - Native Escape (`TE_CANCEL`) on a text-like island input drops kit focus
///   without a change event. When native focus is now absent, `esc_blur_key`
///   records that input: subsequent `key` calls skip native routing (no
///   `sync_island_focus` resurrection, no text insertion) until explicit
///   `focus_id` or a pointer press calls `sync_island_focus` (which clears
///   `esc_blur_key`). `focus_path` is never mutated by this and no extra DOM
///   `blur` events are dispatched; DOM `keydown` and `on_key_down` still fire.
/// - Native Return (`TE_CONFIRM`) also drops kit focus (and triggers submit
///   `change` on text inputs) but does **not** set `esc_blur_key`, so the next
///   key's `sync_island_focus` refocuses the input — editing continues after
///   submit. Because native Return triggers `change`, bind either `on_change`
///   or `keydown` Return for form submit, not both.
///
/// Shortcut rules (common double-fire and interception traps):
/// - Every `key` call reaches **both** DOM `keydown` bubbling and `@sub.on_key_down`
///   subscriptions — attach a global shortcut to only one of those two channels,
///   never both, or one key press runs the action twice.
/// - Because `on_key_down` subscriptions run after native routing, an app
///   cannot intercept native Escape/arrow/text keys there before the widget
///   consumes them. Intercept in a DOM `keydown` handler and use
///   `@html.Attrs::prevent_key_default(keys)` (the native `preventDefault()`
///   equivalent, also usable from `@html` `attrs`) on the input or an ancestor
///   to skip only native routing / `TextData` insertion while DOM `keydown` and
///   `on_key_down` subscriptions still run.
/// - On text `<input>`/`<textarea>` elements add `.stop_plain_keydown()` on
///   `Attrs` so plain typed characters (letters, digits, space, punctuation
///   without Ctrl/Alt/Meta) do not bubble into root shortcut handlers — no
///   `Model.focused_input` mirror via `on_focus`/`on_blur` needed. Filter root
///   shortcuts with `@ui.is_plain_shortcut(k, key)` (exact `k.key()` match, no
///   Ctrl/Alt/Meta/repeat/composing; Shift allowed) or check `session.text_input_focused()`
///   in imperative handlers.
///
/// Return value: `a || native || native_events || c` — `true` when a DOM
/// `keydown` handler existed on the bubble chain, native focus/key routing or
/// `input` handler reported activity, native island events dispatched, or an
/// `on_key_down` listener fired.
///
/// Example:
/// ```mbt nocheck
/// reset_runtime()
/// let app : App = elmish(
///   model=0,
///   view=fn(n : Int, emit : @cmd.Emit[Int]) -> Html {
///     @html.div([
///       @html.input(
///         id="q",
///         attrs=@html.Attrs::build()
///           .prevent_key_default(["Escape"])
///           .on_key(
///             "keydown",
///             @cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
///               if k.key() == "Escape" { emit(1) } else { @cmd.none }
///             }),
///           ),
///       ),
///       @html.span(id="esc", "esc=" + n.to_string()),
///     ])
///   },
///   update=fn(n : Int, msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
///     (n + msg, @cmd.none)
///   },
/// )
/// let s = app.mount_headless(width=260, height=100)
/// let _ = s.focus_id("q")
/// s.type_text("ab")
/// ignore(s.native_input_text("q")) // Some("ab")
/// let _ = s.key("", "Escape", 0)
/// ignore(s.native_input_text("q")) // still Some("ab"): native Escape skipped
/// ignore(s.texts()) // includes "esc=1": DOM keydown still ran
/// ignore(s.text_input_focused()) // true: native focus kept
/// s.free()
/// reset_runtime()
/// ```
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
/// Synthesises a key-up event on the focused node, forwards key release to a
/// desired-focused native island control, notifies `@sub.on_key_up`
/// subscriptions and flushes.
///
/// Parameters and behavior (`key_up`):
/// - `text`, `keysym` and `mods` build the `@common.Keyboard` with the same
///   rules as `Session::key` (`key()` is `text` when non-empty else `keysym`,
///   `code()` is `keysym`, modifier bits `1` Shift / `2` Ctrl / `4` Alt /
///   `8` Meta). Window mode calls `session.key_up("", e.keysym, e.mods)`;
///   passing `text = ""` for non-character keys makes `k.key()` equal `keysym`.
/// - DOM target `idx` matches `key` (node index `1` when `focus_path` is `None`
///   and nodes exist, otherwise `focus_index()`). Dispatches bubbling `keyup`
///   (`KeyData(k)`), running handler commands and `drain()` when a handler ran.
///   `stop_propagation` stops bubbling; `stop_plain_keydown` applies only to
///   `keydown`, not `keyup`.
/// - When `desired_focus_key()` is `Some` (focused native island control),
///   calls `st.host.key_release(keysym, mods)` (`native` result). Unlike `key`,
///   `key_up` does not apply `prevent_key_default` and does not insert text.
/// - Calls `emit_key_up(k)` to notify process-global `@sub.on_key_up` listeners
///   (shared with other live sessions) and `drain()`, then calls `self.flush()`.
///
/// Returns `a || b || native` — `true` when a DOM `keyup` handler ran, an
/// `on_key_up` listener fired, or the native key release returned `true`.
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
/// Resizes the headless viewport to `width` x `height` (`Int32` pixels),
/// notifies `on_resize` subscriptions and repaints.
///
/// Sets `self.width.val`/`self.height.val` (so `width()`/`height()` and layout
/// use the new size). When `self.raster.val` is currently `Some(r)` (headless
/// session with a live raster), frees `r` and, for positive `width` and
/// `height`, replaces it with `@kit.Raster::new(width, height)`. When `raster`
/// is `None` on a headless session (from `mount_headless`, such as after a
/// non-positive resize or non-positive mount size), a positive `resize`
/// allocates a fresh raster. Windowed sessions keep `raster` `None`. Then emits
/// global `emit_resize(width.to_double(), height.to_double())` to `@sub.on_resize`
/// listeners (with `@common.Viewport` `Double` fields, before `flush()`) and
/// calls `self.flush()`.
///
/// Behavior notes and caveats:
/// - Non-positive `width` or `height` (`<= 0`) on a live headless session still
///   updates `width()`/`height()`, frees the headless raster (so `pixels()`
///   returns `None`), runs layout/flush (hiding native controls at zero size)
///   and emits `resize`. A later positive `resize` on a still-live headless
///   session recreates the raster and repaints (`pixels()` returns `Some` of
///   `width * height * 4` bytes again).
/// - Calls after `Session::free()` are a no-op (returning before touching size,
///   raster or listeners) and cannot allocate or leak a new raster.
/// - On windowed sessions this does not resize the native OS window (their
///   `raster` stays `None`); native window resizes normally arrive through
///   `render_into`/`render_window_draw`, which update `width`/`height` from the
///   window rectangle and emit `resize` when the size changed.
/// - `on_resize` listeners are process-global, so other sessions' resize
///   listeners also receive the notification.
pub fn Session::resize(self : Session, width : Int32, height : Int32) -> Unit {
  if self.freed {
    return
  }
  self.width.val = width
  self.height.val = height
  match self.raster.val {
    Some(r) => {
      self.raster.val = None
      let _ = r.free()
      if width > 0 && height > 0 {
        self.raster.val = @kit.Raster::new(width, height)
      }
    }
    None => {
      if self.headless_raster && width > 0 && height > 0 {
        self.raster.val = @kit.Raster::new(width, height)
      }
    }
  }
  let _ = emit_resize(width.to_double(), height.to_double())
  self.flush()
}

///|
/// Simulates a window visibility change for `@sub.on_visibility_change`
/// subscriptions (`hidden = true` notifies subscribers with `true` meaning
/// "window became hidden", `false` means visible again).
///
/// Calls `emit_visibility_change(hidden)` (global listeners, shared with other
/// sessions) and calls `self.flush()` **only when at least one visibility
/// listener ran** (`if fired { self.flush() }`) — unlike most input helpers,
/// with no visibility listeners subscribed it returns without a repaint.
/// Does not set the root element's `hidden` attribute, does not hide/show the
/// native OS window and does not change `width()`/`height()` or layout.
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
/// Synthesises a wheel/scroll event at viewport pixel `(x, y)` (`Double`) with
/// wheel deltas `(dx, dy)` (`Double`), then flushes and returns whether handled.
///
/// Coordinate and payload details:
/// - Builds `@common.Scroll` with `offset = { x: dx, y: dy }` and
///   `width = height = 0.0` (`ScrollData(s)`): `s.offset_pos()` holds the wheel
///   deltas `(dx, dy)`, **not** the element's resulting scroll position (use
///   `scroll_of(id)` for that).
/// - Over a native input island control (enabled hit node with an island
///   control key, `on_island`): scrolls the native widget itself via
///   `st.host.wheel` with kit wheel notch `delta = -1` when `dy > 0.0`, `+1`
///   when `dy < 0.0`, else `0` (note inverted sign vs DOM scroll offset), marks
///   island `render_dirty` and does not scroll DOM containers (`scrolled = false`).
/// - Otherwise calls `apply_scroll_at(x, y, dx, dy)`: walks from the hit node up
///   through ancestors and adjusts the **first ancestor whose offset actually
///   changes** (`while idx > 0 && !changed`). Per axis, an ancestor is wheel-
///   scrollable only when `overflow_x`/`overflow_y` is `@style.Scroll`, or
///   `@style.Auto` with content extent exceeding box size by more than `0.5` px
///   (`overflow: hidden` is not wheel-scrolled here). Offsets are added
///   `cur + d` (so positive `dy` increases `scroll_y`) and clamped to
///   `0..max(0, extent - box_size)`; an inner container already at its clamp
///   limit leaves `changed` false so the walk continues to its parent.
/// - Always dispatches bubbling `"scroll"` and `"wheel"` (`ScrollData(s)`) at
///   `(x, y)` and notifies global `@sub.on_scroll` listeners (`emit_scroll(s)`),
///   regardless of whether an offset changed, then calls `self.flush()`.
///
/// Returns `a || w || b || scrolled || native` (`scroll`/`wheel` handlers,
/// `on_scroll` subscription, DOM scroll offset change or native wheel handling).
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
/// Programmatically scrolls the element with render-node `id` equal to `id`
/// (`id` attribute, or internal layout path) to `(sx, sy)` (`Double` pixels),
/// clamped to its content extent.
///
/// Behavior (`scroll_to`):
/// - Finds the first node in the flat render tree with `n.id == id`; returns
///   `false` when not found, when it matches index `0` (`found <= 0`, synthetic
///   root) or when the node is a `#text` leaf.
/// - Clamps `sx`/`sy` into `0.0 .. max(0.0, content_extent - box_size)` on each
///   axis (`scroll_content_extent` walks descendant boxes). Unlike `wheel` /
///   `apply_scroll_at`, `scroll_to` does **not** check `overflow` style before
///   storing an offset — use it on scroll containers (`overflow` `Scroll` or
///   `Auto`) for visible scrolling.
/// - Stores the clamped offset in `self.scroll.val` (keyed by node `path`) and
///   returns `true`. If the clamped target already equals the laid-out
///   `n.scroll_x`/`n.scroll_y`, returns `true` immediately after updating the
///   map **without** an extra `flush()`; otherwise calls `self.flush()`.
/// - Does **not** dispatch DOM `"scroll"` or emit `@sub.on_scroll` subscriptions
///   (unlike `wheel`, which dispatches both).
///
/// Example:
/// ```mbt nocheck
/// reset_runtime()
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(
///     @html.div(
///       id="list",
///       style=@style.Style::new().height(60.0).overflow(@style.Scroll),
///       [
///         @html.div(style=@style.Style::new().height(300.0), "item"),
///       ],
///     ),
///   )
/// })
/// let s = app.mount_headless(width=200, height=120)
/// ignore(s.scroll_to("list", 0.0, 80.0)) // true
/// ignore(s.scroll_of("list")) // Some((0.0, 80.0))
/// match s.scroll_bounds("list") {
///   Some((_, _, _, max_y)) => ignore(max_y)
///   None => ()
/// }
/// ignore(s.scroll_to("missing", 0.0, 10.0)) // false
/// s.free()
/// reset_runtime()
/// ```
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
/// Current stored scroll offset `(x, y)` (`Double`) of the first node with
/// render-node `id` equal to `id`, as `(Double, Double)?`, or `None` when no
/// node has that `id`.
///
/// Reads `self.scroll.val.get(n.path)` (defaulting to `Some((0.0, 0.0))` when
/// the element has never had a scroll offset stored). Reflects the current
/// stored map without calling `flush()`. See `scroll_bounds` for max extents.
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
/// Alias for `scroll_to(id, sx, sy)`: delegates directly and returns its `Bool`
/// result (`true` when target found and clamped offset stored, `false` when id
/// missing/root or a text node). Clamps immediately to scrollable content
/// extent and repaints via `scroll_to` unless the offset is unchanged. Does not
/// emit `scroll` DOM events or `on_scroll` subscriptions.
pub fn Session::scroll_offset(
  self : Session,
  id : String,
  sx : Double,
  sy : Double,
) -> Bool {
  self.scroll_to(id, sx, sy)
}

///|
/// Current scroll bounds `(scroll_x, scroll_y, max_x, max_y)` (`Double` tuple)
/// of the first node with render-node `id` equal to `id`, as
/// `(Double, Double, Double, Double)?`, or `None` when no node has that `id`.
///
/// `scroll_x`/`scroll_y` come from `self.scroll.val` (default `(0.0, 0.0)`), and
/// `max_x`/`max_y` are `max(0.0, extent - box_size)` computed from descendant
/// layout extents (`scroll_content_extent`). Reads state without calling
/// `flush()` and does not mutate any offset.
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
/// Advances the **virtual clock** by `ms` **milliseconds** (`Int32`, not
/// seconds and not wall time), then calls `self.flush()` once.
///
/// Calls global `tick(ms)` (`state.mbt`, return job count ignored) which, on the
/// shared process-global runtime:
/// - Adds `ms` to `now_ms()` only when `ms > 0` (`ms <= 0` leaves `now_ms`
///   unchanged and fires no `every` intervals).
/// - Decrements remaining `@cmd.delay(cmd, ms)` one-shot timers by `step` and
///   fires each timer whose remaining delay reaches `<= 0` (each one-shot timer
///   fires once and is removed).
/// - Advances `@sub.every` timers via `tick_every`: subtracts `ms` from
///   `remaining` and catches up in a `while remaining <= 0` loop (so `tick(200)`
///   on a 100 ms interval fires twice — at virtual t=100 and t=200; interval is
///   clamped to at least `1` ms).
/// - Emits one `@sub.on_animation_frame` notification with the current virtual
///   timestamp (`now_ms()` as `Double`) — this runs even when `ms <= 0`.
/// - Calls `drain()` to run queued update jobs, one pass of after-render effects
///   and jobs they enqueue (bounded by `max_steps` = 10000 to break update loops).
///
/// Then `self.flush()` recomputes styles/layout (sampling CSS transitions and
/// keyframes at the new virtual `now_ms()`) and paints/prepares this session.
///
/// Headless determinism rules:
/// - Models, `update`, `view` and stories must read virtual time (`now_ms()` or
///   animation-frame timestamps), never OS wall-clock time, and avoid unseeded
///   randomness in `view`/stories.
/// - Prefer one large `s.tick(59000)` for long waits over hundreds of tiny ticks
///   and write model timers as single-pass `now >= due_at` settlement rather
///   than per-tick state stepping.
/// - The clock, `delay` timers, `every` timers and `on_animation_frame` listeners
///   are **process-global**: `s1.tick(ms)` also updates models of other live
///   `elmish` cells whose timers/subscriptions fire, but only calls `flush()` on
///   `s1` (call `flush()` on another session if you also inspect its pixels).
///   Call `reset_runtime()` between isolated tests for a clean clock starting at 0.
/// - `Story::shot` (demo support package) calls `session.flush()` once more
///   before reading pixels, even after `Story::tick` already flushed.
///
/// Example:
/// ```mbt nocheck
/// reset_runtime()
/// let app : App = elmish(
///   model=0,
///   view=fn(n : Int, emit : @cmd.Emit[Int]) -> Html {
///     @html.div([
///       @html.span(n.to_string()),
///       @html.button(id="start", on_click=emit(0), "Start"),
///     ])
///   },
///   update=fn(n : Int, msg : Int, emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
///     if msg == 0 {
///       (n, @cmd.delay(emit(1), 100))
///     } else {
///       (n + msg, @cmd.none)
///     }
///   },
/// )
/// let s = app.mount_headless(width=200, height=80)
/// ignore(s.click_id("start"))
/// ignore(s.texts()) // ["0"]
/// s.tick(99)
/// ignore(s.texts()) // still ["0"]
/// s.tick(1)
/// ignore(s.texts()) // now ["1"]
/// s.free()
/// reset_runtime()
/// ```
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
/// Runs the app in a native BUI window and **blocks** in the native event loop
/// until the loop exits.
///
/// Signature/defaults: `title? : String` (default `"rabbita_bui"`), `width?` and
/// `height?` (`Int32`, defaults `640` and `480` pixels), `theme?` (default
/// `@style.Theme::dark()`); `gpu`, `resizable` and `scale` are accepted for
/// source compatibility and currently ignored. The virtual root is painted by a
/// `"custom"` node that fills the window using kit's window raster (no session
/// offscreen raster, so `session.pixels()` is `None`).
///
/// Implementation (`run`): calls `self.mount_window(...)`; on `Some(host)` runs
/// `@kit.run_event_loop()` and then `host.free()` (which frees window, context,
/// node tree and session and calls `@kit.text_sync()`); on `None` returns
/// immediately without entering the loop. `on_close` always allows close.
///
/// Timers and clock: `@sub.every` subscriptions and `@cmd.delay` timers are
/// serviced by native kit timers armed on demand (`window_wake_delay`), so the
/// window sleeps with zero timer wakeups when no timer, CSS animation or
/// `on_animation_frame` subscription is active. Virtual time advances from real
/// monotonic elapsed milliseconds inside `event`/`on_timer` (never inside `draw`).
///
/// Event loops and async IO:
/// - Use `mount_window` (returning `WindowHost?`) instead of `run` when you own
///   an external main-thread message loop and want non-blocking `pump()`.
/// - For `moonbitlang/core/async` coroutine IO (HTTP, sockets, files) alongside
///   a native window, use `justjavac/bui-rabbita/async_window`'s `run_window` (package
///   `justjavac/bui-rabbita/async_window`) instead of `run`. Call `run_window`
///   synchronously before any `async` suspension (first statement of `async fn
///   main`, or right after purely synchronous CLI branches that return without
///   running default-loop async work). On default `App::run`, `@cmd.effect` /
///   `perform` / `attempt` block the UI thread until the async function returns.
///
/// CLI capture via `App::run_cli` (defined in `cli.mbt`, synchronous — never
/// starts an async event loop): `app.run_cli(title?=..., width?=..., height?=...,
/// theme?=..., story?=..., frames?=...)` resolves flags from process args with
/// precedence `--frames DIR` > `--storyboard DIR` > `--screenshot FILE` > `run()`:
/// - `--size WxH` (positive ints separated by `x` or `X`) overrides `width`/
///   `height` (`Int` defaults `640`/`480`) for headless captures and the fallback
///   window; malformed values fall back to `width`/`height`.
/// - `--storyboard DIR` creates `DIR`, mounts a headless session and calls
///   `story(session, dir)` (or saves `dir/00-initial.png` when `story` is omitted),
///   then frees the session and calls `@kit.text_sync()`. The session passed to
///   `story` is owned by `run_cli` — use `s.save_png(...)` inside `story` and do
///   not rely on it after `story` returns (`save_png` does not create custom
///   subdirectories for you).
/// - `--screenshot FILE` creates parent directories of `FILE`, mounts headlessly,
///   saves the initial frame (`save_png`) and frees the session (does not call
///   `story`).
/// - `--frames DIR` creates `DIR` and calls `frames(dir)` when `frames` is given
///   — `frames` receives **only `dir`**, not a session: mount and free your own
///   session(s) inside `frames` (and call `@kit.text_sync()` before process exit).
///   Without a `frames` callback it prints a warning and writes zero files.
///
/// Example:
/// ```mbt nocheck
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(
///     @html.div(id="view", style=@style.Style::new().width(200.0), "capture me"),
///   )
/// })
/// app.run_cli(
///   title="Capture demo",
///   width=640,
///   height=480,
///   story=fn(s : Session, dir : String) -> Unit {
///     // `s` is mounted and freed by `run_cli`; save into `dir` (which exists).
///     ignore(s.click_id("view"))
///     s.tick(16)
///     ignore(s.save_png(dir + "/01-after-click.png"))
///   },
///   frames=fn(dir : String) -> Unit {
///     // `--frames DIR` passes only `dir` — mount and free your own session.
///     let s = app.mount_headless(width=640, height=480)
///     let mut i = 0
///     while i < 3 {
///       s.tick(16)
///       ignore(s.save_png(dir + "/frame-" + i.to_string() + ".png"))
///       i = i + 1
///     }
///     s.free()
///     @kit.text_sync()
///   },
/// )
/// ```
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
/// Rabbita-compatible mount entry point: calls `self.run()` with default window
/// parameters (default title, `640` x `480`, dark theme) and blocks in the native
/// event loop until it exits, freeing the internal host on return.
///
/// Kept under the `mount` name so ported Rabbita entry points (`app.mount("app")`)
/// keep compiling. The desktop runtime has no DOM container, so `element_id` is
/// accepted for source compatibility and ignored (`let _ = element_id`). To
/// choose title, size or theme, call `run(title=..., width=..., height=...)` (or
/// `run_cli` for `--size`/`--screenshot` flags) instead of `mount`.
pub fn App::mount(self : App, element_id : String) -> Unit {
  let _ = element_id
  self.run()
}

///|
/// Rabbita-compatible hydrate entry point: calls `self.run()` with default
/// window parameters and blocks in the native event loop.
///
/// There is no server-rendered DOM to attach to on the desktop native runtime,
/// so no SSR hydration occurs — this mounts the app fresh in a native window
/// (identical to `run()`) and frees the internal `WindowHost` when the loop
/// exits. Prefer `run`, `mount_window` or `mount_headless` in new code.
pub fn App::hydrate(self : App) -> Unit {
  self.run()
}

