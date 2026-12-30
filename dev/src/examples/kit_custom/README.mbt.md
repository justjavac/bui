# kit_custom

Demonstrates a `@kit` `Custom` node with a `CustomClass` providing `event`,
`frame`, and `draw` handlers (natural size 160x80, `Pack` fill/expand). The draw
handler repaints the node background according to its interaction state (idle,
pressed, hover).

A `@kit.Context` drives a synthetic input sequence — pointer motion, button
press, re-render, release, key press `"a"`, leave motion — followed by a
requested frame callback. Rendering is headless at 240x140 to a binary PPM (P6)
file; no window is opened. It prints click count, frame count, the event log, and
the output path.

## Usage

```sh
# Writes kit_custom.ppm in the current directory
moon run dev/src/examples/kit_custom --target native

# Writes to a custom path
moon run dev/src/examples/kit_custom --target native -- --out kit_custom.ppm
```

Flags:

- `--out FILE`: output PPM path (default `kit_custom.ppm` when omitted).
