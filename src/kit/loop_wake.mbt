// Thin `@kit` wrappers over `@bui` external event-loop wake/wait primitives.
// Intentionally no `extern "c"` and no `core/async` dependency in `@kit`.

///|
/// Initializes the process-wide external event-loop wake object.
///
/// Call once on the message-loop thread before installing an external
/// `core/async` event loop (`@async.set_external_event_loop`), or rely on lazy
/// initialization inside `external_loop_wait`/`external_loop_wake_signal`.
/// Idempotent; returns `true` when ready (`false` only if the OS wake object
/// could not be created: a Win32 event handle or the POSIX wake pipe). No
/// `core/async` runtime dependency is added to `@kit`.
///
/// Example:
/// ```mbt nocheck
/// let ready = external_loop_wake_init()
/// let _ = ready
/// ```
pub fn external_loop_wake_init() -> Bool {
  @bui.loop_wake_init()
}

///|
/// Signals a blocked external event loop from any thread (C-only wake).
///
/// Performs a pure C operation without touching MoonBit heap values, closures or
/// refcounts: `SetEvent` on the process-wide auto-reset wake handle on Windows,
/// or a one-byte non-blocking write into the wake self-pipe on POSIX
/// (macOS/Linux). Use from `ExternalEventLoop::get_wakeup_callback_for_foreign_thread`
/// as a non-capturing closure `() => external_loop_wake_signal()`. Unlike
/// `PostMessageW` to a message-only window, this signal cannot be swallowed by
/// pumping window messages before waiting. Multiple pending signals coalesce
/// (auto-reset event stays signaled; a full pipe already means "wake pending").
///
/// Example:
/// ```mbt nocheck
/// external_loop_wake_signal()
/// ```
pub fn external_loop_wake_signal() -> Unit {
  @bui.loop_wake_signal()
}

///|
/// Blocks for external-loop wakeups natively without pumping window messages.
///
/// `timeout_ms` is in milliseconds: `< 0` waits indefinitely, `0` polls without
/// blocking, `> 0` bounds the wait to at most `timeout_ms` ms.
///
/// - **Windows**: waits simultaneously on the external wake `Event` handle and
///   the thread message queue with `QS_ALLINPUT | QS_ALLPOSTMESSAGE` (`0x1DFF`)
///   and `MWMO_INPUTAVAILABLE`, so window messages and wake signals both end
///   the wait.
/// - **POSIX (macOS/Linux)**: `poll` on the wake self-pipe. Only
///   `external_loop_wake_signal()` ends the wait early; native window events are
///   delivered by BUI's pump and are not a wake source here, so callers that
///   must stay responsive to window input bound the wait by a short UI slice
///   (see `@async_window.WindowEventLoop`).
///
/// Callers implementing `ExternalEventLoop::poll` should pump window messages
/// before and after calling this, never only before it, so messages posted
/// during the wait are dispatched promptly.
///
/// Returns `0` when the wake signal was consumed (on POSIX after draining every
/// pending wake byte), `1` on Windows when message-queue input is ready (Windows
/// may return `1` when both event and queue are ready), `258` when `timeout_ms`
/// elapsed, and `-1` when the OS wait failed (C already slept a bounded ≤10 ms
/// fallback to prevent spin loops).
///
/// Example:
/// ```mbt nocheck
/// let code = external_loop_wait(0)
/// let _ = code
/// ```
pub fn external_loop_wait(timeout_ms : Int) -> Int {
  @bui.loop_wait(timeout_ms)
}
