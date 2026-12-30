// Orbit Messenger: a Y2K-futurism chat client on a liquid-chrome GPU shader
// world (`CHROME`), aqua-plastic glass window, glossy chrome orb avatars,
// iridescent bubble buttons and pill tabs. Chat with canned buddy replies,
// BUZZ!, downloadable file discs and a mood fader Dial retinting the world.
// Port of upstream demos/src/bin/y2k.rs to typed `Style` (no CSS strings).

using @ui {type Html}
using @style {type Style, type Color, type Edge, type Dim, type Transform}

///|
const DESIGN_W : Double = 1280.0
const DESIGN_H : Double = 800.0

/// Seconds a download takes (the CSS fill runs this long too).
const DOWNLOAD : Double = 1.6

/// Seconds a buddy types before answering.
const TYPING : Double = 1.3

///|
priv struct Buddy {
  name : String
  line : String
  light : Color
  deep : Color
  online : Bool
  replies : Array[String]
}

///|
fn buddies() -> Array[Buddy] {
  [
    {
      name: "xX_starla_Xx",
      line: "♫ dancing in the matrix",
      light: rgb(0xffd1f0),
      deep: rgb(0xff4fb8),
      online: true,
      replies: [
        "omg yes!!! ✦",
        "brb changing my away msg",
        "that is SO 3000",
        "lol ur a genius",
      ],
    },
    {
      name: "neo.kid",
      line: "brb saving the world",
      light: rgb(0xc9f1ff),
      deep: rgb(0x1b7fe8),
      online: true,
      replies: [
        "copy that.",
        "the server room is glowing again",
        "send the file when u can",
        "ok ok one sec",
      ],
    },
    {
      name: "cyb3rangel",
      line: "~*~ away ~*~",
      light: rgb(0xe7dcff),
      deep: rgb(0x7b5cff),
      online: true,
      replies: ["*floats in*", "wings recharging…", "u up?", "i saw a comet today"],
    },
    {
      name: "dj_mercury",
      line: "now playing: chrome heart",
      light: rgb(0xd4fff3),
      deep: rgb(0x16b392),
      online: true,
      replies: ["drop the bass", "new mix at midnight", "turn it UP", "that loop slaps"],
    },
    {
      name: "lil.pixel",
      line: "offline since 11:42 pm",
      light: rgb(0xf2ffc9),
      deep: rgb(0x8ccf1e),
      online: false,
      replies: [
        "(auto) i'm away, leave a msg!",
        "(auto) back soon",
        "(auto) zzz",
        "(auto) offline",
      ],
    },
    {
      name: "orbit.bot",
      line: "your friendly orbit bot",
      light: rgb(0xfff3c9),
      deep: rgb(0xff9f1a),
      online: true,
      replies: [
        "beep! message received.",
        "orbit stable at 99.9%",
        "did you know? chrome is a mood.",
        "boop.",
      ],
    },
  ]
}

///|
fn files_data() -> Array[(String, String)] {
  [
    ("summer_mix_2000.mp3", "4.2 MB"),
    ("rave_pics.zip", "18.6 MB"),
    ("chrome_heart.wav", "31.0 MB"),
    ("skin_aqua_v2.skn", "860 KB"),
    ("away_msgs.txt", "2 KB"),
    ("comet.avi", "64.3 MB"),
  ]
}

///|
fn states_data() -> Array[(String, Int)] {
  [("ONLINE", 0x16c07a), ("AWAY", 0xffb21a), ("INVISIBLE", 0x9aa6c2)]
}

///|
#derive(Eq)
priv enum Tab {
  Chat
  Files
  Status
}

///|
fn tabs_data() -> Array[(Tab, String)] {
  [(Tab::Chat, "CHAT"), (Tab::Files, "FILES"), (Tab::Status, "STATUS")]
}

///|
fn tab_index(t : Tab) -> Int {
  match t {
    Chat => 0
    Files => 1
    Status => 2
  }
}

///|
#derive(Eq)
priv struct ChatMsg {
  id : Int
  from_me : Bool
  buzz : Bool
  text : String
}

///|
#derive(Eq)
priv struct Model {
  tab : Tab
  sel : Int
  chats : Array[Array[ChatMsg]]
  unread : Array[Int]
  said : Array[Int]
  typing : (Int, Double)?
  draft : String
  msg_n : Int
  bursts : Int
  buzzes : Int
  sent_at : Double
  buzzed_at : Double
  downloads : Array[Double?]
  mood : @demos.Dial
  status : Int
  pointer : (Double, Double)?
  now_s : Double
  vp_w : Double
  vp_h : Double
}

///|
priv enum Msg {
  Frame
  Resized(Double, Double)
  MouseMoved(Double, Double)
  MouseLeft
  PickBuddy(Int)
  SetTab(Tab)
  DraftTyped(String)
  DraftCommit(String)
  SendClicked
  BuzzClicked
  DownloadFile(Int)
  MoodDial(@demos.Dial)
  SetStatus(Int)
}

///|
fn initial_model() -> Model {
  let now = @demos.now()
  let chats : Array[Array[ChatMsg]] = [[], [], [], [], [], []]
  let m : Model = {
    tab: Tab::Chat,
    sel: 0,
    chats,
    unread: [0, 0, 0, 0, 0, 0],
    said: [0, 0, 0, 0, 0, 0],
    typing: None,
    draft: "",
    msg_n: 0,
    bursts: 0,
    buzzes: 0,
    sent_at: 0.0,
    buzzed_at: 0.0,
    downloads: [None, None, None, None, None, None],
    mood: @demos.Dial::new(0.3),
    status: 0,
    pointer: None,
    now_s: now,
    vp_w: DESIGN_W,
    vp_h: DESIGN_H,
  }
  let mut cur = m
  let seed = [
    (0, false, "heyyy ✦ r u online??"),
    (0, true, "always. the chrome never sleeps"),
    (0, false, "ok but have u seen the new aqua skin"),
    (1, false, "the server room is glowing again"),
    (1, false, "u there?"),
    (3, false, "new mix at midnight, be there"),
  ]
  for s in seed {
    cur = push_chat(cur, s.0, s.1, false, s.2)
  }
  { ..cur, unread: [0, 2, 0, 1, 0, 0] }
}

///|
fn push_chat(
  m : Model,
  buddy : Int,
  from_me : Bool,
  buzz : Bool,
  text : String
) -> Model {
  let msg_n = m.msg_n + 1
  let chats = m.chats.copy()
  let log = chats[buddy].copy()
  log.push({ id: msg_n, from_me, buzz, text })
  if log.length() > 7 {
    let _ = log.remove(0)
  }
  chats[buddy] = log
  let unread = m.unread.copy()
  if buddy != m.sel || m.tab != Tab::Chat {
    unread[buddy] = unread[buddy] + 1
  }
  { ..m, msg_n, chats, unread }
}

///|
fn send_draft(m : Model, now : Double) -> (Model, Bool) {
  let text = m.draft.trim().to_owned()
  if text.length() == 0 {
    return (m, false)
  }
  let cleared = { ..m, draft: "" }
  let pushed = push_chat(cleared, m.sel, true, false, text)
  (
    {
      ..pushed,
      bursts: m.bursts + 1,
      sent_at: now,
      typing: Some((m.sel, now)),
    },
    true,
  )
}

///|
fn buzz_now(m : Model, now : Double) -> Model {
  let pushed = push_chat(m, m.sel, true, true, "✦ BUZZ! ✦")
  {
    ..pushed,
    buzzes: m.buzzes + 1,
    bursts: m.bursts + 1,
    buzzed_at: now,
    typing: Some((m.sel, now)),
  }
}

///|
fn pick_buddy(m : Model, i : Int) -> Model {
  let unread = m.unread.copy()
  unread[i] = 0
  { ..m, sel: i, unread, tab: Tab::Chat }
}

///|
fn set_tab(m : Model, tab : Tab) -> Model {
  let unread = m.unread.copy()
  if tab == Tab::Chat {
    unread[m.sel] = 0
  }
  { ..m, tab, unread }
}

///|
fn tick_orbit(m : Model, now : Double) -> Model {
  let m1 = { ..m, now_s: now }
  match m.typing {
    Some((b, since)) =>
      if now - since > TYPING {
        let k = m.said[b]
        let said = m.said.copy()
        said[b] = (k + 1) % 4
        let reply = buddies()[b].replies[k]
        let m2 = { ..m1, typing: None, said }
        push_chat(m2, b, false, false, reply)
      } else {
        m1
      }
    None => m1
  }
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => (tick_orbit(m, @demos.now()), @cmd.none)
    Resized(w, h) => ({ ..m, vp_w: w, vp_h: h }, @cmd.none)
    MouseMoved(x, y) => ({ ..m, pointer: Some((x, y)) }, @cmd.none)
    MouseLeft => ({ ..m, pointer: None }, @cmd.none)
    PickBuddy(i) => (pick_buddy(m, i), @cmd.none)
    SetTab(t) => (set_tab(m, t), @cmd.none)
    DraftTyped(s) => ({ ..m, draft: s }, @cmd.none)
    DraftCommit(s) => {
      let (m2, _) = send_draft({ ..m, draft: s }, @demos.now())
      (m2, @cmd.none)
    }
    SendClicked => {
      let (m2, _) = send_draft(m, @demos.now())
      (m2, @cmd.none)
    }
    BuzzClicked => (buzz_now(m, @demos.now()), @cmd.none)
    DownloadFile(k) =>
      if m.downloads[k] is None {
        let downloads = m.downloads.copy()
        downloads[k] = Some(@demos.now())
        ({ ..m, downloads }, @cmd.none)
      } else {
        (m, @cmd.none)
      }
    MoodDial(nd) => ({ ..m, mood: nd }, @cmd.none)
    SetStatus(k) => ({ ..m, status: k }, @cmd.none)
  }
}

///|
fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_resize(@cmd.Emit(fn(vp : @common.Viewport) {
      emit(Resized(vp.width, vp.height))
    })),
  ])
}

// ---- pure uniforms, colours and layout fit ----------------------------------

///|
/// U[0] = time, U[1] = mood 0..1, U[2..3] = pointer uv (top-down; < 0: none),
/// U[4] = seconds since last buzz (< 0: none), U[5] = seconds since last send.
fn chrome_floats(
  t : Double,
  mood : Double,
  pointer : (Double, Double)?,
  buzzed_at : Double,
  sent_at : Double,
  bounds : (Double, Double, Double, Double)
) -> Array[Double] {
  let (u, v) = match pointer {
    Some((x, y)) => {
      let (uu, vv) = @demos.uv_in(bounds, x, y)
      (uu, 1.0 - vv)
    }
    None => (-1.0, -1.0)
  }
  let age = fn(at : Double) -> Double { if at > 0.0 { t - at } else { -1.0 } }
  [t, mood, u, v, age(buzzed_at), age(sent_at)]
}

///|
fn mood_rgb(t : Double) -> (Int, Int, Int) {
  let c = fn(o : Double) -> Int {
    let v = (0.5 + 0.5 * @math.cos(2.0 * @math.PI * (t * 0.8 + 0.55 + o))) * 255.0
    @demos.round_int(v)
  }
  (c(0.0), c(0.33), c(0.67))
}

///|
fn mood_color(t : Double) -> Color {
  let (r, g, b) = mood_rgb(t)
  Color::rgb(r, g, b)
}

///|
/// Upstream `Fit::new` for a `DESIGN_W x DESIGN_H` design canvas: returns
/// `(scale, stage_left_px, stage_top_px)` in window pixels.
fn fit_metrics(vp_w : Double, vp_h : Double) -> (Double, Double, Double) {
  let sx = vp_w / DESIGN_W
  let sy = vp_h / DESIGN_H
  let raw = if sx < sy { sx } else { sy }
  let scale = if raw < 0.1 { 0.1 } else { raw }
  let ox = ((vp_w / scale - DESIGN_W) / 2.0) * scale
  let oy = ((vp_h / scale - DESIGN_H) / 2.0) * scale
  (scale, ox, oy)
}

// ---- small typed helpers ----------------------------------------------------

///|
fn rgb(hex_int : Int) -> Color {
  @demos.style_rgb(hex_int)
}

///|
fn rgba(r : Int, g : Int, b : Int, a : Double) -> Color {
  Color::rgba(r, g, b, a)
}

///|
fn lin(angle : Double, stops : Array[(Double, Color)]) -> @style.Paint {
  @style.Paint::LinearGradient(
    angle,
    stops.map(fn(s) -> @style.GradientStop { { offset: s.0, color: s.1 } }),
  )
}

///|
fn sh(x : Double, y : Double, blur : Double, color : Color, inset? : Bool) -> @style.Shadow {
  @style.Shadow::new(x=x, y=y, blur=blur, color=color, inset=inset.unwrap_or(false))
}

///|
fn upright(s : Style) -> Style {
  { ..s, italic: Some(false) }
}

///|
fn tx(x : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateX(Dim::px(x))])
}

///|
fn ty(y : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::TranslateY(Dim::px(y))])
}

///|
fn sc2(s : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::Scale(s, s)])
}

///|
fn scx(s : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::ScaleX(s)])
}

///|
fn text_w(s : String, size : Double, bold : Bool, spacing : Double) -> Double {
  let flags = if bold { @kit.FONT_BOLD } else { 0 }
  let base = @kit.text_measure(s, size=size, flags=flags)
  let n = s.to_array().length()
  let extra = if n > 1 { spacing * (n - 1).to_double() } else { 0.0 }
  base + extra
}

// ---- keyframes (11 upstream @keyframes) -------------------------------------

///|
fn appin_xf(dy : Double, s : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateY(Dim::px(dy)),
    @style.TransformFunc::Scale(s, s),
  ])
}

///|
fn star_xf(s : Double, deg : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::Scale(s, s),
    @style.TransformFunc::Rotate(deg),
  ])
}

///|
fn fly_xf(x : Double, s : Double, deg : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateX(Dim::px(x)),
    @style.TransformFunc::Scale(s, s),
    @style.TransformFunc::Rotate(deg),
  ])
}

///|
fn shake_xf(dx : Double, deg : Double) -> Transform {
  Transform::from_funcs([
    @style.TransformFunc::TranslateX(Dim::px(dx)),
    @style.TransformFunc::Rotate(deg),
  ])
}

///|
fn rot_xf(deg : Double) -> Transform {
  Transform::from_funcs([@style.TransformFunc::Rotate(deg)])
}

///|
fn kf_appin() -> @style.Keyframes {
  @style.Keyframes::new("appin", [
    (0.0, Style::new().opacity(0.0).transform(appin_xf(24.0, 0.98))),
    (1.0, Style::new().opacity(1.0).transform(appin_xf(0.0, 1.0))),
  ])
}

///|
fn kf_rowin() -> @style.Keyframes {
  @style.Keyframes::new("rowin", [
    (0.0, Style::new().opacity(0.0).transform(tx(-16.0))),
    (1.0, Style::new().opacity(1.0).transform(tx(0.0))),
  ])
}

///|
fn kf_pop(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().opacity(0.0).transform(sc2(0.6))),
    (1.0, Style::new().opacity(1.0).transform(sc2(1.0))),
  ])
}

///|
fn kf_twinkle() -> @style.Keyframes {
  let f = fn(op : Double, s : Double, deg : Double) -> Style {
    Style::new().opacity(op).transform(star_xf(s, deg))
  }
  @style.Keyframes::new("twinkle", [
    (0.0, f(0.25, 0.6, 0.0)),
    (0.5, f(1.0, 1.0, 45.0)),
    (1.0, f(0.25, 0.6, 0.0)),
  ])
}

///|
fn kf_fly() -> @style.Keyframes {
  @style.Keyframes::new("fly", [
    (0.0, Style::new().opacity(1.0).transform(fly_xf(0.0, 0.4, 0.0))),
    (1.0, Style::new().opacity(0.0).transform(fly_xf(78.0, 1.1, 90.0))),
  ])
}

///|
fn kf_shake(name : String) -> @style.Keyframes {
  @style.Keyframes::new(name, [
    (0.0, Style::new().transform(shake_xf(0.0, 0.0))),
    (0.15, Style::new().transform(shake_xf(-14.0, -1.0))),
    (0.3, Style::new().transform(shake_xf(12.0, 1.0))),
    (0.45, Style::new().transform(shake_xf(-9.0, 0.0))),
    (0.6, Style::new().transform(shake_xf(7.0, 0.0))),
    (0.75, Style::new().transform(shake_xf(-4.0, 0.0))),
    (1.0, Style::new().transform(shake_xf(0.0, 0.0))),
  ])
}

///|
fn kf_bob() -> @style.Keyframes {
  @style.Keyframes::new("bob", [
    (0.0, Style::new().opacity(0.5).transform(ty(0.0))),
    (0.5, Style::new().opacity(1.0).transform(ty(-5.0))),
    (1.0, Style::new().opacity(0.5).transform(ty(0.0))),
  ])
}

///|
fn kf_fill() -> @style.Keyframes {
  @style.Keyframes::new("fill", [
    (0.0, Style::new().transform(scx(0.0))),
    (1.0, Style::new().transform(scx(1.0))),
  ])
}

///|
fn kf_breathe() -> @style.Keyframes {
  @style.Keyframes::new("breathe", [
    (0.0, Style::new().opacity(0.5).transform(sc2(1.0))),
    (0.5, Style::new().opacity(1.0).transform(sc2(1.04))),
    (1.0, Style::new().opacity(0.5).transform(sc2(1.0))),
  ])
}

///|
fn kf_spin() -> @style.Keyframes {
  @style.Keyframes::new("spin", [
    (0.0, Style::new().transform(rot_xf(0.0))),
    (1.0, Style::new().transform(rot_xf(360.0))),
  ])
}

///|
fn mk_anim(
  kf : @style.Keyframes,
  ms : Int,
  ease : @style.Easing,
  fill : @style.FillMode,
  delay? : Int,
  iters? : Double
) -> @style.Animation {
  @style.Animation::new(
    kf,
    ms,
    easing=ease,
    delay_ms=delay.unwrap_or(0),
    iterations=iters.unwrap_or(1.0),
    direction=@style.AnimDirection::Normal,
    fill_mode=fill,
  )
}

// ---- styles: translated from upstream `const CSS` (84 selector blocks, 11 keyframes)

///|
fn body_style() -> Style {
  Style::new()
    .relative()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .margin(Edge::all(0.0))
    .overflow(@style.Overflow::Hidden)
    .bg(rgb(0xcfe0ff))
    .color(rgb(0x11214f))
    .font_size(14.0)
    .line_height(1.35)
}

///|
fn world_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
}

///|
fn stage_style(vp_w : Double, vp_h : Double) -> Style {
  let (scale, ox, oy) = fit_metrics(vp_w, vp_h)
  let base = Style::new()
    .absolute()
    .left(ox)
    .top(oy)
    .width(DESIGN_W)
    .height(DESIGN_H)
  if (scale - 1.0).abs() < 0.000001 {
    base
  } else {
    base
      .transform_origin(@style.Origin::top_left())
      .transform(Transform::scale(scale))
  }
}

///|
fn star_clip() -> @style.ClipPath {
  @style.ClipPath::polygon([
    (50.0, 0.0),
    (60.0, 40.0),
    (100.0, 50.0),
    (60.0, 60.0),
    (50.0, 100.0),
    (40.0, 60.0),
    (0.0, 50.0),
    (40.0, 40.0),
  ])
}

///|
fn bg_star_style(x : Double, y : Double, s : Double, delay : Int) -> Style {
  Style::new()
    .absolute()
    .left(x)
    .top(y)
    .width(26.0 * s)
    .height(26.0 * s)
    .bg(Color::white())
    .clip_path(star_clip())
    .pointer_events(false)
    .animation(
      mk_anim(
        kf_twinkle(),
        2400,
        @style.Easing::EaseInOut,
        @style.FillMode::None,
        delay=delay,
        iters=-1.0,
      ),
    )
}

///|
fn app_stops() -> Array[(Double, Color)] {
  [
    (0.0, rgba(232, 246, 255, 0.62)),
    (0.55, rgba(160, 210, 255, 0.42)),
    (1.0, rgba(130, 180, 255, 0.5)),
  ]
}

///|
/// `.app` shell: aqua glass gradient lives on the cached canvas child and the
/// 1px border + inset highlights on `app_rim_style` (drawn above the canvas,
/// below content). Full-window software `backdrop-filter` blur is omitted
/// (naive kernel over ~1M px costs seconds per frame and changes nothing over a
/// flat fallback colour); see parity notes.
fn app_style(buzzes : Int) -> Style {
  let base = Style::new()
    .absolute()
    .left(100.0)
    .top(64.0)
    .width(1080.0)
    .height(672.0)
    .radius(36.0)
    .shadows([sh(0.0, 40.0, 90.0, rgba(30, 50, 140, 0.35))])
  if buzzes == 0 {
    base.animation(
      mk_anim(
        kf_appin(),
        600,
        @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
        @style.FillMode::Backwards,
      ),
    )
  } else {
    let name = if buzzes % 2 == 1 { "shake" } else { "shake2" }
    base.animation(
      mk_anim(
        kf_shake(name),
        520,
        @style.Easing::CubicBezier(0.36, 0.07, 0.19, 0.97),
        @style.FillMode::None,
      ),
    )
  }
}

///|
fn app_rim_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(1080.0)
    .height(672.0)
    .radius(36.0)
    .pointer_events(false)
    .border(
      @style.Border::new(1.0, rgba(255, 255, 255, 0.8)).radius(36.0),
    )
    .shadows([
      sh(0.0, 2.0, 0.0, rgba(255, 255, 255, 0.9), inset=true),
      sh(0.0, -8.0, 30.0, rgba(120, 180, 255, 0.35), inset=true),
    ])
}

///|
fn gloss_style() -> Style {
  Style::new()
    .absolute()
    .left(14.0)
    .top(8.0)
    .width(1052.0)
    .height(54.0)
    .radius(30.0)
    .pointer_events(false)
    .bg_paint(
      lin(180.0, [
        (0.0, rgba(255, 255, 255, 0.85)),
        (1.0, rgba(255, 255, 255, 0.0)),
      ]),
    )
}

// -- title bar --

///|
fn top_style() -> Style {
  Style::new()
    .absolute()
    .left(28.0)
    .top(16.0)
    .width(1024.0)
    .height(56.0)
    .flex_row()
    .align(@style.Align::Center)
}

///|
fn lights_style() -> Style {
  Style::new().flex_row().gap(10.0).width(260.0).shrink(0.0).align(@style.Align::Center)
}

///|
fn orb_base_style(w : Double) -> Style {
  Style::new().relative().width(w).height(w).shrink(0.0).radius(w / 2.0)
}

///|
fn orb_style(light : Color, deep : Color, w : Double, extra : Style) -> Style {
  let min_dim = w
  let rad = @math.hypot(0.65 * w, 0.70 * w)
  let r_pct = rad * 200.0 / min_dim
  orb_base_style(w)
    .bg_paint(
      @style.Paint::RadialGradient(35.0, 30.0, r_pct, [
        { offset: 0.0, color: light },
        { offset: 0.75, color: deep },
        { offset: 1.0, color: deep },
      ]),
    )
    .merge(extra)
}

///|
fn shine_style(w : Double) -> Style {
  Style::new()
    .absolute()
    .left(0.2 * w)
    .top(0.08 * w)
    .width(0.6 * w)
    .height(0.38 * w)
    .radius(0.19 * w)
    .pointer_events(false)
    .bg_paint(
      lin(180.0, [
        (0.0, rgba(255, 255, 255, 0.95)),
        (1.0, rgba(255, 255, 255, 0.05)),
      ]),
    )
}

///|
fn light_orb_style(light : Int, deep : Int) -> Style {
  orb_style(rgb(light), rgb(deep), 20.0, Style::new().shadows([
    sh(0.0, 2.0, 4.0, rgba(0, 0, 40, 0.35)),
    sh(0.0, -2.0, 4.0, rgba(0, 0, 0, 0.25), inset=true),
  ]))
}

///|
fn logo_style() -> Style {
  Style::new()
    .relative()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .height(56.0)
}

///|
fn logo_layer_style(dy : Double, col : Color) -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(dy)
    .width(464.0)
    .height(56.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_size(30.0)
    .font_weight(900.0)
    .italic()
    .letter_spacing(-1.0)
    .line_height(1.0)
    .color(col)
    .pointer_events(false)
}

///|
fn tabs_style() -> Style {
  Style::new()
    .relative()
    .width(300.0)
    .height(40.0)
    .shrink(0.0)
    .radius(20.0)
    .flex_row()
    .bg_paint(
      lin(180.0, [
        (0.0, rgba(20, 60, 140, 0.28)),
        (1.0, rgba(255, 255, 255, 0.35)),
      ]),
    )
    .shadows([
      sh(0.0, 2.0, 6.0, rgba(10, 30, 90, 0.35), inset=true),
      sh(0.0, 1.0, 0.0, rgba(255, 255, 255, 0.9)),
    ])
}

///|
fn pill_style(tab : Tab) -> Style {
  let idx = tab_index(tab).to_double()
  Style::new()
    .absolute()
    .top(4.0)
    .left(4.0)
    .width(96.0)
    .height(32.0)
    .radius(16.0)
    .pointer_events(false)
    .bg_paint(
      lin(180.0, [
        (0.0, Color::white()),
        (0.45, rgb(0xbfe8ff)),
        (0.55, rgb(0x5cc2ff)),
        (1.0, rgb(0x9fe4ff)),
      ]),
    )
    .shadows([
      sh(0.0, 2.0, 6.0, rgba(0, 40, 140, 0.4)),
      sh(0.0, 1.0, 0.0, Color::white(), inset=true),
    ])
    .transform(tx(100.0 * idx))
    .transition([
      @style.Transition::new(
        "transform",
        280,
        easing=@style.Easing::CubicBezier(0.34, 1.4, 0.64, 1.0),
      ),
    ])
}

///|
fn tab_style(on : Bool) -> Style {
  Style::new()
    .relative()
    .width(100.0)
    .height(40.0)
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_size(13.0)
    .font_weight(700.0)
    .letter_spacing(1.5)
    .color(if on { rgb(0x062063) } else { rgb(0x1d3a7a) })
    .transition([@style.Transition::new("color", 160)])
}

// -- the buddy list --

///|
fn side_stops() -> Array[(Double, Color)] {
  [(0.0, rgba(255, 255, 255, 0.55)), (1.0, rgba(220, 238, 255, 0.3))]
}

///|
fn side_style() -> Style {
  Style::new()
    .absolute()
    .left(24.0)
    .top(88.0)
    .width(262.0)
    .height(560.0)
    .radius(26.0)
    .padding(Edge::trbl(14.0, 10.0, 14.0, 10.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .shadows([sh(0.0, 8.0, 24.0, rgba(30, 60, 150, 0.15))])
}

///|
fn side_rim_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(262.0)
    .height(560.0)
    .radius(26.0)
    .pointer_events(false)
    .shadows([sh(0.0, 1.0, 0.0, Color::white(), inset=true)])
}

///|
fn side_h3_style() -> Style {
  Style::new()
    .margin(Edge::trbl(0.0, 8.0, 10.0, 8.0))
    .font_size(12.0)
    .font_weight(700.0)
    .letter_spacing(2.0)
    .color(rgb(0x3c5a9c))
    .line_height(1.25)
}

///|
fn buddy_style(k : Int, on : Bool) -> Style {
  let base = Style::new()
    .relative()
    .flex_row()
    .align(@style.Align::Center)
    .gap(12.0)
    .width(242.0)
    .height(60.0)
    .shrink(0.0)
    .padding(Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .radius(18.0)
    .transition([
      @style.Transition::every(
        160,
        easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
      ),
    ])
    .active(Style::new().transform(sc2(0.96)))
    .animation(
      mk_anim(
        kf_rowin(),
        360,
        @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
        @style.FillMode::Backwards,
        delay=260 + k * 40,
      ),
    )
  let with_hover = if on {
    base.hover(Style::new().transform(ty(-2.0)))
  } else {
    base.hover(
      Style::new().bg(rgba(255, 255, 255, 0.45)).transform(ty(-2.0)),
    )
  }
  if on {
    with_hover
      .bg_paint(
        lin(180.0, [
          (0.0, rgba(255, 255, 255, 0.95)),
          (1.0, rgba(170, 225, 255, 0.85)),
        ]),
      )
      .shadows([
        sh(0.0, 6.0, 16.0, rgba(30, 90, 200, 0.25)),
        sh(0.0, 1.0, 0.0, Color::white(), inset=true),
      ])
  } else {
    with_hover
  }
}

///|
fn av_shadow_style() -> Style {
  Style::new().shadows([
    sh(0.0, 3.0, 8.0, rgba(10, 30, 90, 0.35)),
    sh(0.0, -3.0, 6.0, rgba(0, 0, 40, 0.3), inset=true),
  ])
}

///|
fn dot_style(online : Bool) -> Style {
  Style::new()
    .absolute()
    .left(30.0)
    .top(30.0)
    .width(12.0)
    .height(12.0)
    .radius(6.0)
    .box_sizing(@style.BoxSizing::BorderBox)
    .bg(if online { rgb(0x16c07a) } else { rgb(0x9aa6c2) })
    .border(@style.Border::new(2.0, Color::white()).radius(6.0))
    .pointer_events(false)
}

///|
fn who_style() -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
    .pointer_events(false)
}

///|
fn who_name_style() -> Style {
  Style::new()
    .block()
    .font_size(14.0)
    .bold()
    .color(rgb(0x0d1f4f))
    .line_height(1.25)
    .white_space(@style.WhiteSpace::NoWrap)
    .pointer_events(false)
    .margin(Edge::all(0.0))
}

///|
fn who_line_style() -> Style {
  upright(
    Style::new()
      .block()
      .font_size(11.0)
      .color(rgb(0x4f68a3))
      .line_height(1.3)
      .white_space(@style.WhiteSpace::NoWrap)
      .overflow(@style.Overflow::Hidden)
      .pointer_events(false)
      .margin(Edge::all(0.0)),
  )
}

///|
fn badge_style(unread : Int) -> Style {
  Style::new()
    .relative()
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .min_width(22.0)
    .height(22.0)
    .shrink(0.0)
    .radius(11.0)
    .color(Color::white())
    .font_size(11.0)
    .font_weight(700.0)
    .box_sizing(@style.BoxSizing::BorderBox)
    .bg_paint(
      lin(135.0, [
        (0.0, rgb(0xff7ad9)),
        (0.5, rgb(0x8a7bff)),
        (1.0, rgb(0x4fe3ff)),
      ]),
    )
    .shadows([
      sh(0.0, 2.0, 6.0, rgba(120, 40, 200, 0.4)),
      sh(0.0, 1.0, 0.0, rgba(255, 255, 255, 0.7), inset=true),
    ])
    .animation(
      mk_anim(
        kf_pop("pop-" + unread.to_string()),
        300,
        @style.Easing::CubicBezier(0.34, 1.56, 0.64, 1.0),
        @style.FillMode::Backwards,
      ),
    )
}

// -- the main pane --

///|
fn main_stops() -> Array[(Double, Color)] {
  [(0.0, rgba(255, 255, 255, 0.5)), (1.0, rgba(235, 245, 255, 0.35))]
}

///|
fn main_pane_style() -> Style {
  Style::new()
    .absolute()
    .left(302.0)
    .top(88.0)
    .width(754.0)
    .height(560.0)
    .radius(26.0)
    .shadows([sh(0.0, 8.0, 24.0, rgba(30, 60, 150, 0.15))])
    .overflow(@style.Overflow::Hidden)
}

///|
fn main_rim_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(754.0)
    .height(560.0)
    .radius(26.0)
    .pointer_events(false)
    .shadows([sh(0.0, 1.0, 0.0, Color::white(), inset=true)])
}

///|
fn head_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(754.0)
    .height(66.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(14.0)
    .padding(Edge::trbl(0.0, 22.0, 0.0, 22.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .border({
      width: Edge::trbl(0.0, 0.0, 1.0, 0.0),
      color: rgba(255, 255, 255, 0.7),
      radius: 0.0,
    })
}

///|
fn head_b_style() -> Style {
  Style::new()
    .block()
    .font_size(17.0)
    .bold()
    .line_height(1.2)
    .color(rgb(0x11214f))
    .margin(Edge::all(0.0))
}

///|
fn head_i_style() -> Style {
  upright(
    Style::new()
      .block()
      .font_size(12.0)
      .color(rgb(0x4f68a3))
      .line_height(1.3)
      .margin(Edge::all(0.0)),
  )
}

///|
fn typing_dots_style() -> Style {
  Style::new().flex_row().gap(4.0).align(@style.Align::Center).margin(Edge::all(0.0))
}

///|
fn typing_dot_style(delay : Int) -> Style {
  Style::new()
    .width(6.0)
    .height(6.0)
    .radius(3.0)
    .shrink(0.0)
    .bg(rgb(0x4f8bff))
    .animation(
      mk_anim(
        kf_bob(),
        900,
        @style.Easing::EaseInOut,
        @style.FillMode::None,
        delay=delay,
        iters=-1.0,
      ),
    )
}

///|
fn log_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(66.0)
    .width(754.0)
    .height(412.0)
    .padding(Edge::trbl(16.0, 22.0, 16.0, 22.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .flex_col()
    .justify(@style.Justify::End)
    .gap(10.0)
    .overflow(@style.Overflow::Hidden)
}

///|
fn msg_style(item : ChatMsg) -> Style {
  let base = Style::new()
    .padding(Edge::trbl(10.0, 16.0, 10.0, 16.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .radius(20.0)
    .font_size(15.0)
    .line_height(1.35)
    .margin(Edge::all(0.0))
  let base = { ..base, max_width: Some(Dim::pct(62.0)) }
  let anim_st = base.animation(
    mk_anim(
      kf_pop("pop"),
      280,
      @style.Easing::CubicBezier(0.34, 1.56, 0.64, 1.0),
      @style.FillMode::Backwards,
    ),
  )
  if item.buzz {
    anim_st
      .align_self(@style.AlignSelf::Center)
      .font_weight(700.0)
      .letter_spacing(3.0)
      .color(rgb(0xff4fb8))
      .font_size(13.0)
  } else if item.from_me {
    anim_st
      .align_self(@style.AlignSelf::End)
      .corner_radius(20.0, 20.0, 6.0, 20.0)
      .color(Color::white())
      .bg_paint(
        lin(135.0, [
          (0.0, rgb(0x7fdcff)),
          (0.45, rgb(0x8a8bff)),
          (1.0, rgb(0xff8be0)),
        ]),
      )
      .shadows([
        sh(0.0, 4.0, 14.0, rgba(120, 60, 220, 0.3)),
        sh(0.0, 1.0, 0.0, rgba(255, 255, 255, 0.7), inset=true),
      ])
  } else {
    anim_st
      .align_self(@style.AlignSelf::Start)
      .corner_radius(20.0, 20.0, 20.0, 6.0)
      .color(rgb(0x0e2458))
      .bg_paint(
        lin(180.0, [(0.0, Color::white()), (1.0, rgb(0xd6efff))]),
      )
      .shadows([
        sh(0.0, 3.0, 10.0, rgba(30, 80, 180, 0.18)),
        sh(0.0, 1.0, 0.0, Color::white(), inset=true),
      ])
  }
}

// -- the compose bar --

///|
fn compose_style() -> Style {
  Style::new()
    .absolute()
    .left(18.0)
    .top(492.0)
    .width(718.0)
    .height(52.0)
    .flex_row()
    .gap(10.0)
    .align(@style.Align::Center)
}

///|
fn field_style() -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .height(46.0)
    .min_width(0.0)
    .radius(23.0)
    .padding(Edge::trbl(6.0, 18.0, 6.0, 18.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .border(@style.Border::new(1.0, rgba(255, 255, 255, 0.9)).radius(23.0))
    .bg_paint(
      lin(180.0, [
        (0.0, rgba(220, 235, 255, 0.9)),
        (1.0, Color::white()),
      ]),
    )
    .shadows([
      sh(0.0, 2.0, 5.0, rgba(20, 50, 140, 0.25), inset=true),
    ])
}

///|
fn raw_input_style() -> Style {
  Style::new()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .min_width(0.0)
    .min_height(0.0)
    .margin(Edge::all(0.0))
    .padding(Edge::all(0.0))
    .border({
      width: Edge::all(0.0),
      color: Color::transparent(),
      radius: 0.0,
    })
    .bg(Color::transparent())
    .font_size(15.0)
    .color(rgb(0x0e2458))
}

///|
fn bubble_style(label : String, pink : Bool, send : Bool) -> Style {
  let h = if send { 52.0 } else { 46.0 }
  let w = if send {
    52.0
  } else {
    text_w(label, 13.0, true, 1.5) + 40.0
  }
  let fs = if send { 18.0 } else { 13.0 }
  let r = if send { 26.0 } else { 23.0 }
  let bg = if send {
    lin(135.0, [
      (0.0, rgb(0xa6f0ff)),
      (0.45, rgb(0x8a8bff)),
      (1.0, rgb(0xff8be0)),
    ])
  } else if pink {
    lin(180.0, [
      (0.0, rgb(0xffd6f3)),
      (0.48, rgb(0xff7ad9)),
      (0.52, rgb(0xe83fb8)),
      (1.0, rgb(0xff9ee6)),
    ])
  } else {
    lin(180.0, [
      (0.0, rgb(0xc9f1ff)),
      (0.48, rgb(0x4fc0ff)),
      (0.52, rgb(0x1b7fe8)),
      (1.0, rgb(0x6fd2ff)),
    ])
  }
  let sh_col = if pink {
    rgba(200, 40, 150, 0.35)
  } else {
    rgba(0, 60, 180, 0.35)
  }
  let inset_col = if pink { Color::white() } else { rgba(255, 255, 255, 0.9) }
  Style::new()
    .relative()
    .width(w)
    .height(h)
    .shrink(0.0)
    .radius(r)
    .padding(Edge::trbl(0.0, 20.0, 0.0, 20.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .font_size(fs)
    .font_weight(700.0)
    .letter_spacing(1.5)
    .white_space(@style.WhiteSpace::NoWrap)
    .color(Color::white())
    .bg_paint(bg)
    .shadows([
      sh(0.0, 4.0, 10.0, sh_col),
      sh(0.0, 1.0, 0.0, inset_col, inset=true),
    ])
    .transition([
      @style.Transition::every(
        140,
        easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
      ),
    ])
    .hover(
      Style::new()
        .transform(ty(-2.0))
        .shadows([
          sh(0.0, 8.0, 16.0, rgba(0, 60, 180, 0.35)),
          sh(0.0, 1.0, 0.0, rgba(255, 255, 255, 0.9), inset=true),
        ]),
    )
    .active(Style::new().transform(sc2(0.96)))
}

///|
fn burst_style(w : Double, h : Double) -> Style {
  Style::new()
    .absolute()
    .left(w * 0.5)
    .top(h * 0.5)
    .width(0.0)
    .height(0.0)
    .pointer_events(false)
}

///|
/// A ray uses a non-zero layer box (zero-size transformed layers are skipped by
/// the painter) with transform origin at the burst centre so flying stars keep
/// the upstream `(-8, -8)` start offset and `translateX` flight distance.
fn ray_style(deg : Double) -> Style {
  Style::new()
    .absolute()
    .left(-10.0)
    .top(-14.0)
    .width(112.0)
    .height(28.0)
    .pointer_events(false)
    .transform_origin(@style.Origin::new(Dim::px(10.0), Dim::px(14.0)))
    .transform(rot_xf(deg))
}

///|
fn burst_star_style(delay : Int) -> Style {
  Style::new()
    .absolute()
    .left(2.0)
    .top(6.0)
    .width(16.0)
    .height(16.0)
    .pointer_events(false)
    .bg(Color::white())
    .clip_path(star_clip())
    .animation(
      mk_anim(
        kf_fly(),
        560,
        @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
        @style.FillMode::Forwards,
        delay=delay,
      ),
    )
}

// -- files --

///|
fn files_grid_style() -> Style {
  Style::new()
    .absolute()
    .left(22.0)
    .top(84.0)
    .width(710.0)
    .flex_row()
    .wrap()
    .gap(18.0)
}

///|
fn file_style(k : Int) -> Style {
  Style::new()
    .relative()
    .width(220.0)
    .height(150.0)
    .shrink(0.0)
    .radius(22.0)
    .padding(Edge::all(14.0))
    .box_sizing(@style.BoxSizing::BorderBox)
    .margin(Edge::all(0.0))
    .bg_paint(
      lin(180.0, [
        (0.0, rgba(255, 255, 255, 0.8)),
        (1.0, rgba(210, 232, 255, 0.6)),
      ]),
    )
    .shadows([
      sh(0.0, 6.0, 18.0, rgba(30, 70, 170, 0.18)),
      sh(0.0, 1.0, 0.0, Color::white(), inset=true),
    ])
    .transition([
      @style.Transition::every(
        160,
        easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
      ),
    ])
    .hover(
      Style::new()
        .transform(ty(-3.0))
        .shadows([
          sh(0.0, 12.0, 24.0, rgba(30, 70, 170, 0.25)),
          sh(0.0, 1.0, 0.0, Color::white(), inset=true),
        ]),
    )
    .active(Style::new().transform(sc2(0.96)))
    .animation(
      mk_anim(
        kf_rowin(),
        360,
        @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
        @style.FillMode::Backwards,
        delay=k * 40,
      ),
    )
}

///|
fn disc_style(spinning : Bool) -> Style {
  let base = orb_base_style(64.0)
    .bg_paint(
      lin(135.0, [
        (0.0, rgb(0xe9f3ff)),
        (0.25, rgb(0xffc4f0)),
        (0.45, rgb(0xc3fff4)),
        (0.65, rgb(0xd9d2ff)),
        (0.85, rgb(0xfff6c4)),
        (1.0, rgb(0xe9f3ff)),
      ]),
    )
    .shadows([sh(0.0, 4.0, 10.0, rgba(20, 40, 120, 0.3))])
  if spinning {
    base.animation(
      mk_anim(
        kf_spin(),
        900,
        @style.Easing::Linear,
        @style.FillMode::None,
        iters=-1.0,
      ),
    )
  } else {
    base
  }
}

///|
fn disc_hole_style() -> Style {
  Style::new()
    .absolute()
    .left(24.0)
    .top(24.0)
    .width(16.0)
    .height(16.0)
    .radius(8.0)
    .pointer_events(false)
    .bg(rgba(200, 220, 255, 0.9))
    .shadows([
      sh(0.0, 1.0, 3.0, rgba(0, 0, 60, 0.4), inset=true),
    ])
}

///|
fn file_name_style() -> Style {
  Style::new()
    .absolute()
    .left(92.0)
    .top(20.0)
    .width(116.0)
    .font_size(13.0)
    .font_weight(700.0)
    .line_height(1.2)
    .color(rgb(0x0d1f4f))
    .pointer_events(false)
    .margin(Edge::all(0.0))
}

///|
fn file_size_style() -> Style {
  Style::new()
    .absolute()
    .left(92.0)
    .top(58.0)
    .font_size(11.0)
    .line_height(1.2)
    .color(rgb(0x4f68a3))
    .pointer_events(false)
    .margin(Edge::all(0.0))
}

///|
fn prog_style() -> Style {
  Style::new()
    .absolute()
    .left(14.0)
    .top(122.0)
    .width(192.0)
    .height(12.0)
    .radius(6.0)
    .bg(rgba(20, 60, 150, 0.15))
    .shadows([
      sh(0.0, 1.0, 3.0, rgba(10, 30, 90, 0.3), inset=true),
    ])
    .overflow(@style.Overflow::Hidden)
    .pointer_events(false)
}

///|
fn prog_bar_style(mode : Int) -> Style {
  // mode 0: not started (scaleX 0); 1: downloading (fill anim); 2: done (full).
  let base = Style::new()
    .block()
    .pointer_events(false)
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .radius(6.0)
    .transform_origin(@style.Origin::new(Dim::px(0.0), Dim::pct(50.0)))
    .bg_paint(
      lin(90.0, [
        (0.0, rgb(0x7fdcff)),
        (0.5, rgb(0x8a8bff)),
        (1.0, rgb(0xff8be0)),
      ]),
    )
  match mode {
    0 => base.transform(scx(0.0))
    1 =>
      base
        .transform(scx(1.0))
        .animation(
          mk_anim(
            kf_fill(),
            1600,
            @style.Easing::CubicBezier(0.4, 0.0, 0.2, 1.0),
            @style.FillMode::Backwards,
          ),
        )
    _ => base
  }
}

///|
fn saved_style() -> Style {
  Style::new()
    .absolute()
    .pointer_events(false)
    .right(14.0)
    .bottom(32.0)
    .font_size(11.0)
    .font_weight(700.0)
    .color(rgb(0x1b9a6a))
    .letter_spacing(1.0)
    .line_height(1.2)
    .margin(Edge::all(0.0))
    .animation(
      mk_anim(
        kf_pop("pop"),
        260,
        @style.Easing::CubicBezier(0.34, 1.56, 0.64, 1.0),
        @style.FillMode::Backwards,
      ),
    )
}

// -- status --

///|
fn mine_style() -> Style {
  Style::new()
    .absolute()
    .left(40.0)
    .top(90.0)
    .width(674.0)
    .flex_row()
    .gap(46.0)
    .align(@style.Align::Center)
}

///|
fn avatar_wrap_style() -> Style {
  Style::new().relative().width(200.0).height(200.0).shrink(0.0)
}

///|
fn big_orb_style(tint : Color) -> Style {
  orb_style(Color::white(), tint, 200.0, Style::new().shadows([
    sh(0.0, 20.0, 40.0, rgba(20, 40, 140, 0.35)),
    sh(0.0, -10.0, 24.0, rgba(0, 0, 60, 0.3), inset=true),
  ]))
}

///|
fn halo_style(tint : Color) -> Style {
  Style::new()
    .absolute()
    .left(-14.0)
    .top(-14.0)
    .width(228.0)
    .height(228.0)
    .radius(114.0)
    .pointer_events(false)
    .border(@style.Border::new(3.0, tint).radius(114.0))
    .animation(
      mk_anim(
        kf_breathe(),
        2600,
        @style.Easing::EaseInOut,
        @style.FillMode::None,
        iters=-1.0,
      ),
    )
}

///|
fn panel_style() -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .min_width(0.0)
}

///|
fn panel_h2_style() -> Style {
  Style::new()
    .margin(Edge::trbl(0.0, 0.0, 4.0, 0.0))
    .font_size(26.0)
    .bold()
}

///|
fn panel_p_style() -> Style {
  Style::new()
    .margin(Edge::trbl(0.0, 0.0, 22.0, 0.0))
    .color(rgb(0x4f68a3))
    .font_size(14.0)
}

///|
fn lbl_style() -> Style {
  Style::new()
    .flex_row()
    .justify(@style.Justify::SpaceBetween)
    .align(@style.Align::Center)
    .font_size(11.0)
    .letter_spacing(2.0)
    .font_weight(700.0)
    .color(rgb(0x3c5a9c))
    .margin(Edge::trbl(0.0, 0.0, 8.0, 0.0))
}

///|
fn fader_style() -> Style {
  Style::new().relative().width(428.0).height(44.0).margin(Edge::trbl(0.0, 0.0, 26.0, 0.0))
}

///|
fn track_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(16.0)
    .width_dim(Dim::pct(100.0))
    .height(12.0)
    .radius(6.0)
    .pointer_events(false)
    .bg_paint(
      lin(90.0, [
        (0.0, rgb(0xff7ad9)),
        (0.2, rgb(0xffd36e)),
        (0.4, rgb(0x7dffb2)),
        (0.6, rgb(0x4fe3ff)),
        (0.8, rgb(0x8a7bff)),
        (1.0, rgb(0xff7ad9)),
      ]),
    )
    .shadows([
      sh(0.0, 2.0, 4.0, rgba(0, 0, 60, 0.35), inset=true),
      sh(0.0, 1.0, 0.0, Color::white()),
    ])
}

///|
fn thumb_style(mood : Double, held : Bool) -> Style {
  let base = orb_style(rgb(0xffffff), rgb(0xaebdd8), 36.0, Style::new().shadows([
    sh(0.0, 4.0, 10.0, rgba(0, 20, 80, 0.4)),
    sh(0.0, 1.0, 0.0, Color::white(), inset=true),
  ]))
  let pos = base
    .absolute()
    .top(4.0)
    .margin(Edge::trbl(0.0, 0.0, 0.0, -18.0))
    .pointer_events(false)
    .transition([@style.Transition::new("transform", 120)])
  let pos = { ..pos, left: Some(Dim::pct(mood * 100.0)) }
  if held {
    pos.transform(sc2(1.12))
  } else {
    pos
  }
}

///|
fn states_row_style() -> Style {
  Style::new().flex_row().gap(10.0)
}

///|
fn state_bubble_style(name : String, color_hex : Int, on : Bool) -> Style {
  bubble_style(name, false, false)
    .bg_paint(
      lin(180.0, [
        (0.0, Color::white()),
        (0.5, rgb(color_hex)),
        (1.0, rgb(color_hex)),
      ]),
    )
    .opacity(if on { 1.0 } else { 0.72 })
}

///|
fn demo_theme() -> @style.Theme {
  {
    ..@style.Theme::light(),
    bg: rgb(0xcfe0ff),
    fg: rgb(0x11214f),
    font_size: 14.0,
  }
}

// ---- cached rounded multi-stop gradients (native C blit per frame) ---------
// Large glass shells (.app/.side/.main) pre-render their rounded multi-stop
// linear gradient once into a premultiplied BGRA bitmap and blit it via native C
// `raster.image`, keeping per-frame flushes fast on the software raster.

let g_grad_cache : Map[String, Bytes] = Map([])

///|
fn rounded_sdf_cov(px : Double, py : Double, w : Double, h : Double, r : Double) -> Double {
  if r <= 0.0 {
    return 1.0
  }
  let cx = w * 0.5
  let cy = h * 0.5
  let ax = (px - cx).abs() - (w * 0.5 - r)
  let ay = (py - cy).abs() - (h * 0.5 - r)
  let ox = if ax > 0.0 { ax } else { 0.0 }
  let oy = if ay > 0.0 { ay } else { 0.0 }
  let m = if ax > ay { ax } else { ay }
  let inner = if m < 0.0 { m } else { 0.0 }
  let sd = @math.hypot(ox, oy) + inner - r
  (0.5 - sd).clamp(min=0.0, max=1.0)
}

///|
fn cached_gradient_bytes(
  w : Double,
  h : Double,
  r : Double,
  angle : Double,
  stops : Array[(Double, Color)]
) -> (Bytes, Int, Int) {
  let w_px = @math.ceil(w).to_int()
  let h_px = @math.ceil(h).to_int()
  let mut key = w_px.to_string() +
    "," +
    h_px.to_string() +
    "," +
    r.to_string() +
    "," +
    angle.to_string()
  for st in stops {
    key = key + ";" + st.0.to_string() + ":" + st.1.r.to_string() + "," + st.1.g.to_string() + "," + st.1.b.to_string() + "," + st.1.a.to_string()
  }
  match g_grad_cache.get(key) {
    Some(b) => (b, w_px, h_px)
    None => {
      let paint = lin(angle, stops)
      let rad = angle * @math.PI / 180.0
      let dx = @math.sin(rad)
      let dy = 0.0 - @math.cos(rad)
      let denom = dx.abs() + dy.abs()
      let out : Array[Byte] = []
      for y = 0; y < h_px; y = y + 1 {
        let py = y.to_double() + 0.5
        for x = 0; x < w_px; x = x + 1 {
          let px = x.to_double() + 0.5
          let cov = rounded_sdf_cov(px, py, w, h, r)
          if cov <= 0.0 {
            out.push(b'\x00')
            out.push(b'\x00')
            out.push(b'\x00')
            out.push(b'\x00')
          } else {
            let rx = px / w - 0.5
            let ry = py / h - 0.5
            let t = if denom <= 0.0 {
              0.5
            } else {
              0.5 + (rx * dx + ry * dy) / denom
            }
            let c = paint.sample(t)
            let a = (c.a * cov).clamp(min=0.0, max=1.0)
            let bb = (c.b.to_double() * a + 0.5).to_int().clamp(min=0, max=255).to_byte()
            let gg = (c.g.to_double() * a + 0.5).to_int().clamp(min=0, max=255).to_byte()
            let rr = (c.r.to_double() * a + 0.5).to_int().clamp(min=0, max=255).to_byte()
            let aa = (255.0 * a + 0.5).to_int().clamp(min=0, max=255).to_byte()
            out.push(bb)
            out.push(gg)
            out.push(rr)
            out.push(aa)
          }
        }
      }
      let bytes = Bytes::from_array(out)
      g_grad_cache[key] = bytes
      (bytes, w_px, h_px)
    }
  }
}

///|
fn grad_canvas(
  id : String,
  w : Double,
  h : Double,
  r : Double,
  angle : Double,
  stops : Array[(Double, Color)]
) -> Html {
  @ui.canvas(
    id,
    fn(raster, x, y, _w, _h) {
      let (bytes, iw, ih) = cached_gradient_bytes(w, h, r, angle, stops)
      raster.image(x, y, w, h, bytes, iw, ih)
    },
    style=Style::new()
      .absolute()
      .left(0.0)
      .top(0.0)
      .width(w)
      .height(h)
      .pointer_events(false),
  )
}

///|
fn with_shell(g : Html, rim_st : Style, content : Array[Html]) -> Array[Html] {
  let out : Array[Html] = [g, box(rim_st)]
  for c in content {
    out.push(c)
  }
  out
}

// ---- view -------------------------------------------------------------------

///|
fn box(st : Style) -> Html {
  @html.div(style=st, [@html.nothing])
}

///|
fn shine(w : Double) -> Html {
  box(shine_style(w))
}

///|
fn orb_html(
  light : Color,
  deep : Color,
  w : Double,
  extra : Style,
  kids : Array[Html]
) -> Html {
  @html.div(style=orb_style(light, deep, w, extra), kids)
}

///|
fn burst_view(burst_n : Int, w : Double, h : Double) -> Html {
  let rays : Array[Html] = []
  for k = 0; k < 10; k = k + 1 {
    rays.push(
      @html.div(
        style=ray_style((k * 36 + 10).to_double()),
        [box(burst_star_style((k % 3) * 30))],
      ),
    )
  }
  @html.div(id="burst" + burst_n.to_string(), style=burst_style(w, h), rays)
}

///|
fn logo_view() -> Html {
  let layers : Array[Html] = []
  let shades = [
    (4.0, 0x3e4f7a),
    (3.0, 0x6c7fa8),
    (2.0, 0x9fb2d8),
    (1.0, 0xffffff),
  ]
  for s in shades {
    layers.push(
      @html.div(style=logo_layer_style(s.0, rgb(s.1)), [
        @html.span("ORBIT"),
        @html.span("·"),
        @html.span("MSG"),
      ]),
    )
  }
  layers.push(
    @html.div(style=logo_layer_style(0.0, rgb(0xf4f8ff)), [
      @html.span("ORBIT"),
      @html.span(style=Style::new().color(rgb(0x7fdcff)), "·"),
      @html.span("MSG"),
    ]),
  )
  @html.div(style=logo_style(), layers)
}

///|
fn top_view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let lights = @html.div(style=lights_style(), [
    @html.div(style=light_orb_style(0xffd6d6, 0xff4a5a), [shine(20.0)]),
    @html.div(style=light_orb_style(0xfff1c9, 0xffb21a), [shine(20.0)]),
    @html.div(style=light_orb_style(0xd4ffd9, 0x16c07a), [shine(20.0)]),
  ])
  let tab_kids : Array[Html] = [box(pill_style(m.tab))]
  let td = tabs_data()
  for i = 0; i < td.length(); i = i + 1 {
    let (t, name) = td[i]
    tab_kids.push(
      @html.div(
        id=name,
        style=tab_style(t == m.tab),
        on_click=emit(SetTab(t)),
        name,
      ),
    )
  }
  let tabs = @html.div(style=tabs_style(), tab_kids)
  @html.div(style=top_style(), [lights, logo_view(), tabs])
}

///|
fn sidebar_view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let bs = buddies()
  let mut online = 0
  for bd in bs {
    if bd.online {
      online = online + 1
    }
  }
  let kids : Array[Html] = [
    @html.h3(
      style=side_h3_style(),
      "BUDDIES  " + online.to_string() + "/" + bs.length().to_string(),
    ),
  ]
  for k = 0; k < bs.length(); k = k + 1 {
    let bd = bs[k]
    let on = k == m.sel
    let av = orb_html(bd.light, bd.deep, 40.0, av_shadow_style().pointer_events(false), [
      shine(40.0),
      box(dot_style(bd.online)),
    ])
    let who = @html.div(style=who_style(), [
      @html.b(style=who_name_style(), bd.name),
      @html.i(style=who_line_style(), bd.line),
    ])
    let badge : Html = if m.unread[k] > 0 {
      @html.div(
        id="badge" + k.to_string() + "-" + m.unread[k].to_string(),
        style=badge_style(m.unread[k]),
        m.unread[k].to_string(),
      )
    } else {
      @html.nothing
    }
    kids.push(
      @html.div(
        id="buddy" + k.to_string(),
        style=buddy_style(k, on),
        on_click=emit(PickBuddy(k)),
        [av, who, badge],
      ),
    )
  }
  let side_content : Array[Html] = []
  for k in kids {
    side_content.push(k)
  }
  @html.div(
    style=side_style(),
    with_shell(
      grad_canvas("y2k-side-bg", 262.0, 560.0, 26.0, 180.0, side_stops()),
      side_rim_style(),
      side_content,
    ),
  )
}

///|
fn chat_head_view(m : Model) -> Html {
  let bd = buddies()[m.sel]
  let typing_now = match m.typing {
    Some((b, _)) => b == m.sel
    None => false
  }
  let status_row : Html = if typing_now {
    let dots : Array[Html] = [
      box(typing_dot_style(0)),
      box(typing_dot_style(150)),
      box(typing_dot_style(300)),
    ]
    let td_style = typing_dots_style().margin(
      Edge::trbl(0.0, 0.0, 0.0, 6.0),
    )
    @html.div(style=Style::new().flex_row().align(@style.Align::Center), [
      @html.i(style=head_i_style(), "is typing"),
      @html.span(style=td_style, dots),
    ])
  } else {
    @html.i(style=head_i_style(), bd.line)
  }
  let info = @html.div(style=Style::new(), [
    @html.b(style=head_b_style(), bd.name),
    status_row,
  ])
  let av = orb_html(bd.light, bd.deep, 42.0, av_shadow_style(), [shine(42.0)])
  @html.div(style=head_style(), [av, info])
}

///|
fn chat_pane_children(m : Model, emit : @cmd.Emit[Msg]) -> Array[Html] {
  let bd = buddies()[m.sel]
  let log_kids : Array[Html] = []
  for item in m.chats[m.sel] {
    log_kids.push(
      @html.div(
        id="msg" + item.id.to_string(),
        style=msg_style(item),
        item.text,
      ),
    )
  }
  let fid = "field" + m.bursts.to_string()
  let field_input = @html.input(
    input_type=@html.InputType::Text,
    id=fid,
    style=raw_input_style(),
    placeholder="Message " + bd.name + "…",
    value=m.draft,
    on_input=@cmd.Emit(fn(s : String) { emit(DraftTyped(s)) }),
    on_change=@cmd.Emit(fn(s : String) { emit(DraftCommit(s)) }),
  )
  let buzz_w = text_w("BUZZ!", 13.0, true, 1.5) + 40.0
  let lbl_st = Style::new().pointer_events(false)
  let buzz_kids : Array[Html] = [@html.span(style=lbl_st, "BUZZ!")]
  if m.buzzed_at > m.sent_at {
    buzz_kids.push(burst_view(m.bursts, buzz_w, 46.0))
  }
  let send_kids : Array[Html] = [@html.span(style=lbl_st, "➤")]
  if m.sent_at > m.buzzed_at {
    send_kids.push(burst_view(m.bursts, 52.0, 52.0))
  }
  let compose_box = @html.div(style=compose_style(), [
    @html.div(style=field_style(), [field_input]),
    @html.div(
      id="buzz",
      style=bubble_style("BUZZ!", true, false),
      on_click=emit(BuzzClicked),
      buzz_kids,
    ),
    @html.div(
      id="send",
      style=bubble_style("➤", false, true),
      on_click=emit(SendClicked),
      send_kids,
    ),
  ])
  [chat_head_view(m), @html.div(style=log_style(), log_kids), compose_box]
}

///|
fn simple_head_view(title : String, sub : String) -> Html {
  @html.div(style=head_style(), [
    @html.b(style=head_b_style(), title),
    @html.i(style=head_i_style(), sub),
  ])
}

///|
fn files_pane_children(m : Model, emit : @cmd.Emit[Msg]) -> Array[Html] {
  let t = @demos.now()
  let fd = files_data()
  let cards : Array[Html] = []
  for k = 0; k < fd.length(); k = k + 1 {
    let (name, size) = fd[k]
    let state = match m.downloads[k] {
      Some(s) => Some(t - s)
      None => None
    }
    let spinning = match state {
      Some(s) => s < DOWNLOAD
      None => false
    }
    let disc = @html.div(style=disc_style(spinning).pointer_events(false), [
      shine(64.0),
      box(disc_hole_style()),
    ])
    let prog_kid : Html = match state {
      None =>
        @html.div(style=prog_style(), [
          @html.i(style=prog_bar_style(0), [@html.nothing]),
        ])
      Some(s) =>
        if s < DOWNLOAD {
          @html.div(id="prog" + k.to_string(), style=prog_style(), [
            @html.i(style=prog_bar_style(1), [@html.nothing]),
          ])
        } else {
          @html.div(style=prog_style(), [
            @html.i(style=prog_bar_style(2), [@html.nothing]),
          ])
        }
    }
    let saved_kid : Html = match state {
      Some(s) if s >= DOWNLOAD =>
        @html.div(style=saved_style(), "✓ SAVED")
      _ => @html.nothing
    }
    cards.push(
      @html.div(
        id="file" + k.to_string(),
        style=file_style(k),
        on_click=emit(DownloadFile(k)),
        [
          disc,
          @html.b(style=file_name_style(), name),
          @html.small(style=file_size_style(), size),
          prog_kid,
          saved_kid,
        ],
      ),
    )
  }
  [
    simple_head_view("Shared files", "click a disc to download"),
    @html.div(style=files_grid_style(), cards),
  ]
}

///|
fn status_pane_children(m : Model, emit : @cmd.Emit[Msg]) -> Array[Html] {
  let mood = m.mood.value
  let tint = mood_color(mood)
  let avatar = @html.div(style=avatar_wrap_style(), [
    box(halo_style(tint)),
    @html.div(style=big_orb_style(tint), [shine(200.0)]),
  ])
  let lbl1 = @html.div(style=lbl_style(), [
    @html.span("MOOD · DRAG OR SCROLL"),
    @html.span(@demos.round_int(mood * 100.0).to_string() + "%"),
  ])
  let thumb = @html.div(
    style=thumb_style(mood, m.mood.dragging()),
    [shine(36.0)],
  )
  let fader = @html.div(
    id="mood",
    style=fader_style(),
    attrs=@demos.dial_attrs(
      m.mood,
      @demos.DialAxis::Right,
      520.0,
      fn(nd) { emit(MoodDial(nd)) },
    ),
    [box(track_style()), thumb],
  )
  let lbl2 = @html.div(style=lbl_style(), [@html.span("STATUS")])
  let st_data = states_data()
  let state_kids : Array[Html] = []
  for k = 0; k < st_data.length(); k = k + 1 {
    let (name, hex_col) = st_data[k]
    state_kids.push(
      @html.div(
        id="state" + k.to_string(),
        style=state_bubble_style(name, hex_col, k == m.status),
        on_click=emit(SetStatus(k)),
        name,
      ),
    )
  }
  let panel = @html.div(style=panel_style(), [
    @html.h2(style=panel_h2_style(), "orbit_me_2000"),
    @html.p(style=panel_p_style(), "~*~ living in the future, one buzz at a time ~*~"),
    lbl1,
    fader,
    lbl2,
    @html.div(style=states_row_style(), state_kids),
  ])
  [
    simple_head_view("My status", "how the world sees you"),
    @html.div(style=mine_style(), [avatar, panel]),
  ]
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg], chrome : @demos.Fx) -> Html {
  let world = chrome.canvas(
    "y2k-world",
    fn(b) {
      chrome_floats(
        @demos.now(),
        m.mood.value,
        m.pointer,
        m.buzzed_at,
        m.sent_at,
        (b.x, b.y, b.w, b.h),
      )
    },
    style=world_style(),
  )
  let stage_kids : Array[Html] = []
  let stars = [
    (70.0, 90.0, 1.0, 0),
    (1200.0, 60.0, 0.7, 600),
    (1215.0, 690.0, 1.2, 1200),
    (40.0, 600.0, 0.8, 1800),
    (640.0, 30.0, 0.6, 900),
    (1236.0, 380.0, 0.5, 300),
  ]
  for st in stars {
    stage_kids.push(box(bg_star_style(st.0, st.1, st.2, st.3)))
  }
  let pane_kids = match m.tab {
    Tab::Chat => chat_pane_children(m, emit)
    Tab::Files => files_pane_children(m, emit)
    Tab::Status => status_pane_children(m, emit)
  }
  let main_styled = @html.div(
    style=main_pane_style(),
    with_shell(
      grad_canvas("y2k-main-bg", 754.0, 560.0, 26.0, 180.0, main_stops()),
      main_rim_style(),
      pane_kids,
    ),
  )
  let app_content : Array[Html] = [
    box(gloss_style()),
    top_view(m, emit),
    sidebar_view(m, emit),
    main_styled,
  ]
  stage_kids.push(
    @html.div(
      id="app",
      style=app_style(m.buzzes),
      with_shell(
        grad_canvas("y2k-app-bg", 1080.0, 672.0, 36.0, 180.0, app_stops()),
        app_rim_style(),
        app_content,
      ),
    ),
  )
  let body_attrs = @html.Attrs::build()
    .on_mouse("mousemove", @cmd.Emit(fn(ev : @common.Mouse) {
      let p = ev.client_pos()
      emit(MouseMoved(p.x, p.y))
    }))
    .on_mouseleave(fn(_ev) { emit(MouseLeft) })
  @html.body(id="root", style=body_style(), attrs=body_attrs, [
    world,
    @html.div(style=stage_style(m.vp_w, m.vp_h), stage_kids),
  ])
}

///|
fn y2k_app(chrome : @demos.Fx) -> @ui.App {
  @ui.elmish(
    model=initial_model(),
    view=fn(m, emit) { view(m, emit, chrome) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

// ---- headless storyboard & entry ---------------------------------------------

///|
fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 200, 450, 900])
  let _ = s.hover_at(980.0, 210.0)
  let _ = s.click("field0")
  s.type_text("hey!! wanna see my new skin?")
  // HTML-look native inputs blink their caret on the wall clock; unfocus for
  // the typed snapshot so pixels are identical across runs, then refocus.
  let _ = s.focus("app")
  s.play("01-typed", [0])
  let _ = s.focus("field0")
  let _ = s.key("Return")
  s.play("02-sent", [0, 80, 200, 500])
  s.tick(((TYPING + 0.2) * 1000.0).to_int())
  s.play("03-reply", [0, 300])
  let _ = s.click("buzz")
  s.play("04-buzz", [0, 100, 250, 600])
  let _ = s.hover("buddy1")
  let _ = s.click("buddy1")
  s.play("05-buddy", [0, 200])
  s.tick(((TYPING + 0.2) * 1000.0).to_int())
  s.play("06-unread", [0, 300])
  let _ = s.click("FILES")
  s.play("07-files", [0, 150, 400])
  let _ = s.click("file0")
  s.play("08-download", [0, 600])
  s.tick(((DOWNLOAD + 0.2) * 1000.0).to_int())
  s.play("09-saved", [0, 1700])
  let _ = s.click("STATUS")
  s.play("10-status", [0, 300])
  let (x, y) = s.centre("mood")
  s.drag(x - 100.0, y, x + 120.0, y)
  s.play("11-mood", [0, 200])
  let (mx, my) = s.centre("mood")
  let _ = s.wheel(mx, my, 0.0, 8.0)
  let _ = s.click("state1")
  s.play("12-mood-wheel", [0, 200])
}

///|
fn main {
  let chrome = @demos.Fx::new("orbit-chrome", CHROME, 6, (200, 216, 250))
  @demos.run_app(
    y2k_app(chrome),
    title="BUI · Orbit Messenger",
    width=1280,
    height=800,
    theme=demo_theme(),
    story=story,
    frames=fn(dir) {
      @demos.fx_stills(
        dir,
        1280,
        800,
        [
          ("chrome", [6.0, 0.2, -1.0, -1.0, -1.0, -1.0]),
          ("chrome-pointer", [9.0, 0.7, 0.4, 0.45, -1.0, 0.05]),
          ("chrome-buzz", [12.0, 0.45, -1.0, -1.0, 0.1, -1.0]),
        ],
        chrome,
      )
    },
  )
}
