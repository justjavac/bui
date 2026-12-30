# External Alignment With Upstream BUI Demos

This document records how this repository's ports compare with the original Rust BUI
(`blenderui`) demos rendered by upstream itself, measured on a real upstream build, and
separates **functional/behavioural alignment** from **cross-engine pixel similarity**.

## 1. Two kinds of alignment (do not conflate them)

- **Functional / feature alignment**: all **27 upstream Rust demos** under `dev/src/demos/` are
  ported to typed `Style` + Rabbita-style `@ui` Elmish apps. Selector rules, keyframes, app
  state machines, pure logic (e.g. `bui_sheet` formulas, `bui_writer` document/undo/find,
  `morning` fold geometry) and interaction traces follow upstream. Per-demo CSS mappings,
  white-box tests and D5 coverage are listed in [demos-parity.md](demos-parity.md).
- **Pixel-exact rendering equality**: **not** claimed against upstream. The repository's
  `goldens/` are **self-approved** P0 baselines (captured from this repository's own renderer
  and checked for cross-process reproducibility). P0 in `golden.py compare --strict` means
  **0 pixel difference vs our own baselines**, never 0 difference vs upstream Rust frames.
- **`@kit` and C oracles are a different case**: `@kit` is a thin MoonBit binding over the
  **same BUI C kit v0.6.0** (`upstream.lock`) that upstream links. Our six `kit_*` headless
  examples are byte-identical (PPM bytes and normalized stdout) to this repository's
  handwritten C reference programs in `oracle/` (`check_oracle.py` 6/6). Note that
  upstream's own `examples/kit_hello.c` opens a native window on Windows and only falls back
  to PPM output when no window system exists; this repository's `kit_hello` is a dedicated
  deterministic headless PPM program paired with `oracle/kit_hello.c`.

## 2. How upstream reference frames were produced (outside this repository)

- Source: upstream `https://github.com/ppmpreetham/BUI` at commit
  `67f0d7ac4efb2657244091be0c267116e8f75b05` — the **exact commit pinned in `upstream.lock`**.
  It was cloned, built and run in a system temporary directory outside the checkout
  (Rust 1.99.1, release profile, default `blenderui` features, Ninja C kit). **No `.rs` or
  `Cargo.*` file, upstream binary or external reference PNG was added to this repository;**
  `scripts/check_no_rust.py` and `sync_upstream.py --check` still pass unchanged.
- Upstream runtime mode: `Application::headless()` software rasterizer (no native window).
  Upstream's `--storyboard` driver was run with each demo's `--storyboard` CLI.

### 2.1 Why only timestamped storyboard frames are compared

- **GPU `--frames` stills were unavailable**: upstream's GPU still mode returned non-zero
  exit status (`rc=101`, 0 frames) because no headless GPU render target could be created in
  this environment. GLSL shader output is therefore **not** pixel-compared here.
- **Upstream `--screenshot` is taken at `t=0` and is inconsistent across demos**: in
  12/27 upstream `screenshot.png` images
  one colour covers >=95% of pixels (18/27 cover >=85%). For example
  upstream `aero` `--screenshot` is 100.0% flat sky fallback colour with **zero UI
  widgets drawn yet**, whereas `amp` `--screenshot` renders a full scene. Most entrance
  `@keyframes` start at `opacity: 0` or are not laid out when upstream `--screenshot` draws
  immediately after window creation. Using it as the main metric would reward blank frames.
- **Same filename is not always the same moment**: `morning` names frames by sequence
  index (`fold-0001.png` ... `fold-0131.png` upstream, 35 frames in our port with different
  `tick` step sizes). Sequence-named frames are excluded.
- **Timestamped pairing rule**: a frame is compared only when both sides have the exact same
  filename matching `-<digits>ms.png` and identical pixel dimensions.
  - Upstream emits storyboards for 22 of the 27 demos; `editor`, `gambit`, `glass`,
    `pipeline` and `shaders` do not have an upstream storyboard.
  - `morning` has upstream storyboards but no `-<digits>ms` timestamps, leaving **21 demos**
    and **578 baseline timestamped frames** in our pre-change baseline
    (baseline `mean_over8 = 14.6208%`, `MAD = 8.2841` on 0..255).
- **Metric definitions**: `over8%` is the percentage of pixels whose largest per-channel RGB
  absolute difference exceeds `8/255` (the same tolerance threshold `golden.py` uses for P1);
  `MAD` is the mean absolute RGB channel difference (`0..255`).
- **Scope note**: AddressSanitizer was not re-run locally in this round; CI's Windows ASan job runs
  on the pushed commit (together with Ubuntu and Windows strict-golden jobs).
- **Hardware/environment caveat**: upstream Rust demo binaries in this experiment were built
  with upstream's default portable embedded Inter + FreeType text configuration; text
  advance, line height and glyph positions also differ because upstream `blenderui` and
  MoonBit `@ui` have different text layout/wrapping implementations. Numbers are
  informational and are **not** part of CI gates.

## 3. Framework and port bugs found and fixed during this comparison

Rendering side-by-side frames and locating largest-diff regions exposed several genuine bugs
that unit tests and self-goldens had locked in rather than caught:

1. **CSS `inset` box-shadows (`@ui` `rabbita/src/runtime.mbt`)**
   - *Before*: painted **before** the element background (so opaque backgrounds hid them or
     gradients muddied them), ignored `sh.x`/`sh.y` offsets entirely, and drew a uniform
     inner stroke of width `blur/2` with full shadow alpha on all four sides.
   - *After*: painted **above the background and below borders/content**, clipped to the
     padding box (with rounded-corner mask when `padding-box` radius > 0), iterating inset
     shadows in reverse order using upstream `paint_box`'s exact ring parameters:
     `steps = clamp(ceil(blur/2), 1, 8)`,
     `shrink = spread + blur * ((k+1)/(steps+1) - 0.5)`,
     `alpha = color.a / steps * (blur > 0 ? 1 : steps)`. Each ring is drawn by C
     `BUI_raster_widget_base` via `@kit.Raster::widget_base` — the exact C primitive
     upstream's `p.quad(..., border_width=ring)` emits as `BK_ITEM_ROUNDRECT`. The
     composited layer is cached per geometry/shadow key (64-entry / 32 MB bound) and blitted
     with `alpha=opacity` so opacity animations reuse it. Cached entries store offsets
     relative to the element origin so a cache hit blits at each element's own position
     (an initial absolute-coordinate cache version misplaced repeated layers and was
     caught in visual review and fixed with a regression test). An early uncached MoonBit
     per-pixel blur prototype was discarded (~64s on `y2k`); the cached C-ring version
     renders `y2k` storyboard in normal debug speed (~16s single-process).
2. **CSS transitions (`rabbita/src/anim_runtime.mbt` and `rabbita/src/app.mbt`)**
   - *Bug A (`t=0` and delay regression)*: at `elapsed <= 0` (`0ms` frames after an input and
     positive `delay_ms` intervals) `transition_at` returned the entire previous
     `ComputedStyle` (`at.from`), reverting **non-transitioned** properties to stale values.
     Now `transition_project` always projects onto the accumulator and
     `transition_only_property` writes only the transitioned field(s), so non-transitioned
     properties hold their target values even at `t=0` and during `delay_ms`.
   - *Bug B (only the first declaration ran)*: `first_transition_spec` selected only the
     first matching `Transition` declaration. For `transition: background-color 200ms,
     box-shadow 400ms` only the background animated and shadow jumped immediately. Now every
     matching declaration starts an independent `ActiveTransition` with its own duration,
     delay and easing; running ones compose in declaration order; newly started ones
     supersede overlapping ones on the same field while unrelated in-flight transitions
     keep running; and re-triggering mid-transition starts `from` at the current interpolated
     value. Unrelated running transitions keep running, while a running transition on a
     property whose base target just changed (without a matching new declaration) is
     cancelled per CSS so stale values do not bleed onto reused view paths. Also fixed
     `transition_property_changed` to split comma-separated property lists (the doc
     promised comma lists, but matching only handled single names).
3. **`clock` theme cross-fade and storyboard timing (`dev/src/demos/clock/main.mbt`)**
   - Upstream switches `.app` CSS `linear-gradient` background **discretely** on theme class
     change (only `background-color`/`color` are listed in `.app` transition-property, and
     gradients are not interpolated by upstream). Our port had interpolated background
     gradient stops with `theme_mix`, so the whole window lagged in a grey intermediate tone
     (`over8` of ~99% on theme frames). Background gradient stops (including the `60%` light
     vs `55%` dark middle stop) now switch discretely on `m.dark`.
   - Surfaces now use the runtime's real CSS transitions with upstream's CSS parameters
     (`.neu`: `background-color`/`box-shadow` 500ms and `transform` 160ms with
     `cubic-bezier(0.2, 0, 0, 1)`; `.pit`: 500ms `ease`; toggles: 300ms; `.big` color: 500ms),
     while `theme_mix` (`approach(..., 9.0, dt)`) drives only canvas-painted `Pal` parts,
     matching upstream `Clock.theme` + `Pal::at` (palette constants verified identical).
   - `clock` storyboard now matches upstream's exact action sequence and timings (restored
     `03-lap` steps `[0, 120, 400, 2000]` — the previous `[0, 400]` dropped 1600ms of running
     stopwatch time and showed `00:04.40` instead of `00:06.00` at `05-timer-tab`; `04-lap2`
     `[0, 400]`; 60 `minus0` clicks instead of 45; `10-ring` last frame `61400` instead of
     `64000`; `11-alarms` `[0, 400]` instead of `[0, 900]`). Frame-name overlap with
     upstream went from partial to **41/41 identical names**.
4. **`bui_writer` storyboard action trace (`dev/src/demos/bui_writer/story.mbt`)**
   - Removed an extra ruler right-margin drag in `08-layout` that upstream never performs in
     `storyboard` (it permanently changed page margins for the rest of our trace) and
     restored upstream's full step arrays (`00-open` `[0,200,600]`, `05-undo` `[0,200]`,
     `06-drag-select` `[0,200]`, `09b`/`12b` `[0,100,400]`, `11-next`/`13-comments`/`16-jump`
     `[0,300]`, `15-zoom` `[0,300,800]`). Frame names now match **44/44** of upstream.

Four regression tests added in `rabbita/src` cover the framework fixes (inset z-order/offset/
padding-box clipping; inset cache-hit position on sibling elements; non-transitioned
properties at `t=0` and during delay; independent durations for multiple properties and
comma-separated property specs).

## 4. Measured external similarity results

### 4.1 Overall paired comparison

- Fixed common frame set: **578 timestamped frames across 21 demos** present
  both before the change and after it (and before golden refresh):
  - `mean over8%`: **14.6208% -> 13.2658%**
    (absolute -1.3550 percentage points,
    relative reduction 9.3%)
  - `mean MAD`: **8.2841 -> 7.6337**
    (relative reduction 7.9%)
- Full upstream timestamped baseline on all 578 pre-change frames was `over8 =
  14.6208%`, `MAD = 8.2841`. `clock` and `bui_writer` now emit
  **all** of upstream's timestamped frames (`clock` 41, `bui_writer` 44), adding extra matched
  frames beyond the common set.

### 4.2 Per-demo paired before/after table

Columns `before` and `after (paired)` compare the **exact same frame filenames** against
upstream reference PNGs. `after (all ts)` also includes newly added matching frames. The last
column counts storyboard frames byte/pixel-identical to the **pre-refresh self-goldens**
(how many frames an intended change touched before goldens were reviewed and updated).

| Demo | Paired n | `over8%` before | `over8%` after (paired) | MAD before | MAD after (paired) | All-ts n / after `over8%` | Unchanged storyboard frames vs old goldens |
|---|---:|---:|---:|---:|---:|---:|---:|
| `aero` | 15 | 94.847 | **94.805** | 41.039 | 40.915 | 15 / 94.805 | 1/15 |
| `amp` | 35 | 12.035 | **11.996** | 5.102 | 5.036 | 35 / 11.996 | 22/35 |
| `ascii` | 10 | 5.347 | **5.347** | 8.768 | 8.768 | 10 / 5.347 | 12/13 |
| `bui_calendar` | 20 | 15.904 | **15.905** | 8.572 | 8.572 | 20 / 15.905 | 0/20 |
| `bui_chat` | 35 | 21.331 | **21.633** | 10.483 | 10.553 | 35 / 21.633 | 0/35 |
| `bui_files` | 35 | 12.159 | **12.155** | 5.583 | 5.581 | 35 / 12.155 | 31/35 |
| `bui_mail` | 34 | 15.338 | **15.533** | 7.963 | 8.090 | 34 / 15.533 | 25/34 |
| `bui_notes` | 21 | 14.734 | **14.755** | 8.263 | 8.270 | 21 / 14.755 | 0/21 |
| `bui_sheet` | 20 | 23.325 | **23.325** | 8.951 | 8.951 | 20 / 23.325 | 20/20 |
| `bui_timer` | 34 | 15.461 | **15.437** | 6.329 | 6.315 | 34 / 15.437 | 32/34 |
| `bui_writer` | 34 | 25.175 | **24.883** | 26.595 | 26.229 | 44 / 24.262 | 9/44 |
| `clock` | 36 | 21.270 | **2.595** | 12.125 | 2.515 | 41 / 2.576 | 1/41 |
| `dream` | 35 | 5.425 | **5.425** | 1.904 | 1.904 | 35 / 5.425 | 32/35 |
| `failed` | 18 | 11.024 | **10.892** | 7.518 | 7.343 | 18 / 10.892 | 2/21 |
| `headphones` | 27 | 1.845 | **1.789** | 1.159 | 1.133 | 27 / 1.789 | 1/27 |
| `hud` | 34 | 6.927 | **6.935** | 5.692 | 5.692 | 34 / 6.935 | 29/34 |
| `intro` | 31 | 3.905 | **2.325** | 1.429 | 1.121 | 31 / 2.325 | 15/31 |
| `phantom` | 20 | 8.518 | **8.518** | 7.319 | 7.319 | 20 / 8.518 | 20/20 |
| `tasks` | 31 | 6.222 | **6.239** | 4.495 | 4.675 | 31 / 6.239 | 28/34 |
| `velvet` | 23 | 6.908 | **6.908** | 5.032 | 5.032 | 23 / 6.908 | 23/23 |
| `y2k` | 30 | 10.055 | **7.935** | 4.033 | 3.632 | 30 / 7.935 | 1/32 |

Closest demos to upstream on their full timestamped sets after this round: `headphones` (1.79%), `intro` (2.32%), `clock` (2.58%), `ascii` (5.35%), `dream` (5.42%), `tasks` (6.24%).

### 4.3 Reviewed self-golden updates in this round

Only entries whose rendered pixels changed and whose change is explained by the fixes above
were re-captured; `manifest.json` entry order was restored to the original `(demo, mode)`
order afterwards, and `golden.py self-test` plus a separate-process
`golden.py compare --strict` passed **58/58 P0**.

| Re-captured demo | Mode | Reason |
|---|---|---|
| `glass` | `screenshot` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; external glass screenshot over8 4.11% -> 3.35%, MAD 2.57 -> 2.15 (and storyboard reviewed). |
| `glass` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; external glass screenshot over8 4.11% -> 3.35%, MAD 2.57 -> 2.15 (and storyboard reviewed). |
| `failed` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 11.02% -> 10.89%, MAD 7.52 -> 7.34. |
| `ascii` | `storyboard` | CSS transition fixes (t=0 non-transitioned fields, multi-declaration composition, comma-separated matching and per-property cancellation); storyboard paired over8 5.35% -> 5.35%; self-P0 storyboard frames unchanged vs old goldens: 12/13. |
| `intro` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 3.91% -> 2.32%, MAD 1.43 -> 1.12. |
| `aero` | `screenshot` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 94.85% -> 94.81%, MAD 41.04 -> 40.91. |
| `y2k` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 10.06% -> 7.93%, MAD 4.03 -> 3.63. |
| `bui_timer` | `storyboard` | CSS transition fixes (t=0 non-transitioned fields, multi-declaration composition, comma-separated matching and per-property cancellation); storyboard paired over8 15.46% -> 15.44%; self-P0 storyboard frames unchanged vs old goldens: 32/34. |
| `bui_chat` | `screenshot` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 21.33% -> 21.63%, MAD 10.48 -> 10.55. |
| `bui_chat` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 21.33% -> 21.63%, MAD 10.48 -> 10.55. |
| `bui_calendar` | `screenshot` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 15.90% -> 15.91%, MAD 8.57 -> 8.57. |
| `bui_calendar` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 15.90% -> 15.91%, MAD 8.57 -> 8.57. |
| `bui_files` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 12.16% -> 12.15%, MAD 5.58 -> 5.58. |
| `bui_mail` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 15.34% -> 15.53%, MAD 7.96 -> 8.09. |
| `bui_notes` | `screenshot` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 14.73% -> 14.75%, MAD 8.26 -> 8.27. |
| `bui_notes` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 14.73% -> 14.75%, MAD 8.26 -> 8.27. |
| `bui_writer` | `storyboard` | Storyboard aligned to upstream's exact 44-frame script (removed non-upstream ruler margin drag in 08-layout); 44/44 frame names match upstream; paired external over8 25.17% -> 24.88% and MAD 26.59 -> 26.23. |
| `clock` | `storyboard` | Storyboard aligned to upstream's exact 41-frame script (restored missing lap ticks, 60 minus clicks and exact play arrays) plus discrete CSS gradient switch and real CSS surface transitions; paired external over8 21.27% -> 2.60% and MAD 12.12 -> 2.51. |
| `headphones` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 1.85% -> 1.79%, MAD 1.16 -> 1.13. |
| `dream` | `storyboard` | CSS transition fixes (t=0 non-transitioned fields, multi-declaration composition, comma-separated matching and per-property cancellation); storyboard paired over8 5.42% -> 5.42%; self-P0 storyboard frames unchanged vs old goldens: 32/35. |
| `tasks` | `storyboard` | CSS transition fixes (t=0 non-transitioned fields, multi-declaration composition, comma-separated matching and per-property cancellation); storyboard paired over8 6.22% -> 6.24%; self-P0 storyboard frames unchanged vs old goldens: 28/34. |
| `hud` | `storyboard` | CSS transition fixes (t=0 non-transitioned fields, multi-declaration composition, comma-separated matching and per-property cancellation); storyboard paired over8 6.93% -> 6.94%; self-P0 storyboard frames unchanged vs old goldens: 29/34. |
| `aero` | `storyboard` | CSS inset box-shadow fix (painted above background inside padding box with upstream multi-ring model and per-element cached blit) plus CSS transition fixes; storyboard paired over8 94.85% -> 94.81%, MAD 41.04 -> 40.91. |
| `amp` | `storyboard` | CSS transition fixes (t=0 non-transitioned fields, multi-declaration composition, comma-separated matching and per-property cancellation); storyboard paired over8 12.04% -> 12.00%; self-P0 storyboard frames unchanged vs old goldens: 22/35. |

Manifest entry count stays **58**; the PNG total is **719** (690 storyboard
frames + 29 screenshots, changed from 706 only because `clock` and
`bui_writer` storyboards now emit upstream's full 41 and 44 frame sets; image sizes are
unchanged and per-entry counts are in `docs/demos-parity.md` §2).

## 5. Why 0 frames are pixel-exact to upstream, and what still differs

Even after these fixes, cross-engine `over8%` is not 0 and P0 against upstream is not
expected. The remaining differences are structural and quantified here honestly:

1. **Text layout and font stack**: upstream `blenderui` lays out text in Rust with its own
   advance/line-break rules (and upstream's build used embedded Inter + FreeType); MoonBit
   `@ui` uses its own UAX#14 wrapping and `@kit.text_measure` metrics. Small advance and
   baseline shifts wrap different lines and change many text pixels (`over8` counts every
   glyph edge shift > 8/255). This accounts for most of the residual `over8` in apps that
   otherwise look side-by-side equivalent.
2. **Deliberate software-fallback art in `aero`**: upstream's GPU `Fx` sky and album-cover
   shaders fall back in software to flat colours (`[74, 150, 230]` and `[90, 150, 220]`). Our
   port intentionally replaced those flat software fallbacks with a CPU sky/sun/meadow and
   rendered cover art (`dev/src/demos/aero/art.mbt`, pinned by `aero_wbtest` assertions). This
   is why `aero`'s `over8` stays high even though its window layout closely matches; the
   custom fallback is kept deliberately.
3. **Small unimplemented CSS features**: `border-style: dashed` degrades to solid only on
   `bui_calendar` `.newbox` and `bui_sheet` `.fillbox` (`1px` border outlines, <0.02% of frame
   pixels; not implemented this round because adding border-style fields would churn public
   `Style`/`Border` APIs and style-coverage baselines for negligible metric gain);
   `text-shadow` has no dedicated field; `tabular-nums` and full inline formatting context
   are not modeled. Native form controls (`<input>`, `<select>`, sliders) also draw kit
   widgets rather than upstream's exact widget state pixels in every state.
4. **Upstream `t=0` / mid-transition timing artefacts**: upstream's `00-open-0000ms` or
   `09b-find-open-0000ms` frames sometimes show pre-entrance or pre-region-slide states (for
   `bui_writer`, upstream's `Region` sidebar is still hidden at `0ms` and appears by `100ms`,
   whereas our sidebar mounts immediately at `0ms`). With correct multi-property CSS
   transitions, single `0ms` frames such as `bui_chat` `11-voice-0000ms` and `bui_mail`
   `17-maximized-0000ms` capture our regions mid-layout-transition while upstream is still
   at its pre-transition layout; those two single frames account for nearly all of those
   demos' small mean `over8` increases (other frames move by <=0.15pp, and e.g. `bui_chat`
   `15-after-settings-0000ms` improves by ~9pp). Matching a 0ms transition-start quirk
   pixel-for-pixel was deliberately not forced into demo code.
5. **GPU shaders and real window presentation**: GLSL `Fx` shader frames could not be
   measured against upstream headlessly (`--frames` unavailable). Software raster output
   and window-mode interaction are tested locally and in CI as described in
   [testing.md](testing.md).
