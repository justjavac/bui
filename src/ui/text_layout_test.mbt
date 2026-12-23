// Tests for text layout: measurement cache, UAX#14 breaking, wrapping,
// white-space handling, ellipsis and letter spacing.

///|
fn tl_cs(extra : @style.Style) -> @style.ComputedStyle {
  @style.resolve(
    @style.Style::new().font_size(10.0).line_height(1.0).merge(extra),
    theme=@style.Theme::dark(),
  )
}

///|
test "short text stays on one line with natural width and line height" {
  let cs = tl_cs(@style.Style::new())
  let out = @ui.layout_text("Hello world", cs)
  inspect(out.lines.length(), content="1")
  inspect(out.lines[0].text, content="Hello world")
  inspect(out.ellipsized, content="false")
  let w = @ui.measure_line_width("Hello world", cs)
  assert_true(out.width > 0.0)
  assert_true((out.width - w).abs() < 0.0001)
  assert_true((out.height - 10.0).abs() < 0.0001)
}

///|
test "normal white space collapses runs and trims ends" {
  let cs = tl_cs(@style.Style::new())
  let out = @ui.layout_text("  a\n\t b   c ", cs)
  inspect(out.lines.length(), content="1")
  inspect(out.lines[0].text, content="a b c")
}

///|
test "greedy wrapping breaks at spaces and preserves all words" {
  let cs = tl_cs(@style.Style::new())
  let w_hello = @ui.measure_line_width("Hello", cs)
  let w_all = @ui.measure_line_width("Hello world", cs)
  let max_w = (w_hello + w_all) / 2.0
  let out = @ui.layout_text("Hello world", cs, max_width=max_w)
  inspect(out.lines.length(), content="2")
  inspect(out.lines[0].text, content="Hello")
  inspect(out.lines[1].text, content="world")
  assert_true(out.height == 20.0)
  for i = 0; i < out.lines.length(); i = i + 1 {
    assert_true(out.lines[i].width <= max_w + 0.0001)
  }
}

///|
test "UAX#14 breaks CJK text between ideographs" {
  let cs = tl_cs(@style.Style::new())
  let w2 = @ui.measure_line_width("你好", cs)
  let w4 = @ui.measure_line_width("你好世界", cs)
  let max_w = (w2 + w4) / 2.0
  let out = @ui.layout_text("你好世界", cs, max_width=max_w)
  assert_true(out.lines.length() >= 2)
  let mut joined = ""
  for i = 0; i < out.lines.length(); i = i + 1 {
    joined += out.lines[i].text
  }
  inspect(joined, content="你好世界")
}

///|
test "an unbreakable word splits by grapheme clusters" {
  let cs = tl_cs(@style.Style::new())
  let w3 = @ui.measure_line_width("abc", cs)
  let word = "abcdefghij"
  let out = @ui.layout_text(word, cs, max_width=w3)
  assert_true(out.lines.length() >= 3)
  let mut joined = ""
  for i = 0; i < out.lines.length(); i = i + 1 {
    joined += out.lines[i].text
    assert_true(out.lines[i].width <= w3 + 0.0001)
  }
  inspect(joined, content=word)
}

///|
test "white_space Pre preserves newlines and leading spaces" {
  let cs = tl_cs(@style.Style::new().white_space(@style.Pre))
  let out = @ui.layout_text("a\n  b", cs)
  inspect(out.lines.length(), content="2")
  inspect(out.lines[0].text, content="a")
  inspect(out.lines[1].text, content="  b")
}

///|
test "white_space NoWrap keeps one line and Ellipsis truncates with an ellipsis" {
  let cs = tl_cs(@style.Style::new().white_space(@style.NoWrap))
  let w = @ui.measure_line_width("Hello world", cs)
  let out = @ui.layout_text("Hello world", cs, max_width=w / 2.0)
  inspect(out.lines.length(), content="1")
  inspect(out.lines[0].text, content="Hello world")
  let cs2 = tl_cs(
    @style.Style::new()
    .white_space(@style.NoWrap)
    .text_overflow(@style.Ellipsis),
  )
  let out2 = @ui.layout_text("Hello world", cs2, max_width=w / 2.0)
  inspect(out2.lines.length(), content="1")
  inspect(out2.ellipsized, content="true")
  assert_true(out2.lines[0].text.has_suffix("…"))
  assert_true(out2.lines[0].width <= w / 2.0 + 0.0001)
}

///|
test "max_height clamps lines and ellipsis marks the last kept line" {
  let base = tl_cs(@style.Style::new())
  let w_hello = @ui.measure_line_width("Hello", base)
  let w_all = @ui.measure_line_width("Hello world", base)
  let max_w = (w_hello + w_all) / 2.0
  let clipped = @ui.layout_text(
    "Hello world",
    base,
    max_width=max_w,
    max_height=10.0,
  )
  inspect(clipped.lines.length(), content="1")
  inspect(clipped.lines[0].text, content="Hello")
  let ell = tl_cs(@style.Style::new().text_overflow(@style.Ellipsis))
  let out = @ui.layout_text(
    "Hello world",
    ell,
    max_width=max_w,
    max_height=10.0,
  )
  inspect(out.lines.length(), content="1")
  inspect(out.ellipsized, content="true")
  assert_true(out.lines[0].text.has_suffix("…"))
}

///|
test "letter_spacing widens lines and causes earlier wrapping" {
  let base = tl_cs(@style.Style::new())
  let spaced = tl_cs(@style.Style::new().letter_spacing(2.0))
  let w0 = @ui.measure_line_width("Hello world", base)
  let w1 = @ui.measure_line_width("Hello world", spaced)
  assert_true(w1 > w0 + 10.0)
  let max_w = (w0 + w1) / 2.0
  let out0 = @ui.layout_text("Hello world", base, max_width=max_w)
  let out1 = @ui.layout_text("Hello world", spaced, max_width=max_w)
  inspect(out0.lines.length(), content="1")
  inspect(out1.lines.length(), content="2")
}

///|
test "empty text yields one empty line with zero width" {
  let cs = tl_cs(@style.Style::new())
  let out = @ui.layout_text("", cs)
  inspect(out.lines.length(), content="1")
  inspect(out.lines[0].text, content="")
  inspect(out.width, content="0")
  assert_true(out.height == 10.0)
}

///|
test "text_transform uppercases, lowercases and capitalizes text" {
  let up = tl_cs(@style.Style::new().uppercase())
  inspect(
    @ui.layout_text("Hello world", up).lines[0].text,
    content="HELLO WORLD",
  )
  let low = tl_cs(@style.Style::new().lowercase())
  inspect(
    @ui.layout_text("Hello World", low).lines[0].text,
    content="hello world",
  )
  let cap = tl_cs(@style.Style::new().capitalize())
  inspect(
    @ui.layout_text("hello world  foo", cap).lines[0].text,
    content="Hello World Foo",
  )
}
