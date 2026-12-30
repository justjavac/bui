# TEA state, `Cmd`/`Sub` lifecycles and non-blocking hosts

Deep reference for `bui-app`. Canonical signatures are in `rabbita/src/pkg.generated.mbti`, `rabbita/src/cmd/pkg.generated.mbti`, `rabbita/src/sub/pkg.generated.mbti` and `rabbita/src/README.mbt.md`.

## Two ways to structure state

### 1. Elmish tuple loop (`@ui.elmish`)

Signature (`model~` is labeled and must be `Eq`):

```text
@ui.elmish(
  model~ : Model, // Model : Eq is required
  view~ : (Model, @cmd.Emit[Msg]) -> @html.Html,
  update~ : (Model, Msg, @cmd.Emit[Msg]) -> (Model, @cmd.Cmd),
  subscriptions? : (Model, @cmd.Emit[Msg]) -> @sub.Sub,
) -> @ui.App
```

`@ui` compares model values with `Eq` (`==`) to cut off redundant recomputation, so structs and enums holding your state should derive or implement `Eq` (`#derive(Eq)` on a `priv struct Model { ... }` — verified in `dev/src/demos/tasks/model.mbt`). Avoid putting non-`Eq` C handles or closures into `Model`; keep handles in host code or opaque wrapper types outside the model.

### 2. Reactive `Val` cells (`App::new` / `@ui.new` / `create_state`)

`App::new(view : () -> Val[Html])` wraps a thunk returning a reactive `Val` tree. `create_pure_state(initial, update=...)` (pure reducer without `Cmd`) or `create_state(initial, update=..., subscriptions?=...)` return `(Val[Model], Emit[Msg])`:

```mbt
enum Msg {
  Inc
  Dec
}

fn counter() -> @ui.Val[@html.Html] {
  let (count, emit) = @ui.create_pure_state(0, update=fn(count, msg) {
    match msg {
      Inc => count + 1
      Dec => count - 1
    }
  })
  count.view(fn(n) { @html.div([@html.span(n.to_string()), @html.button(on_click=emit(Inc), "+")]) })
}
```

Key `Val` methods (`rabbita/src/val.mbt`, generated `val_gen.mbt` — all are `Val` methods, called on a receiver `v`):

- `v.map(f)` (`A : Eq`) — map a value; `v.view(f)` (`A : Eq`) — build a `Val[Html]` view from a value (re-evaluated when `v` changes).
- `a.map2(b, f)` … `a.map9(...)`, `a.view2(b, f)` … `a.view9(...)` — combine multiple `Val` sources (2 to 9 receivers) into one `Val` or `Val[Html]`.
- `v.switch(f)` (`E : @common.Enumerate + Eq`) — switch on an enum branch and evaluate `f(branch)` (`(E) -> Val[C]`); `v.switch_by(f, by~)` also works with plain `Eq` values. Implement `Enumerate::tag` on your route enum for reconciliation keys (`rabbita/src/common/README.mbt.md`).
- `items.assoc(f)` (`items : Val[@vector.Vector[(K, V)]]`, `K : Hash + Eq, V : Eq`) — `f : (K, Val[V]) -> Val[C]` is called once per key and its child `Val` stays alive while the key exists (ideal for keyed lists so each row's state is not rebuilt every frame). Returns `Val[@vector.Vector[C]]` ordered like the source vector.
- `Val` is pull-based with `Eq` memoization (Rabbita 0.18 is push-based; observable results match, but do not assume side effects inside `map`/`view` run once per update — keep view functions pure).

## `Cmd` (`justjavac/bui-rabbita/cmd`, `@cmd`)

| Constructor | Behavior | Timing in headless `Session` |
|---|---|---|
| `@cmd.none`, `@cmd.batch([...])` | No effect / run several commands (`batch([])` is `none`). | Executed as drained by runtime. |
| `@cmd.delay(cmd, ms)` | Enqueue `cmd` after `ms` milliseconds (`ms <= 0` enqueues as a job). | Driven by **virtual clock** `session.tick(ms)`. |
| `@cmd.custom_cmd(callback, kind?=immediately)` | `callback(sched : &Scheduler)` runs synchronously or `after_render`; call `sched.add(cmd)` to enqueue follow-ups. | Runs during `tick`/drain. |
| `@cmd.effect(f)` | Run `async fn() -> Unit noraise`. | Via `run_async` bridge (see below). |
| `@cmd.perform(msg, f)` | Run `async fn() -> A noraise` and enqueue `msg(result)` (first arg is tagger function `fn(A) -> @cmd.Cmd`, e.g. `fn(r) { emit(Got(r)) }`). | Blocks calling thread via `run_async_main` on default synchronous hosts. |
| `@cmd.attempt(msg, f)` | Run `async fn() -> A raise E` and enqueue `msg(Ok(v))` or `msg(Err(e))` (`msg : (Result[A, E]) -> @cmd.Cmd`). | Same bridge; prefer over `perform`/`effect` for fallible I/O. |

`emit` (`@cmd.Emit[Msg]`) is both a function-like tagger and a helper object:

- `emit(Msg::Tick)` produces a `@cmd.Cmd` (handy for `on_click=emit(Inc)`).
- `emit.run(msg)` produces a `Cmd` explicitly.
- `emit.map(f)` adapts `Emit[Msg]` into an emitter for a child message type (useful when composing sub-component `Msg` enums).

### Blocking bridge vs coroutine concurrency (important for download/network apps)

Under default `App::run` and headless `mount_headless`, `effect`/`perform`/`attempt` run `f` through `run_async` → `moonbitlang/core/async` `run_async_main`, **blocking the calling thread until `f` completes**. A slow download written as one long `perform` callback blocks window repaints.

For concurrent network I/O without blocking the UI thread (the pattern proven in `dev/src/examples/download_tool`), use the **`justjavac/bui-rabbita/async_window`** subpackage (`@async_window`). It bundles `WindowEventLoop` (an official `moonbitlang/core/async` `ExternalEventLoop` implementation over `WindowHost`), `@kit.wake_init`, `@async.set_external_event_loop` and the window-close `TaskGroup` lifecycle into one call — no per-app `MsgWaitForMultipleObjectsEx` or `ExternalEventLoop` boilerplate.

Full `run_window` signature (all options keyword-optional, `on_mounted?` appended last for positional backward compatibility):
`run_window(app, title?=..., width?=..., height?=..., theme?=..., on_start?=..., on_close?=..., on_mounted?=...)`.

`WindowEventLoop`'s `ExternalEventLoop` implementation is public (`pub impl`), so custom loop drivers can also construct `@async_window.WindowEventLoop::new()` and pass it directly to `@async.set_external_event_loop(extloop)` (then `@kit.wake_init(None)`, `attach_host(host)`, and pump via `extloop.poll(...)` / let `core/async` drive `poll`). Prefer `run_window` for normal apps; never mix manual `set_external_event_loop` with `run_window` in the same process (`set_external_event_loop` aborts on duplicate registration or after the default loop has started).

In `moon.pkg` import `"justjavac/bui-rabbita" @ui`, `"justjavac/bui-rabbita/html" @html`, `"justjavac/bui-rabbita/cmd" @cmd`, `"justjavac/bui-rabbita/async_window" @async_window` and `"moonbitlang/core/async" @async` (keep `cc-link-flags` from `gen_link_config.py --print-flags`). Self-contained example (compiles as a native executable):

```mbt
enum Msg {
  Tick
}

fn async_counter_app(emit_ref : Ref[@cmd.Emit[Msg]?]) -> @ui.App {
  @ui.elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[Msg]) {
      emit_ref.val = Some(emit)
      @html.div([@html.span("count: " + n.to_string())])
    },
    update=fn(n : Int, msg : Msg, _emit : @cmd.Emit[Msg]) {
      match msg {
        Tick => (n + 1, @cmd.none)
      }
    },
  )
}

async fn main {
  let host_ref : Ref[@ui.WindowHost?] = Ref(None)
  let emit_ref : Ref[@cmd.Emit[Msg]?] = Ref(None)
  // Synchronous before any async suspension: installs the external event loop
  // on the main thread, then hosts the window until closed.
  @async_window.run_window(
    async_counter_app(emit_ref),
    title="Async Counter",
    width=400,
    height=240,
    on_start=fn(group) {
      // Runs synchronously on the main thread inside a TaskGroup. Spawn HTTP,
      // socket or file coroutines here (`group.spawn_bg` / `group.spawn`).
      group.spawn_bg(async fn() -> Unit {
        @async.sleep(1000)
        // Coroutines run on the main thread: post `emit(Msg)` via `host.post_cmd`.
        match (host_ref.val, emit_ref.val) {
          (Some(host), Some(emit)) => host.post_cmd(emit(Tick))
          _ => ()
        }
      })
    },
    on_close=fn() {
      // Runs on window close before group cancellation joins child tasks.
      println("window closed")
    },
    on_mounted=fn(host : @ui.WindowHost) -> Unit {
      // Runs synchronously before on_start, at most once on mount success.
      // `host` and `host.session()` are borrowed: never free() either of them.
      let session : @ui.Session = host.session()
      ignore(session)
      host_ref.val = Some(host)
      host.request_focus()
      // Secondary instance of a single-instance app: call host.close() here to
      // self-close immediately (on_close still runs normally).
    },
  )
}
```

- `run_window` keeps **all MoonBit coroutines and UI callbacks on the main thread**; `core/async` only uses C threads to wait for IO and wakes the main thread through the external loop's wake primitive (`@kit.external_loop_wake_signal()`: Win32 auto-reset event / POSIX self-pipe); `@kit.wake()` remains BUI's own image/message wake. Never call blocking OS `Sleep` in coroutines — use `@async.sleep`.
- `on_mounted(host)` runs once right after `attach_host(host)` and before `with_task_group` / `on_start`, so a `host.session()` reference saved there is visible to `on_start` and its coroutines. `host` and `host.session()` are **borrowed** (never call `host.free()` or `session.free()`). Allowed calls include `host.session()`, `host.request_focus()`, `host.request_repaint()`, `host.post_cmd(...)` and `host.close()` — `host.close()` makes `host.is_open()` `false` immediately and fires the close listener, so `run_window` skips the wait loop and still runs `on_close` cleanly (ideal for single-instance secondary processes self-closing).
- Closing the window ends `run_window` after `on_close` and cancellation/join of remaining `group` tasks; `host.free()` runs later in `ExternalEventLoop::terminate` after `async fn main` returns (do not call `host.free()` manually).
- `emit(msg)` is **lazy**: it only constructs a `Cmd` and does not enqueue `update` until that `Cmd` runs through `@ui`'s command runtime. To deliver a result from a `group.spawn_bg` coroutine, save the borrowed `host` in `on_mounted` and call `host.post_cmd(emit(Msg...))` on the main thread (or `@sub.every(ms, emit(Tick))` when pure Model-driven polling is intended). Never push to a global array and expect a conditional `@sub.every` timer to notice it later — pushing to an array does not change `Model` or re-diff subscriptions, so a timer whose condition turned false can stay cancelled forever. Never call `drain()` manually from coroutines and never let raw OS threads touch MoonBit refs.
- Lower-level `app.mount_window(...)` (`WindowHost`) is still available when you drive your own external event loop (`rabbita/src/window_host.mbt`), or you can pair `WindowEventLoop::new()` with `@async.set_external_event_loop` (see above); in those custom cases follow `ExternalEventLoop` rules in `AGENTS.md` §7 and never combine them with `run_window`.

`WindowHost` lifecycle methods (`rabbita/src/window_host.mbt`):

- `host.pump() -> Unit` — process pending window events and repaint.
- `host.is_open() -> Bool` — `false` once the user closes the window, `close()` is called, or `free()` runs.
- `host.wake_delay() -> Int32?` — milliseconds until the next timer/animation wakeup (`None` when idle).
- `host.frames() -> Int32` — number of frames presented to the window so far; idle pumps and unchanged no-op moves do not advance it.
- `host.session() -> Session` — borrowed session owned by `host` (never call `session.free()`; invalid after `host.free()`), useful for imperative `focus_id`/`blur`/`scroll_to` calls.
- `host.request_focus() -> Unit` — restores minimized/hidden (`state` `1`/`2`, leaves maximized `3` alone) and requests OS foreground focus; call on the main thread. Safe no-op after `close()`/`free()`; OS foreground lock (Windows) and WM policy (X11 `XSetInputFocus` does not itself raise or send `_NET_ACTIVE_WINDOW`) can limit foreground stealing. Also available on `@kit.Window`.
- `host.post_cmd(cmd : @cmd.Cmd) -> Unit` — execute a non-blocking `Cmd` (typically `emit(Msg...)`) from external main-thread code such as a `group.spawn_bg` coroutine, drain resulting jobs/after-render effects, queue tight scene-diff damage, re-arm native timers and `@kit.wake()`. Call on the main thread outside `draw` and active event dispatch; safe no-op after `free()`. Do not pass `effect`/`perform`/`attempt` commands under `run_window`.
- `host.set_close_listener(listener? : (() -> Unit)?) -> Unit` — install (`Some`) or clear (`None`) a main-thread-only close listener fired once per open-to-closed transition (user close via `pump()` or `close()`, never from `free()`, which clears it). Use it to make a custom external loop close-event-driven instead of polling `is_open()`; `run_window` does this internally with an `@async.Cond`.
- `host.request_repaint() -> Unit`, `host.close() -> Unit`, `host.free() -> Unit` — call `free()` once at shutdown (never inside `run_window`'s `on_mounted`).

## `Sub` (`justjavac/bui-rabbita/sub`, `@sub`)

Subscriptions are returned from `elmish(subscriptions=...)` or `create_state` as a function `(Model, Emit[Msg]) -> Sub` and diffed after initialization and after **every** model update:

| Constructor | Payload | Notes |
|---|---|---|
| `@sub.none`, `@sub.batch([...])` | — | Combine or disable groups of subscriptions. |
| `@sub.every(ms, cmd)` | `cmd : @cmd.Cmd` (pass `emit(Tick)`) | Keyed by `"every(<ms>)"`: changing `cmd` updates in place; changing `ms` unloads and restarts the timer. `ms <= 0` clamps to 1. |
| `@sub.on_animation_frame(emit)` | `Emit[Double]` (virtual timestamp ms) | Drives 60 Hz-style view updates; only active while mounted. |
| `@sub.on_key_down` / `@sub.on_key_up` | `Emit[@common.Keyboard]` | Wrap with `@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })`. `k.key()`, `k.ctrl_key()`, `k.shift_key()`, `k.alt_key()` available. `Session::key` delivers each key to BOTH DOM `on_keydown` bubbling and `on_key_down` subscriptions — bind a hotkey in one place only. |
| `@sub.on_mouse_move` | `Emit[@common.Mouse]` | Pointer payload `m.client_pos()` (`Pos` with `x`, `y` `Double`). |
| `@sub.on_resize` | `Emit[@common.Viewport]` | `Viewport` has public `width` and `height`. |
| `@sub.on_scroll` | `Emit[@common.Scroll]` | `s.offset_pos()` (`Pos`). |
| `@sub.on_visibility_change` | `@cmd.Emit[Bool]` | Payload is `Bool` where **`true` means hidden** (Rabbita convention). |

Example (self-contained `subscriptions` callback — wrap payloads with typed `Emit`; rename `SubMsg` to your model's message enum to combine with the earlier `elmish` `Msg`):

```mbt
enum SubMsg {
  Tick
  Key(String)
}

fn subscriptions(running : Bool, emit : @cmd.Emit[SubMsg]) -> @sub.Sub {
  if running {
    @sub.batch([
      @sub.every(1000, emit(Tick)),
      @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })),
    ])
  } else {
    @sub.none
  }
}
```

`@sub.on_key_down` takes an `Emit` directly; do not pass a plain closure to it without wrapping in `@cmd.Emit(...)`. Conversely, `Attrs` methods such as `.on_mouseenter(fn(_ev) { ... })` take a closure returning `Cmd`, so `fn(_ev) { emit(Hover) }` is right there — keep the two callback styles distinct.
