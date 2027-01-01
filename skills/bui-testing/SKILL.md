---
name: bui-testing
description: >-
  Test bui @ui or @kit apps headlessly without opening windows, write deterministic UI tests with mount_headless and Session input/tick methods, capture screenshots or storyboards from apps, maintain pixel golden baselines, and write incremental-vs-full paint equivalence and async/window integration tests. Use when a user asks to write unit/UI tests for a BUI app, test custom damage/invalidation or cache equivalence, simulate clicks, keyboard input, hover or scrolling, advance timers and animations, assert on rendered text or styles, export PNG/PPM frames from an app, run golden.py compare/capture, stabilize flaky async/network tests, or fix nondeterministic screenshots across processes or Windows editions.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.1.0"
---

# Headless testing, screenshots and goldens for `bui`

`@ui` headless sessions mount the real layout, paint and input pipeline into an offscreen `Raster` — no window, no display server, no DOM. `@kit` apps can render a `Context` directly into `@kit.Raster` (`bui-kit-ffi`).

For the snippets below, import `"justjavac/bui-rabbita" @ui`, `"justjavac/bui-rabbita/html" @html` and `"justjavac/bui-rabbita/cmd" @cmd` in the test package's `moon.pkg` (plus `"justjavac/bui/kit" @kit` where `@kit.text_sync()` is called).

Tests need `cc-link-flags` in the test package's `moon.pkg` `link.native` section (same flags as executables — `python <BUI>/scripts/gen_link_config.py --print-flags` for external apps, or `python -B scripts/gen_link_config.py --write` inside the `bui` repo). Always pass `--target native`.

## 1. Test file naming: `*_test.mbt` vs `*_wbtest.mbt` (first pitfall to avoid)

MoonBit file suffixes decide package visibility:

- `foo_test.mbt` → **blackbox** test package: can only see **public** (`pub`) symbols of the package under test. Accessing a private `fn my_app()` in `main.mbt` fails with `Error: [4021] The value identifier ... is unbound` (verified on `moon 0.1.20261221`).
- `foo_wbtest.mbt` → **whitebox** test: compiled into the same package, so private functions and types are accessible.

For `pkgtype(kind: "executable")` (`main`) packages, prefer `*_wbtest.mbt` for whitebox tests, or expose `pub fn my_app() -> @ui.App` and use blackbox `*_test.mbt` (MoonBit warns `Main package ... uses blackbox-only test inputs` when a main package has `.mbt.md` or blackbox test inputs — `*_wbtest.mbt` avoids that warning). Also `moon test` counts `README.mbt.md` blocks fenced with ```` ```mbt check ```` as tests — use ```` ```mbt nocheck ```` for untested illustrative blocks.

**Never name regular (non-test) source modules `*_test.mbt` or `*_wbtest.mbt`** (e.g. `self_test.mbt`): MoonBit compiles those suffixes only into test targets, so `main.mbt` fails with `unbound` for functions defined in them. Use names like `selftest.mbt` or `testkit_helpers.mbt`.

Run targeted tests so you do not accidentally test all `bui` workspace members:

```bash
moon test --target native app                         # package directory path (in moon.work workspace)
moon test --target native -p yourname/desktop_app     # by full package name
moon test --target native -p yourname/desktop_app -f "*counter*"   # filter test names by glob (-f)
moon test --target native -j 4                        # cap parallel test executables (inside bui repo)
```

Inside the `bui` repository itself, `python -B scripts/dev.py test [PATH ...]` is the safe local wrapper around `moon test --target native -j 4`: it auto-touches `src/wrapper.c` when `wrapper_manual.c`/`bui_common.h` changed, serializes concurrent builds with an OS lock, checks no `fsanitize` flags remain in `moon.pkg`, and preserves `moon`'s real exit code (never pipe `moon test` into `| tail`, which returns `tail`'s `0` and masks failures). Never run two `moon` commands concurrently against the same checkout's `_build`.

## 2. `Session` lifecycle and virtual clock

Standard pattern (this exact flow was compiled and run in an external `bui` consumer module):

```mbt
enum DemoMsg {
  Inc
}

fn counter_app() -> @ui.App {
  @ui.elmish(
    model=0,
    view=fn(n : Int, emit : @cmd.Emit[DemoMsg]) {
      @html.div([
        @html.span(n.to_string()),
        @html.button(id="inc", on_click=emit(Inc), "+"),
      ])
    },
    update=fn(n : Int, msg : DemoMsg, _emit : @cmd.Emit[DemoMsg]) {
      match msg {
        Inc => (n + 1, @cmd.none)
      }
    },
  )
}

test "counter increments and updates text" {
  let session = counter_app().mount_headless(width=400, height=300)
  assert_true(session.has_text("0"))
  assert_true(session.click_id("inc", tick_ms=16))
  assert_true(session.has_text("1"))
  assert_false(session.has_text("0"))
  session.free()
  @kit.text_sync()
}
```

`click_id(id, tick_ms?)` clicks the element center in viewport coordinates (mapping `bounds` layout coordinates by adjusting for ancestor scroll offsets and CSS transforms) and returns `true` iff `id` had bounds and was clicked (`false` only when the element has no bounds — unlike `session.click(x, y)`, whose `Bool` means whether a handler handled the event and is often `false` on native inputs). `type_text(text, into?)` optionally clicks and focuses `into` (an element `id`) and sends each character through `session.key` (mapping space to the `"space"` keysym).

Rules that keep `Session` tests reliable:

1. **Always advance with `session.tick(ms)` after input or state changes.** Input methods enqueue/dispatch events and `Cmd`s; `tick(ms)` advances the **virtual clock** by `ms` milliseconds, fires due `@cmd.delay` and `@sub.every` timers and one animation frame, drains queued messages/jobs, and repaints layout/styles. A single larger tick (`session.tick(1000)`) also settles many timer-based updates faster than hundreds of 1 ms ticks — except when an animation has intermediate frames you want to sample individually.
2. **Release in order**: call `session.free()` before returning from the test, and call `@kit.text_sync()` once before process exit (`moon test` binary exit) so BUI's background font-index thread finishes cleanly.
3. Never read `session.pixels()` inside a tight per-pixel loop (`session.pixels()` copies the framebuffer each call) — bind `let px = session.pixels().unwrap()` once outside the loop (`AGENTS.md` §5).
4. `@ui.now_ms()` returns virtual clock milliseconds (`Int32`) and `@ui.tick(ms)` advances the runtime clock outside a session when needed. Never call wall-clock time (`@time`/`now_ms` OS clocks, `std` time) inside `model`, `update`, `view` or stories.

## 3. `Session` methods cheat sheet (verified signatures)

All from `rabbita/src/pkg.generated.mbti` and `rabbita/src/input_island.mbt`:

| Purpose | Method and return type |
|---|---|
| Pointer | `press(x, y) -> Bool`, `release(x, y) -> Bool`, `click(x, y) -> Bool`, `context_menu(x, y) -> Bool`, `mouse_move(x, y) -> Bool`, `wheel(x, y, dx, dy) -> Bool` (`Double` coords/deltas) |
| Keyboard | `key(text : String, keysym : String, mods : Int32) -> Bool`, `key_up(text : String, keysym : String, mods : Int32) -> Bool`, `type_text(text : String, into? : String) -> Unit` |
| By id helpers | `click_id(id : String, tick_ms? : Int32) -> Bool`, `text_input_focused() -> Bool` (real native island focus, not stale `focus_path`) |
| Focus / resize | `focus_id(id : String) -> Bool`, `resize(width : Int32, height : Int32)`, `set_hidden(hidden : Bool)` |
| Scroll | `scroll_to(id, sx, sy) -> Bool`, `scroll_offset(id, dx, dy) -> Bool`, `scroll_of(id) -> (Double, Double)?` |
| Time | `tick(ms : Int32)` (also written `Int` literals — `Int32` accepts integer literals), `flush()`, `has_active_animations() -> Bool` |
| Text & bounds | `has_text(needle : String) -> Bool`, `texts() -> Array[String]`, `bounds(id : String) -> (Double, Double, Double, Double)?`, `bounds_by_text(label : String) -> (Double, Double, Double, Double)?` (`x, y, w, h` centers) |
| Style & state | `style_of(id : String) -> @style.ComputedStyle?`, `state_flags(id : String) -> @style.StateFlags?`, `hovered() -> String?`, `active() -> String?`, `focused() -> String?` |
| Tree inspection | `markup() -> String` (serialized markup snapshot), `html() -> @html.Html`, `node_count() -> Int32` |
| Native islands | `native_input_count() -> Int32`, `native_input_text(id) -> String?`, `native_input_checked(id) -> Bool?`, `native_select_index(id) -> Int32?` |
| Pixels & lifetime | `pixels() -> Bytes?`, `save_png(path : String) -> Bool` (writes RGB PNG directly), `width() -> Int32`, `height() -> Int32`, `free()` |

Typing characters and named keys with `session.key(text, keysym, mods)` (from `dev/src/demos/support/support.mbt`):

- Named keys: `session.key("", "Return", 0)`, `session.key("", "Tab", 0)`, `session.key("", "Escape", 0)`, `session.key("", "Down", 0)`.
- For typing whole strings into an input, prefer `session.type_text(text, into="input-id")` — it clicks/focuses the input and sends each character with the right `"space"` keysym. Use `session.key` directly for named/control keys.
- `mods` bitmask (from `rabbita/src/app.mbt` `keyboard_from`): bit `1` = Shift, `2` = Ctrl, `4` = Alt, `8` = Meta (`0` = none, `3` = Ctrl+Shift, `6` = Ctrl+Alt).
- `session.key` notifies **both** DOM `keydown` handlers (`on_keydown` bubbling) and `@sub.on_key_down` subscriptions (`emit_key_down`). Do not put the same app shortcut in both places — it will fire twice. For global single-letter shortcuts on root `on_keydown`, put `.stop_plain_keydown()` on text input `attrs` and check `@ui.is_plain_shortcut(k, key)` in the handler.

## 4. Exporting screenshots from a headless session

`session.pixels()` returns **premultiplied `0xAARRGGBB` little-endian bytes** — i.e. per pixel byte order **`B, G, R, A`** (`rabbita/src/app.mbt:316` doc comment: bytes B, G, R, A). On the opaque headless raster `A` is set to `255` (verified code fills byte `i*4+3 = 255` for non-alpha rasters). Do **not** write these bytes straight into an RGB/RGBA PNG/PPM buffer without swapping B and R — otherwise red renders blue.

Pure MoonBit RGB byte conversion (drop-in conversion helper returning packed RGB bytes; write to file with your file package or print/verify directly):

```mbt
fn session_rgb_bytes(px : Bytes, w : Int, h : Int) -> Bytes {
  // session.pixels() is B, G, R, A premultiplied little-endian.
  Bytes::makei(w * h * 3, fn(i) {
    let pix = i / 3
    let ch = i % 3
    let base = pix * 4
    if base + 3 >= px.length() {
      b'\x00'
    } else if ch == 0 {
      px[base + 2] // R
    } else if ch == 1 {
      px[base + 1] // G
    } else {
      px[base] // B
    }
  })
}
```

PPM is the simplest dependency-free file format (`P6\n<w> <h>\n255\n` header + RGB bytes). Inside the `bui` repository, reusable encoders already exist:

- `dev/src/demos/support/support.mbt`: `save_png(path, w, h, pixels)` encodes PNG via `mizchi/image` after converting BGRA to RGBA — and `@demos.run_app(app, ...)` gives every demo **`--screenshot FILE`**, **`--storyboard DIR`**, **`--frames DIR`**, **`--size WxH`** CLI flags out of the box.
- `dev/src/examples/support/support.mbt`: `pixels_ppm(px, w, h)` (PPM `P6` encoder) and `raster_ppm(r)`.

`App::run` itself ignores CLI args and always opens a window, but `@ui` ships **`app.run_cli(...)`** and **`session.save_png(path)`** directly — user apps need no `demos/support` import and no `native-stub` (file writes use root `wrapper_manual.c` helpers; PNG encoding is pure-MoonBit `mizchi/image`).

In `moon.pkg` import `"justjavac/bui-rabbita" @ui` and `"justjavac/bui-rabbita/html" @html`. Self-contained `main.mbt` (writes PNGs with `run_cli` and exits instead of opening a window when `--screenshot` or `--storyboard` is passed):

```mbt
fn main {
  let app = @ui.elmish(
    model=0,
    view=fn(n : Int, _emit : @cmd.Emit[Int]) {
      @html.div([@html.span(n.to_string())])
    },
    update=fn(n : Int, _msg : Int, _emit : @cmd.Emit[Int]) {
      (n + 1, @cmd.none)
    },
  )
  app.run_cli(
    title="Counter",
    width=400,
    height=300,
    story=fn(s : @ui.Session, dir : String) {
      let _ = s.save_png(dir + "/00-start.png")
      let _ = s.click_id("inc")
      let _ = s.save_png(dir + "/01-next.png")
    },
  )
}
```

Run with `moon run --target native <pkg> -- --screenshot out/frame.png --size 800x600` or `--storyboard shots`. `@ui.arg(flag)`, `@ui.has_flag(flag)`, `@ui.parse_size(text, default)` and `@ui.size_arg(w, h)` are also available for your own custom flags. With `App::run_cli`, `--frames DIR` is a no-op that prints an explicit warning when you do not pass a `frames` callback (unlike legacy helpers that could silently write zero files). Inside the `bui` repo, `@demos.save_png` / `@demos.encode_png_rgb` / `@demos.arg` now delegate to `@ui` equivalents.

## 5. Storyboards and golden baselines (repository demos)

Inside `bui`, visual regression uses self-approved PNG baselines in `goldens/` indexed by `goldens/manifest.json` (no Rust, never runs upstream Rust demos):

```bash
python -B scripts/golden.py list
python -B scripts/golden.py compare --strict                 # full P0 pixel-exact check (all entries)
python -B scripts/golden.py compare --demo hud --strict      # single demo (screenshot + storyboard)
python -B scripts/golden.py self-test                        # fast manifest/PNG/table consistency check
python -B scripts/golden.py capture --demo NAME --package dev/src/demos/NAME --mode both --size WxH
```

Classification rules (`goldens/README.md`):

- **P0**: 0 pixels differ — required by `--strict`.
- **P1**: max channel diff `≤ 8/255`, changed pixels `≤ 0.1%`, grayscale SSIM `≥ 0.995` — allowed only **without** `--strict`.
- **P2**: anything else → fails, writes red-highlight diff masks under `_analysis/golden_diff/<demo>/<mode>/`.

Never re-capture baselines to silence an unexplained failure. Investigate first (see `bui-debug`), and capture deliberately only when a visual change is intended — then review the PNG diffs together with `manifest.json`. Full pixel goldens run in CI on `windows-latest` only (fonts differ on Linux/macOS); C oracle parity (`python -B scripts/check_oracle.py`) compares C and MoonBit binaries on the **same machine**, so it runs on Windows, Linux and macOS.

Read [references/golden-and-determinism.md](references/golden-and-determinism.md) for determinism rules, storyboard design and cross-machine font pitfalls.

## 6. Incremental paint and async integration tests

For custom-drawn `@kit` apps, headless `Context::render` tests catch invalidation and cache bugs before opening a window:

- **Incremental vs full equivalence**: render the final state from a fresh raster with `ctx.render(raster, w, h, full=true)` as the reference. On a second fresh raster, replay input/state transitions using `ctx.render(..., full=false)` and compare pixel bytes — require **0 differing bytes**, not a tolerance, at 1x and at least one HiDPI scale (for example 1.25x). Cover hover moves (including same-hit-zone coordinate changes), scroll start/settle, modal open/close, filter/search, selection, theme switch and data updates.
- **No-op ticks emit zero damage**: force a keepalive/clock-only update with unchanged visible state, call `ctx.render(..., full=false)` and assert the returned damaged-region count is `0`. This is the regression test for unconditional `invalidate()` / `custom_request_frame()` loops.
- **Cache equivalence and invalidation**: test cache hit reuse, distinct keys for color/DPI/subpixel phase, field-change invalidation, eviction bounds and pixel equivalence against the direct path. Any keyed image eviction must call `@kit.image_forget`.
- **Real-window damage stress**: run the app with `BUI_CHECK_DAMAGE=1` while scripting hover, scroll, modal open/close and resize; expect zero `bui: damage missed` lines and a clean exit (so diagnostics flush). This complements, not replaces, byte-exact unit matrices.

For async/network/native integration tests (downloads, workers, tray/loop tests):

- Never call `@async.set_external_event_loop` in tests — it is a process-wide singleton. Test app logic directly or with isolated loop adapters; avoid touching the user's real profile/registry/download directory (use temp dirs/state under `_build/` and clean them up).
- Do not synchronize with fixed millisecond sleeps. Use server-side gates, ref counters or deterministic loops so tests hold under parallel load. Group CPU-heavy/loopback scenarios into one sequential `async test` when concurrent tests starve each other.
- Bound test servers and clients: wrap blocking `accept()` in short timeout polls or serve a fixed number of connections, close file handles before rename/remove, and cancel/join worker tasks in `defer`/`protect_from_cancel` so teardown never hangs.
- Keep release/binary self-tests callable through a redirect/pipe on Windows GUI-subsystem executables: direct interactive runs may show no stdout until redirected to a log file.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| `The value identifier my_app is unbound` in `foo_test.mbt` | `foo_test.mbt` is a blackbox package and `my_app` is private. Rename to `foo_wbtest.mbt` or make the constructor `pub`. |
| Function in `self_test.mbt` is `unbound` in `main.mbt` | `self_test.mbt` ends in `_test.mbt`, so it is only compiled as a blackbox test target. Rename the module to `selftest.mbt` (no `_test` suffix). |
| Hotkey fires twice for one key press, or fires while typing in `<input>` | `Session::key` feeds both DOM `on_keydown` and `@sub.on_key_down` — keep the hotkey in only one. Put `.stop_plain_keydown()` on text input `attrs` and use `@ui.is_plain_shortcut` on root `on_keydown` (or check `session.text_input_focused()` in imperative code). |
| Test sees old text after `session.click(...)` | Message/callback processed asynchronously or queued; call `session.tick(16)` (or larger `ms` for timers) after input before asserting. |
| Timer animation never advances in test | Used wall-clock time or forgot `session.tick(ms)`. Drive virtual time via `session.tick(ms)` and use `@ui.now_ms()` for timestamps. |
| Test crashes at process exit | Forgot `session.free()` and/or `@kit.text_sync()` before exit while font index thread still running. |
| Red/green screenshot colors swapped or blue-tinted red | Wrote `session.pixels()` (`B, G, R, A`) directly as RGBA — convert channels (`R = px[base+2]`, `B = px[base]`) or use repo `save_png`/`pixels_ppm`. |
| Passes locally, fails `golden compare --strict` on CI with tiny fixed pixel diff | Font fallback / Windows Server font differences (e.g. `♫` resolved via `Arial Narrow`/Inter before `seguisym.ttf`, missing `Bahnschrift`/`Arial Narrow` on Server) or symbol glyph not in primary font. Test candidate glyphs on CI and prefer CI-verified symbols (`▶ ◎ ✉ ▤ ⌖ ◉ ◆`). |
| Storyboard frames non-identical across runs | `Map`/`Set` unsorted iteration order (sort keys with `@demos.str_less` or `@demos.str_cmp`), wall-clock time/epoch, unsorted async completions, native text caret blink in captured frames. |
| Incremental frame differs from full frame by a few edge pixels | Damage rectangles missed antialias/shadow/scrollbar bleed, or partial/full frames mixed cached and direct draw paths. Include bleed extents and route both paths through the same cache; compare bytes with zero tolerance. |
| Custom canvas is stale after gating redraws | The dirty stamp omitted a value the draw callback reads (hover coordinates, theme, scale, scroll). Add every paint input or gate pointer motion by visible sub-zone, and test same-zone/boundary moves. |
| Async tests pass locally but fail/flake under `-j` parallel runs | Fixed sleeps or shared CPU-heavy scenarios under load. Use server gates/ref counters, isolate engines/temp dirs, and group heavy scenarios sequentially instead of adding larger sleeps. |
| Test hangs during teardown | Blocking `accept()`/read without timeout, or worker/background coroutine still running. Use bounded accepts, explicit close/cancel/join in `defer`, and isolated temp paths. |
| Release `--self-test` prints nothing in an interactive terminal | The executable is GUI-subsystem; stdout only appears when piped/redirected. Run `app --self-test > _build/selftest.log` and check exit code/log. |
