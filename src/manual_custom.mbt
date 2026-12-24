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
/// The callbacks of a `"custom"` node (`BKCustomClass` + data token).
/// Every `Node` passed to a handler is a borrowed handle (`is_owned()` is
/// `false`; `node_free` on it is a no-op).
pub(all) struct CustomClassOps {
  /// Input event on the node; return `true` when handled (key events then
  /// do not reach kit shortcuts). `CustomEvent` is a boxed struct value copy
  /// passed by C for the duration of the call.
  event : ((Node, CustomEvent) -> Bool)?
  /// Called before a render to let the node update its state (e.g. invalidate
  /// it with `node_invalidate`); may be called repeatedly until state settles.
  frame : ((Node) -> Unit)?
  /// Draw into `raster` inside `(x, y, w, h)` (raster pixels relative to the
  /// node's top-left; the raster clip is already set). `raster` is borrowed
  /// and only valid during the call. May be called several times per render
  /// for damaged regions: draw current state without mutating it.
  draw : ((Node, Raster, Int, Int, Int, Int) -> Unit)?
  /// Called by the kit when the node itself is freed while these callbacks are
  /// still attached (not by `custom_forget` or by re-calling `custom_set`). The
  /// module's registry entry for the node is removed before `free` runs.
  free : ((Node) -> Unit)?
  /// Natural width in pixels passed to `BKCustomClass.natural_w` (`<= 0` selects
  /// the kit default: `8` widget units).
  natural_w : Int
  /// Natural height in pixels passed to `BKCustomClass.natural_h` (`<= 0`
  /// selects the kit default: `8` widget units).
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
/// C: `int BK_custom_set(BKNode * node, const BKCustomClass * cls, void * data)`
///
/// Attaches custom draw/event callbacks to a `"custom"` node (`natural_w` and
/// `natural_h` are copied into the C class). Returns `1` on success, `0` when
/// `node` is not a custom node or null (failed calls clean up their registry
/// entry immediately). Callbacks are keyed in a module registry by `node`'s C
/// `BKNode*` address, so different MoonBit wrappers around the same C node share
/// one entry and `custom_forget` / `free` clean it up reliably; re-calling
/// `custom_set` on the same node overwrites the previous entry without running
/// its `free` callback.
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
/// Detaches the custom callbacks from C (`BK_custom_set` with zeroed class and
/// `NULL` data) and drops the node's entry from the MoonBit registry without
/// invoking `ops.free` (`free` only runs on node destruction while still
/// attached). Safe to call even if `custom_set` failed.
pub fn custom_forget(node : Node) -> Unit {
  let token = node_addr(node)
  if token != 0UL {
    custom_registry.remove(token)
  }
  let _ = mbx_custom_set_ffi(node, 0UL, 0, 0)
}

///|
/// The typed text of a `BK_CUSTOM_KEY` event (`""` when none).
pub fn custom_event_text(ev : CustomEvent) -> String {
  custom_event_text_ffi(ev)
}

///|
/// The X11 keysym name of a `BK_CUSTOM_KEY` / `BK_CUSTOM_KEYUP` event.
pub fn custom_event_keysym(ev : CustomEvent) -> String {
  custom_event_keysym_ffi(ev)
}
