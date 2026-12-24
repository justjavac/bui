// Keyboard shortcut helpers shared by root `on_keydown` handlers and
// `Session` key dispatch.

///|
/// Whether `k` is a single press of `key` without `Ctrl`, `Alt` or `Meta` and
/// without key auto-repeat (`Shift` is allowed so uppercase `key` values such as
/// `"P"` match). Match case exactly: pass `"p"` or `"P"` (or check both).
///
/// Note: `Session::key` delivers a key to both DOM `on_keydown` bubbling and
/// `@sub.on_key_down` subscriptions — attach a shortcut in one place only.
///
/// Use `Attrs::stop_plain_keydown()` on text `<input>`/`<textarea>` elements to
/// keep typed characters from bubbling into root shortcut handlers without
/// tracking `focused_input` in your model.
///
/// ```mbt nocheck
/// @html.div(
///   on_keydown=@cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
///     if @ui.is_plain_shortcut(k, "p") || @ui.is_plain_shortcut(k, "P") {
///       emit(Msg::TogglePause)
///     } else {
///       @cmd.none
///     }
///   }),
///   [...],
/// )
/// ```
pub fn is_plain_shortcut(k : @common.Keyboard, key : String) -> Bool {
  k.key() == key &&
  !k.ctrl_key() &&
  !k.alt_key() &&
  !k.meta_key() &&
  !k.repeat()
}

///|
/// Plain single-code-unit text keys (letters, digits, space, punctuation) that
/// insert characters into a text control. Enter, Escape, Tab, arrow keys and
/// modified chords (`Ctrl+C`, `Alt+...`) are intentionally excluded so form
/// submit and modal-dismiss shortcuts still work.
fn is_plain_text_key(k : @common.Keyboard) -> Bool {
  !k.ctrl_key() &&
  !k.alt_key() &&
  !k.meta_key() &&
  k.key().length() == 1
}
