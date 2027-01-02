# bui — native desktop UI for MoonBit

[![CI](https://github.com/justjavac/bui/actions/workflows/ci.yml/badge.svg)](https://github.com/justjavac/bui/actions/workflows/ci.yml)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or--later-blue.svg)](LICENSE)

`bui` brings the native **BUI** engine (C core `0.6.0`) to MoonBit: typed reactive UI, direct node-tree control and 1:1 C bindings for fast desktop apps — no Chromium, WebView, CSS strings or Rust.

- **Layered API** — build apps with TEA (`@ui`), use node/window/raster wrappers directly (`@kit`), or call any C function (`@bui`).
- **Typed styling** — layout, colors, borders, transitions and keyframes are compile-checked MoonBit builders.
- **Native and testable** — CPU/GPU raster paths, damage tracking, frame profiling, and headless rendering with a virtual clock, input simulation and pixel goldens.
- **Cross-platform** — native target on Windows, Linux and macOS, with CI coverage on all three.

## Packages

| Package | Import | Purpose |
|---|---|---|
| `@bui` | `justjavac/bui` | 1:1 C bindings (451 functions), handles and ownership |
| `@kit` | `justjavac/bui/kit` | Ergonomic `Node`, `Context`, `Window`, `Raster`, `Canvas`, `Effect`, `Motion` |
| `@ext` | `justjavac/bui/ext` | Native widget islands, display-list canvases, shader effects, docking screens, desktop shell |
| `@font_inter` | `justjavac/bui/font_inter` | Optional Inter variable font (`install()` registers weights 400/700) |
| `@icons_blender` | `justjavac/bui/icons_blender` | Optional Blender SVG icon table (781 icons; `install()`, `find()`, `all()`) |
| `@ui` | `justjavac/bui-rabbita` | TEA runtime (`App`, `Session`, `elmish`), headless rendering and window hosts |
| `@style` | `justjavac/bui-rabbita/style` | Typed `Style` builders (`Color`, `Dim`, `Edge`, `Border`, `Transform`, `Filter`) |
| `@html` | `justjavac/bui-rabbita/html` | `Html` nodes, `Attrs` and 116 element constructors |
| `@cmd` / `@sub` / `@common` | `justjavac/bui-rabbita/{cmd,sub,common}` | Effects, subscriptions and shared event types |
| `@async_window` | `justjavac/bui-rabbita/async_window` | Coroutine window host for `moonbitlang/core/async` I/O |

`justjavac/bui` has **no external registry dependencies**; `justjavac/bui-rabbita` adds the UI dependencies and builds on it. Dependencies flow one way: `@bui` → `@kit` → `@ext`, and `bui-rabbita` → `bui`. Demos and examples live in the private `justjavac/bui-dev` module.

By default the C libraries exclude the Inter font and link an empty SVG icon table. Import the asset packages and call `install()` before the first render to enable them; browse icons in the [icon gallery](docs/icons-gallery.html).

## Quick start

Requirements: MoonBit with the `native` target, CMake >= 3.20, and a C/C++ toolchain (MSVC on Windows; `gcc`/`clang`, Ninja and X11 headers on Linux; Xcode command-line tools on macOS).

```sh
moon add justjavac/bui
moon add justjavac/bui-rabbita
python .mooncakes/justjavac/bui/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core
python .mooncakes/justjavac/bui/scripts/gen_link_config.py --print-flags
```

Paste the printed flags into `link.native.cc-link-flags` of every executable and test package that links `bui` (MoonBit does not propagate dependency link flags). Do not add `"native-stub": ["wrapper.c"]` — `justjavac/bui` already compiles it. Always pass `--target native` to `moon build`, `moon run` and `moon test`.

```text
import {
  "justjavac/bui-rabbita" @ui,
  "justjavac/bui-rabbita/html" @html,
  "justjavac/bui-rabbita/style" @style,
  "justjavac/bui-rabbita/cmd" @cmd,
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

### Minimal TEA counter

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

Use `counter_app().mount_headless(...)` in tests to render offscreen without opening a window.

### Local checkout

Clone the repository, add it to your workspace with `moon work init app /path/to/bui` (or as a `moon.work` member), and run `moon update`. Build the C libraries as above, then run `python /path/to/bui/scripts/gen_link_config.py --write --local-stub` once inside the checkout to pin its include paths; restore portable flags with plain `--write` before committing.

## Package guides

- [`@bui`](src/README.mbt.md) · [`@kit`](src/kit/README.mbt.md) · [`@ext`](src/ext/README.mbt.md)
- [`@ui`](rabbita/src/README.mbt.md) · [`@style`](rabbita/src/style/README.mbt.md) · [`@html`](rabbita/src/html/README.mbt.md) · [`@cmd`](rabbita/src/cmd/README.mbt.md) · [`@sub`](rabbita/src/sub/README.mbt.md) · [`@common`](rabbita/src/common/README.mbt.md) · [`@async_window`](rabbita/src/async_window/README.mbt.md)
- [`@font_inter`](src/font_inter/README.mbt.md) · [`@icons_blender`](src/icons_blender/README.mbt.md)

## Examples and demos

- **`download_tool`** — an Aurora-styled TEA download manager with a pure MoonBit async engine, Range resume, multi-hop redirects, speed limits and retry support: [guide](dev/src/examples/download_tool/README.mbt.md). Run with `moon run dev/src/examples/download_tool --target native`.
- **Headless `@kit` examples** — `kit_hello`, `kit_headless`, `kit_gallery`, `kit_canvas`, `kit_custom`, `kit_screen` under [dev/src/examples](dev/src/examples) render without opening a window. Try `moon run dev/src/examples/kit_hello --target native -- --out hello.ppm`.
- **TEA examples and demos** — `rabbit_counter` and `rabbit_counter_styled` support `--screenshot`, `--storyboard` and `--out`; 27 interactive demos (players, editors, games, shader scenes) live under [dev/src/demos](dev/src/demos). Try `moon run dev/src/demos/dream --target native`.
- **Performance benchmark** — `dev/src/examples/perf_bench` measures paint, style patching, animation and layout; see [docs/performance.md](docs/performance.md).

## Documentation

| Document | Contents |
|---|---|
| [docs/style-reference.md](docs/style-reference.md) | All typed `Style` fields, units and value types |
| [docs/ext-reference.md](docs/ext-reference.md) | `@ext` native extension API |
| [docs/rabbita-parity.md](docs/rabbita-parity.md) | Compatibility and differences from MoonBit Rabbita |
| [docs/kit-coverage.md](docs/kit-coverage.md) | `@kit` concepts and C symbol coverage |
| [docs/testing.md](docs/testing.md) | Verification commands and test suites |
| [docs/performance.md](docs/performance.md) | C feature profiles, binary size, profiling (`BUI_PROFILE`) and benchmarks |
| [skills/README.md](skills/README.md) | Agent skills for building and contributing |

Public API doc comments cover units, ownership and examples. Query them from your project with `moon ide doc "Session::type_text"`, `moon ide doc "Node::geom_set"`, or `moon ide doc "node_new"`.

## Platform notes

- **Windows, Linux, macOS** — CI builds and tests all three, including C-vs-MoonBit oracle parity. Windows also runs ASan, strict pixel goldens and native window checks; goldens are pinned to Windows because font metrics vary by OS.
- **GPU effects** — `Fx` uses GPU-capable runtimes when available and falls back to deterministic CPU output on a software raster.
- **C feature profile** — `build_kit.py` defaults to `--profile default`, omitting optional EXR, AVIF and JPEG XL decoders while keeping all 451 C bindings callable (missing codecs report at runtime). Use `--profile full` to enable them; the default profile reduces release executables by roughly 21–29%.

## License

GPL-3.0-or-later (see [LICENSE](LICENSE)), matching upstream BUI (`0.6.0`, recorded in `upstream.lock`). Upstream notices are in [third_party/bui/THIRD_PARTY_NOTICES.md](third_party/bui/THIRD_PARTY_NOTICES.md).
