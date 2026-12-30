// Whitebox regression tests for internal native-control colour encoding.

///|
test "rgba_to_argb keeps the full unsigned 32-bit range positive" {
  let pale = @kit.Rgba::new(240.0 / 255.0, 240.0 / 255.0, 240.0 / 255.0, 1.0)
  inspect(rgba_to_argb(pale) == 4293980400.0, content="true")
  let black = @kit.Rgba::new(0.0, 0.0, 0.0, 0.0)
  inspect(rgba_to_argb(black), content="0")
}