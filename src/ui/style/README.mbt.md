# `@style`: typed styles for `@ui`

`@style` (`justjavac/bui/ui/style`) provides typed, CSS-like style values bridged into layout and painting by `@ui`:

- `Style`: an immutable, sparse patch (every field starts `None`) with fluent builder methods.
- `ComputedStyle`: fully resolved values produced by `resolve` / `resolve_root` for layout, paint and animation.
- Value types: `Color` (RGB `0..255`, alpha `0..1`), `Dim` (`Px` pixels, `Percent` in `0..100` units, `Auto`), `Edge`, `Border`, `Corners`, `Shadow` and `Paint` (solid, linear and radial gradients).
- Effects and motion: `Transform`, `Origin`, `Filter` (plus `backdrop_filter`), `ClipPath`, `MixBlendMode`, and animation types `Transition`, `Keyframes`, `Animation`, `Easing`.

## Building, merging and overriding

Chain methods on `Style::new()`; builders return new values without mutating the receiver. Use `.width_dim(Dim::pct(50.0))` for percentages (`50.0` = 50%, not `0.5`) and `.width(...)` for pixels. `a.merge(b)` is right-biased: fields set in `b` override `a` (so `.padding(Edge::zero())` or `.opacity(0.0)` explicitly reset values), unset fields of `b` keep `a`'s values, and state overlays merge recursively. Use `.when(cond, patch)` to apply a patch conditionally.

State variants attach overlay patches via `.hover(s)`, `.active(s)`, `.focus(s)` and `.disabled(s)`. When `resolve(style, parent?=..., theme?=..., flags?=..., anim?=...)` runs, overlays apply according to `StateFlags` in the order `hover` -> `active` -> `focus` -> `disabled`. Full resolution order is: theme defaults -> inherited text fields from `parent` -> base `style` -> state overlays -> `anim` patch. `.visible(false)` hides painting and hit testing while reserving layout space; `.display_none()` removes the element from layout.

## Layout and `@ui` bridge

`to_crater_style(cs)` maps a `ComputedStyle` to `mizchi/css/style.Style`. `compute_layout(spec, width, height)` lays out a `LayoutSpec` tree of `ComputedStyle` nodes and returns `LayoutBox` rectangles with `.find(id)` and `.flatten()` helpers. Inside `@ui`, element `Style` patches (such as `style` attributes in `@ui/html`) are resolved with the active `Theme` and `StateFlags` and laid out through these functions; transforms, filters and gradients are applied by the `@ui` paint pass.

```mbt nocheck
let accent = @style.Color::rgb(137, 180, 250)
let button = @style.Style::new()
  .border_box()
  .padding(@style.Edge::xy(12.0, 6.0))
  .bg(@style.Color::rgb(49, 50, 68))
  .fg(accent)
  .radius(6.0)
  .hover(@style.Style::new().bg(@style.Color::rgb(69, 71, 90)).fg(@style.Color::white()))
  .transition([@style.Transition::new("background-color", 140, easing=@style.Easing::EaseOut)])

let compact = button.merge(@style.Style::new().padding(@style.Edge::xy(8.0, 4.0)))
let flags = { ..@style.StateFlags::none(), hover: true }
let computed = @style.resolve(compact, theme=@style.Theme::dark(), flags=flags)
let tree = @style.compute_layout(
  @style.LayoutSpec::new("btn", computed, children=[
    @style.LayoutSpec::new("label", @style.resolve_root(@style.Style::new().fg(accent))),
  ]),
  320.0,
  200.0,
)
```
