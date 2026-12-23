// Single-line text draft editing from key events (mirrors upstream
// `bui_demos::text` `edit` / `Edit`).

///|
/// Outcome of `edit_text`: draft edited (`Typed`), confirmed (`Submit`), cancelled (`Leave`) or unchanged (`Ignored`).
#derive(Eq)
pub(all) enum Edit {
  Typed
  Submit
  Leave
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
/// Feeds key `k` to `draft` (up to `max` characters); returns the new draft
/// and what happened. Matches upstream `text::edit` (`k.key()` carries the
/// typed text or the keysym name in our runtime).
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
/// `Edit` convenience wrapper returning only the updated draft.
pub fn edit_draft(draft : String, k : @common.Keyboard, max : Int) -> String {
  edit_text(draft, k, max).0
}
