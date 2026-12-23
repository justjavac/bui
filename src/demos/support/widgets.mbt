// Shared typed input helpers wrapping `@html.input` with native control island
// value/min/max/step plumbing (range `step` is a Double, unlike the Int param
// on `@html.input`).

///|
/// A range input (`input type="range"`) whose `min`, `max`, `step` and `value`
/// support fractional numbers. `on_input` receives the numeric value.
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
/// A checkbox input (`input type="checkbox"`); `on_change` receives the new
/// checked state.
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
/// Formats a trimmed fixed decimal string without trailing zeros (handy for
/// compact readouts); keeps at least `min_decimals` decimal places.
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
