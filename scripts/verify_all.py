#!/usr/bin/env python3
"""Runs every repository verification gate in one command.

Usage: python scripts/verify_all.py [--with-asan] [--with-oracle]

Always runs: moon tests, C API coverage (448/448), @kit coverage, zero-Rust
check, generated HTML/Attrs drift check, rabbita parity, style coverage,
golden self-test and demo golden comparison (screenshots/storyboards). Optional: C oracle byte-comparison (needs build/oracle
binaries, --no-cmake) and ASan run (needs build/kit-full-asan).
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def run(name: str, cmd: list[str], timeout: int = 3600) -> bool:
    t0 = time.time()
    try:
        p = subprocess.run(
            cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout
        )
    except subprocess.TimeoutExpired:
        print(f"[FAIL] {name} (timeout {timeout}s after {time.time() - t0:.1f}s)")
        return False
    out = (p.stdout or "") + (p.stderr or "")
    tail = "\n".join(out.strip().splitlines()[-3:])
    ok = p.returncode == 0
    print(f"[{'OK' if ok else 'FAIL'}] {name} ({time.time() - t0:.1f}s)")
    if not ok or os.environ.get("VERBOSE"):
        print(tail)
    return ok


def moon_pkg_has_asan() -> bool:
    for dp, _dn, fn in os.walk(os.path.join(ROOT, "src")):
        if "moon.pkg" in fn:
            if "fsanitize" in open(os.path.join(dp, "moon.pkg"), encoding="utf-8").read():
                return True
    return False


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--with-asan", action="store_true")
    ap.add_argument("--with-oracle", action="store_true")
    args = ap.parse_args()
    py = sys.executable
    gates = [
        ("moon tests", ["moon", "test", "--target", "native"]),
        ("C API coverage", [py, "scripts/check_coverage.py"]),
        ("@kit coverage", [py, "scripts/check_kit_coverage.py", "--check"]),
        ("no Rust", [py, "scripts/check_no_rust.py"]),
        ("html/attrs drift", [py, "scripts/gen_html.py", "--check"]),
        ("rabbita parity", [py, "scripts/check_rabbita_parity.py", "--check"]),
        ("style coverage", [py, "scripts/check_style_coverage.py", "--check"]),
        ("golden self-test", [py, "scripts/golden.py", "self-test"]),
        ("golden compare", [py, "scripts/golden.py", "compare", "--strict"]),
    ]
    if args.with_oracle:
        gates.append(("C oracle byte parity", [py, "scripts/check_oracle.py", "--no-cmake"]))
    if args.with_asan:
        gates.append(("ASan tests + examples", [py, "scripts/run_asan.py", "--no-build", "--with-examples", "--", "-j", "4"]))
    failed = []
    try:
        for name, cmd in gates:
            if not run(name, cmd):
                failed.append(name)
    finally:
        if args.with_asan and moon_pkg_has_asan():
            print("Restoring normal moon.pkg link config left by an interrupted ASan gate...")
            subprocess.run([py, "scripts/gen_link_config.py", "--write"], cwd=ROOT)
    if failed:
        print(f"verify_all: FAILED ({', '.join(failed)})")
        return 1
    print("verify_all: ALL GATES PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
