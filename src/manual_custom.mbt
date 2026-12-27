// Hand-written bindings: BK_custom_set and the CustomClass callbacks.

///|
extern "c" fn custom_event_from_raw_ffi(raw : UInt64) -> CustomEvent = "mbx_identity_box"

///|
extern "c" fn custom_event_text_ffi(ev : CustomEvent) -> String = "mbx_custom_event_text"

///|
extern "c" fn custom_event_keysym_ffi(ev : CustomEvent) -> String = "mbx_custom_event_keysym"

///|
extern "c" fn raster_borrow_raw_ffi(raw : UInt64) -> Raster = "mbx_raster_borrow_raw"

///|
#borrow(node)
extern "c" fn mbx_custom_set_ffi(node : Node, token : UInt64, natural_w : Int, natural_h : Int) -> Int = "mbx_custom_set"

///|
/// Callback handlers and natural size for a kit `"custom"` node, installed
/// with `custom_set` (a MoonBit record plus a registry token behind C's
/// `BKCustomClass`).
///
/// All four handler fields are `None`able in MoonBit, but while attached via
/// `custom_set` the C `BKCustomClass` holds non-NULL trampolines for all four
/// slots; see each field for what `None` does. Closures are kept strongly
/// reachable in a module-level registry keyed by the node's C `BKNode*` address
/// until `custom_forget`, node destruction, or a later `custom_set` on that
/// node replaces them. Handlers run synchronously on the thread calling into
/// the kit (normally the main/UI thread). Every `Node` argument is a fresh
/// borrowed handle (`is_owned()` is `false`, `node_free` on it is a no-op);
/// never retain it past the lifetime of the underlying C node.
pub(all) struct CustomClassOps {
  /// Input callback `(node, event)` for pointer, wheel, key, focus, touch,
  /// magnify, and rotate events (`ev.get_type()` is a `BK_CUSTOM_*` constant).
  /// `ev.get_x()` / `ev.get_y()` are pointer positions in pixels relative to
  /// the node's top-left corner (unlike `draw`'s raster-space rect).
  ///
  /// Return `true` when the event is used. Its return value matters mainly for
  /// keyboard input: returning `false` on `BK_CUSTOM_KEY` lets the key continue
  /// to kit shortcuts/undo handling (and on `BK_CUSTOM_KEYUP` kit's key-release
  /// path returns it directly). Kit pointer/wheel/gesture wrappers consume
  /// their events regardless of the return value. When this field is `None`,
  /// the C trampoline still exists and returns `0` (unhandled) for every event
  /// — which also makes kit's raw-touch-mode check treat `event` as present.
  ///
  /// `ev` is a boxed struct value copy made for this call: its numeric fields
  /// are copied, but its C `text` and `keysym` pointers borrow callback-local
  /// C strings. Call `custom_event_text(ev)` and `custom_event_keysym(ev)`
  /// **during** the callback to copy them into owned MoonBit `String`s; calling
  /// them later on a retained `ev` box would read dangling C pointers.
  event : ((Node, CustomEvent) -> Bool)?
  /// Pre-render update callback `(node)`, run from `BK_render` before drawing
  /// when a frame was requested (e.g. `custom_request_frame(node, ms)`), on the
  /// first render after `custom_set`, or after the node size changed. Use it to
  /// advance immediate-mode state and call `node_invalidate(n)` (or other kit
  /// mutations) — never draw here; paint in `draw`. Kit paces repeated `frame`
  /// requests via `custom_request_frame` and `BK_animating`.
  ///
  /// When this field is `None`, the C trampoline is still non-NULL and does
  /// nothing, so the kit's no-`frame`-callback fallback (`bk_invalidate(n)`)
  /// is skipped and no invalidation comes from `frame` — ongoing repaints of
  /// state changes then rely on other kit invalidation (input, relayout,
  /// `node_invalidate` from your own code).
  frame : ((Node) -> Unit)?
  /// Paint callback `(node, raster, x, y, w, h)` into borrowed `raster`.
  /// `(x, y, w, h)` is `{n->x, n->y, n->w, n->h}`: the node's position and size
  /// in **raster pixel coordinates** (`x` and `y` are the node's top-left in
  /// raster coordinates, not `0, 0`). The raster's clip has already been
  /// intersected with this node rectangle and the current damage clip, so draw
  /// using raster coordinates (add `x`/`y` to node-local offsets).
  ///
  /// `raster` has `is_owned() == false` and is only valid during the call; never
  /// store it or call `raster_free` on it. May be called several times per
  /// render (one per damaged region, including regions damaged by other
  /// widgets), so it must paint current state without mutating model state.
  /// When this field is `None`, the node paints nothing in this callback.
  draw : ((Node, Raster, Int, Int, Int, Int) -> Unit)?
  /// Teardown callback `(node)` invoked by the kit's custom-node destructor
  /// when the C node itself is freed while these callbacks are still attached.
  /// The module's registry entry for this node is removed before your closure
  /// runs, so the registry does not keep the closures alive afterwards.
  ///
  /// Not called by `custom_forget` and not called when a later `custom_set`
  /// replaces an earlier `ops` record. When `None`, registry cleanup on node
  /// destruction still runs and only your closure is skipped. `node` is
  /// borrowed and valid only for the duration of this call.
  free : ((Node) -> Unit)?
  /// Natural width in pixels copied into `BKCustomClass.natural_w` for layout
  /// measurement. Values `<= 0` select the kit default of `8` widget units in
  /// scaled pixels (`8 * bk_unit()`, which is DPI/UI-scale dependent, not a
  /// fixed `8` pixels). Re-call `custom_set` to change it (triggers relayout).
  natural_w : Int
  /// Natural height in pixels copied into `BKCustomClass.natural_h` for layout
  /// measurement. Values `<= 0` select the kit default of `8` widget units in
  /// scaled pixels (`8 * bk_unit()`, DPI/UI-scale dependent). Re-call
  /// `custom_set` to change it (triggers relayout).
  natural_h : Int
}

///|
let custom_registry : Map[UInt64, CustomClassOps] = Map([])

///|
let custom_tramps_ready : Ref[Bool] = Ref(false)

///|
extern "c" fn reg_custom_event(f : FuncRef[(UInt64, UInt64, UInt64) -> Int]) -> Unit = "mb_register_custom_event"

///|
extern "c" fn reg_custom_frame(f : FuncRef[(UInt64, UInt64) -> Unit]) -> Unit = "mb_register_custom_frame"

///|
extern "c" fn reg_custom_draw(f : FuncRef[(UInt64, UInt64, UInt64, Int, Int, Int, Int) -> Unit]) -> Unit = "mb_register_custom_draw"

///|
extern "c" fn reg_custom_free(f : FuncRef[(UInt64, UInt64) -> Unit]) -> Unit = "mb_register_custom_free"

///|
fn custom_tramp_event(token : UInt64, node_raw : UInt64, ev_raw : UInt64) -> Int {
  match custom_registry.get(token) {
    Some(ops) =>
      match ops.event {
        Some(f) =>
          if f(node_borrow_raw_ffi(node_raw), custom_event_from_raw_ffi(ev_raw)) {
            1
          } else {
            0
          }
        None => 0
      }
    None => 0
  }
}

///|
fn custom_tramp_frame(token : UInt64, node_raw : UInt64) -> Unit {
  match custom_registry.get(token) {
    Some(ops) =>
      match ops.frame {
        Some(f) => f(node_borrow_raw_ffi(node_raw))
        None => ()
      }
    None => ()
  }
}

///|
fn custom_tramp_draw(
  token : UInt64,
  node_raw : UInt64,
  raster_raw : UInt64,
  x : Int,
  y : Int,
  w : Int,
  h : Int
) -> Unit {
  match custom_registry.get(token) {
    Some(ops) =>
      match ops.draw {
        Some(f) =>
          f(
            node_borrow_raw_ffi(node_raw),
            raster_borrow_raw_ffi(raster_raw),
            x,
            y,
            w,
            h,
          )
        None => ()
      }
    None => ()
  }
}

///|
fn custom_tramp_free(token : UInt64, node_raw : UInt64) -> Unit {
  match custom_registry.get(token) {
    Some(ops) => {
      custom_registry.remove(token)
      match ops.free {
        Some(f) => f(node_borrow_raw_ffi(node_raw))
        None => ()
      }
    }
    None => ()
  }
}

///|
fn custom_ensure_tramps() -> Unit {
  if custom_tramps_ready.val {
    return
  }
  custom_tramps_ready.val = true
  reg_custom_event(fn(token, node, ev) { custom_tramp_event(token, node, ev) })
  reg_custom_frame(fn(token, node) { custom_tramp_frame(token, node) })
  reg_custom_draw(fn(token, node, raster, x, y, w, h) {
    custom_tramp_draw(token, node, raster, x, y, w, h)
  })
  reg_custom_free(fn(token, node) { custom_tramp_free(token, node) })
}

///|
/// Attaches custom draw/input/lifecycle handlers and natural size from `ops`
/// to a kit `"custom"` node `node`.
///
/// The C shim fills a stack `BKCustomClass` with `natural_w`, `natural_h`, and
/// non-NULL C trampoline pointers for `event`, `frame`, `draw`, and `free`,
/// and calls `BK_custom_set(node, &cls, data)` with `data` holding `token` (the
/// node's raw C `BKNode*` address as an integer, never dereferenced by C).
/// `BK_custom_set` copies the `BKCustomClass` struct by value into the node's
/// custom record, resets its `framed` flag so `frame` runs on the next render,
/// and triggers `bk_relayout(node)` — so the stack struct is never borrowed
/// after return.
///
/// Registry and callback lifetime:
/// - Handlers in `ops` are stored strongly (as GC roots) in `custom_registry`
///   keyed by `node_addr(node)` (the C `BKNode*` address, not the MoonBit box
///   address). Different MoonBit `Node` wrappers around the same C node share
///   one entry, and `custom_forget` or node destruction cleans it reliably.
/// - While attached, C's `cls` pointers are non-NULL even for `None` fields in
///   `ops` (see `CustomClassOps` fields for per-field `None` effects, including
///   `frame`/`free` fallback suppression and non-NULL `event` affecting raw
///   touch mode).
/// - Re-calling `custom_set` on the same C node replaces both the C class and
///   the registry entry: the old `ops` closures are dropped from the registry
///   and the previous `ops.free` callback is **not** called.
/// - When the C node is later destroyed while still attached, kit's custom
///   destructor calls `shim_custom_free`, which removes the registry entry
///   before invoking `ops.free` if non-`None` — so the closure registry does
///   not leak custom nodes that are properly freed in C. Keep `node` (or its
///   parent tree) alive in C yourself; C storing `data = token` does not GC-root
///   any MoonBit object. Callbacks run synchronously on the thread calling kit.
///
/// Returns `1` on success, or `0` when `node` is NULL/has a NULL inner
/// `BKNode*`, `node_addr(node) == 0`, or `node` is not a `"custom"` node
/// (checked by kit's `cust` via `BK_IS_CUSTOM`). On C failure the just-inserted
/// registry entry is removed immediately.
///
/// C: `int BK_custom_set(BKNode * node, const BKCustomClass * cls, void * data)`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let n = node_new("custom").unwrap()
///   let ops : CustomClassOps = {
///     event: Some(fn(_n, ev) {
///       if ev.get_type() == BK_CUSTOM_KEY {
///         let _ = custom_event_text(ev)
///       }
///       true
///     }),
///     frame: None,
///     draw: Some(fn(_n, r, _x, _y, _w, _h) {
///       let col : FixedArray[Float] = [0.2, 0.4, 0.8, 1.0]
///       raster_round_rect(r, 4.0, 4.0, 72.0, 16.0, 4.0, col)
///     }),
///     free: None,
///     natural_w: 80,
///     natural_h: 24,
///   }
///   let ok = custom_set(n, ops)
///   let _ = ok
///   custom_forget(n)
///   node_free(n)
/// }
/// ```
pub fn custom_set(node : Node, ops : CustomClassOps) -> Int {
  custom_ensure_tramps()
  let token = node_addr(node)
  if token == 0UL {
    return 0
  }
  custom_registry[token] = ops
  let rc = mbx_custom_set_ffi(node, token, ops.natural_w, ops.natural_h)
  if rc == 0 {
    custom_registry.remove(token)
  }
  rc
}

///|
/// Detaches custom callbacks from C and drops the MoonBit registry entry for
/// `node` without freeing the node and **without** invoking `ops.free`.
///
/// In C this calls `BK_custom_set(node, &zeroed_cls, NULL)` with an all-zero
/// `BKCustomClass` (`event`/`frame`/`draw`/`free` all NULL, `natural_w` and
/// `natural_h` `0`) and `data = NULL`; `BK_custom_set` simply overwrites the
/// node's stored class struct and `data` (it never calls the old class's
/// `free`). `ops.free` only runs when the C node itself is destroyed while
/// still attached. The MoonBit registry removal drops the strong references
/// keeping `ops`'s closures alive (assuming nothing else references them).
///
/// Idempotent and safe to call even when `custom_set` was never called or
/// failed: unknown/zero tokens skip the map removal, and C's non-custom/NULL
/// rejection code (`0`) is ignored. Detaching resets natural size fields to
/// `0` (`<= 0` kit default on next measure) and relayouts the node. Prefer
/// calling `custom_forget(node)` before tearing down external state captured by
/// your handlers if you do not want the closures kept alive until node free.
pub fn custom_forget(node : Node) -> Unit {
  let token = node_addr(node)
  if token != 0UL {
    custom_registry.remove(token)
  }
  let _ = mbx_custom_set_ffi(node, 0UL, 0, 0)
}

///|
/// Copies the typed UTF-8 text of a `CustomEvent` (`BKCustomEvent.text`) into a
/// fresh MoonBit `String`.
///
/// Meaningful on `BK_CUSTOM_KEY` events where it holds the UTF-8 text produced
/// by the key (e.g. `"a"`); returns `""` when there is no text or the
/// C `text` pointer is NULL (kit normalizes NULL event text to `""` before
/// calling `event`, and the C shim also handles a NULL `CustomEvent` pointer by
/// returning `""`).
///
/// The returned `String` is a freshly decoded copy safe to store anywhere.
/// However, on `ev` boxes delivered to `CustomClassOps.event`, the underlying C
/// `text` pointer borrows callback-scoped C memory — call this **inside the
/// `event` callback** on the `ev` argument and retain the returned `String`,
/// never `ev`'s borrowed text pointer after the callback returns.
pub fn custom_event_text(ev : CustomEvent) -> String {
  custom_event_text_ffi(ev)
}

///|
/// Copies the X11-style keysym name of a `CustomEvent` (`BKCustomEvent.keysym`)
/// into a fresh MoonBit `String` — for example `"Return"`, `"a"`, `"F1"`, or
/// `"Escape"` on `BK_CUSTOM_KEY` and `BK_CUSTOM_KEYUP` events.
///
/// Returns `""` when `keysym` is NULL, when the event carries no keysym (such
/// as pointer, wheel, focus or touch events, for which kit fills `""`), or when
/// `ev` is NULL/invalid. The returned `String` is a fresh MoonBit-owned copy.
/// Call it during `CustomClassOps.event` on the callback's `ev` rather than on
/// a retained `ev` later, because `ev`'s shallow box borrows the C `keysym`
/// pointer from callback-scoped memory.
pub fn custom_event_keysym(ev : CustomEvent) -> String {
  custom_event_keysym_ffi(ev)
}
