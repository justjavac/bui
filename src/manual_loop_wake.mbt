// Hand-written bindings for cross-thread external event-loop wake/wait
// primitives implemented in `src/wrapper_manual.c` (pure C synchronization
// objects; never touch MoonBit heap objects from foreign threads).

///|
extern "c" fn mbx_loop_wake_init_ffi() -> Int = "mbx_loop_wake_init"

///|
extern "c" fn mbx_loop_wake_signal_ffi() -> Unit = "mbx_loop_wake_signal"

///|
extern "c" fn mbx_loop_wait_ffi(timeout_ms : Int) -> Int = "mbx_loop_wait"

///|
#cfg(not(platform="windows"))
extern "c" fn loop_usleep_ffi(usec : Int) -> Int = "usleep"

///|
/// Initializes the process-wide external event-loop wake object (idempotent).
///
/// On Windows this lazily creates one unnamed, non-inheritable auto-reset
/// `Event` handle that lives until process exit. It is safe to call repeatedly
/// and safe to call from any thread, but external event-loop drivers should
/// call it once on the loop thread before `@async.set_external_event_loop`.
/// Returns `true` when the wake object is ready, `false` if OS handle creation
/// failed (on non-Windows always returns `true` because no handle is needed).
///
/// C: `int32_t mbx_loop_wake_init(void)`
pub fn loop_wake_init() -> Bool {
  mbx_loop_wake_init_ffi() != 0
}

///|
/// Signals the external event-loop wake object from any thread.
///
/// Thread-safe C-only operation: performs `SetEvent` on the process-wide
/// auto-reset event on Windows and touches **no** MoonBit heap values, closures
/// or reference counts. Designed for `ExternalEventLoop`
/// `get_wakeup_callback_for_foreign_thread` via a non-capturing closure. The
/// signal lives in the kernel event object until consumed by `loop_wait`, so a
/// window-message `pump` before waiting cannot swallow it. Coalesces multiple
/// signals into one pending event state while already signaled (matching
/// `core/async`'s single outstanding waiter batch handshake). No-op on
/// non-Windows platforms (their loops use bounded timed waits).
///
/// C: `void mbx_loop_wake_signal(void)`
pub fn loop_wake_signal() -> Unit {
  mbx_loop_wake_signal_ffi()
}

///|
/// Waits natively for external-loop wakeups without pumping window messages.
///
/// On Windows (`#cfg(platform="windows")`) calls
/// `MsgWaitForMultipleObjectsEx` with `nCount = 1` on the process-wide
/// auto-reset event handle plus wake mask `QS_ALLINPUT | QS_ALLPOSTMESSAGE`
/// (`0x1DFF`, superset of `QS_ALLINPUT` that also includes window-directed
/// posted messages) and `MWMO_INPUTAVAILABLE`. `timeout_ms` is in milliseconds:
/// `< 0` waits indefinitely (`INFINITE`), `0` polls without blocking, `> 0`
/// bounds the wait to at most `timeout_ms` ms. Never calls `@kit.pump()` itself,
/// so the caller controls exactly when window callbacks run.
///
/// Return value on Windows:
/// - `0` (`WAIT_OBJECT_0`): the external-loop wake event was signaled/consumed.
/// - `1` (`WAIT_OBJECT_0 + 1`): thread/window message queue input is available.
///   When both the event and matching queue input are ready simultaneously,
///   Windows may return `1` (queue condition); `ExternalEventLoop::poll`
///   returns `Unit` and lets `core/async` drain its IO waiter afterwards, so
///   both `0` and `1` are successful non-blocking wakes.
/// - `258` (`WAIT_TIMEOUT`): timeout elapsed with no wake.
/// - `-1`: `WAIT_FAILED` occurred (a bounded fallback sleep of at most 10 ms
///   already ran inside C so callers never busy-spin on repeated failures).
///
/// On non-Windows (`#cfg(not(platform="windows"))`) sleeps one bounded `usleep`
/// slice (`min(timeout_ms, 40)` ms, default slice 40 ms for `timeout_ms < 0`, no
/// sleep for `timeout_ms == 0`) and returns `0`.
///
/// C: `int32_t mbx_loop_wait(int32_t timeout_ms)` (Windows)
///
/// Example:
/// ```mbt nocheck
/// let _ = loop_wake_init()
/// loop_wake_signal()
/// let r = loop_wait(100)
/// let _ = r
/// ```
#cfg(platform="windows")
pub fn loop_wait(timeout_ms : Int) -> Int {
  mbx_loop_wait_ffi(timeout_ms)
}

///|
/// Waits natively for external-loop wakeups on non-Windows targets.
///
/// Sleeps one bounded `usleep` slice (`min(timeout_ms, 40)` ms, default 40 ms
/// when `timeout_ms < 0`, no sleep when `timeout_ms <= 0`) and returns `0`.
/// See the Windows overload doc for full external-loop integration semantics.
///
/// C: `int32_t mbx_loop_wait(int32_t timeout_ms)` (Windows native wait)
///
/// Example:
/// ```mbt nocheck
/// let r = loop_wait(0)
/// let _ = r
/// ```
#cfg(not(platform="windows"))
pub fn loop_wait(timeout_ms : Int) -> Int {
  let slice_ms = if timeout_ms < 0 {
    40
  } else if timeout_ms <= 0 {
    timeout_ms
  } else if timeout_ms > 40 {
    40
  } else {
    timeout_ms
  }
  if slice_ms > 0 {
    let _ = loop_usleep_ffi(slice_ms * 1000)
  }
  0
}
