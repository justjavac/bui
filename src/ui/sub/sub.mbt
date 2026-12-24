// `@sub`: subscriptions (external event sources mapped to messages).
//
// Mirrors `moonbit-community/rabbita/sub` 0.18.0:
//   * `Sub` is an opaque tree of keyed `Custom(key, scope, payload, loader)`
//     entries whose payload doubles as the `update_tagger` argument;
//   * built-in subscriptions (`every`, `on_key_down`, ...) are custom entries
//     with a `BuiltinSub` payload and a loader that delegates to the driver
//     installed by the runtime (`set_builtin_driver`);
//   * `Sub::to_map` flattens the tree for subscription diffing (later entries
//     with the same key win).

using @cmd {trait Scheduler}
using @cmd {type Cmd, type Emit}
using @common {type Keyboard, type Mouse, type Scroll, type Viewport}

///|
/// Scope of a subscription key when flattening with `Sub::to_map`.
pub(all) enum Scope {
  /// Included in `to_map` regardless of `filter_global`.
  Local
  /// Skipped by `to_map` when `filter_global=true`.
  Global
}

///|
/// A long-lived subscription managed by the runtime.
pub(all) struct RunningSub {
  /// Removes the underlying listener/timer; called during subscription diffing
  /// when the subscription key disappears from the new subscription map.
  unload : (&Scheduler) -> Unit
  /// Updates the stored emitter/command from a new payload when a subscription
  /// with the same key remains present across diffing.
  update_tagger : (Error) -> Unit
}

///|
/// Custom subscriptions loader.
pub(all) struct SubLoader((Error, &Scheduler) -> RunningSub?)

///|
/// Payload of the built-in subscriptions. The runtime's driver matches on it
/// and returns closures that update their stored emitter/command when
/// `update_tagger` is called with a new payload of the same kind.
pub(all) suberror BuiltinSub {
  /// Repeats `cmd` every `Int32` milliseconds (built-in key `"every(<ms>)"`).
  Every(Int32, Cmd)
  /// Emits the virtual timestamp in milliseconds each animation frame.
  AnimationFrame(Emit[Double])
  /// Emits window-level key-down `Keyboard` events.
  Keydown(Emit[Keyboard])
  /// Emits window-level key-up `Keyboard` events.
  Keyup(Emit[Keyboard])
  /// Emits window-level pointer-move `Mouse` events.
  MouseMove(Emit[Mouse])
  /// Emits viewport size changes as `Viewport` values.
  Resize(Emit[Viewport])
  /// Emits window scroll events as `Scroll` values.
  Scroll(Emit[Scroll])
  /// Emits visibility changes (`true` when hidden, `false` when visible).
  VisibilityChange(Emit[Bool])
}

///|
enum Sub {
  Custom(String, Scope, Error, SubLoader)
  Batch(Array[Sub])
}

///|
/// A subscription that does nothing.
pub let none : Sub = Batch([])

///|
/// Combine multiple subscriptions into one. If multiple subscriptions use the
/// same key, the later one wins.
pub fn batch(xs : Array[Sub]) -> Sub {
  Batch(xs)
}

///|
/// Create a custom subscription.
pub fn custom_sub(
  key : String,
  scope : Scope,
  payload : Error,
  loader : SubLoader
) -> Sub {
  Custom(key, scope, payload, loader)
}

///|
/// Flattens the subscription tree into `key -> (payload, loader)`
/// (runtime-facing). With `filter_global`, `Global` subscriptions are skipped
/// (the desktop `@ui` runtime passes `filter_global=false` and loads both
/// scopes). When a single `Sub` tree repeats the same key (e.g. two
/// `on_key_down` entries in `batch`), later duplicates receive deterministic
/// `#1`, `#2`, ... suffixes in traversal order so all of them stay active.
pub fn Sub::to_map(
  self : Self,
  filter_global~ : Bool
) -> Map[String, (Error, SubLoader)] {
  let map : Map[String, (Error, SubLoader)] = Map([])
  fn go(s : Sub) {
    match s {
      Custom(_, Global, _, _) if filter_global => ()
      Custom(k, _, payload, loader) =>
        if !map.contains(k) {
          map[k] = (payload, loader)
        } else {
          let mut n = 1
          while map.contains(k + "#" + n.to_string()) {
            n = n + 1
          }
          map[k + "#" + n.to_string()] = (payload, loader)
        }
      Batch(xs) =>
        for i = 0; i < xs.length(); i = i + 1 {
          go(xs[i])
        }
    }
  }
  go(self)
  map
}

///|
let builtin_driver_ref : Ref[(((Error, &Scheduler) -> RunningSub?)?)] = Ref(None)

///|
/// Installs the runtime driver that loads built-in subscriptions (called by
/// `@ui` at startup). Without a driver built-in subscriptions are inert.
pub fn set_builtin_driver(driver : (Error, &Scheduler) -> RunningSub?) -> Unit {
  builtin_driver_ref.val = Some(driver)
}

///|
fn builtin_sub_loader(payload : Error, scheduler : &Scheduler) -> RunningSub? {
  match builtin_driver_ref.val {
    Some(driver) => driver(payload, scheduler)
    None => None
  }
}

///|
let builtin_loader : SubLoader = SubLoader(builtin_sub_loader)

///|
/// Repeatedly enqueue `cmd` every `ms` milliseconds (virtual clock in headless
/// sessions).
pub fn every(ms : Int, cmd : Cmd) -> Sub {
  custom_sub("every(" + ms.to_string() + ")", Local, Every(ms, cmd), builtin_loader)
}

///|
/// Subscribe to animation-frame ticks (the handler receives the timestamp in
/// milliseconds on the virtual clock).
pub fn on_animation_frame(emit : Emit[Double]) -> Sub {
  custom_sub("on_animation_frame", Local, AnimationFrame(emit), builtin_loader)
}

///|
/// Subscribe to window-level key-down events.
pub fn on_key_down(emit : Emit[Keyboard]) -> Sub {
  custom_sub("on_key_down", Local, Keydown(emit), builtin_loader)
}

///|
/// Subscribe to window-level key-up events.
pub fn on_key_up(emit : Emit[Keyboard]) -> Sub {
  custom_sub("on_key_up", Local, Keyup(emit), builtin_loader)
}

///|
/// Subscribe to window-level pointer moves.
pub fn on_mouse_move(emit : Emit[Mouse]) -> Sub {
  custom_sub("on_mouse_move", Local, MouseMove(emit), builtin_loader)
}

///|
/// Subscribe to window resize events (the handler receives the viewport size).
pub fn on_resize(emit : Emit[Viewport]) -> Sub {
  custom_sub("on_resize", Local, Resize(emit), builtin_loader)
}

///|
/// Subscribe to window scroll events.
pub fn on_scroll(emit : Emit[Scroll]) -> Sub {
  custom_sub("on_scroll", Local, Scroll(emit), builtin_loader)
}

///|
/// Subscribe to visibility changes (`true` when the window becomes hidden,
/// `false` when it becomes visible again).
pub fn on_visibility_change(emit : Emit[Bool]) -> Sub {
  custom_sub("on_visibility_change", Local, VisibilityChange(emit), builtin_loader)
}
