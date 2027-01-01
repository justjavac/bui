---
name: bui-performance
description: >-
  Measure, profile and optimize performance of bui apps and the bui framework, or investigate slow frames, startup time, binary size and resource usage. Use when a user asks to benchmark an app, diagnose frame drops or jank, read BUI_PROFILE output, run perf_bench or perf_budget, compare CPU/GPU raster paths, shrink a release executable, choose C kit feature profiles, profile a custom-drawn @kit app, gate no-op redraws, use partial damage/invalidate_rect, or validate damage with BUI_CHECK_DAMAGE.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.1.0"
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
| Startup or idle resource use | Initial model construction, timers, background polling | `@sub.every`, async command scheduling, keepalive `custom_request_frame`, headless/platform measurements |
| Custom-drawn `@kit` app repaints full window on timers or hover | Invalidation gating, partial damage planner, cached offscreen images | `CustomClass.frame/draw`, `reset_damage`, `invalidate_rect`, `draw_clip`, `@kit.image_forget` (`bui-kit-ffi` reference `custom-drawn-apps.md`) |

Never attribute an app slowdown to the framework without first separating app `view`/model or custom `draw` time from `@ui` render/cascade/build/layout/place/paint phases and from per-render kit window overhead.

## 2. Always measure a release build

Debug builds distort layout, paint and C/C++ kit timings. Build the target explicitly with `--target native --release`, then run the produced binary directly with the profiling environment.

```bash
moon build --target native --release <package>
BUI_PROFILE=1 _build/native/release/build/<...>/<binary>
BUI_PROFILE=each _build/native/release/build/<...>/<binary>
```

Any non-unset `BUI_PROFILE` value enables profiling, including `0`; unset it for normal runs. Compare only measurements from the same machine, build mode and scenario. Absolute numbers vary across hardware and CI load, so use them for relative A/B comparisons. Do not combine `BUI_CHECK_DAMAGE=1` with benchmarking: it repaints everything for correctness checking.

- **Clean exit matters**: `kit stats` is printed at normal process exit. Close the window through the app's normal close path; killing the process loses the summary.
- **Idle runs may have no `kit ms:` lines**: native kit prints `kit ms:` per 60-render block. An empty/event-driven window may only render startup/close frames and print `kit stats`, which is healthy, not a profiler failure. Log `renders` and compare states separately: empty idle, active/live work, hover, scroll, modal open/close, resize, cold startup.
- **Do not run an external pixel sampler during primary timings**: screen capture (`BitBlt`/window DC) contends with presentation and can inflate `present` by 2x or more and distort `raster`. Measure timings on clean non-sampler runs; use external observation only as a separate secondary run and disclose its sampling cadence.
- **Beware noisy hosts and cold first frames**: concurrent CPU load can change absolute numbers by large factors, and first frames include glyph/GPU cache warm-up. Prefer same-session interleaved A/B runs of two binaries, repeat rounds, and report load conditions. Do not claim a win from one absolute run.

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
- In native windows, `kit ms: raster` includes the whole window render (`BK_render` plus per-render IME/accessibility sync), not just a `Custom` draw callback. If a small `Custom` draw is fast but `raster` stays high, splitting the scene into more `Custom` nodes may not help. Add a temporary env-gated app stage profiler around update/tasks/draw to separate app work from kit overhead before changing architecture.
- `kit ms:` only prints once per 60-render block; low-render scenarios (idle, single modal open) rely on `kit stats` and render counts rather than block averages.
- A slow first frame is often layout/render cost plus first-use glyph/GPU resources, while recurring spikes during interaction or animation usually point at style patching, per-frame view rebuilds, layout invalidation, or damage churn.
- `BUI_PROFILE=each` prints every instrumented frame and is best for finding intermittent hitches; `BUI_PROFILE=1` prints periodic averages and is better for steady-state comparison.

## 4. Persistent headless benchmark and budget gate

Use the repeatable benchmark when changing `@ui` internals or testing an optimization hypothesis:

```bash
moon build --target native --release dev/src/examples/perf_bench
python -B scripts/perf_budget.py --budget-ms 8.3 --frames 120
python -B scripts/perf_budget.py --budget-ms 8.3 --frames 120 --no-build list layout
```

`perf_budget.py` builds the release benchmark, enables `BUI_PROFILE=1`, runs every requested scenario (`empty`, `list`, `animate`, `layout` by default), and fails with exit code 1 if any scenario's p95 exceeds the budget. Use `--no-build` only after you intentionally built that binary. For a single scenario run the benchmark executable with `--scenario NAME --frames N --budget-ms X`.

## 5. Custom-drawn `@kit` app performance

When the app owns a single `Custom` canvas, apply these rules and read [`bui-kit-ffi/references/custom-drawn-apps.md`](../bui-kit-ffi/references/custom-drawn-apps.md) for implementation details:

1. **Eliminate no-op frames first.** Keepalive timers must not unconditionally call `node.invalidate()` or `custom_request_frame()`. Gate on a dirty flag plus every value `draw` reads; an unchanged paused modal or clock tick should produce zero renders. Kit damage flags are monotonic until the next render consumes them, so skipping an unchanged invalidation does not discard native-input damage.
2. **Then add partial damage.** In `frame`, call `node.reset_damage()` and queue tight changed logical rects with `node.invalidate_rect(rect)`; fall back to full-node invalidate on structural/modal/theme/DPI/size changes. Never re-clear queued damage when the snapshot is unchanged. Cull in `draw` with `raster.draw_clip()`.
3. **Cover painting bleed.** Antialias/shadow/scrollbar edges extend beyond nominal row boxes; a missing 1-pixel column is a real correctness bug. Verify incremental frames against a `full=true` reference byte-for-byte at 1x and HiDPI, assert unchanged ticks emit 0 damaged regions, and stress the real window with `BUI_CHECK_DAMAGE=1` (zero `damage missed` lines).
4. **Bound and invalidate caches.** Text, glyph, icon and software-shadow caches need entry + byte caps, keys covering physical size, fractional scale/subpixel phase, color/theme/weight, `@kit.image_forget` on eviction, and clearing on scale/theme/font/language change or window teardown. Do not cache one-use transient speed/ETA strings as full offscreen rasters; use direct/glyph-run paths instead. Keep one draw path for partial and full frames.
5. **Tray background mode.** Destroying the window and stopping UI loops drops most UI memory and idle CPU while downloads continue; clear UI caches and keyed images on detach, rebuild on restore, and lower background polling when no active work remains. Never free the window inside `on_close`; defer teardown to the supervisor loop.
6. **Respect the measured ceiling.** If an app draw callback is already small and kit window overhead (IME/a11y sync) dominates, document the boundary instead of adding risky multi-canvas complexity that does not move the metric.

## 6. Optimize with an evidence loop

1. Capture a baseline on a release build and save the exact command, scenario, frame count and profiler output.
2. Find the dominant phase or native counter. Do not optimize a phase that is a small fraction of `total`.
3. Make one focused change. Inspect whether it changes general-purpose behavior, public API, or upstream C snapshots; respect `AGENTS.md` layering and never edit `third_party/bui`, generated `*_gen.mbt`, or generator-managed link blocks.
4. Re-run the same measurement. Keep the change only if the target metric improves without hurting other phases or scenarios.
5. Verify correctness: unit tests, headless goldens or expected visual changes, C oracle parity when touching shared behavior, and `BUI_CHECK_DAMAGE=1` runs where applicable.
6. Record the measured before/after numbers and update this skill or `docs/performance.md` only when behavior or measurement guidance changes.

Common app-level wins documented in `docs/performance.md`: memoize static subtrees with stable `Val` values; avoid polling `Session::pixels()` (it copies the full framebuffer); keep async/network work in `@async_window.run_window` rather than blocking UI frames; use CSS hover states instead of pointer `Msg` churn; pass a stable `rev` to static `@ui.canvas` content; advance idle `WindowHost` pumps with zero frames.

## 7. Binary size work

If the goal is executable size, start with the C kit feature profile rather than deleting code. `scripts/build_kit.py --profile default` keeps upstream's default features and omits optional `exr`, `avif`, and `jxl` decoders, which cannot be used unless `--profile full` is built. Confirm whether the app actually needs those formats before switching. Note that the default profile still writes into the directory named `build/kit-full` (kept for link-script compatibility), so the directory name does not mean `--profile full` was used. See `docs/performance.md` sections 1-2 for build-time and size reference numbers and for why `/OPT:REF`/`/OPT:ICF` are already active on Windows release links.

## 8. Verification commands

```bash
moon test --target native <package>                 # app/package tests
python -B scripts/dev.py test                      # repository tests inside bui
python -B scripts/perf_budget.py --budget-ms 8.3 --frames 120
python -B scripts/check_oracle.py                  # when shared C/MoonBit behavior changes
python -B scripts/golden.py compare --strict       # expected visual changes only after deliberate review
```

Use `python -B` everywhere, run one `moon` command at a time against a checkout, and never pipe `moon test` into `tail` (it hides failures). If a profile/measurement is from an external app, state the project and command that produced it instead of quoting reference numbers as if they were measured locally.

For custom-draw changes, also run the app's incremental-vs-full pixel-equivalence tests at 1x and HiDPI, a no-op tick test asserting `ctx.render(..., full=false)` returns 0 damaged regions, and a real-window stress run with `BUI_CHECK_DAMAGE=1` (hover, scroll, modal open/close, resize) that prints zero `bui: damage missed` lines. Performance numbers from a dirty or damage-checking build are not valid timings.

## Pitfalls

| Symptom | Cause and fix |
|---|---|
| Numbers look implausibly slow or inconsistent | Measured a debug build or mixed machines/loads. Rebuild with `moon build --target native --release` and compare on the same machine. |
| Profiling output is absent | `BUI_PROFILE` was unset in the environment or the program was launched through a wrapper that strips it. Set it on the actual process and confirm stderr is visible. Also check whether the app rendered fewer than 60 frames (idle run prints only `kit stats` at clean exit). |
| External sampler shows huge `present`/`raster` or strange FPS | Screen capture/sampler was running during the timing run. Measure clean non-sampler runs first; treat sampler observations as secondary with their cadence disclosed. |
| `kit stats` missing or process killed | `kit stats` flushes at normal exit. Close the window gracefully instead of terminating the process during profiling. |
| `BUI_CHECK_DAMAGE=1` makes every benchmark slower | It is a correctness mode that repaints everything by design. Disable it for timing runs and use it only to validate damaged regions. |
| `frame ms:` is low but the window feels slow | Look at `kit ms: raster/present` lines; the cost may be in native presentation or rasterization. Compare `BUI_GPU=0/1` and `BUI_RASTER_THREADS=1`. |
| Custom `draw` is fast but `kit ms: raster` remains high | Native `raster` includes per-render window IME/accessibility sync outside the draw callback. Add app stage timing and check whether more `Custom` nodes would help; do not assume the draw callback is the whole cost. |
| Idle app still repaints every keepalive/clock tick | Unconditional `invalidate()`/`custom_request_frame()` or a draw snapshot that includes a timer value that does not affect pixels (e.g. relative-time `vis_ms`) with a fallback to full repaint. Gate on exact visible state, ignore pure clock-only changes, and add a regression test asserting 0 damage regions. |
| Hover leaves stale highlight after redraw gating | Snapshot dropped raw `hover_x`/`hover_y` while `draw` still reads them. Include all paint inputs, or gate motion by visible hit/sub-zone and test same-zone movement plus boundaries. |
| Partial damage misses a 1-pixel line at scrollbar/shadow edge | Rectangle did not include antialias/shadow bleed. Extend damage to cover bleed and verify with `BUI_CHECK_DAMAGE=1` and incremental-vs-full byte comparison at 1x/HiDPI. |
| Memory grows or GPU images persist after cache use/tray close | Cache unbounded or evicted/cleared entries never call `@kit.image_forget(key)`. Bound by entries + bytes, use monotonic keys, and clear text/glyph/icon/shadow caches on scale/theme/language changes and window teardown. |
| Tempted to optimize from a single frame | Sample multiple frames; use p95/max and periodic averages across a representative scenario, then reproduce the change under the same conditions. |
| App `pixels()` loop dominates profiling | `Session::pixels()` copies the full framebuffer on every call. Hoist it out of loops and only call it for screenshots or explicit analysis. |
| A benchmark passes but UI behavior or goldens regressed | Budget tests do not prove visual or functional equivalence. Run package tests and golden/C-oracle checks after performance changes. |
| Optimizing when the bottleneck is C kit internals | Do not hand-edit upstream snapshots or generated bindings. Change the wrapper/API layer, or follow `bui-framework` and the repository release gates for upstream-facing work. |
| Binary size still large after switching app code | Check that the linked C libraries were rebuilt with the intended `build_kit.py --profile` and that consumer `cc-link-flags` point at those archives; `build/kit-full` is the default output directory even for `--profile default`, which omits only optional `exr`/`avif`/`jxl` decoders. |
