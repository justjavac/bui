// Draggable 0..1 value (`Dial`) for knobs, faders and scrubbers — the value
// type is immutable/`Eq` so it lives directly inside a TEA `Model`, and
// `dial_attrs` wires pointer capture + wheel events to an `on_change` handler.

///|
/// Which pointer direction raises a dial's value.
#derive(Eq)
pub(all) enum DialAxis {
  Up
  Right
}

///|
/// A 0..1 value and the active grab `(pointer coordinate along axis, value at
/// press)`, if a drag is under way.
#derive(Eq)
pub(all) struct Dial {
  /// Current dial value, clamped to `0.0..1.0`.
  value : Double
  /// Active drag grab `(pointer coordinate along axis, value at press)`, or `None` when not dragging.
  grab : (Double, Double)?
}

///|
/// Creates a dial with `value` clamped to `0.0..1.0` and no active drag.
pub fn Dial::new(value : Double) -> Dial {
  { value: value.clamp(min=0.0, max=1.0), grab: None }
}

///|
/// Whether a pointer drag is currently in progress on this dial.
pub fn Dial::dragging(self : Dial) -> Bool {
  self.grab is Some(_)
}

///|
/// Returns a dial with clamped value `v`.
pub fn Dial::with_value(self : Dial, v : Double) -> Dial {
  { ..self, value: v.clamp(min=0.0, max=1.0) }
}

///|
/// Starts a drag at pointer position `pos` (window `x` or `y`).
pub fn Dial::press_at(self : Dial, x : Double, y : Double, axis : DialAxis) -> Dial {
  let at = match axis {
    Up => -y
    Right => x
  }
  { ..self, grab: Some((at, self.value)) }
}

///|
/// Updates the value for pointer position `(x, y)` during a drag; unchanged
/// (returns `self`) when not dragging.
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
/// Ends a drag (clears the grab).
pub fn Dial::release_drag(self : Dial) -> Dial {
  { ..self, grab: None }
}

///|
/// Wheel step (`delta / 40`, upstream `draggable` wheel convention).
pub fn Dial::wheel_step(self : Dial, delta : Double) -> Dial {
  self.with_value(self.value + delta / 40.0)
}

///|
/// Wires relative drag (`travel` pixels for full range along `axis`) and
/// wheel (`1/40` per unit of wheel delta) onto an element. Relies on `@ui`'s
/// pointer capture so drags outside the element still reach it.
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
