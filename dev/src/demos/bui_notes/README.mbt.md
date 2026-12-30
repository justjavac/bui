# Tessera (bui_notes)

Tessera (bui_notes) is a block-based wiki and task database with a page tree, slash commands, Markdown shortcuts, to-do and toggle blocks, and sortable/filterable table and board database views.

## Run

```sh
moon run dev/src/demos/bui_notes --target native
```

Opens a native window at 1440x900 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/bui_notes --target native -- --screenshot notes.png
moon run dev/src/demos/bui_notes --target native -- --storyboard notes-story --size 1440x900
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` replays block editing, database, search, and split-view interactions on a virtual clock.

## Controls to try

- Click a block to select and type into it; `Enter` starts the next block (an empty to-do ends the list), `Tab`/`Shift+Tab` indents or outdents, and `Alt+Up`/`Alt+Down` moves the block.
- Type `/` at the start of a block for the slash menu (for example `/to` for a to-do) and use `Up`/`Down` + `Enter` to pick a command.
- Markdown prefixes convert text blocks automatically: `# `, `## `, or `### ` headings, `- ` bullet, `1. ` numbered, `[] ` to-do, `> ` quote, and `+ ` toggle.
- Drag a block by its hover grip to reorder, tick to-dos and fold toggles with a click, and press `Ctrl+Z`/`Ctrl+Y` to undo/redo.
- Open `Projects` for the database (table/board views, sort, status filter, and card drag between columns); `Ctrl+click` a tree page to open it beside, or click `+ New page` to create one.
