// Blackbox tests for `WindowHost::post_cmd` (coroutine / external loop command bridge).

///|
enum WpcMsg {
  Inc
  Add(Int)
  ArmTimer(Int)
}

///|
test "WindowHost post_cmd runs elmish messages FIFO, arms timers and is safe after free" {
  if !@kit.window_supported() {
    return
  }
  let saved_emit : Ref[@ui.Emit[WpcMsg]?] = Ref(None)
  let seen : Ref[Int] = Ref(0)
  let app = @ui.elmish(
    model=0,
    update=fn(n : Int, msg : WpcMsg, _emit : @ui.Emit[WpcMsg]) -> (Int, @ui.Cmd) {
      match msg {
        WpcMsg::Inc => {
          seen.val = n + 1
          (n + 1, @ui.none)
        }
        WpcMsg::Add(k) => {
          seen.val = n + k
          (n + k, @ui.none)
        }
        WpcMsg::ArmTimer(ms) => (n, @ui.delay(@ui.none, ms))
      }
    },
    view=fn(_n : Int, emit : @ui.Emit[WpcMsg]) -> @ui.Html {
      saved_emit.val = Some(emit)
      @ui.canvas("wpc-canvas", fn(_r, _w, _h, _x, _y) { () })
    },
  )
  match app.mount_window(title="wpc-post-cmd", width=320, height=200) {
    Some(host) => {
      assert_true(host.is_open())
      let emit = saved_emit.val.unwrap()
      host.post_cmd(emit(WpcMsg::Inc))
      assert_true(seen.val == 1)
      host.post_cmd(emit(WpcMsg::Add(5)))
      host.post_cmd(@ui.batch([emit(WpcMsg::Add(10)), emit(WpcMsg::Inc)]))
      assert_true(seen.val == 17)
      host.post_cmd(emit(WpcMsg::ArmTimer(3000)))
      match host.wake_delay() {
        Some(ms) => assert_true(ms >= 1 && ms <= 3000)
        None => assert_true(false)
      }
      host.pump()
      host.pump()
      host.session().tick(3500)
      assert_true(host.session().width() > 0)
      host.close()
      assert_true(!host.is_open())
      host.free()
      assert_true(!host.is_open())
      host.post_cmd(emit(WpcMsg::Add(1000)))
      host.post_cmd(@ui.none)
      assert_true(seen.val == 17)
    }
    None => ()
  }
}

///|
async test "spawn_bg coroutine delivers via WindowHost post_cmd and closes host cleanly" {
  if !@kit.window_supported() {
    return
  }
  let seen : Ref[Int] = Ref(0)
  let failed : Ref[Bool] = Ref(false)
  let emit_ref : Ref[@ui.Emit[LoopWpcMsg]?] = Ref(None)
  let app = @ui.elmish(
    model=0,
    update=fn(n : Int, msg : LoopWpcMsg, _emit : @ui.Emit[LoopWpcMsg]) -> (Int, @ui.Cmd) {
      match msg {
        LoopWpcMsg::Inc => {
          let next = n + 1
          seen.val = next
          (next, @ui.none)
        }
      }
    },
    view=fn(_n : Int, emit : @ui.Emit[LoopWpcMsg]) -> @ui.Html {
      emit_ref.val = Some(emit)
      @ui.canvas("loop-post-canvas", fn(_r, _w, _h, _x, _y) { () })
    },
  )
  match app.mount_window(title="loop-post-cmd-test", width=320, height=200) {
    Some(host) => {
      @async.with_task_group(async fn(group : @async.TaskGroup) -> Unit {
        group.spawn_bg(async fn() -> Unit {
          match emit_ref.val {
            Some(emit) => {
              host.post_cmd(emit(LoopWpcMsg::Inc))
              host.post_cmd(emit(LoopWpcMsg::Inc))
              if seen.val != 2 {
                failed.val = true
              }
            }
            None => failed.val = true
          }
          host.close()
        })
        let mut spins = 0
        while host.is_open() && spins < 300 {
          host.pump()
          spins += 1
          @async.sleep(10)
        }
      })
      assert_true(!host.is_open())
      host.free()
    }
    None => ()
  }
  assert_false(failed.val)
  assert_true(seen.val == 2)
}

///|
priv enum LoopWpcMsg {
  Inc
}
