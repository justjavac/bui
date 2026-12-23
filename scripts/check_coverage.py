#!/usr/bin/env python3
"""K3 coverage: every C API function in scripts/api_spec.json has an `@bui` wrapper.

The four public headers declare 448 functions that the clang AST extracted into
scripts/api_spec.json (the 4 Android embedding functions inside `#ifdef
__ANDROID__` are not part of that list and are documented as excluded in
KIT_PLAN.md appendix B). Every function must be wrapped either by the generated
code (`mb_<name>` in src/wrapper_gen.c) or by hand (`mb_<name>` or `mbx_...` in
src/wrapper_manual.c registered through src/manual_*.mbt).

Usage: python scripts/check_coverage.py
"""

from __future__ import annotations

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = json.load(open(os.path.join(ROOT, "scripts", "api_spec.json"), encoding="utf-8"))

# Android embedding entry points live behind `#ifdef __ANDROID__` and are not in
# the clang extraction; listed here so the report names them.
ANDROID_EXCLUDED = [
    "BK_android_activity",
    "BK_android_assets",
    "BK_android_attach",
    "BK_android_detach",
]


def read(name: str) -> str:
    return open(os.path.join(ROOT, "src", name), encoding="utf-8").read()


def main() -> int:
    gen_c = read("wrapper_gen.c")
    man_c = read("wrapper_manual.c")
    manual_mbt = "".join(
        read(n) for n in os.listdir(os.path.join(ROOT, "src")) if n.startswith("manual_") and n.endswith(".mbt")
    )

    missing = []
    for fn in API:
        name = fn["name"]
        sym = "mb_" + name
        if re.search(r"\b" + re.escape(sym) + r"\s*\(", gen_c):
            continue
        if re.search(r"\b" + re.escape(sym) + r"\s*\(", man_c):
            continue
        # hand-written wrappers can use an mbx_ name; the C symbol itself must
        # be called from wrapper_manual.c (comments are stripped first)
        man_code = re.sub(r"/\*.*?\*/", "", man_c, flags=re.S)
        if re.search(r"\b" + re.escape(name) + r"\s*\(", man_code):
            continue
        if ('"' + sym + '"') in manual_mbt:
            continue
        missing.append(name)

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
    sys.exit(main())
