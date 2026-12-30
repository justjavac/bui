#!/usr/bin/env python3
"""Ergonomic, safe local build/check/test wrapper for `moon` and project E2E.

Why this script exists (lessons from real `bui` development):
1. MoonBit's native-stub incremental cache tracks `src/wrapper.c`'s mtime, not
   files it `#include`s (`src/wrapper_manual.c`, `src/bui_common.h`,
   `src/wrapper_gen.c`). Editing those without touching `wrapper.c` causes stale
   objects and LNK2019/undefined-symbol errors. `dev.py` touches `wrapper.c`
   automatically when any dependency is newer.
2. Running two `moon build`/`moon test`/`moon check` processes at once against
   the same `_build` directory corrupts or thrashes incremental builds. `dev.py`
   serializes commands with an OS advisory file lock (auto-released by the OS if
   the process crashes or is killed — never a stale lockfile-existence check).
3. Piping `moon test ... | tail` hides `moon`'s non-zero exit code (the pipeline
   exits with `tail`'s 0). `dev.py` inherits stdout/stderr directly and exits
   with `moon`'s exact exit code.
4. Leftover ASan `fsanitize` flags in `moon.pkg` (from an interrupted ASan run)
   silently link normal builds against ASan libraries. `dev.py` refuses to run
   and tells you how to restore link flags.

Usage:
    python -B scripts/dev.py check
    python -B scripts/dev.py info
    python -B scripts/dev.py build [PATH ...] [--release] [-- EXTRA_MOON_ARGS]
    python -B scripts/dev.py test [PATH ...] [--release] [-j N] [-- EXTRA_MOON_ARGS]
    python -B scripts/dev.py e2e
    python -B scripts/dev.py verify [--with-oracle]

`--dry-run` (before or after subcommand) prints the plan and commands without
touching files, acquiring locks or running `moon`.
"""

from __future__ import annotations

import argparse
import contextlib
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_utils import configure_stdio

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_WRAPPER_C = os.path.join(ROOT, "src", "wrapper.c")
DEFAULT_STUB_DEPS = (
    os.path.join(ROOT, "src", "wrapper_manual.c"),
    os.path.join(ROOT, "src", "bui_common.h"),
    os.path.join(ROOT, "src", "wrapper_gen.c"),
)


def ensure_stub_fresh(
    wrapper_c: str,
    dep_paths,
    touch: bool = True,
) -> bool:
    """Touch `wrapper_c` if any existing dep is newer; return True when stale/touched."""
    if not os.path.isfile(wrapper_c):
        return False
    try:
        wt = os.path.getmtime(wrapper_c)
    except OSError:
        return False
    stale = False
    for dep in dep_paths:
        if os.path.isfile(dep) and os.path.getmtime(dep) > wt:
            stale = True
            break
    if stale and touch:
        os.utime(wrapper_c, None)
    return stale


def find_fsanitize_packages(src_dirs: list[str] | str) -> list[str]:
    """Return sorted moon.pkg paths (relative to ROOT) containing `fsanitize`."""
    if isinstance(src_dirs, str):
        src_dirs = [src_dirs]
    bad: list[str] = []
    for src_dir in src_dirs:
        for dp, _dn, fn in os.walk(src_dir):
            if "moon.pkg" in fn:
                full = os.path.join(dp, "moon.pkg")
                with open(full, encoding="utf-8", errors="replace") as f:
                    if "fsanitize" in f.read():
                        bad.append(os.path.relpath(full, ROOT).replace("\\", "/"))
    return sorted(bad)


def build_moon_cmd(
    subcmd: str,
    targets: list[str],
    release: bool = False,
    jobs: int | None = None,
    extra: list[str] | None = None,
) -> list[str]:
    """Build the `moon` argv for `check`/`info`/`build`/`test` with safe defaults."""
    extra = list(extra or [])
    cmd = ["moon", subcmd]
    has_target_flag = "--target" in extra or any(a.startswith("--target=") for a in extra)
    if not has_target_flag:
        cmd += ["--target", "native"]
    if release and subcmd in ("build", "test"):
        cmd.append("--release")
    if subcmd == "test" and jobs is not None:
        has_jobs = any(
            a in ("-j", "--jobs", "--no-parallelize") or a.startswith("--jobs=")
            for a in extra
        )
        if not has_jobs:
            cmd += ["-j", str(jobs)]
    cmd += list(targets)
    cmd += extra
    return cmd


def build_plan(args: argparse.Namespace) -> list[list[str]]:
    extra = list(getattr(args, "extra", []) or [])
    if extra and extra[0] == "--":
        extra = extra[1:]
    t = args.command
    if t in ("check", "info"):
        return [build_moon_cmd(t, list(args.targets), args.release, None, extra)]
    if t == "build":
        return [build_moon_cmd("build", list(args.targets), args.release, None, extra)]
    if t == "test":
        jobs = args.jobs if args.jobs is not None else 4
        return [build_moon_cmd("test", list(args.targets), args.release, jobs, extra)]
    if t == "e2e":
        cmd = [sys.executable, "-B", "scripts/run_download_tool_e2e.py"]
        return [cmd]
    if t == "verify":
        cmd = [sys.executable, "-B", "scripts/verify_all.py"]
        if args.with_oracle:
            cmd.append("--with-oracle")
        return [cmd]
    raise SystemExit(f"unknown command: {t}")


@contextlib.contextmanager
def build_lock(lock_path: str, timeout_s: float = 600.0):
    """Hold an OS advisory exclusive lock on `lock_path` (auto-released on exit)."""
    os.makedirs(os.path.dirname(lock_path), exist_ok=True)
    f = open(lock_path, "a+b")
    try:
        if os.name == "nt":
            import msvcrt

            f.seek(0)
            f.write(b"\0")
            f.flush()
            deadline = time.monotonic() + timeout_s
            while True:
                f.seek(0)
                try:
                    msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
                    break
                except OSError:
                    if time.monotonic() >= deadline:
                        raise TimeoutError(
                            f"timed out after {timeout_s:.0f}s waiting for build lock {lock_path} "
                            "(another build/dev.py is running?)"
                        )
                    time.sleep(0.25)
        else:
            import fcntl

            fcntl.flock(f.fileno(), fcntl.LOCK_EX)
        try:
            yield
        finally:
            try:
                if os.name == "nt":
                    import msvcrt

                    f.seek(0)
                    msvcrt.locking(f.fileno(), msvcrt.LK_UNLCK, 1)
                else:
                    import fcntl

                    fcntl.flock(f.fileno(), fcntl.LOCK_UN)
            except OSError:
                pass
    finally:
        f.close()


def run_preflight() -> int:
    bad = find_fsanitize_packages(
        [
            os.path.join(ROOT, "src"),
            os.path.join(ROOT, "rabbita", "src"),
            os.path.join(ROOT, "dev", "src"),
        ]
    )
    if bad:
        print(
            "dev.py: refusing to run: ASan `fsanitize` flags are present in moon.pkg files:",
            file=sys.stderr,
        )
        for b in bad[:10]:
            print(f"  {b}", file=sys.stderr)
        print(
            "Run `python -B scripts/gen_link_config.py --write` (and touch `src/wrapper.c` if needed) "
            "to restore normal non-ASan link flags first.",
            file=sys.stderr,
        )
        return 2
    return 0


def main(argv: list[str] | None = None) -> int:
    configure_stdio()
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dry-run", action="store_true", help="print commands without executing or touching files")
    ap.add_argument("--lock-timeout", type=float, default=600.0, help="seconds to wait for the build lock (default: 600)")
    sub = ap.add_subparsers(dest="command", required=True)

    for name, help_text in (
        ("check", "moon check --target native"),
        ("info", "moon info --target native (regenerates .mbti)"),
        ("build", "moon build --target native"),
        ("test", "moon test --target native (defaults to -j 4)"),
    ):
        p = sub.add_parser(name, help=help_text)
        p.add_argument("targets", nargs="*", help="optional package paths")
        p.add_argument("--release", action="store_true")
        if name == "test":
            p.add_argument("-j", "--jobs", type=int, default=None)
        p.add_argument("--dry-run", action="store_true", default=argparse.SUPPRESS)
        p.add_argument("extra", nargs="*", default=[], help="extra args after `--` passed to moon")

    pe = sub.add_parser("e2e", help="run download_tool network E2E (4 scenarios)")
    pe.add_argument("--dry-run", action="store_true", default=argparse.SUPPRESS)

    pv = sub.add_parser("verify", help="run scripts/verify_all.py under the build lock")
    pv.add_argument("--with-oracle", action="store_true")
    pv.add_argument("--dry-run", action="store_true", default=argparse.SUPPRESS)

    args = ap.parse_args(argv)
    rc = run_preflight()
    if rc != 0:
        return rc

    plan = build_plan(args)
    # Only touch wrapper.c for moon native build/test/check/info runs.
    touches_stub = args.command in ("check", "info", "build", "test")
    if touches_stub:
        stale = ensure_stub_fresh(DEFAULT_WRAPPER_C, DEFAULT_STUB_DEPS, touch=not args.dry_run)
        if stale:
            print("dev.py: wrapper stub deps newer than src/wrapper.c -> touched src/wrapper.c")

    lock_path = os.path.join(ROOT, "_build", ".dev-build.lock")
    for cmd in plan:
        print("dev.py$ " + " ".join(cmd), flush=True)
    if args.dry_run:
        print(f"dev.py: dry run (lock would be {lock_path}); nothing executed")
        return 0

    with build_lock(lock_path, timeout_s=args.lock_timeout):
        for cmd in plan:
            proc = subprocess.run(cmd, cwd=ROOT)
            if proc.returncode != 0:
                return proc.returncode
    return 0


if __name__ == "__main__":
    sys.exit(main())
