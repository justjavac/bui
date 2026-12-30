// Regression test for `@ui.canvas` painter closure lifecycle: painters must be
// pruned once unmounted everywhere and released when sessions are freed.

///|
#derive(Eq)
priv struct CvState {
  show_extra : Bool
}

///|
priv enum CvMsg {
  ToggleCv
}

///|
test "canvas painter closures are pruned on unmount and session free" {
  reset_runtime()
  let app_a = elmish(
    model={ show_extra: true },
    view=fn(m : CvState, emit : @cmd.Emit[CvMsg]) {
      let kids : Array[@html.Html] = [
        @html.button(id="toggle-cv", on_click=emit(CvMsg::ToggleCv), "t"),
        canvas("ca-fixed", fn(_r, _x, _y, _w, _h) { () }, style=@style.Style::new().width(20.0).height(20.0)),
        canvas("shared-cv", fn(_r, _x, _y, _w, _h) { () }, style=@style.Style::new().width(20.0).height(20.0)),
      ]
      if m.show_extra {
        kids.push(canvas("ca-temp", fn(_r, _x, _y, _w, _h) { () }, style=@style.Style::new().width(20.0).height(20.0)))
      }
      @html.div(kids)
    },
    update=fn(m : CvState, _msg : CvMsg, _emit) {
      ({ show_extra: !m.show_extra }, @cmd.none)
    },
  )
  let app_b = elmish(
    model=0,
    view=fn(_n, _emit) {
      @html.div([
        canvas("cb-only", fn(_r, _x, _y, _w, _h) { () }, style=@style.Style::new().width(20.0).height(20.0)),
        canvas("shared-cv", fn(_r, _x, _y, _w, _h) { () }, style=@style.Style::new().width(20.0).height(20.0)),
      ])
    },
    update=fn(n, _msg : CvMsg, _emit) { (n, @cmd.none) },
  )

  let sa = app_a.mount_headless(width=200, height=120)
  let sb = app_b.mount_headless(width=200, height=120)
  sa.tick(16)
  sb.tick(16)
  assert_true(canvas_painter_get("ca-fixed") is Some(_))
  assert_true(canvas_painter_get("ca-temp") is Some(_))
  assert_true(canvas_painter_get("shared-cv") is Some(_))
  assert_true(canvas_painter_get("cb-only") is Some(_))

  // Remove ca-temp from session A only; ca-fixed and shared-cv stay mounted in A.
  match sa.bounds("toggle-cv") {
    Some((x, y, w, h)) => assert_true(sa.click(x + w / 2.0, y + h / 2.0))
    None => fail("toggle-cv button bounds missing")
  }
  sa.tick(16)
  assert_true(canvas_painter_get("ca-temp") is None)
  assert_true(canvas_painter_get("ca-fixed") is Some(_))
  assert_true(canvas_painter_get("shared-cv") is Some(_))

  // Freeing session B drops cb-only (B only) but keeps shared-cv (still in A).
  sb.free()
  assert_true(canvas_painter_get("cb-only") is None)
  assert_true(canvas_painter_get("shared-cv") is Some(_))
  assert_true(canvas_painter_get("ca-fixed") is Some(_))

  // Freeing the last session mounting an id finally releases its painter.
  sa.free()
  assert_true(canvas_painter_get("ca-fixed") is None)
  assert_true(canvas_painter_get("shared-cv") is None)
  reset_runtime()
  @kit.text_sync()
}
