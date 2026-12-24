#!/usr/bin/env python3
"""K3 coverage: every C API function in scripts/api_spec.json has an `@bui` wrapper.

Every public C function in `api_spec.json` must be reachable from a C symbol
bound via `extern "c"` in handwritten or generated non-test `.mbt` files under
`src/`, following calls through wrapper/helper function bodies in comment-stripped
`src/wrapper_manual.c` and `src/wrapper_gen.c`. Comments, uncalled C helpers, and
unbound internal calls never count as `@bui` wrappers.

Usage: python scripts/check_coverage.py
"""

from __future__ import annotations

import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = json.load(open(os.path.join(ROOT, "scripts", "api_spec.json"), encoding="utf-8"))

ANDROID_EXCLUDED = [
    "BK_android_activity",
    "BK_android_assets",
    "BK_android_attach",
    "BK_android_detach",
]


def strip_comments(s: str, c_style: bool = False) -> str:
    s = re.sub(r"/\*.*?\*/", " ", s, flags=re.S)
    return re.sub(r"//[^\n]*", " ", s)


def extern_bound_symbols() -> set[str]:
    src_dir = os.path.join(ROOT, "src")
    bound: set[str] = set()
    for n in os.listdir(src_dir):
        if not (n.endswith(".mbt") and not n.endswith(("_test.mbt", "_wbtest.mbt"))):
            continue
        text = strip_comments(open(os.path.join(src_dir, n), encoding="utf-8").read())
        for sym in re.findall(r'extern\s+"c"\s+fn\b[\s\S]*?=\s*"([A-Za-z_][A-Za-z0-9_]*)"', text):
            bound.add(sym)
    return bound


def c_call_graph() -> dict[str, set[str]]:
    src_dir = os.path.join(ROOT, "src")
    c_all = ""
    for name in ("wrapper_manual.c", "wrapper_gen.c"):
        p = os.path.join(src_dir, name)
        if os.path.isfile(p):
            c_all += "\n" + strip_comments(open(p, encoding="utf-8").read())
    bodies: dict[str, list[str]] = {}
    for m in re.finditer(r"\b([A-Za-z_][A-Za-z0-9_]*)\s*\([^;{}]*\)\s*\{", c_all):
        fname = m.group(1)
        if fname in ("if", "for", "while", "switch"):
            continue
        i = m.end()
        depth = 1
        while i < len(c_all) and depth > 0:
            if c_all[i] == "{":
                depth += 1
            elif c_all[i] == "}":
                depth -= 1
            i += 1
        bodies.setdefault(fname, []).append(c_all[m.end() : i - 1])
    return {
        fn: set(re.findall(r"\b([A-Za-z_][A-Za-z0-9_]*)\s*\(", "\n".join(bs)))
        for fn, bs in bodies.items()
    }


def reachable_c_calls() -> set[str]:
    calls = c_call_graph()
    reached = extern_bound_symbols()
    stack = list(reached)
    while stack:
        cur = stack.pop()
        for nxt in calls.get(cur, ()):
            if nxt not in reached:
                reached.add(nxt)
                stack.append(nxt)
    return reached


def main() -> int:
    reached = reachable_c_calls()
    missing = [fn["name"] for fn in API if fn["name"] not in reached]

    total = len(API)
    wrapped = total - len(missing)
    print(f"check_coverage: {wrapped}/{total} C functions wrapped in @bui")
    print(f"  excluded (Android embedding, #ifdef __ANDROID__): {', '.join(ANDROID_EXCLUDED)}")
    if missing:
        print(f"  MISSING ({len(missing)}):")
        for m in missing:
            print("    " + m)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
