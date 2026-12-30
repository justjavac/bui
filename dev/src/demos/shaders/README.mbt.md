# Shader Components

Three GPU shader cards built on `ShaderEffect` / `@demos.Fx`: a Plasma Button that speeds up on hover, an Aurora Card that follows the cursor, and a Ripple Field that emits waves on click.

## Run

Opens a native window (default 990x290); `--size WxH` sets the window or headless mount size.

```sh
moon run dev/src/demos/shaders --target native
moon run dev/src/demos/shaders --target native -- --size 990x290
```

## Headless and storyboard

`--screenshot` saves one PNG (shaders fall back to flat colors on the software raster); `--storyboard` hovers and clicks each card and writes staged PNGs. No `frames` callback is wired.

```sh
moon run dev/src/demos/shaders --target native -- --screenshot shaders.png
moon run dev/src/demos/shaders --target native -- --storyboard out/shaders_story
```

## Controls

- Hover the Plasma Button card to speed up and brighten the plasma animation.
- Move the cursor across the Aurora Card to steer its glow; click anywhere in the Ripple Field card to drop a ripple wave there.
