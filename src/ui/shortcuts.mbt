// Keyboard shortcut helpers shared by root `on_keydown` handlers and
// `Session` key dispatch.

///|
/// Whether `k` is a non-repeat, non-composing press of exactly `key` with
/// `Ctrl`, `Alt` and `Meta` all released.
///
/// Exact matching rules (all must hold):
/// - `k.key() == key`: matches `Keyboard::key()` (the logical key string), NOT
///   `Keyboard::code()` (the physical keysym), and case-sensitively. Pass
///   `"p"`, `"P"` or check both for letter shortcuts.
/// - `!k.ctrl_key() && !k.alt_key() && !k.meta_key()`.
/// - `!k.repeat()` (key auto-repeat rejected).
/// - `!k.is_composing()` (IME composition rejected).
///
/// What is NOT restricted by this helper:
/// - `shift_key()` is ignored (`Shift` is allowed so an uppercase `key` such as
///   `"P"` produced with Shift matches; a shifted `"p"` would also match
///   `"p"` if `k.key()` reports `"p"`).
/// - `key` does not have to be a single character: named keys such as
///   `"Escape"`, `"Enter"`, `"ArrowLeft"` or `" "` match by exact string too.
///
/// Note: `Session::key` delivers a key to both DOM `on_keydown` bubbling and
/// `@sub.on_key_down` subscriptions — attach a shortcut in one place only.
/// (`Session::key`/`keyboard_from` synthesize `Keyboard` payloads with
/// `repeat=false` and `is_composing=false`, so the composition and repeat guards
/// mainly apply to caller-supplied `Keyboard` payloads and future native
/// composition/repeat flag plumbing.)
///
/// Use `Attrs::stop_plain_keydown()` on text `<input>`/`<textarea>` elements to
/// keep plain single-code-unit characters (`k.key().length() == 1` without
/// Ctrl/Alt/Meta, including Shift or auto-repeat) from bubbling into root
/// shortcut handlers without tracking `focused_input` in your model. Enter,
/// Escape, Tab, arrows and Ctrl/Alt/Meta chords still bubble.
///
/// Example:
/// ```mbt nocheck
/// let plain_p = @common.Keyboard::new(
///   key="p", code="KeyP", alt_key=false, ctrl_key=false, shift_key=false,
///   meta_key=false, is_composing=false, repeat=false, location=0,
/// )
/// let shift_p = @common.Keyboard::new(
///   key="P", code="KeyP", alt_key=false, ctrl_key=false, shift_key=true,
///   meta_key=false, is_composing=false, repeat=false, location=0,
/// )
/// let ctrl_p = @common.Keyboard::new(
///   key="p", code="KeyP", alt_key=false, ctrl_key=true, shift_key=false,
///   meta_key=false, is_composing=false, repeat=false, location=0,
/// )
/// let composing_p = @common.Keyboard::new(
///   key="p", code="KeyP", alt_key=false, ctrl_key=false, shift_key=false,
///   meta_key=false, is_composing=true, repeat=false, location=0,
/// )
/// assert_true(is_plain_shortcut(plain_p, "p"))
/// assert_false(is_plain_shortcut(plain_p, "P"))
/// assert_false(is_plain_shortcut(plain_p, "KeyP"))
/// assert_true(is_plain_shortcut(shift_p, "P"))
/// assert_false(is_plain_shortcut(shift_p, "p"))
/// assert_false(is_plain_shortcut(ctrl_p, "p"))
/// assert_false(is_plain_shortcut(composing_p, "p"))
/// ```
///
/// Wiring into a root `on_keydown` handler while keeping text inputs quiet:
/// ```mbt nocheck
/// let app = App::new(fn() -> Val[Html] {
///   let (n, emit) = create_pure_state(0, update=fn(n : Int, _msg : Int) -> Int { n + 1 })
///   n.view(fn(v : Int) -> Html {
///     @html.div(
///       on_keydown=@cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
///         if is_plain_shortcut(k, "p") || is_plain_shortcut(k, "P") {
///           emit(1)
///         } else {
///           @cmd.none
///         }
///       }),
///       [
///         @html.span("count=" + v.to_string()),
///         @html.input(id="editor", attrs=@html.Attrs::build().stop_plain_keydown()),
///       ],
///     )
///   })
/// })
/// let s = app.mount_headless(width=240, height=80)
/// let _ = s.key("p", "p", 0)
/// assert_true(s.has_text("count=1"))
/// let _ = s.focus_id("editor")
/// let _ = s.key("p", "p", 0)
/// assert_true(s.has_text("count=1"))
/// assert_true(s.native_input_text("editor") == Some("p"))
/// s.free()
/// reset_runtime()
/// @kit.text_sync()
/// ```
pub fn is_plain_shortcut(k : @common.Keyboard, key : String) -> Bool {
  k.key() == key &&
  !k.ctrl_key() &&
  !k.alt_key() &&
  !k.meta_key() &&
  !k.repeat() &&
  !k.is_composing()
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
