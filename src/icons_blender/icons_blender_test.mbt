///|
test "icons_blender exposes table and restores kit icon lookup" {
  assert_true(@icons_blender.install())
  assert_eq(@icons_blender.count(), 781)
  assert_eq(@icons_blender.name(0), Some("NONE"))
  match @icons_blender.find("CHECKBOX_HLT") {
    Some(icon) => {
      assert_eq(icon.kind, @icons_blender.ICON_KIND_MONO)
      assert_true(icon.svg.length() > 20)
    }
    None => fail("CHECKBOX_HLT missing")
  }
  let id = @kit.icon_id("CHECKBOX_HLT")
  assert_true(id >= 4096)
  assert_eq(@kit.icon_name(id), Some("CHECKBOX_HLT"))
}