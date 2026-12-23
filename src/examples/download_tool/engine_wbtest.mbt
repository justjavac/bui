// Unit tests for the pure MoonBit download engine and redirect helpers.

///|
test "resolve_location handles absolute, scheme-relative and relative targets" {
  let base = "http://127.0.0.1:8080/a/b/c.bin?tok=1#frag"
  assert_eq(
    resolve_location(base, "https://example.com/x/y.zip"),
    Some("https://example.com/x/y.zip"),
  )
  assert_eq(
    resolve_location(base, "//cdn.example.com/pkg/file.zip"),
    Some("http://cdn.example.com/pkg/file.zip"),
  )
  assert_eq(
    resolve_location(base, "/root/file.zip?x=1"),
    Some("http://127.0.0.1:8080/root/file.zip?x=1"),
  )
  assert_eq(
    resolve_location(base, "next.zip"),
    Some("http://127.0.0.1:8080/a/b/next.zip"),
  )
  assert_eq(
    resolve_location(base, "../up/../top.zip"),
    Some("http://127.0.0.1:8080/a/top.zip"),
  )
  assert_eq(
    resolve_location(base, "/files/../payload.bin"),
    Some("http://127.0.0.1:8080/payload.bin"),
  )
  assert_eq(
    resolve_location(base, "?new=2"),
    Some("http://127.0.0.1:8080/a/b/c.bin?new=2"),
  )
  assert_eq(resolve_location(base, "   "), None)
}

///|
test "If-Range validator selection uses strong etag then last-modified" {
  let t : DlTask = {
    slot: 9001,
    url: "",
    dir: "",
    filename: "",
    state: ST_QUEUED,
    http_status: 0,
    err_code: 0,
    win32_err: 0,
    downloaded: 0.0,
    total: 0.0,
    etag: "",
    lastmod: "",
    cancel_flag: false,
    pause_flag: false,
    dead: false,
    active: false,
    task: None,
  }
  let h1 : Map[@http.CaseInsensitiveString, String] = Map([])
  h1[header_ci("ETag")] = "\"strong-1\""
  h1[header_ci("Last-Modified")] = "Mon, 01 Jan 2024 00:00:00 GMT"
  capture_validators(t, h1)
  assert_eq(if_range_value(t), "\"strong-1\"")

  let h2 : Map[@http.CaseInsensitiveString, String] = Map([])
  h2[header_ci("ETag")] = "W/\"weak-2\""
  h2[header_ci("Last-Modified")] = "Tue, 02 Jan 2024 00:00:00 GMT"
  capture_validators(t, h2)
  assert_eq(if_range_value(t), "Tue, 02 Jan 2024 00:00:00 GMT")
  assert_eq(t.etag, "")

  let h3 : Map[@http.CaseInsensitiveString, String] = Map([])
  h3[header_ci("ETag")] = "W/\"weak-3\""
  capture_validators(t, h3)
  assert_eq(if_range_value(t), "")
}

///|
fn http_test_header_end(data : Bytes) -> Bool {
  let len = data.length()
  if len < 4 {
    return false
  }
  data[len - 4] == b'\r' &&
  data[len - 3] == b'\n' &&
  data[len - 2] == b'\r' &&
  data[len - 1] == b'\n'
}

///|
async fn read_http_request_head(conn : @socket.Tcp) -> String {
  let buf : Array[Byte] = []
  for _i = 0; _i < 64; _i = _i + 1 {
    let chunk = conn.read()
    guard chunk is Some(c) else { break }
    for b in c {
      buf.push(b)
    }
    if http_test_header_end(Bytes::from_array(buf)) {
      break
    }
  }
  @utf8.decode_lossy(Bytes::from_array(buf)[:])
}

///|
fn request_path_of(head : String) -> String {
  let first_line = head.split("\r\n").next().unwrap_or("").to_owned()
  let parts = first_line.split(" ")
  ignore(parts.next())
  parts.next().unwrap_or("/").to_owned()
}

///|
fn find_request_path(paths : Array[String], target : String) -> Int32 {
  for i = 0; i < paths.length(); i = i + 1 {
    if paths[i] == target {
      return i
    }
  }
  -1
}

///|
/// Verifies a pure MoonBit download following two 302 redirects (relative then
/// dot-segment path) served by an in-process local HTTP server.
async test "pure MoonBit engine follows two-hop redirects and writes exact bytes" {
  @ui.reset_runtime()
  let eng = DlEngine::new()
  let payload = Bytes::makei(256 * 1024, fn(i) { (i % 251).to_byte() })
  let work_dir = @fs.tmpdir(prefix="bui_dl_redirect_test")
  let req_paths : Array[String] = []

  @async.with_task_group(async fn(group : @async.TaskGroup) -> Unit {
    eng.attach_group(group)
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    let origin = "http://" + server.local_addr().to_string()
    group.spawn_bg(
      async fn() {
        try {
          for _i = 0; _i < 3; _i = _i + 1 {
            let conn = server.accept()
            let head = read_http_request_head(conn)
            let path = request_path_of(head)
            req_paths.push(path)
            if path == "/start" {
              let hdr = "HTTP/1.1 302 Found\r\nLocation: /step2\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
              conn.write(@utf8.encode(hdr[:]))
            } else if path == "/step2" {
              let hdr = "HTTP/1.1 302 Found\r\nLocation: /files/../payload.bin\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
              conn.write(@utf8.encode(hdr[:]))
            } else if path == "/payload.bin" {
              let hdr = "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: " +
                payload.length().to_string() +
                "\r\nConnection: close\r\n\r\n"
              conn.write(@utf8.encode(hdr[:]))
              conn.write(payload[:])
            } else {
              conn.write(
                @utf8.encode(
                  "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"[:],
                ),
              )
            }
            conn.close()
          }
        } catch {
          _ => ()
        }
      },
      no_wait=true,
      allow_failure=true,
    )

    let fname = "payload.bin"
    let slot = eng.start(origin + "/start", work_dir, fname)
    assert_true(slot >= 0)
    let mut done = false
    for _t = 0; _t < 500; _t = _t + 1 {
      let snap = eng.snapshot()
      for r in snap {
        if r.slot == slot && r.state == ST_DONE {
          done = true
        }
        if r.slot == slot && r.state == ST_FAILED {
          fail(
            "download failed unexpectedly: err_code=" +
            r.err_code.to_string() +
            " http=" +
            r.http_status.to_string(),
          )
        }
      }
      if done {
        break
      }
      @async.sleep(20)
    }
    assert_true(done)

    let got = @fs.read_binary(work_dir + "/" + fname)
    assert_eq(got, payload)
    assert_eq(find_request_path(req_paths, "/start"), 0)
    assert_eq(find_request_path(req_paths, "/step2"), 1)
    assert_eq(find_request_path(req_paths, "/payload.bin"), 2)

    eng.shutdown()
    server.close()
    eng.detach_group()
  })

  @fs.remove(work_dir, recursive=true, allow_missing=true) catch {
    _ => ()
  }
  @ui.reset_runtime()
}
