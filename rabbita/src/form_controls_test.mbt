// Tests for the extended HTML form control mapping (checkbox, radio, range,
// select), read-only key filtering, focus/blur events and native overlay
// compositing through transforms / filters / clipping / opacity.

///|
#derive(Eq)
priv struct FcModel {
  log : String
  checked : Bool
  value : String
  select : String
}

///|
priv enum FcMsg {
  FcIn(String)
  FcCh(String)
  FcFocus(String)
  FcBlur(String)
}

///|
fn fc_update(m : FcModel, msg : FcMsg) -> FcModel {
  match msg {
    FcIn(s) => { ..m, log: m.log + "in:" + s + ";", }
    FcCh(s) => { ..m, log: m.log + "ch:" + s + ";", }
    FcFocus(s) => { ..m, log: m.log + "F:" + s + ";", }
    FcBlur(s) => { ..m, log: m.log + "B:" + s + ";", }
  }
}

///|
test "checkbox, radio, range and select map to native controls" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (model, emit) = @ui.create_pure_state(
      { log: "", checked: false, value: "", select: "", },
      update=fc_update,
    )
    model.view(fn(m : FcModel) {
      @html.div(
        id="root",
        style=@style.Style::new()
          .flex_col()
          .gap(4.0)
          .padding(@style.Edge::all(8.0))
          .width(320.0),
        [
          @html.input(
            id="c",
            input_type=@html.Checkbox,
            on_input=@cmd.Emit(fn(s : String) { emit(FcIn(s)) }),
            on_change=@cmd.Emit(fn(s : String) { emit(FcCh(s)) }),
          ),
          @html.input(
            id="r1",
            input_type=@html.Radio,
            name="g",
            on_change=@cmd.Emit(fn(s : String) { emit(FcCh(s)) }),
          ),
          @html.input(
            id="r2",
            input_type=@html.Radio,
            name="g",
            on_change=@cmd.Emit(fn(s : String) { emit(FcCh(s)) }),
          ),
          @html.input(
            id="rg",
            input_type=@html.Range,
            min=0,
            max=100,
            step=10,
            on_input=@cmd.Emit(fn(s : String) { emit(FcIn(s)) }),
            on_change=@cmd.Emit(fn(s : String) { emit(FcCh(s)) }),
          ),
          @html.select(
            id="sel",
            on_change=@cmd.Emit(fn(s : String) { emit(FcCh(s)) }),
            [
              @html.option(value="alpha", "Alpha"),
              @html.option(value="beta", "Beta"),
              @html.option(value="gamma", "Gamma"),
            ],
          ),
          @html.span(id="log", m.log),
        ],
      )
    })
  })
  let s = app.mount_headless(width=320, height=260)
  inspect(s.native_input_count(), content="5")
  inspect(s.native_input_checked("c").unwrap(), content="false")
  inspect(s.native_input_checked("r1").unwrap(), content="false")
  inspect(s.native_input_checked("r2").unwrap(), content="false")
  inspect(s.native_input_text("rg").unwrap(), content="50")
  inspect(s.native_input_text("sel").unwrap(), content="alpha")
  inspect(s.native_select_index("sel").unwrap(), content="0")
  // Checkbox toggles through the native widget and emits input + change.
  let _ = ii_click_id(s, "c")
  inspect(s.native_input_checked("c").unwrap(), content="true")
  inspect(s.markup().contains("in:true;ch:true;"), content="true")
  // Radio group: clicking the unchecked radio moves the selection.
  let _ = ii_click_id(s, "r2")
  inspect(s.native_input_checked("r2").unwrap(), content="true")
  inspect(s.native_input_checked("r1").unwrap(), content="false")
  // Clicking an already checked radio keeps it checked and emits no event.
  let log_before = s.markup()
  let _ = ii_click_id(s, "r2")
  inspect(s.native_input_checked("r2").unwrap(), content="true")
  inspect(s.markup() == log_before, content="true")
  let _ = ii_click_id(s, "r1")
  inspect(s.native_input_checked("r1").unwrap(), content="true")
  inspect(s.native_input_checked("r2").unwrap(), content="false")
  // Range: clicking the track sets a value, release commits change.
  let rb = s.bounds("rg").unwrap()
  let _ = s.click(rb.0 + rb.2 * 0.2, rb.1 + rb.3 / 2.0)
  inspect(s.native_input_text("rg").unwrap(), content="20")
  inspect(s.markup().contains("in:20;ch:20;"), content="true")
  // Select: keyboard selection on the closed native select.
  let _ = ii_click_id(s, "sel")
  let _ = s.key("", "Down", 0)
  let _ = s.key("", "Return", 0)
  inspect(s.native_input_text("sel").unwrap(), content="beta")
  inspect(s.native_select_index("sel").unwrap(), content="1")
  inspect(s.markup().contains("ch:beta"), content="true")
  s.free()
  @ui.reset_runtime()
}

///|
test "read-only input is focusable but ignores editing keys" {
  @ui.reset_runtime()
  let app = island_app(read_only=true)
  let s = app.mount_headless(width=320, height=200)
  inspect(s.native_input_count(), content="1")
  let _ = ii_click_id(s, "field")
  inspect(s.focused(), content="Some(field)")
  let _ = s.key("a", "a", 0)
  let _ = s.key("", "BackSpace", 0)
  let _ = s.key("", "Delete", 0)
  inspect(s.native_input_text("field").unwrap(), content="")
  // Navigation keys are still forwarded (no crash, text stays empty).
  let _ = s.key("", "End", 0)
  let _ = s.key("", "Home", 0)
  let _ = s.key("", "Left", 0)
  inspect(s.native_input_text("field").unwrap(), content="")
  s.free()
  @ui.reset_runtime()
}

///|
test "focus and blur events fire on focus changes" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (model, emit) = @ui.create_pure_state(
      { log: "", checked: false, value: "", select: "", },
      update=fc_update,
    )
    model.view(fn(m : FcModel) {
      @html.div(
        id="root",
        style=@style.Style::new()
          .flex_col()
          .gap(4.0)
          .padding(@style.Edge::all(8.0)),
        [
          @html.input(
            id="f",
            attrs=@html.Attrs::build()
              .on_focus(fn(_e : @html.EventData) { emit(FcFocus("f")) })
              .on_blur(fn(_e : @html.EventData) { emit(FcBlur("f")) }),
          ),
          @html.div(
            id="other",
            attrs=@html.Attrs::build()
              .set_str("tabindex", "0")
              .on_focus(fn(_e : @html.EventData) { emit(FcFocus("o")) })
              .on_blur(fn(_e : @html.EventData) { emit(FcBlur("o")) }),
            [@html.span("other")],
          ),
          @html.span(id="log", m.log),
        ],
      )
    })
  })
  let s = app.mount_headless(width=280, height=160)
  let _ = ii_click_id(s, "f")
  inspect(s.markup().contains("F:f;"), content="true")
  let _ = ii_click_id(s, "other")
  inspect(s.markup().contains("F:f;B:f;F:o;"), content="true")
  let _ = ii_click_id(s, "f")
  inspect(s.markup().contains("F:f;B:f;F:o;B:o;F:f;"), content="true")
  s.free()
  @ui.reset_runtime()
}

///|
test "native input overlays follow ancestor transforms and clicks" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (text, emit) = @ui.create_pure_state("MMMM", update=fn(
      _m : String,
      msg : String,
    ) -> String {
      msg
    })
    text.view(fn(cur : String) {
      @html.div(
        id="root",
        style=@style.Style::new()
          .padding(@style.Edge::all(10.0))
          .bg(@style.Color::rgb(16, 16, 24)),
        [
          @html.div(
            id="moved",
            style=@style.Style::new()
              .width(180.0)
              .height(60.0)
              .transform(@style.Transform::translate(60.0, 30.0)),
            [
              @html.input(
                id="field",
                value=cur,
                on_input=@cmd.Emit(fn(t : String) { emit(t) }),
                style=@style.Style::new()
                  .width(100.0)
                  .height(24.0)
                  .bg(@style.Color::rgb(20, 20, 30))
                  .fg(@style.Color::rgb(240, 240, 240)),
              ),
            ],
          ),
        ],
      )
    })
  })
  let s = app.mount_headless(width=300, height=160)
  inspect(s.native_input_count(), content="1")
  // Find bright text pixels of "MMMM": untransformed field would be at
  // x=10..110, y=10..34; with translate(60, 30) the text is at x>=70,y>=40.
  let px = s.pixels().unwrap()
  let w = s.width()
  let mut bright_left = 999
  let mut bright_right = 0
  let mut bright_bottom = 0
  for y = 0; y < 160; y = y + 1 {
    for x = 0; x < 300; x = x + 1 {
      let o = (y * w + x) * 4
      if px[o + 2].to_int() > 140 {
        if x < bright_left {
          bright_left = x
        }
        if x > bright_right {
          bright_right = x
        }
        if y > bright_bottom {
          bright_bottom = y
        }
      }
    }
  }
  assert_true(bright_left >= 68)
  assert_true(bright_right >= 100)
  assert_true(bright_bottom >= 40)
  // Clicking the transformed field still focuses it and edits its native text.
  let _ = s.click(165.0, 56.0)
  inspect(s.focused(), content="Some(field)")
  let _ = s.key("!", "!", 0)
  inspect(s.native_input_text("field").unwrap(), content="MMMM!")
  // Hit testing an untransformed location does not hit the moved input.
  let _ = s.click(20.0, 20.0)
  inspect(s.focused() is None, content="true")
  s.free()
  @ui.reset_runtime()
}

///|
test "native input overlays respect clip, opacity and filters" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="root",
        style=@style.Style::new()
          .padding(@style.Edge::all(8.0))
          .bg(@style.Color::rgb(16, 16, 24)),
        [
          @html.div(
            id="clipper",
            style=@style.Style::new()
              .width(60.0)
              .height(40.0)
              .overflow(@style.Hidden),
            [
              @html.input(
                id="clipped",
                value="MMMMMM",
                style=@style.Style::new()
                  .width(160.0)
                  .height(24.0)
                  .bg(@style.Color::rgb(20, 20, 30))
                  .fg(@style.Color::rgb(240, 240, 240)),
              ),
            ],
          ),
          @html.input(
            id="faded",
            value="MMMM",
            style=@style.Style::new()
              .width(100.0)
              .height(24.0)
              .opacity(0.5)
              .bg(@style.Color::rgb(20, 20, 30))
              .fg(@style.Color::rgb(240, 240, 240)),
          ),
          @html.div(
            id="gray",
            style=@style.Style::new()
              .width(120.0)
              .height(30.0)
              .filter(@style.Grayscale(1.0)),
            [
              @html.input(
                id="redfield",
                value="MMMM",
                style=@style.Style::new()
                  .width(100.0)
                  .height(24.0)
                  .bg(@style.Color::rgb(20, 20, 20))
                  .fg(@style.Color::rgb(250, 20, 20)),
              ),
            ],
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=260, height=160)
  let px = s.pixels().unwrap()
  let w = s.width()
  // No bright text may appear outside the clipper's 60px-wide box (x<=68).
  let mut clipped_right = 0
  for y = 8; y < 48; y = y + 1 {
    for x = 68; x < 260; x = x + 1 {
      let o = (y * w + x) * 4
      if px[o + 2].to_int() > 120 && y < 48 {
        clipped_right = clipped_right + 1
      }
    }
  }
  inspect(clipped_right, content="0")
  // The faded overlay's brightest pixel is lower than the full-opacity one.
  let mut max_faded = 0
  for y = 48; y < 80; y = y + 1 {
    for x = 8; x < 108; x = x + 1 {
      let o = (y * w + x) * 4
      let r = px[o + 2].to_int()
      if r > max_faded {
        max_faded = r
      }
    }
  }
  assert_true(max_faded > 60 && max_faded < 220)
  // Grayscale filter turns the red text roughly neutral.
  let mut max_gray_r = 0
  let mut max_gray_g = 0
  for y = 82; y < 112; y = y + 1 {
    for x = 8; x < 108; x = x + 1 {
      let o = (y * w + x) * 4
      let r = px[o + 2].to_int()
      let g = px[o + 1].to_int()
      if r + g > max_gray_r + max_gray_g {
        max_gray_r = r
        max_gray_g = g
      }
    }
  }
  assert_true(max_gray_r > 60)
  assert_true((max_gray_r - max_gray_g).abs() < 30)
  s.free()
  @ui.reset_runtime()
}

///|
test "select popup items can be picked with pointer clicks" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (picked, emit) = @ui.create_pure_state("alpha", update=fn(
      _m : String,
      msg : String,
    ) -> String {
      msg
    })
    picked.view(fn(cur : String) {
      @html.div(
        id="root",
        style=@style.Style::new()
          .padding(@style.Edge::all(8.0))
          .bg(@style.Color::rgb(28, 28, 40)),
        [
          @html.select(
            id="sel2",
            on_change=@cmd.Emit(fn(s : String) { emit(s) }),
            [
              @html.option(value="alpha", "Alpha"),
              @html.option(value="beta", "Beta"),
              @html.option(value="gamma", "Gamma"),
            ],
          ),
          @html.span(id="picked", cur),
        ],
      )
    })
  })
  let s = app.mount_headless(width=280, height=180)
  let b = s.bounds("sel2").unwrap()
  let _ = s.click(b.0 + b.2 / 2.0, b.1 + b.3 / 2.0)
  // Popup rows are ~17px tall below the field; click the third option.
  let _ = s.click(b.0 + 20.0, b.1 + b.3 + 1.0 + 17.0 * 2.0 + 8.5)
  inspect(s.native_input_text("sel2").unwrap(), content="gamma")
  inspect(s.native_select_index("sel2").unwrap(), content="2")
  inspect(
    s.markup().contains("<span id=\"picked\">gamma</span>"),
    content="true",
  )
  s.free()
  @ui.reset_runtime()
}

///|
#derive(Eq)
priv struct FcControlled {
  checked : Bool
  value : String
  choice : String
}

///|
priv enum FcCtlMsg {
  FcCtlCheck(String)
  FcCtlValue(String)
  FcCtlChoice(String)
}

///|
test "controlled checkbox, range and select follow model state" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (m, emit) = @ui.create_pure_state(
      { checked: false, value: "50", choice: "beta", },
      update=fn(m : FcControlled, msg : FcCtlMsg) -> FcControlled {
        match msg {
          FcCtlCheck(s) => { ..m, checked: s == "true", }
          FcCtlValue(s) => { ..m, value: s, }
          FcCtlChoice(s) => { ..m, choice: s, }
        }
      },
    )
    m.view(fn(cur : FcControlled) {
      @html.div(
        id="root",
        style=@style.Style::new()
          .flex_col()
          .gap(6.0)
          .padding(@style.Edge::all(8.0)),
        [
          @html.input(
            id="cc",
            input_type=@html.Checkbox,
            checked=cur.checked,
            on_change=@cmd.Emit(fn(s : String) { emit(FcCtlCheck(s)) }),
          ),
          @html.input(
            id="cr",
            input_type=@html.Range,
            min=0,
            max=100,
            step=10,
            value=cur.value,
            on_input=@cmd.Emit(fn(s : String) { emit(FcCtlValue(s)) }),
          ),
          @html.select(
            id="cs",
            on_change=@cmd.Emit(fn(s : String) { emit(FcCtlChoice(s)) }),
            [
              @html.option(
                value="alpha",
                selected=cur.choice == "alpha",
                "Alpha",
              ),
              @html.option(value="beta", selected=cur.choice == "beta", "Beta"),
              @html.option(
                value="gamma",
                selected=cur.choice == "gamma",
                "Gamma",
              ),
            ],
          ),
          @html.span(id="echo", cur.value + ":" + cur.choice),
        ],
      )
    })
  })
  let s = app.mount_headless(width=280, height=200)
  inspect(s.native_input_checked("cc").unwrap(), content="false")
  inspect(s.native_input_text("cr").unwrap(), content="50")
  inspect(s.native_input_text("cs").unwrap(), content="beta")
  inspect(s.native_select_index("cs").unwrap(), content="1")
  let _ = ii_click_id(s, "cc")
  inspect(s.native_input_checked("cc").unwrap(), content="true")
  inspect(
    s.markup().contains("<span id=\"echo\">50:beta</span>"),
    content="true",
  )
  let rb = s.bounds("cr").unwrap()
  let _ = s.click(rb.0 + rb.2 * 0.2, rb.1 + rb.3 / 2.0)
  inspect(s.native_input_text("cr").unwrap(), content="20")
  inspect(
    s.markup().contains("<span id=\"echo\">20:beta</span>"),
    content="true",
  )
  // Open the controlled select and pick Gamma from the popup.
  let sb = s.bounds("cs").unwrap()
  let _ = s.click(sb.0 + sb.2 / 2.0, sb.1 + sb.3 / 2.0)
  let _ = s.click(sb.0 + 20.0, sb.1 + sb.3 + 1.0 + 17.0 * 2.0 + 8.5)
  inspect(s.native_input_text("cs").unwrap(), content="gamma")
  inspect(s.native_select_index("cs").unwrap(), content="2")
  inspect(
    s.markup().contains("<span id=\"echo\">20:gamma</span>"),
    content="true",
  )
  s.free()
  @ui.reset_runtime()
}
