# Golden reference frames

Static PNG frames used for visual regression of demos and examples. This repository has
**no Rust** and never runs the upstream Rust demos here: the baseline is
**self-approved** (captured from this repository's own deterministic renderer
on the pinned kit/software raster) and indexed by [`manifest.json`](manifest.json).

## Current baseline coverage

The manifest registers **58 entries** — all **29 packages** (`rabbit_counter`,
`rabbit_counter_styled`, and the 27 ported demos: `shaders`, the 10 Wave 1 demos,
8 Wave 2 demos and 8 Wave 3 `bui_*` Blender-suite apps) × **2 modes**
(`screenshot` and `storyboard`) — **719 PNG files** in total (29 initial screenshots
plus 690 storyboard frames). All entries pass `compare --strict` (P0, exact pixels).
For measured cross-engine similarity against actual upstream Rust demo renders
(generated outside this repository in an isolated temporary directory), see
[../docs/upstream-demo-alignment.md](../docs/upstream-demo-alignment.md).

Sizes and storyboard frame counts are recorded per entry in `manifest.json`
(`python scripts/golden.py list` prints them). Time bases in time-dependent apps are
pinned for cross-day, cross-machine reproducibility (`bui_timer` fixed base epoch
`1795683520.0`, `bui_calendar` fixed date `2026-06-15`, `bui_files` in-memory virtual
FS with fixed mtimes); see [../docs/demos-parity.md](../docs/demos-parity.md) for every app's details.

## Manifest

Each entry records one `(demo, mode)` pair:

| field | meaning |
|---|---|
| `demo` | executable / package name (`rabbit_counter`, ...) |
| `package` | source package path (`src/examples/rabbit_counter`) |
| `mode` | `screenshot` (`--screenshot FILE`) or `storyboard` (`--storyboard DIR`) |
| `size` | `[w, h]` passed as `--size WxH` |
| `frames` | `name` (file inside the output), `file` (path under `goldens/`), `width`, `height`, `sha256` |

Frames live at `goldens/<demo>/screenshot.png` for screenshots and
`goldens/<demo>/storyboard/<frame>.png` for storyboards.

## Commands

```bash
python scripts/golden.py list
python scripts/golden.py compare [--demo NAME] [--mode screenshot|storyboard] [--strict] [--release] [--no-build]
python scripts/golden.py storyboard-compare ACTUAL_DIR GOLDEN_DIR
python scripts/golden.py self-test

`self-test` checks the P0/P1/P2 classification rules and PNG codec on synthetic
fixtures, plus baseline consistency: every manifest frame's `sha256` and PNG IHDR
dimensions match the file on disk, the set of `goldens/**/*.png` files equals the
set referenced by `manifest.json` (no orphan or unlisted PNGs), and the 29-row
table in `docs/demos-parity.md` (`## 2. Golden`) matches `manifest.json` package,
size, and screenshot/storyboard frame counts.

# Update the baseline for one demo (manual; review the PNG diff in the PR):
python scripts/golden.py capture --demo NAME --package src/demos/NAME --mode both --size WxH   # for example packages under src/examples, use src/examples/NAME instead
```

`compare` builds each referenced package (`moon build --target native <package>`)
unless `--no-build` is given, runs it in a temporary directory with `--size` and
`--screenshot` / `--storyboard`, checks that the frame name set matches exactly,
and compares decoded pixels:

| class | rule | meaning |
|---|---|---|
| **P0** | pixels identical | pass (default expectation) |
| **P1** | max channel diff ≤ 8/255, changed pixels ≤ 0.1%, grayscale SSIM ≥ 0.995 | pass unless `--strict` |
| **P2** | anything worse | fail; diff frames under `_analysis/golden_diff/` |

`storyboard-compare` checks two directories of PNG frames with the same rules
(used for internal parity checks and for reviewing externally produced storyboards).

## Refresh / determinism rules

- Refresh is a manual step: re-run `capture`, inspect the old vs new PNGs, and
  commit both PNGs and `manifest.json` together.
- Because `compare` re-runs each binary in a fresh process and requires P0 under
  `--strict`, a green strict run also proves that two independent processes produce
  byte-identical pixels. Storyboards run on the virtual clock (`Story::tick`),
  never on wall-clock time, so slow software-raster runs stay deterministic.
- Time-based animations/labels that depend on wall-clock inputs must be pinned to a
  fixed epoch/date constant plus `@demos.now()` (virtual seconds), and native text
  inputs' wall-clock caret blink must not appear in captured storyboard frames
  (native Blender-look text widgets draw a solid caret; HTML-look inputs can blur
  focus before shooting as upstream `focus_root` does).
- `--frames` stills (the 10 demos with `frames` callbacks in `run_app`) are not part
  of `manifest.json` (`manifest.json` indexes `screenshot` and `storyboard` only);
  they are exercised and verified separately (see [../docs/demos-parity.md](../docs/demos-parity.md)).
- `_analysis/` (scratch, diff output) is not part of the deliverable.
