// Version (C: BK_version, BK_version_string).

///|
/// Returns the version of the BUI kit C library linked into the process at
/// run time, encoded as `major * 10000 + minor * 100 + patch` (`600` is
/// `0.6.0`). Calls `BK_version()`, so it reports the library actually loaded
/// at run time (relevant when headers and a shared library can differ).
///
/// Prefer this integer for version comparisons; keep `minor` and `patch`
/// below `100` for unambiguous decimal packing.
///
/// C: `int BK_version(void)`
pub fn version() -> Int {
  @bui.version()
}

///|
/// Returns the linked kit version as a `"MAJOR.MINOR.PATCH"` string (for
/// example `"0.6.0"`), from `BK_version_string()`. The wrapper falls back to
/// `""` only if C returns NULL (normal kit builds return a static string).
///
/// Use `version()` rather than string order for comparisons: lexical order
/// sorts `"0.10.0"` before `"0.6.0"`.
///
/// C: `const char * BK_version_string(void)`
pub fn version_string() -> String {
  match @bui.version_string() {
    Some(s) => s
    None => ""
  }
}

///|
/// Checks that the run-time linked kit is at least `major.minor.patch` and
/// returns `Ok(())` when satisfied. On mismatch returns `Err(message)` where
/// `message` is `"BUI kit <actual> is older than the required <wanted>"` with
/// `actual` from `version_string()` and `wanted` formatted from the arguments.
///
/// Compares `version()` against `major * 10000 + minor * 100 + patch`, so pass
/// non-negative components with `minor` and `patch` in `0..99`. Pure check:
/// does not abort or throw; the caller decides how to handle `Err`.
///
/// The kit makes no API stability promise before 1.0: call once at start-up
/// before creating windows or contexts if you use entry points added after
/// your minimum version.
///
/// Example:
/// ```mbt nocheck
/// match require_version(0, 6, 0) {
///   Ok(_) => println("BUI kit version OK: " + version_string())
///   Err(msg) => println(msg)
/// }
/// ()
/// ```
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
