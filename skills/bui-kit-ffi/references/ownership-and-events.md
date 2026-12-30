# Handle ownership, event decoding and `@bui` conventions

Companion reference for `bui-kit-ffi`. Sources: `src/README.mbt.md`, `src/kit/README.mbt.md`, `src/kit/pkg.generated.mbti`, `src/ownership_test.mbt`.

## Ownership matrix

| Source of handle | Ownership | How to release | Trap to avoid |
|---|---|---|---|
| `Node::new(...)` | Owned | `node.free()` releases the whole subtree | Using or freeing child handles after freeing their ancestor. |
| `Context::new(root)` | Owned context | `ctx.free()` before `root.free()` | Freeing `root` while `ctx` still references it. |
| `Window::new(ctx, ...)` | Owned window | `win.free()` before `ctx.free()` | Calling window methods/callback unhooks after freeing `win`. |
| `Raster::new(w, h)` | Owned raster | `raster.free()` | Confusing an owned raster with `win.raster()`. |
| `win.raster()` | Borrowed | `.free()` returns `false` (no-op) | Expecting `.free()` to destroy the window raster. |
| `node.child(i)`, `node.parent()` | Borrowed | Do not free | Thinking dropping a child box removes it from the parent tree (use the documented remove/detach method on parent). |
| Handle passed to `Host` / `WindowCallbacks` closure | Borrowed (call-scoped) | Do not free inside callback | Keeping a raw C pointer beyond the lifetime of its owning tree/context. |

`@bui` handle boxes:

- `h.is_owned() -> Bool` reports whether this box owns the underlying C pointer.
- `@bui` `*_free(h)` frees owned handles and is a no-op on borrowed handles (and null-safe). Owned boxes also have GC finalizers, but deterministic explicit free order prevents C callbacks referencing already-released contexts.
- Nullable C pointers map to `T?` (`None` for `NULL`) via internal `*_opt` helpers — pattern-match `Some(h)` or `let Some(h) = ... else { ... }` rather than unwrapping blind.

## Teardown sequence

1. Cancel timers (`win.cancel_timer(id)`, etc.) and detach host/callback hooks while handles are still alive (`ctx.set_host(None)`, clear callbacks registered via manual wrappers with `None` / `*_forget_*`).
2. `win.free()` (if a window was opened) — detach native window before its context.
3. `ctx.free()` — before freeing `root`.
4. Free owned rasters and top-level extras (`raster.free()`, custom class/island handles according to their `free` docs).
5. `root.free()` — frees the retained node subtree.
6. `@kit.text_sync()` before process exit so BUI's background font-index thread has completed.

## `Event` decoding in `@kit`

`Event` is a `pub(all)` struct (`src/kit/pkg.generated.mbti`):

- Fields: `node : Node` (borrowed source node handle), `kind : EventKind`, `ref : EventRef` (tagged reference payload — pattern-match `RefText(s)` etc. on `EventRef` variants after inspecting the enum in `pkg.generated.mbti`), `a : Double`, `b : Double` (numeric payload args).
- Typed payload accessors (check each return type): `ev.key() -> KeyInfo?`, `ev.scroll() -> ScrollInfo?`, `ev.token() -> Int32?`, `ev.gesture() -> GestureInfo?`, `ev.area_info() -> AreaInfo?`, `ev.a11y() -> A11yRequest?` (`text` field is `String?`), `ev.text() -> String?`, `ev.from_touch() -> Bool`.
- Raw pointer events (`Press`/`Release`/`Double`/`Motion`/`Enter`/`Leave`/`Wheel`) decode `ref` as `RefText` (C `"mods button ..."` string copied during `emit`): `ev.text()` is `Some(...)` and `ev.token()` is `None`. `ev.token()` returns app tokens for `Call` events (and low integer bits of non-string `Raw` refs — check `kind` before treating it as an app token).
- `EventKind` (`pub(all) enum`, `to_int` / `from_int` helpers): `Change`, `Click`, `Call`, `Rename`, `Activate`, `Toggle`, `Browse`, `Press`, `Release`, `Double`, `Motion`, `Enter`, `Leave`, `Key`, `Wheel`, `Submit`, `View`, `Scroll`, `Configure`, `KeyRelease`, `Area`, `Move`, `Resize`, `A11yTree`, `A11yAction`, `Gesture`, `Unknown(Int32)`. Always include a catch-all `_ =>` arm when matching `EventKind` because `Unknown(Int32)` exists.
- Forward custom input into a `Context` (for non-window hosts) with `ctx.press`, `ctx.release`, `ctx.motion`, `ctx.wheel`, `ctx.key`, `ctx.key_release`, `ctx.touch` — read exact parameter labels in `src/kit/pkg.generated.mbti` or `src/kit/context.mbt` before calling them.

## `@bui` call conventions when dropping below `@kit`

- **Name mapping**: strip `BK_` / `BUI_` and use `snake_case` (`BK_context_new` → `@bui.context_new`, `BUI_raster_free` → `@bui.raster_free`). Discover exact declarations with `moon ide doc` or `src/pkg.generated.mbti`.
- **Boxed C structs**: `CanvasItem`, `MotionVars`, `Ease`, `Track`, `A11yNode`, `TextSpan`, `WidgetDraw` etc. are boxed struct mirrors with generated getters/setters in `structs_gen.mbt` — read/set fields via those accessors rather than raw pointer arithmetic.
- **Out-buffers**: C out-parameters like `float *r_width` appear as `FixedArray[Float]` parameters. Allocate `let w : FixedArray[Float] = [0.0]` and read `w[0]` after the call — `@kit.text_prepare` and `@kit.text_run_mask` (`src/kit/text.mbt`) are reference implementations of this pattern.
- **UTF-8 byte lengths**: functions taking `(String, Int)` in `@bui` expect the UTF-8 **byte** length, whereas `s.length()` counts UTF-16 code units (non-ASCII text differs). Compute UTF-8 byte length with core `"moonbitlang/core/encoding/utf8" @utf8`: `let bytes = @utf8.encode(s[:]); let byte_len = bytes.length()` (pattern from `dev/src/examples/support/support.mbt:56`). `@kit.text_prepare` already computes UTF-8 byte length internally, so prefer `@kit` helpers when available.
- **Immediate `raster_*` functions**: `@bui.raster_fill_rect` and friends (`GPU_raster.h`) draw directly into a `Raster` outside the retained-tree pass (optionally bracketed by `raster_begin_frame`/`raster_end_frame`). If you draw immediately and then call `ctx.render`, retained damage rendering can overwrite parts of your immediate drawing — use `CustomClass` draw callbacks or `@ext` canvas painters for drawing that must compose with a node tree.
