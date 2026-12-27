# Detailed Development Plan for the Low-Level `kit` Package (`justjavac/bui/kit`, `@kit`) · Phase 1

> **Reading note (added 2026-12-22)**: This document is a historical planning draft and its implementation log (preserved in original form), not a current user manual; for current builds, package layering, and test baselines, refer to [README.md](../../README.md) (including the "Documentation Guide") and [docs/testing.md](../testing.md). Historical paths mentioned herein such as `docs/c-api.md`, `upstream_bui/`, and `_analysis/` are not distributed with the repository or have been cleaned up.

- Document version: v1.0 (planning draft), 2026-12-19
- Related documents: [`PLAN.md`](PLAN.md) v3.1 (§2.1 root binding package `@bui`, §2.2 low-level package `@kit`, §4 roadmap P0-A/P1/P2/P2.5, §5.2b K12–K15, Appendices A/C)
- Upstream baseline: `https://github.com/ppmpreetham/BUI` @ `67f0d7ac4efb2657244091be0c267116e8f75b05` (v0.6.0, GPL-3.0-or-later)
- Phasing (decided by user on 2026-12-19): **Phase 1 = root binding package `@bui` (453/453) + low-level package `@kit`**; **Phase 2 = rabbita_bui** (`@ui`/`@html`/`@cmd`/`@sub`/`@style`/`@ext`). This file covers only `@kit` in Phase 1; for the `@bui` binding plan see `PLAN.md` §2.1 and P1/P2.
- Status: Pending confirmation before implementation. During implementation, this file is the **sole detailed plan** for `@kit`; in case of conflict with `PLAN.md` §2.2, this file prevails and `PLAN.md` is updated accordingly.

---

## 0. Summary

| Item | Description |
|---|---|
| Deliverable | `src/kit/` (MoonBit package `justjavac/bui/kit`, alias `@kit`): a directly usable low-level kit API closer to users than `@bui`, covering all concepts in `docs/c-api.md` and the functional domains of `BUI_kit.h`/`BUI_anim.h`/`GPU_raster.h` |
| Dependencies | **Only** `import { "justjavac/bui" @bui }`; no `native-stub`, no C source, no `extern "c"`, no link section, no third-party dependencies (examples/tests may use `mizchi/image` to encode PNGs) |
| Positioning | Second layer of three: `rabbita_bui` (Phase 2) → **`@kit` (Phase 1)** → `@bui` (Phase 1, 453/453 1:1) → C kit |
| Key constraints | No CSS/selectors/cascade/flexbox/HTML/rabbita/Val/crater-layout (Phase 2 concerns); layout uses kit's built-in geometry managers (pack/grid/place) or explicit coordinates |
| Scale | 26 source files + tests (§3); size L (roughly comparable to a "second-pass design" of `@bui` wrappers, but with a more focused API surface) |
| Milestones | M0 preparation & probes → M1 core objects/properties/events → M2 windows → M3 drawing (raster/text/custom/canvas) → M4 data & views → M5 screen/shell/a11y/gpu → M6 anim → M7 examples/docs/audit |
| Acceptance | **K12–K15** from `PLAN.md` §5.2b (concept coverage, direct usability, events/callbacks/lifecycle, layer purity) + the test matrix in §8 of this file |
| Upstream patches | Zero (`third_party/bui` unchanged) |

---

## 1. Goals and Scope

### 1.1 Goals

1. Enable users to, **depending only on `@kit`**:
   - Build UIs using kit native widgets (`frame/button/slider/toggle/text/search/number/dropdown/tree/textarea/canvas/custom/...`) and geometry managers (pack/grid/place);
   - Inject input via `Context` (keyboard/mouse/wheel/touch/gestures/IME), receive events via `Host`/`Window`, and open real windows with `Window` or render offscreen with `Raster` (headless screenshots/tests);
   - Use `CustomClass` for custom drawing and input handling (the integration point for the Phase 2 high-level renderer), `Canvas` display lists (11 item types), `Raster` immediate drawing, `Theme` skinning, `Text` measurement, and `Effect`/`Texture`/`Mesh` for GPU effects (with fallback when no GPU is available);
   - Use `Image`/`ImBuf` (background decoding, GIF/WebP frames), `Video`, `Sound`, `Screen/Area`, `Tree`/`TextArea`/`Menu`/`FileBrowser`, `Shell`/`Tray`/notifications, and `A11y` mounting;
   - Use the `anim` module (`BUI_anim.h`, 63 functions) for ease/spring/tween/motion/timeline/clock.
2. Serve as the sole foundation for Phase 2 `rabbita_bui`: in Phase 2, `src/ui/**` imports only `@kit` and must not touch `@bui` directly (see `PLAN.md` §2.2.2 / K15).
3. Be as easy to get started with as `docs/c-api.md`: concept explanations and examples in `README.mbt.md` compile (doctest), and `src/examples/kit_hello` corresponds 1:1 with the Hello program in the C API documentation and is compared byte-for-byte against the C oracle.

### 1.2 Deliverables (DoD)

| # | Deliverable | Description |
|---|---|---|
| D1 | `src/kit/moon.pkg` + `src/kit/*.mbt` | All modules in §5 of this file; every public item has a doc comment with `C: BK_xxx` or `C: BUI_xxx` on its first line |
| D2 | `src/kit/*_test.mbt`, `src/kit/README.mbt.md` | ≥1 test per public API (normal + boundary/error); README code blocks pass doctest |
| D3 | Six example packages `src/examples/kit_*` | `kit_hello`, `kit_gallery`, `kit_headless`, `kit_canvas`, `kit_custom`, `kit_screen` (§7) |
| D4 | C oracles such as `oracle/kit_hello.c` | Pure C programs (not via MoonBit), compared byte-for-byte with `@kit` headless output |
| D5 | `docs/kit-coverage.md` + `scripts/check_kit_coverage.py` | Concept matrix (`docs/c-api.md` 17-row concept table + sections) and per-symbol assignment table; must pass in CI |
| D6 | CI integration | Add `@kit` tests, `check_kit_coverage.py`, `src/examples/kit_hello`/`kit_headless` to the fast lane; ASan subset |

### 1.3 Non-Goals (Hard Boundaries)

- **No CSS/style system/layout engine**: no `Style`, no selectors/cascade, no flexbox/taffy/crater, no HTML DSL, no `Val`/TEA, no `Keyframes`/`Transition` typed animations—these belong to Phase 2 `rabbita_bui` (`PLAN.md` §2.3–§2.4). `@kit` exposes only kit's own geometry managers and the `BUI_anim.h` low-level engine.
- **No new C bindings**: every `@kit` function calls only public `@bui` bindings; when a function is missing, go back to `@bui` to add the binding and K3/K4 tests—do not write `extern "c"`, wrappers, or link flags in `src/kit`.
- **Do not wrap the main render sinks path**: the 5 functions in `api/bui_c_api.h` (`bui_set_render_sink`, etc., immediate-mode GPU seam) are unrelated to kit widget drawing; bind them only in `@bui` and pass K3; `@kit` does not provide them (marked as "another layer" in `docs/kit-coverage.md`).
- **Do not expose raw pointer / host object pointer hooks**: `BK_node_set_ref/ref/set_borrowed_ref/borrowed_ref`, `BK_tree_item_set_ref/ref`, `BK_set_ref_hooks`, `BK_window_handle`, `BK_android_*` do not enter the main `@kit` API (directly available in `@bui`); `@kit` replaces them with a closure + integer token model (§6).
- **Do not copy upstream GPL documentation text**: write READMEs/comments in our own words; cite only symbol names and facts.
- **No extra abstraction for multi-window/multi-App**: kit is a global UI single-threaded model; `@kit` exposes the status quo 1:1 without adding implicit restrictions.

### 1.4 Quality Goals

- 100% public API doc coverage (D1); ≥1 test per symbol; zero ASan/UBSan reports; ghost callback count 0; leaked handle count 0.
- 100% concept matrix (K12); `kit_hello` byte-identical to C oracle (K13); `@kit` zero third-party dependencies, `@ui→@kit` layering holds (K15).
- Headless examples are reproducible (identical output bytes across two runs); `kit_headless` pixels match the C oracle (`oracle/raster_draw.c`).

---

## 2. Positioning, Dependencies, and Prerequisites

```
(Phase 2) rabbita_bui: @ui / @html / @cmd / @sub / @style / @ext
                 │  imports only @kit
                 ▼
(Phase 1) @kit  ──  src/kit/   Node/Context/Host/Window/Raster/Custom/Canvas/Image/Video/Screen/…
                 │  imports only @bui
                 ▼
(Phase 1) @bui  ──  src/       453/453 C API 1:1 + private extern + wrapper.c + link
                 ▼
              C kit (bui_kit.lib / bui_gpu.lib / bui_core.lib)
```

- **Prerequisites**: `@bui` P1 (core & mechanisms) and P2 (full 453/453) are complete and pass K1–K11. `@kit` uses the corresponding `@bui` domains per M1–M6 in this file; if a `@bui` function is not yet complete, the exit of that M is postponed accordingly.
- **`src/kit/moon.pkg`** (full form):

```
import {
  "justjavac/bui" @bui,
}

pkgtype(kind: "library")
```

- **Test dependencies**: `src/kit/*_test.mbt` introduces no third-party packages (PNG encoding stays out of unit tests; unit tests compare pixel bytes/hashes, and PNG output at the example layer uses `mizchi/image@0.5.0`).
- **Example packages**: `src/examples/kit_*/moon.pkg` may `import { "justjavac/bui/kit" @kit, "mizchi/image" }` (only when `kit_headless`/`kit_hello` need PNG); `kit_*` must not import `@ui`/`@style`/crater.
- **Upstream lock**: uses `upstream.lock` from `PLAN.md` (commit, header sha256); `@kit` does not read C headers directly—all constants/struct mirrors go through `@bui`.
- **Threading model**: all `@kit` UI calls must run on the UI thread (consistent with kit); image background threads call back to the host via `Host.schedule`/`Image.set_notify`, and `@kit` marks item by item in docs and comments which callbacks run on worker threads (currently only `BK_image_set_notify`).

---

## 3. Package Structure and File Layout

```
src/kit/
├── moon.pkg                 # imports only @bui; pkgtype library
├── README.mbt.md            # concept guide + doctest (original text)
├── version.mbt              # version and require_version
├── theme.mbt                # global appearance/theme/icons/eval_number
├── node.mbt                 # Node / NodeKind / properties / geometry managers / tree operations
├── context.mbt              # Context / input injection / rendering / focus / undo / clipboard / binding
├── host.mbt                 # Host callback builders (emit/request/schedule/…)
├── event.mbt                # Event / EventKind(26) / EventRef decoding helpers
├── window.mbt               # Window / WindowCallbacks / wm / timer / message loop / wake
├── raster.mbt               # Raster: creation/pixels/alpha/clip/immediate drawing (rect/circle/line/polygon/gradient/text/image/mesh)
├── text.mbt                 # text_measure/text_vmetrics/add_font/font_dir/font enumeration
├── custom.mbt               # CustomClass / CustomEvent(12) / TouchMode / request_frame / cursor
├── canvas.mbt               # CanvasItem (11 types) / display list operations / CanvasItemBuilder
├── menu.mbt                 # MenuSpec / MenuItem / open_menu / open_pie / popup / menu_row_*
├── tree.mbt                 # TreeItem / Tree query & selection / RowIcon callbacks
├── textarea.mbt             # TextArea cursor/selection/insert/delete/span/positioning
├── filebrowser.mbt          # FileBrowser property helpers / file_dialog
├── specialised.mbt          # ramp / curve / histogram / gridview / link_fields / widget drawing
├── image.mbt                # ImageInfo / ImBuf / image cache / GIF-WebP frames (BK_anim_*)
├── video.mbt                # Video lifecycle/state/listeners/texture
├── sound.mbt                # Sound playback
├── screen.mbt               # screen/area operations and event constants (BKScreenAxis/BKDock/BK_AREA_*)
├── shell.mbt                # tray/notifications/progress/recent files/recent searches/ShellCallbacks
├── a11y.mbt                 # A11yNode/A11yRequest/Role/subtree/actions
├── gpu.mbt                  # GPU backend selection / window GPU / raster GPU attach / Texture / Target
├── effect.mbt               # Effect (GLSL) creation/error/release/apply
├── anim.mbt                 # BUI_anim.h 63: ease/spring/tween/motion/timeline/stagger/inertia/clock/tick
├── misc.mbt                 # miscellaneous entry points not belonging above (e.g. wrappers for BK_draw_widget/BKWidgetDraw)
├── node_test.mbt  context_test.mbt  host_test.mbt  window_test.mbt  raster_test.mbt
├── text_test.mbt  custom_test.mbt  canvas_test.mbt  tree_test.mbt  textarea_test.mbt
├── image_test.mbt  video_test.mbt  sound_test.mbt  screen_test.mbt  shell_test.mbt
├── a11y_test.mbt  gpu_test.mbt  effect_test.mbt  theme_test.mbt  anim_test.mbt
├── event_test.mbt  menu_test.mbt  filebrowser_test.mbt  specialised_test.mbt
└── integration_test.mbt     # cross-module: hello/event loop closure/headless rendering/canvas/custom/screen
```

In-file (white-box) tests are preferred; use `integration_test.mbt` for cross-module tests. The top comment of each `*_test.mbt` marks the corresponding C symbol groups, which `check_kit_coverage.py` checks against (§8.2).

---

## 4. API Design Conventions

### 4.1 Naming and Mapping Rules

| C form | `@kit` form | Example |
|---|---|---|
| `BK_node_new(type)` | `Node::new(NodeKind)` / `Node::new_raw(String)` | `Node::new(NodeKind::Slider)` |
| `BK_node_add(p, c, idx)` | `p.add(c)` (append) / `p.insert(c, idx)` | `root.add(slider)` |
| `BK_node_child_count(n)` | `n.child_count()` | — |
| `BK_node_rect(n, r[4])` | `n.rect() -> Rect` | `Rect{x,y,w,h: Int}` |
| `BK_set_num(n, key, v)` | `n.set_num(key, v) -> Bool` (whether key is recognized) | `root.set_num("padding", 8.0)` |
| `BK_get_str(n, key)` | `n.get_str(key) -> String?` (C returns NULL → `None`) | — |
| `BK_set_color(n, key, rgba)` | `n.set_color(key, rgba : Rgba) -> Bool` | — |
| `BK_geom_set_manager(c, m)` | `c.geom_set_manager(m)` | `slider.geom_set_manager(GeomManager::Pack)` |
| `BK_geom_set(c, key, v)` | `c.geom_set(key, v)` / `c.geom_get(key)` | `slider.geom_set("fill", 1.0)` |
| `BK_context_new(root)` | `Context::new(root)` | — |
| `BK_render(ctx, r, w, h, full)` | `ctx.render(raster, w, h, full=) -> Int` | Returns number of redrawn regions (0 = no change) |
| `BK_window_new(...)` | `Window::new(ctx, title, w, h)` | — |
| `BK_window_run()` | `@kit.run_event_loop()` (free function) | C has no window parameter, keep as free function; `Window::run()` is not provided |
| `BK_tree_item_new(l, icon)` | `TreeItem::new(l, icon)` | — |
| `BUI_raster_fill_rect(r, …)` | `raster.fill_rect(…)` | `@kit.Raster` |
| `BUI_effect_create(name, src, in, f)` | `Effect::new(name, src, inputs=, floats=)` | Failure `Err(String)` |
| `BK_custom_set(node, cls, data)` | `CustomClass::new(…).attach(node)` | `data` is implicitly held by `@kit`'s token |
| `BKMenuSpec` | `MenuItem` + `MenuSpec` | `ref : Int` token |

Rules: strip the `BK_`/`BUI_` prefix from C names and use the object as receiver; **the first line of every public item's doc comment states `C: <symbol>`**; `docs/kit-coverage.md` is generated by a script from comments + a manual concept table. Multiple C functions for the same concept (e.g., `BK_node_child_count`/`BK_node_child`) are merged into method groups, while ensuring every C symbol has a unique, traceable `@kit` entry point.

### 4.2 Handles and Ownership (Core Rules)

- **All handles are opaque wrappers** (`Node`, `Context`, `Window`, `Raster`, `TreeItem`, `ImBuf`, `Video`, `Sound`, `Tray`, `Effect`, `Texture`, `Target`, `AnimFrames` …), holding `@bui` handles internally; **raw pointers are not exposed**; `.raw() -> @bui.Node` serves as a debugging/escape hatch (not recommended in docs).
- **owned / borrowed**: each wrapper type carries `owned : Bool` internally:
  - owned: `Node::new`, `Context::new`, `Window::new`, `Raster::new`, `TreeItem::new`, `Video::new`, `Sound::new`, `ImBuf` (returned by decode/load), `Tray::new`, `Effect::new`, `Texture::new`.
  - borrowed (returned pointers from C, **must not be freed**): `Node::parent()/child()/Context::root()/Context.popup()/Window…`, `TreeItem::parent()/child()/Tree.row()/Tree.selected()`, `Raster` from `Window.raster()`, `ImBuf` borrowed from `Node`/`CanvasItem`, etc.
  - `free()/close()` on borrowed handles is a **documented no-op** (returns `false`); finalizers free only owned handles; this avoids double-free/UAF from `child().free()` at the source (dedicated ASan test).
- **Parent-child and freeing**: `node.free()` corresponds to `BK_node_free` and frees the entire subtree (consistent with C and documented); `parent.remove(child)` only detaches without freeing; `child(i)` returns a borrowed wrapper (a fresh shell is created per call, without registering a freeing finalizer).
- **Borrowed fields** (`CanvasItem.family/imbuf/video`, `node_set_imbuf`/`node_set_video`, `BUI_raster_image`): `@kit` records dependencies in types (`CanvasItem` constructors take references to `ImBuf`/`Video`/`String` and register them in the canvas node's keep-alive table), keeping them alive until the item is replaced/deleted/`truncate`d or the canvas is freed; docs state lifetimes item by item.
- **Threading**: see §2; `Video`'s `BK_video_free` returns immediately (audio streams are released on their own thread, which `image_exit()` waits for)—docs specify the shutdown order: `video.free()`/`sound.free()` → `@kit.image_exit()` → `window.free()` → `ctx.free()` → `root.free()`.

### 4.3 Value Types

| Type | Definition/construction | Purpose |
|---|---|---|
| `Rgba` | `{ r, g, b, a : Double }` (0..1); `Rgba::hex("#rrggbb"[aa])`; `Rgba::rgb(r,g,b)` | Theme colors/`set_color`/canvas/drawing |
| `Rect` | `{ x, y, w, h : Int }` | `node.rect()`/`tree_row_rect()` |
| `Size` | `{ w, h : Int }` | `node.natural()`/`window.get_size()` |
| `Pos` | `{ x, y : Int }` | Hit-testing/position queries |
| `FontFlags` | `Bold=1, Italic=2, Underline=4` bitset (`BUI_FONT_*`; also `HAN_JA/HAN_KO` for drawing) | Text measurement/drawing |
| `NodeKind` | Enum: 40 public types from c-api.md (`Frame/Column/Row/Grid/Box/Panel/Tabs/Sidetabs/Scroll/Scrollbar/Label/Separator/Progress/Button/Toggle/Checkbox/Radio/Decorator/Text/Search/Hotkey/Number/Slider/Dropdown/Enum/Swatch/Popover/Menubutton/Menubar/List/Tree/Gridview/Canvas/Textarea/Image/Ramp/Curve/Normal/Histogram/Custom`) + `Screen/Area/Sidebar/Filebrowser/…` (concrete classes added as needed during implementation) + `Raw(String)` | `Node::new` |
| `GeomManager` | `None/Pack/Grid/Place` | Geometry manager |
| `Anchor` | `North/South/West/East` bitset (`BK_ANCHOR_*`) | anchor/sticky values for pack/grid/place |
| `Fit` | `Fill/Contain/Cover/None/ScaleDown` | Image/video fitting |
| `TouchMode` | `Scroll/Pointer/Raw` | `CustomClass` touch mode |
| `TouchPhase` | `Down/Move/Up/Cancel` | `CustomEvent` |
| `Cursor` | `Default/EW/NS/Text/Crosshair/Hand/Move/None/NESW/NWSE/NotAllowed/Wait/Progress` | `set_cursor` |
| `Mods` | Bitset `Shift=1/Ctrl=2/Alt=4/Button1=8/Button2=16/Button3=32/FromTouch=64` | Input/events |
| `WindowArea` | `Client/Drag/Min/Max/Close` | `hit_test` callback |
| `ProgressState` | `None/Normal/Indeterminate/Paused/Error` | Taskbar progress |
| `Dock` / `ScreenAxis` | `Left/Right/Top/Bottom/Center`; `Horizontal/Vertical` | screen/area |
| `VideoState` | `Loading/Playing/Paused/Ended/Error` | Video |
| `ItemKind` | `Rect/Oval/Line/Polygon/Text/Arc/Image/RoundRect/Effect/Pass/Shadow` | canvas |
| `EventKind` | 26 kinds (§6.2) | host events |
| `CustomEventKind` | 12 kinds (§6.3) | custom node events |

### 4.4 Return Values and Errors

- C `int` booleans → `Bool` (whether key is valid, e.g., `set_num`); pointers that may be NULL → `Option[T]`; indices/row counts → `Int` (out-of-bounds checked by `@kit` and returns `None` or `Option`); `BK_theme_load_*` returns `Result[Int, String]` (error text from `BK_theme_error`); `Effect::new` returns `Result[Effect, String]` (`BUI_effect_error`); `file_dialog` returns `Array[String]`; `BK_eval_number` returns `Double?`.
- `Int → c_int` range checks; negative sizes/out-of-bounds are rejected on the `@kit` side with an error/`None` and never passed to C; strings containing NUL are rejected at the `@bui` boundary (`@kit` documents and tests this).

### 4.5 Version

- `@kit.version() -> Int` (`BK_version`), `@kit.version_string() -> String`, `@kit.require_version(major, minor, patch) -> Result[Unit, String]` (compares the `KIT_VERSION` constant generated from headers in `@bui` against the runtime value, with the same semantics as the version-check example in `docs/c-api.md`).

---

## 5. Module Detailed Design

> Each section gives: corresponding C symbols (groups and counts, from group counts after cleaning 308/309 in `BUI_kit.h`, subject to the per-symbol table in `docs/kit-coverage.md`), public types/API highlights, semantics and boundaries, and test points. Items marked 🔶 involve trade-offs with `@bui` behavior and require review confirmation.

### 5.1 `version.mbt` + `theme.mbt` (M1, S)

- Version: `BK_version`, `BK_version_string`.
- Global appearance: `BK_set_scale/scale/unit`, `BK_set_font/font_size_points`, `BK_set_text_shadow/text_shadow`, `BK_set_animations`.
- Theme: `BK_set_theme/theme_name/theme_color`, `BK_theme_load_file/theme_load_json/theme_error/theme_ignored`, `BK_theme_count/at`, `BK_theme_set_color/theme_set_num/theme_num`, `BK_theme_generation/theme_mode`.
- Icons: `BK_icon_id/count/name/list_count/list_name`.
- Numeric expressions: `BK_eval_number` (`@kit.eval_number(expr) -> Double?`).
- Test points: dark/light theme color reading; loading a JSON theme (built-in sample string) → theme count/error/ignored; custom color keys; `require_version(0,6,0)` passes, overly high version fails.

### 5.2 `node.mbt` (M1, M)

- Corresponding C: `BK_node_*` 24 (excluding 4 image ones assigned to `image.mbt`), 4 property setters among `BK_set_*`, `BK_get_*` 3, `BK_strs_*` 2, `BK_geom_*` 4, `BK_frame_grid_weight`, `BK_link_fields`, `BK_node_clear_marks`.
- Public types: `Node` (owned/borrowed rules in §4.2), `NodeKind`, `GeomManager`, `Anchor`, `Rect`/`Size`.
- Main API:
  - Construction/tree: `Node::new(NodeKind)`, `new_raw(String)`, `free() -> Bool`, `kind() -> String`, `add(child) -> Bool`, `insert(child, index) -> Bool`, `remove(child) -> Bool`, `move(child, index) -> Bool`, `child_count() -> Int`, `child(i) -> Node?` (borrowed), `parent() -> Node?` (borrowed), `rect() -> Rect`, `natural() -> Size`, `invalidate()`, `relayout()`, `context() -> Context?` (borrowed).
  - Properties: `set_num(key, Double) -> Bool`, `set_str(key, String) -> Bool`, `set_color(key, Rgba) -> Bool`, `set_strs(key, Array[String]) -> Bool` (empty array handled per C semantics), `get_num(key) -> Double`, `get_str(key) -> String?`, `get_color(key) -> Rgba?`, `strs_count(key) -> Int`, `strs(key) -> Array[String]` (`strs_get` loop wrapper), **`set_value(Double) -> Bool`** (helper: `set_num(node, "set_value", v)`, sets value and notifies).
  - Geometry: `geom_set_manager(GeomManager)`, `geom_manager() -> GeomManager`, `geom_set(key, Double)`, `geom_get(key) -> Double`; cross-node `@kit.frame_grid_weight(frame, axis, index, weight, minsize)`; `@kit.link_fields(Array[Node])`.
  - `clear_marks()` (`BK_node_clear_marks`; called by host bindings that draw tree marks before freeing a subtree).
- Semantics and boundaries:
  - `add` rejects self-loops/ancestor-descendant cycles (C returns 0) → `false`; out-of-bounds `index` follows C behavior (-1 appends; other out-of-bounds handled by C, documented in `@kit`).
  - Property keys are strings (kit has 60+ keys): `@kit` **does not enumerate all keys** (maintaining 1:1 mapping and forward compatibility), and gives a table of common keys in README (frame/button/slider/toggle/checkbox/number/text/search/textarea/tree/dropdown/swatch, etc.); unknown keys return `false`/`0.0`/`None`.
  - The `"html"` property (browser look) gets no extra wrapper (`set_num("html", 1.0)` suffices); docs note natural size changes.
  - 🔶 `BK_node_set_ref/ref/set_borrowed_ref/borrowed_ref` are not exposed in `@kit` (raw host object pointers; available in `@bui`); callback data in `@kit` is managed by tokens.
- Test points: construction and reclamation of all 40 `NodeKind`s; tree operations/cycle rejection/`move` preserving focus; property read/write (num/str/color/strs roundtrip, unknown keys); `geom_get` consistency after setting pack/grid/place parameters; `set_value` triggers `BK_EV_CHANGE`; `rect()` values before and after render (non-zero after layout).

### 5.3 `context.mbt` (M1, L)

- Corresponding C: `BK_context_*` 9 (`new/free/root/set_host/host_data/set_user/user/set_header/context_menu`→menu assigned to menu); input `BK_press/release/motion/cancel/wheel/scroll/scroll_px/scroll_phase/key/key_release/key_taken/button/touch/magnify/rotate/hover/focus/focus_node/ime_event/ime_state/ime_composing`; rendering `BK_render/configure/needs_render/animating`; undo `BK_undo/redo/undo_depth`; clipboard `BK_clipboard_get/set`; misc `BK_bind/cursor/modal_active/tooltip_visible/hit_at/close_popups`.
- Main API:
  - `Context::new(root) -> Context` (owned; `root` kept borrowed), `free()`, `root() -> Node`, `set_host(Host)`, `host_data()`, `set_user(token: Int)` / `user() -> Int` (🔶 C's `void* user` mapped to an integer token, see §6.5), `set_header(Node)`, `render(raster, w, h, full=) -> Int`, `configure(w, h)`, `needs_render() -> Bool`, `animating() -> Bool`.
  - Input (`x/y` in window pixels, `mods` as `Mods` bitset): `press(x, y, button, mods)`, `release(x, y, button, mods)`, `motion(x, y, mods)`, `cancel()`, `wheel(x, y, dx, dy, mods)`, `scroll(x, y, delta, mods)`, `scroll_px(x, y, dx, dy, mods, time_ms=)`, `scroll_phase(phase)`, `key(keysym, text, mods)`, `key_release(keysym, mods)`, `key_taken()`, `button(x, y, button, mods)`, `touch(...)`, `magnify(x, y, amount, mods)`, `rotate(x, y, angle, mods)`, `hover(x, y)` (subject to signature), `context_menu(x, y, mods)`; IME: `ime_event(type, ImeEvent)`, `ime_state() -> ImeState`, `ime_composing() -> Bool`.
  - Focus: `focus(Node, bool)` (wraps `BK_focus` per actual signature), `focus_node(Node)`, `hit_at(x, y) -> Node?` (borrowed), `modal_active() -> Bool`, `tooltip_visible() -> Bool`, `cursor() -> Cursor`, `bind(combo, token : Int)` (`BK_bind(ctx, "ctrl+s", ref)` → `EventRef::Token`).
  - Undo: `undo() -> Bool`, `redo() -> Bool`, `undo_depth() -> (Int, Int)`; clipboard: `clipboard_get() -> String?`, `clipboard_set(String)`.
- Semantics and boundaries: `render` returns the number of redrawn regions (0 = no change); before calling, `raster` size must match w/h; `configure` does not draw; after `free()`, its `root` is still freed by the caller; `@kit` does not take ownership of `root` (doc example order: `root.free()` after `ctx.free()`).
- Test points: headless rendering of hello (non-zero regions); input sequence (press/release triggers button click → `EventKind::Click`); `cancel` cancels press; undo/redo depth; clipboard roundtrip (or `None`); `bind` hotkey produces a `Call` event; `hit_at` hits the node.

### 5.4 `host.mbt` + `event.mbt` (M1, M)

- Corresponding C: `BKHost` (8 function pointers + `data`), 26 `BK_EV_*`, `BK_EV_GESTURE` kinds, `BK_FROM_TOUCH`.
- `Host::new(request=, set_cursor=, warp=, clipboard_get=, clipboard_set=, schedule=, emit=)`: all callbacks optional; closures bridged via `@bui`'s token bridge (§6.1). `@kit` automatically sets `data`, wraps `Node*` in callbacks into borrowed `Node`, and wraps `BKWindow*` into borrowed `Window`.
- `Event { node : Node (borrowed), kind : EventKind, ref : EventRef, a : Double, b : Double }`
  - `EventRef`: `None` / `Text(String)` / `Token(Int)` / `Gesture(GestureInfo)` / `A11y(A11yRequest)` / `Raw(Int)` (debugging only, dereferencing not exposed); decoding rules per kind in §6.2.
  - Helpers: `ev.from_touch() -> Bool`, `ev.gesture() -> GestureInfo?`, `ev.key() -> KeyInfo?` (splits `ref = "text\tkeysym"` for `Text/KeyRelease`), `ev.scroll() -> ScrollInfo?`.
- Test points: 1 decoding case per each of the 26 `EventKind`s (minimal operations triggerable at the `@bui` layer + unit tests constructing decodings directly); string splitting of `ref` (KEY/KEYRELEASE/GESTURE); `from_touch` bit; host callbacks no longer fire after ctx is freed (ghost count 0).

### 5.5 `window.mbt` (M2, L)

- Corresponding C: `BK_window_*` 29 (`supported/new/free/set_callbacks/show/close/is_open/set_title/set_size/get_size/raster/set_gpu/gpu/frames/render_now/timer/cancel_timer/request_frame/wm/wm_get/handle/run/pump/quit/set_stop_check/wake_init/wake/set_keep_alive/set_progress`) + `BK_WINDOW_AREA_*` + `BK_PROGRESS_*`.
- Public API:
  - `@kit.window_supported() -> Bool`; `Window::new(ctx, title, w, h) -> Window?` (failure NULL → `None`), `free()`, `show()`, `close()`, `is_open() -> Bool`, `set_title(String)`, `set_size(w, h)`, `get_size() -> Size`, `raster() -> Raster` (borrowed), `set_gpu(Bool)`, `gpu() -> Bool`, `frames() -> Int`, `render_now()`, `timer(ms) -> Int` (-1 indicates failure), `cancel_timer(id)`, `request_frame(vsync : Bool)`.
  - Callbacks: `set_callbacks(WindowCallbacks{on_timer=, on_close=, on_frame=, on_focus=, hit_test=})` (`on_close` returns `Bool` to keep the window; `hit_test` returns `WindowArea`).
  - `wm(key, a, b)` / `wm_get(key) -> (Double, Double)?`: key strings 1:1 (`"pos"/"minsize"/"maxsize"/"resizable"/"topmost"/"alpha"/"override"/"state"/"lift"/"lower"/"focus"/"move"/"transparent"/"layer"/"anchor"`; queries `"pos"/"state"/"screen"/"pointer"/"scale"`), full list given in docs (`docs/kit-guide`/README).
  - Global loop: `run_event_loop()`, `pump() -> Int`, `quit()`, `set_stop_check(fn() -> Bool)`, `wake_init(cb)`, `wake()`, `set_keep_alive(Bool)`.
  - Taskbar progress: `window.set_progress(ProgressState, fraction : Double)` (`BK_window_set_progress`; also a shell feature, subject to `BK_SHELL_PROGRESS`).
  - 🔶 `window.handle()` (native HWND pointer) is not exposed; access via `@bui` when needed.
- Test points: headless environment checks compilation and `window_supported()` behavior only; manual checklist on display-equipped environments (show/close/title/size/wm/resize/close callbacks/timer/request_frame rendering); `timer` returns id and triggers `on_timer` (using pump + time under headless); callback lifecycle (no callbacks after window free).

### 5.6 `raster.mbt` + `text.mbt` (M3, L)

- Corresponding C: `BUI_raster_*` 48 from `GPU_raster.h` (9 GPU-related ones assigned to `gpu.mbt`; remaining Raster methods), `BUI_text_*` 10, `BK_text_width`, `BK_text_shadow/…` (already wrapped in theme).
- `Raster`:
  - Lifecycle: `Raster::new(w, h) -> Raster`, `free()`, `width()/height()`, `pixels() -> Bytes` (or `FixedArray[UInt32]` view, docs clearly state `0xAARRGGBB` layout and lifetime), `set_alpha(Bool)`, `alpha() -> Bool`, `clear(Rgba)`, `is_gpu() -> Bool`, `damage() -> Array[Rect]?`, `invalidate()`.
  - Drawing (coordinates/colors/units consistent with C and noted in docs): `set_clip(x0,y0,x1,y1)`/`set_clip_none()`, `begin_frame(clip?)`/`end_frame()`/`end_frame_region(...)`, `fill_rect`, `round_rect(x,y,w,h,radius,color)`, `circle`, `ellipse`, `line`, `polygon`, `points`, `gradient(...)`, `box_shadow(...)`, `shadow(...)`, `text(text, x, y, size, color, flags, family?) -> Double`, `text_run(...)`, `image(...)`, `mesh(vertices, indices, texture?, clip?)`, `triangles(...)`, `sphere/hsv_circle` (where applicable), `effect(...)/effect_to(...)` (may also belong to the effect module).
  - `image_forget`? `BUI_image_forget` goes to image; `BUI_pixmap_read`/`BUI_target_create`/`target_clear` go to gpu/target.
- `Text` / `FontFlags`:
  - `@kit.text_measure(text, family?, size, flags) -> Double`, `@kit.text_width(text, family?, size) -> Double` (`BK_text_width`), `@kit.text_vmetrics(family, flags) -> TextMetrics{ascent, descent, gap}`, `@kit.text_add_font(family, flags, data)`, `@kit.text_font_dir(i) -> String?`, `@kit.text_default_font() -> String?`, `@kit.text_generation() -> Int`, `@kit.text_rescan_fonts()`, `@kit.text_prepare(...)`, `@kit.text_run_mask(...)`, `@kit.text_native(...)`.
  - `family` is `String?` (`None` → UI font, passes NULL).
- Test points: pixel assertions for each drawing function (rect/circle/line/polygon non-zero with correct bounding box); `set_alpha` + `clear` transparency; `pixels` layout; `text_measure` on ASCII/CJK/empty string; positive `vmetrics`; mixing `text` with `fill_rect`; `begin_frame/end_frame` + clip; byte-identical output with `oracle/raster_draw.c` (§8.1).

### 5.7 `custom.mbt` (M3, M)

- Corresponding C: `BK_custom_set/data/request_frame/set_cursor/set_touch/has_focus` (6) + `BK_node_context` (already wrapped on node, can add a helper) + `BKCustomClass` + 12 `BKCustomEvent` kinds + `BK_TOUCH_MODE_*`.
- `CustomClass::new(event? : (CustomEvent) -> Bool, frame? : () -> Unit, draw? : (Raster, Rect) -> Unit, free? : () -> Unit, natural_size? : Size)`: `event` returning `true` means handled (C's `return 1`); `draw`'s `rect` is the node's `(x,y,w,h)` in the raster, with clip already set on the raster; `frame` is for rebuilding state in immediate mode (may call `node.invalidate()`, `request_frame`).
- `class.attach(node)` (`BK_custom_set`): `@kit` allocates a token to hold the callback object (`moonbit_incref` root), passes the token as `data`, and records the node→token mapping; cleans up on `detach`/node release (after the `free` callback fires). `request_frame(node, ms)`, `set_cursor(node, Cursor)`, `set_touch(node, TouchMode)`, `has_focus(node) -> Bool` can be `@kit` free functions or `CustomHandle` methods (recommends thin helpers on `Node` like `custom_request_frame(ms)` or `@kit.custom_request_frame(node, ms)`; finalized via `moon info` at implementation time).
- `CustomEvent { kind : CustomEventKind, x, y : Double, button : Int, mods : Mods, clicks : Int, wheel : (Double, Double), text : String, keysym : String, touch_id : Int, touch_phase : TouchPhase, magnify : Double, rotate : Double }` (valid fields differ per kind, explained one by one in docs; unused fields take default values).
- Test points: custom node fills 200×120; `draw` paints a solid block → non-zero pixels; synthesized press/release/motion/wheel/key/keyup/focus/blur/touch/magnify/rotate event counts and fields; `event` returning `true` intercepts keys (`key_taken`); `free` callback fires exactly once on `node.free()`; reentrancy (`request_frame` inside draw).

### 5.8 `canvas.mbt` (M3, L)

- Corresponding C: `BK_canvas_set_item/add_item/put_item/truncate/delete/raise/count` (7) + `BKCanvasItem` (11 `BK_ITEM_*` kinds) + `BK_FIT_*` + `BK_ANCHOR_*`.
- Design:
  - `CanvasItem` follows `@kit`'s constructor style: `CanvasItem::rect(id, x, y, w, h, fill?, outline?, width?, ...)`, `::round_rect(...)`, `::text(id, x, y, text, align/color/size/flags/family)`, `::line(...)`, `::polygon(...)`, `::oval(...)`, `::arc(...)`, `::image(id, box_or_pos, source : ImageSource, fit?, frame?, fade?, no_hit?)`, `::effect(id, box, effect, inputs : Array[Texture?], floats : Array[Double], fallback : ImageSource?)`, `::pass(id, box, effect?, target, ...)`, `::shadow(id, box, cast, radius, blur, color)`; `ImageSource::{Rgba(Bytes, w, h), ImBuf(ImBuf), Src(String), Video(Video), None}`.
  - Display list operations: `@kit.canvas_set_item(canvas, item)`, `canvas_add_item(canvas, item)`, `canvas_put_item(canvas, index, item)`, `canvas_truncate(canvas, count)`, `canvas_delete(canvas, id)` (`id < 0` clears all), `canvas_raise(canvas, id, to_top)`, `canvas_count(canvas) -> Int`.
  - Lifecycle (§4.2): `@kit` maintains an `id → KeepAlive{ family : String, imbuf : ImBuf, video : Video }` table per canvas node; `set/add/put` registers new dependencies, `delete/truncate/replacement/set_item` overwrite releases references (C side no longer borrows after an item is replaced); table is cleared when the canvas node is freed (using a safe path similar to `BK_node_clear_marks`). Docs state clearly: modifying borrowed fields of `@bui` items directly is not protected by `@kit`.
  - Text `family` passes NULL for UI font; empty string in `@kit` is treated as `None`.
- Test points: each of the 11 item types drawn once with non-zero pixels; `set_item` replacement with same id; `put_item` buffer reuse + `truncate`; `delete` single/all; `raise` ordering (pixel occlusion order); `IMAGE` sources `rgba` (copy)/`imbuf`/`src` and `fit`; `TEXT` flag/anchor; borrowed objects released after `truncate` (ASan + counters); `no_hit` + `hititems` hit pass-through (if applicable).

### 5.9 `menu.mbt` (M4, M)

- Corresponding C: `BK_open_menu/open_pie/close_popups/context_menu`, `BK_popup/popup_count/popup_owner`, `BK_menu_row_count/menu_row_rect/menu_row_text`, `BK_menubutton_set_items`, `BKMenuSpec`, `BK_EV_CALL` + `ref` of the `Call` event.
- Design:
  - `MenuItem`: `{ text : String?, icon : Int, shortcut : String?, checked : Bool?, enabled : Bool, id : Int, sub : Array[MenuItem] }` (`text=None` or `"-"` is a separator; `checked` → -1/0/1; `id` is an `@kit` token placed into `BKMenuSpec.ref` internally and returned via `EventRef::Token(id)`; `sub` is expanded recursively borrowing the parent array, and `@kit` keeps the entire tree alive until the menu closes/event handling finishes).
  - `@kit.open_menu(ctx, owner?, items, title?, at : Pos?)`, `open_pie(ctx, items, title?, at : Pos?)`, `close_popups(ctx)`, `context_menu(ctx, x, y, mods) -> Bool`, `popup_count/popup/popup_owner` (`Node` borrowed), `menu_row_count(menu) -> Int`, `menu_row_rect(menu, row) -> Rect?`, `menu_row_text(menu, row) -> String?`, `menubutton_set_items(button, items)`.
- Test points: `popup_count > 0` after `open_menu`; click/keyboard selection triggers `Call` with `EventRef::Token` equal to `id`; submenu expands; pops up after `menubutton_set_items`; `close_popups`; `menu_row_*` valid while open.

### 5.10 `tree.mbt` + `textarea.mbt` + `filebrowser.mbt` + `specialised.mbt` (M4, L)

- `tree.mbt` (`BK_tree_*` 21 + `BKRowIcon` + `BK_row_icon_*`):
  - `TreeItem::new(label, icon)` (owned), `set_label/label()`, `add(child)`, `clear()`, `parent() -> TreeItem?`, `child_count()`, `child(i) -> TreeItem?`, `set(item, key, Double)`/`get(item, key) -> Double`, `set_values(item, Array[String])` (`BK_tree_item_set_values`, strings must be kept alive: copy all `Array[String]` on the `@kit` side and attach to the item's keep-alive), `free()`; `Tree` (helper functions on `canvas`-like nodes or `TreeOps`): `set_roots(tree, Array[TreeItem])`, `selected(tree) -> TreeItem?`, `select(tree, item)`, `row_count(tree) -> Int`, `row(tree, i) -> TreeItem?`, `row_rect(tree, i) -> Rect?`, `set_row_icon(tree, draw : (RowIcon) -> Unit)` (`BK_tree_set_row_icon`; callback token released with tree/on detach).
  - `ref` pointers in tree structures are not exposed; `TreeItem` owned/borrowed rules are the same as §4.2 (`row()`/`selected()`/`child()` return borrowed).
- `textarea.mbt` (`BK_textarea_*` 10 + `BKTextSpan`): `insert(node, offset, text)`, `delete(node, start, end)`, `caret(node) -> Int`, `set_caret(node, offset)`, `selection(node) -> (Int, Int)?`, `set_selection(node, start, end)`, `set_spans(node, Array[TextSpan{start,end,fg?,bg?}])` (C copies the structs; `@kit` handles temporary buffers), `index_at(node, x, y) -> Int`, `pos(node, offset) -> TextPos{x,y,h}`, `see(node, offset)`.
- `filebrowser.mbt`: `file_dialog(title, mode : FileDialogMode, dir?, file?, filters?, multiple?) -> Array[String]` (+ `file_dialog_free` handled by `@bui`); `FileBrowser` node property helper constants (`"dir"/"file"/"button"/"search"/"mode"/"state"/"result"/"execute"…`) written in README, with no dedicated type added in `@kit`.
- `specialised.mbt`: `ramp_count/get/set/active/evaluate/set_active_color`, `curve_count/get/set/evaluate`, `histogram_set`, `gridview_set_colors`, `link_fields` (also on node), `BK_draw_widget` wrapper (`Raster::draw_widget(WidgetDraw)`, fields aligned with `BKWidgetDraw`).
- Test points: tree root/child/row/selection/row rect (after render); row icon callback invoked (record part/icon); textarea edit/selection/spans/caret and `pos`; `file_dialog` does not open (no GUI in CI), only parameter validation tests; ramp/curve numeric roundtrip; draw_widget draws pixels.

### 5.11 `image.mbt` (M4, M)

- Corresponding C: `BK_image_*` 12 (`probe/probe_file/set_budget/set_threads/set_notify/poll/stats/exit/clear_cache/prefetch/format_name/info`), `BK_imbuf_*` 14 (`decode/decode_frame/load/from_rgba/from_argb/free/format/size/pixels/rgba/texture/texture_update/delay/loops`), `BK_node_set_image/set_imbuf/set_image_source/set_image_frame`, `BK_anim_open/next/free/info`, `BUI_image_forget`.
- Design:
  - `ImageInfo{format : Int, width, height, frames, flags : Int}` + `image_probe(Bytes) -> ImageInfo?`, `image_probe_file(path)`.
  - `ImBuf` (owned): `size() -> (Int, Int, Int)` (`w,h,frames`), `pixels(frame) -> Bytes?` (premultiplied `0xAARRGGBB` view), `rgba(frame) -> Bytes?`, `format() -> Int`, `delay(frame) -> Int`, `loops() -> Int`, `texture(frame, w, h) -> Texture?`, `texture_update(...)`, `free()`; `ImBuf::from_rgba(bytes, w, h)` / `from_argb(...)`.
  - Cache: `image_set_budget(bytes)`, `image_set_threads(n)`, `image_set_notify(fn())` (worker thread callback, emphasized in docs), `image_poll() -> Int`, `image_stats() -> ImageStats`, `image_exit()`, `image_clear_cache()`, `image_prefetch(...)`, `image_format_name(format) -> String?`.
  - Node: `node_set_image(node, bytes, w, h)`, `node_set_imbuf(node, ImBuf)` (borrowed—`@kit` registers keep-alive on the node), `node_set_image_source(node, src, fit)`, `node_set_image_frame(node, frame)`.
  - Frame animation (`BK_anim_*` 4): `AnimFrames::open(path) -> AnimFrames?`, `next() -> (ImBuf?, delay) / Bool`, `info() -> ...`, `free()` (type name `AnimFrames` avoids confusion with library-level `anim.mbt`; docs note C symbols `BK_anim_open/next/free/info`).
- Test points: embedded 2×2 PNG (or PPM/generated data) `probe`, `decode` size/pixels/free; `from_rgba` roundtrip; cache stats fields; `set_budget` zero/negative behavior; non-zero rendering after setting node image; GIF frame stepping (embedded small GIF); safe to `poll` again after `image_exit`.

### 5.12 `video.mbt` + `sound.mbt` (M4, S/M)

- `video.mbt` (`BK_video_*` 23 + `BK_node_set_video` + `VideoState`): `Video::new(path) -> Video?`, `free()`, `play()/pause()`, `seek(sec)`, `set_loop(Bool)`, `set_controls(Bool)`, `set_muted(Bool)`/`muted() -> Bool`, `set_volume(Double)`/`volume() -> Double`, `set_rate(Double)`, `set_audio_effects(Bool)`/`audio_effects() -> Bool`, `set_poster(?)`, `set_listener(fn(VideoState))`, `state() -> VideoState`, `duration() -> Double`, `time() -> Double`, `size() -> (Int, Int)`, `has_audio() -> Bool`, `texture(w, h) -> Texture?`, `video_backends() -> String?`; `node_set_video(node, Video, fit)` (borrowed: keep-alive registered on node).
- `sound.mbt` (`BK_sound_*` 10): `Sound::new(path) -> Sound?`, `free()`, `play()/pause()`, `seek(sec)`, `set_volume(Double)`/`volume() -> Double`, `duration() -> Double`, `time() -> Double`, `state() -> SoundState` (per actual enum).
- Test points: API contract in environments without media files/audio devices (`new` failure returns `None` or subsequent state is Error; `volume` set/get; `node_set_video` borrow registration; `video_backends()` string); manual/nightly tests when assets are available (non-blocking for CI).

### 5.13 `screen.mbt` (M5, M)

- Corresponding C: `BK_area_split/join/dock/swap/close` (5), `BKScreenAxis` (`BK_AXIS_H/V`), `BKDock` (`BK_DOCK_*`), `BK_AREA_NEW/CLOSE/WINDOW`, screen/region properties (`"layout"/"ops"/"transparent"/"editor"/"region"/"size"/"hotkey"/"full"/"hidden"/"side"/"overlap"/"resizable"/"maxsize"`, etc., string keys via `Node.set_*`).
- API: `area_split(area, axis, factor) -> Node?` (new area, borrowed or owned? C returns a node owned by the screen → **borrowed**), `area_join(area, target)`, `area_dock(area, target, dock, factor)`, `area_swap(a, b)`, `area_close(area)`; `screen_layout_json(screen) -> String?`, `set_screen_layout_json(screen, json)`; helper: `new_area_node(editor : String) -> Node` (`Node::new(NodeKind::Area)` + `set_str("editor", …)`).
- Test points: create screen + two areas, after `area_split` `child_count`/`area` events (`EventKind::Area`, decoding `EventRef`/`a`/`b` into `AreaInfo`); layout string consistent (or behavior consistent) after `layout` JSON save → modify → restore; tree structure changes from `join/dock/swap/close`; `BK_EV_RESIZE/MOVE` decoding helpers.

### 5.14 `shell.mbt` (M5, M)

- Corresponding C: `BK_shell_add_recent/shell_features/set_callbacks/set_app_id` (4), `BK_tray_new/free/set_icon/set_menu/set_tooltip` (5), `BK_notify`, `BK_recent_searches_clear/enable/load/save` (4), `BKShellCallbacks`, `BK_SHELL_*` feature bits.
- API: `shell_features() -> ShellFeatures` (bitset: `Tray/Notify/Progress/Recent`); `shell_set_callbacks(ShellCallbacks{emit=})`, `shell_add_recent(path)`, `shell_set_app_id(id)`; `Tray::new(icon?, tooltip?) -> Tray?`, `free()`, `set_icon(icon)`, `set_tooltip`, `set_menu(items)`; `notify(title, body) -> Int`; `recent_searches_enable/load/save/clear`; `ref` decoding of `EventKind::Click/Double/Call/Activate` on tray/notification (`EventRef::Token` or tray/`a11y` rules per header).
- Test points: `shell_features()` bits and the contract "calling when there is no desktop environment does not crash and returns 0/NULL"; tray menu/notifications skipped in environments without system support (`#skip` marker); recent searches file path injectable (temp file) to test load/save/clear.

### 5.15 `a11y.mbt` (M5, S)

- Corresponding C: `BK_a11y_supported/wanted/set_subtree/tree/action` (5) + `BKA11yNode` + `BK_ROLE_*` + `BK_A11Y_*` constants + `BKA11yRequest` + `BK_EV_A11Y_TREE/A11Y_ACTION`.
- API: `a11y_supported() -> Bool` (`false` when build has no a11y—consistent with `--features`, K14 accepts this semantics), `a11y_wanted(node) -> Bool`, `set_subtree(node, Array[A11yNode])`, `a11y_tree(ctx) -> Array[A11yNode]?` (per actual signature), `a11y_action(ctx, A11yRequest) -> Bool`; `A11yNode` builder (`id/parent/role/level/flags/name/description/value/x/y/w/h/numeric/widget`); `Role` constants/enum (`BK_ROLE_*` 40+, generated); `EventRef::A11y(A11yRequest)` decoding (`ref` of `BK_EV_A11Y_ACTION` points to `BKA11yRequest`).

- Test points: `a11y_supported()` consistent with build options; `set_subtree` does not crash in non-a11y builds and `action` returns false; `A11yNode` struct mirror field checks (guaranteed by `_Static_assert` at the `@bui` layer); `EventRef::A11y` decoding unit test.

### 5.16 `gpu.mbt` + `effect.mbt` (M5, M)

- Corresponding C: `BUI_gpu_*` 8 (`set_default/default/set_api/api/set_adapter/adapter/set_slug/slug`), `BUI_texture_*` 4, `BUI_target_create`, `BUI_pixmap_read`, GPU-related among `BUI_raster_*` (`gpu_attach/gpu_poll/gpu_pending/gpu_release/gpu_api/is_gpu/present_native/sink`? grouped per header), `BUI_effect_create/error/free` (3), `BUI_raster_effect/effect_to/target_clear` (can also be exposed on raster), `BK_EV_*`/`BK_ITEM_EFFECT`.
- API:
  - `@kit.gpu_set_default(Bool)`, `gpu_default() -> Bool`, `gpu_set_api(GpuApi)`, `gpu_api() -> GpuApi`, `gpu_set_adapter(GpuAdapter)`, `gpu_adapter()`, `gpu_set_slug(String)`, `gpu_slug()`; `Raster::gpu_attach(...)`, `gpu_poll() -> Bool`, `gpu_pending() -> Int`, `gpu_is_gpu()`, `gpu_release()`.
  - `Texture::new(w, h, data?)/update/free/size() -> (Int, Int)`; `@kit.target_create(w, h) -> Target?` (GPU render target).
  - `Effect::new(name, source, inputs : Int, floats : Int) -> Result[Effect, String]`, `Effect::free()`, `Effect.error() -> String?`; `Raster::effect(effect, dst_rect, inputs, floats)`, `effect_to(target, effect, ...)`.
- Test points: without GPU/under software raster `Effect::new` returns a usable id + `error` (may be empty or compile failure text) → `effect` uses fallback drawing; `Texture::new/update/size/free` lifecycle; `gpu_set_default(false)` restores; `target_create` behavior under CPU-only (`None` or usable) tested per implementation; manual/nightly tests with GPU (`--frames`).

### 5.17 `anim.mbt` (M6, L; `BUI_anim.h` 63)

- Corresponding C groups:
  - `BK_ease_*` (6): `bezier/parse/eval/points/path/register` → `Ease` value type + `ease_eval`, `ease_parse`, `ease_bezier(...)`, `ease_points`, `ease_path`, `ease_register`.
  - `BK_spring_*` (5): `default/eval/settle/duration/bounce` → `Spring` value type + `spring_eval(...) -> Double`, `spring_settle(...)`, `spring_duration(...)`, `spring_bounce(...)`.
  - `BK_tween` (1) + `BK_motion_*` (27): `Motion`/`MotionVars`/`Track`/`Tween`; `play/pause/resume/kill/seek/restart/reverse/set_progress/set_time_scale/set_total_progress/...`, `progress/time/duration/velocity/is_active/paused/reversed/time_scale/complete/retain/release`, `vars_default/vars_check/vars_motion_defaults/clamp_repeat`. Callback/object model (`BKAnimClass` + `void *obj` + `BKTrack`) is bridged to MoonBit closures via tokens on the `@kit` side; `Track` supports numbers/colors/vectors (fully mirrored per header `BKTrack` kinds).
  - `BK_timeline_*` (5): `timeline(vars)`, `timeline_add`, `timeline_call`, `timeline_label`, `timeline_label_time`.
  - `BK_stagger` (1), `BK_inertia_default` (1).
  - `BK_anim_*` (17): `tick(now_ms)`, `active/available/exit`, `node_has(node)`, `prop/node animation queries`, `prop_name`, `parse_value`, `reduced_motion/set_reduced_motion`, `set_clock/host_clock/set_host_clock`, `set_time_scale`, `set_lag_smoothing`, `set_wake`, `kill_target`.
- Design: value types `Ease/Spring/Inertia` are pure data (`derive(Eq)` or immutable); `Tween/Motion` are handles (owned + `release/kill`); all time units follow the header (seconds/milliseconds checked function by function and written into docs). First build a semantics table from per-function header comments (template in Appendix C), then implement.
- Test points: `ease_eval` endpoints 0/1, `ease_bezier(0.25,0.1,0.25,1)` numeric reference points; `spring_eval` convergence at t=0/large t; monotonic progress of tween driven by `BK_anim_tick`; `reduced_motion` toggle; timeline label times and callback triggering (virtual clock, no sleep).

### 5.18 `misc.mbt` (alongside M3–M5, S)

- Holds miscellaneous items: `BK_draw_widget` (`WidgetDraw` mirror + `Raster::draw_widget`), `BK_cursor(ctx)` (if not wrapped in context), `BK_tooltip_visible/BK_modal_active` go to context, `BK_unit/scale` go to theme. Principle: **every unclassified kit header function must have a home** (`check_kit_coverage.py` fails on unclassified).

---

## 6. Event Model and Callback Bridging

### 6.1 Bridging Principles

- All C→MoonBit callbacks go through `@bui`'s single trampoline + token registry: `@kit` is only responsible for "attaching closures/structs to tokens, translating arguments into `@kit` types, and translating return values back to C conventions"; `moonbit_incref/decref`, deferred release, and safe dropping of unknown tokens are all implemented at the `@bui` layer and not duplicated in `@kit`.
- Do not `free` handles inside callbacks or reentrantly free (stated in docs; `@kit` internally uses deferred queue/marking for `free`); `@kit` handlers do not raise exceptions (C callbacks must not unwind).
- Each attachment point (Host, WindowCallbacks, CustomClass, RowIconFn, Image notify, ShellCallbacks, anim callbacks) maintains an owner of `token → closure object` on the `@kit` side; `set_*` replacing an old callback releases the old token; freeing a handle releases its corresponding token.
- `data` parameters: `void* data` of `Host`/`WindowCallbacks`/`CustomClass`/`ShellCallbacks` is always a token allocated by `@kit`; C-side `void*` such as `Context.set_user(token) / user()` and `Node.set_ref` are mapped using integer tokens (`Int`) (no pointers passed; for host objects see `@bui`).

### 6.2 Host Events (26 `BK_EV_*` kinds)

| EventKind | C | `ref` decoding | Meaning of `a`, `b` (per header comments) |
|---|---|---|---|
| Change | `BK_EV_CHANGE` | None | Value changed (`"set_value"`, etc.) |
| Click | `BK_EV_CLICK` | None | Button pressed |
| Call | `BK_EV_CALL` | `Token(id)` (menu/hotkey/tray) | Menu item/hotkey callback |
| Rename | `BK_EV_RENAME` | None | `a` = row/item index; read text from `"edit"` |
| Activate | `BK_EV_ACTIVATE` | None | `a` = index (grid double-click/Return) |
| Toggle | `BK_EV_TOGGLE` | Per header (item ref → `Token` or `None`) | tree expanded column `a`, new value `b` |
| Browse | `BK_EV_BROWSE` | None | Path bar browse button |
| Press / Release / Double / Motion / Enter / Leave | Same name | None | `a`,`b` = node-relative coordinates |
| Key | `BK_EV_KEY` | `Text("text\tkeysym")` → `KeyInfo{text, keysym}` | `a` = mods |
| Wheel | `BK_EV_WHEEL` | None | `a` = delta |
| Submit | `BK_EV_SUBMIT` | None | Enter in text field |
| View | `BK_EV_VIEW` | None | Scroll view changed (`"viewevents"`) |
| Scroll | `BK_EV_SCROLL` | None | `a`=0 moveto (`b`=fraction)/1 units/2 pages (`b`=count) |
| Configure | `BK_EV_CONFIGURE` | None | `a`=width, `b`=height |
| KeyRelease | `BK_EV_KEYRELEASE` | `Text("\tkeysym")` → `KeyInfo{text:"", keysym}` | `a` = mods |
| Area | `BK_EV_AREA` | None | `a` = area child index; `b` = `BK_AREA_NEW/CLOSE/WINDOW` → `AreaEvent` |
| Move | `BK_EV_MOVE` | None | `a` = old index, `b` = new index |
| Resize | `BK_EV_RESIZE` | None | `a` = size, `b` = hidden |
| A11yTree | `BK_EV_A11Y_TREE` | None | Screen reader starts reading |
| A11yAction | `BK_EV_A11Y_ACTION` | `A11y(A11yRequest)` (decoded from copy of `ref = BKA11yRequest*`) | `id/action/num/text` |
| Gesture | `BK_EV_GESTURE` | `Gesture(GestureInfo)` (splits `ref = "mods kind x y"`; `kind` converts to `Magnify/Rotate`; `x,y` relative to node; `a` = scale delta/angle) | `a` = amount |

Implementation requirements: `event_test.mbt` has at least 1 decoding/field assertion per kind; does not crash on unknown/invalid `ref` (`EventRef::None` or `Raw`).

### 6.3 Custom Events (12 `BK_CUSTOM_*` kinds)

`Press/Release/Motion/Leave/Wheel/Key/KeyUp/Focus/Blur/Touch/Magnify/Rotate`, fields corresponding to `BKCustomEvent`: `type → CustomEventKind`; `x,y`; `button` (PRESS/RELEASE: 1 left/2 middle/3 right); `mods` (`BK_SHIFT|CTRL|ALT` and `BK_BUTTON*`); `clicks` (2=double-click); `wheel_x/wheel_y` (ticks); `text` (KEY input text); `keysym` (X11 name); `touch_id/touch_phase` (`BK_TOUCH_MODE_RAW`); `magnify` (change since last); `rotate` (degrees, counterclockwise positive). `CustomClass::event` returns `Bool` (`true` = consumed; unconsumed keys continue to kit shortcuts).

### 6.4 Window Callbacks

`on_timer(id)`, `on_close() -> Bool` (`false` prevents closing), `on_frame()` (called after `request_frame` and before rendering, used to rebuild UI), `on_focus(active : Bool)`, `hit_test(x, y) -> WindowArea` (when `"override"=2` for custom-drawn title bars). `Timer` is paired via `on_timer` + `window.timer(ms)/cancel_timer(id)`.

### 6.5 Tokens and `ref` Fields

- Menu `MenuItem.id`, `Context.bind(combo, id)`, `Shell` menu item `id`: passed as `ref` of `BKMenuSpec.ref`/`BK_bind`; `@kit` maintains `token → callback/data` on its side, and the callback (`EventKind::Call`) returns `EventRef::Token(id)`; tokens increase monotonically and are not reused; reclaimed when the menu closes or `Context` is freed.
- Do not stuff MoonBit object pointers directly into `void* ref` (GC safety); callback objects that need to be retained by C always go through `@bui`'s `moonbit_incref` token table.

---

## 7. Examples and Documentation

### 7.1 Examples (`src/examples/`; Phase 1 acceptance D3/K13)

| Package | Purpose | `@kit` modules used | Acceptance |
|---|---|---|---|
| `kit_hello` | 1:1 port of "Hello from C" in `docs/c-api.md`: `frame` + `slider` + `button` + pack geometry + `Host.emit` printing; renders headless to PPM/PNG by default (`--cpu` mode) | node/context/host/window/raster/theme | **Byte-identical** with headless output of `oracle/kit_hello.c`; `--window` build passes |
| `kit_gallery` | Widget gallery + three geometry managers (pack/grid/place) + theme switching (dark/light) + text | node/context/host/window/raster/theme/tree | Non-empty screenshot + stable across two runs; pixel-identical with oracle (`oracle/gallery.c`) |
| `kit_headless` | Pure `Raster` offscreen: rect/rounded rect/circle/line/polygon/gradient/shadow/text/mesh, PNG output (uses `mizchi/image` in this example only) | raster/text | Byte-identical with `oracle/raster_draw.c` |
| `kit_canvas` | `canvas` display list: rect/text/image/roundrect/shadow/effect(fallback); `put_item/truncate/raise/delete`; `hititems` | canvas/node/theme/image | Screenshot + count assertions |
| `kit_custom` | `custom` node: event/frame/draw state machine (click counting, hover color change); synthesized input sequences (press/release/motion) | custom/context/host/raster | Screenshot + event log JSON matches expectations |
| `kit_screen` | `screen` + 2 `area`s, `split/dock`, `layout` save/restore, `BK_EV_AREA` handling | screen/node/context/host | Structural assertions + screenshot |

Common conventions: every `kit_*` example's `fn main` supports `--out <path>` (or `--headless`); defaults to headless in display-less environments; window mode compiles and requires a GUI to run (CI does not run it). Headless output has fixed dimensions (e.g., 320×120 / 400×300) and is deterministic.

### 7.2 Documentation

- `src/kit/README.mbt.md` (original text): install/import, Hello (doctest), Node/properties/geometry, Context/Host/Event, Window and message loop, Raster/Text, Custom/Canvas, Image/Video/Sound, Screen/Areas, Shell, A11y, GPU/Effect, Anim, **relationship with `@bui` and escape hatches**, list of limitations (single-threaded/single-window, borrowing/ownership, `ref` not exposed).
- `docs/kit-coverage.md` (script-generated + manual concept table): concept matrix (17-row concept table + sections) and per-symbol assignment; each row: concept → C symbol → `@kit` entry → test/example → status (`wrapped/excluded(reason)`).
- `docs/kit-guide.md` (optional, late P2.5): property key tables (common keys per node type), `wm` key table, `GEOM_*` key table.

---

## 8. Test Strategy and Acceptance

### 8.1 Test Pyramid (`@kit`)

| Layer | Content | Means | Gate |
|---|---|---|---|
| L0 Static | Format/type/warnings/boundary constraints | `moon fmt --check`, `moon check --target native --warn-list +73`, `check_ffi_policy.py --layer kit` (no `extern "c"` in `src/kit`, no raw pointers, imports only `@bui`) | Zero failures |
| L1 Unit | Value types/enum conversions/`EventRef` decoding/ownership rules (owned/borrowed)/`NodeKind`/string boundaries/token table | Per-module `*_test.mbt` | ≥1 test per public API; core branches ≥90% |
| L2 Integration (headless) | hello rendering, event injection closed loop (press/release/click/change), custom event sequences, canvas display list, theme, image decode, tree/textarea, screen split/layout, anim virtual clock | `integration_test.mbt` + examples headless | All pass; byte-identical across two runs |
| L3 Oracle | C oracle (pure C, calling kit directly) vs MoonBit headless output | `oracle/kit_hello.c`, `oracle/raster_draw.c`, `oracle/gallery.c`; `golden.py oracle` | Byte-identical (P0) |
| L4 Memory/robustness | ASan/UBSan, handle counts, ghost callbacks, 10k create/free, borrowed object lifetimes, fuzz event sequences | `run_asan.py`, soak, `fuzz_kit` | Zero reports; handles back to zero; ghost=0 |
| L5 Window/platform | Real window interaction (display environment/manual/nightly) | Manual checklist (show/close/resize/title/wm/timer/frame/input/drag-and-drop/IME/scaling) | All checked before release |

### 8.2 Concept Coverage Matrix (Concrete Form of K12)

The **17-row concept table** + sections of `docs/c-api.md` map to `@kit` modules (each item must land in a single primary module, with a test/example name in `docs/kit-coverage.md`):

| Concept (c-api.md) | Primary `@kit` module | Concept (c-api.md) | Primary `@kit` module |
|---|---|---|---|
| Nodes | `node.mbt` | Theme | `theme.mbt` |
| Properties | `node.mbt` | Text | `text.mbt` |
| Geometry | `node.mbt` | Raster alpha | `raster.mbt` |
| Context | `context.mbt` | Specialised (canvas/textarea/tree/menus/ramp/undo…) | `canvas.mbt`/`textarea.mbt`/`tree.mbt`/`menu.mbt`/`specialised.mbt`/`context.mbt` |
| Host | `host.mbt` | Custom nodes | `custom.mbt` |
| Events | `event.mbt` | File browser | `filebrowser.mbt` |
| Windows | `window.mbt` | Accessibility | `a11y.mbt` |
| GPU rendering | `window.mbt`/`gpu.mbt` | Meshes and textures | `gpu.mbt` |
| — | — | GPU effects | `effect.mbt` |

Sections: Hello from C → `kit_hello`; Images → `image.mbt`; Video → `video.mbt`; Screens, areas and regions → `screen.mbt`; Tray/notifications/… → `shell.mbt`; Versioning → `version.mbt`; Showing the kit in your own window → `render`/input injection in `context.mbt` + `gpu.mbt` (embedding seam); A different layer: render sinks → marked "another layer, `@bui` only".

`check_kit_coverage.py` inputs: `docs/kit-coverage.md` (or data table `scripts/kit_coverage.toml`) + `src/kit/pkg.generated.mbti` from `moon info` + `// C: BK_xxx` annotations in test files; output: lists of missing API/missing tests/missing docs/unclassified symbols; if any list is non-empty → CI fails.

### 8.3 Concrete `@kit` Evidence for K12–K15

| Gate | Evidence commands/artifacts |
|---|---|
| K12 | `python scripts/check_kit_coverage.py` exits 0; `docs/kit-coverage.md` 17 concept rows + sections all green; 0 unclassified C symbols (exclusion list in Appendix B has per-item justification) |
| K13 | `moon run src/examples/kit_hello --target native -- --headless --out a.ppm` output `cmp`-identical with `oracle/kit_hello`; README doctest passes in `moon test --target native`; `kit_gallery/kit_headless/kit_canvas/kit_custom/kit_screen` build and run |
| K14 | `event_test.mbt` 26-kind decoding table tests; `custom_test.mbt` 12-event roundtrips; ghost/UAF/ASan cases; `free` ordering tests |
| K15 | `check_ffi_policy.py --layer kit`; `moon tree src/kit` (only `justjavac/bui`); `moon info --target native` confirms no raw pointer/no extern leakage |

### 8.4 `@kit` Definition of Done (Entry criteria: `@bui` P2 passes K1–K11)

- [ ] All modules in §5 completed, `moon test --target native` all green; 100% public API has doc comments (including `C:` line).
- [ ] `src/kit` has zero third-party dependencies, zero `extern "c"`, zero `native-stub`; `moon tree src/kit` contains only `justjavac/bui`.
- [ ] K12–K15 all green; `docs/kit-coverage.md` generated with no diff.
- [ ] All six examples build; `kit_hello`/`kit_headless`/`kit_gallery` byte-identical to C oracle.
- [ ] ASan/UBSan zero reports; soak (10k loops) leak-free; ghost callbacks 0; dedicated borrow lifetime tests pass.
- [ ] `src/kit/pkg.generated.mbti` baseline committed; public API changes require explicit `check_api_diff` annotation.
- [ ] Phase 2 interface freeze review: all `Node/Context/Window/Raster/CustomClass/CanvasItem/Text/Theme/Effect/Screen/Image` entry points needed by `rabbita_bui` are in place (host requirements listed in `PLAN.md` §2.3.6 checked item by item).

---

## 9. Milestones and Task Breakdown

> Sizes S/M/L are relative effort; they do not represent calendar time. Dependencies: `M0 → M1 → {M2, M3} → M4 → M5 → M6 → M7` (M6 depends only on `@bui`'s anim bindings and can run in parallel with M4/M5; M2 and M3 can run in parallel after M1, with M3's custom/canvas preceding M5's gpu).

### M0 Preparation and Probes (S, entry: `@bui` P1 usable or synchronized)
- Build `src/kit/` skeleton (`moon.pkg`, `version.mbt`, preliminary `theme.mbt`, README placeholder); `docs/kit-coverage.md` empty table + `scripts/check_kit_coverage.py` prototype; `oracle/kit_hello.c`.
- Probes (written into `_analysis` or directly as unit tests):
  1. **kit hello probe**: `@bui.node_new("frame"/"slider"/"button")` + `BK_geom_set_manager(PACK)` + `BK_context_new` + `BK_render → Raster` → non-zero pixels; confirm pack geometry (`fill/pady0`) and widget drawing (theme dark); `BK_version()==600`.
  2. **Event/callback probe**: confirm `ref` forms needed for all 26 decodings of `Host.emit` → `Event` one by one (at least KEY/KEYRELEASE/GESTURE/SCROLL/A11Y_ACTION); `CustomClass` event/frame/draw closed loop.
  3. **Borrow lifetime probe**: survival and release of `child()`/`Raster from window`/`CanvasItem`'s `imbuf`/`video`/`family`.
  4. **Theme/text/image**: `theme_color` reading, `text_measure`, `image_probe/decode` (embedded small image).
- Exit: probe tests pass; `oracle/kit_hello` output matches MoonBit probe output; empty coverage table runs.

### M1 Core Objects and Events (M; entry M0 + `@bui` P1)
- First version of `version.mbt`, `theme.mbt`, `node.mbt`, `context.mbt`, `host.mbt`, `event.mbt` (including 26 decodings), `misc.mbt`.
- Exit: headless `kit_hello` equivalent test (frame/slider/button rendering + host emit); Event decoding part of K14; handle count/owned-flag unit tests pass.

### M2 Windows and Message Loop (M; entry M1)
- `window.mbt` (29 + callbacks + wm + timer/frame + message loop + wake/keep_alive/stop_check + progress).
- Exit: window API unit tests (callbacks/return values testable headless); `Window` window-mode example `--window` compiles; manual checklist (with display) passes; callback UAF/ghost tests pass.

### M3 Drawing: raster / text / custom / canvas (L; entry M1; depends on `@bui` raster/text/canvas/custom bindings)
- `raster.mbt`, `text.mbt`, `custom.mbt`, `canvas.mbt`; `src/examples/kit_headless`, `kit_canvas`, `kit_custom`; `oracle/raster_draw.c`.
- Exit: `kit_headless` byte-identical with oracle; custom 12-event roundtrip + drawing; canvas 11 item types; borrow lifetime / ASan dedicated tests.

### M4 Data and Views (L; entry M3 (canvas/image borrowing))
- `image.mbt`, `video.mbt`, `sound.mbt`, `tree.mbt`, `textarea.mbt`, `filebrowser.mbt`, `menu.mbt`, `specialised.mbt`.
- Exit: image decode/cache/frame-stepping tests (embedded PNG/GIF); tree/textarea/menu/ramp/curve tests; `kit_gallery` matches oracle.

### M5 Screen / Shell / A11y / GPU-Effect (L; entry M4)
- `screen.mbt`, `shell.mbt`, `a11y.mbt`, `gpu.mbt`, `effect.mbt`; `src/examples/kit_screen`; related extensions to `oracle/gallery.c`.
- Exit: screen split/layout save-restore/event decoding; shell feature bits and headless degradation; a11y no-adapter semantics; effect fallback drawing; GPU settings interface; window examples compile.

### M6 Animation Engine (L; entry M1 + `@bui` `BUI_anim.h` bindings; can run in parallel with M4/M5)
- `anim.mbt`: ease (6), spring (5), tween (1), motion/anim (27+17), timeline (5), stagger/inertia (2).
- Exit: numeric tests (ease endpoints/Bezier references, spring convergence, tween progress virtual clock, timeline labels); ≥1 test per function; callback token release without leaks.

### M7 Examples, Docs, Audit, and Freeze (M; entry M1–M6)
- Complete §7 examples and README (doctest); `docs/kit-coverage.md` 100%; integrate `check_kit_coverage.py` into CI fast lane; ASan/soak/fuzz; `moon info` baseline; K12–K15 sign-off; Phase 2 interface freeze review (last item of §8.4); prepare to change `PLAN.md` Phase 2 status to "ready to start".

---

## 10. Risks and Mitigations (kit-specific)

| # | Risk | Impact | Mitigation | Trigger signal |
|---|---|---|---|---|
| K-R1 | pack/grid/place geometry semantics (Tk-style) have undocumented corners (e.g., `fill/expand/anchor/sticky` combinations, grid weight), and probes cover only a few | Medium | M0 multi-scenario oracle probes + pinning down with `kit_gallery`; README clearly lists verified combinations; do not guess semantics, defer to kit behavior | hello/gallery pixels or layout mismatch |
| K-R2 | `ref` semantics vary across the 26 `BK_EV_*` kinds (C string/`BKA11yRequest*`/custom pointer/integer), risking decoding ambiguity or out-of-bounds dereference | High | §6.2 per-kind table + ≥1 test per kind; never deref unknown ref; `ref` strings only copied and split; `A11yRequest` decoded from a copy | Event tests fail / ASan errors |
| K-R3 | Borrowed handles mistakenly freed (`child/parent/root/row/selected/window.raster`; `family/imbuf/video` borrowed by `CanvasItem`; `node_set_imbuf/video`) | High | owned flag (§4.2) + borrowed `free()` no-op; borrow registrations in keep-alive table; dedicated ASan/count tests; PR checklist | Double-free/UAF; ASan; corrupted pixels |
| K-R4 | Background threads, notifications, and shutdown timing for image/video/sound (`image_poll/notify/exit`, `video_free`, audio output) | Medium-high | Wrap strictly per c-api/header semantics; shutdown order written into README + tests (`video_free` before `image_exit`); CI uses embedded assets/silent device paths; worker thread callbacks only forward | Shutdown hang/leak/crash |
| K-R5 | Window/event loop platform differences (Win/X11/Wayland/Cocoa); CI has no display environment | Medium | headless as primary testing; windows only compile + manual checklist; Linux CI does not run window tests; `window_supported()` branch tests | Flaky window tests; CI display errors |
| K-R6 | GPU unavailable / shader compilation fails (software raster CI) | Medium | `Effect::new` returns `Result` + `error()`; fallback paths of canvas/raster effect must have tests (fallback drawing without GPU); `gpu_*` settings verified only when GPU is present | Abnormal effect-related pixels/return values |
| K-R7 | Upstream pre-1.0 ABI/API changes (`BKHost`/`BKCanvasItem`/`BKCustomEvent` structs may add fields) | Medium | `@kit` calls only `@bui` (struct mirrors and `_Static_assert` live in `@bui`); run `check_kit_coverage.py` during upgrade playbook to check concept table; `@kit` does not depend directly on field offsets | kit tests/examples fail after upgrade |
| K-R8 | Scope creep: introducing styling/layout/HTML/Val/typed animations into `@kit` | Medium-high | Hard boundaries (§1.3) written into PR checklist and `check_ffi_policy.py --layer kit`; new requirements go to Phase 2; `@kit` wraps only kit concepts | PR contains `Style`/crater/HTML-related APIs |
| K-R9 | `BUI_anim.h` 63 functions have complex semantics (`BKTrack`/`BKMotionVars`/object callbacks/time units) and M6 is large | Medium-high | First read header comments function by function to build semantics table (Appendix C); split into small commits for ease/spring/tween/verbs; virtual clock numeric tests; if over budget M6 can split into M6a (ease/spring/tween/stagger/inertia) and M6b (motion/timeline/anim/tick), but Phase 1 must still cover all (callable from @kit) | M6 repeatedly delayed; animation tests hard to write |
| K-R10 | `@kit` API design rework (major changes after naming/ownership/event model settled) | Medium | M0 first runs API freeze review on four modules `version/theme/node/host/event`; `@kit` marked experimental (0.x); subsequent changes incremental only, no signature changes | Phase 2 interface freeze review raises blockers |

---

## 11. Open Questions (confirm before implementation, defaults provided)

| # | Question | Default decision |
|---|---|---|
| Q1 | Style: method receiver (`node.set_num`) or pure free functions (`@kit.set_num(node, …)`) | Method receiver + free functions only for global/receiverless ones (§4.1) |
| Q2 | Should `NodeKind` enumerate all 57 internal classes | 40 public types + common classes `Screen/Area/Sidebar/Filebrowser/…` + `Raw(String)`; full table in README |
| Q3 | Expose `.raw() -> @bui.Node` on `Node` | Provide (not recommended in docs) |
| Q4 | Allow `mizchi/image` in examples | Allow (examples only; `src/kit` core has 0 third-party) |
| Q5 | Window examples in CI? | Compile in CI; run only in nightly/manual with display |
| Q6 | Full 63 functions in `anim.mbt` in Phase 1? | Yes (M6, can split into M6a/M6b with the same exit) |
| Q7 | Integer token upper limit for C-side `void* user`/`ref` | `Int` (32-bit or above); token table limits verified in tests |
| Q8 | Should README be bilingual Chinese/English | Primarily Chinese (consistent with `PLAN.md`), symbols/comments in English |

---

## Appendix A: C Symbol Group → `@kit` Module Assignment Master Table

(Group counts come from script tallying of `BUI_kit.h`; cross-group assignments of individual functions are noted in remarks; per-symbol table is generated by `check_kit_coverage.py`.)

| C group | Count | `@kit` module | Milestone | Remarks |
|---|---:|---|---|---|
| `BK_window_*` | 29 | `window.mbt` | M2 | `run/pump/quit` are free functions; `set_progress` is also mentioned in `shell` |
| `BK_node_*` | 24 | `node.mbt` (15) + `image.mbt` (4: `set_image/set_imbuf/set_image_source/set_image_frame`) + `video.mbt` (1: `BK_node_set_video`) + Appendix B (4: `set_ref/ref/set_borrowed_ref/borrowed_ref`) | M1/M4 | Total 15+4+1+4=24 |
| `BK_video_*` | 23 | `video.mbt` | M4 | `BK_node_set_video` (in `BK_node_*` group) also belongs to `video.mbt`, see row above |
| `BK_tree_*` | 21 | `tree.mbt` | M4 | Includes `BK_tree_set_row_icon` |
| `BK_imbuf_*` | 14 | `image.mbt` | M4 | — |
| `BK_theme_*` | 13 | `theme.mbt` | M1 | Includes `BK_set_theme` (in `BK_set_*` group) |
| `BK_image_*` | 12 | `image.mbt` | M4 | — |
| `BK_set_*` | 12 | `node.mbt` (`set_num/set_str/set_color/set_strs`) + `theme.mbt` (`set_font/set_font_size/set_scale/set_text_shadow/set_animations/set_theme`) + Appendix B (`set_ref_hooks`) | M1 | `set_pointer` goes to `context`/misc (per signature) |
| `BK_sound_*` | 10 | `sound.mbt` | M4 | — |
| `BK_textarea_*` | 10 | `textarea.mbt` | M4 | Includes `BKTextSpan` |
| `BK_context_*` | 9 | `context.mbt` (`context_menu` goes to `menu`) | M1 | — |
| `BK_canvas_*` | 7 | `canvas.mbt` | M3 | — |
| `BK_custom_*` | 6 | `custom.mbt` | M3 | — |
| `BK_ramp_*` / `BK_curve_*` | 6 / 4 | `specialised.mbt` | M4 | — |
| `BK_a11y_*` | 5 | `a11y.mbt` | M5 | — |
| `BK_area_*` | 5 | `screen.mbt` | M5 | — |
| `BK_icon_*` | 5 | `theme.mbt` | M1 | — |
| `BK_tray_*` | 5 | `shell.mbt` | M5 | — |
| `BK_android_*` | 4 | Not wrapped (Appendix B) | — | Android embedding |
| `BK_anim_open/next/free/info` | 4 | `image.mbt` (`AnimFrames`) | M4 | GIF/WebP frames; name distinguished from `BUI_anim.h` |
| `BK_geom_*` | 4 | `node.mbt` | M1 | — |
| `BK_recent_*` (searches) | 4 | `shell.mbt` | M5 | — |
| `BK_shell_*` | 4 | `shell.mbt` | M5 | — |
| `BK_get_*` | 3 | `node.mbt` | M1 | — |
| `BK_ime_*` | 3 | `context.mbt` | M1 | — |
| `BK_key` / `BK_key_release` / `BK_key_taken` | 3 | `context.mbt` | M1 | — |
| `BK_menu_row_*` | 3 | `menu.mbt` | M4 | — |
| `BK_popup*` | 3 | `menu.mbt` | M4 | — |
| `BK_scroll*` | 3 | `context.mbt` | M1 | — |
| `BK_clipboard_*` | 2 | `context.mbt` | M1 | — |
| `BK_file_dialog*` | 2 | `filebrowser.mbt` | M4 | — |
| `BK_focus*` | 2 | `context.mbt` | M1 | — |
| `BK_open_menu/pie` | 2 | `menu.mbt` | M4 | — |
| `BK_strs_*` | 2 | `node.mbt` | M1 | — |
| `BK_text_shadow` / `BK_text_width` | 2 | `theme.mbt` / `text.mbt` | M1/M3 | — |
| `BK_undo` / `BK_undo_depth` | 2 | `context.mbt` | M1 | — |
| `BK_version*` | 2 | `version.mbt` | M1 | — |
| Remaining single functions | 1 each | By prefix: `BK_press/release/motion/cancel/wheel/button/touch/magnify/rotate/hover/configure/render/needs_render/animating/close_popups/cursor/bind/modal_active/tooltip_visible/hit_at/redo/ime_*` → `context`; `BK_frame_grid_weight/link_fields/node_clear_marks` → `node`; `BK_draw_widget` → `misc`; `BK_menubutton_set_items` → `menu`; `BK_gridview_set_colors/histogram_set` → `specialised`; `BK_eval_number` → `theme` (or misc); `BK_notify` → `shell`; cross-checked against per-symbol table in `docs/kit-coverage.md` | Respective milestones | No unclassified leftovers |

| `BUI_anim.h` group | Count | `@kit` module | Milestone |
|---|---:|---|---|
| `BK_motion_*` | 27 | `anim.mbt` | M6 |
| `BK_anim_*` | 17 | `anim.mbt` | M6 |
| `BK_ease_*` | 6 | `anim.mbt` | M6 |
| `BK_spring_*` | 5 | `anim.mbt` | M6 |
| `BK_timeline_*` | 5 | `anim.mbt` | M6 |
| `BK_stagger` / `BK_inertia_default` / `BK_tween` | 1/1/1 | `anim.mbt` | M6 |

| `GPU_raster.h` group | Count | `@kit` module | Milestone |
|---|---:|---|---|
| `BUI_raster_*` | 48 | `raster.mbt` (drawing/pixels/clip/frame) + `gpu.mbt` (`gpu_attach/poll/pending/release/api/is_gpu/present_native/sink`, etc.) | M3/M5 |
| `BUI_text_*` | 10 | `text.mbt` | M3 |
| `BUI_gpu_*` | 8 | `gpu.mbt` | M5 |
| `BUI_texture_*` | 4 | `gpu.mbt` (`Texture`) | M5 |
| `BUI_effect_*` | 3 | `effect.mbt` | M5 |
| `BUI_target_create` / `BUI_pixmap_read` / `BUI_image_forget` | 1/1/1 | `gpu.mbt` / `raster.mbt` / `image.mbt` | M5/M3/M4 |

## Appendix B: C Symbols Not in the Main `@kit` API (Directly Available in `@bui`)

| Symbol | Count | Reason |
|---|---:|---|
| `api/bui_c_api.h`: `bui_get_version`, `bui_version_string`, `bui_set_render_sink`, `bui_get_render_sink`, `bui_set_viewport` | 5 | First two duplicate `@kit.version` semantics; last three are render sinks (another layer, kit widgets do not use them), bound only in `@bui` and passing K3 |
| `BK_node_set_ref/ref/set_borrowed_ref/borrowed_ref`, `BK_tree_item_set_ref/ref`, `BK_set_ref_hooks` | 7 | Raw host object `void*` pointer hooks (for C binders); `@kit` uses closure + integer token model |
| `BK_android_activity/assets/attach/detach` | 4 | Android embedding only, not needed for desktop/tests |
| `BK_window_handle` | 1 | Returns native HWND/X11 Window/NSWindow pointer; available in `@bui` |

> All remaining `BUI_kit.h`/`BUI_anim.h`/`GPU_raster.h` functions have public entry points in `@kit`; `check_kit_coverage.py` guarantees "every C symbol = wrapped or in the table above (with reason)".

## Appendix C: M6 Semantics Table Template (`BUI_anim.h`, fill per function before writing code)

| C symbol | Parameters/return value (time unit) | Object/callback/ownership | `@kit` entry | Numeric test |
|---|---|---|---|---|
| `BK_ease_eval` | `(e, t)` → float | Value type | `Ease::eval(t)` | t=0/1/0.5 reference values |
| `BK_spring_eval` | `(s, t)` → float | Value type | `Spring::eval(t)` | Convergence/endpoints |
| `BK_tween` | Returns `BKMotion*` | owned, `retain/release` | `Tween::new(...)` | Virtual clock progress |
| `BK_timeline` / `BK_timeline_add/call/label` | — | Object + callbacks | `Timeline` | Label times/callback counts |
| `BK_anim_tick` | `now` (ms) | Global clock | `@kit.anim_tick(now)` | Monotonicity/resumption |
| … (remaining 57 rows filled item by item during implementation) | | | | |

---

_This file is the implementation basis for Phase 1 `@kit`; in case of any discrepancy with `PLAN.md`, this file prevails and `PLAN.md` is updated accordingly._

---

## Implementation Status (2026-12-20, M0–M7 main body completed)

- **M0–M2**: `scripts/sync_upstream.py`, `scripts/build_kit.py` (`bui_kit`/`bui_api`/`bui_gpu`/`bui_core`), `scripts/gen_bindings.py` (403 auto + 45 handwritten, `@bui` 448/448 passes `scripts/check_coverage.py`), `scripts/gen_link_config.py`; version/theme/node/context/host/event/window modules and tests.
- **M3–M4**: raster/text/custom/canvas/menu/tree/textarea/filebrowser/specialised/image/video/sound; `event_test.mbt` covers 26 `BK_EV_*` kinds; `ownership_test.mbt` covers subtree freeing and `TreeItem` reference counting (`BK_set_ref_hooks` control recording, preventing double-free by finalizers).
- **M5–M6**: screen/shell/a11y/gpu/effect/anim (all 63 `BUI_anim.h` functions have `@kit` entry points, `BK_tween`/`BK_timeline_call`/`BK_anim_set_clock`/`BK_anim_set_wake` have handwritten callback bridges; `MotionVars.events` supports event masks).
- **M7 (main body)**: all 6 examples (kit_hello/kit_headless/kit_canvas/kit_custom/kit_gallery/kit_screen) build and run; `oracle/kit_hello.c` and MoonBit `kit_hello` headless PPM output are byte-identical (`scripts/check_oracle.py`, 115215 bytes); `src/kit/README.mbt.md` (`mbt check` doctest passes); `scripts/check_kit_coverage.py --write` generates `docs/kit-coverage.md` (wrapped=435 excluded=13 missing=0); `scripts/check_no_rust.py` passes.
- **Tests**: `moon test --target native` 103/103 (root 13 + kit 90, including README doctest).
- **Build profile**: full profile (`BUI_A11Y=OFF`, `BUI_SHELL=ON`, `BUI_VIDEO=ON`, `BUI_ANIM=ON`); `a11y_*` tested per no-adapter semantics; GPU effect tested per software raster fallback semantics; window running and native file dialogs left to manual checklist on a machine with a display.
- **Follow-up (Phase 2 / optional)**: window-mode run checklist, ASan/soak/fuzz, more oracles such as `kit_gallery`, `rabbita_bui` high-level packages.
