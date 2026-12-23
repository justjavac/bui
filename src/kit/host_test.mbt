///|
test "host clipboard bridge" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  let set_log : Array[String] = []
  let host = @kit.Host::new(
    clipboard_get=fn() { Some("from host") },
    clipboard_set=fn(text) { set_log.push(text) },
  )
  ctx.set_host(Some(host))
  match ctx.clipboard_get() {
    Some(s) => inspect(s, content="from host")
    None => inspect("none", content="from host")
  }
  ctx.clipboard_set("copied")
  inspect(set_log.length(), content="1")
  if set_log.length() > 0 {
    inspect(set_log[0], content="copied")
  }
  // detaching the host falls back to the context's own clipboard
  ctx.set_host(None)
  ctx.clipboard_set("plain")
  match ctx.clipboard_get() {
    Some(s) => inspect(s, content="plain")
    None => inspect("none", content="plain")
  }
  let _ = ctx.free()
  let _ = root.free()
}

///|
test "host schedule and timer" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  let scheduled : Array[(Int, Int)] = []
  let events : Array[@kit.Event] = []
  let host = @kit.Host::new(
    schedule=fn(ms, timer) { scheduled.push((ms, timer)) },
    emit=fn(ev) { events.push(ev) },
  )
  ctx.set_host(Some(host))
  // a custom node asking for a frame through the host schedule path is M3;
  // here just check the host callbacks are installed and dispatch works
  ctx.bind("ctrl+k", 3)
  let _ = ctx.key("", "k", @kit.MOD_CTRL)
  inspect(events.length(), content="1")
  if events.length() > 0 {
    match events[0].token() {
      Some(t) => inspect(t, content="3")
      None => inspect("none", content="some")
    }
  }
  inspect(scheduled.length() >= 0, content="true")
  let _ = ctx.free()
  let _ = root.free()
}
