# Aurora Flow (`download_tool`)

Aurora Flow is a dark-themed desktop download manager built with TEA `@ui` (window hosted via `justjavac/bui-rabbita/async_window`, headless flags via `App::run_cli`) and a pure MoonBit coroutine engine (`moonbitlang/core/async`, no `.c` files in this package). It supports HTTP Range resume with `If-Range` validators (strong ETag or `Last-Modified`, automatic restart on `200`), 3xx redirects, speed limiting, and `.part` files renamed on completion.

## Run

```sh
moon run dev/src/examples/download_tool --target native
moon run dev/src/examples/download_tool --target native -- --url https://example.com/file.zip --dir downloads --limit-mbps 10
```

- Flags: `--url URL` (prefill link), `--dir DIR` (save folder, default `downloads`), `--limit-mbps N` (per-task limit, `0` = unlimited), `--size WxH` (default `1040x780`).
- Paste a link and press **Enter** (or click **Add Download**); **Ctrl+V** pastes natively. Same-name links in one folder are auto-suffixed (`file (2).zip`) so downloads never share a `.part` file.
- Filter tasks with **All / Active / Paused / Done / Failed**, toggle **Pause All / Resume All**, or click **Details** on any card for its speed sparkline and transfer metadata.
- Press **P** (outside text inputs) to pause/resume all transfers; **Sample Preview** loads four offline demo rows.

## Headless capture

```sh
moon run dev/src/examples/download_tool --target native -- --screenshot aurora.png --size 1040x780
moon run dev/src/examples/download_tool --target native -- --storyboard shots --size 1040x780
```

`--storyboard DIR` writes seven PNGs (`00-empty` through `06-all-view`: overview, pause/resume, detail drawer, filters) using simulated preview rows with no network traffic.

## Self-tests

```sh
python scripts/run_download_tool_e2e.py
```

Runs four real loopback HTTP scenarios (Range `206`, no-Range `200` fallback, strong-ETag and weak-ETag→`Last-Modified` `If-Range` file swaps) against `--self-test` / `--self-test-ifrange`, verifying pause freeze, cancel/retry, and SHA-256 of downloaded files.
