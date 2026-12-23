// Seed workspace: pages, blocks and the greenhouse task database (upstream `sample`).

fn ind(b : Block) -> Block {
  { ..b, indent: 1 }
}

fn task(name : String, status : Status, estimate : Double, tag : Int) -> Task {
  { name, status, estimate, tag }
}

fn sample_space() -> Space {
  let welcome = [
    blk(H1, "Welcome to the co-op wiki"),
    blk(
      Text,
      "Everything the allotment co-op knows lives here: plans, notes and the task board. Each control is a Blender widget or a block the page draws.",
    ),
    blk(
      Callout,
      "Type / on an empty line for the block menu, or start a line with # or - or [] or >.",
    ),
    blk(H2, "This week"),
    blk(Todo(true), "Turn the compost bays"),
    blk(Todo(false), "Order glazing clips for the greenhouse"),
    blk(Todo(false), "Label the bean seed packets"),
    blk(Toggle(true), "Opening hours"),
    ind(blk(Bullet, "Weekdays: 7 – 10 and 16 – 20")),
    ind(blk(Bullet, "Weekends: dawn to dusk")),
    blk(H2, "House rules"),
    blk(Number, "Close the gate behind you"),
    blk(Number, "Water before ten in summer"),
    blk(Number, "Return tools clean and dry"),
    blk(Quote, "A garden is a friend you can visit any time."),
    blk(Divider, ""),
    blk(Code, "rota = members[week % members.len()]"),
    blk(Image, "Plot map, spring layout"),
  ]
  let seeds = [
    blk(H2, "Shelves"),
    blk(Bullet, "Beans and peas: top shelf, by sowing month"),
    blk(Bullet, "Brassicas: the tin with the blue lid"),
    blk(Bullet, "Saved tomato seed: paper envelopes, dated"),
    blk(H3, "Borrowing"),
    blk(
      Text,
      "Take a packet, write it in the book, bring back twice as much at the end of the season.",
    ),
  ]
  let week = [
    blk(
      Text,
      "Twelve members at the Saturday work party. The greenhouse frame is stripped and the glazing is on order.",
    ),
    blk(Todo(false), "Ask the school about the spare water butts"),
    blk(Todo(true), "Pay the skip deposit"),
    blk(Quote, "Next meeting: first Sunday of the month, in the shed."),
  ]
  let recipes = [
    blk(H2, "Glut chutney"),
    blk(Number, "Chop two kilos of whatever is ripest"),
    blk(Number, "Simmer with vinegar, sugar and spice for two hours"),
    blk(Number, "Jar while hot, label, share at the gate"),
  ]
  let tags = [
    { name: "Build", color: 0xe5484d },
    { name: "Plants", color: 0x46a758 },
    { name: "Admin", color: 0x3e63dd },
    { name: "Water", color: 0x0b9ed6 },
  ]
  let db : Db = {
    tasks: [
      task("Strip broken glazing", StDone, 6.0, 0),
      task("Treat the frame", StDoing, 4.0, 0),
      task("Order clips and putty", StTodo, 1.0, 2),
      task("Fit new panes", StTodo, 8.0, 0),
      task("Plumb the drip line", StTodo, 3.0, 3),
      task("Move seedlings back in", StTodo, 2.0, 1),
      task("Book the skip", StDone, 0.5, 2),
    ],
    tags,
    view: VTable,
    sort: SManual,
    filter: None,
  }
  let pages : Array[Page] = [
    {
      title: "Welcome",
      icon: 0,
      cover: 0x4772b3,
      parent: None,
      children: [],
      fav: true,
      body: BodyBlocks(welcome),
    },
    {
      title: "Projects",
      icon: 3,
      cover: 0x8a5cc2,
      parent: None,
      children: [2, 3],
      fav: false,
      body: BodyBlocks([blk(Text, "The co-op's projects, one page each.")]),
    },
    {
      title: "Greenhouse rebuild",
      icon: 2,
      cover: 0x46a758,
      parent: Some(1),
      children: [],
      fav: true,
      body: BodyDb(db),
    },
    {
      title: "Seed library",
      icon: 1,
      cover: 0xc28a2e,
      parent: Some(1),
      children: [],
      fav: false,
      body: BodyBlocks(seeds),
    },
    {
      title: "Meeting notes",
      icon: 6,
      cover: 0x6b7280,
      parent: None,
      children: [5],
      fav: false,
      body: BodyBlocks([blk(Text, "One page a week.")]),
    },
    {
      title: "Week 47",
      icon: 7,
      cover: 0x6b7280,
      parent: Some(4),
      children: [],
      fav: false,
      body: BodyBlocks(week),
    },
    {
      title: "Recipes",
      icon: 5,
      cover: 0xd0643b,
      parent: None,
      children: [],
      fav: false,
      body: BodyBlocks(recipes),
    },
  ]
  { pages, roots: [0, 1, 4, 6] }
}
