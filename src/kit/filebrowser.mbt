// File browser nodes and the modal file dialog (C: BK_file_dialog*,
// "filebrowser" node properties).

///|
/// What a file dialog is for: pick a file (`Open`), a save path (`Save`) or a
/// directory (`Directory`) — C mode `0`, `1`, `2`.
pub(all) enum FileDialogMode {
  /// Pick an existing file (C mode `0`).
  Open
  /// Choose a save path (C mode `1`).
  Save
  /// Pick a directory (C mode `2`).
  Directory
}

///|
/// Returns the C dialog mode integer (`0` open, `1` save, `2` directory).
pub fn FileDialogMode::to_int(self : FileDialogMode) -> Int {
  match self {
    Open => 0
    Save => 1
    Directory => 2
  }
}

///|
/// Decodes a C dialog mode integer (`1` Save, `2` Directory; else `Open`).
pub fn FileDialogMode::from_int(v : Int) -> FileDialogMode {
  match v {
    1 => Save
    2 => Directory
    _ => Open
  }
}

///|
/// C: `int BK_file_dialog(const char * title, int mode, const char * dir, const char * file, const char *const * filters, int nfilters, int multiple, char *** r_paths)`
///
/// Runs the kit's file dialog in its own native window until answered and
/// returns the chosen paths (an empty array when cancelled or when this build
/// has no window host). `filters` are `"Label\t*.py *.txt"` style entries.
/// This blocks and needs a display: never call it from a headless CI test.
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
