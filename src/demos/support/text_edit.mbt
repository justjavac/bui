// Single-line text draft editing from key events (mirrors upstream
// `bui_demos::text` `edit` / `Edit`).

///|
/// Outcome of `edit_text`: draft edited (`Typed`), confirmed (`Submit`), cancelled (`Leave`) or unchanged (`Ignored`).
///
/// Immutable enum deriving `Eq` (`==` works on `Edit` values; `Show`/`Debug` are
/// not derived). Returned alongside the new draft string in the `(String, Edit)`
/// tuple from `edit_text`. Note that `Typed` covers both printable insertion and
/// `BackSpace` (even `BackSpace` on an already-empty draft returns `Typed`), and
/// that `Leave`/`Submit`/`Ignored` always return the input `draft` unchanged.
#derive(Eq)
pub(all) enum Edit {
  /// Draft edited by appending one printable code point, or by `BackSpace` (also returned for `BackSpace` on an empty draft).
  Typed
  /// Confirm requested by `"Return"` or `"KP_Enter"`; draft string is unchanged.
  Submit
  /// Cancel/leave editing requested by `"Escape"`; draft string is unchanged.
  Leave
  /// Key not applied to the draft (unhandled key, Ctrl/Meta chord, control char or `max` reached); draft string is unchanged.
  Ignored
}

///|
fn drop_last_char(s : String) -> String {
  let chars = s.to_array()
  if chars.length() == 0 {
    return ""
  }
  let mut out = ""
  for i = 0; i < chars.length() - 1; i = i + 1 {
    out = out + chars[i].to_string()
  }
  out
}

///|
/// Feeds keyboard event `k` to single-line draft `draft` (limited to `max`
/// characters on insert); returns `(new_draft, outcome)`. Mirrors upstream
/// `text::edit`.
///
/// There is no cursor position parameter or stored cursor: insertion always
/// appends at the end of `draft` (`draft + key`) and `BackSpace` always deletes
/// from the end. All length limits and deletion units are Unicode code points
/// (`Char`, via `String::to_array()`), not UTF-8 bytes and not UTF-16 code units:
/// an emoji such as `"😀"` counts as 1 toward `max` and is removed whole by one
/// `BackSpace` (though multi-code-point grapheme clusters are not kept together
/// beyond their last code point). `max` gates only new character appends — it
/// never truncates an existing `draft` that is already longer than `max`.
///
/// Matching uses `key = k.key()` (in the `@ui` runtime `Keyboard.key` carries
/// typed text when present and otherwise the keysym name, so a typed space has
/// `key == " "`). Branches are evaluated in this order:
///
/// - `"Escape"`: returns `(draft, Edit::Leave)` with `draft` unchanged. Checked
///   before modifier checks, so it applies regardless of Ctrl/Alt/Meta/Shift or `max`.
/// - `"Return"` or `"KP_Enter"`: returns `(draft, Edit::Submit)` with `draft`
///   unchanged, also regardless of modifiers or `max`.
/// - `"BackSpace"`: removes the last Unicode code point of `draft` (`""` stays
///   `""`) and returns `(new_draft, Edit::Typed)`. Always returns `Edit::Typed`
///   even when `draft` was empty and unchanged, and ignores Ctrl/Meta modifiers
///   (so Ctrl+BackSpace deletes one code point, not a word) and `max`.
/// - Anything else (insertion branch): appends `key` and returns
///   `(draft + key, Edit::Typed)` only when all of these hold:
///   - `key` consists of exactly 1 code point (`key.to_array().length() == 1`), so
///     named keys like `"Tab"`, `"ArrowLeft"` or `"space"` (5 letters), empty
///     strings and multi-code-point strings are rejected. `" "` (space character,
///     code point 32) is a single code point and inserts a space.
///   - Neither Ctrl nor Meta is pressed (`!k.ctrl_key() && !k.meta_key()`), so
///     keyboard shortcuts do not type characters into `draft`. Alt, Shift,
///     `repeat` and `is_composing` are not checked (Shifted/Alt-typed characters
///     with `key` set to the resulting character are inserted).
///   - Code point value is `>= 32` and `!= 127` (rejects C0 control characters
///     such as newline, tab and carriage return plus DEL `127`; accepts space and
///     non-ASCII code points).
///   - Length check `draft.to_array().length() + 1 <= max` holds (current draft
///     code-point count plus the 1 new code point fits in `max`; `max <= 0` blocks
///     all insertion).
///
///   If any insertion condition fails, returns `(draft, Edit::Ignored)` with
///   `draft` unchanged. Cursor movement keys (`ArrowLeft`, `Home`, etc.) therefore
///   return `Ignored` and do not move a cursor. Pure function: never mutates `k`
///   or global state.
///
/// Example:
/// ```mbt nocheck
/// let key_ev = fn(k : String, ctrl : Bool) -> @common.Keyboard {
///   @common.Keyboard::new(
///     key=k,
///     code=k,
///     alt_key=false,
///     ctrl_key=ctrl,
///     shift_key=false,
///     meta_key=false,
///     is_composing=false,
///     repeat=false,
///     location=0,
///   )
/// }
/// let (d1, e1) = edit_text("ab", key_ev("c", false), 3)
/// let (d2, e2) = edit_text(d1, key_ev("d", false), 3)
/// let (d3, e3) = edit_text(d2, key_ev("BackSpace", false), 3)
/// let (d4, e4) = edit_text(d3, key_ev("Return", false), 3)
/// let d5 = edit_draft(d3, key_ev("Escape", false), 3)
/// // d1 == "abc" and e1 == Edit::Typed (appended at end)
/// // d2 == "abc" and e2 == Edit::Ignored (max 3 code points already reached)
/// // d3 == "ab" and e3 == Edit::Typed (BackSpace removed last code point)
/// // d4 == "ab" and e4 == Edit::Submit (draft unchanged on Return)
/// // d5 == "ab" (edit_draft discards Edit::Leave and returns only the draft)
/// ignore((d4, e4))
/// ignore((e1, e2, e3))
/// ignore(d5)
/// ```
pub fn edit_text(
  draft : String,
  k : @common.Keyboard,
  max : Int
) -> (String, Edit) {
  let key = k.key()
  match key {
    "Escape" => (draft, Edit::Leave)
    "Return" | "KP_Enter" => (draft, Edit::Submit)
    "BackSpace" => (drop_last_char(draft), Edit::Typed)
    _ => {
      let chars = key.to_array()
      if chars.length() == 1 &&
        !k.ctrl_key() &&
        !k.meta_key() &&
        chars[0].to_int() >= 32 &&
        chars[0].to_int() != 127 &&
        draft.to_array().length() + chars.length() <= max {
        (draft + key, Edit::Typed)
      } else {
        (draft, Edit::Ignored)
      }
    }
  }
}

///|
/// Convenience wrapper over `edit_text` returning only the updated draft string.
///
/// Evaluates `edit_text(draft, k, max)` and returns its first tuple component
/// (`.0`), discarding the `Edit` outcome. Follows exactly the same append-at-end,
/// `BackSpace`-removes-last-code-point and `max` code-point limit rules as
/// `edit_text`. Useful for simple text filters/search boxes that only need the
/// new string (note `Return` and `Escape` return `draft` unchanged and cannot be
/// distinguished from ignored keys here; call `edit_text` when `Submit`, `Leave`
/// or `Ignored` must be handled).
pub fn edit_draft(draft : String, k : @common.Keyboard, max : Int) -> String {
  edit_text(draft, k, max).0
}
