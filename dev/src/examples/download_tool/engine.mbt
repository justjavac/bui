// Pure MoonBit asynchronous download engine built on `moonbitlang/core/async`.
//
// No `.c` stub or background OS worker threads touch download state. Each active
// download is a coroutine in an engine's `core/async` task group, streaming
// HTTP(S) bodies into `<file>.part` via `@async/fs` and updating plain MoonBit
// records on the main thread. Engine state lives in `DlEngine` instances (no
// shared mutable globals), so concurrent engine instances in tests never
// interfere with each other. `dl_*` wrappers delegate to one default instance
// for the TEA `update` layer.

///|
const ST_QUEUED : Int32 = 0

///|
const ST_CONNECTING : Int32 = 1

///|
const ST_RUNNING : Int32 = 2

///|
const ST_PAUSED : Int32 = 3

///|
const ST_DONE : Int32 = 4

///|
const ST_FAILED : Int32 = 5

///|
const ST_CANCELED : Int32 = 6

///|
const ERR_NONE : Int32 = 0

///|
const ERR_URL : Int32 = 1

///|
const ERR_HTTP_OPEN : Int32 = 2

///|
const ERR_HTTP_STATUS : Int32 = 3

///|
const ERR_FILE : Int32 = 4

///|
const ERR_READ : Int32 = 5

///|
const CONNECT_TIMEOUT_MS : Int32 = 15000

///|
const READ_TIMEOUT_MS : Int32 = 15000

///|
const MAX_REDIRECTS : Int32 = 10

///|
const ERR_DETAIL_TIMEOUT : Int32 = 10060

///|
priv suberror DlError {
  DlError(Int32, Int32, Int32)
}

///|
priv enum AttemptOutcome {
  Finished
  Stopped
  FailedAttempt
}

///|
struct RawTask {
  slot : Int32
  state : Int32
  http_status : Int32
  err_code : Int32
  win32_err : Int32
  downloaded : Double
  total : Double
}

///|
priv struct DlTask {
  slot : Int32
  url : String
  dir : String
  filename : String
  mut state : Int32
  mut http_status : Int32
  mut err_code : Int32
  mut win32_err : Int32
  mut downloaded : Double
  mut total : Double
  mut etag : String
  mut lastmod : String
  mut cancel_flag : Bool
  mut pause_flag : Bool
  mut dead : Bool
  mut active : Bool
  mut task : @async.Task[Unit]?
}

///|
priv struct DlEngine {
  tasks : Map[Int32, DlTask]
  mut next_slot : Int32
  mut limit_kbps : Int32
  mut group : @async.TaskGroup?
}

///|
fn DlEngine::new() -> DlEngine {
  { tasks: Map([]), next_slot: 1, limit_kbps: 0, group: None, }
}

///|
fn DlEngine::attach_group(self : DlEngine, group : @async.TaskGroup) -> Unit {
  self.group = Some(group)
}

///|
fn DlEngine::detach_group(self : DlEngine) -> Unit {
  self.group = None
}

///|
fn join_file_path(dir : String, name : String) -> String {
  if dir.has_suffix("/") || dir.has_suffix("\\") {
    dir + name
  } else {
    dir + "/" + name
  }
}

///|
fn part_file_path(t : DlTask) -> String {
  join_file_path(t.dir, t.filename + ".part")
}

///|
fn final_file_path(t : DlTask) -> String {
  join_file_path(t.dir, t.filename)
}

///|
fn slice_chars(arr : Array[Char], start : Int32, end : Int32) -> String {
  let sb = StringBuilder()
  let lo = if start < 0 { 0 } else { start }
  let hi = if end > arr.length() { arr.length() } else { end }
  for i in lo..<hi {
    sb.write_char(arr[i])
  }
  sb.to_string()
}

///|
fn index_of_char(arr : Array[Char], ch : Char, start : Int32) -> Int32 {
  for i in start..<arr.length() {
    if arr[i] == ch {
      return i
    }
  }
  -1
}

///|
fn last_index_of_char(arr : Array[Char], ch : Char) -> Int32 {
  let mut found = -1
  for i = 0; i < arr.length(); i = i + 1 {
    if arr[i] == ch {
      found = i
    }
  }
  found
}

///|
async fn file_size_or_zero(path : String) -> Int64 {
  try {
    let sz = @fs.file_size(path)
    if sz < 0L {
      0L
    } else {
      sz
    }
  } catch {
    _ => 0L
  }
}

///|
async fn remove_file_quiet(path : String) -> Unit {
  @fs.remove(path, allow_missing=true) catch {
    _ => ()
  }
}

///|
fn header_ci(name : String) -> @http.CaseInsensitiveString {
  @http.CaseInsensitiveString(name)
}

///|
fn header_str(
  headers : Map[@http.CaseInsensitiveString, String],
  name : String,
) -> String? {
  match headers.get(header_ci(name)) {
    Some(v) => {
      let t = v.trim().to_owned()
      if t.is_empty() {
        None
      } else {
        Some(t)
      }
    }
    None => None
  }
}

///|
fn capture_validators(
  t : DlTask,
  headers : Map[@http.CaseInsensitiveString, String],
) -> Unit {
  let et = header_str(headers, "ETag").unwrap_or("")
  if !et.is_empty() && !et.has_prefix("W/") {
    t.etag = et
    t.lastmod = ""
  } else {
    t.etag = ""
    t.lastmod = header_str(headers, "Last-Modified").unwrap_or("")
  }
}

///|
fn if_range_value(t : DlTask) -> String {
  if !t.etag.is_empty() && !t.etag.has_prefix("W/") {
    t.etag
  } else {
    t.lastmod
  }
}

///|
fn parse_content_length(
  headers : Map[@http.CaseInsensitiveString, String],
) -> Int64 {
  match header_str(headers, "Content-Length") {
    None => 0L
    Some(s) => {
      let mut v = 0L
      let mut digits = 0
      for c in s {
        let code = c.to_int()
        if code < 48 || code > 57 {
          return 0L
        }
        if v < 1000000000000000L {
          v = v * 10L + (code - 48).to_int64()
        }
        digits = digits + 1
      }
      if digits == 0 {
        0L
      } else {
        v
      }
    }
  }
}

///|
fn is_redirect_code(code : Int32) -> Bool {
  code == 301 || code == 302 || code == 303 || code == 307 || code == 308
}

///|
fn strip_fragment(s : String) -> String {
  let lc = s.to_array()
  let hi = index_of_char(lc, '#', 0)
  if hi >= 0 {
    slice_chars(lc, 0, hi)
  } else {
    s
  }
}

///|
/// Normalizes a URL for HTTP request-target construction: strips `#fragment`
/// (fragments are never sent on the wire) and guarantees an authority path `/`
/// (also between authority and a leading `?query`) so HTTP host parsing never
/// absorbs query text into the host name.
fn request_url_clean(raw : String) -> String {
  let s = strip_fragment(raw)
  let sc = s.to_array()
  let mut colon = -1
  for i = 0; i + 2 < sc.length(); i = i + 1 {
    if sc[i] == ':' && sc[i + 1] == '/' && sc[i + 2] == '/' {
      colon = i
      break
    }
  }
  if colon < 0 {
    return s
  }
  let auth_start = colon + 3
  let mut i = auth_start
  while i < sc.length() && sc[i] != '/' && sc[i] != '?' {
    i = i + 1
  }
  if i == sc.length() {
    return s + "/"
  }
  if sc[i] == '?' {
    return slice_chars(sc, 0, i) + "/" + slice_chars(sc, i, sc.length())
  }
  s
}

///|
/// Parses `Content-Range` total length (`"bytes */<total>"`) or `-1` when
/// missing/wildcard (`bytes */*`) or malformed.
fn parse_content_range_total(s : String) -> Int64 {
  let chars = s.trim().to_array()
  let slash = last_index_of_char(chars, '/')
  if slash < 0 || slash + 1 >= chars.length() {
    return -1L
  }
  let mut v = 0L
  let mut digits = 0
  for i = slash + 1; i < chars.length(); i = i + 1 {
    let code = chars[i].to_int()
    if code < 48 || code > 57 {
      return -1L
    }
    if v < 100000000000000L {
      v = v * 10L + (code - 48).to_int64()
    }
    digits = digits + 1
  }
  if digits == 0 {
    -1L
  } else {
    v
  }
}

///|
fn normalize_dot_path(path_and_query : String) -> String {
  let chars = path_and_query.to_array()
  let q_idx_raw = index_of_char(chars, '?', 0)
  let q_idx = if q_idx_raw < 0 { chars.length() } else { q_idx_raw }
  let path = slice_chars(chars, 0, q_idx)
  let query = slice_chars(chars, q_idx, chars.length())
  let stack : Array[String] = []
  for seg in path.split("/") {
    let s = seg.to_owned()
    if s.is_empty() || s == "." {
      continue
    } else if s == ".." {
      if !stack.is_empty() {
        ignore(stack.pop())
      }
    } else {
      stack.push(s)
    }
  }
  let body = if path.has_prefix("/") {
    "/" + stack.join("/")
  } else {
    stack.join("/")
  }
  (if body.is_empty() { "/" } else { body }) + query
}

///|
/// Resolves an HTTP `Location` header value (absolute, scheme-relative,
/// root-relative or path-relative) against the current request URL.
fn resolve_location(base : String, loc_raw : String) -> String? {
  let loc = loc_raw.trim().to_owned()
  if loc.is_empty() {
    return None
  }
  let base_clean = request_url_clean(base)
  let loc_bare = strip_fragment(loc)
  let loc_low = lower_ascii(loc_bare)
  if loc_low.has_prefix("http://") || loc_low.has_prefix("https://") {
    return Some(request_url_clean(loc_bare))
  }
  let base_chars = base_clean.to_array()
  let colon = index_of_char(base_chars, ':', 0)
  if colon < 0 || colon + 3 >= base_chars.length() {
    return None
  }
  let scheme = slice_chars(base_chars, 0, colon)
  let auth_start = colon + 3
  let mut path_start = base_chars.length()
  for i in auth_start..<base_chars.length() {
    if base_chars[i] == '/' {
      path_start = i
      break
    }
  }
  let authority = slice_chars(base_chars, auth_start, path_start)
  if authority.is_empty() {
    return None
  }
  let origin = scheme + "://" + authority
  if loc_bare.has_prefix("//") {
    return Some(request_url_clean(scheme + ":" + loc_bare))
  }
  if loc_bare.has_prefix("/") {
    return Some(origin + normalize_dot_path(loc_bare))
  }
  let base_path_chars = slice_chars(base_chars, path_start, base_chars.length()).to_array()
  let mut bp_end = base_path_chars.length()
  for i = 0; i < base_path_chars.length(); i = i + 1 {
    if base_path_chars[i] == '?' {
      bp_end = i
      break
    }
  }
  let bp = slice_chars(base_path_chars, 0, bp_end)
  if loc_bare.is_empty() {
    // Fragment-only reference (`#section`): keep base path and query, drop fragment.
    return Some(base_clean)
  }
  if loc_bare.has_prefix("?") {
    return Some(origin + bp + loc_bare)
  }
  let last_slash = last_index_of_char(bp.to_array(), '/')
  let dir_part = if last_slash >= 0 {
    slice_chars(bp.to_array(), 0, last_slash + 1)
  } else {
    "/"
  }
  Some(request_url_clean(origin + normalize_dot_path(dir_part + loc_bare)))
}

///|
fn build_get_headers(
  t : DlTask,
  offset : Int64,
) -> Map[@http.CaseInsensitiveString, String] {
  let h : Map[@http.CaseInsensitiveString, String] = Map([])
  h[header_ci("User-Agent")] = "BUI-DownloadTool/1.0"
  // Identity encoding keeps byte offsets identical to file offsets for Range.
  h[header_ci("Accept-Encoding")] = "identity"
  if offset > 0L {
    h[header_ci("Range")] = "bytes=" + offset.to_string() + "-"
    let v = if_range_value(t)
    if !v.is_empty() {
      h[header_ci("If-Range")] = v
    }
  }
  h
}

///|
async fn open_stream(
  start_url : String,
  t : DlTask,
  offset : Int64,
) -> (@http.ResponseHeader, @http.ClientConnection) {
  let mut url = request_url_clean(start_url)
  let mut last_http = 0
  for _hop in 0..<MAX_REDIRECTS {
    url = request_url_clean(url)
    if !is_valid_http_url(url) {
      raise DlError(ERR_URL, 0, 0)
    }
    let h = build_get_headers(t, offset)
    let (resp, conn) = @async.with_timeout(
      CONNECT_TIMEOUT_MS,
      () => @http.get_stream(url[:], headers=h),
      error=DlError(ERR_HTTP_OPEN, ERR_DETAIL_TIMEOUT, 0),
    ) catch {
      DlError(code, detail, st) => raise DlError(code, detail, st)
      e if @async.is_being_cancelled() => raise e
      _ => raise DlError(ERR_HTTP_OPEN, 0, 0)
    }
    last_http = resp.code
    if is_redirect_code(resp.code) {
      match header_str(resp.headers, "Location") {
        Some(loc) => {
          conn.close()
          match resolve_location(url, loc) {
            Some(next_url) => {
              url = request_url_clean(next_url)
              continue
            }
            None => raise DlError(ERR_URL, 0, resp.code)
          }
        }
        None => return (resp, conn)
      }
    } else {
      return (resp, conn)
    }
  }
  raise DlError(ERR_HTTP_OPEN, 0, last_http)
}

///|
async fn open_part_file(
  part : String,
  offset : Int64,
  status : Int32,
) -> @fs.File {
  try {
    if offset == 0L {
      @fs.open(
        part,
        mode=@fs.Mode::WriteOnly,
        create_mode=@fs.CreateMode::CreateOrTruncate,
      )
    } else {
      @fs.open(
        part,
        mode=@fs.Mode::WriteOnly,
        create_mode=@fs.CreateMode::OpenExisting,
        append=true,
      )
    }
  } catch {
    e if @async.is_being_cancelled() => raise e
    _ => raise DlError(ERR_FILE, 0, status)
  }
}

///|
async fn run_stream_body(
  eng : DlEngine,
  t : DlTask,
  f : @fs.File,
  conn : @http.ClientConnection,
  offset : Int64,
  total_i64 : Int64,
  status : Int32,
) -> Bool {
  t.downloaded = offset.to_double()
  t.total = total_i64.to_double()
  t.state = ST_RUNNING
  let loop_ok : Bool = try {
    let mut done = false
    let mut sess_bytes = 0L
    let mut last_lim = eng.limit_kbps
    let mut win_start_ms = @async.now().to_double()
    let mut win_start_bytes = 0L
    while !done {
      if t.cancel_flag || t.pause_flag {
        break
      }
      let chunk = @async.with_timeout(
        READ_TIMEOUT_MS,
        () => conn.read(),
        error=DlError(ERR_READ, ERR_DETAIL_TIMEOUT, status),
      )
      match chunk {
        None => done = true
        Some(data) => {
          if data.length() == 0 {
            continue
          }
          f.write(data[:]) catch {
            e if @async.is_being_cancelled() => raise e
            _ => raise DlError(ERR_FILE, 0, status)
          }
          sess_bytes += data.length().to_int64()
          t.downloaded = (offset + sess_bytes).to_double()
          let lim = eng.limit_kbps
          if lim != last_lim {
            // Re-anchor pacing window when the user changes the speed limit so
            // a lower limit never sleeps off minutes of historical debt and a
            // higher limit never triggers an unthrottled catch-up burst.
            last_lim = lim
            win_start_ms = @async.now().to_double()
            win_start_bytes = sess_bytes
          }
          if lim > 0 {
            let target_ms = (sess_bytes - win_start_bytes).to_double() *
              1000.0 /
              (lim.to_double() * 1024.0)
            while !t.cancel_flag && !t.pause_flag {
              let elapsed = @async.now().to_double() - win_start_ms
              if elapsed >= target_ms {
                break
              }
              let rem = target_ms - elapsed
              let slp : Int32 = if rem > 40.0 {
                40
              } else if rem > 1.0 {
                rem.to_int()
              } else {
                1
              }
              @async.sleep(slp)
            }
          }
        }
      }
    }
    done && !t.cancel_flag && !t.pause_flag
  } catch {
    DlError(code, detail, st) => {
      t.err_code = code
      t.win32_err = detail
      t.http_status = st
      false
    }
    e if @async.is_being_cancelled() => raise e
    _ => {
      t.err_code = ERR_READ
      t.win32_err = 0
      false
    }
  }
  if loop_ok {
    f.sync(only_data=true) catch {
      _ => ()
    }
  }
  loop_ok
}

///|
async fn attempt_download(
  eng : DlEngine,
  t : DlTask,
  restart : Bool,
) -> AttemptOutcome {
  t.state = ST_CONNECTING
  if t.cancel_flag || t.pause_flag {
    return Stopped
  }
  let part = part_file_path(t)
  @fs.mkdir(t.dir, recursive=true, allow_existing=true) catch {
    e if @async.is_being_cancelled() => raise e
    _ => {
      t.err_code = ERR_FILE
      return FailedAttempt
    }
  }
  if restart {
    remove_file_quiet(part)
  }
  let mut offset = file_size_or_zero(part)
  if offset < 0L {
    offset = 0L
  }
  let mut force_restart = restart
  let mut retried_416 = false
  let mut stream_opt : (@http.ResponseHeader, @http.ClientConnection)? = None
  while stream_opt is None {
    let req_off = if force_restart { 0L } else { offset }
    let (resp, conn) = open_stream(t.url, t, req_off) catch {
      DlError(code, detail, status) => {
        t.err_code = code
        t.win32_err = detail
        t.http_status = status
        return FailedAttempt
      }
      e if @async.is_being_cancelled() => raise e
      _ => {
        t.err_code = ERR_HTTP_OPEN
        return FailedAttempt
      }
    }
    if resp.code == 416 && !retried_416 {
      // Range not satisfiable: either our `.part` already holds every byte of
      // the resource (finish by renaming it), or the local partial is stale
      // (restart once from byte 0 instead of looping 416 forever).
      retried_416 = true
      let cr_total = match header_str(resp.headers, "Content-Range") {
        Some(cs) => parse_content_range_total(cs)
        None => -1L
      }
      t.http_status = resp.code
      if !force_restart && cr_total >= 0L && offset == cr_total {
        t.downloaded = offset.to_double()
        t.total = offset.to_double()
        t.err_code = ERR_NONE
        conn.close()
        return Finished
      }
      force_restart = true
      offset = 0L
      conn.close()
      remove_file_quiet(part)
    } else {
      stream_opt = Some((resp, conn))
    }
  }
  let (resp, conn) = match stream_opt {
    Some(p) => p
    None => return FailedAttempt
  }
  defer conn.close()

  t.http_status = resp.code
  if resp.code != 200 && resp.code != 206 {
    t.err_code = ERR_HTTP_STATUS
    t.win32_err = 0
    return FailedAttempt
  }
  capture_validators(t, resp.headers)
  let cl = parse_content_length(resp.headers)
  if resp.code == 200 && offset > 0L {
    offset = 0L
  }
  let total_i64 = if cl > 0L {
    (if resp.code == 206 { offset } else { 0L }) + cl
  } else {
    0L
  }
  let body_ok : Bool = {
    let f = open_part_file(part, offset, resp.code) catch {
      e if @async.is_being_cancelled() => raise e
      _ => {
        t.err_code = ERR_FILE
        t.win32_err = 0
        return FailedAttempt
      }
    }
    defer f.close()
    run_stream_body(eng, t, f, conn, offset, total_i64, resp.code)
  }
  if body_ok {
    Finished
  } else if t.cancel_flag || t.pause_flag {
    Stopped
  } else {
    FailedAttempt
  }
}

///|
async fn finalize_task(t : DlTask, outcome : AttemptOutcome?) -> Unit {
  let part = part_file_path(t)
  let final_p = final_file_path(t)
  let finished_ok = match outcome {
    Some(Finished) => !t.cancel_flag && !t.pause_flag
    _ => false
  }
  if finished_ok {
    let renamed = try {
      @fs.rename(part, final_p, replace=true)
      true
    } catch {
      _ => false
    }
    if renamed {
      let sz = file_size_or_zero(final_p)
      if t.cancel_flag || t.dead {
        // Cancel/Remove arrived during shielded final rename/fsync: honor it.
        remove_file_quiet(final_p)
        t.state = ST_CANCELED
      } else {
        t.state = ST_DONE
        t.err_code = ERR_NONE
        if sz > 0L {
          t.downloaded = sz.to_double()
        }
        if t.total <= 0.0 {
          t.total = t.downloaded
        }
      }
    } else {
      t.state = ST_FAILED
      t.err_code = ERR_FILE
      t.win32_err = 0
    }
  } else if t.cancel_flag {
    t.state = ST_CANCELED
    remove_file_quiet(part)
  } else if t.pause_flag || outcome is Some(Stopped) {
    t.state = ST_PAUSED
    let sz = file_size_or_zero(part)
    if sz > 0L {
      t.downloaded = sz.to_double()
    }
  } else {
    t.state = ST_FAILED
    if t.err_code == ERR_NONE {
      t.err_code = ERR_READ
    }
    let sz = file_size_or_zero(part)
    if sz <= 0L {
      remove_file_quiet(part)
    }
  }
  if t.dead {
    remove_file_quiet(part)
  }
  t.active = false
  t.task = None
}

///|
fn DlEngine::spawn_task_coroutine(
  self : DlEngine,
  t : DlTask,
  restart : Bool,
  group : @async.TaskGroup,
) -> Unit {
  let task = group.spawn(
    () => {
      let outcome = @async.handle_cancellation(() => {
        attempt_download(self, t, restart)
      })
      @async.protect_from_cancel(() => {
        finalize_task(t, outcome)
        if t.dead {
          self.tasks.remove(t.slot)
        }
      })
    },
    no_wait=true,
    allow_failure=true,
  )
  t.task = Some(task)
}

///|
fn DlEngine::start(
  self : DlEngine,
  url : String,
  dir : String,
  filename : String,
) -> Int32 {
  match self.group {
    None => -1
    Some(group) => {
      let mut active_n = 0
      for _slot_key, t0 in self.tasks {
        if t0.active {
          active_n = active_n + 1
        }
      }
      if active_n >= MAX_ENGINE_SLOTS {
        return -1
      }
      let slot = self.next_slot
      self.next_slot = slot + 1
      let t : DlTask = {
        slot,
        url,
        dir,
        filename,
        state: ST_QUEUED,
        http_status: 0,
        err_code: ERR_NONE,
        win32_err: 0,
        downloaded: 0.0,
        total: 0.0,
        etag: "",
        lastmod: "",
        cancel_flag: false,
        pause_flag: false,
        dead: false,
        active: true,
        task: None,
      }
      self.tasks[slot] = t
      self.spawn_task_coroutine(t, false, group)
      slot
    }
  }
}

///|
fn DlEngine::resume_task(
  self : DlEngine,
  slot : Int32,
  restart : Bool,
) -> Int32 {
  match (self.group, self.tasks.get(slot)) {
    (Some(group), Some(t)) => {
      if t.dead || t.active {
        return -1
      }
      t.cancel_flag = false
      t.pause_flag = false
      if restart {
        t.etag = ""
        t.lastmod = ""
      }
      t.err_code = ERR_NONE
      t.win32_err = 0
      t.http_status = 0
      t.state = ST_QUEUED
      t.active = true
      self.spawn_task_coroutine(t, restart, group)
      slot
    }
    _ => -1
  }
}

///|
fn DlEngine::pause(self : DlEngine, slot : Int32) -> Unit {
  match self.tasks.get(slot) {
    Some(t) =>
      if t.state == ST_QUEUED ||
        t.state == ST_CONNECTING ||
        t.state == ST_RUNNING {
        t.pause_flag = true
        t.cancel_flag = false
        t.state = ST_PAUSED
        if t.active {
          match t.task {
            Some(task) => task.cancel()
            None => ()
          }
        }
      }
    None => ()
  }
}

///|
fn DlEngine::schedule_part_cleanup(
  self : DlEngine,
  t : DlTask,
  part : String,
  forget : Bool,
) -> Unit {
  match self.group {
    Some(group) => {
      // Track `.part` removal in `t.active` so `resume_task` cannot start a new
      // download on the same slot before the old `.part` is actually gone.
      t.active = true
      let task = group.spawn(
        () => {
          let _ = @async.protect_from_cancel(() => {
            remove_file_quiet(part)
            if forget {
              self.tasks.remove(t.slot)
            }
            t.active = false
            t.task = None
          })
          ()
        },
        no_wait=true,
        allow_failure=true,
      )
      t.task = Some(task)
    }
    None =>
      if forget {
        self.tasks.remove(t.slot)
      }
  }
}

///|
fn DlEngine::cancel(self : DlEngine, slot : Int32) -> Unit {
  match self.tasks.get(slot) {
    Some(t) => {
      t.cancel_flag = true
      t.pause_flag = false
      if t.state != ST_DONE {
        t.state = ST_CANCELED
      }
      if t.active {
        match t.task {
          Some(task) => task.cancel()
          None => ()
        }
      } else {
        self.schedule_part_cleanup(t, part_file_path(t), t.dead)
      }
    }
    None => ()
  }
}

///|
fn DlEngine::remove(self : DlEngine, slot : Int32) -> Unit {
  match self.tasks.get(slot) {
    Some(t) => {
      t.cancel_flag = true
      t.pause_flag = false
      t.dead = true
      if t.active {
        match t.task {
          Some(task) => task.cancel()
          None => ()
        }
      } else {
        self.schedule_part_cleanup(t, part_file_path(t), true)
      }
    }
    None => ()
  }
}

///|
fn DlEngine::set_limit_kbps(self : DlEngine, kbps : Int32) -> Unit {
  self.limit_kbps = if kbps < 0 { 0 } else { kbps }
}

///|
fn DlEngine::snapshot(self : DlEngine) -> Array[RawTask] {
  let out : Array[RawTask] = []
  for slot, t in self.tasks {
    let _ = slot
    if t.dead {
      continue
    }
    out.push({
      slot: t.slot,
      state: t.state,
      http_status: t.http_status,
      err_code: t.err_code,
      win32_err: t.win32_err,
      downloaded: t.downloaded,
      total: t.total,
    })
  }
  out
}

///|
#cfg(platform="windows")
fn DlEngine::open_folder(self : DlEngine, path : String) -> Unit {
  self.spawn_open_process("explorer.exe", [path])
}

///|
#cfg(not(platform="windows"))
fn DlEngine::open_folder(self : DlEngine, path : String) -> Unit {
  self.spawn_open_any(["open", "xdg-open"], path)
}

///|
fn DlEngine::spawn_open_process(
  self : DlEngine,
  cmd : String,
  args : Array[String],
) -> Unit {
  match self.group {
    Some(group) =>
      group.spawn_bg(
        () => {
          try {
            let p = @process.spawn_orphan(cmd[:], args, no_console_window=true)
            p.close()
          } catch {
            _ => ()
          }
        },
        no_wait=true,
        allow_failure=true,
      )
    None => ()
  }
}

///|
#cfg(not(platform="windows"))
fn DlEngine::spawn_open_any(
  self : DlEngine,
  cmds : Array[String],
  path : String,
) -> Unit {
  match self.group {
    Some(group) =>
      group.spawn_bg(
        () => {
          for cmd in cmds {
            let opened = try {
              let p = @process.spawn_orphan(
                cmd[:],
                [path],
                no_console_window=true,
              )
              p.close()
              true
            } catch {
              _ => false
            }
            if opened {
              break
            }
          }
        },
        no_wait=true,
        allow_failure=true,
      )
    None => ()
  }
}

///|
fn DlEngine::shutdown(self : DlEngine) -> Unit {
  for slot, t in self.tasks {
    let _ = slot
    if !t.dead {
      t.cancel_flag = true
      t.dead = true
      if t.active {
        match t.task {
          Some(task) => task.cancel()
          None => ()
        }
      }
    }
  }
}

// Default instance facade used by the TEA `update` layer and self-test helpers.

///|
let g_default_engine : DlEngine = DlEngine::new()

///|
fn dl_attach_group(group : @async.TaskGroup) -> Unit {
  g_default_engine.attach_group(group)
}

///|
fn dl_detach_group() -> Unit {
  g_default_engine.detach_group()
}

///|
fn dl_start(url : String, dir : String, filename : String) -> Int32 {
  g_default_engine.start(url, dir, filename)
}

///|
fn dl_resume(slot : Int32, restart : Bool) -> Int32 {
  g_default_engine.resume_task(slot, restart)
}

///|
fn dl_pause(slot : Int32) -> Unit {
  g_default_engine.pause(slot)
}

///|
fn dl_cancel(slot : Int32) -> Unit {
  g_default_engine.cancel(slot)
}

///|
fn dl_remove(slot : Int32) -> Unit {
  g_default_engine.remove(slot)
}

///|
fn dl_set_limit_kbps(kbps : Int32) -> Unit {
  g_default_engine.set_limit_kbps(kbps)
}

///|
fn dl_snapshot() -> Array[RawTask] {
  g_default_engine.snapshot()
}

///|
fn dl_open_folder(path : String) -> Unit {
  g_default_engine.open_folder(path)
}

///|
fn dl_shutdown() -> Unit {
  g_default_engine.shutdown()
}
