# download_tool

Pure MoonBit coroutine download manager: Rabbita BUI TEA (`@ui`) + `moonbitlang/core/async`
engine (HTTP streaming + async fs, zero `.c` files here). Features: HTTP Range resume with
RFC 7233 `If-Range` (strong ETag or `Last-Modified` fallback, restart on `200`), 3xx redirects,
speed limit, pause/resume, cancel (removes `.part`), retry, remove, and Clear Done. Downloads
write `<file>.part` and rename to the final filename on completion.

## Window and headless usage

No flags opens the native `BUI Downloader` window (default 1040x780).
```sh
moon run src/examples/download_tool --target native -- --url https://example.com/file.bin --limit-mbps 5 --dir downloads
moon run src/examples/download_tool --target native -- --url https://example.com/a.bin --dir downloads --limit-mbps 5 --size 1200x860
moon run src/examples/download_tool --target native -- --screenshot dl.png --size 1040x780
moon run src/examples/download_tool --target native -- --storyboard shots
```
- `--url URL`, `--dir DIR`, `--limit-mbps N`: prefill URL, save directory (default `downloads`), and speed limit in MB/s (`0` = unlimited).
- `--size WxH`: window or headless frame size (default `1040x780`).
- `--screenshot FILE`: one headless PNG frame; `--storyboard DIR`: storyboard PNGs (`00-initial`..`04-reloaded`) using sample preview rows (no network).

## Self-tests and E2E verification

Against a local test server (`--server` defaults to `http://127.0.0.1:18080`):
```sh
moon run src/examples/download_tool --target native -- --self-test DIR --server http://127.0.0.1:18080
moon run src/examples/download_tool --target native -- --self-test-ifrange DIR --server http://127.0.0.1:18080
python scripts/run_download_tool_e2e.py
```
`--self-test-ifrange` swaps server payload mid-pause via `swap.flag`. The Python script runs
a local server and verifies range/no-range/ifrange SHA-256 (`--no-build` reuses a binary).
