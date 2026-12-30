# `@ext` Reference (`justjavac/bui/ext`)

`@ext` provides desktop extension capabilities on top of `@kit`: Canvas display lists and immediate-mode drawing, GPU effects/render targets,
Screen/Areas, Shell/clipboard/file dialogs, and native control islands (real kit controls overlaid on self-drawn pages at their layout rectangles).

```moonbit
import {
  "justjavac/bui/ext" @ext,
}
```

## Canvas and Painter

- `Canvas::new(width?, height?) -> Canvas`: wraps a kit `canvas` node; `node()` gets the `@kit.Node`, and `free()` releases it.
  Builders: `rect / round_rect / oval / line / polygon / arc / text / image_pixels / image_buf /
  image_source / effect / pass / shadow / add_item / set_item / put_item / delete / truncate / raise_item / count`.
  `pass` forwards `fill`/`floats` to `@kit.CanvasItem::pass`: on GPU full-canvas redraws, `effect == 0` clears `target` via `BUI_raster_target_clear` from `effect_floats[0..4]`
  (filled from `fill` as `[r, g, b, a]` when `fill` is passed without `floats`; explicit `floats` wins; raw unclamped, unpremultiplied floats; bare call with neither is a no-op).
- `Painter::new(raster : @kit.Raster)`: immediate-mode drawing helper (for custom draw callbacks and island backgrounds):
  `fill_rect / round_rect / frame_rect / circle / line / polygon / gradient / text / image /
  clip / clip_none / clear / raster`.

## Effects and Render Targets

- `ShaderEffect::new(name, source, inputs?, floats?) -> Result[ShaderEffect, String]`;
  `id/error/draw/draw_to/free`. `draw` returns `false` on the software rasterizer, so the caller should draw a fallback.
- `Fx`: `solid_source(r, g, b, a)` emits premultiplied `vec4(r*a, g*a, b*a, a)` (matching `BUI_raster_effect` premultiplied source-over `ONE`/`INV_SRC_ALPHA` blending;
  `draw_to` stores shader RGBA verbatim, so use custom source for raw data targets) and `gradient_source(r1, g1, b1, r2, g2, b2)` interpolates color1 (top) to color2 (bottom) over
  `box_size.y` with alpha `1.0` and no `U` uniforms needed; also `compile`, `draw_with_fallback`, `render` (compiles with `inputs`/`floats` counts inferred from the
  passed arrays capped at 8/256, draws with fallback, and frees the temporary effect in a single step).
- `RenderTarget` / `GpuTarget`: `new(w, h, format?)`, `id`, `as_texture`, `clear(raster, color)`, `free`.

## Screen / Shell / Clipboard / Dialogs

- `pub using @kit {type ScreenAxis, type Dock, type AreaEvent, type AreaInfo}`;
  `Screen::new/node/layout/set_layout/split/free`; free functions `area_split / area_join / area_dock /
  area_swap / area_close / area_info / new_area_node / screen_layout / set_screen_layout`.
- `Shell`: `features / set_callbacks / notify / set_app_id / add_recent / recent_searches_* / tray / set_progress`.
- `clipboard_get(ctx) / clipboard_set(ctx, text)`; `file_dialog / open_file / save_file / choose_directory`
  (blocking; require a display environment).

## Native Control Islands

- `NativeControl` (`ControlKind::{Text,Search,Number,Textarea,Slider,Checkbox,Radio,Toggle,Dropdown,Button}`):
  constructors `input / search / number / textarea / slider / checkbox(text=?) / radio(text=?) / toggle(text=?) / dropdown(items, selected?) / button(text)`;
  properties `set_text/text/set_value/value/set_num/get_num/set_placeholder/set_checked/checked/set_items/items/
  set_selected/selected/place/set_visible/set_enabled/node/kind/free`; textarea editing:
  `insert_text/delete_text/caret/set_caret/selection/set_selection/set_spans/see`.
  `text`/`set_text` and `checkbox`/`radio`/`toggle` `text=` use `"label"` (the visible caption `n->label` drawn and measured in classic and `html=1` looks) for
  `checkbox`/`radio`/`toggle`, `"text"` for `button`, and `"value"` string for `input`/`search`/`textarea` (text content) as well as `number`/`slider`/`dropdown`.
  `set_text` is a silent `set_str` (no `Change` event or undo record, returns `true` on live node and `false` after `free()`). For `number`/`slider` values use
  `value()`/`set_value(v)` (notifying) or `set_num("value", v)` (silent), and `node().get_str("display")` for formatted numeric text — their `set_text` writes only
  the auxiliary `"value"` string buffer `n->text` (plus `edit_follow_text` on an open inline edit) and does not change `value()`. For `dropdown` use
  `selected()`/`set_selected()` and `items()`/`set_items()`. `IslandHost::text(id)`/`set_text(id, s)` forward to the hosted control's `text`/`set_text`, so hosted
  checkbox/radio/toggle captions work the same way.
- `IslandHost::new(width?, height?, draw?)`: owns a kit `Frame` + a full-screen self-drawn `Custom` background node + a set of
  `NativeControl`s positioned with `Place`, sharing a single kit `Context` (rendering/hit-testing/focus/keyboard/wheel/undo/clipboard/IME).
  Methods: `add_control(id, ctrl, x,y,w,h) / remove_control / place / has_control / control_count /
  set_text / text / set_value / value / focus(Some(id)|None) / focused / focus_token / needs_render /
  render / render_to / render_transparent / render_transparent_raster / pixels / has_popup / popup_rects /
  press / release / motion / key / key_release / wheel / undo / redo / clipboard_get / clipboard_set /
  hit_kind / set_event_callback / root / background_node / free`. The internal raster carries alpha
  (premultiplied `0xAARRGGBB`); `render_transparent` clears and renders transparently for pixel-level
  compositing by higher layers, while `render_transparent_raster()` returns the host's **borrowed** raster
  (never free it; pixels are overwritten by the next render and lifetime ends with `IslandHost::free`).
  `focus_token()` is an O(1) kit-focus node token (`0` when none; unlike `focused()` it also detects focus on
  inner child nodes); `needs_render()` reports kit dirty regions or running animations (`needs_render || animating`)
  so host loops never reuse stale captured overlays mid-animation.

Example (headless rendering):

```moonbit
let host = @ext.IslandHost::new(width=200, height=120, draw=fn(p) {
  p.fill_rect(0.0, 0.0, 200.0, 120.0, @ext.Rgba::rgb(0.1, 0.1, 0.15))
})
let input = @ext.NativeControl::input()
let _ = input.set_text("Ada")
let _ = host.add_control("name", input, 20.0, 40.0, 120.0, 24.0)
let px = host.render()
host.free()
```

> Note: the `@ui` runtime already maps HTML `<input>` (text/search/number/password/checkbox/radio/range), `<textarea>`, and `<select>` automatically to `IslandHost`: before drawing each frame, `Session` synchronizes the native controls (position/size/value/placeholder/color/visibility/clipping/removal), composites the native pixels clipped to the control bounds during the element paint phase (so they inherit ancestor `transform`/`filter`/`clip-path`/clipping/border-radius and the element's `opacity`; the select popup is drawn as a top-level layer in screen space), and converts editing and selection events into `input`/`change`; `read_only` can still be focused and allows navigation/selection/copying, but filters out editing keys. See `rabbita/src/input_island.mbt` for the implementation and `docs/rabbita-parity.md` for the semantic comparison.
