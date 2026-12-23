---
name: bui-testing
description: >-
  Test bui @ui or @kit apps headlessly without opening windows, write deterministic UI tests with mount_headless and Session input/tick methods, capture screenshots or storyboards from apps, and maintain pixel golden baselines. Use when a user asks to write unit/UI tests for a BUI app, simulate clicks, keyboard input, hover or scrolling, advance timers and animations, assert on rendered text or styles, export PNG/PPM frames from an app, run golden.py compare/capture, or fix flaky/nondeterministic screenshots across processes or Windows editions.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.0.0"
---

# Headless testing, screenshots and goldens for `bui`

`@ui` headless sessions mount the real layout, paint and input pipeline into an offscreen `Raster` — no window, no display server, no DOM. `@kit` apps can render a `Context` directly into `@kit.Raster` (`bui-kit-ffi`).

Tests need `cc-link-flags` in the test package's `moon.pkg` `link.native` section (same flags as executables — `python <BUI>/scripts/gen_link_config.py --print-flags` for external apps, or `python -B scripts/gen_link_config.py --write` inside the `bui` repo). Always pass `--target native`.

## 1. Test file naming: `*_test.mbt` vs `*_wbtest.mbt` (first pitfall to avoid)

MoonBit file suffixes decide package visibility:

- `foo_test.mbt` → **blackbox** test package: can only see **public** (`pub`) symbols of the package under test. Accessing a private `fn my_app()` in `main.mbt` fails with `Error: [4021] The value identifier ... is unbound` (verified on `moon 0.1.20261221`).
- `foo_wbtest.mbt` → **whitebox** test: compiled into the same package, so private functions and types are accessible.

For `pkgtype(kind: "executable")` (`main`) packages, prefer `*_wbtest.mbt` for whitebox tests, or expose `pub fn my_app() -> @ui.App` and use blackbox `*_test.mbt` (MoonBit warns `Main package ... uses blackbox-only test inputs` when a main package has `.mbt.md` or blackbox test inputs — `*_wbtest.mbt` avoids that warning). Also `moon test` counts `README.mbt.md` blocks fenced with ```` ```mbt check ```` as tests — use ```` ```mbt nocheck ```` for untested illustrative blocks.

Run targeted tests so you do not accidentally test all `bui` workspace members:

```bash
moon test --target native app                         # package directory path (in moon.work workspace)
moon test --target native -p yourname/desktop_app     # by full package name
moon test --target native -p yourname/desktop_app -f "*counter*"   # filter test names by glob (-f)
moon test --target native -j 4                        # cap parallel test executables (inside bui repo)
```

## 2. `Session` lifecycle and virtual clock

Standard pattern (this exact flow was compiled and run in an external `bui` consumer module):

```mbt
test "counter increments and updates text" {
  let session = counter_app().mount_headless(width=400, height=300)
  assert_true(session.has_text("0"))
  match session.bounds("inc") {
    Some((x, y, w, h)) => {
      assert_true(session.click(x + w / 2.0, y + h / 2.0))
      session.tick(16)
      assert_true(session.has_text("1"))
      assert_true(!session.has_text("0"))
    }
    None => assert_true(false)
  }
  session.free()
  @kit.text_sync()
}
```

Rules that keep `Session` tests reliable:

1. **Always advance with `session.tick(ms)` after input or state changes.** Input methods enqueue/dispatch events and `Cmd`s; `tick(ms)` advances the **virtual clock** by `ms` milliseconds, fires due `@cmd.delay` and `@sub.every` timers and one animation frame, drains queued messages/jobs, and repaints layout/styles. A single larger tick (`session.tick(1000)`) also settles many timer-based updates faster than hundreds of 1 ms ticks — except when an animation has intermediate frames you want to sample individually.
2. **Release in order**: call `session.free()` before returning from the test, and call `@kit.text_sync()` once before process exit (`moon test` binary exit) so BUI's background font-index thread finishes cleanly.
3. Never read `session.pixels()` inside a tight per-pixel loop (`session.pixels()` copies the framebuffer each call) — bind `let px = session.pixels().unwrap()` once outside the loop (`AGENTS.md` §5).
4. `@ui.now_ms()` returns virtual clock milliseconds (`Int32`) and `@ui.tick(ms)` advances the runtime clock outside a session when needed. Never call wall-clock time (`@time`/`now_ms` OS clocks, `std` time) inside `model`, `update`, `view` or stories.

## 3. `Session` methods cheat sheet (verified signatures)

All from `src/ui/pkg.generated.mbti` and `src/ui/input_island.mbt`:

| Purpose | Method and return type |
|---|---|
| Pointer | `press(x, y) -> Bool`, `release(x, y) -> Bool`, `click(x, y) -> Bool`, `context_menu(x, y) -> Bool`, `mouse_move(x, y) -> Bool`, `wheel(x, y, dx, dy) -> Bool` (`Double` coords/deltas) |
| Keyboard | `key(text : String, keysym : String, mods : Int32) -> Bool`, `key_up(text : String, keysym : String, mods : Int32) -> Bool` |
| Focus / resize | `focus_id(id : String) -> Bool`, `resize(width : Int32, height : Int32)`, `set_hidden(hidden : Bool)` |
| Scroll | `scroll_to(id, sx, sy) -> Bool`, `scroll_offset(id, dx, dy) -> Bool`, `scroll_of(id) -> (Double, Double)?` |
| Time | `tick(ms : Int32)` (also written `Int` literals — `Int32` accepts integer literals), `flush()`, `has_active_animations() -> Bool` |
| Text & bounds | `has_text(needle : String) -> Bool`, `texts() -> Array[String]`, `bounds(id : String) -> (Double, Double, Double, Double)?`, `bounds_by_text(label : String) -> (Double, Double, Double, Double)?` (`x, y, w, h` centers) |
| Style & state | `style_of(id : String) -> @style.ComputedStyle?`, `state_flags(id : String) -> @style.StateFlags?`, `hovered() -> String?`, `active() -> String?`, `focused() -> String?` |
| Tree inspection | `markup() -> String` (serialized markup snapshot), `html() -> @html.Html`, `node_count() -> Int32` |
| Native islands | `native_input_count() -> Int32`, `native_input_text(id) -> String?`, `native_input_checked(id) -> Bool?`, `native_select_index(id) -> Int32?` |
| Pixels & lifetime | `pixels() -> Bytes?`, `width() -> Int32`, `height() -> Int32`, `free()` |

Typing characters and named keys with `session.key(text, keysym, mods)` (from `src/demos/support/support.mbt`):

- Named keys: `session.key("", "Return", 0)`, `session.key("", "Tab", 0)`, `session.key("", "Escape", 0)`, `session.key("", "Down", 0)`.
- Typing one character `c`: `text = c.to_string()`, `keysym = if c == ' ' { "space" } else { text }`, `session.key(text, keysym, 0)`. For text fields click the input first (or `focus_id`) so it has focus.
- `mods` bitmask verified in `Story::ctrl`: `0` = none, `2` = Ctrl (`ctrl(s, shift=true)` passes `3` = Ctrl+Shift, so bit `1` is Shift and bit `2` is Ctrl). Check `src/ui/app.mbt` `keyboard_from` for Alt/Meta bit positions if needed.

## 4. Exporting screenshots from a headless session

`session.pixels()` returns **premultiplied `0xAARRGGBB` little-endian bytes** — i.e. per pixel byte order **`B, G, R, A`** (`src/ui/app.mbt:316` doc comment: bytes B, G, R, A). On the opaque headless raster `A` is set to `255` (verified code fills byte `i*4+3 = 255` for non-alpha rasters). Do **not** write these bytes straight into an RGB/RGBA PNG/PPM buffer without swapping B and R — otherwise red renders blue.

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

- `src/demos/support/support.mbt`: `save_png(path, w, h, pixels)` encodes PNG via `mizchi/image` after converting BGRA to RGBA — and `@demos.run_app(app, ...)` gives every demo **`--screenshot FILE`**, **`--storyboard DIR`**, **`--frames DIR`**, **`--size WxH`** CLI flags out of the box.
- `src/examples/support/support.mbt`: `pixels_ppm(px, w, h)` (PPM `P6` encoder) and `raster_ppm(r)`.

For user apps, either write a tiny CLI branch in `main` checking `@env.args()` (`"moonbitlang/core/env"`) for `--screenshot` / `--storyboard` and call `app.mount_headless(...)` yourself, or run inside the repo's demo support package. `@ui.App` itself does **not** parse `--screenshot` — `App::run` ignores CLI args and opens a window.

## 5. Storyboards and golden baselines (repository demos)

Inside `bui`, visual regression uses self-approved PNG baselines in `goldens/` indexed by `goldens/manifest.json` (no Rust, never runs upstream Rust demos):

```bash
python -B scripts/golden.py list
python -B scripts/golden.py compare --strict                 # full P0 pixel-exact check (all entries)
python -B scripts/golden.py compare --demo hud --strict      # single demo (screenshot + storyboard)
python -B scripts/golden.py self-test                        # fast manifest/PNG/table consistency check
python -B scripts/golden.py capture --demo NAME --package src/demos/NAME --mode both --size WxH
```

Classification rules (`goldens/README.md`):

- **P0**: 0 pixels differ — required by `--strict`.
- **P1**: max channel diff `≤ 8/255`, changed pixels `≤ 0.1%`, grayscale SSIM `≥ 0.995` — allowed only **without** `--strict`.
- **P2**: anything else → fails, writes red-highlight diff masks under `_analysis/golden_diff/<demo>/<mode>/`.

Never re-capture baselines to silence an unexplained failure. Investigate first (see `bui-debug`), and capture deliberately only when a visual change is intended — then review the PNG diffs together with `manifest.json`. Full pixel goldens run in CI on `windows-latest` only (fonts differ on Linux/macOS); C oracle parity (`python -B scripts/check_oracle.py`) compares C and MoonBit binaries on the **same machine**, so it runs on both Windows and Linux.

Read [references/golden-and-determinism.md](references/golden-and-determinism.md) for determinism rules, storyboard design and cross-machine font pitfalls.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| `The value identifier my_app is unbound` in `foo_test.mbt` | `foo_test.mbt` is a blackbox package and `my_app` is private. Rename to `foo_wbtest.mbt` or make the constructor `pub`. |
| Test sees old text after `session.click(...)` | Message/callback processed asynchronously or queued; call `session.tick(16)` (or larger `ms` for timers) after input before asserting. |
| Timer animation never advances in test | Used wall-clock time or forgot `session.tick(ms)`. Drive virtual time via `session.tick(ms)` and use `@ui.now_ms()` for timestamps. |
| Test crashes at process exit | Forgot `session.free()` and/or `@kit.text_sync()` before exit while font index thread still running. |
| Red/green screenshot colors swapped or blue-tinted red | Wrote `session.pixels()` (`B, G, R, A`) directly as RGBA — convert channels (`R = px[base+2]`, `B = px[base]`) or use repo `save_png`/`pixels_ppm`. |
| Passes locally, fails `golden compare --strict` on CI with tiny fixed pixel diff | Font fallback / Windows Server font differences (e.g. `♫` resolved via `Arial Narrow`/Inter before `seguisym.ttf`, missing `Bahnschrift`/`Arial Narrow` on Server) or symbol glyph not in primary font. Test candidate glyphs on CI and prefer CI-verified symbols (`▶ ◎ ✉ ▤ ⌖ ◉ ◆`). |
| Storyboard frames non-identical across runs | `Map`/`Set` unsorted iteration order (sort keys with `@demos.str_less` or `@demos.str_cmp`), wall-clock time/epoch, unsorted async completions, native text caret blink in captured frames. |
