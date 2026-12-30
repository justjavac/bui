# Phantom

A Persona 5-style main menu over a red/black GPU scene shader, with ransom-note letter styling, popping selected letters, a cyan pointer shard, slamming labels/cards, and sliding sub-menu panels.

## Run

Opens a native window (default 1280x720); `--size WxH` overrides the window size.

```sh
moon run dev/src/demos/phantom --target native
moon run dev/src/demos/phantom --target native -- --size 1280x720
```

## Headless and capture

`--screenshot` saves one PNG, `--storyboard` runs the scripted navigation sequence and writes staged PNGs, and `--frames` renders scene shader stills (`phantom.png`, `phantom-confirm.png`).

```sh
moon run dev/src/demos/phantom --target native -- --screenshot phantom.png
moon run dev/src/demos/phantom --target native -- --storyboard out/phantom_story
moon run dev/src/demos/phantom --target native -- --frames out/phantom_frames
```

## Controls

- Hover a menu item or press `Up`/`Down` to change selection.
- Click an item, press `Return`/`Space`, or click Confirm to open its sub-menu; changing selection while open moves the panel along.
- Press `C` or `Escape`, or click the Close (`C`) badge to dismiss the open panel.
