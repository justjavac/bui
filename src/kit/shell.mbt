// Shell integration: tray icons, notifications, recent files/searches, app id
// (C: BK_shell_* 4, BK_tray_* 5, BK_notify, BK_recent_searches_* 4,
// BK_SHELL_* bits, BKShellCallbacks).

///|
/// Desktop shell integrations available in this build and on this system, as
/// returned by `shell_features()` (`BK_SHELL_*` bitmask).
///
/// Feature bits are `BK_SHELL_TRAY` (`1`), `BK_SHELL_NOTIFY` (`2`),
/// `BK_SHELL_PROGRESS` (`4`) and `BK_SHELL_RECENT` (`8`). When a bit is clear,
/// the matching calls do nothing and return `0` / `false` / `None`:
/// - `tray()`: `Tray::new` returns `None` and `Tray` methods return `false`.
/// - `notify()`: `notify` returns `0`.
/// - `progress()`: `Window::set_progress` returns `false`.
/// - `recent()`: `shell_add_recent` returns `false`.
///
/// `BK_shell_features` caches the bitmask on its first call, so the result is
/// fixed for the rest of the process. Builds without `BUI_SHELL` and unsupported
/// platforms (e.g. Android/WASM via `shell_off.c`) report `0`.
pub(all) struct ShellFeatures {
  /// Raw `BK_SHELL_*` feature bitmask (`BK_SHELL_TRAY` `1` .. `BK_SHELL_RECENT`
  /// `8`); identical to the value returned by `to_int()`.
  raw : Int
}

///|
/// Queries which desktop shell features this build and OS support and returns
/// their `ShellFeatures` bit set. Safe to call headlessly: builds or systems
/// without a shell backend return a `ShellFeatures` whose bits are all clear.
/// The underlying C value is computed once and cached.
///
/// Example:
/// ```mbt nocheck
/// let feats = shell_features()
/// let raw = feats.to_int()
/// let can_tray = feats.tray() && (raw & 1) != 0
/// ignore(can_tray)
/// ignore(feats.notify())
/// ignore(feats.progress())
/// ignore(feats.recent())
/// ()
/// ```
///
/// C: `int BK_shell_features(void)`
pub fn shell_features() -> ShellFeatures {
  { raw: @bui.shell_features() }
}

///|
/// Returns the raw `BK_SHELL_*` bitmask (`Int`), equal to the public `raw`
/// field. Bit values: tray `1` (`1 << 0`), notify `2` (`1 << 1`), progress `4`
/// (`1 << 2`), recent documents `8` (`1 << 3`).
pub fn ShellFeatures::to_int(self : ShellFeatures) -> Int {
  self.raw
}

///|
/// `true` when the `BK_SHELL_TRAY` bit (`1`) is set, meaning `Tray::new` and the
/// `BK_tray_*` functions are backed by a desktop tray/status-bar implementation.
/// Individual OS operations can still fail at call time.
pub fn ShellFeatures::tray(self : ShellFeatures) -> Bool {
  (self.raw & @bui.BK_SHELL_TRAY) != 0
}

///|
/// `true` when the `BK_SHELL_NOTIFY` bit (`2`) is set, meaning `notify` has a
/// desktop notification backend. Showing a specific notification can still
/// fail and return `0`.
pub fn ShellFeatures::notify(self : ShellFeatures) -> Bool {
  (self.raw & @bui.BK_SHELL_NOTIFY) != 0
}

///|
/// `true` when the `BK_SHELL_PROGRESS` bit (`4`) is set, meaning
/// `Window::set_progress` has a taskbar/Dock/launcher progress backend.
pub fn ShellFeatures::progress(self : ShellFeatures) -> Bool {
  (self.raw & @bui.BK_SHELL_PROGRESS) != 0
}

///|
/// `true` when the `BK_SHELL_RECENT` bit (`8`) is set, meaning
/// `shell_add_recent` has a system recent-documents backend.
pub fn ShellFeatures::recent(self : ShellFeatures) -> Bool {
  (self.raw & @bui.BK_SHELL_RECENT) != 0
}

///|
/// A desktop tray / status-bar icon (`BKTray`), created with `Tray::new` and
/// released with `Tray::free`.
///
/// Trays returned by `Tray::new` are owned (`owned` field internal to `@kit`);
/// `Tray::free` removes the icon from the system tray and returns `true` once,
/// then `false` on subsequent calls. `Tray` handles inside `ShellEvent` are
/// **borrowed** (`Tray::free` on them is a no-op returning `false`) and must not
/// be stored past the callback.
///
/// Shell APIs are UI-thread APIs (the window message-loop thread; main thread on
/// macOS). Shell events are delivered by the running OS event loop, so run
/// `run_event_loop` or pump with `pump` for callbacks to fire.
pub struct Tray {
  priv inner : @bui.Tray
  priv owned : Bool
}

///|
fn tray_wrap(inner : @bui.Tray, owned : Bool) -> Tray {
  { inner, owned }
}

///|
/// Returns the underlying owned/borrowed `@bui.Tray` handle (escape hatch).
/// Ownership stays governed by this wrapper: freeing through `@bui.tray_free`
/// on `self.raw()` when owned invalidates the C tray behind `self` as well, so
/// use one layer's `free` method consistently.
pub fn Tray::raw(self : Tray) -> @bui.Tray {
  self.inner
}

///|
/// Creates an owned desktop tray icon (`Tray?`) and adds it to the system tray
/// (Windows notification area via `Shell_NotifyIconW`, macOS status bar via
/// `NSStatusItem`, Linux StatusNotifierItem over D-Bus with libdbus loaded at
/// run time).
///
/// Arguments:
/// - `icon` (default `None`, passed to C as `""`): an image file path readable
///   by BUI's image loader or a kit/Blender icon name such as `"BLENDER"` (see
///   `icon_id`). Omit or pass `""` to use the app's own icon. Non-square icon
///   images are centered onto a square canvas at the system's icon size by
///   `bk_shell_icon`.
/// - `tooltip` (default `None`, passed as `""`): hover tooltip text (`""` for
///   empty tooltip).
///
/// Returns an owned `Tray` on success, or `None` when `shell_features().tray()`
/// is `false`, allocation failed, or the OS tray backend refused to add the
/// icon (`bk_shell_os_tray_add` returned false, e.g. no system tray / D-Bus
/// StatusNotifier host). Also returns `None` implicitly on builds without
/// `BUI_SHELL`. UI-thread API.
///
/// Example:
/// ```mbt nocheck
/// if shell_features().tray() {
///   shell_set_app_id("org.example.Demo")
///   match Tray::new(icon="BLENDER", tooltip="BUI Demo") {
///     Some(tray) => {
///       let items : Array[MenuItem] = [
///         MenuItem::new("Open", token=1),
///         MenuItem::check("Enabled", true, token=2),
///         MenuItem::separator(),
///         MenuItem::new(
///           "More",
///           sub=[MenuItem::new("About", token=3)],
///         ),
///       ]
///       let _ = tray.set_menu(items)
///       let _ = tray.set_tooltip("BUI Demo App")
///       let _ = tray.set_menu([])
///       let _ = tray.free()
///     }
///     None => ()
///   }
/// }
/// ()
/// ```
///
/// C: `BKTray * BK_tray_new(const char * icon, const char * tooltip)`
pub fn Tray::new(icon? : String, tooltip? : String) -> Tray? {
  match @bui.tray_new(icon.unwrap_or(""), tooltip.unwrap_or("")) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
/// Removes an owned tray icon from the system tray and frees its `BKTray`
/// struct, copied menu specs and strings.
///
/// Returns `true` on the first call that actually frees an owned live tray, and
/// `false` without doing anything when called on a **borrowed** tray (such as
/// `ShellEvent.tray`) or on a tray handle that was already freed. After
/// `tray.free()` returns `true`, do not call other `Tray` methods on `tray`.
///
/// C: `void BK_tray_free(BKTray * tray)`
pub fn Tray::free(self : Tray) -> Bool {
  if self.owned && self.inner.is_owned() {
    @bui.tray_free(self.inner)
    true
  } else {
    false
  }
}

///|
/// Replaces the tray icon image. `icon` can be an image file path or a kit icon
/// name (`icon_id`); passing `""` stores no explicit icon and restores the
/// app's own icon on Windows/macOS.
///
/// Returns `true` when the backend tray update succeeded (`NIM_MODIFY` on
/// Windows succeeded and any icon load succeeded, or the D-Bus update
/// succeeded), and `false` when the tray handle is invalid/already freed, when
/// `icon` is a non-empty string that is **not** an image or kit icon BUI can read
/// (in that failure case the previous OS icon is kept), or when the OS tray
/// update call fails.
///
/// C: `int BK_tray_set_icon(BKTray * tray, const char * icon)`
pub fn Tray::set_icon(self : Tray, icon : String) -> Bool {
  @bui.tray_set_icon(self.inner, icon) != 0
}

///|
/// Sets the tray icon's hover tooltip string (`""` for an empty tooltip).
/// Returns `true` when the OS tray update succeeded, or `false` when the tray
/// handle is invalid/already freed or the backend update failed.
///
/// C: `int BK_tray_set_tooltip(BKTray * tray, const char * tooltip)`
pub fn Tray::set_tooltip(self : Tray, tooltip : String) -> Bool {
  @bui.tray_set_tooltip(self.inner, tooltip) != 0
}

///|
/// Sets (or removes with `[]`) the context menu shown when the user right-clicks
/// the tray icon. Returns `true` when the backend menu update succeeded and
/// `false` when the tray handle is invalid/already freed or the backend update
/// failed.
///
/// Menu content and copying rules (verified in `shell.c` / `BK_tray_set_menu`):
/// - C deep-copies the specs, strings and nested `sub` arrays **during this
///   call** and frees the previous tray menu. The temporary C spec arrays built
///   by `@bui` are freed before returning, so you do **not** need to keep the
///   `items` array or its strings alive after this call returns.
/// - Only `text` (`""` or `"-"` for a separator), `checked` (`-1` none, `0`/`1`
///   check mark), `enabled` and `sub` (submenu) are shown. **`icon` and
///   `shortcut` are not shown in tray menus.**
/// - Passing an empty array `[]` passes `n = 0` to C and **removes** the tray
///   menu (subsequent right-clicks emit `EventKind::Click` with `a == 3.0` on
///   Windows/D-Bus instead of opening a menu).
/// - Choosing a leaf item closes nothing in kit (tray menus are native/OS menus)
///   and delivers a `ShellEvent` through `shell_set_callbacks` with
///   `kind = EventKind::Call`, `tray` = borrowed icon handle, `ref` = item
///   `token.to_uint64()`, `a` = **1-based pre-order item number** counting every
///   entry (separators and submenu parents included; each parent's children
///   immediately follow it in pre-order DFS), and `b = 0.0`. Use
///   `ev.token()` (`ShellEvent::token`) to read the item's `token` (unlike kit
///   popup menus, tray `Call` fires even when `token == 0`, giving `Some(0)`).
///   `Tray::set_menu` always sets `fn = NULL` on specs so items emit events
///   rather than calling a C function pointer. On Windows, menus are built when
///   opened, so setting a menu updates stored specs and reports `true`.
/// - A right-click on an icon **with** a menu opens the menu rather than
///   emitting `EventKind::Click`.
///
/// C: `int BK_tray_set_menu(BKTray * tray, const BKMenuSpec * items, int n)`
pub fn Tray::set_menu(self : Tray, items : Array[MenuItem]) -> Bool {
  @bui.tray_set_menu(self.inner, flatten_menu(items), top_count=items.length())
}

///|
/// One desktop shell event delivered through `ShellCallbacks.emit` (from C
/// `BKShellCallbacks.emit` -> `bk_shell_emit`). These are **shell-level** events
/// (tray icons, tray menus and desktop notifications), separate from kit widget
/// `Event`s delivered through a `Context`'s host `emit`.
///
/// Payloads by `kind` (from `shell.c`, `shell_win32.c`, `shell_dbus.c`,
/// `shell_cocoa.m` and `BUI_kit.h`):
/// - `EventKind::Click` (`BK_EV_CLICK`, code `2`): tray icon clicked. `tray` is
///   `Some(borrowed tray)`; `a` is mouse button (`1.0` left, `2.0` middle,
///   `3.0` right — on D-Bus `SecondaryActivate` maps to `2.0`); `b` is `0.0`.
///   A right-click on a tray icon that has a menu opens the menu instead of
///   emitting `Click` (on Windows and Linux D-Bus).
/// - `EventKind::Double` (`BK_EV_DOUBLE`, code `10`): tray icon double-clicked
///   (emitted on Windows; `tray` `Some`, `a` = `1.0`, `b` = `0.0`).
/// - `EventKind::Call` (`BK_EV_CALL`, code `3`): leaf item of a tray menu chosen.
///   `tray` is `Some(borrowed tray)`, `ref` is the item's `token.to_uint64()`
///   (`token()` returns `Some(ref.to_int())`), `a` is the **1-based pre-order
///   item number** counting all entries (separators and submenu parents
///   included; each parent's children immediately follow it), `b` is `0.0`.
/// - `EventKind::Activate` (`BK_EV_ACTIVATE`, code `5`): desktop notification
///   clicked / default action invoked. `tray` is `None`, `ref` is `0UL`, `a` is
///   the notification id returned by `notify` (`notification_id()` returns
///   `Some(a.to_int())`), `b` is `0.0`.
///
/// Lifetime: the `tray` handle inside `Some` is **borrowed** (`owned == false`)
/// and belongs to the shell subsystem; never call `free()` expecting it to
/// free (it returns `false`) and do not rely on it after `Tray::free` or outside
/// the callback. Callbacks run on the window loop's thread (main thread on
/// macOS) while the loop pumps/dispatches events.
pub(all) struct ShellEvent {
  /// Tray icon the event happened on (`Some` borrowed handle for `Click`,
  /// `Double` and tray-menu `Call` events; `None` for notification `Activate`).
  tray : Tray?
  /// Event kind decoded from C's `BK_EV_*` integer via `EventKind::from_int`
  /// (`Click`, `Double`, `Call` or `Activate` in practice).
  kind : EventKind
  /// Raw C `void * ref` value represented as an unsigned integer `UInt64`.
  /// For `Call` this is the `MenuItem.token` cast to `UInt64` (may be `0UL`);
  /// `0UL` for click/double/activate events. Treat it as an opaque token value,
  /// never as a pointer to dereference.
  ref : UInt64
  /// First numeric payload (`Double`): button number (`1.0`/`2.0`/`3.0`) for
  /// `Click`, `1.0` for Windows `Double`, 1-based pre-order menu item id for
  /// `Call`, notification id for `Activate`.
  a : Double
  /// Second numeric payload (`Double`): `0.0` for all shell events emitted by
  /// the kit's current shell backends.
  b : Double
}

///|
/// Returns the `MenuItem.token` of a `Call` shell event as `Some(token)`, or
/// `None` when `kind` is anything other than `EventKind::Call`. Implemented as
/// `Some(self.ref.to_int())` without checking `ref != 0`, so a tray menu item
/// created with `token = 0` yields `Some(0)` — because tray `bk_shell_menu_chosen`
/// emits `Call` even when `ref` is NULL (`0`). By contrast, kit popup menus
/// (`menu_pick` for `open_menu`/`open_pie`/menubuttons) only emit `Call` when
/// `ref != NULL`, so kit menu `Call` events for `token = 0` never arrive in the
/// first place (`Event::token()` itself likewise simply decodes an event's ref).
pub fn ShellEvent::token(self : ShellEvent) -> Int? {
  match self.kind {
    EventKind::Call => Some(self.ref.to_int())
    _ => None
  }
}

///|
/// Returns the notification id of an `Activate` shell event as `Some(id)` (the
/// positive id previously returned by `notify`), or `None` when `kind` is not
/// `EventKind::Activate`. Equivalent to `self.a.to_int()` on `Activate`.
pub fn ShellEvent::notification_id(self : ShellEvent) -> Int? {
  match self.kind {
    EventKind::Activate => Some(self.a.to_int())
    _ => None
  }
}

///|
/// The single process-wide listener for desktop shell events (`BKShellCallbacks`
/// in C). Installed or cleared with `shell_set_callbacks`.
///
/// C copies the callback struct (one function pointer plus token); `@bui` keeps
/// the MoonBit closure in a module-level slot. Only one shell listener exists at
/// a time — installing a new `ShellCallbacks` replaces the previous closure.
pub(all) struct ShellCallbacks {
  /// Closure invoked for every shell event (`ShellEvent`). Runs on the UI /
  /// message-loop thread. Must stay non-null while installed (MoonBit closure
  /// type is non-optional); pass `shell_set_callbacks(None)` to remove it.
  emit : (ShellEvent) -> Unit
}

///|
/// Wraps a closure `emit` into a `ShellCallbacks` listener record for passing
/// to `shell_set_callbacks(Some(...))`. The closure receives each `ShellEvent`
/// on the UI thread and runs until replaced or cleared with `None`. Use
/// `ShellEvent::token()` for tray menu `Call` events and
/// `ShellEvent::notification_id()` for notification `Activate` events rather
/// than reading `ref` or `a` for both cases indiscriminately.
pub fn ShellCallbacks::new(emit : (ShellEvent) -> Unit) -> ShellCallbacks {
  { emit }
}

///|
/// Installs `Some(cb)` as the **process-wide** shell event listener, or removes
/// it (`None`). All tray icons (`Tray::new`), tray menus (`Tray::set_menu`) and
/// desktop notifications (`notify`) share this single listener.
///
/// Binding and lifetime behavior (verified in `shell.c`, `wrapper_manual.c`,
/// `manual_misc.mbt` and `shell.mbt`):
/// - C copies a `BKShellCallbacks` struct (`emit` trampoline + token) — C does
///   not retain the pointer you pass. The MoonBit closure is held in a
///   module-level `Ref` (`shell_cb` in `@bui`) and stays alive until replaced
///   by another `shell_set_callbacks(Some(...))` or cleared with
///   `shell_set_callbacks(None)`. Installing a second listener replaces the
///   first (it does not chain or call the old one).
/// - The callback runs on the window message-loop thread (main thread on
///   macOS) as OS messages/D-Bus/run-loop events are dispatched by
///   `run_event_loop` or `pump`. Events are not queued into `ctx`'s widget
///   `Event` stream — handle them here or forward them into your model/queue.
/// - Each callback receives a `ShellEvent` with `kind` decoded via
///   `EventKind::from_int`, `ref` raw `UInt64`, `a`/`b` `Double` payloads and a
///   borrowed `Tray?` wrapper for tray events. Match on `ev.kind` (use `match`,
///   or inspect `EventKind` variants) to dispatch `Click`, `Double`, `Call`
///   (`ev.token()`) and `Activate` (`ev.notification_id()`).
///
///
/// C: `void BK_shell_set_callbacks(const BKShellCallbacks * cb)`
pub fn shell_set_callbacks(cb : ShellCallbacks?) -> Unit {
  match cb {
    Some(c) =>
      @bui.shell_set_callbacks(Some({
        emit: Some(fn(tray, kind, r, a, b) {
          let t = match tray {
            Some(raw) => Some(tray_wrap(raw, false))
            None => None
          }
          (c.emit)(
            { tray: t, kind: EventKind::from_int(kind), ref: r, a, b },
          )
        }),
      }))
    None => @bui.shell_set_callbacks(None)
  }
}

///|
/// Shows a desktop notification and returns its positive notification id
/// (`> 0`), or `0` when it cannot be shown. `icon` (optional) is an image file
/// path or kit icon name like a tray icon's (`None` defaults to `""` -> passed
/// to C as `NULL` -> uses the app's icon).
///
/// Failure (`0`) and payload rules (`shell.c` `BK_notify`):
/// - Returns `0` without showing anything when `shell_features().notify()` is
///   `false` (feature unsupported / built without shell) **or both `title` and
///   `body` are empty** (`""`). Supply at least a non-empty `title` or `body`.
/// - Also returns `0` when the OS backend fails to submit the notification.
///   Ids come from an incrementing counter (`++g_next_notification`), so
///   successful ids are positive and increasing but failed submissions can
///   leave gaps (do not assume contiguous ids). Notification ids are not C
///   handles — there is no `free` for them.
///
/// Platform presentation and activation events:
/// - Windows: shown as a tray icon's balloon (which Windows 10/11 presents as
///   a toast) using an existing tray icon when one exists or a temporary
///   app-owned tray icon that stays only while the notification is displayed.
/// - Linux: D-Bus `org.freedesktop.Notifications` (app name from
///   `shell_set_app_id`). macOS: `UNUserNotificationCenter` when in an app
///   bundle, else `NSUserNotificationCenter`; on macOS the `icon` argument is
///   ignored (`shell_cocoa.m` uses the app's icon).
/// - Clicking the notification (default action on D-Bus) emits a `ShellEvent`
///   to `shell_set_callbacks` with `kind = EventKind::Activate`, `tray = None`,
///   `ref = 0UL`, `a = notification id` (`ev.notification_id()` returns
///   `Some(id)`) and `b = 0.0`. You must keep `shell_set_callbacks` installed
///   and the UI loop running to receive it. Call on the UI thread.
///
/// C: `int BK_notify(const char * title, const char * body, const char * icon)`
pub fn notify(title : String, body : String, icon? : String) -> Int {
  @bui.notify(title, body, icon.unwrap_or(""))
}

///|
/// Sets the application's shell identity, used by tray icons, notifications,
/// taskbar/Dock/launcher progress and recent-document entries.
///
/// Per-platform meaning and rules (`BUI_kit.h` and `shell.c`):
/// - Windows: AppUserModelID (`SetCurrentProcessExplicitAppUserModelID`);
///   `shell_add_recent` uses it to place entries in that app's jump list.
/// - Linux: desktop file id **without** the `.desktop` suffix — e.g.
///   `"org.example.App"` corresponds to `org.example.App.desktop` and is used
///   for the launcher entry (`application://<id>.desktop` in progress
///   updates), tray identity and notification app name.
/// - Default before calling: the executable's name (C keeps `g_app_id = NULL`
///   and backend `app_id()` falls back to executable name).
/// - Call it **first** (before creating trays, setting progress or sending
///   notifications) so shell surfaces use the right id from the start.
/// - Passing an **empty string `""` is ignored** (C `if (!id || !id[0]) return;`)
///   — it is a no-op and does not reset the id back to the default.
/// - Process-wide stored string (copied by C); independent of
///   `shell_features()` bits (it is a no-op only for empty `id`).
///
/// C: `void BK_shell_set_app_id(const char * id)`
pub fn shell_set_app_id(id : String) -> Unit {
  @bui.shell_set_app_id(id)
}

///|
/// Adds an existing file to the system's recent documents list (Windows: app
/// jump list's Recent category via `SHAddToRecentDocs` with `AppUserModelID`
/// when set, else `SHARD_PATHW`, plus Explorer recent items; macOS:
/// `NSDocumentController`; Linux: `~/.local/share/recently-used.xbel`).
/// Returns `true` when added successfully and `false` when it could not be.
///
/// `false` cases (verified in `shell.c` and platform backends):
/// - `path` is empty (`""`) or `shell_features().recent()` is `false`.
/// - The file does **not** exist: both Windows (`GetFileAttributesW` check in
///   `shell_win32.c`) and macOS (`fileExistsAtPath` in `shell_cocoa.m`) verify
///   the path exists and return `false` for nonexistent paths before calling
///   the OS recent-items API.
/// - The OS recent-documents call itself failed (or path conversion failed).
/// Pass an absolute or existing relative file path; the function only records
/// an entry and never creates or modifies the file. UI-thread API.
///
/// C: `int BK_shell_add_recent(const char * path)`
pub fn shell_add_recent(path : String) -> Bool {
  @bui.shell_add_recent(path) != 0
}

///|
/// Enables (`enabled = true`) or disables (`enabled = false`) Blender-style
/// recent-search boosting in menu type-to-search (items previously chosen from
/// a menu search rank higher for short queries). **Enabled by default**
/// (`recent_searches_disabled` starts false); state is process-wide in memory.
///
/// While disabled (`recent_searches_disabled` true in
/// `interface_string_search.cc`):
/// - Newly chosen search items are not recorded into the recent cache
///   (`bk_search_recent_add` returns early).
/// - `recent_searches_load` and `recent_searches_save` return immediately and
///   do nothing (no file read, no file write, no cache clearing by load).
///
/// Disabling does **not** erase already-stored recent entries — call
/// `recent_searches_clear()` separately to clear memory. Returns `Unit`.
///
/// C: `void BK_recent_searches_enable(int enabled)`
pub fn recent_searches_enable(enabled : Bool) -> Unit {
  @bui.recent_searches_enable(if enabled { 1 } else { 0 })
}

///|
/// Clears all in-memory recent menu-search entries and resets the internal
/// recency clock to `0` (`storage.logical_clock = 0`,
/// `logical_time_by_str.clear()` in `interface_string_search.cc`).
///
/// Process-wide; works regardless of `recent_searches_enable` state (unlike
/// load/save, `clear` has no `recent_searches_disabled` check). Does **not**
/// delete or modify any file previously written with `recent_searches_save`.
/// Returns `Unit` and cannot fail.
///
/// C: `void BK_recent_searches_clear(void)`
pub fn recent_searches_clear() -> Unit {
  @bui.recent_searches_clear()
}

///|
/// Loads recent menu-search queries from the text file at `path` (one query
/// per line), **replacing** the current in-memory recent-search cache.
///
/// Exact behavior (`read_recent_searches_file` in `interface_string_search.cc`):
/// - When recent searches are **disabled** (`recent_searches_enable(false)` was
///   called), this is a complete **no-op** — neither the cache nor the clock
///   is touched and no file is read.
/// - When enabled, it resets `logical_clock = 0` and **clears the existing
///   cache first**, then opens `path` and inserts each line in file order with
///   increasing clock values. Because clearing happens before opening the
///   file, loading a **nonexistent or unreadable `path` leaves the recent cache
///   empty** (it does not preserve the previous entries on failure).
/// - Returns `Unit`; there is no error return value to distinguish an empty
///   file from a missing file. Call on the UI thread before searching menus.
///
/// C: `void BK_recent_searches_load(const char * path)`
pub fn recent_searches_load(path : String) -> Unit {
  @bui.recent_searches_load(path)
}

///|
/// Saves the current in-memory recent menu-search cache to the file at `path`,
/// one entry per line (ordered by the internal recency clock sort so a later
/// `recent_searches_load` restores the ordering).
///
/// Exact behavior (`write_recent_searches_file` in `interface_string_search.cc`):
/// - Returns immediately without touching `path` when recent searches are
///   **disabled** (`recent_searches_enable(false)`) **or when the cache is
///   empty** (C explicitly avoids creating an empty file). Therefore saving an
///   empty cache does **not** create a missing file and does **not** truncate an
///   existing file at `path`.
/// - Uses plain overwrite mode (`std::fstream(path, std::ios::out)`); existing
///   non-empty content is replaced by newline-terminated lines. Missing parent
///   directories are not created. Returns `Unit` and reports no I/O errors —
///   if the file cannot be opened, nothing is written and no error is raised.
///
/// C: `void BK_recent_searches_save(const char * path)`
pub fn recent_searches_save(path : String) -> Unit {
  @bui.recent_searches_save(path)
}
