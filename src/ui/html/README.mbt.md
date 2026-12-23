# `@html` — virtual HTML and typed attributes

`@html` (`justjavac/bui/ui/html`) models the virtual tree as `Html` (`HText`, `HElement`, `HFragment`, `HNothing`). Build nodes with the generated tag constructors (`div`, `button`, `input`, `span`, `h1`, ... in `elements_gen.mbt`) or the generic helpers `text(str)`, `fragment(children)`, `node(tag, attrs, child)`, `element(tag, attrs, children)` and `nothing` / `Html::nothing()`.

- **Children (`IsChildren`):** container `child` positional arguments accept `Html`, `String` (wrapped as a text node), `Array[Html]`, or `Unit` (`()` for no children). Void elements like `input` take no child argument.
- **Named attributes and `on_*` handlers:** constructors accept `style? : @style.Style`, `id?`, `class?`, `title?`, `hidden?` and tag-specific options. Handler parameter types vary by constructor:
  - `on_click?` on `button`/`div` takes a `@cmd.Cmd` (e.g. `on_click=emit(Submit)`).
  - Pointer/keyboard/scroll parameters such as `on_mousedown?`, `on_keydown?`, `on_scroll?` take `@cmd.Emit` of `@common.Mouse` / `@common.Keyboard` / `@common.Scroll`.
  - `input` takes `input_type? : InputType` (e.g. `InputType::Text`) and `on_input?` / `on_change? : @cmd.Emit[String]` (wrap a function with `@cmd.Emit(fn(s : String) { ... })` or use `emit.map(...)`).
- **Typed `Attrs`:** start with `Attrs::build()` or `Attrs::empty()` and chain immutable methods: `id`, `class` (replaces classes; `with_class` appends), `with_style`, `title`, `hidden`, `attribute(k, v)` / `set_str` / `set_int` / `set_bool`, `data_set`, `inner_html` (raw HTML; trusted input only), `target(Target::Blank)`, `scope(Scope::Row)`, and `stop_propagation()`.
- **Handlers on `Attrs`:** `on_cmd(name, cmd)` runs a fixed `Cmd`; generated `Attrs` methods like `on_click(fn(_ev) { cmd })` or `on_keydown` take `(EventData) -> @cmd.Cmd` closures. Payload-specific helpers `on_mouse(name, emit)`, `on_key(name, emit)`, `on_text(name, emit)`, `on_bool`, `on_double` and `on_scroll_emit` take typed `@cmd.Emit` values. Pass custom `Attrs` via the `attrs?` argument (merged into the element) or `node`.
- **Inspection:** `render_to_string()` renders escaped markup for snapshots, `children_of()` flattens fragments, and `equal`/`not_equal` compare trees structurally (handlers compared by event name).

```mbt nocheck
enum Msg {
  NameInput(String)
  Submit
}

fn form_view(emit : @cmd.Emit[Msg]) -> @html.Html {
  let extra = @html.Attrs::build()
    .data_set("testid", "name")
    .on_cmd("blur", @cmd.none)
  @html.div(id="form", class="stack", [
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
