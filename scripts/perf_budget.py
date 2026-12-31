#!/usr/bin/env python3
"""Headless frame-budget runner for dev/src/examples/perf_bench.

Builds the release benchmark executable and checks the p95 complete headless
frame time of every scenario against a budget (default: 8.3 ms, the 120 Hz
frame budget used by upstream BUI's headless test suite).

Usage:
  python -B scripts/perf_budget.py [--budget-ms 8.3] [--frames 120]
                                   [--no-build] [scenario ...]
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKAGE = "dev/src/examples/perf_bench"
DEFAULT_SCENARIOS = ("empty", "list", "animate", "layout")


def find_exe() -> Path:
    base = (
        ROOT
        / "_build"
        / "native"
        / "release"
        / "build"
        / "justjavac"
        / "bui-dev"
        / "examples"
        / "perf_bench"
        / "perf_bench"
    )
    candidates = [base.with_suffix(".exe"), base] if os.name == "nt" else [base, base.with_suffix(".exe")]
    for exe in candidates:
        if exe.is_file():
            return exe
    raise SystemExit(f"perf_budget: benchmark executable not found after build ({base})")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--budget-ms", type=float, default=8.3)
    parser.add_argument("--frames", type=int, default=120)
    parser.add_argument("--no-build", action="store_true")
    parser.add_argument("scenarios", nargs="*")
    args = parser.parse_args()
    scenarios = args.scenarios or list(DEFAULT_SCENARIOS)
    if not args.no_build:
        subprocess.run(
            ["moon", "build", "--target", "native", "--release", PACKAGE],
            cwd=ROOT,
            check=True,
        )
    exe = find_exe()
    env = os.environ.copy()
    env["BUI_PROFILE"] = "1"
    failed = False
    for scenario in scenarios:
        cmd = [
            str(exe),
            "--scenario",
            scenario,
            "--frames",
            str(args.frames),
            "--budget-ms",
            str(args.budget_ms),
        ]
        print(f"== {scenario} ==", flush=True)
        proc = subprocess.run(cmd, cwd=ROOT, env=env)
        if proc.returncode != 0:
            failed = True
    if failed:
        print("perf_budget: FAILED", file=sys.stderr)
        return 1
    print("perf_budget: OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
