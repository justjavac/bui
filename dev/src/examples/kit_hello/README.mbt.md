# kit_hello

Minimal `@kit` scene ported from the C `kit` hello example: a `Frame` containing a
`Slider` (initial value `0.35`) and an `"Apply"` `Button` laid out with `Pack`
geometry, plus a host callback that prints emitted events.

It always renders headlessly at 320x120 to a binary PPM (P6) file and never opens
a window. Run with no arguments to write `kit_hello.ppm` in the current directory,
or pass `--out FILE` to choose the output path. It prints a summary line with the
library version, theme name, region count, event count, and output path.

## Usage

```sh
# Render to hello.ppm (or omit --out to write ./kit_hello.ppm)
moon run dev/src/examples/kit_hello --target native -- --out hello.ppm

# Also inject one synthetic click on the button and re-render
moon run dev/src/examples/kit_hello --target native -- --out hello.ppm --events
```

Flags:

- `--out FILE`: output PPM path (default `kit_hello.ppm`).
- `--events`: injects a synthetic button press/release at `(160, 100)` and
  re-renders, printing `event: click` and incrementing the reported event count.
