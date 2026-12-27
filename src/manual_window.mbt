// Hand-written bindings: BK_window_set_callbacks, BK_window_set_stop_check,
// BK_window_wake_init.

///|
extern "c" fn window_borrow_raw_ffi(raw : UInt64) -> Window = "mbx_window_borrow_raw"

///|
#borrow(win)
extern "c" fn mbx_window_set_callbacks_ffi(win : Window, token : UInt64) -> Int = "mbx_window_set_callbacks"

///|
extern "c" fn mbx_window_set_stop_check_ffi(on : Bool) -> Unit = "mbx_window_set_stop_check"

///|
extern "c" fn mbx_window_wake_init_ffi(on : Bool) -> Int = "mbx_window_wake_init"

///|
/// Callback record for a `Window`, installed with `window_set_callbacks`.
///
/// Every handler is an optional function field (`None` = omitted); construct
/// with a struct literal listing all five fields. C copies one `BKWindowCallbacks`
/// struct per `BKWindow*` (`win->cb = *cb`), and `mbx_window_set_callbacks`
/// always populates all five C function pointers when `Some(ops)` is passed
/// (even for `None` fields — the MoonBit trampolines apply per-field defaults).
/// Every `Window` passed to a handler is a fresh BORROWED handle wrapping the
/// C `BKWindow*` (`is_owned()` is `false`, `window_free` on it is a no-op; do
/// not store it past the underlying window's lifetime without care). All
/// handlers run synchronously on the window's message-loop/UI thread.
pub(all) struct WindowCallbacksOps {
  /// Called when a one-shot timer armed with `window_timer(win, ms)` fires, as
  /// `(win, id)` where `id` is the `Int` id returned by `window_timer` (not the
  /// raw OS timer id). Timers are ONE-SHOT: C kills the timer before calling
  /// `on_timer`, so re-arm with `window_timer` inside the callback to repeat.
  /// C also fires due user timers ahead of a render (`fire_due_timers`). This
  /// is NOT `BKHost.schedule`/`BK_timer(ctx, timer)` context scheduling (that
  /// path does not call `WindowCallbacksOps.on_timer`). `None` = no-op.
  on_timer : ((Window, Int) -> Unit)?
  /// Called on `WM_CLOSE` (e.g. user clicking the title-bar close button or
  /// Alt+F4), returning `true` to allow close (`1` to C -> C calls
  /// `DestroyWindow`) or `false` to keep the window open (`0` to C). `None`
  /// defaults to `true` (`1`). Does NOT fire for programmatic `window_close`
  /// or `window_free` on Win32 (both call `DestroyWindow` directly, bypassing
  /// `WM_CLOSE`); do not rely on `on_close` for cleanup — clean up after
  /// `window_is_open(win) == 0` or in your teardown path.
  on_close : ((Window) -> Bool)?
  /// Called right before rendering a frame requested with
  /// `window_request_frame(win, vsync)` (`win->want_frame` set). C clears
  /// `want_frame` to `0` BEFORE calling `on_frame`, so calling
  /// `window_request_frame` again inside `on_frame` schedules the next frame
  /// (chain calls this way for continuous animation). Edits made here join
  /// the frame that is about to render. If `on_frame` closes/destroys the
  /// window C notices (`!win->hwnd`) and skips rendering. `None` = no-op
  /// (frame still renders).
  on_frame : ((Window) -> Unit)?
  /// Called when the window's activation/keyboard focus changes: `true` on
  /// focus gained (`WM_ACTIVATE` active, C `active != 0`), `false` on lost.
  /// Before invoking `on_focus`, C's `bk_window_focus` cancels active touches
  /// and held-key state on blur (`active = 0`) and closes a top pie popup.
  /// `None` = no-op.
  on_focus : ((Window, Bool) -> Unit)?
  /// Custom title-bar hit test called as `(win, x, y)` where `x, y` are
  /// physical pixels relative to the window's CLIENT area top-left (Win32
  /// `ScreenToClient` output), consulted during `WM_NCHITTEST` only when the
  /// window's `"override"` mode is `2` (`window_wm(win, "override", 2.0, 0.0)`)
  /// and system non-client hit testing returned `HTCLIENT`.
  ///
  /// Return a `BK_WINDOW_AREA_*` constant: `BK_WINDOW_AREA_CLIENT` (`0`),
  /// `BK_WINDOW_AREA_DRAG` (`1`), `BK_WINDOW_AREA_MIN` (`2`),
  /// `BK_WINDOW_AREA_MAX` (`3`) or `BK_WINDOW_AREA_CLOSE` (`4`). On Windows C
  /// maps `DRAG` -> `HTCAPTION` (system window drag), `MAX` -> `HTMAXBUTTON`
  /// (enables Windows 11 snap layouts on hover), and EVERY OTHER return value
  /// (including `MIN` and `CLOSE`, which stay app-handled) -> `HTCLIENT`.
  /// With `hit_test: None` inside `Some(ops)` C's `cb.hit_test` is the shim
  /// which returns `0` (`BK_WINDOW_AREA_CLIENT`); with `window_set_callbacks`
  /// `None` C's `cb.hit_test` is NULL and C also uses `BK_WINDOW_AREA_CLIENT`.
  hit_test : ((Window, Int, Int) -> Int)?
}

///|
let window_cb_registry : Map[UInt64, WindowCallbacksOps] = Map([])

///|
let window_tramps_ready : Ref[Bool] = Ref(false)

///|
extern "c" fn reg_window_on_timer(f : FuncRef[(UInt64, UInt64, Int) -> Unit]) -> Unit = "mb_register_window_on_timer"

///|
extern "c" fn reg_window_on_close(f : FuncRef[(UInt64, UInt64) -> Int]) -> Unit = "mb_register_window_on_close"

///|
extern "c" fn reg_window_on_frame(f : FuncRef[(UInt64, UInt64) -> Unit]) -> Unit = "mb_register_window_on_frame"

///|
extern "c" fn reg_window_on_focus(f : FuncRef[(UInt64, UInt64, Int) -> Unit]) -> Unit = "mb_register_window_on_focus"

///|
extern "c" fn reg_window_hit_test(f : FuncRef[(UInt64, UInt64, Int, Int) -> Int]) -> Unit = "mb_register_window_hit_test"

///|
extern "c" fn reg_window_stop_check(f : FuncRef[() -> Int]) -> Unit = "mb_register_window_stop_check"

///|
extern "c" fn reg_window_wake_init(f : FuncRef[() -> Int]) -> Unit = "mb_register_window_wake_init"

///|
fn window_tramp_on_timer(token : UInt64, win_raw : UInt64, id : Int) -> Unit {
  match window_cb_registry.get(token) {
    Some(ops) =>
      match ops.on_timer {
        Some(f) => f(window_borrow_raw_ffi(win_raw), id)
        None => ()
      }
    None => ()
  }
}

///|
fn window_tramp_on_close(token : UInt64, win_raw : UInt64) -> Int {
  match window_cb_registry.get(token) {
    Some(ops) =>
      match ops.on_close {
        Some(f) => if f(window_borrow_raw_ffi(win_raw)) { 1 } else { 0 }
        None => 1
      }
    None => 1
  }
}

///|
fn window_tramp_on_frame(token : UInt64, win_raw : UInt64) -> Unit {
  match window_cb_registry.get(token) {
    Some(ops) =>
      match ops.on_frame {
        Some(f) => f(window_borrow_raw_ffi(win_raw))
        None => ()
      }
    None => ()
  }
}

///|
fn window_tramp_on_focus(token : UInt64, win_raw : UInt64, active : Int) -> Unit {
  match window_cb_registry.get(token) {
    Some(ops) =>
      match ops.on_focus {
        Some(f) => f(window_borrow_raw_ffi(win_raw), active != 0)
        None => ()
      }
    None => ()
  }
}

///|
fn window_tramp_hit_test(token : UInt64, win_raw : UInt64, x : Int, y : Int) -> Int {
  match window_cb_registry.get(token) {
    Some(ops) =>
      match ops.hit_test {
        Some(f) => f(window_borrow_raw_ffi(win_raw), x, y)
        None => 0
      }
    None => 0
  }
}

///|
let stop_check_cb : Ref[(() -> Bool)?] = Ref(None)

///|
let wake_init_cb : Ref[(() -> Int)?] = Ref(None)

///|
fn window_ensure_tramps() -> Unit {
  if window_tramps_ready.val {
    return
  }
  window_tramps_ready.val = true
  reg_window_on_timer(fn(token, win, id) { window_tramp_on_timer(token, win, id) })
  reg_window_on_close(fn(token, win) { window_tramp_on_close(token, win) })
  reg_window_on_frame(fn(token, win) { window_tramp_on_frame(token, win) })
  reg_window_on_focus(fn(token, win, active) {
    window_tramp_on_focus(token, win, active)
  })
  reg_window_hit_test(fn(token, win, x, y) { window_tramp_hit_test(token, win, x, y) })
  reg_window_stop_check(fn() {
    match stop_check_cb.val {
      Some(f) => if f() { 1 } else { 0 }
      None => 0
    }
  })
  reg_window_wake_init(fn() {
    match wake_init_cb.val {
      Some(f) => f()
      None => 0
    }
  })
}

///|
/// Installs `ops` as `win`'s window callbacks, or detaches all C callbacks and
/// drops `win`'s registry entry when `ops` is `None`.
///
/// C's `BK_window_set_callbacks` copies one `BKWindowCallbacks` struct into
/// `win->cb` (the shim passes a stack struct whose `data` is `token` and whose
/// 5 handler pointers are the shared C shims, or all NULL/zero when `None`).
/// MoonBit closures are stored in `window_cb_registry` (a module `Map`) keyed
/// by `window_handle_id(win)` — which is the MOONBIT HANDLE BOX ADDRESS
/// (`mb_handle_id`), NOT the underlying `BKWindow*` C address.
///
/// Consequences of box-address keys:
/// - Calling `window_set_callbacks` again with the SAME `Window` handle value
///   replaces the previous `WindowCallbacksOps` entry in the map cleanly.
/// - Two different `Window` wrapper handles pointing to the same C `BKWindow*`
///   have different tokens: installing on `w1` then `Some` on `w2` replaces
///   C's `win->cb` (and `data` token) with `w2`'s token, ORPHANING `w1`'s map
///   entry (C will never call token1 again, and `window_set_callbacks(w2, None)`
///   only removes token2). Clean up using the same `Window` handle you
///   installed with, or call `window_forget_callbacks(w1)` for the stale one.
/// - `window_free(win)` (`@bui.window_free`) removes `win`'s own entry from
///   `window_cb_registry` (via `window_forget_callbacks`) before freeing an
///   owned C window, and its `DestroyWindow` path bypasses `on_close` on Win32.
///   Explicit `window_free` therefore does not leak this box's map entry. GC
///   finalization on a leaked owned window frees C resources without sweeping
///   `window_cb_registry` — call `window_set_callbacks(win, None)` or
///   `window_forget_callbacks(win)` before dropping a window you never pass to
///   explicit `window_free`. Entries keyed by a different wrapper box `w1`
///   still need `window_forget_callbacks(w1)`.
///
/// Passing `Some(ops)` with a null/already-freed `win` handle: MoonBit inserts
/// `ops` into `window_cb_registry`, calls C shim `mbx_window_set_callbacks`
/// which returns `0` when `mb_window_ptr(win)` is NULL (without touching C),
/// and then removes the just-inserted map entry (rollback) — so no orphan map
/// entry remains on a dead handle. Detaching with `None` removes the map entry
/// first and passes `token = 0` to C, which writes a zeroed callback struct
/// (all C handlers NULL -> C uses built-in defaults: close allowed, client
/// hit-test). Callbacks run on the window's UI/message-loop thread. Works with
/// native window backends; null window backend `BK_window_set_callbacks` is a
/// no-op in C (shim still returns `1` for a non-NULL `BKWindow*`).
///
/// C: `void BK_window_set_callbacks(BKWindow * win, const BKWindowCallbacks * cb)`
///
/// Example:
/// ```mbt nocheck
/// let root = node_new("frame").unwrap()
/// let ctx = context_new(root).unwrap()
/// match window_new(ctx, "Demo", 640, 480) {
///   Some(win) => {
///     window_wm(win, "override", 2.0, 0.0)
///     let ops : WindowCallbacksOps = {
///       on_timer: Some(fn(_w : Window, id : Int) { let _ = id }),
///       on_close: Some(fn(_w : Window) { true }),
///       on_frame: Some(fn(w : Window) { window_request_frame(w, 1) }),
///       on_focus: Some(fn(_w : Window, active : Bool) { let _ = active }),
///       hit_test: Some(fn(_w : Window, x : Int, y : Int) {
///         if y < 32 { BK_WINDOW_AREA_DRAG } else if x < 0 { BK_WINDOW_AREA_MAX } else { BK_WINDOW_AREA_CLIENT }
///       }),
///     }
///     window_set_callbacks(win, Some(ops))
///     let tid = window_timer(win, 250)
///     let _ = tid
///     window_request_frame(win, 1)
///     window_set_callbacks(win, None)
///     window_free(win)
///   }
///   None => ()
/// }
/// context_free(ctx)
/// node_free(root)
/// ```
pub fn window_set_callbacks(win : Window, ops : WindowCallbacksOps?) -> Unit {
  let token = window_handle_id(win)
  match ops {
    Some(ops) => {
      window_ensure_tramps()
      window_cb_registry[token] = ops
      if mbx_window_set_callbacks_ffi(win, token) == 0 {
        window_cb_registry.remove(token)
      }
    }
    None => {
      window_cb_registry.remove(token)
      let _ = mbx_window_set_callbacks_ffi(win, 0UL)
    }
  }
}

///|
/// Removes `win`'s `WindowCallbacksOps` from MoonBit's `window_cb_registry`
/// ONLY, leaving C's `win->cb` callback struct untouched on the window.
///
/// Explicit `@bui.window_free(win)` already calls `window_forget_callbacks(win)`
/// before releasing the window, so explicit `window_free` cleans this entry
/// automatically. Use this helper directly to clean a stale wrapper box token
/// (e.g. `w1` orphaned by installing on `w2`) or when dropping a window via GC
/// finalization without explicit `window_free`. Keyed by `window_handle_id(win)` (the
/// `Window` box address), so pass the same `Window` handle used to install.
/// Unlike `window_set_callbacks(win, None)`, C's function pointers and `data`
/// token stay installed in `win->cb`: if the window is NOT freed and C later
/// invokes them, the trampolines find no map entry and fall back to neutral
/// defaults — `on_timer`/`on_frame`/`on_focus` do nothing, `on_close` returns
/// `1` (ALLOWS the window to close), `hit_test` returns `0`
/// (`BK_WINDOW_AREA_CLIENT`). To disable callbacks while keeping the window
/// open and running safely, prefer `window_set_callbacks(win, None)`. Does
/// not touch C and works even on an already-freed `win` box (map removal by
/// box address only). UI thread recommended.
pub fn window_forget_callbacks(win : Window) -> Unit {
  window_cb_registry.remove(window_handle_id(win))
}

///|
/// Sets (or removes with `None`) a process-global event-loop stop check
/// `() -> Bool`, polled by native message loops to break out early.
///
/// When `Some(cb)` is installed, C stores `shim_window_stop_check` (returning
/// `1`/`0` from `cb()`); returning `true` breaks out of the loop:
/// - In `window_run` (`BK_window_run`) on Win32 and X11, returning `true`
///   breaks the `while` loop and RETURNS FROM `BK_window_run` — it does NOT
///   set the permanent `g_quit` quit flag and does NOT close any windows.
/// - Polling point varies by backend: on Windows `g_stop` is checked after
///   each dispatched message in both `BK_window_run` and `BK_window_pump`
///   (breaking the current pump batch); on X11 `g_stop` is checked once per
///   loop turn in `BK_window_run` after `turn(...)` (and `BK_window_pump` does
///   not check `g_stop` directly). It is only polled when the loop iterates /
///   processes messages, so an idle `GetMessageW` block is NOT interrupted by
///   a stop check alone (pair with `window_wake()` to wake a blocked loop).
/// - The null window backend (`kit_window_null.c`) implements
///   `BK_window_set_stop_check` as an empty no-op (callback never called).
///
/// `None` passes `NULL` to C to remove the check and clears the module-level
/// `stop_check_cb` `Ref`. Only one process-wide slot exists; a later
/// `window_set_stop_check` replaces the previous closure and drops it from the
/// `Ref` (no per-window scoping — applies to all windows on the process loop).
/// Install and clear on the loop's UI thread.
///
/// C: `void BK_window_set_stop_check(int (*stop)(void))`
pub fn window_set_stop_check(cb : (() -> Bool)?) -> Unit {
  window_ensure_tramps()
  stop_check_cb.val = cb
  match cb {
    Some(_) => mbx_window_set_stop_check_ffi(true)
    None => mbx_window_set_stop_check_ffi(false)
  }
}

///|
/// Initialises the cross-thread wake channel and sets (or with `None` clears)
/// the callback `() -> Int` run on the message-loop thread after each wake.
///
/// Call `window_wake_init` ON THE MESSAGE-LOOP THREAD (on Win32 it creates a
/// message-only `BUIKitWake` HWND owned by the calling thread via
/// `bk_window_wake_ready`; on X11 it creates a non-blocking pipe pair).
/// Afterwards `window_wake()` (`BK_window_wake`) is thread-safe and can be
/// called from any thread: on Win32 it posts `WM_BK_WAKE` once while pending
/// (`InterlockedExchange` coalesces multiple wakes before dispatch), on X11
/// it writes a byte to the pipe and the loop drains the pipe (`drain_wake`).
/// When the loop handles a wake ON THE LOOP THREAD, C runs `BK_image_poll()`
/// FIRST (handing finished background image decodes to the image cache) and
/// THEN invokes `cb()` (`g_wake_cb`) if non-NULL. Wakes coalesce and survive
/// Win32 modal move/resize loops (message-only window still receives messages).
///
/// Return `Int` is C's `BK_window_wake_init` result: `1` (non-zero) when the
/// cross-thread wake mechanism is ready (`g_wake_hwnd != NULL` on Win32, pipe
/// open on X11; note it is already non-zero on a live window backend even when
/// `cb` is `None`, and even for `window_wake_init(None)` because C still calls
/// `bk_window_wake_ready()`), `0` on failure or on backends without wake
/// support (null window backend `kit_window_null.c` always returns `0` and
/// ignores `cb`). Even when `None` (`g_wake_cb = NULL`), `BK_window_wake` still
/// triggers `BK_image_poll()` on Win32/X11 wakes (and image loading's default
/// notify uses `BK_window_wake` directly).
///
/// MoonBit signature quirk: `cb` has type `() -> Int`, but C's `BK_window_wake_init`
/// takes `void (*cb)(void)` — the C shim adapts via a `void` wrapper and
/// DISCARDS `cb`'s returned `Int` (`window_ensure_tramps` calls `Some(f) => f()`,
/// its result ignored by `shim_window_wake_cb`). Return any `Int` (e.g. `0`);
/// nothing in C reads it. Only one global `cb` is held in the `wake_init_cb`
/// module `Ref` (later calls replace and drop previous closure from the `Ref`).
/// Clearing with `window_wake_init(None)` drops `cb` from the `Ref` and sets
/// C `g_wake_cb = NULL` while leaving the wake HWND/pipe alive for future wakes.
/// Avoid closing over raw freed pointers; runs on UI thread so normal kit calls
/// are allowed inside `cb` (unlike worker-thread `image_set_notify` callbacks).
///
/// C: `int BK_window_wake_init(void (*cb)(void))`
///
/// Example:
/// ```mbt nocheck
/// let ready = window_wake_init(Some(fn() {
///   let _ = 0
///   0
/// }))
/// let _ = ready
/// window_wake()
/// let _ = window_wake_init(None)
/// ```
pub fn window_wake_init(cb : (() -> Int)?) -> Int {
  window_ensure_tramps()
  wake_init_cb.val = cb
  match cb {
    Some(_) => mbx_window_wake_init_ffi(true)
    None => mbx_window_wake_init_ffi(false)
  }
}
