---
name: bui-framework
description: >-
  Modify, extend, test and release bui itself (contributor skill, not for apps that merely import bui). Use when editing code inside this repository's src/, src/kit, rabbita/src, src/ext or C stubs, adding or changing C FFI bindings, adding performance/damage/profiling APIs, extending typed @style fields or @html constructors, updating code generators and generated docs, syncing upstream BUI C files, maintaining link config blocks, debugging ASan/oracle/golden gates, preparing releases/tags/CI workflows, or updating AGENTS.md maintenance rules and skills.
license: GPL-3.0-or-later
metadata:
  author: justjavac
  version: "1.1.0"
---

# Contributing to `bui` itself (framework / framework CI)

Scope: use this skill only when **editing this repository**. If you are building an application that imports `justjavac/bui`, use `bui-app` and the other user skills instead. Full maintainer reference lives in `AGENTS.md` — this skill is the task workflow and cross-check map; never contradict `AGENTS.md` (if rules change, update `AGENTS.md` too).

## 1. Architecture and non-negotiable invariants

Module `justjavac/bui` (`moon.mod`: `source = "src"`, `preferred_target = "native"`, `supported_targets = "native"`). Dependencies flow strictly bottom-up — never make lower layers import higher ones:

1. **`@bui` (`src/` root, `justjavac/bui`)** — 1:1 C bindings (451/451 cross-platform public C functions bound — verify with `python -B scripts/check_coverage.py`): generated `ffi_gen.mbt`, `bindings_gen.mbt`, `structs_gen.mbt`, `constants_gen.mbt`, `wrapper_gen.c` plus hand-written `manual_*.mbt`, `runtime.mbt`, `wrapper_manual.c`, `bui_common.h`. Opaque handles track ownership (`is_owned()`, `*_free` on owned handles only, `*_opt` maps NULL to `None`).
2. **`@kit` (`src/kit/`)** — shallow, ready-to-use wrappers (`Node`, `Context`, `Window`, `Raster`, `Canvas`, `CustomClass`, `Effect`, `Motion`). **Hard rule: `@kit` stays thin** — no `"native-stub"` in `src/kit/moon.pkg`, no `extern "c"` declarations in `src/kit/*.mbt` (call `@bui` functions), no TEA framework code. Users call it directly; expose `.raw()` escape hatches. Only add doc comments / thin wrappers — do not put heavy logic into `@kit` (`AGENTS.md` §1).
3. **`@ui` (`rabbita/src/`)** — Rabbita-style high-level TEA (`App`, `Session`, `elmish`, `Val` reactive cells, `Cmd`/`Sub`, typed `@html`, `@style`). Styling is typed `Style` builders — **never add a CSS string DSL, `style()` string parser, `<style>` or `style_tag`** (`style_tag` is a documented exclusion in `check_rabbita_parity.py`).
4. **`@ext` (`src/ext/`)** — native extensions built on `@kit`/`@bui` (`IslandHost`/`NativeControl`, `Canvas`, `ShaderEffect`/`Fx`, `Screen`, `Shell`). `@ui` uses `@ext` (not vice versa).

Other hard rules:

- **Upstream C snapshot is never patched (K10)**: `third_party/bui/` is a curated, Rust-free allowlist snapshot pinned by `upstream.lock` (`0.6.0`). Never edit files inside `third_party/bui`. Adapt C behavior via shims in `src/wrapper_manual.c` (`mbx_*` / `shim_*`) or MoonBit-side wrappers. Verify: `python -B scripts/sync_upstream.py --check` (and check `upstream.lock` when intentionally updating the upstream pin).
- **Zero Rust**: no `.rs`, `Cargo.toml` or `Cargo.lock` in delivered files. Verify: `python -B scripts/check_no_rust.py` (note `mizchi/zlib` inside `.mooncakes` has scratch Rust tools — `check_no_rust.py` already skips `.mooncakes`, `_analysis`, `_build`, `build`, `upstream_bui`).
- **Portable C stubs**: GCC 14 treats pointer-type mismatches as errors. Match header callback signatures exactly (`BK_window_wake_init` takes `void (*)(void)` — adapt via a `void` shim). Put `#define _POSIX_C_SOURCE 200809L` (under `#ifndef _WIN32`) and `#include <time.h>` at the very top of C files before any other include for `clock_gettime`/`CLOCK_MONOTONIC`. Do not hardcode `Release/` library paths (`oracle/CMakeLists.txt` uses `find_library` for both Ninja and MSBuild layouts; Linux uses `--start-group` and `-lstdc++`).

## 2. Generated files: edit the generator, never the output

| Output(s) | Edit this | Regenerate | Read-only check |
|---|---|---|---|
| `src/wrapper_gen.c`, `ffi_gen.mbt`, `bindings_gen.mbt`, `structs_gen.mbt`, `constants_gen.mbt` | `scripts/gen_bindings.py` (+ `api_spec.json` / `structs_spec.json` / `api_docs.json` curated docs, `c_header_docs.py` header comment extractor; `extract_structs.py` refreshes `structs_spec.json`) | `python -B scripts/gen_bindings.py` | `python -B scripts/gen_bindings.py --check` (`python -B scripts/extract_structs.py --check` for `structs_spec.json`) |
| `rabbita/src/html/elements_gen.mbt`, `attrs_gen.mbt` | `scripts/gen_html.py` + `scripts/html_doc_text.py` (doc text/examples; from `scripts/rabbita_html.mbti`) | `python -B scripts/gen_html.py` | `python -B scripts/gen_html.py --check` |
| `rabbita/src/val_gen.mbt` | `scripts/gen_val.py` | `python -B scripts/gen_val.py` | `python -B scripts/gen_val.py --check` |
| `docs/kit-coverage.md` | `scripts/check_kit_coverage.py` | `python -B scripts/check_kit_coverage.py --write` | `... --check` |
| `docs/rabbita-parity.md` | `scripts/check_rabbita_parity.py` | `python -B scripts/check_rabbita_parity.py --write` | `... --check` |
| `docs/style-reference.md` | `scripts/check_style_coverage.py` | `python -B scripts/check_style_coverage.py --write` | `... --check` |
| `**/pkg.generated.mbti` | MoonBit toolchain | `moon info --target native` | Review `git diff` for unintended API signature changes |

Docstrings in generated `.mbt` files are also generated — write English doc comments in the generator script, not in `*_gen.mbt`. Never let generated prose leave a doc-comment line that is only a Markdown list marker (e.g. `/// 1.`): mooncakes' `moondoc` Cmarkit parser crashes on empty list items, so `gen_bindings.py` merges marker-only wrapped tails and renders numeric struct-field header defaults as a `Default value:` sentence with the number in backticks. `scripts/gen_link_config.py` manages `src/moon.pkg` and `// BEGIN gen-link-config` / `// END gen-link-config` blocks (preserving `"native-stub"` lists): run `python -B scripts/gen_link_config.py --write` after moving checkouts or rebuilding C libs. In-repo `--write` writes **repo-root-relative** `cc-link-flags` (`build/kit-full/...`) so committed `moon.pkg` files never contain machine-local `D:/...` paths (`rel_or_abs` must relativize against `ROOT`, not `src/`); `--print-flags` is read-only and prints **absolute** `cc-link-flags` for external consumers. `--local-stub` is only for local `moon.work` consumers at arbitrary checkout paths (appends absolute `<BUI>/third_party/bui` `-I` paths to `src/moon.pkg` `stub-cc-flags`) — run plain `--write` to restore before committing `src/moon.pkg`.

`moon fmt` trap: running `moon fmt <file>` formats the **entire package directory**. If you run it on a package containing `*_gen.mbt`, re-run the generators immediately and verify `--check` passes so generated bytes stay canonical. Also `moon check` unused-package / unused-trait warnings do not count `*_test.mbt`/`*_wbtest.mbt` — do not delete imports or `Eq` derives used only by tests; when an import is used only by blackbox `*_test.mbt` files, move it to `import { ... } for "test"` in `moon.pkg` (`AGENTS.md` §3).

Source filename trap: never name non-test source modules `*_test.mbt` or `*_wbtest.mbt` (MoonBit only links them into test targets, not executables — `self_test.mbt` is treated as blackbox tests; name it `selftest.mbt`). Also keep `moon check` warning baseline clean (262 warnings): `@ui` has no `native-stub` of its own — small C helpers for `@ui` belong in root `src/wrapper_manual.c` as `mb_ui_*` symbols called via `extern "c"` from `rabbita/src` (like `mb_ui_write_file`/`mb_ui_mkdirs`), and you must `touch src/wrapper.c` (or use `scripts/dev.py`) after editing `wrapper_manual.c` or `bui_common.h`.

## 3. Docs, comments, `README.mbt.md` and skills rules

- **English everywhere**: all `.md` docs, `README.mbt.md`, `SKILL.md`, `references/*.md`, `///` doc comments, inline comments, commit messages, annotated tag messages and release notes are English. String literals in code (test Chinese strings, UI labels) are not comments — leave them alone unless intentionally changing behavior.
- **Public doc comments**: every `pub fn`/`pub async fn`, `pub`/`pub(all)`/`pub(open)` struct/enum/trait/suberror/type, public const/let, `pub using` re-export, non-`priv` field in a public struct, enum variant and trait method needs an accurate English `///` doc with descriptive prose (semantics, units — pixels vs `Dim::pct` `0..100`, alpha `0..1`, ownership borrowed vs owned, `on_close` `true`=allow close / `false`=keep open — not a bare `C:` signature line). Examples use ```` ```mbt nocheck ````, must be self-contained and compile in package scope (`moon ide doc` reads `///` directly). Gate: `python -B scripts/check_pub_docs.py` (runs in CI and `verify_all.py`). For `@bui` auto bindings, edit `scripts/api_docs.json` + `gen_bindings.py`/`c_header_docs.py`, never `*_gen.mbt`; undocumented auto C functions fail `gen_bindings.py` without a curated `summary` in `api_docs.json`. Run `moon info --target native` and review `.mbti` diffs.
- **`README.mbt.md`**: one in root and one in **every directory containing `moon.pkg`**. Short usage guide only — **no installation / CMake / prerequisites instructions**. Fences: ```` ```mbt check ```` runs as doctest in `moon test` (keep total test count deliberate — run `moon test --target native` for the current count); use ```` ```mbt nocheck ```` or ```` ```sh ```` for untested examples.
- **Root `README.md`**: end-user facing only (no maintainer gates/release checklists — those live in `AGENTS.md` and `bui-framework`).
- **Skills**: `skills/<name>/SKILL.md` + optional `references/` + index `skills/README.md`. All English (including `description` — keep `skills/**.md` Han-free), valid YAML frontmatter with `description: >-` and `license: GPL-3.0-or-later`, workflows and pitfalls rather than copied API tables, and compile-verify snippets. `.agents/`, `.claude/` and `skills-lock.json` are gitignored.

## 4. Standard local gates before pushing

During local iteration, `python -B scripts/dev.py check|info|build|test [PATH ...]` wraps `moon` safely: touches `src/wrapper.c` when included stub files changed, takes an OS advisory lock (`_build/.dev-build.lock`) so parallel `dev.py` runs serialize instead of corrupting `_build`, refuses to run when `moon.pkg` contains leftover ASan `fsanitize` flags, and exits with `moon`'s exact code. Never run `moon test ... | tail` without `set -o pipefail` (masks failures with `0`), never run two `moon` commands concurrently against the same checkout, and run long suites (`verify_all.py`) in the background without short timeouts that kill `moon` mid-link.

**Performance/damage/upstream-facing APIs**: performance changes need measured before/after evidence on release builds, with separate idle/live/interaction scenarios and clean non-sampler timing runs (see `bui-performance`). New or changed invalidation/damage APIs (such as custom partial-damage rects, clip culling, cache eviction) must ship with:
- byte-exact incremental-vs-full rendering tests at 1x and fractional HiDPI scales, including same-hit-zone hover movement and no-op ticks emitting zero damage;
- cache eviction/invalidation tests that verify keyed images are forgotten (`@kit.image_forget`);
- real-window stress checked with `BUI_CHECK_DAMAGE=1` (zero `bui: damage missed` lines);
- docs updates in the owning `README.mbt.md`, `docs/performance.md` and relevant app skills when measurement/usage guidance changes.
Do not add C snapshot patches in `third_party/bui` to chase performance; change `src/wrapper_manual.c` / MoonBit wrapper layers, and keep upstream APIs generic rather than MDM-specific.

Run from repository root with `python -B` (`build_kit.py` default profile `default` follows upstream default codecs without EXR/AVIF/JXL and outputs into `build/kit-full` so `gen_link_config.py` and C oracle paths stay unchanged; use `--profile full` only when testing EXR/AVIF/JXL; if generator or `.lib` layout changes in `build/kit-full`, clear `build/oracle` before `check_oracle.py` because CMake caches old `.lib` paths):

```bash
python -B scripts/build_kit.py --profile default --target bui_kit bui_api bui_gpu bui_core
python -B scripts/gen_link_config.py --write
moon check --target native
moon test --target native -j 4
moon info --target native

python -B scripts/check_no_rust.py
python -B scripts/sync_upstream.py --check
python -B scripts/check_coverage.py
python -B scripts/check_kit_coverage.py --check
python -B scripts/gen_bindings.py --check
python -B scripts/gen_html.py --check
python -B scripts/check_rabbita_parity.py --check
python -B scripts/check_style_coverage.py --check
python -B scripts/golden.py self-test
python -B scripts/check_oracle.py
python -B scripts/run_download_tool_e2e.py
python -B scripts/golden.py compare --strict
python -B scripts/verify_all.py --with-oracle
```

For ASan and one-shot details (`verify_all.py --with-asan` caveat about never running `moon` concurrently while `run_asan.py` patches `moon.pkg`), C oracle build requirements and end-to-end checklists for adding bindings, `Style` fields or `@html` elements, read [references/gates-and-generators.md](references/gates-and-generators.md).

## 5. Git, GitHub and release conventions

- **Commit messages**: English, imperative subject, concise body explaining what and why. Do not commit build outputs (`_build/`, `build/`), `.mooncakes/`, `.analysis`/`_analysis/`, `.agents/` local skill installs or local `.workbuddy/` scratch.
- **`.gitattributes` and `upstream.lock`**: `* text=auto eol=lf` keeps LF on Windows CI so `--check` byte comparisons do not fail on CRLF checkouts. Keep it intact; never commit CRLF-converted tracked text. `sync_upstream.py` also normalizes CRLF→LF for non-binary (NUL-free) files when copying and hashing, so CRLF inside the `upstream_bui` worktree cannot poison `upstream.lock` (if `upstream.lock` ever needs intentional re-recording after changing snapshot rules, use `python -B scripts/sync_upstream.py --relock` and verify with a fresh `git archive` extraction).
- **GitHub identity routing (from global `~/.kimi-code/AGENTS.md` on this machine)**: before `gh` auth, `git push`/`fetch` or remote changes, check `git rev-parse --show-toplevel`; outside `D:\jianchang56` switch to `justjavac` (`gh auth switch --hostname github.com --user justjavac`, verify `gh api user --jq .login` equals `justjavac`). Expected git commit author is the pre-configured identity with email `justjavac@gmail.com` (resolved by existing git config/hooks — never rewrite global git identity). Never print tokens.
- **Network retries**: in this local environment direct `api.github.com` calls occasionally fail with EOF; passing `HTTPS_PROXY=http://127.0.0.1:7897` / `HTTP_PROXY` to `gh` and `git -c http.proxy=http://127.0.0.1:7897 -c http.sslBackend=schannel push` with retries and `GIT_TERMINAL_PROMPT=0` is reliable.
- **CI (`ci.yml`) and releases**:
  - Triggers: push to `main` and `v*` tags, PRs, `workflow_dispatch`; `concurrency` cancels in-progress runs per ref.
  - Jobs: `build-test-oracle` matrix (`windows-latest`, `ubuntu-latest` and `macos-latest`, timeout 150 min, `permissions: contents: read`), `asan` (`windows-latest`, step timeout 150 min, runs `run_asan.py --no-build --with-examples -- -j 2`), and `release` (tag-only `if: startsWith(github.ref, 'refs/tags/v')`, `needs: build-test-oracle`, `permissions: contents: write`).
  - To publish a release: bump `version` in `moon.mod`, run all gates locally, commit and push `main`, create and push annotated tag `v<version>` matching `moon.mod` version (CI fails fast if tag != `v` + `moon.mod` version). CI builds the release `download_tool` binary + smoke screenshot, packages `download_tool-<tag>-windows-x86_64.zip` with README/LICENSE, and runs `gh release create` with `--generate-notes` and an English `--notes`. Do not pre-create the GitHub Release manually for that tag — let the `release` job create it and upload the asset.
