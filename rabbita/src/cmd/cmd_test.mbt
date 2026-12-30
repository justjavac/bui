// Tests for @cmd: op/runner extension model, Debug repr and the async bridge.

///|
priv struct MockCtx {
  log : Array[String]
}

///|
impl @cmd.Context for MockCtx with fn get_base_uri(_self) -> String {
  "mock://"
}

///|
impl @cmd.Context for MockCtx with fn inject_url_changed(_self, url : String) -> @cmd.Cmd {
  let _ = url
  @cmd.none
}

///|
impl @cmd.Context for MockCtx with fn inject_url_request(_self, url : String) -> @cmd.Cmd {
  let _ = url
  @cmd.none
}

///|
impl @cmd.Scheduler for MockCtx with fn queue_command(self, cmd : @cmd.Cmd) -> Unit {
  let _ = (self, cmd)
  ()
}

///|
impl @cmd.Scheduler for MockCtx with fn set_url_changed_injector(
  _self,
  _injector : @cmd.Injector[String]
) -> Unit {
  ()
}

///|
impl @cmd.Scheduler for MockCtx with fn set_url_request_injector(
  _self,
  _injector : @cmd.Injector[String]
) -> Unit {
  ()
}

///|
test "run_async bridges async closures to sync code" {
  let v = @cmd.run_async(async fn() { 40 + 2 })
  inspect(v, content="42")
}

///|
test "run_async can be called repeatedly" {
  let mut total = 0
  for i = 1; i <= 3; i = i + 1 {
    total += @cmd.run_async(async fn() { i * 10 })
  }
  inspect(total, content="60")
}

///|
test "Op invoke handlers return Ready, AfterLayout and fall back to Unhandled" {
  let ran : Ref[Int] = Ref(0)
  let op = @cmd.Op::Op()
  op.on_invoke(fn(ext : @cmd.Extension, _ctx : &@cmd.Context) -> @cmd.OpCont[@cmd.Cmd] raise @cmd.Unhandled {
    match ext {
      @cmd.LegacyEffect(_, _) => {
        ran.val = ran.val + 1
        @cmd.Ready(@cmd.custom_cmd(fn(_sched) { ran.val = ran.val + 10 }))
      }
      _ => raise @cmd.Unhandled
    }
  })
  let ctx : MockCtx = { log: [] }
  let runner = @cmd.runner(op)
  let legacy = @cmd.custom_cmd(fn(_sched) { () })
  let tasks = legacy.flatten()
  let scheduled : Ref[@cmd.Cmd] = Ref(@cmd.none)
  match runner.invoke(tasks[0].1, ctx) {
    @cmd.Ready(c) => scheduled.val = c
    _ => inspect("unexpected", content="Ready")
  }
  inspect(ran.val, content="1")
  // a handler that returns AfterLayout for any extension
  let op2 = @cmd.Op::Op()
  op2.on_invoke(fn(_ext : @cmd.Extension, _ctx : &@cmd.Context) -> @cmd.OpCont[@cmd.Cmd] raise @cmd.Unhandled {
    @cmd.AfterLayout(fn() {
      ran.val = ran.val + 100
      @cmd.none
    })
  })
  let after = @cmd.runner(op2).invoke(tasks[0].1, ctx)
  match after {
    @cmd.AfterLayout(f) => {
      let _ = f()
      ()
    }
    _ => inspect("unexpected", content="AfterLayout")
  }
  inspect(ran.val, content="101")
  // an unhandled extension surfaces as `Unhandled`
  let d = @cmd.delay(@cmd.none, 1).flatten()
  let got_unhandled = try {
    let _ = runner.invoke(d[0].1, ctx)
    false
  } catch {
    @cmd.Unhandled => true
  }
  inspect(got_unhandled, content="true")
}

///|
test "flatten, Debug repr and Emit::map" {
  let cmd = @cmd.batch([
    @cmd.none,
    @cmd.delay(@cmd.custom_cmd(fn(_sched) { () }), 10),
    @cmd.batch([@cmd.none]),
  ])
  inspect(cmd.flatten().length(), content="1")
  let repr = cmd.to_repr().to_string()
  inspect(repr.length() > 0, content="true")
  let emit : @cmd.Emit[Int] = @cmd.Emit(fn(x : Int) -> @cmd.Cmd {
    let _ = x
    @cmd.none
  })
  let mapped = emit.map(fn(s : String) -> Int { s.length() })
  inspect(mapped.run("abc").flatten().length(), content="0")
}
