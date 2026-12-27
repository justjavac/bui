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

///|
test "node_free detaches an attached context header safely" {
  let root = @bui.node_new("frame").unwrap()
  let header = @bui.node_new("frame").unwrap()
  let hlabel = @bui.node_new("label").unwrap()
  let _ = @bui.node_add(header, hlabel, -1)
  let ctx = @bui.context_new(root).unwrap()
  @bui.context_set_header(ctx, Some(header))
  let root_addr = @bui.node_addr(root)
  match @bui.context_root(ctx) {
    Some(r) => assert_eq(@bui.node_addr(r), root_addr)
    None => assert_true(false)
  }
  // free the attached header directly: ctx->header detached and ctx->root kept
  @bui.node_free(header)
  assert_eq(header.is_owned(), false)
  assert_eq(hlabel.is_owned(), false)
  assert_eq(@bui.node_addr(header), 0UL)
  match @bui.context_root(ctx) {
    Some(r) => assert_eq(@bui.node_addr(r), root_addr)
    None => assert_true(false)
  }
  let r = @bui.raster_create(200, 80).unwrap()
  let regions = @bui.render(ctx, r, 200, 80, 1)
  assert_true(regions >= 0)
  @bui.raster_free(r)
  @bui.context_free(ctx)
  assert_eq(root.is_owned(), true)

  // freeing a context root still clears ctx->root
  let ctx2_root = @bui.node_new("frame").unwrap()
  let ctx2 = @bui.context_new(ctx2_root).unwrap()
  assert_true(@bui.context_root(ctx2) is Some(_))
  @bui.node_free(ctx2_root)
  assert_true(@bui.context_root(ctx2) is None)
  @bui.context_free(ctx2)
  @bui.text_sync()

  // header still alive at context_free is not freed and remains safe to free later
  let root3 = @bui.node_new("frame").unwrap()
  let header3 = @bui.node_new("frame").unwrap()
  let ctx3 = @bui.context_new(root3).unwrap()
  @bui.context_set_header(ctx3, Some(header3))
  @bui.context_free(ctx3)
  assert_eq(header3.is_owned(), true)
  @bui.node_free(header3)
  assert_eq(header3.is_owned(), false)
  @bui.node_free(root3)
  @bui.text_sync()
}

///|
test "borrowed TreeItem boxes are invalidated when last item hold frees item" {
  let root = @bui.tree_item_new("root", 0).unwrap()
  let child = @bui.tree_item_new("child", 0).unwrap()
  @bui.tree_item_add(root, child)
  @bui.tree_item_free(child)
  assert_eq(child.is_owned(), false)
  assert_eq(@bui.tree_item_child_count(root), 1)
  let borrowed = @bui.tree_item_child(root, 0).unwrap()
  assert_eq(borrowed.is_owned(), false)
  assert_eq(@bui.tree_item_label(borrowed), Some("child"))
  // explicit free on a borrowed box is a no-op and keeps it tracked and valid
  @bui.tree_item_free(borrowed)
  assert_eq(@bui.tree_item_label(borrowed), Some("child"))
  // releasing the root's last hold frees the surviving child via ref hooks
  @bui.tree_item_free(root)
  assert_eq(root.is_owned(), false)
  assert_eq(@bui.tree_item_label(borrowed), None)
  assert_eq(@bui.tree_item_child_count(borrowed), 0)
  assert_true(@bui.tree_item_child(borrowed, 0) is None)
  @bui.tree_item_set_label(borrowed, "after-free")
  assert_eq(@bui.tree_item_label(borrowed), None)
  @bui.tree_item_free(borrowed)
  assert_eq(borrowed.is_owned(), false)
  @bui.text_sync()
}

///|
test "tree_item_free recovers internal ref record when it->ref overwritten" {
  let root = @bui.tree_item_new("root_ov", 0).unwrap()
  let child = @bui.tree_item_new("child_ov", 0).unwrap()
  @bui.tree_item_add(root, child)
  @bui.tree_item_set_ref(child, 0UL)
  // dropping child box must release only its own hold: parent still owns an item
  @bui.tree_item_free(child)
  assert_eq(child.is_owned(), false)
  assert_eq(@bui.tree_item_child_count(root), 1)
  let borrowed = @bui.tree_item_child(root, 0).unwrap()
  assert_eq(@bui.tree_item_label(borrowed), Some("child_ov"))
  // child->ref is NULL now, so freeing root raw-frees child directly: the
  // TreeItem box tracking table must still null borrowed boxes of child
  @bui.tree_item_free(root)
  assert_eq(@bui.tree_item_label(borrowed), None)
  assert_eq(@bui.tree_item_child_count(borrowed), 0)
  assert_true(@bui.tree_item_child(borrowed, 0) is None)
  @bui.tree_item_set_label(borrowed, "x")
  assert_eq(@bui.tree_item_label(borrowed), None)
  @bui.tree_item_free(borrowed)
  @bui.text_sync()
}
