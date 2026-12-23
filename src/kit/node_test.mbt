///|
test "node kinds cover the public list" {
  let kinds : Array[@kit.NodeKind] = [
    @kit.NodeKind::Frame, @kit.NodeKind::Column, @kit.NodeKind::Row, @kit.NodeKind::Grid,
    @kit.NodeKind::Box, @kit.NodeKind::Panel, @kit.NodeKind::Tabs, @kit.NodeKind::Sidetabs,
    @kit.NodeKind::Scroll, @kit.NodeKind::Scrollbar, @kit.NodeKind::Label,
    @kit.NodeKind::Separator, @kit.NodeKind::Progress, @kit.NodeKind::Button,
    @kit.NodeKind::Toggle, @kit.NodeKind::Checkbox, @kit.NodeKind::Radio,
    @kit.NodeKind::Decorator, @kit.NodeKind::Text, @kit.NodeKind::Search,
    @kit.NodeKind::Hotkey, @kit.NodeKind::Number, @kit.NodeKind::Slider,
    @kit.NodeKind::Dropdown, @kit.NodeKind::Enum, @kit.NodeKind::Swatch,
    @kit.NodeKind::Popover, @kit.NodeKind::Menubutton, @kit.NodeKind::Menubar,
    @kit.NodeKind::List, @kit.NodeKind::Tree, @kit.NodeKind::Gridview, @kit.NodeKind::Canvas,
    @kit.NodeKind::Textarea, @kit.NodeKind::Image, @kit.NodeKind::Ramp, @kit.NodeKind::Curve,
    @kit.NodeKind::Normal, @kit.NodeKind::Histogram, @kit.NodeKind::Custom,
  ]
  for i = 0; i < kinds.length(); i = i + 1 {
    let kind = kinds[i]
    let node = @kit.Node::new(kind)
    if node is Some(n) {
      inspect(n.kind(), content=kind.to_name())
      inspect(n.free(), content="true")
    } else {
      inspect(kind.to_name(), content="created")
    }
  }
}

///|
test "node raw kind and unknown kind" {
  let raw = @kit.Node::new(@kit.NodeKind::Raw("meter"))
  if raw is Some(n) {
    inspect(n.kind(), content="meter")
    inspect(n.free(), content="true")
  } else {
    inspect("none", content="some")
  }
  if @kit.Node::new(@kit.NodeKind::Raw("no_such_kind")) is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
}

///|
test "node tree operations" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let a = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  inspect(a.set_str("text", "A"), content="true")
  let b = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  inspect(b.set_str("text", "B"), content="true")
  inspect(root.child_count(), content="0")
  inspect(root.add(a), content="true")
  inspect(root.add(b), content="true")
  inspect(root.child_count(), content="2")
  inspect(root.child(0).unwrap().kind(), content="button")
  inspect(root.child(0).unwrap().get_str("text").unwrap(), content="A")
  inspect(root.child(1).unwrap().get_str("text").unwrap(), content="B")
  if root.child(2) is None {
    inspect("none", content="none")
  } else {
    inspect("some", content="none")
  }
  // parent / borrowed child
  let ca = root.child(0).unwrap()
  match ca.parent() {
    Some(p) => inspect(p.kind(), content="frame")
    None => inspect("none", content="some")
  }
  // freeing a borrowed handle is a no-op
  inspect(ca.free(), content="false")
  inspect(root.child_count(), content="2")
  // cycle rejection: root inside its own descendant
  inspect(ca.add(root), content="false")
  // move keeps the node; insert puts at index
  let c = @kit.Node::new(@kit.NodeKind::Label).unwrap()
  inspect(root.insert(c, 0), content="true")
  inspect(root.child(0).unwrap().kind(), content="label")
  inspect(root.move(c, -1), content="true")
  inspect(root.child(2).unwrap().kind(), content="label")
  root.remove(a)
  inspect(root.child_count(), content="2")
  // owned free is idempotent; root free releases the subtree
  inspect(root.free(), content="true")
  inspect(root.free(), content="false")
  inspect(a.free(), content="true")
}

///|
test "node properties round-trip" {
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  inspect(slider.set_num("min", -5.0), content="true")
  inspect(slider.set_num("max", 5.0), content="true")
  inspect(slider.get_num("min"), content="-5")
  inspect(slider.set_value(1.5), content="true")
  inspect(slider.get_num("value"), content="1.5")
  // unknown key
  inspect(slider.set_num("no_such_prop", 1.0), content="false")
  inspect(slider.get_num("no_such_prop"), content="0")
  // the kit returns "" (not NULL) for an unset or unknown string key
  inspect(slider.get_str("no_such_prop").unwrap(), content="")
  inspect(slider.get_str("type").unwrap(), content="slider")
  let btn = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  inspect(btn.set_str("text", "Hello 世界"), content="true")
  inspect(btn.get_str("text").unwrap(), content="Hello 世界")
  // colour property: set on a frame's "bg"
  let frame = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let red = @kit.Rgba::rgb(1.0, 0.0, 0.0)
  inspect(frame.set_color("bg", red), content="true")
  match frame.get_color("bg") {
    Some(c) => {
      inspect(c.r > 0.9, content="true")
      inspect(c.g < 0.1, content="true")
      inspect(c.a > 0.9, content="true")
    }
    None => inspect("none", content="some")
  }
  // string list property: dropdown "items"
  let dd = @kit.Node::new(@kit.NodeKind::Dropdown).unwrap()
  inspect(dd.set_strs("items", ["One", "Two", "Three"]), content="true")
  inspect(dd.strs_count("items"), content="3")
  inspect(dd.strs_get("items", 1).unwrap(), content="Two")
  inspect(dd.strs("items").length(), content="3")
  inspect(btn.free(), content="true")
  inspect(frame.free(), content="true")
  inspect(dd.free(), content="true")
  inspect(slider.free(), content="true")
}

///|
test "geometry manager options" {
  let frame = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  inspect(frame.add(slider), content="true")
  inspect(slider.geom_manager().to_int(), content="0")
  slider.geom_set_manager(@kit.GeomManager::Pack)
  inspect(slider.geom_manager().to_int(), content="1")
  slider.geom_set("fill", 1.0)
  slider.geom_set("expand", 1.0)
  inspect(slider.geom_get("fill"), content="1")
  inspect(slider.geom_get("expand"), content="1")
  inspect(slider.geom_get("pady0"), content="0")
  @kit.frame_grid_weight(frame, 0, 0, 1.0, false)
  @kit.link_fields([slider])
  inspect(frame.free(), content="true")
}
