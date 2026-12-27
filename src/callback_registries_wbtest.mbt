// Whitebox tests for MoonBit callback registry cleanup on free, rollback on
// dead handles, and post-free None cleanup using per-box saved tokens.

///|
test "row_icon registry cleaned by node_free, subtree free and post-free None" {
  let cb : (RowIcon) -> Unit = fn(_m : RowIcon) -> Unit { () }

  let tree = node_new("tree").unwrap()
  let token = node_addr(tree)
  let box_id = node_handle_id(tree)
  assert_true(token != 0UL)
  tree_set_row_icon(tree, Some(cb))
  assert_true(row_icon_registry.get(token) is Some(_))
  assert_eq(row_icon_key_by_box.get(box_id), Some(token))
  node_free(tree)
  assert_true(row_icon_registry.get(token) is None)
  assert_true(row_icon_key_by_box.get(box_id) is None)
  assert_eq(tree.is_owned(), false)
  // post-free None is safe and does not re-insert anything
  tree_set_row_icon(tree, None)
  assert_true(row_icon_registry.get(token) is None)
  assert_true(row_icon_key_by_box.get(box_id) is None)

  // non-tree Some is rejected without inserting into maps
  let frame = node_new("frame").unwrap()
  tree_set_row_icon(frame, Some(cb))
  assert_true(row_icon_registry.get(node_addr(frame)) is None)
  assert_true(row_icon_key_by_box.get(node_handle_id(frame)) is None)
  tree_set_row_icon(frame, None)
  node_free(frame)

  // owned descendant tree inside a freed parent is cleaned by subtree walk
  let parent = node_new("frame").unwrap()
  let child_tree = node_new("tree").unwrap()
  let _ = node_add(parent, child_tree, -1)
  let ctoken = node_addr(child_tree)
  tree_set_row_icon(child_tree, Some(cb))
  assert_true(row_icon_registry.get(ctoken) is Some(_))
  node_free(parent)
  assert_true(row_icon_registry.get(ctoken) is None)
  assert_true(row_icon_key_by_box.get(node_handle_id(child_tree)) is None)
  assert_eq(child_tree.is_owned(), false)

  // raw C free bypassing MoonBit node_free leaves maps populated: post-free
  // None recovers the token from row_icon_key_by_box and cleans both maps
  let raw_tree = node_new("tree").unwrap()
  let rtoken = node_addr(raw_tree)
  let rbox_id = node_handle_id(raw_tree)
  tree_set_row_icon(raw_tree, Some(cb))
  assert_true(row_icon_registry.get(rtoken) is Some(_))
  ffi_BK_node_free(raw_tree)
  assert_eq(raw_tree.is_owned(), false)
  assert_true(row_icon_registry.get(rtoken) is Some(_))
  tree_set_row_icon(raw_tree, None)
  assert_true(row_icon_registry.get(rtoken) is None)
  assert_true(row_icon_key_by_box.get(rbox_id) is None)
}

///|
test "video listener registry cleaned by video_free and post-free None" {
  let cb : (Video, Int) -> Unit = fn(_v : Video, _s : Int) -> Unit { () }
  match video_new("no_such_media_file_bui_reg_wbtest.mp4") {
    Some(v) => {
      let box_id = video_handle_id(v)
      let tok = mbx_video_ptr_addr_ffi(v)
      assert_true(tok != 0UL)
      video_set_listener(v, Some(cb))
      assert_true(video_listener_registry.get(tok) is Some(_))
      assert_eq(video_listener_key_by_box.get(box_id), Some(tok))
      video_free(v)
      assert_eq(v.is_owned(), false)
      assert_true(video_listener_registry.get(tok) is None)
      assert_true(video_listener_key_by_box.get(box_id) is None)
      video_set_listener(v, None)
      assert_true(video_listener_registry.get(tok) is None)

      // None while live clears map and C listener without inserting
      match video_new("no_such_media_file_bui_reg_wbtest2.mp4") {
        Some(v2) => {
          let tok2 = mbx_video_ptr_addr_ffi(v2)
          let box_id2 = video_handle_id(v2)
          video_set_listener(v2, Some(cb))
          assert_true(video_listener_registry.get(tok2) is Some(_))
          video_set_listener(v2, None)
          assert_true(video_listener_registry.get(tok2) is None)
          assert_true(video_listener_key_by_box.get(box_id2) is None)

          // raw C free bypassing MoonBit pre-hook: post-free None uses saved token
          video_set_listener(v2, Some(cb))
          ffi_BK_video_free(v2)
          assert_eq(v2.is_owned(), false)
          assert_true(video_listener_registry.get(tok2) is Some(_))
          video_set_listener(v2, None)
          assert_true(video_listener_registry.get(tok2) is None)
          assert_true(video_listener_key_by_box.get(box_id2) is None)
        }
        None => ()
      }
    }
    None => ()
  }
}

///|
test "context_set_host and context_free clean host_registry without orphans" {
  let root = node_new("frame").unwrap()
  let ctx = context_new(root).unwrap()
  let token = context_handle_id(ctx)
  let ops = HostOps::new(request=fn() -> Unit { () })
  context_set_host(ctx, Some(ops))
  assert_true(host_registry.get(token) is Some(_))
  context_free(ctx)
  assert_eq(ctx.is_owned(), false)
  assert_true(host_registry.get(token) is None)

  // dead handle Some must roll back map insertion
  context_set_host(ctx, Some(ops))
  assert_true(host_registry.get(token) is None)
  context_set_host(ctx, None)
  assert_true(host_registry.get(token) is None)
  node_free(root)

  // context_forget_host removes map entry on a live context (pure map op)
  let root2 = node_new("frame").unwrap()
  let ctx2 = context_new(root2).unwrap()
  let token2 = context_handle_id(ctx2)
  context_set_host(ctx2, Some(ops))
  assert_true(host_registry.get(token2) is Some(_))
  context_forget_host(ctx2)
  assert_true(host_registry.get(token2) is None)
  context_set_host(ctx2, None)
  context_free(ctx2)
  node_free(root2)
}

///|
test "window callbacks registry cleaned by window_free and rollback on dead" {
  let root = node_new("frame").unwrap()
  let ctx = context_new(root).unwrap()
  let wops : WindowCallbacksOps = {
    on_timer: None,
    on_close: Some(fn(_w : Window) -> Bool { true }),
    on_frame: None,
    on_focus: None,
    hit_test: None,
  }
  match window_new(ctx, "bui-cb-registry-wbtest", 120, 80) {
    Some(win) => {
      let wtoken = window_handle_id(win)
      window_set_callbacks(win, Some(wops))
      assert_true(window_cb_registry.get(wtoken) is Some(_))
      window_free(win)
      assert_eq(win.is_owned(), false)
      assert_true(window_cb_registry.get(wtoken) is None)

      // dead window Some rolls back map entry (C returns 0 on NULL BKWindow*)
      window_set_callbacks(win, Some(wops))
      assert_true(window_cb_registry.get(wtoken) is None)
      window_forget_callbacks(win)
      assert_true(window_cb_registry.get(wtoken) is None)
      window_set_callbacks(win, None)
      assert_true(window_cb_registry.get(wtoken) is None)
    }
    None => ()
  }
  context_free(ctx)
  node_free(root)
}
