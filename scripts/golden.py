#!/usr/bin/env python3
"""Golden screenshot / storyboard verification for demos (zero Rust).

Goldens are static PNG frames captured once, stored under `goldens/`, and
indexed by `goldens/manifest.json` (demo, package, mode, size, args, frame
names, width/height and sha256). `compare` builds and runs each registered
demo with `--screenshot` / `--storyboard` (plus `--size`), then checks the
frame set and pixels:

* P0 - byte-identical pixels (preferred);
* P1 - at most 0.1% of pixels differ by more than 8/255 in any channel and
  the grayscale SSIM is >= 0.995 (accepted unless `--strict`);
* P2 - anything worse (fails).

Usage:
  python scripts/golden.py list
  python scripts/golden.py capture --demo NAME --package dev/src/examples/NAME \
      --mode both --size 320x180 [--release]
  python scripts/golden.py compare [--demo NAME] [--release] [--no-build]
  python scripts/golden.py storyboard-compare ACTUAL_DIR GOLDEN_DIR
  python scripts/golden.py self-test
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib

from proc_utils import configure_stdio, find_moon_exe, run_guarded

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GOLDENS = os.path.join(ROOT, "goldens")
MANIFEST = os.path.join(GOLDENS, "manifest.json")

try:  # optional fast decoder; pure-Python fallback below
    from PIL import Image as _PILImage  # type: ignore
except Exception:  # pragma: no cover
    _PILImage = None


# ---- PNG decode / encode ----------------------------------------------------


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa = abs(p - a)
    pb = abs(p - b)
    pc = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def decode_png(path: str) -> tuple[int, int, bytes]:
    """Decodes an 8-bit RGB/RGBA/gray PNG into row-major RGB bytes."""
    if _PILImage is not None:
        with _PILImage.open(path) as im:
            rgb = im.convert("RGB")
            return rgb.width, rgb.height, rgb.tobytes()
    data = open(path, "rb").read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path}: not a PNG")
    pos = 8
    idat = bytearray()
    w = h = depth = ctype = interlace = 0
    while pos + 8 <= len(data):
        ln = struct.unpack(">I", data[pos : pos + 4])[0]
        tag = data[pos + 4 : pos + 8]
        chunk = data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if tag == b"IHDR":
            w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", chunk)
        elif tag == b"IDAT":
            idat.extend(chunk)
        elif tag == b"IEND":
            break
    if depth != 8 or interlace != 0 or ctype not in (0, 2, 4, 6):
        raise ValueError(f"{path}: unsupported PNG (depth={depth}, color={ctype}, interlace={interlace})")
    bpp = {0: 1, 2: 3, 4: 2, 6: 4}[ctype]
    raw = zlib.decompress(bytes(idat))
    stride = w * bpp
    out = bytearray(h * stride)
    prev = bytearray(stride)
    p = 0
    for y in range(h):
        ft = raw[p]
        p += 1
        row = bytearray(raw[p : p + stride])
        p += stride
        if ft == 1:
            for i in range(bpp, stride):
                row[i] = (row[i] + row[i - bpp]) & 255
        elif ft == 2:
            for i in range(stride):
                row[i] = (row[i] + prev[i]) & 255
        elif ft == 3:
            for i in range(stride):
                a = row[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + ((a + prev[i]) >> 1)) & 255
        elif ft == 4:
            for i in range(stride):
                a = row[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + _paeth(a, b, c)) & 255
        elif ft != 0:
            raise ValueError(f"{path}: bad PNG filter {ft}")
        out[y * stride : (y + 1) * stride] = row
        prev = row
    if bpp == 3:
        return w, h, bytes(out)
    rgb = bytearray(w * h * 3)
    if bpp == 4:
        for i in range(w * h):
            rgb[i * 3 : i * 3 + 3] = out[i * 4 : i * 4 + 3]
    elif bpp == 2:
        for i in range(w * h):
            rgb[i * 3] = rgb[i * 3 + 1] = rgb[i * 3 + 2] = out[i * 2]
    else:
        rgb = bytearray(out)
    return w, h, bytes(rgb)


def encode_png(w: int, h: int, rgb: bytes) -> bytes:
    """Minimal deterministic RGB8 PNG encoder (used for diff artifacts)."""
    raw = bytearray()
    stride = w * 3
    for y in range(h):
        raw.append(0)
        raw.extend(rgb[y * stride : (y + 1) * stride])

    def chunk(tag: bytes, payload: bytes) -> bytes:
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(bytes(raw), 6))
        + chunk(b"IEND", b"")
    )


def png_size(path: str) -> tuple[int, int]:
    with open(path, "rb") as f:
        head = f.read(24)
    if head[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path}: not a PNG")
    return struct.unpack(">II", head[16:24])


# ---- pixel metrics ----------------------------------------------------------


def grayscale(rgb: bytes) -> list[int]:
    return [
        (rgb[i] * 299 + rgb[i + 1] * 587 + rgb[i + 2] * 114) // 1000
        for i in range(0, len(rgb), 3)
    ]


def ssim(gold: bytes, actual: bytes, w: int, h: int) -> float:
    """Global/local-window SSIM on 8-bit grayscale (8x8 windows, step 4)."""
    ga = grayscale(gold)
    ab = grayscale(actual)
    win = 8
    step = 4
    c1 = (0.01 * 255) ** 2
    c2 = (0.03 * 255) ** 2

    def window_ssim(x0: int, y0: int, ww: int, wh: int) -> float:
        sa = sa2 = sb = sb2 = sab = 0.0
        n = ww * wh
        for y in range(y0, y0 + wh):
            gbase = y * w
            for x in range(x0, x0 + ww):
                a = ga[gbase + x]
                b = ab[gbase + x]
                sa += a
                sa2 += a * a
                sb += b
                sb2 += b * b
                sab += a * b
        ma = sa / n
        mb = sb / n
        va = sa2 / n - ma * ma
        vb = sb2 / n - mb * mb
        cov = sab / n - ma * mb
        return ((2 * ma * mb + c1) * (2 * cov + c2)) / ((ma * ma + mb * mb + c1) * (va + vb + c2))

    if w < win or h < win:
        return window_ssim(0, 0, w, h)
    total = 0.0
    count = 0
    for y in range(0, h - win + 1, step):
        for x in range(0, w - win + 1, step):
            total += window_ssim(x, y, win, win)
            count += 1
    if count == 0:
        return window_ssim(0, 0, w, h)
    return total / count


def compare_pixels(gold: bytes, actual: bytes, w: int, h: int, strict: bool = False) -> dict:
    """Compares two RGB buffers; returns status (P0/P1/P2) and metrics."""
    if gold == actual:
        return {"status": "P0", "identical": True, "changed": 0, "over": 0, "ratio": 0.0, "max_diff": 0, "ssim": 1.0}
    total = max(1, w * h)
    changed = 0
    over = 0
    max_diff = 0
    for i in range(0, len(gold), 3):
        d0 = abs(gold[i] - actual[i])
        d1 = abs(gold[i + 1] - actual[i + 1])
        d2 = abs(gold[i + 2] - actual[i + 2])
        m = d0
        if d1 > m:
            m = d1
        if d2 > m:
            m = d2
        if m > max_diff:
            max_diff = m
        if m > 0:
            changed += 1
        if m > 8:
            over += 1
    ratio = changed / total
    score = None if strict else ssim(gold, actual, w, h)
    # P1: no pixel channel differs by more than 8/255, at most 0.1% of pixels
    # differ at all, and grayscale SSIM >= 0.995.
    ok_p1 = (over == 0) and (ratio <= 0.001) and (score is not None) and (score >= 0.995)
    return {
        "status": "P1" if ok_p1 else "P2",
        "identical": False,
        "changed": changed,
        "over": over,
        "ratio": ratio,
        "max_diff": max_diff,
        "ssim": score,
    }


def write_diff(path: str, gold: bytes, actual: bytes, w: int, h: int) -> None:
    out = bytearray(w * h * 3)
    for i in range(0, len(out), 3):
        d = max(abs(gold[i] - actual[i]), abs(gold[i + 1] - actual[i + 1]), abs(gold[i + 2] - actual[i + 2]))
        if d == 0:
            out[i] = out[i + 1] = out[i + 2] = 24
        else:
            out[i] = min(255, d * 6)
            out[i + 1] = 30
            out[i + 2] = 30
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(encode_png(w, h, bytes(out)))


# ---- manifest ---------------------------------------------------------------


def load_manifest() -> dict:
    if not os.path.isfile(MANIFEST):
        return {"schema": 1, "entries": []}
    with open(MANIFEST, encoding="utf-8") as f:
        return json.load(f)


def save_manifest(m: dict) -> None:
    os.makedirs(GOLDENS, exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        json.dump(m, f, indent=2, ensure_ascii=False)
        f.write("\n")


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for blk in iter(lambda: f.read(1 << 16), b""):
            h.update(blk)
    return h.hexdigest()


# ---- building & running demos -----------------------------------------------


def find_exe(name: str, release: bool) -> str:
    p = find_moon_exe(name, release=release)
    if not p:
        mode = "release" if release else "debug"
        raise SystemExit(
            f"golden: executable for {name!r} not found under _build/native/{mode} (build it first or drop --no-build)"
        )
    return p


def build_demo(package: str, release: bool) -> None:
    cmd = ["moon", "build", "--target", "native"]
    if release:
        cmd.append("--release")
    cmd.append(package)
    try:
        p = run_guarded(cmd, cwd=ROOT, timeout=1800)
    except subprocess.TimeoutExpired as ex:
        sys.stderr.write((ex.output or "") + (ex.stderr or ""))
        raise SystemExit(f"golden: build timed out for {package}")
    if p.returncode != 0:
        sys.stderr.write((p.stdout or "") + (p.stderr or ""))
        raise SystemExit(f"golden: build failed for {package}")


def run_demo(entry: dict, out_dir: str, release: bool) -> list[tuple[str, str]]:
    """Runs the demo for one manifest entry; returns [(frame_name, path)]."""
    demo = entry["demo"]
    exe = find_exe(demo, release)
    mode = entry["mode"]
    w, h = entry.get("size", [640, 480])
    args = [exe, "--size", f"{w}x{h}"]
    if mode == "screenshot":
        out_file = os.path.join(out_dir, "screenshot.png")
        args += ["--screenshot", out_file]
    elif mode == "storyboard":
        out_file = os.path.join(out_dir, "storyboard")
        args += ["--storyboard", out_file]
    else:
        raise SystemExit(f"golden: unknown mode {mode!r}")
    try:
        p = run_guarded(args, cwd=out_dir, timeout=900)
    except subprocess.TimeoutExpired as ex:
        sys.stderr.write((ex.output or "") + (ex.stderr or ""))
        raise SystemExit(f"golden: {demo} ({mode}) timed out after 900s")
    if p.returncode != 0:
        sys.stderr.write((p.stdout or "") + (p.stderr or ""))
        raise SystemExit(f"golden: {demo} ({mode}) exited with {p.returncode}")
    frames: list[tuple[str, str]] = []
    if mode == "screenshot":
        if not os.path.isfile(out_file):
            raise SystemExit(f"golden: {demo}: --screenshot did not write {out_file}")
        frames.append(("screenshot.png", out_file))
    else:
        if not os.path.isdir(out_file):
            raise SystemExit(f"golden: {demo}: --storyboard did not create {out_file}")
        for name in sorted(os.listdir(out_file)):
            if name.endswith(".png"):
                frames.append((name, os.path.join(out_file, name)))
        if not frames:
            raise SystemExit(f"golden: {demo}: storyboard wrote no PNG frames")
    return frames


# ---- commands ---------------------------------------------------------------


def cmd_list(args: argparse.Namespace) -> int:
    m = load_manifest()
    if not m["entries"]:
        print("golden: manifest is empty (run `golden.py capture` first)")
        return 0
    for e in m["entries"]:
        names = ", ".join(fr["name"] for fr in e["frames"])
        print(f"{e['demo']:<24} {e['mode']:<10} {e['size'][0]}x{e['size'][1]}  {e['package']}  [{names}]")
    return 0


def cmd_capture(args: argparse.Namespace) -> int:
    m = load_manifest()
    modes = ["screenshot", "storyboard"] if args.mode == "both" else [args.mode]
    if args.size:
        w_s, h_s = args.size.lower().split("x")
        size = [int(w_s), int(h_s)]
    else:
        existing = next((e for e in m["entries"] if e["demo"] == args.demo), None)
        if existing is None:
            print("golden: --size WxH is required for a new demo", file=sys.stderr)
            return 1
        size = existing["size"]
    if not re.fullmatch(r"[A-Za-z0-9_]+", args.demo):
        raise SystemExit(f"golden: invalid --demo name {args.demo!r} (expected [A-Za-z0-9_]+)")
    dest_base = os.path.realpath(GOLDENS)
    for mode in modes:
        entry = {
            "demo": args.demo,
            "package": args.package,
            "mode": mode,
            "size": size,
            "args": ["--screenshot", "<out>"] if mode == "screenshot" else ["--storyboard", "<out>"],
            "frames": [],
        }
        with tempfile.TemporaryDirectory(prefix="bui_golden_cap_") as tmp:
            if not args.no_build:
                build_demo(args.package, args.release)
            frames = run_demo(entry, tmp, args.release)
            dest_dir = os.path.join(GOLDENS, args.demo) if mode == "screenshot" else os.path.join(GOLDENS, args.demo, "storyboard")
            dest_real = os.path.realpath(dest_dir)
            if os.path.commonpath([dest_base, dest_real]) != dest_base or dest_real == dest_base:
                raise SystemExit(f"golden: unsafe destination path {dest_dir}")
            if mode == "storyboard" and os.path.isdir(dest_dir):
                shutil.rmtree(dest_dir)
            os.makedirs(dest_dir, exist_ok=True)
            records = []
            for name, path in frames:
                rel = os.path.relpath(os.path.join(dest_dir, name), GOLDENS).replace("\\", "/")
                dst = os.path.join(GOLDENS, rel)
                shutil.copyfile(path, dst)
                w, h = png_size(dst)
                records.append({"name": name, "file": rel, "width": w, "height": h, "sha256": sha256_file(dst)})
            entry["frames"] = records
        m["entries"] = [e for e in m["entries"] if not (e["demo"] == args.demo and e["mode"] == mode)]
        m["entries"].append(entry)
        print(f"captured {args.demo} {mode}: {len(entry['frames'])} frame(s)")
    m["schema"] = 1
    m["baseline"] = "self-approved"
    m["note"] = "Static baseline frames captured from this repository's own renderer (zero Rust); see goldens/README.md."
    m["captured_at"] = datetime.date.today().isoformat()
    save_manifest(m)
    return 0


def _compare_one(e: dict, actual: list[tuple[str, str]], strict: bool, diff_root: str | None) -> bool:
    expected = {fr["name"]: fr for fr in e["frames"]}
    actual_map = {name: path for name, path in actual}
    ok = True
    missing = sorted(set(expected) - set(actual_map))
    extra = sorted(set(actual_map) - set(expected))
    if missing:
        print(f"[FAIL] {e['demo']} {e['mode']}: missing frames: {', '.join(missing)}")
        ok = False
    if extra:
        print(f"[FAIL] {e['demo']} {e['mode']}: unexpected frames: {', '.join(extra)}")
        ok = False
    for name in sorted(set(expected) & set(actual_map)):
        fr = expected[name]
        gold_path = os.path.join(GOLDENS, fr["file"])
        act_path = actual_map[name]
        gw, gh, gold = decode_png(gold_path)
        aw, ah, act = decode_png(act_path)
        if (gw, gh) != (aw, ah):
            print(f"[FAIL] {e['demo']} {e['mode']}/{name}: size {aw}x{ah} != golden {gw}x{gh}")
            ok = False
            continue
        res = compare_pixels(gold, act, gw, gh, strict=strict)
        if res["status"] == "P0":
            print(f"[OK]   {e['demo']} {e['mode']}/{name}: exact (P0)")
        elif res["status"] == "P1":
            print(
                f"[P1]   {e['demo']} {e['mode']}/{name}: changed={res['changed']} "
                f"({res['ratio'] * 100:.4f}%) max={res['max_diff']} ssim={res['ssim']:.4f}"
            )
        else:
            ssim_s = "n/a" if res["ssim"] is None else f"{res['ssim']:.4f}"
            print(
                f"[FAIL] {e['demo']} {e['mode']}/{name}: changed={res['changed']} "
                f"({res['ratio'] * 100:.4f}%) over8={res['over']} max={res['max_diff']} ssim={ssim_s}"
            )
            ok = False
            if diff_root:
                write_diff(os.path.join(diff_root, e["demo"], e["mode"], name), gold, act, gw, gh)
    return ok


def cmd_compare(args: argparse.Namespace) -> int:
    m = load_manifest()
    entries = [e for e in m["entries"] if (not args.demo or e["demo"] == args.demo)]
    if args.mode:
        entries = [e for e in entries if e["mode"] == args.mode]
    if not entries:
        print("golden: no matching entries (manifest is empty? run capture first)", file=sys.stderr)
        return 1
    if not args.no_build:
        built: set[tuple[str, bool]] = set()
        for e in entries:
            key = (e["package"], args.release)
            if key not in built:
                build_demo(e["package"], args.release)
                built.add(key)
    failed = 0
    diff_root = None if args.no_diff else os.path.join(ROOT, "_analysis", "golden_diff")
    for e in entries:
        with tempfile.TemporaryDirectory(prefix="bui_golden_run_") as tmp:
            try:
                actual = run_demo(e, tmp, args.release)
            except SystemExit as ex:
                print(f"[FAIL] {e['demo']} {e['mode']}: {ex}")
                failed += 1
                continue
            if not _compare_one(e, actual, args.strict, diff_root):
                failed += 1
    total = len(entries)
    if failed:
        print(f"golden: FAILED {failed}/{total} entries")
        if diff_root and os.path.isdir(diff_root):
            print(f"golden: diff frames under {os.path.relpath(diff_root, ROOT)}")
        return 1
    print(f"golden: OK {total}/{total} entries (strict={'yes' if args.strict else 'no'})")
    return 0


def cmd_storyboard_compare(args: argparse.Namespace) -> int:
    act_dir, gold_dir = args.actual, args.golden
    if not os.path.isdir(act_dir) or not os.path.isdir(gold_dir):
        print("storyboard-compare: both directories must exist", file=sys.stderr)
        return 1
    names = lambda d: sorted(n for n in os.listdir(d) if n.endswith(".png"))
    a_names, g_names = names(act_dir), names(gold_dir)
    ok = True
    if a_names != g_names:
        missing = sorted(set(g_names) - set(a_names))
        extra = sorted(set(a_names) - set(g_names))
        if missing:
            print(f"[FAIL] missing frames: {', '.join(missing)}")
        if extra:
            print(f"[FAIL] extra frames: {', '.join(extra)}")
        ok = False
    for name in sorted(set(a_names) & set(g_names)):
        gw, gh, gold = decode_png(os.path.join(gold_dir, name))
        aw, ah, act = decode_png(os.path.join(act_dir, name))
        if (gw, gh) != (aw, ah):
            print(f"[FAIL] {name}: size {aw}x{ah} != {gw}x{gh}")
            ok = False
            continue
        res = compare_pixels(gold, act, gw, gh, strict=args.strict)
        if res["status"] == "P0":
            print(f"[OK]   {name}: exact (P0)")
        elif res["status"] == "P1":
            print(f"[P1]   {name}: changed={res['changed']} ssim={res['ssim']:.4f}")
        else:
            print(f"[FAIL] {name}: changed={res['changed']} max={res['max_diff']}")
            ok = False
    print("storyboard-compare: OK" if ok else "storyboard-compare: FAILED")
    return 0 if ok else 1


def check_baseline_consistency(m: dict | None = None, doc_text: str | None = None) -> dict:
    """Checks manifest vs PNG files on disk and docs/demos-parity.md §2 table.

    Returns summary counts; raises AssertionError on any mismatch. `m` and
    `doc_text` are injectable for in-memory negative tests.
    """
    if m is None:
        m = load_manifest()
    entries = m.get("entries", [])
    if not entries:
        raise AssertionError("golden manifest has no entries")
    referenced = set()
    by_demo = {}
    png_magic = bytes([137, 80, 78, 71, 13, 10, 26, 10])
    for e in entries:
        mode = e["mode"]
        demo = e["demo"]
        rec = by_demo.setdefault(demo, {"package": e["package"], "size": tuple(e["size"]), "modes": {}})
        if rec["package"] != e["package"] or rec["size"] != tuple(e["size"]):
            raise AssertionError(f"inconsistent package/size for demo {demo}")
        if mode in rec["modes"]:
            raise AssertionError(f"duplicate manifest entry for {demo} {mode}")
        rec["modes"][mode] = len(e["frames"])
        for fr in e["frames"]:
            rel = fr["file"]
            if rel in referenced:
                raise AssertionError(f"duplicate frame file in manifest: {rel}")
            referenced.add(rel)
            fp = os.path.join(GOLDENS, rel)
            if not os.path.isfile(fp):
                raise AssertionError(f"missing golden PNG: {rel}")
            data = open(fp, "rb").read()
            if hashlib.sha256(data).hexdigest() != fr["sha256"]:
                raise AssertionError(f"sha256 mismatch for golden PNG: {rel}")
            if len(data) < 24 or data[:8] != png_magic or data[12:16] != b"IHDR":
                raise AssertionError(f"not a valid PNG header: {rel}")
            w, h = struct.unpack(">II", data[16:24])
            if (w, h) != (fr["width"], fr["height"]):
                raise AssertionError(f"PNG size mismatch for {rel}: {(w, h)} != {(fr['width'], fr['height'])}")

    on_disk = set()
    for dp, _dn, fn in os.walk(GOLDENS):
        for f in fn:
            if f.endswith(".png"):
                on_disk.add(os.path.relpath(os.path.join(dp, f), GOLDENS).replace("\\", "/"))
    if on_disk != referenced:
        raise AssertionError(
            f"goldens PNG set differs from manifest: missing={sorted(referenced - on_disk)[:5]} "
            f"extra={sorted(on_disk - referenced)[:5]}"
        )

    if doc_text is None:
        doc_path = os.path.join(ROOT, "docs", "demos-parity.md")
        with open(doc_path, encoding="utf-8") as f:
            doc_text = f.read()
    if "## 2. Golden" not in doc_text:
        raise AssertionError("docs/demos-parity.md missing '## 2. Golden' section")
    s2 = doc_text.split("## 2. Golden", 1)[1].split("\n## ", 1)[0]
    rows = {}
    for line in s2.splitlines():
        if not line.startswith("| `"):
            continue
        cells = [c.strip() for c in line.strip("|").split("|")]
        if len(cells) < 6:
            raise AssertionError(f"malformed parity table row: {line}")
        demo = cells[0].strip("`")
        rows[demo] = (cells[1].strip("`"), cells[2], int(cells[3]), int(cells[4]))

    if set(rows) != set(by_demo):
        raise AssertionError(
            f"demos-parity.md §2 demos mismatch manifest: "
            f"missing={sorted(set(by_demo) - set(rows))} extra={sorted(set(rows) - set(by_demo))}"
        )
    for demo, rec in by_demo.items():
        pkg, size_s, shot_n, sb_n = rows[demo]
        exp_size = f"{rec['size'][0]}×{rec['size'][1]}"
        if pkg != rec["package"] or size_s != exp_size:
            raise AssertionError(
                f"demos-parity.md §2 package/size mismatch for {demo}: {(pkg, size_s)} != {(rec['package'], exp_size)}"
            )
        if shot_n != rec["modes"].get("screenshot", 0) or sb_n != rec["modes"].get("storyboard", 0):
            raise AssertionError(
                f"demos-parity.md §2 frame count mismatch for {demo}: {(shot_n, sb_n)} != {rec['modes']}"
            )
    return {"entries": len(entries), "demos": len(by_demo), "pngs": len(referenced)}


def cmd_self_test(_args: argparse.Namespace) -> int:
    w, h = 64, 64
    base = bytes(((x * 7 + y * 3) % 256) for y in range(h) for x in range(w) for _ in range(3))
    assert compare_pixels(base, base, w, h)["status"] == "P0"
    noisy = bytearray(base)
    noisy[0] = (noisy[0] + 3) & 255  # one pixel, 3 levels: within P1 tolerance
    noisy[1] = (noisy[1] + 5) & 255
    r1 = compare_pixels(base, bytes(noisy), w, h)
    assert r1["status"] == "P1", r1
    assert compare_pixels(base, bytes(noisy), w, h, strict=True)["status"] == "P2"
    bad = bytearray(base)
    bad[0] = (bad[0] + 40) & 255  # one channel above the 8/255 limit: P2
    r2 = compare_pixels(base, bytes(bad), w, h)
    assert r2["status"] == "P2", r2
    many = bytearray(base)
    for i in range(0, 60 * 3, 3):
        many[i] = (many[i] + 2) & 255  # 2.5% of pixels changed: P2
    assert compare_pixels(base, bytes(many), w, h)["status"] == "P2"
    png = encode_png(w, h, base)
    with tempfile.TemporaryDirectory(prefix="bui_golden_selftest_") as tmp:
        path = os.path.join(tmp, "selftest.png")
        with open(path, "wb") as f:
            f.write(png)
        dw, dh, dec = decode_png(path)
        assert (dw, dh) == (w, h) and dec == base
    summary = check_baseline_consistency()
    # Negative in-memory tests: the checker must catch tampered hash and table counts.
    import copy

    good_m = load_manifest()
    bad_m = copy.deepcopy(good_m)
    bad_m["entries"][0]["frames"][0]["sha256"] = "0" * 64
    raised = False
    try:
        check_baseline_consistency(m=bad_m)
    except AssertionError:
        raised = True
    assert raised, "baseline checker failed to catch sha256 tampering"

    doc_path = os.path.join(ROOT, "docs", "demos-parity.md")
    with open(doc_path, encoding="utf-8") as f:
        doc_text = f.read()
    after_h2 = doc_text.split("## 2. Golden", 1)[1]
    body2 = after_h2.split("\n## ", 1)[0]
    first_row_line = next(ln for ln in body2.splitlines() if ln.startswith("| `"))
    bad_doc = doc_text.replace(first_row_line, first_row_line.replace("| 1 |", "| 999 |", 1), 1)
    raised_doc = False
    try:
        check_baseline_consistency(m=good_m, doc_text=bad_doc)
    except (AssertionError, ValueError):
        raised_doc = True
    assert raised_doc, "baseline checker failed to catch table frame-count mismatch"
    print(f"golden self-test: OK (baseline consistency: {summary['entries']} entries, {summary['demos']} demos, {summary['pngs']} PNGs sha256/IHDR verified; parity table in sync)")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_list = sub.add_parser("list")
    p_list.set_defaults(fn=cmd_list)

    p_cap = sub.add_parser("capture")
    p_cap.add_argument("--demo", required=True)
    p_cap.add_argument("--package", required=True)
    p_cap.add_argument("--mode", choices=["screenshot", "storyboard", "both"], default="both")
    p_cap.add_argument("--size", help="WxH (required for a new demo)")
    p_cap.add_argument("--release", action="store_true")
    p_cap.add_argument("--no-build", action="store_true")
    p_cap.set_defaults(fn=cmd_capture)

    p_cmp = sub.add_parser("compare")
    p_cmp.add_argument("--demo")
    p_cmp.add_argument("--mode", choices=["screenshot", "storyboard"])
    p_cmp.add_argument("--release", action="store_true")
    p_cmp.add_argument("--no-build", action="store_true")
    p_cmp.add_argument("--strict", action="store_true", help="require exact pixels (no P1 tolerance)")
    p_cmp.add_argument("--no-diff", action="store_true")
    p_cmp.set_defaults(fn=cmd_compare)

    p_sb = sub.add_parser("storyboard-compare")
    p_sb.add_argument("actual")
    p_sb.add_argument("golden")
    p_sb.add_argument("--strict", action="store_true")
    p_sb.set_defaults(fn=cmd_storyboard_compare)

    p_st = sub.add_parser("self-test")
    p_st.set_defaults(fn=cmd_self_test)

    configure_stdio()
    args = ap.parse_args()
    return args.fn(args)


if __name__ == "__main__":
    sys.exit(main())
