---
name: bui-performance
description: >-
  Measure, profile and optimize performance of bui apps and the bui framework, or investigate slow frames, startup time, binary size and resource usage. Use when a user asks to benchmark an app, diagnose frame drops or jank, read BUI_PROFILE output, run perf_bench or perf_budget, compare CPU/GPU raster paths, shrink a release executable, or choose C kit feature profiles.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.0.0"
---

# Measuring and optimizing `bui` performance

Measure first, optimize the proven hot path, and verify no functional or visual regression. Detailed reference numbers, tool flags and phase definitions live in [`docs/performance.md`](../../docs/performance.md); do not duplicate that table here.

## 1. Choose the layer before touching code

| Symptom | First place to look | Entry points |
|---|---|---|
| App frames are slow / janky | App view model, `@ui` cache and damage behavior | `BUI_PROFILE=1` release app, `Session` node/paint costs, `docs/performance.md` sections 4-5 |
| Headless pipeline regression | `@ui` layout, style patch, paint | `dev/src/examples/perf_bench`, `scripts/perf_budget.py` |
| Native window presentation slow | C kit raster/present or GPU backend | `kit ms:` / `kit stats:` stderr lines, `BUI_GPU`, `BUI_RASTER_THREADS` |
| Executable too large | C kit profile and linked features | `scripts/build_kit.py --profile default` vs `full`, `docs/performance.md` sections 1-2 |
| Startup or idle resource use | Initial model construction, timers, background polling | `@sub.every`, async command scheduling, headless/platform measurements |

Never attribute an app slowdown to the framework without first separating time spent in app `view`/model code from `@ui` render/cascade/build/layout/place/paint phases.

## 2. Always measure a release build

Debug builds distort layout, paint and C/C++ kit timings. Build the target explicitly with `--target native --release`, then run the produced binary directly with the profiling environment.

```bash
moon build --target native --release <package>
BUI_PROFILE=1 _build/native/release/build/<...>/<binary>
BUI_PROFILE=each _build/native/release/build/<...>/<binary>
```

Any non-unset `BUI_PROFILE` value enables profiling, including `0`; unset it for normal runs. Compare only measurements from the same machine, build mode and scenario. Absolute numbers vary across hardware and CI load, so use them for relative A/B comparisons. Do not combine `BUI_CHECK_DAMAGE=1` with benchmarking: it repaints everything for correctness checking.

For native presentation comparisons, vary one switch at a time:

```bash
BUI_PROFILE=1 BUI_GPU=1 your_app
BUI_PROFILE=1 BUI_GPU=0 your_app
BUI_PROFILE=1 BUI_RASTER_THREADS=1 your_app
```

## 3. Read the right counters

Know which layer owns a number before optimizing it:

- `frame ms:` lines come from the MoonBit `@ui` layer. `total` covers the whole instrumented frame; `render` is root `Val[Html]` evaluation, `cascade` is style resolution, `build` is node construction/transitions, `layout` is the geometry pass, `place` prepares nodes, `paint` rasterizes, and `flush` is window damage bookkeeping.
- `kit ms: raster ... present ...` and `kit stats: ...` are the upstream C kit presentation-side measurements. When these are healthy but `frame ms: total` is high, the bottleneck is above the kit.
- A slow first frame is often layout/render cost, while recurring spikes during interaction or animation usually point at style patching, per-frame view rebuilds, layout invalidation, or damage churn.
- `BUI_PROFILE=each` prints every instrumented frame and is best for finding intermittent hitches; `BUI_PROFILE=1` prints periodic averages and is better for steady-state comparison.

## 4. Persistent headless benchmark and budget gate

Use the repeatable benchmark when changing `@ui` internals or testing an optimization hypothesis:

```bash
moon build --target native --release dev/src/examples/perf_bench
python -B scripts/perf_budget.py --budget-ms 8.3 --frames 120
python -B scripts/perf_budget.py --budget-ms 8.3 --frames 120 --no-build list layout
```

`perf_budget.py` builds the release benchmark, enables `BUI_PROFILE=1`, runs every requested scenario (`empty`, `list`, `animate`, `layout` by default), and fails with exit code 1 if any scenario's p95 exceeds the budget. Use `--no-build` only after you intentionally built that binary. For a single scenario run the benchmark executable with `--scenario NAME --frames N --budget-ms X`.

## 5. Optimize with an evidence loop

1. Capture a baseline on a release build and save the exact command, scenario, frame count and profiler output.
2. Find the dominant phase or native counter. Do not optimize a phase that is a small fraction of `total`.
3. Make one focused change. Inspect whether it changes general-purpose behavior, public API, or upstream C snapshots; respect `AGENTS.md` layering and never edit `third_party/bui`, generated `*_gen.mbt`, or generator-managed link blocks.
4. Re-run the same measurement. Keep the change only if the target metric improves without hurting other phases or scenarios.
5. Verify correctness: unit tests, headless goldens or expected visual changes, C oracle parity when touching shared behavior, and `BUI_CHECK_DAMAGE=1` runs where applicable.
6. Record the measured before/after numbers and update this skill or `docs/performance.md` only when behavior or measurement guidance changes.

Common app-level wins documented in `docs/performance.md`: memoize static subtrees with stable `Val` values; avoid polling `Session::pixels()` (it copies the full framebuffer); keep async/network work in `@async_window.run_window` rather than blocking UI frames; use CSS hover states instead of pointer `Msg` churn; pass a stable `rev` to static `@ui.canvas` content; advance idle `WindowHost` pumps with zero frames.

## 6. Binary size work

If the goal is executable size, start with the C kit feature profile rather than deleting code. `scripts/build_kit.py --profile default` keeps upstream's default features and omits optional `exr`, `avif`, and `jxl` decoders, which cannot be used unless `--profile full` is built. Confirm whether the app actually needs those formats before switching. See `docs/performance.md` sections 1-2 for build-time and size reference numbers and for why `/OPT:REF`/`/OPT:ICF` are already active on Windows release links.

## 7. Verification commands

```bash
moon test --target native <package>                 # app/package tests
python -B scripts/dev.py test                      # repository tests inside bui
python -B scripts/perf_budget.py --budget-ms 8.3 --frames 120
python -B scripts/check_oracle.py                  # when shared C/MoonBit behavior changes
python -B scripts/golden.py compare --strict       # expected visual changes only after deliberate review
```

Use `python -B` everywhere, run one `moon` command at a time against a checkout, and never pipe `moon test` into `tail` (it hides failures). If a profile/measurement is from an external app, state the project and command that produced it instead of quoting reference numbers as if they were measured locally.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| Numbers look implausibly slow or inconsistent | Measured a debug build or mixed machines/loads. Rebuild with `moon build --target native --release` and compare on the same machine. |
| Profiling output is absent | `BUI_PROFILE` was unset in the environment or the program was launched through a wrapper that strips it. Set it on the actual process and confirm stderr is visible. |
| `BUI_CHECK_DAMAGE=1` makes every benchmark slower | It is a correctness mode that repaints everything by design. Disable it for timing runs and use it only to validate damaged regions. |
| `frame ms:` is low but the window feels slow | Look at `kit ms: raster/present` lines; the cost may be in native presentation or rasterization. Compare `BUI_GPU=0/1` and `BUI_RASTER_THREADS=1`. |
| Tempted to optimize from a single frame | Sample multiple frames; use p95/max and periodic averages across a representative scenario, then reproduce the change under the same conditions. |
| App `pixels()` loop dominates profiling | `Session::pixels()` copies the full framebuffer on every call. Hoist it out of loops and only call it for screenshots or explicit analysis. |
| A benchmark passes but UI behavior or goldens regressed | Budget tests do not prove visual or functional equivalence. Run package tests and golden/C-oracle checks after performance changes. |
| Optimizing when the bottleneck is C kit internals | Do not hand-edit upstream snapshots or generated bindings. Change the wrapper/API layer, or follow `bui-framework` and the repository release gates for upstream-facing work. |
| Binary size still large after switching app code | Check that the linked C libraries were rebuilt with the intended `build_kit.py --profile` and that consumer `cc-link-flags` point at those archives; the default profile omits only optional `exr`/`avif`/`jxl` decoders. |
