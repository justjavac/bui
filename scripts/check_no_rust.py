#!/usr/bin/env python3
"""Fail when Rust sources or manifests are present in the delivered tree.

Plan A: only MoonBit and C. `third_party/bui` is a whitelisted C snapshot of
the upstream kit (scripts/sync_upstream.py), so no `.rs`, `Cargo.toml` or
`Cargo.lock` may appear there or under `src/`, `scripts/` or the repository
root. Development scratch folders at the repository root (`_analysis/`,
`upstream_bui/`, `_build/`, `build/`, `target/`) and the moon package cache
(`.mooncakes/`, managed by the MoonBit toolchain; e.g. mizchi/zlib ships a
tools/rust_bench folder) are not part of the deliverable and are skipped.
Nested directories inside `src/`/`scripts/`/`third_party/` named `build` or
`target` ARE scanned so crates cannot hide inside delivered directories.
"""

from __future__ import annotations

import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKIP_ANYWHERE = {".git", "__pycache__", ".mooncakes"}
SKIP_AT_ROOT = {"_analysis", "upstream_bui", "_build", "build", "target"}
BAD_NAMES = {"Cargo.toml", "Cargo.lock"}
BAD_EXTS = {".rs"}


def scan(base: str, root: str | None = None) -> list[str]:
    root_abs = os.path.abspath(root if root is not None else ROOT)
    hits: list[str] = []
    if not os.path.isdir(base):
        return hits
    for dp, dn, fn in os.walk(base):
        if os.path.abspath(dp) == root_abs:
            skip = SKIP_ANYWHERE | SKIP_AT_ROOT
        else:
            skip = SKIP_ANYWHERE
        dn[:] = [d for d in dn if d not in skip]
        for n in fn:
            if n in BAD_NAMES or os.path.splitext(n)[1].lower() in BAD_EXTS:
                hits.append(os.path.join(dp, n))
    return hits


def main() -> int:
    hits = scan(ROOT)
    seen = set()
    unique = []
    for h in hits:
        r = os.path.relpath(h, ROOT)
        if r not in seen:
            seen.add(r)
            unique.append(r)
    if unique:
        print("Rust files found in the delivered tree:")
        for h in unique:
            print("  " + h)
        return 1
    print("check_no_rust: OK (no .rs / Cargo files outside scratch folders)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
