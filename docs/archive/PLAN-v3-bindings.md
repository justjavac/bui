# MoonBit Bindings and High-Level Layer for BUI · Complete Plan v3.1 (Plan A: Pure MoonBit; Phase 1 low-level `@kit` → Phase 2 rabbita_bui)

> **Reading note (added 2026-12-22)**: This document is a historical plan and its implementation log (kept as originally written), not a current user manual; for current build, package layering, and test baselines, refer to [README.md](../../README.md) (including the "Documentation Guide") and [docs/testing.md](../testing.md). Historical paths mentioned here such as `docs/c-api.md`, `upstream_bui/`, and `_analysis/` are not distributed with the repository or have been cleaned up.

- Document version: v3.1 (planning draft), 2026-12-19 (v3.1: **phased** per user instruction — Phase 1 delivers only the low-level `@kit` package (along with its `@bui` binding dependency), and Phase 2 delivers **rabbita_bui**; for the detailed development plan of `@kit`, see the standalone file [`KIT_PLAN.md`](KIT_PLAN.md))
- Supersedes: v2 (`docs/archive/PLAN-v2-css.md`, CSS strings + `mizchi/css` cascade approach); v1 (`docs/archive/PLAN-v1-gpui.md`, gpui style + Rust bridge, abandoned)
- Upstream baseline: `https://github.com/ppmpreetham/BUI` @ `67f0d7ac4efb2657244091be0c267116e8f75b05` (v0.6.0, 2026-12-18), GPL-3.0-or-later
- Constraints locked in for this round (user-confirmed):
  1. **Plan A, pure MoonBit implementation**: The code, build, and CI in this repository use **only MoonBit and C, with no Rust**.
  2. **Bind the entire C API first into a single package** (root package `@bui`).
  3. **Align the high-level API with `moonbit-community/rabbita` (0.18.0)**, rather than Rust's gpui API (except style parameters, see item 4).
  4. **Styling and layout (reviewed and revised 2026-12-19)**: The BUI kit C API has **no CSS**; we will no longer implement CSS parsing/selectors/cascade. Instead, use a **typed `Style` in the style of `moonbit-community/rabbita_tui`** (builder + `merge` + `ComputedStyle` resolution); layout is still computed by the MoonBit ecosystem package **`mizchi/crater-layout`** (flex/grid/block/absolute…), rather than rabbita_tui's terminal cell stack layout.
  5. **Add the low-level package `@kit` (2026-12-19)**: On top of the root binding package, build a **directly usable, lower-level `bui/kit` package**, using `docs/c-api.md` as the conceptual blueprint (Node/properties/geometry managers/Context/Host/Window/Raster/Canvas/Custom/Event/Theme/Text/Image/Video/Screen/Shell/A11y…).
  6. **Phasing (2026-12-19 user instruction)**: **Phase 1 delivers the low-level `@kit` package first** (along with its `@bui` 453/453 bindings), **Phase 2 delivers rabbita_bui next** (i.e., the high-level `@ui`/`@html`/`@cmd`/`@sub`/`@style`/`@ext`). No high-level code is written in Phase 1. The detailed development plan for `@kit` is in the standalone file **`KIT_PLAN.md`** (referenced in §2.2, §4, and §5.2b of this document).
  7. This round produces only the plan; **implement after confirmation**.

---

## 0. Executive Summary

| Item | Decision | Rationale |
|---|---|---|
| Binding target | BUI's **C runtime** (`kit/` + `gpu/` + `core/`) | The only stable interface is the C ABI; no dependency on any Rust |
| Package layering | **Three layers**: `@bui` (root package, `src/`, 1:1 bindings for all 453 C APIs) → `@kit` (`src/kit/`, directly usable low-level package aligned with `docs/c-api.md` concepts) → `@ui`/`@html`/`@cmd`/`@sub`/`@ext` (`src/ui/**`, rabbita-aligned high level + typed `@style`) | User requested "bind all C APIs into one package first" + "then make a kit package that is directly usable and lower-level"; §2.1–§2.3 |
| Binding scope | **453 function symbols** across 4 public headers (`BUI_kit.h` 309, `BUI_anim.h` 63, `GPU_raster.h` 76, `api/bui_c_api.h` 5) + all public structs/enums/constants; **target 453/453**. The 8 symbols in `platform/a11y/include/bui_a11y.h` are the **sole exclusion** (Rust adapter ABI); kit's own 5 `BK_a11y_*` functions are still bound | Script inventory, see §1.1 and Appendix A |
| Implementation language | Our code is MoonBit + C only; upstream C/C++ sources are compiled via CMake; **do not build** any upstream Rust components (`blenderui*`, `bui-a11y`, ImGui integration), and store no `.rs`/`Cargo.toml` in the repository | `BUI_A11Y=OFF`, `BUI_BUILD_IMGUI=OFF`; vendor allowlist pruning; CI guardrails |
| Phasing (v3.1) | **Phase 1 (do first): `@bui` bindings + `@kit` package**; **Phase 2 (do next): rabbita_bui** (`@ui`/`@html`/`@cmd`/`@sub`/`@style`/`@ext` + styling/layout/animation + 27 demos) | User instruction on 2026-12-19: "I want to do the kit package first, and rabbita_bui in the second phase"; §4 (P0-A/P0-B, P1–P2.5 are Phase 1; P3–P7 are Phase 2) |
| Low-level `@kit` (Phase 1) | Benchmarked against `docs/c-api.md`: `Node`/`NodeKind`/properties/geometry managers (pack/grid/place), `Context`, `Host`, `Event` (26 `BK_EV_*` decodings), `Window`, `Raster`, `CanvasItem`, `CustomClass`/`CustomEvent` (12 kinds), `Theme`, `Text`, `Image`/`ImBuf`, `Video`, `Sound`, `Screen/Area`, `Tree`/`TextArea`/`Menu`/`FileBrowser`, `Shell`/`Tray`, `A11y`, `Texture/Mesh/Effect`, `anim` (`BUI_anim.h` 63), `version`. **For the detailed development plan see `KIT_PLAN.md`** (milestones M0–M7, module-level APIs, K12–K15 evidence, C symbol → module allocation table) | `docs/c-api.md` is the only user-facing kit manual (276 lines); high reference value, serving as conceptual blueprint and acceptance checklist, while signatures/ownership follow `BUI_kit.h`; §2.2 + `KIT_PLAN.md` |
| Styling | **Typed `Style`** (modeled on rabbita_tui's `Style::new().fg(...).padding(Edge::all(...))` builder + `merge` model), internally a patch of **sparse `Option` fields**; resolved into `ComputedStyle` (`Theme` → inheritance → base style → state overlay → animation overlay). **No** CSS strings/`<style>`/selectors/cascade/`var()`/`calc()` | kit has no CSS (the CSS engine lives in upstream Rust `blenderui`, 33,228 lines); demos' CSS totals 27 blocks, 2,493 lines / ~1,880 rules; once typed, unsupported features do not exist at compile time and mapping is fully testable; §2.4.1 |
| Style states and animation | States: `Style::hover/active/focus/disabled` (runtime maintains flags via hit testing and overlays them); animation: `Transition` and `Keyframes` operate on the same `Style` patch, with `ComputedStyle` interpolating per frame; easing/spring/timeline can reuse `BUI_anim` | demos: `:hover` 94 occurrences (23 demos), `:active` 37 (17), `transition` 311, `animation` 140, `@keyframes` 109 (70 distinct names); §2.4.3, §2.4.6 |
| Layout | **`mizchi/crater-layout@0.19.3`** (+ `crater-core@0.19.3`): `to_crater_style(ComputedStyle) -> @mizchi/css/style.Style` with full explicit assignment, `LayoutNode::new/with_measure` → `LayoutTree`; text uses `MeasureFunc` | Measured flex result `a:(0,0,240,50) b:(240,0,60,30)`; source-verified dispatch: flex/inline-flex→flex, grid/inline-grid→grid, table→table, others→block; §2.4.4 |
| Role of `mizchi/css` | **Use only its types** `@mizchi/css/style.Style` and `@mizchi/css/values` (required by crater's `LayoutNode.style`; transitive via `crater-layout`); **do not use** its parser/selector/cascade/animation modules | Dependency minimization; §2.4.4, Appendix C |
| Text | Width measurement/drawing from BUI kit (`BUI_text_measure`/`BUI_text_vmetrics`/`BUI_raster_text*`); UAX#14 line breaking via `moonbit-community/unicode-segmentation@0.9.0` (verified working on native); inline layout built in-house (`@ui/text`) | crater's built-in text measurement is a monospace estimate (`char_width_ratio=0.5`) and cannot be used for pixel alignment |
| `Val` incremental core | **Built in-house** (lazy incremental graph isomorphic to rabbita); `Yoorkin/duplix@0.2.9` fails to compile on the current toolchain (11 errors), so it is not adopted | §2.4.7, Appendix C |
| Screenshot PNG encoding | `encode_png` from **`mizchi/image@0.5.0`** (verified passing on native) | Appendix C |
| Acceptance oracle | **Zero Rust** in repo and CI: binding/`@kit` layers use **C oracle programs** (C calls kit directly, outputting pixels/JSON for comparison; including `kit_hello`); demos use **static golden frames captured once externally** (pure PNG data + manifest) + interaction checklists + in-house fixtures | §6 |
| Build integration | `scripts/build_kit.py` (CMake, MSVC must use `/MT`) + `gen_link_config.py` writing into the `link` section of `src/moon.pkg` (`src/kit` and `src/ui/**` no longer link C libraries individually; they only depend on `@bui`) | Verified passing (§6.9) |

> **Phasing note**: **Phase 1 (do now)** = `@bui` + `@kit` (§2.1, §2.2, P0-A/P1/P2/P2.5 in §4, §5.2/§5.2b; `@kit` details in `KIT_PLAN.md`); **Phase 2 (do later, rabbita_bui)** = typed styling/layout/text/animation and `@ui`/`@html`/… (§2.3–§2.6, P0-B/P3–P7 in §4, §5.3–§5.5).

**Completed feasibility probes / research (2026-12-19)**

| Probe | Result |
|---|---|
| MoonBit native linking real `bui_kit.lib`/`bui_gpu.lib`/`bui_core.lib` | ✅ `BK_version()==600`, node round-trip, `BK_context_new + BK_render → BuiRaster` producing non-zero pixels, 3/3 tests passed |
| `FuncRef` closure callback trampoline | ✅ 2/2 passed |
| `mizchi/css@0.8.3` + `mizchi/crater-layout@0.19.3` native | ✅ Compiled and ran successfully; direct `LayoutNode` flex layout results correct (v3 uses only its types and layout, not its CSS frontend) |
| crater-layout source verification (non-runtime probe) | ✅ `dispatch` covers flex/grid/table/block; `@style.Style` has 60+ fields (display/position/inset/flex/grid/overflow/z_index/opacity/text_*/box_shadow/transform/…); `LayoutNode::with_measure` can attach a `MeasureFunc`; `Style::default()` is `display: Block`, `box_sizing: ContentBox` |
| `moonbit-community/rabbita_tui@0.1.3` API study (read-only, no dependency) | ✅ `Style` is a plain struct (`fg/bg/bold/.../width/height/padding/border/align_*/clip_*`) + builder returning a copy + `merge`; node constructors `vstack/hstack/pad/border/sized/align/place/clip/text/empty/fill/fragment`. Found its `merge` uses sentinels to detect "unset" (`Default`/-1/0), so **it cannot reset a field to 0/false** → this plan switches to sparse `Option` fields |
| Full read of `docs/c-api.md` (276 lines) | ✅ Serves as `@kit` conceptual blueprint: Hello from C, 17-line concept table, Images, Video, Screens/areas, Shell, Versioning, custom window embedding, render sinks (a separate layer) |
| Exact CSS statistics for the 27 demos | ✅ 27/27 each have 1 `const CSS` block, totaling 190,583 chars / 2,493 lines / ~1,880 rules / 109 `@keyframes` (70 distinct names); `:hover` 94, `:active` 37, `:focus`/`:disabled` 0, `transform` 298, `box-shadow` 192, `transition` 311, `animation` 140, `letter-spacing` 91, `display:grid` 6 (4 demos), `inline-block` 16, `var(--)` 78 (6 demos), `!important/@media/@import/display:none` 0 |
| `mizchi/image@0.5.0` `encode_png` (RGBA) | ✅ Passed on native |
| `moonbit-community/unicode-segmentation@0.9.0` `line_breaks` | ✅ Passed on native |
| `moonbit-community/rabbita@0.18.0` native | ✅ Compiles and runs (SSR); ❌ `internal/vdom` cannot be imported; `App::mount` is JS-only |
| External reuse of `rabbita/common` (`@common`) | ✅ Passed on native (`Mouse::new`/`client_pos`) |
| `Yoorkin/duplix@0.2.9` native | ❌ Fails to compile on current toolchain (11 errors, in its own source) |
| BUI CMake build (MSVC, `/MT`, default features) | ✅ Configure ~55s, building `bui_kit.lib` (8.5 MB) ~1.5 min |

---

## 1. Upstream Analysis

### 1.1 C Runtime and Public C API

```
┌──────────────────────────────────────────────────────────────────────────┐
│ Bindings  Python · Rust · JS/React/Svelte/Vue · C# · Go · Lua · Ruby · D │ ← none used
├──────────────────────────────────────────────────────────────────────────┤
│ kit/    C11 runtime: node tree/props/geometry · input & interaction       │
│         widget drawing · menus · animation (anim) · screen/areas/regions  │
│         image/video/sound · theme · shell · file browser · a11y           │
│         Win32/X11/Wayland/Cocoa windows                                   │
├──────────────────────────────────────────────────────────────────────────┤
│ gpu/    Software raster (default) + GPU (D3D11/D3D12/OpenGL) · text engine│
├──────────────────────────────────────────────────────────────────────────┤
│ core/   blenlib subset (C11)                                              │
└──────────────────────────────────────────────────────────────────────────┘
```

| Directory | Files | Lines | Notes |
|---|---:|---:|---|
| `kit/` | 892 | 573,772 | Includes vendored third-party code (FreeType, libjpeg-turbo, libwebp, libtiff, nanosvg, wuffs…) |
| `gpu/` | 325 | 209,417 | Raster + GPU + text |
| `core/` | 154 | 47,603 | blenlib subset |
| `features.json` | — | — | 24 features; preset runtimes `base` / `media` / `full` |

**On "whether kit supports CSS/layout" (key fact newly verified in v3)**

- `BUI_kit.h` has **no CSS, no selectors, and no flex layout**; it only has **geometry managers** for kit's own widgets: `BK_geom_set_manager(node, BK_GEOM_PACK/GRID/PLACE)` (Tk's pack/grid/place, acting on children of `frame`/`canvas`), plus structural change notifications like `BK_node_relayout`.
- The so-called "BUI supports HTML/CSS/flex/absolute positioning" lives entirely in upstream **Rust high-level `blenderui`**: its top-level src is 33,228 lines, including `style.rs` 4,391, `paint.rs` 3,728, `layout.rs` 3,665, `selector.rs` 1,949, `anim.rs` 1,919, `transition.rs` 402, and `css.rs` 592 — the CSS engine and box layout are the result of Rust-side custom code + `taffy 0.15`; the C kit knows nothing about CSS.

**Public C API inventory** (input to `scripts/gen_bindings.py`; the script parses symbols after stripping comments):

| Header | Lines | Function symbols | Main contents |
|---|---:|---:|---|
| `kit/include/BUI_kit.h` | 1,537 | **309** | 25 `typedef struct`, 29 `enum`; nodes/properties/geometry, context/input, window, host, events (26 `BK_EV_*`), canvas, custom, image, video, sound, screen/areas, tree, textarea, menu, filebrowser, shell, a11y |
| `kit/include/BUI_anim.h` | 348 | **63** | `BK_ease_*` 6, `BK_spring_*` 5, `BK_tween`, `BK_motion_*` 27, `BK_timeline_*` 5, `BK_stagger`, `BK_inertia_default`, `BK_anim_*` 17 (tick/clock/reduced motion, etc.) |
| `gpu/include/GPU_raster.h` | 489 | **76** | `BUI_raster_*` 48 (fill_rect/round_rect/circle/ellipse/line/polygon/gradient/box_shadow/shadow/text/text_run/image/effect/effect_to/mesh/triangles/clip/…), `BUI_text_*` 10, `BUI_gpu_*` 8, `BUI_texture_*` 4, `BUI_effect_*` 3, `BUI_target_create`, `BUI_image_forget`, `BUI_pixmap_read` |
| `api/bui_c_api.h` | 33 | **5** | `bui_get_version`, `bui_version_string`, `bui_set_render_sink`, `bui_get_render_sink`, `bui_set_viewport` |
| **Union** | — | **453** | No duplicate symbols across the 4 files |
| `platform/a11y/include/bui_a11y.h` | 58 | 8 | **Excluded**: C ABI of the Rust adapter (`platform/a11y`, AccessKit); comment states "Only the kit calls it" |

`BUI_kit.h` function groups (partial): `BK_window` 29, `BK_node` 24, `BK_video` 23, `BK_tree` 21, `BK_imbuf` 14, `BK_theme` 13, `BK_image` 12, `BK_set_*` 12, `BK_textarea` 10, `BK_sound` 10, `BK_context` 9, `BK_canvas` 7, `BK_ramp` 6, `BK_custom` 6, `BK_a11y` 5, `BK_area` 5, `BK_role/icon/tray/shell/menu/popup/scroll/undo/focus/clipboard/file/…`.

**C mechanisms that must be thoroughly understood** (relied upon by bindings, `@kit`, and `@ui`):

- **Properties + geometry management**: `BK_node_new(type)`, `BK_set_num/str/color/strs`, `BK_get_*`, `BK_geom_set_manager(PACK/GRID/PLACE)`, `BK_geom_set`; 40 public node types (`frame column row grid box panel tabs sidetabs scroll scrollbar label separator progress button toggle checkbox radio decorator text search hotkey number slider dropdown enum swatch popover menubutton menubar list tree gridview canvas textarea image ramp curve normal histogram custom`) + 57 implementation-registered `bk_cls_*` classes (including `screen`/`filebrowser`/`sidebar`/`split`/`picker`, etc.). `"set_value"` sets a value and notifies; the `"events"` property enables raw events.
- **Host callbacks**: `BKHost{data, request, set_cursor, warp, clipboard_get, clipboard_set, schedule, emit}`; `BKWindowCallbacks{on_timer,on_close,on_frame,on_focus,hit_test}`; `emit(data,node,kind,ref,a,b)` carries 26 `BK_EV_*` kinds (`ref` is a C string, `BKA11yRequest*`, or arbitrary pointer depending on kind).
- **Input injection**: `BK_press/release/motion/cancel/wheel/scroll/scroll_px/key/key_release/button/context_menu/touch/magnify/rotate/ime_event`; `BK_render(ctx, raster, w, h, full)` returns the number of redrawn regions (0 = no change); `BK_configure(ctx, w, h)` only reports the new size without drawing.
- **Canvas display list**: 11 `BKCanvasItem` types: `RECT/OVAL/LINE/POLYGON/TEXT/ARC/IMAGE/ROUNDRECT/EFFECT/PASS/SHADOW`; `BK_canvas_set_item/add_item/put_item/truncate/delete/raise`. **Ownership differences**: `rgba/floats` are copied; `family`, `imbuf`, and `video` are borrowed pointers, so the host object must outlive the item.
- **Custom nodes**: `BKCustomClass{event,frame,draw,free,natural_w,natural_h}` + `BK_custom_set/request_frame/set_cursor/set_touch/has_focus`; 12 `BKCustomEvent` kinds (press/release/motion/leave/wheel/key/keyup/focus/blur/touch/magnify/rotate). **This is the hosting landing point for the high-level UI renderer.**
- **GPU effects**: `BUI_effect_create(name, source, n_inputs, n_floats)` (GLSL, entry point `vec4 effect(vec2 p)`), `BUI_effect_error/free`; `BUI_texture_*`, `BUI_target_create`, `BUI_raster_effect`/`effect_to`, `BUI_raster_mesh`; `BK_ITEM_EFFECT`/`BK_ITEM_PASS`. Falls back to drawing a fallback when there is no GPU or compilation fails.
- **Text**: `BUI_text_measure` (measure width), `BUI_text_vmetrics` (ascent/descent/gap), `BUI_raster_text`/`text_run`, `BUI_text_add_font`/`text_run_mask`; canvas `TEXT` item `text_flags` are only `BOLD|ITALIC|UNDERLINE`.
- **Embedding seam**: kit always draws into a `BuiRaster` (software raster or D3D11/12/OpenGL instance). `BK_render(ctx, raster, w, h, full)` + `BK_press/BK_motion/BK_key…` is enough to embed kit into your own window/framework; `@ui`'s host takes this path. The **render sinks in `api/bui_c_api.h` are a separate layer** (immediate-mode GPU seam, used by Qt/SVG recorders) and kit widgets do not go through them.
- **Blender screens**: `screen` nodes + `BK_area_split/join/dock/swap/close`, `BK_EV_AREA/MOVE/RESIZE`, `"layout"` JSON save/restore.
- **Versioning risk**: Before 1.0 the C API can add or remove symbols in any version ("C API changes" in `CHANGELOG.md`); must pin the commit, run scripted coverage checks, and assert ABI at compile time.

### 1.2 Rust Bindings (Subject of Analysis, Not Part of the Build)

- **Two-layer structure**: `blenderui-sys` (5 files / 1,126 lines: 1:1 `unsafe extern` + `build.rs` calling CMake to build `bui_kit/bui_gpu/bui_core` and reading `features.json` to map features) + `blenderui` (src 81 files / 43,040 lines: HTML/CSS/taffy layout/events/animation/`ShaderEffect`/`Painter`/screen/components; tests 77 files / 12,530 lines; 375 `#[test]` in the crate).
- **Ideas worth borrowing** (without copying code or introducing Rust):
  1. Isolate unsafe boundaries in one place (Rust uses a `-sys` crate; we use **private `extern` inside the root package + `wrapper.c`**, guarded by CI policy scripts + review);
  2. Read `features.json` to drive CMake feature switches (same source as `blenderui-sys/build.rs`);
  3. Make test entry points first-class (headless + simulated input + screenshots);
  4. Use golden frames from upstream C demos for visual regression (demos come with `--screenshot/--storyboard/--frames` conventions).
- **Not copied directly**: gpui-style builders (`.div().flex().gap_2()`), hooks/Entity, `rsx!`, Tailwind, Rust golden runner, Rust bridge; **nor its CSS engine** (the bulk of the 33k lines in style/paint/layout/selector/anim — replaced by typed Style + crater-layout + custom drawing, see §2.4.1).

### 1.3 Demos (Migration Targets)

| Item | Value |
|---|---|
| demos | **27** (`demos/src/bin/*.rs`, 23,315 lines) + 9 shared modules (784 lines) = **24,099 lines** |
| Dependencies | `blenderui` (high-level) + `png`; 22 have `--storyboard`; `--screenshot`/`--frames`/`--size` |
| Styling | **27/27 demos each have 1 `const CSS` block** (total 190,583 chars / 2,493 lines / ~1,880 rules; longest `tasks.rs` 238 lines, shortest `gambit.rs` 4 lines); **109 `@keyframes`** (70 distinct names) |
| High-frequency capabilities | `.class()` 1,319 times, `div()` 1,233 times, `cx.listener` 359 times, animations 435 occurrences / 22 files, `Fx` GLSL 14 files (19 `effect(vec2` entry points), `Painter` 14 files, screen/areas 8 files, input/select/textarea 9 files, `backdrop`/`filter` 12 files |
| Style details | `transform` 298, `transition` 311, `border-radius` 273, `animation` 140, `box-shadow` 192, `:hover` 94 (23 demos), `:active` 37 (17), `letter-spacing` 91, `var(--)` 78 (6 demos), `inline-block` 16, `display:block` 20, `display:grid` 6 (4 demos), `backdrop-filter` 7, `filter` 12, `clip-path` 18, `::before/::after` 4/4, `attr selector` 13; **no** `:focus`, `:disabled`, `!important`, `@media`, `@import`, `display:none` |
| Unused | `rsx!`, `css!`, `tw!`, Tailwind, hooks, component macros, `.style()` inline |

Three categories of demos and their demands on the MoonBit high-level layer:
1. **Styling + animation + shaders** (shaders/glass/aero/hud/y2k/ascii/dream/intro/failed/velvet/phantom…): `@html` DSL + typed `Style` + `Keyframes/Transition` + native `Fx`/`Painter` extensions;
2. **Motion / gestures / timelines** (morning/tasks/editor/clock/headphones…): animation/spring/timeline and pointer events;
3. **Blender suite** (bui_mail/chat/calendar/files/notes/timer/writer/sheet): real Blender widgets (drag numbers, dropdowns, color pickers, text editing, panels, screen splitting) — requires **native kit widget islands** and `screen/areas` extensions (`@kit` exposes these capabilities directly).

---

## 2. Overall Architecture

```
                           ┌──────────────────────────────────────────────┐
   demos (TEA, rabbita style)│ Model / Msg / update / view(Val[Html])       │
                           │ Styles: @style.Style builder (no CSS strings)│
                           └───────────────┬──────────────────────────────┘
                                           ▼
  @ui  App/Val/Cmd/Emit/Sub  ──►  VNode tree (node.style : Style, events, children) ──► reconcile(diff)
                                           │
                 ┌─────────────────────────┼───────────────────────────────────┐
                 ▼                         ▼                                   ▼
   @style: resolve ComputedStyle  @crater-layout (LayoutNode/LayoutTree)     Display list (layers/compositing/text)
   Theme → inherit → base style → to_crater_style(ComputedStyle)            ComposedStyle + layout rects
   states (hover/active/focus/…) + text MeasureFunc → calculate_layout
   → animations (Transition/Keyframes) overlay → per-node absolute rect
                 └─────────────────────────┬───────────────────────────────────┘
                                           ▼
                       @kit (directly usable low-level package, aligned with docs/c-api.md concepts)
                       Node/Context/Host/Window/Raster/Custom/Canvas/Text/Event/…
                                           ▼
                       @bui (root binding package: 453/453 C API 1:1 + private extern + wrapper.c)
                                           ▼
                       C kit (window / events / raster / GPU / custom / screen / …)
```

Input loop: kit `custom` node event → `@bui` callback (token dispatch) → `@kit.CustomEvent` → `@ui` host hit testing/event bubbling → invoke handler (returns `Cmd`) → `Emit(Msg)` enqueued → `update` → state written → `Val` invalidated → schedule flush (next frame / immediate).

### 2.1 Root Binding Package `bui` (`@bui`, 453/453)

- **Package structure**: `src/` is the package `justjavac/bui` (root package, alias `@bui`); **all 453 C APIs live in this single package**, with bindings no longer split into separate binding packages per module. It targets **coverage, traceability, testing, and reconciliation against C oracles**: 1:1, no high-level sugar; both `@kit` and `@ui` sit above it.
- **File organization** (multiple files in the same package, internal organization only):
  - `ffi_*.mbt`: private `extern "c"` declarations (split by domain: core/types/constants/node/context/window/raster/canvas/effect/anim/image/video/sound/screen/tree/textarea/menu/filebrowser/shell/custom/a11y/c_api).
  - `wrapper_*.c` (same directory, all listed in `native-stub`): C wrappers normalizing the ABI per domain; directly `#include "BUI_kit.h"`, `"BUI_anim.h"`, `"GPU_raster.h"`, `"bui_c_api.h"`.
  - `*.mbt`: handle types and 453 public functions (`Node`, `Context`, `Window`, `Raster`, `CanvasItem`, `Effect`, `Texture`, `RenderTarget`, `Ease`/`Spring`/`Motion`/`Timeline`, `ImBuf`, `Anim`, `Video`, `Sound`, `Screen`/`Area`, `Tree`, `TextArea`, `Menu`, `FileBrowser`, `Shell`, `Tray`, `A11y`, `GpuSink` …); naming rule: `BK_node_new` → `@bui.node_new`, `BUI_raster_fill_rect` → `@bui.raster_fill_rect`, one-to-one and script-reconcilable.
  - `*_test.mbt`, `README.mbt.md`.
- **Coverage target**: 453/453 function symbols, each with a public MoonBit counterpart (function or method); mapping table in `docs/api-coverage.md` (generated by script); all structs mirrored (`BKHost`, `BKCanvasItem`, `BKMenuSpec`, `BKImageInfo`, `BKImageStats`, `BKRowIcon`, `BKTreeItem`, `BKTextSpan`, `BKCustomClass`, `BKCustomEvent`, `BKA11yNode`, `BKA11yRequest`, `BKWindowCallbacks`, `BKShellCallbacks`, `BKTray*`, `BKEase`, `BKSpring`, `BKInertia`, `BKTrack`, `BKMotionVars`, `BKStagger` …); all enums/constants generated.
- **API style** (illustrative, 1:1, no sugar at this layer):

```moonbit
let root = @bui.node_new("frame")
@bui.set_num(root, "padding", 8.0)
let btn = @bui.node_new("button")
@bui.set_str(btn, "text", "Apply")
@bui.node_add(root, btn, -1)
@bui.geom_set_manager(btn, @bui.GEOM_PACK)
let ctx = @bui.context_new(root)
let n = @bui.node_child_count(root) // 1
_ = ctx
```

> The low-level API for everyday direct use is in `@kit` (§2.2): same capabilities, typed, with docs and examples; `@bui` retains the 1:1 surface for completeness, debugging, and upgrade reconciliation.

- **FFI boundary rules** (details in §7.2):
  1. **Strings**: uniformly cross as UTF-8 + NUL `Bytes` (MoonBit side `@utf8.encode` then append 0; C→MoonBit copies the length inside the wrapper and returns `Bytes`, decoded on MoonBit side); inputs containing NUL are rejected at the boundary.
  2. **Handles**: `Node/Context/Window/Raster/ImBuf/Anim/Video/Sound/Tree/Tray/...` are all external objects (`moonbit_make_external_object` + finalizer), with idempotent explicit `close()/free()`; wrapper types do not expose raw pointers.
  3. **Callbacks**: one global `FuncRef` trampoline + `moonbit_incref` root reference + integer token registry (`Map[Int, Handler]`); `BKHost.data`, `BKWindowCallbacks` user data, `BKCustomClass.data`, `BK_set_ref_hooks`, etc. all pass tokens; invalidated on unregister/free; no reentrant freeing inside C callbacks — use a unified deferred queue.
  4. **Borrowed pointers** (`BKCanvasItem.family/imbuf/video`, `BK_node_set_imbuf`, `BUI_raster_image`, etc.): MoonBit wrapper types hold ownership of the borrowed object (recording dependencies) and keep it alive while C may still reference it (`moonbit_incref` or explicit `keep_alive` list).
  5. **Struct mirrors**: `_Static_assert(sizeof/offsetof)` for every mirrored struct in `wrapper_*.c`; enum constants generated from C headers by `gen_bindings.py`, never hand-copied.
  6. **Errors**: `int` return values normalized to `Result[T, BuiError]`/`Option[T]` or error code enums; text errors like `BK_theme_error` and `BK_effect_error` converted to `String`; wrappers never `abort/longjmp`.
  7. **Integer widths**: range-check before `Int → c_int`; floating-point fields like coordinates/sizes use `Float/Double` without silent truncation.
- **Build integration**:
  - `third_party/bui/`: allowlist-pruned upstream snapshot (`core/ types/ gpu/ compat/ ui/[not compiled] kit/ api/` + top-level `CMakeLists.txt`, `features.cmake`, `features.json`, `LICENSE`, `THIRD_PARTY_NOTICES.md`, `CHANGELOG.md`); **excludes** `bindings/`, `platform/`, `demos/`, `website/`, etc. (upstream `.rs` files do not enter the repo).
  - `scripts/sync_upstream.py`: fetch pinned commit → copy per allowlist → write `upstream.lock` (commit, sha256 of each header); `--check` performs read-only validation.
  - `scripts/build_kit.py --profile base|media|full` (default `full`, matching runtimes in `features.json`): CMake configure + build static libraries; MSVC must use `-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded` (tested: `/MD` causes 60+ unresolved `__imp_*`); common options `-DBUI_BUILD_TESTS=OFF -DBUI_BUILD_EXAMPLES=OFF -DBUI_BUILD_PYTHON_BINDINGS=OFF -DBUI_BUILD_UI=OFF -DBUI_BUILD_QT_BACKEND=OFF -DBUI_A11Y=OFF -DBUI_BUILD_IMGUI=OFF`; feature switches read from `features.json`.
  - `scripts/gen_link_config.py`: generates the `link` section of `src/moon.pkg` (tested form: `stub-cc-flags: "/utf-8 /I…/kit/include /I…/gpu/include /I…/core/include"`; `cc-link-flags: "…/bui_kit.lib …/bui_gpu.lib …/bui_core.lib user32.lib gdi32.lib imm32.lib"`; Linux uses `-L -l` + `-lm -lpthread -ldl`). CI verifies regeneration produces no diff. Only the root package links C libraries; `src/kit` and `src/ui/**` link transitively via `import { "justjavac/bui" @bui }`.

### 2.2 Low-Level Package `bui/kit` (`@kit`, Directly Usable, Lower-Level)

> **For the detailed development plan see the standalone file [`KIT_PLAN.md`](KIT_PLAN.md)** (module-level APIs, event/callback model, examples, testing and acceptance, milestones M0–M7, C symbol → module allocation table, risks K-R1..K-R10). This section keeps only architectural positioning and interface highlights; if the two disagree, `KIT_PLAN.md` prevails and this section is updated accordingly. This package is the core deliverable of **Phase 1**.

#### 2.2.1 Positioning and Reference Value of `docs/c-api.md`

**Conclusion: high reference value, but it is a "user manual", not the final authority on signatures/ownership.**

| Use | How to use it |
|---|---|
| Conceptual blueprint | c-api.md's 17-line concept table (Nodes / Properties / Geometry / Context / Host / Events / Windows / GPU rendering / Theme / Text / Raster alpha / Specialised / Custom nodes / File browser / Accessibility / Meshes and textures / GPU effects) + sections (Hello from C, Images, Video, Screens/areas, Shell, Versioning, Showing the kit in your own window, Render sinks) directly become `@kit`'s **concept coverage matrix** (acceptance K12) |
| User journey / examples | Port the `Hello from C` program 1:1 to `src/examples/kit_hello` (MoonBit) and compare headless output pixel-identical against the C oracle (K13) |
| Operational semantics | `BK_render` returns number of redrawn regions (0 = no change); `BK_configure` only reports size without drawing; `BK_cancel` (cancels press on focus loss); `"set_value"` sets value and notifies; `"events"` yields raw events; custom node touch modes; background image decoding + `BK_image_poll`/`BK_image_set_notify`; `BK_image_exit` cleanup; GIF/WebP auto-play and `BK_anim_*` manual stepping; video audio thread and `BK_video_free` semantics; version macros and no API stability promise before 1.0; the "kit always draws into BuiRaster" embedding seam (= `@ui` host path); render sinks belong to another layer (kit widgets do not use them) |
| Node type inventory | The **40** public node types listed in the doc (`frame column row grid box panel tabs sidetabs scroll scrollbar label separator progress button toggle checkbox radio decorator text search hotkey number slider dropdown enum swatch popover menubutton menubar list tree gridview canvas textarea image ramp curve normal histogram custom`) → `@kit.NodeKind` enum (+ `Raw(String)` for future compatibility); kit implementation actually registers **57 classes** (`bk_cls_*` in `kit/intern/kit_intern.h`, including internal classes such as `split/sidebar/menu/pie/picker/eyedropper/nodeeditor/filelist/fsmenu/meter/hsv_*`; full list written to `docs/kit-coverage.md`) |
| Boundaries / limitations | Only 276 lines, covering common usage, **not all 453 functions** (`@bui` is the complete one); version notes lag behind (doc says `"0.5.1" today`, pin is v0.6.0) → versions follow `BUI_KIT_VERSION*` macros in `BUI_kit.h` and `CHANGELOG.md`; specific signatures/ownership/thread constraints follow per-function header comments |
| License | Upstream docs are GPL-3.0-or-later: **do not copy** whole passages into this repo; `src/kit/README.mbt.md` is rewritten in our own words + MoonBit examples |

#### 2.2.2 Three-Layer Relationship and Boundary Rules

```
@ui / @html / @cmd / @sub / @ext      High level: rabbita alignment + typed Style + crater-layout + custom drawing
        │  imports only @kit (exceptions require allowlist)
        ▼
@kit                                  Directly usable low level: aligned with c-api.md concepts (Node/Context/Host/Window/Raster/…)
        │  imports only @bui
        ▼
@bui                                  Root binding package: 453/453 C API 1:1 (+ private extern/wrapper.c)
        ▼
C kit
```

- `@kit` is **not** a second copy of the 453 functions: it is a **thin, complete**, hand-written low-level API organized by c-api.md concepts (covering all API domains), where every public function calls the corresponding `@bui` binding; `@bui` holds function-by-function 1:1 (K3 coverage counts only `@bui`; `@kit` is measured by the K12 concept matrix).
- `@kit` does **not** do CSS/selectors/flex/HTML/rabbita/Val: layout uses kit's built-in geometry managers (pack/grid/place) or caller-computed coordinates; drawing uses kit nodes/widgets/canvas/custom. It targets "**writing native tool UIs directly with kit** (Blender look and feel: ready-made widgets, themes, menus, tree, textarea, screen splitting)" and "**serving as the foundation for `@ui`**".
- `@ui` does not import `@bui` directly (`src/ui/**` imports only `@kit`; anything missing is added to `@kit`); the root package must not import `@kit`; `@kit` public APIs contain no raw pointers, `extern "c"`, or tokens (those stay in `@bui`).

#### 2.2.3 Package Structure and Module Inventory (`src/kit/`, `moon.pkg` imports only `"justjavac/bui" @bui`)

| Module | Corresponding c-api.md / C API | Main contents |
|---|---|---|
| `node.mbt` | Nodes / Properties / Geometry | `Node` (opaque handle, idempotent explicit `free()` + finalizer), `NodeKind`, `set_num/set_str/set_color/set_strs`, `get_num/get_str/get_color/get_strs`, `set_value` (= `"set_value"` notifying variant), `add/insert(index)/remove/child_count/child/parent/rect/natural/invalidate/relayout`, `GeomManager::{Pack,Grid,Place}`, `geom_set_manager/geom_set/frame_grid_weight` |
| `context.mbt` | Context | `Context::new(root)`, `render(raster, w, h, full) -> Int` (redraw region count), `configure(w, h)`, `press/release/motion/cancel/wheel/scroll/scroll_px/key/key_release/button/context_menu/touch/magnify/rotate/ime_event/ime_state`, `focus_node`, `undo/redo`, clipboard |
| `host.mbt` `event.mbt` | Host / Events | `Host::new(request=, set_cursor=, warp=, clipboard_get=, clipboard_set=, schedule=, emit=)` (all optional); `Event{ node, kind : EventKind, ref : EventRef, a, b }`, `EventKind` (26 `BK_EV_*`), `EventRef::{None, Str(String), Raw(Int)}` (decodes `ref` by kind), `from_touch()` (`BK_FROM_TOUCH`) |
| `window.mbt` | Windows / GPU rendering | `window_supported()`; `Window::new(ctx, title, w, h)`, `show/close/is_open/set_title/set_size/get_size/raster/free/set_gpu/gpu/frames/render_now/timer/cancel_timer/request_frame/wm(key, a, b)/wm_get/set_callbacks/set_progress`; callbacks `WindowCallbacks{on_timer,on_close,on_frame,on_focus,hit_test}`; global free functions `run_event_loop()/pump()/quit()/set_stop_check()/wake_init()/wake()/set_keep_alive()`; `gpu_set_default/api/adapter` (`GPU_API_D3D12`, `GPU_ADAPTER_HIGH_PERFORMANCE`) |
| `raster.mbt` `text.mbt` | Raster alpha / Text / `GPU_raster.h` | `Raster::new/clear/pixels/set_alpha/width/height/free` + immediate drawing `fill_rect/round_rect/circle/ellipse/line/polygon/gradient/box_shadow/shadow/text/text_run/image/effect/effect_to/mesh/triangles/clip/begin_frame/end_frame`; `text_measure(text, family, size, flags) -> Double`, `text_vmetrics(family, flags)`, `text_add_font(family, flags, data)`, `text_font_dir(i)`, `FontFlags` (BOLD/ITALIC/UNDERLINE/HAN_JA/HAN_KO) |
| `theme.mbt` | Theme | `set_theme(name)/theme_name()/theme_color(key)`, `theme_load_file/theme_load_json` (+ `theme_error()`), `theme_set_color/theme_set_num`, `set_font_size/set_scale/set_text_shadow` |
| `canvas.mbt` | Specialised (Canvas display list) | 11 type constructors for `CanvasItem` (rect/oval/line/polygon/text/arc/image/roundrect/effect/pass/shadow), `canvas_set_item/add_item/put_item/truncate/delete/raise`; lifetimes of borrowed fields (`family/imbuf/video`) recorded at the type level |
| `custom.mbt` | Custom nodes | `CustomClass::new(event=, frame=, draw=, free=, natural_w=, natural_h=)`, `attach(node)`, `request_frame(node, ms)`, `set_cursor(node, cursor)`, `set_touch(node, TouchMode::{Scroll,Pointer,Raw})`, `has_focus`, `node_context`; `CustomEvent` (12 kinds: press/release/motion/leave/wheel/key/keyup/focus/blur/touch/magnify/rotate) and field accessors |
| `image.mbt` | Images | `image_probe(data) -> ImageInfo?`, `image_decode(data, w, h) -> ImBuf` (`size()/pixels(frame)/frame_count()/free()`, premultiplied `0xAARRGGBB`), `set_image_source(node, src, fit)`, `image_set_budget/poll/exit/set_notify`, `anim_open/next`, `node_set_image_frame`, `Fit::{Contain,Cover,…}` |
| `video.mbt` | Video | `Video::new(path)/set_loop/set_controls/set_listener/seek/set_rate/set_muted/set_volume/set_audio_effects/texture(w, h)/free`, `node_set_video(node, v, fit)`, `video_backends()`, `VideoState` enum |
| `sound.mbt` | `BK_sound_*` | Low-level sound playback wrapper (10 functions, corresponding to `@bui.sound_*`) |
| `screen.mbt` | Screens, areas and regions | `area_split/join/dock/swap/close`, `AreaEvent` (`BK_EV_AREA`/`BK_AREA_NEW/CLOSE/WINDOW`), `AreaDock` enum, region property helpers (`region/size/hidden/side/overlap/resizable/maxsize/hotkey`), `screen_layout_json()`/`set_layout_json` |
| `tree.mbt` `textarea.mbt` `menu.mbt` `filebrowser.mbt` | Specialised / File browser | `Tree` (`BK_tree_*` 21 functions), `TextArea` (`BK_textarea_*` 10 functions), `open_menu/open_pie`, `MenuSpec`/`MenuItem`, `FileBrowser` (properties of `filebrowser` node and `state/result` reads), `file_dialog(...) -> Array[String]` |
| `shell.mbt` | Tray icons… recent files | `Tray::new(icon, tooltip)/set_menu`, `notify(title, body)`, `window_set_progress`, `shell_add_recent`, `shell_features()`, `ShellCallbacks`, `ProgressState` |
| `a11y.mbt` | Accessibility | `a11y_supported/wanted`, `a11y_set_subtree(node, nodes)`, `a11y_tree`, `a11y_action`, `A11yNode`, `Role`, `A11yRequest` |
| `gpu.mbt` `effect.mbt` | Meshes and textures / GPU effects | `Texture::new/update/free`, `raster_mesh(vertices, indices, …)`, `Effect::new(name, source, n_inputs, n_floats)` (`id > 0`), `error()/free()`, `raster_effect`; `Target`/`RenderTarget` |
| `anim.mbt` | `BUI_anim.h` (63) | `Ease` (6)/`Spring` (5)/`Tween`/`Motion` (27)/`Timeline` (5)/`Stagger`/`Inertia` + `BK_anim_*` (17: clock/tick/reduced motion/host clock/…); implemented per `KIT_PLAN.md` M6 |
| `version.mbt` | Versioning and stability | `version() -> Int`, `version_string() -> String`, `KIT_VERSION` constant, `require_version(major, minor, patch) -> Result[Unit, String]` (compares `BK_version()` against header macro values at runtime, matching the version check example in c-api.md) |
| `README.mbt.md` + `src/examples/kit_*` | Hello from C / Showing the kit in your own window | Concept explanations (original prose) + runnable examples; `kit_hello` against C oracle; `kit_headless` outputs PNG; `kit_gallery` widgets + geometry managers; `kit_canvas`/`kit_custom`/`kit_screen` |

> **Not placed in `@kit` main API**: render sinks from `api/bui_c_api.h` (5 functions) — c-api.md explicitly states it is another layer (immediate-mode GPU seam), not kit's drawing path; these 5 functions are already bound in `@bui` and pass K3, and `docs/kit-coverage.md` labels them "another layer, directly usable via `@bui`".

#### 2.2.4 API Shape (MoonBit Counterpart of `Hello from C`, Illustrative)

```moonbit
fn hello() -> Unit {
  let root = @kit.Node::new(NodeKind::Frame)
  root.set_num("padding", 8.0)

  let size = @kit.Node::new(NodeKind::Slider)      // same as C: BK_node_new("slider")
  size.set_str("label", "Size")
  size.set_num("min", 0.0)
  size.set_num("max", 10.0)
  size.set_num("value", 2.5)
  root.add(size)                                   // same as C: BK_node_add(root, size, -1)
  size.geom_set_manager(GeomManager::Pack)         // Tk's packer
  size.geom_set("fill", 1.0)

  let apply = @kit.Node::new(NodeKind::Button)
  apply.set_str("text", "Apply")
  root.add(apply)
  apply.geom_set_manager(GeomManager::Pack)
  apply.geom_set("fill", 1.0)
  apply.geom_set("pady0", 6.0)

  let ctx = @kit.Context::new(root)
  ctx.set_host(@kit.Host::new(emit=fn(ev : @kit.Event) {
    if ev.kind == @kit.EventKind::Click {
      println(ev.node.get_str("text").unwrap_or(""))
    }
  }))

  if @kit.window_supported() {                     // Win32 / X11 / Cocoa
    let win = @kit.Window::new(ctx, "BUI from MoonBit", 320, 120)
    win.show()
    @kit.run_event_loop()
  } else {                                         // headless: draw into raster
    let raster = @kit.Raster::new(320, 120)
    ignore(ctx.render(raster, 320, 120, full=true))
  }
}
```

Names correspond one-to-one with C (`node_new`→`Node::new`, `set_num`, `geom_set_manager`, `context_new`→`Context::new`, `window_new`→`Window::new`, `window_run`→`run_event_loop`…), so reading c-api.md / `BUI_kit.h` allows side-by-side comparison; every public item in `@kit` documents its corresponding C symbol and ownership rules.

#### 2.2.5 Design Highlights

- **Handles and ownership**: `@kit` types opaquely wrap `@bui` handles (zero-copy, `.raw()` can drop down to `@bui` for debugging); `Node.free()`/`Context.free()`/`Window.free()`… explicit frees are idempotent; finalizers as backstop; `node.remove(child)` only detaches without freeing; `node_free(root)` frees the entire subtree (consistent with C semantics and documented).
- **Event decoding**: `EventKind` covers all 26 `BK_EV_*`; `ref` is decoded by kind (C strings for menus/hotkeys, etc. → `EventRef::Str`; unknown/internal pointers → `EventRef::Raw` for debugging only, no dereferencing exposed); the 12 `CustomEvent` kinds form their own type with field names aligned with `BKCustomEvent` (`kind/x/y/button/mods/key/text/delta/scale/angle/...`); `mods` provides helpers such as `from_touch()`.
- **Callbacks**: MoonBit closures for `Host`/`WindowCallbacks`/`CustomClass` are bridged via `@bui`'s trampoline + token registry; closures are `moonbit_incref`'d until `set_host` replacement / handle free / `detach`; no reentrant freeing inside C callbacks (deferred queue); unknown tokens are safely dropped and counted (tests assert 0).
- **Return value semantics**: `render` returns redraw region count; `int` booleans → `Bool`; failure/absence → `Option`/`Result`; `theme_error`/`effect_error`/window failures → error text.
- **Borrowing and lifetimes**: borrowed pointers `family/imbuf/video` in `CanvasItem`, `Video` attached to nodes, etc. are kept alive past C usage by `@kit` types holding references/`keep_alive`; timing of `image_exit()`/`video_free()` is documented and tested per c-api.md.
- **Versioning**: `require_version(0, 6, 0)`; `docs/kit-coverage.md` records the C symbol source, `@kit` entry point, and test/example names for each concept.

### 2.3 High-Level API: Aligned with rabbita 0.18.0

#### 2.3.1 Inventory of Rabbita's Public Surface (Alignment Target)

| Package | Key public surface | Size |
|---|---|---|
| `rabbita` (core) | `App` (`new`, `mount`, `hydrate`, `render`); `Val[A]` (`constant/map/map2..9/view/view2..9/switch/switch_by/enumerate/enumerate_by/assoc/assoc_by`); `create_pure_state`, `create_state`, `create_state_with_init`, `create_state_with_input`, `create_variable`, `create_resource`, `elmish`; `batch/delay/effect/perform/attempt/none`; `Status[T]`, `Resource[T]`; re-exports `Cmd/Emit/Html/Enumerate` | `pkg.generated.mbti` 115 lines |
| `rabbita/html` | `Html` (`render_to_string/to_virtual_dom/from_vnode/to_children`), `Attrs` (239 methods, including 38 `on_*` events), `Target/Scope/InputType`, `IsChildren` (String/Array[Html]/Map/…); **122 top-level functions = 117 element constructors + `text/fragment/node/memo/memo_by`**; `<style>` is named `style_tag` | mbti 568 lines |
| `rabbita/cmd` | `Cmd`, `Emit[Msg]((Msg) -> Cmd)` + `Emit::map`, `none`, `batch`, `delay`, `effect`, `perform`, `attempt`, `EffectKind(Immediately/AfterRender)`, `custom_cmd`, `Scheduler/Context` trait, `Injector`, `extenum Extension` | — |
| `rabbita/sub` | `Sub`, `none`, `batch`, `every`, `on_animation_frame`, `on_key_down/up`, `on_mouse_move`, `on_resize`, `on_scroll`, `on_visibility_change`, `on_url_changed/request`, `custom_sub`, `Scope`, `RunningSub` | — |
| `rabbita/common` | `Mouse{client_pos, offset_pos, screen_pos}`, `Keyboard{key,code,alt_key,ctrl_key,shift_key,meta_key,is_composing,repeat,location}`, `Scroll{offset_pos,width,height}`, `Viewport{width,height}`, `Pos{x,y}`, `Id/InstId`, `trait Enumerate` | Depends only on core/debug + internal/key |

rabbita's styling convention (for comparison only; **we do not adopt it**): `class? : String` (space-separated class names); `style? : Array[String]` (each item `"prop: value"`, joined by `;`); `<style>` element `style_tag`. **This plan changes it to**: `style? : @style.Style` (typed, see §2.4); `class? : String` is kept only as an identifier (test/debug/accessibility anchor) and carries no styling; `style_tag` is not provided. Other event parameters match rabbita: `on_click? : Cmd` (`emit(msg)` returns `Cmd`); `on_mousedown/on_mouseup? : Emit[Mouse]`, `on_scroll? : Emit[Scroll]`, `on_keydown/on_keyup? : Emit[Keyboard]`, `on_input/on_change? : Emit[String]`, `on_submit? : Cmd`, `on_close? : Emit[String]`, `on_cancel? : Cmd`.

#### 2.3.2 Why We Cannot Directly Depend on the rabbita Runtime (Measured)

1. `moonbit-community/rabbita/internal/vdom` is rejected for import by `internal` visibility rules (`E4192`); we cannot get `VNode/Props` types or traverse the `Html` tree;
2. `Val[A]` is an opaque single-field struct (`struct Val[A](@duplix.Node[A])`) whose value cannot be extracted externally; it can only be driven via `App`/internal `Host`;
3. `App::mount` is tagged `#cfg(target="js")`; non-JS targets only have async SSR `App::render` (which outputs an HTML string);
4. `html` event handlers on non-JS targets have type `(Unit, &@cmd.Scheduler) -> Unit`, and `Cmd` is a runtime-private enum that external schedulers cannot execute;
5. `@runtime.Host` is an internal package with no public "custom host" extension point.

**The only thing directly reused is `rabbita/common`** (pure data types; verified that external modules can import it on native and use `Mouse::new/client_pos`), as the event type source for `@common`, ensuring `Mouse/Keyboard/Scroll/Viewport/Pos` types are identical to rabbita's. Everything else is mirrored by our own implementation.

#### 2.3.3 Package Layout and Symbol Mapping

| rabbita 0.18.0 | This plan's package (alias) | Mapping approach |
|---|---|---|
| `moonbit-community/rabbita` (`@rabbita`) | `justjavac/bui/ui` (`@ui`) | Same-name types and functions: `App/Val/Status/Resource/new/elmish/create_pure_state/create_state/create_state_with_init/create_state_with_input/create_variable/create_resource/batch/delay/effect/perform/attempt/none` + full `Val::*` set; re-exports `Cmd/Emit/Html/Enumerate` and `@style`'s `Style`/`ComputedStyle`/enums |
| `rabbita/cmd` (`@cmd`) | `justjavac/bui/ui/cmd` (`@cmd`) | Same names: `Cmd`, `Emit[Msg]` + `Emit::map`, `none/batch/delay/effect/perform/attempt`, `EffectKind`, `immediately/after_render`, `custom_cmd`, `Scheduler/Context` trait, `extenum Extension` (appending native extension ops) |
| `rabbita/sub` (`@sub`) | `justjavac/bui/ui/sub` (`@sub`) | Same names: `Sub`, `none/batch/every/on_animation_frame/on_key_down/on_key_up/on_mouse_move/on_resize/on_scroll/on_visibility_change/custom_sub/Scope/RunningSub`; drops the two URL items; adds native subscriptions such as `on_close` |
| `rabbita/common` (`@common`) | Reuses `moonbit-community/rabbita/common@0.18.0`; `bui/ui/common` re-exports only | Types completely identical |
| `rabbita/html` (`@html`) | `justjavac/bui/ui/html` (`@html`) | Same names: `Html`, `Attrs`, `Target/Scope/InputType`, `IsChildren`, `text/fragment/node/memo/memo_by/nothing`, 117 element constructors (same names, same positional params, same named params); **`style? : @style.Style`** (rabbita uses `Array[String]`); `class? : String` for identification only; `style_tag` not provided; **new** native event parameters (see §2.3.5) |
| (none) | **`justjavac/bui/ui/style` (`@style`, leaf package)** | Typed styling: `Style` (sparse patch + builder + `merge`), `ComputedStyle`, `Theme`, `Color`/`Edge`/`Dim`/`Border`/`Paint`/`Shadow`/`Transform`/`Filter`/…, `Keyframes`/`Transition`/`Animation`/`Ease`; depended on by `@html`, `@ui`, `@ext`, and re-exported by `@ui` |
| `rabbita/svg` | Deferred (unused by demos) | Optional `bui/ui/svg` |
| `rabbita/dom`, `js`, `http`, `nav`, `url`, `server`, `dialog`, `clipboard`, `variant`, `websocket` | Not provided | DOM/network/URL not applicable; clipboard/file dialogs belong to `@ext` |

**Generation approach**: `@html`'s 117 constructors + `Attrs` are generated from a declaration table (aligned with rabbita 0.18.0's `html/pkg.generated.mbti`, with NOTICE attached) by `scripts/gen_html.py` into MoonBit source; `--check` verifies drift-free output in CI. The hand-maintained parts are only the `Html`/`Props` data structures, `Attrs::to_props`, and event wrappers.

#### 2.3.4 Semantic Model (Aligned with rabbita)

- **`Val[A]`**: lazy incremental graph (in-house, ~400 lines). Node kinds: `Input` (writable, with `Eq` cutoff), `Constant`, `Map1..9`, `Switch` (dynamically re-wires dependencies), `Enumerate/Assoc` (keyed collection mapping). Propagates downstream only when inputs change and the result is `not_equal` (cutoff); each flush reads the root `Val[Html]` to get a new VNode.
- **State machine**: `create_state(model, update~, subscriptions?~)` returns `(Val[Model], Emit[Msg])`; internally maintains `(model, msg_queue, cmd_queue, current_sub, emit)`; `emit(msg)` = enqueue and return a `Cmd` (aligned with rabbita: `emit(Msg)` can directly be used as the value of `on_click=`). `create_pure_state`'s `update` takes no `Emit/Cmd`; `create_variable`'s `Msg` is `(Model) -> Model`; `create_state_with_input` accepts `input~ : Val[Input]`; `create_resource` returns `Val[Status[T]]` (`Pending/Loaded/Failed`).
- **Message processing order**: multiple `emit`s within the same event are processed in enqueue order; each message's `update` may produce new `Cmd`s and new `emit`s (recursively enqueued, processed until the queue is empty or a safety limit is reached; hitting the limit is recorded as a runtime error and breaks infinite loops); after one round drains the queue, if `Model` changed it triggers `Sub` recomputation and one flush.
- **`Cmd`**: pure data structure (`Batch(Array[Cmd])`, effects, delays, extension ops); `Immediately` executes right after the handler returns, `AfterRender` executes after the next frame finishes rendering; `delay(cmd, ms)` goes to `BKHost.schedule`/window timer; the async bodies of `effect/perform/attempt` are driven on the host runtime via `moonbitlang/async` (sending results back to `Emit` as messages or callbacks).
- **`Sub`**: `subscriptions(model, emit)` is recomputed after each update round; the runtime diffs old and new subscriptions (by op identity + parameters) to add/remove listeners: keyboard/mouse/wheel/zoom come from kit input, `on_animation_frame` from frame requests, `every(ms, cmd)` from timers.
- **`App`**: `@ui.new(fn() -> Val[Html])`; `@ui.elmish(model~, view~, update~, subscriptions?~)`; `App::run(options? : AppOptions = ...)` opens a BUI window and enters the message loop. `App::mount(String)` (DOM id) and `App::hydrate` are not provided; `App::render_to_string` serves as an optional test helper (not required in Phase 1).

```moonbit
// Identical to counter in the rabbita README except for package names (unstyled example)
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

Styled version (new v3 form, illustrative):

```moonbit
using @ui {type Html, type Val}
using @style {Style, Edge, Color}

fn card_style() -> Style {
  Style::new()
    .flex_col()
    .gap(12.0)
    .padding(Edge::all(16.0))
    .bg(Color::hex("#1e1e2e"))
    .radius(12.0)
    .hover(Style::new().bg(Color::hex("#232336")))
}

fn view(count : Int) -> Val[Html] {
  @html.div(style=card_style(), [
    @html.span(style=Style::new().font_size(22.0).bold().fg(Color::hex("#cdd6f4")), "Counter"),
    @html.button(style=Style::new().padding(Edge::xy(12.0, 6.0)), on_click=emit(Inc), "+"),
  ])
}
```

#### 2.3.5 Differences from rabbita (Honest List, Generated in `docs/rabbita-parity.md`)

| rabbita 0.18.0 | This plan | Reason |
|---|---|---|
| `@rabbita` (package name/alias) | `@ui` (`justjavac/bui/ui`) | Different module name; type/function names unchanged |
| `App::mount(element_id)` | `App::run(options? : AppOptions)` | No DOM; `AppOptions{title,width,height,gpu?,resizable?,theme?,scale?}` |
| `App::hydrate`, `App::render(url~, head~, timeout~)` | Not provided (optional `App::render_to_string`) | No DOM/SSR requirement |
| `@sub.on_url_changed/on_url_request`, hydration ops in `@cmd` | Not provided | No URL/hydration |
| **Styling: `class` + `<style>` (`style_tag`) + CSS strings / `style? : Array[String]`** | **`style? : @style.Style` (typed builder); no CSS parsing/selectors/cascade; `class?` for identification only; `style_tag` not provided** | kit has no CSS; upstream CSS engine is in the Rust layer; once typed, unsupported features do not exist at compile time (§2.4.1) |
| **Pseudo-classes `:hover`/`:active`/`:focus`/`:disabled` (selectors)** | **`Style::hover/active/focus/disabled` state overlays** (maintained at runtime via hit testing and focus; no selector matching) | No selectors; covers the 2 kinds demos actually use (`:hover` 94, `:active` 37; `:focus/:disabled` unused in demos) |
| **CSS `transition` / `@keyframes`** | **`Style::transition(Transition)` / `Style::animation(Keyframes)`** (same `Style` patch, `ComputedStyle` interpolates per frame) | No CSS text; demos use transition 311 times and keyframes 109 times |
| `Attrs::on_*` (38 of them, params are `@dom.*Event`) | DOM versions not mirrored; replaced by our native event params / `Attrs::on_*` (`@common` event types) | No JS DOM; native extension events needed |
| Element event params: `on_click/on_mousedown/on_mouseup/on_scroll/on_keydown/on_keyup/on_input/on_change/on_submit/on_close/on_cancel` | All kept (same names and types) | Alignment |
| (none) | **Native extension event params**: `on_mouse_move? : Emit[Mouse]`, `on_mouse_enter?/on_mouse_leave? : Emit[Mouse]`, `on_hover? : Emit[Bool]`, `on_double_click? : Cmd`, `on_any_mouse_down? : Emit[Mouse]`, `on_wheel? : Emit[Scroll]`, `on_context_menu? : Emit[Mouse]`, `on_focus? : Cmd`, `on_blur? : Cmd`, `on_pointer_down?/on_pointer_up?/on_pointer_move? : Emit[Mouse]`, `on_drag_start?/on_drag_move?/on_drag_end? : Emit[Mouse]`, `on_composition_start/update/end?` (IME) | demos' hover/mousemove/wheel/drag/IME needs |
| (none) | **Native extension elements / package `bui/ui/ext`**: `Canvas` (`Painter` custom drawing), `ShaderEffect`/`Fx`, `Screen/Areas`, `bui-widget` native widget islands, `Shell` (notifications/tray/progress), `Window` control, `App::run_headless` (storyboard) | rabbita uses JS `<canvas>`/DOM APIs; desktop needs native counterparts |
| Single window, single UI thread | Same | kit global state constraint; multi-window deferred |

#### 2.3.6 Runtime and BUI Host (Inside `@ui`, Based on `@kit`)

- **Startup**: `App::run` → `@kit.Context::new` + `@kit.Window::new` (title/size/`gpu`/theme/scale) → root node is a `custom` node (fills the window, `@kit.CustomClass::new` registers event/frame/draw) → first flush → `@kit.run_event_loop()` (message loop).
- **Flush pipeline**:
  1. Evaluate root `Val[Html]` → new `VNode` (elements carry `style : Style`, `class/id` identifiers, events, children);
  2. **reconcile**: diff old and new trees by position + `id` (/ `memo` key), preserving element identity (input focus, scroll position, native widget island handles, and animation state are kept by identity);
  3. **Style resolution (`@style`)**: `ComputedStyle::resolve(style, parent, theme, state_flags, anim_sample)` — `Theme` defaults → inheritance from parent `ComputedStyle` (inheritable fields: `color/font_size/font_weight/font_family/italic/underline/line_height/letter_spacing/text_align/white_space/text_transform`) → this node's `Style` → state overlays (`hover/active/focus/disabled`, from runtime interaction flags) → animation overlays (`Transition`/`Keyframes` sampled for current frame; priority base < state < animation) → per-node cached `ComputedStyle` (`Eq` cutoff decides whether the subtree needs relayout/repaint);
  4. **Layout**: `to_crater_style(ComputedStyle)` → `@crater_layout/tree.LayoutNode::new(id, style, children)` (text/replaced leaves use `with_measure(id, style, MeasureFunc)`, width measurement via kit `BUI_text_measure` + our inline layout) → `LayoutTree::new(root, vw, vh)` → `calculate_layout(vw, vh)` → write back per-node absolute rects (`Layout{x,y,width,height,children,…}`);
  5. **Painting**: generate display list in stacking order (layers/compositing/text), draw immediately via `BUI_raster_*` in `@kit.CustomClass`'s `draw(raster, rect)` (or `canvas` display list); with dirty regions (`node_invalidate`) and frame requests (`request_frame`).
- **Events**: `@kit.CustomEvent` (PRESS/RELEASE/MOTION/LEAVE/WHEEL/KEY/KEYUP/FOCUS/BLUR/TOUCH/MAGNIFY/ROTATE) → hit testing (layout rect + `overflow` clipping + z-index/`pointer_events`) → target element → bubble path → look up handler by event name → construct `@common.Mouse/Keyboard/Scroll`, etc. → invoke (returns `Cmd`) → enqueue message/Cmd → drain message queue → request next frame flush if state changed.
- **Hover/focus/state flags**: motion updates hover chain; press/release manages `active` and click detection (click triggers only if press and release are within the same target chain; double-click counting); click/`focus_node` manages `focus` and keyboard focus; `disabled` attribute (HTML `disabled` attr / `Attrs`) sets the `disabled` flag; changes to these flags change `ComputedStyle` (state overlay) → repaint, **without** re-running selectors/cascade. `Tab` order is determined by DOM order + tabindex.
- **Text input**: `<input type=text/number/password/search>`/`<textarea>` map in Phase 1 to **native kit widget islands** (`text/search/number/textarea` nodes at that element's layout rect; get full caret/selection/clipboard/IME/undo/keyboard behavior, appearance approximated by `Style` + theme adaptation); `checkbox/radio/range/button`, etc. are self-drawn. Whether to build a full custom text editor (for pixel-level HTML appearance) is listed as a decision gate for P5 (see risk R11).
- **Animation/clock**: `@style`'s `Transition`/`Keyframes` engine advances per frame by element identity (virtual clock driven under headless/storyboard; `on_animation_frame` comes from frame requests); spring/timeline/stagger use `@kit`/`@bui`'s `BUI_anim` engine (`BK_anim_tick` driven by host each frame) or `@ext`'s Motion API.
- **Limitations**: single window, single `App` per process (kit global state, tests serialized with locking); multi-window deferred.

### 2.4 Styling, Layout, Text, Animation, and Incremental Values (`@style` + crater-layout)

#### 2.4.1 Decision: Why Typed `Style` Replaces CSS

| Dimension | A. CSS strings + `mizchi/css` cascade (old v2 plan) | **B. Typed `Style` + crater-layout (selected)** | C. rabbita_tui-style pure stack layout (not using its layout) |
|---|---|---|---|
| Fit with kit capabilities | Weak: kit has no CSS; of CSS's 100+ properties, many (transform/shadow/filter/clip-path/letter-spacing…) cannot be drawn by kit and would either silently no-op or require extra layers | Strong: `Style` fields are a **precise declaration** of our capabilities; unimplemented fields are not public (U1) and cannot silently no-op | Medium: only stack/pad/border/align/clip, no flex/grid/absolute |
| Implementation effort | Large: parser/selectors/specificity/cascade/inheritance/`var()`/`calc()`/`@keyframes` sampling + `Element` construction + mapping to crater Style (`style_bridge` maps only 12 properties; we'd have to write 40+) | Medium: `Style`/`ComputedStyle`/resolver (inheritance + state + animation) + full mapping `to_crater_style` + `computed → paint`; no selectors/cascade/text parsing | Small (but cannot build the demos) |
| Consistency with rabbita style | Medium: HTML+class looks like Web, but styles are still not MoonBit types | Strong: directly adopts rabbita_tui's `Style::new().fg(...).padding(Edge::all(...))` builder/`merge` ergonomics (shape reference only, no dependency) | Strong |
| Demos migration | CSS can be copied (but many features won't work and still need case-by-case fallback) | Requires hand-translating 27 `const CSS` blocks (2,493 lines / ~1,880 rules / 109 keyframes) → bounded, mechanical; buys a CSS-free runtime | Infeasible |
| Failure modes | Layout/painting can both "look supported but actually not be"; cascade bugs are hard to trace | Compile-time rejection of nonexistent properties; field-by-field table-driven mapping tests; problems localize to a `ComputedStyle` field | — |
| Dependencies | Direct dependency on `mizchi/css` parser/cascade/animation modules + crater-dom | `mizchi/css` types only (transitive via crater-layout); crater-layout remains the layout engine | — |

**Factual basis**: kit's C API has no CSS/layout symbols (only pack/grid/place geometry managers for kit nodes, §1.1); upstream's CSS engine is in Rust `blenderui` (33,228 top-level lines, mostly style/paint/layout/selector/anim), which Plan A does not replicate; demos' CSS usage and feature distribution are in §1.3 (`transform` 298, `box-shadow` 192, `transition` 311, `@keyframes` 109, `letter-spacing` 91, `:hover` 94, `:active` 37, `display:grid` 6, `var()` 78, while `!important/@media/@import/:focus/:disabled` are 0).

**Conclusion**: adopt B — **the authoring surface is typed `Style` (compile-time checked, composable, interpolable), while the layout engine remains crater-layout (Taffy family, supporting flex/grid/block/absolute/inline/table/float)**. What rabbita_tui contributes is the **styling authoring paradigm** of "typed Style builder + `merge` + nodes taking a `style?` parameter", not its terminal cell layout algorithm (demos need grow/shrink/wrap/gap/absolute/z-index/grid, which terminal stack layout cannot express).

#### 2.4.2 `Style`: Sparse Patch + Builder

- **Internal representation**: all fields are `Option[T]` (unset = `None`). Rationale (found by reviewing rabbita_tui source): its `Style::merge` uses sentinel values to detect "unset" (`fg == Default`, `width >= 0`, `padding == zero()`, `align_set : Bool`), so **it cannot express "reset a field to 0/false"**, nor distinguish "padding unset" from "padding 0". Sparse `Option` makes `merge` always a right-biased override (`next.x.or(self.x)`), so `.padding(Edge::zero())`, `.opacity(0.0)`, and reverting after `.bold()` are all expressible; it also makes **inheritance** (inherit only when unset) and **state/animation overlays** (write only differences) clean semantically.
- **Two types**: `Style` (authoring surface, sparse, immutable, builder returns a copy, `derive(Eq)`) and `ComputedStyle` (resolution result, fully concrete values, `derive(Eq)`, read by layout mapping and painting). Users only write `Style`; `ComputedStyle` is produced by `@style.resolve` and is readable by tests/debugging.

**Field groups** (only public fields listed; ★ marks inheritable):

| Group | Fields (types) |
|---|---|
| Display | `display : Display?` (`Block` (default, matching CSS/crater)｜`InlineBlock`｜`Flex`｜`InlineFlex`｜`Grid`｜`InlineGrid`｜`None`), `position : Position?` (`Static`｜`Relative`｜`Absolute`｜`Fixed`), `z_index : Int?`, `overflow : Overflow2?` (`x/y : Overflow{Visible,Hidden,Clip,Scroll,Auto}`), `visible : Bool?`, `pointer_events : Bool?` |
| Box & spacing | `width/height/min_width/min_height/max_width/max_height : Dim?` (`Dim = Auto｜Px(Double)｜Percent(Double)`), `padding/margin : Edges?` (`Edges{top,right,bottom,left : Dim}`, helpers `Edge::all/xy/trbl/horizontal/vertical/zero`), `box_sizing : BoxSizing?` (default `ContentBox`, `.border_box()` switches), `aspect_ratio : Double?` |
| Flex | `direction : Direction?` (`Row｜Column｜RowReverse｜ColumnReverse`, helpers `.flex_row()/.flex_col()` = `display=Flex + direction`), `wrap : Wrap?`, `justify : Justify?`, `align : Align?`, `align_content : AlignContent?`, `align_self : AlignSelf?`, `gap : Gap?` (`Gap{row,col}` / `.gap(12.0)` / `.gap_xy(x, y)`), `grow : Double?`, `shrink : Double?`, `basis : Dim?`, `order : Int?` |
| Grid | `grid_template_columns/grid_template_rows : Array[GridTrack]?` (`GridTrack::{Px, Percent, Fraction, Auto, MinContent, MaxContent}`, helpers `GridTrack::fr(1.0)`, etc.), `grid_auto_rows/grid_auto_columns : Array[GridTrack]?`, `grid_column/grid_row : GridPlacement?` (`Auto｜Start(Int)｜Span(Int)｜StartSpan(start, span)`) |
| Positioning | `top/right/bottom/left : Dim?` (helpers `.absolute().inset(0.0)` / `.top(96.0)`) |
| Painting | `bg : Paint?` (`Paint::Solid(Color)` (`.bg(Color)` same name compatible with rabbita_tui)｜`LinearGradient`｜`RadialGradient`｜`Image` (`.bg_paint(Paint)`)), `opacity : Double?`, `border : Border?` (per-side width/color/style + per-corner radius; helpers `Border::new(width, color).radius(r)`, `.border_bottom(...)`, etc.), `shadow : Array[Shadow]?`, `filter : Array[Filter]?`, `backdrop : Array[Filter]?`, `clip_path : ClipPath?`, `transform : Transform?` (list of `Translate/Rotate/Scale/Skew`), `transform_origin : Origin?`, `cursor : Cursor?`, `user_select : Bool?` |
| Text ★ | `color : Color?` (`.fg(Color)`), `font_size : Double?`, `font_weight : FontWeight?` (`Thin…Black`/`.bold()`), `font_family : String?`, `italic : Bool?`, `underline : Bool?`, `line_height : Double?`, `letter_spacing : Double?`, `text_align : TextAlign?` (`Left｜Center｜Right｜Justify`), `white_space : WhiteSpace?` (`Normal｜NoWrap｜Pre｜PreWrap`), `text_overflow : TextOverflow?` (`Clip｜Ellipsis`), `text_transform : TextTransform?` (`None｜Uppercase｜Lowercase｜Capitalize`) |
| State overlays | `hover/active/focus/disabled : Style?` |
| Animation | `transition : Transition?`, `animation : Array[Animation]?` (or `Animation?`; see §2.4.6) |

**Base values / helpers** (naming aligned with rabbita_tui's `Edge`/`Color`/`Style::default/merge`):

- `Color`: `Rgb(r,g,b)`, `Rgba(r,g,b,a: Double)`, `hex("#rrggbb"[aa])`; optionally also stores kit theme color key (`ThemeColor("text")`); `Paint` supports gradients (start/angle/color stops).
- `Edge`: `all/xy/trbl/horizontal/vertical/zero` (`Edge : {top,right,bottom,left : Double}`, converted to `Edges` via `Dim::px`).
- `Style::new()` / `Style::default()` (all `None`), same-name builder families: `.fg/.bg/.bold()/.italic()/.underline()/.size(width?, height?)`, `.padding(...)/.margin(...)`, `.flex_row()/.flex_col()/.flex_wrap()/.justify(...)/.align(...)/.gap(...)/.grow(...)/.shrink(...)`, `.grid_template_columns(...)`, `.absolute()/.relative()/.inset(...)`, `.radius(...)/.border(...)/.shadow(...)/.opacity(...)/.transform(...)/.clip(...)`, `.transition(...)/.animation(...)`, `.hover(...)/.active(...)/.focus(...)/.disabled(...)`, `.merge(other)` (right-biased).

```moonbit
// Builder illustration (immutable, returns a new Style)
let card = Style::new()
  .flex_col()
  .gap(12.0)
  .padding(Edge::all(16.0))
  .bg(Color::hex("#1e1e2e"))
  .border(Border::new(1.0, Color::hex("#313244")).radius(12.0))
  .shadow(Shadow::new(x=0.0, y=8.0, blur=24.0).color(Color::rgba(0, 0, 0, 0.4)))
  .size(width=320.0)
  .hover(Style::new().bg(Color::hex("#232336")))
  .transition(Transition::new(180, Ease::Out).props([Prop::Bg]))

let title = Style::new()
  .font_size(22.0)
  .bold()
  .fg(Color::hex("#ffffff"))
  .letter_spacing(0.5)
```

Comparison: `.cap { position:absolute; left:0; top:96px; width:300px; text-align:center; color:#fff }` in demos →
`Style::new().absolute().left(0.0).top(96.0).width(300.0).text_align(TextAlign::Center).fg(Color::hex("#ffffff"))`.

#### 2.4.3 Resolution: `ComputedStyle` (Theme → Inheritance → Base Style → State → Animation)

- Pure function `resolve(style : Style, parent : ComputedStyle?, theme : Theme, flags : StateFlags, anim : AnimSample?) -> ComputedStyle` (`AnimSample` is a `Style` patch sampled from `Transition`/`Keyframes` for the current frame; `None` when there is no animation).
- Order: `ComputedStyle::from_theme(theme)` as root default → **inheritance** (only ★ fields take `parent`, others take self or default) → merge `style` → merge `style.state(flags)` (`hover/active/focus/disabled` overlaid per `StateFlags`; unset fields in the state patch keep the base style) → merge `anim` (priority base < state < animation).
- `box_sizing` defaults to `ContentBox` (consistent with CSS and crater's `Style::default()`, reducing translation drift), explicitly switched by `.border_box()`; the mapping layer **always writes** crater's `box_sizing` explicitly, never relying on defaults happening to match on both sides.
- `Theme`: high-level application theme (pure data record: default text color/font size/font family, palette, radius/spacing scales); distinct from kit's `@kit.Theme` (Blender's built-in theme controlling native kit widget appearance), explicitly distinguished in docs. Demos' CSS variables (`--ink/--accent/…`, 43 declarations / 78 uses across only 6 demos) → become MoonBit constants or `Theme` fields directly.
- Caching: `VNode` caches `(Style, parent ComputedStyle version, flags, animation timestamp) → ComputedStyle` by identity; `ComputedStyle`'s `Eq` determines whether layout/painting can be skipped.
- **No selectors/cascade/specificity/`var()`/`calc()`/`@media`/`::before`/`::after`**: `::before/::after` (4 each) and `content:` (7) in demos are rewritten as real child elements or `Painter` drawing; structural selectors such as `attr selector` (13), `>` (3), `+~` (4), `:first-child` (6) become component parameterization (choosing style by index/state).

#### 2.4.4 Layout Mapping: `mizchi/crater-layout@0.19.3` (Apache-2.0, Taffy derivative)

- Direct dependencies: `mizchi/crater-core@0.19.3`, `mizchi/css/style.Style`, `mizchi/css/values`, `mizchi/layout@0.2.2`.
- Key facts (read from in-package `.mbti`/source and measured):
  - `LayoutNode.style : @mizchi/css/style.Style` (60+ fields, including display/position/inset/flex_*/justify/align/gap/grid_template_*/overflow_*/z_index/opacity/text_*/box_shadow/transform…); `LayoutNode::new(id, style, children)`, `LayoutNode::with_measure(id, style, measure)`, `LayoutNode::leaf(id, style)`, `LayoutTree::new(root, w, h)`, `LayoutTree::calculate_layout(w, h) -> @crater_core.Layout` (`Layout{id,x,y,width,height,margin,padding,border,overflow_x/y,scroll_width/height,children,text?}`).
  - `dispatch` source: `Flex|InlineFlex → flex`, `Grid|InlineGrid → grid`, `Table|InlineTable → table` (except replaced leaves), everything else → `block`; submodules include absolute / alignment / baseline / block / flex / grid / inline / table / float / multi-column, etc.
  - `Style::default()` is `display: Block`, `box_sizing: ContentBox`; built-in text measurement is a monospace estimate (`flex_text_char_width`, `char_width_ratio = 0.5`, `#text` prefix check) and **cannot** be used for real-font pixel alignment → text always goes through `MeasureFunc`.
  - `crater-dom/layout/style_bridge.apply_css_values` maps only 12 properties → **do not use it**; we write `to_crater_style(ComputedStyle) -> @mizchi/css/style.Style` (full explicit assignment: every `ComputedStyle` field maps to one crater field; enums use exhaustive `match` so new variants fail compilation) and `build_layout_tree(VNode)`.
- Measured: `root(display=flex,row,[a(width=100,grow=1,height=50), b(width=60,height=30)])` at 300×100 yields `a:(0,0,240,50) b:(240,0,60,30)` (native).
- Text leaves: `LayoutNode::with_measure(id, css_style, MeasureFunc)` — `max_width` uses single-line unwrapped width, `min_width` uses longest unbreakable segment; multi-line height = line count × line height; once final layout width is known, run inline layout a second time (two-phase) for painting and hit testing.
- Alternatives: `Milky2018/moon_taffy@0.5.3` (moonbit-community, direct port of Taffy 0.5.x; can locally replace/compare if crater-layout falls short on certain demo layouts). Rejected: `NoahLiu/yoga-mbt` (0.1.2, 223 downloads, early stage), `Milky2018/chicle` (YAML/JSON document model, not direct style passthrough).
- To be verified in P0: `ComputedStyle → crater Style` field coverage matrix (each display value, position/inset/z-index/aspect-ratio/grid-template-*/order/gap/overflow/min-max, etc., fixture by fixture); whether mutating `LayoutNode.style` in place triggers dirty marking (incremental tree); inline/inline-block behavior.

#### 2.4.5 Text: Width Measurement, Line Breaking, Inline Layout

- **Measurement/metrics**: BUI kit's `BUI_text_measure(text, family, size, flags)` and `BUI_text_vmetrics(family, flags, …)` (drawn by the same engine, ensuring measurement matches drawing); font/weight capabilities are subject to kit limits (see §2.5.3).
- **Line breaking**: `line_breaks` from `moonbit-community/unicode-segmentation@0.9.0` (UAX#14, Unicode 18); combined with `WhiteSpace` (`normal/nowrap/pre/pre-wrap`) and `text_overflow` rules to produce break points.
- **Inline layout (in-house, `bui/ui/text`)**: greedy line breaking per text leaf at available width (including `text_align`, `line_height`, `letter_spacing`, `text_overflow: ellipsis`, `WhiteSpace::NoWrap/Pre`, `text_transform`), producing `InlineLine{text, x, y, width, height, runs}`; cached by key `(text, font_family, size, weight, italic/underline, letter_spacing, max_width, white_space)`.
- Does not depend on `mizchi/font` or `moon_cosmic` (unless later font/spacing precision proves insufficient, to be re-evaluated then).

#### 2.4.6 Animation: `Transition` / `Keyframes` (Operating on the Same `Style` Patch)

- **Transition (replaces CSS `transition`, 311 occurrences in 21 demos)**:
  - `Style::transition(Transition::new(ms, ease).props([Prop::Bg, Prop::Opacity, Prop::Transform, …]))`; `Transition::all(ms, ease)` means all interpolable leaves.
  - When two consecutive resolved `ComputedStyle`s of a node differ on the listed properties, the runtime starts a transition on that node: record `(from, to, start_ms, spec)`, sample `ease(t)` each frame, and overlay the sampled patch as `AnimSample` (§2.4.3).
- **Keyframes (replaces CSS `@keyframes`, 109 across 70 distinct names in 19 demos)**:
  - `Keyframes::new().frame(0, Style::new().opacity(0.4).scale(0.9)).frame(50, …).frame(100, …).duration(1200).ease(Ease::InOut).iterations(Infinite)`; `Style::animation(anim)` or `.animation([a1, a2])`.
  - Sampling: find the two adjacent frames by `(percent, iteration)` and interpolate the **set fields** of the two frames' `Style` patches on `ComputedStyle`; fields omitted in a frame take the base style (same CSS keyframe semantics); supports `delay`, `iterations` (`Count(n)`/`Infinite`), `direction` (`Normal/Reverse/Alternate/AlternateReverse`), `fill` (`None/Forwards/Backwards/Both`).
  - All 70 keyframes in demos can be translated directly into `Keyframes` (typical: pulse, spin, sheen sweep, shake, breathe, ripple, cursor blink).
- **Interpolable leaves and rules** (validated by P0 prototype, written into the "interpolable" column of `docs/style-reference.md`):
  - `Double` (opacity, font size, radius…) linear; `Color` per sRGB channel (including alpha); `Dim` (Length↔Percent resolved to pixels first); `Transform` item-by-item numeric interpolation (matching pairs of translate/scale/rotate/skew; mismatched items fall back to discrete); `Shadow`/`Gradient` per stop/parameter; `Edges` per side.
  - Non-interpolable fields (such as `display`, `font_family`, `grid_template_*`) → discrete jump (switch at midpoint), noted in docs.
- **Easing**: `Ease::{Linear, In, Out, InOut, InQuad/OutQuad/InOutQuad, cubic_bezier(x1,y1,x2,y2), steps(n, jump)}`; `BK_ease_*` (6), `BK_spring_*` (5), `BK_motion_*` (27), and `BK_timeline_*` (5) from `BUI_anim.h` are exposed via `@kit`/`@bui` to `@ext`'s Motion API (`MotionValue`/`spring`/`timeline`).
- **Virtual clock**: under `run_headless`/storyboard, `VirtualClock.advance(ms)` simultaneously advances `Transition`/`Keyframes` sampling, the `BUI_anim` clock (`BK_anim_tick`), and `Cmd::delay`/timers, ensuring deterministic frame results (U5/D4).

#### 2.4.7 Incremental Value Core

- Do not adopt `Yoorkin/duplix@0.2.9` (fails to compile on current toolchain, 11 errors in its own source); build `bui/ui/val` in-house (isomorphic to rabbita's `Val` API, internally using versioned dependency tables + lazy evaluation + `Eq` cutoff + dynamic `switch` rewiring). Manageable size (~400 lines), and avoids third-party semantic differences.

### 2.5 Painting Layer (Style Tree → Pixels)

#### 2.5.1 Host Node

One `custom` node per window (via `@kit.CustomClass`): `event` (three pointer buttons/wheel/keyboard/focus/touch/pinch-rotate), `frame` (`request_frame`), `draw(raster, rect)`. Inside `draw`, immediate-mode drawing with `BUI_raster_*` (`set_clip`/`begin_frame`/`fill_rect`/`round_rect`/`circle`/`ellipse`/`line`/`polygon`/`gradient`/`box_shadow`/`text`/`text_run`/`image`/`effect`/`effect_to`/`mesh`/`triangles`/`end_frame`); when GPU is needed, window `gpu` option is enabled (`set_gpu` / `gpu_set_default`), falling back automatically to software raster when there is no GPU.

#### 2.5.2 Painting Order

Stacking context (`z_index`/`position`/`opacity<1`/`transform`/`filter`) → background (`bg : Paint`: solid/linear gradient/radial gradient/image) → border (`border` four-side width/color/radius) → rounded clip (`BUI_raster_round_rect`/`set_clip`/polygon) → `shadow` (`BUI_raster_box_shadow`/`SHADOW`) → text runs → image/video → child elements → scrollbars / native widget island placeholders.

#### 2.5.3 Known Capability Gaps and Countermeasures (Per-item Spikes in P0, Implementation in P4/P5)

| Styling capability (`Style` field) | Current kit status | Countermeasure |
|---|---|---|
| `transform` (translate/rotate/scale/skew) | Raster API has no matrix transform parameter | Build custom **layers**: render subtree into `BUI_texture_*` / `BUI_target_*` or temporary `BuiRaster`, then texture-transform with `BUI_raster_mesh`/`triangles`; direct coordinate pre-transformation of text/geometry also works for simple cases |
| Group `opacity` (subtree) | Per-primitive alpha exists; group opacity does not | Same layer approach + shader/compositing (`BUI_raster_effect` or `BUI_texture` + vertex color alpha) |
| `filter` / `backdrop : blur() saturate()` | No ready-made filters | GPU layer + `BUI_effect_create` pixel shader (sampling background texture); box/Gaussian blur fallback under software raster (demos' goldens use CPU path and need a deterministic implementation) |
| Per-corner different `border_radius` | `ROUNDRECT` has only a single radius | Custom polygon/arc path composition; or degrade to uniform radius and record the difference |
| `letter_spacing`, weights 300–700, `text_shadow`, `font_variant_numeric` | `TEXT` item `text_flags` only BOLD/ITALIC/UNDERLINE; `BUI_text_add_font` registers fonts | Draw glyph-by-glyph for letter-spacing; map weights by registered font family name (`BUI_text_add_font(family, flags, …)`, resources shipped with repo / system font negotiation); `text_shadow` = offset redraw / `SHADOW` |
| `clip_path`, `mix_blend_mode`, rounded `overflow` clipping | No direct items | Polygon/layer mask + shader blending; unsupported items have no corresponding field in `Style`, explained in the "unsupported" column of docs `docs/style-reference.md` |
| Gradients, shadows, images, rounded rects | ✅ (`gradient`, `box_shadow`, `image`, `round_rect`, `shadow`) | Use directly |

> This table is the **core risk** and the main workload of `P5`. In demos, `transform` (298), `border_radius` (273), `box_shadow` (192), `letter_spacing` (91), `filter` (12), `backdrop_filter` (7), and `clip_path` (18) appear frequently and cannot be avoided. **Rule**: `Style` only exposes fields that are implemented and have fixtures (U1); before P5 completes, the above fields do not enter public `Style` for now (demos' P6/P7 are scheduled after P5).

### 2.6 Demos Organization (Rewritten in rabbita Style)

- `src/demos/support`: shared utilities for TEA-style demos — `run_app` (accepts `--screenshot/--storyboard/--frames/--size`), `Story` (`shot/tick/play/bounds/centre/click/hover/key/ctrl/type_text`), virtual clock, PNG saving (`@mizchi/image`), `Fx` (`ShaderEffect` + fallback image), `uv_in`, shared `Theme`/easing snippets; entry scripts drive our runtime with a unified `Script` (synthesized events enter `custom` nodes, on the same path as real input).
- One package `src/demos/<name>` per demo: `Model/Msg/update/view` + `Sub` + **typed styles** (original `const CSS` translated rule by rule into `Style` builders / `let` constants / small component functions; `Keyframes`/`Transition`/`.hover()`/`.active()` replace CSS; no `<style>`, no CSS strings); `Painter`/`Fx` extensions; `fn main` parses CLI then calls support.
- **CSS → `Style` translation conventions** (written into `docs/demos-parity.md`, checked off per demo):
  1. Each rule's selector (`.card`, `.cap h2`, `.row > .x`) → `Style` constant or function for the corresponding component/position (selectors cease to exist);
  2. `:hover`/`:active` → `.hover(Style)/.active(Style)`; `:first-child/:nth-child` → parameterized by index;
  3. `var(--x)` → MoonBit constant / `Theme` field; `calc()` → MoonBit expression (only 2 in demos);
  4. `@keyframes name` → `Keyframes` (same-name comment kept); `transition` → `Transition`; `animation` → `Style::animation`;
  5. `::before/::after`/`content:` → explicit child elements or `Painter`;
  6. Only 4 demos use `display:grid` (6 occurrences) → `GridTrack`; `inline-block` (16)/`block` (20) → `Display` enum or flex equivalent.
  - Optional development-time helper `tools/css_audit.py`: parses a demo's `const CSS` and lists a diff report of properties/selectors vs `Style` fields (**run only during development, never in runtime/build**).
- In waves (same 4 waves as v1/v2): Wave 0 `shaders` canary; Wave 1 `glass pipeline editor gambit failed velvet phantom morning clock headphones`; Wave 2 `dream ascii tasks hud intro aero amp y2k`; Wave 3 `bui_timer bui_chat bui_calendar bui_files bui_mail bui_notes bui_writer bui_sheet`.

---

## 3. Repository Layout (Planned)

```
<repo-root>/
├── PLAN.md                          # This file (overall plan v3.1)
├── KIT_PLAN.md                      # Phase 1 low-level @kit detailed dev plan (modules/events/examples/tests/milestones M0–M7)
├── README.md
├── LICENSE                          # GPL-3.0-or-later (upstream notice + third-party NOTICE)
├── moon.mod                         # name = "justjavac/bui" (new format); dependencies below
├── src/
│   ├── moon.pkg                     # @bui (root binding package): pkgtype library; native-stub: wrapper_*.c; link section generated by script
│   ├── ffi_*.mbt  types.mbt  constants.mbt  core.mbt  node.mbt  context.mbt  window.mbt  raster.mbt
│   ├── canvas.mbt effect.mbt anim.mbt image.mbt video.mbt sound.mbt screen.mbt theme.mbt tree.mbt
│   ├── textarea.mbt menu.mbt filebrowser.mbt shell.mbt custom.mbt a11y.mbt c_api.mbt
│   ├── wrapper_core.c wrapper_raster.c wrapper_canvas.c wrapper_anim.c wrapper_media.c wrapper_misc.c
│   ├── *_test.mbt  README.mbt.md
│   ├── kit/                         # @kit (bui/kit): directly usable low-level package, aligned with docs/c-api.md concepts
│   │   ├── moon.pkg                 # import { "justjavac/bui" @bui }; no native-stub, no C sources
│   │   ├── node.mbt context.mbt host.mbt event.mbt window.mbt raster.mbt text.mbt theme.mbt
│   │   ├── canvas.mbt custom.mbt image.mbt video.mbt sound.mbt screen.mbt tree.mbt textarea.mbt
│   │   ├── menu.mbt filebrowser.mbt shell.mbt a11y.mbt gpu.mbt effect.mbt version.mbt
│   │   ├── *_test.mbt  README.mbt.md
│   ├── ui/                          # @ui (bui/ui): App/Val/Emit/state machine/runtime/scheduling/host/painting/layout
│   │   ├── moon.pkg                 # imports @kit, @style, @html, etc.; re-exports Style
│   │   ├── style/                   # @style (leaf package): Style/ComputedStyle/Theme/value types/Keyframes/Transition/resolve
│   │   ├── html/                    # @html (bui/ui/html): 117 constructors + Attrs (generated, style? : Style) + VNode/event wrappers
│   │   ├── cmd/                     # @cmd
│   │   ├── sub/                     # @sub
│   │   ├── common/                  # Optional re-export; actually depends on moonbit-community/rabbita/common
│   │   ├── text/                    # Inline layout (measurement/line breaking/ellipsis/alignment)
│   │   └── ext/                     # Native extensions: Canvas/Painter, ShaderEffect/Fx, Screen/Areas, widgets, Shell, run_headless
│   ├── examples/                    # Examples using @kit directly (package names justjavac/bui/examples/kit_*)
│   │   ├── kit_hello/               # 1:1 MoonBit port of c-api.md "Hello from C"
│   │   ├── kit_gallery/             # Widgets + pack/grid/place geometry managers
│   │   ├── kit_headless/            # Offscreen Raster rendering → PNG
│   │   └── kit_canvas/  kit_custom/  kit_screen/
│   └── demos/
│       ├── support/                 # storyboard/CLI/Fx/PNG/virtual clock/Theme
│       └── <27 demo packages>       # Each pkgtype executable + fn main
├── third_party/bui/                 # Allowlist-pruned, pinned-commit upstream C sources (zero .rs)
├── scripts/
│   ├── sync_upstream.py  build_kit.py  gen_link_config.py
│   ├── gen_bindings.py  gen_html.py  check_coverage.py  check_ffi_policy.py
│   ├── check_kit_coverage.py  check_style_coverage.py
│   ├── check_no_rust.py  check_api_diff.py  check_rabbita_parity.py
│   ├── run_asan.py  golden.py  storyboard.py  bench.py
├── oracle/                          # C oracle programs (pure C, compiled separately via CMake/cl, not in MoonBit build)
│   ├── kit_hello.c  node_props.c  raster_draw.c  effects.c  anim_samples.c  ...
├── conformance/
│   ├── fixtures/<name>/             # Page (Html/MoonBit constructed), script, expected/layout.json, expected/frame.png
├── goldens/                         # Static reference frames (captured once externally) + manifest.json
├── tools/
│   └── css_audit.py                 # Optional: demo CSS → Style field diff report (dev-time, not in runtime)
├── docs/
│   ├── api-coverage.md  kit-coverage.md  style-reference.md  rabbita-parity.md  demos-parity.md
│   ├── upstream-sync.md  build.md
└── .github/workflows/ci.yml
```

`moon.mod` external dependencies (all MoonBit packages, versions locked):
`mizchi/crater-layout@0.19.3`, `mizchi/crater-core@0.19.3`, `mizchi/css@0.8.3` (**types only**: `style.Style`/`values`, transitive via crater-layout), `moonbit-community/unicode-segmentation@0.9.0`, `moonbit-community/rabbita@0.18.0` (`common` only), `mizchi/image@0.5.0` (screenshot PNG; used by demos/support and examples), and `moonbitlang/async` (async effects for `Cmd`; if already brought in by `rabbita` dependency, reuse the same version). **Does not depend on** `rabbita_tui` (its Style API shape is reference only, Apache-2.0, with inspiration credited in NOTICE/comments).

---

## 4. Development Roadmap

> **Phasing (2026-12-19 user instruction)**:
> - **Phase 1 (do first) = low level**: `@bui` bindings (P1, P2) + `@kit` package (P2.5; for detailed M0–M7 milestone plans see [`KIT_PLAN.md`](KIT_PLAN.md)). Exit: K1–K15 all green + `src/examples/kit_*`.
> - **Phase 2 (do later) = rabbita_bui**: high-level `@ui`/`@html`/`@cmd`/`@sub`/`@style`/`@ext`, styling/layout/text/animation, 27 demos (P0-B, P3–P7, with P8 wrap-up). No high-level code written in Phase 1.
>
> Principle: **complete and accept the binding package in full first (P1+P2) → low-level `@kit` (P2.5) → then touch the high level**; each stage has exit criteria; sizes S/M/L/XL indicate relative effort only.

### P0-A Phase 1 Infrastructure and Probes (M)
- Work items:
  1. Repo skeleton; `sync_upstream.py` pulls pinned commit via allowlist (verifies no `.rs`); `check_no_rust.py`; `upstream.lock`.
  2. `build_kit.py` + `gen_link_config.py` (Win x64 MSVC `/MT`; 3 profiles: base/media/full); CI skeleton (PR fast lane + full lane).
  3. Phase 1 probe list (each must leave a test or documented conclusion; detailed tasks in `KIT_PLAN.md` §9 M0):
     - **`kit hello` probe**: `BK_node_new("frame"/"slider"/"button")` + `BK_geom_set_manager(PACK)` + `BK_context_new` + `BK_render → BuiRaster` non-zero pixels, `BK_version()==600`; verify pack geometry (`fill`/`pady0`) and widget rendering (dark theme) — the foundation of `@kit`;
     - **Event/callback probes**: confirm `ref` forms of `Host.emit` (KEY/KEYRELEASE/GESTURE/SCROLL/A11Y_ACTION, etc.) one by one; closed loop of `CustomClass` event/frame/draw;
     - **Borrowed lifetime probes**: `child()/parent()`, `Window.raster()`, survival and release of `CanvasItem`'s `family/imbuf/video`;
     - **Theme/text/image**: `theme_color("text")`, `text_measure` on ASCII/CJK, `image_probe/decode` (small embedded image);
     - Measured behavior of external objects + finalizers (`moonbit_make_external_object`) on the current toolchain;
     - BUI raster immediate drawing: `BUI_raster_*` (fill_rect/round_rect/circle/line/polygon/gradient/text/image) output pixel assertions.
- Exit: `build_kit.py` succeeds on Win x64; probe cases pass; `gen_bindings.py` produces `bindings.json` with 453 symbols; `oracle/kit_hello.c` compiles; `check_kit_coverage.py` prototype runs end-to-end; P0-A conclusions written back to `docs/build.md` and `KIT_PLAN.md` appendix.

### P0-B Phase 2 (rabbita_bui) Upfront Probes (M; Do Before Entering P3, May Run Parallel Research Alongside Late Phase 1)
- Work items (each must leave a test or documented conclusion):
  - **`@style` → crater-layout mapping**: `ComputedStyle → to_crater_style → LayoutNode → calculate_layout` produces a set of expected rects for flex (direction/wrap/grow/shrink/basis/gap/justify/align/align-self/order), block, inline-block, grid (template columns/rows, fr), absolute/inset, percent, min/max, display none;
  - **`ComputedStyle` resolution**: inheritance (★ fields), `merge` resetting to 0/false, state overlays (hover/active/focus/disabled), animation overlay priority; pure-function table-driven;
  - **Animation interpolation prototype**: sampled numeric values of `Keyframes`/`Transition` on `opacity/color/transform/dim/shadow`; easing curves; virtual clock;
  - `crater-layout`: `Style` field coverage matrix + `MeasureFunc` callback measured + dirty-marking behavior when mutating style in place;
  - BUI raster layer/compositing prototype: feasibility of using `BUI_effect_create`/`BUI_raster_effect_to`/`BUI_texture_*` for transform/opacity/backdrop (including software raster fallback);
  - `@html` generator prototype (generates 117 constructors from signature table, `style? : @style.Style`, and passes `moon check`);
  - Rehearse external golden capture process (§6.2) and commit static reference frames for 2 demos.
- Exit: P0-B conclusions written back to §2.4/§2.5 and Appendix C of this document; Phase 2 start condition = Phase 1 K1–K15 all green + P0-B probes pass.

### P1 Binding Package A: Core and Mechanisms (M)
- Contents: `types/constants`; external objects and finalizers; UTF-8 string boundary; error model; callback trampoline + token registry; `core`/`theme`, `Node` (properties/geometry/tree/rect/natural/invalidate/relayout), `Context` (input injection, `BK_render`, focus/undo/redo/clipboard), `Host` (7 callbacks), event dispatch (`ref` resolution for all `BK_EV_*` kinds), `Window` (lifecycle/callbacks/timers/frame requests/wm/message loop), `Raster` (create/clear/pixels/full `BUI_raster_*` immediate drawing), `text` measurement.
- Exit: at least 1 test per function above; `moon test --target native` all green; callback UAF tests pass; handle count returns to zero; coverage table ≥ 50%.

### P2 Binding Package B: Full 453/453 (L)
- Contents: `canvas` (11 item kinds + borrowed lifetimes), `effect/texture/target/mesh`, `anim` (63 functions in `BUI_anim.h`: ease/spring/tween/motion/timeline/stagger/inertia/clock/tick), `image` (`BK_image_*`/`BK_imbuf_*`/`BK_anim_*`), `video`, `sound`, `screen` (`BK_area_*`, etc.), `tree`, `textarea`, `menu`/`popup`/`pie`, `filebrowser`, `ramp`/`curve`, `icon`, `shell`/`tray`/`recent`, `custom` (`BKCustomClass`), `c_api` (`bui_set_render_sink`, etc.), kit `BK_a11y_*` (tested per `BK_a11y_supported()==0` semantics when no adapter is present).
- Exit: **453/453 bound** and every row in `docs/api-coverage.md` says "bound + test name"; every public API has a doc comment; ASan/UBSan pass; soak has no leaks; `README.mbt.md` doctests pass; **K1–K11 all green**.

### P2.5 Low-Level Package `@kit` (L, Core Phase 1 Deliverable; Detailed Plan in `KIT_PLAN.md`)
- Contents: execute per `KIT_PLAN.md` **M0–M7**: M0 prep and probes → M1 version/theme/node/context/host/event → M2 window → M3 raster/text/custom/canvas → M4 image/video/sound/tree/textarea/filebrowser/menu/specialised → M5 screen/shell/a11y/gpu/effect → M6 anim (`BUI_anim.h` 63) → M7 examples/docs/audit/interface freeze; six examples in `src/examples/kit_*`; `src/kit/README.mbt.md` (original); `docs/kit-coverage.md`; `scripts/check_kit_coverage.py`.
- Exit: **K12–K15 all green** (§5.2b); headless output of `src/examples/kit_hello` is byte-identical to the C oracle; `@kit` does not depend on `@ui`/`@style`/crater; Phase 2 interface freeze review passes (last item of `KIT_PLAN.md` §8.4).
- Note: the policy that `src/ui/**` imports only `@kit` takes effect after Phase 2 P3 is delivered (there is no `src/ui` in Phase 1).

### P3 High-Level Core (Phase 2 · rabbita_bui Starting Point: rabbita Alignment, L)
- Contents: `@ui` (`Val` incremental graph, `create_*`/`elmish`/`App`, `Status/Resource`); `@cmd` (`Cmd`/`Emit`/scheduler/async/Delay/extension ops); `@sub`; `@style` basics (`Style`/`ComputedStyle`/value types/builders/`merge`/`resolve`/default `Theme`); `@html` (generate 117 constructors + `Attrs` + VNode + event wrappers + `style? : Style`, including native extension events); `@ui` host runtime (`App::run` based on `@kit`, window, custom node, message loop, flush, hit testing/event dispatch, focus/hover/state flags); basic layout (`to_crater_style` subset: display/flex/box model/absolute positioning) + basic painting (solid `bg`, `color`, simple `border`/`radius` and `shadow`); `run_headless` prototype.
- Exit: Rabbit counter (unstyled) example runs and screenshots with only package names changed; example with `style=Style::new()...` runs and screenshots; first edition of `docs/rabbita-parity.md` (100% symbol-level coverage, complete diff table including `style? : Style` difference); `Val`/state machine/scheduling semantic tests pass (R gate); **Style resolution/mapping unit tests (U1/U2 subset)**.

### P4 Full Integration of Styling + Layout + Text + Animation (Phase 2, XL)
- Contents: all `@style` fields (§2.4.2) and full `resolve` semantics (inheritance/state/animation overlays, Theme, reset); full `to_crater_style` mapping (all flex properties, block, inline-block/inline-flex/inline-grid, grid, absolute/inset, min/max, aspect-ratio, order, overflow, and 40+ fields); layout fixture set (`conformance/fixtures/layout/*`, covering §2.4.4 list); text layout (measurement cache, UAX#14 line breaking, multi-line/alignment/ellipsis/whitespace/`letter_spacing`/`text_transform`); `Transition`/`Keyframes` engine (interpolation table, easing, iteration/direction/fill/delay, virtual clock); reconcile/state preservation/keyed diff; `docs/style-reference.md` (four-column coverage of field → resolution → layout/paint → fixture, reconciled by script `check_style_coverage.py`).
- Exit: U1–U6 (layout geometry fixtures all green, style field coverage 100%, animation fixtures all green, text fixtures all green).

### P5 Painting and Compositing (Phase 2, XL)
- Contents: layer/compositing subsystem from §2.5.3 (`transform`, group `opacity`, `filter`, `backdrop`, `clip_path`, per-corner radii), `Paint` gradients/images, `shadow`, scroll containers and scrollbars, `z_index`/stacking contexts, connecting animation with `BUI_anim` (spring/timeline/stagger), `@ext`'s `Canvas`/`Painter`/`ShaderEffect`/`Fx`/`RenderTarget`/`GpuTarget`, native widget islands (`bui-widget`: `slider/number/dropdown/checkbox/radio/swatch(texture/color picker)/text/search/textarea/tree/list/tabs/panel`) and form controls, `Screen/Areas/Regions`, `Shell`, clipboard/dialogs, IME.
- Exit: U7–U8; demo `shaders` (Wave 0) passes D1–D9.

### P6 Shared support + Wave 1 (Phase 2, L)
- Contents: `demos/support` (storyboard/CLI/virtual clock/PNG/Fx/Theme); ten Wave 1 demos (`glass pipeline editor gambit failed velvet phantom morning clock headphones`), completing `const CSS` → `Style` translation checklist per demo.
- Exit: Wave 0 + Wave 1 total of 11 demos pass D gates; storyboard frame sets have the same names and counts as external goldens; `docs/demos-parity.md` includes a CSS translation cross-reference table for each demo.

### P7 Wave 2 + Wave 3 (Phase 2, XL)
- Contents: eight in Wave 2 (`dream ascii tasks hud intro aero amp y2k`); eight Blender-suite demos in Wave 3 (`bui_timer bui_chat bui_calendar bui_files bui_mail bui_notes bui_writer bui_sheet`) — the latter make heavy use of native widget islands, `screen/areas`, and Painter from `@kit`/`@ext`.
- Exit: 27/27 pass D gates; `docs/demos-parity.md` complete.

### P8 Release and Maintenance (Phase 2 Wrap-Up, S)
- Docs, CI matrix (Win x64 must-pass, Linux x64 must-pass, macOS later), versioning policy (`bui-0.6.0.N`), upgrade rehearsal, optionally submitting the binding list to upstream docs.

Dependencies: **Phase 1** `P0-A → P1 → P2 → P2.5` (exit K1–K15; P2.5 details = `KIT_PLAN.md` M0–M7); **Phase 2** `P0-B → P3 → P4 → P5 → P6 → P7 → P8` (P0-B can do research during late Phase 1 without writing production code; P3's `@html` generator and P4's fixtures can be researched ahead at the start of Phase 2).

---

## 5. Acceptance Criteria (Measurable)

### 5.1 Overall Definition of Done

> **Phasing**: **Phase 1** verifies items 1–3 (`@bui` + `@kit`); **Phase 2** (rabbita_bui) verifies items 4–6. For detailed `@kit` DoD see `KIT_PLAN.md` §8.4.

- [ ] Zero Rust in repo: `check_no_rust.py` passes (no `.rs`/`Cargo.toml`/`cargo`/`rustc` invocations; `third_party/bui` allowlist snapshot contains no Rust files).
- [ ] **(Phase 1)** `@bui` binding package: 453/453 symbols bound and mapped; `moon test --target native` all green; ASan all green.
- [ ] **(Phase 1)** `@kit` low-level package: `docs/c-api.md` concept matrix 100% (K12); `src/examples/kit_hello` pixel-identical to C oracle (K13); `@kit` public APIs free of raw pointers with clean layering (K15); all boxes ticked in `KIT_PLAN.md` §8.4.
- [ ] **(Phase 2)** High-level `rabbita_bui` (`@ui/@html/@cmd/@sub/@style/@ext`) has a 100% symbol-level alignment report against rabbita 0.18.0 (each row in diff table has a reason, style differences included in the table); unstyled example runs after changing package name, styled example runs with `style? : Style`.
- [ ] **(Phase 2)** 27/27 demos pass D gates; `docs/*` generated docs complete and consistent with implementation (`api-coverage.md`, `kit-coverage.md`, `style-reference.md`, `rabbita-parity.md`, `demos-parity.md`).
- [ ] Reproducible in a clean environment following README.

### 5.2 Binding Package Acceptance (K Gates, Phase 1, for `@bui`)

| ID | Criterion | Verification |
|---|---|---|
| K1 | All three profiles `base/media/full` build on Win x64 (MSVC `/MT`) and Linux x64; wrappers have zero warnings (`/W3`, `/utf-8`) | `build_kit.py` + CI matrix |
| K2 | ABI guards: `BK_version()==600`; `_Static_assert(sizeof/offsetof)` on all mirrored structs; header sha256 in `upstream.lock` | Compile-time asserts + startup tests + `sync_upstream.py --check` |
| K3 | **Coverage 453/453**: every symbol of `BUI_kit.h` 309 + `BUI_anim.h` 63 + `GPU_raster.h` 76 + `api/bui_c_api.h` 5 has status "bound" in `docs/api-coverage.md` with MoonBit entry point and test name; the 8 symbols of `bui_a11y.h` have status "excluded (Rust adapter ABI)" linked to explanation | `gen_bindings.py` + `check_coverage.py` (must pass in CI) |
| K4 | Every bound function has ≥1 test (normal + at least 1 boundary/error); public API doc coverage ≥ 90%; `README.mbt.md` doctests pass | `moon test` + script stats |
| K5 | Memory safety: Linux ASan/UBSan all green; 10,000 create/free loop RSS growth <1% (after warmup); handle count zero on exit; `BKCanvasItem` borrowed-object lifetime dedicated tests pass | `run_asan.py`, soak, counter assertions |
| K6 | Error semantics: invalid arguments (negative sizes/out-of-range enums/overlong or NUL-containing strings/oversized shaders/empty arrays) do not crash, return typed errors and are covered by tests | Unit test matrix |
| K7 | Callback safety: emit→dispatch→state change→redraw loop tests for all `BK_EV_*` kinds; no ghost callbacks after freeing node/window/custom class; reentrancy inside callbacks (notify/mutate tree/deferred free) tests pass | Dedicated integration tests + ghost count |
| K8 | Architectural constraints: `extern "c"` only in `src/ffi_*.mbt`; no raw `#external` pointers/integer addresses in public APIs; 1:1 correspondence between wrappers and externs checked by script | `check_ffi_policy.py` |
| K9 | API stability: `.mbti` generated by `moon info` must be explicitly flagged when diffed against baseline | `check_api_diff.py` |
| K10 | Zero upstream patches: `third_party/bui` sources compile unmodified; if patches exist they go into `patches/` and are replayed during upgrade rehearsals | `git diff` / verification |
| K11 | **Zero-Rust build**: do not set `BUI_A11Y` (default OFF), do not invoke cargo; `check_no_rust.py` passes; no `bindings/rust` or `platform/a11y` directories | CI + scripts |

### 5.2b Low-Level Package `@kit` Acceptance (K12–K15, Phase 1; Detailed Test Matrix and Evidence in `KIT_PLAN.md` §8)

| ID | Criterion | Verification |
|---|---|---|
| K12 | **Concept coverage**: `docs/c-api.md`'s 17-line concept table + Hello/Images/Video/Screens/Shell/Versioning/Embedding sections — every item has a `@kit` public API, corresponding C symbol, and ≥1 test or example in `docs/kit-coverage.md`; render sinks labeled "another layer, `@bui` only"; no "TBD/unclassified" | `check_kit_coverage.py` (must pass in CI) |
| K13 | **Directly usable**: headless output of `src/examples/kit_hello` (1:1 port of c-api.md Hello) is byte-identical to C oracle; `src/examples/kit_gallery` (pack/grid/place + widgets), `kit_headless` (PNG), `kit_canvas`, `kit_custom`, `kit_screen` all compile and run; MoonBit examples in `src/kit/README.mbt.md` pass doctests; window examples compile in display-less environments (run tests tagged `#skip-if-no-display`) | Example tests + oracle + `moon test` |
| K14 | **Events/callbacks/lifecycles**: all 26 `BK_EV_*` → `Event` decodings have ≥1 test each (`ref` string/pointer correct by kind); 12 `CustomEvent` kinds round-trip; custom node `event/frame/draw` loop (non-zero pixels + event count); host/window/custom callback UAF and ghost tests; ASan error-free | Integration tests + ASan + ghost counts |
| K15 | **Layering and purity**: `@kit` depends only on `@bui` (verified via `moon tree`); `src/ui/**` imports only `@kit` (exception allowlist entries individually registered and 0 or very few); `@kit` public API has no raw pointers, no `extern "c"`, no token leaks; `@kit` does not depend on `@style`/crater/rabbita | `check_ffi_policy.py --layer kit` + `moon tree` checks |

### 5.3 High-Level API Alignment Acceptance (R Gates, Phase 2 · rabbita_bui)

| ID | Criterion | Verification |
|---|---|---|
| R1 | **Symbol coverage**: public symbols of rabbita 0.18.0's `rabbita` (core)/`html`/`cmd`/`sub`/`common` have 100% counterparts or are listed in the diff table; `docs/rabbita-parity.md` is generated by `check_rabbita_parity.py` parsing both sides' `.mbti` | Must pass in CI |
| R2 | **Signature alignment**: `@html`'s 117 constructors match rabbita in names, positional params, and named params; `Attrs` text/attribute methods share names; **intentional differences are limited to**: `style` param type `@style.Style` (rabbita's is `Array[String]`), `class` for identification only, `style_tag` not provided; native extension params are appended at the end as optional `?`, not breaking existing call forms | Generator comparison + compile fixtures |
| R3 | **Examples compile**: rabbita official docs/examples **without style strings** (counter, todo, components, subscriptions) compile and run by replacing only import package names (`@rabbita`→`@ui`; `@html/@cmd/@sub/@common` unchanged); **examples with `style`/`<style>`** compile and run after changing to `style? : Style` (registered case by case in diff table) | `conformance/rabbita_examples/` |
| R4 | **Semantic alignment**: `Val` cutoff (equal values do not trigger downstream view), behavior of `create_pure_state/create_state/create_state_with_input/create_variable`, `emit` enqueue order, `Cmd` timing of `Immediately/AfterRender`, `delay`, result delivery of `effect/perform/attempt`, diffed add/remove of `Sub`, `elmish` consistency — all covered by unit tests and compared item-by-item with rabbita source semantics (comments citing references) | Unit tests + review |
| R5 | **Transparent differences**: every difference (`mount`→`run`, no hydrate/SSR/URL, DOM events, typed styling, typed replacements for pseudo-classes/keyframes, extension events/elements) has a reason and alternative in the diff table | Doc review |

### 5.4 UI Capability Acceptance (U Gates, Phase 2)

| ID | Criterion | Verification |
|---|---|---|
| U1 | **Style field coverage**: every public `Style` field/enum/helper type in `docs/style-reference.md` has ≥1 fixture or unit test, with resolution (§2.4.3) and layout/paint mapping notes; **expose only implemented fields that have fixtures**; unsupported capabilities explicitly written in the doc's "unsupported" column (absent from types); `check_style_coverage.py` passes | Fixtures + unit tests + script |
| U2 | Layout: max error between each element's rect in a fixture and expected (`conformance/fixtures/<name>/expected/layout.json`) ≤ 0.02px; covers all `display` values, flex (direction/wrap/grow/shrink/basis/gap/justify/align/align-content/align-self/order), block, inline-block, grid (template/auto/fr/span), absolute/relative + inset, percent, min/max, aspect-ratio, display none, both `box_sizing` values | `conformance` runner |
| U3 | Painting: fixture screenshots pass against expected frames per pixel rules (§5.5); ≥ 99% at P0/P1, remainder on exception list | Runner + HTML report |
| U4 | Events and state: after scripted interactions (hover/click/input/change/key/wheel/drag/focus), state, `ComputedStyle`, layout, and screenshots match expectations; `Style::hover/active/focus/disabled` overlays take effect under interaction scripts | Fixture script assertions |
| U5 | Animation: sampled values of `Keyframes`/`Transition` under virtual clock stepping match expectations (numeric error ≤1e-4 or pixel-identical); covers easing, delay, iterations, direction, fill, interpolable/discrete fields | Animation fixtures |
| U6 | Text: measurement/line breaking/multi-line/ellipsis/alignment/`letter_spacing`/`text_transform` fixtures match expectations; no missing CJK/emoji/symbol glyphs | Text fixtures |
| U7 | Performance: startup to first frame ≤300ms, input to next frame ≤16ms (reference machine, release); fixture suite and storyboard timings recorded in `bench/` and within budget | `bench.py` |
| U8 | Resources: fixtures run under ASan with no errors; handle count on exit = 0 | CI |

### 5.5 Demos Acceptance (D Gates, Signed Off Individually, Phase 2)

| ID | Criterion | Method |
|---|---|---|
| D1 | `moon build --release` zero warnings; `--screenshot` exit code 0; no panic/abort | CI |
| D2 | Window metadata consistent: title, default size, `--size WxH` takes effect | Assertions |
| D3 | Static screenshot: `--screenshot out.png` passes against external golden frame per pixel rules | `golden.py compare` |
| D4 | Storyboard: `-- --storyboard DIR` exit code 0; frame filename set identical to golden; frame-by-frame pixel rules pass; virtual clock stepping consistent | `golden.py storyboard-compare` |
| D5 | Interaction checklist: every key/mouse/drag/input/hover behavior listed in demo doc header implemented and verified, checked off in `docs/demos-parity.md` (including CSS→Style translation table) | Checklist + storyboard evidence |
| D6 | Shader: `Fx`'s GLSL source byte-identical to reference; `--frames DIR` (with GPU) frame count/naming consistent and passes pixel rules; fallback consistent when no GPU; `effect.error` empty | Runner |
| D7 | Purity: demo depends only on `bui` + `bui/ui*` + allowlisted mooncakes packages; no CSS strings / no `<style>` / no Rust; line count and API list recorded | Script + audit |
| D8 | Resources: storyboard under ASan error-free; handle count on exit = 0, no leftover timers/animations | Counters |
| D9 | Performance: storyboard wall-clock ≤ 2× recorded external reference time; first frame ≤ 1.5× (recorded in parity doc) | `bench.py` |

**Pixel comparison rules** (U3/D3/D4/D6):

| Level | Condition | Verdict |
|---|---|---|
| P0 exact | Pixels byte-identical | Pass (target) |
| P1 tolerance | Differing pixels ≤0.1%, per-pixel channel diff ≤8/255, SSIM ≥0.995 | Pass, but must register in `goldens/exceptions.toml` (owner/reason/issue/expiry) |
| P2 | Worse than P1 | Fail |

Exception list only shrinks, never grows; demo-wide exceptions are not allowed; debugging order is fixed as "`ComputedStyle` dump → layout rect dump → display list → pixels".

### 5.6 Documentation and Release Acceptance

- README quick start (clean environment): install MoonBit → `python scripts/build_kit.py` → `moon run src/demos/shaders --target native --release -- --screenshot out.png` succeeds in one pass; `moon run src/examples/kit_hello --target native` runs.
- Generated docs complete: `api-coverage.md`, `kit-coverage.md`, `style-reference.md`, `rabbita-parity.md`, `demos-parity.md`; `upstream.lock`, `goldens/manifest.json`; third-party license list (licenses and NOTICEs for upstream GPL + mizchi/crater, rabbita, unicode-segmentation, mizchi/image, plus rabbita_tui inspiration attribution).

---

## 6. Acceptance Methods and Toolchain (Zero Rust)

### 6.1 C Oracles (Binding Layer and `@kit`; Specific Oracles and Comparison Commands for `kit_hello`/`raster_draw`/`gallery` in `KIT_PLAN.md` §7–§8)

- `oracle/*.c`: pure C programs that directly `#include "BUI_kit.h"` and other headers and link `bui_kit/bui_gpu/bui_core`, compiled with CMake/cl (depend on neither MoonBit nor Rust). Each oracle program outputs for fixed inputs: pixels (PPM/PNG) or JSON text (node rects, property values, theme colors, event sequences, layout states).
- `scripts/golden.py oracle`: runs C oracles and corresponding MoonBit test programs, comparing outputs (byte-identical pixels / JSON fields). Used for: `kit_hello` (C version of c-api.md Hello vs MoonBit `@kit` version), widget gallery, themes, canvas primitives, effect fallback, anim sampled values, screen layout, tree/textarea/menu states, etc.
- C behaviors that cannot be covered by output comparison (such as callback sequences observable only via interaction) are expressed via assertions + exit codes inside C programs.

### 6.2 Golden Reference Frames (Visual Acceptance for demos, Pure Data)

- **Captured once outside the repository**: maintainers run upstream Rust demos (pinned commit) with `--screenshot` and `--storyboard` (CPU/headless, virtual clock) in an isolated environment, and commit the PNGs and `manifest.json` (upstream commit, demo, parameters, resolution, sha256, environment summary, wall-clock time) into `goldens/` as **test data**. This repository and CI contain **no** Rust code and do not invoke cargo/rustc.
- Refresh process: manual `goldens/refresh` ticket (external recapture) → PR changes only PNGs + manifest → review with attached diff report.
- Time-sensitive demos (`bui_calendar`/`bui_files`/`bui_timer` use `SystemTime::now()`) are marked dynamic golden: in CI both outputs are compared within the same day against references captured that day, or date-header differences are accepted (registered exception + masked region).
- If confirmed that no Rust artifacts are used at all: falls back to "self-approved baseline + D5 interaction checklist + U-gate fixtures", and numeric criteria of D3/D4/D9 change to regression against our own baseline (this document defaults to external static goldens).

### 6.3 UI Conformance Fixtures

- `conformance/fixtures/<name>/`: `page.mbt` (or declarative JSON → constructed into `Html` + `Style` by the runner), `script.json` (optional interactions and clock steps), `expected/layout.json` (rects + key `ComputedStyle` fields), `expected/frame.png`.
- Expected value sources: box model/flex/grid rules hand-derived or corroborated by `crater-layout`'s own tests / WPT baselines before being frozen; expected PNGs frozen after passing initial human review (small size, controlled count, about 150–300).
- `scripts/conformance.py` runs the MoonBit runner → compares → HTML report (side-by-side images + diff image + layout/style diff).

### 6.4 rabbita Alignment Checks

- `scripts/check_rabbita_parity.py`: fetches (or caches) `.mbti` of `moonbit-community/rabbita@0.18.0` (core/html/cmd/sub/common) and compares against `.mbti` generated by `moon info` in this repo: public symbol intersection/missing/extra; outputs `docs/rabbita-parity.md`; missing items and "intentional differences" (`style? : Style`, `class` for identification only, no `style_tag`) must appear in an explicit exemption table.
- `conformance/rabbita_examples/`: compile + run tests for rabbita doc examples (counter, todo, component, subscription, command; unstyled examples verbatim, styled examples rewritten per `style? : Style`), including headless screenshot assertions.

### 6.5 Coverage, Drift, and "Zero Rust" Checks

- `gen_bindings.py --check`: regenerates `bindings.json`/constants/struct assertions/doc tables from headers and checks zero diff against repo files.
- `check_coverage.py`: four-way reconciliation of 453 symbols ↔ wrapper exports ↔ `ffi_*.mbt` externs ↔ `docs/api-coverage.md`; any unclassified/untested item fails CI.
- `check_kit_coverage.py`: reconciles `docs/c-api.md` concept table/sections ↔ `@kit` public symbols ↔ tests/examples ↔ `docs/kit-coverage.md`.
- `check_style_coverage.py`: reconciles `Style`/`ComputedStyle` public fields ↔ resolution rules ↔ `to_crater_style`/paint mapping ↔ fixtures (all four columns present for every field).
- `check_ffi_policy.py`: `extern "c"` allowed only in `src/ffi_*.mbt`; no `extern "c"` in `src/kit/**`, `src/ui/**`, `src/demos/**`; public APIs do not return raw pointers; layering rules (`src/kit` imports only `@bui`; `src/ui/**` imports only `@kit`).
- `check_no_rust.py`: no `.rs`/`Cargo.toml`/`Cargo.lock`/`rust-toolchain*` in repo; `scripts/` and CI do not invoke `cargo`/`rustc`; `third_party/bui` has no `bindings/rust`, `platform/a11y`. CI runs one full build in a **container/machine without Rust installed** as hard proof.
- `sync_upstream.py --check` + `check_api_diff.py`.

### 6.6 Memory, Robustness, Fuzz, Soak

- Linux ASan/UBSan runs the full test suite and a storyboard subset (`run-asan.py` from the `moonbit-c-binding` skill).
- Soak: handle counts, RSS curves (10k create/free cycles, 1000 flush/reconcile cycles, long-running animations).
- Dedicated callback lifecycle cases (register → fire → unregister → fire again; free inside callback; repeated release).
- Event fuzz: feed random key/mouse/wheel sequences into demo storyboards (fixed seed), asserting no crash, no leak, no NaN layout.
- Structural assertions and boundary matrices.

### 6.7 Performance

`scripts/bench.py` (same machine, fixed power mode, release):
- Startup to first frame (`--screenshot` wall clock + in-app first frame);
- Total wall clock and per-frame time of each demo's storyboard (compared against external reference times in `goldens/manifest.json`);
- Total fixture suite time; binary size; RSS.
- Thresholds: U7 absolute budgets; D9 ≤2× external reference; exceedances must include profiling conclusions and be registered.

### 6.8 CI Pipeline

| Lane | Trigger | Contents |
|---|---|---|
| **PR fast lane** | Every PR | `moon fmt --check`; `moon check --target native --warn-list +73`; `moon test --target native` (fast set); `check_no_rust.py`; `check_ffi_policy.py`; `check_coverage.py`; `check_kit_coverage.py`; `check_style_coverage.py`; `check_api_diff.py`; `check_rabbita_parity.py`; generator `--check`; build `base` profile; `src/examples/kit_hello` + `kit_headless`; ~20 fixtures + 2 demo golden smoke tests; Linux ASan subset |
| **full lane** | main push / nightly | 3 profile builds; full `moon test`; full ASan; 150+ fixtures; all 27 demos' golden/storyboard; soak/fuzz; bench; Win x64 + Linux x64 |
| **Golden refresh** | Manual | Only handles externally captured PNGs/manifest committed into repo; generates diff report, auto-merge forbidden |
| **Release** | tag | Reproduced per README in clean environment (no Rust); artifact checksums; reproducibility (two runs of goldens on same input identical) |

### 6.9 Build / Environment Record (Probes, 2026-12-19)

- Environment: `moon 0.1.20261215 (721347e)`; CMake 4.3.0; MSVC 14.44.35207 (VS2022); Python 3.13; Git Bash. `moon.mod` new format; `moon.pkg`: `pkgtype(kind: "library")` + `options("native-stub": [...], targets, link: {"native": {"stub-cc-flags": ..., "cc-link-flags": ...}})`.
- BUI build: CMake configure ~55s (`-G "Visual Studio 17 2022" -A x64 -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded -DBUI_BUILD_TESTS=OFF -DBUI_BUILD_EXAMPLES=OFF -DBUI_BUILD_PYTHON_BINDINGS=OFF -DBUI_BUILD_UI=OFF -DBUI_BUILD_QT_BACKEND=OFF -DBUI_A11Y=OFF -DBUI_BUILD_IMGUI=OFF`); `--target bui_kit` build ~1.5 min → `bui_kit.lib` (8.5 MB) + `bui_gpu.lib` + `bui_core.lib`.
- Real end-to-end connectivity (3/3 passed): MoonBit linking three libs + `BK_version()==600` + `BK_node_new/add/child_count/free` + `BK_context_new + BUI_raster_create(200,80) + BK_render + BUI_raster_pixels` non-zero.
- Pitfalls recorded: kit must use `/MT` (`CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded`) otherwise 62 `__imp_*` unresolved; wrappers need `/utf-8` + three include dirs; Git Bash rewrites args like `/m`, `/nologo` (scripts use Python `subprocess`); external package import alias uses `"path" @alias` syntax (`"mizchi/crater-dom" @crater_dom`).
- Ecosystem probes (all in temporary projects under `_analysis/`): css+crater-layout native layout result `a:(0,0,240,50) b:(240,0,60,30)`; `mizchi/image` encode_png passed; `unicode-segmentation` passed; `rabbita/common` passed; `Yoorkin/duplix` failed to compile (11 errors); rabbita internal vdom import E4192.
- Additions from this round's (v3) review: fetched `rabbita_tui@0.1.3` and read `.mbti`/`types.mbt`/`view.mbt` (Style/Edge/Color/merge/vstack/hstack/pad/border/sized/align/place/clip/text/empty/fill/fragment; `Style::merge` sentinel flaw); read `docs/c-api.md` in full (276 lines); counted `const CSS` in 27 demos (2,493 lines/1,880 rules/109 keyframes/70 distinct names; hover 94/23 demos, active 37/17, grid 6/4, transform 298, shadow 192, transition 311, animation 140, letter-spacing 91, var() 78/6, inline-block 16, block 20, no focus/disabled/!important/@media/@import/display:none); read crater-layout's `dispatch.mbt`, `@style.Style` fields and `Style::default()`, `LayoutNode::with_measure` signature.

---

## 7. Quality Assurance System

### 7.1 Test Pyramid

| Layer | What it tests | Method | Gate |
|---|---|---|---|
| L0 static | Formatting/types/warnings/policy/no Rust/layering | `moon fmt` `moon check` `check_ffi_policy` `check_coverage` `check_kit_coverage` `check_style_coverage` `check_no_rust` `check_api_diff` `check_rabbita_parity` | Zero failures |
| L1 unit | Pure logic: `Style` builder/`merge`/`resolve` (inheritance/state/animation), `to_crater_style` mapping, animation interpolation and easing, text line breaking/inline layout, `Val` graph, state machine, `Cmd/Sub` scheduling, `@kit` event decoding | `moon test` | Core module line coverage ≥80%, key algorithm branch coverage ≥90% |
| L2 binding/kit integration | Each wrapper function + lifecycle + event loop + raster drawing + custom nodes + C oracle comparison (including `kit_hello`) | `moon test` (native) + `golden.py oracle` | `@bui` 453/453 functions each ≥1 test; `@kit` concept matrix 100% |
| L3 conformance | Fixture layout/style/animation/text/pixel/state; demos golden/storyboard; rabbita examples | `conformance.py` `golden.py` | U1–U6, D3/D4, R3 |
| L4 security & robustness | ASan/UBSan, leaks, callback UAF, fuzz, soak | `run_asan.py`, etc. | Zero reports |
| L5 performance | Startup/frame/memory/size | `bench.py` | U7/D9 |
| L6 manual | Real window interaction (keyboard/mouse/drag/scroll/IME/zoom/multi-key chords/look and feel) | Per-demo checklist + full pre-release run | All checklist items ticked |

### 7.2 FFI Safety Rules (Mandatory Review Checks)

1. `extern "c"` only in `src/ffi_*.mbt` (root package); `src/kit/**`, `src/ui/**`, `src/demos/**` may only go through `@kit` (or `@bui`) public APIs; `@kit` must contain no `extern "c"`/raw pointers/tokens.
2. Every C handle uses an external object + finalizer; the finalizer frees only C resources; explicit `close()/free()` is idempotent; repeated freeing is safe.
3. Every extern parameter is annotated `#borrow`/`#owned`; C never retains a MoonBit `String/Bytes/FixedArray` pointer beyond the call; borrowed fields like `BKCanvasItem.family/imbuf/video` are kept alive by the wrapper object.
4. Strings crossing the boundary are uniformly UTF-8+NUL `Bytes`; returned C memory is copied by the wrapper and immediately freed (distinguishing borrowed `const char*` from malloc'd `char*`, annotated per function per header comments).
5. Range-check all `Int → c_int/c_uint` conversions; no silent floating-point truncation.
6. Closures stored in C must be `moonbit_incref`'d and `moonbit_decref`'d on unregister/free; tokens increase monotonically and are never reused (prevents ABA); `Map[Int, Handler]` managed in a single place.
7. C→MoonBit callback paths must not panic/abort/throw; unknown tokens are safely dropped and counted (tests assert 0).
8. Wrappers do not call `longjmp/exit/abort`; errors use return codes; callbacks do not hold internal locks; freeing is deferred until after the callback returns.
9. Struct mirrors have `_Static_assert`; constants/enums generated and checked by `gen_bindings.py`.
10. Every FFI bug fix lands a regression test first.

### 7.3 Review Checklist (PR Template)

- [ ] Public API changes explained in `moon info` diff; rabbita-alignment additions update `docs/rabbita-parity.md` or its generation source.
- [ ] Added/modified C bindings: classification, tests, ownership annotations, borrowed lifetimes in `docs/api-coverage.md`.
- [ ] Added/modified `@kit` wrappers: concept attribution, corresponding C symbols, tests/examples in `docs/kit-coverage.md`; must not bypass `@bui` by writing `extern` directly.
- [ ] Added/modified `Style` fields: provide `resolve` rules, layout/paint mapping, and fixtures together, and update `docs/style-reference.md` (`check_style_coverage.py` passes); unimplemented fields must not be public.
- [ ] New UI behavior: attach fixtures (`ComputedStyle` + layout JSON + pixels) or demo golden report; exceptions registered.
- [ ] Layout/painting: attach style/geometry dump comparison first, then pixel comparison.
- [ ] No Rust introduced / no copying upstream doc text: `check_no_rust.py` passes; no dependencies on packages outside the allowlist; `src/kit/README.mbt.md` is original prose.
- [ ] Performance-sensitive paths attach bench changes.
- [ ] If changing upstream pin: follow the full `upstream-sync.md` process.

### 7.4 Upstream Sync and Upgrades

- `upstream.lock`: commit, version, sha256 of 5 headers, sha256 of `features.json`.
- Daily check for new upstream tags/commits opening an issue (no auto-upgrade); upgrade playbook: update pin → `sync_upstream.py` → `build_kit.py` (signature changes surface at wrapper compile time) → `gen_bindings.py` + `check_coverage.py` → add/remove bindings → `check_kit_coverage.py` checks `@kit` → full tests → golden recapture (external) and diff review → version & CHANGELOG; rehearse once before release.
- Versioning: `bui-<upstream version>.<binding revision>` (e.g. `bui-0.6.0.1`).

### 7.5 Bug, Exception, and Regression Discipline

- Bug → land a minimal failing case (unit test/fixture/storyboard frame) before fixing.
- Golden exception JSON: `{demo, frame, reason, owner, created, expires, issue}`; fails on expiry; reviewed in weekly meeting; forbidden to substitute "adding an exception" for fixing.
- Dashboard metrics: K3 coverage, K12 concept coverage, R1 symbol coverage, Style field coverage, U2 max layout error, U3 P0 share, exception count, ghost callbacks, leaked handles, relative bench values.

### 7.6 Risk Register

| # | Risk | Impact | Mitigation | Trigger signal |
|---|---|---|---|---|
| R1 | C API/ABI changes before BUI 1.0 | High | Pin commit; private boundary inside `@bui`; `_Static_assert`; coverage scripts; upgrade playbook | `sync_upstream.py --check` / CHANGELOG |
| R2 | High-level scope creep (implicitly re-creating a browser engine) | High | Contract is demos + declared list; **do not introduce CSS parsing/selectors/cascade**; new visual features must first add a `Style` field + fixture + mapping; delegate layout to `crater-layout`; no Tailwind/rsx/SSR/URL | Features with no demo/fixture need appear; someone proposes "adding a CSS property parser" |
| R3 | Painting capability gaps: transform/group opacity/filter/backdrop/per-corner radii/font weights/letter-spacing | High | Build layer/compositing prototypes in P0 first (`texture/target/effect/mesh`); implement item by item per §2.5.3 or degrade and record; **unimplemented `Style` fields are not public**; declaration in `docs/style-reference.md` | P0 prototype fails / fixture pixels exceed threshold |
| R4 | Text measurement and layout precision (kit fonts vs upstream layout) | High | Use kit's `BUI_text_measure` same-source measurement; inline layout fixtures; font resources shipped with repo; per-glyph drawing for letter-spacing | Text fixture geometry/pixels miss targets |
| R5 | `crater-layout` ineffective on some `Style` fields or inconsistent with expectations | Medium-high | P0 `ComputedStyle`-driven field coverage matrix + fixtures; locally switch to `moon_taffy` or in-house flex subset if necessary | Layout fixtures failing repeatedly |
| R6 | rabbita version drift (API changes after 0.18.0) | Medium | Pin 0.18.0; scripted alignment report; diff table; plugin-style evaluation for upgrades | New upstream release / symbol diff |
| R7 | Callback/closure lifetime and GC root reference defects | High | Token registry + incref/decref rules; dedicated UAF tests; ASan; ghost counts | ASan, sporadic crashes, ghost>0 |
| R8 | MoonBit toolchain evolution (manifest/syntax/linking) | Medium | Pin `moon` version in CI; centralized adaptation in generators; do not use experimental features | Post-upgrade check failures |
| R9 | Cross-platform (Linux/macOS) and compiler differences; MSVC CRT | Medium | CI on both platforms; `/MT` enforced; link generator; macOS in second stage | Linux link failure, `__imp_*` |
| R10 | Build time/binary size (all kit features) | Medium | Tiered profiles; `-ffunction-sections -fdata-sections` dead code elimination; turn off image/video features on demand | CI duration/artifacts over budget |
| R11 | Cost of building text input in-house (caret/selection/IME/undo) | Medium-high | Use native kit widget islands in Phase 1 for full editing capability; start in-house editor only if appearance strictly fails targets (P5 decision gate) | Input-type demos fail appearance/behavior acceptance |
| R12 | Demo scale (24k lines, 27 demos) and timeline | High | Advance in 4 waves; one canary per wave; support first; update parity docs as soon as each demo completes | Wave progress stalls |
| R13 | External goldens inconsistent with current implementation environment (fonts/anti-aliasing/dates) | Medium | Same kit/fonts/CPU raster parameters; manifest records environment; time-sensitive dynamic golden; exception registration | Large-scale golden P2 |
| R14 | License compliance | Medium | Repo-wide GPL-3.0-or-later; upstream notices + third-party NOTICE (Apache-2.0 mizchi packages, rabbita, rabbita_tui inspiration notice); do not copy whole passages of upstream docs | Release audit |
| R15 | **Typed `Style` translation drift**: 27 `const CSS` blocks (2,493 lines/1,880 rules/109 keyframes) hand-translated with errors/omissions/non-equivalent semantics (such as `:hover` 94, `:active` 37, `transform` 298, `box-shadow` 192, `letter-spacing` 91) | High | Per-demo translation cross-reference table (rule → field) in `docs/demos-parity.md`; golden frames + D5 interaction checklist as backstop; `docs/style-reference.md` field lookup; optional `tools/css_audit.py` diff report (dev-time); item-by-item review after translation | Demo pixels repeatedly P2; a demo's styling differs from expected |
| R16 | **Typed animation engine effort/coverage**: `transition` 311, `animation` 140, `@keyframes` 109 (70 names), needing interpolation of colors/lengths/transform/shadow, iteration/direction/fill/delay, and integration with `BUI_anim` | Medium-high | P0 interpolation prototype; first cover interpolable leaf types used by demos and list discrete fields; virtual clock fixtures (U5); translate keyframes per demo | Animation fixture failures; storyboard frame mismatches |
| R17 | **Two-layer drift/duplicate maintenance between `@kit` and `@bui`**: `@kit` may miss updates when upstream C API changes; `@kit` bloats into a second framework | Medium | `@kit` is strictly a shallow wrapper (no own state/cache); `check_kit_coverage.py` concept matrix + item-by-item checks in upgrade playbook; `@kit` introduces no CSS/flex/HTML | `kit_*` examples fail after upgrade; concept gap reports |

### 7.7 Metrics

K3 coverage (453/453); K12 concept coverage (100%); R1 symbol coverage and diff count; Style field coverage (100% across resolution/mapping/fixture columns); fixture count, U2 max error, U3 P0/P1 share, exception count (→0); number of 27 demos passing D gates and translation checklist completeness; ASan report count, ghost callback count, leaked handle count (target 0); performance ratio against external references and absolute budgets; binary size; defect escape rate.

---

## 8. Work Breakdown and Parallelization Suggestions

> Phasing: **Phase 1 = S1 + S2 + S2.5** (`@bui` + `@kit`); **Phase 2 = S3–S7** (rabbita_bui high level and demos).

| Workstream | Contents | Dependencies | Size |
|---|---|---|---|
| S1 Infrastructure/toolchain | Allowlist vendor, `build_kit.py`, link generation, CI, generators (bindings/html), golden/conformance framework, oracles | — | M |
| S2 Binding package `@bui` | P1+P2 (453/453, tests, ASan, docs) | S1 | L |
| S2.5 Low-level package `@kit` | P2.5 (per `KIT_PLAN.md` M0–M7: concept wrappers, examples, `kit-coverage.md`, C oracle reconciliation) | S2 | L |
| S3 High-level core (Phase 2) | Val/Cmd/Sub/App/Html/runtime (P3, based on `@kit`) | S2.5 | L |
| S4 Styling/layout/text/animation | P4 (`@style`, crater mapping, text, animation) | S3 | XL |
| S5 Painting/compositing/ext/widgets | P5 (layers, filters, animation integration, Canvas/Painter/Fx, widget islands, screen) | S3+S4 | XL |
| S6 Support + Demos | P6/P7 (support package + 4 waves of 27 demos + CSS→Style translation) | S3–S5 | XL |
| S7 Docs/release | P8 | All | S |

Parallelization suggestions: S1's oracle/fixture framework can run during S2; S2.5 can start near the end of P2 (wrap bindings as soon as they are available); S3's `@html` generator can be built early at the end of P2; within S4, four tracks — `Style/resolve`, crater mapping, text layout, and animation engine — can run in parallel (unified fixture protocol); S6's Wave 1 starts as soon as S5's Fx/Painter/basic widget islands are usable; Wave 3 waits until widgets and screen stabilize.

---

## 9. First Steps to Execute Immediately Upon Confirmation (Phase 1 P0-A Checklist, Corresponding to `KIT_PLAN.md` M0)

1. Set up repo skeleton (`moon.mod`, `src/moon.pkg`, LICENSE, README placeholder); archive the v2 plan (`docs/archive/PLAN-v2-css.md`); write `sync_upstream.py` to pull the allowlisted C tree and generate `upstream.lock`; wire up `check_no_rust.py`.
2. `build_kit.py` + `gen_link_config.py`: build 3 profiles on Win x64; write a minimal probe in `src/` calling `BK_version()` and passing `moon test --target native`.
3. Build `src/kit/` skeleton and probes per `KIT_PLAN.md` §9 **M0**: `moon.pkg` (imports only `@bui`), `version.mbt`/`theme.mbt` prototypes, `src/kit/README.mbt.md` placeholder; run the five probe groups (kit hello / event callbacks / borrowed lifetimes / theme-text-image / raster drawing), writing conclusions to `docs/build.md` and `KIT_PLAN.md` appendix.
4. `gen_bindings.py` generates the 453 symbol list and empty `docs/api-coverage.md` table (all marked pending), and `check_coverage.py` runs cleanly; empty `docs/kit-coverage.md` table + `check_kit_coverage.py` prototype run cleanly.
5. Write and compile `oracle/kit_hello.c` (C version of c-api.md Hello); set up the MoonBit port skeleton of `src/examples/kit_hello` and a headless output reconciliation script (`cmp`).
6. Once `KIT_PLAN.md` M1 (version/theme/node/context/host/event) is complete, run K13's `kit_hello` reconciliation and K14's 26 event decodings; put Phase 2 P0-B probes and golden capture at the end of Phase 1 / before Phase 2 starts (§4 P0-B).

---

## 10. Self-Review Record (Self-review)

> Item-by-item verification after completing the plan: factual data, technical judgments, feasibility probes, internal consistency. Below are the issues found and fixed, plus items pending verification.

1. **Boundary correction of "all C APIs"**: initially estimated verbally as "300+ functions" across 5 headers; changed to exact script inventory: union of 4 public headers **453** (309/63/76/5), with the 8 symbols of `bui_a11y.h` excluded and reason stated (Rust adapter ABI). Changed "bind everything" into a decidable 453/453 metric (K3).
2. **Remove v1's Rust dependencies**: v1's Plan B (Rust high-level bridge), Rust golden runner, and cargo/rustc build chain are all removed in this round; vendoring switched to allowlist pruning (otherwise `.rs` files in upstream directories would make "no Rust in repo" untrue); added K11 and `check_no_rust.py`, plus hard CI proof in a Rust-free container. Goldens changed to static data captured once externally, with a fallback scheme given for "if no Rust artifacts are used at all".
3. **Prove rabbita cannot be directly reused as a runtime**: actually fetched `rabbita@0.18.0` and wrote native probes: importing `internal/vdom` fails with E4192; `Val` is opaque; `App::mount` is `#cfg(target="js")` only; `App::render` is SSR only; event handlers are `(Unit, &@cmd.Scheduler) -> Unit` and `@cmd.Cmd` cannot be executed externally. Conclusion changed from "depend on rabbita" to "mirror API + reuse only `common` (verified feasible)".
4. **Withdraw duplix selection**: originally planned to use `Yoorkin/duplix@0.2.9` as `Val` backend; measured that on current `moon 0.1.20261215` the package itself fails to compile (11 errors, such as `Node[B] has no method dirty_flag`); switched to in-house incremental graph (~400 lines) and kept semantic comparison tests with rabbita.
5. **Correct integration assumptions about crater**: reading source showed `crater-dom/layout/style_bridge.apply_css_values` handles only 12 properties and cannot be used directly; however `LayoutNode.style` is `@mizchi/css/style.Style` and `LayoutNode` has 40+ setters → switched to constructing `LayoutNode` directly (flex result 240/60 verified with native probe). Also found crater's built-in text measurement is a `char_width_ratio=0.5` monospace estimate with a `#text` prefix heuristic → clarified text must use `MeasureFunc` (kit measurement) + in-house inline layout.
6. **Check rabbita API details**: `@html` has 122 top-level functions (117 element constructors + 5 helpers), `Attrs` has 239 methods (38 events), `style? : Array[String]` joined by `;`, `<style>` function named `style_tag`, `on_click? : Cmd` while other events are `Emit[...]`. Accordingly fixed R2's acceptance criteria and `@html` generation scope; and listed extension events needed by demos but absent in rabbita (hover/mousemove/any_mouse_down/wheel/drag/IME), avoiding misunderstanding "alignment" as "may only use rabbita's existing 11 event params".
7. **Check kit painting capability gaps**: among `GPU_raster.h`'s 76 functions there is no matrix transform API, `TEXT`'s `text_flags` are only BOLD/ITALIC/UNDERLINE, no per-corner radii, no filter/backdrop; while in demos `transform` appears 298 times, `border-radius` 273, `box-shadow` 192, `letter-spacing` 91, `filter/backdrop` 12/7. Listed explicit gaps and countermeasures in §2.5.3, added a "layer/compositing prototype" probe in P0 and risk items R3/R4, avoiding underestimating rendering as "just call it directly".
8. **Verify package versions / dependency coordinates**: `moon.mod` new format and `moon.pkg` syntax verified by measurement (`pkgtype(kind: "library")`, `options(...)`, explicit alias `"pkg" @alias`); `mizchi/css` chosen at 0.8.3 (crater-layout 0.19.3 declares dependency `mizchi/css@0.8.2`, resolved to 0.8.3 in practice and passed on native); PNG encoding chosen `mizchi/image@0.5.0` (measured); line breaking chosen `unicode-segmentation@0.9.0` (measured).
9. **Data consistency review**: Demos 27 / 24,099 lines, 22 storyboards, 14 Fx, 14 Painter, 8 screen/areas, 27 `const CSS` blocks / 2,493 lines / 109 `@keyframes`, Rust side 1,126 / 43,040 / 12,530 / 375 tests — all match script statistics; Appendix B same as v1, unchanged. **Correction**: v2's "33 `<style>` blocks" was a misrecord (demos actually have one `const CSS` per bin, 27 total; `<style>` tags are only constructed in Rust code `style().child(CSS)`, not appearing as HTML text in source).
10. **Second-round review (number by number / mechanism by mechanism)**: found and fixed that `BK_a11y_*` is actually 5 (not 6), `BKCustomEvent` is 12 kinds (not 13), `BK_EV_*` is 26 kinds; confirmed by measurement that planned module layout works (`moon.mod` name `justjavac/bui` + `source = "src"`, subpackages imported with explicit aliases `"justjavac/bui" @bui`, `"justjavac/bui/ui/html" @html`, passing `moon check --target native`); after confirming `style_bridge` is unusable, noted `crater-dom` had been kept as an unnecessary dependency and removed it from `moon.mod` manifest (depends only on `crater-layout` + `crater-core`); confirmed `@html`'s `Attrs` methods include 38 `on_*` (DOM event types), covered in §2.3.5 diff table; confirmed building `@html` generator and in-house `Val` inside single `@ui` package does not conflict with "use ecosystem packages first" (no usable ecosystem package exists for reactivity; layout/line breaking/PNG all use ecosystem packages; starting in v3 the CSS frontend no longer exists, replaced by typed Style); fixed cross-references in §0 (§2.x / appendix letters); unified build profiles to `base/media/full` matching `features.json`; changed risk reference of text input decision gate from R3 to R11.
11. **Still pending P0 measurement (unresolved items, not hidden)**: ① full behavior of BUI external objects + finalizers on current toolchain (only basic FFI/callbacks verified); ② full prototype of transform/opacity/backdrop via `BUI_raster_*` layer/texture/effect compositing (including software raster fallback); ③ whether `BUI_text_measure` measurement for CJK/Emoji/combining symbols is pixel-identical to kit `TEXT` drawing; ④ full field coverage matrix for `ComputedStyle → crater Style` (each display value, grid/table/absolute/inline/order/aspect-ratio/min-max/overflow); ⑤ interpolation coverage of typed animation (color/length/transform/shadow/gradient) and integration with `BUI_anim`; ⑥ Linux x64 kit build and runtime library config equivalent to `/MT`; ⑦ stacking/focus/IME behavior when kit native widget islands are overlaid with custom-drawn canvas; ⑧ external golden capture flow and stability of time-sensitive demos; ⑨ `@kit`'s `BK_geom_set_manager(PACK/GRID/PLACE)` behavior and `ref` decoding details of 26+12 event kinds. All of the above enter the P0 probe list, with conclusions written back to this file and `docs/`.
12. **Switch styling system to typed `Style` (user review feedback, core v3 change)**: verified kit's C API has no CSS (`BUI_kit.h` only has geometry managers for kit's own widgets `BK_geom_set_manager(PACK/GRID/PLACE)` and `BK_node_relayout`, etc.; CSS engine and box layout all live in upstream Rust `blenderui`'s 33,228 top-level lines: `style.rs` 4,391, `paint.rs` 3,728, `layout.rs` 3,665, `selector.rs` 1,949, `anim.rs` 1,919, `css.rs` 592, `transition.rs` 402); demos' styling is 27/27 `const CSS` blocks: 2,493 lines, ~1,880 rules, 109 `@keyframes` (70 distinct names), of which `:hover` 94 (23 demos), `:active` 37 (17), `:focus/:disabled` 0, `!important/@media/@import/display:none` 0, `var(--)` 78 (6 demos), `display:grid` 6 (4 demos), `inline-block` 16, `block` 20, `transform` 298, `border-radius` 273, `box-shadow` 192, `transition` 311, `animation` 140, `letter-spacing` 91, `filter` 12, `backdrop-filter` 7, `clip-path` 18. **Judgment**: no longer port the CSS frontend (parser/selectors/cascade/`var`/`calc`/`@keyframes` sampling), switch to rabbita_tui-style typed `Style` (sparse `Option` fields + builder + right-biased `merge` + `ComputedStyle` resolution: Theme→inheritance→base style→state overlay→animation overlay); keep crater-layout for layout (source-verified dispatch: flex/inline-flex→flex, grid/inline-grid→grid, table→table, others→block; `@style.Style` 60+ fields; `Style::default()` is `Block`/`ContentBox`), **not using** rabbita_tui's terminal cell stack layout (`vstack/hstack/pad/align` cannot express demos' grow/shrink/wrap/gap/absolute/z-index/grid). **Found and fixed in self-review**: rabbita_tui's `Style::merge` uses sentinels (`Default`/-1/0/`align_set`) to detect unset, so **it cannot reset a field to 0/false** (such as padding to zero, opacity 0) → this plan uses sparse `Option` fields with `merge` as `next.or(self)`; `ComputedStyle` resolves "unset" to concrete values before entering layout/painting; `box_sizing` defaults to `ContentBox` matching CSS/crater and mapping layer always writes it explicitly, avoiding lucky default coincidence. Ripple updates: §2.3.3/§2.3.5 (`style? : @style.Style`, `class` for identification only, no `style_tag`, pseudo-class/keyframe differences), R2/R3 (rabbita examples with style strings need rewriting; unstyled examples still only change package names), U1 (four-column field coverage in `style-reference.md`), U5 (typed animation), P4/P5/P6 (task reordering: P4 drops CSS frontend, adds animation engine; P5 drops CSS animation sampling; P6 adds CSS→Style translation checklist), risks R2/R15/R16, Appendices C/E.
13. **Add `@kit` low-level package and `docs/c-api.md` evaluation (user addition)**: read c-api.md in full (276 lines) and cross-checked `BUI_kit.h`: **high reference value, but it is a user manual, not a reference manual** — signatures/ownership/thread constraints follow per-function header comments; c-api.md covers only common usage (not all 453), and its version note lags (says `"0.5.1" today`, pin is v0.6.0) → versions follow `BUI_KIT_VERSION*` macros and `CHANGELOG.md`. Adopted: 17-line concept table + Hello/Images/Video/Screens/Shell/Versioning/Embedding as `@kit` concept coverage matrix (K12) and `src/examples/kit_hello` (K13); operational semantics (`BK_render` returns redraw region count 0=no change, `BK_configure` does not draw, `BK_cancel` focus-loss cancel, `"set_value"` notify, `"events"` raw events, custom node touch modes, image background decode `image_poll/notify/exit`, GIF/WebP auto-play and `BK_anim_*`, video audio thread, version macros/no stability promise before 1.0, "kit always draws into BuiRaster" embedding seam = `@ui` host path, render sinks are another layer and kit widgets don't use them); c-api.md's 40 public node types → `NodeKind` (kit implementation registers 57 classes). **Architectural correction**: original v2 piled both "1:1 bindings + typed safe wrappers" into root package `@bui`; v3 splits into three layers: `@bui` (root package, 453/453 1:1, coverage K3 counts only it) → `@kit` (hand-written shallow wrappers, measured by concept K12–K15, imports only `@bui`) → `@ui` (imports only `@kit`, never touches `@bui` directly); `@kit` does not wrap render sinks in its main path (already bound in `@bui`); `@ui` startup switched to `@kit.Context/Window/CustomClass`; added P2.5, S2.5, K12–K15, `check_kit_coverage.py`, R17, `src/examples/kit_*`, `src/kit/README.mbt.md` (original prose, not copying upstream GPL docs).
14. **Cross-reference and consistency review (v3)**: sections reordered as §2.1 `@bui` → §2.2 `@kit` → §2.3 `@ui` (former §2.2 shifted) → §2.4 styling/layout/text/animation (rewritten from former §2.3) → §2.5 painting (former §2.4) → §2.6 demos (former §2.5); checked throughout all `§2.x`/appendix letter references, K/U/R/D numbering, risk numbers (R15–R17), roadmap dependency chain (P0→P1→P2→P2.5→P3→P4→P5→P6→P7→P8); all `mizchi/css` parser/cascade/animation sampling, `<style>` pipeline, `css-support.md`, `crater-dom` statements from old drafts deleted or rewritten; "zero Rust" approach (goldens captured externally, C oracles) unchanged; `mizchi/css` in dependency list explicitly downgraded to "types only (transitive via crater-layout)"; `rabbita_tui` explicitly "API shape reference only, no dependency".
15. **Open items still to confirm / decidable later**: ① whether `@kit`'s `NodeKind`/property keys get further typed constants (current plan: enums + string keys coexist, thin first then thicker); ② source of `disabled` in `Style` state overlays (HTML `disabled` attribute vs component parameter) decided in P3/P4; ③ whether text input ultimately gets an in-house editor (R11, P5 decision gate); ④ whether `moonbitlang/async` version follows `rabbita` transitively or is explicitly pinned (decided in P0); ⑤ whether `@kit` provides a typed enum for `Window::wm` string keys (currently 1:1 strings + docs, decided in P2.5 by usage frequency).

16. **Phasing adjustment and standalone file `KIT_PLAN.md` (2026-12-19 user instruction: do kit package first, rabbita_bui in phase 2)**: added standalone file `KIT_PLAN.md` (v1.0), spinning `@kit`'s detailed development plan into its own volume: positioning/boundaries, package structure (26 source files + tests), API conventions (naming mapping / handle owned-borrowed rules / value types / return values / versioning), C symbol allocation and design for 18 module groups (26 source files) (version/theme/node/context/host/event/window/raster/text/custom/canvas/menu/tree/textarea/filebrowser/specialised/image/video/sound/screen/shell/a11y/gpu/effect/anim/misc), event and callback bridging (per-kind table for 26 `BK_EV_*`, 12 `CustomEvent` kinds, token/`ref` model), 6 examples and docs, testing/acceptance (concrete K12–K15 evidence + `KIT_PLAN.md` §8.4 DoD), milestones M0–M7, kit-specific risks K-R1..K-R10, open questions Q1–Q8, master C symbol → module allocation table, list of C symbols excluded from `@kit` main API (render sinks 5, raw ref hooks 7, android 4, window_handle 1, 17 total). Synchronized changes in `PLAN.md`: added phasing constraint item (Phase 1 `@bui`+`@kit`; Phase 2 `rabbita_bui`); added phasing row and note in §0; §2.2 references `KIT_PLAN.md` at top and aligns window row (`run_event_loop()/pump()/quit()` are free functions); added `KIT_PLAN.md` to §3 tree; §4 split into **P0-A (Phase 1: kit-related probes)** and **P0-B (Phase 2: `@style`→crater, `ComputedStyle`, animation interpolation, raster layers, `@html`, golden rehearsal)**, with P1/P2/P2.5 in Phase 1 and P3–P7 marked Phase 2, dependency chain split into two segments; §5.1/§5.2/§5.2b/§5.3–§5.5 labeled by phase; §6.1 points to `KIT_PLAN.md`; §8 labels workstream phasing; §9 changed to Phase 1 P0-A checklist (original golden capture moved into P0-B). Other v3 conclusions (typed Style, three-layer packages, K12–K15, R15–R17, etc.) unchanged.

---

## Appendix A: C API Coverage Inventory (by Header/Group, Applied to `@bui`)

| Header | Symbols | Groups (counts) | Binding phase |
|---|---:|---|---|
| `BUI_kit.h` | 309 | window 29, node 24, video 23, tree 21, imbuf 14, theme 13, image 12, set_* 12, textarea 10, sound 10, context 9, canvas 7, ramp 6, custom 6, a11y 5, area 5, rest (icon/tray/shell/menu/popup/scroll/undo/focus/clipboard/file/gesture/ime/text…) | P1 (core) + P2 (rest) |
| `BUI_anim.h` | 63 | motion 27, anim 17, ease 6, timeline 5, spring 5, 1 each of stagger/inertia/tween | P2 |
| `GPU_raster.h` | 76 | raster 48, text 10, gpu 8, texture 4, effect 3, 1 each of target/image/pixmap | P1 (raster/text) + P2 (effect/texture/target/mesh/gpu) |
| `api/bui_c_api.h` | 5 | version 2, render_sink 2, viewport 1 (render sinks belong to another layer, bound only in `@bui`, not in `@kit` main path) | P2 |
| **Total** | **453** | All bound | — |
| `platform/a11y/include/bui_a11y.h` | 8 | **Excluded** (C ABI of Rust adapter; kit's 5 `BK_a11y_*` functions in kit header are already bound) | — |

> The exact symbol-by-symbol table is generated by `gen_bindings.py` (`docs/api-coverage.md`); this table only goes to group level. `@kit`'s concept coverage matrix is in `docs/kit-coverage.md` (reconciled by `check_kit_coverage.py`, not mixed into the 453 table).

## Appendix B: 27 Demos Migration Inventory

| # | demo | Lines | CSS lines | Wave | Key features | Storyboard |
|---:|---|---:|---:|---:|---|:---:|
| 1 | shaders | 129 | 8 | 0 | Fx×3, typed Style, hover/mouse/click | — |
| 2 | glass | 86 | 18 | 1 | Fx, backdrop, input(range/checkbox), button | — |
| 3 | pipeline | 229 | 8 | 1 | Painter node graph/Bezier/text/progress | — |
| 4 | editor | 317 | 28 | 1 | Fx, Painter, keyframes/timeline, MotionValue | — |
| 5 | gambit | 567 | 4 | 1 | Fx, GPU RenderTarget, half-resolution pass | ✅ |
| 6 | failed | 416 | 81 | 1 | Fx, Keyframes, popup, click/key | ✅ |
| 7 | velvet | 294 | 82 | 1 | Fx, menu keyboard navigation, Theme variables | ✅ |
| 8 | phantom | 333 | 66 | 1 | Fx, multi-font text, menus | ✅ |
| 9 | morning | 497 | 37 | 1 | Painter, MotionValue/spring, gestures | ✅ |
| 10 | clock | 637 | 95 | 1 | Painter, Keyframes, Theme variables, toggles | ✅ |
| 11 | headphones | 618 | 94 | 1 | Painter, draggable knobs/faders, dual themes | ✅ |
| 12 | dream | 751 | 129 | 2 | Fx, Motion, backdrop, GPU target, images | ✅ |
| 13 | ascii | 381 | 57 | 2 | Fx, Painter glyph field, backdrop | ✅ |
| 14 | tasks | 981 | 238 | 2 | Motion, animations, input/keyboard, lists | ✅ |
| 15 | hud | 976 | 204 | 2 | Fx, typed Style, notification/tray, Painter minimap | ✅ |
| 16 | intro | 737 | 105 | 2 | Fx, Motion, scroll inertia, GPU target | ✅ |
| 17 | aero | 829 | 127 | 2 | Fx, Painter, backdrop, media controls, shell | ✅ |
| 18 | amp | 823 | 106 | 2 | Painter, EQ/spectrum, dragging, animations, docked windows | ✅ |
| 19 | y2k | 706 | 170 | 2 | Fx, backdrop, Painter, input | ✅ |
| 20 | bui_timer | 1,326 | 109 | 3 | screen/areas, widgets, Painter, shell | ✅ |
| 21 | bui_chat | 1,271 | 130 | 3 | screen/areas, Painter levels, widgets | ✅ |
| 22 | bui_calendar | 1,314 | 95 | 3 | screen/areas, widgets, dragging, wall-clock time | ✅ |
| 23 | bui_files | 1,805 | 114 | 3 | screen/areas, file tree, image thumbnails, widgets | ✅ |
| 24 | bui_mail | 1,463 | 92 | 3 | screen/areas, full widgets, dragging, undo | ✅ |
| 25 | bui_notes | 1,697 | 148 | 3 | screen/areas, table/board, widgets, input | ✅ |
| 26 | bui_writer | 1,958 | 92 | 3 | screen/areas, rich text, Painter, widgets | ✅ |
| 27 | bui_sheet | 2,174 | 56 | 3 | screen/areas, Painter, formula engine, widgets | ✅ |

> "CSS lines" is the line count of each demo's `const CSS` string (2,493 lines total); Wave assignment same as v1; per-demo CSS→Style translation cross-reference in `docs/demos-parity.md`.

## Appendix C: Ecosystem Package Selection Record

| Purpose | Selected | Version / License | Measured on native | Alternatives / Rejected |
|---|---|---|---|---|
| Styling model (API shape reference) | `moonbit-community/rabbita_tui` (**read-only reference, no dependency**) | 0.1.3 / Apache-2.0 | Read `.mbti`/`types.mbt`/`view.mbt` | Do not adopt its terminal cell layout (`vstack/hstack`); do not adopt its sentinel-style `merge` |
| Typed styling/resolution/animation | In-house `@style` (`Style`/`ComputedStyle`/`resolve`/`Keyframes`/`Transition`) | — | Implemented in P3/P4; prototype in P0 | No usable ecosystem package (both reactivity and styling model in-house, API aligned with rabbita_tui shape) |
| CSS parser/selectors/cascade/animation | **Not needed** (not implemented) | — | — | Only `mizchi/css` types `style.Style`/`values` used by crater |
| Layout | `mizchi/crater-layout` (+ `crater-core`) | 0.19.3 / Apache-2.0 (Taffy derivative) | ✅ flex probe | Alternative `Milky2018/moon_taffy@0.5.3`; rejected `yoga-mbt`, `chicle` |
| Event data types | `common` from `moonbit-community/rabbita` | 0.18.0 / Apache-2.0 | ✅ `Mouse` probe | Mirrored in this repo if upstream changes |
| Line breaking | `moonbit-community/unicode-segmentation` | 0.9.0 / Apache-2.0 | ✅ `line_breaks` | `moonbitstack/moonucd/linebreak` |
| PNG encoding | `mizchi/image` | 0.5.0 / Apache-2.0 | ✅ `encode_png` | `moonbitstack/moonimage`, `TryAndRun-TvT/png-moon` |
| Incremental values | In-house | — | — | ❌ `Yoorkin/duplix@0.2.9` (compile failure, 11 errors) |
| Text measurement/drawing | BUI kit (`BUI_text_*`/`BUI_raster_text*`) | Bundled with kit (GPL-3.0-or-later) | ✅ probes above | `mizchi/font`, `moon_cosmic` (not needed, and would mismatch kit rendering) |

## Appendix D: MoonBit Engineering Conventions Quick Reference (Measured on Current Toolchain)

- `moon.mod` new format (old `moon.mod.json` gets migrated by `moon fmt`); module `name = "justjavac/bui"`, `preferred_target = "native"`, `supported_targets = "native"`, `source = "src"`; dependencies written in `import { ... }`.
- `moon.pkg`: `pkgtype(kind: "library" | "executable")`; `import { "path" @alias, ... }` (packages with hyphens use explicit `@alias`, e.g. `"mizchi/crater-dom" @crater_dom`); `options("native-stub": [...], targets: { "ffi_core.mbt": ["native"], ... }, link: { "native": { "stub-cc-flags": "...", "cc-link-flags": "..." } })`; subpackages referencing parent package: `import { "justjavac/bui" @bui }` (same for `src/kit/moon.pkg`; verified `ui`/`ui/html` subpackage import pattern in `spike_pkg`).
- `extern "c" fn` private declarations + public safe wrappers; `FuncRef` + non-capturing lambda as C function pointer with closure passed as second arg; C side calls `cb(data, ...)` (first arg is the MoonBit closure object) — verified passing.
- Closures stored on the C side must be `moonbit_incref`/`moonbit_decref`'d.
- Common commands: `moon fmt`, `moon check --target native --warn-list +73`, `moon test --target native`, `moon info --target native`; ASan uses `moonbit-c-binding` skill scripts.
- Scripts always use Python `subprocess` to invoke cmake/cl/moon, avoiding Git Bash path argument rewriting.

## Appendix E: Glossary

| Term | Meaning |
|---|---|
| kit | BUI's C runtime (`kit/`) |
| Binding package `@bui` | Root package `justjavac/bui` (`src/`): 1:1 bindings for all 453 C APIs |
| Low-level package `@kit` | `justjavac/bui/kit` (`src/kit/`): directly usable low-level package, aligned with `docs/c-api.md` concepts (`Node`/`Context`/`Host`/`Window`/`Raster`/`CustomClass`/`Event`/…) |
| `@style` | `justjavac/bui/ui/style`: typed styling leaf package (`Style`/`ComputedStyle`/`Theme`/value types/`Keyframes`/`Transition`/`resolve`) |
| `Style` | Authoring-surface sparse style patch (`Option` fields + builder + `merge`) |
| `ComputedStyle` | Concrete values after `Style` is resolved via `Theme`/inheritance/state/animation, for layout mapping and painting |
| TEA | Elm architecture: Model / Msg / update / view / Cmd / Sub |
| `Val[A]` | rabbita's lazy incremental value (our mirrored implementation) |
| `Emit[Msg]` | `(Msg) -> Cmd`; `emit(msg)` can serve both as an event parameter and as an enqueuer |
| `Html` / `@html` | rabbita's virtual DOM value and element constructor package; we mirror its API with an in-house VNode; `style? : @style.Style` |
| `@ui` | Our rabbita-core counterpart package `bui/ui` |
| `@ext` | Native extension package (Canvas/Painter/Fx/Screen/Areas/widgets/Shell/headless) |
| Native widget island | Mechanism placing real kit widget nodes onto layout rects inside a canvas-rendered page |
| golden | Static reference frame captured externally (pure data) |
| P0/P1 pixel levels | Exact match / tolerance match (§5.5) |

---

## Implementation Status (2026-12-20)

### Phase 1 Wrap-Up: ASan and Oracles
- **ASan**: `scripts/build_kit.py --asan` builds `build/kit-full-asan` (`/MD` + `/fsanitize=address /Z7`); `scripts/run_asan.py [--with-examples]` runs all tests and headless examples under ASan. Critical on Windows: `/MT + /fsanitize=address` links but is inactive at runtime (verified), so BUI side must use `/MD`; `cc-link-flags` comes after linker `/link`, requiring explicit addition of `clang_rt.asan_dynamic-x86_64.lib`, `clang_rt.asan_dynamic_runtime_thunk-x86_64.lib`, `msvcrt.lib`, `ucrt.lib`, `vcruntime.lib` and removing static UCRT via `/NODEFAULTLIB:libcmt.lib /NODEFAULTLIB:libucrt.lib`; before running, add the directory of `clang_rt.asan_dynamic-x86_64.dll` to PATH. Currently 128/128 tests + 8 examples have zero reports; `__asan_report` instrumentation confirmed inside libraries (kit 1803 / gpu 140 / core 134 sites).
- **Oracles**: 6 pure C oracles in `oracle/` (`kit_hello`/`kit_headless`/`kit_gallery` dark+light/`kit_canvas`/`kit_custom`/`kit_screen`); `scripts/check_oracle.py` compares against MoonBit example output files and normalized stdout — **6/6 byte-identical**.
- Verification manual in `docs/testing.md` (commands, baselines, Windows ASan notes, manual checklist for environments with a display).

### Phase 2 Kickoff (P0-B Probes + Initial P3, 2026-12-20)
- **Dependencies**: `moon.mod` adds `mizchi/crater-layout@0.19.3`, `mizchi/crater-core@0.19.3`, `mizchi/css@0.8.2` (transitively resolved version; PLAN originally wrote 0.8.3), `moonbit-community/rabbita@0.18.0` (reusing only `rabbita/common` types + as HTML interface alignment baseline, snapshot stored in `scripts/rabbita_mbti/`).
- **P0-B probe conclusions**:
  - `ComputedStyle`/`Style`/`Theme`/`resolve` (inheritance/state overlays/anim patch priority) table-driven tests pass (`src/ui/style/style_test.mbt`).
  - `ComputedStyle -> to_crater_style -> LayoutNode/LayoutTree::calculate_layout` verified passing: flex row grow (a=240/ b=60), flex column + gap + justify/align + padding, percent (CSS percentages mapped by `/100` to crater fractions), min/max, display:none, absolute/inset, grid `fr+Px`, border-box; crater's `Layout.x/y` are **parent-relative** coordinates, so the render layer must accumulate absolute coordinates.
- **Initial P3 deliverables**:
  - `@style` (`src/ui/style`): `Color` (hex/rgba), `Dim`, `Edge`, `Display/Position/Direction/Wrap/Justify/Align/AlignContent/AlignSelf/Overflow/BoxSizing/TextAlign/WhiteSpace/TextOverflow/GridTrack/GridPlacement`, `Paint`, `Border`, `Shadow`, `StateFlags`, `Theme` (dark/light), sparse `Style` builders (display/flex/grid/box model/inset/painting/text/state/merge), `ComputedStyle`, `resolve/apply_patch`, `to_crater_style`, `LayoutSpec/LayoutBox/compute_layout/LayoutBox::find/flatten`.
  - `@html` (`src/ui/html`): `Html` (HText/HElement/HFragment/HNothing), `Attrs` (style/id/class/title/hidden/generic attributes/event table), `EventData`, `InputType/Target/Scope`, `IsChildren`, `render_to_string`, `text/fragment/node/memo/memo_by/nothing`; `scripts/gen_html.py` generates **116 element constructors** from `scripts/rabbita_html.mbti` (`style? : @style.Style`, remaining optional attributes stored into `Attrs`, event params accept `on_cmd/on_mouse/on_key/on_scroll/on_text/on_bool/on_double`), `--check` guards against drift.
  - `@cmd` (`src/ui/cmd`): `Cmd` (None/Batch/Effect/Delay), `EffectKind`, `Emit[Msg]` (`run`/`map` and can directly call `emit(msg)`), `Scheduler`, `none/batch/delay/custom_cmd`; `effect/perform/attempt` keep signatures, temporarily no-op implementations (native async scheduling pending P4).
  - `@sub` (`src/ui/sub`): `Sub` data model, `Scope/RunningSub/SubLoader`, `none/batch/every/on_animation_frame/on_key_down/on_key_up/on_mouse_move/on_resize/on_scroll/on_visibility_change/custom_sub` (two URL items not provided per plan); runtime driver pending P4.
  - `@common` (`src/ui/common`): re-exports `Mouse/Keyboard/Scroll/Viewport/Pos/Id/InstId/Enumerate` from `rabbita/common` (type identity identical).
  - `@ui` (`src/ui`): `Val` (pull-based + memoized by `Eq`: `constant/map/map2..9/view/view2..9/switch/switch_by/enumerate/enumerate_by`; `assoc/assoc_by` pending P4), `Status`/`Resource`, `create_state*`/`create_pure_state`/`create_variable`/`create_resource`, `App::new`/`new`/`elmish`, global job queue (`Cmd` returned by `emit` is only enqueued when executed, so `delay(emit(msg), ms)` has correct semantics), `drain/tick/reset_runtime`, headless `App::mount_headless -> Session` (`flush/pixels/html/markup/texts/has_text/bounds/bounds_by_text/click/mouse_move/key/tick/free`), window `App::run` (custom node fills window, draw relayouts + paints, event maps to the same dispatch, `custom_request_frame` repaints). Runtime resolves styles on the HTML tree (tag default styles + author `Style`) → layout (text leaves override width/height with `@kit.text_measure` single-line measurement) → immediate drawing on `@kit.Raster` (background solid/first gradient color, rounded corners, borders, `box_shadow`, text baseline/alignment/bold-italic-underline) → hit testing + event bubbling + state update + relayout and repaint.
  - Examples: `src/examples/rabbit_counter` (rabbita counter with only package name changed, headless `--out FILE [--clicks N]`), `src/examples/rabbit_counter_styled` (typed Style, hover/active declarations, crater flex layout, click counting); both build, run, and render legible PNGs.
  - Report: `scripts/check_rabbita_parity.py --write` generates `docs/rabbita-parity.md` (top-level symbols: root 14/14, html 122/123 (`style_tag` excluded), cmd 9/9, sub 11/13 (URL excluded)).
  - Tests: 128/128 (root 13, @kit 90, @style 13, @html 5, @ui 7); 128/128 + 8 examples pass under ASan.
- **Known P3 gaps (see `docs/rabbita-parity.md`)**: `Val::assoc/assoc_by`, subset of `Attrs`' 239 methods, `Status::equal/tag`, `cmd` internal Op/Runner/Injector/Async, `Sub` driver, hover/active/focus runtime flags, multi-line text wrapping/UAX#14, gradient/transform/filter/clipping/scrolling, `Transition/Keyframes` API, native widget islands (input/textarea editing), `@ext` package, demos/golden/storyboard; P0-B's animation interpolation prototype and raster layer/compositing prototype still to do.

### P3 Gap Closure (2026-12-21)

- **Full @cmd model** (`src/ui/cmd/cmd.mbt`): rewritten as `Cmd{Batch,Invoke}` + `Op` handler table (`invoke/settle/resume_/identify/debug`, `Op::Op()` defaults all to raise `Unhandled`, `on_*` installs/wraps) + `Runner` (`invoke/settle/resume_/identify`) + `Extension` extensible enum (`Delay/LegacyEffect/LegacyMessage`) + `Context`/`Scheduler` traits (`add/queue_command/set_url_*_injector`) + `Injector`/`Settled`/`HydrateExn` + `Cmd::flatten/to_repr` (`Debug` impl) + `Emit::run/map`. `effect/perform/attempt` integrated with `moonbitlang/async` (added `moonbitlang/async@0.22.10` to `moon.mod`), via `run_async` (`@core_async.run_async_main`) blocking to completion in a synchronous host and feeding results back into the update loop through `sched.add`; long-lived async event loop / real I/O integration remains in P4.
- **@sub runtime driver** (`src/ui/subs_runtime.mbt`): `@sub.set_builtin_driver(builtin_driver)` installed at package init; all built-in subscriptions driven: `every` (virtual clock `tick`/`Session::tick`, supports unload), `animation_frame`, `key_down/key_up`, `mouse_move`, `resize`, `scroll`, `visibility_change`; `create_state` calls `diff_subs` on init and after each model update (unload / update_tagger / load), `custom_sub` goes through `RunningSub::unload/update_tagger`; `Session` events (`mouse_move/key/scroll/resize/wheel/hidden/tick`) do window-level fan-out and `drain`; `active_subscriptions`/`reset_runtime` for tests.
- **@ui value layer and state**: `Val::assoc`/`Val::assoc_by` (`immut/vector.Vector` inputs and outputs, child `Val`s cached by key, output sequence memoized by `Eq`; `assoc_by` derives key via `by~`); `Status::equal/not_equal/tag` (`Eq`/`Enumerate` extensions).
- **Full @html**: `scripts/gen_html.py` now also generates `attrs_gen.mbt`, covering all 239 `Attrs` methods of rabbita (225 generated + 14 hand-written: `build/class/id/title/hidden/inner_html/style/style_attr/attribute/data_set/value_prop/value_int/scope/target`), `--check` verifies both generated files; `Html::equal/not_equal` compares recursively (attribute values, `Style` by value Eq, events by registered name); `Html::from_vnode/to_virtual_dom` and `style_tag` registered in `docs/rabbita-parity.md` as intentionally not provided (native runtime has no virtual DOM / no CSS); `@style.Style` derives `Eq`.
- **App alignment**: `App::mount(element_id)`/`App::hydrate()` serve as source-compatible entry points launching the same native window (ignoring DOM mount point).
- **Runtime interaction state**: render/hit phase maintains hover/active/focus/disabled flags per node (derived from pointer position, press/release, focused node, `disabled`/`aria-disabled`), passed to `@style.resolve(flags=)` for overlay; `Session` provides `hovered/focused/state_flags` queries; disabled nodes do not fire `click`; window mode reuses the same event path.
- **Verification**: `moon test --target native` 146/146 (root 13, @kit 90, @style 13, @html 8, @cmd 4, @ui 18); `python scripts/gen_html.py --check` OK (116 constructors + 225 generated Attrs methods); `python scripts/check_rabbita_parity.py`: root 14/14, html 122/123 (1 excluded), cmd 9/9, sub 11/13 (2 excluded), unexcluded gaps in top-level symbols and methods **0**; `python scripts/check_oracle.py --no-cmake` 6/6 byte-identical; `check_coverage.py` 448/448, `check_no_rust.py` OK; both `rabbit_*` examples build and run normally (`rabbit_counter_styled --out ... --clicks 3` outputs `clicks=3 text=Counter,-3,+,-`).
- **Remaining (P4/P5)**: real async I/O scheduler integration, multi-line line breaking/UAX#14, `Transition/Keyframes` API and animation engine, gradient/transform/filter/clipping/scroll painting, native widget islands (input/textarea editing/IME), `@ext` package, migration of 27 demos and golden/storyboard comparison, `docs/demos-parity.md`, CI workflow, cleaning up leftover `moon check` warnings (currently 319, mostly test `test_unqualified_package` lint and existing `@kit` `pub_struct_all_private`/deprecated notices).

### P4 Progress: Text Layout and Animation Engine (2026-12-21)

- **Text layout** (`src/ui/text_layout.mbt`, added `moonbit-community/unicode-segmentation@0.9.0` to `moon.mod`):
  - `layout_text(s, cs, max_width?, max_height?) -> LaidOutText` (`lines: Array[TextLine]`, `width/height/ellipsized`): collapses/preserves whitespace and line breaks per `white_space` (Normal/NoWrap/Pre/PreWrap), UAX#14 line breaking (`line_breaks`) into break units, greedy line wrapping; overly long unbreakable words force-broken by grapheme clusters (`graphemes`); `text_overflow: Ellipsis` supports single-line and max-height truncation (`…` backed off by grapheme to fit width); `letter_spacing` included in `measure_line_width` (`n-1` gaps); measurement results cached by `(family, size, flags, text)` (`clear_text_metrics_cache`).
  - **Runtime integration** (`src/ui/runtime.mbt`): `UiNode/RNode` carries `laid : LaidOutText?`; `build_nodes` accepts `wrap_widths` (available width from previous round for each text leaf); `layout_html` iterates layout with `parent_inner_width` (parent border-box minus padding/border) as wrap width (max 4 rounds, converges when width change <0.01px); `paint_text` draws line by line (line height `font_size * line_height`, vertical centering baseline, Left/Center/Right alignment; draws character by character when `letter_spacing != 0`).
  - **Tests**: `text_layout_test.mbt` 10 cases (single-line/whitespace collapse/wrap at spaces/CJK UAX#14/grapheme force break/Pre line breaks/NoWrap+Ellipsis/max-height truncation/letter-spacing/empty string); `runtime_test.mbt` 2 cases (auto wrap in narrow container with height growth, Pre line-break rendering); full `moon test` 169/169.
- **Animation engine** (`src/ui/style/anim.mbt`):
  - `Easing` (Linear/Ease/EaseIn/EaseOut/EaseInOut/CubicBezier/Steps, cubic Bezier solved with 24 bisection iterations); `Transition{property,duration_ms,easing,delay_ms}` (`new/every/with_easing/with_delay`, `transition_all="all"`); `Keyframes{name,frames}` (sorted by offset, missing endpoints fall back to base); `Animation{keyframes,duration_ms,easing,delay_ms,iterations,direction,fill_mode}` (`iterations<0` is infinite; `progress_at` handles delay, finite/infinite iterations, parameterized `ease` progress, `AnimDirection::Normal/Reverse/Alternate/AlternateReverse`, `FillMode::None/Forwards/Backwards/Both`); `interpolate_computed(a,b,t)` interpolates numbers/colors/Dim(same unit)/Edge/Border/Paint(same stops)/Shadow(same length)/font sizes, etc., switching discrete properties at t≥0.5; `Keyframes::sample`/`Animation::sample_style`.
  - `Style`/`ComputedStyle` add `transition : Array[Transition]?`/`animation : Array[Animation]?` fields and `Style::transition(...)`/`.animation(...)`/`.keyframes(kf, ms)`; `merge` right-biased.
  - **Runtime integration** (`src/ui/anim_runtime.mbt` + `Session::compute_nodes`): each frame first runs an unoverridden discovery layout to collect baseline `ComputedStyle` for each path; compares against `prev_styles` to start/advance transitions (matches property names `all/opacity/color/background(-color)/border-color/border-radius/width/height/padding/margin/font-size/line-height/letter-spacing/box-shadow`, retargeting from currently effective style); `base.animation` drives keyframe overrides; override styles participate in layout and painting via `layout_html(overrides)`. `Session::tick(ms)` advances virtual clock and repaints; window `App::run` calls `tick(16)` every frame while `has_active_animations()` and chains with `custom_request_frame`.
  - **Tests**: `style/anim_test.mbt` 8 cases (easing/interpolation/discrete switching/Transition/Keyframes/progress and direction/sampling and builder/merge); `runtime_test.mbt` 3 cases (background color transition frame-by-frame pixels, keyframe without fill falls back, forwards fill retains final frame).
- **Verification**: `moon test --target native` 169/169 (root 13, @kit 90, @style 21, @html 8, @cmd 4, @ui 33); `gen_html.py --check` OK; `check_rabbita_parity.py` unexcluded gaps 0; `rabbit_counter_styled --out ... --clicks 2` and `kit_hello` render normally; `check_no_rust.py` OK.
- **P4 remaining**: `text-transform`/bidi text/multi-font fallback, full-field four-column reconciliation of `docs/style-reference.md` + `check_style_coverage.py`, layout fixture set `conformance/fixtures/layout/*`, reconcile/state preservation/keyed diff, full-semantics fixtures for `computed`; P5 (gradients/transform/filter/clipping/scrolling/z-index, `@ext`, native widget islands) and demos/golden not started.

### P4 Wrap-Up and Start of P5 Painting (Evening of 2026-12-21)

- **P4 wrap-up**:
  - `text-transform`: `TextTransform{None,Uppercase,Lowercase,Capitalize}`, `Style::{text_transform,uppercase,lowercase,capitalize}`, `ComputedStyle.text_transform` (inheritance/resolution/discrete interpolation), ASCII case mapping applied up front in `layout_text`; `text_layout_test` +1.
  - Style coverage reconciliation: added `scripts/check_style_coverage.py` (parses `Style`'s 62 fields → ComputedStyle / apply_patch / crater layout / paint-text-animation / inline builders, `--check` verifies doc sync, 0 gaps) and generated `docs/style-reference.md` (coverage overview, field table, value type semantics, known limitations).
  - Layout fixtures: `src/ui/style/layout_fixture_test.mbt` 8 cases (flex wrap, shrink equal split, justify space-between, order, absolute right/bottom, grid fr+px rows and columns, gap_xy, aspect-ratio).
  - Note: rendering uses "rebuild per frame + `Val` memoization" rather than persistent DOM patching, so no keyed DOM diff is performed; node states (hover/active/focus/disabled, transitions/keyframes) are maintained at runtime by path and events.
- **Start of P5 painting** (`src/ui/runtime.mbt`):
  - Recursive painting: subtrees painted in parent-child structure, siblings stably sorted by `z_index`; elements with non-Visible `overflow` clip subtrees via `Raster::set_clip` with nested intersection restore.
  - Background gradients: `Paint::sample(t)` (`@style/anim.mbt`) linearly interpolates stops, and runtime projects onto four corners per CSS angle (0deg upward, 90deg rightward) then calls `Raster::gradient` bilinear gradient (square clipping, no rounded clip).
  - `opacity`: bg/border/shadow/text multiply alpha by element opacity (per-primitive approximation of group transparency); inset `box_shadow` approximated as inner stroke.
  - Tests: `runtime_test.mbt` +4 (z-index stacking, two endpoint colors of linear gradient, opacity blending, overflow clipping).
- **Verification**: `moon test --target native` 182/182 (root 13, @kit 90, @style 29, @html 8, @cmd 4, @ui 38); added `scripts/verify_all.py` running 7 gates in one click (tests, C API coverage 448/448, @kit coverage, no Rust, gen_html --check, rabbita parity 0 gaps, style coverage 0 gaps), all OK; `rabbit_counter_styled` and `kit_hello` render normally; `docs/style-reference.md` and `docs/rabbita-parity.md` refreshed.
- **Still incomplete in Phase 2**: P5 remainder (`transform`/`filter`/`backdrop`/`clip_path`/scroll offset and scrollbars/different per-corner radii/`mix-blend-mode`/non-ASCII `text-transform`), `@ext` (Canvas/Painter/Fx/Screen/Areas/GPU), native widget islands (wiring kit controls such as input/textarea/slider), `docs/demos-parity.md`, `demos/support` (storyboard/CLI/PNG/golden comparison), migration of 27 demos in P6/P7 (~24k lines of upstream Rust demos), P8 CI workflow and release process.


### P5 Progress: transform and filter (2026-12-21)

- **`@style` types and builders** (`src/ui/style/transform.mbt`, `style.mbt`, `computed.mbt`, added `moonbitlang/core/math` to `moon.pkg`):
  - `TransformFunc{Translate(Dim,Dim), TranslateX/Y(Dim), Rotate(Deg), Scale(x,y), ScaleX/Y, Skew(ax,ay), Matrix(a,b,c,d,e,f)}`, `Transform{funcs}` (`new/from_funcs/is_empty/then/translate/translate_x/translate_y/rotate/scale/scale_xy/skew/matrix`), and `Matrix2D{a,b,c,d,e,f}` (`identity/translate/mul/apply/invert`); `Transform::to_matrix(width, height)` composes in CSS order around element center `(w/2,h/2)`, with percentage translations relative to the element's own size.
  - `Filter{Blur, Brightness, Contrast, Grayscale, Sepia, Invert, Saturate, HueRotate, Opacity, DropShadow(Shadow)}`.
  - `Style` / `ComputedStyle` add `transform` and `filter` fields (`Style::transform/translate/rotate/scale/scale_xy/skew` and `filter/filters/blur/brightness/contrast/grayscale/sepia/invert/saturate/hue_rotate/drop_shadow`); `transition_property_changed` supports `"transform"` and `"filter"`; `interpolate_computed` interpolates `transform`/`filter` function by function (mismatched function shapes switch discretely per CSS; `none` interpolates by identity of the same-kind function, e.g. `translate` from 0 to 80, `blur` from 0 to 4).
- **Painting runtime** (new `src/ui/paint_fx.mbt`; reworked `src/ui/runtime.mbt`):
  - Nodes with `transform` and/or `filter` are first drawn into an offscreen premultiplied-alpha `@kit.Raster` layer allocated for the node bounding box (plus filter safety margin), containing its own background/border/shadow, children, and text; `overflow` clipping and ancestor clips are mapped into layer coordinates.
  - Filter chain executes in software in declaration order: `Blur` separable Gaussian blur (σ=radius, transparent outside bounds), `DropShadow` offset/Gaussian-blurred/tinted then placed underneath, other color filters unpremultiply premultiplied pixels → straight-color transform → premultiply again (including `Opacity`).
  - When `transform` is present, compute the affine matrix in layer coordinates, back-compute output bounding box and do per-pixel inverse mapping + bilinear sampling of the premultiplied layer, then composite back to parent raster with `Raster::image`; singular matrices are not drawn. Without `transform`, composite directly 1:1 at layer origin.
  - Drawing coordinates gain `(ox, oy)` offset parameters threaded through `paint_children/paint_node_direct/paint_text/paint_element`, allowing offscreen layers to reuse the same drawing logic.
  - Hit testing `hit_test` inverse-transforms a node's and its ancestor chain's `transform` before testing boxes, so translated/rotated/scaled elements click and hover correctly.
- **Tests**: `src/ui/style/transform_test.mbt` +2 (matrix/inverse matrix/percentage/skew/shape placement, plus transform/filter interpolation and `none` identity interpolation); `src/ui/transform_fx_test.mbt` +7 (pixel-level translate (including children and click hit testing), rotate+scale, grayscale/brightness/invert/contrast, blur bleed + drop-shadow darkening, transform transition midpoint/final state).
- **Docs and verification**: `check_style_coverage.py` descriptions updated and `docs/style-reference.md` regenerated (64 fields, 0 gaps); `moon test --target native` **189/189** (root 13, @kit 90, @style 31, @html 8, @cmd 4, @ui 43).
- **P5 remaining**: `backdrop-filter`, `clip-path`, scroll containers/scrollbars, per-corner different radii, configurable `transform-origin`, `perspective`/3D, `mix-blend-mode`, `@ext` (Canvas/Painter/Fx/Screen/Areas), native widget islands (input/textarea editing/IME), migration of 27 demos and golden screenshot comparison, P8 CI. Offscreen layers are allocated per node per frame; caching/reuse can be added later.


### P5 Complete: Compositing/Painting, Scrolling, @ext, and Native Widget Islands (2026-12-21)

- **`@style` value types and fields** (`src/ui/style/types.mbt`, `transform.mbt`, `style.mbt`, `computed.mbt`, `anim.mbt`, `bridge.mbt`, 70 fields covered with 0 gaps):
  - `Corners` (per-corner radii), `Origin` (transform-origin), `ClipPath{Inset,Circle,Ellipse,Polygon}`, `MixBlendMode` (16 modes); `Paint::RadialGradient` (radial gradient).
  - `Style`/`ComputedStyle` add `corners`, `transform_origin`, `perspective`, `clip_path`, `mix_blend_mode`, `backdrop` and all builders (`.corners/.corner_radius/.transform_origin/.perspective/.clip_path/.mix_blend_mode/.backdrop_filter/.backdrop_filters/.backdrop_blur/.backdrop_saturate/.rotate_x/.rotate_y/.translate_z/.translate_3d/.scale_3d`).
  - `Transform` adds 3D functions (`Perspective/RotateX/RotateY/TranslateZ/Translate3d/Scale3d`), `Matrix2D`/`Homography` projective matrices (`to_homography(_origin)`/`invert`/`mul`/`apply`); `anim.mbt` interpolates transform/filter/backdrop/corners/origin/clip-path/perspective (including `none` identity interpolation); `anim_runtime` transition properties support the new names.
- **Painting runtime** (new `src/ui/paint_p5.mbt` + reworked `runtime.mbt`):
  - **backdrop-filter**: before drawing an element, read pixels inside the parent raster box (extracted with filter safety margin outward, processed by software filters, feathered by rounded-corner/clip-path mask) and write back.
  - **clip-path**: Inset/Circle/Ellipse/Polygon (2×2 supersampling anti-aliasing) as layer alpha mask, also participating in hit testing.
  - **Per-corner radii**: `Corners` rounded-rect SDF coverage supporting solid/linear/radial gradient backgrounds and borders (outer-minus-inner mask difference + per-side widths) with four different corner radii; `overflow: hidden` children clipped offscreen via rounded mask.
  - **transform-origin / perspective / 3D**: unified 3×3 projective homography composition (parent `perspective` property automatically prepended to child 3D transforms); arbitrary affine/perspective inverse-mapped bilinear sampling; hit testing evaluated on inverse homography + scroll offset.
  - **mix-blend-mode**: offscreen layers blended with backdrop pixels per W3C separable/non-separable blend formulas (16 modes); transparent and opaque frames both composited correctly with premultiplied alpha.
  - **Scroll containers and scrollbars**: `Session` records per-node `(scroll_x, scroll_y)`, painting position offset by -scroll and clipped by container; wheel hits nearest scrollable ancestor and clamps, `Session::{wheel,scroll_to,scroll_offset,scroll_of,scroll_bounds}`, draws 6px rounded track/thumb scrollbars; hit testing accounts for ancestor scroll offsets.
  - **Gradients**: radial gradients `RadialGradient` sampled per pixel; linear/radial gradients and solid colors with rounded corners all filled via rounded mask; fixed alpha byte reading on opaque frames of offscreen/main rasters.
- **`@ext` package (`src/ext/`, `justjavac/bui/ext`)**:
  - `Canvas` (canvas node display-list builder: rect/round_rect/oval/line/polygon/arc/text/image_pixels/image_buf/image_source/effect/pass/shadow + delete/truncate/raise_item) and `Painter` (Raster immediate drawing: fill_rect/round_rect/frame_rect/circle/line/polygon/gradient/text/image/clip/clear).
  - `ShaderEffect`/`Fx` (compile/error/draw/fallback; solid/gradient source helpers), `RenderTarget`/`GpuTarget` (target creation/clear/texture/free); `Screen`/area functions and `@kit` type re-exports; `Shell` (notifications/tray/progress/recent files/search/callbacks) and clipboard/file dialog helpers.
  - `NativeControl` (kit native controls: input/search/number/textarea/slider/checkbox/toggle/dropdown/button, text/value/checked/items/selection/caret/span/`Place` positioning/visibility) and `IslandHost` (custom-drawn background + real kit controls placed at absolute layout rects, unified kit `Context` rendering and passthrough of events/focus/clipboard/undo/IME); headless rendering and event/hit testing tested.
  - Automatically mapping `@ui`'s HTML `<input>/<textarea>` to widget islands remains for P6 integration (`@ext` mechanisms and controls are directly usable).
- **Docs and tests**: `docs/style-reference.md` regenerated (70 fields, 0 gaps); added `docs/ext-reference.md`; `src/ui/style/p5_style_test.mbt` (+4), `src/ui/p5_features_test.mbt` (+8), `src/ext/ext_test.mbt` (+6); full suite **207/207** (root 13, @kit 90, @style 35, @html 8, @cmd 4, @ui 51, @ext 6).
- **P5 remaining**: automatic HTML form to native widget island integration, exact inset shadows, different border colors/styles per side, `Paint::Image` backgrounds, layer caching, non-ASCII text-transform, bidi text/multi-font; then move on to P6 (support/golden/storyboard), P7 (27 demos), and P8 CI.

## P6 Kickoff: demos/support and goldens (2026-12-21)
- Added `src/demos/support/` (`justjavac/bui/demos/support`, 6 tests): `run_app` / `run_app_with_args` parse `--screenshot FILE`, `--storyboard DIR`, `--frames DIR`, `--size WxH` (`run_app` opens a native window when no script args are given); `Story` (`shot/tick/play/bounds/centre/click/click_at/click_by_text/hover/hover_at/press/release/drag/drag_id/key/ctrl/type_text/type_into/wheel/scroll_to/texts/has_text/markup/hovered/focused/shots`) goes through the real `Session` input path; `now()/advance()` share the runtime virtual clock; `save_png`/`encode_png_rgb` output opaque RGB PNG via `mizchi/image`; `Fx` (`ShaderEffect` + fallback color + `draw/error/free`), `uv_in`, `dark()/light()`.
- `src/demos/support/stub.c`: file writing for UTF-16 paths, recursive directory creation, existence checks; `gen_link_config.py` supports preserving `native-stub` in link blocks (and generates into `src/demos/support/moon.pkg`).
- Added `scripts/golden.py`: `list` / `capture` / `compare` / `storyboard-compare` / `self-test`. Pure Python PNG encode/decode (accelerated when Pillow is present) + P0/P1/P2 verdicts (P0 per-pixel; P1 single-channel diff ≤8/255, differing pixels ≤0.1%, grayscale SSIM ≥0.995; failures written to `_analysis/golden_diff/`).
- Added `goldens/` (`manifest.json` + `README.md`): self-approved static baselines (zero Rust), registering `rabbit_counter` and `rabbit_counter_styled` screenshot + storyboard — 4 entries, 9 frames total, all P0 (`--strict` passed).
- Both `rabbit_*` examples wired into `@demos/support.run_app` (keeping legacy `--out` PPM compatibility), storyboards covering click/count/hover frames.
- Added `docs/demos-parity.md` (Wave 0–3 pending migration list + golden registry + CSS→Style cross-reference template); section 7 added to `docs/testing.md`; `scripts/verify_all.py` adds `golden self-test` and `golden compare` gates.
- `check_no_rust.py` skips `.mooncakes/` toolchain package cache (`mizchi/zlib` contains `tools/rust_bench`, not delivered code).
- **Verification**: `moon test --target native` 213/213 (root 13, @kit 90, @style 35, @html 8, @cmd 4, @ui 51, @ext 6, @demos/support 6); `verify_all.py` all gates pass (including golden self-test/compare 4/4 entries, 9 frames P0); `run_asan.py --no-build --with-examples`: 213/213 tests + 8 examples zero reports.
- **P6 remaining**: migration of Wave 0 `shaders` canary and the ten Wave 1 demos (per-demo completion of CSS→Style translation checklist and golden/storyboard registration); automatic mapping of `@ui`'s HTML `input/textarea` to native widget islands (`@ext.IslandHost`).

## Wave 0 `shaders` Migration Complete (2026-12-21)
- Added `src/demos/shaders/` (`justjavac/bui/demos/shaders`, executable; 2 white-box tests): full port of upstream `demos/src/bin/shaders.rs` (`PLASMA`/`AURORA`/`RIPPLE` sources character-for-character identical, fallback colors `(120,60,200)/(20,120,100)/(20,90,140)`).
- Typed `Style` translates 7 CSS rules (body/row/card/cv/cap/h2/p), `@demos.Fx` wraps `@ext.ShaderEffect`, `@ui.canvas` registers per-frame draw callbacks; uses `effect` when GPU is available, `paint_fx` fills fallback under software raster, rounded corners clipped via offscreen mask.
- `@ui` runtime additions: `src/ui/canvas.mbt` (`@ui.canvas(id, paint, style?, ...)` native canvas hook + painter registry, supporting rounded masks and element `opacity`, cleared by `reset_runtime`); `mouseenter`/`mouseleave` element-level boundary dispatch (`Session::hover_boundary`, non-bubbling, trimmed to common ancestor, triggered by `mouse_move`/`press`/`release`); `has_active_animations()` counts `on_animation_frame` listeners so the window loop keeps requesting frames.
- Shader uniforms: `plasma_floats`/`aurora_floats`/`ripple_floats` pure functions; each-frame `Frame` message does `hover += (hover_target - hover) * 0.1`; driven by `@sub.on_animation_frame`; hover uses `Attrs::on_mouseenter/on_mouseleave`, cursor/click use `Attrs::on_mouse("mousemove"/"mousedown", ...)`.
- Storyboard: `00-idle`, `01-hover-plasma-{0000,0016,0048,0096}ms`, `02-aurora-{0000,0048}ms`, `03-ripple-{0000,0048,0120}ms` — 10 frames total; 1 screenshot frame; 990×290. Registered in `goldens/manifest.json` (6 entries, 21 frames, all P0).
- Tests: `src/ui/canvas_test.mbt` (3 cases: rounded clipping, opacity, mouseenter/leave boundaries, animation frame subscription keeping active); `src/demos/shaders/shaders_wbtest.mbt` (2 cases: uniform formulas and rendered fallback colors/corners/copy/interactions).
- Docs: `docs/demos-parity.md` adds per-rule CSS→Style cross-reference table and interaction checklist for `shaders`; `docs/testing.md`, `goldens/README.md`, and `docs/rabbita-parity.md` updated.
- **Verification**: `moon test --target native` 219/219; `golden.py compare --strict` 6/6 entries, 21 frames P0; `verify_all.py` all green; `run_asan.py --no-build --with-examples` 219/219 tests + 8 examples zero reports.

## `@ui` Input Boxes Mapped to IslandHost (2026-12-21)
- Added `src/ui/input_island.mbt` (Session-private `InputIsland`): `sync_input_island` is called after `paint_nodes` each frame, mapping `<input>` (text/search/number/password) and `<textarea>` to native kit controls in `@ext.IslandHost`; automatically creates/updates/removes controls, syncing layout rects (minus ancestor scroll offsets), visibility (`visible`/`opacity`/overflow clipping), colors (HTML appearance `text_color` numeric key `0xAARRGGBB`, `bare` borderless, `live` real-time editing, `events` Enter confirm), `placeholder`, `disabled`/`read_only` (approximated as disabled), and controlled `value`; textarea initial value taken from its subtree text.
- Event bridging: kit `Change`/`Submit` callbacks enqueue into `pending`; `input` dispatches full control text, `change` dispatches once only on blur or Enter and only if text changed since last commit; controlled fields write attribute values back to controls on re-render, uncontrolled fields keep user input and restore by id on `resize`/host rebuild; controls and address indices are freed when elements are removed.
- Input and hit testing: `Session::press/release/mouse_move/wheel` forward pointer/wheel to `IslandHost` (multi-line text scrolling/selection/dragging), `Session::key/key_up` sync focus via `sync_island_focus` and forward editing keys; hit testing includes control rects with ancestor scroll offsets; new queries `Session::native_input_count` / `Session::native_input_text`.
- `@ext.IslandHost::new` marks root node as `opaque`, preventing kit rendering from clearing `@ui`'s already-drawn content with area background; after native control text uses the `text_color` key, it is drawn with the element's `color` (including `opacity`).
- Tests: added `src/ui/input_island_test.mbt` 10 cases (type mapping and skipping, input/editing keys, blur change commit, controlled/state-driven values, disabled and read-only, multi-line textarea, zoom persistence and removal, pixel drawing, Enter submit); `docs/ext-reference.md`, `docs/rabbita-parity.md`, `docs/testing.md`, and work log synchronized.
- **Verification**: `moon test --target native` **229/229** (root 13, @kit 90, @style 35, @html 8, @cmd 4, @ui 65, @ext 6, @demos/support 6, @demos/shaders 2); `verify_all.py --with-oracle` all gates pass; `run_asan.py --no-build --with-examples` 229/229 tests + 8 examples zero reports.
- **Limitations / follow-ups**: `read_only` approximated by disabling the native control (not selectable read-only); ancestor `transform`/`filter`/`clip-path` do not apply to native overlays; `checkbox/radio/range/select` still self-drawn; `on_focus`/`on_blur` events not yet wired.

## Input Box Mapping Wrap-Up: Addressing the Four Limitations (2026-12-21)
- **Read-only (`read_only`)**: no longer approximated by disabling the control; native control stays focusable and selectable/copyable, `Session::key` filters editing keys on read-only controls (allowing only arrows/Home/End/Page/Escape/Tab and Ctrl+A, Ctrl+C; blocking characters, BackSpace, Delete, paste/cut/undo and Enter newline), `session.focused()` matches native focus.
- **Transform/filter/clip compositing**: changed to transparently rendering the entire `IslandHost` into an internal alpha raster (`IslandHost::render_transparent`) inside `prepare_islands`, cropping per control rect into separate pixel images, then drawing in `paint_element` (after background/canvas, before border) via `raster.image(alpha=opacity)`. Native control pixels thus automatically enter the element layer: ancestor `transform`/`perspective`/`filter`/`backdrop-filter`/`clip-path`/rounded overflow clipping and element `opacity` all apply to the overlay; select popups are drawn via `popup_rects` as screen-space top-level overlays (popup area masked out of control clipping).
- **Pointer and hit mapping**: `Session::press/release/mouse_move/wheel` forward via `island_host_point` (`hit_local_point` inverse transform + control placement offset) into host-local coordinates, so transformed/scrolled input boxes focus, place caret, drag-select, and click normally; `IslandHost::render` internal raster switched to premultiplied alpha target, fixing compositing issue when pixel alpha=0; while popup is open pointer events go directly to the host in screen coordinates and are consumed by `popup_capture`, no longer triggering clicks on underlying `@ui`.
- **checkbox / radio / range / select**: `@ext` adds `ControlKind::Radio` and `NativeControl::radio`. `@ui` maps `input[type=checkbox|radio|range]` and `<select>`: `checked` controlled/uncontrolled, radio same-name group mutual exclusion and selected-not-deselectable, `min/max/step/value` range controls with drag/keyboard, `select` generates items/selected/value from `option` and sends popup click/keyboard selection back; `option/optgroup` default to `display:none + visible:false` and no longer pollute layout/painting. `on_input` dispatches values in real time, `on_change` dispatches on blur/Enter/toggle complete/range release; checkbox/radio value text is `"true"`/`"false"`.
- **`on_focus`/`on_blur`**: `Session::focus_boundary` dispatches element-level `blur` to old node first then `focus` to new node when focus path changes (non-bubbling); clicking background/disabled nodes also blurs correctly; `press` flow reorganized while keeping node re-resolution after repaint.
- **Tests**: added `src/ui/form_controls_test.mbt` 7 cases (checkbox/radio/range/select, popup mouse selection, controlled state write-back, read-only key filtering, focus/blur, post-transform pixels and clicks, clip/opacity/filter compositing); `src/ext/ext_test.mbt` compatible with `IslandHost` raster alpha setting.
- **Verification**: `moon test --target native` **236/236** (root 13, @kit 90, @style 35, @html 8, @cmd 4, @ui 72, @ext 6, @demos/support 6, @demos/shaders 2); `verify_all.py --with-oracle` all green; `run_asan.py --no-build --with-examples` 236/236 tests + 8 examples zero reports; form control probe screenshots manually confirmed (text/checkbox/radio/range/select popup/textarea).
- **Remaining limitations**: `select multiple` not mapped; non-ASCII `text-transform`, bidi text/complex scripts, and multi-font fallback not implemented; native dropdown popups only drawn inside host canvas (clipped past viewport edges).


## Phase 2 Closeout: Wave 1–3 and P8 (2026-12-22)

> This section is an appended implementation status record (distinct from the plan body above). The user instructed "keep going and finish all of Phase 2", and authorized multiple parallel subagents and layered confirmation: **`@kit` is a shallow wrapper, lower-level and directly usable; Rabbita BUI is a high-level wrapper using syntax similar to Rabbita** (do not modify `src/kit` by mixing high-level code into it; zero patches to upstream C sources in `third_party/bui` per K10, zero Rust in repo and build).

### Architecture and Layering Put into Practice
- Keep the three-layer structure: `@bui` (root package `src/`, C API 1:1) → `@kit` (`src/kit`, low-level shallow wrapper, zero changes) → Rabbita BUI high level (`@ui`/`@style`/`@html`/`@cmd`/`@sub`/`@common` in `src/ui` and native extensions `@ext` in `src/ext`) + shared demo base `@demos` (`src/demos/support`).
- All 27 demos use standard Rabbita BUI TEA (`Model`/`Msg`/`update`/`view`/`subscriptions` of `@ui.elmish` / `@ui.new`, `#derive(Eq)` immutable model updates, `Html` declarative views and typed `Style`, zero CSS strings/`style()`/`<style>`).
- Two native integration channels for the Blender suite (Wave 3): (1) HTML `<input>`/`<textarea>`/`<select>` mapped to real kit widget islands; (2) buttons/toggles/number boxes/sliders/dropdowns/swatches/progress bars/panel headers needing authentic Blender dark widget appearance use `@kit.WidgetDraw` (direct capability of the kit shallow wrapper) via `r.draw_widget` in `@ui.canvas` to draw kit C native widget appearance and attach Rabbita events (`bui_notes` and other packages first draw widgets into their own transparent offscreen `Raster` and then composite via `r.image` within the package, avoiding the clipping side effect of `BK_draw_widget` calling `bk_clip_reset` outside the page main raster, while respecting CSS ancestor clips).

### `@ui` and `@demos` Completion and Fixes (All with Regression Tests)
- Event and input foundation: `pointerdown/move/up`, wheel, `dblclick` (same path within 500ms virtual clock), `contextmenu`, `magnify` pinch, `focus_id`, root fallback for key when unfocused, `stop_propagation`, opt-in `pointer_capture` (captured move/up also released outside window); input methods merge repaints into a single `flush` at the end.
- Rendering/animation fixes: text leaf styles do not inherit parent box positioning, transforms, or margins; finite keyframes do not replay after finishing; layer CSS group opacity uniformly multiplies alpha; `clip-path` polygon mask pre-scales vertices to eliminate per-pixel array allocations; `pixels()` exact RGB with `A=255` filled in; transform offscreen layers cover subtree (including `0×0` wrappers) and apply ancestor `overflow` clipping when compositing post-transform, affine layers use `viewport ∩ clip` inverse mapping to bound buffers avoiding horizontal carousel / long-list buffer bloat (perspective layers do not apply corner-point inverse mapping); empty-intersection clip uses `(-10,-10,1,1)` empty clip (avoiding `BUI_raster_set_clip(w<=0)` mistakenly resetting to full clip); `pointer_events` and `visible` normal inheritance keep original behavior; `current_flags` ancestor chain `:hover`/`:active`.
- Native widget islands: `last_change` of controlled `<input value>` only updates on external writes (Enter/blur correctly triggers `change` commit, cleaned up old dual-binding fallback in `y2k` to prevent duplicate commits); programmatic sync switches to kit silent key `set_num("value", ...)` and truncates `st.pending` events enqueued during sync at the end of `sync_input_island` (eliminating Change echoes and kit undo stack pollution); `INumber` gets a dedicated branch syncing `min/max/step` and numeric `value`, reading via `fmt_num(ctrl.value())` (fixing `set_str("value")` mistakenly overwriting label and displaying `0.000`).
- Transition: `transition_property_changed` adds `left/right/top/bottom/min-width/min-height/max-width/max-height`; for non-`all` properties `transition_at` uses `transition_only_property` to overlay only declared fields' interpolation results onto `to` (supporting comma-separated lists), other fields take target values immediately, preventing interpolating old component geometry onto new component when reusing by `path`.
- Painting performance: CSS blur changed to Kovesi's 3-pass box Gaussian approximation (integer sliding window O(w·h) independent of sigma, same approximation as Skia); `fx_composite_layer` pure translation (including fractional offsets) takes C `raster.image` bilinear fast path; `opacity: 0` subtrees skip drawing; `paint_nodes` bottom-up O(N) precomputes page subtree paint bounding boxes and `paint_children` culls subtrees outside viewport∩clip (page culling params not applied inside offscreen buffers); `fx_apply_backdrop` fast direct copy for square-corner/interior pixels; blurred outer shadow bitmap cache (32MB budget cap) blitted in C with `alpha=op`. Antipattern in `intro` white-box test of calling `sess.pixels()` 8,250 times inside loop changed to fetching once outside loop (single-package test time dropped from 120–250s+ to ~20s).
- `@demos` helpers: `str_util.mbt` (`str_cmp`/`str_less` code-point lexicographic order), `Painter`/`Pen`/`kit_canvas`/`Fx`/`Dial`/`ease`/`color`/`num_fmt` (fixed `fmt_trim` order bug of stripping zeros before decimal point)/`menu_data`/`text_edit`/`widgets` and `wall_ms` (performance timing only).

### Status of 27 Demos Migration
- Wave 0 `shaders` (original canary) + ten in Wave 1 (`glass pipeline editor velvet phantom failed gambit morning clock headphones`) + eight in Wave 2 (`dream ascii tasks hud intro aero amp y2k`) + eight Blender suite demos in Wave 3 (`bui_timer bui_chat bui_calendar bui_files bui_mail bui_notes bui_writer bui_sheet`) — **27/27 all migrated**, all with white-box tests (`*_wbtest.mbt`) and `Story` storyboards, and `--frames` implemented for all 10 upstream demos that have `--frames`.
- Each demo's `shaders.mbt` GLSL is extracted byte-for-byte from upstream Rust original strings by script (white-box tests assert exact length and signature prefixes); non-CSS stray strings are separately annotated. Under software raster, `Fx` uses fallback colors/base images (D6); `ascii` and `hud` additionally implement in-package exact CPU evaluation (5×5 character field / 0-input-texture radar minimap) so software raster also draws real patterns.
- Wave 3 determinization: `bui_timer` fixes `base=1795683520.0` (2026-11-26 08:58:40 UTC) + virtual clock, no OS wav/notification/tray; `bui_calendar` fixes `WALL_MIN=29691900` (Monday, 2026-06-15), fixing two upstream `SystemTime` cross-day drifts; `bui_files` pure in-memory VFS (verbatim seed from upstream `seed_sandbox` content + sandbox escape denial guard + virtual read-only Places + procedural thumbnails + fixed UTC mtime + in-app Jump to Folder replacing `BK_file_dialog` FFI); `bui_writer` Markdown export stored in Model state showing upstream success format without writing to disk, internal clipboard; `bui_chat` draws color emoji lacking glyphs in kit with vectors.

### Goldens, Oracles, ASan, P8, and Verification
- Golden framework `scripts/golden.py` subprocess timeout raised to 900s; `scripts/verify_all.py` per-gate timeout raised to 3600s, `golden compare` enables `--strict` (P0 per-pixel). Baseline expanded to **58 manifest entries** (29 packages × screenshot + storyboard, **706 PNGs**), strict P0 re-verification result: **58/58 entries (strict=yes), all P0 pixel-identical**.
- Verification results (all measured):
  - Full `moon test --target native` (default `_build`): **360/360 all passed (default `_build`, ordinary non-ASan configuration measured, exit code 0)**.
  - `verify_all.py` (--with-oracle): **ALL GATES PASSED (all 10 gates of `verify_all.py --with-oracle` OK, `verify_exit=0`)** (including C API 448/448, `@kit` coverage, no Rust, gen_html, rabbita parity, style coverage 70 fields, golden self-test and strict compare).
  - C oracles: **6/6 oracles byte-identical (all 6 PPM files and stdout byte-identical, `check_oracle.py` outputs `OK (6/6 oracles byte-identical)`)**.
  - ASan (`run_asan.py --no-build --with-examples`): **360/360 tests passed + 8 headless examples passed (`run_asan: OK (all tests passed under AddressSanitizer)` and `run_asan: 8 examples OK under AddressSanitizer`, exit code 0)** (command `python scripts/run_asan.py --no-build --with-examples -- -j 4` (Windows MSVC `/MD + /fsanitize=address` Release kit ASan libs, debug tests run via `-- -j 4` limiting concurrency to avoid oversubscription jitter, zero `AddressSanitizer`/`runtime error` report lines throughout; script `finally` automatically restores 46 `moon.pkg` files)).
- P8 deliverables: root `README.md` (three-layer architecture explanation, clean-environment quick start, dual-route examples for low-level `@kit` and high-level Rabbita BUI, verification/baseline/CI/limitations notes), `LICENSE` (full GPLv3 text, project licensed per upstream `GPL-3.0-or-later`), `.github/workflows/ci.yml` (Windows + Linux test/oracle matrix + Windows ASan job, zero Rust steps), `docs/demos-parity.md` (per-package CSS/frame/interaction/test cross-reference for 27 demos), `docs/testing.md` (section 8 closeout verification manual), `goldens/README.md` updated.
- Honest boundaries: goldens are self-approved static regression baselines (P0), not pixel-identical to external Rust rendering; software raster has no real-GPU GLSL multi-pass hardware verification; CI has not actually been triggered on this machine's GitHub (workflow YAML validated by PyYAML parsing, install URLs/zip layout checked via HTTP).

### Clean-Room (Zero-Cache Source Tree) Rebuild and Pre-Release Cleanup Verification (Evening of 2026-12-22)
- After preparing release cleanup, first deleted `_analysis/`, `upstream_bui/` (upstream Rust reference clone), `_build/`, `build/`, `.mooncakes/`, and all `__pycache__/`, and set all `moon.pkg` `gen-link-config` link blocks and root `src/moon.pkg` to empty link placeholders with no machine-local absolute paths (`src/demos/support` keeps `"native-stub": [ "stub.c" ]`), then ran the README clean-environment steps in full from a pure-source state:
  - Raw whole-tree scan for `.rs` / `Cargo.toml` / `Cargo.lock` after cleanup: **0** (not even `check_no_rust.py`'s skip list needed).
  - `python scripts/sync_upstream.py --check`: passed (`third_party/bui` carries its own allowlist C snapshot, verifiable independently without `upstream_bui`).
  - `moon update`: passed (re-fetched dependencies over network into fresh `.mooncakes`, 6.8s).
  - `python scripts/build_kit.py --profile full --target bui_kit bui_api bui_gpu bui_core`: passed (CMake configured from scratch and compiled four static libraries, 129.6s).
  - `python scripts/gen_link_config.py --write`: passed (rewrote root `src/moon.pkg` and filled in link blocks for 39 packages; verified `stub.c`/`wrapper.c` `native-stub` fully preserved).
  - `python scripts/check_oracle.py` (full CMake build of `build/oracle`): `check_oracle: OK (6/6 oracles byte-identical)` (12.4s). Also fixed `UnicodeDecodeError` in Windows GBK console reader thread caused by `scripts/check_oracle.py` subprocess capture not specifying `encoding="utf-8", errors="replace"`, and removed hardcoded machine-local path from `scripts/extract_structs.py` in favor of script-relative `ROOT` with automatic creation of `_analysis/` output directory.
  - `python scripts/verify_all.py --with-oracle`: **ALL GATES PASSED** (931.1s; `moon tests` 126.6s, `golden compare --strict` 801.2s all 58 entries P0, `C oracle byte parity` 1.4s, remaining 7 gates all OK).
  - Ran `moon test --target native` again: **Total tests: 360, passed: 360, failed: 0.** (53.9s). Total clean-room flow took 1137.4s.
- After verification completed, cleared all local build and cache directories (`_build/`, `build/`, `.mooncakes/`, `_analysis/`), temporary clean-room logs, and placeholder restore scripts again for source release; final directory is in pure source + docs + golden baselines + C snapshot state (`build/`/`_build/`/`.mooncakes/`/`_analysis/`/`upstream_bui/` all written into root `.gitignore`).
