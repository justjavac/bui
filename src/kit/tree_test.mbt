// Tests for tree.mbt (C: BK_tree_* 21, BKTreeItem, BKRowIcon, BK_ROW_ICON_*).

///|
test "tree items build a hierarchy and round-trip keys" {
  let root = @kit.TreeItem::new("root", icon=3).unwrap()
  let child = @kit.TreeItem::new("child").unwrap()
  let leaf = @kit.TreeItem::new("leaf", icon=5).unwrap()
  inspect(root.label().unwrap(), content="root")
  inspect(root.icon(), content="3")
  inspect(root.child_count(), content="0")
  root.add(child)
  child.add(leaf)
  inspect(root.child_count(), content="1")
  inspect(child.child_count(), content="1")
  inspect(child.parent().unwrap().label().unwrap(), content="root")
  inspect(root.parent() is None, content="true")
  inspect(root.child(0).unwrap().label().unwrap(), content="child")
  inspect(root.child(1) is None, content="true")
  inspect(leaf.parent().unwrap().label().unwrap(), content="child")
  leaf.set_label("renamed")
  inspect(leaf.label().unwrap(), content="renamed")
  inspect(leaf.icon(), content="5")
  leaf.set_icon(9)
  inspect(leaf.icon(), content="9")
  inspect(leaf.expanded(), content="true")
  leaf.set_expanded(false)
  inspect(leaf.expanded(), content="false")
  inspect(leaf.marked(), content="false")
  leaf.set_marked(true)
  inspect(leaf.marked(), content="true")
  leaf.set("toggle2", 1.0)
  inspect(leaf.get("toggle2"), content="1")
  leaf.set_values(["a", "b"])
  // dropping the root's handle leaves the child alive under no hold: the child
  // has its own handle, so it survives detached
  inspect(root.free(), content="true")
  inspect(root.free(), content="false")
  inspect(child.parent() is None, content="true")
  inspect(child.label().unwrap(), content="child")
  child.clear()
  inspect(child.child_count(), content="0")
  inspect(child.free(), content="true")
  // `leaf` keeps its own handle's hold: clear() only released the parent's
  inspect(leaf.is_owned(), content="true")
  inspect(leaf.free(), content="true")
  @bui.text_sync()
}

///|
test "tree widget shows rows, selects, collapses and reports row rects" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let tree = @kit.Node::new(@kit.NodeKind::Tree).unwrap()
  tree.geom_set_manager(@kit.GeomManager::Pack)
  tree.geom_set("fill", 1.0)
  tree.geom_set("expand", 1.0)
  let _ = root.add(tree)
  let a = @kit.TreeItem::new("Alpha", icon=1).unwrap()
  let b = @kit.TreeItem::new("Beta").unwrap()
  let b1 = @kit.TreeItem::new("Beta One").unwrap()
  let b2 = @kit.TreeItem::new("Beta Two").unwrap()
  b.add(b1)
  b.add(b2)
  @kit.tree_set_roots(tree, [a, b])
  // tree keeps holds on its roots: dropping our handles leaves them in place
  inspect(a.free(), content="true")
  inspect(b.free(), content="true")
  inspect(b1.parent().unwrap().label().unwrap(), content="Beta")
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(240, 160).unwrap()
  let _ = ctx.render(raster, 240, 160, full=true)
  inspect(@kit.tree_row_count(tree), content="4")
  let r0 = @kit.tree_row(tree, 0).unwrap()
  inspect(r0.label().unwrap(), content="Alpha")
  inspect(@kit.tree_row(tree, 1).unwrap().label().unwrap(), content="Beta")
  inspect(@kit.tree_row(tree, 2).unwrap().label().unwrap(), content="Beta One")
  inspect(@kit.tree_row(tree, 3).unwrap().label().unwrap(), content="Beta Two")
  inspect(@kit.tree_row(tree, 4) is None, content="true")
  let rect = @kit.tree_row_rect(tree, 0).unwrap()
  inspect(rect.w > 0 && rect.h > 0, content="true")
  inspect(@kit.tree_row_rect(tree, 9) is None, content="true")
  // collapse Beta: its children disappear from the visible rows (the row
  // handle is borrowed from the tree, which still owns the item)
  let beta = @kit.tree_row(tree, 1).unwrap()
  beta.set_expanded(false)
  let _ = ctx.render(raster, 240, 160)
  inspect(@kit.tree_row_count(tree), content="2")
  beta.set_expanded(true)
  let _ = ctx.render(raster, 240, 160)
  inspect(@kit.tree_row_count(tree), content="4")
  // select an item: the tree reports it back
  let target = @kit.tree_row(tree, 2).unwrap()
  @kit.tree_select(tree, Some(target))
  let sel = @kit.tree_selected(tree).unwrap()
  inspect(sel.label().unwrap(), content="Beta One")
  @kit.tree_select(tree, None)
  inspect(@kit.tree_selected(tree) is None, content="true")
  let _ = ctx.free()
  let _ = tree.free()
  let _ = root.free()
  let _ = raster.free()
  @bui.text_sync()
}

///|
test "tree row icon painter is called for marks" {
  ignore(@icons_blender.install())
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let tree = @kit.Node::new(@kit.NodeKind::Tree).unwrap()
  tree.geom_set_manager(@kit.GeomManager::Pack)
  tree.geom_set("fill", 1.0)
  tree.geom_set("expand", 1.0)
  let _ = root.add(tree)
  let parent = @kit.TreeItem::new("Parent", icon=2).unwrap()
  let child = @kit.TreeItem::new("Child", icon=4).unwrap()
  parent.add(child)
  @kit.tree_set_roots(tree, [parent])
  let marks : Array[@kit.RowIcon] = []
  @kit.tree_set_row_icon(
    tree,
    Some(fn(icon) { marks.push(icon) }),
  )
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(240, 120).unwrap()
  let _ = ctx.render(raster, 240, 120, full=true)
  inspect(marks.length() > 0, content="true")
  let mut disclosure = 0
  let mut items = 0
  let mut saw_item = false
  for i = 0; i < marks.length(); i = i + 1 {
    let m = marks[i]
    match m.part {
      @kit.RowIconPart::Disclosure => disclosure = disclosure + 1
      @kit.RowIconPart::Item => {
        items = items + 1
        if m.icon == 2 || m.icon == 4 {
          saw_item = true
        }
      }
      @kit.RowIconPart::Unknown(_) => ()
    }
    if m.size > 0.0 {
      match m.item {
        Some(it) =>
          if it.label() == Some("Parent") || it.label() == Some("Child") {
            ()
          }
        None => ()
      }
    }
  }
  // Parent has children (a disclosure mark) and both rows carry an icon
  inspect(disclosure >= 1, content="true")
  inspect(items >= 2, content="true")
  inspect(saw_item, content="true")
  // turning the painter off restores the kit's own icons
  @kit.tree_set_row_icon(tree, None)
  let before = marks.length()
  let _ = ctx.render(raster, 240, 120)
  inspect(marks.length(), content=before.to_string())
  let _ = ctx.free()
  let _ = tree.free()
  let _ = root.free()
  let _ = raster.free()
  @bui.text_sync()
}

///|
test "borrowed TreeItem handles are auto-invalidated when C item is freed" {
  let root = @kit.TreeItem::new("Root").unwrap()
  let child = @kit.TreeItem::new("Child").unwrap()
  root.add(child)
  let borrowed = root.child(0).unwrap()
  assert_true(!borrowed.is_owned())
  assert_true(child.free())
  assert_eq(borrowed.label().unwrap(), "Child")
  assert_eq(borrowed.child_count(), 0)
  assert_true(root.free())
  assert_true(borrowed.label() is None)
  assert_eq(borrowed.child_count(), 0)
  assert_true(!borrowed.is_owned())
  borrowed.set_label("no-op after free")
  assert_true(borrowed.label() is None)
  assert_true(!borrowed.free())
  assert_true(!child.free())
  @bui.text_sync()
}
