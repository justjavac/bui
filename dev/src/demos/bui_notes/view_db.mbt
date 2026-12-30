// Database page body: Table of Blender widgets and Board of draggable cards.

fn db_view(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
  db : Db,
  pane_w : Double,
) -> @ui.Html {
  let bar_kids : Array[@ui.Html] = []
  let vt_id = hid(ns, "view" + slot.to_string() + "_0")
  let vb_id = hid(ns, "view" + slot.to_string() + "_1")
  bar_kids.push(tog_view(vt_id, "Table", db.view == VTable, emit(MDbViewSet(slot, VTable))))
  bar_kids.push(tog_view(vb_id, "Board", db.view == VBoard, emit(MDbViewSet(slot, VBoard))))
  bar_kids.push(
    @html.div(style=@style.Style::new().width(10.0).shrink(0.0), [@html.nothing]),
  )
  let fa_id = hid(ns, "f" + slot.to_string() + "_0")
  bar_kids.push(tog_view(fa_id, "All", db.filter is None, emit(MDbFilterSet(slot, None))))
  let sts = all_statuses()
  for k = 0; k < sts.length(); k = k + 1 {
    let st = sts[k]
    let fid = hid(ns, "f" + slot.to_string() + "_" + (k + 1).to_string())
    bar_kids.push(
      tog_view(fid, status_name(st), db.filter == Some(st), emit(MDbFilterSet(slot, Some(st)))),
    )
  }
  bar_kids.push(@html.div(style=spacer_style(), [@html.nothing]))
  let new_id = hid(ns, "new" + slot.to_string())
  bar_kids.push(
    bl_button(
      new_id,
      "+ Task",
      wd_box_style(62.0, 20.0),
      btn_ws(m, new_id),
      emit(MDbNewTask(slot)),
      on_enter=emit(MHoverW(new_id)),
      on_leave=emit(MHoverW("")),
    ),
  )
  let bar = @html.div(style=dbbar_style(), bar_kids)
  let order = db_order(db)
  let hours = estimate_sum(db.tasks, order)
  let body = match db.view {
    VTable => db_table(m, emit, ns, slot, db, order, pane_w)
    VBoard => db_board(m, emit, ns, slot, db)
  }
  @html.div([
    bar,
    body,
    @html.div(
      style=sum_style(),
      order.length().to_string() +
      " of " +
      db.tasks.length().to_string() +
      " tasks · " +
      fmt_num1(hours) +
      " h estimated",
    ),
  ])
}

fn db_table(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
  db : Db,
  order : Array[Int],
  pane_w : Double,
) -> @ui.Html {
  let inner_w = sheet_inner_w(pane_w)
  let st_w = 84.0
  let est_w = 64.0
  let tg_w = 104.0
  let nm_w = (inner_w - st_w - est_w - tg_w).max(60.0)
  let head = fn(s : DbSort, label : String, w : Double) -> @ui.Html {
    let on = db.sort == s
    let txt = if on { label + " ↓" } else { label }
    @html.div(
      id=hid(ns, "sort" + slot.to_string() + "_" + sort_index(s).to_string()),
      style=db_th_style(on, w),
      on_click=emit(MDbSortClick(slot, s)),
      txt,
    )
  }
  let head_row = @html.div(style=db_row_style(), [
    head(SName, "Name", nm_w),
    head(SStatus, "Status", st_w),
    head(SEstimate, "Hours", est_w),
    @html.div(style=db_th_style(false, tg_w), "Tag"),
    @html.nothing,
  ])
  let rows : Array[@ui.Html] = [head_row]
  let mut active_pop : @ui.Html = @html.nothing
  for row_i = 0; row_i < order.length(); row_i = row_i + 1 {
    let k = order[row_i]
    let task = db.tasks[k]
    let tag_idx = task.tag.clamp(min=0, max=db.tags.length() - 1)
    let tag = db.tags[tag_idx]
    let name_id = hid(ns, "name" + slot.to_string() + "_" + k.to_string())
    let st_id = hid(ns, "st" + slot.to_string() + "_" + k.to_string())
    let est_id = hid(ns, "est" + slot.to_string() + "_" + k.to_string())
    let tag_id = hid(ns, "tag" + slot.to_string() + "_" + k.to_string())
    let name_td = @html.div(style=db_td_style(nm_w), [
      @html.input(
        input_type=@html.InputType::Text,
        id=name_id,
        value=task.name,
        on_input=@cmd.Emit(fn(s : String) { emit(MDbNameInput(slot, k, s)) }),
        on_change=@cmd.Emit(fn(_s : String) { emit(MDbNameCommit) }),
        style=native_text_style((nm_w - 8.0).max(20.0), 23.0, 12.0),
        attrs=@html.Attrs::build()
          .on_focus(fn(_e) { emit(MFocusInput(name_id)) })
          .on_blur(fn(_e) { emit(MBlurInput(name_id)) }),
      ),
    ])
    let st_td = @html.div(style=db_td_style(st_w), [
      bl_menu_btn(
        st_id,
        status_name(task.status),
        (st_w - 8.0).max(20.0),
        20.0,
        btn_ws(m, st_id),
        emit(MDdToggle(st_id)),
        on_enter=emit(MHoverW(st_id)),
        on_leave=emit(MHoverW("")),
      ),
    ])
    let est_attrs = @html.Attrs::build()
      .set_bool("pointer_capture", true)
      .on_mouse(
        "mousedown",
        @cmd.Emit(fn(mm : @common.Mouse) {
          emit(MEstimateScrubDown(slot, k, mm.client_pos().x))
        }),
      )
      .on_mouseenter(fn(_e) { emit(MHoverW(est_id)) })
      .on_mouseleave(fn(_e) { emit(MHoverW("")) })
      .on_wheel(fn(ev) {
        match ev {
          @html.ScrollData(s) =>
            emit(MEstimateSet(slot, k, task.estimate - s.offset_pos().y / 240.0))
          _ => @cmd.none
        }
      })
    let est_td = @html.div(style=db_td_style(est_w), [
      bl_number(
        est_id,
        fmt_num1(task.estimate),
        (est_w - 8.0).max(20.0),
        20.0,
        btn_ws(m, est_id),
        est_attrs,
      ),
    ])
    let tg_td = @html.div(style=db_td_style(tg_w), [
      @html.div(style=tagcell_style(), [
        @html.div(
          id=hid(ns, "tdot" + slot.to_string() + "_" + k.to_string()),
          style=dot_style(tag.color),
          [@html.nothing],
        ),
        bl_menu_btn(
          tag_id,
          tag.name,
          (tg_w - 22.0).max(20.0),
          20.0,
          btn_ws(m, tag_id),
          emit(MDdToggle(tag_id)),
          on_enter=emit(MHoverW(tag_id)),
          on_leave=emit(MHoverW("")),
        ),
      ]),
    ])
    let row_top = (row_i + 1).to_double() * 32.0
    if m.open_dd == Some(st_id) {
      let prows : Array[PopupRow] = []
      for si = 0; si < sts_len(); si = si + 1 {
        let st = status_from_index(si)
        prows.push({
          id: hid(
            ns,
            "stopt" + slot.to_string() + "_" + k.to_string() + "_" + si.to_string(),
          ),
          label: status_name(st),
          text2: "",
          cmd: emit(MDbStatusSet(slot, k, si)),
        })
      }
      active_pop = dropdown_popup(
        st_id + "-dd",
        nm_w,
        row_top + 29.0,
        st_w + 8.0,
        prows,
        m.hover_w,
        status_index(task.status),
        fn(s : String) { emit(MHoverW(s)) },
        fn(_s : String) { emit(MHoverW("")) },
      )
    } else if m.open_dd == Some(tag_id) {
      let prows : Array[PopupRow] = []
      for gi = 0; gi < db.tags.length(); gi = gi + 1 {
        let g = db.tags[gi]
        prows.push({
          id: hid(
            ns,
            "tagopt" + slot.to_string() + "_" + k.to_string() + "_" + gi.to_string(),
          ),
          label: g.name,
          text2: hex_str_i(g.color),
          cmd: emit(MDbTagSet(slot, k, gi)),
        })
      }
      active_pop = dropdown_popup(
        tag_id + "-dd",
        nm_w + st_w + est_w - 12.0,
        row_top + 29.0,
        tg_w + 8.0,
        prows,
        m.hover_w,
        tag_idx,
        fn(s : String) { emit(MHoverW(s)) },
        fn(_s : String) { emit(MHoverW("")) },
      )
    }
    rows.push(
      @html.div(style=db_row_style(), [name_td, st_td, est_td, tg_td]),
    )
  }
  rows.push(active_pop)
  @html.div(style=db_table_style(), rows)
}

fn sts_len() -> Int {
  all_statuses().length()
}

fn db_board(
  m : Model,
  emit : @cmd.Emit[Msg],
  ns : String,
  slot : Int,
  db : Db,
) -> @ui.Html {
  let mut dragged : Int? = None
  let mut over : Status? = None
  match m.drag {
    Some(DragCard(s, task, _, true, ov)) =>
      if s == slot {
        dragged = Some(task)
        over = ov
      }
    _ => ()
  }
  let order = db_order(db)
  let sts = all_statuses()
  let cols : Array[@ui.Html] = []
  for k = 0; k < sts.length(); k = k + 1 {
    let status = sts[k]
    let cards : Array[Int] = order.filter(fn(t : Int) { db.tasks[t].status == status })
    let hours = estimate_sum(db.tasks, cards)
    let head = @html.div(style=col_head_style(), [
      @html.div(style=chip_style(status), class=status_class(status), status_name(status)),
      @html.div(style=spacer_style(), [@html.nothing]),
      @html.div(
        style=col_n_style(),
        cards.length().to_string() + " · " + fmt_num1(hours) + " h",
      ),
    ])
    let col_kids : Array[@ui.Html] = [head]
    for t in cards {
      let task = db.tasks[t]
      let tag_idx = task.tag.clamp(min=0, max=db.tags.length() - 1)
      let tag = db.tags[tag_idx]
      col_kids.push(
        @html.div(
          id=hid(ns, "card" + slot.to_string() + "_" + t.to_string()),
          style=card_style(dragged == Some(t)),
          attrs=@html.Attrs::build().on_mouse(
            "mousedown",
            @cmd.Emit(fn(mm : @common.Mouse) {
              emit(MCardDown(slot, t, mm.client_pos().x))
            }),
          ),
          [
            @html.div(style=card_title_style(), task.name),
            @html.div(style=card_row_style(), [
              @html.div(
                id=hid(ns, "cdot" + slot.to_string() + "_" + t.to_string()),
                style=dot_style(tag.color),
                [@html.nothing],
              ),
              @html.div(style=nowrap_item_style(), tag.name),
              @html.div(style=spacer_style(), [@html.nothing]),
              @html.div(style=nowrap_item_style(), fmt_num1(task.estimate) + " h"),
            ]),
          ],
        ),
      )
    }
    let col_attrs = @html.Attrs::build().on_mouse(
      "mousemove",
      @cmd.Emit(fn(mm : @common.Mouse) {
        emit(MCardDragOver(slot, k, mm.client_pos().x))
      }),
    )
    cols.push(
      @html.div(
        id=hid(ns, "col" + slot.to_string() + "_" + k.to_string()),
        style=col_style(over == Some(status)),
        attrs=col_attrs,
        col_kids,
      ),
    )
  }
  @html.div(style=board_style(), cols)
}
