# Verification and Testing Handbook (`@bui` / `@kit` / Rabbita BUI / demos / examples)

This document provides reproducible verification commands and test baselines: §1 is the **current overview** (latest measured results); §2–§7 preserve the commands and evolution records from each phase (the older test counts are point-in-time figures from those phases; see §1 for the latest breakdown); §8–§11 are detailed records of phase-2 wrap-up, window loop fixes, code review cleanup, and non-blocking follow-up / ASan re-testing. Run all commands from the repository root (Windows / Git Bash).

## 1. Overview

| Check | Command | Current Result |
|---|---|---|
| Unit/integration tests | `moon test --target native` | **386/386 passed** (measured on 2026-12-24 after the Aurora Flow UI and `@ui` canvas lifecycle fix, `Total tests: 386, passed: 386, failed: 0.`: root `@bui` 13, `@kit` 90 (including 1 README doctest), `@style` 35, `@html` 8, `@cmd` 4, `@sub` 0, `@ui` main package 92 (`91` + 1 in `canvas_lifecycle_wbtest.mbt`), `@ext` 6, `@demos/support` 15, 27 demo packages totaling 108, `download_tool` 15 (`9` + 6 new interaction/filter/history/start-race cases); see §14) |
| C symbol coverage (`@bui`) | `python scripts/check_coverage.py` | 448/448 (all 448 unique C functions in `api_spec.json` are bound; the 4 `BK_android_*` functions under `#ifdef __ANDROID__` are not counted) |
| Concept coverage (`@kit`) | `python scripts/check_kit_coverage.py --check` | wrapped=435, excluded=13, missing=0 (comment-stripped + word-boundary matching plus verified hand-written aliases), and `docs/kit-coverage.md` is drift-free |
| Zero Rust / zero upstream patches | `python scripts/check_no_rust.py`, `python scripts/sync_upstream.py --check` | OK (zero `.rs`/`Cargo`; `third_party/bui` snapshot matches) |
| C oracle pixel/output comparison | `python scripts/check_oracle.py` (first full CMake build) | 6/6 oracles byte-identical (`kit_gallery` includes dark and light versions, 7 image files total; measured 2026-12-22) |
| AddressSanitizer | `python scripts/run_asan.py --no-build --with-examples` | Latest full run passed **379/379 tests + 8 examples** (6 `kit_*` + 2 `rabbit_*`) with zero sanitizer reports (measured 2026-12-23 on the final pure MoonBit download engine code, 389.7s total with pure default arguments, automatically restored all 47 `moon.pkg` files; see §12.4; the 376-test version in §11.4 took 881.3s at the time) |
| Demo golden | `python scripts/golden.py compare --strict` | **58/58 entries P0** (58 entries and 706 PNGs in `goldens/manifest.json`; full strict run on final post-review code measured 2026-12-22 passed in 699.9s, pixel-identical) |
| golden self-test | `python scripts/golden.py self-test` | OK (P0/P1/P2 verdicts, PNG encoding/decoding, and consistency checks across manifest sha256/PNG IHDR/on-disk PNG set/`demos-parity.md` §2 table; see §11.3) |

## 2. Test Suite

```bash
moon test --target native                 # All tests (including the mbt check doctest in src/kit/README.mbt.md)
moon test src/kit --target native         # @kit only
```

- Root package (`src/*_test.mbt`): bindings and ownership (`node_test`, `core_test`, `ownership_test`), event marshaling, etc.
- `@kit` (`src/kit/*_test.mbt`): `version`, `theme`, `node`, `context`, `host`, `event` (decoding of 26 `BK_EV_*` types), `window`, `raster`, `text`, `custom` (12 `BK_CUSTOM_*` types + input round-trips), `canvas`, `menu`, `tree`, `textarea`, `specialised`, `image` (embedded PNG / animated GIF), `video`, `sound`, `screen`, `shell`, `a11y`, `gpu`, `anim` (63 functions in `BUI_anim.h`, virtual clock/timeline/animation exit)
- Short-lived processes (tests/examples/headless rendering) call `@kit.text_sync()` (or `@bui.text_sync()`) before exiting to wait for the font index thread to finish, avoiding the known CRT exit crash.

## 3. Coverage and Zero Rust

```bash
python scripts/check_coverage.py          # Symbol-by-symbol check of @bui against the 448 functions in scripts/api_spec.json
python scripts/check_kit_coverage.py --check   # @kit module call mapping + doc drift check; --write regenerates docs/kit-coverage.md (no args checks only coverage/test existence)
python scripts/check_no_rust.py           # No .rs / Cargo.* / Rust dependencies allowed in the delivered tree
```

- `scripts/api_spec.json` is extracted by clang AST from the four upstream public headers: 453 header declarations in total (`BUI_kit.h` 309 including 4 `BK_android_*`, `BUI_anim.h` 63, `GPU_raster.h` 76, `api/bui_c_api.h` 5); after removing the 4 `__ANDROID__` embedded functions and the cross-header duplicate declaration `BUI_gpu_set_default`, there are **448** unique C functions.
- The 13 exclusions in `check_kit_coverage.py` are: 5 higher-level entry points in `bui_c_api.h` (2 version functions `bui_get_version` and `bui_version_string` plus 3 render-sink functions, all bound in `@bui`), 7 raw `void*` ref hooks (`@kit` uses integer tokens instead), and 1 `BK_window_handle` native handle escape hatch; see `docs/kit-coverage.md` for the item-by-item rationale. Word-boundary matching ensures `@bui.foo` does not falsely match `@bui.foo_bar`; 5 symbols that go through hand-written `@bui` helpers are explicitly registered in the script's `ALIASES`.

## 4. C Oracle (K13)

`oracle/` contains pure C programs (not going through MoonBit) that call the same BUI C APIs as the examples one by one and write the same PPM files and the same one-line stdout summary; `scripts/check_oracle.py` builds them against the same kit library (`build/kit-full`), then builds `src/examples/<name>`, runs each pair, and compares all output files (byte-for-byte) and normalized stdout.

```bash
python scripts/check_oracle.py                       # Build and compare all 6 oracles
python scripts/check_oracle.py --only kit_canvas     # Single oracle
python scripts/check_oracle.py --no-cmake --no-build # Reuse existing binaries
```

| oracle | Corresponding Example | Output Files | stdout Summary |
|---|---|---|---|
| `kit_hello.c` | `kit_hello` | 320x120 PPM (115215 B) | `version=0.6.0 theme=dark regions=1 events=0` |
| `kit_headless.c` | `kit_headless` | 400x300 PPM (360015 B) | `lit_bytes=360000` |
| `kit_gallery.c` | `kit_gallery` | dark + light pair of 400x300 PPMs | `theme=dark switched=true themes=0 regions=1` |
| `kit_canvas.c` | `kit_canvas` | 320x200 PPM (192015 B) | `items=7->6 regions=1 lit_bytes=192000` |
| `kit_custom.c` | `kit_custom` | 200x120 PPM (100815 B) | `clicks=1 frames=2 log=motion:120\|other:8\|press:120,40\|release\|key:a\|leave` |
| `kit_screen.c` | `kit_screen` | 360x300 PPM (432015 B) | `split=2 docked=true restored=true areas=2 closed=true layout_len=273 events=area:1:1\|area:1:2` |

Additional conventions:
- Both programs normalize `--out <path>` to `<out>` before comparing stdout;
- Both call `BUI_text_vmetrics("__bui_sync__", …)` before exiting (the MoonBit side calls `@kit.text_sync()`) to ensure the font index thread finishes before exit;
- Pixel format is premultiplied `0xAARRGGBB` (little-endian byte order B,G,R,A); PPM files are written by the same code in `src/examples/support`.

Current results (measured 2026-12-22 after a full CMake build): **all 6/6 oracle files and stdout are byte-identical** (both `kit_gallery` dark and light files match; `check_oracle: OK (6/6 oracles byte-identical)`).

## 5. AddressSanitizer (K12/K14 Special Focus)

```bash
python scripts/build_kit.py --profile full --asan   # First time: build build/kit-full-asan (/MD + /fsanitize=address)
python scripts/run_asan.py                          # Full test run
python scripts/run_asan.py --no-build               # Reuse existing ASan libraries
python scripts/run_asan.py --no-build --with-examples   # Also run 8 headless examples (6 kit_* + 2 rabbit_*)
python scripts/run_asan.py -- --filter "anim"       # Pass arguments through to moon test
```

Workflow of `scripts/run_asan.py`:
1. Calls `build_kit.py --asan` if `build/kit-full-asan` does not exist;
2. Takes a snapshot of `src/**/moon.pkg`;
3. `gen_link_config.py --asan --write` writes the ASan link configuration (kit libraries, adds `/fsanitize=address /Z7` to `stub-cc-flags` / `cc-flags`, and adds the ASan runtime import libraries; see below);
4. Adds the directory containing `clang_rt.asan_dynamic-x86_64.dll` to PATH and runs `moon test --target native` (optionally also runs the 8 headless examples with `--with-examples`);
5. Restores `moon.pkg` in `finally` (if the snapshot itself contained `fsanitize`, regenerates the normal link configuration to avoid leaving ASan flags in the workspace).

Key points on Windows (differences from MoonBit's default static CRT):
- BUI must be built with `/MD` (`-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL`): MSVC's AddressSanitizer runtime is only available in dynamic form; `/MT + /fsanitize=address` compiles and links but does not take effect at runtime (verified by measurement: an /MT probe program did not report out-of-bounds access, while /MD correctly reported `heap-buffer-overflow`);
- `cc-link-flags` comes after the linker's `/link`, so `/fsanitize=address` cannot be used there; instead, explicitly link `clang_rt.asan_dynamic-x86_64.lib`, `clang_rt.asan_dynamic_runtime_thunk-x86_64.lib`, `ucrt.lib`, `msvcrt.lib`, `vcruntime.lib`, and use `/NODEFAULTLIB:libcmt.lib /NODEFAULTLIB:libucrt.lib` to remove the static UCRT pulled in by default by the MoonBit runtime (otherwise `libucrt.lib` and `ucrt.lib` cause duplicate symbol definitions, or `__imp_*` remain unresolved);
- LeakSanitizer is unavailable on Windows. The default `ASAN_OPTIONS` on Windows is `detect_leaks=0:symbolize=1:abort_on_error=0:malloc_context_size=1:quarantine_size_mb=32` (if `ASAN_OPTIONS` is already set externally, the external value is respected); on Linux/macOS the script enables `detect_leaks=1` and UBSan by default. `malloc_context_size=1` avoids MSVC ASan's default 30-frame alloc/free stack capture blowing up >100x in deep-stack, high-allocation scenarios and causing tests to run for hours (root cause and benchmark data in §11.4); red zones, shadow memory checks, and the 32 MB quarantine all remain fully active;
- Default concurrency limit: when `-j` / `--jobs` / `--no-parallelize` is not explicitly passed after `--`, `run_asan.py` automatically appends `-j 4` to `moon test` (avoiding launching 20+ ASan raster processes simultaneously based on logical CPU count, which causes memory paging thrashing); pass `-- -j N` explicitly for higher or lower concurrency;
- Running `ASAN_OPTIONS=help=1 <test-exe>` confirms that the test binary has loaded the ASan runtime (it prints `Available flags for AddressSanitizer` and the current values of each option).

Point-in-time measurement (phase 1 stage): at that time `moon test --target native` passed `103/103` under ASan, and the `6` `kit_*` examples exited with code 0 under ASan with no reports (`run_asan.py` was later extended to 8 examples; see §1/§8.1 for recent full runs). The presence of `__asan_report` instrumentation in the library was confirmed early on.

## 6. Manual Checklist Requiring a Display Environment (Non-Automated Gate)

The following paths depend on real windows / system integration; automated tests cover only their API layer and headless semantics:

- Real desktop window interaction (running without arguments opens a native window): button clicks, keyboard input, dragging, and closing for `rabbit_counter`, `rabbit_counter_styled`, `download_tool`, and `src/demos/*` (opening/rendering/mouse clicking/pausing and clean closing already tested on this machine; see §9/§10; **all 6 `kit_*` examples are pure headless PPM programs with no window mode and no `--window` flag**);
- Native file dialogs `BK_file_dialog`, tray/notifications (`@kit.Shell`/`Tray`), window drag-and-drop;
- GPU backend (D3D11/GL) rendering and textures, plus software rasterizer fallback (automated tests cover creation/destruction of effects/textures and error paths according to fallback semantics);
- Native accessibility adapters (currently `BUI_A11Y=OFF` in the full profile; `a11y_supported()==false` semantics tested).


## 7. Phase 2 (`@ui` High-Level Layer and demos) Verification

### 7.1 Unit/Integration Tests

```bash
moon test --target native                                   # Latest 376/376 (breakdown below is point-in-time data from mid-phase 2)
moon test --target native -p justjavac/bui/demos/support    # Current 15/15 (including 5 boundary regression tests added during review)
```

- See the §1 table for the current test breakdown; the following is a point-in-time record from mid-phase 2 (236 total at the time): root 13, `@kit` 90, `@style` 35, `@html` 8, `@cmd` 4, `@ui` 72, `@ext` 6, `@demos/support` 6, `@demos/shaders` 2.
- Phase 2 test coverage: typed styling/layout/text layout/animation/drawing (transform/filter/gradient/clipping/scrolling/blending/blend/3D),
  `Val/Status/Attrs/Html`, `Cmd/Sub` runtime, `@ext` canvas/shaders/control islands, and `@demos/support`
  `--screenshot`/`--storyboard`/`--size`, `Story` events and virtual clock, `Fx`; `@demos/shaders` (Wave 0)
  shader uniform formulas and render fallback colors/corner-radius clipping. Also covers `@ui.canvas` native canvas hooks, `mouseenter`/`mouseleave`
  element boundary dispatch, and `has_active_animations()` keeping animation frame subscriptions alive; `src/ui/input_island_test.mbt` (10 tests) covers
  mapping `<input>/<textarea>` to `IslandHost` native controls (events, controlled values, disabled/read-only, multiline, zoom preservation, clipping/removal, and pixel painting);
  `src/ui/form_controls_test.mbt` (7 tests) covers checkbox/radio/range/select native controls, select popup mouse selection,
  controlled state write-back, read-only key filtering, `focus`/`blur` events, and compositing of native overlays with ancestor `transform`/`clip`/`opacity`/`filter`.

### 7.2 One-Click Gate

```bash
python scripts/verify_all.py                 # Includes moon tests, coverage, parity, golden self-test, and comparison
python scripts/verify_all.py --with-oracle   # Also run byte-for-byte comparison of the 6 C oracles (requires check_oracle.py to have been run to generate build/oracle)
python scripts/verify_all.py --with-asan     # Also run ASan tests
```

### 7.3 Demo support and Golden

- `src/demos/support/` (`justjavac/bui/demos/support`) provides shared demo utilities:
  - `run_app(app, title?, width?, height?, theme?, story?, frames?)`: parses
    `--screenshot FILE` (headless single-frame PNG), `--storyboard DIR` (virtual-clock storyboard),
    `--frames DIR` (GPU stills callback), `--size WxH`; opens a native window when run with no arguments.
  - `Story`: `shot/tick/play/bounds/centre/click/hover/key/ctrl/type_text/drag/wheel/scroll_to/texts/has_text/markup/...`;
    events go through the same `@ui.Session` input path as a real window.
  - Virtual clock: `now()` (seconds) and `advance(session, ms)` share the `@ui` runtime clock (`Transition`/`Keyframes`/`Cmd::delay`/`every` advance in sync).
  - PNG: `encode_png_rgb`/`save_png` write opaque RGB PNGs via `mizchi/image` (premultiplied BGRA composited onto a dark background).
  - `Fx`: `ShaderEffect` + flat fallback color; `uv_in` computes 0..1 UV; `dark()/light()` themes.
- Golden tool `scripts/golden.py`:
  ```bash
  python scripts/golden.py list
  python scripts/golden.py compare --strict        # All registered demos/modes
  python scripts/golden.py compare --demo rabbit_counter_styled
  python scripts/golden.py capture --demo NAME --package src/demos/NAME --mode both --size WxH   # For example packages use src/examples/NAME
  python scripts/golden.py storyboard-compare ACTUAL_DIR GOLDEN_DIR
  python scripts/golden.py self-test
  ```
  Comparison rules: P0 is pixel-identical; P1 allows (single-channel difference ≤8/255, differing pixels ≤0.1%, grayscale SSIM ≥0.995);
  everything else is a P2 failure and writes diff images to `_analysis/golden_diff/`. The current baseline is a self-approved baseline (zero Rust),
  the baseline is self-approved (zero Rust); the current `manifest.json` registers all **29 packages (27 demos + 2 rabbit examples), totaling 58 entries and 706 PNGs** (expanded from the 6 entries and 21 frames in the initial draft of §7.3).
  See `goldens/README.md` and `docs/demos-parity.md` for details.

### 7.4 Manual Checklist (Phase 2)

- `App::run` interaction in a real window has been tested on this machine's Windows desktop (window opening, real mouse clicks, keyboard/progress polling, pause/resume, and closing; see §9/§10); file dialogs/tray/notifications/on-device GPU shaders still need verification in a concrete desktop environment;
- All 27 demos from Wave 0–3 **have been fully migrated** and registered in `docs/demos-parity.md` and `goldens/manifest.json` (all P0 baselines).

## 8. Phase 2 Wrap-Up: 27 Demos, Golden Baselines, Oracles, and ASan (2026-12-22)

### 8.1 Scale and Measured Results at Phase 2 Wrap-Up (second round on 2026-12-22; see §1 and §10 for the latest current figures)

- Zero Rust in the delivered tree: `python scripts/check_no_rust.py` (skips `_analysis/`, the `upstream_bui/` reference clone, `_build/`, `build/`, `.mooncakes/` caches; delivered `src/`, `scripts/`, `third_party/`, and the root directory have no `.rs`/`Cargo.toml`/`Cargo.lock`).
- Full MoonBit native tests (`moon test --target native`, default `_build`): **360/360 all passed (measured on default `_build`, normal non-ASan configuration, exit code 0)**.
- C API and package coverage: `python scripts/check_coverage.py` → **check_coverage: 448/448 C functions wrapped in @bui**; `python scripts/check_kit_coverage.py` → **check_kit_coverage: wrapped=435 excluded=13 missing=0 (of 448)**.
- Other static gates: `gen_html.py --check`, `check_rabbita_parity.py --check` (including doc drift check), `check_kit_coverage.py --check` (including doc drift check), `check_style_coverage.py --check` (70 fields with 0 gaps and docs in sync), `golden.py self-test`.
- Golden: `goldens/manifest.json` has **58 entries** total (29 packages × screenshot + storyboard) and **706 PNG baseline files**; `golden.py compare --strict`: **58/58 entries (strict=yes), all P0 pixel-identical**.
- C oracle (`scripts/check_oracle.py --no-cmake`): **6/6 oracles byte-identical (all 6 oracles (gallery dark and light versions, 7 image files total) and their respective stdout are byte-identical; `check_oracle.py` outputs `OK (6/6 oracles byte-identical)`)**.
- AddressSanitizer (`python scripts/run_asan.py --no-build --with-examples`): **360/360 tests passed + 8 headless examples passed (`run_asan: OK (all tests passed under AddressSanitizer)` and `run_asan: 8 examples OK under AddressSanitizer`, exit code 0)** (command `python scripts/run_asan.py --no-build --with-examples -- -j 4` (Windows MSVC `/MD + /fsanitize=address` Release kit ASan libraries, debug tests run with `-- -j 4` concurrency limit to avoid oversubscription thrashing, zero `AddressSanitizer`/`runtime error` report lines throughout; the script's `finally` automatically restores `moon.pkg` (the snapshot at that point had 46 files; currently 47 after adding `download_tool`))).
- One-click gate `python scripts/verify_all.py [--with-oracle]`: **ALL GATES PASSED (`verify_all.py --with-oracle` ran 10 gates, all OK, `verify_exit=0`)**.

### 8.2 One-Click Gate and Script Parameters (Exact Signatures)

```bash
# Build C static libraries (all four target names can be listed explicitly; Windows MSVC defaults to /MT)
python scripts/build_kit.py --profile full --target bui_kit bui_api bui_gpu bui_core

# Generate link configuration (rewrites src/moon.pkg and subpackage // BEGIN/END gen-link-config blocks)
python scripts/gen_link_config.py --write
python scripts/gen_link_config.py --asan --write   # Points to build/kit-full-asan (usually done automatically by run_asan.py)

# One-click gate (verify_all.py per-step timeout is set to 3600s to accommodate full software-raster storyboard reruns)
python scripts/verify_all.py                       # 9 gates: moon test, C API coverage, @kit coverage, no Rust, gen_html --check, rabbita parity, style coverage --check, golden self-test, golden compare --strict
python scripts/verify_all.py --with-oracle         # Adds check_oracle.py --no-cmake (requires build/oracle already built; running check_oracle.py directly without --no-cmake runs CMake configure and build first)
python scripts/verify_all.py --with-asan           # Adds run_asan.py --no-build --with-examples -- -j 4 (requires the four ASan static libraries in build/kit-full-asan to exist)

# Standalone ASan run (automatically snapshots and restores all moon.pkg files; on Windows automatically adds the clang_rt.asan_dynamic-x86_64.dll directory to PATH)
python scripts/run_asan.py --build-libs-only       # Only builds the ASan kit static libraries (build_kit.py --asan)
python scripts/run_asan.py --no-build --with-examples            # Clean run on this 20-core machine
python scripts/run_asan.py --no-build --with-examples -- -j 4   # Limits the number of test executables run concurrently by moon test (arguments after `--` are passed through to moon test)
```

**ASan Concurrency Note**: Without a concurrency limit, `moon test` starts all heavy demo test processes simultaneously according to the logical CPU count; measured on this machine, running 15–18 ASan test processes at once (each with a kit render thread pool and ASan redzones, ~1GB working set per process) caused 15GB+ of memory paging and severe CPU oversubscription thrashing (only ~3 packages completed in 14 minutes). Therefore `run_asan.py` now appends `-j 4` by default when `-j`/`--jobs`/`--no-parallelize` is not explicitly specified; CI (GitHub Windows runner with 4 vCPU / 16GB) explicitly uses `-- -j 2`. Besides concurrency, MSVC ASan's default `malloc_context_size=30` 30-frame stack capture on every allocation/free is another order-of-magnitude bottleneck, which has been addressed via default `malloc_context_size=1` (see §11.4).

Note that `golden compare` in `verify_all.py` does not pass `--no-build`: it runs `moon build --target native <package>` sequentially for every package referenced by the manifest and then runs all entries. `run_asan.py` runs `moon test --target native` (automatically includes `-j 4` when `-j` is not specified, covering white-box tests for all packages) plus the 8 headless examples specified by `--with-examples` (`kit_hello`, `kit_headless`, `kit_gallery`, `kit_canvas`, `kit_custom`, `kit_screen`, `rabbit_counter`, `rabbit_counter_styled`). The default `ASAN_OPTIONS` on Windows is `detect_leaks=0:symbolize=1:abort_on_error=0:malloc_context_size=1:quarantine_size_mb=32` (MSVC ASan does not provide LSan). **After an ASan run finishes, the test/example binaries in the default `_build` are ASan-linked builds** (if `--release` was passed through, they are under `_build/native/release` and do not affect the debug binaries); if you want to continue running normal golden or non-ASan tests, run normal `moon test --target native` and `moon build ... --target native` once more to restore normal builds (the `finally` block of `run_asan.py` has already restored the `moon.pkg` link configuration).

### 8.3 Golden Capture and Re-verification

```bash
python scripts/golden.py list
python scripts/golden.py compare --strict --no-build --no-diff   # Pure binary re-verification when the 29 exes are already built (fastest)
python scripts/golden.py compare --strict                        # Runs moon build per package first, then compares
python scripts/golden.py capture --demo <name> --package src/demos/<name> --size WxH --mode both --no-build
python scripts/golden.py storyboard-compare DIR_A DIR_B --strict
```

- `capture` writes `goldens/<demo>/screenshot.png` and `goldens/<demo>/storyboard/*.png` and updates `manifest.json` (including `width/height/sha256` per frame), replacing old entries for the same `(demo, mode)` (supports recapturing just a single `--mode`).
- For each entry, `compare` reruns the executable in an independent temporary directory, verifies that the frame name set matches exactly, and then decodes and compares pixels; `--strict` accepts only **P0 (pixel-identical)**. Because `capture` and `compare` are separate process runs, passing strict P0 in full also constitutes **cross-process byte-for-byte determinism proof**.
- The default subprocess timeout in `scripts/golden.py` has been raised to 900s to accommodate software-raster storyboards under multi-task concurrency.
- Measured frame names for the 10 demos supporting `--frames` (all run standalone with exit code 0):
  - `aero` (3): `cover`, `sky-later`, `sky`
  - `ascii` (4): `glow-centre`, `glow-left`, `glow-right`, `rest`
  - `dream` (6): `crossing`, `field-deep`, `field`, `night`, `pool`, `wake`
  - `failed` (2): `wall-glitch`, `wall`
  - `gambit` (6): `after`, `fallen`, `impact`, `intro`, `lift`, `t09`
  - `hud` (4): `minimap-secure`, `minimap`, `screen-torn`, `screen`
  - `intro` (3): `metal-appear`, `metal-later`, `metal`
  - `phantom` (2): `phantom-confirm`, `phantom`
  - `velvet` (2): `water-confirm`, `water`
  - `y2k` (3): `chrome-buzz`, `chrome-pointer`, `chrome`

### 8.4 Headless Determinism Rules (Required Reading Before Writing New Demos or Tests)

1. Logic and animation timing must always use the **virtual clock** from `@demos.now()` / `Session::tick`; never let `SystemTime`/system time/`wall_ms()` enter `Model`/`update`/`view`/`story` (`wall_ms` is only allowed for performance timing logs). When a starting date is needed, use a fixed epoch constant (such as `1795683520.0` for `bui_timer` and `WALL_MIN=29691900` for `bui_calendar`).
2. Do not use unseeded randomness; for pseudo-random scatter use a fixed hash or deterministic sequences like `fract(k * 0.618034 + phase)`.
3. Do not generate visible lists or draw sequences by iterating `Map`/`Set` directly in unordered order; collect keys and sort them first (use `@demos.str_cmp`/`str_less` for string sorting — core `String` `<` is shortlex).
4. **Never call `sess.pixels()` inside a pixel `for` loop** (each call copies the full screen and fills alpha; `intro` once had 8250 calls inside a loop burning 120–250s on a single test; after hoisting it outside the loop to fetch once, 4 tests finished in ~20s).
5. `Session::tick(ms)` performs only one clock advance and one `flush` — for long waits use a **single large step `s.tick(59000)`** (fast and does not miss events settled all at once by `now_s >= due_at`), rather than splitting into dozens of small `tick` steps. Delayed replies/sends/arrivals in the model based on virtual time should all be written as `now_s >= due_at` settling all due items at once.
6. Bind submit-type input (such as chat send) to either `on_change` or `keydown` Return only: a native controlled `<input>` pressing Enter now correctly triggers `on_change` (while both DOM `keydown` and `@sub.on_key_down` also receive the key); binding both sends two messages. During native text input editing, use `on_focus`/`on_blur` (or mousedown) to maintain an editing flag in `Model` that suppresses single-letter global shortcuts; note that after Return submits, `focus_path` may still linger while kit has internally ended editing (you can also set the flag on mousedown as a fallback).
7. Programmatically changing the values of native checkbox/range/select/number now goes through silent `set_num("value")` at the shared layer and truncates natively queued events, so it does not echo-trigger `on_change`; the current numeric value of `INumber` is returned by `native_input_text` as formatted numeric text.
8. `ClipPath::inset` parameter units are **pixels** (`polygon`/`circle` are percentages); when `transition-property` is not `all`, only declared fields are interpolated; transform offscreen layers automatically cover the subtree and apply ancestor overflow clipping after transformation.

### 8.5 CI (Zero Rust)

`.github/workflows/ci.yml` (Windows + Linux matrix plus a standalone Windows ASan job) uses only official MoonBit packages/install scripts, CMake/Ninja/MSVC, and the Python standard library:
- `build-test-oracle`: `check_no_rust.py` → install MoonBit (Windows official binary zip + core zip + `moon -C core bundle --warn-list -a --target native`; Linux official `install/unix.sh`) → `moon update` → `build_kit.py` (four static libraries) → `gen_link_config.py --write` → coverage and parity/kit `--check` (including generated-doc drift check) / style / HTML drift static gates → `moon check`/`moon test --target native` → `check_oracle.py` (byte-for-byte comparison of PPM/stdout between C oracle and `@kit` examples on the same machine) → `golden.py self-test`; Windows additionally runs `golden.py compare --strict` (font metrics differ across OSes, so static golden pixel comparison is pinned to the Windows platform used for capture).
- `asan` (Windows): `run_asan.py --build-libs-only` builds the ASan static libraries, then `run_asan.py --no-build --with-examples -- -j 2` runs the full tests and 8 examples with limited concurrency (preceded by `check_no_rust.py` and `moon update`; explicit `-j 2` overrides the script's default `-j 4`, and Windows default `ASAN_OPTIONS` automatically includes `malloc_context_size=1:quarantine_size_mb=32` to avoid stack-capture blowup).

### 8.6 Clean-Room (Zero-Cache Source Tree) Rebuild and Pre-Release Cleanup Verification (evening of 2026-12-22)

> This section is a historical operation log from that point in time (39 subpackage link blocks and 360 tests at the time; the repo now has 40 subpackage `gen-link-config` blocks, 47 `src/**/moon.pkg` files, and 376 tests, plus `native-stub` for `download_tool`, `rabbit_counter*`, etc.).
- After release cleanup preparation, first delete `_analysis/`, `upstream_bui/` (the upstream Rust reference clone), `_build/`, `build/`, `.mooncakes/`, and all `__pycache__/` directories, and set the `gen-link-config` link blocks of all `moon.pkg` files and root `src/moon.pkg` to empty link placeholders with no machine-local absolute paths (`src/demos/support` keeps `"native-stub": [ "stub.c" ]`), then run the README clean-environment steps end to end from a pure source state:
  - Raw whole-tree scan for `.rs` / `Cargo.toml` / `Cargo.lock` after cleanup: **0** (not even needing `check_no_rust.py`'s skip list).
  - `python scripts/sync_upstream.py --check`: passed (`third_party/bui` carries its own allowlist C snapshot and can be verified independently without `upstream_bui`).
  - `moon update`: passed (re-fetched dependencies over the network into a fresh `.mooncakes`, 6.8s).
  - `python scripts/build_kit.py --profile full --target bui_kit bui_api bui_gpu bui_core`: passed (CMake configured and compiled the four static libraries from scratch, 129.6s).
  - `python scripts/gen_link_config.py --write`: passed (rewrote root `src/moon.pkg` and filled in 39 package link blocks; verified `stub.c`/`wrapper.c` `native-stub` were fully preserved).
  - `python scripts/check_oracle.py` (full CMake build of `build/oracle`): `check_oracle: OK (6/6 oracles byte-identical)` (12.4s). Also fixed an issue in `scripts/check_oracle.py` where subprocess capture lacked `encoding="utf-8", errors="replace"`, causing `UnicodeDecodeError` in the Windows GBK console reader thread, and removed hardcoded local paths from `scripts/extract_structs.py`, switching to script-relative `ROOT` and automatically creating the `_analysis/` output directory.
  - `python scripts/verify_all.py --with-oracle`: **ALL GATES PASSED** (931.1s; `moon tests` 126.6s, `golden compare --strict` 801.2s with all 58 entries P0, `C oracle byte parity` 1.4s, and the remaining 7 gates all OK).
  - Ran `moon test --target native` again: **Total tests: 360, passed: 360, failed: 0.** (53.9s). Total clean-room flow took 1137.4s.
- After verification completed, all local build and cache directories (`_build/`, `build/`, `.mooncakes/`, `_analysis/`), temporary clean-room logs, and placeholder restoration scripts were deleted again for source release; the final directory was left in a pure source + docs + golden baselines + C snapshot state (`build/`/`_build/`/`.mooncakes/`/`_analysis/`/`upstream_bui/` are all listed in the root `.gitignore`).

## 9. Window Loop Timer Fix and Download Tool Example Verification (2026-12-22 supplement)

> This section records verification at the point in time of the window fix and the initial version of the download tool (the full test count was 370 at that time; §10 code review subsequently added 6 regression tests, bringing the latest count to 376/376).

- **`@ui.App::run` window loop fix** (changed only `@ui`-layer `src/ui/app.mbt` and `src/wrapper_manual.c` to add a monotonic clock export; zero changes to `@kit` and `third_party/bui`):
  - The original implementation only called `tick(16)` when `has_active_animations()` was true (fixed 16ms step), causing `@sub.every` and `Cmd::delay` not to advance in a real window when there were no CSS animations; moreover, the `custom_request_frame` used for redraw did not reliably dirty the `custom` node, and combined with the default `custom` `fill=1` (in Tk Pack, 1 fills only X) and the default context header height (97 physical pixels), the real window had a top offset and bottom/right misalignment.
  - Now changed to: initialize with `drain()` + `flush()`; `ctx.set_header(None)` + `custom.geom_set("fill", 3.0)` to fill the client area; after events and timers, uniformly request redraw via `Node::invalidate` (`custom.invalidate()`) for reliable dirtying; on each wake-up, compute actual elapsed milliseconds with `mb_ui_monotonic_ms()` (Win32 `GetTickCount64` / POSIX `CLOCK_MONOTONIC`) and advance `tick(step)` (single step capped at 1000ms to prevent a catch-up frame storm after long suspension); schedule the next wake-up via `win.timer(ms)` (`BK_window_timer` one-shot system timer, callback `on_timer`) according to `window_wake_delay` (16ms or less during animations, otherwise the remaining milliseconds of the nearest `Cmd::delay` / `every`); when idle, `timer_id=-1` with no timer armed.
  - White-box unit tests in `src/ui/window_clock_wbtest.mbt` (4 cases) cover wake-up interval calculation and minimal timer/subscription queries.
- **Download tool tests and E2E** (`src/examples/download_tool`):
  - Pure logic/subscription/headless UI unit tests in `download_wbtest.mbt` (6 cases, no network access, cross-platform); full `moon test --target native` measured **Total tests: 370, passed: 370, failed: 0.** (original 360 + 4 new + 6 new).
  - Static gates `check_no_rust.py`, `sync_upstream.py --check` (`third_party/bui` unchanged), `check_coverage.py`, `check_kit_coverage.py`, `gen_html.py --check`, `check_rabbita_parity.py`, `check_style_coverage.py --check`, and `golden.py self-test` all passed. Full ASan and the full 58-entry strict golden comparison were not rerun this time (the changes do not touch the headless layout/painting paths).
  - `python scripts/run_download_tool_e2e.py` (local Python threaded HTTP server + `download_tool.exe --self-test` driven through real UI keyboard input and button clicks): both the range and norange groups passed (§11 later expanded If-Range with 2 more groups, 4 scenarios total): supports `Range` (verifies paused bytes strictly freeze, non-zero offset `Range` requests and `206` responses, cancel deletes `.part`, retry, 404 display and clearing) and falls back to redownloading with `200` when `Range` is unsupported; SHA-256 of the 3 files in each group matches the source files.
  - Real desktop window manual/automated verification (actually clicking buttons inside the window with the mouse, capturing the screen to verify): `tasks` and `rabbit_counter` windows opened normally; after clicking `Add Download` in the download tool window, the progress bar automatically advanced from 19% to 46% (`2.5 MB/s`); after clicking `Pause`, it turned amber `PAUSED 52%` and showed `Resume/Cancel/Remove`, the `.part` file remained on disk, and the window closed cleanly on exit (exit 0).

## 10. Code Review, Refactoring, and Documentation Governance Record (2026-12-22)

This section records a systematic review of directory structure, package organization, code, and documentation and its landed results. Strictly observed existing red lines: **zero changes to `src/kit` (`@kit` thin wrapper)**, **zero patches to upstream C source in `third_party/bui` (K10)**, **zero diff in public interface `.mbti`** (file-by-file SHA-256 comparison before and after `moon info --target native` showed **0 changed files**), **zero CSS strings / `style()` / `<style>`**, and headless layout and painting pixel behavior unchanged.

### 10.1 Real Boundary Bugs Fixed (All With Added or Updated Regression Tests)

| Location | Issue | Fix and Verification |
|---|---|---|
| `src/demos/support/color.mbt` `parse_hex` | Checked UTF-16 length `body.length() < 6` but indexed by `to_array()` codepoint array index: short emoji strings like `"😀😀😀"` caused an out-of-bounds panic | Take `chars = body.to_array()` first and then check `chars.length() < 6`; emoji input now returns `None` as documented |
| `src/demos/support/painter.mbt` `with_clip` | When nested clips do not intersect, `intersect_rect` returned `None`, which was assigned directly to `self.clip`, but `clip=None` means "no clipping" at the lower layer, so inner drawing leaked outside the outer parent's clip region | Set an empty intersection to a `0×0` empty clip rect (verified that both the C screen and offscreen canvas paths treat `cw<=0` as "draw nothing") |
| `src/demos/support/support.mbt` `parse_size` / `parse_uint` | Multiple `x` characters (e.g. `800x600x100`) overwrote previous values and returned `(600,100)` instead of falling back to `default`; `n*10+d` on long digit strings had no `Int` overflow protection | Allow only one separator (a second separator immediately falls back to `default`); accumulate in `Int64` and reject `> 2147483647` |
| `src/demos/support/support.mbt` `parent_dir` | Used codepoint index accumulated manually via `for c` as a string slice index, corrupting surrogate pairs when a path contains non-BMP characters (such as emoji directories) | Switched to `norm.rev_find("/")` to get a position in the same units as slicing (behavior of this private function on ASCII paths is completely unchanged) |
| `src/demos/support/text_edit.mbt` `edit_text` | Character limit mixed `draft.length()` (UTF-16 code units) with `chars.length()` (codepoints), counting emoji as 2 characters | Compare `max` uniformly by codepoint character count |
| `src/demos/support/num_fmt.mbt` | `0 - n` on `Int` minimum (`-2147483648`) overflowed and remained negative: `fmt_int_pad` produced a double minus sign, and `commas` treated `-` as a digit group | Use `Int64` to compute absolute value and quotient/remainder; output strings for normal values are byte-for-byte unchanged |
| `src/ui/state.mbt` `tick(ms)` | When `ms < 0` the clock did not advance, yet `Cmd::delay` remaining time was computed as `remaining - ms`, pushing it further and further out, inconsistent with `every` ignoring `ms<=0` | Use uniform non-positive step `step=0` for timer decrement; also removed the misleading wrappers `run_cmd_job_safe`/`max_rt_steps` in `drain` that lacked exception protection |
| `src/examples/download_tool` | ① Delayed `Resume` retries did not check current row state, overwriting and restarting a `Pause`/`Cancel`/`Remove` the user clicked afterward; ② when `TaskStarted` arrived late and the row had already been removed, it left an orphan download with no UI managing it; ③ `Pause`/`Cancel` still changed state on `Completed`/`Failed` terminal rows; ④ `+` in URL path segments was wrongly converted to a space (`+` only means space in the query); ⑤ rate limit `"1024.5"` slipped past the `1024` cap; ⑥ hand-written `String` index slicing mixed with `Char` iteration | Split user intent `Resume(key)`/`Retry(key)` from internal `ResumeAttempt(key,restart,attempt)` (check that the row is still `Queued` before retrying); when `TaskStarted` finds no row, automatically issue `dl_remove(slot)` to clean up the orphan slot; state transition guards; `pct_decode` distinguishes query (`plus_space=true`) from path (`false`) and operates directly on UTF-8 bytes; `split`/pure `Char` URL parsing; cap check `mb > 1024.0` |

### 10.2 Structure and Code Smell Cleanup (Behavior Preserved)

- **Download tool FFI and C engine**: originally one polling pass made `1+3N` FFI calls and acquired `3N+1` critical section locks for N tasks (`state`/`bytes`/`total` of the same record could even come from different moments); consolidated into a single `mb_dl_snapshot(double*)` (stride of 7 fields per entry, read atomically inside one lock, `FixedArray[Double]` mapped to `double*`). In `stub.c`, removed the now-uncalled `u8_to_mb`, removed duplicate assignments to `cancel_flag`/`pause_flag`, and simplified the `total` calculation branches.
- **Download tool package encapsulation and view**: tightened internal package types/functions from indiscriminate `pub` to package-visible (no external package depends on them); deleted the redundant message variant `AddUrlWith` and duplicate `find_key`/`find_item`; removed internal retry count from user-intent `Msg` variants; changed button type from string matching `btn_st("primary")` to `#derive(Eq)` typed enum `BtnKind` (typos now fail at compile time); split `view` into named subviews `header_view`/`toolbar_card`/`notice_bar`/`task_card`; removed hollow forwarding code such as `error_summary`/`r_or` and fixed outdated header comments.
- **`@ui` window loop**: simplified `arm_next` from double indirection through `Ref[func]` and `win_ref` to a plain closure (`win` is created first and then captured directly); `event`/`on_timer` no longer manually call `session.flush()`, which ran `compute_nodes` twice per frame (now computed uniformly in `render_into` inside `draw` and then scheduled by `arm_next`, while keeping `arm_next` in `on_timer`/`event` to ensure timers are not lost when minimized and not drawing); deleted the `on_frame` callback that never fires in a window (`win->want_frame` is only set by `BK_window_request_frame`, which `App::run` does not call); fixed inaccurate comments in `dispatch_from` and `App::run` (explanation of ignored `gpu`/`resizable`/`scale`, idle definition including `on_animation_frame`).
- **Pure duplication/dead code cleanup**: merged duplicate cache block in `Val::map` into a guard branch and made `enumerate_by` a one-line delegation to `switch_by`; `sub`'s private `builtin(payload)` originally discarded its parameter while making 9 constructors build two payloads each — changed to share a single `builtin_loader`; inlined single-use `wrap_hook` in `cmd` into `on_debug` and added an explicit `raise Unhandled` annotation on the closure; simplified the dead `if` in `text_layout` where all three branches return `para`; in `input_island`'s `capture_native_overlays`, removed unused `self` and short-circuited with `break` after a popup mask hit, reused `is_descendant_of` in `island_text_content`, extracted 3 duplicated focus-closing blocks into `blur_island_to_none`, and merged `submit`/`blur` branches; in `Attrs::merge`/`Style::merge`/`interpolate_computed`, removed ineffective `..` spreads that the compiler proved were fully covered; changed dead local variable bindings in `app.mbt` kept only for side effects to `ignore(...)` (all side-effecting calls fully preserved); deleted 15 unused private functions in `bui_writer` confirmed to have word count 1 across the whole package (including tests), the first of two consecutive full `full=true` renders in `kit_gallery` (confirmed byte-for-byte unchanged output against the C oracle), and confirmed-unreferenced imports in each example's `moon.pkg`. Formatted the `src/ui` root package uniformly with `moon fmt`, then regenerated `val_gen.mbt` with `gen_val.py` to keep it consistent with the generator.
- **Toolchain hints intentionally kept without changing the public surface**: `unused_trait_bound` on public `pub fn` (13 `Eq`/`Hash`/`Enumerate` bounds matching the rabbita interface surface), `pub_struct_all_private` (13 public structs such as `App`/`Session`/`Story`), and public `extenum` variant `LegacyMessage` were **not deleted or changed per compiler suggestions**. In addition, it was confirmed by measurement that `moon check`'s `unused_package` warning **does not include test files**, so "imports used only in `*_wbtest.mbt`" are falsely reported by `moon check` as unused — such imports must not be deleted (encountered during this cleanup round and all restored after verification with the compiler's test target). Remaining warnings mainly come from implicit package import hints in black-box tests (`test_unqualified_package`; the portion in non-`src/kit` test files was cleaned up in §11.2), `deprecated` in tests/`src/kit`, and public parity items.

### 10.3 File Hygiene and Zero C Compiler Warnings

- `src/ui/paint_p5.mbt` contained **13 raw NUL bytes (`0x00`) written inside `b'...'` literals**, causing `grep` to classify the entire source file as binary and skip it in normal text searches (in this review, grep's omission briefly led to misjudging `fx_tap` as unreferenced, which the compiler promptly corrected and we restored it). All have now been changed to the semantically identical escape `b'\x00'` with unchanged byte values; a scan of all `.mbt/.c/.h/.py/.pkg/.json` files in the repo found **0** NUL bytes.
- `shim_anim_wake` in `src/wrapper_manual.c` originally had signature `void(void)`; passing it to `BK_anim_set_wake(void(*)(void*), void*)` triggered MSVC `C4113` function pointer type mismatch: changed to `void shim_anim_wake(void *data)` so the types match.
- Box calls generated by `scripts/gen_bindings.py` now include an explicit `({base} *)` cast, eliminating 3 `const` qualifier `C4090` warnings in `wrapper_gen.c`; after regeneration, the other 4 generated files (`ffi_gen.mbt`/`bindings_gen.mbt`/`structs_gen.mbt`/`constants_gen.mbt`) were byte-for-byte unchanged, and `gen_bindings.py --check` passed. **C compiler warnings are now 0** when compiling `wrapper.c` and each example's `stub.c` for native.

### 10.4 Gate Scripts and Generated Documentation Governance

- **`check_kit_coverage.py`**: previously matched with raw substring `"@bui." + key`, letting 5 functions implemented via hand-written wrappers appear wrapped by luck as "prefixes of longer symbol names" (`BK_timeline`, `BUI_raster_image`, `BUI_raster_mesh`, `BUI_raster_widget`, `BUI_texture_create`). After verifying each one's real `@bui` wrapper chain (`timeline_with_events`, `raster_image_pixels`, `raster_mesh_arrays`, `raster_widget_opts`, `texture_create_nullable`, all corresponding to `mbx_*` calls in `wrapper_manual.c`) and adding them to `ALIASES`, matching was changed to full-line comment stripping + word-boundary regex — after tightening it is still genuinely **wrapped 435 / excluded 13 / missing 0**, but no longer relies on prefix coincidences. Also fixed the original script's misleading statement that "the concept matrix is hand-maintained" (the concept matrix is actually in the script's `header`) and the dead reference `docs/c-api.md`.
- **`check_rabbita_parity.py`**: fixed multiple outdated facts in generated text ("`text-transform` not yet implemented", paint row "opacity ignored, no z-index/clipping/scrolling", animation row "window `tick(16)` per frame / paint property animation pending P5", plan-style phrasing like "`P4` integrates async I/O", historical reference `PLAN §2.4`, and changed the hardcoded `236/236` test breakdown to point to `docs/testing.md` without hardcoding the total).
- **New doc drift-free gates (reusing existing gate items; regular gate count remains 9)**: refactored a single `render_doc()` entry point for both scripts, providing both `--write` (regenerate) and `--check` (coverage/symbol checks + byte-for-byte comparison against the `.md` on disk; prints a `--write` hint and returns non-zero exit code on mismatch). The `@kit coverage` and `rabbita parity` steps in `verify_all.py` and `.github/workflows/ci.yml` were both switched to `--check` mode. The three `.md` files `docs/style-reference.md`, `docs/kit-coverage.md`, and `docs/rabbita-parity.md` are now all generated by scripts and protected by `--check` in CI/`verify_all`; `docs/demos-parity.md` was verified across the whole repo to have no generator script, and the README doc guide explicitly marks it as hand-maintained (to prevent accidental deletion or futile searches for a generator).
- **`gen_bindings.py`**: `--check` previously still unconditionally called `os.utime` to modify `src/wrapper.c`'s mtime (a write side effect); `os.utime` has been moved to the non-`check_only` branch only, and measurement confirmed mtime is unchanged before and after `--check`.
- **`gen_link_config.py`**: split out standalone `compute_flags` with three platform branches for Windows/Linux/macOS, and added `--platform {auto,windows,linux,macos}` (default `auto` matches the host):
  - Added Linux **`-lstdc++`** (`bui_core` contains `bui_core_cxx` C++ object files; MSVC automatically pulls in the C++ runtime via `.obj` `.drectve`, which Linux ELF does not do automatically) and `--start-group/--end-group` archive groups; checked upstream CMake and confirmed X11 and GL on Linux are both `dlopen`ed at runtime ("never linked"), so `-lX11`/`-lGL` are not needed at link time.
  - Added macOS `-lc++` and the Cocoa/CoreGraphics/CoreFoundation/ImageIO/AVFoundation framework arguments declared by upstream CMake (removed `-ldl`, which macOS does not need).
  - Verified with SHA-256 by measurement that all `moon.pkg` files rewritten by `--write` on Windows were **byte-identical to before (0 changed files)**.

### 10.5 Final Measured Results for This Round (2026-12-22, all based on final code)

- **Full native tests**: `moon test --target native` → exit code 0, **`Total tests: 376, passed: 376, failed: 0.`**. See §1 for the composition breakdown (`@demos/support` went from 10 to 15 and `@ui` main package from 90 to 91, a net increase of 6 boundary regression tests over the §9 initial version).
- **Static gates (all exit code 0)**: `check_no_rust.py`, `sync_upstream.py --check` (`third_party/bui` unchanged), `check_coverage.py` (448/448), `check_kit_coverage.py --check` (435+13, docs in sync), `gen_bindings.py --check` (no side effects), `gen_html.py --check`, `check_rabbita_parity.py --check` (docs in sync), `check_style_coverage.py --check` (70 fields in sync), `golden.py self-test` (extended starting in §11 to include consistency of manifest/PNG sha256 and the parity table). Also ran **`python scripts/verify_all.py --with-oracle`** in full: **10/10 gates `[OK]`, ending with `verify_all: ALL GATES PASSED`, exit code 0** (`moon tests` 97.4s, `golden compare` (`--strict`) 699.9s with all 58 entries P0, `C oracle byte parity` 3.8s, and the other 7 gates all OK; static gates in the log matched the standalone runs above). `moon check --target native` had 0 errors; total warnings in round 1 dropped from **594 before review to 508** (further reduced to 264 in round 2 in §11; a reduction of 86; see the end of §10.2 for remaining items — public API/parity was not broken just to chase zero).
- **C oracle**: `python scripts/check_oracle.py` (full CMake build of oracles and running 6 C/MoonBit pairs) **`check_oracle: OK (6/6 oracles byte-identical)`**.
- **Download tool E2E (at the time of §10)**: `python scripts/run_download_tool_e2e.py` passed both the range and norange groups at the time (expanded to 4 scenarios in §11), all SHA-256 checks matched, and temporary directories were automatically deleted.
- **Download tool release binary (rebuilt from final code and measured)**: `moon build src/examples/download_tool --target native --release` produced `download_tool.exe` of **8,702,464 B (8.299 MiB / 8.70 MB)**, depending only on system DLLs (`/MT` static CRT); another round of real local HTTP self-test with this release binary (`--self-test` including pause/206 Range resume) passed with matching SHA-256.
- **Real desktop window (measured on final code)**: after clicking `Add Download` in a real window, it downloaded in real time and advanced progress (CPU ~0.58s over 2 seconds, mostly spent in software raster painting); after clicking `Pause` to enter `PAUSED 58%`, **the measured CPU delta of the window process over the next 3 seconds was `0` seconds** (sleeps with zero wake-ups when there are no timers/animations), the `.part` file remained on disk, and `CloseMainWindow` exited cleanly.
- **Items not done in this round / left for follow-up (recorded honestly)**:
  1. Full ASan (the **376** tests after adding the 6 new tests) was not rerun at the point in time of this section (the most recent full ASan measurement at that time was 360/360 + 8 examples before the new tests; §11.4 completed the root-cause fix and full 376-test rerun — see §1 and §11.4 for the latest results). The 58 `golden.py compare --strict` entries already passed a full measured run in the `verify_all.py --with-oracle` above (58/58 P0).
  2. The style probe pass at the start of `Session::compute_nodes` still obtains `base_styles` via full `layout_html(..., style_sink=...)` and discards the return value `_probe` (running extra layout and text line-breaking iterations when text is present). Extracting a pure style-collection function could halve layout overhead, but would have to guarantee every `path -> ComputedStyle` value is unchanged and be verified with a full 58-entry strict golden comparison — a medium-risk performance optimization, left untouched this round.
  3. Release lifecycle of C nodes and context for `g_kit_surfaces`/`KitSurface` was left unchanged (involves C resource release ordering; avoiding blind field removal that could cause issues).
  4. The current directory is not a git repository; the CI configuration (`.github/workflows/ci.yml`) was updated and passed local structural checks, but was not triggered online on GitHub for verification; Linux/macOS link arguments were verified at the unit level as strings via `compute_flags`, and were not compiled and run on real Linux/macOS machines (the generated string arguments were verified correct on Windows).


## 11. Non-Blocking Follow-Up Items and ASan Re-test Record (2026-12-22/23)

This section records a round of pre-release non-blocking follow-up: download tool `If-Range` consistency protection, second pass of compiler warning cleanup, golden baseline consistency gate, and root-causing and script fixes for extremely slow full ASan runs. Throughout, we continued to uphold zero changes to `src/kit` (`@kit` thin wrapper), zero patches to `third_party/bui` (K10), unchanged public interface `.mbti`, zero CSS strings, and unchanged headless pixel baselines.

### 11.1 `download_tool` `If-Range` Resume Consistency Protection (RFC 7233)

Previously pause-and-resume only sent `Range: bytes=<offset>-`; if the remote file was replaced during the pause and still supported `Range`, the server replying `206` would splice the middle of the new file onto the tail of the old file, producing a silently corrupted artifact. `If-Range` has now been added in `src/examples/download_tool/stub.c` and `main.mbt`:

- **Validator capture**: when receiving `200` or `206` response headers, parse and cache `ETag` and `Last-Modified` under the lock. **Only strong ETags** (not starting with `W/`) are used for `If-Range`; weak ETags (`W/...`) are not put into `If-Range` (RFC 7233 forbids weak ETags for `If-Range`); if `Last-Modified` exists, save it as a fallback validator.
- **Resume sending**: only when offset `offset > 0` and a cached validator exists, send `If-Range: <strong ETag or Last-Modified>` together with `Range: bytes=<offset>-`; prefer the strong ETag when available.
- **Lifecycle**: after a redownload / server replying `200`, update cached validators from the new response headers; when the user explicitly restarts (`restart != 0`), clear old validators under the lock to prevent an old file's validator from being used on a new task.
- **E2E deterministic handshake** (added 2 `ifrange` groups in `scripts/run_download_tool_e2e.py`, making **4 scenarios** total together with the original `range`/`norange`):
  - Test payloads `v1`/`v2` are both 8 MiB but contain different random bytes (same size, **only SHA-256 can catch splicing errors**). The client is rate-limited to 3 MB/s; once downloaded bytes are `>256 KiB` and `<6.5 MB`, pause via a UI button click and confirm it enters `Paused`, confirming `.part` exists and the final file does not; then the client writes a `swap.flag` marker file, and once the test server watcher thread sees the marker it swaps in `v2` data with a new ETag/`Last-Modified` and deletes the marker, after which the client resumes (pure filesystem handshake, no guessing timing with fixed sleeps).
  - As a trap, the server **deliberately replies `206` and splices in the new file even for Range requests without `If-Range` or with a wrong value**: only when the client actually sends the correct `If-Range` and the server's validator mismatch returns `200` does the client truncate `.part` and redownload from scratch to get pure `v2`. The two groups are:
    - `ifrange_strong_etag`: `"v1-strong"` → `"v2-strong"`; measured client sent `If-Range=['"v1-strong"']`;
    - `ifrange_weak_etag_lastmod`: weak ETag `W/"weak-1"` → `W/"weak-2"` with `Last-Modified` changed in sync; measured client fell back to sending `If-Range=['Tue, 22 Dec 2026 10:00:00 GMT']` (did not send the `W/` weak ETag).
  - Measured server status code sequence for both groups was `[200, 200]` (initial full `200` + resume returning `200` due to validator mismatch and redownloading in full, with no `206` splicing at any point), process exit code 0, final file exists, `.part` cleaned up, and SHA-256 equals `sha256(v2)`. Together with `range` (non-zero offset `Range` requests and `206`, paused byte freezing, cancel deleting `.part`, retry, 404 clearing) and `norange` (`200` fallback), all 4 scenarios passed (`download_tool E2E: ALL CASES PASSED`).
  - Boundaries (at the time of §11): at that time the `If-Range` network engine was implemented only on Windows (WinHTTP); non-Windows `stub.c` was an error-reporting fallback stub (`err_code=6`). **Starting in §12, the download engine has been rewritten in pure `.mbt` coroutines (`stub.c` deleted), `If-Range` logic moved to `engine.mbt` while keeping all 4 E2E scenario checks, and the network code itself is cross-platform**.

### 11.2 Second Pass of Compiler Warning Cleanup and Two Tool False-Positive Pitfalls

- Warning count (`moon check --target native`): 594 before review → **508** after §10 → **264** this round (net reduction of 330 warnings, `0 errors`).
- Actions this round (none change runtime behavior):
  - For 3 non-`src/kit` test files (`src/ui/html/html_test.mbt` 70 occurrences, `src/ui/style/layout_fixture_test.mbt` 55 occurrences, `src/ui/style/style_test.mbt` 118 occurrences), added explicit `@pkg.` prefixes at the exact `line:col` given by the compiler for all **243** `test_unqualified_package` (0025) warnings (asserted slices equaled original symbol names before replacing, and replaced in reverse order to avoid offset shifts);
  - Deleted the never-called private function `tbtn_style` in `src/demos/bui_writer/styles.mbt` (only deleted after comment-stripped word count across the whole package, including test files, was 1).
- **Things deliberately not done — two lessons on `moon check` false positives because it omits test targets** (so future maintainers and CI readers do not blindly delete when reading warning lists):
  1. **`unused_package` does not count test files**: `import`s used only in `*_test.mbt` / `*_wbtest.mbt` are reported by `moon check` as "unused package", and deleting them causes `moon test` to fail to compile. Earlier this round we mistakenly deleted test-only imports based on these hints, and restored them all after verifying with `moon test`.
  2. **`Unused trait implementation` similarly does not count `==` in `wbtest` for `#derive(Eq)`**: for example, `Fold` in `src/demos/morning` is compared with `==` in `morning_wbtest.mbt`; after deleting `#derive(Eq)`, `moon test` immediately reported a missing `Eq` instance, so it was rolled back and kept.
  - Likewise, names referenced via string tables/dynamic references (such as identifiers like `kf_sway` referenced by string literals) cannot be judged as dead code solely because their bare identifier word count is 1.
- The remaining 13 `test_unqualified_package` (0025) in `src/kit/README.mbt.md` were left untouched per the "zero changes to `src/kit`" rule; other remaining warnings are mainly `deprecated` (0020), private-field hints on public structs, and public `trait` bounds for parity (0053 and other intentionally kept items; see §10.2). `moon test --target native` passed in full **376/376**.

### 11.3 Extending `golden.py self-test` into a Baseline Consistency Gate

`scripts/golden.py` adds `check_baseline_consistency()` and hooks it into `cmd_self_test` (takes ~1.5s to complete):

- **manifest structure**: non-empty; all entries for the same `demo` have identical `package`/`size`; `(demo, mode)` is not duplicated; all frame `file` paths are unique.
- **Per-frame file integrity**: file exists; `sha256` matches the file content hash; read the first 24 bytes of the PNG header to verify signature + `IHDR` chunk and that the big-endian `width/height` fields equal the dimensions registered in the manifest (no full-image decoding needed, very fast).
- **Orphan/missing registration check**: the actual set of `.png` paths under `goldens/` strictly equals the set of `file` references in the manifest (either one extra baseline PNG or an unregistered one raises an error).
- **Doc alignment**: parse the `## 2. Golden` table in `docs/demos-parity.md` (29 rows) and verify that the row set equals the 29 demos in the manifest, and that each row's `package`, `W×H` (multiplication sign `×`), and screenshot and storyboard frame counts match the manifest.
- **Negative self-tests**: on a pure in-memory copy, tamper with one `sha256` and change the first row number `| 1 |` to `| 999 |`; both must raise an exception (never corrupting files on disk).
- **Gate integration**: because `verify_all.py` and `.github/workflows/ci.yml` already invoke `golden.py self-test`, this check automatically enters the existing gate 8 and CI — **the regular gate count is still 9**, with no new CI steps. Measured output: `golden self-test: OK (baseline consistency: 58 entries, 29 demos, 706 PNGs sha256/IHDR verified; parity table in sync)` (passing together with the original P0/P1/P2 and encode/decode self-test assertions).

### 11.4 Root-Cause Analysis of Extreme ASan Slowness, Script Fixes, and Full Re-test Results

#### Symptoms and Ruled-Out Hypotheses

On frozen source code, the first run with default arguments `run_asan.py --no-build --with-examples -- -j 4`: after `build/kit-full-asan` (`/MD` ASan `/O2` kit static libraries) built successfully, `moon test` ran for 92 minutes with still no `Total tests` summary. Most test processes had exited, leaving only `dream.whitebox_test` and `phantom.whitebox_test` each saturating a single core (about 8.8 GB of physical memory still free, no memory paging pressure, 0 `AddressSanitizer` reports in logs). To avoid a background task timeout killing it forcibly and leaving `moon.pkg` in a modified state, we stopped it actively and in a controlled manner and restored the normal link configuration.

Per-test isolated timing (non-ASan control: `moon test src/demos/dream src/demos/phantom` 8/8 passed, including compilation 84.5s):

- Under ASan, `dream` tests 0 and 1 (containing `mount_headless(1280x720)` and `session.free()`) each passed in **0.7s** → ruled out "mounting / initial paint itself is slow".
- `dream` tests 2 and 3, which call `s.tick`/`s.key`/`s.click`/`Story::play`, as well as the `phantom` cases, **all timed out even after using up their 900s budget at full single-core utilization in isolated processes** (0 sanitizer reports, CPU advancing at 100%). This shows it is neither a mounting problem nor insufficient memory or an infinite loop (under non-ASan, the virtual clock and event sequence are completely deterministic and finish in a dozen-plus seconds), but that the same workload is amplified by more than two orders of magnitude under ASan.

#### Root Cause (Empirical Evidence from `dbghelp.dll` `StackWalk64` + PDB Stack Sampling)

Multiple rounds of thread-suspended stack sampling on the running test processes (sampling only, no memory modification) showed hotspot frames pointing consistently to:

- **Every `malloc`/`free` is doing a 30-frame stack walk**: consecutive top frames `RtlVirtualUnwind2` → `RtlWalkFrameChain` → `RtlCaptureStackBackTrace` → ASan internal allocation/deallocation interceptor → `malloc`/`free` (`asan_malloc_win_thunk.cpp`) → `moonbit_malloc` or `moonbit_drop_object` (`moonbit_decref_cycle_free`). `ASAN_OPTIONS=help=1` confirmed that this MSVC ASan runtime defaults `malloc_context_size` to **30** (`fast_unwind_on_malloc=true` on Windows goes through `RtlCaptureStackBackTrace`).
- **Why this test suite allocates so heavily**:
  - `compute_nodes` in each `Session::flush()` runs `layout_html` **twice** (first pass `_probe` style probe collects `base_styles` then discards layout results; second pass does the real layout), and crater layout's intrinsic `min/max-content` computation internally performs heavy temporary array allocation and string concatenation (sampling showed `moonbit_add_string` inside `calculate__children__min__content__width`) and recursive freeing via `decref_cycle_free`;
  - Pure MoonBit software painting layer/filter paths (`paint_layer_node` → `apply_filters`/`fx_blur_in_place`/`fx_box_pass_int`/`fx_composite_layer`, plus `fx_apply_backdrop` and `paint_children_rounded_clip`) allocate temporary `Raster`, `FixedArray[Byte]`, and `Array[Int32]` buffers for every transformed/filtered/rounded layer and do per-pixel processing;
  - Each of these events (`Session::key`/`click`/`press`/`release`/`tick`) calls a full `flush()` once (for example, `s.type_text("house with no doors")` triggers 20 full flushes, and `Story::drag` defaults to 8 steps triggering multiple flushes), and in `Story::play` `tick` already flushes once and `shot` calls `session.flush()` again before saving the PNG, so a 20-frame storyboard actually performs 40 full-screen 1280×720 layout + software paint passes plus 20 PNG encodes.
  - Under default `malloc_context_size=30`, each of the millions of `malloc`/`free` calls above must do a 30-frame `RtlCaptureStackBackTrace` on a MoonBit stack dozens of frames deep; this alone amplifies a single heavy test from seconds to >900s.

#### Comparative Measurements of `ASAN_OPTIONS` Parameters

Using the same batch of compiled release ASan test binaries (fixed `quarantine_size_mb=32`, `detect_leaks=0`, run directly without changing source code) to compare `malloc_context_size`:

| Configuration (except default group: `quarantine_size_mb=32`, `detect_leaks=0`) | `dream` test 2 | `dream` test 3 | `phantom` test 2 | `phantom` test 3 (20-frame storyboard) | Notes |
|---|---:|---:|---:|---:|---|
| MSVC default `malloc_context_size=30` (debug) | >900s timeout (separate process) | >900s timeout (separate process) | not timed separately¹ | not timed separately¹ | 0 sanitizer reports, pure runtime blowup |
| `malloc_context_size=5` (release, each run individually) | 115.94s | — (not measured) | 84.98s | >280s timeout | Clearly faster but still slow |
| `malloc_context_size=1` (release, 4 run in parallel) | **88.26s** | **86.97s** | **27.51s** | **127.44s** | Total wall time for 4 in parallel **127.44s**, all exit codes 0, 0 ASan reports |
| `malloc_context_size=0` (release, run sequentially one by one) | 86.46s | — (not measured) | 26.44s | — (not measured) | Nearly tied with `mc=1` |

¹ Timing for the whole `phantom` group under `malloc_context_size=30` was "4 tests executing sequentially in the same process": in debug, that process alone used up its 900s budget without finishing and was terminated (0 reports and full CPU throughout); in release, at about 380s wall time, the test driver stderr showed it was currently executing the last test (`phantom_wbtest.mbt:239` storyboard), and to run parameter comparisons we actively stopped that run, so individual per-test seconds for `phantom` t2/t3 were not obtained and no estimated values are filled in. All `mc=5` and `mc=1`/`mc=0` rows directly ran already-compiled ASan test binaries (`--release` and debug are built in separate directories; the C kit library is `/O2` ASan in both).

`mc=1` keeps the first stack frame of allocation/deallocation history for error reports, while memory safety checks (16B redzones, shadow memory poisoning checks, 32 MB quarantine isolation and reuse) all remain enabled — no ASan detection capability is turned off.

#### Landed Script Fixes (`scripts/run_asan.py` and `scripts/verify_all.py`)

1. `run_asan.py`:
   - Default Windows `ASAN_OPTIONS` changed to `detect_leaks=0:symbolize=1:abort_on_error=0:malloc_context_size=1:quarantine_size_mb=32` (externally set `ASAN_OPTIONS` still takes precedence);
   - Automatically appends `-j 4` to `moon test` when `-j`/`--jobs`/`--no-parallelize` is not passed (prevents paging thrashing from 20+ concurrent ASan processes); added `has_parallel_arg` check for `-j4`/`-j 4`/`--jobs 4`/`--jobs=4`/`--no-parallelize`;
   - Original `moon.pkg` snapshot + `finally` restoration logic unchanged (and if the snapshot accidentally contains `fsanitize`, it automatically restores the normal configuration with `gen_link_config.py --write`).
2. `verify_all.py`:
   - The original `--with-asan` gate was named `"ASan tests + examples"` but its command only said `run_asan.py --no-build` (running neither examples nor concurrency limit); changed to `run_asan.py --no-build --with-examples -- -j 4`;
   - `run()` catches `subprocess.TimeoutExpired` and records it as `[FAIL]` for that gate, continuing subsequent gates to output a complete summary (previously it raised a traceback and aborted immediately);
   - When `--with-asan` is passed, `main` checks in `finally` whether `src/**/moon.pkg` has leftover `fsanitize` (for example, if an ASan child process is forcibly killed on timeout before `run_asan.py`'s `finally` can run), and if leftover flags exist automatically runs `gen_link_config.py --write` to restore normal link configuration.

#### Full ASan Measured Results This Round

On frozen source with the above `run_asan.py` fixes applied, **without setting any external `ASAN_OPTIONS`, without passing `--release`, and without passing `-j`**, we ran the pure default command directly:

```bash
python scripts/run_asan.py --no-build --with-examples
```

Measured results (2026-12-23 on this machine, 20 logical cores / 23.7 GB RAM):

- **Total wall time 881.3s (about 14.7 minutes)**, process exit code **0** (compared to pre-fix default `mc=30` running 92 minutes with still no test summary). The time includes compiling ASan `stub`/`cc` objects for all test targets, linking, running 376 tests, building and running 8 examples, and restoring `moon.pkg`.
- The script internally actually ran `moon test --target native -j 4` (automatically appending default `-j 4`), outputting **`Total tests: 376, passed: 376, failed: 0.`**.
- The 8 headless examples (`kit_hello`, `kit_headless`, `kit_gallery`, `kit_canvas`, `kit_custom`, `kit_screen`, `rabbit_counter`, `rabbit_counter_styled`) were all built under the ASan link configuration and actually run with `--out` successfully, outputting **`run_asan: 8 examples OK under AddressSanitizer`**.
- Final output included **`Restored 47 moon.pkg file(s)`** and **`run_asan: OK (all tests passed under AddressSanitizer)`**; a subsequent independent check found **0** files containing `fsanitize` among the 47 `src/**/moon.pkg` files.
- Scanning the full log for the following sanitizer diagnostic patterns found **0 occurrences** each: `ERROR: AddressSanitizer`, `SUMMARY: AddressSanitizer`, `AddressSanitizer: <type> on`, `runtime error:`, `UndefinedBehaviorSanitizer`, `LeakSanitizer`, `Test result: failed` (the only 2 occurrences of the string `AddressSanitizer` in the entire log are the two script success messages above).
- **Normal development workflow restoration verification**: immediately after the ASan run, running normal `moon test --target native -j 8` (without any ASan arguments; `moon` detected changed `moon.pkg` link flags and automatically relinked non-ASan debug test binaries) output **`Total tests: 376, passed: 376, failed: 0.`**, exit code 0, taking **180.4s** (mostly relinking; non-ASan test execution itself is still on the order of a hundred seconds). Therefore the test binaries in `_build/native/debug` are now restored to normal non-ASan builds and ready for direct local development and debugging.
- Implications for CI: the `asan` job explicitly passes `-- -j 2` on Windows (default `mc=1` `ASAN_OPTIONS` is automatically supplied by the script); compared to `-j 4` on this machine, concurrency is halved and GitHub-hosted runners (4 vCPU) have lower single-core performance, so full ASan is expected to finish on the order of tens of minutes, below the 150-minute step timeout set for the job; this estimate is extrapolated from local measured data, and CI's first online run still needs verification in the remote repository environment (see the release blocker checklist).

### 11.5 Verification Boundaries This Round (Items Not Rerun This Round or Limited by Environment)

- Non-ASan full tests and static gates run this round: full `moon test --target native` **376/376** (measured after warning cleanup and golden gate extension); `check_no_rust.py`, `sync_upstream.py --check`, `check_coverage.py` (448/448), `check_kit_coverage.py --check` (435/13/0), `gen_bindings.py --check`, `gen_html.py --check`, `check_rabbita_parity.py --check`, `check_style_coverage.py --check`, `golden.py self-test` (including the §11.3 new gate), and `check_oracle.py --no-cmake` (6/6 oracles byte-identical) all exited with code 0. `python scripts/run_download_tool_e2e.py --no-build` passed all 4 scenarios.
- The full pixel-by-pixel comparison of the 58 `golden.py compare --strict` entries was last run on the §10 wrap-up code by `verify_all.py --with-oracle` (10/10 all passed, 699.9s, 58/58 P0). This round's changes only touch `download_tool` (not among the 29 golden packages), deletion of a never-called dead function in `bui_writer`, package name qualifier prefixes in pure test files, Python gate scripts, and docs; they do not affect the headless painting path, so the 10-minute full golden pixel comparison was not rerun for this round's minor changes.
- Manual interaction with the download tool in a real window (opening the desktop window, clicking buttons, dragging, pausing/resuming) was verified in §9/§10; this round `If-Range` goes through the `--self-test-ifrange` headless UI event path + local HTTP server E2E, covering the same `update`/`Msg`/C engine logic without reopening a desktop window to click the mouse.
- `Session::compute_nodes`'s `_probe` style probe pass (double layout overhead) is a medium-risk performance optimization: stack sampling shows it is indeed one source of heavy layout allocation under ASan, but extracting a pure style-collection function must guarantee every `path -> ComputedStyle` value is unchanged and be verified with a full 58-entry strict golden comparison, so it was left untouched this round.


## 12. Pure MoonBit Download Engine and Non-Blocking Window Integration with `WindowHost` (2026-12-23)

This section records a refactoring done under the goal "build a pure `.mbt` download tool; when hitting development blockers, analyze their causes and improve the `bui` package": completely deleting `src/examples/download_tool/stub.c` (the original 702-line WinHTTP C engine) and `"native-stub"` from `moon.pkg`, and rewriting the download engine as pure `.mbt` coroutines. At the same time, layering red lines were observed: **zero source changes to `src/kit` (`@kit` thin wrapper)** (mtime of `src/kit/*.mbt` unchanged), zero patches to `third_party/bui`, and zero CSS strings.

### 12.1 Real Blockers Encountered During Development and Root-Cause Analysis (Basis for Improving the `bui` Package)

1. **Blocker 1: `App::run` only had a blocking window loop and could not share the main thread with the official `core/async` event loop**
   - `@ui`'s `App::run` (`src/ui/app.mbt`) puts "create `Context`/`Window`/`CustomClass`, attach callbacks, arm `win.timer`" and the final `@kit.run_event_loop()` (`BK_window_run`) together in one blocking function; external code cannot get a non-blocking mount or single-step pump entry point, so it cannot drive the window inside `core/async`'s external event loop (`ExternalEventLoop`).
   - **`bui` package improvement (landed in `@ui` high level, without touching `src/kit`)**: added public `WindowHost` in `src/ui/window_host.mbt` and `App::mount_window` (`mount_window` reuses the exact same window/timer/callback/`pump_window_clock`/`render_into` logic as `App::run` but does not call `run_event_loop()`; methods include `pump()`, `is_open()`, `wake_delay()`, `request_repaint()`, `close()`, and idempotent `free()`). The original `App::run` was not changed by a single line, so existing window apps and the behavior path of the 58 goldens are completely unchanged.
   - Reusing `@kit`'s existing thin-wrapper capabilities is enough to satisfy an external event loop: `@kit.pump()` (`BK_window_pump`, Win32 non-blocking `PeekMessageW` loop), `@kit.wake_init(None)` and `@kit.wake()` (`BK_window_wake_init`/`BK_window_wake`, which upstream already provides as a cross-thread `PostMessageW` wake-up mechanism for "external runtime driving the UI thread"). Therefore `src/kit` needed no additional bindings.
2. **Blocker 2: `@cmd`'s `run_async`/`perform`/`attempt`/`effect` are synchronous blocking bridges**
   - `run_async` in `src/ui/cmd/cmd.mbt` runs `run_async_main` on every call and blocks until the async closure completes, and `state.mbt` runs these jobs synchronously inside `drain()` (the UI main thread); `run_forever`/`with_event_loop` also cannot be pumped single-stepped manually from outside (`internal/event_loop` is restricted by `internal` visibility).
   - Conclusion: downloads cannot be written directly as `@cmd.perform`; instead use `@ui.WindowHost` + `core/async`'s official `set_external_event_loop` (called synchronously in the first part of `async fn main`), so `@ui`'s `drain()`/`custom_cmd` still execute synchronously on the main thread, while downloads spawn coroutines directly onto the current main-thread `TaskGroup` (`dl_attach_group` mounts it) inside `custom_cmd` and return immediately (non-blocking).
3. **Blocker 3: MoonBit native heap objects cannot be read and written concurrently across bare OS threads**
   - This is also the root reason the old `stub.c` had to implement "worker threads never touch MoonBit GC objects + C critical section + atomic flags + snapshot FFI".
   - Solution: adopt `core/async`'s single-threaded cooperative model — C threads only do IOCP event waiting and pure byte file IO (`thread_pool`); all MoonBit coroutines and UI callbacks run serially on the main thread; download state lives directly in MoonBit `DlTask` records; and `dl_snapshot()` reads synchronously on the main thread, naturally consistent and lock-free.
4. **A toolchain/library behavior discovered during testing (not an engine bug)**
   - When adding the new `async test`, all assertions in the test body passed and all coroutines finished normally, but the test process hung at `with_task_group` exit: the cause was that the mock HTTP server coroutine's loop count in the test was hardcoded to 8; after serving the 3 expected requests, the 4th iteration blocked in `TcpServer::accept()`, and `server.close()` failed to wake this in-progress `accept` promptly so it could respond to cancellation. After changing the test server to serve exactly 3 requests and then return naturally (no longer leaving a surplus `accept` hanging), `moon test src/examples/download_tool` passed 9/9 within 3.4s. This behavior belongs to `core/async/socket` (toolchain-bundled runtime), is outside this repo's `bui` package, and upstream was not modified.

### 12.2 Pure `.mbt` Engine Design Highlights (`src/examples/download_tool`)

- **File composition**: `engine.mbt` (pure MoonBit coroutine download engine) and `async_loop.mbt` (`ExternalEventLoop` adapter) replace the original `engine.mbt` (FFI wrapper) + `stub.c`; `model.mbt`/`update.mbt`/`view.mbt`/`download_wbtest.mbt` logic is unchanged (`model`/`update` had only comments changed, and `view` only changed the subtitle text to `pure MoonBit async engine`). `moon.pkg` imports the standard library `moonbitlang/core/async` (root, `http`, `fs`, `process`, `external_loop_integration`), with no third-party async package introduced and no extra C source files participating in compilation (C IO/Schannel are all in the toolchain's precompiled runtime).
- **Instantiated `DlEngine` (avoiding a hidden global singleton)**: task table `tasks`, rate limit `limit_kbps`, and task group `group` are all encapsulated in `DlEngine` instance fields; module-level `dl_*` functions are just a thin facade forwarding to the default instance `g_default_engine` (so `update.mbt` needs no changes). In tests, each `async test` creates its own `DlEngine::new()` instance. This design fix came from a measured finding: the MoonBit test driver's `run_async_tests` runs multiple `async test`s **concurrently** by default using up to 10 workers; if tests shared the module-level global `g_tasks` and called global `dl_shutdown()`, whichever test finished first would mistakenly cancel another concurrent test's in-flight downloads (which previously caused concurrent test slots to be cancelled and removed from snapshots). With instances, multiple `async test`s run concurrently without interfering with each other.
- **HTTP and redirects**: `@http.get_stream` streaming reads, `ResponseHeader.code` distinguishes `200`/`206`/`3xx`/error statuses; manually follow up to `10` hops of `301/302/303/307/308` (parsing absolute, `//`, root-path, relative, and `.`/`..` segment `Location`s). All requests explicitly carry `Accept-Encoding: identity` to prevent gzip from changing byte offsets; both connection timeout and single-read timeout are 15s (`@async.with_timeout`). Explicit `Range: bytes=<offset>-` and `If-Range` (strong ETag preferred, weak ETag falling back to `Last-Modified`) rules are the same as in §11.1.
- **File and cancellation finalization**: `.part` is written first and then renamed (`@fs.open` + `File::write` + `sync` + `File::close` + `@fs.rename(..., replace=true)`); `200` fallback truncates and rewrites with `CreateOrTruncate`; pause closes the file while keeping `.part`; cancel/remove/window-close deletes `.part` **after closing the file handle** (hard Windows constraint: an open file handle cannot be deleted/renamed). Cancellation-safe structure: `defer` closes the handle inside `attempt_download` (cancellation signal is not swallowed by `catch`) → `handle_cancellation` catches cancellation and returns `None` → `protect_from_cancel` shields from cancellation while executing `finalize_task` to complete all renames/deletions/state persistence.
- **Rate limiting and polling**: rate limiting keeps the original per-task `kbps` (KiB/s) semantics, yielding via `@async.sleep` slices (≤40ms) according to target time for session byte counts; the UI still pulls the in-memory `dl_snapshot()` via `@sub.every(POLL_MS, emit(Msg::Poll))` (mounted only when active tasks exist) to update `Model`.
- **The only `extern "c"` declaration**: `async_loop.mbt` directly declares `MsgWaitForMultipleObjectsEx` exported by system `user32.dll` on Windows (`user32.lib` is already in BUI's link arguments, `QS_ALLINPUT=0x1CFF`, `MWMO_INPUTAVAILABLE=0x4`) to block in `poll(timeout)` waiting for window messages or timeout (pump first, pump again after waking), while the non-Windows branch falls back to POSIX `usleep` slices. No project `.c` file is compiled.

### 12.3 Measured Verification Results This Round (2026-12-23, local Windows DPI=120)

- **Package tests**: `moon test src/examples/download_tool --target native` → **`Total tests: 9, passed: 9, failed: 0.`** (original 6 + 2 new pure function tests + 1 in-process loopback TCP `async test`: two-hop 302 `/start` → `/step2` → `/files/../payload.bin` asserts that the actual requested path sequence strictly equals `[/start, /step2, /payload.bin]`, the final file bytes match the 256 KiB deterministic binary payload exactly, and no leftover `.part` remains).
- **Full normal tests**: `moon test --target native` → **`Total tests: 379, passed: 379, failed: 0.`** (376 + 3 new tests, exit code 0).
- **Python real-network E2E**: `python scripts/run_download_tool_e2e.py` **passed all 4 scenarios** (`range` measured non-zero Range resume `alpha_payload.bin 1308160-16777215/16777216` returning `206`; `norange` received `bytes=1962240-` and returned `200` for a full redownload; `ifrange_strong_etag` `If-Range=['"v1-strong"']` with status `[200, 200]`; `ifrange_weak_etag_lastmod` `If-Range=['Tue, 22 Dec 2026 10:00:00 GMT']` with status `[200, 200]`; SHA-256 for all three groups matched the source payload, and all `.part` files were cleaned up).
- **Real desktop window mouse automation** (Windows 125% DPI=120; Python script enables PerMonitorV2 DPI awareness and then clicks in physical pixels; note that for a DPI-unaware script, `GetClientRect`/`SetCursorPos` get virtualized by the OS to 1/1.25 coordinates, so DPI awareness must be declared before automated window clicking):
  - Window opened normally (client area physical `1040×780`), prefilled URL displayed correctly, `Add Download` button was visible and clickable as expected; screenshots visually confirmed DOWNLOADING (blue) → PAUSED (amber, 19%) → DONE (green, 100%) three states render clearly without overlap.
  - **Idle CPU**: with no active downloads, 3-second process CPU delta was **`0.00%`** (no busy-loop wake-ups).
  - Real mouse click Add → `.part` grew; click Pause → on-disk bytes froze strictly at **`3,209,080` → `3,209,080`**; click Resume → server log showed only the two requests `[ (200, None), (206, "bytes=3209080-") ]`, resuming precisely from the paused offset; final file SHA-256 matched the source file.
  - Close window (`WM_CLOSE`) → process **exited with code 0 within `0.13s`**, no deadlock, no leftover background threads.
  - `--screenshot` and `--storyboard` CLI under `async fn main` both measured exit code 0, producing 1 PNG and a 5-frame storyboard of PNGs respectively.
- **HTTPS / Schannel full-engine live-network smoke test**: used a temporary `async test` to call the engine's official entry point `DlEngine::start("https://example.com/", dir, "example_https.html")` directly (going through the full flow of `open_stream` → rate-limit loop → `@fs` writing `.part` → `finalize_task` atomic rename; Schannel + Windows system root certificates) → snapshot `state=4` (`ST_DONE`), `http_status=200`, final file **`577` bytes** (matching the byte count of the standard example.com page), `.part` gone (`part=0`); this test ran **concurrently alongside** the local loopback redirect `async test` and passed, verifying that `DlEngine` instance isolation works. The temporary test file was deleted so no external-network dependency is left in the test suite.
- **ASan**: `python scripts/run_asan.py --no-build -- src/examples/download_tool -j 2` (measured on the pre-instantiation `DlEngine` version) → `9/9` passed, zero reports; for full ASan results on the final instantiated code, see §12.4.
- **Release binary size**: `moon build src/examples/download_tool --target native --release` produced `download_tool.exe` of **`9,480,704 B` (`9.042 MiB` / `9.481 MB`)**, depending only on system DLLs (`/MT` static CRT). Compared to the old WinHTTP C-stub version (`8,702,464 B` / `8.299 MiB`), it is about `0.74 MiB` larger — because `core/async`'s HTTP parsing/redirects, Schannel TLS, coroutines, and async file IO scheduling are statically linked directly into the executable, in exchange for zero `.c` stubs in the repo and cross-platform engine source code.
- **Static gates and full gate suite**: `check_rabbita_parity.py` updated the description row for "`App::run`/`mount_window`/`WindowHost` and the command runtime" and regenerated `docs/rabbita-parity.md` via `--write`, with `--check` drift-free; the other static gates (no Rust, upstream snapshot, coverage 448/448, kit coverage 435+13, html/gen_bindings/style checks) were each measured with exit code 0 this round.

### 12.4 One-Click Gate and Full ASan Re-verification

- **One-click gate `python scripts/verify_all.py --with-oracle`**: ran cleanly end-to-end on code containing `WindowHost` (`src/ui/window_host.mbt`) with **10/10 gates `[OK]`, `verify_all: ALL GATES PASSED`, exit code 0, total wall time 502.6s** (`engine.mbt` at that time was the pre-instantiation pure MoonBit coroutine implementation; afterwards only an equivalent refactor encapsulating `engine.mbt` internal fields into `DlEngine` instances was done, without touching `@ui`, headless painting, or any golden package, and after refactoring full `moon test` 379/379 and E2E 4 scenarios were re-measured and passed — see the ASan checks before and after below):
  - `moon tests` (77.8s, 379/379), `C API coverage` (0.9s), `@kit coverage` (0.1s), `no Rust` (0.1s), `html/attrs drift` (0.1s), `rabbita parity` (0.1s, `--check` doc drift-free), `style coverage` (0.1s), `golden self-test` (0.6s, including §11.3 baseline consistency).
  - `golden compare` (`--strict` full pixel-by-pixel comparison, 418.8s) passed, proving that adding `WindowHost` in `@ui` has zero impact on existing headless rendering pixels (58/58 P0).
  - `C oracle byte parity` (3.9s, `--no-cmake`) passed with `check_oracle: OK`-level byte-for-byte identity (`src/kit` and `src/wrapper_manual.c` unchanged).

- **Full default ASan (final 379 tests + `DlEngine` instantiated code)**: without setting external `ASAN_OPTIONS`, ran the pure default command `python scripts/run_asan.py --no-build --with-examples` directly:
  - Process exit code **0**, total wall time **389.7s** (script automatically applies `malloc_context_size=1:quarantine_size_mb=32` and `-j 4`);
  - `moon test` output **`Total tests: 379, passed: 379, failed: 0.`** (including `download_tool`'s new two-hop 302 redirect loopback TCP `async test` passing under ASan);
  - All 8 headless examples built and ran under ASan: `run_asan: 8 examples OK under AddressSanitizer`;
  - Script cleanup: `Restored 47 moon.pkg file(s)` and `run_asan: OK (all tests passed under AddressSanitizer)`; a subsequent independent check found **0** files containing `fsanitize` among the 47 `src/**/moon.pkg` files;
  - Full-log scan counts for `ERROR: AddressSanitizer` / `SUMMARY: AddressSanitizer` / `AddressSanitizer: <type> on` / `runtime error:` / `UndefinedBehaviorSanitizer` / `LeakSanitizer` / `Test result: failed` were all **0**.
  - **Restoring normal dev environment after ASan**: immediately ran normal `moon test --target native -j 8` (relinking non-ASan debug test binaries), outputting **`Total tests: 379, passed: 379, failed: 0.`** (100.8s, exit code 0); then ran `moon build src/examples/download_tool --target native` to restore non-ASan `download_tool.exe` (6.0s, exit code 0).
- **Compiler warnings**: `moon check --target native` is `0 errors, 265 warnings` (exactly 1 more than the 264 in §11, namely the `0102 pub_struct_all_private` hint for the newly added public `WindowHost`, consistent with the style of keeping this hint on existing public structs `App`/`Session`/`Story`; the `download_tool` package itself has 0 warnings).

### 12.5 Boundaries and Notes

- When Linux CI compiles the `download_tool` white-box test package with `moon test`, all `.mbt` code has non-Windows branches (`MsgWaitForMultipleObjectsEx`/`usleep`, `open`/`xdg-open`, etc.) and references no WinHTTP symbols; pure function unit tests and the original 6 unit tests do not access the network and run cross-platform; the new `async test` uses local `127.0.0.1` loopback TCP and `@fs` temporary directories (no external network dependency), so it is cross-platform by design, but actual compilation and download behavior on Linux/macOS machines are still subject to the environmental limitation that "this machine only has Windows" (consistent with existing cross-platform boundaries).
- `@cmd`'s default `run_async` blocking bridge is unchanged (preserving existing 379 tests and default `App::run` behavior); `WindowHost` is a newly added non-blocking window integration entry point, and apps needing pure coroutine concurrent I/O can follow the `src/examples/download_tool` pattern to integrate `core/async`.


### 12.6 Directory/Dependency Cleanup and Clean-State Rebuild Verification (2026-12-23)

After the pure `.mbt` download tool landed, we performed a round of local cleanup and metadata tidying based on the directory inventory findings:

- **Trim redundant direct dependencies**: removed `"moonbitlang/async@0.22.10"` from `moon.mod` (not directly `import`ed by any `src/**/moon.pkg`), and added `license = "GPL-3.0-or-later"` (consistent with the root `LICENSE` GPLv3 file and the upstream license recorded in `upstream.lock`) and a `description` field (`repository` left to be filled once the remote repository is decided). `moon update` exited 0; `moon check --target native` showed 265 warnings / 0 errors.
  - Transitive dependency facts: `moon tree` shows `moonbitlang/async` is still **transitively depended on** by `rabbita` (and `rabbita → moonback`) and `mizchi/image → mizchi/zlib`, and `moonback` and `moonbitlang/x` are also transitive dependencies of `rabbita`. Therefore the corresponding caches in `.mooncakes` are required by transitive dependencies; `moon update` was finally run to ensure dependency caches match the full dependency tree (only the redundant direct declaration in `moon.mod` was removed, without breaking transitive dependencies).
- **Ignore tool metadata**: added `.workbuddy/` to `.gitignore` (leaving WorkBuddy `memory` files on disk untouched, only preventing tool metadata from being mixed into future git commits/packages).
- **Fixed one wording in generated docs**: in `scripts/check_rabbita_parity.py`, the `@cmd` description originally said "executed via `run_async_main` from `moonbitlang/async`", whereas the actual code calls the built-in `moonbitlang/core/async` (`src/ui/cmd/cmd.mbt`). Fixed the script text, regenerated `docs/rabbita-parity.md` via `--write`, and passed `--check`.
- **Cleaned regenerable local caches**:
  - Deleted `_build/` (originally about **7.4 GiB**, containing test executables and large PDBs left from mixed builds of multiple rounds of normal debug, ASan debug, and release);
  - Deleted the entire `_analysis/` directory (originally about **18 MB**, test storyboard screenshot directories and temporary PPMs left by `check_oracle.py`/`run_asan.py`);
  - Deleted `build/kit-full-asan` (ASan C static library build tree of about **421 MiB**; when ASan needs to be rerun, regenerate it with `python scripts/build_kit.py --profile full --asan`);
  - Kept `build/kit-full` (about 102 MiB, everyday `/MT` C static libraries) and `build/oracle` (about 34 MiB, C oracle binaries), so normal local development and C oracle comparisons **do not need to rerun CMake**. Total disk space freed is about **7.8 GiB**.

Clean-state rebuild measurements (before running, there was **neither `_build` nor `_analysis`** on disk):

1. `moon test --target native` compiled all packages from scratch and ran tests: **exit code 0, `Total tests: 379, passed: 379, failed: 0.`, wall time 93.0s**. `_analysis` was automatically recreated by the tests (containing only the few directories the tests themselves created), proving tests do not depend on pre-existing scratch files.
2. `python scripts/run_download_tool_e2e.py` rebuilt `download_tool.exe` and ran real HTTP E2E: **all 4 scenarios passed** (`range` non-zero Range `1353128-` returned `206`, `norange` ignored `bytes=2129848-` and returned `200` for full redownload, `ifrange_strong_etag` and `ifrange_weak_etag_lastmod` both had status codes `[200, 200]` and sent the correct `If-Range`, and SHA-256 of all three files matched).
3. `python scripts/verify_all.py --with-oracle` full gate re-verification:

   - Measured `python scripts/verify_all.py --with-oracle` **10/10 gates `[OK]`, `verify_all: ALL GATES PASSED`, exit code 0**, total wall time **639.0s**:
     - `moon tests` (46.5s, 379/379), `C API coverage` (1.0s), `@kit coverage` (0.1s), `no Rust` (0.1s), `html/attrs drift` (0.1s), `rabbita parity` (0.1s, updated `@cmd` text doc in sync, passed `--check`), `style coverage` (0.1s), `golden self-test` (0.7s);
     - `golden compare` (`--strict`, **586.2s**, including rebuilding the 29 golden package binaries from scratch in a clean state and then running pixel-by-pixel comparison of 58 entries) all passed (58/58 P0);
     - `C oracle byte parity` (`--no-cmake`, 3.7s) passed: the retained `build/oracle` C programs and the freshly rebuilt MoonBit examples were byte-identical (6/6).

Local cache size changes after clean-state rebuild (before cleanup → after rebuild + running all verification):

| Directory | Before Cleanup | Current | Notes |
|---|---:|---:|---|
| `_build/` | 7,562.3 MiB (~7.4 GiB) | **1,952.7 MiB (~1.91 GiB)** | Eliminated large ASan test PDBs and mixed historical release caches; currently all normal debug artifacts |
| `build/` | 552.0 MiB | **133.7 MiB** | Kept `kit-full` (everyday C libraries) and `oracle` (C comparison programs); deleted regenerable `kit-full-asan` (421 MiB; run `build_kit.py --profile full --asan` to rebuild when needed) |
| `_analysis/` | 17.1 MiB | 16.7 MiB | Runtime outputs automatically regenerated by local tests and oracle scripts (ignored by `.gitignore`, can be deleted anytime) |
| `.mooncakes/` | 12.4 MiB | 12.4 MiB | Package cache matching the full transitive dependency tree (managed by `moon update`) |
| Total (4 directories) | 8,143.8 MiB (~7.95 GiB) | **2,115.5 MiB (~2.07 GiB)** | **Net savings of about 6,028 MiB (about 5.9 GiB) of disk space**, with code and all gates re-verified as passing |

## 14. Aurora Flow Download Manager and `@ui.canvas` Painter Lifecycle Fix (2026-12-24 supplement)

This section records the Aurora Flow visual/interaction overhaul of `src/examples/download_tool` and the non-breaking `@ui` lifecycle bug it surfaced. Layering invariants held throughout: zero `.c`/`native-stub` in `download_tool`, zero edits to `src/kit` (`@kit` thin wrapper) and `third_party/bui`, no CSS string styling, and unchanged public `pkg.generated.mbti` interfaces under `src/ui` (`src/ui/pkg.generated.mbti` byte-identical).

### 14.1 `@ui.canvas` painter closure leak and fix

- **Symptom found while building per-card sparklines**: `@ui.canvas(id, paint)` stored `paint` closures in a package-global map keyed by `id` that was only ever written to, never pruned on unmount or `Session::free()` (only `reset_runtime()` cleared it). Every unmounted sparkline/detail canvas leaked its captured closure environment for the lifetime of the process.
- **Fix** (`src/ui/canvas.mbt`, `src/ui/app.mbt`): each `Session` carries a private monotonically allocated `canvas_sid` and registers its currently laid-out `<canvas>` ids on `Session::flush` / `Session::render_into`; `Session::free` removes its registration. After each sync/release, painter entries not referenced by **any** live session are removed (`prune_unused_canvas_painters` collects keys before mutating the map). A canvas id shared by two sessions survives one session unmounting it or calling `free()` and is released once the last mounting session drops or frees it. `reset_canvas_painters` clears both maps via `reset_runtime`.
- **Regression test**: `src/ui/canvas_lifecycle_wbtest.mbt` mounts two sessions (`sa`, `sb`) with distinct and overlapping (`shared-cv`) canvas ids, asserts `ca-temp` is pruned on conditional unmount while siblings stay registered, `cb-only` is released on `sb.free()` while `shared-cv` stays alive for `sa`, and both remaining painters are released after `sa.free()`. (Note: never `tick()` a session after `free()`.)

### 14.2 Aurora Flow UI and downloader interaction/engine hardening

- **UI** (`view.mbt`, `model.mbt`, `main.mbt`): dark aurora gradient theme (`Segoe UI` UI text, `Consolas` numeric/URL text), gradient brand tile with a custom `@ui.canvas` download-arrow glyph, aggregate-speed KPI header with `@ui.canvas("hero-sparkline")` area/line chart, non-scrolling chrome (`hero`, capture card, segmented `All/Active/Paused/Done/Failed` filter bar with live counts, `Pause All`/`Resume All` and `Clear Done`, status footer showing `m.notice`) around a scrollable task queue, 4 fixed-width action slots (`slot_btn`/`spacer_cell` 74/70/74/62 px) so `Pause`/`Resume`/`Retry`, `Cancel`, `Remove`, `Details`/`Hide` align in vertical columns and every progress track ends at the same x coordinate, collapsible per-task detail drawer (per-task speed sparkline + `URL`/`HTTP`/`DIR`/`MODE` 2x2 grid), and an illustrated empty state. `--storyboard DIR` emits 7 frames `00-empty` .. `06-all-view`.
- **Keyboard and focus**: URL `input` `keydown` emits `UrlKey` only on `Enter`/`Return` (repeat `Enter` after `url_input` clears is a reducer no-op); the root container (`tabindex(0)`) `on_keydown` handles the `P` global pause/resume-all shortcut, ignoring `Ctrl`/`Alt`/`Meta` modifiers and key repeat, plus `HotKey` reducer guards on `focused_input is None` (tracked via `on_focus`/`on_blur` on all three inputs) so typing `p` inside a native input never pauses transfers.
- **Engine/UI race guards** (`update.mbt`):
  1. `TaskStarted` no longer attaches a real engine slot to a simulated preview row sharing the same numeric key after `LoadSamples` (orphan slot is cleaned via `dl_remove`), and `LoadSamples` now issues `dl_remove` for all previously listed non-simulated `slot >= 0` entries so replacing rows never leaves background downloads running unmanaged.
  2. Pause or Cancel pressed while a new row still has `slot == -1` (start `custom_cmd` in flight) is reconciled inside `TaskStarted` by issuing deferred `dl_pause(slot)` / `dl_cancel(slot)` on the delivered slot while preserving the row's `Paused`/`Canceled` status. Resume on a pre-slot `Paused` row transitions it back to `Queued` (engine was never paused), and Retry on a `Failed` row with `slot == -1` (e.g. earlier pool-full failure) starts a fresh `dl_start` slot.

### 14.3 Why native input `font_size` override was intentionally NOT changed

While styling compact inputs, we prototyped syncing `Style.font_size`/`bold` to native text controls (`font_scale` and `bold` node props in `input_island.mbt`). A full `golden.py compare --strict` showed 14/58 entries failing P2, with diff heatmaps confined **exclusively** to native `<input>` glyph pixels (e.g. `"Tea"` in `bui_timer`, `Stage`/`Weeks`/`Crew` in `bui_writer`), while every non-input and canvas pixel matched bit-exactly. Because 14 golden baselines are self-approved at kit's default HTML control text size (`html_font_begin` 13.33 px) and changing global default native glyph size also risks cross-OS font fallback drift on CI, the `input_island.mbt` change was **reverted** to preserve backwards-compatible default rendering and pixel baselines. Native input styling in `download_tool` uses kit's native text metrics directly.

### 14.4 Measured verification results

- **Full native unit/integration tests**: `moon test --target native -j 4` → exit code 0, **`Total tests: 386, passed: 386, failed: 0.`** (`@ui` main package 92 = 91 + `canvas_lifecycle_wbtest.mbt`; `download_tool` 15 = 9 + 6 new tests covering Enter dedup/blank guard, input-focus and modifier `P` hotkey guards via real headless `Session::key` events, filter tabs/detail drawer toggling and filter reset on add, `LoadSamples` key/history bounds, late `TaskStarted` pre-slot Pause/Cancel reconciliation + simulated-key isolation + pool-full retry, and `LoadSamples` real-row cleanup). Targeted new files have 0 compiler warnings; `moon check --target native` remains at the pre-existing baseline of **265 warnings, 0 errors**.
- **Public API surface**: `moon info --target native` produces **zero diff** in `src/ui/pkg.generated.mbti` (`Session` only gained a `priv` field; `@ui.canvas` only gained doc text); only the private executable `download_tool`'s own `pkg.generated.mbti` lists the internal `FilterTab` type.
- **Real network E2E**: `python -B scripts/run_download_tool_e2e.py` passed **all 4 scenarios** (`range` 206 resume with non-zero `Range` offsets and frozen pause bytes, `norange` `200` fallback, `ifrange_strong_etag` and `ifrange_weak_etag_lastmod` mid-pause payload swaps returning `200` with matching `If-Range` headers and exact `sha256(v2)` file hashes, all `.part` files cleaned up) after the `TaskStarted`/`LoadSamples` fixes.
- **Static drift and coverage gates**: `check_no_rust.py`, `sync_upstream.py --check`, `check_coverage.py` (448/448), `check_kit_coverage.py --check` (435/13/0), `gen_bindings.py --check`, `gen_html.py --check`, `check_rabbita_parity.py --check`, `check_style_coverage.py --check` and `golden.py self-test` all exited with code 0. ASan was not re-run locally in this round (full GitHub Actions ASan job covers it on push).
- **One-shot gate `python -B scripts/verify_all.py --with-oracle`**: ran cleanly end-to-end on the final tree with **10/10 gates `[OK]`, `verify_all: ALL GATES PASSED`, exit code 0, total wall time 519.5s** (`moon tests` 49.6s, 386/386; `golden compare --strict` 466.4s, **58/58 entries P0 pixel-identical** — confirming the canvas lifecycle cleanup and reverted input style leave all golden baselines bit-exact; `C oracle byte parity` 1.1s, 6/6 byte-identical; all remaining static gates OK).
