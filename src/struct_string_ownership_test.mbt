// Ownership and string lifetime tests for tracked value-struct string setters
// and A11yRequest::get_text_opt NULL vs empty-string semantics.

///|
test "Stagger string setters free tracked strings and compute exact offsets" {
  let s = @bui.Stagger::new()
  s.set_each(0.05)
  assert_eq(s.from_str(), "")
  assert_eq(s.axis_str(), "")
  for i = 0; i < 100; i = i + 1 {
    if i % 2 == 0 {
      s.set_from_str("center")
      s.set_axis_str("y")
    } else {
      s.set_from_str("edges")
      s.set_axis_str("x")
    }
  }
  assert_eq(s.from_str(), "edges")
  assert_eq(s.axis_str(), "x")
  s.set_axis_str("x-custom")
  assert_eq(s.axis_str(), "x-custom")
  s.set_from_str("")
  assert_eq(s.from_str(), "")
  s.set_from_str("edges")
  s.set_axis_str("x")

  let reference = @bui.Stagger::new()
  reference.set_each(0.05)
  reference.set_from_str("edges")
  reference.set_axis_str("x")

  let o1 : FixedArray[Double] = FixedArray::make(8, 0.0)
  let o2 : FixedArray[Double] = FixedArray::make(8, 0.0)
  let o3 : FixedArray[Double] = FixedArray::make(8, 0.0)
  @bui.stagger(s, 8, o1)
  @bui.stagger(reference, 8, o2)
  @bui.stagger_strings(reference, "edges", "x", 8, o3)
  let mut any_nonzero = false
  for i = 0; i < 8; i = i + 1 {
    assert_eq(o1[i], o2[i])
    assert_eq(o1[i], o3[i])
    if o1[i] != 0.0 {
      any_nonzero = true
    }
  }
  assert_true(any_nonzero)
}

///|
test "A11yNode string setters track and return latest UTF-8 strings on all boxes" {
  for k = 0; k < 2; k = k + 1 {
    let n = if k == 0 { @bui.A11yNode::new() } else { @bui.a11y_node_new_strings() }
    assert_eq(n.get_name(), "")
    assert_eq(n.get_description(), "")
    assert_eq(n.get_value(), "")
    for i = 0; i < 100; i = i + 1 {
      let name = "按钮_" + i.to_string()
      let desc = "description " + i.to_string() + " text"
      let val = "value-" + i.to_string()
      n.set_name(name)
      n.set_description(desc)
      n.set_value(val)
      assert_eq(n.get_name(), name)
      assert_eq(n.get_description(), desc)
      assert_eq(n.get_value(), val)
    }
    n.set_name("")
    assert_eq(n.get_name(), "")
  }
}

///|
test "A11yRequest get_text_opt distinguishes NULL from empty string and leaks none" {
  let req = @bui.A11yRequest::new()
  assert_true(req.get_text_opt() is None)
  assert_eq(req.get_text(), "")
  req.set_text("")
  assert_eq(req.get_text_opt(), Some(""))
  assert_eq(req.get_text(), "")
  req.set_text("abc")
  assert_eq(req.get_text_opt(), Some("abc"))
  req.set_text("def")
  assert_eq(req.get_text_opt(), Some("def"))
  assert_eq(req.get_text(), "def")

  for k = 0; k < 2; k = k + 1 {
    let r = if k == 0 {
      @bui.A11yRequest::new()
    } else {
      @bui.a11y_request_new_strings()
    }
    assert_true(r.get_text_opt() is None)
    assert_eq(r.get_text(), "")
    for i = 0; i < 100; i = i + 1 {
      let s = "payload_" + i.to_string() + "_文本"
      r.set_text(s)
      assert_eq(r.get_text_opt(), Some(s))
      assert_eq(r.get_text(), s)
    }
  }
}

///|
test "WidgetDraw and ImeEvent string setters overwrite without leaking" {
  let wd = @bui.WidgetDraw::new()
  for i = 0; i < 100; i = i + 1 {
    let t = "label_" + i.to_string()
    let t2 = "value_" + i.to_string()
    wd.set_text(t)
    wd.set_text2(t2)
    assert_eq(wd.get_text(), t)
    assert_eq(wd.get_text2(), t2)
  }
  wd.set_text("")
  wd.set_text2("")
  assert_eq(wd.get_text(), "")
  assert_eq(wd.get_text2(), "")

  let ev = @bui.ImeEvent::new()
  for i = 0; i < 100; i = i + 1 {
    let r = "commit_" + i.to_string()
    let c = "合成_" + i.to_string()
    ev.set_result(r)
    ev.set_composite(c)
    assert_eq(ev.get_result(), r)
    assert_eq(ev.get_composite(), c)
  }
}
