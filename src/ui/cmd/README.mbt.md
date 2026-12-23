# `@cmd` — commands and effects

`@cmd` (`justjavac/bui/ui/cmd`) describes one-shot side effects as a `Cmd` tree (`Batch` of `Invoke(Op, Extension)` leaves). Returning `Cmd` values from `update` keeps state transitions pure; the `@ui` runtime flattens batches (`Cmd::flatten`) and executes them.

- **Basics:** `none` does nothing; `batch(cmds)` combines commands (`batch([])` is `none`). `delay(cmd, ms)` runs `cmd` after `ms` milliseconds on the virtual clock in headless sessions (`Session::tick`), or native timers in window mode (`ms <= 0` enqueues it as a job).
- **Callbacks and async effects:**
  - `custom_cmd(callback, kind?=immediately)` runs `callback(sched)` and receives a `&Scheduler`: call `sched.add(cmd)` to enqueue a follow-up command. `kind` (`EffectKind`: `immediately` or `after_render`, or `EffectKind::Immediately` / `AfterRender`) selects whether it runs immediately or after the next render.
  - `effect(f)` runs `f : async () -> Unit noraise`. `perform(msg, f)` runs `f : async () -> A noraise` and enqueues `msg(result)`. `attempt(msg, f)` runs `f : async () -> A raise E` and enqueues `msg(Ok(v))` or `msg(Err(e))`.
  - On the default synchronous hosts (headless `Session` and `App::run`), `effect`/`perform`/`attempt` run their async function through the blocking `run_async` bridge (`@core_async.run_async_main`), blocking the calling thread until `f` finishes. `run_async` itself aborts if `f` raises, so prefer `attempt` for fallible work.
- **Custom ops and emitters:** define an `Op` with `Op::Op()` and `on_invoke` / `on_debug` (chained, falling back on `Unhandled`) or `on_settle` / `on_resume` / `on_identify` (replaced). Create commands with `op.request(ext)` returning `OpCont` variants (`None`, `Ready`, `Async`, `AfterLayout`, `LegacyEffect`). `runner(op)` wraps an `Op` in a `Runner` for manual invocation. `Emit[Msg]` is a message tagger: `emit(msg)` or `emit.run(msg)` yields a `Cmd`, and `emit.map(f)` adapts it to another message type.

```mbt nocheck
pub suberror FetchError {
  Offline
}

enum Msg {
  Tick
  Got(Int)
  Fetched(Result[Int, FetchError])
}

async fn load_number() -> Int noraise {
  42
}

fn commands(emit : @cmd.Emit[Msg]) -> @cmd.Cmd {
  @cmd.batch([
    @cmd.effect(async fn() noraise { let _ = load_number() }),
    @cmd.perform(fn(n : Int) -> @cmd.Cmd { emit(Got(n)) }, load_number),
    @cmd.attempt(fn(r : Result[Int, FetchError]) -> @cmd.Cmd { emit(Fetched(r)) }, async fn() raise FetchError { 42 }),
    @cmd.delay(emit(Tick), 1000),
  ])
}
```
