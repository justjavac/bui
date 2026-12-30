# Morning

A mobile "Good Morning" page that folds into a card in a stack of cards on a pinch gesture and unfolds again when spread.

## Run

Opens a native window (default and phone-sized 390x844); `--size WxH` sets the window or headless mount size.

```sh
moon run dev/src/demos/morning --target native
moon run dev/src/demos/morning --target native -- --size 390x844
```

## Headless and storyboard

`--screenshot` saves one PNG of the unfolded page; `--storyboard` captures the fold, unfold, pinch-to-fold, and spread-to-open sequences as numbered PNGs. No `frames` callback is wired.

```sh
moon run dev/src/demos/morning --target native -- --screenshot morning.png
moon run dev/src/demos/morning --target native -- --storyboard out/morning_story
```

## Controls

- Click the page to toggle between full page and folded card stack.
- Press `Space`, `Return`, or `Down` to fold into the stack; press `Escape`, `Up`, or `Backspace` to open back to the page.
- Pinch inward on a trackpad/touchscreen to scrub the fold (letting go past the threshold completes it), or spread outward to reopen.
