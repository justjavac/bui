# kit_gallery

Renders a `@kit` widget gallery (label, button, checkbox, slider, and number
fields) showcasing all three geometry managers: `Pack` (column and row), `Grid`
(2x2 number fields with sticky fill), and `Place` (relative position and size).

It renders headlessly at 400x300 and never opens a window. Each run writes two
binary PPM (P6) files:

- Dark theme render to `--out FILE` (default `kit_gallery.ppm`).
- Light theme render of the same scene to `<FILE>.light` (for example
  `kit_gallery.ppm.light`), after which the previous theme is restored.

There is no `--theme` CLI flag; the dark/light switch is performed automatically
in code via `@kit.set_theme`.

## Usage

```sh
# Writes ./kit_gallery.ppm and ./kit_gallery.ppm.light
moon run dev/src/examples/kit_gallery --target native

# Writes custom.ppm and custom.ppm.light
moon run dev/src/examples/kit_gallery --target native -- --out custom.ppm
```

Flags:

- `--out FILE`: dark-theme PPM path (default `kit_gallery.ppm`); the light-theme
  render is always written alongside it with `.light` appended.
