// White-box tests for window-loop wake scheduling and monotonic clock source.

///|
test "window_wake_delay sleeps when idle and paces animations at 16ms" {
  assert_true(window_wake_delay(false, None, None) is None)
  assert_eq(window_wake_delay(true, None, None), Some(16))
  assert_eq(window_wake_delay(true, Some(5), None), Some(5))
  assert_eq(window_wake_delay(true, None, Some(40)), Some(16))
}

///|
test "window_wake_delay picks earliest timer without active animations" {
  assert_eq(window_wake_delay(false, Some(250), None), Some(250))
  assert_eq(window_wake_delay(false, None, Some(120)), Some(120))
  assert_eq(window_wake_delay(false, Some(300), Some(80)), Some(80))
  assert_eq(window_wake_delay(false, Some(0), Some(50)), Some(1))
  assert_eq(window_wake_delay(false, Some(-5), None), Some(1))
}

///|
test "window monotonic clock advances in real time" {
  let t0 = window_clock_ms_ffi()
  let mut x = 0
  for i = 0; i < 1000000; i = i + 1 {
    x = x + i % 7
  }
  assert_true(x >= 0)
  let t1 = window_clock_ms_ffi()
  assert_true(t1 - t0 >= 0)
}

///|
test "min timer helpers track scheduled delay and every entries" {
  reset_runtime()
  assert_eq(min_delay_timer_ms(), None)
  assert_eq(min_every_ms(), None)
  run_cmd(@cmd.delay(@cmd.none, 200))
  run_cmd(@cmd.delay(@cmd.none, 90))
  assert_eq(min_delay_timer_ms(), Some(90))
  let _ = create_state(
    0,
    update=fn(m, _msg : Int32, _emit) { (m, @cmd.none) },
    subscriptions=fn(_m, _emit) { @sub.every(150, @cmd.none) },
  )
  assert_eq(min_every_ms(), Some(150))
  assert_true(
    window_wake_delay(false, min_delay_timer_ms(), min_every_ms()) == Some(90),
  )
  let _ = tick(90)
  assert_eq(min_delay_timer_ms(), Some(110))
  assert_eq(min_every_ms(), Some(60))
  reset_runtime()
  assert_eq(min_delay_timer_ms(), None)
  assert_eq(min_every_ms(), None)
}

///|
test "tick with negative ms does not push delay timers back" {
  reset_runtime()
  run_cmd(@cmd.delay(@cmd.none, 100))
  assert_eq(min_delay_timer_ms(), Some(100))
  assert_eq(now_ms(), 0)
  let _ = tick(-50)
  assert_eq(now_ms(), 0)
  assert_eq(min_delay_timer_ms(), Some(100))
  let _ = tick(50)
  assert_eq(now_ms(), 50)
  assert_eq(min_delay_timer_ms(), Some(50))
  reset_runtime()
}
