# BUI Chat (bui_chat)

BUI Chat is a Blender UI community chat app with server and channel rails, text and voice channels, reactions, replies and threads, a member list, voice controls, and settings.

## Run

```sh
moon run dev/src/demos/bui_chat --target native
```

Opens a native window at 1440x860 by default; append `-- --size WxH` to override the window size.

## Headless capture

```sh
moon run dev/src/demos/bui_chat --target native -- --screenshot chat.png
moon run dev/src/demos/bui_chat --target native -- --storyboard chat-story --size 1440x860
```

`--screenshot FILE` saves one headless PNG and exits; `--storyboard DIR` replays a scripted session (reactions, threads, voice, settings, and simulated replies) on a virtual clock.

## Controls to try

- Click servers and channels to switch rooms; click the composer box, type a message, and press `Enter` or `Send` to post (simulated replies arrive over time).
- Hover a message to react, reply, or open its thread; join a voice channel to adjust per-member volume sliders and toggle mute.
- Click `Split` in a chat header to split into two panes (`Join` merges them), drag divider handles to resize, and use an area header's menu button to switch between Channels, Chat, Members, and Settings editors.
- Open settings via the gear button to toggle compact mode, avatars, or IDs and adjust the UI scale slider.
- Keys: `Alt+Up`/`Alt+Down` switch channels, `Ctrl+Z` unsends your last message, `Escape` closes replies/threads/popups or unmaximizes, `N` toggles the sidebar, and `Ctrl+Space` maximizes an area.
