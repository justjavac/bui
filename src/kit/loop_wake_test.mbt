// Blackbox tests for `@kit` external event-loop wake/wait wrappers.

///|
test "kit external loop wake survives pump and is consumed once" {
  assert_true(@kit.external_loop_wake_init())
  // Drain any wake left pending by another test sharing the process-wide object.
  let _ = @kit.external_loop_wait(0)
  let _ = @kit.pump()
  @kit.external_loop_wake_signal()
  // A message pump before waiting cannot swallow the wake (kernel event on
  // Windows, self-pipe byte on POSIX).
  let _ = @kit.pump()
  assert_eq(@kit.external_loop_wait(2000), 0)
  // The pending wake was consumed exactly once: the next wait times out.
  assert_eq(@kit.external_loop_wait(40), 258)
}

///|
test "kit external loop wait with zero timeout polls without blocking" {
  assert_true(@kit.external_loop_wake_init())
  let _ = @kit.external_loop_wait(0)
  assert_eq(@kit.external_loop_wait(0), 258)
  @kit.external_loop_wake_signal()
  assert_eq(@kit.external_loop_wait(0), 0)
}
