# rabbit_counter

Unstyled TEA counter using Rabbita BUI (`@ui` + `@html`), a 1:1 port of the rabbita
0.18.0 counter: `create_pure_state` integer, `<h1>` count, `"+"`/`"-"` buttons.
Opens a native `Counter` window (default 320x180) when no headless flag is given.

## Usage

```sh
moon run dev/src/examples/rabbit_counter --target native
moon run dev/src/examples/rabbit_counter --target native -- --size 400x240
moon run dev/src/examples/rabbit_counter --target native -- --screenshot counter.png --size 400x240
moon run dev/src/examples/rabbit_counter --target native -- --storyboard shots
moon run dev/src/examples/rabbit_counter --target native -- --out counter.ppm --clicks 5
```

- `--size WxH`: window or headless frame size (default `320x180`; applies to window, `--screenshot`, `--storyboard`).
- `--screenshot FILE`: save one headless PNG frame without opening a window.
- `--storyboard DIR`: save storyboard PNGs (`00-initial`, `01-after-inc`, `02-after-three-incs`, `03-after-dec`) in `DIR` by clicking `"+"` and `"-"`.
- `--out FILE [--clicks N]`: legacy headless 320x180 binary PPM after clicking `"+"` `N` times (`--clicks` defaults to `0`); takes precedence over `--screenshot` / `--storyboard`.
