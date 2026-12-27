// Re-export the kit value types most `@ext` APIs take or return so callers
// can build colours, rectangles and events without a second import.

/// Re-exports the `@kit` types accepted or returned by `@ext` APIs so callers can use one import.
///
/// These are the exact `@kit` types (no wrapper or conversion): constructors, methods and enum
/// variants still come from `@kit` (for example `Rgba::rgb(...)`, `Rect::new(...)`, or
/// `@kit.EventKind` values stored in `Event.kind`), and ownership semantics are unchanged.
///
/// Re-exported types:
/// - `Rgba`: straight-alpha colour with `r`, `g`, `b`, `a` `Double` channels in `0.0..1.0` (built via `Rgba::rgb`/`Rgba::new`).
/// - `Rect`: integer pixel rectangle (`x`, `y`, `w`, `h` in pixels).
/// - `Size`: integer pixel size (`w`, `h`).
/// - `Fit`: CSS `object-fit`-style image fit (`Fill`, `Contain`, `Cover`, `None`, `ScaleDown`) used by `Canvas` image items.
/// - `TargetFormat`: render-target pixel format (`Rgba8` default, `Rgba16f`, `Rgba32f`).
/// - `Texture`: GPU texture id handle (`@kit.Texture`) passed as effect inputs.
/// - `Target`: underlying `@kit` render-target texture handle wrapped by `@ext.RenderTarget`.
/// - `Node`: kit UI node handle (`@kit.Node`), returned by `Canvas::node`, `Screen::node` and area helpers.
/// - `Context`: kit context handle (`@kit.Context`) used by `clipboard_get`/`clipboard_set` and `Context::render`.
/// - `Raster`: pixel frame buffer (`@kit.Raster`) drawn into by `Painter`, `ShaderEffect` and `IslandHost::render_to`.
/// - `Event`: decoded kit event (`@kit.Event`) delivered to `IslandHost::set_event_callback` and inspected by `area_info`.
/// - `Host`: kit host callback record (`@kit.Host`), for callers using `Context::set_host` directly.
/// - `ImBuf`: decoded image buffer (`@kit.ImBuf`) accepted by `Canvas::image_buf`.
/// - `Video`: kit video stream (`@kit.Video`).
/// - `Window`: native kit window handle (`@kit.Window`) accepted by `Shell::set_progress` (borrowed by that call).
/// - `GpuApi`: GPU backend selector (`Default`, `D3D11`, `D3D12`, `OpenGL`).
///
/// Note: `@kit.EventKind`, `EventRef`, `CanvasItem`, `TextSpan` and `MenuItem` are not re-exported by `lib.mbt` -- import `justjavac/bui/kit`
/// (`@kit`) as well when using them. Screen and shell types (`ScreenAxis`, `Tray`, `FileDialogMode`, ...) are re-exported by `screen.mbt` and `shell.mbt`.
pub using @kit {
  type Rgba,
  type Rect,
  type Size,
  type Fit,
  type TargetFormat,
  type Texture,
  type Target,
  type Node,
  type Context,
  type Raster,
  type Event,
  type Host,
  type ImBuf,
  type Video,
  type Window,
  type GpuApi,
}
