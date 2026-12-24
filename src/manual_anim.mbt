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
/// C: `BKMotion * BK_tween(const BKAnimClass * cls, void * obj, const BKTrack * tracks, int ntracks, const BKMotionVars * vars)`
///
/// A tween of a kit node (`BK_anim_node`) with tracks passed as flat arrays:
/// `tracks[i]` gives prop/n/nkeys/unit/from, `values` holds every track's
/// `nkeys * n` numbers in order, `times` every track's `nkeys` key times,
/// `eases` the per-segment eases (`has_eases`), `current`/`rel` the per-key
/// flags (`has_current` / `has_rel`). All track arrays and `vars` are read for
/// the call only and copied by the kit.
///
/// The returned `Motion?` is an owned handle (`is_owned()` is `true`; free it
/// with `motion_release` or let its box's GC finalizer release it). Before
/// calling C, the wrapper sets `on`/`data`/`free_data` on `vars` to route
/// events (`BK_EV_MOTION_*`, filtered by `vars`'s `events` mask) to `on`.
/// `on` receives a borrowed `Motion` (`is_owned()` is `false`; never call
/// `motion_release` on it) and the event bitmask; keep its callback token in
/// the module registry until C runs `free_data`. When `on` is `None`, no
/// listener token is registered. Returns `None` for bad track data (and drops
/// the callback registry entry immediately).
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
/// Variant of `tween_node` with an explicit per-track presence mask
/// `track_flags` (`track_flags[i]` bit `1` = `eases` supplied, bit `2` =
/// `current` supplied, bit `4` = `rel` supplied). Flat arrays pack only the
/// tracks that have each bit set, and tracks lacking a bit pass `NULL` for that
/// field to `BK_tween` so its per-track defaults (motion ease, `from`/`rel`
/// defaults) are preserved even when other tracks supply arrays. `track_flags`
/// must have `track_flags.length() >= tracks.length()` (entries `0..7`).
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
/// Retains one extra C reference on `m`'s motion and returns a NEW owned handle
/// wrapping that extra reference (`None` on a null/freed handle). Releasing
/// either the returned handle or `m` independently drops exactly its own
/// reference, and if the returned handle is GC-collected its finalizer still
/// releases the extra reference (no leaked `retain`).
pub fn motion_retain_new_box(m : Motion) -> Motion? {
  motion_opt(mbx_motion_retain_new_box_ffi(m))
}

///|
/// C: `BKMotion * BK_timeline(const BKMotionVars * vars)` with a motion event
/// listener (`BK_EV_MOTION_*`).
///
/// Creates an empty timeline motion. Like `tween_node`, this wrapper writes
/// `on`/`data`/`free_data` into `vars` before C copies `vars`. The returned
/// `Motion?` is owned (`motion_release` or the box's GC finalizer releases it),
/// or `None` on failure. `on` receives a borrowed `Motion` (`is_owned()` is
/// `false`) and the event value; its registry entry lives until C calls
/// `free_data` (when the motion is destroyed).
pub fn timeline_with_events(
  vars : MotionVars,
  on : ((Motion, Int) -> Unit)?
) -> Motion? {
  anim_ensure_tramps()
  let token = motion_token_of(on)
  motion_opt(mbx_timeline_ffi(vars, token))
}

///|
/// C: `double BK_timeline_call(BKMotion * tl, BKMotionFn fn, void * data, void (*free_data)(void *), const char * position)`
///
/// Places a callback in a timeline at `position` (GSAP's `position` string:
/// `"1.5"`, `"+=0.5"`, `"<"`, `"label+=1"`, `"50%"`, `""` = end, ...). Returns
/// the time it fires at, `-1` when `position` is invalid or names a missing
/// label, or `0.0` when `tl` is a null/invalid handle (C's null-timeline branch).
///
/// The callback `cb` is wrapped as a timeline child callback (invoked with
/// `motion` a borrowed handle to the internal call child — `is_owned()` is
/// `false`, do not release it — and `event = BK_EV_MOTION_COMPLETE` when the
/// playhead crosses `position` in either direction). Its registry token is
/// released through C `free_data` when the call child is freed or placement
/// fails. When `cb` is `None`, `token` is `0` and the placed callback is a no-op.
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
/// C: `void BK_anim_set_clock(double (*now)(void))`
///
/// Replaces the clock `BK_anim_tick` is fed with when frames stop while
/// nothing animates (`now` returns time in seconds; the kit's own clock is the
/// default). `None` passes `NULL` to C, restoring the kit's clock. Only one
/// global clock callback is kept in a module-level `Ref`.
pub fn anim_set_clock(now : (() -> Double)?) -> Unit {
  anim_ensure_tramps()
  anim_clock_cb.val = now
  match now {
    Some(_) => mbx_anim_set_clock_ffi(1UL)
    None => mbx_anim_set_clock_ffi(0UL)
  }
}

///|
/// C: `void BK_anim_set_wake(void (*wake)(void *data), void *data)`
///
/// Installs `wake` to be called when a motion starts or resumes so the host
/// draws frames again (e.g. by scheduling a redraw / calling `anim_tick`).
/// `None` passes `NULL` to C to remove it. Only one global wake callback is
/// kept in a module-level `Ref`.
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
/// Sets `BKStagger.from` to a newly allocated UTF-8 copy (without freeing any
/// prior C-owned pointer in a shallow box): `"start"` (`""` also acts as start),
/// `"center"`, `"end"`, `"edges"`, `"random"`, or `"index"` (which uses the
/// `from_index` field, set via `Stagger::set_from_index`).
pub fn Stagger::set_from_str(self : Stagger, v : String) -> Unit {
  mbx_stagger_set_from_ffi(self, v)
}

///|
/// Returns `BKStagger.from` as a MoonBit `String` (`""` when NULL).
pub fn Stagger::from_str(self : Stagger) -> String {
  mbx_stagger_get_from_ffi(self)
}

///|
/// Sets `BKStagger.axis` to a newly allocated UTF-8 copy (without freeing any
/// prior C-owned pointer in a shallow box): `"x"`, `"y"`, or `""` (no axis
/// letter = a line, same as C `NULL`).
pub fn Stagger::set_axis_str(self : Stagger, v : String) -> Unit {
  mbx_stagger_set_axis_ffi(self, v)
}

///|
/// Returns `BKStagger.axis` as a MoonBit `String` (`""` when NULL).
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
/// Calls `BK_stagger` with a stack copy of `st` whose `from` and `axis` fields
/// are temporary UTF-8 copies of `from` and `axis` (freed before returning).
/// Writes `count` start offsets (seconds) into `out` (`0 <= count <= out.length()`);
/// nothing is retained by C or leaked after the call.
pub fn stagger_strings(
  st : Stagger,
  from : String,
  axis : String,
  count : Int,
  out : FixedArray[Double]
) -> Unit {
  let _ = mbx_stagger_strings_ffi(st, from, axis, count, out)
}
