// Window handle, callbacks, window-manager keys and the message loop
// (C: BK_window_*, BK_WINDOW_AREA_*, BK_PROGRESS_*).

///|
/// Hit-test result reported by `WindowCallbacks.hit_test` for a point in a
/// custom-drawn title bar (`BK_WINDOW_AREA_*`, integer codes `0..4`).
///
/// On Windows this callback is only consulted for windows in override mode `2`
/// (`win.wm("override", 2.0, 0.0)`, app-drawn title bar). `Drag` maps to
/// `HTCAPTION` (the OS moves the window), `Max` maps to `HTMAXBUTTON` (system
/// maximize button / Windows 11 snap layouts), and `Client`, `Min` and `Close`
/// all map to `HTCLIENT` so minimize and close buttons drawn by the app receive
/// ordinary kit client-area input. On X11, Wayland and macOS non-zero
/// `"override"` simply makes a borderless window and `hit_test` is never called.
pub(all) enum WindowArea {
  /// App content area (`BK_WINDOW_AREA_CLIENT`, `0`): normal kit input handling.
  Client
  /// Draggable title-bar region (`BK_WINDOW_AREA_DRAG`, `1`): on Windows maps to
  /// `HTCAPTION` so dragging moves the window.
  Drag
  /// Minimize button region (`BK_WINDOW_AREA_MIN`, `2`): maps to `HTCLIENT` on
  /// Windows, leaving the click to the app's own kit button.
  Min
  /// Maximize/restore button region (`BK_WINDOW_AREA_MAX`, `3`): maps to
  /// `HTMAXBUTTON` on Windows so the system shows snap layouts.
  Max
  /// Close button region (`BK_WINDOW_AREA_CLOSE`, `4`): maps to `HTCLIENT` on
  /// Windows, leaving the click to the app's own kit button.
  Close
}

///|
/// Returns the `BK_WINDOW_AREA_*` integer code: `0` for `Client`, `1` for `Drag`,
/// `2` for `Min`, `3` for `Max` and `4` for `Close`.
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
/// Decodes a `BK_WINDOW_AREA_*` integer code: `1`, `2`, `3` and `4` map to
/// `Drag`, `Min`, `Max` and `Close`; every other value (`0`, negative numbers or
/// unknown codes) maps to `Client`.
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
/// Taskbar / dock icon progress state (`BK_PROGRESS_*`, codes `0..4`). Pass to
/// `Window::set_progress` together with a `0.0..1.0` fraction.
pub(all) enum ProgressState {
  /// Progress hidden (`BK_PROGRESS_NONE`, `0`): removes taskbar/Dock progress.
  None
  /// Determinate progress (`BK_PROGRESS_NORMAL`, `1`): shows `fraction`.
  Normal
  /// Busy progress with no known fraction (`BK_PROGRESS_INDETERMINATE`, `2`):
  /// marquee on Windows; `fraction` is ignored.
  Indeterminate
  /// Paused determinate progress (`BK_PROGRESS_PAUSED`, `3`): shows `fraction`
  /// in paused styling.
  Paused
  /// Error determinate progress (`BK_PROGRESS_ERROR`, `4`): shows `fraction` in
  /// error styling (launcher urgent flag on Linux).
  Error
}

///|
/// Returns the `BK_PROGRESS_*` integer code (`0` `None`, `1` `Normal`,
/// `2` `Indeterminate`, `3` `Paused`, `4` `Error`).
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
/// Optional window event handlers for a `Window`, installed with
/// `Window::set_callbacks`.
///
/// Every field is an optional closure. When a `WindowCallbacks` is installed
/// with `Window::set_callbacks(Some(cbs))`, a `None` field uses these defaults:
/// `on_close` returns `true` (close is allowed), `hit_test` returns
/// `WindowArea::Client` and the other handlers do nothing. Passing `None` to
/// `Window::set_callbacks` clears all handlers to C `NULL` (same close and
/// hit-test defaults).
///
/// Lifetime and threading rules:
/// - Closures are kept alive by the `@bui` binding until replaced on the same
///   window, cleared with `Window::set_callbacks(win, None)` (unqualified
///   `win.set_callbacks(None)`), or dropped by `Window::free`.
/// - Callbacks run on the window message-loop thread (main thread on macOS).
/// - The `Window` passed to every handler is **borrowed** (its wrapper has
///   `owned == false` and `w.raw().is_owned()` is `false`). Do not free it;
///   `w.free()` on it is a safe no-op returning `false`. Never store it for use
///   after the window is closed or freed.
pub(all) struct WindowCallbacks {
  /// Called when a one-shot timer started with `Window::timer` elapses, as
  /// `(win, id)` where `win` is borrowed and `id` is the timer id returned by
  /// `Window::timer`. Default is a no-op.
  on_timer : ((Window, Int) -> Unit)?
  /// Called when the user requests closing the window (close button, window
  /// manager close request, or Cmd+Q on macOS). Return **`true` to allow closing**
  /// or **`false` to keep the window open**. MoonBit maps this directly to C's
  /// `int` convention (`true` becomes C `1` = allow close, `false` becomes C `0`
  /// = keep open); `true` never means "cancel close". `None` defaults to `true`.
  /// Programmatic `Window::close()` and `Window::free()` bypass `on_close`.
  on_close : ((Window) -> Bool)?
  /// Called right before a frame requested with `Window::request_frame` is
  /// rendered. Rebuild UI state here so changes join the frame being drawn.
  /// Default is a no-op.
  on_frame : ((Window) -> Unit)?
  /// Called when the native window gains (`active == true`) or loses
  /// (`active == false`) keyboard activation/focus. Default is a no-op.
  on_focus : ((Window, Bool) -> Unit)?
  /// Custom title-bar hit test as `(win, x, y)` where `x` and `y` are physical
  /// pixels relative to the client-area origin (after OS border hit tests). Only
  /// called on Windows when `win.wm("override", 2.0, 0.0)` is set. `None`
  /// defaults to `WindowArea::Client`.
  hit_test : ((Window, Int, Int) -> WindowArea)?
}

///|
/// Builds a `WindowCallbacks` record from optional named handlers. Any handler
/// left out is `None` and therefore uses the default behavior described on
/// `WindowCallbacks` (close allowed, `Client` hit test, no-op for the rest).
///
/// Example:
/// ```mbt nocheck
/// if window_supported() {
///   let root = Node::new(NodeKind::Frame).unwrap()
///   let ctx = Context::new(root)
///   match Window::new(ctx, "Callbacks", 800, 600) {
///     Some(win) => {
///       let cbs = WindowCallbacks::new(
///         on_close=fn(_w : Window) -> Bool { true },
///         on_timer=fn(_w : Window, _id : Int) -> Unit { () },
///         on_frame=fn(_w : Window) -> Unit { () },
///         on_focus=fn(_w : Window, _active : Bool) -> Unit { () },
///         hit_test=fn(_w : Window, x : Int, y : Int) -> WindowArea {
///           if y < 32 && x > 40 {
///             WindowArea::Drag
///           } else {
///             WindowArea::Client
///           }
///         },
///       )
///       win.set_callbacks(Some(cbs))
///       win.wm("override", 2.0, 0.0)
///       let id = win.timer(250)
///       win.cancel_timer(id)
///       win.set_callbacks(None)
///       let _ = win.free()
///     }
///     None => ()
///   }
///   let _ = ctx.free()
///   let _ = root.free()
/// }
/// ()
/// ```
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
/// A native kit window (`BKWindow`) displaying a `Context`'s node tree.
///
/// Owned windows are created with `Window::new` and released with `Window::free`.
/// Handles passed to `WindowCallbacks` (and other borrowed handles) are not
/// owned and `free()` on them is a no-op returning `false`.
///
/// The window borrows its `Context` (and therefore the tree rooted at that
/// context's root node) and owns its internal back-buffer `Raster`. Always
/// release resources in this order:
/// 1. `win.free()` for each window using `ctx`;
/// 2. `ctx.free()`;
/// 3. `root.free()` (after freeing the context that borrows it).
/// Never free `ctx` while a `Window` on it is still unfreed, and never use the
/// borrowed raster from `win.raster()` after `win.free()`.
///
/// Windows start hidden after `Window::new`; call `win.show()` to display one.
/// Use `run_event_loop()` for a blocking application loop, or `pump()` in a
/// custom loop. All window and kit calls run on the UI thread (main thread on
/// macOS).
///
/// Example:
/// ```mbt nocheck
/// if window_supported() {
///   let root = Node::new(NodeKind::Frame).unwrap()
///   let ctx = Context::new(root)
///   ctx.set_host(Some(Host::new(request=fn() -> Unit { () })))
///   match Window::new(ctx, "Demo", 640, 480) {
///     Some(win) => {
///       win.set_title("Demo Window")
///       win.show()
///       win.request_frame(true)
///       run_event_loop()
///       ignore(win.frames())
///       let _ = win.free()
///     }
///     None => ()
///   }
///   let _ = ctx.free()
///   let _ = root.free()
/// }
/// ()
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
/// Returns the underlying owned `@bui.Window` handle (escape hatch). The box
/// reports `is_owned() == true` for windows created by `Window::new`; freeing it
/// directly through `@bui` bypasses `@kit`'s callback cleanup, so prefer
/// `Window::free()` for normal teardown.
pub fn Window::raw(self : Window) -> @bui.Window {
  self.inner
}

///|
/// Returns `true` when this build has a native window backend that can open OS
/// windows right now (`BK_window_supported() != 0`):
/// - Windows (Win32): `true` on desktop builds.
/// - Linux: `true` when an X11 display or a Wayland compositor connection is
///   available.
/// - macOS: `true` only on the main thread (AppKit requirement).
/// - Android: `true` once the Android activity host has been initialized.
/// - Headless / null builds without a native window host: `false`.
///
/// Always check this before `Window::new` when running in environments that may
/// be headless. A `true` result does not guarantee a specific window creation
/// succeeds (`Window::new` can still return `None`).
///
/// C: `int BK_window_supported(void)`
pub fn window_supported() -> Bool {
  @bui.window_supported() != 0
}

///|
/// Creates an owned native window (`BKWindow`) that displays and drives
/// `ctx`'s node tree, returning `None` on failure.
///
/// Creation rules and units:
/// - Returns `None` immediately when `width <= 0` or `height <= 0` (checked in
///   `@kit`), or when `BK_window_new` fails (headless/unsupported backend, off
///   the main thread on macOS, or OS window creation failure).
/// - `title` is the UTF-8 window title; `width` and `height` are the initial
///   **client-area size in logical (UI-scaled) pixels** (physical pixel size is
///   roughly `width * scale`, where `scale` is the window DPI/UI scale).
/// - The window is created hidden/unmapped on Win32, X11 and macOS; call
///   `Window::show` to make it visible.
/// - `Window` **borrows `ctx`** and owns its internal frame raster (`Window::raster`).
///   Creating the window installs the window's `BKHost` services on `ctx`
///   (cursor, warp, clipboard, tooltip timer, redraw requests) and saves the
///   previous host; `ctx`'s earlier host `emit` callback is kept and still
///   receives kit `Event`s (so set `ctx.set_host` before `Window::new` to observe
///   menu `Call` events). Use one `Window` per `Context`.
/// - C also calls `BK_set_scale(win->scale)` so kit UI scale matches the window.
///
/// Freeing order is strict: free the window (`win.free()`) **before** freeing
/// `ctx` and **before** freeing `root` — `BK_window_free` writes back to
/// `win->ctx` to restore the previous host. See `Window` for a complete example.
///
/// C: `BKWindow * BK_window_new(BKContext * ctx, const char * title, int width, int height)`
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
/// Destroys the native window if it is still open and frees the owned
/// `BKWindow` struct, its timers and its internal raster. Returns `true` when
/// this call freed an owned live handle, or `false` without side effects for a
/// borrowed handle or an already-freed handle.
///
/// Details:
/// - Drops this window's MoonBit callback closures from the `@bui` registry
///   (`window_forget_callbacks`) before calling C `BK_window_free`.
/// - Restores `ctx`'s previous `BKHost` callbacks and frees the raster returned
///   by `Window::raster` — never use or free that raster afterwards.
/// - Bypasses `on_close` (it does not ask permission to close).
/// - Does **not** free `ctx` or its root node: afterwards call `ctx.free()` and
///   then `root.free()` in that order. Calling `win.free()` twice is safe
///   (the second call returns `false`).
///
/// C: `void BK_window_free(BKWindow * win)`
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
/// Installs `Some(cbs)` as this window's callbacks, or clears them all when
/// passed `None`.
///
/// When `Some(cbs)` is given, all five C callback pointers are installed and
/// each trampoline calls the corresponding optional MoonBit closure in `cbs`
/// (falling back to its `WindowCallbacks` default when a field is `None`). When
/// `None` is passed, C's `BKWindowCallbacks` are all zeroed (`NULL`) and the
/// MoonBit closure registry entry for this window is removed. A later call on
/// the same window replaces both the previous C callbacks and the previous
/// MoonBit closures. `Window::free` also removes the registry entry.
///
/// Every `Window` argument delivered to a callback is a fresh **borrowed**
/// wrapper (`owned = false`); use it only inside the callback or keep it without
/// ever calling `free()` on it.
///
/// C: `void BK_window_set_callbacks(BKWindow * win, const BKWindowCallbacks * cb)`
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
/// Shows (maps / orders front) the native window and requests an initial paint.
/// Windows are created hidden/unmapped by `Window::new`, so call `show()` before
/// entering `run_event_loop()`. No-op when the native window handle is already
/// gone. On Wayland the surface maps with its first rendered buffer after the
/// compositor configure.
///
/// C: `void BK_window_show(BKWindow * win)`
pub fn Window::show(self : Window) -> Unit {
  @bui.window_show(self.inner)
}

///|
/// Closes the native window immediately (destroys the OS window handle without
/// consulting `WindowCallbacks.on_close`). Afterwards `is_open()` returns
/// `false` and the process open-window count drops by one, so `run_event_loop`
/// exits when no windows remain (unless keep-alive is set).
///
/// `close()` does **not** free the C `BKWindow` struct or its raster and does
/// **not** release MoonBit callback closures — still call `win.free()` (before
/// `ctx.free()`) to release them. Idempotent once the native handle is gone.
/// Compare user-initiated close requests, which do run `on_close`.
///
/// C: `void BK_window_close(BKWindow * win)`
pub fn Window::close(self : Window) -> Unit {
  @bui.window_close(self.inner)
}

///|
/// Returns `true` while the window still has a live native window handle
/// (not closed by the user, `close()` or `free()`), and `false` once the native
/// window has been destroyed. A `false` result does not mean the C `BKWindow`
/// wrapper struct has been freed — `win.free()` is still required.
///
/// C: `int BK_window_is_open(const BKWindow * win)`
pub fn Window::is_open(self : Window) -> Bool {
  @bui.window_is_open(self.inner) != 0
}

///|
/// Sets the native window title from UTF-8 `title` (`""` for an empty title) and
/// updates the window's accessibility title where supported. No-op on the
/// native handle when the window is already closed.
///
/// C: `void BK_window_set_title(BKWindow * win, const char * title)`
pub fn Window::set_title(self : Window, title : String) -> Unit {
  @bui.window_set_title(self.inner, title)
}

///|
/// Requests a new client/content area size `(width, height)` in **logical
/// (UI-scaled) pixels** (multiplied by the window's DPI/UI `scale` to get
/// physical pixels; window frame margins are accounted for so the client area
/// matches). Window-manager minimum/maximum hints and resize limits can
/// constrain the result; on X11 the window manager can adjust the size
/// asynchronously via a later configure event. No-op once the native window
/// handle is gone.
///
/// C: `void BK_window_set_size(BKWindow * win, int width, int height)`
pub fn Window::set_size(self : Window, width : Int, height : Int) -> Unit {
  @bui.window_set_size(self.inner, width, height)
}

///|
/// Returns the current client/content area size as `Size` in **physical
/// (raster / backing) pixels**, matching the pixel dimensions of the window's
/// render raster. On HiDPI displays this is larger than the logical size passed
/// to `Window::new`/`set_size` (`physical ≈ logical * scale`; use
/// `wm_get("scale")` for the scale factor). Returns `Size` `(0, 0)` once the
/// native window handle is gone on Win32, X11 and macOS (and on null builds).
///
/// C: `void BK_window_get_size(BKWindow * win, int * r_width, int * r_height)`
pub fn Window::get_size(self : Window) -> Size {
  let w : FixedArray[Int] = [0]
  let h : FixedArray[Int] = [0]
  @bui.window_get_size(self.inner, w, h)
  { w: w[0], h: h[0] }
}

///|
/// Returns the window's internal back-buffer `Raster` as `Some(raster)`, or
/// `None` when C returns `NULL` (e.g. no raster or null backend).
///
/// The returned handle is **borrowed** in both layers: `@kit`'s wrapper has
/// `owned = false` and the underlying `@bui.Raster` box has `owned == 0`
/// (`r.is_owned()` is `false`). Consequences:
/// - Never free it yourself: `r.free()` on it is a no-op returning `false`.
/// - The window owns and frees this raster inside `win.free()` — never use
///   `raster` after `win.free()` (or after `Window::free` otherwise runs).
/// - The window host renders into and resizes this raster automatically as it
///   drives `ctx` (`input -> render -> present`); you do not need to (and
///   normally should not) call `ctx.render` into it yourself. Use it to read
///   pixels/damage (`raster.pixels()`, `raster.damage()`, dimensions) after a
///   frame, or pass it to APIs expecting a `Raster` while the window lives.
///
/// C: `BuiRaster * BK_window_raster(BKWindow * win)`
pub fn Window::raster(self : Window) -> Raster? {
  match @bui.window_raster(self.inner) {
    Some(inner) => Some({ inner, owned: false })
    None => None
  }
}

///|
/// Requests GPU rendering for this window (`on == true`). `on == false` is a
/// **no-op** in C on all backends that implement it (`BK_window_set_gpu`
/// guards on `on` being non-zero on Win32 and X11): once attached, this call
/// does **not** detach the GPU renderer or switch back to software rendering.
///
/// Platform behavior:
/// - Windows (Direct3D 11): attaches GPU rendering to `win->raster` (unless the
///   window uses the software `UpdateLayeredWindow` alpha path, `LAYER_ULW`,
///   where it is skipped) and requests a redraw. Windows can also start on GPU
///   automatically when `BUI_gpu_set_default(1)` or environment `BUI_GPU=1`
///   enabled `BUI_gpu_default()` before `Window::new`.
/// - X11: attaches OpenGL via GLX on the window's visual and requests redraw.
/// - macOS Cocoa: no-op (Cocoa host presents the CPU raster; GPU backend is
///   Direct3D 11 only). Null/Android hosts: no-op.
///
/// Device creation/polling is asynchronous: the first frames can render on the
/// software raster (`gpu()` still `false`) and switch over once ready; if GPU
/// initialization fails the window falls back to software and keeps rendering.
///
/// C: `void BK_window_set_gpu(BKWindow * win, int on)`
pub fn Window::set_gpu(self : Window, on : Bool) -> Unit {
  @bui.window_set_gpu(self.inner, if on { 1 } else { 0 })
}

///|
/// Returns `true` when the window's raster is currently GPU-backed
/// (`BUI_raster_is_gpu(win->raster) != 0`), i.e. GPU frames are being drawn;
/// `false` while still on the software raster, before async GPU device setup
/// finishes, after GPU failure fallback, or on platforms without window GPU
/// support (macOS Cocoa always `false`, null builds `0`). See `set_gpu` for
/// how GPU mode is enabled and why `set_gpu(false)` does not turn it off.
///
/// C: `int BK_window_gpu(const BKWindow * win)`
pub fn Window::gpu(self : Window) -> Bool {
  @bui.window_gpu(self.inner) != 0
}

///|
/// Returns the cumulative number of frames **presented** for this window since
/// `Window::new` (`win->frames`). Starts at `0` and increments by `1` only when
/// a render produced damage/full-update regions (`regions > 0 || whole`) and
/// presented a frame to the screen — it does not count render calls that
/// presented nothing and does not advance during idle `pump()` calls when
/// nothing is damaged. Useful for verifying that idle frames present `0` new
/// frames or measuring input-to-present latency.
///
/// C: `int BK_window_frames(const BKWindow * win)`
pub fn Window::frames(self : Window) -> Int {
  @bui.window_frames(self.inner)
}

///|
/// Renders the window synchronously right now instead of waiting for the
/// posted render message (`BK_window_render_now`).
///
/// Only runs when the native window handle exists (no-op after `close()` or on
/// closed/null windows). On X11 and macOS it sets `win->full = 1` first, forcing
/// a full redraw of the frame; on Windows it clears `render_pending` and calls
/// `do_render` with the current full/damage state (so an already clean window
/// may redraw/present nothing and leave `frames()` unchanged). On Windows a
/// minimized (iconic) window skips drawing and marks a full present on restore.
/// Use `request_frame` with `WindowCallbacks.on_frame` for per-frame UI updates
/// paced to display refresh.
///
/// C: `void BK_window_render_now(BKWindow * win)`
pub fn Window::render_now(self : Window) -> Unit {
  @bui.window_render_now(self.inner)
}

///|
/// Schedules a **one-shot** timer on this window to fire after `ms`
/// milliseconds and returns its timer id (`Int`).
///
/// Behavior and units (verified in platform `kit_window_*.c`):
/// - `ms` is in **milliseconds** (`ms < 0` is treated as `0` via `BK_MAX(0, ms)`).
/// - Fires once and is automatically disarmed before `WindowCallbacks.on_timer`
///   runs (pass the timer's `id` to the callback so you can identify which timer
///   fired). For a repeating timer, call `self.timer(ms)` again inside
///   `on_timer`. Timers are queued on the window's OS message/timer loop and
///   delivered while the loop runs (`run_event_loop` or `pump`).
/// - To receive callbacks, install `WindowCallbacks` with an `on_timer` closure
///   via `Window::set_callbacks` (default `None` field in an installed
///   `WindowCallbacks` is a no-op wrapper).
/// - Return value is the timer id: per-window increasing ids starting at `1`
///   on native backends. Returns `-1` when the platform reports timer-slot
///   exhaustion (macOS has 64 fixed `MAX_TIMERS` slots and returns `-1` when
///   `timer_slot` returns NULL, so no timer was armed). Win32 tracks timers in
///   a dynamically grown array (and still returns its id if `realloc` failed
///   without tracking it for reopen), while X11 has 64 slots but returns its
///   counter `id` even when `timer_slot` finds no free slot. `cancel_timer(id)`
///   accepts the returned id safely in all cases.
///
/// C: `int BK_window_timer(BKWindow * win, int ms)`
pub fn Window::timer(self : Window, ms : Int) -> Int {
  @bui.window_timer(self.inner, ms)
}

///|
/// Cancels a pending one-shot timer previously created by `Window::timer` on
/// this window, identified by `id` (the return value of `Window::timer`).
/// Does nothing if the timer already fired or `id` is unknown. Safe to call
/// from `on_timer` or other window callbacks on the UI thread. After cancelling,
/// `on_timer` will not be called for that timer (already queued/dispatched
/// timers that fired cannot be recalled). Return type is `Unit`.
///
/// C: `void BK_window_cancel_timer(BKWindow * win, int id)`
pub fn Window::cancel_timer(self : Window, id : Int) -> Unit {
  @bui.window_cancel_timer(self.inner, id)
}

///|
/// Requests an animation/render frame: schedules the window to render soon and
/// runs `WindowCallbacks.on_frame` right before that frame renders
/// (`BK_window_request_frame`).
///
/// Frame model (verified in `kit_window_win32.c`, `kit_window_x11.c`,
/// `kit_window_cocoa.m`):
/// - Sets `win->want_frame = 1` and `win->frame_vsync` to `vsync`, then requests
///   a redraw from the host (`host_request`). Multiple calls before the frame
///   draws coalesce into one `want_frame` flag (`on_frame` runs once for the
///   coalesced frame).
/// - `on_frame(win)` is called with `render_pending` still set and `want_frame`
///   cleared **before** `BK_render`, so state/UI edits made inside `on_frame`
///   are included in exactly the frame that is about to be drawn. `on_frame`
///   only runs when a callback is installed via `Window::set_callbacks` and
///   `on_frame` field is non-`None` (with `Window::set_callbacks(Some)` the C
///   `on_frame` pointer is installed; its default MoonBit field `None` is a
///   no-op closure wrapper — note C still clears `want_frame` before invoking
///   that wrapper, consuming the request even when MoonBit field is `None`).
/// - To run a continuous animation loop driven by `on_frame`, call
///   `request_frame(vsync)` **again inside `on_frame`** (or when new frame work
///   is needed). C checks `win->want_frame` again after `on_frame` + render and
///   schedules the next frame when it was re-set (or when kit animations are
///   running via `BK_animating`).
/// - `vsync = true` paces consecutive requested frames to the display refresh
///   rate (`refresh_ms` budget / wait on Windows, next-frame refresh due time
///   on X11/Cocoa); `vsync = false` does not request display-refresh pacing
///   (`bk_frame_budget_ms = 0` on Win32, uncapped next frame on X11). If `on_frame`
///   closes the window (`close()`/`free()` path destroying native handle), C
///   checks the native handle after `on_frame` and stops drawing that frame.
///
/// C: `void BK_window_request_frame(BKWindow * win, int vsync)`
pub fn Window::request_frame(self : Window, vsync : Bool) -> Unit {
  @bui.window_request_frame(self.inner, if vsync { 1 } else { 0 })
}

///|
/// Sends a window-manager request to this window identified by string `key`
/// with two numeric arguments `(a, b)` (`BK_window_wm`, modeled on Tk's `wm`).
/// Returns `Unit`; unknown keys or keys unsupported by the current platform
/// backend are silently ignored, and closed native windows ignore requests.
///
/// Keys and exact argument meanings (verified against `BUI_kit.h` and the
/// `WM(BKWindow *, ...)` bodies in `kit_window_win32.c`, `kit_window_x11.c`,
/// `kit_window_wayland.c` and `kit_window_cocoa.m`):
/// - `"pos"` `(x, y)`: move window to screen position `(x, y)` (`SetWindowPos`
///   physical px on Win32; `XMoveWindow` root px on X11; content top-left in
///   screen points on Cocoa). Pair with `wm_get("pos")`.
/// - `"minsize"` / `"maxsize"` `(w, h)`: minimum / maximum client size limits
///   in logical pixels (typed shorthands `set_min_size` / `set_max_size`;
///   honored per window manager).
/// - `"resizable"` `(a, b)`: per-axis resizability **flags**, where `0.0` pins
///   an axis (disables user resizing along it) and non-zero allows resizing
///   (`fixed_w = a == 0.0`, `fixed_h = b == 0.0` in C — pass `(1.0, 1.0)` for
///   resizable and `(0.0, 0.0)` for fixed-size, **not** pixel sizes).
/// - `"topmost"` `(a, _)`: `a != 0` keeps window above normal windows, `0.0`
///   restores normal z-order (`set_topmost` shorthand).
/// - `"alpha"` `(alpha, _)`: window opacity `0.0..1.0` (clamped in C; supported
///   on Windows and macOS — ignored by X11 `wm`; `set_opacity` shorthand).
/// - `"override"` `(mode, _)`: `0` normal framed window, `1` frameless popup,
///   `2` app-drawn title bar. On Windows mode `2` keeps system resize borders,
///   shadow and snap and calls `WindowCallbacks.hit_test`; on macOS and X11 any
///   non-zero `override` simply sets borderless (`hit_test` is never called).
/// - `"state"` `(state, _)`: window state `0` normal/restore, `1` minimized
///   (iconic), `2` hidden (withdrawn / ordered out), `3` maximized (zoomed);
///   `a` clamped to `0..3` in C.
/// - `"lift"` / `"lower"`: raise / lower in window z-order (`a`, `b` unused).
/// - `"focus"`: bring window to front/activate and give keyboard focus (`a`,
///   `b` unused).
/// - `"move"`: start a window-manager interactive move drag from the current
///   press/pointer (call from a title-bar press handler). Cancels kit's press
///   state so the release ending the OS move does not click kit widgets.
/// - `"transparent"` `(on, _)`: per-pixel alpha window (`a != 0` on, `0` off).
///   On X11 set **before `Window::show`** because it recreates the X window with
///   a 32-bit ARGB visual (and re-attaches GPU if active). On Windows frameless
///   alpha uses D3D11 DWM alpha or `UpdateLayeredWindow`; on macOS a
///   non-opaque clear-background window.
/// - `"disabled"` `(off, _)`: `a != 0` disables input to the window, `0.0`
///   re-enables it (Win32 `EnableWindow` and Cocoa `win->disabled`; ignored on
///   X11). Useful for modal parent windows.
/// - `"layer"` `(layer, keyboard)` — **Wayland `wlr-layer-shell` only**: converts
///   surface to a layer-shell surface (or back to toplevel with `layer = -1.0`).
///   `layer` `-1` normal toplevel, `0` background through `3` overlay (clamped
///   `-1..3`); `keyboard` `0` none, `1` exclusive, `2` on demand (clamped `0..2`).
///   Recreates the Wayland surface role; ignored on other backends.
/// - `"anchor"` `(edges, exclusive)` — **Wayland `wlr-layer-shell` only**:
///   `edges` bitmask top `1`, bottom `2`, left `4`, right `8` (anchored on both
///   edges of an axis fills that axis); `b` is exclusive zone (`a` and `b` are
///   truncated to `int` in C). Ignored on other backends.
///
/// Example:
/// ```mbt nocheck
/// if window_supported() {
///   let root = Node::new(NodeKind::Frame).unwrap()
///   let ctx = Context::new(root)
///   match Window::new(ctx, "WM", 800, 600) {
///     Some(win) => {
///       win.wm("resizable", 1.0, 1.0)
///       win.wm("minsize", 400.0, 300.0)
///       win.wm("pos", 80.0, 60.0)
///       win.wm("state", 0.0, 0.0)
///       match win.wm_get("scale") {
///         Some((scale, _)) => ignore(scale)
///         None => ()
///       }
///       match win.wm_get("pos") {
///         Some((x, y)) => win.wm("pos", x + 10.0, y + 10.0)
///         None => ()
///       }
///       let _ = win.free()
///     }
///     None => ()
///   }
///   let _ = ctx.free()
///   let _ = root.free()
/// }
/// ()
/// ```
///
/// C: `void BK_window_wm(BKWindow * win, const char * key, double a, double b)`
pub fn Window::wm(self : Window, key : String, a : Double, b : Double) -> Unit {
  @bui.window_wm(self.inner, key, a, b)
}

///|
/// Queries a window-manager or screen value by `key` and returns
/// `Some((a, b))` when C `BK_window_wm_get` returns non-zero, or `None` when
/// the key is unknown on this platform or a required native window handle is
/// missing/closed. C zeroes both outputs first; on `None` the wrapper discards
/// them and returns `None` instead of `Some((0.0, 0.0))`.
///
/// Keys and returned tuple meanings:
/// - `"pos"`: `Some((x, y))` position of the **client/content origin on
///   screen** (physical px on Win32 `ClientToScreen` and X11 root coordinates;
///   screen points with top-left origin on Cocoa). Requires open native window.
/// - `"state"`: `Some((state, 0.0))` where `a` is `0` normal, `1` minimized,
///   `2` hidden/withdrawn, `3` maximized (on Wayland only `3` maximized or `0`
///   normal is reported, since compositor doesn't tell minimization).
/// - `"screen"`: `Some((w, h))` screen dimensions (physical pixels on Win32
///   `GetSystemMetrics` and X11 `DisplayWidth/Height`; points on Cocoa — the
///   window's screen if it is on one, else main screen). On Win32 works even
///   without an open window handle; on X11 needs an open display.
/// - `"pointer"`: `Some((x, y))` current pointer position in **global screen
///   coordinates** (physical px on Win32/X11; top-left-origin points on Cocoa),
///   **not** window-relative coordinates. To get window-relative pointer
///   coordinates in matching units on Win32, subtract `wm_get("pos")` values.
///   Works without an open window handle on Win32 and Cocoa (main thread).
/// - `"scale"`: `Some((scale, b))` window DPI/UI scale factor in **`a`** (read
///   `win->scale`). Note `b` is `scale` on X11 and Cocoa but `0.0` on Win32 —
///   always read `a` as the scale factor.
/// - `"layer"` (**Wayland only**): `Some((has_layer_shell, window_layer))` —
///   `a` is `1.0` when the compositor supports `wlr-layer-shell` and `0.0` when
///   not, `b` is the window's layer (`-1.0` toplevel, `0..3` layers). Wayland
///   returns C `1` for this key either way, so on Wayland you get `Some` even
///   when layer-shell is unavailable (`a == 0.0`); on Win32/X11/macOS returns
///   `None`.
///
/// C: `int BK_window_wm_get(BKWindow * win, const char * key, double * r_a, double * r_b)`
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
/// Typed shorthand for `wm("minsize", w.to_double(), h.to_double())`: requests
/// a minimum client-area size of `(w, h)` in **logical pixels** (`Int32`).
///
/// Enforcement depends on platform/window manager (Win32 stores logical min
/// limits used by `WM_GETMINMAXINFO`; X11 sets `PMinSize` hints scaled by
/// `win->scale`; macOS sets `contentMinSize` scaled to points). It sets a size
/// constraint rather than directly resizing the window to `(w, h)`; pair with
/// `set_max_size` and check results with `get_size()` (which reports physical
/// client pixels).
///
/// Example:
/// ```mbt nocheck
/// if window_supported() {
///   let root = Node::new(NodeKind::Frame).unwrap()
///   let ctx = Context::new(root)
///   match Window::new(ctx, "Sized", 800, 600) {
///     Some(win) => {
///       win.set_min_size(640, 480)
///       win.set_max_size(1920, 1200)
///       let _ = win.get_size()
///       let _ = win.free()
///     }
///     None => ()
///   }
///   let _ = ctx.free()
///   let _ = root.free()
/// }
/// ()
/// ```
pub fn Window::set_min_size(self : Window, w : Int32, h : Int32) -> Unit {
  self.wm("minsize", w.to_double(), h.to_double())
}

///|
/// Typed shorthand for `wm("maxsize", w.to_double(), h.to_double())`: requests
/// a maximum client-area size of `(w, h)` in **logical pixels** (`Int32`).
///
/// Sets `max_w`/`max_h` limits used by the window manager during resizing (on
/// X11 sets `PMaxSize` size hints multiplied by `win->scale`; on macOS sets
/// `contentMaxSize`). Honored per window manager; does not itself resize the
/// window. No-op once native window handle is closed.
pub fn Window::set_max_size(self : Window, w : Int32, h : Int32) -> Unit {
  self.wm("maxsize", w.to_double(), h.to_double())
}

///|
/// Typed shorthand for `wm("topmost", on ? 1 : 0, 0)`: sets or clears the
/// always-on-top state of this window. `on = true` keeps it above normal
/// windows (`HWND_TOPMOST` on Win32, `_NET_WM_STATE_ABOVE` on X11,
/// `NSFloatingWindowLevel` on macOS); `on = false` restores normal window
/// level. Does not move, resize or activate the window (`SWP_NOMOVE |
/// SWP_NOSIZE | SWP_NOACTIVATE` on Win32). Window managers may override.
pub fn Window::set_topmost(self : Window, on : Bool) -> Unit {
  self.wm("topmost", if on { 1.0 } else { 0.0 }, 0.0)
}

///|
/// Requests OS activation of this window: restores it if `wm_get("state")`
/// reports minimized (`1`) or hidden/withdrawn (`2`), then brings it to the
/// foreground and requests keyboard focus. Returns `Unit` and takes no
/// parameters. Typical use is re-activating the main window when a
/// single-instance app receives a second-launch or protocol-focus event.
///
/// Behavior and safety:
/// - Safe no-op (never panics) when the window is already closed via `close()`,
///   freed via `free()` (`is_open()` is `false` and the native handle is null),
///   or on a backend without native window support.
/// - Only restores via `wm("state", 0.0, 0.0)` when `wm_get("state")` returns
///   `Some((s, _))` with `s == 1.0` or `s == 2.0`. A maximized window
///   (`s == 3.0`) is left maximized — it is never un-maximized by this call.
/// - Then sends `wm("focus", 0.0, 0.0)`.
/// - **Threading**: must be called on the main / UI thread that owns the window
///   (Cocoa `wm`/`wm_get` and AppKit activation require the main thread).
/// - Activation is a request to the OS / window manager, not a guarantee: this
///   method never raises or reports an error when the OS declines.
///
/// Platform behavior and limits:
/// - **Windows (Win32)**: `state 0` maps to `SW_RESTORE` (restores minimized or
///   hidden windows), then `"focus"` calls `SetForegroundWindow(hwnd)` and
///   `SetFocus(hwnd)`. Windows enforces foreground-lock rules: a background
///   process requesting foreground may be denied by the OS (the OS may only
///   flash the taskbar button instead). This is system policy; the call still
///   succeeds without error and does not guarantee foreground focus.
/// - **macOS (Cocoa)**: `state 0` runs `deminiaturize:` when miniaturized and
///   `makeKeyAndOrderFront:` when not visible, then `"focus"` calls
///   `[NSApp activateIgnoringOtherApps:YES]` and `[nw makeKeyAndOrderFront:nil]`.
/// - **X11**: `"focus"` calls `XSetInputFocus(display, xid, RevertToParent, CurrentTime)`.
///   Note X11 `wm_get("state")` only reports `3` (maximized) or `0` (other), so
///   the `1`/`2` pre-restore branch does not fire on X11. Also `XSetInputFocus`
///   alone does not call `XRaiseWindow` or send an EWMH `_NET_ACTIVE_WINDOW`
///   client message, so the window manager may not raise the window in the
///   stacking order or mark it active.
/// - **Wayland / null / other backends**: best-effort or no-op. Current Wayland
///   `wm` ignores `"focus"` (and `wm_get("state")` only reports `0` or `3`, so
///   no `state 0` unmaximize is sent); the null backend ignores `wm` entirely.
///
/// Example:
/// ```mbt nocheck
/// fn doc_focus_one_window(win : Window) -> Unit {
///   win.request_focus()
/// }
///
/// fn doc_request_focus_example() -> Unit {
///   if window_supported() {
///     let root : Node = Node::new(NodeKind::Frame).unwrap()
///     let ctx : Context = Context::new(root)
///     match Window::new(ctx, "Focus", 640, 480) {
///       Some(win) => {
///         win.show()
///         win.request_focus()
///         win.close()
///         win.request_focus() // Safe no-op after close().
///         let _ = win.free()
///         win.request_focus() // Safe no-op after free().
///       }
///       None => ()
///     }
///     let _ = ctx.free()
///     let _ = root.free()
///   }
/// }
/// ```
///
/// C: `void BK_window_wm(BKWindow * win, const char * key, double a, double b)` and `int BK_window_wm_get(BKWindow * win, const char * key, double * r_a, double * r_b)`
pub fn Window::request_focus(self : Window) -> Unit {
  if !self.is_open() {
    return
  }
  match self.wm_get("state") {
    Some((s, _)) => if s == 1.0 || s == 2.0 {
      self.wm("state", 0.0, 0.0)
    }
    None => ()
  }
  self.wm("focus", 0.0, 0.0)
}

///|
/// Typed shorthand for `wm("alpha", alpha, 0.0)`: sets whole-window opacity
/// `alpha` where `0.0` is fully transparent and `1.0` is fully opaque. Values
/// outside `0.0..1.0` are clamped by C on Windows and macOS (`BK_CLAMP`).
///
/// Platform support: works on Windows (stored `win->opacity` applied through
/// layered-window / compositor paths; full-layered alpha frames require
/// compositor/layered window support) and macOS (`setAlphaValue`). **No-op on
/// X11**, whose `wm` implementation has no `"alpha"` branch. Default opacity
/// is `1.0`.
pub fn Window::set_opacity(self : Window, alpha : Double) -> Unit {
  self.wm("alpha", alpha, 0.0)
}

///|
/// Sets taskbar / dock icon / launcher progress for this window (`state` of
/// type `ProgressState`, `fraction` between `0.0` and `1.0`).
///
/// Rules and return value (`shell.c` `BK_window_set_progress` and backends):
/// - `fraction` is clamped to `0.0..1.0` in C (`NaN` becomes `0.0`). It is used
///   by `Normal`, `Paused` and `Error` and ignored for `Indeterminate` (busy
///   marquee / indeterminate bar) and `None` (hides progress: sends
///   `TBPF_NOPROGRESS` on Windows, `progress-visible = false` on Linux D-Bus,
///   hides Dock bar on macOS).
/// - Returns C's `int` status converted with `!= 0`:
///   - `false` when `win` is invalid, `state` is outside `0..4` (impossible for
///     `ProgressState` enum values), `BK_SHELL_PROGRESS` feature is missing
///     (`shell_features().progress()` is `false`), or the backend reports
///     failure. On Windows `hwnd` is required (`false` if native window already
///     closed); Linux also requires a D-Bus connection (`g_conn`).
///   - `true` when the backend progress update (or hide for `None`) succeeded
///     (e.g. `ITaskbarList3` `SetProgressValue` + `SetProgressState` succeeded
///     on Windows, D-Bus launcher signal sent on Linux, Dock icon drawn on
///     macOS). Note C returns success of the operation, so hiding with
///     `ProgressState::None` returns `true` on success too (not `false`).
/// - `BK_SHELL_PROGRESS` is a compile-time/build feature flag independent of
///   `Window` support: builds with `BUI_SHELL` off report `false`. Call on UI
///   thread. On Linux the progress is on the app's launcher entry (per-app, so
///   `win` identifies the window handle but launcher progress applies to app
///   id from `shell_set_app_id`).
///
/// C: `int BK_window_set_progress(BKWindow * win, int state, float fraction)`
pub fn Window::set_progress(self : Window, state : ProgressState, fraction : Double) -> Bool {
  @bui.window_set_progress(self.inner, state.to_int(), Float::from_double(fraction)) != 0
}

// ---- message loop ----------------------------------------------------------

///|
/// Runs the native message loop **blocking on the calling thread** until every
/// native window is closed (and keep-alive is off), `quit()` is called, or the
/// `set_stop_check` callback returns `true`.
///
/// Loop semantics (verified in Win32, X11 and Cocoa `BK_window_run`):
/// - Loop condition is `(g_open > 0 || g_keep_alive) && !g_quit` (and Win32's
///   `GetMessageW` result `> 0`). Call `Window::show()` on windows created with
///   `Window::new` before entering the loop — `g_open` counts windows opened by
///   `Window::new` even while unmapped, and user/programmatic close decrements
///   it. With zero open windows and `keep_alive == false` (the default), the
///   loop returns immediately without processing messages.
/// - Resets `g_quit` to `0` on entry, so a later `run_event_loop()` call starts
///   a fresh run even after a previous `quit()`. The `set_keep_alive` flag and
///   `set_stop_check` callback are **not** reset on entry.
/// - Dispatches OS input, paint, timer and wake messages on the loop thread
///   (main thread on macOS — Cocoa `run` returns immediately if
///   `!BK_window_supported()` or `app_init()` fails; X11 `run` returns at once
///   if no display `g_dpy` is open). Window hosts drive `ctx` input -> render
///   -> present and invoke `WindowCallbacks` and `ctx` host `emit` on this
///   thread. Platform modal move/resize loops are serviced by backend hooks.
/// - After `set_stop_check` returns `true` or `quit()` is called, `run_event_loop`
///   returns **without** closing or freeing any remaining windows. Callers must
///   still call `win.free()` on each `Window`, then `ctx.free()`, then
///   `root.free()` in that order. On headless/null builds `run` is a no-op.
///
/// C: `void BK_window_run(void)`
pub fn run_event_loop() -> Unit {
  @bui.window_run()
}

///|
/// Processes pending window messages / loop work once and returns the number
/// of **currently open native windows** as `Int` (`g_open`, the C
/// `BK_window_pump` return value — `0` when no windows are open or on a null
/// headless backend). This is an open-window count, not a count of messages
/// dispatched or a "work done" boolean.
///
/// Per-platform pumping behavior:
/// - Windows: non-blocking `PeekMessageW(..., PM_REMOVE)` loop that translates
///   and dispatches all queued messages until queue is empty, then returns
///   `g_open` (breaks early on `WM_QUIT` or if `g_stop` returns true).
/// - X11: runs one loop `turn(BK_MAX(0.0, frame_wait()))` — C intentionally
///   **waits for a pending frame** so callers looping on `pump()` do not spin
///   at 100% CPU — then returns `g_open`. So `pump()` can block briefly on X11
///   waiting for an event/frame deadline (unlike Win32's pure `PeekMessage`).
/// - macOS Cocoa: if app is initialized and on main thread calls `turn(0.0)`
///   (non-blocking timeout 0); returns `g_open` regardless.
/// - Linux dispatches through `kit_window_linux.c` to the active X11 or Wayland
///   pump; process-wide `quit`/`stop`/`keep_alive` flags forward to both hosts.
///
/// Use `pump()` when embedding BUI windows inside your own loop rather than
/// `run_event_loop()`: call it repeatedly, schedule animation with
/// `request_frame` / `timer`, and use `wake_init` + `wake()` if other threads
/// must wake you. Even with `set_keep_alive(true)`, `pump()` still returns the
/// real open window count (`0` when none open) rather than keep-alive state.
///
/// C: `int BK_window_pump(void)`
pub fn pump() -> Int {
  @bui.window_pump()
}

///|
/// Requests that the running `run_event_loop` message loop stop: sets the
/// process-wide quit flag (`g_quit = 1`) and wakes the loop (`BK_window_quit`)
/// so a sleeping `GetMessage` / loop wait is nudged to re-check its condition.
/// The loop exits at its next condition check (after current dispatch/batch).
///
/// Important distinctions:
/// - Does **not** close any window and does **not** free `Window`, `Context` or
///   `Node` handles: open windows remain open (`is_open()` still `true`) after
///   `quit()` until you close/free them. Use `Window::close()` to close a
///   specific window (decrementing `g_open` so normal last-window loop exit can
///   occur naturally) or `quit()` to stop the loop while leaving windows open.
/// - Especially useful together with `set_keep_alive(true)`, where an empty
///   window count alone would never end `run_event_loop`.
/// - `g_quit` is reset to `0` at the start of the next `run_event_loop()`, so
///   the flag does not prevent a subsequent loop run. On Win32 `BK_window_quit`
///   sets `g_quit` and calls `wake_loop`; on Cocoa it is safe from any thread
///   (main-thread `post_nudge` or cross-thread `BK_window_wake`); on X11 sets
///   `g_quit` and calls `BK_window_wake`. No-op on null backend.
///
/// C: `void BK_window_quit(void)`
pub fn quit() -> Unit {
  @bui.window_quit()
}

///|
/// Installs (`Some(cb)`) or removes (`None`) a **process-wide** loop stop-check
/// callback (`BK_window_set_stop_check` via C trampoline converting `Bool` to
/// `int`). The loop polls `cb` after each dispatched message / loop turn (in
/// `run_event_loop`, and also inside `pump` on Windows) and **stops the loop
/// early** when `cb` returns `true`.
///
/// Details:
/// - Unlike `quit()`, a stop-check returning `true` just breaks out of the
///   loop; it does not set `g_quit` and does not close any windows (`g_open`
///   unchanged, windows still open). `None` passes `NULL` to C to remove the
///   check entirely.
/// - Only one stop-check closure is kept at a time in `@bui`'s module-level
///   `stop_check_cb` `Ref` — a later `set_stop_check` replaces the previous
///   closure (callbacks are not chained). The closure is kept alive by that
///   `Ref` until replaced or cleared with `None`; exiting `run_event_loop`
///   does **not** clear it automatically, so clear with `set_stop_check(None)`
///   when done if you do not want it consulted by a later `pump`/`run`.
/// - `cb` is called on the message-loop thread (no parameters, returns `Bool`).
///
/// C: `void BK_window_set_stop_check(int (*stop)(void))`
pub fn set_stop_check(cb : (() -> Bool)?) -> Unit {
  @bui.window_set_stop_check(cb)
}

///|
/// Installs (`Some(cb)`) or removes (`None`) the **process-wide cross-thread
/// wake callback** used together with `wake()` (`BK_window_wake_init`).
///
/// Calling convention and execution context:
/// - Call `wake_init` **on the message-loop thread** first (`BUI_kit.h`
///   specifies `BK_window_wake_init(cb)` on the loop's thread). After it
///   succeeds, another thread calling `wake()` wakes the loop and the loop
///   invokes `cb` **on the message-loop thread** soon after. Because `cb`
///   itself runs on the loop thread, it may safely call kit APIs there (unlike
///   raw worker-thread callbacks such as `image_set_notify`).
/// - C stores `cb` as `void (*)(void)`. `@bui` adapts it through a C
///   `void` shim (`shim_window_wake_cb`), so `cb`'s `Int` return value is
///   called and then **discarded** (never read by C). `None` passes `NULL` to
///   `BK_window_wake_init` and clears the MoonBit closure slot.
/// - Wakes are **coalesced** (Win32/Cocoa use an atomic pending flag, X11 a
///   non-blocking pipe) and survive Windows modal move/resize loops and macOS
///   common run-loop modes (live resize, modal panels) per C docs.
/// - Only one wake callback is stored process-wide (`wake_init_cb` `Ref` plus
///   C's single `g_wake_cb`); later `wake_init` calls replace the previous
///   closure, and closures live until replaced or cleared with `None` (not
///   freed per window). Set `set_keep_alive(true)` too if the loop must keep
///   running with zero windows open to receive wakes.
///
/// Return value: C `BK_window_wake_init`'s `int` status of the platform wake
/// mechanism — non-zero (`1` on desktop backends when ready) when the
/// cross-thread wake facility is initialized/available, `0` when unavailable
/// (e.g. null/headless backend, message-only window or pipe creation failed;
/// on Linux combined X11 and Wayland readiness `wl_ready && x11_ready`). The
/// returned status reflects wake-mechanism readiness, **not** `cb`'s `Int`
/// result — and even `wake_init(None)` returns that readiness status (so `1`
/// on an already-initialized Win32 host is normal after removing `cb`).
///
/// C: `int BK_window_wake_init(void (*cb)(void))`
pub fn wake_init(cb : (() -> Int)?) -> Int {
  @bui.window_wake_init(cb.map(fn(f) { fn() -> Int { f() } }))
}

///|
/// Wakes a sleeping message loop from another thread (`BK_window_wake`).
/// Thread-safe C operation: posts to the wake message-only window on Win32
/// (`PostMessageW`), writes a byte to the non-blocking wake pipe on X11, or
/// signals the run-loop source and wakes CFRunLoop on macOS — never touches
/// MoonBit heap/GC objects, so safe to call from C/OS worker threads (e.g. from
/// an `image_set_notify` callback to nudge the UI thread to poll decoded
/// images; C header notes `BK_image_*` default notify is `BK_window_wake`).
///
/// **Precondition and coalescing**:
/// - Only does something after `wake_init` has initialized the platform wake
///   mechanism: C guards `wake()` on `g_wake_hwnd` (Win32), `g_wake_pipe[1]`
///   (X11) or `g_wake_src` (Cocoa). If `wake_init` was never called (or failed
///   to create its mechanism), `wake()` is a silent no-op on those backends.
/// - Once awake, the loop invokes the callback registered with `wake_init`
///   (when non-`NULL`) on the loop thread and processes pending work/repaint.
/// - Wakes are coalesced while one wake is already pending (repeated `wake()`
///   calls before the loop handles the wake collapse into one callback run),
///   including during modal move/resize loops per the header contract.
///
/// C: `void BK_window_wake(void)`
pub fn wake() -> Unit {
  @bui.window_wake()
}

///|
/// Sets the **process-wide** keep-alive flag (`g_keep_alive` in C via
/// `BK_window_set_keep_alive`, `on ? 1 : 0`).
///
/// - `on = true`: `run_event_loop()` keeps running **even when no native
///   windows remain open** (`(g_open > 0 || g_keep_alive)`), until `quit()` is
///   called (or a `set_stop_check` callback returns `true`). Use this for
///   tray-only/background apps with no open window or loops driven by
///   cross-thread `wake()` after all windows close.
/// - `on = false` (the default — C static `g_keep_alive` starts `0`): loop
///   exits once the last open window closes (`g_open <= 0`).
/// - Process-wide and persistent: stays set across `run_event_loop` calls and
///   after a loop exits until changed with another `set_keep_alive` call. Does
///   not change `pump()`'s return value (`pump` still returns real `g_open`).
///
/// C: `void BK_window_set_keep_alive(int on)`
pub fn set_keep_alive(on : Bool) -> Unit {
  @bui.window_set_keep_alive(if on { 1 } else { 0 })
}
