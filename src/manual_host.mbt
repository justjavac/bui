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
extern "c" fn mbx_context_set_host_ffi(ctx : Context, token : UInt64) -> Int = "mbx_context_set_host"

///|
/// Host services for a kit `Context` installed with `context_set_host`
/// (`BKHost` plus a token). Intended for contexts you drive yourself with
/// `render` (`BK_render`) and input functions (`press`, `release`, `motion`,
/// `key`, ...). Native `Window` hosts install their own `BKHost` and overwrite
/// it (keeping `emit`), so do not replace a native window's host unless you
/// also implement all window host services.
///
/// Every field is optional at the MoonBit level, with an important C caveat:
/// for `context_set_host(ctx, Some(ops))` the C `BKHost` has **non-NULL**
/// function pointers in all seven slots (the shims forward to this registry
/// and no-op or return `0UL` for `None` fields). Only
/// `context_set_host(ctx, None)` sets all seven C pointers to NULL. Kit checks
/// several of these pointers for non-NULL to decide whether the host supports
/// timers, pointer warping, etc., so attach real implementations for services
/// your host supports (especially `request` and `schedule` for interactive
/// apps). Closures are kept alive in a module registry until detached or
/// forgotten; `BKHost.data` carries an integer token (the address of the
/// MoonBit `Context` handle box), never dereferenced by C. Handlers are called
/// synchronously from kit calls on the thread driving the context (normally
/// the main/UI thread).
pub(all) struct HostOps {
  /// Called when the kit wants the host to schedule a redraw soon (e.g. after
  /// input, invalidation, or animation state changes). Wake or flag your host
  /// event loop to call `render` (`BK_render`) later on the context's thread;
  /// do not assume `request` fires only outside user code. When `None`, the
  /// shim drops redraw notifications while C `host.request` remains non-NULL,
  /// so your loop must poll `needs_render` or drive frames itself.
  request : (() -> Unit)?
  /// Pointer shape over the kit changed: `cursor` is a `BK_CURSOR_*` value
  /// (`BK_CURSOR_DEFAULT` = `0`, `BK_CURSOR_EW`, `BK_CURSOR_NS`,
  /// `BK_CURSOR_TEXT`, `BK_CURSOR_CROSSHAIR`, `BK_CURSOR_HAND`, `BK_CURSOR_MOVE`,
  /// `BK_CURSOR_NONE` for hidden pointer during continuous drags,
  /// `BK_CURSOR_NESW`, `BK_CURSOR_NWSE`, `BK_CURSOR_NOT_ALLOWED`,
  /// `BK_CURSOR_WAIT`, `BK_CURSOR_PROGRESS`). Apply the matching OS cursor.
  /// When `None`, cursor changes are ignored by the trampoline.
  set_cursor : ((Int) -> Unit)?
  /// Move the OS pointer to `(x, y)` in context window pixel coordinates. Used
  /// by kit's hidden-pointer continuous-drag mode (`BK_CURSOR_NONE` drag wrap
  /// near window edges). Because C `host.warp` is non-NULL for any attached
  /// `Some(ops)`, leaving this `None` still enables kit's continuous-drag
  /// bookkeeping while never actually moving the OS pointer. `None` drops the
  /// warp request in the trampoline.
  warp : ((Int, Int) -> Unit)?
  /// Supplies clipboard text when the kit pastes. Return `Some(text)` to give
  /// UTF-8 clipboard contents or `None` to return a NULL C pointer. For
  /// `Some(text)` the trampoline allocates a fresh `malloc`'d NUL-terminated
  /// UTF-8 copy and transfers its ownership to C — the kit reads it and calls
  /// `free()` on it (never free it yourself). Returning `None` (or a `None`
  /// field here) makes `bk_clipboard_get` fall back to the kit's internal
  /// clipboard string (initially `""`), so the paste still gets a string.
  clipboard_get : (() -> String?)?
  /// Called when the kit copied text to the clipboard (cut/copy). The kit
  /// first updates its internal fallback clipboard and then calls this with
  /// `text`, a freshly copied MoonBit `String` decoded from the C UTF-8 string
  /// (a NULL C string becomes `""`), so `text` is safe to store and pass to OS
  /// clipboard APIs. When `None`, only the kit's internal clipboard updates.
  clipboard_set : ((String) -> Unit)?
  /// Asks the host to run a **one-shot** timer after `ms` milliseconds
  /// (`ms >= 0` delay from now in milliseconds; arguments are `(ms, timer_id)`).
  /// After `ms` ms, on the thread that drives `ctx`, the host must call
  /// `timer(ctx, timer_id)` (C `BK_timer`) with the exact `timer_id` received
  /// and a live `Context` for that context. Marshal OS/async timer wakeups onto
  /// your UI thread before calling `timer`; kit APIs are not thread-safe.
  /// Timer ids are opaque kit values (for example custom-frame/animation
  /// timers and tooltip serials — stale tooltip serials are ignored by the
  /// kit, so old timers do not need explicit cancellation). Later timeouts
  /// are re-armed by the kit when it handles the timeout.
  ///
  /// When `None`, C `host.schedule` is still non-NULL so the kit believes the
  /// host can schedule timers, but requests are silently dropped — tooltips,
  /// caret blink timers, delayed custom frames, and animated images then never
  /// wake on time. Supply `schedule` together with `request` for real hosts.
  schedule : ((Int, Int) -> Unit)?
  /// Kit semantic or raw event callback
  /// `(node, kind, ref_addr, a, b)` delivered for events subscribed on nodes
  /// (or `BK_EV_A11Y_*` callbacks). `kind` is a `BK_EV_*` constant
  /// (`BK_EV_CHANGE` = `1` through `BK_EV_GESTURE` = `26`). `node` is a borrowed
  /// `Node` handle (`is_owned()` is `false`, `node_free` is a no-op on it);
  /// valid while the underlying node is alive (use during the callback).
  ///
  /// `ref_addr` is the raw `void *` `ref` value as a `UInt64` (`0` for NULL),
  /// and `a`/`b` are the event's numeric arguments (`Double`). Their meaning
  /// depends on `kind` — consult `BUI_kit.h`'s `BK_EV_*` table:
  /// - `BK_EV_KEY` (`kind = 14`): `ref_addr` points to a NUL-terminated UTF-8
  ///   C string `"text\tkeysym"` and `a` holds the modifier mask. Call
  ///   `cstr_from_raw(ref_addr)` **during** the callback to copy it (`0` gives
  ///   `""`); never pass non-string `ref_addr` values to `cstr_from_raw`.
  /// - `BK_EV_KEYRELEASE` (`kind = 20`): `ref_addr` is `"\tkeysym"` UTF-8 and
  ///   `a` is modifiers.
  /// - `BK_EV_A11Y_ACTION` (`kind = 25`): `ref_addr` is a stack
  ///   `BKA11yRequest*` valid only during the callback and `a` is the action.
  ///   To inspect or keep it, copy it inside the callback with
  ///   `a11y_request_from_raw(ref_addr)` (which deep-copies `text`).
  /// - `BK_EV_TOGGLE` (`kind = 6`): `a` is column (`-1` for row expand/collapse
  ///   toggle), `b` is new value; `ref_addr` is an item pointer/opaque value.
  /// - `BK_EV_CONFIGURE` (`kind = 19`): `a` is width, `b` is height in pixels.
  /// - `BK_EV_CALL` (`kind = 3`): `ref_addr` is the menu/binding ref token
  ///   value (treated as an opaque integer token by kit bindings, not a C
  ///   string).
  ///
  /// Never retain `ref_addr` past the callback or dereference it later. When
  /// this field is `None`, events delivered to `host.emit` are dropped by the
  /// trampoline (the C `emit` pointer itself is still non-NULL).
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
/// Installs host service callbacks `host` on `ctx` (or detaches all host
/// callbacks with `None`). Primarily for contexts created with `context_new`
/// and driven by your own loop via `render`/`BK_render` and input functions.
///
/// C behavior (`mbx_context_set_host`):
/// - `Some(ops)`: builds a `BKHost` with `data = token` and **all seven** C
///   function pointers set to non-NULL C shims, then calls
///   `BK_context_set_host(ctx, &h)` which copies `h` by value into `ctx->host`
///   (`ctx->host = *host`). Even fields set to `None` inside `ops` get a non-NULL
///   C shim (the MoonBit trampoline then no-ops or returns NULL), which kit
///   treats as feature support — see `HostOps` field docs.
/// - `None`: removes `ctx`'s token from the MoonBit registry and passes a fully
///   zeroed `BKHost` (`data = NULL`, all 7 C function pointers NULL) to
///   `BK_context_set_host`. Kit then uses its built-in fallbacks (e.g. its
///   internal clipboard string instead of OS clipboard callbacks).
///
/// Registry token and lifetime rules:
/// - `token` is `context_handle_id(ctx)` — the **address of the MoonBit
///   `Context` handle box** (`mb_handle_id`), not the raw `BKContext*` address.
///   Always pass the **same `Context` MoonBit handle value** to
///   `context_set_host`/`context_forget_host` and `context_free`. Wrapping one
///   `BKContext*` in two different `Context` boxes gives two different tokens:
///   C stores only the latest token in `ctx->host.data`, while the earlier
///   token's `host_registry` entry stays allocated until you clean that earlier
///   box with `context_forget_host` or `context_set_host(..., None)`.
/// - `host_registry` holds `ops` and all its closures strongly (GC roots)
///   until replaced by a later `context_set_host` on the same box token, or
///   removed by `context_forget_host` / `context_set_host(ctx, None)` or by
///   explicit `context_free(ctx)` (which calls `context_forget_host` before
///   freeing C memory). A GC finalizer on a leaked owned context frees C
///   memory without sweeping `host_registry`, so for contexts you drop
///   without explicit `context_free` detach first with `context_set_host(ctx, None)`
///   or `context_forget_host(ctx)`. Conversely, do not forget `ops` while C
///   is still attached to a live context that you will keep rendering —
///   forgetting removes your handlers from future callbacks.
/// - C `data` is just the integer token cast to `void *` and is never
///   dereferenced by shims; C does not GC-root the MoonBit `Context` box, so
///   keep `ctx` reachable and alive while its host is installed. Handlers run
///   synchronously on the thread making kit C calls (normally main/UI thread).
/// - Native `BKWindow` hosts install their own `BKHost` (window pointer as
///   `data`, window cursor/clipboard/timer callbacks) and replace `data` with
///   their window pointer; overwriting a native window context's host with
///   `context_set_host` replaces those window services too.
/// - If `ctx` has a NULL inner C context pointer (`mb_context_ptr` NULL,
///   including an already-freed `ctx` box), C shim `mbx_context_set_host`
///   returns `0` without touching C and `context_set_host` removes the
///   `host_registry[token]` entry it just inserted (rollback), leaving no
///   orphan map entry behind. `None` removes the map entry first and passes
///   `token = 0` to C (no rollback needed).
///
/// C: `void BK_context_set_host(BKContext * ctx, const BKHost * host)`
///
/// ```mbt nocheck
/// fn _ex() -> Unit {
///   let root = node_new("frame").unwrap()
///   let ctx = context_new(root).unwrap()
///   let redraws = Ref(0)
///   let ops = HostOps::new(
///     request=fn() { redraws.val = redraws.val + 1 },
///     clipboard_get=fn() { Some("copied text") },
///     clipboard_set=fn(text) { ignore(text.length()) },
///     schedule=fn(_ms, _timer_id) { () },
///     emit=fn(_n, _kind, _r, _a, _b) { () },
///   )
///   context_set_host(ctx, Some(ops))
///   // Later, on the context's thread when detaching before context_free:
///   context_set_host(ctx, None)
///   context_forget_host(ctx)
///   context_free(ctx)
///   node_free(root)
/// }
/// ```
pub fn context_set_host(ctx : Context, host : HostOps?) -> Unit {
  let token = context_handle_id(ctx)
  match host {
    Some(ops) => {
      host_ensure_tramps()
      host_registry[token] = ops
      if mbx_context_set_host_ffi(ctx, token) == 0 {
        host_registry.remove(token)
      }
    }
    None => {
      host_registry.remove(token)
      let _ = mbx_context_set_host_ffi(ctx, 0UL)
    }
  }
}

///|
/// Drops the `HostOps` entry installed for `ctx` from this package's MoonBit
/// `host_registry` (keyed by `context_handle_id(ctx)` box address) **without**
/// modifying the C `BKHost` stored on the context.
///
/// Because the C `BKHost` on a context attached with `Some(ops)` still holds
/// non-NULL `shim_host_*` function pointers and the old `data` token after this
/// call, the kit will still call into the C shims on that context; the MoonBit
/// trampolines look up `token` in `host_registry`, find no entry, and safely
/// do nothing (or return NULL from `clipboard_get`, causing kit's clipboard
/// fallback). However:
/// - For a context that **stays alive**, prefer `context_set_host(ctx, None)`
///   instead: it both removes the registry entry and clears the C `BKHost`
///   function pointers and `data` to NULL so kit does not call shims at all.
/// - Explicit `@bui.context_free(ctx)` already calls `context_forget_host(ctx)`
///   automatically before freeing the C context (so closures are released on
///   explicit `context_free`), while GC finalization of a leaked context does
///   not. Calling `context_forget_host(ctx)` explicitly before `context_free`
///   is harmless (idempotent map removal by box address, no C calls). Never
///   call this on one wrapper and expect it to remove a registry entry keyed
///   by a different `Context` box wrapping the same `BKContext*`.
pub fn context_forget_host(ctx : Context) -> Unit {
  host_registry.remove(context_handle_id(ctx))
}

///|
/// Builds a `HostOps` record using named optional arguments; every omitted
/// handler defaults to `None`. Equivalent to writing the `HostOps` struct
/// literal with all fields.
///
/// Semantics, units, callback argument lifetimes and memory ownership of each
/// handler are documented on the `HostOps` fields (`request`, `set_cursor`,
/// `warp`, `clipboard_get`, `clipboard_set`, `schedule`, `emit`). Remember that
/// passing `Some(ops)` built by `HostOps::new` to `context_set_host` installs
/// non-NULL C shims in all seven `BKHost` slots — supplying `schedule` and
/// `request` is strongly recommended for interactive self-hosted contexts.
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
