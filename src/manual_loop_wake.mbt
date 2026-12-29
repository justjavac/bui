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
/// Initializes the process-wide external event-loop wake object (idempotent).
///
/// Windows lazily creates one unnamed, non-inheritable auto-reset `Event` handle
/// that lives until process exit; POSIX (macOS/Linux) lazily creates a
/// non-blocking self-pipe (`O_NONBLOCK` + `FD_CLOEXEC`) that lives until process
/// exit. Both are created on first use (including first `loop_wake_signal` from
/// any thread) through an atomic/once-guarded init. It is safe to call
/// repeatedly and from any thread, but external event-loop drivers should call
/// it once on the loop thread before `@async.set_external_event_loop`.
/// Returns `true` when the wake object is ready, `false` if OS resource creation
/// failed.
///
/// C: `int32_t mbx_loop_wake_init(void)`
pub fn loop_wake_init() -> Bool {
  mbx_loop_wake_init_ffi() != 0
}

///|
/// Signals the external event-loop wake object from any thread.
///
/// Thread-safe C-only operation that touches **no** MoonBit heap values,
/// closures or reference counts: performs `SetEvent` on the process-wide
/// auto-reset event on Windows, or writes one non-blocking byte into the
/// wake self-pipe on POSIX. Designed for `ExternalEventLoop`
/// `get_wakeup_callback_for_foreign_thread` via a non-capturing closure. The
/// signal lives in the kernel object / pipe until consumed by `loop_wait`, so a
/// window-message `pump` before waiting cannot swallow it. Multiple signals
/// while one is still pending coalesce (auto-reset event stays signaled; a full
/// pipe already means "wake pending"), matching `core/async`'s single
/// outstanding waiter batch handshake.
///
/// C: `void mbx_loop_wake_signal(void)`
pub fn loop_wake_signal() -> Unit {
  mbx_loop_wake_signal_ffi()
}

///|
/// Waits natively for external-loop wakeups without pumping window messages.
///
/// `timeout_ms` is in milliseconds: `< 0` waits indefinitely, `0` polls without
/// blocking, `> 0` bounds the wait to at most `timeout_ms` ms. Never calls
/// `@kit.pump()` itself, so the caller controls exactly when window callbacks
/// run.
///
/// Platform behavior:
/// - **Windows**: `MsgWaitForMultipleObjectsEx` with `nCount = 1` on the
///   process-wide auto-reset event handle plus wake mask
///   `QS_ALLINPUT | QS_ALLPOSTMESSAGE` (`0x1DFF`, superset of `QS_ALLINPUT`
///   that also includes window-directed posted messages) and
///   `MWMO_INPUTAVAILABLE`. Window messages wake the wait together with the
///   wake event.
/// - **POSIX (macOS/Linux)**: `poll` on the read end of the wake self-pipe.
///   Only `loop_wake_signal()` (and pipe closure) ends the wait early; native
///   window events arrive through BUI's own pump and are **not** a wake source
///   here. Callers that must stay responsive to window input bound this wait by
///   a short UI slice themselves (see `WindowEventLoop`).
/// - A deadline is used on POSIX so an `EINTR` retry never extends the timeout.
///
/// Return value:
/// - `0`: the external-loop wake signal was consumed. (On POSIX this happens
///   after draining every pending wake byte.)
/// - `1` (Windows only, `WAIT_OBJECT_0 + 1`): thread/window message queue input
///   is available. When both the event and matching queue input are ready
///   simultaneously, Windows may return `1` (queue condition);
///   `ExternalEventLoop::poll` returns `Unit` and lets `core/async` drain its IO
///   waiter afterwards, so both `0` and `1` are successful non-blocking wakes.
/// - `258` (`WAIT_TIMEOUT` parity on both platforms): `timeout_ms` elapsed with
///   no wake.
/// - `-1`: the OS wait failed (a bounded fallback sleep of at most 10 ms already
///   ran inside C so callers never busy-spin on repeated failures).
///
/// C: `int32_t mbx_loop_wait(int32_t timeout_ms)`
///
/// Example:
/// ```mbt nocheck
/// let _ = loop_wake_init()
/// loop_wake_signal()
/// let r = loop_wait(100)
/// let _ = r
/// ```
pub fn loop_wait(timeout_ms : Int) -> Int {
  mbx_loop_wait_ffi(timeout_ms)
}
