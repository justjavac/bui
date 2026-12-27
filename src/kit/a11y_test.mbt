// Tests for a11y.mbt (C: BK_a11y_supported/wanted/set_subtree/tree/action,
// BKA11yNode, BKA11yRequest, BK_ROLE_*, BK_A11Y_*).

///|
test "a11y node and request builders" {
  let n = @kit.A11yNode::new(
    id=7UL,
    parent=-1,
    role=@bui.BK_ROLE_WINDOW,
    name="Main window",
  ).with_rect(0.0, 0.0, 320.0, 200.0).with_level(1).with_flags(
    @bui.BK_A11Y_FOCUSABLE,
  ).with_description("desc").with_value("v")
  inspect(n.id, content="7")
  inspect(n.parent, content="-1")
  inspect(n.role, content="1")
  inspect(n.name, content="Main window")
  inspect(n.description, content="desc")
  inspect(n.value, content="v")
  inspect(n.level, content="1")
  inspect(n.flags, content="1")
  inspect(n.w, content="320")
  inspect(n.widget is None, content="true")
  let req = @kit.A11yRequest::new(7UL, @bui.BK_A11Y_SET_VALUE, text="hello")
  inspect(req.id, content="7")
  inspect(req.action, content="2")
  match req.text {
    Some(t) => inspect(t, content="hello")
    None => inspect("none", content="some")
  }
  inspect(req.num, content="0")
}

///|
test "a11y subtree contract follows the build feature" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let nodes : Array[@kit.A11yNode] = [
    @kit.A11yNode::new(id=1UL, parent=-1, role=@bui.BK_ROLE_WINDOW, name="W"),
    @kit.A11yNode::new(id=2UL, parent=0, role=@bui.BK_ROLE_BUTTON, name="OK").with_flags(
      @bui.BK_A11Y_FOCUSABLE | @bui.BK_A11Y_CLICKABLE,
    ),
  ]
  // without the a11y feature the call reports false; with it the nodes are valid
  inspect(@kit.a11y_set_subtree(root, nodes) == @kit.a11y_supported(), content="true")
  inspect(@kit.a11y_wanted(root), content="false")
  // removing the subtree is always accepted
  let ok = @kit.a11y_set_subtree(root, [])
  inspect(ok == @kit.a11y_supported(), content="true")
  let ctx = @kit.Context::new(root)
  match @kit.a11y_tree(ctx, "Kit Test") {
    Some((tree, _focus)) => inspect(tree.length() >= 0, content="true")
    None => inspect("none", content="some")
  }
  let req = @kit.A11yRequest::new(1UL, @bui.BK_A11Y_CLICK)
  inspect(@kit.a11y_action(ctx, req), content="false")
  let _ = ctx.free()
  let _ = root.free()
  @bui.text_sync()
}

///|
test "a11y action events with no request decode to RefNone" {
  let n = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let ev = @kit.Event::decode(n.raw(), @bui.BK_EV_A11Y_ACTION, 0UL, 0.0, 0.0)
  inspect(ev.a11y() is None, content="true")
  match ev.ref {
    @kit.EventRef::RefNone => inspect("none", content="none")
    _ => inspect("other", content="none")
  }
  let _ = n.free()
  @bui.text_sync()
}

///|
test "a11y SET_VALUE numeric num and explicit empty text when supported" {
  if @kit.a11y_supported() {
    let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
    let _ = root.set_num("padding", 0.0)
    let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
    let _ = slider.set_num("min", 0.0)
    let _ = slider.set_num("max", 100.0)
    let _ = slider.set_num("value", 10.0)
    slider.geom_set_manager(@kit.GeomManager::Pack)
    slider.geom_set("fill", 1.0)
    let txt = @kit.Node::new(@kit.NodeKind::Text).unwrap()
    let _ = txt.set_str("value", "initial")
    txt.geom_set_manager(@kit.GeomManager::Pack)
    txt.geom_set("fill", 1.0)
    let _ = root.add(slider)
    let _ = root.add(txt)
    let ctx = @kit.Context::new(root)
    let raster = @kit.Raster::new(240, 120).unwrap()
    let _ = ctx.render(raster, 240, 120, full=true)
    let mut slider_id = 0UL
    let mut text_id = 0UL
    match @kit.a11y_tree(ctx, "Kit A11y Test") {
      Some((nodes, _focus)) => {
        for i = 0; i < nodes.length(); i = i + 1 {
          if nodes[i].role == @bui.BK_ROLE_SLIDER {
            slider_id = nodes[i].id
          }
          if nodes[i].role == @bui.BK_ROLE_TEXT_INPUT {
            text_id = nodes[i].id
          }
        }
      }
      None => ()
    }
    assert_true(slider_id != 0UL)
    assert_true(text_id != 0UL)

    let num_req = @kit.A11yRequest::new(slider_id, @bui.BK_A11Y_SET_VALUE, num=70.0)
    assert_true(num_req.text is None)
    assert_true(@kit.a11y_action(ctx, num_req))
    assert_eq(slider.get_num("value"), 70.0)

    let clear_req = @kit.A11yRequest::new(text_id, @bui.BK_A11Y_SET_VALUE, text="")
    match clear_req.text {
      Some(s) => assert_eq(s, "")
      None => assert_true(false)
    }
    assert_true(@kit.a11y_action(ctx, clear_req))
    match txt.get_str("value") {
      Some(s) => assert_eq(s, "")
      None => assert_true(false)
    }

    assert_true(ctx.free())
    assert_true(raster.free())
    assert_true(root.free())
    @bui.text_sync()
  }
}
