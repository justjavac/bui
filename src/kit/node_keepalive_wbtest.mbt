// Whitebox tests for Node::free keep-alive cleanup and non-canvas guards.

///|
fn nk_rgba_2x2() -> Bytes {
  Bytes::make(16, b'\x80')
}

///|
test "Node free drops descendant keep-alives for C-freed subtree" {
  let root = Node::new(NodeKind::Frame).unwrap()
  let img = Node::new(NodeKind::Image).unwrap()
  let vid = Node::new(NodeKind::Image).unwrap()
  let cvs = Node::new(NodeKind::Canvas).unwrap()
  assert_true(root.add(img))
  assert_true(root.add(vid))
  assert_true(root.add(cvs))

  let root_key = @bui.node_addr(root.raw())
  let img_key = @bui.node_addr(img.raw())
  let vid_key = @bui.node_addr(vid.raw())
  let cvs_key = @bui.node_addr(cvs.raw())

  let ib_root = ImBuf::from_rgba(nk_rgba_2x2(), 2, 2).unwrap()
  let ib_img = ImBuf::from_rgba(nk_rgba_2x2(), 2, 2).unwrap()
  let ib_cvs = ImBuf::from_rgba(nk_rgba_2x2(), 2, 2).unwrap()
  root.set_imbuf(ib_root)
  img.set_imbuf(ib_img)
  let v = Video::new("no_such_keepalive_media_kit_test.mp4").unwrap()
  vid.set_video(v, fit=Fit::Contain)
  canvas_set_item(
    cvs,
    CanvasItem::image(11, 0.0, 0.0, 16.0, 16.0, ImageSource::ImBuf(ib_cvs)),
  )

  assert_true(borrowed_images.contains(root_key))
  assert_true(borrowed_images.contains(img_key))
  assert_true(borrowed_videos.contains(vid_key))
  assert_true(canvas_keep_alive.contains(cvs_key))

  assert_true(root.free())
  assert_true(!borrowed_images.contains(root_key))
  assert_true(!borrowed_images.contains(img_key))
  assert_true(!borrowed_videos.contains(vid_key))
  assert_true(!canvas_keep_alive.contains(cvs_key))
  assert_true(!img.free())
  assert_true(!vid.free())
  assert_true(!cvs.free())

  assert_true(ib_root.free())
  assert_true(ib_img.free())
  assert_true(ib_cvs.free())
  assert_true(v.free())
  @bui.text_sync()
}

///|
test "non-canvas canvas calls do not touch canvas_keep_alive" {
  let f = Node::new(NodeKind::Frame).unwrap()
  let key = @bui.node_addr(f.raw())
  let ib = ImBuf::from_rgba(nk_rgba_2x2(), 2, 2).unwrap()
  let item = CanvasItem::image(5, 0.0, 0.0, 16.0, 16.0, ImageSource::ImBuf(ib))
  canvas_set_item(f, item)
  canvas_add_item(f, item)
  canvas_put_item(f, 0, item)
  assert_eq(canvas_count(f), 0)
  assert_true(!canvas_keep_alive.contains(key))
  canvas_truncate(f, 0)
  canvas_delete(f, 5)
  canvas_delete(f, -1)
  canvas_raise(f, 5, true)
  assert_eq(canvas_count(f), 0)
  assert_true(!canvas_keep_alive.contains(key))
  assert_true(f.free())

  let dead_c = Node::new(NodeKind::Canvas).unwrap()
  let dead_key = @bui.node_addr(dead_c.raw())
  assert_true(dead_c.free())
  canvas_set_item(dead_c, item)
  canvas_add_item(dead_c, item)
  canvas_put_item(dead_c, 0, item)
  canvas_delete(dead_c, -1)
  assert_eq(canvas_count(dead_c), 0)
  assert_true(!canvas_keep_alive.contains(dead_key))
  assert_true(ib.free())
  @bui.text_sync()
}

///|
test "Node free keeps media keep-alives on host-ref children detached by C" {
  let root = Node::new(NodeKind::Frame).unwrap()
  let child = Node::new(NodeKind::Frame).unwrap()
  let grand = Node::new(NodeKind::Image).unwrap()
  assert_true(root.add(child))
  assert_true(child.add(grand))
  let child_key = @bui.node_addr(child.raw())
  let grand_key = @bui.node_addr(grand.raw())
  let ib_child = ImBuf::from_rgba(nk_rgba_2x2(), 2, 2).unwrap()
  let ib_grand = ImBuf::from_rgba(nk_rgba_2x2(), 2, 2).unwrap()
  child.set_imbuf(ib_child)
  grand.set_imbuf(ib_grand)
  assert_true(borrowed_images.contains(child_key))
  assert_true(borrowed_images.contains(grand_key))

  // Host-owned non-zero ref: C BK_node_free detaches child via bk_release(ref)
  // instead of freeing it. 4660 (0x1234) is not an MbRefRec bucket pointer so
  // mbx_ref_release compares pointers only and returns without dereferencing.
  @bui.node_set_ref(child.raw(), 4660UL)
  assert_eq(@bui.node_ref(child.raw()), 4660UL)
  assert_true(root.free())
  assert_true(borrowed_images.contains(child_key))
  assert_true(borrowed_images.contains(grand_key))
  assert_true(child.parent() is None)

  assert_true(child.free())
  assert_true(!borrowed_images.contains(child_key))
  assert_true(!borrowed_images.contains(grand_key))
  assert_true(ib_child.free())
  assert_true(ib_grand.free())
  @bui.text_sync()
}
