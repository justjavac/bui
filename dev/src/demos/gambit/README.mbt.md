# Gambit

A noir chess collage rendered by two GPU passes: a raymarched 3D scene into an 800x450 render target, then a full-resolution halftone and sparkle composite sampling that target (with a CPU fallback when GPU shaders are unavailable).

## Run

Opens a native window (default 1280x720); `--size WxH` overrides the window size.

```sh
moon run dev/src/demos/gambit --target native
moon run dev/src/demos/gambit --target native -- --size 960x540
```

## Headless and capture

`--screenshot` saves one PNG, `--storyboard` runs the scripted click sequence and writes staged PNGs, and `--frames` renders six 1280x720 scene stills (`intro`, `t09`, `lift`, `impact`, `fallen`, `after`).

```sh
moon run dev/src/demos/gambit --target native -- --screenshot gambit.png
moon run dev/src/demos/gambit --target native -- --storyboard out/gambit_story
moon run dev/src/demos/gambit --target native -- --frames out/gambit_frames
```

## Controls

- Click anywhere in the window to make a move: the queen slams down, a bishop topples after impact, and the scene flashes and settles.
