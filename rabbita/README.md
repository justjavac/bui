# bui-rabbita — Rabbita-style TEA on BUI

`justjavac/bui-rabbita` is the high-level Model-View-Update (TEA) UI module for the BUI native desktop toolkit. It depends on `justjavac/bui` for the C bindings, kit wrappers and native extensions.

## Packages

| Package | MoonBit import | What it is for | Usage guide |
|---|---|---|---|
| `@ui` | `justjavac/bui-rabbita` | TEA runtime (`App`, `Session`, `elmish`, `create_state`), headless `Session` input & virtual clock, canvas callbacks | [src/README.mbt.md](src/README.mbt.md) |
| `@style` | `justjavac/bui-rabbita/style` | Typed `Style` builder (`Color`, `Dim`, `Edge`, `Border`, `Transform`, `Filter`, keyframes, transitions) | [src/style/README.mbt.md](src/style/README.mbt.md) |
| `@html` | `justjavac/bui-rabbita/html` | `Html` nodes, `Attrs` and 116 typed element constructors (no `<style>` element) | [src/html/README.mbt.md](src/html/README.mbt.md) |
| `@cmd` | `justjavac/bui-rabbita/cmd` | `Cmd` effects, `delay`, `custom_cmd`, `Emit` message emitters | [src/cmd/README.mbt.md](src/cmd/README.mbt.md) |
| `@sub` | `justjavac/bui-rabbita/sub` | `Sub` subscriptions (`every`, keyboard, mouse, animation frame, visibility, …) | [src/sub/README.mbt.md](src/sub/README.mbt.md) |
| `@common` | `justjavac/bui-rabbita/common` | Shared event types (`Keyboard`, `Mouse`, `Scroll`, `Enumerate`) | [src/common/README.mbt.md](src/common/README.mbt.md) |
| `@async_window` | `justjavac/bui-rabbita/async_window` | Optional bridge hosting `@ui` native windows inside `moonbitlang/core/async` coroutines | [src/async_window/README.mbt.md](src/async_window/README.mbt.md) |

All packages target the native MoonBit backend only and use typed style builders instead of CSS strings.

## Install

```sh
moon add justjavac/bui
moon add justjavac/bui-rabbita
```

Build the four BUI C static libraries once inside `.mooncakes/justjavac/bui` and copy the output of `gen_link_config.py --print-flags` into every executable/test `moon.pkg` that links BUI:

```sh
python .mooncakes/justjavac/bui/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core
python .mooncakes/justjavac/bui/scripts/gen_link_config.py --print-flags
```

See the repository `README.md` for a minimal TEA counter, package links, examples and platform notes. The full API reference is in each package's `README.mbt.md` and `pkg.generated.mbti`.