#!/usr/bin/env python3
"""K13: C oracles (oracle/*.c) vs the MoonBit `@kit` examples (src/examples/*).

Each oracle mirrors one example call for call against the BUI C API and writes
the same PPM file(s) and the same one-line summary. This script:

  1. cmake-builds oracle/ (links the same kit libraries as the MoonBit build)
  2. `moon build src/examples/<name> --target native` for every example
  3. runs both into scratch files, compares every output file byte for byte and
     the normalized stdout summaries

Usage:
  python scripts/check_oracle.py [--only NAME[,NAME...]] [--no-build] [--list]
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "_analysis")

# name -> extra output files relative to the --out path
ORACLES = [
    ("kit_hello", [""]),
    ("kit_headless", [""]),
    ("kit_gallery", ["", ".light"]),
    ("kit_canvas", [""]),
    ("kit_custom", [""]),
    ("kit_screen", [""]),
]


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    print("+ " + " ".join(cmd))
    r = subprocess.run(
        cmd,
        cwd=ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        **kw,
    )
    if r.returncode != 0:
        sys.stdout.write(r.stdout or "")
        sys.stderr.write(r.stderr or "")
    return r


def find_oracle_exe(name: str) -> str | None:
    exe_name = name + (".exe" if os.name == "nt" else "")
    direct = os.path.join(ROOT, "build", "oracle", "Release", exe_name)
    if os.path.isfile(direct):
        return direct
    for dp, _dn, fn in os.walk(os.path.join(ROOT, "build", "oracle")):
        for n in fn:
            if n.lower() == exe_name.lower() and "CMakeFiles" not in dp:
                return os.path.join(dp, n)
    return None


def mb_exe_path(name: str) -> str | None:
    # MoonBit CLI 0.1.20261218 on Linux emits "<name>.exe"; newer builds may use "<name>".
    names = {name, name + ".exe"}
    base = os.path.join(ROOT, "_build", "native", "debug")
    for sub in ("examples", "src/examples"):
        for n in sorted(names):
            p = os.path.join(base, "build", sub, name, n)
            if os.path.isfile(p):
                return p
    candidates: list[str] = []
    for root_dir in (
        os.path.join(base, "build"),
        base,
    ):
        if not os.path.isdir(root_dir):
            continue
        for dp, dn, fn in os.walk(root_dir):
            dn[:] = [d for d in dn if d not in ("CMakeFiles", "test", "check")]
            for n in fn:
                if n in names:
                    candidates.append(os.path.join(dp, n))
        if candidates:
            break
    candidates.sort(key=len)
    return candidates[0] if candidates else None


def normalize_stdout(text: str, out_path: str) -> str:
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    for p in (out_path, out_path.replace("\\", "/"), os.path.abspath(out_path)):
        text = text.replace(p, "<out>")
    return "\n".join(line.rstrip() for line in text.splitlines() if line.strip())


def first_diff(a: bytes, b: bytes) -> str:
    n = min(len(a), len(b))
    for i in range(n):
        if a[i] != b[i]:
            return f"first difference at byte {i}: oracle={a[i]} moonbit={b[i]}"
    if len(a) != len(b):
        return f"length differs: oracle={len(a)} bytes, moonbit={len(b)} bytes"
    return ""


def check_one(name: str, oracle_exe: str, no_build: bool) -> bool:
    example = f"src/examples/{name}"
    if not no_build:
        r = run(["moon", "build", example, "--target", "native"])
        if r.returncode != 0:
            return False
    mb_exe = mb_exe_path(name)
    if not mb_exe:
        print(f"{name}: MoonBit executable not found under _build/native/debug")
        print("moon build stdout:", (r.stdout or "")[-2000:] if not no_build else "(no-build)")
        print("moon build stderr:", (r.stderr or "")[-2000:] if not no_build else "(no-build)")
        return False

    out_oracle = os.path.join(OUT, f"oracle_{name}.ppm")
    out_mb = os.path.join(OUT, f"moonbit_{name}.ppm")
    results: list[tuple[str, str, str]] = []
    for exe, out, args in (
        (oracle_exe, out_oracle, [out_oracle]),
        (mb_exe, out_mb, ["--out", out_mb]),
    ):
        r = run([exe] + args)
        if r.returncode != 0:
            print(
                f"{name}: {'oracle' if exe == oracle_exe else 'moonbit'} exited with {r.returncode}"
            )
            return False
        results.append((exe, r.stdout, out))

    ok = True
    suffixes = dict(ORACLES).get(name, [""])
    for suffix in suffixes:
        pa = results[0][2] + suffix
        pb = results[1][2] + suffix
        if not (os.path.isfile(pa) and os.path.isfile(pb)):
            print(f"{name}: missing output {suffix or '(main)'}: {pa} / {pb}")
            ok = False
            continue
        a = open(pa, "rb").read()
        b = open(pb, "rb").read()
        if a == b:
            print(f"  {name}{suffix}: file IDENTICAL ({len(a)} bytes)")
        else:
            print(
                f"  {name}{suffix}: file DIFFERENT ({len(a)} vs {len(b)} bytes) -- {first_diff(a, b)}"
            )
            ok = False

    sa = normalize_stdout(results[0][1], out_oracle)
    sb = normalize_stdout(results[1][1], out_mb)
    if sa == sb:
        print(f"  {name}: stdout IDENTICAL ({sa.splitlines()[0] if sa else 'empty'})")
    else:
        print(f"  {name}: stdout DIFFERENT")
        print(f"    oracle:  {sa!r}")
        print(f"    moonbit: {sb!r}")
        ok = False
    return ok


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--only", default="", help="comma-separated oracle names")
    ap.add_argument("--no-build", action="store_true", help="reuse existing binaries")
    ap.add_argument("--no-cmake", action="store_true", help="reuse the existing oracle build")
    ap.add_argument("--list", action="store_true", help="list oracle names and exit")
    args = ap.parse_args()

    if args.list:
        print("\n".join(name for name, _ in ORACLES))
        return 0

    only = [s.strip() for s in args.only.split(",") if s.strip()]
    names = [name for name, _ in ORACLES if not only or name in only]
    unknown = [n for n in only if n not in dict(ORACLES)]
    if unknown:
        print(f"unknown oracle(s): {', '.join(unknown)}")
        return 2

    os.makedirs(OUT, exist_ok=True)
    if not args.no_build and not args.no_cmake:
        from build_kit import cmake_platform_setup

        build_dir = os.path.join(ROOT, "build", "oracle")
        gen_cfg, config, env, _gen_name = cmake_platform_setup(build_dir, "auto")
        cfg_cmd = ["cmake", "-S", os.path.join(ROOT, "oracle"), "-B", build_dir] + gen_cfg
        if os.name != "nt" and not gen_cfg:
            cfg_cmd += ["-DCMAKE_BUILD_TYPE=Release"]
        if run(cfg_cmd, env=env).returncode != 0:
            return 1
        if run(["cmake", "--build", build_dir] + config, env=env).returncode != 0:
            return 1

    failed: list[str] = []
    for name in names:
        oracle_exe = find_oracle_exe(name)
        if not oracle_exe:
            print(f"{name}: oracle executable not found (build oracle/ first)")
            failed.append(name)
            continue
        print(f"== {name}")
        if not check_one(name, oracle_exe, args.no_build):
            failed.append(name)

    print()
    if failed:
        print(f"check_oracle: FAILED ({len(failed)}/{len(names)}): {', '.join(failed)}")
        return 1
    print(f"check_oracle: OK ({len(names)}/{len(names)} oracles byte-identical)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
