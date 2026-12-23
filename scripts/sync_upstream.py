#!/usr/bin/env python3
"""Copy the whitelisted BUI C runtime sources into third_party/bui.

The snapshot keeps only what is needed to build the C kit (bui_kit / bui_gpu /
bui_core) with CMake: no Rust bindings, no demos, no docs, no website.

Usage:
    python scripts/sync_upstream.py [--source DIR] [--check]

--source defaults to ./upstream_bui (a clone of the pinned upstream commit).
--check only verifies an existing snapshot against the whitelist rules.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEST = os.path.join(ROOT, "third_party", "bui")

# Directories copied as a whole. None of them contains Rust sources.
DIRS = ["core", "types", "gpu", "compat", "ui", "kit", "api"]

# Individual files copied as-is.
FILES = [
    "CMakeLists.txt",
    "features.cmake",
    "features.json",
    "LICENSE",
    "THIRD_PARTY_NOTICES.md",
    "CHANGELOG.md",
    "bindings/python/bui/_version.py",  # read by CMakeLists.txt for the version
]

# Public headers whose sha256 goes into upstream.lock.
LOCK_HEADERS = [
    "kit/include/BUI_kit.h",
    "kit/include/BUI_anim.h",
    "gpu/include/GPU_raster.h",
    "api/bui_c_api.h",
]

FORBIDDEN_EXT = (".rs", ".toml")  # Cargo.toml must never enter the snapshot


def sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def check_snapshot() -> int:
    if not os.path.isdir(DEST):
        print("third_party/bui: missing")
        return 1
    bad = []
    for dp, dn, fn in os.walk(DEST):
        for name in fn:
            if name.endswith(FORBIDDEN_EXT) or name == "Cargo.toml":
                bad.append(os.path.join(dp, name))
    if bad:
        print("forbidden files in third_party/bui:")
        for b in bad:
            print("  ", os.path.relpath(b, ROOT))
        return 1
    print("third_party/bui: ok (no Rust files)")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", default=os.path.join(ROOT, "upstream_bui"))
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()

    if args.check:
        return check_snapshot()

    src = os.path.abspath(args.source)
    if not os.path.isdir(src):
        print(f"source not found: {src}", file=sys.stderr)
        return 1
    if os.path.isdir(DEST):
        shutil.rmtree(DEST)
    os.makedirs(DEST, exist_ok=True)
    copied = 0
    for d in DIRS:
        s = os.path.join(src, d)
        if not os.path.isdir(s):
            print(f"missing dir in source: {d}", file=sys.stderr)
            return 1
        shutil.copytree(s, os.path.join(DEST, d))
        copied += 1
    for f in FILES:
        s = os.path.join(src, f)
        if not os.path.isfile(s):
            print(f"missing file in source: {f}", file=sys.stderr)
            return 1
        d = os.path.join(DEST, f)
        os.makedirs(os.path.dirname(d), exist_ok=True)
        shutil.copy2(s, d)
        copied += 1
    # Drop any Rust files that might live inside whitelisted dirs (defensive).
    removed = 0
    for dp, dn, fn in os.walk(DEST):
        for name in fn:
            if name.endswith(FORBIDDEN_EXT):
                os.remove(os.path.join(dp, name))
                removed += 1
    lock = {
        "upstream": "https://github.com/ppmpreetham/BUI",
        "commit": "67f0d7ac4efb2657244091be0c267116e8f75b05",
        "version": "0.6.0",
        "license": "GPL-3.0-or-later",
        "headers_sha256": {h: sha256(os.path.join(DEST, h)) for h in LOCK_HEADERS},
    }
    with open(os.path.join(ROOT, "upstream.lock"), "w", encoding="utf-8") as f:
        json.dump(lock, f, indent=2)
        f.write("\n")
    print(f"synced {copied} entries into third_party/bui (removed {removed} forbidden files)")
    return check_snapshot()


if __name__ == "__main__":
    sys.exit(main())
