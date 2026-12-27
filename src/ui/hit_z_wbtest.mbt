// Whitebox tests ensuring pointer hit-testing follows paint stacking order
// (sibling `z-index` order and nested stacking subtrees), not raw DOM order.

test "hit testing respects sibling and subtree z-index paint order" {
  reset_runtime()
  @kit.text_sync()
  let a_clicks : Ref[Int] = Ref(0)
  let b_clicks : Ref[Int] = Ref(0)
  let ghost_clicks : Ref[Int] = Ref(0)
  let app = new(fn() {
    let (mv, _emit) = create_pure_state(0, update=fn(n : Int, _m : Int) { n })
    mv.view(fn(_v : Int) {
    @html.div(
      style=@style.Style::new().relative().width(200.0).height(200.0),
      [
        @html.div(
          id="high-z",
          style=@style.Style::new()
            .absolute()
            .left(10.0)
            .top(10.0)
            .width(100.0)
            .height(80.0)
            .z_index(10)
            .bg(@style.Color::rgb(40, 80, 200)),
          attrs=@html.Attrs::build().on_click(fn(_ev) {
            a_clicks.val = a_clicks.val + 1
            @cmd.none
          }),
          [@html.nothing],
        ),
        @html.div(
          id="later-low-z",
          style=@style.Style::new()
            .absolute()
            .left(10.0)
            .top(10.0)
            .width(100.0)
            .height(80.0)
            .z_index(1)
            .bg(@style.Color::rgb(200, 50, 50)),
          attrs=@html.Attrs::build().on_click(fn(_ev) {
            b_clicks.val = b_clicks.val + 1
            @cmd.none
          }),
          [@html.nothing],
        ),
        @html.div(
          id="ghost-high-z",
          style=@style.Style::new()
            .absolute()
            .left(10.0)
            .top(10.0)
            .width(100.0)
            .height(80.0)
            .z_index(50)
            .bg(@style.Color::rgb(10, 200, 50))
            .pointer_events(false),
          attrs=@html.Attrs::build().on_click(fn(_ev) {
            ghost_clicks.val = ghost_clicks.val + 1
            @cmd.none
          }),
          [@html.nothing],
        ),
      ],
    )
    })
  })
  let s = app.mount_headless(width=200, height=200)
  let _ = s.click(50.0, 40.0)
  assert_eq(a_clicks.val, 1)
  assert_eq(b_clicks.val, 0)
  assert_eq(ghost_clicks.val, 0)
  s.free()
  @kit.text_sync()
}

test "hit testing checks child subtree in parent stacking order" {
  reset_runtime()
  @kit.text_sync()
  let a_clicks : Ref[Int] = Ref(0)
  let b_clicks : Ref[Int] = Ref(0)
  let app = new(fn() {
    let (mv, _emit) = create_pure_state(0, update=fn(n : Int, _m : Int) { n })
    mv.view(fn(_v : Int) {
    @html.div(
      style=@style.Style::new().relative().width(240.0).height(200.0),
      [
        @html.div(
          style=@style.Style::new()
            .absolute()
            .left(10.0)
            .top(10.0)
            .width(120.0)
            .height(80.0)
            .z_index(5),
          [
            @html.div(
              id="inner-of-high-parent",
              style=@style.Style::new()
                .width(80.0)
                .height(60.0)
                .bg(@style.Color::rgb(30, 90, 180)),
              attrs=@html.Attrs::build().on_click(fn(_ev) {
                a_clicks.val = a_clicks.val + 1
                @cmd.none
              }),
              [@html.nothing],
            ),
          ],
        ),
        @html.div(
          id="lower-z-later-sibling",
          style=@style.Style::new()
            .absolute()
            .left(10.0)
            .top(10.0)
            .width(120.0)
            .height(80.0)
            .z_index(2)
            .bg(@style.Color::rgb(180, 60, 60)),
          attrs=@html.Attrs::build().on_click(fn(_ev) {
            b_clicks.val = b_clicks.val + 1
            @cmd.none
          }),
          [@html.nothing],
        ),
      ],
    )
    })
  })
  let s = app.mount_headless(width=240, height=200)
  let _ = s.click(30.0, 30.0)
  assert_eq(a_clicks.val, 1)
  assert_eq(b_clicks.val, 0)
  s.free()
  @kit.text_sync()
}

///|
test "click_id hits scrolled and transformed element centers in viewport space" {
  reset_runtime()
  @kit.text_sync()
  let app = elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[Int]) -> Html {
      @html.div(
        style=@style.Style::new().relative().width(240.0).height(220.0),
        [
          @html.div(
            id="sc",
            style=@style.Style::new()
              .relative()
              .width(100.0)
              .height(60.0)
              .overflow_xy(@style.Visible, @style.Scroll),
            [
              @html.button(
                id="deep",
                on_click=emit(1),
                style=@style.Style::new()
                  .absolute()
                  .left(0.0)
                  .top(120.0)
                  .width(80.0)
                  .height(20.0),
                "Deep",
              ),
              @html.div(
                style=@style.Style::new()
                  .absolute()
                  .left(0.0)
                  .top(160.0)
                  .width(10.0)
                  .height(40.0),
                [@html.nothing],
              ),
            ],
          ),
          @html.button(
            id="btn",
            on_click=emit(10),
            style=@style.Style::new()
              .absolute()
              .left(10.0)
              .top(100.0)
              .width(40.0)
              .height(20.0)
              .translate(50.0, 15.0),
            "Move",
          ),
          @html.span("clicks=" + n.to_string()),
        ],
      )
    },
    update=fn(n : Int, msg : Int, _emit : @cmd.Emit[Int]) -> (Int, @cmd.Cmd) {
      (n + msg, @cmd.none)
    },
  )
  let s = app.mount_headless(width=240, height=240)
  assert_true(s.scroll_to("sc", 0.0, 100.0))
  match s.scroll_of("sc") {
    Some((_, sy)) => assert_true((sy - 100.0).abs() < 0.01)
    None => assert_true(false)
  }
  // `bounds` still reports unscrolled layout coordinates, unaffected by scroll/clicks.
  let mut deep_by = 0.0
  match s.bounds("deep") {
    Some((_, by, _, _)) => {
      deep_by = by
      let deep_vy = by - 100.0 + 10.0
      assert_true(by > 100.0 && deep_vy > 0.0 && deep_vy < 60.0)
    }
    None => assert_true(false)
  }
  assert_true(s.click_id("deep", tick_ms=1))
  assert_true(s.has_text("clicks=1"))
  match s.bounds("deep") {
    Some((_, by, _, _)) => assert_true((by - deep_by).abs() < 0.001)
    None => assert_true(false)
  }

  // `btn` is translated by (+50, +15) (wider than its 40px width, so untransformed click misses it).
  let mut btn_bx = 0.0
  match s.bounds("btn") {
    Some((bx, _, _, _)) => {
      btn_bx = bx
      assert_true(bx > 0.0 && bx < 40.0)
    }
    None => assert_true(false)
  }
  assert_true(s.click_id("btn", tick_ms=1))
  assert_true(s.has_text("clicks=11"))
  match s.bounds("btn") {
    Some((bx, _, _, _)) => assert_true((bx - btn_bx).abs() < 0.001)
    None => assert_true(false)
  }
  assert_false(s.click_id("missing"))
  s.free()
  reset_runtime()
  @kit.text_sync()
}
