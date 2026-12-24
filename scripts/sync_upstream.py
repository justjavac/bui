#!/usr/bin/env python3
"""Copy the whitelisted BUI C runtime sources into third_party/bui.

The snapshot keeps only what is needed to build the C kit (bui_kit / bui_gpu /
bui_core) with CMake: no Rust bindings, no demos, no docs, no website.

Usage:
    python scripts/sync_upstream.py [--source DIR] [--check]

--source defaults to ./upstream_bui (a clone of the pinned upstream commit).
--check verifies that `third_party/bui` has no Rust/Cargo files and matches the
recorded header hashes, file count, and aggregate content digest in `upstream.lock`.
Text files are hashed with CRLF normalized to LF (matching `.gitattributes`
`* text=auto eol=lf` and fresh CI checkouts); files containing NUL bytes are hashed
byte for byte (any edited, added, or deleted snapshot file fails the check).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEST = os.path.join(ROOT, "third_party", "bui")
LOCK_PATH = os.path.join(ROOT, "upstream.lock")

DIRS = ["core", "types", "gpu", "compat", "ui", "kit", "api"]

FILES = [
    "CMakeLists.txt",
    "features.cmake",
    "features.json",
    "LICENSE",
    "THIRD_PARTY_NOTICES.md",
    "CHANGELOG.md",
    "bindings/python/bui/_version.py",
]

LOCK_HEADERS = [
    "kit/include/BUI_kit.h",
    "kit/include/BUI_anim.h",
    "gpu/include/GPU_raster.h",
    "api/bui_c_api.h",
]

FORBIDDEN_EXT = (".rs", ".toml")


def normalize_text_bytes(data: bytes) -> bytes:
    """Normalize CRLF to LF for text payloads so hashes match LF git blobs on every OS."""
    if b"\0" in data:
        return data
    return data.replace(b"\r\n", b"\n")


def file_sha256(path: str) -> str:
    with open(path, "rb") as f:
        data = f.read()
    return hashlib.sha256(normalize_text_bytes(data)).hexdigest()


def is_forbidden_rel(rel: str) -> bool:
    base = rel.replace("\\", "/").split("/")[-1]
    return base in ("Cargo.toml", "Cargo.lock") or base.endswith(FORBIDDEN_EXT) or base.endswith(".pyc")


def snapshot_digest(base_dir: str) -> tuple[int, str]:
    """Aggregate sha256 over sorted (posix relpath, per-file sha256) of non-forbidden files."""
    rels: list[str] = []
    for dp, dn, fn in os.walk(base_dir):
        dn[:] = sorted(d for d in dn if d != "__pycache__")
        for name in sorted(fn):
            full = os.path.join(dp, name)
            rel = os.path.relpath(full, base_dir).replace("\\", "/")
            if not is_forbidden_rel(rel):
                rels.append(rel)
    rels.sort()
    h = hashlib.sha256()
    for rel in rels:
        h.update(rel.encode("utf-8"))
        h.update(b"\0")
        h.update(file_sha256(os.path.join(base_dir, rel.replace("/", os.sep))).encode("ascii"))
        h.update(b"\n")
    return len(rels), h.hexdigest()


def load_lock() -> dict:
    if not os.path.isfile(LOCK_PATH):
        return {}
    with open(LOCK_PATH, encoding="utf-8") as f:
        return json.load(f)


def check_snapshot() -> int:
    if not os.path.isdir(DEST):
        print("third_party/bui: missing")
        return 1
    bad: list[str] = []
    for dp, _dn, fn in os.walk(DEST):
        for name in fn:
            full = os.path.join(dp, name)
            rel = os.path.relpath(full, DEST)
            if is_forbidden_rel(rel):
                bad.append(rel)
    if bad:
        print("forbidden files in third_party/bui:")
        for b in bad:
            print("  ", b)
        return 1

    lock = load_lock()
    if not lock.get("headers_sha256"):
        print("upstream.lock missing or lacks headers_sha256")
        return 1
    for h, expected in lock["headers_sha256"].items():
        p = os.path.join(DEST, h.replace("/", os.sep))
        if not os.path.isfile(p):
            print(f"snapshot header missing: {h}")
            return 1
        if file_sha256(p) != expected:
            print(f"snapshot header hash mismatch vs upstream.lock: {h}")
            return 1

    count, digest = snapshot_digest(DEST)
    if "file_count" not in lock or "snapshot_sha256" not in lock:
        print("upstream.lock lacks file_count / snapshot_sha256 (run sync_upstream.py to update lock)")
        return 1
    if count != lock["file_count"] or digest != lock["snapshot_sha256"]:
        print(
            "third_party/bui content differs from upstream.lock "
            f"(files {count} vs {lock['file_count']}, digest match={digest == lock['snapshot_sha256']})"
        )
        crlf_files: list[str] = []
        for dp, _dn, fn in os.walk(DEST):
            for name in fn:
                full = os.path.join(dp, name)
                with open(full, "rb") as f:
                    raw = f.read()
                if b"\0" not in raw and b"\r\n" in raw:
                    crlf_files.append(os.path.relpath(full, DEST).replace("\\", "/"))
        if crlf_files:
            print(f"note: {len(crlf_files)} file(s) still contain CRLF line endings (hashes normalize them), e.g. {crlf_files[:5]}")
        return 1

    print(f"third_party/bui: ok ({count} files match upstream.lock, no Rust files)")
    return 0


def git_head(src: str) -> str | None:
    try:
        r = subprocess.run(
            ["git", "-c", "safe.directory=*", "-C", src, "rev-parse", "HEAD"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=20,
        )
        if r.returncode == 0 and r.stdout.strip():
            return r.stdout.strip()
    except Exception:
        pass
    return None


def write_lock_atomic(lock: dict) -> None:
    fd, tmp = tempfile.mkstemp(prefix=".upstream.lock.", dir=ROOT)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as f:
            json.dump(lock, f, indent=2)
            f.write("\n")
        os.replace(tmp, LOCK_PATH)
    except Exception:
        if os.path.isfile(tmp):
            os.remove(tmp)
        raise


def sync_from_source(src: str) -> int:
    missing = [d for d in DIRS if not os.path.isdir(os.path.join(src, d))]
    missing += [f for f in FILES if not os.path.isfile(os.path.join(src, f))]
    if missing:
        print(f"missing entries in source {src}: {missing}", file=sys.stderr)
        return 1

    prev_lock = load_lock()
    commit = git_head(src) or prev_lock.get("commit")
    if not commit:
        print(f"cannot determine upstream commit for {src} (no git HEAD or existing upstream.lock)", file=sys.stderr)
        return 1
    vtext = open(os.path.join(src, "bindings/python/bui/_version.py"), encoding="utf-8").read()
    vm = re.search(r'__version__\s*=\s*"([^"]+)"', vtext)
    version = vm.group(1) if vm else prev_lock.get("version", "0.6.0")

    os.makedirs(os.path.dirname(DEST), exist_ok=True)
    parent = os.path.dirname(DEST)
    tmp_dest = tempfile.mkdtemp(prefix=".bui-sync-", dir=parent)
    backup_dest = os.path.join(parent, ".bui-sync-backup")
    if os.path.exists(backup_dest):
        shutil.rmtree(backup_dest)
    try:
        for d in DIRS:
            s = os.path.join(src, d)
            shutil.copytree(s, os.path.join(tmp_dest, d), ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
        for f in FILES:
            s = os.path.join(src, f)
            d = os.path.join(tmp_dest, f)
            os.makedirs(os.path.dirname(d), exist_ok=True)
            shutil.copy2(s, d)
        removed = 0
        for dp, _dn, fn in os.walk(tmp_dest):
            for name in list(fn):
                full = os.path.join(dp, name)
                if is_forbidden_rel(os.path.relpath(full, tmp_dest)):
                    os.remove(full)
                    removed += 1
                    continue
                with open(full, "rb") as fh:
                    raw = fh.read()
                norm = normalize_text_bytes(raw)
                if norm != raw:
                    with open(full, "wb") as fh:
                        fh.write(norm)

        count, digest = snapshot_digest(tmp_dest)
        lock = {
            "upstream": prev_lock.get("upstream", "https://github.com/ppmpreetham/BUI"),
            "commit": commit,
            "version": version,
            "license": prev_lock.get("license", "GPL-3.0-or-later"),
            "headers_sha256": {
                h: file_sha256(os.path.join(tmp_dest, h.replace("/", os.sep))) for h in LOCK_HEADERS
            },
            "file_count": count,
            "snapshot_sha256": digest,
        }

        swapped = False
        if os.path.isdir(DEST):
            os.rename(DEST, backup_dest)
        os.rename(tmp_dest, DEST)
        swapped = True
        try:
            write_lock_atomic(lock)
        except Exception:
            os.rename(DEST, tmp_dest)
            if os.path.isdir(backup_dest):
                os.rename(backup_dest, DEST)
            raise
        if os.path.isdir(backup_dest):
            shutil.rmtree(backup_dest)
        shutil.rmtree(tmp_dest, ignore_errors=True)
        print(f"synced {len(DIRS) + len(FILES)} entries ({count} files) into third_party/bui (removed {removed} forbidden files)")
        return check_snapshot()
    except Exception:
        shutil.rmtree(tmp_dest, ignore_errors=True)
        if not os.path.isdir(DEST) and os.path.isdir(backup_dest):
            os.rename(backup_dest, DEST)
        raise


def refresh_lock_from_snapshot() -> int:
    """Record lock hashes of the current snapshot without touching third_party/bui."""
    if not os.path.isdir(DEST):
        print("third_party/bui missing")
        return 1
    lock = load_lock()
    lock["headers_sha256"] = {h: file_sha256(os.path.join(DEST, h.replace("/", os.sep))) for h in LOCK_HEADERS}
    count, digest = snapshot_digest(DEST)
    lock["file_count"] = count
    lock["snapshot_sha256"] = digest
    write_lock_atomic(lock)
    return check_snapshot()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", default=os.path.join(ROOT, "upstream_bui"))
    ap.add_argument("--check", action="store_true")
    ap.add_argument(
        "--relock",
        action="store_true",
        help="record upstream.lock hashes for the existing third_party/bui snapshot without modifying it",
    )
    args = ap.parse_args()

    if args.check:
        return check_snapshot()
    if args.relock:
        return refresh_lock_from_snapshot()

    src = os.path.abspath(args.source)
    if not os.path.isdir(src):
        print(f"source not found: {src}", file=sys.stderr)
        return 1
    return sync_from_source(src)


if __name__ == "__main__":
    sys.exit(main())
