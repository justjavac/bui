#!/usr/bin/env python3
"""Shared subprocess and built-executable helpers for repository scripts.

- `configure_stdio` forces UTF-8 with replacement on stdout/stderr so UTF-8 child
  output never raises `UnicodeEncodeError` on GBK/cp1252 consoles.
- `run_guarded` runs a child in its own process group/session and, on timeout,
  kills the entire process tree with a bounded `communicate()` grace period
  (plain `subprocess.run(timeout=...)` kills only the direct child and can block
  forever on Windows while grandchildren hold the stdout/stderr pipes open).
- `find_moon_exe` locates a `moon build` native executable matching both `name`
  and `name.exe` on every OS (Linux toolchains emitting `<name>.exe` included),
  skipping `test`/`check` output directories and preferring fresh artifacts.
"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def configure_stdio() -> None:
    for stream in (sys.stdout, sys.stderr):
        reconfigure = getattr(stream, "reconfigure", None)
        if callable(reconfigure):
            try:
                reconfigure(encoding="utf-8", errors="replace")
            except Exception:
                pass


def write_text_atomic(path: str, text: str) -> None:
    import tempfile

    d = os.path.dirname(os.path.abspath(path))
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".tmp_write_", dir=d)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        os.replace(tmp, path)
    except Exception:
        if os.path.isfile(tmp):
            try:
                os.remove(tmp)
            except OSError:
                pass
        raise


def kill_tree(proc: subprocess.Popen) -> None:
    if os.name == "nt":
        try:
            subprocess.run(
                ["taskkill", "/F", "/T", "/PID", str(proc.pid)],
                capture_output=True,
                timeout=20,
                check=False,
            )
            return
        except Exception:
            pass
        try:
            proc.kill()
        except Exception:
            pass
        return
    import signal

    try:
        os.killpg(proc.pid, signal.SIGKILL)
    except Exception:
        try:
            proc.kill()
        except Exception:
            pass


def run_guarded(
    cmd: list[str],
    *,
    cwd: str | None = None,
    env: dict[str, str] | None = None,
    timeout: float | None = None,
    capture: bool = True,
) -> subprocess.CompletedProcess:
    """Run `cmd` with process-tree timeout cleanup and UTF-8 text output.

    Raises `subprocess.TimeoutExpired` (with decoded `.output`/`.stderr`) after
    killing the process tree when `timeout` expires.
    """
    kwargs: dict = {
        "cwd": cwd,
        "env": env,
        "stdin": subprocess.DEVNULL,
    }
    if os.name == "nt":
        kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
    else:
        kwargs["start_new_session"] = True
    if capture:
        kwargs["stdout"] = subprocess.PIPE
        kwargs["stderr"] = subprocess.PIPE

    p = subprocess.Popen(cmd, **kwargs)
    try:
        out, err = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        kill_tree(p)
        try:
            out, err = p.communicate(timeout=30)
        except subprocess.TimeoutExpired:
            out, err = b"", b""
        out_s = out.decode("utf-8", errors="replace") if isinstance(out, bytes) else (out or "")
        err_s = err.decode("utf-8", errors="replace") if isinstance(err, bytes) else (err or "")
        raise subprocess.TimeoutExpired(cmd, timeout or 0, output=out_s, stderr=err_s)

    out_s = out.decode("utf-8", errors="replace") if isinstance(out, bytes) else out
    err_s = err.decode("utf-8", errors="replace") if isinstance(err, bytes) else err
    return subprocess.CompletedProcess(cmd, p.returncode, out_s, err_s)


def find_moon_exe(
    name: str, *, release: bool = False, pkg_subdir: str | None = None
) -> str | None:
    """Find a freshly built native executable under `_build/native/<mode>`.

    Matches both `name` and `name.exe` regardless of host OS, excludes test and
    check build directories, and picks the most recently modified binary rather
    than relying on fixed `examples/` vs `dev/src/examples/` loop order.
    """
    mode = "release" if release else "debug"
    base = os.path.join(ROOT, "_build", "native", mode)
    names = {name, name + ".exe"}
    pkg_marker = "/" + pkg_subdir.strip("/") + "/" if pkg_subdir else None
    candidates: list[tuple[tuple[int, int, int], str]] = []
    if not os.path.isdir(base):
        return None
    for dp, dn, fn in os.walk(base):
        dn[:] = [d for d in dn if d not in ("CMakeFiles", "test", "check")]
        for n in fn:
            if n not in names:
                continue
            p = os.path.join(dp, n)
            if not os.path.isfile(p):
                continue
            norm = p.replace("\\", "/").lower()
            in_pkg_dir = 1 if os.path.basename(os.path.dirname(p)) == name else 0
            in_expected_sub = 1 if (pkg_marker and pkg_marker.lower() in (norm + "/")) else 0
            try:
                mtime = int(os.path.getmtime(p))
            except OSError:
                continue
            candidates.append(((in_expected_sub, in_pkg_dir, mtime), p))
    if not candidates:
        return None
    candidates.sort(key=lambda t: t[0], reverse=True)
    return candidates[0][1]
