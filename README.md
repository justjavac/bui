# bui — MoonBit UI for native desktop apps

[![CI](https://github.com/justjavac/bui/actions/workflows/ci.yml/badge.svg)](https://github.com/justjavac/bui/actions/workflows/ci.yml)

`bui` brings the native **BUI** UI engine (C core `0.6.0`) to MoonBit. It ships as a monorepo with separately published modules so low-level apps stay lean:

- **`justjavac/bui`** — the native binding and kit module (no external registry dependencies). It contains:
  - **`@kit`** (`justjavac/bui/kit`) — a shallow, ready-to-use wrapper over the BUI kit C API. Build node trees, windows, canvases, menus and immediate-mode rasters directly. No CSS strings, no framework runtime required.
  - **`@bui`** (`justjavac/bui`) — the complete 1:1 C binding layer underneath (all **451/451** cross-platform public BUI C functions bound, plus custom `BuiGpuSink` render-sink callbacks from pure MoonBit). Use it when you need direct access to a C symbol that has not been wrapped higher up.
  - **`@ext`** (`justjavac/bui/ext`) — native extensions that complement the UI framework: native widget islands (`input`, `textarea`, `select`, sliders, …), display-list canvases, shader effects and render targets, docking screens, and desktop shell features (tray icons, notifications, file dialogs, taskbar progress).
- **`justjavac/bui-rabbita`** — the high-level Rabbita-style **Model-View-Update (TEA)** framework on top of BUI:
  - **`@ui`** (`justjavac/bui-rabbita`) — reactive `Val` cells, typed `@html` builders, typed `Style` builders, `Cmd`/`Sub` effect and subscription management, and a deterministic headless session for tests and screenshots.
  - Subpackages: `@style`, `@html`, `@cmd`, `@sub`, `@common` and opt-in `@async_window`.

The repository also has a private `dev` workspace module for demos and examples, which is never published.

Everything runs on the native MoonBit target with no Rust in the library, tests or CI. All UI styling is expressed with typed MoonBit builders — there are no CSS string literals to write.

## Package map

| Package | MoonBit import | What it is for | Usage guide |
|---|---|---|---|
| `@bui` | `justjavac/bui` | 1:1 C FFI bindings, opaque handle types and ownership (`is_owned()`, `*_free`) | [src/README.mbt.md](src/README.mbt.md) |
| `@kit` | `justjavac/bui/kit` | Shallow ergonomic wrapper: `Node`, `Context`, `Window`, `Raster`, `Canvas`, `CustomClass`, `Effect`, `Motion` | [src/kit/README.mbt.md](src/kit/README.mbt.md) |
| `@ui` | `justjavac/bui-rabbita` | TEA runtime (`App`, `Session`, `elmish`, `create_state`), headless `Session` input & virtual clock, canvas callbacks | [rabbita/src/README.mbt.md](rabbita/src/README.mbt.md) |
| `@style` | `justjavac/bui-rabbita/style` | Typed `Style` builder (`Color`, `Dim`, `Edge`, `Border`, `Transform`, `Filter`, keyframes, transitions) | [rabbita/src/style/README.mbt.md](rabbita/src/style/README.mbt.md) |
| `@html` | `justjavac/bui-rabbita/html` | `Html` nodes, `Attrs` and 116 typed element constructors (no `<style>` element) | [rabbita/src/html/README.mbt.md](rabbita/src/html/README.mbt.md) |
| `@cmd` | `justjavac/bui-rabbita/cmd` | `Cmd` effects, `delay`, `custom_cmd`, `Emit` message emitters | [rabbita/src/cmd/README.mbt.md](rabbita/src/cmd/README.mbt.md) |
| `@sub` | `justjavac/bui-rabbita/sub` | `Sub` subscriptions (`every`, keyboard, mouse, animation frame, visibility, …) | [rabbita/src/sub/README.mbt.md](rabbita/src/sub/README.mbt.md) |
| `@common` | `justjavac/bui-rabbita/common` | Shared event types (`Keyboard`, `Mouse`, `Scroll`, `Enumerate`) | [rabbita/src/common/README.mbt.md](rabbita/src/common/README.mbt.md) |
| `@async_window` | `justjavac/bui-rabbita/async_window` | Optional bridge that hosts `@ui` native windows inside `moonbitlang/core/async` coroutines (`@async_window.run_window`) so async HTTP/socket/file work overlaps UI frames without hand-written event-loop glue | [rabbita/src/async_window/README.mbt.md](rabbita/src/async_window/README.mbt.md) |
| `@ext` | `justjavac/bui/ext` | Native widget islands, `Canvas`, `ShaderEffect`/`Fx`, docking `Screen`, desktop `Shell` | [src/ext/README.mbt.md](src/ext/README.mbt.md) |
| `@font_inter` | `justjavac/bui/font_inter` | Opt-in embedded Inter variable font (`install()` registers wght 400/700); core builds ship no embedded font | [src/font_inter/README.mbt.md](src/font_inter/README.mbt.md) |
| `@icons_blender` | `justjavac/bui/icons_blender` | Opt-in Blender SVG icon table (781 icons; `install()`, `find()`, `all()`); core builds ship an empty table | [src/icons_blender/README.mbt.md](src/icons_blender/README.mbt.md) |

## Using `bui` from your own module

`bui` supports the **`native`** target only and ships source packages; its four C static libraries (`bui_kit`, `bui_api`, `bui_gpu`, `bui_core`) are built on your machine so they match your compiler and CRT. Prerequisites: MoonBit with native target, CMake >= 3.20, and a C/C++ toolchain (Visual Studio MSVC on Windows; `gcc`/`clang`, Ninja and X11 dev headers on Linux).

### From mooncakes.io (recommended)

Package pages: https://mooncakes.io/packages/justjavac/bui and https://mooncakes.io/packages/justjavac/bui-rabbita

1. Add the module(s) you use (add `@version` to pin a version). Apps using `@kit`/`@ext`/`@bui` only need `justjavac/bui`; TEA apps also add `justjavac/bui-rabbita`:

   ```sh
   moon add justjavac/bui
   moon add justjavac/bui-rabbita
   ```

2. Build the C static libraries once inside the downloaded package directory (`.mooncakes/justjavac/bui` under your project root), then print the native link flags for your machine:

   ```sh
   # Use python3 instead of python on systems where Python is named python3.
   python .mooncakes/justjavac/bui/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core
   python .mooncakes/justjavac/bui/scripts/gen_link_config.py --print-flags
   ```

3. Copy the single line printed by `--print-flags` into `link.native.cc-link-flags` of every executable or test package `moon.pkg` that links `bui`. MoonBit does not propagate a dependency's `link` flags to a final link step:

   ```text
   import {
     "justjavac/bui-rabbita" @ui,
     "justjavac/bui-rabbita/html" @html,
     "justjavac/bui-rabbita/style" @style,
     "justjavac/bui-rabbita/cmd" @cmd,
     "justjavac/bui/kit" @kit,
   }

   pkgtype(kind: "executable")

   options(
     link: {
       "native": {
         "cc-link-flags": "PASTE_THE_LINE_PRINTED_BY_GEN_LINK_CONFIG_PRINT_FLAGS",
       },
     },
   )
   ```

   Do **not** add `"native-stub": ["wrapper.c"]` to your own `moon.pkg`: `wrapper.c` is already compiled by the `justjavac/bui` package. Always pass `--target native` to `moon build` / `moon run` / `moon test` (use an explicit package path such as `moon test --target native app` or `-p your/pkg` when your module has several packages).

### From a local git checkout (for working on `bui` itself)

1. Clone `https://github.com/justjavac/bui` and link it into your module with a workspace: `moon work init app /path/to/bui` (or write `moon.work` with `members` containing your app and the checkout) and run `moon update`.
2. Build the four C libraries with `python /path/to/bui/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core`.
3. Run `python /path/to/bui/scripts/gen_link_config.py --write --local-stub` inside `/path/to/bui` once. This pins `/path/to/bui`'s absolute `third_party/bui` include directories into `src/moon.pkg` `stub-cc-flags` so `wrapper.c` compiles no matter where your checkout lives (for checkouts at `./bui` or `../bui` relative to your workspace root, plain committed `src/moon.pkg` already works without this step). Restore portable relative flags with plain `--write` inside `<BUI>` before committing any `<BUI>` edits.
4. Put the output of `python /path/to/bui/scripts/gen_link_config.py --print-flags` (absolute paths for your machine) into your app's `moon.pkg` `link.native.cc-link-flags` as above. Inside the `bui` checkout itself, run `python scripts/gen_link_config.py --write` to update the repository's marked `gen-link-config` blocks (it writes repo-root-relative `cc-link-flags` so `moon.pkg` files stay free of machine-specific absolute paths), and re-run it after moving the checkout or rebuilding `build/`.

### A minimal TEA counter with `@ui`

```moonbit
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

Use typed styles on any node instead of CSS strings:

```moonbit
let card_style = @style.Style::new()
  .flex_col()
  .gap(12.0)
  .padding(@style.Edge::all(16.0))
  .bg(@style.Color::rgb(30, 41, 59))
  .radius(12.0)
```

### Using `@kit` directly (shallow wrapper)

If you prefer direct node trees over TEA, `@kit` gives you ergonomic methods while staying close to C:

```moonbit
fn render_panel() -> Int {
  let root = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let label = @kit.Node::new(@kit.NodeKind::Label).unwrap()
  let _ = label.set_str("text", "Hello from @kit")
  label.geom_set_manager(@kit.GeomManager::Pack)
  let _ = root.add(label)
  let ctx = @kit.Context::new(root)
  let raster = @kit.Raster::new(320, 120).unwrap()
  let regions = ctx.render(raster, 320, 120, full=true)
  let _ = ctx.free()
  let _ = root.free()
  let _ = raster.free()
  @kit.text_sync()
  regions
}
```

Short wrappers expose `.raw()` (or the matching C handle accessor) whenever you need to drop down to `@bui` for a specific C call.

## Examples and demos

- **Aurora Flow download manager (`download_tool`)** — a desktop download manager with an Aurora-styled TEA interface (aggregate-speed sparkline, segmented status filters, per-task speed curves and metadata drawers, aligned action columns) on a **pure MoonBit coroutine** engine (`moonbitlang/core/async`, zero `.c` files in the package). Supports HTTP Range resume with RFC 7233 `If-Range` (strong ETag or `Last-Modified` fallback), automatic restart on `200` responses, multi-hop 3xx redirects, speed limits, and pause/resume/cancel/retry.

  ```sh
  moon run dev/src/examples/download_tool --target native
  moon run dev/src/examples/download_tool --target native -- --url https://example.com/file.zip --limit-mbps 10 --dir downloads
  ```

  Flags, headless modes and built-in self-tests are described in [dev/src/examples/download_tool/README.mbt.md](dev/src/examples/download_tool/README.mbt.md).
- **`@kit` headless examples** — six small programs that render a `PPM` image without opening a window (`kit_hello`, `kit_headless`, `kit_gallery`, `kit_canvas`, `kit_custom`, `kit_screen`), each with its own `README.mbt.md` under [dev/src/examples/](dev/src/examples). Run one with `moon run dev/src/examples/kit_hello --target native -- --out hello.ppm`.
- **Counter examples** — `rabbit_counter` and `rabbit_counter_styled` (under [dev/src/examples/](dev/src/examples)) open small TEA windows and support headless `--screenshot`/`--storyboard`/`--out` capture.
- **27 interactive demos** — desktop apps, media players, editors, games and shader-driven demos under [dev/src/demos/](dev/src/demos) (`dream`, `phantom`, `gambit`, `tasks`, `bui_chat`, `bui_notes`, `bui_sheet`, `hud`, `ascii`, `y2k`, …). Every demo directory has a short `README.mbt.md` with run commands, screenshot/storyboard flags and keyboard/mouse controls. Run one with `moon run dev/src/demos/dream --target native`.
  - Feature and CSS-to-`Style` parity notes: [docs/demos-parity.md](docs/demos-parity.md)
  - Golden baseline format and commands: [goldens/README.md](goldens/README.md)
  - Measured comparison against upstream Rust renders: [docs/upstream-demo-alignment.md](docs/upstream-demo-alignment.md)

## Documentation

| Document | What you will find |
|---|---|
| [docs/style-reference.md](docs/style-reference.md) | Reference for all 70 typed `Style` fields, units and value types |
| [docs/ext-reference.md](docs/ext-reference.md) | `@ext` native extension API reference |
| [docs/rabbita-parity.md](docs/rabbita-parity.md) | Compatibility and differences with MoonBit Rabbita |
| [docs/kit-coverage.md](docs/kit-coverage.md) | `@kit` concept and C symbol coverage matrix |
| [docs/demos-parity.md](docs/demos-parity.md) | Demo features, style mapping and known degradation notes |
| [docs/upstream-demo-alignment.md](docs/upstream-demo-alignment.md) | External cross-engine comparison against upstream Rust demo renders |
| [goldens/README.md](goldens/README.md) | Pixel baseline layout and `golden.py` commands |
| [docs/testing.md](docs/testing.md) | Reference for the verification commands and test suites |
| [docs/performance.md](docs/performance.md) | C build feature profiles, binary size trade-offs and runtime performance notes |
| [docs/icons-gallery.html](docs/icons-gallery.html) | Browsable gallery of all 781 built-in Blender SVG icons, grouped by kind |
| [skills/README.md](skills/README.md) | Agent skills for building apps with `bui` and for contributors (`npx skills add justjavac/bui`) |

Every public function, method, struct field and enum variant also carries detailed English doc comments with units, ownership and examples. Query them from your module with `moon ide doc` — for example `moon ide doc "Session::type_text"`, `moon ide doc "Node::geom_set"` or `moon ide doc "node_new"`.

## Platform support and notes

- **Windows (MSVC, native target)** is the primary tested platform: unit tests, C-vs-MoonBit oracle byte parity, ASan, strict pixel goldens, download network E2E and native desktop windows are verified here.
- **Linux** has native build/link configuration and CI jobs for unit tests, static gates and same-machine C-vs-MoonBit oracle byte parity (X11/GL are loaded at runtime by BUI, while linking needs `-lstdc++` and `--start-group`). Full pixel goldens are font-metric sensitive and run in CI on Windows only.
- **GPU shader effects (`Fx`)** compile on GPU-capable runtimes; on a plain software raster they render through deterministic fallback colors/images by design (some demos paint a CPU preview so screenshots remain expressive).
- **C feature profiles and binary size**: `build_kit.py` defaults to `--profile default`, which follows upstream's own default features (`features.json` `default: true`) and omits the optional EXR, AVIF and JPEG XL decoders. Their C API symbols remain bound (451/451) and report the missing codec at runtime; pass `--profile full` to `build_kit.py` if your app decodes EXR, AVIF or JPEG XL images. Measured release executables are roughly 21–29% smaller with the default profile. Details: [docs/performance.md](docs/performance.md).
- The download manager uses `moonbitlang/core/async` HTTP and TLS (Schannel with system root certificates on Windows). It connects directly unless you pass an explicit proxy in code, and validates server certificates against the system root store.

## License

Licensed under **GPL-3.0-or-later** (see [LICENSE](LICENSE)), matching the upstream BUI license (`upstream.lock`, version `0.6.0`, commit recorded there). Upstream notices are included in [third_party/bui/THIRD_PARTY_NOTICES.md](third_party/bui/THIRD_PARTY_NOTICES.md).
