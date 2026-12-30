// Domain model types and pure workspace/database helpers (port of bui_notes.rs).

#derive(Eq)
enum Kind {
  Text
  H1
  H2
  H3
  Todo(Bool)
  Toggle(Bool)
  Bullet
  Number
  Quote
  Callout
  Code
  Divider
  Image
}

fn kind_class(k : Kind) -> String {
  match k {
    Text => "text"
    H1 => "h1"
    H2 => "h2"
    H3 => "h3"
    Todo(false) => "todo"
    Todo(true) => "todo done"
    Toggle(_) => "toggle"
    Bullet => "bullet"
    Number => "number"
    Quote => "quote"
    Callout => "callout"
    Code => "code"
    Divider => "divider"
    Image => "image"
  }
}

/// What Enter at the end of a block of this kind starts (upstream `Kind::next`).
fn kind_next(k : Kind) -> Kind {
  match k {
    Todo(_) => Todo(false)
    Bullet => Bullet
    Number => Number
    _ => Text
  }
}

/// A list kind: Enter on an empty one ends the list (upstream `Kind::listed`).
fn kind_listed(k : Kind) -> Bool {
  match k {
    Todo(_) | Bullet | Number | Toggle(_) | Quote | Callout => true
    _ => false
  }
}

fn kind_texty(k : Kind) -> Bool {
  !(k is Divider)
}

fn kind_placeholder(k : Kind) -> String {
  match k {
    H1 => "Heading 1"
    H2 => "Heading 2"
    H3 => "Heading 3"
    Todo(_) => "To-do"
    Toggle(_) => "Toggle"
    Bullet | Number => "List"
    Quote => "Quote"
    Callout => "Callout"
    Code => "Code"
    Image => "Add a caption"
    _ => "Type ‘/’ for commands"
  }
}

/// The slash menu entries: (sample kind, name, hint).
fn kind_specs() -> Array[(Kind, String, String)] {
  [
    (Text, "Text", "Just start writing"),
    (H1, "Heading 1", "Big section heading"),
    (H2, "Heading 2", "Medium section heading"),
    (H3, "Heading 3", "Small section heading"),
    (Todo(false), "To-do list", "Track tasks with a checkbox"),
    (Toggle(true), "Toggle list", "Hide what is indented under it"),
    (Bullet, "Bulleted list", "A simple bulleted list"),
    (Number, "Numbered list", "A list that counts"),
    (Quote, "Quote", "Set a quotation apart"),
    (Callout, "Callout", "Make writing stand out"),
    (Code, "Code", "A snippet in monospace"),
    (Divider, "Divider", "Separate sections"),
    (Image, "Image", "A placeholder with a caption"),
  ]
}

/// Menu display name for a kind by discriminant (upstream `turn_into` lookup).
fn kind_menu_name(k : Kind) -> String {
  match k {
    Text => "Text"
    H1 => "Heading 1"
    H2 => "Heading 2"
    H3 => "Heading 3"
    Todo(_) => "To-do list"
    Toggle(_) => "Toggle list"
    Bullet => "Bulleted list"
    Number => "Numbered list"
    Quote => "Quote"
    Callout => "Callout"
    Code => "Code"
    Divider => "Divider"
    Image => "Image"
  }
}

/// Markdown shortcut typed at the start of a Text block, returning `(kind, rest)`.
/// Trigger strings match upstream `shortcut` byte for byte (including trailing space).
fn apply_markdown_shortcut(text : String) -> (Kind, String)? {
  match text {
    "# " => Some((H1, ""))
    "## " => Some((H2, ""))
    "### " => Some((H3, ""))
    "- " | "* " => Some((Bullet, ""))
    "1. " => Some((Number, ""))
    "[] " | "[ ] " => Some((Todo(false), ""))
    "> " => Some((Quote, ""))
    "+ " => Some((Toggle(true), ""))
    "! " => Some((Callout, ""))
    "``` " => Some((Code, ""))
    "--- " => Some((Divider, ""))
    _ => None
  }
}

fn shortcut(text : String) -> Kind? {
  match apply_markdown_shortcut(text) {
    Some((k, _)) => Some(k)
    None => None
  }
}

fn lower_code(n : Int) -> Int {
  if n >= 65 && n <= 90 {
    n + 32
  } else {
    n
  }
}

/// Case-insensitive ASCII substring test (upstream `has`).
fn has_sub(hay : String, needle : String) -> Bool {
  let n = needle.length()
  if n == 0 {
    return true
  }
  let hchars = hay.to_array()
  let nchars = needle.to_array()
  let hn = hchars.length()
  if nchars.length() == 0 || hn < nchars.length() {
    return false
  }
  for start = 0; start + nchars.length() <= hn; start = start + 1 {
    let mut ok = true
    for j = 0; j < nchars.length(); j = j + 1 {
      if lower_code(hchars[start + j].to_int()) !=
        lower_code(nchars[j].to_int()) {
        ok = false
        break
      }
    }
    if ok {
      return true
    }
  }
  false
}

/// Case-insensitive codepoint order comparator (for `Sort::Name` on ASCII names).
fn str_case_cmp(a : String, b : String) -> Int {
  let ac = a.to_array()
  let bc = b.to_array()
  let n = ac.length().min(bc.length())
  for i = 0; i < n; i = i + 1 {
    let x = lower_code(ac[i].to_int())
    let y = lower_code(bc[i].to_int())
    if x < y {
      return -1
    }
    if x > y {
      return 1
    }
  }
  if ac.length() < bc.length() {
    -1
  } else if ac.length() > bc.length() {
    1
  } else {
    0
  }
}

/// Slash-menu matching KINDS indices for a block's text, or None when menu closed.
fn slash_items_for_text(text : String) -> Array[Int]? {
  if !text.has_prefix("/") {
    return None
  }
  let q = text[1:].to_owned()
  let specs = kind_specs()
  let out : Array[Int] = []
  for k = 0; k < specs.length(); k = k + 1 {
    if has_sub(specs[k].1, q) {
      out.push(k)
    }
  }
  Some(out)
}

fn slash_highlight(menu : Int, count : Int) -> Int {
  if count <= 0 {
    0
  } else {
    menu.min(count - 1).max(0)
  }
}

#derive(Eq)
struct Block {
  kind : Kind
  text : String
  indent : Int
}

fn blk(kind : Kind, text : String) -> Block {
  { kind, text, indent: 0 }
}

/// Blocks hidden under a closed toggle (more indented, right after it).
fn hidden_blocks(blocks : Array[Block]) -> Array[Bool] {
  let mut under : Int? = None
  let out : Array[Bool] = []
  for b in blocks {
    let d = under
    match d {
      Some(level) => {
        if b.indent > level {
          out.push(true)
          continue
        }
        under = None
      }
      None => ()
    }
    if b.kind == Toggle(false) {
      under = Some(b.indent)
    }
    out.push(false)
  }
  out
}

fn word_count(blocks : Array[Block]) -> Int {
  let mut total = 0
  for b in blocks {
    let mut in_word = false
    for c in b.text {
      let code = c.to_int()
      let ws = code == 32 || code == 9 || code == 10 || code == 13
      if ws {
        in_word = false
      } else if !in_word {
        in_word = true
        total = total + 1
      }
    }
  }
  total
}

#derive(Eq)
enum Status {
  StTodo
  StDoing
  StDone
}

fn all_statuses() -> Array[Status] {
  [StTodo, StDoing, StDone]
}

fn status_name(s : Status) -> String {
  match s {
    StTodo => "To do"
    StDoing => "Doing"
    StDone => "Done"
  }
}

fn status_index(s : Status) -> Int {
  match s {
    StTodo => 0
    StDoing => 1
    StDone => 2
  }
}

fn status_class(s : Status) -> String {
  match s {
    StTodo => "s-todo"
    StDoing => "s-doing"
    StDone => "s-done"
  }
}

fn status_from_index(i : Int) -> Status {
  match i {
    0 => StTodo
    1 => StDoing
    _ => StDone
  }
}

#derive(Eq)
struct Task {
  name : String
  status : Status
  estimate : Double
  tag : Int
}

#derive(Eq)
struct Tag {
  name : String
  color : Int
}

#derive(Eq)
enum DbView {
  VTable
  VBoard
}

#derive(Eq)
enum DbSort {
  SManual
  SName
  SStatus
  SEstimate
}

fn sort_index(s : DbSort) -> Int {
  match s {
    SManual => 0
    SName => 1
    SStatus => 2
    SEstimate => 3
  }
}

#derive(Eq)
struct Db {
  tasks : Array[Task]
  tags : Array[Tag]
  view : DbView
  sort : DbSort
  filter : Status?
}

/// The tasks shown, in order (upstream `Db::order`, stable deterministic sort).
fn db_order(db : Db) -> Array[Int] {
  let out : Array[Int] = []
  for i = 0; i < db.tasks.length(); i = i + 1 {
    let ok = match db.filter {
      Some(f) => db.tasks[i].status == f
      None => true
    }
    if ok {
      out.push(i)
    }
  }
  match db.sort {
    SManual => ()
    _ => {
      for i = 1; i < out.length(); i = i + 1 {
        let key = out[i]
        let mut j = i - 1
        while j >= 0 {
          let a = db.tasks[key]
          let b = db.tasks[out[j]]
          let less = match db.sort {
            SName => str_case_cmp(a.name, b.name) < 0
            SStatus => status_index(a.status) < status_index(b.status)
            SEstimate => a.estimate > b.estimate
            SManual => false
          }
          if !less {
            break
          }
          out[j + 1] = out[j]
          j = j - 1
        }
        out[j + 1] = key
      }
    }
  }
  out
}

fn estimate_sum(tasks : Array[Task], indices : Array[Int]) -> Double {
  let mut sum = 0.0
  for i in indices {
    sum = sum + tasks[i].estimate
  }
  sum
}

#derive(Eq)
enum Body {
  BodyBlocks(Array[Block])
  BodyDb(Db)
}

#derive(Eq)
struct Page {
  title : String
  icon : Int
  cover : Int
  parent : Int?
  children : Array[Int]
  fav : Bool
  body : Body
}

fn title_of(p : Page) -> String {
  if p.title.is_empty() {
    "Untitled"
  } else {
    p.title
  }
}

fn icon_specs() -> Array[(String, String)] {
  [
    ("◆", "Diamond"),
    ("●", "Dot"),
    ("▲", "Peak"),
    ("■", "Square"),
    ("★", "Star"),
    ("✱", "Spark"),
    ("☰", "Lines"),
    ("✎", "Pencil"),
  ]
}

/// Where a dragged page lands, by the row it is over.
#derive(Eq)
enum Drop {
  DropBefore(Int)
  DropInto(Int)
  DropAfter(Int)
}

#derive(Eq)
struct Space {
  pages : Array[Page]
  roots : Array[Int]
}

fn sp_blocks(sp : Space, p : Int) -> Array[Block] {
  if p < 0 || p >= sp.pages.length() {
    return []
  }
  match sp.pages[p].body {
    BodyBlocks(b) => b
    BodyDb(_) => []
  }
}

fn sp_map_page(sp : Space, p : Int, f : (Page) -> Page) -> Space {
  if p < 0 || p >= sp.pages.length() {
    return sp
  }
  let pages = sp.pages.copy()
  pages[p] = f(pages[p])
  { ..sp, pages: pages }
}

fn sp_edit_blocks(sp : Space, p : Int, f : (Array[Block]) -> Unit) -> Space {
  sp_map_page(sp, p, fn(pg) {
    match pg.body {
      BodyBlocks(bs) => {
        let c = bs.copy()
        f(c)
        { ..pg, body: BodyBlocks(c) }
      }
      BodyDb(_) => pg
    }
  })
}

fn sp_db(sp : Space, p : Int) -> Db? {
  if p < 0 || p >= sp.pages.length() {
    return None
  }
  match sp.pages[p].body {
    BodyDb(d) => Some(d)
    BodyBlocks(_) => None
  }
}

fn sp_update_db(sp : Space, p : Int, f : (Db) -> Db) -> Space {
  sp_map_page(sp, p, fn(pg) {
    match pg.body {
      BodyDb(d) => { ..pg, body: BodyDb(f(d)) }
      BodyBlocks(_) => pg
    }
  })
}

/// `p` is `of` or under it (with cycle guard).
fn sp_within(sp : Space, p0 : Int, of : Int) -> Bool {
  let mut p = p0
  let mut steps = 0
  let limit = sp.pages.length() + 1
  while steps < limit {
    if p < 0 || p >= sp.pages.length() {
      return false
    }
    if p == of {
      return true
    }
    match sp.pages[p].parent {
      Some(q) => p = q
      None => return false
    }
    steps = steps + 1
  }
  false
}

fn sp_siblings_copy(sp : Space, parent : Int?) -> Array[Int] {
  match parent {
    Some(q) =>
      if q >= 0 && q < sp.pages.length() {
        sp.pages[q].children.copy()
      } else {
        []
      }
    None => sp.roots.copy()
  }
}

fn sp_set_siblings(sp : Space, parent : Int?, list : Array[Int]) -> Space {
  match parent {
    Some(q) => sp_map_page(sp, q, fn(pg) { { ..pg, children: list } })
    None => { ..sp, roots: list }
  }
}

/// Moves `p` to where `to` says (never into itself or its own subtree).
fn sp_move_page(sp : Space, p : Int, to : Drop) -> Space {
  let t = match to {
    DropBefore(t) | DropInto(t) | DropAfter(t) => t
  }
  if p < 0 || p >= sp.pages.length() || t < 0 || t >= sp.pages.length() {
    return sp
  }
  if sp_within(sp, t, p) {
    return sp
  }
  let old_parent = sp.pages[p].parent
  let rest = sp_siblings_copy(sp, old_parent).filter(fn(c : Int) { c != p })
  let mut s1 = sp_set_siblings(sp, old_parent, rest)
  let pair = match to {
    DropInto(q) => (Some(q), s1.pages[q].children.length())
    _ => {
      let tp = s1.pages[t].parent
      let sibs = sp_siblings_copy(s1, tp)
      let mut k = 0
      for i = 0; i < sibs.length(); i = i + 1 {
        if sibs[i] == t {
          k = i
        }
      }
      let after = match to {
        DropAfter(_) => 1
        _ => 0
      }
      (tp, k + after)
    }
  }
  let (parent, at) = pair
  let sibs2 = sp_siblings_copy(s1, parent)
  let at_clamped = at.clamp(min=0, max=sibs2.length())
  sibs2.insert(at_clamped, p)
  s1 = sp_set_siblings(s1, parent, sibs2)
  s1 = sp_map_page(s1, p, fn(pg) { { ..pg, parent: parent } })
  s1
}

fn sp_add_page(sp : Space, parent : Int?) -> (Space, Int) {
  let id = sp.pages.length()
  let icons_len = icon_specs().length()
  let pg : Page = {
    title: "",
    icon: id % icons_len,
    cover: 0x5a7db8,
    parent,
    children: [],
    fav: false,
    body: BodyBlocks([blk(Text, "")]),
  }
  let pages = sp.pages.copy()
  pages.push(pg)
  let mut s1 : Space = { ..sp, pages: pages }
  let sibs = sp_siblings_copy(s1, parent)
  sibs.push(id)
  s1 = sp_set_siblings(s1, parent, sibs)
  (s1, id)
}

/// The pages from the root to `p` (inclusive).
fn sp_trail(sp : Space, p : Int) -> Array[Int] {
  let t : Array[Int] = []
  let mut cur = p
  let mut steps = 0
  let limit = sp.pages.length() + 1
  while cur >= 0 && cur < sp.pages.length() && steps < limit {
    t.push(cur)
    match sp.pages[cur].parent {
      Some(q) => cur = q
      None => break
    }
    steps = steps + 1
  }
  let out : Array[Int] = []
  for i = t.length() - 1; i >= 0; i = i - 1 {
    out.push(t[i])
  }
  out
}

/// Drop target by vertical fraction `f` inside a row (upstream `page_drop`).
fn page_drop_for_fraction(f : Double, target : Int) -> Drop {
  if f < 0.3 {
    DropBefore(target)
  } else if f > 0.7 {
    DropAfter(target)
  } else {
    DropInto(target)
  }
}
