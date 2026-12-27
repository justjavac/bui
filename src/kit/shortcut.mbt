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
/// string (`"ctrl+shift+alt+Key"`, e.g. `"Ctrl + N"` -> `Some("ctrl+n")`), or
/// `None` when the combo is invalid or unsupported.
///
/// Normalization performed:
/// - modifier names case-insensitive (`ctrl`/`control`, `shift`, `alt`/`option`),
///   whitespace around tokens trimmed, fixed modifier order `ctrl`, `shift`, `alt`;
/// - key aliases mapped to kit/X11 keysym strings (`enter` -> `Return`,
///   `esc` -> `Escape`, `space`/`" "` -> `space`, `tab` -> `Tab`,
///   `backspace` -> `BackSpace`, `del` -> `Delete`, arrows/`home`/`end`);
/// - literal `"+"` key supported (`"+"` or `"ctrl++"`).
///
/// Returns `None` for empty combos, bare modifier names (`"ctrl"`), malformed
/// `ctrl+` strings, unknown tokens before `+`, and modifiers kit's `BK_bind`
/// mask cannot match (`meta`/`cmd`/`super` — rejected explicitly instead of
/// silently becoming a plain letter shortcut).
///
/// ```mbt nocheck
/// assert_true(@kit.shortcut_normalize("Ctrl + Enter") == Some("ctrl+Return"))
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
/// Runtime-remappable shortcut table (pure MoonBit, no node tree dependency).
///
/// Why use this instead of `Context::bind` for user-customizable hotkeys:
/// kit's C `BK_bind` table is append-only (up to 64 entries, first match wins),
/// so binding an existing combo again never overrides the old token and there
/// is no unbind. `ShortcutMap` replaces an existing combo's token in place,
/// supports `unbind`, has no fixed 64-entry cap, normalizes combo strings via
/// `shortcut_normalize`, and matches modifier/key rules compatible with kit
/// (`(mods & (MOD_SHIFT | MOD_CTRL | MOD_ALT))` exact match, keysym ASCII
/// case-insensitive, button bits in `mods` ignored).
///
/// Typical use: call `match_key(info.keysym, ev_mods)` inside a host/node
/// `EventKind::Key` handler; when it returns `Some(token)` dispatch the action
/// and consume the key (e.g. `ctx.key_taken()`).
///
/// ```mbt nocheck
/// let map = @kit.ShortcutMap::new()
/// let _ = map.bind("Ctrl+N", 1)
/// assert_true(map.match_key("n", @kit.MOD_CTRL) == Some(1))
/// ```
pub(all) struct ShortcutMap {
  /// Stored `(mods, key_lower, token)` bindings (prefer `bind`/`unbind` methods).
  pairs : Array[(Int, String, Int)]
}

///|
/// Creates an empty `ShortcutMap`.
pub fn ShortcutMap::new() -> ShortcutMap {
  { pairs: [] }
}

///|
/// Number of currently bound combos.
pub fn ShortcutMap::size(self : ShortcutMap) -> Int {
  self.pairs.length()
}

///|
/// Removes all bindings.
pub fn ShortcutMap::clear(self : ShortcutMap) -> Unit {
  self.pairs.clear()
}

///|
/// Binds `combo` to `token`, replacing the token in place if that normalized
/// combo is already bound (modifier/key order and case variations like
/// `"Ctrl+S"` and `"control+s"` refer to the same binding). Returns `true` on
/// success, or `false` and leaves the table unchanged if `combo` is invalid
/// (see `shortcut_normalize`).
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
/// Removes the binding for `combo` (case/spelling normalized). Returns `true`
/// if a binding was removed, `false` if none matched or `combo` is invalid.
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
/// Looks up the token currently bound to `combo` (`None` if unbound or
/// `combo` is invalid).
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
/// Matches a key event (`keysym`, `mods` e.g. `KeyInfo.keysym` plus event
/// modifier bits) against the table and returns its bound `token` or `None`.
///
/// Modifier comparison masks `mods` with `MOD_SHIFT | MOD_CTRL | MOD_ALT`
/// (so `MOD_BUTTON*` bits and unrelated flags do not break matching) and
/// requires exact modifier equality, matching kit's `key_mods_match`.
/// Keysym comparison is ASCII case-insensitive with the same key aliases as
/// `shortcut_normalize` (`"Enter"` also matches bound `"Return"`).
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
