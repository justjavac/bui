# Headphones

A split light/dark controller for Bluetooth headphones ("HALO ONE") with rotary dials, faders, filter handles, presets, ANC/Ambient modes, and a draggable seam between the light and dark halves.

## Run

Opens a native window (default 1600x900, matching the design canvas); `--size WxH` changes the window size.

```sh
moon run dev/src/demos/headphones --target native
moon run dev/src/demos/headphones --target native -- --size 1600x900
```

## Headless and storyboard

`--screenshot` saves one PNG; `--storyboard` runs a scripted tour (knob drag, link, wheel, gain, ambient mode, preset, sync, seam, filters, power) and writes staged PNGs. No `frames` callback is wired.

```sh
moon run dev/src/demos/headphones --target native -- --screenshot headphones.png
moon run dev/src/demos/headphones --target native -- --storyboard out/headphones_story
```

## Controls

- Drag up/down on the LEFT/RIGHT knobs or left/right on GAIN, MIX, LPASS, HPASS; scroll the mouse wheel over any dial to step it. Drag the bottom grip to move the light/dark seam.
- Keys: `Left`/`Right` switch presets (Studio, Bass Boost, Podcast, Night), `Up`/`Down` nudge both levels, `L` links knobs, `A` toggles ANC/Ambient, `S` toggles Spatial, `P` toggles power.
- Buttons: `LINK`, `SPATIAL`, `SYNC` (copies that side's level to the other), prev/next preset circles, and power.
