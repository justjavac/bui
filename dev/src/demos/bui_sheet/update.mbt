// TEA update, subscriptions and app constructor.


fn apply_num_value(m : Model, fid : String, v : Double) -> Model {
  if fid == "decimals" {
    let d = round_half_away(v).to_int().clamp(min=0, max=6)
    if d != sheet_fmt(cur_sheet(m), m.ui.cur.0, m.ui.cur.1).decimals {
      format_sel(m, "Decimals", fn(f) { { ..f, decimals: d } })
    } else {
      m
    }
  } else {
    let nw = v.clamp(min=28.0, max=600.0)
    let col = m.ui.cur.1
    if (nw - cur_sheet(m).widths[col]).abs() > 0.000001 {
      let m1 = apply_change(m, fn(b, si) { book_with_width(b, si, col, nw) })
      { ..m1, ui: { ..m1.ui, status: "Column " + col_name(col) + " is " + fixed_str(nw, 0) + " px" } }
    } else {
      m
    }
  }
}

fn commit_num_edit(m : Model) -> Model {
  if m.num_edit == "" {
    return m
  }
  let m1 = match literal_num(m.num_draft) {
    Some(v) => apply_num_value(m, m.num_edit, v)
    None => { ..m, ui: { ..m.ui, status: "Not a number" } }
  }
  { ..m1, num_edit: "", num_draft: "" }
}

fn handle_num_edit_key(m : Model, k : @common.Keyboard) -> Model {
  let (nd, e) = @demos.edit_text(m.num_draft, k, 24)
  match e {
    @demos.Edit::Submit => commit_num_edit({ ..m, num_draft: nd })
    @demos.Edit::Leave => { ..m, num_edit: "", num_draft: "" }
    @demos.Edit::Typed => { ..m, num_draft: nd }
    @demos.Edit::Ignored => m
  }
}

fn live_num_book(m : Model, fid : String, v : Double) -> Book {
  if fid == "decimals" {
    let d = round_half_away(v).to_int().clamp(min=0, max=6)
    let (a, b) = sel_of(m.ui)
    let mut sh = cur_sheet(m)
    for r = a.0; r <= b.0; r = r + 1 {
      for c = a.1; c <= b.1; c = c + 1 {
        sh = sheet_with_fmt_fn(sh, r, c, fn(f) { { ..f, decimals: d } })
      }
    }
    book_with_sheet(m.book, m.ui.sheet, sh)
  } else {
    let nw = v.clamp(min=28.0, max=600.0)
    book_with_width(m.book, m.ui.sheet, m.ui.cur.1, nw)
  }
}

fn with_cmd(m : Model) -> (Model, @cmd.Cmd) {
  (m, @cmd.none)
}

fn close_popups(m : Model) -> Model {
  if m.open_menu == "" && m.swatch_target == "" && m.ed_menu_area == 0 {
    m
  } else {
    { ..m, open_menu: "", swatch_target: "", ed_menu_area: 0, hover_w: "" }
  }
}

fn sel_name_str(m : Model) -> String {
  let (a, b) = sel_of(m.ui)
  if a == b { addr(a) } else { addr(a) + ":" + addr(b) }
}

fn active_sheet_wrap_rect(m : Model) -> Rect4 {
  let (areas, _) = layout_geom(m)
  let mut fallback : Rect4? = None
  for a in areas {
    if a.ed == EdSpreadsheet {
      let r = editor_regions(a.ed, a, m.ui.sidebar).main
      if a.id == m.active_area {
        return r
      }
      if fallback is None {
        fallback = Some(r)
      }
    }
  }
  fallback.unwrap_or(primary_sheet_wrap(m))
}

fn name_goto(m : Model, value : String) -> Model {
  let parts : Array[String] = []
  for sv in value.split(":") {
    parts.push(sv.to_owned())
  }
  if parts.length() > 0 {
    match parse_ref(parts[0]) {
      Some((r, c, _, _)) => {
        let mut m1 = select_cell(m, (r, c), false)
        if parts.length() > 1 {
          if parse_ref(parts[1]) is Some((r2, c2, _, _)) {
            m1 = { ..m1, ui: { ..m1.ui, cur: (r2.min(ROWS - 1), c2.min(COLS - 1)) } }
          }
        }
        { ..m1, ui: { ..m1.ui, status: "Went to " + value.to_upper() } }
      }
      None => m
    }
  } else {
    m
  }
}

fn focus_enter(m : Model, fid : String) -> Model {
  let m1 = { ..m, input_focus: fid }
  match fid {
    "name" => { ..m1, name_text: sel_name_str(m1) }
    "formula" =>
      {
        ..m1,
        fx_text: m1.ui.draft.unwrap_or(sheet_raw(cur_sheet(m1), m.ui.cur.0, m.ui.cur.1)),
      }
    _ => m1
  }
}

fn commit_input(m : Model, fid : String, s : String) -> Model {
  match fid {
    "name" => {
      let m1 = name_goto(m, s)
      { ..m1, input_focus: "", slot_gen: m.slot_gen + 1 }
    }
    "formula" => {
      let at = m.ui.cur
      let m1 = set_cell_raw_cur({ ..m, ui: { ..m.ui, draft: None } }, s)
      {
        ..m1,
        input_focus: "",
        slot_gen: m.slot_gen + 1,
        ui: { ..m1.ui, draft: None, status: addr(at) + " set" },
      }
    }
    _ => m
  }
}

fn handle_input_text(m : Model, fid : String, s : String) -> Model {
  match fid {
    "name" => { ..m, name_text: s }
    "formula" => { ..m, fx_text: s, ui: { ..m.ui, draft: Some(s) } }
    _ => m
  }
}

fn apply_sheet_rename(m : Model, raw : String) -> Model {
  let chars : Array[Char] = []
  for c in raw {
    if is_ascii_alnum(c) || c == '_' {
      chars.push(c)
    }
  }
  let name = String::from_array(chars)
  if name != "" && book_sheet_index(m.book, name) < 0 {
    let ns = apply_change(m, fn(b, si) {
      book_with_sheet(b, si, sheet_with_name(b.sheets[si], name))
    })
    { ..ns, ui: { ..ns.ui, status: "Renamed to " + name } }
  } else {
    { ..m, ui: { ..m.ui, status: "That name is taken or empty" } }
  }
}

fn commit_text_edit(m : Model) -> Model {
  match m.text_edit {
    "sheetname" =>
      { ..apply_sheet_rename(m, m.text_draft), text_edit: "", text_draft: "", text_orig: "" }
    "try" => {
      let s = m.text_draft
      let ns = if s.has_prefix("=") { s } else { "=" + s }
      let tr = try_res_for(m.book, m.ui.sheet, ns)
      { ..m, text_edit: "", text_draft: "", text_orig: "", try_res: tr, ui: { ..m.ui, try_src: ns } }
    }
    _ => { ..m, text_edit: "", text_draft: "", text_orig: "" }
  }
}

fn handle_text_edit_key(m : Model, k : @common.Keyboard) -> Model {
  let (nd, e) = @demos.edit_text(m.text_draft, k, 400)
  match e {
    @demos.Edit::Typed => {
      if m.text_edit == "try" {
        let tr = try_res_for(m.book, m.ui.sheet, nd)
        { ..m, text_draft: nd, try_res: tr, ui: { ..m.ui, try_src: nd } }
      } else {
        { ..m, text_draft: nd }
      }
    }
    @demos.Edit::Submit => commit_text_edit({ ..m, text_draft: nd })
    @demos.Edit::Leave => {
      if m.text_edit == "try" {
        let tr = try_res_for(m.book, m.ui.sheet, m.text_orig)
        {
          ..m, text_edit: "", text_draft: "", text_orig: "", try_res: tr,
          ui: { ..m.ui, try_src: m.text_orig },
        }
      } else {
        { ..m, text_edit: "", text_draft: "", text_orig: "" }
      }
    }
    @demos.Edit::Ignored => m
  }
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    KeyDownGrid(k) => {
      let sd = if k.key() == "Shift" || k.shift_key() { true } else { m.shift_down }
      let m0 = { ..m, shift_down: sd }
      if m.text_edit != "" {
        return with_cmd(handle_text_edit_key(m0, k))
      }
      if m.num_edit != "" {
        return with_cmd(handle_num_edit_key(m0, k))
      }
      if m.input_focus != "" {
        return with_cmd(m0)
      }
      if k.key() == "Escape" && m.ui.draft is None &&
        (m.open_menu != "" || m.swatch_target != "" || m.ed_menu_area != 0) {
        return with_cmd(close_popups(m0))
      }
      let (m1, _) = key_grid(m0, k)
      with_cmd(m1)
    }
    KeyUpShift(k) => with_cmd({ ..m, shift_down: k.shift_key() })
    MouseMoveRoot(mo) => {
      let p = mo.client_pos()
      let mx = p.x
      let my = p.y
      match m.ui.drag {
        Some(d) =>
          match d {
            DragSelect => {
              let wrap = active_sheet_wrap_rect(m)
              match cell_at_window(m, wrap, mx, my) {
                Some(at) =>
                  if m.ui.cur != at {
                    with_cmd({ ..m, ui: { ..m.ui, cur: at } })
                  } else {
                    with_cmd(m)
                  }
                None => with_cmd(m)
              }
            }
            DragFill(t) => {
              let wrap = active_sheet_wrap_rect(m)
              match cell_at_window(m, wrap, mx, my) {
                Some(at) =>
                  if t != at {
                    with_cmd({ ..m, ui: { ..m.ui, drag: Some(DragFill(at)) } })
                  } else {
                    with_cmd(m)
                  }
                None => with_cmd(m)
              }
            }
            DragResize(col, x0, w0) => {
              if col < 0 || col >= COLS {
                return with_cmd(m)
              }
              let nw = resize_col_width(w0, mx - x0)
              let book = book_with_width(m.book, m.ui.sheet, col, nw)
              with_cmd({ ..m, book, })
            }
            DragCWidth(x0, w0) => {
              let nw = (w0 + (mx - x0) / 160.0).clamp(min=0.1, max=1.0)
              with_cmd({ ..m, ui: { ..m.ui, chart: { ..m.ui.chart, width: nw } } })
            }
            DragSplit(grab) => {
              let pos = if grab.axis_v { mx } else { my }
              let origin = if grab.axis_v { grab.px } else { grab.py }
              let span = if grab.axis_v { grab.pw } else { grab.ph }
              if span > 1.0 {
                let factor = ((pos - origin) / span).clamp(min=0.15, max=0.85)
                with_cmd({ ..m, layout: set_split_factor(m.layout, grab.sid, factor) })
              } else {
                with_cmd(m)
              }
            }
            DragCorner(aid, x0, y0, _, _) =>
              with_cmd({ ..m, ui: { ..m.ui, drag: Some(DragCorner(aid, x0, y0, mx, my)) } })
            DragNumScrub(fid, x0, v0, was_moved) => {
              let dx = mx - x0
              let moved = was_moved || dx.abs() > 3.0
              let ui = { ..m.ui, drag: Some(DragNumScrub(fid, x0, v0, moved)) }
              if moved {
                let v = if fid == "decimals" {
                  (v0 + dx / 8.0).clamp(min=0.0, max=6.0)
                } else {
                  (v0 + dx).clamp(min=28.0, max=600.0)
                }
                with_cmd({ ..m, ui, book: live_num_book(m, fid, v) })
              } else {
                with_cmd({ ..m, ui, })
              }
            }
          }
        None => with_cmd(m)
      }
    }
    MouseUpRoot => {
      match m.ui.drag {
        Some(DragCorner(aid, x0, y0, mx, my)) => {
          let m1 : Model = { ..m, ui: { ..m.ui, drag: None } }
          if (mx - x0).abs() > 18.0 || (my - y0).abs() > 18.0 {
            if find_leaf_ed(m1.layout, aid) is Some(_) {
              let axis_v = (mx - x0).abs() > (my - y0).abs()
              let (lay, nsid, narea) = split_area_leaf(m1.layout, aid, m1.next_sid, m1.next_area, axis_v)
              return with_cmd({
                ..m1, layout: lay, next_sid: nsid, next_area: narea, maximized: 0,
              })
            }
          }
          with_cmd(m1)
        }
        Some(DragNumScrub(fid, _, v0, moved)) => {
          let m1 : Model = { ..m, ui: { ..m.ui, drag: None } }
          if !moved {
            with_cmd({
              ..m1,
              num_edit: fid,
              num_draft: "",
            })
          } else {
            let final_v = if fid == "decimals" {
              sheet_fmt(cur_sheet(m1), m1.ui.cur.0, m1.ui.cur.1).decimals.to_double()
            } else {
              cur_sheet(m1).widths[m1.ui.cur.1]
            }
            // restore pre-drag value then apply once for a single undo entry
            let base_book = if fid == "decimals" {
              let (a, b) = sel_of(m1.ui)
              let mut sh = cur_sheet(m1)
              for r = a.0; r <= b.0; r = r + 1 {
                for c = a.1; c <= b.1; c = c + 1 {
                  sh = sheet_with_fmt_fn(sh, r, c, fn(f) { { ..f, decimals: v0.to_int() } })
                }
              }
              book_with_sheet(m1.book, m1.ui.sheet, sh)
            } else {
              book_with_width(m1.book, m1.ui.sheet, m1.ui.cur.1, v0)
            }
            let mb : Model = { ..m1, book: base_book }
            with_cmd(apply_num_value(mb, fid, final_v))
          }
        }
        _ => with_cmd(release_drag(m))
      }
    }
    ResizeView(w, h) => with_cmd({ ..m, win_w: w, win_h: h })
    AreaHover(id) =>
      if m.hover_area == id { with_cmd(m) } else { with_cmd({ ..m, hover_area: id }) }
    AreaActive(id) =>
      if m.active_area == id { with_cmd(m) } else { with_cmd({ ..m, active_area: id }) }
    CellPress(r, c) => {
      let m0 = if m.num_edit != "" { commit_num_edit(m) } else { m }
      let m1 = if m0.text_edit != "" { commit_text_edit(m0) } else { m0 }
      with_cmd(press_cell(m1, (r, c), m1.shift_down))
    }
    CellDblClick(r, c) => {
      let m1 = select_cell(m, (r, c), false)
      let raw = sheet_raw(cur_sheet(m1), r, c)
      with_cmd({ ..m1, ui: { ..m1.ui, draft: Some(raw) } })
    }
    ColHeadPress(c) => {
      let m1 = commit_draft(m)
      let anchor = if m.shift_down { m1.ui.anchor } else { (0, c) }
      with_cmd({ ..m1, ui: { ..m1.ui, anchor, cur: (ROWS - 1, c) } })
    }
    RowHeadPress(r) => {
      let m1 = commit_draft(m)
      let anchor = if m.shift_down { m1.ui.anchor } else { (r, 0) }
      with_cmd({ ..m1, ui: { ..m1.ui, anchor, cur: (r, COLS - 1) } })
    }
    CornerPress => {
      let m1 = commit_draft(m)
      with_cmd({ ..m1, ui: { ..m1.ui, anchor: (0, 0), cur: (ROWS - 1, COLS - 1) } })
    }
    GripPressAt(col, x0) => {
      if col < 0 || col >= COLS {
        return with_cmd(m)
      }
      let w0 = cur_sheet(m).widths[col]
      with_cmd({ ..m, ui: { ..m.ui, drag: Some(DragResize(col, x0, w0)) } })
    }
    GripHoverChange(c) =>
      if m.hover_grip == c { with_cmd(m) } else { with_cmd({ ..m, hover_grip: c }) }
    FillPress => with_cmd({ ..m, ui: { ..m.ui, drag: Some(DragFill(m.ui.cur)) } })
    WrapWheel(dy) => {
      let lines = if dy.abs() >= 40.0 {
        (0.0 - dy / 40.0).round().to_int()
      } else {
        (0.0 - dy).round().to_int()
      }
      let mut ui = m.ui
      if m.shift_down {
        let l = (ui.left + (if lines > 0 { 1 } else if lines < 0 { -1 } else { 0 })).clamp(min=0, max=COLS - 1)
        ui = { ..ui, left: l }
      } else {
        let t = (ui.top + lines).clamp(min=0, max=ROWS - 10)
        ui = { ..ui, top: t }
      }
      if ui == m.ui { with_cmd(m) } else { with_cmd({ ..m, ui, }) }
    }
    DropdownToggle(key, menu_y) => {
      if m.open_menu == key {
        with_cmd({ ..m, open_menu: "" })
      } else {
        let mw = dropdown_width_for(key)
        let mx = (m.down_x - 14.0).clamp(min=0.0, max=(m.win_w - mw).max(0.0))
        with_cmd({
          ..m, open_menu: key, menu_x: mx, menu_y,
          swatch_target: "", ed_menu_area: 0,
        })
      }
    }
    MenuOptionPick(key, idx) => {
      let m1 = match key {
        "align" => {
          let al = align_at(idx.min(3))
          format_sel(m, "Aligned", fn(f) { { ..f, align: al } })
        }
        "numfmt" => {
          let nf = num_fmt_at(idx.min(3))
          format_sel(m, "Number format", fn(f) { { ..f, num: nf } })
        }
        _ => {
          let k2 = idx.clamp(min=0, max=3)
          { ..m, ui: { ..m.ui, chart: { ..m.ui.chart, kind: k2 } } }
        }
      }
      with_cmd({ ..m1, open_menu: "", hover_w: "" })
    }
    RecordDown(x, y) => with_cmd({ ..m, down_x: x, down_y: y })
    HoverWMsg(id) =>
      if m.hover_w == id { with_cmd(m) } else { with_cmd({ ..m, hover_w: id }) }
    LeaveWMsg(id) =>
      if m.hover_w == id { with_cmd({ ..m, hover_w: "" }) } else { with_cmd(m) }
    ClosePopups => with_cmd(close_popups(m))
    UndoAction => with_cmd(undo_model(m))
    RedoAction => with_cmd(redo_model(m))
    BoldAction => {
      let on = !sheet_fmt(cur_sheet(m), m.ui.cur.0, m.ui.cur.1).bold
      with_cmd(format_sel(m, if on { "Bold" } else { "Not bold" }, fn(f) { { ..f, bold: on } }))
    }
    PlainAction => with_cmd(format_sel(m, "Plain", fn(_f) { default_fmt() }))
    SortAction(desc) => with_cmd(sort_sel(m, desc))
    ChartSelectionAction => {
      let (a, b) = sel_of(m.ui)
      let chart = { ..m.ui.chart, sheet: m.ui.sheet, a, b }
      with_cmd({ ..m, ui: { ..m.ui, chart, status: "Charting " + addr(a) + ":" + addr(b) } })
    }
    SidebarToggleAction => {
      let sb = !m.ui.sidebar
      let ifoc = if sb || m.input_focus != "sheetname" { m.input_focus } else { "" }
      with_cmd({ ..m, input_focus: ifoc, ui: { ..m.ui, sidebar: sb } })
    }
    AddSheetAction => with_cmd({ ..add_sheet_model(m), input_focus: "" })
    GoSheetAction(i) => with_cmd(go_sheet_model(m, i))
    SwatchOpenAction(target, menu_y) => {
      if m.swatch_target == target {
        with_cmd({ ..m, swatch_target: "" })
      } else {
        with_cmd({
          ..m, swatch_target: target, menu_x: m.down_x - 20.0, menu_y,
          open_menu: "", ed_menu_area: 0,
        })
      }
    }
    SwatchColorPick(col_hex) => {
      let target = m.swatch_target
      let c_opt = if col_hex < 0 { None } else { Some(col_hex) }
      let m1 = match target {
        "fill" => format_sel(m, "Fill", fn(f) { { ..f, fill: c_opt } })
        "ink" => format_sel(m, "Text color", fn(f) { { ..f, color: c_opt } })
        _ => {
          if col_hex >= 0 {
            let k_opt = match target {
              "ccol0" => Some(0)
              "ccol1" => Some(1)
              "ccol2" => Some(2)
              _ => None
            }
            if k_opt is Some(_) {
              let k = k_opt.unwrap_or(0)
              let cols = m.ui.chart.colors.copy()
              cols[k] = col_hex
              { ..m, ui: { ..m.ui, chart: { ..m.ui.chart, colors: cols } } }
            } else {
              m
            }
          } else {
            m
          }
        }
      }
      with_cmd({ ..m1, swatch_target: "", hover_w: "" })
    }
    ChartWidthDown(x0) =>
      with_cmd({ ..m, ui: { ..m.ui, drag: Some(DragCWidth(x0, m.ui.chart.width)) } })
    ChartWidthWheel(dy) => {
      let delta = if dy < 0.0 { 0.05 } else if dy > 0.0 { -0.05 } else { 0.0 }
      let nw = (m.ui.chart.width + delta).clamp(min=0.1, max=1.0)
      with_cmd({ ..m, ui: { ..m.ui, chart: { ..m.ui.chart, width: nw } } })
    }
    EditorMenuShow(area_id, x, y) =>
      with_cmd({
        ..m, ed_menu_area: area_id, menu_x: x, menu_y: y,
        open_menu: "", swatch_target: "", active_area: area_id,
      })
    EditorMenuChoose(ed) => {
      let lay = set_area_editor(m.layout, m.ed_menu_area, ed)
      with_cmd({
        ..m, layout: lay, ed_menu_area: 0, input_focus: "", hover_w: "",
      })
    }
    DividerGrab(geom) => {
      let grab : SplitGrab = {
        sid: geom.sid, axis_v: geom.axis_v,
        px: geom.px, py: geom.py, pw: geom.pw, ph: geom.ph,
      }
      with_cmd({ ..m, ui: { ..m.ui, drag: Some(DragSplit(grab)) } })
    }
    CornerGrabAt(aid, x0, y0) =>
      with_cmd({ ..m, ui: { ..m.ui, drag: Some(DragCorner(aid, x0, y0, x0, y0)) } })
    InputFocusMsg(fid) => with_cmd(focus_enter(m, fid))
    InputBlurMsg(fid) => {
      if m.input_focus != fid {
        with_cmd(m)
      } else {
        let m1 = { ..m, input_focus: "" }
        if fid == "formula" {
          with_cmd({ ..m1, ui: { ..m1.ui, draft: None } })
        } else {
          with_cmd(m1)
        }
      }
    }
    InputTextMsg(fid, s) => with_cmd(handle_input_text(m, fid, s))
    InputCommitMsg(fid, s) => with_cmd(commit_input(m, fid, s))
    InputEscMsg(fid) => {
      let m1 = { ..m, input_focus: "", slot_gen: m.slot_gen + 1 }
      if fid == "formula" {
        with_cmd({ ..m1, fx_text: "", ui: { ..m1.ui, draft: None } })
      } else {
        with_cmd(m1)
      }
    }
    HelpToggle(i) => {
      if i >= 0 && i < m.help_open.length() {
        let arr = m.help_open.copy()
        arr[i] = !arr[i]
        with_cmd({ ..m, help_open: arr, help_sel: i })
      } else {
        with_cmd(m)
      }
    }
    HelpTryLoad(src) => {
      let tr = try_res_for(m.book, m.ui.sheet, src)
      with_cmd({ ..m, try_res: tr, ui: { ..m.ui, try_src: src } })
    }
    SidebarPanelToggle(i) => {
      if i >= 0 && i < m.side_open.length() {
        let arr = m.side_open.copy()
        arr[i] = !arr[i]
        with_cmd({ ..m, side_open: arr })
      } else {
        with_cmd(m)
      }
    }
    NumScrubDown(fid, x0) => {
      let m0 = if m.num_edit != "" { commit_num_edit(m) } else { m }
      let v0 = if fid == "decimals" {
        sheet_fmt(cur_sheet(m0), m0.ui.cur.0, m0.ui.cur.1).decimals.to_double()
      } else {
        cur_sheet(m0).widths[m0.ui.cur.1]
      }
      with_cmd({ ..m0, ui: { ..m0.ui, drag: Some(DragNumScrub(fid, x0, v0, false)) } })
    }
    NumWheel(fid, dy) => {
      if dy == 0.0 {
        with_cmd(m)
      } else if fid == "decimals" {
        let cur_d = sheet_fmt(cur_sheet(m), m.ui.cur.0, m.ui.cur.1).decimals.to_double()
        let d = (cur_d + (if dy < 0.0 { 1.0 } else { -1.0 })).clamp(min=0.0, max=6.0)
        with_cmd(apply_num_value(m, fid, d))
      } else {
        let w = cur_sheet(m).widths[m.ui.cur.1]
        let nw = (w + (if dy < 0.0 { 8.0 } else { -8.0 })).clamp(min=28.0, max=600.0)
        with_cmd(apply_num_value(m, fid, nw))
      }
    }
    TextFieldDown(fid) => {
      let m0 = if m.num_edit != "" { commit_num_edit(m) } else { m }
      let m1 = if m0.text_edit != "" { commit_text_edit(m0) } else { m0 }
      let cur_txt = if fid == "try" {
        m1.ui.try_src
      } else {
        cur_sheet(m1).name
      }
      with_cmd({
        ..m1, text_edit: fid, text_draft: cur_txt, text_orig: cur_txt, input_focus: "",
      })
    }
  }
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_key_up(@cmd.Emit(fn(k : @common.Keyboard) { emit(KeyUpShift(k)) })),
    @sub.on_resize(@cmd.Emit(fn(v : @common.Viewport) { emit(ResizeView(v.width, v.height)) })),
  ])
}

fn demo_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: sc(0x161616), fg: sc(0xdedede), font_size: 12.0 }
}

fn bui_sheet_app(w : Double, h : Double) -> @ui.App {
  @ui.elmish(
    model=init_model(w, h),
    view=fn(m, emit) { view(m, emit) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}
