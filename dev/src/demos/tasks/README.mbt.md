# Dayline (Tasks)

The Dayline task planner with sidebar navigation, grouped task lists and a board view, a detail pane with subtasks and notes, live search, a daily streak ring, and undo toasts.

## Run

Opens a native window (default 1120x680; layout scales to fit); `--size WxH` sets the size.

```sh
moon run dev/src/demos/tasks --target native
moon run dev/src/demos/tasks --target native -- --size 1120x680
```

## Headless and storyboard

`--screenshot` saves one PNG; `--storyboard` exercises checking/undo, subtasks, search, navigation, sidebar toggle, board view, and compose. No `frames` callback is wired.

```sh
moon run dev/src/demos/tasks --target native -- --screenshot tasks.png
moon run dev/src/demos/tasks --target native -- --storyboard out/tasks_story
```

## Controls

- `Up`/`Down` move selection, `Space` checks/unchecks the selected task, `Return` opens its detail pane, and `Escape` closes the pane or exits a text field.
- Press `Ctrl+K` (or click search) to filter tasks by title, then `Return` or `Escape` to finish; click the toast Undo button to restore a checked task.
- Click sidebar items, group headers, list/board buttons, or sidebar toggle; click Compose to add a task, and type in the detail-pane note field + `Return` to add subtasks.
