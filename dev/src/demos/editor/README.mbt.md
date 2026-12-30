# Motion Editor (editor)

Motion Editor is an After Effects-style motion editor with project and effects panels, a GPU shader background under Painter vector and text layers, keyframing property sliders, and a 5-second timeline.

## Run

```sh
moon run dev/src/demos/editor --target native
```

Opens a native window at 1240x680 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/editor --target native -- --screenshot editor.png
moon run dev/src/demos/editor --target native -- --storyboard editor-story --size 1240x680
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` captures keyframe jumps, scrubbing, scale edits, layer selection, and playback.

## Controls to try

- Click a layer row at the bottom left (such as `btn bg` or `divider`) to select it and see its yellow selection outline in the composition.
- Click Play/Pause to preview the looping 5-second composition at 24 fps; the timecode readout shows the current frame.
- Use the previous/next keyframe buttons beside Play to jump between keyframes of the selected layer, and drag the slider next to the timecode to scrub the playhead (snapped to 24 fps).
- Drag `Position X`, `Position Y`, `Scale`, or `Rotation` in `Effect Controls` to set (or overwrite a nearby) keyframe on the selected layer at the current playhead time.
- All interaction is pointer-driven; there are no global keyboard shortcuts.
