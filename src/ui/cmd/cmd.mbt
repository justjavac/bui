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
/// When a legacy effect callback runs relative to the render pass.
pub(all) enum EffectKind {
  /// Run the effect immediately during command execution.
  Immediately
  /// Run the effect after the next render/layout pass.
  AfterRender
}

///|
/// Shorthand for `EffectKind::Immediately`.
pub let immediately : EffectKind = Immediately

///|
/// Shorthand for `EffectKind::AfterRender`.
pub let after_render : EffectKind = AfterRender

///|
/// Raised by op handlers when an extension is not handled by that op.
pub(all) suberror Unhandled

///|
/// Raised by `Runner::resume_` when a command cannot be resumed from a
/// transcript (no SSR/hydration in the desktop runtime).
pub(all) suberror HydrateExn {
  /// No resume handler could handle the extension.
  Unhandled
  /// Abort hydration for this subtree and fall back to fresh execution.
  Fallback
  /// Skip resuming this command.
  Skip
}

///|
/// Callback that settles a transcript value (SSR/hydration parity).
pub type Settle = (@json.Json) -> Unit

///|
/// A message emitter for one external event source (used by `Scheduler`).
pub(all) struct Injector[Arg]((Arg) -> Cmd)

///|
/// Runtime services an op may consult while executing.
pub(open) trait Context {
  /// Base URI used to resolve relative URLs (`""` in the desktop runtime).
  fn get_base_uri(Self) -> String
  /// Builds a command that injects a URL-changed notification.
  fn inject_url_changed(Self, String) -> Cmd
  /// Builds a command that injects a URL navigation request.
  fn inject_url_request(Self, String) -> Cmd
}

///|
/// Command scheduler handed to effects. `add` enqueues a follow-up command.
pub(open) trait Scheduler : Context {
  /// Enqueues a follow-up command; defaults to calling `queue_command`.
  fn add(Self, Cmd) -> Unit = _
  /// Queues `cmd` to run in the runtime update loop.
  fn queue_command(Self, Cmd) -> Unit
  /// Sets the `Injector` used to emit URL-changed events (routing parity).
  fn set_url_changed_injector(Self, Injector[String]) -> Unit
  /// Sets the `Injector` used to emit URL navigation requests (routing parity).
  fn set_url_request_injector(Self, Injector[String]) -> Unit
}

///|
impl Scheduler with fn add(self, cmd) {
  self.queue_command(cmd)
}

///|
pub extend &Scheduler with Context::{
  get_base_uri,
  inject_url_changed,
  inject_url_request,
}

///|
/// The result of invoking an op: nothing, a ready follow-up command, an async
/// continuation, work to run after the next render, or a legacy callback.
pub(all) enum OpCont[T] {
  /// The op produced no follow-up work.
  None
  /// A ready follow-up value (command) to run immediately.
  Ready(T)
  /// An async continuation; the synchronous desktop runtime executes it via
  /// blocking `run_async` on the calling thread. Must not be used from inside an
  /// already-running `core/async` event loop (spawn a coroutine in the host's
  /// `TaskGroup` there instead).
  Async(async () -> T)
  /// Work to compute and run after the next layout/render pass.
  AfterLayout(() -> T)
  /// A callback effect to run now or after render per `EffectKind`.
  LegacyEffect(EffectKind, (&Scheduler) -> Unit)
}

///|
/// Extensible payload attached to `Cmd::Invoke`.
pub extenum Extension

///|
/// Built-in `Extension` variants understood by the runtime.
pub extenum Extension += {
  /// Timer request: run the `Cmd` after `Int32` milliseconds.
  Delay(Cmd, Int32)
  /// Callback effect run immediately or after render per `EffectKind`.
  LegacyEffect(EffectKind, (&Scheduler) -> Unit)
  /// Immediate callback run during command execution.
  LegacyMessage((&Scheduler) -> Unit)
}

///|
/// A command describing side effects for the runtime. Construct with `none`,
/// `batch`, `delay`, `custom_cmd`, `effect`, `perform`, `attempt` or a custom
/// `Op::request`.
enum Cmd {
  Batch(Array[Cmd])
  Invoke(Op, Extension)
}

///|
/// Docs-only helper: the `Debug` implementation of `Cmd`.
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
/// Returns the `Debug` representation of this command tree.
pub fn Cmd::to_repr(self : Cmd) -> @debug.Repr {
  Debug::to_repr(self)
}

///|
/// Flattens a command batch into invocations (runtime-facing).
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
/// The op handler table. `Op::Op()` returns a fresh table whose handlers all
/// raise `Unhandled`; `on_*` methods install (or wrap) handlers.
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
/// Creates a fresh `Op` whose handlers all raise `Unhandled` (or `HydrateExn`
/// for `resume_`); install handlers with `on_invoke`, `on_debug`, etc.
pub fn Op::Op() -> Self {
  { ..default_op }
}

///|
/// Replaces the `resume_` handler used to resume a command from transcript
/// JSON (hydration/SSR parity only).
pub fn Op::on_resume(
  self : Self,
  f : (Extension, @json.Json, &Context) -> Cmd raise HydrateExn
) -> Unit {
  self.resume_ = f
}

///|
/// Replaces the `settle` handler used to settle a transcript value into JSON
/// and a follow-up command (SSR parity only).
pub fn Op::on_settle(
  self : Self,
  f : (Extension, &Context) -> OpCont[(@json.Json, Cmd)] raise Unhandled
) -> Unit {
  self.settle = f
}

///|
/// Replaces the `identify` handler that maps an extension to a stable
/// transcript identifier string.
pub fn Op::on_identify(
  self : Self,
  identify : (Extension) -> String raise Unhandled
) -> Unit {
  self.identify = identify
}

///|
/// Installs `f` as the primary `debug` handler, falling back to the previously
/// installed handler when `f` raises `Unhandled`.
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
/// Builds a command invoking this op with `extension` (`Invoke(self, extension)`).
pub fn Op::request(self : Self, extension : Extension) -> Cmd {
  Invoke(self, extension)
}

///|
/// A runnable wrapper around an `Op` (runtime-facing).
struct Runner(Op)

///|
/// Wraps `op` in a `Runner` handle for invoking its handler table.
pub fn runner(op : Op) -> Runner {
  Runner(op)
}

///|
/// Calls the op's `invoke` handler for `extension` with `context`; raises
/// `Unhandled` if the op does not handle `extension`.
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
pub fn Runner::identify(
  runner : Self,
  extension : Extension
) -> String raise Unhandled {
  (runner.0.identify)(extension)
}

///|
/// Message emitter: calling it produces a command that dispatches the message
/// to the owning state machine. The runtime emitter enqueues the message into
/// the current update loop when called.
pub(all) struct Emit[Msg]((Msg) -> Cmd)

///|
/// Runs the emitter for `msg` and returns its command.
pub fn[Msg] Emit::run(self : Emit[Msg], msg : Msg) -> Cmd {
  (self.0)(msg)
}

///|
/// Transforms the messages accepted by this emitter.
pub fn[A, B] Emit::map(self : Emit[A], f : (B) -> A) -> Emit[B] {
  Emit(fn(msg : B) -> Cmd { (self.0)(f(msg)) })
}

///|
/// A command that does nothing.
pub let none : Cmd = Batch([])

///|
/// Combines commands; `batch([])` is `none`.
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
/// Runs `cmd` after `ms` milliseconds (virtual clock in headless sessions).
pub fn delay(cmd : Cmd, ms : Int) -> Cmd {
  builtin_op.request(Delay(cmd, ms))
}

///|
/// Low-level effect command; `kind` defaults to `Immediately`.
pub fn custom_cmd(callback : (&Scheduler) -> Unit, kind? : EffectKind) -> Cmd {
  builtin_op.request(LegacyEffect(kind.unwrap_or(Immediately), callback))
}

// ---- async effects ---------------------------------------------------------

///|
/// Runs an async function to completion on the cooperative async event loop
/// and returns its result. If `f` raises an error or produces no value,
/// `run_async` aborts (`abort("async effect failed")`) rather than raising.
///
/// This is a blocking bridge for synchronous hosts (the headless/window
/// runtime); the runtime calls it when an `OpCont::Async` continuation is
/// produced. **Never** call `run_async`, `effect`, `perform` or `attempt` from
/// inside an already-running `core/async` event loop (e.g. from a `WindowHost`
/// external loop or inside an `async test`): nested `run_async_main` aborts or
/// consumes the external loop. Spawn work in the host's `TaskGroup` via
/// `custom_cmd` for `WindowHost`/`core/async` integrations.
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
/// Creates an immediate effect command that runs async `f` to completion.
/// On the default synchronous host it blocks the calling thread via `run_async`.
/// Must not run inside an already-active `core/async` event loop.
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
/// Must not run inside an already-active `core/async` event loop.
pub fn[A] perform(msg : (A) -> Cmd, f : async () -> A noraise) -> Cmd {
  custom_cmd(fn(sched) {
    let a = run_async(async fn() { f() })
    sched.add(msg(a))
  })
}

///|
/// Like `perform`, but captures `f`'s outcome as `Result[A, E]` and passes it
/// to `msg` (errors do not abort the process).
/// Must not run inside an already-active `core/async` event loop.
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
