// Tests for the P3 gap closure: Val::assoc, Status, cmd runtime effects,
// subscription driving and interaction flags.

///|
priv suberror TestErr {
  Boom
  Other
}

///|
priv suberror SubPayload {
  SubPayload(Int32)
}

///|
test "Status equal, not_equal and tag follow incremental semantics" {
  inspect(@ui.Status::equal(@ui.Pending, @ui.Pending), content="true")
  inspect(@ui.Status::equal(@ui.Loaded(1), @ui.Loaded(1)), content="true")
  inspect(@ui.Status::equal(@ui.Loaded(1), @ui.Loaded(2)), content="false")
  inspect(@ui.Status::equal(@ui.Loaded(1), @ui.Pending), content="false")
  inspect(
    @ui.Status::equal(@ui.Failed(Boom), @ui.Failed(Other)),
    content="true",
  )
  inspect(@ui.Status::equal(@ui.Failed(Boom), @ui.Pending), content="false")
  inspect(@ui.Status::not_equal(@ui.Pending, @ui.Loaded(0)), content="true")
  inspect(@ui.Status::tag(@ui.Pending), content="pending")
  inspect(@ui.Status::tag(@ui.Loaded(1)), content="loaded")
  inspect(@ui.Status::tag(@ui.Failed(Boom)), content="failed")
}

///|
test "Val::assoc caches one child Val per key" {
  let calls : Ref[Int32] = Ref(0)
  let data : Ref[@vector.Vector[(Int32, String)]] = Ref(
    @vector.Vector([(1, "a"), (2, "b")][:]),
  )
  let src : @ui.Val[@vector.Vector[(Int32, String)]] = @ui.val_new(fn() {
    data.val
  })
  let rows = src.assoc(fn(k : Int32, v : @ui.Val[String]) -> @ui.Val[String] {
    calls.val = calls.val + 1
    v.map(fn(s : String) -> String { k.to_string() + ":" + s })
  })
  let r1 = rows.evaluate()
  inspect(r1.length(), content="2")
  inspect(r1.at(0), content="1:a")
  inspect(r1.at(1), content="2:b")
  inspect(calls.val, content="2")
  // updating a value reuses the cached child
  data.val = @vector.Vector([(1, "A"), (2, "b")][:])
  let r2 = rows.evaluate()
  inspect(r2.at(0), content="1:A")
  inspect(calls.val, content="2")
  // removing a key disposes its child; re-adding recreates it
  data.val = @vector.Vector([(1, "A")][:])
  inspect(rows.evaluate().length(), content="1")
  data.val = @vector.Vector([(1, "A"), (2, "c")][:])
  let r4 = rows.evaluate()
  inspect(r4.at(1), content="2:c")
  inspect(calls.val, content="3")
}

///|
test "Val::assoc_by derives keys with by" {
  let calls : Ref[Int32] = Ref(0)
  let data : Ref[@vector.Vector[String]] = Ref(@vector.Vector(["x", "y"][:]))
  let src : @ui.Val[@vector.Vector[String]] = @ui.val_new(fn() { data.val })
  let rows = src.assoc_by(
    fn(k : String, v : @ui.Val[String]) -> @ui.Val[String] {
      calls.val = calls.val + 1
      v.map(fn(s : String) -> String { k + "=" + s })
    },
    by=fn(s : String) -> String { s },
  )
  let r = rows.evaluate()
  inspect(r.at(0), content="x=x")
  data.val = @vector.Vector(["x", "y", "z"][:])
  let r2 = rows.evaluate()
  inspect(r2.length(), content="3")
  inspect(r2.at(2), content="z=z")
  inspect(calls.val, content="3")
}

///|
test "perform delivers the async result into the update loop" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (n, emit) = @ui.create_state_with_init(
      init=fn(emit : @cmd.Emit[Int32]) -> (Int32, @cmd.Cmd) {
        (
          0,
          @cmd.perform(fn(v : Int32) -> @cmd.Cmd { emit(v) }, async fn() noraise {
            21 * 2
          }),
        )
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
  inspect(s.has_text("42"), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "attempt delivers Ok and Err results as messages" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let on_result = fn_wrap_result()
    let (state, emit) = @ui.create_state_with_init(
      init=fn(emit : @cmd.Emit[String]) -> (String, @cmd.Cmd) {
        (
          "",
          @cmd.batch([
            @cmd.attempt(on_result(emit), async fn() -> Int32 raise TestErr {
              7
            }),
            @cmd.attempt(on_result(emit), async fn() -> Int32 raise TestErr {
              raise Boom
            }),
          ]),
        )
      },
      update=fn(
        m : String,
        msg : String,
        _emit : @cmd.Emit[String],
      ) -> (String, @cmd.Cmd) {
        (m + msg + ";", @cmd.none)
      },
    )
    state.view(fn(v : String) -> @html.Html {
      @html.div([@html.span(id="s", v)])
    })
  })
  let s = app.mount_headless(width=240, height=60)
  inspect(s.has_text("ok:7;"), content="true")
  inspect(s.has_text("boom;"), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
fn fn_wrap_result() -> (@cmd.Emit[String]) -> (Result[Int32, TestErr]) -> @cmd.Cmd {
  fn(emit : @cmd.Emit[String]) -> (Result[Int32, TestErr]) -> @cmd.Cmd {
    fn(r : Result[Int32, TestErr]) -> @cmd.Cmd {
      match r {
        Ok(v) => emit("ok:" + v.to_string())
        Err(Boom) => emit("boom")
        Err(Other) => emit("other")
      }
    }
  }
}

///|
test "effect runs async side effects before the first frame" {
  @ui.reset_runtime()
  let log : Ref[Int32] = Ref(0)
  let app = @ui.new(fn() {
    let (n, _emit) = @ui.create_state_with_init(
      init=fn(_emit : @cmd.Emit[Int32]) -> (Int32, @cmd.Cmd) {
        (0, @cmd.effect(async fn() noraise { log.val = log.val + 5 }))
      },
      update=fn(
        n : Int32,
        _m : Int32,
        _e : @cmd.Emit[Int32],
      ) -> (Int32, @cmd.Cmd) {
        (n, @cmd.none)
      },
    )
    n.view(fn(v : Int32) -> @html.Html { @html.div(v.to_string()) })
  })
  let s = app.mount_headless(width=80, height=40)
  inspect(log.val, content="5")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "every subscription ticks on the virtual clock and unloads when removed" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (n, emit) = @ui.create_state(
      0,
      update=fn(
        n : Int32,
        msg : Int32,
        _emit : @cmd.Emit[Int32],
      ) -> (Int32, @cmd.Cmd) {
        (n + msg, @cmd.none)
      },
      subscriptions=fn(n : Int32, emit : @cmd.Emit[Int32]) -> @sub.Sub {
        if n < 3 {
          @sub.every(100, emit(1))
        } else {
          @sub.none
        }
      },
    )
    n.view(fn(v : Int32) -> @html.Html {
      @html.div([@html.span(id="n", v.to_string())])
    })
  })
  let s = app.mount_headless(width=80, height=40)
  inspect(@ui.active_subscriptions(), content="1")
  inspect(s.has_text("0"), content="true")
  s.tick(99)
  inspect(s.has_text("0"), content="true")
  s.tick(1)
  inspect(s.has_text("1"), content="true")
  inspect(@ui.active_subscriptions(), content="1")
  s.tick(100)
  inspect(s.has_text("2"), content="true")
  s.tick(100)
  inspect(s.has_text("3"), content="true")
  inspect(@ui.active_subscriptions(), content="0")
  s.tick(500)
  inspect(s.has_text("3"), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "key and mouse subscriptions receive window-level events" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (log, emit) = @ui.create_state(
      "",
      update=fn(
        log : String,
        msg : String,
        _emit : @cmd.Emit[String],
      ) -> (String, @cmd.Cmd) {
        (log + msg + "|", @cmd.none)
      },
      subscriptions=fn(_log : String, emit : @cmd.Emit[String]) -> @sub.Sub {
        let keys : @cmd.Emit[@common.Keyboard] = @cmd.Emit(fn(
          k : @common.Keyboard,
        ) -> @cmd.Cmd {
          emit("k:" + k.key())
        })
        let mos : @cmd.Emit[@common.Mouse] = @cmd.Emit(fn(
          m : @common.Mouse,
        ) -> @cmd.Cmd {
          emit("m:" + m.client_pos().x.to_int().to_string())
        })
        @sub.batch([
          @sub.on_key_down(keys),
          @sub.on_key_up(keys),
          @sub.on_mouse_move(mos),
        ])
      },
    )
    log.view(fn(v : String) -> @html.Html {
      @html.div([@html.span(id="log", v)])
    })
  })
  let s = app.mount_headless(width=200, height=80)
  inspect(@ui.active_subscriptions(), content="3")
  let _ = s.key("a", "KeyA", 0)
  inspect(s.has_text("k:a|"), content="true")
  let _ = s.key_up("a", "KeyA", 0)
  inspect(s.has_text("k:a|k:a|"), content="true")
  let _ = s.mouse_move(12.0, 34.0)
  inspect(s.has_text("m:12|"), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "animation frame, resize, visibility and scroll subscriptions" {
  @ui.reset_runtime()
  let app = @ui.new(fn() {
    let (model, emit) = @ui.create_state(
      "",
      update=fn(
        model : String,
        msg : String,
        _emit : @cmd.Emit[String],
      ) -> (String, @cmd.Cmd) {
        (model + msg + "|", @cmd.none)
      },
      subscriptions=fn(_m : String, emit : @cmd.Emit[String]) -> @sub.Sub {
        @sub.batch([
          @sub.on_animation_frame(
            @cmd.Emit(fn(_t : Double) -> @cmd.Cmd { emit("f") }),
          ),
          @sub.on_resize(
            @cmd.Emit(fn(vp : @common.Viewport) -> @cmd.Cmd {
              emit("r:" + vp.width.to_int().to_string())
            }),
          ),
          @sub.on_visibility_change(
            @cmd.Emit(fn(h : Bool) -> @cmd.Cmd {
              emit(if h { "h" } else { "v" })
            }),
          ),
          @sub.on_scroll(
            @cmd.Emit(fn(s : @common.Scroll) -> @cmd.Cmd {
              emit("s:" + s.offset_pos().y.to_int().to_string())
            }),
          ),
        ])
      },
    )
    model.view(fn(v : String) -> @html.Html {
      @html.div([@html.span(id="m", v)])
    })
  })
  let s = app.mount_headless(width=100, height=50)
  inspect(@ui.active_subscriptions(), content="4")
  s.tick(16)
  inspect(s.has_text("f|"), content="true")
  s.resize(300, 150)
  inspect(s.has_text("r:300|"), content="true")
  s.set_hidden(true)
  inspect(s.has_text("h|"), content="true")
  s.set_hidden(false)
  inspect(s.has_text("v|"), content="true")
  let _ = s.wheel(50.0, 20.0, 0.0, 12.0)
  inspect(s.has_text("s:12|"), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "custom_sub loads, updates taggers and unloads" {
  @ui.reset_runtime()
  let loaded : Ref[Int32] = Ref(0)
  let unloaded : Ref[Int32] = Ref(0)
  let tagged : Ref[Int32] = Ref(-1)
  let app = @ui.new(fn() {
    let (n, emit) = @ui.create_state(
      0,
      update=fn(
        n : Int32,
        msg : Int32,
        _emit : @cmd.Emit[Int32],
      ) -> (Int32, @cmd.Cmd) {
        (n + msg, @cmd.none)
      },
      subscriptions=fn(n : Int32, _emit : @cmd.Emit[Int32]) -> @sub.Sub {
        if n < 2 {
          @sub.custom_sub(
            "custom_ticker",
            @sub.Local,
            SubPayload(n),
            @sub.SubLoader(fn(payload : Error, _sched) -> @sub.RunningSub? {
              match payload {
                SubPayload(v) => {
                  loaded.val = v + 1
                  Some({
                    unload: fn(_s) { unloaded.val = unloaded.val + 1 },
                    update_tagger: fn(p : Error) {
                      match p {
                        SubPayload(x) => tagged.val = x
                        _ => ()
                      }
                    },
                  })
                }
                _ => None
              }
            }),
          )
        } else {
          @sub.none
        }
      },
    )
    n.view(fn(v : Int32) -> @html.Html {
      @html.div([
        @html.button(id="inc", on_click=emit(1), "+"),
        @html.span(v.to_string()),
      ])
    })
  })
  let s = app.mount_headless(width=100, height=60)
  inspect(loaded.val, content="1")
  let (x, y, w, h) = s.bounds("inc").unwrap()
  let _ = s.click(x + w / 2.0, y + h / 2.0)
  inspect(tagged.val, content="1")
  let _ = s.click(x + w / 2.0, y + h / 2.0)
  inspect(unloaded.val, content="1")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "hover, active, focus and disabled flags drive style overlays" {
  @ui.reset_runtime()
  let clicks : Ref[Int32] = Ref(0)
  let dis_clicks : Ref[Int32] = Ref(0)
  let app = @ui.new(fn() {
    let (n, _emit) = @ui.create_pure_state(0, update=fn(
      n : Int32,
      msg : Int32,
    ) -> Int32 {
      n + msg
    })
    n.view(fn(_v : Int32) -> @html.Html {
      let base = @style.Style::new()
        .padding(@style.Edge::xy(10.0, 6.0))
        .bg(@style.Color::rgb(10, 10, 10))
        .hover(@style.Style::new().bg(@style.Color::rgb(20, 20, 20)))
        .active(@style.Style::new().bg(@style.Color::rgb(30, 30, 30)))
      @html.div(id="root", style=@style.Style::new().flex_col(), [
        @html.button(
          id="btn",
          style=base,
          on_click=@cmd.custom_cmd(fn(_s) { clicks.val += 1 }),
          "Btn",
        ),
        @html.button(
          id="fbtn",
          style=@style.Style::new()
            .padding(@style.Edge::xy(10.0, 6.0))
            .bg(@style.Color::rgb(11, 11, 11))
            .focus(@style.Style::new().bg(@style.Color::rgb(40, 40, 40))),
          "F",
        ),
        @html.button(
          id="dis",
          style=@style.Style::new().disabled(
            @style.Style::new().bg(@style.Color::rgb(99, 0, 0)),
          ),
          disabled=true,
          on_click=@cmd.custom_cmd(fn(_s) { dis_clicks.val += 1 }),
          "Dis",
        ),
      ])
    })
  })
  let s = app.mount_headless(width=200, height=140)
  let bg = fn(id : String) -> @style.Color {
    match s.style_of(id).unwrap().bg_paint {
      @style.Solid(c) => c
      _ => @style.Color::transparent()
    }
  }
  inspect(bg("btn") == @style.Color::rgb(10, 10, 10), content="true")
  let (x, y, w, h) = s.bounds("btn").unwrap()
  let cx = x + w / 2.0
  let cy = y + h / 2.0
  // hover overlay
  let _ = s.mouse_move(cx, cy)
  inspect(s.hovered().unwrap(), content="btn")
  inspect(bg("btn") == @style.Color::rgb(20, 20, 20), content="true")
  // active overlay while pressed
  let _ = s.press(cx, cy)
  inspect(s.active().unwrap(), content="btn")
  inspect(s.state_flags("btn").unwrap().active, content="true")
  inspect(bg("btn") == @style.Color::rgb(30, 30, 30), content="true")
  // release: click fires, active clears, focus moves to the button
  let _ = s.release(cx, cy)
  inspect(clicks.val, content="1")
  inspect(s.focused().unwrap(), content="btn")
  let f = s.state_flags("btn").unwrap()
  inspect(f.focus, content="true")
  inspect(f.active, content="false")
  inspect(f.hover, content="true")
  inspect(bg("btn") == @style.Color::rgb(20, 20, 20), content="true")
  // clicking the focus-styled button applies its focus overlay
  let (fx, fy, fw, fh) = s.bounds("fbtn").unwrap()
  let _ = s.click(fx + fw / 2.0, fy + fh / 2.0)
  inspect(s.focused().unwrap(), content="fbtn")
  inspect(s.state_flags("fbtn").unwrap().focus, content="true")
  inspect(bg("fbtn") == @style.Color::rgb(40, 40, 40), content="true")
  inspect(s.state_flags("btn").unwrap().focus, content="false")
  // moving away clears hover but keeps focus
  let _ = s.mouse_move(180.0, 137.0)
  inspect(s.hovered() != Some("fbtn"), content="true")
  inspect(s.state_flags("fbtn").unwrap().hover, content="false")
  inspect(s.state_flags("fbtn").unwrap().focus, content="true")
  inspect(bg("fbtn") == @style.Color::rgb(40, 40, 40), content="true")
  // disabled buttons ignore clicks and apply the disabled overlay
  let (dx, dy, dw, dh) = s.bounds("dis").unwrap()
  inspect(s.click(dx + dw / 2.0, dy + dh / 2.0), content="false")
  inspect(dis_clicks.val, content="0")
  inspect(s.state_flags("dis").unwrap().disabled, content="true")
  inspect(bg("dis") == @style.Color::rgb(99, 0, 0), content="true")
  s.free()
  @ui.reset_runtime()
  @kit.text_sync()
}

///|
test "narrow block wraps long text and grows its box height" {
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="box",
        style=@style.Style::new().width(110.0).font_size(12.0).line_height(1.0),
        [@html.text("alpha beta gamma delta epsilon zeta eta theta iota kappa")],
      ),
    )
  })
  let s = app.mount_headless(width=320, height=240)
  let (x, y, w, h) = s.bounds("box").unwrap()
  inspect(x, content="0")
  inspect(w, content="110")
  assert_true(h > 24.0)
  inspect(
    s.has_text("alpha beta gamma delta epsilon zeta eta theta iota kappa"),
    content="true",
  )
  // the text leaf is wrapped inside the box: its height equals the box height
  s.free()
}

///|
test "preformatted text keeps explicit newlines when painting" {
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="pre",
        style=@style.Style::new()
          .font_size(12.0)
          .line_height(1.0)
          .white_space(@style.Pre),
        [@html.text("line one\nline two\nline three")],
      ),
    )
  })
  let s = app.mount_headless(width=320, height=240)
  let (_, _, _, h) = s.bounds("pre").unwrap()
  assert_true(h >= 36.0)
  s.free()
}

///|
fn session_pixel_bgr(
  s : @ui.Session,
  x : Int32,
  y : Int32,
) -> (Int32, Int32, Int32) {
  let px = s.pixels().unwrap()
  let w = s.width()
  let o = (y * w + x) * 4
  (px[o].to_int(), px[o + 1].to_int(), px[o + 2].to_int())
}

///|
test "transition interpolates background color over the virtual clock" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let (on, emit) = @ui.create_pure_state(false, update=fn(
    b : Bool,
    msg : Bool,
  ) -> Bool {
    msg
  })
  let app = @ui.new(fn() {
    on.view(fn(active : Bool) -> @html.Html {
      let col = if active {
        @style.Color::rgb(200, 0, 0)
      } else {
        @style.Color::rgb(0, 0, 200)
      }
      @html.div(id="root", style=@style.Style::new().flex_col(), [
        @html.button(id="go", on_click=emit(true), "go"),
        @html.div(
          id="box",
          style=@style.Style::new()
            .width(100.0)
            .height(60.0)
            .bg(col)
            .transition([
              @style.Transition::new(
                "background-color",
                200,
                easing=@style.Linear,
              ),
            ]),
          empty_kids,
        ),
      ])
    })
  })
  let s = app.mount_headless(width=240, height=160)
  let (bx, by, bw, bh) = s.bounds("go").unwrap()
  let _ = s.click(bx + bw / 2.0, by + bh / 2.0)
  // right after the click the transition starts from the old (blue) style
  inspect(session_pixel_bgr(s, 50, 60).to_string(), content="(200, 0, 0)")
  inspect(s.has_active_animations(), content="true")
  s.tick(100)
  inspect(session_pixel_bgr(s, 50, 60).to_string(), content="(100, 0, 100)")
  inspect(s.has_active_animations(), content="true")
  s.tick(100)
  inspect(session_pixel_bgr(s, 50, 60).to_string(), content="(0, 0, 200)")
  inspect(s.has_active_animations(), content="false")
  s.free()
  @kit.text_sync()
}

///|
test "keyframe animation samples frames on the virtual clock and applies fill" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let kf = @style.Keyframes::new("pulse", [
    (0.0, @style.Style::new().bg(@style.Color::rgb(0, 0, 0))),
    (1.0, @style.Style::new().bg(@style.Color::rgb(200, 0, 0))),
  ])
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="k",
        style=@style.Style::new()
          .width(80.0)
          .height(40.0)
          .animation(@style.Animation::new(kf, 200, easing=@style.Linear)),
        empty_kids,
      ),
    )
  })
  let s = app.mount_headless(width=200, height=120)
  inspect(session_pixel_bgr(s, 20, 20).to_string(), content="(0, 0, 0)")
  inspect(s.has_active_animations(), content="true")
  s.tick(100)
  inspect(session_pixel_bgr(s, 20, 20).to_string(), content="(0, 0, 100)")
  s.tick(100)
  // no fill: after completion the element falls back to its base style (theme bg)
  inspect(session_pixel_bgr(s, 20, 20).to_string(), content="(46, 30, 30)")
  inspect(s.has_active_animations(), content="false")
  s.free()
  @kit.text_sync()
}

///|
test "keyframe animation with forwards fill keeps its final frame" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let kf = @style.Keyframes::new("fill", [
    (0.0, @style.Style::new().bg(@style.Color::rgb(0, 0, 0))),
    (1.0, @style.Style::new().bg(@style.Color::rgb(200, 0, 0))),
  ])
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="k",
        style=@style.Style::new()
          .width(80.0)
          .height(40.0)
          .animation(
            @style.Animation::new(kf, 200, easing=@style.Linear).with_fill(
              @style.Forwards,
            ),
          ),
        empty_kids,
      ),
    )
  })
  let s = app.mount_headless(width=200, height=120)
  s.tick(300)
  inspect(session_pixel_bgr(s, 20, 20).to_string(), content="(0, 0, 200)")
  inspect(s.has_active_animations(), content="false")
  s.free()
  @kit.text_sync()
}

///|
test "z_index controls paint order between overlapping elements" {
  @ui.reset_runtime()
  let kids : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="stage",
        style=@style.Style::new().width(80.0).height(60.0),
        [
          @html.div(
            id="a",
            style=@style.Style::new()
              .absolute()
              .left(0.0)
              .top(0.0)
              .width(40.0)
              .height(40.0)
              .bg(@style.Color::rgb(200, 0, 0))
              .z_index(5),
            kids,
          ),
          @html.div(
            id="b",
            style=@style.Style::new()
              .absolute()
              .left(0.0)
              .top(0.0)
              .width(40.0)
              .height(40.0)
              .bg(@style.Color::rgb(0, 0, 200))
              .z_index(1),
            kids,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=120, height=120)
  // "a" has the larger z-index although it comes first in DOM order
  inspect(session_pixel_bgr(s, 10, 10).to_string(), content="(0, 0, 200)")
  s.free()
  @kit.text_sync()
}

///|
test "linear gradient paints from the first stop to the last stop" {
  @ui.reset_runtime()
  let kids : Array[@html.Html] = []
  let grad = @style.LinearGradient(90.0, [
    { offset: 0.0, color: @style.Color::rgb(255, 0, 0), },
    { offset: 1.0, color: @style.Color::rgb(0, 0, 255), },
  ])
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="g",
        style=@style.Style::new().width(100.0).height(20.0).bg_paint(grad),
        kids,
      ),
    )
  })
  let s = app.mount_headless(width=120, height=60)
  let left = session_pixel_bgr(s, 3, 10)
  let right = session_pixel_bgr(s, 96, 10)
  // BGR tuples
  assert_true(left.0 < 40 && left.2 > 200)
  assert_true(right.0 > 200 && right.2 < 40)
  s.free()
  @kit.text_sync()
}

///|
test "element opacity blends its background over the theme" {
  @ui.reset_runtime()
  let kids : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="o",
        style=@style.Style::new()
          .width(40.0)
          .height(40.0)
          .bg(@style.Color::rgb(255, 255, 255))
          .opacity(0.5),
        kids,
      ),
    )
  })
  let s = app.mount_headless(width=80, height=80)
  let (b, g, r) = session_pixel_bgr(s, 20, 20)
  // 50% white over theme bg (30,30,46) -> (142,142,150) with rounding
  assert_true(r >= 138 && r <= 146)
  assert_true(g >= 138 && g <= 146)
  assert_true(b >= 146 && b <= 154)
  s.free()
  @kit.text_sync()
}

///|
test "overflow hidden clips overflowing children to the parent box" {
  @ui.reset_runtime()
  let kids : Array[@html.Html] = []
  let app = @ui.new(fn() {
    @ui.Val::constant(
      @html.div(
        id="clip",
        style=@style.Style::new()
          .width(40.0)
          .height(40.0)
          .overflow_xy(@style.Hidden, @style.Hidden),
        [
          @html.div(
            id="child",
            style=@style.Style::new()
              .absolute()
              .left(20.0)
              .top(20.0)
              .width(40.0)
              .height(40.0)
              .bg(@style.Color::rgb(200, 0, 0)),
            kids,
          ),
        ],
      ),
    )
  })
  let s = app.mount_headless(width=100, height=100)
  inspect(session_pixel_bgr(s, 30, 30).to_string(), content="(0, 0, 200)")
  inspect(session_pixel_bgr(s, 50, 50).to_string(), content="(46, 30, 30)")
  s.free()
  @kit.text_sync()
}

///|
test "non-transitioned properties keep target values at t=0 and during transition delay" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let (on, emit) = @ui.create_pure_state(false, update=fn(
    _b : Bool,
    msg : Bool,
  ) -> Bool {
    msg
  })
  let app = @ui.new(fn() {
    on.view(fn(active : Bool) -> @html.Html {
      let bg = if active {
        @style.Color::rgb(180, 120, 40)
      } else {
        @style.Color::rgb(0, 180, 0)
      }
      let fg = if active {
        @style.Color::rgb(255, 255, 255)
      } else {
        @style.Color::rgb(0, 0, 0)
      }
      @html.div(
        id="box",
        style=@style.Style::new()
          .width(100.0)
          .height(100.0)
          .bg(bg)
          .color(fg)
          .transition([
            @style.Transition::new(
              "color",
              200,
              easing=@style.Linear,
              delay_ms=100,
            ),
          ]),
        on_click=emit(!active),
        empty_kids,
      )
    })
  })
  let s = app.mount_headless(width=100, height=100)
  assert_true(session_pixel_bgr(s, 20, 20) == (0, 180, 0))
  assert_true(s.click(50.0, 50.0))
  s.tick(0)
  assert_true(session_pixel_bgr(s, 20, 20) == (40, 120, 180))
  s.tick(50)
  assert_true(session_pixel_bgr(s, 20, 20) == (40, 120, 180))
  s.tick(100)
  assert_true(session_pixel_bgr(s, 20, 20) == (40, 120, 180))
  s.free()
  @kit.text_sync()
}

///|
test "multiple changed transition properties animate independently with their own durations" {
  @ui.reset_runtime()
  let empty_kids : Array[@html.Html] = []
  let (on, emit) = @ui.create_pure_state(false, update=fn(
    _b : Bool,
    msg : Bool,
  ) -> Bool {
    msg
  })
  let app = @ui.new(fn() {
    on.view(fn(active : Bool) -> @html.Html {
      let bg = if active {
        @style.Color::rgb(200, 0, 0)
      } else {
        @style.Color::rgb(0, 0, 200)
      }
      let sh = @style.Shadow::new(
        x=if active { 40.0 } else { 0.0 },
        y=0.0,
        blur=0.0,
        spread=0.0,
        color=@style.Color::rgba(0, 0, 0, 0.5),
      )
      let fg = if active {
        @style.Color::rgb(255, 255, 255)
      } else {
        @style.Color::rgb(0, 0, 0)
      }
      @html.div(
        id="box",
        style=@style.Style::new()
          .width(100.0)
          .height(100.0)
          .bg(bg)
          .color(fg)
          .shadow(sh)
          .transition([
            @style.Transition::new(
              "background-color",
              200,
              easing=@style.Linear,
            ),
            @style.Transition::new("box-shadow", 400, easing=@style.Linear),
            @style.Transition::new("color, font-style", 100, easing=@style.Linear),
          ]),
        on_click=emit(!active),
        empty_kids,
      )
    })
  })
  let s = app.mount_headless(width=120, height=120)
  assert_true(s.click(50.0, 50.0))
  s.tick(50)
  match s.style_of("box") {
    Some(cs) => assert_true(cs.color.r > 115 && cs.color.r < 140)
    None => fail("box must be mounted at 50ms")
  }
  s.tick(50)
  match s.style_of("box") {
    Some(cs) => {
      match cs.bg_paint {
        @style.Solid(c) => assert_true(c.r > 90 && c.r < 110)
        _ => fail("expected solid bg_paint")
      }
      assert_true(cs.shadow.length() == 1)
      assert_true((cs.shadow[0].x - 10.0).abs() < 0.5)
    }
    None => fail("box must be mounted")
  }
  s.tick(150)
  match s.style_of("box") {
    Some(cs) => {
      match cs.bg_paint {
        @style.Solid(c) => assert_true(c.r == 200 && c.b == 0)
        _ => fail("expected solid bg_paint after 250ms")
      }
      assert_true((cs.shadow[0].x - 25.0).abs() < 0.5)
    }
    None => fail("box must be mounted")
  }
  assert_true(s.has_active_animations())
  s.tick(200)
  match s.style_of("box") {
    Some(cs) => assert_true((cs.shadow[0].x - 40.0).abs() < 0.001)
    None => fail("box must be mounted")
  }
  assert_true(!s.has_active_animations())
  s.free()
  @kit.text_sync()
}
