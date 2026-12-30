# rabbit_counter_styled

TEA counter using Rabbita BUI (`@ui`) and typed `@style.Style` builders (no CSS
strings): flex-column card, radius, borders, hover/active state overlays, laid out
by crater-layout and painted by the kit raster. Opens a native `Counter` window
(default 320x220) when no headless flag is given.

## Usage

```sh
moon run dev/src/examples/rabbit_counter_styled --target native
moon run dev/src/examples/rabbit_counter_styled --target native -- --size 480x320
moon run dev/src/examples/rabbit_counter_styled --target native -- --screenshot styled.png --size 480x320
moon run dev/src/examples/rabbit_counter_styled --target native -- --storyboard shots
moon run dev/src/examples/rabbit_counter_styled --target native -- --out styled.ppm --clicks 3
```

- `--size WxH`: window or headless frame size (default `320x220`; applies to window, `--screenshot`, `--storyboard`).
- `--screenshot FILE`: save one headless PNG frame without opening a window.
- `--storyboard DIR`: save storyboard PNGs (`00-initial`, `01-hover-inc`, `02-after-inc`, `03-after-dec`) in `DIR` via `#inc` hover/click and `#dec` click.
- `--out FILE [--clicks N]`: legacy headless 320x220 binary PPM after clicking the `"-"` button `N` times (`--clicks` defaults to `0`); takes precedence over `--screenshot` / `--storyboard`.
