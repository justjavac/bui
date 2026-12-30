///|
test "font_inter install registers regular and bold default face" {
  // Core C libraries omit the embedded font; the optional package opts in.
  assert_eq(@bui.text_default_font(), None)
  assert_true(@font_inter.install())
  assert_true(@font_inter.install())
  match @bui.text_default_font() {
    Some(_) => ()
    None => fail("default font should be available after install()")
  }
  let regular = @kit.text_measure("Bold Text 123", size=20.0)
  let bold = @kit.text_measure("Bold Text 123", size=20.0, flags=@kit.FONT_BOLD)
  assert_true(regular > 0.0)
  assert_true(bold > regular)
  // Generic sans aliases (including CSS lists) must resolve to the installed
  // Inter faces just like upstream's embedded default font.
  let inter = @kit.text_measure("Bold Text 123", family="Inter", size=20.0)
  let sans = @kit.text_measure("Bold Text 123", family="sans-serif", size=20.0)
  assert_eq(inter, regular)
  assert_eq(sans, regular)
}