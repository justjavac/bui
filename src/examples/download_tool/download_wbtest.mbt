// Unit tests for the download tool: pure helpers, reducer, TEA subscriptions
// and headless UI interaction (no network required — safe on all platforms).

///|
test "is_valid_http_url accepts http(s) and rejects bad input" {
  assert_true(is_valid_http_url("http://127.0.0.1:8080/a.bin"))
  assert_true(is_valid_http_url("  https://example.com/file.zip?q=1  "))
  assert_true(is_valid_http_url("http://例子.测试/文件.bin"))
  assert_true(!is_valid_http_url("ftp://example.com/a"))
  assert_true(!is_valid_http_url("http://"))
  assert_true(!is_valid_http_url("http:///nohost"))
  assert_true(!is_valid_http_url("http://bad host/a.bin"))
  assert_true(!is_valid_http_url("file:///etc/passwd"))
  assert_true(!is_valid_http_url(""))
}

///|
test "filename_from_url decodes, honours override and blocks traversal" {
  assert_eq(
    filename_from_url(
      "https://example.com/a/b/report%20final.pdf?token=1", "fb.bin",
    ),
    "report final.pdf",
  )
  assert_eq(
    filename_from_url(
      "https://example.com/download?filename=my%20file.zip&x=2", "fb.bin",
    ),
    "my file.zip",
  )
  assert_eq(
    filename_from_url("https://example.com/download?filename=a+b.zip", "fb.bin"),
    "a b.zip",
  )
  assert_eq(
    filename_from_url("https://example.com/files/a+b.zip", "fb.bin"),
    "a+b.zip",
  )
  assert_eq(
    filename_from_url("https://example.com/files/中 文.bin", "fb.bin"),
    "中 文.bin",
  )
  assert_eq(
    filename_from_url(
      "https://example.com/a?filename=x.bin#frag?filename=evil.bin", "fb.bin",
    ),
    "x.bin",
  )
  assert_eq(filename_from_url("https://example.com/a/b/", "fb.bin"), "fb.bin")
  let evil = filename_from_url(
    "https://example.com/%2e%2e%2f%2e%2e%2fescape.bat", "fb.bin",
  )
  assert_true(
    !evil.contains("/") && !evil.contains("\\") && !evil.has_prefix("."),
  )
  assert_eq(sanitize_filename("..", "fb.bin"), "fb.bin")
  assert_eq(sanitize_filename("a<b>:c?d.bin", "fb"), "a_b__c_d.bin")
  assert_eq(sanitize_filename("  .hidden.dat  ", "fb"), "hidden.dat")
}

///|
test "formatting and limit parsing helpers" {
  assert_eq(fmt_bytes(512.0), "512 B")
  assert_eq(fmt_bytes(1024.0), "1.0 KB")
  assert_eq(fmt_bytes(1048576.0), "1.0 MB")
  assert_eq(fmt_speed(2097152.0), "2.0 MB/s")
  assert_eq(fmt_eta(0.0, 10485760.0, 1048576.0), "10s")
  assert_eq(fmt_eta(0.0, 10485760.0, 0.0), "--")
  assert_eq(progress_pct(50.0, 200.0), 25)
  assert_eq(progress_pct(300.0, 200.0), 100)
  assert_eq(progress_pct(1.0, 0.0), 0)
  assert_eq(parse_limit_kbps("0"), Some(0))
  assert_eq(parse_limit_kbps("2.5"), Some(2560))
  assert_eq(parse_limit_kbps("1024"), Some(1048576))
  assert_eq(parse_limit_kbps(""), Some(0))
  assert_eq(parse_limit_kbps("abc"), None)
  assert_eq(parse_limit_kbps("1024.5"), None)
  assert_eq(parse_limit_kbps("9999"), None)
}

///|
test "merge_snapshot computes smoothed speed and status transitions" {
  let m0 = {
    ..init_model(),
    tasks: [make_queued_task(1, 7, "http://localhost/a.bin", "a.bin")],
  }
  let s1 = [
    {
      slot: 7,
      state: 2,
      http_status: 200,
      err_code: 0,
      win32_err: 0,
      downloaded: 153600.0,
      total: 1024000.0,
    },
  ]
  let m1 = merge_snapshot(m0, s1, 10.0)
  assert_eq(m1.tasks[0].status, RowStatus::Downloading)
  assert_eq(progress_pct(m1.tasks[0].downloaded, m1.tasks[0].total), 15)
  let s2 = [{ ..s1[0], downloaded: 153600.0 + 51200.0, }]
  let m2 = merge_snapshot(m1, s2, 10.15)
  assert_true(m2.tasks[0].speed_bps > 200000.0)
  let s3 = [{ ..s2[0], state: 4, downloaded: 1024000.0, }]
  let m3 = merge_snapshot(m2, s3, 10.3)
  assert_eq(m3.tasks[0].status, RowStatus::Completed)
  assert_eq(m3.tasks[0].speed_bps, 0.0)
}

///|
test "pure reducer guards terminal states, stale retries and orphan starts" {
  let dummy = @cmd.Emit(fn(_msg : Msg) -> @cmd.Cmd { @cmd.none })

  // Invalid URL never creates a task.
  let (m_bad, _) = start_new_url(init_model(), "not-a-url", "dl", dummy)
  assert_eq(m_bad.tasks.length(), 0)
  assert_true(m_bad.notice.contains("Invalid URL"))

  // Pausing/canceling terminal rows is a no-op.
  let m_done = {
    ..init_model(),
    tasks: [
      {
        ..make_queued_task(1, 5, "http://x/a", "a"),
        status: RowStatus::Completed,
      },
    ],
  }
  let (m_p, _) = update(m_done, Msg::Pause(1), dummy)
  assert_eq(m_p, m_done)
  let (m_c, _) = update(m_done, Msg::Cancel(1), dummy)
  assert_eq(m_c, m_done)

  // A delayed resume retry must not revive a row the user already paused/cancelled.
  let m_resuming = {
    ..init_model(),
    tasks: [
      {
        ..make_queued_task(1, 5, "http://x/a", "a"),
        status: RowStatus::Queued,
      },
    ],
  }
  let (m_paused, _) = update(m_resuming, Msg::Pause(1), dummy)
  assert_eq(m_paused.tasks[0].status, RowStatus::Paused)
  let (m_after_retry, _) = update(
    m_paused,
    Msg::ResumeAttempt(1, false, 1),
    dummy,
  )
  assert_eq(m_after_retry, m_paused)
  let (m_missing_row, _) = update(
    m_resuming,
    Msg::ResumeAttempt(99, false, 1),
    dummy,
  )
  assert_eq(m_missing_row, m_resuming)

  // TaskStarted arriving after its row was removed leaves model unchanged.
  let (m_orphan, _) = update(m_done, Msg::TaskStarted(99, 3), dummy)
  assert_eq(m_orphan, m_done)

  // Sample preview rows are interactive locally without subscriptions.
  let (ms, _) = update(init_model(), Msg::LoadSamples, dummy)
  assert_eq(ms.tasks.length(), 4)
  assert_true(subscriptions(ms, dummy).to_map(filter_global=false).is_empty())
  let (mp, _) = update(ms, Msg::Pause(1), dummy)
  assert_eq(mp.tasks[0].status, RowStatus::Paused)
  let (mr, _) = update(mp, Msg::Resume(1), dummy)
  assert_eq(mr.tasks[0].status, RowStatus::Downloading)
  let (mt, _) = update(mr, Msg::Retry(4), dummy)
  assert_eq(mt.tasks[3].status, RowStatus::Downloading)

  // With active non-simulated work the `every` subscription is present.
  let m_active = {
    ..init_model(),
    tasks: [make_queued_task(1, 3, "http://x/a", "a")],
  }
  assert_true(
    !subscriptions(m_active, dummy).to_map(filter_global=false).is_empty(),
  )
}

///|
test "headless UI renders sample cards and reacts to real button clicks" {
  @ui.reset_runtime()
  let m0 = { ..init_model(), dir: "_unused_test_dir", }
  let app = @ui.elmish(model=m0, view~, update~, subscriptions~)
  let s = app.mount_headless(width=1040, height=780)
  assert_true(s.has_text("No downloads yet"))
  match s.bounds("btn-samples") {
    Some((x, y, w, h)) => {
      assert_true(s.click(x + w / 2.0, y + h / 2.0))
      s.tick(1)
    }
    None => fail("btn-samples bounds not found")
  }
  assert_true(s.has_text("ubuntu-24.04-desktop.iso"))
  assert_true(s.has_text("DOWNLOADING"))
  assert_true(s.has_text("PAUSED"))
  assert_true(s.has_text("DONE"))
  assert_true(s.has_text("HTTP 404"))

  // Pause first sample row through its own Pause button.
  match s.bounds("pause-1") {
    Some((x, y, w, h)) => {
      let _ = s.click(x + w / 2.0, y + h / 2.0)
      s.tick(1)
    }
    None => fail("pause-1 bounds not found")
  }
  assert_true(s.has_text("Paused ubuntu"))

  // Typing an invalid URL into the real input and clicking Add keeps tasks pure.
  match s.bounds("url-input") {
    Some((x, y, w, h)) => {
      let _ = s.click(x + w / 2.0, y + h / 2.0)
    }
    None => fail("url-input bounds not found")
  }
  ignore(s.focus_id("url-input"))
  for c in "ftp://bad" {
    let ks = c.to_string()
    let _ = s.key(ks, ks, 0)
  }
  s.tick(1)
  match s.bounds("btn-add") {
    Some((x, y, w, h)) => {
      let _ = s.click(x + w / 2.0, y + h / 2.0)
      s.tick(1)
    }
    None => fail("btn-add bounds not found")
  }
  assert_true(
    s.has_text("Invalid URL: please enter a valid http:// or https:// address"),
  )
  assert_true(s.has_text("ubuntu-24.04-desktop.iso"))

  s.free()
  dl_shutdown()
  @ui.reset_runtime()
  @kit.text_sync()
}
