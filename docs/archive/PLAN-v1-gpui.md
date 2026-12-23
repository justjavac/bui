# Complete Plan for BUI → MoonBit Bindings and Demos Migration

- Document version: v1.0 (planning draft), 2026-12-19
- Analysis baseline: `https://github.com/ppmpreetham/BUI`, commit `67f0d7ac4efb2657244091be0c267116e8f75b05` (2026-12-18, v0.6.0)
- License: GPL-3.0-or-later (bindings and migration artifacts under the same license)
- This document is the deliverable for "plan first": scope, architecture, roadmap, acceptance criteria, acceptance methods, and quality assurance. Except for feasibility probes marked "verified", this document contains no implementation results.

---

## 0. Summary of Conclusions

1. **BUI's runtime is C**: `kit/` (node tree, geometry management, input & interaction, widget drawing, menus, animation, Blender screens/areas, image/animation/video/sound, theme, desktop shell) sits on top of `gpu/` (software rasterizer + D3D11/GL) and `core/`, with the stable C ABI in `kit/include/BUI_kit.h` (1,537 lines, 300+ `BK_*` functions) and headers such as `BUI_anim.h`. **MoonBit native can only call it through the C ABI.**
2. **The Rust bindings have two layers, with the weight on the high-level framework rather than FFI**:
   - `blenderui-sys`: only 5 files / 1,126 lines, 1:1 `unsafe extern` declarations + `build.rs` invoking CMake to build and statically link `bui_kit / bui_gpu / bui_core`.
   - `blenderui`: `src/` 81 files / **43,040 lines** (58,564 lines including tests and examples), implementing a complete framework: HTML elements, CSS parsing and cascade, taffy layout, painting, events, hooks/components, animation & Motion, `ShaderEffect`, `Painter`, Blender screen/areas, etc.
   - The Rust demos depend on the **`blenderui` high-level framework, not the C kit**.
3. **Demos scale and dependency surface**: 27 demos (23,315 lines) + 9 shared modules (784 lines) = **24,099 lines**; heavy use of `.class()` (1,319 times), `div()` (1,233 times), 33 `<style>` stylesheets (109 `@keyframes`, 100+ CSS properties), 22 with `--storyboard` scripted headless replay, 14 using `Fx` GLSL shaders, 14 using `Painter`, 8 using Blender screen/areas, and 22 using animation. They **do not use** `rsx!`, `css!`, `tw!`, Tailwind, hooks, or component macros—this greatly narrows the scope the MoonBit high-level layer needs to cover.
4. **Therefore the bindings must be delivered in three parts**:
   - `bui/sys` + `bui/kit`: corresponding to `blenderui-sys` + safe wrappers, the "MoonBit bindings for BUI" proper;
   - `bui/ui` (+ `bui/widgets`): corresponding to the subset of the `blenderui` crate needed by demos, implemented natively in MoonBit;
   - `bui/demos/*`: full migration of the 27 demos + shared harness.
5. **Acceptance uses the original Rust demos as the oracle**: under the same pinned commit, use headless mode (`--screenshot` / `--storyboard`, CPU raster + virtual clock) to generate golden frames and layout data; the MoonBit version runs the same CLI suite, performing **layout geometry comparison + pixel comparison + storyboard frame sequence comparison + interaction checklist verification**. Thresholds, exception registration, and CI gates are in §5 and §6.
6. **Feasibility verified (local probes, 2026-12-19)**:
   - MoonBit `0.1.20261215` native backend uses MSVC `cl.exe` on this machine (VS2022 14.44, `/MT` static CRT);
   - `native-stub` C + `extern "c"` + `FuncRef` closure trampoline callbacks + external static library linking all worked end-to-end;
   - **Real BUI interop**: CMake built `bui_kit.lib` (8.5 MB, ~1.5 minutes)/`bui_gpu.lib`/`bui_core.lib` with MSVC; after MoonBit linked the three libraries statically: `BK_version() == 600`, `BK_node_new/add/free` roundtrip, and `BK_context_new + BK_render → BuiRaster` rendered non-zero pixels headless, with 3/3 tests passing;
   - **Key integration details**: kit must be built with `-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded` (`/MT`) to match MoonBit native's `/MT`, otherwise 60+ unresolved symbols such as `__imp_strtol` appear at link time; wrapper.c must include `kit/include + gpu/include + core/include` and pass `/utf-8`; link commands must include `user32.lib gdi32.lib imm32.lib`.
7. **Recommended route: pure MoonBit mainline** (do not bring the Rust toolchain into the default build); "Rust high-level bridging" serves only as Plan B, enabled when "hard deadlines take priority over toolchain independence", and excluded from default releases (§2.2).

---

## 1. Upstream Analysis

### 1.1 BUI Layering and Size

```
┌──────────────────────────────────────────────────────────────────────┐
│ Bindings  Python(buipy/bui) · Rust(blenderui) · JS/React/Svelte/Vue  │
│          C# · Go · Lua · Ruby · D · Dear ImGui                       │
├──────────────────────────────────────────────────────────────────────┤
│ kit/    C11 runtime: node tree · layout · input · widgets · menus    │
│          anim · screen/areas · image/video/audio · theme · shell     │
│          Windows/X11/Wayland/Cocoa/Android hosts · a11y · filebrowser│
├──────────────────────────────────────────────────────────────────────┤
│ gpu/   software raster (default) + GPU (D3D11/D3D12/OpenGL) · text   │
├──────────────────────────────────────────────────────────────────────┤
│ core/  blenlib (C11): listbase/ghash/mempool/math/strings/rct ...    │
└──────────────────────────────────────────────────────────────────────┘
        ↑ Stable C ABI: api/bui_c_api.h · kit/include/BUI_kit.h · BUI_anim.h · gpu/GPU_raster.h
```

| Directory | Files | Lines | Description |
|---|---:|---:|---|
| `kit/` | 892 | 573,772 | Includes vendored dependencies (FreeType, libjpeg-turbo, libwebp, libtiff, nanosvg, wuffs, etc.) |
| `gpu/` | 325 | 209,417 | Software rasterizer + GPU renderer + text |
| `core/` | 154 | 47,603 | blenlib subset |
| `demos/` | 36 | 24,099 | 27 demos + 9 shared modules (Rust, depending on high-level `blenderui`) |
| `tests/` | 15 | 5,538 | C runtime tests |
| `examples/` | 9 | 1,223 | C / Python / ImGui examples |

**Kit C API size** (`kit/include/BUI_kit.h`, 1,537 lines; symbol counts by prefix):
`BK_window` 29, `BK_node` 24, `BK_video` 23, `BK_tree` 21, `BK_imbuf` 14, `BK_theme` 13, `BK_image` 12, `BK_set` 12, `BK_sound` 10, `BK_textarea` 10, `BK_context` 9, `BK_canvas` 7, `BK_custom` 6, `BK_ramp` 6, `BK_a11y` 5, `BK_area` 5, `BK_tray` 5, `BK_icon` 5, `BK_shell` 4 …, totaling 300+ function/macro symbols; plus `BUI_anim.h` (348 lines) animation API, `GPU_raster.h`, and `BUI_c_api.h` (render sink).

**Optional features table `features.json`**: 24 features (png/gif/bmp/tga/qoi/jpeg/webp/hdr/pnm/tiff/exr/avif/jxl/heic/svg/video/gpu/freetype/anim/shell/filebrowser/imgui/a11y/lua), 3 preset runtimes `base / media / full`. CMake, cargo (`blenderui-sys/build.rs`), and Node builds share the same table. **MoonBit's build script must also read this table** to avoid feature-name drift.

Key points:
- The core C API uses a "string-keyed property" style: `BK_node_new(type)` + `BK_set_num/BK_set_str/BK_set_color` + `BK_geom_set_manager`; there are ~60 node types (frame/button/slider/number/dropdown/checkbox/textarea/tree/canvas/custom/screen/filebrowser ...).
- Callbacks reach the host through `BKHost` (`data` + function pointers: `request / set_cursor / warp / clipboard_get / clipboard_set / schedule / emit`), `BKWindowCallbacks`, and custom node callbacks; `emit(data, node, kind, ref, a, b)` is the unified event entry point.
- `BUI_effect_create` provides `vec4 effect(vec2 p)` GLSL pixel shaders; when there is no GPU or compilation fails, it draws a fallback image and `BK_effect_error` returns the log.
- Comments state explicitly: **API is unstable before 1.0, C functions may be added or removed in any version** (the "C API changes" section of `CHANGELOG.md` records breaking changes) → must pin the commit + perform coverage/drift checks.

### 1.2 Rust Bindings Breakdown

#### 1.2.1 Crate Topology and Size

| Component | Files | Lines | Responsibility |
|---|---:|---:|---|
| `blenderui-sys` | 5 | 1,126 | Raw FFI (`lib.rs` 639, `anim.rs` 228, `shell.rs` 68) + `build.rs` build glue |
| `blenderui-macros` | 4 | 1,724 | `rsx!` / `css!` / `tw!` / `vars!` / `#[derive(Props)]` procedural macros |
| **`blenderui` (src)** | **81** | **43,040** | **High-level framework (main body this project replicates)** |
| `blenderui` (tests) | 77 | 12,530 | Unit/integration/headless/WPT tests (375 `#[test]`s total in crate) |
| `blenderui` (examples) | 34 | 2,994 | Examples (including website screenshots) |
| `blenderui-tailwind` | 2 | 2,009 | Tailwind v4 class-name engine (unused by demos) |
| `blenderui-vlist` / `blenderui-table` | 24 / 24 | 5,465 / 6,493 | Virtual list / data table (mostly unused by demos) |
| `blenderui-imgui` | 5 | 7,911 | Dear ImGui integration |
| `blenderui-paint` | 6 | 470 | Painter (2D drawing helper) |
| `blenderui-web` | 1 | 300 | wasm entry point |
| `blenderui-node` / `jsview` / `qjs` | — | 849 / 1,635 / 829 | JS runtimes and Node bindings (unrelated to this project) |

#### 1.2.2 `blenderui-sys` (FFI Layer) — Direct Reference Model

- All `unsafe extern "C"` map one-to-one to C headers; constants (`BK_EV_*`, `BK_ITEM_*`, `BUI_TARGET_*`, `BK_GEOM_*`…) are copied from C headers into Rust constants; `#[repr(C)]` structs mirror `BKHost / BKCanvasItem / BKMenuSpec / BKImageInfo / BKWindowCallbacks ...`.
- `build.rs` (~200 lines):
  - Uses the `cmake` crate to build the upstream CMake project; `BUI_SOURCE_DIR` can point to a source tree, otherwise uses vendored `csrc/` inside the release package;
  - Reads `features.json` to map cargo features to `-DBUI_IMAGE_* / -DBUI_GPU / ...`;
  - Permanently disables `BUI_BUILD_TESTS / EXAMPLES / PYTHON_BINDINGS / UI / QT_BACKEND`, etc.;
  - Produces static libraries `bui_kit / bui_gpu / bui_core` (`build_target("bui_kit")`), appending system libraries by platform: Windows `user32 gdi32 imm32`, Linux `dl m pthread`, macOS `Cocoa CoreGraphics objc` + optional frameworks.
- **Lesson**: Rust made the "unsafe boundary" a separate crate (`-sys`), with all upper layers depending only on its safe abstractions. MoonBit likewise needs a hard boundary between `sys` and `kit` (§3.4, §7.2).

#### 1.2.3 `blenderui` (High-Level Layer) — Target of Counterpart Replication

| Module | Lines | Responsibility | Needed by demos |
|---|---:|---|---|
| `style.rs` | 4,391 | CSS declaration parsing, units, stylesheets | ✅ (core) |
| `layout.rs` + `layout/` | 3,665 + 465 | Box model + calls to taffy (flex/grid/block/inline/table/calc) | ✅ |
| `paint.rs` | 3,728 | Turns layout+style into kit node/canvas draw commands (backgrounds, rounded corners, shadows, clipping, filters, backdrop-filter…) | ✅ |
| `motion/` | 4,308 | MotionValue, spring, timeline, in-view, gestures | ✅ (5 demos) |
| `tree.rs` + `tree/` | 612 + 2,380 | Element tree, diff/reconciliation, state retention by `id` | ✅ |
| `window.rs` | 3,441 | App/Window/Context/Entity, event loop, headless, simulate_* | ✅ |
| `anim.rs` | 1,919 | Transitions/keyframes/animation clock | ✅ |
| `selector.rs` | 1,949 | Selector matching (incl. `:hover/:active/:first-child/:nth-child/::before/::after`, variables) | ✅ |
| `screen.rs` | 1,249 | Blender screen/areas/regions/editors wrapper | ✅ (8 demos) |
| `effects.rs` | 1,018 | `ShaderEffect` / `RenderTarget` / `GpuTarget` / textures | ✅ (14 demos) |
| `events.rs` | 397 | Event structs (Click/Change/Input/Key/MouseMove/Scroll…) | ✅ |
| `element.rs` / `html.rs` / `styled.rs` | 737 / 347 / 434 | Element builders, 113 HTML tags, chained style methods | ✅ (demos use builders rather than `rsx!`) |
| `hooks.rs` | 629 | useState/useEffect/context etc. (unused by demos) | ❌ |
| `shadcn/` | 1,488 | shadcn-style components (unused by demos) | ❌ |
| `table/` `vlist/` `selection.rs` `transition.rs` `anchor.rs` `calc.rs` `text.rs` `linebreak.rs` `color*.rs` `geometry.rs` `worker`… | Remaining | Tables, virtual lists, line breaking (UAX#14), colors, geometry, anchors (tooltip/popover) | Partially ✅ |
| `css.rs` / `shader.rs` / `config.rs` / `prof.rs` / `shell.rs` / `video.rs` / `sound.rs` / `a11y.rs` / `android.rs` | Remaining | Helpers | Partially ✅ |

Key designs (absorbed directly by the MoonBit high-level layer):
- **App model**: `Application::new().run(|cx| ...)`; `cx.open_window(opts, |w, cx| cx.new(|_| View))`; views implement `Render::render(&mut self, &mut Window, &mut Context<Self>) -> impl IntoElement`; events use `cx.listener(|this, event, window, cx| { …; cx.notify() })`; `cx.notify()` triggers element tree rebuild; elements with `.id(...)` retain state across rebuilds (input content, scroll position, expansion state).
- **Element is a builder chain**: `div().class("glass").child(h3().child("Display")).child(...)`; one render builds a new tree, and the framework diffs it to maintain retained kit nodes and control state.
- **Headless and simulated input are first-class citizens**: `Application::headless()`, `cx.draw(win) -> (w,h,pixels)`, `cx.element_bounds(win, "id")`, `simulate_click / mouse_move / key / key_with / scroll / drag / touch / magnify`; virtual clock `advance_clock`. This is the infrastructure for golden acceptance.
- **`ShaderEffect::new(name, source, n_inputs, n_floats)`**: GLSL source, constructor parameters are the upper limits (8 inputs / 32 floats?), compilation deferred to the first GPU frame, `error()` returns the log, fallback image.
- **Tests**: 77 test files; 375 `#[test]`s; plus `tests/wpt` using real WPT CSS reftests (`tools/wpt_fetch.py` pulls ~15,000 files, QuickJS runs scripted DOM), showing its CSS engine is browser-grade in complexity—we **do not pursue full replication, only the subset needed by demos** (§2, §3.5, §5.3).

### 1.3 Demos Analysis

|  |  |
|---|---|
| Executable demos | **27** (`demos/src/bin/*.rs`, 23,315 lines), independent cargo workspace, depending on `blenderui` (path) + `png` (0.17) |
| Shared modules | **9** (`demos/src/*.rs`, 784 lines): `lib.rs`(224) `story.rs`(102) `control.rs`(113) `menu.rs`(101) `canvas.rs`(83) `pen.rs`(73) `ease.rs`(39) `text.rs`(35) `color.rs`(14) |
| Headless capabilities | `--screenshot out.png` (software-rendered single frame), `-- --storyboard DIR` (22 demos: virtual clock + scripted clicks/keys/typing/hover + frame-by-frame PNG), `-- --frames DIR` (GPU shader stills), `--size WxH` |
| High-level features depended on | Builder element trees; `class`/`id` + `<style>` stylesheets; CSS variables, `calc()`, `@keyframes`, transitions, transforms, `clip-path`, `filter`, `backdrop-filter`, `box-shadow`, gradients; flex/absolute positioning/grid; `:hover/:active/:first-child/:nth-child/::before/::after`; `Fx` (GLSL `vec4 effect(vec2 p)`); `Painter`; `screen/areas/regions`; Blender widgets; `MotionValue`; `GpuTarget`; shell notifications/tray; image/video/sound |
| **Not depended on** | `rsx!`(0), `css!`(0), `tw!`(0), Tailwind, hooks(0), `#[component]`/`#[derive(Props)]`(0), `.style()` inline(0) |

Statistics (36 demo files, 24,099 lines):

| Feature | Occurrences | Files involved |
|---|---:|---:|
| `.class(...)` | 1,319 | 28 |
| `div()` | 1,233 | 26 |
| `cx.listener(...)` | 359 | 29 |
| `html()` + `<head><style>` | 19 | 19 |
| Animations/keyframes/transitions | 435 | 22 |
| `--storyboard` | 116 | 25 (including shared modules; present in 22 bins) |
| `Fx` / `ShaderEffect` | 72 | 14 |
| `effect(vec2 …)` GLSL entry | 19 | 14 |
| `Painter` | 23 | 14 |
| screen/areas | 92 | 8 |
| `backdrop`/`filter` | 45 | 12 |
| `input()/select()/textarea()` | 30 | 9 |
| `vars!` | 5 | 4 |
| `MotionValue`/motion | — | 4 |

Stylesheets: 33 blocks of CSS text, 109 `@keyframes`, 222 property-like tokens extracted (including custom properties and a few false positives), with high frequency: `background(498) color(484) height(479) width(408) font-size(347) display(343) transform(298) border-radius(273) position(272) top/left(235/231) opacity(231) padding(231) align-items(204) gap(198) font-weight(179) box-shadow(163) transition-*(139/138/34) animation(137) cursor(117) margin(101) letter-spacing(91) flex(78) ...`; pseudo-classes `:hover(93) :active(37) :first-child(6) :last-child(2) :nth-child(3) ::before(4) ::after(4)`.

**Conclusion**: what the MoonBit high-level layer needs to cover is the "demo subset of HTML/CSS/layout/painting/events/animation"—roughly 30–40 elements, 100+ CSS properties, flex + absolute positioning + basic grid/tables, animation/Motion, Fx/Painter/screen/areas/widgets. rsx macros, Tailwind, hooks, component macros, and full WPT compliance are **not needed**.

---

## 2. Key Architectural Decisions

| # | Decision | Choice | Rationale / alternatives |
|---|---|---|---|
| D1 | Binding target | **BUI C kit** (`BUI_kit.h` / `BUI_anim.h` / `GPU_raster.h` / `BUI_c_api.h`) | MoonBit native can only use the C ABI; Rust bindings serve only as reference implementation and acceptance oracle |
| D2 | High-level layer | **Native MoonBit implementation (mainline)**; Rust high-level bridging only as Plan B | Does not bring cargo/rustc into user build chains; see §2.2 |
| D3 | Build integration | Script invokes CMake to prebuild static libs (`bui_kit/bui_gpu/bui_core`); `scripts/gen_link_config.py` generates `moon.pkg` link section | MoonBit has no build.rs; link flags are platform-dependent (MSVC `.lib` vs GNU `-L -l`), see §3.6 |
| D4 | FFI form | `src/sys` private `extern "c"` + same-directory `wrapper.c` (native-stub) for ABI normalization; public packages must not contain `extern "c"` | Corresponds to Rust `-sys`; wrapper.c handles ownership, strings, errors, callback trampolines |
| D5 | Callback mechanism | Single C→MoonBit trampoline + `FuncRef` closures (verified) + token registry + `moonbit_incref` root references | Avoids one trampoline per callback kind; prevents GC from collecting stored closures |
| D6 | Platform order | ① Windows x64 (MSVC, verified) ② Linux x64 (CI + ASan) ③ macOS arm64 | Dev machine is Windows; upstream CI focuses mainly on Windows/Linux |
| D7 | UI layer scope | Take "subset needed by demos" as the contract (§3.5), do not chase full WPT; support list documented, unsupported items must error | Replicating Rust's 43k lines + taffy costs several times more and is unrelated to the "migrate demos" goal |
| D8 | Versioning strategy | Binding version follows BUI: `bui 0.6.x` ↔ BUI `0.6.0`; pin commit + `upstream.lock`; CI drift checks | BUI makes no ABI stability promises before 1.0 |
| D9 | License | Repository and distributed artifacts are both **GPL-3.0-or-later**, preserving upstream copyright and NOTICE | Upstream LICENSE is GPLv3 |

### 2.1 Why Not Just "Wrap the C API One by One and Be Done"

Doing only `bui/kit` can cover C kit's capabilities (Blender widget-style apps can be written directly with it, see `examples/kit_hello.c`), but **the demos are all built on the `blenderui` high-level framework**: without `bui/ui`, migrating the demos amounts to rewriting all styling and layout semantics (losing visual/behavioral consistency with the Rust versions and losing the baseline for golden acceptance). Therefore `bui/kit` and `bui/ui` must exist together, with `bui/kit` coming first and independently usable.

### 2.2 Plan B: Rust High-Level Bridging (Enabled Only When Triggered)

- Approach: compile the upstream `blenderui` crate as a `staticlib`, then wrap it in a C ABI facade (`buiui_*`: element construction/properties/child/class/listener token/animation/painter/screen…); the MoonBit side writes only shallow wrappers (keeping `bui/ui`'s public API unchanged, with demo source code unaware of the underlying layer).
- Pros: fastest way to get "pixel-identical full demos"; reuses upstream CSS/taffy/motion in full.
- Cons: user build chain needs Rust + cargo (`blenderui-sys` also runs CMake again); facade API surface is large (event closures, `Window/Context` handles, animation objects, and generic builders all require type erasure); closure and state management across Rust/MoonBit is complex; it is not a true MoonBit binding; binary size and compile time increase.
- Trigger conditions (consider only when at least one holds): (a) a hard delivery deadline exists and explicitly takes priority over toolchain independence; (b) the pure MoonBit UI layer cannot meet pixel acceptance thresholds on some capability and has no short-term fix.
- Discipline: Plan B artifacts must not enter default releases; if enabled, it also serves as the differential oracle for the pure MoonBit implementation; `bui/ui` public API is frozen upfront to keep the underlying layer swappable.

---

## 3. Target Architecture and Repository Layout

### 3.1 Layering

```
┌────────────────────────────────────────────────────────────────────────────────┐
│  demos/  27 packages + support shared pkg (story/canvas/control/pen/…)         │
├────────────────────────────────────────────────────────────────────────────────┤
│  bui/ui         element tree · CSS · selector · cascade · layout · paint · anim│
│  bui/widgets    Blender components (Slider/Dropdown/ColorPicker/TextField…)    │
├────────────────────────────────────────────────────────────────────────────────┤
│  bui/kit        safe typed bindings: Node/Context/Window/Raster/Effect/Anim/…  │
│  bui/sys        private extern "c" + wrapper.c(native-stub) + token dispatcher │
├────────────────────────────────────────────────────────────────────────────────┤
│  third_party/bui (pinned) → CMake → bui_kit / bui_gpu / bui_core static libs   │
│  (default: system/prebuilt libs; profiles: minimal / base / media / full)      │
└────────────────────────────────────────────────────────────────────────────────┘
```

### 3.2 Repository Directories (Planned)

```
<repo-root>/
├── PLAN.md                       # this document
├── README.md
├── LICENSE                       # GPL-3.0-or-later (including upstream notice)
├── moon.mod                      # module manifest (new format, maintained by moon fmt)
├── moon.pkg                      # root package (if any)
├── src/
│   ├── sys/                      # moon.pkg / ffi.mbt / wrapper.c(+wrapper_image.c …) / ffi_test.mbt
│   ├── kit/                      # node.mbt context.mbt window.mbt raster.mbt canvas.mbt effect.mbt
│   │                             # anim.mbt image.mbt video.mbt sound.mbt screen.mbt theme.mbt
│   │                             # tree.mbt textarea.mbt menu.mbt filebrowser.mbt shell.mbt custom.mbt
│   │                             # *_test.mbt / README.mbt.md
│   ├── ui/                       # element/ css/ selector/ style/ layout/ paint/ text/ events/
│   │                             # tree/ anim/ motion/ effects/ screen/ image/ …
│   ├── widgets/                  # components
│   └── demos/
│       ├── support/              # MoonBit version of lib/story/canvas/control/pen/ease/text/color/menu
│       ├── shaders/ glass/ …     # 27 demos, one package each (pkgtype executable + fn main)
├── third_party/bui/              # git submodule or source pinned commit fetched by sync_upstream.py
├── scripts/
│   ├── sync_upstream.py          # fetch/verify pinned commit; --check read-only verification
│   ├── build_kit.py              # CMake configure + build static libs (profile), output to build/kit/<platform>/<profile>/
│   ├── gen_link_config.py        # generate link section of src/sys/moon.pkg by platform/compiler
│   ├── gen_bindings.py           # extract constants/enums/struct offsets & function signature lists from headers (skeletons & docs)
│   ├── check_coverage.py         # C header symbols ↔ wrapper.c exports ↔ ffi.mbt extern coverage
│   ├── check_ffi_policy.py       # allow extern "c" only in src/sys; forbid public packages exposing raw pointers
│   ├── check_api_diff.py         # public API diff check on .mbti produced by moon info
│   ├── run_asan.py               # taken from moonbit-c-binding skill
│   ├── golden.py                 # capture-rust / capture-mbt / compare / report(HTML)
│   └── conformance.py            # differential fixtures: Rust runner and MoonBit runner output JSON+PNG and compare
├── conformance/
│   ├── fixtures/<name>/          # neutral page/style/script cases (shared by both runners)
│   └── wpt-selected.txt          # frozen WPT subset list
├── goldens/                      # reference frames (LFS or artifact storage) + manifest.json (pin, params, sha256, env summary)
├── docs/
│   ├── api-coverage.md           # generated: C API binding status table
│   ├── css-support.md            # list of CSS properties/selectors/elements supported by UI layer
│   ├── demos-parity.md           # 27 demos acceptance matrix and interaction checklist
│   └── upstream-sync.md          # upgrade playbook
└── .github/workflows/ci.yml      # PR fast lane + full lane
```

> Note: current MoonBit (`0.1.20261215`) uses `moon.mod` (a TOML-like new manifest format; the old `moon.mod.json` is migrated by `moon fmt`), with `options(...)` and `pkgtype(kind: "library" | "executable")` in `moon.pkg`; see Appendix C for details.

### 3.3 Package Responsibilities and Public API Sketches

| Package | Responsibility | Key public types (illustrative) |
|---|---|---|
| `bui/sys` | FFI boundary, ABI normalization, token dispatch | All private: `extern "c"` and `wrapper.c`; exposes only the `Dispatcher` registration interface to `kit` (module `priv`/internal package convention, enforced by `check_ffi_policy.py`) |
| `bui/kit` | Safe typed bindings | `Node` `NodeKind` `Context` `Window` `WindowOptions` `Raster` `CanvasItem` `Effect` `Texture` `RenderTarget` `Anim` `ImBuf` `Video` `Sound` `Screen` `Theme` `Tree` `TextArea` `Menu` `FileBrowser` `Shell` `Event` `PropKey` `Error` |
| `bui/ui` | Declarative UI framework (subset needed by demos) | `App` `Window` `Ctx[T]` `View` (or render closure) `Element` `Div`…`Html` `Style` `CssSheet` `Px` `Color` `Event` variants (`ClickEvent` `ChangeEvent` `KeyEvent` `MouseMoveEvent` `ScrollEvent`…) `Bounds` `Painter` `ShaderEffect` `Fx` `Screen` `Areas` `MotionValue` `Timeline` `Spring` |
| `bui/widgets` | Blender components | `Slider` `NumberField` `Dropdown` `ColorPicker` `CheckBox` `TextField` `TextEdit` `Toggle` `Panel` `ProgressBar` `MenuButton` `Radio` `Tabs` … |
| `bui/demos/support` | Demo shared utilities | `run` `run_with` `arg` `size_arg` `now` `advance` `save_png` `gpu_stills` `Fx` `uv_in` `focus_root` `act` `area_id` `Story` `story` `Dial` `draggable` `Pen` `ease` `Text` `menu` |
| `bui/demos/<name>` | 27 demo packages | `fn main` |

Binding layer example (illustrative, not final signatures):

```moonbit
// kit layer: direct, no hidden global state (except BUI's own render thread constraints)
let root : @kit.Node = @kit.Node::new(.frame)
root.set_num("padding", 8.0)
let size = @kit.Node::new(.slider)
size.set_str("label", "Size")
size.set_num("min", 0.0); size.set_num("max", 10.0); size.set_num("value", 2.5)
root.add(size, -1)
size.geom_set_manager(.pack)

let ctx = @kit.Context::new(root)
ctx.set_host(@kit.Host::new()
  ..on_emit(fn(node, kind, a, b) { ... })
  ..on_request(fn() { ... }))
```

UI layer / demo style (illustrative):

```moonbit
// MoonBit style corresponding to demos/src/bin/shaders.rs (illustrative)
struct Shaders {
  plasma : @ui.Fx
  hover : Float
  ...
}

fn Shaders::render(self : Shaders, w : @ui.Window, cx : @ui.Ctx[Shaders]) -> @ui.Element {
  w.request_animation_frame()
  ...
  @ui.html()
    .child(@ui.head().child(@ui.style().child(CSS)))
    .child(@ui.body()
      .child(@ui.div().class("row")
        .child(@ui.div().class("card")
          .on_hover(cx.listener(fn(this, over, _, _) { ... }))
          .child(self.plasma.canvas(fn(_) { [@support.now(), self.hover] }).class("cv"))
          .child(cap("Plasma Button", "hover to speed up")))))
}
```

> Exact syntax will be finalized against the current MoonBit version at implementation time; this only expresses the API shape: **builder + chained `.class()` + `cx.listener` + rebuilding the element tree each frame**, corresponding one-to-one with Rust demos for line-by-line guided migration.

### 3.4 Binding Layer FFI Design

**Type Mapping**

| C | MoonBit | Rules |
|---|---|---|
| `int` / `int32_t` / enums | `Int` | Enums made into `enum`/constants; wrapper validates range |
| `float` / `double` | `Float` / `Double` | No implicit truncation |
| `const char*` parameter (UTF-8) | `String` → `Bytes`(UTF-8) + NUL | MoonBit strings are UTF-16; uniformly use `@utf8.encode` at the `kit` layer and append 0; inputs containing NUL error out immediately |
| `char*` return value (C-allocated) | `String` | Wrapper reads length/copies/`free`s on the C side, returning a MoonBit-owned `String` |
| `BKNode*` `BKContext*` `BKWindow*` `BuiRaster*` `BKImBuf*` … | External object types (`type T` + `moonbit_make_external_object` finalizer) | Explicit per type: GC finalizer release or explicit `close()/free()` (table below) |
| Output parameters `int r[4]`, `float rgba[4]` | Return record (`Rect`, `Color`) | Wrapper allocates on stack, fills, and copies into a MoonBit record |
| Callback `void (*)(void *data, …)` | `FuncRef` trampoline + closure token | §3.4 callback mechanism |
| `void *ref` host object | `Int` token | Storing raw pointers to MoonBit heap objects into `BK_node_set_ref` is forbidden |

**Handle Lifecycle Table**

| C object | Creation | Freeing | MoonBit strategy |
|---|---|---|---|
| `BKNode*` | `BK_node_new` | `BK_node_free` (freeing tree root also frees children) | External object + finalizer; after `Node.remove(child)` the caller decides whether to free (wrapped into an ownership API, documented clearly) |
| `BKContext*` | `BK_context_new` | `BK_context_free` | External object + finalizer; `close()` idempotent |
| `BKWindow*` | `BK_window_new` | `BK_window_free` | External object + finalizer; must be after quit |
| `BuiRaster*` | `BUI_raster_create` | `BUI_raster_free` | External object + finalizer |
| `BKImBuf*` | `BK_imbuf_decode/load/from_rgba` | `BK_imbuf_free` | External object + finalizer |
| `BKAnim*` / `BKVideo*` / `BKSound*` | Corresponding create/open | Corresponding free | External object + finalizer; watch reachability via root references inside callbacks |
| `BK_effect_*` (int id) | `BUI_effect_create` | `BUI_effect_free` | Lightweight id wrapper type + finalizer |
| `BUI_texture_*` / `BUI_target_*` (int id) | create | free | Same as above |
| `BKTray*` / `BKScreen` etc. | — | — | Registered item by item per C headers |

**Callback Mechanism (Verified)**

```c
/* wrapper.c */
typedef void (*bui_trampoline_t)(void *closure, int token, int kind, void *node, void *ref, double a, double b);
static bui_trampoline_t g_trampoline; static void *g_dispatcher;   /* moonbit_incref root reference */
static void on_emit(void *data, BKNode *node, int kind, void *ref, double a, double b) {
  g_trampoline(g_dispatcher, (int)(intptr_t)data, kind, node, ref, a, b);
}
```
```moonbit
// sys/ffi.mbt
extern "c" fn bui_set_dispatcher(
  trampoline : FuncRef[(Int, Int, Int, Int, Double, Double) -> Unit],  // first parameter is the dispatcher closure
  dispatcher : (Int, Int, Int, Int, Double, Double) -> Unit,
) -> Unit = "moonbit_bui_set_dispatcher"
```
- C side stores only one trampoline function pointer and one dispatcher closure (protected from GC by `moonbit_incref`); each callback registration generates an integer `token`, and a MoonBit-side `Map[Int, Handler]` holds the closure; C's `host.data = (void*)(intptr_t)token`.
- The 7 function pointers of `BKHost` + the 5 of `BKWindowCallbacks` + custom node's `event/frame/draw` all go through this single dispatcher, routed by `kind`/callback id respectively.
- Tokens must be unregistered when a node is freed or a context is closed; when `dispatch` cannot find a token, it safely drops and counts it (tests assert 0 "ghost callbacks").
- Callbacks can be reentrant (handler calls `cx.notify()`, mutates the tree, or even frees nodes): the dispatcher must not hold C struct locks; all releases are deferred until after callback return (recorded in a pending-release queue).

**Property API Strategy**: `kit` provides two layers simultaneously—
1. Low level: `set_str(key, value)` / `set_num` / `set_color` / `get_*` (covering all node properties, including future additions);
2. High level: typed builders/accessors per node type (`Slider.set_range(min,max)`, etc.), with parameter validation + docs, implemented on top of the low level.
`gen_bindings.py` extracts property name lists from header comments/examples and generates the property table in `docs/api-coverage.md` for manual completion.

**Error Model**: C `int` return values (`0`/`-1`, `>0` ids) are normalized in wrappers into `Result[T, BuiError]` or `T?`; error messages are read from `BK_theme_error()` / `BK_effect_error()` / `BK_theme_ignored()`, etc.; C never throws exceptions to MoonBit (`longjmp`/`abort` forbidden inside wrappers).

### 3.5 UI Layer (`bui/ui`) Scope Contract

**Elements (by actual demo usage)**: `html head style body div span p h1–h6 a button label input select textarea ul ol li img canvas svg? table thead tbody tr td th details summary hr br strong em b i small pre code` + generic `tag("my-el")`. Demos' `html()` only wraps `<head><style>` and `<body>`.

**CSS Parsing and Matching**:
- Selectors: type, `.class`, `#id`, universal, descendant/child/adjacent combinators, `a, b` lists, `:hover` `:active` `:focus` `:disabled` `:checked` `:first-child` `:last-child` `:nth-child()` `::before` `::after`, attribute selectors (as needed).
- Declarations: units `px % em rem vw vh s ms deg`, colors (`#rgb/#rgba/#rrggbb/#rrggbbaa`, `rgb()/rgba()/hsl?`, `transparent`, named colors), custom properties `--var` and `var()`, `calc()`.
- Cascade: source order/origin weight/specificity/inheritance; inline styles take priority; `@keyframes`, `transition-*`, `animation*`; `@media` (as needed, rarely used by demos).
- Layout: `display: block/inline/inline-block/flex/grid/none/table*`, `position: static/relative/absolute/fixed/sticky(as needed)`, `flex-*`, `grid-template-*`, `gap`, `box-sizing`, `min/max-*`, `overflow(-x/-y)` (clipping + scrolling), `z-index`, `vertical-align`.
- Visual: `background(-color/-image gradients)`, `border*`, `border-radius` (per corner), `box-shadow` (outer/inner shadows, multiple layers), `opacity`, `transform` + `transform-origin`, `clip-path`, `filter`, `backdrop-filter`, `mix-blend-mode`, `outline`, `text-shadow`; `cursor`, `pointer-events`, `user-select`.
- Text: `font-family/weight/style/size`, `line-height`, `letter-spacing`, `text-align`, `text-decoration`, `text-transform`, `white-space`, `text-overflow`, `word-break`, `overflow-wrap`, `text-wrap`, `font-variant-numeric`; inline line breaking, ellipsis; measure with kit's `BUI_text_measure`, preserving emoji/symbol glyphs (demos heavily use ▶ ☀ ♫ ✕ etc.).
- Animation: `@keyframes`, `animation*`, `transition*`, driven by the UI layer timeline and kit/virtual clock; `MotionValue`/spring/timeline cover only the subset used by demos (4 demos).
- Events: `click / dblclick / mouse_down / mouse_move / mouse_enter / mouse_leave / any_mouse_down / hover(bool) / input / change / key_down / key_up / wheel / scroll / hover` (registered one by one per the set actually used by Rust demos).

**Non-goals (explicitly not done)**: `rsx!` macro equivalents, Tailwind, full `@media` rules, full WPT, CSS animation compositing layer, iframe/webview, custom font loading (except what demos need), a11y (off by default in upstream C build), Android/wasm targets.

### 3.6 Build Integration

- `scripts/build_kit.py`: locates CMake, reads `features.json`, maps profiles to CMake options:
  - Common: `-DBUI_BUILD_TESTS=OFF -DBUI_BUILD_EXAMPLES=OFF -DBUI_BUILD_PYTHON_BINDINGS=OFF -DBUI_BUILD_UI=OFF -DBUI_BUILD_QT_BACKEND=OFF -DBUI_A11Y=OFF -DBUI_BUILD_IMGUI=OFF -DCMAKE_BUILD_TYPE=Release`
  - **MSVC must add `-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded`** (`/MT`, consistent with MoonBit native artifacts' `/MT`; otherwise kit objects reference dynamic CRT import symbols such as `__imp_strtol`, failing to link with 60+ symbols);
  - `minimal`: only `svg + freetype + anim` (`base` runtime); `media`/`full` enabled per `features.json` runtimes.
  - Artifacts: `bui_kit` (+ `bui_gpu`, `bui_core`, and cargo is not triggered after `-DBUI_A11Y=OFF`).
- `scripts/gen_link_config.py`: writes out the `link` section of `src/sys/moon.pkg`. Forms verified in probes:
  - wrapper.c compilation: `stub-cc-flags` needs `/utf-8` and three include directories (`kit/include`, `gpu/include`, `core/include`).
  - Windows/MSVC: bare `.lib` paths in `cc-link-flags` (appended after `cl.exe ... /link`, order `bui_kit` → `bui_gpu` → `bui_core`), system libs `user32.lib gdi32.lib imm32.lib` (add ws2_32/ole32 etc. later if needed).
  - Linux/GNU: `-L<dir> -lbui_kit -lbui_gpu -lbui_core -lm -lpthread -ldl` (order: kit first); MSVC side needs no explicit C++ runtime library (already resolved automatically by `libcpmt` under `/MT`, verified passing in probes).
  - macOS: `-lc++ -framework Cocoa -framework CoreGraphics -framework AVFoundation ...`.
  - `moon.pkg` does not support conditional blocks by OS (current toolchain), so the link section is generated by a script with a comment marking "machine-generated, do not edit by hand"; CI checks there is no diff after regeneration.
- Scripts always use Python `subprocess` (to avoid Git Bash's MSYS path conversion mangling `/nologo`, `/m`—actually hit during probes).

---

## 4. Development Roadmap

> Managed by milestones / exit criteria (Exit Gate), not calendar promises. Sizes S/M/L/XL indicate relative effort only.

### P0 Baseline Engineering (S)
- Goal: repository scaffolding, upstream pinning, build and reference data ready.
- Work items:
  1. Pin `third_party/bui` to `67f0d7a` (submodule or `sync_upstream.py` fetch + sha256 verification);
  2. `build_kit.py` produces `bui_kit/bui_gpu/bui_core` (Win x64 feasibility verified);
  3. Minimal spike in `src/sys`: call `BK_version()` + callback trampoline smoke test (equivalent probe already done);
  4. `scripts/golden.py capture-rust`: generate `--screenshot` and `--storyboard` reference frames with upstream demos on this machine, written to `goldens/` (or artifact storage) + manifest;
  5. CI skeleton (PR fast lane / full lane, §6.6).
- Exit: `build_kit.py` succeeds on Win x64 + Linux x64; `moon test --target native` calling `BK_version()` gets 600; Rust reference frames for at least 3 demos committed; golden manifest includes environment summary.

### P1 Binding Layer A: Foundation (M)
- Content: full `bui/sys` (strings, errors, handles, dispatcher, memory); `bui/kit`: version/global/theme, `Node` (type, property set/get, add/remove/move/child/parent/rect/natural/relayout/invalidate), geometry managers (pack/grid/place + geom_set), `Context` (input injection press/release/motion/wheel/key/scroll/button/focus, `BK_render`), `Host`/event dispatch, `Window` (new/show/run/pump/quit/timer/request_frame/callbacks/wm), `Raster` (create/clear/read-write pixels, per-frame rendering).
- Exit: §5.2 K1–K4 and K6–K9 pass on the foundational API set; coverage table ≥ 40%.

### P2 Binding Layer B: Full Coverage (M/L)
- Content: all `CanvasItem` item types (RECT/OVAL/LINE/POLYGON/TEXT/ARC/IMAGE/ROUNDRECT/EFFECT/PASS/SHADOW), `Effect`/`Texture`/`RenderTarget`/`GpuTarget`, `Anim` (all of `BUI_anim.h`: ease/spring/tween/timeline), `ImBuf` (decode/probe/animation frames/pixels), `Video`/`Sound`, `Screen`/`Area` (split/join/dock/swap/close + area events), `Tree`, `TextArea`, `Menu` (`BK_open_menu`/`BK_open_pie`/`BK_MenuSpec`), `FileBrowser`/`BK_file_dialog`, `Ramp`/`Curve`, `Icon`, `Shell` (tray/notify/progress/recent), `Custom` node (event/frame/draw), undo/redo/focus/clipboard, touch/gesture/IME; `a11y` only records "reason not bound".
- Exit: coverage table 100% classified, ≥ 95% of non-excluded items bound; at least 1 test per wrapper export; ASan passes; all §5.2 K gates pass.

### P3 First Vertical Slice (S)
- Content: port `examples/kit_hello.c` with `bui/kit` (frame + slider + button + label, window/callbacks); compare headless render screenshot pixel-identically with C reference (raster output of compiling the same example in C); then make a pure `kit` "controls gallery" (button/slider/number/dropdown/checkbox/radio/textarea/progress/color swatch/ramp/curve/tree/canvas) screenshot golden covering C kit widget drawing.
- Exit: native window interactive; headless screenshot **byte-identical** with C reference (same kit, same theme, CPU raster).

### P4 UI Layer Core (L)
- Content: element tree and builders; `class`/`id`/attributes; CSS parser; selector matching; cascade and computed styles; style → kit painting (backgrounds/borders/rounded corners/text first); layout L1 (block + flex + absolute); event dispatch and `id` state retention; `App/Window/Ctx/notify`; `advance_clock`/virtual clock; render loop (frame requests, dirty regions); **differential fixture harness** (neutral page JSON → Rust runner / MoonBit runner output layout JSON + PNG).
- Exit: §5.3 U1 (basics), U2 (L1 cases 100% ≤0.02px), U4; at least 120 fixtures pass.

### P5 UI Layer Layout and Visual Completion (L/XL)
- Content: layout L2 (inline/inline text wrapping/ellipsis, basic grid, basic table, sticky?); full visual features (transform/transform-origin, clip-path, filter, backdrop-filter, box-shadow multi-layer/inset, gradients, z-index stacking, overflow scrolling integrated with `BK_canvas`/scrollbars); animation (keyframes/transition, easing, spring/timeline/MotionValue); text (weight/letter-spacing/alignment/whitespace/tracking/tabular numerals); scrolling and drag/pointer capture.
- Exit: §5.3 U1–U5 all green; ≥ 300 fixtures; Rust frozen WPT subset (covering only declared CSS subset) passes 100%; performance U6 meets targets.

### P6 Framework Services + Shared Demo Harness (L)
- Content:
  - `Fx`/`ShaderEffect`/`RenderTarget`/`GpuTarget`/`Painter` (`Painter` inside `bui/ui`: rect/line/arc/text/effect/effect_to/images/gradients); `Painter` must cover all methods used by demos in Rust `paint.rs` (list derived back from the 14 demos using it).
  - `Screen`/`Areas`/`Regions`/`Editor` wrappers (8 demos, start with the minimal set needed by `bui_mail`).
  - `bui/widgets`: Blender controls used by demos (`Slider` `NumberField` `Dropdown` `Checkbox` `ColorPicker` `TextEdit` `Toggle` `Radio` `Panel` `Tree` etc.), ensuring state sync with `kit` nodes.
  - Images (`img()`/`BK_imbuf`/`img` node), video/audio (`Video`/`Sound`), shell notifications/tray, `vars!` equivalent (`vars` record/map).
  - `bui/demos/support`: port `lib.rs` (`run`/`run_with`/`arg`/`size_arg`/`now`/`advance`/`save_png`/`gpu_stills`/`Fx`/`uv_in`/`focus_root`/`act`/`area_id`), `story.rs` (`Story.shot/tick/play/bounds/centre/click/hover/key/ctrl/type_text`), `canvas.rs`, `control.rs` (`Dial`/`draggable`), `pen.rs`, `ease.rs`, `text.rs`, `color.rs`, `menu.rs`.
  - CLI contract: `--screenshot`, `--storyboard`, `--frames`, `--size` have byte-for-byte identical semantics with the Rust version.
- Exit: the two demos `shaders` (Wave 0 canary) and `glass` pass all D gates in §5.4; storyboard frame sets have exactly the same names and counts as Rust; Painter/Fx/areas fixtures all green.

### P7 Demos Batch Migration (XL)
- Wave 0 (canary): `shaders`.
- Wave 1 (small/medium; mostly UI + Fx/Painter/animation): `glass` `pipeline` `editor` `gambit` `failed` `velvet` `phantom` `morning` `clock` `headphones`.
- Wave 2 (medium; apps strong in Fx/Motion/desktop feel): `dream` `ascii` `tasks` `hud` `intro` `aero` `amp` `y2k`.
- Wave 3 (Blender suite; screen/areas + full widgets): `bui_timer` `bui_chat` `bui_calendar` `bui_files` `bui_mail` `bui_notes` `bui_writer` `bui_sheet`.
- Workflow per demo: read Rust source and doc header → produce interaction checklist → migrate to `bui/demos/<name>` (depending only on public `bui/*` API) → fix until D1–D9 all green → update `docs/demos-parity.md` (line count comparison, features, acceptance records) → merge.
- Exit: 27/27 pass D1–D9; golden exception list cleared to zero or justified; full storyboards sampled on PR fast lane + run in full on full lane stably.

### P8 Release and Operations (S)
- Docs (README, quick start, kit API docs, CSS support matrix, migration mapping, known limitations), CI matrix, version tag, release artifacts (including prebuilt kit libraries or one-click `build_kit.py`), an optional PR to upstream docs adding to the bindings list, and one upgrade drill of `upstream-sync.md`.
- Exit: on a clean machine following README, `shaders` demo and `moon test` run within 10 minutes; release checklist fully passes.

Dependencies: `P0 → P1 → P2 → P3 → P4 → P5 → P6 → P7 → P8`; P4's fixture harness can run in parallel with P2; P7's Wave 1 can start early once P6 finishes Fx/Painter/basic widgets; docs are produced alongside each phase.

---

## 5. Acceptance Criteria (Measurable)

### 5.1 Overall Definition of Done

- [ ] `moon build --target native --release` succeeds on all `demos/*` in this repository with zero warnings (`moon check --warn-list +73`).
- [ ] `moon test --target native` all green; ASan jobs all green.
- [ ] 27/27 demos pass D1–D9 of §5.4.
- [ ] `docs/api-coverage.md`, `docs/css-support.md`, `docs/demos-parity.md` are script-generated/verified with no unclassified items.
- [ ] Every entry in the golden exception list (if any) has an owner, reason, and expiry, and does not affect overall thresholds.
- [ ] Clean environment reproduces via README (including golden reference generation).

### 5.2 Binding Layer Acceptance (K Gates)

| ID | Criterion | Verification method |
|---|---|---|
| K1 | All four profiles `minimal/base/media/full` build on Win x64 (MSVC, `/MT` runtime matching MoonBit) and Linux x64; `wrapper.c` uses `/utf-8` with zero warnings (MSVC uses `/W3`) | `build_kit.py --profile X` + CI matrix |
| K2 | ABI guards: `BK_version()` returns 600 (matching `BUI_KIT_VERSION` macro); all mirrored structs (`BKHost` `BKWindowCallbacks` `BKCanvasItem` `BKMenuSpec` `BKImageInfo` `BKImageStats` `BKShellCallbacks` `BKA11yNode` …) have `sizeof/offsetof` assertions in wrapper; header sha256 recorded in `upstream.lock` | Compile-time assertions + startup tests + `sync_upstream.py --check` |
| K3 | Coverage: every function/macro in `BUI_kit.h`/`BUI_anim.h`/`GPU_raster.h`/`BUI_c_api.h` is classified in `docs/api-coverage.md` (bound / intentionally unbound+reason / deferred+milestone); unclassified = 0; bound non-excluded items ≥ 95% | `check_coverage.py` (must pass in CI) |
| K4 | At least 1 test per wrapper exported function (normal + at least 1 boundary/error); public API doc coverage ≥ 90%; `README.mbt.md` doctest passes | `moon test` + script stats |
| K5 | Memory safety: full Linux ASan/UBSan pass; process RSS growth < 1% after 10,000 create/free cycles (after warmup); no double free / use-after-free; handle counts return to zero on exit | `run_asan.py`, soak scripts, handle count assertions |
| K6 | Error semantics: invalid arguments (negative sizes, out-of-range enums, overly long/NUL-containing strings, oversized shaders) do not crash and return typed errors; error code/message mapping test coverage | Unit test matrix |
| K7 | Callback safety: closed loop emit→dispatch→state change→redraw tested for all event types (`BK_EV_*` exposed set); no ghost callbacks after node free/context close (count=0); reentrancy inside callbacks (notify/tree mutation/deferred free) tests pass | Dedicated integration tests |
| K8 | Architecture constraints: `extern "c"` appears only in `src/sys/`; no raw `#external` pointers in public package signatures; `check_ffi_policy.py` passes | CI script |
| K9 | Public API stability check: diff of `.mbti` generated by `moon info` against baseline requires explicit annotation (breaking changes require release notes) | `check_api_diff.py` |
| K10 | Zero upstream patches: compiles without modifying `third_party/bui` source; if patches are unavoidable, they must go into `patches/` and be replayed during upgrade drills | `git -C third_party/bui status` + CI |

### 5.3 UI Layer Acceptance (U Gates)

| ID | Criterion | Verification method |
|---|---|---|
| U1 | At least 1 test for every element, CSS property, selector, pseudo-class, and at-rule in the support list; frozen WPT subset (`conformance/wpt-selected.txt`, covering only declared supported CSS) passes 100% | Unit tests + WPT subset runner |
| U2 | Layout geometry: for all element `(x,y,w,h)` output by Rust runner and MoonBit runner on the same fixture, max absolute error ≤ 0.02px; ≥120 fixtures in L1 phase, ≥300 by end of P5, covering every layout mode/property combination | `conformance.py` layout JSON comparison |
| U3 | Visual fixtures: screenshots of the same fixture pass per §5.4 pixel rules with ≥ 99% of cases passing P0/P1; the rest must enter the exception list with root cause located | `conformance.py` pixel comparison + HTML report |
| U4 | Events and state: after executing scripted interaction fixtures (hover/click/input/change/key/wheel/drag), state, layout, and pixels match the Rust runner | Fixture script assertions |
| U5 | Animation determinism: property values/coordinates sampled under virtual clock step sequences match the Rust runner (numeric error ≤ 1e-4, or judged by pixel identity) | Animation fixture sampled JSON comparison |
| U6 | Performance: total fixture suite wall time ≤ 2× the Rust reference version; single demo storyboard likewise ≤ 2× (same machine, same config) | `bench.py` records |
| U7 | Dependency constraint: `bui/ui` and `bui/widgets` do not directly use `extern "c"`, going only through `bui/kit` | `check_ffi_policy.py` |
| U8 | Docs: `docs/css-support.md` matches actual behavior (unsupported features must explicitly error with tests proving it); every public type/function has a doc comment | Generated verification + `moon info` |

### 5.4 Demos Acceptance (D Gates, signed off item by item per demo)

| ID | Criterion | Method |
|---|---|---|
| D1 | `moon build --release` zero warnings; `--screenshot` exit code 0; no panic/abort | CI |
| D2 | Window metadata consistent: title, default size (`--size WxH` takes effect and matches Rust) | Screenshot size/title assertions |
| D3 | Static screenshot: `--screenshot out.png` passes pixel rules against Rust reference frame | `golden.py compare` |
| D4 | Storyboard: `-- --storyboard DIR` exit code 0; output frame filename set identical to Rust; every frame passes pixel rules; virtual clock steps consistent with frame indices | `golden.py storyboard-compare` |
| D5 | Interaction checklist: every keyboard/mouse/drag/input behavior listed in the Rust demo doc header is implemented in MoonBit version and manually/scriptedly verified, checked off in `docs/demos-parity.md` | Checklist verification + storyboard coverage evidence |
| D6 | Shader: GLSL source of `Fx` is **byte-identical** with the Rust version; `--frames DIR` (when GPU available) outputs matching frame count/naming and passes pixel rules; consistent fallback behavior without GPU; `effect.error` is empty (when GPU available) | `golden.py` + `--frames` |
| D7 | Purity: demo packages depend only on `bui/*` and MoonBit core libraries; zero Rust source; Rust/MoonBit line count comparison and used API list recorded | `check_ffi_policy.py` + manual audit |
| D8 | Resources: storyboard runs under ASan with no errors; on exit MoonBit handle count=0, no leftover timers/animations (asserted via support layer counters); no unclosed windows | `run_asan.py` + counters |
| D9 | Performance: storyboard wall-clock time ≤ 2× Rust reference; first frame startup ≤ 2× (record values in parity doc) | `bench.py` |

**Pixel Comparison Rules (common to D3/D4/D6/U3)**

| Grade | Condition | Verdict |
|---|---|---|
| P0 Exact | Pixel buffers byte-identical (or identical PNG-decoded pixels) | Pass (target state) |
| P1 Tolerance | Differing pixel ratio ≤ 0.1%, and per-channel difference of each differing pixel ≤ 8/255, and SSIM ≥ 0.995 | Pass, but frame must be registered in `goldens/exceptions.toml` (owner, reason, linked issue, expiry switch) |
| P2 Fail | Exceeds P1 | Fail |

- Exception list only shrinks, never grows (weekly review); "whole-demo-level" exceptions are not allowed.
- Fixed debugging order: first look at the **layout geometry dump** (U2 metric), then draw commands, and only then pixels, avoiding blind tuning in pixel noise.
- Diff output: `golden.py` generates an HTML report with side-by-side images + magnified diff images + histograms of differing coordinates.

**Overall demos DoD**: 27/27 D1–D9 all green + complete parity docs + CI full lane passes.

### 5.5 Documentation and Release Acceptance

- README quick start: on a clean machine, following the steps (install toolchain → `build_kit.py` → `moon run`) runs `shaders` and a Blender widget example.
- Every public package has a `README.mbt.md` (with executable doctests).
- All four generated/maintained documents in `docs/` present; `upstream.lock` and `goldens/manifest.json` complete.
- Release artifacts carry sha256 and environment matrix; version tag rule `bui-<upstream version>.<binding revision>` (e.g., `bui-0.6.0.1`).

---

## 6. Acceptance Methods and Toolchain

### 6.1 Golden Reference Pipeline

```
[Rust reference side]  pinned third_party/bui + cargo (demos workspace)
   │  cargo run --release --bin <demo> -- --screenshot goldens/<demo>/default.png
   │  cargo run --release --bin <demo> -- --storyboard goldens/<demo>/story
   │  cargo run --release --bin <demo> -- --frames  goldens/<demo>/frames      (GPU, optional)
   ▼
goldens/  manifest.json { bui_commit, demo, args, files[{name, sha256, w, h}], env_digest }
   ▲
[MoonBit implementation side]  moon run src/demos/<demo> --target native --release -- <same args> → actual/
   ▼
scripts/golden.py compare goldens/<demo> actual/<demo> → metrics.json + report.html + exit code
```

- **Determinism controls**:
  - Same pinned commit, same kit build artifacts (same profile), same fonts (embedded Inter / same text engine);
  - Headless mode fixed to CPU software raster (`--screenshot`/`--storyboard` themselves go headless; GPU frames separately via `--frames`);
  - Virtual clock (storyboard advances via `advance_clock`, frame timestamps determined by script);
  - Fixed window size and pixel ratio;
  - Manifest records environment summary (OS version, compiler version, BUI commit, font hash, build profile); after environment changes goldens must be recaptured and reviewed.
- **Special handling for environment-clock-sensitive demos**: `bui_calendar`, `bui_files`, `bui_timer` use `SystemTime::now()` for "today/current time". Goldens for such demos are marked *dynamic golden*: CI captures Rust reference and MoonBit actual output **back-to-back** within the same job (same instant, same date), or adds `--now <unix>` to the MoonBit version and runs both with the same fixed value during golden capture (wrapping fake time via environment on the Rust side is used only when necessary); statically committed goldens for these demos are reference-only and excluded from gates.
- **Golden refresh flow**: workflow triggered manually only (`goldens/refresh` label or `workflow_dispatch`); PRs must attach diff reports and reason explanations (upstream upgrade / intentional behavior change). Everyday PRs must not modify goldens.
- **Scale**: 27 demos × (1 screenshot + several storyboard frames + optional GPU frames); only small-size PNGs committed to repo (LFS) or pulled from object storage by sha256.

### 6.2 Differential Fixture Harness (Core UI Layer Acceptance Tool)

Place neutral page definitions (element tree + CSS text + optional interaction script + expected assertions) in `conformance/fixtures/`, executed by two runners:

- Rust runner: a small crate separate from `bindings/rust` (not entering the upstream repository, placed in `conformance/rust_runner/`), depending on upstream `blenderui`, loading fixtures and outputting `layout.json` (rect of each `#id` + subset of computed styles) and `frame.png`;
- MoonBit runner: program implementing the same protocol via `bui/ui`, outputting JSON/PNG in the same formats;
- `scripts/conformance.py` compares uniformly and produces reports; any U2/U3/U4/U5 failure can be narrowed down to a single fixture for debugging.

Fixture types: layout (box model/flex/grid/absolute/inline), style cascade (specificity/inheritance/variables/calc), painting (rounded corners/shadows/gradients/clipping/transform/filter/backdrop), text (line breaking/ellipsis/letter-spacing/alignment), animation (clock step sampling), events (scripted actions → state + layout + screenshot). WPT subset is reused only for declared CSS features (selecting those passing for corresponding features from upstream `tests/wpt/expectations.txt` and `results.md` and freezing them).

### 6.3 Coverage and Upstream Drift Checks

- `sync_upstream.py --check`: verifies `third_party/bui` HEAD == commit in `upstream.lock`; verifies sha256 of `kit/include/*.h`; CI turns red on failure.
- `check_coverage.py`: parses C header exported symbols → reads `moonbit_*` exported symbols of `wrapper.c` → reads extern names of `src/sys/ffi.mbt` → reconciles against `status` column of `docs/api-coverage.md`; any new unclassified symbol fails immediately.
- `gen_bindings.py --check`: regenerated skeletons/constants/doc tables have no diff with files in the repository, preventing manual-edit drift.
- **Upgrade playbook** (`docs/upstream-sync.md`): ① update pin → ② `build_kit.py` compile (signature changes surface immediately at wrapper.c compile time) → ③ `check_coverage.py` finds added/removed symbols → ④ add/remove bindings + update classifications → ⑤ full tests → ⑥ recapture all goldens and review diffs → ⑦ update version number and CHANGELOG. Run one drill as a pre-release gate.

### 6.4 Memory and Safety Verification

- **ASan/UBSan**: on Linux CI run all native tests and three storyboard demos per `moonbit-c-binding/scripts/run-asan.py`; any report fails.
- **Leaks/handles**: soak script continuously creates/destroys (Node trees, Context, Window(hidden), Raster, Effect, ImBuf, Anim), counting live `moonbit` external objects (wrapper maintains per-type counts), asserting 0 on exit; RSS curve recorded.
- **Callback lifecycle dedicated tests**: `bui/sys` layer tests: register → fire → unregister → fire again (no callback); emit after node free does not callback; free node inside callback (deferred release); repeated close is idempotent.
- **Event fuzz**: inject random keyboard/mouse/scroll sequences into demo storyboards (fixed seed replay), asserting no crash, no leak, no NaN layout; at least 1 fuzz seed per demo in CI fast lane.
- **Overflow/boundary**: check before every `Int → c_int` conversion; size 0/negative, nesting depth limits, overly long strings/shader sources all tested.
- **Struct assertions**: `_Static_assert(sizeof/offsetof)` on `BK_*` structs in wrapper.c (mirroring Rust sys struct comments), failing compilation when upstream changes layout.

### 6.5 Performance Measurement

`scripts/bench.py` runs Rust reference and MoonBit version on the same machine (fixed power mode):
- Startup to first frame time (`--screenshot` process wall clock + in-app first frame time);
- Total wall clock and per-frame average of each demo storyboard;
- Total fixture suite time;
- Binary size, RSS.
Results stored in `bench/history.jsonl` and trended; acceptance thresholds in U6/D9 (≤ 2×). Any item exceeding 2× must provide a performance profiling conclusion (`moon bench` / sampling) and be logged as technical debt.

### 6.6 CI Pipelines

| Lane | Trigger | Content | Duration target |
|---|---|---|---|
| **PR fast lane** | Every PR | `moon fmt --check`; `moon check --target native --warn-list +73`; `moon test --target native` (excluding slow); `check_ffi_policy.py`; `check_coverage.py`; `check_api_diff.py`; build one profile (minimal); ~20 UI fixture smoke tests; golden smoke for 3 demos (incl. `shaders`); Linux ASan (reduced set) | Minutes |
| **Post-merge / nightly full** | main push / schedule | All profiles build; full `moon test`; full ASan; 300+ fixture diff; 27 demos full golden + storyboard; soak/fuzz; bench; Linux + Windows matrix | Tens of minutes |
| **Golden refresh** | Manual | Recapture Rust reference (needs cargo+cmake+MSVC); generate diff report; auto-merge forbidden | Manual |
| **Release** | tag | Clean environment reproduces README; generate artifacts and checksums; reproducibility check (two builds with same inputs have identical goldens) | Manually triggered |

### 6.7 Build/Environment Record (This Probe, 2026-12-19)

- Environment: `moon 0.1.20261215 (721347e)`; `rustc 1.99.1`; CMake 4.3.0; MSVC 14.44.35207 (VS2022 Community); Python 3.13; Git Bash.
- MoonBit syntax/manifest probes: `moon.mod` new format; `moon.pkg`: `pkgtype(kind: "library")` + `options("native-stub": ["wrapper.c"], targets: {"ffi.mbt": ["native"]}, link: {"native": {"stub-cc-flags": ..., "cc-link-flags": ...}})`; `FuncRef` closure trampoline callbacks passed.
- BUI build probes:
  - Configure (~55s): `cmake -S upstream_bui -B <dir> -G "Visual Studio 17 2022" -A x64 -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded -DBUI_BUILD_TESTS=OFF -DBUI_BUILD_EXAMPLES=OFF -DBUI_BUILD_PYTHON_BINDINGS=OFF -DBUI_BUILD_UI=OFF -DBUI_BUILD_QT_BACKEND=OFF -DBUI_A11Y=OFF -DBUI_BUILD_IMGUI=OFF`
  - Build (~1.5 minutes, all default features): `cmake --build <dir> --config Release --target bui_kit` → `bui_kit.lib` (8.5 MB) + `bui_gpu.lib` + `bui_core.lib`.
  - **Pitfall 1**: default VS generator uses `/MD` (dynamic CRT) while MoonBit native uses `/MT`; direct linking reported 62 unresolved `__imp_*` symbols → must rebuild with `-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded`.
  - **Pitfall 2**: wrapper.c needs the three include directories `kit/include`, `gpu/include`, `core/include`, plus `/utf-8` (otherwise C4819 warnings; warnings on Chinese comments under code page 936 are non-fatal).
  - **Pitfall 3**: Git Bash converts `/nologo`, `/m` etc. passed to `cl.exe` as paths (`/m` → `M:/`); scripts must use Python `subprocess` list arguments or `MSYS_NO_PATHCONV=1`.
- Real interop results (3/3 tests passed): `BK_version() == 600`; `BK_node_new("frame") + button + BK_node_add + child_count(1) + BK_node_free`; `BK_context_new + BUI_raster_create(200,80) + BK_render(ctx, r, 200, 80, 1) + BUI_raster_pixels` obtained non-zero pixels then freed, with no crash/no leak reports.
- Probe artifacts are in `_analysis/` (not deliverables): `spike/` (MoonBit project), `kit-build-mt/` (/MT build), analysis scripts such as `survey.py`.

---

## 7. Quality Assurance System

### 7.1 Test Pyramid

| Layer | What is tested | Means | When | Gate |
|---|---|---|---|---|
| L0 Static | Format/type/warnings/policy | `moon fmt` `moon check` `check_ffi_policy` `check_coverage` `check_api_diff` | Every commit | Zero failures |
| L1 Unit | Pure MoonBit logic: validators, CSS parsing/selectors/cascade, layout algorithms, animation curves, color/unit conversions | `moon test` (no I/O) | Every commit | Core module line coverage ≥ 80%, key algorithm branches ≥ 90% |
| L2 Binding integration | Every wrapper function + handle lifecycle + event closed loop + headless rendering | `moon test` (native) | Every commit | Exported function coverage 100% |
| L3 Differential | MoonBit vs Rust/C oracle: fixture layout/pixels/state; demo golden/storyboard | `conformance.py` `golden.py` | PR sampled, full complete | U2–U5, D3/D4 meet targets |
| L4 Safety/robustness | ASan, leaks, callback UAF, fuzz, soak | `run_asan.py`, fuzz/soak scripts | PR subset, full complete | Zero reports |
| L5 Performance | Startup/frame time/memory/binary | `bench.py` | full/release | ≤ 2× reference |
| L6 Manual | Real window interaction and feel (typing, dragging, resizing, scrolling, menus, multi-key combos, visual look) | Manual checklist (once per demo + full run before release) | Milestone/release | Checklist fully checked |

### 7.2 FFI Safety Rules (Mandatory in Review, Violations Rejected)

1. `extern "c"` is allowed only in `src/sys/`; other packages depend only on `bui/kit`'s public API.
2. All C handles are wrapped in external objects + finalizers; finalizers release only C resources, not the MoonBit containers themselves; idempotent explicit `close()/free()` provided.
3. Every extern parameter annotated `#borrow` / `#owned`, consistent with whether C retains the pointer; C never retains pointers to MoonBit `String`/`Bytes`/`FixedArray` beyond the call.
4. Strings passed to C must be UTF-8 + NUL and stay alive during the call; return values are copied by wrapper into MoonBit-owned data, then C memory is freed immediately.
5. Range checks before all `Int → c_int/c_uint` conversions; no silent truncation.
6. Callback closures stored into C must be `moonbit_incref`'d and `moonbit_decref`'d on unregister/release; registries are singletons, tokens are not reused (or generation numbers prevent ABA).
7. Paths from C callbacks into MoonBit must not panic/abort; when token is not found, safely ignore and count/warn.
8. wrapper.c must not call C paths that `longjmp`/`exit`/`abort`; errors use return codes; no internal locks held inside callbacks.
9. Struct mirrors must add `_Static_assert`; enum constants generated/checked from C headers by `gen_bindings.py`, never hand-copied.
10. Every fixed FFI defect must add a regression test before changing code.

### 7.3 Code Review Checklist (PR Template)

- [ ] Public API changes explained in `moon info` diff; naming/docs/error semantics consistent.
- [ ] New C capabilities: `api-coverage.md` classifications, wrapper tests, and goldens if needed updated.
- [ ] Ownership annotations correct; no new unchecked raw pointers/integer truncations.
- [ ] Involves UI behavior: attach fixture or demo golden report; pixel exceptions registered.
- [ ] Involves layout/painting: attach geometry dump comparison first, then pixel comparison.
- [ ] Performance-sensitive paths: attach bench changes (or explain no impact).
- [ ] If upstream pin changed: full flow of `upstream-sync.md` executed.

### 7.4 Upstream Sync and Upgrades

- `upstream.lock`: commit, version number, header sha256, features.json sha256.
- CI checks upstream for new tags/commits daily and opens an issue (reminder only, no auto-upgrade).
- Upgrade drill (done at least once in P8): simulate an upstream 0.x minor version bump, record actual time spent/pitfalls and update playbook.
- Binding's own versioning policy: `MAJOR.MINOR` follows BUI, `PATCH` is binding fixes; breaking changes listed separately in CHANGELOG.

### 7.5 Defect, Exception, and Regression Discipline

- **Defect → regression test**: each FFI/layout/painting/migration defect first lands a minimal failing case (unit test/fixture/storyboard frame); after the fix the case enters the suite.
- **Golden exceptions**: JSON manifest fields `{demo, frame, reason, owner, created, expires, issue}`; expired entries fail automatically; weekly review; "adding an exception" is forbidden as a fix method (requires architecture review).
- **Stability dashboard**: golden pass rate, P0 frame share, exception count, leak count, coverage, bench relative values; snapshot produced by every full CI run.

### 7.6 Risk Register

| # | Risk | Impact | Probability | Mitigation | Trigger signal |
|---|---|---|---|---|---|
| R1 | Frequent BUI pre-1.0 API/ABI changes | High | High | pin commit; `sys` isolation; coverage scripts + compile-time assertions; upgrade playbook | `sync_upstream.py --check` / upstream CHANGELOG |
| R2 | High-level UI layer scope creep (implicitly replicating 43k lines + taffy + WPT) | High | High | Take measured demo features as contract (§3.5); no rsx/Tailwind/hooks; every new feature must have demo/fixture demand | PRs "done for generality" / CSS features without corresponding demo |
| R3 | Pixels cannot align with Rust (layout rounding/text/filter differences) | High | Medium | Geometry dump before pixels; same kit/font/CPU raster; narrow down with fixtures; exception registration; Plan B if necessary | Unexplained >0.1% pixel diff in fixtures |
| R4 | Callback/closure lifecycle and GC root reference defects | High | Medium | token registry + incref/decref rules; dedicated UAF tests; ASan; invalidation-on-unregister assertions | `ghost_callback_count > 0`, ASan, intermittent crashes |
| R5 | MoonBit toolchain evolution (manifest format, syntax, linking) | Medium | Medium | CI pins `moon` version; no experimental features; centralized adaptation in `gen_link_config.py`; record version when creating repo | check fails after upgrading moon |
| R6 | Cross-platform (Linux/macOS) linking and C compiler differences; MSVC CRT mismatch (`/MD` vs `/MT`) | Medium | Medium | Dual-platform CI; link config generator; MSVC enforces `CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded` (verified); Linux with GCC/Clang likewise verified CRT-independent; macOS in phase 2 | Linux CI link failures, unresolved `__imp_*` symbols |
| R7 | Excessive build time/binary size | Medium | Medium | Tiered profiles (minimal/base/media/full); turn off unneeded features and third-party libs; `-ffunction-sections -fdata-sections`/`/Gy /Gw` (already set upstream) + link trimming | CI duration/artifact size over budget |
| R8 | GPL license compliance | Medium | Low | Whole repo GPL-3.0-or-later + NOTICE; releases carry source links and notices; upstream copyright preserved | Release audit |
| R9 | a11y (`BUI_A11Y` requires cargo to build bui-a11y) | Low | Medium | Explicitly deferred, C build defaults to `BUI_A11Y=OFF`; docs state limitation | Separate project initiated when requirement arises |
| R10 | Unstable goldens for time-sensitive demos | Medium | Medium | dynamic golden captured twice in same job or fixed `--now`; manifest flag | Day-to-day golden fluctuations |

### 7.7 Metrics

- Binding coverage (classified/bound percentages); number of tests per exported function;
- Fixture count, U2 max layout error, U3 P0 share, P1 exception count (trending → 0);
- D-gate pass count for the 27 demos; storyboard frame count / pass count;
- ASan report count (target 0); leaked handles (target 0); ghost callbacks (target 0);
- Relative performance (Rust/MoonBit ratio); binary size; build duration;
- Defect escape rate (found by full CI / total).

---

## 8. Work Breakdown and Parallelization Suggestions

| Workstream | Content | Dependencies | Size |
|---|---|---|---|
| S1 Infra/toolchain | upstream pin, `build_kit.py`, `gen_link_config.py`, CI, golden pipeline, conformance framework | — | M |
| S2 Binding layer | `sys` + `kit` (P1/P2/P3) | S1 | L |
| S3 UI core | Elements/CSS/selectors/cascade/layout/painting/text/events/tree (P4) | S2 | XL |
| S4 UI completeness | Layout L2, visuals, animation/Motion, Fx/Painter/screen/widgets (P5/P6) | S3 | XL |
| S5 Demos | support package + 27 demos in three batches (P6/P7) | S2 + S3 (Wave 1 needs Fx/Painter/widgets subset of S4) | XL |
| S6 Docs/release | All docs, release drill (P8) | All | S |

Parallelization suggestions:
- S1 and early S2 (P0/P1) can be done by the same person; for S1's conformance framework, write the Rust runner first during P2 so S3 can consume it as soon as it starts.
- Division within S3: **layout** (pure algorithms, independently testable), **CSS/selectors/cascade** (pure logic), and **painting/text** (depends on kit behavior, aligned on interfaces with S2) can run in parallel as three tracks, unified in acceptance by the fixture protocol.
- S5's Wave 1 starts immediately once S4's Fx/Painter are usable; Wave 3's Blender suite starts after widgets and screen stabilize; each demo should attach an interaction checklist for easier review.
- Update `docs/demos-parity.md` and merge as soon as each demo migration completes; do not accumulate giant branches.

---

## 9. Immediate First Steps (P0 Checklist)

1. Build repository skeleton (§3.2 directories, LICENSE, README placeholder, `upstream.lock`) and commit this plan.
2. Pin `third_party/bui` to `67f0d7ac4efb2657244091be0c267116e8f75b05`; write `scripts/sync_upstream.py` (`--check`).
3. Write `scripts/build_kit.py` + `gen_link_config.py`; get Win x64 builds of `bui_kit/bui_gpu/bui_core` and minimal `src/sys` calls to `BK_version()` working end-to-end.
4. Build upstream `demos` with the Rust toolchain, generate `--screenshot` and `--storyboard` reference frames for `shaders`, `glass`, `pipeline`, and set up `goldens/manifest.json` and a `scripts/golden.py compare` skeleton.
5. Configure PR fast lane CI and hook the commands from steps 3 and 4 into it.

---

## Appendix A: Kit C API Binding Priority

| Group (prefix) | Function count (header symbols) | Phase | Description |
|---|---:|---|---|
| `BK_version*` / global / `BK_theme_*` / `BK_set_*` | 30+ | P1 | Version, theme, scaling, fonts |
| `BK_node_*` / `BK_geom_*` | 30+ | P1 | Node tree, geometry management |
| `BK_context_*` / `BK_press/release/motion/wheel/key/scroll/button/...` / `BK_focus_*` / `BK_undo/redo` | 20+ | P1 | Input injection, focus, undo |
| `BK_window_*` | 29 | P1 | Window lifecycle, message loop, timers, wm |
| `BK_render` / `BUI_raster_*` / `BK_damage*` / `BK_hit_at` | 15+ | P1 | Raster rendering, dirty regions, hit testing |
| `BK_canvas_*` / `BKCanvasItem` / `BUI_texture_*` / `BUI_target_*` / `BK_effect_*` / `BUI_raster_mesh` | 25+ | P2 | canvas display lists, effects, GPU targets, text measurement |
| `BUI_anim_*` (`BUI_anim.h`) | 60+ | P2 | ease/spring/tween/timeline |
| `BK_imbuf_*` / `BK_image_*` / `BK_anim_*` / `BK_video_*` / `BK_sound_*` | 60+ | P2 | Images/animated images/video/sound |
| `BK_area_*` / screen related | 10+ | P2 | Blender screen/areas (depended on by `Screen` wrapper of `bui/ui`) |
| `BK_tree_*` / `BK_textarea_*` / `BK_menu_*` / `BK_open_menu` / `BK_open_pie` / `BK_popup_*` | 40+ | P2 | Trees, multi-line text, menus/popups |
| `BK_file_*` / filebrowser / `BK_icon_*` / `BK_ramp_*` / `BK_curve_*` | 20+ | P2 | File dialogs, icons, color ramps, curves |
| `BK_shell_*` / `BK_tray_*` / `BK_recent_*` / `BK_notify*` | 14+ | P2 | Tray, notifications, progress, recent files |
| `BK_custom_*` | 6 | P2 | Custom nodes (event/frame/draw) |
| `BUI_kit*` / `BUI_gpu_*` / `BUI_a11y_*` / `BUI_ime_*` / touch / gesture | 20+ | P2 (except a11y) | Misc; a11y registered as unbound (needs cargo) |
| `BK_android_*` / wasm / platform-private | — | Unbound | Non-target platforms |

> Exact symbol tables are subject to `gen_bindings.py` output; the table above is for scheduling and division of labor only.

## Appendix B: 27 Demos Migration Checklist

| # | demo | Rust lines | Wave | Key features (from source analysis) | Storyboard |
|---:|---|---:|---:|---|:---:|
| 1 | shaders | 129 | 0 | Fx×3, CSS, hover/mouse/click | — |
| 2 | glass | 86 | 1 | Fx, backdrop-filter, input(range/checkbox), button | — |
| 3 | pipeline | 229 | 1 | Painter (node graph/Bezier/text/progress), time-driven | — |
| 4 | editor | 317 | 1 | Fx, Painter, keyframes/timeline, MotionValue | — |
| 5 | gambit | 567 | 1 | Fx, GPU RenderTarget, half-resolution pass, clicks | ✅ |
| 6 | failed | 416 | 1 | Fx, CSS keyframes, popups, click/keys | ✅ |
| 7 | velvet | 294 | 1 | Fx, menu keyboard navigation, vars! | ✅ |
| 8 | phantom | 333 | 1 | Fx, multi-font text, menus | ✅ |
| 9 | morning | 497 | 1 | Painter, MotionValue/spring, gestures, shadows | ✅ |
| 10 | clock | 637 | 1 | Painter, animations, CSS variables, toggles | ✅ |
| 11 | headphones | 618 | 1 | Painter, draggable knobs/faders, dual themes, animations | ✅ |
| 12 | dream | 751 | 2 | Fx, Motion, backdrop, GPU target, images | ✅ |
| 13 | ascii | 381 | 2 | Fx, Painter glyph field, backdrop | ✅ |
| 14 | tasks | 981 | 2 | Motion, animations, input/keyboard, lists | ✅ |
| 15 | hud | 976 | 2 | Fx, CSS, notifications, tray/taskbar, Painter minimap | ✅ |
| 16 | intro | 737 | 2 | Fx, Motion, scroll inertia, GPU target | ✅ |
| 17 | aero | 829 | 2 | Fx, Painter, backdrop, media controls, shell | ✅ |
| 18 | amp | 823 | 2 | Painter, EQ/spectrum, dragging, animations, docked windows | ✅ |
| 19 | y2k | 706 | 2 | Fx, backdrop, Painter, input | ✅ |
| 20 | bui_timer | 1,326 | 3 | screen/areas×8, wraps widgets, Painter, shell | ✅ |
| 21 | bui_chat | 1,271 | 3 | screen/areas, Painter level meters, widgets | ✅ |
| 22 | bui_calendar | 1,314 | 3 | screen/areas, widgets, dragging, wall-clock time | ✅ |
| 23 | bui_files | 1,805 | 3 | screen/areas, file tree, image thumbnails, widgets | ✅ |
| 24 | bui_mail | 1,463 | 3 | screen/areas, full set of widgets, dragging, undo | ✅ |
| 25 | bui_notes | 1,697 | 3 | screen/areas, tables/kanban, widgets, input | ✅ |
| 26 | bui_writer | 1,958 | 3 | screen/areas, rich text, Painter, widgets | ✅ |
| 27 | bui_sheet | 2,174 | 3 | screen/areas, Painter, formula engine, widgets | ✅ |

> Line counts are Rust source lines; ✅ = has `--storyboard` in source (22 of them). "Key features" were roughly extracted by script; verify item by item against source/doc headers before migration and write into `docs/demos-parity.md`.
> Shared modules of 784 lines → migrate to `bui/demos/support`.

## Appendix C: MoonBit Engineering Conventions Quick Reference (Based on Local 0.1.20261215 Probes)

- Module manifest: `moon.mod` (new format, `name = "..."`, `version`, `source = "src"`, `preferred_target = "native"`, `supported_targets = "native"`); `moon fmt` automatically migrates old `moon.mod.json`.
- Package manifest `moon.pkg`:
  ```moonbit
  pkgtype(kind: "library")   // or "executable" / "foreign_library"

  options(
    "native-stub": [ "wrapper.c" ],
    targets: { "ffi.mbt": [ "native" ] },
    link: { "native": { "cc-link-flags": "foo.lib" } },   // generated by gen_link_config.py
  )
  ```
- The `link` section has no OS-conditional syntax → the generator writes platform-correct flags (MSVC: bare `*.lib` paths; GNU: `-L... -l...`). MSVC form verified on this machine (`moon test` 3/3 passing against real kit):
  ```moonbit
  link: {
    "native": {
      "stub-cc-flags": "/utf-8 /ID:/path/bui/kit/include /ID:/path/bui/gpu/include /ID:/path/bui/core/include",
      "cc-link-flags": "D:/build/kit/Release/bui_kit.lib D:/build/kit/gpu/Release/bui_gpu.lib D:/build/kit/core/Release/bui_core.lib user32.lib gdi32.lib imm32.lib",
    },
  }
  ```
- Building kit with MSVC must use `-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded` to match MoonBit's `/MT` (otherwise `__imp_*` unresolved).
- For `extern "c"` functions with function-typed parameters, use `FuncRef[...]` + non-capturing lambdas as C-side function pointers, passing the closure as the second parameter; C calls `cb(data, ...)`, where the first argument is the MoonBit closure object and the trampoline forwards the call (tested in practice).
- C-side retention of MoonBit closures requires `moonbit_incref`, and `moonbit_decref` on unregister.
- Use `moon check --warn-list +73`, `moon test --target native`, `moon info --target native`, `moon fmt` as routine commands; ASan runner reuses scripts from the `moonbit-c-binding` skill.
- When invoking `cl.exe`/`msbuild` under Git Bash, watch out for argument path conversion (Python `subprocess` list form is the most reliable).

## Appendix D: Terminology

| Term | Meaning |
|---|---|
| kit | BUI's C runtime (node tree/layout/interaction/painting…), `kit/` |
| `blenderui-sys` | Rust raw FFI crate (1:1 C declarations + CMake build glue) |
| `blenderui` | Rust high-level framework crate (HTML/CSS/layout/events/animation…) |
| `Fx` | GPU pixel shader + software fallback wrapper shared by demos (`demos/src/lib.rs`) |
| `Painter` | BUI's 2D drawing canvas interface (provided by `paint.rs` of `blenderui`) |
| storyboard | Headless scripted replay: virtual clock + simulated click/key/hover + frame-by-frame screenshots (`demos/src/story.rs`) |
| golden | Baseline frames and layout data generated by the Rust reference implementation (or a C reference program) |
| P0/P1 pixel grades | Exact match / tolerance match (see §5.4) |
| dynamic golden | Reference frames for demos depending on system wall-clock time, captured live by CI within the same job |
