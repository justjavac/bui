///|
extern "c" fn install_ffi() -> Int = "mbx_bui_font_inter_install"

///|
/// Registers the built-in Inter variable font as BUI's default UI face.
///
/// Uses the original pinned variable font (SIL Open Font License 1.1,
/// Blender's UI font) at `wght=400` and `wght=700`, keeping the `opsz` axis
/// and FreeType's exact variable-font glyph rounding. It restores the generic
/// sans family lookup (`""`, `"Inter"`, `"sans-serif"`, `"system-ui"`, Tk font
/// names and CSS family lists using them); italic is synthesized as before.
/// Call this before creating windows or headless sessions; later calls are
/// no-ops. Returns `true` when the font was installed or had already been
/// installed, `false` if the raster backend rejected the data.
///
/// This package is optional: BUI's core C libraries are built with
/// `BUI_NO_INTER` and include no font bytes unless an application imports
/// `justjavac/bui/font_inter` and calls `install()`.
pub fn install() -> Bool {
  install_ffi() != 0
}