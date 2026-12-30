#!/usr/bin/env python3
"""Compare our `@ui` packages against rabbita 0.18.0 interfaces.

Reads the pinned rabbita mbti snapshots in `scripts/rabbita_mbti/` and our
generated `rabbita/src/**/pkg.generated.mbti` files (run `moon info --target native`
first). Prints a summary; `--write` regenerates `docs/rabbita-parity.md` and
`--check` fails on unexcluded top-level or method gaps as well as on
`docs/rabbita-parity.md` drift. HTML source drift is checked separately by
`scripts/gen_html.py --check`.
"""

from __future__ import annotations

import argparse
import os
import re
import sys

import gen_html
from proc_utils import configure_stdio

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "scripts", "rabbita_mbti")
DOC = os.path.join(ROOT, "docs", "rabbita-parity.md")

# functions we intentionally do not mirror (reason in the table)
EXCLUDED = {
    "html": {
        "style_tag": "no CSS/style elements; typed Style is used instead",
        "from_vnode": "no virtual DOM in the native runtime (`Html` is the render tree)",
        "to_virtual_dom": "no virtual DOM in the native runtime (`Html` is the render tree)",
    },
    "root": {
        "cell": "deprecated in rabbita",
        "cell_with_emit": "deprecated in rabbita",
        "simple_cell": "deprecated in rabbita",
        "simple_cell_with_emit": "deprecated in rabbita",
        "static_cell": "deprecated in rabbita",
    },
    "cmd": {},
    "sub": {
        "on_url_changed": "no URL/DOM in desktop runtime",
        "on_url_request": "no URL/DOM in desktop runtime",
    },
}


def parse_mbti(path: str) -> dict[str, list[str]]:
    """Collect top-level functions, lets, types, type methods and re-exports."""
    out = {"fn": [], "let": [], "type": [], "method": [], "using": []}
    if not os.path.isfile(path):
        return out
    lines = open(path, encoding="utf-8").read().splitlines()
    deprecated_next = False
    for line in lines:
        if line.startswith("#deprecated"):
            deprecated_next = True
            continue
        m = re.match(r"^pub fn(?:\[[^\]]+\])? ([A-Za-z_][A-Za-z0-9_]*)\((.*)$", line)
        if m:
            if not deprecated_next:
                out["fn"].append(m.group(1))
            deprecated_next = False
            continue
        m = re.match(r"^pub fn(?:\[[^\]]+\])? ([A-Za-z_][A-Za-z0-9_]*)::([A-Za-z_][A-Za-z0-9_]*)\((.*)$", line)
        if m and not deprecated_next:
            out["method"].append(f"{m.group(1)}::{m.group(2)}")
            deprecated_next = False
            continue
        m = re.match(r"^pub let ([A-Za-z_][A-Za-z0-9_]*)", line)
        if m:
            if not deprecated_next:
                out["let"].append(m.group(1))
            deprecated_next = False
            continue
        m = re.match(r"^pub (?:all\()?(?:enum|struct|type) ([A-Za-z_][A-Za-z0-9_]*)", line)
        if m and not deprecated_next:
            out["type"].append(m.group(1))
        m = re.match(r"^pub using @[A-Za-z0-9_/]+ \{(.*)\}", line)
        if m:
            for part in m.group(1).split(","):
                part = part.strip()
                if not part or part.startswith("type ") or part.startswith("trait "):
                    continue
                name = part.split(" as ")[0].strip()
                out["using"].append(name)
        deprecated_next = False
    return out


def our(area: str) -> dict[str, list[str]]:
    path = os.path.join(ROOT, "rabbita", "src", "pkg.generated.mbti")
    if area != "root":
        path = os.path.join(ROOT, "rabbita", "src", area, "pkg.generated.mbti")
    return parse_mbti(path)


def ref(area: str) -> dict[str, list[str]]:
    return parse_mbti(os.path.join(REF, area + ".mbti"))


def top_names(info: dict[str, list[str]]) -> set[str]:
    return set(info["fn"]) | set(info["let"]) | set(info["using"])


def diff_report(area: str) -> dict:
    r = ref(area)
    o = our(area)
    rb = top_names(r)
    ob = top_names(o)
    excluded = EXCLUDED.get(area, {})
    missing = sorted(n for n in rb - ob if n not in excluded)
    missing_excluded = sorted(n for n in rb - ob if n in excluded)
    extra = sorted(ob - rb)
    rmethods = set(r["method"])
    omethods = set(o["method"])
    excluded_methods = sorted(
        m for m in rmethods - omethods if m.split("::", 1)[-1] in excluded
    )
    miss_methods = sorted(
        m for m in rmethods - omethods if m.split("::", 1)[-1] not in excluded
    )
    extra_methods = sorted(omethods - rmethods)
    return {
        "ref_names": rb,
        "our_names": ob,
        "missing": missing,
        "missing_excluded": missing_excluded,
        "extra": extra,
        "miss_methods": miss_methods,
        "excluded_methods": excluded_methods,
        "extra_methods": extra_methods,
    }


def render_doc(reports, areas) -> str:
    """Returns the full content of docs/rabbita-parity.md (generated file)."""
    lines = []
    lines.append("# rabbita 0.18.0 Alignment Report")
    lines.append("")
    lines.append("Generated by `python scripts/check_rabbita_parity.py --write` (`--check` verifies that there is no drift); do not edit by hand. Interface snapshots of rabbita 0.18.0 are stored in `scripts/rabbita_mbti/` (`pkg.generated.mbti`, Apache-2.0).")
    lines.append("")
    lines.append("## Overview")
    lines.append("")
    lines.append("| Package | Our package | Identically named top-level symbols | Notes |")
    lines.append("|---|---|---|---|")
    pkg_map = {
        "root": ("@ui", "justjavac/bui-rabbita"),
        "html": ("@html", "justjavac/bui-rabbita/html"),
        "cmd": ("@cmd", "justjavac/bui-rabbita/cmd"),
        "sub": ("@sub", "justjavac/bui-rabbita/sub"),
    }
    _e, _a, n_elem, attr_total, attr_gen = gen_html.generate()
    attr_manual = attr_total - attr_gen
    notes = {
        "root": "Val incremental graph (pull-based memoization + `assoc/assoc_by`), state machines, App (`run`/`mount`/`hydrate`/`mount_headless`), headless/window runtime",
        "html": f"{n_elem} element constructors (generated by `scripts/gen_html.py`) + {attr_total} Attrs methods ({attr_gen} generated + {attr_manual} hand-written) + Html construction/rendering/structural equality (`equal`/`not_equal`); `style? : @style.Style`",
        "cmd": "Cmd/Emit/EffectKind/Op/Runner/Injector/Extension; none/batch/delay/custom_cmd; async effect/perform/attempt run via the built-in `run_async_main` from `moonbitlang/core/async`",
        "sub": "Sub data model and all non-URL subscription constructors; runtime drives `diff/load/unload` and built-in subscriptions (every/animation_frame/key_down/key_up/mouse_move/resize/scroll/visibility_change)",
    }
    for a in areas:
        rep = reports[a]
        total = len(rep["ref_names"])
        matched = len(rep["ref_names"] & rep["our_names"])
        alias, path = pkg_map[a]
        lines.append(f"| `{a}` | `{path}` (`{alias}`) | {matched}/{total} | {notes[a]} |")
    lines.append("")
    lines.append("## Per-Package Differences (Complete List)")
    lines.append("")
    for a in areas:
        rep = reports[a]
        lines.append(f"### {a}")
        lines.append("")
        lines.append(
            f"- Top-level symbols: {len(rep['ref_names'])} in rabbita, {len(rep['ref_names'] & rep['our_names'])} matched by name"
        )
        if rep["missing_excluded"]:
            lines.append("- Intentionally not provided:")
            for n in rep["missing_excluded"]:
                lines.append(f"  - `{n}`: {EXCLUDED[a][n]}")
        if rep["excluded_methods"]:
            lines.append("- Intentionally omitted methods:")
            for n in rep["excluded_methods"]:
                name = n.split("::", 1)[-1]
                lines.append(f"  - `{n}`: {EXCLUDED[a][name]}")
        if rep["missing"]:
            lines.append("- Not yet provided (planned for follow-up):")
            for n in rep["missing"]:
                lines.append(f"  - `{n}`")
        if rep["miss_methods"]:
            lines.append("- Missing methods: " + ", ".join(f"`{m}`" for m in rep["miss_methods"]))
        if rep["extra"]:
            lines.append("- Additional top-level symbols in our implementation: " + ", ".join(f"`{m}`" for m in rep["extra"]))
        lines.append("")

    lines.append("## Key Semantic Differences")
    lines.append("")
    lines.append("| Item | rabbita 0.18.0 | This implementation | Rationale / Notes |")
    lines.append("|---|---|---|---|")
    lines.append(
        "| Styling | `class` + CSS strings / `style? : Array[String]` | Typed `style? : @style.Style` builder; `class?` is an identifier only | kit has no CSS; see `docs/style-reference.md` |"
    )
    lines.append(
        f"| HTML attributes | {attr_total} `Attrs::*` methods | All {attr_total}: {attr_gen} attribute/event setters generated into `attrs_gen.mbt` by `scripts/gen_html.py` plus {attr_manual} hand-written ones (`build`, `class`/`id`/`title`/`hidden` fields, `inner_html`, `style`/`style_attr`, `attribute`/`data_set`/`value_prop`/`value_int`/`scope`/`target`); plus `empty/get/has/set_*/merge/copy/dispatch/with_*` | `style_tag` has no counterpart (use `style? : @style.Style`) |"
    )
    lines.append(
        "| `Html` equality | `Html::equal/not_equal` (VNode structural equality); `from_vnode`/`to_virtual_dom` | `equal`/`not_equal` recursively compare tags/text/attributes/children (`Style` compared by value, event handlers by event name); `from_vnode`/`to_virtual_dom` are not provided | No virtual DOM; `Html` is the render tree |"
    )
    lines.append(
        "| `Val` | Push-based incremental graph (cutoff/map/assoc/switch) | Pull-based + memoized by `Eq`; `map/map2..9/view/view2..9/switch/switch_by/enumerate/enumerate_by` and `assoc/assoc_by` (caches child `Val`s by key, memoizes `@vector.Vector` output by `Eq`) are all implemented | Observable results are identical |"
    )
    lines.append(
        "| `App::run` | `mount(element_id)` / `hydrate` (JS) | `run(title?, width?, height?, gpu?, resizable?, theme?, scale?)` native window; `mount(element_id)`/`hydrate()` start the same native window as source-compatible aliases (no DOM, mount point ignored); `mount_headless` offscreen session (tests/screenshots); `mount_window` returns a non-blocking `WindowHost` (`pump`/`wake_delay`/`is_open`/`free`) for external main-thread event loops such as `moonbitlang/core/async` `ExternalEventLoop` to drive the window | Native desktop has no DOM/SSR |"
    )
    lines.append(
        "| Command runtime | Full scheduler, async effects, URL subscriptions, event bindings | `Op/Runner/Context/Scheduler/Injector/Extension` and `Cmd` batching tree are complete; `delay`/`custom_cmd` run on a virtual clock; `effect/perform/attempt` run the async function via `run_async_main` by default (a blocking bridge under a synchronous host / default `App::run`); background concurrent I/O tasks can spawn coroutines in the main-thread `TaskGroup` together with the `WindowHost` external event loop or `Sub` polling (pure `.mbt` coroutine implementation in `dev/src/examples/download_tool`) | Under the default synchronous `App::run`, `@cmd`'s `run_async_main` is still a blocking bridge; non-blocking coroutine concurrency requires pairing with a `core/async` event loop |"
    )
    lines.append(
        "| Subscription runtime | `diff` + Host subscriptions | `create_state` runs `diff_subs` at initialization and after every model change (unload/update_tagger/load); all built-in subscriptions are driven: `every` (virtual clock inside `Session`; driven by real elapsed time via `win.timer` under windowed `App::run`), `animation_frame`, `key_down`/`key_up`, `mouse_move`, `resize`, `scroll`, `visibility_change`; `Session` events and `tick` trigger fan-out | URL subscriptions are not provided |"
    )
    lines.append(
        "| Event states | `:hover/:active/:focus/:disabled` pseudo-classes | `Style::hover/active/focus/disabled` and `resolve(flags=)`; the runtime maintains hover/active/focus/disabled flags from hit testing and passes them into resolution; `Session::hovered/focused/state_flags` can be queried; disabled nodes do not fire click; element-level `focus`/`blur` events (non-bubbling) are dispatched on focus changes | Focus/activation uses a single-node model (not the DOM focus ring) |"
    )
    lines.append(
        "| Text layout | Browser text layout | UAX#14 line breaking (`unicode-segmentation`), greedy wrapping with grapheme-level breaking of overlong words, multi-line/center/right alignment and line height, `letter_spacing`, whitespace collapsing and preservation (Normal/NoWrap/Pre/PreWrap), `text_overflow: Ellipsis` (single-line and height-limited truncation), ASCII `text-transform`, measurement caching; text leaves and `crater-layout` layout iterations converge (<=4 rounds) | ASCII `text-transform` is supported; bidirectional text and multi-font fallback are not yet implemented |"
    )
    lines.append(
        "| Painting | Full CSS (transform/filter/backdrop/gradients etc.) | Solid/linear/radial gradient backgrounds, rounded corners and borders, shadows, `opacity`, `z-index` stacking, `overflow` scrolling and clipping, plus `transform`/`perspective`/`filter`/`backdrop`/`clip-path`/`mix-blend-mode` etc. (per-item semantics in `docs/style-reference.md`) | Custom software rasterizer; exact semantics and boundaries are defined by `docs/style-reference.md` |"
    )
    lines.append(
        "| Text input | Native DOM input/textarea/select editing | `<input>` (text/search/number/password/checkbox/radio/range), `<textarea>` and `<select>` automatically map to `@ext.IslandHost` native kit controls (real caret/selection/clipboard/undo/IME, radio grouping, range stepping, select popup); `on_input` fires live values, `on_change` fires on blur/Enter/selection change; controlled `value`/`checked`/`selected` and `placeholder`/`disabled`/`read_only` sync; native pixels composite at element paint stage inheriting ancestor `transform`/`filter`/`clip-path`/clipping/corner radius and element `opacity`, pointer/wheel/hit coordinates inverse-mapped by transform; `read_only` is focusable but filters editing keys (allows navigation/selection/Ctrl+A/Ctrl+C); `Session::native_input_count/native_input_text/native_input_checked/native_select_index` can be queried | `select` maps single-select only (`multiple` is unmapped); non-ASCII `text-transform` and bidirectional text are not implemented |"
    )
    lines.append(
        "| Animations | CSS transition/keyframes | `Easing` (Linear/Ease/EaseIn/EaseOut/EaseInOut/CubicBezier/Steps), `Transition`, `Keyframes`, `Animation` (delay/iterations/direction/fill_mode), `interpolate_computed`, `Style::transition/animation`; `Session::compute_nodes` advances transitions and keyframes (`Session` uses a virtual clock; windowed `App::run` advances `tick` by real monotonic elapsed time and wakes on demand via `win.timer`) | Per-property interpolation ranges and animation notes are in `docs/style-reference.md` |"
    )
    lines.append("")
    lines.append("## Verification")
    lines.append("")
    lines.append("- `moon test --target native`: full native test suite (measured baseline and breakdown are recorded in `docs/testing.md`; totals are not hardcoded here to avoid going stale)")
    lines.append(f"- `python scripts/gen_html.py --check`: {n_elem} constructors + {attr_gen} generated `Attrs` methods with zero drift ({attr_total} Attrs methods in total)")
    lines.append("- `python scripts/check_rabbita_parity.py --check`: 0 unexcluded gaps in top-level symbols and methods, and this document is up to date")
    lines.append("- Examples: `dev/src/examples/rabbit_counter` (rabbita counter with only package names changed) and `rabbit_counter_styled` render PPM headlessly and drive the counter via clicks")
    lines.append("")
    return "\n".join(lines) + "\n"


def main() -> int:
    configure_stdio()
    ap = argparse.ArgumentParser()
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--write", action="store_true", help="regenerate docs/rabbita-parity.md")
    g.add_argument("--check", action="store_true", help="also fail if docs/rabbita-parity.md is stale")
    args = ap.parse_args()

    areas = ["root", "html", "cmd", "sub"]
    reports = {a: diff_report(a) for a in areas}
    ok = True
    for a in areas:
        rep = reports[a]
        total = len(rep["ref_names"])
        matched = len(rep["ref_names"] & rep["our_names"])
        print(f"{a}: {matched}/{total} top-level names present")
        if rep["missing"]:
            print(f"  missing: {', '.join(rep['missing'])}")
            ok = False
        if rep["missing_excluded"]:
            print(f"  excluded (documented): {', '.join(rep['missing_excluded'])}")
        if rep["excluded_methods"]:
            print(f"  excluded methods (documented): {', '.join(rep['excluded_methods'])}")
        if rep["miss_methods"]:
            print(f"  missing methods: {', '.join(rep['miss_methods'])}")
            ok = False

    text = render_doc(reports, areas)
    if args.write:
        with open(DOC, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print(f"wrote {DOC}")
    elif args.check:
        cur = None
        if os.path.isfile(DOC):
            with open(DOC, encoding="utf-8") as f:
                cur = f.read()
        if cur != text:
            ok = False
            print("docs/rabbita-parity.md is out of date; run `python scripts/check_rabbita_parity.py --write`")

    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
