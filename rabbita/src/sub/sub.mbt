// `@sub`: subscriptions (external event sources mapped to messages).
//
// Mirrors `moonbit-community/rabbita/sub` 0.18.0:
//   * `Sub` is an opaque tree of keyed `Custom(key, scope, payload, loader)`
//     entries whose payload doubles as the `update_tagger` argument;
//   * built-in subscriptions (`every`, `on_key_down`, ...) are custom entries
//     with a `BuiltinSub` payload and a loader that delegates to the driver
//     installed by the runtime (`set_builtin_driver`);
//   * `Sub::to_map` flattens the tree for subscription diffing (duplicate keys
//     stay active: first keeps its key, later ones get `"#n"` suffixes).

using @cmd {trait Scheduler}
using @cmd {type Cmd, type Emit}
using @common {type Keyboard, type Mouse, type Scroll, type Viewport}

///|
/// Scope tag on a `custom_sub` subscription, consulted only by
/// `Sub::to_map(filter_global~)` when flattening a subscription tree into a map.
///
/// Scope does not change how an already-loaded listener receives events; it
/// only controls whether the entry appears in a `to_map` result. In the `@ui`
/// runtime subscriptions are diffed from `sub.to_map(filter_global=false)`, so
/// `@ui` loads and manages both `Local` and `Global` entries.
pub(all) enum Scope {
  /// Included in `to_map` regardless of `filter_global`. Use `Local` for
  /// subscriptions owned by a particular component or state cell.
  Local
  /// Skipped by `to_map` when `filter_global=true` (and consumes no `#n` suffix
  /// slot when skipped); included when `filter_global=false`. Since `@ui` passes
  /// `filter_global=false`, `Global` subscriptions are also kept and diffed by
  /// `@ui` - `Global` matters when a custom host flattens with `filter_global=true`.
  Global
}

///|
/// A running, active subscription instance managed by the host diff loop.
///
/// Returned as `Some(running)` from a `SubLoader` function when a subscription
/// starts. The host stores it under the flattened subscription key from
/// `Sub::to_map` and uses its two public callback fields for the rest of the
/// subscription's lifetime (the `SubLoader` itself is not called again while the
/// key stays alive). Both fields are non-`priv` and can be constructed with a
/// record literal `{ unload: ..., update_tagger: ... }`.
pub(all) struct RunningSub {
  /// Removes the underlying listener/timer and releases external resources.
  ///
  /// Type: `(&Scheduler) -> Unit`. Called synchronously with the host's
  /// scheduler (in `@ui` its runtime `Scheduler` whose `add`/`queue_command`
  /// enqueue `Cmd` jobs) when the subscription key disappears from the new
  /// `to_map` map during diffing, for every still-running key when an `elmish`
  /// state cell is disposed (`Session::free` / `WindowHost::free`), and by
  /// `reset_runtime()` for live cells' running subscriptions (without
  /// detaching surviving cells' emitters). `@ui` removes keys from the cell's
  /// running map before calling `unload`, so `unload` is called once per loaded
  /// instance (still write it so repeated calls are harmless). Never emit into
  /// an already-detached state emitter - `@ui` detaches a disposed cell's
  /// emitter before unloading its keys.
  unload : (&Scheduler) -> Unit
  /// Updates stored emitter/command/payload state from a new `Error` payload.
  ///
  /// Type: `(Error) -> Unit`. Called synchronously on every subscription diff
  /// where this key is still present in the new `to_map` map - called even when
  /// the payload value did not change (the host does not compare payloads for
  /// equality), and never called after `unload`. Pattern-match `new_payload`
  /// against your expected `suberror` variant(s) and ignore unrecognized values
  /// (`_ => ()`) rather than raising. Built-in `@sub` implementations store the
  /// new emitter or `Cmd` in a `Ref` so subsequent events/ticks use the latest
  /// closure without unloading and reloading the native listener or timer.
  update_tagger : (Error) -> Unit
}

///|
/// Custom subscription loader: wraps a single function field `0` of type
/// `(Error, &Scheduler) -> RunningSub?`.
///
/// Construct with `SubLoader(fn(payload : Error, sched : &Scheduler) -> RunningSub? { ... })`.
/// Callers invoke the wrapped function as `loader(payload, sched)` (or
/// `(loader.0)(payload, sched)`).
///
/// Lifecycle and return-value semantics (as driven by `@ui` `diff_subs`):
/// - The host calls the loader **synchronously on the main thread** for a key
///   present in the new `Sub::to_map` map that was not present in the previous
///   running map, passing `(payload, scheduler)` where `payload` is the `Error`
///   value supplied to `custom_sub` and `scheduler` is the host's `&Scheduler`.
/// - Returning `Some(running)` marks the key as running and stores `running`.
///   From then on, while the key remains in `to_map`, the host calls
///   `running.update_tagger(new_payload)` on each diff and never calls this
///   loader again - even if a later `Sub` tree supplies a different `SubLoader`
///   closure for the same key. Use `update_tagger` (and a captured `Ref`) to
///   deliver new configuration; `key` is the identity that controls reloads.
/// - Returning `None` means the subscription was not started (for example an
///   unsupported payload or unavailable resource). The key is not inserted
///   into the running map, so on a later diff it is still absent from old keys
///   and the host calls `loader` again - effectively retrying load on future
///   model updates until some call returns `Some`.
/// - Loaders run after the producing model update has been applied to its cell
///   and before that update's returned `Cmd` is executed. Keep loaders
///   non-blocking: attach a listener or schedule lightweight state and return
///   `Some(running)` promptly rather than doing blocking IO on the main thread.
pub(all) struct SubLoader((Error, &Scheduler) -> RunningSub?)

///|
/// Payload carried by built-in `@sub` subscriptions as their `Error` value.
///
/// `BuiltinSub` is a `suberror`, so its variants are `Error` values and can be
/// passed directly as the `payload : Error` argument of `custom_sub` (this is
/// how `every`, `on_key_down`, and the other built-in constructors build their
/// `Sub` entries). Each variant also corresponds to the built-in subscription
/// key documented on the variant.
///
/// Why payloads carry emitters/commands rather than running them at load time:
/// a long-lived listener must be registered once and kept alive across model
/// updates. When a later model update produces a new `Emit` closure or `Cmd`,
/// diffing keeps the running listener and calls `RunningSub::update_tagger`
/// with a fresh `BuiltinSub` payload. The `@ui` built-in driver's
/// `update_tagger` matches the same variant kind and updates its stored `Ref`
/// (ignoring payloads of any other kind).
pub(all) suberror BuiltinSub {
  /// Timer payload: run `cmd` every `Int32` milliseconds (subscription key is
  /// `"every(" + ms.to_string() + ")"`, built from the `Int` argument to `every`).
  ///
  /// The built-in driver clamps non-positive `ms` to an actual interval of 1 ms
  /// (`if ms > 0 { ms } else { 1 }`), while the key string embeds the raw `ms`.
  /// `update_tagger` updates the stored `cmd` in place when the key (`ms`) is
  /// unchanged, without resetting the timer countdown phase.
  Every(Int32, Cmd)
  /// Animation-frame payload: emits virtual timestamp in milliseconds as a
  /// `Double` each animation frame (key `"on_animation_frame"`).
  ///
  /// `update_tagger` replaces the stored `Emit[Double]` on kept-key diffs.
  AnimationFrame(Emit[Double])
  /// Window key-down payload: emits `Keyboard` events on key press
  /// (key `"on_key_down"`). `update_tagger` replaces the stored `Emit[Keyboard]`.
  Keydown(Emit[Keyboard])
  /// Window key-up payload: emits `Keyboard` events on key release
  /// (key `"on_key_up"`). `update_tagger` replaces the stored `Emit[Keyboard]`.
  Keyup(Emit[Keyboard])
  /// Pointer-move payload: emits window-level `Mouse` events
  /// (key `"on_mouse_move"`). `update_tagger` replaces the stored `Emit[Mouse]`.
  MouseMove(Emit[Mouse])
  /// Viewport resize payload: emits `Viewport` size values
  /// (key `"on_resize"`). `update_tagger` replaces the stored `Emit[Viewport]`.
  Resize(Emit[Viewport])
  /// Scroll payload: emits `Scroll` values on window scroll/wheel fan-out
  /// (key `"on_scroll"`). `update_tagger` replaces the stored `Emit[Scroll]`.
  Scroll(Emit[Scroll])
  /// Visibility payload: emits `Bool` visibility flags (`true` when hidden,
  /// `false` when visible; key `"on_visibility_change"`). `update_tagger`
  /// replaces the stored `Emit[Bool]`.
  VisibilityChange(Emit[Bool])
}

///|
/// A lazy declaration of long-lived subscriptions (external event sources and
/// timers mapped into application messages/commands).
///
/// Outside package `@sub`, `Sub` is an opaque type (`type Sub` in
/// `pkg.generated.mbti`); construct values with `none`, `batch`, `custom_sub`,
/// `every`, `on_animation_frame`, `on_key_down`, `on_key_up`, `on_mouse_move`,
/// `on_resize`, `on_scroll`, or `on_visibility_change`. Building a `Sub` value
/// never starts a timer, registers a listener, or runs user callbacks - it is a
/// pure value returned by a `subscriptions(model, emit) -> Sub` function (for
/// example passed to `@ui.elmish` or `@ui.create_state` as `subscriptions~`).
///
/// How `@ui` manages `Sub` values over the model lifecycle:
/// - After initial state setup and after every `update` that changes model
///   state (`handle_state`), `@ui` calls `subscriptions(model, emit)` again and
///   flattens the result with `Sub::to_map(filter_global=false)` into
///   `Map[String, (Error, SubLoader)]`.
/// - That new map is diffed against the cell's previous `key -> RunningSub` map
///   (`diff_subs`): keys that disappeared are unloaded via `unload`, keys still
///   present keep their existing `RunningSub` and receive `update_tagger` with
///   the new payload, and brand-new keys are loaded via `loader(payload, sched)`.
/// - Because identity is the `to_map` key string, keep `key` stable for a
///   logical subscription whose behavior changes only in its `Emit`/`Cmd`
///   payload, and change the `key` when you want to tear down and recreate the
///   underlying listener/timer (for `every`, changing `ms` changes the key).
/// - When an `elmish` session is freed (`Session::free`, or `WindowHost::free`
///   which calls `session.free()`), its state cell's subscriptions are all
///   unloaded and its emitter is detached so late messages become no-ops.
/// - `@ui` keeps running subscription state (`g_subs`) and runtime queues in
///   process-global storage shared by sessions; tests isolating multiple
///   sessions can call `@ui.reset_runtime()` to unload live cells' running
///   subscriptions and clear global timers and listeners (surviving cells keep
///   their emitters and reload subscriptions on their next message).
enum Sub {
  /// Internal single subscription entry: `(key, scope, payload, loader)`.
  /// `key` is the identity string; `scope` is the `Sub::to_map` filter scope;
  /// `payload` (`Error`) is passed to `loader` and later `update_tagger`;
  /// `loader` starts the listener/timer and returns `RunningSub?`.
  Custom(String, Scope, Error, SubLoader)
  /// Internal grouping node of child subscriptions, flattened in array order
  /// by `Sub::to_map` (no deduplication at construction time).
  Batch(Array[Sub])
}

///|
/// A subscription that does nothing: `pub let none : Sub = Batch([])`.
///
/// Flattening `none.to_map(filter_global=...)` yields an empty map (`0` entries),
/// loads zero listeners/timers, and unloads any previously active subscriptions
/// of a state cell when `subscriptions` switches to `none`. Equivalent in
/// effect to `batch([])`. Construction has no side effects.
pub let none : Sub = Batch([])

///|
/// Combines multiple subscriptions into one `Sub` tree node.
///
/// Signature: `pub fn batch(xs : Array[Sub]) -> Sub`. Returns `Batch(xs)`
/// directly (even for `xs == []`, which behaves identically to `none` when
/// flattened - `Batch([])` and `Batch([])` produce empty `to_map` output).
///
/// Deduplication and key collisions - important correction to intuition:
/// `batch` itself does no key merging, and duplicate keys do **not** cause
/// later entries to overwrite earlier ones. Flattening happens in `Sub::to_map`
/// in left-to-right depth-first traversal order of nested `Batch` arrays:
/// the **first** occurrence of key `k` is stored under `k`, and each later
/// occurrence gets the smallest free suffix key `k + "#1"`, `k + "#2"`, ... so
/// **all** duplicate-key subscriptions remain active simultaneously (for
/// example two `on_key_down(...)` entries in one `batch` both fire on every
/// key event). Duplicate keys do affect `to_map` key names and therefore
/// diffing identity (e.g. removing the first `on_key_down` renumbers suffixes
/// of later ones, causing unload/reload of renumbered entries) - give
/// `custom_sub` entries distinct explicit `key` strings when you want stable
/// independent lifetimes across conditional branches.
pub fn batch(xs : Array[Sub]) -> Sub {
  Batch(xs)
}

///|
/// Creates a custom subscription entry with an explicit identity `key`.
///
/// Signature: `pub fn custom_sub(key : String, scope : Scope, payload : Error, loader : SubLoader) -> Sub`.
/// Pure construction: builds `Custom(key, scope, payload, loader)` and starts
/// nothing until a host (such as `@ui` diffing) flattens and loads it.
///
/// Parameters:
/// - `key : String`: subscription identity string used for diffing after
///   `Sub::to_map`. Entries with distinct keys are independent running
///   subscriptions. Entries with the same base key do NOT overwrite each other:
///   the first keeps `key` and later duplicates in traversal order receive
///   `"<key>#1"`, `"<key>#2"`, ... so all stay active (see `Sub::to_map`).
///   Choose a stable, descriptive key (e.g. `"websocket-prices"`): reusing a key
///   across two *different* logical subscriptions causes the host to keep the
///   original `RunningSub` and feed the new entry's `payload` to its old
///   `update_tagger` (with the new entry's `loader` ignored).
/// - `scope : Scope`: `Scope::Local` or `Scope::Global`. Controls only whether
///   `Sub::to_map(filter_global=true)` includes the entry. `@ui` calls
///   `to_map(filter_global=false)` so both scopes load and diff in `@ui`.
/// - `payload : Error`: configuration/message-tagging payload. Typed `Error`
///   so you can pass a custom `suberror` carrying your own fields (or a
///   `BuiltinSub` variant / `Failure("...")` for simple cases). Passed as the
///   first argument to `loader` when first loaded, and later passed to
///   `running.update_tagger` on every diff where `key` is kept. The `payload`
///   type being `Error` does not mean an error occurred - it is a tagged
///   extensible value slot (the pattern `BuiltinSub` itself uses).
/// - `loader : SubLoader`: wrapper around `(Error, &Scheduler) -> RunningSub?`
///   that starts the underlying external resource and returns its `RunningSub`
///   cleanup/update hooks, or `None` if not started. Called only when a key
///   enters the active map; kept keys reuse `update_tagger` and removed keys
///   call `unload`.
///
/// Lifecycle summary when `Model` changes (in `@ui` after each model update):
/// key removed -> `unload(scheduler)`; key kept -> `update_tagger(new_payload)`
/// (existing `loader` not re-run); new key -> `loader(payload, scheduler)`,
/// stored only if it returns `Some`. `diff_subs` processes old keys first
/// (unloading removed and updating kept keys in old-map iteration order) and
/// then loads brand-new keys in new-map iteration order. All run synchronously
/// on main thread before the triggering update's returned `Cmd` runs (initial
/// subscriptions load once at state-cell creation).
///
/// Example:
/// ```mbt nocheck
/// let active_count = Ref(0)
/// let loader = SubLoader(fn(payload : Error, _sched : &@cmd.Scheduler) -> RunningSub? {
///   match payload {
///     Failure(_) => {
///       active_count.val = active_count.val + 1
///       Some({
///         unload: fn(_s : &@cmd.Scheduler) {
///           active_count.val = active_count.val - 1
///         },
///         update_tagger: fn(new_payload : Error) {
///           match new_payload {
///             Failure(_) => ignore(active_count.val)
///             _ => ()
///           }
///         },
///       })
///     }
///     _ => None
///   }
/// })
/// let sub = custom_sub("example-poller", Scope::Local, Failure("initial"), loader)
/// let m = sub.to_map(filter_global=false)
/// ignore(m.length() == 1)
/// ignore(m.contains("example-poller"))
/// ```
pub fn custom_sub(
  key : String,
  scope : Scope,
  payload : Error,
  loader : SubLoader
) -> Sub {
  Custom(key, scope, payload, loader)
}

///|
/// Flattens the subscription tree into `Map[String, (Error, SubLoader)]`
/// mapping each flattened subscription key to its `(payload, loader)` pair.
///
/// Signature: `pub fn Sub::to_map(self : Self, filter_global~ : Bool) -> Map[String, (Error, SubLoader)]`.
/// `filter_global` is a labeled argument (call as `sub.to_map(filter_global=false)`).
///
/// Exact traversal and key rules (pure function - loads nothing and starts no
/// timers/listeners itself):
/// - Walks `self` in depth-first, left-to-right order over `Batch` child arrays.
/// - `Custom` entries with `scope == Global` are skipped completely when
///   `filter_global` is `true` (they do not consume `#n` suffix numbers and do
///   not appear in the result). When `filter_global` is `false`, both `Local`
///   and `Global` entries are included. `@ui` passes `filter_global=false`
///   when diffing subscriptions, so `@ui` loads both scopes.
/// - For a `Custom` key `k`: if `k` is not yet in the output map, inserts `map[k]`.
///   Otherwise finds the smallest integer `n >= 1` such that `k + "#" + n` is not
///   yet in the output map, and inserts under that `"k#n"` key. Thus duplicate
///   keys never overwrite each other - all stay present (and `@ui`'s built-in
///   listeners all receive fan-out events because each becomes its own entry).
/// - Returns fresh `Map` of `(payload, loader)` pairs; calling `to_map` twice on
///   the same `Sub` returns equal maps without side effects. The host's diff
///   loop then compares keys with its previous running map to call loaders,
///   `update_tagger`, and `unload`.
///
/// Note on `@ui` runtime: built-in subscriptions' `loader` delegates to the
/// driver installed by `set_builtin_driver` (installed automatically by `@ui`).
/// Calling `to_map` on a `Sub` outside `@ui` without a driver still builds the
/// map normally; calling its `loader` for built-in payloads then yields `None`.
///
/// Example:
/// ```mbt nocheck
/// let emit_a : @cmd.Emit[@common.Keyboard] = @cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
///   if k.key() == "s" && k.ctrl_key() {
///     @cmd.custom_cmd(fn(_sched) { () })
///   } else {
///     @cmd.none
///   }
/// })
/// let emit_b : @cmd.Emit[@common.Keyboard] = @cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
///   ignore(k.code())
///   @cmd.none
/// })
/// let extra_loader = SubLoader(fn(_p : Error, _s : &Scheduler) -> RunningSub? { None })
/// let subs = batch([
///   on_key_down(emit_a),
///   on_key_down(emit_b),
///   custom_sub("global-log", Scope::Global, Failure("cfg"), extra_loader),
/// ])
/// let full = subs.to_map(filter_global=false)
/// let filtered = subs.to_map(filter_global=true)
/// ignore(full.length() == 3)
/// ignore(full.contains("on_key_down") && full.contains("on_key_down#1"))
/// ignore(filtered.length() == 2 && !filtered.contains("global-log"))
/// ```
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
/// Installs the process-global runtime driver that loads built-in subscription
/// payloads (`BuiltinSub` variants).
///
/// Signature: `pub fn set_builtin_driver(driver : (Error, &Scheduler) -> RunningSub?) -> Unit`.
/// Driver type: `(Error, &Scheduler) -> RunningSub?` - receives
/// `(payload, scheduler)` where `payload` is the `BuiltinSub` value typed as
/// `Error` (plus `&Scheduler` from the host diff loop) and returns `Some(running)`
/// to activate or `None` to leave unloaded.
///
/// Behavior and timing:
/// - Stores `Some(driver)` in package-global `builtin_driver_ref`, overwriting
///   any previously installed driver (last call wins). Passing a driver cannot
///   pass `None` (signature takes non-optional function); calling it again
///   replaces it. Built-in `Sub` values already constructed before this call
///   still work when loaded later, because the shared built-in `SubLoader`
///   looks up `builtin_driver_ref.val` at load time rather than capturing a
///   driver when `every`/`on_key_down`/... is called.
/// - `@ui` installs its built-in driver automatically at package startup (`init`
///   in `subs_runtime.mbt` via `set_builtin_driver` and idempotent
///   `install_sub_driver()`). Normal `@ui` applications never call this.
/// - Without any installed driver, built-in subscriptions are inert:
///   `builtin_sub_loader` returns `None` for every payload, so host diff loops
///   skip storing them (and retry loading on future diffs). Custom `Sub`
///   entries created with your own `custom_sub` and custom `SubLoader` do not
///   use `builtin_driver_ref` at all - their own `loader` is always called.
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
/// Repeats `cmd` every `ms` milliseconds on the host's timer/virtual clock.
///
/// Signature: `pub fn every(ms : Int, cmd : Cmd) -> Sub` (`ms` is `Int32` in
/// `.mbti`; `Int` and `Int32` are the same 32-bit integer type). Builds
/// `custom_sub("every(" + ms.to_string() + ")", Scope::Local, Every(ms, cmd), builtin_loader)`.
///
/// Timer behavior in `@ui` (driver in `subs_runtime.mbt` + `state.mbt` `tick`):
/// - Interval: `ms` milliseconds for `ms > 0`; non-positive `ms` is clamped to
///   an actual interval of `1` ms by the driver (`if ms > 0 { ms } else { 1 }`),
///   while the key string still uses the raw `ms` (`every(0, ...)` has key
///   `"every(0)"`).
/// - First fire is after one full interval, not immediately at load: each
///   `EveryEntry` starts with `remaining = interval` and `interval` fixed at
///   load time.
/// - Firing: timer ticks decrement `remaining` by elapsed `ms` (`ms <= 0` ticks
///   do not advance timers). While `remaining <= 0`, the entry's current `Cmd`
///   is queued to fire and `interval` is added back to `remaining` - so one
///   large headless `Session::tick(1000)` with `every(100, ...)` fires that
///   command 10 times (catch-up ticks), then `drain()` runs once at end of
///   `tick`. Headless `Session::tick(ms)` then flushes/repaints.
/// - How `cmd` runs: `tick_every` calls `run_cmd(cmd)` directly for each due
///   tick. For TEA apps, pass a message-dispatching command such as
///   `emit(Tick)` / `emit.run(Msg::Tick)` (for `emit` from `@ui` state) so each
///   firing enqueues a fresh message through `update`, rather than mutating
///   model state outside `update`. Note `emit(Tick)` is evaluated once when
///   `every` is constructed and its returned `Cmd` is re-run on each tick
///   (which enqueues a fresh `handle_state` job each run in `@ui`).
/// - Clock source: headless uses the virtual clock (`Session::tick(ms)` or
///   `@ui.tick(ms)` - never OS wall time). In windows, `WindowHost` advances the
///   virtual clock on timer/event pumps by real monotonic elapsed milliseconds
///   (capped at 1000 ms per wake to avoid burst catch-up after stalls) and
///   schedules native timers from `min_every_ms()`.
/// - Diffing updates:
///   - Same `ms` (same key `"every(<ms>)"`) across updates: `update_tagger`
///     replaces stored `cmd` in place (`tagger.val = new_cmd`) and does NOT
///     reset `interval` or `remaining` countdown phase (so changing a closure
///     capturing new model state does not restart timer phase). Even the new
///     `loader` is not called on kept keys.
///   - Changed `ms`: key changes, so old timer is `unload`ed and a new timer is
///     loaded with fresh `remaining = interval`.
///
/// Example:
/// ```mbt nocheck
/// fn doc_sub_live_subs(active : Bool, emit_tick : @cmd.Emit[Double], emit_mouse : @cmd.Emit[@common.Mouse]) -> Sub {
///   if active {
///     batch([
///       every(250, @cmd.custom_cmd(fn(_sched) { () })),
///       on_animation_frame(emit_tick),
///       on_mouse_move(emit_mouse),
///       on_scroll(@cmd.Emit(fn(s : @common.Scroll) -> @cmd.Cmd {
///         let p = s.offset_pos()
///         ignore(p.x + p.y + s.width() + s.height())
///         @cmd.none
///       })),
///       on_visibility_change(@cmd.Emit(fn(hidden : Bool) -> @cmd.Cmd {
///         if hidden {
///           @cmd.none
///         } else {
///           @cmd.delay(@cmd.none, 10)
///         }
///       }))
///     ])
///   } else {
///     none
///   }
/// }
/// ```
pub fn every(ms : Int, cmd : Cmd) -> Sub {
  custom_sub("every(" + ms.to_string() + ")", Local, Every(ms, cmd), builtin_loader)
}

///|
/// Subscribes to animation-frame ticks.
///
/// Signature: `pub fn on_animation_frame(emit : Emit[Double]) -> Sub`. Key is
/// `"on_animation_frame"`, scope `Local`, payload `AnimationFrame(emit)`.
///
/// Payload and firing in `@ui`:
/// - `emit` receives a `Double` timestamp equal to the current **virtual clock**
///   time in milliseconds (`g_rt.now_ms.to_double()`), not wall-clock epoch
///   milliseconds. In headless sessions virtual time advances only through
///   `tick(ms)` / `Session::tick(ms)`; in windows virtual time advances by
///   monotonic elapsed milliseconds per pump (capped at 1000 ms per wake).
/// - `state.mbt` `tick(ms)` runs due `delay` timers, then `every` timers, then
///   calls `run_animation_frame(now_ms)` once per `tick` call (even when
///   `ms <= 0` or `ms == 0` - so `tick(0)` still emits one animation frame with
///   the unchanged timestamp), then `drain()`s all resulting jobs.
/// - For each frame, every active animation-frame listener's `emit.run(ts)`
///   command runs via `run_cmd` (`listener_emit`), then `drain()` runs. If an
///   `update` during those commands changes model state, its subscriptions are
///   diffed (`update_tagger` can swap this listener's `Emit` in place without
///   losing its place in the listener list).
/// - In native windows, having at least one active `on_animation_frame`
///   subscription (`has_animation_frame_listeners()`) makes `WindowHost`'s
///   `wake_delay()` schedule timer wakeups on a 16 ms cadence so frames keep
///   arriving continuously. Removing all animation-frame subscriptions lets an
///   otherwise idle window sleep with zero periodic timer wakeups.
/// - Use for smooth continuous animations (CSS-like transitions, canvas
///   animation loops driven by model phase). For fixed-interval logic ticks
///   prefer `every` to avoid 60 Hz updates.
pub fn on_animation_frame(emit : Emit[Double]) -> Sub {
  custom_sub("on_animation_frame", Local, AnimationFrame(emit), builtin_loader)
}

///|
/// Subscribes to window-level key-down events with a `Keyboard` payload.
///
/// Signature: `pub fn on_key_down(emit : Emit[Keyboard]) -> Sub` (`Keyboard` is
/// `@common.Keyboard`, re-exported from `rabbita/common`). Builds key
/// `"on_key_down"`, `Scope::Local`, payload `Keydown(emit)`, loaded through
/// `@sub`'s built-in driver (`@ui` installs it automatically).
///
/// `Keyboard` payload fields (read via getters on `Keyboard`):
/// - `key() -> String`: logical key. In `@ui` (`keyboard_from`) set to event
///   `text` when non-empty, otherwise `keysym` (so letters typed as `"a"` have
///   `key() == "a"` and special keys fall back to names like `"Enter"` or
///   `"Escape"`).
/// - `code() -> String`: set to `keysym` in `@ui`.
/// - `ctrl_key()`, `alt_key()`, `shift_key()`, `meta_key()` (`Bool`): modifier
///   flags decoded from `mods` bitmask (`shift` bit 1, `ctrl` bit 2, `alt`
///   bit 4, `meta` bit 8).
/// - `is_composing()`, `repeat()` (`Bool`) and `location()` (`Int32`): currently
///   populated by `@ui` as `false`, `false` and `0` (do not rely on `repeat()`
///   to detect auto-repeat in `@ui` today; debounce in your model if needed).
///
/// Dispatch order when a key arrives (both native window keys via
/// `CustomEventKind::Key` and headless `Session::key` go through `Session::key`):
/// 1. DOM `keydown` bubbling from focused node (or root element at index 1 if
///    nothing is focused) via `dispatch_from` - runs returned `Cmd`s and calls
///    `drain()` once if any `keydown` handler ran.
/// 2. Native island text-input routing / default `TextData` insertion, unless
///    suppressed by `prevent_key_default` (or post-Escape `esc_blur_key` state).
/// 3. `emit_key_down(k)`: takes a snapshot of live `on_key_down` listeners (in
///    insertion order; listeners removed during dispatch are skipped, newly
///    added listeners wait until next event), runs `run_cmd(emit.run(k))` for
///    each without draining between listeners, then calls `drain()` **once**
///    after all listeners ran. Listeners added by `update` during those drained
///    jobs do not retroactively receive the current key.
/// 4. `Session::flush()` recomputes nodes and repaints. `Session::key`'s Bool
///    return value is `true` if any DOM handler, native routing, or `on_key_down`
///    subscription handled the event.
///
/// Multiple `on_key_down` in one `batch` all stay active (`to_map` keys
/// `"on_key_down"`, `"on_key_down#1"`, ...) and **all** receive each event. On
/// model updates `subscriptions(model, emit)` typically creates fresh closures
/// capturing new model; diffing keeps the same `"on_key_down"` key and calls
/// `update_tagger` so the listener switches to the newest `Emit` in place.
///
/// CRITICAL - global shortcuts vs typing and dual delivery:
/// - `@ui` `Session::key` delivers every key to **both** DOM `on_keydown`
///   bubbling AND `on_key_down` subscriptions (`emit_key_down`). Attach a
///   hotkey to only one channel, never both, or it fires twice per press.
/// - `on_key_down` subscriptions are window-level: DOM bubbling stoppers do
///   **not** stop them. `Attrs::stop_plain_keydown()` and `stop_propagation`
///   only stop DOM `keydown` bubbling - an `@sub.on_key_down` listener still
///   receives typed letters even while the user is typing into an `<input>`.
///   Prefer `Ctrl`/`Alt`/`Meta` chords in `on_key_down` when the app has text
///   inputs, or filter typed context explicitly.
/// - For plain single-character shortcuts in DOM handlers or guarded
///   subscriptions, `@ui` exposes `@ui.is_plain_shortcut(k, key)` (prose
///   cross-reference only: checks `k.key() == key`, rejects Ctrl/Alt/Meta,
///   `repeat` and `is_composing`, allows `Shift`; match key case such as `"p"`
///   vs `"P"`). Attach the shortcut through DOM `on_keydown` with
///   `Attrs::stop_plain_keydown()` on text inputs to keep typing from
///   triggering root hotkeys.
/// - `Attrs::prevent_key_default(["Escape", "ArrowUp", ...])` on an input or
///   ancestor suppresses **only** native widget routing / default text
///   insertion in step 2 above. It never suppresses DOM `keydown` bubbling or
///   `on_key_down` subscriptions, making it useful to pair window-level
///   Escape/arrow subscriptions with inputs without double text editing
///   (`"Enter"` and `"Return"` are interchangeable in that list).
///
/// Example:
/// ```mbt nocheck
/// let triggered : Array[String] = []
/// let on_down = on_key_down(@cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
///   if k.is_composing() || k.repeat() {
///     @cmd.none
///   } else if k.ctrl_key() && k.key() == "s" {
///     @cmd.custom_cmd(fn(_sched) { triggered.push("save") })
///   } else if k.key() == "Escape" {
///     @cmd.custom_cmd(fn(_sched) { triggered.push("close") })
///   } else {
///     @cmd.none
///   }
/// }))
/// let on_up = on_key_up(@cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
///   @cmd.custom_cmd(fn(_sched) { triggered.push("up:" + k.code()) })
/// }))
/// let subs = batch([on_down, on_up])
/// ignore(subs.to_map(filter_global=false).length() == 2)
/// ```
pub fn on_key_down(emit : Emit[Keyboard]) -> Sub {
  custom_sub("on_key_down", Local, Keydown(emit), builtin_loader)
}

///|
/// Subscribes to window-level key-up (key release) events with a `Keyboard` payload.
///
/// Signature: `pub fn on_key_up(emit : Emit[Keyboard]) -> Sub`. Key `"on_key_up"`,
/// scope `Local`, payload `Keyup(emit)`, loaded via the built-in driver
/// installed by `@ui`.
///
/// Trigger order in `Session::key_up(text, keysym, mods)` (headless
/// `Session::key_up` and native window `CustomEventKind::KeyUp`, which passes
/// `session.key_up("", e.keysym, e.mods)`):
/// 1. DOM `keyup` bubbling from focused node (or root index 1 when unfocused)
///    via `dispatch_from` (running returned commands and `drain()` if any
///    `keyup` handler ran).
/// 2. Native island `st.host.key_release(keysym, mods~)` when focus is on a
///    native input island control.
/// 3. `emit_key_up(k)`: runs `run_cmd(emit.run(k))` for every active
///    `on_key_up` listener (skipping listeners removed mid-dispatch), then
///    calls `drain()` once after all listeners.
/// 4. `Session::flush()`.
///
/// Payload notes: `Keyboard` getters are the same as for `on_key_down`, but on
/// native key-up `text` is `""`, so `keyboard_from` sets `k.key()` to `keysym`
/// (`k.code()` is also `keysym`) - use `code()` (or `keysym`) for matching
/// physical key releases consistently. Modifier flags reflect `mods` at
/// release time (`ctrl` bit 2, `shift` bit 1, `alt` bit 4, `meta` bit 8);
/// `repeat()` and `is_composing()` are `false` and `location()` is `0`.
///
/// Same dual-channel rule as `on_key_down`: `Session::key_up` fires both DOM
/// `keyup` handlers and `@sub.on_key_up` subscriptions, so bind a release
/// action in only one place. Multiple `on_key_up` entries in `batch` all stay
/// active and all receive each release; `update_tagger` swaps the `Emit`
/// closure in place on model updates.
pub fn on_key_up(emit : Emit[Keyboard]) -> Sub {
  custom_sub("on_key_up", Local, Keyup(emit), builtin_loader)
}

///|
/// Subscribes to window-level pointer-move events with a `Mouse` payload.
///
/// Signature: `pub fn on_mouse_move(emit : Emit[Mouse]) -> Sub`. Key
/// `"on_mouse_move"`, scope `Local`, payload `MouseMove(emit)`.
///
/// Payload (`Mouse`, methods from `@common`):
/// - `client_pos() -> Pos`, `screen_pos() -> Pos`, `offset_pos() -> Pos` each
///   return a `Pos` with `Double` fields `x` and `y` in pixels.
/// - In `@ui`, pointer positions are built by `mouse_at(x, y)` which sets all
///   three positions (`screen`, `offset`, `client`) to the same window-local
///   `(x, y)` coordinates - read `client_pos()` for window-local coordinates.
///
/// When it fires (`Session::mouse_move(x, y)` - both headless
/// `session.mouse_move` and native `CustomEventKind::Motion`):
/// 1. Hit-testing updates hover path and fires `mouseenter`/`mouseleave`
///    boundary handlers, native island motion tracking runs and island events
///    drain, then DOM `mousemove`, `pointermove`, and `mouse_move` handlers
///    dispatch (plus pointer capture while primary button is held).
/// 2. `emit_mouse_move(m)` runs `run_cmd(emit.run(m))` for each active
///    `on_mouse_move` listener, then `drain()` once.
/// 3. `Session::mouse_move` flushes when `changed || island_touched`. Because
///    `sub_fired` (whether at least one `on_mouse_move` listener ran) is one of
///    the inputs to `changed`, having an active `on_mouse_move` subscription
///    makes every pointer move count as changed and therefore perform the
///    full `flush()` layout/repaint preparation pass - unlike pointer moves
///    with no handlers/subscriptions that leave hover unchanged, which skip
///    `flush()`. Prefer DOM element-level `on_mouse` / `mousemove` handlers on
///    a specific element when you only care about moves over that element.
///
/// Multiple `on_mouse_move` entries in `batch` all stay active via `#n`
/// suffixes and all receive each event. `update_tagger` swaps `Emit` in place
/// on model updates.
pub fn on_mouse_move(emit : Emit[Mouse]) -> Sub {
  custom_sub("on_mouse_move", Local, MouseMove(emit), builtin_loader)
}

///|
/// Subscribes to window/viewport size changes with a `Viewport` payload.
///
/// Signature: `pub fn on_resize(emit : Emit[Viewport]) -> Sub`. Key
/// `"on_resize"`, scope `Local`, payload `Resize(emit)`.
///
/// Payload `Viewport` (`@common.Viewport`, also used by `@ui`): `pub(all)`
/// struct with public `Double` fields `width` and `height` in pixels (`vp.width`,
/// `vp.height`). `emit_resize(width, height)` converts the pixel `Int32`
/// dimensions with `.to_double()` to build `Viewport`.
///
/// When it fires in `@ui` (`emit_resize` runs `emit.run(vp)` for each listener
/// via `run_cmd`, then `drain()` once):
/// - Headless `Session::resize(width, height)`: updates session size and
///   offscreen raster, calls `emit_resize`, then `session.flush()`.
/// - Native window content size changes: `Session::render_into` and
///   `Session::render_window_draw` check whether incoming `(w, h)` differs
///   from stored session `width`/`height`; when it changed they update stored
///   size and call `emit_resize(w.to_double(), h.to_double())` before running
///   `compute_and_prepare`. This emit runs inside render preparation (`draw`),
///   and `emit_resize` drains resulting command jobs synchronously there.
/// - Does **not** fire an initial notification when the listener first loads
///   (loading only registers the listener; no initial `Viewport` is emitted).
///   If your model needs initial window dimensions, seed them in the initial
///   `Model` value (or your first timer tick) rather than waiting for
///   `on_resize`.
/// - Prefer the `vp.width`/`vp.height` values passed to your callback as the
///   new size rather than querying old layout bounds from inside the handler.
///
/// Multiple `on_resize` entries all stay active; `update_tagger` updates the
/// stored `Emit` on model updates.
pub fn on_resize(emit : Emit[Viewport]) -> Sub {
  custom_sub("on_resize", Local, Resize(emit), builtin_loader)
}

///|
/// Subscribes to window scroll/wheel fan-out events with a `Scroll` payload.
///
/// Signature: `pub fn on_scroll(emit : Emit[Scroll]) -> Sub`. Key
/// `"on_scroll"`, scope `Local`, payload `Scroll(emit)`.
///
/// Payload `Scroll` (`@common.Scroll`) getters:
/// - `offset_pos() -> Pos` (`Pos` fields `x`, `y` `Double`)
/// - `width() -> Double` and `height() -> Double`
///
/// Important semantics in bui `@ui` - what is actually in that `Scroll`:
/// - `emit_scroll` in `@ui` is called from `Session::wheel(x, y, dx, dy)` (both
///   headless `Session::wheel` and native window `CustomEventKind::Wheel` via
///   `session.wheel(x, y, e.wheel_x, e.wheel_y)`).
/// - `Session::wheel` constructs `Scroll::new(offset={ x: dx, y: dy }, width=0.0,
///   height=0.0)`. So in `@ui` today `offset_pos()` carries the **wheel delta**
///   `(dx, dy)` rather than an absolute scroll position, and `width()` and
///   `height()` are `0.0` - do not read them as viewport or content extents.
/// - `Session::wheel` order: applies container/island wheel scrolling, runs
///   DOM `scroll` and `wheel` element handlers (`dispatch`), then calls
///   `emit_scroll(s)` (`run_cmd` per listener + `drain()`), then `flush()`.
///   `Session::wheel` returns `true` if any of those handlers/subscriptions
///   handled it or any scroll offset changed or native widget handled it.
/// - Programmatic scrolling (`Session::scroll_to` and similar setters) does
///   not call `emit_scroll` in current `@ui`, so `on_scroll` observes wheel
///   input events rather than all programmatic scroll-position changes. Use
///   element-level DOM `scroll` handlers or read layout scroll offsets if you
///   need programmatic scroll positions.
///
/// Multiple `on_scroll` entries in `batch` all stay active; `update_tagger`
/// updates the stored `Emit` on model updates.
pub fn on_scroll(emit : Emit[Scroll]) -> Sub {
  custom_sub("on_scroll", Local, Scroll(emit), builtin_loader)
}

///|
/// Subscribes to visibility change events (`Bool` payload: `true` = hidden,
/// `false` = visible).
///
/// Signature: `pub fn on_visibility_change(emit : Emit[Bool]) -> Sub`. Key
/// `"on_visibility_change"`, scope `Local`, payload `VisibilityChange(emit)`.
///
/// Payload convention: `emit` receives `true` when the window becomes hidden
/// and `false` when it becomes visible again (note the polarity is *hidden*,
/// so invert the boolean if your model stores `visible`).
///
/// How `@ui` drives it today:
/// - `emit_visibility_change(hidden)` runs `run_cmd(emit.run(hidden))` for each
///   active listener and then `drain()` once; it returns whether at least one
///   listener fired.
/// - The caller in `@ui` is `Session::set_hidden(hidden)` (headless/test
///   visibility control; native code can also call `session.set_hidden` on a
///   window's borrowed session). `set_hidden` calls `emit_visibility_change`
///   unconditionally - it does not track previous `hidden` state, so calling
///   `set_hidden(true)` twice emits `true` twice. It flushes the session when
///   at least one listener fired.
/// - Native OS minimize/hide/show window callbacks are **not** currently wired
///   to `emit_visibility_change` in `@ui` (`WindowHost` callbacks in
///   `window_host.mbt` wire `on_timer` and `on_close`, and custom `event`
///   handles pointer/key/wheel kinds). Do not assume OS-level window minimize
///   automatically emits `false`/`true` on this subscription without driving
///   `set_hidden` or verifying on your target platform. If you need OS-level
///   background throttling in `@async_window` apps, pair coroutine timers with
///   your own explicit pause/resume signals instead.
///
/// Multiple `on_visibility_change` entries all stay active; `update_tagger`
/// swaps `Emit` on model updates.
pub fn on_visibility_change(emit : Emit[Bool]) -> Sub {
  custom_sub("on_visibility_change", Local, VisibilityChange(emit), builtin_loader)
}
