# `@bui` (`justjavac/bui`)

`@bui` is the 1:1 MoonBit binding of the public BUI C API (451 C functions). C names drop `BK_`/`BUI_` and become `snake_case` (`BK_node_new` → `@bui.node_new`, `BUI_raster_create` → `@bui.raster_create`).

Prefer higher layers when they fit: **`@kit`** (`justjavac/bui/kit`) for ergonomic wrappers, or **`@ui`** (`justjavac/bui-rabbita`) for TEA apps. Use `@bui` for raw C flags, out-buffers and C functions not wrapped higher up.

Import `"justjavac/bui"` (default alias `bui`, or `@bui`) in `moon.pkg`. Native executables and tests must also pass the C kit libraries in `cc-link-flags` (MoonBit does not propagate dependency `link` flags to final link steps).

## Key conventions

- **Handles**: opaque external types (`Node`, `Context`, `Window`, `Raster`, `TextRun`, …); boxed C struct mirrors (`CanvasItem`, `MotionVars`, …) expose generated field accessors.
- **Ownership**: `h.is_owned()` reports ownership. `*_free` releases owned handles and is a no-op on borrowed handles (from getters or callbacks). Freeing an ancestor `Node` invalidates its descendant handles.
- **Nullables**: nullable C pointers return `T?` (`None` for NULL) and nullable `const char *` returns `String?`.
- **Callbacks**: wrappers in `manual_*.mbt` keep closures in registries — pass `None` or the matching `*_forget_*` before freeing the target so C never calls into freed state.
- **Two drawing modes**: `raster_*` functions draw immediately into a `Raster`; `render(ctx, raster, ...)` renders a retained `Node` tree through a `Context`.
- **Render sinks**: `gpu_backend_sink_set`/`gpu_backend_sink_get`/`gpu_viewport_size_set` bind `GPU_backend_sink.h`; `GpuSinkOps` + `gpu_sink_new` build an owned custom sink from MoonBit callbacks (kept alive while installed or referenced; detach with `gpu_backend_sink_set(None)`).

## Headless render example

```mbt nocheck
fn render_once() -> (String, Int) {
  let version = @bui.version_string().unwrap_or("unknown")
  let root = @bui.node_new("frame").unwrap()
  let ctx = @bui.context_new(root).unwrap()
  let r = @bui.raster_create(200, 80).unwrap()
  let regions = @bui.render(ctx, r, 200, 80, 1)
  @bui.raster_free(r)
  @bui.context_free(ctx)
  @bui.node_free(root)
  @bui.text_sync() // finish background font indexing before exit
  (version, regions)
}
```

Call `@bui.text_sync()` before a short-lived process exits. Full symbol list: `pkg.generated.mbti`.
