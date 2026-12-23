#!/usr/bin/env python3
"""Run the MoonBit native test suite under AddressSanitizer (K5).

The BUI C runtime and the FFI stub are compiled with AddressSanitizer, so the
tests exercise instrumented C code:

  1. build the kit libraries with ASan if needed
     (`scripts/build_kit.py --profile full --asan` -> build/kit-full-asan)
  2. snapshot every `moon.pkg`
  3. write the ASan link configuration (`gen_link_config.py --asan --write`)
  4. run `moon test --target native` with the ASan runtime DLL on PATH
  5. restore every `moon.pkg` (also on failure / Ctrl-C)

On Windows the MSVC AddressSanitizer runtime is a DLL next to cl.exe
(`clang_rt.asan_dynamic-x86_64.dll`); this script finds it and puts its
directory on PATH for the test run. LeakSanitizer is not available on Windows;
on Linux/macOS the sanitizer flags include LeakSanitizer via ASan defaults.

Usage:
  python scripts/run_asan.py [--no-build] [--skip-libs] [-- <extra moon test args>]
  python scripts/run_asan.py --build-libs-only     # just build the ASan libraries

Defaults (overridable):
  - test concurrency is capped at `-j 4` unless `-j` / `--jobs` / `--no-parallelize`
    is passed after `--` (prevents 20+ concurrent ASan raster processes swapping);
  - on Windows `ASAN_OPTIONS` defaults to
    `detect_leaks=0:symbolize=1:abort_on_error=0:malloc_context_size=1:quarantine_size_mb=32`
    (an external `ASAN_OPTIONS` always wins). MSVC ASan otherwise captures 30
    stack frames on every malloc/free via RtlCaptureStackBackTrace on deep
    MoonBit call stacks, which multiplies heavy layout/paint tests >100x.
    Redzones, shadow checks and 32 MB quarantine remain fully active.

Exit code is 0 when every test passes with no sanitizer report.
"""

from __future__ import annotations

import argparse
import glob
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASAN_BUILD = os.path.join(ROOT, "build", "kit-full-asan")


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    print("+ " + " ".join(cmd))
    return subprocess.run(cmd, cwd=ROOT, **kw)


def asan_libs_present() -> bool:
    want = {
        "bui_kit.lib", "bui_api.lib", "bui_gpu.lib", "bui_core.lib",
        "libbui_kit.a", "libbui_api.a", "libbui_gpu.a", "libbui_core.a",
    }
    found: set[str] = set()
    for dp, _dn, fn in os.walk(ASAN_BUILD):
        if "CMakeFiles" in dp:
            continue
        for n in fn:
            if n in want:
                found.add(n)
    libs_win = {"bui_kit.lib", "bui_api.lib", "bui_gpu.lib", "bui_core.lib"}
    libs_unix = {"libbui_kit.a", "libbui_api.a", "libbui_gpu.a", "libbui_core.a"}
    return libs_win.issubset(found) or libs_unix.issubset(found)


def build_libs() -> bool:
    print("ASan libraries missing; building them (first build takes a few minutes)...")
    r = run([sys.executable, os.path.join(ROOT, "scripts", "build_kit.py"), "--profile", "full", "--asan"])
    return r.returncode == 0


def find_asan_dll_dir() -> str | None:
    """Directory holding clang_rt.asan_dynamic-x86_64.dll (Windows)."""
    if os.name != "nt":
        return None
    candidates: list[str] = []
    pf = os.environ.get("ProgramFiles", r"C:\Program Files")
    for pattern in (
        os.path.join(pf, "Microsoft Visual Studio", "*", "*", "VC", "Tools", "MSVC", "*", "bin", "Hostx64", "x64"),
        os.path.join(pf, "Microsoft Visual Studio", "*", "*", "VC", "Tools", "Llvm", "x64", "bin"),
    ):
        candidates.extend(glob.glob(pattern))
    # also respect an existing cl.exe on PATH (vcvars shell)
    cl = shutil.which("cl")
    if cl:
        candidates.append(os.path.dirname(cl))
    for d in candidates:
        if os.path.isfile(os.path.join(d, "clang_rt.asan_dynamic-x86_64.dll")):
            return d
    return None


def snapshot_pkgs() -> dict[str, str]:
    snap: dict[str, str] = {}
    for dp, _dn, fn in os.walk(os.path.join(ROOT, "src")):
        if "moon.pkg" in fn:
            p = os.path.join(dp, "moon.pkg")
            snap[p] = open(p, encoding="utf-8").read()
    return snap


def restore_pkgs(snap: dict[str, str]) -> None:
    # if the snapshot itself carried ASan flags (e.g. a killed earlier run),
    # never restore those: regenerate the normal link configuration instead
    if any("fsanitize" in text for text in snap.values()):
        run([sys.executable, os.path.join(ROOT, "scripts", "gen_link_config.py"), "--write"])
        print("Restored normal link configuration (snapshot held ASan flags)")
        return
    for p, text in snap.items():
        cur = open(p, encoding="utf-8").read() if os.path.isfile(p) else None
        if cur != text:
            open(p, "w", encoding="utf-8", newline="\n").write(text)
    print(f"Restored {len(snap)} moon.pkg file(s)")


EXAMPLES = [
    "kit_hello",
    "kit_headless",
    "kit_gallery",
    "kit_canvas",
    "kit_custom",
    "kit_screen",
    "rabbit_counter",
    "rabbit_counter_styled",
]


def run_examples(env: dict[str, str]) -> int:
    """Build and run the headless examples with the ASan link configuration."""
    out_dir = os.path.join(ROOT, "_analysis")
    os.makedirs(out_dir, exist_ok=True)
    for name in EXAMPLES:
        build = run(["moon", "build", f"src/examples/{name}", "--target", "native"])
        if build.returncode != 0:
            return 1
        exe_name = name + (".exe" if os.name == "nt" else "")
        exe = os.path.join(ROOT, "_build", "native", "debug", "build", "examples", name, exe_name)
        out = os.path.join(out_dir, f"asan_{name}.ppm")
        print(f"+ {exe} --out {out}")
        r = subprocess.run([exe, "--out", out], cwd=ROOT, env=env)
        if r.returncode != 0:
            print(f"example {name} failed under ASan (exit {r.returncode})")
            return r.returncode or 1
    print(f"run_asan: {len(EXAMPLES)} examples OK under AddressSanitizer")
    return 0


def has_parallel_arg(extra: list[str]) -> bool:
    for a in extra:
        if a == "--no-parallelize" or a == "-j" or a.startswith("-j") or a == "--jobs" or a.startswith("--jobs="):
            return True
    return False


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--no-build", action="store_true", help="do not rebuild the ASan kit libraries")
    ap.add_argument("--build-libs-only", action="store_true", help="build ASan libraries and exit")
    ap.add_argument("--keep-config", action="store_true", help="leave moon.pkg files patched afterwards")
    ap.add_argument(
        "--with-examples",
        action="store_true",
        help="also build and run the headless examples under ASan",
    )
    args, extra_args = ap.parse_known_args()

    if not args.no_build and not asan_libs_present():
        if not build_libs():
            return 1
    if not asan_libs_present():
        print("ASan libraries not found under build/kit-full-asan; run scripts/build_kit.py --asan", file=sys.stderr)
        return 1
    if args.build_libs_only:
        print("ASan libraries present:", ASAN_BUILD)
        return 0

    extra = list(extra_args)
    if extra and extra[0] == "--":
        extra = extra[1:]
    if not has_parallel_arg(extra):
        extra += ["-j", "4"]

    snap = snapshot_pkgs()
    env = os.environ.copy()
    if os.name == "nt":
        dll_dir = find_asan_dll_dir()
        if dll_dir:
            env["PATH"] = dll_dir + os.pathsep + env.get("PATH", "")
            print(f"ASan runtime dir: {dll_dir}")
        else:
            print(
                "warning: clang_rt.asan_dynamic-x86_64.dll not found; "
                "add the MSVC bin directory to PATH if the tests fail to start",
                file=sys.stderr,
            )
        env.setdefault(
            "ASAN_OPTIONS",
            "detect_leaks=0:symbolize=1:abort_on_error=0:malloc_context_size=1:quarantine_size_mb=32",
        )
    else:
        env.setdefault("ASAN_OPTIONS", "detect_leaks=1:abort_on_error=0")
        env.setdefault("UBSAN_OPTIONS", "print_stacktrace=1:halt_on_error=1")

    rc = 1
    try:
        gen = run([sys.executable, os.path.join(ROOT, "scripts", "gen_link_config.py"), "--asan", "--write"])
        if gen.returncode != 0:
            return 1
        cmd = ["moon", "test", "--target", "native"] + extra
        print("+ " + " ".join(cmd))
        r = subprocess.run(cmd, cwd=ROOT, env=env)
        rc = r.returncode
        if rc == 0 and args.with_examples:
            rc = run_examples(env)
    finally:
        if not args.keep_config:
            restore_pkgs(snap)

    if rc == 0:
        print("run_asan: OK (all tests passed under AddressSanitizer)")
    else:
        print(f"run_asan: FAILED (exit {rc})")
    return rc


if __name__ == "__main__":
    sys.exit(main())
