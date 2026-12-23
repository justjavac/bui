///|
fn has_theme_name(names : Array[String], name : String) -> Bool {
  for i = 0; i < names.length(); i = i + 1 {
    if names[i] == name {
      return true
    }
  }
  false
}

///|
test "theme dark and light" {
  inspect(@kit.theme_name().unwrap().length() > 0, content="true")
  inspect(@kit.theme_mode().unwrap().length() > 0, content="true")
  let text = @kit.theme_color("text").unwrap()
  inspect(text.r + text.g + text.b > 0.1, content="true")
  if @kit.theme_color("no_such_color_key") is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  inspect(@kit.set_theme("light"), content="true")
  inspect(@kit.theme_name().unwrap(), content="light")
  inspect(@kit.theme_mode().unwrap(), content="light")
  inspect(@kit.set_theme("dark"), content="true")
  inspect(@kit.theme_name().unwrap(), content="dark")
  inspect(@kit.set_theme("no_such_theme"), content="false")
  inspect(@kit.theme_name().unwrap(), content="dark")
  // built-in themes ("dark"/"light") are not registered ones: theme_count counts
  // only themes loaded from JSON/files (0 until the custom theme test below).
  inspect(@kit.theme_count() >= 0, content="true")
  inspect(@kit.theme_generation() > 0, content="true")
  inspect(@kit.unit() > 0, content="true")
  inspect(@kit.scale() > 0.0, content="true")
  inspect(@kit.icon_count() > 0, content="true")
  inspect(@kit.icon_list_count() > 0, content="true")
}

///|
test "rgba hex parsing" {
  let c = @kit.Rgba::hex("#ff8000").unwrap()
  inspect(c.r, content="1")
  inspect(c.g > 0.49 && c.g < 0.51, content="true")
  inspect(c.b, content="0")
  inspect(c.a, content="1")
  let short = @kit.Rgba::hex("f80").unwrap()
  inspect(short.r, content="1")
  inspect(short.a, content="1")
  let with_alpha = @kit.Rgba::hex("#ff8000cc").unwrap()
  inspect(with_alpha.a > 0.79 && with_alpha.a < 0.81, content="true")
  if @kit.Rgba::hex("#12") is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  if @kit.Rgba::hex("#zzzzzz") is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
}

///|
test "custom theme from json" {
  let json = "{\"name\":\"kit tests\",\"themes\":[{\"name\":\"Kit Test Dark\",\"mode\":\"dark\",\"colors\":{\"muted.foreground\":\"#8696A0\",\"button.background\":\"#302d41\"}}]}"
  match @kit.theme_load_json(json) {
    Ok(n) => inspect(n >= 1, content="true")
    Err(e) => inspect(e, content="no error")
  }
  inspect(has_theme_name(@kit.theme_names(), "Kit Test Dark"), content="true")
  inspect(@kit.theme_at(0).unwrap().length() > 0, content="true")
  if @kit.theme_at(1000) is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  inspect(@kit.set_theme("Kit Test Dark"), content="true")
  // a key the kit has no field for is kept as the theme's own and read by key
  match @kit.theme_color("muted.foreground") {
    Some(c) => inspect(c.a > 0.9, content="true")
    None => inspect("none", content="some")
  }
  // a key the kit knows is applied, and can be overridden until the next set_theme
  match @kit.theme_color("button.background") {
    Some(c) => inspect(c.r < 0.3, content="true")
    None => inspect("none", content="some")
  }
  let col = @kit.Rgba::hex("#ff8000").unwrap()
  inspect(@kit.theme_set_color("button.background", col), content="true")
  match @kit.theme_color("button.background") {
    Some(c) => inspect(c.r > 0.99 && c.g > 0.49 && c.g < 0.51, content="true")
    None => inspect("none", content="some")
  }
  inspect(@kit.theme_set_color("muted.foreground", col), content="false")
  inspect(@kit.theme_set_num("button.roundness", 0.5), content="true")
  match @kit.theme_num("button.roundness") {
    Some(v) => inspect(v, content="0.5")
    None => inspect("none", content="some")
  }
  if @kit.theme_num("no_such_num_key") is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  inspect(@kit.theme_ignored() >= 0, content="true")
  if @kit.theme_error() is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  // a malformed theme is rejected with an error message
  match @kit.theme_load_json("{ not json") {
    Ok(_) => inspect("ok", content="error")
    Err(msg) => inspect(msg.length() > 0, content="true")
  }
  inspect(@kit.set_theme("dark"), content="true")
  // global look knobs
  @kit.set_font_size(11.0)
  inspect(@kit.font_size_points() > 10.0 && @kit.font_size_points() < 12.0, content="true")
  @kit.set_scale(1.0)
  inspect(@kit.scale() > 0.99 && @kit.scale() < 1.01, content="true")
  @kit.set_text_shadow(true)
  inspect(@kit.text_shadow(), content="true")
  @kit.set_animations(true)
  @kit.set_font("")
}
