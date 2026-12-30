#!/usr/bin/env python3
"""Run the MoonBit native test suite under AddressSanitizer (K5).

The BUI C runtime and the FFI stub are compiled with AddressSanitizer, so the
tests exercise instrumented C code:

  1. build the kit libraries with ASan if needed
     (`scripts/build_kit.py --profile default --asan` -> build/kit-full-asan)
  2. snapshot every `moon.pkg`
  3. write the ASan link configuration (`gen_link_config.py --asan --write`)
  4. run `moon test --target native` with the ASan runtime DLL on PATH
  5. restore every `moon.pkg` (also on failure / Ctrl-C)

On Windows the MSVC AddressSanitizer runtime is a DLL next to cl.exe
(`clang_rt.asan_dynamic-x86_64.dll`); this script finds the copy matching the
toolset that built the ASan libraries (from CMakeCache.txt or newest MSVC),
puts its directory on PATH, and stages it together with the same toolset's
msvcp140/vcruntime DLLs next to every test and example executable so the loader
never mixes ASan/CRT DLL versions (0xc0000139 entry-point failures).
LeakSanitizer is not available on Windows; on Linux/macOS the sanitizer flags
include LeakSanitizer via ASan defaults.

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
import re
import shutil
import subprocess
import sys

from proc_utils import configure_stdio, find_moon_exe, run_guarded, write_text_atomic

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASAN_BUILD = os.path.join(ROOT, "build", "kit-full-asan")


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    print("+ " + " ".join(cmd), flush=True)
    kw.pop("check", None)
    if kw.get("capture_output") or kw.get("stdout") is not None:
        kw.pop("text", None)
        kw.pop("encoding", None)
        kw.pop("errors", None)
        return run_guarded(cmd, cwd=ROOT, **kw)
    return subprocess.run(cmd, cwd=ROOT, **kw)


def version_key(ver: str) -> tuple[int, ...]:
    parts = []
    for p in ver.split("."):
        try:
            parts.append(int(p))
        except ValueError:
            parts.append(0)
    return tuple(parts)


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
    r = run([sys.executable, os.path.join(ROOT, "scripts", "build_kit.py"), "--profile", "default", "--asan"])
    return r.returncode == 0


def find_asan_dll_dir() -> str | None:
    """Directory holding the matching clang_rt.asan_dynamic-x86_64.dll (Windows).

    Runners often have several MSVC toolsets side by side (e.g. 14.44 and 14.52).
    Picking an older ASan DLL than the compiler that built the objects causes
    0xc0000139 (missing newer __asan_* exports) at process startup, so prefer the
    toolset recorded in the ASan CMake cache and otherwise the newest MSVC version.
    """
    if os.name != "nt":
        return None
    cache = os.path.join(ASAN_BUILD, "CMakeCache.txt")
    if os.path.isfile(cache):
        for line in open(cache, encoding="utf-8", errors="replace"):
            if line.startswith("CMAKE_C_COMPILER:"):
                cc = line.split("=", 1)[-1].strip().replace("\\", "/")
                bindir = os.path.dirname(cc)
                if os.path.isfile(os.path.join(bindir, "clang_rt.asan_dynamic-x86_64.dll")):
                    return bindir
    versioned: list[tuple[tuple[int, ...], str]] = []
    others: list[str] = []
    pf = os.environ.get("ProgramFiles", r"C:\Program Files")
    for pattern in (
        os.path.join(pf, "Microsoft Visual Studio", "*", "*", "VC", "Tools", "MSVC", "*", "bin", "Hostx64", "x64"),
        os.path.join(pf, "Microsoft Visual Studio", "*", "*", "VC", "Tools", "Llvm", "x64", "bin"),
    ):
        for d in glob.glob(pattern):
            m = re.search(r"[\\/]MSVC[\\/]([^\\/]+)[\\/]", d)
            if m:
                versioned.append((version_key(m.group(1)), d))
            else:
                others.append(d)
    cl = shutil.which("cl")
    if cl:
        others.append(os.path.dirname(cl))
    versioned.sort(key=lambda item: item[0], reverse=True)
    for _ver, d in versioned + [((), d) for d in others]:
        if os.path.isfile(os.path.join(d, "clang_rt.asan_dynamic-x86_64.dll")):
            return d
    return None


SRC_DIRS = [
    os.path.join(ROOT, "src"),
    os.path.join(ROOT, "rabbita", "src"),
    os.path.join(ROOT, "dev", "src"),
]


def snapshot_pkgs() -> dict[str, str]:
    snap: dict[str, str] = {}
    for src_root in SRC_DIRS:
        for dp, _dn, fn in os.walk(src_root):
            if "moon.pkg" in fn:
                p = os.path.join(dp, "moon.pkg")
                snap[p] = open(p, encoding="utf-8").read()
    return snap


def restore_pkgs(snap: dict[str, str]) -> bool:
    """Atomically restore `moon.pkg` snapshots; return False on any failure.

    Never reports success while `fsanitize` flags remain in `src/**/moon.pkg`.
    """
    ok = True
    if any("fsanitize" in text for text in snap.values()):
        r = subprocess.run(
            [sys.executable, os.path.join(ROOT, "scripts", "gen_link_config.py"), "--write"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        if r.returncode != 0:
            print("ERROR: gen_link_config.py failed while restoring normal link config:\n" + r.stderr, file=sys.stderr)
            ok = False
        else:
            print("Regenerated normal link configuration (snapshot held ASan flags)")
    else:
        errors: list[str] = []
        for p, text in snap.items():
            cur = open(p, encoding="utf-8").read() if os.path.isfile(p) else None
            if cur != text:
                try:
                    write_text_atomic(p, text)
                except Exception as ex:
                    errors.append(f"{p}: {ex}")
        if errors:
            print("ERROR restoring moon.pkg files: " + "; ".join(errors), file=sys.stderr)
            ok = False
        else:
            print(f"Restored {len(snap)} moon.pkg file(s)")

    remaining = []
    for src_root in SRC_DIRS:
        for dp, _dn, fn in os.walk(src_root):
            if "moon.pkg" in fn:
                p = os.path.join(dp, "moon.pkg")
                if "fsanitize" in open(p, encoding="utf-8").read():
                    remaining.append(p)
    if remaining:
        print("ERROR: fsanitize flags still present after restore: " + ", ".join(remaining), file=sys.stderr)
        ok = False
    return ok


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


def find_runtime_dlls(dll_dir: str | None) -> dict[str, str]:
    """Collect ASan + CRT DLLs from one toolset dir so exes do not load mismatched DLLs.

    0xc0000139 (entry point not found) occurs when either System32's CRT DLLs are
    older than the compiler's or clang_rt.asan_dynamic-x86_64.dll comes from an
    older MSVC toolset than the one that compiled/linked the objects. Placing all
    of them from a single matching toolset directory next to each .exe makes the
    loader use that exact set (exe directory precedes System32 and PATH).
    """
    found: dict[str, str] = {}
    if not dll_dir:
        return found

    def add_from(src_dir: str, predicate) -> None:
        for n in os.listdir(src_dir):
            if n.lower().endswith(".dll") and predicate(n.lower()):
                found[n.lower()] = os.path.join(src_dir, n)

    # Keep every CRT/ASan DLL from the exact same MSVC toolset build as cl.exe and
    # the ASan runtime DLL so no DLL can lag behind the compiler's expectations.
    add_from(dll_dir, lambda n: n.startswith("msvcp140") or n.startswith("vcruntime140") or n == "clang_rt.asan_dynamic-x86_64.dll")
    return found


def copy_runtime_dlls(dlls: dict[str, str], dest_dirs: list[str]) -> None:
    for d in dest_dirs:
        os.makedirs(d, exist_ok=True)
        for src in dlls.values():
            dst = os.path.join(d, os.path.basename(src))
            if os.path.isfile(dst) and os.path.getsize(dst) == os.path.getsize(src):
                continue
            shutil.copy2(src, dst)


def test_output_dirs() -> list[str]:
    test_root = os.path.join(ROOT, "_build", "native", "debug", "test")
    dirs = [test_root]
    for src_root in SRC_DIRS:
        for dp, _dn, fn in os.walk(src_root):
            if "moon.pkg" in fn:
                rel_mod = os.path.relpath(dp, src_root)
                if rel_mod != ".":
                    dirs.append(os.path.join(test_root, rel_mod))
                rel_root = os.path.relpath(dp, ROOT)
                if rel_root != ".":
                    dirs.append(os.path.join(test_root, rel_root))
    if os.path.isdir(test_root):
        for dp, _dn, fn in os.walk(test_root):
            if any(n.endswith(".exe") for n in fn) and dp not in dirs:
                dirs.append(dp)
    return dirs


def find_built_exe(name: str) -> str | None:
    return find_moon_exe(name, release=False)


def run_examples(env: dict[str, str], dlls: dict[str, str]) -> int:
    """Build and run the headless examples with the ASan link configuration."""
    out_dir = os.path.join(ROOT, "_analysis")
    os.makedirs(out_dir, exist_ok=True)
    for name in EXAMPLES:
        build = run(["moon", "build", f"dev/src/examples/{name}", "--target", "native"])
        if build.returncode != 0:
            return 1
        exe = find_built_exe(name)
        if not exe:
            print(f"example {name}: executable not found under _build/native/debug")
            return 1
        if dlls:
            copy_runtime_dlls(dlls, [os.path.dirname(exe)])
        out = os.path.join(out_dir, f"asan_{name}.ppm")
        print(f"+ {exe} --out {out}", flush=True)
        try:
            r = run_guarded([exe, "--out", out], cwd=ROOT, env=env, timeout=300, capture=False)
        except subprocess.TimeoutExpired:
            print(f"example {name} timed out under ASan (300s)")
            return 1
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
    configure_stdio()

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

    dlls = find_runtime_dlls(find_asan_dll_dir()) if os.name == "nt" else {}

    rc = 1
    restore_ok = True
    try:
        gen = run([sys.executable, os.path.join(ROOT, "scripts", "gen_link_config.py"), "--asan", "--write"])
        if gen.returncode != 0:
            return 1
        if dlls:
            tdirs = test_output_dirs()
            copy_runtime_dlls(dlls, tdirs)
            print(f"Staged {len(dlls)} runtime DLL(s) into {len(tdirs)} test directories", flush=True)
        cmd = ["moon", "test", "--target", "native"] + extra
        print("+ " + " ".join(cmd), flush=True)
        r = run_guarded(cmd, cwd=ROOT, env=env, capture=False)
        rc = r.returncode
        if rc == 0 and args.with_examples:
            rc = run_examples(env, dlls)
    finally:
        if not args.keep_config:
            restore_ok = restore_pkgs(snap)

    if not restore_ok:
        print("run_asan: FAILED to restore normal moon.pkg link configuration", file=sys.stderr, flush=True)
        return 2
    if rc == 0:
        print("run_asan: OK (all tests passed under AddressSanitizer)")
    else:
        print(f"run_asan: FAILED (exit {rc})")
    return rc


if __name__ == "__main__":
    sys.exit(main())
