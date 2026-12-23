# `@ui` — Rabbita-style TEA on BUI

`@ui` (`justjavac/bui/ui`) is the high-level Model-View-Update package: views build `@html` trees styled with typed `@style.Style`, one-shot effects use `@cmd.Cmd`, and long-lived event sources use `@sub.Sub`.

## Basics

- **App construction**: `@ui.elmish(model=..., view=..., update=..., subscriptions?=...)` wraps an immutable model loop. For reactive `Val` graphs use `App::new` / `new` or `create_state` / `create_pure_state` (returns `(Val[Model], Emit[Msg])`).
- **Hosts**: `app.run(...)` opens a blocking native window; `app.mount_window(...)` returns a non-blocking `WindowHost` (`pump`, `is_open`, `wake_delay`, `free`) for external event loops; `app.mount_headless(...)` mounts an offscreen `Session`.
- **Headless `Session`**: drive input with `click`, `press`/`release`, `key`, `mouse_move`, `wheel`, `resize` and advance timers/animations with `tick(ms)`. Inspect with `has_text`, `texts`, `bounds(id)`, `style_of(id)` and `pixels()`, then call `free()`.
- **Native form inputs**: `@html.input`, `@html.textarea` and `@html.select` are automatically hosted as native kit widgets with IME, selection and clipboard support.
- **Custom painting**: `@ui.canvas(id, paint, style?=...)` registers a per-frame painter called with `(raster, x, y, w, h)` in element pixel coordinates; reusing `id` replaces the previous callback. A painter is released once the canvas unmounts and no other mounted session renders that `id` (and on `Session::free`).

Import `justjavac/bui/ui` plus `.../ui/html`, `.../ui/style` and `.../ui/cmd` in `moon.pkg` for the example below.

```mbt nocheck
enum Msg {
  Inc
  Dec
}

fn counter_app() -> @ui.App {
  @ui.elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[Msg]) {
      @html.div([
        @html.span(n.to_string()),
        @html.button(id="inc", on_click=emit(Inc), "+"),
        @html.button(id="dec", on_click=emit(Dec), "-"),
      ])
    },
    update=fn(n : Int, msg : Msg, _emit) {
      let next = match msg {
        Inc => n + 1
        Dec => n - 1
      }
      (next, @cmd.none)
    },
  )
}

fn main {
  counter_app().run(title="Counter", width=400, height=300)
}
```
