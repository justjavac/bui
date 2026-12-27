// Shared typed input helpers wrapping `@html.input` with native control island
// value/min/max/step plumbing (range `step` is a Double, unlike the Int param
// on `@html.input`).

///|
/// A range slider (`input type="range"`) supporting fractional `min`, `max`,
/// `step` and `value` (`Double`, unlike the `Int` `min`/`max`/`step` params on
/// `@html.input`).
///
/// Builds `@html.input` with `input_type=@html.InputType::Range` and stringifies
/// `min`, `max`, `step` and `value` with `fmt_fixed(..., 6)` (fixed 6 decimal
/// places, e.g. `0.25` -> `"0.250000"`): `min`/`max`/`step` are written via
/// `Attrs::set_str` into a copy of `attrs.unwrap_or(@html.Attrs::build())`
/// (overriding any existing `"min"`/`"max"`/`"step"` entries in `attrs` and
/// preserving its event handlers), and `value` is passed to `@html.input`'s
/// `value`. Values are stored as formatted; native widget clamping to
/// `[min, max]` applies at input time. When `id` is `Some`, it sets the element
/// id via `Attrs::with_id` (overriding any `id` in `attrs`); `style` is
/// forwarded to `@html.input`.
///
/// `on_input` is bound to the `"input"` event (`on_input`, not `on_change`):
/// the string payload is parsed with `parse_double`, calling `on_input(v)` on
/// `Some(v)` and returning `@cmd.none` when parsing fails. Because this is a
/// controlled `value=` input, update your model from `on_input` so the next
/// `view` passes the new value. For programmatic native range updates without
/// change echo, follow `@ui` native widget rules (silent `set_num("value")` on
/// the native node rather than synthesizing change events).
///
/// Example:
/// ```mbt nocheck
/// let slider = range_input(
///   0.25,
///   0.0,
///   1.0,
///   0.05,
///   fn(v : Double) -> @cmd.Cmd {
///     ignore(v)
///     @cmd.none
///   },
///   id="volume",
/// )
/// ignore(slider)
/// ```
pub fn range_input(
  value : Double,
  min : Double,
  max : Double,
  step : Double,
  on_input : (Double) -> @cmd.Cmd,
  id? : String,
  style? : @style.Style,
  attrs? : @html.Attrs
) -> @html.Html {
  let a = attrs.unwrap_or(@html.Attrs::build())
    .set_str("min", fmt_fixed(min, 6))
    .set_str("max", fmt_fixed(max, 6))
    .set_str("step", fmt_fixed(step, 6))
  let a = match id {
    Some(i) => a.with_id(i)
    None => a
  }
  @html.input(
    input_type=@html.InputType::Range,
    value=fmt_fixed(value, 6),
    on_input=@cmd.Emit(fn(s) {
      match parse_double(s) {
        Some(v) => on_input(v)
        None => @cmd.none
      }
    }),
    style?=style,
    attrs=a,
  )
}

///|
/// A checkbox (`input type="checkbox"`) wrapping `@html.input` with typed
/// boolean state.
///
/// Uses `input_type=@html.InputType::Checkbox` with controlled `checked` state
/// (`Bool`). Binds `on_change` to the `"change"` event (`@html.input`'s
/// `on_change: Emit[String]`): calls `on_change(true)` when the string payload
/// is `"true"` and `on_change(false)` otherwise (returning the resulting
/// `@cmd.Cmd`). `id`, `style` and `attrs` are forwarded directly to
/// `@html.input` (unlike `range_input`, `id` is passed as `@html.input`'s `id`
/// parameter, and `attrs` is passed through unchanged).
pub fn checkbox_input(
  checked : Bool,
  on_change : (Bool) -> @cmd.Cmd,
  id? : String,
  style? : @style.Style,
  attrs? : @html.Attrs
) -> @html.Html {
  @html.input(
    input_type=@html.InputType::Checkbox,
    checked=checked,
    on_change=@cmd.Emit(fn(s) { on_change(s == "true") }),
    style?=style,
    id?=id,
    attrs?=attrs,
  )
}

///|
/// Formats `v` in fixed decimal notation, stripping trailing fractional zeros
/// down to at least `min_decimals` places (handy for compact numeric readouts).
///
/// First formats with `fmt_fixed(v, max_d)` where `max_d =
/// max_decimals.clamp(min=0, max=6)` (rounds half away from zero, max 6 decimal
/// places), with `min_d = min_decimals.unwrap_or(0).clamp(min=0, max=max_d)`.
/// When `min_d == max_d` or the formatted string has no decimal point, returns
/// that string unchanged. Otherwise strips trailing `'0'` digits while keeping
/// at least `min_d` digits after the point, then removes a bare trailing `.` if
/// the fractional part became empty.
///
/// Examples of outputs: `fmt_trim(30.0, 2)` is `"30"`, `fmt_trim(1.23, 4)` is
/// `"1.23"`, `fmt_trim(1.2, 3, min_decimals=2)` is `"1.20"`, `fmt_trim(12.34, 0)`
/// is `"12"`. For always-fixed strings without stripping, use `fmt_fixed`.
pub fn fmt_trim(v : Double, max_decimals : Int, min_decimals? : Int) -> String {
  let max_d = max_decimals.clamp(min=0, max=6)
  let min_d = min_decimals.unwrap_or(0).clamp(min=0, max=max_d)
  let s = fmt_fixed(v, max_d)
  if min_d == max_d {
    return s
  }
  let chars = s.to_array()
  let mut dot = -1
  for i = 0; i < chars.length(); i = i + 1 {
    if chars[i] == '.' {
      dot = i
      break
    }
  }
  if dot < 0 {
    return s
  }
  // strip trailing zeros down to min_decimals first, then strip a bare dot
  let mut end = chars.length()
  while end > dot + 1 + min_d && chars[end - 1] == '0' {
    end = end - 1
  }
  if end == dot + 1 {
    end = dot
  }
  let mut out = ""
  for i = 0; i < end; i = i + 1 {
    out = out + chars[i].to_string()
  }
  out
}
