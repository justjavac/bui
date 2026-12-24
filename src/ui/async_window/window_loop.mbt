// Drives `@ui.WindowHost` inside `moonbitlang/core/async`'s official external
// event loop mode (`@async.set_external_event_loop`), so desktop apps can use
// coroutine HTTP/filesystem IO alongside a native BUI window with zero hand-written
// platform event-loop glue in user code.
//
// `core/async` spawns only a C IO-waiter thread; all MoonBit coroutines and all
// BUI window callbacks run on the main thread. `poll` bounds native waiting by
// `min(async timeout, host.wake_delay())`, dispatches BUI window messages via
// `WindowHost::pump()` (`@kit.pump()`), and never busy-polls. The C waiter thread
// wakes it through `@kit.wake()` (a coalesced `PostMessageW` with no MoonBit
// heap/refcount work, satisfying `ExternalEventLoop` thread-safety rules).

///|
const QS_ALLINPUT_MASK : Int32 = 0x1CFF

///|
const MWMO_INPUTAVAILABLE_FLAG : Int32 = 0x0004

///|
const INFINITE_MS : Int32 = -1

///|
#cfg(platform="windows")
#borrow(handles)
extern "c" fn msg_wait_objects_ex(
  ncount : Int32,
  handles : Bytes,
  ms : Int32,
  wake_mask : Int32,
  flags : Int32,
) -> Int32 = "MsgWaitForMultipleObjectsEx"

///|
#cfg(not(platform="windows"))
extern "c" fn usleep_ffi(usec : Int32) -> Int32 = "usleep"

///|
#cfg(platform="windows")
fn wait_native_events(timeout_ms : Int32?) -> Unit {
  let ms = match timeout_ms {
    Some(m) => if m < 0 { 0 } else { m }
    None => INFINITE_MS
  }
  let _ = msg_wait_objects_ex(
    0,
    b"",
    ms,
    QS_ALLINPUT_MASK,
    MWMO_INPUTAVAILABLE_FLAG,
  )
}

///|
#cfg(not(platform="windows"))
fn wait_native_events(timeout_ms : Int32?) -> Unit {
  let slice_ms : Int32 = match timeout_ms {
    Some(m) => if m <= 0 { 0 } else if m > 40 { 40 } else { m }
    None => 40
  }
  if slice_ms > 0 {
    let _ = usleep_ffi(slice_ms * 1000)
  }
}

///|
fn min_timeout(a : Int32?, b : Int32?) -> Int32? {
  match (a, b) {
    (Some(x), Some(y)) => Some(if x < y { x } else { y })
    (Some(x), None) => Some(x)
    (None, Some(y)) => Some(y)
    (None, None) => None
  }
}

///|
/// `moonbitlang/core/async` `ExternalEventLoop` adapter for a `@ui.WindowHost`.
///
/// You normally do not construct or drive this type directly — call
/// [`run_window`] as the first step of your window startup path instead.
/// Use `WindowEventLoop` directly only when integrating a custom coroutine
/// scheduler lifecycle.
struct WindowEventLoop {
  mut host : @ui.WindowHost?
}

///|
/// Creates an unattached loop adapter. Until `attach_host` is called, `poll`
/// returns immediately without blocking and `terminate` is a no-op.
///
/// ```mbt nocheck
/// let extloop = @async_window.WindowEventLoop::new()
/// @async.set_external_event_loop(extloop)
/// let _ = @kit.wake_init(None)
/// ```
pub fn WindowEventLoop::new() -> WindowEventLoop {
  { host: None }
}

///|
/// Attaches `host` so `poll` pumps window messages and bounds waiting by
/// `host.wake_delay()`, and `terminate` releases `host`.
pub fn WindowEventLoop::attach_host(
  self : WindowEventLoop,
  host : @ui.WindowHost,
) -> Unit {
  self.host = Some(host)
}

///|
/// Implements `ExternalEventLoop::poll`: pumps pending window messages, then
/// (only when the bounded timeout is `None` or `> 0`) waits for native window or
/// foreign-thread wakeup events, then pumps again. `Some(0)` never blocks.
pub fn WindowEventLoop::poll(
  self : WindowEventLoop,
  timeout? : Int32,
) -> Unit {
  self.poll_loop(timeout)
}

///|
fn WindowEventLoop::poll_loop(self : WindowEventLoop, timeout : Int32?) -> Unit {
  match self.host {
    Some(host) => {
      host.pump()
      let eff = min_timeout(timeout, host.wake_delay())
      let do_wait = match eff {
        Some(ms) => ms > 0
        None => true
      }
      if do_wait {
        wait_native_events(eff)
        host.pump()
      }
    }
    None => ()
  }
}

///|
/// Implements `ExternalEventLoop::terminate`: releases the attached
/// `WindowHost` (idempotent). Called by `core/async` after `async fn main`
/// returns, per the external event loop lifecycle contract.
pub fn WindowEventLoop::terminate(self : WindowEventLoop) -> Unit {
  self.terminate_host()
}

///|
fn WindowEventLoop::terminate_host(self : WindowEventLoop) -> Unit {
  match self.host {
    Some(host) => host.free()
    None => ()
  }
  self.host = None
}

///|
impl @external_loop.ExternalEventLoop for WindowEventLoop with fn poll(
  self,
  timeout?,
) {
  self.poll_loop(timeout)
}

///|
impl @external_loop.ExternalEventLoop for WindowEventLoop with fn get_wakeup_callback_for_foreign_thread(
  _self,
) {
  () => @kit.wake()
}

///|
impl @external_loop.ExternalEventLoop for WindowEventLoop with fn terminate(
  self,
) {
  self.terminate_host()
}

///|
/// Runs `app` in a native BUI window driven by `core/async` coroutines.
///
/// Lifecycle and ordering guarantees:
/// 1. Synchronously (before any coroutine suspension inside this function) it
///    installs `WindowEventLoop` via `@async.set_external_event_loop` and calls
///    `@kit.wake_init(None)`.
/// 2. Mounts `app` with `app.mount_window` (returns immediately if window
///    creation fails, freeing nothing twice since `terminate` sees no host).
/// 3. Enters `@async.with_task_group`: calls `on_start(group)` synchronously so
///    you can spawn network/download coroutines with `group.spawn` or
///    `group.spawn_bg`, then sleeps 50ms per tick until `host.is_open()` is
///    false (the window was closed by the user or code).
/// 4. Runs `on_close()` (e.g. your engine shutdown hook) inside the task group
///    after the window closes, then lets `with_task_group` cancel and join any
///    remaining child coroutines.
/// 5. When `async fn main` returns, `core/async` invokes `terminate` on the
///    external loop, which calls `host.free()` (`WindowHost::free` is idempotent
///    and releases window, context, session and font threads).
///
/// IMPORTANT: Call this **before any `async` suspension** in your process
/// (e.g. the first statement of `async fn main`, or immediately after a purely
/// synchronous CLI branch that returns without running async code). Once any
/// default event loop has started, `set_external_event_loop` is too late.
///
/// ```mbt nocheck
/// async fn main {
///   let app = @ui.elmish(model=0, view=..., update=...)
///   @async_window.run_window(
///     app,
///     title="My Downloader",
///     width=1040,
///     height=780,
///     on_start=fn(group) { start_workers(group) },
///     on_close=fn() { stop_workers() },
///   )
/// }
/// ```
pub async fn run_window(
  app : @ui.App,
  title? : String,
  width? : Int,
  height? : Int,
  theme? : @style.Theme,
  on_start? : (@async.TaskGroup) -> Unit,
  on_close? : () -> Unit,
) -> Unit {
  let extloop = WindowEventLoop::new()
  @async.set_external_event_loop(extloop)
  let _ = @kit.wake_init(None)
  match app.mount_window(title?=title, width?=width, height?=height, theme?=theme) {
    None => return
    Some(host) => {
      extloop.attach_host(host)
      @async.with_task_group(async fn(group : @async.TaskGroup) -> Unit {
        match on_start {
          Some(f) => f(group)
          None => ()
        }
        while host.is_open() {
          @async.sleep(50)
        }
        match on_close {
          Some(f) => f()
          None => ()
        }
      })
    }
  }
}
