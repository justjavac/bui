// shaders (Wave 0 canary): three GPU shader components on BUI's
// `ShaderEffect` — a plasma button (hover), an aurora card (follows the
// cursor) and a ripple field (click). Port of upstream demos/src/bin/shaders.rs
// to typed `Style` + `@ui` + `@demos.Fx` (software raster draws each shader's
// flat fallback colour inside the 14px rounded canvas).

using @ui {type Html}
using @style {type Style, type Color, type Edge, type TextAlign}

///|
const PLASMA : String = "vec4 effect(vec2 p) {\n" +
  "    vec2 q = p / box_size * 6.0;\n" +
  "    float t = U[0] * (1.0 + U[1] * 2.0);\n" +
  "    float v = sin(q.x + t) + sin(q.y * 1.3 - t) + sin((q.x + q.y) * 0.7 + t * 0.5)\n" +
  "            + sin(length(q - 3.0) * 1.5 - t * 1.2);\n" +
  "    vec3 c = 0.5 + 0.5 * cos(vec3(v) + vec3(0.0, 2.1, 4.2) + U[1] * 1.5);\n" +
  "    return vec4(c * (0.7 + 0.3 * U[1]), 1.0);\n" +
  "}\n"

///|
const AURORA : String = "float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }\n" +
  "float n(vec2 p) {\n" +
  "    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);\n" +
  "    return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);\n" +
  "}\n" +
  "float fbm(vec2 p) { return 0.5 * n(p) + 0.25 * n(p * 2.0) + 0.125 * n(p * 4.0) + 0.0625 * n(p * 8.0); }\n" +
  "vec4 effect(vec2 p) {\n" +
  "    vec2 uv = p / box_size; uv.y = 1.0 - uv.y;\n" +
  "    vec2 m = vec2(U[1], U[2]);\n" +
  "    vec2 q = uv * vec2(box_size.x / box_size.y, 1.0) * 3.0;\n" +
  "    float a = fbm(q + U[0] * 0.1);\n" +
  "    float r = fbm(q + a * 2.0 + vec2(U[0] * 0.15, 0.0) + m * 2.0);\n" +
  "    vec3 c = mix(vec3(0.02, 0.05, 0.15), vec3(0.1, 0.9, 0.6), smoothstep(0.3, 0.8, r));\n" +
  "    c = mix(c, vec3(0.6, 0.2, 0.9), smoothstep(0.5, 1.0, a) * 0.7);\n" +
  "    c += 0.25 * smoothstep(0.5, 0.0, distance(uv, m));\n" +
  "    return vec4(c, 1.0);\n" +
  "}\n"

///|
const RIPPLE : String = "vec4 effect(vec2 p) {\n" +
  "    vec2 uv = p / box_size; uv.y = 1.0 - uv.y;\n" +
  "    float asp = box_size.x / box_size.y;\n" +
  "    vec2 c = vec2(U[2], U[3]);\n" +
  "    float d = length((uv - vec2(0.5)) * vec2(asp, 1.0));\n" +
  "    float w = sin(d * 40.0 - U[0] * 4.0) * exp(-d * 4.0);\n" +
  "    float dk = length((uv - c) * vec2(asp, 1.0));\n" +
  "    float k = U[1] >= 0.0 ? sin(dk * 40.0 - U[1] * 30.0) * exp(-dk * 3.0 - U[1] * 2.0) : 0.0;\n" +
  "    float g = 0.5 + 0.5 * (w + k);\n" +
  "    vec3 col = mix(vec3(0.02, 0.1, 0.2), vec3(0.2, 0.8, 1.0), g * g);\n" +
  "    col += pow(max(0.0, 1.0 - d * 2.0), 3.0) * 0.3;\n" +
  "    return vec4(col, 1.0);\n" +
  "}\n"

///|
#derive(Eq)
priv struct Model {
  hover : Double
  hover_target : Double
  mouse_x : Double
  mouse_y : Double
  click_time : Double?
  click_x : Double
  click_y : Double
}

///|
priv enum Msg {
  Frame
  Hover(Bool)
  Moved(Double, Double)
  Pressed(Double, Double)
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame =>
      (
        { ..m, hover: m.hover + (m.hover_target - m.hover) * 0.1 },
        @cmd.none,
      )
    Hover(on) =>
      (
        {
          ..m,
          hover_target: if on {
            1.0
          } else {
            0.0
          },
        },
        @cmd.none,
      )
    Moved(x, y) => ({ ..m, mouse_x: x, mouse_y: y }, @cmd.none)
    Pressed(x, y) =>
      (
        { ..m, click_time: Some(@demos.now()), click_x: x, click_y: y },
        @cmd.none,
      )
  }
}

///|
fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) }))
}

// ---- shader uniforms --------------------------------------------------------

///|
fn plasma_floats(t : Double, m : Model) -> Array[Double] {
  [t, m.hover]
}

///|
fn aurora_floats(
  t : Double,
  m : Model,
  bounds : (Double, Double, Double, Double)
) -> Array[Double] {
  let (u, v) = @demos.uv_in(bounds, m.mouse_x, m.mouse_y)
  [t, u, v]
}

///|
fn ripple_floats(
  t : Double,
  m : Model,
  bounds : (Double, Double, Double, Double)
) -> Array[Double] {
  match m.click_time {
    Some(t0) => {
      let (u, v) = @demos.uv_in(bounds, m.click_x, m.click_y)
      [t, t - t0, u, 1.0 - v]
    }
    None => [t, -1.0, 0.5, 0.5]
  }
}

// ---- styles (translated from the upstream const CSS) ------------------------

///|
fn body_style() -> Style {
  Style::new()
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .margin(Edge::all(0.0))
    .padding(Edge::all(18.0))
    .bg(Color::hex("#232323").unwrap())
}

///|
fn row_style() -> Style {
  Style::new().flex_row().gap(18.0)
}

///|
fn card_style() -> Style {
  Style::new().relative().width(300.0).height(250.0)
}

///|
fn cv_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width(300.0)
    .height(250.0)
    .radius(14.0)
}

///|
fn cap_style() -> Style {
  Style::new()
    .absolute()
    .left(0.0)
    .top(96.0)
    .width(300.0)
    .text_align(TextAlign::Center)
    .color(Color::hex("#ffffff").unwrap())
}

///|
fn h2_style() -> Style {
  Style::new().margin(Edge::all(0.0)).font_size(22.0)
}

///|
fn p_style() -> Style {
  Style::new().margin(Edge::trbl(4.0, 0.0, 0.0, 0.0)).font_size(12.0).opacity(0.8)
}

///|
fn demo_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: Color::hex("#232323").unwrap() }
}

// ---- handlers ---------------------------------------------------------------

///|
fn hover_attrs(emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build()
    .on_mouseenter(fn(_d) { emit(Hover(true)) })
    .on_mouseleave(fn(_d) { emit(Hover(false)) })
}

///|
fn move_attrs(emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build().on_mouse("mousemove", @cmd.Emit(fn(m) {
    emit(Moved(m.client_pos().x, m.client_pos().y))
  }))
}

///|
fn down_attrs(emit : @cmd.Emit[Msg]) -> @html.Attrs {
  @html.Attrs::build().on_mouse("mousedown", @cmd.Emit(fn(m) {
    emit(Pressed(m.client_pos().x, m.client_pos().y))
  }))
}

// ---- view -------------------------------------------------------------------

///|
fn paint_fx(
  fx : @demos.Fx,
  raster : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  floats : Array[Double]
) -> Unit {
  if !fx.draw(raster, x, y, w, h, floats) {
    let c = fx.fallback()
    let rgba : @kit.Rgba = {
      r: c.r.to_double() / 255.0,
      g: c.g.to_double() / 255.0,
      b: c.b.to_double() / 255.0,
      a: c.a,
    }
    raster.fill_rect(x, y, w, h, rgba)
  }
}

///|
fn caption(title : String, sub : String) -> Html {
  @html.div(style=cap_style(), [
    @html.h2(style=h2_style(), title),
    @html.p(style=p_style(), sub),
  ])
}

///|
fn view(
  m : Model,
  emit : @cmd.Emit[Msg],
  plasma : @demos.Fx,
  aurora : @demos.Fx,
  ripple : @demos.Fx
) -> Html {
  let t = @demos.now()
  let plasma_cv = @ui.canvas(
    "plasma",
    fn(raster, x, y, w, h) {
      paint_fx(plasma, raster, x, y, w, h, plasma_floats(t, m))
    },
    style=cv_style(),
  )
  let aurora_cv = @ui.canvas(
    "aurora",
    fn(raster, x, y, w, h) {
      paint_fx(
        aurora,
        raster,
        x,
        y,
        w,
        h,
        aurora_floats(t, m, (x, y, w, h)),
      )
    },
    style=cv_style(),
  )
  let ripple_cv = @ui.canvas(
    "ripple",
    fn(raster, x, y, w, h) {
      paint_fx(
        ripple,
        raster,
        x,
        y,
        w,
        h,
        ripple_floats(t, m, (x, y, w, h)),
      )
    },
    style=cv_style(),
  )
  @html.body(style=body_style(), [
    @html.div(style=row_style(), [
      @html.div(
        id="card-plasma",
        style=card_style(),
        attrs=hover_attrs(emit),
        [plasma_cv, caption("Plasma Button", "hover to speed up")],
      ),
      @html.div(
        id="card-aurora",
        style=card_style(),
        attrs=move_attrs(emit),
        [aurora_cv, caption("Aurora Card", "follows your cursor")],
      ),
      @html.div(
        id="card-ripple",
        style=card_style(),
        attrs=down_attrs(emit),
        [ripple_cv, caption("Ripple Field", "click to drop a wave")],
      ),
    ]),
  ])
}

///|
fn shaders_app() -> @ui.App {
  let plasma = @demos.Fx::new("plasma", PLASMA, 2, (120, 60, 200))
  let aurora = @demos.Fx::new("aurora", AURORA, 3, (20, 120, 100))
  let ripple = @demos.Fx::new("ripple", RIPPLE, 4, (20, 90, 140))
  let init : Model = {
    hover: 0.0,
    hover_target: 0.0,
    mouse_x: 0.0,
    mouse_y: 0.0,
    click_time: None,
    click_x: 0.0,
    click_y: 0.0,
  }
  @ui.elmish(
    model=init,
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit, plasma, aurora, ripple) },
  )
}

///|
fn story(s : @demos.Story) -> Unit {
  let _ = s.shot("00-idle")
  let _ = s.hover("card-plasma")
  s.play("01-hover-plasma", [0, 16, 48, 96])
  let _ = s.hover("card-aurora")
  s.play("02-aurora", [0, 48])
  let _ = s.click("card-ripple")
  s.play("03-ripple", [0, 48, 120])
}

///|
fn main {
  let app = shaders_app()
  @demos.run_app(
    app,
    title="BUI · shader components",
    width=990,
    height=290,
    theme=demo_theme(),
    story=story,
  )
}
