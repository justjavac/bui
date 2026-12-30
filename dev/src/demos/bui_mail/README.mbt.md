# BUI Mail (bui_mail)

BUI Mail is a Blender-style mail client with folders and labels, message list and reading panes, compose/reply with attachments and delayed sending with undo, search, auto-archive rules, and simulated incoming mail.

## Run

```sh
moon run dev/src/demos/bui_mail --target native
```

Opens a native window at 1440x860 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/bui_mail --target native -- --screenshot mail.png
moon run dev/src/demos/bui_mail --target native -- --storyboard mail-story --size 1440x860
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` replays a scripted session (selection, archive/undo, search, reply, unsend, and new mail) on a virtual clock.

## Controls to try

- `J`/`K` or `Down`/`Up` move the message cursor; `Enter` or `O` opens a message; `E` archives, `Delete` moves to Trash, `S` stars, and `U` toggles read/unread.
- `R` reply, `A` reply all, `F` forward, and `C` compose a new message; use the compose draft buttons to attach files and send.
- Sending has a short countdown before delivery; click `Undo` in the status bar (or `Ctrl+Z`) to unsend, and `Ctrl+Shift+Z`/`Ctrl+Y` to redo.
- `/` starts type-to-search (`Enter` keeps the query, `Escape` clears it); `Ctrl+A` selects all and `Escape` closes drafts/menus or clears selection.
- Drag a message row onto a folder to move it, `Shift+click` for range selection, toggle label colors and stars, press `N` to hide/show sidebars, and use `Ctrl+Space` to maximize an area.
