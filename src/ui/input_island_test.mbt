// Tests for mapping HTML `<input>` / `<textarea>` elements onto native kit
// controls hosted in an `@ext.IslandHost`: real editing, input/change events,
// controlled values, disabled/read-only state and geometry tracking.

///|
#derive(Eq)
priv struct IslandModel {
  text : String
  changes : Int32
  inputs : Int32
}

///|
priv enum IslandMsg {
  Typed(String)
  Changed(String)
}

///|
fn island_app(read_only? : Bool) -> @ui.App {
  let init : IslandModel = { text: "", changes: 0, inputs: 0, }
  @ui.new(fn() {
    let (model, emit) = @ui.create_pure_state(init, update=fn(
      m : IslandModel,
      msg : IslandMsg,
    ) -> IslandModel {
      match msg {
        Typed(t) => { ..m, text: t, inputs: m.inputs + 1, }
        Changed(_t) => {
          let _ = _t
          { ..m, changes: m.changes + 1, }
        }
      }
    })
    model.view(fn(m : IslandModel) {
      @html.div(
        id="root",
        style=@style.Style::new()
          .flex_col()
          .gap(8.0)
          .padding(@style.Edge::all(10.0))
          .width(300.0)
          .bg(@style.Color::rgb(30, 30, 40)),
        [
          @html.input(
            id="field",
            placeholder="Type here",
            read_only?,
            on_input=@cmd.Emit(fn(t : String) { emit(Typed(t)) }),
            on_change=@cmd.Emit(fn(t : String) { emit(Changed(t)) }),
          ),
          @html.div(
            id="other",
            style=@style.Style::new()
              .height(24.0)
              .bg(@style.Color::rgb(90, 40, 40)),
            [
              @html.span(id="val", m.text),
              @html.span(id="chg", m.changes.to_string()),
            ],
          ),
        ],
      )
    })
  })
}

///|
fn ii_click_id(s : @ui.Session, id : String) -> Bool {
  match s.bounds(id) {
    Some((x, y, w, h)) => s.click(x + w / 2.0, y + h / 2.0)
    None => false
  }
}

///|
test "input kinds map to native controls and skip non-text types" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(id="root", [
        @html.input(id="f_text", value="hello"),
        @html.input(id="f_search", input_type=@html.Search),
        @html.input(id="f_num", input_type=@html.Number),
        @html.input(id="f_pw", input_type=@html.Password),
        @html.input(id="f_hidden", input_type=@html.Hidden),
        @html.input(id="f_check", input_type=@html.Checkbox),
        @html.input(id="f_ro", read_only=true),
        @html.textarea(id="f_area", "x"),
      ]),
    )
  })
  let s = app.mount_headless(width=320, height=200)
  inspect(s.native_input_count(), content="7")
  inspect(s.native_input_text("f_text").unwrap(), content="hello")
  inspect(s.native_input_text("f_ro").unwrap(), content="")
  inspect(s.native_input_text("f_area").unwrap(), content="x")
  inspect(s.native_input_text("f_check").unwrap(), content="false")
  s.free()
  @ui.reset_runtime()
}

///|
test "typing into an input edits the native control and emits input events" {
  @ui.reset_runtime()
  let app = island_app()
  let s = app.mount_headless(width=320, height=200)
  inspect(s.native_input_count(), content="1")
  let _ = ii_click_id(s, "field")
  inspect(s.focused(), content="Some(field)")
  let _ = s.key("h", "h", 0)
  let _ = s.key("i", "i", 0)
  inspect(s.native_input_text("field").unwrap(), content="hi")
  inspect(s.markup().contains("<span id=\"val\">hi</span>"), content="true")
  // Editing keys: BackSpace, caret movement and mid-text insertion.
  let _ = s.key("", "BackSpace", 0)
  inspect(s.native_input_text("field").unwrap(), content="h")
  let _ = s.key("!", "!", 0)
  let _ = s.key("", "Left", 0)
  let _ = s.key("X", "X", 0)
  inspect(s.native_input_text("field").unwrap(), content="hX!")
  inspect(s.markup().contains("<span id=\"val\">hX!</span>"), content="true")
  s.free()
  @ui.reset_runtime()
}

///|
test "blurring an input commits a change event with its final text" {
  @ui.reset_runtime()
  let app = island_app()
  let s = app.mount_headless(width=320, height=200)
  let _ = ii_click_id(s, "field")
  let _ = s.key("a", "a", 0)
  let _ = s.key("b", "b", 0)
  inspect(s.native_input_text("field").unwrap(), content="ab")
  inspect(s.markup().contains("<span id=\"chg\">0</span>"), content="true")
  let _ = ii_click_id(s, "other")
  inspect(s.focused() is None, content="true")
  inspect(s.markup().contains("<span id=\"chg\">1</span>"), content="true")
  // Text kept by the uncontrolled control after losing focus.
  inspect(s.native_input_text("field").unwrap(), content="ab")
  // Refocusing the field does not re-emit a change until it is blurred.
  let _ = ii_click_id(s, "field")
  inspect(s.focused(), content="Some(field)")
  inspect(s.markup().contains("<span id=\"chg\">1</span>"), content="true")
  let _ = ii_click_id(s, "other")
  inspect(s.markup().contains("<span id=\"chg\">1</span>"), content="true")
  s.free()
  @ui.reset_runtime()
}

///|
test "controlled input mirrors its value attribute across re-renders" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (typed, emit) = @ui.create_pure_state("", update=fn(
      _m : String,
      msg : String,
    ) -> String {
      msg
    })
    typed.view(fn(t : String) {
      @html.div(id="root", [
        @html.input(
          id="ctl",
          value="seed",
          on_input=@cmd.Emit(fn(s : String) { emit(s) }),
        ),
        @html.span(id="echo", t),
      ])
    })
  })
  let s = app.mount_headless(width=280, height=100)
  inspect(s.native_input_text("ctl").unwrap(), content="seed")
  let _ = ii_click_id(s, "ctl")
  let _ = s.key("", "End", 0)
  let _ = s.key("x", "x", 0)
  // The input event carried the edited value, and the controlled value reset
  // the control back to the attribute.
  inspect(s.markup().contains("<span id=\"echo\">seedx</span>"), content="true")
  inspect(s.native_input_text("ctl").unwrap(), content="seed")
  s.free()
  @ui.reset_runtime()
}

///|
test "controlled value updates flow from state into the native control" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (v, emit) = @ui.create_pure_state("one", update=fn(
      m : String,
      msg : Int32,
    ) -> String {
      if msg == 0 {
        "two"
      } else {
        m
      }
    })
    v.view(fn(cur : String) {
      @html.div(id="root", [
        @html.input(id="ctl", value=cur),
        @html.button(id="set", on_click=emit(0), "set"),
      ])
    })
  })
  let s = app.mount_headless(width=280, height=120)
  inspect(s.native_input_text("ctl").unwrap(), content="one")
  let _ = ii_click_id(s, "set")
  inspect(s.native_input_text("ctl").unwrap(), content="two")
  s.free()
  @ui.reset_runtime()
}

///|
test "disabled input ignores presses and typing, read-only input keeps its text" {
  @ui.reset_runtime()
  let disabled_app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(id="root", [
        @html.input(
          id="off",
          attrs=@html.Attrs::build().set_bool("disabled", true),
          on_input=@cmd.Emit(fn(_s : String) { @cmd.none }),
        ),
      ]),
    )
  })
  let s = disabled_app.mount_headless(width=280, height=100)
  inspect(s.native_input_count(), content="1")
  let _ = ii_click_id(s, "off")
  inspect(s.focused() is None, content="true")
  let _ = s.key("z", "z", 0)
  inspect(s.native_input_text("off").unwrap(), content="")
  s.free()
  let ro = island_app(read_only=true).mount_headless(width=320, height=200)
  let _ = ii_click_id(ro, "field")
  let _ = ro.key("q", "q", 0)
  inspect(ro.native_input_text("field").unwrap(), content="")
  ro.free()
  @ui.reset_runtime()
}

///|
test "textarea accepts multi-line input and exposes its content" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (text, emit) = @ui.create_pure_state("ab", update=fn(
      _m : String,
      msg : String,
    ) -> String {
      msg
    })
    text.view(fn(cur : String) {
      @html.div(
        id="root",
        style=@style.Style::new().flex_col().padding(@style.Edge::all(8.0)),
        [
          @html.textarea(
            id="area",
            placeholder="notes",
            on_input=@cmd.Emit(fn(s : String) { emit(s) }),
            cur,
          ),
          @html.span(id="out", cur),
        ],
      )
    })
  })
  let s = app.mount_headless(width=320, height=180)
  inspect(s.native_input_text("area").unwrap(), content="ab")
  let _ = ii_click_id(s, "area")
  let _ = s.key("", "End", 0)
  let _ = s.key("c", "c", 0)
  let _ = s.key("", "Return", 0)
  let _ = s.key("d", "d", 0)
  inspect(s.native_input_text("area").unwrap(), content="abc\nd")
  inspect(s.markup().contains("abc\nd"), content="true")
  s.free()
  @ui.reset_runtime()
}

///|
test "resizing keeps uncontrolled text and removed inputs release controls" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (show, emit) = @ui.create_pure_state(true, update=fn(
      m : Bool,
      _msg : Int32,
    ) -> Bool {
      !m
    })
    show.view(fn(on : Bool) {
      let kids : Array[@html.Html] = if on {
        [
          @html.input(
            id="live",
            on_input=@cmd.Emit(fn(_s : String) { @cmd.none }),
          ),
        ]
      } else {
        []
      }
      @html.div(id="root", [
        @html.button(id="toggle", on_click=emit(0), "toggle"),
        @html.div(id="slot", kids),
      ])
    })
  })
  let s = app.mount_headless(width=280, height=160)
  inspect(s.native_input_count(), content="1")
  let _ = ii_click_id(s, "live")
  let _ = s.key("a", "a", 0)
  let _ = s.key("b", "b", 0)
  inspect(s.native_input_text("live").unwrap(), content="ab")
  s.resize(340, 200)
  inspect(s.native_input_count(), content="1")
  inspect(s.native_input_text("live").unwrap(), content="ab")
  let _ = ii_click_id(s, "toggle")
  inspect(s.native_input_count(), content="0")
  inspect(s.native_input_text("live") is None, content="true")
  let _ = ii_click_id(s, "toggle")
  inspect(s.native_input_count(), content="1")
  s.free()
  @ui.reset_runtime()
}

///|
test "native input text is painted into the session raster" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="root",
        style=@style.Style::new()
          .padding(@style.Edge::all(8.0))
          .bg(@style.Color::rgb(16, 16, 24)),
        [
          @html.input(
            id="painted",
            value="MMMM",
            style=@style.Style::new()
              .width(120.0)
              .height(30.0)
              .bg(@style.Color::rgb(20, 20, 30))
              .fg(@style.Color::rgb(240, 240, 240)),
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=200, height=80)
  let px = s.pixels().unwrap()
  let w = s.width()
  let (bx, by, bw, bh) = s.bounds("painted").unwrap()
  let mut bright = 0
  let mut max_b = -1
  let mut max_r = 0
  let mut max_g = 0
  let mut max_x = 0
  let mut max_y = 0
  let mut c60 = 0
  let mut c100 = 0
  for y = by.to_int(); y < (by + bh).to_int(); y = y + 1 {
    for x = bx.to_int(); x < (bx + bw).to_int(); x = x + 1 {
      let o = (y * w + x) * 4
      let b = px[o + 2].to_int()
      if b > max_b {
        max_b = b
        max_r = px[o].to_int()
        max_g = px[o + 1].to_int()
        max_x = x
        max_y = y
      }
      if b > 60 {
        c60 = c60 + 1
      }
      if b > 100 {
        c100 = c100 + 1
      }
      if b > 140 {
        bright = bright + 1
      }
    }
  }
  println(
    "MACDIAG bounds=\{bx},\{by},\{bw},\{bh} max_b=\{max_b} rgb=\{max_r},\{max_g},\{max_b} at=\{max_x},\{max_y} c60=\{c60} c100=\{c100} bright=\{bright} scale=\{@kit.scale()} pts=\{@kit.font_size_points()} unit=\{@kit.unit()}",
  )
  assert_true(bright > 10)
  s.free()
  @ui.reset_runtime()
}

///|
test "pressing Return in a single-line input commits its change" {
  @ui.reset_runtime()
  let app = island_app()
  let s = app.mount_headless(width=320, height=200)
  let _ = ii_click_id(s, "field")
  let _ = s.key("o", "o", 0)
  let _ = s.key("k", "k", 0)
  inspect(s.markup().contains("<span id=\"chg\">0</span>"), content="true")
  let _ = s.key("", "Return", 0)
  inspect(s.markup().contains("<span id=\"chg\">1</span>"), content="true")
  inspect(s.native_input_text("field").unwrap(), content="ok")
  // Editing continues after the confirmation.
  let _ = s.key("!", "!", 0)
  inspect(s.native_input_text("field").unwrap(), content="ok!")
  inspect(s.markup().contains("<span id=\"val\">ok!</span>"), content="true")
  s.free()
  @ui.reset_runtime()
}
