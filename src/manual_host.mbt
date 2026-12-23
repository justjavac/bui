// Hand-written bindings: BKHost / BK_context_set_host.
//
// C: BK_context_set_host, BKHost

///|
extern "c" fn node_borrow_raw_ffi(raw : UInt64) -> Node = "mbx_node_borrow_raw"

///|
#borrow(s)
extern "c" fn cstr_alloc_ffi(s : String) -> UInt64 = "mbx_cstr_alloc"

///|
#borrow(ctx)
extern "c" fn mbx_context_set_host_ffi(ctx : Context, token : UInt64) -> Unit = "mbx_context_set_host"

///|
/// The host callbacks a `Context` can be given. Every handler is optional;
/// `data` in `BKHost` is the context handle id (a token), never a raw pointer.
pub(all) struct HostOps {
  /// The host should schedule a redraw soon.
  request : (() -> Unit)?
  /// The pointer shape over the kit changed.
  set_cursor : ((Int) -> Unit)?
  /// Move the OS pointer to (x, y).
  warp : ((Int, Int) -> Unit)?
  /// Text for the kit's clipboard paste; `None` = nothing. Returned text is
  /// copied into a freshly malloc'd C string whose ownership passes to C.
  clipboard_get : (() -> String?)?
  /// The kit copied text to the clipboard.
  clipboard_set : ((String) -> Unit)?
  /// Schedule a timer callback after `ms` milliseconds. Arguments are
  /// `(ms, timer_id)`; after `ms` ms the host must call `timer(ctx, timer_id)`
  /// (C `BK_timer`) on the context to deliver the timeout.
  schedule : ((Int, Int) -> Unit)?
  /// A kit event on `node` (`kind` is a `BK_EV_*` value; `ref_addr` is the raw
  /// `void *` value as an integer — use `cstr_from_raw` for string refs — and
  /// `a`/`b` are the event's numbers). `node` is a borrowed handle.
  emit : ((Node, Int, UInt64, Double, Double) -> Unit)?
}

///|
let host_registry : Map[UInt64, HostOps] = Map([])

///|
let host_tramps_ready : Ref[Bool] = Ref(false)

///|
extern "c" fn reg_host_request(f : FuncRef[(UInt64) -> Unit]) -> Unit = "mb_register_host_request"

///|
extern "c" fn reg_host_set_cursor(f : FuncRef[(UInt64, Int) -> Unit]) -> Unit = "mb_register_host_set_cursor"

///|
extern "c" fn reg_host_warp(f : FuncRef[(UInt64, Int, Int) -> Unit]) -> Unit = "mb_register_host_warp"

///|
extern "c" fn reg_host_clipboard_get(f : FuncRef[(UInt64) -> UInt64]) -> Unit = "mb_register_host_clipboard_get"

///|
extern "c" fn reg_host_clipboard_set(f : FuncRef[(UInt64, UInt64) -> Unit]) -> Unit = "mb_register_host_clipboard_set"

///|
extern "c" fn reg_host_schedule(f : FuncRef[(UInt64, Int, Int) -> Unit]) -> Unit = "mb_register_host_schedule"

///|
extern "c" fn reg_host_emit(f : FuncRef[(UInt64, UInt64, Int, UInt64, Double, Double) -> Unit]) -> Unit = "mb_register_host_emit"

///|
fn host_tramp_request(token : UInt64) -> Unit {
  match host_registry.get(token) {
    Some(ops) =>
      match ops.request {
        Some(f) => f()
        None => ()
      }
    None => ()
  }
}

///|
fn host_tramp_set_cursor(token : UInt64, cursor : Int) -> Unit {
  match host_registry.get(token) {
    Some(ops) =>
      match ops.set_cursor {
        Some(f) => f(cursor)
        None => ()
      }
    None => ()
  }
}

///|
fn host_tramp_warp(token : UInt64, x : Int, y : Int) -> Unit {
  match host_registry.get(token) {
    Some(ops) =>
      match ops.warp {
        Some(f) => f(x, y)
        None => ()
      }
    None => ()
  }
}

///|
fn host_tramp_clipboard_get(token : UInt64) -> UInt64 {
  match host_registry.get(token) {
    Some(ops) =>
      match ops.clipboard_get {
        Some(f) =>
          match f() {
            Some(s) => cstr_alloc_ffi(s)
            None => 0UL
          }
        None => 0UL
      }
    None => 0UL
  }
}

///|
fn host_tramp_clipboard_set(token : UInt64, raw : UInt64) -> Unit {
  match host_registry.get(token) {
    Some(ops) =>
      match ops.clipboard_set {
        Some(f) => f(cstr_from_raw(raw))
        None => ()
      }
    None => ()
  }
}

///|
fn host_tramp_schedule(token : UInt64, ms : Int, timer : Int) -> Unit {
  match host_registry.get(token) {
    Some(ops) =>
      match ops.schedule {
        Some(f) => f(ms, timer)
        None => ()
      }
    None => ()
  }
}

///|
fn host_tramp_emit(
  token : UInt64,
  node_raw : UInt64,
  kind : Int,
  r : UInt64,
  a : Double,
  b : Double
) -> Unit {
  match host_registry.get(token) {
    Some(ops) =>
      match ops.emit {
        Some(f) => f(node_borrow_raw_ffi(node_raw), kind, r, a, b)
        None => ()
      }
    None => ()
  }
}

///|
fn host_ensure_tramps() -> Unit {
  if host_tramps_ready.val {
    return
  }
  host_tramps_ready.val = true
  reg_host_request(fn(token) { host_tramp_request(token) })
  reg_host_set_cursor(fn(token, cursor) { host_tramp_set_cursor(token, cursor) })
  reg_host_warp(fn(token, x, y) { host_tramp_warp(token, x, y) })
  reg_host_clipboard_get(fn(token) { host_tramp_clipboard_get(token) })
  reg_host_clipboard_set(fn(token, raw) { host_tramp_clipboard_set(token, raw) })
  reg_host_schedule(fn(token, ms, timer) { host_tramp_schedule(token, ms, timer) })
  reg_host_emit(fn(token, node, kind, r, a, b) {
    host_tramp_emit(token, node, kind, r, a, b)
  })
}

///|
/// C: `void BK_context_set_host(BKContext * ctx, const BKHost * host)`
///
/// Installs host callbacks (or detaches the host with `None`). The handlers
/// stay alive in a registry owned by this module until `context_forget_host`
/// or a later `context_set_host` on the same context.
pub fn context_set_host(ctx : Context, host : HostOps?) -> Unit {
  let token = context_handle_id(ctx)
  match host {
    Some(ops) => {
      host_ensure_tramps()
      host_registry[token] = ops
      mbx_context_set_host_ffi(ctx, token)
    }
    None => {
      host_registry.remove(token)
      mbx_context_set_host_ffi(ctx, 0UL)
    }
  }
}

///|
/// Drops the host handlers installed on `ctx` from the MoonBit registry only
/// (call before freeing the context). The C `BKHost` on `ctx` still points to
/// the C shims, so on a context that stays alive detach with
/// `context_set_host(ctx, None)` instead of only calling this.
pub fn context_forget_host(ctx : Context) -> Unit {
  host_registry.remove(context_handle_id(ctx))
}

///|
/// Builds a `HostOps` record. Named optional arguments; omitted handlers are `None`.
pub fn HostOps::new(
  request? : (() -> Unit),
  set_cursor? : (Int) -> Unit,
  warp? : (Int, Int) -> Unit,
  clipboard_get? : () -> String?,
  clipboard_set? : (String) -> Unit,
  schedule? : (Int, Int) -> Unit,
  emit? : (Node, Int, UInt64, Double, Double) -> Unit,
) -> HostOps {
  { request, set_cursor, warp, clipboard_get, clipboard_set, schedule, emit }
}
