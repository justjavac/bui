# ASCII Field (ascii)

ASCII Field is a dark engineer's portfolio page (kai.vance) set over a pointer-responsive ASCII shader background, with hover-lit service cards and a morphing ASCII call-to-action band.

## Run

```sh
moon run dev/src/demos/ascii --target native
```

Opens a native window at 1280x800 by default; append `-- --size WxH` to override the window size (the layout scales to fit).

## Headless capture

```sh
moon run dev/src/demos/ascii --target native -- --screenshot ascii.png
moon run dev/src/demos/ascii --target native -- --storyboard ascii-story --size 1280x800
moon run dev/src/demos/ascii --target native -- --frames ascii-frames
```

`--screenshot` and `--storyboard` capture the full UI headlessly (one PNG, or a scripted virtual-clock frame sequence in `DIR`); `--frames DIR` renders standalone background-shader stills (`rest.png`, `glow-left.png`, `glow-right.png`, `glow-centre.png`).

## Controls to try

- Move the pointer across the page to raise a glowing halo in the background ASCII field; move it away to let the glow fade.
- Hover the three service cards to lift them, light their pointer-tracked radial glow, and highlight their borders.
- Move the pointer over the bottom call-to-action band to brighten its morphing glyph grid; hover the `Start a project` button for its glow effect.
- There are no keyboard shortcuts; all interaction is pointer-driven.
