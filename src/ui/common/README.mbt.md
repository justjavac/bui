# `@common` — shared event and identifier types

`@common` (`justjavac/bui/ui/common`) re-exports types from `moonbit-community/rabbita/common` (`@rabbita_common`) via `pub using`. They have identical type identity to rabbita's types, so `@common` payloads interoperate directly with rabbita-style `Keyboard`, `Mouse`, `Scroll` and `Viewport` handlers.

- **`Keyboard` (opaque):** keyboard event payload with getters `key()`, `code()`, `alt_key()`, `ctrl_key()`, `shift_key()`, `meta_key()`, `is_composing()`, `repeat()`, `location()`, and constructor `Keyboard::new(key~, code~, alt_key~, ctrl_key~, shift_key~, meta_key~, is_composing~, repeat~, location~)`.
- **`Mouse` (opaque):** pointer payload with `screen_pos()`, `offset_pos()`, `client_pos()` and `Mouse::new(screen~, offset~, client~)`; each position is a `Pos`.
- **`Pos` (`pub(all) struct`):** 2D point with public fields `x : Double` and `y : Double` (also `Show`/`Debug`).
- **`Scroll` (opaque):** scroll payload with `offset_pos() -> Pos`, `width()` and `height()` (`Double` scroll extents) and `Scroll::new(offset~, width~, height~)`.
- **`Viewport` (`pub(all) struct`):** viewport size with public fields `width : Double` and `height : Double`; delivered by `@sub.on_resize`.
- **`Id` and `InstId` (opaque):** `Id` supports `Eq`, `Compare`, `Hash` and `Show`; `InstId` supports `Eq` and `Hash`. Used as stable identifiers where rabbita keys or instance IDs are expected.
- **`Enumerate` trait:** `pub(open) trait Enumerate { fn tag(Self) -> String }`. `tag` returns a stable identity for each logical branch of a value: the same branch returns the same tag, distinct branches return distinct tags. `@ui` uses it on `Status[T]` (`"pending"`, `"loaded"`, `"failed"`) and in `Val::switch` / `Val::enumerate` (`E : Enumerate + Eq`).

```mbt nocheck
enum Route {
  Home
  Settings
}

impl @common.Enumerate for Route with fn tag(self) -> String {
  match self {
    Home => "home"
    Settings => "settings"
  }
}

fn summarize(k : @common.Keyboard, m : @common.Mouse) -> String {
  let p = m.client_pos()
  k.key() + " @(" + p.x.to_string() + ", " + p.y.to_string() + ")"
}
```
