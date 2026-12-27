// Hand-written animation bindings that need callbacks or flat struct arrays:
// BK_tween, BK_timeline_call, BK_anim_set_clock, BK_anim_set_wake and the
// BKStagger string fields.

///|
#borrow(node, tracks, values, times, eases, current, rel, vars)
extern "c" fn mbx_tween_node_ffi(
  node : Node,
  tracks : FixedArray[Track],
  values : FixedArray[Float],
  times : FixedArray[Float],
  eases : FixedArray[Ease],
  current : FixedArray[Int],
  rel : FixedArray[Int],
  has_eases : Int,
  has_current : Int,
  has_rel : Int,
  vars : MotionVars,
  token : UInt64
) -> Motion = "mbx_tween_node"

///|
#borrow(node, tracks, values, times, eases, current, rel, vars, track_flags)
extern "c" fn mbx_tween_node_ex_ffi(
  node : Node,
  tracks : FixedArray[Track],
  values : FixedArray[Float],
  times : FixedArray[Float],
  eases : FixedArray[Ease],
  current : FixedArray[Int],
  rel : FixedArray[Int],
  has_eases : Int,
  has_current : Int,
  has_rel : Int,
  vars : MotionVars,
  token : UInt64,
  track_flags : FixedArray[Int]
) -> Motion = "mbx_tween_node_ex"

///|
#borrow(vars)
extern "c" fn mbx_timeline_ffi(vars : MotionVars, token : UInt64) -> Motion = "mbx_timeline"

///|
#borrow(tl, position)
extern "c" fn mbx_timeline_call_ffi(tl : Motion, token : UInt64, position : String) -> Double = "mbx_timeline_call"

///|
extern "c" fn mbx_anim_set_clock_ffi(token : UInt64) -> Unit = "mbx_anim_set_clock"

///|
extern "c" fn mbx_anim_set_wake_ffi(token : UInt64) -> Unit = "mbx_anim_set_wake"

///|
extern "c" fn mbx_motion_borrow_raw_ffi(raw : UInt64) -> Motion = "mbx_motion_borrow_raw"

///|
extern "c" fn reg_motion_on(f : FuncRef[(UInt64, UInt64, Int) -> Unit]) -> Unit = "mb_register_motion_on"

///|
extern "c" fn reg_motion_free(f : FuncRef[(UInt64) -> Unit]) -> Unit = "mb_register_motion_free"

///|
extern "c" fn reg_anim_clock(f : FuncRef[() -> Double]) -> Unit = "mb_register_anim_clock"

///|
extern "c" fn reg_anim_wake(f : FuncRef[() -> Unit]) -> Unit = "mb_register_anim_wake"

///|
let motion_cb_registry : Map[UInt64, (Motion, Int) -> Unit] = Map([])

///|
let next_motion_token : Ref[UInt64] = Ref(1UL)

///|
let anim_tramps_ready : Ref[Bool] = Ref(false)

///|
let anim_clock_cb : Ref[(() -> Double)?] = Ref(None)

///|
let anim_wake_cb : Ref[(() -> Unit)?] = Ref(None)

///|
fn motion_on_tramp(token : UInt64, motion_raw : UInt64, event : Int) -> Unit {
  match motion_cb_registry.get(token) {
    Some(f) => f(mbx_motion_borrow_raw_ffi(motion_raw), event)
    None => ()
  }
}

///|
fn motion_free_tramp(token : UInt64) -> Unit {
  motion_cb_registry.remove(token)
}

///|
fn anim_clock_tramp() -> Double {
  match anim_clock_cb.val {
    Some(f) => f()
    None => 0.0
  }
}

///|
fn anim_wake_tramp() -> Unit {
  match anim_wake_cb.val {
    Some(f) => f()
    None => ()
  }
}

///|
fn anim_ensure_tramps() -> Unit {
  if anim_tramps_ready.val {
    return
  }
  anim_tramps_ready.val = true
  reg_motion_on(fn(token, raw, ev) { motion_on_tramp(token, raw, ev) })
  reg_motion_free(fn(token) { motion_free_tramp(token) })
  reg_anim_clock(fn() { anim_clock_tramp() })
  reg_anim_wake(fn() { anim_wake_tramp() })
}

///|
fn motion_token_of(cb : ((Motion, Int) -> Unit)?) -> UInt64 {
  match cb {
    Some(f) => {
      let t = next_motion_token.val
      next_motion_token.val = t + 1UL
      motion_cb_registry[t] = f
      t
    }
    None => 0UL
  }
}

///|
/// Creates a tween on kit node `node` (`BK_anim_node` target) from flat track
/// arrays, returning an owned `Motion?` (`None` on invalid input).
///
/// Track fields (`Track` handles in `tracks`): `prop` is a property id from
/// `anim_prop(name)` or `BK_PROP_*` (`BK_anim_node` resolves it via
/// `anim_prop_name(prop)` as a `BK_get_num`/`BK_set_num` key, with
/// `BK_PROP_BACKGROUND_COLOR` mapped to `"bg"`; color props `BK_PROP_COLOR` /
/// `BK_PROP_BACKGROUND_COLOR` read/write 4 floats via `BK_get_color`/`BK_set_color`).
/// `n` is numbers per value (`1..4`: `1` numeric key, `4` color; values outside
/// `1..4` are rejected). `nkeys` is the given key count (`>= 1`): `nkeys = 1`
/// with `from == 0` is a gsap "to" tween (from current value to the single
/// value), `from != 0` is a gsap "from" tween (from the given value(s) back to
/// current value), and `nkeys >= 2` with `from == 0` is a keyframe sequence.
/// `unit` is a `BK_UNIT_*` tag (`BK_UNIT_NONE` for plain kit numbers; kit node
/// writes ignore `unit`). Check `anim_node_has(node, prop, n)` to test support.
///
/// Flat packing (all cursors start at `0`; extra trailing elements are ignored):
/// - `values` (`FixedArray[Float]`): every track contributes `nkeys * n`
///   numbers in order, unconditionally. Too-short `values` or any non-finite
///   (`NaN`/infinity) value fails and returns `None`.
/// - `times` (`FixedArray[Float]`): every track contributes `nkeys` key times
///   (`0..1` fractions of duration), unconditionally. Note C only USES `times`
///   when `from == 0` and internal key count equals `nkeys` (`from == 0 &&
///   nkeys >= 2`); for `nkeys == 1` or `from != 0` C uses evenly spaced timing
///   even though the entries are still consumed here. Too-short `times` fails.
/// - `eases` (`FixedArray[Ease]`): when `has_eases != 0` (any nonzero `Int`
///   counts as true), supplies `nkeys - 1` segment eases per track with
///   `nkeys > 1` (all tracks here; per-track selection in `tween_node_ex`).
///   Shortfall returns `None`. C also ignores segment eases unless
///   `from == 0 && nkeys >= 2`; otherwise `vars`'s motion `ease` is used.
/// - `current` / `rel` (`FixedArray[Int]`): when `has_current` / `has_rel` is
///   nonzero, supplies `nkeys` flags per track (`current` normalized to `0`/`1`,
///   `rel` cast to `int8_t` `+1`/`-1` relative to start). `current[i] = 1`
///   replaces key `i`'s value with the target's current value at tween start.
///   QUIRK: if the remaining `current`/`rel` elements do not cover `nkeys` at a
///   flagged track, C does NOT fail — it passes NULL for that track and does
///   NOT advance that cursor (misaligning later tracks' flags), so size
///   `current`/`rel` to match all flagged tracks.
///
/// `vars` is a required live `MotionVars` handle. This wrapper MUTATES the
/// caller's `vars` C struct in place, overwriting `on`, `data` and `free_data`
/// before `BK_tween` copies `vars`. `motion_vars_default()` gives `duration`
/// `0.5` s, `time_scale` `1`, ease `power1.out`, and `events` mask `0`: set
/// `vars.set_events(mask)` with a `BK_EV_MOTION_*` bitmask or `on` never fires.
/// `duration`/`repeat_delay` are seconds (negative clamped to `0`), `delay`
/// seconds (negative starts partway), `repeat` `< 0` forever; springs/inertia
/// (`kind != BK_MOTION_TWEEN_KIND`) compute their own duration.
///
/// Lifetime and events (UI-thread API): the motion starts on the global root
/// timeline unless `vars.get_paused() != 0` (or later placed into a timeline
/// with `timeline_add`). The root timeline retains its own C reference while
/// the motion is placed, in addition to the box's owned reference. Releasing
/// the box (`motion_release` or GC finalizer, `is_owned()` true) drops only
/// the box's reference — a running tween keeps playing until it finishes.
/// Call `motion_kill(m)` (permanently kills and detaches from timeline) then
/// `motion_release(m)` to destroy a running tween immediately. Target `node`
/// is NOT retained by `BK_anim_node`; `BK_node_free(node)` stops its motions.
///
/// `on` receives `(m_cb, event)` where `m_cb` is a fresh BORROWED `Motion`
/// (`is_owned()` false; `motion_release` on it is a no-op — use
/// `motion_retain_new_box(m_cb)` to keep an owned reference past the callback)
/// and `event` is ONE `BK_EV_MOTION_*` constant (`BK_EV_MOTION_START` etc.,
/// filtered by `vars.events`), not an OR'd bitmask. `on` can fire synchronously
/// inside `tween_node` when `vars.get_immediate() != 0` or duration is `0`.
/// The closure is held in `motion_cb_registry` by a fresh counter token and
/// removed automatically when C runs `free_data` (on `motion_free` or on
/// `BK_tween` failure). Returns `None` (with callback entry already removed)
/// for null/freed `node`/`vars`, `tracks.length()` outside `1..256`, empty
/// `values`/`times`, bad track `n`/`nkeys` (`nkeys > 65536` also rejected by C),
/// short `values`/`times`/`eases`, non-finite values, or when `BK_anim_available()`
/// is `0` (no `anim` feature). `on = None` passes no C listener (`token = 0`).
///
/// C: `BKMotion * BK_tween(const BKAnimClass * cls, void * obj, const BKTrack * tracks, int ntracks, const BKMotionVars * vars)`
///
/// Example:
/// ```mbt nocheck
/// let target = node_new("slider").unwrap()
/// let _ = set_num(target, "value", 0.0)
/// let t = Track::new()
/// t.set_prop(BK_PROP_VALUE)
/// t.set_n(1)
/// t.set_nkeys(1)
/// t.set_unit(BK_UNIT_NONE)
/// let tracks : FixedArray[Track] = [t]
/// let values : FixedArray[Float] = [1.0]
/// let times : FixedArray[Float] = [0.0]
/// let eases : FixedArray[Ease] = []
/// let current : FixedArray[Int] = []
/// let rel : FixedArray[Int] = []
/// let vars = motion_vars_default()
/// vars.set_duration(0.4)
/// vars.set_events(BK_EV_MOTION_COMPLETE)
/// let seen : Array[Int] = []
/// match tween_node(
///   target, tracks, values, times, eases, current, rel,
///   0, 0, 0, vars,
///   Some(fn(_m : Motion, ev : Int) { seen.push(ev) }),
/// ) {
///   Some(m) => {
///     motion_kill(m)
///     motion_release(m)
///   }
///   None => ()
/// }
/// node_free(target)
/// ```
pub fn tween_node(
  node : Node,
  tracks : FixedArray[Track],
  values : FixedArray[Float],
  times : FixedArray[Float],
  eases : FixedArray[Ease],
  current : FixedArray[Int],
  rel : FixedArray[Int],
  has_eases : Int,
  has_current : Int,
  has_rel : Int,
  vars : MotionVars,
  on : ((Motion, Int) -> Unit)?
) -> Motion? {
  tween_node_impl(
    node, tracks, values, times, eases, current, rel, has_eases, has_current, has_rel, vars, on,
    None,
  )
}

///|
/// Variant of `tween_node` adding per-track opt-in flags `track_flags` for
/// `eases`/`current`/`rel`, so tracks without a bit keep C's `NULL` defaults.
///
/// `track_flags.length()` must be `>= tracks.length()` (otherwise returns
/// `None` immediately in MoonBit before touching `vars` or registering any
/// callback token; C also checks and cleans up its token). Use `0..7` per
/// entry: bit `1` (`1`) = `eases` supplied, bit `2` (`2`) = `current` supplied,
/// bit `4` (`4`) = `rel` supplied; higher bits are ignored by C. A track's
/// optional array is used only when BOTH its global `has_*` argument is
/// nonzero AND its per-track bit is set (`eases` additionally requires
/// `nkeys > 1`). Tracks without the bit get `NULL` for that C field so
/// `BK_tween` applies defaults (motion `vars.ease`, non-relative values, etc.).
///
/// Only `eases`/`current`/`rel` packing and cursors follow `track_flags`:
/// `values` and `times` are ALWAYS packed for every track in `tracks` order
/// regardless of flags (and must be large enough for all tracks). `eases`
/// advances by `nkeys - 1` only for tracks where bit `1` and `has_eases` apply;
/// `current`/`rel` advance by `nkeys` only for tracks where bit `2`/`4` and
/// `has_*` apply AND enough elements remain (same silent-cursor quirk on
/// shortfall as `tween_node`). Track validation, `vars` mutation (`on`/`data`/
/// `free_data` overwritten in place), owned `Motion?` return, borrowed callback
/// `Motion` (`is_owned()` false), `vars.events` mask (`0` default in
/// `motion_vars_default()`), global root timeline retention and automatic
/// `free_data` registry cleanup all match `tween_node`. Returns `None` on any
/// `tween_node` validation failure (and frees any registered callback token).
///
/// Example:
/// ```mbt nocheck
/// let target = node_new("slider").unwrap()
/// let t0 = Track::new()
/// t0.set_prop(BK_PROP_VALUE)
/// t0.set_n(1)
/// t0.set_nkeys(2)
/// let t1 = Track::new()
/// t1.set_prop(anim_prop("opacity"))
/// t1.set_n(1)
/// t1.set_nkeys(1)
/// let tracks : FixedArray[Track] = [t0, t1]
/// let values : FixedArray[Float] = [0.0, 1.0, 0.5]
/// let times : FixedArray[Float] = [0.0, 1.0, 0.0]
/// let ease = Ease::new()
/// let _ = ease_parse("linear", ease)
/// let eases : FixedArray[Ease] = [ease]
/// let current : FixedArray[Int] = []
/// let rel : FixedArray[Int] = []
/// let track_flags : FixedArray[Int] = [1, 0]
/// let vars = motion_vars_default()
/// let m = tween_node_ex(
///   target, tracks, values, times, eases, current, rel,
///   1, 0, 0, vars, None, track_flags,
/// )
/// match m {
///   Some(mo) => {
///     motion_kill(mo)
///     motion_release(mo)
///   }
///   None => ()
/// }
/// node_free(target)
/// ```
pub fn tween_node_ex(
  node : Node,
  tracks : FixedArray[Track],
  values : FixedArray[Float],
  times : FixedArray[Float],
  eases : FixedArray[Ease],
  current : FixedArray[Int],
  rel : FixedArray[Int],
  has_eases : Int,
  has_current : Int,
  has_rel : Int,
  vars : MotionVars,
  on : ((Motion, Int) -> Unit)?,
  track_flags : FixedArray[Int]
) -> Motion? {
  if track_flags.length() < tracks.length() {
    return None
  }
  tween_node_impl(
    node, tracks, values, times, eases, current, rel, has_eases, has_current, has_rel, vars, on,
    Some(track_flags),
  )
}

///|
fn tween_node_impl(
  node : Node,
  tracks : FixedArray[Track],
  values : FixedArray[Float],
  times : FixedArray[Float],
  eases : FixedArray[Ease],
  current : FixedArray[Int],
  rel : FixedArray[Int],
  has_eases : Int,
  has_current : Int,
  has_rel : Int,
  vars : MotionVars,
  on : ((Motion, Int) -> Unit)?,
  flags : FixedArray[Int]?,
) -> Motion? {
  anim_ensure_tramps()
  let token = motion_token_of(on)
  match flags {
    Some(tf) =>
      motion_opt(
        mbx_tween_node_ex_ffi(
          node, tracks, values, times, eases, current, rel, has_eases, has_current, has_rel, vars,
          token, tf,
        ),
      )
    None =>
      motion_opt(
        mbx_tween_node_ffi(
          node, tracks, values, times, eases, current, rel, has_eases, has_current, has_rel, vars,
          token,
        ),
      )
  }
}

///|
#borrow(m)
extern "c" fn mbx_motion_retain_new_box_ffi(m : Motion) -> Motion = "mbx_motion_retain_new_box"

///|
/// Retains one extra C reference on `m`'s `BKMotion` and returns a NEW,
/// independent owned `Motion?` box wrapping that extra reference (`None` when
/// `m` is null or already released/freed).
///
/// Works on both owned and borrowed `m` handles (including a borrowed `Motion`
/// received inside an `on` callback — this is the intended way to keep a motion
/// reference after the callback returns). C calls `BK_motion_retain` once and
/// wraps it in a fresh `mb_motion_box(m, 1)` (`is_owned()` is `true`). The
/// returned box and `m` each own exactly one C reference and are released
/// independently by `motion_release` or their GC box finalizers; releasing
/// `m` never invalidates the returned box and GC-collecting either box still
/// releases its own C reference (no leaked `retain`, unlike calling raw
/// `motion_retain` and forgetting `motion_release`). Note `motion_retain_new_box`
/// on an already-`motion_release`d box returns `None` because `b->ptr` is NULL.
pub fn motion_retain_new_box(m : Motion) -> Motion? {
  motion_opt(mbx_motion_retain_new_box_ffi(m))
}

///|
/// Creates a new empty timeline `Motion` (`BK_timeline`) with an optional
/// motion event listener `on`, returning an owned `Motion?` (`None` on failure).
///
/// Time values on a timeline (`duration`, child positions, etc.) are in
/// seconds. A timeline starts empty (`duration` `0`, placed on the global root
/// timeline at `root_time + vars.delay` unless paused — `vars.delay` here is
/// passed through `sane_time` so negative delay clamps to `0`, unlike tweens).
/// Populate it with `timeline_add(tl, child, position)` (which repositions
/// `child` out of the global root timeline into `tl` and retains it) and/or
/// `timeline_label` / `timeline_call`.
///
/// Like `tween_node`, this wrapper MUTATES the caller's `vars` C struct in
/// place (`on`, `data`, `free_data` slots overwritten before `BK_timeline`
/// copies `vars`), and `motion_vars_default()` has `events = 0` so set
/// `vars.set_events(mask)` or `on` is filtered out completely. `on` receives
/// a borrowed `Motion` (`is_owned()` false; do not release — use
/// `motion_retain_new_box` to retain an owned box) and a single `BK_EV_MOTION_*`
/// event value (e.g. `BK_EV_MOTION_UPDATE` / `BK_EV_MOTION_COMPLETE` when `tl`
/// itself ticks/completes), held in `motion_cb_registry` until C calls
/// `free_data` when the timeline motion is finally freed.
///
/// Ownership: returned `Motion?` is owned (`is_owned()` true; `motion_release`
/// or box GC finalizer releases its C ref). The global root timeline also
/// holds a ref while `tl` is placed in it — call `motion_kill(tl)` before
/// `motion_release(tl)` to detach and recursively kill children immediately
/// (`motion_free` also releases remaining children's timeline holds and their
/// `free_data` hooks run, cleaning call/tween registry tokens). `on = None`
/// installs no C listener and no registry token (`token = 0`). Returns `None`
/// if `vars` is null/freed (see note below) or C returns NULL (e.g. `anim`
/// feature disabled — `anim_off.c` `BK_timeline` calls `free_data` so token is
/// freed there). Note a C shim quirk: if `vars` handle is null/freed
/// (`mb_MotionVars_ptr` NULL) `mbx_timeline` returns NULL WITHOUT calling
/// `free_data`, leaving a non-`None` `on` closure entry stranded in
/// `motion_cb_registry` — always pass a live `vars` handle. UI thread only.
///
/// C: `BKMotion * BK_timeline(const BKMotionVars * vars)`
pub fn timeline_with_events(
  vars : MotionVars,
  on : ((Motion, Int) -> Unit)?
) -> Motion? {
  anim_ensure_tramps()
  let token = motion_token_of(on)
  motion_opt(mbx_timeline_ffi(vars, token))
}

///|
/// Places a callback at `position` on timeline `tl` (GSAP's `timeline.call`),
/// returning the absolute time in seconds it was placed at, or an error code.
///
/// Return `Double` values (all in seconds, clamped to `[0, 1e9]` by C
/// `sane_time` on the success path):
/// - `>= 0.0`: the absolute timeline time where the call was placed (`0.0` is
///   a valid placement at time `0`, and also a failure code — see below).
/// - `-1.0`: `position` string is malformed/unsupported or names an unknown
///   label with invalid label characters. (Nothing is placed and the callback
///   token is freed via C `free_data`.)
/// - `0.0` also means placement failed when `tl` handle is null/already freed
///   (`mbx_timeline_call` returns `0.0` and frees token), `tl` is not a timeline
///   (`tl->timeline` false), or `tl` was already killed (`BK_timeline_add`
///   returns `0.0` for those before checking position), or the `anim` feature
///   is disabled (`anim_off.c` returns `0.0` and calls `free_data`).
///
/// `position` syntax (`position()` in `motion.c`, GSAP rules): `""` = timeline
/// end (`tl->dur`); `"1.5"` = absolute seconds; `"50%"` = percentage of current
/// timeline duration; `"+=0.5"` / `"-=0.5"` = offset relative to timeline end
/// (`+=` adds, `-=` subtracts — offsets after labels/`+=` can also use `%`,
/// which is a percentage of the last added child's duration); `"<"` = start of
/// last added child (`tl->recent`, or timeline end if none), `">"` = end of
/// last added child, with optional bare or signed offsets `"<0.2"`, `">-0.1"`,
/// `"<+=0.2%"`; `"label"`, `"label+=1"`, `"label-=0.5"` = at a label plus offset.
/// A missing label with a VALID name (starts with ASCII letter or `_`, followed
/// by letters/digits/`_`/`.`/`-`, total name length `< 64` bytes) is CREATED at
/// the timeline end and placement succeeds there — only invalid label syntax
/// (or malformed offsets) returns `-1.0`, contrary to older header wording.
///
/// Callback and lifetime: C creates an internal call-child `BKMotion` (`c`)
/// and `tl` holds a reference to it. During `render_child` C holds an extra
/// `BK_motion_retain(c)` across `cb` so `c` stays alive even if `cb` kills or
/// detaches it. `cb` is invoked when `tl`'s rendered playhead `it` crosses the
/// placed time `at` in EITHER direction (`(prev_it < at && it >= at) ||
/// (prev_it > at && it <= at) || (!tl->rendered && it >= at && at == 0.0)`) —
/// this includes ticks from `anim_tick` AND seeks/restarts (`motion_seek` /
/// `motion_restart` render immediately and cross `at` too). Calling
/// `motion_seek`/re-render of `tl` reentrantly from inside one of its own
/// callbacks is guarded (`tl->rendering`): it is deferred and takes effect on
/// the next pass rather than recursing immediately. `cb` receives `(motion, ev)`
/// where `motion` is a BORROWED handle to `c` (`is_owned()` false; `motion_release`
/// on it is a no-op — never release borrowed handles, and use
/// `motion_retain_new_box(motion)` if you must keep an owned box) and `ev` is
/// always `BK_EV_MOTION_COMPLETE` (`4`), NOT filtered by `tl`'s `vars.events`
/// mask (the call path calls `c->fn` directly). `cb` may kill/add/move children
/// of `tl` safely (engine tracks child-list edits per pass). The closure token
/// lives in `motion_cb_registry` until C `free_data` runs
/// when the call child is freed (timeline freed via `motion_free`, or child
/// removed/killed and released), when placement fails (`-1.0` / `0.0` failure
/// branches release `c` -> `motion_free` -> `free_data`), or `tl` null. Pass
/// `cb = None` for a no-op placement (still creates the call child in `tl`,
/// with `token = 0` which matches no registry entry). `tl` handle is borrowed
/// and not retained by this call's box. UI thread only.
///
/// C: `double BK_timeline_call(BKMotion * tl, BKMotionFn fn, void * data, void (*free_data)(void *), const char * position)`
///
/// Example:
/// ```mbt nocheck
/// let vars = motion_vars_default()
/// match timeline_with_events(vars, None) {
///   Some(tl) => {
///     let calls : Array[Int] = []
///     let t0 = timeline_call(tl, Some(fn(_m : Motion, ev : Int) {
///       calls.push(ev)
///     }), "0.25")
///     let t1 = timeline_call(tl, None, "+=0.5")
///     let _ = (t0, t1)
///     let _ = timeline_label(tl, "mark", "0.75")
///     let t2 = timeline_call(tl, Some(fn(_m : Motion, _ev : Int) { calls.push(1) }), "mark+=0.1")
///     let _ = t2
///     motion_kill(tl)
///     motion_release(tl)
///   }
///   None => ()
/// }
/// ```
pub fn timeline_call(
  tl : Motion,
  cb : ((Motion, Int) -> Unit)?,
  position : String
) -> Double {
  anim_ensure_tramps()
  let token = motion_token_of(cb)
  mbx_timeline_call_ffi(tl, token, position)
}

///|
/// Sets (or with `None` clears to NULL) the process-global fallback clock
/// function `() -> Double` returning time in SECONDS (any origin, increasing).
///
/// `now` is used by the motion engine's `start_now` catch-up step: when a new
/// unpaused motion starts while nothing is currently animating
/// (`!BK_anim_active()`), kit host-clock mode is off (`anim_host_clock() == 0`)
/// and not inside `anim_tick`, C calls `BK_anim_tick(now())` BEFORE placing the
/// new motion at `root_time + delay` so a motion started while frames were idle
/// begins from current time rather than the last frame's stale clock. `now`
/// must return monotonically non-decreasing seconds (`BK_anim_tick` ignores a
/// repeated identical `now`). Hosts that already tick `anim_tick` every frame
/// or set `anim_set_host_clock(1)` normally leave this at kit default.
///
/// `None` passes `NULL` to `BK_anim_set_clock`, setting `G.clock = NULL` — this
/// DISABLES the idle catch-up tick, it does NOT restore kit's `bk_time` clock
/// (kit installs `bk_time` via `BK_context_new`/`context_new`, which also
/// overwrites C's clock pointer with `bk_time` without updating this module's
/// `anim_clock_cb` ref). Only one global callback slot exists (`G.clock` plus
/// a module-level `Ref` holding the MoonBit closure); a later `anim_set_clock`
/// replaces the previous closure in the `Ref`. C stores only the function
/// pointer (`G.clock`) with no `data` destructor hook, and after `G.clock` is
/// switched or set to NULL future `start_now` calls no longer invoke the old
/// closure. UI thread only.
///
/// C: `void BK_anim_set_clock(double (*now)(void))`
pub fn anim_set_clock(now : (() -> Double)?) -> Unit {
  anim_ensure_tramps()
  anim_clock_cb.val = now
  match now {
    Some(_) => mbx_anim_set_clock_ffi(1UL)
    None => mbx_anim_set_clock_ffi(0UL)
  }
}

///|
/// Sets (or with `None` removes) the process-global callback invoked when an
/// unpaused motion starts or resumes so the host draws frames again.
///
/// C calls `G.wake` synchronously on the UI thread (via `wake(m)`, which skips
/// paused motions) from `place` when placing directly on the global root
/// timeline (creating/placing a tween or timeline) and from `motion_play`,
/// `motion_resume`, `motion_reverse` and `motion_restart`. Your `wake`
/// closure takes no arguments and returns `Unit`; use it to schedule redraws
/// (e.g. request frames on your window/contexts so `BK_anim_tick` runs once
/// per frame). Without a working wake hook, motions started while idle may
/// never advance unless you call `anim_tick` yourself. Kit's default hook
/// (installed by `BK_context_new`/`context_new` and native window hosts)
/// requests a frame from every context.
///
/// `None` passes `NULL` to C and sets `G.wake = NULL` (removes the hook; it
/// does NOT restore kit's built-in wake callback — creating a `Context` with
/// `context_new` re-installs kit's hook and overwrites `G.wake` without
/// clearing this module's `anim_wake_cb` ref). Only one global slot is kept:
/// C's `data` is unused (shim passes NULL and calls a module `Ref` holding
/// `wake`), so a later `anim_set_wake` replaces the previous closure and drops
/// it from the `Ref`. UI thread only.
///
/// C: `void BK_anim_set_wake(void (*wake)(void *data), void *data)`
pub fn anim_set_wake(wake : (() -> Unit)?) -> Unit {
  anim_ensure_tramps()
  anim_wake_cb.val = wake
  match wake {
    Some(_) => mbx_anim_set_wake_ffi(1UL)
    None => mbx_anim_set_wake_ffi(0UL)
  }
}

///|
#borrow(h, s)
extern "c" fn mbx_stagger_set_from_ffi(h : Stagger, s : String) -> Unit = "mbx_stagger_set_from"

///|
#borrow(h)
extern "c" fn mbx_stagger_get_from_ffi(h : Stagger) -> String = "mbx_stagger_get_from"

///|
#borrow(h, s)
extern "c" fn mbx_stagger_set_axis_ffi(h : Stagger, s : String) -> Unit = "mbx_stagger_set_axis"

///|
#borrow(h)
extern "c" fn mbx_stagger_get_axis_ffi(h : Stagger) -> String = "mbx_stagger_get_axis"

///|
/// Sets `BKStagger.from` to a newly `malloc`'d UTF-8 copy of `v`, tracking it
/// in the box's owned string slot and freeing the previous tracked copy.
///
/// Recognized `v` values in C `BK_stagger` (`motion.c` exact `strcmp` match):
/// `"start"` (also default for `""` or any unrecognized string), `"center"`,
/// `"end"`, `"edges"` (distance to nearest outer edge), `"random"` (deterministic
/// integer-hash permutation/distance per index — reproducible across runs, NOT
/// unseeded `rand()`), or `"index"` (origin at `from_index`, set with
/// `Stagger::set_from_index`). Note C's origin condition is
/// `strcmp(from, "index") == 0 || s->from_index > 0` in the final branch: a
/// positive `from_index` ALSO selects index origin when `from` is `"start"`,
/// `""` or an unrecognized string (named modes above still win first). Numeric
/// strings like `"3"` are NOT parsed as indices (they act as `"start"` unless
/// `from_index > 0`); set `from_index` and use `"index"`.
///
/// Memory ownership: `Stagger` value boxes (`Stagger::new()` and struct value
/// copies) carry a tracked owned-string slot (`owned[0]`) and a GC finalizer
/// that frees only that tracked slot. Overwriting `from` frees the previous
/// string allocated by `set_from_str` on this box, and the GC finalizer frees
/// the last tracked string when the box is collected — repeated calls do not
/// leak. Borrowed `from` pointers copied into `v` from C are never placed in
/// `owned[0]` and are never freed. `stagger_strings(st, v, axis, count, out)`
/// is also available for one-shot calculations that should not modify `st.from`.
/// `self` must be a valid `Stagger` box (null/invalid box is a no-op).
pub fn Stagger::set_from_str(self : Stagger, v : String) -> Unit {
  mbx_stagger_set_from_ffi(self, v)
}

///|
/// Reads `self`'s C `BKStagger.from` pointer as a MoonBit `String` copy
/// (`""` when `from` is NULL or `self` box is invalid/freed).
///
/// Converts the NUL-terminated UTF-8 C string into a fresh MoonBit `String`
/// (`mbx_get_cstr_field` -> `mb_utf8_to_utf16(s, strlen(s))`), so the returned
/// string never aliases the C pointer and stays valid even after later
/// `set_from_str` calls. A freshly allocated `Stagger::new()` starts with
/// `from = NULL` (`from_str()` returns `""`, which C `BK_stagger` also treats
/// as `"start"`). Does not allocate or free C strings.
pub fn Stagger::from_str(self : Stagger) -> String {
  mbx_stagger_get_from_ffi(self)
}

///|
/// Sets `BKStagger.axis` to a newly `malloc`'d UTF-8 copy of `v` (freeing and
/// replacing this box's previously tracked `axis` string copy): `"x"`, `"y"`,
/// or `""` for no axis restriction (non-NULL empty string, treated like `NULL`
/// by `BK_stagger`).
///
/// C's `BK_stagger` checks only the FIRST character of `axis` (`s->axis[0]`):
/// `'x'` selects distance along the x (column/index) direction, `'y'` selects
/// distance along y (row direction, relevant for grids with `grid_rows > 0 &&
/// grid_cols > 0`), and `""` / NULL / any other starting character means no
/// axis restriction (Euclidean 2-D distance from origin, or `min(ex, ey)` edge
/// distance in `"edges"` mode). Because matching is by first character, strings
/// starting with `'x'`/`'y'` behave like `"x"`/`"y"`. Default on `Stagger::new()`
/// is NULL (`""`), i.e. no axis restriction.
///
/// Memory ownership: same tracked-string rule as `set_from_str` — `axis` is
/// tracked in `owned[1]`, overwrites free the previous tracked string, and the
/// box's GC finalizer frees the last tracked string (borrowed C `axis` pointers
/// in `v` are never freed). `stagger_strings` is also available when `st.axis`
/// itself should stay unmodified. Null or invalid `self` box is a no-op.
pub fn Stagger::set_axis_str(self : Stagger, v : String) -> Unit {
  mbx_stagger_set_axis_ffi(self, v)
}

///|
/// Reads `self`'s C `BKStagger.axis` pointer as a MoonBit `String` copy
/// (`""` when `axis` is NULL or `self` box is invalid/freed).
///
/// Copies the NUL-terminated UTF-8 C string into a fresh MoonBit `String`
/// (`strlen` bytes -> UTF-16 `String`), so the result never aliases C memory
/// and remains valid after later `set_axis_str` calls. Fresh `Stagger::new()`
/// has `axis = NULL`, returning `""` (no axis restriction in `BK_stagger`).
/// Does not allocate, retain or free C strings.
pub fn Stagger::axis_str(self : Stagger) -> String {
  mbx_stagger_get_axis_ffi(self)
}

///|
#borrow(h_st, from, axis, out)
extern "c" fn mbx_stagger_strings_ffi(
  h_st : Stagger,
  from : String,
  axis : String,
  count : Int,
  out : FixedArray[Double]
) -> Int = "mbx_stagger_strings"

///|
/// Computes `count` GSAP stagger start offsets (in SECONDS, `Double`) into
/// `out` using `st` settings with temporary `from` and `axis` strings, without
/// mutating `st`'s string fields.
///
/// One-shot alternative to mutating `Stagger` via `set_from_str` /
/// `set_axis_str` (those setters now track and free their strings, whereas this
/// helper leaves `st` untouched): the shim makes a stack copy `tmp = *p`
/// of `BKStagger` from `st`, sets `tmp.from` and `tmp.axis` to temporary
/// `malloc`'d UTF-8 strings `from` and `axis` (note even `""` produces non-NULL
/// pointers to `""`, and C `BK_stagger` treats `""` `from` as start and `""`
/// `axis` as no axis), calls `BK_stagger(&tmp, count, out)`, and frees both
/// strings before returning. `st` itself (`st.from`, `st.axis`, and box state)
/// is never modified and nothing is retained by C after the call.
///
/// Other `BKStagger` fields read from `st` (`Stagger::new()` starts all zeroed):
/// `each` (`Double`, spacing per unit distance in seconds — multiplied by `d`
/// when linear ease), `amount` (`Double`, total spread in seconds when
/// `amount > 0.0`, overriding `each` scaling to `f * amount`), `from_index`
/// (`Int`, origin index for `"index"` or when `from_index > 0` in fallback
/// branch), `grid_rows` / `grid_cols` (`Int` — grid mode used ONLY when BOTH are
/// `> 0`; otherwise a single 1-D line of `count` items; header's `-1: auto`
/// note is not implemented in `BK_stagger`), `ease` (`BKEase` — shapes the
/// normalized distance spread when `kind != BK_EASE_LINEAR` (`kind != 0`),
/// whereas `Stagger::new()` zeroed `kind = 0` is `BK_EASE_LINEAR` so `f = d/dmax`
/// unshaped). Final offset for item `i` is
/// `sane_time(amount > 0 ? ease(d_i/dmax) * amount : ease(d_i/dmax) * dmax * each)`
/// clamped to `[0, 1e9]` (`sane_time` maps non-positive/NaN to `0`, caps at
/// `BK_MOTION_MAX_TIME = 1e9`). `"random"` uses a fixed integer hash of `i`
/// (`(i * 2654435761) ^ 0x5bd1e995` mixed, `16` bits scaled to `0..count-1`) so
/// random mode is deterministic for a given `count` and independent of call order.
///
/// Arguments and silent failures: MoonBit returns `Unit` and DISCARDS the
/// shim's `Int` status (`mbx_stagger_strings_ffi` returns `1` on success,
/// `0` on invalid args). The shim returns `0` and leaves `out` UNTOUCHED when:
/// `st` box is null/invalid (`mb_Stagger_ptr` NULL), `out` buffer is null,
/// `count < 0`, or `count > out.length()`. When `count == 0` and `out.length() >= 0`
/// with valid `st`/`out`, it returns `1` immediately without calling
/// `BK_stagger` or writing `out`. Valid `0 <= count <= out.length()` writes
/// exactly `out[0]` through `out[count - 1]` and leaves `out[count..]` untouched.
/// Pure calculation with respect to `out` — safe to call with any `from`/`axis`
/// strings repeatedly without string leaks. UI thread not strictly required
/// for pure stagger math unless reading shared ease pools (`BK_ease_eval` on a
/// `TABLE` ease pool entry), treat as UI-thread API for consistency.
///
/// C: `void BK_stagger(const BKStagger * s, int count, double * r_offsets)`
///
/// Example:
/// ```mbt nocheck
/// let st = Stagger::new()
/// st.set_each(0.05)
/// st.set_amount(0.5)
/// st.set_grid_rows(2)
/// st.set_grid_cols(3)
/// let out : FixedArray[Double] = FixedArray::make(6, 0.0)
/// stagger_strings(st, "center", "", 6, out)
/// st.set_from_index(2)
/// stagger_strings(st, "index", "x", 6, out)
/// let _ = (out[0], out[5])
/// ```
pub fn stagger_strings(
  st : Stagger,
  from : String,
  axis : String,
  count : Int,
  out : FixedArray[Double]
) -> Unit {
  let _ = mbx_stagger_strings_ffi(st, from, axis, count, out)
}
