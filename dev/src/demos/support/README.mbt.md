# The `@demos` support package

`justjavac/bui-dev/demos/support` (imported as `@demos` in demos) provides the shared app entry point, headless storyboard and input driver, kit-canvas display-list painter, shader wrapper and small value helpers.

## Entry point: `run_app` and CLI modes

`run_app(app, title=..., width=..., height=..., theme=..., story=..., frames=...)` forwards `@env.args()` to `run_app_with_args(app, args, ...)` (pass explicit `args` to test the CLI path). Default size is `640x480` unless `width`/`height` or `--size WxH` is given (`parse_size`/`size_arg` parse positive `WxH`). Precedence is `--frames` > `--storyboard` > `--screenshot` > window:

- `--screenshot FILE` (for example `./my_demo --screenshot out/home.png --size 960x640`): renders one headless frame and writes an opaque RGB PNG to `FILE`, creating parent directories.
- `--storyboard DIR` (for example `./my_demo --storyboard out/story`): mounts a headless `@ui.Session`, calls `story(s)` (or saves `DIR/00-initial.png` by default), then frees the session.
- `--frames DIR`: creates `DIR` and calls `frames(dir)` (for example `fx_stills` PNG output); no-op when `frames` is omitted. With none of these flags, `app.run(...)` opens the native window.

## `Story` and virtual time

`Story` drives a mounted session on the runtime virtual clock (`now()` seconds; `tick(ms)` advances and repaints; `advance(session, ms)` ticks any session). `shot(name)` saves `dir/<name>.png` after flushing, and `play(name, steps)` saves `<name>-XXXXms.png` at ascending millisecond offsets from the current time.

Input goes through the real session path: `click`/`click_at`/`click_by_text`, `dblclick`, `context_click*`, `hover*`, `press`/`release`/`drag`/`drag_id`, `key`/`ctrl`/`type_text`/`type_into`, `wheel`/`scroll_to` and `focus`. Inspect with `bounds`/`bounds_by_text`/`centre`/`centre_by_text`, `texts`/`has_text`/`markup`, `hovered`, `focused` and `shots()`.

## Painting, shaders and small helpers

- `kit_canvas(id, paint, ...)` returns a `<canvas>` view whose callback `paint(box : RectF, p : Painter)` records `@kit.CanvasItem` items, rendered through a cached kit surface per `id`. `Painter` methods include `fill`, `quad`, `oval`, `line`, `polygon`, `arc`, `text`, `image*`, `effect`/`effect_to`/`clear_target`, `with_clip`, `set_opacity`, `count`/`clear`. `Pen::new(box, p, units)` draws in a scaled `units`-wide design space.
- `Fx` wraps an `@ext.ShaderEffect` with a fallback `@style.Color` for software rasters: `Fx::new(name, glsl, floats, fallback_rgb)` or `Fx::sampling(name, glsl, inputs, floats, fallback_rgb)` for texture-sampling shaders (the shader defines `vec4 effect(vec2 p)` using `U[0..]`, `box_size` and `input_color`). Draw with `fx.canvas(id, floats_fn)` (view), `fx.draw` + `draw_fx_or_fallback`, or `fx_stills` for `--frames`; also `id`, `effect`, `fallback`, `error`, `floats`, `inputs`, `free`.
- Colour: `rgb`, `rgba`, `transparent`, `with_alpha`, `fade`, `mix_rgba`, `style_rgb`, `style_rgba`, `hex_str`, `parse_hex`, `dark`, `light`. Numbers: `parse_double`, `round_int`, `fmt_fixed`, `fmt_trim`, `pad_left`, `fmt_int_pad`, `commas`. Easing: `lerp`, `progress`, `clamp01`, `fract`, `ease_in`, `ease_out`, `ease_in_out`, `expo_out`, `approach`, `smoothstep`.
- Widgets and state: `range_input`, `checkbox_input`, `Dial`/`DialAxis`/`dial_attrs`, `edit_text`/`edit_draft`/`Edit`, `MenuEntry`/`menu_entries`/`MenuState`. Utilities: `write_file`, `mkdir_all`, `file_exists`, `arg`, `has_flag`, `wall_ms`, `encode_png_rgb`, `save_png`, `uv_in`, `str_cmp`, `str_less`.

```mbt nocheck
fn story(s : @demos.Story) -> Unit {
  let _ = s.click("play")
  s.play("01-playing", [0, 200, 800])
}
fn run_demo(app : @ui.App, fx : @demos.Fx) -> Unit {
  let frames = fn(dir : String) { @demos.fx_stills(dir, 960, 640, [("a", [0.0])], fx) }
  @demos.run_app(app, title="Demo", width=960, height=640, story=story, frames=frames)
}
```
