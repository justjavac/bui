// White-box tests for the pipeline demo.

///|
test "pipeline schedule and failure propagation" {
  let sch = schedule()
  assert_true(sch.length() == 8)
  assert_true(sch[0] == (0.0, 1.0))
  assert_true(sch[1] == (1.0, 3.0))
  assert_true(sch[3] == (1.0, 6.0))
  assert_true(sch[4] == (1.0, 5.0))
  assert_true(sch[5] == (6.0, 9.0))
  assert_true(sch[6] == (9.0, 11.0))
  assert_true(sch[7] == (11.0, 12.0))

  let st0 = states_at(0.0, false)
  assert_true(st0[0] is Running(_))
  assert_true(st0[1] is Queued)

  // Without failure all 8 succeed at t=12.
  let ok_end = states_at(12.0, false)
  for i = 0; i < ok_end.length(); i = i + 1 {
    assert_true(ok_end[i] is Done)
  }

  // With failure FLAKY (5: Test matrix) fails and 6,7 are skipped.
  let bad_end = states_at(12.0, true)
  assert_true(bad_end[4] is Done)
  assert_true(bad_end[5] is Failed)
  assert_true(bad_end[6] is Skipped)
  assert_true(bad_end[7] is Skipped)
}

///|
test "pipeline headless run completes and fails interactively" {
  @ui.reset_runtime()
  let app = pipeline_app()
  let sess = app.mount_headless(width=1210, height=620, theme=demo_theme())
  let story_dir = "_analysis/pipeline_wb_sb"
  let st = @demos.Story::new(sess, story_dir, 1210, 620)
  assert_true(st.click("run"))
  st.tick(8000)
  assert_true(st.has_text("Workflow succeeded"))
  assert_true(!st.has_text("Workflow failed: downstream jobs skipped"))

  // Now toggle fail checkbox and run again: fails and skips downstream.
  assert_true(st.click("fail-check"))
  assert_true(st.click("run"))
  st.tick(8000)
  assert_true(st.has_text("Workflow failed: downstream jobs skipped"))
  assert_true(st.has_text("1 test failed on macos-14"))
  sess.free()
  @kit.text_sync()
}
