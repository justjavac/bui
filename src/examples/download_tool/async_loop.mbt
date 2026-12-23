// Adapter driving `@ui.WindowHost` inside `moonbitlang/core/async`'s official
// external event loop mode (`set_external_event_loop`).
//
// `core/async` spawns only a C IO-waiter thread; all MoonBit coroutines and all
// BUI window callbacks run on this main thread. `poll` blocks in Win32
// `MsgWaitForMultipleObjectsEx` for at most the minimum of the async loop's next
// timer and the UI's `wake_delay`, then dispatches pending BUI window messages via
// `@kit.pump()`. The C waiter thread wakes it with `@kit.wake()` (`BK_window_wake`),
// which only posts a coalesced `PostMessageW` to a main-thread window and performs
// no MoonBit heap/refcount work (safe per `ExternalEventLoop` contract).

///|
const QS_ALLINPUT_MASK : Int32 = 0x1CFF

///|
const MWMO_INPUTAVAILABLE_FLAG : Int32 = 0x0004

///|
const INFINITE_MS : Int32 = -1

///|
#cfg(platform="windows")
#borrow(handles)
extern "c" fn msg_wait_objects_ex(
  ncount : Int32,
  handles : Bytes,
  ms : Int32,
  wake_mask : Int32,
  flags : Int32,
) -> Int32 = "MsgWaitForMultipleObjectsEx"

///|
#cfg(not(platform="windows"))
extern "c" fn usleep_ffi(usec : Int32) -> Int32 = "usleep"

///|
#cfg(platform="windows")
fn wait_native_events(timeout_ms : Int32?) -> Unit {
  let ms = match timeout_ms {
    Some(m) => if m < 0 { 0 } else { m }
    None => INFINITE_MS
  }
  let _ = msg_wait_objects_ex(
    0,
    b"",
    ms,
    QS_ALLINPUT_MASK,
    MWMO_INPUTAVAILABLE_FLAG,
  )
}

///|
#cfg(not(platform="windows"))
fn wait_native_events(timeout_ms : Int32?) -> Unit {
  let slice_ms : Int32 = match timeout_ms {
    Some(m) => if m <= 0 { 0 } else if m > 40 { 40 } else { m }
    None => 40
  }
  if slice_ms > 0 {
    let _ = usleep_ffi(slice_ms * 1000)
  }
}

///|
fn min_timeout(a : Int32?, b : Int32?) -> Int32? {
  match (a, b) {
    (Some(x), Some(y)) => Some(if x < y { x } else { y })
    (Some(x), None) => Some(x)
    (None, Some(y)) => Some(y)
    (None, None) => None
  }
}

///|
struct WinLoop {
  mut host : @ui.WindowHost?
}

///|
fn WinLoop::new() -> WinLoop {
  { host: None, }
}

///|
impl @external_loop.ExternalEventLoop for WinLoop with fn poll(self, timeout?) {
  self.poll(timeout)
}

///|
impl @external_loop.ExternalEventLoop for WinLoop with fn get_wakeup_callback_for_foreign_thread(
  _self,
) {
  () => @kit.wake()
}

///|
impl @external_loop.ExternalEventLoop for WinLoop with fn terminate(self) {
  self.terminate()
}

///|
fn WinLoop::poll(self : WinLoop, timeout : Int32?) -> Unit {
  match self.host {
    Some(host) => {
      host.pump()
      let eff = min_timeout(timeout, host.wake_delay())
      let do_wait = match eff {
        Some(ms) => ms > 0
        None => true
      }
      if do_wait {
        wait_native_events(eff)
        host.pump()
      }
    }
    None => ()
  }
}

///|
fn WinLoop::terminate(self : WinLoop) -> Unit {
  match self.host {
    Some(host) => host.free()
    None => ()
  }
  self.host = None
}
