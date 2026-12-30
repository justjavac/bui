# Folio (bui_writer)

Folio (bui_writer) is a word processor with a ribbon interface (Home, Insert, Layout, Review), rich text and table editing, ruler margins, spelling and find/replace, comments, and a page navigator.

## Run

```sh
moon run dev/src/demos/bui_writer --target native
```

Opens a native window at 1440x900 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/bui_writer --target native -- --screenshot writer.png
moon run dev/src/demos/bui_writer --target native -- --storyboard writer-story --size 1440x900
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` replays typing, formatting, table insertion, find/replace, comments, and zoom on a virtual clock.

## Controls to try

- Click the page to place the caret and type (double-click selects a word); `Ctrl+B`/`Ctrl+I`/`Ctrl+U` toggle bold/italic/underline and `Ctrl+1`/`Ctrl+2`/`Ctrl+0` apply Heading 1, Heading 2, or Normal.
- `Ctrl+L`/`Ctrl+E`/`Ctrl+R`/`Ctrl+J` align left/center/right/justify; arrows and `Home`/`End` (with `Ctrl` for document start/end) move the caret and `Shift` extends selection.
- `Ctrl+Z`/`Ctrl+Shift+Z` (or `Ctrl+Y`) undo/redo, `Tab`/`Shift+Tab` indent or outdent, `Ctrl+F` opens Find, and `F3`/`Shift+F3` step through matches.
- Use the Insert ribbon for tables and breaks, the Layout ribbon and draggable ruler margins for page layout, and the Review ribbon for spelling checks, find/replace, and comments.
- `Ctrl+S` or `Export` runs Markdown conversion in memory and reports it in the status bar without writing a file; `Escape` closes the side panel and `Ctrl+Space` maximizes an area.
