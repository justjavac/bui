// Hand-written bindings: BK_window_set_callbacks, BK_window_set_stop_check,
// BK_window_wake_init.

///|
extern "c" fn window_borrow_raw_ffi(raw : UInt64) -> Window = "mbx_window_borrow_raw"

///|
#borrow(win)
extern "c" fn mbx_window_set_callbacks_ffi(win : Window, token : UInt64) -> Unit = "mbx_window_set_callbacks"

///|
extern "c" fn mbx_window_set_stop_check_ffi(on : Bool) -> Unit = "mbx_window_set_stop_check"

///|
extern "c" fn mbx_window_wake_init_ffi(on : Bool) -> Int = "mbx_window_wake_init"

///|
/// The window callbacks a `Window` can be given. Every handler is optional.
/// Every `Window` passed to a handler is a borrowed handle (`is_owned()` is
/// `false`; `window_free` on it is a no-op).
pub(all) struct WindowCallbacksOps {
  /// Timer `id` elapsed (`window_timer` / `Host.schedule`).
  on_timer : ((Window, Int) -> Unit)?
  /// The user asked to close the window (`WM_CLOSE` / `BK_EV` close request):
  /// return `true` to allow closing (passed to C as `1`) or `false` to keep it
  /// open (`0`). When omitted (`None`), closing is allowed (`1`).
  on_close : ((Window) -> Bool)?
  /// Called before a frame requested with `window_request_frame` is drawn.
  on_frame : ((Window) -> Unit)?
  /// Keyboard focus gained (`true`) or lost (`false`).
  on_focus : ((Window, Bool) -> Unit)?
  /// Hit-test for a custom title bar: called as `(win, x, y)` in physical
  /// pixels, returns a `BK_WINDOW_AREA_*` value (`0` = `BK_WINDOW_AREA_CLIENT`
  /// when omitted). Only used by windows drawing their own title bar
  /// (`"override"` = `2`).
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
/// C: `void BK_window_set_callbacks(BKWindow * win, const BKWindowCallbacks * cb)`
///
/// Installs window callbacks (or clears them with `None`). C copies the
/// callback struct; MoonBit closures are kept in a module registry keyed by
/// `win`'s handle identity, replaced by a later `window_set_callbacks` on the
/// same `win` and removed by `None` or `window_forget_callbacks`.
pub fn window_set_callbacks(win : Window, ops : WindowCallbacksOps?) -> Unit {
  let token = window_handle_id(win)
  match ops {
    Some(ops) => {
      window_ensure_tramps()
      window_cb_registry[token] = ops
      mbx_window_set_callbacks_ffi(win, token)
    }
    None => {
      window_cb_registry.remove(token)
      mbx_window_set_callbacks_ffi(win, 0UL)
    }
  }
}

///|
/// Drops the callbacks installed on `win` from the MoonBit registry only
/// (call before freeing the window). To detach C callbacks while keeping the
/// window open, call `window_set_callbacks(win, None)` instead.
pub fn window_forget_callbacks(win : Window) -> Unit {
  window_cb_registry.remove(window_handle_id(win))
}

///|
/// C: `void BK_window_set_stop_check(int (*stop)(void))`
///
/// Sets the process-wide event-loop stop check (`Some(cb)` stops the loop when
/// `cb` returns `true`, polled after each message; `None` passes NULL to C to
/// remove it). Holds only one callback at a time in a module-level `Ref`; a
/// later call replaces the previous closure.
pub fn window_set_stop_check(cb : (() -> Bool)?) -> Unit {
  window_ensure_tramps()
  stop_check_cb.val = cb
  match cb {
    Some(_) => mbx_window_set_stop_check_ffi(true)
    None => mbx_window_set_stop_check_ffi(false)
  }
}

///|
/// C: `int BK_window_wake_init(void (*cb)(void))`
///
/// Installs (or with `None` clears, passing `NULL` to C) the process-wide wake
/// callback. Call on the message-loop thread; afterwards another thread can
/// call `window_wake()` (`BK_window_wake`) to wake the loop, which then invokes
/// `cb` on the loop thread (wakes are coalesced). Returns C's
/// `BK_window_wake_init` status: non-zero when the platform's cross-thread wake
/// mechanism is ready, `0` otherwise (e.g. the null window backend). `cb` is a
/// `() -> Int` in MoonBit, but C stores it as `void (*)(void)` and ignores its
/// return value. Only one callback is kept in a module-level `Ref`.
pub fn window_wake_init(cb : (() -> Int)?) -> Int {
  window_ensure_tramps()
  wake_init_cb.val = cb
  match cb {
    Some(_) => mbx_window_wake_init_ffi(true)
    None => mbx_window_wake_init_ffi(false)
  }
}
