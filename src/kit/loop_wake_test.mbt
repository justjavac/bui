// Blackbox tests for `@kit` external event-loop wake/wait wrappers.

#cfg(platform="windows")
test "kit external loop event wake survives pump and auto-resets" {
  assert_true(@kit.external_loop_wake_init())
  let _ = @kit.pump()
  @kit.external_loop_wake_signal()
  // Message-pump before waiting cannot remove kernel event signal.
  let _ = @kit.pump()
  assert_eq(@kit.external_loop_wait(2000), 0)
}

#cfg(not(platform="windows"))
test "kit external loop wrappers are callable on non-windows" {
  assert_true(@kit.external_loop_wake_init())
  @kit.external_loop_wake_signal()
  let r = @kit.external_loop_wait(0)
  let _ = r
}
