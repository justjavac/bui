# Style and `@html` recipes

Practical typed patterns distilled from `dev/src/demos/*`. Exact enum and constructor signatures are in `rabbita/src/style/pkg.generated.mbti`.

## Reusable button variants without CSS classes

Because there is no selector cascade, write functions returning `Style` patches and compose with `merge` / `.when`:

```mbt
enum ButtonKind {
  Primary
  Subtle
  Danger
}

fn btn_style(kind : ButtonKind) -> @style.Style {
  let (bg, fg, border_c) = match kind {
    Primary =>
      (@style.Color::rgb(56, 132, 255), @style.Color::white(), @style.Color::rgb(56, 132, 255))
    Subtle =>
      (
        @style.Color::rgb(39, 45, 62),
        @style.Color::rgb(226, 232, 240),
        @style.Color::rgb(71, 85, 105),
      )
    Danger =>
      (@style.Color::rgb(185, 55, 55), @style.Color::white(), @style.Color::rgb(185, 55, 55))
  }
  @style.Style::new()
    .border_box()
    .padding(@style.Edge::xy(14.0, 8.0))
    .bg(bg)
    .fg(fg)
    .border(@style.Border::new(1.0, border_c))
    .radius(8.0)
    .font_size(14.0)
    .font_weight(600.0)
    .transition([@style.Transition::new("background-color", 120, easing=@style.Easing::EaseOut)])
}

fn interactive_btn(kind : ButtonKind, enabled : Bool) -> @style.Style {
  let s = btn_style(kind).hover(@style.Style::new().bg(@style.Color::rgba(255, 255, 255, 0.12)))
  if enabled {
    s
  } else {
    s.merge(@style.Style::new().opacity(0.45).disabled(@style.Style::new().opacity(0.45)))
  }
}
```

Attach to `@html.button(id="save", style=interactive_btn(Primary, m.saving.not()), disabled=!m.saving.not(), on_click=emit(Save), "Save")` (simpler: compute `let can_save = !m.saving` in `view`). Prefer color changes over `.opacity` in hover when crisp contrast matters because `opacity` blends per primitive.

## Scrolling list panel with scrollbar and wheel support

Put `overflow` on a fixed-height container and a column inner box inside it; the runtime handles wheel events, scrollbars, clipping and inverse hit offsets:

```mbt
fn scroll_panel(id : String, rows : Array[@html.Html]) -> @html.Html {
  @html.div(
    id=id,
    style=@style.Style::new()
      .width_dim(@style.Dim::pct(100.0))
      .height(320.0)
      .overflow(@style.Overflow::Scroll)
      .border_box()
      .bg(@style.Color::rgb(15, 23, 42)),
    [@html.div(style=@style.Style::new().flex_col().gap(4.0), rows)],
  )
}
```

Headless programmatic scrolling (verified signatures from `rabbita/src/app.mbt`):

- `session.scroll_to(id, x, y) -> Bool` — set absolute scroll offset of container `id`.
- `session.scroll_offset(id, dx, dy) -> Bool` — apply relative delta.
- `session.scroll_of(id) -> (Double, Double)?` — read current offset.
- `session.wheel(x, y, dx, dy) -> Bool` — synthesize a wheel event at `(x, y)` (`dx`, `dy` deltas). After any scroll change, call `session.tick(16)` so layout/paint flushes.

## Two-column app shell

Fixed-width sidebar with `shrink(0.0)` and a `grow(1.0)` main column:

```mbt
fn shell(sidebar_items : Array[@html.Html], main_view : @html.Html) -> @html.Html {
  @html.div(
    style=@style.Style::new()
      .flex_row()
      .width_dim(@style.Dim::pct(100.0))
      .height_dim(@style.Dim::pct(100.0)),
    [
      @html.div(
        style=@style.Style::new()
          .width(240.0)
          .shrink(0.0)
          .flex_col()
          .gap(8.0)
          .bg(@style.Color::rgb(15, 23, 42))
          .padding(@style.Edge::all(12.0)),
        sidebar_items,
      ),
      @html.div(
        style=@style.Style::new()
          .grow(1.0)
          .shrink(1.0)
          .flex_col()
          .padding(@style.Edge::all(16.0)),
        [main_view],
      ),
    ],
  )
}
```

Always verify root fill behavior in `mount_headless(width=..., height=...)`: percentage widths/heights resolve against the parent layout box, so check the root container's measured size with `session.bounds("root")` in a test if your shell does not fill the expected rectangle.

## Gradient backgrounds with rounded corners

`Paint::LinearGradient(angle_deg, stops)` and `RadialGradient(cx_pct, cy_pct, radius_pct, stops)` (`GradientStop` literal `{ offset, color }`):

```mbt
fn gradient_card_style() -> @style.Style {
  @style.Style::new()
    .radius(14.0)
    .border_box()
    .padding(@style.Edge::all(18.0))
    .bg_paint(
      @style.Paint::LinearGradient(120.0, [
        { offset: 0.0, color: @style.Color::rgb(30, 64, 175) },
        { offset: 1.0, color: @style.Color::rgb(8, 47, 73) },
      ]),
    )
    .fg(@style.Color::white())
}
```

0° points up, 90° points right (`docs/style-reference.md`). Rounded-corner or radial gradients use per-pixel software sampling; non-rounded linear gradients use four-corner sampling (approximate angle interpolation on large oblique angles).

## Keyframe entrance, exit and blink patterns

Entrance with stagger delay (invisible until its turn starts):

```mbt
fn rise_in(name : String, delay_ms : Int) -> @style.Animation {
  @style.Animation::new(
    @style.Keyframes::new(name, [
      (0.0, @style.Style::new().opacity(0.0).transform(@style.Transform::translate_y(12.0))),
      (1.0, @style.Style::new().opacity(1.0).transform(@style.Transform::translate_y(0.0))),
    ]),
    260,
    easing=@style.Easing::EaseOut,
    delay_ms=delay_ms,
    fill_mode=@style.FillMode::Backwards,
  )
}
```

(`Transform::translate_y(Double)` is a verified `Transform` constructor in `rabbita/src/style/pkg.generated.mbti`; `Style` also has shorthand `.translate(x, y)`.)

`canvas` styling inside `@ui` uses `Style::width`/`height` in pixels unless `width_dim` is passed; the paint callback's `(x, y, w, h)` arguments are in element pixel coordinates.

Exit pattern:

- Add `fill_mode=FillMode::Forwards` so opacity/transform stay at the final keyframe after finishing.
- Pair with `.pointer_events(false)` so a fading-out panel never steals clicks.
- Prune the exited item from `Model` in `update` on a `@cmd.delay(emit(DoneExit(id)), duration_ms)` command (virtual clock), never via wall-clock `setTimeout` in `view`.

Blinking indicator:

```mbt
fn blink_animation() -> @style.Animation {
  @style.Animation::new(
    @style.Keyframes::new("blink", [
      (0.0, @style.Style::new().opacity(1.0)),
      (0.5, @style.Style::new().opacity(0.0)),
      (1.0, @style.Style::new().opacity(1.0)),
    ]),
    1000,
    easing=@style.Easing::Steps(2),
    iterations=-1.0,
    fill_mode=@style.FillMode::None,
  )
}
```

Keep infinite blinking indicators (especially text carets) out of exact golden baselines — gate them off in screenshot mode or verify goldens only at stable frames.

## Live theme switching in a running window

`App::run(theme=...)` applies the initial `Theme` (default text/background/border values for `Style` fields you leave `None`). For live light/dark switching in `update`, store a `dark : Bool` flag (or a `Palette` struct) in `Model` and compute explicit `.bg`/`.fg`/`.border` colors from it in `view` — every state change rebuilds `Style` patches from the current palette and repaints immediately:

```mbt
fn panel_bg(dark : Bool) -> @style.Color {
  if dark {
    @style.Color::rgb(15, 23, 42)
  } else {
    @style.Color::rgb(248, 250, 252)
  }
}
```

Passing `theme=` on `mount_headless` is useful for tests that verify theme default resolution on minimally styled nodes.
