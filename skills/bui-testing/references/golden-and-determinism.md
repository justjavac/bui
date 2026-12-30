# Determinism rules, storyboards and golden maintenance

Companion reference for `bui-testing`. Sources: `AGENTS.md` §5, `goldens/README.md`, `docs/demos-parity.md` §2, `dev/src/demos/support/support.mbt`.

## Virtual clock contract

- Inside `@ui` model/update/view/story code use `@ui.now_ms()` (virtual ms) — or `@demos.now()` inside repo demos (`@demos.now()` is `@ui.now_ms().to_double() / 1000.0`, seconds). Never use wall-clock epoch time or system randomness in views.
- `Session::tick(ms)` advances the clock **once**, then flushes once (`Story::tick` calls `session.tick(ms)`; `Story::shot` calls `session.flush()` once more before reading pixels). Both timer-based `Cmd::delay` / `Sub::every` and keyframe/transition interpolation key off this clock.
- `@demos.now()` is only seconds on the virtual clock: if a demo needs wall dates (`bui_calendar`, `bui_timer`, `bui_files`), pin a fixed epoch/date constant in `Model` (e.g. `CLOCK_BASE_EPOCH_S`, fixed `mtime` timestamps in an in-memory virtual FS) and derive displayed dates from `base + (@demos.now() - start)`. Otherwise baselines change from day to day.

## `Story` API for repo demos (`justjavac/bui-dev/demos/support`, `@demos`)

`App::run` CLI parsing in `@demos.run_app(app, title=..., width=..., height=..., theme=..., story=..., frames=...)` supports:

- `--screenshot FILE` — renders one headless frame **at `t = 0`** (no `tick` call: `mount_headless` → `session.pixels()` → `save_png`) and exits.
- `--storyboard DIR` — mounts a headless `Session` with virtual clock and runs `story(s)` (`Story::play`, `shot`, `click`, `hover`, `key`, …).
- `--size WxH` — overrides default window/storyboard size.

Useful `Story` methods (`dev/src/demos/support/support.mbt`):

- `s.shot("name") -> String` (saves `<dir>/name.png`, returns path) and `s.play("stage", [0, 200, 500])` — ticks ascending offsets from current time (`play` computes `ms - at` deltas so offsets must be ascending from 0) and saves `stage-XXXXms.png` (4-digit zero-padded ms).
- `s.click(id)` (clicks centre of element by `id`), `s.click_at(x, y)`, `s.click_by_text(label)`, `s.hover(id)`, `s.hover_at(x, y)`, `s.context_click(id)` (right-click), `s.press(x, y)`, `s.release(x, y)`, `s.drag(x1, y1, x2, y2, steps)`, `s.key(name)` (`session.key("", name, 0)`), `s.ctrl(name, shift)`, `s.type_text(text)` (per-character `session.key`), `s.type_into(id, text)` (click then type), `s.magnify_on(id, amount)`.

Write storyboard selectors on stable `id`s (`#inc`, `#opt0`) rather than brittle text search where labels change across locales, and avoid native text input caret blink in captured storyboard frames (caret blink uses real-time state or visible cursor — capture before caret appears or blur before `shot`).

## Golden baseline maintenance checklist

1. **Investigate before capturing**: when `golden.py compare --strict` fails, look at `_analysis/golden_diff/<demo>/<mode>/` and render both local actual frames and CI actual frames (see CI debug below) to locate exact differing bounding boxes. Never run `capture` to turn red green without knowing why pixels changed.
2. **Capture only the intended demo**: `python -B scripts/golden.py capture --demo NAME --package dev/src/demos/NAME --mode both --size WxH` (for `dev/src/examples/*` use `--package dev/src/examples/NAME`). `capture` rewrites `goldens/<demo>/...` PNGs and updates `manifest.json`.
3. **Restore `manifest.json` entry order after `capture`**: `cmd_capture` removes matching `(demo, mode)` entries and **appends them at the end of `m["entries"]`** (`scripts/golden.py:413–414`). After capturing an existing demo, sort entries back to their original `(demo, mode)` order (`git show HEAD:goldens/manifest.json` to read original order, then write with `json.dump(..., indent=2, ensure_ascii=False)` and trailing newline, LF endings). `self-test` passes either way, but restoring order keeps `manifest.json` diff limited to the intended sha256 lines instead of hundreds of moved lines.
4. **Run consistency gates**:
   - `python -B scripts/golden.py self-test` — checks P0/P1/P2 codec fixtures, every manifest frame `sha256` and IHDR `width`/`height`, that the set of `goldens/**/*.png` on disk equals the set referenced by `manifest.json` (no orphans/unlisted PNGs), and that `docs/demos-parity.md` `## 2. Golden` 29-row table matches `manifest.json` package, size and frame counts.
   - If frame counts change (story added/removed steps), update the `## 2. Golden` table row in `docs/demos-parity.md` too (`self-test` enforces alignment).
   - `python -B scripts/golden.py compare --demo NAME --strict` — must report `golden: OK ... strict=yes`.
5. **Review PNG diff visually** (`ReadMediaFile` on changed goldens or before/after side-by-side crops) and commit PNGs + `manifest.json` + source change together.

## Cross-machine pixel pitfalls (all observed on real CI)

1. **Two-level font fallback order**: for a codepoint missing from the primary font face, BUI first checks the rest of the CSS `font-family` list (`list_fallback`) **before** `system_fallback` (which uses `seguisym.ttf` for `U+2000..U+2BFF` symbols). If a `font-family` list includes `'Arial Narrow'` or `sans-serif` (which resolves to Segoe UI/Inter/Arial depending on edition), a symbol present in Arial (`U+266B` `♫` is `gid=393`) can resolve to a different outline on Windows Server than on desktop Windows. Symbols absent from all font-list faces fall through deterministically to `seguisym.ttf`.
2. **CI-verified symbols on `windows-latest`**: `▶` (U+25B6), `◎` (U+25CE), `✉` (U+2709), `▤` (U+25A4), `⌖` (U+2316), `◉` (U+25C9) and `◆` (U+25C6) are verified byte-identical between local Windows and GitHub `windows-latest` CI; `♫` (`U+266B`) is **not** safe inside `Bahnschrift, Arial Narrow, sans-serif`.
3. **Desktop-only Windows fonts**: fonts like `Bahnschrift` or `Arial Narrow` may be missing or resolve differently on Windows Server runner images. Even when missing on one machine, they can still produce identical pixels **only if** every character maps to the same fallback font — verify with CI `golden.py compare --strict` or a fast single-demo frame comparison, not by assumption.
4. **Invisible at `t=0` traps mask later bugs**: animations with `fill_mode=Backwards` and `delay_ms` put elements at `opacity(0.0)` during their delay. `hud --screenshot` renders at `t=0` (all delayed dock items transparent), so `screenshot` can pass exact on CI while storyboard frames after the delay diverge. Always verify storyboard frames after animations complete, not only `t=0` screenshots.
5. **Deterministic collection order and floating point**: never paint from unsorted `Map`/`Set` iteration. Sort keys first (`src` uses `@demos.str_cmp` / `str_less` — core `String` `<` is shortlex, not UTF-8 byte lexicographic). Keep trigonometric/randomness deterministic (`fract(k * 0.618034 + phase)` rather than unseeded random).
6. **Fast CI frame-level verification**: to test whether changed frames match CI without running the full ~25-minute 58-entry golden compare, build and render only that demo on a `windows-latest` runner (`--storyboard` and `--screenshot` into a temp dir), upload the rendered PNGs as a short-retention artifact, download and compare decoded RGB pixels (`PIL` or byte diff) against local `goldens/<demo>/...`. Remove temporary diagnostic workflows afterwards. Note Python `print` in CI wrappers is block-buffered when redirected — use `python -u` or `print(..., flush=True)` so progress timestamps are meaningful.
