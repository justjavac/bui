// File browser nodes and the modal file dialog (C: BK_file_dialog*,
// "filebrowser" node properties).

///|
/// What a file dialog is for: pick an existing file (`Open`), choose a save
/// path (`Save`) or pick a directory (`Directory`). Maps to C dialog mode
/// `0`, `1`, `2` (`BK_file_dialog` `mode` argument and the `"mode"` property
/// of a `"filebrowser"` node). Convert with `FileDialogMode::to_int` and
/// `FileDialogMode::from_int`.
pub(all) enum FileDialogMode {
  /// Pick an existing file from disk (C mode `0`). With `multiple = true` in
  /// `file_dialog` the user can confirm several files at once.
  Open
  /// Choose a path to save to (C mode `1`). The user may type a new file name;
  /// pass `file` to prefill a suggested name. The dialog does not create or
  /// overwrite the file on disk itself — it only returns the chosen path.
  Save
  /// Pick an existing directory (C mode `2`). The file-name input row is
  /// hidden and the returned paths name directories.
  Directory
}

///|
/// Returns the C dialog mode integer (`0` for `Open`, `1` for `Save`, `2` for
/// `Directory`), matching `BK_file_dialog`'s `mode` parameter and the
/// `"mode"` numeric property of a `"filebrowser"` node.
///
/// Use this when calling raw `@bui` entry points; `file_dialog` takes the
/// typed `FileDialogMode` directly.
pub fn FileDialogMode::to_int(self : FileDialogMode) -> Int {
  match self {
    Open => 0
    Save => 1
    Directory => 2
  }
}

///|
/// Decodes a C dialog mode integer back into a `FileDialogMode`: `1` becomes
/// `Save`, `2` becomes `Directory`, and every other value (including `0`,
/// negative numbers and values above `2`) falls back to `Open`.
pub fn FileDialogMode::from_int(v : Int) -> FileDialogMode {
  match v {
    1 => Save
    2 => Directory
    _ => Open
  }
}

///|
/// Runs the kit's modal file dialog in its own native window on the calling
/// thread and blocks until the user confirms or cancels, then returns the
/// chosen filesystem paths.
///
/// Parameters and defaults:
/// - `title` is the window title. An empty string `""` selects the localized
///   default title for `mode` (`"Open"`, `"Save As"` or `"Select Folder"`).
/// - `dir` is the initial directory to browse (omitted or `""` uses the
///   browser's default folder).
/// - `file` prefills the file-name field (`Save` suggested name, or an initial
///   name in `Open`; a path with a directory component also navigates to that
///   folder). Omitted or `""` leaves the name field empty. The name field is
///   not shown in `FileDialogMode::Directory`.
/// - `filters` are filter-dropdown entries of the form
///   `"Label\t*.py *.txt"` (a label, a tab `\t`, then space-separated
///   patterns such as `"*.py"` or `".py"`). Defaults to `[]` (no filter
///   dropdown is shown when empty).
/// - `multiple` allows choosing several files at once (useful with
///   `FileDialogMode::Open`; defaults to `false`).
///
/// Return value and cancellation: the returned array contains the chosen
/// paths in order (`[p0]` first choice). It is **empty (`[]`) both when the
/// user cancels/closes the dialog and when no dialog could be shown** — C
/// `BK_file_dialog` returns `0` on cancel and `-1` when window hosting is
/// unavailable (`!BK_window_supported()`) or the `filebrowser` feature was
/// not compiled in, and both map to `[]` here. If distinguishing cancellation
/// from an unavailable dialog matters, check `window_supported()` before
/// calling. The wrapper copies the chosen strings and frees the C path array
/// itself; the returned `Array[String]` is ordinary MoonBit data with no
/// extra ownership to release.
///
/// Blocking and display requirements: this runs a nested native window event
/// loop until answered, so never call it from headless tests/CI without a
/// display, and expect the caller's own UI to stay blocked while it is open.
/// To embed a non-modal browser inside an existing window instead, create a
/// node with `Node::new_raw("filebrowser")` and drive its `"dir"`, `"mode"`,
/// `"file"`, `"filters"` and `"multiple"` properties (read `"state"` and
/// `"result"` / `"path"`, or handle `BK_EV_SUBMIT`).
///
/// Example:
/// ```mbt nocheck
/// let chosen = file_dialog(
///   "Open Python sources",
///   FileDialogMode::Open,
///   dir=".",
///   filters=["Python files\t*.py *.pyi", "All files\t*"],
///   multiple=true,
/// )
/// ignore(chosen)
/// ```
///
/// C: `int BK_file_dialog(const char * title, int mode, const char * dir, const char * file, const char *const * filters, int nfilters, int multiple, char *** r_paths)`
pub fn file_dialog(
  title : String,
  mode : FileDialogMode,
  dir? : String,
  file? : String,
  filters? : Array[String],
  multiple? : Bool
) -> Array[String] {
  let list = filters.unwrap_or([])
  let n = list.length()
  let arr : FixedArray[String] = FixedArray::make(n, "")
  for i = 0; i < n; i = i + 1 {
    arr[i] = list[i]
  }
  @bui.file_dialog(
    title,
    mode.to_int(),
    dir.unwrap_or(""),
    file.unwrap_or(""),
    arr,
    multiple.unwrap_or(false),
  )
}
