// Menus, popups and menu buttons (C: BK_open_menu, BK_open_pie,
// BK_close_popups, BK_context_menu, BK_popup*, BK_menu_row_*,
// BK_menubutton_set_items, BKMenuSpec, BK_EV_CALL).

///|
/// One entry of a kit or tray menu (converted to a flattened `@bui.MenuEntry`
/// tree and copied into C `BKMenuSpec` arrays by the menu functions).
///
/// Behavior summary (from `kit_menus.c` and `shell.c`):
/// - A `text` of `""` or `"-"` creates a separator row (`BKMenuSpec.text` is
///   passed as `NULL` for `""` and `"-"` for `"-"`); separators are never picked
///   and never emit `Call`.
/// - Items with non-empty `sub` are submenu parents: picking them opens their
///   submenu (`menu_open_sub`) instead of emitting `Call`, even when `token` is
///   non-zero. `icon`, `checked`, `shortcut` and `enabled` of the parent still
///   apply to how the parent row is drawn.
/// - Leaf items (`sub` empty) that are enabled emit `EventKind::Call` when
///   picked **only for non-zero `token`** in kit popup/pie/menubutton menus
///   (`menu_pick` checks `ref != NULL` after closing popups). Always assign a
///   distinct non-zero `token` to custom actionable leaf items. Tray menus
///   (`Tray::set_menu`) instead emit shell `Call` events via `ShellCallbacks`
///   even when `token == 0` (see `Tray::set_menu`).
pub(all) struct MenuItem {
  /// Item label. `""` (passed to C as `NULL`) or `"-"` renders a separator row;
  /// other strings are shown as the item text and used for menu type-to-search.
  text : String
  /// Kit icon id (`icon_id(name)` / `BK_icon_id`); `0` means no icon. Shown in
  /// kit menus and pies, **not** shown in tray menus (`Tray::set_menu`).
  icon : Int
  /// Shortcut hint text displayed beside the label (e.g. `"Ctrl+S"`; `""` for
  /// none, passed to C as `NULL`). It is a display hint only — bind actual key
  /// shortcuts separately (e.g. `Context::bind`). Not shown in tray menus.
  shortcut : String
  /// Check-mark state passed to `BKMenuSpec.checked`: `-1` no check indicator
  /// (default), `0` unchecked checkbox, `1` checked checkbox. Any other integer
  /// is passed through to C (use `-1`, `0` or `1`). Does not affect whether the
  /// row can be picked. Note `-2` is reserved internally by C for `<optgroup>`
  /// label rows in HTML `<select>` menus.
  checked : Int
  /// Whether the item can be highlighted and picked (`true` by default).
  /// `false` greys the row out and `menu_pick` ignores it without emitting `Call`.
  enabled : Bool
  /// Integer token stored in `BKMenuSpec.ref` (as `token.to_uint64()` cast to
  /// `void*`, never dereferenced by C or the binding's ref hooks) and returned
  /// in `EventRef::Token` (`Event::token()` / `ShellEvent::token()`) when a leaf
  /// item is chosen. Defaults to `0`; in kit `open_menu` / `open_pie` /
  /// `menubutton_set_items` menus a `token` of `0` is `NULL` in C and suppresses
  /// `BK_EV_CALL` emission, so use non-zero tokens for actionable items.
  token : Int
  /// Child items of this item's submenu (`[]` for a leaf item). Non-empty `sub`
  /// makes the item open a submenu when chosen rather than emit `Call`.
  sub : Array[MenuItem]
}

///|
/// Builds a `MenuItem` with optional named fields.
///
/// Defaults: `icon = 0`, `shortcut = ""`, `checked = -1` (no check mark),
/// `enabled = true`, `token = 0` (no `Call` emitted by kit popup menus; use a
/// non-zero token), `sub = []` (leaf item).
///
/// Example:
/// ```mbt nocheck
/// let open_item = MenuItem::new(
///   "Open...",
///   icon=icon_id("COPYDOWN"),
///   shortcut="Ctrl+O",
///   token=1,
/// )
/// let wrap_item = MenuItem::check("Word Wrap", true, token=2, shortcut="Alt+Z")
/// let sep = MenuItem::separator()
/// let recent = MenuItem::new(
///   "Open Recent",
///   sub=[MenuItem::new("a.mbt", token=3), MenuItem::new("b.mbt", token=4)],
/// )
/// let items : Array[MenuItem] = [open_item, wrap_item, sep, recent]
/// let mut token_sum = 0
/// for item in items {
///   token_sum = token_sum + item.token
/// }
/// ignore(token_sum)
/// ignore(recent.sub.length())
/// ()
/// ```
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
/// Builds a separator entry (`MenuItem` with `text = "-"`). Equivalent to
/// `MenuItem::new("-")`; separators draw a dividing line and cannot be picked.
pub fn MenuItem::separator() -> MenuItem {
  MenuItem::new("-")
}

///|
/// Builds a checkable leaf `MenuItem` whose `checked` field is `1` when
/// `checked` is `true` and `0` when `checked` is `false`.
///
/// Optional arguments match `MenuItem::new`: `token` defaults to `0` (pass a
/// non-zero token to receive a `Call` event from kit popup menus), `enabled`
/// defaults to `true`, `icon` defaults to `0` and `shortcut` defaults to `""`.
/// `sub` is always `[]`. The kit does not toggle `checked` automatically when a
/// plain menu item is picked; update your model on `Call` and rebuild the menu
/// items if you want a toggle to flip its check mark.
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
/// Opens a kit popup menu (`"menu"` node) on `ctx` with the given `items` and
/// submenus. Returns `Unit` immediately after creating and queueing the popup;
/// input (`ctx.press`/`release`/`motion`/`key`) and rendering drive it.
///
/// Parameters:
/// - `ctx`: context whose tree/popups receive the menu (its host `emit` callback
///   receives `Call` events — install one with `ctx.set_host` before `Window::new`
///   or on a headless context).
/// - `owner`: node the menu belongs to (`Some(node)` or `None`). Used as the
///   popup's parent/anchor and as `ev.node` for `Call` events; when `None`,
///   `ctx.root` is used as owner/parent (so `ev.node` is then the context root).
///   Opening from a node inside an already-open popup nests under it and closes
///   deeper popups; otherwise opening a new top-level menu closes existing
///   non-parent popups first.
/// - `items`: top-level `MenuItem` entries (`sub` arrays nest submenus). `@kit`
///   flattens them and the C shim builds temporary `BKMenuSpec` arrays and
///   strings, which `BK_open_menu` **deep-copies recursively during this call**
///   (`bk_menuspec_copy`). Temporary C buffers are freed before `open_menu`
///   returns, so callers do not need to retain `items`. `token` values are
///   passed as integer-cast `void * ref` values and are never dereferenced.
/// - `title`: optional title label above the menu (`None` or `""` passes `NULL`
///   to C for no title line).
/// - `at_x` / `at_y`: desired top-left anchor in **window pixels**. **Pass both
///   explicitly when you want point placement.** Placement logic in C
///   (`BK_open_menu` uses `at_x` only if `at_x > -100000 && at_y > -100000 &&
///   (at_x != 0 || at_y != 0)`):
///   - Both given (and not both `0`): placed at `(at_x, at_y)` window pixels,
///     clamped horizontally into `[0, win_w - menu_w]` and flipped above `at_y`
///     when it would overflow the bottom of the window. Exact `(0, 0)` fails
///     C's `(at_x || at_y)` test and falls back to owner placement instead!
///   - Either omitted: `@bui.open_menu` substitutes `-1` for a missing
///     coordinate (not `-100000`), so C treats `(-1, -1)` as an **explicit
///     point** near the top-left (`x` clamped to `0`, `y = -1`) — **not** the
///     pointer and **not** below `owner` (`BK_open_menu` never reads the pointer).
///   - To get C's default placement **below `owner` (or `ctx.root` when `owner`
///     is `None`)**, flipping above when no room below, pass `at_x=-100000,
///     at_y=-100000` (either coordinate `<= -100000` disables explicit-point
///     placement).
///
/// Selection and events:
/// - Picking an enabled leaf (`sub` empty) with non-zero `token` closes all
///   popups first, then emits `EventKind::Call` (`BK_EV_CALL`) through
///   `ctx`'s host `emit` on the owner node (`owner` or `ctx.root`), with
///   `ref = token` (`EventRef::Token(token)`, so `ev.token()` returns
///   `Some(token)`), `a = 0.0` and `b = 0.0`.
/// - Items with `token = 0` have `ref == NULL` and emit **no** `Call` from
///   `menu_pick` (they only fall back to `popup_pick` / dropdown value handling
///   for kit-owned dropdowns). Submenu parents open submenus instead; separators
///   and disabled items do nothing. At most `BK_MAX_POPUPS` popups fit; if the
///   popup stack is already full, the new menu is freed without opening.
///
/// Example:
/// ```mbt nocheck
/// let root = Node::new(NodeKind::Frame).unwrap()
/// let ctx = Context::new(root)
/// ctx.set_host(Some(Host::new(emit=fn(ev : Event) -> Unit {
///   match ev.kind {
///     EventKind::Call => ignore(ev.token())
///     _ => ()
///   }
/// })))
/// let _ = ctx.configure(320, 240)
/// let items : Array[MenuItem] = [
///   MenuItem::new("Open", token=101, shortcut="Ctrl+O"),
///   MenuItem::separator(),
///   MenuItem::check("Read Only", false, token=102),
/// ]
/// open_menu(ctx, None, items, title="File", at_x=24, at_y=32)
/// let count = popup_count(ctx)
/// if count > 0 {
///   match popup(ctx, 0) {
///     Some(menu) => {
///       ignore(menu_row_count(menu))
///       ignore(menu_row_text(menu, 0))
///       ignore(menu_row_rect(menu, 0))
///     }
///     None => ()
///   }
/// }
/// close_popups(ctx)
/// let _ = ctx.free()
/// let _ = root.free()
/// ()
/// ```
///
/// C: `void BK_open_menu(BKContext * ctx, BKNode * owner, const BKMenuSpec * items, int n, const char * title, int at_x, int at_y)`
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
/// Opens a radial pie menu (`"pie"` node) centered on `ctx`, picking items by
/// direction (Blender order W, E, S, N, NW, NE, SW, SE for the first 8 ring
/// slots).
///
/// - `items` and `title` are deep-copied by C during the call (`bk_menuspec_copy`
///   into `PieData`), so temporary `Array[MenuItem]` literals are safe; `sub`
///   items open child pie levels (`menu_open_sub` -> `BK_open_pie`).
/// - Maximum **8** ring items per level (`PIE_MAX_ITEMS`): when more than 8
///   top-level items are passed, C shows the first **7** plus an eighth `"More"`
///   item containing items `8..` as a submenu.
/// - Center position `(at_x, at_y)` is in **window pixels** relative to the
///   context's window origin. C uses an explicit center only when **both**
///   `at_x > -100000` and `at_y > -100000`. When either coordinate is omitted
///   (`None` defaults to `-100000` in `@bui.open_pie`) or `<= -100000`, **both**
///   center coordinates fall back to the context's last known pointer position
///   (`ctx->pointer_x`, `ctx->pointer_y` — window coordinates, not screen cursor
///   coordinates). Passing just one coordinate therefore centers on the
///   pointer for both axes.
/// - Selection behavior matches kit menus (`menu_pick` / pie pick): an enabled
///   leaf with non-zero `token` closes popups and emits `EventKind::Call` via
///   `ctx`'s host `emit` on the **context root node** (`ev.node` is `ctx.root`
///   for pies, `ev.token()` = `Some(token)`, `a = 0.0`, `b = 0.0`); `token = 0`
///   emits no `Call`. Pie menus opened while a key is held use release-to-pick
///   behavior (`key` tracking in `PieData`); otherwise click/direction style.
///
/// C: `void BK_open_pie(BKContext * ctx, const BKMenuSpec * items, int n, const char * title, int at_x, int at_y)`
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
/// Closes **all** open popups in `ctx` immediately (`BK_close_popups` ->
/// `bk_close_popups_after(ctx, NULL)`): pops and frees every open popup node
/// (menus, submenus, pies, dropdown lists, pickers, popover panels), drops
/// context references into them (animations, focus/edit links, undo steps),
/// restores popover bodies to their owners and requests a redraw.
///
/// Returns `Unit`. No-op when no popups are open. Equivalent to calling
/// `ctx.close_popups()`. Any borrowed `Node` handle previously obtained from
/// `popup(ctx, i)` (or submenu handles into a popup) refers to freed popup C
/// nodes afterwards — never use them after `close_popups` returns. Popups also
/// close automatically on an outside click, when a menu item is picked, or when
/// a new non-nested top-level popup opens.
///
/// C: `void BK_close_popups(BKContext * ctx)`
pub fn close_popups(ctx : Context) -> Unit {
  @bui.close_popups(ctx.inner)
}

///|
/// Runs the kit's right-click / context-menu handling at `(x, y)` in **window
/// pixels** with modifier bitmask `mods` (`MOD_SHIFT`, `MOD_CTRL`, `MOD_ALT`,
/// etc.; pass `0` for none). Equivalent to `ctx.context_menu(x, y, mods)`.
///
/// What C (`in_BK_context_menu` in `kit_core.c`) actually does:
/// - Routes extra-button press to a grabbed custom node if applicable, or
///   cancels an in-progress drag (right-click cancels drags like Escape), or
///   forwards a right-button press to an enabled button widget under the
///   pointer (`buttons_target`) — those paths return early with their handler's
///   result.
/// - Otherwise hides tooltip, closes modal/edit state, delivers raw
///   `EventKind::Press` (button 3) to an `"events"` node under the pointer,
///   closes existing popups when outside them, then walks up from the hit node
///   looking for an enabled non-popup node with built-in context items
///   (`cls->context_items`, such as screen/area context menus) or value-widget
///   default items (`CLS_VALUE` gets `"Copy Value"`, `"Paste Value"`, separator,
///   `"Reset to Default Value"`), and opens that via `BK_open_menu` at `(x, y)`.
///   C does **not** read a `"contextmenu"` string property. For a completely
///   custom context menu, handle right-click (`Press` with button 3 on an
///   events-capable node) yourself and call `open_menu` with non-zero tokens.
///
/// **Return value caveat**: returns `true` iff C's `int` return is non-zero —
/// **not** "a menu opened". The normal bottom of `in_BK_context_menu` ends with
/// unconditional `return 1` even when **no context menu was opened** (e.g. it
/// only closed old popups), so this function returns `true` on a plain empty
/// background click. To tell whether a popup menu actually opened, compare
/// `popup_count(ctx)` before and after and inspect `popup(ctx, ...)`.
///
/// C: `int BK_context_menu(BKContext * ctx, int x, int y, int mods)`
pub fn context_menu(ctx : Context, x : Int, y : Int, mods : Int) -> Bool {
  @bui.context_menu(ctx.inner, x, y, mods) != 0
}

///|
/// Returns the number of currently open popups in `ctx` (`ctx->npopups`).
///
/// Counts kit popups tracked in `ctx->popups`: menu popups (`open_menu`,
/// context menus, dropdown/select menus, menubutton menus), submenus, pie menus
/// (`open_pie`), swatch color pickers and popover panels. Tooltips are stored
/// separately (`ctx->tip_shown`) and are **not** counted. Stack order is
/// bottom-to-top: index `0` is the outermost/bottom-most popup and
/// `popup_count(ctx) - 1` is the top-most/most recently opened popup. Returns
/// `0` when no popups are open.
///
/// C: `int BK_popup_count(const BKContext * ctx)`
pub fn popup_count(ctx : Context) -> Int {
  @bui.popup_count(ctx.inner)
}

///|
/// Returns a **borrowed** `Node` handle to open popup `i` in `ctx`'s popup
/// stack (`0 <= i < popup_count(ctx)`), or `None` when `i` is negative or
/// `>= popup_count(ctx)`.
///
/// The returned `Node` has `owned = false` (and borrowed underlying `@bui`
/// box): `node.free()` on it is a safe no-op returning `false`. Popup nodes are
/// owned and freed by the context when closed — any `popup(ctx, i)` handle
/// becomes a dangling pointer once the popup closes (via `close_popups`, item
/// pick, outside click or replacement), so use it only while it is open and
/// re-query by index when needed. Pass the result to `menu_row_count`,
/// `menu_row_text` and `menu_row_rect` to inspect menu/pie rows (`node.kind()`
/// is `"menu"` for standard menus and `"pie"` for pie menus).
///
/// C: `BKNode * BK_popup(BKContext * ctx, int i)`
pub fn popup(ctx : Context, i : Int) -> Node? {
  match @bui.popup(ctx.inner, i) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// Returns a **borrowed** `Node` handle to the logical owner of open popup `i`
/// (`ctx->popups[i]->parent`), or `None` when `i` is out of range (`i < 0` or
/// `i >= popup_count(ctx)`) or that parent pointer is `NULL`.
///
/// Value of the owner for different popups: for `open_menu` it is the `owner`
/// argument when `Some`, otherwise `ctx.root`; for `open_pie` it is `ctx.root`;
/// for menubutton/dropdown/swatch/popover popups it is the widget node that
/// opened them; for a submenu popup it is the parent `"menu"` node (passed as
/// `owner` to `bk_open_popup` in `menu_open_sub`). Returned handle is borrowed
/// (`owned = false`): `free()` is a no-op returning `false`, and validity ends
/// when the popup closes or owner is freed.
///
/// C: `BKNode * BK_popup_owner(const BKContext * ctx, int i)`
pub fn popup_owner(ctx : Context, i : Int) -> Node? {
  match @bui.popup_owner(ctx.inner, i) {
    Some(inner) => Some(node_wrap(inner, false))
    None => None
  }
}

///|
/// Returns the number of **rows** in an open menu (`"menu"` node) or pie menu
/// (`"pie"` node), or `0` for any other node kind (checked by C class pointer
/// `bk_cls_menu` / `bk_cls_pie`).
///
/// Details (`menu_items` in `kit_menus.c`):
/// - Counts **all rows including separators and disabled items** — it is a row
///   count, not a count of selectable items. Rows are indexed `0` to
///   `count - 1`. An `open_menu` `title` is drawn in a separate title strip
///   above row `0` and is not counted as a row.
/// - When the user has typed a type-to-search query in the menu, `menu_items`
///   returns the **filtered** search result list, so `menu_row_count` (and
///   `menu_row_text`/`menu_row_rect` with the same index) reflect the filtered
///   rows currently shown rather than the original full item list.
/// - For pies, returns the pie level's item count (capped at `8` with `"More"`
///   folding done by `open_pie`).
///
/// C: `int BK_menu_row_count(BKNode * menu)`
pub fn menu_row_count(menu : Node) -> Int {
  @bui.menu_row_count(menu.inner)
}

///|
/// Returns `Some(rect)` with the bounding rectangle of row `row` of an open
/// menu or pie node **in window pixels** (`Rect` fields `x`, `y`, `w`, `h`), or
/// `None` when `row < 0`, `row >= menu_row_count(menu)`, or `menu` is not a menu
/// or pie node (so `menu_row_count` is `0`).
///
/// `@kit` checks `0 <= row < menu_row_count(menu)` before calling C (C's
/// `BK_menu_row_rect` itself does not range-check `i`), so out-of-range indices
/// safely return `None`. Rects are returned for separator rows too (they are
/// rows, with shorter separator height). For standard menus, `x`/`w` exclude
/// horizontal menu padding and `y`/`h` account for padding, title strip and row
/// heights; for pies, C returns the item's animated rectangle around the pie
/// center (which moves outward while the open animation `n->anim` runs).
/// Geometry reflects current layout — call `ctx.configure` or render the frame
/// first when you need final laid-out positions.
///
/// C: `void BK_menu_row_rect(BKNode * menu, int i, int r[4])`
pub fn menu_row_rect(menu : Node, row : Int) -> Rect? {
  if row < 0 || row >= menu_row_count(menu) {
    return None
  }
  let r : FixedArray[Int] = [0, 0, 0, 0]
  @bui.menu_row_rect(menu.inner, row, r)
  Some({ x: r[0], y: r[1], w: r[2], h: r[3] })
}

///|
/// Returns `Some(text)` with the label of row `row` of an open menu or pie
/// node, or `None` when `row` is out of range (`row < 0` or
/// `row >= menu_row_count(menu)`) or C's text is NULL/empty.
///
/// **Separator rows return `Some("-")`, not `None`**: C's `bk_menuspec_copy`
/// replaces `NULL` separator text with `"-"`, and `@kit` only maps `""` (and
/// NULL) to `None`. When you only want actionable labels, filter out strings
/// equal to `"-"` yourself. Indices
/// match `menu_row_count` and `menu_row_rect`, including filtered search rows
/// while a type-to-search query is active. The menu `title` is not row `0` and
/// is not returned here.
///
/// C: `const char * BK_menu_row_text(BKNode * menu, int i)`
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
/// Sets the dropdown items of a `"menubutton"` widget node (such as nodes made
/// with `Node::new(NodeKind::Menubutton)`), supporting nested `sub` submenus.
///
/// - Deep-copied by C during the call: `BK_menubutton_set_items` frees the
///   button's previous item specs and stores a recursive `bk_menuspec_copy`
///   (`text`, `shortcut`, `sub` strings/arrays copied, integer `token` refs
///   retained safely via ref hooks). Temporary `Array[MenuItem]` literals do
///   not need to outlive the call; the copy is kept until replaced by another
///   `menubutton_set_items` call or freed with the button node.
/// - **Other node kinds are ignored**: C checks `n->cls == &bk_cls_menubutton`
///   and returns without touching non-`menubutton` nodes. Return type is `Unit`
///   (no success flag) because C returns `void`.
/// - Unlike tray menus, menubutton menus are kit menus and **do** show `icon`
///   and `shortcut`, plus `checked` marks and separators. Items also work with
///   type-to-search and keyboard navigation inside the opened menu.
/// - Clicking (or pressing Return/space on) the menubutton toggles its dropdown
///   (`menubutton_open` via `bk_open_popup` with `owner` = the button node);
///   hovering an adjacent sibling menubutton switches open menus. Picking an
///   enabled leaf item with non-zero `token` closes popups and emits
///   `EventKind::Call` through `ctx`'s host `emit` with `ev.node` = the
///   menubutton node, `ev.token()` = `Some(token)`, `a = 0.0`, `b = 0.0`.
///   Use non-zero `token` values (`token = 0` suppresses `Call` in `menu_pick`).
///
/// C: `void BK_menubutton_set_items(BKNode * button, const BKMenuSpec * items, int n)`
pub fn menubutton_set_items(button : Node, items : Array[MenuItem]) -> Unit {
  let entries = flatten_menu(items)
  @bui.menubutton_set_items(button.inner, entries, top_count=items.length())
}
