#!/usr/bin/env python3
"""Build the BUI C runtime static libraries (bui_kit / bui_api / bui_gpu / bui_core).

Requires CMake and a C/C++ compiler (MSVC on Windows, gcc/clang elsewhere).
On Windows the CRT must be static (/MT) so it matches MoonBit's native runtime.

Profiles (upstream `features.json` options; a disabled part compiles no sources
and keeps its C API, which reports the missing part at runtime):
    default  Upstream default features (`features.json` `default: true` plus
             `always`); excludes EXR/AVIF/JXL decoders. Cuts ~2 MB from typical
             release executables and skips JXL/Highway/Brotli/dav1d/OpenEXR C++
             builds. Outputs into `build/kit-full` (`build/kit-full-asan` with
             `--asan`) so `gen_link_config.py` and C oracle paths stay unchanged.
    base     Upstream `base` runtime (SVG + text + anim; outputs `build/kit-base`).
    media    Upstream `media` runtime (adds image formats/video; `build/kit-media`).
    full     Everything including EXR/AVIF/JXL (outputs `build/kit-full`).

Every profile compiles the C libraries without the two optional built-in asset
tables (embedded Inter font and Blender SVG icons). `scripts/cmake/
bui_optional_assets.cmake` uses upstream's `BUI_NO_INTER` switch, compiles a
build-dir generated copy of `gpu_raster.c` with optional Inter hooks, and keeps
`kit_icons_svg.c` out of `bui_kit`; the MoonBit subpackages
`justjavac/bui/font_inter` and `justjavac/bui/icons_blender` opt back in through
their own APIs when imported (see `generate_gpu_raster_overlay`).

Usage:
    python scripts/build_kit.py [--profile default|base|media|full] [--clean] [--jobs N]
    python scripts/build_kit.py --generator Ninja   # or "Visual Studio 17 2022"
    python scripts/build_kit.py --asan      # AddressSanitizer build (build/kit-<profile>-asan)

On Windows the default libraries use the static CRT (/MT) to match the MoonBit
runtime. An ASan build on Windows must use the dynamic CRT (/MD) because the
MSVC AddressSanitizer runtime is only available in dynamic form; the kit link
configuration for that variant is generated with `gen_link_config.py --asan`.

The default Windows `--generator auto` locates MSVC via `vswhere` and `vcvars64.bat`
and uses Ninja when available (works with VS 2022 and VS 2026 images without
hardcoding a Visual Studio generator version). Existing CMake build directories
reuse the generator recorded in `CMakeCache.txt`.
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

_VS_INFO: tuple[str, str] | None = None
_VSWHERE_PROBED = False
_MSVC_ENV_CACHE: dict[str, str] | None = None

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

def profile_options(profile: str) -> dict[str, str]:
    with open(os.path.join(SRC, "features.json"), encoding="utf-8") as f:
        data = json.load(f)
    runtimes = {r["name"]: set(r["features"]) for r in data["runtimes"]}
    if profile == "default":
        enabled = {
            feat["name"]
            for feat in data["features"]
            if feat.get("default", False) or feat.get("always", False)
        }
    elif profile in runtimes:
        enabled = runtimes[profile]
    else:
        choices = ["default"] + sorted(runtimes)
        raise SystemExit(f"unknown profile: {profile} (choose from {', '.join(choices)})")
    opts = {}
    for feat in data["features"]:
        on = feat["name"] in enabled or feat.get("always", False)
        opts[feat["option"]] = "ON" if on else "OFF"
    # Embedding/language-binding and test switches in COMMON always win.
    opts.update(COMMON)
    return opts


def run(cmd: list[str], **kw) -> None:
    print("+", " ".join(cmd), flush=True)
    subprocess.run(cmd, check=True, **kw)


def vswhere_exe() -> str | None:
    w = shutil.which("vswhere")
    if w:
        return w
    for root in (os.environ.get("ProgramFiles(x86)"), os.environ.get("ProgramFiles")):
        if root:
            cand = os.path.join(root, "Microsoft Visual Studio", "Installer", "vswhere.exe")
            if os.path.isfile(cand):
                return cand
    return None


def vs_install_info() -> tuple[str, str] | None:
    """Return `(installationPath, installationVersion)` for latest MSVC C++ toolset."""
    global _VS_INFO, _VSWHERE_PROBED
    if _VSWHERE_PROBED:
        return _VS_INFO
    _VSWHERE_PROBED = True
    exe = vswhere_exe()
    if not exe:
        return None
    for extra in (["-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64"], []):
        vals: list[str] = []
        for prop in ("installationPath", "installationVersion"):
            r = subprocess.run(
                [exe, "-latest", "-products", "*"] + extra + ["-property", prop],
                capture_output=True, text=True, encoding="utf-8", errors="replace",
            )
            vals.append((r.stdout or "").strip() if r.returncode == 0 else "")
        if vals[0]:
            _VS_INFO = (vals[0], vals[1])
            return _VS_INFO
    return None


def _highest_version_subdir(base: str, prefix: str = "") -> str | None:
    import re

    if not os.path.isdir(base):
        return None
    cands = [
        d for d in os.listdir(base)
        if os.path.isdir(os.path.join(base, d)) and re.match(r"^\d+\.\d+", d) and d.startswith(prefix)
    ]
    if not cands:
        return None
    cands.sort(key=lambda s: tuple(int(x) for x in re.findall(r"\d+", s)))
    return os.path.join(base, cands[-1])


def msvc_env() -> dict[str, str]:
    """Environment dict with MSVC `cl`/`link` and Windows SDK `INCLUDE`/`LIB`/`PATH` on Windows.

    Built directly from `vswhere` and standard `VC/Tools/MSVC` and `Windows Kits`
    directory layouts, avoiding `vcvars64.bat` batch quirks in non-interactive hosts.
    """
    global _MSVC_ENV_CACHE
    if os.name != "nt":
        return dict(os.environ)
    if _MSVC_ENV_CACHE is not None:
        return dict(_MSVC_ENV_CACHE)

    info = vs_install_info()
    msvc_root: str | None = None
    sdk_inc_ver_dir: str | None = None
    sdk_lib_ver_dir: str | None = None
    sdk_bin_dir: str | None = None
    msvc_root_path: str | None = None

    if info:
        vc_base = os.path.join(info[0], "VC", "Tools", "MSVC")
        msvc_root = _highest_version_subdir(vc_base)
        if msvc_root:
            msvc_root_path = os.path.join(msvc_root, "lib", "x64")

    for pf_root in (os.environ.get("ProgramFiles(x86)"), os.environ.get("ProgramFiles")):
        if not pf_root or sdk_inc_ver_dir:
            continue
        kits = os.path.join(pf_root, "Windows Kits")
        for kit_sub in ("10", "11"):
            kroot = os.path.join(kits, kit_sub)
            inc_ver = _highest_version_subdir(os.path.join(kroot, "Include"))
            if inc_ver:
                ver_name = os.path.basename(inc_ver)
                lib_ucrt = os.path.join(kroot, "Lib", ver_name, "ucrt", "x64")
                lib_um = os.path.join(kroot, "Lib", ver_name, "um", "x64")
                if os.path.isdir(lib_ucrt) and os.path.isdir(lib_um):
                    sdk_inc_ver_dir = inc_ver
                    sdk_lib_ver_dir = os.path.join(kroot, "Lib", ver_name)
                    sdk_bin_dir = os.path.join(kroot, "bin", ver_name, "x64")
                    break

    path_parts: list[str] = []
    if msvc_root:
        path_parts.append(os.path.join(msvc_root, "bin", "Hostx64", "x64"))
    if sdk_bin_dir and os.path.isdir(sdk_bin_dir):
        path_parts.append(sdk_bin_dir)
    if info:
        ninja_dir = os.path.join(
            info[0], "Common7", "IDE", "CommonExtensions", "Microsoft", "CMake", "Ninja"
        )
        if os.path.isfile(os.path.join(ninja_dir, "ninja.exe")):
            path_parts.append(ninja_dir)

    path_entry = os.environ.get("PATH", "")
    lower_map: dict[str, tuple[str, str]] = {k.lower(): (k, v) for k, v in os.environ.items()}
    lower_map["path"] = ("PATH", os.pathsep.join(path_parts + [path_entry]))

    inc_dirs: list[str] = []
    lib_dirs: list[str] = []
    if msvc_root:
        inc_dirs.append(os.path.join(msvc_root, "include"))
    if sdk_inc_ver_dir:
        for sub in ("ucrt", "shared", "um", "winrt"):
            inc_dirs.append(os.path.join(sdk_inc_ver_dir, sub))
    if msvc_root_path:
        lib_dirs.append(msvc_root_path)
    if sdk_lib_ver_dir:
        lib_dirs.extend([
            os.path.join(sdk_lib_ver_dir, "ucrt", "x64"),
            os.path.join(sdk_lib_ver_dir, "um", "x64"),
        ])

    if msvc_root and inc_dirs:
        lower_map["include"] = ("INCLUDE", os.pathsep.join(inc_dirs))
    if lib_dirs:
        lower_map["lib"] = ("LIB", os.pathsep.join(lib_dirs))
        lower_map["libpath"] = ("LIBPATH", os.pathsep.join(lib_dirs))

    out = {orig: val for _, (orig, val) in lower_map.items()}
    _MSVC_ENV_CACHE = dict(out)
    return out


def cached_generator(build_dir: str) -> str | None:
    cache = os.path.join(build_dir, "CMakeCache.txt")
    if not os.path.isfile(cache):
        return None
    for line in open(cache, encoding="utf-8", errors="replace").read().splitlines():
        if line.startswith("CMAKE_GENERATOR:INTERNAL="):
            return line.split("=", 1)[1].strip()
    return None


def default_vs_generator() -> str:
    info = vs_install_info()
    if info and info[1].startswith("18"):
        return "Visual Studio 18 2026"
    return "Visual Studio 17 2022"


def cmake_platform_setup(
    build_dir: str, generator_arg: str = "auto"
) -> tuple[list[str], list[str], dict[str, str], str]:
    """Return `(cfg_args, build_config_args, env, generator_name)` for CMake configure/build."""
    if os.name != "nt":
        prev = cached_generator(build_dir)
        if prev:
            gen = prev
            is_new = False
        else:
            gen = "Ninja" if generator_arg == "auto" else generator_arg
            is_new = True
        cfg: list[str] = []
        if is_new:
            cfg = ["-G", gen]
            if gen == "Ninja" or "Makefiles" in gen:
                cfg.append("-DCMAKE_BUILD_TYPE=Release")
        return cfg, [], msvc_env(), gen

    env = msvc_env()
    prev = cached_generator(build_dir)
    if prev:
        gen = prev
        is_new = False
    else:
        if generator_arg == "auto":
            if shutil.which("ninja", path=env.get("PATH", "")):
                gen = "Ninja"
            else:
                gen = default_vs_generator()
        else:
            gen = generator_arg
        is_new = True

    cfg: list[str] = []
    bcfg: list[str] = []
    if is_new:
        cfg = ["-G", gen]
        if gen == "Ninja":
            cfg.append("-DCMAKE_BUILD_TYPE=Release")
        else:
            cfg += ["-A", "x64"]
    if gen != "Ninja":
        bcfg = ["--config", "Release"]
    return cfg, bcfg, env, gen


def generate_gpu_raster_overlay(build_dir: str) -> str:
    """Generate the patched bui_gpu raster source inside `build_dir`.

    Upstream third_party/bui stays untouched. The three targeted substitutions
    route BUI_NO_INTER generic-sans lookup and BUI_text_default_font() through
    the optional Inter registration helpers appended from
    scripts/cmake/bui_gpu_raster_optional.c, so importing
    justjavac/bui/font_inter restores upstream rendering for every CSS generic
    sans alias (Inter, sans-serif, system-ui, Tk names, ...) and italic styles.
    """
    upstream = os.path.join(SRC, "gpu", "intern", "gpu_raster.c")
    appendix = os.path.join(ROOT, "scripts", "cmake", "bui_gpu_raster_optional.c")
    src = open(upstream, encoding="utf-8").read()
    appendix_src = open(appendix, encoding="utf-8").read()
    patches = [
        (
            "static int face_lookup(const char *family, int style, int *r_have, int strict)\n{",
            "static int bui_optional_inter_lookup(int bold, int style, int *r_have);\n\n"
            "static int face_lookup(const char *family, int style, int *r_have, int strict)\n{",
            1,
        ),
        (
            "#  ifdef BUI_NO_INTER\n  (void)generic;\n#  else",
            "#  ifdef BUI_NO_INTER\n"
            "  if (fam == 0 && generic) {\n"
            "    int have = 0;\n"
            "    const int f = bui_optional_inter_lookup(want & 1, style, &have);\n"
            "    if (f >= 0) {\n"
            "      *r_have = have;\n"
            "      return f;\n"
            "    }\n"
            "  }\n"
            "#  else",
            1,
        ),
        (
            "const void *BUI_text_default_font(int *r_len)\n{\n  if (r_len) {\n    *r_len = 0;\n  }\n  return NULL;\n}",
            "static const void *bui_optional_inter_default_font(int *r_len);\n"
            "const void *BUI_text_default_font(int *r_len)\n{\n"
            "  return bui_optional_inter_default_font(r_len);\n}",
            2,
        ),
    ]
    for old, new, expected in patches:
        found = src.count(old)
        if found != expected:
            raise SystemExit(
                f"gpu_raster.c overlay anchor changed: expected {expected}, found {found}: {old[:60]!r}"
            )
        src = src.replace(old, new)
    out = src + "\n" + appendix_src
    out_dir = os.path.join(build_dir, "generated")
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, "bui_gpu_raster_optional.c")
    old_content = None
    if os.path.isfile(out_path):
        old_content = open(out_path, encoding="utf-8").read()
    if old_content != out:
        with open(out_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(out)
    return out_path


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument(
        "--profile",
        default="default",
        choices=["default", "base", "media", "full"],
        help="feature profile (default: upstream default features without EXR/AVIF/JXL; full adds them)",
    )
    ap.add_argument("--build-dir", default=None)
    ap.add_argument("--clean", action="store_true")
    ap.add_argument("--jobs", type=int, default=0)
    ap.add_argument("--target", nargs="+", default=["bui_kit", "bui_api"])
    ap.add_argument("--asan", action="store_true", help="build libraries with AddressSanitizer")
    ap.add_argument(
        "--generator",
        default="auto",
        help="CMake generator (default: auto -> Ninja when available, else Visual Studio from vswhere; cached build dirs reuse their recorded generator)",
    )
    args = ap.parse_args()

    if not os.path.isdir(SRC):
        print("third_party/bui missing; run scripts/sync_upstream.py first", file=sys.stderr)
        return 1
    dir_profile = "full" if args.profile == "default" else args.profile
    default_dir = f"kit-{dir_profile}" + ("-asan" if args.asan else "")
    build_dir = os.path.abspath(args.build_dir or os.path.join(ROOT, "build", default_dir))
    if args.clean and os.path.isdir(build_dir):
        build_root = os.path.realpath(os.path.join(ROOT, "build"))
        target_real = os.path.realpath(build_dir)
        if target_real == build_root or os.path.commonpath([build_root, target_real]) != build_root:
            print(f"refusing --clean on unsafe build dir outside {build_root}: {build_dir}", file=sys.stderr)
            return 2
        shutil.rmtree(build_dir)

    defs = profile_options(args.profile)
    gen_cfg, config, env, gen_name = cmake_platform_setup(build_dir, args.generator)
    cache_path = os.path.join(build_dir, "CMakeCache.txt")
    cached_c_flags = ""
    if os.path.isfile(cache_path):
        for line in open(cache_path, encoding="utf-8", errors="replace").read().splitlines():
            if line.startswith("CMAKE_C_FLAGS:"):
                cached_c_flags = line.split("=", 1)[1]
                break

    if args.asan and os.name == "nt":
        extra = [
            "-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL",
            "-DCMAKE_C_FLAGS=/fsanitize=address /Z7",
            "-DCMAKE_CXX_FLAGS=/fsanitize=address /Z7",
        ]
    elif args.asan:
        san = "-fsanitize=address,undefined -fno-omit-frame-pointer -g"
        extra = [
            "-DCMAKE_BUILD_TYPE=Release",
            f"-DCMAKE_C_FLAGS={san}",
            f"-DCMAKE_CXX_FLAGS={san}",
        ]
    elif os.name == "nt":
        extra = ["-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded"]
        if "sanitize" in cached_c_flags:
            extra.append("-DCMAKE_C_FLAGS=/DWIN32 /D_WINDOWS")
            extra.append("-DCMAKE_CXX_FLAGS=/DWIN32 /D_WINDOWS /EHsc")
    else:
        extra = ["-DCMAKE_BUILD_TYPE=Release"]
        if "sanitize" in cached_c_flags:
            extra.append("-DCMAKE_C_FLAGS=")
            extra.append("-DCMAKE_CXX_FLAGS=")

    # Always configure: cached CMakeCache.txt must not silently ignore changed
    # CRT/sanitizer/profile flags or leave a failed configure half-generated.
    overlay_src = generate_gpu_raster_overlay(build_dir)
    cmd = ["cmake", "-S", SRC, "-B", build_dir] + gen_cfg + extra
    cmd += [
        f"-DCMAKE_PROJECT_INCLUDE={os.path.join(ROOT, 'scripts', 'cmake', 'bui_optional_assets.cmake')}",
        f"-DBUI_GPU_RASTER_OVERLAY={overlay_src}",
        f"-DBUI_GPU_INTERN_INCLUDE={os.path.join(SRC, 'gpu', 'intern')}",
        f"-DBUI_EMPTY_ICONS_FORCE_INCLUDE={os.path.join(ROOT, 'scripts', 'cmake', 'bui_empty_icons_include.h')}",
        f"-DBUI_EMPTY_ICONS_FALLBACK_SRC={os.path.join(ROOT, 'scripts', 'cmake', 'bui_empty_icons_fallback.c')}",
    ]
    for k, v in defs.items():
        cmd.append(f"-D{k}={v}")
    run(cmd, env=env)

    bcmd = ["cmake", "--build", build_dir] + config + ["--target"] + list(args.target)
    if args.jobs:
        bcmd += ["--parallel", str(args.jobs)]
    if os.name == "nt" and gen_name != "Ninja":
        # MSBuild /m parallel switch (only for Visual Studio generators, not Ninja)
        bcmd += ["--", "/m"]
    run(bcmd, env=env)

    want = (
        ("bui_kit.lib", "bui_api.lib", "bui_gpu.lib", "bui_core.lib")
        if os.name == "nt"
        else ("libbui_kit.a", "libbui_api.a", "libbui_gpu.a", "libbui_core.a")
    )
    libs = []
    for dp, _dn, fn in os.walk(build_dir):
        if "CMakeFiles" in dp:
            continue
        for n in fn:
            if n in want:
                libs.append(os.path.join(dp, n))
    libs.sort()
    print("built libraries:")
    for l in libs:
        print("  ", l)
    return 0


if __name__ == "__main__":
    sys.exit(main())
