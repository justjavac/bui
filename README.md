# bui — native desktop UI for MoonBit

[![CI](https://github.com/justjavac/bui/actions/workflows/ci.yml/badge.svg)](https://github.com/justjavac/bui/actions/workflows/ci.yml)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or-later-blue.svg)](LICENSE)

`bui` brings the native **BUI** engine (C core `0.6.0`) to MoonBit: typed reactive UI, direct node-tree control, and a complete C binding layer for small, fast desktop applications — with no Chromium, WebView, CSS strings, or Rust.

- **Two levels of API** — build apps with the high-level TEA runtime (`@ui`), drop down to immediate node/window/rasters (`@kit`), or call any C symbol through `@bui`.
- **Typed styling** — layout, colors, borders, transitions and keyframes are MoonBit builders, checked by the compiler instead of assembled as CSS strings.
- **Native performance** — a compact C runtime with CPU/GPU raster paths, optional GPU effects, custom damage tracking and frame profiling.
- **Deterministic testing** — headless `Session` rendering with a virtual clock, input simulation, screenshots, storyboards and pixel goldens.
- **Async-ready** — an opt-in coroutine window bridge lets HTTP, socket and file work overlap UI frames without blocking the event loop.
- **Lean by default** — embedded fonts and SVG icon tables are opt-in packages; the default C feature profile omits optional image codecs.
- **Cross-platform** — native target supported on Windows, Linux and macOS, with CI coverage on all three.

## Modules

`bui` is a MoonBit workspace with two published modules and one private development module:

- **`justjavac/bui`** — low-level runtime and bindings, with **no external registry dependencies**. Use it alone for non-TEA apps.
  - `@bui` (`justjavac/bui`) — complete 1:1 C bindings (451/451 public functions, plus custom `BuiGpuSink` render-sink callbacks from pure MoonBit).
  - `@kit` (`justjavac/bui/kit`) — ergonomic wrapper over nodes, windows, contexts, rasters, canvases, effects and motion.
  - `@ext` (`justjavac/bui/ext`) — native widget islands, display-list canvases, shader effects, render targets, docking screens and desktop shell features (tray, notifications, file dialogs, taskbar progress).
  - `@font_inter` / `@icons_blender` — optional asset packages for the embedded Inter font and Blender SVG icon table.
- **`justjavac/bui-rabbita`** — high-level Rabbita-style TEA framework on top of `justjavac/bui`.
  - `@ui` (`justjavac/bui-rabbita`) — reactive `Val` cells, `App`/`Session`, headless rendering, canvases and window hosts.
  - Subpackages: `@style`, `@html`, `@cmd`, `@sub`, `@common`, and opt-in `@async_window`.
- **`justjavac/bui-dev`** — private demos and examples; never published.

Dependencies flow strictly one way: `@bui` → `@kit` → `@ext`, and `bui-rabbita` → `bui`.

Everything targets the **`native`** MoonBit target. The library, tests and CI contain no Rust.

## Quick start

### Requirements

- MoonBit with the native target
- CMake >= 3.20
- A C/C++ toolchain (Visual Studio MSVC on Windows; `gcc`/`clang`, Ninja and X11 development headers on Linux; Xcode command-line tools on macOS)

`bui` ships source packages. Its four C static libraries (`bui_kit`, `bui_api`, `bui_gpu`, `bui_core`) are built once on your machine so they match your compiler and CRT.

### 1. Add the packages

Add `@version` to pin a release. Non-TEA apps only need `justjavac/bui`; TEA apps also add `justjavac/bui-rabbita`.

```sh
moon add justjavac/bui
moon add justjavac/bui-rabbita
```

### 2. Build the C libraries and print link flags

Run from your project root (use `python3` where `python` is not Python 3):

```sh
python .mooncakes/justjavac/bui/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core
python .mooncakes/justjavac/bui/scripts/gen_link_config.py --print-flags
```

### 3. Link them in your executable package

Copy the single line printed by `--print-flags` into `link.native.cc-link-flags` of every executable or test package that links `bui`. MoonBit does not propagate a dependency's `link` flags to the final link step.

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

- Do **not** add `"native-stub": ["wrapper.c"]` to your own `moon.pkg`; `wrapper.c` is already compiled by `justjavac/bui`.
- Always pass `--target native` to `moon build`, `moon run` and `moon test`.
- In multi-package projects, pass an explicit package path or name, for example `moon test --target native app` or `moon test --target native -p your/pkg`.

### A minimal TEA counter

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
    update=fn(n : Int, msg : Msg, _emit : @cmd.Emit[Msg]) {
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

Style any node with typed builders instead of CSS strings:

```moonbit
fn card_style() -> @style.Style {
  @style.Style::new()
    .flex_col()
    .gap(12.0)
    .padding(@style.Edge::all(16.0))
    .bg(@style.Color::rgb(30, 41, 59))
    .radius(12.0)
}
```

### Using `@kit` directly

If you prefer explicit node trees over TEA, `@kit` stays close to the C API while remaining ergonomic. Every wrapper exposes `.raw()` or its underlying handle when you need to drop down to `@bui`.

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

### Working from a local checkout

1. Clone `https://github.com/justjavac/bui` and link it into your module with `moon work init app /path/to/bui` (or add both members to `moon.work`), then run `moon update`.
2. Build the four C libraries with `python /path/to/bui/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core`.
3. Run `python /path/to/bui/scripts/gen_link_config.py --write --local-stub` inside `/path/to/bui` once. This pins your checkout's absolute `third_party/bui` include directories into `src/moon.pkg` so `wrapper.c` compiles from any checkout location. Restore portable relative flags with plain `--write` before committing changes to `bui`. Checkouts at `./bui` or `../bui` relative to the workspace root already work with the committed relative flags.
4. Put the output of `python /path/to/bui/scripts/gen_link_config.py --print-flags` into your app's `moon.pkg` `link.native.cc-link-flags` as shown above. Inside the `bui` checkout itself, `python scripts/gen_link_config.py --write` updates the repository's marked link blocks with repo-root-relative paths.

## Package reference

| Package | Import | What it provides | Guide |
|---|---|---|---|
| `@bui` | `justjavac/bui` | 1:1 C bindings, opaque handles, ownership (`is_owned()`, `*_free`) | [src/README.mbt.md](src/README.mbt.md) |
| `@kit` | `justjavac/bui/kit` | `Node`, `Context`, `Window`, `Raster`, `Canvas`, `CustomClass`, `Effect`, `Motion` | [src/kit/README.mbt.md](src/kit/README.mbt.md) |
| `@ext` | `justjavac/bui/ext` | Native widget islands, `Canvas`, `ShaderEffect`/`Fx`, docking `Screen`, desktop `Shell` | [src/ext/README.mbt.md](src/ext/README.mbt.md) |
| `@font_inter` | `justjavac/bui/font_inter` | Opt-in Inter variable font (`install()` registers weights 400/700) | [src/font_inter/README.mbt.md](src/font_inter/README.mbt.md) |
| `@icons_blender` | `justjavac/bui/icons_blender` | Opt-in Blender SVG icon table (781 icons: `install()`, `find()`, `all()`) | [src/icons_blender/README.mbt.md](src/icons_blender/README.mbt.md) |
| `@ui` | `justjavac/bui-rabbita` | TEA runtime (`App`, `Session`, `elmish`, `create_state`), headless input and virtual clock | [rabbita/src/README.mbt.md](rabbita/src/README.mbt.md) |
| `@style` | `justjavac/bui-rabbita/style` | Typed `Style` builders (`Color`, `Dim`, `Edge`, `Border`, `Transform`, `Filter`, keyframes, transitions) | [rabbita/src/style/README.mbt.md](rabbita/src/style/README.mbt.md) |
| `@html` | `justjavac/bui-rabbita/html` | `Html` nodes, `Attrs` and 116 typed element constructors | [rabbita/src/html/README.mbt.md](rabbita/src/html/README.mbt.md) |
| `@cmd` | `justjavac/bui-rabbita/cmd` | Effects, `delay`, `custom_cmd`, `Emit` message emitters | [rabbita/src/cmd/README.mbt.md](rabbita/src/cmd/README.mbt.md) |
| `@sub` | `justjavac/bui-rabbita/sub` | Subscriptions (`every`, keyboard, mouse, animation frame, visibility, …) | [rabbita/src/sub/README.mbt.md](rabbita/src/sub/README.mbt.md) |
| `@common` | `justjavac/bui-rabbita/common` | Shared event types (`Keyboard`, `Mouse`, `Scroll`, `Enumerate`) | [rabbita/src/common/README.mbt.md](rabbita/src/common/README.mbt.md) |
| `@async_window` | `justjavac/bui-rabbita/async_window` | Coroutine window host (`run_window`) that lets `moonbitlang/core/async` I/O overlap UI frames | [rabbita/src/async_window/README.mbt.md](rabbita/src/async_window/README.mbt.md) |

### Optional embedded assets

By default the C libraries embed no Inter font and link an empty SVG icon table, keeping apps that do not use them lean. Import and call `install()` explicitly (for example before the first render) to enable them:

- `@font_inter.install()` registers the pinned Inter variable font at `wght` 400 and 700.
- `@icons_blender.install()` links the 781-icon table used by `@kit.icon_id`, `@kit.icon_name` and `@kit.icon_svg`; browse them in the [icon gallery](docs/icons-gallery.html).

## Examples and demos

- **Aurora Flow download manager** (`download_tool`) — a desktop download manager with an Aurora-styled TEA interface (aggregate-speed sparkline, status filters, per-task speed curves, metadata drawers and aligned action columns) on a **pure MoonBit coroutine** engine (`moonbitlang/core/async`, zero `.c` files in the package). Supports HTTP Range resume with RFC 7233 `If-Range`, automatic restart on `200` responses, multi-hop redirects, speed limits, and pause/resume/cancel/retry. See its [guide](dev/src/examples/download_tool/README.mbt.md).

  ```sh
  moon run dev/src/examples/download_tool --target native
  moon run dev/src/examples/download_tool --target native -- --url https://example.com/file.zip --limit-mbps 10 --dir downloads
  ```

- **Headless `@kit` examples** — six small programs that render a PPM without opening a window (`kit_hello`, `kit_headless`, `kit_gallery`, `kit_canvas`, `kit_custom`, `kit_screen`). Each has a `README.mbt.md` under [dev/src/examples](dev/src/examples). Try `moon run dev/src/examples/kit_hello --target native -- --out hello.ppm`.
- **Counter examples** — `rabbit_counter` and `rabbit_counter_styled` open small TEA windows and support headless `--screenshot`, `--storyboard` and `--out` capture.
- **Performance benchmark** — `dev/src/examples/perf_bench` measures static paint, style patching, animation and layout scenarios; see [docs/performance.md](docs/performance.md).
- **27 interactive demos** — desktop apps, media players, editors, games and shader-driven scenes under [dev/src/demos](dev/src/demos) (`dream`, `phantom`, `gambit`, `tasks`, `bui_chat`, `bui_notes`, `bui_sheet`, `hud`, `ascii`, `y2k`, …). Each demo directory has a `README.mbt.md` with run commands, screenshot/storyboard flags and controls. Try `moon run dev/src/demos/dream --target native`.

Related references: [demo parity notes](docs/demos-parity.md), [golden baseline format](goldens/README.md), [upstream Rust render comparison](docs/upstream-demo-alignment.md).

## Documentation

| Document | What you will find |
|---|---|
| [docs/style-reference.md](docs/style-reference.md) | All 70 typed `Style` fields, units and value types |
| [docs/ext-reference.md](docs/ext-reference.md) | `@ext` native extension API reference |
| [docs/rabbita-parity.md](docs/rabbita-parity.md) | Compatibility and differences with MoonBit Rabbita |
| [docs/kit-coverage.md](docs/kit-coverage.md) | `@kit` concepts and C symbol coverage matrix |
| [docs/testing.md](docs/testing.md) | Verification commands and test suites |
| [docs/performance.md](docs/performance.md) | C feature profiles, binary size trade-offs, profiling (`BUI_PROFILE`) and benchmarks |
| [skills/README.md](skills/README.md) | Agent skills for building apps and contributing (`npx skills add justjavac/bui`) |

Every public function, method, field and enum variant carries English doc comments with units, ownership and examples. Query them from your project with `moon ide doc`, for example:

```sh
moon ide doc "Session::type_text"
moon ide doc "Node::geom_set"
moon ide doc "node_new"
```

## Platform support and notes

- **Windows, Linux and macOS (native target)** — CI builds and tests all three, including C-vs-MoonBit oracle byte parity on the same machine. Windows additionally runs ASan, strict pixel goldens and native desktop window checks; full pixel goldens are pinned to Windows because font metrics differ across operating systems.
- **GPU shader effects (`Fx`)** — compile on GPU-capable runtimes; on a plain software raster they fall back to deterministic colors/images by design, so some demos paint a CPU preview to keep screenshots expressive.
- **C feature profiles and binary size** — `build_kit.py` defaults to `--profile default`, which follows upstream's default features (`features.json` `default: true`) and omits the optional EXR, AVIF and JPEG XL decoders. Their C API symbols remain bound (451/451) and report the missing codec at runtime; use `--profile full` if your app decodes those formats. Measured release executables are roughly 21–29% smaller with the default profile. Details: [docs/performance.md](docs/performance.md).
- **TLS** — the download manager uses `moonbitlang/core/async` HTTP and TLS (Schannel with system root certificates on Windows), connects directly unless code passes an explicit proxy, and validates server certificates against the system root store.

## License

Licensed under **GPL-3.0-or-later** (see [LICENSE](LICENSE)), matching the upstream BUI license (`upstream.lock`, version `0.6.0`, commit recorded there). Upstream notices are included in [third_party/bui/THIRD_PARTY_NOTICES.md](third_party/bui/THIRD_PARTY_NOTICES.md).
