// Tests for shell.mbt (C: BK_shell_*, BK_tray_*, BK_notify,
// BK_recent_searches_*, BK_SHELL_* bits, BKShellCallbacks).

///|
test "shell feature bits match the raw mask" {
  let f = @kit.shell_features()
  let raw = f.to_int()
  inspect(((raw & 1) != 0) == f.tray(), content="true")
  inspect(((raw & 2) != 0) == f.notify(), content="true")
  inspect(((raw & 4) != 0) == f.progress(), content="true")
  inspect(((raw & 8) != 0) == f.recent(), content="true")
}

///|
test "shell callbacks install and clear without events" {
  let seen : Array[@kit.ShellEvent] = []
  @kit.shell_set_callbacks(Some(@kit.ShellCallbacks::new(fn(ev) { seen.push(ev) })))
  @kit.shell_set_callbacks(None)
  inspect(seen.length(), content="0")
}

///|
test "shell event payload helpers" {
  let ev : @kit.ShellEvent = {
    tray: None,
    kind: @kit.EventKind::Call,
    ref: 42UL,
    a: 1.0,
    b: 0.0,
  }
  match ev.token() {
    Some(t) => inspect(t, content="42")
    None => inspect("none", content="some")
  }
  let note : @kit.ShellEvent = {
    tray: None,
    kind: @kit.EventKind::Activate,
    ref: 0UL,
    a: 9.0,
    b: 0.0,
  }
  match note.notification_id() {
    Some(id) => inspect(id, content="9")
    None => inspect("none", content="some")
  }
  inspect(note.token() is None, content="true")
  inspect(ev.notification_id() is None, content="true")
  inspect(@kit.EventKind::from_int(@bui.BK_EV_CLICK).to_int() == @bui.BK_EV_CLICK, content="true")
}

///|
test "recent searches API accepts toggles and paths" {
  @kit.recent_searches_enable(false)
  @kit.recent_searches_enable(true)
  @kit.recent_searches_clear()
  let path = "kit_shell_test_recent_searches.txt"
  @kit.recent_searches_load(path)
  @kit.recent_searches_save(path)
  @kit.recent_searches_clear()
}

///|
test "app id setter is a no-op with an empty id" {
  @kit.shell_set_app_id("")
  @kit.shell_set_app_id("org.example.KitTest")
}
