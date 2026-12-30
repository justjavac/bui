// Self-test harness for `--self-test` and `--self-test-ifrange` (driven by
// `scripts/run_download_tool_e2e.py`). Lives outside `main.mbt` so the app
// entry point only owns theme, storyboard and startup wiring.

///|
fn fail_test(msg : String) -> Unit {
  dl_shutdown()
  abort("SELF_TEST FAIL: " + msg)
}

///|
fn expect(cond : Bool, msg : String) -> Unit {
  if !cond {
    fail_test(msg)
  }
}

///|
fn type_into(s : @ui.Session, id : String, text : String) -> Unit {
  s.type_text(text, into=id)
  s.tick(1)
}

///|
fn row_matches(m : Model, key : Int32, f : (TaskItem) -> Bool) -> Bool {
  match find_item(m.tasks, key) {
    Some(t) => f(t)
    None => false
  }
}

///|
fn bytes_of(m : Model, key : Int32) -> Double {
  match find_item(m.tasks, key) {
    Some(t) => t.downloaded
    None => 0.0
  }
}

///|
fn describe_tasks(m : Model) -> String {
  let parts : Array[String] = []
  for t in m.tasks {
    parts.push(
      "#" +
      t.key.to_string() +
      "(slot=" +
      t.slot.to_string() +
      "," +
      status_label(t.status) +
      ",bytes=" +
      t.downloaded.to_int().to_string() +
      "/" +
      t.total.to_int().to_string() +
      ",err=" +
      t.err_code.to_string() +
      ",http=" +
      t.http_status.to_string() +
      ",win32=" +
      t.err_detail.to_string() +
      ")",
    )
  }
  parts.join(" ")
}

///|
/// Pumps the session on the virtual clock every `POLL_MS` while yielding to the
/// async event loop for `POLL_MS` real milliseconds, until `pred()` holds or
/// `budget_ms` elapses. Uses `@async.sleep` (never blocking OS `Sleep`) so
/// download coroutines keep progressing on the same main thread.
async fn wait_until(
  s : @ui.Session,
  budget_ms : Int32,
  pred : () -> Bool,
  log? : () -> String,
) -> Bool {
  let t0 = @demos.wall_ms()
  let mut last_log = t0 - 2000
  while @demos.wall_ms() - t0 < budget_ms {
    if pred() {
      return true
    }
    s.tick(POLL_MS)
    @async.sleep(POLL_MS)
    match log {
      Some(f) => {
        let now = @demos.wall_ms()
        if now - last_log >= 2000 {
          last_log = now
          println("  [t=" + ((now - t0) / 1000).to_string() + "s] " + f())
        }
      }
      None => ()
    }
  }
  if pred() {
    true
  } else {
    match log {
      Some(f) => println("  [timeout] " + f())
      None => ()
    }
    false
  }
}

///|
async fn settle_ms(s : @ui.Session, ms : Int32) -> Unit {
  let _ = wait_until(s, ms, fn() { false })
}

///|
fn mount_self_test_session(init_m : Model) -> (@ui.Val[Model], @ui.Session) {
  let (mval, emit) = @ui.create_state(init_m, update~, subscriptions~)
  let app = @ui.new(fn() { mval.view(fn(m) { view(m, emit) }) })
  let s = app.mount_headless(width=1040, height=780)
  (mval, s)
}

///|
fn teardown_self_test_session(s : @ui.Session) -> Unit {
  s.free()
  @kit.text_sync()
}

///|
/// End-to-end test against a real HTTP server (`--server http://127.0.0.1:PORT`)
/// using real UI typing and button clicks on a headless session. Exercises
/// concurrent downloads, speed limit, pause (bytes freeze), Range resume,
/// cancel (.part removed), retry, HTTP 404 error state, remove and clear-done.
async fn run_self_test(
  server : String,
  work_dir : String,
  init_url : String,
  init_limit_text : String,
) -> Unit {
  let base_dir = normalize_dir(work_dir)
  expect(@demos.mkdir_all(base_dir), "could not create work dir " + base_dir)
  let init_m = {
    ..init_model(),
    dir: base_dir,
    url_input: init_url,
    limit_text: init_limit_text,
  }
  let (mval, s) = mount_self_test_session(init_m)

  let u1 = server + "/alpha_payload.bin"
  let u2 = server + "/beta_payload.bin"
  let u3 = server + "/gamma_payload.bin"
  let u404 = server + "/missing_404.bin"

  // Task 1 & Task 2: concurrent downloads and speed limit.
  println("SELF_TEST: adding two concurrent downloads at limited speed")
  type_into(s, "url-input", u1)
  expect(
    s.native_input_text("url-input") == Some(u1),
    "native url input did not receive typed URL",
  )
  let k1 = mval.evaluate().next_key
  expect(s.click_id("btn-add", tick_ms=1), "btn-add not found for u1")
  expect(
    row_matches(mval.evaluate(), k1, fn(_) { true }),
    "task 1 not in model after AddUrl",
  )
  expect(
    mval.evaluate().url_input.is_empty(),
    "url input should clear after Add",
  )

  type_into(s, "url-input", u2)
  let k2 = mval.evaluate().next_key
  expect(s.click_id("btn-add", tick_ms=1), "btn-add not found for u2")
  expect(
    row_matches(mval.evaluate(), k2, fn(_) { true }),
    "task 2 not in model after AddUrl",
  )

  let log_m = fn() { describe_tasks(mval.evaluate()) }
  expect(
    wait_until(
      s,
      20000,
      fn() {
        let m = mval.evaluate()
        row_matches(m, k1, fn(a) {
          a.status == RowStatus::Downloading && a.downloaded > 131072.0
        }) &&
        row_matches(m, k2, fn(b) {
          b.status == RowStatus::Downloading && b.downloaded > 65536.0
        })
      },
      log=log_m,
    ),
    "two tasks did not both start downloading",
  )

  // Pause task 1 and verify bytes really freeze.
  expect(
    s.click_id("pause-" + k1.to_string(), tick_ms=1),
    "pause button not found for task 1",
  )
  expect(
    wait_until(s, 3000, fn() {
      row_matches(mval.evaluate(), k1, fn(t) { t.status == RowStatus::Paused })
    }),
    "task 1 did not become PAUSED",
  )
  let fname1 = filename_from_url(u1, "alpha_payload.bin")
  let part1 = base_dir + "/" + fname1 + ".part"
  let final1 = base_dir + "/" + fname1
  expect(
    @demos.file_exists(part1),
    ".part file for paused task should exist: " + part1,
  )
  expect(
    !@demos.file_exists(final1),
    "final file must not appear before completion",
  )
  settle_ms(s, 500)
  let p1 = bytes_of(mval.evaluate(), k1)
  settle_ms(s, 600)
  let p2 = bytes_of(mval.evaluate(), k1)
  expect(
    p2 == p1,
    "paused task bytes kept changing: " +
    p1.to_string() +
    " -> " +
    p2.to_string(),
  )
  println("SELF_TEST: pause verified (frozen at " + p2.to_string() + " bytes)")

  // Resume task 1 via HTTP Range and finish both downloads.
  expect(
    s.click_id("resume-" + k1.to_string(), tick_ms=1),
    "resume button not found for task 1",
  )
  expect(
    wait_until(
      s,
      60000,
      fn() {
        let m = mval.evaluate()
        row_matches(m, k1, fn(a) { a.status == RowStatus::Completed }) &&
        row_matches(m, k2, fn(b) { b.status == RowStatus::Completed })
      },
      log=log_m,
    ),
    "task 1 and task 2 did not both reach Completed",
  )
  expect(
    @demos.file_exists(final1) && !@demos.file_exists(part1),
    "task 1 .part was not renamed to final file",
  )
  expect(s.has_text("DONE"), "UI should render DONE badges")
  println("SELF_TEST: resume + concurrent completion verified")

  // Cancel task 3 mid-download, verify .part deleted, then Retry to completion.
  type_into(s, "url-input", u3)
  let k3 = mval.evaluate().next_key
  expect(s.click_id("btn-add", tick_ms=1), "btn-add not found for u3")
  expect(k3 != k1 && k3 != k2, "task 3 got distinct key")
  expect(
    wait_until(s, 15000, fn() {
      row_matches(mval.evaluate(), k3, fn(t) {
        t.status == RowStatus::Downloading && t.downloaded > 65536.0
      })
    }),
    "task 3 did not start downloading",
  )
  expect(
    s.click_id("cancel-" + k3.to_string(), tick_ms=1),
    "cancel button not found for task 3",
  )
  let part3 = match find_item(mval.evaluate().tasks, k3) {
    Some(t) => base_dir + "/" + t.filename + ".part"
    None => base_dir + "/nonexistent.part"
  }
  expect(
    wait_until(s, 5000, fn() {
      row_matches(mval.evaluate(), k3, fn(t) { t.status == RowStatus::Canceled }) &&
      !@demos.file_exists(part3)
    }),
    "task 3 cancel did not remove .part",
  )
  expect(
    s.click_id("retry-" + k3.to_string(), tick_ms=1),
    "retry button not found for task 3",
  )
  expect(
    wait_until(
      s,
      60000,
      fn() {
        row_matches(mval.evaluate(), k3, fn(t) {
          t.status == RowStatus::Completed
        })
      },
      log=log_m,
    ),
    "task 3 retry did not reach Completed",
  )
  println("SELF_TEST: cancel + retry verified")

  // 404 failure path, then Remove and Clear Done.
  type_into(s, "url-input", u404)
  let k4 = mval.evaluate().next_key
  expect(s.click_id("btn-add", tick_ms=1), "btn-add not found for 404 URL")
  expect(
    wait_until(
      s,
      20000,
      fn() {
        row_matches(mval.evaluate(), k4, fn(t) {
          t.status == RowStatus::Failed && t.http_status == 404
        })
      },
      log=log_m,
    ),
    "404 URL did not fail with http_status 404",
  )
  expect(s.has_text("HTTP 404"), "UI should show HTTP 404 error detail")
  expect(
    s.click_id("remove-" + k4.to_string(), tick_ms=1),
    "remove button not found for 404 row",
  )
  expect(find_item(mval.evaluate().tasks, k4) is None, "404 row not removed")
  expect(s.click_id("btn-clear-done", tick_ms=1), "btn-clear-done not found")
  expect(
    mval.evaluate().tasks.is_empty(),
    "Clear Done did not clear completed rows",
  )
  expect(s.has_text("No downloads yet"), "empty state text not rendered")

  let _ = s.save_png(base_dir + "/selftest_empty.png")
  teardown_self_test_session(s)
  let _ = @demos.write_file(
    base_dir + "/selftest_ok.txt",
    @utf8.encode("SELF_TEST_OK"[:]),
  )
  println("SELF_TEST OK: all assertions passed")
}

///|
/// Conditional-range (`If-Range`) self-test: pauses a download, signals the
/// local test server (via `swap.flag` handshake) to swap payload bytes and its
/// validator while paused, then resumes. If `If-Range` is sent correctly the
/// server replies 200 and the client restarts cleanly on v2; if the client sent
/// an unguarded Range the test server would reply 206 and corrupt the file.
async fn run_ifrange_test(server : String, work_dir : String) -> Unit {
  let base_dir = normalize_dir(work_dir)
  expect(@demos.mkdir_all(base_dir), "could not create ifrange dir " + base_dir)
  dl_set_limit_kbps(3 * 1024)
  let init_m = {
    ..init_model(),
    dir: base_dir,
    limit_text: "3",
  }
  let (mval, s) = mount_self_test_session(init_m)

  let url = server + "/mutable_payload.bin"
  type_into(s, "url-input", url)
  let k = mval.evaluate().next_key
  expect(s.click_id("btn-add", tick_ms=1), "ifrange btn-add not found")
  expect(
    wait_until(
      s,
      15000,
      fn() {
        row_matches(mval.evaluate(), k, fn(t) {
          t.status == RowStatus::Downloading &&
          t.downloaded > 262144.0 &&
          t.downloaded < 6500000.0
        })
      },
      log=fn() { describe_tasks(mval.evaluate()) },
    ),
    "ifrange task did not reach mid-flight download window",
  )
  expect(
    s.click_id("pause-" + k.to_string(), tick_ms=1),
    "ifrange pause button not found",
  )
  expect(
    wait_until(s, 3000, fn() {
      row_matches(mval.evaluate(), k, fn(t) { t.status == RowStatus::Paused })
    }),
    "ifrange task did not pause",
  )
  settle_ms(s, 300)
  let part = base_dir + "/mutable_payload.bin.part"
  let final_p = base_dir + "/mutable_payload.bin"
  expect(
    @demos.file_exists(part) && !@demos.file_exists(final_p),
    "ifrange .part missing before swap",
  )

  let flag = base_dir + "/swap.flag"
  expect(
    @demos.write_file(flag, @utf8.encode("SWAP"[:])),
    "could not write swap.flag",
  )
  expect(
    wait_until(s, 8000, fn() { !@demos.file_exists(flag) }),
    "test server did not acknowledge payload swap",
  )
  settle_ms(s, 200)
  expect(
    s.click_id("resume-" + k.to_string(), tick_ms=1),
    "ifrange resume button not found",
  )
  expect(
    wait_until(
      s,
      40000,
      fn() {
        row_matches(mval.evaluate(), k, fn(t) {
          t.status == RowStatus::Completed
        })
      },
      log=fn() { describe_tasks(mval.evaluate()) },
    ),
    "ifrange resumed task did not complete",
  )
  expect(
    @demos.file_exists(final_p) && !@demos.file_exists(part),
    "ifrange final file missing or .part left",
  )
  teardown_self_test_session(s)
  println("IFRANGE_SELF_TEST OK")
}
