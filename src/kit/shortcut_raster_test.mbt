// Tests for shortcut.mbt (shortcut_normalize, ShortcutMap), Context::bind
// normalization, and Raster rounded box/outline/gradient-pill primitives.

///|
test "@kit.shortcut_normalize canonicalizes modifiers and aliases" {
  assert_true(@kit.shortcut_normalize("ctrl+n") == Some("ctrl+n"))
  assert_true(@kit.shortcut_normalize("ctrl+shift+s") == Some("ctrl+shift+s"))
  assert_true(@kit.shortcut_normalize("Escape") == Some("Escape"))
  assert_true(@kit.shortcut_normalize("alt+F1") == Some("alt+F1"))
  assert_true(@kit.shortcut_normalize("+") == Some("+"))
  assert_true(@kit.shortcut_normalize("ctrl++") == Some("ctrl++"))

  assert_true(@kit.shortcut_normalize("Ctrl+N") == Some("ctrl+n"))
  assert_true(@kit.shortcut_normalize("CONTROL + Enter") == Some("ctrl+Return"))
  assert_true(@kit.shortcut_normalize("alt+enter") == Some("alt+Return"))
  assert_true(@kit.shortcut_normalize("ESC") == Some("Escape"))
  assert_true(@kit.shortcut_normalize("Shift+Space") == Some("shift+space"))
  assert_true(@kit.shortcut_normalize(" ") == Some("space"))
  assert_true(@kit.shortcut_normalize("ctrl + shift + delete") == Some("ctrl+shift+Delete"))
  assert_true(@kit.shortcut_normalize("shift+control+tab") == Some("ctrl+shift+Tab"))
  assert_true(@kit.shortcut_normalize("Option+x") == Some("alt+x"))
}

///|
test "@kit.shortcut_normalize rejects malformed and unsupported combos" {
  assert_true(@kit.shortcut_normalize("") is None)
  assert_true(@kit.shortcut_normalize("   ") == Some("space"))
  assert_true(@kit.shortcut_normalize("ctrl") is None)
  assert_true(@kit.shortcut_normalize("Control") is None)
  assert_true(@kit.shortcut_normalize("ctrl+shift") is None)
  assert_true(@kit.shortcut_normalize("ctrl+") is None)
  assert_true(@kit.shortcut_normalize("meta+s") is None)
  assert_true(@kit.shortcut_normalize("cmd+n") is None)
  assert_true(@kit.shortcut_normalize("ctrl+meta+s") is None)
}

///|
test "@kit.ShortcutMap rebinds in place, unbinds and matches keysym/mods" {
  let map = @kit.ShortcutMap::new()
  assert_true(map.size() == 0)
  assert_true(map.bind("Ctrl+S", 100))
  assert_true(map.size() == 1)
  assert_true(map.match_key("s", @kit.MOD_CTRL) == Some(100))
  assert_true(map.match_key("S", @kit.MOD_CTRL) == Some(100))
  assert_true(map.match_key("s", 0) is None)
  assert_true(map.match_key("s", @kit.MOD_CTRL | @kit.MOD_BUTTON1) == Some(100))
  assert_true(map.token_for("control+s") == Some(100))

  // Re-binding equivalent combo replaces token in place (unlike C append-only table).
  assert_true(map.bind("CONTROL + s", 200))
  assert_true(map.size() == 1)
  assert_true(map.match_key("S", @kit.MOD_CTRL) == Some(200))
  assert_true(map.token_for("ctrl+s") == Some(200))

  // Invalid combos do not mutate the table.
  assert_true(!map.bind("meta+x", 999))
  assert_true(!map.bind("ctrl", 998))
  assert_true(map.size() == 1)

  // Modifier-distinct combos coexist.
  assert_true(map.bind("a", 1))
  assert_true(map.bind("ctrl+a", 2))
  assert_true(map.bind("shift+a", 3))
  assert_true(map.size() == 4)
  assert_true(map.match_key("A", 0) == Some(1))
  assert_true(map.match_key("a", @kit.MOD_CTRL) == Some(2))
  assert_true(map.match_key("A", @kit.MOD_SHIFT) == Some(3))

  // Space and Enter alias keysym variants on incoming events.
  assert_true(map.bind("ctrl+space", 9))
  assert_true(map.bind("ctrl+enter", 10))
  assert_true(map.match_key(" ", @kit.MOD_CTRL) == Some(9))
  assert_true(map.match_key("space", @kit.MOD_CTRL) == Some(9))
  assert_true(map.match_key("Enter", @kit.MOD_CTRL) == Some(10))

  assert_true(map.unbind("CTRL+s"))
  assert_true(map.token_for("ctrl+s") is None)
  assert_true(!map.unbind("ctrl+s"))
  assert_true(!map.unbind("not+a+combo"))
  assert_true(map.token_for("bad+meta") is None)

  map.clear()
  assert_true(map.size() == 0 && map.match_key("a", 0) is None)
}

///|
test "@kit.Context::bind normalizes uppercase modifiers through real C dispatch" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  let events : Array[@kit.Event] = []
  ctx.set_host(Some(@kit.Host::new(emit=fn(ev) { events.push(ev) })))

  // Previously "Ctrl+S" silently dropped Ctrl and bound plain "s"!
  ctx.bind("Ctrl+S", 701)
  assert_true(!ctx.key("s", "s", 0))
  assert_true(events.length() == 0)
  assert_true(ctx.key("", "s", @kit.MOD_CTRL))
  assert_true(events.length() == 1)
  assert_true(events[0].token() == Some(701))

  // Alias "enter" -> "Return" works through BK_bind.
  events.clear()
  ctx.bind("ctrl+enter", 702)
  assert_true(ctx.key("", "Return", @kit.MOD_CTRL))
  assert_true(events.length() == 1 && events[0].token() == Some(702))

  // Invalid/unsupported combo registers nothing and never fires on plain keys.
  ctx.bind("meta+x", 703)
  ctx.bind("Ctrl+N", 704)
  events.clear()
  assert_true(!ctx.key("x", "x", 0))
  assert_true(!ctx.key("n", "n", 0))
  assert_true(events.is_empty())
  assert_true(ctx.key("", "n", @kit.MOD_CTRL))
  assert_true(events.length() == 1 && events[0].token() == Some(704))

  ignore(ctx.free())
  ignore(root.free())
  @kit.text_sync()
}

///|
test "@kit.Raster::round_box and round_outline draw fill/outline as expected" {
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  let blue = @kit.Rgba::rgb(0.0, 0.0, 1.0)

  // round_outline: interior center stays unpainted, border ring painted;
  // default width (omitted) produces a visible border without outline_width.
  let r = @kit.Raster::new(64, 64).unwrap()
  r.round_outline(@kit.Rect::new(8, 8, 40, 40), 8.0, red)
  let px = r.pixels().unwrap()
  let ci = (28 * 64 + 28) * 4
  assert_true(px[ci + 2].to_int() == 0)
  let bi = (28 * 64 + 8) * 4
  assert_true(px[bi + 2].to_int() > 0)
  assert_true(r.free())

  // round_box solid fill with outline: interior filled, outside corner empty.
  let r2 = @kit.Raster::new(64, 64).unwrap()
  r2.round_box(@kit.Rect::new(8, 8, 40, 40), 8.0, fill=red, outline=blue, outline_width=2.0)
  let px2 = r2.pixels().unwrap()
  let c2 = (28 * 64 + 28) * 4
  assert_true(px2[c2 + 2].to_int() > 240)
  let o2 = (28 * 64 + 9) * 4
  assert_true(px2[o2].to_int() > 0)
  let k2 = (8 * 64 + 8) * 4
  assert_true(px2[k2 + 2].to_int() == 0 && px2[k2].to_int() == 0)
  assert_true(r2.free())
}

///|
test "@kit.Raster::gradient_pill wide and narrow pills match expected geometry" {
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  let blue = @kit.Rgba::rgb(0.0, 0.0, 1.0)

  let r = @kit.Raster::new(120, 40).unwrap()
  r.gradient_pill(10.0, 10.0, 90.0, 16.0, red, blue)
  let px = r.pixels().unwrap()
  let li = (18 * 120 + 12) * 4
  assert_true(px[li + 2].to_int() > 230)
  let ri = (18 * 120 + 97) * 4
  assert_true(px[ri].to_int() > 230)
  let mi = (18 * 120 + 55) * 4
  assert_true(px[mi + 2].to_int() > 60 && px[mi].to_int() > 60)
  // Outside capsule corner stays empty.
  let ki = (10 * 120 + 10) * 4
  assert_true(px[ki + 2].to_int() == 0 && px[ki].to_int() == 0)
  assert_true(r.free())

  // Narrow pill (w <= h) draws solid midpoint colour with capsule radius.
  let r2 = @kit.Raster::new(40, 40).unwrap()
  r2.gradient_pill(10.0, 10.0, 8.0, 16.0, red, blue)
  let mid = red.mix(blue, 0.5)
  let px2 = r2.pixels().unwrap()
  let m2 = (18 * 40 + 14) * 4
  let expected_r = (mid.r * 255.0).to_int()
  let expected_b = (mid.b * 255.0).to_int()
  let got_r = px2[m2 + 2].to_int()
  let got_b = px2[m2].to_int()
  assert_true((got_r - expected_r).abs() <= 2 || (got_b - expected_b).abs() <= 2)
  assert_true(r2.free())
  @kit.text_sync()
}
