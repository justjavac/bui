# `@common` — shared event and identifier types

`@common` (`justjavac/bui-rabbita/common`) re-exports Rabbita 0.18 `common` types (`Keyboard`, `Mouse`, `Pos`, `Scroll`, `Viewport`, `Id`, `InstId`, `Enumerate`), so handlers interoperate with Rabbita-style event code.

Import `justjavac/bui-rabbita/common` (`@common`) in `moon.pkg`.

## Types at a glance

- **`Keyboard`**: getters `key()`, `code()`, `ctrl_key()`, `alt_key()`, `shift_key()`, `meta_key()`, `repeat()`, `location()` (full constructor in `pkg.generated.mbti`).
- **`Mouse` / `Pos`**: `m.client_pos()` (also `screen_pos()`, `offset_pos()`) returns `Pos`, a `pub(all)` struct with fields `x` and `y` (`Double`).
- **`Scroll` / `Viewport`**: `s.offset_pos()` plus `width()`/`height()` on `Scroll`; `Viewport` is a `pub(all)` struct with `width` and `height` (delivered by `@sub.on_resize`).
- **`Id` / `InstId`**: opaque identifiers (`Eq`/`Hash`) for keyed helpers.
- **`Enumerate` trait**: `fn tag(Self) -> String` — returns a stable string per enum branch (used by `Val::switch` and reconciliation keys).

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
