# The `@support` example helper package

`justjavac/bui-dev/examples/support` (imported as `@support` by all six `kit_*` headless examples) encodes rendered frames as binary PPM (P6), writes files through a native stub and reads simple command-line arguments.

## PPM encoding and saving frames

- Input pixels are premultiplied `0xAARRGGBB` in byte order B, G, R, A (`w * h * 4` bytes, as returned by `@kit.Raster::pixels`). Output is an opaque `P6` stream (`P6\n<w> <h>\n255\n` header plus RGB bytes) with alpha composited over the dark background `(29, 29, 29)`.
- `raster_ppm(r)` encodes a `@kit.Raster` to PPM `Bytes`; `pixels_ppm(px, w, h)` encodes a raw B,G,R,A pixel buffer to PPM `Bytes`.
- `save_ppm(r, default_path)` and `save_pixels_ppm(px, w, h, default_path)` write PPM to the path after `--out` on the command line when present, otherwise to `default_path`, and return the chosen path string.
- `write_file(path, data)` writes raw `Bytes` to `path` via the native stub and returns `true` on success; use it with `raster_ppm` when saving extra images (such as a second theme pass).

## Command-line helpers

`arg_value(name)` returns the argument immediately after `name` in `@env.args()` (for example `arg_value("--out")`), or `None` when missing or trailing. `has_flag(name)` returns `true` when a flag such as `--headless` or `--events` is present. Pass `--out frame.ppm` when running an example binary (for example `./kit_headless --out frame.ppm`) to choose its PPM output path.

```mbt nocheck
fn save_frame(r : @kit.Raster, raw : Bytes, w : Int, h : Int) -> String {
  let path = @support.save_ppm(r, "kit_headless.ppm")
  let _ = @support.save_pixels_ppm(raw, w, h, "raw.ppm")
  let copy = @support.raster_ppm(r)
  let _ = @support.write_file("copy.ppm", copy)
  if @support.has_flag("--headless") {
    println("headless out=" + @support.arg_value("--out").unwrap_or(path))
  }
  path
}
```
