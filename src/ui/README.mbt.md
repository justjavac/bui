# `@ui` — Rabbita-style TEA on BUI

`@ui` (`justjavac/bui/ui`) is the high-level Model-View-Update package of BUI. Views produce `Val[Html]` trees built with `@html` and typed `@style.Style`, side effects use `@cmd.Cmd`, and long-lived event sources use `@sub.Sub`.

- **State and views:** wrap a `() -> Val[Html]` thunk with `App::new` / `new`, or use `elmish(model~, view~, update~, subscriptions?)`. In `elmish`, `view` is `(Model, Emit[Msg]) -> Html` and `update` is `(Model, Msg, Emit[Msg]) -> (Model, Cmd)`. Lower-level helpers `create_state` / `create_pure_state` return `(Val[Model], Emit[Msg])`.
- **Hosts:** `run` (`App::run`) opens a native window and blocks in the native event loop until close. `mount_window` (`App::mount_window`) returns a non-blocking `WindowHost` (`pump`, `wake_delay`, `request_repaint`, `close`, `free`) for external event loops. `mount_headless` (`App::mount_headless`) mounts offscreen into a `Session` backed by an RGBA raster (`pixels()`).
- **Headless `Session`:** synthesise input with `click(x, y)`, `press`/`release`, `key`/`key_up`, `mouse_move`, `wheel`, `context_menu`, `focus_id`, `scroll_to`, or `resize`. `tick(ms)` advances the virtual clock (firing `delay`/`every` timers and `on_animation_frame`), drains queued messages and repaints. Inspect via `texts`/`has_text`, `bounds(id)`, `markup()`, `style_of(id)`, then call `free()`.
- **Canvas callbacks:** `@ui.canvas(id, paint, style?=...)` registers a per-frame painter called with `(@kit.Raster, x, y, w, h)` in element pixel coordinates; reusing `id` in a later frame replaces the previous callback.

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
