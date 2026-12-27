// Host callbacks given to a Context (C: BKHost, BK_context_set_host).

///|
/// Callback record a `Context` uses to communicate with its host application
/// (a native window loop, a headless driver or a test harness). Every handler
/// is optional; create one with `Host::new(request=..., emit=..., ...)`.
/// Building a `Host` value alone attaches nothing: install it on a context
/// with `Context::set_host(Some(host))` and remove it with `ctx.set_host(None)`.
///
/// Once installed, the closures (and the MoonBit state they capture) stay
/// alive in the `@bui` host registry until the next `set_host` on the same
/// context (with `Some` replacing them or `None` removing them) or until
/// `Context::free()`. All handlers are called synchronously on the thread
/// that calls into the kit (input methods, `render`, `timer`, `set_value`,
/// etc.). Omitting a handler leaves that host capability as a safe no-op
/// (or fallback for clipboard).
///
/// Which callbacks you need depends on how you drive the context:
/// - `emit` is required to observe widget and shortcut events (`Click`,
///   `Change`, `Call`, ...); without it events are dropped while widgets
///   still update their internal values and repaint.
/// - `request` is how the kit asks you to schedule a redraw; without it you
///   must poll `ctx.needs_render()` (and `ctx.animating()`) yourself.
/// - `schedule` together with `Context::timer` drives delayed tooltips and
///   custom-node frame timers. `set_cursor`, `warp` and `clipboard_get` /
///   `clipboard_set` bridge OS services that pure headless rendering to a
///   `Raster` can do without.
pub struct Host {
  priv request : (() -> Unit)?
  priv set_cursor : ((Cursor) -> Unit)?
  priv warp : ((Int, Int) -> Unit)?
  priv clipboard_get : (() -> String?)?
  priv clipboard_set : ((String) -> Unit)?
  priv schedule : ((Int, Int) -> Unit)?
  priv emit : ((Event) -> Unit)?
}

///|
/// Builds a `Host` callback record from optional named arguments. Pass each
/// handler as `label=callback` (for example `Host::new(emit=fn(ev : Event) -> Unit { ... })`);
/// omitted handlers are `None`. Returns an unattached `Host` value; pass it to
/// `Context::set_host` to activate it.
///
/// - `request`: `() -> Unit`, called when the kit wants a redraw scheduled
///   soon (damage, relayout, animation wake, theme change). Schedule a frame
///   on your host loop and call `ctx.render(raster, width, height)` from it.
/// - `set_cursor`: `(Cursor) -> Unit`, called when the pointer shape kit wants
///   changes (on input, drag, modal start/end). `cursor.to_int()` gives the
///   `BK_CURSOR_*` integer (`0` arrow .. `12` progress). The current shape is
///   also readable at any time with `ctx.cursor()`.
/// - `warp`: `(Int, Int) -> Unit`, called with `(x, y)` in window pixels when
///   the kit wants the OS pointer moved (continuous drags, wrap-around
///   scrubs). Convert window coordinates to screen coordinates for the OS.
///   The kit marks `(x, y)` as a self-induced warp and ignores the next
///   `ctx.motion` that lands exactly on it.
/// - `clipboard_get`: `() -> String?`, called when the kit reads the clipboard
///   (paste). Return `Some(text)` with UTF-8 text, or `None` when there is no
///   host clipboard text; `None` makes the kit fall back to its internal
///   clipboard buffer. A returned `Some` string is copied by the binding into
///   freshly allocated C memory which the C kit then frees.
/// - `clipboard_set`: `(String) -> Unit`, called with UTF-8 `text` when the
///   kit copies text to the clipboard. Write `text` to the OS clipboard.
///   The kit's own internal fallback clipboard is updated regardless.
/// - `schedule`: `(Int, Int) -> Unit`, called with `(ms, timer)` to schedule a
///   one-shot timeout: `ms` is the delay in milliseconds (treat `ms <= 0` as
///   as soon as possible) and `timer` an opaque timer id. After at least `ms`
///   milliseconds call `ctx.timer(timer)` on that context's thread. There is
///   no cancel callback into `@kit`: stale ids (for example an outdated
///   tooltip serial) are ignored inside `BK_timer`. Custom-node frame timers
///   use `timer == -1` (`BK_TIMER_CUSTOM`) — forward it unchanged to
///   `ctx.timer(timer)`.
/// - `emit`: `(Event) -> Unit`, called for kit events (`EventKind`). String
///   and accessibility payloads in `Event.ref` are already copied into
///   MoonBit values before `emit` runs, so fields such as `ev.key()` remain
///   readable on a stored `Event`. `ev.node` is a borrowed handle valid only
///   while that C node lives; for `Context::bind` shortcuts the C node is NULL
///   so `ev.node.kind()` returns `""` (use `ev.token()`).
///
/// With a native `Window`: call `ctx.set_host` before `Window::new(ctx, ...)`.
/// The C window backend saves `ctx`'s previous C `BKHost`, installs its own
/// window callbacks, restores the previous `BKHost` when the window is freed,
/// and forwards `emit` events to the previous host (verified on Win32). Do
/// not call `set_host` while a `Window` is attached to that context, because
/// it replaces the C window's own host bridge on the context.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let button = Node::new(NodeKind::Button).unwrap()
/// let _ = button.set_str("text", "Go")
/// button.geom_set_manager(GeomManager::Pack)
/// let _ = root.add(button)
/// let ctx = Context::new(root)
/// let events : Array[Event] = []
/// let timers : Array[(Int, Int)] = []
/// let redraws = Ref(0)
/// let host = Host::new(
///   request=fn() -> Unit { redraws.val = redraws.val + 1 },
///   schedule=fn(ms : Int, timer_id : Int) -> Unit { timers.push((ms, timer_id)) },
///   emit=fn(ev : Event) -> Unit { events.push(ev) },
/// )
/// ctx.set_host(Some(host))
/// let raster = Raster::new(200, 60).unwrap()
/// let regions = ctx.render(raster, 200, 60, full=true)
/// let due = timers.length()
/// for i in 0..<due {
///   let (_, timer_id) = timers[i]
///   ctx.timer(timer_id)
/// }
/// let event_count = events.length()
/// let _ = (regions, redraws.val, event_count)
/// ctx.set_host(None)
/// let _ = ctx.free()
/// let _ = raster.free()
/// let _ = root.free()
/// ```
///
/// C: `void BK_context_set_host(BKContext * ctx, const BKHost * host)`
pub fn Host::new(
  request? : (() -> Unit),
  set_cursor? : (Cursor) -> Unit,
  warp? : (Int, Int) -> Unit,
  clipboard_get? : () -> String?,
  clipboard_set? : (String) -> Unit,
  schedule? : (Int, Int) -> Unit,
  emit? : (Event) -> Unit
) -> Host {
  { request, set_cursor, warp, clipboard_get, clipboard_set, schedule, emit }
}

///|
fn Host::to_bui(self : Host) -> @bui.HostOps {
  let set_cursor = match self.set_cursor {
    Some(f) => Some(fn(raw : Int) { f(Cursor::from_int(raw)) })
    None => None
  }
  let emit = match self.emit {
    Some(f) =>
      Some(fn(node : @bui.Node, kind : Int, r : UInt64, a : Double, b : Double) {
        f(Event::decode(node, kind, r, a, b))
      })
    None => None
  }
  @bui.HostOps::new(
    request?=self.request,
    set_cursor?=set_cursor,
    warp?=self.warp,
    clipboard_get?=self.clipboard_get,
    clipboard_set?=self.clipboard_set,
    schedule?=self.schedule,
    emit?=emit,
  )
}
