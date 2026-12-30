# kit_screen

Demonstrates a `@kit` `Screen` node managing `area` children (`3dview` editor):
horizontal split via `area_split`, docking via `area_dock` (bottom, factor `0.4`),
layout serialization and restore (`screen_layout` / `set_screen_layout`), and
closing an area (`area_close`). A host callback records `Area` events.

It runs the split, dock, restore, and close sequence with offscreen re-renders
and saves the final 480x300 frame as a binary PPM (P6) file. No window is opened;
it prints split/dock/restore/close results, area counts, layout length, collected
`area:...` events, and the output path.

## Usage

```sh
# Writes kit_screen.ppm in the current directory
moon run dev/src/examples/kit_screen --target native

# Writes to a custom path
moon run dev/src/examples/kit_screen --target native -- --out kit_screen.ppm
```

Flags:

- `--out FILE`: output PPM path (default `kit_screen.ppm` when omitted).
