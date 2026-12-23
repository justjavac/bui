# `@bui` (`justjavac/bui`)

`@bui` is the 1:1 MoonBit binding layer over the BUI C API (all 448 public C functions from `BUI_kit.h`, `BUI_anim.h`, `GPU_raster.h`, and `bui_c_api.h`). It does no semantic rewriting: C `BK_*`/`BUI_*` prefixes map to `snake_case` names without the prefix (`BK_node_new` -> `node_new`, `BUI_raster_create` -> `raster_create`). Use it when you need direct C API access, raw flags, out-buffers, or callbacks the higher layers do not expose.

Choose a higher layer when it fits your app:

- `@kit` (`justjavac/bui/kit`): shallow ergonomic wrappers over nodes, windows, contexts and rasters (methods such as `node.set_str(...)` and `.free()`, `Event` decoding, themes).
- `@ui` (`justjavac/bui/ui`): high-level TEA / Rabbita-style framework (`App`, `Model`/`Msg`/`update`/`view`, `Html`, `Style`, `Cmd`/`Sub`).

## Using the package

This package builds for the **native** target only. In your package's `moon.pkg`, add `import { "justjavac/bui" }` (alias with `"justjavac/bui" @bui` if desired; the default import name is `bui`, referenced as `@bui`). `@bui` handles and helpers include:

- Main handle types: `Node`, `Context`, `Window`, `Raster`, `TreeItem`, `ImBuf`, `AnimFrames`, `Video`, `Sound`, `Tray`, `Motion`, `TextRun`, `GpuSink` (opaque `#external` types), plus boxed C struct mirrors such as `CanvasItem`, `MotionVars`, `Ease`, `Track`, `A11yNode`, `TextSpan`, `WidgetDraw`.
- Ownership: each handle box carries an `owned` flag (`h.is_owned()`). Owned handles from constructors (`node_new`, `context_new`, `window_new`, `raster_create`, `tween_node`, ...) are released by their matching free function (`node_free`, `context_free`, `window_free`, `raster_free`, `motion_release`, ...) or by the box's GC finalizer. Handles passed from getters/callbacks are borrowed (`is_owned()` is `false`); `*_free` on a borrowed handle is a no-op. Freeing an ancestor `Node` invalidates its descendants' boxes. (`@kit` wraps handles in structs exposing `.free()`.)
- Nullability and `*_opt`: nullable C object pointers map to `T?` (NULL becomes `None` via internal `*_opt` helpers) and nullable `const char *` maps to `String?`. Manual wrappers in `manual_*.mbt` add callback registries/tokens (remove with `None` or `*_forget_*` before freeing the target), menu/span arrays, and nullable parameters like `context_set_header(ctx, None)`.
- Immediate `raster` vs kit API: `raster_*` functions (`BUI_raster_*` from `GPU_raster.h`, e.g. `raster_fill_rect`, `raster_image_pixels`) draw immediately into a `Raster` target (optionally bracketed by `raster_begin_frame`/`raster_end_frame`). The kit `BK_*` API instead builds a retained `Node` tree driven by a `Context`, rendered with `render(ctx, r, ...)` into a `Raster` or shown in a native `Window`.

Linking works at the C level: the package compiles its C stubs (`wrapper.c`) and links against the built BUI kit static libraries (`bui_kit`, `bui_api`, `bui_gpu`, `bui_core`) plus platform system libraries. MoonBit does not propagate a dependency's `link` settings to a final native executable/test link step, so consuming native packages also need those flags. For this checkout, `python scripts/gen_link_config.py --write` writes the local library/include paths and link flags into `src/moon.pkg` and the marked `gen-link-config` blocks of consumer `moon.pkg` files.

## Example: headless render and cleanup

```mbt nocheck
fn render_once() -> (String, Int) {
  let version = @bui.version_string().unwrap_or("unknown")
  let Some(root) = @bui.node_new("frame") else { return (version, -1) }
  let Some(ctx) = @bui.context_new(root) else { return (version, -1) }
  let Some(r) = @bui.raster_create(200, 80) else { return (version, -1) }
  let regions = @bui.render(ctx, r, 200, 80, 1)
  @bui.raster_free(r)
  @bui.context_free(ctx)
  @bui.node_free(root)
  @bui.text_sync() // let background font indexing finish before exit
  (version, regions)
}
```
