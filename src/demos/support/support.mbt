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
/// Writes `data` to `path`; `true` on success.
pub fn write_file(path : String, data : Bytes) -> Bool {
  write_file_ffi(path, data, data.length()) == 0
}

///|
extern "c" fn wall_ms_ffi() -> Int = "mb_sup_wall_ms"

///|
/// Real wall-clock milliseconds (monotonic; for benchmark timing, not animations).
pub fn wall_ms() -> Int {
  wall_ms_ffi()
}

///|
/// Creates `path` and any missing parent directories. Returns `true` when the
/// directory exists afterwards.
pub fn mkdir_all(path : String) -> Bool {
  mkdirs_ffi(path) == 0
}

///|
/// Whether `path` exists as a readable file.
pub fn file_exists(path : String) -> Bool {
  exists_ffi(path) != 0
}

// ---- command line ----------------------------------------------------------

///|
fn find_arg(args : Array[String], flag : String) -> String? {
  for i = 0; i < args.length() - 1; i = i + 1 {
    if args[i] == flag {
      return Some(args[i + 1])
    }
  }
  None
}

///|
fn has_arg(args : Array[String], flag : String) -> Bool {
  for i = 0; i < args.length(); i = i + 1 {
    if args[i] == flag {
      return true
    }
  }
  false
}

///|
/// The value after `flag` on the command line (e.g. `--screenshot out.png`).
pub fn arg(flag : String) -> String? {
  find_arg(@env.args(), flag)
}

///|
/// Whether `flag` appears anywhere on the command line.
pub fn has_flag(flag : String) -> Bool {
  has_arg(@env.args(), flag)
}

///|
fn parse_uint(s : String) -> Int {
  if s.is_empty() {
    return -1
  }
  let mut n = 0L
  for c in s {
    let d = c.to_int() - 48
    if d < 0 || d > 9 {
      return -1
    }
    n = n * 10L + d.to_int64()
    if n > 2147483647L {
      return -1
    }
  }
  n.to_int()
}

///|
/// Parses `"WxH"` (positive integers separated by `x` or `X`, e.g. `"800x600"`);
/// returns `default` when malformed or either dimension is not positive.
pub fn parse_size(text : String, default : (Int, Int)) -> (Int, Int) {
  let left = StringBuilder()
  let right = StringBuilder()
  let mut seen_sep = false
  for c in text {
    if c == 'x' || c == 'X' {
      if seen_sep {
        return default
      }
      seen_sep = true
    } else if seen_sep {
      right.write_char(c)
    } else {
      left.write_char(c)
    }
  }
  let a = parse_uint(left.to_string())
  let b = parse_uint(right.to_string())
  if a > 0 && b > 0 {
    (a, b)
  } else {
    default
  }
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
/// The window size from `--size WxH`, else `(default_width, default_height)`.
pub fn size_arg(default_width : Int, default_height : Int) -> (Int, Int) {
  match arg("--size") {
    Some(s) => parse_size(s, (default_width, default_height))
    None => (default_width, default_height)
  }
}

// ---- virtual clock ---------------------------------------------------------

///|
/// Seconds on the runtime's virtual clock (the same clock that drives
/// `Transition` / `Keyframes`, `Cmd::delay` and `every`).
pub fn now() -> Double {
  @ui.now_ms().to_double() / 1000.0
}

///|
/// Advances the virtual clock by `ms` milliseconds and repaints `session`.
pub fn advance(session : @ui.Session, ms : Int) -> Unit {
  session.tick(ms)
}

// ---- PNG -------------------------------------------------------------------

///|
/// Encodes premultiplied `0xAARRGGBB` pixels (bytes B, G, R, A) as an opaque
/// RGB PNG, compositing any alpha over the dark demo background (29,29,29).
pub fn encode_png_rgb(pixels : Bytes, w : Int, h : Int) -> Bytes {
  let bg = 29
  // mizchi/image always reads RGBA input; alpha 255 is dropped by Rgb mode.
  let rgba = Bytes::makei(w * h * 4, fn(i) {
    let base = i / 4 * 4
    let ch = i % 4
    if ch == 3 {
      b'\xff'
    } else if base + 3 >= pixels.length() {
      b'\x00'
    } else {
      let bl = pixels[base].to_int()
      let g = pixels[base + 1].to_int()
      let r = pixels[base + 2].to_int()
      let a = pixels[base + 3].to_int()
      let inv = 255 - a
      let v = if ch == 0 {
        r
      } else if ch == 1 {
        g
      } else {
        bl
      }
      (v + bg * inv / 255).clamp(min=0, max=255).to_byte()
    }
  })
  let img : @image.ImageData = { width: w, height: h, data: rgba }
  @image.encode_png(
    img,
    color=@image.PngColorMode::Rgb,
    compression=@image.PngCompression::Fast,
  ) catch {
    _ => b""
  }
}

///|
/// Writes premultiplied `0xAARRGGBB` pixels as an RGB PNG to `path`.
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
/// A storyboard driver: a headless session plus an output directory. Events
/// go through the same `Session` input path as real window input; frames are
/// saved as `dir/<name>.png`.
///
/// ```mbt nocheck
/// fn story(s : Story) -> Unit {
///   let _ = s.shot("00-initial")
///   let _ = s.click("play")
///   s.play("01-playing", [0, 250, 1000])
/// }
/// ```
pub struct Story {
  priv session : @ui.Session
  priv dir : String
  priv width : Int
  priv height : Int
  priv mut shots : Int
}

///|
/// Wraps a mounted headless session for storyboard capture.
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
pub fn Story::session(self : Story) -> @ui.Session {
  self.session
}

///|
/// Returns the output directory used by `shot` and `play`.
pub fn Story::dir(self : Story) -> String {
  self.dir
}

///|
/// Returns the capture width in pixels.
pub fn Story::width(self : Story) -> Int {
  self.width
}

///|
/// Returns the capture height in pixels.
pub fn Story::height(self : Story) -> Int {
  self.height
}

///|
/// Number of frames saved by `shot` / `play` so far.
pub fn Story::shots(self : Story) -> Int {
  self.shots
}

///|
/// Saves the current frame as `dir/<name>.png`.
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
/// Advances the virtual clock by `ms` and repaints (does not save a frame).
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
/// Saves `name-XXXXms` at each of `steps` (milliseconds from now, ascending),
/// the virtual clock running between frames.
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
/// The absolute rectangle `(x, y, w, h)` of `#id`; panics when nothing has
/// that id.
pub fn Story::bounds(self : Story, id : String) -> (Double, Double, Double, Double) {
  match self.session.bounds(id) {
    Some(b) => b
    None => abort("story: no #" + id)
  }
}

///|
/// The centre of `#id`.
pub fn Story::centre(self : Story, id : String) -> (Double, Double) {
  let (x, y, w, h) = self.bounds(id)
  (x + w / 2.0, y + h / 2.0)
}

///|
/// The bounds of the element whose own text is `label`; panics when absent.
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
/// The centre of the element whose own text is `label`.
pub fn Story::centre_by_text(self : Story, label : String) -> (Double, Double) {
  let (x, y, w, h) = self.bounds_by_text(label)
  (x + w / 2.0, y + h / 2.0)
}

///|
/// Clicks the centre of `#id`.
pub fn Story::click(self : Story, id : String) -> Bool {
  let (x, y) = self.centre(id)
  self.session.click(x, y)
}

///|
/// Clicks at `(x, y)` in window coordinates.
pub fn Story::click_at(self : Story, x : Double, y : Double) -> Bool {
  self.session.click(x, y)
}

///|
/// Clicks the centre of the element whose text is `label`.
pub fn Story::click_by_text(self : Story, label : String) -> Bool {
  let (x, y) = self.centre_by_text(label)
  self.session.click(x, y)
}

///|
/// Moves the pointer to the centre of `#id` (hover).
pub fn Story::hover(self : Story, id : String) -> Bool {
  let (x, y) = self.centre(id)
  self.session.mouse_move(x, y)
}

///|
/// Moves the pointer to `(x, y)`.
pub fn Story::hover_at(self : Story, x : Double, y : Double) -> Bool {
  self.session.mouse_move(x, y)
}

///|
/// Presses the primary button at `(x, y)`.
pub fn Story::press(self : Story, x : Double, y : Double) -> Bool {
  self.session.press(x, y)
}

///|
/// Releases the primary button at `(x, y)`.
pub fn Story::release(self : Story, x : Double, y : Double) -> Bool {
  self.session.release(x, y)
}

///|
/// Presses at `(x1, y1)`, moves to `(x2, y2)` in `steps` pointer moves and
/// releases there.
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
/// Drags from the centre of `#id` by `(dx, dy)` pixels.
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
/// Presses a named key (`"Return"`, `"Down"`, `"Escape"`, ...).
pub fn Story::key(self : Story, name : String) -> Bool {
  self.session.key("", name, 0)
}

///|
/// Presses Ctrl (and optionally Shift) with the named key.
pub fn Story::ctrl(self : Story, name : String, shift : Bool) -> Bool {
  let mods = if shift {
    3
  } else {
    2
  }
  self.session.key("", name, mods)
}

///|
/// Types `text` one character at a time (spaces use the `space` keysym).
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
/// Clicks `#id`, then types `text` into the focused element.
pub fn Story::type_into(self : Story, id : String, text : String) -> Unit {
  let _ = self.click(id)
  self.type_text(text)
}

///|
/// Scrolls the wheel at `(x, y)` by `(dx, dy)`.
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
/// Scrolls `#id` to `(sx, sy)`.
pub fn Story::scroll_to(self : Story, id : String, sx : Double, sy : Double) -> Bool {
  self.session.scroll_to(id, sx, sy)
}

///|
/// Text strings of the last rendered frame, in document order.
pub fn Story::texts(self : Story) -> Array[String] {
  self.session.texts()
}

///|
/// Whether the last rendered frame contains `needle` in any text node.
pub fn Story::has_text(self : Story, needle : String) -> Bool {
  self.session.has_text(needle)
}

///|
/// HTML markup of the last rendered frame.
pub fn Story::markup(self : Story) -> String {
  self.session.markup()
}

///|
/// Returns the id of the currently hovered element, or `None` if none is hovered.
pub fn Story::hovered(self : Story) -> String? {
  self.session.hovered()
}

///|
/// Returns the id of the currently focused element, or `None` if none is focused.
pub fn Story::focused(self : Story) -> String? {
  self.session.focused()
}

///|
/// Focuses the element with HTML `id` (fires `focus`/`blur` boundary events).
pub fn Story::focus(self : Story, id : String) -> Bool {
  self.session.focus_id(id)
}

///|
/// Double-clicks the centre of `#id` (fires two `click`s and a `dblclick`).
pub fn Story::dblclick(self : Story, id : String) -> Bool {
  let (x, y) = self.centre(id)
  let a = self.session.click(x, y)
  let b = self.session.click(x, y)
  a || b
}

///|
/// Opens a context menu (`contextmenu`) at the centre of `#id`.
pub fn Story::context_click(self : Story, id : String) -> Bool {
  let (x, y) = self.centre(id)
  self.session.context_menu(x, y)
}

///|
/// Opens a context menu at `(x, y)`.
pub fn Story::context_click_at(self : Story, x : Double, y : Double) -> Bool {
  self.session.context_menu(x, y)
}

///|
/// Dispatches a pinch/magnify gesture of `amount` at `(x, y)`.
pub fn Story::magnify(
  self : Story,
  x : Double,
  y : Double,
  amount : Double
) -> Bool {
  self.session.magnify(x, y, amount)
}

///|
/// Dispatches a pinch/magnify gesture at the centre of `#id`.
pub fn Story::magnify_on(self : Story, id : String, amount : Double) -> Bool {
  let (x, y) = self.centre(id)
  self.session.magnify(x, y, amount)
}

// ---- run_app ---------------------------------------------------------------

///|
/// Resolves the CLI and runs `app`:
/// - `--screenshot FILE`: renders one headless frame and saves it as PNG;
/// - `--storyboard DIR`: runs `story` (default: one `00-initial.png` frame)
///   against a headless session on the virtual clock;
/// - `--frames DIR`: runs `frames` (GPU stills; a no-op without a callback);
/// - `--size WxH`: overrides the window/offscreen size;
/// - otherwise opens the native window.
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
/// [`run_app`] with explicit command-line arguments (testable CLI path).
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
/// The shared dark demo theme.
pub fn dark() -> @style.Theme {
  @style.Theme::dark()
}

///|
/// The shared light demo theme.
pub fn light() -> @style.Theme {
  @style.Theme::light()
}

///|
/// A demo pixel shader (`vec4 effect(vec2 p)`) with a flat fallback colour
/// for the software raster (where the GPU shader cannot run).
///
/// ```mbt nocheck
/// let fx = Fx::new("tint", "vec4 effect(vec2 p) { return vec4(U[0], 0.3, 0.6, 1.0); }", 1, (30, 80, 160))
/// let view = fx.canvas("tint-canvas", fn(_box) { [0.8] })
/// let fallback_color = fx.fallback()
/// ```
pub struct Fx {
  priv fx : @ext.ShaderEffect
  priv fallback : @style.Color
  priv input_count : Int
  priv float_count : Int
}

///|
/// Registers a `vec4 effect(vec2 p)` shader reading `floats` uniform values (`U[0]`..`U[floats-1]`;
/// `U` and `box_size` are declared by the kit); `fallback_rgb` is the flat RGB colour drawn where
/// the shader cannot run. Aborts when the kit rejects the declaration.
pub fn Fx::new(
  name : String,
  glsl : String,
  floats : Int,
  fallback_rgb : (Int, Int, Int)
) -> Fx {
  Fx::sampling(name, glsl, 0, floats, fallback_rgb)
}

///|
/// [`Fx::new`] for a shader that also samples `inputs` textures.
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
/// The underlying `ShaderEffect`.
pub fn Fx::effect(self : Fx) -> @ext.ShaderEffect {
  self.fx
}

///|
/// The numeric effect id used by `Painter::effect` / `Painter::effect_to`.
pub fn Fx::id(self : Fx) -> Int {
  self.fx.id()
}

///|
/// Renders named shader stills (`--frames DIR`) to PNG on CPU or GPU raster:
/// uses the shader where the raster can run it, else `fallback` — deterministic
/// and available without a GPU. Writes `dir/<name>.png` for each entry.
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
/// The GPU compile log of the last attempt (`""` when fine).
pub fn Fx::error(self : Fx) -> String {
  match self.fx.error() {
    Some(s) => s
    None => ""
  }
}

///|
/// The flat fallback colour used on the software raster.
pub fn Fx::fallback(self : Fx) -> @style.Color {
  self.fallback
}

///|
/// Returns the number of `U[...]` float uniforms declared for this shader.
pub fn Fx::floats(self : Fx) -> Int {
  self.float_count
}

///|
/// Returns the number of input textures declared for this shader.
pub fn Fx::inputs(self : Fx) -> Int {
  self.input_count
}

///|
/// Draws the shader over `(x, y, w, h)` with `floats`; `false` when the
/// software raster cannot run it (draw the fallback instead).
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
/// Frees the registered effect.
pub fn Fx::free(self : Fx) -> Unit {
  self.fx.free()
}

///|
/// A point `(x, y)` in `bounds` `(bx, by, bw, bh)` as 0..1 UV with y up
/// (GLSL convention).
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
