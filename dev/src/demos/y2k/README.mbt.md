# Orbit Messenger (Y2K)

A Y2K-futurism chat client on a liquid-chrome GPU shader world with an aqua-glass window, chrome orb avatars, canned buddy replies, BUZZ!, downloadable file discs, and a mood fader.

## Run

Opens a native window (default 1280x800; stage scales to fit); `--size WxH` sets the size.

```sh
moon run dev/src/demos/y2k --target native
moon run dev/src/demos/y2k --target native -- --size 1280x800
```

## Headless and capture

`--screenshot` saves one PNG, `--storyboard` runs the scripted chat/files/status tour and writes staged PNGs, and `--frames` renders chrome shader stills (`chrome`, `chrome-pointer`, `chrome-buzz`).

```sh
moon run dev/src/demos/y2k --target native -- --screenshot y2k.png
moon run dev/src/demos/y2k --target native -- --storyboard out/y2k_story
moon run dev/src/demos/y2k --target native -- --frames out/y2k_frames
```

## Controls

- Click a buddy in the sidebar to switch chats; type in the message box and press `Return` (or click send) to send and get a reply after a short typing indicator.
- Click `BUZZ!` to shake the window and flash the shader; use `CHAT`, `FILES` (click discs to download), and `STATUS` (drag or scroll the Mood fader, click status bubbles) tabs.
