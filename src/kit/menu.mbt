// Menus, popups and menu buttons (C: BK_open_menu, BK_open_pie,
// BK_close_popups, BK_context_menu, BK_popup*, BK_menu_row_*,
// BK_menubutton_set_items, BKMenuSpec, BK_EV_CALL).

///|
/// One entry of a menu (see `@bui.MenuEntry`; flattened for the C API).
/// `text` of `""` or `"-"` is a separator; `checked` is `-1` (no mark), `0`
/// or `1`; `token` comes back in `EventRef::Token` of a `Call` event when
/// the item is picked.
pub(all) struct MenuItem {
  /// Item label (`""` or `"-"` renders a separator row).
  text : String
  /// Icon id (see `icon_id`); `0` for no icon.
  icon : Int
  /// Shortcut hint text shown beside the label (`""` for none).
  shortcut : String
  /// Check mark state: `-1` no mark (default), `0` unchecked, `1` checked.
  checked : Int
  /// Whether the item can be picked (default `true`).
  enabled : Bool
  /// Value returned by `Event::token()` in `EventRef::Token` on a `Call` event.
  token : Int
  /// Child items of a submenu (`[]` for a leaf item).
  sub : Array[MenuItem]
}

///|
/// Builds a `MenuItem` (`icon = 0`, `shortcut = ""`, `checked = -1`, `enabled = true`, `token = 0`, `sub = []` defaults).
pub fn MenuItem::new(
  text : String,
  icon? : Int,
  shortcut? : String,
  checked? : Int,
  enabled? : Bool,
  token? : Int,
  sub? : Array[MenuItem]
) -> MenuItem {
  {
    text,
    icon: icon.unwrap_or(0),
    shortcut: shortcut.unwrap_or(""),
    checked: checked.unwrap_or(-1),
    enabled: enabled.unwrap_or(true),
    token: token.unwrap_or(0),
    sub: sub.unwrap_or([]),
  }
}

///|
/// A separator line (`"-"`).
pub fn MenuItem::separator() -> MenuItem {
  MenuItem::new("-")
}

///|
/// A checkable item (`checked` `true`: a check mark).
pub fn MenuItem::check(
  text : String,
  checked : Bool,
  token? : Int,
  enabled? : Bool,
  icon? : Int,
  shortcut? : String
) -> MenuItem {
  MenuItem::new(
    text,
    icon?=icon,
    shortcut?=shortcut,
    checked?=Some(if checked { 1 } else { 0 }),
    enabled?=enabled,
    token?=token,
  )
}

///|
fn bui_entry_of(item : MenuItem, sub_start : Int, sub_count : Int) -> @bui.MenuEntry {
  @bui.MenuEntry::new(
    text=item.text,
    icon=item.icon,
    shortcut=item.shortcut,
    checked=item.checked,
    enabled=item.enabled,
    token=item.token.to_uint64(),
    sub_start=sub_start,
    sub_count=sub_count,
  )
}

///|
fn layout_menu_children(
  children : Array[MenuItem],
  out : Array[@bui.MenuEntry]
) -> (Int, Int) {
  let n = children.length()
  if n == 0 {
    return (0, 0)
  }
  let start = out.length()
  for i = 0; i < n; i = i + 1 {
    out.push(@bui.MenuEntry::new())
  }
  for i = 0; i < n; i = i + 1 {
    let (cs, cn) = layout_menu_children(children[i].sub, out)
    out[start + i] = bui_entry_of(children[i], cs, cn)
  }
  (start, n)
}

///|
fn flatten_menu(items : Array[MenuItem]) -> Array[@bui.MenuEntry] {
  let n = items.length()
  let out : Array[@bui.MenuEntry] = []
  for i = 0; i < n; i = i + 1 {
    out.push(@bui.MenuEntry::new())
  }
  for i = 0; i < n; i = i + 1 {
    let (cs, cn) = layout_menu_children(items[i].sub, out)
    out[i] = bui_entry_of(items[i], cs, cn)
  }
  out
}

///|
/// C: `void BK_open_menu(BKContext * ctx, BKNode * owner, const BKMenuSpec * items, int n, const char * title, int at_x, int at_y)`
///
/// Opens a popup menu (submenus via `MenuItem.sub`). `owner` is the node
/// the menu belongs to (optional); `at_x`/`at_y` of `None` place it at the
/// pointer.
pub fn open_menu(
  ctx : Context,
  owner : Node?,
  items : Array[MenuItem],
  title? : String,
  at_x? : Int,
  at_y? : Int
) -> Unit {
  let entries = flatten_menu(items)
  let owner_bui : @bui.Node? = match owner {
    Some(n) => Some(n.inner)
    None => None
  }
  @bui.open_menu(
    ctx.inner,
    owner_bui,
    entries,
    top_count=items.length(),
    title?=title,
    at_x?=at_x,
    at_y?=at_y,
  )
}

///|
/// C: `void BK_open_pie(BKContext * ctx, const BKMenuSpec * items, int n, const char * title, int at_x, int at_y)`
///
/// Opens a pie menu centred at `(at_x, at_y)` in window pixels (`None`
/// follows the pointer).
pub fn open_pie(
  ctx : Context,
  items : Array[MenuItem],
  title? : String,
  at_x? : Int,
  at_y? : Int
) -> Unit {
  let entries = flatten_menu(items)
  @bui.open_pie(
    ctx.inner,
    entries,
    top_count=items.length(),
    title?=title,
    at_x?=at_x,
    at_y?=at_y,
  )
}

///|
/// C: `void BK_close_popups(BKContext * ctx)`
pub fn close_popups(ctx : Context) -> Unit {
  @bui.close_popups(ctx.inner)
}

///|
/// C: `int BK_context_menu(BKContext * ctx, int x, int y, int mods)`
///
/// Opens the context menu of the node under `(x, y)` (from its
/// `"contextmenu"` property); returns whether one opened.
pub fn context_menu(ctx : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.context_menu(ctx.inner, x, y, mods) != 0
}

///|
/// C: `int BK_popup_count(const BKContext * ctx)`
///
/// Number of open popups (menus, dropdowns, tooltips).
pub fn popup_count(ctx : Context) -> Int {
  @bui.popup_count(ctx.inner)
}

///|
/// C: `BKNode * BK_popup(BKContext * ctx, int i)`
///
/// Open popup `i` (borrowed).
pub fn popup(ctx : Context, i : Int) -> Node? {
  match @bui.popup(ctx.inner, i) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// C: `BKNode * BK_popup_owner(const BKContext * ctx, int i)`
///
/// The node popup `i` belongs to (borrowed).
pub fn popup_owner(ctx : Context, i : Int) -> Node? {
  match @bui.popup_owner(ctx.inner, i) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// C: `int BK_menu_row_count(BKNode * menu)`
///
/// Number of selectable rows of an open menu (or pie).
pub fn menu_row_count(menu : Node) -> Int {
  @bui.menu_row_count(menu.inner)
}

///|
/// C: `void BK_menu_row_rect(BKNode * menu, int i, int r[4])`
///
/// The rectangle of row `i` of an open menu, or `None` when it has no rows.
pub fn menu_row_rect(menu : Node, row : Int) -> Rect? {
  if row < 0 || row >= menu_row_count(menu) {
    return None
  }
  let r : FixedArray[Int] = [0, 0, 0, 0]
  @bui.menu_row_rect(menu.inner, row, r)
  Some({ x: r[0], y: r[1], w: r[2], h: r[3] })
}

///|
/// C: `const char * BK_menu_row_text(BKNode * menu, int i)`
///
/// The label of row `i`, or `None` for a separator / out of range.
pub fn menu_row_text(menu : Node, row : Int) -> String? {
  if row < 0 || row >= menu_row_count(menu) {
    return None
  }
  match @bui.menu_row_text(menu.inner, row) {
    Some(t) => if t == "" { None } else { Some(t) }
    None => None
  }
}

///|
/// C: `void BK_menubutton_set_items(BKNode * button, const BKMenuSpec * items, int n)`
///
/// Sets the dropdown items of a `"menubutton"` node.
pub fn menubutton_set_items(button : Node, items : Array[MenuItem]) -> Unit {
  let entries = flatten_menu(items)
  @bui.menubutton_set_items(button.inner, entries, top_count=items.length())
}
