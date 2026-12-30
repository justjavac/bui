# BUI Calendar (bui_calendar)

BUI Calendar is a Blender UI scheduling app with Day, Week, Month, and Agenda views, color-coded calendars, time zones, event editing, undo/redo, and splittable Blender areas.

## Run

```sh
moon run dev/src/demos/bui_calendar --target native
```

Opens a native window at 1500x920 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/bui_calendar --target native -- --screenshot calendar.png
moon run dev/src/demos/bui_calendar --target native -- --storyboard calendar-story --size 1500x920
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` runs a scripted tour (creating, moving, and renaming events and switching views) on a virtual clock.

## Controls to try

- Drag on empty time in Week/Day view to create an event, drag an event to move it, drag its bottom grip to resize it, and drag chips in Month view to move them across days.
- Keys: `D` day, `W` week, `M` month, `A` agenda, `T` today, and `Left`/`Right` step the visible date.
- `Ctrl+Z` undo, `Ctrl+Y` redo, `Ctrl+D` duplicate the selected event, `Delete`/`Backspace` delete it, and `Escape` clear selection or close menus.
- Scroll the Week view to reach later hours, click a calendar in the sidebar to hide/show it, and edit the selected event's title, notes, or times in the sidebar.
- `N` toggles the active area's sidebar; `Ctrl+Space` maximizes an area, `Ctrl+Shift+V`/`Ctrl+Shift+H` split it, and `Ctrl+J` joins areas.
