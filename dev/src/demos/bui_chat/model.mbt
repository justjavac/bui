// BUI Chat model: pure data, state transitions, split tree, region geometry and
// virtual-clock event queue (port of upstream_bui/demos/src/bin/bui_chat.rs).

#derive(Eq)
priv enum Status {
  Online
  Idle
  Busy
  Offline
}

fn status_name(s : Status) -> String {
  match s {
    Status::Online => "Online"
    Status::Idle => "Idle"
    Status::Busy => "Do not disturb"
    Status::Offline => "Offline"
  }
}

fn status_hex(s : Status) -> String {
  match s {
    Status::Online => "#43b581"
    Status::Idle => "#faa61a"
    Status::Busy => "#f04747"
    Status::Offline => "#747f8d"
  }
}

fn status_from_name(n : String) -> Status? {
  match n {
    "Online" => Some(Status::Online)
    "Idle" => Some(Status::Idle)
    "Do not disturb" => Some(Status::Busy)
    "Offline" => Some(Status::Offline)
    _ => None
  }
}

fn status_all() -> Array[Status] {
  [Status::Online, Status::Idle, Status::Busy, Status::Offline]
}

#derive(Eq)
priv enum ChanKind {
  TextKind
  VoiceKind
}

#derive(Eq)
priv struct Reaction {
  emoji : String
  count : Int
  mine : Bool
}

#derive(Eq)
priv struct Line {
  id : Int
  author : Int
  text : String
  at : Int
  reactions : Array[Reaction]
  reply_to : Int?
  thread : Array[Line]
}

#derive(Eq)
priv struct Channel {
  name : String
  kind : ChanKind
  category : String
  topic : String
  lines : Array[Line]
  unread : Int
  mentions : Int
  voice : Array[Int]
}

#derive(Eq)
priv struct Server {
  name : String
  glyph : String
  color : String
  channels : Array[Channel]
}

#derive(Eq)
priv struct Member {
  name : String
  color : String
  status : Status
  role : String
  volume : Double
}

#derive(Eq)
priv struct Settings {
  compact : Bool
  avatars : Bool
  show_ids : Bool
  accent : Int
  scale : Double
}

#derive(Eq)
priv enum EditorKind {
  ChannelsEd
  ChatEd
  MembersEd
  SettingsEd
}

fn editor_name(ed : EditorKind) -> String {
  match ed {
    EditorKind::ChannelsEd => "Channels"
    EditorKind::ChatEd => "Chat"
    EditorKind::MembersEd => "Members"
    EditorKind::SettingsEd => "Settings"
  }
}

#derive(Eq)
priv enum Axis {
  AxisV
  AxisH
}

#derive(Eq)
priv enum Split {
  Leaf(Int)
  Branch(Axis, Double, Split, Split)
}

#derive(Eq)
priv struct AreaState {
  key : Int
  editor : EditorKind
  toolbar_hidden : Bool
  sidebar_hidden : Bool
}

#derive(Eq)
priv struct SplitDrag {
  path : Array[Int]
  start_pos : Double
  start_factor : Double
  span : Double
}

#derive(Eq)
priv enum PendingKind {
  Answer(Int, Int, Int)
  ChatterTick
}

#derive(Eq)
priv struct PendingEvent {
  due_s : Double
  start_s : Double
  kind : PendingKind
}

priv struct RectBox {
  x : Double
  y : Double
  w : Double
  h : Double
}

fn rect_box(x : Double, y : Double, w : Double, h : Double) -> RectBox {
  { x, y, w, h }
}

priv struct DividerInfo {
  path : Array[Int]
  axis : Axis
  factor : Double
  hit : RectBox
  span : Double
}

priv struct RegionSpec {
  kind : String
  side : String
  size : Double
  overlap : Bool
  hidden : Bool
}

priv struct PlacedRegion {
  kind : String
  rect : RectBox
  overlap : Bool
}

#derive(Eq)
priv struct Model {
  servers : Array[Server]
  members : Array[Member]
  area_channels : Array[(Int, (Int, Int))]
  active : (Int, Int)
  focus_area : Int?
  area_states : Array[AreaState]
  split : Split
  next_area_key : Int
  maximized : Int?
  drag_split : SplitDrag?
  replying : Int?
  thread : Int?
  drafts : Array[(Int, String)]
  sent : Int
  my_stack : Array[(Int, Int, Int)]
  pending : Array[PendingEvent]
  answered : Int
  chatter : Int
  next_id : Int
  settings : Settings
  in_voice : (Int, Int)?
  muted : Bool
  deafened : Bool
  show_settings : Bool
  member_filter : String
  name_draft : String
  folded_cats : Array[(Int, String)]
  settings_shut : Array[Bool]
  picker : Int?
  toast : (String, Double)?
  editing_field : String
  hover_line : Int?
  hover_w : String
  press_w : String
  editor_menu_for : Int?
  scroll_up : Array[(Int, Int)]
  scale_drag : (Double, Double)?
  now_s : Double
  win_w : Double
  win_h : Double
}

fn accents() -> Array[(String, String)] {
  [
    ("Blender blue", "#4772b3"),
    ("Orange", "#e3913c"),
    ("Green", "#43b581"),
    ("Purple", "#9a6ee0"),
  ]
}

fn emoji_list() -> Array[String] {
  ["👍", "🔥", "😂", "🎉", "👀", "✔"]
}

fn answers() -> Array[(Int, String)] {
  [
    (1, "oh nice, on it"),
    (2, "makes sense to me 👍"),
    (9, "can you drop the file in the share?"),
    (6, "looks great already"),
    (4, "noted, I'll add it to the dailies list"),
    (3, "ha, same thought"),
  ]
}

fn chatter_list() -> Array[(Int, Int, Int, String)] {
  [
    (0, 1, 5, "waterfall v2 with more spray, 240 frames"),
    (1, 0, 6, "tip: use a Merge by Distance after the instance realize"),
    (2, 0, 11, "@you festival tickets are on sale!"),
    (0, 2, 10, "✔ nightly #1843 passed"),
    (3, 0, 9, "rain tomorrow, ride moved to Sunday"),
  ]
}

fn member_palette() -> Array[String] {
  [
    "#e3913c", "#5aa0e0", "#43b581", "#b38fe0", "#e06b8f", "#e0c35a", "#5ae0c8", "#e07a5a",
    "#8fb3e0", "#a0e05a",
  ]
}

fn clock_min(now_s : Double) -> Int {
  581 + (now_s / 60.0).to_int()
}

fn hhmm(m : Int) -> String {
  @demos.fmt_int_pad(m / 60 % 24, 2) + ":" + @demos.fmt_int_pad(m % 60, 2)
}

fn take_chars(s : String, n : Int) -> String {
  let mut out = ""
  let mut i = 0
  for c in s {
    if i >= n {
      break
    }
    out = out + c.to_string()
    i = i + 1
  }
  out
}

fn initial_upper(name : String) -> String {
  for c in name {
    return c.to_ascii_uppercase().to_string()
  }
  ""
}

fn make_line(
  author : Int,
  text : String,
  at : Int,
  reacts : Array[(String, Int)],
  first : Int,
  idx : Int
) -> Line {
  let rs : Array[Reaction] = []
  for r in reacts {
    rs.push({ emoji: r.0, count: r.1, mine: false })
  }
  {
    id: first + idx,
    author,
    text,
    at,
    reactions: rs,
    reply_to: None,
    thread: [],
  }
}

type SeedSpec = (Int, String, Int, Array[(String, Int)])

fn seed_lines(seed : Array[SeedSpec], first : Int) -> Array[Line] {
  let out : Array[Line] = []
  for i = 0; i < seed.length(); i = i + 1 {
    let s = seed[i]
    out.push(make_line(s.0, s.1, s.2, s.3, first, i))
  }
  out
}

fn text_chan(
  name : String,
  category : String,
  topic : String,
  seed : Array[SeedSpec],
  first : Int
) -> Channel {
  {
    name,
    kind: ChanKind::TextKind,
    category,
    topic,
    lines: seed_lines(seed, first),
    unread: 0,
    mentions: 0,
    voice: [],
  }
}

fn voice_chan(name : String, who : Array[Int]) -> Channel {
  {
    name,
    kind: ChanKind::VoiceKind,
    category: "Voice",
    topic: "",
    lines: [],
    unread: 0,
    mentions: 0,
    voice: who,
  }
}

fn community() -> Array[Server] {
  let mut general = text_chan("general", "Studio", "Everything Lumen. Be kind, post renders.", [
    (2, "morning all ☕ farm is back online, queue is empty", 520, [("👍", 4)]),
    (1, "finally! I have 40 frames of shot 052 waiting", 523, []),
    (1, "rendering now", 523, [("🔥", 2)]),
    (4, "reminder: dailies at 16:00 in screening room B", 540, [("👀", 3)]),
    (9, "is anyone else seeing the viewport stutter with the new driver?", 561, []),
    (2, "yes, roll back to the previous one for now. I'll pin it in #pipeline", 563, [("✔", 5)]),
    (6, "new tileable concrete set is in the library, 8K", 570, [("🎉", 6), ("🔥", 3)]),
    (3, "the rig review moved to 11:00 btw", 575, []),
    (1, "@you can you check the rim light on 052 when you're in?", 579, []),
  ], 1)
  general = {
    ..general,
    lines: with_thread_seed(general.lines, 6, seed_lines([
      (9, "rolled back, smooth again. thanks!", 566, [("👍", 1)]),
      (5, "same here on the FX boxes", 568, []),
      (2, "I'll update the install script", 569, []),
    ], 900)),
    unread: 3,
    mentions: 1,
  }
  let renders = text_chan("renders", "Studio", "Post your frames. Critique welcome, be specific.", [
    (6, "lookdev turntable for the lantern, v3", 480, [("🔥", 5)]),
    (7, "lovely. the glass reads a touch green under AgX", 486, []),
    (6, "good eye, fixed the IOR tint", 501, [("👍", 2)]),
    (5, "first pass of the waterfall sim, 240 frames", 550, [("🎉", 4), ("👀", 2)]),
  ], 20)
  let pipeline = text_chan("pipeline", "Studio", "Tools, builds, the farm. Bot posts here.", [
    (10, "✔ nightly #1842 passed in 14m 08s", 506, []),
    (2, "pinned: driver 551.23 is the good one, avoid 560.x", 564, [("✔", 7)]),
    (10, "farm: 24/24 nodes online, queue 0", 571, []),
  ], 40)
  let random = text_chan("random", "Off topic", "Cats, coffee, cameras.", [
    (9, "my cat walked over the keyboard and keyed a whole animation", 512, [("😂", 9)]),
    (1, "honestly better timing than my last one", 513, [("😂", 6)]),
    (11, "lunch: thai downstairs?", 555, [("👍", 3)]),
  ], 60)
  let jobs = text_chan("jobs-board", "Off topic", "Who is hiring, who is available.", [
    (4, "we're looking for a freelance compositor for 3 weeks in December", 400, [("👀", 4)]),
  ], 80)
  let studio : Server = {
    name: "Lumen Studio",
    glyph: "L",
    color: "#e3913c",
    channels: [
      general,
      renders,
      pipeline,
      random,
      jobs,
      voice_chan("Lighting sync", [1, 2, 9]),
      voice_chan("Quiet room", []),
    ],
  }
  let mut nodes = text_chan("node-wrangling", "Learn", "Geometry and shader nodes: questions and tricks.", [
    (3, "how do I scatter only on upward faces?", 300, []),
    (6, "compare the face normal's Z with 0.7 and use that as the selection", 304, [("✔", 3)]),
    (3, "perfect, thank you", 306, [("👍", 1)]),
  ], 100)
  nodes = { ..nodes, unread: 2 }
  let blender_club : Server = {
    name: "Nodes Club",
    glyph: "N",
    color: "#5aa0e0",
    channels: [
      nodes,
      text_chan("showcase", "Learn", "Share what you made.", [
        (9, "procedural brick wall, all nodes, no textures", 330, [("🔥", 12)]),
      ], 120),
      voice_chan("Study hall", [3, 6]),
    ],
  }
  let mut lounge = text_chan("lounge", "Hangout", "The couch.", [
    (8, "anyone up for the film festival on the 14th?", 200, [("🎉", 2)]),
    (11, "I'm in!", 210, []),
  ], 140)
  lounge = { ..lounge, unread: 5, mentions: 2 }
  let friends : Server = {
    name: "Weekend Crew",
    glyph: "W",
    color: "#43b581",
    channels: [lounge, voice_chan("Couch", [8])],
  }
  let bikes : Server = {
    name: "Spokes",
    glyph: "S",
    color: "#e06b8f",
    channels: [
      text_chan("saturday-ride", "Rides", "Routes, times, coffee stops.", [
        (9, "62 km loop, meet at the bakery 8:00", 150, [("👍", 6)]),
      ], 160),
    ],
  }
  [studio, blender_club, friends, bikes]
}

fn with_thread_seed(lines : Array[Line], line_id : Int, th : Array[Line]) -> Array[Line] {
  let out : Array[Line] = []
  for l in lines {
    if l.id == line_id {
      out.push({ ..l, thread: th })
    } else {
      out.push(l)
    }
  }
  out
}

fn initial_members() -> Array[Member] {
  let seeds : Array[(String, String, Status, String)] = [
    ("you", "#e3913c", Status::Online, "Lighting"),
    ("Ana", "#5aa0e0", Status::Online, "Lighting"),
    ("Jonas", "#43b581", Status::Online, "Pipeline"),
    ("Kenji", "#b38fe0", Status::Idle, "Rigging"),
    ("Priya", "#e06b8f", Status::Online, "Production"),
    ("Tomas", "#e0c35a", Status::Busy, "FX"),
    ("Yuki", "#5ae0c8", Status::Online, "Texturing"),
    ("Omar", "#e07a5a", Status::Idle, "Color"),
    ("Lena", "#8fb3e0", Status::Offline, "Guest"),
    ("Sam", "#a0e05a", Status::Online, "Animation"),
    ("Bot", "#9aa4b0", Status::Online, "Bot"),
    ("Mo", "#e05a9e", Status::Offline, "Editorial"),
  ]
  let out : Array[Member] = []
  for s in seeds {
    out.push({ name: s.0, color: s.1, status: s.2, role: s.3, volume: 1.0 })
  }
  out
}

fn init_model() -> Model {
  let m : Model = {
    servers: community(),
    members: initial_members(),
    area_channels: [],
    active: (0, 0),
    focus_area: None,
    area_states: [
      { key: 1, editor: EditorKind::ChannelsEd, toolbar_hidden: false, sidebar_hidden: false },
      { key: 2, editor: EditorKind::ChatEd, toolbar_hidden: false, sidebar_hidden: false },
      { key: 3, editor: EditorKind::MembersEd, toolbar_hidden: false, sidebar_hidden: false },
    ],
    split: Branch(AxisV, 0.22, Leaf(1), Branch(AxisV, 0.78, Leaf(2), Leaf(3))),
    next_area_key: 4,
    maximized: None,
    drag_split: None,
    replying: None,
    thread: None,
    drafts: [],
    sent: 0,
    my_stack: [],
    pending: [{ due_s: 12.0, start_s: 0.0, kind: PendingKind::ChatterTick }],
    answered: 0,
    chatter: 0,
    next_id: 1000,
    settings: { compact: false, avatars: true, show_ids: false, accent: 0, scale: 1.0 },
    in_voice: Some((0, 5)),
    muted: false,
    deafened: false,
    show_settings: false,
    member_filter: "",
    name_draft: "you",
    folded_cats: [],
    settings_shut: [false, false],
    picker: None,
    toast: None,
    editing_field: "",
    hover_line: None,
    hover_w: "",
    press_w: "",
    editor_menu_for: None,
    scroll_up: [],
    scale_drag: None,
    now_s: 0.0,
    win_w: 1440.0,
    win_h: 860.0,
  }
  open_channel(m, (0, 0))
}

// ---- lookups & immutable helpers --------------------------------------------

fn area_id(id : String, k : Int) -> String {
  if k == 0 {
    id
  } else {
    id + "-" + k.to_string()
  }
}

fn get_channel(m : Model, s : Int, c : Int) -> Channel {
  let si = s.clamp(min=0, max=m.servers.length() - 1)
  let chs = m.servers[si].channels
  chs[c.clamp(min=0, max=chs.length() - 1)]
}

fn update_channel(
  m : Model,
  s : Int,
  c : Int,
  f : (Channel) -> Channel
) -> Model {
  if s < 0 || s >= m.servers.length() {
    return m
  }
  let chs = m.servers[s].channels
  if c < 0 || c >= chs.length() {
    return m
  }
  let srvs = m.servers.copy()
  let nch = chs.copy()
  nch[c] = f(chs[c])
  srvs[s] = { ..srvs[s], channels: nch }
  { ..m, servers: srvs }
}

fn find_top_line(lines : Array[Line], id : Int) -> Line? {
  for l in lines {
    if l.id == id {
      return Some(l)
    }
  }
  None
}

fn map_line_in(ch : Channel, id : Int, f : (Line) -> Line) -> Channel {
  let ls = ch.lines.copy()
  for i = 0; i < ls.length(); i = i + 1 {
    if ls[i].id == id {
      ls[i] = f(ls[i])
      return { ..ch, lines: ls }
    }
    let th = ls[i].thread
    for j = 0; j < th.length(); j = j + 1 {
      if th[j].id == id {
        let nth = th.copy()
        nth[j] = f(th[j])
        ls[i] = { ..ls[i], thread: nth }
        return { ..ch, lines: ls }
      }
    }
  }
  ch
}

fn append_line(ch : Channel, line : Line, thread_id : Int?) -> Channel {
  let ls = ch.lines.copy()
  match thread_id {
    Some(tid) => {
      for i = 0; i < ls.length(); i = i + 1 {
        if ls[i].id == tid {
          let th = ls[i].thread.copy()
          th.push(line)
          ls[i] = { ..ls[i], thread: th }
          return { ..ch, lines: ls }
        }
      }
      ls.push(line)
      { ..ch, lines: ls }
    }
    None => {
      ls.push(line)
      { ..ch, lines: ls }
    }
  }
}

fn pair_lookup(pairs : Array[(Int, Int)], key : Int, default_v : Int) -> Int {
  for p in pairs {
    if p.0 == key {
      return p.1
    }
  }
  default_v
}

fn upsert_int_str(pairs : Array[(Int, String)], key : Int, val : String) -> Array[(Int, String)] {
  let out : Array[(Int, String)] = []
  let mut found = false
  for p in pairs {
    if p.0 == key {
      out.push((key, val))
      found = true
    } else {
      out.push(p)
    }
  }
  if !found {
    out.push((key, val))
  }
  out
}

fn lookup_int_str(pairs : Array[(Int, String)], key : Int) -> String {
  for p in pairs {
    if p.0 == key {
      return p.1
    }
  }
  ""
}

fn upsert_area_chan(
  pairs : Array[(Int, (Int, Int))],
  key : Int,
  val : (Int, Int)
) -> Array[(Int, (Int, Int))] {
  let out : Array[(Int, (Int, Int))] = []
  let mut found = false
  for p in pairs {
    if p.0 == key {
      out.push((key, val))
      found = true
    } else {
      out.push(p)
    }
  }
  if !found {
    out.push((key, val))
  }
  out
}

fn channel_of_area(m : Model, area_key : Int?) -> (Int, Int) {
  match area_key {
    Some(k) =>
      for p in m.area_channels {
        if p.0 == k {
          return p.1
        }
      }
    None => ()
  }
  m.active
}

fn area_state_of(m : Model, key : Int) -> AreaState {
  for a in m.area_states {
    if a.key == key {
      return a
    }
  }
  { key, editor: EditorKind::ChatEd, toolbar_hidden: false, sidebar_hidden: false }
}

// ---- area actions -----------------------------------------------------------

fn open_channel(m : Model, at : (Int, Int)) -> Model {
  let ac = match m.focus_area {
    Some(a) => upsert_area_chan(m.area_channels, a, at)
    None => m.area_channels
  }
  let m1 = update_channel({ ..m, active: at }, at.0, at.1, fn(ch) {
    { ..ch, unread: 0, mentions: 0 }
  })
  let is_voice = get_channel(m1, at.0, at.1).kind == ChanKind::VoiceKind
  let iv = if is_voice { Some(at) } else { m1.in_voice }
  {
    ..m1,
    area_channels: ac,
    in_voice: iv,
    replying: None,
    thread: None,
    show_settings: false,
    scroll_up: [],
  }
}

fn take_area(m : Model, area_key : Int) -> Model {
  let at = channel_of_area(m, Some(area_key))
  {
    ..m,
    focus_area: Some(area_key),
    area_channels: upsert_area_chan(m.area_channels, area_key, at),
    active: at,
  }
}

fn step_channel(m : Model, down : Bool) -> Model {
  let (s, c) = m.active
  if s < 0 || s >= m.servers.length() {
    return m
  }
  let n = m.servers[s].channels.length()
  if n == 0 {
    return m
  }
  let next = if down { (c + 1) % n } else { (c + n - 1) % n }
  open_channel(m, (s, next))
}

fn toggle_reaction_line(l : Line, emoji : String) -> Line {
  let rs = l.reactions.copy()
  let mut found = -1
  for i = 0; i < rs.length(); i = i + 1 {
    if rs[i].emoji == emoji {
      found = i
      break
    }
  }
  if found < 0 {
    rs.push({ emoji, count: 1, mine: true })
  } else {
    let r = rs[found]
    let mine2 = !r.mine
    let cnt = if mine2 { r.count + 1 } else { r.count - 1 }
    if cnt == 0 {
      let _ = rs.remove(found)
    } else {
      rs[found] = { emoji, count: cnt, mine: mine2 }
    }
  }
  { ..l, reactions: rs }
}

fn react_at(m : Model, at : (Int, Int), id : Int, emoji : String) -> Model {
  let m1 = update_channel(m, at.0, at.1, fn(ch) {
    map_line_in(ch, id, fn(l) { toggle_reaction_line(l, emoji) })
  })
  { ..m1, picker: None }
}

fn toggle_picker(m : Model, id : Int) -> Model {
  let p = if m.picker == Some(id) { None } else { Some(id) }
  { ..m, picker: p }
}

fn post_message(m : Model, at : (Int, Int), text : String, now_s : Double) -> Model {
  let t = text.trim().to_owned()
  if t.length() == 0 {
    return { ..m, now_s: now_s }
  }
  let id = m.next_id
  let line : Line = {
    id,
    author: 0,
    text: t,
    at: clock_min(now_s),
    reactions: [],
    reply_to: m.replying,
    thread: [],
  }
  let tid = m.thread
  let m1 = update_channel(m, at.0, at.1, fn(ch) { append_line(ch, line, tid) })
  let st = m1.my_stack.copy()
  st.push((at.0, at.1, id))
  let pend = m1.pending.copy()
  if get_channel(m1, at.0, at.1).kind == ChanKind::TextKind {
    let mut pend_n = 0
    for ev in m1.pending {
      match ev.kind {
        PendingKind::Answer(_, _, _) => pend_n = pend_n + 1
        PendingKind::ChatterTick => ()
      }
    }
    let aidx = (m1.answered + pend_n) % answers().length()
    pend.push({
      due_s: now_s + 1.6,
      start_s: now_s,
      kind: PendingKind::Answer(aidx, at.0, at.1),
    })
  }
  {
    ..m1,
    next_id: m1.next_id + 1,
    replying: None,
    my_stack: st,
    pending: pend,
    sent: m1.sent + 1,
    now_s: now_s,
  }
}

fn unsend_last(m : Model, now_s : Double) -> Model {
  let st = m.my_stack.copy()
  match st.pop() {
    None => { ..m, now_s: now_s }
    Some(e) => {
      let (s, c, lid) = e
      let m1 = update_channel(m, s, c, fn(ch) {
        let out : Array[Line] = []
        for l in ch.lines {
          if l.id != lid {
            out.push({ ..l, thread: l.thread.filter(fn(t) { t.id != lid }) })
          }
        }
        { ..ch, lines: out }
      })
      {
        ..m1,
        my_stack: st,
        toast: Some(("Message deleted", now_s)),
        now_s: now_s,
      }
    }
  }
}

fn fire_pending(m : Model, ev : PendingEvent, now_s : Double) -> Model {
  match ev.kind {
    PendingKind::Answer(aidx, cs, cc) => {
      let ans = answers()
      let pair = ans[aidx % ans.length()]
      let who = pair.0
      let text = pair.1
      let line : Line = {
        id: m.next_id,
        author: who,
        text,
        at: clock_min(now_s),
        reactions: [],
        reply_to: None,
        thread: [],
      }
      let tid = m.thread
      let m1 = update_channel(m, cs, cc, fn(ch) { append_line(ch, line, tid) })
      { ..m1, answered: m1.answered + 1, next_id: m1.next_id + 1 }
    }
    PendingKind::ChatterTick => {
      let tbl = chatter_list()
      let item = tbl[m.chatter % tbl.length()]
      let (cs, cc, author, text) = item
      let line : Line = {
        id: m.next_id,
        author,
        text,
        at: clock_min(now_s),
        reactions: [],
        reply_to: None,
        thread: [],
      }
      let mut shown = m.active == (cs, cc)
      for p in m.area_channels {
        if p.1 == (cs, cc) {
          shown = true
        }
      }
      let is_ment = text.contains("@you")
      let m1 = update_channel(m, cs, cc, fn(ch) {
        let ch2 = append_line(ch, line, None)
        if shown {
          ch2
        } else {
          {
            ..ch2,
            unread: ch2.unread + 1,
            mentions: ch2.mentions + (if is_ment { 1 } else { 0 }),
          }
        }
      })
      let pend = m1.pending.copy()
      pend.push({ due_s: now_s + 12.0, start_s: now_s, kind: PendingKind::ChatterTick })
      {
        ..m1,
        chatter: m1.chatter + 1,
        next_id: m1.next_id + 1,
        pending: pend,
      }
    }
  }
}

fn tick_to(m : Model, now_s : Double) -> Model {
  let mut cur = { ..m, now_s: now_s }
  let mut steps = 0
  while steps < 64 {
    steps = steps + 1
    let due : Array[PendingEvent] = []
    let keep : Array[PendingEvent] = []
    for ev in cur.pending {
      if ev.due_s <= now_s {
        due.push(ev)
      } else {
        keep.push(ev)
      }
    }
    if due.length() == 0 {
      break
    }
    cur = { ..cur, pending: keep }
    for ev in due {
      cur = fire_pending(cur, ev, now_s)
    }
  }
  match cur.toast {
    Some(pair) =>
      if now_s - pair.1 > 4.0 {
        { ..cur, toast: None }
      } else {
        cur
      }
    None => cur
  }
}

fn typing_label(m : Model, at : (Int, Int), now_s : Double) -> String? {
  let mut found : Int? = None
  for ev in m.pending {
    match ev.kind {
      PendingKind::Answer(aidx, cs, cc) => {
        let who = answers()[aidx % answers().length()].0
        if cs == at.0 && cc == at.1 && ev.start_s <= now_s && now_s < ev.due_s {
          found = Some(who)
        }
      }
      PendingKind::ChatterTick => ()
    }
  }
  match found {
    Some(w) => Some(m.members[w].name + " is typing…")
    None => None
  }
}

fn toggle_cat_fold(m : Model, server : Int, cat : String) -> Model {
  let mut has = false
  let out : Array[(Int, String)] = []
  for p in m.folded_cats {
    if p.0 == server && p.1 == cat {
      has = true
    } else {
      out.push(p)
    }
  }
  if !has {
    out.push((server, cat))
  }
  { ..m, folded_cats: out }
}

fn is_cat_folded(m : Model, server : Int, cat : String) -> Bool {
  for p in m.folded_cats {
    if p.0 == server && p.1 == cat {
      return true
    }
  }
  false
}

fn voice_level(
  member_idx : Int,
  volume : Double,
  muted : Bool,
  deafened : Bool,
  t : Double
) -> Double {
  let silent = (member_idx == 0 && muted) || deafened
  if silent {
    return 0.0
  }
  let phase = member_idx.to_double() * 1.7
  let base = @math.sin(t * 1.3 + phase) * 0.5 + 0.5
  let lvl = base * base * base * (0.6 + 0.4 * @math.sin(t * 9.0 + phase * 3.0).abs())
  let scaled = lvl * (if member_idx == 0 { 1.0 } else { volume })
  scaled.clamp(min=0.0, max=1.0)
}

// ---- keyboard ---------------------------------------------------------------

fn first_chat_area(m : Model) -> Int? {
  for a in m.area_states {
    if a.editor == EditorKind::ChatEd && leaf_keys(m.split).contains(a.key) {
      return Some(a.key)
    }
  }
  None
}

fn shortcut_area(m : Model) -> Int? {
  match m.focus_area {
    Some(k) => if leaf_keys(m.split).contains(k) { Some(k) } else { first_chat_area(m) }
    None => first_chat_area(m)
  }
}

fn handle_key(m : Model, k : @common.Keyboard, now_s : Double) -> Model {
  if m.editing_field != "" {
    return m
  }
  let key = k.key()
  let code = k.code()
  if k.alt_key() && (key == "Up" || code == "Up") {
    return step_channel(m, false)
  }
  if k.alt_key() && (key == "Down" || code == "Down") {
    return step_channel(m, true)
  }
  if k.ctrl_key() && (key == "z" || key == "Z" || code == "z" || code == "KeyZ") {
    return unsend_last(m, now_s)
  }
  if key == "Escape" || code == "Escape" {
    if m.replying is Some(_) {
      return { ..m, replying: None }
    } else if m.thread is Some(_) {
      return { ..m, thread: None }
    } else if m.picker is Some(_) {
      return { ..m, picker: None }
    } else if m.maximized is Some(_) {
      return { ..m, maximized: None }
    } else if m.editor_menu_for is Some(_) {
      return { ..m, editor_menu_for: None }
    } else if m.show_settings {
      return { ..m, show_settings: false }
    }
    return m
  }
  if k.ctrl_key() && (key == "space" || key == " ") {
    match shortcut_area(m) {
      Some(a) => return toggle_maximize(m, a)
      None => return m
    }
  }
  if !k.ctrl_key() && !k.alt_key() && (key == "n" || key == "N") {
    match shortcut_area(m) {
      Some(a) => {
        let st = area_state_of(m, a)
        return update_area_state(m, a, { ..st, sidebar_hidden: !st.sidebar_hidden })
      }
      None => return m
    }
  }
  m
}

// ---- split tree ---------------------------------------------------------------

fn leaf_keys(t : Split) -> Array[Int] {
  match t {
    Leaf(k) => [k]
    Branch(_, _, a, b) => leaf_keys(a) + leaf_keys(b)
  }
}

fn update_area_state(m : Model, key : Int, ns : AreaState) -> Model {
  let out : Array[AreaState] = []
  for a in m.area_states {
    if a.key == key {
      out.push(ns)
    } else {
      out.push(a)
    }
  }
  { ..m, area_states: out }
}

fn split_leaf_tree(
  t : Split,
  target : Int,
  axis : Axis,
  factor : Double,
  new_key : Int
) -> Split {
  match t {
    Leaf(k) =>
      if k == target {
        Branch(axis, factor, Leaf(k), Leaf(new_key))
      } else {
        t
      }
    Branch(ax, fac, a, b) =>
      Branch(
        ax,
        fac,
        split_leaf_tree(a, target, axis, factor, new_key),
        split_leaf_tree(b, target, axis, factor, new_key),
      )
  }
}

fn remove_leaf_tree(t : Split, target : Int) -> Split {
  match t {
    Leaf(_) => t
    Branch(ax, fac, a, b) => {
      let mut handled : Split? = None
      match a {
        Leaf(k) => if k == target { handled = Some(b) }
        Branch(_, _, _, _) => ()
      }
      match b {
        Leaf(k) =>
          if k == target {
            return a
          }
        Branch(_, _, _, _) => ()
      }
      match handled {
        Some(r) => r
        None =>
          Branch(
            ax,
            fac,
            remove_leaf_tree(a, target),
            remove_leaf_tree(b, target),
          )
      }
    }
  }
}

fn set_factor_at(t : Split, path : Array[Int], depth : Int, f : Double) -> Split {
  match t {
    Leaf(k) => Leaf(k)
    Branch(ax, fac, a, b) =>
      if depth >= path.length() {
        Branch(ax, f, a, b)
      } else if path[depth] == 0 {
        Branch(ax, fac, set_factor_at(a, path, depth + 1, f), b)
      } else {
        Branch(ax, fac, a, set_factor_at(b, path, depth + 1, f))
      }
  }
}

fn set_factor_global(m : Model, path : Array[Int], f : Double) -> Model {
  { ..m, split: set_factor_at(m.split, path, 0, f.clamp(min=0.15, max=0.85)) }
}

fn split_area(m : Model, area_key : Int, axis : Axis) -> Model {
  if !leaf_keys(m.split).contains(area_key) {
    return m
  }
  let new_key = m.next_area_key
  let tree2 = split_leaf_tree(m.split, area_key, axis, 0.5, new_key)
  let src = area_state_of(m, area_key)
  let ns : AreaState = { ..src, key: new_key }
  let states = m.area_states.copy()
  states.push(ns)
  let at = channel_of_area(m, Some(area_key))
  let ac1 = upsert_area_chan(m.area_channels, area_key, at)
  let ac2 = upsert_area_chan(ac1, new_key, at)
  {
    ..m,
    split: tree2,
    area_states: states,
    next_area_key: new_key + 1,
    area_channels: ac2,
    focus_area: Some(area_key),
    active: at,
    maximized: None,
    editor_menu_for: None,
    thread: m.thread,
  }
}

fn join_area(m : Model, area_key : Int) -> Model {
  let leaves = leaf_keys(m.split)
  if leaves.length() <= 1 || !leaves.contains(area_key) {
    return m
  }
  let mut idx = 0
  for i = 0; i < leaves.length(); i = i + 1 {
    if leaves[i] == area_key {
      idx = i
      break
    }
  }
  let neighbor = if idx + 1 < leaves.length() {
    leaves[idx + 1]
  } else {
    leaves[idx - 1]
  }
  let tree2 = remove_leaf_tree(m.split, neighbor)
  let states : Array[AreaState] = []
  for a in m.area_states {
    if a.key != neighbor {
      states.push(a)
    }
  }
  let ac : Array[(Int, (Int, Int))] = []
  for p in m.area_channels {
    if p.0 != neighbor {
      ac.push(p)
    }
  }
  let drafts : Array[(Int, String)] = []
  for p in m.drafts {
    if p.0 != neighbor {
      drafts.push(p)
    }
  }
  let fa = match m.focus_area {
    Some(k) => if k == neighbor { Some(area_key) } else { Some(k) }
    None => None
  }
  let mx = if m.maximized == Some(neighbor) { None } else { m.maximized }
  let em = if m.editor_menu_for == Some(neighbor) { None } else { m.editor_menu_for }
  {
    ..m,
    split: tree2,
    area_states: states,
    area_channels: ac,
    drafts,
    focus_area: fa,
    maximized: mx,
    editor_menu_for: em,
  }
}

fn toggle_maximize(m : Model, area_key : Int) -> Model {
  if !leaf_keys(m.split).contains(area_key) {
    return m
  }
  let mx = if m.maximized == Some(area_key) { None } else { Some(area_key) }
  { ..m, maximized: mx, editor_menu_for: None }
}

fn set_area_editor(m : Model, area_key : Int, ed : EditorKind) -> Model {
  let st = area_state_of(m, area_key)
  let m1 = update_area_state(m, area_key, { ..st, editor: ed })
  { ..m1, editor_menu_for: None }
}

fn area_rects_of(t : Split, r : RectBox, maximized : Int?) -> Array[(Int, RectBox)] {
  match maximized {
    Some(mk) => if leaf_keys(t).contains(mk) { return [(mk, r)] }
    None => ()
  }
  match t {
    Leaf(k) => [(k, r)]
    Branch(ax, fac, a, b) => {
      if ax == AxisV {
        let w1 = @math.floor(r.w * fac)
        let r1 = rect_box(r.x, r.y, w1, r.h)
        let r2 = rect_box(r.x + w1 + 2.0, r.y, r.w - w1 - 2.0, r.h)
        area_rects_of(a, r1, maximized) + area_rects_of(b, r2, maximized)
      } else {
        let h1 = @math.floor(r.h * fac)
        let r1 = rect_box(r.x, r.y, r.w, h1)
        let r2 = rect_box(r.x, r.y + h1 + 2.0, r.w, r.h - h1 - 2.0)
        area_rects_of(a, r1, maximized) + area_rects_of(b, r2, maximized)
      }
    }
  }
}

fn collect_dividers(
  t : Split,
  r : RectBox,
  maximized : Int?,
  path : Array[Int]
) -> Array[DividerInfo] {
  if maximized is Some(_) {
    return []
  }
  match t {
    Leaf(_) => []
    Branch(ax, fac, a, b) => {
      let p0 = path + [0]
      let p1 = path + [1]
      if ax == AxisV {
        let w1 = @math.floor(r.w * fac)
        let r1 = rect_box(r.x, r.y, w1, r.h)
        let r2 = rect_box(r.x + w1 + 2.0, r.y, r.w - w1 - 2.0, r.h)
        let hit = rect_box(r.x + w1 - 3.0, r.y, 8.0, r.h)
        let me : DividerInfo = { path, axis: ax, factor: fac, hit, span: r.w }
        [me] + collect_dividers(a, r1, maximized, p0) + collect_dividers(
          b,
          r2,
          maximized,
          p1,
        )
      } else {
        let h1 = @math.floor(r.h * fac)
        let r1 = rect_box(r.x, r.y, r.w, h1)
        let r2 = rect_box(r.x, r.y + h1 + 2.0, r.w, r.h - h1 - 2.0)
        let hit = rect_box(r.x, r.y + h1 - 3.0, r.w, 8.0)
        let me : DividerInfo = { path, axis: ax, factor: fac, hit, span: r.h }
        [me] + collect_dividers(a, r1, maximized, p0) + collect_dividers(
          b,
          r2,
          maximized,
          p1,
        )
      }
    }
  }
}

// Per-editor-kind instance index `k` (matches upstream area_id suffixes).
fn editor_k_map(m : Model) -> Array[(Int, Int)] {
  let order = leaf_keys(m.split)
  let out : Array[(Int, Int)] = []
  for i = 0; i < order.length(); i = i + 1 {
    let key = order[i]
    let ed = area_state_of(m, key).editor
    let mut cnt = 0
    for j = 0; j < i; j = j + 1 {
      if area_state_of(m, order[j]).editor == ed {
        cnt = cnt + 1
      }
    }
    out.push((key, cnt))
  }
  out
}

// ---- region layout (guide 10.2 / kit area.c) ------------------------------------

fn region_kinds() -> Array[String] {
  [
    "header", "tool_header", "footer", "asset_shelf", "channels", "nav_bar", "toolbar",
    "sidebar", "execute", "hud",
  ]
}

fn cut_side(r : RectBox, side : String, sz : Double) -> (RectBox, RectBox) {
  match side {
    "top" =>
      (
        rect_box(r.x, r.y, r.w, sz),
        rect_box(r.x, r.y + sz, r.w, r.h - sz),
      )
    "bottom" =>
      (
        rect_box(r.x, r.y + r.h - sz, r.w, sz),
        rect_box(r.x, r.y, r.w, r.h - sz),
      )
    "left" =>
      (
        rect_box(r.x, r.y, sz, r.h),
        rect_box(r.x + sz, r.y, r.w - sz, r.h),
      )
    _ =>
      (
        rect_box(r.x + r.w - sz, r.y, sz, r.h),
        rect_box(r.x, r.y, r.w - sz, r.h),
      )
  }
}

fn side_extent(r : RectBox, side : String) -> Double {
  if side == "left" || side == "right" {
    r.w
  } else {
    r.h
  }
}

fn place_regions(
  area : RectBox,
  specs : Array[RegionSpec]
) -> (Array[PlacedRegion], RectBox) {
  let mut rem = area
  let mut ov_rem = area
  let placed : Array[PlacedRegion] = []
  for kind in region_kinds() {
    for spec in specs {
      if spec.kind == kind && !spec.hidden && spec.size > 0.0 {
        let src = if spec.overlap { ov_rem } else { rem }
        let ext = side_extent(src, spec.side)
        let sz = spec.size.min(ext).max(0.0)
        if spec.overlap {
          let (rc, next_ov) = cut_side(ov_rem, spec.side, sz)
          ov_rem = next_ov
          if rc.w > 0.0 && rc.h > 0.0 {
            placed.push({ kind, rect: rc, overlap: true })
          }
        } else {
          let (rc, next_rem) = cut_side(rem, spec.side, sz)
          rem = next_rem
          ov_rem = rem
          if rc.w > 0.0 && rc.h > 0.0 {
            placed.push({ kind, rect: rc, overlap: false })
          }
        }
      }
    }
  }
  (placed, rem)
}

fn placed_of(placed : Array[PlacedRegion], kind : String) -> PlacedRegion? {
  for p in placed {
    if p.kind == kind {
      return Some(p)
    }
  }
  None
}

// ---- message window slicing (overflow-free hit-test-safe viewport) -----------

fn upsert_int_int(pairs : Array[(Int, Int)], key : Int, val : Int) -> Array[(Int, Int)] {
  let out : Array[(Int, Int)] = []
  let mut found = false
  for p in pairs {
    if p.0 == key {
      out.push((key, val))
      found = true
    } else {
      out.push(p)
    }
  }
  if !found {
    out.push((key, val))
  }
  out
}

fn is_new_group(prev : Line?, l : Line) -> Bool {
  match prev {
    None => true
    Some(p) =>
      l.author != p.author || l.at > p.at + 5 || (l.reply_to is Some(_))
  }
}

fn ln_w_for(w : Double, s : Double, in_group : Bool) -> Double {
  if in_group {
    (w - 80.0 * s).max(40.0)
  } else {
    w
  }
}

fn ln_pl_for(s : Double, compact : Bool, in_group : Bool) -> Double {
  if in_group {
    0.0
  } else if compact {
    16.0 * s
  } else {
    64.0 * s
  }
}

fn ln_content_w(w : Double, compact : Bool, in_group : Bool, s : Double) -> Double {
  (ln_w_for(w, s, in_group) - ln_pl_for(s, compact, in_group) - 16.0 * s).max(20.0)
}

fn txt_computed(s : Double) -> @style.ComputedStyle {
  @style.resolve(txt_style(s), theme=demo_theme())
}

fn mention_est_h(text : String, max_w : Double, s : Double) -> Double {
  let items = mention_words(text)
  let gap = 4.5 * s
  let cs = txt_computed(s)
  let chip_w = @ui.measure_line_width("@you", cs) + 5.0 * s
  let mut lines = 1
  let mut cur_w = 0.0
  for pair in items {
    let iw = if pair.0 { chip_w } else { @ui.measure_line_width(pair.1, cs) }
    if cur_w <= 0.0 {
      cur_w = iw
    } else if cur_w + gap + iw <= (max_w - 6.0 * s).max(40.0) {
      cur_w = cur_w + gap + iw
    } else {
      lines = lines + 1
      cur_w = iw
    }
  }
  lines.to_double() * (14.0 * s * 1.45) + 2.0 * s
}

// Greedy consecutive packing of item widths into rows fitting max_w.
fn pack_rows(widths : Array[Double], gap : Double, max_w : Double) -> Array[(Int, Int)] {
  let out : Array[(Int, Int)] = []
  if widths.is_empty() {
    return out
  }
  let mut start = 0
  let mut used = widths[0]
  for i = 1; i < widths.length(); i = i + 1 {
    if used + gap + widths[i] <= max_w || i == start {
      used = used + gap + widths[i]
    } else {
      out.push((start, i))
      start = i
      used = widths[i]
    }
  }
  out.push((start, widths.length()))
  out
}

fn line_item_est_h(
  m : Model,
  l : Line,
  prev : Line?,
  ch : Channel,
  w : Double
) -> Double {
  let s = m.settings.scale
  let compact = m.settings.compact
  let in_group = is_new_group(prev, l) && !compact
  let ng = is_new_group(prev, l)
  let ln_cw = ln_content_w(w, compact, in_group, s)
  let mut body_h = 0.0
  match l.reply_to {
    Some(rid) =>
      if find_top_line(ch.lines, rid) is Some(_) {
        body_h = body_h + 18.0 * s
      }
    None => ()
  }
  if ng || compact {
    body_h = body_h + 18.5 * s
  }
  if l.text.contains("@you") {
    body_h = body_h + mention_est_h(l.text, ln_cw, s)
  } else {
    let laid = @ui.layout_text(l.text, txt_computed(s), max_width=ln_cw)
    body_h = body_h + laid.height
  }
  if !l.reactions.is_empty() {
    body_h = body_h + 29.0 * s
  }
  if m.picker == Some(l.id) {
    body_h = body_h + 46.0 * s
  }
  if !l.thread.is_empty() {
    body_h = body_h + 18.5 * s
  }
  let ln_h = 4.0 * s + body_h
  if in_group {
    let av_h = if m.settings.avatars { 36.0 * s } else { 0.0 }
    16.0 * s + ln_h.max(av_h) + 1.0
  } else {
    ln_h + 1.0
  }
}

// Returns (start, end) slice of ch.lines guaranteed to fit inside scroll_h
// without overflowing its layout box (so offscreen rows never intercept hits).
fn chat_slice(
  m : Model,
  ch : Channel,
  area_key : Int,
  w : Double,
  scroll_h : Double
) -> (Int, Int) {
  let n = ch.lines.length()
  if n == 0 {
    return (0, 0)
  }
  let s = m.settings.scale
  let lines_up = pair_lookup(m.scroll_up, area_key, 0).clamp(min=0, max=n - 1)
  let end = n - lines_up
  let reserve = 20.0 * s + 30.0 * s
  let budget = (scroll_h - reserve).max(30.0)
  let last_i = end - 1
  let last_prev : Line? = if last_i > 0 { Some(ch.lines[last_i - 1]) } else { None }
  let mut start = last_i
  let mut used = line_item_est_h(m, ch.lines[last_i], last_prev, ch, w)
  let mut i = last_i - 1
  while i >= 0 {
    let prev : Line? = if i > 0 { Some(ch.lines[i - 1]) } else { None }
    let h = line_item_est_h(m, ch.lines[i], prev, ch, w)
    if used + h <= budget {
      start = i
      used = used + h
      i = i - 1
    } else {
      break
    }
  }
  (start, end)
}
