# `@cmd` — commands and effects

`@cmd` (`justjavac/bui-rabbita/cmd`) describes one-shot side effects as a `Cmd` value returned from `update`. Keep `update` pure; the `@ui` runtime executes returned `Cmd`s.

Import `justjavac/bui-rabbita/cmd` (`@cmd`) in `moon.pkg`.

## Constructors

- **Basics**: `@cmd.none` does nothing; `@cmd.batch(cmds)` combines commands; `@cmd.delay(cmd, ms)` runs `cmd` after `ms` milliseconds on the virtual clock in headless `Session` (`Session::tick`).
- **Sync callbacks**: `@cmd.custom_cmd(callback, kind?=...)` passes `&Scheduler` to `callback` (`sched.add(cmd)` enqueues follow-ups); `kind` is `EffectKind::Immediately` (default) or `EffectKind::AfterRender`.
- **Async functions**: `@cmd.effect(f)` runs `async fn() -> Unit noraise`; `@cmd.perform(msg_of, f)` runs `async fn() -> A noraise` and enqueues `msg_of(result)` (first argument is `(A) -> @cmd.Cmd`); `@cmd.attempt(msg_of, f)` handles `async fn() -> A raise E` and delivers `Result[A, E]`.
- **Important runtime note**: `effect`/`perform`/`attempt` run through a **blocking** `run_async` bridge. Never call them inside an already-running `core/async` event loop (e.g. a `WindowHost` external loop or an `async test`). For `WindowHost` + coroutine apps, spawn work in the host's `TaskGroup` via `custom_cmd` or poll engine state in `subscriptions` (pattern: `dev/src/examples/download_tool`).

## `Emit[Msg]`

An `Emit[Msg]` turns messages into commands: call `emit(msg)` or `emit.run(msg)` for a `Cmd`. `emit.map(f)` converts `Emit[A]` into `Emit[B]` with `f : (B) -> A` (mapping incoming payload `B` into message `A`).

```mbt nocheck
enum Msg {
  Tick
  Got(Int)
}

async fn load_number() -> Int noraise {
  42
}

fn commands(emit : @cmd.Emit[Msg]) -> @cmd.Cmd {
  @cmd.batch([
    @cmd.effect(async fn() noraise { let _ = load_number() }),
    @cmd.perform(fn(n : Int) -> @cmd.Cmd { emit(Got(n)) }, load_number),
    @cmd.delay(emit(Tick), 1000),
  ])
}
```
