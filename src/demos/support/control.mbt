// Draggable 0..1 value (`Dial`) for knobs, faders and scrubbers — the value
// type is immutable/`Eq` so it lives directly inside a TEA `Model`, and
// `dial_attrs` wires pointer capture + wheel events to an `on_change` handler.

///|
/// Direction along which pointer drag raises a `Dial` value.
///
/// Coordinates passed to `Dial::press_at` and `Dial::drag_to` are window/client
/// pixel positions (`x` right, `y` down); `Dial` projects them onto an axis
/// coordinate so that moving along `DialAxis` increases the value.
#derive(Eq)
pub(all) enum DialAxis {
  /// Vertical axis (moving up raises the value): axis coordinate is `-y`.
  Up
  /// Horizontal axis (moving right raises the value): axis coordinate is `x`.
  Right
}

///|
/// Immutable 0..1 value for knobs, faders and scrubbers, plus optional active
/// drag grab state `(pointer coordinate along axis, value at press)`.
///
/// `Dial` is a plain `Eq` value struct with public fields (`value`, `grab`), so
/// it lives directly inside a TEA `Model` and compares with `==`. Every method
/// returns a new `Dial` and leaves `self` unchanged. Normal value transitions
/// use `Dial::new` / `with_value` (both clamp to `0.0..1.0`) and the drag state
/// machine `press_at` -> `drag_to` -> `release_drag` (`Dial::dragging` queries
/// `grab`); `dial_attrs` wires these transitions to mouse, wheel and pointer
/// capture events on a DOM element.
///
/// Example:
/// ```mbt nocheck
/// let d0 = Dial::new(0.25)
/// let d1 = d0.press_at(10.0, 100.0, DialAxis::Up)
/// let d2 = d1.drag_to(10.0, 80.0, DialAxis::Up, 100.0)
/// let d3 = d2.release_drag()
/// let clamped = Dial::new(2.0).with_value(-1.0)
/// ignore((d1.dragging(), d2.value, d3.dragging(), clamped.value, d2 == d1))
/// ```
#derive(Eq)
pub(all) struct Dial {
  /// Current normalized value in `0.0..1.0` (unitless fraction, not pixels or degrees), clamped by `Dial::new` / `with_value` / `drag_to` / `wheel_step`.
  value : Double
  /// Active drag grab `(pointer coordinate along axis, value at press)`, or `None` when idle; the first element is `-y` for `DialAxis::Up` or `x` for `DialAxis::Right`, and the second element is the `value` captured at `press_at`.
  grab : (Double, Double)?
}

///|
/// Creates a dial with `value` clamped to `0.0..1.0` and no active drag
/// (`grab = None`, so `dragging()` is `false`).
///
/// `value` is a unitless fraction (`Double`), e.g. `Dial::new(0.5)` for a
/// half-scale knob, `Dial::new(0.0)` for minimum and `Dial::new(1.0)` for
/// maximum (`Dial::new(2.0)` clamps to `1.0`). Typical model initialization
/// passes `Dial::new(initial)` as the initial `Dial` field in `Model`, then
/// updates it in `update` via `on_change` from `dial_attrs`.
pub fn Dial::new(value : Double) -> Dial {
  { value: value.clamp(min=0.0, max=1.0), grab: None }
}

///|
/// Whether a pointer drag is currently in progress on this dial
/// (`self.grab is Some(_)`), i.e. a `press_at` (or `mousedown` from `dial_attrs`)
/// has started a drag that `release_drag` has not yet ended.
///
/// Useful for `view` styling (active/dragging visual state), conditional update
/// logic, or tests asserting that `release_drag` cleared the grab. Does not
/// depend on external mouse-button state — only on the immutable `grab` field
/// of this `Dial` value. Returns `false` on a freshly constructed `Dial::new`.
pub fn Dial::dragging(self : Dial) -> Bool {
  self.grab is Some(_)
}

///|
/// Returns a dial with `value` clamped to `0.0..1.0`, preserving the current
/// `grab` (an active drag is not started or cancelled). `self` is unchanged.
///
/// Note `drag_to` computes from the grab's stored `from` value (captured at
/// `press_at`), not from the current `value`, so changing `value` mid-drag with
/// `with_value` is superseded by the next `drag_to` relative to the original
/// press origin.
pub fn Dial::with_value(self : Dial, v : Double) -> Dial {
  { ..self, value: v.clamp(min=0.0, max=1.0) }
}

///|
/// Starts a drag at window/client pointer position `(x, y)` in pixels (for
/// example `m.client_pos().x` / `.y`).
///
/// Returns a copy with `grab = Some((at, self.value))` where `at = -y` for
/// `DialAxis::Up` (screen `y` points down, so negating it makes upward motion
/// positive) and `at = x` for `DialAxis::Right`. `value` is unchanged. Calling
/// `press_at` while already dragging replaces the grab origin with the current
/// `value` and pointer position.
pub fn Dial::press_at(self : Dial, x : Double, y : Double, axis : DialAxis) -> Dial {
  let at = match axis {
    Up => -y
    Right => x
  }
  { ..self, grab: Some((at, self.value)) }
}

///|
/// Updates `value` for pointer position `(x, y)` (window/client pixels) during
/// a drag; returns `self` unchanged when not dragging (`grab = None`).
///
/// With `grab = Some((at, from))`, computes `now = -y` (`DialAxis::Up`) or
/// `now = x` (`DialAxis::Right`) and returns
/// `self.with_value(from + (now - at) / tr)`, where `tr = travel` unless
/// `travel.abs() < 0.001`, in which case `tr = 1.0` (near-zero `travel` avoids
/// division by zero and behaves like `1.0` px full-scale travel).
///
/// `travel` is the signed pixel distance corresponding to a full `0..1` value
/// change along `axis`: with `travel = 100.0` and `DialAxis::Up`, moving the
/// pointer 100 px up (`y` decreases by 100, so `now - at` increases by 100)
/// changes `value` by `+1.0`; negative `travel` reverses drag polarity. The
/// result is clamped to `0.0..1.0` and keeps its `grab` (drag continues).
/// Always pass the same `axis` given to `press_at` so coordinates match.
pub fn Dial::drag_to(
  self : Dial,
  x : Double,
  y : Double,
  axis : DialAxis,
  travel : Double
) -> Dial {
  match self.grab {
    Some((at, from)) => {
      let now = match axis {
        Up => -y
        Right => x
      }
      let tr = if travel.abs() < 0.001 { 1.0 } else { travel }
      self.with_value(from + (now - at) / tr)
    }
    None => self
  }
}

///|
/// Ends a drag by returning a copy with `grab = None` and `value` unchanged
/// (clears the grab; harmless when `grab` is already `None`).
///
/// Preserves the final `value` reached during the drag (clamped in `0.0..1.0`
/// from the last `drag_to`). After `release_drag`, subsequent `drag_to` calls
/// return the dial unchanged until another `press_at` starts a new grab. This
/// is the method `dial_attrs` calls on `mouseup` (including releases outside
/// the element delivered via `pointer_capture`). `self` is not mutated.
pub fn Dial::release_drag(self : Dial) -> Dial {
  { ..self, grab: None }
}

///|
/// Returns a copy with `value` shifted by `delta / 40.0` and clamped to
/// `0.0..1.0` (`grab` unchanged), following the upstream `draggable` wheel
/// convention (`1/40` of full range per unit of `delta`).
///
/// `delta > 0` increases the value and `delta < 0` decreases it (`delta = 40.0`
/// steps by a full `1.0` range). `dial_attrs` passes the wheel event's vertical
/// offset `s.offset_pos().y` (the `dy` delivered to `"wheel"` handlers by
/// `Session::wheel`) as `delta`; on native windows that is kit's `wheel_y`
/// (`> 0` = wheel turned away / scroll up, which raises the value).
pub fn Dial::wheel_step(self : Dial, delta : Double) -> Dial {
  self.with_value(self.value + delta / 40.0)
}

///|
/// Wires relative drag (`travel` pixels for a full `0..1` range along `axis`)
/// and wheel (`offset_pos().y / 40.0` per event) onto an element, returning
/// `@cmd.Cmd`-producing `@html.Attrs` for use in `@html` builders' `attrs`.
///
/// Handlers attached (all dispatched through `@ui`'s event bubbling):
/// - `mousedown` (`on_mouse`): emits `on_change(d.press_at(pos.x, pos.y, axis))`
///   from `m.client_pos()`.
/// - `mousemove` (`on_mouse`): when `d.dragging()`, emits
///   `on_change(d.drag_to(pos.x, pos.y, axis, travel))`; otherwise `@cmd.none`.
/// - `mouseup` (`on_mouse`): when `d.dragging()`, emits
///   `on_change(d.release_drag())`; otherwise `@cmd.none`.
/// - `wheel` (`on_wheel`): on `@html.ScrollData(s)` emits
///   `on_change(d.wheel_step(s.offset_pos().y))`; otherwise `@cmd.none`.
///
/// Sets `pointer_capture` to `"true"` (`Attrs::set_bool`), which enables `@ui`'s
/// explicit pointer capture: while the primary button is held on this element,
/// `mousemove` and `mouseup` outside its bounds are still delivered to it, so
/// drags and releases outside the knob reach these handlers. The `d` value is
/// captured when `view` runs, so `on_change` must feed `Dial` updates back into
/// the TEA model and re-render `view` so subsequent events see fresh state.
/// The returned `Attrs` contains no `style`/`id` and can be composed with other
/// styles or handlers using `Attrs::merge` (which concatenates handlers).
///
/// Example:
/// ```mbt nocheck
/// let knob = @html.div(
///   style=@style.Style::new().width(48.0).height(48.0),
///   attrs=dial_attrs(Dial::new(0.5), DialAxis::Up, 120.0, fn(next : Dial) -> @cmd.Cmd {
///     ignore(next.value)
///     @cmd.none
///   }),
///   [ @html.text("") ],
/// )
/// ignore(knob)
/// ```
pub fn dial_attrs(
  d : Dial,
  axis : DialAxis,
  travel : Double,
  on_change : (Dial) -> @cmd.Cmd
) -> @html.Attrs {
  let a = @html.Attrs::build()
    .on_mouse("mousedown", @cmd.Emit(fn(m) {
      let pos = m.client_pos()
      on_change(d.press_at(pos.x, pos.y, axis))
    }))
    .on_mouse("mousemove", @cmd.Emit(fn(m) {
      if d.dragging() {
        let pos = m.client_pos()
        on_change(d.drag_to(pos.x, pos.y, axis, travel))
      } else {
        @cmd.none
      }
    }))
    .on_mouse("mouseup", @cmd.Emit(fn(_m) {
      if d.dragging() {
        on_change(d.release_drag())
      } else {
        @cmd.none
      }
    }))
  a.set_bool("pointer_capture", true).on_wheel(fn(ev) {
    match ev {
      @html.ScrollData(s) => on_change(d.wheel_step(s.offset_pos().y))
      _ => @cmd.none
    }
  })
}
