# BUI Files (bui_files)

BUI Files is a Blender-style file browser over a deterministic in-memory virtual file system, with list and grid views, previews, bookmarks, undoable file operations, and simulated copy jobs.

## Run

```sh
moon run dev/src/demos/bui_files --target native
```

Opens a native window at 1360x820 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/bui_files --target native -- --screenshot files.png
moon run dev/src/demos/bui_files --target native -- --storyboard files-story --size 1360x820
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` drives a scripted tour (navigation, renaming, copying, deleting, and undo) on a virtual clock.

## Controls to try

- Double-click a folder to enter it; `Backspace` goes up, `Alt+Left`/`Alt+Right` move through history, and arrow keys + `Enter` select and open items.
- `F2` rename, `Delete` move to trash, `Ctrl+Shift+N` new folder, `Ctrl+C`/`Ctrl+X`/`Ctrl+V` copy/cut/paste, `Ctrl+D` duplicate, and `Ctrl+Z`/`Ctrl+Y` undo/redo.
- `Ctrl+A` select all, `Shift+click` range-select, drag on blank space for box selection, and drag selected items onto a folder to move them (large copies run a progress job).
- `Ctrl+1`/`Ctrl+2` switch list/grid views, `Ctrl+H` toggles hidden files, `Ctrl+L` opens the path field, `Ctrl+B` toggles a bookmark, and `N` toggles the sidebar.
- Type letters or digits for type-ahead selection, drag the thumbnail-size slider in grid view, click column headers to sort, and use `Escape` to clear filter text or selection.
