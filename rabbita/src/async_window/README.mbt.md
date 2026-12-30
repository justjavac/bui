# `@async_window` (`justjavac/bui-rabbita/async_window`)

Bridges `@ui.WindowHost` with `moonbitlang/core/async` coroutines so an app can run async HTTP/filesystem work alongside a native BUI window. Import `justjavac/bui-rabbita/async_window` as `@async_window` and call `@async_window.run_window` synchronously **before any `async` suspension** (the first line of `async fn main`, or right after synchronous CLI-only branches that `return`).

- **Window closing** wakes the coroutine parked on an `@async.Cond` (signaled by `WindowHost`'s close listener on user close or `host.close()`), runs `on_close`, cancels and joins remaining child coroutines, then returns from `run_window`.
- **`on_mounted(host)`** (last optional parameter, after `on_close?`) runs at most once on mount success, synchronously after `attach_host` and **before** `on_start(group)`. `host` is **borrowed**: never call `host.free()` or `host.session().free()`. You may save `host.session()` (valid only while the host lives) and call `host.request_focus()`, `host.request_repaint()` or `host.close()`. `host.close()` fires the close listener immediately so the wait is skipped and `on_close` still runs normally (e.g. a secondary instance self-closing).
- **Resource cleanup** (`host.free()`) runs in `ExternalEventLoop::terminate` after `async fn main` returns, as required by `core/async`.
- **Custom loop drivers**: `WindowEventLoop`'s `ExternalEventLoop` impl is public, so you can pass `@async_window.WindowEventLoop::new()` directly to `@async.set_external_event_loop` and attach a host via `attach_host`. Never combine manual `set_external_event_loop` with `run_window` in one process — duplicate registration aborts.
- **Polling model**: `WindowEventLoop::poll` charges `host.pump()` time against the caller's `timeout` budget, bounds the wait by `host.wake_delay()`, and on POSIX caps each native wait at 16 ms (only the wake self-pipe is pollable there); Windows waits wake on window messages too. `Some(0)` never enters the native wait.
- **Delivering coroutine results to TEA**: `emit(msg)` only builds a lazy `Cmd`; it does not call `update` until executed. From a coroutine running on the window's `TaskGroup`, call `host.post_cmd(emit(Msg...))` on the main thread: it runs the command and drains jobs without nesting an async loop, queues tight scene-diff damage, re-arms native timers and calls `@kit.wake()`. Do not push to global arrays and rely on a conditional `@sub.every` timer noticing them later, and do not call `drain()` manually from coroutines. Pass non-blocking commands only (`emit`, `custom_cmd`, `batch`, `delay` — not `effect`/`perform`/`attempt`).
- **Coroutines still run on the main thread**: never call blocking OS `Sleep` in coroutines; use `@async.sleep` so window messages and IO progress together.

Example (import `justjavac/bui-rabbita` and `justjavac/bui-rabbita/async_window` in `moon.pkg`):

```mbt nocheck
async fn run_aurora_app() -> Unit {
  let app = @ui.App::new(fn() -> @ui.Val[@ui.Html] {
    @ui.Val::constant(@ui.canvas("root-canvas", fn(_r, _w, _h, _x, _y) { () }))
  })
  @async_window.run_window(
    app,
    title="Aurora Flow",
    width=1040,
    height=780,
    on_mounted=fn(host : @ui.WindowHost) -> Unit {
      // Borrowed host/session: never call host.free() or session.free() here.
      let session : @ui.Session = host.session()
      ignore(session)
      host.request_focus()
    },
    on_close=fn() -> Unit {
      println("window closed")
    },
  )
}
```

See [`pkg.generated.mbti`](pkg.generated.mbti) and [AGENTS.md §7](../../../AGENTS.md) for full contracts.
