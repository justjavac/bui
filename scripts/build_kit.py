#!/usr/bin/env python3
"""Build the BUI C runtime static libraries (bui_kit / bui_gpu / bui_core).

Requires CMake and a C/C++ compiler (MSVC on Windows, gcc/clang elsewhere).
On Windows the CRT must be static (/MT) so it matches MoonBit's native runtime.

Usage:
    python scripts/build_kit.py [--profile full|media|base] [--clean] [--jobs N]
    python scripts/build_kit.py --asan      # AddressSanitizer build (build/kit-<profile>-asan)

On Windows the default libraries use the static CRT (/MT) to match the MoonBit
runtime. An ASan build on Windows must use the dynamic CRT (/MD) because the
MSVC AddressSanitizer runtime is only available in dynamic form; the kit link
configuration for that variant is generated with `gen_link_config.py --asan`.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "third_party", "bui")

# CMake options shared by every profile.
COMMON = {
    "BUI_BUILD_TESTS": "OFF",
    "BUI_BUILD_EXAMPLES": "OFF",
    "BUI_BUILD_PYTHON_BINDINGS": "OFF",
    "BUI_BUILD_QT_BACKEND": "OFF",
    "BUI_BUILD_LUA_BINDINGS": "OFF",
    "BUI_BUILD_CSHARP_BINDINGS": "OFF",
    "BUI_A11Y": "OFF",
    "BUI_BUILD_IMGUI": "OFF",
}

# Profiles mirror features.json "runtimes".
PROFILE_EXTRA = {
    "base": {},
    "media": {},
    "full": {},
}


def profile_options(profile: str) -> dict[str, str]:
    with open(os.path.join(SRC, "features.json"), encoding="utf-8") as f:
        data = json.load(f)
    runtimes = {r["name"]: set(r["features"]) for r in data["runtimes"]}
    if profile not in runtimes:
        raise SystemExit(f"unknown profile: {profile} (choose from {', '.join(runtimes)})")
    enabled = runtimes[profile]
    opts = dict(COMMON)
    for feat in data["features"]:
        on = feat["name"] in enabled or feat.get("always", False)
        opts[feat["option"]] = "ON" if on else "OFF"
    return opts


def run(cmd: list[str], **kw) -> None:
    print("+", " ".join(cmd))
    subprocess.run(cmd, check=True, **kw)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--profile", default="full", choices=["base", "media", "full"])
    ap.add_argument("--build-dir", default=None)
    ap.add_argument("--clean", action="store_true")
    ap.add_argument("--jobs", type=int, default=0)
    ap.add_argument("--target", nargs="+", default=["bui_kit", "bui_api"])
    ap.add_argument("--asan", action="store_true", help="build libraries with AddressSanitizer")
    args = ap.parse_args()

    if not os.path.isdir(SRC):
        print("third_party/bui missing; run scripts/sync_upstream.py first", file=sys.stderr)
        return 1
    default_dir = f"kit-{args.profile}" + ("-asan" if args.asan else "")
    build_dir = args.build_dir or os.path.join(ROOT, "build", default_dir)
    if args.clean and os.path.isdir(build_dir):
        shutil.rmtree(build_dir)

    defs = profile_options(args.profile)
    if os.name == "nt":
        gen = ["-G", "Visual Studio 17 2022", "-A", "x64"]
        if args.asan:
            extra = [
                "-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL",
                "-DCMAKE_C_FLAGS=/fsanitize=address /Z7",
                "-DCMAKE_CXX_FLAGS=/fsanitize=address /Z7",
            ]
        else:
            extra = ["-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded"]
        config = ["--config", "Release"]
    else:
        gen = ["-G", "Ninja"]
        if args.asan:
            san = "-fsanitize=address,undefined -fno-omit-frame-pointer -g"
            extra = [
                "-DCMAKE_BUILD_TYPE=Release",
                f"-DCMAKE_C_FLAGS={san}",
                f"-DCMAKE_CXX_FLAGS={san}",
            ]
        else:
            extra = ["-DCMAKE_BUILD_TYPE=Release"]
        config = []

    if not os.path.isfile(os.path.join(build_dir, "CMakeCache.txt")):
        cmd = ["cmake", "-S", SRC, "-B", build_dir] + gen + extra
        for k, v in defs.items():
            cmd.append(f"-D{k}={v}")
        run(cmd)

    bcmd = ["cmake", "--build", build_dir] + config + ["--target"] + list(args.target)
    if args.jobs:
        bcmd += ["--parallel", str(args.jobs)]
    if os.name == "nt":
        # /m: parallel MSVC build (kept as a separate argument: no shell conversion)
        bcmd += ["--", "/m"]
    run(bcmd)

    libs = []
    for dp, dn, fn in os.walk(build_dir):
        if "Release" in dp.split(os.sep) or os.name != "nt":
            for n in fn:
                if n in ("bui_kit.lib", "bui_api.lib", "bui_gpu.lib", "bui_core.lib") or (
                    os.name != "nt" and n in ("libbui_kit.a", "libbui_api.a", "libbui_gpu.a", "libbui_core.a")
                ):
                    libs.append(os.path.join(dp, n))
    libs.sort()
    print("built libraries:")
    for l in libs:
        print("  ", l)
    return 0


if __name__ == "__main__":
    sys.exit(main())
