// `@cmd`: commands (`Cmd`), effects and the extensible op/runner model.
//
// The shape mirrors `moonbit-community/rabbita/cmd` 0.18.0:
//   * `Cmd` is a batch tree of `Invoke(Op, Extension)` pairs;
//   * `Op` is a handler table (`invoke`/`settle`/`resume_`/`identify`/`debug`)
//     and `Extension` is an extensible enum carrying per-command payloads;
//   * `Runner` dispatches an op; the runtime supplies a `Context`/`Scheduler`
//     implementation to run effects and enqueue follow-up commands.
//
// Differences from rabbita: there is no SSR/hydration runtime, so `resume_`,
// `settle` and `identify` are provided for API parity and custom ops, but the
// desktop/headless runtime drives commands with `Runner::invoke` only.

///|
/// When a legacy effect callback runs relative to command draining and painting.
///
/// Used by `custom_cmd(callback, kind?)`, `Extension::LegacyEffect`, and
/// `OpCont::LegacyEffect`. Both variants run synchronously on the main thread
/// during `@ui`'s command drain - neither spawns a thread and neither runs
/// inside `update`.
///
/// Where they sit in `@ui`'s pipeline (see `state.mbt`): a state update runs
/// `update(model, msg, emit)` first, stores the new model and diffs
/// subscriptions, then calls `run_cmd(cmd)` and later `drain()`. In `@ui`
/// `drain()` runs queued jobs to empty, then runs the `after_render` queue to
/// empty, then drains jobs queued by after-render work, and only afterwards do
/// callers such as `Session::key`/`click`/`tick` call `Session::flush()` to
/// recompute layout and repaint.
pub(all) enum EffectKind {
  /// Run the effect inline immediately during command execution.
  ///
  /// `invoke_op` calls the callback right away with the runtime `&Scheduler`.
  /// By then the producing model update has already stored its new model and
  /// diffed subscriptions. Because `run_cmd` walks a batch's flattened leaves
  /// left-to-right and only enqueues `Ready` / `sched.add` / non-positive-delay
  /// follow-ups into the job queue, an `Immediately` callback also runs inline
  /// before queued jobs that earlier batch siblings placed on that job queue.
  Immediately
  /// Run the effect in the after-render phase of `drain()`, after immediate jobs.
  ///
  /// The callback is pushed onto the runtime `after_render` queue and invoked
  /// once `drain()`'s normal job queue is empty (still before jobs enqueued by
  /// after-render callbacks are drained). Note the naming caveat for bui: in
  /// `Session` event dispatch `drain()` runs before `Session::flush()` repaint,
  /// so `AfterRender` in `@ui` means "after immediate jobs settle, before the
  /// next layout/paint flush" rather than "after pixels have been drawn".
  AfterRender
}

///|
/// Shorthand `pub let` constant for `EffectKind::Immediately`.
///
/// Equivalent to `Immediately` / `EffectKind::Immediately`. This is also the
/// default timing of `custom_cmd` when its optional `kind` argument is omitted.
pub let immediately : EffectKind = Immediately

///|
/// Shorthand `pub let` constant for `EffectKind::AfterRender`.
///
/// Equivalent to `AfterRender` / `EffectKind::AfterRender`. Pass as
/// `custom_cmd(callback, kind=after_render)` to defer a callback until the
/// after-render pass of `drain()`.
pub let after_render : EffectKind = AfterRender

///|
/// Error raised by op handlers when an extension is not handled by that op.
///
/// Raised by `Op` handlers with `raise Unhandled` (signatures declare
/// `raise Unhandled`). Three mechanisms consume it:
///
/// 1. Stacked handlers: `Op::on_invoke` and `Op::on_debug` catch `Unhandled`
///    from the handler they install and fall back to the previously installed
///    handler, letting multiple modules handle disjoint `Extension` variants
///    on the same `Op` table. Other handler slots (`on_settle`, `on_identify`,
///    `on_resume`) replace rather than wrap previous handlers.
/// 2. `Cmd` debug rendering: `Cmd`'s `Debug` impl catches `Unhandled` from the
///    op's `debug` handler and substitutes `@debug.Repr::omitted()`.
/// 3. `@ui` command execution: `invoke_op` calls `Runner::invoke` and catches
///    `Unhandled`, silently treating an unhandled `(Op, Extension)` pair as a
///    no-op instead of crashing the app.
///
/// Distinct type from `HydrateExn::Unhandled`: `Unhandled` here is a standalone
/// `pub(all) suberror`, whereas `HydrateExn::Unhandled` is one variant of the
/// `HydrateExn` suberror raised by `resume_` handlers.
pub(all) suberror Unhandled

///|
/// Error raised by `Op` `resume_` handlers and `Runner::resume_` when resuming a
/// command from serialized transcript JSON fails.
///
/// Provided for Rabbita SSR/hydration API parity only. bui's desktop and
/// headless `@ui` runtime has no SSR or hydration and never calls `resume_` (it
/// drives commands exclusively through `Runner::invoke`). Custom `Op` tables
/// used with external transcript tooling may raise these variants from an
/// `on_resume` handler.
pub(all) suberror HydrateExn {
  /// No resume handler could handle the extension.
  ///
  /// This is the initial `resume_` handler behavior of `Op::Op()`. Inside a
  /// `resume_` handler returning `raise HydrateExn`, `raise Unhandled` resolves
  /// to this `HydrateExn::Unhandled` variant, not the standalone `suberror`.
  Unhandled
  /// Abort hydration for this subtree and fall back to fresh execution.
  ///
  /// Semantic contract for SSR/hydration hosts: discard partial transcript
  /// state below this point and run the command fresh. Never produced by the
  /// bui desktop runtime.
  Fallback
  /// Skip resuming this command.
  ///
  /// Semantic contract for SSR/hydration hosts: ignore this transcript entry
  /// without treating it as an error and without producing a command. Never
  /// produced by the bui desktop runtime.
  Skip
}

///|
/// Type alias for a transcript settle callback: `(@json.Json) -> Unit`.
///
/// A `Settle` function consumes a transcript JSON value (`@json.Json`) and
/// applies its settled result to host state, returning `Unit`. Provided for
/// Rabbita SSR/hydration transcript parity only: bui's desktop and headless
/// `@ui` runtime neither produces nor consumes hydration transcripts, and no
/// built-in `@cmd` executor calls `Settle` values. Custom transcript tooling
/// may use it as a named function type.
pub type Settle = (@json.Json) -> Unit

///|
/// A typed message/command builder wrapper for one external event source
/// (used by `Scheduler` URL-injector hooks).
///
/// `pub(all) struct Injector[Arg]` with one public positional function field
/// `0` of type `(Arg) -> Cmd`:
/// - Construct with `Injector(fn(arg : Arg) -> Cmd { ... })`.
/// - Produce a `Cmd` for `arg` by invoking the field as `(inj.0)(arg)` or via
///   function-call syntax `inj(arg)`. Unlike `Emit[Msg]`, `Injector` has no
///   `run` or `map` methods of its own.
///
/// The generic parameter `Arg` is the external event's argument type (for
/// `Scheduler` URL hooks `Arg` is `String`, a URL string). Producing a `Cmd` is
/// pure: building the command does not run it until the host executes the
/// returned `Cmd`.
///
/// Desktop `@ui` behavior: `set_url_changed_injector` and
/// `set_url_request_injector` on `@ui`'s scheduler are currently no-ops, and
/// `inject_url_changed` / `inject_url_request` return `none`. These APIs exist
/// for Rabbita routing parity and custom scheduler implementations.
pub(all) struct Injector[Arg]((Arg) -> Cmd)

///|
/// Runtime context services an `Op` handler may consult while executing, and
/// the supertrait of `Scheduler` (`Scheduler : Context`).
///
/// `Context` is a `pub(open)` trait with three required methods and no default
/// implementations, so custom hosts and tests can implement it on their own
/// context structs (`impl Context for MyCtx with ...`). Handlers receive it as
/// a borrowed trait-object reference `&Context`. In bui's `@ui` runtime the
/// value passed both as `&Context` to `Runner::invoke` and as `&Scheduler` to
/// legacy effects is the runtime's scheduler object, which implements both
/// `Context` and `Scheduler`.
pub(open) trait Context {
  /// Base URI string used to resolve relative URLs.
  ///
  /// In the desktop/headless `@ui` runtime this is always `""` (empty string).
  /// Custom routing hosts may return a non-empty base URL (such as
  /// `"https://example.com/app/"`) for handlers to resolve against.
  fn get_base_uri(Self) -> String
  /// Builds a `Cmd` that injects a URL-changed notification for `String` URL.
  ///
  /// Pure construction: returns a `Cmd` to be run by the command loop rather
  /// than notifying subscribers immediately. In the desktop `@ui` runtime
  /// this returns `none` (no URL routing runtime).
  fn inject_url_changed(Self, String) -> Cmd
  /// Builds a `Cmd` that injects a URL navigation request for `String` URL.
  ///
  /// Pure construction: returns a `Cmd` for the host scheduler to execute.
  /// In the desktop `@ui` runtime this returns `none` (no browser navigation).
  fn inject_url_request(Self, String) -> Cmd
}

///|
/// Command scheduler handed to effects and passed to `custom_cmd` callbacks
/// as `&Scheduler`. Extends `Context` (`pub(open) trait Scheduler : Context`).
///
/// `Scheduler` is open for external implementations and adds one required
/// queueing method (`queue_command`) plus two URL-injector setters and one
/// default method (`add`). In bui's `@ui` runtime the concrete scheduler is an
/// internal `RtScheduler` value: `queue_command` appends a job that runs
/// `run_cmd(cmd)` to the runtime's FIFO `jobs` queue, so queued commands run
/// during `drain()` (not inline at the call site of `sched.add`). Custom hosts
/// can implement `Scheduler` on their own scheduler struct to receive
/// follow-up `Cmd` values from `custom_cmd` and `perform`/`attempt`.
pub(open) trait Scheduler : Context {
  /// Enqueues a follow-up `Cmd`; default implementation calls `queue_command`.
  ///
  /// Provided with `= _` default (`fn add(self, cmd) { self.queue_command(cmd) }`)
  /// so implementors only need to implement `queue_command` unless they want
  /// custom `add` behavior. Both `sched.add(c)` and `Scheduler::add(sched, c)`
  /// work on `&Scheduler` values. In `@ui` the added command's `run_cmd` runs
  /// later in the FIFO job-drain loop of `drain()`, after jobs already queued.
  fn add(Self, Cmd) -> Unit = _
  /// Queues `cmd` to run in the host runtime's update/command loop.
  ///
  /// Required trait method. Semantics of ordering belong to the host; in `@ui`
  /// this enqueues `fn() { run_cmd(cmd) }` onto the FIFO `g_rt.jobs` array
  /// drained by `drain()` (bounded per `drain` by `max_steps = 10000` jobs
  /// across all drain phases). `queue_command` does not run `cmd` inline.
  fn queue_command(Self, Cmd) -> Unit
  /// Sets the `Injector` used to emit URL-changed events (routing parity).
  ///
  /// Stores an `Injector[String]` (`(String) -> Cmd` builder) for hosts with a
  /// router/URL bar. In desktop `@ui` this is a no-op (`()`). Implementors of
  /// custom `Scheduler` traits must provide a method body.
  fn set_url_changed_injector(Self, Injector[String]) -> Unit
  /// Sets the `Injector` used to emit URL navigation requests (routing parity).
  ///
  /// Stores an `Injector[String]` for router-driven navigation requests. In
  /// desktop `@ui` this is a no-op (`()`). Custom hosts may store and later
  /// invoke it with `(inj.0)(url)` or `inj(url)` to build navigation commands.
  fn set_url_request_injector(Self, Injector[String]) -> Unit
}

///|
impl Scheduler with fn add(self, cmd) {
  self.queue_command(cmd)
}

///|
/// Brings `Context` methods into scope for `&Scheduler` trait-object references
/// (`pub extend &Scheduler with Context`).
///
/// Exposes `get_base_uri`, `inject_url_changed` and `inject_url_request`
/// directly as methods on `&Scheduler` (supertrait forwarding), so inside a
/// `custom_cmd` callback `sched.get_base_uri()` works without explicitly
/// coercing `sched` to `&Context`. In desktop `@ui` `get_base_uri()` returns
/// `""` and the two `inject_*` methods return `none`.
pub extend &Scheduler with Context::{
  get_base_uri,
  inject_url_changed,
  inject_url_request,
}

///|
/// The result of invoking an `Op` handler: continuation work for the host to
/// schedule next. Generic parameter `T` is `Cmd` for `invoke` handlers
/// (`OpCont[Cmd]`) and `(@json.Json, Cmd)` for `settle` handlers.
///
/// `pub(all) enum OpCont[T]` has five variants (`None`, `Ready(T)`,
/// `Async(async () -> T)`, `AfterLayout(() -> T)`, `LegacyEffect(EffectKind,
/// (&Scheduler) -> Unit)`). Construct with type-qualified paths such as
/// `OpCont::None` or `OpCont::Ready(cmd)` (`OpCont::None` is recommended over
/// bare `None` so it never confuses readers with `Option`'s `None`).
///
/// Handlers only describe follow-up work by returning `OpCont`; the host
/// decides when to execute it. In bui's `@ui` runtime, `invoke_op`
/// (`state.mbt`) interprets `OpCont[Cmd]` returned by `Runner::invoke` as:
///
/// - `OpCont::None`: nothing scheduled.
/// - `OpCont::Ready(next)`: enqueue `run_cmd(next)` as a job on FIFO `jobs`.
/// - `OpCont::Async(f)`: enqueue a job that runs blocking `run_async` for `f`
///   and then calls `run_cmd` on its result.
/// - `OpCont::AfterLayout(f)`: push a job to `after_render` that evaluates
///   `f()` during the after-render pass and runs the result via `run_cmd`.
/// - `OpCont::LegacyEffect(kind, f)`: call `f(g_sched)` inline now when `kind`
///   is `Immediately`, else push `f(g_sched)` to `after_render`.
///
/// `@ui` only interprets `OpCont[Cmd]` from `Runner::invoke`; non-`Cmd` `T`
/// parameters (such as `settle`'s `(@json.Json, Cmd)`) are for custom callers
/// of `Runner::invoke` / `Runner::settle` that interpret `OpCont[T]` themselves.
pub(all) enum OpCont[T] {
  /// The op produced no follow-up work (`OpCont::None`).
  ///
  /// In `@ui` `invoke_op` matches this to `()` and schedules zero jobs,
  /// callbacks, or timers. Prefer `OpCont::None` over `OpCont::Ready(none)`:
  /// `Ready(none)` still appends a job closure to `g_rt.jobs` and consumes one
  /// of `drain()`'s bounded `max_steps` (`10000`) steps just to run
  /// `run_cmd(none)` (which flattens to zero leaves), whereas `OpCont::None`
  /// consumes nothing.
  None
  /// A ready follow-up value (for `Cmd`, a follow-up command) to run soon.
  ///
  /// Ordering detail in `@ui` (`T = Cmd`): `invoke_op` calls
  /// `enqueue_job(fn() { run_cmd(next) })`, appending `run_cmd(next)` to the
  /// **end** of the FIFO `g_rt.jobs` array. It is **not** executed inline right
  /// here: jobs already in `g_rt.jobs` (including message updates queued
  /// earlier) run before `next` when `drain()` processes the queue. This FIFO
  /// deferral avoids reentrant `update`/`run_cmd` recursion while preserving
  /// queue order with other `Ready` / `sched.add` jobs.
  Ready(T)
  /// An async continuation returning `T` (`async () -> T` value).
  ///
  /// In `@ui` (`T = Cmd`): `invoke_op` does not run `f` immediately; it enqueues
  /// a job on `g_rt.jobs` that, when executed during `drain()`, runs
  /// `let next = run_async(async fn() { f() })` and then calls `run_cmd(next)`
  /// synchronously inside that same job. Consequently:
  /// - The async continuation runs via **blocking** `run_async` on the main
  ///   thread during `drain()`, blocking the UI thread / subsequent `drain`
  ///   jobs until `f()` finishes.
  /// - The resulting follow-up `Cmd` (`next`) starts via `run_cmd(next)`
  ///   inline inside that job (its `Ready`/`sched.add` children still enqueue
  ///   further jobs for `drain`).
  ///
  /// Must never be executed from inside an already-active `core/async` event
  /// loop (such as an `@async_window.run_window` external loop, a `core/async`
  /// coroutine, or an `async test`): `run_async` calls `run_async_main` ->
  /// `with_event_loop` whose `curr_loop.val is None` guard fails when a loop is
  /// already running. In coroutine hosts spawn work in the host's `TaskGroup`
  /// instead. For generic `T` other than `Cmd`, interpretation is up to the
  /// custom host calling `Runner::invoke` / `Runner::settle`.
  Async(async () -> T)
  /// Work thunk `() -> T` to compute and run after immediate jobs drain.
  ///
  /// In `@ui` (`T = Cmd`): `invoke_op` pushes `fn() { run_cmd(f()) }` onto
  /// `g_rt.after_render` **without calling `f` yet**. Later, during
  /// `drain()`'s after-render phase (after the normal `jobs` queue has drained
  /// to empty, and before `drain()` drains jobs enqueued by after-render work),
  /// the thunk executes: `f()` is evaluated at that later moment and its
  /// returned `Cmd` is passed to `run_cmd`. Inside that `run_cmd`, `Immediately`
  /// callbacks run during the after-render pass and `sched.add`/`Ready` items
  /// go onto `g_rt.jobs` (drained in `drain()`'s final job loop).
  ///
  /// Naming note: like `EffectKind::AfterRender`, in bui `drain()`'s after-render
  /// pass still runs before the `Session::flush()` layout/paint step in normal
  /// `Session` dispatch - it means "after immediate commands settle", not
  /// "after pixels were presented". Deferred computation sees state captured
  /// by `f` at the time `f()` is called during after-render execution.
  AfterLayout(() -> T)
  /// A callback effect `(&Scheduler) -> Unit` to run now or in the after-render
  /// pass per `EffectKind`.
  ///
  /// Exact handling in `@ui` `invoke_op` (with `g_sched` the runtime scheduler):
  /// - `Immediately` (or shorthand `immediately`): calls `f(g_sched)` inline
  ///   immediately during `invoke_op` / initial `run_cmd` pass, before later
  ///   deferred jobs in the current batch run.
  /// - `AfterRender` (or shorthand `after_render`): pushes `fn() { f(g_sched) }`
  ///   to `g_rt.after_render` for `drain()`'s after-render phase.
  ///
  /// Inside `f`, use the passed `sched` to enqueue follow-up commands with
  /// `sched.add(cmd)` or `sched.queue_command(cmd)` (FIFO `jobs` queue in
  /// `@ui`). This is the `OpCont` variant produced by `custom_cmd` through the
  /// built-in op (`builtin_op_invoke` maps `Extension` `LegacyEffect` to this
  /// `OpCont::LegacyEffect`); using `custom_cmd` directly avoids writing a
  /// custom `Op`.
  LegacyEffect(EffectKind, (&Scheduler) -> Unit)
}

///|
/// Extensible payload attached to leaf command invocations (`Cmd`'s `Invoke`
/// variant holds `(Op, Extension)`).
///
/// `pub extenum Extension` is an **open extensible enum** (`extenum`): new
/// variant constructors can be added in other packages with MoonBit's
/// extensible-enum syntax (`extenum @cmd.Extension += { MyPayload(Int) }` in an
/// importing package, or `pub extenum Extension += { ... }` inside `cmd`),
/// letting custom ops
/// define typed per-command payload variants without changing `@cmd`.
///
/// Role in the command model:
/// - `Extension` values are **pure data payloads** describing a requested
///   operation or carrying callback closures (for built-in effects). They do
///   not execute themselves.
/// - A leaf command pairs an `Op` handler table with an `Extension` value via
///   `op.request(extension)`. At command execution time the runtime wraps `op`
///   in `runner(op)` and calls `Runner::invoke` with the `Extension` value;
///   each `Op`'s `on_invoke` handler pattern-matches the `Extension` variants
///   it supports and raises `Unhandled` for ones it does not handle (enabling
///   fallback chains on one `Op` or skipping custom payloads on another `Op`).
/// - Public constructors already building `Extension` payloads for you:
///   `delay(cmd, ms)` (builds `Delay(cmd, ms)`) and `custom_cmd(f, kind?)`
///   (builds `LegacyEffect(kind, f)`). You can also pass `Delay(...)`,
///   `LegacyEffect(...)` or `LegacyMessage(...)` to your own `Op::request` or
///   match them in your custom `Op` handlers.
pub extenum Extension

///|
/// Built-in `Extension` variants understood by `@cmd`'s built-in op and `@ui`.
///
/// These three variants are handled by `@cmd`'s internal `builtin_op` (whose
/// `on_invoke` handler `builtin_op_invoke` maps them to `OpCont` values) and are
/// also special-cased or executed by `@ui` (`state.mbt` `run_cmd` intercepts
/// `Delay` before `Runner::invoke`; the other two flow through `Runner::invoke`
/// into `builtin_op_invoke`). The `builtin_op` value itself is package-private
/// (`let builtin_op`), so external packages build commands for them via:
///
/// - `delay(cmd, ms)` -> `Delay(cmd, ms)`
/// - `custom_cmd(callback, kind?)` -> `LegacyEffect(kind, callback)`
///
/// `LegacyMessage` has no dedicated public top-level constructor function in
/// `@cmd` (`custom_cmd(callback)` with default `kind=immediately` produces
/// equivalent immediate execution via `LegacyEffect(Immediately, callback)`).
/// Custom `Op` `on_invoke` / `on_debug` handlers may also match these public
/// `Extension` variants if your code constructs them directly.
pub extenum Extension += {
  /// Timer request payload: `(inner_cmd : Cmd, ms : Int32)`.
  ///
  /// Constructed publicly by `delay(cmd, ms)` (`ms : Int`, identical to
  /// `Int32`). `ms` is the delay in milliseconds; `inner` is the `Cmd` to run
  /// once due.
  ///
  /// Exact behavior in `@ui` (`run_cmd` matches `Delay(inner, ms)` **before**
  /// calling `Runner::invoke` on the op):
  /// - `ms <= 0`: enqueues `fn() { run_cmd(inner) }` as a job at the end of
  ///   `g_rt.jobs` (runs during `drain()` after already-queued jobs, not
  ///   inline during the current `run_cmd` leaf scan).
  /// - `ms > 0`: registers `(ms, thunk)` on `g_rt.timers` one-shot timer list;
  ///   it fires once virtual clock `tick(ms)` advances past `remaining`.
  /// - `Cmd::flatten()` treats `Delay` as **one** leaf invocation; `inner` is
  ///   not flattened until its job/timer later calls `run_cmd(inner)`.
  ///
  /// Direct-op fallback: if `builtin_op` is invoked directly through
  /// `Runner::invoke` (bypassing `@ui` `run_cmd`), `builtin_op_invoke` maps
  /// `Delay(cmd, _ms)` to `OpCont::Ready(cmd)` - returning `cmd` as a `Ready`
  /// continuation and ignoring `ms`. The millisecond timing is applied by
  /// `@ui` `run_cmd`, not by the op handler.
  Delay(Cmd, Int32)
  /// Callback effect payload `LegacyEffect(kind : EffectKind, f : (&Scheduler) -> Unit)`.
  ///
  /// Publicly built via `custom_cmd(callback, kind?)` with `kind` defaulting to
  /// `immediately` (`EffectKind::Immediately`).
  ///
  /// Two distinct `LegacyEffect` constructors exist and should not be
  /// confused:
  /// 1. This `Extension` extensible-enum variant - the payload stored inside a
  ///    `Cmd` leaf (`Invoke(builtin_op, LegacyEffect(kind, f))`).
  /// 2. The `OpCont` regular-enum variant `OpCont::LegacyEffect(kind, f)` -
  ///    returned by `builtin_op_invoke` when this `Extension` is invoked via
  ///    `Runner::invoke`.
  ///
  /// In `@ui`, `run_cmd` passes non-`Delay` extensions through `Runner::invoke`,
  /// so this payload reaches `builtin_op_invoke`, becomes
  /// `OpCont::LegacyEffect(kind, f)`, and is then scheduled per `kind`:
  /// `Immediately` runs `f(g_sched)` inline now; `AfterRender` pushes it to
  /// `drain()`'s `after_render` queue.
  LegacyEffect(EffectKind, (&Scheduler) -> Unit)
  /// Immediate callback payload `LegacyMessage((&Scheduler) -> Unit)` run
  /// during command execution (always immediate timing, no `EffectKind` field).
  ///
  /// When invoked through `builtin_op` (`builtin_op_invoke`), maps to
  /// `OpCont::LegacyEffect(Immediately, f)` - so in `@ui` `invoke_op` calls
  /// `f(g_sched)` **inline immediately** during `run_cmd` (after the producing
  /// model update and subscription diff have completed, before `drain()`
  /// processes queued jobs and before `Session::flush()`).
  ///
  /// Unlike `Delay`, `run_cmd` does not special-case `LegacyMessage`; it goes
  /// through normal `Runner::invoke` -> `OpCont` handling. `@cmd` does not
  /// export a standalone constructor function using `LegacyMessage` (the
  /// built-in `builtin_op` is private); use `custom_cmd(f)` which defaults to
  /// `kind=immediately` and yields the same inline `f(g_sched)` timing.
  LegacyMessage((&Scheduler) -> Unit)
}

///|
/// A lazy description of one-shot side effects and message dispatches for the
/// host runtime to execute later. Pure to construct: building a `Cmd` runs no
/// callbacks, performs no IO, enqueues no jobs, and starts no timers.
///
/// Outside package `@cmd`, `Cmd` is an **opaque type** (`type Cmd` in
/// `pkg.generated.mbti`): external code builds values with the public
/// constructors/combinators (`none`, `batch`, `delay`, `custom_cmd`, `effect`,
/// `perform`, `attempt`) or custom `Op::request(extension)`. Inside `@cmd`
/// its representation is `enum Cmd` with two variants:
///
/// - `Batch(Array[Cmd])`: ordered group of child `Cmd` values (`none` is
///   `Batch([])`; `batch(xs)` returns `none` for empty `xs` else `Batch(xs)`).
///   Nesting is preserved in the value until `flatten()` walks it.
/// - `Invoke(Op, Extension)`: one leaf invocation pairing an `Op` handler table
///   with an `Extension` payload (produced by `op.request(ext)`, `delay`, and
///   `custom_cmd`). Note the built-in effects are also `Invoke` leaves on
///   `builtin_op`, not a separate `Effect` variant - there is no `Effect`
///   variant on `Cmd`.
///
/// TEA usage: return `Cmd` values from `update(model, msg, emit) -> (Model, Cmd)`
/// (used by `@ui.elmish`, `@ui.create_state`, etc.). Keep `update` itself pure
/// and put side effects inside the returned `Cmd`. Multiple commands can be
/// combined with `batch` (or `none` when nothing should happen); there is no
/// `Cmd::map` function in `@cmd` - map at the `Emit` level with `Emit::map`
/// (`emit.map(f)`), or shape follow-up `Cmd` values in `perform`/`attempt`/`custom_cmd`
/// closures.
///
/// What happens when `@ui` runs a `Cmd` (`state.mbt` `handle_state`, `run_cmd`,
/// `invoke_op`, `drain`):
///
/// 1. Model and subscriptions first: on a state-cell update `@ui` stores the
///    new model into its ref and diffs subscriptions (`handle_subs`) **before**
///    calling `run_cmd(cmd)`. Side effects therefore observe updated model
///    state and already-updated active subscriptions.
/// 2. `run_cmd` calls `cmd.flatten()` to get leaf `(Op, Extension)` pairs in
///    depth-first left-to-right order and scans them in order. `Delay(inner, ms)`
///    leaves are intercepted on the spot (`ms <= 0` enqueues `run_cmd(inner)` as
///    a job; `ms > 0` registers a virtual-clock one-shot timer). All other leaves
///    go to `invoke_op` -> `runner(op).invoke(ext, g_sched)` (catching
///    `Unhandled` and silently skipping unhandled commands).
/// 3. `OpCont` scheduling: `Immediately` legacy callbacks run **inline** during
///    step 2's scan; `Ready(cmd)` and `sched.add(cmd)` **enqueue jobs** at the end
///    of FIFO `g_rt.jobs` (so they run later in `drain()`, after jobs already
///    queued); `Async` enqueues a job that blocks on `run_async`; `AfterRender` /
///    `AfterLayout` push thunks to `g_rt.after_render`.
/// 4. `drain()` runs three phases sharing one step budget (`max_steps = 10000`):
///    `jobs` FIFO to empty -> `after_render` FIFO to empty -> `jobs` FIFO to
///    empty. Hitting the budget stops draining for that call and leaves
///    remaining queued jobs in the arrays for a future `drain()` (protects
///    against infinite update loops without dropping queued work). Standard
///    `Session` event methods (`click`, `key`, `tick`, `dispatch_from`, `emit_*`
///    helpers) call `drain()` after running commands and then `flush()` to
///    recompute layout and repaint.
/// 5. Clock-driven commands: `delay` timers and `@sub` timers advance on the
///    virtual clock (`Session::tick(ms)` in headless, monotonic deltas on window
///    timer/event pumps) and run via `run_cmd` before `drain()`.
///
/// Concurrency and ordering model: `Cmd` execution is **single-threaded on the
/// main thread** - never parallel OS worker threads. Within one `batch`, do not
/// assume an item's full effect completes before the next item's inline
/// `Immediately` effect: an earlier `custom_cmd` that calls `sched.add(x)` only
/// queued `x` to `jobs`, so a later sibling's inline `Immediately` callback
/// runs *before* `x` during `drain()`. Chain strictly ordered follow-ups with
/// `sched.add` / `OpCont::Ready` (FIFO job order) or inside one callback rather
/// than mixing `sched.add` with order-dependent sibling `Immediately` effects.
///
/// Ownership and reuse: `Cmd` has no public mutating methods; values can be
/// stored, shared, and returned from multiple branches. Re-executing the same
/// `Cmd` value re-runs its effects each time (`Cmd` is not a single-use future
/// or memoized promise). `Cmd` implements `Debug` (`cmd.to_repr()`) for pure
/// structural inspection without running effects.
enum Cmd {
  /// Internal batch node of child commands (flattened recursively in order).
  Batch(Array[Cmd])
  /// Internal leaf pairing an op handler table with an `Extension` payload.
  Invoke(Op, Extension)
}

///|
/// `Debug` implementation for `Cmd` (`pub impl Debug for Cmd` for the
/// `moonbitlang/core/debug` `Debug` trait re-exported in prelude).
///
/// Implements `to_repr(cmd) -> @debug.Repr` purely structurally:
/// - `Batch(cmds)` maps `to_repr` over each child and returns
///   `@debug.Repr::array(...)`. This preserves `Batch` nesting in the repr
///   (it does **not** call `flatten()` first); `none` / `Batch([])` renders as
///   an empty array repr.
/// - `Invoke(op, ext)` calls the op's installed `debug` handler `(op.debug)(ext)`
///   and catches `Unhandled` -> substitutes `@debug.Repr::omitted()` (an omitted
///   placeholder marker in output) when the op has no matching `debug` handler
///   (such as `Op::Op()` default or a handler that raises `Unhandled` for `ext`).
///
/// Pure and side-effect free with respect to command execution: never calls
/// `invoke` handlers and never runs callbacks or timers. For a readable string
/// use `cmd.to_repr().to_string()` (or `Debug::to_repr(cmd)`); to get flat leaf
/// pairs instead use `cmd.flatten()`.
pub impl Debug for Cmd with fn to_repr(cmd) {
  match cmd {
    Batch(cmds) => @debug.Repr::array(cmds.map(fn(c) { c.to_repr() }))
    Invoke(op, ext) =>
      (op.debug)(ext) catch {
        Unhandled => @debug.Repr::omitted()
      }
  }
}

///|
/// Returns the `Debug` representation of this command tree as `@debug.Repr`.
///
/// Signature: `pub fn Cmd::to_repr(self : Cmd) -> @debug.Repr`. Equivalent to
/// `Debug::to_repr(self)` (calls the `pub impl Debug for Cmd` method).
///
/// Returns a structured `@debug.Repr` value (from `moonbitlang/core/debug`)
/// whose `.to_string()` method renders it to `String` (`repr.to_string()`), or
/// pass `cmd` directly to `Debug`-accepting inspection helpers. Output reflects
/// current op `debug` handlers installed via `Op::on_debug` (ops whose `debug`
/// raises `Unhandled` render as omitted placeholders). Pure inspection: builds
/// a `Repr` tree without invoking `invoke` handlers or running any side
/// effects, and without flattening `Batch` nodes (see `Cmd::flatten` for flat
/// `(Op, Extension)` leaf lists).
pub fn Cmd::to_repr(self : Cmd) -> @debug.Repr {
  Debug::to_repr(self)
}

///|
/// Flattens this command tree into its leaf `Invoke` pairs as an array of
/// `(Op, Extension)` tuples, in depth-first pre-order.
///
/// Signature: `pub fn Cmd::flatten(self : Cmd) -> Array[(Op, Extension)]`
/// (marked runtime-facing but `pub`, so custom hosts and inspection tools can
/// call it). Algorithm (`go` over tree):
/// - `Batch(cmds)` recurses into `cmds[0]`, `cmds[1]`, ... in array index order
///   (left-to-right, depth-first). Nested `Batch` wrappers contribute no
///   entries themselves. `none` (`Batch([])`) and nested empty batches
///   contribute **zero** leaves, so `none.flatten()` is `[]` (`length() == 0`).
/// - `Invoke(op, ext)` pushes `(op, ext)` to output array.
///
/// Important about `delay`: `delay(inner, ms)` constructs
/// `builtin_op.request(Delay(inner, ms))` which is itself one `Invoke` leaf, so
/// `delay(inner, ms).flatten()` returns **one** pair (the outer `Delay`
/// extension) - it does **not** flatten `inner` into the current array. `inner`
/// only gets flattened later when `@ui` runs `run_cmd(inner)` after its delay
/// fires (or enqueues it for `ms <= 0`).
///
/// Pure and non-destructive: allocates and returns a fresh `Array` on every
/// call without mutating `self` or invoking any op handlers. `@ui`'s `run_cmd`
/// calls this once per `run_cmd` and iterates the resulting array in order.
pub fn Cmd::flatten(self : Cmd) -> Array[(Op, Extension)] {
  let out : Array[(Op, Extension)] = []
  fn go(cmd : Cmd) {
    match cmd {
      Batch(cmds) =>
        for i = 0; i < cmds.length(); i = i + 1 {
          go(cmds[i])
        }
      Invoke(op, ext) => out.push((op, ext))
    }
  }
  go(self)
  out
}

///|
/// The op handler table associated with a custom command kind.
///
/// An `Op` is a mutable record of five handler closures. Outside `@cmd` its
/// type name is public (`type Op` in `pkg.generated.mbti`, exposed by
/// `Op::Op()` and the `Op` methods) while its fields are private mutable
/// fields, so configure an `Op` exclusively through `Op::Op()` and the `on_*`
/// methods (never field assignment). Create a command from an op with
/// `op.request(extension)`.
///
/// The five handler slots (all stored as `mut` fields inside `Op`):
/// - `invoke`: `(Extension, &Context) -> OpCont[Cmd] raise Unhandled` - the
///   primary execution handler called by `@ui` via `Runner::invoke`. Install
///   with `on_invoke` (wraps previous handler with `Unhandled` fallback).
/// - `settle`: `(Extension, &Context) -> OpCont[(@json.Json, Cmd)] raise Unhandled`
///   - SSR transcript settle parity only; install with `on_settle` (replaces
///   previous handler).
/// - `resume_`: `(Extension, @json.Json, &Context) -> Cmd raise HydrateExn` -
///   SSR transcript resume parity only; install with `on_resume` (replaces
///   previous handler).
/// - `identify`: `(Extension) -> String raise Unhandled` - transcript
///   identifier parity only; install with `on_identify` (replaces previous
///   handler). Note parameter name in signature is `identify`.
/// - `debug`: `(Extension) -> @debug.Repr raise Unhandled` - called by `Cmd`'s
///   `Debug`/`to_repr`; install with `on_debug` (wraps with `Unhandled`
///   fallback).
///
/// Initial defaults and mutation rules:
/// - `Op::Op()` returns a fresh independent table whose `invoke`, `settle`,
///   `identify` and `debug` handlers all raise the standalone `Unhandled`
///   suberror, and whose `resume_` raises `HydrateExn::Unhandled` (the
///   `HydrateExn` variant, since `resume_` is typed `raise HydrateExn`).
/// - Tables are independent records (`{ ..default_op }` copies function
///   pointers into fresh mutable fields): mutating one `Op` never changes
///   `default_op`, another `Op`, or `@cmd`'s internal `builtin_op`.
/// - `Op` has reference-like mutation semantics for its `mut` fields: `Runner`
///   wrappers created by `runner(op)` refer to the same `Op` table, so later
///   `op.on_*` mutations are visible through existing `Runner` handles too.
/// - Every `on_*` method mutates `self` in place and returns `Unit` (not
///   `Self`), so write sequential statements (`op.on_invoke(...)`, then
///   `op.request(...)`) rather than method-chaining after `on_*`.
///
/// Sharing pattern: one `Op` is a handler table for a family of commands and
/// can be shared by many `Cmd` values; `Extension` carries per-command payload
/// data (and `on_invoke` closures may also capture shared immutable/config
/// state). `@ui` desktop runtime only invokes the `invoke` slot and uses
/// `debug` for `Debug` formatting; `settle`, `resume_` and `identify` exist for
/// Rabbita transcript API parity.
struct Op {
  mut invoke : (Extension, &Context) -> OpCont[Cmd] raise Unhandled
  mut settle : (Extension, &Context) -> OpCont[(@json.Json, Cmd)] raise Unhandled
  mut resume_ : (Extension, @json.Json, &Context) -> Cmd raise HydrateExn
  mut identify : (Extension) -> String raise Unhandled
  mut debug : (Extension) -> @debug.Repr raise Unhandled
}

///|
fn raise_invoke(_ext : Extension, _ctx : &Context) -> OpCont[Cmd] raise Unhandled {
  raise Unhandled
}

///|
fn raise_settle(
  _ext : Extension,
  _ctx : &Context
) -> OpCont[(@json.Json, Cmd)] raise Unhandled {
  raise Unhandled
}

///|
fn raise_resume(
  _ext : Extension,
  _value : @json.Json,
  _ctx : &Context
) -> Cmd raise HydrateExn {
  raise Unhandled
}

///|
fn raise_identify(_ext : Extension) -> String raise Unhandled {
  raise Unhandled
}

///|
fn raise_debug(_ext : Extension) -> @debug.Repr raise Unhandled {
  raise Unhandled
}

///|
let default_op : Op = {
  invoke: raise_invoke,
  settle: raise_settle,
  resume_: raise_resume,
  identify: raise_identify,
  debug: raise_debug,
}

///|
/// Creates a fresh, independent `Op` handler table with all default handlers.
///
/// Signature: `pub fn Op::Op() -> Op` (associated function `Op::Op()` - call as
/// `let op = Op::Op()`; there is no `Op::new()` alias, use `Op::Op()`).
/// Implementation returns a fresh mutable struct copy `{ ..default_op }`.
///
/// Default handlers installed:
/// - `invoke`, `settle`, `identify`, `debug`: raise the standalone `Unhandled`
///   suberror for every extension. Consequences before you install overrides:
///   `op.request(ext)` is still constructible and flattenable, `cmd.to_repr()`
///   renders an omitted placeholder for the `debug` slot, and if executed by
///   `@ui` `run_cmd` the `Unhandled` from `invoke` is caught and skipped as a
///   no-op.
/// - `resume_`: raises `HydrateExn::Unhandled` (variant of `HydrateExn`, not
///   the standalone `suberror Unhandled`).
///
/// Typical setup: call `op.on_invoke(...)` (and optionally `op.on_debug(...)`)
/// on the returned value, then build commands with `op.request(ext)`. Reusing
/// one `Op` across many `op.request` calls shares handler logic while passing
/// per-command data through `Extension`.
pub fn Op::Op() -> Self {
  { ..default_op }
}

///|
/// Replaces the `resume_` handler used to resume a command from transcript
/// JSON (hydration/SSR parity only).
///
/// Signature:
/// `pub fn Op::on_resume(self : Self, f : (Extension, @json.Json, &Context) -> Cmd raise HydrateExn) -> Unit`.
/// `f` is passed positionally (first argument after `self`, parameter name `f`
/// is not a labeled parameter) and must declare return error `raise HydrateExn`
/// (or narrower subtype convertible to it).
///
/// Behavior:
/// - **Replaces** `self.resume_` directly (`self.resume_ = f`): unlike
///   `on_invoke` and `on_debug`, it does **not** wrap with a fallback to the
///   previously installed `resume_` handler. Mutates in place, returns `Unit`.
/// - On invocation via `Runner::resume_(runner, ext, json_value, ctx)`, `f`
///   receives `(extension, transcript_json, context)` and returns a ready `Cmd`
///   or raises `HydrateExn` (`HydrateExn::Unhandled`, `Fallback`, or `Skip`).
/// - Never called by bui's desktop or headless `@ui` runtime (no SSR/hydration).
///   Leave default (`HydrateExn::Unhandled`) unless building custom transcript
///   tooling.
pub fn Op::on_resume(
  self : Self,
  f : (Extension, @json.Json, &Context) -> Cmd raise HydrateExn
) -> Unit {
  self.resume_ = f
}

///|
/// Replaces the `settle` handler used to settle a transcript value into JSON
/// and a follow-up command (SSR parity only).
///
/// Signature:
/// `pub fn Op::on_settle(self : Self, f : (Extension, &Context) -> OpCont[(@json.Json, Cmd)] raise Unhandled) -> Unit`.
/// `f` is positional (not labeled) and returns `OpCont[(@json.Json, Cmd)]`.
///
/// Behavior:
/// - **Replaces** `self.settle` directly (`self.settle = f`) with no
///   `Unhandled` fallback wrapper to previous handlers. Mutates in place,
///   returns `Unit`.
/// - Invoked via `Runner::settle(runner, ext, ctx)` which returns
///   `OpCont[(@json.Json, Cmd)]` or raises `Unhandled`. `OpCont::Ready` carries
///   a pair `(json_value, follow_up_cmd)` (`@json.Json` transcript value plus
///   follow-up `Cmd`), and `OpCont::Async` / `AfterLayout` continuations return
///   that same pair type.
/// - Interpretation of `settle` results is the caller's job: `@ui` never calls
///   `Runner::settle` and its `invoke_op` only interprets `OpCont[Cmd]`.
pub fn Op::on_settle(
  self : Self,
  f : (Extension, &Context) -> OpCont[(@json.Json, Cmd)] raise Unhandled
) -> Unit {
  self.settle = f
}

///|
/// Replaces the `identify` handler that maps an extension to a stable
/// transcript identifier string.
///
/// Signature:
/// `pub fn Op::on_identify(self : Self, identify : (Extension) -> String raise Unhandled) -> Unit`.
/// Note the handler parameter is named `identify` (positional, not labeled);
/// call as `op.on_identify(fn(ext : Extension) -> String raise Unhandled { ... })`.
///
/// Behavior:
/// - **Replaces** `self.identify` directly (`self.identify = identify`), with
///   no fallback wrapper to previous `identify` handlers. Mutates in place,
///   returns `Unit`.
/// - Invoked via `Runner::identify(runner, ext)` -> `String`, raising
///   `Unhandled` if `f` raises `Unhandled`.
/// - Transcript/SSR parity only: `@ui` never calls `Runner::identify`. If your
///   custom op uses `identify` for custom logic, make returned strings stable
///   and unique per logical command kind/extension so transcript or cache keys
///   do not collide.
pub fn Op::on_identify(
  self : Self,
  identify : (Extension) -> String raise Unhandled
) -> Unit {
  self.identify = identify
}

///|
/// Installs `f` as the primary `debug` handler, falling back to the previously
/// installed handler when `f` raises `Unhandled`.
///
/// Signature:
/// `pub fn Op::on_debug(self : Self, f : (Extension) -> @debug.Repr raise Unhandled) -> Unit`
/// (`f` positional, returns `@debug.Repr`, may raise `Unhandled`).
///
/// Wrapping and stacking semantics:
/// - Mutates `self.debug` in place and returns `Unit` (call as a statement).
/// - Unlike `on_settle`/`on_identify`/`on_resume`, `on_debug` **wraps** the old
///   handler `g`: new `self.debug` runs `f(ext)` and catches **only**
///   `Unhandled` to call `g(ext)` (if `f` handles `ext` and returns a `Repr`,
///   `g` is not called).
/// - Multiple `on_debug` calls form a **LIFO chain**: the most recently
///   installed handler runs first and delegates downward on `Unhandled` until
///   one returns a `Repr` or the chain exhausts at the initial handler (which
///   raises `Unhandled` -> `Cmd`'s `Debug` renders `Repr::omitted()`).
/// - Used only by `Cmd::to_repr` / `Debug` inspection. Has zero effect on
///   command execution (`Runner::invoke` uses the `invoke` slot, not `debug`).
///   Keep `debug` handlers side-effect free so logging/debugging `Cmd` values
///   does not trigger effects.
pub fn Op::on_debug(
  self : Self,
  f : (Extension) -> @debug.Repr raise Unhandled
) -> Unit {
  let g = self.debug
  self.debug = fn(ext) -> @debug.Repr raise Unhandled {
    f(ext) catch {
      Unhandled => g(ext)
    }
  }
}

///|
/// Installs `f` as the primary `invoke` handler, falling back to the
/// previously installed handler when `f` raises `Unhandled`.
///
/// Signature:
/// `pub fn Op::on_invoke(self : Self, f : (Extension, &Context) -> OpCont[Cmd] raise Unhandled) -> Unit`
/// (`f` positional, receives `(extension, context)`).
///
/// Handler signature and parameters:
/// - `extension : Extension`: the payload stored in the `Invoke(op, extension)`
///   leaf (e.g. `Delay(...)`, `LegacyEffect(...)`, or your custom
///   `Extension` variants). Match the variants your handler owns and raise
///   `Unhandled` (`_ => raise Unhandled`) for the rest so other handlers on
///   the same `Op` or downstream fallbacks can handle them.
/// - `context : &Context`: borrowed `Context` trait object supplied by the
///   caller of `Runner::invoke` (`g_sched` in `@ui`, which also implements
///   `Scheduler`). Offers `get_base_uri()` (`""` in `@ui`) and
///   `inject_url_changed` / `inject_url_request` (`none` in `@ui`). Context
///   does not directly expose `queue_command` through `&Context` static type
///   unless you use `OpCont` continuations (prefer returning `OpCont` values
///   rather than downcasting context).
/// - Return type `OpCont[Cmd]` and `raise Unhandled`: return an `OpCont`
///   description of follow-up work (`OpCont::None`, `OpCont::Ready(cmd)`,
///   `OpCont::AfterLayout(f)`, `OpCont::LegacyEffect(kind, f)`,
///   `OpCont::Async(...)`) or raise `Unhandled`. Prefer pure handler bodies
///   that return `OpCont` descriptions; any side effects to run later belong
///   in the `OpCont` closures (such as `OpCont::AfterLayout` thunk or
///   `LegacyEffect` callback) so the host controls when they execute.
///
/// Stacking and runtime execution:
/// - Mutates `self.invoke` in place and returns `Unit`. Wraps previous handler
///   `g` with `f` first and `Unhandled` fallback to `g`: **LIFO order** (last
///   `on_invoke` installed runs first).
/// - When a `Cmd` built with `op.request(ext)` is executed by `@ui`, `run_cmd`
///   calls `runner(op).invoke(ext, g_sched)` on the main thread during command
///   execution (after model update + subscription diff) and interprets the
///   returned `OpCont` (see `OpCont` and `Cmd` docs). If the whole chain raises
///   `Unhandled`, `@ui` silently skips the command.
pub fn Op::on_invoke(
  self : Self,
  f : (Extension, &Context) -> OpCont[Cmd] raise Unhandled
) -> Unit {
  let g = self.invoke
  self.invoke = fn(extension, context) -> OpCont[Cmd] raise Unhandled {
    f(extension, context) catch {
      Unhandled => g(extension, context)
    }
  }
}

///|
/// Builds a lazy command invoking this op with `extension`.
///
/// Signature: `pub fn Op::request(self : Self, extension : Extension) -> Cmd`.
/// Returns `Invoke(self, extension)` (the leaf `Cmd` variant).
///
/// Pure construction vs execution:
/// - `op.request(ext)` allocates/builds a `Cmd` leaf value and **runs nothing**
///   right now: neither `invoke` nor `debug` handlers are called and no side
///   effects happen until a host runtime executes the returned `Cmd`.
/// - When `@ui` executes the `Cmd`, `run_cmd` flattens it to `(self, extension)`
///   and calls `runner(self).invoke(extension, g_sched)` (special-casing only
///   `Delay` extension beforehand if `ext` is `Delay`), interpreting the
///   resulting `OpCont`. `Cmd::to_repr()` / `Debug` separately call the `debug`
///   handler on demand without running `invoke`.
/// - Works for any `Extension` value (built-in `Delay` / `LegacyEffect` /
///   `LegacyMessage` or custom variants you added to `Extension`). Reuse one
///   `Op` for many `op.request` calls with different payloads. Result composes
///   with `batch`, `none`, `delay`, and `Cmd::flatten`.
///
/// Example:
/// ```mbt nocheck
/// let op = Op::Op()
/// op.on_debug(fn(ext : Extension) -> @debug.Repr raise Unhandled {
///   match ext {
///     Delay(_, ms) => @debug.Repr::Repr("custom-delay(" + ms.to_string() + ")")
///     _ => raise Unhandled
///   }
/// })
/// op.on_invoke(fn(ext : Extension, _ctx : &Context) -> OpCont[Cmd] raise Unhandled {
///   match ext {
///     Delay(inner, _) => OpCont::AfterLayout(fn() { inner })
///     _ => raise Unhandled
///   }
/// })
/// let cmd = op.request(Delay(none, 25))
/// let repr_text = cmd.to_repr().to_string()
/// ignore(repr_text.length() > 0)
/// ignore(cmd.flatten().length() == 1)
/// ```
pub fn Op::request(self : Self, extension : Extension) -> Cmd {
  Invoke(self, extension)
}

///|
/// A runnable wrapper around an `Op` handler table.
///
/// `Runner` is an opaque type externally (`type Runner` in `.mbti`): construct
/// handles with the top-level function `runner(op)` (see `pub fn runner` below;
/// external packages cannot call the positional struct constructor `Runner(op)`
/// directly because `Runner`'s tuple field/constructor is not exported as
/// `pub`). Inside `Runner` it simply wraps the `Op` value in field `0`.
///
/// `Runner` is a thin handle around the same mutable `Op` table (wrapping the
/// `Op` struct, whose fields are mutated in place by `on_*`): creating a
/// `Runner` runs no handlers and has no side effects, and subsequent `op.on_*`
/// installations on the underlying `Op` are visible through existing `Runner`
/// handles. Methods on `Runner` call the corresponding handler slot directly
/// (`invoke` -> `invoke`, `settle` -> `settle`, `resume_` -> `resume_`,
/// `identify` -> `identify`).
///
/// Runtime role: `@ui` wraps each `Cmd` leaf's `Op` via `runner(op)` when
/// executing `run_cmd` and calls `Runner::invoke` to obtain an `OpCont` (which
/// `@ui` then schedules). `Runner` is also useful in tests/custom hosts that
/// drive `Op` tables directly.
struct Runner(Op)

///|
/// Wraps `op` in a `Runner` handle for invoking its handler table.
///
/// Signature: `pub fn runner(op : Op) -> Runner` (top-level lowercase `runner`
/// function - there is no `Runner::new` or `Runner::of` method; use `runner(op)`).
/// Implementation returns `Runner(op)` around `op`.
///
/// Pure and zero side effects: does not call any `Op` handler. The returned
/// `Runner` references the same `Op` handler table, so it shares subsequent
/// `op.on_*` mutations. Use `r.invoke(ext, ctx)` to run `invoke` handlers and
/// obtain an `OpCont[Cmd]`, or `r.settle` / `r.resume_` / `r.identify` for the
/// transcript-parity slots.
pub fn runner(op : Op) -> Runner {
  Runner(op)
}

///|
/// Calls the op's `invoke` handler for `extension` with `context`; raises
/// `Unhandled` if the op does not handle `extension`.
///
/// Signature:
/// `pub fn Runner::invoke(runner : Self, extension : Extension, context : &Context) -> OpCont[Cmd] raise Unhandled`.
/// All three parameters (`extension`, `context`) after `self` are positional
/// (not labeled); `context` is a borrowed `&Context` trait object. Method-call
/// syntax works: `runner(op).invoke(ext, ctx)`.
///
/// Execution semantics:
/// - Calls `(runner.0.invoke)(extension, context)` **immediately on the calling
///   thread**: runs the installed `invoke` handler chain (respecting LIFO
///   `on_invoke` `Unhandled` fallback wrappers). May raise `Unhandled` if no
///   handler in the chain handles `extension` (propagated to caller; only
///   `Unhandled` is in the raise signature).
/// - Returns an `OpCont[Cmd]` continuation description. `Runner::invoke` itself
///   does **not** execute that continuation (does not run `Ready` follow-up
///   commands or `LegacyEffect` callbacks by itself) - interpreting `OpCont`
///   is the job of the host (`@ui` `invoke_op` interprets it by enqueuing jobs,
///   running `Immediately` callbacks inline, pushing `after_render` thunks,
///   or running `Async` via `run_async` during `drain`).
///
/// Distinguish three layers:
/// 1. `op.request(ext)` -> builds lazy `Cmd` (`Invoke(op, ext)`); runs nothing.
/// 2. `Runner::invoke(ext, ctx)` -> runs the `invoke` *handler function* now
///    and returns an `OpCont[Cmd]` value (handlers should be lightweight and
///    return `OpCont` descriptions).
/// 3. Host `invoke_op` -> schedules and executes the returned `OpCont`
///    (`LegacyEffect` callback bodies, follow-up `Cmd` jobs, timers).
///
/// `@ui` calls this with `g_sched` (implementing both `Context` and `Scheduler`)
/// and catches `Unhandled` to skip unhandled commands silently.
pub fn Runner::invoke(
  runner : Self,
  extension : Extension,
  context : &Context
) -> OpCont[Cmd] raise Unhandled {
  (runner.0.invoke)(extension, context)
}

///|
/// Calls the op's `settle` handler (transcript parity); raises `Unhandled` if
/// the op does not handle `extension`.
///
/// Signature:
/// `pub fn Runner::settle(runner : Self, extension : Extension, context : &Context) -> OpCont[(@json.Json, Cmd)] raise Unhandled`.
/// Parameters `extension` and `context` are positional; `context` is `&Context`.
///
/// Calls `(runner.0.settle)(extension, context)` immediately on the calling
/// thread and returns its `OpCont[(@json.Json, Cmd)]` result (or propagates
/// `Unhandled`). Like `Runner::invoke`, this executes the `settle` *handler*
/// closure, not the returned `OpCont` continuation - interpreting the
/// `OpCont[(@json.Json, Cmd)]` (`Ready` carrying `(json_value, follow_up_cmd)`)
/// is up to the calling transcript host.
///
/// SSR/transcript parity only: bui's desktop and headless `@ui` runtime never
/// calls `Runner::settle`. Default `Op::Op()` table raises `Unhandled` until
/// `op.on_settle` installs a handler.
pub fn Runner::settle(
  runner : Self,
  extension : Extension,
  context : &Context
) -> OpCont[(@json.Json, Cmd)] raise Unhandled {
  (runner.0.settle)(extension, context)
}

///|
/// Calls the op's `resume_` handler to resume from transcript `value`; raises
/// `HydrateExn` when resuming fails.
///
/// Signature:
/// `pub fn Runner::resume_(runner : Self, extension : Extension, value : @json.Json, context : &Context) -> Cmd raise HydrateExn`.
/// Parameters `extension`, `value`, `context` are all positional (`value` is
/// the transcript JSON value of type `@json.Json`; trailing underscore in
/// method name `resume_` avoids any keyword/name clash and is part of the
/// exact name - call `r.resume_(...)`).
///
/// Calls `(runner.0.resume_)(extension, value, context)` immediately on the
/// calling thread. On success returns a `Cmd` (`resume_` returns `Cmd`
/// directly rather than `OpCont` - host still needs to run that returned
/// `Cmd` through its command loop). On failure raises `HydrateExn`
/// (`HydrateExn::Unhandled`, `HydrateExn::Fallback`, or `HydrateExn::Skip`
/// according to the `on_resume` handler). Note the error type is `HydrateExn`,
/// not standalone `Unhandled`.
///
/// SSR/hydration parity only: never called by bui's `@ui` runtime. Default
/// `Op::Op()` table raises `HydrateExn::Unhandled`.
pub fn Runner::resume_(
  runner : Self,
  extension : Extension,
  value : @json.Json,
  context : &Context
) -> Cmd raise HydrateExn {
  (runner.0.resume_)(extension, value, context)
}

///|
/// Calls the op's `identify` handler for a transcript identifier string;
/// raises `Unhandled` if the op does not handle `extension`.
///
/// Signature:
/// `pub fn Runner::identify(runner : Self, extension : Extension) -> String raise Unhandled`.
/// Takes only `extension` (positional) after `self` - unlike `invoke`/`settle`,
/// `identify` does **not** receive a `&Context` argument.
///
/// Calls `(runner.0.identify)(extension)` immediately on the calling thread
/// and returns the `String` identifier produced by the `on_identify` handler,
/// or propagates `Unhandled` (default `Op::Op()` behavior; `on_identify`
/// replaces without chaining so no fallback occurs unless handler itself
/// delegates). Pure in expectation: return deterministic identifier strings
/// for given extensions. Transcript parity only - never called by `@ui`.
pub fn Runner::identify(
  runner : Self,
  extension : Extension
) -> String raise Unhandled {
  (runner.0.identify)(extension)
}

///|
/// Message emitter: a typed adapter from message values `Msg` to `Cmd` values.
///
/// `pub(all) struct Emit[Msg]` wraps one public positional function field `0`
/// of type `(Msg) -> Cmd`:
/// - Construct with `Emit(fn(msg : Msg) -> Cmd { ... })` (public positional
///   constructor - used across `@ui` views and tests).
/// - Produce a `Cmd` for `msg` via `emit.run(msg)` (method form) or `emit(msg)`
///   (call syntax on a single-function-field tuple struct). Underlying field
///   access `(emit.0)(msg)` also works.
///
/// **Pure/lazy command production**: running an emitter for `msg` produces and
/// returns a `Cmd` value - it does **not** itself execute that `Cmd`, call
/// `update`, or mutate model state. The returned `Cmd` must be executed by the
/// host's command runtime (`run_cmd` inside `@ui`) for the message to be
/// dispatched.
///
/// How `@ui`'s runtime `Emit` works (`create_state` / `elmish` in `state.mbt`):
/// the emitter given to `view`/`update`/`subscriptions` is built as
/// `Emit(fn(msg : Msg) -> Cmd { custom_cmd(fn(_sched) { enqueue_job(fn() { handle_state(cell, msg) }) }) })`.
/// So for that runtime emitter:
/// 1. Calling `emit(msg)` builds a `custom_cmd` `Cmd` (no job queued yet).
/// 2. When host executes that `Cmd`, the `custom_cmd` immediate callback runs
///    and appends a `handle_state(cell, msg)` closure to FIFO `g_rt.jobs`.
/// 3. During `drain()`, `handle_state` calls your `update(model, msg, emit)`
///    (unless cell was disposed via `dispose_state_cell`, which clears
///    `cell.emit` first so late messages after `Session::free` become no-ops).
/// This indirection keeps `update` non-reentrant and orders messages FIFO
/// through the job queue.
///
/// Where `Emit` is used:
/// - Passed to `@sub` subscriptions (`on_key_down`, `every` via `Cmd`, etc.):
///   `@sub`'s fan-out calls `emit.run(value)` and executes the resulting
///   `Cmd` with `run_cmd` on every event/tick. Adapt payload types to your
///   app's `Msg` by constructing `@cmd.Emit(fn(k : Keyboard) { emit(Msg::Key(k)) })`
///   or using `Emit::map` when you already have an `Emit` for the target type.
/// - Used in views/event attributes and as a message tagger input to commands
///   (see `Emit::run`, `Emit::map`, `perform`).
pub(all) struct Emit[Msg]((Msg) -> Cmd)

///|
/// Produces this emitter's `Cmd` for `msg` (`emit.run(msg)`).
///
/// Signature: `pub fn[Msg] Emit::run(self : Emit[Msg], msg : Msg) -> Cmd`.
/// Implementation calls `(self.0)(msg)` directly and returns its result.
///
/// Naming clarification: despite the word "Runs" in the summary, `run` runs
/// only the **emitter builder closure** `(self.0)` to construct and return a
/// `Cmd` - it does **not** execute the returned `Cmd` and does not dispatch
/// `msg` into `update` by itself. The caller must execute/return the resulting
/// `Cmd` to the command runtime (`@ui` subscriptions do exactly this via
/// `run_cmd(emit.run(value))`). Equivalent to call syntax `emit(msg)` or field
/// call `(emit.0)(msg)`. Pure with respect to app state whenever the emitter
/// closure is pure (as with `@ui` `create_state` emitters, which merely build a
/// `custom_cmd` value).
pub fn[Msg] Emit::run(self : Emit[Msg], msg : Msg) -> Cmd {
  (self.0)(msg)
}

///|
/// Transforms the input messages accepted by this emitter (`Emit::map`).
///
/// Signature: `pub fn[A, B] Emit::map(self : Emit[A], f : (B) -> A) -> Emit[B]`.
/// Implementation returns `Emit(fn(msg : B) -> Cmd { (self.0)(f(msg)) })`.
///
/// Direction of `f` (important): `f` maps **`B` -> `A`** - the new input type
/// `B` is converted into the original emitter's input type `A`:
/// - You start with `self : Emit[A]` (accepts `A` values and returns `Cmd`).
/// - You pass `f : (B) -> A` that converts a `B` value into an `A` value.
/// - You get back `Emit[B]` which, when run with `b : B`, computes `f(b)` and
///   passes it to `self` (no extra `batch` or `custom_cmd` wrapper added - it
///   directly returns the original emitter's `Cmd` for `f(b)`).
///
/// Common use cases:
/// - Payload conversion: given `int_emit : Emit[Int]`, calling
///   `int_emit.map(fn(s : String) -> Int { s.length() })` returns `Emit[String]`
///   which forwards each string's character count to `int_emit` (this exact
///   `map` shape is used in `@cmd` unit tests).
/// - Component message lifting: given `parent_emit : Emit[ParentMsg]` and a
///   constructor function `wrap : (ChildMsg) -> ParentMsg`,
///   `parent_emit.map(wrap)` has type `Emit[ChildMsg]` and can be passed to a
///   child component's view or subscriptions.
/// - Event payload adaptation for `@sub`: given `emit : Emit[Msg]` for model
///   messages and a conversion function, build an `Emit[Double]` for
///   `on_animation_frame` or `Emit[Keyboard]`-adapted input by mapping the
///   event payload into `Msg` via `f`.
///
/// Pure and lazy: `map` only allocates the wrapper `Emit` closure; `f` is not
/// called during `map` and runs only each time the mapped emitter is later run
/// with a message. Note `Cmd` itself has no `Cmd::map` in `@cmd` - mapping is a
/// feature of `Emit` (and message taggers in `perform`/`attempt`/`custom_cmd`).
pub fn[A, B] Emit::map(self : Emit[A], f : (B) -> A) -> Emit[B] {
  Emit(fn(msg : B) -> Cmd { (self.0)(f(msg)) })
}

///|
/// A command that does nothing: `pub let none : Cmd = Batch([])`.
///
/// Properties:
/// - `none.flatten()` returns an empty `Array[(Op, Extension)]` (`length() == 0`),
///   and `none.to_repr()` renders an empty array representation.
/// - Executing `none` in `@ui` (`run_cmd(none)`) iterates zero leaves and adds
///   no jobs, timers, callbacks, or `after_render` entries - it consumes zero
///   `drain()` steps and causes no model changes or repaints by itself.
/// - Use for branches of `update` that need no side effects
///   (`(next_model, none)`), default `Cmd` values, and placeholders in
///   `batch` arrays (`batch` drops `none` when flattening via `flatten()`, so
///   `[none, c]` flattens identically to `[c]`). Note `batch` checks array
///   length, not element identity: `batch([none])` constructs `Batch([none])`
///   rather than the `none` constant, though both flatten to `[]` and execute
///   identically (as no-ops).
/// - Re-exported by `@ui` as `@ui.none` for convenience in `update` functions.
pub let none : Cmd = Batch([])

///|
/// Combines an array of commands into one `Cmd`; `batch([])` returns `none`.
///
/// Signature: `pub fn batch(cmds : Array[Cmd]) -> Cmd`. Implementation returns
/// `none` (`Batch([])`) when `cmds.length() == 0`, otherwise `Batch(cmds)`.
///
/// Construction semantics:
/// - Pure and lazy: building `batch` never runs any child command or callback,
///   and does not flatten nested `Batch` nodes eagerly - the array and any
///   nested `Batch` subtrees are stored as given.
/// - Duplicates are kept: `batch([c, c])` runs `c` twice when executed (two
///   flattened leaves). `none` elements contribute zero leaves.
///
/// Execution and ordering semantics (when `@ui` runs the command):
/// - `Cmd::flatten()` flattens nested batches depth-first in left-to-right
///   array order; `@ui` `run_cmd` visits those leaf `(Op, Extension)` pairs in
///   that same order on the **main thread** (never parallel OS threads).
/// - Visiting leaves in order does **not** mean every item's effects finish in
///   that order:
///   - Inline effects (`custom_cmd` default `Immediately`, `OpCont::LegacyEffect`
///     with `Immediately`) run **synchronously inline** during the initial
///     `run_cmd` scan.
///   - Deferred-queue effects (`sched.add(cmd)`, `OpCont::Ready(cmd)`,
///     `Delay(inner, ms <= 0)`'s inner run, and `emit(msg)`'s message-enqueue
///     commands once run) push jobs onto the **end** of FIFO `g_rt.jobs`,
///     executed later during `drain()` in FIFO queue order.
///   - After-render items (`AfterRender` / `AfterLayout`) run in `drain()`'s
///     after-render pass after immediate jobs; `Delay(..., ms > 0)` items run
///     when the virtual clock advances past `ms`.
///   Example consequence: in `batch([a, b])` where `a` is a `custom_cmd` calling
///   `sched.add(x)` and `b` is an immediate `custom_cmd` whose body runs `y`
///   inline, `y` executes **before** `x` during execution (`y` runs inline in
///   step `run_cmd`, while `x` runs later from `jobs` in `drain()`).
/// - For strict sequential follow-up order, chain commands via `sched.add` /
///   `OpCont::Ready` (which all enqueue FIFO jobs processed by `drain()`) or
///   perform ordered steps sequentially inside one callback. Re-executing the
///   same `batch` `Cmd` value re-executes all non-empty leaves each time.
///
/// Example:
/// ```mbt nocheck
/// let log : Array[String] = []
/// let first = custom_cmd(fn(_sched) { log.push("first") })
/// let second = custom_cmd(fn(_sched) { log.push("second") })
/// let delayed = delay(custom_cmd(fn(_sched) { log.push("delayed") }), 100)
/// let combined = batch([first, none, batch([second, delayed])])
/// let leaves = combined.flatten()
/// ignore(leaves.length() == 3)
/// ignore(log.is_empty())
/// let repr_text = combined.to_repr().to_string()
/// ignore(repr_text.length() > 0)
/// ```
pub fn batch(cmds : Array[Cmd]) -> Cmd {
  if cmds.length() == 0 {
    none
  } else {
    Batch(cmds)
  }
}

///|
fn builtin_op_invoke(
  extension : Extension,
  _context : &Context
) -> OpCont[Cmd] raise Unhandled {
  match extension {
    LegacyEffect(kind, f) => LegacyEffect(kind, f)
    LegacyMessage(f) => LegacyEffect(Immediately, f)
    Delay(cmd, _ms) => Ready(cmd)
    _ => raise Unhandled
  }
}

///|
let builtin_op : Op = {
  let op = Op::Op()
  op.on_invoke(builtin_op_invoke)
  op
}

///|
/// Builds a one-shot timer command that runs `cmd` after `ms` milliseconds.
///
/// Signature: `pub fn delay(cmd : Cmd, ms : Int) -> Cmd` (`ms` is `Int` = `Int32`
/// in `.mbti`; milliseconds). Constructs
/// `builtin_op.request(Delay(cmd, ms))` - a single `Invoke` leaf wrapping the
/// `Delay` extension (`inner = cmd`, `ms`). Pure to construct: does not start a
/// timer until the returned `Cmd` is executed by the host runtime.
///
/// Execution and timing in `@ui` (`state.mbt` `run_cmd`, `tick`):
/// - `run_cmd` intercepts `Delay(inner, ms)` **before** `Runner::invoke`:
///   - `ms <= 0`: enqueues `fn() { run_cmd(inner) }` onto the end of FIFO
///     `g_rt.jobs`. So `delay(c, 0)` (or negative `ms`) does **not** run `c`
///     inline - `c` is deferred to `drain()`, after jobs already queued in
///     `jobs` (including messages already queued by earlier handlers).
///   - `ms > 0`: appends `(ms, fn() { run_cmd(inner) })` to `g_rt.timers`
///     (one-shot timer list; inner command flattened/executed only when timer
///     fires).
/// - Virtual clock advancement (`tick(ms)` in `state.mbt`, called by
///   `Session::tick` and window `pump_window_clock`): when `ms > 0`, adds `ms`
///   to `g_rt.now_ms` (non-positive `ms` adds nothing to clock and advances no
///   timers by `step = max(ms, 0)`). Every timer whose remaining time reaches
///   `<= 0` is removed from `timers` and placed in `due` (preserving
///   registration order); all due timer closures run in order **before**
///   `tick_every(ms)` (`every` subscriptions) and `run_animation_frame`
///   (animation-frame subscriptions), and then `tick` calls `drain()`.
/// - Headless clock: purely virtual (`@demos.now`/`Session::tick(ms)` style
///   deterministic testing) - no OS wall-clock sleeping. `Session::tick(ms)`
///   calls `tick(ms)` and then `session.flush()`. Large single ticks fire all
///   due timers at once (in registration order, not sorted by due time).
/// - Window clock: `WindowHost` computes `wake_delay()` from `min_delay_timer_ms`
///   (minimum remaining `delay` timer), `min_every_ms`, and animation state
///   (`None` when nothing pending -> zero timer wakeups while idle; otherwise
///   clamps minimum timer to `>= 1` ms). On native timer (`on_timer`) and
///   window `event` callbacks `pump_window_clock` advances virtual clock by
///   real monotonic elapsed milliseconds **capped at 1000 ms per wake** (a
///   long system stall resumes without bursting more than 1s of virtual time
///   in one step), then calls `drain()`. `draw` never advances timers.
/// - One-shot only: each `delay` timer fires at most once and is removed from
///   `g_rt.timers`. For repeating intervals use `@sub.every`. Cancel/avoid
///   firing conditionally by controlling which `Cmd` `update` returns (already
///   scheduled timers are not cancelled by `update`; `@ui` `reset_runtime()`
///   clears all pending timers in tests).
///
/// Direct op note: `Cmd::flatten()` returns this `Delay` as one leaf without
/// flattening `inner`; and calling `Runner::invoke` on `builtin_op` directly
/// bypasses `run_cmd` and returns `OpCont::Ready(cmd)` ignoring `ms`.
pub fn delay(cmd : Cmd, ms : Int) -> Cmd {
  builtin_op.request(Delay(cmd, ms))
}

///|
/// Low-level synchronous callback effect command; `kind` defaults to
/// `immediately` (`EffectKind::Immediately`).
///
/// Signature:
/// `pub fn custom_cmd(callback : (&Scheduler) -> Unit, kind? : EffectKind) -> Cmd`.
///
/// Parameters:
/// - `callback : (&Scheduler) -> Unit`: synchronous, non-raising closure
///   receiving the host's borrowed `&Scheduler` (`sched`); returns `Unit`.
///   Called on the **main thread** when the command executes, never during
///   `custom_cmd(...)` construction.
/// - `kind? : EffectKind`: optional labeled argument (pass `kind=immediately`,
///   `kind=after_render`, or `kind=EffectKind::...`; omit to use default).
///   Implementation does `kind.unwrap_or(Immediately)` and builds
///   `builtin_op.request(LegacyEffect(kind_value, callback))`.
///
/// Execution path in `@ui` (verified in `state.mbt` and `cmd.mbt`):
/// 1. `custom_cmd` is an `Invoke` leaf on `builtin_op`, so `flatten()` yields
///    `(builtin_op, LegacyEffect(kind_value, callback))`.
/// 2. `run_cmd` does not special-case `LegacyEffect`, so it calls
///    `runner(builtin_op).invoke(ext, g_sched)`. `builtin_op_invoke` matches
///    `LegacyEffect(kind, f)` and returns `OpCont::LegacyEffect(kind, f)`
///    (it maps `LegacyMessage(f)` to `OpCont::LegacyEffect(Immediately, f)`
///    and `Delay(cmd, _)` to `Ready(cmd)`, raising `Unhandled` otherwise).
/// 3. `invoke_op` matches `OpCont::LegacyEffect`:
///    - `Immediately` (default): calls `callback(g_sched)` **inline right now**
///      during `run_cmd` (after producing model update + subscription diff,
///      before queued `jobs` and `after_render` run, and before the caller's
///      `flush()`).
///    - `AfterRender`: pushes `fn() { callback(g_sched) }` onto
///      `g_rt.after_render` for `drain()`'s after-render pass (after immediate
///      jobs drain, still before `Session::flush()` in `Session` dispatch).
///
/// What to do inside `callback`:
/// - Enqueue follow-up commands with `sched.add(cmd)` or `sched.queue_command(cmd)`
///   (in `@ui` both append `run_cmd(cmd)` jobs to FIFO `jobs`, run later in
///   `drain()`). Example: `sched.add(emit.run(MyMsg::Done(x)))` to send an
///   `update` message after a synchronous step.
/// - Consult `sched.get_base_uri()` (`""` in `@ui`) or other `Context` methods.
/// - Perform quick synchronous main-thread engine calls (e.g. spawning work
///   into an already-attached `@async.TaskGroup` or calling non-blocking
///   engine start/pause methods as `download_tool` does). Do not block the main
///   thread with heavy CPU loops or blocking IO/sleep. Re-executing the same
///   `custom_cmd` value calls `callback` again (not memoized).
///
/// `core/async` and imperative `Session` guidance:
/// - On `@ui` default synchronous hosts (`App::run`, headless `Session`),
///   async functions can be wrapped via `effect`/`perform`/`attempt` (built on
///   `custom_cmd` + blocking `run_async`). Never call `run_async` or run
///   `effect`/`perform`/`attempt` inside an already-active `core/async` loop
///   (such as an `@async_window.run_window` external loop). On `run_window`
///   apps use `custom_cmd` for non-blocking main-thread dispatch into your
///   engine's `TaskGroup` instead.
/// - For imperative `Session` operations on a window (`focus_id`, `scroll_to`,
///   etc.), `WindowHost::session()` docs recommend after-render commands
///   (`kind=after_render`) rather than reentrant calls inside DOM event
///   handlers; never call `Session::free` on a borrowed `WindowHost::session()`.
///
/// Example:
/// ```mbt nocheck
/// let log : Array[String] = []
/// let now_cmd = custom_cmd(fn(sched) {
///   ignore(sched.get_base_uri())
///   log.push("now")
///   sched.add(none)
/// }, kind=immediately)
/// let later_cmd = custom_cmd(fn(sched) {
///   sched.queue_command(none)
/// }, kind=after_render)
/// let default_kind_cmd = custom_cmd(fn(_sched) { log.push("default") })
/// let c = batch([now_cmd, later_cmd, default_kind_cmd])
/// ignore(c.flatten().length() == 3)
/// ```
pub fn custom_cmd(callback : (&Scheduler) -> Unit, kind? : EffectKind) -> Cmd {
  builtin_op.request(LegacyEffect(kind.unwrap_or(Immediately), callback))
}

// ---- async effects ---------------------------------------------------------

///|
/// Runs an async function to completion via a temporary default `core/async`
/// event loop on the calling thread and returns its result synchronously.
///
/// Signature: `pub fn[A] run_async(f : async () -> A raise) -> A` - `f` is an
/// `async () -> A` computation (`raise` with unspecified error means it may
/// raise any `Error`), and `run_async` returns plain `A` (non-async `fn`, so it
/// can be called from synchronous code such as `custom_cmd` callbacks).
///
/// Exact implementation and failure behavior:
/// - Allocates `out : Ref[Result[A, Error]?] = Ref(None)` and calls
///   `@core_async.run_async_main` (from `moonbitlang/core/async`) on
///   `async fn() { ... }` that runs `f()` inside
///   `try ... catch { e => Err(e) } noraise { a => Ok(a) }` and writes `Some(r)`
///   into `out`. `run_async_main` drives `with_event_loop` until that async
///   closure completes, then returns.
/// - After `run_async_main` returns, `run_async` matches `out.val`:
///   - `Some(Ok(v))` -> returns `v` (`A`).
///   - `Some(Err(_))` -> calls `abort("async effect failed")` - **process
///     abort, not a recoverable MoonBit exception**: `try run_async(...) catch`
///     cannot catch `abort`. If `f` may fail, use `attempt` (which catches `f`'s
///     error *inside* the async closure before `run_async` sees it) or catch
///     errors inside `f` yourself so `f` is `noraise` / non-failing.
///   - `None` -> calls `abort("async effect did not produce a value")`
///     (defensive fallback if loop exited without running closure to end).
/// - Can be called repeatedly one after another from synchronous code: once
///   `with_event_loop` finishes, its `defer` clears `curr_loop` so a subsequent
///   `run_async` starts a fresh default loop cleanly (covered by `@cmd` tests).
///
/// Blocking semantics and host integration:
/// - **Blocks the calling thread** until `f` finishes. On bui's default
///   synchronous host (`App::run` or headless `Session`) this is the bridge used
///   by `effect`, `perform`, `attempt` and `@ui` for `OpCont::Async`: while
///   `run_async` runs its temporary event loop, `@ui`'s own `drain()` / window
///   paint cycle is paused until it returns, so UI does not repaint for the
///   duration of `f` (long downloads/IO make windows freeze visually).
/// - All MoonBit coroutines on that temporary loop still execute on the
///   calling/main thread (`core/async` model).
///
/// CRITICAL - never call inside an already-running `core/async` event loop:
/// `run_async_main` -> `with_event_loop` begins with `guard! curr_loop.val is None`.
/// Calling `run_async` (directly, or indirectly via `effect`/`perform`/`attempt`
/// or an `OpCont::Async` job) from code already executing on an active
/// `core/async` event loop - coroutines on `async fn main`'s loop, `async test`
/// bodies, an `@async_window.run_window` external loop, `run_window`'s
/// `on_start`/`on_close` hooks, or window callbacks pumped by that loop - fails
/// that guard and aborts (and can never nest on an external loop). By contrast,
/// plain synchronous code where **no** `core/async` loop has started yet -
/// such as synchronous `fn` unit tests or synchronous `main` setup before async
/// startup - is the intended call site (`cmd_test.mbt` tests do this). On
/// `run_window` apps (and `async test`), spawn coroutines directly in
/// `TaskGroup` (`group.spawn` / `group.spawn_bg`) with `try ... catch` inside
/// the coroutine, and bridge state back via `custom_cmd` non-blocking
/// main-thread dispatch, refs/engine state polled by subscriptions, or
/// message-tagging `Cmd`s built from synchronous hooks.
pub fn[A] run_async(f : async () -> A raise) -> A {
  let out : Ref[Result[A, Error]?] = Ref(None)
  @core_async.run_async_main(async fn() {
    let r : Result[A, Error] = try f() catch {
      e => Err(e)
    } noraise {
      a => Ok(a)
    }
    out.val = Some(r)
  })
  match out.val {
    Some(Ok(v)) => v
    Some(Err(_e)) => abort("async effect failed")
    None => abort("async effect did not produce a value")
  }
}

///|
/// Creates an immediate effect command that runs async `f` to completion for
/// side effects, discarding any result and adding no follow-up command.
///
/// Signature: `pub fn effect(f : async () -> Unit noraise) -> Cmd`.
/// `f` must have type `async () -> Unit noraise`: it returns `Unit` and cannot
/// raise errors out of itself (`noraise`). Handle errors inside `f` with
/// `try ... catch` (and reflect failures via your own state/refs if needed), or
/// use `attempt` which accepts `raise E` and delivers `Result[A, E]`.
///
/// Exact construction and execution:
/// - Returns `custom_cmd(fn(_sched) { let _ = run_async(async fn() { f() }) })`
///   - so `kind` is `custom_cmd`'s default `Immediately`: when `@ui` runs this
///     `Cmd`, `f` starts **inline during the initial `run_cmd` pass** (not in
///     the after-render pass, and not at `effect(f)` construction time).
/// - Executing that callback calls `run_async` which blocks the calling/main
///   thread on a temporary `core/async` event loop until `f` finishes. On
///   `@ui` this stalls `run_cmd`/`drain` and delays subsequent `Session::flush`
///   paint until `f` completes (fine for very short async work, poor for slow
///   network downloads on a synchronous window).
/// - `f` returns `Unit`; `run_async` result is ignored (`let _ =`) and no
///   message or command is added to `sched` afterwards. `f` runs once per
///   execution of the `Cmd` (re-running the `Cmd` runs `f` again). Because `f`
///   is `noraise` it never raises an error for `run_async` to turn into an
///   abort, so `run_async` completes normally and returns `()`.
/// - To turn an async result into a follow-up `update` message use `perform`
///   (for `noraise` results) or `attempt` (for `Result[A, E]`). To run a `Cmd`
///   later without async IO use `custom_cmd` or `delay`.
///
/// CRITICAL: Never run inside an already-active `core/async` event loop
/// (`@async_window.run_window` external loop, its `on_start`/`on_close` hooks,
/// coroutines on that loop, or `async test`) - nested `run_async` hits
/// `with_event_loop`'s active-loop guard. For `run_window` apps spawn work in
/// `group` from `on_start` or dispatch via `custom_cmd` into engine `TaskGroup`
/// methods instead.
pub fn effect(f : async () -> Unit noraise) -> Cmd {
  custom_cmd(fn(_sched) {
    let _ = run_async(async fn() {
      f()
    })
  })
}

///|
/// Creates an immediate effect command that runs async `f` via `run_async`
/// and enqueues `msg(result)` on the scheduler to run when jobs are drained.
///
/// Signature: `pub fn[A] perform(msg : (A) -> Cmd, f : async () -> A noraise) -> Cmd`.
///
/// Parameters (order is `msg` first, `f` second - Rabbita parity):
/// - `msg : (A) -> Cmd` (parameter name `msg` is positional, not labeled):
///   maps `f`'s result `a : A` **directly to a follow-up `Cmd`**. Note `msg`
///   returns `Cmd`, **not** a raw application message `Msg` (unlike APIs where
///   tagger returns `Msg`). To feed a message into `@ui` `update`, pass a
///   closure building a message-dispatch command via `emit`, for example
///   `fn(a : Int) -> Cmd { emit.run(Loaded(a)) }` or `fn(a : Int) -> Cmd { emit(Loaded(a)) }`
///   (where `emit : Emit[Msg]` comes from `@ui` state/view).
/// - `f : async () -> A noraise`: zero-argument async computation returning
///   `A` without raising (`noraise`). Handle errors inside `f` (e.g. catch
///   into `Option[A]` and pass `A = Option[...]`) or use `attempt` for
///   `Result[A, E]` delivery. `f` is called with zero args each time command
///   executes, never at `perform(msg, f)` construction time.
///
/// Execution steps on default synchronous host (`@ui`):
/// 1. `perform` builds `custom_cmd(fn(sched) { ... })` with default kind
///    `Immediately` (pure construction; nothing runs until `Cmd` executes).
/// 2. When `Cmd` executes during `run_cmd`, callback runs
///    `let a = run_async(async fn() { f() })` - **blocks the main thread** via
///    temporary `core/async` loop until `f` finishes (delays `drain` and UI
///    paint until `f` completes).
/// 3. After `f` returns `a`, callback computes `msg(a)` and calls
///    `sched.add(...)` -> `queue_command` -> `enqueue_job(fn() { run_cmd(...) })`
///    in `@ui`. So `msg(a)` is appended to FIFO `g_rt.jobs` and its `Cmd` runs
///    later during `drain()` (after jobs already in the queue), triggering
///    normal `update` -> model update -> subscription diff -> `Cmd` -> `flush`.
///
/// Must never run inside an already-active `core/async` event loop (uses
/// blocking `run_async`, which aborts on nested `with_event_loop`). On
/// `@async_window.run_window` apps use `TaskGroup` coroutines plus `custom_cmd`
/// main-thread dispatch instead. Re-exported by `@ui` as `@ui.perform`.
///
/// Example:
/// ```mbt nocheck
/// async fn doc_cmd_load_count() -> Int noraise {
///   @core_async.sleep(10)
///   42
/// }
///
/// async fn doc_cmd_tick_side_effect() -> Unit noraise {
///   @core_async.sleep(5)
/// }
///
/// fn doc_cmd_async_batch(text_emit : Emit[String]) -> Cmd {
///   let int_emit : Emit[Int] = text_emit.map(fn(n : Int) -> String { n.to_string() })
///   batch([
///     effect(doc_cmd_tick_side_effect),
///     perform(fn(n : Int) -> Cmd { text_emit.run("count=" + n.to_string()) }, doc_cmd_load_count),
///     delay(perform(fn(n : Int) -> Cmd { int_emit.run(n) }, doc_cmd_load_count), 200),
///   ])
/// }
/// ```
pub fn[A] perform(msg : (A) -> Cmd, f : async () -> A noraise) -> Cmd {
  custom_cmd(fn(sched) {
    let a = run_async(async fn() { f() })
    sched.add(msg(a))
  })
}

///|
/// Like `perform`, but captures `f`'s outcome as `Result[A, E]` and passes it
/// to `msg` (errors are delivered as `Err` rather than aborting the process).
///
/// Signature:
/// `pub fn[A, E : Error] attempt(msg : (Result[A, E]) -> Cmd, f : async () -> A raise E) -> Cmd`.
///
/// Type parameters and parameters (positional order `msg` then `f`):
/// - `A`: success value type of `f` and `Ok` payload.
/// - `E`: error type of `f`, constrained `E : Error` (`suberror` types and
///   `Error` itself satisfy `E : Error`). Inferred from `f`'s `raise E` and
///   `msg`'s `Result[A, E]` parameter - you can write explicit types in the
///   `msg` closure to pin `E` clearly.
/// - `msg : (Result[A, E]) -> Cmd`: receives `Ok(a)` on success or `Err(e)` on
///   `f`'s raised `e : E` and returns a follow-up **`Cmd`** (again `Cmd`, not
///   bare `Msg` - use `fn(res) { emit.run(MyMsg(res)) }` to feed `update`).
/// - `f : async () -> A raise E`: zero-argument async computation that may
///   raise `E` (a function with narrower or `noraise` raise set can also unify
///   with `raise E` when compatible). Called once per command execution.
///
/// Why `f`'s errors do not abort (mechanism, contrast with `run_async` alone):
/// - `attempt` returns `custom_cmd(fn(sched) { ... })` with default kind
///   `Immediately` (lazy construction; pure).
/// - Inside the immediate callback, `run_async` runs an `async fn()` wrapper
///   that executes `try f() catch { e => Err(e) } noraise { a => Ok(a) }`.
///   Because `f()` is wrapped in `try ... catch` **inside** the async closure,
///   the closure passed to `run_async` itself **never raises** (it returns a
///   `Result[A, E]` value, `noraise`), so `run_async` returns `Ok(Result value)`
///   without ever reaching `abort("async effect failed")` for `f`'s errors.
/// - Callback then calls `sched.add(msg(r))` (`r : Result[A, E]`). In `@ui`
///   `sched.add` enqueues `run_cmd(msg(r))` as a FIFO job on `g_rt.jobs`, so
///   `msg(r)`'s command runs later in `drain()` (typically dispatching an
///   `Ok`/`Err` message into `update` via `emit`). Match `Ok` and `Err` in
///   `msg` to update model state accordingly.
///
/// Blocking and loop rules (same as `perform`/`effect`):
/// - Blocks the main thread / `run_cmd` via `run_async` until `f` settles on
///   the default synchronous host (UI paint waits for `f` to finish; `msg(r)`
///   follow-up runs after `f` finishes in `drain`).
/// - Must not run inside an already-active `core/async` event loop
///   (`@async_window.run_window` loop, `async test`, etc.) - nested `run_async`
///   guard fails. In coroutine hosts write `try f() catch { ... }` directly
///   inside spawned coroutines instead. Re-exported by `@ui` as `@ui.attempt`.
///
/// Example:
/// ```mbt nocheck
/// async fn doc_cmd_fetch_count(source : String) -> Int raise Failure {
///   @core_async.sleep(10)
///   if source == "" {
///     raise Failure("empty source")
///   }
///   source.length()
/// }
///
/// fn doc_cmd_attempt_cmd(emit : Emit[String]) -> Cmd {
///   attempt(
///     fn(res : Result[Int, Failure]) -> Cmd {
///       match res {
///         Ok(n) => emit.run("ok:" + n.to_string())
///         Err(Failure(msg)) => emit.run("err:" + msg)
///       }
///     },
///     async fn() -> Int raise Failure {
///       doc_cmd_fetch_count("demo")
///     },
///   )
/// }
/// ```
pub fn[A, E : Error] attempt(msg : (Result[A, E]) -> Cmd, f : async () -> A raise E) -> Cmd {
  custom_cmd(fn(sched) {
    let r : Result[A, E] = run_async(async fn() {
      try f() catch {
        e => Err(e)
      } noraise {
        a => Ok(a)
      }
    })
    sched.add(msg(r))
  })
}
