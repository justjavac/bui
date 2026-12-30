# Intro

A designer's portfolio that opens as a terminal inside a liquid-metal GPU shader, types and runs an install script, then dissolves into a profile page with a spring-driven glass product carousel.

## Run

Opens a native window (default 1280x800); the layout scales to the window and `--size WxH` sets the size.

```sh
moon run dev/src/demos/intro --target native
moon run dev/src/demos/intro --target native -- --size 1440x900
```

## Headless and capture

`--screenshot` saves the initial intro frame, `--storyboard` runs the scripted intro/scroll/carousel sequence and writes staged PNGs, and `--frames` renders liquid-metal shader stills.

```sh
moon run dev/src/demos/intro --target native -- --screenshot intro.png
moon run dev/src/demos/intro --target native -- --storyboard out/intro_story
moon run dev/src/demos/intro --target native -- --frames out/intro_frames
```

## Controls

- During the intro: click the terminal (or Run button) or press `Return` to run; press `Escape` or click Skip intro to dismiss it.
- After the intro: scroll via mouse wheel, page drag, or `Up`/`Down`/`Space`; step the carousel with `Left`/`Right`, arrow buttons, side-panel clicks, horizontal drag/swipe, or `Shift`+wheel over the row.
