# `bui` module usage

`justjavac/bui` is a native MoonBit UI toolkit for desktop apps (`native` target only):

- **`@ui`** (`justjavac/bui-rabbita`): high-level TEA (`model`/`Msg`/`update`/`view`) with typed `@style` and `@html` builders. Use it for most apps.
- **`@kit`** (`justjavac/bui/kit`): shallow wrappers (`Node`, `Context`, `Window`, `Raster`) used directly without TEA.
- **`@bui`** (`justjavac/bui`): 1:1 C bindings. **`@ext`** (`justjavac/bui/ext`) adds native widget islands, shaders and shell features.
- **`@async_window`** (`justjavac/bui-rabbita/async_window`): hosts `@ui` windows inside `moonbitlang/core/async` coroutines via `run_window` for apps with async network/file IO.

Native executables and tests must link the C kit libraries in `moon.pkg` (`cc-link-flags`); see [README.md](README.md) for generating flags.

## TEA quick start (`@ui`)

In `moon.pkg` import `"justjavac/bui-rabbita" @ui`, `"justjavac/bui-rabbita/html" @html`, `"justjavac/bui-rabbita/style" @style` and `"justjavac/bui-rabbita/cmd" @cmd`:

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
        @html.button(on_click=emit(Inc), "+"),
        @html.button(on_click=emit(Dec), "-"),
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
  counter_app().run(title="Counter", width=400, height=240)
}
```

In tests use `counter_app().mount_headless(...)` to render offscreen without opening a window.

Package guides: [@ui](rabbita/src/README.mbt.md), [@kit](src/kit/README.mbt.md), [@ext](src/ext/README.mbt.md), [@font_inter](src/font_inter/README.mbt.md), [@icons_blender](src/icons_blender/README.mbt.md). Runnable demos: [dev/src/examples](dev/src/examples), [dev/src/demos](dev/src/demos).

## Optional embedded assets

The default C libraries do not embed the Inter font or the Blender SVG icon table, so apps that do not use them ship without that data. Import the opt-in packages and call their `install()` explicitly (for example before the first render) to restore them:

- `justjavac/bui/font_inter` (`@font_inter.install()`): registers the pinned Inter variable font as the default face at `wght` 400 and 700.
- `justjavac/bui/icons_blender` (`@icons_blender.install()`): links the 781-icon Blender table into `@kit.icon_id` / `@kit.icon_name` / `@kit.icon_svg`; browse every icon at [docs/icons-gallery.html](docs/icons-gallery.html).
