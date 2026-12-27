// Window handle, callbacks, window-manager keys and the message loop
// (C: BK_window_*, BK_WINDOW_AREA_*, BK_PROGRESS_*).

///|
/// What a `WindowCallbacks.hit_test` reports for a point of a custom title
/// bar (`BK_WINDOW_AREA_*`).
pub(all) enum WindowArea {
  /// Application content area (`BK_WINDOW_AREA_CLIENT`, `0`).
  Client
  /// Draggable title-bar region that moves the window (`1`).
  Drag
  /// Minimize button hit area (`2`).
  Min
  /// Maximize/restore hit area (`3`).
  Max
  /// Close button hit area (`4`).
  Close
}

///|
/// Returns the C `BK_WINDOW_AREA_*` integer (`0` client .. `4` close).
pub fn WindowArea::to_int(self : WindowArea) -> Int {
  match self {
    Client => 0
    Drag => 1
    Min => 2
    Max => 3
    Close => 4
  }
}

///|
/// Decodes a `BK_WINDOW_AREA_*` integer (`1..4` map to Drag/Min/Max/Close; else `Client`).
pub fn WindowArea::from_int(v : Int) -> WindowArea {
  match v {
    1 => Drag
    2 => Min
    3 => Max
    4 => Close
    _ => Client
  }
}

///|
/// Taskbar progress state (`BK_PROGRESS_*`).
pub(all) enum ProgressState {
  /// Taskbar progress hidden (`BK_PROGRESS_NONE`, `0`).
  None
  /// Determinate progress bar at `fraction` (`1`).
  Normal
  /// Busy marquee with no known value (`2`).
  Indeterminate
  /// Paused progress state (`3`).
  Paused
  /// Error progress state (`4`).
  Error
}

///|
/// Returns the C `BK_PROGRESS_*` integer (`0` none .. `4` error).
pub fn ProgressState::to_int(self : ProgressState) -> Int {
  match self {
    None => 0
    Normal => 1
    Indeterminate => 2
    Paused => 3
    Error => 4
  }
}

///|
/// Callbacks a `Window` can have. Every handler is optional: `on_close` defaults
/// to closing (return `false` to keep the window open) and `hit_test` defaults to
/// `WindowArea::Client`; other callbacks default to no-ops.
pub(all) struct WindowCallbacks {
  /// Called when a timer from `Window::timer` fires; `id` is the timer id.
  on_timer : ((Window, Int) -> Unit)?
  /// Called on close request: return `true` to close (default) or `false` to keep open.
  on_close : ((Window) -> Bool)?
  /// Called right before a requested frame renders (see `Window::request_frame`).
  on_frame : ((Window) -> Unit)?
  /// Called on keyboard focus change (`active` = `true` on focus, `false` on blur).
  on_focus : ((Window, Bool) -> Unit)?
  /// Custom title-bar hit test at `(x, y)` in physical pixels (`WindowArea`).
  hit_test : ((Window, Int, Int) -> WindowArea)?
}

///|
/// Builds `WindowCallbacks` from optional handlers (`None` handlers use the struct defaults).
pub fn WindowCallbacks::new(
  on_timer? : (Window, Int) -> Unit,
  on_close? : (Window) -> Bool,
  on_frame? : (Window) -> Unit,
  on_focus? : (Window, Bool) -> Unit,
  hit_test? : (Window, Int, Int) -> WindowArea
) -> WindowCallbacks {
  { on_timer, on_close, on_frame, on_focus, hit_test }
}

///|
/// A kit window (`BKWindow`). Owned windows come from `Window::new`; the
/// handles passed to callbacks (and other borrowed handles) must not be
/// freed.
///
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let ctx = Context::new(root)
/// let win = Window::new(ctx, "Demo", 640, 480).unwrap()
/// win.show()
/// run_event_loop()
/// let _ = win.free()
/// ```
pub struct Window {
  priv inner : @bui.Window
  priv owned : Bool
}

///|
fn window_wrap(inner : @bui.Window, owned : Bool) -> Window {
  { inner, owned }
}

///|
/// The underlying `@bui` handle (escape hatch).
pub fn Window::raw(self : Window) -> @bui.Window {
  self.inner
}

///|
/// C: `int BK_window_supported(void)`
///
/// Whether this build can open real windows (`0` in headless builds).
pub fn window_supported() -> Bool {
  @bui.window_supported() != 0
}

///|
/// C: `BKWindow * BK_window_new(BKContext * ctx, const char * title, int width, int height)`
///
/// Opens a window showing `ctx`'s tree, or `None` when the platform cannot
/// open one. The context stays borrowed: free the window before the context.
pub fn Window::new(ctx : Context, title : String, width : Int, height : Int) -> Window? {
  if width <= 0 || height <= 0 {
    return None
  }
  match @bui.window_new(ctx.inner, title, width, height) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// C: `void BK_window_free(BKWindow * win)`
///
/// Closes and frees an owned window (its callbacks are dropped first). A
/// borrowed handle is a no-op returning `false`.
pub fn Window::free(self : Window) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.window_forget_callbacks(self.inner)
    @bui.window_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// C: `void BK_window_set_callbacks(BKWindow * win, const BKWindowCallbacks * cb)`
///
/// Installs (or clears with `None`) the window callbacks.
pub fn Window::set_callbacks(self : Window, cbs : WindowCallbacks?) -> Unit {
  match cbs {
    Some(c) => {
      let ops : @bui.WindowCallbacksOps = {
        on_timer: Some(fn(w : @bui.Window, id : Int) {
          match c.on_timer {
            Some(f) => f(window_wrap(w, false), id)
            None => ()
          }
        }),
        on_close: Some(fn(w : @bui.Window) -> Bool {
          match c.on_close {
            Some(f) => f(window_wrap(w, false))
            None => true
          }
        }),
        on_frame: Some(fn(w : @bui.Window) {
          match c.on_frame {
            Some(f) => f(window_wrap(w, false))
            None => ()
          }
        }),
        on_focus: Some(fn(w : @bui.Window, active : Bool) {
          match c.on_focus {
            Some(f) => f(window_wrap(w, false), active)
            None => ()
          }
        }),
        hit_test: Some(fn(w : @bui.Window, x : Int, y : Int) -> Int {
          match c.hit_test {
            Some(f) => f(window_wrap(w, false), x, y).to_int()
            None => 0
          }
        }),
      }
      @bui.window_set_callbacks(self.inner, Some(ops))
    }
    None => @bui.window_set_callbacks(self.inner, None)
  }
}

///|
/// C: `void BK_window_show(BKWindow * win)`
pub fn Window::show(self : Window) -> Unit {
  @bui.window_show(self.inner)
}

///|
/// C: `void BK_window_close(BKWindow * win)`
pub fn Window::close(self : Window) -> Unit {
  @bui.window_close(self.inner)
}

///|
/// C: `int BK_window_is_open(const BKWindow * win)`
pub fn Window::is_open(self : Window) -> Bool {
  @bui.window_is_open(self.inner) != 0
}

///|
/// C: `void BK_window_set_title(BKWindow * win, const char * title)`
pub fn Window::set_title(self : Window, title : String) -> Unit {
  @bui.window_set_title(self.inner, title)
}

///|
/// C: `void BK_window_set_size(BKWindow * win, int width, int height)`
pub fn Window::set_size(self : Window, width : Int, height : Int) -> Unit {
  @bui.window_set_size(self.inner, width, height)
}

///|
/// C: `void BK_window_get_size(const BKWindow * win, int * r_width, int * r_height)`
pub fn Window::get_size(self : Window) -> Size {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  @bui.window_get_size(self.inner, w, h)
  { w: w[0], h: h[0] }
}

///|
/// C: `BuiRaster * BK_window_raster(BKWindow * win)`
///
/// The window's frame buffer (borrowed: do not free it).
pub fn Window::raster(self : Window) -> Raster? {
  match @bui.window_raster(self.inner) {
    Some(inner) => Some({ inner, owned: false })
    None => None
  }
}

///|
/// C: `void BK_window_set_gpu(BKWindow * win, int on)`
pub fn Window::set_gpu(self : Window, on : Bool) -> Unit {
  @bui.window_set_gpu(self.inner, if on { 1 } else { 0 })
}

///|
/// C: `int BK_window_gpu(const BKWindow * win)`
pub fn Window::gpu(self : Window) -> Bool {
  @bui.window_gpu(self.inner) != 0
}

///|
/// C: `int BK_window_frames(const BKWindow * win)`
///
/// Frames presented so far.
pub fn Window::frames(self : Window) -> Int {
  @bui.window_frames(self.inner)
}

///|
/// C: `void BK_window_render_now(BKWindow * win)`
pub fn Window::render_now(self : Window) -> Unit {
  @bui.window_render_now(self.inner)
}

///|
/// C: `int BK_window_timer(BKWindow * win, int ms)`
///
/// Calls `on_timer(id)` after `ms` milliseconds; returns the timer id (`-1`
/// on failure).
pub fn Window::timer(self : Window, ms : Int) -> Int {
  @bui.window_timer(self.inner, ms)
}

///|
/// C: `void BK_window_cancel_timer(BKWindow * win, int id)`
pub fn Window::cancel_timer(self : Window, id : Int) -> Unit {
  @bui.window_cancel_timer(self.inner, id)
}

///|
/// C: `void BK_window_request_frame(BKWindow * win, int vsync)`
///
/// Asks for a frame: `on_frame` runs before it is drawn.
pub fn Window::request_frame(self : Window, vsync : Bool) -> Unit {
  @bui.window_request_frame(self.inner, if vsync { 1 } else { 0 })
}

///|
/// C: `void BK_window_wm(BKWindow * win, const char * key, double a, double b)`
///
/// Window-manager request. Keys: `"pos"`, `"minsize"`, `"maxsize"`,
/// `"resizable"`, `"topmost"`, `"alpha"`, `"override"`, `"state"`, `"lift"`,
/// `"lower"`, `"focus"`, `"move"`, `"transparent"`, `"layer"`, `"anchor"`.
pub fn Window::wm(self : Window, key : String, a : Double, b : Double) -> Unit {
  @bui.window_wm(self.inner, key, a, b)
}

///|
/// C: `int BK_window_wm_get(BKWindow * win, const char * key, double * r_a, double * r_b)`
///
/// Window-manager query. Keys: `"pos"`, `"state"`, `"screen"`, `"pointer"`,
/// `"scale"`. Returns `None` when the key is unknown.
pub fn Window::wm_get(self : Window, key : String) -> (Double, Double)? {
  let a : FixedArray[Double] = [0.0]
  let b : FixedArray[Double] = [0.0]
  if @bui.window_wm_get(self.inner, key, a, b) != 0 {
    Some((a[0], b[0]))
  } else {
    None
  }
}

///|
/// Typed shorthand for `wm("minsize", w, h)`: requests a minimum window size
/// of `(w, h)` in pixels (`w`, `h` integers; honored per window manager).
///
/// ```mbt nocheck
/// win.set_min_size(1120, 700)
/// ```
pub fn Window::set_min_size(self : Window, w : Int32, h : Int32) -> Unit {
  self.wm("minsize", w.to_double(), h.to_double())
}

///|
/// Typed shorthand for `wm("maxsize", w, h)`: requests a maximum window size
/// of `(w, h)` in pixels.
pub fn Window::set_max_size(self : Window, w : Int32, h : Int32) -> Unit {
  self.wm("maxsize", w.to_double(), h.to_double())
}

///|
/// Typed shorthand for `wm("topmost", on, 0)`: keeps the window above normal
/// windows (`true`) or restores normal z-order (`false`).
pub fn Window::set_topmost(self : Window, on : Bool) -> Unit {
  self.wm("topmost", if on { 1.0 } else { 0.0 }, 0.0)
}

///|
/// Typed shorthand for `wm("alpha", alpha, 0)`: requests window opacity from
/// `0.0` (transparent) to `1.0` (opaque; C clamps values outside this range).
/// Requires a platform window compositor/layered-window path to show effect.
pub fn Window::set_opacity(self : Window, alpha : Double) -> Unit {
  self.wm("alpha", alpha, 0.0)
}

///|
/// C: `int BK_window_set_progress(BKWindow * win, int state, float fraction)`
///
/// Taskbar progress (`BK_SHELL_PROGRESS` builds); returns `0` when the
/// platform has no taskbar progress.
pub fn Window::set_progress(self : Window, state : ProgressState, fraction : Double) -> Bool {
  @bui.window_set_progress(self.inner, state.to_int(), Float::from_double(fraction)) != 0
}

// ---- message loop ----------------------------------------------------------

///|
/// C: `void BK_window_run(void)`
///
/// Runs the message loop until the last window closes or `quit()` is called.
pub fn run_event_loop() -> Unit {
  @bui.window_run()
}

///|
/// C: `int BK_window_pump(void)`
///
/// Pumps pending messages once; returns the number of currently open windows.
pub fn pump() -> Int {
  @bui.window_pump()
}

///|
/// C: `void BK_window_quit(void)`
pub fn quit() -> Unit {
  @bui.window_quit()
}

///|
/// C: `void BK_window_set_stop_check(int (*stop)(void))`
///
/// The message loop stops when `cb` returns `true` (`None` removes the check).
pub fn set_stop_check(cb : (() -> Bool)?) -> Unit {
  @bui.window_set_stop_check(cb)
}

///|
/// C: `int BK_window_wake_init(void (*cb)(void))`
///
/// Installs (`Some(cb)`) or removes (`None`) the cross-thread wake callback:
/// after `BK_window_wake()` is called from another thread, the message loop
/// invokes `cb` on the loop thread soon (calls are coalesced, also during modal
/// move/resize loops). C stores `cb` as `void (*)(void)`, so `cb`'s `Int` return
/// value is ignored. Returns C `BK_window_wake_init`'s platform status value.
pub fn wake_init(cb : (() -> Int)?) -> Int {
  @bui.window_wake_init(cb.map(fn(f) { fn() -> Int { f() } }))
}

///|
/// C: `void BK_window_wake(void)`
///
/// Wakes a sleeping message loop.
pub fn wake() -> Unit {
  @bui.window_wake()
}

///|
/// C: `void BK_window_set_keep_alive(int on)`
///
/// Keeps the process alive while no window is open.
pub fn set_keep_alive(on : Bool) -> Unit {
  @bui.window_set_keep_alive(if on { 1 } else { 0 })
}
