// Global look and themes (C: BK_set_theme, BK_theme_*, BK_icon_*, BK_scale, ...).

///|
/// Selects the built-in theme `"dark"` or `"light"` (case-insensitive).
/// Returns `false` for an unknown name (the theme stays).
pub fn set_theme(name : String) -> Bool {
  @bui.set_theme(name) != 0
}

///|
/// The active theme's name: `"dark"` or `"light"`.
pub fn theme_name() -> String? {
  @bui.theme_name()
}

///|
/// The built-in theme the active one is based on (`"dark"` or `"light"`).
pub fn theme_mode() -> String? {
  @bui.theme_mode()
}

///|
/// A colour of the active theme (e.g. `"text"`, `"region_bg"`, `"regular.inner"`),
/// RGBA 0..1, or `None` for an unknown key.
pub fn theme_color(key : String) -> Rgba? {
  let a : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  if @bui.theme_color(key, a) != 0 {
    Some(rgba_from_floats(a))
  } else {
    None
  }
}

///|
/// Overrides one colour of the active theme until the next `set_theme`.
/// `key` must be a key the kit knows (`"text"`, `"button.background"`, ...);
/// keys a theme file declares for the application are read-only (`false`).
pub fn theme_set_color(key : String, color : Rgba) -> Bool {
  @bui.theme_set_color(key, color.to_floats()) != 0
}

///|
/// Overrides one number (or boolean) of the active theme until the next `set_theme`
/// (e.g. `"button.roundness"`, `"button.border.width"`).
pub fn theme_set_num(key : String, value : Double) -> Bool {
  @bui.theme_set_num(key, value) != 0
}

///|
/// A number of the active theme (`"button.roundness"`, `"button.border.width"`, ...),
/// or `None`.
pub fn theme_num(key : String) -> Double? {
  let out : FixedArray[Double] = [0.0]
  if @bui.theme_num(key, out) != 0 {
    Some(out[0])
  } else {
    None
  }
}

///|
/// Number of themes registered from JSON or files. The built-in `"dark"` and
/// `"light"` themes are not counted.
pub fn theme_count() -> Int {
  @bui.theme_count()
}

///|
/// Name of registered theme `index`, or `None` past the end.
pub fn theme_at(index : Int) -> String? {
  @bui.theme_at(index)
}

///|
/// Every registered theme name (the ones a theme file added).
pub fn theme_names() -> Array[String] {
  let out : Array[String] = []
  let n = theme_count()
  for i = 0; i < n; i = i + 1 {
    match theme_at(i) {
      Some(name) => out.push(name)
      None => ()
    }
  }
  out
}

///|
/// A number that changes whenever any theme value does.
pub fn theme_generation() -> Int {
  @bui.theme_generation()
}

///|
/// How many keys of the last theme load the kit had no use for.
pub fn theme_ignored() -> Int {
  @bui.theme_ignored()
}

///|
/// The error message of the last failed theme load, or `None` when the last
/// load succeeded.
pub fn theme_error() -> String? {
  match @bui.theme_error() {
    Some(msg) => if msg == "" { None } else { Some(msg) }
    None => None
  }
}

///|
/// Loads themes from JSON text. Returns how many were added (a theme with
/// the name of an earlier one replaces it) or the error message.
pub fn theme_load_json(json : String) -> Result[Int, String] {
  let n = @bui.theme_load_json(json)
  if n >= 0 {
    Ok(n)
  } else {
    Err(theme_error().unwrap_or("theme load failed"))
  }
}

///|
/// Loads themes from a theme file. Returns how many were added, or the error.
pub fn theme_load_file(path : String) -> Result[Int, String] {
  let n = @bui.theme_load_file(path)
  if n >= 0 {
    Ok(n)
  } else {
    Err(theme_error().unwrap_or("theme load failed"))
  }
}

///|
/// Blender's resolution scale (1.0 = 20 px widgets).
pub fn scale() -> Double {
  @bui.scale().to_double()
}

///|
/// Sets the resolution scale.
pub fn set_scale(value : Double) -> Unit {
  @bui.set_scale(Float::from_double(value))
}

///|
/// `U.widget_unit` in pixels: the base unit of the kit's layouts.
pub fn unit() -> Int {
  @bui.unit()
}

///|
/// The UI font family (`""` = the platform UI font).
pub fn set_font(family : String) -> Unit {
  @bui.set_font(family)
}

///|
/// The UI text size in points (11 by default).
pub fn font_size_points() -> Double {
  @bui.font_size_points().to_double()
}

///|
/// Sets the UI text size in points.
pub fn set_font_size(points : Double) -> Unit {
  @bui.set_font_size(Float::from_double(points))
}

///|
/// Blender-style UI text shadows (on by default).
pub fn set_text_shadow(on : Bool) -> Unit {
  @bui.set_text_shadow(if on { 1 } else { 0 })
}

///|
/// Whether Blender-style UI text shadows are enabled (see `set_text_shadow`).
pub fn text_shadow() -> Bool {
  @bui.text_shadow() != 0
}

///|
/// Enables or disables animations globally.
pub fn set_animations(on : Bool) -> Unit {
  @bui.set_animations(if on { 1 } else { 0 })
}

///|
/// Number of icons the kit knows.
pub fn icon_count() -> Int {
  @bui.icon_count()
}

///|
/// The icon id of `name`, or `0` when unknown.
pub fn icon_id(name : String) -> Int {
  @bui.icon_id(name)
}

///|
/// The icon name of `id`, or `None`.
pub fn icon_name(id : Int) -> String? {
  @bui.icon_name(id)
}

///|
/// Number of icon names in the kit's icon list.
pub fn icon_list_count() -> Int {
  @bui.icon_list_count()
}

///|
/// Icon list entry `index`, or `None` past the end.
pub fn icon_list_name(index : Int) -> String? {
  @bui.icon_list_name(index)
}

///|
/// C: `int BK_eval_number(const char * expr, double * r_value)`
///
/// Evaluates a Blender-style number input expression (`"2*pi"`,
/// `"1/3 + 2^2"`, `min`/`max`/`sin`/`sqrt`, ternary, comparisons, ...),
/// returning its value or `None` when the expression is not valid.
pub fn eval_number(expr : String) -> Double? {
  let out : FixedArray[Double] = [0.0]
  if @bui.eval_number(expr, out) != 0 {
    Some(out[0])
  } else {
    None
  }
}
