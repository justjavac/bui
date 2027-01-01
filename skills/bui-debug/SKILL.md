---
name: bui-debug
description: >-
  Diagnose and fix build, linker, runtime, font/text rendering, headless screenshot, stale-file/process and AddressSanitizer failures in projects using bui. Use when moon build or moon test fails with LNK2019/unresolved external symbols, LNK1104 cannot open executable, -lbui_ not found, cannot find main, moon.mod dependency version errors, moon.work workspace errors, blackbox test unbound identifier errors, CMake generator/Visual Studio/compiler-detection stalls, 0xc0000139 entry point not found at ASan test startup, fsanitize left in moon.pkg files, GUI-subsystem program prints no stdout, text showing boxes or wrong glyph shapes on Linux/Windows Server, wrong pixels in golden comparison, or process crashes at exit.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.1.0"
---

# Debugging `bui` builds, links, rendering and runtime crashes

Work from evidence: get the **first** real error (not the last 20 lines of warnings), check `moon version`, check target (`--target native`), and check `git status` to see whether a script or ASan run left modified `moon.pkg` files.

## 1. First-response triage commands

Inside the `bui` repository (run from repo root; use `python -B` so `__pycache__` is never written):

```bash
moon version
git status --short
python -B scripts/check_no_rust.py
python -B scripts/sync_upstream.py --check
python -B scripts/gen_link_config.py --write   # restore normal moon.pkg link blocks
moon check --target native
```

For an **external app** linking a local `bui` checkout (`<BUI>`):

```bash
python <BUI>/scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core
python <BUI>/scripts/gen_link_config.py --print-flags   # copy output into moon.pkg cc-link-flags
moon work init app <BUI>     # if moon.work does not yet link bui
moon update
moon check --target native app
```

When `moon build` fails, filter noise first: warnings like `C4530` (`__msvc_ostream.hpp` exception handler notes from upstream kit code), `C4819` (code page 936 byte encoding warnings on generated `.c` or `moonbit_simd.h`), `unused_trait_bound`, `unused_value` and `pub_struct_all_private` are **warnings**, not the cause of `Failed with N warnings, 0 errors`. The actual failure appears in lines containing `Error:`, `Caused by:`, `LNK...`, `undefined reference` or `fatal error`.

## 2. Setup, dependency and `moon.work` errors

| Symptom / error text | Root cause | Fix |
|---|---|---|
| `moon.mod only supports versioned registry dependencies in import, found justjavac/bui` | `moon.mod` `import` requires `"name@version"`; unversioned strings are rejected even when a local `moon.work` member exists. | Write `"justjavac/bui@0.1.0"` matching `version` in `<BUI>/moon.mod`, and link the local checkout via `moon.work` `members` (`moon work init app <BUI>`). |
| `workspace member 'app' does not contain moon.mod or moon.mod.json` | `app/` lacks `moon.mod`, or its `moon.mod` failed to parse (moon reports this misleadingly when an earlier unversioned import broke parsing). | Create/fix `app/moon.mod` (`source = "."` for a flat layout or `source = "src"` with files under `src/`), then run `moon work init`. |
| `moon build` crashes with panic `File name '...' does not end with '.mbt'` | Passed a path argument `app` that moon resolved as a standalone file (e.g. outside a workspace before `moon.work` existed, or wrong cwd). | Run from workspace root with `moon.work` present and `app/moon.mod` valid, or pass a full package name with `-p`. |
| `module justjavac/bui not found` or not downloaded yet | Ran `moon add` without refreshing/fetching, or offline cache missing. | Run `moon update` (or `moon add justjavac/bui` with registry network access). For local development instead, use a checkout (`git clone https://github.com/justjavac/bui`) via `moon work init app <BUI>`. |
| `C1083: Cannot open include file: 'BUI_kit.h'` / `'GPU_raster.h'` when compiling `wrapper.c` from a dependency | `wrapper.c` is compiled with cwd = consumer workspace root, and `src/moon.pkg` `stub-cc-flags` relative `-I` candidates did not match `<BUI>`'s location (common for `moon.work` local checkouts not at `./bui` or `../bui`). | For `moon.work` local checkout: run `python <BUI>/scripts/gen_link_config.py --write --local-stub` (appends `<BUI>`'s absolute `third_party/bui` include dirs to `src/moon.pkg` `stub-cc-flags`); re-run plain `--write` inside `<BUI>` to restore portable relative flags before committing `<BUI>` changes. For mooncakes installs `.mooncakes/justjavac/bui/...` committed candidates already work — restore `<BUI>/src/moon.pkg` with plain `python <BUI>/scripts/gen_link_config.py --write` if it was hand-edited. Never commit machine-local absolute `/ID:/...` include flags to git. |
| `Failed to find moon.mod ... .mooncakes/justjavac/bui` in workspace discovery | `.mooncakes/justjavac/bui` was listed in `moon.work` `members` as a local source member. | Remove it from `moon.work`; let `moon add` / `moon update` manage `.mooncakes` packages. Use `moon.work` only for checkouts outside `.mooncakes`. |
| `moon test --target native` builds with `wasm` errors or `extern "c"` unsupported target errors | Forgot `--target native`. `bui` sets `preferred_target = "native"` and `supported_targets = "native"`. | Always pass `--target native` (or set `"supported_targets": "native"` in consumer manifests). |
| Builds fail trying to fetch `mizchi/crater-layout` or `rabbita` | Transitive registry dependencies not yet fetched into `.mooncakes`. | Run `moon update` from workspace root. |
| EXR, AVIF or JPEG XL image fails to decode / API reports part missing | The default C kit `--profile default` omits those three upstream-optional codecs (C API symbols are still bound by design). | Rebuild the C libraries with `--profile full` (into the same `build/kit-full`), re-run `gen_link_config.py --write` (repo) or `--print-flags` (consumer), then relink (`touch src/wrapper.c` / `python -B scripts/dev.py build ...`). |

## 3. Native link and CMake errors

| Symptom / error text | Root cause | Fix |
|---|---|---|
| `LNK2019 unresolved external symbol` mentioning `BK_*`, `BUI_*`, `mbx_*` or `GBK*` / `LNK1120` | Final executable/test link step did not receive `cc-link-flags`. MoonBit does not propagate dependency `link` blocks to final links. | External app: put `--print-flags` output in `options(link: { "native": { "cc-link-flags": "..." } })` of **each** executable/test package `moon.pkg`. Inside `bui` repo: add `// BEGIN gen-link-config ... // END gen-link-config` marker block to consumer `moon.pkg` and run `python -B scripts/gen_link_config.py --write`. |
| Windows linker fails with cannot open `.../Release/bui_kit.lib` | Hardcoded MSBuild `Release/` subpath in `moon.pkg`, but `build/kit-full` was built with Ninja (`.lib` sits directly in `<sub>/`). | Let `gen_link_config.py --print-flags` (or `--write`) locate `.lib` files recursively — never hardcode `Release/`. |
| Linux `undefined reference to ...` C++ STL / `libbui_core` symbols | Missing `-lstdc++` or missing `--start-group ... --end-group` for cross-archive references (bui_core is C++). | Use flags from `gen_link_config.py --print-flags` (Linux emits `-Wl,--start-group -lbui_kit -lbui_api -lbui_gpu -lbui_core -Wl,--end-group -lm -lpthread -ldl -lstdc++`). |
| `LNK2019 unresolved external symbol main referenced in __scrt_common_main_seh` | Ran bare `moon build` in a workspace whose library members (`justjavac/bui`, `@kit`, `@ui`, `@ext`) were all passed to link as executables. | Build explicit package path: `moon build --target native app`. For release builds `moon build --target native --release app`. |
| `LNK2019 main` on your own package | Executable package `moon.pkg` missing `pkgtype(kind: "executable")` or `main` function signature mismatch (MoonBit entry is `fn main { ... }` without `fn main()` parens — `fn main {` is canonical in this repo). | Ensure `pkgtype(kind: "executable")` and `fn main { ... }`. |
| CMake error `Generator Visual Studio 17 2022 could not find any instance` (VS 18 installed) | Script or manual cmake command hardcoded VS 2022 generator while machine has Visual Studio 18 (`14.44` / `14.52` MSVC tools). | Use `python -B scripts/build_kit.py --generator auto ...` (default `auto` prefers Ninja and imports MSVC toolset environment via `vswhere` + `VC/Tools/MSVC/<ver>` paths — never rely on calling `vcvars64.bat` from non-interactive shells). |
| CMake configure appears stalled in MSVC compiler detection (fresh `.mooncakes` build dir after a version bump) | A half-initialized CMake cache/build tree or stale generator layout in `build/kit-full` (or the consumer's copied build dir). | Remove the affected build directory and reconfigure with `python -B scripts/build_kit.py --clean --generator auto --profile default --target bui_kit bui_api bui_gpu bui_core`. Never silence the problem by copying `.lib` files from another checkout/version — even if the C snapshot looks unchanged, archives must match the linked package version. |
| `LNK1104: cannot open file '...mdm.exe'` / cannot overwrite release executable | An older instance of the app is still running, keeping the `.exe` mapped. | Stop the executable before relinking (`taskkill //IM <name>.exe //F` in Git Bash or equivalent), then rebuild and relaunch. Do not leave app processes alive after smoke tests. |
| Release binary expected at `build/.../app.exe` but missing | The workspace layout changed (for example registry-only `moon.work`), so MoonBit writes to `_build/native/release/build/...`. | Read the `Artifacts:` line from `moon build --target native --release` and use that path; do not assume legacy `build/` paths. |
| Linux `moon build` succeeded (rc 0) but `kit_hello` binary not found | MoonBit `0.1.20261218` on Linux emits `<name>.exe` even on Linux (e.g. `kit_hello.exe`), and `Artifacts:` prefixes vary by moon build. | Parse/read `moon build` stdout `Artifacts:` line or search `_build/native/debug/build` recursively matching both `name` and `name.exe` (skip `test`/`check`/`CMakeFiles` directories). Repo `check_oracle.py` already does this. |
| Executable linked but Windows fails to find C++ runtime DLLs in normal (non-ASan) run | Static libraries built `/MT` (default `build_kit.py` non-ASan) or `/MD` mismatch. Default `build_kit.py` uses static CRT for normal builds so exe needs no VC redist DLL; hand-built CMake with `/MD` changes that. | Use `build_kit.py --profile default` default flags (documented in `AGENTS.md`); do not mix `/MT` and `/MD` objects. |

## 4. MoonBit compile errors specific to `bui` / `@ui` / `@kit`

| Error / message | Real cause and fix |
|---|---|
| `Error: [4021] The value identifier ... is unbound` in `*_test.mbt` | `*_test.mbt` is a **blackbox** test package — cannot access private functions in `main.mbt`. Rename file to `*_wbtest.mbt` or mark constructor `pub`. |
| `The value ... is unbound` for `@ui`, `@style`, `@html`, `@cmd` | Package not listed in that package's `moon.pkg` `import { ... }`. Put all imports in `moon.pkg` (not `.mbt` file headers). |
| Type mismatch on `style=` or `class=` | `style?` expects `@style.Style` (not `Array[String]` or CSS string), `class?` expects `String` (identifier only, no stylesheet). |
| `on_mouseenter` unknown named arg on `div` | Not a named constructor parameter — pass via `attrs=@html.Attrs::build().on_mouseenter(fn(_ev) { ... })`. |
| `input` unknown named arg `disabled` | `input` has no `disabled?` kwarg — pass `attrs=@html.Attrs::build().disabled(true)`. |
| `moon fmt` makes `gen_html.py --check` / `gen_bindings.py --check` fail | `moon fmt <one file>` formats the **whole package directory**, reformatting generated `*_gen.mbt`. Immediately re-run the generator (`python -B scripts/gen_html.py`, `python -B scripts/gen_bindings.py`) to restore byte-identical output. |
| `moon check` warns `unused_package` on imports used only in tests | `moon check` ignores test files when computing unused imports (`AGENTS.md` §3). Do not delete imports that tests need; run `moon test` to verify. |

## 5. AddressSanitizer failures on Windows

### `0xc0000139` (`STATUS_ENTRYPOINT_NOT_FOUND`) before any test runs

Exit code `0xc0000139` with zero test output and `Failed to run the test: ...\bui.blackbox_test.exe` happens **inside the Windows loader before `main()`**: an imported function is missing from the loaded DLL.

Root causes (both observed and fixed in CI):
1. **Wrong MSVC toolset ASan DLL**: runner has multiple `VC/Tools/MSVC/<ver>` toolsets (e.g. `14.44.35207` and `14.52.37025`). `glob.glob` picks `14.44` lexicographically first while CMake/`moon` compiled with `14.52`; loading `14.44`'s `clang_rt.asan_dynamic-x86_64.dll` for a `14.52` binary misses newer `__asan_*` exports.
2. **System32 CRT older than compiler**: Windows searches System32 before `PATH`, so putting an ASan directory on `PATH` does not override System32's `msvcp140*.dll`/`vcruntime140*.dll` if they are older.

What to do:
- **Always run ASan via `python -B scripts/run_asan.py`** (never manual `moon test` with hand-patched `moon.pkg` flags). `run_asan.py` picks `clang_rt.asan_dynamic-x86_64.dll` from the `build/kit-full-asan/CMakeCache.txt` `CMAKE_C_COMPILER` toolset (or highest `MSVC/<ver>`) and stages that same toolset's ASan + `msvcp140*`/`vcruntime140*` DLLs next to every test and example executable.
- Build ASan C libs with Ninja (`--generator auto`): `python -B scripts/run_asan.py --build-libs-only` then `python -B scripts/run_asan.py --no-build -- -j 2` (`-j 2` avoids heavy concurrent ASan swap on CI).

### Other ASan issues

| Symptom | Cause and fix |
|---|---|
| `moon.pkg` files contain `fsanitize` after an ASan run was killed / timed out | Hard kill bypassed Python `finally` restoration. Kill leftover `*_test*.exe`/`moon` processes, run `python -B scripts/gen_link_config.py --write`, and verify **0** `moon.pkg` files contain `fsanitize` before running normal tests. |
| Normal `moon test` afterwards links ASan libs or fails to find `clang_rt` | `_build` binaries or `moon.pkg` still ASan-linked. Run `gen_link_config.py --write` then a normal `moon test --target native -j 4` to relink non-ASan binaries. |
| ASan tests take >900s on layout/filter tests | MSVC ASan default `malloc_context_size=30` captures 30 stack frames on every malloc/free. Keep `run_asan.py`'s default `ASAN_OPTIONS` (`malloc_context_size=1`, redzones/quarantine still active) — external `ASAN_OPTIONS` env overrides it, so do not export a 30-frame `ASAN_OPTIONS` globally. |
| ASan C++ reports `libcmt` / `libucrt` defaultlib conflicts | Hand-edited link flags missing `/NODEFAULTLIB:libcmt.lib /NODEFAULTLIB:libucrt.lib` or using `/MT` ASan libs (`build_kit.py --asan` sets `MultiThreadedDLL` `/MD` as required by MSVC ASan). Use `gen_link_config.py --asan --write` via `run_asan.py`. |

## 6. Text, fonts and UI behavior bugs

| Symptom | Root cause and fix |
|---|---|
| Chinese / emoji characters show as boxes (`.notdef`) | Font in `font_family` has no CJK/emoji glyphs, or fallback font missing on that OS (`seguisym.ttf`/`seguiemj.ttf` for symbols, CJK fallback list in `third_party/bui/gpu/intern/gpu_fonts.c` checks bundled Noto then system `NotoSansSC`/`msyh`/`simsun` on Windows). Include a family that covers the script in `font_family` (e.g. `Consolas, 'Microsoft YaHei', sans-serif` on Windows — `msyh.ttc` fallback). |
| Same symbol icon has different shape locally vs Windows Server CI | `list_fallback` picks a font-list entry (e.g. `Arial Narrow` → `Arial`/`Inter`) that contains that codepoint (`♫` U+266B) before `seguisym.ttf`. Use symbols absent from font-list faces (`▶ ◎ ✉ ▤ ⌖ ◉ ◆`) and verify on CI (`bui-testing`). |
| Colors inverted (red looks blue) when reading `pixels()` | Raw raster pixels are little-endian BGRA (`B, G, R, A`) — see `bui-testing` conversion snippet. |
| Decorations/shapes block button clicks | Overlay nodes default to hit-testable; add `.pointer_events(false)` to decorations, strike-through bars, corner brackets and exiting fade-out panels (`no_hit` in `dev/src/demos/hud/view.mbt`). |
| `.visible(false)` still leaves empty gap in layout | By design `visible(false)` hides paint/hit-test while reserving layout space. Use `.display_none()` to remove from layout. |
| Text overflows panel unexpectedly | Default `white_space` wraps or clips depending on width; set `.width(...)`/`.width_dim(...)`, `.white_space(@style.WhiteSpace::NoWrap)` with `text_overflow` ellipsis if truncating, or `.overflow(Overflow::Hidden/Auto)` on container. |
| Window loop timers never fire under `Window::new` | Verify `Host` `schedule` or `win.timer(ms)` usage against `src/kit/window.mbt` and `docs/testing.md` §9 (window loop timer handling was fixed and documented there). |
| GUI-subsystem app prints nothing in an interactive terminal | Windows GUI-subsystem executables detach stdout/stderr unless redirected or piped. Run `app.exe --self-test > _build/selftest.log 2>&1` (or pipe) and inspect the file and exit code; `moon run`/test harnesses still capture output normally. |

## 7. Process exit crashes in short-lived programs

Symptom: headless script/test renders fine, then crashes at exit with access violation in CRT exit handlers / heap free.
Cause: BUI's background font-index thread (started on first text measure/render) was still running when `main` returned, or C callback fired after target freed.
Fix: call `@kit.text_sync()` right before returning from `main` (after `session.free()` / freeing `Context`/`Window`/`Raster` handles). For tests, each test suite binary should finish all sessions cleanly.

## 8. Pinpointing golden / pixel diffs fast

1. Run single-demo compare first to confirm it is isolated: `python -B scripts/golden.py compare --demo NAME --strict`.
2. Inspect `_analysis/golden_diff/<demo>/<mode>/*.png` diff masks or compute exact diff bounding boxes in Python with `PIL` (`diff_px`, `min(x)..max(x)`, `min(y)..max(y)`) — bounding boxes tell you immediately which widget/panel moved or which single glyph differs instead of guessing from frame names.
3. If it only fails on CI `windows-latest` (not local Windows), render that demo on CI and compare its actual PNGs locally against `goldens/` (the fast single-demo frame-download method in `bui-testing/references/golden-and-determinism.md` takes ~3–4 minutes vs ~25 minutes for the full suite).
