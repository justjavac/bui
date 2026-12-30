// CI pipeline: a GitHub Actions workflow as a node graph painted with
// `Painter` (nodes, bezier links, sockets, progress) on a timeline. Port of
// upstream demos/src/bin/pipeline.rs to typed `Style` + `@ui` + kit canvas.

using @ui {type Html}
using @style {type Style, type Color, type Edge, type Dim}

///|
const PACE : Double = 0.45
const NODE_W : Double = 176.0
const NODE_H : Double = 74.0

///|
priv struct Job {
  name : String
  color : Int
  x : Double
  y : Double
  secs : Double
  needs : Array[Int]
}

///|
fn jobs() -> Array[Job] {
  [
    { name: "actions/checkout", color: 0x6b4c9a, x: 30.0, y: 190.0, secs: 1.0, needs: [] },
    { name: "Lint · clippy", color: 0x4772b3, x: 280.0, y: 30.0, secs: 2.0, needs: [0] },
    { name: "Build · ubuntu", color: 0x2e8b57, x: 280.0, y: 140.0, secs: 4.0, needs: [0] },
    { name: "Build · windows", color: 0x2e8b57, x: 280.0, y: 250.0, secs: 5.0, needs: [0] },
    { name: "Build · macos", color: 0x2e8b57, x: 280.0, y: 360.0, secs: 4.0, needs: [0] },
    { name: "Test · matrix", color: 0xc26a1b, x: 540.0, y: 190.0, secs: 3.0, needs: [1, 2, 3, 4] },
    { name: "Package · wheels", color: 0xb03a5b, x: 770.0, y: 190.0, secs: 2.0, needs: [5] },
    { name: "Publish · release", color: 0xb03a5b, x: 1000.0, y: 190.0, secs: 1.0, needs: [6] },
  ]
}

///|
const FLAKY : Int = 5

///|
#derive(Eq)
priv enum JobState {
  Queued
  Running(Double)
  Done
  Failed
  Skipped
}

///|
/// `(start, end)` in schedule units for each job, from its `needs`.
fn schedule() -> Array[(Double, Double)] {
  let js = jobs()
  let out : Array[(Double, Double)] = []
  for i = 0; i < js.length(); i = i + 1 {
    let mut start = 0.0
    for n in js[i].needs {
      let prev_end = out[n].1
      if prev_end > start {
        start = prev_end
      }
    }
    out.push((start, start + js[i].secs))
  }
  out
}

///|
/// Every job's state `t` units into a run; jobs after a failure are skipped.
fn states_at(t : Double, fail : Bool) -> Array[JobState] {
  let js = jobs()
  let sch = schedule()
  let out : Array[JobState] = []
  for i = 0; i < js.length(); i = i + 1 {
    let (a, b) = sch[i]
    let mut skipped = false
    for n in js[i].needs {
      match out[n] {
        Failed | Skipped => skipped = true
        _ => ()
      }
    }
    let st = if skipped {
      JobState::Skipped
    } else if t >= b {
      if fail && i == FLAKY {
        JobState::Failed
      } else {
        JobState::Done
      }
    } else if t >= a {
      JobState::Running((t - a) / (b - a))
    } else {
      JobState::Queued
    }
    out.push(st)
  }
  out
}

///|
fn tint(s : JobState) -> Int {
  match s {
    Running(_) => 0xe8b30d
    Done => 0x4caf50
    Failed => 0xe5534b
    Queued | Skipped => 0x8a8a8a
  }
}

///|
#derive(Eq)
priv struct Model {
  started : Double?
  fail : Bool
  now_s : Double
}

///|
priv enum Msg {
  Frame
  Run
  ToggleFail(Bool)
}

///|
fn elapsed_of(m : Model) -> Double {
  match m.started {
    Some(s) => (m.now_s - s) / PACE
    None => -1.0
  }
}

///|
fn is_finished(t : Double, fail : Bool) -> Bool {
  let st = states_at(t, fail)
  for i = 0; i < st.length(); i = i + 1 {
    match st[i] {
      Done | Failed | Skipped => ()
      _ => return false
    }
  }
  true
}

///|
fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => ({ ..m, now_s: @demos.now() }, @cmd.none)
    Run => {
      let n = @demos.now()
      ({ ..m, started: Some(n), now_s: n }, @cmd.none)
    }
    ToggleFail(b) => ({ ..m, fail: b }, @cmd.none)
  }
}

///|
fn subscriptions(m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  let t = elapsed_of(m)
  if m.started is Some(_) && !is_finished(t, m.fail) {
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) }))
  } else {
    @sub.none
  }
}

// ---- graph painting (kit canvas display list via Painter) ------------------

///|
fn link_curve(p : @demos.Painter, x1 : Double, y1 : Double, x2 : Double, y2 : Double, color : Int, width : Double) -> Unit {
  let d0 = (x2 - x1).abs() * 0.5
  let d = if d0 > 40.0 { d0 } else { 40.0 }
  let pts : Array[(Double, Double)] = []
  for i = 0; i <= 24; i = i + 1 {
    let t = i.to_double() / 24.0
    let u = 1.0 - t
    let (a, b, c, e) = (u * u * u, 3.0 * u * u * t, 3.0 * u * t * t, t * t * t)
    pts.push((
      a * x1 + b * (x1 + d) + c * (x2 - d) + e * x2,
      a * y1 + b * y1 + c * y2 + e * y2,
    ))
  }
  p.line(pts, @demos.rgb(color), width)
}

///|
fn paint_graph(b : @demos.RectF, p : @demos.Painter, st : Array[JobState], t : Double) -> Unit {
  let (ox, oy) = (b.x, b.y)
  p.fill(b, @demos.rgb(0x232323))
  let mut y = 0.0
  while y < b.h {
    let mut x = 0.0
    while x < b.w {
      p.fill(@demos.RectF::new(ox + x, oy + y, 1.5, 1.5), @demos.rgb(0x333333))
      x += 20.0
    }
    y += 20.0
  }
  let js = jobs()
  let out_sock = fn(j : Job) -> (Double, Double) { (ox + j.x + NODE_W, oy + j.y + 34.0) }
  let in_sock = fn(j : Job, k : Int) -> (Double, Double) { (ox + j.x, oy + j.y + 34.0 + k.to_double() * 9.0) }
  for i = 0; i < js.length(); i = i + 1 {
    let j = js[i]
    for k = 0; k < j.needs.length(); k = k + 1 {
      let n = j.needs[k]
      let c = tint(st[i])
      let (sx, sy) = out_sock(js[n])
      let (tx, ty) = in_sock(j, k)
      let w = match st[i] {
        Running(_) => 3.0
        _ => 2.2
      }
      link_curve(p, sx, sy, tx, ty, c, w)
      if st[i] is Running(_) {
        let f = @demos.fract(t * 1.6)
        let px = sx + (tx - sx) * f
        let py = sy + (ty - sy) * (f * f * (3.0 - 2.0 * f))
        p.oval(
          @demos.RectF::new(px - 4.0, py - 4.0, 8.0, 8.0),
          @demos.rgb(0xffe27a),
          @demos.rgb(0x000000),
          0.0,
        )
      }
    }
  }
  for i = 0; i < js.length(); i = i + 1 {
    let j = js[i]
    let (x, y) = (ox + j.x, oy + j.y)
    let s = st[i]
    let ring = match s {
      Running(_) | Failed => tint(s)
      _ => 0x111111
    }
    p.quad(
      @demos.RectF::new(x - 2.0, y - 2.0, NODE_W + 4.0, NODE_H + 4.0),
      8.0,
      @demos.rgba(0x00000055U),
      @demos.rgb(ring),
      2.0,
    )
    p.quad(
      @demos.RectF::new(x, y, NODE_W, NODE_H),
      6.0,
      @demos.rgb(0x353535),
      @demos.rgb(0x111111),
      1.0,
    )
    p.quad(
      @demos.RectF::new(x, y, NODE_W, 22.0),
      6.0,
      @demos.rgb(j.color),
      @demos.rgb(j.color),
      0.0,
    )
    p.oval(
      @demos.RectF::new(x + 7.0, y + 7.0, 8.0, 8.0),
      @demos.rgb(tint(s)),
      @demos.rgb(0x000000),
      1.0,
    )
    p.text(x + 21.0, y + 4.0, j.name, 12.0, @demos.rgb(0xffffff))
    let label = match s {
      Queued => "queued"
      Running(f) => "running " + @demos.fmt_fixed(f * 100.0, 0) + "%"
      Done => "success · " + @demos.fmt_fixed(j.secs * 10.0, 0) + "s"
      Failed => "failed (exit 1)"
      Skipped => "skipped"
    }
    p.text(x + 10.0, y + 30.0, label, 11.0, @demos.rgb(0xbbbbbb))
    let frac = match s {
      Running(f) => f
      Done | Failed => 1.0
      _ => 0.0
    }
    p.quad(
      @demos.RectF::new(x + 10.0, y + 54.0, NODE_W - 20.0, 5.0),
      2.5,
      @demos.rgb(0x222222),
      @demos.rgb(0x222222),
      0.0,
    )
    if frac > 0.0 {
      p.quad(
        @demos.RectF::new(x + 10.0, y + 54.0, (NODE_W - 20.0) * frac, 5.0),
        2.5,
        @demos.rgb(tint(s)),
        @demos.rgb(tint(s)),
        0.0,
      )
    }
    if i != 0 {
      for k = 0; k < j.needs.length(); k = k + 1 {
        let (sx, sy) = in_sock(j, k)
        p.oval(
          @demos.RectF::new(sx - 5.0, sy - 5.0, 10.0, 10.0),
          @demos.rgb(0xc7c729),
          @demos.rgb(0x000000),
          1.0,
        )
      }
    }
    if i != js.length() - 1 {
      let (sx, sy) = out_sock(j)
      p.oval(
        @demos.RectF::new(sx - 5.0, sy - 5.0, 10.0, 10.0),
        @demos.rgb(0xc7c729),
        @demos.rgb(0x000000),
        1.0,
      )
    }
  }
}

// ---- styles -----------------------------------------------------------------

///|
fn body_style() -> Style {
  Style::new()
    .flex_col()
    .width_dim(Dim::pct(100.0))
    .height_dim(Dim::pct(100.0))
    .margin(Edge::all(0.0))
    .bg(Color::rgb(29, 29, 29))
    .color(Color::rgb(217, 217, 217))
    .font_size(12.0)
}

///|
fn bar_style() -> Style {
  Style::new()
    .flex_row()
    .align(@style.Align::Center)
    .gap(10.0)
    .height(30.0)
    .shrink(0.0)
    .padding(Edge::trbl(0.0, 10.0, 0.0, 10.0))
    .bg(Color::rgb(37, 37, 37))
    .border({ width: Edge::trbl(0.0, 0.0, 1.0, 0.0), color: Color::rgb(17, 17, 17), radius: 0.0 })
}

///|
fn graph_style() -> Style {
  Style::new().grow(1.0).shrink(1.0).basis(Dim::px(0.0)).min_height(0.0)
}

///|
fn log_style() -> Style {
  Style::new()
    .height(150.0)
    .shrink(0.0)
    .bg(Color::rgb(22, 22, 22))
    .border({ width: Edge::trbl(1.0, 0.0, 0.0, 0.0), color: Color::black(), radius: 0.0 })
    .padding(Edge::trbl(6.0, 10.0, 6.0, 10.0))
    .font_family("monospace")
    .font_size(11.0)
    .color(Color::rgb(154, 154, 154))
    .overflow(@style.Overflow::Auto)
}

///|
fn row_log_style(cls : String) -> Style {
  let c = match cls {
    "ok" => Color::rgb(76, 175, 80)
    "run" => Color::rgb(232, 179, 13)
    "fail" => Color::rgb(229, 83, 75)
    _ => Color::rgb(154, 154, 154)
  }
  Style::new().color(c).line_height(1.45)
}

///|
fn demo_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: Color::rgb(29, 29, 29), font_size: 12.0, font_family: "monospace" }
}

// ---- view -------------------------------------------------------------------

///|
fn fmt_secs(u : Double) -> String {
  let s = u * 10.0
  let txt = @demos.fmt_fixed(s, 1)
  @demos.pad_left(txt, 5, ch=' ')
}

///|
fn log_lines(t : Double, fail : Bool) -> Array[Html] {
  let out : Array[Html] = []
  if t < 0.0 {
    out.push(@html.div("Press Run workflow."))
  }
  let js = jobs()
  let sch = schedule()
  for i = 0; i < js.length(); i = i + 1 {
    let j = js[i]
    if st_is_skipped(states_at(t, fail), i) {
      continue
    }
    if t >= sch[i].0 {
      out.push(
        @html.div(style=row_log_style("run"), "[" + fmt_secs(sch[i].0) + "s] ▶ " + j.name),
      )
    }
    match states_at(t, fail)[i] {
      Done =>
        out.push(
          @html.div(style=row_log_style("ok"), "[" + fmt_secs(sch[i].1) + "s] ✔ " + j.name),
        )
      Failed =>
        out.push(
          @html.div(style=row_log_style("fail"), "[" + fmt_secs(sch[i].1) + "s] ✖ " + j.name + " — 1 test failed on macos-14"),
        )
      _ => ()
    }
  }
  if t >= 0.0 && is_finished(t, fail) {
    if fail {
      out.push(
        @html.div(style=row_log_style("fail"), "Workflow failed: downstream jobs skipped"),
      )
    } else {
      out.push(@html.div(style=row_log_style("ok"), "Workflow succeeded"))
    }
  }
  out
}

///|
fn st_is_skipped(st : Array[JobState], i : Int) -> Bool {
  st[i] is Skipped
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg]) -> Html {
  let t = elapsed_of(m)
  let st = if t < 0.0 {
    let q : Array[JobState] = []
    for _i = 0; _i < jobs().length(); _i = _i + 1 {
      q.push(Queued)
    }
    q
  } else {
    states_at(t, m.fail)
  }
  @html.body(style=body_style(), [
    @html.div(style=bar_style(), [
      @html.b(style=Style::new().font_weight(700.0), ".github/workflows/ci.yml"),
      @html.div(style=Style::new().grow(1.0), ""),
      @html.div(
        style=Style::new().flex_row().align(@style.Align::Center).gap(6.0),
        [
          @demos.checkbox_input(m.fail, fn(b) { emit(ToggleFail(b)) }, id="fail-check"),
          @html.span("Make the test job fail"),
        ],
      ),
      @html.button(
        id="run",
        style=Style::new().margin(Edge::all(0.0)).padding(Edge::xy(10.0, 2.0)).radius(4.0),
        on_click=emit(Run),
        "▶ Run workflow",
      ),
    ]),
    @demos.kit_canvas(
      "pipeline-graph",
      fn(b, p) { paint_graph(b, p, st, t) },
      style=graph_style(),
    ),
    @html.div(style=log_style(), log_lines(t, m.fail)),
  ])
}

///|
fn pipeline_app() -> @ui.App {
  @ui.elmish(
    model={ started: None, fail: false, now_s: @demos.now() },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
    view=fn(m, emit) { view(m, emit) },
  )
}

///|
fn story(s : @demos.Story) -> Unit {
  let _ = s.shot("00-idle")
  let _ = s.click("fail-check")
  let _ = s.shot("01-fail-armed")
  let _ = s.click("fail-check")
  let _ = s.click("run")
  s.play("02-run", [0, 800, 1800, 3600, 6000])
  let _ = s.click("fail-check")
  let _ = s.click("run")
  s.play("03-failing-run", [0, 3600, 6000])
}

///|
fn main {
  @demos.run_app(
    pipeline_app(),
    title="BUI · CI pipeline",
    width=1210,
    height=620,
    theme=demo_theme(),
    story=story,
  )
}
