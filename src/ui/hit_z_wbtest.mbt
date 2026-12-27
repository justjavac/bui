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
