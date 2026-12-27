// Whitebox regression tests for lifecycle, subscription ownership, window input
// routing, hit-testing, form-control sync and cache/area bounds (smell round).

///|
priv enum LhMsg {
  Inc
  BumpSub
}

///|
priv suberror RegSubPayload {
  RegSubPayload(Int)
}

///|
fn lh_click_id(s : Session, id : String) -> Unit raise Failure {
  match s.bounds(id) {
    Some((x, y, w, h)) => {
      let _ = s.click(x + w / 2.0, y + h / 2.0)
      s.tick(2)
    }
    None => fail("missing element " + id)
  }
}

///|
test "elmish builds state per mount and Session::free unloads subscriptions" {
  reset_runtime()
  let app = elmish(
    model=0,
    view=fn(n : Int, _emit : @cmd.Emit[LhMsg]) {
      @html.div([@html.span("count:" + n.to_string())])
    },
    update=fn(n : Int, msg : LhMsg, _emit : @cmd.Emit[LhMsg]) {
      match msg {
        BumpSub => (n + 1, @cmd.none)
        Inc => (n, @cmd.none)
      }
    },
    subscriptions=fn(_n : Int, emit : @cmd.Emit[LhMsg]) -> @sub.Sub {
      @sub.every(50, emit(LhMsg::BumpSub))
    },
  )
  // Lazy construction: no subscription listeners before mount.
  assert_eq(active_subscriptions(), 0)
  let s1 = app.mount_headless(width=120, height=80)
  assert_eq(active_subscriptions(), 1)
  s1.tick(60)
  assert_true(s1.has_text("count:1"))
  let s2 = app.mount_headless(width=120, height=80)
  assert_eq(active_subscriptions(), 2)
  // s2 has its own fresh model, not shared with s1's count:1.
  assert_true(s2.has_text("count:0"))
  s1.free()
  s1.free() // idempotent
  assert_eq(active_subscriptions(), 1)
  s2.tick(60)
  assert_true(s2.has_text("count:1"))
  s2.free()
  assert_eq(active_subscriptions(), 0)
  reset_runtime()
  @kit.text_sync()
}

///|
test "Session::free silences pending Cmd::delay messages on disposed cell" {
  reset_runtime()
  let app = elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[LhMsg]) {
      @html.button(
        id="fire-delay",
        on_click=emit(LhMsg::Inc),
        "v" + n.to_string(),
      )
    },
    update=fn(n : Int, msg : LhMsg, emit : @cmd.Emit[LhMsg]) {
      match msg {
        Inc => (n, @cmd.delay(emit(LhMsg::BumpSub), 50))
        BumpSub => (n + 100, @cmd.none)
      }
    },
  )
  let s = app.mount_headless(width=120, height=80)
  lh_click_id(s, "fire-delay")
  assert_true(pending_timers() > 0)
  s.free()
  // Advance global virtual clock past the timer; disposed cell must ignore it.
  let _ = tick(200)
  let _ = drain()
  assert_eq(active_subscriptions(), 0)
  reset_runtime()
  @kit.text_sync()
}

///|
priv enum DupSubMsg {
  LeftHit
  RightHit
}

///|
test "duplicate subscription keys in one Sub batch both stay active" {
  reset_runtime()
  let app = elmish(
    model=(0, 0),
    view=fn(m : (Int, Int), _emit : @cmd.Emit[DupSubMsg]) {
      @html.span("pair:" + m.0.to_string() + ":" + m.1.to_string())
    },
    update=fn(m : (Int, Int), msg : DupSubMsg, _emit : @cmd.Emit[DupSubMsg]) {
      match msg {
        LeftHit => ((m.0 + 1, m.1), @cmd.none)
        RightHit => ((m.0, m.1 + 1), @cmd.none)
      }
    },
    subscriptions=fn(_m : (Int, Int), emit : @cmd.Emit[DupSubMsg]) -> @sub.Sub {
      @sub.batch([
        @sub.on_key_down(@cmd.Emit(fn(_k : @common.Keyboard) -> @cmd.Cmd {
          emit(DupSubMsg::LeftHit)
        })),
        @sub.on_key_down(@cmd.Emit(fn(_k : @common.Keyboard) -> @cmd.Cmd {
          emit(DupSubMsg::RightHit)
        })),
      ])
    },
  )
  let single = @sub.on_key_down(@cmd.Emit(fn(_k : @common.Keyboard) -> @cmd.Cmd {
    @cmd.none
  }))
  assert_true(single.to_map(filter_global=false).contains("on_key_down"))
  assert_eq(single.to_map(filter_global=false).length(), 1)

  let s = app.mount_headless(width=120, height=80)
  assert_eq(active_subscriptions(), 2)
  let _ = s.key("x", "KeyX", 0)
  s.tick(2)
  assert_true(s.has_text("pair:1:1"))
  s.free()
  assert_eq(active_subscriptions(), 0)
  reset_runtime()
  @kit.text_sync()
}

///|
test "disabled ancestor blocks child clicks and focus_id does not press" {
  reset_runtime()
  let app = elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[LhMsg]) {
      @html.div([
        @html.button(
          id="dis-btn",
          disabled=true,
          on_click=emit(LhMsg::Inc),
          [@html.span(id="dis-inner", "Inner label")],
        ),
        @html.button(id="ok-btn", on_click=emit(LhMsg::BumpSub), "OK"),
        @html.span("clicks=" + n.to_string()),
      ])
    },
    update=fn(n : Int, msg : LhMsg, _emit : @cmd.Emit[LhMsg]) {
      match msg {
        Inc => (n + 1, @cmd.none)
        BumpSub => (n + 10, @cmd.none)
      }
    },
  )
  let s = app.mount_headless(width=300, height=200)
  lh_click_id(s, "dis-inner")
  assert_true(s.has_text("clicks=0"))
  lh_click_id(s, "dis-btn")
  assert_true(s.has_text("clicks=0"))
  assert_true(!s.focus_id("dis-btn"))
  assert_true(s.focus_id("ok-btn"))
  assert_true(s.active() is None)
  assert_true(s.focused() == Some("ok-btn"))
  lh_click_id(s, "ok-btn")
  assert_true(s.has_text("clicks=10"))
  s.free()
  reset_runtime()
  @kit.text_sync()
}

///|
priv enum ClickDataMsg {
  ClickAt(Int, Int)
}

///|
test "click event delivers MouseData to Attrs::on_mouse click handler" {
  reset_runtime()
  let app = elmish(
    model="none",
    view=fn(m : String, emit : @cmd.Emit[ClickDataMsg]) {
      @html.div(
        id="box",
        style=@style.Style::new().width(120.0).height(80.0),
        attrs=@html.Attrs::build().on_mouse(
          "click",
          @cmd.Emit(fn(mm : @common.Mouse) -> @cmd.Cmd {
            emit(ClickDataMsg::ClickAt(mm.client_pos().x.to_int(), mm.client_pos().y.to_int()))
          }),
        ),
        [@html.span(m)],
      )
    },
    update=fn(m : String, msg : ClickDataMsg, _emit : @cmd.Emit[ClickDataMsg]) {
      match msg {
        ClickAt(x, y) => ("at:" + x.to_string() + "," + y.to_string(), @cmd.none)
        _ => (m, @cmd.none)
      }
    },
  )
  let s = app.mount_headless(width=200, height=120)
  let _ = s.click(35.0, 40.0)
  s.tick(2)
  assert_true(s.has_text("at:35,40"))
  s.free()
  reset_runtime()
  @kit.text_sync()
}

///|
#derive(Eq)
priv struct ResizeSt {
  w : Int
  h : Int
  count : Int
}

priv enum ResizeMsg {
  Resized(Int, Int)
}

///|
test "window render_into notifies on_resize once per size change" {
  reset_runtime()
  let app = elmish(
    model={ w: -1, h: -1, count: 0 },
    view=fn(m : ResizeSt, _emit : @cmd.Emit[ResizeMsg]) {
      @html.span(
        "vp:" + m.w.to_string() + "x" + m.h.to_string() + "#" + m.count.to_string(),
      )
    },
    update=fn(m : ResizeSt, msg : ResizeMsg, _emit : @cmd.Emit[ResizeMsg]) {
      match msg {
        Resized(w, h) => ({ w, h, count: m.count + 1 }, @cmd.none)
      }
    },
    subscriptions=fn(_m : ResizeSt, emit : @cmd.Emit[ResizeMsg]) -> @sub.Sub {
      @sub.on_resize(@cmd.Emit(fn(vp : @common.Viewport) -> @cmd.Cmd {
        emit(ResizeMsg::Resized(vp.width.to_int(), vp.height.to_int()))
      }))
    },
  )
  let s = app.mount_headless(width=120, height=80)
  let r = @kit.Raster::new(300, 200).unwrap()
  s.render_into(r, 300, 200)
  assert_true(s.has_text("vp:300x200#1"))
  s.render_into(r, 300, 200)
  assert_true(s.has_text("vp:300x200#1"))
  s.render_into(r, 320, 200)
  assert_true(s.has_text("vp:320x200#2"))
  let _ = r.free()
  s.free()
  reset_runtime()
  @kit.text_sync()
}

///|
priv enum WinEvMsg {
  WinClicked
  WinCtx
  WinMag
}

#derive(Eq)
priv struct WinEvModel {
  clicks : Int
  ctxs : Int
  mags : Int
}

///|
fn mk_custom_ev(kind : @kit.CustomEventKind, btn : Int) -> @kit.CustomEvent {
  {
    kind,
    x: 30.0,
    y: 40.0,
    button: btn,
    mods: 0,
    clicks: 1,
    wheel_x: 0.0,
    wheel_y: 0.0,
    text: "",
    keysym: "",
    touch_id: 0,
    touch_phase: 0,
    magnify: 0.1,
    rotate: 0.0,
  }
}

///|
test "window handle_custom_event routes buttons, Leave and Magnify cleanly" {
  reset_runtime()
  let app = elmish(
    model={ clicks: 0, ctxs: 0, mags: 0 },
    view=fn(m : WinEvModel, emit : @cmd.Emit[WinEvMsg]) {
      @html.div(
        id="area",
        style=@style.Style::new().width(200.0).height(150.0),
        attrs=@html.Attrs::build()
          .on_mouse("click", @cmd.Emit(fn(_mm : @common.Mouse) -> @cmd.Cmd {
            emit(WinEvMsg::WinClicked)
          }))
          .on_mouse("contextmenu", @cmd.Emit(fn(_mm : @common.Mouse) -> @cmd.Cmd {
            emit(WinEvMsg::WinCtx)
          }))
          .on_double("magnify", @cmd.Emit(fn(_d : Double) -> @cmd.Cmd {
            emit(WinEvMsg::WinMag)
          })),
        [@html.span("c" + m.clicks.to_string() + ":x" + m.ctxs.to_string() + ":m" + m.mags.to_string())],
      )
    },
    update=fn(m : WinEvModel, msg : WinEvMsg, _emit : @cmd.Emit[WinEvMsg]) {
      match msg {
        WinClicked => ({ ..m, clicks: m.clicks + 1 }, @cmd.none)
        WinCtx => ({ ..m, ctxs: m.ctxs + 1 }, @cmd.none)
        WinMag => ({ ..m, mags: m.mags + 1 }, @cmd.none)
      }
    },
  )
  let s = app.mount_headless(width=220, height=180)
  handle_custom_event(s, mk_custom_ev(@kit.CustomEventKind::Press, 1))
  handle_custom_event(s, mk_custom_ev(@kit.CustomEventKind::Release, 1))
  assert_true(s.has_text("c1:x0:m0"))
  // Stray release without press must NOT synthesize a click.
  handle_custom_event(s, mk_custom_ev(@kit.CustomEventKind::Release, 1))
  assert_true(s.has_text("c1:x0:m0"))
  // Right press/release fires contextmenu once, not click.
  handle_custom_event(s, mk_custom_ev(@kit.CustomEventKind::Press, 3))
  handle_custom_event(s, mk_custom_ev(@kit.CustomEventKind::Release, 3))
  assert_true(s.has_text("c1:x1:m0"))
  // Magnify invokes magnify handlers.
  handle_custom_event(s, mk_custom_ev(@kit.CustomEventKind::Magnify, 0))
  assert_true(s.has_text("c1:x1:m1"))
  // Leave clears hover.
  let _ = s.mouse_move(30.0, 40.0)
  assert_true(s.hovered() is Some(_))
  handle_custom_event(s, mk_custom_ev(@kit.CustomEventKind::Leave, 0))
  assert_true(s.hovered() is None)
  s.free()
  reset_runtime()
  @kit.text_sync()
}

///|
test "hidden attribute and input type=hidden neither render nor receive hits" {
  reset_runtime()
  let app = elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[LhMsg]) {
      @html.div(
        style=@style.Style::new().width(300.0).height(200.0),
        [
          @html.div(
            id="hid-box",
            hidden=true,
            style=@style.Style::new().width(120.0).height(40.0),
            on_click=emit(LhMsg::Inc),
            [@html.span("HiddenMarkerText")],
          ),
          @html.input(
            id="ih-box",
            input_type=@html.InputType::Hidden,
            value="secret",
          ),
          @html.span("n=" + n.to_string()),
        ],
      )
    },
    update=fn(n : Int, _msg : LhMsg, _emit : @cmd.Emit[LhMsg]) {
      (n + 1, @cmd.none)
    },
  )
  let s = app.mount_headless(width=300, height=200)
  assert_true(!s.style_of("hid-box").unwrap().visible)
  assert_true(!s.style_of("ih-box").unwrap().visible)
  assert_true(s.native_input_count() == 0)
  let _ = s.click(20.0, 20.0)
  assert_true(s.has_text("n=0"))
  s.free()
  reset_runtime()
  @kit.text_sync()
}

///|
test "zero-size mount/island resize is safe and cleared text stays empty" {
  reset_runtime()
  let zero_app = elmish(
    model=0,
    view=fn(_m : Int, _emit : @cmd.Emit[LhMsg]) {
      @html.div([@html.textarea(id="zta", "abc")])
    },
    update=fn(m : Int, _msg : LhMsg, _emit : @cmd.Emit[LhMsg]) { (m, @cmd.none) },
  )
  let zs = zero_app.mount_headless(width=0, height=0)
  assert_eq(zs.native_input_count(), 0)
  zs.free()

  let app = elmish(
    model=0,
    view=fn(_m : Int, _emit : @cmd.Emit[LhMsg]) {
      @html.textarea(id="ta", style=@style.Style::new().width(200.0).height(80.0), "hello")
    },
    update=fn(m : Int, _msg : LhMsg, _emit : @cmd.Emit[LhMsg]) { (m, @cmd.none) },
  )
  let s = app.mount_headless(width=280, height=160)
  assert_eq(s.native_input_text("ta"), Some("hello"))
  // Focus, move caret to end and backspace the initial text away.
  lh_click_id(s, "ta")
  let _ = s.key("", "End", 0)
  for _i = 0; _i < 10; _i = _i + 1 {
    let _ = s.key("", "BackSpace", 0)
  }
  s.tick(4)
  assert_eq(s.native_input_text("ta"), Some(""))
  s.resize(320, 200)
  assert_eq(s.native_input_text("ta"), Some(""))
  s.resize(0, 0)
  assert_true(s.pixels() is None)
  match s.island.val {
    Some(st) => {
      assert_true(st.overlays.is_empty())
      match st.controls.get("ta") {
        Some(c) => assert_true(!c.visible)
        None => fail("textarea control missing at 0x0")
      }
    }
    None => fail("island state dropped at 0x0")
  }
  assert_eq(s.native_input_text("ta"), Some(""))
  s.resize(320, 200)
  assert_eq(s.native_input_count(), 1)
  assert_eq(s.native_input_text("ta"), Some(""))
  match s.pixels() {
    Some(px) => assert_eq(px.length(), 320 * 200 * 4)
    None => assert_true(false)
  }
  s.free()
  reset_runtime()
  @kit.text_sync()
}

///|
test "select selected=false attrs do not force selection back to index 0" {
  reset_runtime()
  let app = elmish(
    model="",
    view=fn(cur : String, _emit : @cmd.Emit[LhMsg]) {
      @html.select(
        id="sel",
        style=@style.Style::new().width(160.0).height(30.0),
        [
          @html.option(value="a", selected=cur == "a", "Alpha"),
          @html.option(value="b", selected=cur == "b", "Beta"),
        ],
      )
    },
    update=fn(m : String, _msg : LhMsg, _emit : @cmd.Emit[LhMsg]) { (m, @cmd.none) },
  )
  let s = app.mount_headless(width=240, height=120)
  match s.island.val {
    Some(st) =>
      match st.controls.get("sel") {
        Some(c) => set_index_silent(c.ctrl, 1)
        None => fail("missing native select control")
      }
    None => fail("missing island")
  }
  s.tick(20)
  assert_eq(s.native_select_index("sel"), Some(1))
  s.free()
  reset_runtime()
  @kit.text_sync()
}

///|
test "numeric parser, FX area guard and bounded text width cache" {
  assert_true(parse_num_text("--5") is None)
  assert_true(parse_num_text("1 2") is None)
  assert_true(parse_num_text("1.2.3") is None)
  assert_true(parse_num_text("-") is None)
  assert_eq(parse_num_text("5."), Some(5.0))
  assert_eq(parse_num_text("-.5"), Some(-0.5))
  assert_eq(parse_num_text("+2.5"), Some(2.5))

  // Huge dimensions on a tiny buffer must return immediately, never allocate or panic.
  let tiny = FixedArray::make(16, b'\x01')
  fx_drop_shadow_in_place(
    tiny, 32768, 32768, @style.Shadow::new(x=0.0, y=0.0, blur=10.0, spread=0.0, color=@style.Color::rgb(0, 0, 0)),
  )
  fx_blur_in_place(tiny, 30062, 20062, 4.0)
  assert_eq(tiny[0], b'\x01')

  reset_runtime()
  let app = elmish(
    model=0,
    view=fn(_n : Int, _emit : @cmd.Emit[LhMsg]) { @html.span(id="measure-span", "measure") },
    update=fn(m : Int, _msg : LhMsg, _emit : @cmd.Emit[LhMsg]) { (m, @cmd.none) },
  )
  let s = app.mount_headless(width=200, height=60)
  let cs = s.style_of("measure-span").unwrap()
  for i = 0; i < 17000; i = i + 1 {
    let _ = measure_raw("cache-entry-" + i.to_string(), cs)
  }
  assert_true(g_text_width_cache.length() <= 16384)
  reset_runtime()
  assert_eq(g_text_width_cache.length(), 0)
  s.free()
  reset_runtime()
  @kit.text_sync()
}

///|
test "headless resize recreates raster and respects freed and windowed sessions" {
  reset_runtime()
  @kit.text_sync()
  let app = elmish(
    model=0,
    view=fn(n : Int, _emit : @cmd.Emit[Int]) -> Html {
      @html.div(id="box", "size=" + n.to_string())
    },
    update=fn(n : Int, _msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
      (n, @cmd.none)
    },
  )
  let s = app.mount_headless(width=0, height=0)
  assert_true(s.pixels() is None)
  s.resize(320, 200)
  assert_eq(s.width(), 320)
  assert_eq(s.height(), 200)
  match s.pixels() {
    Some(px) => assert_eq(px.length(), 320 * 200 * 4)
    None => assert_true(false)
  }
  s.resize(0, 0)
  assert_true(s.pixels() is None)
  s.resize(160, 100)
  match s.pixels() {
    Some(px) => assert_eq(px.length(), 160 * 100 * 4)
    None => assert_true(false)
  }
  s.free()
  s.resize(100, 100)
  assert_true(s.pixels() is None)
  assert_eq(s.width(), 160)
  assert_eq(s.height(), 100)

  // Windowed session construction path (raster = None, headless_raster omitted):
  // positive resize updates dims but never allocates an offscreen raster.
  let root_val : Val[Html] = Val::constant(@html.div(id="wbox", "w"))
  let ws = session_of(root_val, 120, 80, @style.Theme::light(), None)
  assert_true(!ws.headless_raster)
  assert_true(ws.raster.val is None)
  ws.resize(300, 200)
  assert_eq(ws.width(), 300)
  assert_eq(ws.height(), 200)
  assert_true(ws.raster.val is None)
  assert_true(ws.pixels() is None)
  ws.free()
  reset_runtime()
  @kit.text_sync()
}

///|
test "reset_runtime unloads live cell subscriptions once and reloads on next message" {
  reset_runtime()
  @kit.text_sync()
  let load_count : Ref[Int] = Ref(0)
  let unload_count : Ref[Int] = Ref(0)
  let tag_count : Ref[Int] = Ref(0)
  let loader = @sub.SubLoader(fn(payload : Error, _sched) -> @sub.RunningSub? {
    match payload {
      RegSubPayload(_) => {
        load_count.val = load_count.val + 1
        Some({
          unload: fn(_s) { unload_count.val = unload_count.val + 1 },
          update_tagger: fn(_p : Error) { tag_count.val = tag_count.val + 1 },
        })
      }
      _ => None
    }
  })
  let (_v, emit, cell) = create_state_cell(
    0,
    update=fn(n : Int, msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
      (n + msg, @cmd.none)
    },
    subscriptions=fn(_n : Int, _emit : @cmd.Emit[Int]) -> @sub.Sub {
      @sub.custom_sub(
        "reg-custom-sub",
        @sub.Local,
        RegSubPayload(1),
        loader,
      )
    },
  )
  assert_eq(load_count.val, 1)
  assert_eq(cell.sub_map.val.length(), 1)
  assert_true(g_cell_sub_maps.get(cell.sub_reg_id) is Some(_))

  reset_runtime()
  assert_eq(unload_count.val, 1)
  assert_eq(load_count.val, 1)
  assert_eq(cell.sub_map.val.length(), 0)
  assert_true(cell.emit.val is Some(_))
  assert_eq(cell.model.val, 0)

  // Immediate second reset does not double-unload and does not reload eagerly.
  reset_runtime()
  assert_eq(unload_count.val, 1)
  assert_eq(load_count.val, 1)

  // Next processed message reloads a fresh RunningSub (no tagger on old handle).
  run_cmd(emit.run(5))
  let _ = drain()
  assert_eq(cell.model.val, 5)
  assert_eq(load_count.val, 2)
  assert_eq(tag_count.val, 0)
  assert_eq(unload_count.val, 1)
  assert_eq(cell.sub_map.val.length(), 1)

  // Disposal unloads the reloaded sub once, unregisters and detaches emitter.
  dispose_state_cell(cell)
  assert_eq(unload_count.val, 2)
  assert_eq(cell.sub_map.val.length(), 0)
  assert_true(cell.emit.val is None)
  assert_true(g_cell_sub_maps.get(cell.sub_reg_id) is None)

  // Messages after disposal load nothing; final reset never double-unloads.
  run_cmd(emit.run(7))
  let _ = drain()
  assert_eq(cell.model.val, 5)
  assert_eq(load_count.val, 2)
  reset_runtime()
  assert_eq(unload_count.val, 2)
  @kit.text_sync()
}

///|
test "reset_runtime lets live elmish sessions reload subscriptions on next update" {
  reset_runtime()
  @kit.text_sync()
  let app = elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[Int]) -> Html {
      @html.div([
        @html.button(id="bump", on_click=emit(1), "Bump"),
        @html.span("ticks=" + n.to_string()),
      ])
    },
    update=fn(n : Int, msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
      (n + msg, @cmd.none)
    },
    subscriptions=fn(_n : Int, emit : @cmd.Emit[Int]) -> @sub.Sub {
      @sub.every(50, emit(1))
    },
  )
  let s = app.mount_headless(width=160, height=80)
  assert_eq(active_subscriptions(), 1)
  s.tick(50)
  assert_true(s.has_text("ticks=1"))

  // Simulate global reset while the session stays alive.
  reset_runtime()
  assert_eq(active_subscriptions(), 0)
  s.tick(50)
  assert_true(s.has_text("ticks=1"))

  // A DOM click processes a message, runs update and handle_subs -> reloads.
  assert_true(s.click_id("bump", tick_ms=1))
  assert_eq(active_subscriptions(), 1)
  assert_true(s.has_text("ticks=2"))
  s.tick(50)
  assert_true(s.has_text("ticks=3"))

  s.free()
  assert_eq(active_subscriptions(), 0)
  reset_runtime()
  @kit.text_sync()
}
