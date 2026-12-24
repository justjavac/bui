# Maintainer guide for `bui`

This file holds the project's maintenance conventions for contributors and AI coding agents. The root [README.md](README.md) is intentionally end-user facing; do not move maintenance rules, release checklists or internal gate instructions into it.

## 1. Package architecture and layering (hard rules)

Module name: `justjavac/bui` (`moon.mod` sets `source = "src"`, `preferred_target = "native"`, `supported_targets = "native"`). Dependency direction flows strictly bottom-up:

1. **`@bui` (`src/` root, package `justjavac/bui`) — 1:1 C bindings.**
   - Complete 448/448 C symbol bindings: generated declarations (`ffi_gen.mbt`, `bindings_gen.mbt`, `structs_gen.mbt`, `constants_gen.mbt`, `wrapper_gen.c`) plus handwritten helpers (`manual_*.mbt`, `runtime.mbt`, `wrapper_manual.c`, `src/bui_common.h`).
   - Opaque handle types carry explicit ownership semantics (`is_owned()`, `*_free` releases owned handles and is a no-op on borrowed ones; `*_opt` converts NULL handles to `None`).
2. **`@kit` (`src/kit/`, package `justjavac/bui/kit`) — shallow, ready-to-use wrapper.**
   - Direct, ergonomic wrappers over BUI kit C objects: `Node`, `Context`, `Window`, `Raster`, `Canvas`, `CustomClass`, `Effect`, `Motion`, etc. Designed to be used directly without TEA.
   - **`@kit` stays thin**: no `native-stub` in `src/kit/moon.pkg`, no direct `extern "c"` declarations inside `src/kit` (call `@bui` functions instead), and no high-level TEA/virtual-DOM framework code in `@kit`.
   - Escape hatch: wrappers expose `.raw()` / underlying handles to drop down to `@bui`.
3. **`@ui` (`src/ui/`, package `justjavac/bui/ui`) — high-level Rabbita-style TEA framework.**
   - `App`/`Session` (`app.mbt`, `window_host.mbt`), runtime (`state.mbt`, `runtime.mbt`), reactive `Val` (`val.mbt`, `val_gen.mbt`), painting (`paint_fx.mbt`, `paint_p5.mbt`), input islands (`input_island.mbt`).
   - Subpackages: `@cmd` (`src/ui/cmd`), `@sub` (`src/ui/sub`), `@common` (`src/ui/common`), `@html` (`src/ui/html`), `@style` (`src/ui/style`).
   - Styling uses the typed `Style` builder (`ComputedStyle` bridged to `mizchi/css` and `crater-layout` in `src/ui/style/bridge.mbt`).
4. **`@ext` (`src/ext/`, package `justjavac/bui/ext`) — native extensions.**
   - Native widget islands (`IslandHost`/`NativeControl`), `Canvas` display lists, `ShaderEffect`/`Fx` and render targets, docking `Screen`, desktop `Shell`/tray/file dialogs. Built on `@kit`/`@bui`, used by `@ui` for native controls.

Never invert dependencies (e.g. never make `@kit` or `@bui` depend on `@ui`). Keep low-level fixes in the layer that owns them.

## 2. Non-negotiable invariants

- **Zero Rust**: no `.rs` files, `Cargo.toml`/`Cargo.lock`, Rust toolchains or `cargo` steps anywhere in delivered source, scripts or CI. Verify with `python -B scripts/check_no_rust.py`.
- **Portable C stubs (GCC 14 treats pointer-type mismatches as errors)**: match header callback signatures exactly in `src/wrapper_manual.c` and `stub.c` files (e.g. `BK_window_wake_init` takes `void (*)(void)` — adapt via a `void` shim, never pass an `int`-returning function pointer). Put feature-test macros (`#define _POSIX_C_SOURCE 200809L` under `#ifndef _WIN32`) and `<time.h>` at the very top of C files before any other `#include` so `clock_gettime`/`CLOCK_MONOTONIC` are exposed under strict `-std=` flags. Oracle C linking lives in `oracle/CMakeLists.txt` using `find_library` (works for both Ninja `<sub>/bui_foo.lib` and MSBuild `<sub>/Release/bui_foo.lib` layouts) and Linux `--start-group`/`stdc++` (never hardcode `Release/` paths there).
- **Upstream C snapshot is never patched (K10)**: `third_party/bui/` is a curated, Rust-free allowlist snapshot of upstream BUI pinned by `upstream.lock` (header sha256 + `file_count` + aggregate `snapshot_sha256` over all 1809 snapshot files). Never hand-edit files inside `third_party/bui`. When adapting C behavior, use `src/wrapper_manual.c` (`mbx_*`/`shim_*` wrappers) or MoonBit-side code. Verify with `python -B scripts/sync_upstream.py --check` (content-hash verified; included in `verify_all.py` and CI).
- **No CSS string DSL**: use typed `Style` builders and typed `@html` parameters. Do not add a `<style>`/`style_tag` element or a raw CSS string mini-language (`style_tag` is a documented exclusion in `check_rabbita_parity.py`).
- **Never hand-edit generated files**: edit their generator and regenerate, then verify `--check` passes.

| Generated file(s) | Generator script | Regenerate | Drift check |
|---|---|---|---|
| `src/wrapper_gen.c`, `src/ffi_gen.mbt`, `src/bindings_gen.mbt`, `src/structs_gen.mbt`, `src/constants_gen.mbt` | `scripts/gen_bindings.py` (+ `scripts/structs_spec.json`, `scripts/api_spec.json`; `extract_structs.py` refreshes `structs_spec.json`) | `python -B scripts/gen_bindings.py` | `python -B scripts/gen_bindings.py --check` (read-only, no mtime touch); `python -B scripts/extract_structs.py --check` for `structs_spec.json` |
| `src/ui/html/elements_gen.mbt`, `src/ui/html/attrs_gen.mbt` | `scripts/gen_html.py` (from `scripts/rabbita_html.mbti`) | `python -B scripts/gen_html.py` | `python -B scripts/gen_html.py --check` |
| `src/ui/val_gen.mbt` | `scripts/gen_val.py` | `python -B scripts/gen_val.py` | `moon info` + `gen` reproducibility (`val_gen.mbt` byte-identical) |
| `docs/kit-coverage.md` | `scripts/check_kit_coverage.py` | `python -B scripts/check_kit_coverage.py --write` | `python -B scripts/check_kit_coverage.py --check` |
| `docs/rabbita-parity.md` | `scripts/check_rabbita_parity.py` | `python -B scripts/check_rabbita_parity.py --write` | `python -B scripts/check_rabbita_parity.py --check` |
| `docs/style-reference.md` | `scripts/check_style_coverage.py` | `python -B scripts/check_style_coverage.py --write` | `python -B scripts/check_style_coverage.py --check` |
| `**/pkg.generated.mbti` | MoonBit toolchain (`moon info`) | `moon info --target native` | `.mbti` diff review (`git diff`) |

Generated `.mbt` docstrings come from the generator scripts — do not hand-edit doc comments in `*_gen.mbt` files.

## 3. Documentation, comments and `README.mbt.md` conventions

- **English everywhere**: all Markdown documents, `README.mbt.md` files, `///` doc comments, inline code comments (`//`, `#`, `/* */`), commit messages, tags and release notes must be written in English. String literals in code are **not** comments — never translate user-facing UI strings or test fixture strings unless deliberately changing behavior and tests.
- **Root `README.md`** is end-user facing: what `bui` is, package layers, how to build/run apps, examples and reference links, platform notes, license. Do **not** put maintainer rules, gate instructions, release workflows or historical implementation logs in it. Put maintainer conventions in this `AGENTS.md`.
- **Public API doc comments**: every `pub fn`/`pub async fn`, `pub`/`pub(all)`/`pub(open)` struct/enum/trait/suberror/type, public const/let, `pub using` re-export, public struct field (non-`priv` field in a public struct) and public enum variant should have a clear, accurate English `///` doc comment:
  - Place `///` directly above the declaration (or above its `#derive`/`#alias`/`#deprecated` attributes with no blank line; `///|` is a block separator, not doc text). Inside struct bodies and enum variant lists use plain `///` without `///|`.
  - Describe semantics, units (pixels vs percentages: `Dim::Percent`/`Dim::pct` take `0..100`, `line_height` is a multiplier, opacity `0..1`, `ClipPath` inset in pixels) and ownership (`borrowed` vs `owned` handles, `on_close` returns `true` to allow close / `false` to keep window open — `0` keeps open in C).
  - Add short examples where they genuinely help. Use ```` ```mbt nocheck ```` for illustrative examples so you do not silently add fragile doctests to `moon test`.
  - Run `moon info --target native` after changing public declarations or doc comments so `pkg.generated.mbti` stays current and review `git diff` on `.mbti` to confirm **no unintended signature changes**.
- **`README.mbt.md` placement and style**:
  - One `README.mbt.md` at the repository root and one in **every directory containing a `moon.pkg`** (all package directories under `src/`).
  - Keep each short and practical: what the package does, main types/functions, one usage example and where to look next. Preferred shape is ~25–45 lines: one-sentence scope → 4–6 short bullets of core usage rules (do **not** paste long semicolon-chained lists of every method name or internal plumbing types — point to `pkg.generated.mbti` or the `docs/*.md` reference instead) → one self-contained `fn` example (no bare top-level `let`, never use invalid `let Some(...) else` syntax; prefer `.unwrap()` or `match`) → at most 2–4 short links. Demos/examples follow the compact `Run` / `Headless` / `Controls` layout.
  - **No installation or build-from-source instructions** in `README.mbt.md` (no CMake/`build_kit.py` setup steps, no "Prerequisites to install"). Explaining `moon run` commands and CLI flags of an executable package is usage and is welcome.
  - Fence types in `README.mbt.md`:
    - ```` ```mbt check ```` blocks **are compiled and run as doctests by `moon test`** (and add to the reported test count). Only add them if the snippet passes `moon test`.
    - ```` ```mbt nocheck ```` and ```` ```sh ```` blocks are **not** executed by `moon test` — prefer these for package usage examples.
- **Moon check false-positive traps (do not blind-fix)**:
  - `moon check` `unused_package` and `Unused trait implementation` (`unused_trait_bound` / unused `Eq` on `#derive(Eq)`) do **not** count test files (`*_test.mbt`, `*_wbtest.mbt`) — imports used only in tests and `Eq` instances used only for `==` in `wbtest` files are real and must be kept.
  - `moon fmt <single-file>` formats the **entire package directory** containing that file. Do not run `moon fmt` blindly on packages containing generated files unless you immediately re-run their generator to restore byte-identical generated output (`gen_html.py`/`gen_bindings.py --check` must still pass).

### Agent skills (`skills/`)

`skills/` holds installable agent skills (`skills/<name>/SKILL.md`, optional `skills/<name>/references/*.md`, and the index `skills/README.md`). Keep these conventions when adding or editing them:

- **English everywhere**, including frontmatter `description` fields (keep every `.md` file under `skills/` free of Chinese characters, unlike bilingual descriptions in other repos — this repository's language rule applies to skill descriptions too).
- Valid YAML frontmatter: `name` equal to directory name, `description` as folded block scalar (`>-`) stating triggers (not a feature dump), `license: GPL-3.0-or-later`.
- Workflow + verification commands + pitfall table format; do not copy large API tables out of `docs/*.md` or `pkg.generated.mbti` (link to them instead). Optional `references/` files are for deeper detail referenced by relative links from `SKILL.md`.
- Every MoonBit snippet in a skill must compile against the real packages (verify in a scratch external `moon.work` package with `--print-flags` link flags, then remove scratch files). Never teach patterns that violate §1–§3 (no CSS string styling, no `native-stub`/`extern "c"` in `src/kit`, no edits to `third_party/bui` or `*_gen.mbt`).
- `npx skills` local installs (`.agents/`, `.claude/`, `skills-lock.json`) are gitignored — never commit installed skill copies.

## 4. Build, test and verification workflow

Run everything from the repository root. Use `python` with `-B` (`python -B ...`) so `__pycache__/` is never written. On Windows Git Bash, keep Python snippets small (<10 KB inline); write larger helper scripts to a file and run them with `python -B` (avoid backslash escape corruption in heredocs — use `Edit` or `chr(92)`/`bytes([...])`).

### Local prerequisites and first-time setup

- Toolchain: MoonBit with native target (`moon`), CMake >= 3.20, C/C++ compiler (Visual Studio 2022 MSVC on Windows, gcc/clang + Ninja + X11 dev headers on Linux).
- Build normal C kit static libraries and generate native link flags:

  ```bash
  python -B scripts/build_kit.py --profile full --target bui_kit bui_api bui_gpu bui_core
  python -B scripts/gen_link_config.py --write
  moon update
  ```

- **`src/wrapper.c` mtime controls C stub rebuilds**: `wrapper.c` `#include`s `wrapper_gen.c`, `wrapper_manual.c` and `bui_common.h`, but `moon` only tracks `wrapper.c` itself for native-stub rebuilds (not `#include`d files). After editing `src/wrapper_manual.c` or `src/bui_common.h` locally, run `touch src/wrapper.c` before `moon build`/`moon test` so `_build`'s `libbui.lib` picks up new/changed C symbols (CI clean builds are unaffected). `gen_bindings.py` already touches `wrapper.c` on `--write`.
- `gen_link_config.py --write` manages the `// BEGIN gen-link-config` / `// END gen-link-config` blocks and `src/moon.pkg`. It preserves existing `native-stub` lists (`src/demos/support`, `src/wrapper.c` etc.) and writes machine-local `cc-link-flags` library paths — re-run it when moving directories or after CMake rebuilds. Never hand-edit link blocks.
- **`src/moon.pkg` `stub-cc-flags` must stay portable**: `wrapper.c` is a `native-stub` of package `justjavac/bui` and **is compiled on downstream consumers' machines**, where `cl`/`cc` is invoked with cwd = consumer workspace root (not `bui`'s directory). `gen_link_config.py` therefore generates `stub_flags` from `stub_include_dirs()` — relative candidate `-I` paths covering repo root (`third_party/bui/...`), standard mooncakes cache (`.mooncakes/justjavac/bui/...` plus `../`/`../../` fallbacks for app subdirectories) and nested/sibling `bui/` checkouts (compilers ignore nonexistent `-I` dirs). Never replace `stub-cc-flags` with hardcoded absolute `/ID:/...` paths. Consumers only need `cc-link-flags` in their own executable/test `moon.pkg` (`gen_link_config.py --print-flags` is read-only and prints those exact flags).

### Publishing to mooncakes (`moon publish`)

- Use root **`.moonignore`** (not `moon.mod` `exclude`/`include`, which the toolchain rejects or deprecates in favor of `.moonignore`) to keep the mooncakes archive lean and self-contained. Remember: **`.moonignore` replaces, not merges with, `.gitignore` in the same directory** — keep the build/cache ignore entries (`_build/`, `build/`, `.mooncakes/`, `_analysis/`, `upstream_bui/`, `__pycache__/`, `*.lib`, `*.exe`, etc.) listed in `.moonignore` or build artifacts will get packed. `.moonignore` intentionally excludes `goldens/` (~101 MB of PNG baselines), `PLAN.md` and `KIT_PLAN.md` (keeps zip ~10 MB) while keeping `src/`, `third_party/bui/` (C sources, headers, `CMakeLists.txt`, `features.json`, `LICENSE`, `THIRD_PARTY_NOTICES.md`) and `scripts/` so consumers can build the four C libraries from `.mooncakes/justjavac/bui`.
- Always inspect `moon package --list` and `moon publish --dry-run` before a real upload, and confirm the zip does **not** contain `goldens`, `build/`, `_build/`, `.mooncakes/` (check with a small Python `zipfile` listing).
- **mooncakes versions are immutable**: never attempt to republish an existing `version` — bump `version` in `moon.mod` (e.g. `0.1.1`) and use matching Git tag `v<version>`. `moon.mod` strict-rejects unknown keys (`homepage`, `exclude`, etc. are not valid keys; valid metadata keys are `name`, `version`, `description`, `repository`, `license`, `readme`, `keywords`, `preferred_target`, `supported_targets`, `source`, `import`, `private`).
- Release flow: commit & push `main` (English commit message), run `moon publish --dry-run` then `moon publish` from repo root (mooncakes auth via `moon whoami`/`moon login`, account `justjavac`), verify `moon view justjavac/bui` and install into a fresh external test module (`moon add justjavac/bui` → build C libs in `.mooncakes/justjavac/bui` → `gen_link_config.py --print-flags` → `moon test` green). Then push annotated tag `v<version>` so CI creates GitHub Release `bui v<version>` and uploads `download_tool-v<version>-windows-x86_64.zip`. GitHub repository `homepage` points to `https://mooncakes.io/packages/justjavac/bui` while `moon.mod` `repository` is the canonical `https://github.com/justjavac/bui`.
- Windows CMake generator: `build_kit.py --generator auto` (default) resolves MSVC via `vswhere` and imports `PATH`/`INCLUDE`/`LIB` directly from the `VC/Tools/MSVC/<ver>` and `Windows Kits/10` directory layouts (never rely on calling `vcvars64.bat` from non-interactive shells). It prefers `Ninja` (passes `-DCMAKE_BUILD_TYPE=Release`, no MSBuild `/m`, `.lib` files under `<build_dir>/<sub>/`) and falls back to a `vswhere`-derived Visual Studio generator only when Ninja is unavailable. `check_oracle.py` uses the same setup helper, and `run_asan.py` finds ASan `.lib` files recursively (do not hardcode `Release/` subdirectories — Ninja single-config builds do not create them). Keep `.gitattributes` LF normalization so Windows CI checkouts pass `--check` byte comparisons.
- Built example executables: locate `moon build` outputs by direct path first and recursive search under `_build/native/debug/build` as fallback (like `golden.py` `find_exe`), never a single hardcoded path — different MoonBit CLI builds (e.g. `0.1.20261218` installed via `unix.sh` on Linux CI vs `latest` zip on Windows) place artifacts under different `build/...` prefixes. Match **both** `name` and `name.exe` regardless of host OS: `moon 0.1.20261218` on Linux writes its native binary as `<name>.exe` (visible in the `Artifacts:` line of `moon build` stdout). Keep `PYTHONUNBUFFERED`/flushed prints in Python CI wrappers so buffered stdout does not hide live progress timestamps.

### Standard gates (must all pass before pushing)

```bash
moon check --target native
moon test --target native                    # baseline: 407 tests (incl. src/kit/README.mbt.md doctest)
moon info --target native                    # regenerate .mbti, check git diff has no unintended API changes

python -B scripts/check_no_rust.py
python -B scripts/sync_upstream.py --check
python -B scripts/check_coverage.py          # 448/448 C functions
python -B scripts/check_kit_coverage.py --check
python -B scripts/gen_bindings.py --check
python -B scripts/gen_html.py --check
python -B scripts/check_rabbita_parity.py --check
python -B scripts/check_style_coverage.py --check
python -B scripts/golden.py self-test
python -B scripts/check_oracle.py            # first full CMake oracle build; --no-cmake afterwards
```

- **One-shot runner**: `python -B scripts/verify_all.py [--with-oracle] [--with-asan]`:
  - Default runs **10 gates**: `moon tests`, C API coverage, `@kit coverage`, `no Rust`, `upstream snapshot` (`sync_upstream.py --check`, verifies `upstream.lock` hashes/aggregate digest against `third_party/bui`), `html/attrs drift`, `rabbita parity`, `style coverage`, `golden self-test`, `golden compare --strict`.
  - `--with-oracle` adds C oracle byte parity (**11 gates**; runs `check_oracle.py --no-cmake`, needs `build/oracle` binaries from an earlier full `check_oracle.py`). `--with-asan` snapshots `moon.pkg` before running and restores the exact snapshot in `finally`.
  - `--with-asan` adds ASan tests + 8 examples (`run_asan.py --no-build --with-examples -- -j 4`). Per-gate timeout is 3600s (`TimeoutExpired` fails that gate and continues; a `finally` check restores normal `moon.pkg` if an interrupted ASan run left `fsanitize` flags).
- **Download tool E2E**: `python -B scripts/run_download_tool_e2e.py` (builds `download_tool` debug exe unless `--no-build` is passed and runs **4 scenarios**: `range` 206, `norange` 200 fallback, and two `If-Range` mid-pause payload-swap cases with strong ETag and weak-ETag→`Last-Modified` validators, all SHA-256 verified against traps). All 4 must pass after touching `src/examples/download_tool`.

## 5. Headless determinism and golden baseline rules

- **Virtual clock only**: `Model`/`update`/`view`/`story` must use `@demos.now()` and `Session::tick(ms)` — never `wall_ms()` or OS time/randomness. `wall_ms()` is only for wall-time budget guards inside test harness loops. Unseeded randomness is forbidden in view/story (use deterministic hashes like `fract(k * 0.618034 + phase)`).
- **Deterministic ordering**: never emit visible lists or paint order from unsorted `Map`/`Set` iteration. Sort keys first (strings via `@demos.str_cmp`/`str_less` — core `String` `<` is shortlex, not UTF-8 lexicographic).
- **Performance and correctness rules for headless tests**:
  - Never call `session.pixels()` inside a per-pixel loop (it copies and alpha-pads the full framebuffer each call) — hoist it out.
  - `Session::tick(ms)` advances the clock once and flushes once. Use one large `s.tick(59000)` for long waits rather than hundreds of tiny ticks, and write model timers as `now_s >= due_at` single-pass settlement. Note `Story::shot` calls `session.flush()` once more.
  - Form submit inputs bind either `on_change` or `keydown` Return, not both (native Enter triggers `on_change`). Suppress single-letter global hotkeys while native text input is focused using `on_focus`/`on_blur` plus `mousedown` tracking (focus path can linger after Return).
  - Programmatic native checkbox/range/select changes must go through silent `set_num("value")` (no `on_change` echo).
  - `ClipPath::inset` numbers are **pixels** (`polygon`/`circle` use percentages).
- **Golden baseline policy**:
  - `goldens/` contains **self-approved** static baselines captured on **Windows system fonts + software raster** (CI and repo never run upstream Rust demos).
  - `golden.py compare --strict` requires **P0 (0 pixel diff)**, which also proves cross-process byte determinism. Without `--strict`, `compare` allows P1 tolerance (`≤8/255` channel delta, `≤0.1%` pixels, SSIM `≥0.995`) and writes diff images to `_analysis/golden_diff/` on P2.
  - **Never re-capture baselines to silence an unexplained regression.** Investigate diffs first. When a visual change is intentional, update deliberately with `python -B scripts/golden.py capture --demo NAME --package PATH --mode ... --size WxH` and review the PNG diff together with `manifest.json`.
  - `golden.py self-test` also enforces baseline consistency (manifest sha256, PNG IHDR dimensions, exact PNG file set, `demos-parity.md` `## 2. Golden` 29-row table alignment) — keep `docs/demos-parity.md` §2 table rows aligned with `manifest.json`.
  - Full pixel goldens run in CI only on `windows-latest` (font metrics vary across OSes). C oracle parity compares C and MoonBit binaries compiled on the **same machine**, so it runs on both Windows and Linux.
  - **Symbol glyph fallback across Windows editions**: `golden.py capture` moves re-captured entries to the end of `manifest.json` — restore their original `(demo, mode)` positions afterwards to keep diffs minimal. For symbols (`U+2000..U+2BFF`), BUI checks the rest of the CSS `font-family` list (`list_fallback`) **before** `seguisym.ttf` (`system_fallback`). A symbol also present in `Arial`/`Arial Narrow`/`Inter` (e.g. `U+266B` `♫`, `gid=393`, thin outline shape vs Segoe UI Symbol's thick beamed notes) resolves to different fonts on Windows Server CI vs desktop Windows when an entry like `'Arial Narrow'` resolves differently. Symbols absent from all font-list faces (`▶` U+25B6, `◎` U+25CE, `✉` U+2709, `▤` U+25A4, `⌖` U+2316, `◉` U+25C9, `◆` U+25C6 — all empirically verified byte-exact on GitHub `windows-latest`) deterministically reach `seguisym.ttf`. Also check animations with `fill_mode`/`delay` that leave elements at `opacity: 0` at `t=0` (a `--screenshot` baseline at `t=0` can pass while later storyboard frames diverge).

## 6. AddressSanitizer (ASan) rules

- **MSVC runtime**: MSVC ASan only instruments with `/MD` dynamic CRT — `/MT` compiles/links but does not report memory errors (verified with probe binaries). ASan C kit libraries are built with `/MD + /fsanitize=address` into `build/kit-full-asan`:

  ```bash
  python -B scripts/build_kit.py --profile full --asan   # ~2 min first build into build/kit-full-asan
  python -B scripts/run_asan.py --no-build --with-examples
  ```

  Linux uses `-fsanitize=address,undefined` (ASan + UBSan + leak checks); Windows MSVC ASan has no LSan (`detect_leaks=0`).
- **Never change `malloc_context_size` back to 30 as a default**: MSVC ASan defaults to `malloc_context_size=30` and runs `RtlCaptureStackBackTrace` (30 frames) on **every `malloc`/`free`**. On deep MoonBit stacks with millions of layout/filter temporary allocations (`compute_nodes` runs a probe layout pass plus a layout pass; `type_text` flushes per key), this amplified heavy tests from seconds to **>900s without finishing**. `run_asan.py` defaults Windows `ASAN_OPTIONS` to `detect_leaks=0:symbolize=1:abort_on_error=0:malloc_context_size=1:quarantine_size_mb=32`, which keeps redzones, shadow checks and quarantine fully active while completing the full native test suite (379 tests at that earlier round; 407 as of the code-smell hardening round) in minutes. External `ASAN_OPTIONS` overrides script defaults if you need deeper allocation stacks for a specific UAF investigation.
- **Windows loader and `0xc0000139`**: `STATUS_ENTRYPOINT_NOT_FOUND` (`0xc0000139`) at test process startup (before `main`, with zero test output) means a dependent DLL lacked an imported symbol. On GitHub `windows-latest` runners **multiple MSVC toolsets coexist** (observed both `14.44.35207` and `14.52.37025` under `VS\18\Enterprise\VC\Tools\MSVC\`): CMake/`vswhere` and `moon` compile and link with the newest (`14.52`), while `glob.glob` returns lexicographically sorted paths (`14.44` first). Loading `14.44`'s `clang_rt.asan_dynamic-x86_64.dll` for a `14.52` binary fails immediately on newer `__asan_*` exports — putting the wrong directory first on `PATH` caused this. Two rules prevent it: (1) `run_asan.py` `find_asan_dll_dir` selects the toolset recorded in `build/kit-full-asan/CMakeCache.txt` (`CMAKE_C_COMPILER`), falling back to the **numerically highest** `MSVC/<ver>` directory (never first `glob` match); (2) because Windows searches System32 before `PATH`, it stages `clang_rt.asan_dynamic-x86_64.dll` together with `msvcp140*.dll`/`vcruntime140*.dll` **all from that single `bin/Hostx64/x64` directory** (one mutually consistent build) into every package's test directory (`_build/native/debug/test/<pkg-rel-dir>`, which mirrors `src/<pkg-rel-dir>` and is not wiped by `moon test`) and each example exe's directory. Keep both rules in place if touching `run_asan.py` or ASan CI steps.
- **Concurrency**: `run_asan.py` appends `-j 4` unless `-j`/`--jobs`/`--no-parallelize` is passed after `--`. Do not run ASan without a `-j` cap on smaller machines (15–18 concurrent raster processes cause 15 GB+ swap thrash). CI passes `-- -j 2` explicitly.
- **Process and `moon.pkg` safety while ASan runs**:
  - `run_asan.py` temporarily rewrites all `src/**/moon.pkg` link blocks with `--asan` flags and restores its snapshot in `finally`. **Never run parallel `moon build`/`moon test`/`moon check` while `run_asan.py` is running.**
  - Never launch `run_asan.py` under a finite harness/CI timeout shorter than its worst-case runtime (a hard kill bypasses Python `finally` and leaves ASan `moon.pkg` and ASan `_build` binaries behind). If it is forcibly killed, kill leftover `_test`/`moon` processes and run `python -B scripts/gen_link_config.py --write`, then verify **0** `moon.pkg` files contain `fsanitize`.
  - After ASan finishes, run a normal `moon test --target native` (and `moon build` for examples you run directly) to relink `_build` binaries against normal non-ASan config (or pass `--release` to `run_asan.py` so it builds into `_build/native/release`).

## 7. Pure MoonBit async patterns and `download_tool` invariants

- Toolchain built-in `moonbitlang/core/async` (`moonbitlang/core/async/...` in `moon.pkg`) is what `bui` uses — do not confuse it with the separate registry package `moonbitlang/async` (not a direct dependency of this module; it exists only transitively via `rabbita`/`mizchi/zlib`).
- `core/async` is a **single-threaded cooperative** coroutine model: C threads only wait for IOCP/epoll/kqueue events and run byte-level blocking file IO on a thread pool; all MoonBit coroutines and GC objects live on one thread. Never spawn raw OS threads (`_beginthreadex` etc.) that touch MoonBit heap objects.
- **`src/examples/download_tool` must stay pure `.mbt`**: no `stub.c`, no `native-stub` in its `moon.pkg`, no `winhttp` dependency. Its engine (`engine.mbt`) uses `DlEngine` instances (task map, limit and group are per-instance fields) so concurrent `async test` coroutines never share mutable globals.
  - Why per-instance state matters: MoonBit's `run_async_tests` driver runs `async test` functions **concurrently** (up to 10 workers). Calling global engine shutdown from one finishing test cancels another test's downloads — always use isolated `DlEngine` instances in tests.
  - Also in `async test` local TCP servers: serve the exact expected number of requests and exit rather than sitting in a final `server.accept()` (a pending `accept` on Windows is not woken promptly by `TcpServer::close()`).
- **Window + async event loop integration**: `App::run` is blocking. For async-coroutine apps, run `async fn main` and call `@async.set_external_event_loop` **synchronously at the very start of `main` before any `async` suspension** (`@async.run_async_main` inside `with_event_loop` sets `evloop.main` after its initial reschedule). Pair it with `@ui.WindowHost` (`App::mount_window`) and `@kit.wake_init(None)` on the main thread:
  - `ExternalEventLoop::get_wakeup_callback_for_foreign_thread` must return a non-capturing closure that only calls C FFI (`@kit.wake()` → `PostMessageW`, no MoonBit refcounting).
  - `poll(timeout)` bounds waiting by `min(async timeout, host.wake_delay())`, calls `@kit.pump()`, waits via Win32 `MsgWaitForMultipleObjectsEx` (never busy-poll `pump()` in a tight loop), then `@kit.pump()` again. Keep idle wakeups near zero (verified idle CPU ~0%).
  - Put window disposal in `ExternalEventLoop::terminate` (not inside `async fn main`), and use `with_task_group` so closing the window cancels remaining download coroutines and waits for their shielded cleanup before exit.
- **`@cmd` blocking bridge**: on default synchronous `App::run`, `@cmd` `effect`/`perform`/`attempt` (`run_async`) block the UI thread until the async function returns — never put long downloads inside them there. Keep `update` pure and dispatch work to coroutines via `custom_cmd` on the main thread.
- **Download protocol rules**: always send `Accept-Encoding: identity` for binary downloads with `Range` (otherwise gzip breaks byte offsets). `If-Range` uses only strong ETags (never `W/` weak ETags; fall back to `Last-Modified`) and refreshes validators on `200`/`206`. Close `File` handles (`defer`) before `fs::rename` or `fs::remove` (Windows forbids renaming/deleting open files), and run final `.part` rename/removal inside `@async.protect_from_cancel` after `handle_cancellation`. Keep manual 3xx redirect following (max 10 hops, relative `Location` resolution) since `core/async/http` does not follow redirects automatically.

## 8. CI, Git and GitHub release workflow

- **CI** (`.github/workflows/ci.yml`, zero Rust):
  - `build-test-oracle` matrix `windows-latest` + `ubuntu-latest` (150 min timeout): zero Rust check → MoonBit install + `moon update` → `build_kit.py` (`bui_kit bui_api bui_gpu bui_core`) → `gen_link_config.py --write` → static/drift gates → `moon check` + `moon test` → C oracle byte parity → `golden.py self-test`; Windows additionally runs `download_tool` E2E and `golden.py compare --strict` (45 min step timeout).
  - `asan` (Windows, 180 min job / 150 min step timeout): `run_asan.py --build-libs-only` then `run_asan.py --no-build --with-examples -- -j 2`.
  - `release` job runs only on `v*` tags after `build-test-oracle` passes: checks tag `v<version>` equals `moon.mod` `version`, builds `download_tool` release (`--release`, `/MT` static CRT, system DLLs only), smoke-tests `--screenshot`, packages zip and creates a GitHub Release via `gh release create` with `--generate-notes`. Only this job requests `contents: write`.
- **Git and account identity**:
  - Use English commit messages and English annotated tag messages (`git tag -a vX.Y.Z -m "..."`).
  - Commit author identity comes from existing git config/hooks (maintainer machine is pre-configured with the matching GitHub email); do not rewrite global identity config.
  - Follow machine-level GitHub account routing before any `gh` command or push: check repo root with `git rev-parse --show-toplevel`; outside `D:\jianchang56` run `gh auth switch --hostname github.com --user justjavac` and confirm `gh api user --jq .login` returns `justjavac`. Never print tokens or rewrite remote credentials manually.
- **Before committing or tagging**:
  - Confirm only intended files are staged (`git status --short`, `git diff --cached --stat`): `.gitignore` must exclude `_build/`, `build/`, `.mooncakes/`, `_analysis/`, `upstream_bui/`, `.workbuddy/` and `__pycache__`. `goldens/**/*.png` and `goldens/manifest.json` **are** versioned baselines and should be committed (~101 MB total).
  - Run `verify_all.py --with-oracle` and `run_download_tool_e2e.py` on the exact tree to be tagged.
  - Bump `moon.mod` `version` before creating a release tag `v<version>`, commit with an English message, push `main`, then push the annotated tag so CI runs the release job.
