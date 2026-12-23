///|
test "headless render (M0 probe)" {
  let root = @bui.node_new("frame").unwrap()
  let btn = @bui.node_new("button").unwrap()
  inspect(@bui.set_str(btn, "text", "Apply"), content="1")
  inspect(@bui.node_add(root, btn, -1), content="1")
  @bui.geom_set_manager(btn, @bui.BK_GEOM_PACK)
  let ctx = @bui.context_new(root).unwrap()
  let r = @bui.raster_create(200, 80).unwrap()
  let regions = @bui.render(ctx, r, 200, 80, 1)
  inspect(regions > 0, content="true")
  inspect(@bui.raster_width(r), content="200")
  inspect(@bui.raster_height(r), content="80")
  @bui.raster_free(r)
  @bui.context_free(ctx)
  @bui.node_free(root)
}

///|
test "theme probe" {
  let rgba : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  inspect(@bui.theme_color("text", rgba), content="1")
  inspect(rgba[0] + rgba[1] + rgba[2] > 0.0, content="true")
  if @bui.theme_name() is Some(name) {
    inspect(name.length() > 0, content="true")
  } else {
    inspect("none", content="some")
  }
  inspect(@bui.theme_mode().unwrap().length() > 0, content="true")
}

///|
test "text probe" {
  inspect(@bui.text_native(), content="1")
  let w : FixedArray[Float] = [0.0]
  inspect(@bui.text_measure("", 0, 16.0, "Hello", 5, w), content="1")
  inspect(w[0] > 0.0, content="true")
  let w2 : FixedArray[Float] = [0.0]
  inspect(@bui.text_measure("", 0, 16.0, "你好", 6, w2), content="1")
  inspect(w2[0] > 0.0, content="true")
  inspect(@bui.text_width("Hello", 5) > 0.0, content="true")
  @bui.text_sync()
}

///|
test "struct boxes" {
  let e = @bui.Ease::new()
  @bui.Ease::set_p(e, 0, 0.25)
  inspect(@bui.Ease::get_p(e, 0), content="0.25")
  inspect(@bui.Ease::get_p(e, 4), content="0")
  let spring = @bui.spring_default()
  inspect(@bui.Spring::get_stiffness(spring) > 0.0, content="true")
  let vars = @bui.motion_vars_default()
  inspect(@bui.MotionVars::get_duration(vars) > 0.0, content="true")
  let nested = @bui.MotionVars::get_ease(vars)
  // GSAP's default ease power1.out (quad, mode out): kind = BK_EASE_POWER(1), mode = BK_EASE_OUT(1), p[0] = 2
  inspect(@bui.Ease::get_kind(nested), content="1")
  inspect(@bui.Ease::get_p(nested, 0), content="2")
}
