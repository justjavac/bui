# Agent skills for `bui`

Eight task-oriented skills for AI coding agents working with `bui`: seven for people **building desktop apps with `bui`** and one for contributors **changing `bui` itself**. Each skill is a short executable workflow plus a symptom/pitfall table; deep dives live in `references/` files loaded only when needed.

Canonical package references stay in the per-package [`README.mbt.md`](../README.mbt.md) files (`src/README.mbt.md`, `src/kit/README.mbt.md`, `rabbita/src/README.mbt.md`, `rabbita/src/style/README.mbt.md`, `rabbita/src/html/README.mbt.md`, `src/ext/README.mbt.md`) and [`docs/`](../docs) (`style-reference.md`, `ext-reference.md`, `rabbita-parity.md`, `kit-coverage.md`, `testing.md`). Skills link to those references instead of copying full API tables that would drift.

## Installing with `npx skills`

The `skills` CLI discovers the `skills/` directory in a GitHub repository and installs skills into `.agents/skills/<name>/` (or `~/.agents/skills/` with `-g`), linking them for hosts such as Claude Code, Codex, Cursor and OpenCode:

```bash
npx skills add justjavac/bui --list                    # list available skills
npx skills add justjavac/bui --skill bui-app           # install one skill
npx skills add justjavac/bui --skill '*' -g            # install all skills at user level
npx skills add /path/to/local/bui --skill bui-app      # install from a local checkout
```

Local installs into `.agents/`, `.claude/` and `skills-lock.json` are gitignored so installed copies are not committed back into this repository.

## Choosing a skill

| Skill | Use it when | Main tools / entry points |
|---|---|---|
| [`bui-app`](./bui-app/SKILL.md) | Creating an app, wiring a local `bui` dependency with `moon.work`, linking native C libs, designing `model`/`Msg`/`update`/`view`, choosing a window vs coroutine-async vs headless host, porting from Rabbita | `moon work init`, `gen_link_config.py --print-flags`, `@ui.elmish`, `App::run`, `App::run_cli`, `@async_window.run_window` |
| [`bui-ui-html-style`](./bui-ui-html-style/SKILL.md) | Building views with `@html` and typed `@style`, layouts, colors, hover/focus states, transitions/keyframes, form controls, scrolling, custom paint callbacks | `@html`, `@style.Style`, `@ui.canvas`, `Attrs` |
| [`bui-kit-ffi`](./bui-kit-ffi/SKILL.md) | Using `@kit` directly without TEA (node trees, windows, `Host` events, `Raster`), custom-drawn `@kit` apps (DPI coordinates, redraw gating, partial damage, bounded caches), external event-loop wake, tray window teardown, dropping to `@bui` via `.raw()`, handle ownership and callback lifetimes | `@kit.Node/Context/Window/Raster`, `reset_damage`/`invalidate_rect`/`draw_clip`, `external_loop_*`, `.raw()`, `.free()` |
| [`bui-ext-canvas-shell`](./bui-ext-canvas-shell/SKILL.md) | Native control islands outside `@ui`, display-list `Canvas` / `Painter`, shader effects with fallback, render targets, docking screens, tray/notifications/dialogs/clipboard, close-to-tray window destroy/restore | `@ext.IslandHost`, `Canvas`, `Painter`, `Fx`, `ShaderEffect`, `Screen`, `Shell`, `Tray` |
| [`bui-testing`](./bui-testing/SKILL.md) | Headless `Session` tests, virtual-clock timers and input, storyboards/screenshots without a display, deterministic visual baselines, incremental-vs-full paint equivalence, stable async/network integration tests | `mount_headless`, `Session::click_id/type_text/tick`, `Session::save_png`, `Context::render`, `App::run_cli`, `golden.py` |
| [`bui-debug`](./bui-debug/SKILL.md) | Build/link errors (`LNK2019`, `-lbui_*`), MoonBit dependency/visibility errors, `0xc0000139` ASan startup failures, missing/boxed/wrong glyphs, non-deterministic pixels | `moon check/test`, `gen_link_config.py`, `build_kit.py`, `run_asan.py` |
| [`bui-performance`](./bui-performance/SKILL.md) | Benchmarking or profiling slow frames, startup/size regressions, choosing C kit profiles, interpreting `BUI_PROFILE`/kit counters, running `perf_bench`/`perf_budget.py`, optimizing custom-drawn `@kit` redraw/damage/caches | release builds, `BUI_PROFILE`, `BUI_GPU`, `perf_bench`, `perf_budget.py`, `build_kit.py`, `BUI_CHECK_DAMAGE` |
| [`bui-framework`](./bui-framework/SKILL.md) | Modifying `bui` itself: layering rules, upstream C snapshot sync, code generators, `gen-link-config` blocks, all release quality gates, CI | `verify_all.py`, `gen_*.py --check`, `sync_upstream.py --check` |

Selection rule: if you are writing an app that imports `justjavac/bui`, start with `bui-app` (or `bui-kit-ffi` for non-TEA `@kit` apps) plus `bui-ui-html-style` and `bui-testing` as needed; `bui-debug` is the fallback for any unexpected failure; use `bui-performance` when measuring or optimizing runtime speed or binary size. If you are editing files inside `src/kit`, `rabbita/src`, `src/ext` or the root `@bui` bindings of this repository, use `bui-framework`.

## Maintenance conventions

- **English everywhere**: all `SKILL.md`, `references/*.md` and `skills/README.md` prose and frontmatter descriptions are English only (the repository language rule applies to skills too; keep every `.md` file free of non-English prose).
- **Valid YAML frontmatter**: `name` matches the directory name exactly; `description` uses a folded block scalar (`>-`) so colons or punctuation can never turn into invalid YAML; `license` is `GPL-3.0-or-later`.
- **`description` states triggers, not a feature list**: describe user intents and scenarios that should load the skill, since it is the only text visible before the skill is loaded.
- **Workflows and pitfalls, not duplicated tables**: give a sequence of commands, a verification step, and a symptom-to-cause table. Point to the owning `README.mbt.md` or `docs/*.md` for exhaustive option tables; when mentioning changing numbers (test counts, file counts), state the command that computes them.
- **Code snippets must compile**: verify MoonBit snippets against the real packages before committing them (compile in a scratch external package using `moon.work` + `--print-flags` link flags, run them headless where possible, then delete the scratch package). Prefer small self-contained examples over pseudocode that calls private helpers.
- **Respect the three layers and upstream rules**: never suggest CSS string styling in `@ui`, editing `third_party/bui`, editing `*_gen.mbt` by hand, or putting `native-stub` / `extern "c"` inside `src/kit` (see `AGENTS.md` and `bui-framework`).
