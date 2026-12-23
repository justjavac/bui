// Shell integration: tray icons, notifications, recent files/searches, app id
// (C: BK_shell_* 4, BK_tray_* 5, BK_notify, BK_recent_searches_* 4,
// BK_SHELL_* bits, BKShellCallbacks).

///|
/// Which shell integrations this build and system have (C:
/// `BK_shell_features()`): without a bit its calls return 0/`None` and do
/// nothing.
pub(all) struct ShellFeatures {
  /// Raw `BK_SHELL_*` feature bitmask from `shell_features()`.
  raw : Int
}

///|
/// C: `int BK_shell_features(void)`
pub fn shell_features() -> ShellFeatures {
  { raw: @bui.shell_features() }
}

///|
/// Returns the raw `BK_SHELL_*` feature bit mask.
pub fn ShellFeatures::to_int(self : ShellFeatures) -> Int {
  self.raw
}

///|
/// `BK_SHELL_TRAY`: `Tray::new` works (`BK_tray_*`).
pub fn ShellFeatures::tray(self : ShellFeatures) -> Bool {
  (self.raw & @bui.BK_SHELL_TRAY) != 0
}

///|
/// `BK_SHELL_NOTIFY`: `notify` works.
pub fn ShellFeatures::notify(self : ShellFeatures) -> Bool {
  (self.raw & @bui.BK_SHELL_NOTIFY) != 0
}

///|
/// `BK_SHELL_PROGRESS`: `Window::set_progress` works.
pub fn ShellFeatures::progress(self : ShellFeatures) -> Bool {
  (self.raw & @bui.BK_SHELL_PROGRESS) != 0
}

///|
/// `BK_SHELL_RECENT`: `shell_add_recent` works.
pub fn ShellFeatures::recent(self : ShellFeatures) -> Bool {
  (self.raw & @bui.BK_SHELL_RECENT) != 0
}

///|
/// A tray icon (C: `BKTray`). Create it with `Tray::new`; free it with
/// `Tray::free` when done.
pub struct Tray {
  priv inner : @bui.Tray
  priv owned : Bool
}

///|
fn tray_wrap(inner : @bui.Tray, owned : Bool) -> Tray {
  { inner, owned }
}

///|
/// The underlying `@bui.Tray` handle (escape hatch).
pub fn Tray::raw(self : Tray) -> @bui.Tray {
  self.inner
}

///|
/// C: `BKTray * BK_tray_new(const char * icon, const char * tooltip)`
///
/// Adds a tray icon. `icon` is an image file or a kit icon name; `None` uses
/// the app's own icon. Returns `None` when there is no tray (see
/// `shell_features().tray()`).
pub fn Tray::new(icon? : String, tooltip? : String) -> Tray? {
  match @bui.tray_new(icon.unwrap_or(""), tooltip.unwrap_or("")) {
    Some(inner) => Some({ inner, owned: true })
    None => None
  }
}

///|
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
/// C: `int BK_tray_set_icon(BKTray * tray, const char * icon)`
///
/// `false` when `icon` is not an image or kit icon name BUI reads.
pub fn Tray::set_icon(self : Tray, icon : String) -> Bool {
  @bui.tray_set_icon(self.inner, icon) != 0
}

///|
/// C: `int BK_tray_set_tooltip(BKTray * tray, const char * tooltip)`
pub fn Tray::set_tooltip(self : Tray, tooltip : String) -> Bool {
  @bui.tray_set_tooltip(self.inner, tooltip) != 0
}

///|
/// C: `int BK_tray_set_menu(BKTray * tray, const BKMenuSpec * items, int n)`
///
/// Sets the tray's menu (copied; item tokens come back in `Call` events).
pub fn Tray::set_menu(self : Tray, items : Array[MenuItem]) -> Bool {
  @bui.tray_set_menu(self.inner, flatten_menu(items), top_count=items.length())
}

///|
/// One shell event (C: `BKShellCallbacks.emit`): `tray` is the icon for tray
/// events (`None` for a click on a notification), `kind` is the `BK_EV_*`
/// kind, `ref` the raw `ref` (a menu item's token for `Call`), and `a`/`b`
/// the numeric payload (`a` = button for `Click`, the notification id for
/// `Activate`).
pub(all) struct ShellEvent {
  /// The tray icon the event happened on (`None` for notifications).
  tray : Tray?
  /// The event kind.
  kind : EventKind
  /// The raw `ref` value (a menu item's token on `Call`).
  ref : UInt64
  /// First numeric payload.
  a : Double
  /// Second numeric payload.
  b : Double
}

///|
/// The menu item token of a `Call` shell event, if any.
pub fn ShellEvent::token(self : ShellEvent) -> Int? {
  match self.kind {
    EventKind::Call => Some(self.ref.to_int())
    _ => None
  }
}

///|
/// The notification id of an `Activate` shell event (the value `notify`
/// returned), if any.
pub fn ShellEvent::notification_id(self : ShellEvent) -> Int? {
  match self.kind {
    EventKind::Activate => Some(self.a.to_int())
    _ => None
  }
}

///|
/// One listener for every shell event (C: `BKShellCallbacks`).
pub(all) struct ShellCallbacks {
  /// Called for tray and notification events.
  emit : (ShellEvent) -> Unit
}

///|
/// Creates a shell listener for tray/notification `ShellEvent` values (install with `shell_set_callbacks`).
pub fn ShellCallbacks::new(emit : (ShellEvent) -> Unit) -> ShellCallbacks {
  { emit }
}

///|
/// C: `void BK_shell_set_callbacks(const BKShellCallbacks * cb)`
///
/// Installs the shell event listener (`None` removes it).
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
/// C: `int BK_notify(const char * title, const char * body, const char * icon)`
///
/// Shows a desktop notification; returns its id (> 0) or 0 when it cannot be
/// shown. Clicking it sends an `Activate` shell event with `a` = the id.
pub fn notify(title : String, body : String, icon? : String) -> Int {
  @bui.notify(title, body, icon.unwrap_or(""))
}

///|
/// C: `void BK_shell_set_app_id(const char * id)`
///
/// Who the app is to the shell (Windows AppUserModelID, Linux desktop id).
pub fn shell_set_app_id(id : String) -> Unit {
  @bui.shell_set_app_id(id)
}

///|
/// C: `int BK_shell_add_recent(const char * path)`
///
/// Adds a file to the system's recent documents; `false` when it could not.
pub fn shell_add_recent(path : String) -> Bool {
  @bui.shell_add_recent(path) != 0
}

///|
/// C: `void BK_recent_searches_enable(int enabled)`
///
/// Enables or disables menu-search ranking (on by default).
pub fn recent_searches_enable(enabled : Bool) -> Unit {
  @bui.recent_searches_enable(if enabled { 1 } else { 0 })
}

///|
/// C: `void BK_recent_searches_clear(void)`
pub fn recent_searches_clear() -> Unit {
  @bui.recent_searches_clear()
}

///|
/// C: `void BK_recent_searches_load(const char * path)`
///
/// Loads recent searches (one per line) from `path`.
pub fn recent_searches_load(path : String) -> Unit {
  @bui.recent_searches_load(path)
}

///|
/// C: `void BK_recent_searches_save(const char * path)`
///
/// Saves the recent searches (one per line) to `path`.
pub fn recent_searches_save(path : String) -> Unit {
  @bui.recent_searches_save(path)
}
