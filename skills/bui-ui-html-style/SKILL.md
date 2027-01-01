---
name: bui-ui-html-style
description: >-
  Build and style user interfaces with bui's typed @html elements/Attrs and @style builders instead of CSS strings. Use when creating layouts (flex row/column, grid, positioning, spacing, scrolling, sizing), colors/backgrounds/gradients/borders/shadows, typography and fonts, hover/active/focus/disabled states, transitions or keyframe animations, transforms, filters or clip paths, text inputs/textareas/selects/checkboxes/sliders and their events, or embedding/caching a custom-painted canvas inside a @ui view. Also use when porting CSS strings or Rabbita class-based styling into typed MoonBit Style values.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.1.0"
---

# `@html` + typed `@style` UI development

`bui` has **no CSS engine and no `<style>` element**. `@html` builds a `Html` tree (`HText`, `HElement`, `HFragment`, `HNothing` — no browser DOM); `@style` (`justjavac/bui-rabbita/style`) builds immutable `Style` patches resolved to `ComputedStyle` and laid out through `mizchi/crater-layout`, then painted by BUI's rasterizer.

`moon.pkg` imports used in examples: `"justjavac/bui-rabbita" @ui`, `"justjavac/bui-rabbita/html" @html`, `"justjavac/bui-rabbita/style" @style`, `"justjavac/bui-rabbita/cmd" @cmd`, `"justjavac/bui-rabbita/common" @common`, plus `"justjavac/bui/kit" @kit` for `@ui.canvas`. Full 70-field table: `docs/style-reference.md` (generated and checked in CI).

## 1. `@html` elements, children and attributes

All 116 element constructors live in `rabbita/src/html/elements_gen.mbt` (`div`, `span`, `button`, `input`, `textarea`, `select`, `option`, `h1`…`h6`, `p`, `a`, `label`, `form`, `table`…). Generic helpers: `@html.text(s)`, `@html.fragment(xs)`, `@html.node(tag, attrs, child)`, `@html.element(tag, attrs, children)`, `@html.nothing`.

Container constructors take named options first and `child` last (positional or named `child=`):

```mbt
enum Msg {
  Save
}

fn settings_card(emit : @cmd.Emit[Msg]) -> @html.Html {
  @html.div(id="card", class="card",
    style=@style.Style::new().radius(12.0).padding(@style.Edge::all(16.0)), [
      @html.h1("Settings"),
      @html.button(on_click=emit(Save), "Save"),
    ])
}
```

`child` (`IsChildren`) accepts `Html`, `String` (auto-wrapped as text), `Array[Html]`, or `()`; use `@html.nothing` for explicit empty. **`Array[String]` does not implement `IsChildren`** — write `["a", "b"].map(@html.text)` or pass one string `"a"` directly. Void elements such as `@html.input(...)` take **no** `child` argument.

### Event parameter shapes (verified from `elements_gen.mbt` and `attrs_gen.mbt`)

| Constructor / API | Event parameter type | Example |
|---|---|---|
| `@html.button` / `@html.div` `on_click` | `@cmd.Cmd` | `on_click=emit(Save)` (`emit(msg)` produces a `Cmd`) |
| `@html.div` `on_mousedown` / `on_mouseup` | `@cmd.Emit[@common.Mouse]` | `@cmd.Emit(fn(m : @common.Mouse) { emit(Pressed(m.client_pos().x)) })` |
| `@html.div` `on_scroll` / `on_keydown` / `on_keyup` | `@cmd.Emit[@common.Scroll]` / `Emit[@common.Keyboard]` | `on_keydown=@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })` |
| `@html.input` `on_input` / `on_change` | `@cmd.Emit[String]` | `@cmd.Emit(fn(s : String) { emit(NameInput(s)) })` |
| `Attrs` methods (`.on_click`, `.on_mouseenter`, `.on_mouseleave`, `.on_blur`, `.on_focus`) | `(EventData) -> @cmd.Cmd` closure | `attrs=@html.Attrs::build().on_mouseenter(fn(_ev) { emit(Hover("row")) })` |
| `Attrs` `on_cmd(name, cmd)` | Fixed `Cmd` for a named event | `attrs=@html.Attrs::build().on_cmd("blur", emit(Blur))` |

Why two shapes? `div`/`button` only name `on_click` (a fixed `Cmd`), `on_mousedown`/`on_mouseup`/`on_scroll`/`on_keydown`/`on_keyup` (`Emit` payloads). Hover enter/leave, focus/blur and custom events are attached via `attrs`. Inside `Attrs` closures return a `Cmd`, and `emit(Msg)` itself returns a `Cmd`, so `fn(_ev) { emit(Hover(id)) }` works directly.

`Attrs::build()` chain highlights: `id`, `class` (replaces classes), `with_class` (appends), `with_style`, `title`, `hidden`, `disabled(true)`, `tabindex(0)`, `attribute(k, v)`, `data_set("testid", "name")`, `stop_propagation()`. Pass via `attrs=extra`; the constructor merges its named parameters with `attrs`. On text `<input>`/`<textarea>` elements, add `.stop_plain_keydown()` to `attrs` when your root view has single-letter hotkeys: it stops plain character `keydown` from bubbling to root while keeping Enter/Escape/Tab/Ctrl chords and native `input` events working (pair with `@ui.is_plain_shortcut` in the root handler). Use `.prevent_key_default(["Escape", "ArrowDown", ...])` in the `attrs` chain when a custom shortcut must win over native text-edit defaults (layered Escape, list navigation inside a focused input) while still receiving DOM `keydown` and `@sub.on_key_down`.

## 2. Native form controls in `@ui` (already hosted as native islands)

`@ui` automatically maps these HTML tags to real kit widgets hosted in `@ext.IslandHost` with IME, caret, selection, clipboard, undo, focus, and clipping/transform/opacity compositing:

- `@html.input`: `input_type` (`@html.InputType::Text`, `Password`, `Search`, `Number`, `Checkbox`, `Radio`, `Range`; other HTML variants exist in the enum but only those eight kinds map to native islands), `value?`, `checked?`, `placeholder?`, `read_only?`, `min?`/`max?`/`step?` (`Int32`), `on_input?` / `on_change?`.
  `input` has **no `disabled?` named parameter** — pass `attrs=@html.Attrs::build().disabled(true)` (or `read_only=true` for text fields).
- `@html.textarea`: `value?`, `placeholder?`, `rows?`, `read_only?`, `disabled?`, `on_input?` / `on_change?`.
- `@html.select`: `on_change? : @cmd.Emit[String]` with `@html.option(value=..., label=..., selected=...)` children (`multiple` is unmapped — single-select only). `select` `on_change` emits the selected value (`String`).

Event timing: `on_input` fires on live edits; `on_change` fires on blur / Enter / selection change. **Bind `on_change` OR `keydown` Enter for form submit, never both** — native Enter already triggers `on_change`, so binding both double-submits.

Controlled values: pass `value=`/`checked=` from `Model` and update `Model` from `on_input`/`on_change`. `read_only` text inputs stay focusable (navigation, selection, copy allowed; editing keys filtered). In headless tests inspect native state with `session.native_input_count()`, `session.native_input_text(id)`, `session.native_input_checked(id)`, `session.native_select_index(id)` (all return optional/`Int32?` where noted in `rabbita/src/pkg.generated.mbti`).

## 3. `Style` builders and units

`@style.Style::new()` starts with all 70 fields `None` and every chained method returns a new `Style` (immutable):

```mbt
fn card_style() -> @style.Style {
  @style.Style::new()
    .flex_col()
    .gap(12.0)
    .padding(@style.Edge::all(16.0))
    .margin(@style.Edge::xy(8.0, 0.0))
    .border_box()
    .bg(@style.Color::rgb(30, 41, 59))
    .fg(@style.Color::white())
    .border(@style.Border::new(1.0, @style.Color::rgba(148, 163, 184, 0.4)))
    .radius(12.0)
    .hover(@style.Style::new().bg(@style.Color::rgb(40, 52, 74)))
    .transition([@style.Transition::new("background-color", 140, easing=@style.Easing::EaseOut)])
}
```

Verified method and value signatures:

- **Sizes**: `.width(px)` / `.height(px)` take `Double` pixels; `.width_dim(@style.Dim::pct(p))` / `.height_dim(Dim::pct(p))` take percent where **`50.0` means 50%** (not `0.5`); `@style.Dim::px(120.0)`, `@style.Dim::auto_()` (trailing underscore is part of the name). Add `.border_box()` on bordered boxes so `width`/`height` include border and padding.
- **Spacing**: `@style.Edge::all(16.0)`, `Edge::xy(h, v)` (horizontal, vertical), `Edge::trbl(t, r, b, l)` (top, right, bottom, left), `Edge::zero()` (`horizontal`/`vertical` also exist). `Edge` is a `pub(all)` struct `{ top : Dim, right : Dim, bottom : Dim, left : Dim }`, so auto-margin on one side is `{ ..@style.Edge::zero(), left: @style.Dim::auto_() }`.
- **Colors**: `@style.Color::rgb(r, g, b)` (`Int32` `0..255`), `Color::rgba(r, g, b, a)` (`a` `Double` `0..1`), `Color::white()`, `Color::black()`, `Color::transparent()`, `c.with_alpha(a)`, and `Color::hex(s)` which returns **`Color?`** (match or `.unwrap()` when you trust the literal). `.fg(c)` and `.color(c)` both set text color; `.bg(c)` sets solid background and `.bg_paint(p)` sets gradient `Paint`:
  `@style.Paint::LinearGradient(90.0, [{ offset: 0.0, color: c0 }, { offset: 1.0, color: c1 }])` (`GradientStop` is `pub(all)` with `offset` and `color` fields; `LinearGradient(angle_deg, stops)`, 0° = up, 90° = right).
- **Flex / grid / position**: `.flex_row()` / `.flex_col()` (plus `_reverse`), `.gap(12.0)` / `.gap_xy(h, v)`, `.justify(@style.Justify::Center / SpaceBetween / SpaceAround / End / Start)`, `.align(@style.Align::Center / Start / End / Stretch)`, `.grow(1.0)`, `.shrink(0.0)`, `.wrap(@style.Wrap::Wrap)`; `.relative()` / `.absolute()` with `.left(x)` / `.top(y)` / `.right(x)` / `.bottom(y)`; `.z_index(5)`. CSS grid fields (`grid_template_columns`, etc.) are mapped through crater-layout — inspect `rabbita/src/style/pkg.generated.mbti` for exact parameter types (`GridTrac`/`GridPlacement` helpers exist).
- **Visibility / pointer**: `.visible(false)` skips painting and hit testing **but keeps layout space**; `.display_none()` removes from layout; `.overflow(@style.Overflow::Scroll / Auto / Hidden / Visible / Clip)` controls clipping, scrollbars and wheel/programmatic scrolling; `.pointer_events(false)` makes decorative overlays click-through.
- **Merge and conditionals**: `base.merge(override)` is **right-biased** (explicit fields in `override` win, `None` fields keep `base`, state overlays merge recursively); `style.when(cond, patch)` applies `patch` only when `cond` is true. `.disabled(s)` overlay is applied for `disabled` state (applied in order `hover` → `active` → `focus` → `disabled` after base `style`).
- **Theme & resolution**: `app.run(theme=@style.Theme::dark())` or `Theme::light()` (default in `App::run` is `Theme::dark()`). Resolution order: theme defaults → inherited text fields from parent → base `style` → state overlays → animation patch.

## 4. Motion: transitions, keyframes, transforms and clipping

- **Transitions**: `.transition([@style.Transition::new("opacity", 160, easing=@style.Easing::EaseOut)])` — `Transition::new(prop : String, ms : Int32, easing? : Easing, delay_ms? : Int32)`. Property names: `"all"`, `"opacity"`, `"color"`, `"background-color"`/`"background"`, `"border-color"`, `"width"`, `"height"`, `"transform"`, `"clip-path"`, `"filter"`, `"box-shadow"`, etc. (`docs/style-reference.md` lists the full set). `Easing` variants: `Linear`, `Ease`, `EaseIn`, `EaseOut`, `EaseInOut`, `CubicBezier(x1, y1, x2, y2)`, `Steps(n)`. Transitions advance on `session.tick(ms)` in headless sessions; only the named property interpolates (other properties take their target values immediately, including at `t=0` and during `delay_ms`), and multiple changed properties declared in `transition` animate simultaneously with their own durations/easings.
- **Keyframes**: `Keyframes::new(name, [(0.0, style_a), (0.5, style_b), (1.0, style_a)])` takes `Array[(Double, Style)]` offsets in `0..1`; `Animation::new(kf, ms, easing?=..., delay_ms?=..., iterations?=..., direction?=..., fill_mode?=...)`; apply with `.animation(anim)` or `.keyframes(kf, ms)` shorthand. `FillMode`: `None`, `Forwards` (retains end state after finishing), `Backwards` (applies first keyframe during `delay_ms` — e.g. `opacity(0.0)` before an entrance begins), `Both`; `iterations < 0` means infinite; `AnimDirection` has `Normal`, `Reverse`, `Alternate`, `AlternateReverse`.
- **Transforms**: `Transform` builders `Transform::scale(s)`, `scale_xy(sx, sy)`, `rotate(deg)`, `translate(x, y)`, `translate_x(px)`, `translate_y(px)` (`Double` arguments); `Style` shorthands `.translate(x, y)` and `.transform(t)` (`rabbita/src/style/pkg.generated.mbti` lists `rotate`, `scale`, `scale_xy`, etc. on `Style` too). `.transform_origin(@style.Origin::center())` or `Origin::percent(x, y)`. Paint applies transforms via offscreen layer + homography sampling (supports `perspective(px)` and 3D `rotate_x`/`rotate_y`).
- **Clip path**: `ClipPath::inset(top, right, bottom, left)` — **`inset` arguments are PIXELS**, while `ClipPath::circle`/`ellipse`/`polygon` use **percentages**. Used for typewriter reveals and angled masks (plus hit testing).
- **Filters / shadows**: `.filter(@style.Filter::Blur(4.0))` or shorthand `.blur(4.0)` (applied in declaration order); `.shadow(@style.Shadow::new(x=2.0, y=4.0, blur=12.0, spread=0.0, color=c))` or `.shadows([...])` for outer shadows; pass `inset=true` to `Shadow::new` for inner shadows (painted above the element background inside the padding box).

## 5. Typography and measuring text

- `.font_family("'Bahnschrift', Consolas, sans-serif")` takes a CSS-style comma-separated family list (single or double quotes around names stripped by parser); generic `monospace` maps to `Consolas` on Windows. `.font_size(16.0)`, `.font_weight(600.0)` or `.bold()`, `.line_height(1.2)` (**multiplier**, not pixels), `.letter_spacing(0.4)` (pixels), `.italic()`, `.underline()`, `.fg(color)`.
- `.white_space(@style.WhiteSpace::NoWrap / Normal / Pre / PreWrap)` — text layout uses UAX#14 line breaking and grapheme-safe wrapping with iterative convergence (up to 4 layout rounds); `.text_overflow(@style.TextOverflow::Ellipsis)` for ellipsis truncation.
- Measure a line's pixel width (for strike-through bars, fixed-width slots, typewriter clip widths):
  `let w = @ui.measure_line_width(s, @style.resolve(@style.Style::new().font_size(23.0).font_weight(600.0).font_family(family), theme=@style.Theme::dark()))`.
- Documented limits: `text_transform` is **ASCII-only**; **no bidirectional text or complex-script shaping**; element `opacity` approximates group opacity per primitive rather than compositing a full group layer.

## 6. Custom painting inside a TEA view: `@ui.canvas`

Draw plots, meters or overlays inside the normal TEA paint pipeline (note `moon.pkg` also needs `"justjavac/bui/kit" @kit` for the `Raster` parameter type):

```mbt
fn sparkline_canvas(values : Array[Double]) -> @html.Html {
  @ui.canvas(
    "sparkline",
    fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
      r.fill_rect(x, y, w, h, @kit.Rgba::rgb(0.08, 0.1, 0.14))
      if values.length() >= 2 {
        for i in 0..<(values.length() - 1) {
          let x0 = x + i.to_double() / values.length().to_double() * w
          let x1 = x + (i + 1).to_double() / values.length().to_double() * w
          let y0 = y + (1.0 - values[i]) * h
          let y1 = y + (1.0 - values[i + 1]) * h
          r.line(x0, y0, x1, y1, 2.0, @kit.Rgba::rgb(0.36, 0.96, 1.0))
        }
      }
    },
    style=@style.Style::new().width(240.0).height(64.0).radius(6.0),
  )
}
```

Note two `Rgba` vs `Color` conventions: **`@kit.Rgba` channels are `Double` in `0..1`** (`@kit.Rgba::rgb(r, g, b)` takes floats), while **`@style.Color` channels are `Int32` in `0..255`** with alpha `0..1`. `Raster` drawing methods use `@kit.Rgba`.

`@ui.canvas(id, paint, style?=..., class?=..., title?=..., attrs?=..., rev?=...)` keys the painter callback by `id` and paints it clipped to the element's rounded box and multiplied by element `opacity` inside transforms/filters. Reusing an `id` on a later frame **replaces** the callback — give distinct canvases distinct `id`s. `r.line(x0, y0, x1, y1, width, color)` takes width before color.

Painter callbacks must be pure paint functions: never mutate model state or allocate unbounded caches inside them. Pass `rev?=` and make sure it changes for **every** value the painter reads from outside (hover/selection, theme, scale, data revision); otherwise the canvas can stay stale. For repeated static icons or covers, rasterize once into a bounded keyed offscreen `@kit.Raster` and call `@kit.image_forget` when evicting or tearing down, rather than redrawing vector paths every frame.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| Color / margin set via `class` never changes | `class` is only an identifier — there is no stylesheet cascade. Style with `style=` or `Attrs::with_style`. |
| `Dim::pct(0.5)` renders a 0.5% bar | `Dim::pct` takes `0..100` (`50.0` is 50%). |
| Box with `width` + `border` exceeds parent | Default sizing is content-box; chain `.border_box()`. |
| `on_mouseenter` kwarg on `div` fails to compile | `div` names only `on_click`, `on_mousedown`, `on_mouseup`, `on_scroll`, `on_keydown`, `on_keyup`; attach `on_mouseenter` through `Attrs` or use `Style::hover`. |
| `input` rejects `disabled=true` kwarg | Use `attrs=@html.Attrs::build().disabled(true)` or `read_only=true`. |
| Form submits twice on Enter | Bound both `on_change` and `keydown` Return; bind only one. |
| Click passes through button / clicks hidden panel | Overlays without `.pointer_events(false)` intercept hits; exiting fade-out panels still hit-test until removed from `Model`. Use `.pointer_events(false)` on decorative/exiting overlays (`no_hit` pattern in `dev/src/demos/hud/view.mbt`). |
| Entrance element invisible in `t=0` screenshot | `FillMode::Backwards` applies keyframe `opacity(0.0)` during `delay_ms`; advance `session.tick(ms)` past the delay before capturing (see `bui-testing`). |
| Symbol icon looks different on Windows Server CI vs local Windows | `U+266B` (`♫`) is in `Arial`/`Arial Narrow`/`Inter`, which `list_fallback` tries before Segoe UI Symbol. Prefer symbols absent from font-list faces (`▶` `◎` `✉` `▤` `⌖` `◉` `◆` — all verified byte-exact on `windows-latest` CI). |
| `ClipPath::inset` cuts too much | `inset` values are pixels, not percent. |
| Custom `@ui.canvas` content stays stale after state/theme/hover change | Painter reads external state but `rev?=` is unchanged or omitted. Include every paint input in `rev` (or bake values into the canvas itself); never mutate state inside the painter. |
| Dense app slow because every `@ui.canvas` redraws vector icons/charts each frame | Static canvas work is repainted whenever unrelated state changes. Cache rasterized static assets keyed by size/DPI/color/theme (bounded, `@kit.image_forget` on eviction) and keep painter pure; see `bui-performance`. |

See [references/style-recipes.md](references/style-recipes.md) for layout, button-variant, scrolling, theme and animation recipes.
