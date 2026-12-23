// Version (C: BK_version, BK_version_string).

///|
/// The kit library version the binary is linked against, as
/// `major * 10000 + minor * 100 + patch` (600 = 0.6.0).
pub fn version() -> Int {
  @bui.version()
}

///|
/// The linked kit version as `"MAJOR.MINOR.PATCH"`.
pub fn version_string() -> String {
  match @bui.version_string() {
    Some(s) => s
    None => ""
  }
}

///|
/// Succeeds when the linked kit is at least `major.minor.patch`.
/// The kit makes no API stability promise before 1.0: check the version
/// once at start-up if you call entry points newer than 0.6.0.
pub fn require_version(major : Int, minor : Int, patch : Int) -> Result[Unit, String] {
  let need = major * 10000 + minor * 100 + patch
  let have = version()
  if have >= need {
    Ok(())
  } else {
    let want = major.to_string() + "." + minor.to_string() + "." + patch.to_string()
    Err("BUI kit " + version_string() + " is older than the required " + want)
  }
}
