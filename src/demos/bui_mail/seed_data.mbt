#derive(Eq)
priv enum Folder {
  FldInbox
  FldSent
  FldDrafts
  FldArchive
  FldSpam
  FldTrash
}

#derive(Eq)
priv enum View {
  VwFolder(Folder)
  VwStarred
  VwUnread
  VwLabel(Int)
}

#derive(Eq)
priv enum EditorKind {
  EdFolders
  EdMessages
  EdReader
}

#derive(Eq)
priv enum Axis {
  AxV
  AxH
}

#derive(Eq)
priv struct MailItem {
  id : Int
  account : Int
  folder : Folder
  thread : Int
  from : String
  addr : String
  to : String
  subject : String
  body : String
  age : Int
  unread : Bool
  starred : Bool
  flagged : Bool
  labels : Int
  importance : Int
  attachments : Array[(String, Int)]
}

#derive(Eq)
priv struct Label {
  name : String
  color : String
}

#derive(Eq)
priv struct Row {
  id : Int
  from : String
  subject : String
  snippet : String
  when : String
  unread : Bool
  starred : Bool
  flagged : Bool
  labels : Int
  count : Int
  attach : Bool
}

fn folder_list() -> Array[Folder] {
  [FldInbox, FldSent, FldDrafts, FldArchive, FldSpam, FldTrash]
}

fn folder_name(f : Folder) -> String {
  match f {
    FldInbox => "Inbox"
    FldSent => "Sent"
    FldDrafts => "Drafts"
    FldArchive => "Archive"
    FldSpam => "Spam"
    FldTrash => "Trash"
  }
}

fn folder_glyph(f : Folder) -> String {
  match f {
    FldInbox => "▤"
    FldSent => "➤"
    FldDrafts => "✎"
    FldArchive => "▣"
    FldSpam => "⚠"
    FldTrash => "✕"
  }
}

fn view_dom_id(v : View) -> String {
  match v {
    VwFolder(f) => "f-" + lower_ascii(folder_name(f))
    VwStarred => "f-starred"
    VwUnread => "f-unread"
    VwLabel(i) => "l-" + i.to_string()
  }
}

fn editor_name(ed : EditorKind) -> String {
  match ed {
    EdFolders => "Folders"
    EdMessages => "Messages"
    EdReader => "Reader"
  }
}

fn editor_glyph(ed : EditorKind) -> String {
  match ed {
    EdFolders => "▤"
    EdMessages => "▦"
    EdReader => "≡"
  }
}

fn editor_from_name(s : String) -> EditorKind? {
  match s {
    "Folders" => Some(EdFolders)
    "Messages" => Some(EdMessages)
    "Reader" => Some(EdReader)
    _ => None
  }
}

fn accounts() -> Array[(String, String)] {
  [("Mira Okafor", "mira@lumen.studio"), ("Mira (personal)", "mira.ok@postbox.net")]
}

fn arrivals() -> Array[(String, String, String, String)] {
  [
    ("Ana Lima", "ana@lumen.studio", "Paintover v2", "Updated the paintover with the warmer rim. Much better, I think."),
    ("Build Bot", "bot@ci.lumen.studio", "✔ nightly #1843 passed", "All 312 tests passed in 13m 51s."),
    ("Kenji Mori", "kenji@hollowpine.jp", "Moved the review to 11:00", "Sorry for the shuffle, the client call moved."),
    ("Jonas Weber", "jonas@lumen.studio", "Disk space on the share", "We're at 91%. I'll archive season 1 caches to cold storage tonight."),
  ]
}

fn signatures() -> Array[(String, String)] {
  [
    ("None", ""),
    ("Studio", "\n\n— Mira Okafor\nLighting Lead, Lumen Studio"),
    ("Short", "\n\nMira"),
  ]
}

fn sort_names() -> Array[String] {
  ["Newest first", "Oldest first", "Sender", "Subject", "Unread first"]
}

fn raw_seeds() -> Array[(Int, Folder, Int, String, String, String, String, Int, Bool, Bool, Int, (String, Int)?)] {
  [
    (0, FldInbox, 1, "Jonas Weber", "jonas@lumen.studio", "Render farm is back online", "All 24 nodes report in again. The queue drained overnight; the shot 040 renders finished at 06:12. If you see a frame with fireflies, flag it and I'll re-queue it with more samples.", 14, true, false, 1, None),
    (0, FldInbox, 2, "Ana Lima", "ana@lumen.studio", "Lighting notes for shot 052", "Rim light is too hot on the left shoulder. Try 0.6 of the current strength and warm it a little. Otherwise the mood is right. Attached the paintover.", 38, true, true, 1, Some(("paintover_052.png", 2480))),
    (0, FldInbox, 3, "Build Bot", "bot@ci.lumen.studio", "✔ nightly #1842 passed", "All 312 tests passed in 14m 08s. Artifacts: addon-1.9.4.zip, docs.tar.gz.", 55, false, false, 4, None),
    (0, FldInbox, 4, "Priya Shah", "priya@orbitfilms.co", "Contract draft v3", "Hi Mira, here is v3 with the changes from Friday. Section 4 now caps revisions at three rounds. Let me know if legal has comments by Thursday.", 92, true, false, 1, Some(("contract_v3.pdf", 412))),
    (0, FldInbox, 4, "Mira Okafor", "mira@lumen.studio", "Re: Contract draft v3", "Thanks Priya. Forwarding to legal now; one question on the payment schedule in 6.2 — is net 30 from delivery or from approval?", 80, false, false, 1, None),
    (0, FldInbox, 4, "Priya Shah", "priya@orbitfilms.co", "Re: Contract draft v3", "From approval. I'll make that explicit in v4.", 61, true, false, 1, None),
    (0, FldInbox, 5, "Tomas Reyes", "tomas@lumen.studio", "Geometry nodes setup for the forest", "I rebuilt the scatter with a density mask from the path. Viewport is at 40 fps now with instances. Can you check it on your machine?", 130, false, false, 1, None),
    (0, FldInbox, 6, "Asset Shelf", "noreply@assetshelf.io", "Your weekly asset digest", "12 new materials, 4 HDRIs and a pack of foliage were added to libraries you follow.", 240, false, false, 0, None),
    (0, FldInbox, 7, "Ana Lima", "ana@lumen.studio", "Lunch?", "Thai place downstairs at 12:30?", 300, false, false, 0, None),
    (0, FldInbox, 8, "Kenji Mori", "kenji@hollowpine.jp", "Rigging review tomorrow", "Agenda: the face rig controls, the shoulder twist and the IK/FK switch. 30 minutes should do.", 420, true, false, 1, None),
    (0, FldInbox, 9, "Finance", "finance@lumen.studio", "Expense report approved", "Your October expenses (4 items, 1,284.00) were approved and will be paid on Friday.", 600, false, false, 2, None),
    (0, FldInbox, 10, "Build Bot", "bot@ci.lumen.studio", "✘ nightly #1841 failed", "2 tests failed: test_uv_unwrap_islands, test_bake_normals. See the log for details.", 1500, false, true, 4, Some(("log_1841.txt", 88))),
    (0, FldInbox, 10, "Jonas Weber", "jonas@lumen.studio", "Re: ✘ nightly #1841 failed", "The bake test is flaky on the old GPU node. I pinned it to the new pool.", 1440, false, false, 4, None),
    (0, FldInbox, 11, "Lena Fischer", "lena@pixelpost.de", "Interview for the studio feature", "We'd love to feature Lumen in our December issue. Do you have 45 minutes next week for a call?", 1700, true, false, 0, None),
    (0, FldInbox, 12, "Travel Desk", "trips@lumen.studio", "Your trip to the festival is booked", "Flight LS 214 on the 14th, 08:20. Hotel near the venue for three nights. Your badge is waiting at registration.", 2900, false, true, 8, Some(("itinerary.pdf", 156))),
    (0, FldInbox, 13, "Omar Haddad", "omar@lumen.studio", "Color pipeline: ACES or AgX?", "For the new show I'd move us to AgX for viewing. It handles the saturated neons far better. Thoughts before Monday?", 3100, false, false, 1, None),
    (0, FldInbox, 13, "Ana Lima", "ana@lumen.studio", "Re: Color pipeline: ACES or AgX?", "+1 for AgX. Let's test it on shot 052 first.", 3000, false, false, 1, None),
    (0, FldInbox, 14, "Calendar", "calendar@lumen.studio", "Reminder: dailies at 16:00", "Screening room B. Bring the latest renders of sequence 4.", 3500, false, false, 0, None),
    (0, FldInbox, 15, "Yuki Tanaka", "yuki@lumen.studio", "Texture bake times", "Baking 8K textures takes 6 min per asset on my machine. Is there a farm profile for bakes?", 4400, false, false, 1, None),
    (0, FldInbox, 16, "Store", "receipts@gridmarket.com", "Your receipt for Studio Lights Pack", "Thanks for your purchase. Total 39.00. Download your files from your library.", 5800, false, false, 2, None),
    (0, FldInbox, 17, "Dev Weekly", "news@devweekly.io", "Issue 211: Shaders without tears", "This week: writing a toon shader, a look at node-based compositing, and a dozen add-ons worth trying.", 7200, false, false, 0, None),
    (0, FldInbox, 18, "Sam Carter", "sam@lumen.studio", "Hand-off for shot 061", "Animation is final on 061. Cache is on the share under /shots/061/cache. Ping me if the cloth sim needs another pass.", 8600, false, false, 1, None),
    (0, FldArchive, 19, "Priya Shah", "priya@orbitfilms.co", "Kick-off notes", "Thanks for a great kick-off. Notes attached: milestones, contacts, delivery specs.", 21000, false, false, 1, Some(("kickoff_notes.pdf", 220))),
    (0, FldArchive, 20, "Jonas Weber", "jonas@lumen.studio", "New workstation specs", "Ordered: 2 x 24 GB GPUs, 128 GB RAM, the quiet case.", 26000, false, false, 0, None),
    (0, FldArchive, 21, "Finance", "finance@lumen.studio", "Q3 budget closed", "Q3 is closed. Thanks everyone for getting receipts in on time.", 40000, false, false, 2, None),
    (0, FldSent, 22, "Mira Okafor", "mira@lumen.studio", "Shot list for sequence 4", "Hi all, attached is the shot list for sequence 4 with owners and due dates.", 4000, false, false, 1, Some(("seq4_shots.csv", 12))),
    (0, FldSent, 23, "Mira Okafor", "mira@lumen.studio", "Re: Lunch?", "Yes! See you there.", 290, false, false, 0, None),
    (0, FldDrafts, 24, "Mira Okafor", "mira@lumen.studio", "Studio feature answers", "1. How did Lumen start? We were three friends with one render node and a lot of coffee…", 900, false, false, 0, None),
    (0, FldSpam, 25, "Prize Center", "win@lucky-prizes.biz", "You have WON a free GPU!!!", "Click here to claim your prize before midnight.", 700, true, false, 0, None),
    (0, FldSpam, 26, "Crypto Daily", "alpha@coin-moon.xyz", "This one coin will 1000x", "Don't miss out.", 2000, true, false, 0, None),
    (0, FldTrash, 27, "Asset Shelf", "noreply@assetshelf.io", "Last week's asset digest", "8 new materials were added.", 10500, false, false, 0, None),
    (1, FldInbox, 30, "Dad", "papa.okafor@postbox.net", "Sunday dinner", "Are you coming Sunday? Your aunt is making jollof. Bring the camera, the garden looks great.", 45, true, false, 0, Some(("garden.jpg", 3100))),
    (1, FldInbox, 31, "Bike Club", "rides@spokesclub.org", "Saturday ride: 62 km loop", "Meet at the bakery at 8:00. Route and elevation attached. Coffee stop at km 34.", 210, false, false, 0, Some(("route.gpx", 44))),
    (1, FldInbox, 32, "Lena", "lena.k@postbox.net", "Photos from the hike", "Uploaded the photos from the ridge. The one with the fog is my favourite.", 620, true, true, 0, None),
    (1, FldInbox, 32, "Mira (personal)", "mira.ok@postbox.net", "Re: Photos from the hike", "They're gorgeous. Can I print the fog one?", 600, false, false, 0, None),
    (1, FldInbox, 33, "Library", "notices@citylibrary.org", "Your books are due Friday", "3 items are due on Friday. Renew online or at the desk.", 1300, false, false, 0, None),
    (1, FldInbox, 34, "Airline", "booking@skyhopper.travel", "Check-in is open", "Check in now for your flight on the 14th. Seat 14A is reserved.", 2600, false, false, 8, None),
    (1, FldInbox, 35, "Bank", "alerts@harborbank.com", "Your statement is ready", "Your November statement is available in online banking.", 5100, false, false, 2, None),
    (1, FldInbox, 36, "Plant Shop", "hello@leafandpot.com", "Your monstera has shipped", "Tracking: LP-42-7781. Expected Thursday.", 6300, false, false, 2, None),
    (1, FldInbox, 37, "Mum", "mama.okafor@postbox.net", "Recipe you asked for", "Here it is, with my notes in the margin. Don't skip the smoked paprika.", 9000, false, true, 0, Some(("recipe.jpg", 1900))),
    (1, FldArchive, 38, "Bike Club", "rides@spokesclub.org", "Membership renewed", "Thanks for renewing! Your new jersey is on its way.", 30000, false, false, 0, None),
    (1, FldSent, 39, "Mira (personal)", "mira.ok@postbox.net", "Re: Sunday dinner", "I'll be there by 6, with the camera!", 30, false, false, 0, None),
    (1, FldSpam, 40, "Pharmacy", "deals@cheap-meds.biz", "Limited offer", "Act now.", 3300, true, false, 0, None),
  ]
}

fn seed_items() -> Array[MailItem] {
  let accts = accounts()
  let out : Array[MailItem] = []
  let seeds = raw_seeds()
  for i = 0; i < seeds.length(); i = i + 1 {
    let s = seeds[i]
    let atts : Array[(String, Int)] = match s.11 {
      Some(a) => [a]
      None => []
    }
    out.push({
      id: i + 1,
      account: s.0,
      folder: s.1,
      thread: s.2,
      from: s.3,
      addr: s.4,
      to: accts[s.0].1,
      subject: s.5,
      body: s.6,
      age: s.7,
      unread: s.8,
      starred: s.9,
      flagged: false,
      labels: s.10,
      importance: 1,
      attachments: atts,
    })
  }
  out
}

fn initial_labels() -> Array[Label] {
  [
    { name: "Work", color: "#4772b3" },
    { name: "Receipts", color: "#e0a030" },
    { name: "Builds", color: "#5aa05a" },
    { name: "Travel", color: "#b35a9e" },
  ]
}

fn when_str(age : Int) -> String {
  let days = ["Mon", "Sun", "Sat", "Fri", "Thu", "Wed", "Tue"]
  let now = 9 * 60 + 41
  if age <= now {
    let m = now - age
    return @demos.fmt_int_pad(m / 60, 2) + ":" + @demos.fmt_int_pad(m % 60, 2)
  }
  let d = (age - now) / 1440 + 1
  if d == 1 {
    "Yesterday"
  } else if d >= 2 && d <= 6 {
    days[(d - 1) % 7]
  } else {
    "Nov " + (26 - d).max(1).to_string()
  }
}

fn tint_hex(name : String) -> String {
  let palette = ["#4772b3", "#b35a5a", "#5aa05a", "#b3893f", "#7a5ab3", "#3f9cb3"]
  let mut sum = 0
  for c in name {
    sum = sum + c.to_int()
  }
  palette[sum % palette.length()]
}

fn lower_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    sb.write_char(c.to_ascii_lowercase())
  }
  sb.to_string()
}

fn take_chars(s : String, max_n : Int) -> String {
  let chars = s.to_array()
  let n = chars.length().min(max_n)
  let sb = StringBuilder()
  for i = 0; i < n; i = i + 1 {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

fn first_char_of(s : String) -> String {
  let chars = s.to_array()
  if chars.is_empty() { "?" } else { chars[0].to_string() }
}

fn re_subject(subject : String, prefix : String) -> String {
  if subject.has_prefix(prefix) { subject } else { prefix + subject }
}

fn trim_commas(s : String) -> String {
  let chars = s.to_array()
  let mut start = 0
  let mut end = chars.length()
  while start < end && (chars[start] == ',' || chars[start] == ' ') {
    start = start + 1
  }
  while end > start && (chars[end - 1] == ',' || chars[end - 1] == ' ') {
    end = end - 1
  }
  s[start:end].to_owned()
}

fn int_in_array(arr : Array[Int], id : Int) -> Bool {
  for x in arr {
    if x == id { return true }
  }
  false
}

fn array_without(arr : Array[Int], id : Int) -> Array[Int] {
  let out : Array[Int] = []
  for x in arr {
    if x != id { out.push(x) }
  }
  out
}
