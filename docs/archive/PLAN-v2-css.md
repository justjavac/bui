# MoonBit Bindings for BUI and High-Level Rabbita Alignment · Complete Plan v2 (Plan A: Pure MoonBit)

- Document version: v2.0 (planning draft), 2026-12-19
- Supersedes: v1 (`docs/archive/PLAN-v1-gpui.md`; gpui-style + Rust bridge approach, deprecated)
- Upstream baseline: `https://github.com/ppmpreetham/BUI` @ `67f0d7ac4efb2657244091be0c267116e8f75b05` (v0.6.0, 2026-12-18), GPL-3.0-or-later
- Constraints locked for this round (confirmed by the user):
  1. **Plan A, pure MoonBit implementation**: the code, build, and CI in this repository use **only MoonBit and C, with no Rust**.
  2. **Bind all C APIs first, packaged as a single package**.
  3. **High-level API aligned with `moonbit-community/rabbita` (0.18.0)**, rather than Rust's gpui API.
  4. **Use MoonBit ecosystem packages for CSS parsing, layout, etc.**
  5. This round produces only the plan; **implementation starts after confirmation**.

---

## 0. Executive Summary

| Item | Decision | Rationale |
|---|---|---|
| Binding target | BUI's **C runtime** (`kit/` + `gpu/` + `core/`) | The only stable interface is the C ABI; no dependency on Rust |
| Binding form | **One package `bui`** (`src/` root package), containing safe wrappers for all C APIs + private `extern "c"` + `wrapper_*.c` | User requested "bind all C APIs first, in one package" |
| Binding scope | **453 function symbols** across 4 public headers (`BUI_kit.h` 309, `BUI_anim.h` 63, `GPU_raster.h` 76, `api/bui_c_api.h` 5) + all public structs/enums/constants; **target 453/453**. The 8 symbols in `platform/a11y/include/bui_a11y.h` are the **sole exclusion** (it is the ABI of the Rust adapter; its header comment states "Only the kit calls it"; the kit's own 5 `BK_a11y_*` functions are still bound) | Script inventory, see §1.1, Appendix A |
| Implementation language | Our code is MoonBit + C only; upstream C/C++ sources are compiled via CMake (a small amount of C++ such as upstream `kit/intern/blender/*.cc` is pre-existing upstream code); **do not build** any upstream Rust components (`blenderui*`, `bui-a11y`, ImGui integration), and store no `.rs`/`Cargo.toml` in the repository | `BUI_A11Y=OFF`, `BUI_BUILD_IMGUI=OFF`; whitelist-trimmed vendor tree; CI guard |
| High-level organization | `bui/ui` (core, ≈`rabbita`) + `bui/ui/html` (`@html`) + `bui/ui/cmd` (`@cmd`) + `bui/ui/sub` (`@sub`) + `bui/ui/common` (reuses `rabbita/common`) + `bui/ui/ext` (native extensions) | §2.2 |
| Whether to depend on the rabbita runtime | **Do not depend on it** (mirror its API). Measured: `rabbita/internal/vdom` cannot be imported (E4192), `Val` is opaque, `App::mount` is JS-only, `App::render` is SSR-only, and event handlers are bound to `@dom`/`&Scheduler`. Reuse only the event data types from `moonbit-community/rabbita/common@0.18.0` (verified usable on native) | §2.2.2 |
| CSS parsing | **`mizchi/css@0.8.3`** (parsing/selectors/cascade/computed styles/animation sampling) | Verified usable on native; §2.3.1, Appendix C |
| Layout | **`mizchi/crater-layout@0.19.3`** (+ `crater-core@0.19.3`; `LayoutNode.style` is `@mizchi/css/style.Style`) | Verified native directly computes `a:(0,0,240,50) b:(240,0,60,30)`; §2.3.2 |
| Text | Width measurement/rendering come from BUI kit (`BUI_text_measure`/`BUI_text_vmetrics`/`BUI_raster_text*`); UAX#14 line breaking uses **`moonbit-community/unicode-segmentation@0.9.0`** (verified usable on native); inline layout is self-developed | crater's built-in text measurement is a monospace estimate (`char_width_ratio=0.5`) and cannot be used for pixel alignment |
| `Val` incremental kernel | **Self-developed** (lazy incremental graph isomorphic to rabbita's); candidate `Yoorkin/duplix@0.2.9` fails to compile under the current toolchain (11 errors), not adopted | §2.3.4, Appendix C |
| Screenshot PNG encoding | `encode_png` from **`mizchi/image@0.5.0`** (verified passing on native) | Appendix C |
| Acceptance oracle | **Zero Rust** in repository and CI: binding layer uses **C oracle programs** (C calls kit directly, outputs pixels/JSON for comparison); demos use **static golden frames collected once externally** (pure PNG data + manifest, no code) + interaction checklists + custom fixtures | §6 |
| Build integration | `scripts/build_kit.py` (CMake, MSVC must use `/MT`) + `gen_link_config.py` writes to the `link` section of `src/moon.pkg` | Verified passing (§6.9) |

**Completed feasibility probes (measured in this round)**

| Probe | Result |
|---|---|
| MoonBit native linking against real `bui_kit.lib`/`bui_gpu.lib`/`bui_core.lib` | ✅ `BK_version()==600`, node round-trip, `BK_context_new + BK_render → BuiRaster` produces non-zero pixels, 3/3 tests pass |
| `FuncRef` closure callback trampoline | ✅ 2/2 pass |
| `mizchi/css@0.8.3` + `mizchi/crater-layout@0.19.3` + `crater-dom@0.19.3` native | ✅ Compiles and runs; direct `LayoutNode` flex layout results are correct |
| `mizchi/image@0.5.0` `encode_png` (RGBA) | ✅ Passes on native |
| `moonbit-community/unicode-segmentation@0.9.0` `line_breaks` | ✅ Passes on native |
| `moonbit-community/rabbita@0.18.0` native | ✅ Compiles and runs (SSR); ❌ `internal/vdom` cannot be imported; `App::mount` is JS-only |
| External reuse of `rabbita/common` (`@common`) | ✅ Passes on native (`Mouse::new`/`client_pos`) |
| `Yoorkin/duplix@0.2.9` native | ❌ Fails to compile with current toolchain (11 errors, in its own source code) |
| BUI CMake build (MSVC, `/MT`, all default features) | ✅ Configure ~55s, build `bui_kit.lib` (8.5 MB) ~1.5 min |

---

## 1. Upstream Analysis

### 1.1 C Runtime and Public C API

```
┌──────────────────────────────────────────────────────────────────────┐
│ Bindings  Python · Rust · JS/React/Svelte/Vue · C# · Go · Lua · Ruby · D │ ← none used
├──────────────────────────────────────────────────────────────────────┤
│ kit/    C11 runtime: node tree/props/geometry · input & interaction   │
│         widgets · menus · anim · screen/areas/regions · media         │
│         theme · shell · filebrowser · a11y · Win32/X11/Wayland/Cocoa  │
├──────────────────────────────────────────────────────────────────────┤
│ gpu/    software raster (default) + GPU(D3D11/D3D12/OpenGL) · text   │
├──────────────────────────────────────────────────────────────────────┤
│ core/   blenlib subset (C11)                                         │
└──────────────────────────────────────────────────────────────────────┘
```

| Directory | Files | Lines | Notes |
|---|---:|---:|---|
| `kit/` | 892 | 573,772 | Includes vendored third-party code (FreeType, libjpeg-turbo, libwebp, libtiff, nanosvg, wuffs…) |
| `gpu/` | 325 | 209,417 | Raster + GPU + text |
| `core/` | 154 | 47,603 | blenlib subset |
| `features.json` | — | — | 24 features; preset runtimes `base` / `media` / `full` |

**Public C API inventory** (input to `scripts/gen_bindings.py`; the script parses symbols after stripping comments):

| Header | Lines | Function symbols | Main contents |
|---|---:|---:|---|
| `kit/include/BUI_kit.h` | 1,537 | **309** | 25 `typedef struct`, 29 `enum`; nodes/properties/geometry, context/input, windows, host, events (26 `BK_EV_*` kinds), canvas, custom, images, video, sound, screen/areas, tree, textarea, menu, filebrowser, shell, a11y |
| `kit/include/BUI_anim.h` | 348 | **63** | `BK_ease_*` 6, `BK_spring_*` 5, `BK_tween`, `BK_motion_*` 27, `BK_timeline_*` 5, `BK_stagger`, `BK_inertia_default`, `BK_anim_*` 17 (tick/clock/reduced motion, etc.) |
| `gpu/include/GPU_raster.h` | 489 | **76** | `BUI_raster_*` 48 (fill_rect/round_rect/circle/ellipse/line/polygon/gradient/box_shadow/shadow/text/text_run/image/effect/effect_to/mesh/triangles/clip/…), `BUI_text_*` 10, `BUI_gpu_*` 8, `BUI_texture_*` 4, `BUI_effect_*` 3, `BUI_target_create`, `BUI_image_forget`, `BUI_pixmap_read` |
| `api/bui_c_api.h` | 33 | **5** | `bui_get_version`, `bui_version_string`, `bui_set_render_sink`, `bui_get_render_sink`, `bui_set_viewport` |
| **Union** | — | **453** | No duplicate symbols across the 4 files |
| `platform/a11y/include/bui_a11y.h` | 58 | 8 | **Excluded**: C ABI of the Rust adapter (`platform/a11y`, AccessKit); comment states "Only the kit calls it" |

`BUI_kit.h` function groups (partial): `BK_window` 29, `BK_node` 24, `BK_video` 23, `BK_tree` 21, `BK_imbuf` 14, `BK_theme` 13, `BK_image` 12, `BK_set_*` 12, `BK_textarea` 10, `BK_sound` 10, `BK_context` 9, `BK_canvas` 7, `BK_ramp` 6, `BK_custom` 6, `BK_a11y` 5, `BK_area` 5, `BK_role/icon/tray/shell/menu/popup/scroll/undo/focus/clipboard/file/…`.

**C mechanisms to master** (both the binding and UI layers depend on these):

- **Properties + geometry management**: `BK_node_new(type)`, `BK_set_num/str/color/strs`, `BK_get_*`, `BK_geom_set_manager(PACK/GRID/PLACE)`, `BK_geom_set`; 60+ node types (`frame button slider number dropdown checkbox radio textarea tree canvas custom screen filebrowser …`).
- **Host callbacks**: `BKHost{data, request, set_cursor, warp, clipboard_get, clipboard_set, schedule, emit}`; `BKWindowCallbacks{on_timer,on_close,on_frame,on_focus,hit_test}`; `emit(data,node,kind,ref,a,b)` carries 20+ `BK_EV_*` kinds (`ref` is a C string, `BKA11yRequest*`, or an arbitrary pointer depending on `kind`).
- **Input injection**: `BK_press/release/motion/cancel/wheel/scroll/scroll_px/key/key_release/button/context_menu/touch/magnify/rotate/ime_event`; `BK_render(ctx, raster, w, h, full)` returns the number of redrawn regions (0 = no change).
- **Canvas display list**: `BKCanvasItem` has 11 `type` kinds: `RECT/OVAL/LINE/POLYGON/TEXT/ARC/IMAGE/ROUNDRECT/EFFECT/PASS/SHADOW`; `BK_canvas_set_item/add_item/put_item/truncate/delete/raise`. Fields include `coords/fill/outline/width/radius/size/start/extent/text/anchor/rgba/iw/ih/text_flags/clip/family/imbuf/src/fit/frame/video/no_hit/effect/effect_inputs/effect_floats/fade/effect_target`. **Ownership differences**: `rgba/floats` are copied; `family`, `imbuf`, `video` are borrowed pointers, and the host objects must be kept alive longer than the item.
- **Custom nodes**: `BKCustomClass{event,frame,draw,free,natural_w,natural_h}` + `BK_custom_set/request_frame/set_cursor/set_touch/has_focus`; `BKCustomEvent` has 12 kinds (press/release/motion/leave/wheel/key/keyup/focus/blur/touch/magnify/rotate). **This is the host landing point for the high-level UI renderer**: full pointer/wheel/keyboard/touch events + custom drawing + frame requests.
- **GPU effects**: `BUI_effect_create(name, source, n_inputs, n_floats)` (GLSL, entry point `vec4 effect(vec2 p)`), `BUI_effect_error/free`; `BUI_texture_*`, `BUI_target_create`, `BUI_raster_effect`/`effect_to`, `BUI_raster_mesh`; `BK_ITEM_EFFECT`/`BK_ITEM_PASS`. Draws a fallback when there is no GPU or compilation fails.
- **Text**: `BUI_text_measure` (width measurement), `BUI_text_vmetrics` (ascent/descent/gap), `BUI_raster_text`/`text_run`, `BUI_text_add_font`/`text_run_mask`; canvas `TEXT` item `text_flags` are only `BOLD|ITALIC|UNDERLINE`.
- **Blender screens**: `screen` node + `BK_area_split/join/dock/swap/close`, `BK_EV_AREA/MOVE/RESIZE`.
- **Version risk**: the C API may add or remove items in any version before 1.0 ("C API changes" in `CHANGELOG.md`); must pin commit, use scripted coverage checks, and add compile-time ABI assertions.

### 1.2 Rust Bindings (analysis subject, excluded from build)

- **Two-layer structure**: `blenderui-sys` (5 files / 1,126 lines: 1:1 `unsafe extern` + `build.rs` invoking CMake to build `bui_kit/bui_gpu/bui_core` and reading `features.json` to map features) + `blenderui` (src: 81 files / 43,040 lines: HTML/CSS/taffy layout/events/animations/`ShaderEffect`/`Painter`/screen/components; tests: 77 files / 12,530 lines; 375 `#[test]` in the crate).
- **Ideas worth borrowing** (do not copy code, do not introduce Rust):
  1. Isolate unsafe boundaries centrally (Rust uses `-sys` crates; we use **private `extern` + `wrapper.c` within a single package**, guarded by CI policy scripts + review);
  2. Read `features.json` to drive CMake feature toggles (same source as `blenderui-sys/build.rs`);
  3. First-class test entry points (headless + simulated input + screenshots);
  4. Use golden frames from upstream C demos for visual regression (demos come with `--screenshot/--storyboard/--frames` conventions).
- **Do not copy**: gpui-style builders (`.div().flex().gap_2()`), hooks/Entity, `rsx!`, Tailwind, Rust golden runner, Rust bridge (v1's Plan B is completely cancelled).

### 1.3 Demos (migration targets)

| Item | Value |
|---|---|
| demo | **27** (`demos/src/bin/*.rs`, 23,315 lines) + 9 shared modules (784 lines) = **24,099 lines** |
| Dependencies | `blenderui` (high-level) + `png`; 22 have `--storyboard`; `--screenshot`/`--frames`/`--size` |
| High-frequency capabilities | `.class()` 1,319 times, `div()` 1,233 times, 33 `<style>` blocks (109 `@keyframes`, 100+ CSS properties), `cx.listener` 359 times, animations in 435 places / 22 files, `Fx` GLSL in 14 files (19 `effect(vec2` entry points), `Painter` in 14 files, screen/areas in 8 files, input/select/textarea in 9 files, `backdrop`/`filter` in 12 files |
| Unused | `rsx!`, `css!`, `tw!`, Tailwind, hooks, component macros, `.style()` inline |

Three categories of demos and their demands on the MoonBit high level:
1. **CSS + motion effects + shaders** (shaders/glass/aero/hud/y2k/ascii/dream/intro/failed/velvet/phantom…): HTML DSL + class styles + animations + `Fx`/`Painter` native extensions;
2. **Motion / gestures / timelines** (morning/tasks/editor/clock/headphones…): animation/spring/timeline and pointer events;
3. **Blender suite** (bui_mail/chat/calendar/files/notes/timer/writer/sheet): real Blender controls (drag numbers, dropdowns, color pickers, text editing, panels, screen splits) — requires **kit native control islands** and `screen/areas` extensions.

---

## 2. Overall Architecture

```
                       ┌──────────────────────────────────────────────┐
  demos (TEA, rabbita style) │ Model / Msg / update / view(Val[Html])    │
                       └───────────────┬──────────────────────────────┘
                                       ▼
  @ui  App/Val/Cmd/Emit/Sub  ──►  VNode tree  ──►  reconcile(diff)
                                       │
             ┌─────────────────────────┴──────────────────────────┐
             ▼                                                    ▼
   @mizchi/css (stylesheets/inline/cascade/computed/anim)   @mizchi/crater-layout (LayoutNode/LayoutTree)
             └─────────────────────────┬──────────────────────────┘
                                       ▼
                         paint (display list → Painter / kit raster)
                                       │
                                       ▼
                     @bui bindings (sole binding package) → C kit (window / events / raster / GPU)
```

Input loop: kit `custom` node event → `@bui` callback (token dispatch) → `@ui` host performs hit testing/event bubbling → invokes handler (returns `Cmd`) → `Emit(Msg)` enqueues → `update` → writes state → `Val` invalidation → schedules flush (next frame/immediate).

### 2.1 Single Binding Package `bui`

- **Package structure**: `src/` is package `justjavac/bui` (root package, alias `@bui`), **all C APIs are in this one package**; do not split into `sys` and `kit` packages at the module level.
- **File organization** (multiple files in the same package, internal organization only):
  - `ffi_*.mbt`: private `extern "c"` declarations (files by domain: core/types/constants/node/context/window/raster/canvas/effect/anim/image/video/sound/screen/tree/textarea/menu/filebrowser/shell/custom/a11y/c_api).
  - `wrapper_*.c` (same directory, all listed in `native-stub`): C wrappers normalizing ABI by domain; directly `#include "BUI_kit.h"`, `"BUI_anim.h"`, `"GPU_raster.h"`, `"bui_c_api.h"`.
  - `*.mbt`: safe public API (`Node`, `Context`, `Window`, `Raster`, `CanvasItem`, `Effect`, `Texture`, `RenderTarget`, `Ease`/`Spring`/`Motion`/`Timeline`, `ImBuf`, `Anim`, `Video`, `Sound`, `Screen`/`Area`, `Tree`, `TextArea`, `Menu`, `FileBrowser`, `Shell`, `Tray`, `A11y`, `GpuSink` …).
  - `*_test.mbt`, `README.mbt.md`.
- **Coverage target**: 453/453 function symbols, all with public MoonBit counterparts (methods or functions); mapping table in `docs/api-coverage.md` (generated by script); all structs have mirrors (`BKHost`, `BKCanvasItem`, `BKMenuSpec`, `BKImageInfo`, `BKImageStats`, `BKRowIcon`, `BKTreeItem`, `BKTextSpan`, `BKCustomClass`, `BKCustomEvent`, `BKA11yNode`, `BKA11yRequest`, `BKWindowCallbacks`, `BKShellCallbacks`, `BKTray*`, `BKEase`, `BKSpring`, `BKInertia`, `BKTrack`, `BKMotionVars`, `BKStagger` …); all enums/constants are generated.
- **API style** (illustrative):

```moonbit
// Low-level 1:1 correspondence (for coverage auditing and troubleshooting)
let root = @bui.node_new("frame")
@bui.set_num(root, "padding", 8.0)
@bui.set_str(btn, "text", "Apply")
// Typed safe wrapper (recommended for daily use)
let btn = @bui.Button::new("Apply")        // based on node_new("button") + set_str
btn.on_click(fn(_) { ... })
let ctx = @bui.Context::new(root)
ctx.set_host(@bui.Host::new(emit=fn(node, kind, a, b) { ... }))
```
> Naming follows the `.mbti` from `moon info` at implementation time; the principle is that every C function can be traced in the docs to a unique MoonBit entry point, and every public MoonBit entry point documents its corresponding C symbol and ownership rules.

- **FFI boundary rules** (details in §7.2):
  1. **Strings**: uniformly UTF-8 + NUL `Bytes` crossing the boundary (MoonBit side appends 0 after `@utf8.encode`; C→MoonBit copies the length inside the wrapper and returns `Bytes`, which MoonBit decodes); inputs containing NUL are rejected at the boundary.
  2. **Handles**: `Node/Context/Window/Raster/ImBuf/Anim/Video/Sound/Tree/Tray/...` are always external objects (`moonbit_make_external_object` + finalizer), and explicit `close()/free()` is idempotent; wrapper types do not expose raw pointers.
  3. **Callbacks**: one global `FuncRef` trampoline + `moonbit_incref` root reference + integer token registry (`Map[Int, Handler]`); `BKHost.data`, user data of `BKWindowCallbacks`, `BKCustomClass.data`, `BK_set_ref_hooks`, etc. all pass tokens; invalidated upon deregistration/free; no reentrant free inside C callbacks — use a unified deferred queue.
  4. **Borrowed pointers** (`BKCanvasItem.family/imbuf/video`, `BK_node_set_imbuf`, `BUI_raster_image`, etc.): MoonBit wrapper types hold references to borrowed objects (recording dependencies), keeping them alive while the C side may still reference them (`moonbit_incref` or an explicit `keep_alive` list).
  5. **Struct mirrors**: `_Static_assert(sizeof/offsetof)` for each mirrored struct in `wrapper_*.c`; enum constants are generated from C headers by `gen_bindings.py`, not hand-copied.
  6. **Errors**: `int` return values are normalized to `Result[T, BuiError]`/`Option[T]` or an error-code enum; textual errors such as `BK_theme_error` and `BK_effect_error` are converted to `String`; wrappers do not `abort/longjmp`.
  7. **Integer widths**: check range before `Int → c_int`; floating-point fields such as coordinates/sizes use `Float/Double` without silent truncation.
- **Build integration**:
  - `third_party/bui/`: whitelist-trimmed upstream snapshot (`core/ types/ gpu/ compat/ ui/[not compiled] kit/ api/` + top-level `CMakeLists.txt`, `features.cmake`, `features.json`, `LICENSE`, `THIRD_PARTY_NOTICES.md`, `CHANGELOG.md`); **does not contain** `bindings/`, `platform/`, `demos/`, `website/`, etc. (upstream `.rs` files do not enter the repository).
  - `scripts/sync_upstream.py`: fetch pinned commit → copy per whitelist → write `upstream.lock` (commit, sha256 of each header); `--check` performs read-only verification.
  - `scripts/build_kit.py --profile base|media|full` (default `full`, corresponding to runtimes in `features.json`): CMake configure + build static libraries; MSVC must use `-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded` (measured `/MD` causes 60+ unresolved `__imp_*`); common options `-DBUI_BUILD_TESTS=OFF -DBUI_BUILD_EXAMPLES=OFF -DBUI_BUILD_PYTHON_BINDINGS=OFF -DBUI_BUILD_UI=OFF -DBUI_BUILD_QT_BACKEND=OFF -DBUI_A11Y=OFF -DBUI_BUILD_IMGUI=OFF`; feature switches read from `features.json`.
  - `scripts/gen_link_config.py`: generates the `link` section of `src/moon.pkg` (measured form: `stub-cc-flags: "/utf-8 /I…/kit/include /I…/gpu/include /I…/core/include"`; `cc-link-flags: "…/bui_kit.lib …/bui_gpu.lib …/bui_core.lib user32.lib gdi32.lib imm32.lib"`; Linux uses `-L -l` + `-lm -lpthread -ldl`). CI verifies regeneration produces no diff.

### 2.2 High-Level API: Aligned with rabbita 0.18.0

#### 2.2.1 Rabbita Public Surface Inventory (alignment target)

| Package | Key public surface | Size |
|---|---|---|
| `rabbita` (core) | `App` (`new`, `mount`, `hydrate`, `render`); `Val[A]` (`constant/map/map2..9/view/view2..9/switch/switch_by/enumerate/enumerate_by/assoc/assoc_by`); `create_pure_state`, `create_state`, `create_state_with_init`, `create_state_with_input`, `create_variable`, `create_resource`, `elmish`; `batch/delay/effect/perform/attempt/none`; `Status[T]`, `Resource[T]`; re-exports `Cmd/Emit/Html/Enumerate` | `pkg.generated.mbti` 115 lines |
| `rabbita/html` | `Html` (`render_to_string/to_virtual_dom/from_vnode/to_children`), `Attrs` (239 methods, including 38 `on_*` events), `Target/Scope/InputType`, `IsChildren` (String/Array[Html]/Map/…); **122 top-level functions = 117 element constructors + `text/fragment/node/memo/memo_by`**; `<style>` is named `style_tag` | mbti 568 lines |
| `rabbita/cmd` | `Cmd`, `Emit[Msg]((Msg) -> Cmd)` + `Emit::map`, `none`, `batch`, `delay`, `effect`, `perform`, `attempt`, `EffectKind(Immediately/AfterRender)`, `custom_cmd`, `Scheduler/Context` trait, `Injector`, `extenum Extension` | — |
| `rabbita/sub` | `Sub`, `none`, `batch`, `every`, `on_animation_frame`, `on_key_down/up`, `on_mouse_move`, `on_resize`, `on_scroll`, `on_visibility_change`, `on_url_changed/request`, `custom_sub`, `Scope`, `RunningSub` | — |
| `rabbita/common` | `Mouse{client_pos, offset_pos, screen_pos}`, `Keyboard{key,code,alt_key,ctrl_key,shift_key,meta_key,is_composing,repeat,location}`, `Scroll{offset_pos,width,height}`, `Viewport{width,height}`, `Pos{x,y}`, `Id/InstId`, `trait Enumerate` | Depends only on core/debug + internal/key |

Conventions: `class? : String` (space-separated class names); `style? : Array[String]` (each item `"prop: value"`, joined by `;`); `on_click? : Cmd` (`emit(msg)` returns `Cmd`); `on_mousedown/on_mouseup? : Emit[Mouse]`, `on_scroll? : Emit[Scroll]`, `on_keydown/on_keyup? : Emit[Keyboard]`, `on_input/on_change? : Emit[String]`, `on_submit? : Cmd`, `on_close? : Emit[String]`, `on_cancel? : Cmd`.

#### 2.2.2 Why We Cannot Directly Depend on the rabbita Runtime (measured)

1. `moonbit-community/rabbita/internal/vdom` is rejected for import by `internal` visibility rules (`E4192`), so we cannot obtain `VNode/Props` types or traverse the `Html` tree;
2. `Val[A]` is an opaque single-field struct (`struct Val[A](@duplix.Node[A])`); external code cannot read its value and can only drive it via `App`/internal `Host`;
3. `App::mount` is marked `#cfg(target="js")`, and non-JS targets only have async SSR `App::render` (outputs an HTML string);
4. `html` event handlers on non-JS targets are `(Unit, &@cmd.Scheduler) -> Unit`, and `Cmd` is a runtime-private enum that external schedulers cannot execute;
5. `@runtime.Host` is an internal package, with no public "custom host" extension point.

**The only thing directly reused is `rabbita/common`** (pure data types; verified that an external module can import it on native and use `Mouse::new/client_pos`), serving as the event type source for `@common` so that `Mouse/Keyboard/Scroll/Viewport/Pos` types are completely identical to rabbita's. Everything else is mirror-implemented.

#### 2.2.3 Package Layout and Symbol Mapping

| rabbita 0.18.0 | Package in this plan (alias) | Mapping approach |
|---|---|---|
| `moonbit-community/rabbita` (`@rabbita`) | `justjavac/bui/ui` (`@ui`) | Same-name types and functions: `App/Val/Status/Resource/new/elmish/create_pure_state/create_state/create_state_with_init/create_state_with_input/create_variable/create_resource/batch/delay/effect/perform/attempt/none` + full `Val::*` set; also re-exports `Cmd/Emit/Html/Enumerate` |
| `rabbita/cmd` (`@cmd`) | `justjavac/bui/ui/cmd` (`@cmd`) | Same names: `Cmd`, `Emit[Msg]` + `Emit::map`, `none/batch/delay/effect/perform/attempt`, `EffectKind`, `immediately/after_render`, `custom_cmd`, `Scheduler/Context` trait, `extenum Extension` (appends native extension ops) |
| `rabbita/sub` (`@sub`) | `justjavac/bui/ui/sub` (`@sub`) | Same names: `Sub`, `none/batch/every/on_animation_frame/on_key_down/on_key_up/on_mouse_move/on_resize/on_scroll/on_visibility_change/custom_sub/Scope/RunningSub`; remove the two URL items; add native subscriptions such as `on_close` |
| `rabbita/common` (`@common`) | Reuse `moonbit-community/rabbita/common@0.18.0`; `bui/ui/common` only re-exports | Types completely identical |
| `rabbita/html` (`@html`) | `justjavac/bui/ui/html` (`@html`) | Same names: `Html`, `Attrs`, `Target/Scope/InputType`, `IsChildren`, `text/fragment/node/memo/memo_by/nothing`, 117 element constructors (same names, same positional parameters, same named parameters), `style_tag`/`script`; **new** native event parameters (see §2.2.5) |
| `rabbita/svg` | Deferred (unused by demos) | Optional `bui/ui/svg` |
| `rabbita/dom`, `js`, `http`, `nav`, `url`, `server`, `dialog`, `clipboard`, `variant`, `websocket` | Not provided | DOM/network/URL not applicable; clipboard/file dialogs belong to `bui/ui/ext` |

**Generation approach**: `@html`'s 117 constructors + `Attrs` are generated by `scripts/gen_html.py` from a declaration table (aligned with rabbita 0.18.0's `html/pkg.generated.mbti`, with NOTICE) into MoonBit source; `--check` verifies in CI that the generated code is drift-free. The handwritten parts are only the `Html`/`Props` data structures, `Attrs::to_props`, and event wrappers.

#### 2.2.4 Semantic Model (aligned with rabbita)

- **`Val[A]`**: lazy incremental graph (self-developed, ~400 lines). Node types: `Input` (writable, with `Eq` cutoff), `Constant`, `Map1..9`, `Switch` (dynamically rewires dependencies), `Enumerate/Assoc` (keyed collection mapping). Propagates downstream only when an input changes and the result is `not_equal` (cutoff); each flush reads the root `Val[Html]` to get a new VNode.
- **State machine**: `create_state(model, update~, subscriptions?~)` returns `(Val[Model], Emit[Msg])`; internally maintains `(model, msg_queue, cmd_queue, current_sub, emit)`; `emit(msg)` = enqueues and returns a `Cmd` (aligned with rabbita: `emit(Msg)` can be used directly as the value for `on_click=`). The `update` of `create_pure_state` does not take `Emit/Cmd`; the `Msg` of `create_variable` is `(Model) -> Model`; `create_state_with_input` accepts `input~ : Val[Input]`; `create_resource` returns `Val[Status[T]]` (`Pending/Loaded/Failed`).
- **Message processing order**: multiple `emit`s within the same event are processed in enqueue order; each message's `update` may produce new `Cmd`s and new `emit`s (recursively enqueued, processed until the queue is empty or a limit guard is reached; hitting the limit is logged as a runtime error and breaks the infinite loop); after a round drains the queue, if `Model` has changed, `Sub` recomputation and one flush are triggered.
- **`Cmd`**: pure data structure (`Batch(Array[Cmd])`, effects, delays, extension ops); `Immediately` executes immediately after the handler returns, `AfterRender` executes after the next frame finishes rendering; `delay(cmd, ms)` is handed to `BKHost.schedule`/window timer; the async bodies of `effect/perform/attempt` are driven on the host runtime via `moonbitlang/async` (sending results back to `Emit` as messages or callbacks).
- **`Sub`**: `subscriptions(model, emit)` recomputes after each update round; runtime compares old and new subscriptions (by op identity + arguments) to add/remove listeners: keyboard/mouse/wheel/zoom come from kit input, `on_animation_frame` comes from frame requests, `every(ms, cmd)` comes from timers.
- **`App`**: `@ui.new(fn() -> Val[Html])`; `@ui.elmish(model~, view~, update~, subscriptions?~)`; `App::run(options? : AppOptions = ...)` opens a BUI window and enters the message loop. `App::mount(String)` (DOM id) and `App::hydrate` are not provided; `App::render_to_string` is an optional test helper (not required in the first phase).

```moonbit
// Runs by only changing the package name from the counter in the rabbita README (target form)
using @ui {type Html, type Val}
using @html {button, div, h1}

priv enum Msg { Inc; Dec }

fn counter() -> Val[Html] {
  let (count, emit) = @ui.create_pure_state(0, update=fn(count, msg) {
    match msg { Inc => count + 1; Dec => count - 1 }
  })
  count.view(count => {
    div([
      h1(count.to_string()),
      button(on_click=emit(Inc), "+"),
      button(on_click=emit(Dec), "-"),
    ])
  })
}

fn main {
  @ui.new(counter).run(title="Counter", width=320, height=180)
}
```

#### 2.2.5 Differences from rabbita (honest list, generated into `docs/rabbita-parity.md`)

| rabbita 0.18.0 | This plan | Reason |
|---|---|---|
| `@rabbita` (package name/alias) | `@ui` (`justjavac/bui/ui`) | Different module name; type/function names unchanged |
| `App::mount(element_id)` | `App::run(options? : AppOptions)` | No DOM; `AppOptions{title,width,height,gpu?,resizable?,theme?,scale?}` |
| `App::hydrate`, `App::render(url~, head~, timeout~)` | Not provided (optional `App::render_to_string`) | No DOM/SSR requirement |
| `@sub.on_url_changed/on_url_request`, hydration ops in `@cmd` | Not provided | No URL/hydration |
| `Attrs::on_*` (38, parameters are `@dom.*Event`) | Do not mirror the DOM versions; replace with our native event parameters/`Attrs::on_*` (`@common` event types) | No JS DOM; native extension events needed |
| Element event parameters: `on_click/on_mousedown/on_mouseup/on_scroll/on_keydown/on_keyup/on_input/on_change/on_submit/on_close/on_cancel` | All retained (same names and types) | Alignment |
| (none) | **Native extension event parameters**: `on_mouse_move? : Emit[Mouse]`, `on_mouse_enter?/on_mouse_leave? : Emit[Mouse]`, `on_hover? : Emit[Bool]`, `on_double_click? : Cmd`, `on_any_mouse_down? : Emit[Mouse]`, `on_wheel? : Emit[Scroll]`, `on_context_menu? : Emit[Mouse]`, `on_focus? : Cmd`, `on_blur? : Cmd`, `on_pointer_down?/on_pointer_up?/on_pointer_move? : Emit[Mouse]`, `on_drag_start?/on_drag_move?/on_drag_end? : Emit[Mouse]`, `on_composition_start/update/end?` (IME) | Demos' hover/mousemove/wheel/drag/IME needs (rabbita covers only click/press-release/key/input/scroll) |
| (none) | **Native extension elements/package `bui/ui/ext`**: `Canvas` (`Painter` custom drawing), `ShaderEffect`/`Fx`, `Screen/Areas`, `bui-widget` native control islands, `Shell` (notifications/tray/progress), `Window` controls, `App::run_headless` (storyboard) | rabbita uses JS `<canvas>`/DOM APIs; desktop needs native counterparts |
| Single window, single UI thread | Same | kit global state constraint; multi-window deferred |

#### 2.2.6 Runtime and BUI Host (`@ui` internals)

- **Startup**: `App::run` → create `@bui.Context` + `@bui.Window` (title/size/`gpu`/theme/scale) → root node is a `custom` node (fills window, `BK_custom_set` registers event/frame/draw) → first flush → `Window::run()` (message loop).
- **flush pipeline**:
  1. Evaluate root `Val[Html]` → new `VNode`;
  2. **reconcile**: compare old and new trees by position + `id` (/ `memo` key), preserving element identity (input focus, scroll position, native control island handles, animation state preserved by identity);
  3. **Styles**: collect `<style>` (`style_tag` text) → `@mizchi/css.parse_stylesheet`; build `@css/selector.Element` for each element (`tag_name/id/classes/attributes/custom_states/parent/prev_sibling/next_sibling/children/sibling_index/sibling_count`; `custom_states` injects `:hover`, `:active`, `:focus`, `:checked`, `:disabled`, etc.) → `cascade_element_with_forced_states`/`cascade_element_indexed` → `compute_style`/`compute_style_with_vars`; inline `style` goes through `compute_inline_*`; result `@css/style.Style` + custom property table cached;
  4. **Layout**: build `@crater_layout/tree.LayoutNode` from the VNode tree (`LayoutNode::new(id, style, children)`; text leaves use `LayoutNode::with_measure(id, style, MeasureFunc)`; replaced elements likewise) → `LayoutTree::new(root, vw, vh)` → `calculate_layout(vw, vh)` (or dirty-node incremental) → write back absolute rectangle for each element (`Layout{x,y,width,height,children,…}`);
  5. **Paint**: generate display list in stacking order, drawn immediately via `BUI_raster_*` in the `draw` callback of `@bui`'s `custom` node (or written to `canvas` display list); with dirty regions (`BK_node_invalidate`) and frame requests (`BK_custom_request_frame`).
- **Events**: `custom` node receives `BK_CUSTOM_PRESS/RELEASE/MOTION/LEAVE/WHEEL/KEY/KEYUP/FOCUS/BLUR/TOUCH/MAGNIFY/ROTATE` → hit testing (layout rectangle + `overflow` clipping + z-index/`pointer-events`) → target element → bubbling path → look up handler by event name → assemble `@common.Mouse/Keyboard/Scroll` etc. → invoke (returns `Cmd`) → enqueue message/Cmd → drain message queue → request next-frame flush if state changed.
- **Hover/focus**: motion updates the `:hover` chain; press/release manages `:active` and click detection (click fires only when press and release are within the same target chain, double-click counting); click/`BK_focus_node` manages `:focus` and keyboard focus; `Tab` order is determined by DOM order + `tabindex`.
- **Text input**: `<input type=text/number/password/search>`/`<textarea>` mapped in the first phase to **kit native control islands** (`text/search/number/textarea` nodes positioned at the element's layout rectangle; get full caret/selection/clipboard/IME/undo/keyboard behavior, appearance approximated per CSS + theme adaptation); `checkbox/radio/range/button` etc. are self-drawn. Whether to build a full custom text editor (for pixel-level HTML appearance) is listed as a P5 decision gate (see risk R11).
- **Animations/clock**: CSS `@keyframes`/`transition` sampled by `@mizchi/css/animation`'s `AnimatableKeyframeEffect::sample`/`EffectTiming`/`@css/computed.effect_timing_from_style` (advanced each frame by element identity); motion types (spring/timeline) can use `@bui`'s `BUI_anim` engine (`BK_anim_tick` driven each frame by host) or extension APIs; headless/storyboard uses a virtual clock (`advance(ms)` advances CSS animations, `BUI_anim` clock, and event scheduling simultaneously).
- **Limitations**: single window, single `App`/process (kit global state, tests serialized with locks); multi-window deferred.

### 2.3 MoonBit Package Selection and Adaptation for CSS, Layout, and Text

#### 2.3.1 CSS: `mizchi/css@0.8.3` (Apache-2.0)

- APIs used (all from its public `.mbti`): `parse_stylesheet`, `parse_inline_style`/`compute_inline_style`, `cascade_element_indexed`/`cascade_element_with_forced_states` (`@selector.Element` + `ForcedPseudoStates`), `compute_style`/`compute_style_with_vars` (`@computed.ComputeContext::new/with_parent/with_parent_and_vars/with_viewport`), `parse_selector_list`, `@values` types (`Dimension/Display/Position/FlexDirection/Alignment/Color/Rect…`), `@animation` (`AnimatableValue`, `AnimatableKeyframeEffect`, `sample`, `interpolate`), `@computed.effect_timing_from_style`, `@cascade.KeyframesRule`/`build_keyframe_track`.
- Selector states: `Element.custom_states` supports `:hover/:active/:focus/...`; parent/child and sibling fields support combinator matching; `sibling_index/sibling_count` support `:first-child/:last-child/:nth-child`.
- Gaps to verify item by item in P0/P2: generated content `::before/::after`, resolution of `calc()` and `var()` in the cascade, `@media` environment, interpolation coverage of multi-step `@keyframes` sampling (color/length/transform). All locked down with fixture tests; unsupported items are written to `docs/css-support.md` and explicitly error.

#### 2.3.2 Layout: `mizchi/crater-layout@0.19.3` (Apache-2.0, Taffy derivative)

- Direct dependencies: `mizchi/crater-core@0.19.3`, `mizchi/css/style.Style`, `mizchi/css/values`, `mizchi/layout@0.2.2`.
- Key facts (read `.mbti`/source in the package and measured):
  - `LayoutNode.style : @mizchi/css/style.Style` — **the exact same type** as the `Style` computed by our CSS, no need to define another style structure. `LayoutNode::new(id, style, children)`, `LayoutNode::with_measure(id, style, measure)`, `LayoutNode::leaf(id, style)`, `LayoutTree::new(root, w, h)`, `LayoutTree::calculate_layout(w, h) -> @crater_core.Layout` (`Layout{id,x,y,width,height,margin,padding,border,overflow_x/y,scroll_width/height,children,text?}`).
  - Submodules cover block / flex / grid / inline / table / float / absolute / dispatch / core_subset / trace, supporting `compute_layout*_with_dispatch`.
  - Built-in text width measurement is monospace character estimation (`flex_text_char_width`, `char_width_ratio = 0.5`, `#text` prefix check) and **cannot** be used for real font pixel alignment → text always goes through `MeasureFunc` (our implementation).
  - `crater-dom/layout/style_bridge.apply_css_values` maps only 12 properties (width/height/display/flex-direction/flex-grow/flex-shrink/flex-wrap/gap/justify-content/align-items/margin/padding) → **do not use it**; write our own `style → LayoutNode` adaptation layer (`LayoutNode` has 40+ setters and `style` can be assigned directly as a whole).
- Measured: `root(display=flex,row,[a(width=100,grow=1,height=50), b(width=60,height=30)])` gives `a:(0,0,240,50) b:(240,0,60,30)` at 300×100 (native).
- Alternatives: `Milky2018/moon_taffy@0.5.3` (moonbit-community, direct port of Taffy 0.5.x; can be partially swapped in/compared if crater-layout falls short on certain demo layouts). Rejected: `NoahLiu/yoga-mbt` (0.1.2, 223 downloads, early-stage), `Milky2018/chicle` (YAML/JSON document model, not direct pass-through of CSS styles).
- To verify in P0/P2: which fields in `Style` are actually read by crater (coverage of `position/inset/z-index/aspect-ratio/grid-template-*/order/…`) → assert item by item in `conformance/fixtures/layout/*`; whether in-place modification of `LayoutNode.style` by `crater-layout` triggers dirty marking (incremental tree).

#### 2.3.3 Text: Width Measurement, Line Breaking, Inline Layout

- **Width measurement/metrics**: BUI kit's `BUI_text_measure(text, family, size, flags)` and `BUI_text_vmetrics(family, flags, …)` (drawn by the same engine, ensuring measurement and drawing match); font/weight capabilities are limited by kit (see §2.4.3).
- **Line breaking**: `line_breaks` from `moonbit-community/unicode-segmentation@0.9.0` (UAX#14, Unicode 18); combined with `word-break`/`overflow-wrap`/`white-space` rules to generate break opportunities.
- **Inline layout (self-developed, `bui/ui/layout/text`)**: greedily break lines for each text node at the available width (including `text-align`, `line-height`, `letter-spacing`, `text-overflow: ellipsis`, `white-space: nowrap/pre`, `text-transform`), producing `InlineLine{text, x, y, width, height, spans}`; cache keyed by `(text, font, size, flags, letter-spacing, max_width)`.
- **Interface with crater**: text leaf `LayoutNode::with_measure(id, style, MeasureFunc{ func: fn(max_w, max_h) -> IntrinsicSize{min_width,max_width,min_height,max_height} })`: `max_width` uses single-line no-wrap width, `min_width` uses longest unbreakable fragment; multi-line height is line count × line height; inline layout is laid out once more after the final layout width is obtained (two phases), for painting and hit testing.
- Do not depend on `mizchi/font` or `moon_cosmic` (unless font/kerning precision later proves insufficient, then re-evaluate).

#### 2.3.4 Incremental Value Kernel

- Do not adopt `Yoorkin/duplix@0.2.9` (fails to compile under current toolchain, 11 errors, in its own source code); self-develop `bui/ui/val` (isomorphic to rabbita's `Val` API, internally using versioned dependency tables + lazy evaluation + `Eq` cutoff + `switch` dynamic rewiring). Scale is manageable (~400 lines), and it avoids third-party semantic differences.

### 2.4 Paint Layer (DOM → Pixels on BUI kit)

#### 2.4.1 Host Node

Each window has one `custom` node: `event` (three pointer buttons/wheel/keyboard/focus/touch/pinch-rotate), `frame` (`BK_custom_request_frame`), `draw(raster, rect)`. Inside `draw`, use `BUI_raster_*` immediate-mode drawing (`set_clip`/`begin_frame`/`fill_rect`/`round_rect`/`circle`/`ellipse`/`line`/`polygon`/`gradient`/`box_shadow`/`text`/`text_run`/`image`/`effect`/`effect_to`/`mesh`/`triangles`/`end_frame`); when GPU is needed, turn on the window `gpu` option (`BK_window_set_gpu` / `BUI_gpu_set_default`); automatically falls back to software raster when there is no GPU.

#### 2.4.2 Paint Order

Stacking contexts (`z-index`/`position`/`opacity<1`/`transform`/`filter`) → backgrounds (color/image/gradient) → borders (`border-*` four-side width/color/style) → rounded-corner clipping (`BUI_raster_round_rect`/`set_clip`/polygons) → `box-shadow` (`BUI_raster_box_shadow`/`SHADOW`) → text runs → images/video → child elements → scrollbars/native control island placeholders.

#### 2.4.3 Known Capability Gaps and Countermeasures (spike item by item in P0, implement in P4/P5)

| CSS capability | kit status quo | Countermeasure |
|---|---|---|
| `transform` (translate/rotate/scale/skew/matrix) | Raster API has no matrix transform parameter | Build our own **layers**: draw subtree into `BUI_texture_*` / `BUI_target_*` or temporary `BuiRaster`, then texture-transform with `BUI_raster_mesh`/`triangles`; pre-transforming text/shape coordinates directly also works for simple cases |
| Group `opacity` (subtree) | Single-primitive alpha exists; group opacity does not | Same layer approach above + shader/compositing (`BUI_raster_effect` or `BUI_texture` + vertex color alpha) |
| `filter` / `backdrop-filter: blur() saturate()` | No ready-made filter | GPU layer + `BUI_effect_create` pixel shader (samples background texture); degrade to box/Gaussian blur under software raster (demos' golden uses CPU path, needs deterministic implementation) |
| Per-corner `border-radius` | `ROUNDRECT` has only a single radius | Custom polygon/arc path composition; or degrade to uniform radius and record the difference |
| `letter-spacing`, font-weight 300–700, `text-shadow`, `font-variant-numeric` | `TEXT` item `text_flags` only BOLD/ITALIC/UNDERLINE; `BUI_text_add_font` available to register fonts | Draw glyph by glyph to implement letter-spacing; map weights by registered font family name (`BUI_text_add_font(family, flags, …)`, resources shipped with repo / system font negotiation); `text-shadow` = offset redraw/`SHADOW` |
| `clip-path`, `mix-blend-mode`, `overflow` rounded clipping | No direct item | Polygon/layer mask + shader blending; unsupported items go into `docs/css-support.md` with an explicit warning |
| Gradients, shadows, images, rounded rectangles | ✅ (`gradient`, `box_shadow`, `image`, `round_rect`, `shadow`) | Use directly |

> This table is the **core risk** and also the main workload of `P5`. In demos, `transform`(298), `border-radius`(273), `box-shadow`(163), `letter-spacing`(91), `filter`(12), `backdrop-filter`(7), `clip-path`(18) appear frequently and cannot be avoided.

### 2.5 Demos Organization (rabbita-style rewrite)

- `src/demos/support`: TEA demo shared facilities — `run_app` (accepts `--screenshot/--storyboard/--frames/--size`), `Story` (`shot/tick/play/bounds/centre/click/hover/key/ctrl/type_text`), virtual clock, PNG saving (`@mizchi/image`), `Fx` (`ShaderEffect` + fallback image), `uv_in`; entry scripts drive our runtime via a unified `Script` (synthesized events enter the `custom` node, same path as real input).
- Each demo is one package `src/demos/<name>`: `Model/Msg/update/view` + `Sub`; CSS constants; `Painter`/`Fx` extensions; `fn main` parses CLI then calls support.
- In waves (same 4 waves as v1, ordered by increasing dependencies): Wave 0 `shaders` canary; Wave 1 `glass pipeline editor gambit failed velvet phantom morning clock headphones`; Wave 2 `dream ascii tasks hud intro aero amp y2k`; Wave 3 `bui_timer bui_chat bui_calendar bui_files bui_mail bui_notes bui_writer bui_sheet`.

---

## 3. Repository Layout (planned)

```
<repo-root>/
├── PLAN.md                          # this file
├── README.md
├── LICENSE                          # GPL-3.0-or-later (upstream notice + third-party NOTICE)
├── moon.mod                         # name = "justjavac/bui" (new format); dependencies below
├── src/
│   ├── moon.pkg                     # binding package @bui: pkgtype library; native-stub: wrapper_*.c; link section generated by script
│   ├── ffi_*.mbt  types.mbt  constants.mbt  core.mbt  node.mbt  context.mbt  window.mbt  raster.mbt
│   ├── canvas.mbt effect.mbt anim.mbt image.mbt video.mbt sound.mbt screen.mbt theme.mbt tree.mbt
│   ├── textarea.mbt menu.mbt filebrowser.mbt shell.mbt custom.mbt a11y.mbt c_api.mbt
│   ├── wrapper_core.c wrapper_raster.c wrapper_canvas.c wrapper_anim.c wrapper_media.c wrapper_misc.c
│   ├── *_test.mbt  README.mbt.md
│   ├── ui/                          # @ui (bui/ui): App/Val/Emit/state machine/runtime/scheduler/host/paint/layout/style
│   │   ├── moon.pkg
│   │   ├── html/                    # @html (bui/ui/html): 117 constructors + Attrs (generated) + VNode/event wrappers
│   │   ├── cmd/                     # @cmd
│   │   ├── sub/                     # @sub
│   │   ├── common/                  # optional re-export; actually depends on moonbit-community/rabbita/common
│   │   └── ext/                     # native extensions: Canvas/Painter, ShaderEffect/Fx, Screen/Areas, widgets, Shell, run_headless
│   └── demos/
│       ├── support/                 # storyboard/CLI/Fx/PNG/virtual clock
│       └── <27 demo packages>       # each pkgtype executable + fn main
├── third_party/bui/                 # whitelist-trimmed upstream C source at pinned commit (zero .rs)
├── scripts/
│   ├── sync_upstream.py  build_kit.py  gen_link_config.py
│   ├── gen_bindings.py  gen_html.py  check_coverage.py  check_ffi_policy.py
│   ├── check_no_rust.py  check_api_diff.py  check_rabbita_parity.py
│   ├── run_asan.py  golden.py  storyboard.py  bench.py
├── oracle/                          # C oracle programs (pure C, compiled separately with CMake/cl, not in MoonBit build)
├── conformance/
│   ├── fixtures/<name>/             # page (Html/MoonBit construction or equivalent description), expected/layout.json, expected/frame.png
├── goldens/                         # static reference frames (collected once externally) + manifest.json
├── docs/
│   ├── api-coverage.md  css-support.md  rabbita-parity.md  demos-parity.md  upstream-sync.md  build.md
└── .github/workflows/ci.yml
```

`moon.mod` external dependencies (all MoonBit packages, versions pinned):
`mizchi/css@0.8.3`, `mizchi/crater-layout@0.19.3`, `mizchi/crater-core@0.19.3`, `moonbit-community/unicode-segmentation@0.9.0`, `moonbit-community/rabbita@0.18.0` (`common` only), `mizchi/image@0.5.0` (screenshot PNG), plus `moonbitlang/async` (async effects for `Cmd`; reuse the same version if already pulled in by the `rabbita` dependency).

---

## 4. Development Roadmap

> Principle: **complete and accept the binding package first (P1+P2) before touching the high level**; each stage has exit criteria; size S/M/L/XL only indicates relative effort.

### P0 Infrastructure and Selection Validation (M)
- Work items:
  1. Repository skeleton; `sync_upstream.py` whitelist pull of pinned commit (verify no `.rs`); `check_no_rust.py`; `upstream.lock`.
  2. `build_kit.py` + `gen_link_config.py` (Win x64 MSVC `/MT`; 3 profiles: base/media/full); CI skeleton (fast PR lane + full lane).
  3. Ecosystem/technical spike list (each item must leave a test or documented conclusion):
     - `mizchi/css`: end-to-end `parse_stylesheet` → `cascade_element_with_forced_states` → `compute_style_with_vars` (including `:hover`/`var()`/`calc()`/`@keyframes`);
     - `crater-layout`: field coverage matrix for `LayoutNode` (block/flex/grid/absolute/table/inline) → `calculate_layout`; `MeasureFunc` callback measured in practice;
     - BUI text metrics: results of `BUI_text_measure`/`vmetrics` on ASCII/CJK/Emoji/`▶ ☀ ♫` and single-line widths;
     - BUI raster: `BUI_raster_*` immediate drawing + `BUI_effect_create`/`BUI_raster_effect_to`/`BUI_texture_*` layer compositing (feasibility prototype for transform/opacity/backdrop);
     - External objects + finalizers (`moonbit_make_external_object`) measured under the current toolchain;
     - `@html` generator prototype (generate 117 constructors from signature table and pass `moon check`);
     - Rehearse the golden collection process (external environment, see §6.2) and commit static reference frames for 2 demos.
- Exit: `build_kit.py` succeeds on Win x64; probe cases in `moon test` pass; `gen_bindings.py` produces `bindings.json` with 453 symbols; P0 conclusions written back to Appendix C/§2.4 of this document.

### P1 Binding Package A: Core and Mechanisms (M)
- Content: `types/constants`; external objects and finalizers; UTF-8 string boundary; error model; callback trampoline + token registry; `core`/`theme`, `Node` (properties/geometry/tree/rect/natural/invalidate/relayout), `Context` (input injection, `BK_render`, focus/undo/redo/clipboard), `Host` (7 callbacks), event dispatch (`ref` decoding for all `BK_EV_*` kinds), `Window` (lifecycle/callbacks/timers/frame requests/wm/message loop), `Raster` (create/clear/pixels/full `BUI_raster_*` immediate drawing), `text` measurement.
- Exit: at least 1 test per function above; `moon test --target native` all green; Callback UAF tests pass; handle count returns to zero; coverage table ≥ 50%.

### P2 Binding Package B: Full 453/453 (L)
- Content: `canvas` (11 item kinds + borrowed lifetimes), `effect/texture/target/mesh`, `anim` (63 functions from `BUI_anim.h`: ease/spring/tween/motion/timeline/stagger/inertia/clock/tick), `image` (`BK_image_*`/`BK_imbuf_*`/`BK_anim_*`), `video`, `sound`, `screen` (`BK_area_*` etc.), `tree`, `textarea`, `menu`/`popup`/`pie`, `filebrowser`, `ramp`/`curve`, `icon`, `shell`/`tray`/`recent`, `custom` (`BKCustomClass`), `c_api` (`bui_set_render_sink` etc.), kit `BK_a11y_*` (tested per `BK_a11y_supported()==0` semantics when no adapter is present).
- Exit: **453/453 bound** and every row in `docs/api-coverage.md` says "bound + test name"; doc comment on every public API; ASan/UBSan pass; leak-free soak; `README.mbt.md` doctests pass; **K gates all green**.

### P3 High-Level Core (rabbita alignment, L)
- Content: `@ui` (`Val` incremental graph, `create_*`/`elmish`/`App`, `Status/Resource`); `@cmd` (`Cmd`/`Emit`/scheduler/async/Delay/extension ops); `@sub`; `@html` (generate 117 constructors + `Attrs` + VNode + event wrappers, including native extension events); `@ui` host runtime (`App::run`, window, custom node, message loop, flush, hit testing/event dispatch, focus/hover); basic styles (inline/class/`<style>` via `mizchi/css`) + basic layout (crater-layout) + basic paint (background/text/borders); `run_headless` prototype.
- Exit: Rabbit counter example runs by only changing package names and takes a screenshot; initial `docs/rabbita-parity.md` (100% symbol-level coverage, complete difference table); `Val`/state machine/scheduling semantics tests pass (R gate).

### P4 Full Integration of CSS + Layout + Text (XL)
- Content: full `@mizchi/css` pipeline (selectors/cascade/specificity/inheritance/variables/`calc()`/media environment/inline/keyframe sampling); complete `style → LayoutNode` mapping layer (40+ properties); layout fixture suite (block/flex/grid/absolute/inline/table/float); text layout (measurement cache, UAX#14 line breaking, multiline/alignment/ellipsis/whitespace/`letter-spacing`); reconcile/state preservation/keyed diff.
- Exit: U1–U4 (layout geometry fixtures all green, `docs/css-support.md` consistent with implementation, text fixtures all green).

### P5 Painting and Compositing (XL)
- Content: layer/compositing subsystem from §2.4.3 (transform, group opacity, filter, backdrop-filter, clip-path, per-corner border-radius), gradients/shadows/images/video, scroll containers and scrollbars, z-index/stacking contexts, CSS animations and transitions (`@mizchi/css/animation`), `Canvas`/`Painter`/`ShaderEffect`/`Fx`/`RenderTarget`/`GpuTarget` from `@ext`, native control islands (`bui-widget`: `slider/number/dropdown/checkbox/radio/swatch(texture/color picker)/text/search/textarea/tree/list/tabs/panel`) and form controls, `Screen/Areas/Regions`, `Shell`, clipboard/dialogs, IME.
- Exit: U5–U8; demo `shaders` (Wave 0) passes D1–D9.

### P6 Shared support + Wave 1 (L)
- Content: `demos/support` (storyboard/CLI/virtual clock/PNG/Fx); ten Wave 1 demos (`glass pipeline editor gambit failed velvet phantom morning clock headphones`).
- Exit: D gates pass for 11 demos total across Wave 0 + Wave 1; storyboard frame sets have identical names and counts to external goldens.

### P7 Wave 2 + Wave 3 (XL)
- Content: eight Wave 2 demos (`dream ascii tasks hud intro aero amp y2k`); eight Wave 3 Blender suite apps (`bui_timer bui_chat bui_calendar bui_files bui_mail bui_notes bui_writer bui_sheet`).
- Exit: 27/27 pass D gates; `docs/demos-parity.md` complete.

### P8 Release and Maintenance (S)
- Documentation, CI matrix (Win x64 required, Linux x64 required, macOS later), versioning policy (`bui-0.6.0.N`), upgrade rehearsal, optional contribution of binding list to upstream docs.

Dependencies: `P0 → P1 → P2 → P3 → P4 → P5 → P6 → P7 → P8`; the `@html` generator from P3 and fixtures from P4 can be researched in advance during P1/P2 (no production code written).

---

## 5. Acceptance Criteria (measurable)

### 5.1 Overall Definition of Done

- [ ] Zero Rust in repository: `check_no_rust.py` passes (no `.rs`/`Cargo.toml`/`cargo`/`rustc` invocations; `third_party/bui` whitelist snapshot has no Rust files).
- [ ] `bui` binding package: 453/453 symbols bound and mapped; `moon test --target native` all green; ASan all green.
- [ ] High-level `@ui/@html/@cmd/@sub` symbol-level alignment report with rabbita 0.18.0 at 100% (every row in the difference table has a rationale); example code (works by changing package names) runs.
- [ ] 27/27 demos pass D gates; generated docs in `docs/*` are complete and consistent with implementation.
- [ ] Reproducible from a clean environment following README.

### 5.2 Binding Package Acceptance (K gate)

| ID | Criterion | Verification method |
|---|---|---|
| K1 | Builds succeed for all three profiles `base/media/full` on Win x64 (MSVC `/MT`) and Linux x64; zero wrapper warnings (`/W3`, `/utf-8`) | `build_kit.py` + CI matrix |
| K2 | ABI guards: `BK_version()==600`; `_Static_assert(sizeof/offsetof)` for all mirrored structs; header sha256 in `upstream.lock` | Compile-time assertions + startup tests + `sync_upstream.py --check` |
| K3 | **Coverage 453/453**: every symbol in `BUI_kit.h` 309 + `BUI_anim.h` 63 + `GPU_raster.h` 76 + `api/bui_c_api.h` 5 has status "bound" in `docs/api-coverage.md` with MoonBit entry point and test name given; the 8 symbols in `bui_a11y.h` have status "excluded (Rust adapter ABI)" with a link to the explanation | `gen_bindings.py` + `check_coverage.py` (CI must pass) |
| K4 | Each bound function has ≥1 test (normal + at least 1 boundary/error case); public API doc coverage ≥ 90%; `README.mbt.md` doctests pass | `moon test` + script statistics |
| K5 | Memory safety: Linux ASan/UBSan all green; RSS growth <1% over 10,000 create/free cycles (after warmup); handle count returns to zero on exit; `BKCanvasItem` borrowed-object lifetime tests pass | `run_asan.py`, soak, counter assertions |
| K6 | Error semantics: invalid arguments (negative sizes / out-of-range enums / overly long or NUL-containing strings / oversized shaders / empty arrays) do not crash, return typed errors, and are covered by tests | Unit test matrix |
| K7 | Callback safety: emit→dispatch→state change→repaint closed-loop tests for all `BK_EV_*` kinds; no ghost callbacks after node/window/custom class is freed; reentrancy inside callbacks (notify / tree mutation / deferred free) tests pass | Dedicated integration tests + ghost count |
| K8 | Architecture constraints: `extern "c"` only in `ffi_*.mbt`; no raw `#external` pointers/integer addresses in public API; one-to-one correspondence between wrappers and externs checked by script | `check_ffi_policy.py` |
| K9 | API stability: diff of `.mbti` generated by `moon info` against baseline must be explicitly flagged | `check_api_diff.py` |
| K10 | Zero upstream patches: `third_party/bui` source compiles unmodified; any patches go in `patches/` and are replayed during upgrade rehearsals | `git diff` / verification |
| K11 | **Zero Rust build**: do not set `BUI_A11Y` (default OFF), do not invoke cargo; `check_no_rust.py` passes; does not contain `bindings/rust` or `platform/a11y` directories | CI + scripts |

### 5.3 High-Level API Alignment Acceptance (R gate)

| ID | Criterion | Verification method |
|---|---|---|
| R1 | **Symbol coverage**: 100% of public symbols in `rabbita` (core)/`html`/`cmd`/`sub`/`common` of rabbita 0.18.0 have counterparts or are listed in the difference table; `docs/rabbita-parity.md` is generated by `check_rabbita_parity.py` parsing both sides' `.mbti` | CI must pass |
| R2 | **Signature alignment**: names, positional parameters, and named parameters of `@html`'s 117 constructors match rabbita (native extension parameters appended as optional `?` at the end, not breaking original call forms); `Attrs` text/attribute methods have the same names | Generator comparison + compile fixtures |
| R3 | **Examples compile**: official rabbita docs/examples (counter, todo, components, subscriptions) compile and run by only replacing import package names (`@rabbita`→`@ui`; `@html/@cmd/@sub/@common` unchanged) | `conformance/rabbita_examples/` |
| R4 | **Semantic alignment**: `Val` cutoff (equal values do not trigger downstream view), behavior of `create_pure_state/create_state/create_state_with_input/create_variable`, `emit` enqueue order, `Cmd` `Immediately/AfterRender` timing, `delay`, result delivery of `effect/perform/attempt`, `Sub` diff add/remove, `elmish` consistency — all have unit tests and are compared item by item against rabbita source semantics (with comment references) | Unit tests + review |
| R5 | **Difference transparency**: every difference (`mount`→`run`, no hydrate/SSR/URL, DOM events, extension events/elements) has a reason and alternative in the difference table | Doc review |

### 5.4 UI Capability Acceptance (U gate)

| ID | Criterion | Verification method |
|---|---|---|
| U1 | Every element/CSS property/selector/pseudo-class/at-rule declared in `docs/css-support.md` has ≥1 fixture or unit test; unsupported features explicitly error and have tests | Fixtures + unit tests |
| U2 | Layout: max error of every element rectangle in fixtures vs expected values (`conformance/fixtures/<name>/expected/layout.json`) ≤ 0.02px; covers block/flex/grid/absolute/inline/table/float and all declared properties | `conformance` runner |
| U3 | Paint: fixture screenshots pass pixel rules (§5.5) against expected frames; ≥ 99% are P0/P1, the rest on the exception list | Runner + HTML report |
| U4 | Events and state: after scripted interactions (hover/click/input/change/key/wheel/drag/focus), state, layout, and screenshots match expectations | Fixture script assertions |
| U5 | Animations: under virtual clock stepping, CSS keyframes/transition sampled values match expected (numeric error ≤1e-4 or pixel-identical) | Animation fixtures |
| U6 | Text: width measurement/line breaking/multiline/ellipsis fixtures match expectations; no missing glyphs for CJK/emoji/symbols | Text fixtures |
| U7 | Performance: startup to first frame ≤300ms, input to next frame ≤16ms (reference machine, release); fixture suite and storyboard durations recorded in `bench/` and within budget | `bench.py` |
| U8 | Resources: fixtures run under ASan without errors; exit handle count = 0 | CI |

### 5.5 Demos Acceptance (D gate, signed off individually)

| ID | Criterion | Method |
|---|---|---|
| D1 | `moon build --release` with zero warnings; `--screenshot` exit code 0; no panic/abort | CI |
| D2 | Window metadata consistent: title, default size, `--size WxH` takes effect | Assertions |
| D3 | Static screenshot: `--screenshot out.png` passes pixel rules against external golden frames | `golden.py compare` |
| D4 | Storyboard: `-- --storyboard DIR` exit code 0; frame filename set identical to golden; per-frame pixel rules pass; virtual clock steps consistently | `golden.py storyboard-compare` |
| D5 | Interaction checklist: every key/mouse/drag/input behavior listed in demo doc header is implemented and verified, checked off in `docs/demos-parity.md` | Checklist + storyboard evidence |
| D6 | Shader: GLSL source of `Fx` is byte-for-byte identical to the reference version; `--frames DIR` (with GPU) frame count/naming match and pass pixel rules; fallback consistent when no GPU; `effect.error` is empty | Runner |
| D7 | Purity: demo depends only on `bui` + `bui/ui*` + whitelisted mooncakes packages; no Rust; line counts and API inventory recorded | Scripts + audit |
| D8 | Resources: storyboard runs under ASan without errors; exit handle count = 0, no leftover timers/animations | Counters |
| D9 | Performance: storyboard wall-clock ≤ 2× recorded external reference time; first frame ≤ 1.5× (recorded in parity doc) | `bench.py` |

**Pixel comparison rules** (U3/D3/D4/D6):

| Level | Condition | Verdict |
|---|---|---|
| P0 exact | Pixels byte-for-byte identical | Pass (target) |
| P1 tolerance | Changed pixel fraction ≤0.1%, per-pixel channel diff ≤8/255, SSIM ≥0.995 | Pass, but must be registered in `goldens/exceptions.toml` (owner/reason/issue/expiry) |
| P2 | Worse than P1 | Fail |

The exception list may only shrink, never grow, and demo-wide exceptions are not allowed; the debugging order is fixed as "layout dump → display list → pixels".

### 5.6 Documentation and Release Acceptance

- README quick start (clean environment): install MoonBit → `python scripts/build_kit.py` → `moon run src/demos/shaders --target native --release -- --screenshot out.png` succeeds in one step.
- Generated docs complete: `api-coverage.md`, `css-support.md`, `rabbita-parity.md`, `demos-parity.md`; `upstream.lock`, `goldens/manifest.json`; third-party license list (licenses and NOTICEs of upstream GPL + mizchi/css, crater, rabbita, unicode-segmentation, mizchi/image).

---

## 6. Acceptance Methods and Toolchain (Zero Rust)

### 6.1 C Oracle (Binding Layer)

- `oracle/*.c`: pure C programs that directly `#include "BUI_kit.h"` and other headers and link `bui_kit/bui_gpu/bui_core`, compiled with CMake/cl (depend on neither MoonBit nor Rust). Each oracle program outputs fixed results for fixed inputs: pixels (PPM/PNG) or JSON text (node rects, property values, theme colors, event sequences, layout state).
- `scripts/golden.py oracle`: runs the C oracle and the corresponding MoonBit test program and compares outputs (pixels byte-for-byte / JSON fields). Used for: kit_hello, widget gallery, themes, canvas primitives, effect fallback, anim sampled values, screen layout, tree/textarea/menu state, etc.
- C behaviors that cannot be covered this way (such as callback sequences observable only with interaction) are expressed with assertions in C programs + exit codes.

### 6.2 Golden Reference Frames (demos visual acceptance, pure data)

- **Collected once outside the repository**: maintainers run upstream Rust demos (pinned commit) in an isolated environment with `--screenshot` and `--storyboard` (CPU/headless, virtual clock), and commit PNGs and `manifest.json` (upstream commit, demo, parameters, resolution, sha256, environment summary, wall-clock duration) as **test data** into `goldens/`. This repository and CI contain **no** Rust code and do not invoke cargo/rustc.
- Refresh process: manual `goldens/refresh` ticket (re-capture externally) → PR changes only PNG + manifest → review with attached diff report.
- Time-sensitive demos (`bui_calendar`/`bui_files`/`bui_timer` use `SystemTime::now()`) are marked as dynamic golden: in CI both outputs within the same day are compared against a reference captured on that same day, or date-column differences are accepted (register exception + mask region).
- If it is confirmed that no Rust artifacts are used at all: degrade to a "self-approved baseline + D5 interaction checklist + U-gate fixtures" setup, and change the numeric criteria of D3/D4/D9 to self-baseline regression (this document still uses external static goldens by default).

### 6.3 UI Conformance Fixtures

- `conformance/fixtures/<name>/`: `page.mbt` (or declarative JSON → constructed into `Html` by the runner), `script.json` (optional interactions and clock steps), `expected/layout.json`, `expected/frame.png`.
- Source of expected values: hand-derived from CSS specs/box model/flexbox rules, or corroborated by `crater-layout`'s own WPT baselines and then frozen; expected PNGs are frozen after passing initial manual review (small size, controlled count, about 150–300).
- `scripts/conformance.py` runs the MoonBit runner → compares → produces an HTML report (side-by-side images + diff image + layout diff).

### 6.4 rabbita Alignment Checks

- `scripts/check_rabbita_parity.py`: fetches (or caches) `.mbti` files of `moonbit-community/rabbita@0.18.0` (core/html/cmd/sub/common) and compares them against `.mbti` generated by `moon info` in this repository: public symbol intersection/missing/extra; outputs `docs/rabbita-parity.md`; missing items must appear in an explicit exemption table.
- `conformance/rabbita_examples/`: compile + run tests of rabbita doc examples (counter, todo, component, subscription, command) after changing package names (including headless screenshot assertions).

### 6.5 Coverage, Drift, and "Zero Rust" Checks

- `gen_bindings.py --check`: regenerates `bindings.json`/constants/struct assertions/doc tables from headers and checks for no diff against files in the repo.
- `check_coverage.py`: four-way reconciliation of 453 symbols ↔ wrapper exports ↔ `ffi_*.mbt` externs ↔ `docs/api-coverage.md`; any unclassified/untested item fails CI.
- `check_ffi_policy.py`: `extern "c"` is allowed only in `src/ffi_*.mbt`; `src/ui/**` and `src/demos/**` must not contain `extern "c"` or bypasses other than `@bui`; public API does not return raw pointers.
- `check_no_rust.py`: no `.rs`/`Cargo.toml`/`Cargo.lock`/`rust-toolchain*` in the repo; `scripts/` and CI do not invoke `cargo`/`rustc`; `third_party/bui` has no `bindings/rust` or `platform/a11y`. CI runs a full build once on a **container/machine without Rust installed** as hard proof.
- `sync_upstream.py --check` + `check_api_diff.py`.

### 6.6 Memory, Robustness, Fuzzing, Soak

- Linux ASan/UBSan runs the full test suite and a storyboard subset (`run-asan.py` from the `moonbit-c-binding` skill).
- soak: handle counts, RSS curves (10k create/free cycles, 1000 flush/reconcile cycles, long-running animations).
- Callback lifetime special tests (register → trigger → deregister → trigger again; free inside callback; repeated release).
- Event fuzzing: feed random key/mouse/wheel sequences into demo storyboards (fixed seed); no crashes, no leaks, no NaN layout.
- Struct assertions and boundary matrix.

### 6.7 Performance

`scripts/bench.py` (same machine, fixed power mode, release):
- Startup to first frame (`--screenshot` wall clock + in-app first frame);
- Total wall clock and per-frame duration of each demo's storyboard (compared against external reference times in `goldens/manifest.json`);
- Total fixture suite duration; binary size; RSS.
- Thresholds: U7 absolute budget; D9 ≤2× external reference; exceedances must provide profiling conclusions and be registered.

### 6.8 CI Pipeline

| Lane | Trigger | Contents |
|---|---|---|
| **Fast PR lane** | Every PR | `moon fmt --check`; `moon check --target native --warn-list +73`; `moon test --target native` (fast set); `check_no_rust.py`; `check_ffi_policy.py`; `check_coverage.py`; `check_api_diff.py`; `check_rabbita_parity.py`; generator `--check`; build `base` profile; about 20 fixtures + 2 demo golden smoke tests; Linux ASan subset |
| **full lane** | main push / nightly | Builds of 3 profiles; full `moon test`; full ASan; 150+ fixtures; full golden/storyboard for 27 demos; soak/fuzz; bench; Win x64 + Linux x64 |
| **Golden refresh** | Manual | Only handles PNG/manifest collected externally and committed; generates diff report; auto-merge forbidden |
| **Release** | tag | Reproduce per README in a clean environment (no Rust); artifact checksums; reproducibility (two runs with same input give identical goldens) |

### 6.9 Build/Environment Record (probes this round, 2026-12-19)

- Environment: `moon 0.1.20261215 (721347e)`; CMake 4.3.0; MSVC 14.44.35207 (VS2022); Python 3.13; Git Bash. `moon.mod` new format; `moon.pkg`: `pkgtype(kind: "library")` + `options("native-stub": [...], targets, link: {"native": {"stub-cc-flags": ..., "cc-link-flags": ...}})`.
- BUI build: CMake configure ~55s (`-G "Visual Studio 17 2022" -A x64 -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded -DBUI_BUILD_TESTS=OFF -DBUI_BUILD_EXAMPLES=OFF -DBUI_BUILD_PYTHON_BINDINGS=OFF -DBUI_BUILD_UI=OFF -DBUI_BUILD_QT_BACKEND=OFF -DBUI_A11Y=OFF -DBUI_BUILD_IMGUI=OFF`); `--target bui_kit` build ~1.5 min → `bui_kit.lib` (8.5 MB) + `bui_gpu.lib` + `bui_core.lib`.
- Real connectivity (3/3 pass): MoonBit links the three libraries + `BK_version()==600` + `BK_node_new/add/child_count/free` + `BK_context_new + BUI_raster_create(200,80) + BK_render + BUI_raster_pixels` non-zero.
- Pitfalls: kit must use `/MT` (`CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded`), otherwise 62 unresolved `__imp_*`; wrappers need `/utf-8` + three include directories; Git Bash rewrites arguments like `/m`, `/nologo` (scripts use Python `subprocess`); external package import alias uses `"path" @alias` syntax (`"mizchi/crater-dom" @crater_dom`).
- Ecosystem probes (all in temporary projects under `_analysis/`): css+crater-layout native layout result `a:(0,0,240,50) b:(240,0,60,30)`; `mizchi/image` encode_png passed; `unicode-segmentation` passed; `rabbita/common` passed; `Yoorkin/duplix` failed to compile (11 errors); rabbita internal vdom import E4192.

---

## 7. Quality Assurance System

### 7.1 Test Pyramid

| Layer | What it tests | Means | Threshold |
|---|---|---|---|
| L0 static | Formatting/types/warnings/policy/no Rust | `moon fmt` `moon check` `check_ffi_policy` `check_coverage` `check_no_rust` `check_api_diff` `check_rabbita_parity` | Zero failures |
| L1 unit | Pure logic: validation, CSS adaptation, selector Element construction, style mapping, layout adaptation, text line breaking, `Val` graph, state machine, `Cmd/Sub` scheduling | `moon test` | Core module line coverage ≥80%, key algorithm branch coverage ≥90% |
| L2 binding integration | Every wrapper function + lifecycle + event closed loop + raster drawing + C oracle comparison | `moon test` (native) + `golden.py oracle` | 453/453 functions each ≥1 test |
| L3 conformance | Fixture layout/pixels/state; demos golden/storyboard; rabbita examples | `conformance.py` `golden.py` | U2–U6, D3/D4, R3 |
| L4 safety & robustness | ASan/UBSan, leaks, callback UAF, fuzz, soak | `run_asan.py` etc. | Zero reports |
| L5 performance | Startup/frame/memory/binary size | `bench.py` | U7/D9 |
| L6 manual | Real window interaction (keyboard/mouse/drag/scroll/IME/zoom/multi-key combos/visual feel) | Per-demo checklist + full pre-release pass | Checklist fully checked |

### 7.2 FFI Safety Rules (must-check in review)

1. `extern "c"` only in `src/ffi_*.mbt`; all other files (including `src/ui/**`, `src/demos/**`) can only use the public API of `@bui`.
2. Every C handle uses an external object + finalizer; finalizer only releases C resources; explicit `close()/free()` is idempotent; repeated free is safe.
3. Every extern parameter is annotated `#borrow`/`#owned`; C never retains MoonBit `String/Bytes/FixedArray` pointers beyond the call; borrowed fields such as `BKCanvasItem.family/imbuf/video` are kept alive by wrapper objects.
4. Strings crossing the boundary are uniformly UTF-8+NUL `Bytes`; returned C memory is copied by the wrapper and immediately freed (distinguish borrowed `const char*` from malloc'd `char*`, annotated per function according to header comments).
5. Range checks before all `Int → c_int/c_uint` conversions; no silent truncation of floats.
6. Closures stored in C must use `moonbit_incref`, and `moonbit_decref` on deregistration/free; tokens increase monotonically and are never reused (prevent ABA); `Map[Int, Handler]` is managed at a single point.
7. C→MoonBit callback paths must not panic/abort/throw errors; unknown tokens are safely dropped and counted (tests assert 0).
8. Wrappers do not call `longjmp/exit/abort`; errors use return codes; internal locks are not held inside callbacks; freeing is deferred until after callback return.
9. Struct mirrors use `_Static_assert`; constants/enums are generated and checked by `gen_bindings.py`.
10. Every fixed FFI defect gets a regression test first.

### 7.3 Review Checklist (PR template)

- [ ] Public API changes are explained in the `moon info` diff; additions related to rabbita alignment must update `docs/rabbita-parity.md` or its generation source.
- [ ] Added/modified C bindings: classification in `docs/api-coverage.md`, tests, ownership annotations, borrowed lifetimes.
- [ ] New UI behavior: attach fixtures (layout JSON + pixels) or a demo golden report; exceptions registered.
- [ ] Layout/paint: attach geometry/layout dump comparison first, then pixel comparison.
- [ ] Does not introduce Rust: `check_no_rust.py` passes; does not depend on packages outside the whitelist.
- [ ] Performance-sensitive paths include bench changes.
- [ ] If the upstream pin is changed: follow the full `upstream-sync.md` process.

### 7.4 Upstream Sync and Upgrades

- `upstream.lock`: commit, version, sha256 of 5 headers, sha256 of `features.json`.
- Daily check for new upstream tags/commits to open issues (no automatic upgrade); upgrade playbook: update pin → `sync_upstream.py` → `build_kit.py` (signature changes surface at wrapper compile time) → `gen_bindings.py` + `check_coverage.py` → add/remove bindings → full tests → golden re-capture (external) and diff review → version and CHANGELOG; rehearse once before release.
- Versioning: `bui-<upstream version>.<binding revision>` (e.g. `bui-0.6.0.1`).

### 7.5 Defect, Exception, and Regression Discipline

- Defect → land a minimal failing case first (unit test/fixture/storyboard frame) before fixing.
- Golden exception JSON: `{demo, frame, reason, owner, created, expires, issue}`; fails when expired; reviewed at weekly meeting; using "add an exception" instead of fixing is forbidden.
- Dashboard metrics: K3 coverage, R1 symbol coverage, U2 max layout error, U3 P0 share, exception count, ghost callbacks, leaked handles, relative bench values.

### 7.6 Risk Register

| # | Risk | Impact | Mitigation | Trigger signal |
|---|---|---|---|---|
| R1 | C API/ABI changes before BUI 1.0 | High | Pin commit; private boundary (`sys`) inside the single package; `_Static_assert`; coverage script; upgrade playbook | `sync_upstream.py --check` / CHANGELOG |
| R2 | High-level scope creep (implicitly reimplementing a browser engine) | High | Contract is demos + declared list; delegate CSS/layout to `mizchi/css` and `crater-layout`; no Tailwind/rsx/SSR/URL | Feature appears with no demo/fixture demand |
| R3 | Paint capability gaps: transform/group opacity/filter/backdrop-filter/per-corner border-radius/font-weight/letter-spacing | High | Prototype layers/compositing first in P0 (`texture/target/effect/mesh`); implement item by item per §2.4.3 or degrade and document; accept equivalent substitutes if necessary and declare in `css-support.md` | P0 prototype fails / fixture pixels exceed threshold |
| R4 | Text measurement and layout precision (kit fonts vs CSS typography) | High | Use same-source metrics from kit `BUI_text_measure`; inline layout fixtures; font resources shipped with repo; glyph-by-glyph drawing for letter-spacing | Text fixture geometry/pixels below target |
| R5 | `crater-layout` ignores some `Style` fields or disagrees with WPT expectations | Medium-high | P0 field coverage matrix + fixtures; locally switch to `moon_taffy` or self-developed flex subset if necessary | Layout fixtures fail repeatedly |
| R6 | rabbita version drift (API changes after 0.18.0) | Medium | Pin 0.18.0; scripted alignment report; difference table; upgrades evaluated modularly | New upstream version / symbol diff |
| R7 | Callback/closure lifetime and GC root reference defects | High | Token registry + incref/decref rules; UAF special tests; ASan; ghost count | ASan, intermittent crashes, ghost>0 |
| R8 | MoonBit toolchain evolution (manifest/syntax/linking) | Medium | Pin `moon` version in CI; adapt centrally in generators; do not use experimental features | Checks fail after upgrade |
| R9 | Cross-platform (Linux/macOS) and compiler differences; MSVC CRT | Medium | CI on two platforms; `/MT` enforced; link config generator; macOS in phase two | Linux link failures, `__imp_*` |
| R10 | Build time/binary size (kit with all features) | Medium | Tiered profiles; `-ffunction-sections -fdata-sections` dead-code elimination; disable image/video features on demand | CI duration / artifacts exceed budget |
| R11 | Cost of self-developing text input (caret/selection/IME/undo) | Medium-high | Use kit native control islands in the first phase for full editing capability; only start a custom editor if appearance hard requirements fail (P5 decision gate) | Input demo appearance/behavior acceptance fails |
| R12 | Demos scale (24k lines, 27 of them) and timeline | High | Proceed in 4 waves; one canary per wave; support first; update parity doc as soon as each one completes | Wave progress stalls |
| R13 | External goldens inconsistent with current implementation environment (fonts/anti-aliasing/date) | Medium | Same kit/font/CPU raster parameters; manifest records environment; time-sensitive dynamic golden; exception registration | goldens show widespread P2 |
| R14 | License compliance | Medium | GPL-3.0-or-later across the whole repo; upstream notice + third-party NOTICE (keep notices for Apache-2.0 mizchi packages and rabbita) | Release audit |

### 7.7 Metrics

K3 coverage (453/453); R1 symbol coverage and difference count; fixture count, U2 max error, U3 P0/P1 share, exception count (→0); number of the 27 demos passing D gates; ASan report count, ghost callback count, leaked handle count (target 0); relative performance ratio vs external reference and absolute budgets; binary size; defect escape rate.

---

## 8. Work Breakdown and Parallelization Suggestions

| Workstream | Content | Dependencies | Size |
|---|---|---|---|
| S1 Infrastructure/toolchain | Whitelist vendor, `build_kit.py`, link generation, CI, generators (bindings/html), golden/conformance framework, oracle | — | M |
| S2 Binding package | P1+P2 (453/453, tests, ASan, docs) | S1 | L |
| S3 High-level core | Val/Cmd/Sub/App/Html/runtime (P3) | S2 | L |
| S4 CSS/layout/text | P4 (mizchi/css, crater-layout, text) | S3 | XL |
| S5 Paint/compositing/ext/widgets | P5 (layers, filters, animations, Canvas/Painter/Fx, control islands, screen) | S3+S4 | XL |
| S6 Support + Demos | P6/P7 (support package + 4 waves of 27) | S3–S5 | XL |
| S7 Docs/release | P8 | All | S |

Parallelization suggestions: S1's oracle/fixture framework can run during S2; S3's `@html` generator can be built ahead of time near the end of P2; within S4, CSS adaptation, layout adaptation, and text layout can proceed in parallel along three tracks (unified fixture protocol); S6's Wave 1 starts immediately once Fx/Painter/basic control islands from S5 are usable; Wave 3 waits for widgets and screen to stabilize.

---

## 9. Immediate First Steps After Confirmation (P0 Checklist)

1. Create repo skeleton (`moon.mod`, `src/moon.pkg`, LICENSE, README placeholder); archive v1 plan; write `sync_upstream.py` to pull whitelisted C tree and generate `upstream.lock`; wire in `check_no_rust.py`.
2. `build_kit.py` + `gen_link_config.py`: build 3 profiles on Win x64; write minimal probe in `src/` calling `BK_version()` and pass `moon test --target native`.
3. Run the P0 probe list (§4 P0 item 3) and write conclusions into `docs/build.md` and Appendix C (especially: full CSS pipeline, LayoutNode field coverage, `MeasureFunc`, `BUI_raster_*` layer/effect prototypes, external object finalizers, `@html` generator).
4. `gen_bindings.py` generates the 453-symbol inventory and an empty `docs/api-coverage.md` table (all marked pending binding), and `check_coverage.py` runs cleanly.
5. Collect static golden frames for `shaders`/`glass` in an external environment and commit them to `goldens/` (record manifest); skeleton of `golden.py compare` is runnable.

---

## 10. Self-Review Record

> Item-by-item verification after completing the plan: factual data, technical judgments, feasibility probes, internal consistency. Below are the issues found and fixed, and items pending verification.

1. **Boundary correction for "all C APIs"**: initially estimated verbally from 5 headers as "300+ functions"; changed to exact script inventory: union of 4 public headers is **453** (309/63/76/5), and 8 symbols in `bui_a11y.h` are excluded with rationale stated (Rust adapter ABI). Changed "bind everything" into a decidable 453/453 metric (K3).
2. **Removed v1's Rust dependencies**: v1's Plan B (Rust high-level bridge), Rust golden runner, and cargo/rustc build chain are all deleted in this round; vendor changed to whitelist trimming (otherwise `.rs` files in upstream directories would make "no Rust in the repo" untrue in name); added K11, `check_no_rust.py`, and a no-Rust container CI hard proof. Golden changed to static data collected once externally, and provided a fallback plan for "if Rust artifacts are not used at all".
3. **Proved rabbita cannot be directly reused as the runtime**: actually fetched `rabbita@0.18.0` and wrote native probes: `internal/vdom` import gives E4192; `Val` is an opaque struct; `App::mount` is only `#cfg(target="js")`; `App::render` is SSR-only; event handlers are `(Unit, &@cmd.Scheduler) -> Unit` and `@cmd.Cmd` cannot be executed externally. Conclusion changed from "depend on rabbita" to "mirror API + reuse only `common` (verified feasible)".
4. **Withdrew duplix selection**: originally planned to use `Yoorkin/duplix@0.2.9` as the underlying layer of `Val`; measured under current `moon 0.1.20261215` that the package itself fails to compile (11 errors, such as `Node[B] has no method dirty_flag`); switched to a self-developed incremental graph (~400 lines) and kept semantic comparison tests against rabbita.
5. **Corrected integration assumptions about crater**: reading source found `crater-dom/layout/style_bridge.apply_css_values` handles only 12 properties and cannot be used directly; but `LayoutNode.style` is `@mizchi/css/style.Style` and `LayoutNode` has 40+ setters → changed to constructing `LayoutNode` directly (verified flex result 240/60 with a native probe). Also found crater's built-in text measurement is a monospace estimate with `char_width_ratio=0.5` and a `#text` prefix heuristic → clarified that text must go through `MeasureFunc` (kit metrics) + self-developed inline layout.
6. **Checked rabbita API details**: `@html` has 122 top-level functions (117 element constructors + 5 helpers), `Attrs` has 239 methods (38 events), `style? : Array[String]` joined by `;`, `<style>` function name is `style_tag`, `on_click? : Cmd` while other events are `Emit[...]`. Accordingly revised the acceptance scope of R2 and the generation scope of `@html`; and listed extension events needed by demos but absent in rabbita (hover/mousemove/any_mouse_down/wheel/drag/IME), avoiding misunderstanding "alignment" as "can only use the 11 existing event parameters of rabbita".
7. **Checked kit paint capability gaps**: among the 76 functions in `GPU_raster.h` there is no matrix transform API, `TEXT` `text_flags` are only BOLD/ITALIC/UNDERLINE, no per-corner border-radius, no filter/backdrop; whereas in demos `transform` appears 298 times, `border-radius` 273 times, `box-shadow` 163 times, `letter-spacing` 91 times, `filter/backdrop` 12/7 times. Listed these as explicit gaps and countermeasures in §2.4.3, and added a "layer/compositing prototype" probe and R3/R4 risk items in P0, avoiding underestimating rendering as "just call the API directly".
8. **Checked package versions/dependency coordinates**: `moon.mod` new format and `moon.pkg` syntax follow actual measurements (`pkgtype(kind: "library")`, `options(...)`, explicit alias `"pkg" @alias`); `mizchi/css` chosen as 0.8.3 (crater-layout 0.19.3 declares dependency on `mizchi/css@0.8.2`, measured resolution to 0.8.3 and passes on native); PNG encoding chose `mizchi/image@0.5.0` (measured); line breaking chose `unicode-segmentation@0.9.0` (measured).
9. **Data consistency re-check**: Demos 27 / 24,099 lines, 22 storyboards, 14 Fx, 14 Painter, 8 screen/areas, CSS 33 blocks / 109 `@keyframes`, Rust side 1,126/43,040/12,530/375 tests — all consistent with script statistics; Appendix B in this round is the same as v1, unchanged.
10. **Second-round review (number by number / mechanism by mechanism)**: review found and fixed `BK_a11y_*` actually being 5 (not 6), `BKCustomEvent` being 12 kinds (not 13), `BK_EV_*` being 26 kinds; measured and confirmed the planned module layout is feasible (`moon.mod` name `justjavac/bui` + `source = "src"`, subpackages import with explicit aliases `"justjavac/bui" @bui`, `"justjavac/bui/ui/html" @html`, `moon check --target native` passes); after confirming `style_bridge` is unusable, confirmed `crater-dom` was still kept as an **unnecessary dependency** and has been removed from the `moon.mod` manifest (depends only on `crater-layout` + `crater-core`); confirmed `@html`'s `Attrs` methods include 38 `on_*` (DOM event types) already covered in the §2.2.5 difference table; confirmed that the `@html` generator and self-developed `Val` inside the single `@ui` package do not conflict with "use ecosystem packages first" (there is no usable ecosystem package for reactivity, and CSS/layout/line breaking/PNG all use ecosystem packages); fixed cross-references in §0 (§2.x/appendix letters); unified build profiles to the three tiers `base/media/full` consistent with `features.json` (removed `minimal` which duplicated `base`); changed the risk reference for the text input decision gate from R3 to R11.
11. **Still pending P0 measurement (unresolved items, not hidden)**: ① Full behavior of BUI external objects + finalizers under the current toolchain (only basic FFI/callbacks verified); ② Full prototype of `BUI_raster_*` layer/texture/effect compositing for transform/opacity/backdrop (including software raster fallback); ③ Whether `BUI_text_measure` measurements of CJK/Emoji/combining symbols are pixel-identical to kit `TEXT` drawing; ④ Coverage matrix of crater-layout over all `Style` fields (grid/table/absolute/inline); ⑤ Pass rate of `mizchi/css`'s `::before/::after`, `calc()/var()` cascade, and `@keyframes` sampling on real demo CSS; ⑥ Runtime library configuration on Linux x64 for kit build equivalent to `/MT`; ⑦ Stacking/focus/IME behavior when kit native control islands overlay a self-drawn canvas; ⑧ External golden collection process and stability of time-sensitive demos. All of the above enter the P0 probe list, with conclusions written back to this file and `docs/`.

---

## Appendix A: C API Coverage Inventory (by header/group)

| Header | Symbol count | Groups (counts) | Binding stage |
|---|---:|---|---|
| `BUI_kit.h` | 309 | window 29, node 24, video 23, tree 21, imbuf 14, theme 13, image 12, set_* 12, textarea 10, sound 10, context 9, canvas 7, ramp 6, custom 6, a11y 5, area 5, others (icon/tray/shell/menu/popup/scroll/undo/focus/clipboard/file/gesture/ime/text…) | P1 (core) + P2 (remaining) |
| `BUI_anim.h` | 63 | motion 27, anim 17, ease 6, timeline 5, spring 5, stagger/inertia/tween 1 each | P2 |
| `GPU_raster.h` | 76 | raster 48, text 10, gpu 8, texture 4, effect 3, target/image/pixmap 1 each | P1 (raster/text) + P2 (effect/texture/target/mesh/gpu) |
| `api/bui_c_api.h` | 5 | version 2, render_sink 2, viewport 1 | P2 |
| **Total** | **453** | All bound | — |
| `platform/a11y/include/bui_a11y.h` | 8 | **Excluded** (C ABI of the Rust adapter; kit's 5 `BK_a11y_*` functions are already bound in the kit header) | — |

> The exact symbol-by-symbol table is generated by `gen_bindings.py` (`docs/api-coverage.md`); this table only goes down to the group level.

## Appendix B: 27-Demo Migration Inventory

(Same as v1 Appendix B; see §2.5 for Wave divisions)

| # | demo | Lines | Wave | Key features | Storyboard |
|---:|---|---:|---:|---|:---:|
| 1 | shaders | 129 | 0 | Fx×3, CSS, hover/mouse/click | — |
| 2 | glass | 86 | 1 | Fx, backdrop-filter, input(range/checkbox), button | — |
| 3 | pipeline | 229 | 1 | Painter node graph/Bezier/text/progress | — |
| 4 | editor | 317 | 1 | Fx, Painter, keyframes/timeline, MotionValue | — |
| 5 | gambit | 567 | 1 | Fx, GPU RenderTarget, half-resolution pass | ✅ |
| 6 | failed | 416 | 1 | Fx, CSS keyframes, popups, click/key | ✅ |
| 7 | velvet | 294 | 1 | Fx, menu keyboard navigation, vars | ✅ |
| 8 | phantom | 333 | 1 | Fx, multi-font text, menus | ✅ |
| 9 | morning | 497 | 1 | Painter, MotionValue/spring, gestures | ✅ |
| 10 | clock | 637 | 1 | Painter, animations, CSS variables, switches | ✅ |
| 11 | headphones | 618 | 1 | Painter, drag knobs/faders, dual themes | ✅ |
| 12 | dream | 751 | 2 | Fx, Motion, backdrop, GPU target, images | ✅ |
| 13 | ascii | 381 | 2 | Fx, Painter glyph field, backdrop | ✅ |
| 14 | tasks | 981 | 2 | Motion, animations, input/keyboard, lists | ✅ |
| 15 | hud | 976 | 2 | Fx, CSS, notifications/tray, Painter minimap | ✅ |
| 16 | intro | 737 | 2 | Fx, Motion, scroll inertia, GPU target | ✅ |
| 17 | aero | 829 | 2 | Fx, Painter, backdrop, media controls, shell | ✅ |
| 18 | amp | 823 | 2 | Painter, EQ/spectrum, drag, animations, docked windows | ✅ |
| 19 | y2k | 706 | 2 | Fx, backdrop, Painter, input | ✅ |
| 20 | bui_timer | 1,326 | 3 | screen/areas, widgets, Painter, shell | ✅ |
| 21 | bui_chat | 1,271 | 3 | screen/areas, Painter level meters, widgets | ✅ |
| 22 | bui_calendar | 1,314 | 3 | screen/areas, widgets, drag, wall-clock time | ✅ |
| 23 | bui_files | 1,805 | 3 | screen/areas, file tree, image thumbnails, widgets | ✅ |
| 24 | bui_mail | 1,463 | 3 | screen/areas, all widgets, drag, undo | ✅ |
| 25 | bui_notes | 1,697 | 3 | screen/areas, tables/kanban, widgets, input | ✅ |
| 26 | bui_writer | 1,958 | 3 | screen/areas, rich text, Painter, widgets | ✅ |
| 27 | bui_sheet | 2,174 | 3 | screen/areas, Painter, formula engine, widgets | ✅ |

## Appendix C: Ecosystem Package Selection Record

| Purpose | Selected | Version / License | Measured native | Alternatives / Rejected |
|---|---|---|---|---|
| CSS parsing/selectors/cascade/computed styles/animation | `mizchi/css` | 0.8.3 / Apache-2.0 | ✅ Compiles and runs | Alternative `Milky2018/css@0.6.1` |
| Layout | `mizchi/crater-layout` (+ `crater-core`) | 0.19.3 / Apache-2.0 (Taffy derivative) | ✅ flex probe | Alternative `Milky2018/moon_taffy@0.5.3`; rejected `yoga-mbt`, `chicle` |
| Event data types | `common` from `moonbit-community/rabbita` | 0.18.0 / Apache-2.0 | ✅ `Mouse` probe | Mirror in this repo if upstream changes |
| Line breaking | `moonbit-community/unicode-segmentation` | 0.9.0 / Apache-2.0 | ✅ `line_breaks` | `moonbitstack/moonucd/linebreak` |
| PNG encoding | `mizchi/image` | 0.5.0 / Apache-2.0 | ✅ `encode_png` | `moonbitstack/moonimage`, `TryAndRun-TvT/png-moon` |
| Incremental value | Self-developed | — | — | ❌ `Yoorkin/duplix@0.2.9` (compile failure, 11 errors) |
| Text measurement/drawing | BUI kit (`BUI_text_*`/`BUI_raster_text*`) | Ships with kit (GPL-3.0-or-later) | ✅ Probes above | `mizchi/font`, `moon_cosmic` (not needed, and would be inconsistent with kit rendering) |

## Appendix D: MoonBit Project Conventions Quick Reference (measured with current toolchain)

- `moon.mod` new format (old `moon.mod.json` is migrated by `moon fmt`); module `name = "justjavac/bui"`, `preferred_target = "native"`, `supported_targets = "native"`, `source = "src"`; dependencies written into `import { "mizchi/css@0.8.3", ... }`.
- `moon.pkg`: `pkgtype(kind: "library" | "executable")`; `import { "path" @alias, ... }` (packages with hyphens use explicit `@alias`, e.g. `"mizchi/crater-dom" @crater_dom`); `options("native-stub": [...], targets: { "ffi_core.mbt": ["native"], ... }, link: { "native": { "stub-cc-flags": "...", "cc-link-flags": "..." } })`.
- Private `extern "c" fn` declarations + public safe wrappers; `FuncRef` + non-capturing lambda as C function pointer, passing closure as second argument; C side calls `cb(data, ...)` (first parameter is the MoonBit closure object) — verified passing.
- Storing closures on the C side must use `moonbit_incref`/`moonbit_decref`.
- Regular commands: `moon fmt`, `moon check --target native --warn-list +73`, `moon test --target native`, `moon info --target native`; ASan uses the `moonbit-c-binding` skill script.
- Scripts always invoke cmake/cl/moon via Python `subprocess`, avoiding Git Bash's path argument rewriting.

## Appendix E: Terminology

| Term | Meaning |
|---|---|
| kit | BUI's C runtime (`kit/`) |
| Binding package `bui` | This plan's single C API binding package (`@bui`) |
| TEA | Elm Architecture: Model / Msg / update / view / Cmd / Sub |
| `Val[A]` | rabbita's lazy incremental value (mirror-implemented by us) |
| `Emit[Msg]` | `(Msg) -> Cmd`; `emit(msg)` can both serve as an event parameter and enqueue a message |
| `Html` / `@html` | rabbita's virtual DOM values and element constructor package; we mirror its API, VNode is self-developed |
| `@ui` | Our rabbita core counterpart package `bui/ui` |
| `@ext` | Native extension package (Canvas/Painter/Fx/Screen/Areas/widgets/Shell/headless) |
| Native control island | Mechanism that places a real kit widget node at the layout rectangle within a page rendered on canvas |
| golden | Static reference frame collected externally (pure data) |
| P0/P1 pixel levels | Exact match / tolerance match (§5.5) |
