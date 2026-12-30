# Velvet Menu

A Persona-style main menu over a blue GPU water shader with tilted heavy-italic items, a red slash and pink sliver selection marker, a count-up requests counter, and sliding sub-menu panels.

## Run

Opens a native window (default 1280x720); `--size WxH` overrides the window size.

```sh
moon run dev/src/demos/velvet --target native
moon run dev/src/demos/velvet --target native -- --size 1280x720
```

## Headless and capture

`--screenshot` saves one PNG, `--storyboard` runs the scripted navigation sequence and writes staged PNGs, and `--frames` renders water shader stills (`water.png`, `water-confirm.png`).

```sh
moon run dev/src/demos/velvet --target native -- --screenshot velvet.png
moon run dev/src/demos/velvet --target native -- --storyboard out/velvet_story
moon run dev/src/demos/velvet --target native -- --frames out/velvet_frames
```

## Controls

- Hover a menu item or press `Up`/`Down` to select it.
- Click an item, press `Return`/`Space`, or click Confirm to open its sub-menu; arrow keys while open move the panel along.
- Press `C` or `Escape`, or click Close (`C`) to dismiss the sub-menu.
