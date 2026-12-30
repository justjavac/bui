# End-to-end contributor recipes and quality gates

Companion reference for `bui-framework`. Always cross-check `AGENTS.md` (authoritative maintainer conventions) and `docs/testing.md` for measured baselines and gate semantics.

## Recipe A: expose an existing upstream C function

Use this when an upstream `BK_*` / `BUI_*` / `GPU_*` C function exists in `third_party/bui` headers but is not bound yet:

1. Confirm it is a public C API declared in the headers scanned by `scripts/gen_bindings.py` `HEADERS` (currently `BUI_kit.h`, `BUI_anim.h`, `GPU_raster.h`, `bui_c_api.h` and `GPU_backend_sink.h`; `scripts/api_spec.json` lists the 451 cross-platform functions tracked). Check `python -B scripts/check_coverage.py` for current binding coverage.
2. Add/update its entry in `scripts/api_spec.json` — item shape `{"name": "...", "qual": "<ret> (<arg_types>)", "params": [["name", "c_type"], ...]}` (preserve existing order/indentation) — and handle signature details in `scripts/gen_bindings.py` if it involves callbacks, out-buffers, nullable strings or struct mirrors. Nullable C pointers return `T?` (`None` on NULL); opaque handles map to the matching handle type (`Node`, `Context`, `Window`, `Raster`, …) so ownership tracking works. Value structs live in `structs_spec.json` (`extract_structs.py` scans only the 3 value-struct headers `BUI_kit.h`/`BUI_anim.h`/`GPU_raster.h`); opaque structs/handles belong in `gen_bindings.py` `HANDLES` (e.g. `BuiGpuSink` is an opaque `GpuSink` handle whose custom callbacks live in `manual_gpu_sink.mbt`). If the C function lacks an upstream header block/inline comment, also add a curated `summary` (and helpful `params`/`returns`/`example`) in `scripts/api_docs.json` — `gen_bindings.py` fails without it. Header comments and constants/struct docs are extracted via `scripts/c_header_docs.py` and merged with `api_docs.json`.
3. If raw C types/callbacks need adaptation (e.g. callback signature or lifetime registry), add a thin `mbx_*`/`shim_*` helper in `src/wrapper_manual.c` and manual wrapper logic in `src/manual_*.mbt` — never edit `third_party/bui` and never hand-edit `wrapper_gen.c` or `ffi_gen.mbt`. Match callback pointer types exactly for GCC 14; feature macros before includes.
4. Regenerate and verify drift checks:
   - `python -B scripts/gen_bindings.py` then `python -B scripts/gen_bindings.py --check`
   - `python -B scripts/check_coverage.py` (must stay 100% of `api_spec.json`, currently 451/451)
5. If wrapping in `@kit`, write the thin method on the matching struct in `src/kit/*.mbt` calling `@bui` (`@kit` must keep zero `native-stub` and zero `extern "c"` — verify with a quick grep if unsure), document `///` semantics and ownership (borrowed vs owned, units), expose `.raw()` where appropriate, and update `src/kit/README.mbt.md` if it is a headline capability. If wrapping in `@ui` or `@ext`, place code in `rabbita/src` or `src/ext` respectively and never make `@kit` depend on them.
6. Add tests: blackbox `*_test.mbt` for public API and whitebox `*_wbtest.mbt` for internals, doc comments (`moon info --target native` to refresh `pkg.generated.mbti` and review `.mbti` diff), and run C oracle parity if rendering behavior changes (`python -B scripts/check_oracle.py`).

## Recipe B: add or change a typed `@style` field

`Style` currently has 70 fields (`docs/style-reference.md` verified 70/70). Adding one touches:

1. Struct field and builder method in `rabbita/src/style/` (`Style` sparse `Option` patch + fluent builder returning `Self`), with English `///` doc including units (`Dim::pct` `0..100` etc.).
2. Matching `ComputedStyle` field, default value and `apply_patch` resolution logic, plus `to_crater_style` bridge mapping if layout-related (`rabbita/src/style/bridge.mbt`).
3. Paint, layout, transition/interpolation (`interpolate_computed`) and animation consumers as appropriate (`style-reference.md` tracks layout and paint/text/anim references — gaps show up immediately in `check_style_coverage.py`).
4. Regenerate reference doc and verify:
   - `python -B scripts/check_style_coverage.py --write` and `python -B scripts/check_style_coverage.py --check`
   - `moon info --target native` and review `rabbita/src/style/pkg.generated.mbti` diff.
5. Add blackbox tests and `moon test --target native rabbita/src/style`.

## Recipe C: add or change an `@html` element or `Attrs` method

1. Elements and 225 generated `Attrs` methods come from `scripts/gen_html.py` driven by `scripts/rabbita_html.mbti`, with doc text and examples in `scripts/html_doc_text.py` — change generator templates/doc data, run `python -B scripts/gen_html.py` and verify `python -B scripts/gen_html.py --check`.
2. Hand-written `Attrs` helpers (14 of them — `build`, `with_style`, `attribute`, `data_set`, etc.) live in non-generated files under `rabbita/src/html/`. Keep `style?` typed (`@style.Style`) and never add `style_tag` or CSS string `style()`.
3. Remember handler signatures vary (`on_click` `Cmd` vs `Emit` payload handlers vs `Attrs` closure returning `Cmd`) — update `rabbita/src/html/README.mbt.md` examples if usage changes (keep `nocheck` fences unless adding intentional doctests).
4. Run `python -B scripts/check_rabbita_parity.py --write` (and `--check`) so `docs/rabbita-parity.md` reflects the updated counts, plus `moon test --target native`.

## Full gate map and timeouts

| Gate | Command | What it proves / gotchas |
|---|---|---|
| Static checks | `moon check --target native` | Typechecks; 0 errors required. Current clean warning baseline is **262** (do not blind-fix intentional `pub_struct_all_private` or test-only trait-bound warnings; see `AGENTS.md`). |
| Unit + doctests | `moon test --target native -j 4` | Full default suite currently **505** tests (includes README `mbt check` doctests; compute live via `moon test --target native`). Adding `mbt check` blocks changes count deliberately — keep `AGENTS.md` baseline comment in sync. |
| Zero Rust | `python -B scripts/check_no_rust.py` | No `.rs`/`Cargo.toml`/`Cargo.lock` outside skipped cache/scratch dirs. |
| Upstream integrity | `python -B scripts/sync_upstream.py --check` | `third_party/bui` matches pinned `upstream.lock` allowlist snapshot. |
| C API coverage | `python -B scripts/check_coverage.py` | All `api_spec.json` cross-platform functions bound (currently **451/451**; the 4 `__ANDROID__` entry points excluded). |
| Generator/spec drift | `python -B scripts/gen_bindings.py --check` / `extract_structs.py --check` / `gen_html.py --check` / `gen_val.py --check` | Read-only checks (no mtime touch); all run in CI's `build-test-oracle`. |
| Public doc comments | `python -B scripts/check_pub_docs.py` | Library `pub` items/fields/variants/trait methods have attached English `///` prose, balanced fences, no Chinese; runs in CI and `verify_all.py`. |
| Coverage/parity docs | `check_kit_coverage.py --check`, `check_rabbita_parity.py --check`, `check_style_coverage.py --check` | Regenerate with `--write` when intentionally changing API/style coverage. |
| C oracle byte parity (K13) | `python -B scripts/check_oracle.py` | CMake-builds `oracle/*.c` into `build/oracle` (links same kit libs) and builds/runs 6 `@kit` examples headless; compares PPM files and normalized stdout **byte for byte**. Same machine = same fonts, so runs on Windows and Linux CI. Use `--no-cmake` / `--no-build` to reuse binaries; script finds both `<name>` and `<name>.exe` recursively under `_build/native/debug/build`. |
| Download tool network E2E | `python -B scripts/run_download_tool_e2e.py` | 4 scenarios against local HTTP test server: Range 206 resume, 200 fallback without Range, two `If-Range` mid-pause swap cases (strong ETag, weak ETag → `Last-Modified`), SHA-256 verified. |
| Golden self-test | `python -B scripts/golden.py self-test` | Fast consistency check (manifest sha256/IHDR, exact PNG set, parity table 29 rows, codec fixtures). |
| Golden strict pixels | `python -B scripts/golden.py compare --strict` | **P0** 0-pixel difference on all 58 entries / 719 PNGs (per `goldens/manifest.json` and `golden.py self-test`). Takes ~18 min locally and ~25 min on CI Windows; runs sequentially per entry so full CI Windows `bto` takes ~28–35 min overall. |
| One-shot aggregator | `python -B scripts/verify_all.py [--with-oracle] [--with-asan]` | Default 14 gates (includes generator/spec drift checks, `check_pub_docs.py` and `sync_upstream.py --check` snapshot integrity); `--with-oracle` 15 gates (uses `check_oracle.py --no-cmake` so `build/oracle` must have been built before); `--with-asan` adds ASan suite and restores exact pre-run `moon.pkg` snapshots. Per-gate timeout 3600s with process-tree cleanup. |

## ASan invariants (read before editing `run_asan.py` or ASan C flags)

- MSVC ASan only instruments `/MD` dynamic CRT: `build_kit.py --asan` builds `build/kit-full-asan` with `/fsanitize=address /MD` (CMake `MultiThreadedDLL`). Never use `/MT` for ASan C kit libs.
- `run_asan.py` snapshots every `src/**/moon.pkg`, runs `gen_link_config.py --asan --write`, stages matching `clang_rt.asan_dynamic-x86_64.dll` + same-toolset `msvcp140*`/`vcruntime140*` DLLs into all package test directories and example dirs, runs `moon test --target native` (appends `-j 4` unless `-j`/`--jobs`/`--no-parallelize` passed after `--`), then restores `moon.pkg` in `finally` (regenerating normal link config if the snapshot itself had `fsanitize`).
- **Never run other `moon build`/`moon test`/`moon check` processes concurrently while `run_asan.py` is running** — it rewrites shared `moon.pkg` and `_build` outputs.
- Never wrap `run_asan.py` in an external timeout shorter than worst-case runtime: a hard kill bypasses `finally` and leaves ASan `moon.pkg` and ASan `_build` binaries behind. Recovery: kill leftover test/moon processes, run `python -B scripts/gen_link_config.py --write`, verify 0 `moon.pkg` contain `fsanitize`, then run a normal `moon test --target native` to relink `_build` non-ASan binaries.
- Keep `malloc_context_size=1` default in Windows `ASAN_OPTIONS` (30-frame default stack capture makes layout/typing tests >100× slower); `malloc_context_size=1` still checks redzones, shadow memory and quarantine.
- On Windows `find_asan_dll_dir` must keep using `CMakeCache.txt` `CMAKE_C_COMPILER` (or highest numeric `MSVC/<ver>`), never first `glob` match — multiple toolsets coexist on CI runners and mixing ASan DLL versions causes `0xc0000139` at process startup (see `bui-debug` §5).

## CI runner notes

- Actions pinned to `actions/checkout@v7`, `actions/setup-python@v7` (Node 24 — avoids Node 20 deprecation warnings).
- Windows runner is `windows-latest` with Visual Studio 18 (`MSVC 14.44` and `14.52` both installed; CMake default compiler `14.52`). Linux runner `ubuntu-latest` uses GCC 15 and installs X11 dev headers (`libx11-dev`, `libxext-dev`, `libxrandr-dev`, `libxinerama-dev`, `libxcursor-dev`, `libxi-dev`), `ninja-build` and `cmake`. macOS runner `macos-latest` uses Apple Clang and installs `ninja` via Homebrew; MoonBit is installed with the official `unix.sh` script on both Linux and macOS (zip on Windows).
- MoonBit install on CI is not the same version on both OSes: Windows uses `latest` zip + `core-latest.zip` bundled via `moon bundle --warn-list -a --target native`; Linux uses `install/unix.sh` (currently `0.1.20261218` on CI vs `0.1.20261221` on Windows — output `.exe` naming and artifact subpaths differed, which `check_oracle.py` now handles).
- Top-level `permissions: contents: read`; only `release` job elevates to `contents: write` for `gh release create`.
- Release step uses `gh release create <tag> <zip> --generate-notes --notes "..."` with `GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}` — do not pre-create a Release for the tag locally before CI runs (and avoid moving an existing tag whose GitHub Release already exists, or `gh release create` will fail with a duplicate release error).

## Publishing to mooncakes

1. Keep `.moonignore` in sync with `.gitignore` build/cache ignores plus `goldens/` and `docs/archive/` (historical plans `PLAN-v3-bindings.md` / `KIT_PLAN-v1.md` live in `docs/archive/`) — `.moonignore` **replaces** `.gitignore` in the same directory when packaging, so omitting `build/` there would pack build trees. Verify with `moon package --list` and inspect `_build/publish/<name>-<version>.zip` with Python `zipfile` (target ~10 MB, no `goldens/`, includes `third_party/bui` and `scripts/`).
2. Keep `src/moon.pkg` `stub-cc-flags` on `gen_link_config.py`'s portable `stub_include_dirs()` list — dependency `wrapper.c` compiles on consumers' machines with cwd = consumer workspace root, so machine-local `/ID:/...` paths break downstream builds. Downstream apps link by pasting `gen_link_config.py --print-flags` into their own `moon.pkg` `cc-link-flags` and building C libs in the package directory via `scripts/build_kit.py`.
3. Bump `version` in `moon.mod` (immutable on mooncakes), commit and push `main`, run `moon publish --dry-run`, then `moon publish` (`moon whoami` = `justjavac`). Verify `moon view justjavac/bui` and a real external `moon add` + build + headless test.
4. Push annotated tag `v<version>` (matching `moon.mod` `version`) to trigger CI GitHub Release creation and asset upload. GitHub repo `homepage` is `https://mooncakes.io/packages/justjavac/bui`; `moon.mod` `repository` is `https://github.com/justjavac/bui`. Configured `origin` uses SSH over port 443 (`ssh://git@ssh.github.com:443/justjavac/bui.git`), but on the maintainer machine's current proxy SSH 443 can fail with `Connection closed ... port 443`. When that happens fetch/push over HTTPS with the `gh` credential helper without editing `origin` or printing tokens (verified during `v0.1.3` release): `git -c credential.helper= -c credential.helper='!gh auth git-credential' push https://github.com/justjavac/bui.git main:main` (use `refs/tags/<tag>` for tag pushes; run `gh auth switch --hostname github.com --user justjavac` first).
