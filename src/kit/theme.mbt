// Global look and themes (C: BK_set_theme, BK_theme_*, BK_icon_*, BK_scale, ...).

///|
/// Activates a theme by name and discards any runtime overrides previously
/// made with `theme_set_color`/`theme_set_num`. Returns `true` on success; on
/// an unknown `name` returns `false` and leaves the active theme unchanged.
///
/// `name` is matched in this order:
/// - Registered custom theme names from `theme_load_json`/`theme_load_file`
///   (ASCII case-insensitive exact string match). A custom theme is applied
///   over its `"mode"` preset (`"dark"` or `"light"`) together with its own
///   `font.family`, `font.size`, `shadow` and color entries.
/// - Built-in presets, case-insensitively: `"dark"` or `"default"` (and
///   `"Blender Dark"`, `"Blender_Dark"`, `"Blender-Dark"`) for dark, `"light"`
///   (and `"Blender Light"`, etc.) for light.
///
/// On success every live context is marked layout- and full-dirty, its host
/// `request` callback is called to schedule a redraw, and `theme_generation()`
/// increments. If `set_theme` is never called, the `BUI_THEME` environment
/// variable (`"dark"` or `"light"`) chooses the initial preset on first theme
/// access (default `"dark"`).
///
/// C: `int BK_set_theme(const char *name)`
pub fn set_theme(name : String) -> Bool {
  @bui.set_theme(name) != 0
}

///|
/// Returns the active theme's display name in a `Some`:
/// - for a custom registered theme activated by `set_theme`, that theme's own
///   registered `"name"` (as declared in its JSON, e.g. `"Kit Test Dark"`);
/// - for a built-in preset, `"dark"` or `"light"` (lowercase).
///
/// Contrast with `theme_mode()`, which always returns the built-in base preset
/// `"dark"` or `"light"`. `None` is returned only if the underlying C string
/// pointer were null (in practice `BK_theme_name` always returns a string).
///
/// C: `const char *BK_theme_name(void)`
pub fn theme_name() -> String? {
  @bui.theme_name()
}

///|
/// Returns `Some("dark")` or `Some("light")`: the built-in preset mode the
/// active theme is based on. When a custom registered theme is active this is
/// its `"mode"` preset (`"dark"` by default if a theme file omitted `"mode"`);
/// it does not return custom theme names. `None` only if the C string were
/// null.
///
/// C: `const char *BK_theme_mode(void)`
pub fn theme_mode() -> String? {
  @bui.theme_mode()
}

///|
/// Looks up a colour of the active theme as straight (unpremultiplied) `Rgba`
/// with channels in `0.0..1.0`, or `None` for an unknown/non-colour key.
///
/// Accepted key spellings (built-in spellings are case-sensitive):
/// - Blender short palette names without a dot: `"text"`, `"text_hi"`,
///   `"region_bg"`, `"header_bg"`, `"tabs_bg"`, `"panel_back"`, `"cursor"`,
///   `"selection"`, `"node_back"`, `"node_grid"`, etc.
/// - Widget colour set shorthand `"<set>.<color>"`, e.g. `"regular.inner"`:
///   sets `regular`, `tool`, `toggle`, `radio`, `option`, `textfield`, `num`,
///   `numslider`, `menu`, `pulldown`, `menu_back`, `menu_item`, `list_item`,
///   `box`, `scroll`, `progress`, `tooltip`, `tab`, `pie_menu`, `curve` with
///   fields `outline`, `outline_sel`, `inner`, `inner_sel`, `item`, `text`,
///   `text_sel`.
/// - Key-table plain-English names (`"button.background"`, `"region.background"`,
///   `"caret"`, ...) or Blender key names (`"user_interface.wcol_regular.inner"`, ...).
/// - Application custom colour keys from the active custom theme's `"colors"`
///   object that the kit has no built-in field for (e.g. `"muted.foreground"`).
///
/// Short palette aliases expanded at theme-load time (such as
/// `"primary.background"`) are not themselves readable keys here.
///
/// Example:
/// ```mbt nocheck
/// let text_col = theme_color("text").unwrap_or(Rgba::rgb(1.0, 1.0, 1.0))
/// let panel_bg = theme_color("region_bg")
/// let inner = theme_color("regular.inner")
/// let button_bg = theme_color("button.background")
/// let unknown = theme_color("not_a_theme_key")
/// let _ = (text_col, panel_bg, inner, button_bg, unknown)
/// ```
///
/// C: `int BK_theme_color(const char *key, float r_rgba[4])`
pub fn theme_color(key : String) -> Rgba? {
  let a : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  if @bui.theme_color(key, a) != 0 {
    Some(rgba_from_floats(a))
  } else {
    None
  }
}

///|
/// Overrides one colour of the active theme in place until the next `set_theme`
/// call (which reloads the preset or theme definition and drops all such
/// overrides). Returns `true` on success, or `false` without changing anything
/// for an unknown or non-settable key.
///
/// `key` must be a colour key in the kit's key table (`TK_K_COLOR`): either its
/// plain-English name (`"button.background"`, `"button.text"`, `"region.background"`,
/// `"text"`, `"caret"`, ...) or its Blender key name
/// (`"user_interface.wcol_regular.inner"`, ...). Unlike `theme_color`, short
/// `<set>.<color>` shorthands like `"regular.inner"` and dot-less palette names
/// like `"region_bg"` are NOT accepted here, and application-defined custom
/// keys from a theme file's `"colors"` (`"muted.foreground"`) are read-only
/// through this function (`false`).
///
/// Channels of `color` (straight RGBA) are clamped to `0.0..1.0` and quantized
/// to 8 bits per channel (rounded to nearest byte `0..255`) by C, matching
/// theme storage. On success bumps `theme_generation()` and marks every live
/// context layout-dirty and full-dirty, requesting a redraw from each host.
///
/// C: `int BK_theme_set_color(const char *key, const float rgba[4])`
pub fn theme_set_color(key : String, color : Rgba) -> Bool {
  @bui.theme_set_color(key, color.to_floats()) != 0
}

///|
/// Overrides one number, flag or pixel metric of the active theme until the
/// next `set_theme` (e.g. `"button.roundness"`, `"button.border.width"`,
/// `"button.gradient.enabled"`, `"menu.shadow.size"`). Returns `true` on
/// success, `false` (leaving the value unchanged) for unknown keys, colour
/// keys, application custom-only numeric keys, or non-finite `value`
/// (`NaN` / infinity).
///
/// `key` must be a numeric/boolean entry in the kit's key table (`k_keys`),
/// named by plain-English name or Blender name — short `<set>.<color>` colour
/// shorthands and custom keys from a theme file are not settable here.
/// Clamping and interpretation depend on the key kind (`key_set_num`):
/// - `*.roundness` and `"menu.shadow.strength"`: float clamped to `0.0..1.0`.
/// - `*.border.width`: border width in pixels, clamped to `0.0..16.0` (`0.0`
///   means no outline); `theme_num` reads back this width in pixels.
/// - `*.corners.top_left` / `top_right` / `bottom_left` / `bottom_right`:
///   non-zero (`1.0`) = rounded corner, `0.0` = square corner.
/// - `*.gradient.enabled` and `*.emboss.enabled`: `0.0` = false, non-zero = true;
///   read back as `1.0` or `0.0`.
/// - Integer/short entries (`"menu.shadow.size"`, gradient shade values, ...):
///   rounded to nearest integer (`lround`); `"menu.shadow.size"` is additionally
///   clamped to `0..200`.
///
/// On success bumps `theme_generation()` and requests relayout + full redraw
/// of all live contexts. Note per-widget overrides here affect the kit theme
/// struct immediately; node layout may cache sizes until relayout runs.
///
/// C: `int BK_theme_set_num(const char *key, double value)`
pub fn theme_set_num(key : String, value : Double) -> Bool {
  @bui.theme_set_num(key, value) != 0
}

///|
/// Reads a numeric or boolean theme value from the active theme, or `None`
/// when `key` is unknown or is a colour key.
///
/// Looks up key-table numeric/boolean entries first by plain-English name
/// (`"button.roundness"`, `"button.border.width"`, `"menu.shadow.size"`, ...)
/// or Blender name (e.g. `"user_interface.wcol_regular.roundness"`), returning
/// their numeric value (`1.0`/`0.0` for boolean flags, pixels for
/// `border.width`). Colour keys found in the key table return `None` (use
/// `theme_color` for them). Keys not in the kit's key table fall back to the
/// active custom theme's application-defined numeric/boolean entries in its
/// `"colors"` object (ASCII case-insensitive custom-key match, e.g.
/// `"doc.spacing"`); custom colour strings are not returned as numbers.
///
/// C: `int BK_theme_num(const char *key, double *r_value)`
pub fn theme_num(key : String) -> Double? {
  let out : FixedArray[Double] = [0.0]
  if @bui.theme_num(key, out) != 0 {
    Some(out[0])
  } else {
    None
  }
}

///|
/// Number of custom themes currently registered from JSON or files (in the
/// order registered, max `64` slots). The built-in `"dark"` and `"light"`
/// presets are NOT counted (`theme_count()` is `0` in a fresh process before
/// any theme file/JSON is loaded). Replacing an already-registered theme name
/// with `theme_load_json` does not increase this count.
///
/// C: `int BK_theme_count(void)`
pub fn theme_count() -> Int {
  @bui.theme_count()
}

///|
/// Returns the name of registered custom theme at zero-based `index` in
/// registration order (`0 .. theme_count() - 1`), or `None` when `index` is
/// negative or `>= theme_count()` (`BK_theme_at` returns NULL past the end).
/// Feed a returned name to `set_theme(name)` to activate that theme.
///
/// C: `const char *BK_theme_at(int index)`
pub fn theme_at(index : Int) -> String? {
  @bui.theme_at(index)
}

///|
/// Returns every registered custom theme name in registration order (the
/// themes added via `theme_load_json` or `theme_load_file`, not the built-in
/// `"dark"`/`"light"` presets). Equivalent to collecting `theme_at(i)` for
/// `i` in `0 .. theme_count() - 1`. Returns a freshly allocated array of
/// copied `String`s (`[]` when no custom themes are registered).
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
/// Returns a monotonically increasing counter (`Int`, `BK_theme_generation`)
/// that changes whenever the active theme's values change: on `set_theme`
/// success, `theme_set_color` or `theme_set_num` success, or re-applying a
/// replaced theme that is currently active. Hosts that cache derived styles,
/// stylesheets or widget palettes can compare this generation against a
/// cached value to know when to rebuild. Unsuccessful calls that return
/// `false`/`Err` do not bump it (except a failed `set_theme` name lookup never
/// touches it).
///
/// C: `int BK_theme_generation(void)`
pub fn theme_generation() -> Int {
  @bui.theme_generation()
}

///|
/// Number of `"colors"` entries counted by the last theme JSON load as not
/// matching a kit key field or alias cleanly (`BK_theme_ignored`, reset to `0`
/// at the start of `BK_theme_load_json` — also reached after `theme_load_file`
/// opens its file; if `theme_load_file` fails to OPEN the file before JSON
/// loading starts, this counter keeps the previous load's value). Two cases
/// increment it:
/// - Unknown keys (no `k_keys` entry and no palette alias): counted here AND,
///   when their value is a parseable `#...` colour string, number or boolean,
///   STILL kept in `d->custom` as the theme's own application keys (readable
///   via `theme_color`/`theme_num` while that theme is active; non-colour
///   strings/objects under unknown keys are counted here but not stored).
/// - Known keys or aliases given a wrong value kind (e.g. string on a numeric
///   key, non-colour or malformed colour string on a colour key, number/bool
///   on a colour key or alias): counted here and dropped from `entries` (JSON
///   `null` values are skipped silently without incrementing `g_ignored`).
///
/// So a positive `theme_ignored()` is NOT a load failure and does not prevent
/// `Ok(...)` — inspect `Err`/`theme_error()` for actual load errors, and use
/// `theme_ignored()` to spot typos or unsupported keys in a theme file.
///
/// C: `int BK_theme_ignored(void)`
pub fn theme_ignored() -> Int {
  @bui.theme_ignored()
}

///|
/// Error message from the most recent `theme_load_json` or `theme_load_file`
/// call when that load failed, or `None` when it succeeded (C stores `""` on
/// success, mapped to `None` here; C's non-NULL buffer also means `None` maps
/// to `None`). The message describes the parse/schema failure (e.g.
/// `"theme file: expected an object with a \"themes\" array"`, a bad theme
/// `mode`, missing `"name"`, unreadable path, or file larger than 16 MiB).
/// Only theme loads update this buffer — `set_theme` returning `false` for an
/// unknown name does not write an error message here. `theme_load_json` and
/// `theme_load_file` already surface this message inside `Err(msg)`.
///
/// C: `const char *BK_theme_error(void)`
pub fn theme_error() -> String? {
  match @bui.theme_error() {
    Some(msg) => if msg == "" { None } else { Some(msg) }
    None => None
  }
}

///|
/// Parses and registers custom themes from JSON text. Returns `Ok(count)` of
/// how many themes from the file's `"themes"` array were registered (newly
/// added or replacing an earlier registered theme of the same ASCII
/// case-insensitive name), or `Err(message)` with the parse/validation error.
///
/// Loading is atomic per call: all themes in the JSON are parsed and validated
/// before any are committed — if one theme is invalid or the file has more
/// than `64` (`MAX_THEMES`) themes, nothing is added and `Err` is returned.
/// The global registry also holds at most `64` distinct custom theme names
/// (`MAX_THEMES`); once full, brand-new names are skipped (not counted in
/// `Ok(count)`), whereas existing names still replace in place and count.
///
/// Expected JSON shape (gpui-kit-like): a JSON object with a `"themes"` array,
/// e.g. `{"name": "Bundle", "themes": [{"name": "My Dark", "mode": "dark",
/// "font.family": "Inter", "font.size": 11, "radius": 0.4, "shadow": true,
/// "colors": {"primary.background": "#89b4fa", "button.background": "#302d41",
/// "muted.foreground": "#8696A0"}}]}` (shown inline; standard JSON whitespace,
/// newlines and indentation are all fine — standard JSON has no comments).
/// - `"themes"` must be a JSON array inside a JSON object root. Each element
///   needs a non-empty string `"name"`; optional `"mode"` is `"dark"` or
///   `"light"` (case-insensitive, default `"dark"` — any other value fails
///   the whole load).
/// - Each custom theme starts from its `"mode"` built-in preset when activated.
///   Optional top-level `"font.family"`, `"font.size"` (points), `"shadow"`
///   (bool) and `"radius"` (`0.0..1.0` applied to all non-panel widget
///   `.roundness` values) are applied first; then short palette aliases in
///   `"colors"` (like `"primary.background"`), then exact key entries — so
///   explicit per-widget keys beat `"radius"` and palette aliases.
/// - `"colors"` values for known keys use `"#rgb"`/`"#rgba"`/`"#rrggbb"`/
///   `"#rrggbbaa"` strings for colours or numbers/booleans for numeric/flag
///   keys (`corners.*`: `false`/`0` keeps a corner square). Keys the kit has
///   no field or alias for (like `"muted.foreground"`) are kept as the theme's
///   own custom keys: readable with `theme_color`/`theme_num` while that theme
///   is active, but NOT writable via `theme_set_color`/`theme_set_num` and
///   NOT via `theme_color` for palette aliases.
///
/// Registering a theme does NOT activate it unless its name matches the
/// currently active custom theme — if it replaces the active theme, the kit
/// immediately re-applies the updated definition (refreshing views and
/// resetting prior overrides). Otherwise call `set_theme(name)` to switch to
/// it. Loading also resets `theme_error()` (`None` on `Ok`) and `theme_ignored()`.
///
/// Example:
/// ```mbt nocheck
/// let json = "{\"themes\":[{\"name\":\"Doc Ocean\",\"mode\":\"dark\",\"font.size\":11,\"colors\":{\"button.background\":\"#302d41\",\"primary.background\":\"#89b4fa\",\"muted.foreground\":\"#8696A0\",\"doc.spacing\":6}}]}"
/// let mut status = ""
/// match theme_load_json(json) {
///   Ok(count) => {
///     let chosen = set_theme("Doc Ocean")
///     let muted = theme_color("muted.foreground")
///     let spacing = theme_num("doc.spacing")
///     let names = theme_names()
///     let _ = (count, chosen, muted)
///     let _ = (spacing, names)
///     status = "ok"
///   }
///   Err(err) => status = err
/// }
/// let _ = status
/// ```
///
/// C: `int BK_theme_load_json(const char *json)`
pub fn theme_load_json(json : String) -> Result[Int, String] {
  let n = @bui.theme_load_json(json)
  if n >= 0 {
    Ok(n)
  } else {
    Err(theme_error().unwrap_or("theme load failed"))
  }
}

///|
/// Loads and registers custom themes from a JSON theme file at filesystem
/// `path` (UTF-8 text, same format and rules as `theme_load_json`). Returns
/// `Ok(count)` of themes added/replaced (including any currently active theme
/// that was replaced, which is re-applied immediately), or `Err(message)`
/// from `theme_error()` (falling back to `"theme load failed"` if empty).
///
/// File-specific failure modes before JSON parsing: `path` cannot be opened
/// (`"cannot open ..."`), file size is negative or larger than 16 MiB
/// (`16 * 1024 * 1024` bytes, rejected as not a theme file), or out-of-memory.
/// Validation is atomic just like `theme_load_json`: on `Err` no new theme is
/// added. Does not switch the active theme to a newly loaded name by itself —
/// call `set_theme(name)` afterwards.
///
/// C: `int BK_theme_load_file(const char *path)`
pub fn theme_load_file(path : String) -> Result[Int, String] {
  let n = @bui.theme_load_file(path)
  if n >= 0 {
    Ok(n)
  } else {
    Err(theme_error().unwrap_or("theme load failed"))
  }
}

///|
/// Returns the global UI resolution scale factor (Blender's `U` resolution
/// scale, `BK_scale`), `1.0` by default (`1.0` corresponds to a widget unit
/// `unit()` of `20` pixels). Kit scales its widget metrics (widget unit, text
/// pixel size, paddings and default natural sizes) by this factor: for example
/// at `scale() == 2.0`, `unit()` is about `40` pixels so a widget sized in
/// widget units occupies more raster/window pixels. Node rectangles (`Node::rect`,
/// `draw` `rect`) and `Raster` drawing coordinates remain in one shared pixel
/// coordinate space — `scale()` changes how many pixels kit metrics take up,
/// not an extra offset on `Raster` coordinates.
///
/// C: `float BK_scale(void)`
pub fn scale() -> Double {
  @bui.scale().to_double()
}

///|
/// Sets the global UI resolution scale factor (`BK_set_scale`), clamped by C
/// to `0.5..4.0` (`BK_CLAMP(scale, 0.5f, 4.0f)` after conversion to C `float`),
/// so `scale()` afterwards reads back the clamped value. Resets kit text
/// measurement caches (`bk_measure_reset`) so text widths recompute at the new
/// scale. Global setting (not per-context); theme/layouts using `unit()`
/// follow the new scale.
///
/// C: `void BK_set_scale(float scale)`
pub fn set_scale(value : Double) -> Unit {
  @bui.set_scale(Float::from_double(value))
}

///|
/// Returns `U.widget_unit` in pixels (`BK_unit`), the kit's base layout metric
/// unit (`20` pixels at `scale() == 1.0`): computed by C as
/// `round(18 * dpi / 72) + 2 * pixelsize` where `dpi = int(72 * scale())` and
/// `pixelsize = max(1, dpi / 64)`. Kit default paddings, control heights and
/// the `TouchMode::Scroll` right-edge scrollbar strip width derive from this
/// unit rather than fixed pixel literals.
///
/// C: `int BK_unit(void)`
pub fn unit() -> Int {
  @bui.unit()
}

///|
/// Sets the global UI font family (`BK_set_font`) used by kit widgets and UI
/// text measurement (NOT a getter). `family` is a CSS-style font-family list
/// string (the same grammar `BUI_raster_set_font` takes), e.g. `"Inter"`,
/// `"Segoe UI"` or `"Inter, sans-serif"`, stored in C as a fixed 256-byte
/// buffer (`strncpy` truncates to 255 bytes). Passing `""` (empty string) or
/// default selects the platform UI font (the initial default is `""`).
///
/// Clears cached text widths and resets text measurement. Per-node font
/// family properties on text/label nodes still override the global family for
/// those nodes, and custom themes activated with `set_theme` may set their own
/// `"font.family"` (restored to `""` when leaving a theme that set it).
///
/// C: `void BK_set_font(const char *family)`
pub fn set_font(family : String) -> Unit {
  @bui.set_font(family)
}

///|
/// Returns the UI text size in points (`BK_font_size_points`), `11.0` points by
/// default (`UI_DEFAULT_TEXT_POINTS`). Effective raster font size scales with
/// `scale()` (`floor(points * scale() * node_text_scale + 0.5)` pixels in kit
/// text drawing). Browser-look HTML controls keep their own base text size
/// (13.33 px per header) rather than this global point size.
///
/// C: `float BK_font_size_points(void)`
pub fn font_size_points() -> Double {
  @bui.font_size_points().to_double()
}

///|
/// Sets the global UI text size in points (`BK_set_font_size`), converted to
/// C `float` and clamped by C to `6.0..48.0` points (`6` to `48` — values
/// outside that range do not take effect verbatim; `font_size_points()` reads
/// back the clamped value). Default is `11.0` points. Resets text measurement
/// caches so label/button text measures with the new size.
///
/// C: `void BK_set_font_size(float points)`
pub fn set_font_size(points : Double) -> Unit {
  @bui.set_font_size(Float::from_double(points))
}

///|
/// Enables or disables Blender-style UI text drop shadows (`BK_set_text_shadow`):
/// a soft dark shadow offset behind UI widget text (and panel titles). Enabled
/// by default (`true`). Pass `false` for flat crisp text without drop shadows.
/// Custom themes with a `"shadow"` boolean in their theme JSON apply their own
/// setting when activated via `set_theme` (and reset shadow back on when a
/// theme that set it is left).
///
/// C: `void BK_set_text_shadow(int on)`
pub fn set_text_shadow(on : Bool) -> Unit {
  @bui.set_text_shadow(if on { 1 } else { 0 })
}

///|
/// Returns `true` when Blender-style UI text drop shadows are currently enabled
/// (`BK_text_shadow` non-zero; on by default, toggled via `set_text_shadow` or
/// an activated custom theme's `"shadow"` setting).
///
/// C: `int BK_text_shadow(void)`
pub fn text_shadow() -> Bool {
  @bui.text_shadow() != 0
}

///|
/// Enables or disables kit UI animations globally (`BK_set_animations`,
/// enabled by default). `off` (`on = false`) also switches animation reduced
/// motion on (`BK_anim_set_reduced_motion(true)` — affects the animation
/// engine's reduced-motion flag and per header animated images), while `on =
/// true` restores normal motion (`reduced_motion` false). While global
/// animations are disabled, newly started widget animations snap straight to
/// their target value instead of interpolating over time (for example panel
/// collapse/expand or scrolling transitions jump immediately).
///
/// C: `void BK_set_animations(int enabled)`
pub fn set_animations(on : Bool) -> Unit {
  @bui.set_animations(if on { 1 } else { 0 })
}

///|
/// Returns the number of built-in vector icon definitions known to the kit
/// (`BK_icon_count`, i.e. `bk_icon_def_count - 1`, excluding reserved slot `0`).
///
/// Important: icon IDs are NOT dense `1..icon_count()` integers, and this count
/// is NOT the number of entries in the icon name listing. Blender SVG icons
/// receive IDs starting at `4096` (`BK_SVG_BASE + index`). To enumerate icon
/// names, iterate `i` in `0 .. icon_list_count() - 1` with `icon_list_name(i)`
/// and convert each name to its drawable ID via `icon_id(name)`. Use `icon_id`
/// on tree/menu item icon names (`0` means no icon).
///
/// C: `int BK_icon_count(void)`
pub fn icon_count() -> Int {
  @bui.icon_count()
}

///|
/// Looks up the numeric icon ID for an exact icon `name` (case-sensitive
/// `strcmp` matching — e.g. Blender icon names such as `"BLENDER"` or SVG icon
/// names from `icon_list_name`). Returns `0` when `name` is `""` or unknown.
///
/// ID layout: Blender's own SVG icons win ties and get IDs `>= 4096`
/// (`4096 + svg_index`, `BK_SVG_BASE` = `4096`); kit's extra built-in vector
/// icons without a matching SVG name get IDs in `1 .. icon_count()-1`. Pass
/// nonzero IDs to icon properties (e.g. menu item `icon`); pass `0` (or leave
/// default) for no icon. Name -> ID -> `icon_name` round-trips for known icons.
///
/// C: `int BK_icon_id(const char *name)`
pub fn icon_id(name : String) -> Int {
  @bui.icon_id(name)
}

///|
/// Returns the icon name for a numeric icon ID (`id` from `icon_id`, `>= 4096`
/// for SVG icons or `1 .. icon_count()-1` for vector icons). For unknown,
/// negative or `0` IDs, C `BK_icon_name` returns the empty string `""` (not a
/// NULL pointer), so `@bui.icon_name` yields `Some("")` — i.e. expect
/// `Some(name)` for known IDs and `Some("")` for invalid IDs rather than
/// `None`. (`None` only occurs if the C pointer itself were NULL.) Use
/// `name != ""` or check `Some(s) if s != ""` to test validity.
///
/// C: `const char *BK_icon_name(int id)`
pub fn icon_name(id : Int) -> String? {
  @bui.icon_name(id)
}

///|
/// Returns the total number of icon names in the kit's canonical name listing
/// (`BK_icon_list_count`): all of Blender's SVG icon names plus any built-in
/// kit vector icon names that Blender's SVG set does not already contain
/// (deduplicated by name against SVG names, so each listed name is unique).
/// Iterate valid indices `0 .. icon_list_count() - 1` with `icon_list_name`.
/// Unlike `icon_count()`, this is the complete listing size for pickers/menus.
///
/// C: `int BK_icon_list_count(void)`
pub fn icon_list_count() -> Int {
  @bui.icon_list_count()
}

///|
/// Returns entry `index` (zero-based) of the canonical icon name listing
/// (Blender's SVG icon names first in their table order, then the extra kit
/// vector icon names that SVG lacks). For negative `index` or `index >=
/// icon_list_count()`, C `BK_icon_list_name` returns the non-NULL empty string
/// `""`, which maps to `Some("")` rather than `None` — check bounds with
/// `icon_list_count()` (or filter empty strings) rather than relying on
/// `None` past the end. Every in-range listed name has a nonzero `icon_id`.
///
/// C: `const char *BK_icon_list_name(int i)`
pub fn icon_list_name(index : Int) -> String? {
  @bui.icon_list_name(index)
}

///|
/// Evaluates a Blender-style Python-like number input expression (`expr`) and
/// returns `Some(value)` as a `Double`, or `None` when it cannot be evaluated
/// to a finite number. Pure math evaluation with no UI/theme side effects —
/// the same engine behind Blender's number-field math input (`2*pi`, etc.).
///
/// Supported syntax includes arithmetic operators (`+`, `-`, `*`, `/`, `%`,
/// power `^`), parentheses, numeric literals (integer, decimal, scientific
/// notation), math constants such as `pi`, built-in functions (`min`, `max`,
/// `sin`, `cos`, `sqrt`, etc.), comparisons (`<`, `<=`, `==`, `!=`, ...) and
/// conditional/ternary expressions. No host variables/parameters are
/// supplied to the C parser (`param_names` NULL, `params_len` 0), so unknown
/// variable names fail.
///
/// Returns `None` for empty/whitespace-only or malformed syntax, unknown
/// identifiers or functions, evaluation errors, OR non-finite results
/// (`std::isfinite(value)` is required by C `BUI_expr_eval`, so `NaN` and
/// `+/-inf` never escape through `Some`).
///
/// C: `int BK_eval_number(const char *expr, double *r_value)`
pub fn eval_number(expr : String) -> Double? {
  let out : FixedArray[Double] = [0.0]
  if @bui.eval_number(expr, out) != 0 {
    Some(out[0])
  } else {
    None
  }
}
