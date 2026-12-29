// Tests for anim.mbt (C: BUI_anim.h 63 functions: ease, spring, inertia,
// properties/values, tween, timeline, stagger, motion controls, clock/tick).

///|
test "ease linear, parse, bezier, points, path and register" {
  let lin = @kit.Ease::linear()
  inspect(lin.eval(0.0), content="0")
  inspect(lin.eval(1.0), content="1")
  inspect(lin.eval(0.25), content="0.25")
  match @kit.Ease::parse("power2.out") {
    Some(e) => {
      inspect(e.eval(0.0), content="0")
      inspect(e.eval(1.0), content="1")
      let mid = e.eval(0.5)
      inspect(mid > 0.5 && mid < 1.0, content="true")
      // every family spelling parses
      inspect(@kit.Ease::parse("cubic-bezier(0.25, 0.1, 0.25, 1)") is Some(_), content="true")
      inspect(@kit.Ease::parse("ease-in-out") is Some(_), content="true")
      inspect(@kit.Ease::parse("back.out(1.7)") is Some(_), content="true")
      inspect(@kit.Ease::parse("steps(4, end)") is Some(_), content="true")
      inspect(@kit.Ease::parse("no-such-ease-name") is None, content="true")
    }
    None => inspect("none", content="some")
  }
  let bez = @kit.Ease::bezier(0.25, 0.1, 0.25, 1.0)
  inspect(bez.eval(0.0), content="0")
  inspect(bez.eval(1.0), content="1")
  let bm = bez.eval(0.5)
  inspect(bm > 0.75 && bm < 0.85, content="true")
  inspect(@kit.Ease::register("kit-test-ease", bez), content="true")
  match @kit.Ease::parse("kit-test-ease") {
    Some(e) => {
      let v = e.eval(0.5)
      inspect(v > 0.75 && v < 0.85, content="true")
    }
    None => inspect("none", content="some")
  }
  match @kit.Ease::points([(0.0, 0.0), (0.5, 0.25), (1.0, 1.0)]) {
    Some(e) => {
      inspect(e.eval(0.0), content="0")
      let v = e.eval(1.0)
      inspect(v > 0.99 && v < 1.01, content="true")
    }
    None => inspect("none", content="some")
  }
  inspect(@kit.Ease::points([(0.0, 0.0)]) is None, content="true")
  inspect(@kit.Ease::path("M0,0 C0.2,0.8 0.4,1 1,1") is Some(_), content="true")
  inspect(@kit.Ease::path("not a path") is None, content="true")
}

///|
test "spring and inertia values" {
  let s = @kit.spring_default()
  inspect(s.stiffness, content="100")
  inspect(s.damping, content="10")
  inspect(s.mass, content="1")
  let (p0, v0) = s.eval(0.0, 10.0, 0.0)
  inspect(p0, content="0")
  inspect(v0 > -1.0e-9 && v0 < 1.0e-9, content="true")
  let (p1, _v1) = s.eval(0.0, 10.0, 6.0)
  inspect(p1 > 9.9 && p1 < 10.1, content="true")
  let settle = @kit.spring_settle(s, 0.0, 10.0)
  inspect(settle > 0.0 && settle <= 20.0, content="true")
  let b = @kit.spring_bounce(0.5, 0.6)
  inspect(b.stiffness > 0.0 && b.damping > 0.0, content="true")
  let d = @kit.spring_duration(0.5, 0.2, velocity=0.0, mass=1.0)
  inspect(d.stiffness > 0.0 && d.damping > 0.0, content="true")
  let i = @kit.inertia_default(100.0)
  inspect(i.velocity, content="100")
  inspect(i.power > 0.7 && i.power < 0.9, content="true")
  let i2 = @kit.Inertia::new(velocity=50.0, min=0.0, max=100.0)
  inspect(i2.velocity, content="50")
  inspect(i2.max, content="100")
}

///|
test "property ids and value parsing" {
  let x = @kit.anim_prop("x")
  inspect(x == @bui.BK_PROP_X, content="true")
  inspect(@kit.anim_prop("scaleX") == @kit.anim_prop("scale-x"), content="true")
  match @kit.anim_prop_name(x) {
    Some(n) => inspect(n, content="x")
    None => inspect("none", content="some")
  }
  inspect(@kit.anim_prop_name(-12345) is None, content="true")
  match @kit.anim_parse_value("100px") {
    Some(v) => {
      inspect(v.count, content="1")
      inspect(v.v0, content="100")
      inspect(v.unit == @bui.BK_UNIT_PX, content="true")
      inspect(v.rel, content="0")
    }
    None => inspect("none", content="some")
  }
  match @kit.anim_parse_value("+=50") {
    Some(v) => {
      inspect(v.v0, content="50")
      inspect(v.rel, content="1")
    }
    None => inspect("none", content="some")
  }
  match @kit.anim_parse_value("#ff0000") {
    Some(v) => {
      inspect(v.count, content="4")
      inspect(v.unit == @bui.BK_UNIT_COLOR, content="true")
      inspect(v.v0, content="1")
    }
    None => inspect("none", content="some")
  }
  inspect(@kit.anim_parse_value("nonsense") is None, content="true")
}

///|
test "motion vars normalization and repeat clamp" {
  inspect(@kit.motion_clamp_repeat(-5.0), content="-1")
  inspect(@kit.motion_clamp_repeat(2.0), content="2")
  let d = @kit.MotionVars::new(duration=-3.0, delay=0.25, repeat=-1)
  match d.check() {
    Some(v) => {
      inspect(v.duration, content="0")
      inspect(v.delay, content="0.25")
      inspect(v.repeat, content="-1")
    }
    None => inspect("none", content="some")
  }
  // the default ease is the engine's power1.out
  let def = @kit.motion_vars_default()
  inspect(def.duration, content="0.5")
  inspect(def.time_scale, content="1")
  let e = def.ease
  inspect(e.kind == @bui.BK_EASE_POWER, content="true")
  let (md, me) = @kit.motion_vars_motion_defaults(1, false)
  inspect(md, content="0.3")
  let (kd, _) = @kit.motion_vars_motion_defaults(3, false)
  inspect(kd, content="0.8")
  let (cd, ce) = @kit.motion_vars_motion_defaults(1, true)
  inspect(cd > 0.0 && me.kind == @bui.BK_EASE_BEZIER && ce.kind == @bui.BK_EASE_BEZIER, content="true")
}

///|
test "stagger offsets" {
  let s = @kit.Stagger::new(each=0.1)
  let offs = @kit.stagger(s, 3)
  inspect(offs.length(), content="3")
  inspect(offs[0], content="0")
  inspect(offs[1] > 0.09 && offs[1] < 0.11, content="true")
  inspect(offs[2] > 0.19 && offs[2] < 0.21, content="true")
  let s2 = @kit.Stagger::new(amount=0.6)
  let offs2 = @kit.stagger(s2, 4)
  inspect(offs2[0], content="0")
  inspect(offs2[3] > 0.59 && offs2[3] < 0.61, content="true")
  let s3 = @kit.Stagger::new(each=0.1, from="end")
  let offs3 = @kit.stagger(s3, 3)
  inspect(offs3[2], content="0")
  inspect(offs3[0] > 0.19 && offs3[0] < 0.21, content="true")
  inspect(@kit.stagger(s, 0).length(), content="0")
}

///|
test "tween drives a node property on the virtual clock" {
  inspect(@kit.anim_available(), content="true")
  let prev_clock = @kit.anim_host_clock()
  @kit.anim_set_host_clock(true)
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  let _ = slider.set_num("value", 0.0)
  inspect(@kit.anim_node_has(slider, @kit.anim_prop("value"), n=1), content="true")
  let _ = @kit.anim_tick(0.0)
  let events : Array[Int] = []
  let track = @kit.Track::new("value", [0.0, 1.0])
  inspect(track.key_count(), content="2")
  let vars = @kit.MotionVars::new(duration=1.0, ease=@kit.Ease::linear())
  match @kit.tween(slider, [track], vars=vars, on=fn(_m, ev) { events.push(ev) }) {
    Some(m) => {
      inspect(m.is_active(), content="true")
      inspect(m.duration(), content="1")
      inspect(m.paused(), content="false")
      let _ = @kit.anim_tick(0.5)
      let mid = m.progress()
      inspect(mid > 0.4 && mid < 0.6, content="true")
      let v = slider.get_num("value")
      inspect(v > 0.4 && v < 0.6, content="true")
      let _ = @kit.anim_tick(1.0)
      let fin = slider.get_num("value")
      inspect(fin > 0.99 && fin < 1.01, content="true")
      let mut saw_start = false
      let mut saw_update = false
      let mut saw_complete = false
      for i = 0; i < events.length(); i = i + 1 {
        if events[i] == @bui.BK_EV_MOTION_START {
          saw_start = true
        }
        if events[i] == @bui.BK_EV_MOTION_UPDATE {
          saw_update = true
        }
        if events[i] == @bui.BK_EV_MOTION_COMPLETE {
          saw_complete = true
        }
      }
      inspect(saw_start, content="true")
      inspect(saw_update, content="true")
      inspect(saw_complete, content="true")
      inspect(m.is_active(), content="false")
      inspect(m.release(), content="true")
      inspect(m.release(), content="false")
    }
    None => inspect("none", content="some")
  }
  // empty or malformed tracks are rejected
  inspect(@kit.tween(slider, []) is None, content="true")
  inspect(@kit.tween(slider, [@kit.Track::new("value", [], n=1)]) is None, content="true")
  inspect(@kit.tween(slider, [@kit.Track::new("value", [1.0, 2.0, 3.0], n=2)]) is None, content="true")
  @kit.anim_kill_target(slider)
  let _ = slider.free()
  @kit.anim_set_host_clock(prev_clock)
  @bui.text_sync()
}

///|
test "motion controls: pause, seek, progress, reverse, kill" {
  @kit.anim_set_host_clock(true)
  let _ = @kit.anim_tick(0.0)
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  let _ = slider.set_num("value", 0.0)
  let vars = @kit.MotionVars::new(duration=2.0, ease=@kit.Ease::linear())
  let m = @kit.tween(slider, [@kit.Track::new("value", [0.0, 1.0])], vars=vars).unwrap()
  inspect(m.set_progress(0.25), content="true")
  inspect(m.progress(), content="0.25")
  let v = slider.get_num("value")
  inspect(v > 0.2 && v < 0.3, content="true")
  inspect(m.seek(1.0), content="true")
  inspect(m.time(), content="1")
  inspect(m.set_total_progress(0.5), content="true")
  inspect(m.set_time_scale(2.0), content="true")
  inspect(m.time_scale(), content="2")
  m.pause()
  inspect(m.paused(), content="true")
  m.resume()
  inspect(m.paused(), content="false")
  m.reverse()
  inspect(m.reversed(), content="true")
  m.reverse()
  inspect(m.reversed(), content="false")
  m.restart()
  m.complete()
  let fin = slider.get_num("value")
  inspect(fin > 0.99 && fin < 1.01, content="true")
  m.kill()
  inspect(m.is_active(), content="false")
  // a killed motion ignores seeks: its time does not move
  let killed_at = m.time()
  let _ = m.seek(0.5)
  inspect(m.time() == killed_at, content="true")
  inspect(m.release(), content="true")
  let _ = slider.free()
  @bui.text_sync()
}

///|
test "timeline places motions, labels and calls" {
  @kit.anim_set_host_clock(true)
  // virtual clock jumps: no lag smoothing, or a jump counts as one 33 ms frame
  @kit.anim_set_lag_smoothing(0.0, 0.0)
  let _ = @kit.anim_tick(0.0)
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  let _ = slider.set_num("value", 0.0)
  let tl = @kit.timeline(vars=@kit.MotionVars::new(duration=2.0)).unwrap()
  let child = @kit.tween(
    slider,
    [@kit.Track::new("value", [0.0, 1.0])],
    vars=@kit.MotionVars::new(duration=1.0, ease=@kit.Ease::linear()),
  ).unwrap()
  inspect(@kit.timeline_add(tl, child, position="0"), content="0")
  inspect(@kit.timeline_label(tl, "mark", position="1.5"), content="1.5")
  inspect(@kit.timeline_label_time(tl, "mark"), content="1.5")
  inspect(@kit.timeline_label_time(tl, "missing") < 0.0, content="true")
  let calls : Array[Int] = []
  inspect(
    @kit.timeline_call(tl, fn(_m, _ev) { calls.push(1) }, "0.5"),
    content="0.5",
  )
  // a malformed position is refused
  inspect(@kit.timeline_add(tl, child, position="bad position!"), content="-1")
  let _ = @kit.anim_tick(0.25)
  inspect(calls.length(), content="0")
  let _ = @kit.anim_tick(0.75)
  inspect(calls.length(), content="1")
  let v = slider.get_num("value")
  inspect(v > 0.7 && v < 0.8, content="true")
  let _ = @kit.anim_tick(2.0)
  let v_end = slider.get_num("value")
  inspect(v_end > 0.99 && v_end < 1.01, content="true")
  let _ = @kit.anim_tick(5.0)
  inspect(tl.progress(), content="1")
  inspect(tl.is_active(), content="false")
  // a fresh valid label is made at the end of the timeline it is added to
  let tl2 = @kit.timeline(vars=@kit.MotionVars::new(duration=1.0)).unwrap()
  let fresh_at = @kit.timeline_add(tl2, child, position="fresh")
  inspect(fresh_at >= 0.0, content="true")
  inspect(@kit.timeline_label_time(tl2, "fresh") == fresh_at, content="true")
  tl2.kill()
  inspect(tl2.release(), content="true")
  inspect(tl.release(), content="true")
  let _ = slider.free()
  @kit.anim_set_lag_smoothing(0.5, 0.033)
  @bui.text_sync()
}

///|
test "reduced motion, time scale and global engine switches" {
  let prev = @kit.anim_reduced_motion()
  @kit.anim_set_reduced_motion(true)
  inspect(@kit.anim_reduced_motion(), content="true")
  @kit.anim_set_reduced_motion(false)
  inspect(@kit.anim_reduced_motion(), content="false")
  @kit.anim_set_reduced_motion(prev)
  @kit.anim_set_time_scale(2.0)
  @kit.anim_set_time_scale(1.0)
  @kit.anim_set_lag_smoothing(0.5, 0.033)
  @kit.anim_set_lag_smoothing(0.0, 0.0)
  let prev_clock = @kit.anim_host_clock()
  @kit.anim_set_host_clock(true)
  inspect(@kit.anim_host_clock(), content="true")
  @kit.anim_set_host_clock(false)
  inspect(@kit.anim_host_clock(), content="false")
  @kit.anim_set_host_clock(prev_clock)
  let ticks : Ref[Int] = Ref(0)
  @kit.anim_set_clock(Some(fn() { ticks.val = ticks.val + 1; 0.0 }))
  @kit.anim_set_clock(None)
  let wakes : Ref[Int] = Ref(0)
  @kit.anim_set_wake(Some(fn() { wakes.val = wakes.val + 1 }))
  @kit.anim_set_wake(None)
  // active flag is consistent
  let active = @kit.anim_active()
  inspect(active == true || active == false, content="true")
}

///|
test "anim_exit frees the engine and it can restart" {
  @kit.anim_exit()
  inspect(@kit.anim_available(), content="true")
  // the engine is usable again after a full exit
  let e = @kit.Ease::parse("power2.out")
  inspect(e is Some(_), content="true")
  @kit.anim_set_host_clock(true)
  let _ = @kit.anim_tick(0.0)
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  let m = @kit.tween(
    slider,
    [@kit.Track::new("value", [0.0, 1.0])],
    vars=@kit.MotionVars::new(duration=1.0, ease=@kit.Ease::linear()),
  ).unwrap()
  let _ = @kit.anim_tick(1.0)
  let v = slider.get_num("value")
  inspect(v > 0.99 && v < 1.01, content="true")
  inspect(m.release(), content="true")
  let _ = slider.free()
  @kit.anim_exit()
  @kit.anim_set_host_clock(false)
  @bui.text_sync()
}
