# Lagoon (amp)

Lagoon is an early-2000s skinned desktop MP3 player with three docked windows (player, equalizer, and playlist), a Painter spectrum/oscilloscope analyzer, and a Catmull-Rom EQ curve.

## Run

```sh
moon run dev/src/demos/amp --target native
```

Opens a native window at 560x700 by default; append `-- --size WxH` to override the window size (the layout scales to fit).

## Headless capture

```sh
moon run dev/src/demos/amp --target native -- --screenshot amp.png
moon run dev/src/demos/amp --target native -- --storyboard amp-story --size 560x700
```

`--screenshot FILE` saves one headless PNG taken at t=0 (while the windows are still in their drop-in entrance animation); `--storyboard DIR` replays scripted interactions on a virtual clock and captures settled frames.

## Controls to try

- Transport buttons or keys: `X` play, `C` pause, `V` stop, `Z` previous track, `B` next track, `Space` play/pause.
- Playlist: `Up`/`Down` select a row, `Enter` or double-click plays it, and the bottom buttons add/remove files, shuffle, sort A-Z, or reload the list.
- Click the spectrum analyzer to toggle oscilloscope mode; click the LCD clock to toggle remaining time.
- Drag seek, volume, balance, preamp, and EQ band sliders (or use the mouse wheel on them); try `ON`, `AUTO`, and `PRESETS` in the equalizer.
- Click `EQ` and `PL` on the player to fold or unfold the equalizer and playlist windows.
