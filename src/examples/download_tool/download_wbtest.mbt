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

///|
fn dl_click_id(s : @ui.Session, id : String) -> Unit raise Failure {
  match s.bounds(id) {
    Some((x, y, w, h)) => {
      let _ = s.click(x + w / 2.0, y + h / 2.0)
      s.tick(4)
    }
    None => fail("missing clickable element: " + id)
  }
}

///|
test "Enter key queues URL once and ignores blank or invalid input" {
  let dummy = @cmd.Emit(fn(_msg : Msg) -> @cmd.Cmd { @cmd.none })
  let m0 = {
    ..init_model(),
    url_input: "https://example.com/releases/pkg.tar.gz",
    filter: FilterTab::Paused,
  }
  let (m1, _) = update(m0, Msg::UrlKey("Enter"), dummy)
  assert_eq(m1.tasks.length(), 1)
  assert_eq(m1.tasks[0].filename, "pkg.tar.gz")
  assert_eq(m1.url_input, "")
  assert_eq(m1.filter, FilterTab::All)

  // Repeat Enter after the field was cleared must not queue duplicates.
  let (m2, _) = update(m1, Msg::UrlKey("Enter"), dummy)
  assert_eq(m2.tasks.length(), 1)
  let (m3, _) = update(
    { ..m1, url_input: "   " },
    Msg::UrlKey("Return"),
    dummy,
  )
  assert_eq(m3.tasks.length(), 1)
  let (m4, _) = update(
    { ..m1, url_input: "ftp://example.com/a" },
    Msg::UrlKey("Enter"),
    dummy,
  )
  assert_eq(m4.tasks.length(), 1)
  assert_true(m4.notice.contains("Invalid URL"))

  // Typing other keys on UrlKey is a no-op; non-Enter keys are ignored.
  let (m5, _) = update(
    { ..init_model(), url_input: "https://example.com/a.zip" },
    Msg::UrlKey("a"),
    dummy,
  )
  assert_eq(m5.tasks.length(), 0)
}

///|
test "P hotkey toggles pause-all globally but stays quiet inside inputs" {
  @ui.reset_runtime()
  let app = @ui.elmish(model=init_model(), view~, update~, subscriptions~)
  let s = app.mount_headless(width=1040, height=780)
  dl_click_id(s, "btn-samples")
  assert_true(s.bounds("pause-1") is Some(_))
  assert_true(s.bounds("resume-1") is None)

  // Focus the URL input: pressing `p` types into the field and must not pause.
  dl_click_id(s, "url-input")
  assert_true(s.key("p", "p", 0))
  s.tick(4)
  assert_true(s.bounds("pause-1") is Some(_))
  assert_true(s.bounds("resume-1") is None)

  // Ctrl+P / Alt+P outside inputs are also ignored (modifier guard).
  let _ = s.click(4.0, 4.0)
  s.tick(4)
  let _ = s.key("p", "p", 2)
  s.tick(4)
  assert_true(s.bounds("pause-1") is Some(_))
  let _ = s.key("p", "p", 4)
  s.tick(4)
  assert_true(s.bounds("pause-1") is Some(_))

  // Plain P with no focused input pauses active rows; pressing again resumes.
  let _ = s.key("p", "p", 0)
  s.tick(4)
  assert_true(s.bounds("pause-1") is None)
  assert_true(s.bounds("resume-1") is Some(_))
  let _ = s.key("P", "P", 1)
  s.tick(4)
  assert_true(s.bounds("pause-1") is Some(_))
  assert_true(s.bounds("resume-1") is None)

  s.free()
  dl_shutdown()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "filter tabs and detail drawer switch cleanly in headless UI" {
  @ui.reset_runtime()
  let app = @ui.elmish(model=init_model(), view~, update~, subscriptions~)
  let s = app.mount_headless(width=1040, height=780)
  dl_click_id(s, "btn-samples")
  for id in ["task-1", "task-2", "task-3", "task-4"] {
    assert_true(s.bounds(id) is Some(_))
  }
  assert_true(!s.has_text("MODE"))

  // Expand one drawer at a time, then collapse it.
  dl_click_id(s, "detail-1")
  assert_true(s.has_text("MODE"))
  assert_true(s.has_text("URL"))
  assert_true(s.has_text("HTTP"))
  assert_true(s.has_text("DIR"))
  dl_click_id(s, "detail-2")
  assert_true(s.has_text("MODE"))
  dl_click_id(s, "detail-2")
  assert_true(!s.has_text("MODE"))

  // Paused filter keeps only sample key 2 (dataset-backup.tar.zst).
  dl_click_id(s, "filter-paused")
  assert_true(s.bounds("task-1") is None)
  assert_true(s.bounds("task-2") is Some(_))
  assert_true(s.bounds("task-3") is None)
  assert_true(s.bounds("task-4") is None)

  // Done and Failed filters isolate their respective rows.
  dl_click_id(s, "filter-done")
  assert_true(s.bounds("task-2") is None)
  assert_true(s.bounds("task-3") is Some(_))
  dl_click_id(s, "filter-failed")
  assert_true(s.bounds("task-3") is None)
  assert_true(s.bounds("task-4") is Some(_))

  // Adding a URL (via Enter in the focused input) resets filter to All.
  dl_click_id(s, "url-input")
  for c in "https://example.com/aurora.iso" {
    let ks = c.to_string()
    let _ = s.key(ks, ks, 0)
  }
  s.tick(4)
  let _ = s.key("Enter", "Enter", 0)
  s.tick(8)
  assert_true(s.has_text("aurora.iso"))
  assert_true(s.bounds("task-2") is Some(_))

  s.free()
  dl_shutdown()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "LoadSamples keys stay stable and speed histories stay bounded" {
  let dummy = @cmd.Emit(fn(_msg : Msg) -> @cmd.Cmd { @cmd.none })
  let (m1, _) = update(init_model(), Msg::LoadSamples, dummy)
  let (m2, _) = update(m1, Msg::LoadSamples, dummy)
  assert_eq(m2.tasks.length(), 4)
  for i = 0; i < 4; i = i + 1 {
    assert_eq(m2.tasks[i].key.to_int(), i + 1)
  }
  assert_true(m2.next_key >= 5)
  assert_true(m2.global_hist.length() > 0)

  // Non-simulated polling appends to bounded ring buffers on every snapshot.
  let mut m = {
    ..m2,
    tasks: [make_queued_task(1, 7, "http://localhost/a.bin", "a.bin")],
    last_poll_s: 10.0,
  }
  for i = 0; i < 120; i = i + 1 {
    let snap = [
      {
        slot: 7,
        state: 2,
        http_status: 200,
        err_code: 0,
        win32_err: 0,
        downloaded: i.to_double() * 65536.0,
        total: 20971520.0,
      },
    ]
    m = merge_snapshot(m, snap, 10.0 + i.to_double() * 0.25)
  }
  assert_eq(m.global_hist.length(), HIST_LEN)
  assert_true(m.task_hists.length() > 0)
  for (_k, h) in m.task_hists {
    assert_eq(h.length(), HIST_LEN)
  }
}

///|
test "late TaskStarted reconciles pre-slot Pause/Cancel and ignores sample keys" {
  let dummy = @cmd.Emit(fn(_msg : Msg) -> @cmd.Cmd { @cmd.none })

  // Pause pressed while slot is still -1: stays Paused once slot arrives.
  let (m0, _) = start_new_url(
    init_model(), "http://127.0.0.1:1/alpha.bin", "dl", dummy,
  )
  assert_eq(m0.tasks[0].slot, -1)
  let (m1, _) = update(m0, Msg::Pause(1), dummy)
  assert_eq(m1.tasks[0].status, RowStatus::Paused)
  let (m2, _) = update(m1, Msg::TaskStarted(1, 42), dummy)
  assert_eq(m2.tasks[0].slot, 42)
  assert_eq(m2.tasks[0].status, RowStatus::Paused)

  // Resume while slot is still -1 leaves the un-paused engine row Queued.
  let (mr1, _) = update(m1, Msg::Resume(1), dummy)
  assert_eq(mr1.tasks[0].status, RowStatus::Queued)
  let (mr2, _) = update(mr1, Msg::TaskStarted(1, 43), dummy)
  assert_eq(mr2.tasks[0].slot, 43)
  assert_eq(mr2.tasks[0].status, RowStatus::Queued)

  // Cancel pressed before slot assignment stays Canceled after slot arrival.
  let (mc1, _) = update(m0, Msg::Cancel(1), dummy)
  let (mc2, _) = update(mc1, Msg::TaskStarted(1, 44), dummy)
  assert_eq(mc2.tasks[0].status, RowStatus::Canceled)
  assert_eq(mc2.tasks[0].slot, 44)

  // Pool-full failure (slot < 0) marks row Failed and Retry queues fresh start.
  let (mf1, _) = update(m0, Msg::TaskStarted(1, -1), dummy)
  assert_eq(mf1.tasks[0].status, RowStatus::Failed)
  assert_eq(mf1.tasks[0].err_code, 2)
  let (mf2, _) = update(mf1, Msg::Retry(1), dummy)
  assert_eq(mf2.tasks[0].status, RowStatus::Queued)
  assert_eq(mf2.tasks[0].err_code, 0)

  // Late TaskStarted for a key now held by a simulated sample never overwrites
  // or attaches an engine slot to the preview row.
  let (ms, _) = update(m0, Msg::LoadSamples, dummy)
  assert_eq(ms.tasks.length(), 4)
  assert_true(ms.tasks[0].simulated && ms.tasks[0].slot == -1)
  let (ms2, _) = update(ms, Msg::TaskStarted(1, 77), dummy)
  assert_eq(ms2.tasks[0].slot, -1)
  assert_eq(ms2.tasks[0].status, RowStatus::Downloading)
}

///|
test "LoadSamples clears previous real rows and engine slots cleanly" {
  let dummy = @cmd.Emit(fn(_msg : Msg) -> @cmd.Cmd { @cmd.none })
  let m_real = {
    ..init_model(),
    tasks: [
      {
        ..make_queued_task(1, 5, "http://127.0.0.1:1/a.bin", "a.bin"),
        status: RowStatus::Downloading,
      },
      make_queued_task(2, -1, "http://127.0.0.1:1/b.bin", "b.bin"),
    ],
    next_key: 3,
    last_poll_s: 12.5,
  }
  let (m_s, _) = update(m_real, Msg::LoadSamples, dummy)
  assert_eq(m_s.tasks.length(), 4)
  assert_true(m_s.tasks.all(fn(t) { t.simulated && t.slot == -1 }))
  assert_true(m_s.next_key >= 5)
  assert_eq(m_s.last_poll_s, -1.0)
  assert_eq(m_s.filter, FilterTab::All)
}

///|
test "request URL cleaning and redirect fragment/query resolution" {
  assert_eq(
    request_url_clean("https://example.com/pkg/file.zip#section"),
    "https://example.com/pkg/file.zip",
  )
  assert_eq(
    request_url_clean("http://example.com?x=1#top"),
    "http://example.com/?x=1",
  )
  assert_eq(request_url_clean("http://example.com"), "http://example.com/")
  assert_eq(
    resolve_location("http://example.com/a/b?x=1#f", "#frag"),
    Some("http://example.com/a/b?x=1"),
  )
  assert_eq(
    resolve_location("http://example.com/a/b/c.zip", "next.zip#frag"),
    Some("http://example.com/a/b/next.zip"),
  )
  assert_eq(
    resolve_location("http://example.com", "?q=2"),
    Some("http://example.com/?q=2"),
  )
  assert_eq(
    parse_content_range_total("bytes */1048576"),
    1048576L,
  )
  assert_eq(parse_content_range_total("bytes */*"), -1L)
  assert_eq(parse_content_range_total("bad-header"), -1L)
}

///|
test "start_new_url deduplicates same-name downloads per directory" {
  let dummy = @cmd.Emit(fn(_msg : Msg) -> @cmd.Cmd { @cmd.none })
  let m0 = { ..init_model(), dir: "dl_a", }
  let (m1, _) = start_new_url(m0, "https://example.com/a/pkg.zip", "dl_a", dummy)
  assert_eq(m1.tasks[0].filename, "pkg.zip")
  assert_eq(m1.tasks[0].dir, "dl_a")
  let (m2, _) = start_new_url(
    m1, "https://mirror.example.com/b/pkg.zip", "dl_a", dummy,
  )
  assert_eq(m2.tasks[1].filename, "pkg (2).zip")
  let (m3, _) = start_new_url(
    m2, "https://other.example.com/pkg.zip", "dl_a", dummy,
  )
  assert_eq(m3.tasks[2].filename, "pkg (3).zip")
  // Different directory keeps original filename; a canceled row frees its name.
  let (m4, _) = start_new_url(
    m3, "https://example.com/a/pkg.zip", "dl_b", dummy,
  )
  assert_eq(m4.tasks[3].filename, "pkg.zip")
  let m_canc = {
    ..m1,
    tasks: [{ ..m1.tasks[0], status: RowStatus::Canceled }],
  }
  let (m5, _) = start_new_url(
    m_canc, "https://example.com/a/pkg.zip", "dl_a", dummy,
  )
  assert_eq(m5.tasks[m5.tasks.length() - 1].filename, "pkg.zip")
}

///|
test "pending resume survives stale engine Paused snapshot and retry cap settles" {
  let dummy = @cmd.Emit(fn(_msg : Msg) -> @cmd.Cmd { @cmd.none })
  let base_task = {
    ..make_queued_task(1, 5, "http://localhost/a.bin", "a.bin", dir="dl"),
    status: RowStatus::Paused,
    downloaded: 1048576.0,
    total: 4194304.0,
  }
  let m0 = { ..init_model(), tasks: [base_task], last_poll_s: 10.0 }
  // Resume optimistically marks row Queued; snapshot still reporting engine
  // Paused/Canceled must not revert it to Paused.
  let (m_res, _) = update(m0, Msg::Resume(1), dummy)
  assert_eq(m_res.tasks[0].status, RowStatus::Queued)
  let snap = [
    {
      slot: 5,
      state: ST_PAUSED,
      http_status: 200,
      err_code: 0,
      win32_err: 0,
      downloaded: 1048576.0,
      total: 4194304.0,
    },
  ]
  let m_snap = merge_snapshot(m_res, snap, 10.15)
  assert_eq(m_snap.tasks[0].status, RowStatus::Queued)

  // Retry exhaustion settles back to Paused instead of stranding in Queued.
  let (m_capped, _) = update(
    m_snap,
    Msg::ResumeAttempt(1, false, MAX_RESUME_ATTEMPTS + 1),
    dummy,
  )
  assert_eq(m_capped.tasks[0].status, RowStatus::Paused)
  assert_true(m_capped.notice.contains("engine busy"))

  // Within-cap attempt stays Queued; user pause during pending resume wins.
  let (m_within, _) = update(m_snap, Msg::ResumeAttempt(1, false, 1), dummy)
  assert_eq(m_within.tasks[0].status, RowStatus::Queued)
  let (m_user_pause, _) = update(m_snap, Msg::Pause(1), dummy)
  assert_eq(m_user_pause.tasks[0].status, RowStatus::Paused)
  let (m_after_stale, _) = update(
    m_user_pause,
    Msg::ResumeAttempt(1, false, 1),
    dummy,
  )
  assert_eq(m_after_stale.tasks[0].status, RowStatus::Paused)
}

///|
test "task histories and expanded key are pruned when rows disappear" {
  let dummy = @cmd.Emit(fn(_msg : Msg) -> @cmd.Cmd { @cmd.none })
  let t1 = {
    ..make_queued_task(1, 5, "http://localhost/a.bin", "a.bin"),
    status: RowStatus::Completed,
  }
  let m0 = {
    ..init_model(),
    tasks: [t1],
    task_hists: [(1, [1.0, 2.0]), (99, [3.0, 4.0])],
    expanded_key: Some(99),
  }
  // merge_snapshot prunes stale history/expansion entries even without Remove.
  let m_merged = merge_snapshot(m0, [], 20.0)
  assert_eq(m_merged.task_hists.length(), 1)
  assert_eq(m_merged.task_hists[0].0, 1)
  assert_true(m_merged.expanded_key is None)

  // Remove and ClearCompleted prune histories immediately.
  let (m_rm, _) = update(m_merged, Msg::Remove(1), dummy)
  assert_eq(m_rm.tasks.length(), 0)
  assert_eq(m_rm.task_hists.length(), 0)
  let m_exp1 = { ..m_merged, expanded_key: Some(1) }
  let (m_clear, _) = update(m_exp1, Msg::ClearCompleted, dummy)
  assert_eq(m_clear.tasks.length(), 0)
  assert_eq(m_clear.task_hists.length(), 0)
  assert_true(m_clear.expanded_key is None)
}

///|
test "detail drawer DIR shows task directory not live dir-input edits" {
  @ui.reset_runtime()
  let app = @ui.elmish(model=init_model(), view~, update~, subscriptions~)
  let s = app.mount_headless(width=1040, height=780)
  dl_click_id(s, "btn-samples")
  // Completed sample (key 3) shows 'Saved to' line and drawer DIR value.
  dl_click_id(s, "dir-input")
  for c in "zzz_changed_dir" {
    let ks = c.to_string()
    let _ = s.key(ks, ks, 0)
  }
  s.tick(4)
  dl_click_id(s, "detail-3")
  assert_true(s.has_text("DIR"))
  assert_true(!s.has_text("zzz_changed_dir"))
  assert_true(s.has_text("Saved to downloads"))
  s.free()
  dl_shutdown()
  @ui.reset_runtime()
  @kit.text_sync()
}
