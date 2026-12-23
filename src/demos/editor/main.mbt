// After Effects-style motion editor: menu bar, project & effects panels, a
// composition (GPU shader background under Painter layers), effect sliders
// setting keyframes at the playhead, and a scrubbable timeline. Port of
// upstream demos/src/bin/editor.rs to typed `Style` (no CSS strings).

using @ui {type Html}
using @style {type Style, type Color, type Edge, type Dim}

///|
const DUR : Double = 5.0
const FPS : Double = 24.0
const COMP_W : Double = 640.0
const COMP_H : Double = 360.0
const ROW_H : Double = 24.0

///|
#derive(Eq)
priv struct Xf {
  x : Double
  y : Double
  s : Double
  r : Double
}

///|
#derive(Eq)
priv enum Shape {
  LRect(Double, Double)
  LCircle(Double)
  LText(String)
}

///|
#derive(Eq)
priv struct Layer {
  name : String
  label : Int
  fill : Int
  shape : Shape
  span : (Double, Double)
  keys : Array[(Double, Xf)]
}

///|
fn xf(x : Double, y : Double, s : Double, r : Double) -> Xf {
  { x, y, s, r }
}

///|
fn initial_layers() -> Array[Layer] {
  [
    {
      name: "nav icon",
      label: 0x9b8bd9,
      fill: 0xeeeeff,
      shape: Shape::LRect(54.0, 54.0),
      span: (0.0, 5.0),
      keys: [
        (0.0, xf(0.2, 0.2, 1.0, 0.0)),
        (1.4, xf(0.2, 0.2, 1.4, 90.0)),
        (3.2, xf(0.2, 0.2, 1.0, 180.0)),
      ],
    },
    {
      name: "btn bg",
      label: 0x5aa0d8,
      fill: 0x2f6fb0,
      shape: Shape::LCircle(64.0),
      span: (0.0, 5.0),
      keys: [
        (0.0, xf(0.2, 0.2, 1.0, 0.0)),
        (2.0, xf(0.5, 0.5, 1.6, 0.0)),
        (4.0, xf(0.8, 0.78, 1.0, 0.0)),
      ],
    },
    {
      name: "unleash shrimpfish",
      label: 0x4caf50,
      fill: 0xffffff,
      shape: Shape::LText("UNLEASH · CROSS-MEDIA"),
      span: (0.5, 5.0),
      keys: [
        (0.5, xf(-0.3, 0.42, 1.0, 0.0)),
        (1.6, xf(0.5, 0.42, 1.0, 0.0)),
        (4.5, xf(1.3, 0.42, 1.0, 0.0)),
      ],
    },
    {
      name: "divider",
      label: 0xe87d0d,
      fill: 0xe87d0d,
      shape: Shape::LRect(360.0, 6.0),
      span: (0.0, 5.0),
      keys: [
        (0.0, xf(0.5, 0.6, 0.0, 0.0)),
        (1.0, xf(0.5, 0.6, 1.0, 0.0)),
        (4.0, xf(0.5, 0.6, 1.0, 0.0)),
        (5.0, xf(0.5, 0.6, 0.0, 0.0)),
      ],
    },
    {
      name: "selection box",
      label: 0x4a6fe0,
      fill: 0x4a6fe0,
      shape: Shape::LRect(180.0, 100.0),
      span: (1.8, 5.0),
      keys: [
        (1.8, xf(0.3, 0.75, 0.2, 0.0)),
        (3.0, xf(0.7, 0.3, 1.0, 15.0)),
      ],
    },
  ]
}

///|
/// Transform at `t`: smoothstep between surrounding keyframes, held outside.
fn layer_at(l : Layer, t : Double) -> Xf {
  let k = l.keys
  let first = k[0]
  let last = k[k.length() - 1]
  if t <= first.0 {
    return first.1
  }
  if t >= last.0 {
    return last.1
  }
  let mut idx = 0
  for i = 0; i < k.length() - 1; i = i + 1 {
    if t < k[i + 1].0 {
      idx = i
      break
    }
  }
  let ((a, xa), (b, xb)) = (k[idx], k[idx + 1])
  let raw = (t - a) / (b - a)
  let u = raw * raw * (3.0 - 2.0 * raw)
  Xf::new(
    @demos.lerp(xa.x, xb.x, u),
    @demos.lerp(xa.y, xb.y, u),
    @demos.lerp(xa.s, xb.s, u),
    @demos.lerp(xa.r, xb.r, u),
  )
}

///|
fn Xf::new(x : Double, y : Double, s : Double, r : Double) -> Xf {
  { x, y, s, r }
}

///|
/// Sets a keyframe at `t` (replaces one within half a frame), returning a new
/// `Layer` value (immutable update for TEA model).
fn key_layer(l : Layer, t : Double, edit : (Xf) -> Xf) -> Layer {
  let cur = layer_at(l, t)
  let v = edit(cur)
  let keys = l.keys.copy()
  let tol = 0.5 / FPS
  let mut found = -1
  for i = 0; i < keys.length(); i = i + 1 {
    if (keys[i].0 - t).abs() < tol {
      found = i
      break
    }
  }
  if found >= 0 {
    keys[found] = (keys[found].0, v)
  } else {
    let mut at = keys.length()
    for i = 0; i < keys.length(); i = i + 1 {
      if keys[i].0 >= t {
        at = i
        break
      }
    }
    keys.insert(at, (t, v))
  }
  { ..l, keys }
}

///|
#derive(Eq)
priv enum PropKind {
  PX
  PY
  Scale
  Rot
}

///|
#derive(Eq)
priv struct Model {
  layers : Array[Layer]
  sel : Int
  t : Double
  playing : (Double, Double)?
}

///|
priv enum Msg {
  Frame
  TogglePlay
  Jump(Double)
  Scrub(Double)
  Select(Int)
  SetProp(PropKind, Double)
}

///|
fn set_t(t : Double) -> Double {
  let snapped = @demos.round_int(t * FPS).to_double() / FPS
  snapped.clamp(min=0.0, max=DUR)
}

///|
fn jump_to(m : Model, dir : Double) -> Double {
  let keys = m.layers[m.sel].keys
  let t = m.t
  if dir > 0.0 {
    for i = 0; i < keys.length(); i = i + 1 {
      if keys[i].0 > t + 0.001 {
        return keys[i].0
      }
    }
    t
  } else {
    let mut found = t
    for i = 0; i < keys.length(); i = i + 1 {
      if keys[i].0 < t - 0.001 {
        found = keys[i].0
      }
    }
    found
  }
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame =>
      match m.playing {
        Some((wall, from)) => {
          let t = (from + @demos.now() - wall) % DUR
          ({ ..m, t }, @cmd.none)
        }
        None => (m, @cmd.none)
      }
    TogglePlay => {
      let now = @demos.now()
      let playing = match m.playing {
        Some(_) => None
        None => Some((now, m.t))
      }
      ({ ..m, playing }, @cmd.none)
    }
    Jump(dir) => ({ ..m, t: jump_to(m, dir) }, @cmd.none)
    Scrub(v) => ({ ..m, playing: None, t: set_t(v) }, @cmd.none)
    Select(i) =>
      if i >= 0 && i < m.layers.length() {
        ({ ..m, sel: i }, @cmd.none)
      } else {
        (m, @cmd.none)
      }
    SetProp(p, v) => {
      let l = m.layers[m.sel]
      let t = m.t
      let nl = key_layer(l, t, fn(x) {
        match p {
          PX => { ..x, x: v }
          PY => { ..x, y: v }
          Scale => { ..x, s: v }
          Rot => { ..x, r: v }
        }
      })
      let ls = m.layers.copy()
      ls[m.sel] = nl
      ({ ..m, layers: ls }, @cmd.none)
    }
  }
}

///|
fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  if m.playing is Some(_) {
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) }))
  } else {
    @sub.none
  }
}

// ---- comp & timeline painting ----------------------------------------------

///|
fn rot_quad(cx : Double, cy : Double, hw : Double, hh : Double, deg : Double) -> Array[(Double, Double)] {
  let rad = deg * @math.PI / 180.0
  let s = @math.sin(rad)
  let c = @math.cos(rad)
  let pts : Array[(Double, Double)] = []
  for off in [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)] {
    let (x, y) = off
    pts.push((cx + x * c - y * s, cy + x * s + y * c))
  }
  pts
}

///|
fn paint_comp(b : @demos.RectF, p : @demos.Painter, layers : Array[Layer], t : Double, sel : Int) -> Unit {
  let sx = b.w / COMP_W
  let mut i = layers.length() - 1
  while i >= 0 {
    let l = layers[i]
    if t >= l.span.0 && t <= l.span.1 {
      let v = layer_at(l, t)
      let cx = b.x + v.x * b.w
      let cy = b.y + v.y * b.h
      let scale = v.s * sx / 2.0
      let (w, h) = match l.shape {
        LRect(w0, h0) => {
          p.polygon(rot_quad(cx, cy, w0 * scale, h0 * scale, v.r), @demos.rgb(l.fill))
          (w0, h0)
        }
        LCircle(d) => {
          let r = d * scale
          p.oval(
            @demos.RectF::new(cx - r, cy - r, r * 2.0, r * 2.0),
            @demos.rgb(l.fill),
            @demos.rgb(0xffffff),
            1.0,
          )
          (d, d)
        }
        LText(s) => {
          let fs = 22.0 * v.s * sx
          let nchars = s.to_array().length().to_double()
          p.text(cx - nchars * fs * 0.29, cy - fs * 0.6, s, fs, @demos.rgb(l.fill))
          (nchars * 13.0, 30.0)
        }
      }
      if i == sel {
        let q = rot_quad(cx, cy, (w + 10.0) * scale, (h + 10.0) * scale, v.r)
        let closed = q.copy()
        closed.push(q[0])
        p.line(closed, @demos.rgb(0xe8b30d), 1.5)
        for pt in q {
          p.fill(
            @demos.RectF::new(pt.0 - 3.0, pt.1 - 3.0, 6.0, 6.0),
            @demos.rgb(0xe8b30d),
          )
        }
      }
    }
    i = i - 1
  }
}

///|
fn paint_timeline(b : @demos.RectF, p : @demos.Painter, layers : Array[Layer], t : Double, sel : Int) -> Unit {
  let (ox, oy, w) = (b.x, b.y, b.w)
  let x_of = fn(s : Double) -> Double { ox + s / DUR * w }
  p.fill(b, @demos.rgb(0x2a2a2a))
  p.fill(@demos.RectF::new(ox, oy, w, ROW_H), @demos.rgb(0x262626))
  let ticks = (DUR * 2.0).to_int()
  for f = 0; f <= ticks; f = f + 1 {
    let s = f.to_double() * 0.5
    let x = x_of(s)
    let y0 = if f % 2 == 0 { oy + 12.0 } else { oy + 18.0 }
    p.line([(x, y0), (x, oy + ROW_H)], @demos.rgb(0x777777), 1.0)
    if f % 2 == 0 {
      p.text(x + 3.0, oy + 2.0, @demos.fmt_int_pad(f / 2, 2) + ":00f", 10.0, @demos.rgb(0x999999))
    }
  }
  for i = 0; i < layers.length(); i = i + 1 {
    let l = layers[i]
    let y = oy + ROW_H * (i.to_double() + 1.0)
    if i == sel {
      p.fill(@demos.RectF::new(ox, y, w, ROW_H), @demos.rgb(0x3a3f48))
    }
    p.line([(ox, y + ROW_H), (ox + w, y + ROW_H)], @demos.rgb(0x1e1e1e), 1.0)
    let label_c = @demos.with_alpha(@demos.rgb(l.label), 187.0 / 255.0)
    p.quad(
      @demos.RectF::new(x_of(l.span.0), y + 3.0, x_of(l.span.1) - x_of(l.span.0), ROW_H - 6.0),
      3.0,
      label_c,
      @demos.rgb(0x000000),
      0.0,
    )
    for k in l.keys {
      let x = x_of(k.0)
      let c = y + ROW_H / 2.0
      p.polygon(
        [(x, c - 5.0), (x + 5.0, c), (x, c + 5.0), (x - 5.0, c)],
        @demos.rgb(0xe8b30d),
      )
    }
  }
  let y = oy + ROW_H * (layers.length().to_double() + 1.0)
  p.quad(
    @demos.RectF::new(ox, y + 3.0, w, ROW_H - 6.0),
    3.0,
    @demos.rgba(0xb6a7ffbbU),
    @demos.rgb(0x000000),
    0.0,
  )
  let x = x_of(t)
  p.line([(x, oy), (x, oy + b.h)], @demos.rgb(0xe5534b), 1.0)
  p.polygon([(x - 6.0, oy), (x + 6.0, oy), (x, oy + 10.0)], @demos.rgb(0xe8b30d))
}

// ---- styles -----------------------------------------------------------------

///|
fn body_style() -> Style {
  Style::new()
    .flex_col()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .margin(Edge::all(0.0))
    .bg(Color::rgb(35, 35, 35))
    .color(Color::rgb(200, 200, 200))
    .font_size(12.0)
}

///|
fn menu_style() -> Style {
  Style::new()
    .flex_row()
    .gap(16.0)
    .height(22.0)
    .shrink(0.0)
    .align(@style.Align::Center)
    .padding(Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .bg(Color::rgb(43, 43, 43))
    .border({ width: Edge::trbl(0.0, 0.0, 1.0, 0.0), color: Color::rgb(17, 17, 17), radius: 0.0 })
}

///|
fn top_style() -> Style {
  Style::new().flex_row().grow(1.0).gap(2.0).padding(Edge::all(2.0)).min_height(0.0)
}

///|
fn pane_style(w : Double) -> Style {
  Style::new()
    .width(w)
    .shrink(0.0)
    .bg(Color::rgb(47, 47, 47))
    .border(@style.Border::new(1.0, Color::rgb(21, 21, 21)).radius(0.0))
    .overflow(@style.Overflow::Auto)
}

///|
fn view_pane_style() -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .flex_col()
    .bg(Color::rgb(47, 47, 47))
    .border(@style.Border::new(1.0, Color::rgb(21, 21, 21)).radius(0.0))
    .min_width(0.0)
}

///|
fn h4_style() -> Style {
  Style::new()
    .margin(Edge::all(0.0))
    .font_weight(500.0)
    .padding(Edge::trbl(4.0, 8.0, 4.0, 8.0))
    .bg(Color::rgb(38, 38, 38))
    .color(Color::rgb(170, 170, 170))
}

///|
fn item_style() -> Style {
  Style::new()
    .padding(Edge::trbl(2.0, 12.0, 2.0, 12.0))
    .hover(Style::new().bg(Color::rgb(58, 58, 58)))
}

///|
fn stage_style() -> Style {
  Style::new()
    .grow(1.0)
    .shrink(1.0)
    .basis(Dim::px(0.0))
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .bg(Color::rgb(22, 22, 22))
    .min_height(0.0)
}

///|
fn comp_style() -> Style {
  Style::new().relative().width(COMP_W).height(COMP_H)
}

///|
fn cv_style() -> Style {
  Style::new().absolute().left(0.0).top(0.0).width(COMP_W).height(COMP_H)
}

///|
fn ctl_style() -> Style {
  Style::new()
    .flex_row()
    .gap(8.0)
    .align(@style.Align::Center)
    .padding(Edge::trbl(4.0, 8.0, 4.0, 8.0))
    .bg(Color::rgb(38, 38, 38))
}

///|
fn tc_style() -> Style {
  Style::new()
    .color(Color::rgb(232, 179, 13))
    .font_family("monospace")
    .font_size(14.0)
    .width(92.0)
}

///|
fn fx_box_style() -> Style {
  Style::new().padding(Edge::trbl(6.0, 12.0, 6.0, 12.0))
}

///|
fn fx_row_style() -> Style {
  Style::new().flex_row().justify(@style.Justify::SpaceBetween).margin(Edge::trbl(8.0, 0.0, 0.0, 0.0)).color(Color::rgb(153, 153, 153))
}

///|
fn tl_style() -> Style {
  Style::new()
    .height(196.0)
    .flex_row()
    .shrink(0.0)
    .margin(Edge::trbl(0.0, 2.0, 2.0, 2.0))
    .border({ width: Edge::trbl(1.0, 0.0, 0.0, 0.0), color: Color::rgb(17, 17, 17), radius: 0.0 })
}

///|
fn names_style() -> Style {
  Style::new()
    .width(260.0)
    .shrink(0.0)
    .bg(Color::rgb(47, 47, 47))
    .border({ width: Edge::trbl(0.0, 1.0, 0.0, 0.0), color: Color::rgb(17, 17, 17), radius: 0.0 })
}

///|
fn lrow_style(selected : Bool) -> Style {
  let base = Style::new()
    .height(24.0)
    .flex_row()
    .align(@style.Align::Center)
    .gap(8.0)
    .padding(Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .border({ width: Edge::trbl(0.0, 0.0, 1.0, 0.0), color: Color::rgb(34, 34, 34), radius: 0.0 })
  if selected {
    base.bg(Color::rgb(65, 70, 79))
  } else {
    base
  }
}

///|
fn sw_style(c : Int) -> Style {
  Style::new().width(10.0).height(10.0).radius(2.0).shrink(0.0).bg(@demos.style_rgb(c))
}

///|
fn small_btn_style() -> Style {
  Style::new().margin(Edge::all(0.0)).padding(Edge::xy(8.0, 2.0)).radius(3.0)
}

///|
fn slider_style() -> Style {
  Style::new().width_dim(Dim::pct(100.0)).margin(Edge::all(0.0))
}

///|
fn demo_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: Color::rgb(35, 35, 35), font_size: 12.0 }
}

// ---- view -------------------------------------------------------------------

///|
fn prop_block(p : PropKind, label : String, val : Double, lo : Double, hi : Double, emit : @cmd.Emit[Msg], idx : Int) -> Html {
  @html.div([
    @html.div(style=fx_row_style(), [
      @html.span(label),
      @html.span(style=Style::new().color(Color::rgb(232, 179, 13)), @demos.fmt_fixed(val, 2)),
    ]),
    @demos.range_input(
      val,
      lo,
      hi,
      (hi - lo) / 200.0,
      fn(v) { emit(SetProp(p, v)) },
      id="prop-" + idx.to_string(),
      style=slider_style(),
    ),
  ])
}

///|
fn timecode(t : Double) -> String {
  let frame = @demos.round_int(t * FPS)
  let sec = frame / FPS.to_int()
  "0:00:" + @demos.fmt_int_pad(sec, 2) + ":" + @demos.fmt_int_pad(frame % FPS.to_int(), 2)
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg], nav_bg : @demos.Fx) -> Html {
  let t = m.t
  let sel = m.sel
  let cur = layer_at(m.layers[sel], t)
  let menu_words = [
    "File", "Edit", "Composition", "Layer", "Effect", "Animation", "View", "Window", "Help",
  ]
  let menu_kids : Array[Html] = [
    @html.b(style=Style::new().color(Color::rgb(155, 139, 255)), "Ae"),
  ]
  for w in menu_words {
    menu_kids.push(@html.span(w))
  }
  let proj_items = ["▣ Main", "▣ nav-out", "▤ iphone image.psd", "▸ new-ui Layers"]
  let fx_items = [
    "▸ 3D Channel", "▸ Blur & Sharpen", "▸ Color Correction", "▸ Distort",
    "▸ Generate", "▸ Keying", "▸ Noise & Grain", "▸ Stylize",
  ]
  let left_kids : Array[Html] = [@html.h4(style=h4_style(), "Project")]
  for s in proj_items {
    left_kids.push(@html.div(style=item_style(), s))
  }
  left_kids.push(@html.h4(style=h4_style(), "Effects & Presets"))
  for s in fx_items {
    left_kids.push(@html.div(style=item_style(), s))
  }

  let names : Array[Html] = [
    @html.div(style=lrow_style(false), "#   Layer name"),
  ]
  for i = 0; i < m.layers.length(); i = i + 1 {
    let l = m.layers[i]
    names.push(
      @html.div(
        id="lrow-" + i.to_string(),
        style=lrow_style(i == sel),
        on_click=emit(Select(i)),
        [
          @html.div(style=sw_style(l.label), ""),
          @html.div(style=Style::new().grow(1.0), (i + 1).to_string() + "   " + l.name),
          @html.small(style=Style::new().color(Color::rgb(232, 179, 13)), l.keys.length().to_string() + " ◆"),
        ],
      ),
    )
  }
  names.push(
    @html.div(style=lrow_style(false), [
      @html.div(style=sw_style(0xb6a7ff), ""),
      @html.div((m.layers.length() + 1).to_string() + "   nav bg (GPU shader)"),
    ]),
  )

  let fx_props : Array[Html] = [
    @html.b(m.layers[sel].name),
    prop_block(PX, "Position X", cur.x, -0.3, 1.3, emit, 0),
    prop_block(PY, "Position Y", cur.y, 0.0, 1.0, emit, 1),
    prop_block(Scale, "Scale", cur.s, 0.0, 3.0, emit, 2),
    prop_block(Rot, "Rotation", cur.r, -360.0, 360.0, emit, 3),
  ]

  @html.body(style=body_style(), [
    @html.div(style=menu_style(), menu_kids),
    @html.div(style=top_style(), [
      @html.div(style=pane_style(210.0), left_kids),
      @html.div(style=view_pane_style(), [
        @html.div(style=stage_style(), [
          @html.div(style=comp_style(), [
            nav_bg.canvas("editor-nav-bg", fn(_b) { [m.t] }, style=cv_style()),
            @demos.kit_canvas(
              "editor-comp-layers",
              fn(b, p) { paint_comp(b, p, m.layers, m.t, m.sel) },
              style=cv_style(),
            ),
          ]),
        ]),
        @html.div(style=ctl_style(), [
          @html.button(
            id="play",
            style=small_btn_style(),
            on_click=emit(TogglePlay),
            if m.playing is Some(_) { "❚❚" } else { "▶" },
          ),
          @html.button(id="prev-key", style=small_btn_style(), on_click=emit(Jump(-1.0)), "◆◀"),
          @html.button(id="next-key", style=small_btn_style(), on_click=emit(Jump(1.0)), "▶◆"),
          @html.div(style=tc_style(), timecode(t)),
          @demos.range_input(
            t,
            0.0,
            DUR,
            1.0 / FPS,
            fn(v) { emit(Scrub(v)) },
            id="scrub",
            style=Style::new().grow(1.0).margin(Edge::all(0.0)),
          ),
          @html.span("50%  ·  Full  ·  Active Camera"),
        ]),
      ]),
      @html.div(style=pane_style(250.0), [
        @html.h4(style=h4_style(), "Effect Controls"),
        @html.div(style=fx_box_style(), fx_props),
      ]),
    ]),
    @html.div(style=tl_style(), [
      @html.div(style=names_style(), names),
      @demos.kit_canvas(
        "editor-timeline",
        fn(b, p) { paint_timeline(b, p, m.layers, m.t, m.sel) },
        style=Style::new().grow(1.0).min_width(0.0),
      ),
    ]),
  ])
}

///|
fn editor_app() -> @ui.App {
  let nav_bg = @demos.Fx::new("nav_bg", NAV_BG, 1, (80, 150, 200))
  @ui.elmish(
    model={ layers: initial_layers(), sel: 1, t: 0.0, playing: None },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit, nav_bg) },
  )
}

///|
fn story(s : @demos.Story) -> Unit {
  let _ = s.shot("00-idle")
  let _ = s.click("next-key")
  let _ = s.click("next-key")
  let _ = s.shot("01-jump-key")
  let (sx, _sy, sw, sh) = s.bounds("scrub")
  let _ = s.click_at(sx + sw * 0.55, _sy + sh / 2.0)
  let _ = s.shot("02-scrub")
  let (px, py, pw, ph) = s.bounds("prop-2")
  let _ = s.drag(px + pw * 0.35, py + ph / 2.0, px + pw * 0.85, py + ph / 2.0)
  let _ = s.shot("03-scale-keyed")
  let _ = s.click("lrow-0")
  let _ = s.shot("04-select-layer")
  let _ = s.click("play")
  s.play("05-playing", [0, 120, 360])
}

///|
fn main {
  @demos.run_app(
    editor_app(),
    title="BUI · motion editor",
    width=1240,
    height=680,
    theme=demo_theme(),
    story=story,
  )
}
