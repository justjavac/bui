# `@async_window` (`justjavac/bui/ui/async_window`)

Bridges `@ui.WindowHost` with `moonbitlang/core/async` coroutines so an app can run async HTTP/filesystem work alongside a native BUI window. Import `justjavac/bui/ui/async_window` as `@async_window` and call `@async_window.run_window` synchronously **before any `async` suspension** (the first line of `async fn main`, or right after synchronous CLI-only branches that `return`).

```mbt nocheck
async fn main {
  let app = @ui.elmish(model=init_model(), view~, update~, subscriptions~)
  @async_window.run_window(
    app,
    title="Aurora Flow",
    width=1040,
    height=780,
    theme=demo_theme(),
    on_start=fn(group) {
      // Runs synchronously on the main thread inside a TaskGroup.
      // Spawn download/IO coroutines here with `group.spawn` / `group.spawn_bg`.
      dl_attach_group(group)
    },
    on_close=fn() {
      // Runs on the main thread once the window closes, before group teardown.
      dl_shutdown()
    },
  )
  // Optional extra cleanup after the task group has joined all child tasks.
  dl_detach_group()
}
```

- **Window closing** ends the internal `is_open` loop, runs `on_close`, cancels and joins remaining child coroutines, then returns from `run_window`.
- **Resource cleanup** (`host.free()`) runs in `ExternalEventLoop::terminate` after `async fn main` returns, as required by `core/async`.
- **Coroutines still run on the main thread**: never call blocking OS `Sleep` in coroutines; use `@async.sleep` so window messages and IO progress together.
