# `@sub` — subscriptions

`@sub` (`justjavac/bui/ui/sub`) models long-lived external event sources mapped back into your TEA update loop. Return them from the `subscriptions` parameter of `@ui.elmish`, `create_state` or `create_state_with_init`; they stay installed while the returned subscription keys remain active.

- **Constructors (free functions, not `Sub::` methods):**
  - `none : Sub` and `batch(xs : Array[Sub]) -> Sub` combine subscriptions.
  - `every(ms : Int, cmd : Cmd) -> Sub` enqueues `cmd` every `ms` milliseconds (`ms <= 0` is clamped to 1 ms).
  - `on_animation_frame(emit : Emit[Double])` emits the virtual timestamp in milliseconds each frame.
  - Event subscriptions take a typed `Emit`: `on_key_down` / `on_key_up` (`Emit[Keyboard]`), `on_mouse_move` (`Emit[Mouse]`), `on_resize` (`Emit[Viewport]`), `on_scroll` (`Emit[Scroll]`), and `on_visibility_change` (`Emit[Bool]`, `true` when hidden).
  - `custom_sub(key, scope, payload, loader)` builds custom subscriptions (`payload : Error`, `loader : SubLoader` returning `RunningSub?` with `unload` and `update_tagger`). `set_builtin_driver` is called by `@ui` at startup so built-in subscriptions work out of the box.
- **`Scope` enum:** `Scope::Local` or `Scope::Global` tag custom subscription entries. `Sub::to_map(filter_global~)` flattens a `Sub` tree into a key map (later entries with the same key win); `filter_global=true` skips `Global` entries, while `@ui` state cells use `filter_global=false`.
- **Diffing and driving:** after initial load and every model update, `@ui` diffs the new key map against running subscriptions: removed keys call `unload`, surviving keys call `update_tagger(new_payload)` in place (updating stored emitter/command without restarting), and new keys invoke their loader. Note `every` uses key `"every(<ms>)"`, so changing `cmd` updates in place while changing `ms` restarts the timer. In headless sessions `Session::tick(ms)` advances the virtual clock, fires due `every` timers and one animation frame, and drains jobs; `Session` input methods (`key`, `mouse_move`, `resize`, `wheel`, `set_hidden`) fire the corresponding input subscriptions. Window hosts schedule native wakeups only when timers or animations are active.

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
