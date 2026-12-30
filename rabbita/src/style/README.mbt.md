# `@style`: typed styles for `@ui`

`@style` (`justjavac/bui-rabbita/style`) provides typed, CSS-like values for `@ui` nodes — no CSS strings.

## Building and resolving

- **`Style` vs `ComputedStyle`**: `Style` is an immutable sparse patch built with `Style::new()` and chained methods; `resolve` / `resolve_root` produce a fully resolved `ComputedStyle` using an optional `Theme` (`Theme::dark()` / `Theme::light()`).
- **Units**: `Color::rgb/rgba` uses `0..255` channels with `0..1` alpha (`Color::hex` returns `Color?`); `Dim::px` / `.width(px)` uses pixels; `Dim::pct(p)` takes `0..100` (`50.0` = 50%); `line_height` is a multiplier and `opacity` is `0..1`.
- **Spacing and borders**: `Edge::all`, `Edge::xy(h, v)`, `Edge::trbl(t, r, b, l)`, `Edge::zero()`. Chain `.border_box()` when combining fixed sizes with borders.
- **Merging and states**: `a.merge(b)` is right-biased (fields set in `b` win, `None` fields keep `a`); `.when(cond, patch)` applies `patch` conditionally. State overlays `.hover`, `.active`, `.focus`, `.disabled` apply in that order when `resolve` runs with `StateFlags`.
- **Layout and visibility**: `.flex_row()` / `.flex_col()` (or `.relative()` / `.absolute()` with `.left`/`.top`), `.width_dim` / `.height_dim` for percentages. `.visible(false)` hides painting while keeping layout space; `.display_none()` removes the node from layout.

## Motion and paint

- **Transitions**: `.transition([Transition::new("opacity", 160, easing=Easing::EaseOut)])` animates property changes over `ms` on the runtime clock.
- **Keyframes**: `Keyframes::new(name, [(0.0, s0), (1.0, s1)])` + `Animation::new(kf, ms, delay_ms=..., iterations=..., fill_mode=...)` applied via `.animation(...)` (`iterations < 0` loops forever; `fill_mode=Backwards` applies the first keyframe during `delay_ms`).
- **Effects**: `ClipPath::inset` takes **pixels** (`circle`/`polygon` take percentages), `Transform` and `Filter` support transforms, 3D perspective and software filters (`style-reference.md` has the full per-field semantics).

Import `justjavac/bui-rabbita/style` as `@style` in `moon.pkg`.

```mbt nocheck
fn button_computed() -> @style.ComputedStyle {
  let button = @style.Style::new()
    .border_box()
    .padding(@style.Edge::xy(12.0, 6.0))
    .bg(@style.Color::rgb(49, 50, 68))
    .fg(@style.Color::rgb(137, 180, 250))
    .radius(6.0)
    .hover(@style.Style::new().bg(@style.Color::rgb(69, 71, 90)))
    .transition([@style.Transition::new("background-color", 140)])

  let compact = button.merge(@style.Style::new().padding(@style.Edge::xy(8.0, 4.0)))
  let flags = { ..@style.StateFlags::none(), hover: true }
  @style.resolve(compact, theme=@style.Theme::dark(), flags=flags)
}
```

Full 70-field reference: [docs/style-reference.md](../../../docs/style-reference.md).
