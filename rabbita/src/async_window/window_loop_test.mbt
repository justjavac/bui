// Blackbox tests for `@async_window` from an external package's perspective.

///|
fn[T : @external_loop.ExternalEventLoop] check_external_loop_impl(v : T) -> Unit {
  let _ = v.get_wakeup_callback_for_foreign_thread()
}

///|
test "WindowEventLoop satisfies exported ExternalEventLoop trait impl" {
  let l : @async_window.WindowEventLoop = @async_window.WindowEventLoop::new()
  check_external_loop_impl(l)
  // Unattached `poll` returns immediately for any timeout and `terminate` is idempotent.
  l.poll(timeout=0)
  l.poll(timeout=25)
  l.poll()
  l.terminate()
  l.terminate()
}

///|
test "WindowEventLoop manual attach_host polls and releases host safely" {
  if !@kit.window_supported() {
    return
  }
  let app = @ui.App::new(fn() -> @ui.Val[@ui.Html] {
    @ui.Val::constant(
      @ui.canvas("async-window-loop-test", fn(_r, _w, _h, _x, _y) { () }),
    )
  })
  match app.mount_window(title="loop-attach-test", width=320, height=200) {
    Some(host) => {
      let l = @async_window.WindowEventLoop::new()
      l.attach_host(host)
      let s : @ui.Session = host.session()
      ignore(s.text_input_focused())
      host.request_focus()
      host.request_repaint()
      l.poll(timeout=0)
      assert_true(host.is_open())
      host.close()
      assert_true(!host.is_open())
      l.poll(timeout=0)
      host.request_focus()
      l.terminate()
      l.terminate()
      assert_true(!host.is_open())
      host.request_focus()
    }
    None => ()
  }
}

///|
test "WindowEventLoop foreign wake closure signals loop event" {
  if !@kit.window_supported() {
    return
  }
  assert_true(@kit.external_loop_wake_init())
  let app = @ui.App::new(fn() -> @ui.Val[@ui.Html] {
    @ui.Val::constant(
      @ui.canvas("async-window-wake-test", fn(_r, _w, _h, _x, _y) { () }),
    )
  })
  match app.mount_window(title="loop-wake-test", width=320, height=200) {
    Some(host) => {
      let l = @async_window.WindowEventLoop::new()
      l.attach_host(host)
      for _ in 0..<8 {
        if @kit.external_loop_wait(0) != 0 {
          break
        }
      }
      let cb = @external_loop.ExternalEventLoop::get_wakeup_callback_for_foreign_thread(
        l,
      )
      cb()
      // Pump messages before waiting (must not swallow the kernel event on
      // Windows or the self-pipe byte on POSIX).
      l.poll(timeout=0)
      let r_after_pump = @kit.external_loop_wait(0)
      assert_true(r_after_pump == 0 || r_after_pump == 1)
      l.poll(timeout=0)
      l.poll(timeout=25)
      host.close()
      l.terminate()
      l.terminate()
      assert_true(!host.is_open())
    }
    None => ()
  }
}

///|
test "WindowHost request_focus is safe while open and after close or free" {
  if !@kit.window_supported() {
    return
  }
  let app = @ui.App::new(fn() -> @ui.Val[@ui.Html] {
    @ui.Val::constant(
      @ui.canvas("window-host-focus-test", fn(_r, _w, _h, _x, _y) { () }),
    )
  })
  match app.mount_window(title="focus-host-test", width=320, height=200) {
    Some(host) => {
      assert_true(host.is_open())
      host.request_focus()
      let s : @ui.Session = host.session()
      ignore(s.text_input_focused())
      host.close()
      assert_true(!host.is_open())
      host.request_focus()
      host.free()
      assert_true(!host.is_open())
      host.request_focus()
      host.request_focus()
    }
    None => ()
  }
}

///|
test "WindowHost close listener fires once on close and is cleared by free" {
  if !@kit.window_supported() {
    return
  }
  let app = @ui.App::new(fn() -> @ui.Val[@ui.Html] {
    @ui.Val::constant(
      @ui.canvas("window-host-close-listener-test", fn(_r, _w, _h, _x, _y) {
        ()
      }),
    )
  })
  match app.mount_window(title="close-listener-test", width=320, height=200) {
    Some(host) => {
      let calls = Ref(0)
      host.set_close_listener(Some(fn() { calls.val = calls.val + 1 }))
      host.close()
      assert_eq(calls.val, 1)
      assert_true(!host.is_open())
      // Closing an already-closed window does not fire the listener again.
      host.close()
      assert_eq(calls.val, 1)
      // A replacement listener is not invoked by free() nor by later calls.
      let replacement = Ref(0)
      host.set_close_listener(
        Some(fn() { replacement.val = replacement.val + 1 }),
      )
      host.free()
      assert_eq(replacement.val, 0)
      host.set_close_listener(
        Some(fn() { replacement.val = replacement.val + 1 }),
      )
      host.close()
      assert_eq(replacement.val, 0)
    }
    None => ()
  }
}

///|
test "WindowHost cleared close listener is not invoked" {
  if !@kit.window_supported() {
    return
  }
  let app = @ui.App::new(fn() -> @ui.Val[@ui.Html] {
    @ui.Val::constant(
      @ui.canvas("window-host-close-listener-clear-test", fn(
        _r,
        _w,
        _h,
        _x,
        _y,
      ) {
        ()
      }),
    )
  })
  match
    app.mount_window(title="close-listener-clear-test", width=320, height=200) {
    Some(host) => {
      let calls = Ref(0)
      host.set_close_listener(Some(fn() { calls.val = calls.val + 1 }))
      host.set_close_listener(None)
      host.close()
      assert_eq(calls.val, 0)
      // Setting a listener on an already-closed window does not fire it.
      host.set_close_listener(Some(fn() { calls.val = calls.val + 1 }))
      assert_eq(calls.val, 0)
      host.free()
      assert_eq(calls.val, 0)
    }
    None => ()
  }
}
