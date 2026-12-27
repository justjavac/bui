// `@ext` shell integration: tray icons, notifications, progress, recent files
// and recent searches, plus clipboard helpers (wraps the kit shell/context
// APIs).

/// Re-exports the `@kit` tray, shell and file-dialog types used by the shell helpers (`@kit` types unchanged).
///
/// - `Tray`: owned system tray icon handle (`Tray::free()` releases it; `set_icon`, `set_tooltip`, `set_menu` update it).
/// - `ShellFeatures`: `BK_SHELL_*` capability bitmask returned by `Shell::features()` -- check `.tray()`, `.notify()`, `.progress()`, `.recent()` (`raw` / `to_int()` hold bits `1`, `2`, `4`, `8`).
/// - `ShellEvent`: one shell callback payload (`kind : @kit.EventKind`, `tray : @kit.Tray?` borrowed or `None` for notifications, `ref : UInt64`, `a : Double`, `b : Double`; helpers `token()` and `notification_id()`).
/// - `ShellCallbacks`: single `emit : (ShellEvent) -> Unit` listener record, built with `ShellCallbacks::new(emit)` or struct literal.
/// - `ProgressState`: taskbar/dock progress mode -- `None` (hide), `Normal` (determinate bar at `fraction`), `Indeterminate` (busy marquee), `Paused`, `Error`.
/// - `FileDialogMode`: file dialog purpose -- `Open` (`0`, pick existing file), `Save` (`1`, choose save path), `Directory` (`2`, pick folder).
pub using @kit {
  type Tray,
  type ShellFeatures,
  type ShellEvent,
  type ShellCallbacks,
  type ProgressState,
  type FileDialogMode,
}

///|
/// Namespace of desktop shell integration helpers (tray icons, notifications, app id, recent files/searches and taskbar progress).
///
/// `Shell` is a zero-field namespace struct: call its associated functions directly (`Shell::features()`, `Shell::tray()`, ...); all forward to `@kit`
/// and run process-wide shell state on the main/UI thread. Check `Shell::features()` before relying on tray, notification, progress or recent-document calls.
/// Shell callbacks installed with `set_callbacks` are process-wide (not per window or per tray icon).
///
/// Example:
/// ```mbt nocheck
/// Shell::set_app_id("org.example.Demo")
/// let cb = @kit.ShellCallbacks::new(fn(ev : @kit.ShellEvent) -> Unit {
///   match ev.kind {
///     @kit.EventKind::Activate => {
///       let _ = ev.notification_id()
///       ()
///     }
///     @kit.EventKind::Call => {
///       let _ = ev.token()
///       ()
///     }
///     _ => ()
///   }
/// })
/// Shell::set_callbacks(Some(cb))
/// let f = Shell::features()
/// if f.tray() {
///   match Shell::tray(tooltip="Demo app") {
///     Some(tray) => {
///       let _ = tray.set_tooltip("Demo (running)")
///       let _ = tray.free()
///     }
///     None => ()
///   }
/// }
/// if f.notify() {
///   let id = Shell::notify("Saved", "Your file has been saved.")
///   let _ = id
///   ()
/// }
/// Shell::set_callbacks(None)
/// ()
/// ```
pub struct Shell {}

///|
/// Queries which desktop shell integrations are compiled in and available on this system (`@kit.shell_features()`).
///
/// Returns a `@kit.ShellFeatures` value whose methods map to `BK_SHELL_*` bits:
/// - `tray()` (`BK_SHELL_TRAY`, bit `1`): `Shell::tray` / `@kit.Tray` can create tray icons.
/// - `notify()` (`BK_SHELL_NOTIFY`, bit `2`): `Shell::notify` can show desktop notifications.
/// - `progress()` (`BK_SHELL_PROGRESS`, bit `4`): `Shell::set_progress` can show window taskbar/dock progress.
/// - `recent()` (`BK_SHELL_RECENT`, bit `8`): `Shell::add_recent` can update the OS recent-documents list.
///
/// Without a bit set, the corresponding kit calls return `0`/`None`/`false` and do nothing (also `0` when built without `BUI_SHELL`).
/// Pure query: borrows nothing and allocates a small value struct only.
pub fn Shell::features() -> @kit.ShellFeatures {
  @kit.shell_features()
}

///|
/// Installs (`Some(cb)`) or clears (`None`) the process-wide shell event listener (`@kit.shell_set_callbacks`).
///
/// Only one listener is active at a time across the whole process -- all tray icons and notifications share it, and calling this again
/// replaces the previous listener. The closure is retained by the runtime's global callback reference while installed (kept alive even
/// after this function returns) and released when replaced or cleared with `None`. `cb` is borrowed/copied into that slot; returns `Unit`.
///
/// Events delivered to `emit(ev : @kit.ShellEvent)` (`kind : @kit.EventKind`):
/// - `Click`: a tray icon was clicked; `a` is button (`1` left, `2` middle, `3` right -- a right click on an icon with a menu opens the menu instead).
/// - `Double`: a tray icon was double-clicked (Windows).
/// - `Call`: a tray menu item was chosen; `ev.token()` returns `Some(token)` from menu item `ref` (and `a` holds the 1-based item id per C `BK_EV_CALL`).
/// - `Activate`: a notification was clicked; `ev.tray` is `None` and `ev.notification_id()` returns `Some(id)` matching `Shell::notify`'s return value.
///
/// `ev.tray` when `Some(t)` is a **borrowed** `Tray` handle (`owned = false`): never try to free it from the callback -- keep and free your own `Tray` value.
pub fn Shell::set_callbacks(cb : @kit.ShellCallbacks?) -> Unit {
  @kit.shell_set_callbacks(cb)
}

///|
/// Shows a desktop notification (`@kit.notify` / `BK_notify`) with `title`, `body` and optional `icon`.
///
/// `icon` is an image file path readable by kit's image loader or a kit/Blender icon name (such as `"BLENDER"`); omitting it (`None`) passes `""` and uses the app's icon.
/// Returns the notification id (`> 0`) on success, or `0` when the notification cannot be shown or notifications are unsupported (`Shell::features().notify()` is `false`).
/// When the user clicks the notification, `Activate` is delivered to the `Shell::set_callbacks` listener with `ev.notification_id()` equal to this id.
/// On Windows the notification is a tray balloon using the first existing `Tray` icon, or a temporary icon shown for the notification's lifetime.
/// Call `Shell::set_app_id` early at startup for proper app grouping on Windows/Linux. Non-blocking once posted; run on the main thread.
pub fn Shell::notify(title : String, body : String, icon? : String) -> Int {
  @kit.notify(title, body, icon?=icon)
}

///|
/// Sets the application's shell identity (`@kit.shell_set_app_id` / `BK_shell_set_app_id`) -- Windows AppUserModelID or Linux desktop file id.
///
/// On Windows calls `SetCurrentProcessExplicitAppUserModelID` (taskbar grouping and toast identity); on Linux sets the desktop entry id
/// (for example `"org.example.App"` for `org.example.App.desktop` -- launcher entry, tray id and notification app name). Default is the executable's name.
/// Call early during startup before creating tray icons, notifications or progress indicators. Empty strings are ignored by C (`id[0] == 0` is a no-op).
/// Process-wide setting; returns `Unit` and never fails visibly.
pub fn Shell::set_app_id(id : String) -> Unit {
  @kit.shell_set_app_id(id)
}

///|
/// Adds a file to the OS recent-documents list (`@kit.shell_add_recent` / `BK_shell_add_recent`) -- for example Windows jump list Recent and Explorer Recent Items.
///
/// `path` is a file path string (use an existing file path for meaningful shell jump lists). Returns `true` when the shell accepted it,
/// `false` when it could not add the entry or `Shell::features().recent()` is `false` (unsupported). Call on the main/UI thread.
pub fn Shell::add_recent(path : String) -> Bool {
  @kit.shell_add_recent(path)
}

///|
/// Enables or disables kit's recent-search ranking for menu search (`@kit.recent_searches_enable`) -- enabled by default.
///
/// Process-global kit setting (not persisted automatically -- persist with `recent_searches_save` and restore with `recent_searches_load`
/// if your app wants recent searches to survive restarts). `enabled` `true` turns recency boosting on, `false` turns it off. Returns `Unit`.
pub fn Shell::recent_searches_enable(enabled : Bool) -> Unit {
  @kit.recent_searches_enable(enabled)
}

///|
/// Clears all recorded recent searches kept in kit's in-memory menu-search history (`@kit.recent_searches_clear`).
///
/// Process-global kit state; does not delete any previously saved file on disk (write an empty list with `recent_searches_save` yourself to clear a file). Returns `Unit`.
pub fn Shell::recent_searches_clear() -> Unit {
  @kit.recent_searches_clear()
}

///|
/// Loads recent searches from `path` into kit's in-memory menu-search history (`@kit.recent_searches_load`).
///
/// Entries are plain text, one search string per line. Replaces/updates kit's recent-search list in memory without returning a status
/// (`Unit`): a missing or unreadable `path` is ignored by kit rather than raising an error. Run on the main/UI thread.
pub fn Shell::recent_searches_load(path : String) -> Unit {
  @kit.recent_searches_load(path)
}

///|
/// Saves kit's current in-memory recent searches to `path`, one entry per line (`@kit.recent_searches_save`).
///
/// Plain UTF-8 text lines. Returns `Unit` without reporting IO errors; call on the main thread and ensure the parent directory exists if needed.
pub fn Shell::recent_searches_save(path : String) -> Unit {
  @kit.recent_searches_save(path)
}

///|
/// Creates an owned system tray icon (`@kit.Tray::new` / `BK_tray_new`), or `None` when the platform has no tray.
///
/// `icon` is an image file path (any format `BK_imbuf_load` reads) or a kit icon name such as `"BLENDER"`, drawn at the system's tray icon size;
/// omitting `icon` (passes `""`) uses the app's own icon. `tooltip` is the initial hover text (default `""`).
///
/// Ownership and lifetime:
/// - Returns `Some(tray)` on success. The returned `Tray` is **owned** by the caller -- call `tray.free()` when finished (`Bool`: `true` once freed, `false` on later calls).
/// - Returns `None` when the platform has no notification-area tray (`Shell::features().tray()` is `false` or `BUI_SHELL` disabled) or creation failed.
/// - Update later with `tray.set_icon`, `tray.set_tooltip`, `tray.set_menu` (menu items are copied; item tokens arrive in `Call` events).
/// - Click/double-click/menu events arrive on the **single global** listener installed via `Shell::set_callbacks`, not a per-tray callback. Main/UI thread only.
pub fn Shell::tray(icon? : String, tooltip? : String) -> @kit.Tray? {
  @kit.Tray::new(icon?=icon, tooltip?=tooltip)
}

///|
/// Sets or clears a window's taskbar/dock progress indicator (`win.set_progress` / `BK_window_set_progress`).
///
/// `win` is a borrowed `@kit.Window` handle (never freed or retained beyond the call). `state` is a `@kit.ProgressState` and `fraction` is a `0.0..1.0` value:
/// - `ProgressState::None`: hides progress (`fraction` ignored).
/// - `ProgressState::Normal`: determinate bar at `fraction` (`0.0..1.0`, clamped by C).
/// - `ProgressState::Indeterminate`: busy marquee with no known value (`fraction` ignored).
/// - `ProgressState::Paused`: determinate bar in paused visual state (`fraction` used for position).
/// - `ProgressState::Error`: determinate bar in error visual state (`fraction` used for position).
///
/// Platform backends: Windows `ITaskbarList3`, macOS Dock icon progress, Linux launcher-entry progress. Returns `true` when shown/applied,
/// `false` when the platform has no taskbar progress support (`Shell::features().progress()` is `false`) or `win` is invalid. Main/UI thread only.
pub fn Shell::set_progress(
  win : @kit.Window,
  state : @kit.ProgressState,
  fraction : Double
) -> Bool {
  win.set_progress(state, fraction)
}

// ---- clipboard and file dialogs --------------------------------------------

///|
/// Reads clipboard text through a kit `Context` (`ctx.clipboard_get()` / `BK_clipboard_get`).
///
/// `ctx` is borrowed (never freed or retained). When a host `clipboard_get` callback is installed on `ctx` and returns text, that text is used;
/// otherwise kit falls back to its process-global clipboard string (`g_clipboard`, shared across contexts -- initially `""`).
/// Returns `Some(text)` (`""` for an empty clipboard) or `None` only when `ctx` is a dead/freed handle (or C could not allocate a result).
///
/// Example:
/// ```mbt nocheck
/// let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
/// let ctx = @kit.Context::new(root)
/// clipboard_set(ctx, "copied text")
/// let text = clipboard_get(ctx)
/// ignore(text)
/// let _ = ctx.free()
/// let _ = root.free()
/// ()
/// ```
pub fn clipboard_get(ctx : @kit.Context) -> String? {
  ctx.clipboard_get()
}

///|
/// Writes `text` to the clipboard through a kit `Context` (`ctx.clipboard_set(text)` / `BK_clipboard_set`).
///
/// Updates kit's process-global clipboard buffer and also invokes the host `clipboard_set` callback when one is installed on `ctx` (bridging
/// to the OS/window clipboard). `ctx` and `text` are borrowed; no ownership is transferred. Returns `Unit`; calling on a freed `ctx` is a safe C no-op.
pub fn clipboard_set(ctx : @kit.Context, text : String) -> Unit {
  ctx.clipboard_set(text)
}

///|
/// Runs kit's native modal file dialog (`@kit.file_dialog` / `BK_file_dialog`) in its own native window until answered.
///
/// **Blocking and display-dependent**: blocks the calling thread until the user confirms or cancels and needs a working display/window host.
/// Call on the main/UI thread of a desktop app; never call from headless CI tests (returns `[]` when the build has no window host).
///
/// Parameters:
/// - `title`: dialog window title.
/// - `mode`: `@kit.FileDialogMode::Open` (`0`, pick existing file), `Save` (`1`, choose save path) or `Directory` (`2`, pick a folder).
/// - `dir?`: initial directory path (default `""` = dialog default).
/// - `file?`: initial/default file name (default `""`; mainly meaningful in `Save` mode).
/// - `filters?`: filter strings of the exact form `"Label\t*.py *.txt"` -- label, literal tab `\t`, then space-separated glob patterns. Omitted means no filters.
/// - `multiple?`: allow selecting multiple files (`true`, default `false`; used by `Open` dialogs).
///
/// Returns an `Array[String]` of chosen path strings (`0..n` entries), or an empty array `[]` when cancelled, closed, or unsupported in this environment.
/// For `Open`/`Save`/`Directory` convenience wrappers with friendly titles, see `open_file`, `save_file` and `choose_directory`.
pub fn file_dialog(
  title : String,
  mode : @kit.FileDialogMode,
  dir? : String,
  file? : String,
  filters? : Array[String],
  multiple? : Bool
) -> Array[String] {
  @kit.file_dialog(
    title,
    mode,
    dir?=dir,
    file?=file,
    filters?=filters,
    multiple?=multiple,
  )
}

///|
/// Opens the blocking native file dialog in `Open` mode (`FileDialogMode::Open`) to pick existing file(s).
///
/// `title` defaults to `"Open"`, `dir` is an optional starting directory, `filters` uses `"Label\t*.txt *.md"` format, and `multiple`
/// (default `false`) enables multi-selection when `true`. Returns the chosen path(s) as an `Array[String]` (`[]` if the user cancels or no display host exists).
///
/// **Blocking**: requires a display environment and runs a modal loop on the calling thread -- never call from headless CI tests.
/// The returned strings are file paths only; this function does not open or read file contents.
///
/// Example:
/// ```mbt nocheck
/// let filters = ["Text files\t*.txt *.md", "All files\t*.*"]
/// let picked = open_file(title="Import document", filters=filters, multiple=false)
/// for path in picked {
///   ignore(path)
/// }
/// match save_file(title="Export copy", file="export.txt", filters=filters) {
///   Some(save_path) => ignore(save_path)
///   None => ()
/// }
/// match choose_directory(title="Select output folder") {
///   Some(dir_path) => ignore(dir_path)
///   None => ()
/// }
/// ()
/// ```
pub fn open_file(
  title? : String,
  dir? : String,
  filters? : Array[String],
  multiple? : Bool
) -> Array[String] {
  file_dialog(
    title.unwrap_or("Open"),
    @kit.FileDialogMode::Open,
    dir?=dir,
    filters?=filters,
    multiple?=multiple,
  )
}

///|
/// Prompts the user for a save path via the blocking native `Save` file dialog (`FileDialogMode::Save`).
///
/// `title` defaults to `"Save"`, `dir` is an optional initial directory, `file` an optional suggested file name, and `filters` uses the
/// `"Label\t*.ext"` format. Runs `file_dialog` with `multiple` omitted (`false`). Returns `Some(path)` when the dialog returned at least one
/// path (`out[0]`), or `None` when cancelled, closed, or no result was produced (`out.length() == 0`).
///
/// **Blocking and display-dependent**: never call from headless tests. Returns a path string only -- does not write data or create the file.
pub fn save_file(
  title? : String,
  dir? : String,
  file? : String,
  filters? : Array[String]
) -> String? {
  let out = file_dialog(
    title.unwrap_or("Save"),
    @kit.FileDialogMode::Save,
    dir?=dir,
    file?=file,
    filters?=filters,
  )
  if out.length() > 0 {
    Some(out[0])
  } else {
    None
  }
}

///|
/// Prompts the user to pick a directory via the blocking native `Directory` file dialog (`FileDialogMode::Directory`).
///
/// `title` defaults to `"Choose folder"` and `dir` is an optional starting directory. Runs `file_dialog` with `multiple` omitted (`false`)
/// and returns `Some(path)` for the selected directory (`out[0]`), or `None` if the dialog result was empty/cancelled.
///
/// **Blocking and display-dependent**: never call from headless CI tests. Returns a directory path only; creates nothing on disk.
pub fn choose_directory(title? : String, dir? : String) -> String? {
  let out = file_dialog(
    title.unwrap_or("Choose folder"),
    @kit.FileDialogMode::Directory,
    dir?=dir,
  )
  if out.length() > 0 {
    Some(out[0])
  } else {
    None
  }
}
