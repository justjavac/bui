// Month grid and Agenda views (port of Snap::month and Snap::agenda).

fn month_view(m : Model, area_id : Int, emit : @cmd.Emit[Msg]) -> @html.Html {
  let (_, _, mw, mh) = month_main_rect(m, area_id)
  let first = month_start(m.ui.day)
  let grid0 = first - weekday(first)
  let tz = zone_off(m.ui.tz)
  let occ = occurrences(m.data, grid0, grid0 + 42, tz, m.ui.search)
  let (_, cur_m, _) = civil(m.ui.day)
  let cw = mw / 7.0
  let ch = (mh - 28.0) / 6.0
  let drop_day = match m.ui.drag {
    Some(Chip(_, day)) => Some(day)
    _ => None
  }
  let primary_cal = first_area_with_editor(m.areas, "Calendar")
  let chip_tag = if area_id == primary_cal { "m" } else { "m" + area_id.to_string() }
  let id_pre = if area_id == primary_cal { "" } else { "a" + area_id.to_string() + "-" }

  let kids : Array[@html.Html] = []
  let head_cells : Array[@html.Html] = []
  let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
  for d in names {
    head_cells.push(@html.div(style=mh_style(cw), d))
  }
  kids.push(@html.div(style=month_row_style(mw, 28.0), head_cells))

  for r = 0; r < 6; r = r + 1 {
    let row_cells : Array[@html.Html] = []
    for c = 0; c < 7; c = c + 1 {
      let z = grid0 + r * 7 + c
      let (_, zm, zd) = civil(z)
      let out = zm != cur_m
      let is_drop = drop_day == Some(z)
      let is_sel = if is_drop { false } else { z == m.ui.day }
      let cell_kids : Array[@html.Html] = [
        @html.div(style=md_n_style(out, z == m.ui.today), zd.to_string()),
      ]
      let mine : Array[Occ] = []
      for o in occ {
        if div_euclid(o.start, DAY_MIN) == z {
          mine.push(o)
        }
      }
      for i = 0; i < mine.length() && i < 3; i = i + 1 {
        cell_kids.push(chip_view(m, mine[i], chip_tag, emit))
      }
      if mine.length() > 3 {
        cell_kids.push(@html.div(style=more_style(), "+" + (mine.length() - 3).to_string() + " more"))
      }
      let attrs = @html.Attrs::build()
        .on_mouseenter(fn(_ev) { emit(MdEnter(z)) })
        .on_click(fn(_ev) { emit(MdClick(z)) })
        .on_dblclick(fn(_ev) { emit(MdDblClick(z)) })
      row_cells.push(
        @html.div(
          id=id_pre + "md" + z.to_string(),
          style=md_style(cw, ch, is_sel, is_drop),
          attrs=attrs,
          cell_kids,
        ),
      )
    }
    kids.push(@html.div(style=month_row_style(mw, ch), row_cells))
  }
  @html.div(style=view_style(mw, mh), [
    @html.div(style=month_wrap_style(mw, mh), kids),
  ])
}

fn agenda_title_style() -> @style.Style {
  @style.Style::new().color(sc(0xececec)).font_size(12.0).shrink(0.0)
}

fn agenda_view(m : Model, area_id : Int, w : Double, h : Double, emit : @cmd.Emit[Msg]) -> @html.Html {
  let tz = zone_off(m.ui.tz)
  let from = m.ui.day - weekday(m.ui.day)
  let occ = occurrences(m.data, from, from + 21, tz, m.ui.search)
  let renders_agenda_ids : Array[Int] = []
  for a in m.areas {
    let shows = (a.editor == "Calendar" && m.ui.view == Agenda) || a.editor == "Agenda"
    if shows {
      renders_agenda_ids.push(a.id)
    }
  }
  let ag_id = if renders_agenda_ids.length() > 0 && renders_agenda_ids[0] == area_id {
    "agenda"
  } else {
    "agenda-" + area_id.to_string()
  }
  let list_kids : Array[@html.Html] = []
  let mut last_day = -2000000000
  for o in occ {
    let e = m.data.events[o.idx]
    let day = div_euclid(o.start, DAY_MIN)
    if day != last_day {
      let lbl = if day == m.ui.today { "Today · " + date_label(day) } else { date_label(day) }
      list_kids.push(@html.div(style=ag_day_style(), lbl))
      last_day = day
    }
    let id = e.id
    let when = if e.all_day { "all day" } else { clock(o.start) + " – " + clock(o.start + o.dur) }
    list_kids.push(
      @html.div(
        id="ag" + id.to_string() + "_" + o.k.to_string(),
        style=ag_style(m.ui.sel == Some(id)),
        on_click=emit(AgPick(id, day)),
        [
          @html.div(style=ag_dot_style(color_of(m.data, e)), [@html.nothing]),
          @html.span(style=ag_tm_style(), when),
          @html.span(style=agenda_title_style(), e.title),
          @html.span(style=ag_nt_style(), e.notes),
        ],
      ),
    )
  }
  if occ.is_empty() {
    let msg = if m.ui.search.is_empty() { "Nothing in these three weeks" } else { "Nothing matches the search" }
    list_kids.push(@html.div(style=empty_style(), msg))
  }
  @html.div(style=view_style(w, h), [
    @html.div(id=ag_id, style=agenda_style(w, h), list_kids),
  ])
}
