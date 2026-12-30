// Re-exports of `moonbit-community/rabbita/common` types so `@rabbita_common` has the
// exact same type identity as rabbita event payload types.

///|
/// Shared event payload and identifier types re-exported from
/// `moonbit-community/rabbita/common` with identical type identity.
///
/// Because these are `pub using` re-exports rather than wrapper types, a value
/// typed as `Keyboard` here IS the same type as `@rabbita_common.Keyboard` (and
/// the `Keyboard` delivered by `@ui` element handlers and `@sub` window
/// subscriptions). Values can pass between Rabbita-style handlers, `@html`
/// event attributes, and `@sub` emitters with no conversion or adapter step.
///
/// Types in this re-export:
///
/// - `Keyboard` (opaque struct with `Debug`): keyboard event payload.
///   Construct with `Keyboard::new(key~, code~, alt_key~, ctrl_key~, shift_key~,
///   meta_key~, is_composing~, repeat~, location~)` (`location` is `Int32`).
///   Read with `key() -> String` (logical key such as `"a"` or `"Enter"`),
///   `code() -> String` (physical key / keysym string), modifier predicates
///   `alt_key()`, `ctrl_key()`, `shift_key()`, `meta_key()` (`Bool`),
///   `is_composing() -> Bool`, `repeat() -> Bool`, and `location() -> Int32`.
///   In `@ui`, `Session::key` populates `key` from non-empty event `text` (else
///   `keysym`), `code` from `keysym`, modifiers from the `mods` bitmask
///   (`shift` bit 1, `ctrl` bit 2, `alt` bit 4, `meta` bit 8), and sets
///   `is_composing = false`, `repeat = false`, `location = 0` - so `repeat()`
///   is not a reliable auto-repeat signal in `@ui` today.
/// - `Mouse` (opaque struct with `Debug`): pointer/mouse event payload.
///   Construct with `Mouse::new(screen~, offset~, client~)` (all `Pos`);
///   getters `screen_pos()`, `offset_pos()` and `client_pos()` each return a
///   `Pos`. In `@ui` (`Session::mouse_move`, press/release, wheel hit payloads)
///   all three positions are set to the same window-local `(x, y)` coordinate;
///   use `client_pos()` for comparisons against `Session` layout bounds.
/// - `Pos` (`pub(all)` struct with `Debug` and `Show`): 2D point/offset with
///   public fields `x : Double` and `y : Double` (pixels). Construct with
///   `{ x: ..., y: ... }` or field access `p.x`, `p.y`; `p.to_string()` renders
///   a debug string.
/// - `Scroll` (opaque struct with `Debug`): scroll event payload. Construct
///   with `Scroll::new(offset~, width~, height~)` (`width` and `height` are
///   `Double`); getters `offset_pos() -> Pos`, `width() -> Double` and
///   `height() -> Double`. In `@ui` `Session::wheel` (which also drives
///   `@sub.on_scroll`) `offset_pos()` carries the wheel delta `(dx, dy)` and
///   `width()`/`height()` are `0.0`, so treat `width`/`height` as
///   producer-defined rather than assuming viewport dimensions.
/// - `Viewport` (`pub(all)` struct with `Debug` and `Show`): viewport size with
///   public fields `width : Double` and `height : Double` (pixels). Delivered
///   by `@sub.on_resize` with the current window/viewport pixel size; field
///   access is `vp.width` / `vp.height` and `vp.to_string()` is available.
/// - `Id` (opaque identifier with `Eq`, `Hash`, `Compare` and `Show`) and
///   `InstId` (opaque identifier with `Eq` and `Hash`): stable tokens used by
///   Rabbita-style keyed/incremental helpers. Both are minted internally (their
///   `new` functions take internal key tokens and are hidden from public docs),
///   so receive them from helpers rather than constructing them yourself; use
///   `==` / `!=` and hashing for lookup, plus ordering and `id.to_string()` on
///   `Id`.
///
/// Shortcut handling note: `@sub.on_key_down` / `@sub.on_key_up` deliver
/// `Keyboard` payloads at window scope. When attaching hotkeys in `@ui`, keep
/// each hotkey on one channel only (DOM `on_keydown` bubbling OR `@sub.on_key_down`
/// subscriptions, since `@ui` `Session::key` fires both), and filter plain
/// shortcuts with `@ui.is_plain_shortcut` or prevent native input defaults with
/// `Attrs::prevent_key_default` as appropriate.
///
/// Example:
/// ```mbt nocheck
/// let k = Keyboard::new(
///   key="K",
///   code="KeyK",
///   alt_key=false,
///   ctrl_key=true,
///   shift_key=true,
///   meta_key=false,
///   is_composing=false,
///   repeat=false,
///   location=0,
/// )
/// ignore(k.key() == "K" && k.ctrl_key() && k.shift_key() && !k.alt_key())
/// let origin : Pos = { x: 10.0, y: 20.0 }
/// let m = Mouse::new(screen=origin, offset=origin, client={ x: 40.0, y: 50.0 })
/// let client : Pos = m.client_pos()
/// ignore(client.x + client.y + m.screen_pos().x + m.offset_pos().y)
/// let vp : Viewport = { width: 1024.0, height: 768.0 }
/// let s = Scroll::new(offset={ x: 0.0, y: 120.0 }, width=800.0, height=2400.0)
/// ignore(vp.width > 0.0 && vp.height > 0.0 && s.offset_pos().y == 120.0 && s.width() > 0.0 && s.height() > 0.0)
/// ```
pub using @rabbita_common {type Id, type InstId, type Keyboard, type Mouse, type Pos, type Scroll, type Viewport}

///|
/// `Enumerate` trait (`tag(Self) -> String`) re-exported from
/// `moonbit-community/rabbita/common` for stable logical branch tags.
///
/// Signature (also written `pub(open) trait Enumerate { fn tag(Self) -> String }`):
/// the trait is open for external implementations and has one method,
/// `fn tag(Self) -> String`. `Enumerate` re-exported here has the exact same
/// type identity as `@rabbita_common.Enumerate` and the `Enumerate` re-exported
/// by `@ui`.
///
/// Contract for `tag`:
/// - Values representing the same logical branch must return the same `String`
///   tag; distinct branches must return distinct tags.
/// - Typically the tag identifies the variant/branch constructor and ignores
///   varying payload data (for example both `Detail(1)` and `Detail(2)` map to
///   `"detail"`). Only include payload values in a tag when each payload should
///   be treated as a separate incremental branch.
/// - Tags must be deterministic and stable over the lifetime of the value; do
///   not use pointers, memory addresses, or random numbers.
///
/// Where it is used:
/// - Bounds `E : Enumerate + Eq` on `@ui` `Val::switch` and `Val::enumerate`
///   (and `switch_by` / `enumerate_by` on `E : Eq` take an explicit `by~`
///   function instead of requiring `Enumerate`). In bui's `@ui`, `Val::switch`
///   and `Val::enumerate` currently evaluate `f(self.evaluate())` on each read
///   and carry `Enumerate` as an API-compatibility bound; Rabbita's incremental
///   runtime uses `tag` to decide whether to keep or dispose an active branch.
/// - Implemented by `@ui.Status[T]` as `"pending"`, `"loaded"`, and `"failed"`.
/// - Call `tag` as `Enumerate::tag(value)` (always works) or `value.tag()` when
///   the method is in scope. Implement with
///   `impl Enumerate for MyType with fn tag(self) -> String { ... }` (from other
///   packages write `impl @common.Enumerate for MyType with fn tag(self) -> String { ... }`).
///
/// Example:
/// ```mbt nocheck
/// enum DocCommonRoute {
///   Home
///   Search(String)
///   Settings
/// }
///
/// impl Enumerate for DocCommonRoute with fn tag(self) -> String {
///   match self {
///     Home => "home"
///     Search(_) => "search"
///     Settings => "settings"
///   }
/// }
///
/// fn doc_common_route_key(route : DocCommonRoute) -> String {
///   Enumerate::tag(route)
/// }
/// ```
pub using @rabbita_common {trait Enumerate}
