// Dreamlog: port of upstream `demos/src/bin/dream.rs` to MoonBit TEA (`@ui`).
// World: one 11-float GPU shader (`WORLD`) with `#ffd6ec` software fallback.
// Pastel floating windows (journal + sleep companion), hinged door with bloom
// crossing between three places, pointer-following/blinking eyes, wake "nope".

const CROSS_DELAY : Double = 0.45
const CROSS_DUR : Double = 1.4

fn place_name(i : Int) -> String {
  match i {
    0 => "the field"
    1 => "the pool rooms"
    _ => "the night field"
  }
}

fn sign_text(opens : Int) -> String {
  let i = if opens < 0 { 0 } else if opens > 3 { 3 } else { opens }
  match i {
    0 => "do not open"
    1 => "again?"
    2 => "it's warmer in there"
    _ => "you've been here before"
  }
}

fn nope_text(wakes : Int) -> String {
  let n = if wakes <= 1 { 0 } else { (wakes - 1) % 5 }
  match n {
    0 => "you can't wake up yet"
    1 => "not yet."
    2 => "the hallway is longer now"
    3 => "who are you talking to?"
    _ => "stay a little longer"
  }
}

fn utf8_byte_len(s : String) -> Int {
  let mut n = 0
  for c in s {
    let cp = c.to_int()
    if cp < 128 {
      n = n + 1
    } else if cp < 2048 {
      n = n + 2
    } else if cp < 65536 {
      n = n + 3
    } else {
      n = n + 4
    }
  }
  n
}

#derive(Eq)
priv struct Entry {
  text : String
  mood : Int
  when_text : String
  is_new : Bool
}

#derive(Eq)
priv struct Model {
  pointer_x : Double
  pointer_y : Double
  look_x : Double
  look_y : Double
  last_s : Double
  now_s : Double
  place : Int
  next : Int
  crossing_val : Double
  crossing_anim : Bool
  crossing_t0 : Double
  opens : Int
  door_at : Double?
  depth : @demos.Dial
  lullaby : Bool
  wakes : Int
  woke_at : Double?
  touch : (Double, Double, Double)?
  entries : Array[Entry]
  draft : String
  typing : Bool
  mood : Int
  nudges : Int
  folded : Array[Bool]
  door_hover : Bool
  win_w : Double
  win_h : Double
}

priv enum Msg {
  Frame
  Key(@common.Keyboard)
  PointerMove(Double, Double)
  Resize(Double, Double)
  SkyClick(Double, Double)
  OpenDoor
  Wake
  ToggleLullaby
  SetMood(Int)
  KeepDream
  FocusField
  ToggleFold(Int)
  DoorHover(Bool)
  DialChange(@demos.Dial)
}

// ---- pure state & motion helpers ----------------------------------------------

fn sine_in_out(t : Double) -> Double {
  (1.0 - @math.cos(t * @math.PI)) * 0.5
}

/// GSAP tween `from 0 to 1` with `delay: 0.45, duration: 1.4, ease: "sine.inOut"`
/// (`vars!` in `open_door`). Returns `(value, is_animating)`; value holds 1.0 at end.
fn crossing_tween(elapsed : Double) -> (Double, Bool) {
  if elapsed < CROSS_DELAY {
    (0.0, true)
  } else if elapsed < CROSS_DELAY + CROSS_DUR {
    (sine_in_out((elapsed - CROSS_DELAY) / CROSS_DUR), true)
  } else {
    (1.0, false)
  }
}

/// Upstream `render` per-frame state advance: eased `look`, crossing value, and
/// committing `next` into `place` once the crossing tween has finished.
fn step_time(m : Model, t : Double) -> Model {
  let dt = (t - m.last_s).clamp(min=0.0, max=0.1)
  let lx = @demos.approach(m.look_x, m.pointer_x, 3.5, dt)
  let ly = @demos.approach(m.look_y, m.pointer_y, 3.5, dt)
  let mut place = m.place
  let mut cval = m.crossing_val
  let mut canim = m.crossing_anim
  if canim {
    let (v, active) = crossing_tween(t - m.crossing_t0)
    if v >= 1.0 && !active {
      place = m.next
      cval = 0.0
      canim = false
    } else {
      cval = v
      canim = active
    }
  }
  { ..m, look_x: lx, look_y: ly, last_s: t, now_s: t, place, crossing_val: cval, crossing_anim: canim }
}

fn open_door(m : Model, t : Double) -> Model {
  let m1 = step_time(m, t)
  if m1.crossing_anim {
    return m1
  }
  {
    ..m1,
    next: (m1.place + 1) % 3,
    opens: m1.opens + 1,
    door_at: Some(t),
    crossing_val: 0.0,
    crossing_anim: true,
    crossing_t0: t,
  }
}

fn wake_model(m : Model, t : Double) -> Model {
  { ..m, wakes: m.wakes + 1, woke_at: Some(t), now_s: t }
}

fn keep_dream(m : Model) -> Model {
  let text = m.draft.trim().to_owned()
  if text.length() == 0 {
    return { ..m, nudges: m.nudges + 1 }
  }
  let all : Array[Entry] = [{ text, mood: m.mood, when_text: "just now", is_new: true }]
  for e in m.entries {
    all.push({ ..e, is_new: false })
  }
  let out : Array[Entry] = []
  for i = 0; i < all.length() && i < 5; i = i + 1 {
    out.push(all[i])
  }
  { ..m, entries: out, draft: "", typing: false }
}

/// Upstream `Dream::key`: `edit(draft, k, 90)` while `typing`, else global keys.
fn handle_key(m : Model, k : @common.Keyboard) -> Model {
  let t = @demos.now()
  if m.typing {
    let (nd, ed) = @demos.edit_text(m.draft, k, 90)
    match ed {
      @demos.Edit::Leave => { ..m, draft: nd, typing: false, now_s: t }
      @demos.Edit::Submit => keep_dream({ ..m, draft: nd, now_s: t })
      @demos.Edit::Typed => { ..m, draft: nd, now_s: t }
      @demos.Edit::Ignored => m
    }
  } else {
    match k.key() {
      "Up" => { ..m, depth: m.depth.with_value(m.depth.value + 0.1), now_s: t }
      "Down" => { ..m, depth: m.depth.with_value(m.depth.value - 0.1), now_s: t }
      "d" | "D" => open_door(m, t)
      "w" | "W" => wake_model(m, t)
      "space" | " " => { ..m, touch: Some((t, m.pointer_x, m.pointer_y)), now_s: t }
      _ => m
    }
  }
}

fn initial_model() -> Model {
  let (w, h) = @demos.size_arg(1280, 720)
  let t = @demos.now()
  {
    pointer_x: 640.0,
    pointer_y: 300.0,
    look_x: 640.0,
    look_y: 300.0,
    last_s: t,
    now_s: t,
    place: 0,
    next: 0,
    crossing_val: 0.0,
    crossing_anim: false,
    crossing_t0: 0.0,
    opens: 0,
    door_at: None,
    depth: @demos.Dial::new(0.42),
    lullaby: true,
    wakes: 0,
    woke_at: None,
    touch: None,
    entries: [
      {
        text: "the school hallway went on forever and the lockers were humming",
        mood: 2,
        when_text: "3 nights ago",
        is_new: false,
      },
      {
        text: "grandma's kitchen, but underwater, and nobody minded",
        mood: 0,
        when_text: "last week",
        is_new: false,
      },
      { text: "i could fly, but only very slowly", mood: 3, when_text: "a while ago", is_new: false },
    ],
    draft: "",
    typing: false,
    mood: 1,
    nudges: 0,
    folded: [false, false],
    door_hover: false,
    win_w: w.to_double(),
    win_h: h.to_double(),
  }
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let t = @demos.now()
  match msg {
    Frame => (step_time(m, t), @cmd.none)
    Key(k) => (handle_key(m, k), @cmd.none)
    PointerMove(x, y) => ({ ..m, pointer_x: x, pointer_y: y }, @cmd.none)
    Resize(w, h) => ({ ..m, win_w: w, win_h: h }, @cmd.none)
    SkyClick(x, y) => ({ ..m, touch: Some((t, x, y)), typing: false, now_s: t }, @cmd.none)
    OpenDoor => (open_door(m, t), @cmd.none)
    Wake => (wake_model(m, t), @cmd.none)
    ToggleLullaby => ({ ..m, lullaby: !m.lullaby, now_s: t }, @cmd.none)
    SetMood(k) => ({ ..m, mood: k.clamp(min=0, max=4), now_s: t }, @cmd.none)
    KeepDream => (keep_dream(m), @cmd.none)
    FocusField => ({ ..m, typing: true, now_s: t }, @cmd.none)
    ToggleFold(n) => {
      let f = m.folded.copy()
      if n >= 0 && n < f.length() {
        f[n] = !f[n]
      }
      ({ ..m, folded: f }, @cmd.none)
    }
    DoorHover(on) => ({ ..m, door_hover: on }, @cmd.none)
    DialChange(nd) => ({ ..m, depth: nd, now_s: t }, @cmd.none)
  }
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k)) })),
    @sub.on_mouse_move(@cmd.Emit(fn(m : @common.Mouse) {
      let p = m.client_pos()
      emit(PointerMove(p.x, p.y))
    })),
    @sub.on_resize(@cmd.Emit(fn(vp : @common.Viewport) { emit(Resize(vp.width, vp.height)) })),
  ])
}

// ---- shader uniforms & dial ring canvas ----------------------------------------

/// Upstream `world.canvas` uniform array:
/// `U[0] t, U[1..2] look uv, U[3] place, U[4] next, U[5] crossing, U[6] depth,
///  U[7] since wake (<0 none), U[8] since sky touch (<0 none), U[9..10] touch uv`.
fn world_floats(
  t : Double,
  look : (Double, Double),
  place : Int,
  next : Int,
  crossing : Double,
  depth : Double,
  woke : Double?,
  touch : (Double, Double, Double)?,
  b : (Double, Double, Double, Double)
) -> Array[Double] {
  let (mx, my) = @demos.uv_in(b, look.0, look.1)
  let (ta, ux, uy) = match touch {
    Some((at, x, y)) => {
      let (u0, u1) = @demos.uv_in(b, x, y)
      (t - at, u0, u1)
    }
    None => (-1.0, 0.0, 0.0)
  }
  let we = match woke {
    Some(w) => t - w
    None => -1.0
  }
  [t, mx, my, place.to_double(), next.to_double(), crossing, depth, we, ta, ux, uy]
}

fn paint_depth_ring(b : @demos.RectF, p : @demos.Painter, v : Double) -> Unit {
  let s = b.w / 176.0
  let cx = b.x + b.w / 2.0
  let cy = b.y + b.h / 2.0
  let r = 80.0 * s
  p.line(@demos.arc_points(cx, cy, r, -135.0, 135.0), @demos.rgba(0xffffffccU), 7.0 * s)
  let end = -135.0 + 270.0 * v
  @demos.glow_arc(p, cx, cy, r, -135.0, end, @demos.rgb(0xff8fcf), 7.0 * s, 3)
  for k = 0; k <= 10; k = k + 1 {
    let a = (-135.0 + 27.0 * k.to_double()) * @math.PI / 180.0
    let x = cx + 64.0 * s * @math.sin(a)
    let y = cy - 64.0 * s * @math.cos(a)
    let on = k.to_double() / 10.0 <= v + 0.001
    let col = if on { @demos.rgb(0xc59cf2) } else { @demos.rgba(0xc59cf255U) }
    p.oval(@demos.RectF::new(x - 2.0 * s, y - 2.0 * s, 4.0 * s, 4.0 * s), col, @demos.transparent(), 0.0)
  }
}

// ---- view ----------------------------------------------------------------------

fn window_view(
  n : Int,
  title : String,
  pos : (Double, Double, Double),
  body : @html.Html,
  m : Model,
  emit : @cmd.Emit[Msg],
  s : Double
) -> @html.Html {
  let (x, y, width) = pos
  let xlabel = if m.folded[n] { "+" } else { "–" }
  let bar = @html.div(style=bar_style(s), [
    @html.div(style=lamp_style(s), @html.nothing),
    @html.span(style=Style::new().pointer_events(false), title),
    @html.div(
      id="x" + n.to_string(),
      style=x_style(s),
      on_click=emit(ToggleFold(n)),
      xlabel,
    ),
  ])
  let content = @html.div(style=content_style(m.folded[n], s), body)
  let win = @html.div(style=win_style(n, width, s), [bar, content])
  @html.div(style=drift_style(n, x, y, s), win)
}

fn journal_view(m : Model, emit : @cmd.Emit[Msg], s : Double) -> @html.Html {
  let field_inner : @html.Html = if m.draft.is_empty() && !m.typing {
    @html.span(style=Style::new().pointer_events(false), "what did you dream about?")
  } else {
    let caret : @html.Html = if m.typing { @html.span(style=caret_style(s), @html.nothing) } else { @html.nothing }
    @html.div(
      style=Style::new().flex_row().width_dim(@style.Dim::pct(100.0)).align(@style.Align::Center).grow(1.0).shrink(1.0).basis(@style.Dim::px(0.0)).min_width(0.0).pointer_events(false),
      [
        @html.span(style=Style::new().pointer_events(false).min_width(0.0).shrink(1.0), m.draft),
        caret,
      ],
    )
  }
  let field = @html.div(
    id="field",
    style=field_style(m.typing, s),
    on_click=emit(FocusField),
    field_inner,
  )
  let mood_kids : Array[@html.Html] = []
  for k = 0; k < 5; k = k + 1 {
    let on = k == m.mood
    mood_kids.push(
      @html.div(
        id="mood" + k.to_string(),
        style=mood_btn_style(on, mood_color(k), s),
        on_click=emit(SetMood(k)),
        [
          @html.div(style=orb_style(mood_color(k), 18.0, 8.0, s, on), @html.nothing),
          @html.span(style=Style::new().pointer_events(false), mood_name(k)),
        ],
      ),
    )
  }
  let moods = @html.div(style=moods_style(s), mood_kids)
  let off = m.draft.trim().length() == 0
  let keep = @html.div(
    id="keep" + m.nudges.to_string(),
    style=keep_style(off, m.nudges, s),
    on_click=emit(KeepDream),
    "keep this dream",
  )
  let entry_kids : Array[@html.Html] = [@html.div(style=lbl_style(s), "YOUR DREAMS")]
  for e in m.entries {
    let kids = [
      @html.div(style=entry_orb_style(mood_color(e.mood), s), @html.nothing),
      @html.div(style=entry_t_style(s), e.text),
      @html.div(style=entry_when_style(s), e.when_text),
    ]
    let inner = @html.div(style=entry_in_style(e.is_new, e.text, s), kids)
    entry_kids.push(
      @html.div(
        id="e-" + (utf8_byte_len(e.text) * 31 + e.mood).to_string(),
        style=entry_style(e.is_new, e.text, s),
        inner,
      ),
    )
  }
  let entries = @html.div(style=entries_style(s), entry_kids)
  let body = @html.div(style=pad_style(s), [
    @html.div(style=lbl_style(s), "LAST NIGHT"),
    field,
    moods,
    keep,
    entries,
  ])
  window_view(0, "dreamlog.exe", (44.0, 40.0, 390.0), body, m, emit, s)
}

fn companion_view(m : Model, emit : @cmd.Emit[Msg], s : Double) -> @html.Html {
  let v = m.depth.value
  let ring = @demos.kit_canvas(
    "depth-ring",
    fn(b, p) { paint_depth_ring(b, p, v) },
    style=ring_canvas_style(s),
  )
  let knob = @html.div(style=knob_style(s), [
    @html.div(style=tick_style(-135.0 + 270.0 * v, s), @html.nothing),
  ])
  let dial = @html.div(
    id="depth",
    style=dial_style(s),
    attrs=@demos.dial_attrs(m.depth, @demos.DialAxis::Up, 220.0, fn(nd : @demos.Dial) { emit(DialChange(nd)) }),
    [ring, knob],
  )
  let pct_str = @demos.fmt_fixed(v * 100.0, 0) + "%"
  let depth_lbl = @html.div(style=depth_style(s), [
    @html.b(style=depth_b_style(s), pct_str),
    @html.span(style=Style::new().margin({ ..@style.Edge::zero(), left: @style.Dim::px(6.0 * s) }), "dream depth"),
  ])
  let eq_bars : Array[@html.Html] = []
  for k = 0; k < 4; k = k + 1 {
    eq_bars.push(@html.i(style=eq_bar_style(m.lullaby, k, s), @html.nothing))
  }
  let lull = @html.div(
    id="lull",
    style=btn_style(m.lullaby, s),
    on_click=emit(ToggleLullaby),
    [@html.div(style=eq_style(s), eq_bars), @html.span(style=Style::new().pointer_events(false), "lullaby")],
  )
  let wake = @html.div(id="wake", style=btn_style(false, s), on_click=emit(Wake), "wake up")
  let tries_txt = if m.wakes == 0 {
    "you have been asleep for 9 hours"
  } else {
    "attempts to wake up: " + m.wakes.to_string()
  }
  let body = @html.div(style=pad_style(s), [
    @html.div(style=dialwrap_style(), [dial, depth_lbl]),
    @html.div(style=row2_style(s), [lull, wake]),
    @html.div(style=tries_style(s), tries_txt),
  ])
  window_view(1, "sleep.exe", (920.0, 56.0, 300.0), body, m, emit, s)
}

fn door_view(m : Model, emit : @cmd.Emit[Msg], s : Double) -> @html.Html {
  let open = match m.door_at {
    Some(d) => m.now_s - d < 2.2
    None => false
  }
  let sx = if open { 0.12 } else if m.door_hover { 0.94 } else { 1.0 }
  let attrs = @html.Attrs::build()
    .on_mouseenter(fn(_d) { emit(DoorHover(true)) })
    .on_mouseleave(fn(_d) { emit(DoorHover(false)) })
  let sign = @html.div(style=sign_style(m.opens, s), sign_text(m.opens))
  @html.div(
    id="door",
    style=door_style(s),
    on_click=emit(OpenDoor),
    attrs=attrs,
    [
      @html.div(style=frame_style(s), @html.nothing),
      @html.div(style=light_style(open, s), @html.nothing),
      @html.div(style=leaf_style(sx, s), [
        @html.div(style=handle_style(s), @html.nothing),
      ]),
      sign,
    ],
  )
}

fn wave_view(s : Double) -> @html.Html {
  let chars = WAVE.to_array()
  let measured = @kit.text_measure(" ", family="Comic Sans MS, Inter, sans-serif", size=36.0 * s)
  let sw = if measured > 0.0 { measured } else { 9.0 * s }
  let kids : Array[@html.Html] = []
  for n = 0; n < chars.length(); n = n + 1 {
    if chars[n] == ' ' {
      kids.push(@html.span(style=wave_space_style(sw), @html.nothing))
    } else {
      kids.push(@html.span(style=wave_char_style(n, s), chars[n].to_string()))
    }
  }
  @html.div(style=wave_style(s), kids)
}

fn status_view(m : Model, s : Double) -> @html.Html {
  let shown = if m.crossing_val > 0.5 { m.next } else { m.place }
  @html.div(style=status_style(s), [
    @html.i(style=status_dot_style(s), @html.nothing),
    @html.span(id="place" + shown.to_string(), style=place_style(shown, s), "now: " + place_name(shown)),
    @html.span(
      style=Style::new().white_space(@style.WhiteSpace::Pre).pointer_events(false),
      "·  3:33 am",
    ),
  ])
}

fn view(m : Model, emit : @cmd.Emit[Msg], fx : @demos.Fx) -> @html.Html {
  let s = fit_scale(m.win_w, m.win_h)
  let ox_win = (m.win_w - DESIGN_W * s) * 0.5
  let oy_win = (m.win_h - DESIGN_H * s) * 0.5
  let look = (m.look_x, m.look_y)
  let world = fx.canvas(
    "bg",
    fn(b) {
      world_floats(
        @demos.now(),
        look,
        m.place,
        m.next,
        m.crossing_val,
        m.depth.value,
        m.woke_at,
        m.touch,
        (b.x, b.y, b.w, b.h),
      )
    },
    style=world_style(),
    attrs=@html.Attrs::build().on_mouse("mouseup", @cmd.Emit(fn(m : @common.Mouse) {
      let p = m.client_pos()
      emit(SkyClick(p.x, p.y))
    })),
  )
  let nope : @html.Html = match m.woke_at {
    Some(at_) =>
      if m.now_s - at_ < 2.6 {
        @html.div(id="nope" + m.wakes.to_string(), style=nope_style(s), nope_text(m.wakes))
      } else {
        @html.nothing
      }
    None => @html.nothing
  }
  let stage = @html.div(
    style=Style::new()
      .absolute()
      .left(ox_win)
      .top(oy_win)
      .width(DESIGN_W * s)
      .height(DESIGN_H * s)
      .pointer_events(false),
    [
      door_view(m, emit, s),
      wave_view(s),
      status_view(m, s),
      journal_view(m, emit, s),
      companion_view(m, emit, s),
      nope,
    ],
  )
  let wrapper = @html.div(
    style=Style::new().absolute().left(0.0).top(0.0).width(m.win_w).height(m.win_h).pointer_events(false),
    stage,
  )
  @html.body(id="root", style=body_style(s), [world, wrapper])
}

// ---- app, storyboard, frames & main --------------------------------------------

fn demo_theme() -> @style.Theme {
  { ..@style.Theme::light(), bg: c_bg(), fg: c_ink(), font_size: 14.0 }
}

fn dream_app() -> @ui.App {
  let fx = @demos.Fx::new("dream", WORLD, 11, (255, 214, 236))
  @ui.elmish(
    model=initial_model(),
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit, fx) },
  )
}

/// Upstream storyboard (`00-enter` .. `10-touch`), 35 frames total (≤35 budget):
/// two `00-enter` and one `07-door` sample steps trimmed, names unchanged.
fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 200, 500, 1500])
  let (kx, ky) = s.centre("keep0")
  let _ = s.click_at(kx, ky)
  s.play("01-refused", [0, 150, 400])
  let _ = s.click("field")
  s.type_text("a house with no doors but i got in")
  let _ = s.click("mood4")
  s.play("02-typed", [0, 200])
  let _ = s.key("Return")
  s.play("03-kept", [0, 150, 400, 900])
  let (x, y) = s.centre("depth")
  s.drag(x, y, x, y - 90.0)
  s.play("04-deeper", [0, 200])
  let _ = s.click("lull")
  s.play("05-lullaby-off", [0, 200])
  let _ = s.click("wake")
  s.play("06-wake", [0, 120, 300, 900, 2700])
  let _ = s.click("door")
  s.play("07-door", [0, 200, 600, 1100, 2600])
  let _ = s.click("door")
  s.play("08-door-again", [0, 1100, 2600])
  let _ = s.click("x0")
  s.play("09-fold", [0, 200, 500])
  let _ = s.click_at(640.0, 160.0)
  s.play("10-touch", [0, 300])
}

fn still_floats(place : Double, next : Double, k : Double, depth : Double, wake : Double) -> Array[Double] {
  [7.0, 0.32, 0.7, place, next, k, depth, wake, -1.0, 0.0, 0.0]
}

fn frame_stills() -> Array[(String, Array[Double])] {
  [
    ("field", still_floats(0.0, 0.0, 0.0, 0.42, -1.0)),
    ("field-deep", still_floats(0.0, 0.0, 0.0, 0.95, -1.0)),
    ("pool", still_floats(1.0, 1.0, 0.0, 0.6, -1.0)),
    ("night", still_floats(2.0, 2.0, 0.0, 0.8, -1.0)),
    ("crossing", still_floats(0.0, 1.0, 0.45, 0.5, -1.0)),
    ("wake", still_floats(0.0, 0.0, 0.0, 0.5, 0.15)),
  ]
}

fn main {
  let fx = @demos.Fx::new("dream", WORLD, 11, (255, 214, 236))
  @demos.run_app(
    dream_app(),
    title="BUI · Dreamlog",
    width=1280,
    height=720,
    theme=demo_theme(),
    story=story,
    frames=fn(dir) { @demos.fx_stills(dir, 1280, 720, frame_stills(), fx) },
  )
}
