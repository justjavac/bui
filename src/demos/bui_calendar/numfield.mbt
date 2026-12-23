// Blender NumberField model: drag-scrub, live preview and math expression commit.

#derive(Eq)
priv struct NumScrub {
  key : String
  start_x : Double
  orig : Double
  moved : Bool
  before : Data
}

#derive(Eq)
priv struct NumText {
  key : String
  draft : String
  before : Data
  fresh : Bool
}

fn num_disabled(m : Model, key : String) -> Bool {
  if key != "ecount" {
    return false
  }
  match selected_event(m) {
    Some(e) => e.repeat <= 1
    None => true
  }
}

fn num_val(m : Model, key : String) -> Double {
  match selected_event(m) {
    Some(e) => {
      let tz = zone_off(m.ui.tz)
      let loc = e.start + tz
      match key {
        "estart" => rem_euclid(loc, DAY_MIN).to_double() / 60.0
        "edur" => e.dur.to_double()
        _ => e.repeat.to_double()
      }
    }
    None => 0.0
  }
}

fn num_str(m : Model, key : String) -> String {
  match key {
    "estart" => @demos.fmt_fixed(num_val(m, key), 2)
    _ => num_val(m, key).to_int().to_string()
  }
}

fn num_scrub_val(key : String, orig : Double, dx : Double) -> Double {
  match key {
    "estart" => {
      let raw = orig + dx * 0.02
      let snapped = @demos.round_int(raw * 4.0).to_double() / 4.0
      snapped.clamp(min=0.0, max=23.75)
    }
    "edur" => {
      let raw = orig + dx * 0.5
      let snapped = @demos.round_int(raw / 15.0) * 15
      snapped.clamp(min=SNAP, max=DAY_MIN).to_double()
    }
    _ => @demos.round_int(orig + dx * 0.1).clamp(min=1, max=52).to_double()
  }
}

fn num_minutes_of_hours(v : Double) -> Int {
  let h = v.clamp(min=0.0, max=23.75)
  div_euclid((h * 60.0).to_int(), SNAP) * SNAP
}

/// Applies a numeric value to the selected event inside `data` (no undo push).
fn apply_num_to_data(data : Data, sel : Int?, key : String, v : Double, tz : Int) -> (Data, String) {
  match sel {
    None => (data, "")
    Some(id) => {
      let events = data.events.copy()
      let mut found = false
      let mut st = ""
      for i = 0; i < events.length(); i = i + 1 {
        if events[i].id == id && !found {
          found = true
          let e = events[i]
          if key == "estart" {
            let m = num_minutes_of_hours(v)
            let day = div_euclid(e.start + tz, DAY_MIN)
            events[i] = { ..e, start: day * DAY_MIN + m - tz }
            st = "Starts " + clock(m)
          } else if key == "edur" {
            let d = @demos.round_int(v).clamp(min=SNAP, max=DAY_MIN)
            events[i] = { ..e, dur: d }
            st = "Lasts " + d.to_string() + " min"
          } else {
            let n = @demos.round_int(v).clamp(min=1, max=52)
            events[i] = { ..e, repeat: n }
            st = n.to_string() + " weeks"
          }
        }
      }
      ({ ..data, events }, st)
    }
  }
}

fn data_copy(d : Data) -> Data {
  { events: d.events.copy(), cals: d.cals.copy(), next_id: d.next_id }
}

/// Pushes an explicit pre-edit snapshot onto undo and applies status.
fn commit_snapshot(m : Model, before : Data, status : String) -> Model {
  let u = m.undo.copy()
  u.push(before)
  while u.length() > UNDO_LIMIT {
    let _ = u.remove(0)
  }
  { ..m, undo: u, redo: [], ui: { ..m.ui, status } }
}

fn selected_event(m : Model) -> Event? {
  match m.ui.sel {
    None => None
    Some(id) => {
      for e in m.data.events {
        if e.id == id {
          return Some(e)
        }
      }
      None
    }
  }
}
