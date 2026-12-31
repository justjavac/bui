// Whitebox tests for the `BUI_PROFILE` frame profiler helpers.

///|
test "prof_build_phase subtracts cascade and clamps negative" {
  assert_eq(prof_build_phase(2.0, 0.5), 1.5)
  assert_eq(prof_build_phase(0.5, 2.0), 0.0)
  assert_eq(prof_build_phase(1.0, 1.0), 0.0)
}

///|
test "prof_batch_ready uses the upstream 60-frame cadence" {
  assert_false(prof_batch_ready(0))
  assert_false(prof_batch_ready(59))
  assert_true(prof_batch_ready(60))
  assert_true(prof_batch_ready(61))
}

///|
test "prof_frame_begin is a no-op when profiling is disabled" {
  let saved = g_prof.mode
  g_prof.mode = 0
  g_prof.frame_active = false
  assert_false(prof_frame_begin())
  assert_false(g_prof.frame_active)
  g_prof.mode = saved
}

///|
test "prof_frame_begin skips nested frames" {
  let saved_mode = g_prof.mode
  let saved_active = g_prof.frame_active
  g_prof.mode = 1
  g_prof.frame_active = true
  assert_false(prof_frame_begin())
  g_prof.mode = saved_mode
  g_prof.frame_active = saved_active
}
