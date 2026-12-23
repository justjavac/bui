// Tests for gpu.mbt and effect.mbt (C: BUI_gpu_* 8, BUI_texture_* 4,
// BUI_target_create, BUI_effect_*, BUI_raster_effect*, BUI_raster_gpu_*).

///|
test "gpu api and adapter enums round-trip" {
  inspect(@kit.GpuApi::Default.to_int(), content="0")
  inspect(@kit.GpuApi::D3D11.to_int(), content="1")
  inspect(@kit.GpuApi::D3D12.to_int(), content="2")
  inspect(@kit.GpuApi::OpenGL.to_int(), content="3")
  for i = 0; i <= 3; i = i + 1 {
    inspect(@kit.GpuApi::from_int(i).to_int(), content=i.to_string())
  }
  inspect(@kit.GpuAdapter::Default.to_int(), content="0")
  inspect(@kit.GpuAdapter::HighPerformance.to_int(), content="1")
  match @kit.GpuAdapter::from_int(9) {
    @kit.GpuAdapter::Default => inspect("default", content="default")
    _ => inspect("other", content="default")
  }
}

///|
test "gpu settings set and read back" {
  let was_default = @kit.gpu_default()
  @kit.gpu_set_default(!was_default)
  inspect(@kit.gpu_default() == !was_default, content="true")
  @kit.gpu_set_default(was_default)
  @kit.gpu_set_api(@kit.GpuApi::D3D11)
  inspect(@kit.gpu_api().to_int(), content="1")
  @kit.gpu_set_api(@kit.GpuApi::D3D12)
  inspect(@kit.gpu_api().to_int(), content="2")
  @kit.gpu_set_api(@kit.GpuApi::Default)
  let api = @kit.gpu_api()
  inspect(api.to_int() >= 0 && api.to_int() <= 3, content="true")
  @kit.gpu_set_adapter(@kit.GpuAdapter::HighPerformance)
  inspect(@kit.gpu_adapter().to_int(), content="1")
  @kit.gpu_set_adapter(@kit.GpuAdapter::Default)
  inspect(@kit.gpu_adapter().to_int(), content="0")
  let slug = @kit.gpu_slug()
  @kit.gpu_set_slug(!slug)
  inspect(@kit.gpu_slug() == !slug, content="true")
  @kit.gpu_set_slug(slug)
}

///|
test "texture lifecycle" {
  // transparent texture (NULL data)
  let tex = @kit.Texture::new(4, 4).unwrap()
  match tex.size() {
    Some((w, h)) => {
      inspect(w, content="4")
      inspect(h, content="4")
    }
    None => inspect("none", content="some")
  }
  // premultiplied 0xAARRGGBB pixels: 2x2 red
  let px : Bytes = b"\xff\x00\x00\xff\xff\x00\x00\xff\xff\x00\x00\xff\xff\x00\x00\xff"
  inspect(tex.update(0, 0, 2, 2, px), content="true")
  let tex2 = @kit.Texture::new(2, 2, rgba=px).unwrap()
  inspect(tex2.id() > 0, content="true")
  inspect(@kit.Texture::from_id(0) is None, content="true")
  inspect(@kit.Texture::from_id(tex2.id()).unwrap().id() == tex2.id(), content="true")
  tex2.free()
  match tex2.size() {
    Some(_) => inspect("some", content="none")
    None => inspect("none", content="none")
  }
  inspect(@kit.Texture::new(0, 4) is None, content="true")
  tex.free()
  @bui.text_sync()
}

///|
test "render target contract on a software raster" {
  let r = @kit.Raster::new(32, 32).unwrap()
  inspect(r.is_gpu(), content="false")
  inspect(r.gpu_api().to_int(), content="0")
  inspect(r.gpu_pending(), content="false")
  inspect(r.gpu_poll(), content="false")
  r.gpu_release()
  match @kit.Target::new(16, 16) {
    Some(t) => {
      inspect(t.id() > 0, content="true")
      inspect(t.as_texture().id() == t.id(), content="true")
      // no GPU: clearing the target cannot be done and reports false
      inspect(r.target_clear(t, @kit.Rgba::rgb(1.0, 0.0, 0.0)), content="false")
      t.free()
    }
    None => {
      // a CPU-only build may refuse to create targets outright
      inspect("none", content="none")
    }
  }
  let _ = r.free()
  @bui.text_sync()
}

///|
test "effect creation, error text and fallback on the software raster" {
  // bad arguments are rejected up front
  match @kit.Effect::new("bad", "") {
    Ok(_) => inspect("ok", content="err")
    Err(msg) => inspect(msg.length() > 0, content="true")
  }
  let src = "vec4 effect(vec2 p) { return vec4(1.0, 0.0, 0.0, 1.0); }"
  match @kit.Effect::new("const red", src, inputs=0, floats=2) {
    Ok(eff) => {
      inspect(eff.id() > 0, content="true")
      match eff.error() {
        Some(_) => inspect("some", content="some")
        None => inspect("none", content="some")
      }
      let r = @kit.Raster::new(32, 32).unwrap()
      let tex = @kit.Texture::new(2, 2).unwrap()
      let drawn = r.effect(
        eff,
        0.0,
        0.0,
        32.0,
        32.0,
        inputs=[tex],
        floats=[0.5, 0.25],
      )
      // software raster: nothing drawn, the caller draws its fallback
      inspect(drawn, content="false")
      match @kit.Target::new(8, 8) {
        Some(t) => {
          inspect(r.effect_to(t, eff, inputs=[tex], floats=[0.0]), content="false")
          t.free()
        }
        None => ()
      }
      eff.free()
      inspect(eff.error() is None, content="true")
      tex.free()
      let _ = r.free()
    }
    Err(msg) => inspect(msg, content="")
  }
  @bui.text_sync()
}
