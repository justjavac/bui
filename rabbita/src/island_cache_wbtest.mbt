// Whitebox tests for native input island overlay cache gating: cached overlay
// bitmaps must match freshly re-rendered captures whenever the cache skips.

fn isl_ov_bytes_eq(
  a : Map[String, NativeOverlayImage],
  b : Map[String, NativeOverlayImage],
) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for k, oa in a {
    match b.get(k) {
      Some(ob) =>
        if oa.w != ob.w || oa.h != ob.h || oa.dx != ob.dx || oa.dy != ob.dy || oa.pixels != ob.pixels {
          return false
        }
      None => return false
    }
  }
  true
}

fn isl_copy_overlays(st : InputIsland) -> Map[String, NativeOverlayImage] {
  let m : Map[String, NativeOverlayImage] = Map([])
  for k, o in st.overlays {
    m[k] = o
  }
  m
}

test "island overlay cache matches forced fresh capture when idle and unfocused" {
  reset_runtime()
  @kit.text_sync()
  let app = elmish(
    model="",
    view=fn(m : String, emit : @cmd.Emit[String]) -> @html.Html {
      @html.div(
        style=@style.Style::new().width(360.0).height(200.0),
        [
          @html.input(
            id="ic-in",
            value=m,
            on_input=@cmd.Emit(fn(s : String) { emit(s) }),
            style=@style.Style::new().width(200.0).height(28.0),
          ),
          @html.input(
            id="ic-rg",
            input_type=@html.InputType::Range,
            value="40",
            min=0,
            max=100,
            style=@style.Style::new().width(200.0).height(24.0),
          ),
          @html.button(id="ic-btn", "other"),
        ],
      )
    },
    update=fn(_m : String, msg : String, _emit : @cmd.Emit[String]) -> (String, @cmd.Cmd) {
      (msg, @cmd.none)
    },
  )
  let s = app.mount_headless(width=360, height=200)
  s.type_text("Pasta", into="ic-in")
  s.blur()
  for _i = 0; _i < 40; _i = _i + 1 {
    s.tick(50)
    match s.island.val {
      Some(st) =>
        if st.host.focused() is None && !st.host.needs_render() {
          break
        }
      None => break
    }
  }
  let st = s.island.val.unwrap()
  assert_true(st.host.focused() is None)
  assert_true(!st.host.needs_render())
  assert_true(st.overlays.length() > 0)

  // 1. Cached overlays equal a forced fresh render's overlays byte-for-byte.
  let cached1 = isl_copy_overlays(st)
  st.render_dirty.val = true
  s.flush()
  let forced1 = isl_copy_overlays(st)
  assert_true(isl_ov_bytes_eq(cached1, forced1))

  // 2. Hovering a native range control and moving away keeps cache exact.
  match s.bounds("ic-rg") {
    Some((x, y, w, h)) => {
      let _ = s.mouse_move(x + w / 2.0, y + h / 2.0)
      s.tick(100)
      let _ = s.mouse_move(2.0, 190.0)
      s.blur()
      for _i = 0; _i < 40; _i = _i + 1 {
        s.tick(50)
        if st.host.focused() is None && !st.host.needs_render() {
          break
        }
      }
      assert_true(!st.host.needs_render())
      let cached2 = isl_copy_overlays(st)
      st.render_dirty.val = true
      s.flush()
      let forced2 = isl_copy_overlays(st)
      assert_true(isl_ov_bytes_eq(cached2, forced2))
    }
    None => fail("ic-rg has no bounds")
  }

  // 3. Non-empty guard: if overlays are empty, flush must re-capture, never skip.
  st.render_dirty.val = false
  st.overlays.clear()
  s.flush()
  assert_true(st.overlays.length() > 0)

  s.free()
  reset_runtime()
  @kit.text_sync()
}
