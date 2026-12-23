#!/usr/bin/env python3
"""End-to-end test for the Rabbita BUI download tool example (`src/examples/download_tool`).

Starts a local stdlib HTTP server on 127.0.0.1 with deterministic payloads and
runs `download_tool.exe --self-test` against it through real UI typing and
button clicks (in a headless `@ui` session while pure MoonBit coroutines on
`moonbitlang/core/async` stream and write `.part` files on the same thread).
Modes are verified:

  1. range   : server honours HTTP `Range` (206). Verifies pause freezes bytes,
               resume requests a non-zero byte offset and gets 206.
  2. norange : server ignores `Range` and answers 200. Verifies the client
               restarts cleanly from byte 0 instead of corrupting the file.
  3. ifrange : `If-Range` conditional range (2 sub-cases: strong ETag, and weak
               ETag falling back to Last-Modified). Server swaps payload bytes
               and validator mid-pause. If client sends `If-Range` it gets 200
               and restarts cleanly on v2; an unguarded Range would get 206 and
               fail the SHA-256 check.

After each case all three downloaded files are checked byte-for-byte (SHA-256)
against the source payloads. Everything runs inside a temporary directory
that is deleted afterwards; no files are left in the repository.

Usage:
  python scripts/run_download_tool_e2e.py [--no-build]
"""

from __future__ import annotations

import argparse
import hashlib
import http.server
import os
import random
import shutil
import subprocess
import sys
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPECS = {
    "alpha_payload.bin": 16 * 1024 * 1024,
    "beta_payload.bin": 8 * 1024 * 1024,
    "gamma_payload.bin": 8 * 1024 * 1024,
}


def sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def write_payloads(src_dir: str) -> dict[str, str]:
    os.makedirs(src_dir, exist_ok=True)
    hashes = {}
    for i, (name, size) in enumerate(SPECS.items()):
        p = os.path.join(src_dir, name)
        with open(p, "wb") as f:
            f.write(random.Random(1000 + i).randbytes(size))
        hashes[name] = sha256(p)
    return hashes


def make_handler(src_dir: str, support_range: bool, log: list[str]):
    class Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, *_args) -> None:
            pass

        def do_GET(self) -> None:
            path = self.path.split("?", 1)[0].lstrip("/")
            fp = os.path.join(src_dir, path)
            if path not in SPECS or not os.path.isfile(fp):
                body = b"not found"
                self.send_response(404)
                self.send_header("Content-Type", "text/plain")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
                return

            size = os.path.getsize(fp)
            rng_hdr = self.headers.get("Range")
            f = open(fp, "rb")
            try:
                start = 0
                if rng_hdr and rng_hdr.startswith("bytes=") and support_range:
                    try:
                        start = int(rng_hdr[6:].split("-", 1)[0])
                    except ValueError:
                        start = 0
                    if start >= size:
                        self.send_response(416)
                        self.send_header("Content-Range", f"bytes */{size}")
                        self.end_headers()
                        return
                    log.append(f"{path} {start}-{size - 1}/{size}")
                    self.send_response(206)
                    self.send_header("Content-Range", f"bytes {start}-{size - 1}/{size}")
                    self.send_header("Accept-Ranges", "bytes")
                    self.send_header("Content-Length", str(size - start))
                    self.end_headers()
                    f.seek(start)
                else:
                    if rng_hdr:
                        log.append(f"{path} IGNORED {rng_hdr}")
                    self.send_response(200)
                    self.send_header("Content-Type", "application/octet-stream")
                    self.send_header("Accept-Ranges", "bytes")
                    self.send_header("Content-Length", str(size))
                    self.end_headers()

                remaining = size - start
                while remaining > 0:
                    chunk = f.read(min(65536, remaining))
                    if not chunk:
                        break
                    try:
                        self.wfile.write(chunk)
                    except OSError:
                        return
                    remaining -= len(chunk)
                    time.sleep(0.0005)
            finally:
                f.close()

    return Handler


def run_case(name: str, support_range: bool, limit_mbps: int, exe: str, base_tmp: str) -> None:
    src_dir = os.path.join(base_tmp, f"src_{name}")
    hashes = write_payloads(src_dir)
    range_log: list[str] = []
    handler = make_handler(src_dir, support_range, range_log)
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    port = httpd.server_address[1]
    thread = threading.Thread(target=httpd.serve_forever, daemon=True)
    thread.start()
    work_dir = os.path.join(base_tmp, f"dl_{name}")
    os.makedirs(work_dir, exist_ok=True)
    url = f"http://127.0.0.1:{port}"
    t0 = time.time()
    try:
        p = subprocess.run(
            [
                exe,
                "--self-test",
                work_dir,
                "--server",
                url,
                "--limit-mbps",
                str(limit_mbps),
            ],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=180,
        )
    finally:
        httpd.shutdown()
        httpd.server_close()

    dt = time.time() - t0
    print(f"[{name}] download_tool --self-test exit={p.returncode} ({dt:.1f}s)")
    for line in p.stdout.splitlines():
        if not line.startswith("  [t=") and not line.startswith("  [timeout]"):
            print("  " + line)
    if p.returncode != 0:
        sys.stdout.write(p.stderr[-4000:])
        raise RuntimeError(f"case {name}: self-test executable failed with {p.returncode}")

    for fname in SPECS:
        fp = os.path.join(work_dir, fname)
        if not os.path.isfile(fp):
            raise RuntimeError(f"case {name}: missing downloaded file {fname}")
        if os.path.isfile(fp + ".part"):
            raise RuntimeError(f"case {name}: leftover .part file for {fname}")
        if sha256(fp) != hashes[fname]:
            raise RuntimeError(f"case {name}: SHA256 mismatch for {fname}")

    if support_range:
        nonzero = [x for x in range_log if not x.startswith("alpha_payload.bin 0-") and " " in x and not x.split(" ", 1)[1].startswith("0-")]
        if not nonzero:
            raise RuntimeError(f"case {name}: expected non-zero Range resume request, log={range_log}")
        print(f"[{name}] SHA-256 OK for all 3 files; HTTP 206 Range resume observed: {nonzero[:2]}")
    else:
        ignored = [x for x in range_log if "IGNORED" in x]
        if not ignored:
            raise RuntimeError(f"case {name}: expected client to send Range and receive 200 fallback, log={range_log}")
        print(f"[{name}] SHA-256 OK for all 3 files; 200 fallback observed: {ignored[:2]}")


def run_ifrange_case(exe: str, base_tmp: str) -> None:
    """Runs `If-Range` checks for strong ETag and weak-ETag->Last-Modified fallback."""
    import threading

    sub_cases = [
        (
            "ifrange_strong_etag",
            '"v1-strong"',
            '"v2-strong"',
            "Tue, 22 Dec 2026 10:00:00 GMT",
            "Tue, 22 Dec 2026 10:01:00 GMT",
            '"v1-strong"',
        ),
        (
            "ifrange_weak_etag_lastmod",
            'W/"weak-1"',
            'W/"weak-2"',
            "Tue, 22 Dec 2026 10:00:00 GMT",
            "Tue, 22 Dec 2026 10:01:00 GMT",
            "Tue, 22 Dec 2026 10:00:00 GMT",
        ),
    ]
    v1 = random.Random(7001).randbytes(8 * 1024 * 1024)
    v2 = random.Random(7002).randbytes(8 * 1024 * 1024)  # same size, different bytes!

    for name, etag1, etag2, lm1, lm2, expected_ifrange in sub_cases:
        work_dir = os.path.join(base_tmp, "dl_" + name)
        os.makedirs(work_dir, exist_ok=True)
        swap_flag = os.path.join(work_dir, "swap.flag")
        lock = threading.Lock()
        state = {"data": v1, "etag": etag1, "lastmod": lm1}
        if_range_log: list[str] = []
        status_log: list[int] = []

        class H(http.server.BaseHTTPRequestHandler):
            def log_message(self, *_args) -> None:
                pass

            def do_GET(self) -> None:
                if self.path.split("?", 1)[0] != "/mutable_payload.bin":
                    self.send_response(404)
                    self.send_header("Content-Length", "0")
                    self.end_headers()
                    return
                with lock:
                    data = state["data"]
                    etag = state["etag"]
                    lm = state["lastmod"]
                size = len(data)
                rng = self.headers.get("Range")
                ifr = self.headers.get("If-Range")
                validator_now = etag if not etag.startswith("W/") else lm
                start = 0
                code = 200
                if rng and rng.startswith("bytes="):
                    try:
                        start = int(rng[6:].split("-", 1)[0])
                    except ValueError:
                        start = 0
                    if start >= size:
                        self.send_response(416)
                        self.send_header("Content-Range", f"bytes */{size}")
                        self.end_headers()
                        return
                    if_range_log.append(str(ifr) if ifr is not None else "<none>")
                    if ifr is not None and ifr.strip() != validator_now:
                        # Valid If-Range failed -> full representation with 200
                        code = 200
                        start = 0
                    else:
                        # Missing If-Range still gets 206 on purpose: a client that did
                        # not send If-Range would corrupt bytes and fail SHA-256 below.
                        code = 206
                status_log.append(code)
                self.send_response(code)
                self.send_header("Content-Type", "application/octet-stream")
                self.send_header("ETag", etag)
                self.send_header("Last-Modified", lm)
                self.send_header("Accept-Ranges", "bytes")
                self.send_header("Content-Length", str(size - start))
                if code == 206:
                    self.send_header("Content-Range", f"bytes {start}-{size - 1}/{size}")
                self.end_headers()
                rem = size - start
                try:
                    while rem > 0:
                        chunk = data[start:start + 65536]
                        start += len(chunk)
                        self.wfile.write(chunk)
                        rem -= len(chunk)
                        time.sleep(0.0005)
                except OSError:
                    return

        httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
        port = httpd.server_address[1]
        threading.Thread(target=httpd.serve_forever, daemon=True).start()

        def watcher() -> None:
            while True:
                if os.path.isfile(swap_flag):
                    with lock:
                        state["data"] = v2
                        state["etag"] = etag2
                        state["lastmod"] = lm2
                    try:
                        os.remove(swap_flag)
                    except OSError:
                        pass
                    return
                time.sleep(0.02)

        threading.Thread(target=watcher, daemon=True).start()
        url = f"http://127.0.0.1:{port}"
        try:
            p = subprocess.run(
                [exe, "--self-test-ifrange", work_dir, "--server", url],
                cwd=ROOT,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=120,
            )
        finally:
            httpd.shutdown()
            httpd.server_close()

        if p.returncode != 0:
            print(p.stdout)
            sys.stdout.write(p.stderr[-4000:])
            raise RuntimeError(f"case {name}: ifrange self-test failed with {p.returncode}")

        fp = os.path.join(work_dir, "mutable_payload.bin")
        if not os.path.isfile(fp) or os.path.isfile(fp + ".part"):
            raise RuntimeError(f"case {name}: final file missing or .part left")
        if sha256(fp) != hashlib.sha256(v2).hexdigest():
            raise RuntimeError(f"case {name}: downloaded file is NOT v2 (If-Range failed to prevent stale splice!)")

        ir_values = if_range_log
        if not ir_values:
            raise RuntimeError(f"case {name}: no Range resume request was sent")
        if any(v != expected_ifrange for v in ir_values):
            raise RuntimeError(
                f"case {name}: unexpected If-Range values {ir_values}, expected {expected_ifrange}"
            )
        if any("W/" in v for v in ir_values):
            raise RuntimeError(f"case {name}: weak ETag leaked into If-Range: {ir_values}")
        # Initial full download is 200; after validator change the Range+If-Range
        # resume must get another 200 (restart from byte 0) and never a partial 206.
        if status_log.count(200) < 2 or 206 in status_log:
            raise RuntimeError(
                f"case {name}: expected initial 200 + resumed 200 and zero 206 after validator change, got {status_log}"
            )
        print(
            f"[{name}] OK: If-Range={ir_values}, server statuses={status_log}, "
            "SHA-256 matches v2 after mid-pause file swap"
        )


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--no-build", action="store_true", help="skip `moon build` (use existing executable)")
    args = ap.parse_args()

    r = None
    if not args.no_build:
        r = subprocess.run(
            ["moon", "build", "src/examples/download_tool", "--target", "native"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        if r.returncode != 0:
            sys.stdout.write(r.stdout or "")
            sys.stderr.write(r.stderr or "")
            print("failed to build download_tool", file=sys.stderr)
            return 1

    exe_names = {"download_tool", "download_tool.exe"}
    exe = ""
    for sub in ("examples", "src/examples"):
        for n in sorted(exe_names):
            cand = os.path.join(ROOT, "_build", "native", "debug", "build", sub, "download_tool", n)
            if os.path.isfile(cand):
                exe = cand
                break
        if exe:
            break
    if not exe:
        found: list[str] = []
        base = os.path.join(ROOT, "_build", "native", "debug", "build")
        for dp, _dn, fn in os.walk(base):
            for n in fn:
                if n in exe_names:
                    found.append(os.path.join(dp, n))
        found.sort(key=len)
        if found:
            exe = found[0]
        else:
            print(f"executable not found under {base}", file=sys.stderr)
            if r is not None:
                print("moon build stdout:", (r.stdout or "")[-2000:], file=sys.stderr)
                print("moon build stderr:", (r.stderr or "")[-2000:], file=sys.stderr)
            return 1

    tmp = tempfile.mkdtemp(prefix="bui_dl_e2e_")
    try:
        run_case("range", True, 4, exe, tmp)
        run_case("norange", False, 6, exe, tmp)
        run_ifrange_case(exe, tmp)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    print("download_tool E2E: ALL CASES PASSED (range 206, norange 200 fallback, If-Range strong & weak-ETag->Last-Modified; SHA-256 verified)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
