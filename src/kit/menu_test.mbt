// Tests for menu.mbt (C: BK_open_menu / BK_open_pie / BK_close_popups /
// BK_context_menu / BK_popup* / BK_menu_row_* / BK_menubutton_set_items /
// BKMenuSpec / BK_EV_CALL).

///|
test "menu opens as a popup, rows and labels are readable" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  let events : Array[@kit.Event] = []
  ctx.set_host(Some(@kit.Host::new(emit=fn(ev) { events.push(ev) })))
  let raster = @kit.Raster::new(200, 120).unwrap()
  let items : Array[@kit.MenuItem] = [
    @kit.MenuItem::new("Open", token=11, shortcut="Ctrl+O"),
    @kit.MenuItem::separator(),
    @kit.MenuItem::new(
      "More",
      token=12,
      sub=[
        @kit.MenuItem::new("Sub A", token=21),
        @kit.MenuItem::new("Sub B", token=22),
      ],
    ),
  ]
  @kit.open_menu(ctx, None, items, title="File", at_x=20, at_y=20)
  inspect(@kit.popup_count(ctx), content="1")
  match @kit.popup(ctx, 0) {
    Some(menu) => {
      inspect(@kit.menu_row_count(menu), content="3")
      inspect(@kit.menu_row_text(menu, 0).unwrap(), content="Open")
      inspect(@kit.menu_row_text(menu, 2).unwrap(), content="More")
      inspect(@kit.menu_row_text(menu, 99) is None, content="true")
      inspect(@kit.menu_row_rect(menu, 99) is None, content="true")
      let _ = ctx.render(raster, 200, 120, full=true)
      match @kit.menu_row_rect(menu, 0) {
        Some(r) => {
          inspect(r.w > 0 && r.h > 0, content="true")
          // click the first row: a Call event with token 11
          let cx = r.x + r.w / 2
          let cy = r.y + r.h / 2
          let _ = ctx.press(cx, cy, @kit.MOD_BUTTON1)
          let _ = ctx.release(cx, cy, @kit.MOD_BUTTON1)
          let _ = ctx.render(raster, 200, 120)
          let mut found = -1
          for i = 0; i < events.length(); i = i + 1 {
            match events[i].kind {
              @kit.EventKind::Call =>
                match events[i].token() {
                  Some(t) => found = t
                  None => ()
                }
              _ => ()
            }
          }
          inspect(found, content="11")
        }
        None => inspect("none", content="some")
      }
    }
    None => inspect("none", content="some")
  }
  @kit.close_popups(ctx)
  inspect(@kit.popup_count(ctx), content="0")
  let _ = ctx.free()
  let _ = raster.free()
  let _ = root.free()
  @bui.text_sync()
}

///|
test "pie menu opens and closes; menubutton items and context_menu contract" {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  @kit.open_pie(
    ctx,
    [@kit.MenuItem::new("A", token=1), @kit.MenuItem::new("B", token=2)],
    title="Pie",
    at_x=50,
    at_y=50,
  )
  inspect(@kit.popup_count(ctx), content="1")
  @kit.close_popups(ctx)
  inspect(@kit.popup_count(ctx), content="0")
  // a context menu request goes through the kit's lookup (open or not)
  let _opened = @kit.context_menu(ctx, 10, 10, 0)
  @kit.close_popups(ctx)
  inspect(@kit.popup_count(ctx), content="0")
  // menu button items can be set on a "menubutton" node
  let mb = @kit.Node::new(@kit.NodeKind::Menubutton).unwrap()
  @kit.menubutton_set_items(
    mb,
    [@kit.MenuItem::new("Cut", token=1), @kit.MenuItem::new("Copy", token=2)],
  )
  // wrong node kinds are ignored by the C side
  let label = @kit.Node::new(@kit.NodeKind::Label).unwrap()
  @kit.menubutton_set_items(label, [@kit.MenuItem::new("X", token=1)])
  let _ = mb.free()
  let _ = label.free()
  let _ = ctx.free()
  let _ = root.free()
  @bui.text_sync()
}
