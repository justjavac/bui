// Storyboard: exact port of upstream storyboard (L1233-1308), all 20 frame names.
// SystemTime replaced by fixed WALL_MIN (2026-06-15 09:00 UTC, Monday).

fn story(s : @demos.Story) -> Unit {
  s.play("00-week", [0, 300])
  let _ = s.hover_at(5.0, 5.0)
  // Scroll the week body to the working day: upstream BK_wheel(delta=-10) scrolls
  // content down by delta*2*bk_unit() = -10 * 40 = -400 -> scroll offset +400 px.
  // Our wheel dy is added to the scroll offset (positive = content moves up).
  let (bx0, by0, _, _) = s.bounds("wbody")
  let bx = bx0 + 300.0
  let by = by0 + 200.0
  let _ = s.wheel(bx, by, 0.0, 400.0)
  s.play("01-scrolled", [0])

  // Fixed today (2026-06-15, Monday) -> Monday of this week in day indices.
  let today = WALL_MIN / DAY_MIN
  let app_days = today - weekday(today)

  // Drag on empty Thursday time to make an event.
  let (cx0, cy0, cw, _ch) = s.bounds("wcol" + (app_days + 3).to_string())
  let x = cx0 + cw / 2.0
  let y0 = cy0 + 13.0 * HOUR_H + 4.0
  s.drag(x, y0, x, y0 + 1.5 * HOUR_H)
  s.play("02-created", [0, 300])

  // Rename it in the sidebar.
  let _ = s.click("etitle")
  s.tick(100)
  let _ = s.ctrl("a", false)
  s.type_text("Shot 14 review")
  let _ = s.key("Return")
  let _ = s.hover("wbody")
  s.play("03-renamed", [0])

  // Move the climbing session on Tuesday to Wednesday evening.
  let (ex0, ey0, ew, _) = s.bounds("wev11_0")
  let ex = ex0 + ew / 2.0
  let ey = ey0 + 10.0
  s.drag(ex, ey, ex + cw, ey + HOUR_H)
  s.play("04-moved", [0, 200])

  // Resize the lunch by its bottom edge.
  let (gx0, gy0, gw, gh) = s.bounds("wgrip8_0")
  let gx = gx0 + gw / 2.0
  let gy = gy0 + gh / 2.0
  s.drag(gx, gy, gx, gy + HOUR_H)
  s.play("05-resized", [0])

  // The month: drag the offsite chip to the next Monday.
  let _ = s.key("m")
  s.play("06-month", [0, 200])
  let chip = "mchip18_0"
  match s.session().bounds(chip) {
    Some(c) => {
      let (tx, ty, tw, th) = s.bounds("md" + (app_days + 7).to_string())
      s.drag(c.0 + 10.0, c.1 + 6.0, tx + tw / 2.0, ty + th / 2.0)
    }
    None => ()
  }
  s.play("07-chip-moved", [0, 200])

  // The agenda, searched.
  let _ = s.key("a")
  let _ = s.click("search")
  s.tick(100)
  s.type_text("farm")
  let _ = s.key("Return")
  let _ = s.hover("agenda")
  s.play("08-agenda-search", [0])
  let _ = s.click("search")
  s.tick(100)
  let _ = s.ctrl("a", false)
  let _ = s.key("BackSpace")
  let _ = s.key("Return")
  let _ = s.hover("agenda")

  // A calendar hidden, then shown again; day view, previous week, today, undo.
  let _ = s.key("w")
  let _ = s.click("cal1")
  s.play("09-personal-hidden", [0, 200])
  let _ = s.click("cal1")
  let _ = s.key("d")
  s.play("10-day", [0])
  let _ = s.key("w")
  let _ = s.key("Left")
  s.play("11-last-week", [0])
  let _ = s.key("t")
  let _ = s.ctrl("z", false)
  s.play("12-undo", [0, 200])
}
