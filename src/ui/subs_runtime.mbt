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
/// Installs the built-in subscription driver (idempotent; also called from
/// the package initializer).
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
/// Delivers a key-down event to `on_key_down` subscriptions and drains.
pub fn emit_key_down(k : Keyboard) -> Bool {
  let n = listener_emit(g_subs.key_down, k)
  let _ = drain()
  n > 0
}

///|
/// Delivers a key-up event to `on_key_up` subscriptions and drains.
pub fn emit_key_up(k : Keyboard) -> Bool {
  let n = listener_emit(g_subs.key_up, k)
  let _ = drain()
  n > 0
}

///|
/// Delivers a pointer-move event to `on_mouse_move` subscriptions and drains.
pub fn emit_mouse_move(m : Mouse) -> Bool {
  let n = listener_emit(g_subs.mouse_move, m)
  let _ = drain()
  n > 0
}

///|
/// Delivers a resize event to `on_resize` subscriptions and drains.
pub fn emit_resize(width : Double, height : Double) -> Bool {
  let vp : Viewport = { width, height, }
  let n = listener_emit(g_subs.resize, vp)
  let _ = drain()
  n > 0
}

///|
/// Delivers a scroll event to `on_scroll` subscriptions and drains.
pub fn emit_scroll(s : Scroll) -> Bool {
  let n = listener_emit(g_subs.scroll, s)
  let _ = drain()
  n > 0
}

///|
/// Delivers a visibility change (`true` = hidden) to `on_visibility_change`
/// subscriptions and drains.
pub fn emit_visibility_change(hidden : Bool) -> Bool {
  let n = listener_emit(g_subs.visibility, hidden)
  let _ = drain()
  n > 0
}

///|
/// Delivers an animation-frame timestamp to `on_animation_frame`
/// subscriptions and drains.
pub fn emit_animation_frame(ts : Double) -> Bool {
  let n = listener_emit(g_subs.anim, ts)
  let _ = drain()
  n > 0
}

///|
fn init {
  init_subs_driver()
}
