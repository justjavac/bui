# Dreamlog (dream)

Dreamlog is a pastel dream world rendered by a GPU shader with floating journal and sleep-companion windows, a hinged door crossing between three places, pointer-following gaze, and a wake-up refusal gag.

## Run

```sh
moon run dev/src/demos/dream --target native
```

Opens a native window at 1280x720 by default; append `-- --size WxH` to override the window size (the layout scales to fit).

## Headless capture

```sh
moon run dev/src/demos/dream --target native -- --screenshot dream.png
moon run dev/src/demos/dream --target native -- --storyboard dream-story --size 1280x720
moon run dev/src/demos/dream --target native -- --frames dream-frames
```

`--screenshot` and `--storyboard` capture the UI headlessly (one PNG, or scripted virtual-clock frames in `DIR`); `--frames DIR` renders six standalone world-shader stills (`field.png`, `field-deep.png`, `pool.png`, `night.png`, `crossing.png`, `wake.png`).

## Controls to try

- Click the door (or press `D`) to open it and cross between the field, the pool rooms, and the night field; its sign text changes with each opening.
- Move the pointer to steer the scene's gaze, click the sky (or press `Space`) to leave a touch ripple, and press `W` (or click `wake up`) to try waking up.
- Click the journal input, type a dream, pick a mood color, and press `Enter` or click `keep this dream` to save it (up to five entries are kept); `Escape` leaves the field.
- Drag the depth knob in the sleep window or press `Up`/`Down` to change dream depth, toggle `lullaby`, and click the `+`/`-` title-bar button to fold or unfold a window.
