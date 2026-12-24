// Runtime job queue, state cells (`create_state*`), `Status`, and the
// command/effect executor.

///|
/// Re-exported command type, message emitter, and command constructors from `@cmd`.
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
/// Re-exported typed style and computed style types from `@style`.
pub using @style {type Style, type ComputedStyle}

///|
/// Re-exported `Enumerate` trait for stable incremental branch tags from `@common`.
pub using @common {trait Enumerate}

///|
/// Resource status (`Pending` -> `Loaded` / `Failed`). For incremental
/// equality all `Failed` values compare equal regardless of the error payload.
pub(all) enum Status[T] {
  /// The resource has not finished loading yet.
  Pending
  /// The resource completed successfully with value `T`.
  Loaded(T)
  /// The resource failed with an error.
  Failed(Error)
}

///|
/// Structural equality for `Status`: all `Failed` errors compare equal.
pub impl[T : Eq] Eq for Status[T] with fn equal(a, b) {
  match (a, b) {
    (Pending, Pending) | (Failed(_), Failed(_)) => true
    (Loaded(a), Loaded(b)) => a == b
    _ => false
  }
}

///|
/// `Enumerate` implementation tagging each branch (`"pending"`, `"loaded"`, `"failed"`).
pub impl[T] @common.Enumerate for Status[T] with fn tag(self) {
  match self {
    Pending => "pending"
    Loaded(_) => "loaded"
    Failed(_) => "failed"
  }
}

///|
pub extend Status with Eq::{equal, not_equal}

///|
pub extend Status with Enumerate::{tag}

///|
/// A reactive value holding the current `Status[T]` of an async resource.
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
/// Runs queued messages and commands until the queue is empty (bounded by
/// `max_steps` to break update loops).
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
/// Advances the virtual clock by `ms` milliseconds: fires due `delay` timers,
/// advancing `every` subscriptions, emits one animation frame with the new
/// virtual timestamp, then drains the resulting jobs.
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
/// The current virtual-clock time in milliseconds.
pub fn now_ms() -> Int32 {
  g_rt.now_ms
}

///|
/// Drops all queued jobs/timers and subscription listeners (used by tests
/// between sessions).
pub fn reset_runtime() -> Unit {
  g_rt.jobs.clear()
  g_rt.after_render.clear()
  g_rt.timers.clear()
  g_rt.now_ms = 0
  reset_subs()
  reset_canvas_painters()
  clear_text_metrics_cache()
}

///|
/// Number of one-shot `delay` timers currently scheduled.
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
/// Number of active subscription listeners (every/animation frame/input/...).
pub fn active_subscriptions() -> Int32 {
  active_subs_count()
}

///|
priv struct StateCell[Model, Msg] {
  model : Ref[Model]
  update : (Model, Msg, Emit[Msg]) -> (Model, Cmd)
  subscriptions : ((Model, Emit[Msg]) -> @sub.Sub)?
  sub_map : Ref[Map[String, @sub.RunningSub]]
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
/// Stateful cell: `update` produces a new model and a command; `emit` enqueues
/// messages into the runtime update loop. When `subscriptions` is provided,
/// subscriptions are diffed after every model update (and loaded initially).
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
  let cell : StateCell[Model, Msg] = {
    model: Ref(model),
    update,
    subscriptions,
    sub_map: Ref(Map([])),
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
  let running = cell.sub_map.val
  cell.sub_map.val = Map([])
  running.each(fn(_key, sub) { (sub.unload)(g_sched) })
}

///|
/// Pure state helper (`update` returns only the new model).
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
/// State whose messages are model-transforming functions.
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
/// State with an initial command produced by `init`.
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
  let cell : StateCell[Model, Msg] = {
    model: Ref(m0),
    update,
    subscriptions,
    sub_map: Ref(Map([])),
    emit: Ref(Some(emit)),
  }
  cell_ref.val = Some(cell)
  handle_subs(cell, m0)
  run_cmd(cmd0)
  (val_new(fn() { cell.model.val }), emit)
}

///|
/// State driven by an input `Val`: `init`/`update`/`subscriptions` read the
/// current input value (evaluated when they run).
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
/// Starts a resource computation: `f` receives an emitter for the result and
/// returns a command; the returned `Val[Status[T]]` starts as `Pending`.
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
