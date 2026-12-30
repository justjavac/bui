# kit_canvas

Demonstrates the `@kit` `Canvas` display-list node inside a `Frame` with `Pack`
geometry: rectangle, rounded rectangle, text, image, shadow, and an effect item
with a pixel fallback. It also exercises item editing (`set`, `add`, `put`,
`raise`, `delete`, `truncate`) and renders the dirty regions into a `Raster`.

It renders headlessly at 320x200 to a binary PPM (P6) file without opening a
window, then prints item counts, region count, lit byte count, and output path.

## Usage

```sh
# Writes kit_canvas.ppm in the current directory
moon run dev/src/examples/kit_canvas --target native

# Writes to a custom path
moon run dev/src/examples/kit_canvas --target native -- --out kit_canvas.ppm
```

Flags:

- `--out FILE`: output PPM path (default `kit_canvas.ppm` when omitted, including
  when run with no arguments).
