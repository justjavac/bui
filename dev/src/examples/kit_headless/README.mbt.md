# kit_headless

Demonstrates immediate-mode 2D drawing directly on an offscreen `@kit.Raster`
with no `Context` and no window: filled rectangle, rounded rectangle with an
outline (`frame_rect`), circle and ring, line, polygon, gradient, soft shadow,
text (`"Hello, BUI"`), and an immediate `@kit.WidgetDraw` label widget.

The 400x300 raster is saved as a binary PPM (P6) file without opening a window,
and the program prints its dimensions, non-zero byte count (`lit_bytes`), and
output path.

## Usage

```sh
# Writes kit_headless.ppm in the current directory
moon run dev/src/examples/kit_headless --target native

# Writes to a custom path
moon run dev/src/examples/kit_headless --target native -- --out kit_headless.ppm
```

Flags:

- `--out FILE`: output PPM path (default `kit_headless.ppm` when omitted).
