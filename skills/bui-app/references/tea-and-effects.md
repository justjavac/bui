# TEA state, `Cmd`/`Sub` lifecycles and non-blocking hosts

Deep reference for `bui-app`. Canonical signatures are in `src/ui/pkg.generated.mbti`, `src/ui/cmd/pkg.generated.mbti`, `src/ui/sub/pkg.generated.mbti` and `src/ui/README.mbt.md`.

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

`@ui` compares model values with `Eq` (`==`) to cut off redundant recomputation, so structs and enums holding your state should derive or implement `Eq` (`#derive(Eq)` on a `priv struct Model { ... }` — verified in `src/demos/tasks/model.mbt`). Avoid putting non-`Eq` C handles or closures into `Model`; keep handles in host code or opaque wrapper types outside the model.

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

Key `Val` methods (`src/ui/val.mbt`, generated `val_gen.mbt` — all are `Val` methods, called on a receiver `v`):

- `v.map(f)` (`A : Eq`) — map a value; `v.view(f)` (`A : Eq`) — build a `Val[Html]` view from a value (re-evaluated when `v` changes).
- `a.map2(b, f)` … `a.map9(...)`, `a.view2(b, f)` … `a.view9(...)` — combine multiple `Val` sources (2 to 9 receivers) into one `Val` or `Val[Html]`.
- `v.switch(f)` (`E : @common.Enumerate + Eq`) — switch on an enum branch and evaluate `f(branch)` (`(E) -> Val[C]`); `v.switch_by(f, by~)` also works with plain `Eq` values. Implement `Enumerate::tag` on your route enum for reconciliation keys (`src/ui/common/README.mbt.md`).
- `items.assoc(f)` (`items : Val[@vector.Vector[(K, V)]]`, `K : Hash + Eq, V : Eq`) — `f : (K, Val[V]) -> Val[C]` is called once per key and its child `Val` stays alive while the key exists (ideal for keyed lists so each row's state is not rebuilt every frame). Returns `Val[@vector.Vector[C]]` ordered like the source vector.
- `Val` is pull-based with `Eq` memoization (Rabbita 0.18 is push-based; observable results match, but do not assume side effects inside `map`/`view` run once per update — keep view functions pure).

## `Cmd` (`justjavac/bui/ui/cmd`, `@cmd`)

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

For concurrent network I/O without blocking the UI thread (the pattern proven in `src/examples/download_tool`):

- Pair `app.mount_window(title=..., width=..., height=..., theme?=...)` (`WindowHost`) with a main-thread `moonbitlang/core/async` event loop / `TaskGroup` (external event loop integration; see `src/ui/window_host.mbt` and `docs/rabbita-parity.md` row `Command runtime`).
- Spawn coroutines for HTTP streams in the `TaskGroup` and emit messages into the loop (or poll progress from a `@sub.every(ms, emit(Tick))` subscription), so window frames pump via `host.pump()` while downloads make progress.

`WindowHost` lifecycle methods (`src/ui/window_host.mbt`):

- `host.pump() -> Unit` — process pending window events and repaint.
- `host.is_open() -> Bool` — `false` once the user closes the window.
- `host.wake_delay() -> Int32?` — milliseconds until the next timer/animation wakeup (`None` when idle).
- `host.request_repaint() -> Unit`, `host.close() -> Unit`, `host.free() -> Unit` — call `free()` once at shutdown.

## `Sub` (`justjavac/bui/ui/sub`, `@sub`)

Subscriptions are returned from `elmish(subscriptions=...)` or `create_state` as a function `(Model, Emit[Msg]) -> Sub` and diffed after initialization and after **every** model update:

| Constructor | Payload | Notes |
|---|---|---|
| `@sub.none`, `@sub.batch([...])` | — | Combine or disable groups of subscriptions. |
| `@sub.every(ms, cmd)` | `cmd : @cmd.Cmd` (pass `emit(Tick)`) | Keyed by `"every(<ms>)"`: changing `cmd` updates in place; changing `ms` unloads and restarts the timer. `ms <= 0` clamps to 1. |
| `@sub.on_animation_frame(emit)` | `Emit[Double]` (virtual timestamp ms) | Drives 60 Hz-style view updates; only active while mounted. |
| `@sub.on_key_down` / `@sub.on_key_up` | `Emit[@common.Keyboard]` | Wrap with `@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })`. `k.key()`, `k.ctrl_key()`, `k.shift_key()`, `k.alt_key()` available. |
| `@sub.on_mouse_move` | `Emit[@common.Mouse]` | Pointer payload `m.client_pos()` (`Pos` with `x`, `y` `Double`). |
| `@sub.on_resize` | `Emit[@common.Viewport]` | `Viewport` has public `width` and `height`. |
| `@sub.on_scroll` | `Emit[@common.Scroll]` | `s.offset_pos()` (`Pos`). |
| `@sub.on_visibility_change` | `@cmd.Emit[Bool]` | Payload is `Bool` where **`true` means hidden** (Rabbita convention). |

Example (`subscriptions` callback — wrap payloads with typed `Emit`):

```mbt
fn subscriptions(running : Bool, emit : @cmd.Emit[Msg]) -> @sub.Sub {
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
