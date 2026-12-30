# `@html` — virtual HTML and typed attributes

`@html` (`justjavac/bui-rabbita/html`) models the view tree as `Html` (`HText`, `HElement`, `HFragment`, `HNothing`). Build nodes with the 116 generated element constructors (`div`, `button`, `input`, …) or `@html.text`, `@html.fragment`, `@html.node`, `@html.element`, `@html.nothing`.

In `moon.pkg` import `justjavac/bui-rabbita/html` (`@html`), `justjavac/bui-rabbita/cmd` (`@cmd`) and `justjavac/bui-rabbita/style` (`@style`).

## Rules of use

- **Children**: container `child` takes `Html`, `String`, `Array[Html]` or `()`. Void elements like `input` take no `child`.
- **Named options**: constructors accept `style? : @style.Style`, `id?`, `class?` (identifier only), `title?`, `hidden?` and tag-specific options. No `style_tag` or CSS string parameters exist.
- **Handlers differ by parameter**:
  - `on_click?` takes a `@cmd.Cmd` (`on_click=emit(Submit)`).
  - `input` `on_input?` / `on_change?` take `@cmd.Emit[String]`; wrap a function with `@cmd.Emit(fn(s : String) { ... })`.
  - Pointer/keyboard handlers on `div` take typed `Emit` values (`@common.Mouse`, `@common.Keyboard`); hover/focus handlers go on `Attrs` via closures returning `Cmd`.
- **`Attrs`**: build with `Attrs::build()` and chain immutable setters (`id`, `with_class`, `with_style`, `disabled`, `data_set`, `attribute`, `on_click`, `on_mouseenter`, `on_cmd(name, cmd)`). Pass via `attrs?` to merge with constructor options.
- **Native inputs**: `input`, `textarea` and `select` are hosted as native kit controls in `@ui` (IME, selection, clipboard). Bind `on_change` OR `keydown` Return for submit, not both. Chain `.stop_plain_keydown()` on text input `attrs` to keep typed letters/space from bubbling into root single-letter hotkeys while still letting Enter/Escape/Ctrl chords bubble. Chain `.prevent_key_default(["Escape", ...])` to stop listed keys from triggering native text defaults (clear-on-Escape, arrow caret moves) while still running `keydown` handlers and `@sub.on_key_down`.
- **Inspection**: `render_to_string()` returns escaped markup (each `values` key is emitted once at its first position with `get(key)`'s last value); `equal` / `not_equal` compare trees structurally.

```mbt nocheck
enum Msg {
  NameInput(String)
  Submit
}

fn form_view(emit : @cmd.Emit[Msg]) -> @html.Html {
  let extra = @html.Attrs::build()
    .data_set("testid", "name")
    .on_cmd("blur", @cmd.none)
  @html.div(id="form", style=@style.Style::new().flex_col().gap(8.0), [
    @html.input(
      input_type=@html.InputType::Text,
      placeholder="Name",
      on_input=@cmd.Emit(fn(s : String) { emit(NameInput(s)) }),
      attrs=extra,
    ),
    @html.button(on_click=emit(Submit), "Save"),
  ])
}
```
