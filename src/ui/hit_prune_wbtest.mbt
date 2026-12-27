// Whitebox tests verifying `hit_test` subtree-bounds pruning (`rsafe` bounds
// with `paint_children`'s `(ox, oy)` convention) equals the unpruned reference
// traversal across scroll, transforms, rounded overflow and z-index overlap.

#derive(Eq)
priv struct HpModel {
  q : String
  n : Int
}

priv enum HpMsg {
  HpInput(String)
  HpInc
}

fn hp_view(m : HpModel, emit : @cmd.Emit[HpMsg]) -> @html.Html {
  let rows : Array[@html.Html] = []
  for i = 0; i < 18; i = i + 1 {
    rows.push(
      @html.div(
        id="hp-row-" + i.to_string(),
        style=@style.Style::new()
          .width(200.0)
          .height(28.0)
          .bg(@style.Color::rgb(30 + i * 4, 40, 70))
          .hover(@style.Style::new().bg(@style.Color::rgb(90, 140, 210))),
        [@html.span("row " + i.to_string())],
      ),
    )
  }
  let cards : Array[@html.Html] = []
  for i = 0; i < 4; i = i + 1 {
    cards.push(
      @html.div(
        id="hp-card-" + i.to_string(),
        style=@style.Style::new()
          .width(110.0)
          .height(64.0)
          .radius(16.0)
          .overflow(@style.Hidden)
          .bg(@style.Color::rgb(50 + i * 30, 80, 110))
          .transform(@style.Transform::scale(1.0 + i.to_double() * 0.06))
          .hover(
            @style.Style::new()
            .bg(@style.Color::rgb(140, 70, 120))
            .transform(@style.Transform::scale(1.18)),
          )
          .transition([
            @style.Transition::new("transform", 180, easing=@style.Linear),
            @style.Transition::new("background-color", 180, easing=@style.Linear),
          ]),
        [
          @html.div(
            style=@style.Style::new()
              .width(160.0)
              .height(20.0)
              .margin_all(6.0)
              .bg(@style.Color::rgba(240, 200, 80, 0.8)),
            [@html.text("inner " + i.to_string())],
          ),
        ],
      ),
    )
  }
  @html.div(
    style=@style.Style::new()
      .relative()
      .width(420.0)
      .height(420.0)
      .bg(@style.Color::rgb(16, 18, 26))
      .color(@style.Color::rgb(230, 230, 240)),
    [
      @html.input(
        id="hp-in",
        value=m.q,
        on_input=@cmd.Emit(fn(s : String) { emit(HpInput(s)) }),
      ),
      @html.button(
        id="hp-btn",
        on_click=emit(HpInc),
        style=@style.Style::new().width(110.0).height(30.0),
        "n=" + m.n.to_string(),
      ),
      @html.div(
        id="hp-list",
        style=@style.Style::new()
          .height(130.0)
          .width(220.0)
          .overflow(@style.Auto)
          .radius(10.0)
          .border(@style.Border::new(1.0, @style.Color::rgb(90, 100, 130)).radius(10.0)),
        rows,
      ),
      @html.div(style=@style.Style::new().flex_row().gap(8.0), cards),
      @html.div(
        id="hp-top-z",
        style=@style.Style::new()
          .absolute()
          .left(60.0)
          .top(70.0)
          .width(150.0)
          .height(90.0)
          .z_index(20)
          .bg(@style.Color::rgba(200, 40, 60, 0.85)),
        [@html.nothing],
      ),
      @html.div(
        id="hp-ghost",
        style=@style.Style::new()
          .absolute()
          .left(40.0)
          .top(50.0)
          .width(180.0)
          .height(120.0)
          .z_index(50)
          .pointer_events(false)
          .bg(@style.Color::rgba(40, 200, 60, 0.5)),
        [@html.nothing],
      ),
      @html.div(
        id="hp-shifted",
        style=@style.Style::new()
          .absolute()
          .left(240.0)
          .top(150.0)
          .width(90.0)
          .height(50.0)
          .transform(@style.Transform::translate(-35.0, 22.0))
          .bg(@style.Color::rgb(70, 170, 120)),
        [@html.nothing],
      ),
      @html.div(
        id="hp-twrap",
        style=@style.Style::new()
          .absolute()
          .left(40.0)
          .top(260.0)
          .width(150.0)
          .height(60.0)
          .transform(@style.Transform::translate(55.0, 28.0))
          .bg(@style.Color::rgb(90, 110, 150)),
        [
          @html.div(
            id="hp-tchild",
            style=@style.Style::new()
              .width(100.0)
              .height(24.0)
              .bg(@style.Color::rgb(200, 120, 50)),
            [@html.nothing],
          ),
        ],
      ),
    ],
  )
}

fn hp_assert_matches_reference(s : Session, label : String) -> Unit raise Error {
  let nodes = s.nodes.val
  let ch = s.paint_children_list(nodes)
  let mut y = -24.0
  while y <= 440.0 {
    let mut x = -24.0
    while x <= 440.0 {
      let got = s.hit_idx(x, y)
      let want = hit_test(nodes, x, y, kids_map=ch)
      if got != want {
        fail(
          label + " hit mismatch at (" + x.to_string() + ", " + y.to_string() +
          "): pruned=" + got.to_string() + " ref=" + want.to_string(),
        )
      }
      x = x + 13.0
    }
    y = y + 11.0
  }
}

test "hit_test subtree bounds pruning equals unpruned traversal" {
  reset_runtime()
  @kit.text_sync()
  let m0 : HpModel = { q: "", n: 0 }
  let app = elmish(
    model=m0,
    view=hp_view,
    update=fn(m : HpModel, msg : HpMsg, _emit : @cmd.Emit[HpMsg]) -> (HpModel, @cmd.Cmd) {
      match msg {
        HpInput(q) => ({ ..m, q }, @cmd.none)
        HpInc => ({ ..m, n: m.n + 1 }, @cmd.none)
      }
    },
  )
  let s = app.mount_headless(width=420, height=420)

  hp_assert_matches_reference(s, "initial")

  let (cx, cy, cw, chh) = s.bounds("hp-card-1").unwrap()
  let _ = s.mouse_move(cx + cw / 2.0, cy + chh / 2.0)
  s.tick(45)
  hp_assert_matches_reference(s, "mid-hover-transform")

  let _ = s.scroll_to("hp-list", 0.0, 65.0)
  hp_assert_matches_reference(s, "scrolled-list")

  let _ = s.click_id("hp-btn")
  s.flush()
  hp_assert_matches_reference(s, "after-model-bump")

  s.type_text("hi", into="hp-in")
  s.flush()
  hp_assert_matches_reference(s, "island-typed")

  s.free()
  reset_runtime()
  @kit.text_sync()
}
