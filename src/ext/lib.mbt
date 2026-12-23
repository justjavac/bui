// Re-export the kit value types most `@ext` APIs take or return so callers
// can build colours, rectangles and events without a second import.

/// Re-exports the `@kit` value types accepted or returned by `@ext` APIs so callers can use one import.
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
