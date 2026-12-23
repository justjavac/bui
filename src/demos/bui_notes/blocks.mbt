// Pure state transitions of the Notes workspace (upstream `Notes` methods).

fn push_undo_arr(undo : Array[Space], sp : Space) -> Array[Space] {
  let u = undo.copy()
  u.push(sp)
  if u.length() > 200 {
    let _ = u.remove(0)
  }
  u
}

fn edit_space(m : Model, typing : Bool, f : (Space) -> Space) -> Model {
  let u = if !(typing && m.typing) {
    push_undo_arr(m.undo, m.space)
  } else {
    m.undo.copy()
  }
  { ..m, space: f(m.space), undo: u, typing: typing, redo: [] }
}

fn undo_step(m : Model, back : Bool) -> Model {
  let from_c = (if back { m.undo } else { m.redo }).copy()
  if from_c.length() == 0 {
    return m
  }
  let s = from_c.remove(from_c.length() - 1)
  let to_c = (if back { m.redo } else { m.undo }).copy()
  to_c.push(m.space)
  let (undo_arr, redo_arr) = if back {
    (from_c, to_c)
  } else {
    (to_c, from_c)
  }
  let mut sel = m.sel
  match sel {
    Some(sl) =>
      match sl.at {
        AtBlock(i) => {
          let slot = sl.slot.clamp(min=0, max=1)
          let n = sp_blocks(s, m.open[slot]).length()
          if i >= n || i < 0 {
            sel = if n == 0 {
              None
            } else {
              Some({ slot, at: AtBlock(n - 1) })
            }
          }
        }
        AtTitle => ()
      }
    None => ()
  }
  {
    ..m,
    space: s,
    undo: undo_arr,
    redo: redo_arr,
    sel,
    typing: false,
    field: None,
    status: if back { "Undone" } else { "Redone" },
  }
}

fn open_slot_page(m : Model, slot : Int, page : Int) -> Model {
  if slot < 0 || slot >= 2 || page < 0 || page >= m.space.pages.length() {
    return m
  }
  let o = m.open.copy()
  o[slot] = page
  { ..m, open: o, sel: None, field: None, typing: false, focus_input: None }
}

fn select_at(m : Model, slot : Int, at : At) -> Model {
  { ..m, sel: Some({ slot, at }), menu: 0, typing: false }
}

fn current_pos(m : Model) -> (Int, Int, Int)? {
  match m.sel {
    Some(s) =>
      match s.at {
        AtBlock(i) => {
          let slot = s.slot.clamp(min=0, max=1)
          let p = m.open[slot]
          let n = sp_blocks(m.space, p).length()
          if i >= 0 && i < n {
            Some((slot, p, i))
          } else {
            None
          }
        }
        AtTitle => None
      }
    None => None
  }
}

fn menu_items(m : Model) -> Array[Int]? {
  match current_pos(m) {
    Some((_, p, i)) => {
      let bs = sp_blocks(m.space, p)
      if i >= 0 && i < bs.length() {
        slash_items_for_text(bs[i].text)
      } else {
        None
      }
    }
    None => None
  }
}

fn insert_block(m : Model, slot : Int, at : Int, b : Block) -> Model {
  let p = m.open[slot]
  let n = sp_blocks(m.space, p).length()
  let idx = at.clamp(min=0, max=n)
  let m1 = edit_space(m, false, fn(sp) {
    sp_edit_blocks(sp, p, fn(bs) {
      let i2 = idx.min(bs.length())
      bs.insert(i2, b)
    })
  })
  select_at(m1, slot, AtBlock(idx))
}

fn turn_into(m : Model, kind : Kind) -> Model {
  match current_pos(m) {
    Some((_, p, i)) => {
      let m1 = edit_space(m, false, fn(sp) {
        sp_edit_blocks(sp, p, fn(bs) {
          if i >= 0 && i < bs.length() {
            bs[i] = { kind: kind, text: "", indent: bs[i].indent }
          }
        })
      })
      { ..m1, status: "Turned into " + kind_menu_name(kind) }
    }
    None => m
  }
}

fn step_sel(m : Model, down : Bool) -> Model {
  match m.sel {
    None => m
    Some(s) => {
      let slot = s.slot.clamp(min=0, max=1)
      let blocks = sp_blocks(m.space, m.open[slot])
      let hide = hidden_blocks(blocks)
      let to : At? = match (s.at, down) {
        (AtTitle, true) => {
          let mut found : Int? = None
          for i = 0; i < blocks.length(); i = i + 1 {
            if !hide[i] && found is None {
              found = Some(i)
            }
          }
          match found {
            Some(i) => Some(AtBlock(i))
            None => None
          }
        }
        (AtTitle, false) => None
        (AtBlock(i), true) => {
          let mut found : Int? = None
          for j = i + 1; j < blocks.length(); j = j + 1 {
            if !hide[j] && found is None {
              found = Some(j)
            }
          }
          match found {
            Some(j) => Some(AtBlock(j))
            None => None
          }
        }
        (AtBlock(i), false) => {
          let mut found : Int? = None
          for j = i - 1; j >= 0; j = j - 1 {
            if !hide[j] && found is None {
              found = Some(j)
            }
          }
          match found {
            Some(j) => Some(AtBlock(j))
            None => Some(AtTitle)
          }
        }
      }
      match to {
        Some(at) => select_at(m, slot, at)
        None => m
      }
    }
  }
}

fn move_block(m : Model, slot : Int, from : Int, to : Int) -> Model {
  let p = m.open[slot]
  let n = sp_blocks(m.space, p).length()
  if from < 0 || from >= n || to < 0 || to > n || to == from || to == from + 1 {
    return m
  }
  let m1 = edit_space(m, false, fn(sp) {
    sp_edit_blocks(sp, p, fn(bs) {
      let b = bs.remove(from)
      let at = if to > from { to - 1 } else { to }
      bs.insert(at, b)
    })
  })
  let at = if to > from { to - 1 } else { to }
  let m2 = select_at(m1, slot, AtBlock(at))
  { ..m2, status: "Moved block" }
}

fn enter_block(m : Model, ctrl : Bool) -> Model {
  match current_pos(m) {
    None => m
    Some((slot, p, i)) => {
      let b = sp_blocks(m.space, p)[i]
      match menu_items(m) {
        Some(items) => {
          if items.length() > 0 {
            let hi = slash_highlight(m.menu, items.length())
            let k = items[hi]
            turn_into(m, kind_specs()[k].0)
          } else {
            m
          }
        }
        None =>
          match b.kind {
            Todo(done) if ctrl =>
              edit_space(m, false, fn(sp) {
                sp_edit_blocks(sp, p, fn(bs) {
                  bs[i] = { ..bs[i], kind: Todo(!done) }
                })
              })
            k if b.text.is_empty() && kind_listed(k) =>
              edit_space(m, false, fn(sp) {
                sp_edit_blocks(sp, p, fn(bs) {
                  bs[i] = { ..bs[i], kind: Text }
                })
              })
            Toggle(true) =>
              insert_block(
                m,
                slot,
                i + 1,
                { kind: Text, text: "", indent: b.indent + 1 },
              )
            k =>
              insert_block(
                m,
                slot,
                i + 1,
                { kind: kind_next(k), text: "", indent: b.indent },
              )
          }
      }
    }
  }
}

fn try_backspace(m : Model) -> (Model, Bool) {
  match current_pos(m) {
    None => (m, false)
    Some((slot, p, i)) => {
      let b = sp_blocks(m.space, p)[i]
      if !b.text.is_empty() {
        return (m, false)
      }
      let kind = b.kind
      if kind != Text && kind != Divider {
        (
          edit_space(m, false, fn(sp) {
            sp_edit_blocks(sp, p, fn(bs) { bs[i] = { ..bs[i], kind: Text } })
          }),
          true,
        )
      } else if b.indent > 0 {
        (
          edit_space(m, false, fn(sp) {
            sp_edit_blocks(sp, p, fn(bs) {
              bs[i] = { ..bs[i], indent: bs[i].indent - 1 }
            })
          }),
          true,
        )
      } else {
        let m1 = edit_space(m, false, fn(sp) {
          sp_edit_blocks(sp, p, fn(bs) {
            let _ = bs.remove(i)
          })
        })
        let new_blocks = sp_blocks(m1.space, p)
        let hide = hidden_blocks(new_blocks)
        let mut prev : Int? = None
        for j = i - 1; j >= 0; j = j - 1 {
          if j < hide.length() && !hide[j] && prev is None {
            prev = Some(j)
          }
        }
        let m2 = match prev {
          Some(j) => select_at(m1, slot, AtBlock(j))
          None => select_at(m1, slot, AtTitle)
        }
        (m2, true)
      }
    }
  }
}

fn indent_block(m : Model, out : Bool) -> Model {
  match current_pos(m) {
    None => m
    Some((_, p, i)) => {
      let blocks = sp_blocks(m.space, p)
      let most = if i == 0 { 0 } else { blocks[i - 1].indent + 1 }
      edit_space(m, false, fn(sp) {
        sp_edit_blocks(sp, p, fn(bs) {
          let ind = if out {
            (bs[i].indent - 1).max(0)
          } else {
            (bs[i].indent + 1).min(most).min(4)
          }
          bs[i] = { ..bs[i], indent: ind }
        })
      })
    }
  }
}

fn kbd_typable(k : @common.Keyboard) -> Bool {
  let key = k.key()
  if key == "BackSpace" {
    return !k.ctrl_key() && !k.meta_key()
  }
  if k.ctrl_key() || k.meta_key() {
    return false
  }
  let chars = key.to_array()
  chars.length() == 1 && chars[0].to_int() >= 32 && chars[0].to_int() != 127
}

fn type_into_sel(m : Model, k : @common.Keyboard) -> (Model, Bool) {
  match m.sel {
    None => (m, false)
    Some(s) => {
      if !kbd_typable(k) {
        return (m, false)
      }
      let slot = s.slot.clamp(min=0, max=1)
      let p = m.open[slot]
      match s.at {
        AtTitle => {
          if p < 0 || p >= m.space.pages.length() {
            return (m, false)
          }
          let (nt, _ed) = @demos.edit_text(m.space.pages[p].title, k, 120)
          let m1 = edit_space(m, true, fn(sp) {
            sp_map_page(sp, p, fn(pg) { { ..pg, title: nt } })
          })
          (m1, true)
        }
        AtBlock(i) => {
          let bs = sp_blocks(m.space, p)
          if i < 0 || i >= bs.length() {
            return (m, false)
          }
          let b = bs[i]
          if !kind_texty(b.kind) {
            return (m, false)
          }
          let (nt, ed) = @demos.edit_text(b.text, k, 4000)
          let m1 = edit_space(m, true, fn(sp) {
            sp_edit_blocks(sp, p, fn(arr) { arr[i] = { ..arr[i], text: nt } })
          })
          if ed == @demos.Edit::Typed && b.kind == Text {
            match shortcut(nt) {
              Some(kind) => {
                let m2 = {
                  ..m1,
                  space: sp_edit_blocks(m1.space, p, fn(arr) {
                    arr[i] = { kind, text: "", indent: arr[i].indent }
                  }),
                  typing: false,
                }
                if kind == Divider {
                  return (insert_block(m2, slot, i + 1, blk(Text, "")), true)
                }
                return ({ ..m2, menu: 0 }, true)
              }
              None => ()
            }
          }
          ({ ..m1, menu: 0 }, true)
        }
      }
    }
  }
}

fn key_action(m : Model, k : @common.Keyboard) -> (Model, Bool) {
  let key = k.key()
  let ctrl = k.ctrl_key()
  let shift = k.shift_key()
  let alt = k.alt_key()
  if ctrl && (key == "z" || key == "Z") {
    return (undo_step(m, !shift), true)
  }
  if ctrl && (key == "y" || key == "Y") {
    return (undo_step(m, false), true)
  }
  let s = match m.sel {
    Some(s) => s
    None => return (m, false)
  }
  let slot = s.slot.clamp(min=0, max=1)
  if s.at == AtTitle && (key == "Return" || key == "KP_Enter" || key == "Down") {
    let bs = sp_blocks(m.space, m.open[slot])
    let m1 = if bs.is_empty() {
      insert_block(m, slot, 0, blk(Text, ""))
    } else {
      step_sel(m, true)
    }
    return (m1, true)
  }
  let mi = menu_items(m)
  let menu_len = match mi {
    Some(l) => l.length()
    None => 0
  }
  let mut out_m : Model = m
  if (key == "Up" || key == "Down") && menu_len > 0 {
    let n = menu_len
    let idx = if key == "Down" {
      (m.menu + 1) % n
    } else {
      (m.menu + n - 1) % n
    }
    out_m = { ..m, menu: idx }
  } else if (key == "Up" || key == "Down") && alt {
    match current_pos(m) {
      Some((sl, _, i)) => {
        if key == "Up" && i > 0 {
          out_m = move_block(m, sl, i, i - 1)
        } else if key == "Down" {
          out_m = move_block(m, sl, i, i + 2)
        }
      }
      None => ()
    }
  } else if key == "Up" || key == "Down" {
    out_m = step_sel(m, key == "Down")
  } else if key == "Return" || key == "KP_Enter" {
    out_m = enter_block(m, ctrl)
  } else if key == "Tab" {
    out_m = indent_block(m, shift)
  } else if key == "Escape" {
    match mi {
      Some(_) =>
        match current_pos(m) {
          Some((_, p, i)) =>
            out_m = edit_space(m, false, fn(sp) {
              sp_edit_blocks(sp, p, fn(arr) {
                arr[i] = { ..arr[i], text: "" }
              })
            })
          None => ()
        }
      None => out_m = { ..m, sel: None }
    }
  } else if key == "BackSpace" {
    let (mb, did) = try_backspace(m)
    if did {
      out_m = mb
    } else {
      return type_into_sel(m, k)
    }
  } else if key == "Delete" {
    match current_pos(m) {
      Some((_, p, i)) => {
        let b = sp_blocks(m.space, p)[i]
        if !kind_texty(b.kind) {
          let (mb, _) = try_backspace(m)
          out_m = mb
        } else {
          return type_into_sel(m, k)
        }
      }
      None => return type_into_sel(m, k)
    }
  } else {
    return type_into_sel(m, k)
  }
  if key != "Return" {
    out_m = { ..out_m, typing: false }
  }
  (out_m, true)
}

fn new_page(m : Model, parent : Int?) -> Model {
  let u = push_undo_arr(m.undo, m.space)
  let (ns, p) = sp_add_page(m.space, parent)
  let m1 : Model = { ..m, space: ns, undo: u, redo: [], typing: false }
  let c = m1.collapsed.copy()
  match parent {
    Some(q) => {
      let nc = c.filter(fn(v : Int) { v != q })
      let m1b = { ..m1, collapsed: nc }
      let m2 = open_slot_page(m1b, 0, p)
      let m3 = select_at(m2, 0, AtTitle)
      { ..m3, status: "New page: type its title" }
    }
    None => {
      let m2 = open_slot_page(m1, 0, p)
      let m3 = select_at(m2, 0, AtTitle)
      { ..m3, status: "New page: type its title" }
    }
  }
}

fn with_db(m : Model, slot : Int, f : (Db) -> Db) -> Model {
  if slot < 0 || slot >= 2 {
    return m
  }
  let p = m.open[slot]
  edit_space(m, false, fn(sp) { sp_update_db(sp, p, f) })
}

fn drop_action(m : Model, ctrl : Bool) -> Model {
  match m.drag {
    None => m
    Some(DragPage(page, _, false, _)) => {
      let slot = if ctrl { 1 } else { 0 }
      let m1 = open_slot_page(m, slot, page)
      { ..m1, drag: None, status: if ctrl { "Opened beside" } else { "" } }
    }
    Some(DragPage(page, _, true, Some(to))) => {
      let m1 = edit_space(m, false, fn(sp) { sp_move_page(sp, page, to) })
      let c = match to {
        DropInto(t) => m1.collapsed.filter(fn(v : Int) { v != t })
        _ => m1.collapsed
      }
      let title = m1.space.pages[page].title
      {
        ..m1,
        collapsed: c,
        drag: None,
        status: "Moved “" + title + "”",
      }
    }
    Some(DragPage(_, _, true, None)) => { ..m, drag: None }
    Some(DragBlock(slot, from, to)) => {
      let m1 = move_block(m, slot, from, to)
      { ..m1, drag: None, focus_input: None }
    }
    Some(DragCard(slot, task, _, _, Some(st))) => {
      let m1 = with_db(m, slot, fn(d) {
        let tasks = d.tasks.copy()
        if task >= 0 && task < tasks.length() {
          tasks[task] = { ..tasks[task], status: st }
        }
        { ..d, tasks: tasks }
      })
      {
        ..m1,
        drag: None,
        focus_input: None,
        status: "Moved to " + status_name(st),
      }
    }
    Some(DragCard(_, _, _, _, None)) => { ..m, drag: None }
  }
}

fn scrub_estimate(
  m : Model,
  slot : Int,
  k : Int,
  x0 : Double,
  v0 : Double,
  x : Double,
) -> Model {
  if slot < 0 || slot >= 2 {
    return m
  }
  let p = m.open[slot]
  let val = v0 + (x - x0) / 8.0
  let v = (@math.floor(val * 2.0 + 0.5) / 2.0).clamp(min=0.0, max=99.0)
  edit_space(m, true, fn(sp) {
    sp_update_db(sp, p, fn(d) {
      if k >= 0 && k < d.tasks.length() {
        let tasks = d.tasks.copy()
        tasks[k] = { ..tasks[k], estimate: v }
        { ..d, tasks: tasks }
      } else {
        d
      }
    })
  })
}
