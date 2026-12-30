// White-box tests for the shared demo foundation (painter surface, dial
// capture, colour helpers, easing, menu state, text edit) and the runtime
// pointer-capture / double-click / context-menu additions.

///|
fn px_at(px : Bytes, w : Int, x : Int, y : Int) -> (Int, Int, Int, Int) {
  let i = (y * w + x) * 4
  (px[i].to_int(), px[i + 1].to_int(), px[i + 2].to_int(), px[i + 3].to_int())
}

///|
test "kit_canvas display list composites over page background" {
  let app = @ui.new(fn() {
    @ui.Val::constant(
      kit_canvas(
        "kcanvas-test",
        fn(b, p) {
          p.fill(RectF::new(0.0, 0.0, 40.0, 40.0), rgb(0xff0000))
          p.quad(
            RectF::new(b.x + 50.0, b.y + 10.0, 30.0, 20.0),
            4.0,
            rgb(0x00ff00),
            rgb(0xffffff),
            1.0,
          )
          p.text(b.x + 4.0, b.y + 42.0, "Hi", 12.0, rgb(0xffffff))
        },
        style=@style.Style::new().width(100.0).height(80.0),
      ),
    )
  })
  let s = app.mount_headless(width=120, height=90, theme=test_theme_fn())
  let px = s.pixels().unwrap()
  // Inside red fill: B=0, G=0, R=255 (premultiplied BGRA).
  let (b0, g0, r0, _) = px_at(px, 120, 10, 10)
  assert_true(r0 > 240 && g0 < 10 && b0 < 10)
  // Inside green quad at (60, 20): green high, red low.
  let (b1, g1, r1, _) = px_at(px, 120, 65, 20)
  assert_true(g1 > 240 && r1 < 10 && b1 < 10)
  // Outside all items (95, 80): theme bg #141824 (not black/cleared by canvas).
  let (_, _, r2, _) = px_at(px, 120, 115, 85)
  assert_true(r2 > 15 && r2 < 40)
  s.free()
  @kit.text_sync()
}

///|
fn test_theme_fn() -> @style.Theme {
  { ..@style.Theme::dark(), bg: @style.Color::rgb(20, 24, 36) }
}

///|
enum TMsg {
  DialChange(Dial)
  Inc
  Dbl
  Ctx
  Mag(Double)
}

///|
#derive(Eq)
priv struct TModel {
  d : Dial
  count : Int
  dbls : Int
  ctxs : Int
  mag : Double
}

///|
test "dial pointer capture drags outside control and releases" {
  @ui.reset_runtime()
  let init : TModel = {
    d: Dial::new(0.2),
    count: 0,
    dbls: 0,
    ctxs: 0,
    mag: 0.0,
  }
  // Use a stateful view via create_state to observe model after input.
  @ui.reset_runtime()
  let (mval, emit) = @ui.create_state(init, update=fn(m, msg, _emit) {
    match msg {
      DialChange(nd) => ({ ..m, d: nd }, @cmd.none)
      Inc => ({ ..m, count: m.count + 1 }, @cmd.none)
      Dbl => ({ ..m, dbls: m.dbls + 1 }, @cmd.none)
      Ctx => ({ ..m, ctxs: m.ctxs + 1 }, @cmd.none)
      Mag(v) => ({ ..m, mag: m.mag + v }, @cmd.none)
    }
  })
  let view2 = @ui.new(fn() {
    mval.view(fn(m) {
      @html.div(
        style=@style.Style::new().width(300.0).height(200.0),
        [
          @html.div(
            id="knob",
            style=@style.Style::new()
              .absolute()
              .left(10.0)
              .top(10.0)
              .width(40.0)
              .height(40.0),
            attrs=dial_attrs(m.d, DialAxis::Up, 100.0, fn(nd) {
              emit(DialChange(nd))
            }).merge(
              @html.Attrs::build()
                .on_click(fn(_d) { emit(Inc) })
                .on_dblclick(fn(_d) { emit(Dbl) })
                .on_contextmenu(fn(_d) { emit(Ctx) })
                .on_double("magnify", @cmd.Emit(fn(v) { emit(Mag(v)) })),
            ),
            [ @html.text("") ],
          ),
        ],
      )
    })
  })
  let s = view2.mount_headless(width=300, height=200)
  // Press at (30,30), drag up-left far outside knob to (-40, -20), release.
  assert_true(s.press(30.0, 30.0))
  let _ = s.mouse_move(10.0, 10.0)
  let _ = s.mouse_move(0.0 - 20.0, 0.0 - 20.0)
  let _ = s.release(0.0 - 20.0, 0.0 - 20.0)
  // up is -y, so dy = -50 -> along delta = +50 -> value += 0.5 from 0.2 -> 0.7.
  let m_after = mval.evaluate()
  assert_true((m_after.d.value - 0.7).abs() < 0.001)
  assert_true(!m_after.d.dragging())

  // Double click fires dblclick and context_menu fires contextmenu.
  let _ = s.click(30.0, 30.0)
  let _ = s.click(30.0, 30.0)
  assert_true(mval.evaluate().dbls >= 1)
  assert_true(s.context_menu(30.0, 30.0))
  assert_true(mval.evaluate().ctxs == 1)
  assert_true(s.magnify(30.0, 30.0, 1.5))
  assert_true((mval.evaluate().mag - 1.5).abs() < 0.001)
  s.free()
  @kit.text_sync()
}

///|
test "ease, color, menu state and text edit helpers" {
  assert_true((progress(5.0, 0.0, 10.0) - 0.5).abs() < 0.000000001)
  assert_true(progress(-2.0, 0.0, 10.0) == 0.0)
  assert_true(progress(20.0, 0.0, 10.0) == 1.0)
  assert_true((ease_out(1.0) - 1.0).abs() < 0.000000001)
  assert_true((ease_in(0.0) - 0.0).abs() < 0.000000001)
  assert_true((approach(0.0, 10.0, 1.0, 1000.0) - 10.0).abs() < 0.000001)
  assert_eq(parse_hex("#1a2b3c"), Some(0x1a2b3cU))
  assert_eq(hex_str(0x1a2b3cU), "#1a2b3c")
  assert_eq(parse_hex("zz"), None)
  let c = rgb(0x336699)
  assert_eq((c.b * 255.0).to_int(), 0x99)
  let e = menu_entries()
  assert_eq(e.length(), 9)
  let ms = MenuState::new()
  let (ms1, ch1) = ms.key_at("Down", 1.0)
  assert_true(ch1 && ms1.sel == 1)
  let ms2 = ms1.confirm_at(2.0)
  assert_eq(ms2.open, Some(1))
  assert_eq(ms2.confirmed, Some(2.0))
  assert_eq(ms2.hint(), "Browse Projects")
  let (ms3, ch3) = ms2.key_at("Escape", 3.0)
  assert_true(ch3 && ms3.open is None)

  let k_a = @common.Keyboard::new(
    key="a",
    code="a",
    alt_key=false,
    ctrl_key=false,
    shift_key=false,
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
  assert_true(edit_text("x", k_a, 10) == ("xa", Edit::Typed))
  let k_bs = @common.Keyboard::new(
    key="BackSpace",
    code="BackSpace",
    alt_key=false,
    ctrl_key=false,
    shift_key=false,
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
  assert_true(edit_text("ab", k_bs, 10) == ("a", Edit::Typed))
  assert_true(edit_text("abc", k_a, 3).1 == Edit::Ignored)
}

///|
test "fmt_trim strips trailing zeros before bare decimal point" {
  assert_eq(fmt_trim(30.0, 2), "30")
  assert_eq(fmt_trim(1.0, 3), "1")
  assert_eq(fmt_trim(1.23, 4), "1.23")
  assert_eq(fmt_trim(1.2, 3, min_decimals=2), "1.20")
  assert_eq(fmt_trim(0.5, 3), "0.5")
  assert_eq(fmt_trim(-2.5, 2), "-2.5")
  assert_eq(fmt_trim(12.34, 0), "12")
}

///|
fn make_key(k : String) -> @common.Keyboard {
  @common.Keyboard::new(
    key=k,
    code=k,
    alt_key=false,
    ctrl_key=false,
    shift_key=false,
    meta_key=false,
    is_composing=false,
    repeat=false,
    location=0,
  )
}

///|
test "parse_hex rejects non-BMP short strings without out-of-bounds panic" {
  assert_eq(parse_hex("😀😀😀"), None)
  assert_eq(parse_hex("#😀😀😀"), None)
  assert_eq(parse_hex("😀"), None)
  assert_eq(parse_hex("12ab"), None)
}

///|
test "parse_size rejects multi-separator and overflow input and parent_dir handles non-BMP" {
  let def = (640, 480)
  assert_eq(parse_size("800x600", def), (800, 600))
  assert_eq(parse_size("320X180", def), (320, 180))
  assert_eq(parse_size("800x600x100", def), def)
  assert_eq(parse_size("99999999999999999999x600", def), def)
  assert_eq(parse_size("100x0", def), def)
  assert_eq(parse_size("x100", def), def)
  assert_eq(parent_dir("😀/out.png"), "😀")
  assert_eq(parent_dir("a/b/c.png"), "a/b")
  assert_eq(parent_dir("out.png"), "")
  assert_eq(parent_dir("/out.png"), "")
}

///|
test "num_fmt handles Int minimum without double minus or grouping errors" {
  assert_eq(commas(-2147483648), "-2,147,483,648")
  assert_eq(commas(2147483647), "2,147,483,647")
  assert_eq(commas(73797), "73,797")
  assert_eq(fmt_int_pad(-2147483648, 12), "-02147483648")
  assert_eq(fmt_int_pad(-42, 5), "-0042")
  assert_eq(fmt_fixed(-2147483.648, 3), "-2147483.648")
}

///|
test "edit_text counts non-BMP characters consistently against max" {
  let em = make_key("😀")
  assert_true(edit_text("", em, 1) == ("😀", Edit::Typed))
  assert_true(edit_text("😀", em, 1) == ("😀", Edit::Ignored))
  assert_true(edit_text("", em, 2) == ("😀", Edit::Typed))
}

///|
test "nested disjoint with_clip shows nothing and restores outer clip" {
  let p = Painter::new()
  let inner_empty = Ref(false)
  let outer_restored = Ref(false)
  p.with_clip(RectF::new(0.0, 0.0, 50.0, 50.0), fn(p1) {
    p1.with_clip(RectF::new(100.0, 100.0, 10.0, 10.0), fn(p2) {
      inner_empty.val = match p2.clip {
        Some(r) => r.w == 0 && r.h == 0
        None => false
      }
      p2.fill(RectF::new(0.0, 0.0, 10.0, 10.0), rgb(0xff0000))
    })
    outer_restored.val = match p1.clip {
      Some(r) => r.w == 50 && r.h == 50
      None => false
    }
  })
  assert_true(inner_empty.val)
  assert_true(outer_restored.val)
  assert_true(p.clip is None)
  assert_eq(p.items.length(), 1)
}
