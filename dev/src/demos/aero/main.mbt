// Breeze (upstream demo bin `aero`): a Frutiger Aero music player over a GPU sky
// shader with frosted glass panels, a shader album cover, track list with live
// equalizer, likes, shuffle/repeat, scrubber and volume fader, and keyboard
// shortcuts. Port of upstream_bui/demos/src/bin/aero.rs to typed `Style` + `@ui`.

///|
const DESIGN_W : Double = 1200.0
const DESIGN_H : Double = 776.0
const PLAYER_X : Double = 16.0
const PLAYER_Y : Double = 660.0
const SCRUB_X : Double = 444.0
const SCRUB_Y : Double = 66.0
const SCRUB_W : Double = 280.0
const VOL_X : Double = 1036.0
const VOL_Y : Double = 30.0
const VOL_W : Double = 110.0
const SKY_ART_W : Int = 480
const SKY_ART_H : Int = 310
const COVER_ART_W : Int = 176
const COVER_ART_H : Int = 176

///|
/// Title, plays, length (seconds) — upstream `TRACKS`.
fn tracks() -> Array[(String, String, Int)] {
  [
    ("Cloud Harbor", "21,734,620", 236),
    ("Dewfall", "12,664,330", 257),
    ("Sunlit Static", "8,725,384", 196),
    ("Paper Planes", "11,264,330", 214),
    ("Greenhouse Heart", "9,345,124", 216),
    ("Bubble Tram", "6,102,775", 178),
    ("Aquarium Sky", "4,918,203", 245),
    ("Fin", "3,377,941", 192),
  ]
}

///|
/// Name, meta, gradient c1, gradient c2 (upstream `PLAYLISTS`, `135deg`).
fn playlists() -> Array[(String, String, Int, Int)] {
  [
    ("Liked Songs", "Playlist · 1,338 songs", 0x5b4dff, 0xb9a9ff),
    ("Morning Dew", "Playlist · Breeze", 0xff9a8b, 0xffd36e),
    ("Chill Lagoon", "Playlist · oceanic", 0x00c6ff, 0x0062ff),
    ("Run Club", "Playlist · oceanic", 0x3f9e1c, 0xb2ec6a),
    ("2000s Gloss", "Playlist · Breeze", 0xff6ec4, 0x7873f5),
    ("Focus Garden", "Playlist · Breeze", 0x11998e, 0x38ef7d),
    ("Summer Drive", "Playlist · oceanic", 0xf7971e, 0xffd200),
  ]
}

///|
priv struct Fit {
  scale : Double
  ox : Double
  oy : Double
}

///|
fn fit_for(vp_w : Double, vp_h : Double) -> Fit {
  let scale = (vp_w / DESIGN_W).min(vp_h / DESIGN_H).max(0.1)
  { scale, ox: (vp_w - DESIGN_W * scale) / 2.0, oy: (vp_h - DESIGN_H * scale) / 2.0 }
}

///|
fn Fit::player_x(self : Fit, win_x : Double) -> Double {
  (win_x - self.ox) / self.scale - PLAYER_X
}

///|
fn Fit::player_y(self : Fit, win_y : Double) -> Double {
  (win_y - self.oy) / self.scale - PLAYER_Y
}

///|
/// Upstream player-bar hit test `(bx-8 .. bx+bw+8) x (by .. by+24)` (half-open).
fn bar_slop_hit(x : Double, y : Double, bx : Double, by : Double, bw : Double) -> Bool {
  x >= bx - 8.0 && x < bx + bw + 8.0 && y >= by && y < by + 24.0
}

///|
fn clock(secs : Double) -> String {
  let s = secs.max(0.0).to_int()
  let m = s / 60
  let r = s % 60
  let rs = if r < 10 { "0" + r.to_string() } else { r.to_string() }
  m.to_string() + ":" + rs
}

///|
/// Sky uniforms `U[0] = t`, `U[1] = energy` (upstream `render`).
fn sky_uniforms(playing : Bool, t : Double, vol : Double) -> Array[Double] {
  let energy = if playing {
    0.5 + 0.5 * @math.sin(t * 7.3).abs() * vol
  } else {
    0.0
  }
  [t, energy]
}

///|
/// Cover uniforms `U[0] = t`, `U[1] = hue turn`, `U[2] = playing (0 / 1)`.
fn cover_uniforms(t : Double, playing : Bool) -> Array[Double] {
  [t, 0.55, if playing { 1.0 } else { 0.0 }]
}

///|
fn track_len_at(track : Int) -> Double {
  let ts = tracks()
  let i = track.clamp(min=0, max=ts.length() - 1)
  ts[i].2.to_double()
}

///|
fn total_secs() -> Int {
  let ts = tracks()
  let mut s = 0
  for i = 0; i < ts.length(); i = i + 1 {
    s = s + ts[i].2
  }
  s
}

///|
#derive(Eq)
priv struct Model {
  playing : Bool
  track : Int
  pos : Double
  last : Double
  seek : @demos.Dial
  volume : @demos.Dial
  liked : Array[Bool]
  likes : Int
  nav : Int
  playlist : Int
  shuffle : Bool
  repeat : Bool
  now_s : Double
  win_w : Double
  win_h : Double
  hover_row : Int
  hover_scrub : Bool
  hover_vol : Bool
  entrance : Bool
}

///|
fn init_model() -> Model {
  let (w, h) = @demos.size_arg(1200, 776)
  let now = @demos.now()
  let pos = 42.0
  {
    playing: false,
    track: 0,
    pos,
    last: now,
    seek: @demos.Dial::new(pos / track_len_at(0)),
    volume: @demos.Dial::new(0.72),
    liked: [true, false, false, false, true, false, false, false],
    likes: 0,
    nav: 0,
    playlist: 2,
    shuffle: false,
    repeat: false,
    now_s: now,
    win_w: w.to_double(),
    win_h: h.to_double(),
    hover_row: -1,
    hover_scrub: false,
    hover_vol: false,
    entrance: !@demos.has_flag("--screenshot"),
  }
}

///|
/// Sets playhead position and syncs the seek dial unless it is being dragged
/// (upstream `tick`'s `if !self.seek.dragging() { seek.value = pos/len }`).
fn with_pos(m : Model, pos : Double) -> Model {
  let sv = if m.seek.dragging() {
    m.seek.value
  } else {
    (pos / track_len_at(m.track)).clamp(min=0.0, max=1.0)
  }
  { ..m, pos, seek: m.seek.with_value(sv) }
}

///|
/// Upstream `Aero::play`.
fn do_play(m : Model, i : Int) -> Model {
  if i == m.track {
    { ..m, playing: !m.playing }
  } else {
    with_pos({ ..m, track: i, playing: true }, 0.0)
  }
}

///|
/// Upstream `Aero::skip`.
fn do_skip(m : Model, forward : Bool) -> Model {
  if !forward && m.pos > 3.0 {
    return with_pos(m, 0.0)
  }
  let n = tracks().length()
  let step = if m.shuffle { 3 } else { 1 }
  let t2 = if forward {
    (m.track + step) % n
  } else {
    (m.track + n - step) % n
  }
  with_pos({ ..m, track: t2 }, 0.0)
}

///|
/// Upstream `Aero::tick` at virtual clock `t` seconds.
fn do_tick(m : Model, t : Double) -> Model {
  let dt = (t - m.last).clamp(min=0.0, max=0.25)
  let mut pos = m.pos
  let mut tr = m.track
  if m.playing && !m.seek.dragging() {
    pos = pos + dt
    if pos >= track_len_at(tr) {
      if m.repeat {
        pos = 0.0
      } else {
        let n = tracks().length()
        let step = if m.shuffle { 3 } else { 1 }
        tr = (tr + step) % n
        pos = 0.0
      }
    }
  }
  let sv = if m.seek.dragging() {
    m.seek.value
  } else {
    (pos / track_len_at(tr)).clamp(min=0.0, max=1.0)
  }
  { ..m, pos, track: tr, last: t, now_s: t, seek: m.seek.with_value(sv) }
}

///|
/// Upstream `Aero::key`; returns `(model, handled)`.
fn do_key(m : Model, key : String) -> (Model, Bool) {
  match key {
    "space" | " " => ({ ..m, playing: !m.playing }, true)
    "Right" => {
      let lim = track_len_at(m.track) - 0.1
      let np = (m.pos + 5.0).min(lim)
      (with_pos(m, np), true)
    }
    "Left" => (with_pos(m, (m.pos - 5.0).max(0.0)), true)
    "Up" => ({ ..m, volume: m.volume.with_value(m.volume.value + 0.05) }, true)
    "Down" => ({ ..m, volume: m.volume.with_value(m.volume.value - 0.05) }, true)
    "n" | "N" => (do_skip(m, true), true)
    "p" | "P" => (do_skip(m, false), true)
    _ => (m, false)
  }
}

///|
priv enum Msg {
  Frame
  TogglePlay
  PlayTrack(Int)
  Skip(Bool)
  ToggleLike(Int)
  SelectNav(Int)
  SelectPlaylist(Int)
  ToggleShuffle
  ToggleRepeat
  SeekJump(Double)
  SeekDial(@demos.Dial, Bool)
  VolJump(Double)
  VolDial(@demos.Dial)
  Key(String)
  Resize(Double, Double)
  HoverRow(Int)
  HoverScrub(Bool)
  HoverVol(Bool)
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => (do_tick(m, @demos.now()), @cmd.none)
    TogglePlay => ({ ..m, playing: !m.playing }, @cmd.none)
    PlayTrack(i) => (do_play(m, i), @cmd.none)
    Skip(f) => (do_skip(m, f), @cmd.none)
    ToggleLike(i) => {
      let arr = m.liked.copy()
      arr[i] = !arr[i]
      ({ ..m, liked: arr, likes: m.likes + 1 }, @cmd.none)
    }
    SelectNav(i) => ({ ..m, nav: i }, @cmd.none)
    SelectPlaylist(i) => ({ ..m, playlist: i }, @cmd.none)
    ToggleShuffle => ({ ..m, shuffle: !m.shuffle }, @cmd.none)
    ToggleRepeat => ({ ..m, repeat: !m.repeat }, @cmd.none)
    SeekJump(v) => {
      let s = m.seek.with_value(v)
      ({ ..m, seek: s, pos: s.value * track_len_at(m.track) }, @cmd.none)
    }
    SeekDial(nd, sync_pos) =>
      if sync_pos {
        ({ ..m, seek: nd, pos: nd.value * track_len_at(m.track) }, @cmd.none)
      } else {
        ({ ..m, seek: nd }, @cmd.none)
      }
    VolJump(v) => ({ ..m, volume: m.volume.with_value(v) }, @cmd.none)
    VolDial(nd) => ({ ..m, volume: nd }, @cmd.none)
    Key(k) => {
      let (nm, _) = do_key(m, k)
      (nm, @cmd.none)
    }
    Resize(w, h) => ({ ..m, win_w: w, win_h: h }, @cmd.none)
    HoverRow(i) => ({ ..m, hover_row: i }, @cmd.none)
    HoverScrub(b) => ({ ..m, hover_scrub: b }, @cmd.none)
    HoverVol(b) => ({ ..m, hover_vol: b }, @cmd.none)
  }
}

///|
fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })),
    @sub.on_resize(@cmd.Emit(fn(v : @common.Viewport) { emit(Resize(v.width, v.height)) })),
  ])
}

// ---- scrub / volume pointer + wheel wiring ---------------------------------

///|
/// Scrubber dial: `mousedown` jumps to the pressed point at the jumped value and
/// grabs there (equivalent of upstream player-bar capture jump running before
/// `draggable` pointer_down grab), relative drag with `travel = SCRUB_W*scale`,
/// wheel `delta/40` (and seeks `pos = seek.value*len`).
fn scrub_attrs(m : Model, fit : Fit, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  let d = m.seek
  let travel = SCRUB_W * fit.scale
  let a = @html.Attrs::build()
    .on_mouse("mousedown", @cmd.Emit(fn(ev) {
      let p = ev.client_pos()
      let px = fit.player_x(p.x)
      let v = ((px - SCRUB_X) / SCRUB_W).clamp(min=0.0, max=1.0)
      let nd = d.with_value(v).press_at(p.x, p.y, @demos.DialAxis::Right)
      emit(SeekDial(nd, true))
    }))
    .on_mouse("mousemove", @cmd.Emit(fn(ev) {
      if d.dragging() {
        let p = ev.client_pos()
        let nd = d.drag_to(p.x, p.y, @demos.DialAxis::Right, travel)
        emit(SeekDial(nd, true))
      } else {
        @cmd.none
      }
    }))
    .on_mouse("mouseup", @cmd.Emit(fn(_ev) {
      if d.dragging() {
        emit(SeekDial(d.release_drag(), false))
      } else {
        @cmd.none
      }
    }))
  a.set_bool("pointer_capture", true)
    .set_bool("stop_propagation", true)
    .on_mouseenter(fn(_ev) { emit(HoverScrub(true)) })
    .on_mouseleave(fn(_ev) { emit(HoverScrub(false)) })
    .on_wheel(fn(ev) {
      match ev {
        @html.ScrollData(s) => emit(SeekDial(d.wheel_step(s.offset_pos().y), true))
        _ => @cmd.none
      }
    })
}

///|
/// Volume fader: same jump + relative drag, but `changed` does not touch playhead
/// (upstream passes `|_| {}` as `changed` for `vol`). Wheel `delta/40`.
fn vol_attrs(m : Model, fit : Fit, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  let d = m.volume
  let travel = VOL_W * fit.scale
  let a = @html.Attrs::build()
    .on_mouse("mousedown", @cmd.Emit(fn(ev) {
      let p = ev.client_pos()
      let px = fit.player_x(p.x)
      let v = ((px - VOL_X) / VOL_W).clamp(min=0.0, max=1.0)
      let nd = d.with_value(v).press_at(p.x, p.y, @demos.DialAxis::Right)
      emit(VolDial(nd))
    }))
    .on_mouse("mousemove", @cmd.Emit(fn(ev) {
      if d.dragging() {
        let p = ev.client_pos()
        emit(VolDial(d.drag_to(p.x, p.y, @demos.DialAxis::Right, travel)))
      } else {
        @cmd.none
      }
    }))
    .on_mouse("mouseup", @cmd.Emit(fn(_ev) {
      if d.dragging() {
        emit(VolDial(d.release_drag()))
      } else {
        @cmd.none
      }
    }))
  a.set_bool("pointer_capture", true)
    .set_bool("stop_propagation", true)
    .on_mouseenter(fn(_ev) { emit(HoverVol(true)) })
    .on_mouseleave(fn(_ev) { emit(HoverVol(false)) })
    .on_wheel(fn(ev) {
      match ev {
        @html.ScrollData(s) => emit(VolDial(d.wheel_step(s.offset_pos().y)))
        _ => @cmd.none
      }
    })
}

///|
/// Bubble-phase `mousedown` on `.player` (mapped from upstream
/// `on_mouse_down_capture`): handles presses in the `±8px` hit slop around the
/// scrubber / volume bars that land outside `#scrub` / `#vol` themselves.
fn player_bar_attrs(_m : Model, fit : Fit, emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build().on_mouse("mousedown", @cmd.Emit(fn(ev) {
    let p = ev.client_pos()
    let px = fit.player_x(p.x)
    let py = fit.player_y(p.y)
    if bar_slop_hit(px, py, SCRUB_X, SCRUB_Y, SCRUB_W) {
      emit(SeekJump(((px - SCRUB_X) / SCRUB_W).clamp(min=0.0, max=1.0)))
    } else if bar_slop_hit(px, py, VOL_X, VOL_Y, VOL_W) {
      emit(VolJump(((px - VOL_X) / VOL_W).clamp(min=0.0, max=1.0)))
    } else {
      @cmd.none
    }
  }))
}

// ---- view builders ---------------------------------------------------------

///|
/// Skips backdrop pass only on the very first entrance instant (t = 0), where
/// `rise` keyframes set panel opacity to 0 but the shared software painter
/// applies backdrop filters regardless of opacity (leaving ghost tints).
fn bd_entry(m : Model) -> Style {
  if m.entrance && m.now_s <= 0.0 {
    Style::new().backdrop_filters([])
  } else {
    Style::new()
  }
}

///|
fn round_btn(
  id : String,
  st : Style,
  d : Double,
  sc : Double,
  child : @html.Html,
  on_click? : @cmd.Cmd,
) -> @html.Html {
  @html.div(
    id=id,
    style=st.width(d * sc).height(d * sc),
    on_click?=on_click,
    [
      @html.div(style=shine_style(sc), [@html.nothing]),
      child,
    ],
  )
}

///|
fn top_bar(sc : Double, m : Model) -> @html.Html {
  let entrance = m.entrance
  // Explicit box height (children are absolutely placed): a 0-height wrapper
  // with an animated transform would allocate a 0-height offscreen layer and
  // skip painting the top bar during `00-enter`.
  let rise = Style::new().relative().width(1200.0 * sc).height(80.0 * sc).merge(rise_style(sc, 0, entrance))
  @html.div(style=rise, [
    @html.div(style=logo_style(sc), [
      @html.div(style=mark_style(sc), [@html.div(style=shine_style(sc), [@html.nothing])]),
      @html.div(style=Style::new().pointer_events(false), "breeze"),
    ]),
    round_btn(
      "back",
      orb_style(sc, 40.0).absolute().left(184.0 * sc).top(12.0 * sc),
      40.0,
      sc,
      ico("ico-back", Back, 0xffffff, 20.0, sc),
    ),
    round_btn(
      "fwd",
      orb_style(sc, 40.0).absolute().left(230.0 * sc).top(12.0 * sc),
      40.0,
      sc,
      ico("ico-fwd", Forward, 0xffffff, 20.0, sc),
    ),
    @html.div(style=search_style(sc).merge(bd_entry(m)), [
      @html.div(style=gloss_style(sc), [@html.nothing]),
      ico("ico-search", Search, 0xffffff, 18.0, sc),
      @html.div(style=Style::new().pointer_events(false), "What do you want to play?"),
    ]),
    @html.div(
      id="upgrade",
      style=pill_style(sc)
        .absolute()
        .left(760.0 * sc)
        .top(12.0 * sc)
        .justify(@style.Justify::Center)
        .active(Style::new().scale(0.96))
        .transition([
          @style.Transition::new("transform", 140, easing=cubic_btn()),
          @style.Transition::new("background-color", 140, easing=cubic_btn()),
        ]),
      [
        @html.div(style=gloss_style(sc), [@html.nothing]),
        ico("ico-upgrade-spark", Sparkle, 0xfff3a8, 16.0, sc),
        @html.div(style=Style::new().pointer_events(false), "Upgrade"),
      ],
    ),
    round_btn(
      "bell",
      orb_style(sc, 40.0).absolute().left(898.0 * sc).top(12.0 * sc),
      40.0,
      sc,
      ico("ico-bell", Bell, 0xffffff, 18.0, sc),
    ),
    @html.div(
      style=pill_style(sc).left(952.0 * sc).top(12.0 * sc).width(232.0 * sc),
      [
        @html.div(style=gloss_style(sc), [@html.nothing]),
        @html.div(style=avatar_style(sc, 30.0), [@html.nothing]),
        @html.div(
          style=Style::new().grow(1.0).shrink(1.0).basis(@style.Dim::px(0.0)).pointer_events(false),
          "oceanic",
        ),
        ico("ico-chev-user", Chevron, 0xffffff, 14.0, sc, extra=Style::new().rotate(90.0)),
      ],
    ),
  ])
}

///|
fn sidebar(m : Model, emit : @cmd.Emit[Msg], sc : Double) -> @html.Html {
  let nav_items = [
    ("Home", Home),
    ("Search", Search),
    ("Your Library", Library),
  ]
  let nav_kids : Array[@html.Html] = []
  for i = 0; i < nav_items.length(); i = i + 1 {
    let (name, icon) = nav_items[i]
    nav_kids.push(
      @html.div(
        id="nav" + i.to_string(),
        style=navi_style(sc, i == m.nav),
        on_click=emit(SelectNav(i)),
        [
          ico("ico-nav-" + i.to_string(), icon, 0xffffff, 20.0, sc),
          @html.div(style=Style::new().pointer_events(false), name),
        ],
      ),
    )
  }
  let side_kids : Array[@html.Html] = [
    @html.div(style=gloss_style(sc), [@html.nothing]),
    @html.div(style=nav_box_style(sc), nav_kids),
    @html.div(style=plhead_style(sc), [
      @html.div(style=Style::new().pointer_events(false), "Playlists"),
      @html.div(style=Style::new().flex_row().gap(6.0 * sc).pointer_events(false), [
        ico("ico-pl-plus", Plus, 0xffffff, 16.0, sc),
        ico("ico-pl-chev", Chevron, 0xffffff, 16.0, sc),
      ]),
    ]),
  ]
  let pls = playlists()
  for i = 0; i < pls.length(); i = i + 1 {
    let (name, meta, c1, c2) = pls[i]
    let glyph : @html.Html = if i == 0 {
      ico("ico-pl-art-0", Heart, 0xffffff, 20.0, sc)
    } else {
      @html.nothing
    }
    side_kids.push(
      @html.div(
        id="pl" + i.to_string(),
        style=pl_style(sc, i == m.playlist),
        on_click=emit(SelectPlaylist(i)),
        [
          @html.div(style=pl_art_style(sc, c1, c2), [
            @html.div(style=pl_art_shine_style(sc), [@html.nothing]),
            glyph,
          ]),
          @html.div(style=Style::new().pointer_events(false), [
            @html.div(
              style=Style::new().font_size(14.0 * sc).font_weight(600.0).pointer_events(false),
              name,
            ),
            @html.div(
              style=Style::new()
                .font_size(11.5 * sc)
                .opacity(0.8)
                .margin(@style.Edge::trbl(1.0 * sc, 0.0, 0.0, 0.0))
                .pointer_events(false),
              meta,
            ),
          ]),
        ],
      ),
    )
  }
  @html.div(
    style=glass_style(sc)
      .left(16.0 * sc)
      .top(64.0 * sc)
      .width(252.0 * sc)
      .height(584.0 * sc)
      .merge(rise_style(sc, 60, m.entrance))
      .merge(bd_entry(m)),
    side_kids,
  )
}

///|
fn like_view(
  m : Model,
  i : Int,
  sc : Double,
  in_player : Bool,
  emit : @cmd.Emit[Msg],
) -> @html.Html {
  let yes = m.liked[i]
  let id = if in_player {
    "now-like"
  } else {
    "like" + i.to_string() + "-" + (if yes { m.likes.to_string() } else { "0" })
  }
  let st = if yes {
    like_style(sc, true).animation(pop_animation(m.likes, 300))
  } else {
    like_style(sc, false)
  }
  let kind : Ico = if yes { Check } else { Plus }
  let ic_id = if in_player { "ico-now-like" } else { "ico-like-" + i.to_string() }
  @html.div(
    id=id,
    style=st,
    on_click=emit(ToggleLike(i)),
    attrs=@html.Attrs::build().stop_propagation(),
    [ico(ic_id, kind, 0xffffff, 14.0, sc)],
  )
}

///|
fn eq_view(m : Model, sc : Double) -> @html.Html {
  let t = m.now_s
  let bars : Array[@html.Html] = []
  for k = 0; k < 4; k = k + 1 {
    let f = k.to_double()
    let h = if m.playing {
      0.25 + 0.75 * @math.sin(t * (5.0 + f * 1.7) + f * 1.3).abs()
    } else {
      0.3
    }
    if k == 0 {
      bars.push(@html.div(id="eq-b0", style=eq_bar_style(sc, 16.0 * h), [@html.nothing]))
    } else {
      bars.push(@html.div(style=eq_bar_style(sc, 16.0 * h), [@html.nothing]))
    }
  }
  @html.div(id="eq", style=eq_style(sc), bars)
}

///|
fn main_panel(
  m : Model,
  emit : @cmd.Emit[Msg],
  sc : Double,
  cover_fx : @demos.Fx,
  cover_ib : @kit.ImBuf,
) -> @html.Html {
  let playing = m.playing
  let cover = @demos.kit_canvas(
    "aero-cover-main",
    fn(b, p) {
      p.effect(
        b,
        cover_fx.id(),
        [],
        cover_uniforms(@demos.now(), playing),
        fallback=@kit.ImageSource::ImBuf(cover_ib),
      )
    },
    style=cover_style(sc),
  )
  let ts = tracks()
  let total = total_secs()
  let big = round_btn(
    "play",
    go_style(sc),
    60.0,
    sc,
    play_pause("ico-play", m.playing, 0xffffff, 26.0, sc),
    on_click=emit(TogglePlay),
  )
  let row_wrappers : Array[@html.Html] = []
  for i = 0; i < ts.length(); i = i + 1 {
    let (title, plays, secs) = ts[i]
    let on = i == m.track
    let n_node : @html.Html = if on {
      eq_view(m, sc)
    } else {
      @html.div(style=Style::new().pointer_events(false), (i + 1).to_string())
    }
    let row = @html.div(
      id="row" + i.to_string(),
      style=row_style(sc, on, m.hover_row == i),
      on_click=emit(PlayTrack(i)),
      attrs=@html.Attrs::build()
        .on_mouseenter(fn(_ev) { emit(HoverRow(i)) })
        .on_mouseleave(fn(_ev) { emit(HoverRow(-1)) }),
      [
        @html.div(style=cn_style(sc), [n_node]),
        @html.div(style=ct_style(sc), [
          @html.div(
            style=Style::new().font_weight(600.0).pointer_events(false),
            title,
          ),
          @html.div(
            style=Style::new()
              .font_size(12.0 * sc)
              .opacity(0.8)
              .margin(@style.Edge::trbl(1.0 * sc, 0.0, 0.0, 0.0))
              .pointer_events(false),
            ARTIST,
          ),
        ]),
        @html.div(style=cp_style(sc), plays),
        @html.div(style=cl_style(sc), [like_view(m, i, sc, false, emit)]),
        @html.div(style=cd_style(sc), clock(secs.to_double())),
        @html.div(style=cm_style(sc, m.hover_row == i), [
          ico(
            "ico-row-more-" + i.to_string(),
            More,
            0xffffff,
            18.0,
            sc,
            extra=Style::new()
              .opacity(if m.hover_row == i { 1.0 } else { 0.0 })
              .transition([@style.Transition::new("opacity", 120)]),
          ),
        ]),
      ],
    )
    row_wrappers.push(
      @html.div(
        style=Style::new()
          .width(872.0 * sc)
          .merge(rise_style(sc, 260 + i * 40, m.entrance)),
        [row],
      ),
    )
  }
  let meta_text = "2007 · " +
    ts.length().to_string() +
    " songs, " +
    (total / 60).to_string() +
    " min " +
    (total % 60).to_string() +
    " sec"
  @html.div(
    style=glass_style(sc)
      .left(280.0 * sc)
      .top(64.0 * sc)
      .width(904.0 * sc)
      .height(584.0 * sc)
      .merge(rise_style(sc, 120, m.entrance))
      .merge(bd_entry(m)),
    [
      @html.div(style=gloss_style(sc), [@html.nothing]),
      cover,
      @html.div(style=kind_style(sc), "Album"),
      @html.div(style=title_style(sc), "Glasswing"),
      @html.div(style=by_style(sc), [
        @html.div(style=avatar_style(sc, 24.0), [@html.nothing]),
        @html.div(style=Style::new().pointer_events(false), ARTIST),
      ]),
      @html.div(style=meta2_style(sc), meta_text),
      @html.div(style=actions_style(sc), [
        big,
        round_btn("add", orb_style(sc, 40.0), 40.0, sc, ico("ico-add", Plus, 0xffffff, 20.0, sc)),
        round_btn("dl", orb_style(sc, 40.0), 40.0, sc, ico("ico-dl", Download, 0xffffff, 18.0, sc)),
        round_btn("more", orb_style(sc, 40.0), 40.0, sc, ico("ico-more", More, 0xffffff, 18.0, sc)),
      ]),
      @html.div(style=thead_style(sc), [
        @html.div(style=cn_style(sc), [ @html.div(style=Style::new().pointer_events(false), "#") ]),
        @html.div(style=ct_style(sc), [ @html.div(style=Style::new().pointer_events(false), "Title") ]),
        @html.div(style=cp_style(sc), [ @html.div(style=Style::new().pointer_events(false), "Plays") ]),
        @html.div(style=cl_style(sc), [@html.nothing]),
        @html.div(style=cd_style(sc), [ico("ico-clock-head", Clock, 0xffffff, 16.0, sc)]),
        @html.div(style=cm_style(sc, false), [@html.nothing]),
      ]),
      @html.div(style=list_style(sc), row_wrappers),
    ],
  )
}

///|
fn fader_node(
  id : String,
  fill_id : String,
  left : Double,
  top : Double,
  w : Double,
  value : Double,
  scale_knob : Double,
  sc : Double,
  attrs : @html.Attrs,
) -> @html.Html {
  let w_px = w * sc
  @html.div(
    id=id,
    style=bar_style(sc, left, top, w),
    attrs=attrs,
    [
      @html.div(style=track_style(sc, w), [
        @html.div(id=fill_id, style=fill_style(sc, w_px * value), [@html.nothing]),
        @html.div(
          style=knob_style(sc, w_px * value - 8.0 * sc, scale_knob),
          [@html.nothing],
        ),
      ]),
    ],
  )
}

///|
fn player(
  m : Model,
  emit : @cmd.Emit[Msg],
  sc : Double,
  fit : Fit,
  cover_fx : @demos.Fx,
  cover_ib : @kit.ImBuf,
) -> @html.Html {
  let playing = m.playing
  let mini = @demos.kit_canvas(
    "aero-cover-mini",
    fn(b, p) {
      p.effect(
        b,
        cover_fx.id(),
        [],
        cover_uniforms(@demos.now(), playing),
        fallback=@kit.ImageSource::ImBuf(cover_ib),
      )
    },
    style=mini_style(sc),
  )
  let pp = round_btn(
    "pp",
    pearl_style(sc),
    48.0,
    sc,
    play_pause("ico-pp", m.playing, 0x1d4f8a, 22.0, sc),
    on_click=emit(TogglePlay),
  )
  let tog = fn(id : String, on : Bool, kind : Ico, msg : Msg) -> @html.Html {
    @html.div(
      id=id,
      style=tog_style(sc, on),
      on_click=emit(msg),
      [
        ico(
          "ico-" + id,
          kind,
          if on { 0xc6ff9e } else { 0xffffff },
          20.0,
          sc,
          extra=Style::new().opacity(if on { 1.0 } else { 0.75 }),
        ),
      ],
    )
  }
  let prev_btn = @html.div(
    id="prev",
    style=btn_style(sc).width(40.0 * sc).height(40.0 * sc),
    on_click=emit(Skip(false)),
    [ico("ico-prev", Prev, 0xffffff, 22.0, sc)],
  )
  let next_btn = @html.div(
    id="next",
    style=btn_style(sc).width(40.0 * sc).height(40.0 * sc),
    on_click=emit(Skip(true)),
    [ico("ico-next", Next, 0xffffff, 22.0, sc)],
  )
  let scrub_knob = if m.seek.dragging() {
    1.15
  } else if m.hover_scrub {
    1.0
  } else {
    0.75
  }
  let vol_knob = if m.volume.dragging() {
    1.15
  } else if m.hover_vol {
    1.0
  } else {
    0.75
  }
  let ts = tracks()
  let (title, _, _) = ts[m.track.clamp(min=0, max=ts.length() - 1)]
  let len = track_len_at(m.track)
  let p_attrs = player_bar_attrs(m, fit, emit)
  let bar_style_final = glass_style(sc)
    .left(PLAYER_X * sc)
    .top(PLAYER_Y * sc)
    .width(1168.0 * sc)
    .height(104.0 * sc)
    .merge(rise_style(sc, 180, m.entrance)).merge(bd_entry(m))
  @html.div(id="player", style=bar_style_final, attrs=p_attrs, [
    @html.div(style=gloss_style(sc), [@html.nothing]),
    @html.div(style=now_style(sc), [
      mini,
      @html.div(style=Style::new().pointer_events(false), [
        @html.div(style=Style::new().font_size(15.0 * sc).font_weight(700.0).pointer_events(false), title),
        @html.div(
          style=Style::new()
            .font_size(12.5 * sc)
            .opacity(0.85)
            .margin(@style.Edge::trbl(2.0 * sc, 0.0, 0.0, 0.0))
            .pointer_events(false),
          ARTIST,
        ),
      ]),
      like_view(m, m.track, sc, true, emit),
      ico("ico-now-plus", Plus, 0xffffff, 18.0, sc),
    ]),
    @html.div(style=ctrl_style(sc), [
      tog("shuffle", m.shuffle, Shuffle, ToggleShuffle),
      prev_btn,
      pp,
      next_btn,
      tog("repeat", m.repeat, Repeat, ToggleRepeat),
    ]),
    @html.div(
      id="time-now",
      style=time_style(sc, (SCRUB_X - 54.0) * sc, true),
      clock(m.pos),
    ),
    fader_node("scrub", "scrub-fill", SCRUB_X, SCRUB_Y, SCRUB_W, m.seek.value, scrub_knob, sc, scrub_attrs(m, fit, emit)),
    @html.div(
      id="time-len",
      style=time_style(sc, (SCRUB_X + SCRUB_W + 10.0) * sc, false),
      clock(len),
    ),
    @html.div(style=right_style(sc), [
      ico("ico-queue", Queue, 0xffffff, 20.0, sc),
      ico("ico-device", Device, 0xffffff, 20.0, sc),
      ico("ico-volume", Volume, 0xffffff, 20.0, sc),
    ]),
    fader_node("vol", "vol-fill", VOL_X, VOL_Y, VOL_W, m.volume.value, vol_knob, sc, vol_attrs(m, fit, emit)),
  ])
}

///|
fn view(
  m : Model,
  emit : @cmd.Emit[Msg],
  sky_fx : @demos.Fx,
  cover_fx : @demos.Fx,
  sky_ib : @kit.ImBuf,
  cover_ib : @kit.ImBuf,
) -> @html.Html {
  let fit = fit_for(m.win_w, m.win_h)
  let sc = fit.scale
  let playing = m.playing
  let vol = m.volume.value
  let sky = @demos.kit_canvas(
    "aero-sky",
    fn(b, p) {
      p.effect(
        b,
        sky_fx.id(),
        [],
        sky_uniforms(playing, @demos.now(), vol),
        fallback=@kit.ImageSource::ImBuf(sky_ib),
      )
    },
    style=sky_style(m.win_w, m.win_h),
  )
  @html.div(id="root", style=root_style(m.win_w, m.win_h, sc), attrs=@html.Attrs::build().tabindex(0), [
    sky,
    @html.div(style=app_style(fit.ox, fit.oy, sc), [
      top_bar(sc, m),
      sidebar(m, emit, sc),
      main_panel(m, emit, sc, cover_fx, cover_ib),
      player(m, emit, sc, fit, cover_fx, cover_ib),
    ]),
  ])
}

///|
fn aero_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: @demos.style_rgb(0x3d8ee6), font_size: 14.0 }
}

///|
fn aero_app() -> @ui.App {
  let sky_fx = @demos.Fx::new("aero-sky", SKY, 2, (74, 150, 230))
  let cover_fx = @demos.Fx::new("aero-cover", COVER, 3, (90, 150, 220))
  let sky_ib = @kit.ImBuf::from_rgba(sky_smooth_rgba(SKY_ART_W, SKY_ART_H, 6.0, 0.35), SKY_ART_W, SKY_ART_H).unwrap()
  let cover_ib = @kit.ImBuf::from_rgba(
    cover_rgba(COVER_ART_W, COVER_ART_H, 3.0, 0.55, 1.0),
    COVER_ART_W,
    COVER_ART_H,
  ).unwrap()
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit, sky_fx, cover_fx, sky_ib, cover_ib) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

///|
fn pad4(n : Int) -> String {
  if n < 10 {
    "000" + n.to_string()
  } else if n < 100 {
    "00" + n.to_string()
  } else if n < 1000 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
/// Same schedule and filenames as `Story::play` (`name-XXXXms.png` after each
/// `ms - at` virtual-clock advance), but advances the clock via `@ui.tick` so
/// each saved frame is painted once instead of `Session::tick`'s flush plus
/// `shot`'s second identical flush (repaint is idempotent at a fixed `now_ms`).
fn play_once(s : @demos.Story, name : String, steps : Array[Int]) -> Unit {
  let mut at = 0
  for i = 0; i < steps.length(); i = i + 1 {
    let ms = steps[i]
    if ms > at {
      let _ = @ui.tick(ms - at)
    }
    at = ms
    let _ = s.shot(name + "-" + pad4(ms) + "ms")
  }
}

///|
/// Upstream `storyboard` — all 10 upstream stage names preserved; 15 marks
/// sampled from upstream's own per-stage step lists (<= 35, compact enough for
/// reliable repeated golden captures on the software raster).
fn story(s : @demos.Story) -> Unit {
  play_once(s, "00-enter", [0, 300, 1000])
  let _ = s.hover("row2")
  play_once(s, "01-hover", [200])
  let _ = s.click("row2")
  play_once(s, "02-click-plays", [0, 300])
  let _ = s.click("pp")
  play_once(s, "03-pause", [300])
  let _ = s.click("play")
  play_once(s, "04-play", [300])
  let (bx, by, bw, bh) = s.bounds("scrub")
  let y = by + bh / 2.0
  s.drag(bx + bw * 0.2, y, bx + bw * 0.7, y, steps=3)
  play_once(s, "05-scrub", [0])
  let (vx, vy, vw, vh) = s.bounds("vol")
  let vy_mid = vy + vh / 2.0
  let _ = s.wheel(vx + vw * 0.5, vy_mid, 0.0, -8.0) // wheel path; press below jumps to 30% as upstream
  let _ = s.click_at(vx + vw * 0.3, vy_mid)
  play_once(s, "06-volume", [0])
  let _ = s.click("like3-0")
  play_once(s, "07-like", [0, 100, 300])
  let _ = s.click("shuffle")
  let _ = s.click("next")
  play_once(s, "08-next", [0])
  let _ = s.click("pl3")
  let _ = s.click("nav1")
  let _ = s.key("space")
  play_once(s, "09-keys", [300])
}

///|
/// Upstream `--frames` `gpu_stills` outputs:
/// `sky.png` (1200x776, `[6.0, 0.0]`), `sky-later.png` (1200x776, `[14.0, 0.8]`)
/// on the sky Fx, then `cover.png` (352x352, `[3.0, 0.55, 1.0]`) on cover Fx.
fn frames_stills(dir : String) -> Unit {
  let sky_fx = @demos.Fx::new("aero-sky", SKY, 2, (74, 150, 230))
  let cover_fx = @demos.Fx::new("aero-cover", COVER, 3, (90, 150, 220))
  let _ = @demos.mkdir_all(dir)
  match @kit.Raster::new(1200, 776) {
    Some(r) => {
      r.set_alpha(true)
      let stills = [("sky", [6.0, 0.0]), ("sky-later", [14.0, 0.8])]
      for i = 0; i < stills.length(); i = i + 1 {
        let (name, floats) = stills[i]
        r.clear(0, 0, 1200, 776)
        @demos.draw_fx_or_fallback(sky_fx, r, @demos.RectF::new(0.0, 0.0, 1200.0, 776.0), floats)
        match r.pixels() {
          Some(px) => {
            let _ = @demos.save_png(dir + "/" + name + ".png", 1200, 776, px)
          }
          None => ()
        }
      }
      let _ = r.free()
    }
    None => ()
  }
  match @kit.Raster::new(352, 352) {
    Some(r) => {
      r.set_alpha(true)
      r.clear(0, 0, 352, 352)
      @demos.draw_fx_or_fallback(
        cover_fx,
        r,
        @demos.RectF::new(0.0, 0.0, 352.0, 352.0),
        [3.0, 0.55, 1.0],
      )
      match r.pixels() {
        Some(px) => {
          let _ = @demos.save_png(dir + "/cover.png", 352, 352, px)
        }
        None => ()
      }
      let _ = r.free()
    }
    None => ()
  }
  sky_fx.free()
  cover_fx.free()
}

///|
fn main {
  @demos.run_app(
    aero_app(),
    title="Breeze",
    width=1200,
    height=776,
    theme=aero_theme(),
    story=story,
    frames=frames_stills,
  )
}
