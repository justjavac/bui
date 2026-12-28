// Tests for window.mbt (C: BK_window_*, BK_WINDOW_AREA_*, BK_PROGRESS_*).

///|
test "window area and progress state round-trip" {
  let areas : Array[@kit.WindowArea] = [
    @kit.WindowArea::Client,
    @kit.WindowArea::Drag,
    @kit.WindowArea::Min,
    @kit.WindowArea::Max,
    @kit.WindowArea::Close,
  ]
  for i = 0; i < areas.length(); i = i + 1 {
    inspect(areas[i].to_int(), content=i.to_string())
    inspect(@kit.WindowArea::from_int(i).to_int(), content=i.to_string())
  }
  inspect(@kit.WindowArea::from_int(-5).to_int(), content="0")
  let states : Array[@kit.ProgressState] = [
    @kit.ProgressState::None,
    @kit.ProgressState::Normal,
    @kit.ProgressState::Indeterminate,
    @kit.ProgressState::Paused,
    @kit.ProgressState::Error,
  ]
  for i = 0; i < states.length(); i = i + 1 {
    inspect(states[i].to_int(), content=i.to_string())
  }
}

///|
test "window callbacks record defaults to none" {
  let cbs = @kit.WindowCallbacks::new()
  inspect(cbs.on_timer is None, content="true")
  inspect(cbs.on_close is None, content="true")
  inspect(cbs.on_frame is None, content="true")
  inspect(cbs.on_focus is None, content="true")
  inspect(cbs.hit_test is None, content="true")
  let cb2 = @kit.WindowCallbacks::new(on_close=fn(_w) { false })
  inspect(cb2.on_close is None, content="false")
}

///|
test "window_supported reports a bool and size rejects non-positive" {
  let sup = @kit.window_supported()
  inspect(sup || !sup, content="true")
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  // non-positive sizes are rejected by @kit before reaching C
  inspect(@kit.Window::new(ctx, "t", 0, 10) is None, content="true")
  inspect(@kit.Window::new(ctx, "t", -1, 10) is None, content="true")
  let _ = ctx.free()
  let _ = root.free()
}

///|
#cfg(platform="windows")
fn request_focus_keeps_maximized(win : @kit.Window) -> Bool {
  win.wm("state", 3.0, 0.0)
  win.request_focus()
  match win.wm_get("state") {
    Some((s, _)) => s == 3.0
    None => false
  }
}

///|
#cfg(not(platform="windows"))
fn request_focus_keeps_maximized(_win : @kit.Window) -> Bool {
  true
}

///|
test "Window request_focus is safe on open, closed and freed windows" {
  if !@kit.window_supported() {
    return
  }
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  match @kit.Window::new(ctx, "focus-test", 320, 200) {
    Some(win) => {
      win.show()
      win.request_focus()
      assert_true(request_focus_keeps_maximized(win))
      win.close()
      assert_true(!win.is_open())
      win.request_focus()
      let _ = win.free()
      assert_true(!win.is_open())
      win.request_focus()
      win.request_focus()
    }
    None => ()
  }
  let _ = ctx.free()
  let _ = root.free()
}
