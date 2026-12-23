// Runtime animation helpers: transition property matching and sampling of
// active transitions / keyframe animations against the virtual clock.

///|
priv struct ActiveTransition {
  from : @style.ComputedStyle
  to : @style.ComputedStyle
  start_ms : Int32
  spec : @style.Transition
}

///|
priv struct ActiveKeyframes {
  start_ms : Int32
  anims : Array[@style.Animation]
}

///|
/// Whether the named transition property differs between two computed styles.
fn transition_property_changed(
  prop : String,
  a : @style.ComputedStyle,
  b : @style.ComputedStyle,
) -> Bool {
  match prop {
    "all" | "*" => a != b
    "opacity" => a.opacity != b.opacity
    "color" => a.color != b.color
    "background" | "background-color" | "bg" => a.bg_paint != b.bg_paint
    "border-color" => a.border.color != b.border.color
    "border-radius" | "radius" => a.border.radius != b.border.radius
    "width" => a.width != b.width
    "height" => a.height != b.height
    "min-width" => a.min_width != b.min_width
    "min-height" => a.min_height != b.min_height
    "max-width" => a.max_width != b.max_width
    "max-height" => a.max_height != b.max_height
    "left" => a.left != b.left
    "right" => a.right != b.right
    "top" => a.top != b.top
    "bottom" => a.bottom != b.bottom
    "padding" => a.padding != b.padding
    "margin" => a.margin != b.margin
    "font-size" => a.font_size != b.font_size
    "line-height" => a.line_height != b.line_height
    "letter-spacing" => a.letter_spacing != b.letter_spacing
    "box-shadow" | "shadow" => a.shadow != b.shadow
    "transform" => a.transform != b.transform
    "transform-origin" | "origin" => a.transform_origin != b.transform_origin
    "filter" => a.filter != b.filter
    "backdrop-filter" | "backdrop" => a.backdrop != b.backdrop
    "clip-path" => a.clip_path != b.clip_path
    "mix-blend-mode" => a.mix_blend_mode != b.mix_blend_mode
    "perspective" => a.perspective != b.perspective
    "border-corner-radius" | "corners" => a.corners != b.corners
    _ => false
  }
}

///|
/// First transition declaration in `specs` whose property changed between `a`
/// and `b`.
fn first_transition_spec(
  specs : Array[@style.Transition],
  a : @style.ComputedStyle,
  b : @style.ComputedStyle,
) -> @style.Transition? {
  for i = 0; i < specs.length(); i = i + 1 {
    let spec = specs[i]
    if spec.duration_ms > 0 && transition_property_changed(spec.property, a, b) {
      return Some(spec)
    }
  }
  None
}

///|
/// Projects an interpolated style onto only the field(s) named by a CSS
/// `transition-property` (comma-separated list supported), leaving every
/// other property at its target (`to`) value.
fn transition_only_property(
  prop : String,
  to : @style.ComputedStyle,
  mixed : @style.ComputedStyle,
) -> @style.ComputedStyle {
  if !prop.contains(",") {
    return transition_apply_one(prop.trim().to_owned(), to, mixed)
  }
  let mut out = to
  for part in prop.split(",") {
    let name = part.trim().to_owned()
    if name == "all" || name == "*" {
      out = mixed
    } else {
      out = transition_apply_one(name, out, mixed)
    }
  }
  out
}

///|
fn transition_apply_one(
  name : String,
  base : @style.ComputedStyle,
  mixed : @style.ComputedStyle,
) -> @style.ComputedStyle {
  match name {
    "all" | "*" => mixed
    "opacity" => { ..base, opacity: mixed.opacity, }
    "color" => { ..base, color: mixed.color, }
    "background" | "background-color" | "bg" =>
      { ..base, bg_paint: mixed.bg_paint, }
    "border-color" =>
      { ..base, border: { ..base.border, color: mixed.border.color, }, }
    "border-radius" | "radius" =>
      { ..base, border: { ..base.border, radius: mixed.border.radius, }, }
    "width" => { ..base, width: mixed.width, }
    "height" => { ..base, height: mixed.height, }
    "min-width" => { ..base, min_width: mixed.min_width, }
    "min-height" => { ..base, min_height: mixed.min_height, }
    "max-width" => { ..base, max_width: mixed.max_width, }
    "max-height" => { ..base, max_height: mixed.max_height, }
    "left" => { ..base, left: mixed.left, }
    "right" => { ..base, right: mixed.right, }
    "top" => { ..base, top: mixed.top, }
    "bottom" => { ..base, bottom: mixed.bottom, }
    "padding" => { ..base, padding: mixed.padding, }
    "margin" => { ..base, margin: mixed.margin, }
    "font-size" => { ..base, font_size: mixed.font_size, }
    "line-height" => { ..base, line_height: mixed.line_height, }
    "letter-spacing" => { ..base, letter_spacing: mixed.letter_spacing, }
    "box-shadow" | "shadow" => { ..base, shadow: mixed.shadow, }
    "transform" => { ..base, transform: mixed.transform, }
    "transform-origin" | "origin" =>
      { ..base, transform_origin: mixed.transform_origin, }
    "filter" => { ..base, filter: mixed.filter, }
    "backdrop-filter" | "backdrop" => { ..base, backdrop: mixed.backdrop, }
    "clip-path" => { ..base, clip_path: mixed.clip_path, }
    "mix-blend-mode" => { ..base, mix_blend_mode: mixed.mix_blend_mode, }
    "perspective" => { ..base, perspective: mixed.perspective, }
    "border-corner-radius" | "corners" => { ..base, corners: mixed.corners, }
    _ => base
  }
}

///|
/// Evaluates one active transition at `now`: `(finished, style)`.
fn transition_at(
  at : ActiveTransition,
  now : Int32,
) -> (Bool, @style.ComputedStyle) {
  let elapsed = (now - at.start_ms).to_double() - at.spec.delay_ms.to_double()
  let dur = at.spec.duration_ms.to_double()
  if dur <= 0.0 || elapsed >= dur {
    return (true, at.to)
  }
  if elapsed <= 0.0 {
    return (false, at.from)
  }
  let t = at.spec.easing.sample(elapsed / dur)
  let mixed = @style.interpolate_computed(at.from, at.to, t)
  (false, transition_only_property(at.spec.property, at.to, mixed))
}

///|
/// Evaluates a keyframe animation group at `now`: `(override, still_active)`.
fn keyframes_at(
  ak : ActiveKeyframes,
  now : Int32,
  base : @style.ComputedStyle,
) -> (@style.ComputedStyle?, Bool) {
  let elapsed = (now - ak.start_ms).to_double()
  let mut any_active = false
  let mut out : @style.ComputedStyle? = None
  for i = 0; i < ak.anims.length(); i = i + 1 {
    let a = ak.anims[i]
    if a.is_active(elapsed) {
      any_active = true
    }
    match out {
      None =>
        match a.sample_style(elapsed, base) {
          Some(cs) => out = Some(cs)
          None => ()
        }
      Some(_) => ()
    }
  }
  (out, any_active)
}
