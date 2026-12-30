# CI Pipeline

A GitHub Actions workflow (`.github/workflows/ci.yml`) drawn as a node graph with `Painter` (nodes, bezier links, sockets, progress bars) plus a timestamped log pane on a timeline.

## Run

Opens a native window (default 1210x620); `--size WxH` sets the window or headless mount size.

```sh
moon run dev/src/demos/pipeline --target native
moon run dev/src/demos/pipeline --target native -- --size 1210x620
```

## Headless and storyboard

`--screenshot` saves one PNG of the idle graph; `--storyboard` runs both a passing and a failing workflow and writes staged PNGs. No `frames` callback is wired.

```sh
moon run dev/src/demos/pipeline --target native -- --screenshot pipeline.png
moon run dev/src/demos/pipeline --target native -- --storyboard out/pipeline_story
```

## Controls

- Click `Run workflow` to start (or restart) the simulated CI run and watch job progress, link pulses, and log lines advance.
- Check `Make the test job fail` to fail `Test - matrix` on the next run and mark downstream jobs as skipped.
