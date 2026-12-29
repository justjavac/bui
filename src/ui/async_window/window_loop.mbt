// Drives `@ui.WindowHost` inside `moonbitlang/core/async`'s official external
// event loop mode (`@async.set_external_event_loop`), so desktop apps can use
// coroutine HTTP/filesystem IO alongside a native BUI window with zero hand-written
// platform event-loop glue in user code.
//
// `core/async` spawns only a C IO-waiter thread; all MoonBit coroutines and all
// BUI window callbacks run on the main thread. `poll` dispatches BUI window
// messages via `WindowHost::pump()` (`@kit.pump()`), bounds native waiting by
// `min(timeout - pump time, host.wake_delay(), platform slice)` and never
// busy-polls. The C waiter thread wakes it through
// `@kit.external_loop_wake_signal()`: on Windows a pure C `SetEvent` on a
// process-wide auto-reset event handle, on POSIX a non-blocking one-byte write
// into a process-wide self-pipe; both touch no MoonBit heap/refcount state,
// satisfying `ExternalEventLoop` thread-safety rules.

///|
extern "c" fn loop_now_ms_ffi() -> Double = "mbx_loop_now_ms"

///|
#cfg(not(platform="windows"))
const POSIX_WAIT_SLICE_MS : Int32 = 16

///|
#cfg(platform="windows")
fn wait_slice_cap_ms() -> Int32? {
  None
}

///|
#cfg(not(platform="windows"))
fn wait_slice_cap_ms() -> Int32? {
  Some(POSIX_WAIT_SLICE_MS)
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
/// Remaining caller wait budget after the first `host.pump()` consumed
/// `elapsed_ms`. `None` (unbounded) stays `None`; elapsed time is clamped at
/// zero and the result is never negative.
fn remaining_timeout_ms(timeout : Int32?, elapsed_ms : Double) -> Int32? {
  match timeout {
    Some(ms) =>
      if elapsed_ms >= ms.to_double() {
        Some(0)
      } else if elapsed_ms <= 0.0 {
        Some(ms)
      } else {
        Some(ms - elapsed_ms.to_int())
      }
    None => None
  }
}

///|
/// `moonbitlang/core/async` `ExternalEventLoop` adapter for a `@ui.WindowHost`.
///
/// Bridges `@ui.WindowHost` into `moonbitlang/core/async`'s official external
/// event loop mode so native BUI windows and `core/async` coroutine IO share
/// the main thread. `WindowEventLoop` implements
/// `@external_loop.ExternalEventLoop` (from
/// `moonbitlang/core/async/external_loop_integration`):
///
/// - `poll` dispatches this adapter's `WindowEventLoop::poll` behavior (see
///   [`WindowEventLoop::poll`]). The loop callback in `core/async` polls this
///   adapter instead of running its default native message loop.
/// - `get_wakeup_callback_for_foreign_thread` returns the non-capturing closure
///   `() => @kit.external_loop_wake_signal()`. It performs only a pure C wake
///   (`SetEvent` on Windows, a one-byte self-pipe write on POSIX) with zero
///   MoonBit heap, GC, or reference-count work, which makes it safe to call from
///   `core/async`'s foreign IO-waiter C thread.
/// - `terminate` calls [`WindowEventLoop::terminate`] (idempotently releases
///   the attached `WindowHost`).
///
/// Threading and ownership model:
/// - `core/async` runs all MoonBit coroutines, BUI `Session` updates, and native
///   window callbacks on the **main thread**; it spawns only a C IO-waiter
///   thread to wait on OS IO readiness and wake the main thread through
///   `@kit.external_loop_wake_signal()` (`SetEvent` on Windows, self-pipe write
///   on POSIX). Never spawn raw OS threads that touch MoonBit values or
///   block the main thread with OS `Sleep` inside coroutines.
/// - The adapter stores an optional `@ui.WindowHost` handle. `WindowEventLoop::new`
///   leaves it `None`; `WindowEventLoop::attach_host` sets it;
///   `WindowEventLoop::terminate` calls `host.free()` once (idempotent on
///   `WindowHost`) and resets it to `None`.
///
/// `WindowEventLoop`'s `ExternalEventLoop` implementation is `pub`, so you can
/// also pass `WindowEventLoop::new()` directly to `@async.set_external_event_loop`
/// when building a custom external-loop driver. For standard window apps prefer
/// [`run_window`], which installs the loop, mounts the host and manages the
/// close/task-group lifecycle in one call. Never combine manual
/// `set_external_event_loop` with `run_window` in the same process (registering
/// a second external event loop aborts).
struct WindowEventLoop {
  mut host : @ui.WindowHost?
}

///|
/// Creates an unattached loop adapter (`host` starts as `None`).
///
/// Until `attach_host` is called - and again after `terminate` - `poll` returns
/// immediately without pumping messages or blocking (regardless of `timeout`)
/// and `terminate` is a no-op.
///
/// When installing the adapter manually with `@async.set_external_event_loop`,
/// you must do so before any `async` suspension in the process (or inside
/// `fn init` before the loop starts). `set_external_event_loop` aborts if the
/// default event loop has already started or if another external loop was
/// already registered. Do not combine manual `set_external_event_loop` with
/// `run_window` in the same process, because `run_window` installs its own
/// `WindowEventLoop` and would hit that duplicate-registration abort. For
/// normal applications prefer `run_window` over manual setup.
///
/// Example:
/// ```mbt nocheck
/// let extloop = WindowEventLoop::new()
/// let _ = @kit.external_loop_wake_init()
/// @async.set_external_event_loop(extloop)
/// extloop.poll(timeout=0)
/// extloop.terminate()
/// extloop.terminate()
/// ```
pub fn WindowEventLoop::new() -> WindowEventLoop {
  { host: None }
}

///|
/// Attaches `host` to this loop adapter (stores `Some(host)`).
///
/// Once attached:
/// - `poll` pumps pending window messages through `host.pump()` and bounds
///   native waiting by `host.wake_delay()` as well as the caller's `timeout`.
/// - `terminate` (and the `ExternalEventLoop` `terminate` hook) calls
///   `host.free()` and clears the stored reference to `None`.
///
/// Ownership and lifetime notes:
/// - `host` is a normal `WindowHost` created by `App::mount_window`. After
///   attaching, treat this loop as responsible for the final `host.free()`;
///   `WindowHost::free` itself is idempotent, so calling `host.free()` explicitly
///   as well never double-frees native resources.
/// - Re-calling `attach_host` simply overwrites the stored reference without
///   freeing a previously attached host. If you swap hosts manually, terminate
///   or free the old host yourself first. `run_window` calls `attach_host` at
///   most once per adapter.
pub fn WindowEventLoop::attach_host(
  self : WindowEventLoop,
  host : @ui.WindowHost,
) -> Unit {
  self.host = Some(host)
}

///|
/// Implements `ExternalEventLoop::poll`: dispatches pending window messages and
/// waits (when allowed) for native window or foreign-thread wakeup events.
///
/// Signature: `pub fn WindowEventLoop::poll(self : WindowEventLoop, timeout? : Int32) -> Unit`.
/// `timeout` is an optional timeout in **milliseconds**; omitting it passes
/// `None` (unbounded by the caller, still bounded by `host.wake_delay()` and,
/// on POSIX, by the native wait slice cap).
///
/// Exact behavior (shared by this method and the `ExternalEventLoop` trait impl):
///
/// 1. If no host is attached (`host` is `None`, before `attach_host` or after
///    `terminate`), returns immediately without pumping or waiting - even when
///    `timeout` is `None` or large.
/// 2. With an attached `host`, records a monotonic timestamp, calls
///    `host.pump()` once (`@kit.pump()`, invoking BUI window callbacks on the
///    main thread), and measures how long that pump took. `pump()` is not
///    guaranteed to return immediately on every backend (BUI's X11 pump waits
///    for the next scheduled frame when one is pending), so the pump's elapsed
///    time is charged against the caller's `timeout` budget instead of waiting
///    the full timeout again afterwards.
/// 3. Remaining caller budget: `remaining = max(0, timeout - pump_elapsed)`
///    (`None` stays unbounded). The effective wait is
///    `eff = min(remaining, host.wake_delay(), wait_slice_cap_ms())`, where
///    `wake_delay()` returns `None` when idle, otherwise `Some(ms)` with
///    `ms >= 1` for CSS animations, `on_animation_frame`, `Cmd::delay`, or
///    `every` timers, and `wait_slice_cap_ms()` is `None` on Windows and
///    `Some(16)` on POSIX.
/// 4. Decides whether to block: `None` waits indefinitely, `Some(ms)` waits only
///    when `ms > 0`. For `Some(0)` (a coroutine timer is due immediately, or the
///    first pump already consumed the whole budget) `poll` never enters the
///    native wait and returns right after step 2's `host.pump()`. On a backend
///    whose pump itself blocks for a frame, that single pump can still take
///    time, but `poll` adds no second wait on top of it.
/// 5. When it waits, it waits for the external wake (and, on Windows, thread
///    message queue input) and then calls `host.pump()` a second time after
///    waking, so messages posted during the wait are dispatched before
///    `core/async` resumes coroutines.
///
/// Platform wait details (via `@kit.external_loop_wait`):
/// - Windows: calls `MsgWaitForMultipleObjectsEx` with `nCount = 1` on a
///   process-wide auto-reset wake `Event` handle plus wake mask
///   `QS_ALLINPUT | QS_ALLPOSTMESSAGE` (`0x1DFF`) and `MWMO_INPUTAVAILABLE`
///   (`0x4`). The event signal lives in a kernel object rather than a window
///   message, so the `host.pump()` before waiting cannot swallow an IO wake,
///   and window-directed `PostMessageW` messages (including `@kit.wake()`) also
///   wake the wait via `QS_ALLPOSTMESSAGE`, so no slice cap is needed. `None`
///   maps to `INFINITE` (`-1`).
/// - POSIX (macOS/Linux): calls `poll(2)` on the process-wide wake self-pipe
///   (deadline-bounded, `EINTR`-safe). BUI's public API exposes no native
///   X11/Wayland/Cocoa event descriptor to wait on, so only
///   `external_loop_wake_signal()` ends this wait early; each wait is capped at
///   16 ms (`POSIX_WAIT_SLICE_MS`) so input, timers and animation frames stay
///   responsive. Waits that would be longer (an idle window, a long
///   `Cmd::delay`) are served as repeated ≤16 ms slices, each followed by a
///   fresh `host.pump()`.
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
      let pump_start = loop_now_ms_ffi()
      host.pump()
      let pump_elapsed = loop_now_ms_ffi() - pump_start
      let eff = min_timeout(
        min_timeout(
          remaining_timeout_ms(timeout, pump_elapsed),
          host.wake_delay(),
        ),
        wait_slice_cap_ms(),
      )
      let do_wait = match eff {
        Some(ms) => ms > 0
        None => true
      }
      if do_wait {
        let ms = match eff {
          Some(m) => m
          None => -1
        }
        let _ = @kit.external_loop_wait(ms)
        host.pump()
      }
    }
    None => ()
  }
}

///|
/// Implements `ExternalEventLoop::terminate` for this adapter: releases the
/// attached `WindowHost` and detaches it from the loop.
///
/// Behavior:
/// - If a host is attached (`self.host` is `Some(host)`), calls `host.free()`
///   and then sets the stored slot to `None`. `WindowHost::free` releases the
///   native window, kit context, frame node, and session (running `Session`
///   free hooks, which unload `elmish` subscriptions and dispose native input
///   islands) and synchronizes font index threads; it is guarded by its own
///   freed flag and is itself idempotent.
/// - If no host is attached (never attached, or already terminated), does
///   nothing and leaves `self.host` as `None`.
/// - Safe to call multiple times. After `terminate`, `poll` returns immediately
///   without pumping or blocking.
///
/// Who calls it: when `WindowEventLoop` is installed as `core/async`'s external
/// event loop, `core/async` invokes `ExternalEventLoop::terminate` from a
/// `defer` when `with_event_loop` exits the external loop (after `async fn main`
/// and all remaining coroutines on that loop have finished, or when the loop
/// unwinds). `run_window` itself does not call `terminate`: it returns after
/// `on_close` and task-group teardown and leaves final `host.free()` to loop
/// exit. Do not use a host's session after `terminate` has freed that host.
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
/// `ExternalEventLoop::poll` implementation delegating to `WindowEventLoop::poll`
/// (`poll_loop`): pumps the attached host, bounds native waiting by `timeout`
/// and `host.wake_delay()`, and returns immediately when no host is attached.
pub impl @external_loop.ExternalEventLoop for WindowEventLoop with fn poll(
  self,
  timeout?,
) {
  self.poll_loop(timeout)
}

///|
/// `ExternalEventLoop::get_wakeup_callback_for_foreign_thread` implementation:
/// returns the non-capturing closure `() => @kit.external_loop_wake_signal()`,
/// which performs a pure C wake (`SetEvent` on Windows, a one-byte self-pipe
/// write on POSIX) and is safe to invoke from `core/async`'s C IO-waiter thread.
pub impl @external_loop.ExternalEventLoop for WindowEventLoop with fn get_wakeup_callback_for_foreign_thread(
  _self,
) {
  () => @kit.external_loop_wake_signal()
}

///|
/// `ExternalEventLoop::terminate` implementation delegating to
/// `WindowEventLoop::terminate`: frees the attached `WindowHost` once and
/// detaches it (`None`). Invoked by `core/async` when the external loop exits.
pub impl @external_loop.ExternalEventLoop for WindowEventLoop with fn terminate(
  self,
) {
  self.terminate_host()
}

///|
/// Runs `app` in a native BUI window driven by `moonbitlang/core/async`
/// coroutines (official `ExternalEventLoop` mode).
///
/// Full signature: `pub async fn run_window(app : @ui.App, title? : String, width? : Int, height? : Int, theme? : @style.Theme, on_start? : (@async.TaskGroup) -> Unit, on_close? : () -> Unit, on_mounted? : (@ui.WindowHost) -> Unit) -> Unit`.
///
/// Parameters and defaults:
/// - `app` (required positional): the `@ui.App` to mount (typically built with
///   `@ui.elmish`, `@ui.App::new` or `@ui.new`). Mounting uses
///   `app.mount_window(title?=title, width?=width, height?=height, theme?=theme)`;
///   `mount_window`'s extra `gpu`/`resizable`/`scale` flags are not exposed here.
/// - `title?`: native window title; default `"rabbita_bui"`.
/// - `width?`, `height?`: initial window size in pixels (`Int`); defaults `640`
///   and `480`.
/// - `theme?`: initial `@style.Theme`; default `@style.Theme::dark()`.
/// - `on_start?`: optional synchronous hook `(@async.TaskGroup) -> Unit` called
///   once on the main thread inside the task-group body before the coroutine
///   starts waiting for the window to close. Use `group.spawn(...)` or
///   `group.spawn_bg(...)` here to start network/file/worker coroutines
///   (`spawn`/`spawn_bg` themselves are synchronous functions that register
///   coroutines and return immediately).
/// - `on_close?`: optional synchronous hook `() -> Unit` called on the main
///   thread inside the task group right after the window is observed closed
///   (its close listener fired, or `!host.is_open()`), **before** remaining
///   child coroutines are cancelled or joined. Use it to signal your engine to
///   stop/cancel tasks and flush lightweight state; do not block in it.
/// - `on_mounted?`: optional synchronous hook `(@ui.WindowHost) -> Unit` called
///   **at most once**, only after `app.mount_window(...)` succeeds, immediately
///   after `extloop.attach_host(host)` and **before** `@async.with_task_group`
///   starts (so on the main thread, before `on_start(group)` and before any
///   coroutine suspension in `run_window`). Any borrowed `Session` or state
///   stored by `on_mounted` is therefore immediately visible to `on_start` and
///   the coroutines it spawns. Never called when `mount_window` returns `None`.
///
///   **Ownership and lifetime inside `on_mounted` (strict)**:
///   - The `host` argument is **borrowed**: ownership stays with `run_window`'s
///     internal `WindowEventLoop` adapter. You **must not** call `host.free()`
///     (window and host release belong to `run_window` via
///     `ExternalEventLoop::terminate` at external-loop exit; freeing manually
///     breaks loop cleanup and tears down state the loop still references), and
///     you **must not** call `session.free()` on `host.session()` (`Session` is
///     likewise borrowed and owned by `host`).
///   - Allowed operations: `host.session()` (borrow the `Session` for later
///     imperative focus/scroll calls; it becomes invalid once the host is freed
///     after loop exit — never use it afterwards), `host.request_focus()`,
///     `host.request_repaint()`, `host.post_cmd(...)` and `host.close()`.
///   - Calling `host.close()` closes the native window so `host.is_open()` is
///     `false`. The close listener installed by `run_window` fires immediately
///     (`closed` is set before the wait loop is entered), so the wait is skipped
///     entirely; `run_window` then runs `on_close` as usual, tears down the
///     task group and returns cleanly. This supports secondary instances of a
///     single-instance app closing themselves right after mount, or an
///     external mounting party requesting close.
///
/// Calling convention (`pub async fn` without `await`):
/// In MoonBit's `core/async` model `async fn` calls are ordinary call
/// expressions without an `await` keyword. Inside `async fn main` (or another
/// `async` function) call `run_window(...)` as a plain statement/expression.
/// It returns `Unit` after the window closes and its task group finishes. It
/// does **not** block coroutine scheduling while the window is open: the body
/// parks on an `@async.Cond` signaled by the close listener installed through
/// `WindowHost::set_close_listener` (no periodic sleep or polling), while
/// `WindowEventLoop::poll` pumps native window messages on the main thread.
///
/// CRITICAL - call before any `async` suspension, at most once per process:
/// - `run_window` installs the external event loop via
///   `@async.set_external_event_loop`. `core/async` runs `async fn main`
///   synchronously up to its first suspension before marking the loop started
///   and choosing between the default loop and an external loop. Therefore
///   `run_window` must run **before any `async` suspension in the process**:
///   either the first statement of `async fn main`, or immediately after
///   purely synchronous CLI branches (argument parsing, synchronous setup,
///   `--screenshot`/`App::run_cli` or self-test branches) that `return` without
///   ever running async code. Once any async work suspends on the default loop,
///   `set_external_event_loop` aborts with "`set_external_event_loop` called
///   after event loop already started".
/// - Never call `run_window` (or `set_external_event_loop`) a second time in
///   the same process: it aborts with "An external event loop is already set"
///   (before loop start) or "called after event loop already started" (after
///   loop start). Also never combine `run_window` with manual
///   `@async.set_external_event_loop` calls.
/// - Building `App` values and parsing CLI arguments before `run_window` is
///   purely synchronous and safe: `elmish`'s `mount` thunk (which creates state
///   cells and loads subscriptions) only runs later inside `mount_window`,
///   after the external loop is installed.
///
/// Lifecycle and ordering guarantees:
/// 1. Synchronously (before any coroutine suspension in `run_window`): creates
///    a `WindowEventLoop`, calls `@async.set_external_event_loop(extloop)`,
///    `@kit.external_loop_wake_init()` (initializes the process-wide external
///    loop wake object - a Win32 auto-reset event on Windows, a non-blocking
///    self-pipe on POSIX - signaled by the C IO-waiter thread without touching
///    MoonBit heap/refcounts) and `@kit.wake_init(None)` (keeps bui's own
///    `@kit.wake()` image/message wake mechanism alive),
///    then calls `app.mount_window(...)`. `mount_window` drains initial
///    commands, paints the first frame, creates and shows the native window,
///    and arms its timer from `wake_delay()`.
/// 2. If `mount_window` returns `None` (native window creation failed):
///    `run_window` returns immediately (`return`). `mount_window` already freed
///    its partial context/frame/session; the adapter's host is still `None`
///    (never attached), so a later `terminate` is a no-op and nothing is freed
///    twice. None of `on_mounted`, `on_start` or `on_close` runs on this path.
///    The external loop remains installed for the remainder of the process.
/// 3. Otherwise `extloop.attach_host(host)` attaches the host, a close listener
///    is installed with `host.set_close_listener(...)` (it sets a `closed` flag
///    and signals an `@async.Cond` whenever the window closes), optional
///    `on_mounted(host)` runs synchronously on the main thread (still before
///    any coroutine suspension), and then `@async.with_task_group` starts its
///    body coroutine on the main thread. Inside that body: `on_start(group)`
///    runs, then `while !closed && host.is_open() { closed_cond.wait() }` parks
///    the coroutine until the user or code closes the window - there is no
///    periodic sleep or polling. If `on_mounted` already called `host.close()`,
///    the close listener already set `closed` (and `host.is_open()` is `false`),
///    so the wait loop runs zero times. Native window messages run via
///    `WindowEventLoop::poll` on the main thread between coroutine steps; a
///    user close request delivered during `pump()` invokes `WindowHost`'s
///    native `on_close` callback, which fires the listener and wakes the parked
///    coroutine. Window timers advance the virtual clock from monotonic elapsed
///    time (capped at 1000 ms per wake).
/// 4. When `closed` is set (or `host.is_open()` is already `false`): a `defer`
///    clears the close listener with `host.set_close_listener(None)` when the
///    group finishes, and `on_close()` runs synchronously inside the group while
///    child coroutines are still alive. Then the group body returns and
///    `with_task_group` tears down the group (see task rules below), running
///    group `add_defer` hooks before returning.
/// 5. After `with_task_group` completes, `run_window` returns. Optional
///    synchronous cleanup statements placed after `run_window(...)` in
///    `async fn main` run on the main thread. Later, when `async fn main` and
///    all other remaining coroutines on the external loop finish, `core/async`
///    calls `terminate` on the external loop (`defer` in `with_event_loop`),
///    which calls `WindowEventLoop::terminate` -> `host.free()`.
///    `WindowHost::free` is idempotent and releases window, context, session,
///    subscriptions and font threads.
///
/// Task-group cancellation and error rules (important for clean shutdown):
/// `with_task_group` tracks `waiting`, the count of children spawned with
/// `no_wait=false` (default), plus its own body coroutine. When `waiting`
/// reaches 0 while the group is still `Running`, the group marks itself `Done`
/// and cancels all remaining child coroutines (including `no_wait=true` ones),
/// then `with_task_group` waits for every child to terminate and run `defer`
/// cleanup (and `protect_from_cancel` blocks) before returning.
///
/// Consequences:
/// - For long-lived workers tied to window lifetime, pass `no_wait=true` so
///   they do not hold `waiting` above 0 when the body loop exits. For example
///   `group.spawn_bg(work, no_wait=true, allow_failure=true)` (or `group.spawn`
///   with the same flags, as used by `download_tool`).
/// - With the default `no_wait=false`, a worker that is still running when the
///   window closes and does not stop in response to `on_close` will keep
///   `waiting > 0`, preventing normal group completion so `run_window` stays
///   suspended waiting for it.
/// - `allow_failure` defaults to `false`: an uncaught non-cancellation error in
///   any spawned child cancels the whole group (including the body coroutine
///   waiting for window close) and re-raises out of `with_task_group` (after
///   child cleanup).
///   Pass `allow_failure=true` or catch errors inside the worker if a failed
///   download/request must not tear down the window. Group cancellation itself
///   is not treated as failure. `Task` handles from `group.spawn` also allow
///   `.cancel()` and `.wait()`.
///
/// Interaction with `@cmd` blocking bridges:
/// - Never call `@cmd.run_async`, or run `@cmd.effect` / `@cmd.perform` /
///   `@cmd.attempt` commands, from inside coroutines of this external loop,
///   `on_start`/`on_close`, or `WindowHost` event callbacks running on it. Those
///   bridges call `run_async_main`, which aborts when an event loop is already
///   active (`with_event_loop` guard) or consumes the loop.
/// - For TEA `update` functions to kick off coroutine work on a `run_window`
///   app, dispatch through `@cmd.custom_cmd` (synchronous main-thread callback)
///   that calls a synchronous engine method which spawns into the captured
///   `TaskGroup` (or communicates via engine-owned state/refs), and drive UI
///   updates via subscriptions/timers reading that state. All coroutines run
///   on the main thread: never call OS `Sleep` or blocking file/socket calls
///   directly in coroutines; use `core/async` non-blocking IO and `@async.sleep`.
///
/// Example (full window app with synchronous CLI early-return branch):
/// ```mbt nocheck
/// async fn doc_run_window_app() -> Unit {
///   // Purely synchronous branch: returns before any async work can start.
///   if @ui.arg("--self-test") is Some(_) {
///     return
///   }
///   let app = @ui.elmish(
///     model=0,
///     view=fn(_n : Int, _emit) {
///       @ui.canvas("main-surface", fn(_raster, _w, _h, _x, _y) { () })
///     },
///     update=fn(n : Int, delta : Int, _emit) {
///       (n + delta, @ui.none)
///     },
///   )
///   run_window(
///     app,
///     title="My Downloader",
///     width=1040,
///     height=780,
///     theme=@style.Theme::dark(),
///     on_start=fn(group) {
///       group.spawn_bg(
///         async fn() {
///           while true {
///             @async.sleep(250)
///           }
///         },
///         no_wait=true,
///         allow_failure=true,
///       )
///     },
///     on_close=fn() {
///       ()
///     },
///     on_mounted=fn(host : @ui.WindowHost) -> Unit {
///       // Borrowed host: never call host.free() or host.session().free() here.
///       // Store host.session() in a global Ref for later imperative calls, or
///       // call host.close() immediately to self-close a secondary instance.
///       host.request_focus()
///     },
///   )
/// }
/// ```
///
/// Example (minimal `run_window` call with default options):
/// ```mbt nocheck
/// async fn doc_run_window_minimal() -> Unit {
///   let app = @ui.App::new(fn() {
///     @ui.Val::constant(@ui.canvas("root-canvas", fn(_r, _w, _h, _x, _y) { () }))
///   })
///   run_window(app)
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
  on_mounted? : (@ui.WindowHost) -> Unit,
) -> Unit {
  let extloop = WindowEventLoop::new()
  @async.set_external_event_loop(extloop)
  let _ = @kit.external_loop_wake_init()
  let _ = @kit.wake_init(None)
  match app.mount_window(title?=title, width?=width, height?=height, theme?=theme) {
    None => return
    Some(host) => {
      extloop.attach_host(host)
      let closed = Ref(false)
      let closed_cond = @async.Cond::Cond()
      // Installed before `on_mounted` so a self-closing `host.close()` there is
      // observed: the listener sets `closed` (and signals, harmless with no
      // waiter yet), and the wait loop below sees it and skips waiting.
      host.set_close_listener(
        Some(fn() {
          if !closed.val {
            closed.val = true
            closed_cond.signal()
          }
        }),
      )
      defer host.set_close_listener(None)
      match on_mounted {
        Some(f) => f(host)
        None => ()
      }
      @async.with_task_group(async fn(group : @async.TaskGroup) -> Unit {
        match on_start {
          Some(f) => f(group)
          None => ()
        }
        while !closed.val && host.is_open() {
          closed_cond.wait()
        }
        match on_close {
          Some(f) => f()
          None => ()
        }
      })
    }
  }
}
