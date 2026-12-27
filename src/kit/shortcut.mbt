// Shortcut string normalization and runtime-remappable shortcut table
// (pure MoonBit; fixes silent traps in raw `BK_bind` combo strings and adds
// rebinding / unbinding for user-customizable hotkeys).

///|
fn sc_ascii_lower(s : String) -> String {
  let sb = StringBuilder()
  let lows = "abcdefghijklmnopqrstuvwxyz".to_array()
  for c in s {
    let code = c.to_int()
    if code >= 65 && code <= 90 {
      sb.write_char(lows[code - 65])
    } else {
      sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
fn sc_sub_chars(cs : Array[Char], a : Int, b : Int) -> String {
  let sb = StringBuilder()
  for i = a; i < b; i = i + 1 {
    if i >= 0 && i < cs.length() {
      sb.write_char(cs[i])
    }
  }
  sb.to_string()
}

///|
fn sc_find_plus(cs : Array[Char], from : Int) -> Int {
  for i = from; i < cs.length(); i = i + 1 {
    if cs[i] == '+' {
      return i
    }
  }
  -1
}

///|
fn sc_is_mod_name(low : String) -> Bool {
  low == "ctrl" || low == "control" || low == "shift" || low == "alt" || low == "option"
}

///|
fn sc_key_canonical(raw : String) -> String? {
  if raw.is_empty() {
    return None
  }
  let t = raw.trim().to_owned()
  if t.is_empty() {
    return Some("space")
  }
  if t == "+" {
    return Some("+")
  }
  if t.contains("+") {
    return None
  }
  match sc_ascii_lower(t) {
    "enter" | "return" => Some("Return")
    "kp_enter" | "kpenter" => Some("KP_Enter")
    "esc" | "escape" => Some("Escape")
    "space" => Some("space")
    "tab" => Some("Tab")
    "backspace" => Some("BackSpace")
    "delete" | "del" => Some("Delete")
    "insert" | "ins" => Some("Insert")
    "left" => Some("Left")
    "right" => Some("Right")
    "up" => Some("Up")
    "down" => Some("Down")
    "home" => Some("Home")
    "end" => Some("End")
    _ => {
      let cs = t.to_array()
      if cs.length() == 1 {
        let code = cs[0].to_int()
        if code >= 65 && code <= 90 {
          let lows = "abcdefghijklmnopqrstuvwxyz".to_array()
          let sb = StringBuilder()
          sb.write_char(lows[code - 65])
          return Some(sb.to_string())
        }
      }
      Some(t)
    }
  }
}

///|
/// Parses a combo into `(mods_mask, canonical_key)` with kit's modifier mask
/// (`MOD_SHIFT | MOD_CTRL | MOD_ALT`). Unknown tokens before the last `+`
/// (such as unsupported `meta`/`cmd`/`super` or typos) are rejected as `None`
/// rather than silently dropped like `bk_combo_parse`.
fn sc_parse_combo(combo : String) -> (Int, String)? {
  if combo.is_empty() {
    return None
  }
  let cs = combo.to_array()
  let n = cs.length()
  let mut pos = 0
  let mut mods = 0
  let mut key_raw = ""
  while true {
    let plus = sc_find_plus(cs, pos)
    if plus < 0 || plus == n - 1 {
      key_raw = sc_sub_chars(cs, pos, n)
      break
    }
    let tok = sc_ascii_lower(sc_sub_chars(cs, pos, plus).trim().to_owned())
    match tok {
      "ctrl" | "control" => mods = mods | MOD_CTRL
      "shift" => mods = mods | MOD_SHIFT
      "alt" | "option" => mods = mods | MOD_ALT
      _ => return None
    }
    pos = plus + 1
  }
  let key = match sc_key_canonical(key_raw) {
    Some(k) => k
    None => return None
  }
  if sc_is_mod_name(sc_ascii_lower(key)) {
    return None
  }
  Some((mods, key))
}

///|
/// Normalizes a human-typed shortcut combo into kit's canonical C binding
/// string `ctrl+shift+alt+Key` (modifier prefixes lowercase, fixed order
/// `ctrl`, `shift`, `alt`, canonical keysym last), e.g. `"Ctrl + N"` ->
/// `Some("ctrl+n")` and `"Control+Enter"` -> `Some("ctrl+Return")`. Returns
/// `None` when the combo is invalid or unsupported.
///
/// Rules (pure MoonBit, no context or node required):
/// - Modifiers before `+` are trimmed and matched case-insensitively:
///   `ctrl`/`control` (`MOD_CTRL`), `shift` (`MOD_SHIFT`), `alt`/`option`
///   (`MOD_ALT`). Any input order works and duplicate modifiers collapse via
///   the bitmask (`"shift+CTRL+shift+k"` -> `"ctrl+shift+k"`).
/// - The final token is the key, trimmed. Case-insensitive aliases map to kit/
///   X11 keysym names: `enter`/`return` -> `"Return"`, `kp_enter`/`kpenter` ->
///   `"KP_Enter"`, `esc`/`escape` -> `"Escape"`, `space` (or a whitespace-only
///   key token such as `" "`) -> `"space"`, `tab` -> `"Tab"`, `backspace` ->
///   `"BackSpace"`, `delete`/`del` -> `"Delete"`, `insert`/`ins` -> `"Insert"`,
///   `left`/`right`/`up`/`down`/`home`/`end` -> `"Left"`/`"Right"`/`"Up"`/
///   `"Down"`/`"Home"`/`"End"`.
/// - A single ASCII letter key is lowercased (`"N"` -> `"n"`). Other keysyms
///   not in the alias table are passed through trimmed with original case
///   (`"F1"`, `"KP_1"`, etc. — kit's C `bk_keysym_is` compares keysyms
///   ASCII case-insensitively). A literal `"+"` key is written `"+"` or
///   `"ctrl++"` and stays `"+"`.
///
/// Returns `None` for: empty string `""` (note `" "` is `"space"`), bare
/// modifier names (`"ctrl"`, `"option"`, ...), trailing modifiers with an
/// attached `+` (`"ctrl+"`, `"ctrl+shift+"`), non-modifier tokens before `+`
/// (`"a+b"`, `"meta+s"`, `"cmd+k"`, `"super+n"`, typos like `"ctrrl+s"`), and
/// unsupported platform modifiers `meta`/`cmd`/`command`/`super` which kit's
/// `MOD_SHIFT|MOD_CTRL|MOD_ALT` mask cannot match (rejected explicitly instead
/// of being silently dropped by C `bk_combo_parse` into a plain letter key).
///
/// Example:
/// ```mbt nocheck
/// let enter = shortcut_normalize("Ctrl + Enter")
/// let ordered = shortcut_normalize("Option + Shift + Control + N")
/// let plus_key = shortcut_normalize("ctrl++")
/// let space = shortcut_normalize(" ")
/// let bad_meta = shortcut_normalize("Meta+S")
/// let bare_mod = shortcut_normalize("Ctrl")
/// let trailing = shortcut_normalize("ctrl+")
/// let _ = (enter, ordered, plus_key, space)
/// let _ = (bad_meta, bare_mod, trailing)
/// ```
pub fn shortcut_normalize(combo : String) -> String? {
  match sc_parse_combo(combo) {
    None => None
    Some((mods, key)) => {
      let parts : Array[String] = []
      if (mods & MOD_CTRL) != 0 {
        parts.push("ctrl")
      }
      if (mods & MOD_SHIFT) != 0 {
        parts.push("shift")
      }
      if (mods & MOD_ALT) != 0 {
        parts.push("alt")
      }
      parts.push(key)
      Some(parts.join("+"))
    }
  }
}

///|
/// Runtime-remappable keyboard shortcut table mapping normalized key combos
/// to host-chosen integer `token` values (pure MoonBit, no node tree, context
/// or window dependency; thread-unsafe like other MoonBit heap objects, use
/// from the main/UI thread).
///
/// Why prefer `ShortcutMap` + `shortcut_normalize` over `Context::bind` for
/// app hotkeys (especially user-customizable ones):
/// - `Context::bind` registers into kit's C `BK_bind` table, which is append-only
///   with a hard cap of `BK_MAX_KEYS` = 64 entries per context and first-match
///   wins: re-binding an already-bound combo never overrides its old token,
///   extra bindings past 64 are silently dropped, and there is no C unbind.
///   C `Context::bind` also checks shortcuts AFTER widget/popup handling and
///   skips `ctx.bind` shortcuts entirely whenever a widget holds keyboard focus
///   (`ctx.focus() is Some(_)`). When a C binding does fire, kit emits a
///   `EventKind::Call` event carrying the token (`ev.token()`).
/// - `ShortcutMap` has no 64-entry cap, replaces an existing combo's token in
///   place, supports `unbind`, `token_for` lookup and `clear`, and lets YOU
///   choose where in input handling to match so hotkeys can also fire while
///   typing in focused widgets (or only when unfocused — your handler decides).
///
/// Matching rules (`match_key`, compatible with kit's `key_mods_match` and
/// `bk_keysym_is`): modifiers are masked with `MOD_SHIFT | MOD_CTRL | MOD_ALT`
/// (so `MOD_BUTTON1`/`2`/`3` and `MOD_FROM_TOUCH` bits in `mods` are ignored)
/// and must match the binding's modifier bits EXACTLY (`"s"` does not match
/// `Ctrl+S`, and `"ctrl+s"` does not match `Ctrl+Shift+S`). Keysyms are
/// canonicalized with the same aliases as `shortcut_normalize` (`"Enter"` and
/// `"Return"` match, `"Esc"` and `"Escape"` match) and compared ASCII
/// case-insensitively (`"N"` matches `"n"`). Duplicate-combo conflicts are
/// prevented by `bind` (one entry per normalized `(mods, key)`), so first-match
/// iteration in `pairs` never picks a stale duplicate unless `pairs` was
/// mutated directly.
///
/// Typical use: call `match_key` from a key event handler — e.g. inside a
/// `CustomClass` `event` callback for `CustomEventKind::Key` pass `ev.keysym`
/// and `ev.mods`, or in an `EventKind::Key` handler (events-enabled node or
/// host callback) pass `k.keysym` from `ev.key()` and `ev.a.to_int()` (event
/// `mods` field). When `match_key` returns `Some(token)`, run your action and
/// consume the key: return `true` from `CustomClass.event` (or `Context::key_taken()`
/// when handling an `EventKind::Key` host event before `Context::key` finishes
/// dispatching, which makes `Context::key` return `true` and skips widgets and
/// C shortcuts). If you forward the key to `ctx.key(text, keysym, mods)` after
/// an unhandled `match_key`, kit still sees normal widget keys.
///
/// `pub(all)` exposes `pairs` for inspection/literal construction; prefer
/// `bind`/`unbind` so stored `mods` stay masked to the three modifier bits and
/// stored keys stay canonical lowercase (`match_key` compares stored fields
/// directly without re-normalizing stored entries).
///
/// Example:
/// ```mbt nocheck
/// let map = ShortcutMap::new()
/// let _ = map.bind("Ctrl+S", 10)
/// let _ = map.bind("Ctrl+S", 11)
/// let rebound = map.token_for("control+s")
/// let hit = map.match_key("s", MOD_CTRL | MOD_BUTTON1)
/// let extra_shift = map.match_key("s", MOD_CTRL | MOD_SHIFT)
/// let _ = map.bind("escape", 20)
/// let esc_hit = map.match_key("Esc", 0)
/// let removed = map.unbind("Escape")
/// let size_after = map.size()
/// let _ = (rebound, hit, extra_shift)
/// let _ = (esc_hit, removed, size_after)
/// ```
pub(all) struct ShortcutMap {
  /// Stored `(mods, key_lower, token)` entries in insertion order, where `mods`
  /// holds only `MOD_CTRL | MOD_SHIFT | MOD_ALT` bits and `key_lower` is the
  /// canonical key's ASCII lowercase form (e.g. `"return"`, `"n"`, `"f1"`).
  /// Prefer `bind`/`unbind`/`clear` over direct edits; entries with unmasked
  /// button bits or non-lowercase `key_lower` here will not match `match_key`.
  pairs : Array[(Int, String, Int)]
}

///|
/// Creates an empty `ShortcutMap` with zero bindings (`size() == 0`,
/// `match_key` returns `None` for everything until `bind` is called).
/// Pure MoonBit allocation; no C context or node required.
pub fn ShortcutMap::new() -> ShortcutMap {
  { pairs: [] }
}

///|
/// Returns the number of currently bound distinct combos. With bindings made
/// through `bind`, this equals the number of unique normalized `(modifiers,
/// key)` combinations (multiple different combos pointing to the same
/// `token` still count separately; rebinding one combo does not increase
/// `size()`).
pub fn ShortcutMap::size(self : ShortcutMap) -> Int {
  self.pairs.length()
}

///|
/// Removes all bindings from `self` in place (`size()` becomes `0`), keeping
/// the `ShortcutMap` reusable for subsequent `bind` calls. Does not touch any
/// `Context` or C `BK_bind` table (those are independent).
pub fn ShortcutMap::clear(self : ShortcutMap) -> Unit {
  self.pairs.clear()
}

///|
/// Binds `combo` to integer `token`, returning `true` on success or `false`
/// (with the table left completely unchanged) when `combo` fails
/// `shortcut_normalize`'s grammar (see `shortcut_normalize` for accepted
/// modifiers, key aliases and rejected `meta`/`cmd`/`super` forms).
///
/// Parsing uses the same `(mods, canonical_key)` parser as `shortcut_normalize`
/// and then ASCII-lowercases `canonical_key` for storage, so spelling, case and
/// modifier-order variations that canonicalize to the same key match the same
/// slot: `"Ctrl+S"`, `"control+s"`, `"CTRL + s"` all normalize to mods
/// `MOD_CTRL` and key `"s"`. If an entry with that exact `(mods, key_lower)`
/// already exists, its token is replaced IN PLACE (keeping its position in
/// `pairs` and not increasing `size()`); otherwise a new `(mods, key_lower, token)`
/// entry is appended at the end.
///
/// `token` is any `Int` (including `0` or negative values); tokens are opaque
/// tags compared/returned verbatim, and multiple distinct combos MAY share
/// one `token` (token uniqueness is not enforced, combo uniqueness is).
pub fn ShortcutMap::bind(self : ShortcutMap, combo : String, token : Int) -> Bool {
  match sc_parse_combo(combo) {
    None => false
    Some((mods, key)) => {
      let kl = sc_ascii_lower(key)
      for i in 0..<self.pairs.length() {
        let e = self.pairs[i]
        if e.0 == mods && e.1 == kl {
          self.pairs[i] = (mods, kl, token)
          return true
        }
      }
      self.pairs.push((mods, kl, token))
      true
    }
  }
}

///|
/// Removes the binding for `combo` after normalizing it with the same parser
/// as `bind` (`"Ctrl+S"`, `"control+s"` and `"Control + S"` all refer to the
/// same binding). Returns `true` if a matching binding was found and removed
/// (entries after it shift down one index, `size()` decreases by 1), or `false`
/// if `combo` is invalid or no binding matched (`size()` unchanged).
/// Unbinding by `combo` is independent of `token`: if another combo shares
/// the same `token`, that other binding is not removed.
pub fn ShortcutMap::unbind(self : ShortcutMap, combo : String) -> Bool {
  match sc_parse_combo(combo) {
    None => false
    Some((mods, key)) => {
      let kl = sc_ascii_lower(key)
      for i in 0..<self.pairs.length() {
        let e = self.pairs[i]
        if e.0 == mods && e.1 == kl {
          ignore(self.pairs.remove(i))
          return true
        }
      }
      false
    }
  }
}

///|
/// Returns `Some(token)` for the token currently bound to `combo`, or `None`
/// when `combo` is unbound or fails combo parsing (same normalization rules
/// as `bind`/`unbind`: modifier order and case and key case/aliases do not
/// affect lookup — e.g. bound `"Ctrl+Enter"` is found by `token_for("control+return")`).
/// Pure lookup: never adds, removes or reorders bindings. Use `token_for` for
/// settings UI display/model checks by combo string, and `match_key` for
/// matching live key events with runtime modifier masks.
pub fn ShortcutMap::token_for(self : ShortcutMap, combo : String) -> Int? {
  match sc_parse_combo(combo) {
    None => None
    Some((mods, key)) => {
      let kl = sc_ascii_lower(key)
      for e in self.pairs {
        if e.0 == mods && e.1 == kl {
          return Some(e.2)
        }
      }
      None
    }
  }
}

///|
/// Matches a live key event (`keysym` plus runtime modifier mask `mods`)
/// against the bindings and returns the matched binding's `token` as
/// `Some(token)`, or `None` if nothing matches. Pure read-only query on
/// `self` (`self.pairs` is not modified).
///
/// Parameters:
/// - `keysym`: key name from the event (e.g. `KeyInfo.keysym` from `ev.key()`,
///   or `ev.keysym` from a `CustomEvent` — `"n"`, `"Return"`, `"Enter"`,
///   `"Esc"`, `"F1"`). Canonicalized with the exact same key alias rules as
///   `shortcut_normalize` (so `"Enter"` matches `"Return"`, `"Esc"` matches
///   `"Escape"`, `"del"` matches `"Delete"`, `" "` matches `"space"`), then
///   ASCII-lowercased — so matching is ASCII case-insensitive for all keys.
///   Passing `""` (empty keysym) returns `None` immediately (unlike a space
///   `" "` which means `"space"`). Note `""` on a `Key` event that only typed
///   `text` without keysym won't match unless you pass a non-empty `keysym`.
/// - `mods`: runtime modifier bitmask (e.g. `ev.mods` on `CustomEvent` or
///   `ev.a.to_int()` on `EventKind::Key` events, NOT a `KeyInfo` field —
///   `KeyInfo` only holds `text` and `keysym`).
///
/// Modifier and conflict rules:
/// - Incoming `mods` is masked with `MOD_SHIFT | MOD_CTRL | MOD_ALT` (value
///   `7`), so held mouse button bits (`MOD_BUTTON1`/`2`/`3` = `8`/`16`/`32`),
///   `MOD_FROM_TOUCH` (`64`) and any other high bits are IGNORED. You can
///   safely pass `ev.mods` from a pointer/key event without stripping button
///   state yourself.
/// - Masked `mods` must equal the binding's modifier mask EXACTLY (matching
///   kit's C `key_mods_match`): extra Shift/Ctrl/Alt prevents a match (a bound
///   `"Ctrl+S"` does not fire on `Ctrl+Shift+S` unless `"Ctrl+Shift+S"` was
///   also bound), and a plain `"s"` binding does not match `Ctrl+S`.
/// - Because `bind` keeps at most one entry per `(mods, key_lower)` combo,
///   there are no ambiguous duplicate-combo matches; `match_key` returns the
///   single bound `token` (`Some(t)`) on the first match in `pairs` order.
///   Returns `None` when nothing matches (never consumes input by itself —
///   your caller decides whether to call `Context::key_taken()` or return
///   `true` from a `CustomClass` handler).
pub fn ShortcutMap::match_key(self : ShortcutMap, keysym : String, mods : Int) -> Int? {
  let m = mods & (MOD_SHIFT | MOD_CTRL | MOD_ALT)
  let kc = match sc_key_canonical(keysym) {
    Some(k) => sc_ascii_lower(k)
    None => return None
  }
  for e in self.pairs {
    if e.0 == m && e.1 == kc {
      return Some(e.2)
    }
  }
  None
}
