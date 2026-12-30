// Tests for the shared demo support package: CLI parsing, deterministic PNG
// saving, Story actions on the virtual clock and the `run_app` dispatch paths.

///|
fn st_dir(name : String) -> String {
  let base = match @env.get_env_var("TEMP") {
    Some(t) => t
    None =>
      match @env.get_env_var("TMP") {
        Some(t) => t
        None => "."
      }
  }
  let dir = base + "/bui_support_test_" + name
  let _ = @support.mkdir_all(dir)
  dir
}

///|
#derive(Eq)
priv struct TestModel {
  count : Int
  text : String
  key : String
}

///|
priv enum TestMsg {
  Inc
  Dec
  Typed(String)
  Keyed(String)
}

///|
fn test_app() -> @ui.App {
  @ui.new(fn() {
    let (model, emit) = @ui.create_pure_state(
      { count: 0, text: "", key: "" },
      update=fn(m : TestModel, msg : TestMsg) -> TestModel {
        match msg {
          Inc => { ..m, count: m.count + 1 }
          Dec => { ..m, count: m.count - 1 }
          Typed(t) => { ..m, text: m.text + t }
          Keyed(k) => { ..m, key: k }
        }
      },
    )
    model.view(fn(m : TestModel) {
      @html.div(
        id="root",
        attrs=@html.Attrs::build().set_str("tabindex", "0"),
        on_keydown=@cmd.Emit(fn(k : @common.Keyboard) { emit(Keyed(k.key())) }),
        [
          @html.span(id="num", m.count.to_string()),
          @html.span(id="echo", m.text),
          @html.span(id="lastkey", m.key),
          @html.button(id="inc", on_click=emit(Inc), "+"),
          @html.button(id="dec", on_click=emit(Dec), "-"),
          @html.input(
            id="field",
            on_input=@cmd.Emit(fn(s : String) { emit(Typed(s)) }),
          ),
        ],
      )
    })
  })
}

///|
test "parse_size accepts WxH and falls back on malformed input" {
  let (w1, h1) = @support.parse_size("800x600", (640, 480))
  inspect(w1, content="800")
  inspect(h1, content="600")
  let (w2, h2) = @support.parse_size("320X180", (640, 480))
  inspect(w2, content="320")
  inspect(h2, content="180")
  let (w3, h3) = @support.parse_size("oops", (640, 480))
  inspect(w3, content="640")
  inspect(h3, content="480")
  let (w4, h4) = @support.parse_size("100x0", (640, 480))
  inspect(w4, content="640")
  inspect(h4, content="480")
}

///|
test "encode_png_rgb writes opaque RGB and composites alpha over dark bg" {
  // 2x1 premultiplied BGRA: opaque red (B=0,G=0,R=200,A=255), transparent.
  let px = b"\x00\x00\xc8\xff\x00\x00\x00\x00"
  let png = @support.encode_png_rgb(px, 2, 1)
  inspect(png.length() > 8, content="true")
  let img = @image.decode_png(png) catch { _ => abort("decode failed") }
  inspect(img.width, content="2")
  inspect(img.height, content="1")
  inspect(img.data.length(), content="8")
  inspect(img.data[0].to_int(), content="200")
  inspect(img.data[1].to_int(), content="0")
  inspect(img.data[2].to_int(), content="0")
  inspect(img.data[3].to_int(), content="255")
  inspect(img.data[4].to_int(), content="29")
  inspect(img.data[5].to_int(), content="29")
  inspect(img.data[6].to_int(), content="29")
  inspect(img.data[7].to_int(), content="255")
  let dir = st_dir("png")
  let path = dir + "/two.png"
  inspect(@support.save_png(path, 2, 1, px), content="true")
  inspect(@support.file_exists(path), content="true")
}

///|
test "run_app_with_args saves --screenshot at --size" {
  @ui.reset_runtime()
  let dir = st_dir("screenshot")
  let shot = dir + "/nested/shot.png"
  let app = test_app()
  @support.run_app_with_args(
    app,
    ["prog", "--size", "200x120", "--screenshot", shot],
    title="test",
  )
  inspect(@support.file_exists(shot), content="true")
}

///|
test "storyboard drives clicks, hover, keys, typing and play on the clock" {
  @ui.reset_runtime()
  let dir = st_dir("board")
  let board = dir + "/board"
  let shots = Ref(0)
  let seen_w = Ref(0)
  let seen_h = Ref(0)
  let seen_dir = Ref("")
  let bounds_ok = Ref(false)
  let seen_hover = Ref(false)
  let seen_texts = Ref(false)
  let seen_key = Ref(false)
  let seen_z = Ref(false)
  let seen_typed = Ref(false)
  let clock_in = Ref(0.0)
  let app = test_app()
  @support.run_app_with_args(
    app,
    ["prog", "--size", "260x160", "--storyboard", board],
    title="test",
    story=fn(s : @support.Story) {
      seen_w.val = s.width()
      seen_h.val = s.height()
      seen_dir.val = s.dir()
      let (bx, _, bw, _) = s.bounds("inc")
      bounds_ok.val = bw > 0.0 && bx >= 0.0
      let _ = s.hover("inc")
      seen_hover.val = s.hovered() == Some("inc")
      let _ = s.click("inc")
      let _ = s.click("inc")
      let _ = s.click_by_text("-")
      let ts = s.texts()
      seen_texts.val = ts.contains("1") && ts.contains("+")
      let _ = s.click("root")
      let _ = s.key("Return")
      seen_key.val = s.has_text("Return")
      let _ = s.ctrl("z", false)
      seen_z.val = s.has_text("z")
      s.type_into("field", "a b")
      seen_typed.val = s.has_text("a b")
      s.play("frame", [0, 100, 250])
      s.tick(50)
      let _ = s.shot("final")
      shots.val = s.shots()
      clock_in.val = @support.now()
    },
  )
  inspect(seen_w.val, content="260")
  inspect(seen_h.val, content="160")
  inspect(seen_dir.val, content=board)
  inspect(bounds_ok.val, content="true")
  inspect(seen_hover.val, content="true")
  inspect(seen_texts.val, content="true")
  inspect(seen_key.val, content="true")
  inspect(seen_z.val, content="true")
  inspect(seen_typed.val, content="true")
  inspect(shots.val, content="4")
  assert_true((clock_in.val - 0.3).abs() < 0.0001)
  inspect(@support.file_exists(board + "/frame-0000ms.png"), content="true")
  inspect(@support.file_exists(board + "/frame-0100ms.png"), content="true")
  inspect(@support.file_exists(board + "/frame-0250ms.png"), content="true")
  inspect(@support.file_exists(board + "/final.png"), content="true")
  assert_true((@support.now() - 0.3).abs() < 0.0001)
}

///|
test "storyboard without a story saves one initial frame" {
  @ui.reset_runtime()
  let dir = st_dir("default")
  let board = dir + "/auto"
  let app = test_app()
  @support.run_app_with_args(
    app,
    ["prog", "--storyboard", board],
    title="test",
  )
  inspect(@support.file_exists(board + "/00-initial.png"), content="true")
}

///|
test "Fx registers a shader with fallback colour and uv_in maps bounds" {
  let fx = @support.Fx::new(
    "solid",
    "vec4 effect(vec2 p) { return vec4(1.0, 0.5, 0.25, 1.0); }",
    2,
    (10, 20, 30),
  )
  assert_true(fx.effect().id() > 0)
  inspect(fx.floats(), content="2")
  inspect(fx.inputs(), content="0")
  let fb = fx.fallback()
  inspect(fb.r, content="10")
  inspect(fb.g, content="20")
  inspect(fb.b, content="30")
  inspect(fx.error().length() >= 0, content="true")
  let (u, v) = @support.uv_in((0.0, 0.0, 100.0, 50.0), 50.0, 25.0)
  assert_true((u - 0.5).abs() < 0.0001)
  assert_true((v - 0.5).abs() < 0.0001)
  let (u2, v2) = @support.uv_in((10.0, 20.0, 100.0, 40.0), 10.0, 20.0)
  assert_true(u2.abs() < 0.0001)
  assert_true((v2 - 1.0).abs() < 0.0001)
  fx.free()
  @kit.text_sync()
}
