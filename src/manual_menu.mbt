// Hand-written bindings: menu item arrays (BKMenuSpec trees are flattened
// into parallel arrays; submenus are slices [sub_start, sub_start+sub_count)).

///|
/// One menu entry for the manual menu bindings. `sub_start`/`sub_count`
/// slice `Array[MenuEntry]` for a submenu (`sub_count` 0: none). `token` is
/// stored in `BKMenuSpec.ref` and comes back as the `ref` of a `BK_EV_CALL`
/// event.
///
/// Submenu items are stored in the same flat `Array[MenuEntry]` after the
/// top-level entries: pass `top_count` (the top-level item count) to the menu
/// function and give each parent entry a `sub_start`/`sub_count` range inside
/// that same array. The kit copies the menu specs before returning.
pub(all) struct MenuEntry {
  /// Item label. `""` is passed to C as `NULL`; `""` or `"-"` makes the entry a
  /// menu separator.
  text : String
  /// Icon id shown next to the label (`0` for none).
  icon : Int
  /// Shortcut text shown next to the label (`""` passes `NULL` to C).
  shortcut : String
  /// Check state: `-1` for no check indicator, `0`/`1` for an unchecked or
  /// checked checkbox.
  checked : Int
  /// When `false`, the item is disabled (greyed out and not selectable).
  enabled : Bool
  /// Opaque integer token stored in `BKMenuSpec.ref` and returned as the `ref`
  /// of a `BK_EV_CALL` event. Passed as a small integer cast to `void *`, never
  /// dereferenced by these bindings, and ignored by the package's ref hooks
  /// (so do not put a malloc'd/raw heap pointer here).
  token : UInt64
  /// Index in the flat `items` array where this entry's submenu slice starts
  /// (only used when `sub_count > 0` and `sub_start + sub_count` fits `items`).
  sub_start : Int
  /// Number of entries in this entry's submenu slice (`0` for no submenu).
  /// The slice covers `items[sub_start]` up to but not including
  /// `items[sub_start + sub_count]`.
  sub_count : Int
}

///|
/// Builds a `MenuEntry` from named optional arguments. Defaults: `text` `""`,
/// `icon` `0`, `shortcut` `""`, `checked` `-1`, `enabled` `true`, `token` `0UL`,
/// `sub_start` `0`, `sub_count` `0`.
pub fn MenuEntry::new(
  text? : String,
  icon? : Int,
  shortcut? : String,
  checked? : Int,
  enabled? : Bool,
  token? : UInt64,
  sub_start? : Int,
  sub_count? : Int
) -> MenuEntry {
  {
    text: text.unwrap_or(""),
    icon: icon.unwrap_or(0),
    shortcut: shortcut.unwrap_or(""),
    checked: checked.unwrap_or(-1),
    enabled: enabled.unwrap_or(true),
    token: token.unwrap_or(0UL),
    sub_start: sub_start.unwrap_or(0),
    sub_count: sub_count.unwrap_or(0),
  }
}

///|
fn menu_entry_arrays(
  items : Array[MenuEntry]
) -> (FixedArray[String], FixedArray[Int], FixedArray[String], FixedArray[Int], FixedArray[Int], FixedArray[UInt64], FixedArray[Int], FixedArray[Int]) {
  let n = items.length()
  let texts = FixedArray::make(n, "")
  let icons = FixedArray::make(n, 0)
  let shortcuts = FixedArray::make(n, "")
  let checked = FixedArray::make(n, -1)
  let enabled = FixedArray::make(n, 1)
  let refs = FixedArray::make(n, 0UL)
  let sub = FixedArray::make(n, 0)
  let nsub = FixedArray::make(n, 0)
  for i = 0; i < n; i = i + 1 {
    let e = items[i]
    texts[i] = e.text
    icons[i] = e.icon
    shortcuts[i] = e.shortcut
    checked[i] = e.checked
    enabled[i] = if e.enabled { 1 } else { 0 }
    refs[i] = e.token
    sub[i] = e.sub_start
    nsub[i] = e.sub_count
  }
  (texts, icons, shortcuts, checked, enabled, refs, sub, nsub)
}

///|
#borrow(ctx, owner, texts, icons, shortcuts, checked, enabled, refs, sub, nsub, title)
extern "c" fn mbx_open_menu_ffi(
  ctx : Context,
  owner : UInt64,
  texts : FixedArray[String],
  icons : FixedArray[Int],
  shortcuts : FixedArray[String],
  checked : FixedArray[Int],
  enabled : FixedArray[Int],
  refs : FixedArray[UInt64],
  sub : FixedArray[Int],
  nsub : FixedArray[Int],
  n : Int,
  n_top : Int,
  title : String,
  at_x : Int,
  at_y : Int
) -> Unit = "mbx_open_menu"

///|
/// C: `void BK_open_menu(BKContext * ctx, BKNode * owner, const BKMenuSpec * items, int n, const char * title, int at_x, int at_y)`
///
/// Opens a popup menu (`items` flattened; submenus are slices). `owner` may be
/// `None` for no owner node. `top_count` is the number of top-level entries
/// passed to C (default `items.length()`; values `<= 0` or `> items.length()`
/// also fall back to `items.length()` in the C shim). Submenu items should sit
/// after `top_count` and be referenced by `sub_start`/`sub_count`. `title`
/// defaults to `""` (passed to C as `NULL` when empty). `at_x`/`at_y` default to
/// `-1`, letting the kit place the menu at the pointer. The temporary C spec
/// array and duplicated strings are freed by the shim before returning.
pub fn open_menu(
  ctx : Context,
  owner : Node?,
  items : Array[MenuEntry],
  top_count? : Int,
  title? : String,
  at_x? : Int,
  at_y? : Int
) -> Unit {
  let (texts, icons, shortcuts, checked, enabled, refs, sub, nsub) = menu_entry_arrays(items)
  let owner_raw = match owner {
    Some(n) => node_handle_id(n)
    None => 0UL
  }
  mbx_open_menu_ffi(
    ctx,
    owner_raw,
    texts,
    icons,
    shortcuts,
    checked,
    enabled,
    refs,
    sub,
    nsub,
    items.length(),
    top_count.unwrap_or(items.length()),
    title.unwrap_or(""),
    at_x.unwrap_or(-1),
    at_y.unwrap_or(-1),
  )
}

///|
#borrow(ctx, texts, icons, shortcuts, checked, enabled, refs, sub, nsub, title)
extern "c" fn mbx_open_pie_ffi(
  ctx : Context,
  texts : FixedArray[String],
  icons : FixedArray[Int],
  shortcuts : FixedArray[String],
  checked : FixedArray[Int],
  enabled : FixedArray[Int],
  refs : FixedArray[UInt64],
  sub : FixedArray[Int],
  nsub : FixedArray[Int],
  n : Int,
  n_top : Int,
  title : String,
  at_x : Int,
  at_y : Int
) -> Unit = "mbx_open_pie"

///|
/// C: `void BK_open_pie(BKContext * ctx, const BKMenuSpec * items, int n, const char * title, int at_x, int at_y)`
///
/// Opens a pie menu centred at `(at_x, at_y)` in window pixels. `at_x`/`at_y`
/// default to `-100000`, which lets either coordinate follow the pointer (the
/// C convention). `items` are flattened exactly as for `open_menu`: `top_count`
/// top-level entries (default `items.length()`) plus any submenu items placed
/// after them and referenced by `sub_start`/`sub_count`. `title` defaults to
/// `""` (`NULL` in C). Temporary C arrays are freed before returning.
pub fn open_pie(
  ctx : Context,
  items : Array[MenuEntry],
  top_count? : Int,
  title? : String,
  at_x? : Int,
  at_y? : Int
) -> Unit {
  let (texts, icons, shortcuts, checked, enabled, refs, sub, nsub) = menu_entry_arrays(items)
  mbx_open_pie_ffi(
    ctx,
    texts,
    icons,
    shortcuts,
    checked,
    enabled,
    refs,
    sub,
    nsub,
    items.length(),
    top_count.unwrap_or(items.length()),
    title.unwrap_or(""),
    at_x.unwrap_or(-100000),
    at_y.unwrap_or(-100000),
  )
}

///|
#borrow(button, texts, icons, shortcuts, checked, enabled, refs, sub, nsub)
extern "c" fn mbx_menubutton_set_items_ffi(
  button : Node,
  texts : FixedArray[String],
  icons : FixedArray[Int],
  shortcuts : FixedArray[String],
  checked : FixedArray[Int],
  enabled : FixedArray[Int],
  refs : FixedArray[UInt64],
  sub : FixedArray[Int],
  nsub : FixedArray[Int],
  n : Int,
  n_top : Int
) -> Unit = "mbx_menubutton_set_items"

///|
/// C: `void BK_menubutton_set_items(BKNode * button, const BKMenuSpec * items, int n)`
///
/// Sets the dropdown items of a `"menubutton"` (copied, including submenu
/// specs and retained `token` refs via the ref hooks; other node kinds are
/// left alone). `top_count` is the number of top-level entries (default
/// `items.length()`, also used when `top_count <= 0` or `> items.length()`);
/// submenu entries sit later in `items` and are referenced by
/// `sub_start`/`sub_count`.
pub fn menubutton_set_items(
  button : Node,
  items : Array[MenuEntry],
  top_count? : Int
) -> Unit {
  let (texts, icons, shortcuts, checked, enabled, refs, sub, nsub) = menu_entry_arrays(items)
  mbx_menubutton_set_items_ffi(
    button,
    texts,
    icons,
    shortcuts,
    checked,
    enabled,
    refs,
    sub,
    nsub,
    items.length(),
    top_count.unwrap_or(items.length()),
  )
}

///|
#borrow(tray, texts, icons, shortcuts, checked, enabled, refs, sub, nsub)
extern "c" fn mbx_tray_set_menu_ffi(
  tray : Tray,
  texts : FixedArray[String],
  icons : FixedArray[Int],
  shortcuts : FixedArray[String],
  checked : FixedArray[Int],
  enabled : FixedArray[Int],
  refs : FixedArray[UInt64],
  sub : FixedArray[Int],
  nsub : FixedArray[Int],
  n : Int,
  n_top : Int
) -> Int = "mbx_tray_set_menu"

///|
/// C: `int BK_tray_set_menu(BKTray * tray, const BKMenuSpec * items, int n)`
///
/// Sets the tray icon's menu (specs copied and `token` refs retained while set;
/// an empty `items` array passes `n = 0` and removes the menu). `top_count`
/// limits the number of top-level entries (default `items.length()`, also used
/// when `top_count <= 0` or `> items.length()`). Per C `BK_tray_set_menu`,
/// `icon` and `shortcut` are not shown in tray menus (`"-"`/`""` text still
/// makes a separator). Returns `true` when C `BK_tray_set_menu` returns
/// nonzero (the OS tray update succeeded), `false` otherwise.
pub fn tray_set_menu(tray : Tray, items : Array[MenuEntry], top_count? : Int) -> Bool {
  let (texts, icons, shortcuts, checked, enabled, refs, sub, nsub) = menu_entry_arrays(items)
  mbx_tray_set_menu_ffi(
    tray,
    texts,
    icons,
    shortcuts,
    checked,
    enabled,
    refs,
    sub,
    nsub,
    items.length(),
    top_count.unwrap_or(items.length()),
  ) != 0
}
