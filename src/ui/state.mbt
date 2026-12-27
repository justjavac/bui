// Runtime job queue, state cells (`create_state*`), `Status`, and the
// command/effect executor.

///|
/// Re-exported command type, message emitter, and command constructors from `@cmd`.
///
/// `Cmd` is a command batch tree; `none` is `@cmd.none` (no-op command, distinct
/// from `@sub.none` which is a subscription). `Emit[Msg]` wraps `(Msg) -> Cmd`:
/// call `emit(msg)` or `emit.run(msg)` to build the `Cmd` for message `msg`,
/// wire it into `@html` handlers (`on_click=emit(msg)`) or `@sub` subscriptions
/// (`@sub.every(100, emit(msg))`), or map its message type with `emit.map(f)`.
/// `batch`, `delay`, `effect`, `perform` and `attempt` construct commands run by
/// the runtime command loop (`run_cmd`/`drain`/`tick`).
pub using @cmd {
  type Cmd,
  type Emit,
  none,
  batch,
  delay,
  effect,
  perform,
  attempt,
}

///|
/// Re-exported virtual HTML node, attribute bag, and event payload types from `@html`.
pub using @html {type Html, type Attrs, type EventData}

///|
/// Re-exported typed style builder and resolved computed style types from `@style`.
pub using @style {type Style, type ComputedStyle}

///|
/// Re-exported `Enumerate` trait (`fn tag(Self) -> String`) from `@common`.
///
/// Required by `Val::switch` and `Val::enumerate` signatures for Rabbita
/// compatibility and implemented by `Status` (tags `"pending"`, `"loaded"`,
/// `"failed"`). Note `Val::switch` itself does not call `tag()` in this package.
pub using @common {trait Enumerate}

///|
/// Resource status: `Pending` while loading, then `Loaded(T)` or `Failed(Error)`.
///
/// Powers `Resource[T]` (`Val[Status[T]]`) and `create_resource`, and works as
/// a branch type for `Val::switch`/`Val::enumerate` because `Status` implements
/// `Eq` (when `T : Eq`) and `@common.Enumerate`.
///
/// Incremental equality rule: all `Failed` values compare equal to each other
/// regardless of their `Error` payload (`Failed(e1) == Failed(e2)` is `true`).
/// Memoizing combinators such as `Val::map`/`Val::view` therefore do NOT re-run
/// when one `Failed` is replaced by another `Failed`; match on the `Status`
/// value directly whenever you need the specific `Error`. `Status` does not
/// derive `Show`; format it via pattern matching or `.tag()`.
pub(all) enum Status[T] {
  /// Resource has not finished loading yet (initial `create_resource` state;
  /// tag `"pending"`).
  Pending
  /// Resource completed successfully with value `T` (tag `"loaded"`).
  Loaded(T)
  /// Resource failed with an error (all `Failed` values compare `==` equal;
  /// tag `"failed"`).
  Failed(Error)
}

///|
/// Structural equality for `Status` (`T : Eq`): `Pending == Pending`, `Loaded(a)
/// == Loaded(b)` iff `a == b`, and `Failed(_) == Failed(_)` for all errors.
pub impl[T : Eq] Eq for Status[T] with fn equal(a, b) {
  match (a, b) {
    (Pending, Pending) | (Failed(_), Failed(_)) => true
    (Loaded(a), Loaded(b)) => a == b
    _ => false
  }
}

///|
/// `Enumerate` implementation returning the stable branch tag `"pending"`,
/// `"loaded"` or `"failed"`.
pub impl[T] @common.Enumerate for Status[T] with fn tag(self) {
  match self {
    Pending => "pending"
    Loaded(_) => "loaded"
    Failed(_) => "failed"
  }
}

///|
/// Method-syntax extension exposing `s.equal(other)` and `s.not_equal(other)`
/// on `Status` (same semantics as the `Eq` implementation above).
pub extend Status with Eq::{equal, not_equal}

///|
/// Method-syntax extension exposing `s.tag()` on `Status` returning
/// `"pending"`, `"loaded"` or `"failed"`.
pub extend Status with Enumerate::{tag}

///|
/// A reactive value holding the current `Status[T]` of an async resource.
///
/// Type alias for `Val[Status[T]]` (returned by `create_resource`). Read with
/// `.evaluate()`, derive memoized values with `.map`/`.view` (subject to
/// `Failed == Failed` equality), or select a branch `Val` with `.switch`/
/// `.enumerate` when `T : Eq`.
pub type Resource[T] = Val[Status[T]]

///|
priv struct Runtime {
  jobs : Array[() -> Unit]
  after_render : Array[() -> Unit]
  timers : Array[(Int32, () -> Unit)]
  mut now_ms : Int32
  max_steps : Int32
}

///|
let g_rt : Runtime = {
  jobs: [],
  after_render: [],
  timers: [],
  now_ms: 0,
  max_steps: 10000,
}

///|
fn enqueue_job(f : () -> Unit) -> Unit {
  g_rt.jobs.push(f)
}

///|
priv struct RtScheduler {
  unit : Unit
}

///|
let g_sched : RtScheduler = { unit: (), }

///|
impl @cmd.Context for RtScheduler with fn get_base_uri(_self) -> String {
  ""
}

///|
impl @cmd.Context for RtScheduler with fn inject_url_changed(
  _self,
  _url : String,
) -> Cmd {
  @cmd.none
}

///|
impl @cmd.Context for RtScheduler with fn inject_url_request(
  _self,
  _url : String,
) -> Cmd {
  @cmd.none
}

///|
impl @cmd.Scheduler for RtScheduler with fn queue_command(_self, cmd : Cmd) -> Unit {
  enqueue_job(fn() { run_cmd(cmd) })
}

///|
impl @cmd.Scheduler for RtScheduler with fn set_url_changed_injector(
  _self,
  _injector : @cmd.Injector[String],
) -> Unit {
  ()
}

///|
impl @cmd.Scheduler for RtScheduler with fn set_url_request_injector(
  _self,
  _injector : @cmd.Injector[String],
) -> Unit {
  ()
}

///|
/// Executes a command: flattens batches, registers `Delay` timers on the
/// runtime clock and invokes ops through a `Runner`.
fn run_cmd(cmd : Cmd) -> Unit {
  let tasks = cmd.flatten()
  for i = 0; i < tasks.length(); i = i + 1 {
    let (op, ext) = tasks[i]
    match ext {
      @cmd.Delay(inner, ms) =>
        if ms <= 0 {
          enqueue_job(fn() { run_cmd(inner) })
        } else {
          g_rt.timers.push((ms, fn() { run_cmd(inner) }))
        }
      _ => invoke_op(op, ext)
    }
  }
}

///|
fn invoke_op(op : @cmd.Op, ext : @cmd.Extension) -> Unit {
  let runner = @cmd.runner(op)
  let cont = runner.invoke(ext, g_sched) catch { @cmd.Unhandled => return }
  match cont {
    @cmd.OpCont::None => ()
    @cmd.OpCont::Ready(next) => enqueue_job(fn() { run_cmd(next) })
    @cmd.OpCont::Async(f) =>
      enqueue_job(fn() {
        let next = @cmd.run_async(async fn() { f() })
        run_cmd(next)
      })
    @cmd.OpCont::AfterLayout(f) => g_rt.after_render.push(fn() { run_cmd(f()) })
    @cmd.OpCont::LegacyEffect(kind, f) =>
      match kind {
        @cmd.Immediately => f(g_sched)
        @cmd.AfterRender => g_rt.after_render.push(fn() { f(g_sched) })
      }
  }
}

///|
/// Runs queued runtime jobs and after-render effects until queues are empty or
/// the step budget is exhausted, returning the number of steps executed.
///
/// Execution order (`g_rt.jobs` is a FIFO queue drained via `remove(0)`):
/// 1. Runs queued jobs until empty. Jobs include `handle_state` messages
///    enqueued by `create_state*` emitters, deferred `run_cmd` work, and
///    `@cmd` runner follow-up commands (`OpCont::Ready`, `custom_cmd`).
/// 2. Runs `g_rt.after_render` callbacks until empty (`AfterRender` legacy
///    effects and `AfterLayout` continuations, including ones appended by
///    after-render callbacks while this pass runs).
/// 3. Runs `g_rt.jobs` until empty again (jobs queued by after-render effects
///    or by pass-3 jobs). Note after-render callbacks newly queued during
///    pass 3 wait for the next `drain()`/`tick()`.
///
/// All three passes share one `max_steps` budget (`g_rt.max_steps` defaults to
/// `10000`), so the return `Int32` is the total jobs/effects executed (`<=
/// 10000`). A return of `10000` with jobs still queued indicates a possible
/// command/update loop; leftovers remain queued for the next `drain()`.
///
/// `drain()` does NOT repaint or flush any `Session` (`Session::flush()` is
/// layout + paint only and does not call `drain()`). Headless `Session::tick`
/// calls global `tick` (ending in `drain`) then `flush`; DOM event dispatch and
/// `emit_*` helpers call `drain()` on the caller's behalf.
///
/// Async commands (`perform`/`attempt`/`effect` producing `OpCont::Async`) run
/// via the blocking bridge `@cmd.run_async` inside `drain`, blocking until the
/// coroutine finishes (and aborting on uncaught raise). Never call `drain()`
/// from inside an already-running `core/async` external event loop such as
/// `async_window` (nested `run_async_main` aborts); spawn coroutines in a
/// `TaskGroup` via `custom_cmd` there instead. Main/UI thread only.
pub fn drain() -> Int32 {
  let max_steps = g_rt.max_steps
  let mut n = 0
  while g_rt.jobs.length() > 0 && n < max_steps {
    let job = g_rt.jobs.remove(0)
    job()
    n = n + 1
  }
  // one pass of after-render effects
  while g_rt.after_render.length() > 0 && n < max_steps {
    let job = g_rt.after_render.remove(0)
    job()
    n = n + 1
  }
  // jobs queued by after-render effects
  while g_rt.jobs.length() > 0 && n < max_steps {
    let job = g_rt.jobs.remove(0)
    job()
    n = n + 1
  }
  n
}

///|
/// Advances the virtual clock by `ms` milliseconds, fires due one-shot timers
/// and `every` subscriptions, emits one animation frame at the current virtual
/// timestamp, and finally runs `drain()` whose return count is returned here.
///
/// Sequence inside `tick(ms)`:
/// 1. When `ms > 0`, adds `ms` to `g_rt.now_ms` (virtual clock time in ms).
///    For `ms <= 0` the clock does not advance and timer step is `0`.
/// 2. One-shot `Cmd::delay` timers with `remaining - step <= 0` are removed and
///    their deferred commands run via `run_cmd` immediately (registration
///    order among due timers). Non-positive `delay` timers were already queued
///    as jobs at command time rather than stored here.
/// 3. `tick_every(ms)` advances `@sub.every` subscriptions (no-op for `ms <= 0`),
///    firing due commands in catch-up bursts for elapsed intervals.
/// 4. `run_animation_frame(now_ms)` notifies `on_animation_frame` listeners once
///    with `g_rt.now_ms.to_double()` — even when `ms <= 0` (so `tick(0)` flushes
///    queued jobs and emits a frame at unchanged time without firing `every`
///    intervals or positive `delay` timers).
/// 5. Calls `drain()` and returns its `Int32` executed-step count.
///
/// Use `Session::tick(ms)` in headless apps/tests to advance global time and
/// subscriptions once and then flush the session's layout and paint once.
pub fn tick(ms : Int32) -> Int32 {
  if ms > 0 {
    g_rt.now_ms += ms
  }
  // one-shot timers (Cmd::delay); non-positive ms advances nothing
  let step = if ms > 0 { ms } else { 0 }
  let due : Array[() -> Unit] = []
  let keep : Array[(Int32, () -> Unit)] = []
  for i = 0; i < g_rt.timers.length(); i = i + 1 {
    let (remaining, f) = g_rt.timers[i]
    let next = remaining - step
    if next <= 0 {
      due.push(f)
    } else {
      keep.push((next, f))
    }
  }
  g_rt.timers.clear()
  for i = 0; i < keep.length(); i = i + 1 {
    g_rt.timers.push(keep[i])
  }
  for i = 0; i < due.length(); i = i + 1 {
    due[i]()
  }
  tick_every(ms)
  run_animation_frame(g_rt.now_ms.to_double())
  drain()
}

///|
/// Returns the current virtual-clock time in milliseconds (`Int32`).
///
/// Starts at `0` and changes only via positive `tick(ms)` calls (e.g. from
/// `Session::tick`) or resets to `0` in `reset_runtime()`. Deterministic and
/// independent of OS wall-clock time; `@demos.now()` exposes it in seconds as
/// `now_ms().to_double() / 1000.0`, and the input island uses it for caret-blink
/// timing. Not safe to read as real elapsed wall time in performance benchmarks.
pub fn now_ms() -> Int32 {
  g_rt.now_ms
}

///|
/// Resets global runtime queues, virtual clock and global subscription/painter/
/// text caches, and unloads live state cells' running subscriptions — intended
/// for tests between isolated sessions.
///
/// First clears `g_rt.jobs`, `after_render` and one-shot `delay` timers and sets
/// virtual `now_ms` back to `0`. Then unloads all live registered cells'
/// running subscriptions once (calling each `RunningSub.unload` once and
/// emptying each cell's `sub_map`, without detaching surviving cells' `Emit` or
/// resetting their model). Then clears `g_subs` lists (built-in `every` timers
/// and animation-frame, key, mouse, resize, scroll, visibility listeners),
/// canvas painters, session canvas id sets and canvas revisions (bumping canvas
/// epoch), and calls `clear_text_metrics_cache()`.
///
/// Surviving cells and remaining caveats:
/// - Surviving `create_state*` cells keep working and reload fresh subscriptions
///   on their next processed message (not eagerly inside `reset_runtime()`).
///   Immediate `reset_runtime()` calls do not double-unload an already-unloaded
///   subscription. Cells are removed from the live registry when disposed via
///   `dispose_state_cell` (for example `Session::free` on `elmish` sessions), so
///   their already-unloaded subscriptions are never unloaded again here.
/// - Does not dispose `Session` objects (still free sessions with
///   `session.free()`), uninstall the `@sub` built-in driver, or reset listener
///   id counters (`next_id`) or the `max_steps` limit.
pub fn reset_runtime() -> Unit {
  g_rt.jobs.clear()
  g_rt.after_render.clear()
  g_rt.timers.clear()
  g_rt.now_ms = 0
  reset_cell_subs()
  reset_subs()
  reset_canvas_painters()
  clear_text_metrics_cache()
}

///|
/// Number of one-shot `Cmd::delay` timers currently pending on the virtual clock
/// (`g_rt.timers.length()`).
///
/// Counts positive-delay timers registered by `delay(cmd, ms)` (with `ms > 0`)
/// that have not yet fired or been cleared by `reset_runtime()`. Excludes
/// zero/negative `delay` commands (queued immediately as jobs instead), `every`
/// subscription timers (see `active_subscriptions()`), and jobs already sitting
/// in `g_rt.jobs` waiting for `drain()`.
pub fn pending_timers() -> Int32 {
  g_rt.timers.length()
}

///|
/// Smallest remaining delay (ms) among pending `Cmd::delay` timers.
fn min_delay_timer_ms() -> Int32? {
  let mut out : Int32? = None
  for i = 0; i < g_rt.timers.length(); i = i + 1 {
    let r = g_rt.timers[i].0
    match out {
      Some(cur) => if r < cur { out = Some(r) }
      None => out = Some(r)
    }
  }
  out
}

///|
/// Number of active built-in subscription entries in the global runtime.
///
/// Returns the sum of lengths of `g_subs.every` and the seven built-in listener
/// arrays (`anim`, `key_down`, `key_up`, `mouse_move`, `resize`, `scroll`,
/// `visibility`). Process-global across all sessions and cells in the process.
/// Counts one entry per loaded flattened key (duplicate `on_key_down` entries
/// with `#1` suffix keys each count), and includes `every` timers as well as
/// event listeners. Custom subscriptions using their own `SubLoader`/`RunningSub`
/// closures are counted only insofar as they also register built-in entries in
/// `g_subs`; external handles managed by user loaders alone are not counted.
pub fn active_subscriptions() -> Int32 {
  active_subs_count()
}

let g_cell_sub_maps : Map[Int, Ref[Map[String, @sub.RunningSub]]] = Map([])

///|
let g_next_cell_sub_reg_id : Ref[Int] = Ref(1)

///|
/// Registers a live cell's `sub_map` in `g_cell_sub_maps` and returns its
/// registration id (used by `dispose_state_cell` to unregister the cell).
fn register_cell_sub_map(sub_map : Ref[Map[String, @sub.RunningSub]]) -> Int {
  let id = g_next_cell_sub_reg_id.val
  g_next_cell_sub_reg_id.val = id + 1
  g_cell_sub_maps[id] = sub_map
  id
}

///|
/// Empties every registered cell's `sub_map` before calling each running
/// subscription's `unload` once. Snapshots the `Ref` array first so re-entrant
/// `unload` callbacks can safely mutate `g_cell_sub_maps`, and reads each map's
/// current contents after earlier unloads so re-entrantly disposed cells
/// (whose maps were already emptied) are never double-unloaded.
fn reset_cell_subs() -> Unit {
  let refs : Array[Ref[Map[String, @sub.RunningSub]]] = []
  for _k, m in g_cell_sub_maps {
    refs.push(m)
  }
  for i = 0; i < refs.length(); i = i + 1 {
    let m = refs[i]
    let running = m.val
    m.val = Map([])
    running.each(fn(_key, sub) { (sub.unload)(g_sched) })
  }
}

///|
priv struct StateCell[Model, Msg] {
  model : Ref[Model]
  update : (Model, Msg, Emit[Msg]) -> (Model, Cmd)
  subscriptions : ((Model, Emit[Msg]) -> @sub.Sub)?
  sub_map : Ref[Map[String, @sub.RunningSub]]
  sub_reg_id : Int
  emit : Ref[Emit[Msg]?]
}

///|
/// Diffs and (re)loads the subscriptions of a state cell after a model change.
fn[Model, Msg] handle_subs(cell : StateCell[Model, Msg], model : Model) -> Unit {
  if cell.emit.val is None {
    return
  }
  match cell.subscriptions {
    Some(sub_fn) =>
      match cell.emit.val {
        Some(emit) => {
          let new_subs = sub_fn(model, emit).to_map(filter_global=false)
          cell.sub_map.val = diff_subs(cell.sub_map.val, new_subs, g_sched)
        }
        None => ()
      }
    None => ()
  }
}

///|
fn[Model, Msg] handle_state(cell : StateCell[Model, Msg], msg : Msg) -> Unit {
  match cell.emit.val {
    Some(emit) => {
      let (next_model, cmd) = (cell.update)(cell.model.val, msg, emit)
      cell.model.val = next_model
      handle_subs(cell, next_model)
      run_cmd(cmd)
    }
    None => ()
  }
}

///|
/// Creates a stateful TEA cell returning `(Val[Model], Emit[Msg])`.
///
/// - `model` is the initial model. The returned `Val[Model]` reads the cell's
///   current model ref on every `evaluate()` (use `.view`/`.map` to memoize HTML
///   or derived values by `Model : Eq`).
/// - `emit(msg)` (or `emit.run(msg)`) builds a `Cmd`; executing that `Cmd` via
///   the runtime enqueues a job that runs `update`. Messages do not mutate the
///   model synchronously at the `emit` call site — jobs run during `drain()`,
///   `tick()`, `Session::tick`, DOM event dispatch or `emit_*` helpers.
/// - `update(model, msg, emit) -> (next_model, cmd)` runs once per dequeued
///   message: stores `next_model`, re-diffs `subscriptions` with the new model,
///   then runs `cmd`. Keep `update` pure over model transitions and describe
///   side effects with `Cmd`s.
/// - `subscriptions?` (`(Model, Emit[Msg]) -> @sub.Sub`) is evaluated and loaded
///   synchronously once at cell creation, then after each processed message via
///   `Sub::to_map(filter_global=false)` and `diff_subs` (removed keys unloaded,
///   kept keys update tagger/emitter, new keys loaded). Omit or return
///   `@sub.none` for no subscriptions.
///
/// Ownership, disposal and leak rules (important for advanced/direct use):
/// - This public helper drops the internal `StateCell` reference and registers
///   no disposal hook on `Session::free()` (only `@ui.elmish` registers
///   `dispose_state_cell` in `Session` `free_hooks`, and there is no public
///   `dispose` function for standalone cells).
/// - A standalone cell's `Emit` therefore stays attached after `Session::free()`
///   and still processes messages whenever drained; its loaded subscriptions
///   keep global listeners alive (which also capture the emitter and keep the
///   cell reachable) until diffed away by later messages or unloaded and
///   cleared from the cell's `sub_map` by `reset_runtime()` (after which the
///   surviving cell reloads fresh subscriptions on its next processed message).
/// - Call `create_state` once per app/session lifetime inside the `App::new`/
///   `@ui.new` mount thunk (invoked once per mount) or inside cell `init`/`elmish`,
///   never inside a re-evaluated `Val::map`/`Val::view` transform — each call
///   allocates a new cell and immediately loads a fresh set of subscriptions.
/// - `Model : Eq` is a signature bound; subscription diffing itself keys by
///   string subscription keys rather than `Model` equality.
///
/// Example:
/// ```mbt nocheck
/// reset_runtime()
/// let app = App::new(fn() -> Val[Html] {
///   let (count, emit) = create_state(
///     0,
///     update=fn(n : Int, msg : Int, _emit : Emit[Int]) -> (Int, Cmd) {
///       (n + msg, @cmd.none)
///     },
///     subscriptions=fn(n : Int, emit : Emit[Int]) -> @sub.Sub {
///       if n < 3 { @sub.every(50, emit(1)) } else { @sub.none }
///     },
///   )
///   count.view(fn(n : Int) -> Html { @html.div([@html.span(n.to_string())]) })
/// })
/// let session = app.mount_headless(width=120, height=40)
/// assert_eq(active_subscriptions(), 1)
/// session.tick(50)
/// assert_true(session.has_text("1"))
/// session.tick(50)
/// session.tick(50)
/// assert_eq(active_subscriptions(), 0) // n reached 3 -> subscriptions diffed away
/// assert_true(session.has_text("3"))
/// session.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn[Model : Eq, Msg] create_state(
  model : Model,
  update~ : (Model, Msg, Emit[Msg]) -> (Model, Cmd),
  subscriptions? : (Model, Emit[Msg]) -> @sub.Sub,
) -> (Val[Model], Emit[Msg]) {
  let (v, emit, _cell) = create_state_cell(model, update=update, subscriptions?=subscriptions)
  (v, emit)
}

///|
fn[Model : Eq, Msg] create_state_cell(
  model : Model,
  update~ : (Model, Msg, Emit[Msg]) -> (Model, Cmd),
  subscriptions? : (Model, Emit[Msg]) -> @sub.Sub,
) -> (Val[Model], Emit[Msg], StateCell[Model, Msg]) {
  let emit_ref : Ref[Emit[Msg]?] = Ref(None)
  let sub_map : Ref[Map[String, @sub.RunningSub]] = Ref(Map([]))
  let cell : StateCell[Model, Msg] = {
    model: Ref(model),
    update,
    subscriptions,
    sub_map,
    sub_reg_id: register_cell_sub_map(sub_map),
    emit: emit_ref,
  }
  let emit = @cmd.Emit(fn(msg : Msg) -> Cmd {
    @cmd.custom_cmd(fn(_sched) { enqueue_job(fn() { handle_state(cell, msg) }) })
  })
  emit_ref.val = Some(emit)
  handle_subs(cell, model)
  (val_new(fn() { cell.model.val }), emit, cell)
}

///|
/// Unloads all running subscriptions of a cell (removing their global listeners)
/// and detaches its emitter so queued/delayed messages become no-ops and never
/// re-load subscriptions. Idempotent.
fn[Model, Msg] dispose_state_cell(cell : StateCell[Model, Msg]) -> Unit {
  cell.emit.val = None
  let _ = g_cell_sub_maps.remove(cell.sub_reg_id)
  let running = cell.sub_map.val
  cell.sub_map.val = Map([])
  running.each(fn(_key, sub) { (sub.unload)(g_sched) })
}

///|
/// Pure state helper: like `create_state` without `Cmd`s or subscriptions —
/// `update(model, msg)` returns only the next model (wrapped internally as
/// `(update(m, msg), @cmd.none)`).
///
/// Messages via the returned `Emit[Msg]` still enqueue runtime jobs rather than
/// mutating immediately: run `drain()`, `tick()`, `Session::tick` or dispatch a
/// DOM event to process them. Shares `create_state`'s lifecycle and leak rules
/// (no `Session::free()` disposal hook or public `dispose`; create once per mount
/// thunk, not inside re-evaluated `map`/`view` transforms).
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   let (n, emit) = create_pure_state(0, update=fn(n : Int, d : Int) -> Int { n + d })
///   n.view(fn(v : Int) -> Html {
///     @html.button(id="inc", on_click=emit(2), v.to_string())
///   })
/// })
/// let s = app.mount_headless(width=100, height=40)
/// assert_true(s.has_text("0"))
/// let _ = s.click_id("inc")
/// assert_true(s.has_text("2"))
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn[Model : Eq, Msg] create_pure_state(
  model : Model,
  update~ : (Model, Msg) -> Model,
) -> (Val[Model], Emit[Msg]) {
  create_state(model, update=fn(
    m : Model,
    msg : Msg,
    _emit : Emit[Msg],
  ) -> (Model, Cmd) {
    (update(m, msg), @cmd.none)
  })
}

///|
/// State whose messages are model-transforming functions `(Model) -> Model`.
///
/// Equivalent to `create_pure_state(model, update=fn(m, f) { f(m) })` with no
/// `Cmd` and no subscriptions. Handy for callback-style state updates: wire
/// `emit(fn(m : Model) -> Model { ... })` into `@html` `on_click` commands.
/// Messages are still applied when the runtime drains jobs. Shares `create_state`'s
/// lifecycle/leak rules (`Model : Eq` bound).
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   let (n, emit) = create_variable(10)
///   n.view(fn(v : Int) -> Html {
///     @html.button(id="plus", on_click=emit(fn(m : Int) -> Int { m + 1 }), v.to_string())
///   })
/// })
/// let s = app.mount_headless(width=100, height=40)
/// let _ = s.click_id("plus")
/// assert_true(s.has_text("11"))
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn[Model : Eq] create_variable(
  model : Model,
) -> (Val[Model], Emit[(Model) -> Model]) {
  create_state(model, update=fn(
    m : Model,
    f : (Model) -> Model,
    _emit : Emit[(Model) -> Model],
  ) -> (Model, Cmd) {
    (f(m), @cmd.none)
  })
}

///|
/// State with an initial model and initial command produced together by
/// `init(emit) -> (Model, Cmd)`.
///
/// Creation order (all synchronous inside this call):
/// 1. Allocates a shared cell slot (`cell_ref`, initially `None`) and builds
///    `emit`: `emit(msg)` returns a `Cmd` whose `custom_cmd` callback checks
///    `cell_ref` when the command is executed — enqueuing `handle_state` on the
///    cell when `Some`, or doing nothing when `None`. Merely calling `emit(msg)`
///    only builds that `Cmd` and does not touch `cell_ref` yet.
/// 2. Calls `init(emit)` once to obtain `(m0, cmd0)`.
/// 3. Allocates the cell with `model = m0` and `emit` attached, stores it into
///    `cell_ref` (`Some(cell)`), and loads initial `subscriptions` for `m0`
///    immediately (`handle_subs`).
/// 4. Runs `run_cmd(cmd0)` immediately (flattening commands, running
///    `Immediately` `custom_cmd` callbacks now and scheduling positive `delay`
///    timers on the virtual clock). Because `cell_ref` is already `Some`,
///    returning `emit(msg)` inside `cmd0` enqueues its message job correctly.
///
/// `drain()` is NOT called at the end: jobs enqueued by `cmd0` (including
/// messages from `emit`) run on a later `drain()`/`tick()`/session event, so an
/// immediate read of the returned `Val[Model]` still returns `m0`.
///
/// Shares `create_state`'s `subscriptions` diffing and lifecycle/leak rules.
pub fn[Model : Eq, Msg] create_state_with_init(
  init~ : (Emit[Msg]) -> (Model, Cmd),
  update~ : (Model, Msg, Emit[Msg]) -> (Model, Cmd),
  subscriptions? : (Model, Emit[Msg]) -> @sub.Sub,
) -> (Val[Model], Emit[Msg]) {
  let cell_ref : Ref[StateCell[Model, Msg]?] = Ref(None)
  let emit = @cmd.Emit(fn(msg : Msg) -> Cmd {
    @cmd.custom_cmd(fn(_sched) {
      match cell_ref.val {
        Some(cell) => enqueue_job(fn() { handle_state(cell, msg) })
        None => ()
      }
    })
  })
  let (m0, cmd0) = init(emit)
  let sub_map : Ref[Map[String, @sub.RunningSub]] = Ref(Map([]))
  let cell : StateCell[Model, Msg] = {
    model: Ref(m0),
    update,
    subscriptions,
    sub_map,
    sub_reg_id: register_cell_sub_map(sub_map),
    emit: Ref(Some(emit)),
  }
  cell_ref.val = Some(cell)
  handle_subs(cell, m0)
  run_cmd(cmd0)
  (val_new(fn() { cell.model.val }), emit)
}

///|
/// Like `create_state_with_init`, additionally supplying an input `Val[Input]`
/// to `init`, `update` and `subscriptions`.
///
/// How `input` is read:
/// - At creation, `input.evaluate()` is read once into `init_input`, and
///   `init(emit, init_input)` produces `(m0, cmd0)` (evaluated before
///   `create_state_with_init` runs).
/// - On each processed message, `update` is called as
///   `update(m, input.evaluate(), msg, emit)`, reading the input `Val` then.
/// - When `subscriptions` is given, it is wrapped as `f(m, input.evaluate(), emit)`
///   and re-run on initial load and after every processed `Msg` (subscriptions
///   are diffed as usual on those runs).
/// - Input changes alone do NOT trigger `update` or subscription re-diffing:
///   only messages processed by this cell (plus initial load) run those steps.
///   Send a `Msg` through the returned `Emit` and drain when `input` changes if
///   subscriptions must react.
///
/// `create_state_with_init` execution order and disposal/leak rules apply
/// (`Model : Eq, Input : Eq` signature bounds; `Eq` is not used for subscription
/// keys).
///
/// Example:
/// ```mbt nocheck
/// let factor = Ref(3)
/// let input_val = val_new(fn() -> Int { factor.val })
/// let app = App::new(fn() -> Val[Html] {
///   let (total, emit) = create_state_with_input(
///     input=input_val,
///     init=fn(_emit : Emit[Int], f : Int) -> (Int, Cmd) { (f, @cmd.none) },
///     update=fn(m : Int, f : Int, msg : Int, _emit : Emit[Int]) -> (Int, Cmd) {
///       (m + f * msg, @cmd.none)
///     },
///   )
///   total.view(fn(t : Int) -> Html {
///     @html.button(id="add", on_click=emit(1), t.to_string())
///   })
/// })
/// let s = app.mount_headless(width=100, height=40)
/// assert_true(s.has_text("3")) // init read factor = 3 once
/// factor.val = 10 // changing input Val alone does not re-run init or update
/// let _ = s.click_id("add") // update reads input.evaluate() = 10 now
/// assert_true(s.has_text("13")) // 3 + 10 * 1
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn[Model : Eq, Msg, Input : Eq] create_state_with_input(
  init~ : (Emit[Msg], Input) -> (Model, Cmd),
  update~ : (Model, Input, Msg, Emit[Msg]) -> (Model, Cmd),
  subscriptions? : (Model, Input, Emit[Msg]) -> @sub.Sub,
  input~ : Val[Input],
) -> (Val[Model], Emit[Msg]) {
  let init_input = input.evaluate()
  let subs2 : ((Model, Emit[Msg]) -> @sub.Sub)? = match subscriptions {
    Some(f) =>
      Some(fn(m : Model, emit : Emit[Msg]) -> @sub.Sub {
        f(m, input.evaluate(), emit)
      })
    None => None
  }
  create_state_with_init(
    init=fn(emit : Emit[Msg]) -> (Model, Cmd) { init(emit, init_input) },
    update=fn(m : Model, msg : Msg, emit : Emit[Msg]) -> (Model, Cmd) {
      update(m, input.evaluate(), msg, emit)
    },
    subscriptions?=subs2,
  )
}

///|
/// Starts a resource computation and returns its reactive status
/// `Val[Status[T]]` (`Resource[T]`).
///
/// Initial state is `Pending`. `f` is called immediately and synchronously with
/// an `Emit[Result[T, Error]]` result emitter and returns a `Cmd`; `create_resource`
/// then runs `run_cmd` on that `Cmd` immediately (before returning). The emitter
/// mutates the internal status ref when it is invoked — `emit(res)` or
/// `emit.run(res)` sets `Loaded(v)` on `Ok(v)` or `Failed(e)` on `Err(e)` right
/// then and returns `@cmd.none` — so:
/// - Calling `emit` synchronously inside `f` (before `f` returns its `Cmd`) or
///   inside an `Immediately` command run by `run_cmd` makes the returned `Val`
///   already `Loaded`/`Failed` on first read.
/// - Results delivered later (async callbacks, timers, later coroutine steps)
///   update the ref when they call `emit`, and subsequent `.evaluate()` reads
///   return the updated status.
///
/// Lifecycle notes: the returned `Val` itself is an unmemoized reader of the
/// status ref (wrap in `.map`/`.view` for `Status` `Eq` memoization, remembering
/// all `Failed` compare equal). `create_resource` has no deduplication, retry or
/// cancellation management and returns no disposal handle; create it once per
/// resource lifecycle (e.g. in an `App` mount thunk or cell `init`) rather than
/// inside a re-evaluated `map`/`view` transform that would restart `f` and its
/// command on every evaluation. For async work prefer returning `@cmd.perform`/
/// `@cmd.attempt` from `f` and mapping results to `Ok`/`Err` in the callback.
///
/// Example:
/// ```mbt nocheck
/// let res : Resource[Int] = create_resource(fn(
///   emit : Emit[Result[Int, Error]],
/// ) -> Cmd {
///   emit(Ok(42))
/// })
/// assert_true(res.evaluate() == Loaded(42))
/// ```
pub fn[T] create_resource(
  f : (Emit[Result[T, Error]]) -> Cmd,
) -> Val[Status[T]] {
  let status : Ref[Status[T]] = Ref(Pending)
  let emit = @cmd.Emit(fn(res : Result[T, Error]) -> Cmd {
    match res {
      Ok(v) => status.val = Loaded(v)
      Err(e) => status.val = Failed(e)
    }
    @cmd.none
  })
  run_cmd(f(emit))
  val_new(fn() { status.val })
}
