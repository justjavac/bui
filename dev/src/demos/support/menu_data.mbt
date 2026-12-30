// Shared command menu data & selection state for the menu demos (Velvet,
// Phantom and others) — mirrors upstream `bui_demos::menu`.

///|
/// One command-menu entry with its display name, hint text and detail rows.
///
/// Public-field, immutable value struct (`pub(all)`): fields cannot be reassigned
/// in place, so build a new value or spread-copy `{ ..e, name: ... }` to modify a
/// copy. `menu_entries()` builds entries with 4 `rows` each; manually constructed
/// values may hold any number of rows. Does not derive `Eq` or `Show`.
pub(all) struct MenuEntry {
  /// Entry title shown in the menu (uppercase name such as `"DASHBOARD"` in `menu_entries()`).
  name : String
  /// Hint text describing the action of this entry (for example `"Open the Dashboard"`).
  ///
  /// Returned by `MenuState::hint()` when this entry is open or selected.
  hint : String
  /// Detail `(label, value)` rows displayed for this entry (`4` pairs from `menu_entries()`).
  ///
  /// Values are display strings (may be `""`, as in the `SETTINGS` entry).
  rows : Array[(String, String)]
}

///|
/// Returns the 9 command-menu entries shared by the menu demos in a fixed order.
///
/// This is a function, not a constant: every call constructs a fresh outer
/// `Array[MenuEntry]` and fresh `MenuEntry` structs (containing immutable string
/// values), so callers may mutate, sort or truncate the returned array without
/// affecting other callers or future calls. The array indices `0..8` are the
/// canonical entry indices used by `MenuState`:
///
/// - `0`: `"DASHBOARD"` (hint `"Open the Dashboard"`)
/// - `1`: `"PROJECTS"` (hint `"Browse Projects"`)
/// - `2`: `"DEPLOY"` (hint `"Ship a Deploy"`)
/// - `3`: `"ANALYTICS"` (hint `"Read Analytics"`)
/// - `4`: `"TEAM"` (hint `"Manage your Team"`)
/// - `5`: `"INBOX"` (hint `"Check your Inbox"`)
/// - `6`: `"INTEGRATIONS"` (hint `"Connect Integrations"`)
/// - `7`: `"BILLING"` (hint `"Review Billing"`)
/// - `8`: `"SETTINGS"` (hint `"App Settings"`)
///
/// Every entry from `menu_entries()` has exactly 4 detail rows.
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
/// Selection, sub-menu visibility and confirmation counters for the command
/// menu state machine (Velvet/Phantom style menus).
///
/// Immutable value struct deriving `Eq` (`==` compares all fields; `Show`/`Debug`
/// are not derived). All `MenuState` methods are pure and return a new state (plus
/// a `changed` flag on most methods) without mutating `self`. Index fields refer
/// to positions in `menu_entries()` (`0..8`, length `n = 9`). Starting from
/// `MenuState::new()` and using the public methods, an open sub-menu index always
/// equals `sel` (`open == Some(sel)` when `open` is `Some`); direct field
/// construction is unrestricted because the struct is `pub(all)`.
#derive(Eq)
pub(all) struct MenuState {
  /// Index of the currently selected entry in `menu_entries()` (`0` initially).
  ///
  /// `MenuState::select(i)` stores `i` without clamping it to `0..8`, whereas
  /// `key_at` up/down navigation wraps modulo `menu_entries().length()`.
  sel : Int
  /// Number of times selection changed to a different index via `select`/`key_at`.
  ///
  /// Incremented by 1 only when `select(i)` is called with `i != self.sel`.
  picks : Int
  /// Index of the currently open entry sub-menu, or `None` when no sub-menu is open.
  open : Int?
  /// Index of the most recently closed or replaced sub-menu (kept for exit transitions), or `None`.
  ///
  /// Set to `Some(i)` by `close_menu()` when it closes `open = Some(i)`. When a
  /// sub-menu is shown by `confirm_at` or by `select` changing `sel`, `closing`
  /// becomes the previous `open` value — unless `open` was already `Some(sel)`,
  /// in which case `closing` keeps its previous value. Reopening after
  /// `close_menu()` (when `open` is `None`) therefore sets `closing` back to `None`.
  closing : Int?
  /// Count of sub-menu show operations triggered by confirm, or by moving the selection while a sub-menu is open.
  ///
  /// Incremented whenever `confirm_at` runs or `select` changes `sel` while
  /// `open` is `Some(_)`.
  confirms : Int
  /// Timestamp in seconds of the last `confirm_at` call, or `None` when never confirmed.
  ///
  /// Only written by `confirm_at` (directly or through `key_at`); not cleared by
  /// `close_menu` or `select`.
  confirmed : Double?
}

///|
/// Creates an initial `MenuState` with entry `0` selected (`sel = 0`), zero
/// counters and no open, closing or confirmed sub-menu (`open = None`,
/// `closing = None`, `picks = 0`, `confirms = 0`, `confirmed = None`).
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
/// Selects entry index `i`; an already-open sub-menu follows the selection.
///
/// Returns `(state, changed)`. If `i == self.sel`, returns `(self, false)` with
/// nothing modified (no `picks` increment, no sub-menu re-show). If `i != self.sel`,
/// sets `sel = i`, increments `picks` by 1 and returns `changed = true`. When a
/// sub-menu is open (`self.open is Some(_)`) during a selection change, it also
/// opens sub-menu `i` (`open = Some(i)`, updates `closing`, and increments
/// `confirms` by 1). `i` is not clamped to valid entry indices by this method.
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
/// Confirm (Enter / click): opens the selected entry's sub-menu and stamps `now`
/// (seconds on the caller's virtual clock) into `confirmed`.
///
/// Sets `open = Some(self.sel)`, increments `confirms` by 1 and sets
/// `confirmed = Some(now)`. Updates `closing` to the previous `self.open` unless
/// that sub-menu was already the selected one (`self.open == Some(self.sel)`), in
/// which case `closing` keeps its previous value. Leaves `sel` and `picks`
/// unchanged and always returns a new `MenuState` (even when re-confirming an
/// already-open entry). Pass virtual-clock seconds (such as `@demos.now()` or
/// tick-derived seconds), not wall-clock time, to keep headless demos deterministic.
pub fn MenuState::confirm_at(self : MenuState, now : Double) -> MenuState {
  let n = self.show()
  { ..n, confirmed: Some(now) }
}

///|
/// Closes the open sub-menu (moves it from `open` to `closing`).
///
/// Returns `(state, changed)`. When `open` is `Some(i)`, returns a new state with
/// `open = None` and `closing = Some(i)` (retained for exit transitions) and
/// `changed = true`, leaving `sel`, `picks`, `confirms` and `confirmed` untouched.
/// When `open` is already `None`, returns `(self, false)` unchanged (existing
/// `closing` is not cleared).
pub fn MenuState::close_menu(self : MenuState) -> (MenuState, Bool) {
  match self.open {
    Some(i) => ({ ..self, open: None, closing: Some(i) }, true)
    None => (self, false)
  }
}

///|
/// Feeds a key to the menu state machine: up/down move selection, Enter/Space
/// confirm, `C`/`Escape` close. Returns `(state, changed)`.
///
/// `key` is matched case-sensitively (except `c`/`C`) and `now` is the virtual
/// clock timestamp in seconds used only by confirm keys (`n = menu_entries().length()`,
/// which is `9`):
///
/// - `"Up"`: `select((sel + n - 1) % n)` — moves selection up one, wrapping from
///   `0` to `n - 1` (`8`). Returns the `changed` flag from `select` (`true` for
///   in-range `sel` since `n > 1`).
/// - `"Down"`: `select((sel + 1) % n)` — moves selection down one, wrapping from
///   `n - 1` to `0`. If a sub-menu was open, it follows the new selection and
///   `confirms` increments (via `select`).
/// - `"Return"`, `"KP_Enter"`, `"space"`, `" "`: calls `confirm_at(now)` and
///   always returns `(next, true)` (even when re-confirming the open entry).
/// - `"c"`, `"C"`, `"Escape"`: calls `close_menu()` (`true` when a sub-menu was
///   open, `false` when already closed).
/// - Any other key (such as `"Left"`, `"Tab"` or `"a"`): returns `(self, false)`
///   unchanged.
///
/// Example:
/// ```mbt nocheck
/// let entries = menu_entries()
/// let s0 = MenuState::new()
/// let (s1, moved) = s0.key_at("Down", 1.0)
/// let s2 = s1.confirm_at(2.0)
/// let hint_open = s2.hint()
/// let (s3, closed) = s2.key_at("Escape", 3.0)
/// let (s_same, same_changed) = s3.select(1)
/// let first_hint = s0.hint()
/// // entries.length() == 9, moved == true, s1.sel == 1, s1.picks == 1
/// // s2.open == Some(1), s2.confirms == 1, hint_open == "Browse Projects"
/// // closed == true, s3.open == None, s3.closing == Some(1)
/// // same_changed == false (selecting current sel is a no-op), s_same.sel == 1
/// // first_hint == "Open the Dashboard"
/// ignore((entries.length(), s1.sel, s1.picks))
/// ignore((moved, hint_open, closed))
/// ignore((same_changed, first_hint))
/// ignore(s_same)
/// ```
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
/// Returns the `hint` text of the open sub-menu's entry when `open` is `Some(i)`,
/// otherwise of the currently selected entry (`sel`).
///
/// The chosen index (`open` value when present, else `sel`) is clamped to
/// `0..entries.length() - 1` (`0..8`) before indexing `menu_entries()`, so
/// `hint()` does not panic even if `sel` or `open` was set out of range via
/// `select` or direct field construction. Returns the hint for what is open
/// first, falling back to what is selected (for example `"Browse Projects"` when
/// `sel = 1` or `open = Some(1)`).
pub fn MenuState::hint(self : MenuState) -> String {
  let entries = menu_entries()
  let idx = match self.open {
    Some(i) => i
    None => self.sel
  }
  entries[idx.clamp(min=0, max=entries.length() - 1)].hint
}
