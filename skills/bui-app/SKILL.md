---
name: bui-app
description: >-
  Scaffold, structure, build, upgrade and run native desktop apps with bui for MoonBit. Use when creating a new bui application, upgrading the justjavac/bui registry version and rebuilding its C libraries, connecting an external MoonBit module to a local justjavac/bui checkout with moon.work, configuring moon.pkg native link flags (cc-link-flags), choosing a UI layer (@ui TEA, @kit shallow wrapper, @bui raw C API), writing model/Msg/update/view TEA state with elmish, picking App::run versus mount_window versus mount_headless, or migrating a MoonBit Rabbita web app to a native BUI desktop window. Triggers include new BUI app, bump bui version, TEA counter, Elmish state, native window event loop, moon work local dependency, moon.pkg link configuration, Rabbita migration.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.1.0"
---

# Building a `bui` desktop app

`bui` targets **native** only and has three main layers. Pick the layer before writing code:

| Want | Layer | Package import in `moon.pkg` | Detailed skill |
|---|---|---|---|
| Declarative Model-View-Update (Rabbita-style TEA), typed styles, `Cmd`/`Sub`, native form inputs | `@ui` | `"justjavac/bui-rabbita" @ui` (+ `@html`, `@style`, `@cmd`, `@sub`, `@common` as used) | this skill + `bui-ui-html-style` |
| Direct node trees, windows, events and rasters with no framework runtime | `@kit` | `"justjavac/bui/kit" @kit` | `bui-kit-ffi` |
| Native widget islands, display-list canvases, shaders, docking screens, tray/dialogs | `@ext` | `"justjavac/bui/ext" @ext` | `bui-ext-canvas-shell` |
| A raw C symbol or callback not wrapped higher up | `@bui` | `"justjavac/bui" @bui` | `bui-kit-ffi` |

You can mix layers: an `@ui` app can use `@ext.Shell` for tray/notifications and drop to `@kit` or `@bui` for a specific native handle. Never invert dependencies in your own app by putting low-level C ownership inside pure `update` functions — keep C handles in host/setup code, not inside `Model`.

## 1. Connect a `bui` checkout to your module

`bui` builds native C static libraries and links them at the final link step. It is published on mooncakes.io as **`justjavac/bui`** (https://mooncakes.io/packages/justjavac/bui). Choose how your module gets it:

Prerequisites: MoonBit with native target, CMake >= 3.20, and a C/C++ toolchain (Visual Studio MSVC on Windows; `gcc`/`clang`, Ninja and X11 dev headers on Linux).

### Option A: From mooncakes (`moon add`)

Run `moon add justjavac/bui` in your module root (it writes `"justjavac/bui@<version>"` into `moon.mod` `import`), then build the four C static libraries inside the downloaded package directory `.mooncakes/justjavac/bui` under your project root and print the native link flags:

```bash
moon add justjavac/bui
python .mooncakes/justjavac/bui/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core
python .mooncakes/justjavac/bui/scripts/gen_link_config.py --print-flags
```

Use `python3` instead of `python` on systems where Python is `python3`. Use `<BUI> = .mooncakes/justjavac/bui` in the following steps (`.mooncakes/justjavac/bui` is a registry-managed directory — do not list it in `moon.work` `members` and do not run `moon.work` `sync` against it; `moon.pkg` imports reference `justjavac/bui/...` normally).

**About `--profile default`**: the default C feature profile follows upstream's own default features — PNG, JPEG, WebP, GIF, BMP, TGA, QOI, TIFF, HDR, PNM, HEIC, SVG, video, GPU, FreeType, anim, shell and filebrowser are enabled, while the optional EXR, AVIF and JPEG XL codecs (upstream-disabled by default too) are skipped. Skipping them makes executables ~21–29% smaller and C kit builds much faster, while keeping every C API symbol present (they report the missing part at runtime). Only if the app actually decodes `.exr`, `.avif` or `.jxl` files, build with `--profile full` instead.

**Optional built-in assets** (default builds omit both to save size): if the app wants the built-in Inter UI font or Blender SVG icon names (`CHECKBOX_HLT`, `DISCLOSURE_TRI_DOWN`, …), add the subpackages and call `install()` once before creating windows/sessions: `"justjavac/bui/font_inter" @font_inter` → `@font_inter.install()`, and `"justjavac/bui/icons_blender" @icons_blender` → `@icons_blender.install()`. Without them, text uses system fonts and the Blender icon table is empty. Browse all 781 icons in `docs/icons-gallery.html`.

**Upgrading a published `bui` version**: after changing the version in `moon.mod` and running `moon update`, always rebuild the four C libraries **inside the new `.mooncakes/justjavac/bui`** and regenerate `cc-link-flags` from that same directory. Never keep linking `.lib` archives from the old version or copy them from another checkout, even when the upstream C snapshot hash did not change — MoonBit `@kit`/`@ui` code and wrappers may have changed. If CMake configuration stalls on a fresh `.mooncakes` build directory, clean only that build directory and rerun `build_kit.py --clean --generator auto`; do not work around it with mismatched archives.

### Option B: From a local checkout (`moon.work`)

Use this when editing `bui` alongside your app. Use this layout (app package in `app/`):

```text
my-workspace/
  moon.work            # members = ["./app", "<BUI>"] (created by moon work init)
  app/
    moon.mod
    moon.pkg
    main.mbt
```

Create `app/moon.mod` (note: `moon.mod` `import` entries **must carry a version**; `moon.work` maps `"justjavac/bui"` to the local member checkout):

```toml
name = "yourname/desktop_app"

version = "0.1.0"

import {
  "justjavac/bui@0.1.6",
}

preferred_target = "native"

supported_targets = "native"

source = "."
```

Match the `@0.1.6` constraint to the `version` field in `<BUI>/moon.mod`. Then, **from `my-workspace/`**:

```bash
moon work init app <BUI>
moon update
python <BUI>/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core
python <BUI>/scripts/gen_link_config.py --write --local-stub
```

`--write --local-stub` runs inside `<BUI>` and adds `<BUI>`'s absolute `third_party/bui` include directories to `<BUI>/src/moon.pkg` `stub-cc-flags`. This is needed because `moon` compiles `wrapper.c` with cwd = **your workspace root** and resolves `-I` relative to cwd, while `moon.work` checkouts can live at any path outside `.mooncakes` (without `--local-stub` only checkouts at `./bui`, `../bui` or `<ws>/third_party` relative positions match the committed candidate `-I` paths). The extra `-I` flags remain local to `<BUI>/src/moon.pkg` — run plain `python <BUI>/scripts/gen_link_config.py --write` before committing `<BUI>` changes so machine-local paths are never committed.

`moon work init` writes `moon.work` with both `app` and `<BUI>` in `members` (point `app` and `<BUI>` to a non-hidden local directory — do not put local `moon.work` members inside `.mooncakes/`). If `moon.work` already exists, add `<BUI>` with `moon work use <BUI>` instead. `moon update` fetches `bui`'s transitive registry packages (`mizchi/crater-layout`, `mizchi/css`, `moonbit-community/rabbita`, …). Use `<BUI>` in the following steps for `--print-flags`.

## 2. Configure `app/moon.pkg` native link flags

MoonBit **does not propagate a dependency's `link` settings to a final executable or test link step**. Every `moon.pkg` that builds an executable or tests linking `bui` must pass the four C static libraries and platform system libraries through `options(link: { "native": { "cc-link-flags": "..." } })`.

Get the exact string for your machine (read-only — writes no files, prints absolute paths; `<BUI>` is `.mooncakes/justjavac/bui` for mooncakes installs or the checkout path for `moon.work`):

```bash
python <BUI>/scripts/gen_link_config.py --print-flags
```

Paste that single printed line into `"cc-link-flags"`. Do **not** add `"native-stub": ["wrapper.c"]` to your own `moon.pkg` — `wrapper.c` already belongs to and is compiled in package `justjavac/bui`. Use **forward slashes** (`C:/...` or `D:/...`) inside `moon.pkg` strings so backslash escapes never corrupt the path.

Example `app/moon.pkg` (replace the placeholder path with `--print-flags` output):

```text
import {
  "justjavac/bui" @bui,
  "justjavac/bui/kit" @kit,
  "justjavac/bui-rabbita" @ui,
  "justjavac/bui-rabbita/html" @html,
  "justjavac/bui-rabbita/style" @style,
  "justjavac/bui-rabbita/cmd" @cmd,
  "justjavac/bui-rabbita/sub" @sub,
  "justjavac/bui-rabbita/common" @common,
}

pkgtype(kind: "executable")

options(
  link: {
    "native": {
      "cc-link-flags": "PASTE_OUTPUT_OF_GEN_LINK_CONFIG_PRINT_FLAGS",
    },
  },
)
```

On Windows a typical value ends with `bui_kit.lib ... bui_core.lib user32.lib gdi32.lib imm32.lib`; on Linux it is `-L... -Wl,--start-group -lbui_kit ... -Wl,--end-group -lm -lpthread -ldl -lstdc++`. Re-run `--print-flags` and update `moon.pkg` after moving the `bui` checkout. Inside the `bui` repository itself, packages carry `// BEGIN gen-link-config` / `// END gen-link-config` blocks maintained by `python -B scripts/gen_link_config.py --write` — never hand-edit those blocks.

## 3. Write the TEA app and verify it

Look up exact parameter types, units and examples with `moon ide doc` before guessing APIs — e.g. `moon ide doc "Session::type_text"`, `moon ide doc "elmish"` or `moon ide doc "Style::padding_all"`.

`@ui.elmish` takes `model` (`Model : Eq`), `view : (Model, @cmd.Emit[Msg]) -> @html.Html`, `update : (Model, Msg, @cmd.Emit[Msg]) -> (Model, @cmd.Cmd)` and optional `subscriptions`. Keep `update` pure; return `@cmd.Cmd` values for effects. Put imports in `moon.pkg` (as shown in the previous section; `.mbt` files in this project do not carry per-file `import` blocks). This counter was compiled and tested headlessly:

```mbt
enum Msg {
  Inc
  Dec
}

pub fn counter_app() -> @ui.App {
  @ui.elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[Msg]) {
      @html.div(
        style=@style.Style::new()
          .flex_col()
          .gap(12.0)
          .padding(@style.Edge::all(16.0))
          .bg(@style.Color::rgb(30, 41, 59))
          .fg(@style.Color::white())
          .radius(12.0),
        [
          @html.span(n.to_string()),
          @html.div(
            style=@style.Style::new().flex_row().gap(8.0),
            [
              @html.button(id="inc", on_click=emit(Inc), "+"),
              @html.button(id="dec", on_click=emit(Dec), "-"),
            ],
          ),
        ],
      )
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

Build, test and run from the workspace root (use explicit package paths so `bui` workspace members are not all built/tested together):

```bash
moon build --target native app              # debug executable
moon build --target native --release app    # release executable
moon test --target native app               # only app tests (or -p yourname/desktop_app)
moon run --target native app                # opens a native window and BLOCKS until closed
```

For agent verification in a non-interactive shell, prefer `moon test` with `mount_headless` (below) over `moon run`, which opens a desktop window and waits in the native event loop. Read stdout `Artifacts:` for the binary path instead of hardcoding `_build/native/debug/build/...` — MoonBit CLI builds differ in output prefixes and some Linux builds name the file `app.exe`.

Headless smoke test (save as `app/counter_wbtest.mbt` — `_wbtest` so it shares the package scope with private helpers if needed; `moon.pkg` already imports `"justjavac/bui/kit" @kit` above):

```mbt
test "counter increments headlessly" {
  let session = counter_app().mount_headless(width=400, height=300)
  assert_true(session.has_text("0"))
  match session.bounds("inc") {
    Some((x, y, w, h)) => {
      let _ = session.click(x + w / 2.0, y + h / 2.0)
      session.tick(16)
      assert_true(session.has_text("1"))
    }
    None => assert_true(false)
  }
  session.free()
  @kit.text_sync()
}
```

## 4. Choose how the app runs

- **`app.run(title?=..., width?=..., height?=..., theme?=...)`** — opens a native window and blocks until close. Default `theme` is `@style.Theme::dark()`. On this synchronous host, `@cmd.effect`/`perform`/`attempt` run their async function through a **blocking** `run_async_main` bridge (it blocks the calling thread until the coroutine finishes).
- **`app.run_cli(title?=..., width?=..., height?=..., theme?=..., story?=..., frames?=...)`** — synchronous CLI-aware runner: parses `--size WxH`, `--screenshot FILE`, `--storyboard DIR` (calls `story(session, dir)` with a headless `@ui.Session`, or saves `dir/00-initial.png` by default), and `--frames DIR` (only runs when `frames` callback is given, otherwise prints a warning and writes zero files); falls back to `app.run` when none of those flags are passed. Flag helpers live in `@ui` directly: `@ui.arg`, `@ui.has_flag`, `@ui.parse_size`, `@ui.size_arg`.
- **`app.mount_window(...) -> WindowHost?` and `@async_window.run_window`** — non-blocking `WindowHost` (`pump`, `is_open`, `wake_delay`, `session`, `post_cmd`, `request_repaint`, `request_focus`, `set_close_listener`, `close`, `free`) for external main-thread loops (`set_close_listener` fires once when the window closes so custom loops can wait on an event instead of polling `is_open()`). For coroutine I/O (`moonbitlang/core/async` HTTP/sockets/files) overlapping native window frames, **prefer `@async_window.run_window(app, title?=..., width?=..., height?=..., theme?=..., on_start?=..., on_close?=..., on_mounted?=...)`** from package `justjavac/bui-rabbita/async_window` (import `"justjavac/bui-rabbita/async_window" @async_window` and `"moonbitlang/core/async" @async` in `moon.pkg`) — you do not need to hand-write an `ExternalEventLoop` or `MsgWaitForMultipleObjectsEx` adapter (full compilable example in `references/tea-and-effects.md`). Call `run_window` synchronously **before any `async` suspension** (first line of `async fn main`, or right after synchronous CLI/headless branches that `return` without starting coroutines). `on_mounted` runs once on mount success before `on_start` with a **borrowed** `WindowHost` (never call `host.free()` or `host.session().free()`; you may save `host.session()`, call `host.request_focus()`/`host.request_repaint()`, or `host.close()` to self-close immediately while still running `on_close`). `WindowEventLoop`'s `ExternalEventLoop` impl is also public (`pub impl`), so a custom loop driver can pass `@async_window.WindowEventLoop::new()` directly to `@async.set_external_event_loop` instead — choose one approach, never call `set_external_event_loop` yourself and then call `run_window` in the same process (duplicate registration aborts). `host.request_focus()` (also on `@kit.Window`) restores minimized/hidden state (`1`/`2`, preserving maximized `3`) and requests foreground focus on the main thread; safe no-op after `close()`/`free()`, subject to OS foreground-lock policy (and on X11 `XSetInputFocus` alone may not raise or `_NET_ACTIVE_WINDOW`-activate). From `group.spawn_bg` coroutines, deliver results to TEA with `host.post_cmd(emit(Msg...))` on the main thread: `emit(msg)` alone only builds a lazy `Cmd` and never calls `update` unless executed. `post_cmd` runs the command and drains jobs without nesting an async loop, queues tight scene-diff damage, re-arms native timers and wakes the loop; pass non-blocking commands (`emit`/`custom_cmd`/`batch`/`delay`, not `effect`/`perform`/`attempt`), call on the main thread outside `draw`/event dispatch, and treat `host` as borrowed (never `free()`).
- **`app.mount_headless(width=..., height=..., theme?=...) -> Session`** — offscreen RGBA raster for tests and screenshots (see `bui-testing`).

Form controls: `@html.input` (text, search, number, password, checkbox, radio, range), `@html.textarea` and `@html.select` already mount **native** kit controls automatically with caret/IME/clipboard/undo and transform/clip compositing. Do not hand-build `@ext.IslandHost` inside a TEA view.

## 5. Porting from Rabbita (`moonbit-community/rabbita`)

`@ui`, `@html`, `@cmd`, `@sub` and `@common` track Rabbita 0.18.0 names closely. Typical renames:

- `@rabbita` (`moonbit-community/rabbita`) → `@ui` (`justjavac/bui-rabbita`); `rabbita/html` → `justjavac/bui-rabbita/html`; `rabbita/cmd` → `.../ui/cmd`; `rabbita/sub` → `.../ui/sub`.
- `style?` is `style? : @style.Style` (typed builder), **not** CSS strings or `Array[String]`; `style_tag` / `<style>` do not exist. `class?` is an identifier only (no CSS stylesheet cascade).
- No URL router subscriptions (`on_url_changed`, `on_url_request`) and no DOM `Html::from_vnode`/`to_virtual_dom`/`mount(element_id)` DOM target; use model route state + `Val::switch` and `App::run`. Full parity notes: `docs/rabbita-parity.md`.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| `moon.mod only supports versioned registry dependencies in import` | Wrote `"justjavac/bui"` without `@version` by hand in `moon.mod` `import`. Run `moon add justjavac/bui` (mooncakes) or write `"justjavac/bui@0.1.3"` plus `moon.work` members for a local checkout. |
| `Failed to find moon.mod ... .mooncakes/justjavac/bui` during package discovery | Tried to add `.mooncakes/justjavac/bui` as a `moon.work` local member. Keep registry dependencies managed by `moon add`/`moon update` (do not put them in `moon.work`); reserve `moon.work` for real checkouts outside `.mooncakes`. |
| `moon work init` rejects `app` saying no `moon.mod` | `app/moon.mod` is missing or failed to parse (e.g. unversioned `import`). Fix `moon.mod` first, then run `moon work init`. |
| `LNK2019 unresolved external symbol` for `BK_*`/`BUI_*` or `-lbui_kit` not found | Executable or test package `moon.pkg` lacks `cc-link-flags`. Fill it from `python <BUI>/scripts/gen_link_config.py --print-flags`. Do not hardcode `Release/` subpaths (Ninja builds place `.lib` directly under `<dir>`). |
| `C1083: Cannot open include file: 'GPU_raster.h'` or `'BUI_kit.h'` when compiling `wrapper.c` from a local `moon.work` checkout | `wrapper.c` is compiled from `<BUI>` with cwd = your workspace root, and committed relative `stub-cc-flags` `-I` candidates did not cover `<BUI>`'s location. Run `python <BUI>/scripts/gen_link_config.py --write --local-stub` once, then retry `moon build`/`moon test`. |
| `LNK2019 unresolved external symbol main` when running bare `moon build` in the workspace | Bare `moon build` without a package path tried to build workspace library members as executables. Pass the app path (`moon build --target native app`) or `-p` full package name for tests. |
| `moon -C app test` runs hundreds of tests from `bui` too | `-C app` still sees the enclosing `moon.work` and tests all workspace members. Run `moon test --target native app` or `moon test --target native -p yourname/desktop_app` from the workspace root. |
| Windows link error with backslashes mangled | Backslashes inside `"cc-link-flags"` string escape characters. Use forward slashes (`C:/...`) as printed by `--print-flags`. |
| `moon run` hangs an agent / CI session | `App::run` opens a real native window and blocks in its message loop until closed. Verify in automation with `moon test` + `mount_headless`, or run with an explicit timeout and close the window. |
| Async network/file `Cmd` freezes the window for its whole duration | On `App::run` and headless `Session`, `effect`/`perform`/`attempt` bridge through blocking `run_async_main`. Use `@async_window.run_window` (`justjavac/bui-rabbita/async_window`) for concurrent coroutine I/O (see `references/tea-and-effects.md`). |
| Typing letters or space triggers global hotkeys, or one press triggers a shortcut twice | Put `.stop_plain_keydown()` on text input `attrs` (`attrs=@html.Attrs::build().stop_plain_keydown()`) so plain characters don't bubble to root `on_keydown`, and filter root handlers with `@ui.is_plain_shortcut(k, key)`. Attach each shortcut in **one** channel only — `Session::key` fires both DOM `on_keydown` bubbling and `@sub.on_key_down` subscriptions. |
| `@sub.on_key_down` sees Escape already blurred/cleared input, or `/` lands inside search after blur | `on_key_down` subscriptions run after native island key routing; native Escape (`TE_CANCEL`) drops kit focus before subscriptions run. Add `attrs.prevent_key_default(["Escape", "ArrowUp", "ArrowDown"])` on the input so app layered-Escape / arrow-selection logic runs before defaults; use `session.blur()` (not focusing another widget) to clear focus and `session.focus_next(backwards?)` + `session.click_focused()` for Tab traversal and Enter/Space activation. |
| Pointer hover feels laggy or list scrolling/input stutters in a dense UI | Avoid `on_mouseenter`/`on_mousemove` model `Msg` updates just to paint hover styles: use `Style::hover` (CSS `:hover`) so TEA does not rebuild the model on every move. Pass `rev` to `@ui.canvas` for static icons/covers so unrelated model updates do not dirty them, give list rows `blur=false` (or omit `backdrop_blur` on opaque rows), and avoid full-screen `@ui.canvas` painters running per-pixel loops every frame. Keep `transition` hover durations short (~80–120 ms) with a clearly visible hover fill. When driving `WindowHost` manually, `host.frames()` reports how many frames were actually presented (0 on no-op pumps). |
| Self-test helpers unbound (`The value identifier ... is unbound`) from `main.mbt` | The helper module was named `*_test.mbt` (e.g. `self_test.mbt`), which MoonBit compiles **only** as a blackbox test target, never into the executable. Rename to `selftest.mbt` (no `_test` suffix). |
| Startup/live UI repaints continuously while idle | `custom_request_frame(ms)` / `invalidate()` is called from a keepalive timer or every state poll even when visible pixels did not change. Gate redraws on explicit dirty state + exact visible snapshot and stop scheduling live frames when nothing is active (see `bui-kit-ffi` and `bui-performance`). |
| Release rebuild fails with `LNK1104` or old binary lingers | Previous app process is still running. Stop it before rebuilding, and redirect stdout when running a Windows GUI-subsystem app's headless flags (`--self-test > log`). |
| Upgraded `bui` but runtime behavior/API mismatches or startup fails | Kept old `.lib` files / `cc-link-flags` from the previous registry version. Rebuild C libraries inside the new `.mooncakes/justjavac/bui` and refresh every executable/test package's link flags. |
| Close-to-tray crashes or leaks window resources | Tried to free the window inside `on_close` or forgot to clear caches/keyed images; use the deferred teardown pattern in `bui-kit-ffi` / `bui-ext-canvas-shell`. |

Read [references/tea-and-effects.md](references/tea-and-effects.md) for `Val` reactivity, `Cmd`/`Sub` lifecycles, and non-blocking `WindowHost` + coroutine patterns.
