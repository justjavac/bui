// Shared command menu data & selection state for the menu demos (Velvet,
// Phantom and others) — mirrors upstream `bui_demos::menu`.

///|
/// One command menu entry with its display name, hint text and detail rows.
pub(all) struct MenuEntry {
  /// Entry title shown in the menu (e.g. `"DASHBOARD"`).
  name : String
  /// Hint text describing the action of this entry.
  hint : String
  /// Detail `(label, value)` rows displayed for this entry.
  rows : Array[(String, String)]
}

///|
/// Returns the static command menu entries shared by the menu demos.
pub fn menu_entries() -> Array[MenuEntry] {
  [
    {
      name: "DASHBOARD",
      hint: "Open the Dashboard",
      rows: [
        ("Requests / min", "1,284"),
        ("Error rate", "0.02%"),
        ("p95 latency", "84 ms"),
        ("Active users", "3,912"),
      ],
    },
    {
      name: "PROJECTS",
      hint: "Browse Projects",
      rows: [
        ("bui-core", "main · 2m ago"),
        ("website", "preview · 1h"),
        ("bindings-rust", "main · 3h"),
        ("design-system", "draft"),
      ],
    },
    {
      name: "DEPLOY",
      hint: "Ship a Deploy",
      rows: [
        ("Production", "v2.14.0 · live"),
        ("Staging", "v2.15.0-rc1"),
        ("Preview #482", "building…"),
        ("Rollback to", "v2.13.2"),
      ],
    },
    {
      name: "ANALYTICS",
      hint: "Read Analytics",
      rows: [
        ("Visitors", "48.2k"),
        ("Conversion", "3.4%"),
        ("Bounce rate", "41%"),
        ("Avg. session", "4m 12s"),
      ],
    },
    {
      name: "TEAM",
      hint: "Manage your Team",
      rows: [
        ("Ada", "Owner"),
        ("Linus", "Admin"),
        ("Grace", "Developer"),
        ("Alan", "Viewer"),
      ],
    },
    {
      name: "INBOX",
      hint: "Check your Inbox",
      rows: [
        ("Build failed on main", "now"),
        ("Review requested", "12m"),
        ("Invoice paid", "1h"),
        ("New sign-in", "3h"),
      ],
    },
    {
      name: "INTEGRATIONS",
      hint: "Connect Integrations",
      rows: [
        ("GitHub", "Connected"),
        ("Slack", "Connected"),
        ("Sentry", "Paused"),
        ("Stripe", "Connected"),
      ],
    },
    {
      name: "BILLING",
      hint: "Review Billing",
      rows: [
        ("Plan", "Pro"),
        ("This month", "$412.80"),
        ("Seats", "8 of 10"),
        ("Next invoice", "Jun 1"),
      ],
    },
    {
      name: "SETTINGS",
      hint: "App Settings",
      rows: [
        ("Profile", ""),
        ("Security", ""),
        ("API keys", ""),
        ("Sign out", ""),
      ],
    },
  ]
}

///|
/// Selection, sub-menu visibility and confirmation counters for the command menu state machine.
#derive(Eq)
pub(all) struct MenuState {
  /// Index of the currently selected entry in `menu_entries()`.
  sel : Int
  /// Number of times the selection has changed to a different index.
  picks : Int
  /// Index of the currently open entry sub-menu, or `None`.
  open : Int?
  /// Index of the most recently closed or replaced sub-menu (kept for exit transitions), or `None`.
  closing : Int?
  /// Count of sub-menu openings triggered by confirm, or by moving the selection while a sub-menu is open.
  confirms : Int
  /// Timestamp in seconds of the last `confirm_at` call, or `None` when never confirmed.
  confirmed : Double?
}

///|
/// Creates an initial state with entry `0` selected, no open or closing sub-menu and zero counters.
pub fn MenuState::new() -> MenuState {
  { sel: 0, picks: 0, open: None, closing: None, confirms: 0, confirmed: None }
}

///|
fn MenuState::show(self : MenuState) -> MenuState {
  let closing = if self.open == Some(self.sel) {
    self.closing
  } else {
    self.open
  }
  { ..self, closing, open: Some(self.sel), confirms: self.confirms + 1 }
}

///|
/// Moves the selection; an open sub-menu follows it. Returns `(state, changed)`.
pub fn MenuState::select(self : MenuState, i : Int) -> (MenuState, Bool) {
  if self.sel == i {
    return (self, false)
  }
  let n = self.select_wrap(i)
  (n, true)
}

///|
fn MenuState::select_wrap(self : MenuState, i : Int) -> MenuState {
  let base = { ..self, sel: i, picks: self.picks + 1 }
  if self.open is Some(_) {
    base.show()
  } else {
    base
  }
}

///|
/// Enter / click / Confirm: opens the selected entry's sub-menu and stamps
/// `now` (seconds on the virtual clock).
pub fn MenuState::confirm_at(self : MenuState, now : Double) -> MenuState {
  let n = self.show()
  { ..n, confirmed: Some(now) }
}

///|
/// Closes the open sub-menu (moves it to `closing`). Returns `(state, changed)`.
pub fn MenuState::close_menu(self : MenuState) -> (MenuState, Bool) {
  match self.open {
    Some(i) => ({ ..self, open: None, closing: Some(i) }, true)
    None => (self, false)
  }
}

///|
/// ↑ / ↓ move, Enter / Space confirm, C / Escape close.
pub fn MenuState::key_at(
  self : MenuState,
  key : String,
  now : Double
) -> (MenuState, Bool) {
  let n = menu_entries().length()
  match key {
    "Up" => self.select((self.sel + n - 1) % n)
    "Down" => self.select((self.sel + 1) % n)
    "Return" | "KP_Enter" | "space" | " " => (self.confirm_at(now), true)
    "c" | "C" | "Escape" => self.close_menu()
    _ => (self, false)
  }
}

///|
/// The hint for what is open, else for what is selected.
pub fn MenuState::hint(self : MenuState) -> String {
  let entries = menu_entries()
  let idx = match self.open {
    Some(i) => i
    None => self.sel
  }
  entries[idx.clamp(min=0, max=entries.length() - 1)].hint
}
