// Host callbacks given to a Context (C: BKHost, BK_context_set_host).

///|
/// The callbacks a `Context` can have on its host. Every handler is optional;
/// create one with `Host::new(request=..., emit=..., ...)`.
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
/// Builds a host callback record. All handlers are optional named arguments.
///
/// - `request`: the kit wants a redraw scheduled soon
/// - `set_cursor`: pointer shape over the kit changed
/// - `warp`: move the OS pointer to (x, y)
/// - `clipboard_get` / `clipboard_set`: clipboard bridge
/// - `schedule`: call `timer` back after `ms` milliseconds (`Context::timer`)
/// - `emit`: kit events (`Event`)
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
