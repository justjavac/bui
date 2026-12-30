fn find_msg(m : Model, id : Int) -> MailItem? {
  for item in m.msgs {
    if item.id == id { return Some(item) }
  }
  None
}

fn find_in_items(arr : Array[MailItem], id : Int) -> MailItem? {
  for item in arr {
    if item.id == id { return Some(item) }
  }
  None
}

fn set_msg_in(arr : Array[MailItem], id : Int, f : (MailItem) -> MailItem) -> Array[MailItem] {
  let out : Array[MailItem] = []
  for item in arr {
    out.push(if item.id == id { f(item) } else { item })
  }
  out
}

fn editor_of_uid(tree : Split, uid : Int) -> EditorKind {
  for pair in leaf_order(tree) {
    if pair.0 == uid { return pair.1 }
  }
  EdReader
}

fn toggle_sidebar_for_area(m : Model, uid : Int) -> Model {
  match editor_of_uid(m.tree, uid) {
    EdFolders => { ..m, sides: (!m.sides.0, m.sides.1) }
    EdReader => { ..m, sides: (m.sides.0, !m.sides.1) }
    EdMessages => { ..m, sides: (m.sides.0, !m.sides.1) }
  }
}

fn toggle_maximize_uid(m : Model, uid : Int) -> Model {
  let next : Int? = if m.maximized_uid == Some(uid) { None } else { Some(uid) }
  { ..m, maximized_uid: next, open_menu: "", editor_menu_uid: None, color_picker: None }
}

fn in_view(m : Model, item : MailItem, v : View) -> Bool {
  if item.account != m.account { return false }
  let live = item.folder != FldTrash && item.folder != FldSpam
  match v {
    VwFolder(f) => item.folder == f
    VwStarred => item.starred && live
    VwUnread => item.unread && live
    VwLabel(k) => (item.labels & (1 << k)) != 0 && live
  }
}

fn msg_matches_query(m : MailItem, q : String) -> Bool {
  if q.is_empty() { return true }
  lower_ascii(m.subject).contains(q) || lower_ascii(m.from).contains(q) || lower_ascii(m.body).contains(q)
}

fn row_age(m : Model, id : Int) -> Int {
  match find_msg(m, id) {
    Some(item) => item.age
    None => 0
  }
}

fn rows(m : Model) -> Array[Row] {
  let q = lower_ascii(m.query)
  let picked : Array[MailItem] = []
  for item in m.msgs {
    if in_view(m, item, m.view) && msg_matches_query(item, q) {
      picked.push(item)
    }
  }
  picked.sort_by(fn(a : MailItem, b : MailItem) {
    if a.age != b.age { a.age - b.age } else { a.id - b.id }
  })
  let out : Array[Row] = []
  let seen : Array[Int] = []
  for item in picked {
    if m.rules.threads && int_in_array(seen, item.thread) {
      for j = 0; j < out.length(); j = j + 1 {
        match find_msg(m, out[j].id) {
          Some(rep) if rep.thread == item.thread => {
            out[j] = {
              ..out[j],
              count: out[j].count + 1,
              unread: out[j].unread || item.unread,
              attach: out[j].attach || !item.attachments.is_empty(),
            }
            break
          }
          _ => ()
        }
      }
      continue
    }
    seen.push(item.thread)
    out.push({
      id: item.id,
      from: item.from,
      subject: item.subject,
      snippet: take_chars(item.body, 90),
      when: when_str(item.age),
      unread: item.unread,
      starred: item.starred,
      flagged: item.flagged,
      labels: item.labels,
      count: 1,
      attach: !item.attachments.is_empty(),
    })
  }
  let sort = m.sort
  out.sort_by(fn(a : Row, b : Row) {
    if sort == 1 {
      let d = row_age(m, b.id) - row_age(m, a.id)
      if d != 0 { d } else { a.id - b.id }
    } else if sort == 2 {
      let d = @demos.str_cmp(a.from, b.from)
      if d != 0 { d } else { a.id - b.id }
    } else if sort == 3 {
      let d = @demos.str_cmp(lower_ascii(a.subject), lower_ascii(b.subject))
      if d != 0 { d } else { a.id - b.id }
    } else if sort == 4 {
      let ua = if a.unread { 0 } else { 1 }
      let ub = if b.unread { 0 } else { 1 }
      if ua != ub { ua - ub } else {
        let d = row_age(m, a.id) - row_age(m, b.id)
        if d != 0 { d } else { a.id - b.id }
      }
    } else {
      let d = row_age(m, a.id) - row_age(m, b.id)
      if d != 0 { d } else { a.id - b.id }
    }
  })
  out
}

fn row_ids(rs : Array[Row]) -> Array[Int] {
  let out : Array[Int] = []
  for r in rs { out.push(r.id) }
  out
}

fn targets(m : Model) -> Array[Int] {
  let ids : Array[Int] = if m.sel.is_empty() {
    match m.cursor {
      Some(c) => [c]
      None => []
    }
  } else {
    m.sel.copy()
  }
  let threads : Array[Int] = []
  for id in ids {
    match find_msg(m, id) {
      Some(item) => if !int_in_array(threads, item.thread) { threads.push(item.thread) }
      None => ()
    }
  }
  let out : Array[Int] = []
  for item in m.msgs {
    if item.account == m.account &&
      (int_in_array(ids, item.id) || (m.rules.threads && int_in_array(threads, item.thread))) &&
      (in_view(m, item, m.view) || int_in_array(ids, item.id)) {
      out.push(item.id)
    }
  }
  out
}

fn with_toast(m : Model, text : String, now_s : Double, can_undo : Bool) -> Model {
  let animate = (now_s - m.now_s).abs() < 0.45
  { ..m, toast: Some({ text, at_s: now_s, can_undo }), toast_seq: m.toast_seq + 1, toast_anim: animate, now_s }
}

fn act(m : Model, what : String, ids : Array[Int], f : (MailItem) -> MailItem, now_s : Double) -> Model {
  if ids.is_empty() { return m }
  let before : Array[MailItem] = []
  for item in m.msgs {
    if int_in_array(ids, item.id) { before.push(item) }
  }
  let msgs = set_many_in(m.msgs, ids, f)
  let undo = m.undo.copy()
  undo.push({ what, before })
  let m1 = with_toast({ ..m, msgs, undo, redo: [] }, what, now_s, true)
  let rs = rows(m1)
  let rids = row_ids(rs)
  let mut sel : Array[Int] = []
  for id in m1.sel {
    if int_in_array(rids, id) { sel.push(id) }
  }
  match m1.cursor {
    Some(c) if !int_in_array(rids, c) => {
      let next_cur : Int? = if rs.is_empty() { None } else { Some(rs[0].id) }
      sel = match next_cur {
        Some(id) => [id]
        None => []
      }
      { ..m1, sel, cursor: next_cur }
    }
    _ => { ..m1, sel }
  }
}

fn set_many_in(arr : Array[MailItem], ids : Array[Int], f : (MailItem) -> MailItem) -> Array[MailItem] {
  let out : Array[MailItem] = []
  for item in arr {
    out.push(if int_in_array(ids, item.id) { f(item) } else { item })
  }
  out
}

fn undo_action(m : Model, now_s : Double) -> Model {
  if m.undo.is_empty() {
    return with_toast(m, "Nothing to undo", now_s, false)
  }
  let stack = m.undo.copy()
  match stack.pop() {
    None => m
    Some(u) => {
      let ids : Array[Int] = []
      for b in u.before { ids.push(b.id) }
      let cur_versions : Array[MailItem] = []
      for item in m.msgs {
        if int_in_array(ids, item.id) { cur_versions.push(item) }
      }
      let redo = m.redo.copy()
      redo.push({ what: u.what, before: cur_versions })
      let msgs : Array[MailItem] = []
      for item in m.msgs {
        match find_in_items(u.before, item.id) {
          Some(b) => msgs.push(b)
          None => msgs.push(item)
        }
      }
      with_toast({ ..m, msgs, undo: stack, redo }, "Undone: " + u.what, now_s, false)
    }
  }
}

fn redo_action(m : Model, now_s : Double) -> Model {
  if m.redo.is_empty() {
    return with_toast(m, "Nothing to redo", now_s, false)
  }
  let stack = m.redo.copy()
  match stack.pop() {
    None => m
    Some(r) => {
      let ids : Array[Int] = []
      for b in r.before { ids.push(b.id) }
      let cur_versions : Array[MailItem] = []
      for item in m.msgs {
        if int_in_array(ids, item.id) { cur_versions.push(item) }
      }
      let undo = m.undo.copy()
      undo.push({ what: r.what, before: cur_versions })
      let msgs = set_many_in(m.msgs, ids, fn(item) {
        match find_in_items(r.before, item.id) {
          Some(target) => target
          None => item
        }
      })
      with_toast({ ..m, msgs, undo, redo: stack }, "Redone: " + r.what, now_s, false)
    }
  }
}

fn move_to(m : Model, ids : Array[Int], to : Folder, now_s : Double) -> Model {
  let what = ids.length().to_string() + " moved to " + folder_name(to)
  act(m, what, ids, fn(it) { { ..it, folder: to } }, now_s)
}

fn open_msg(m : Model, id : Int) -> Model {
  let cursor = Some(id)
  if !m.rules.read_on_open {
    return { ..m, cursor }
  }
  match find_msg(m, id) {
    None => { ..m, cursor }
    Some(target) => {
      let th = target.thread
      let msgs = m.msgs.map(fn(item) {
        if item.thread == th { { ..item, unread: false } } else { item }
      })
      { ..m, cursor, msgs }
    }
  }
}

fn step_sel(m : Model, down : Bool) -> Model {
  let rs = rows(m)
  if rs.is_empty() { return m }
  let last = (rs.length() - 1).max(0)
  let mut at = 0
  let mut found = false
  for i = 0; i < rs.length(); i = i + 1 {
    if Some(rs[i].id) == m.cursor {
      at = if down { (i + 1).min(last) } else { (i - 1).max(0) }
      found = true
      break
    }
  }
  if !found { at = 0 }
  if at >= 0 && at < rs.length() {
    let id = rs[at].id
    open_msg({ ..m, sel: [id], anchor: Some(id) }, id)
  } else {
    m
  }
}

fn click_row(m : Model, id : Int, shift : Bool, ctrl : Bool) -> Model {
  let mut sel = m.sel.copy()
  let mut anchor = m.anchor
  if shift {
    match anchor {
      Some(a) => {
        let rs = rows(m)
        let mut ii : Int? = None
        let mut jj : Int? = None
        for i = 0; i < rs.length(); i = i + 1 {
          if rs[i].id == a { ii = Some(i) }
          if rs[i].id == id { jj = Some(i) }
        }
        match (ii, jj) {
          (Some(i), Some(j)) => {
            let lo = i.min(j)
            let hi = i.max(j)
            sel = []
            for k = lo; k <= hi; k = k + 1 { sel.push(rs[k].id) }
          }
          _ => ()
        }
      }
      None => ()
    }
  } else if ctrl {
    sel = if int_in_array(sel, id) { array_without(sel, id) } else {
      let arr = sel.copy()
      arr.push(id)
      arr
    }
    anchor = Some(id)
  } else {
    sel = [id]
    anchor = Some(id)
  }
  open_msg({ ..m, sel, anchor }, id)
}

fn select_view(m : Model, v : View) -> Model {
  let m1 = { ..m, view: v }
  let rs = rows(m1)
  let cursor : Int? = if rs.is_empty() { None } else { Some(rs[0].id) }
  let sel : Array[Int] = match cursor {
    Some(id) => [id]
    None => []
  }
  { ..m1, cursor, sel }
}

fn apply_query(m : Model, q : String) -> Model {
  let m1 = { ..m, query: q }
  let rs = rows(m1)
  let cursor = match m.cursor {
    Some(c) => {
      if int_in_array(row_ids(rs), c) {
        Some(c)
      } else if rs.is_empty() {
        None
      } else {
        Some(rs[0].id)
      }
    }
    None => None
  }
  { ..m1, cursor }
}

fn compose(m : Model, kind : String, now_s : Double) -> Model {
  let base = match m.cursor {
    Some(c) => find_msg(m, c)
    None => None
  }
  let me = accounts()[m.account].1
  let sigs = signatures()
  let sig = sigs[1].1
  let draft = match (kind, base) {
    ("Reply", Some(item)) => {
      let quote = "\n\nOn " + when_str(item.age) + ", " + item.from + " wrote:\n> " + item.body
      { kind, to: item.addr, cc: "", subject: re_subject(item.subject, "Re: "), body: sig + quote, signature: 1, files: [], rev: 0 }
    }
    ("Reply all", Some(item)) => {
      let cc = trim_commas(item.to.replace_all(old=me, new=""))
      let quote = "\n\nOn " + when_str(item.age) + ", " + item.from + " wrote:\n> " + item.body
      { kind, to: item.addr, cc, subject: re_subject(item.subject, "Re: "), body: sig + quote, signature: 1, files: [], rev: 0 }
    }
    ("Forward", Some(item)) => {
      let body = sig + "\n\n---------- Forwarded message ----------\nFrom: " + item.from + " <" + item.addr + ">\nSubject: " + item.subject + "\n\n" + item.body
      let files : Array[UploadFile] = []
      for pair in item.attachments {
        files.push({ name: pair.0, kb: pair.1, started_s: now_s - pair.1.to_double() / 600.0 })
      }
      { kind, to: "", cc: "", subject: re_subject(item.subject, "Fwd: "), body, signature: 1, files, rev: 0 }
    }
    _ => {
      { kind: "New message", to: "", cc: "", subject: "", body: sig, signature: 1, files: [], rev: 0 }
    }
  }
  { ..m, draft: Some(draft) }
}

fn upload_progress(f : UploadFile, now_s : Double) -> Double {
  let elapsed = (now_s - f.started_s).max(0.0)
  (elapsed * 600.0 / f.kb.max(1).to_double()).min(1.0)
}

fn send_draft(m : Model, now_s : Double) -> Model {
  match m.draft {
    None => m
    Some(d) => {
      if d.to.trim().to_owned().is_empty() {
        return with_toast(m, "Add a recipient first", now_s, false)
      }
      let acct = accounts()[m.account]
      let thread = if d.kind != "New message" {
        match m.cursor {
          Some(c) => match find_msg(m, c) {
            Some(item) => item.thread
            None => 1000 + m.next_id
          }
          None => 1000 + m.next_id
        }
      } else {
        1000 + m.next_id
      }
      let atts : Array[(String, Int)] = []
      for f in d.files { atts.push((f.name, f.kb)) }
      let subject = if d.subject.is_empty() { "(no subject)" } else { d.subject }
      let msg : MailItem = {
        id: m.next_id,
        account: m.account,
        folder: FldSent,
        thread,
        from: acct.0,
        addr: acct.1,
        to: d.to,
        subject,
        body: d.body,
        age: 0,
        unread: false,
        starred: false,
        flagged: false,
        labels: 0,
        importance: 1,
        attachments: atts,
      }
      {
        ..m,
        next_id: m.next_id + 1,
        outgoing: Some({ msg, send_at_s: now_s + 5.0 }),
        draft: None,
        undo_draft: Some(d),
        toast: None,
        now_s,
      }
    }
  }
}

fn undo_or_unsend(m : Model, now_s : Double) -> Model {
  if m.outgoing is Some(_) {
    let m1 = {
      ..m,
      outgoing: None,
      draft: m.undo_draft,
      undo_draft: None,
      focus_field: "",
      blur_gen: m.blur_gen + 1,
      toast: None,
      now_s,
    }
    with_toast(m1, "Sending undone", now_s, false)
  } else {
    undo_action(m, now_s)
  }
}

fn rule_candidate_ids(m : Model) -> Array[Int] {
  let mins = (m.rules.archive_days.max(0.0) * 1440.0).to_int()
  let out : Array[Int] = []
  for item in m.msgs {
    if item.account == m.account && item.folder == FldInbox && item.age > mins && !item.starred {
      out.push(item.id)
    }
  }
  out
}

fn apply_rules(m : Model, now_s : Double) -> Model {
  let ids = rule_candidate_ids(m)
  if ids.is_empty() {
    with_toast(m, "Nothing older than " + fmt_clean(m.rules.archive_days, 2) + " days", now_s, false)
  } else {
    act(m, "Rule archived " + ids.length().to_string(), ids, fn(item) { { ..item, folder: FldArchive } }, now_s)
  }
}

fn star_action(m : Model, now_s : Double) -> Model {
  let ids = targets(m)
  let mut any = false
  for id in ids {
    match find_msg(m, id) {
      Some(item) if item.starred => any = true
      _ => ()
    }
  }
  let on = !any
  act(m, if on { "Starred" } else { "Unstarred" }, ids, fn(it) { { ..it, starred: on } }, now_s)
}

fn toggle_read_action(m : Model, now_s : Double) -> Model {
  let ids = targets(m)
  let mut any_unread = false
  for id in ids {
    match find_msg(m, id) {
      Some(item) if item.unread => any_unread = true
      _ => ()
    }
  }
  let unread = !any_unread
  act(m, if unread { "Marked unread" } else { "Marked read" }, ids, fn(it) { { ..it, unread } }, now_s)
}

fn flag_action(m : Model, now_s : Double) -> Model {
  let ids = targets(m)
  let mut any = false
  for id in ids {
    match find_msg(m, id) {
      Some(item) if item.flagged => any = true
      _ => ()
    }
  }
  let on = !any
  act(m, if on { "Flagged" } else { "Unflagged" }, ids, fn(it) { { ..it, flagged: on } }, now_s)
}

fn drop_on(m : Model, drag_id : Int, target : View?, now_s : Double) -> Model {
  let m0 = { ..m, drag: None, hover_drop: None }
  match target {
    None => m0
    Some(v) => {
      let ids = if int_in_array(m0.sel, drag_id) { targets(m0) } else { [drag_id] }
      match v {
        VwFolder(f) => move_to(m0, ids, f, now_s)
        VwLabel(k) => {
          if k < 0 || k >= m0.labels.length() {
            m0
          } else {
            let lname = m0.labels[k].name
            let bit = 1 << k
            act(m0, "Labelled " + lname, ids, fn(item) { { ..item, labels: item.labels | bit } }, now_s)
          }
        }
        VwStarred => act(m0, "Starred", ids, fn(item) { { ..item, starred: true } }, now_s)
        VwUnread => act(m0, "Marked unread", ids, fn(item) { { ..item, unread: true } }, now_s)
      }
    }
  }
}

fn reader_items(m : Model) -> Array[MailItem] {
  match m.cursor {
    None => []
    Some(c) => {
      match find_msg(m, c) {
        None => []
        Some(head) => {
          let t : Array[MailItem] = []
          if m.rules.threads {
            for item in m.msgs {
              if item.thread == head.thread && item.account == head.account { t.push(item) }
            }
          } else {
            t.push(head)
          }
          t.sort_by(fn(a : MailItem, b : MailItem) {
            if a.age != b.age { b.age - a.age } else { a.id - b.id }
          })
          t
        }
      }
    }
  }
}

fn panel_default_open(m : Model, item : MailItem, idx : Int, n : Int) -> Bool {
  idx + 1 == n || item.unread || m.cursor == Some(item.id)
}

fn panel_is_open(m : Model, id : Int, default_open : Bool) -> Bool {
  for pair in m.panel_overrides {
    if pair.0 == id { return pair.1 }
  }
  default_open
}

fn replace_first_str(s : String, old : String, news : String) -> String {
  let cs = s.to_array()
  let oc = old.to_array()
  if oc.is_empty() { return s }
  let mut at = -1
  for i = 0; i + oc.length() <= cs.length(); i = i + 1 {
    let mut hit = true
    for j = 0; j < oc.length(); j = j + 1 {
      if cs[i + j] != oc[j] {
        hit = false
        break
      }
    }
    if hit {
      at = i
      break
    }
  }
  if at < 0 { return news + s }
  let sb = StringBuilder()
  for i = 0; i < at; i = i + 1 { sb.write_char(cs[i]) }
  sb.write_string(news)
  for i = at + oc.length(); i < cs.length(); i = i + 1 { sb.write_char(cs[i]) }
  sb.to_string()
}

fn settle_time(m : Model, now_s : Double) -> Model {
  let mut cur = m
  match m.outgoing {
    Some(o) => {
      if now_s >= o.send_at_s {
        let msgs = cur.msgs.copy()
        msgs.push(o.msg)
        cur = with_toast({ ..cur, msgs, outgoing: None, undo_draft: None }, "Sent to " + o.msg.to, now_s, false)
      }
    }
    None => ()
  }
  match cur.toast {
    Some(t) => {
      if now_s - t.at_s > 6.0 {
        cur = { ..cur, toast: None }
      }
    }
    None => ()
  }
  let arrs = arrivals()
  while now_s >= cur.next_arrival && cur.arrived < arrs.length() {
    let a = arrs[cur.arrived]
    let id = cur.next_id
    let item : MailItem = {
      id,
      account: 0,
      folder: FldInbox,
      thread: 2000 + id,
      from: a.0,
      addr: a.1,
      to: accounts()[0].1,
      subject: a.2,
      body: a.3,
      age: 0,
      unread: true,
      starred: false,
      flagged: false,
      labels: 1,
      importance: 1,
      attachments: [],
    }
    let msgs = cur.msgs.copy()
    msgs.push(item)
    cur = {
      ..cur,
      msgs,
      next_id: id + 1,
      arrived: cur.arrived + 1,
      next_arrival: cur.next_arrival + 30.0,
    }
    cur = with_toast(cur, "New mail from " + a.0, now_s, false)
  }
  if cur.rules.auto_archive {
    let ids = rule_candidate_ids(cur)
    if !ids.is_empty() {
      cur = act(cur, "Rule archived " + ids.length().to_string(), ids, fn(item) { { ..item, folder: FldArchive } }, now_s)
    }
  }
  { ..cur, now_s }
}

fn m_skip_ws(cs : Array[Char], pos : Ref[Int]) -> Unit {
  while pos.val < cs.length() && cs[pos.val] == ' ' {
    pos.val = pos.val + 1
  }
}

fn m_parse_primary(cs : Array[Char], pos : Ref[Int], ok : Ref[Bool]) -> Double {
  m_skip_ws(cs, pos)
  if pos.val >= cs.length() {
    ok.val = false
    return 0.0
  }
  let c = cs[pos.val]
  if c == '(' {
    pos.val = pos.val + 1
    let v = m_parse_expr(cs, pos, ok)
    m_skip_ws(cs, pos)
    if pos.val < cs.length() && cs[pos.val] == ')' {
      pos.val = pos.val + 1
      return v
    }
    ok.val = false
    return v
  }
  if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') {
    let sb = StringBuilder()
    while pos.val < cs.length() {
      let ch = cs[pos.val]
      if (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') {
        sb.write_char(ch.to_ascii_lowercase())
        pos.val = pos.val + 1
      } else {
        break
      }
    }
    let word = sb.to_string()
    if word == "pi" {
      return 3.141592653589793
    }
    ok.val = false
    return 0.0
  }
  let sb = StringBuilder()
  let mut dot = false
  let mut any = false
  while pos.val < cs.length() {
    let ch = cs[pos.val]
    if ch >= '0' && ch <= '9' {
      any = true
      sb.write_char(ch)
      pos.val = pos.val + 1
    } else if ch == '.' && !dot {
      dot = true
      sb.write_char(ch)
      pos.val = pos.val + 1
    } else {
      break
    }
  }
  if !any {
    ok.val = false
    return 0.0
  }
  match @demos.parse_double(sb.to_string()) {
    Some(v) => v
    None => {
      ok.val = false
      0.0
    }
  }
}

fn m_parse_factor(cs : Array[Char], pos : Ref[Int], ok : Ref[Bool]) -> Double {
  m_skip_ws(cs, pos)
  if pos.val < cs.length() {
    let c = cs[pos.val]
    if c == '-' {
      pos.val = pos.val + 1
      return -m_parse_factor(cs, pos, ok)
    } else if c == '+' {
      pos.val = pos.val + 1
      return m_parse_factor(cs, pos, ok)
    }
  }
  m_parse_primary(cs, pos, ok)
}

fn m_parse_term(cs : Array[Char], pos : Ref[Int], ok : Ref[Bool]) -> Double {
  let mut v = m_parse_factor(cs, pos, ok)
  while ok.val {
    m_skip_ws(cs, pos)
    if pos.val >= cs.length() { break }
    let op = cs[pos.val]
    if op != '*' && op != '/' { break }
    pos.val = pos.val + 1
    let rhs = m_parse_factor(cs, pos, ok)
    if op == '*' {
      v = v * rhs
    } else {
      if rhs.abs() < 0.0000000001 {
        ok.val = false
        return 0.0
      }
      v = v / rhs
    }
  }
  v
}

fn m_parse_expr(cs : Array[Char], pos : Ref[Int], ok : Ref[Bool]) -> Double {
  let mut v = m_parse_term(cs, pos, ok)
  while ok.val {
    m_skip_ws(cs, pos)
    if pos.val >= cs.length() { break }
    let op = cs[pos.val]
    if op != '+' && op != '-' { break }
    pos.val = pos.val + 1
    let rhs = m_parse_term(cs, pos, ok)
    if op == '+' {
      v = v + rhs
    } else {
      v = v - rhs
    }
  }
  v
}

fn eval_num_expr(s : String) -> Double? {
  if s.trim().to_owned().is_empty() { return None }
  let cs = s.to_array()
  let pos = Ref(0)
  let ok = Ref(true)
  let v = m_parse_expr(cs, pos, ok)
  m_skip_ws(cs, pos)
  if !ok.val || pos.val != cs.length() || v != v || v.abs() > 1000000000.0 {
    None
  } else {
    Some(v)
  }
}

fn set_days_value(m : Model, v : Double, now_s : Double) -> Model {
  if v < 0.0 || v > 100000.0 { return m }
  let days = v.round().clamp(min=1.0, max=365.0)
  if days == m.rules.archive_days { return m }
  let m1 = { ..m, rules: { ..m.rules, archive_days: days } }
  if m1.rules.auto_archive { apply_rules(m1, now_s) } else { m1 }
}

fn commit_days_edit(m : Model, now_s : Double) -> Model {
  match m.days_edit {
    None => m
    Some(draft) => {
      let next_focus = if m.focus_field == "days-edit" { "" } else { m.focus_field }
      let base = { ..m, days_edit: None, focus_field: next_focus }
      match eval_num_expr(draft) {
        Some(v) => set_days_value(base, v, now_s)
        None => with_toast(base, "Invalid number expression", now_s, false)
      }
    }
  }
}
