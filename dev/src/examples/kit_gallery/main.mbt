// kit_gallery: a widget gallery with the three geometry managers (pack, grid,
// place) and a theme switch (dark / light), rendered headless.
//
// Run:  moon run dev/src/examples/kit_gallery --target native -- --out kit_gallery.ppm

///|
fn main {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let col = @kit.Node::new(@kit.NodeKind::Column).unwrap()
  col.geom_set_manager(@kit.GeomManager::Pack)
  col.geom_set("fill", 1.0)
  col.geom_set("expand", 1.0)
  col.geom_set("padx0", 8.0)
  col.geom_set("pady0", 8.0)
  let _ = root.add(col)
  // widgets in a pack column
  let title = @kit.Node::new(@kit.NodeKind::Label).unwrap()
  let _ = title.set_str("text", "Kit Gallery")
  title.geom_set_manager(@kit.GeomManager::Pack)
  title.geom_set("pady0", 4.0)
  let _ = col.add(title)
  let button = @kit.Node::new(@kit.NodeKind::Button).unwrap()
  let _ = button.set_str("text", "Action")
  button.geom_set_manager(@kit.GeomManager::Pack)
  button.geom_set("fill", 1.0)
  button.geom_set("pady0", 2.0)
  let _ = col.add(button)
  let checkbox = @kit.Node::new(@kit.NodeKind::Checkbox).unwrap()
  let _ = checkbox.set_str("text", "Enable option")
  checkbox.geom_set_manager(@kit.GeomManager::Pack)
  let _ = col.add(checkbox)
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  let _ = slider.set_num("set_value", 0.4)
  slider.geom_set_manager(@kit.GeomManager::Pack)
  slider.geom_set("fill", 1.0)
  let _ = col.add(slider)
  // pack row
  let row = @kit.Node::new(@kit.NodeKind::Row).unwrap()
  row.geom_set_manager(@kit.GeomManager::Pack)
  row.geom_set("fill", 1.0)
  for i = 0; i < 3; i = i + 1 {
    let b = @kit.Node::new(@kit.NodeKind::Button).unwrap()
    let _ = b.set_str("text", "Pack " + i.to_string())
    b.geom_set_manager(@kit.GeomManager::Pack)
    b.geom_set("expand", 1.0)
    let _ = row.add(b)
  }
  let _ = col.add(row)
  // grid of number fields
  let grid = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  grid.geom_set_manager(@kit.GeomManager::Grid)
  grid.geom_set("fill", 1.0)
  for i = 0; i < 4; i = i + 1 {
    let n = @kit.Node::new(@kit.NodeKind::Number).unwrap()
    let _ = n.set_num("set_value", (i + 1).to_double())
    n.geom_set_manager(@kit.GeomManager::Grid)
    n.geom_set("row", (i / 2).to_double())
    n.geom_set("column", (i % 2).to_double())
    n.geom_set("sticky", 3.0)
    let _ = grid.add(n)
  }
  let _ = col.add(grid)
  // place: absolutely positioned labels
  let stage = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  stage.geom_set_manager(@kit.GeomManager::Pack)
  stage.geom_set("fill", 1.0)
  stage.geom_set("expand", 1.0)
  let placed = @kit.Node::new(@kit.NodeKind::Label).unwrap()
  let _ = placed.set_str("text", "placed")
  placed.geom_set_manager(@kit.GeomManager::Place)
  placed.geom_set("relx", 0.05)
  placed.geom_set("rely", 0.05)
  placed.geom_set("relwidth", 0.3)
  placed.geom_set("relheight", 0.2)
  let _ = stage.add(placed)
  let _ = col.add(stage)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(400, 300).unwrap()
  let dark_regions = ctx.render(raster, 400, 300, full=true)
  let path_dark = @support.save_ppm(raster, "kit_gallery.ppm")
  // theme switch: light then back to dark
  let before = @kit.theme_name().unwrap_or("dark")
  let switched = @kit.set_theme("light")
  let _ = ctx.render(raster, 400, 300, full=true)
  let light_path = path_dark + ".light"
  let _ = @support.write_file(light_path, @support.raster_ppm(raster))
  let _ = @kit.set_theme(before)
  let _ = ctx.render(raster, 400, 300, full=true)
  println(
    "kit_gallery: theme=" +
    before +
    " switched=" +
    switched.to_string() +
    " themes=" +
    @kit.theme_count().to_string() +
    " regions=" +
    dark_regions.to_string() +
    " out=" +
    path_dark,
  )
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
}
