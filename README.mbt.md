# `bui` module usage

`justjavac/bui` is a MoonBit module for building native desktop UIs with the BUI engine on the `native` target. It offers three layers so you can choose how close to C you work:

- **`@ui`** (`justjavac/bui/ui`, with `justjavac/bui/ui/html` and `justjavac/bui/ui/style`): high-level Rabbita-style Model-View-Update apps with typed styles and commands.
- **`@kit`** (`justjavac/bui/kit`): shallow, ready-to-use wrappers around BUI nodes, windows, canvases and rasters — use directly with no TEA runtime.
- **`@bui`** (`justjavac/bui`): raw 1:1 C bindings for direct C API access. `@ext` (`justjavac/bui/ext`) adds native widget islands, shader helpers and desktop shell features.

Import what you need in your package's `moon.pkg` (native link flags come from `scripts/gen_link_config.py` in this checkout):

```text
import {
  "justjavac/bui/ui",
  "justjavac/bui/ui/html",
  "justjavac/bui/ui/style",
  "justjavac/bui/ui/cmd",
  "justjavac/bui/ui/sub",
}
```

## TEA app with `@ui`

`elmish` takes `model`, a `view(model, emit)` function returning `@html` nodes and an `update(model, msg, emit)` returning `(Model, @cmd.Cmd)`. Call `.run(...)` on the resulting `App` to open a window, or `.mount_headless(...)` for offscreen rendering in tests.

```mbt nocheck
enum Msg { Inc }

fn main {
  let app = @ui.elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[Msg]) {
      @html.button(on_click=emit(Inc), n.to_string())
    },
    update=fn(n : Int, msg : Msg, _emit) {
      let next = match msg { Inc => n + 1 }
      (next, @cmd.none)
    },
  )
  app.run(title="Counter", width=400, height=240)
}
```

## Low-level nodes with `@kit`

`@kit` works directly on `Node` trees, geometry managers (`Pack`, `Grid`, `Place`) and `Context`. Render into an offscreen `Raster` or attach a `Window`.

```mbt nocheck
fn draw() -> Unit {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(400, 200).unwrap()
  let _ = ctx.render(raster, 400, 200, full=true)
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
}
```

## Per-package usage guides

Each package directory has a short usage guide next to its source:

- Root 1:1 bindings: [src/README.mbt.md](src/README.mbt.md)
- Shallow kit wrapper: [src/kit/README.mbt.md](src/kit/README.mbt.md)
- TEA framework and subpackages: [src/ui/README.mbt.md](src/ui/README.mbt.md), [src/ui/html/README.mbt.md](src/ui/html/README.mbt.md), [src/ui/style/README.mbt.md](src/ui/style/README.mbt.md), [src/ui/cmd/README.mbt.md](src/ui/cmd/README.mbt.md), [src/ui/sub/README.mbt.md](src/ui/sub/README.mbt.md), [src/ui/common/README.mbt.md](src/ui/common/README.mbt.md)
- Native extensions: [src/ext/README.mbt.md](src/ext/README.mbt.md)
- Examples and demos: [src/examples/](src/examples) and [src/demos/](src/demos) (every package directory has its own `README.mbt.md` with run commands and options).
