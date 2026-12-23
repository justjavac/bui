// Ownership hardening tests: freeing an ancestor invalidates the boxes of every
// descendant it frees (no stale finalizer can double free), and tree items are
// reference counted through BUI's `ref` hooks.

///|
test "node boxes are invalidated when an ancestor frees them" {
  let root = @bui.node_new("frame").unwrap()
  let child = @bui.node_new("button").unwrap()
  let grand = @bui.node_new("label").unwrap()
  inspect(@bui.node_add(root, child, -1), content="1")
  inspect(@bui.node_add(child, grand, -1), content="1")
  inspect(child.is_owned(), content="true")
  inspect(grand.is_owned(), content="true")
  @bui.node_free(root)
  // the whole subtree is gone: descendant boxes must be dead and no-ops
  inspect(root.is_owned(), content="false")
  inspect(child.is_owned(), content="false")
  inspect(grand.is_owned(), content="false")
  inspect(@bui.node_child_count(child), content="0")
  match @bui.node_type(child) {
    Some(t) => inspect(t, content="")
    None => inspect("none", content="none")
  }
  // freeing them again is a no-op
  @bui.node_free(child)
  @bui.node_free(grand)
  @bui.text_sync()
}

///|
test "freeing a child detaches it from its parent" {
  let root = @bui.node_new("frame").unwrap()
  let child = @bui.node_new("button").unwrap()
  inspect(@bui.node_add(root, child, -1), content="1")
  inspect(@bui.node_child_count(root), content="1")
  @bui.node_free(child)
  inspect(child.is_owned(), content="false")
  // freeing a node detaches it from its parent's child list
  inspect(@bui.node_child_count(root), content="0")
  inspect(@bui.node_child(root, 0) is None, content="true")
  @bui.node_free(root)
  @bui.text_sync()
}

///|
test "tree items are reference counted through ref hooks" {
  let root = @bui.tree_item_new("root", 0).unwrap()
  let child = @bui.tree_item_new("child", 1).unwrap()
  let leaf = @bui.tree_item_new("leaf", 2).unwrap()
  @bui.tree_item_add(root, child)
  @bui.tree_item_add(child, leaf)
  inspect(@bui.tree_item_child_count(root), content="1")
  inspect(@bui.tree_item_child_count(child), content="1")
  // dropping the parent box frees `root` and releases its holds: the child is
  // still owned by its own box, detached, and intact
  @bui.tree_item_free(root)
  inspect(root.is_owned(), content="false")
  inspect(child.is_owned(), content="true")
  inspect(@bui.tree_item_parent(child) is None, content="true")
  match @bui.tree_item_label(child) {
    Some(l) => inspect(l, content="child")
    None => inspect("none", content="none")
  }
  inspect(@bui.tree_item_child_count(child), content="1")
  @bui.tree_item_free(child)
  inspect(child.is_owned(), content="false")
  // `leaf` is still held by its own box: freeing `child` only released the
  // parent's hold, so it is detached and intact until its box is dropped too
  inspect(leaf.is_owned(), content="true")
  inspect(@bui.tree_item_parent(leaf) is None, content="true")
  @bui.tree_item_free(leaf)
  inspect(leaf.is_owned(), content="false")
  @bui.text_sync()
}

///|
test "dropping a child box keeps the item alive under its parent" {
  let root = @bui.tree_item_new("root", 0).unwrap()
  let child = @bui.tree_item_new("child", 0).unwrap()
  @bui.tree_item_add(root, child)
  @bui.tree_item_free(child)
  inspect(child.is_owned(), content="false")
  inspect(@bui.tree_item_child_count(root), content="1")
  let borrowed = @bui.tree_item_child(root, 0).unwrap()
  match @bui.tree_item_label(borrowed) {
    Some(l) => inspect(l, content="child")
    None => inspect("none", content="none")
  }
  // the tree keeps its own hold: freeing the root frees the surviving child
  @bui.tree_item_free(root)
  inspect(@bui.tree_item_child_count(root), content="0")
  @bui.text_sync()
}

///|
test "raw ref tokens from bindings are ignored by the ref hooks" {
  // installing the hooks must not break BK_bind / menu tokens, which pass
  // small integers through `void *ref` to retain/release
  let root = @bui.node_new("frame").unwrap()
  let ctx = @bui.context_new(root).unwrap()
  @bui.bind(ctx, "ctrl+s", 7)
  @bui.context_free(ctx)
  inspect(root.is_owned(), content="true")
  @bui.node_free(root)
  @bui.text_sync()
}

///|
test "repeated create/add/free cycles stay sound" {
  for i = 0; i < 2000; i = i + 1 {
    let root = @bui.node_new("frame").unwrap()
    let a = @bui.node_new("button").unwrap()
    let b = @bui.node_new("label").unwrap()
    let _ = @bui.node_add(root, a, -1)
    let _ = @bui.node_add(a, b, -1)
    @bui.node_free(root)
    if i == 0 {
      inspect(a.is_owned(), content="false")
    }
  }
  @bui.text_sync()
}
