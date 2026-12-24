// Pure TEA model, pure state helpers and formatting helpers for the download
// tool. Side effects (engine calls, filesystem) are built as `@cmd.Cmd` in
// `update.mbt` so everything here is deterministic and unit-testable.

///|
const POLL_MS : Int32 = 150

///|
const MAX_RESUME_ATTEMPTS : Int32 = 20

///|
const SAMPLE_SPEED_BPS : Double = 25165824.0

///|
const MAX_ENGINE_SLOTS : Int32 = 64

///|
#derive(Eq, Debug)
enum RowStatus {
  Queued
  Connecting
  Downloading
  Paused
  Completed
  Failed
  Canceled
}

///|
#derive(Eq, Debug)
struct TaskItem {
  key : Int32
  slot : Int32
  simulated : Bool
  url : String
  filename : String
  dir : String
  status : RowStatus
  http_status : Int32
  err_code : Int32
  err_detail : Int32
  downloaded : Double
  total : Double
  speed_bps : Double
}

///|
#derive(Eq, Debug)
enum FilterTab {
  All
  Active
  Paused
  Done
  Failed
}

///|
#derive(Eq, Debug)
struct Model {
  url_input : String
  dir : String
  limit_text : String
  tasks : Array[TaskItem]
  next_key : Int32
  last_poll_s : Double
  notice : String
  filter : FilterTab
  expanded_key : Int32?
  focused_input : String?
  global_hist : Array[Double]
  task_hists : Array[(Int32, Array[Double])]
}

///|
const HIST_LEN : Int = 48

///|
enum Msg {
  UrlInput(String)
  DirInput(String)
  LimitInput(String)
  UrlKey(String)
  AddUrl
  TaskStarted(Int32, Int32)
  Pause(Int32)
  Resume(Int32)
  Retry(Int32)
  ResumeAttempt(Int32, Bool, Int32)
  Cancel(Int32)
  Remove(Int32)
  ClearCompleted
  OpenFolder
  LoadSamples
  Poll
  ApplySnapshot(Array[RawTask], Double)
  SetFilter(FilterTab)
  ToggleDetail(Int32)
  TogglePauseAll
  InputFocus(String?)
  HotKey(String)
}

///|
fn default_dir() -> String {
  "downloads"
}

///|
fn normalize_dir(raw : String) -> String {
  let t = raw.trim().to_owned()
  if t.is_empty() {
    default_dir()
  } else {
    t
  }
}

///|
fn init_model() -> Model {
  {
    url_input: "",
    dir: default_dir(),
    limit_text: "0",
    tasks: [],
    next_key: 1,
    last_poll_s: -1.0,
    notice: "Ready. Paste an http:// or https:// URL and press Enter.",
    filter: FilterTab::All,
    expanded_key: None,
    focused_input: None,
    global_hist: [],
    task_hists: [],
  }
}

///|
fn row_from_c_state(state : Int32) -> RowStatus {
  match state {
    0 => RowStatus::Queued
    1 => RowStatus::Connecting
    2 => RowStatus::Downloading
    3 => RowStatus::Paused
    4 => RowStatus::Completed
    5 => RowStatus::Failed
    _ => RowStatus::Canceled
  }
}

///|
fn status_label(st : RowStatus) -> String {
  match st {
    Queued => "QUEUED"
    Connecting => "CONNECTING"
    Downloading => "DOWNLOADING"
    Paused => "PAUSED"
    Completed => "DONE"
    Failed => "FAILED"
    Canceled => "CANCELED"
  }
}

///|
fn row_can_pause(st : RowStatus) -> Bool {
  match st {
    Queued | Connecting | Downloading => true
    _ => false
  }
}

///|
fn is_terminal(st : RowStatus) -> Bool {
  match st {
    Completed | Failed | Canceled => true
    _ => false
  }
}

///|
fn find_item(tasks : Array[TaskItem], key : Int32) -> TaskItem? {
  for t in tasks {
    if t.key == key {
      return Some(t)
    }
  }
  None
}

///|
fn map_item(
  tasks : Array[TaskItem],
  key : Int32,
  f : (TaskItem) -> TaskItem,
) -> Array[TaskItem] {
  let out = tasks.copy()
  for i = 0; i < out.length(); i = i + 1 {
    if out[i].key == key {
      out[i] = f(out[i])
      break
    }
  }
  out
}

///|
fn lower_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

///|
fn is_valid_http_url(raw : String) -> Bool {
  let s = raw.trim().to_owned()
  let low = lower_ascii(s)
  let is_https = low.has_prefix("https://")
  if !(low.has_prefix("http://") || is_https) {
    return false
  }
  let mut skip = if is_https { 8 } else { 7 }
  let mut host_len = 0
  for c in s {
    if skip > 0 {
      skip = skip - 1
      continue
    }
    if c == '/' || c == '?' || c == '#' {
      break
    }
    if c == ' ' || c == '\t' || c == '\r' || c == '\n' {
      return false
    }
    host_len = host_len + 1
  }
  host_len > 0
}

///|
fn hex_val(b : Byte) -> Int32 {
  let n = b.to_int()
  if n >= 48 && n <= 57 {
    return n - 48
  }
  if n >= 97 && n <= 102 {
    return n - 97 + 10
  }
  if n >= 65 && n <= 70 {
    return n - 65 + 10
  }
  -1
}

///|
/// Percent-decodes a URL component from its UTF-8 bytes. `+` decodes to space
/// only in query strings (`plus_space=true`), never in URL path segments.
fn pct_decode(s : String, plus_space : Bool) -> String {
  let raw = @utf8.encode(s[:])
  let out : Array[Byte] = Array(capacity=raw.length())
  let mut i = 0
  while i < raw.length() {
    if raw[i] == b'%' && i + 2 < raw.length() {
      let h1 = hex_val(raw[i + 1])
      let h2 = hex_val(raw[i + 2])
      if h1 >= 0 && h2 >= 0 {
        out.push((h1 * 16 + h2).to_byte())
        i = i + 3
        continue
      }
    }
    if plus_space && raw[i] == b'+' {
      out.push(b' ')
    } else {
      out.push(raw[i])
    }
    i = i + 1
  }
  @utf8.decode_lossy(Bytes::from_array(out)[:])
}

///|
/// Strips path separators, Windows-illegal characters, control characters and
/// leading/trailing dots/spaces so a URL can never write outside the save dir.
fn sanitize_filename(raw : String, fallback : String) -> String {
  let sb = StringBuilder()
  for c in raw {
    let code = c.to_int()
    let bad = code < 32 ||
      c == '/' ||
      c == '\\' ||
      c == ':' ||
      c == '*' ||
      c == '?' ||
      c == '"' ||
      c == '<' ||
      c == '>' ||
      c == '|'
    sb.write_char(if bad { '_' } else { c })
  }
  let trimmed = sb.to_string().trim(chars=" .").to_owned()
  if trimmed.is_empty() || trimmed == "." || trimmed == ".." {
    return fallback
  }
  let out = StringBuilder()
  let mut count = 0
  for c in trimmed {
    if count >= 180 {
      break
    }
    out.write_char(c)
    count = count + 1
  }
  let r = out.to_string()
  if r.is_empty() {
    fallback
  } else {
    r
  }
}

///|
fn cut_once(s : String, delim : Char) -> (String, String) {
  let a = StringBuilder()
  let b = StringBuilder()
  let mut after = false
  for c in s {
    if !after && c == delim {
      after = true
      continue
    }
    if after {
      b.write_char(c)
    } else {
      a.write_char(c)
    }
  }
  (a.to_string(), b.to_string())
}

///|
/// Chooses a filename for a download URL: `?filename=...` override wins, then
/// last URL path segment, then `fallback`. Always sanitized.
fn filename_from_url(raw_url : String, fallback : String) -> String {
  let (before_frag, _) = cut_once(raw_url, '#')
  let (path_part, query_part) = cut_once(before_frag, '?')
  for seg in query_part.split("&") {
    let (name, val) = cut_once(seg.to_owned(), '=')
    if name == "filename" {
      return sanitize_filename(pct_decode(val, true), fallback)
    }
  }
  let mut last_seg = ""
  for seg in path_part.split("/") {
    last_seg = seg.to_owned()
  }
  sanitize_filename(pct_decode(last_seg, false), fallback)
}

///|
fn fmt_fixed1(v : Double) -> String {
  let vv = if v < 0.0 { 0.0 } else { v }
  let t = (vv * 10.0 + 0.5).to_int()
  (t / 10).to_string() + "." + (t % 10).to_string()
}

///|
fn fmt_bytes(n : Double) -> String {
  if n < 0.0 {
    return "0 B"
  }
  if n < 1024.0 {
    return n.to_int().to_string() + " B"
  }
  let kb = n / 1024.0
  if kb < 1024.0 {
    return fmt_fixed1(kb) + " KB"
  }
  let mb = kb / 1024.0
  if mb < 1024.0 {
    return fmt_fixed1(mb) + " MB"
  }
  fmt_fixed1(mb / 1024.0) + " GB"
}

///|
fn fmt_speed(bps : Double) -> String {
  if bps < 1.0 {
    return "0 B/s"
  }
  fmt_bytes(bps) + "/s"
}

///|
fn fmt_eta(downloaded : Double, total : Double, speed_bps : Double) -> String {
  if total <= 0.0 || speed_bps < 1024.0 {
    return "--"
  }
  let rem = total - downloaded
  if rem <= 0.0 {
    return "0s"
  }
  let q = rem / speed_bps
  let qi = q.to_int()
  let secs = if qi.to_double() < q { qi + 1 } else { qi }
  if secs < 60 {
    secs.to_string() + "s"
  } else if secs < 3600 {
    (secs / 60).to_string() + "m " + (secs % 60).to_string() + "s"
  } else {
    (secs / 3600).to_string() + "h " + (secs % 3600 / 60).to_string() + "m"
  }
}

///|
fn progress_pct(downloaded : Double, total : Double) -> Int32 {
  if total <= 0.0 {
    return 0
  }
  let ip = (downloaded * 100.0 / total).to_int()
  if ip < 0 {
    0
  } else if ip > 100 {
    100
  } else {
    ip
  }
}

///|
/// Parses a speed-limit field in MB/s (decimal allowed, `0` = unlimited,
/// maximum `1024` MB/s). Returns kbps, or `None` for malformed input.
fn parse_limit_kbps(text : String) -> Int32? {
  let s = text.trim().to_owned()
  if s.is_empty() {
    return Some(0)
  }
  let mut whole = 0
  let mut frac = 0
  let mut frac_scale = 1
  let mut seen_dot = false
  let mut digits = 0
  for c in s {
    if c == '.' && !seen_dot {
      seen_dot = true
      continue
    }
    let code = c.to_int()
    if code < 48 || code > 57 {
      return None
    }
    let d = code - 48
    digits = digits + 1
    if !seen_dot {
      whole = whole * 10 + d
      if whole > 1024 {
        return None
      }
    } else if frac_scale < 1000 {
      frac = frac * 10 + d
      frac_scale = frac_scale * 10
    }
  }
  if digits == 0 {
    return None
  }
  let mb = whole.to_double() + frac.to_double() / frac_scale.to_double()
  if mb > 1024.0 {
    return None
  }
  Some((mb * 1024.0 + 0.5).to_int())
}

///|
fn make_queued_task(
  key : Int32,
  slot : Int32,
  url : String,
  filename : String,
  dir? : String,
) -> TaskItem {
  {
    key,
    slot,
    simulated: false,
    url,
    filename,
    dir: normalize_dir(dir.unwrap_or(default_dir())),
    status: RowStatus::Queued,
    http_status: 0,
    err_code: 0,
    err_detail: 0,
    downloaded: 0.0,
    total: 0.0,
    speed_bps: 0.0,
  }
}

///|
fn push_bounded(arr : Array[Double], v : Double) -> Array[Double] {
  let out = arr.copy()
  out.push(v)
  while out.length() > HIST_LEN {
    let _ = out.remove(0)
  }
  out
}

///|
fn hist_for(hists : Array[(Int32, Array[Double])], key : Int32) -> Array[Double] {
  for (k, h) in hists {
    if k == key {
      return h
    }
  }
  []
}

///|
fn set_hist_for(
  hists : Array[(Int32, Array[Double])],
  key : Int32,
  h : Array[Double],
) -> Array[(Int32, Array[Double])] {
  let out = hists.copy()
  for i = 0; i < out.length(); i = i + 1 {
    let (k, _) = out[i]
    if k == key {
      out[i] = (key, h)
      return out
    }
  }
  out.push((key, h))
  out
}

///|
/// Merges an engine snapshot into the model and computes smoothed per-task
/// transfer speeds from `last_poll_s` -> `now_s`. Pure and deterministic.
/// Keeps histories only for task keys still present in `tasks`.
fn prune_hists_for(
  hists : Array[(Int32, Array[Double])],
  tasks : Array[TaskItem],
) -> Array[(Int32, Array[Double])] {
  let out : Array[(Int32, Array[Double])] = []
  for (hk, h) in hists {
    if find_item(tasks, hk) is Some(_) {
      out.push((hk, h))
    }
  }
  out
}

///|
/// Clears `expanded_key` when the referenced task row no longer exists.
fn prune_expanded_for(expanded : Int32?, tasks : Array[TaskItem]) -> Int32? {
  match expanded {
    Some(k) => if find_item(tasks, k) is Some(_) { expanded } else { None }
    None => None
  }
}

///|
/// Picks a filename that does not collide with existing non-canceled rows in
/// the same directory (`file.zip` -> `file (2).zip`, ...) so two downloads
/// never interleave writes into one shared `.part` file.
fn dedup_filename(fname : String, dir : String, tasks : Array[TaskItem]) -> String {
  let norm_dir = normalize_dir(dir)
  let fc = fname.to_array()
  let dot = last_index_of_char(fc, '.')
  let (stem, suffix) = if dot > 0 {
    (slice_chars(fc, 0, dot), slice_chars(fc, dot, fc.length()))
  } else {
    (fname, "")
  }
  fn taken(name : String) -> Bool {
    for t in tasks {
      if t.status != RowStatus::Canceled &&
        normalize_dir(t.dir) == norm_dir &&
        t.filename == name {
        return true
      }
    }
    false
  }
  if !taken(fname) {
    return fname
  }
  let mut n = 2
  let mut cand = stem + " (2)" + suffix
  while taken(cand) {
    n = n + 1
    cand = stem + " (" + n.to_string() + ")" + suffix
  }
  cand
}

///|
fn merge_snapshot(m : Model, snap : Array[RawTask], now_s : Double) -> Model {
  let dt = if m.last_poll_s >= 0.0 && now_s > m.last_poll_s {
    now_s - m.last_poll_s
  } else {
    POLL_MS.to_double() / 1000.0
  }
  let by_slot : Map[Int32, RawTask] = Map([])
  for r in snap {
    by_slot[r.slot] = r
  }
  let mut total_speed = 0.0
  let mut task_hists = m.task_hists.copy()
  let tasks = m.tasks.map(fn(t : TaskItem) {
    if t.simulated || t.slot < 0 {
      total_speed = total_speed + t.speed_bps
      return t
    }
    match by_slot.get(t.slot) {
      None => t
      Some(r) => {
        let st_engine = row_from_c_state(r.state)
        // While a resume is pending in the model (`Queued`), do not let a stale
        // engine Paused/Canceled snapshot flip it back before resume_task starts.
        let st = if t.status == RowStatus::Queued &&
          (st_engine == RowStatus::Paused || st_engine == RowStatus::Canceled) {
          RowStatus::Queued
        } else {
          st_engine
        }
        let speed = if st == RowStatus::Downloading &&
          r.downloaded >= t.downloaded {
          let inst = (r.downloaded - t.downloaded) / dt
          if t.speed_bps > 0.0 {
            t.speed_bps * 0.4 + inst * 0.6
          } else {
            inst
          }
        } else {
          0.0
        }
        total_speed = total_speed + speed
        if st == RowStatus::Downloading || t.status == RowStatus::Downloading {
          task_hists = set_hist_for(
            task_hists,
            t.key,
            push_bounded(hist_for(task_hists, t.key), speed),
          )
        }
        {
          ..t,
          status: st,
          http_status: r.http_status,
          err_code: r.err_code,
          err_detail: r.win32_err,
          downloaded: r.downloaded,
          total: r.total,
          speed_bps: speed,
        }
      }
    }
  })
  let live_work = has_active_work(tasks)
  let next_global = if live_work || m.global_hist.length() > 0 {
    push_bounded(m.global_hist, total_speed)
  } else {
    m.global_hist
  }
  {
    ..m,
    tasks,
    last_poll_s: now_s,
    task_hists: prune_hists_for(task_hists, tasks),
    expanded_key: prune_expanded_for(m.expanded_key, tasks),
    global_hist: next_global,
  }
}

///|
/// Sample rows for storyboard / UI preview (purely in-model, no network).
fn sample_tasks(base_key : Int32) -> Array[TaskItem] {
  [
    {
      ..make_queued_task(
        base_key, -1, "http://127.0.0.1/ubuntu-24.04-desktop.iso", "ubuntu-24.04-desktop.iso",
      ),
      simulated: true,
      status: RowStatus::Downloading,
      http_status: 200,
      downloaded: 3229614080.0,
      total: 5930000000.0,
      speed_bps: SAMPLE_SPEED_BPS,
    },
    {
      ..make_queued_task(
        base_key + 1,
        -1,
        "http://127.0.0.1/dataset-backup.tar.zst",
        "dataset-backup.tar.zst",
      ),
      simulated: true,
      status: RowStatus::Paused,
      http_status: 200,
      downloaded: 268435456.0,
      total: 838860800.0,
    },
    {
      ..make_queued_task(
        base_key + 2,
        -1,
        "http://127.0.0.1/fonts-release-v3.zip",
        "fonts-release-v3.zip",
      ),
      simulated: true,
      status: RowStatus::Completed,
      http_status: 200,
      downloaded: 48234496.0,
      total: 48234496.0,
    },
    {
      ..make_queued_task(
        base_key + 3,
        -1,
        "http://127.0.0.1/private/missing-build.exe",
        "missing-build.exe",
      ),
      simulated: true,
      status: RowStatus::Failed,
      http_status: 404,
      err_code: 3,
      downloaded: 0.0,
    },
  ]
}

///|
fn error_text(t : TaskItem) -> String {
  match t.err_code {
    1 => "Invalid URL"
    2 => "Connection failed (code " + t.err_detail.to_string() + ")"
    3 =>
      if t.http_status > 0 {
        "HTTP " + t.http_status.to_string()
      } else {
        "HTTP error"
      }
    4 => "File write error"
    5 => "Connection interrupted (code " + t.err_detail.to_string() + ")"
    6 => "HTTP engine unsupported on this OS build"
    _ => "Error"
  }
}

///|
fn task_matches_filter(t : TaskItem, f : FilterTab) -> Bool {
  match f {
    FilterTab::All => true
    FilterTab::Active =>
      t.status == RowStatus::Downloading ||
      t.status == RowStatus::Connecting ||
      t.status == RowStatus::Queued
    FilterTab::Paused => t.status == RowStatus::Paused
    FilterTab::Done => t.status == RowStatus::Completed
    FilterTab::Failed =>
      t.status == RowStatus::Failed || t.status == RowStatus::Canceled
  }
}

///|
fn filtered_tasks(m : Model) -> Array[TaskItem] {
  m.tasks.filter(fn(t) { task_matches_filter(t, m.filter) })
}

///|
/// Deterministic wave history for sample preview rows so charts and hero
/// sparklines render rich frames without any random or wall-clock input.
fn synth_hist(peak_bps : Double, phase : Double) -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < HIST_LEN; i = i + 1 {
    let x = i.to_double() * 0.21 + phase
    let wave = 0.72 + 0.18 * @math.sin(x) + 0.1 * @math.sin(x * 2.3 + 1.1)
    let v = if peak_bps > 0.0 { peak_bps * wave } else { 0.0 }
    out.push(v)
  }
  out
}

///|
fn sample_histories(tasks : Array[TaskItem]) -> Array[(Int32, Array[Double])] {
  let out : Array[(Int32, Array[Double])] = []
  for t in tasks {
    out.push((t.key, synth_hist(t.speed_bps, t.key.to_double() * 0.9)))
  }
  out
}
