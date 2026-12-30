# Failed (Windows Failed)

A Y2K blue collage named "Windows Failed" over a shader-painted poster wall: the first click pops a cascade of five retro error dialogs with screen shake and shader glitch, closing one spawns another, and kernel panic terminals with stickers appear every few seconds.

## Run

Opens a native window (default 1100x800); `--size WxH` overrides the window size.

```sh
moon run dev/src/demos/failed --target native
moon run dev/src/demos/failed --target native -- --size 1280x900
```

## Headless and capture

`--screenshot` saves one PNG, `--storyboard` runs the scripted click sequence and writes staged PNGs, and `--frames` renders wall shader stills (`wall.png`, `wall-glitch.png`).

```sh
moon run dev/src/demos/failed --target native -- --screenshot failed.png
moon run dev/src/demos/failed --target native -- --storyboard out/failed_story
moon run dev/src/demos/failed --target native -- --frames out/failed_frames
```

## Controls

- Click anywhere on the poster wall to open dialogs (first click triggers the 5-window cascade and first kernel panic).
- Click `OK` or the `X` box in a title bar to close that warning and spawn a new one.
