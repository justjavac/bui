// Regression tests for native island programmatic sync (silent value writes,
// INumber numeric value sync) and single-property transition filtering.

///|
#derive(Eq)
priv struct ItfState {
  checked : Bool
  num : String
  range : String
  events : String
}

///|
priv enum ItfMsg {
  FlipAll
  NativeEv(String, String)
}

///|
test "programmatic checkbox range number sync emits no echo and number syncs value" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (model, emit) = @ui.create_pure_state(
      { checked: false, num: "11", range: "20", events: "", },
      update=fn(m : ItfState, msg : ItfMsg) -> ItfState {
        match msg {
          FlipAll => { ..m, checked: !m.checked, num: "25", range: "60", }
          NativeEv(k, v) => { ..m, events: m.events + k + ":" + v + ";", }
        }
      },
    )
    model.view(fn(m : ItfState) {
      @html.div(style=@style.Style::new().width(320.0).height(180.0), [
        @html.input(
          id="cb",
          input_type=@html.Checkbox,
          checked=m.checked,
          style=@style.Style::new().width(20.0).height(20.0),
          on_input=@cmd.Emit(fn(s : String) {
            emit(ItfMsg::NativeEv("cb-in", s))
          }),
          on_change=@cmd.Emit(fn(s : String) {
            emit(ItfMsg::NativeEv("cb-ch", s))
          }),
        ),
        @html.input(
          id="rg",
          input_type=@html.Range,
          min=0,
          max=100,
          value=m.range,
          style=@style.Style::new().width(120.0).height(20.0),
          on_input=@cmd.Emit(fn(s : String) {
            emit(ItfMsg::NativeEv("rg-in", s))
          }),
        ),
        @html.input(
          id="nm",
          input_type=@html.Number,
          min=0,
          max=100,
          value=m.num,
          style=@style.Style::new().width(100.0).height(26.0),
          on_input=@cmd.Emit(fn(s : String) {
            emit(ItfMsg::NativeEv("nm-in", s))
          }),
        ),
        @html.button(id="flip", on_click=emit(ItfMsg::FlipAll), "flip"),
        @html.span(id="ev", "ev=" + m.events),
      ])
    })
  })
  let s = app.mount_headless(width=320, height=180)
  inspect(s.native_input_text("nm").unwrap(), content="11")
  assert_true(s.native_input_checked("cb") == Some(false))
  let fb = s.bounds("flip").unwrap()
  let _ = s.click(fb.0 + fb.2 / 2.0, fb.1 + fb.3 / 2.0)
  assert_true(s.native_input_checked("cb") == Some(true))
  inspect(s.native_input_text("nm").unwrap(), content="25")
  inspect(s.native_input_text("rg").unwrap(), content="60")
  let _ = s.key("x", "x", 0)
  let _ = s.click(10.0, 170.0)
  assert_true(s.markup().contains("<span id=\"ev\">ev=</span>"))
  let cb = s.bounds("cb").unwrap()
  let _ = s.click(cb.0 + cb.2 / 2.0, cb.1 + cb.3 / 2.0)
  assert_true(!s.markup().contains("<span id=\"ev\">ev=</span>"))
  s.free()
  @kit.text_sync()
  @ui.reset_runtime()
}

///|
test "single property transition only interpolates declared field" {
  @ui.reset_runtime()
  let empty : Array[@html.Html] = []
  let app = @ui.new(fn() {
    let (model, emit) = @ui.create_pure_state(false, update=fn(
      _m : Bool,
      _v : Bool,
    ) -> Bool {
      true
    })
    model.view(fn(wide : Bool) {
      @html.div(style=@style.Style::new().width(300.0).height(80.0), [
        @html.button(id="go", on_click=emit(true), "go"),
        @html.div(
          id="box",
          style=@style.Style::new()
            .width(if wide { 200.0 } else { 100.0 })
            .height(40.0)
            .bg(
              if wide {
                @style.Color::rgb(220, 30, 30)
              } else {
                @style.Color::rgb(30, 30, 220)
              },
            )
            .transition([@style.Transition::new("background-color", 200)]),
          empty,
        ),
      ])
    })
  })
  let s = app.mount_headless(width=300, height=80)
  let gb = s.bounds("go").unwrap()
  let _ = s.click(gb.0 + gb.2 / 2.0, gb.1 + gb.3 / 2.0)
  s.tick(100)
  let cs = s.style_of("box").unwrap()
  match cs.width {
    @style.Dim::Px(v) => assert_true(v > 195.0 && v <= 200.01)
    _ => assert_true(false)
  }
  match cs.bg_paint {
    @style.Paint::Solid(c) => {
      assert_true(c.r > 60 && c.r < 190)
      assert_true(c.b > 60 && c.b < 190)
    }
    _ => assert_true(false)
  }
  s.free()
  @kit.text_sync()
  @ui.reset_runtime()
}
