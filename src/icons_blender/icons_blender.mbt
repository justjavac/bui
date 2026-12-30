///|
/// Colored icon (`DEF_ICON_COLOR`): the SVG carries its own fills.
pub const ICON_KIND_COLORED : Int = -1

///|
/// Monochrome icon using the text color.
pub const ICON_KIND_MONO : Int = 0

///|
/// Monochrome icon tinted with the theme scene color.
pub const ICON_KIND_SCENE : Int = 1

///|
/// Monochrome icon tinted with the theme collection color.
pub const ICON_KIND_COLLECTION : Int = 2

///|
/// Monochrome icon tinted with the theme object color.
pub const ICON_KIND_OBJECT : Int = 3

///|
/// Monochrome icon tinted with the theme object-data color.
pub const ICON_KIND_OBJECT_DATA : Int = 4

///|
/// Monochrome icon tinted with the theme modifier color.
pub const ICON_KIND_MODIFIER : Int = 5

///|
/// Monochrome icon tinted with the theme shading color.
pub const ICON_KIND_SHADING : Int = 6

///|
/// Monochrome icon tinted with the theme folder color.
pub const ICON_KIND_FOLDER : Int = 7

///|
/// Monochrome icon tinted with the theme fund color.
pub const ICON_KIND_FUND : Int = 8

///|
/// One Blender SVG icon definition from the built-in table.
pub(all) struct SvgIcon {
  /// Icon name used by `@kit.icon_id` (for example `"CHECKBOX_HLT"`).
  name : String
  /// Tint category; one of the `ICON_KIND_*` constants.
  kind : Int
  /// SVG markup for the icon.
  svg : String
}

///|
extern "c" fn activate_ffi() -> Int = "mbx_bui_icons_blender_activate"

///|
extern "c" fn count_ffi() -> Int = "mbx_bui_icons_blender_count"

///|
extern "c" fn name_ffi(index : Int) -> String = "mbx_bui_icons_blender_name"

///|
extern "c" fn kind_ffi(index : Int) -> Int = "mbx_bui_icons_blender_kind"

///|
extern "c" fn svg_ffi(index : Int) -> String = "mbx_bui_icons_blender_svg"

///|
/// Opts into linking the built-in Blender SVG icon table and returns `true`
/// when it is present.
///
/// The table is the 781-icon `kit_icons_svg.c` set from upstream BUI
/// (GPL-2.0-or-later), carried by this optional subpackage instead of the core
/// `bui_kit` library. Calling any function in this package links the table; call
/// `install()` once during startup as an explicit opt-in before relying on
/// `@kit.icon_id` / `@kit.icon_name` for Blender icon names. After the table is
/// linked, kit's icon APIs include these Blender icons again. Returns `true`
/// when the table has icons, `false` if it is unexpectedly empty.
pub fn install() -> Bool {
  activate_ffi() > 0
}

///|
/// Number of icons in the built-in schema table (781 for the pinned snapshot).
pub fn count() -> Int {
  count_ffi()
}

///|
/// Name of the icon at `index` in table order (for example `"CHECKBOX_HLT"`),
/// or `None` when `index` is outside `0..<count()`.
pub fn name(index : Int) -> String? {
  if index < 0 || index >= count() {
    None
  } else {
    Some(name_ffi(index))
  }
}

///|
/// Theme tint kind of the icon at `index` (one of the `ICON_KIND_*` constants),
/// or `None` when `index` is outside `0..<count()`.
pub fn kind(index : Int) -> Int? {
  if index < 0 || index >= count() {
    None
  } else {
    Some(kind_ffi(index))
  }
}

///|
/// Raw SVG markup of the icon at `index`, or `None` when `index` is outside
/// `0..<count()`.
pub fn svg(index : Int) -> String? {
  if index < 0 || index >= count() {
    None
  } else {
    Some(svg_ffi(index))
  }
}

///|
/// Looks up an icon by its exact uppercase name (linear scan over the table).
/// Returns `None` when the name is not in the Blender icon set.
pub fn find(icon_name : String) -> SvgIcon? {
  for i = 0; i < count(); i = i + 1 {
    if name_ffi(i) == icon_name {
      return Some({ name: icon_name, kind: kind_ffi(i), svg: svg_ffi(i) })
    }
  }
  None
}

///|
/// All icon names in table order.
pub fn names() -> Array[String] {
  let out : Array[String] = []
  for i = 0; i < count(); i = i + 1 {
    out.push(name_ffi(i))
  }
  out
}

///|
/// All icons in table order (name, kind, raw SVG markup).
pub fn all() -> Array[SvgIcon] {
  let out : Array[SvgIcon] = []
  for i = 0; i < count(); i = i + 1 {
    out.push({ name: name_ffi(i), kind: kind_ffi(i), svg: svg_ffi(i) })
  }
  out
}