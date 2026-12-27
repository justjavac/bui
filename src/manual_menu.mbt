// Hand-written bindings: menu item arrays (BKMenuSpec trees are flattened
// into parallel arrays; submenus are slices [sub_start, sub_start+sub_count)).

///|
/// One menu entry used by `open_menu`, `open_pie`, `menubutton_set_items` and
/// `tray_set_menu` (a MoonBit-side value flattened into `BKMenuSpec` specs).
///
/// Submenus use slices of the same flat `Array[MenuEntry]`: pass `top_count`
/// top-level entries and place submenu entries later in the array, pointing
/// each parent at `items[sub_start .. sub_start + sub_count]`. Slices need not
/// sit contiguously after their parent, and submenu items can themselves have
/// `sub_start`/`sub_count` slices (nested submenus). Slices must be acyclic:
/// kit deep-copies `sub`/`nsub` recursively, so a slice that reaches its own
/// ancestor causes infinite recursion/stack overflow. Slices where
/// `sub_count <= 0` or `sub_start < 0` or `sub_start + sub_count > items.length()`
/// are ignored by the shim (`sub = NULL, nsub = 0`).
pub(all) struct MenuEntry {
  /// Item label text (`""` passed to C as `NULL`). `""` (NULL in C) or `"-"`
  /// makes a non-selectable menu separator (kit normalizes NULL text to `"-"`
  /// when copying specs). Separator rows are not chosen and ignore `checked`.
  text : String
  /// Kit icon id drawn next to the label (`0` for no icon; get ids with
  /// `icon_id("FILE_FOLDER")` or `icon_id` names). Also enables a reserved
  /// icon/check column when nonzero. Ignored by `tray_set_menu` (OS tray menus
  /// do not show `icon`).
  icon : Int
  /// Display-only shortcut hint text drawn right-aligned beside the label
  /// (`""` passed as `NULL`). Not bound as a hotkey by menus — register global
  /// hotkeys separately (e.g. `BK_bind`/`bind` with a `ref`). Ignored by
  /// `tray_set_menu`. Also surfaced as a11y description on menu rows.
  shortcut : String
  /// Check indicator state: `-1` for none (default), `0` for an unchecked
  /// checkbox/radio mark, `1` for checked. (`< 0` values other than `-1` still
  /// skip the `checked >= 0` indicator column in menu layout.) Shown as a
  /// check mark in tray menus too (`-1` = none).
  checked : Int
  /// When `false`, the item is greyed out and cannot be chosen (`true` =
  /// enabled). Has no effect on separator styling beyond separators already
  /// being non-selectable.
  enabled : Bool
  /// Opaque integer token stored in `BKMenuSpec.ref` (`void *` cast from
  /// `UInt64`) and returned in callbacks. Never dereferenced by C; `@bui`'s
  /// ref hooks (`mbx_ref_retain`/`mbx_ref_release`) only touch their own
  /// `MbRefRec` records and ignore raw token integers, so tokens are neither
  /// heap-retained nor freed (do NOT store a raw pointer expecting ref-count
  /// management, and never store a pointer you will later dereference via
  /// `cstr_from_raw`).
  ///
  /// For `open_menu`, `open_pie` and `menubutton_set_items`, `token` must be
  /// nonzero (`ref != NULL`) to emit `BK_EV_CALL` to the context's `HostOps.emit`
  /// (`a = 0`, `b = 0`; `node` = owner for `open_menu`/`menubutton_set_items`,
  /// null-pointer `Node` for `open_pie`). `token = 0UL` gives NULL `ref`, which
  /// skips `emit` and falls into kit's built-in pick fallback (with `data = 0`).
  /// For `tray_set_menu`, choosing an item emits shell `BK_EV_CALL` regardless
  /// of `token` (`ref_addr = token`, `a` = 1-based item id).
  token : UInt64
  /// Start index into the same flat `items` array for this entry's submenu
  /// slice (`items[sub_start]`). Used only when `sub_count > 0` and
  /// `0 <= sub_start && sub_start + sub_count <= items.length()`.
  sub_start : Int
  /// Length of this entry's submenu slice (`0` for no submenu). Valid slices
  /// cover `sub_start .. sub_start + sub_count` (exclusive end). An entry with
  /// `sub_count > 0` opens its submenu instead of firing `BK_EV_CALL`.
  sub_count : Int
}

///|
/// Builds a `MenuEntry` value from named optional arguments; note the default
/// `text = ""` is a SEPARATOR, so pass `text` and a nonzero `token` for an
/// actionable menu item.
///
/// Defaults: `text = ""` (separator), `icon = 0`, `shortcut = ""`,
/// `checked = -1` (no check mark), `enabled = true`, `token = 0UL` (NULL `ref`,
/// no `BK_EV_CALL` from menus/pie), `sub_start = 0`, `sub_count = 0` (no
/// submenu). Returns a plain GC-managed MoonBit struct value (no C memory
/// allocated until passed to one of the menu functions).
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
/// Opens a popup context menu immediately on `ctx` from flattened `items`
/// (`Array[MenuEntry]`) with `top_count` top-level entries and submenu slices.
///
/// `items` may mix top-level and submenu entries anywhere, but entries are
/// shown as top-level ONLY through the first `n_top` entries (`0 .. n_top`),
/// where `n_top` is `top_count` when `0 < top_count <= items.length()` and falls
/// back to `items.length()` otherwise (`top_count <= 0` or out of range uses
/// ALL entries, so you cannot limit to `0` via `top_count = 0`). Entries after
/// `n_top` are shown ONLY when referenced by a shown entry's
/// `sub_start`/`sub_count` slice (unreferenced tail entries are unused).
/// Submenu slices must be acyclic (C deep-copies `sub`/`nsub` recursively).
/// `items = []` opens an empty menu (`n = 0`, `specs = NULL`). UI thread only.
///
/// Parameters:
/// - `ctx`: live `Context` (null/freed `ctx` is ignored by the C shim).
/// - `owner`: optional `Node?` owning the popup (`None` -> `ctx->root` is used
///   by `BK_open_menu` in `bk_open_popup`). Used for default placement below
///   the owner, and its C `BKNode*` is passed as `node` to `HostOps.emit` for
///   `BK_EV_CALL`. Borrowed for the call.
/// - `title`: optional non-empty header title drawn at top of the menu;
///   `""` (default) passes `NULL` (`ctitle && ctitle[0] ? ctitle : NULL`), so
///   no title header is drawn. Menus also support type-ahead label search.
/// - `at_x`/`at_y`: window-pixel placement with NON-OBVIOUS sentinels
///   (`PLACE_NONE = -100000` in `kit_menus.c`):
///   * Explicit point placement happens ONLY when BOTH `at_x > -100000` and
///     `at_y > -100000` AND `(at_x != 0 || at_y != 0)`. Then `x` is clamped to
///     `[0, win_w - menu_w]`, and `y` flips above (`y - menu_h`, min `0`) when
///     `y + menu_h > win_h`. Note `(0, 0)` is excluded by `(at_x || at_y)`.
///   * Kit's DEFAULT placement below `owner` (flipped above if no room below,
///     menu width at least owner's width, `x` clamped on screen) requires
///     `pl->at_x == PLACE_NONE` — pass `at_x=-100000, at_y=-100000` (or any
///     `<= -100000`), OR exploit `(0, 0)` by passing `at_x=0, at_y=0`.
///   * The wrapper's DEFAULT `at_x = -1, at_y = -1` SATISFIES the explicit
///     test (`-1 > -100000` and nonzero), placing menu at `(-1, -1)` (`x`
///     clamped to `0`, `y = -1` unless flipped) — NOT at the pointer and NOT
///     below owner. Pass `-100000`s or real coordinates explicitly. To place
///     at the pointer, obtain window-pixel pointer coordinates yourself.
///
/// Spec lifetime and selection events: shim builds a temporary `BKMenuSpec[n]`
/// array plus `malloc`'d UTF-8 copies, calls `BK_open_menu`, then frees all
/// temporary C arrays/strings before returning. `BK_open_menu` deep-copies
/// the shown specs and their `sub` slices (`bk_menuspec_copy`, retaining
/// `ref`s via ref hooks — integer `token`s are ignored by `@bui` ref hooks and
/// never heap-freed). Picking an enabled non-separator item with no `nsub`
/// closes popups (`BK_close_popups`) first, then calls
/// `ctx->host.emit(ctx->host.data, owner_node, BK_EV_CALL, ref, 0.0, 0.0)` ONLY
/// when `token != 0UL` (`ref != NULL`) and `ctx->host.emit` is installed (via
/// `context_set_host` with `HostOps.emit`). For `token = 0UL`, `BK_EV_CALL` is
/// NOT emitted; kit falls back to `owner`'s `popup_pick` (with `data = 0`) or
/// dropdown/enum value setting (`0`). Compare `ref_addr` directly to `token`s.
///
/// C: `void BK_open_menu(BKContext * ctx, BKNode * owner, const BKMenuSpec * items, int n, const char * title, int at_x, int at_y)`
///
/// Example:
/// ```mbt nocheck
/// let root = node_new("frame").unwrap()
/// let owner = node_new("button").unwrap()
/// let _ = node_add(root, owner, -1)
/// let ctx = context_new(root).unwrap()
/// let picked : Array[UInt64] = []
/// let host : HostOps = {
///   request: None,
///   set_cursor: None,
///   warp: None,
///   clipboard_get: None,
///   clipboard_set: None,
///   schedule: None,
///   emit: Some(fn(_n : Node, kind : Int, ref_addr : UInt64, _a : Double, _b : Double) {
///     if kind == BK_EV_CALL {
///       picked.push(ref_addr)
///     }
///   }),
/// }
/// context_set_host(ctx, Some(host))
/// let items = [
///   MenuEntry::new(text="File", token=10UL, sub_start=3, sub_count=2),
///   MenuEntry::new(text="-"),
///   MenuEntry::new(text="Quit", token=20UL),
///   MenuEntry::new(text="Open", token=11UL),
///   MenuEntry::new(text="Save", token=12UL, enabled=false),
/// ]
/// open_menu(ctx, Some(owner), items, top_count=3, title="Menu", at_x=-100000, at_y=-100000)
/// open_menu(ctx, Some(owner), items, top_count=3, at_x=40, at_y=60)
/// context_set_host(ctx, None)
/// let _ = picked.length()
/// context_free(ctx)
/// node_free(owner)
/// node_free(root)
/// ```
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
/// Opens a pie (radial) menu on `ctx` from flattened `items`, centred at
/// `(at_x, at_y)` in window pixels or at the current context pointer position.
///
/// Centre placement (`at_x`/`at_y` `Int` window pixels, default `-100000`):
/// C computes `at = at_x > -100000 && at_y > -100000` (`PLACE_NONE = -100000`).
/// ONLY when BOTH coordinates exceed `-100000` does the pie use `(at_x, at_y)`
/// as its fixed centre; if EITHER coordinate is `<= -100000` (including
/// exactly `-100000`), BOTH centre coordinates fall back to `ctx->pointer_x`
/// and `ctx->pointer_y`. So you cannot fix just one axis while the other axis
/// follows the pointer. `pd->init_x`/`init_y` (used for click/drag threshold)
/// are always the pointer position at open time.
///
/// Items and `top_count`: flattened exactly as `open_menu` (`top_count` `<= 0`
/// or `> items.length()` falls back to `items.length()`; submenu slices
/// referenced by `sub_start`/`sub_count`; acyclic slices required). Unlike
/// `open_menu`, `owner` is always `ctx->root` (`bk_open_popup(ctx, pie, ctx->root, NULL)`).
/// Top-level count limit: `PIE_MAX_ITEMS` is `8` — when `n` passed to C (`n_top`
/// clamped) exceeds `8`, C copies only the first `7` entries into a stack
/// `level[8]` array and makes slot `8` a synthetic `"More"` item (icon `"PLUS"`)
/// whose submenu holds entries `7 .. n` (`sub = items + 7`, `nsub = n - 7`).
/// Since C's `"More"` entry has `.sub` pointing into the temporary `specs` and
/// `BK_open_pie` deep-copies `level` before the shim frees `specs`, submenu
/// copies remain correct. Note the synthetic `"More"` `BKMenuSpec` itself has
/// `ref = NULL` (and `nsub > 0` anyway, so it opens a sub-pie).
///
/// `title`: `""` (default) passes `NULL` (no centre text); non-empty `title` is
/// drawn centred inside the pie. Submenu items (`sub_count > 0`) open a child
/// pie at the pointer (`PLACE_NONE, PLACE_NONE`) titled by the parent item's
/// `text` rather than firing `BK_EV_CALL`.
///
/// Interaction and selection callbacks: if opened while a key is held
/// (`ctx->key_held` non-empty) pie uses press-release style (release picks),
/// otherwise click style. Pie items have letter accelerators derived from
/// labels (`pie_set_keyaccels`), not `MenuEntry.shortcut`. On choosing an
/// enabled non-separator leaf item, C closes popups first and calls
/// `ctx->host.emit(ctx->host.data, NULL, BK_EV_CALL, ref, 0.0, 0.0)` ONLY when
/// `token != 0UL` and `ctx->host.emit` is set — `node` is C `NULL` for pie
/// menus (`node_addr(n)` in a handler returns `0UL` for such an `n`, and `n`
/// is a borrowed handle wrapping NULL; do not call node functions expecting a
/// live node on it). `token == 0UL` emits nothing (`ref` NULL). Losing window
/// activation (`bk_window_focus` blur) cancels/closes an open pie popup without
/// picking. Temporary C spec arrays and strings are freed by the shim before
/// returning; kit keeps its own deep copy of the specs it stored. UI thread only.
///
/// C: `void BK_open_pie(BKContext * ctx, const BKMenuSpec * items, int n, const char * title, int at_x, int at_y)`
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
/// Sets (and replaces) the dropdown menu items of a `"menubutton"` node;
/// passing an empty `items` array clears its menu.
///
/// Only nodes whose exact C class is `"menubutton"` (`n->cls == &bk_cls_menubutton`)
/// are changed: `BK_menubutton_set_items` in `kit_widgets.c` returns early for
/// any other node kind, so passing a `"button"` or other widget leaves it
/// completely untouched (and does not crash). Null/freed `button` handle is
/// ignored by the shim. To open the dropdown, the user clicks/activates the
/// menubutton (`menubutton_open` in C builds a menu popup from stored items
/// with owner `button` and `title = NULL`).
///
/// `top_count` is the number of top-level entries (default `items.length()`;
/// any value `<= 0` or `> items.length()` falls back to `items.length()` in
/// the shim, so `top_count = 0` with non-empty `items` shows ALL items — clear
/// items with `menubutton_set_items(button, [])` instead). Submenu entries sit
/// in `items` outside (typically after) the top-level slice and are referenced
/// by parent `sub_start`/`sub_count` slices; unreferenced entries beyond
/// `n_top` are ignored; slices must be acyclic.
///
/// Copying, retention and events: shim builds temporary `BKMenuSpec[n]` specs
/// and duplicated strings and frees them before returning. C replaces and
/// frees its previous `MenuButtonData.items` with `bk_menuspec_copy(items, n_top)`
/// (deep copy of top-level specs and recursive `sub` slices, duplicating
/// strings; `ref` fields retained via `bk_retain` — `@bui`'s ref hooks ignore
/// integer `token`s so tokens are stored verbatim without heap refcounting).
/// When the user later picks an enabled non-separator leaf item with no `nsub`,
/// kit closes popups and calls `ctx->host.emit(ctx->host.data, button, BK_EV_CALL,
/// token_as_ptr, 0.0, 0.0)` if `token != 0UL` and `ctx->host.emit` is set (where
/// `ctx` is the menubutton's context and `button` is the menubutton node — use
/// `node_addr` on the handle to match it). `token == 0UL` emits no `BK_EV_CALL`
/// and falls into menubutton popup fallback. Old menu items and their `ref`
/// holds are released on replacement or when the menubutton is freed. UI
/// thread only.
///
/// C: `void BK_menubutton_set_items(BKNode * button, const BKMenuSpec * items, int n)`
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
/// Sets the tray icon's context menu from flattened `items` (`Array[MenuEntry]`),
/// returning `true` when the OS tray update succeeded, `false` otherwise.
///
/// Clears the tray menu when `items` is empty (`n = 0` passed to C). `top_count`
/// limits top-level entries (default `items.length()`, and ALSO used as fallback
/// when `top_count <= 0` or `> items.length()` — so emptying requires empty
/// `items`, not `top_count = 0`). Submenus come from `sub_start`/`sub_count`
/// slices into `items` (must be acyclic). Unlike window menus, `icon` and
/// `shortcut` are NOT shown in OS tray menus; `text` (`""` or `"-"` separator),
/// `checked` (`-1` none, `0` unchecked, `1` check mark), `enabled` and `sub`
/// are used.
///
/// Spec copying and lifetime: shim builds temporary `BKMenuSpec` specs and
/// strings and frees them before returning; C `BK_tray_set_menu` checks that
/// `tray` is a currently registered live tray (`is_tray(tray)` — a freed or
/// foreign `Tray` handle returns `0`/`false` before touching anything), then
/// deep-copies the `n_top` specs (`bk_menuspec_copy`, retaining `ref`s via ref
/// hooks — integer `token`s pass through untouched and are never freed) and
/// replaces `tray->menu` (`bk_menuspec_free` frees old menu and releases old
/// `ref`s). C stores the new menu BEFORE calling `bk_shell_os_tray_update`, so
/// on `false` (OS update failed) `tray->menu` still holds the new menu in kit
/// state. Menu also released on `tray_free(tray)`. Call on UI thread (shell
/// API is UI-thread; `shell_features() & BK_SHELL_TRAY` nonzero needed for trays).
///
/// Return `Bool` is `mbx_tray_set_menu(...) != 0`, i.e. nonzero C return from
/// `BK_tray_set_menu` (the OS menu update result, `0` for invalid/freed tray,
/// `n < 0` or null `items` with `n > 0` — last two not produced by this shim).
///
/// How choices arrive (IMPORTANT — different from `open_menu`): tray menu
/// selections do NOT go to `ctx->host.emit`. When an enabled non-separator
/// leaf item is chosen, C's `bk_shell_menu_chosen` calls
/// `bk_shell_emit(tray, BK_EV_CALL, ref, id, 0)` on the SHELL callback installed
/// with `shell_set_callbacks` (`ShellCallbacksOps.emit`). There `kind ==
/// BK_EV_CALL`, `tray` is `Some(borrowed tray)`, `ref_addr` equals `token`
/// (including `token == 0UL`, which still emits for tray menus with
/// `ref_addr = 0UL`!), `a` is `Double` item `id` (1-based pre-order index across
/// ALL menu entries counting separators and submenu parents too — see
/// `menu_find` in `shell.c`), and `b` is `0.0`. Note `fn` on specs is NULL from
/// these bindings so `it->fn` branch is never used. For matching a specific
/// item reliably, set distinct nonzero `token` values and match `ref_addr`
/// (`token`) rather than relying only on `a` when slices reorder.
///
/// C: `int BK_tray_set_menu(BKTray * tray, const BKMenuSpec * items, int n)`
///
/// Example:
/// ```mbt nocheck
/// let ops : ShellCallbacksOps = {
///   emit: Some(fn(_tray : Tray?, kind : Int, ref_addr : UInt64, _a : Double, _b : Double) {
///     if kind == BK_EV_CALL {
///       let _ = ref_addr == 201UL
///     }
///   }),
/// }
/// shell_set_callbacks(Some(ops))
/// match tray_new("BLENDER", "Demo Tray") {
///   Some(tray) => {
///     let items = [
///       MenuEntry::new(text="Show", token=201UL),
///       MenuEntry::new(text="-"),
///       MenuEntry::new(text="Quit", token=202UL, checked=-1),
///     ]
///     let ok = tray_set_menu(tray, items)
///     let _ = ok
///     tray_free(tray)
///   }
///   None => ()
/// }
/// shell_set_callbacks(None)
/// ```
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
