// Shared support for TEA demos: CLI (`--screenshot` / `--storyboard` /
// `--frames` / `--size`), the `Story` headless storyboard driver, the
// runtime's virtual clock (`now()` / `tick`), deterministic PNG saving
// through `mizchi/image`, and `Fx` (ShaderEffect + fallback colour) helpers.

///|
#borrow(path, data)
extern "c" fn write_file_ffi(path : String, data : Bytes, len : Int) -> Int = "mb_sup_write_file"

///|
#borrow(path)
extern "c" fn mkdirs_ffi(path : String) -> Int = "mb_sup_mkdirs"

///|
#borrow(path)
extern "c" fn exists_ffi(path : String) -> Int = "mb_sup_exists"

///|
/// Writes all of `data` to binary file `path`; returns `true` on success.
///
/// Opens `path` with `fopen(..., "wb")` (creating a new file or truncating an
/// existing one) and writes `data.length()` bytes via the C stub. Does **not**
/// create missing parent directories — call `mkdir_all` on the parent directory
/// first. Returns `false` if `path` cannot be opened, or if the number of bytes
/// written differs from `data.length()` (for example on a full disk).
pub fn write_file(path : String, data : Bytes) -> Bool {
  write_file_ffi(path, data, data.length()) == 0
}

///|
extern "c" fn wall_ms_ffi() -> Int = "mb_sup_wall_ms"

///|
/// Real OS monotonic wall-clock milliseconds (`Int`), masked to 31 bits
/// (`0x7fffffff` max, wrapping roughly every 24.86 days): `GetTickCount64` on
/// Windows, `CLOCK_MONOTONIC` on POSIX.
///
/// Independent of the runtime's virtual clock (`now()`): advancing virtual time
/// with `advance`, `Session::tick` or `Story::tick` does not change `wall_ms()`.
/// Per project convention, `wall_ms()` is only for wall-time budget guards
/// inside test harness loops (e.g. bounding how long a test loop may run in real
/// time) — never read it in `Model`/`update`/`view`/`story`, which must use the
/// deterministic virtual clock `now()` for timing and animations.
pub fn wall_ms() -> Int {
  wall_ms_ffi()
}

///|
/// Creates directory `path` and any missing parent directories (recursive
/// `mkdir`). Accepts both `/` and `\` separators and skips bare Windows drive
/// prefixes such as `D:`.
///
/// Returns `true` when `path` exists afterwards (`stat` succeeds, including
/// when it already existed before the call), and `false` for an empty `path`
/// (`""`) or when directory creation failed and `path` still does not exist.
pub fn mkdir_all(path : String) -> Bool {
  mkdirs_ffi(path) == 0
}

///|
/// Whether `path` can be opened for reading (`fopen(path, "rb")` succeeds).
///
/// Returns `false` when `path` does not exist or cannot be opened for reading
/// (e.g. permission denied); does not write to or modify the file. Use
/// `mkdir_all` first before writing into a new directory with `write_file` or
/// `save_png`.
pub fn file_exists(path : String) -> Bool {
  exists_ffi(path) != 0
}

// ---- command line ----------------------------------------------------------

///|
fn find_arg(args : Array[String], flag : String) -> String? {
  @ui.arg_from(args, flag)
}

///|
/// Delegates to `@ui.arg(flag)`: returns the value following the first exact
/// occurrence of `flag` in the process command line (`@env.args()`), e.g.
/// `arg("--screenshot")` returns `Some("out.png")` for `--screenshot out.png`.
///
/// Returns `None` when `flag` is absent or appears only as the last argument
/// with no following token (`@ui.arg_from` needs `i < args.length() - 1`). Use
/// `has_flag` for boolean flags that may appear at the end with no value. For a
/// non-process argument array (such as a test's `args`), use `@ui.arg_from(args, flag)`.
pub fn arg(flag : String) -> String? {
  @ui.arg(flag)
}

///|
/// Delegates to `@ui.has_flag(flag)`: returns `true` when `flag` appears as an
/// exact argument anywhere in the process command line (`@env.args()`).
///
/// Unlike `arg`, a bare trailing flag (last element of `@env.args()`) is still
/// detected. Use `@ui.has_flag_from(args, flag)` to test an explicit array.
pub fn has_flag(flag : String) -> Bool {
  @ui.has_flag(flag)
}

///|
/// Delegates to `@ui.parse_size(text, default)`: parses `"WxH"` where `W` and
/// `H` are strict positive decimal integers (`1..2147483647`, digits only)
/// separated by a single `x` or `X` (e.g. `"800x600"`, `"320X180"`).
///
/// Returns `default` when malformed: zero or negative dimension, empty side,
/// whitespace or signs (`" 800x600"`, `"-1x5"` fail — input is not trimmed),
/// more than one separator (`"800x600x2"`), missing `x`/`X`, or values above
/// `2147483647`. Leading zeros (`"0800x0600"`) are accepted.
///
/// Example:
/// ```mbt nocheck
/// let a = parse_size("800x600", (640, 480))
/// let b = parse_size("0x600", (640, 480))
/// let c = parse_size("800x600x2", (640, 480))
/// ignore((a, b, c))
/// ```
pub fn parse_size(text : String, default : (Int, Int)) -> (Int, Int) {
  @ui.parse_size(text, default)
}

///|
fn parent_dir(path : String) -> String {
  let norm = path.replace_all(old="\\", new="/")
  match norm.rev_find("/") {
    Some(p) if p > 0 => norm[:p].to_owned()
    _ => ""
  }
}

///|
/// Delegates to `@ui.size_arg(default_width, default_height)`: returns the
/// window size from `--size WxH` on the process command line (`@env.args()`),
/// falling back to `(default_width, default_height)` when `--size` is absent,
/// has no following value, or fails `parse_size`.
///
/// Use `@ui.size_arg_from(args, default_width, default_height)` for an explicit
/// `args` array. `run_app` / `run_app_with_args` apply `--size` themselves on
/// top of their `width`/`height` defaults (without calling `size_arg`).
pub fn size_arg(default_width : Int, default_height : Int) -> (Int, Int) {
  @ui.size_arg(default_width, default_height)
}

// ---- virtual clock ---------------------------------------------------------

///|
/// Current time in seconds (`Double`) on `@ui`'s deterministic virtual clock:
/// `@ui.now_ms().to_double() / 1000.0` (milliseconds from `@ui.now_ms` scaled to
/// seconds).
///
/// This is the clock that drives `Transition`/`Keyframes` animations,
/// `@cmd.delay` timers, `@sub.every` subscriptions and `on_animation_frame`.
/// `now()` never reads OS time and never advances by itself:
/// - It starts at `0.0` (and is reset to `0.0` by `@ui.reset_runtime()`).
/// - It advances only via positive `ms` passed to `@ui.tick(ms)`,
///   `Session::tick(ms)`, `advance(session, ms)` or `Story::tick(ms)`. There is
///   no `set_now` helper in `@demos` or `@ui` — move time forward by ticking.
/// - In native window mode (`App::run`), `@ui` schedules timer ticks from
///   monotonic time when timers/animations are active.
///
/// Determinism rule: read `now()` in `Model`/`update`/`view`/`story` instead of
/// `wall_ms()` or OS time, and never use unseeded randomness in `view`/`story`
/// (use deterministic functions of state or virtual time, such as
/// `fract(k * 0.618034 + phase)`). For deterministic ordering of data derived
/// from `Map`/`Set`, sort keys with `str_cmp`/`str_less` before rendering.
///
/// Example:
/// ```mbt nocheck
/// let t0 = now()
/// let _ = @ui.tick(250)
/// let t1 = now()
/// ignore(t1 - t0)
/// ```
pub fn now() -> Double {
  @ui.now_ms().to_double() / 1000.0
}

///|
/// Advances the shared virtual clock by `ms` milliseconds and repaints `session`
/// (delegates to `Session::tick(ms)`, which calls `@ui.tick(ms)` then `session.flush()`).
///
/// Fires due `Cmd::delay` one-shot timers, advances `every` subscriptions,
/// emits one animation frame at the new virtual timestamp, drains resulting
/// jobs and repaints the session. For `ms > 0` the clock moves forward by `ms`
/// milliseconds (`now()` increases by `ms / 1000.0` unless timer callbacks also
/// tick). For `ms <= 0` the clock value does not increase (timers are checked
/// with step `0`) but the frame/animation drain and `session.flush()` still run.
/// Affects the global `@ui` clock (shared by all sessions on that runtime), not
/// just `session` alone.
pub fn advance(session : @ui.Session, ms : Int) -> Unit {
  session.tick(ms)
}

// ---- PNG -------------------------------------------------------------------

///|
/// Delegates to `@ui.encode_png_rgb(pixels, w, h)`: encodes premultiplied
/// `0xAARRGGBB` pixels (memory byte order per pixel: B, G, R, A, 4 bytes/pixel)
/// into an opaque RGB PNG (`Bytes`), compositing alpha over the dark demo
/// background `(29, 29, 29)`.
///
/// Uses pure-MoonBit `mizchi/image` PNG encoding (RGB color mode, no alpha
/// channel in the output PNG — every output pixel has alpha 255). For each
/// pixel it computes `out_c = clamp(src_c + 29 * (255 - a) / 255, 0, 255)` from
/// premultiplied channels. Returns `b""` when `w <= 0` or `h <= 0` (or if PNG
/// encoding raises an error). Short `pixels` buffers are zero-padded before
/// compositing (missing pixels composite to the `(29, 29, 29)` background).
/// Deterministic across processes on the same inputs.
///
/// Example:
/// ```mbt nocheck
/// let px = b"\x00\x00\xc8\xff\x00\x00\x00\x00"
/// let png = encode_png_rgb(px, 2, 1)
/// ignore(png.length())
/// ```
pub fn encode_png_rgb(pixels : Bytes, w : Int, h : Int) -> Bytes {
  @ui.encode_png_rgb(pixels, w, h)
}

///|
/// Encodes premultiplied `0xAARRGGBB` (`pixels`, BGRA bytes, `w * h` pixels) via
/// `encode_png_rgb` and writes the resulting opaque RGB PNG to `path` with
/// `write_file`.
///
/// `w` and `h` are pixel dimensions in pixels. Returns `true` only when
/// encoding succeeded (`png.length() > 0`, so `w > 0` and `h > 0`) and the file
/// was fully written; returns `false` on encode failure or file write failure
/// (e.g. missing parent directory — call `mkdir_all` on the parent directory
/// first). Used by `Story::shot` and `run_app`'s `--screenshot` path.
pub fn save_png(path : String, w : Int, h : Int, pixels : Bytes) -> Bool {
  let png = encode_png_rgb(pixels, w, h)
  if png.length() == 0 {
    false
  } else {
    write_file(path, png)
  }
}

// ---- Story -----------------------------------------------------------------

///|
/// Headless storyboard driver: wraps a mounted `@ui.Session`, an output
/// directory `dir`, capture size `(width, height)` and a count of saved frames.
///
/// Input helpers (`click`, `hover`, `press`/`release`, `drag`, `key`/`type_text`,
/// `wheel`, `focus`, ...) drive the real `@ui.Session` input/event dispatch
/// path (the same handlers, bubbling, native widget islands and virtual clock
/// used by window input), not simulated direct model calls, and save nothing
/// until `shot` or `play` is called. `shot(name)` flushes the session and saves
/// `dir/<name>.png` as an opaque RGB PNG composited over `(29, 29, 29)`.
///
/// Ownership and determinism rules:
/// - `Story` borrows `session` — it has no `free()` method and never frees the
///   session itself. When you construct a `Story` manually (instead of via
///   `run_app`), call `session.free()` (and `@kit.text_sync()` as in
///   `run_app_with_args`) yourself after the story finishes.
/// - `dir` must exist before `shot` writes into it (`Story` never creates
///   directories; `run_app`/`run_app_with_args` call `mkdir_all(dir)` first).
/// - Advance time with `tick(ms)` / `play(name, steps)` on the virtual clock
///   (`now()` seconds); do not use `wall_ms()` in stories. Keep generated lists
///   in `view`/`story` deterministic (sort `Map`/`Set` keys with `str_cmp` /
///   `str_less` rather than relying on hash iteration or `String` `<` shortlex).
///
/// Example:
/// ```mbt nocheck
/// let run_story = fn(s : Story) -> Unit {
///   let _ = s.shot("00-initial")
///   let _ = s.click("play")
///   s.play("01-playing", [0, 250, 1000])
///   s.tick(50)
///   ignore(s.session())
/// }
/// ignore(run_story)
/// ```
pub struct Story {
  priv session : @ui.Session
  priv dir : String
  priv width : Int
  priv height : Int
  priv mut shots : Int
}

///|
/// Wraps an already-mounted headless `session` (typically from
/// `app.mount_headless(width=..., height=..., theme=...)`) for storyboard
/// capture into `dir`.
///
/// `width` and `height` (in pixels) are stored as the capture dimensions used
/// by `shot`/`save_png` — pass the same dimensions the session was mounted with,
/// because `session.pixels()` is read at the session raster's size while
/// `save_png` indexes it using `(width, height)`. Initializes the saved-frame
/// counter `shots()` to `0`. Does not create `dir` on disk (call `mkdir_all(dir)`
/// first if needed) and does not take ownership of `session` (the caller frees
/// `session`; `Story` never frees it).
pub fn Story::new(
  session : @ui.Session,
  dir : String,
  width : Int,
  height : Int
) -> Story {
  {
    session,
    dir,
    width,
    height,
    shots: 0,
  }
}

///|
/// Returns the underlying headless `@ui.Session` driven by this story.
///
/// Borrowed handle: the session is owned by whoever created/mounted it (or by
/// the caller who passed it to `Story::new`), not by `Story` — do not call
/// `.free()` on it while still using the `Story`, and do not free it twice.
/// Useful for `Session` APIs not wrapped on `Story` (for example
/// `click_id(id, tick_ms?=...)`, `text_input_focused()`, or `resize`).
pub fn Story::session(self : Story) -> @ui.Session {
  self.session
}

///|
/// Returns the output directory string passed to `Story::new` (unchanged).
///
/// `shot` joins paths as `dir + "/" + name + ".png"` (no separator normalization
/// on `dir` itself — pass `dir` without a trailing `/` for clean paths; the
/// string is a file path prefix, not a URL or handle). Used by `shot` and
/// `play` when writing frames.
pub fn Story::dir(self : Story) -> String {
  self.dir
}

///|
/// Returns the capture width in pixels stored at `Story::new` (passed to
/// `save_png` by `shot`). Fixed for the `Story`'s lifetime — not re-queried
/// from the session if the session is later resized.
pub fn Story::width(self : Story) -> Int {
  self.width
}

///|
/// Returns the capture height in pixels stored at `Story::new` (passed to
/// `save_png` by `shot`). Fixed for the `Story`'s lifetime — not re-queried
/// from the session if the session is later resized.
pub fn Story::height(self : Story) -> Int {
  self.height
}

///|
/// Number of frames successfully saved so far via `shot` (and therefore also
/// via `play`, which calls `shot` for each step). Starts at `0` and increments
/// by 1 only on a successful `shot`; failed writes do not increment it.
pub fn Story::shots(self : Story) -> Int {
  self.shots
}

///|
/// Flushes the session and saves the current rendered frame as
/// `<dir>/<name>.png`.
///
/// Calls `self.session.flush()` first so layout/paint reflect the current model
/// and virtual clock (`now()`), reads the framebuffer via `session.pixels()`
/// (`b""` if unavailable), and writes `dir + "/" + name + ".png"` through
/// `save_png` at `self.width` x `self.height` pixels (premultiplied alpha
/// composited over `(29, 29, 29)` into an opaque RGB PNG). `name` is used
/// literally with `.png` appended (no numbering is added by `shot` itself).
///
/// Returns `true` and increments `shots()` by 1 only when the PNG was written
/// successfully; returns `false` without incrementing on encode/write failure
/// (for example when `dir` does not exist — `shot` never creates directories).
pub fn Story::shot(self : Story, name : String) -> Bool {
  self.session.flush()
  let px = self.session.pixels().unwrap_or(b"")
  let ok = save_png(self.dir + "/" + name + ".png", self.width, self.height, px)
  if ok {
    self.shots = self.shots + 1
  }
  ok
}

///|
/// Advances the virtual clock by `ms` milliseconds and repaints the session
/// (`session.tick(ms)` — runs due timers/subscriptions and `session.flush()`).
///
/// Does not save a PNG and does not change `shots()` — call `shot` afterwards to
/// capture the new frame. For `ms <= 0` the virtual clock value does not
/// increase (see `advance`).
pub fn Story::tick(self : Story, ms : Int) -> Unit {
  self.session.tick(ms)
}

///|
fn pad4(n : Int) -> String {
  let s = n.to_string()
  if n < 10 {
    "000" + s
  } else if n < 100 {
    "00" + s
  } else if n < 1000 {
    "0" + s
  } else {
    s
  }
}

///|
/// Captures a time-lapse sequence at millisecond offsets `steps` and saves each
/// frame as `<dir>/<name>-XXXXms.png`.
///
/// `steps` entries are cumulative millisecond offsets relative to the moment
/// `play` is called (not deltas and not absolute `now()` values), normally in
/// ascending order (`steps = []` saves nothing). Tracks previous offset `at`
/// starting at `0`; for each `ms` in `steps` (in array order) it:
/// 1. Calls `self.tick(ms - at)` — advancing the virtual clock by `ms - at` ms
///    and flushing (for ascending `steps`, non-negative deltas; if `ms < at` the
///    clock value does not move backwards).
/// 2. Sets `at = ms` and calls `self.shot(name + "-" + pad4(ms) + "ms")`, which
///    flushes once more, saves the PNG and increments `shots()` on success.
///
/// `XXXX` is `ms` zero-padded to at least 4 digits (`0` -> `"0000"`, `250` ->
/// `"0250"`, `1000` -> `"1000"`, `12345` -> `"12345"`). For example
/// `s.play("01-playing", [0, 250, 1000])` writes `01-playing-0000ms.png` (at the
/// current clock time, without advancing time for the `0` step),
/// `01-playing-0250ms.png` (250 ms later) and `01-playing-1000ms.png` (750 ms
/// after that), leaving the virtual clock at start + 1000 ms. Individual `shot`
/// failures are ignored (`play` continues and returns `Unit`); duplicate `ms`
/// values overwrite the earlier file of the same name.
pub fn Story::play(self : Story, name : String, steps : Array[Int]) -> Unit {
  let mut at = 0
  for i = 0; i < steps.length(); i = i + 1 {
    let ms = steps[i]
    self.tick(ms - at)
    at = ms
    let _ = self.shot(name + "-" + pad4(ms) + "ms")
  }
}

///|
/// Returns the absolute rectangle `(x, y, w, h)` in window/raster logical
/// pixels (`Double`) of the first laid-out node with element id `id` (via
/// `session.bounds(id)` from the last computed layout `nodes`).
///
/// Panics/aborts (`abort("story: no #" + id)`) when no rendered node has that
/// `id` — use `self.session().bounds(id)` when you want a `None` option or
/// `session.click_id(id)` when clicking an optional element. Does not flush
/// first itself, so read bounds after `mount_headless` (which flushes) or after
/// an input/tick/`shot` call.
pub fn Story::bounds(self : Story, id : String) -> (Double, Double, Double, Double) {
  match self.session.bounds(id) {
    Some(b) => b
    None => abort("story: no #" + id)
  }
}

///|
/// Returns the centre `(x + w / 2.0, y + h / 2.0)` in window/raster logical
/// pixels (`Double`) of `#id`'s `bounds` rectangle. Aborts like `bounds` when
/// no element with `id` exists in the last computed frame.
pub fn Story::centre(self : Story, id : String) -> (Double, Double) {
  let (x, y, w, h) = self.bounds(id)
  (x + w / 2.0, y + h / 2.0)
}

///|
/// Returns the absolute rectangle `(x, y, w, h)` in window logical pixels of
/// the element whose own text node equals `label`.
///
/// Delegates to `session.bounds_by_text(label)`, which searches rendered text
/// nodes backwards from the end of the last computed frame (so later/topmost
/// painted match wins), requires exact string equality `t == label` (not
/// substring matching — contrast `has_text`), and returns the bounds of that
/// text node's **parent** element (e.g. a button's box, so clicking its centre
/// clicks the button rather than only its inner text box). Aborts
/// (`abort("story: no text " + label)`) when absent.
pub fn Story::bounds_by_text(
  self : Story,
  label : String
) -> (Double, Double, Double, Double) {
  match self.session.bounds_by_text(label) {
    Some(b) => b
    None => abort("story: no text " + label)
  }
}

///|
/// Returns the centre `(cx, cy)` in window logical pixels of the containing
/// element found by `bounds_by_text(label)` (exact own text `label`). Aborts
/// when no element has own text equal to `label`.
pub fn Story::centre_by_text(self : Story, label : String) -> (Double, Double) {
  let (x, y, w, h) = self.bounds_by_text(label)
  (x + w / 2.0, y + h / 2.0)
}

///|
/// Clicks the centre of `#id` (primary button) and returns whether handlers
/// handled the press or release.
///
/// Computes `centre(id)` (aborts if `#id` has no layout bounds) and calls
/// `session.click(x, y)`, which runs `session.press` then `session.release`:
/// dispatches `mousedown`/`pointerdown` and `mouseup`/`pointerup` and `click`
/// (on the pressed path when press/release targets match), updates hover/active
/// and focus state and native widget islands, synthesizes `dblclick` on rapid
/// repeat clicks, and flushes. The returned `Bool` is `Session::click`'s handled
/// result (`press || release` handled): `false` can occur on elements/native
/// inputs whose state changed without a DOM handler returning handled. Prefer
/// `session.click_id(id)` when a missing `id` should return `false` instead of
/// aborting.
pub fn Story::click(self : Story, id : String) -> Bool {
  let (x, y) = self.centre(id)
  self.session.click(x, y)
}

///|
/// Clicks at window pixel coordinates `(x, y)` (`Double`) via
/// `session.click(x, y)` (press then release at that point, with normal hit
/// testing, bubbling, focus updates and flush).
///
/// Does not abort on empty space (hit testing simply finds the node under the
/// point or root). Returns `Session::click`'s handled flag (`true` iff press or
/// release was handled by a handler/boundary/native event).
pub fn Story::click_at(self : Story, x : Double, y : Double) -> Bool {
  self.session.click(x, y)
}

///|
/// Clicks the centre of the containing element whose own text equals `label`
/// (via `centre_by_text(label)` + `session.click(x, y)`).
///
/// Uses exact own-text matching like `bounds_by_text` and clicks the parent
/// element's box. Aborts (`abort("story: no text " + label)`) when absent.
/// Returns `Session::click`'s handled flag.
pub fn Story::click_by_text(self : Story, label : String) -> Bool {
  let (x, y) = self.centre_by_text(label)
  self.session.click(x, y)
}

///|
/// Moves the pointer to the centre of `#id` (hover) via
/// `session.mouse_move(x, y)` (`centre(id)` in window pixels).
///
/// Updates `hover_path`, dispatches hover boundary events (`mouseover`/
/// `mouseenter`/`mouseout`/`mouseleave` as appropriate) and mouse/pointer move
/// events plus native input island hover, and flushes when state changes.
/// Returns `session.mouse_move`'s `Bool` (whether hover/boundary/handler/native
/// work or island repaint occurred). Aborts when `#id` has no bounds.
pub fn Story::hover(self : Story, id : String) -> Bool {
  let (x, y) = self.centre(id)
  self.session.mouse_move(x, y)
}

///|
/// Moves the pointer to window pixel position `(x, y)` (`Double`) via
/// `session.mouse_move(x, y)` — hover/pointer/mouse move dispatch and native
/// island hover at `(x, y)`, without element-id lookup.
///
/// Never aborts on coordinates outside elements. Returns
/// `session.mouse_move`'s `Bool` (whether anything changed or handled work).
pub fn Story::hover_at(self : Story, x : Double, y : Double) -> Bool {
  self.session.mouse_move(x, y)
}

///|
/// Presses the primary (left) mouse button at window pixel `(x, y)` via
/// `session.press(x, y)`.
///
/// Updates hover/active state and focus (like a real press), dispatches
/// `mousedown`/`pointerdown` from the hit node (respecting disabled nodes) and
/// native widget press routing, and flushes. Does not release — pair with
/// `release` (or use `click_at`/`click`/`drag`). Returns `session.press`'s
/// handled `Bool`.
pub fn Story::press(self : Story, x : Double, y : Double) -> Bool {
  self.session.press(x, y)
}

///|
/// Releases the primary (left) mouse button at window pixel `(x, y)` via
/// `session.release(x, y)`.
///
/// Clears active/pressed state, dispatches `mouseup`/`pointerup` and `click`
/// (when press/release paths match and button was pressed), delivers `mouseup`
/// to a `pointer_capture` element even if `(x, y)` is outside it, synthesizes
/// `dblclick` if the previous click on the same path was within 500 ms of
/// virtual `now_ms()`, and flushes. Returns `session.release`'s handled `Bool`.
pub fn Story::release(self : Story, x : Double, y : Double) -> Bool {
  self.session.release(x, y)
}

///|
/// Drags with the primary mouse button from `(x1, y1)` to `(x2, y2)` in window
/// pixel coordinates (`Double`).
///
/// Sequence: `session.press(x1, y1)`, then `n` interpolated
/// `session.mouse_move` positions at linear fractions `t = i / n` (`i` from `1`
/// to `n`) ending exactly at `(x2, y2)`, then `session.release(x2, y2)`.
/// `steps` (optional) is the number of pointer moves `n` — defaults to `8`,
/// and values `< 1` are treated as `1`. Return values of the underlying calls
/// are ignored (`Unit` return). Does not advance the virtual clock between
/// moves (only `tick`/`play`/`advance` tick time), and respects `@ui` pointer
/// capture (`pointer_capture` elements receive moves/releases outside their
/// bounds — useful with `dial_attrs`).
pub fn Story::drag(
  self : Story,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  steps? : Int
) -> Unit {
  let n = if steps.unwrap_or(8) < 1 { 1 } else { steps.unwrap_or(8) }
  let _ = self.session.press(x1, y1)
  for i = 1; i <= n; i = i + 1 {
    let t = i.to_double() / n.to_double()
    let _ = self.session.mouse_move(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)
  }
  let _ = self.session.release(x2, y2)
}

///|
/// Drags from the centre of `#id` to `(centre.x + dx, centre.y + dy)` by pixel
/// offset `(dx, dy)` (`Double`, in window pixels; negative `dx`/`dy` drag left/up).
///
/// Computes `centre(id)` and calls `drag(x, y, x + dx, y + dy, steps?=steps)`.
/// `steps` defaults to `8` (minimum 1). Aborts via `bounds` when `#id` has no
/// layout bounds; does not tick the virtual clock between moves.
pub fn Story::drag_id(
  self : Story,
  id : String,
  dx : Double,
  dy : Double,
  steps? : Int
) -> Unit {
  let (x, y) = self.centre(id)
  self.drag(x, y, x + dx, y + dy, steps?=steps)
}

///|
/// Synthesizes a named key press via `session.key("", name, 0)` (typed `text`
/// `""`, `keysym = name`, `mods = 0`).
///
/// With `text = ""`, `Keyboard` has `key() == name` and `code() == name`, all
/// modifier flags false and `repeat() == false`. Runs `@ui`'s full `Session::key`
/// pipeline: DOM `keydown` bubbling from focused node (or fallback node index
/// `1` when nothing has DOM focus), native widget island routing by keysym
/// (when focused on a native input — suitable for `"Return"`, `"Escape"`,
/// arrow keys like `"Down"`, `"Tab"`, `"BackSpace"`), `emit_key_down`
/// (`@sub.on_key_down` subscriptions), then `session.flush()`. Unless default
/// behavior is suppressed via `prevent_key_default`, named keys reach native
/// controls. Because `text` is `""`, prefer `type_text` for entering text
/// characters. Returns `session.key`'s handled `Bool`.
pub fn Story::key(self : Story, name : String) -> Bool {
  self.session.key("", name, 0)
}

///|
/// Synthesizes a Ctrl chord (or Ctrl+Shift) with named key `name` via
/// `session.key("", name, mods)` where `mods` is `3` when `shift` is `true` and
/// `2` otherwise.
///
/// The resulting `Keyboard` has `ctrl_key() == true`, `shift_key() == shift`,
/// `alt_key() == false`, `meta_key() == false`, `key() == name` and
/// `code() == name`, `text` `""`. Dispatches through the same `Session::key`
/// pipeline (DOM `keydown` -> native routing -> `@sub.on_key_down` -> flush).
/// `shift` is a required positional `Bool` parameter (`s.ctrl("z", false)` for
/// Ctrl+Z, `s.ctrl("z", true)` for Ctrl+Shift+Z). Returns `session.key`'s
/// handled `Bool`.
pub fn Story::ctrl(self : Story, name : String, shift : Bool) -> Bool {
  let mods = if shift {
    3
  } else {
    2
  }
  self.session.key("", name, mods)
}

///|
/// Types `text` one Unicode character (`Char`) at a time into the currently
/// focused element via `session.key(s, keysym, 0)`.
///
/// For each character `c` (iterated in code-point order): `s = c.to_string()`,
/// `keysym = "space"` when `c == ' '` and `s` otherwise. Each call to
/// `session.key` passes non-empty `text = s` (`Keyboard.key() == s`, `code() ==
/// keysym`), so DOM `keydown`/`input` (`TextData`) and native text-input island
/// editing both receive the character. Every character triggers its own
/// `session.key` (and thus a `session.flush()` per character); the virtual
/// clock is not advanced. Does not click or focus any element first — focus
/// the target beforehand (e.g. `type_into` or `click`), or call
/// `session.type_text(text, into=id)`. For special keys (`"Return"`,
/// `"Escape"`, arrows) use `key(name)` rather than control characters in `text`.
pub fn Story::type_text(self : Story, text : String) -> Unit {
  for c in text {
    let s = c.to_string()
    let keysym = if c == ' ' {
      "space"
    } else {
      s
    }
    let _ = self.session.key(s, keysym, 0)
  }
}

///|
/// Clicks `#id` to focus it, then types `text` one character at a time via
/// `type_text(text)`.
///
/// Calls `self.click(id)` (discarding its `Bool` handled result) followed by
/// `self.type_text(text)`. Aborts via `click`/`bounds` when `#id` has no layout
/// bounds. `type_into` focuses by clicking; if the click leaves `focus_path`
/// elsewhere, `Session::key` routes to `focus_path` (or native focus when
/// synced by click). Returns `Unit`.
pub fn Story::type_into(self : Story, id : String, text : String) -> Unit {
  let _ = self.click(id)
  self.type_text(text)
}

///|
/// Synthesizes a mouse wheel at window pixel `(x, y)` with deltas `(dx, dy)`
/// (`Double`) via `session.wheel(x, y, dx, dy)`.
///
/// `Session::wheel` behavior:
/// - Builds a `@common.Scroll` payload with `offset = (dx, dy)` (so `"wheel"`
///   `on_wheel` handlers reading `s.offset_pos()` receive `(dx, dy)` — this is
///   how `dial_attrs` reads `s.offset_pos().y`).
/// - Scrolls the nearest scrollable container under `(x, y)` by adding `dx`/`dy`
///   to its scroll offset (clamped to `[0, max(0, content_extent - view_size)]`
///   on `overflow: Scroll` or overflowing `Auto` containers), or routes wheel
///   input to a native input island widget under the pointer (step `-1` when
///   `dy > 0`, `+1` when `dy < 0`).
/// - Dispatches `"scroll"` (`ScrollData`) and `"wheel"` (`ScrollData`) events and
///   notifies `on_scroll` subscriptions (`emit_scroll`), then flushes.
///
/// Returns `true` when any of the scroll/handler/subscription/native paths
/// handled or changed something. Does not advance the virtual clock.
pub fn Story::wheel(
  self : Story,
  x : Double,
  y : Double,
  dx : Double,
  dy : Double
) -> Bool {
  self.session.wheel(x, y, dx, dy)
}

///|
/// Scrolls element `#id` programmatically to offset `(sx, sy)` (in pixels,
/// `Double`) via `session.scroll_to(id, sx, sy)` and repaints.
///
/// Target offsets are clamped to `[0, max(0, content_extent - box_size)]` on each
/// axis. Returns `true` when `#id` was found (a non-text, non-synthetic-root
/// node), including when the clamped target already equals the current scroll
/// offset (unchanged target returns `true` without an extra layout/paint).
/// Returns `false` without side effects when no node has id `id` or it is a text
/// node. Never aborts (unlike `click`/`bounds`).
pub fn Story::scroll_to(self : Story, id : String, sx : Double, sy : Double) -> Bool {
  self.session.scroll_to(id, sx, sy)
}

///|
/// Returns text strings of nodes in the last computed frame, in document
/// (flattened node order), via `session.texts()` (`Array[String]`).
///
/// Reads `nodes` from the last layout/flush (call an input helper, `tick` or
/// `shot` first if you need a fresh paint reflected). Entries are each node's
/// `Some(text)` string in pre-order document order — `Story` does not sort them.
///
/// Deterministic list ordering: if `view` or `story` renders rows built from a
/// `Map` or `Set`, never emit them in raw `Map`/`Set` iteration order (hash order
/// is not a stable alphabetical order). Collect and sort keys with `str_cmp` (or
/// filter with `str_less`) first: core `String` `<` compares by **length first**
/// (shortlex, so `"b" < "aa"` under `<`), whereas `str_cmp`/`str_less` (`str_util.mbt`)
/// compare **Unicode code-point by code point lexicographically** (`str_cmp` returns
/// negative / `0` / positive for `<` / `==` / `>`, matching UTF-8 lexicographic
/// order, so `"b" > "aa"` under `str_cmp`).
///
/// Example:
/// ```mbt nocheck
/// let m : Map[String, Int] = Map([("b", 2), ("aa", 1)])
/// let keys = m.keys().to_array()
/// keys.sort_by(fn(a : String, b : String) -> Int { str_cmp(a, b) })
/// let _ = keys
/// let _ = str_less("b", "aa")
/// ```
pub fn Story::texts(self : Story) -> Array[String] {
  self.session.texts()
}

///|
/// Whether any text node in the last computed frame contains `needle` as a
/// case-sensitive substring (`session.has_text(needle)`).
///
/// Checks `t.contains(needle)` for each entry of `session.texts()`. Substring
/// match, not exact equality — use `bounds_by_text(label)` for exact full-text
/// equality. Inspects the last computed frame (no implicit flush), and returns
/// `true` if `needle == ""` because every string contains `""`.
pub fn Story::has_text(self : Story, needle : String) -> Bool {
  self.session.has_text(needle)
}

///|
/// HTML markup string of the session's current virtual DOM tree
/// (`session.markup()` -> `html.val.render_to_string()`).
///
/// Serializes the `@html.Html` tree stored on the session (`self.html.val`) to
/// an HTML markup `String` (element tags, attributes, text). This is the
/// framework's virtual DOM serialization, not raw kit C widget source code and
/// not a pixel capture.
pub fn Story::markup(self : Story) -> String {
  self.session.markup()
}

///|
/// Returns the id string of the currently hovered node in the last computed
/// frame (`session.hovered()` from `hover_path`), or `None` when nothing is
/// hovered or the hover path is not present in `nodes`.
pub fn Story::hovered(self : Story) -> String? {
  self.session.hovered()
}

///|
/// Returns the id string of the currently DOM-focused node (`session.focused()`
/// from `focus_path`), or `None` when DOM `focus_path` is `None` (or not found
/// in `nodes`).
///
/// Note this tracks the framework's DOM `focus_path` — for whether a native
/// text-input island widget currently holds real kit text focus, query
/// `session().text_input_focused()` (or `IslandHost::focused()`) instead.
pub fn Story::focused(self : Story) -> String? {
  self.session.focused()
}

///|
/// Moves DOM focus to the element with HTML `id` (`session.focus_id(id)`).
///
/// Finds the first non-text rendered node (`tag != "#text"`) with `id` in the
/// last computed frame and calls `focus_index_set`: fires `blur`/`focus`
/// boundary events when the focus path changes, syncs native input island
/// focus and flushes. Returns `true` on success (including when `id` was
/// already focused), and `false` without side effects when no non-text node
/// has that `id` or the target (or an ancestor chain) is disabled. Never aborts
/// on missing `id`.
pub fn Story::focus(self : Story, id : String) -> Bool {
  self.session.focus_id(id)
}

///|
/// Double-clicks the centre of `#id` via two synchronous `session.click(x, y)`
/// calls, returning `a || b` (whether either click was handled).
///
/// Dispatches two full press/release cycles (two `click` events plus their
/// `mousedown`/`mouseup` events) without advancing the virtual clock in between,
/// so the second release sees `now_ms() - last_click_time == 0` on the same node
/// path (within `@ui`'s 500 ms virtual double-click window) and also fires a
/// `dblclick` event. `Story` returns `a || b` from the two clicks. Aborts via
/// `centre`/`bounds` when `#id` has no layout bounds.
pub fn Story::dblclick(self : Story, id : String) -> Bool {
  let (x, y) = self.centre(id)
  let a = self.session.click(x, y)
  let b = self.session.click(x, y)
  a || b
}

///|
/// Opens a context menu event (`contextmenu`) at the centre of `#id` via
/// `session.context_menu(x, y)`.
///
/// `Session::context_menu` dispatches `"contextmenu"` (`MouseData` with
/// `client` at `(x, y)`) bubbling from the element under `(x, y)` and flushes
/// the session. It dispatches only the `"contextmenu"` event — it does not
/// synthesize a right-button `mousedown`/`mouseup` pair, and opening a popup is
/// up to your `on_contextmenu` handler. Returns `true` when a handler handled
/// the event. Aborts via `centre`/`bounds` when `#id` has no layout bounds.
pub fn Story::context_click(self : Story, id : String) -> Bool {
  let (x, y) = self.centre(id)
  self.session.context_menu(x, y)
}

///|
/// Dispatches `contextmenu` at window pixel coordinates `(x, y)` via
/// `session.context_menu(x, y)` and flushes (same behavior as `context_click`
/// without element-id lookup). Returns `true` when a handler handled the
/// `contextmenu` event; does not abort on empty space.
pub fn Story::context_click_at(self : Story, x : Double, y : Double) -> Bool {
  self.session.context_menu(x, y)
}

///|
/// Dispatches a pinch/magnify gesture of `amount` at window pixel `(x, y)` via
/// `session.magnify(x, y, amount)`.
///
/// `Session::magnify` dispatches `"magnify"` with `DoubleData(amount)` bubbling
/// from the element under `(x, y)` and flushes. `amount` is the scale delta per
/// kit convention (`0.1` = 10% larger, `-0.1` = 10% smaller). To receive it as
/// a `Double` in an element's `Attrs`, handle `"magnify"` with
/// `attrs.on_double("magnify", @cmd.Emit(fn(v : Double) -> @cmd.Cmd { ... }))`
/// (`Attrs::on_double` unwraps `DoubleData`; note it is distinct from
/// `on_dblclick` for double-clicks). Returns `true` when a handler handled the
/// event; does not advance the virtual clock.
pub fn Story::magnify(
  self : Story,
  x : Double,
  y : Double,
  amount : Double
) -> Bool {
  self.session.magnify(x, y, amount)
}

///|
/// Dispatches a pinch/magnify gesture of `amount` at the centre of `#id` via
/// `session.magnify(cx, cy, amount)` (`centre(id)` in window pixels).
///
/// Same `"magnify"` `DoubleData(amount)` dispatch and flush as `magnify`, with
/// coordinates taken at the element centre. Returns `true` when a handler
/// handled the event; aborts via `centre`/`bounds` when `#id` has no layout
/// bounds.
pub fn Story::magnify_on(self : Story, id : String, amount : Double) -> Bool {
  let (x, y) = self.centre(id)
  self.session.magnify(x, y, amount)
}

// ---- run_app ---------------------------------------------------------------

///|
/// Resolves demo CLI flags from the process command line (`@env.args()`) and
/// runs `app` — delegates to `run_app_with_args(app, @env.args(), ...)` with all
/// optional parameters forwarded unchanged.
///
/// Mode precedence (first matching flag in this order wins, even when several
/// are passed):
/// 1. `--frames DIR`: calls `mkdir_all(DIR)` and runs `frames(DIR)` when `frames`
///    callback is given; no-op after `mkdir_all` when `frames` is omitted (and
///    still skips opening a window or mounting a headless session).
/// 2. `--storyboard DIR`: creates `DIR`, mounts a headless session and runs
///    `story(s)` (or saves one `DIR/00-initial.png` when `story` is omitted).
/// 3. `--screenshot FILE`: mounts a headless session and saves one opaque RGB
///    PNG to `FILE` (creating its parent directory; `story` is not called in
///    this mode).
/// 4. No mode flag: opens the native window via `app.run(title?=..., width=w,
///    height=h, theme?=...)` and blocks in the native event loop until closed.
///
/// Size: defaults to `(width.unwrap_or(640), height.unwrap_or(480))`, overridden
/// by `--size WxH` parsed with `parse_size(s, (base_w, base_h))` (so a malformed
/// `--size` falls back to your `width`/`height` defaults, not hardcoded 640x480).
/// Headless modes (`--storyboard` and `--screenshot`) run on the deterministic
/// virtual clock (`now()`), free their session when done and call
/// `@kit.text_sync()`. `--frames` does not mount a session itself — pass a
/// `frames` callback such as `fx_stills` or custom capture code.
///
/// Example:
/// ```mbt nocheck
/// let launch = fn(app : @ui.App) -> Unit {
///   run_app(
///     app,
///     title="Demo",
///     width=800,
///     height=600,
///     story=fn(s : Story) -> Unit {
///       ignore(s.shot("00-initial"))
///     },
///   )
/// }
/// ignore(launch)
/// ```
pub fn run_app(
  app : @ui.App,
  title? : String,
  width? : Int,
  height? : Int,
  theme? : @style.Theme,
  story? : (Story) -> Unit,
  frames? : (String) -> Unit
) -> Unit {
  run_app_with_args(
    app,
    @env.args(),
    title?=title,
    width?=width,
    height?=height,
    theme?=theme,
    story?=story,
    frames?=frames,
  )
}

///|
/// `run_app` with explicit command-line arguments `args` instead of
/// `@env.args()`, enabling deterministic tests of CLI dispatch (e.g.
/// `["prog", "--size", "200x120", "--screenshot", "out/shot.png"]`).
///
/// Flag lookup uses `@ui.arg_from(args, flag)` (via private `find_arg`), which
/// scans `args[0]` through `args[length - 2]` for an exact match and returns
/// the element immediately after it — pass `args` in standard program-argv
/// layout with executable name at index `0` (a valueless trailing flag such as
/// `["prog", "--frames"]` yields `None`, so it falls through to the next mode).
/// Semantics of modes and precedence are identical to `run_app`:
///
/// - Size resolution: `base_w = width.unwrap_or(640)`, `base_h = height.unwrap_or(480)`,
///   then `parse_size` on the first `--size` value with fallback `(base_w, base_h)`.
/// - `--frames DIR` (highest precedence): calls `mkdir_all(DIR)` (ignoring its
///   `Bool` result) and calls `frames(DIR)` if given; if `frames` is `None`,
///   creates `DIR` and returns without doing anything else (never opens a window).
/// - `--storyboard DIR`: calls `mkdir_all(DIR)`, mounts headless session at
///   `(w, h)` with `theme` (`app.mount_headless`, which evaluates the first
///   frame and renders it into a `w` x `h` raster), wraps in
///   `Story::new(session, DIR, w, h)` and runs `story(s)` — or saves
///   `DIR/00-initial.png` when `story` is `None`. Afterwards frees `session`
///   (`session.free()`) and calls `@kit.text_sync()`. The `Story` and its
///   `session()` are invalid after this function returns (session already
///   freed) — do all captures inside `story`.
/// - `--screenshot FILE`: computes `FILE`'s parent directory (`parent_dir`
///   normalizes `\` to `/`; only creates it when non-empty and separator index
///   `> 0`, so `"out.png"` needs no directory creation while `"a/out.png"`
///   creates `"a"`), mounts a headless session, saves one PNG directly from
///   `session.pixels()` via `save_png` (ignoring `story` even if supplied),
///   then frees `session` and calls `@kit.text_sync()`.
/// - Otherwise: `app.run(title?=title, width=w, height=h, theme?=theme)`
///   (opens a native window and blocks until closed; `title` defaults to
///   `App::run`'s default window title when omitted, `theme` to dark).
///
/// Failure reporting: returns `Unit` and ignores `mkdir_all`, `save_png` and
/// `shot` failure booleans in the headless paths — check `file_exists` in tests
/// when asserting that expected screenshots were actually written. Note
/// `--screenshot` does not advance `story` or call `Story::shot` (so `play`
/// sequences belong in `--storyboard`).
pub fn run_app_with_args(
  app : @ui.App,
  args : Array[String],
  title? : String,
  width? : Int,
  height? : Int,
  theme? : @style.Theme,
  story? : (Story) -> Unit,
  frames? : (String) -> Unit
) -> Unit {
  ignore(@font_inter.install())
  ignore(@icons_blender.install())
  let base_w = width.unwrap_or(640)
  let base_h = height.unwrap_or(480)
  let (w, h) = match find_arg(args, "--size") {
    Some(s) => parse_size(s, (base_w, base_h))
    None => (base_w, base_h)
  }
  match find_arg(args, "--frames") {
    Some(dir) => {
      let _ = mkdir_all(dir)
      match frames {
        Some(f) => f(dir)
        None => ()
      }
    }
    None =>
      match find_arg(args, "--storyboard") {
        Some(dir) => {
          let _ = mkdir_all(dir)
          let session = app.mount_headless(width=w, height=h, theme?=theme)
          let s = Story::new(session, dir, w, h)
          match story {
            Some(f) => f(s)
            None => {
              let _ = s.shot("00-initial")
            }
          }
          session.free()
          @kit.text_sync()
        }
        None =>
          match find_arg(args, "--screenshot") {
            Some(path) => {
              let parent = parent_dir(path)
              if parent.length() > 0 {
                let _ = mkdir_all(parent)
              }
              let session = app.mount_headless(width=w, height=h, theme?=theme)
              let px = session.pixels().unwrap_or(b"")
              let _ = save_png(path, w, h, px)
              session.free()
              @kit.text_sync()
            }
            None => {
              app.run(title?=title, width=w, height=h, theme?=theme)
            }
          }
      }
  }
}

// ---- themes & Fx -----------------------------------------------------------

///|
/// The shared dark demo theme (`@style.Theme::dark()`).
///
/// Pass as `theme=dark()` to `run_app` or `app.mount_headless` (also
/// `mount_headless`'s default when `theme` is omitted). Customize tokens with
/// record update syntax (for example `{ ..dark(), bg: @style.Color::rgb(...) }`)
/// or `Theme` copy fields rather than string styles.
pub fn dark() -> @style.Theme {
  @style.Theme::dark()
}

///|
/// The shared light demo theme (`@style.Theme::light()`).
///
/// Pass as `theme=light()` to `run_app` or `app.mount_headless` for demos that
/// should render against the light palette. Customize with record spread
/// (`{ ..light(), bg: ... }`) as with `dark()`.
pub fn light() -> @style.Theme {
  @style.Theme::light()
}

///|
/// A demo pixel shader (`vec4 effect(vec2 p)` in BUI's portable GLSL-like dialect)
/// paired with a flat `@style.Color` fallback for the software raster (where the
/// GPU shader cannot run).
///
/// Wraps an `@ext.ShaderEffect` (`@kit.Effect` underneath) and stores the
/// declared uniform float count, input texture count and flat fallback color.
/// Inside `glsl`, kit declares `U[0 .. floats-1]` (`float` array), `box_size`
/// (`vec2` box size in px) and texture helpers `input_color(i, texel)` /
/// `input_size(i)` / `input_raw` — do not redeclare them; your source defines
/// `vec4 effect(vec2 p)` (and any helper functions it calls). Dialect types are
/// `float`, `int`, `bool`, `vec2`..`vec4` (plus `float2`..`float4`) with no
/// matrices or arrays other than `U`. In `effect`, `p` is the pixel coordinate
/// inside the box with pixel centres at `.5` (in px, not normalized 0..1 UVs —
/// divide by `box_size` when UVs are wanted) and the return value is RGBA
/// (premultiplied per kit convention — straightforward when `alpha == 1.0`).
///
/// Execution and fallback model:
/// - GPU shaders are compiled lazily by the GPU renderer on the first frame that
///   draws them, not inside `Fx::new`/`Fx::sampling`. `Fx` creation only registers
///   the interface (validates `inputs` in `0..8`, `floats` in `0..256`, `glsl` of
///   1..65536 bytes, plus registry slot availability; aborts on rejection).
/// - On GPU renderers, the shader runs clipped and blended like other canvas
///   items. On a software `@kit.Raster` (the normal headless/CPU raster), the GPU
///   shader does not execute: `Fx::draw` returns `false` and draws nothing, while
///   `draw_fx_or_fallback` / `Fx::canvas` / `fx_stills` draw the flat
///   `fallback_rgb` colour instead (there is no CPU execution of the GLSL itself).
/// - Ownership: `Fx` holds an effect id (`priv fx` field) with **no automatic GC
///   finalizer** — forgetting `free()` leaks the registry slot until process exit.
///   Call `fx.free()` on the thread that draws after frame recording has finished.
///   `Fx` is a value struct: copying an `Fx` shares the same underlying effect id
///   (copies are not independent shader registrations, and freeing one frees all).
///
/// Example:
/// ```mbt nocheck
/// let fx = Fx::new(
///   "tint",
///   "vec4 effect(vec2 p) { return vec4(U[0], 0.3, 0.6, 1.0); }",
///   1,
///   (30, 80, 160),
/// )
/// let view = fx.canvas("tint-canvas", fn(b : RectF) -> Array[Double] { [b.w / 100.0] })
/// let fb = fx.fallback()
/// ignore((view, fb, fx.id()))
/// ```
pub struct Fx {
  priv fx : @ext.ShaderEffect
  priv fallback : @style.Color
  priv input_count : Int
  priv float_count : Int
}

///|
/// Registers a non-texture-sampling shader (`Fx::sampling` with `inputs = 0`)
/// reading `floats` uniform values `U[0]`..`U[floats - 1]` (kit declares `U` and
/// `box_size` for you); `fallback_rgb` `(r, g, b)` (`Int` channels `0..255`) is
/// converted to an opaque `@style.Color::rgb(r, g, b)` flat colour drawn where
/// the shader cannot run.
///
/// `floats` must be in `0..256` and `glsl` must be 1..65536 bytes; aborts
/// (`abort("Fx " + name + ": " + msg)`) when `@ext.ShaderEffect::new` rejects
/// registration (out-of-range counts, empty/over-64 KiB source, or registry slot
/// / memory exhaustion — the error text is an argument message, not a GLSL
/// compiler diagnostic). GPU compilation itself happens lazily on first GPU
/// draw — `fx.error()` afterwards reports its compile/link log. `name` is used
/// for logs/error messages. Call `fx.free()` when done. To sample input
/// textures, use `Fx::sampling` instead.
pub fn Fx::new(
  name : String,
  glsl : String,
  floats : Int,
  fallback_rgb : (Int, Int, Int)
) -> Fx {
  Fx::sampling(name, glsl, 0, floats, fallback_rgb)
}

///|
/// `Fx::new` for a shader that also samples `inputs` input textures.
///
/// Note `inputs : Int` here is the **count** of input texture slots (`0..8`)
/// declared in the shader interface (whereas `Painter::effect`'s `inputs` is an
/// `Array[Int]` of BUI texture/target ids bound at draw time). Inside `glsl` the
/// shader can call `input_color(i, texel)` (bilinear, edge-clamped, premultiplied),
/// `input_size(i)` (`vec2`) and `input_raw` for non-premultiplied data/render
/// targets. `floats : Int` is the `U` uniform count (`0..256`), `fallback_rgb` is
/// `(r, g, b)` `0..255` for the flat `@style.Color` fallback. Aborts when kit
/// rejects registration (`inputs` outside `0..8`, `floats` outside `0..256`,
/// `glsl` outside 1..65536 bytes, or effect registry slot/memory exhaustion).
///
/// Important: `Fx::canvas` and `Fx::draw` do not pass input textures (`inputs`
/// array is empty / omitted there). To actually bind textures for a shader with
/// `inputs > 0`, draw it via `kit_canvas` + `p.effect(b, fx.id(), tex_ids, floats,
/// fallback=...)` (or `p.effect_to`) passing the BUI texture/target ids yourself.
pub fn Fx::sampling(
  name : String,
  glsl : String,
  inputs : Int,
  floats : Int,
  fallback_rgb : (Int, Int, Int)
) -> Fx {
  let fx = match @ext.ShaderEffect::new(name, glsl, inputs=inputs, floats=floats) {
    Ok(e) => e
    Err(msg) => abort("Fx " + name + ": " + msg)
  }
  let (r, g, b) = fallback_rgb
  {
    fx,
    fallback: @style.Color::rgb(r, g, b),
    input_count: inputs,
    float_count: floats,
  }
}

///|
/// Returns the underlying `@ext.ShaderEffect` handle (same object as `self.fx`).
///
/// Borrowed access to the wrapped effect (for `@ext` APIs such as `draw` with
/// explicit `inputs` textures or `draw_to` render-target passes). Ownership of
/// the effect id stays with `Fx` (it still needs `fx.free()` eventually):
/// calling `.free()` on this handle also unregisters the shared effect id (it is
/// the same effect), and after either is freed both are dead.
pub fn Fx::effect(self : Fx) -> @ext.ShaderEffect {
  self.fx
}

///|
/// The numeric kit effect id (`Int`, `> 0` while live) used by `Painter::effect`
/// and `Painter::effect_to` (same as `fx.effect().id()`).
///
/// Useful when recording `Painter` items manually in a `kit_canvas` callback
/// (for example supplying texture ids to `p.effect` or rendering offscreen
/// passes with `p.effect_to`). After `fx.free()` `fx.id()` still returns the same
/// old integer, but that effect id is dead — do not use it in new items expecting
/// it to run.
pub fn Fx::id(self : Fx) -> Int {
  self.fx.id()
}

///|
/// Renders named shader stills (`--frames DIR` callback helper) to PNG files
/// `dir/<name>.png`, deterministically and without needing a GPU.
///
/// Steps:
/// 1. Calls `mkdir_all(dir)` (ignoring failure) and creates a CPU offscreen
///    `@kit.Raster::new(w, h)` of `w` x `h` pixels. If raster allocation fails
///    (for example `w <= 0` or `h <= 0`, which make `Raster::new` return `None`),
///    returns immediately after `mkdir_all` without writing files.
/// 2. For each `(name, floats)` in `stills` (in array order — sort `stills` first
///    if you build it from a `Map`/`Set` and need deterministic list order):
///    clears raster `r` (`r.clear(0, 0, w, h)`), calls `draw_fx_or_fallback(fx, r,
///    RectF::new(0.0, 0.0, w, h), floats)` over the full `w` x `h` rectangle, then
///    saves `r.pixels()` as an opaque RGB PNG `dir/<name>.png` (`save_png`,
///    compositing over `(29, 29, 29)`; individual save failures are ignored).
/// 3. Frees the temporary raster (`r.free()`). `fx` is borrowed and remains live
///    after `fx_stills` returns.
///
/// CPU raster note: `@kit.Raster::new` is a software raster, so `fx.draw` returns
/// `false` on it and `draw_fx_or_fallback` fills the whole `w` x `h` box with
/// `fx.fallback()`. Without a GPU path, every still is therefore the same flat
/// fallback-colour image (the `floats` values only change pixels when a GPU runs
/// the shader) — deterministic, but flat by design as a fallback.
pub fn fx_stills(
  dir : String,
  w : Int,
  h : Int,
  stills : Array[(String, Array[Double])],
  fx : Fx
) -> Unit {
  let _ = mkdir_all(dir)
  match @kit.Raster::new(w, h) {
    Some(r) => {
      for i = 0; i < stills.length(); i = i + 1 {
        let (name, floats) = stills[i]
        r.clear(0, 0, w, h)
        let b = RectF::new(0.0, 0.0, w.to_double(), h.to_double())
        draw_fx_or_fallback(fx, r, b, floats)
        match r.pixels() {
          Some(px) => {
            let _ = save_png(dir + "/" + name + ".png", w, h, px)
          }
          None => ()
        }
      }
      let _ = r.free()
    }
    None => ()
  }
}

///|
/// GPU compile/link log of the last compile attempt of this effect as a
/// `String` (`""` when empty).
///
/// Wraps `self.fx.error()` (`@ext.ShaderEffect::error -> String?`): returns `s`
/// for `Some(s)` and `""` for `None`. Because `ShaderEffect::error` returns
/// `None` for a dead/freed effect id and `Some("")` both when compilation went
/// fine and when no GPU renderer has tried compiling yet, and `Fx::error` maps
/// `None` to `""` too, `fx.error() == ""` does not by itself prove the shader
/// compiled: GPU compilation is lazy on first GPU draw, so check `error()` only
/// after a GPU draw attempt (and when running on software raster only the
/// fallback colour is drawn anyway).
pub fn Fx::error(self : Fx) -> String {
  match self.fx.error() {
    Some(s) => s
    None => ""
  }
}

///|
/// The flat fallback colour used where the GPU shader cannot run on the
/// software raster, as `@style.Color` (`@style.Color::rgb` from `fallback_rgb`).
///
/// Channels `r`, `g`, `b` are `Int` values in `0..255` and `a` is `Double` `1.0`
/// (opaque). Used by `draw_fx_or_fallback` (converted to `@kit.Rgba` via
/// `raster.fill_rect`) and by `Fx::canvas` (expanded to a 16x16 RGBA bitmap
/// passed as `Painter::effect`'s `fallback`). Returns the stored colour value.
pub fn Fx::fallback(self : Fx) -> @style.Color {
  self.fallback
}

///|
/// Returns the number of `U[...]` float uniforms declared for this shader
/// (`floats` argument given to `Fx::new`/`Fx::sampling`, in `0..256`). The shader
/// indexes them as `U[0]` through `U[floats - 1]`. This is the declared count,
/// independent of the length of `floats` array passed to a particular draw call.
pub fn Fx::floats(self : Fx) -> Int {
  self.float_count
}

///|
/// Returns the number of input texture slots declared for this shader
/// (`inputs` count given to `Fx::sampling`, `0..8`; `0` for shaders built with
/// `Fx::new`). This is the declared count only — binding texture ids at draw
/// time happens through `Painter::effect`/`effect_to`'s `inputs` array.
pub fn Fx::inputs(self : Fx) -> Int {
  self.input_count
}

///|
/// Draws the shader directly onto `raster` over `(x, y, w, h)` (in raster pixel
/// coordinates, `Double`) with `floats` bound to `U[...]` uniforms
/// (`@ext.ShaderEffect::draw` -> `raster.effect`).
///
/// Returns `true` only when a GPU raster executed the shader; returns `false`
/// and draws nothing when `raster` is a software raster (or GPU cannot run the
/// shader — no shader compiler, compile error). No input textures are bound by
/// this method (`inputs` parameter of `ShaderEffect::draw` is omitted), and
/// `floats` should match the declared `fx.floats()` layout (`U[0]`..`U[n-1]`,
/// missing values default to `0` in kit). When `false` is returned, draw your
/// fallback yourself — or call `draw_fx_or_fallback(fx, raster, b, floats)`
/// which handles both the shader attempt and fallback fill automatically.
/// Does not free or mutate `fx` ownership.
pub fn Fx::draw(
  self : Fx,
  raster : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  floats : Array[Double]
) -> Bool {
  self.fx.draw(raster, x, y, w, h, floats=floats)
}

///|
/// Unregisters and frees the underlying registered shader effect
/// (`self.fx.free()` -> kit `BUI_effect_free`).
///
/// Releases the registry slot, stored source/log and marks compiled GPU programs
/// for cleanup on their next sweep; does not free any `Texture`/`Target` inputs.
/// Safe to call more than once: freeing an already-freed effect id is a no-op
/// (kit uses a serial number so a newer effect reusing the slot is not freed).
/// `self` and every `Fx` copy sharing its id become dead immediately
/// (`fx.draw` returns `false` so `draw_fx_or_fallback` uses the fallback, and
/// `fx.error()` returns `""` after free), while `fx.id()` still returns the old
/// integer. `Fx` has no
/// GC finalizer, so call `free()` (on the thread that draws, after frame
/// recording finished) to avoid leaking the slot until process exit.
pub fn Fx::free(self : Fx) -> Unit {
  self.fx.free()
}

///|
/// Converts a point `(x, y)` (in pixels) relative to rectangle `bounds =
/// (bx, by, bw, bh)` (`(x_origin, y_origin, width, height)` in pixels) into
/// normalized shader-style UV `(u, v)` with `y` pointing up (`v` flipped):
///
/// `u = (x - bx) / dw` and `v = 1.0 - (y - by) / dh`, where `dw = bw` when
/// `bw > 1.0` (else `1.0`) and `dh = bh` when `bh > 1.0` (else `1.0`). The `1.0`
/// floor on divisors avoids division by zero / huge numbers for degenerate or
/// sub-pixel widths/heights `<= 1.0` (at the cost of not normalizing by actual
/// tiny `bw`/`bh`).
///
/// When `bw > 1.0` and `bh > 1.0`, the box's top-left corner `(bx, by)` maps to
/// `(0.0, 1.0)` and bottom-right `(bx + bw, by + bh)` maps to `(1.0, 0.0)`. Values
/// are **not clamped** to `0.0..1.0` — points outside `bounds` produce `u < 0`/
/// `u > 1` or `v` outside `[0, 1]` (useful with edge-clamping samplers or for
/// detecting relative offsets). Useful in CPU callbacks (such as computing a
/// pointer UV to pass into an `Fx` shader's `U` uniforms) where input coordinates
/// are top-down window/raster pixels.
///
/// Example:
/// ```mbt nocheck
/// let tl = uv_in((10.0, 20.0, 100.0, 40.0), 10.0, 20.0)
/// let br = uv_in((10.0, 20.0, 100.0, 40.0), 110.0, 60.0)
/// ignore((tl, br))
/// ```
pub fn uv_in(
  bounds : (Double, Double, Double, Double),
  x : Double,
  y : Double
) -> (Double, Double) {
  let (bx, by, bw, bh) = bounds
  let dw = if bw > 1.0 {
    bw
  } else {
    1.0
  }
  let dh = if bh > 1.0 {
    bh
  } else {
    1.0
  }
  ((x - bx) / dw, 1.0 - (y - by) / dh)
}
