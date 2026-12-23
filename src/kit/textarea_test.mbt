// Tests for textarea.mbt (C: BK_textarea_* 10, BKTextSpan).

///|
fn textarea_fixture() -> (@kit.Node, @kit.Context, @kit.Raster) {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ta = @kit.Node::new(@kit.NodeKind::Textarea).unwrap()
  ta.geom_set_manager(@kit.GeomManager::Pack)
  ta.geom_set("fill", 1.0)
  ta.geom_set("expand", 1.0)
  let _ = ta.set_str("value", "hello world")
  let _ = root.add(ta)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(320, 120).unwrap()
  let _ = ctx.render(raster, 320, 120, full=true)
  (root, ctx, raster)
}

///|
test "textarea caret, selection and byte edits" {
  let (root, ctx, raster) = textarea_fixture()
  let ta = root.child(0).unwrap()
  inspect(ta.kind(), content="textarea")
  inspect(@kit.textarea_caret(ta), content="0")
  @kit.textarea_set_caret(ta, 5)
  inspect(@kit.textarea_caret(ta), content="5")
  inspect(@kit.textarea_selection(ta) is None, content="true")
  @kit.textarea_set_selection(ta, 2, 6)
  match @kit.textarea_selection(ta) {
    Some((s, e)) => {
      inspect(s, content="2")
      inspect(e, content="6")
    }
    None => inspect("none", content="some")
  }
  @kit.textarea_set_caret(ta, 5)
  inspect(@kit.textarea_selection(ta) is None, content="true")
  // insert before the caret shifts the caret by the inserted byte count
  @kit.textarea_insert(ta, 0, ">> ")
  inspect(@kit.textarea_caret(ta), content="8")
  @kit.textarea_delete(ta, 0, 3)
  inspect(@kit.textarea_caret(ta), content="5")
  // deleting over the caret clamps it to the deletion start
  @kit.textarea_delete(ta, 3, 8)
  inspect(@kit.textarea_caret(ta), content="3")
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @bui.text_sync()
}

///|
test "textarea spans, positions and see" {
  let (root, ctx, raster) = textarea_fixture()
  let ta = root.child(0).unwrap()
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  let bg = @kit.Rgba::rgb(0.0, 0.0, 1.0)
  @kit.textarea_set_spans(ta, [
    @kit.TextSpan::new(0, 5, fg=red),
    @kit.TextSpan::new(6, 11, bg=bg),
  ])
  @kit.textarea_set_spans(ta, [])
  let _ = ctx.render(raster, 320, 120)
  let p0 = @kit.textarea_pos(ta, 0)
  let p5 = @kit.textarea_pos(ta, 5)
  inspect(p0.h > 0.0, content="true")
  inspect(p5.x > p0.x, content="true")
  inspect(p5.y >= p0.y, content="true")
  // window coordinates of the glyph at offset 5 map back to around 5
  let idx = @kit.textarea_index_at(
    ta,
    p5.x.to_int(),
    (p5.y + p5.h / 2.0).to_int(),
  )
  inspect(idx >= 4 && idx <= 6, content="true")
  @kit.textarea_see(ta, 8)
  let _ = ctx.render(raster, 320, 120)
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @bui.text_sync()
}
