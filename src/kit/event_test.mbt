// Tests for event.mbt (C: BK_EV_* 26 kinds, BKHost.emit payload decoding:
// ref strings/structs/tokens, a/b numeric payloads, gesture/scroll/area).

///|
test "all 26 event kinds map to and from their BK_EV_ values" {
  for i = 1; i <= 26; i = i + 1 {
    let k = @kit.EventKind::from_int(i)
    inspect(k.to_int(), content=i.to_string())
  }
  match @kit.EventKind::from_int(77) {
    @kit.EventKind::Unknown(v) => inspect(v, content="77")
    _ => inspect("known", content="unknown")
  }
  inspect(@kit.EventKind::Unknown(5).to_int(), content="5")
}

///|
test "event decode keeps node, kind and numeric payloads" {
  let n = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  for i = 1; i <= 26; i = i + 1 {
    let ev = @kit.Event::decode(n.raw(), i, 0UL, 1.5, 2.5)
    inspect(ev.kind.to_int(), content=i.to_string())
    inspect(ev.a, content="1.5")
    inspect(ev.b, content="2.5")
    inspect(ev.node.kind(), content="button")
  }
  let _ = n.free()
  @bui.text_sync()
}

///|
test "key and key release events split text and keysym" {
  let n = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let r = @bui.cstr_alloc("a\tReturn")
  let ev = @kit.Event::decode(n.raw(), @bui.BK_EV_KEY, r, @kit.MOD_SHIFT.to_double(), 0.0)
  match ev.key() {
    Some(k) => {
      inspect(k.text, content="a")
      inspect(k.keysym, content="Return")
    }
    None => inspect("none", content="some")
  }
  inspect(ev.text() is Some(_), content="true")
  inspect(ev.from_touch(), content="false")
  let evt = @kit.Event::decode(n.raw(), @bui.BK_EV_KEY, r, @kit.MOD_FROM_TOUCH.to_double(), 0.0)
  inspect(evt.from_touch(), content="true")
  @bui.cstr_free(r)
  let r2 = @bui.cstr_alloc("\tEscape")
  let rel = @kit.Event::decode(n.raw(), @bui.BK_EV_KEYRELEASE, r2, 0.0, 0.0)
  match rel.key() {
    Some(k) => {
      inspect(k.text, content="")
      inspect(k.keysym, content="Escape")
    }
    None => inspect("none", content="some")
  }
  @bui.cstr_free(r2)
  let rtab = @bui.cstr_alloc("\t\tTab")
  let tab_ev = @kit.Event::decode(n.raw(), @bui.BK_EV_KEY, rtab, 0.0, 0.0)
  @bui.cstr_free(rtab)
  match tab_ev.key() {
    Some(k) => {
      inspect(k.text, content="\t")
      inspect(k.keysym, content="Tab")
    }
    None => inspect("none", content="some")
  }
  // bad payloads never crash
  let bad = @kit.Event::decode(n.raw(), @bui.BK_EV_KEY, 0UL, 0.0, 0.0)
  inspect(bad.text() is None, content="true")
  inspect(bad.key() is None, content="true")
  let _ = n.free()
  @bui.text_sync()
}

///|
test "call tokens and raw pointer refs" {
  let n = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let call = @kit.Event::decode(n.raw(), @bui.BK_EV_CALL, 42UL, 0.0, 0.0)
  match call.token() {
    Some(t) => inspect(t, content="42")
    None => inspect("none", content="some")
  }
  match call.ref {
    @kit.EventRef::Token(t) => inspect(t, content="42")
    _ => inspect("other", content="token")
  }
  // a non-call event with a raw pointer keeps it as Raw and token() still reads it
  let raw = @kit.Event::decode(n.raw(), @bui.BK_EV_CLICK, 123UL, 0.0, 0.0)
  match raw.ref {
    @kit.EventRef::Raw(v) => inspect(v, content="123")
    _ => inspect("other", content="raw")
  }
  match raw.token() {
    Some(t) => inspect(t, content="123")
    None => inspect("none", content="some")
  }
  inspect(raw.text() is None, content="true")
  let _ = n.free()
  @bui.text_sync()
}

///|
test "gesture events decode mods, kind and centre" {
  let n = @kit.Node::new(@kit.NodeKind::Custom).unwrap()
  let r = @bui.cstr_alloc("0 1 12.5 34.25")
  let ev = @kit.Event::decode(n.raw(), @bui.BK_EV_GESTURE, r, 0.25, 0.0)
  match ev.gesture() {
    Some(g) => {
      inspect(g.mods, content="0")
      inspect(g.kind, content="1")
      inspect(g.x, content="12.5")
      inspect(g.y, content="34.25")
    }
    None => inspect("none", content="some")
  }
  @bui.cstr_free(r)
  inspect(ev.from_touch(), content="false")
  let r2 = @bui.cstr_alloc("64 2 1 2")
  let ev2 = @kit.Event::decode(n.raw(), @bui.BK_EV_GESTURE, r2, 0.5, 0.0)
  @bui.cstr_free(r2)
  inspect(ev2.from_touch(), content="true")
  // a malformed gesture string decodes to None instead of crashing
  let r3 = @bui.cstr_alloc("garbage")
  let ev3 = @kit.Event::decode(n.raw(), @bui.BK_EV_GESTURE, r3, 0.0, 0.0)
  @bui.cstr_free(r3)
  inspect(ev3.gesture() is None, content="true")
  let _ = n.free()
  @bui.text_sync()
}

///|
test "scrollbar requests and area events decode a and b" {
  let n = @kit.Node::new(@kit.NodeKind::Scroll).unwrap()
  let cases : Array[(Int, Int)] = [(0, 0), (1, 1), (2, 2), (9, 9)]
  for i = 0; i < cases.length(); i = i + 1 {
    let (a, kind) = cases[i]
    let ev = @kit.Event::decode(n.raw(), @bui.BK_EV_SCROLL, 0UL, a.to_double(), 0.75)
    match ev.scroll() {
      Some(s) => {
        inspect(s.value, content="0.75")
        inspect(s.kind.to_int() == kind, content="true")
      }
      None => inspect("none", content="some")
    }
  }
  // a non-scroll event yields None
  let click = @kit.Event::decode(n.raw(), @bui.BK_EV_CLICK, 0UL, 0.0, 0.0)
  inspect(click.scroll() is None, content="true")
  // configure carries size in a and b
  let cfg = @kit.Event::decode(n.raw(), @bui.BK_EV_CONFIGURE, 0UL, 800.0, 600.0)
  inspect(cfg.a, content="800")
  inspect(cfg.b, content="600")
  // toggle carries column and value
  let tg = @kit.Event::decode(n.raw(), @bui.BK_EV_TOGGLE, 0UL, 3.0, 1.0)
  inspect(tg.kind.to_int() == @bui.BK_EV_TOGGLE, content="true")
  let _ = n.free()
  @bui.text_sync()
}
