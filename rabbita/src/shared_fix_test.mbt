// Regression tests for shared runtime fixes: ancestor `:hover`/`:active`,
// post-transform ancestor clipping, layer subtree bounds, controlled input
// `change` commit, and empty clip intersections.

///|
fn sf_rgb(s : @ui.Session, x : Int32, y : Int32) -> (Int32, Int32, Int32) {
  let px = s.pixels().unwrap()
  let o = (y * s.width() + x) * 4
  // Session::pixels returns 0xAARRGGBB little endian: B, G, R, A.
  (px[o + 2].to_int(), px[o + 1].to_int(), px[o].to_int())
}

///|
fn sf_has_green(
  s : @ui.Session,
  x0 : Int32,
  y0 : Int32,
  x1 : Int32,
  y1 : Int32,
) -> Bool {
  for y = y0; y < y1; y = y + 1 {
    for x = x0; x < x1; x = x + 1 {
      let (r, g, b) = sf_rgb(s, x, y)
      if g > 150 && r < 80 && b < 80 {
        return true
      }
    }
  }
  false
}

///|
test "ancestor hover and active apply when pointer is over a child" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(200.0)
          .height(120.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="card",
            style=@style.Style::new()
              .absolute()
              .left(10.0)
              .top(10.0)
              .width(120.0)
              .height(40.0)
              .bg(@style.Color::rgb(40, 40, 40))
              .hover(@style.Style::new().bg(@style.Color::rgb(200, 30, 30)))
              .active(@style.Style::new().bg(@style.Color::rgb(30, 200, 30))),
            [
              @html.div(
                id="inner",
                style=@style.Style::new().width(30.0).height(40.0),
                empty,
              ),
            ],
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=200, height=120)
  let before = sf_rgb(s, 110, 30)
  assert_true(before.0 < 60)
  // Hover over the small child at x=15, then sample parent-only area x=110.
  let _ = s.mouse_move(15.0, 30.0)
  let hov = sf_rgb(s, 110, 30)
  assert_true(hov.0 > 150 && hov.1 < 60)
  // Press over the child: parent's :active must also apply.
  let _ = s.press(15.0, 30.0)
  let act = sf_rgb(s, 110, 30)
  assert_true(act.1 > 150 && act.0 < 60)
  let _ = s.release(15.0, 30.0)
  s.free()
  @kit.text_sync()
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
}

///|
test "transformed child inside overflow hidden is clipped after transform" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(200.0)
          .height(200.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="box",
            style=@style.Style::new()
              .absolute()
              .left(20.0)
              .top(20.0)
              .width(100.0)
              .height(60.0)
              .overflow(@style.Hidden),
            [
              @html.div(
                id="mover",
                style=@style.Style::new()
                  .absolute()
                  .left(10.0)
                  .top(90.0)
                  .width(40.0)
                  .height(40.0)
                  .bg(@style.Color::rgb(220, 0, 0))
                  .translate(0.0, -50.0),
                empty,
              ),
            ],
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=200, height=200)
  // Mover painted at page y=60..100 (box is y=20..80, x=20..120).
  let inside = sf_rgb(s, 40, 65)
  assert_true(inside.0 > 180 && inside.1 < 50)
  // Below box bottom (y=90) but still inside mover's transformed box: clipped.
  let outside = sf_rgb(s, 40, 90)
  assert_true(outside.0 < 60 && outside.1 < 60 && outside.2 < 60)
  s.free()
  @kit.text_sync()
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
}

///|
test "layer subtree bounds cover zero-size wrappers and overflowing children" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(240.0)
          .height(160.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            id="zero",
            style=@style.Style::new()
              .absolute()
              .left(40.0)
              .top(40.0)
              .width(0.0)
              .height(0.0)
              .rotate(10.0),
            [
              @html.div(
                style=@style.Style::new()
                  .absolute()
                  .left(10.0)
                  .top(5.0)
                  .width(30.0)
                  .height(20.0)
                  .bg(@style.Color::rgb(0, 200, 0)),
                empty,
              ),
            ],
          ),
          @html.div(
            id="small",
            style=@style.Style::new()
              .absolute()
              .left(130.0)
              .top(40.0)
              .width(20.0)
              .height(20.0)
              .rotate(5.0),
            [
              @html.div(
                style=@style.Style::new()
                  .absolute()
                  .left(25.0)
                  .top(0.0)
                  .width(20.0)
                  .height(20.0)
                  .bg(@style.Color::rgb(0, 200, 0)),
                empty,
              ),
            ],
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=240, height=160)
  assert_true(sf_has_green(s, 42, 42, 95, 95))
  assert_true(sf_has_green(s, 155, 35, 195, 70))
  s.free()
  @kit.text_sync()
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
}

///|
#derive(Eq)
priv struct SfForm {
  text : String
  committed : String
}

///|
priv enum SfMsg {
  SfIn(String)
  SfCh(String)
}

///|
test "controlled input emits change on Enter and renders deterministically" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    let (model, emit) = @ui.create_pure_state({ text: "a", committed: "", }, update=fn(
      m : SfForm,
      msg : SfMsg,
    ) -> SfForm {
      match msg {
        SfIn(s) => { ..m, text: s, }
        SfCh(s) => { ..m, committed: s, }
      }
    })
    model.view(fn(m : SfForm) {
      @html.div(style=@style.Style::new().width(240.0).height(80.0), [
        @html.input(
          id="inp",
          value=m.text,
          style=@style.Style::new().width(180.0).height(28.0),
          on_input=@cmd.Emit(fn(s : String) { emit(SfIn(s)) }),
          on_change=@cmd.Emit(fn(s : String) { emit(SfCh(s)) }),
        ),
        @html.span(id="committed", "c=" + m.committed),
      ])
    })
  })
  let s = app.mount_headless(width=240, height=80)
  assert_true(s.focus_id("inp"))
  let _ = s.key("z", "z", 0)
  inspect(s.native_input_text("inp").unwrap(), content="az")
  assert_true(s.markup().contains("<span id=\"committed\">c=</span>"))
  let _ = s.key("", "Return", 0)
  assert_true(s.markup().contains("<span id=\"committed\">c=az</span>"))
  s.flush()
  let p1 = s.pixels()
  s.flush()
  assert_true(p1 == s.pixels())
  s.free()
  @kit.text_sync()
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
}

///|
test "disjoint overflow intersection yields an empty clip, not a reset clip" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        style=@style.Style::new()
          .width(200.0)
          .height(200.0)
          .bg(@style.Color::rgb(40, 40, 40)),
        [
          @html.div(
            style=@style.Style::new()
              .absolute()
              .left(0.0)
              .top(0.0)
              .width(40.0)
              .height(40.0)
              .overflow(@style.Hidden),
            [
              @html.div(
                style=@style.Style::new()
                  .absolute()
                  .left(100.0)
                  .top(0.0)
                  .width(40.0)
                  .height(40.0)
                  .overflow(@style.Hidden),
                [
                  @html.div(
                    style=@style.Style::new()
                      .absolute()
                      .left(0.0)
                      .top(10.0)
                      .width(30.0)
                      .height(20.0)
                      .bg(@style.Color::rgb(0, 220, 0)),
                    empty,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=200, height=200)
  let p = sf_rgb(s, 110, 20)
  assert_true(p.0 < 60 && p.1 < 60 && p.2 < 60)
  s.free()
  @kit.text_sync()
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
}
