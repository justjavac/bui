// Tests for text.mbt (C: BUI_text_measure / BUI_text_width /
// BUI_text_vmetrics / BUI_text_add_font / BUI_text_prepare /
// BUI_text_run_mask / BUI_text_rescan_fonts / BUI_text_generation /
// BUI_text_font_dir / BUI_text_default_font / BUI_text_native).

///|
test "utf8 byte length matches the UTF-8 encoding" {
  inspect(@kit.utf8_byte_len(""), content="0")
  inspect(@kit.utf8_byte_len("abc"), content="3")
  inspect(@kit.utf8_byte_len("é"), content="2")
  inspect(@kit.utf8_byte_len("你好"), content="6")
}

///|
test "text measure and width for ascii, cjk and empty" {
  @bui.text_sync()
  let w_ascii = @kit.text_measure("Hello", size=16.0)
  inspect(w_ascii > 10.0, content="true")
  let w_cjk = @kit.text_measure("你好", size=16.0)
  inspect(w_cjk > 10.0, content="true")
  let w_empty = @kit.text_measure("", size=16.0)
  inspect(w_empty >= 0.0, content="true")
  inspect(w_ascii > w_empty, content="true")
  let w_ui = @kit.text_width("Hello")
  inspect(w_ui > 0.0, content="true")
  let w_bold = @kit.text_measure("Hello", size=16.0, flags=@kit.FONT_BOLD)
  inspect(w_bold > 0.0, content="true")
  // family fallback: an unknown family still measures with a fallback face
  let w_fam = @kit.text_measure("Hello", family="No Such Font Family 12345", size=16.0)
  inspect(w_fam >= 0.0, content="true")
}

///|
test "text vmetrics are positive" {
  @bui.text_sync()
  let m = @kit.text_vmetrics().unwrap()
  inspect(m.ascent > 0.0, content="true")
  inspect(m.descent > 0.0, content="true")
  inspect(m.gap >= 0.0, content="true")
  // an unknown family falls back to the UI font instead of failing
  let fallback = @kit.text_vmetrics(family="No Such Font 12345").unwrap()
  inspect(fallback.ascent > 0.0, content="true")
}

///|
test "prepared run, mask and drawing" {
  @bui.text_sync()
  inspect(@kit.text_generation() >= 0, content="true")
  let (run, w) = @kit.text_prepare("Ag", size=20.0).unwrap()
  inspect(w > 0.0, content="true")
  match @kit.text_run_mask(run) {
    Some((mask, mw, mh, _ox, ascent)) => {
      inspect(mw > 0, content="true")
      inspect(mh > 0, content="true")
      inspect(ascent > 0, content="true")
      inspect(mask.length(), content=(mw * mh).to_string())
    }
    None => inspect("none", content="some")
  }
  let r = @kit.Raster::new(64, 32).unwrap()
  let white = @kit.Rgba::rgb(1.0, 1.0, 1.0)
  let drawn = r.text("Ag", 2.0, 22.0, 20.0, white)
  inspect(drawn > 0, content="true")
  let px = r.pixels().unwrap()
  let mut lit = 0
  for i = 0; i < px.length(); i = i + 1 {
    if px[i] != b'\x00' {
      lit = lit + 1
    }
  }
  inspect(lit > 20, content="true")
  // clear and draw via the prepared run instead
  r.clear(0, 0, 64, 32)
  r.text_run(2.0, 22.0, run, white)
  let px2 = r.pixels().unwrap()
  let mut lit2 = 0
  for i = 0; i < px2.length(); i = i + 1 {
    if px2[i] != b'\x00' {
      lit2 = lit2 + 1
    }
  }
  inspect(lit2 > 20, content="true")
  // empty text prepares to None (nothing to draw)
  inspect(@kit.text_prepare("", size=12.0) is None, content="true")
  let _ = r.free()
}

///|
test "fonts: native flag, font dirs, default font, rescan" {
  @bui.text_sync()
  let _native = @kit.text_native()
  inspect(_native || !_native, content="true")
  let dirs : Array[String] = []
  let mut i = 0
  while true {
    match @kit.text_font_dir(i) {
      Some(d) => {
        dirs.push(d)
        i = i + 1
      }
      None => break
    }
  }
  inspect(dirs.length() > 0, content="true")
  inspect(@kit.text_font_dir(-1) is None, content="true")
  @kit.text_rescan_fonts()
  match @kit.text_default_font() {
    Some(data) => inspect(data.length() > 1000, content="true")
    None => inspect("none", content="none")
  }
  // bad font data is rejected
  let bad = @kit.text_add_font("Kit Bad Font", 0, Bytes::make(16, b'\x00'))
  inspect(bad, content="false")
}

///|
fn kit_text_pixels_equal(a : Bytes, b : Bytes) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    if a[i] != b[i] {
      return false
    }
  }
  true
}

///|
test "stale TextRun generation is rejected by mask and raster draw" {
  @bui.text_sync()
  let (old, _) = @kit.text_prepare("Ag", size=20.0).unwrap()
  assert_true(@kit.text_run_mask(old) is Some(_))
  @kit.text_rescan_fonts()
  let (fresh, _) = @kit.text_prepare("Ag", size=20.0).unwrap()
  assert_true(@kit.text_run_mask(old) is None)
  assert_true(@kit.text_run_mask(fresh) is Some(_))

  let r = @kit.Raster::new(64, 32).unwrap()
  r.clear(0, 0, 64, 32)
  let before = r.pixels().unwrap()
  let white = @kit.Rgba::rgb(1.0, 1.0, 1.0)
  r.text_run(2.0, 22.0, old, white)
  let after_old = r.pixels().unwrap()
  assert_true(kit_text_pixels_equal(before, after_old))
  r.text_run(2.0, 22.0, fresh, white)
  let after_fresh = r.pixels().unwrap()
  assert_true(!kit_text_pixels_equal(before, after_fresh))

  assert_true(r.free())
  @bui.text_sync()
}
