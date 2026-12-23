// Morning: a pinch folds a full-screen page into its card in a stack of cards,
// and spreading opens it again. Port of upstream demos/src/bin/morning.rs to
// typed `Style` + `@ui` TEA state + kit `Painter` canvases.

using @style {type Style, type Color}
using @ui {type Html}

///|
const DESIGN_W : Double = 390.0
const DESIGN_H : Double = 844.0
/// Seconds for a whole fold.
const FOLD : Double = 1.0
/// Progress per wheel line of a ctrl + wheel pinch.
const PINCH : Double = 0.09
/// Fingers closing to this scale fold the page all the way.
const PINCH_FOLD : Double = 0.65
/// A pinch with no event for this many frames has let go.
const LET_GO : Int = 8

const HOME_GLOW_HEX : Int = 0xb06c8c
const HOME_GLOW_STRENGTH : Double = 0.85

///|
#derive(Eq)
priv struct MRect {
  x : Double
  y : Double
  w : Double
  h : Double
}

///|
fn dmin(a : Double, b : Double) -> Double {
  if a < b { a } else { b }
}

///|
fn dmax(a : Double, b : Double) -> Double {
  if a > b { a } else { b }
}

///|
fn rect(x : Double, y : Double, w : Double, h : Double) -> MRect {
  { x, y, w, h }
}

///|
fn full_rect() -> MRect {
  rect(0.0, 0.0, DESIGN_W, DESIGN_H)
}

///|
fn home_rect() -> MRect {
  rect(12.0, 290.0, 366.0, 244.0)
}

///|
fn rect_lerp(a : MRect, b : MRect, t : Double) -> MRect {
  rect(
    @demos.lerp(a.x, b.x, t),
    @demos.lerp(a.y, b.y, t),
    @demos.lerp(a.w, b.w, t),
    @demos.lerp(a.h, b.h, t),
  )
}

///|
fn rect_scaled(r : MRect, k : Double) -> MRect {
  rect(r.x * k, r.y * k, r.w * k, r.h * k)
}

///|
fn rect_place(r : MRect, s : Style) -> Style {
  s.absolute().left(r.x).top(r.y).width(r.w).height(r.h)
}

///|
#derive(Eq)
priv struct Fold {
  zoom : Double
  drop : Double
  stack_alpha : Double
  page : MRect
  card : Double
  wash : Double
  dark : Double
  blur : Double
  chrome : Double
}

///|
fn fold_through(zoom : Double, drop : Double, r : MRect) -> MRect {
  let cx = DESIGN_W / 2.0
  let cy = DESIGN_H / 2.0
  rect(
    cx + (r.x - cx) * zoom,
    cy + (r.y - cy) * zoom + drop,
    r.w * zoom,
    r.h * zoom,
  )
}

///|
fn fold_inner(f : Fold, page_r : MRect, card_r : MRect) -> MRect {
  rect_lerp(page_r, rect_scaled(card_r, f.zoom), f.card)
}

///|
fn fold_at(u : Double) -> Fold {
  let z = @demos.ease_out(@demos.progress(u, 0.44, 1.0))
  let zoom = @demos.lerp(0.72, 1.0, z)
  let drop = @demos.lerp(70.0, 0.0, z)
  let card = @demos.ease_in(@demos.progress(u, 0.0, 0.528))
  let target = fold_through(zoom, drop, home_rect())
  let up = dmin(
    @demos.progress(u, 0.317, 0.484),
    1.0 - @demos.progress(u, 0.546, 0.85),
  )
  {
    zoom,
    drop,
    stack_alpha: @demos.progress(u, 0.22, 0.484),
    page: rect_lerp(full_rect(), target, card),
    card,
    wash: 0.6 *
    @demos.progress(u, 0.044, 0.37) *
    (1.0 - @demos.progress(u, 0.396, 0.546)),
    dark: @demos.progress(u, 0.37, 0.546),
    blur: 5.0 * up,
    chrome: 1.0 - @demos.progress(u, 0.07, 0.334),
  }
}

///|
#derive(Eq)
priv enum Look {
  Pill
  Quiz
  Home
  Brunch
}

///|
fn stack_specs() -> Array[(String, MRect, Look)] {
  [
    ("Weekend Plans", rect(12.0, -74.0, 366.0, 76.0), Look::Pill),
    ("Twisted Blades Rogue Build", rect(12.0, 10.0, 366.0, 74.0), Look::Pill),
    ("Personality Quiz", rect(12.0, 92.0, 366.0, 190.0), Look::Quiz),
    ("Good Morning", home_rect(), Look::Home),
    ("Brainstorming Presents", rect(12.0, 542.0, 366.0, 92.0), Look::Pill),
    ("Brunch Recipe Ideas", rect(12.0, 642.0, 366.0, 210.0), Look::Brunch),
  ]
}

///|
#derive(Eq)
priv struct Snap {
  page : MRect
  card : MRect
  turn : (Double, Double)
}

///|
fn quote_snap() -> Snap {
  {
    page: rect(44.0, 278.0, 150.0, 140.0),
    card: rect(92.0, 140.0, 76.0, 96.0),
    turn: (-3.0, -9.0),
  }
}

///|
fn friday_snap() -> Snap {
  {
    page: rect(70.0, 492.0, 160.0, 152.0),
    card: rect(138.0, 130.0, 80.0, 104.0),
    turn: (-1.0, -3.0),
  }
}

///|
fn photo_snap() -> Snap {
  {
    page: rect(190.0, 322.0, 160.0, 196.0),
    card: rect(188.0, 120.0, 104.0, 108.0),
    turn: (4.0, 10.0),
  }
}

// ---- TEA state ---------------------------------------------------------------

///|
#derive(Eq)
priv struct Model {
  progress : Double
  /// `(from, to, start_s)` of the running linear fold tween.
  anim : (Double, Double, Double)?
  /// `(last_frame, dir)` of the latest pinch scrub (`dir > 0` folds).
  pinch : (Int, Double)?
  frames : Int
  now_s : Double
}

///|
priv enum Msg {
  Frame
  FoldTo(Double)
  TogglePage
  KeyFold(String, String)
  Pinch(Double)
  ProgressScrub(Double)
}

///|
fn initial_model() -> Model {
  { progress: 0.0, anim: None, pinch: None, frames: 0, now_s: @demos.now() }
}

///|
fn go_to(m : Model, to : Double, now : Double) -> Model {
  let duration = FOLD * (to - m.progress).abs()
  if duration <= 0.0001 {
    { ..m, progress: to, anim: None, pinch: None, now_s: now }
  } else {
    { ..m, anim: Some((m.progress, to, now)), pinch: None, now_s: now }
  }
}

///|
fn scrub_to(m : Model, fold_delta : Double, now : Double) -> Model {
  let progress = (m.progress + fold_delta).clamp(min=0.0, max=1.0)
  let dir = if fold_delta > 0.0 { 1.0 } else if fold_delta < 0.0 { -1.0 } else { 1.0 }
  { ..m, progress, anim: None, pinch: Some((m.frames, dir)), now_s: now }
}

///|
fn pinch_fold_delta(delta : Double) -> Double {
  @math.ln(dmax(1.0 + delta, 0.01)) / @math.ln(PINCH_FOLD)
}

///|
fn wheel_fold_delta(pixels : Double) -> Double {
  -(pixels / 120.0) * PINCH
}

///|
fn step_frame(m : Model, now : Double) -> Model {
  let next_frames = m.frames + 1
  let mut progress = m.progress
  let mut anim = m.anim
  match m.anim {
    Some((from, to, start)) => {
      let duration = FOLD * (to - from).abs()
      if duration > 0.0001 {
        let k = ((now - start) / duration).clamp(min=0.0, max=1.0)
        progress = from + (to - from) * k
        if k >= 1.0 {
          anim = None
        }
      } else {
        progress = to
        anim = None
      }
    }
    None => ()
  }
  let m1 : Model = {
    ..m,
    progress,
    anim,
    frames: next_frames,
    now_s: now,
  }
  match m1.pinch {
    Some((at_frame, dir)) =>
      if next_frames - at_frame > LET_GO {
        let u = m1.progress
        let fold = if dir > 0.0 { u > 0.2 } else { u > 0.8 }
        go_to(m1, if fold { 1.0 } else { 0.0 }, now)
      } else {
        m1
      }
    None => m1
  }
}

///|
fn key_fold_target(key : String, code : String) -> Double? {
  let is_key = fn(k : String) -> Int {
    match k {
      "space" | " " | "Return" | "KP_Enter" | "Down" => 1
      "Escape" | "Up" | "BackSpace" => 2
      _ => 0
    }
  }
  match is_key(key) {
    1 => Some(1.0)
    2 => Some(0.0)
    _ =>
      match is_key(code) {
        1 => Some(1.0)
        2 => Some(0.0)
        _ => None
      }
  }
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let now = @demos.now()
  match msg {
    Frame => (step_frame(m, now), @cmd.none)
    FoldTo(to) => (go_to(m, to, now), @cmd.none)
    TogglePage =>
      (go_to(m, if m.progress > 0.5 { 0.0 } else { 1.0 }, now), @cmd.none)
    KeyFold(key, code) =>
      match key_fold_target(key, code) {
        Some(to) => (go_to(m, to, now), @cmd.none)
        None => (m, @cmd.none)
      }
    Pinch(delta) => (scrub_to(m, pinch_fold_delta(delta), now), @cmd.none)
    ProgressScrub(delta) => (scrub_to(m, delta, now), @cmd.none)
  }
}

///|
fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  let subs : Array[@sub.Sub] = [
    @sub.on_key_down(
      @cmd.Emit(fn(k : @common.Keyboard) { emit(KeyFold(k.key(), k.code())) }),
    ),
  ]
  if m.anim is Some(_) || m.pinch is Some(_) {
    subs.push(
      @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    )
  }
  @sub.batch(subs)
}

// ---- shared visual helpers ---------------------------------------------------

///|
fn mix_hex(a : Int, b : Int, t : Double) -> Color {
  let ch = fn(shift : Int) -> Int {
    let x = ((a >> shift) & 0xff).to_double()
    let y = ((b >> shift) & 0xff).to_double()
    @demos.round_int(@demos.lerp(x, y, t))
  }
  Color::rgb(ch(16), ch(8), ch(0))
}

const GLOW_N : Int = 128
const GLOW_RMAX : Double = 1.9
const GLOW_SIGMA : Double = 0.38

let g_glow_bitmaps : Map[Int, Bytes] = Map([])

///|
fn erf_approx(x : Double) -> Double {
  let sign = if x < 0.0 { -1.0 } else { 1.0 }
  let ax = x.abs()
  let t = 1.0 / (1.0 + 0.3275911 * ax)
  let y = 1.0 -
    (((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) * t +
    0.254829592) *
    t) *
    @math.exp(0.0 - ax * ax)
  sign * y
}

///|
/// Premultiplied BGRA bitmap of an ellipse blurred by a Gaussian: `r_norm == 1`
/// is the nominal ellipse edge (the 50% alpha contour), alpha reaches 0 inside
/// the bitmap border. Computed once per colour and blitted in C via `Raster::image`.
fn glow_bitmap(hex : Int) -> Bytes {
  match g_glow_bitmaps.get(hex) {
    Some(b) => b
    None => {
      let n = GLOW_N
      let out : Array[Byte] = []
      let inv_s = 1.0 / (1.41421356237 * GLOW_SIGMA)
      for j = 0; j < n; j = j + 1 {
        let v = ((j.to_double() + 0.5) / n.to_double() * 2.0 - 1.0) * GLOW_RMAX
        for i = 0; i < n; i = i + 1 {
          let u = ((i.to_double() + 0.5) / n.to_double() * 2.0 - 1.0) * GLOW_RMAX
          let r = (u * u + v * v).sqrt()
          let a = 0.5 * (1.0 - erf_approx((r - 1.0) * inv_s)) *
            ((GLOW_RMAX - r) / 0.25).clamp(min=0.0, max=1.0)
          let r8 = ((hex >> 16) & 0xff).to_double() * a
          let g8 = ((hex >> 8) & 0xff).to_double() * a
          let b8 = (hex & 0xff).to_double() * a
          out.push(@demos.round_int(b8).to_byte())
          out.push(@demos.round_int(g8).to_byte())
          out.push(@demos.round_int(r8).to_byte())
          out.push(@demos.round_int(255.0 * a).to_byte())
        }
      }
      let bytes = Bytes::from_array(out)
      g_glow_bitmaps[hex] = bytes
      bytes
    }
  }
}

///|
fn glow_key(hex : Int) -> UInt64 {
  hex.to_uint64() + 65536UL
}

///|
fn soft_blob_canvas(id : String, r : MRect, hex : Int, opacity : Double) -> Html {
  let rw = r.w * GLOW_RMAX
  let rh = r.h * GLOW_RMAX
  let rx = r.x + r.w / 2.0 - rw / 2.0
  let ry = r.y + r.h / 2.0 - rh / 2.0
  let px = glow_bitmap(hex)
  @ui.canvas(
    id,
    fn(raster : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
      raster.image(x, y, w, h, px, GLOW_N, GLOW_N, alpha=opacity, key=glow_key(hex))
    },
    style=Style::new().absolute().left(rx).top(ry).width(rw).height(rh),
  )
}

///|
fn paint_box(w : Double, h : Double) -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(w).height(h)
}

///|
fn card_paint(id_suffix : String, hex : Int, strength : Double, w : Double, h : Double) -> Html {
  @html.div(style=paint_box(w, h), [
    soft_blob_canvas(
      "morning-glow-" + id_suffix,
      rect(0.08 * w, 0.42 * h, 0.84 * w, 1.1 * h),
      hex,
      strength,
    ),
  ])
}

// ---- painter canvases --------------------------------------------------------

///|
fn paint_photo(b : @demos.RectF, p : @demos.Painter) -> Unit {
  let (x, y, w, h) = (b.x, b.y, b.w, b.h)
  let at = fn(u : Double, v : Double) -> (Double, Double) {
    (x + u * w, y + v * h)
  }
  p.fill(b, @demos.rgb(0xd9dbd7))
  p.fill(
    @demos.RectF::new(x, y + h * 0.55, w, h * 0.45),
    @demos.rgb(0xb9bcb4),
  )
  let branches : Array[(Double, Double, Double, Double)] = [
    (0.0, 0.1, 0.55, 0.35),
    (0.2, 0.0, 0.4, 0.42),
    (0.55, 0.05, 1.0, 0.3),
    (0.75, 0.0, 0.62, 0.38),
    (0.05, 0.4, 0.3, 0.2),
  ]
  for i = 0; i < branches.length(); i = i + 1 {
    let (u0, v0, u1, v1) = branches[i]
    p.line(
      [at(u0, v0), at(u1, v1)],
      @demos.rgb(0x403a36),
      if i < 2 { 2.2 } else { 1.4 },
    )
  }
  p.polygon(
    [at(0.22, 1.0), at(0.3, 0.62), at(0.5, 0.55), at(0.72, 0.62), at(0.82, 1.0)],
    @demos.rgb(0xe8b03c),
  )
  p.oval(
    @demos.RectF::new(x + w * 0.38, y + h * 0.3, w * 0.25, h * 0.28),
    @demos.rgb(0xe3bda2),
    @demos.transparent(),
    0.0,
  )
  p.oval(
    @demos.RectF::new(x + w * 0.36, y + h * 0.25, w * 0.29, h * 0.16),
    @demos.rgb(0x2b221d),
    @demos.transparent(),
    0.0,
  )
}

///|
fn paint_food(b : @demos.RectF, p : @demos.Painter) -> Unit {
  let (x, y, w, h) = (b.x, b.y, b.w, b.h)
  let oval = fn(
    u : Double,
    v : Double,
    rw : Double,
    rh : Double,
    c : Int
  ) -> Unit {
    p.oval(
      @demos.RectF::new(
        x + (u - rw) * w,
        y + (v - rh) * h,
        2.0 * rw * w,
        2.0 * rh * h,
      ),
      @demos.rgb(c),
      @demos.transparent(),
      0.0,
    )
  }
  p.fill(b, @demos.rgb(0x3a2218))
  oval(0.5, 0.62, 0.3, 0.46, 0xece5da)
  oval(0.5, 0.62, 0.25, 0.38, 0xf4efe6)
  oval(0.1, 0.3, 0.09, 0.16, 0xd95f22)
  oval(0.1, 0.3, 0.06, 0.11, 0xf08a3c)
  oval(0.9, 0.78, 0.08, 0.15, 0xe07a2a)
  oval(0.86, 0.25, 0.07, 0.12, 0xa83a24)
  oval(0.42, 0.55, 0.12, 0.2, 0xfffbf2)
  oval(0.42, 0.55, 0.05, 0.08, 0xf6a51c)
  oval(0.6, 0.7, 0.12, 0.2, 0xfffbf2)
  oval(0.6, 0.7, 0.05, 0.08, 0xf6a51c)
  let herbs : Array[(Double, Double)] = [
    (0.3, 0.75),
    (0.52, 0.42),
    (0.7, 0.52),
    (0.35, 0.4),
    (0.62, 0.9),
  ]
  for pos in herbs {
    oval(pos.0, pos.1, 0.025, 0.04, 0x4e7a2c)
  }
}

///|
fn photo_canvas() -> Html {
  @demos.kit_canvas(
    "morning-photo",
    paint_photo,
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(160.0)
      .height(196.0),
  )
}

///|
fn food_canvas() -> Html {
  @demos.kit_canvas(
    "morning-food",
    paint_food,
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(158.0)
      .height(110.0),
  )
}

// ---- stack cards ---------------------------------------------------------------

///|
fn doc_style(r : MRect, bg_hex : Int) -> Style {
  rect_place(r, Style::new())
    .radius(9.0)
    .bg(@demos.style_rgb(bg_hex))
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=6.0,
        blur=18.0,
        spread=0.0,
        color=Color::rgba(0, 0, 0, 0.35),
      ),
    )
}

///|
fn doc_card(r : MRect, bg_hex : Int, deg : Double) -> Html {
  @html.div(
    style=doc_style(r, bg_hex).transform(@style.Transform::rotate(deg)),
    [ @html.nothing ],
  )
}

///|
fn doc_lines(at : MRect) -> Html {
  let widths : Array[Double] = [86.0, 70.0, 92.0, 54.0, 78.0]
  let bars : Array[Html] = []
  for k = 0; k < widths.length(); k = k + 1 {
    bars.push(
      @html.div(
        style=Style::new()
          .absolute()
          .left(12.0)
          .top(12.0 + k.to_double() * 13.0)
          .width(widths[k])
          .height(4.0)
          .radius(2.0)
          .bg(@demos.style_rgb(0xbdb5b9)),
        [ @html.nothing ],
      ),
    )
  }
  @html.div(style=doc_style(at, 0xf4f1ee), bars)
}

///|
fn card_h3(look : Look, text : String, w : Double) -> Html {
  let (top, font_size, hex) = match look {
    Look::Pill => (26.0, 17.0, 0xece6ea)
    _ => (0.0, 19.0, 0xf2cfdc)
  }
  @html.div(
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(top)
      .width(w)
      .height(font_size * 1.2)
      .flex_row()
      .justify(@style.Justify::Center),
    [
      @html.h3(
        style=Style::new()
          .margin(@style.Edge::all(0.0))
          .font_size(font_size)
          .font_weight(700.0)
          .color(@demos.style_rgb(hex))
          .letter_spacing(-0.2)
          .line_height(1.2),
        text,
      ),
    ],
  )
}

///|
fn stack_card(f : Fold, i : Int) -> Html {
  let specs = stack_specs()
  let (title, at, look) = specs[i]
  let r = fold_through(f.zoom, f.drop, at)
  let card_style = rect_place(r, Style::new())
    .overflow(@style.Overflow::Hidden)
    .radius(28.0 * f.zoom)
    .bg(@demos.style_rgb(0x2e2a2f))
    .z_index(i + 1)
  let inner_style = Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(at.w)
    .height(at.h)
    .transform_origin(@style.Origin::top_left())
    .transform(@style.Transform::scale(f.zoom))
  let kids : Array[Html] = []
  match look {
    Look::Pill => kids.push(card_paint("card-" + i.to_string(), 0x4a3f47, 0.45, at.w, at.h))
    Look::Quiz => {
      kids.push(card_paint("card-" + i.to_string(), 0x86588a, 0.6, at.w, at.h))
      kids.push(doc_card(rect(112.0, 128.0, 118.0, 80.0), 0xcfc8cb, -5.0))
      kids.push(doc_card(rect(136.0, 128.0, 118.0, 80.0), 0xd9d3d5, 5.0))
      kids.push(doc_lines(rect(124.0, 116.0, 118.0, 92.0)))
    }
    Look::Home =>
      kids.push(card_paint("card-" + i.to_string(), HOME_GLOW_HEX, HOME_GLOW_STRENGTH, at.w, at.h))
    Look::Brunch => {
      kids.push(card_paint("card-" + i.to_string(), 0x8a5246, 0.7, at.w, at.h))
      kids.push(
        @html.div(
          style=rect_place(rect(104.0, 108.0, 158.0, 110.0), Style::new())
            .overflow(@style.Overflow::Hidden)
            .radius(12.0),
          [ food_canvas() ],
        ),
      )
    }
  }
  if look != Look::Home {
    kids.push(card_h3(look, title, at.w))
  }
  @html.div(id="card" + i.to_string(), style=card_style, [
    @html.div(style=inner_style, kids),
  ])
}

// ---- page ----------------------------------------------------------------------

///|
fn label_text(x : Double, y : Double, text : String) -> Html {
  @html.div(
    style=Style::new()
      .absolute()
      .left(x)
      .top(y)
      .width(124.0)
      .font_size(10.0)
      .line_height(1.2)
      .color(@demos.style_rgb(0x9a8f8a)),
    text,
  )
}

///|
fn snap_box(f : Fold, s : Snap, kids : Array[Html]) -> Html {
  let at = fold_inner(f, s.page, s.card)
  let k = at.w / s.page.w
  let outer_style = rect_place(at, Style::new())
    .bg(@demos.style_rgb(0xfbf8f4))
    .overflow(@style.Overflow::Hidden)
    .radius(@demos.lerp(14.0, 9.0, f.card))
    .shadow(
      @style.Shadow::new(
        x=0.0,
        y=10.0,
        blur=26.0,
        spread=0.0,
        color=Color::rgba(120, 60, 60, 0.22),
      ),
    )
    .transform(@style.Transform::rotate(@demos.lerp(s.turn.0, s.turn.1, f.card)))
  let inner_style = Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(s.page.w)
    .height(s.page.h)
    .transform_origin(@style.Origin::top_left())
    .transform(@style.Transform::scale(k))
  @html.div(style=outer_style, [@html.div(style=inner_style, kids)])
}

///|
fn quote_box(f : Fold) -> Html {
  let kids : Array[Html] = [
    @html.div(
      style=Style::new()
        .absolute()
        .left(14.0)
        .top(14.0)
        .width(124.0)
        .font_family("Georgia, serif")
        .font_size(15.5)
        .line_height(1.18)
        .color(@demos.style_rgb(0x3a302c)),
      "I thrive in new environments and welcome the adventures of learning.",
    ),
    label_text(14.0, 114.0, "Daily Affirmation"),
  ]
  snap_box(f, quote_snap(), kids)
}

///|
fn friday_box(f : Fold) -> Html {
  let kids : Array[Html] = [
    @html.div(
      style=Style::new()
        .absolute()
        .left(16.0)
        .top(18.0)
        .width(130.0)
        .font_size(26.0)
        .font_weight(700.0)
        .line_height(1.2)
        .color(@demos.style_rgb(0x2a2522)),
      "Friday",
    ),
    @html.div(
      style=Style::new()
        .absolute()
        .left(16.0)
        .top(48.0)
        .width(130.0)
        .font_size(26.0)
        .font_weight(400.0)
        .line_height(1.2)
        .color(@demos.style_rgb(0x5b5350)),
      "Oct 27",
    ),
    label_text(16.0, 124.0, "Daily Overview"),
  ]
  snap_box(f, friday_snap(), kids)
}

///|
fn title_line(text : String, w : Double, size : Double, tint : Color, op : Double) -> Html {
  @html.div(
    style=Style::new()
      .width(w)
      .height(size * 0.95)
      .flex_row()
      .justify(@style.Justify::Center)
      .align(@style.Align::Center)
      .font_size(size)
      .font_weight(800.0)
      .line_height(0.95)
      .letter_spacing(-1.0)
      .color(tint)
      .opacity(op),
    text,
  )
}

///|
fn chrome_box(bx : MRect, chrome : Double) -> Html {
  let k = bx.w / DESIGN_W
  let bars : Array[Html] = []
  let heights : Array[Double] = [4.0, 6.0, 8.5, 11.0]
  for i = 0; i < heights.length(); i = i + 1 {
    let h = heights[i]
    bars.push(
      @html.div(
        style=Style::new()
          .absolute()
          .left(i.to_double() * 4.5)
          .top(11.0 - h)
          .width(3.0)
          .height(h)
          .radius(1.0)
          .bg(@demos.style_rgb(0x3b302e)),
        [ @html.nothing ],
      ),
    )
  }
  @html.div(
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(390.0)
      .height(844.0)
      .opacity(chrome)
      .transform_origin(@style.Origin::top_left())
      .transform(@style.Transform::scale(k)),
    [
      @html.div(
        style=Style::new()
          .absolute()
          .left(34.0)
          .top(15.0)
          .font_size(15.0)
          .font_weight(600.0)
          .line_height(1.2)
          .color(@demos.style_rgb(0x3b302e)),
        "11:01",
      ),
      @html.div(style=paint_box(20.0, 11.0).left(318.0).top(19.0), bars),
      @html.div(
        style=Style::new()
          .absolute()
          .left(344.0)
          .top(19.0)
          .width(22.0)
          .height(11.0)
          .radius(3.0)
          .bg(@demos.style_rgb(0x3b302e)),
        [ @html.nothing ],
      ),
      @html.div(
        style=Style::new()
          .absolute()
          .left(16.0)
          .top(772.0)
          .width(358.0)
          .height(44.0)
          .radius(22.0)
          .bg(Color::rgba(255, 255, 255, 0.42))
          .color(@demos.style_rgb(0x9b8c88))
          .font_size(14.0),
        [
          @html.div(
            style=Style::new()
              .absolute()
              .left(18.0)
              .top(8.0)
              .width(20.0)
              .font_size(20.0)
              .font_weight(400.0)
              .line_height(1.2)
              .color(@demos.style_rgb(0x8c7d79)),
            "+",
          ),
          @html.div(
            style=Style::new()
              .absolute()
              .left(44.0)
              .top(12.0)
              .width(220.0)
              .font_size(14.0)
              .line_height(1.2)
              .color(@demos.style_rgb(0x9b8c88)),
            "Share with Dot",
          ),
        ],
      ),
      @html.div(
        style=Style::new()
          .absolute()
          .left(128.0)
          .top(829.0)
          .width(134.0)
          .height(5.0)
          .radius(3.0)
          .bg(@demos.style_rgb(0x2a2220)),
        [ @html.nothing ],
      ),
    ],
  )
}

///|
fn page_view(f : Fold, emit : @cmd.Emit[Msg]) -> Html {
  let bx = f.page
  let t = f.card
  let mut ps = rect_place(bx, Style::new())
    .overflow(@style.Overflow::Hidden)
    .radius(@demos.lerp(0.0, 28.0 * f.zoom, t))
    .z_index(20)
  if f.blur > 0.05 || f.wash > 0.01 {
    let fs : Array[@style.Filter] = []
    if f.blur > 0.05 {
      fs.push(@style.Filter::Blur(f.blur))
    }
    if f.wash > 0.01 {
      fs.push(@style.Filter::Grayscale(dmin(f.wash * 1.4, 1.0)))
    }
    ps = ps.filters(fs)
  }
  let k = bx.w / DESIGN_W
  let blob = fn(idx : Int, x : Double, y : Double, w : Double, h : Double, hex : Int) -> Html {
    soft_blob_canvas(
      "morning-blob-" + idx.to_string(),
      rect_scaled(rect(x, y, w, h), k),
      hex,
      1.0,
    )
  }
  let warm = @html.div(
    style=paint_box(bx.w, bx.h).bg_paint(
      @style.Paint::LinearGradient(172.0, [
        { offset: 0.0, color: @demos.style_rgb(0xf8e6df) },
        { offset: 0.4, color: @demos.style_rgb(0xf3c9c3) },
        { offset: 1.0, color: @demos.style_rgb(0xefb7a8) },
      ]),
    ),
    [
      blob(0, 170.0, 40.0, 300.0, 520.0, 0xe486cf),
      blob(1, -80.0, 250.0, 300.0, 340.0, 0xf49a6c),
      blob(2, 40.0, -120.0, 300.0, 260.0, 0xfbeee8),
    ],
  )
  let wash = @html.div(
    style=paint_box(bx.w, bx.h)
      .bg(@demos.style_rgb(0xf1eeee))
      .opacity(f.wash),
    [ @html.nothing ],
  )
  let dark_overlay = if f.dark > 0.0 {
    @html.div(style=paint_box(bx.w, bx.h).bg(Color::rgba(46, 42, 47, f.dark)), [
      soft_blob_canvas(
        "morning-page-dark-glow",
        rect(0.08 * bx.w, 0.42 * bx.h, 0.84 * bx.w, 1.1 * bx.h),
        HOME_GLOW_HEX,
        HOME_GLOW_STRENGTH * f.dark,
      ),
    ])
  } else {
    @html.nothing
  }
  let size = @demos.lerp(72.0, 27.0 * f.zoom, t)
  let top = @demos.lerp(118.0, 22.0 * f.zoom, t)
  let tint = mix_hex(0xffffff, 0xf2cfdc, f.dark)
  let title_op = 1.0 - 0.45 * f.wash / 0.6
  let title = @html.div(
    style=paint_box(bx.w, size * 1.9).left(0.0).top(top),
    [
      title_line("Good", bx.w, size, tint, title_op),
      title_line("Morning", bx.w, size, tint, title_op),
    ],
  )
  let chrome = if f.chrome > 0.0 {
    chrome_box(bx, f.chrome)
  } else {
    @html.nothing
  }
  @html.div(id="page", style=ps, on_click=emit(TogglePage), [
    warm,
    wash,
    dark_overlay,
    title,
    quote_box(f),
    friday_box(f),
    snap_box(f, photo_snap(), [photo_canvas()]),
    chrome,
  ])
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let f = fold_at(m.progress)
  let mut ss = Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(390.0)
    .height(844.0)
    .transform_origin(@style.Origin::px(195.0, 422.0))
    .opacity(f.stack_alpha)
  if f.blur > 0.05 {
    ss = ss.blur(f.blur)
  }
  let stack_kids : Array[Html] = []
  if f.stack_alpha > 0.0 {
    ss = ss.transform(@style.Transform::scale(1.0))
    for i = 0; i < stack_specs().length(); i = i + 1 {
      stack_kids.push(stack_card(f, i))
    }
  }
  let stack = @html.div(style=ss, stack_kids)
  let island = @html.div(
    style=Style::new()
      .absolute()
      .left(134.0)
      .top(11.0)
      .width(122.0)
      .height(35.0)
      .radius(18.0)
      .bg(Color::black())
      .z_index(40),
    [ @html.nothing ],
  )
  let screen = @html.div(
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(390.0)
      .height(844.0)
      .overflow(@style.Overflow::Hidden),
    [stack, page_view(f, emit), island],
  )
  let body_style = Style::new()
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .margin(@style.Edge::all(0.0))
    .bg(@demos.style_rgb(0x121013))
    .color(Color::rgb(255, 255, 255))
    .overflow(@style.Overflow::Hidden)
  let attrs = @html.Attrs::build().on_double(
    "magnify",
    @cmd.Emit(fn(d : Double) { emit(Pinch(d)) }),
  )
  @html.body(id="root", style=body_style, attrs=attrs, [screen])
}

///|
fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::dark(),
    bg: @demos.style_rgb(0x121013),
    fg: Color::rgb(255, 255, 255),
    font_size: 16.0,
    line_height: 1.2,
  }
}

///|
fn morning_app() -> @ui.App {
  @ui.elmish(
    model=initial_model(),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

// ---- storyboard ----------------------------------------------------------------

///|
fn vtick(ms : Int) -> Unit {
  let _ = @ui.tick(ms)
}

///|
fn tick_frames(count : Int, ms : Int) -> Unit {
  for _i = 0; _i < count; _i = _i + 1 {
    vtick(ms)
  }
}

///|
fn story(s : @demos.Story) -> Unit {
  let _ = s.shot("start")
  vtick(300)
  let _ = s.hover_at(5.0, 5.0)
  // fold: idle then space, numbered from 0001 like upstream
  for n = 0; n < 12; n = n + 1 {
    if n == 1 {
      let _ = s.key("space")
    }
    let _ = s.shot("fold-" + @demos.pad_left((n + 1).to_string(), 4, ch='0'))
    vtick(85)
  }
  vtick(250)
  // open back to the page
  let _ = s.key("Escape")
  for n = 0; n < 8; n = n + 1 {
    let _ = s.shot("open-" + @demos.pad_left((n + 1).to_string(), 4, ch='0'))
    vtick(125)
  }
  vtick(50)
  // fingers closing a little (3 events to ~0.26), then on letting go folds to 1
  let _ = s.magnify(195.0, 420.0, -0.037)
  let _ = s.shot("pinch-0001")
  vtick(16)
  let _ = s.magnify(195.0, 420.0, -0.037)
  let _ = s.shot("pinch-0002")
  vtick(16)
  let _ = s.magnify(195.0, 420.0, -0.037)
  let _ = s.shot("pinch-0003")
  tick_frames(8, 16)
  tick_frames(4, 40)
  let _ = s.shot("pinch-0004")
  tick_frames(5, 40)
  let _ = s.shot("pinch-0005")
  tick_frames(5, 40)
  let _ = s.shot("pinch-0006")
  tick_frames(8, 50)
  let _ = s.shot("pinch-0007")
  // spreading them (+0.04 x 3 from 1 to ~0.73) opens it again on letting go
  let _ = s.magnify(195.0, 420.0, 0.04)
  let _ = s.shot("spread-0001")
  vtick(16)
  let _ = s.magnify(195.0, 420.0, 0.04)
  let _ = s.shot("spread-0002")
  vtick(16)
  let _ = s.magnify(195.0, 420.0, 0.04)
  let _ = s.shot("spread-0003")
  tick_frames(8, 16)
  tick_frames(4, 40)
  let _ = s.shot("spread-0004")
  tick_frames(5, 40)
  let _ = s.shot("spread-0005")
  tick_frames(5, 40)
  let _ = s.shot("spread-0006")
  tick_frames(8, 50)
  let _ = s.shot("spread-0007")
}

///|
fn main {
  @demos.run_app(
    morning_app(),
    title="BUI · Morning",
    width=390,
    height=844,
    theme=demo_theme(),
    story=story,
  )
}
