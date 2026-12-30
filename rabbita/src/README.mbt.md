# `@ui` — Rabbita-style TEA on BUI

`@ui` (`justjavac/bui-rabbita`) is the high-level Model-View-Update package: views build `@html` trees styled with typed `@style.Style`, one-shot effects use `@cmd.Cmd`, and long-lived event sources use `@sub.Sub`.

## Basics

- **App construction**: `@ui.elmish(model=..., view=..., update=..., subscriptions?=...)` wraps an immutable model loop. For reactive `Val` graphs use `App::new` / `new` or `create_state` / `create_pure_state` (returns `(Val[Model], Emit[Msg])`).
- **Hosts**: `app.run(...)` opens a blocking native window; `app.run_cli(...)` also handles `--screenshot FILE`, `--storyboard DIR` and `--size WxH`; `app.mount_window(...)` returns a non-blocking `WindowHost`. To run `core/async` coroutine I/O alongside a window, use `justjavac/bui-rabbita/async_window` (`@async_window.run_window`) instead of hand-writing an `ExternalEventLoop`. Coroutines deliver results back to TEA with `host.post_cmd(emit(Msg...))` (`emit(msg)` alone only builds a lazy `Cmd`).
- **Headless `Session`**: click and type with `click_id(id, tick_ms?)` and `type_text(text, into?)` (or `click`/`key`), advance virtual time with `tick(ms)`, and inspect with `has_text`, `bounds`, `native_input_text`, `text_input_focused()` and `pixels()`. Save frames with `session.save_png(path)`. Always `free()` when done and call `@kit.text_sync()` before process exit.
- **Native form inputs and shortcuts**: `@html.input`, `@html.textarea` and `@html.select` mount native kit widgets with IME/clipboard. Put `attrs=@html.Attrs::build().stop_plain_keydown()` on text inputs so plain typed characters do not bubble into root single-letter shortcuts; filter root handlers with `@ui.is_plain_shortcut(k, key)` (and never bind the same shortcut in both `on_keydown` and `@sub.on_key_down`). Use `.prevent_key_default(["Escape", "ArrowDown"])` when app shortcuts must win over native text defaults (layered Escape, list selection in a focused input). Keyboard focus helpers on `Session`: `focus_id`, `blur()` (clears DOM and native focus), `focus_next(backwards?)` (Tab/Shift+Tab order), `click_focused()` (activates focused clickable element).
- **Custom painting**: `@ui.canvas(id, paint, style?=..., rev?=...)` registers a per-frame painter called with `(raster, x, y, w, h)` in element pixel coordinates; reusing `id` replaces the previous callback. Passing `rev` (content revision number) lets window damage skip the canvas when `rev` is unchanged; omit `rev` to bump on every view. A painter is released once the canvas unmounts and no other mounted session renders that `id` (and on `Session::free`).
- **Interactive performance**: Prefer CSS `.hover(...)` over `on_mouseenter` model messages for hover feedback, pass a stable `rev` to `canvas`, and avoid heavy full-window painters or many `backdrop_blur` boxes. On a `WindowHost`, `frames()` counts presented frames — use it to confirm idle pumps draw nothing or measure input-to-present latency.

Import `justjavac/bui-rabbita` (`@ui`) plus `justjavac/bui-rabbita/html` (`@html`), `justjavac/bui-rabbita/style` (`@style`) and `justjavac/bui-rabbita/cmd` (`@cmd`) in `moon.pkg` for the example below.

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
