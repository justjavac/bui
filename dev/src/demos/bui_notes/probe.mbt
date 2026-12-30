// Compact DOM data-probe of Model fields for white-box assertions.

fn model_probe(m : Model) -> String {
  let sel_s = match m.sel {
    Some(s) => {
      let at = match s.at {
        AtTitle => "t"
        AtBlock(i) => "b" + i.to_string()
      }
      s.slot.to_string() + ":" + at
    }
    None => "-"
  }
  let fld_s = match m.field {
    Some((sl, i)) => sl.to_string() + ":" + i.to_string()
    None => "-"
  }
  let drag_s = match m.drag {
    None => "-"
    Some(DragPage(p, _, live, ov)) => {
      let o = match ov {
        None => "-"
        Some(DropBefore(t)) => "b" + t.to_string()
        Some(DropInto(t)) => "i" + t.to_string()
        Some(DropAfter(t)) => "a" + t.to_string()
      }
      "pg:" + p.to_string() + ":" + (if live { "1" } else { "0" }) + ":" + o
    }
    Some(DragBlock(s, f, t)) =>
      "blk:" + s.to_string() + ":" + f.to_string() + ":" + t.to_string()
    Some(DragCard(s, t, _, live, ov)) => {
      let os = match ov {
        None => "-"
        Some(st) => status_index(st).to_string()
      }
      "cd:" + s.to_string() + ":" + t.to_string() + ":" + (if live { "1" } else { "0" }) + ":" + os
    }
  }
  let p6 = if m.space.pages.length() > 6 {
    match m.space.pages[6].parent {
      Some(q) => q.to_string()
      None => "-"
    }
  } else {
    "?"
  }
  let p1 = if m.space.pages.length() > 1 {
    match m.space.pages[1].parent {
      Some(q) => q.to_string()
      None => "-"
    }
  } else {
    "?"
  }
  let (leaves, _) = layout_split(m.split, 0.0, 0.0, m.vp_w, m.vp_h)
  "o=" +
  m.open[0].to_string() +
  "," +
  m.open[1].to_string() +
  ";sel=" +
  sel_s +
  ";fld=" +
  fld_s +
  ";fi=" +
  m.focus_input.unwrap_or("-") +
  ";drag=" +
  drag_s +
  ";p1=" +
  p1 +
  ";p6=" +
  p6 +
  ";lv=" +
  leaves.length().to_string() +
  ";menu=" +
  m.menu.to_string()
}
