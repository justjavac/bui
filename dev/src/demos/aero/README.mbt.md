# Breeze (aero)

Breeze is a Frutiger Aero music player with a GPU sky shader background, frosted glass panels, a shader album cover, a track list with a live equalizer, playlists, likes, shuffle/repeat, a scrubber, and a volume fader.

## Run

```sh
moon run dev/src/demos/aero --target native
```

Opens a native window at 1200x776 by default; append `-- --size WxH` to override the window size (the layout scales to fit).

## Headless capture

```sh
moon run dev/src/demos/aero --target native -- --screenshot aero.png
moon run dev/src/demos/aero --target native -- --storyboard aero-story --size 1200x776
moon run dev/src/demos/aero --target native -- --frames aero-frames
```

`--screenshot FILE` saves one headless PNG (with the entrance animation skipped) and exits; `--storyboard DIR` writes scripted virtual-clock frames, and `--frames DIR` renders standalone sky and cover shader stills (`sky.png`, `sky-later.png`, `cover.png`).

## Controls to try

- Click a track row to play it (or toggle the current track), or use the play/pause and skip buttons, shuffle/repeat toggles, and like buttons.
- Click, drag, or scroll over the seek bar or volume fader to change playback position or volume; click sidebar playlists or nav items to switch their selection.
- Keys: `Space` play/pause, `Left`/`Right` seek 5 seconds back/forward, `Up`/`Down` volume down/up, `N` next track, `P` previous track.
