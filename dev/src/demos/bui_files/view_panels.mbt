// Places and Operations editors (pure Rabbita Html + typed Style + WidgetDraw).

fn places_area_content(
  m : Model,
  area_state : AreaState,
  r : Rect,
  inst_n : Int,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let aid = area_state.id
  let p = "pl" + inst_n.to_string()
  let fid = fn(x : String) -> String { p + "-" + x }
  let rl = region_layout_of(r.w, r.h, true, false, false)
  let children : Array[@ui.Html] = []

  match rl.header {
    Some(hr) => {
      let hkids : Array[@ui.Html] = [
        wd_button(
          fid("amenu"),
          "≡",
          btn_st(26.0),
          wd_btn_state(m, fid("amenu"), 0),
          emit(ToggleAreaMenu(aid)),
          m,
          emit,
        ),
        @html.b(style=status_b_style(), "Places"),
      ]
      children.push(
        @html.div(style=hdr_style(hr.w).absolute().left(hr.x).top(hr.y).z_index(1), hkids),
      )
    }
    None => ()
  }

  let ml = rl.main
  let pl_w = ml.w
  let pc : Array[@ui.Html] = []
  let row_fn = fn(
    rid : String,
    label : String,
    path : String,
    depth : Int,
    twisty : (Bool, String)?,
  ) -> @ui.Html {
    let is_on = m.dir == path
    let is_drop = m.drop == Some(path)
    let rk : Array[@ui.Html] = []
    match twisty {
      Some((open, tp)) =>
        rk.push(
          wd_canvas(
            rid + "-tw",
            @style.Style::new().width(12.0).height(14.0).shrink(0.0),
            @html.Attrs::build().stop_propagation().on_cmd("click", emit(ToggleTree(tp))),
            fn(x, y, w, h) {
              [
                @kit.WidgetDraw::new(@kit.WIDGET_ARROW, @kit.RectF::new(x, y, w, h))
                  .with_value(if open { 1.0 } else { 0.0 }),
              ]
            },
          ),
        )
      None => ()
    }
    rk.push(folder_mini_canvas(rid + "-ic", 13.0, 11.0))
    let tw_w = match twisty {
      Some(_) => 12.0
      None => 0.0
    }
    let avail = pl_w - (8.0 + depth.to_double() * 12.0) - 8.0 - tw_w - 13.0 - 12.0 - 8.0
    let lw = if avail > 30.0 { avail } else { 30.0 }
    rk.push(@html.span(style=place_n_style(lw), label))
    @html.div(
      id=rid,
      style=place_style(is_on, is_drop, m.accent, depth),
      on_click=emit(GoDir(path)),
      attrs=@html.Attrs::build()
        .on_mouseenter(fn(_ev) { emit(FolderEnter(path)) })
        .on_mouseleave(fn(_ev) { emit(FolderLeave(path)) }),
      rk,
    )
  }

  pc.push(@html.h4(style=h4_style(), "Places"))
  let pls = places_list()
  for k = 0; k < pls.length(); k = k + 1 {
    let (name, path) = pls[k]
    pc.push(row_fn(fid("place" + k.to_string()), name, path, 0, None))
  }

  pc.push(@html.h4(style=h4_style(), "Bookmarks"))
  if m.bookmarks.is_empty() {
    pc.push(@html.div(style=log_style(false), "Ctrl+B bookmarks the folder"))
  }
  for k = 0; k < m.bookmarks.length(); k = k + 1 {
    let b = m.bookmarks[k]
    pc.push(row_fn(fid("bm" + k.to_string()), vfs_name(b), b, 0, None))
  }

  pc.push(@html.h4(style=h4_style(), "Sandbox Tree"))
  let tr = tree_rows(m)
  for k = 0; k < tr.length(); k = k + 1 {
    let (tp, depth, open, has_kids) = tr[k]
    let tw : (Bool, String)? = if has_kids { Some((open, tp)) } else { None }
    pc.push(row_fn(fid("tree" + k.to_string()), vfs_name(tp), tp, depth, tw))
  }

  children.push(
    @html.div(
      id=fid("places"),
      style=places_style(ml.w, ml.h).absolute().left(ml.x).top(ml.y),
      pc,
    ),
  )
  @html.div(style=@style.Style::new().relative().width(r.w).height(r.h).overflow(@style.Overflow::Hidden), children)
}

fn ops_area_content(
  m : Model,
  area_state : AreaState,
  r : Rect,
  inst_n : Int,
  emit : @cmd.Emit[Msg],
) -> @ui.Html {
  let aid = area_state.id
  let p = "op" + inst_n.to_string()
  let fid = fn(x : String) -> String { p + "-" + x }
  let rl = region_layout_of(r.w, r.h, true, false, false)
  let children : Array[@ui.Html] = []

  let mut can_undo = false
  let mut can_redo = false
  let mut cur_step = -1
  for i = 0; i < m.steps.length(); i = i + 1 {
    if !m.steps[i].undone {
      can_undo = true
      cur_step = i
    } else {
      can_redo = true
    }
  }

  match rl.header {
    Some(hr) =>
      children.push(
        @html.div(
          style=hdr_style(hr.w).absolute().left(hr.x).top(hr.y).z_index(1),
          [
            wd_button(
              fid("amenu"),
              "≡",
              btn_st(26.0),
              wd_btn_state(m, fid("amenu"), 0),
              emit(ToggleAreaMenu(aid)),
              m,
              emit,
            ),
            @html.b(style=status_b_style(), "Operations"),
            @html.div(style=sc_spacer(), [@html.nothing]),
            wd_button(
              fid("undo"),
              "Undo",
              btn_st(58.0),
              (if can_undo { 0 } else { @kit.WS_DISABLED }) | wd_btn_state(m, fid("undo"), 0),
              if can_undo { emit(UndoAction(false)) } else { @cmd.none },
              m,
              emit,
            ),
            wd_button(
              fid("redo"),
              "Redo",
              btn_st(58.0),
              (if can_redo { 0 } else { @kit.WS_DISABLED }) | wd_btn_state(m, fid("redo"), 0),
              if can_redo { emit(UndoAction(true)) } else { @cmd.none },
              m,
              emit,
            ),
          ],
        ),
      )
    None => ()
  }

  let ml = rl.main
  let inner_w0 = ml.w - 16.0
  let inner_w = if inner_w0 > 40.0 { inner_w0 } else { 40.0 }
  let oc : Array[@ui.Html] = []

  match m.job {
    Some(j) => {
      let mut cum = 0
      let mut left = 0
      for ci in j.items {
        cum += ci.size
        if cum > j.done {
          left += 1
        }
      }
      let frac = if j.total > 0 { j.done.to_double() / j.total.to_double() } else { 1.0 }
      oc.push(
        @html.div(style=job_style(), [
          @html.div(style=job_what_style(inner_w), [
            @html.span(
              j.label + ": " + left.to_string() + " file" + (if left == 1 { "" } else { "s" }) + " left",
            ),
            @html.span(size_text(j.done) + " of " + size_text(j.total)),
          ]),
          wd_progress(
            fid("job"),
            @style.Style::new().width(inner_w).height(20.0),
            frac,
            "",
          ),
        ]),
      )
    }
    None => ()
  }

  oc.push(@html.h4(style=h4_style(), "History"))
  if m.steps.is_empty() {
    oc.push(
      @html.div(style=log_style(false).width(inner_w), "Nothing done yet. Changes work in the Sandbox, and Ctrl+Z undoes them."),
    )
  }
  for k = m.steps.length() - 1; k >= 0; k = k - 1 {
    let st = m.steps[k]
    let is_cur = k == cur_step && !st.undone
    oc.push(
      @html.div(
        id=fid("h" + k.to_string()),
        style=hist_style(st.undone, is_cur).width(inner_w),
        [
          @html.span(style=hist_k_style(is_cur, m.accent), "#" + (k + 1).to_string()),
          @html.span(st.what + " · " + items_phrase(st.ops.length())),
        ],
      ),
    )
  }

  oc.push(@html.h4(style=h4_style(), "Log"))
  let total_log = m.log.length()
  let start_idx = if total_log > 30 { total_log - 30 } else { 0 }
  for i = total_log - 1; i >= start_idx; i = i - 1 {
    let l = m.log[i]
    oc.push(@html.div(style=log_style(l.bad).width(inner_w), l.text))
  }

  children.push(
    @html.div(
      id=fid("ops"),
      style=ops_style(ml.w, ml.h).absolute().left(ml.x).top(ml.y),
      oc,
    ),
  )
  @html.div(style=@style.Style::new().relative().width(r.w).height(r.h).overflow(@style.Overflow::Hidden), children)
}
