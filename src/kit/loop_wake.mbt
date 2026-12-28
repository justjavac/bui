// Thin `@kit` wrappers over `@bui` external event-loop wake/wait primitives.
// Intentionally no `extern "c"` and no `core/async` dependency in `@kit`.

///|
/// Initializes the process-wide external event-loop wake object.
///
/// Call once on the message-loop thread before installing an external
/// `core/async` event loop (`@async.set_external_event_loop`), or rely on lazy
/// initialization inside `external_loop_wait`/`external_loop_wake_signal`.
/// Idempotent; returns `true` when ready (`false` only if Windows event handle
/// creation failed). No `core/async` runtime dependency is added to `@kit`.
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
/// Performs a pure C `SetEvent` on the process-wide auto-reset wake handle on
/// Windows without touching MoonBit heap values, closures or refcounts. Use
/// from `ExternalEventLoop::get_wakeup_callback_for_foreign_thread` as a
/// non-capturing closure `() => external_loop_wake_signal()`. Unlike
/// `PostMessageW` to a message-only window, this signal cannot be swallowed by
/// pumping window messages before waiting. Coalesces multiple pending signals
/// via the OS auto-reset event. No-op on non-Windows platforms.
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
/// `timeout_ms` is in milliseconds: `< 0` infinite (`INFINITE` on Windows),
/// `0` non-blocking poll (Windows only — Windows path calls
/// `MsgWaitForMultipleObjectsEx` directly even for `0`), `> 0` bounded wait in
/// ms. On Windows waits simultaneously on the external wake `Event` handle and
/// the thread message queue with `QS_ALLINPUT | QS_ALLPOSTMESSAGE` (`0x1DFF`)
/// and `MWMO_INPUTAVAILABLE`. Callers implementing `ExternalEventLoop::poll`
/// should pump window messages before and after calling this, never only
/// before it, so messages posted during the wait are dispatched promptly.
///
/// Returns on Windows: `0` wake event signaled (selected), `1` message queue
/// ready (Windows may return `1` when both event and queue are ready), `258`
/// (`WAIT_TIMEOUT`) timeout elapsed, `-1` on `WAIT_FAILED` (C already slept a
/// bounded ≤10 ms fallback to prevent spin loops). On non-Windows sleeps one
/// bounded `usleep` slice of at most 40 ms and returns `0`.
///
/// Example:
/// ```mbt nocheck
/// let code = external_loop_wait(0)
/// let _ = code
/// ```
pub fn external_loop_wait(timeout_ms : Int) -> Int {
  @bui.loop_wait(timeout_ms)
}
