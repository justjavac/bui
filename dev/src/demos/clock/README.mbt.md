# Clock (clock)

Clock is a Soft UI dual-phone app showing two side-by-side phone frames, each with independent Clock, Alarms, Stopwatch, and Timer tabs, cross-fading between Soft Light and Night Knob looks.

## Run

```sh
moon run dev/src/demos/clock --target native
```

Opens a native window at 1240x860 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/clock --target native -- --screenshot clock.png
moon run dev/src/demos/clock --target native -- --storyboard clock-story --size 1240x860
```

`--screenshot FILE` saves one headless PNG and exits (wall-clock time starts pinned at 10:10:10 for determinism); `--storyboard DIR` replays knob drags, stopwatch laps, and theme fades on a virtual clock.

## Controls to try

- Click the bottom tab icons on each phone to switch that phone independently among Clock, Alarms, Stopwatch, and Timer.
- Click the gear icon on a phone, click the `Soft Light Style`/`Night Knob Style` side labels, or press `T` to cross-fade themes.
- Press `Space` to start/pause the stopwatch globally, or use `Start`/`Stop` and `Lap`/`Reset` buttons on a Stopwatch tab to record laps.
- Flip alarm toggles on the Clock and Alarms tabs to enable or disable alarms (the Clock header shows the next alarm countdown).
- On the Timer tab, drag the rotary knob or scroll over it to set minutes, use `-`/`+` to step by one minute, and click the power button to start/pause; a ring pulse plays when time is up.
