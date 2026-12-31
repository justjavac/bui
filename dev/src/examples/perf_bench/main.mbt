// Persistent headless frame benchmark for `justjavac/bui-rabbita`.
//
// Scenarios exercise the MoonBit reactive pipeline plus headless raster paint:
//   empty    static minimal tree (paint dominates)
//   list     40 rows with a rotating active-row highlight (style patch path)
//   animate  moving box via transform (paint-only updates)
//   layout   resizing box (full layout pass)
//
// Usage:
//   moon run dev/src/examples/perf_bench --target native -- \
//     --scenario list --frames 120 --budget-ms 8.3
//
// `--budget-ms X` fails with exit code 1 when p95 frame time exceeds X ms.
// Run with `BUI_PROFILE=1` or `BUI_PROFILE=each` to also print `frame ms:`
// profiler lines on stderr (averages every 60 frames / every frame).

using @ui {type Html, type Val}

///|
extern "c" fn bench_now_ms_ffi() -> Double = "bench_now_ms"

///|
extern "c" fn bench_exit_ffi(code : Int) -> Unit = "bench_exit"

///|
fn arg_value(flag : String) -> String? {
  let args = @env.args()
  for i = 0; i + 1 < args.length(); i = i + 1 {
    if args[i] == flag {
      return Some(args[i + 1])
    }
  }
  None
}

///|
fn parse_int(s : String, fallback : Int) -> Int {
  if s.is_empty() {
    return fallback
  }
  let mut n = 0
  for c in s {
    let d = c.to_int() - 48
    if d < 0 || d > 9 {
      return fallback
    }
    n = n * 10 + d
  }
  n
}

///|
fn parse_double(s : String, fallback : Double) -> Double {
  // Enough for CLI budgets such as `8.3` and `16.67`; invalid input falls back.
  if s.is_empty() {
    return fallback
  }
  let mut whole = 0
  let mut frac = 0.0
  let mut scale = 1.0
  let mut seen_dot = false
  let mut seen_digit = false
  for c in s {
    if c == '.' {
      if seen_dot {
        return fallback
      }
      seen_dot = true
    } else {
      let d = c.to_int() - 48
      if d < 0 || d > 9 {
        return fallback
      }
      seen_digit = true
      if seen_dot {
        scale = scale * 10.0
        frac = frac * 10.0 + d.to_double()
      } else {
        whole = whole * 10 + d
      }
    }
  }
  if !seen_digit {
    return fallback
  }
  whole.to_double() + frac / scale
}

///|
fn row_style(active : Bool) -> @style.Style {
  let bg = if active {
    @style.Color::rgb(48, 72, 112)
  } else {
    @style.Color::rgb(28, 30, 38)
  }
  @style.Style::new()
    .flex_row()
    .gap(8.0)
    .padding(@style.Edge::xy(10.0, 4.0))
    .width(420.0)
    .height(22.0)
    .bg(bg)
}

///|
fn text_style() -> @style.Style {
  @style.Style::new().font_size(13.0).fg(@style.Color::rgb(225, 228, 235))
}

///|
fn empty_view() -> Html {
  @html.div(style=@style.Style::new().width(640.0).height(480.0).bg(
    @style.Color::rgb(18, 19, 24),
  ), [
    @html.span(style=text_style(), "perf_bench empty"),
  ])
}

///|
fn list_view(tick : Int) -> Html {
  let active = tick % 40
  let rows : Array[Html] = []
  for i = 0; i < 40; i = i + 1 {
    rows.push(
      @html.div(style=row_style(i == active), [
        @html.span(style=text_style(), "Row " + i.to_string()),
      ]),
    )
  }
  @html.div(
    style=@style.Style::new()
      .flex_col()
      .gap(2.0)
      .padding(@style.Edge::all(8.0))
      .width(640.0)
      .height(480.0)
      .bg(@style.Color::rgb(18, 19, 24)),
    rows,
  )
}

///|
fn animate_view(tick : Int) -> Html {
  let x = (tick % 200).to_double()
  let tf = @style.Transform::from_funcs([
    @style.TransformFunc::TranslateX(@style.Dim::px(x)),
  ])
  let no_children : Array[Html] = []
  @html.div(style=@style.Style::new().width(640.0).height(480.0).bg(
    @style.Color::rgb(18, 19, 24),
  ), [
    @html.div(style=@style.Style::new().width(120.0).height(80.0).transform(
      tf,
    ).bg(@style.Color::rgb(80, 140, 220)), no_children),
  ])
}

///|
fn layout_view(tick : Int) -> Html {
  let w = 120.0 + (tick % 200).to_double()
  let no_children : Array[Html] = []
  @html.div(style=@style.Style::new().flex_row().width(640.0).height(480.0).bg(
    @style.Color::rgb(18, 19, 24),
  ), [
    @html.div(style=@style.Style::new().width(w).height(60.0).bg(
      @style.Color::rgb(80, 180, 120),
    ), no_children),
    @html.span(style=text_style(), "layout"),
  ])
}

///|
fn make_app(scenario : String, tick : Ref[Int]) -> @ui.App {
  @ui.new(fn() -> Val[Html] {
    match scenario {
      "empty" => Val::constant(empty_view())
      "animate" => @ui.val_new(fn() -> Html { animate_view(tick.val) })
      "layout" => @ui.val_new(fn() -> Html { layout_view(tick.val) })
      _ => @ui.val_new(fn() -> Html { list_view(tick.val) })
    }
  })
}

///|
fn percentile(sorted : Array[Double], pct : Int) -> Double {
  let n = sorted.length()
  if n == 0 {
    return 0.0
  }
  let idx = (n * pct) / 100
  let i = if idx >= n {
    n - 1
  } else {
    idx
  }
  sorted[i]
}

///|
fn main {
  let scenario = arg_value("--scenario").unwrap_or("list")
  let frames = parse_int(arg_value("--frames").unwrap_or("120"), 120)
  let budget_ms = parse_double(arg_value("--budget-ms").unwrap_or("0"), 0.0)
  let warmup = 10
  let tick : Ref[Int] = Ref(0)
  let app = make_app(scenario, tick)
  let session = app.mount_headless(width=640, height=480)
  for i = 0; i < warmup; i = i + 1 {
    tick.val = i
    session.flush()
  }
  let times : Array[Double] = []
  for i = 0; i < frames; i = i + 1 {
    tick.val = i
    let t0 = bench_now_ms_ffi()
    session.flush()
    let dt = bench_now_ms_ffi() - t0
    times.push(dt)
  }
  let mut sum = 0.0
  for dt in times {
    sum = sum + dt
  }
  times.sort_by(fn(a : Double, b : Double) -> Int {
    if a < b {
      -1
    } else if a > b {
      1
    } else {
      0
    }
  })
  let avg = if frames > 0 {
    sum / frames.to_double()
  } else {
    0.0
  }
  let p50 = percentile(times, 50)
  let p95 = percentile(times, 95)
  let max = if times.length() > 0 {
    times[times.length() - 1]
  } else {
    0.0
  }
  let status = if budget_ms > 0.0 && p95 > budget_ms {
    "FAIL"
  } else {
    "OK"
  }
  println(
    "perf_bench scenario=" +
    scenario +
    " frames=" +
    frames.to_string() +
    " avg=" +
    avg.to_string() +
    " p50=" +
    p50.to_string() +
    " p95=" +
    p95.to_string() +
    " max=" +
    max.to_string() +
    " budget_ms=" +
    budget_ms.to_string() +
    " status=" +
    status,
  )
  session.free()
  @kit.text_sync()
  if status == "FAIL" {
    bench_exit_ffi(1)
  }
}
