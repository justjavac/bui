// Tests for CLI/size helpers, shortcut guards, `stop_plain_keydown` bubbling,
// `Session` headless interaction helpers and PNG capture APIs.

///|
test "arg_from and has_flag_from handle trailing flags and bare flags" {
  let args = ["app", "--dir", "out", "--story", "--dir", "second"]
  assert_eq(arg_from(args, "--dir"), Some("out"))
  assert_true(has_flag_from(args, "--story"))
  assert_eq(arg_from(args, "--story"), Some("--dir"))
  assert_eq(arg_from(["app", "--dir"], "--dir"), None)
  assert_true(has_flag_from(["app", "--dir"], "--dir"))
  assert_eq(arg_from(args, "--missing"), None)
  assert_false(has_flag_from(args, "--missing"))
}

///|
test "parse_size and size_arg_from handle valid sizes, uppercase X and invalid input" {
  let def = (640, 480)
  assert_eq(parse_size("800x600", def), (800, 600))
  assert_eq(parse_size("320X180", def), (320, 180))
  assert_eq(parse_size("800x600x100", def), def)
  assert_eq(parse_size("99999999999999999999x600", def), def)
  assert_eq(parse_size("100x0", def), def)
  assert_eq(parse_size("0x100", def), def)
  assert_eq(parse_size("x100", def), def)
  assert_eq(parse_size("800x", def), def)
  assert_eq(parse_size("-4x100", def), def)
  assert_eq(size_arg_from(["app", "--size", "1024x768"], 640, 480), (1024, 768))
  assert_eq(size_arg_from(["app", "--size", "bad"], 640, 480), (640, 480))
  assert_eq(size_arg_from(["app"], 640, 480), (640, 480))
}

///|
fn kb(
  key : String,
  ctrl? : Bool,
  alt? : Bool,
  shift? : Bool,
  meta? : Bool,
  repeat? : Bool,
  composing? : Bool,
) -> @common.Keyboard {
  @common.Keyboard::new(
    key=key,
    code=key,
    alt_key=alt.unwrap_or(false),
    ctrl_key=ctrl.unwrap_or(false),
    shift_key=shift.unwrap_or(false),
    meta_key=meta.unwrap_or(false),
    is_composing=composing.unwrap_or(false),
    repeat=repeat.unwrap_or(false),
    location=0,
  )
}

///|
test "is_plain_shortcut and is_plain_text_key filter modifiers, Enter and repeat" {
  assert_true(is_plain_shortcut(kb("p"), "p"))
  assert_false(is_plain_shortcut(kb("p"), "P"))
  assert_true(is_plain_shortcut(kb("P", shift=true), "P"))
  assert_false(is_plain_shortcut(kb("p", ctrl=true), "p"))
  assert_false(is_plain_shortcut(kb("p", alt=true), "p"))
  assert_false(is_plain_shortcut(kb("p", meta=true), "p"))
  assert_false(is_plain_shortcut(kb("p", repeat=true), "p"))
  assert_false(is_plain_shortcut(kb("p", composing=true), "p"))
  assert_false(is_plain_shortcut(kb("P", shift=true, composing=true), "P"))

  assert_true(is_plain_text_key(kb("p")))
  assert_true(is_plain_text_key(kb(" ")))
  assert_true(is_plain_text_key(kb("P", shift=true)))
  assert_false(is_plain_text_key(kb("Enter")))
  assert_false(is_plain_text_key(kb("Escape")))
  assert_false(is_plain_text_key(kb("Return")))
  assert_false(is_plain_text_key(kb("c", ctrl=true)))
}

///|
#derive(Eq)
priv struct DxModel {
  text : String
  clicks : Int
}

///|
priv enum DxMsg {
  DxText(String)
  DxInc
}

///|
fn mount_dx_app(
  seen_keys : Array[String],
  use_plain_stop : Bool,
) -> (Val[DxModel], Session) {
  let (mval, emit) = create_pure_state(
    { text: "", clicks: 0 },
    update=fn(m : DxModel, msg : DxMsg) -> DxModel {
      match msg {
        DxText(s) => { text: s, clicks: m.clicks }
        DxInc => { text: m.text, clicks: m.clicks + 1 }
      }
    },
  )
  let app = new(fn() {
    mval.view(fn(m : DxModel) -> @html.Html {
      let mut input_attrs = @html.Attrs::build()
      if use_plain_stop {
        input_attrs = input_attrs.stop_plain_keydown()
      }
      @html.div(
        id="root",
        style=@style.Style::new().flex_col().padding(@style.Edge::all(8.0)),
        on_keydown=@cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
          seen_keys.push(k.key())
          @cmd.none
        }),
        [
          @html.input(
            id="url",
            input_type=@html.InputType::Text,
            value=m.text,
            on_input=@cmd.Emit(fn(s : String) -> @cmd.Cmd {
              emit(DxText(s))
            }),
            attrs=input_attrs,
          ),
          @html.button(id="inc", on_click=emit(DxInc), "+"),
        ],
      )
    })
  })
  let s = app.mount_headless(width=400, height=300)
  (mval, s)
}

///|
fn static_test_app(label : String) -> App {
  new(fn() { val_new(fn() { @html.div([@html.span(label)]) }) })
}

///|
test "click_id, type_text and text_input_focused drive native controls" {
  let seen : Array[String] = []
  let (mval, s) = mount_dx_app(seen, true)
  assert_true(s.click_id("inc", tick_ms=5))
  assert_eq(mval.evaluate().clicks, 1)
  assert_false(s.click_id("does-not-exist"))
  assert_false(s.text_input_focused())

  s.type_text("hello world", into="url")
  assert_eq(s.native_input_text("url"), Some("hello world"))
  assert_eq(mval.evaluate().text, "hello world")
  assert_true(s.text_input_focused())

  // Plain character stays inside input (no root bubbling) but edits native text.
  seen.clear()
  let _ = s.key("p", "p", 0)
  assert_false(seen.contains("p"))
  assert_eq(s.native_input_text("url"), Some("hello worldp"))

  // Enter, Escape and Ctrl chords still bubble past the input.
  let _ = s.key("", "Return", 0)
  let _ = s.key("Escape", "Escape", 0)
  let _ = s.key("c", "c", 2)
  assert_true(seen.contains("Return"))
  assert_true(seen.contains("Escape"))
  assert_true(seen.contains("c"))

  // Moving focus to a button updates real native island focus immediately.
  assert_true(s.click_id("inc"))
  assert_eq(mval.evaluate().clicks, 2)
  assert_false(s.text_input_focused())

  // Without stop_plain_keydown, plain keys bubble as normal DOM events.
  let seen2 : Array[String] = []
  let (_, s2) = mount_dx_app(seen2, false)
  s2.type_text("a", into="url")
  seen2.clear()
  let _ = s2.key("p", "p", 0)
  assert_true(seen2.contains("p"))

  s.free()
  s2.free()
  @kit.text_sync()
}

///|
test "encode_png_rgb and Session::save_png write valid PNG bytes" {
  // 2x1 BGRA pixels: opaque red and semi-transparent blue over bg 29.
  let px : Bytes = b"\x00\x00\xff\xff\x40\x40\x40\x80"
  let png = encode_png_rgb(px, 2, 1)
  assert_true(png.length() > 8)
  assert_eq(png[0], b'\x89')
  assert_eq(png[1], b'P')
  assert_eq(png[2], b'N')
  assert_eq(png[3], b'G')
  assert_eq(encode_png_rgb(px, 0, 1), b"")

  let dir = "_analysis/ui_dx_test/save_png"
  assert_true(mkdir_all_path(dir))
  let app = static_test_app("frame")
  let s = app.mount_headless(width=100, height=60)
  assert_true(s.save_png(dir + "/frame.png"))
  s.free()
  @kit.text_sync()
}

///|
test "run_cli_with_args storyboard, screenshot and frames branches behave explicitly" {
  let base = "_analysis/ui_dx_test/run_cli"
  let sb_dir = base + "/default_sb"
  run_cli_with_args(static_test_app("sb"), [
    "app", "--storyboard", sb_dir, "--size", "120x80",
  ])
  assert_true(write_bytes_to_file(sb_dir + "/probe.txt", b"ok"))

  let custom_dir = base + "/custom_sb"
  let shot_dir = base + "/ignored_shot.png"
  let got_size = Ref((0, 0))
  let got_dir = Ref("")
  let saved_ok = Ref(false)
  run_cli_with_args(
    static_test_app("custom"),
    ["app", "--storyboard", custom_dir, "--screenshot", shot_dir, "--size", "222x133"],
    story=fn(s : Session, dir : String) {
      got_size.val = (s.width(), s.height())
      got_dir.val = dir
      saved_ok.val = s.save_png(dir + "/step-1.png")
    },
  )
  assert_eq(got_size.val, (222, 133))
  assert_eq(got_dir.val, custom_dir)
  assert_true(saved_ok.val)

  let frames_no_cb = base + "/frames_no_cb"
  run_cli_with_args(static_test_app("frames"), ["app", "--frames", frames_no_cb])
  assert_false(write_bytes_to_file(frames_no_cb + "/still.png", b"x"))

  let frames_cb_dir = base + "/frames_cb"
  let frames_called = Ref(false)
  let cb_dir_ok = Ref(false)
  let cb_write_ok = Ref(false)
  run_cli_with_args(
    static_test_app("frames-cb"),
    ["app", "--frames", frames_cb_dir],
    frames=fn(d : String) {
      frames_called.val = true
      cb_dir_ok.val = d == frames_cb_dir
      cb_write_ok.val = write_bytes_to_file(d + "/still.txt", b"still")
    },
  )
  assert_true(frames_called.val)
  assert_true(cb_dir_ok.val)
  assert_true(cb_write_ok.val)
  @kit.text_sync()
}
