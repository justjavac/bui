# BUI Timer (bui_timer)

BUI Timer is Blender's clock suite in one app, combining multiple timers, a stopwatch, a pomodoro timer with focus mode, world clocks, alarms with snooze, and appearance settings.

## Run

```sh
moon run dev/src/demos/bui_timer --target native
```

Opens a native window at 1280x800 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/bui_timer --target native -- --screenshot timer.png
moon run dev/src/demos/bui_timer --target native -- --storyboard timer-story --size 1280x800
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` advances a virtual clock through timers, stopwatch laps, pomodoro, alarms, and settings.

## Controls to try

- Switch workspaces (`Timers`, `Clocks`, `Focus`, `Settings`) from the top bar or with `Ctrl+PageUp`/`Ctrl+PageDown`; press `N` to toggle the active sidebar.
- Global keys: `Space` start/stop stopwatch, `L` lap, `R` reset stopwatch, `P` start/pause pomodoro, and `T` add a timer.
- Timer duration and numeric fields accept math expressions (for example `1.5*60` seconds) and commit on `Enter`; preset buttons apply common durations.
- Use `Focus` on the pomodoro to enter focus mode and `Escape` to leave it; ringing alarms can be snoozed or dismissed (or dismissed with `Escape`).
- Add, rename, and toggle alarms by weekday, pick cities for world clocks, and change accent color, sound, volume, and 12/24-hour options in `Settings`.
