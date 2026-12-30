# BUI Sheet (bui_sheet)

BUI Sheet is a Blender-style spreadsheet workspace combining a formula grid, a chart editor, and a function manual, with cross-sheet formulas and multiple sheets (Budget, Sales, Summary).

## Run

```sh
moon run dev/src/demos/bui_sheet --target native
```

Opens a native window at 1440x900 by default; append `-- --size WxH` to override the window or offscreen render size.

## Headless capture

```sh
moon run dev/src/demos/bui_sheet --target native -- --screenshot sheet.png
moon run dev/src/demos/bui_sheet --target native -- --storyboard sheet-story --size 1440x900
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` replays formula entry, selection, fill handle, chart creation, and sheet switching on a virtual clock.

## Controls to try

- Click a cell and type a value or formula such as `=B15*2+SUM(B3:B8)`; `Enter` commits and moves down, `Tab` moves right (`Shift` reverses both), `F2` edits, and `Escape` cancels.
- Arrow keys move (`Shift` extends the selection), `Ctrl+B` toggles bold, `Ctrl+C`/`Ctrl+X`/`Ctrl+V` copy/cut/paste, `Delete` clears, and `Ctrl+Z`/`Ctrl+Y` undo/redo.
- Enter a reference like `H3:H5` in the Name box (top left) and press `Enter` to jump there; drag the fill handle to extend series and drag column header edges to resize columns.
- Select a range and click `Chart Selection` to build a chart; use footer tabs to switch between `Budget`, `Sales`, and `Summary`, and `+` to add a sheet.
- Right-click an area header (or inside the Functions editor) to choose Spreadsheet, Chart, or Functions for that area; `Ctrl+Space` maximizes the hovered or active area.
