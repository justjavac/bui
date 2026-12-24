#!/usr/bin/env python3
"""Extract typedef struct field lists from BUI public headers into scripts/structs_spec.json.

Usage:
  python scripts/extract_structs.py            # refresh scripts/structs_spec.json
  python scripts/extract_structs.py --check    # read-only check against structs_spec.json
  python scripts/extract_structs.py --dump     # also write debug dumps under _analysis/
"""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "scripts", "structs_spec.json")
HEADERS = [
    "third_party/bui/kit/include/BUI_kit.h",
    "third_party/bui/kit/include/BUI_anim.h",
    "third_party/bui/gpu/include/GPU_raster.h",
]


def strip_comments(s: str) -> str:
    s = re.sub(r"/\*.*?\*/", " ", s, flags=re.S)
    return re.sub(r"//[^\n]*", " ", s)


def extract() -> tuple[dict[str, list[str]], list[str]]:
    structs: dict[str, list[str]] = {}
    opaque: list[str] = []
    for h in HEADERS:
        text = strip_comments(io.open(os.path.join(ROOT, h), encoding="utf-8").read())
        i = 0
        while True:
            m = re.search(r"typedef\s+struct(?:\s+(\w+))?\s*\{", text[i:])
            if not m:
                break
            start = i + m.end()
            name = m.group(1)
            depth = 1
            j = start
            while j < len(text) and depth > 0:
                if text[j] == "{":
                    depth += 1
                elif text[j] == "}":
                    depth -= 1
                j += 1
            body = text[start : j - 1]
            tail = re.match(r"\s*(\w+)\s*;", text[j:])
            tname = tail.group(1) if tail else name
            fields = []
            for f in body.split(";"):
                f = " ".join(f.split())
                if f:
                    fields.append(f)
            if tname:
                structs[tname] = fields
            i = j + (tail.end() if tail else 0)
        for m in re.finditer(r"typedef\s+struct\s+(\w+)\s+(\w+)\s*;", text):
            if m.group(1) == m.group(2):
                opaque.append(m.group(1))
    return structs, sorted(set(opaque))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="verify structs_spec.json without writing")
    ap.add_argument("--dump", action="store_true", help="write debug typedef dump to _analysis/")
    args = ap.parse_args()

    structs, opaque = extract()
    if args.dump:
        os.makedirs(os.path.join(ROOT, "_analysis"), exist_ok=True)
        with io.open(os.path.join(ROOT, "_analysis", "typedefs.txt"), "w", encoding="utf-8", newline="\n") as f:
            f.write("OPAQUE: " + ", ".join(opaque) + "\n\n")
            for k in sorted(structs):
                f.write(f"typedef struct {k} {{\n")
                for fl in structs[k]:
                    f.write(f"    {fl};\n")
                f.write("};\n\n")

    cur_obj = None
    if os.path.isfile(OUT):
        with open(OUT, encoding="utf-8") as f:
            cur_obj = json.load(f)
    if args.check:
        if cur_obj != structs:
            print("scripts/structs_spec.json is out of date; run python scripts/extract_structs.py", file=sys.stderr)
            return 1
        print(f"structs_spec: OK ({len(structs)} structs match)")
        return 0

    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump(structs, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print(f"wrote scripts/structs_spec.json ({len(structs)} structs, {len(opaque)} opaque types)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
