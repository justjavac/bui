# Glass UI

Frosted glass panels using `backdrop-filter` blur and saturate layered over a live GPU shader that paints moving light orbs.

## Run

Opens a native window (default and fixed layout 900x560); `--size WxH` sets the window or headless mount size.

```sh
moon run dev/src/demos/glass --target native
moon run dev/src/demos/glass --target native -- --size 900x560
```

## Headless and storyboard

`--screenshot` saves one PNG of the initial state; `--storyboard` runs the scripted story (pause music, lower brightness, toggle Wi-Fi, hover dock) and writes a PNG per step. No `frames` callback is wired.

```sh
moon run dev/src/demos/glass --target native -- --screenshot glass.png
moon run dev/src/demos/glass --target native -- --storyboard out/glass_story
```

## Controls

- Drag or click the Brightness slider in the Display panel to change the percentage, and click the Wi-Fi checkbox to toggle it.
- Click Play / Pause in the Now playing card to toggle playback; hover the dock icons for highlight feedback.
