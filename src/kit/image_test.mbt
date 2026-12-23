// Tests for image.mbt (C: BK_image_* / BK_imbuf_* / BK_anim_* /
// BK_node_set_image* / BUI_image_forget).

///|
fn test_png_bytes() -> Bytes {
  let raw : FixedArray[Byte] = [
      b'\x89', b'\x50', b'\x4e', b'\x47', b'\x0d', b'\x0a', b'\x1a', b'\x0a', b'\x00', b'\x00', b'\x00', b'\x0d',
      b'\x49', b'\x48', b'\x44', b'\x52', b'\x00', b'\x00', b'\x00', b'\x02', b'\x00', b'\x00', b'\x00', b'\x02',
      b'\x08', b'\x06', b'\x00', b'\x00', b'\x00', b'\x72', b'\xb6', b'\x0d', b'\x24', b'\x00', b'\x00', b'\x00',
      b'\x12', b'\x49', b'\x44', b'\x41', b'\x54', b'\x78', b'\x9c', b'\x63', b'\xf8', b'\xcf', b'\xc0', b'\xf0',
      b'\x1f', b'\x0c', b'\x81', b'\x34', b'\x18', b'\x00', b'\x00', b'\x49', b'\xc8', b'\x09', b'\xf7', b'\xf9',
      b'\xab', b'\xb6', b'\x0d', b'\x00', b'\x00', b'\x00', b'\x00', b'\x49', b'\x45', b'\x4e', b'\x44', b'\xae',
      b'\x42', b'\x60', b'\x82',
  ]
  Bytes::makei(raw.length(), fn(i) { raw[i] })
}

///|
fn test_gif_bytes() -> Bytes {
  let raw : FixedArray[Byte] = [
      b'\x47', b'\x49', b'\x46', b'\x38', b'\x39', b'\x61', b'\x02', b'\x00', b'\x02', b'\x00', b'\xf0', b'\x00',
      b'\x00', b'\xff', b'\x00', b'\x00', b'\x00', b'\x00', b'\xff', b'\x21', b'\xff', b'\x0b', b'\x4e', b'\x45',
      b'\x54', b'\x53', b'\x43', b'\x41', b'\x50', b'\x45', b'\x32', b'\x2e', b'\x30', b'\x03', b'\x01', b'\x00',
      b'\x00', b'\x00', b'\x21', b'\xf9', b'\x04', b'\x04', b'\x0a', b'\x00', b'\x00', b'\x00', b'\x2c', b'\x00',
      b'\x00', b'\x00', b'\x00', b'\x02', b'\x00', b'\x02', b'\x00', b'\x00', b'\x02', b'\x04', b'\x80', b'\x02',
      b'\x21', b'\xf9', b'\x04', b'\x04', b'\x14', b'\x00', b'\x00', b'\x00', b'\x2c', b'\x00', b'\x00', b'\x00',
      b'\x00', b'\x02', b'\x00', b'\x02', b'\x00', b'\x00', b'\x02', b'\x4c', b'\x92', b'\x02', b'\x3b',
  ]
  Bytes::makei(raw.length(), fn(i) { raw[i] })
}

///|
test "image probe and format name" {
  let png = test_png_bytes()
  let info = @kit.image_probe(png).unwrap()
  inspect(info.width, content="2")
  inspect(info.height, content="2")
  inspect(info.frames >= 1, content="true")
  inspect(@kit.image_format_name(info.format).unwrap(), content="png")
  inspect(@kit.image_format_name(9999) is None, content="true")
  inspect(@kit.image_probe(Bytes::make(4, b'\x00')) is None, content="true")
  inspect(@kit.image_probe_file("no_such_file_kit_test.png") is None, content="true")
  inspect(@kit.image_info("no_such_file_kit_test.png") is None, content="true")
}

///|
test "imbuf decode, size, pixels and rgba" {
  let png = test_png_bytes()
  let ib = @kit.ImBuf::decode(png).unwrap()
  inspect(ib.size() == (2, 2), content="true")
  inspect(ib.frames(), content="1")
  inspect(ib.loops(), content="0")
  inspect(ib.delay(0), content="0")
  let _ = ib.format()
  let px = ib.pixels(0).unwrap()
  inspect(px.length(), content="16")
  // top-left pixel is opaque red: premultiplied 0xAARRGGBB -> bytes B,G,R,A
  inspect(px[0].to_int(), content="0")
  inspect(px[1].to_int(), content="0")
  inspect(px[2].to_int(), content="255")
  inspect(px[3].to_int(), content="255")
  let rgba = ib.rgba(0).unwrap()
  inspect(rgba.length(), content="16")
  inspect(rgba[0].to_int(), content="255")
  inspect(rgba[1].to_int(), content="0")
  inspect(rgba[2].to_int(), content="0")
  inspect(rgba[3].to_int(), content="255")
  // second pixel top row is green
  inspect(rgba[5].to_int(), content="255")
  // decode with a max size never upscales
  let small = @kit.ImBuf::decode(png, max_w=1, max_h=1).unwrap()
  let (sw, sh) = small.size()
  inspect(sw <= 1 && sh <= 1, content="true")
  inspect(small.free(), content="true")
  inspect(small.free(), content="false")
  inspect(ib.free(), content="true")
  inspect(@kit.ImBuf::decode(Bytes::make(4, b'\x00')) is None, content="true")
}

///|
test "imbuf from_rgba roundtrip and borrowed-free no-op" {
  let raw : FixedArray[Byte] = [b'\xff', b'\x00', b'\x00', b'\xff']
  let rgba : Bytes = Bytes::makei(4, fn(i) { raw[i] })
  let ib = @kit.ImBuf::from_rgba(rgba, 1, 1).unwrap()
  inspect(ib.size() == (1, 1), content="true")
  let px = ib.pixels(0).unwrap()
  // straight red premultiplied to 0xFFFF0000 -> bytes 00 00 FF FF
  inspect(px[2].to_int(), content="255")
  inspect(px[3].to_int(), content="255")
  inspect(@kit.ImBuf::from_rgba(rgba, 0, 1) is None, content="true")
  inspect(@kit.ImBuf::from_argb(px, 1, 1).unwrap().size() == (1, 1), content="true")
  inspect(ib.free(), content="true")
}

///|
test "image cache controls" {
  @kit.image_set_budget(4UL * 1024UL * 1024UL)
  @kit.image_set_threads(1)
  @kit.image_set_notify(Some(fn() {}))
  @kit.image_set_notify(None)
  let n = @kit.image_poll()
  inspect(n >= 0, content="true")
  let st = @kit.image_stats()
  inspect(st.budget > 0UL, content="true")
  inspect(st.entries >= 0, content="true")
  inspect(st.decode_ms >= 0.0, content="true")
  @kit.image_prefetch("no_such_file_kit_test.png", 16, 16)
  @kit.image_forget(0UL)
  @kit.image_clear_cache()
}

///|
test "animated gif frames step through AnimFrames" {
  let gif = test_gif_bytes()
  // a still PNG is not an animation
  inspect(@kit.AnimFrames::open(test_png_bytes()) is None, content="true")
  let anim = @kit.AnimFrames::open(gif).unwrap()
  let (frames, w, h, loops) = anim.info()
  inspect(frames, content="2")
  inspect(w, content="2")
  inspect(h, content="2")
  inspect(loops, content="0")
  let (f1, d1) = anim.next().unwrap()
  inspect(f1.size() == (2, 2), content="true")
  inspect(d1 > 0, content="true")
  let px1 = f1.pixels(0).unwrap()
  // frame 1 is filled with the first palette colour (red, premultiplied)
  inspect(px1[2].to_int(), content="255")
  inspect(px1[3].to_int(), content="255")
  inspect(f1.free(), content="true")
  let (f2, d2) = anim.next().unwrap()
  let px2 = f2.pixels(0).unwrap()
  inspect(px2.length(), content="16")
  inspect(px2[3].to_int(), content="255")
  inspect(d2 > 0, content="true")
  inspect(f2.free(), content="true")
  inspect(anim.free(), content="true")
  inspect(anim.free(), content="false")
}

///|
test "node image renders pixels" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let img = @kit.Node::new(@kit.NodeKind::Image).unwrap()
  img.geom_set_manager(@kit.GeomManager::Pack)
  img.geom_set("fill", 1.0)
  img.geom_set("expand", 1.0)
  let _ = root.add(img)
  let raw : FixedArray[Byte] = [
    b'\xff', b'\x00', b'\x00', b'\xff', b'\x00', b'\xff', b'\x00', b'\xff', b'\x00', b'\x00',
    b'\xff', b'\xff', b'\xff', b'\xff', b'\xff', b'\xff',
  ]
  let rgba : Bytes = Bytes::makei(16, fn(i) { raw[i] })
  img.set_image(rgba, 2, 2)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(30, 30).unwrap()
  inspect(ctx.render(raster, 30, 30, full=true) > 0, content="true")
  let px = raster.pixels().unwrap()
  let mut lit = 0
  for i = 0; i < px.length(); i = i + 1 {
    if px[i] != b'\x00' {
      lit = lit + 1
    }
  }
  inspect(lit > 10, content="true")
  // a decoded ImBuf can be borrowed by the node too
  let ib = @kit.ImBuf::decode(test_png_bytes()).unwrap()
  img.set_imbuf(ib)
  img.set_image_frame(0)
  img.set_image_source("no_such_file_kit_test.png", fit=@kit.Fit::Contain)
  inspect(ctx.render(raster, 30, 30, full=true) >= 0, content="true")
  let _ = ctx.free()
  let _ = raster.free()
  let _ = root.free()
  @bui.text_sync()
}
