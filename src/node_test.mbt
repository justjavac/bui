///|
test "version" {
  inspect(@bui.version(), content="600")
  let s = @bui.version_string()
  if s is None {
    inspect("none", content="some")
  }
  inspect(s.unwrap().length() > 0, content="true")
}

///|
test "node basics" {
  let root = @bui.node_new("frame").unwrap()
  inspect(@bui.node_type(root).unwrap(), content="frame")
  inspect(@bui.node_child_count(root), content="0")
  let btn = @bui.node_new("button").unwrap()
  inspect(@bui.set_str(btn, "text", "Apply"), content="1")
  inspect(@bui.node_add(root, btn, -1), content="1")
  inspect(@bui.node_child_count(root), content="1")
  let child = @bui.node_child(root, 0).unwrap()
  inspect(@bui.node_type(child).unwrap(), content="button")
  inspect(@bui.get_str(child, "text").unwrap(), content="Apply")
  if @bui.node_child(root, 5) is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  // freeing a borrowed child handle is a documented no-op; the node stays
  @bui.node_free(child)
  inspect(@bui.node_child_count(root), content="1")
  @bui.node_free(root)
}

///|
test "node with unknown type" {
  if @bui.node_new("no_such_kind") is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
}
