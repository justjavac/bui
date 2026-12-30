# `@sub` — subscriptions

`@sub` (`justjavac/bui-rabbita/sub`) models long-lived event sources mapped into your TEA update loop. Pass a `subscriptions` function `(Model, @cmd.Emit[Msg]) -> @sub.Sub` to `@ui.elmish` or `create_state`.

Import `justjavac/bui-rabbita/sub` (`@sub`), `justjavac/bui-rabbita/cmd` (`@cmd`) and `justjavac/bui-rabbita/common` (`@common`) in `moon.pkg`.

## Built-in subscriptions

- **Combining**: `@sub.none` and `@sub.batch(xs)`.
- **Timers and frames**: `@sub.every(ms, cmd)` emits `cmd` every `ms` ms (`ms <= 0` becomes 1 ms); `@sub.on_animation_frame(emit)` emits a `Double` timestamp each frame.
- **Window events** (take a typed `@cmd.Emit[...]`): `on_key_down` / `on_key_up` (`Keyboard`), `on_mouse_move` (`Mouse`), `on_resize` (`Viewport`), `on_scroll` (`Scroll`), `on_visibility_change` (`Bool`, `true` when hidden).
- **Diffing**: `@ui` diffs subscriptions after each model update. Changing `cmd` in `every` updates in place while changing `ms` restarts the timer (key `"every(<ms>)"`). Custom external sources can be built with `custom_sub` (see `pkg.generated.mbti`).

In headless sessions, `session.tick(ms)` drives timers and animation frames, and `Session` input methods fire the matching subscriptions.

```mbt nocheck
enum Msg {
  Tick
  Key(String)
}

fn subscriptions(running : Bool, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  if running {
    @sub.batch([
      @sub.every(1000, emit(Tick)),
      @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })),
    ])
  } else {
    @sub.none
  }
}
```
