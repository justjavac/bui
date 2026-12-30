// Tests for @html: element constructors, attributes, event handlers and
// rendering to string.

///|
fn event_count(node : @html.Html, name : String, data : @html.EventData) -> Int {
  match node {
    HElement(_tag, attrs, _kids) => attrs.dispatch(name, data).length()
    _ => 0
  }
}

///|
test "element constructors keep names, children and attributes" {
  let app = @html.div(id="root", class="card main", [
    @html.h1("Title"),
    @html.p("Body text"),
    @html.button(id="go", "+"),
  ])
  let html = app.render_to_string()
  inspect(
    html,
    content="<div id=\"root\" class=\"card main\"><h1>Title</h1><p>Body text</p><button id=\"go\">+</button></div>",
  )
}

///|
test "void elements and html document have no children" {
  inspect(@html.br().render_to_string(), content="<br>")
  inspect(@html.hr().render_to_string(), content="<hr>")
  inspect(@html.img(src="a.png", alt="A").render_to_string(), content="<img src=\"a.png\" alt=\"A\">")
  let doc = @html.html([@html.head([@html.title("T")]), @html.body([@html.div("x")])])
  inspect(
    doc.render_to_string(),
    content="<html><head><title>T</title></head><body><div>x</div></body></html>",
  )
}

///|
test "style parameter is a typed Style patch" {
  let node = @html.div(
    style=@style.Style::new().flex_col().gap(8.0).padding(@style.Edge::all(12.0)),
    [@html.span("a")],
  )
  match node {
    HElement(_t, attrs, _c) => {
      inspect(attrs.style is Some(_), content="true")
      let cs = @style.resolve(attrs.style.unwrap(), theme=@style.Theme::dark())
      inspect(cs.row_gap, content="8")
      inspect(cs.padding.top == @style.Dim::Px(12.0), content="true")
      inspect(cs.display == @style.Display::Flex, content="true")
      inspect(cs.direction == @style.Direction::Column, content="true")
    }
    _ => inspect("not element", content="element")
  }
}

///|
test "event handlers are stored and dispatched with typed payloads" {
  let clicked : Ref[Int] = Ref(0)
  let click_cmd = @cmd.custom_cmd(fn(_sched) { clicked.val = clicked.val + 1 })
  let node = @html.button(on_click=click_cmd, "Go")
  inspect(event_count(node, "click", NoData), content="1")
  let got : Ref[String] = Ref("")
  let emit_input : @cmd.Emit[String] = @cmd.Emit(fn(s : String) -> @cmd.Cmd {
    got.val = s
    @cmd.none
  })
  let inp = @html.input(on_input=emit_input)
  inspect(event_count(inp, "input", TextData("hello")), content="1")
  inspect(got.val, content="hello")
  let moved : Ref[Int] = Ref(0)
  let mouse_emit : @cmd.Emit[@common.Mouse] = @cmd.Emit(fn(_m : @common.Mouse) -> @cmd.Cmd {
    moved.val = moved.val + 1
    @cmd.none
  })
  let kids : Array[@html.Html] = []
  let box = @html.div(on_mousedown=mouse_emit, kids)
  let pos : @common.Pos = { x: 1.0, y: 2.0 }
  let m = @common.Mouse::new(screen=pos, offset=pos, client=pos)
  inspect(event_count(box, "mousedown", MouseData(m)), content="1")
  inspect(moved.val, content="1")
}

///|
test "memo, fragment and children conversions" {
  inspect(@html.text("hi").render_to_string(), content="hi")
  inspect(@html.fragment([@html.text("a"), @html.div("b")]).render_to_string(), content="a<div>b</div>")
  inspect(@html.memo(2, fn(n) { @html.span(n.to_string()) }).render_to_string(), content="<span>2</span>")
  inspect(
    @html.memo_by(3, fn(n) { @html.span(n.to_string()) }, by=fn(n) { n }).render_to_string(),
    content="<span>3</span>",
  )
  let kids : Array[@html.Html] = [@html.text("x"), @html.text("y")]
  inspect(@html.fragment(kids).render_to_string(), content="xy")
  let n = @html.div(@html.fragment([@html.text("1"), @html.text("2")]))
  inspect(n.render_to_string(), content="<div>12</div>")
}

///|
test "generated Attrs setters cover attributes, booleans, ints, enums and events" {
  let clicked : Ref[Int] = Ref(0)
  let a = @html.Attrs::build()
    .href("https://example.com")
    .disabled(true)
    .tabindex(3)
    .aria_label("label")
    .accept_charset("utf-8")
    .http_equiv("refresh")
    .data_set("id", "42")
    .attribute("data-raw", "x")
    .target(@html.Target::Blank)
    .scope(@html.Scope::Col)
    .for_("field")
    .type_("text")
    .value_int(5)
    .readonly_(true)
    .on_click(fn(_d : @html.EventData) -> @cmd.Cmd {
      clicked.val = clicked.val + 1
      @cmd.none
    })
  let html = @html.element("div", a, [@html.text("hi")]).render_to_string()
  inspect(html.contains("href=\"https://example.com\""), content="true")
  inspect(html.contains("disabled=\"true\""), content="true")
  inspect(html.contains("tabindex=\"3\""), content="true")
  inspect(html.contains("aria-label=\"label\""), content="true")
  inspect(html.contains("accept-charset=\"utf-8\""), content="true")
  inspect(html.contains("http-equiv=\"refresh\""), content="true")
  inspect(html.contains("data-id=\"42\""), content="true")
  inspect(html.contains("data-raw=\"x\""), content="true")
  inspect(html.contains("target=\"_blank\""), content="true")
  inspect(html.contains("scope=\"col\""), content="true")
  inspect(html.contains("for=\"field\""), content="true")
  inspect(html.contains("value=\"5\""), content="true")
  inspect(html.contains("readonly=\"true\""), content="true")
  inspect(a.dispatch("click", NoData).length(), content="1")
  inspect(clicked.val, content="1")
  // same-key attribute setters replace instead of duplicating
  let replaced = @html.Attrs::build().href("a").href("b")
  inspect(replaced.get("href").unwrap(), content="b")
  inspect(replaced.values.length(), content="1")
}

///|
test "Attrs special setters: style, style_attr, inner_html, copy, fields" {
  let a = @html.Attrs::build().class("box").id("x").title("T").hidden(true)
  inspect(a.class_name.unwrap(), content="box")
  inspect(a.id.unwrap(), content="x")
  inspect(a.title.unwrap(), content="T")
  inspect(a.hidden, content="true")
  let styled = a.style("color", "red").style("margin", "0px")
  inspect(styled.get("style").unwrap(), content="color:red;margin:0px;")
  let raw_style = @html.Attrs::build().style_attr("color: blue")
  inspect(raw_style.get("style").unwrap(), content="color: blue")
  let raw = @html.element("div", @html.Attrs::build().inner_html("<b>raw</b>"), [@html.text("ignored")]).render_to_string()
  inspect(raw, content="<div><b>raw</b></div>")
  let c = styled.copy()
  inspect(c.hidden, content="true")
  inspect(c.class_name.unwrap(), content="box")
  inspect(c.get("style").unwrap(), content="color:red;margin:0px;")
  let vp = @html.Attrs::build().value_prop("hello")
  inspect(vp.get("value").unwrap(), content="hello")
  let without = a.hidden(false)
  inspect(without.hidden, content="false")
}

///|
test "Html::equal and not_equal compare structure, style and handler names" {
  let s1 = @style.Style::new().gap(4.0).padding(@style.Edge::all(2.0))
  let s2 = @style.Style::new().gap(4.0).padding(@style.Edge::all(2.0))
  let a = @html.div(id="x", style=s1, on_click=@cmd.none, [@html.span("hi")])
  let b = @html.div(id="x", style=s2, on_click=@cmd.none, [@html.span("hi")])
  inspect(a.equal(b), content="true")
  inspect(a.not_equal(b), content="false")
  let c = @html.div(id="y", style=s1, on_click=@cmd.none, [@html.span("hi")])
  inspect(a.not_equal(c), content="true")
  let d = @html.div(id="x", style=@style.Style::new().gap(5.0).padding(@style.Edge::all(2.0)), on_click=@cmd.none, [@html.span("hi")])
  inspect(a.equal(d), content="false")
  inspect(a.equal(@html.span("hi")), content="false")
  inspect(@html.text("t").equal(@html.text("t")), content="true")
  inspect(@html.nothing.equal(@html.nothing), content="true")
  inspect(@html.fragment([@html.text("a")]).equal(@html.fragment([@html.text("a"), @html.text("b")])), content="false")
  let e = @html.button("Go")
  let f = @html.button("Go")
  inspect(e.equal(f), content="true")
  let g = @html.button("No")
  inspect(e.not_equal(g), content="true")
}

///|
test "render_to_string serializes duplicate values keys once with last value" {
  let base = @html.Attrs::build()
    .set_str("data-a", "1")
    .set_str("data-k", "old")
    .set_str("data-b", "x")
  let extra = @html.Attrs::build().set_str("data-k", "new").set_str("data-c", "y")
  let merged = base.merge(extra)
  inspect(
    merged.values.length() == base.values.length() + extra.values.length(),
    content="true",
  )
  inspect(merged.values.length(), content="5")
  inspect(merged.get("data-k").unwrap(), content="new")
  inspect(
    @html.element("div", merged, []).render_to_string(),
    content="<div data-a=\"1\" data-k=\"new\" data-b=\"x\" data-c=\"y\"></div>",
  )
  let updated = merged.set_str("data-k", "v2")
  inspect(updated.values.length() == merged.values.length(), content="true")
  inspect(updated.values.length(), content="5")
  inspect(updated.get("data-k").unwrap(), content="v2")
  let updated_html = @html.element("div", updated, []).render_to_string()
  inspect(
    updated_html,
    content="<div data-a=\"1\" data-k=\"v2\" data-b=\"x\" data-c=\"y\"></div>",
  )
  inspect(updated_html.contains("old") || updated_html.contains("new"), content="false")
  let id_attrs = @html.Attrs::build()
    .set_str("id", "values-id")
    .set_str("data-x", "1")
    .merge(@html.Attrs::build().set_str("id", "other-id"))
    .with_id("typed-id")
  inspect(id_attrs.values.length(), content="3")
  inspect(
    @html.element("div", id_attrs, []).render_to_string(),
    content="<div id=\"typed-id\" data-x=\"1\"></div>",
  )
}
