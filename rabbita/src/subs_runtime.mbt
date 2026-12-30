// Subscription runtime: the built-in subscription driver (`@sub.BuiltinSub`
// payloads), subscription diffing and window-level event fan-out.

///|
using @common {type Keyboard, type Mouse, type Scroll, type Viewport}

///|
priv struct Listener[T] {
  id : Int32
  tagger : Ref[@cmd.Emit[T]]
}

///|
priv struct EveryEntry {
  id : Int32
  interval : Int32
  mut remaining : Int32
  tagger : Ref[@cmd.Cmd]
}

///|
priv struct SubState {
  every : Array[EveryEntry]
  anim : Array[Listener[Double]]
  key_down : Array[Listener[Keyboard]]
  key_up : Array[Listener[Keyboard]]
  mouse_move : Array[Listener[Mouse]]
  resize : Array[Listener[Viewport]]
  scroll : Array[Listener[Scroll]]
  visibility : Array[Listener[Bool]]
  mut next_id : Int32
}

///|
let g_subs : SubState = {
  every: [],
  anim: [],
  key_down: [],
  key_up: [],
  mouse_move: [],
  resize: [],
  scroll: [],
  visibility: [],
  next_id: 1,
}

///|
fn subs_next_id() -> Int32 {
  let id = g_subs.next_id
  g_subs.next_id += 1
  id
}

///|
fn[T] add_listener(list : Array[Listener[T]], emit : @cmd.Emit[T]) -> Int32 {
  let id = subs_next_id()
  list.push({ id, tagger: Ref(emit), })
  id
}

///|
fn[T] remove_listener(list : Array[Listener[T]], id : Int32) -> Unit {
  for i = 0; i < list.length(); i = i + 1 {
    if list[i].id == id {
      let _ = list.remove(i)
      break
    }
  }
}

///|
fn[T] find_listener(list : Array[Listener[T]], id : Int32) -> Bool {
  for i = 0; i < list.length(); i = i + 1 {
    if list[i].id == id {
      return true
    }
  }
  false
}

///|
/// Calls every live emitter with `value` and executes the returned commands
/// (without draining). Emitters removed during dispatch are skipped.
fn[T] listener_emit(list : Array[Listener[T]], value : T) -> Int32 {
  let snapshot_ids : Array[Int32] = []
  let snapshot_emits : Array[@cmd.Emit[T]] = []
  for i = 0; i < list.length(); i = i + 1 {
    snapshot_ids.push(list[i].id)
    snapshot_emits.push(list[i].tagger.val)
  }
  let mut fired = 0
  for i = 0; i < snapshot_ids.length(); i = i + 1 {
    if find_listener(list, snapshot_ids[i]) {
      run_cmd(snapshot_emits[i].run(value))
      fired = fired + 1
    }
  }
  fired
}

///|
fn builtin_driver(
  payload : Error,
  _scheduler : &@cmd.Scheduler,
) -> @sub.RunningSub? {
  match payload {
    @sub.BuiltinSub::Every(ms, cmd) => {
      let interval = if ms > 0 { ms } else { 1 }
      let id = subs_next_id()
      let tagger : Ref[@cmd.Cmd] = Ref(cmd)
      g_subs.every.push({ id, interval, remaining: interval, tagger, })
      Some({
        unload: fn(_s : &@cmd.Scheduler) {
          for i = 0; i < g_subs.every.length(); i = i + 1 {
            if g_subs.every[i].id == id {
              let _ = g_subs.every.remove(i)
              break
            }
          }
        },
        update_tagger: fn(new_payload : Error) {
          match new_payload {
            @sub.BuiltinSub::Every(_, new_cmd) => tagger.val = new_cmd
            _ => ()
          }
        },
      })
    }
    @sub.BuiltinSub::AnimationFrame(emit) => {
      let id = add_listener(g_subs.anim, emit)
      Some({
        unload: fn(_s : &@cmd.Scheduler) { remove_listener(g_subs.anim, id) },
        update_tagger: fn(new_payload : Error) {
          match new_payload {
            @sub.BuiltinSub::AnimationFrame(e2) =>
              update_listener(g_subs.anim, id, e2)
            _ => ()
          }
        },
      })
    }
    @sub.BuiltinSub::Keydown(emit) => {
      let id = add_listener(g_subs.key_down, emit)
      Some({
        unload: fn(_s : &@cmd.Scheduler) {
          remove_listener(g_subs.key_down, id)
        },
        update_tagger: fn(new_payload : Error) {
          match new_payload {
            @sub.BuiltinSub::Keydown(e2) =>
              update_listener(g_subs.key_down, id, e2)
            _ => ()
          }
        },
      })
    }
    @sub.BuiltinSub::Keyup(emit) => {
      let id = add_listener(g_subs.key_up, emit)
      Some({
        unload: fn(_s : &@cmd.Scheduler) { remove_listener(g_subs.key_up, id) },
        update_tagger: fn(new_payload : Error) {
          match new_payload {
            @sub.BuiltinSub::Keyup(e2) => update_listener(g_subs.key_up, id, e2)
            _ => ()
          }
        },
      })
    }
    @sub.BuiltinSub::MouseMove(emit) => {
      let id = add_listener(g_subs.mouse_move, emit)
      Some({
        unload: fn(_s : &@cmd.Scheduler) {
          remove_listener(g_subs.mouse_move, id)
        },
        update_tagger: fn(new_payload : Error) {
          match new_payload {
            @sub.BuiltinSub::MouseMove(e2) =>
              update_listener(g_subs.mouse_move, id, e2)
            _ => ()
          }
        },
      })
    }
    @sub.BuiltinSub::Resize(emit) => {
      let id = add_listener(g_subs.resize, emit)
      Some({
        unload: fn(_s : &@cmd.Scheduler) { remove_listener(g_subs.resize, id) },
        update_tagger: fn(new_payload : Error) {
          match new_payload {
            @sub.BuiltinSub::Resize(e2) =>
              update_listener(g_subs.resize, id, e2)
            _ => ()
          }
        },
      })
    }
    @sub.BuiltinSub::Scroll(emit) => {
      let id = add_listener(g_subs.scroll, emit)
      Some({
        unload: fn(_s : &@cmd.Scheduler) { remove_listener(g_subs.scroll, id) },
        update_tagger: fn(new_payload : Error) {
          match new_payload {
            @sub.BuiltinSub::Scroll(e2) =>
              update_listener(g_subs.scroll, id, e2)
            _ => ()
          }
        },
      })
    }
    @sub.BuiltinSub::VisibilityChange(emit) => {
      let id = add_listener(g_subs.visibility, emit)
      Some({
        unload: fn(_s : &@cmd.Scheduler) {
          remove_listener(g_subs.visibility, id)
        },
        update_tagger: fn(new_payload : Error) {
          match new_payload {
            @sub.BuiltinSub::VisibilityChange(e2) =>
              update_listener(g_subs.visibility, id, e2)
            _ => ()
          }
        },
      })
    }
    _ => None
  }
}

///|
fn[T] update_listener(
  list : Array[Listener[T]],
  id : Int32,
  emit : @cmd.Emit[T],
) -> Unit {
  for i = 0; i < list.length(); i = i + 1 {
    if list[i].id == id {
      list[i].tagger.val = emit
      break
    }
  }
}

///|
/// Diffs old running subscriptions against the new `Sub::to_map` result:
/// removed keys are unloaded, kept keys receive `update_tagger` with the new
/// payload, new keys are loaded.
fn diff_subs(
  old_subs : Map[String, @sub.RunningSub],
  new_subs : Map[String, (Error, @sub.SubLoader)],
  scheduler : &@cmd.Scheduler,
) -> Map[String, @sub.RunningSub] {
  let sub_map : Map[String, @sub.RunningSub] = Map([])
  for key, sub in old_subs {
    match new_subs.get(key) {
      None => (sub.unload)(scheduler)
      Some((new_payload, _)) => {
        (sub.update_tagger)(new_payload)
        sub_map[key] = sub
      }
    }
  }
  for key, pair in new_subs {
    let (payload, loader) = pair
    if !old_subs.contains(key) && loader(payload, scheduler) is Some(running) {
      sub_map[key] = running
    }
  }
  sub_map
}

///|
fn init_subs_driver() -> Unit {
  @sub.set_builtin_driver(builtin_driver)
}

///|
/// Installs `@ui`'s built-in subscription driver into `@sub` (idempotent;
/// already called automatically by this package's `fn init` at startup).
///
/// `@sub` stores one process-global built-in driver slot (`set_builtin_driver`).
/// `@ui`'s driver (`builtin_driver`) loads and manages entries in the global
/// `g_subs` lists for every `@sub.BuiltinSub` payload:
/// `Every`, `AnimationFrame`, `Keydown`, `Keyup`, `MouseMove`, `Resize`,
/// `Scroll` and `VisibilityChange`; other `Error` payloads return `None`
/// (not loaded by this driver). Calling `install_sub_driver()` restores
/// `@ui`'s driver if embedding code replaced the slot via
/// `@sub.set_builtin_driver` with its own. It does NOT clear, unload or reload
/// subscriptions already running in `g_subs`, and `reset_runtime()` does not
/// uninstall the driver slot.
///
/// Subscription lifecycle and diffing (for advanced users):
/// - State cells (`create_state` and friends) and `@ui.elmish` diff subscriptions
///   via `Sub::to_map(filter_global=false)` (both `Local` and `Global` scopes
///   load) and `diff_subs` with the global scheduler `g_sched` on initial cell
///   creation and after every processed model update.
/// - Keys: `every(ms, cmd)` uses key `"every(<ms>)"`; event subscriptions use
///   fixed keys (`"on_key_down"`, `"on_key_up"`, `"on_mouse_move"`, `"on_resize"`,
///   `"on_scroll"`, `"on_visibility_change"`, `"on_animation_frame"`). Duplicate
///   keys within one flattened `Sub` tree receive `#1`, `#2`, ... suffixes in
///   `Sub::to_map` so every entry stays active with its own listener/timer.
/// - `diff_subs` semantics: keys absent from the new map run `unload`; keys
///   present in both keep their `RunningSub` and listener/timer slot `id` and
///   only call `update_tagger(new_payload)` (updating stored emitter or `Cmd`
///   in place — no listener churn and `active_subscriptions()` count unchanged);
///   keys not in the old map call `loader(payload, scheduler)` and are recorded
///   only when the loader returns `Some(running)` (a `None` load is retried on
///   the next diff).
/// - Timer restarts and interval changes: because `every`'s key contains `ms`,
///   changing `ms` changes the key (old entry unloaded, new entry loaded with
///   `remaining = interval`), restarting its countdown. `Every` clamps non-positive
///   intervals to `interval = 1` ms (`if ms > 0 { ms } else { 1 }`, so
///   `@sub.every(0, cmd)` fires every 1 ms of positive `tick` advancement while
///   keeping key `"every(0)"`).
/// - Clock and catch-up: `every` and animation-frame subscriptions run on the
///   virtual clock via global `tick(ms)` (`Session::tick` calls it), not OS
///   timers. `tick_every` decrements `remaining` by `ms` and uses a `while
///   remaining <= 0` catch-up loop, so one large `tick(ms)` can fire an `every`
///   command multiple times; all due command refs for that `tick` are collected
///   before any run, so unloading an `every` inside another callback on that
///   tick does not remove its already-collected due command for that tick.
/// - Event fan-out: `listener_emit` snapshots listener ids and emitters first,
///   skips any id removed before its turn (`find_listener`), and runs each
///   listener's returned `Cmd` immediately via `run_cmd`. All lists and
///   `g_subs.next_id` are process-global across sessions and must only be
///   touched on the main/UI thread.
///
/// Example:
/// ```mbt nocheck
/// install_sub_driver() // safe no-op-equivalent re-install of the default driver
/// let _ = active_subscriptions()
/// ```
pub fn install_sub_driver() -> Unit {
  init_subs_driver()
}

///|
fn tick_every(ms : Int32) -> Unit {
  if ms <= 0 {
    return
  }
  let due : Array[Ref[@cmd.Cmd]] = []
  for i = 0; i < g_subs.every.length(); i = i + 1 {
    g_subs.every[i].remaining -= ms
    while g_subs.every[i].remaining <= 0 {
      due.push(g_subs.every[i].tagger)
      g_subs.every[i].remaining += g_subs.every[i].interval
    }
  }
  for i = 0; i < due.length(); i = i + 1 {
    run_cmd(due[i].val)
  }
}

///|
fn run_animation_frame(ts : Double) -> Unit {
  let _ = listener_emit(g_subs.anim, ts)
}

///|
/// Whether any `on_animation_frame` listener is active (the window loop uses
/// this to keep requesting frames for continuously animated apps).
fn has_animation_frame_listeners() -> Bool {
  !g_subs.anim.is_empty()
}

///|
/// Smallest remaining time (ms) until any `@sub.every` subscription fires.
fn min_every_ms() -> Int32? {
  let mut out : Int32? = None
  for i = 0; i < g_subs.every.length(); i = i + 1 {
    let r = g_subs.every[i].remaining
    match out {
      Some(cur) => if r < cur { out = Some(r) }
      None => out = Some(r)
    }
  }
  out
}

///|
fn reset_subs() -> Unit {
  g_subs.every.clear()
  g_subs.anim.clear()
  g_subs.key_down.clear()
  g_subs.key_up.clear()
  g_subs.mouse_move.clear()
  g_subs.resize.clear()
  g_subs.scroll.clear()
  g_subs.visibility.clear()
}

///|
fn active_subs_count() -> Int32 {
  g_subs.every.length() +
  g_subs.anim.length() +
  g_subs.key_down.length() +
  g_subs.key_up.length() +
  g_subs.mouse_move.length() +
  g_subs.resize.length() +
  g_subs.scroll.length() +
  g_subs.visibility.length()
}

// ---- window-level event fan-out ---------------------------------------------

///|
/// Delivers a key-down event to `@sub.on_key_down` subscriptions, runs their
/// commands and calls `drain()`; returns `true` iff at least one listener fired.
///
/// Return value is `listener_emit(...) > 0` (a live listener received the
/// event), NOT whether DOM handled the key, model changed or repaint is needed.
/// Listeners removed earlier during this dispatch are skipped; each live
/// listener's `Emit` runs its command via `run_cmd` immediately (enqueuing
/// `create_state*` message jobs), and then `drain()` processes queued jobs and
/// after-render effects. This helper does NOT flush or repaint any `Session`:
/// `Session::key` calls it after DOM `keydown` bubbling and native routing and
/// flushes afterwards, whereas imperative callers should call `session.flush()`
/// themselves to see updated pixels/DOM. Main/UI thread only.
///
/// Example:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   let (n, emit) = create_state(
///     0,
///     update=fn(v : Int, d : Int, _emit : Emit[Int]) -> (Int, Cmd) {
///       (v + d, @cmd.none)
///     },
///     subscriptions=fn(_v : Int, emit : Emit[Int]) -> @sub.Sub {
///       @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
///         if k.key() == "ArrowDown" { emit(1) } else { @cmd.none }
///       }))
///     },
///   )
///   n.view(fn(v : Int) -> Html { @html.div("count=" + v.to_string()) })
/// })
/// let s = app.mount_headless(width=160, height=40)
/// let kb = @common.Keyboard::new(
///   key="ArrowDown", code="ArrowDown", alt_key=false, ctrl_key=false,
///   shift_key=false, meta_key=false, is_composing=false, repeat=false, location=0,
/// )
/// assert_true(emit_key_down(kb))
/// s.flush() // emit_key_down drains jobs but does not paint the session
/// assert_true(s.has_text("count=1"))
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn emit_key_down(k : Keyboard) -> Bool {
  let n = listener_emit(g_subs.key_down, k)
  let _ = drain()
  n > 0
}

///|
/// Delivers a key-up event to `@sub.on_key_up` subscriptions and calls
/// `drain()`; returns `true` iff at least one listener fired.
///
/// Same dispatch, skip-removed-listener, command execution and return-value
/// semantics as `emit_key_down`. Does not flush any `Session` itself;
/// `Session::key_up` calls it after DOM `keyup` and native key release and then
/// flushes. Main/UI thread only.
pub fn emit_key_up(k : Keyboard) -> Bool {
  let n = listener_emit(g_subs.key_up, k)
  let _ = drain()
  n > 0
}

///|
/// Delivers a pointer-move event (`m : @common.Mouse`) to `@sub.on_mouse_move`
/// subscriptions and calls `drain()`; returns `true` iff at least one listener
/// fired.
///
/// Read pointer coordinates via `m.client_pos()`, `m.offset_pos()` or
/// `m.screen_pos()` (returns `Pos` with `x`/`y` in `Double` pixels). Same
/// dispatch/drain and `n > 0` return semantics as `emit_key_down`. Does not
/// flush any `Session` itself; `Session::mouse_move` calls it after DOM
/// mouse/pointer handlers and includes its result in whether a flush is needed.
/// Main/UI thread only.
pub fn emit_mouse_move(m : Mouse) -> Bool {
  let n = listener_emit(g_subs.mouse_move, m)
  let _ = drain()
  n > 0
}

///|
/// Delivers a viewport resize of `(width, height)` (in CSS/logical pixels) to
/// `@sub.on_resize` subscriptions and calls `drain()`; returns `true` iff at
/// least one listener fired.
///
/// Wraps arguments into `Viewport { width, height }` (`width` and `height` are
/// public `Double` fields on `Viewport`). Same dispatch/drain and `n > 0`
/// return semantics as `emit_key_down`. Does not resize or repaint a session's
/// raster by itself: `Session::resize` recreates the raster first, then calls
/// `emit_resize` and flushes. Main/UI thread only.
pub fn emit_resize(width : Double, height : Double) -> Bool {
  let vp : Viewport = { width, height, }
  let n = listener_emit(g_subs.resize, vp)
  let _ = drain()
  n > 0
}

///|
/// Delivers a scroll event `s` to `@sub.on_scroll` subscriptions and calls
/// `drain()`; returns `true` iff at least one listener fired.
///
/// Read payload via `s.offset_pos()` (`Pos`), `s.width()` and `s.height()`
/// (`Double`). Meaning of fields depends on the caller: `Session::wheel`
/// constructs `Scroll` with the wheel delta `(dx, dy)` in `offset` and
/// `width = 0.0, height = 0.0`. Same dispatch/drain and `n > 0` return semantics
/// as `emit_key_down`; does not flush sessions itself (`Session::wheel` flushes
/// after calling it). Main/UI thread only.
pub fn emit_scroll(s : Scroll) -> Bool {
  let n = listener_emit(g_subs.scroll, s)
  let _ = drain()
  n > 0
}

///|
/// Delivers a visibility change (`hidden = true` means hidden, `false` means
/// visible again) to `@sub.on_visibility_change` subscriptions and calls
/// `drain()`; returns `true` iff at least one listener fired.
///
/// Same dispatch/drain and `n > 0` return semantics as `emit_key_down`.
/// `Session::set_hidden(hidden)` calls this and flushes only when the return
/// value is `true`. Main/UI thread only.
pub fn emit_visibility_change(hidden : Bool) -> Bool {
  let n = listener_emit(g_subs.visibility, hidden)
  let _ = drain()
  n > 0
}

///|
/// Delivers an animation-frame timestamp `ts` (in milliseconds, `Double`) to
/// `@sub.on_animation_frame` subscriptions, runs their commands and calls
/// `drain()`; returns `true` iff at least one listener fired.
///
/// Passes `ts` verbatim without reading or modifying the virtual clock
/// `now_ms()` (unlike global `tick(ms)`, which emits a frame at the updated
/// virtual `now_ms()` as part of the tick sequence). Returns whether any
/// listener received the frame, not whether model changed. Does not flush
/// sessions itself. Main/UI thread only.
pub fn emit_animation_frame(ts : Double) -> Bool {
  let n = listener_emit(g_subs.anim, ts)
  let _ = drain()
  n > 0
}

///|
fn init {
  init_subs_driver()
}
