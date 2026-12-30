#!/usr/bin/env python3
"""Runs every repository verification gate in one command.

Usage: python scripts/verify_all.py [--with-asan] [--with-oracle]

Always runs 14 gates: moon tests, C API coverage (451/451), @kit coverage, zero-Rust
check, upstream snapshot integrity, generated HTML/Attrs drift check, generated
C bindings drift check, struct spec drift check, generated Val helpers drift check,
public doc comment check, rabbita parity, style coverage, golden self-test and demo
golden comparison (--strict).
Optional: C oracle byte-comparison (needs build/oracle binaries, --no-cmake) and
ASan tests + examples (needs or builds build/kit-full-asan).
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import time

from proc_utils import configure_stdio, run_guarded, write_text_atomic

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def run(name: str, cmd: list[str], timeout: int = 3600) -> bool:
    t0 = time.time()
    try:
        p = run_guarded(cmd, cwd=ROOT, timeout=timeout, capture=True)
    except subprocess.TimeoutExpired as ex:
        tail_out = (ex.output or "").strip().splitlines()[-10:]
        tail_err = (ex.stderr or "").strip().splitlines()[-10:]
        print(f"[FAIL] {name} (timeout {timeout}s after {time.time() - t0:.1f}s)", flush=True)
        for line in tail_out + tail_err:
            print("  " + line, flush=True)
        return False
    out = (p.stdout or "") + (p.stderr or "")
    lines = out.strip().splitlines()
    ok = p.returncode == 0
    print(f"[{'OK' if ok else 'FAIL'}] {name} ({time.time() - t0:.1f}s)", flush=True)
    if not ok:
        # Toolchain warnings often fill the last lines; surface real failure
        # summaries explicitly as well as a wider tail for diagnosis.
        key_lines = [
            ln for ln in lines
            if ("failed:" in ln or "FAILED" in ln or "Total tests" in ln or "Error:" in ln or ("test " in ln and "failed" in ln))
        ]
        if key_lines:
            print("  --- failure lines ---", flush=True)
            for ln in key_lines[-40:]:
                print("  " + ln, flush=True)
        print("  --- tail ---", flush=True)
        print("\n".join(lines[-40:]), flush=True)
    elif os.environ.get("VERBOSE"):
        print("\n".join(lines[-3:]), flush=True)
    return ok


def snapshot_moon_pkgs() -> dict[str, str]:
    snap: dict[str, str] = {}
    for src_root in ("src", "rabbita/src", "dev/src"):
        base = os.path.join(ROOT, *src_root.split("/"))
        for dp, _dn, fn in os.walk(base):
            if "moon.pkg" in fn:
                p = os.path.join(dp, "moon.pkg")
                with open(p, encoding="utf-8") as f:
                    snap[p] = f.read()
    return snap


def moon_pkg_has_asan() -> bool:
    return any("fsanitize" in text for text in snapshot_moon_pkgs().values())


def restore_moon_pkgs(snap: dict[str, str]) -> bool:
    errors: list[str] = []
    for p, text in snap.items():
        cur = open(p, encoding="utf-8").read() if os.path.isfile(p) else None
        if cur != text:
            try:
                write_text_atomic(p, text)
            except Exception as ex:
                errors.append(f"{p}: {ex}")
    if errors:
        print("ERROR restoring moon.pkg files: " + "; ".join(errors), file=sys.stderr, flush=True)
        return False
    if moon_pkg_has_asan():
        print("ERROR: fsanitize flags still present in moon.pkg after restore", file=sys.stderr, flush=True)
        return False
    print(f"Restored {len(snap)} moon.pkg file(s) from pre-run snapshot", flush=True)
    return True


def main() -> int:
    configure_stdio()
    ap = argparse.ArgumentParser()
    ap.add_argument("--with-asan", action="store_true")
    ap.add_argument("--with-oracle", action="store_true")
    args = ap.parse_args()

    if moon_pkg_has_asan():
        print(
            "Refusing to start: workspace moon.pkg files already contain fsanitize flags. "
            "Run `python -B scripts/gen_link_config.py --write` first.",
            file=sys.stderr,
            flush=True,
        )
        return 2

    py = sys.executable
    gates = [
        ("moon tests", ["moon", "test", "--target", "native"]),
        ("C API coverage", [py, "-B", "scripts/check_coverage.py"]),
        ("@kit coverage", [py, "-B", "scripts/check_kit_coverage.py", "--check"]),
        ("no Rust", [py, "-B", "scripts/check_no_rust.py"]),
        ("upstream snapshot", [py, "-B", "scripts/sync_upstream.py", "--check"]),
        ("html/attrs drift", [py, "-B", "scripts/gen_html.py", "--check"]),
        ("bindings drift", [py, "-B", "scripts/gen_bindings.py", "--check"]),
        ("structs spec drift", [py, "-B", "scripts/extract_structs.py", "--check"]),
        ("val helpers drift", [py, "-B", "scripts/gen_val.py", "--check"]),
        ("public doc comments", [py, "-B", "scripts/check_pub_docs.py"]),
        ("rabbita parity", [py, "-B", "scripts/check_rabbita_parity.py", "--check"]),
        ("style coverage", [py, "-B", "scripts/check_style_coverage.py", "--check"]),
        ("golden self-test", [py, "-B", "scripts/golden.py", "self-test"]),
        ("golden compare", [py, "-B", "scripts/golden.py", "compare", "--strict"]),
    ]
    if args.with_oracle:
        gates.append(("C oracle byte parity", [py, "-B", "scripts/check_oracle.py", "--no-cmake"]))
    if args.with_asan:
        gates.append(("ASan tests + examples", [py, "-B", "scripts/run_asan.py", "--no-build", "--with-examples", "--", "-j", "4"]))

    snap = snapshot_moon_pkgs()
    failed: list[str] = []
    restore_ok = True
    try:
        for name, cmd in gates:
            if not run(name, cmd):
                failed.append(name)
    finally:
        restore_ok = restore_moon_pkgs(snap)

    if failed or not restore_ok:
        print(f"verify_all: FAILED ({', '.join(failed + ([] if restore_ok else ['moon.pkg restore']))})", flush=True)
        return 1
    print("verify_all: ALL GATES PASSED", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
