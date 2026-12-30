#!/usr/bin/env python3
"""Generate the native link configuration for the C kit libraries.

The root package `justjavac/bui` (src/moon.pkg) links the C kit libraries
(bui_kit / bui_api / bui_gpu / bui_core) and compiles wrapper.c. Every other
package that builds a native test or executable and reaches the C code through
`@bui` also needs the link flags, because MoonBit does not propagate a
dependency's `link` section to the final link step. Those packages opt in by
containing a `// BEGIN gen-link-config` ... `// END gen-link-config` block
(see src/kit/moon.pkg, dev/src/examples/*/moon.pkg), which this script rewrites.

Usage:
  python scripts/gen_link_config.py --write [--build-dir DIR] [--asan] [--local-stub]
  python scripts/gen_link_config.py --print-flags [--build-dir DIR] [--asan]

In-repo `--write` writes **repo-root-relative** library paths into `moon.pkg`
`cc-link-flags` (linker cwd is the repo root), so `moon.pkg` never carries
machine-local `D:/...` paths and `--write` is idempotent on the same OS. Use
`--print-flags` for external applications: it prints absolute `cc-link-flags`
library paths on one line and writes no files, for pasting into the consumer
package's own `moon.pkg` `link.native.cc-link-flags`.

`stub-cc-flags` in committed `src/moon.pkg` uses relative `-I` candidates
resolved from workspace cwd (works in this repo, `.mooncakes/justjavac/bui`
mooncakes installs, and sibling `./bui` or `../bui` checkouts). For `moon.work`
consumers whose checkout of this repo lives at an arbitrary path, run
`python <BUI>/scripts/gen_link_config.py --write --local-stub` once inside
`<BUI>`: it also appends this checkout's absolute `third_party/bui` include
directories to `src/moon.pkg` `stub-cc-flags`. Run plain `--write` afterwards to
restore the portable relative-only flags before committing `<BUI>` changes.

With `--asan` the link configuration points at the AddressSanitizer build of
the kit libraries (`build/kit-full-asan` by default, made by
`build_kit.py --asan`) and adds the sanitizer compiler flags. Use
`scripts/run_asan.py` to run the tests under ASan: it snapshots the package
files, applies this configuration, runs `moon test`, and restores everything.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SYS_LIBS_WIN = ["user32.lib", "gdi32.lib", "imm32.lib"]
SYS_LIBS_UNIX = ["-lm", "-lpthread", "-ldl"]
STUB_SUBDIRS = ["kit/include", "gpu/include", "core/include", "api", "kit/intern"]
BEGIN = "// BEGIN gen-link-config"
END = "// END gen-link-config"


def rel_or_abs(p: str, absolute: bool = False) -> str:
    ap = os.path.abspath(p)
    if absolute:
        return ap.replace("\\", "/")
    try:
        r = os.path.relpath(ap, ROOT)
        if not r.startswith(".."):
            return r.replace("\\", "/")
    except ValueError:
        pass
    return ap.replace("\\", "/")


def quote_if_space(token: str) -> str:
    return f'"{token}"' if " " in token else token


def find_libs(build_dir: str, plat: str) -> list[str]:
    """Locate the four platform-native static libraries (newest match per name)."""
    want = (
        ["bui_kit.lib", "bui_api.lib", "bui_gpu.lib", "bui_core.lib"]
        if plat == "windows"
        else ["libbui_kit.a", "libbui_api.a", "libbui_gpu.a", "libbui_core.a"]
    )
    best: dict[str, tuple[float, str]] = {}
    for dp, dn, fn in os.walk(build_dir):
        dn[:] = [d for d in dn if d != "CMakeFiles"]
        for n in fn:
            if n in want:
                p = os.path.join(dp, n)
                try:
                    mt = os.path.getmtime(p)
                except OSError:
                    continue
                if n not in best or mt > best[n][0]:
                    best[n] = (mt, p)
    missing = [n for n in want if n not in best]
    if missing:
        raise SystemExit(
            f"could not find all four {plat} libraries ({missing}) under {build_dir}; run scripts/build_kit.py first"
        )
    return [best[n][1] for n in want]


def stub_include_dirs() -> list[str]:
    """Relative include dirs for compiling src/wrapper.c without machine-specific paths.

    MoonBit compiles a dependency's native-stub with cwd set to the consumer
    workspace root. Compilers ignore nonexistent -I directories, so list all
    common layouts (repo root itself, standard .mooncakes location with parent
    fallbacks for app subdirectories, and nested/sibling bui checkouts).
    """
    bases = [
        "third_party/bui",
        ".mooncakes/justjavac/bui/third_party/bui",
        "../.mooncakes/justjavac/bui/third_party/bui",
        "../../.mooncakes/justjavac/bui/third_party/bui",
        "bui/third_party/bui",
        "../bui/third_party/bui",
    ]
    return [b + "/" + s for b in bases for s in STUB_SUBDIRS]


def compute_flags(plat: str, libs: list[str], asan: bool, absolute: bool = False) -> tuple[str, str, str, str]:
    """Returns (stub_flags, link_flags, cc_flags, platform_label) for the target OS."""
    if plat == "windows":
        # MoonBit does not add /O2 for native-stub C; -O2 works on MSVC cl, GCC and Clang.
        stub_flags = "-O2 /utf-8 " + " ".join("/I" + d for d in stub_include_dirs())
        link_flags = " ".join(quote_if_space(rel_or_abs(l, absolute=absolute)) for l in libs) + " " + " ".join(SYS_LIBS_WIN)
        platform = "windows-msvc"
        cc_flags = ""
        if asan:
            # MSVC ASan needs the dynamic CRT (/MD) and debug info; the kit
            # libraries for this variant are built by `build_kit.py --asan`.
            stub_flags += " /fsanitize=address /Z7"
            cc_flags = "/fsanitize=address /Z7"
            # cc-link-flags are passed after /link: add the MSVC ASan runtime
            # import libraries and the dynamic CRT import library explicitly
            # (the kit objects and stub are /MD, MoonBit's own runtime carries
            # static-CRT default libs, so ucrt.lib supplies the __imp_* set).
            link_flags += " /NODEFAULTLIB:libcmt.lib /NODEFAULTLIB:libucrt.lib clang_rt.asan_dynamic-x86_64.lib clang_rt.asan_dynamic_runtime_thunk-x86_64.lib msvcrt.lib ucrt.lib vcruntime.lib"
        return stub_flags, link_flags, cc_flags, platform

    stub_flags = "-O2 " + " ".join("-I" + d for d in stub_include_dirs())
    cc_flags = ""
    dirs = " ".join("-L" + quote_if_space(rel_or_abs(os.path.dirname(l), absolute=absolute)) for l in libs)
    lnames = ["-l" + os.path.basename(l).replace("lib", "").replace(".a", "") for l in libs]
    if plat == "linux":
        # bui_core/bui_jxl contain C++ object files; X11/GL are dlopen()ed at run
        # time (never linked), so only C++ runtime + pthread/dl/m are needed.
        # Group archives so GNU ld resolves any cross-archive references.
        group = " ".join(lnames)
        link_flags = dirs + " -Wl,--start-group " + group + " -Wl,--end-group " + " ".join(SYS_LIBS_UNIX) + " -lstdc++"
        platform = "linux"
        if asan:
            cc_flags = "-fsanitize=address,undefined -fno-omit-frame-pointer -g"
            stub_flags += " " + cc_flags
            link_flags += " -fsanitize=address,undefined"
        return stub_flags, link_flags, cc_flags, platform

    # macOS: ld64 rescans archives, libc++ stdlib and AppKit frameworks from kit CMakeLists.
    link_flags = dirs + " " + " ".join(lnames) + " " + " ".join(SYS_LIBS_UNIX[:2]) + " -lc++ -framework Cocoa -framework CoreGraphics -framework CoreFoundation -lobjc"
    link_flags += " -Wl,-weak_framework,AVFoundation -Wl,-weak_framework,CoreMedia -Wl,-weak_framework,CoreVideo -Wl,-weak_framework,AudioToolbox -Wl,-weak_framework,ImageIO"
    platform = "macos"
    if asan:
        cc_flags = "-fsanitize=address,undefined -fno-omit-frame-pointer -g"
        stub_flags += " " + cc_flags
        link_flags += " -fsanitize=address,undefined"
    return stub_flags, link_flags, cc_flags, platform


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--build-dir", default=None)
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--print-flags", action="store_true", help="print native cc-link-flags to stdout and write nothing")
    ap.add_argument("--asan", action="store_true", help="link the ASan build and pass sanitizer flags")
    ap.add_argument("--platform", choices=["auto", "windows", "linux", "macos"], default="auto", help="target OS for link flags (default: host OS)")
    ap.add_argument("--local-stub", action="store_true", help="also append this checkout's absolute third_party/bui include dirs to src/moon.pkg stub-cc-flags (for moon.work consumers with non-standard checkout paths)")
    args = ap.parse_args()
    plat = args.platform
    if plat == "auto":
        plat = "windows" if os.name == "nt" else ("macos" if sys.platform == "darwin" else "linux")
    if args.build_dir is None:
        args.build_dir = os.path.join(ROOT, "build", "kit-full-asan" if args.asan else "kit-full")

    libs = find_libs(args.build_dir, plat)
    stub_flags, link_flags, cc_flags, platform = compute_flags(plat, libs, args.asan, absolute=args.print_flags)
    if args.local_stub:
        local_dirs = [os.path.join(ROOT, "third_party", "bui", s).replace("\\", "/") for s in STUB_SUBDIRS]
        prefix = "/I" if plat == "windows" else "-I"
        local_flags = " ".join(prefix + (p if plat == "windows" else quote_if_space(p)) for p in local_dirs)
        stub_flags = stub_flags + " " + local_flags
    if args.print_flags:
        print(link_flags)
        return 0
    cc_json = json.dumps(cc_flags.strip())
    root_cc = f'''
      "cc-flags": {cc_json},''' if cc_flags else ""
    other_cc = f'''
      "cc-flags": {cc_json},''' if cc_flags else ""
    root_pkg = f'''// Machine generated by scripts/gen_link_config.py --write -- do not edit by hand.
// Platform: {platform}
pkgtype(kind: "library")

options(
  "native-stub": [ "wrapper.c" ],
  targets: {{ "ffi_gen.mbt": [ "native" ] }},
  link: {{
    "native": {{
      "stub-cc-flags": {json.dumps(stub_flags)},{root_cc}
      "cc-link-flags": {json.dumps(link_flags)},
    }},
  }},
)
'''
    other_block = f'''{BEGIN}
options(__OTHER_STUB__
  link: {{
    "native": {{{other_cc}
      "cc-link-flags": {json.dumps(link_flags)},
    }},
  }},
)
{END}'''

    if not args.write:
        print(root_pkg)
        print(other_block)
        return 0

    with open(os.path.join(ROOT, "src", "moon.pkg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(root_pkg)
    patched = 0
    for src_root in ("src", "rabbita/src", "dev/src"):
        src_dir = os.path.join(ROOT, *src_root.split("/"))
        for dp, dn, fn in os.walk(src_dir):
            if os.path.abspath(dp) == os.path.abspath(os.path.join(ROOT, "src")):
                continue
            pkg = os.path.join(dp, "moon.pkg")
            if not os.path.isfile(pkg):
                continue
            s = open(pkg, encoding="utf-8").read()
            if BEGIN not in s or END not in s:
                continue
            m_stub = re.search(r'options\("native-stub"\s*:\s*(\[[^\]]*\])\s*\)\n?', s)
            if not m_stub:
                m_stub = re.search(r'\n[ \t]*"native-stub"\s*:\s*(\[[^\]]*\]),?', s)
            other_stub = ""
            if m_stub:
                other_stub = '\n  "native-stub": ' + m_stub.group(1) + ','
                s = s[:m_stub.start()] + s[m_stub.end():]
            a = s.index(BEGIN)
            b = s.index(END) + len(END)
            s2 = s[:a] + other_block.replace("__OTHER_STUB__", other_stub) + s[b:]
            if s2 != s:
                with open(pkg, "w", encoding="utf-8", newline="\n") as f:
                    f.write(s2)
            patched += 1
    print(f"wrote src/moon.pkg and patched {patched} package(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
