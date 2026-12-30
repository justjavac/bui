// Integration tests for @ui: Val memoization, state cells, headless
// mounting/rendering, click bubbling, layout bounds and timers.

///|
priv enum CounterMsg {
  Inc
  Dec
}

///|
fn counter_app() -> @ui.App {
  @ui.new(fn() {
    let (count, emit) = @ui.create_pure_state(0, update=fn(
      n : Int32,
      msg : CounterMsg,
    ) -> Int32 {
      match msg {
        Inc => n + 1
        Dec => n - 1
      }
    })
    count.view(fn(n : Int32) -> @html.Html {
      @html.div(
        id="app",
        style=@style.Style::new()
          .flex_col()
          .gap(8.0)
          .padding(@style.Edge::all(16.0))
          .bg(@style.Color::rgb(20, 20, 30)),
        [
          @html.h1(id="count", n.to_string()),
          @html.button(id="inc", on_click=emit(Inc), "+"),
          @html.button(id="dec", on_click=emit(Dec), "-"),
        ],
      )
    })
  })
}

///|
test "Val constant, map and map2 memoize by Eq" {
  let hits : Ref[Int32] = Ref(0)
  let base : @ui.Val[Int32] = @ui.Val::constant(3)
  let dbl = base.map(fn(x : Int32) -> Int32 {
    hits.val = hits.val + 1
    x * 2
  })
  inspect(dbl.evaluate(), content="6")
  inspect(dbl.evaluate(), content="6")
  inspect(hits.val, content="1")
  let touches : Ref[Int32] = Ref(0)
  let sum = base.map2(@ui.Val::constant(5), fn(a : Int32, b : Int32) -> Int32 {
    touches.val = touches.val + 1
    a + b
  })
  inspect(sum.evaluate(), content="8")
  inspect(sum.evaluate(), content="8")
  inspect(touches.val, content="1")
  let view_hits : Ref[Int32] = Ref(0)
  let v = base.view(fn(x : Int32) -> @html.Html {
    view_hits.val = view_hits.val + 1
    @html.span(x.to_string())
  })
  inspect(v.evaluate().render_to_string(), content="<span>3</span>")
  inspect(v.evaluate().render_to_string(), content="<span>3</span>")
  inspect(view_hits.val, content="1")
}

///|
test "counter mounts headless and renders initial text and bounds" {
  let s = counter_app().mount_headless(width=320, height=240)
  inspect(s.width(), content="320")
  inspect(s.height(), content="240")
  inspect(s.has_text("0"), content="true")
  inspect(s.has_text("+"), content="true")
  inspect(s.has_text("-"), content="true")
  let b = s.bounds("inc").unwrap()
  inspect(b.2 > 0.0 && b.3 > 0.0, content="true")
  let px = s.pixels().unwrap()
  inspect(px.length(), content="307200")
  s.free()
  @kit.text_sync()
}

///|
test "click on button emits a message, updates the model and repaints" {
  let s = counter_app().mount_headless(width=320, height=240)
  let (ix, iy, iw, ih) = s.bounds("inc").unwrap()
  inspect(s.click(ix + iw / 2.0, iy + ih / 2.0), content="true")
  inspect(s.has_text("1"), content="true")
  inspect(s.has_text("0"), content="false")
  let (dx, dy, dw, dh) = s.bounds("dec").unwrap()
  inspect(s.click(dx + dw / 2.0, dy + dh / 2.0), content="true")
  inspect(s.has_text("0"), content="true")
  inspect(s.click(dx + dw / 2.0, dy + dh / 2.0), content="true")
  inspect(s.has_text("-1"), content="true")
  // clicking empty space does nothing
  inspect(s.click(300.0, 230.0), content="false")
  inspect(s.has_text("-1"), content="true")
  s.free()
  @kit.text_sync()
}

///|
test "elmish builds a stateful app with view and update" {
  let app = @ui.elmish(
    model=10,
    view=fn(n : Int32, emit : @cmd.Emit[Int32]) -> @html.Html {
      @html.div([@html.button(id="inc", on_click=emit(n), n.to_string())])
    },
    update=fn(n : Int32, delta : Int32, _emit) -> (Int32, @cmd.Cmd) {
      (n + delta, @cmd.none)
    },
  )
  let s = app.mount_headless(width=200, height=100)
  inspect(s.has_text("10"), content="true")
  let (x, y, w, h) = s.bounds("inc").unwrap()
  inspect(s.click(x + w / 2.0, y + h / 2.0), content="true")
  inspect(s.has_text("20"), content="true")
  s.free()
  @kit.text_sync()
}

///|
test "styled element paints its background and text pixels" {
  let app = @ui.new(fn() {
    let v : @ui.Val[Int32] = @ui.Val::constant(1)
    v.view(fn(_n : Int32) -> @html.Html {
      @html.div(
        id="card",
        style=@style.Style::new()
          .padding(@style.Edge::all(10.0))
          .bg(@style.Color::rgb(200, 40, 40))
          .fg(@style.Color::rgb(255, 255, 255))
          .radius(6.0),
        [@html.span("Hello")],
      )
    })
  })
  let s = app.mount_headless(width=200, height=100)
  let b = s.bounds("card").unwrap()
  inspect((b.0, b.1).to_string(), content="(0, 0)")
  let px = s.pixels().unwrap()
  // pixel near the card's right-middle area must be the card red (premultiplied
  // BGRA: B=40, G=40, R=200, A=255)
  let x = (b.0 + b.2 - 10.0).to_int()
  let y = (b.1 + b.3 / 2.0).to_int()
  let o = (y * 200 + x) * 4
  inspect(
    (px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int()).to_string(),
    content="(40, 40, 200)",
  )
  inspect(s.has_text("Hello"), content="true")
  s.free()
  @kit.text_sync()
}

///|
test "delayed command fires with the virtual clock" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (n, emit) = @ui.create_state_with_init(
      init=fn(emit : @cmd.Emit[Int32]) -> (Int32, @cmd.Cmd) {
        (0, @cmd.delay(emit(1), 50))
      },
      update=fn(
        n : Int32,
        msg : Int32,
        _emit : @cmd.Emit[Int32],
      ) -> (Int32, @cmd.Cmd) {
        (n + msg, @cmd.none)
      },
    )
    n.view(fn(v : Int32) -> @html.Html {
      @html.div([@html.span(id="v", v.to_string())])
    })
  })
  let s = app.mount_headless(width=120, height=60)
  inspect(s.has_text("0"), content="true")
  s.tick(25)
  inspect(s.has_text("0"), content="true")
  s.tick(25)
  inspect(s.has_text("1"), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "custom_cmd runs immediately and can queue follow-up commands" {
  @ui.reset_runtime()
  let log : Ref[Int32] = Ref(0)
  let cmd = @cmd.custom_cmd(fn(sched) {
    log.val = log.val + 1
    sched.add(@cmd.custom_cmd(fn(_s) { log.val = log.val + 10 }))
  })
  run_test_cmd(cmd)
  inspect(log.val, content="11")
  @ui.reset_runtime()
}

///|
fn run_test_cmd(cmd : @cmd.Cmd) -> Unit {
  let app = @ui.new(fn() {
    let (n, emit) = @ui.create_pure_state(0, update=fn(
      n : Int32,
      msg : Int32,
    ) -> Int32 {
      n + msg
    })
    n.view(fn(v : Int32) -> @html.Html {
      @html.div([
        @html.button(id="go", on_click=emit(1), "go"),
        @html.span(v.to_string()),
      ])
    })
  })
  let s = app.mount_headless(width=100, height=60)
  // exercise the scheduler directly through a click that returns `cmd`
  let (x, y, w, h) = s.bounds("go").unwrap()
  let s2 = action_app(cmd)
  let _ = s
  let _ = (x, y, w, h)
  let (x2, y2, w2, h2) = s2.bounds("run").unwrap()
  let _ = s2.click(x2 + w2 / 2.0, y2 + h2 / 2.0)
  s2.free()
  s.free()
  @kit.text_sync()
}

///|
fn action_app(cmd : @cmd.Cmd) -> @ui.Session {
  let app = @ui.new(fn() {
    let (n, _emit) = @ui.create_pure_state(0, update=fn(
      n : Int32,
      msg : Int32,
    ) -> Int32 {
      n + msg
    })
    n.view(fn(v : Int32) -> @html.Html {
      @html.div([@html.button(id="run", on_click=cmd, v.to_string())])
    })
  })
  app.mount_headless(width=100, height=60)
}
