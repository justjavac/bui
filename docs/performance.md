# Performance and binary size notes

Practical guidance for choosing C kit feature profiles, minimizing final executable size, and getting the best runtime speed from `bui`.

## 1. C kit feature profiles (`scripts/build_kit.py`)

`bui` compiles the upstream C runtime (`third_party/bui`) into four static libraries (`bui_kit`, `bui_api`, `bui_gpu`, `bui_core`). Upstream supports per-feature CMake options (`third_party/bui/features.json`):

- A part that is **off** compiles **zero** sources and **costs no binary size**, while its **C API stays linked** (`@bui` keeps all **451/451** C functions bound) and reports the missing part at runtime.
- Feature macros (`BUI_IMAGE_PNG`, etc.) are `PRIVATE` to C target compilation — they never change public headers, struct layouts or MoonBit FFI ABI.

`build_kit.py --profile` choices (never edit `third_party/bui/features.json`):

| Profile | What it enables | Default output directory | When to choose it |
|---|---|---|---|
| `default` (**default**) | Upstream `default: true` + `always: true` features: PNG, JPEG, WebP, GIF, BMP, TGA, QOI, TIFF, HDR, PNM, HEIC, SVG, video, GPU, FreeType, anim, shell, filebrowser (plus text). Omits optional `exr`, `avif`, `jxl`. | `build/kit-full` (`build/kit-full-asan` with `--asan`) | Almost every app — smaller binaries and much faster C builds. |
| `full` | Everything in `default` **plus** `exr`, `avif`, `jxl` decoders (and their heavy C/C++ deps: JXL, Highway, Brotli, dav1d, OpenEXR). | `build/kit-full` | Apps that must decode `.exr`, `.avif` or `.jxl` images via BUI's C image API. |
| `media` | Upstream `media` runtime set (all image formats + video; no `gpu`/`shell`/`filebrowser`). | `build/kit-media` | Only if you explicitly match that upstream runtime profile. |
| `base` | Upstream `base` runtime set (SVG + FreeType + anim only; no PNG/JPEG/WebP C decoders). | `build/kit-base` | Very constrained apps using SVG or MoonBit-side image decoders only. |

Notes:

- All profiles share the same C API coverage (`python scripts/check_coverage.py` stays **451/451**) and keep `@kit`'s `image_probe_file` / painter image APIs linked — with `default`, trying to decode an EXR/AVIF/JXL file simply reports unsupported/missing part, exactly as upstream designed.
- Note that `@ui` PNG screenshot saving (`Session::save_png`, `App::run_cli`, `encode_png_rgb`) uses pure-MoonBit `mizchi/image`, **not** BUI's C PNG decoder, so screenshots and headless tests work identically across profiles.
- `default` and `full` both write into `build/kit-full` so `gen_link_config.py`, C oracle builds and CI scripts find the four `.lib` / `.a` archives in the same place. When switching profile or generator in an existing `build/kit-full`, pass `--clean` (and rebuild `build/oracle` via `python -B scripts/check_oracle.py` if switching CMake generator or Ninja/MSBuild layout) before running `gen_link_config.py` and tests.

### C library build time and archive size

Back-to-back from-scratch clean builds on the same Windows x64 machine with the same Ninja generator (`build_kit.py --profile <p> --clean --build-dir build/kit-<p>-cmp --target bui_kit bui_api bui_gpu bui_core`, comparing wall time of the full script):

| Profile | Clean C build wall time | Combined size of 4 static `.lib` files |
|---|---:|---:|
| `default` (run 1) | 12.06 s | 13.41 MiB (14,063,688 B) |
| `full` (adds EXR/AVIF/JXL) | 35.00 s | 34.47 MiB (36,146,578 B) |
| `default` (run 2) | 13.96 s | 13.41 MiB (14,063,688 B) |

Averaging the two `default` runs (~13.0 s vs 35.0 s), the default C library build is roughly **2.7x faster** and the four static archives are **61% smaller** (`bui_kit.lib` alone shrinks from ~29.6 MB to ~8.59 MB), reducing both CI build time and download/build time for `moon add` consumers compiling C libraries locally.

## 2. Measured binary sizes (Windows x64 MSVC release)

Measured with `moon build --target native --release` against C libraries built by `build_kit.py`:

| Executable (release) | Before (`--profile full`) | After (`--profile default` default) | Reduction |
|---|---:|---:|---:|
| `kit_hello` | 6,950,912 B (6.63 MiB) | 4,954,112 B (4.72 MiB) | -1,996,800 B (-28.73%) |
| `kit_headless` | 6,938,624 B (6.62 MiB) | 4,940,288 B (4.71 MiB) | -1,998,336 B (-28.80%) |
| `rabbit_counter_styled` | 8,599,040 B (8.20 MiB) | 6,601,728 B (6.30 MiB) | -1,997,312 B (-23.23%) |
| `download_tool` (`Aurora Flow`) | 9,615,872 B (9.17 MiB) | 7,617,536 B (7.26 MiB) | -1,998,336 B (-20.78%) |

Why the previous `full` C build bloated small apps: `full` enabled EXR, AVIF and JPEG XL, whose decoder code and constant lookup tables (JXL modular/VarDCT stages, OpenEXR B44/DWA tables of 256 KiB each, AVIF CDF tables) got pulled into the executable through the format dispatch tables even for programs that never open those formats. Switching the default profile to upstream's default features removes that dead weight without dropping any commonly used codec.

Linker flags (`/OPT:REF`, `/OPT:ICF`) are already active by default in `moon` release links on Windows — adding them explicitly or enabling `/Gy` on the wrapper stub gave 0 measurable byte reduction in controlled relinks. Link-time code generation (`/GL` + `/LTCG`) gave under 1% extra reduction at significant link-time cost, so it is not forced into normal build flags.

## 3. Measured runtime optimizations

Optimizations in this round produce **byte-identical** rendering and capture output (verified by unit tests, exact PNG FNV-1a checksums, C oracle byte parity and strict P0 pixel goldens):

Measured via a temporary whitebox microbenchmark run under `moon test --target native --release` (wall time per operation, minimum across repeated trials; harness removed afterwards):

| Microbenchmark | Before | After | Improvement |
|---|---:|---:|---|
| `Session::flush()` on a 30-card UI tree (no active transitions, layout + paint) | 13.65 ms | 7.03 ms | ~1.94x faster (-48.5%) |
| `Session::pixels()` on a 1040x780 session | 4.70 ms | 1.55 ms | ~3.03x faster (-67.0%) |
| `encode_png_rgb` at 1040x780 (RGBA composite + PNG encode) | 58.75 ms | 50.75 ms | ~1.16x faster (-13.6%) |
| `crop_bytes` on a 400x300 native input crop | 1.03 ms | 0.50 ms | ~2.07x faster (-51.5%) |
| `fx_bytes` converting a 1.92 MB `FixedArray[Byte]` buffer | 1.55 ms | O(1) view (<0.01 ms) | eliminates ~1.92M closure calls and full buffer copy |

Output equivalence checks on the benchmark fixtures:
- `encode_png_rgb` produced identical byte length (`69008` bytes) and identical FNV-1a 64-bit hash (`-1029701078663870666` signed) before and after.
- `crop_bytes` produced identical FNV-1a 64-bit hash (`5851265818947303179`) before and after.
- `Session` computed identical node counts on every flush; full unit suite (`415/415`), download network E2E (4/4), C oracle byte parity (6/6) and strict P0 pixel goldens (58/58) pass unchanged.

What changed internally:

- **Layout pass elimination on non-animated frames**: `Session` layout previously ran a discovery `layout_html` pass (to collect unanimated `ComputedStyle` for transitions) plus a second `layout_html` pass every flush — and each `layout_html` internally runs text-wrap convergence layout iterations. Now, when no transition or keyframe style override is active (`overrides` empty), the computed discovery tree is returned directly (`style_sink` is write-only and `wraps` is local per call, so the second pass was provably identical).
- **Zero-copy `FixedArray[Byte]` → `Bytes` view in FX/offscreen layers**: offscreen FX layer compositing, rounded translucent fills, and mask buffers converted `FixedArray[Byte]` to `Bytes` via `Bytes::makei`, which copied every byte through a closure. All call sites hand the buffer straight to `raster.image` (or return it) without mutating it afterwards, so they now convert in O(1) via `FixedArray::unsafe_reinterpret_as_bytes` (the same primitive `Bytes::makei` itself uses).
- **Single native pass for `Session::pixels()`**: opaque raster alpha fill now happens in C while copying pixels into a freshly allocated `Bytes` buffer (no intermediate `to_fixedarray` copy and no MoonBit byte loop).
- **Row-wise native input crop/overlay capture**: `crop_bytes` and `capture_native_overlays` copy contiguous pixel rows instead of computing `k / cw` and `k % cw` per byte inside a closure; popup masking is checked once per pixel (or skipped entirely when no popups exist) instead of once per byte channel.
- **Faster `encode_png_rgb` RGBA conversion**: one pixel-per-iteration loop into a `FixedArray[Byte]` with O(1) `Bytes` conversion replaces per-byte `i / 4` / `i % 4` closure calls; encoded PNG bytes are unchanged.

## 4. Runtime performance tips for app developers

- **Avoid per-frame heavy tree allocations**: memoize static subtrees with `Val` or stable helpers; keep `update` pure and use `Session::tick(ms)` to drive virtual time in tests.
- **Do not poll `Session::pixels()` every frame unless needed**: even optimized, it copies the full `w*h*4` framebuffer (~3.2 MB at 1040×780). Hoist it out of loops and only capture when saving a screenshot (`Session::save_png` or `App::run_cli`).
- **Async I/O belongs in `ui/async_window`**: use `@async_window.run_window` instead of blocking `App::run` `@cmd` async bridges so network downloads never block UI frames.
- **Cheap pointer feedback**: prefer CSS `.hover(...)` over `on_mouseenter`/`on_mousemove` model `Msg` updates for hover styles, pass a stable `rev` to `@ui.canvas` for static icons/covers, and give `@html.input` shortcuts `.stop_plain_keydown()`. When driving `WindowHost` manually, `host.frames()` counts presented frames so idle pumps should advance it by `0`.
- **Native text inputs**: `Session` hosts `@html.input`/`textarea`/`select` as native controls; avoid redrawing offscreen layers when only text changes, and use `Session::click_id`/`type_text` in tests instead of hand-rolled coordinate loops.

## 5. Frame profiling (`BUI_PROFILE`) and headless benchmark

`bui` supports the same environment switch as upstream BUI profiling:

```sh
# Print average frame breakdown every 60 frames on stderr.
BUI_PROFILE=1 your_app

# Print one line for every instrumented frame (first open, resize, hitches).
BUI_PROFILE=each your_app

# Compare GPU and CPU rasterization / single-threaded raster paths too.
BUI_PROFILE=1 BUI_GPU=1 your_app
BUI_PROFILE=1 BUI_GPU=0 your_app
BUI_PROFILE=1 BUI_RASTER_THREADS=1 your_app
```

- **Any set value enables profiling**, including `0` or an empty string, matching the C kit `getenv("BUI_PROFILE") != NULL` check. Unset disables it and adds only a cached branch to the instrumented hooks.
- Use a **release build** for measurements; debug builds are much slower.
- `BUI_CHECK_DAMAGE=1` is a correctness check that repaints everything for comparison. Do not enable it while benchmarking.

### Output lines

The upstream C kit still prints its own native window lines on stderr, unchanged:

```text
kit ms: raster 0.85  present 0.42  (640x480)
kit stats: sizes 1  renders 60  avg 1.23 ms  p95 1.90 ms  last size to present 0.41 ms
```

On top of that, the MoonBit `@ui` layer prints `frame ms:` lines for window draw callbacks and headless `Session::flush()` frames. The phase names map to the MoonBit pipeline as follows:

| Field | Meaning |
|---|---|
| `frame interval` | Wall time between consecutive frame starts (0 on the first frame) |
| `render` | Root `Val[Html]` evaluation |
| `cascade` | Per-element `@style.resolve` computed-style calls |
| `build` | Virtual node walk, transition/keyframe sampling and style bookkeeping (excluding `cascade`) |
| `layout` | `layout_html_iter` geometry pass when layout is recomputed |
| `place` | Geometry-reuse style patching, node finalization, canvas/island preparation |
| `paint` | `paint_prepared` raster painting into the current draw clip (headless frames paint the whole viewport) |
| `flush` | Window scene-diff/damage bookkeeping (`record_window_paint`) handed to kit |
| `total` | Wall time inside the instrumented draw callback or headless flush |

Unlike the upstream Rust/JS bindings, MoonBit uses crater-layout and an immediate raster painter, so phases such as Rust's `boxes`, `taffy`, and `widgets+hover` are represented by `layout`, `place`, and `paint` instead. `kit ms: raster/present` remains the authoritative native presentation-side measurement.

### Persistent headless benchmark

`dev/src/examples/perf_bench` is a small repeatable benchmark covering static paint, rotating list highlight (style patch), transform animation, and resizing layout scenarios. It prints `avg`, `p50`, `p95`, and `max` frame times and can enforce a frame budget:

```sh
moon build --target native --release dev/src/examples/perf_bench

# Run all scenarios against the 120 Hz (8.3 ms) headless frame budget.
for s in empty list animate layout; do
  BUI_PROFILE=1 _build/native/release/build/justjavac/bui-dev/examples/perf_bench/perf_bench \
    --scenario "$s" --frames 120 --budget-ms 8.3
done
```

`--budget-ms X` exits with status 1 when p95 exceeds `X` ms. A convenience wrapper builds the release binary and runs all scenarios with the 120 Hz budget:

```sh
python -B scripts/perf_budget.py --budget-ms 8.3 --frames 120
```

On a release Windows x64 build, the current reference run is roughly: `empty` avg 0.06 ms / p95 0.10 ms, `animate` avg 0.10 ms / p95 0.20 ms, `layout` avg 0.30 ms / p95 0.51 ms, `list` avg 0.69 ms / p95 1.14 ms (640x480, 120 frames). Use the benchmark for relative A/B comparisons on the same machine; absolute numbers vary by hardware and CI load.
