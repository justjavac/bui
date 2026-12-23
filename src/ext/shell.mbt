// `@ext` shell integration: tray icons, notifications, progress, recent files
// and recent searches, plus clipboard helpers (wraps the kit shell/context
// APIs).

/// Re-exports the `@kit` tray, shell and file-dialog types used by the shell helpers.
pub using @kit {
  type Tray,
  type ShellFeatures,
  type ShellEvent,
  type ShellCallbacks,
  type ProgressState,
  type FileDialogMode,
}

///|
/// Shell convenience entry points (all forward to `@kit`).
pub struct Shell {}

///|
/// Queries which desktop shell integrations are supported on this platform.
pub fn Shell::features() -> @kit.ShellFeatures {
  @kit.shell_features()
}

///|
/// Installs (or clears with `None`) the shell event listener.
pub fn Shell::set_callbacks(cb : @kit.ShellCallbacks?) -> Unit {
  @kit.shell_set_callbacks(cb)
}

///|
/// Shows a desktop notification; returns its id (> 0) or 0 on failure.
pub fn Shell::notify(title : String, body : String, icon? : String) -> Int {
  @kit.notify(title, body, icon?=icon)
}

///|
/// Sets the application's shell identity (Windows AppUserModelID / desktop id).
pub fn Shell::set_app_id(id : String) -> Unit {
  @kit.shell_set_app_id(id)
}

///|
/// Adds a file to the system recent-documents list.
pub fn Shell::add_recent(path : String) -> Bool {
  @kit.shell_add_recent(path)
}

///|
/// Enables or disables recent-search ranking for menu search (on by default).
pub fn Shell::recent_searches_enable(enabled : Bool) -> Unit {
  @kit.recent_searches_enable(enabled)
}

///|
/// Clears the recorded recent searches.
pub fn Shell::recent_searches_clear() -> Unit {
  @kit.recent_searches_clear()
}

///|
/// Loads recent searches (one per line) from `path`.
pub fn Shell::recent_searches_load(path : String) -> Unit {
  @kit.recent_searches_load(path)
}

///|
/// Saves recent searches (one per line) to `path`.
pub fn Shell::recent_searches_save(path : String) -> Unit {
  @kit.recent_searches_save(path)
}

///|
/// Creates a tray icon (`None` when the platform has no tray).
pub fn Shell::tray(icon? : String, tooltip? : String) -> @kit.Tray? {
  @kit.Tray::new(icon?=icon, tooltip?=tooltip)
}

///|
/// Sets a window's taskbar/dock progress (`ProgressState`).
pub fn Shell::set_progress(
  win : @kit.Window,
  state : @kit.ProgressState,
  fraction : Double
) -> Bool {
  win.set_progress(state, fraction)
}

// ---- clipboard and file dialogs --------------------------------------------

///|
/// Reads the clipboard through a kit context (the host's clipboard when one
/// is attached, otherwise the context's own text).
pub fn clipboard_get(ctx : @kit.Context) -> String? {
  ctx.clipboard_get()
}

///|
/// Writes the clipboard through a kit context.
pub fn clipboard_set(ctx : @kit.Context, text : String) -> Unit {
  ctx.clipboard_set(text)
}

///|
/// Runs the kit's native file dialog (blocking; needs a display) for `mode`.
/// `filters` are `"Label\t*.py *.txt"` style entries.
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
/// Opens an existing file (or multiple paths when `multiple` is true).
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
/// Asks for a save path.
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
/// Asks for a directory.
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
