// Tests for pure MoonBit helpers in types.mbt, text.mbt, raster.mbt,
// window.mbt and custom.mbt (Rect geometry, Rgba composition, text_ellipsize,
// Raster::text_fit, CORNER_* constants, Window typed WM wrappers, CustomEvent).

///|
fn approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  let d = a - b
  (if d < 0.0 { -d } else { d }) <= eps
}

///|
test "Rect geometry contains, inset, intersect, union, offset, center" {
  let r = @kit.Rect::new(10, 20, 30, 40)
  assert_true(!r.is_empty())
  assert_true(r.contains(10.0, 20.0))
  assert_true(r.contains(39.99, 59.99))
  assert_true(!r.contains(40.0, 30.0))
  assert_true(!r.contains(30.0, 60.0))
  assert_true(!r.contains(9.99, 30.0))
  assert_true(@kit.Rect::new(0, 0, 0, 10).is_empty())
  assert_true(!@kit.Rect::new(0, 0, 0, 10).contains(0.0, 5.0))

  assert_true(r.contains_rect(@kit.Rect::new(10, 20, 30, 40)))
  assert_true(r.contains_rect(@kit.Rect::new(15, 25, 10, 10)))
  assert_true(!r.contains_rect(@kit.Rect::new(5, 25, 10, 10)))
  assert_true(!r.contains_rect(@kit.Rect::new(15, 25, 0, 10)))

  let off = r.offset(-5, 7)
  assert_true(off.x == 5 && off.y == 27 && off.w == 30 && off.h == 40)
  let loc = r.to_local()
  assert_true(loc.x == 0 && loc.y == 0 && loc.w == 30 && loc.h == 40)

  let ins = r.inset(5)
  assert_true(ins.x == 15 && ins.y == 25 && ins.w == 20 && ins.h == 30)
  let ins_xy = r.inset(4, dy=6)
  assert_true(
    ins_xy.x == 14 && ins_xy.y == 26 && ins_xy.w == 22 && ins_xy.h == 28,
  )
  let clamped = @kit.Rect::new(0, 0, 10, 10).inset(10)
  assert_true(
    clamped.x == 5 && clamped.y == 5 && clamped.w == 0 && clamped.h == 0,
  )
  assert_true(
    r.inset(-6).x == r.inflated(6).x && r.inset(-6).w == r.inflated(6).w,
  )

  let inf = @kit.Rect::new(10, 10, 20, 20).inflated(4)
  assert_true(inf.x == 6 && inf.y == 6 && inf.w == 28 && inf.h == 28)
  let inf2 = @kit.Rect::new(10, 10, 20, 20).inflated(2, dy=5)
  assert_true(inf2.x == 8 && inf2.y == 5 && inf2.w == 24 && inf2.h == 30)

  match r.intersect(@kit.Rect::new(20, 30, 30, 30)) {
    Some(ov) =>
      assert_true(ov.x == 20 && ov.y == 30 && ov.w == 20 && ov.h == 30)
    None => assert_true(false)
  }
  assert_true(r.intersect(@kit.Rect::new(40, 20, 10, 10)) is None)
  assert_true(r.intersect(@kit.Rect::new(100, 200, 10, 10)) is None)

  let u = r.union(@kit.Rect::new(0, 0, 5, 5))
  assert_true(u.x == 0 && u.y == 0 && u.w == 40 && u.h == 60)
  let u2 = @kit.Rect::new(0, 0, 0, 0).union(@kit.Rect::new(5, 6, 7, 8))
  assert_true(u2.x == 5 && u2.y == 6 && u2.w == 7 && u2.h == 8)

  let (cx, cy) = @kit.Rect::new(10, 20, 5, 9).center()
  assert_true(approx_eq(cx, 12.5, 0.0001) && approx_eq(cy, 24.5, 0.0001))
}

///|
test "Rgba with_alpha, opacity, mix, to_hex and CORNER constants" {
  let base = @kit.Rgba::new(0.2, 0.4, 0.6, 0.8)
  let a1 = base.with_alpha(0.5)
  assert_true(approx_eq(a1.a, 0.5, 0.0001) && approx_eq(a1.r, 0.2, 0.0001))
  assert_true(approx_eq(base.with_alpha(2.0).a, 1.0, 0.0001))
  assert_true(approx_eq(base.with_alpha(-1.0).a, 0.0, 0.0001))
  assert_true(approx_eq(base.opacity(0.5).a, 0.4, 0.0001))
  assert_true(approx_eq(base.opacity(5.0).a, 1.0, 0.0001))

  let other = @kit.Rgba::new(1.0, 0.0, 0.0, 1.0)
  let m0 = base.mix(other, 0.0)
  assert_true(
    approx_eq(m0.r, base.r, 0.0001) && approx_eq(m0.a, base.a, 0.0001),
  )
  let m1 = base.mix(other, 1.0)
  assert_true(approx_eq(m1.r, 1.0, 0.0001) && approx_eq(m1.a, 1.0, 0.0001))
  let m2 = base.mix(other, 2.0)
  assert_true(approx_eq(m2.r, m1.r, 0.0001))

  assert_true(@kit.Rgba::new(1.0, 0.0, 0.5, 1.0).to_hex() == "#ff0080")
  assert_true(
    @kit.Rgba::new(1.0, 0.0, 0.0, 0.5).to_hex(alpha=true) == "#ff000080",
  )
  assert_true(@kit.Rgba::new(1.5, -0.2, 0.0, 2.0).to_hex() == "#ff0000")
  let c = @kit.Rgba::new(0.33, 0.66, 0.99, 0.42)
  match @kit.Rgba::hex(c.to_hex(alpha=true)) {
    Some(back) =>
      assert_true(
        approx_eq(back.r, c.r, 0.002) &&
        approx_eq(back.g, c.g, 0.002) &&
        approx_eq(back.b, c.b, 0.002) &&
        approx_eq(back.a, c.a, 0.002),
      )
    None => assert_true(false)
  }

  assert_true(@kit.CORNER_TOP_LEFT == 1)
  assert_true(@kit.CORNER_TOP_RIGHT == 2)
  assert_true(@kit.CORNER_BOTTOM_RIGHT == 4)
  assert_true(@kit.CORNER_BOTTOM_LEFT == 8)
  assert_true(@kit.CORNER_ALL == 15)
  assert_true(
    (
      @kit.CORNER_TOP_LEFT |
      @kit.CORNER_TOP_RIGHT |
      @kit.CORNER_BOTTOM_LEFT |
      @kit.CORNER_BOTTOM_RIGHT
    ) ==
    @kit.CORNER_ALL,
  )
}

///|
fn mk_event(
  kind : @kit.CustomEventKind,
  mods : Int32,
  clicks : Int32,
) -> @kit.CustomEvent {
  {
    kind,
    x: 12.5,
    y: 30.0,
    button: 1,
    mods,
    clicks,
    wheel_x: 0.0,
    wheel_y: 0.0,
    text: "",
    keysym: "",
    touch_id: 0,
    touch_phase: 0,
    magnify: 0.0,
    rotate: 0.0,
  }
}

///|
test "CustomEvent modifier, position and double-click helpers" {
  let ev = mk_event(
    @kit.CustomEventKind::Press,
    @kit.MOD_CTRL | @kit.MOD_ALT,
    2,
  )
  let (px, py) = ev.pos()
  assert_true(approx_eq(px, 12.5, 0.001) && approx_eq(py, 30.0, 0.001))
  assert_true(ev.ctrl() && ev.alt() && !ev.shift())
  assert_true(ev.has_mod(@kit.MOD_CTRL | @kit.MOD_ALT))
  assert_true(!ev.has_mod(@kit.MOD_CTRL | @kit.MOD_SHIFT))
  assert_true(ev.is_double_click())

  assert_true(!mk_event(@kit.CustomEventKind::Release, 0, 2).is_double_click())
  assert_true(!mk_event(@kit.CustomEventKind::Press, 0, 1).is_double_click())
  assert_true(mk_event(@kit.CustomEventKind::Key, @kit.MOD_SHIFT, 1).shift())
}

///|
test "text_ellipsize ASCII, CJK, flags and tiny budgets" {
  let short = @kit.text_ellipsize("abc", 500.0, size=14.0)
  assert_true(short == "abc")
  assert_true(@kit.text_ellipsize("abc", 0.0, size=14.0) == "")
  assert_true(@kit.text_ellipsize("", 100.0, size=14.0) == "")
  assert_true(@kit.text_ellipsize("abcdef", 2.0, size=14.0) == "")

  let long_ascii = "The quick brown fox jumps over the lazy dog again and again"
  let cut_ascii = @kit.text_ellipsize(long_ascii, 140.0, size=14.0)
  assert_true(
    cut_ascii.has_suffix("...") && cut_ascii.length() < long_ascii.length(),
  )
  assert_true(@kit.text_measure(cut_ascii, size=14.0) <= 140.0)

  let long_cjk = "下载管理器高性能多线程断点续传与视频解析引擎"
  let cut_cjk = @kit.text_ellipsize(long_cjk, 90.0, size=15.0)
  assert_true(cut_cjk.has_suffix("..."))
  assert_true(@kit.text_measure(cut_cjk, size=15.0) <= 90.0)
  assert_true(cut_cjk.to_array().length() > 3)

  let bold_cut = @kit.text_ellipsize(
    long_cjk,
    90.0,
    size=15.0,
    flags=@kit.FONT_BOLD,
  )
  assert_true(
    @kit.text_measure(bold_cut, size=15.0, flags=@kit.FONT_BOLD) <= 90.0,
  )

  let ell_char = @kit.text_ellipsize(
    long_ascii,
    80.0,
    size=14.0,
    ellipsis="…",
  )
  assert_true(ell_char.has_suffix("…"))
  assert_true(@kit.text_measure(ell_char, size=14.0) <= 80.0)
  @kit.text_sync()
}

///|
test "Raster::text_fit ellipsizes and applies bold flags without family" {
  let r = @kit.Raster::new(300, 80).unwrap()
  let white = @kit.Rgba::rgb(1.0, 1.0, 1.0)
  let drawn = r.text_fit(
    "A very long download file name that should never overflow its column",
    4.0,
    30.0,
    100.0,
    14.0,
    white,
    flags=@kit.FONT_BOLD,
  )
  assert_true(drawn > 0 && drawn <= 105)
  let px = r.pixels().unwrap()
  let mut lit_inside = 0
  let mut lit_outside = 0
  for y in 0..<80 {
    for x in 0..<300 {
      let i = (y * 300 + x) * 4
      let blue = px[i].to_int()
      if blue > 40 {
        if x <= 106 {
          lit_inside = lit_inside + 1
        } else {
          lit_outside = lit_outside + 1
        }
      }
    }
  }
  assert_true(lit_inside > 0)
  assert_true(lit_outside == 0)

  // Font set explicitly by text_fit so next plain Raster::text inherits it only when intended;
  // also verify flags without family worked by comparing drawn bold vs regular width on wide budget.
  let w_bold = r.text_fit(
    "Measure Width Probe",
    4.0,
    60.0,
    280.0,
    16.0,
    white,
    flags=@kit.FONT_BOLD,
  )
  let w_reg = r.text_fit(
    "Measure Width Probe",
    4.0,
    60.0,
    280.0,
    16.0,
    white,
    flags=0,
  )
  assert_true(w_bold >= w_reg && w_bold > 0)
  assert_true(r.free())
  @kit.text_sync()
}

///|
test "Window typed WM helpers execute safely when a window can be created" {
  if @kit.window_supported() {
    let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
    let ctx = @kit.Context::new(root)
    match @kit.Window::new(ctx, "wm helpers", 320, 240) {
      Some(win) => {
        win.set_min_size(200, 150)
        win.set_max_size(1200, 900)
        win.set_topmost(true)
        win.set_topmost(false)
        win.set_opacity(0.9)
        win.set_opacity(1.0)
        ignore(win.free())
      }
      None => ()
    }
    ignore(ctx.free())
    ignore(root.free())
  }
  @kit.text_sync()
}

///|
test "RectF geometry and Rect/RectF conversions" {
  let r = @kit.RectF::new(10.5, 20.25, 30.0, 40.0)
  assert_true(!r.is_empty())
  assert_true(r.contains(10.5, 20.25) && !r.contains(40.5, 30.0))
  let off = r.offset(1.5, -0.25)
  assert_true(approx_eq(off.x, 12.0, 0.0001) && approx_eq(off.y, 20.0, 0.0001))
  let ins = r.inset(5.0)
  assert_true(
    approx_eq(ins.x, 15.5, 0.0001) &&
    approx_eq(ins.w, 20.0, 0.0001) &&
    approx_eq(ins.y, 25.25, 0.0001) &&
    approx_eq(ins.h, 30.0, 0.0001),
  )
  let clamped = r.inset(100.0)
  assert_true(
    approx_eq(clamped.w, 0.0, 0.0001) && approx_eq(clamped.x, 25.5, 0.0001),
  )
  let inf = r.inflated(2.5, dy=1.0)
  assert_true(approx_eq(inf.w, 35.0, 0.0001) && approx_eq(inf.h, 42.0, 0.0001))
  assert_true(r.intersect(@kit.RectF::new(40.5, 20.25, 5.0, 5.0)) is None)
  match r.intersect(@kit.RectF::new(20.0, 20.0, 30.0, 30.0)) {
    Some(ov) =>
      assert_true(
        approx_eq(ov.x, 20.0, 0.0001) && approx_eq(ov.w, 20.5, 0.0001),
      )
    None => assert_true(false)
  }
  let (cx, cy) = r.center()
  assert_true(approx_eq(cx, 25.5, 0.0001) && approx_eq(cy, 40.25, 0.0001))

  let ip = r.round_rect_px()
  assert_true(ip.x == 11 && ip.y == 20 && ip.w == 30 && ip.h == 40)
  let back = ip.to_float()
  assert_true(back.x == 11.0 && back.w == 30.0 && back.h == 40.0)
}
