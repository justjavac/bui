// Whitebox tests for cross-thread external event-loop wake/wait primitives.

///|
extern "c" fn wbtest_loop_now_ms_ffi() -> Double = "mbx_loop_wbtest_now_ms"

///|
extern "c" fn wbtest_loop_reset_event_ffi() -> Unit = "mbx_loop_wbtest_reset_event"

///|
extern "c" fn wbtest_loop_spawn_signal_thread_ffi(delay_ms : Int32) -> Unit = "mbx_loop_wbtest_spawn_signal_thread"

///|
test "loop wake survives message pump before wait" {
  assert_true(loop_wake_init())
  wbtest_loop_reset_event_ffi()
  let _ = window_pump()
  loop_wake_signal()
  // Simulate external loop pre-wait pump: message-based wakeups die here.
  let _ = window_pump()
  let t0 = wbtest_loop_now_ms_ffi()
  let r = loop_wait(2000)
  let dt = wbtest_loop_now_ms_ffi() - t0
  assert_eq(r, 0)
  assert_true(dt < 500.0)
}

///|
test "loop wait consumes pending wakes exactly once" {
  assert_true(loop_wake_init())
  wbtest_loop_reset_event_ffi()
  let _ = window_pump()
  // Two signals while one is still pending coalesce into a single wake.
  loop_wake_signal()
  loop_wake_signal()
  assert_eq(loop_wait(2000), 0)
  // No remaining signal: must time out after ~40 ms.
  let t0 = wbtest_loop_now_ms_ffi()
  let r2 = loop_wait(40)
  let dt = wbtest_loop_now_ms_ffi() - t0
  assert_eq(r2, 258)
  assert_true(dt >= 20.0)
}

///|
test "loop wait zero timeout never blocks" {
  assert_true(loop_wake_init())
  wbtest_loop_reset_event_ffi()
  let t0 = wbtest_loop_now_ms_ffi()
  assert_eq(loop_wait(0), 258)
  let dt = wbtest_loop_now_ms_ffi() - t0
  assert_true(dt < 50.0)
}

///|
test "loop wake signal from raw foreign C thread wakes wait promptly" {
  assert_true(loop_wake_init())
  wbtest_loop_reset_event_ffi()
  let _ = window_pump()
  let t0 = wbtest_loop_now_ms_ffi()
  wbtest_loop_spawn_signal_thread_ffi(80)
  let r = loop_wait(5000)
  let dt = wbtest_loop_now_ms_ffi() - t0
  assert_eq(r, 0)
  assert_true(dt >= 40.0)
  assert_true(dt < 1500.0)
}
