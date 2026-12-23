// Root view: Blender screen of areas from the `Split` tree, regions and dividers.

fn place_abs(x : Double, y : Double, w : Double, h : Double) -> @style.Style {
  @style.Style::new().absolute().left(x).top(y).width(w).height(h).border_box()
}

fn region_div(
  kind : String,
  r : (Double, Double, Double, Double),
  child : @ui.Html,
) -> @ui.Html {
  let (x, y, w, h) = r
  @html.div(
    style=bui_region_style(kind)
      .merge(place_abs(x, y, w, h))
      .overflow(@style.Overflow::Visible),
    [child],
  )
}

fn editor_popups(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
  area_w : Double,
) -> Array[@ui.Html] {
  let icon_key = hid(ns, "icon" + slot.to_string())
  let dd : @ui.Html = if m.open_dd == Some(icon_key) {
    let icons = icon_specs()
    let p = m.open[slot]
    let cur_icon = m.space.pages[p].icon
    let rows : Array[PopupRow] = []
    for i = 0; i < icons.length(); i = i + 1 {
      rows.push({
        id: hid(ns, "iconopt" + slot.to_string() + "_" + i.to_string()),
        label: icons[i].0 + " " + icons[i].1,
        text2: "",
        cmd: emit(MIconSet(slot, i)),
      })
    }
    dropdown_popup(
      icon_key + "-dd",
      area_w - 180.0,
      62.0,
      166.0,
      rows,
      m.hover_w,
      cur_icon,
      fn(s : String) { emit(MHoverW(s)) },
      fn(_s : String) { emit(MHoverW("")) },
    )
  } else {
    @html.nothing
  }
  let cover_key = hid(ns, "cover" + slot.to_string())
  let cpal : @ui.Html = if m.swatch_pop == Some(cover_key) {
    swatch_palette(
      hid(ns, "pal-cover" + slot.to_string()),
      area_w - 180.0,
      96.0,
      fn(c : Int) { emit(MCoverSet(slot, c)) },
    )
  } else {
    @html.nothing
  }
  let mut tpal : @ui.Html = @html.nothing
  if slot >= 0 && slot < m.open.length() {
    match sp_db(m.space, m.open[slot]) {
      Some(db) => {
        for k = 0; k < db.tags.length(); k = k + 1 {
          let tc_key = hid(ns, "tc" + slot.to_string() + "_" + k.to_string())
          if m.swatch_pop == Some(tc_key) {
            let kk = k
            tpal = swatch_palette(
              hid(ns, "pal-tc" + slot.to_string() + "_" + kk.to_string()),
              area_w - 180.0,
              196.0,
              fn(c : Int) { emit(MTagColorSet(slot, kk, c)) },
            )
          }
        }
      }
      None => ()
    }
  }
  [dd, cpal, tpal]
}

fn area_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  lr : LeafRect,
) -> @ui.Html {
  let info = lr.info
  let ns = info.ns
  let rects = area_region_rects(0.0, 0.0, lr.w, lr.h, info.ed, m.props)
  let header_child : @ui.Html = match info.ed {
    EdPages => searchbar_view(m, emit, ns, lr.w)
    EdPage(slot) => page_header(m, emit, ns, slot)
  }
  let header_r = region_div("header", rects.header, header_child)
  let footer_r : @ui.Html = match rects.footer {
    Some(fr) =>
      match info.ed {
        EdPage(slot) =>
          region_div("footer", fr, page_footer(m, emit, ns, slot, lr.w))
        EdPages => @html.nothing
      }
    None => @html.nothing
  }
  let sidebar_r : @ui.Html = match rects.sidebar {
    Some(sr) =>
      match info.ed {
        EdPage(slot) => region_div("sidebar", sr, props_view(m, emit, ns, slot))
        EdPages => @html.nothing
      }
    None => @html.nothing
  }
  let (mx, my, mw, mh) = rects.main
  let main_bg = match info.ed {
    EdPages => 0x303030
    EdPage(_) => 0x262626
  }
  let main_content : @ui.Html = match info.ed {
    EdPages => tree_view(m, emit, ns)
    EdPage(slot) => page_view(m, emit, ns, slot, mw)
  }
  let main_r = @html.div(
    style=place_abs(mx, my, mw, mh).bg(sc(main_bg)),
    [main_content],
  )
  let pops = match info.ed {
    EdPage(slot) => editor_popups(m, emit, ns, slot, lr.w)
    EdPages => [@html.nothing, @html.nothing, @html.nothing]
  }
  let attrs = @html.Attrs::build().on_mouse(
    "mousedown",
    @cmd.Emit(fn(_mm : @common.Mouse) { emit(MLeafActive(info.uid)) }),
  )
  @html.div(
    style=place_abs(lr.x, lr.y, lr.w, lr.h)
      .bg(sc(0x303030))
      .overflow(@style.Overflow::Hidden),
    attrs=attrs,
    [header_r, footer_r, sidebar_r, main_r, pops[0], pops[1], pops[2]],
  )
}

fn divider_views(
  d : DivRect,
  emit : @cmd.Emit[Msg],
) -> Array[@ui.Html] {
  let strip = @html.div(
    style=place_abs(d.x, d.y, d.w, d.h).bg(sc(0x161616)).z_index(20),
    [@html.nothing],
  )
  let hit_style = if d.vertical {
    place_abs(d.x - 2.0, d.y, 6.0, d.h).z_index(35)
  } else {
    place_abs(d.x, d.y - 2.0, d.w, 6.0).z_index(35)
  }
  let px = d.px
  let py = d.py
  let pw = d.pw
  let ph = d.ph
  let vertical = d.vertical
  let bid = d.bid
  let attrs = @html.Attrs::build()
    .set_bool("pointer_capture", true)
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(_mm : @common.Mouse) { emit(MSplitDown(bid)) }),
    )
    .on_mouse(
      "mousemove",
      @cmd.Emit(fn(mm : @common.Mouse) {
        let x = mm.client_pos().x
        let y = mm.client_pos().y
        let f = if vertical { (x - px) / pw } else { (y - py) / ph }
        emit(MSplitMove(bid, f))
      }),
    )
  let zone = @html.div(
    id="div-sep-" + bid.to_string(),
    style=hit_style,
    attrs=attrs,
    [@html.nothing],
  )
  [strip, zone]
}

fn view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let max_s = match m.maximized {
    Some(u) => u.to_string()
    None => "-"
  }
  let root_attrs = @html.Attrs::build()
    .tabindex(0)
    .set_str("data-probe", model_probe(m))
    .set_str("data-open0", m.open[0].to_string())
    .set_str("data-open1", m.open[1].to_string())
    .set_str("data-props", if m.props { "1" } else { "0" })
    .set_str("data-max", max_s)
    .on_mouse(
      "mousedown",
      @cmd.Emit(fn(_mm : @common.Mouse) { emit(MRootDown) }),
    )
    .on_mouse(
      "mousemove",
      @cmd.Emit(fn(mm : @common.Mouse) {
        emit(MRootMove(mm.client_pos().x, mm.client_pos().y))
      }),
    )
    .on_mouse(
      "mouseup",
      @cmd.Emit(fn(_mm : @common.Mouse) { emit(MRootUp) }),
    )
  let kids : Array[@ui.Html] = []
  let (leaves, divs) = layout_split(m.split, 0.0, 0.0, m.vp_w, m.vp_h)
  match m.maximized {
    Some(uid) => {
      let found = find_leaf(m.split, uid)
      match found {
        Some(info) =>
          kids.push(
            area_view(
              m,
              emit,
              { info, x: 0.0, y: 0.0, w: m.vp_w, h: m.vp_h },
            ),
          )
        None => for lr in leaves { kids.push(area_view(m, emit, lr)) }
      }
    }
    None => {
      for lr in leaves {
        kids.push(area_view(m, emit, lr))
      }
      for d in divs {
        let dv = divider_views(d, emit)
        kids.push(dv[0])
        kids.push(dv[1])
      }
    }
  }
  let st = screen_style(m.vp_w, m.vp_h).merge(body_root_style())
  @html.div(id="root", style=st, attrs=root_attrs, kids)
}
