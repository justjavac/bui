// Whitebox tests for Session::blur / focus_next / click_focused, native text
// self-blur focus_path reconciliation and Attrs::prevent_key_default routing.

#derive(Eq)
priv struct KfModel {
  text : String
  other : String
  clicks : Int
}

priv enum KfMsg {
  KfText(String)
  KfOther(String)
  KfClick
}

fn kf_mount(seen : Array[String], prevent : Bool) -> Session {
  let app = elmish(
    model={ text: "", other: "", clicks: 0 },
    view=fn(m : KfModel, emit : @cmd.Emit[KfMsg]) -> @html.Html {
      let f2_attrs = if prevent {
        @html.Attrs::build().prevent_key_default(["Escape", "ArrowDown", "Enter"])
      } else {
        @html.Attrs::build()
      }
      @html.div(
        id="kf-root",
        style=@style.Style::new().flex_col().padding(@style.Edge::all(8.0)),
        on_keydown=@cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
          seen.push(k.key())
          @cmd.none
        }),
        [
          @html.input(
            id="kf-in1",
            input_type=@html.InputType::Text,
            value=m.text,
            on_input=@cmd.Emit(fn(t : String) { emit(KfMsg::KfText(t)) }),
            attrs=@html.Attrs::build(),
          ),
          @html.input(
            id="kf-in2",
            input_type=@html.InputType::Text,
            value=m.other,
            on_input=@cmd.Emit(fn(t : String) { emit(KfMsg::KfOther(t)) }),
            attrs=f2_attrs,
          ),
          @html.button(
            id="kf-btn",
            style=@style.Style::new().width(80.0).height(28.0),
            on_click=emit(KfMsg::KfClick),
            "Go",
          ),
          @html.div(
            id="kf-skip",
            style=@style.Style::new().width(40.0).height(24.0),
            attrs=@html.Attrs::build().tabindex(-1),
            "skip",
          ),
          @html.div(
            id="kf-plain",
            style=@style.Style::new().width(40.0).height(24.0),
            "plain",
          ),
        ],
      )
    },
    update=fn(m : KfModel, msg : KfMsg, _emit : @cmd.Emit[KfMsg]) -> (KfModel, @cmd.Cmd) {
      match msg {
        KfText(t) => ({ ..m, text: t }, @cmd.none)
        KfOther(t) => ({ ..m, other: t }, @cmd.none)
        KfClick => ({ ..m, clicks: m.clicks + 1 }, @cmd.none)
      }
    },
  )
  let s = app.mount_headless(width=420, height=320)
  s.tick(10)
  s
}

test "Session::blur clears DOM and native text focus without focusing a neighbour" {
  reset_runtime()
  let seen : Array[String] = []
  let s = kf_mount(seen, false)
  assert_true(s.focus_id("kf-in1"))
  assert_true(s.text_input_focused())
  s.type_text("abc")
  assert_eq(s.native_input_text("kf-in1"), Some("abc"))
  s.blur()
  assert_eq(s.focused(), None)
  assert_false(s.text_input_focused())
  let _ = s.key("x", "x", 0)
  assert_eq(s.native_input_text("kf-in1"), Some("abc"))
  s.blur()
  assert_eq(s.focused(), None)
  s.free()
  reset_runtime()
  @kit.text_sync()
}

test "native Escape self-blur does not resurrect native focus on later keys" {
  reset_runtime()
  let seen : Array[String] = []
  let s = kf_mount(seen, false)
  assert_true(s.focus_id("kf-in1"))
  s.type_text("hello")
  assert_true(s.text_input_focused())
  let _ = s.key("", "Escape", 0)
  assert_false(s.text_input_focused())
  assert_true(seen.contains("Escape"))
  let txt_after_esc = s.native_input_text("kf-in1").unwrap_or("NONE")
  let _ = s.key("/", "/", 0)
  assert_false(s.text_input_focused())
  let _ = s.key("z", "z", 0)
  assert_false(s.text_input_focused())
  assert_eq(s.native_input_text("kf-in1"), Some(txt_after_esc))
  assert_true(seen.contains("z"))
  // Explicit focus_id focuses native island directly and restores typing.
  assert_true(s.focus_id("kf-in1"))
  assert_true(s.text_input_focused())
  let _ = s.key("!", "!", 0)
  assert_eq(s.native_input_text("kf-in1"), Some(txt_after_esc + "!"))
  s.free()
  reset_runtime()
  @kit.text_sync()
}

test "prevent_key_default blocks native Escape and arrows but keeps handlers" {
  reset_runtime()
  let seen : Array[String] = []
  let s = kf_mount(seen, true)
  assert_true(s.focus_id("kf-in2"))
  s.type_text("ab")
  assert_eq(s.native_input_text("kf-in2"), Some("ab"))
  seen.clear()
  let _ = s.key("", "Escape", 0)
  assert_true(s.text_input_focused())
  assert_eq(s.focused(), Some("kf-in2"))
  assert_eq(s.native_input_text("kf-in2"), Some("ab"))
  assert_true(seen.contains("Escape"))
  let _ = s.key("", "ArrowDown", 0)
  assert_true(s.text_input_focused())
  assert_eq(s.native_input_text("kf-in2"), Some("ab"))
  assert_true(seen.contains("ArrowDown"))
  // Unlisted plain characters still edit the native text control normally.
  let _ = s.key("c", "c", 0)
  assert_eq(s.native_input_text("kf-in2"), Some("abc"))
  // Listed Enter is blocked from native widget (no text change) yet bubbles.
  let _ = s.key("", "Enter", 0)
  assert_true(s.text_input_focused())
  assert_true(seen.contains("Enter"))
  s.free()
  reset_runtime()
  @kit.text_sync()
}

test "focus_next wraps and skips tabindex -1, click_focused activates focused" {
  reset_runtime()
  let seen : Array[String] = []
  let s = kf_mount(seen, false)
  assert_false(s.click_focused())
  assert_true(s.focus_id("kf-in2"))
  assert_true(s.focus_next())
  assert_eq(s.focused(), Some("kf-btn"))
  // kf-skip has tabindex="-1" and kf-plain is not focusable: wraps to kf-in1.
  assert_true(s.focus_next())
  assert_eq(s.focused(), Some("kf-in1"))
  assert_true(s.focus_next(backwards=true))
  assert_eq(s.focused(), Some("kf-btn"))
  assert_true(s.focus_next(backwards=true))
  assert_eq(s.focused(), Some("kf-in2"))
  assert_true(s.focus_id("kf-btn"))
  assert_true(s.click_focused())
  s.blur()
  assert_eq(s.focused(), None)
  assert_false(s.click_focused())
  assert_true(s.focus_next())
  assert_eq(s.focused(), Some("kf-in1"))
  s.free()
  reset_runtime()
  @kit.text_sync()
}

test "prevent_key_default list matching is newline-exact and honours stop" {
  let spec = "\nEscape\n/\nArrowDown\n"
  assert_true(key_spec_matches(spec, "Escape"))
  assert_true(key_spec_matches(spec, "/"))
  assert_false(key_spec_matches(spec, "Esc"))
  assert_false(key_spec_matches(spec, ""))
  assert_false(key_spec_matches("\n\n", "Escape"))
}
