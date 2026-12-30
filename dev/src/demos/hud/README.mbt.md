# HUD Shell

A desktop taskbar and window shell dressed as a heads-up display ("VANTA//OS"), combining GPU screen shaders, a kit canvas minimap, launcher, app windows, option menus, toasts, and goals.

## Run

Opens a native window (default 1600x900); `--size WxH` overrides the window size.

```sh
moon run dev/src/demos/hud --target native
moon run dev/src/demos/hud --target native -- --size 1280x720
```

## Headless and capture

`--screenshot` saves one PNG, `--storyboard` runs the 11-stage scripted story and writes staged PNGs, and `--frames` renders background screen shader stills (`screen.png`, `screen-torn.png`).

```sh
moon run dev/src/demos/hud --target native -- --screenshot hud.png
moon run dev/src/demos/hud --target native -- --storyboard out/hud_story
moon run dev/src/demos/hud --target native -- --frames out/hud_frames
```

## Controls

- `S` toggles the launcher (`Up`/`Down` highlight, `Return`/`Space` launch, `Escape` closes); `1`-`7` launch dock slots directly; `Tab` cycles running windows.
- Click a dock slot to open/hide its window; right-click a slot (or press `X` on the focused window) for options (Launch, New window, Restart, Force quit).
- `W` toggles the secure signal tunnel, `N` (or clicking a goal card) completes a goal, and `Escape` dismisses the current window or menu.
